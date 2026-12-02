import AVFoundation
import Combine
import CryptoKit
import ImageIO
import KSPlayer
import MediaPlayer
import NetworkMedia
import Security
import SwiftUI
import UIKit

private final class TVAudioMetadataTrustDelegate: NSObject, URLSessionDelegate {
    private static let pinLock = NSLock()
    private static var sessionPins: [String: String] = [:]
    private let allowedHosts: Set<String>

    init(allowedHosts: Set<String>) {
        self.allowedHosts = allowedHosts
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              allowedHosts.contains(space.host.lowercased()),
              let trust = space.serverTrust,
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              let leaf = chain.first else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        let leafData = SecCertificateCopyData(leaf) as Data
        var portURLComponents = URLComponents()
        portURLComponents.scheme = "https"
        portURLComponents.host = space.host
        portURLComponents.port = space.port
        if let probeURL = portURLComponents.url,
           let anchor = NetworkMediaTLSAnchorRegistry.anchor(for: probeURL) {
            if leafData == anchor {
                completionHandler(.useCredential, URLCredential(trust: trust))
            } else {
                completionHandler(.cancelAuthenticationChallenge, nil)
            }
            return
        }
        if SecTrustEvaluateWithError(trust, nil) {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        let fingerprint = SHA256.hash(data: leafData).map { String(format: "%02x", $0) }.joined()
        let key = "\(space.host.lowercased()):\(space.port)"
        Self.pinLock.lock()
        let existing = Self.sessionPins[key]
        if existing == nil {
            Self.sessionPins[key] = fingerprint
        }
        Self.pinLock.unlock()
        if existing == nil || existing == fingerprint {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}

/// Presentation mode on Apple TV's 10-foot audio stage.
enum TVAudioStageMode: String, CaseIterable, Equatable {
    case cover
    case lyrics
    case queue
}

/// Audio item queued from a NAS folder or network source for Apple TV playback.
struct TVAudioTrackRequest: Identifiable, OrderedPlaybackQueueItem, Equatable {
    let id: UUID
    let title: String
    let url: URL
    let fileExtension: String
    let path: String
    let resumeKey: String?
    let subtitleLyricsURL: URL?
    let artworkURL: URL?
    var durationSeconds: Double?
    let byteLength: Int64?
    let allowsSelfSignedCertificates: Bool
    var initialPosition: Double
    let sourceSongID: String?

    init(
        id: UUID = UUID(),
        title: String,
        url: URL,
        fileExtension: String,
        path: String,
        resumeKey: String?,
        subtitleLyricsURL: URL? = nil,
        artworkURL: URL? = nil,
        durationSeconds: Double? = nil,
        byteLength: Int64? = nil,
        allowsSelfSignedCertificates: Bool = true,
        initialPosition: Double = 0,
        sourceSongID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.fileExtension = fileExtension
        self.path = path
        self.resumeKey = resumeKey
        self.subtitleLyricsURL = subtitleLyricsURL
        self.artworkURL = artworkURL
        self.durationSeconds = durationSeconds
        self.byteLength = byteLength
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.initialPosition = initialPosition
        self.sourceSongID = sourceSongID
    }
}

/// Builds folder-ordered tvOS audio queues, sidecar LRC/cover matches, and resume keys.
enum TVAudioFolderQueueBuilder {
    static func resumeKey(client: TVDSMClient, file: TVNASFile) -> String {
        LocalPlaybackResumeStore.key(
            server: client.server,
            account: client.account?.user ?? "",
            path: file.path,
            byteLength: file.additional?.size,
            modifiedAt: file.modifiedAt
        )
    }

    static func savedResume(
        for file: TVNASFile,
        client: TVDSMClient,
        resumeStore: LocalPlaybackResumeStore = .shared
    ) -> (position: Double, duration: Double?)? {
        savedResumeTimeline(
            for: resumeKey(client: client, file: file),
            playsFromBeginning: false,
            resumeStore: resumeStore
        )
    }

    static func savedResumeTimeline(
        for key: String?,
        playsFromBeginning: Bool,
        resumeStore: LocalPlaybackResumeStore
    ) -> (position: Double, duration: Double?)? {
        guard !playsFromBeginning,
              let key,
              let saved = resumeStore.entry(for: key),
              saved.positionSeconds > 0,
              saved.durationSeconds > 0 else {
            return nil
        }
        return (saved.positionSeconds, saved.durationSeconds)
    }

    static func build(
        from files: [TVNASFile],
        selected: TVNASFile,
        client: TVDSMClient,
        resumeStore: LocalPlaybackResumeStore = .shared,
        playFromBeginning: Bool = false
    ) -> (requests: [TVAudioTrackRequest], startingIndex: Int) {
        let lrcFiles: [String: TVNASFile] = files.reduce(into: [:]) { result, item in
            guard !item.isdir else { return }
            let ext = URL(fileURLWithPath: item.path).pathExtension.lowercased()
            guard ext == "lrc" else { return }
            let stem = URL(fileURLWithPath: item.name).deletingPathExtension().lastPathComponent.lowercased()
            if !stem.isEmpty, result[stem] == nil {
                result[stem] = item
            }
        }

        let audioFiles = files.filter(\.isAudio)
        var requests: [TVAudioTrackRequest] = []
        var startingIndex = 0
        for file in audioFiles {
            guard let url = try? client.mediaURL(path: file.path) else { continue }
            let ext = URL(fileURLWithPath: file.path).pathExtension.lowercased()
            let stem = URL(fileURLWithPath: file.name).deletingPathExtension().lastPathComponent.lowercased()
            let lrcURL = lrcFiles[stem].flatMap { try? client.mediaURL(path: $0.path) }
            let artworkURL = AudioFolderArtworkMatcher.bestMatchIndex(
                in: files,
                forTrackFilename: file.name,
                filename: \.name,
                isDirectory: \.isdir
            ).flatMap { try? client.mediaURL(path: files[$0].path) }
            let key = resumeKey(client: client, file: file)
            let isSelected = file.path == selected.path
            let timeline = isSelected
                ? savedResumeTimeline(for: key, playsFromBeginning: playFromBeginning, resumeStore: resumeStore)
                : nil
            if isSelected {
                startingIndex = requests.count
            }
            requests.append(TVAudioTrackRequest(
                title: file.name,
                url: url,
                fileExtension: ext,
                path: file.path,
                resumeKey: key,
                subtitleLyricsURL: lrcURL,
                artworkURL: artworkURL,
                durationSeconds: timeline?.duration,
                byteLength: file.additional?.size,
                allowsSelfSignedCertificates: true,
                initialPosition: timeline?.position ?? 0
            ))
        }
        if requests.isEmpty, let url = try? client.mediaURL(path: selected.path) {
            let key = resumeKey(client: client, file: selected)
            let timeline = savedResumeTimeline(for: key, playsFromBeginning: playFromBeginning, resumeStore: resumeStore)
            requests = [TVAudioTrackRequest(
                title: selected.name,
                url: url,
                fileExtension: URL(fileURLWithPath: selected.path).pathExtension.lowercased(),
                path: selected.path,
                resumeKey: key,
                subtitleLyricsURL: nil,
                artworkURL: nil,
                durationSeconds: timeline?.duration,
                byteLength: selected.additional?.size,
                allowsSelfSignedCertificates: true,
                initialPosition: timeline?.position ?? 0
            )]
            startingIndex = 0
        }
        return (requests, startingIndex)
    }
}

/// Manages tvOS audio queue playback, lyrics/tag/artwork resolution, Siri Remote commands, and resume saving.
@MainActor
final class TVAudioPlaybackSession: NSObject, ObservableObject, KSPlayerLayerDelegate {
    @Published private(set) var queue: OrderedPlaybackQueue<TVAudioTrackRequest> {
        didSet { onQueueChange?(queue) }
    }
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = true
    @Published private(set) var elapsedSeconds = 0.0
    @Published private(set) var durationSeconds = 0.0
    @Published private(set) var playbackRate: Float = 1.0
    @Published private(set) var errorMessage: String?
    @Published private(set) var trackTitle = ""
    @Published private(set) var trackSubtitle = ""
    @Published private(set) var formatBadge = ""
    @Published private(set) var artworkData: Data?
    @Published private(set) var artworkImage: UIImage?
    @Published private(set) var ambientPalette: AudioArtworkPalette = .fallback
    @Published private(set) var lyricLines: [AudioLyricLine] = []
    @Published private(set) var lyricCredits: [String] = []
    @Published private(set) var activeLyricID: Int?
    @Published private(set) var pendingLyricSeekID: Int?
    @Published private(set) var lyricsSourceLabel: String?
    @Published private(set) var didFinishQueue = false

    private let resumeStore: LocalPlaybackResumeStore
    private let tagSession: URLSession
    private let managesEngine: Bool
    private let sleepTimer: PlaybackSleepTimer
    private let sleepOwner = UUID()
    private var playerLayer: KSPlayerLayer?
    private var metadataTask: Task<Void, Never>?
    private var lyricSeekTask: Task<Void, Never>?
    private var lifecycleTokens: [Any] = []
    private var remoteTargets: [(MPRemoteCommand, Any)] = []
    private var hasConfirmedResumeTimeline = false
    private var hasClearedResumeOnCompletion = false
    private var lastResumeSaveAt: Date = .distantPast
    private var lastNowPlayingPushAt: Date = .distantPast
    private var pendingInitialStart = 0.0
    private var stopped = false
    var onQueueChange: ((OrderedPlaybackQueue<TVAudioTrackRequest>) -> Void)?

    static let availableRates: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0, 0.5]

    init(
        requests: [TVAudioTrackRequest],
        startingIndex: Int = 0,
        initialRepeatMode: RepeatMode = .off,
        initialShuffleEnabled: Bool = false,
        onQueueChange: ((OrderedPlaybackQueue<TVAudioTrackRequest>) -> Void)? = nil,
        resumeStore: LocalPlaybackResumeStore = .shared,
        tagSession: URLSession = .shared,
        managesEngine: Bool = true,
        sleepTimer: PlaybackSleepTimer = .shared
    ) {
        var initialQueue = OrderedPlaybackQueue(requests: requests, startingIndex: startingIndex)
        initialQueue.repeatMode = initialRepeatMode
        if initialShuffleEnabled {
            initialQueue.setShuffleEnabled(true)
        }
        self.queue = initialQueue
        self.onQueueChange = onQueueChange
        self.resumeStore = resumeStore
        self.tagSession = tagSession
        self.managesEngine = managesEngine
        self.sleepTimer = sleepTimer
        super.init()
        if let current = queue.current {
            applyInitialMetadataState(for: current)
        }
        installLifecycleObservers()
    }

    var currentTrack: TVAudioTrackRequest? { queue.current }

    var displayedLyricID: Int? { pendingLyricSeekID ?? activeLyricID }

    var activeLyricIndex: Int? {
        guard let id = displayedLyricID else { return nil }
        return lyricLines.firstIndex(where: { $0.id == id })
    }

    var hasTimedLyrics: Bool {
        lyricLines.contains(where: { $0.seconds != nil && !$0.text.isEmpty })
    }

    func start() {
        guard !stopped, let current = queue.current else { return }
        if managesEngine {
            configureAudioSession()
            installRemoteCommandsIfNeeded()
        }
        sleepTimer.registerPauseHandler(owner: sleepOwner) { [weak self] in
            self?.pauseForSleepTimer()
        }
        loadTrack(current, startAt: current.initialPosition)
    }

    func stop() {
        guard !stopped else { return }
        stopped = true
        sleepTimer.clearPauseHandler(owner: sleepOwner)
        metadataTask?.cancel()
        metadataTask = nil
        lyricSeekTask?.cancel()
        lyricSeekTask = nil
        if !hasClearedResumeOnCompletion {
            saveCurrentResume(force: true)
        }
        teardownLayer()
        removeLifecycleObservers()
        if managesEngine {
            removeRemoteCommands()
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        }
    }

    func pauseForSleepTimer() {
        guard !stopped else { return }
        if let layer = playerLayer {
            layer.pause()
            isPlaying = false
            saveCurrentResume(force: true)
        }
        if managesEngine {
            removeRemoteCommands()
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        }
    }

    func togglePlayback() {
        guard !stopped else { return }
        if let layer = playerLayer {
            if isPlaying {
                layer.pause()
                isPlaying = false
                saveCurrentResume(force: true)
            } else {
                if managesEngine { installRemoteCommandsIfNeeded() }
                layer.play()
                layer.player.playbackRate = playbackRate
                isPlaying = true
            }
            pushNowPlaying()
        } else if let current = queue.current {
            loadTrack(current, startAt: elapsedSeconds)
        }
    }

    func restartFromBeginning() {
        hasClearedResumeOnCompletion = false
        seek(toSeconds: 0)
        if let layer = playerLayer, !isPlaying {
            layer.play()
            layer.player.playbackRate = playbackRate
            isPlaying = true
            pushNowPlaying()
        }
    }

    func seek(toSeconds target: Double) {
        guard !stopped, target.isFinite else { return }
        let upper = durationSeconds > 0 ? durationSeconds : max(target, 0)
        let clamped = min(max(target, 0), upper)
        hasClearedResumeOnCompletion = false
        elapsedSeconds = clamped
        updateActiveLyric(at: clamped)
        if let layer = playerLayer, layer.player.isReadyToPlay, layer.player.seekable {
            layer.seek(time: clamped, autoPlay: isPlaying) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.saveCurrentResume(force: true)
                    self?.pushNowPlaying()
                }
            }
        } else if let current = queue.current {
            loadTrack(current, startAt: clamped)
        }
    }

    func seekToLyric(_ line: AudioLyricLine) {
        guard let seconds = line.seconds else { return }
        lyricSeekTask?.cancel()
        seek(toSeconds: seconds)
        pendingLyricSeekID = line.id
        lyricSeekTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.pendingLyricSeekID = nil
        }
    }

    func jump(by delta: Int) {
        pendingLyricSeekID = nil
        seek(toSeconds: elapsedSeconds + Double(delta))
    }

    func cyclePlaybackRate() {
        let next: Float = {
            if let idx = Self.availableRates.firstIndex(where: { abs($0 - playbackRate) < 0.01 }) {
                return Self.availableRates[(idx + 1) % Self.availableRates.count]
            }
            return 1.0
        }()
        setPlaybackRate(next)
    }

    func setPlaybackRate(_ rate: Float) {
        guard rate.isFinite, rate > 0 else { return }
        playbackRate = min(max(rate, 0.5), 2.0)
        playerLayer?.player.playbackRate = playbackRate
        pushNowPlaying()
    }

    func cycleRepeatMode() {
        queue.repeatMode = queue.repeatMode.nextMode
    }

    func toggleShuffle() {
        queue.setShuffleEnabled(!queue.shuffleEnabled)
    }

    @discardableResult
    func playNext() -> Bool {
        if !hasClearedResumeOnCompletion {
            saveCurrentResume(force: true)
        }
        guard let next = queue.advance(afterPlaybackEnded: false) else { return false }
        var fresh = next
        fresh.initialPosition = 0
        loadTrack(fresh, startAt: 0)
        return true
    }

    @discardableResult
    func playPrevious() -> Bool {
        switch queue.previousAction(elapsedSeconds: elapsedSeconds) {
        case .unavailable:
            return false
        case .restartCurrent:
            restartFromBeginning()
            return true
        case .previous:
            if !hasClearedResumeOnCompletion {
                saveCurrentResume(force: true)
            }
            guard let prev = queue.retreat() else { return false }
            var fresh = prev
            fresh.initialPosition = 0
            loadTrack(fresh, startAt: 0)
            return true
        }
    }

    func selectTrack(id: UUID) {
        if !hasClearedResumeOnCompletion {
            saveCurrentResume(force: true)
        }
        guard let target = queue.select(id: id) else { return }
        let timeline = TVAudioFolderQueueBuilder.savedResumeTimeline(
            for: target.resumeKey,
            playsFromBeginning: false,
            resumeStore: resumeStore
        )
        var next = target
        next.initialPosition = timeline?.position ?? 0
        next.durationSeconds = timeline?.duration ?? target.durationSeconds
        loadTrack(next, startAt: next.initialPosition)
    }

    func removeTrack(id: UUID) {
        switch queue.remove(id: id) {
        case .unchanged:
            break
        case .play(let replacement):
            var next = replacement
            next.initialPosition = 0
            loadTrack(next, startAt: 0)
        case .stop:
            teardownLayer()
            isPlaying = false
            didFinishQueue = true
        }
    }

    func append(_ requests: [TVAudioTrackRequest]) {
        guard !requests.isEmpty else { return }
        queue.append(requests)
    }

    func insertNext(_ requests: [TVAudioTrackRequest]) {
        guard !requests.isEmpty else { return }
        queue.insertNext(requests)
    }

    func moveTrack(fromOffsets source: IndexSet, toOffset destination: Int) {
        queue.move(fromOffsets: source, toOffset: destination)
    }

    func moveTrack(id: UUID, by offset: Int) {
        let ordered = queue.playbackOrder
        guard let index = ordered.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard ordered.indices.contains(target) else { return }
        let destination = offset > 0 ? target + 1 : target
        queue.move(fromOffsets: IndexSet(integer: index), toOffset: destination)
    }

    func clearQueue() {
        queue.clear()
        teardownLayer()
        isPlaying = false
        didFinishQueue = true
    }

    func handleNaturalTrackCompletion() {
        hasClearedResumeOnCompletion = true
        if let key = queue.current?.resumeKey {
            let finalDuration = durationSeconds > 0 ? durationSeconds : (queue.current?.durationSeconds ?? 0)
            if finalDuration > 0 {
                _ = resumeStore.save(
                    key: key,
                    position: finalDuration,
                    duration: finalDuration,
                    audioTrackID: nil,
                    subtitleTrackID: nil,
                    subtitlesDisabled: false
                )
            }
        }
        if sleepTimer.handleCurrentItemCompleted() {
            isPlaying = false
            didFinishQueue = true
            return
        }
        guard let next = queue.advance(afterPlaybackEnded: true) else {
            isPlaying = false
            didFinishQueue = true
            pushNowPlaying()
            return
        }
        var fresh = next
        fresh.initialPosition = 0
        loadTrack(fresh, startAt: 0)
    }

    func saveCurrentResume(force: Bool) {
        guard hasConfirmedResumeTimeline,
              !hasClearedResumeOnCompletion,
              let key = queue.current?.resumeKey,
              durationSeconds.isFinite, durationSeconds > 0 else {
            return
        }
        let now = Date()
        if !force, now.timeIntervalSince(lastResumeSaveAt) < 2 {
            return
        }
        lastResumeSaveAt = now
        _ = resumeStore.save(
            key: key,
            position: elapsedSeconds,
            duration: durationSeconds,
            audioTrackID: nil,
            subtitleTrackID: nil,
            subtitlesDisabled: false
        )
    }

    // MARK: - KSPlayerLayerDelegate

    nonisolated func player(layer: KSPlayerLayer, state: KSPlayerState) {
        Task { @MainActor [weak self] in
            guard let self, self.playerLayer === layer, !self.stopped else { return }
            self.isPlaying = layer.player.isPlaying
            switch state {
            case .initialized, .preparing, .buffering:
                self.isLoading = true
            case .readyToPlay, .bufferFinished:
                self.isLoading = false
                if self.pendingInitialStart <= 0 {
                    self.hasConfirmedResumeTimeline = true
                }
            case .paused, .playedToTheEnd, .error:
                self.isLoading = false
            }
            self.pushNowPlaying()
        }
    }

    nonisolated func player(layer: KSPlayerLayer, currentTime: TimeInterval, totalTime: TimeInterval) {
        Task { @MainActor [weak self] in
            guard let self, self.playerLayer === layer, !self.stopped else { return }
            if totalTime.isFinite, totalTime > 0, self.durationSeconds <= 0 || abs(self.durationSeconds - totalTime) > 0.5 {
                self.durationSeconds = totalTime
            }
            if currentTime.isFinite, currentTime >= 0 {
                self.elapsedSeconds = currentTime
                self.isLoading = false
                self.isPlaying = layer.player.isPlaying
                if !self.hasConfirmedResumeTimeline {
                    if self.pendingInitialStart <= 0 || currentTime >= max(0, self.pendingInitialStart - 2.0) {
                        self.hasConfirmedResumeTimeline = true
                    }
                }
                if let pendingID = self.pendingLyricSeekID,
                   let pendingSec = self.lyricLines.first(where: { $0.id == pendingID })?.seconds,
                   abs(currentTime - pendingSec) < 1.2 {
                    self.pendingLyricSeekID = nil
                }
                self.updateActiveLyric(at: currentTime)
                self.saveCurrentResume(force: false)
                if Date().timeIntervalSince(self.lastNowPlayingPushAt) >= 1 {
                    self.pushNowPlaying()
                }
            }
        }
    }

    nonisolated func player(layer: KSPlayerLayer, finish error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.playerLayer === layer, !self.stopped else { return }
            self.isLoading = false
            if let error {
                self.isPlaying = false
                self.errorMessage = error.localizedDescription
                self.pushNowPlaying()
            } else {
                self.handleNaturalTrackCompletion()
            }
        }
    }

    nonisolated func player(layer: KSPlayerLayer, bufferedCount: Int, consumeTime: TimeInterval) {}

    // MARK: - Private Loading & Metadata

    private func loadTrack(_ item: TVAudioTrackRequest, startAt: Double) {
        metadataTask?.cancel()
        lyricSeekTask?.cancel()
        pendingLyricSeekID = nil
        teardownLayer()
        didFinishQueue = false
        hasClearedResumeOnCompletion = false
        pendingInitialStart = max(0, startAt)
        hasConfirmedResumeTimeline = pendingInitialStart == 0
        lastResumeSaveAt = .distantPast
        elapsedSeconds = pendingInitialStart
        durationSeconds = item.durationSeconds ?? 0
        errorMessage = nil
        isLoading = managesEngine
        applyInitialMetadataState(for: item)

        metadataTask = Task { [weak self] in
            guard let self else { return }
            await self.resolveMetadataAndLyrics(for: item)
        }

        guard managesEngine else { return }
        KSOptions.firstPlayerType = KSMEPlayer.self
        KSOptions.secondPlayerType = KSMEPlayer.self
        let options = KSOptions()
        options.registerRemoteControll = false
        options.startPlayTime = pendingInitialStart
        options.startPlayRate = playbackRate
        options.isAccurateSeek = true
        options.probesize = 2 * 1024 * 1024
        options.maxAnalyzeDuration = 2_000_000
        options.formatContextOptions["seekable"] = 1
        if item.allowsSelfSignedCertificates {
            options.formatContextOptions["tls_verify"] = "0"
        }
        let layer = KSPlayerLayer(url: item.url, isAutoPlay: true, options: options, delegate: self)
        playerLayer = layer
        isPlaying = true
        pushNowPlaying()
    }

    private func metadataTransportSession(for item: TVAudioTrackRequest) -> (session: URLSession, ownsLifecycle: Bool) {
        let shouldCreateSelfSigned = item.allowsSelfSignedCertificates
            && (tagSession === URLSession.shared || tagSession === TVDSMClient.sharedTransportSession)
        guard shouldCreateSelfSigned else {
            return (tagSession, false)
        }
        let hosts = Set([item.url.host, item.artworkURL?.host, item.subtitleLyricsURL?.host]
            .compactMap { $0?.lowercased() }
            .filter { !$0.isEmpty })
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        let delegate = TVAudioMetadataTrustDelegate(allowedHosts: hosts)
        return (URLSession(configuration: config, delegate: delegate, delegateQueue: nil), true)
    }

    private func applyInitialMetadataState(for item: TVAudioTrackRequest) {
        let baseTitle = queue.displayTitle(for: item, taggedTitle: nil)
        trackTitle = AudioDisplayText.simplified(baseTitle)
        trackSubtitle = "NAS 音频"
        formatBadge = item.fileExtension.isEmpty ? "AUDIO" : item.fileExtension.uppercased()
        artworkData = nil
        artworkImage = nil
        ambientPalette = .fallback
        lyricLines = []
        lyricCredits = []
        activeLyricID = nil
        lyricsSourceLabel = nil
    }

    private func resolveMetadataAndLyrics(for item: TVAudioTrackRequest) async {
        let resolvedSession = metadataTransportSession(for: item)
        let session = resolvedSession.session
        defer {
            if resolvedSession.ownsLifecycle {
                session.finishTasksAndInvalidate()
            }
        }
        async let loadedMetadata = AudioTrackMetadata.read(
            url: item.url,
            fileExtension: item.fileExtension,
            session: session
        )
        async let sidecarData: Data? = {
            guard let lrcURL = item.subtitleLyricsURL else { return nil }
            return try? await session.data(from: lrcURL).0
        }()
        async let folderArtData: Data? = {
            guard let artworkURL = item.artworkURL else { return nil }
            guard let (data, response) = try? await session.data(from: artworkURL),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  data.count <= 8 * 1_024 * 1_024 else {
                return nil
            }
            return data
        }()

        let metadata = await loadedMetadata
        let lrcRaw = await sidecarData
        let fallbackArtRaw = metadata.artwork == nil ? await folderArtData : nil
        guard !Task.isCancelled, queue.current?.id == item.id, !stopped else { return }

        let chosenTitle = queue.displayTitle(for: item, taggedTitle: metadata.title)
        trackTitle = AudioDisplayText.simplified(chosenTitle)
        let details = [metadata.artist, metadata.album]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map(AudioDisplayText.simplified)
        trackSubtitle = details.isEmpty ? "NAS 音频" : details.joined(separator: " · ")

        var badgeParts: [String] = []
        if !item.fileExtension.isEmpty { badgeParts.append(item.fileExtension.uppercased()) }
        if let rate = metadata.sampleRate, rate > 0 {
            badgeParts.append(String(format: "%.1f kHz", rate / 1_000))
        }
        formatBadge = badgeParts.isEmpty ? "AUDIO" : badgeParts.joined(separator: " · ")

        var credits: [String] = []
        if let text = metadata.lyricist?.audioTagText { credits.append("词：" + AudioDisplayText.simplified(text)) }
        if let text = metadata.composer?.audioTagText { credits.append("曲：" + AudioDisplayText.simplified(text)) }
        if let text = metadata.arranger?.audioTagText { credits.append("编曲：" + AudioDisplayText.simplified(text)) }
        lyricCredits = credits

        if let data = metadata.artwork ?? fallbackArtRaw, let decoded = Self.decodeCoverImage(from: data) {
            artworkData = data
            artworkImage = decoded
            ambientPalette = AudioArtworkPalette.extract(from: decoded)
        }
        if durationSeconds <= 0, let taggedDuration = metadata.duration, taggedDuration > 0 {
            durationSeconds = taggedDuration
        }

        let sidecarLines: [AudioLyricLine] = lrcRaw.map { raw in
            if let unwrapped = AudioStationClient.unwrapLyricsJSON(raw) {
                return AudioLyricsParser.parse(unwrapped)
            }
            return AudioLyricsParser.parse(raw)
        } ?? []
        var presentation = AudioLyricsPresentation()
        if metadata.lyrics.contains(where: { $0.seconds != nil && !$0.text.isEmpty }) {
            presentation.setLines(metadata.lyrics)
            lyricsSourceLabel = "内嵌歌词"
        } else if !sidecarLines.isEmpty {
            presentation.setLines(sidecarLines)
            lyricsSourceLabel = "旁路 LRC"
        } else if !metadata.lyrics.isEmpty {
            presentation.setLines(metadata.lyrics)
            lyricsSourceLabel = "内嵌歌词"
        } else if let query = AudioLyricsQuery(
            filename: item.title,
            fileExtension: item.fileExtension,
            title: chosenTitle,
            artist: metadata.artist,
            album: metadata.album,
            duration: durationSeconds > 0 ? durationSeconds : nil
        ) {
            if let online = await LRCLIBClient().lyrics(for: query),
               !Task.isCancelled,
               queue.current?.id == item.id {
                presentation.setLines(online.lines, online: true)
                lyricsSourceLabel = "LRCLIB"
            }
        }
        lyricLines = presentation.lines
        updateActiveLyric(at: elapsedSeconds)
        pushNowPlaying()
    }

    private static func decodeCoverImage(from data: Data) -> UIImage? {
        if let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
           let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
               kCGImageSourceCreateThumbnailFromImageAlways: true,
               kCGImageSourceCreateThumbnailWithTransform: true,
               kCGImageSourceThumbnailMaxPixelSize: 1_200,
           ] as CFDictionary) {
            return UIImage(cgImage: cgImage)
        }
        return UIImage(data: data)
    }

    private func updateActiveLyric(at seconds: Double) {
        guard !lyricLines.isEmpty else {
            if activeLyricID != nil { activeLyricID = nil }
            return
        }
        let nextID = lyricLines.last(where: { line in
            guard let start = line.seconds else { return false }
            return seconds >= start
        })?.id
        if activeLyricID != nextID {
            activeLyricID = nextID
        }
    }

    private func teardownLayer() {
        playerLayer?.delegate = nil
        playerLayer?.stop()
        playerLayer = nil
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    private func installLifecycleObservers() {
        let center = NotificationCenter.default
        for name in [UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification] {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.saveCurrentResume(force: true)
                }
            }
            lifecycleTokens.append(token)
        }
    }

    private func removeLifecycleObservers() {
        let center = NotificationCenter.default
        for token in lifecycleTokens {
            center.removeObserver(token)
        }
        lifecycleTokens.removeAll()
    }

    private func installRemoteCommandsIfNeeded() {
        guard remoteTargets.isEmpty else { return }
        let center = MPRemoteCommandCenter.shared()
        let pairs: [(MPRemoteCommand, (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus)] = [
            (center.playCommand, { [weak self] _ in
                guard let self else { return .commandFailed }
                if !self.isPlaying { self.togglePlayback() }
                return .success
            }),
            (center.pauseCommand, { [weak self] _ in
                guard let self else { return .commandFailed }
                if self.isPlaying { self.togglePlayback() }
                return .success
            }),
            (center.togglePlayPauseCommand, { [weak self] _ in
                self?.togglePlayback()
                return .success
            }),
            (center.nextTrackCommand, { [weak self] _ in
                guard let self else { return .commandFailed }
                return self.playNext() ? .success : .noActionableNowPlayingItem
            }),
            (center.previousTrackCommand, { [weak self] _ in
                guard let self else { return .commandFailed }
                return self.playPrevious() ? .success : .noActionableNowPlayingItem
            }),
        ]
        for (command, handler) in pairs {
            command.isEnabled = true
            let token = command.addTarget { event in handler(event) }
            remoteTargets.append((command, token))
        }
        center.nextTrackCommand.isEnabled = queue.canGoNext
        center.previousTrackCommand.isEnabled = queue.canGoPrevious
    }

    private func removeRemoteCommands() {
        for (command, token) in remoteTargets {
            command.removeTarget(token)
        }
        remoteTargets.removeAll()
    }

    private func pushNowPlaying() {
        guard managesEngine else { return }
        lastNowPlayingPushAt = Date()
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: trackTitle,
            MPMediaItemPropertyArtist: trackSubtitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsedSeconds,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
        ]
        if durationSeconds > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = durationSeconds
        }
        if let image = artworkImage {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        let center = MPRemoteCommandCenter.shared()
        center.nextTrackCommand.isEnabled = queue.canGoNext
        center.previousTrackCommand.isEnabled = queue.canGoPrevious
    }
}

/// Borderless Spotify/Apple-Music-inspired tvOS button style for lyric lines and queue rows.
private struct TVStageRowButtonStyle: ButtonStyle {
    var accent: Color
    var selected: Bool
    var baseFill: Color = .clear

    func makeBody(configuration: Configuration) -> some View {
        TVStageRowFocusBody(configuration: configuration, accent: accent, selected: selected, baseFill: baseFill)
    }

    private struct TVStageRowFocusBody: View {
        let configuration: Configuration
        let accent: Color
        let selected: Bool
        let baseFill: Color
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(backgroundColor)
                        .overlay {
                            if isFocused {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(.white.opacity(0.45), lineWidth: 2)
                            }
                        }
                }
                .scaleEffect(configuration.isPressed ? 0.98 : (isFocused ? 1.015 : 1.0))
                .animation(.easeOut(duration: 0.16), value: isFocused)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        }

        private var backgroundColor: Color {
            if isFocused { return Color.white.opacity(0.18) }
            if selected { return accent.opacity(0.24) }
            return baseFill
        }
    }
}

/// Uncrowded single-line pill button style for bottom transport utilities & mode tabs.
private struct TVStagePillButtonStyle: ButtonStyle {
    var active: Bool = false
    var accent: Color = TVTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        TVStagePillFocusBody(configuration: configuration, active: active, accent: accent)
    }

    private struct TVStagePillFocusBody: View {
        let configuration: Configuration
        let active: Bool
        let accent: Color
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .fixedSize(horizontal: true, vertical: true)
                .lineLimit(1)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .foregroundStyle(isFocused ? Color.black : (active ? accent : Color.white.opacity(0.92)))
                .background {
                    Capsule(style: .continuous)
                        .fill(backgroundFill)
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(active && !isFocused ? accent.opacity(0.55) : Color.white.opacity(0.16), lineWidth: 1.5)
                        }
                }
                .shadow(color: isFocused ? Color.white.opacity(0.32) : .clear, radius: 14, y: 4)
                .scaleEffect(configuration.isPressed ? 0.96 : (isFocused ? 1.06 : 1.0))
                .animation(.easeOut(duration: 0.16), value: isFocused)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        }

        private var backgroundFill: Color {
            if isFocused { return .white }
            if active { return accent.opacity(0.18) }
            return Color.white.opacity(0.10)
        }
    }
}

/// Dedicated Apple TV 10-foot audio stage modeled after Spotify & Synology DS audio:
/// Cover Hero landing page, borderless Siri-Remote selectable Seekable Lyrics page, Queue drawer,
/// ambient album palette backdrop, and uncrowded full-width bottom transport controls.
struct TVAudioPlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var session: TVAudioPlaybackSession
    @State private var stageMode: TVAudioStageMode = .cover
    @State private var showingSleepTimerSheet = false
    @FocusState private var focusedID: String?

    init(
        requests: [TVAudioTrackRequest],
        startingIndex: Int,
        client: TVDSMClient?,
        initialRepeatMode: RepeatMode = .off,
        initialShuffleEnabled: Bool = false,
        onQueueChange: ((OrderedPlaybackQueue<TVAudioTrackRequest>) -> Void)? = nil
    ) {
        _session = StateObject(wrappedValue: TVAudioPlaybackSession(
            requests: requests,
            startingIndex: startingIndex,
            initialRepeatMode: initialRepeatMode,
            initialShuffleEnabled: initialShuffleEnabled,
            onQueueChange: onQueueChange,
            tagSession: client?.transportSession ?? .shared
        ))
    }

    var body: some View {
        ZStack {
            ambientBackdrop
                .ignoresSafeArea()

            VStack(spacing: 28) {
                topModeHeader

                stageContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                bottomControlDock
            }
            .padding(.horizontal, 80)
            .padding(.top, 42)
            .padding(.bottom, 44)
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .onAppear {
            focusedID = "transport.play"
            session.start()
        }
        .onDisappear {
            session.stop()
        }
        .onPlayPauseCommand {
            session.togglePlayback()
        }
        .onExitCommand {
            if stageMode != .cover {
                switchStage(to: .cover, focusTarget: "mode.cover")
            } else {
                session.stop()
                dismiss()
            }
        }
        .onChange(of: session.didFinishQueue) { finished in
            if finished {
                dismiss()
            }
        }
        .fullScreenCover(isPresented: $showingSleepTimerSheet) {
            TVAudioSleepTimerOverlay()
        }
    }

    // MARK: - Ambient Album Backdrop

    private var ambientBackdrop: some View {
        let palette = session.ambientPalette
        return ZStack {
            LinearGradient(
                colors: [
                    palette.primaryColor,
                    palette.secondaryColor,
                    Color(red: 0.03, green: 0.035, blue: 0.055),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [
                    palette.accentGlow.opacity(0.45),
                    Color.clear,
                ],
                center: stageMode == .cover ? UnitPoint(x: 0.30, y: 0.42) : UnitPoint(x: 0.18, y: 0.45),
                startRadius: 40,
                endRadius: 720
            )
            Color.black.opacity(0.32)
        }
        .animation(.easeInOut(duration: 0.6), value: palette)
        .animation(.easeInOut(duration: 0.4), value: stageMode)
    }

    // MARK: - Top Header & Mode Switcher

    private var topModeHeader: some View {
        HStack(spacing: 24) {
            HStack(spacing: 12) {
                Image(systemName: "waveform")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(session.ambientPalette.accentGlow)
                Text("正在播放")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.86))
                if let idx = session.queue.currentIndex {
                    Text("\(idx + 1) / \(session.queue.count)")
                        .font(.system(size: 19, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.68))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.10), in: Capsule())
                }
            }
            .frame(minWidth: 280, alignment: .leading)

            Spacer()

            HStack(spacing: 14) {
                modeTabButton(
                    "专辑封面",
                    symbol: "square.stack.fill",
                    mode: .cover,
                    id: "mode.cover"
                )
                modeTabButton(
                    lyricsTabTitle,
                    symbol: "quote.bubble.fill",
                    mode: .lyrics,
                    id: "mode.lyrics"
                )
                modeTabButton(
                    "播放列表 (\(session.queue.count))",
                    symbol: "list.bullet",
                    mode: .queue,
                    id: "mode.queue"
                )
            }

            Spacer()

            HStack(spacing: 14) {
                if session.isLoading {
                    ProgressView()
                        .tint(.white)
                }
                Button {
                    session.stop()
                    dismiss()
                } label: {
                    Label("返回", systemImage: "xmark")
                        .font(.system(size: 20, weight: .semibold))
                }
                .buttonStyle(TVStagePillButtonStyle())
                .focused($focusedID, equals: "mode.close")
                .accessibilityIdentifier("tv.audio.close")
            }
            .frame(minWidth: 280, alignment: .trailing)
        }
    }

    private var lyricsTabTitle: String {
        if let label = session.lyricsSourceLabel {
            return "歌词 · \(label)"
        }
        return "歌词"
    }

    private func modeTabButton(
        _ title: String,
        symbol: String,
        mode: TVAudioStageMode,
        id: String
    ) -> some View {
        let active = stageMode == mode
        return Button {
            switchStage(to: mode, focusTarget: focusDestination(for: mode))
        } label: {
            Label(title, systemImage: symbol)
                .font(.system(size: 21, weight: active ? .bold : .medium))
        }
        .buttonStyle(TVStagePillButtonStyle(active: active, accent: TVTheme.accent))
        .focused($focusedID, equals: id)
        .accessibilityIdentifier("tv.audio.\(id)")
    }

    private func switchStage(to mode: TVAudioStageMode, focusTarget: String? = nil) {
        withAnimation(.easeInOut(duration: 0.25)) {
            stageMode = mode
        }
        if let focusTarget {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 60_000_000)
                focusedID = focusTarget
            }
        }
    }

    private func focusDestination(for mode: TVAudioStageMode) -> String? {
        switch mode {
        case .cover:
            return "transport.play"
        case .lyrics:
            if let currentID = session.displayedLyricID,
               session.lyricLines.first(where: { $0.id == currentID })?.seconds != nil {
                return "lyric.\(currentID)"
            }
            if let firstTimed = session.lyricLines.first(where: { $0.seconds != nil }) {
                return "lyric.\(firstTimed.id)"
            }
            return "mode.lyrics"
        case .queue:
            if let current = session.currentTrack {
                return "queue.\(current.id.uuidString)"
            }
            return "mode.queue"
        }
    }

    // MARK: - Main Stage Views

    @ViewBuilder
    private var stageContent: some View {
        switch stageMode {
        case .cover:
            coverHeroStage
        case .lyrics:
            lyricsFullStage
        case .queue:
            queueFullStage
        }
    }

    private var coverHeroStage: some View {
        HStack(spacing: 72) {
            artworkHeroCard(size: 460, cornerRadius: 30)
                .scaleEffect(session.isPlaying ? 1.0 : 0.95)
                .shadow(color: session.ambientPalette.accentGlow.opacity(0.38), radius: 42, y: 20)
                .animation(.easeInOut(duration: 0.35), value: session.isPlaying)

            VStack(alignment: .leading, spacing: 20) {
                Text(session.trackTitle)
                    .font(.system(size: 50, weight: .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .accessibilityIdentifier("tv.audio.title")

                Text(session.trackSubtitle)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(2)

                HStack(spacing: 14) {
                    Text(session.formatBadge)
                        .font(.system(size: 20, weight: .semibold).monospacedDigit())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(.white.opacity(0.13), in: Capsule())

                    if let label = session.lyricsSourceLabel {
                        Text(label)
                            .font(.system(size: 19, weight: .medium))
                            .foregroundStyle(.white.opacity(0.82))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.09), in: Capsule())
                    }

                    if session.queue.repeatMode != .off || session.queue.shuffleEnabled {
                        Text([
                            session.queue.repeatMode == .off ? nil : repeatTitle,
                            session.queue.shuffleEnabled ? "随机" : nil,
                        ].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: 19, weight: .medium))
                            .foregroundStyle(TVTheme.accent)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(TVTheme.accent.opacity(0.16), in: Capsule())
                    }
                }

                if let errorMessage = session.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.red)
                        .lineLimit(2)
                } else {
                    coverLyricPreviewCard
                        .padding(.top, 8)
                }
            }
            .frame(maxWidth: 740, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var coverLyricPreviewCard: some View {
        if !session.lyricLines.isEmpty {
            let preview = currentAndNextLyricPreview
            Button {
                switchStage(to: .lyrics, focusTarget: focusDestination(for: .lyrics))
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("实时歌词", systemImage: "quote.bubble")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(TVTheme.accent)
                        Spacer()
                        Text("按确定展开并点选跳转 →")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.60))
                    }
                    Text(preview.current)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if let next = preview.next {
                        Text(next)
                            .font(.system(size: 22))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(TVStageRowButtonStyle(accent: session.ambientPalette.accentGlow,
                                                selected: false,
                                                baseFill: .white.opacity(0.08)))
            .focused($focusedID, equals: "cover.lyricsPreview")
            .accessibilityIdentifier("tv.audio.lyrics_preview")
        } else {
            HStack(spacing: 12) {
                Image(systemName: "music.note.list")
                    .foregroundStyle(.white.opacity(0.5))
                Text("暂无歌词，可在上方或底部切换“播放列表”")
                    .font(.system(size: 21))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(.top, 6)
        }
    }

    private var currentAndNextLyricPreview: (current: String, next: String?) {
        let nonEmpty = session.lyricLines.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let activeID = session.displayedLyricID,
           let idx = nonEmpty.firstIndex(where: { $0.id == activeID }) {
            let next = idx + 1 < nonEmpty.count ? nonEmpty[idx + 1].text : nil
            return (nonEmpty[idx].text, next)
        }
        return (nonEmpty.first?.text ?? "", nonEmpty.dropFirst().first?.text)
    }

    // MARK: - Selectable Seekable Lyrics Full Stage

    private var lyricsFullStage: some View {
        HStack(spacing: 64) {
            VStack(alignment: .leading, spacing: 20) {
                Button {
                    switchStage(to: .cover, focusTarget: "transport.play")
                } label: {
                    artworkHeroCard(size: 260, cornerRadius: 22)
                        .padding(6)
                }
                .buttonStyle(TVStageRowButtonStyle(accent: session.ambientPalette.accentGlow, selected: false))
                .focused($focusedID, equals: "lyrics.artworkBack")
                .accessibilityLabel("返回专辑封面")

                Text(session.trackTitle)
                    .font(.system(size: 32, weight: .bold))
                    .lineLimit(3)

                Text(session.trackSubtitle)
                    .font(.system(size: 23))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(2)

                HStack(spacing: 10) {
                    Text(session.formatBadge)
                        .font(.system(size: 18, weight: .semibold).monospacedDigit())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.12), in: Capsule())
                    if let label = session.lyricsSourceLabel {
                        Text(label)
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(.white.opacity(0.08), in: Capsule())
                    }
                }

                if !session.lyricCredits.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(session.lyricCredits, id: \.self) { credit in
                            Text(credit)
                                .font(.system(size: 18))
                                .foregroundStyle(.white.opacity(0.60))
                                .lineLimit(1)
                        }
                    }
                    .padding(.top, 4)
                }

                Spacer(minLength: 0)
            }
            .frame(width: 390, alignment: .leading)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    Text("歌词")
                        .font(.system(size: 28, weight: .bold))
                    if session.hasTimedLyrics {
                        Text("遥控器上下选词，按确定跳至此句")
                            .font(.system(size: 19))
                            .foregroundStyle(.white.opacity(0.56))
                    }
                    Spacer()
                    if (focusedID?.hasPrefix("lyric.") ?? false),
                       let currentID = session.displayedLyricID {
                        Button {
                            focusedID = "lyric.\(currentID)"
                        } label: {
                            Label("定位当前句", systemImage: "dot.scope")
                                .font(.system(size: 19, weight: .semibold))
                        }
                        .buttonStyle(TVStagePillButtonStyle(active: true, accent: TVTheme.accent))
                        .focused($focusedID, equals: "lyrics.syncNow")
                    }
                }

                lyricsPanel
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }

    @ViewBuilder
    private var lyricsPanel: some View {
        if session.lyricLines.isEmpty {
            VStack(spacing: 16) {
                Spacer()
                Image(systemName: "quote.bubble")
                    .font(.system(size: 56))
                    .foregroundStyle(.white.opacity(0.45))
                Text("当前曲目暂无歌词")
                    .font(.system(size: 26, weight: .semibold))
                Text("已支持同目录 LRC、内嵌歌词与 LRCLIB 在线匹配")
                    .font(.system(size: 21))
                    .foregroundStyle(.white.opacity(0.58))
                Spacer()
            }
            .frame(maxWidth: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        Color.clear.frame(height: 110)
                        ForEach(session.lyricLines) { line in
                            lyricRow(line)
                        }
                        Color.clear.frame(height: 140)
                    }
                    .padding(.horizontal, 10)
                }
                .onAppear {
                    if let targetID = session.displayedLyricID {
                        proxy.scrollTo(targetID, anchor: .center)
                    }
                }
                .onChange(of: session.displayedLyricID) { targetID in
                    guard let targetID, !(focusedID?.hasPrefix("lyric.") ?? false) else { return }
                    withAnimation(.easeInOut(duration: 0.30)) {
                        proxy.scrollTo(targetID, anchor: .center)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func lyricRow(_ line: AudioLyricLine) -> some View {
        let isCurrent = line.id == session.displayedLyricID
        let rowFocusID = "lyric.\(line.id)"
        let isRowFocused = focusedID == rowFocusID
        let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)

        if !text.isEmpty, let seconds = line.seconds {
            Button {
                session.seekToLyric(line)
            } label: {
                HStack(spacing: 18) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(isCurrent ? TVTheme.accent : Color.clear)
                        .frame(width: 5, height: isCurrent ? 34 : 24)

                    Text(text)
                        .font(.system(size: isCurrent ? 38 : (isRowFocused ? 31 : 28),
                                      weight: isCurrent ? .bold : (isRowFocused ? .semibold : .medium)))
                        .foregroundStyle(isCurrent || isRowFocused ? Color.white : Color.white.opacity(0.46))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if isRowFocused || isCurrent {
                        HStack(spacing: 6) {
                            if isRowFocused {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 14))
                            }
                            Text(clockText(seconds))
                                .font(.system(size: 20, weight: .semibold).monospacedDigit())
                        }
                        .foregroundStyle(isRowFocused ? Color.white : TVTheme.accent.opacity(0.9))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white.opacity(isRowFocused ? 0.16 : 0.08), in: Capsule())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .buttonStyle(TVStageRowButtonStyle(accent: session.ambientPalette.accentGlow, selected: isCurrent))
            .id(line.id)
            .focused($focusedID, equals: rowFocusID)
            .accessibilityIdentifier("tv.audio.lyric.\(line.id)")
        } else if !text.isEmpty {
            Text(text)
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 41)
                .padding(.vertical, 10)
                .id(line.id)
        }
    }

    // MARK: - Queue Stage

    private var queueFullStage: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                Text("正在播放列表")
                    .font(.system(size: 32, weight: .bold))
                Text("共 \(session.queue.count) 首")
                    .font(.system(size: 22))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Text("选中切歌 · 长按确定可从队列移除")
                    .font(.system(size: 19))
                    .foregroundStyle(.white.opacity(0.55))
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(session.queue.playbackOrder.enumerated()), id: \.element.id) { index, item in
                            let isCurrent = item.id == session.currentTrack?.id
                            Button {
                                session.selectTrack(id: item.id)
                            } label: {
                                HStack(spacing: 20) {
                                    Text(String(format: "%02d", index + 1))
                                        .font(.system(size: 22, weight: .semibold).monospacedDigit())
                                        .foregroundStyle(isCurrent ? TVTheme.accent : .white.opacity(0.48))
                                        .frame(width: 48, alignment: .trailing)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(AudioDisplayText.simplified((item.title as NSString).deletingPathExtension))
                                            .font(.system(size: 26, weight: isCurrent ? .bold : .medium))
                                            .foregroundStyle(isCurrent ? TVTheme.accent : .white)
                                            .lineLimit(1)
                                        if !item.fileExtension.isEmpty {
                                            Text(item.fileExtension.uppercased())
                                                .font(.system(size: 17, weight: .medium))
                                                .foregroundStyle(.white.opacity(0.52))
                                        }
                                    }

                                    Spacer()

                                    if let duration = item.durationSeconds, duration > 0 {
                                        Text(clockText(duration))
                                            .font(.system(size: 21).monospacedDigit())
                                            .foregroundStyle(.white.opacity(0.58))
                                    }

                                    if isCurrent {
                                        Label(session.isPlaying ? "正在播放" : "已暂停",
                                              systemImage: session.isPlaying ? "speaker.wave.2.fill" : "pause.fill")
                                            .font(.system(size: 19, weight: .semibold))
                                            .foregroundStyle(TVTheme.accent)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 6)
                                            .background(TVTheme.accent.opacity(0.16), in: Capsule())
                                    }
                                }
                                .padding(.horizontal, 24)
                                .padding(.vertical, 14)
                            }
                            .buttonStyle(TVStageRowButtonStyle(accent: TVTheme.accent, selected: isCurrent))
                            .id(item.id)
                            .contextMenu {
                                if index > 0 {
                                    Button("上移一位") {
                                        session.moveTrack(id: item.id, by: -1)
                                    }
                                }
                                if index + 1 < session.queue.count {
                                    Button("下移一位") {
                                        session.moveTrack(id: item.id, by: 1)
                                    }
                                }
                                Button("从队列移除", role: .destructive) {
                                    session.removeTrack(id: item.id)
                                }
                                if session.queue.count > 1 {
                                    Button("清空队列", role: .destructive) {
                                        session.clearQueue()
                                    }
                                }
                            }
                            .focused($focusedID, equals: "queue.\(item.id.uuidString)")
                        }
                    }
                    .padding(.vertical, 6)
                }
                .onAppear {
                    if let currentID = session.currentTrack?.id {
                        proxy.scrollTo(currentID, anchor: .center)
                    }
                }
            }
        }
        .padding(32)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    // MARK: - Artwork Helper

    @ViewBuilder
    private func artworkHeroCard(size: CGFloat, cornerRadius: CGFloat) -> some View {
        ZStack {
            if let image = session.artworkImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                session.ambientPalette.accentGlow.opacity(0.32),
                                Color.white.opacity(0.08),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(.white.opacity(0.16), lineWidth: 1.5)
                    }
                    .overlay {
                        VStack(spacing: 14) {
                            Image(systemName: "music.note")
                                .font(.system(size: size * 0.28, weight: .light))
                                .foregroundStyle(.white.opacity(0.72))
                            if size >= 360 {
                                Text("暂无嵌入或目录封面")
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                        }
                    }
                    .frame(width: size, height: size)
            }
        }
    }

    // MARK: - Full-Width Uncrowded Bottom Control Dock

    private var bottomControlDock: some View {
        VStack(spacing: 18) {
            scrubberBar

            HStack(spacing: 24) {
                HStack(spacing: 14) {
                    dockPillButton(
                        title: repeatTitle,
                        symbol: session.queue.repeatMode == .one ? "repeat.1" : "repeat",
                        active: session.queue.repeatMode != .off,
                        id: "transport.repeat"
                    ) {
                        session.cycleRepeatMode()
                    }
                    dockPillButton(
                        title: "随机",
                        symbol: "shuffle",
                        active: session.queue.shuffleEnabled,
                        id: "transport.shuffle"
                    ) {
                        session.toggleShuffle()
                    }
                    dockPillButton(
                        title: "\(String(format: "%g", session.playbackRate))×",
                        symbol: "speedometer",
                        active: abs(session.playbackRate - 1.0) > 0.01,
                        id: "transport.rate"
                    ) {
                        session.cyclePlaybackRate()
                    }
                    dockPillButton(
                        title: "从头播放",
                        symbol: "arrow.counterclockwise",
                        active: false,
                        id: "transport.restart"
                    ) {
                        session.restartFromBeginning()
                    }
                    TVAudioSleepTimerDockPill(focusedID: $focusedID) {
                        showingSleepTimerSheet = true
                    }
                }

                Spacer(minLength: 20)

                HStack(spacing: 20) {
                    transportButton("上一曲", symbol: "backward.end.fill", id: "transport.prev",
                                    disabled: !session.queue.canGoPrevious) {
                        session.playPrevious()
                    }
                    transportButton("后退 15 秒", symbol: "gobackward.15", id: "transport.back15") {
                        session.jump(by: -15)
                    }
                    transportButton(session.isPlaying ? "暂停" : "播放",
                                    symbol: session.isPlaying ? "pause.fill" : "play.fill",
                                    id: "transport.play",
                                    emphasized: true) {
                        session.togglePlayback()
                    }
                    transportButton("前进 15 秒", symbol: "goforward.15", id: "transport.fwd15") {
                        session.jump(by: 15)
                    }
                    transportButton("下一曲", symbol: "forward.end.fill", id: "transport.next",
                                    disabled: !session.queue.canGoNext) {
                        session.playNext()
                    }
                }

                Spacer(minLength: 20)

                HStack(spacing: 14) {
                    dockPillButton(
                        title: stageMode == .lyrics ? "封面" : "歌词",
                        symbol: stageMode == .lyrics ? "photo" : "quote.bubble",
                        active: stageMode == .lyrics,
                        id: "transport.lyricsToggle"
                    ) {
                        let next: TVAudioStageMode = stageMode == .lyrics ? .cover : .lyrics
                        switchStage(to: next, focusTarget: focusDestination(for: next))
                    }
                    dockPillButton(
                        title: "列表 (\(session.queue.count))",
                        symbol: "list.bullet",
                        active: stageMode == .queue,
                        id: "transport.queue"
                    ) {
                        let next: TVAudioStageMode = stageMode == .queue ? .cover : .queue
                        switchStage(to: next, focusTarget: focusDestination(for: next))
                    }
                }
            }
        }
    }

    private var scrubberBar: some View {
        let fraction = session.durationSeconds > 0
            ? min(1, max(0, session.elapsedSeconds / session.durationSeconds))
            : 0
        let scrubberFocused = focusedID == "transport.scrubber"
        return VStack(spacing: 8) {
            GeometryReader { proxy in
                let fillWidth = max(0, proxy.size.width * fraction)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(scrubberFocused ? 0.34 : 0.20))
                        .frame(height: scrubberFocused ? 10 : 6)
                    Capsule()
                        .fill(scrubberFocused ? .white : TVTheme.accent)
                        .frame(width: fillWidth, height: scrubberFocused ? 10 : 6)
                    Circle()
                        .fill(.white)
                        .frame(width: scrubberFocused ? 24 : 14, height: scrubberFocused ? 24 : 14)
                        .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                        .offset(x: max(0, min(proxy.size.width - (scrubberFocused ? 24 : 14),
                                              fillWidth - (scrubberFocused ? 12 : 7))))
                }
                .frame(height: 24)
            }
            .frame(height: 24)
            .contentShape(Rectangle())
            .focusable()
            .focused($focusedID, equals: "transport.scrubber")
            .onMoveCommand { direction in
                switch direction {
                case .left:
                    session.jump(by: -10)
                case .right:
                    session.jump(by: 10)
                default:
                    break
                }
            }
            .accessibilityLabel("进度条，左右方向键快退或快进 10 秒")

            HStack {
                Text(clockText(session.elapsedSeconds))
                Spacer()
                if scrubberFocused {
                    Text("按左右键快进 / 快退 10 秒")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                }
                Text(session.durationSeconds > 0
                    ? "−" + clockText(max(0, session.durationSeconds - session.elapsedSeconds))
                    : "--:--")
            }
            .font(.system(size: 21, weight: .medium).monospacedDigit())
            .foregroundStyle(.white.opacity(0.72))
        }
    }

    private func transportButton(
        _ label: String,
        symbol: String,
        id: String,
        emphasized: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: emphasized ? 34 : 25, weight: .semibold))
                .frame(width: emphasized ? 86 : 64, height: emphasized ? 86 : 64)
        }
        .buttonStyle(TVPrimaryTransportButtonStyle(emphasized: emphasized))
        .disabled(disabled)
        .focused($focusedID, equals: id)
        .accessibilityLabel(label)
        .accessibilityIdentifier("tv.audio." + id)
    }

    private func dockPillButton(
        title: String,
        symbol: String,
        active: Bool,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 20, weight: .semibold))
        }
        .buttonStyle(TVStagePillButtonStyle(active: active, accent: TVTheme.accent))
        .focused($focusedID, equals: id)
        .accessibilityIdentifier("tv.audio." + id)
    }

    private var repeatTitle: String {
        switch session.queue.repeatMode {
        case .off: return "顺序"
        case .all: return "全循环"
        case .one: return "单曲"
        }
    }

    private func clockText(_ seconds: Double) -> String {
        let value = Int(seconds.isFinite ? max(0, seconds) : 0)
        return value >= 3600
            ? String(format: "%d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60)
            : String(format: "%02d:%02d", (value / 60) % 60, value % 60)
    }
}

private struct TVPrimaryTransportButtonStyle: ButtonStyle {
    let emphasized: Bool

    func makeBody(configuration: Configuration) -> some View {
        BodyView(configuration: configuration, emphasized: emphasized)
    }

    private struct BodyView: View {
        let configuration: Configuration
        let emphasized: Bool
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .foregroundStyle(foreground)
                .background {
                    Circle()
                        .fill(background)
                        .overlay {
                            Circle()
                                .strokeBorder(isFocused ? Color.white.opacity(0.65) : Color.white.opacity(0.14),
                                              lineWidth: isFocused ? 2.5 : 1)
                        }
                }
                .shadow(color: isFocused ? Color.white.opacity(0.36) : .clear, radius: 18, y: 6)
                .opacity(isEnabled ? 1 : 0.35)
                .scaleEffect(configuration.isPressed ? 0.94 : (isFocused ? 1.09 : 1.0))
                .animation(.easeOut(duration: 0.16), value: isFocused)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        }

        private var foreground: Color {
            if isFocused || emphasized { return .black }
            return .white
        }

        private var background: Color {
            if isFocused { return .white }
            if emphasized { return Color.white.opacity(0.92) }
            return Color.white.opacity(0.12)
        }
    }
}

private struct TVAudioSleepTimerDockPill: View {
    var focusedID: FocusState<String?>.Binding
    let openSheet: () -> Void
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        Button(action: openSheet) {
            Label(
                sleepTimer.compactBadgeText ?? "定时",
                systemImage: sleepTimer.isActive ? "moon.zzz.fill" : "moon.zzz"
            )
            .font(.system(size: 20, weight: .semibold).monospacedDigit())
        }
        .buttonStyle(TVStagePillButtonStyle(active: sleepTimer.isActive, accent: TVTheme.accent))
        .focused(focusedID, equals: "transport.sleepTimer")
        .accessibilityIdentifier("tv.audio.sleep_timer")
    }
}

private struct TVAudioSleepTimerOverlay: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("睡眠定时")
                        .font(.system(size: 42, weight: .bold))
                    Text("定时到达后将自动暂停播放并清理锁屏与控制中心状态（当前：\(sleepTimer.statusDescription)）")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("完成") { dismiss() }
                    .buttonStyle(TVStagePillButtonStyle())
            }

            VStack(spacing: 14) {
                timerRow(title: "关闭定时", subtitle: "保持连续播放当前队列", mode: .off)
                timerRow(title: "播完当前曲目后停止", subtitle: "本首播放结束后自动暂停，不切到下一首", mode: .afterCurrentItem)
                ForEach(SleepTimerMode.presetMinutes, id: \.self) { minutes in
                    timerRow(title: "\(minutes) 分钟后停止", subtitle: "倒计时结束后自动暂停", mode: .minutes(minutes))
                }
            }
            .frame(maxWidth: 820, alignment: .leading)

            Spacer()
        }
        .padding(70)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(TVTheme.background.ignoresSafeArea())
        .onExitCommand { dismiss() }
    }

    private func timerRow(title: String, subtitle: String, mode: SleepTimerMode) -> some View {
        let selected = sleepTimer.mode == mode
        return Button {
            sleepTimer.select(mode)
            dismiss()
        } label: {
            HStack(spacing: 20) {
                Image(systemName: selected ? "checkmark.circle.fill" : "moon.zzz")
                    .font(.system(size: 26))
                    .foregroundStyle(selected ? TVTheme.accent : .secondary)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 27, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if selected, case .minutes = mode, let badge = sleepTimer.compactBadgeText {
                    Text(badge)
                        .font(.system(size: 24, weight: .semibold).monospacedDigit())
                        .foregroundStyle(TVTheme.accent)
                }
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(TVStageRowButtonStyle(accent: TVTheme.accent, selected: selected, baseFill: Color.white.opacity(0.08)))
    }
}
