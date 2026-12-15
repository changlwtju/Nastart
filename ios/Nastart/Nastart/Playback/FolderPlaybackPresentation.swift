import AVKit
import MediaPlayer
import NetworkMedia
import SwiftUI

struct PlaybackAirPlayRouteButton: UIViewRepresentable {
    var prioritizesVideoDevices = false
    var accessibilityID: String? = nil

    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .white
        picker.activeTintColor = UIColor(AppTheme.accent)
        picker.prioritizesVideoDevices = prioritizesVideoDevices
        applyAccessibility(to: picker)
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.prioritizesVideoDevices = prioritizesVideoDevices
        uiView.activeTintColor = UIColor(AppTheme.accent)
        applyAccessibility(to: uiView)
    }

    private func applyAccessibility(to picker: AVRoutePickerView) {
        guard let accessibilityID else { return }
        picker.accessibilityIdentifier = accessibilityID
        for subview in picker.subviews where subview is UIButton {
            subview.accessibilityIdentifier = accessibilityID
        }
    }
}

@MainActor
struct PreparedFolderPlayback {
    let request: MediaPlaybackRequest
    let video: GreenfieldPlaybackLaunchRequest?

    init(_ request: MediaPlaybackRequest, lease: PlaybackProxyRouteLease? = nil) {
        self.request = request
        video = request.isAudioOnly ? nil : request.greenfieldPlaybackLaunchRequest(proxyRouteLease: lease)
    }
}

/// Owns the folder order and prepares each new item through the File Station entry point.
@MainActor
final class FolderPlaybackSession: ObservableObject, Identifiable {
    let id = UUID()
    @Published private(set) var audioTrack: AudioPlaybackTrack?
    @Published private(set) var active: PreparedFolderPlayback?
    @Published private(set) var isPreparing = false
    @Published var showsLoadError = false
    @Published private(set) var queue: MediaPlaybackQueue {
        didSet { onQueueChange?(queue) }
    }
    @Published private(set) var rowTitles: [UUID: String] = [:]
    @Published private(set) var rowDurations: [UUID: Int] = [:]
    @Published private var rendererCanChange = false
    @Published var audioPlaybackRate: Double = 1.0

    private let prepare: (MediaPlaybackRequest, Bool) async -> PreparedFolderPlayback?
    private let resumeStore: LocalPlaybackResumeStore
    private var probedRows: Set<UUID> = []
    private var task: Task<Void, Never>?
    private var remoteTargets: [(MPRemoteCommand, Any)] = []
    private var savedRemoteAvailability: (previous: Bool, next: Bool)?
    private var readClock: (() -> Double)?
    private var restart: (() -> Bool)?
    private var canReplaceRenderer: (() -> Bool)?
    private var changingSource = false
    private var restartDeadline: TimeInterval = 0
    private var deferredEnd: UUID?
    private var isRunning = false
    var onVideoSelected: (() -> Void)?
    var onAudioClosed: (() -> Void)?
    var onQueueChange: ((MediaPlaybackQueue) -> Void)?

    init(queue: MediaPlaybackQueue, initial: PreparedFolderPlayback,
         resumeStore: LocalPlaybackResumeStore = .shared,
         prepare: @escaping (MediaPlaybackRequest, Bool) async -> PreparedFolderPlayback?) {
        self.queue = queue
        active = initial
        self.resumeStore = resumeStore
        self.prepare = prepare
    }

    var canEditQueue: Bool { canClearQueue && !isPreparing }
    var canClearQueue: Bool { isRunning && (active == nil || rendererCanChange) }
    var canChangeModes: Bool { isRunning && !isPreparing && queue.count > 0 }
    var canGoPrevious: Bool { canEditQueue && queue.canGoPrevious }
    var canGoNext: Bool { canEditQueue && queue.canGoNext }
    var currentTitle: String? { queue.current.map { title(for: $0) } }

    func transportControls(from itemID: UUID, openQueue: @escaping () -> Void,
                           beforePrevious: @escaping () -> Void = {}) -> FolderTransportControls {
        FolderTransportControls(
            title: currentTitle ?? "",
            repeatMode: queue.repeatMode,
            cycleRepeat: isPreparing ? nil : { self.cycleRepeatMode() },
            previous: canGoPrevious ? {
                beforePrevious()
                self.previous(from: itemID)
            } : nil,
            next: canGoNext ? { self.next(from: itemID) } : nil,
            openQueue: openQueue
        )
    }

    func cycleRepeatMode() {
        guard isRunning, !isPreparing else { return }
        queue.repeatMode = queue.repeatMode.nextMode
        updateRemoteAvailability()
    }

    func setShuffleEnabled(_ enabled: Bool) {
        guard isRunning, !isPreparing else { return }
        queue.setShuffleEnabled(enabled)
        updateRemoteAvailability()
    }

    func select(id: UUID) {
        guard canEditQueue else { return }
        var candidate = queue
        if let request = candidate.select(id: id) {
            transition(to: request, queue: candidate, fromBeginning: id == queue.current?.id)
        }
    }

    func remove(id: UUID) {
        guard canEditQueue else { return }
        var candidate = queue
        switch candidate.remove(id: id) {
        case .unchanged:
            queue = candidate
            updateRemoteAvailability()
        case .play(let request):
            transition(to: request, queue: candidate)
        case .stop:
            stopCurrent(with: candidate)
        }
    }

    func append(_ requests: [MediaPlaybackRequest]) {
        guard canEditQueue, !requests.isEmpty else { return }
        var candidate = queue
        candidate.append(requests)
        queue = candidate
        updateRemoteAvailability()
    }

    func insertNext(_ requests: [MediaPlaybackRequest]) {
        guard canEditQueue, !requests.isEmpty else { return }
        var candidate = queue
        candidate.insertNext(requests)
        queue = candidate
        updateRemoteAvailability()
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        guard canEditQueue else { return }
        var candidate = queue
        candidate.move(fromOffsets: source, toOffset: destination)
        queue = candidate
        updateRemoteAvailability()
    }

    func clearQueue() {
        guard canClearQueue else { return }
        var empty = queue
        empty.clear()
        stopCurrent(with: empty)
    }

    func connect(itemID: UUID, clock: @escaping () -> Double, restart: @escaping () -> Bool,
                 canReplaceRenderer: @escaping () -> Bool = { true }) {
        guard accepts(itemID) else { return }
        readClock = clock
        self.restart = restart
        self.canReplaceRenderer = canReplaceRenderer
        rendererAvailable(itemID: itemID)
    }

    func previous(from itemID: UUID) {
        guard accepts(itemID), canGoPrevious else { return }
        let now = ProcessInfo.processInfo.systemUptime
        switch queue.previousAction(elapsedSeconds: readClock?() ?? 0, restartPending: now < restartDeadline) {
        case .unavailable: break
        case .restartCurrent:
            if restart?() == true { restartDeadline = now + 1 }
        case .previous:
            var candidate = queue
            if let request = candidate.retreat() {
                transition(to: request, queue: candidate, fromBeginning: request.id == queue.current?.id)
            }
        }
    }

    func next(from itemID: UUID) {
        guard accepts(itemID), canGoNext else { return }
        var candidate = queue
        if let request = candidate.advance() {
            transition(to: request, queue: candidate, fromBeginning: queue.isLast)
        }
    }

    func finished(itemID: UUID) {
        guard accepts(itemID), !isPreparing else { return }
        if PlaybackSleepTimer.shared.handleCurrentItemCompleted() {
            deferredEnd = nil
            return
        }
        var candidate = queue
        guard let request = candidate.advance(afterPlaybackEnded: true) else {
            deferredEnd = nil
            if audioTrack != nil {
                candidate.clear()
                stopCurrent(with: candidate)
            }
            return
        }
        guard rendererCanChange else { deferredEnd = itemID; return }
        deferredEnd = nil
        transition(to: request, queue: candidate,
                   fromBeginning: active?.request.isAudioOnly == true || queue.repeatMode == .one || queue.isLast)
    }

    func rendererAvailable(itemID: UUID) {
        guard accepts(itemID) else { return }
        let available = !changingSource && canReplaceRenderer?() == true
        if rendererCanChange != available { rendererCanChange = available }
        updateRemoteAvailability()
        if let deferredEnd { finished(itemID: deferredEnd) }
    }

    func sourceChangeUpdated(_ isChanging: Bool, itemID: UUID) {
        guard accepts(itemID) else { return }
        changingSource = isChanging
        rendererAvailable(itemID: itemID)
    }

    func handleVideoPictureInPictureClosed(itemID: UUID) -> Bool {
        guard accepts(itemID) else { return false }
        let pendingAdvance = deferredEnd == itemID
        rendererAvailable(itemID: itemID)
        return pendingAdvance && (isPreparing || active?.request.id != itemID)
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        let center = MPRemoteCommandCenter.shared()
        savedRemoteAvailability = (center.previousTrackCommand.isEnabled, center.nextTrackCommand.isEnabled)
        let previous = center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, let itemID = self.active?.request.id else { return }
                self.previous(from: itemID)
            }
            return .success
        }
        let next = center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, let itemID = self.active?.request.id else { return }
                self.next(from: itemID)
            }
            return .success
        }
        remoteTargets = [(center.previousTrackCommand, previous), (center.nextTrackCommand, next)]
        updateRemoteAvailability()
        if let active { recordMetadata(itemID: active.request.id, duration: active.request.totalDurationSeconds) }
        startActivePlayback()
    }

    func stop() {
        isRunning = false
        deferredEnd = nil
        task?.cancel()
        task = nil
        isPreparing = false
        if audioTrack == nil, let active, active.request.isAudioOnly {
            active.request.playbackTracker?.releasePreparedResources()
        }
        stopAudioTrack()
        resetRenderer()
        for (command, target) in remoteTargets { command.removeTarget(target) }
        remoteTargets.removeAll()
        if let savedRemoteAvailability {
            let center = MPRemoteCommandCenter.shared()
            center.previousTrackCommand.isEnabled = savedRemoteAvailability.previous
            center.nextTrackCommand.isEnabled = savedRemoteAvailability.next
        }
        savedRemoteAvailability = nil
        if let active { PlayerNowPlaying.clear(owner: active.request.id) }
    }

    func publishVideoNowPlaying(seconds: Double = 0, duration: Double = 0, rate: Double = 0) {
        guard isRunning, let active, active.video != nil else { return }
        recordMetadata(itemID: active.request.id, duration: duration)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: queue.displayTitle(taggedTitle: nil) ?? active.request.title,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: seconds,
            MPNowPlayingInfoPropertyPlaybackRate: rate
        ]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        PlayerNowPlaying.set(info, owner: active.request.id)
    }

    func recordMetadata(itemID: UUID, title: String? = nil, duration: Double? = nil) {
        guard accepts(itemID), let id = queue.current?.id else { return }
        if let title, rowTitles[id] != title { rowTitles[id] = title }
        if let duration { recordDuration(duration, for: id) }
    }

    func title(for item: MediaPlaybackRequest) -> String {
        if let title = rowTitles[item.id] { return title }
        let title = queue.displayTitle(for: item, taggedTitle: nil)
        return item.isAudioOnly ? AudioDisplayText.preferred(title) : title
    }

    func loadRowMetadata(for item: MediaPlaybackRequest) async {
        guard !probedRows.contains(item.id), rowDurations[item.id] == nil || (item.isAudioOnly && rowTitles[item.id] == nil)
        else { return }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 5
        let trust = FilePreviewTrustDelegate(trustedHost: item.url.host,
                                             allowsSelfSignedCertificates: item.allowsSelfSignedCertificates)
        let client = URLSession(configuration: config, delegate: trust, delegateQueue: nil)
        defer { client.invalidateAndCancel() }
        let metadata = await AudioTrackMetadata.read(url: item.url, fileExtension: item.fileExtensionHint, session: client)
        guard !Task.isCancelled, isRunning, queue.requests.contains(where: { $0.id == item.id }) else { return }
        probedRows.insert(item.id)
        if item.isAudioOnly, item.id != queue.current?.id, rowTitles[item.id] == nil {
            rowTitles[item.id] = AudioDisplayText.preferred(queue.displayTitle(for: item, taggedTitle: metadata.title))
        }
        if let duration = metadata.duration, rowDurations[item.id] == nil {
            recordDuration(duration, for: item.id)
        }
    }

    private func recordDuration(_ seconds: Double, for id: UUID) {
        guard seconds.isFinite, seconds > 0, let wholeSeconds = Int(exactly: seconds.rounded(.down)),
              rowDurations[id] != wholeSeconds else { return }
        rowDurations[id] = wholeSeconds
    }

    private func accepts(_ itemID: UUID) -> Bool {
        guard isRunning, let active else { return false }
        return active.request.id == itemID && active.request.episodeNavigationLoader == nil
    }

    private func updateRemoteAvailability() {
        guard !remoteTargets.isEmpty else { return }
        let center = MPRemoteCommandCenter.shared()
        center.previousTrackCommand.isEnabled = canGoPrevious
        center.nextTrackCommand.isEnabled = canGoNext
    }

    private func stopCurrent(with nextQueue: MediaPlaybackQueue) {
        task?.cancel()
        task = nil
        isPreparing = false
        deferredEnd = nil
        let wasAudio = audioTrack != nil
        stopAudioTrack()
        resetRenderer()
        active = nil
        queue = nextQueue
        updateRemoteAvailability()
        if wasAudio, nextQueue.count == 0 {
            stop()
            onAudioClosed?()
        }
    }

    private func stopAudioTrack() {
        audioTrack?.stop()
        audioTrack = nil
    }

    private func startActivePlayback() {
        guard let active else { return }
        if active.request.isAudioOnly {
            let track = AudioPlaybackTrack(
                request: active.request,
                folder: self,
                initialPlaybackRate: audioPlaybackRate,
                onPlaybackRateChanged: { [weak self] rate in
                    self?.audioPlaybackRate = rate
                },
                resumeStore: resumeStore
            )
            audioTrack = track
            track.start()
        } else {
            onVideoSelected?()
            publishVideoNowPlaying()
        }
    }

    private func resetRenderer() {
        restartDeadline = 0
        readClock = nil
        restart = nil
        canReplaceRenderer = nil
        changingSource = false
        if rendererCanChange { rendererCanChange = false }
        if let active { PlayerNowPlaying.clear(owner: active.request.id) }
    }

    private func transition(to request: MediaPlaybackRequest, queue nextQueue: MediaPlaybackQueue,
                            fromBeginning: Bool = false) {
        isPreparing = true
        deferredEnd = nil
        updateRemoteAvailability()
        task = Task { [weak self, prepare] in
            let prepared = await prepare(request, fromBeginning)
            guard let self, !Task.isCancelled else {
                prepared?.request.playbackTracker?.releasePreparedResources()
                return
            }
            defer {
                self.isPreparing = false
                self.task = nil
                self.updateRemoteAvailability()
            }
            guard let prepared else { self.showsLoadError = true; return }
            guard self.canClearQueue else {
                prepared.request.playbackTracker?.releasePreparedResources()
                return
            }
            self.stopAudioTrack()
            self.queue = nextQueue
            self.resetRenderer()
            self.active = prepared
            self.recordMetadata(itemID: prepared.request.id, duration: prepared.request.totalDurationSeconds)
            self.startActivePlayback()
        }
    }
}

@MainActor
final class AppPlaybackHost: ObservableObject {
    @Published private(set) var folder: FolderPlaybackSession?
    @Published private(set) var isAudioMinimized = false

    func open(_ folder: FolderPlaybackSession) {
        stop()
        folder.onAudioClosed = { [weak self, weak folder] in self?.stop(folder) }
        folder.onVideoSelected = { [weak self] in
            if self?.isAudioMinimized == true { self?.isAudioMinimized = false }
        }
        self.folder = folder
    }

    func openAudio(_ request: MediaPlaybackRequest) {
        let queue = MediaPlaybackQueue(requests: [request])
        open(FolderPlaybackSession(queue: queue, initial: PreparedFolderPlayback(request),
                                   prepare: { request, _ in PreparedFolderPlayback(request) }))
    }

    func minimizeAudio(_ folder: FolderPlaybackSession) {
        guard self.folder === folder, folder.audioTrack != nil else { return }
        isAudioMinimized = true
    }

    func expandAudio() {
        guard isAudioMinimized, folder?.audioTrack != nil else { return }
        isAudioMinimized = false
    }

    func stopAudio() {
        guard folder?.active?.request.isAudioOnly == true else { return }
        stop()
    }

    func stop(_ expectedFolder: FolderPlaybackSession? = nil) {
        guard let folder, expectedFolder == nil || folder === expectedFolder else { return }
        folder.onVideoSelected = nil
        folder.onAudioClosed = nil
        folder.stop()
        self.folder = nil
        isAudioMinimized = false
    }
}

private struct AppPlaybackHostKey: EnvironmentKey {
    static let defaultValue: AppPlaybackHost? = nil
}

extension EnvironmentValues {
    var appPlaybackHost: AppPlaybackHost? {
        get { self[AppPlaybackHostKey.self] }
        set { self[AppPlaybackHostKey.self] = newValue }
    }
}

/// Item ownership prevents late renderer callbacks from clearing a newer track.
enum PlayerNowPlaying {
    private static var owner: UUID?

    static func set(_ info: [String: Any], owner: UUID) {
        self.owner = owner
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    static func update(_ info: [String: Any], owner: UUID) {
        guard self.owner == owner else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    static func clear(owner: UUID) {
        guard self.owner == owner else { return }
        self.owner = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }
}

struct FolderPlaybackPresentation: View {
    @ObservedObject var playback: FolderPlaybackSession
    let close: () -> Void
    let minimizeVideo: (@escaping () -> Void) -> Void
    let minimizeAudio: () -> Void
    let restore: (@escaping (Bool) -> Void) -> Void
    let playbackScene: () -> UIWindowScene?
    @State private var showsLyrics = false
    @State private var showsQueue = false

    var body: some View {
        let item = playback.active
        ZStack {
            if let item {
                if let video = item.video {
                    GreenfieldVideoPlayerView(request: video, closePresentation: close,
                        minimizePresentation: minimizeVideo, restorePresentation: restore,
                        playbackScene: playbackScene, folderPlayback: playback, openQueue: openQueue)
                        .id(item.request.id)
                } else if let track = playback.audioTrack {
                    DedicatedAudioPlayerView(track: track, folderPlayback: playback,
                        minimizePresentation: minimizeAudio,
                        lyricsPresentation: $showsLyrics,
                        queuePresentation: $showsQueue)
                        .id(item.request.id)
                }
            } else if playback.queue.count > 0 {
                Color.black.ignoresSafeArea()
                Button("player.queue.title", action: openQueue)
                    .buttonStyle(.borderedProminent)
                Button(action: close) {
                    Image(systemName: "xmark").frame(width: 44, height: 44)
                }
                .accessibilityLabel(Text("action.done"))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if playback.isPreparing {
                ProgressView("devices.files.preparing_preview")
                    .tint(.white)
                    .foregroundStyle(.white)
                    .padding(14)
                    .background(.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 10))
                    .allowsHitTesting(false)
            }
        }
        .sheet(isPresented: Binding(get: { showsQueue && playback.active?.request.isAudioOnly != true },
                                    set: { if playback.active?.request.isAudioOnly != true { showsQueue = $0 } })) {
            NowPlayingListView(playback: playback)
        }
        .alert("player.load_failed", isPresented: Binding(
            get: { !showsQueue && playback.showsLoadError },
            set: { playback.showsLoadError = $0 }
        )) {
            Button("action.ok", role: .cancel) {}
        }
        .onChange(of: item?.request.id) { _ in
            if let active = playback.active {
                PlayerOrientationController.prepareForPresentation(active.video?.orientationMode ?? .automatic)
            }
        }
        .onChange(of: playback.queue.count) { count in
            if count == 0 { close() }
        }
    }

    private func openQueue() { showsQueue = true }
}
