import AVKit
import NetworkMedia
import SwiftUI

// Only the local, complete movie is attached to an external-capable player.
// Authentication, trust and range handling stay with the original reader.
final class AirPlayMovie {
    let file: URL
    private init(file: URL) { self.file = file }
    deinit { remove() }
    func remove() { try? FileManager.default.removeItem(at: file) }

    static func supports(_ request: MediaPlaybackRequest) -> Bool {
        guard request.source == .jellyfin || request.source == .dsmFile,
              ["mp4", "m4v", "mov"].contains(request.fileExtensionHint),
              request.timelineOffsetSeconds == 0, let count = request.byteLength, count > 0 else { return false }
        return AuthenticatedMediaStreamProxy.shared.ownsAirPlayOriginal(request.url)
    }

    static func prepare(_ request: MediaPlaybackRequest) async throws -> AirPlayMovie {
        guard supports(request), let count = request.byteLength else { throw URLError(.unsupportedURL) }
        let directory = FileManager.default.temporaryDirectory
        let capacity = try directory.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity
        if let capacity, Int64(capacity) - 128 * 1024 * 1024 < count {
            throw CocoaError(.fileWriteOutOfSpace)
        }
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        var read = URLRequest(url: request.url)
        read.setValue("bytes=0-", forHTTPHeaderField: "Range")
        let (temporary, response) = try await session.download(for: read)
        defer { try? FileManager.default.removeItem(at: temporary) }
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse, http.url == request.url,
              http.statusCode == 206,
              http.value(forHTTPHeaderField: "Content-Range") == "bytes 0-\(count - 1)/\(count)",
              try temporary.resourceValues(forKeys: [.fileSizeKey]).fileSize == Int(count)
        else { throw URLError(.badServerResponse) }
        let handle = try FileHandle(forReadingFrom: temporary)
        defer { try? handle.close() }
        guard try handle.read(upToCount: 8)?.suffix(4) == Data("ftyp".utf8) else {
            throw URLError(.cannotDecodeContentData)
        }
        let file = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(request.fileExtensionHint)
        try FileManager.default.moveItem(at: temporary, to: file)
        return AirPlayMovie(file: file)
    }
}

struct AirPlayReturnPoint {
    let start: Double
    let duration: Double
    var wantsPlayback: Bool
    private(set) var position: Double?

    mutating func sample(_ seconds: Double) {
        guard seconds.isFinite, seconds >= 0, seconds <= duration,
              seconds > 0 || start == 0 else { return }
        position = seconds
    }

    var seekTarget: Double? {
        guard let position, abs(position - start) > 0.1 else { return nil }
        return position
    }
}

@MainActor
final class VideoAirPlaySession: ObservableObject {
    enum Phase { case idle, preparing, ready, external, returning, failed, returned }
    @Published private(set) var phase = Phase.idle
    @Published private(set) var playing = false
    let player = AVPlayer()
    private var movie: AirPlayMovie?
    private var point: AirPlayReturnPoint?
    private var work: Task<Void, Never>?
    private var observation: NSKeyValueObservation?
    private weak var source: GreenfieldPlaybackControls?
    private var owner: UUID?
    private var routeAttemptStartedAt: TimeInterval?

    init() {
        player.allowsExternalPlayback = false
        player.appliesMediaSelectionCriteriaAutomatically = false
    }

    func start(_ request: MediaPlaybackRequest, controls: GreenfieldPlaybackControls) {
        guard work == nil, !controls.isVideoAirPlayHandoff,
              !PlaybackSleepTimer.shared.mode.isTimedCountdown,
              controls.canPersistResumeProgress, controls.isSeekable,
              !controls.isTransportBuffering, !controls.isPictureInPictureActive,
              !controls.isPictureInPictureStarting, let plan = controls.renderingPlanID else { return }
        let seconds = controls.preciseCurrentSeconds
        guard seconds.isFinite, seconds >= 0, seconds < controls.durationSeconds - 1 else {
            phase = .failed
            return
        }
        owner = plan
        source = controls
        point = AirPlayReturnPoint(start: seconds, duration: controls.durationSeconds, wantsPlayback: controls.wantsPlayback)
        controls.isVideoAirPlayHandoff = true
        controls.pauseWithoutReplay()
        phase = .preparing
        work = Task { [weak self] in
            do {
                let copy = try await AirPlayMovie.prepare(request)
                try Task.checkCancellation()
                let asset = AVURLAsset(url: copy.file)
                guard try await asset.load(.isPlayable),
                      try await !asset.loadTracks(withMediaType: .video).isEmpty,
                      abs(try await asset.load(.duration).seconds - controls.durationSeconds) < 1 else {
                    throw URLError(.cannotDecodeContentData)
                }
                let item = AVPlayerItem(asset: asset)
                let state = controls.runtimeState(orientationMode: request.initialOrientationMode)
                for kind in [AVMediaCharacteristic.audible, .legible] {
                    guard let group = try await asset.loadMediaSelectionGroup(for: kind) else { continue }
                    let audio = kind == .audible
                    let ordinal = audio ? state.audioTrackOrdinal : state.subtitleTrackOrdinal
                    if !audio && (state.subtitlesDisabled || state.activeExternalSubtitleURL != nil) {
                        item.select(nil, in: group)
                    } else if let ordinal, group.options.indices.contains(ordinal) {
                        item.select(group.options[ordinal], in: group)
                    }
                }
                try Task.checkCancellation()
                guard let self else { return }
                guard controls.renderingPlanID == plan else { throw URLError(.cancelled) }
                movie = copy
                player.isMuted = controls.isMuted
                player.replaceCurrentItem(with: item)
                let target = CMTime(seconds: seconds, preferredTimescale: 600)
                guard await player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero),
                      abs(player.currentTime().seconds - seconds) < 0.5 else { throw URLError(.cannotOpenFile) }
                try Task.checkCancellation()
                phase = .ready
                observation = player.observe(\.isExternalPlaybackActive, options: [.new]) { [weak self] _, _ in
                    Task { @MainActor in self?.routeChanged() }
                }
                player.allowsExternalPlayback = true
            } catch {
                if !Task.isCancelled { self?.finish(failed: true) }
            }
        }
    }

    // Some routes do not enable external video until the AVPlayer begins
    // playback. Only prime playback after the system reports AirPlay output,
    // and only when the source had an active playback intent.
    func sampleOutput() {
        guard phase == .ready || phase == .external else { return }
        if player.currentItem?.status == .failed || player.status == .failed ||
            source?.renderingPlanID != owner {
            finish(failed: true)
            return
        }
        routeChanged()
        if phase == .external {
            point?.sample(player.currentTime().seconds)
        } else if phase == .ready,
                  AVAudioSession.sharedInstance().currentRoute.outputs.contains(where: { $0.portType == .airPlay }),
                  point?.wantsPlayback == true {
            let now = ProcessInfo.processInfo.systemUptime
            if let startedAt = routeAttemptStartedAt {
                if now - startedAt >= 8 { finish(failed: true) }
            } else {
                routeAttemptStartedAt = now
                player.playImmediately(atRate: source?.rate ?? 1)
            }
        } else if phase == .ready, routeAttemptStartedAt != nil {
            finish(failed: true)
        }
    }

    private func routeChanged() {
        if player.isExternalPlaybackActive, phase == .ready {
            phase = .external
            source?.event("airplay_external_active")
            setPlaying(point?.wantsPlayback == true)
        } else if !player.isExternalPlaybackActive, phase == .external {
            finish()
        }
    }

    func setPlaying(_ play: Bool) {
        guard phase == .external else { return }
        point?.wantsPlayback = play
        playing = play
        if play { player.playImmediately(atRate: source?.rate ?? 1) }
        else { player.pause() }
    }

    func finish(failed: Bool = false, ended: Bool = false) {
        if ended, let duration = point?.duration { point?.sample(duration) }
        else if phase == .external { point?.sample(player.currentTime().seconds) }
        guard let snapshot = point else { return }
        point = nil
        work?.cancel()
        work = nil
        observation = nil
        routeAttemptStartedAt = nil
        player.pause()
        player.allowsExternalPlayback = false
        player.replaceCurrentItem(with: nil)
        movie?.remove()
        movie = nil
        phase = .returning
        guard let source, source.renderingPlanID == owner else {
            phase = failed ? .failed : .returned
            return
        }
        let shouldPlay = snapshot.wantsPlayback && !ended
        if ended { _ = PlaybackSleepTimer.shared.handleCurrentItemCompleted() }
        let finishRestoration: (Bool) -> Void = { [weak source, weak self] restored in
            guard let source else { return }
            source.isVideoAirPlayHandoff = false
            if shouldPlay && !source.wantsPlayback { source.togglePlayback() }
            let didFail = failed || !restored
            self?.phase = didFail ? .failed : .returned
            source.event(didFail ? "airplay_failed" : "airplay_local", metrics: [
                "position": String(source.preciseCurrentSeconds),
                "playing": String(shouldPlay)
            ])
        }
        if let target = snapshot.seekTarget {
            source.restoreAirPlayPosition(min(target, snapshot.duration - 0.1), completion: finishRestoration)
        } else {
            finishRestoration(true)
        }
    }
}

private struct AirPlayVideoSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> GreenfieldAVPlayerSurface.SurfaceView {
        let view = GreenfieldAVPlayerSurface.SurfaceView(frame: .zero)
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: GreenfieldAVPlayerSurface.SurfaceView, context: Context) {
        view.playerLayer.player = player
    }

    static func dismantleUIView(_ view: GreenfieldAVPlayerSurface.SurfaceView, coordinator: ()) {
        view.playerLayer.player = nil
    }
}

struct VideoAirPlayPanel: View {
    let request: MediaPlaybackRequest
    @ObservedObject var controls: GreenfieldPlaybackControls
    let close: () -> Void
    @StateObject private var output = VideoAirPlaySession()
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        ZStack {
            Color.black.opacity(0.94).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Text("player.airplay").font(.headline)
                    Text(request.title).lineLimit(2)
                    switch output.phase {
                    case .idle:
                        if AirPlayMovie.supports(request) {
                            Text("airplay.copy")
                            Text("airplay.tracks")
                            if sleepTimer.mode.isTimedCountdown { Text("airplay.timer") }
                            Button("airplay.prepare") { output.start(request, controls: controls) }
                                .buttonStyle(.borderedProminent)
                                .disabled(!controls.canPersistResumeProgress || !controls.isSeekable ||
                                          controls.isTransportBuffering || controls.isPictureInPictureActive ||
                                          controls.isPictureInPictureStarting || sleepTimer.mode.isTimedCountdown)
                        } else {
                            Text("airplay.unsupported")
                        }
                    case .preparing:
                        ProgressView("airplay.preparing")
                    case .ready, .external:
                        AirPlayVideoSurface(player: output.player).frame(height: 100)
                        Text(output.phase == .ready ? LocalizedStringKey("airplay.select") : LocalizedStringKey("airplay.active"))
                        PlaybackAirPlayRouteButton(prioritizesVideoDevices: true, accessibilityID: "playback.airplay.route")
                            .frame(width: 60, height: 60)
                        if output.phase == .external {
                            Button { output.setPlaying(!output.playing) } label: {
                                Image(systemName: output.playing ? "pause.fill" : "play.fill").font(.title)
                            }
                            .accessibilityLabel(output.playing ? Text("player.pause") : Text("player.play"))
                            Text("airplay.disconnect")
                        }
                    case .returning:
                        ProgressView("airplay.returning")
                    case .failed: Text("airplay.failed")
                    case .returned: Text("airplay.returned")
                    }
                    if output.phase != .external && output.phase != .returning {
                        Button("action.done") {
                            output.finish()
                            close()
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("playback.airplay.done")
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
                .padding(28)
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(.white)
        .onReceive(Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()) { _ in
            output.sampleOutput()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)) { note in
            guard let item = note.object as? AVPlayerItem, output.player.currentItem === item else { return }
            output.finish(failed: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
            guard let item = note.object as? AVPlayerItem, output.player.currentItem === item else { return }
            output.finish(ended: true)
        }
        .onChange(of: output.phase) { phase in
            if phase == .returned { close() }
        }
        .onDisappear { output.finish() }
    }
}
