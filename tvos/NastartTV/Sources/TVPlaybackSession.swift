import Foundation
import AVKit
import Combine
import NetworkMedia

@MainActor
final class TVPlayerControlsModel: ObservableObject, TVPlaybackControlling {
    struct Track: Identifiable { let id: Int; let name: String }
    @Published private(set) var seconds = 0.0
    @Published private(set) var duration = 0.0
    @Published private(set) var playing = false
    @Published private(set) var rate: Float = 1
    @Published private(set) var muted = false
    @Published private(set) var audio: [Track] = []
    @Published private(set) var subtitles: [Track] = []
    @Published private(set) var selectedAudio = -1
    @Published private(set) var selectedSubtitle = -1
    @Published private(set) var chapters: [PlaybackChapter] = []
    @Published var pictureMode: VideoPictureMode = .fit
    var fillsScreen: Bool {
        get { pictureMode == .fill }
        set { pictureMode = newValue ? .fill : .fit }
    }
    private weak var player: AVPlayer?
    private var observer: Any?
    private var endObserver: Any?
    private var audioGroup: AVMediaSelectionGroup?
    private var subtitleGroup: AVMediaSelectionGroup?
    private var observedItem: AVPlayerItem?
    private var chapterLoadTask: Task<Void, Never>?
    private var seekState = PlaybackSeekState()
    private var pendingSeek: Double? { seekState.pendingTarget }
    var seekGeneration: Int { seekState.generation }
    private(set) var wantsPlayback = false
    private var intentRevision = 0
    var sourceRoute: TVPlaybackRoute? { didSet { updateSourceTracks() } }
    var serverChapters: [PlaybackChapter] = [] {
        didSet {
            chapters = PlaybackChapterCatalogPolicy.normalize(
                serverChapters,
                totalDuration: duration > 0 ? duration : nil
            )
        }
    }
    var appliesDefaultSubtitlePolicy = false
    var preferredAudioTrackID: Int?
    var preferredSubtitleTrackID: Int?
    var preferredSubtitlesDisabled = false
    var onSelectSource: ((TVSourceSelection) -> Void)?
    var onPlaybackEnded: (() -> Bool)?
    var pendingSourceSelection: TVSourceSelection?
    struct RuntimeSnapshot {
        let seconds: Double
        let wantsPlayback: Bool
        let rate: Float
        let muted: Bool
        let revision: Int
    }
    var runtimeSnapshot: RuntimeSnapshot {
        RuntimeSnapshot(seconds: pendingSeek ?? player?.currentTime().seconds ?? seconds,
            wantsPlayback: wantsPlayback, rate: rate, muted: player?.isMuted ?? muted, revision: intentRevision)
    }
    private func updateSourceTracks() {
        guard let sourceRoute else { return }
        audio = sourceRoute.tracks.filter { $0.kind == "Audio" }.map { Track(id: $0.Index, name: $0.name) }
        let sourceSubtitles = sourceRoute.tracks.filter { $0.kind == "Subtitle" }
        if !sourceSubtitles.isEmpty {
            subtitles = sourceSubtitles.map { Track(id: $0.Index, name: $0.name) }
            selectedSubtitle = sourceRoute.subtitleIndex
        } else if subtitleGroup == nil {
            subtitles = []
            selectedSubtitle = -1
        }
        selectedAudio = sourceRoute.audioIndex ?? -1
    }

    private var offersServerSubtitles: Bool {
        sourceRoute?.tracks.contains { $0.kind == "Subtitle" } == true
    }

    func attach(_ player: AVPlayer, restoring snapshot: RuntimeSnapshot? = nil) {
        guard self.player !== player else { return }
        detach(); self.player = player
        rate = snapshot?.rate ?? player.defaultRate
        wantsPlayback = snapshot?.wantsPlayback ?? (player.timeControlStatus != .paused)
        if let snapshot {
            player.defaultRate = snapshot.rate; player.isMuted = snapshot.muted
            if snapshot.wantsPlayback { player.playImmediately(atRate: snapshot.rate) } else { player.pause() }
        }
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self, weak player] notification in
            guard let item = notification.object as? AVPlayerItem else { return }
            Task { @MainActor [weak self, weak player] in
                guard let self, let player, player.currentItem === item else { return }
                if let onPlaybackEnded = self.onPlaybackEnded {
                    if onPlaybackEnded() {
                        self.wantsPlayback = false
                    }
                } else if PlaybackSleepTimer.shared.handleCurrentItemCompleted() {
                    self.wantsPlayback = false
                }
            }
        }
        refresh()
    }
    func detach() {
        if let observer { player?.removeTimeObserver(observer) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        chapterLoadTask?.cancel(); chapterLoadTask = nil
        observer = nil; endObserver = nil; player = nil; observedItem = nil
        chapters = serverChapters
        seekState.invalidate()
        audioGroup = nil; subtitleGroup = nil
    }
    static func seekTarget(current: Double, delta: Double, duration: Double) -> Double? {
        PlaybackSeekState().target(relative: delta, clock: current, fallback: .nan, duration: duration)
    }
    private func refresh() {
        guard let player else { return }
        let t = player.currentTime().seconds, d = player.currentItem?.duration.seconds ?? 0
        if pendingSeek == nil, t.isFinite { seconds = max(0, t) }
        duration = d.isFinite ? max(0, d) : 0
        playing = wantsPlayback; muted = player.isMuted
        if player.rate > 0 { rate = player.rate }
        if let item = player.currentItem, item.status == .readyToPlay {
            if observedItem !== item {
                observedItem = item
                audioGroup = item.asset.mediaSelectionGroup(forMediaCharacteristic: .audible)
                subtitleGroup = item.asset.mediaSelectionGroup(forMediaCharacteristic: .legible)
                audio = audioGroup?.options.enumerated().map { Track(id: $0.offset, name: $0.element.displayName) } ?? []
                subtitles = subtitleGroup?.options.enumerated().map { Track(id: $0.offset, name: $0.element.displayName) } ?? []
                if let audioID = preferredAudioTrackID,
                   let audioGroup,
                   audioGroup.options.indices.contains(audioID) {
                    item.select(audioGroup.options[audioID], in: audioGroup)
                }
                if let subtitleGroup, !offersServerSubtitles {
                    if preferredSubtitlesDisabled {
                        item.select(nil, in: subtitleGroup)
                    } else if let subID = preferredSubtitleTrackID,
                              subtitleGroup.options.indices.contains(subID) {
                        item.select(subtitleGroup.options[subID], in: subtitleGroup)
                    } else if appliesDefaultSubtitlePolicy {
                        let candidates = subtitleGroup.options.enumerated().map { index, option in
                            PlaybackDefaultSubtitlePolicy.Track(index: index,
                                language: option.extendedLanguageTag ?? option.locale?.identifier,
                                isForced: option.hasMediaCharacteristic(.containsOnlyForcedSubtitles),
                                isDefault: option == subtitleGroup.defaultOption)
                        }
                        if let index = PlaybackDefaultSubtitlePolicy.select(tracks: candidates, serverDefault: nil) {
                            item.select(subtitleGroup.options[index], in: subtitleGroup)
                        }
                    }
                }
                loadChapters(for: item)
            }
            if sourceRoute == nil { selectedAudio = selectedIndex(item, group: audioGroup) }
            if !offersServerSubtitles { selectedSubtitle = selectedIndex(item, group: subtitleGroup) }
        }
        if sourceRoute != nil { updateSourceTracks() }
    }

    private func loadChapters(for item: AVPlayerItem) {
        chapterLoadTask?.cancel()
        let baseChapters = serverChapters
        let durationHint = duration > 0 ? duration : nil
        let asset = item.asset
        chapterLoadTask = Task { @MainActor [weak self, weak item] in
            guard let self, let item, self.player?.currentItem === item else { return }
            let locales: [Locale]
            do {
                locales = try await asset.load(.availableChapterLocales)
            } catch {
                return
            }
            guard !Task.isCancelled, self.player?.currentItem === item else { return }
            let preferred = locales.isEmpty ? Locale.preferredLanguages : locales.map(\.identifier)
            let groups: [AVTimedMetadataGroup]
            do {
                groups = try await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: preferred)
            } catch {
                return
            }
            guard !Task.isCancelled, self.player?.currentItem === item else { return }
            var extracted: [PlaybackChapter] = []
            extracted.reserveCapacity(groups.count)
            for (index, group) in groups.enumerated() {
                let start = group.timeRange.start.seconds
                guard start.isFinite, start >= 0 else { continue }
                let len = group.timeRange.duration.seconds
                let end: Double? = (len.isFinite && len > 0) ? (start + len) : nil
                var rawTitle = ""
                let titleItems = AVMetadataItem.metadataItems(
                    from: group.items,
                    filteredByIdentifier: .commonIdentifierTitle
                )
                if let titleItem = titleItems.first,
                   let loaded = try? await titleItem.load(.stringValue) {
                    rawTitle = loaded
                }
                guard !Task.isCancelled, self.player?.currentItem === item else { return }
                extracted.append(PlaybackChapter(
                    id: "tv-av-\(index)-\(Int((start * 1000).rounded()))",
                    title: rawTitle,
                    startSeconds: start,
                    endSeconds: end
                ))
            }
            let normalized = PlaybackChapterCatalogPolicy.normalize(
                baseChapters + extracted,
                totalDuration: durationHint
            )
            if self.chapters != normalized {
                self.chapters = normalized
            }
        }
    }
    private func selectedIndex(_ item: AVPlayerItem, group: AVMediaSelectionGroup?) -> Int {
        guard let group, let selected = item.currentMediaSelection.selectedMediaOption(in: group) else { return -1 }
        return group.options.firstIndex(of: selected) ?? -1
    }
    /// Ready callbacks must apply the latest user intent, including a pause
    /// received while a replacement route was still preparing.
    func setPlaybackIntent(_ play: Bool) { wantsPlayback = play; intentRevision += 1; refresh() }
    func restorePlaybackIntent() {
        guard let player else { return }
        if wantsPlayback { player.playImmediately(atRate: rate) } else { player.pause() }
        refresh()
    }
    func startPlayback() {
        guard let player else { return }
        wantsPlayback = true; intentRevision += 1
        player.playImmediately(atRate: rate); refresh()
    }
    func toggle() {
        guard let player else { return }
        wantsPlayback.toggle(); intentRevision += 1
        if wantsPlayback { player.playImmediately(atRate: rate) } else { player.pause() }; refresh()
    }
    func toggleMute() { player?.isMuted.toggle(); intentRevision += 1; refresh() }
    func seek(delta: Double) {
        guard let player,
              let target = seekState.target(relative: delta, clock: player.currentTime().seconds,
                  fallback: seconds, duration: duration) else { return }
        seek(toSeconds: target)
    }

    func seek(toSeconds rawSeconds: Double) {
        guard let player, rawSeconds.isFinite,
              let request = seekState.begin(absolute: rawSeconds, duration: duration) else { return }
        // A new remote press belongs to the user's pending target, not a stale
        // decoder clock. Older AV seek callbacks must not clear a newer intent.
        seconds = request.target; intentRevision += 1
        let item = player.currentItem
        PlaybackSeekCommandExecutor.submit(target: request.target,
            isCurrent: { [weak self, weak player] in
                guard let self, let player else { return false }
                return self.player === player && player.currentItem === item
                    && self.seekState.owns(generation: request.generation)
            }, seek: { [weak player] target, completion in
                guard let player else { completion(false); return }
                player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero, completionHandler: completion)
            }, willComplete: { [weak self] _ in
                self?.seekState.complete(generation: request.generation)
            }, restoreIntent: { [weak self, weak player] in
                guard let self, let player else { return }
                if self.wantsPlayback { player.playImmediately(atRate: self.rate) } else { player.pause() }
            }, didComplete: { [weak self] _ in self?.refresh() })
    }
    func restart() { seek(delta: -seconds) }
    func setRate(_ rate: Float) {
        guard PlaybackControlDesign.rates.contains(rate), let player else { return }
        self.rate = rate; player.defaultRate = rate; intentRevision += 1
        if wantsPlayback { player.playImmediately(atRate: rate) }
    }
    func selectAudio(_ index: Int) {
        if let route = sourceRoute {
            let choice = TVSourceSelection(sourceID: route.sourceID, audioIndex: index, subtitleIndex: pendingSourceSelection?.subtitleIndex ?? route.subtitleIndex)
            if choice.isValid(in: route) { onSelectSource?(choice) }
        } else { select(index, group: audioGroup); refresh() }
    }
    func selectSubtitle(_ index: Int) {
        if let route = sourceRoute, offersServerSubtitles {
            let choice = TVSourceSelection(sourceID: route.sourceID, audioIndex: pendingSourceSelection?.audioIndex ?? route.audioIndex, subtitleIndex: index)
            if choice.isValid(in: route) { onSelectSource?(choice) }
        } else { select(index, group: subtitleGroup); refresh() }
    }
    private func select(_ index: Int, group: AVMediaSelectionGroup?) {
        guard let group, let item = player?.currentItem else { return }
        if index == -1, group.allowsEmptySelection { item.select(nil, in: group) }
        else if group.options.indices.contains(index) { item.select(group.options[index], in: group) }
    }
    var canDisableSubtitles: Bool {
        offersServerSubtitles || (subtitleGroup?.options.isEmpty == false && subtitleGroup?.allowsEmptySelection == true)
    }
}
