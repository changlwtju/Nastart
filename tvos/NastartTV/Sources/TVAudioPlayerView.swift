import AVFoundation
import Combine
import CoreMedia
import CryptoKit
import ImageIO
import KSPlayer
import MediaPlayer
import NetworkMedia
import OSLog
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
enum TVAudioStagePreferences {
    static let particlesEnabledKey = "nastart.tv.audio.particles.enabled"
}

enum TVAudioStageMode: String, CaseIterable, Equatable {
    case cover
    case lyrics
    case queue
}

enum TVAudioAmbientParticlePolicy {
    static func shouldShow(particlesEnabled: Bool, hasArtwork: Bool) -> Bool {
        particlesEnabled && hasArtwork
    }

    static func shouldAnimate(
        particlesEnabled: Bool,
        hasArtwork: Bool,
        isPlaying: Bool,
        stageMode: TVAudioStageMode,
        showingOptions: Bool,
        showingOverlaySheet: Bool,
        scenePhase: ScenePhase,
        reducesMotion: Bool
    ) -> Bool {
        particlesEnabled
            && hasArtwork
            && isPlaying
            && stageMode == .cover
            && !showingOptions
            && !showingOverlaySheet
            && scenePhase == .active
            && !reducesMotion
    }
}

struct TVAudioAmbientParticle: Identifiable, Sendable {
    enum Wing: Sendable {
        case left
        case right
    }

    let id: Int
    let wing: Wing
    let baseXFraction: Double
    let radius: CGFloat
    let driftSpeed: Double
    let swayAmplitude: CGFloat
    let swayFrequency: Double
    let phaseOffset: Double
    let peakOpacity: Double
    let usesAccentTint: Bool

    static let defaultField: [TVAudioAmbientParticle] = (0..<28).map { index in
        let isLeft = index.isMultiple(of: 2)
        let slot = index / 2
        let u1 = Double((slot * 37 + (isLeft ? 11 : 23)) % 100) / 100.0
        let u2 = Double((slot * 53 + (isLeft ? 19 : 7)) % 100) / 100.0
        let u3 = Double((slot * 71 + 13) % 100) / 100.0
        let wingOffset = 0.035 + u1 * 0.185
        return TVAudioAmbientParticle(
            id: index,
            wing: isLeft ? .left : .right,
            baseXFraction: isLeft ? wingOffset : (1.0 - wingOffset),
            radius: CGFloat(3.0 + u3 * 4.5),
            driftSpeed: 0.011 + u1 * 0.011,
            swayAmplitude: CGFloat(6.0 + u2 * 10.0),
            swayFrequency: 0.28 + u3 * 0.22,
            phaseOffset: Double((index * 29) % 97) / 97.0,
            peakOpacity: 0.14 + u3 * 0.14,
            usesAccentTint: index % 3 == 0
        )
    }

    func position(in canvasSize: CGSize, elapsedTime: TimeInterval) -> (point: CGPoint, opacity: Double) {
        let raw = phaseOffset + elapsedTime * driftSpeed
        let progress = raw - floor(raw)
        // Smooth rise inside upper wing region (y: 0.64 -> 0.08), fading monotonically near bounds without flicker.
        let y = (0.64 - progress * 0.56) * canvasSize.height
        let envelope = sin(progress * .pi)
        let sway = sin(elapsedTime * swayFrequency + phaseOffset * .pi * 2) * swayAmplitude
        let rawX = baseXFraction * canvasSize.width + sway
        let minX: CGFloat = wing == .left ? canvasSize.width * 0.02 : canvasSize.width * 0.76
        let maxX: CGFloat = wing == .left ? canvasSize.width * 0.24 : canvasSize.width * 0.98
        let x = min(maxX, max(minX, rawX))
        return (CGPoint(x: x, y: y), peakOpacity * pow(max(0, envelope), 0.75))
    }
}

private final class TVAudioParticleClock {
    var elapsed: TimeInterval = 0
    var lastDate: Date?

    func time(at date: Date, animates: Bool) -> TimeInterval {
        if animates {
            if let lastDate {
                elapsed += max(0, min(0.1, date.timeIntervalSince(lastDate)))
            }
            self.lastDate = date
        } else {
            self.lastDate = nil
        }
        return elapsed
    }
}

struct TVAudioAmbientParticlesView: View {
    let accentColor: Color
    let canvasSize: CGSize
    let animates: Bool
    var fixedTime: TimeInterval? = nil
    @State private var clock = TVAudioParticleClock()

    var body: some View {
        Group {
            if let fixedTime {
                canvas(at: fixedTime)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animates)) { timeline in
                    canvas(at: clock.time(at: timeline.date, animates: animates))
                }
            }
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func canvas(at elapsedTime: TimeInterval) -> some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            for particle in TVAudioAmbientParticle.defaultField {
                let sample = particle.position(in: size, elapsedTime: elapsedTime)
                guard sample.opacity > 0.01 else { continue }
                let tint = particle.usesAccentTint ? accentColor : .white
                // Soft outer halo + gentle core without harsh contrast or strobe flash.
                let outerRadius = particle.radius * 2.1
                let outerRect = CGRect(
                    x: sample.point.x - outerRadius,
                    y: sample.point.y - outerRadius,
                    width: outerRadius * 2,
                    height: outerRadius * 2
                )
                context.fill(Path(ellipseIn: outerRect), with: .color(tint.opacity(sample.opacity * 0.36)))

                let coreRect = CGRect(
                    x: sample.point.x - particle.radius,
                    y: sample.point.y - particle.radius,
                    width: particle.radius * 2,
                    height: particle.radius * 2
                )
                context.fill(Path(ellipseIn: coreRect), with: .color(tint.opacity(sample.opacity)))
            }
        }
    }
}

/// Shared tvOS host so Audio Station, Navidrome, and NAS file browsing share one
/// background audio session and queue until explicitly stopped or replaced.
@MainActor
final class TVAudioPlaybackHost: ObservableObject {
    @Published private(set) var session: TVAudioPlaybackSession?
    @Published var isPresented = false
    @Published private(set) var dismissalCount = 0
    @Published private(set) var isActive = false
    @Published private(set) var isPlaying = false
    @Published private(set) var trackTitle = ""
    @Published private(set) var trackSubtitle = ""
    @Published private(set) var sourceTitle = ""
    @Published private(set) var activeSourceSongID: String?

    private var subscriptions: Set<AnyCancellable> = []

    func open(
        requests: [TVAudioTrackRequest],
        startingIndex: Int = 0,
        client: TVDSMClient? = nil,
        metadataSession: URLSession? = nil,
        initialRepeatMode: RepeatMode = .off,
        initialShuffleEnabled: Bool = false,
        sourceTitle: String,
        launchOrigin: String = "tap",
        tapUptimeNs: UInt64 = DispatchTime.now().uptimeNanoseconds,
        onQueueChange: ((OrderedPlaybackQueue<TVAudioTrackRequest>) -> Void)? = nil
    ) {
        guard !requests.isEmpty else { return }
        stopCurrentSession(clearPresentation: false)

        let nextSession = TVAudioPlaybackSession(
            requests: requests,
            startingIndex: startingIndex,
            initialRepeatMode: initialRepeatMode,
            initialShuffleEnabled: initialShuffleEnabled,
            onQueueChange: onQueueChange,
            tagSession: metadataSession ?? client?.transportSession ?? .shared,
            launchOrigin: launchOrigin,
            tapUptimeNs: tapUptimeNs
        )
        session = nextSession
        self.sourceTitle = sourceTitle
        bind(session: nextSession)
        nextSession.start()
        isPresented = true
    }

    func present() {
        guard isActive else { return }
        isPresented = true
    }

    func minimize() {
        isPresented = false
    }

    func notifyPresentationDismissed() {
        dismissalCount &+= 1
    }

    func togglePlayback() {
        session?.togglePlayback()
    }

    func stopAndClear() {
        stopCurrentSession(clearPresentation: true)
    }

    private func bind(session: TVAudioPlaybackSession) {
        isActive = !session.didFinishQueue
        isPlaying = session.isPlaying
        trackTitle = session.trackTitle
        trackSubtitle = session.trackSubtitle
        activeSourceSongID = session.currentTrack?.sourceSongID

        session.$queue
            .sink { [weak self] queue in self?.activeSourceSongID = queue.current?.sourceSongID }
            .store(in: &subscriptions)
        session.$isPlaying
            .sink { [weak self] value in self?.isPlaying = value }
            .store(in: &subscriptions)
        session.$trackTitle
            .sink { [weak self] value in self?.trackTitle = value }
            .store(in: &subscriptions)
        session.$trackSubtitle
            .sink { [weak self] value in self?.trackSubtitle = value }
            .store(in: &subscriptions)
        session.$didFinishQueue
            .sink { [weak self] finished in
                guard let self, finished else { return }
                self.stopCurrentSession(clearPresentation: true)
            }
            .store(in: &subscriptions)
    }

    private func stopCurrentSession(clearPresentation: Bool) {
        subscriptions.removeAll()
        session?.stop()
        session = nil
        isActive = false
        isPlaying = false
        trackTitle = ""
        trackSubtitle = ""
        sourceTitle = ""
        activeSourceSongID = nil
        if clearPresentation {
            isPresented = false
        }
    }
}

private struct TVAudioPlaybackHostKey: EnvironmentKey {
    static let defaultValue: TVAudioPlaybackHost? = nil
}

extension EnvironmentValues {
    var tvAudioPlaybackHost: TVAudioPlaybackHost? {
        get { self[TVAudioPlaybackHostKey.self] }
        set { self[TVAudioPlaybackHostKey.self] = newValue }
    }
}

/// Top-bar trigger letting Apple TV users jump back to the shared background audio stage.
struct TVAudioHostObserver: View {
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    let onActiveSongChange: (String?) -> Void
    var onDismiss: (() -> Void)? = nil

    var body: some View {
        if let audioHost {
            TVObservedAudioHostBridge(
                host: audioHost,
                onActiveSongChange: onActiveSongChange,
                onDismiss: onDismiss
            )
        }
    }
}

private struct TVObservedAudioHostBridge: View {
    @ObservedObject var host: TVAudioPlaybackHost
    let onActiveSongChange: (String?) -> Void
    var onDismiss: (() -> Void)?

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear {
                onActiveSongChange(host.activeSourceSongID)
            }
            .onChange(of: host.activeSourceSongID) { songID in
                onActiveSongChange(songID)
            }
            .onChange(of: host.dismissalCount) { _ in
                if !host.isPresented {
                    onDismiss?()
                }
            }
    }
}

struct TVAudioNowPlayingHeaderButton: View {
    @ObservedObject var host: TVAudioPlaybackHost

    var body: some View {
        if host.isActive {
            Button {
                host.present()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: host.isPlaying ? "speaker.wave.2.fill" : "pause.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TVTheme.accent)
                    Text(host.trackTitle.isEmpty ? "正在播放" : host.trackTitle)
                        .font(TVType.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .frame(maxWidth: 360)
            }
            .buttonStyle(TVStagePillButtonStyle(active: true, accent: TVTheme.accent))
            .accessibilityLabel("正在播放：\(host.trackTitle)")
            .accessibilityIdentifier("tv.audio.now_playing")
        }
    }
}

struct TVAudioEditablePlaylistOption: Identifiable, Equatable {
    let id: String
    let name: String
}

enum TVAudioPlaylistWriteFeedback {
    case added(playlistName: String, trackCount: Int?)
    case alreadyExists(playlistName: String)
    case readOnly
    case accountChanged
    case failed(String)

    var message: String {
        switch self {
        case .added(let name, let count):
            if let count { return "已加入「\(name)」（共 \(count) 首）" }
            return "已加入「\(name)」"
        case .alreadyExists(let name):
            return "「\(name)」中已包含此曲目"
        case .readOnly:
            return "目标歌单为只读或共享列表，禁止写入"
        case .accountChanged:
            return "账号登录状态已切换，请返回重试"
        case .failed(let detail):
            return detail.isEmpty ? "写入歌单失败，请稍后重试" : detail
        }
    }
}

enum TVAudioCreateAndAddOutcome {
    case added(playlist: TVAudioEditablePlaylistOption, trackCount: Int?)
    case createdNeedsAddRetry(playlist: TVAudioEditablePlaylistOption, reason: String)
    case readOnly
    case accountChanged
    case failed(String)
}

struct TVAudioSongActions {
    let sourceLabel: String
    let trackTitle: String
    let trackSubtitle: String
    let favoritesSyncToServer: Bool
    let scopeBadgeText: String
    let favoriteTitle: (Bool) -> String
    let favoriteDisclosure: String
    let supportsPlaylists: Bool
    let isFavorite: @MainActor () -> Bool
    let toggleFavorite: @MainActor () async -> (liked: Bool, error: String?)
    let canEditPlaylists: @MainActor () -> Bool
    let loadEditablePlaylists: @MainActor () async -> [TVAudioEditablePlaylistOption]
    let addToPlaylist: @MainActor (TVAudioEditablePlaylistOption) async -> TVAudioPlaylistWriteFeedback
    var createAndAddToPlaylist: (@MainActor (_ name: String, _ existingCreatedPlaylist: TVAudioEditablePlaylistOption?) async -> TVAudioCreateAndAddOutcome)? = nil

    static func audioStation(_ bridge: AudioStationTrackActionBridge) -> TVAudioSongActions {
        TVAudioSongActions(
            sourceLabel: "Audio Station",
            trackTitle: AudioDisplayText.simplified(bridge.song.title),
            trackSubtitle: bridge.song.displaySubtitle,
            favoritesSyncToServer: false,
            scopeBadgeText: "本机收藏",
            favoriteTitle: { liked in liked ? "取消喜欢（本机收藏）" : "喜欢（仅本机收藏）" },
            favoriteDisclosure: AudioStationSongFavoriteCapability.localDisclosure,
            supportsPlaylists: true,
            isFavorite: { bridge.isFavorite() },
            toggleFavorite: { (bridge.toggleFavorite(), nil) },
            canEditPlaylists: { bridge.canEditPlaylists() },
            loadEditablePlaylists: {
                await bridge.loadEditablePlaylists().map {
                    TVAudioEditablePlaylistOption(id: $0.id, name: $0.displayName)
                }
            },
            addToPlaylist: { option in
                let target = AudioStationPlaylist(id: option.id, name: option.name)
                switch await bridge.addToPlaylist(target) {
                case .added(let name, let count): return .added(playlistName: name, trackCount: count)
                case .alreadyExists(let name): return .alreadyExists(playlistName: name)
                case .readOnly: return .readOnly
                case .accountChanged: return .accountChanged
                case .failed(let reason): return .failed(reason)
                }
            },
            createAndAddToPlaylist: bridge.createAndAddToPlaylist.map { handler in
                { name, existing in
                    let existingPlaylist = existing.map { AudioStationPlaylist(id: $0.id, name: $0.name, library: "personal", isReadOnly: false) }
                    switch await handler(name, existingPlaylist) {
                    case .added(let created, let count):
                        return .added(playlist: TVAudioEditablePlaylistOption(id: created.id, name: created.displayName), trackCount: count)
                    case .createdNeedsAddRetry(let created, let reason):
                        return .createdNeedsAddRetry(playlist: TVAudioEditablePlaylistOption(id: created.id, name: created.displayName), reason: reason)
                    case .readOnly: return .readOnly
                    case .accountChanged: return .accountChanged
                    case .failed(let reason): return .failed(reason)
                    }
                }
            }
        )
    }
}

struct TVAudioStartupTrace: Equatable, Sendable {
    let generation: Int
    let origin: String
    let delivery: String
    var queueBuiltMs: Int
    var teardownOldLayerMs: Int
    var streamOpenMs: Int
    var demuxReadyMs: Int?
    var firstPCMMs: Int?
    var firstClockMs: Int?
    var tagsMs: Int?
    var lyricsMs: Int?
    var artworkMs: Int?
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
    let albumArtworkURL: URL?
    let audioStationArtworkID: String?
    let albumArtworkID: String?
    let audioStationAlbum: AudioStationAlbum?
    let audioStationAuthorization: AudioStationSession?
    let sourceArtist: String?
    let sourceAlbum: String?
    var durationSeconds: Double?
    let byteLength: Int64?
    let allowsSelfSignedCertificates: Bool
    var initialPosition: Double
    let sourceSongID: String?
    let trackActions: AudioStationTrackActionBridge?
    let songActions: TVAudioSongActions?
    let transcodeSeekURL: (@Sendable (Int) -> URL?)?

    var resolvedSongActions: TVAudioSongActions? {
        songActions ?? trackActions.map(TVAudioSongActions.audioStation)
    }

    init(
        id: UUID = UUID(),
        title: String,
        url: URL,
        fileExtension: String,
        path: String,
        resumeKey: String?,
        subtitleLyricsURL: URL? = nil,
        artworkURL: URL? = nil,
        albumArtworkURL: URL? = nil,
        audioStationArtworkID: String? = nil,
        albumArtworkID: String? = nil,
        audioStationAlbum: AudioStationAlbum? = nil,
        audioStationAuthorization: AudioStationSession? = nil,
        sourceArtist: String? = nil,
        sourceAlbum: String? = nil,
        durationSeconds: Double? = nil,
        byteLength: Int64? = nil,
        allowsSelfSignedCertificates: Bool = true,
        initialPosition: Double = 0,
        sourceSongID: String? = nil,
        trackActions: AudioStationTrackActionBridge? = nil,
        songActions: TVAudioSongActions? = nil,
        transcodeSeekURL: (@Sendable (Int) -> URL?)? = nil
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.fileExtension = fileExtension
        self.path = path
        self.resumeKey = resumeKey
        self.subtitleLyricsURL = subtitleLyricsURL
        self.artworkURL = artworkURL
        self.albumArtworkURL = albumArtworkURL
        self.audioStationArtworkID = audioStationArtworkID
        self.albumArtworkID = albumArtworkID
        self.audioStationAlbum = audioStationAlbum
        self.audioStationAuthorization = audioStationAuthorization
        self.sourceArtist = sourceArtist
        self.sourceAlbum = sourceAlbum
        self.durationSeconds = durationSeconds
        self.byteLength = byteLength
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.initialPosition = initialPosition
        self.sourceSongID = sourceSongID
        self.trackActions = trackActions
        self.songActions = songActions
        self.transcodeSeekURL = transcodeSeekURL
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
            && lhs.title == rhs.title
            && lhs.url == rhs.url
            && lhs.fileExtension == rhs.fileExtension
            && lhs.path == rhs.path
            && lhs.resumeKey == rhs.resumeKey
            && lhs.subtitleLyricsURL == rhs.subtitleLyricsURL
            && lhs.artworkURL == rhs.artworkURL
            && lhs.albumArtworkURL == rhs.albumArtworkURL
            && lhs.audioStationArtworkID == rhs.audioStationArtworkID
            && lhs.albumArtworkID == rhs.albumArtworkID
            && lhs.audioStationAlbum == rhs.audioStationAlbum
            && lhs.audioStationAuthorization == rhs.audioStationAuthorization
            && lhs.sourceArtist == rhs.sourceArtist
            && lhs.sourceAlbum == rhs.sourceAlbum
            && lhs.durationSeconds == rhs.durationSeconds
            && lhs.byteLength == rhs.byteLength
            && lhs.allowsSelfSignedCertificates == rhs.allowsSelfSignedCertificates
            && lhs.initialPosition == rhs.initialPosition
            && lhs.sourceSongID == rhs.sourceSongID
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
        fileResumeTimeline(file, key: resumeKey(client: client, file: file),
                           playsFromBeginning: false, resumeStore: resumeStore)
    }

    private static func fileResumeTimeline(
        _ file: TVNASFile, key: String, playsFromBeginning: Bool, resumeStore: LocalPlaybackResumeStore
    ) -> (position: Double, duration: Double?)? {
        let duration = resumeStore.entry(for: key)?.durationSeconds
        guard AudioListResumePolicy.allowsResume(path: file.path, duration: duration) else { return nil }
        return savedResumeTimeline(for: key, playsFromBeginning: playsFromBeginning, resumeStore: resumeStore)
    }

    private static func resumeKeyForPlayback(_ file: TVNASFile, key: String, store: LocalPlaybackResumeStore) -> String? {
        guard let entry = store.entry(for: key) else { return key }
        return AudioListResumePolicy.allowsResume(path: file.path, duration: entry.durationSeconds) ? key : nil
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
                ? fileResumeTimeline(file, key: key, playsFromBeginning: playFromBeginning, resumeStore: resumeStore)
                : nil
            if isSelected {
                startingIndex = requests.count
            }
            requests.append(TVAudioTrackRequest(
                title: file.name,
                url: url,
                fileExtension: ext,
                path: file.path,
                resumeKey: resumeKeyForPlayback(file, key: key, store: resumeStore),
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
            let timeline = fileResumeTimeline(selected, key: key, playsFromBeginning: playFromBeginning, resumeStore: resumeStore)
            requests = [TVAudioTrackRequest(
                title: selected.name,
                url: url,
                fileExtension: URL(fileURLWithPath: selected.path).pathExtension.lowercased(),
                path: selected.path,
                resumeKey: resumeKeyForPlayback(selected, key: key, store: resumeStore),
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
struct TVAudioSeekState {
    struct Request: Equatable {
        let generation: Int
        let target: Double
        let isRecovery: Bool
    }

    var wantsPlayback = true
    private var generation = 0
    private(set) var latest: Request?
    private(set) var inFlight: Request?

    @discardableResult
    mutating func request(_ target: Double, recovering: Bool = false) -> Request {
        generation += 1
        let request = Request(generation: generation, target: target, isRecovery: recovering)
        latest = request
        return request
    }

    mutating func begin() -> Request? {
        guard inFlight == nil, let latest else { return nil }
        inFlight = latest
        return latest
    }

    // A superseded seek releases the decoder for the next target, but cannot publish a clock or play.
    mutating func complete(_ request: Request) -> Bool {
        guard inFlight == request else { return false }
        inFlight = nil
        guard latest == request else { return false }
        latest = nil
        return true
    }

    mutating func reset(wantsPlayback: Bool) {
        latest = nil
        inFlight = nil
        self.wantsPlayback = wantsPlayback
    }
}

struct TVAudioArtworkCandidate {
    enum Source: String {
        case embedded, song, album, associatedImage
    }

    static let decodeLimit = 3840
    private static let referenceCanvas = CGSize(width: 1920, height: 1080)
    #if DEBUG
    private static let log = Logger(subsystem: "com.nastart.tv", category: "AudioArtwork")
    #endif

    let source: Source
    let originalPixels: CGSize
    let decoded: CGImage

    var decodedPixels: CGSize { CGSize(width: decoded.width, height: decoded.height) }

    init?(source: Source, data: Data, decoded: CGImage? = nil) {
        guard let imageSource = CGImageSourceCreateWithData(data as CFData,
            [kCGImageSourceShouldCache: false] as CFDictionary),
            let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int, width > 0,
            let height = properties[kCGImagePropertyPixelHeight] as? Int, height > 0,
            let image = decoded ?? CGImageSourceCreateThumbnailAtIndex(imageSource, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: Self.decodeLimit
            ] as CFDictionary) else { return nil }
        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        self.source = source
        self.originalPixels = (5...8).contains(orientation)
            ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
        self.decoded = image
    }

    static func best(_ candidates: [Self]) -> Self? {
        // Compare resolution at the intended display size. Prefer the earlier source when equally sharp.
        candidates.reduce(nil) { best, candidate in
            guard let best else { return candidate }
            if candidate.fillsReference != best.fillsReference {
                return candidate.fillsReference ? candidate : best
            }
            return candidate.enlargement < best.enlargement ? candidate : best
        }
    }

    private var fillsReference: Bool {
        TVAudioArtworkLayout.canFill(canvas: Self.referenceCanvas, pixels: decodedPixels)
    }

    private var enlargement: CGFloat {
        let width = Self.referenceCanvas.width / decodedPixels.width
        let height = Self.referenceCanvas.height / decodedPixels.height
        return max(0.5, fillsReference ? max(width, height) : min(width * 0.93, height * 0.68))
    }

    static func traceLookup(_ source: Source, track: String, event: String) {
        #if DEBUG
        log.debug("track=\(track, privacy: .public) source=\(source.rawValue, privacy: .public) event=\(event, privacy: .public)")
        #endif
    }

    func traceLayout(track: String, canvas: CGSize, plan: TVAudioArtworkLayout, displayScale: CGFloat) {
        #if DEBUG
        let original = Self.dimensions(originalPixels)
        let decoded = Self.dimensions(decodedPixels)
        let target = Self.dimensions(canvas)
        let rendered = Self.dimensions(plan.image.size)
        Self.log.debug("track=\(track, privacy: .public) event=selected-layout source=\(self.source.rawValue, privacy: .public) original=\(original, privacy: .public) decoded=\(decoded, privacy: .public) canvasPt=\(target, privacy: .public) renderPt=\(rendered, privacy: .public) displayScale=\(displayScale, privacy: .public) renderPixelsPerDecodedPixel=\(plan.scale * displayScale, privacy: .public) fill=\(plan.fillsCanvas, privacy: .public)")
        #endif
    }

    func traceCandidate(track: String) {
        #if DEBUG
        Self.traceLookup(source, track: track,
                         event: "candidate original=\(Self.dimensions(originalPixels)) decoded=\(Self.dimensions(decodedPixels))")
        #endif
    }

    private static func dimensions(_ size: CGSize) -> String {
        "\(Int(size.width.rounded()))x\(Int(size.height.rounded()))"
    }
}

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
    @Published private(set) var decodedTrackSnapshot: AudioDecodedTrackSnapshot?
    @Published private(set) var artworkImage: UIImage?
    private(set) var artworkCandidate: TVAudioArtworkCandidate?
    @Published private(set) var ambientPalette: AudioArtworkPalette = .fallback
    @Published private(set) var lyricLines: [AudioLyricLine] = []
    @Published private(set) var lyricCredits: [String] = []
    @Published private(set) var activeLyricID: Int?
    @Published private(set) var pendingLyricSeekID: Int?
    @Published private(set) var lyricsSourceLabel: String?
    @Published private(set) var didFinishQueue = false
    @Published private(set) var lastStartupTrace: TVAudioStartupTrace?
    @Published private(set) var lastAudioSessionEvent: String?
    private static let sessionLogger = Logger(subsystem: "com.nastart.tv", category: "AudioSession")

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
    private var awaitingInitialReady = false
    private var seekState = TVAudioSeekState()
    private var seekBaseline = 0.0
    private var streamBaseOffsetSeconds = 0.0
    private var lastMetadataSampleRate: Double?
    private var rawTrackTitleForDisplay = ""
    private var rawTrackArtistForDisplay: String?
    private var rawTrackAlbumForDisplay: String?
    private var rawTrackCreditsForDisplay: [(prefix: String, text: String)] = []
    private static let startupLog = Logger(subsystem: "com.nastart.tv", category: "AudioStartup")
    private var playbackGeneration = 0
    private var currentLaunchTapNs: UInt64 = 0
    private let initialLaunchOrigin: String
    private let initialTapUptimeNs: UInt64
    private var interruptedWhilePlaying = false
    private var pausedBySleepTimer = false
    private var routeTracker = AudioRouteObservationTracker()
    #if DEBUG
    private static let seekLog = Logger(subsystem: "com.nastart.tv", category: "AudioSeek")
    private var seekClockProbe: (generation: Int, baseline: Double)?
    var seekTransportOverride: ((KSPlayerLayer, Double, @escaping (Bool) -> Void) -> Void)?
    #endif
    private var started = false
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
        sleepTimer: PlaybackSleepTimer? = nil,
        launchOrigin: String = "tap",
        tapUptimeNs: UInt64 = DispatchTime.now().uptimeNanoseconds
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
        self.sleepTimer = sleepTimer ?? .shared
        self.initialLaunchOrigin = launchOrigin
        self.initialTapUptimeNs = tapUptimeNs
        super.init()
        if let current = queue.current {
            applyInitialMetadataState(for: current)
        }
        installLifecycleObservers()
    }

    static func shouldResumeAfterInterruption(
        wasPlayingBeforeInterruption: Bool,
        isStopped: Bool,
        pausedBySleepTimer: Bool,
        shouldResumeOption: Bool
    ) -> Bool {
        wasPlayingBeforeInterruption && !isStopped && !pausedBySleepTimer && shouldResumeOption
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
        guard !stopped, !started, let current = queue.current else { return }
        started = true
        if managesEngine {
            configureAudioSession()
            installRemoteCommandsIfNeeded()
        }
        sleepTimer.registerPauseHandler(owner: sleepOwner) { [weak self] in
            self?.pauseForSleepTimer()
        }
        loadTrack(current, startAt: current.initialPosition, origin: initialLaunchOrigin, tapUptimeNs: initialTapUptimeNs)
    }

    func stop() {
        guard !stopped else { return }
        stopped = true
        pausedBySleepTimer = false
        interruptedWhilePlaying = false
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
        pausedBySleepTimer = true
        interruptedWhilePlaying = false
        setPlaybackIntent(false)
        if managesEngine {
            removeRemoteCommands()
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        }
        let event = "event=sleepTimerPause gen=\(playbackGeneration) pausedBySleepTimer=true wantsPlay=\(seekState.wantsPlayback) playing=\(isPlaying) pos=\(String(format: "%.2f", elapsedSeconds)) speakerAudio=manualRecordingRequired"
        lastAudioSessionEvent = event
        Self.sessionLogger.info("\(event, privacy: .public)")
    }

    func togglePlayback() {
        guard !stopped else { return }
        pausedBySleepTimer = false
        interruptedWhilePlaying = false
        if playerLayer != nil {
            setPlaybackIntent(!seekState.wantsPlayback)
        } else if let current = queue.current {
            loadTrack(current, startAt: elapsedSeconds, origin: "resumeTrack")
        }
    }

    private func setPlaybackIntent(_ wantsPlayback: Bool) {
        guard !stopped else { return }
        seekState.wantsPlayback = wantsPlayback
        if let request = seekState.latest {
            traceSeek(request, event: wantsPlayback ? "play-intent" : "pause-intent")
        }
        if let layer = playerLayer {
            if !wantsPlayback || (seekState.latest == nil && !awaitingInitialReady) {
                applyPlaybackIntent(to: layer)
            } else {
                isPlaying = true
            }
        }
        if !wantsPlayback { saveCurrentResume(force: true) }
        pushNowPlaying()
    }

    private func applyPlaybackIntent(to layer: KSPlayerLayer) {
        if seekState.wantsPlayback {
            if managesEngine { installRemoteCommandsIfNeeded() }
            layer.play()
            layer.player.playbackRate = playbackRate
        } else {
            layer.pause()
        }
        isPlaying = seekState.wantsPlayback
    }

    func restartFromBeginning() {
        seekState.wantsPlayback = true
        seek(toSeconds: 0, origin: .restart)
    }

    enum SeekOrigin: String { case direct, lyric, scrubber, restart }

    func seek(toSeconds target: Double, origin: SeekOrigin = .direct) {
        guard !stopped, target.isFinite, queue.current != nil else { return }
        let upper = durationSeconds > 0 ? durationSeconds : max(target, 0)
        let clamped = min(max(target, 0), upper)
        hasClearedResumeOnCompletion = false
        if seekState.latest == nil { seekBaseline = elapsedSeconds }
        elapsedSeconds = clamped
        updateActiveLyric(at: clamped)
        guard let layer = playerLayer else { return }
        let request = seekState.request(clamped)
        #if DEBUG
        seekClockProbe = nil
        #endif
        traceSeek(request, event: "requested-\(origin.rawValue)")
        runPendingSeek(on: layer)
    }

    private func runPendingSeek(on layer: KSPlayerLayer) {
        guard layer.player.isReadyToPlay, let request = seekState.begin() else { return }
        if (!layer.player.seekable || (streamBaseOffsetSeconds > 0 && request.target < streamBaseOffsetSeconds)),
           let current = queue.current,
           let buildURL = current.transcodeSeekURL,
           durationSeconds > 0 {
            let maxOffset = durationSeconds > 1 ? Int(durationSeconds.rounded(.down)) - 1 : 0
            let offsetSeconds = min(max(Int(request.target.rounded(.down)), 0), max(0, maxOffset))
            guard let offsetURL = buildURL(offsetSeconds) else {
                finishSeek(request, on: layer, succeeded: false)
                return
            }
            let targetDisplay = Double(offsetSeconds)
            _ = seekState.complete(request)
            streamBaseOffsetSeconds = targetDisplay
            pendingInitialStart = 0
            hasConfirmedResumeTimeline = true
            elapsedSeconds = targetDisplay
            updateActiveLyric(at: targetDisplay)
            traceSeek(request, event: "transcode-offset-\(offsetSeconds)", clock: targetDisplay)
            teardownLayer()
            isLoading = managesEngine
            awaitingInitialReady = true
            let nextLayer = makePlayerLayer(
                url: offsetURL,
                allowsSelfSignedCertificates: current.allowsSelfSignedCertificates,
                startPlayTime: 0
            )
            playerLayer = nextLayer
            nextLayer.prepareToPlay()
            saveCurrentResume(force: true)
            pushNowPlaying()
            return
        }
        guard layer.player.seekable else {
            finishSeek(request, on: layer, succeeded: false)
            return
        }
        traceSeek(request, event: "engine-start")
        // KSPlayerLayer's autoPlay calls play before it reports completion. Keep that path disabled
        // so only the latest request can act on the user's current intent.
        let completion: (Bool) -> Void = { [weak self, weak layer] succeeded in
            Task { @MainActor [weak self, weak layer] in
                guard let self, let layer, self.playerLayer === layer, !self.stopped,
                      self.seekState.inFlight == request else { return }
                self.finishSeek(request, on: layer, succeeded: succeeded)
            }
        }
        let engineTarget = max(0, request.target - streamBaseOffsetSeconds)
        #if DEBUG
        if let seekTransportOverride {
            seekTransportOverride(layer, engineTarget, completion)
            return
        }
        #endif
        layer.seek(time: engineTarget, autoPlay: false, completion: completion)
    }

    private func finishSeek(_ request: TVAudioSeekState.Request, on layer: KSPlayerLayer, succeeded: Bool) {
        let rawClock = layer.player.currentPlaybackTime
        let clock = rawClock.isFinite && rawClock >= 0 ? streamBaseOffsetSeconds + rawClock : rawClock
        let accepted = seekState.complete(request)
        traceSeek(request, event: succeeded ? "engine-success" : "engine-failure", clock: clock)
        guard accepted else {
            traceSeek(request, event: "superseded", clock: clock)
            runPendingSeek(on: layer)
            return
        }
        if !succeeded {
            lyricSeekTask?.cancel()
            pendingLyricSeekID = nil
            elapsedSeconds = seekBaseline
            updateActiveLyric(at: seekBaseline)
            // The decoder can stamp the failed target onto its internal clock. Try the last
            // confirmed position once, keeping any explicit pause made during either request.
            if !request.isRecovery, abs(clock - request.target) < 0.25, abs(clock - seekBaseline) > 0.5 {
                let recovery = seekState.request(seekBaseline, recovering: true)
                traceSeek(recovery, event: "recover-confirmed-position", clock: clock)
                runPendingSeek(on: layer)
                return
            }
        } else {
            elapsedSeconds = clock.isFinite && clock >= 0 ? clock : request.target
            updateActiveLyric(at: elapsedSeconds)
        }
        isLoading = false
        applyPlaybackIntent(to: layer)
        traceSeek(request, event: seekState.wantsPlayback ? "play-issued" : "pause-issued", clock: elapsedSeconds)
        #if DEBUG
        if seekState.wantsPlayback {
            seekClockProbe = (request.generation, elapsedSeconds)
        }
        #endif
        saveCurrentResume(force: true)
        pushNowPlaying()
    }

    private func traceSeek(_ request: TVAudioSeekState.Request, event: String, clock: Double? = nil) {
        #if DEBUG
        Self.seekLog.debug("generation=\(request.generation, privacy: .public) event=\(event, privacy: .public) target=\(request.target, privacy: .public) clock=\(clock ?? -1, privacy: .public) wantsPlayback=\(self.seekState.wantsPlayback, privacy: .public)")
        #endif
    }

    func seekToLyric(_ line: AudioLyricLine) {
        guard let seconds = line.seconds else { return }
        lyricSeekTask?.cancel()
        seek(toSeconds: seconds, origin: .lyric)
        pendingLyricSeekID = line.id
        lyricSeekTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.pendingLyricSeekID = nil
        }
    }

    func jump(by delta: Int) {
        pendingLyricSeekID = nil
        seek(toSeconds: (seekState.latest?.target ?? elapsedSeconds) + Double(delta), origin: .scrubber)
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
        let tapNs = DispatchTime.now().uptimeNanoseconds
        pausedBySleepTimer = false
        interruptedWhilePlaying = false
        if !hasClearedResumeOnCompletion {
            saveCurrentResume(force: true)
        }
        guard let next = queue.advance(afterPlaybackEnded: false) else { return false }
        var fresh = next
        fresh.initialPosition = 0
        loadTrack(fresh, startAt: 0, origin: "nextTrack", tapUptimeNs: tapNs)
        return true
    }

    @discardableResult
    func playPrevious() -> Bool {
        let tapNs = DispatchTime.now().uptimeNanoseconds
        pausedBySleepTimer = false
        interruptedWhilePlaying = false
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
            loadTrack(fresh, startAt: 0, origin: "previousTrack", tapUptimeNs: tapNs)
            return true
        }
    }

    func selectTrack(id: UUID) {
        guard id != queue.current?.id else { return }
        let tapNs = DispatchTime.now().uptimeNanoseconds
        pausedBySleepTimer = false
        interruptedWhilePlaying = false
        if !hasClearedResumeOnCompletion {
            saveCurrentResume(force: true)
        }
        guard let target = queue.select(id: id) else { return }
        let timeline = TVAudioFolderQueueBuilder.savedResumeTimeline(
            for: target.resumeKey,
            playsFromBeginning: !AudioListResumePolicy.allowsResume(path: target.path,
                duration: target.durationSeconds ?? target.resumeKey.flatMap { resumeStore.entry(for: $0)?.durationSeconds }),
            resumeStore: resumeStore
        )
        var next = target
        next.initialPosition = timeline?.position ?? 0
        next.durationSeconds = timeline?.duration ?? target.durationSeconds
        loadTrack(next, startAt: next.initialPosition, origin: "queueSelect", tapUptimeNs: tapNs)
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
        loadTrack(fresh, startAt: 0, origin: "autoAdvance")
    }

    func saveCurrentResume(force: Bool) {
        guard seekState.latest == nil, hasConfirmedResumeTimeline,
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
            if self.seekState.latest == nil, !self.awaitingInitialReady {
                self.isPlaying = self.seekState.wantsPlayback && layer.player.isPlaying
            }
            switch state {
            case .initialized, .preparing, .buffering:
                self.isLoading = true
            case .readyToPlay, .bufferFinished:
                if var trace = self.lastStartupTrace, trace.demuxReadyMs == nil {
                    trace.demuxReadyMs = self.elapsedStartupMs()
                    self.lastStartupTrace = trace
                    Self.startupLog.info("gen=\(trace.generation, privacy: .public) stage=demux_ready ms=\(trace.demuxReadyMs ?? -1, privacy: .public) ksPrepare=\(Int((layer.options.prepareTime * 1000).rounded()), privacy: .public) ksReady=\(Int((layer.options.readyTime * 1000).rounded()), privacy: .public) speakerAudio=manualRecordingRequired")
                }
                self.updateDecodedTrackSpec(from: layer)
                if self.awaitingInitialReady {
                    self.awaitingInitialReady = false
                    if self.seekState.latest == nil {
                        self.applyPlaybackIntent(to: layer)
                    } else {
                        self.runPendingSeek(on: layer)
                    }
                }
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

    nonisolated func player(layer: KSPlayerLayer, currentTime _: TimeInterval, totalTime: TimeInterval) {
        Task { @MainActor [weak self] in
            guard let self, self.playerLayer === layer, !self.stopped else { return }
            if totalTime.isFinite, totalTime > 0, self.durationSeconds <= 0 || abs(self.durationSeconds - totalTime) > 0.5 {
                self.durationSeconds = totalTime
            }
            guard self.seekState.latest == nil, self.seekState.wantsPlayback, layer.player.isPlaying else { return }
            // Read the live clock after hopping to the main actor. A queued tick can predate a seek.
            let rawClock = layer.player.currentPlaybackTime
            if rawClock.isFinite, rawClock >= 0 {
                let clock = self.streamBaseOffsetSeconds + rawClock
                self.elapsedSeconds = clock
                self.isLoading = false
                self.isPlaying = true
                if var trace = self.lastStartupTrace, trace.firstClockMs == nil, clock > 0 {
                    trace.firstClockMs = self.elapsedStartupMs()
                    self.lastStartupTrace = trace
                    Self.startupLog.info("gen=\(trace.generation, privacy: .public) stage=first_clock ms=\(trace.firstClockMs ?? -1, privacy: .public) clockSec=\(clock, privacy: .public) speakerAudio=manualRecordingRequired")
                }
                #if DEBUG
                if let probe = self.seekClockProbe, clock > probe.baseline + 0.08 {
                    Self.seekLog.debug("generation=\(probe.generation, privacy: .public) event=clock-advancing clock=\(clock, privacy: .public)")
                    self.seekClockProbe = nil
                }
                #endif
                if !self.hasConfirmedResumeTimeline {
                    if self.pendingInitialStart <= 0 || clock >= max(0, self.pendingInitialStart - 2.0) {
                        self.hasConfirmedResumeTimeline = true
                    }
                }
                if let pendingID = self.pendingLyricSeekID,
                   let pendingSec = self.lyricLines.first(where: { $0.id == pendingID })?.seconds,
                   abs(clock - pendingSec) < 1.2 {
                    self.pendingLyricSeekID = nil
                }
                self.updateActiveLyric(at: clock)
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
                if let request = self.seekState.latest {
                    self.traceSeek(request, event: "engine-terminated", clock: layer.player.currentPlaybackTime)
                }
                self.seekState.reset(wantsPlayback: false)
                self.awaitingInitialReady = false
                self.isPlaying = false
                self.errorMessage = error.localizedDescription
                self.pushNowPlaying()
            } else if self.seekState.latest == nil {
                self.handleNaturalTrackCompletion()
            }
        }
    }

    nonisolated func player(layer: KSPlayerLayer, bufferedCount: Int, consumeTime: TimeInterval) {}

    // MARK: - Private Loading & Metadata

    private func elapsedStartupMs(from startNs: UInt64? = nil) -> Int {
        let base = startNs ?? currentLaunchTapNs
        guard base > 0 else { return 0 }
        let now = DispatchTime.now().uptimeNanoseconds
        return now >= base ? Int((now - base) / 1_000_000) : 0
    }

    private func loadTrack(_ item: TVAudioTrackRequest, startAt: Double, origin: String = "trackLoad", tapUptimeNs: UInt64 = DispatchTime.now().uptimeNanoseconds) {
        playbackGeneration += 1
        let activeGeneration = playbackGeneration
        currentLaunchTapNs = tapUptimeNs
        let queueBuiltMs = elapsedStartupMs(from: tapUptimeNs)

        metadataTask?.cancel()
        lyricSeekTask?.cancel()
        pendingLyricSeekID = nil

        let teardownStart = DispatchTime.now().uptimeNanoseconds
        teardownLayer()
        let teardownOldLayerMs = elapsedStartupMs(from: teardownStart)

        didFinishQueue = false
        hasClearedResumeOnCompletion = false
        pendingInitialStart = max(0, startAt)
        streamBaseOffsetSeconds = 0
        hasConfirmedResumeTimeline = pendingInitialStart == 0
        lastResumeSaveAt = .distantPast
        elapsedSeconds = pendingInitialStart
        durationSeconds = item.durationSeconds ?? 0
        errorMessage = nil
        isLoading = managesEngine
        applyInitialMetadataState(for: item)

        let delivery = item.transcodeSeekURL != nil ? "transcode/\(item.fileExtension)" : item.fileExtension
        lastStartupTrace = TVAudioStartupTrace(
            generation: activeGeneration,
            origin: origin,
            delivery: delivery,
            queueBuiltMs: queueBuiltMs,
            teardownOldLayerMs: teardownOldLayerMs,
            streamOpenMs: 0
        )

        metadataTask = Task { [weak self] in
            guard let self else { return }
            await self.resolveMetadataAndLyrics(for: item, generation: activeGeneration)
        }

        guard managesEngine else {
            Self.startupLog.info("gen=\(activeGeneration, privacy: .public) origin=\(origin, privacy: .public) delivery=\(delivery, privacy: .public) queueMs=\(queueBuiltMs, privacy: .public) teardownMs=\(teardownOldLayerMs, privacy: .public) engine=disabled")
            return
        }
        awaitingInitialReady = true
        let layer = makePlayerLayer(
            url: item.url,
            allowsSelfSignedCertificates: item.allowsSelfSignedCertificates,
            startPlayTime: pendingInitialStart,
            generation: activeGeneration
        )
        playerLayer = layer
        layer.prepareToPlay()
        let streamOpenMs = elapsedStartupMs(from: tapUptimeNs)
        if var trace = lastStartupTrace, trace.generation == activeGeneration {
            trace.streamOpenMs = streamOpenMs
            lastStartupTrace = trace
        }
        Self.startupLog.info("gen=\(activeGeneration, privacy: .public) origin=\(origin, privacy: .public) delivery=\(delivery, privacy: .public) queueMs=\(queueBuiltMs, privacy: .public) teardownMs=\(teardownOldLayerMs, privacy: .public) streamOpenMs=\(streamOpenMs, privacy: .public)")
        isPlaying = true
        pushNowPlaying()
    }

    private func makePlayerLayer(url: URL, allowsSelfSignedCertificates: Bool, startPlayTime: Double, generation: Int? = nil) -> KSPlayerLayer {
        KSOptions.firstPlayerType = KSMEPlayer.self
        KSOptions.secondPlayerType = KSMEPlayer.self
        let options = KSOptions()
        options.registerRemoteControll = false
        options.allowsBackgroundPlayback = true
        options.startPlayTime = startPlayTime
        options.startPlayRate = playbackRate
        options.isAccurateSeek = true
        options.probesize = 512 * 1024
        options.maxAnalyzeDuration = 800_000
        options.formatContextOptions["seekable"] = 1
        if allowsSelfSignedCertificates {
            options.formatContextOptions["tls_verify"] = "0"
        }
        let targetGeneration = generation ?? playbackGeneration
        options.audioFirstPCMRendered = { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.stopped, var trace = self.lastStartupTrace,
                      trace.generation == targetGeneration, trace.firstPCMMs == nil else { return }
                let ms = self.elapsedStartupMs()
                trace.firstPCMMs = ms
                self.lastStartupTrace = trace
                Self.startupLog.info("gen=\(targetGeneration, privacy: .public) stage=first_pcm ms=\(ms, privacy: .public) speakerAudio=manualRecordingRequired")
            }
        }
        return KSPlayerLayer(url: url, isAutoPlay: false, options: options, delegate: self)
    }

    private func metadataTransportSession(for item: TVAudioTrackRequest) -> (session: URLSession, ownsLifecycle: Bool) {
        let shouldCreateSelfSigned = item.allowsSelfSignedCertificates
            && (tagSession === URLSession.shared || tagSession === TVDSMClient.sharedTransportSession)
        guard shouldCreateSelfSigned else {
            return (tagSession, false)
        }
        let hosts = Set([item.url.host, item.artworkURL?.host, item.albumArtworkURL?.host, item.subtitleLyricsURL?.host]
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
        rawTrackTitleForDisplay = baseTitle
        rawTrackArtistForDisplay = item.sourceArtist
        rawTrackAlbumForDisplay = item.sourceAlbum
        rawTrackCreditsForDisplay = []
        lastMetadataSampleRate = nil
        decodedTrackSnapshot = nil
        refreshTextDisplayMode()
        refreshFormatBadge(for: item)
        artworkCandidate = nil
        artworkImage = nil
        ambientPalette = .fallback
        lyricLines = []
        lyricCredits = []
        activeLyricID = nil
        lyricsSourceLabel = nil
    }

    func refreshTextDisplayMode() {
        trackTitle = AudioDisplayText.display(rawTrackTitleForDisplay)
        let subtitleItems: [String]
        if rawTrackCreditsForDisplay.isEmpty && rawTrackAlbumForDisplay == nil {
            subtitleItems = [rawTrackArtistForDisplay].compactMap { $0 }.map(AudioDisplayText.display)
        } else {
            subtitleItems = [rawTrackArtistForDisplay, rawTrackAlbumForDisplay]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .map(AudioDisplayText.display)
        }
        trackSubtitle = subtitleItems.joined(separator: " · ")
        lyricCredits = rawTrackCreditsForDisplay.map { $0.prefix + AudioDisplayText.display($0.text) }
    }

    private func refreshFormatBadge(for item: TVAudioTrackRequest) {
        let parts = AudioStreamFormatEvidence.summary(
            requestedExtension: item.fileExtension,
            metadataSampleRateHz: lastMetadataSampleRate,
            decodedTrack: decodedTrackSnapshot
        )
        formatBadge = parts.isEmpty ? "AUDIO" : parts.joined(separator: " · ")
    }

    private func updateDecodedTrackSpec(from layer: KSPlayerLayer) {
        let tracks = layer.player.tracks(mediaType: .audio)
        guard let active = tracks.first(where: { $0.isEnabled }) ?? tracks.first else { return }
        var fourCC: UInt32?
        var sampleRateHz: Int?
        var channels: Int?
        if let desc = active.formatDescription {
            fourCC = CMFormatDescriptionGetMediaSubType(desc)
            if let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(desc)?.pointee {
                if asbd.mSampleRate.isFinite, asbd.mSampleRate > 0 {
                    sampleRateHz = Int(asbd.mSampleRate.rounded())
                }
                if asbd.mChannelsPerFrame > 0 {
                    channels = Int(asbd.mChannelsPerFrame)
                }
            }
        }
        let bitrateBps = active.bitRate > 0 ? Int(active.bitRate) : nil
        let snapshot = AudioDecodedTrackSnapshot(
            codecFourCC: fourCC,
            sampleRateHz: sampleRateHz,
            channels: channels,
            bitrateBps: bitrateBps
        )
        decodedTrackSnapshot = snapshot
        if let item = queue.current {
            refreshFormatBadge(for: item)
        }
    }

    private func resolveMetadataAndLyrics(for item: TVAudioTrackRequest, generation: Int) async {
        let metaStartNs = DispatchTime.now().uptimeNanoseconds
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
        let metadata = await loadedMetadata
        let lrcRaw = await sidecarData
        let tagsMs = elapsedStartupMs(from: metaStartNs)
        guard !Task.isCancelled, queue.current?.id == item.id, !stopped else { return }
        if var trace = lastStartupTrace, trace.generation == generation {
            trace.tagsMs = tagsMs
            lastStartupTrace = trace
            Self.startupLog.info("gen=\(generation, privacy: .public) stage=tags ms=\(tagsMs, privacy: .public)")
        }
        let artworkStartNs = DispatchTime.now().uptimeNanoseconds
        async let artwork: Void = resolveArtwork(for: item, embedded: metadata.artwork, using: session, generation: generation, startedNs: artworkStartNs)
        let lyricsStartNs = DispatchTime.now().uptimeNanoseconds

        let chosenTitle = queue.displayTitle(for: item, taggedTitle: metadata.title)
        rawTrackTitleForDisplay = chosenTitle
        rawTrackArtistForDisplay = metadata.artist ?? item.sourceArtist
        rawTrackAlbumForDisplay = metadata.album ?? item.sourceAlbum
        lastMetadataSampleRate = metadata.sampleRate

        var rawCredits: [(prefix: String, text: String)] = []
        if let text = metadata.lyricist?.audioTagText { rawCredits.append(("词：", text)) }
        if let text = metadata.composer?.audioTagText { rawCredits.append(("曲：", text)) }
        if let text = metadata.arranger?.audioTagText { rawCredits.append(("编曲：", text)) }
        rawTrackCreditsForDisplay = rawCredits
        refreshTextDisplayMode()
        refreshFormatBadge(for: item)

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
        if !Task.isCancelled, queue.current?.id == item.id, !stopped {
            lyricLines = presentation.lines
            updateActiveLyric(at: elapsedSeconds)
            pushNowPlaying()
            let lyricsMs = elapsedStartupMs(from: lyricsStartNs)
            if var trace = lastStartupTrace, trace.generation == generation {
                trace.lyricsMs = lyricsMs
                lastStartupTrace = trace
                Self.startupLog.info("gen=\(generation, privacy: .public) stage=lyrics ms=\(lyricsMs, privacy: .public) source=\(self.lyricsSourceLabel ?? "none", privacy: .public)")
            }
        }
        await artwork
    }

    private func resolveArtwork(for item: TVAudioTrackRequest, embedded: Data?, using session: URLSession, generation: Int, startedNs: UInt64) async {
        let track = String(item.id.uuidString.prefix(8))
        let embeddedCover = embedded.flatMap { TVAudioArtworkCandidate(source: .embedded, data: $0) }
        if embeddedCover == nil {
            TVAudioArtworkCandidate.traceLookup(.embedded, track: track,
                                                event: embedded == nil ? "not-embedded" : "decode-failed")
        }
        let imageSource: TVAudioArtworkCandidate.Source = item.audioStationArtworkID == nil ? .associatedImage : .song
        let song = AudioStationArtworkRequest(kind: .song,
            identity: item.audioStationArtworkID ?? item.sourceSongID ?? track, url: item.artworkURL)
        // Only the resolved same-edition identity from the store can authorize an album lookup.
        let album = item.albumArtworkID.map {
            AudioStationArtworkRequest(kind: .album, identity: $0, url: item.albumArtworkURL)
        }
        if album == nil {
            TVAudioArtworkCandidate.traceLookup(.album, track: track, event: "no-exact-album-identity")
        }
        async let songCover = Self.fetchArtwork(song, source: imageSource, track: track, using: session)
        async let albumCover = Self.fetchAlbumArtwork(album, item: item, track: track, using: session)
        let candidates = await [embeddedCover, songCover, albumCover].compactMap { $0 }
        guard !Task.isCancelled, queue.current?.id == item.id, !stopped else { return }
        candidates.forEach { $0.traceCandidate(track: track) }
        guard let selected = TVAudioArtworkCandidate.best(candidates) else {
            TVAudioArtworkCandidate.traceLookup(imageSource, track: track, event: "theme-fallback")
            return
        }
        let image = UIImage(cgImage: selected.decoded)
        artworkCandidate = selected
        artworkImage = image
        ambientPalette = AudioArtworkPalette.extract(from: image)
        pushNowPlaying()
        let artworkMs = elapsedStartupMs(from: startedNs)
        if var trace = lastStartupTrace, trace.generation == generation {
            trace.artworkMs = artworkMs
            lastStartupTrace = trace
            Self.startupLog.info("gen=\(generation, privacy: .public) stage=artwork ms=\(artworkMs, privacy: .public)")
        }
    }

    private static func fetchAlbumArtwork(_ request: AudioStationArtworkRequest?, item: TVAudioTrackRequest,
                                          track: String, using session: URLSession) async -> TVAudioArtworkCandidate? {
        guard let request else { return nil }
        if let album = item.audioStationAlbum, let auth = item.audioStationAuthorization,
           let songID = item.audioStationArtworkID, request.identity == album.id {
            let client = AudioStationClient(session: session)
            guard let url = request.url, client.albumCoverURL(auth, album: album) == url else {
                TVAudioArtworkCandidate.traceLookup(.album, track: track, event: "url-or-authorization-mismatch")
                return nil
            }
            do {
                let verification = try await client.verifyAlbumCoverIdentity(auth, album: album, selectedSongID: songID)
                TVAudioArtworkCandidate.traceLookup(.album, track: track, event: "edition-check=\(verification.rawValue)")
                guard verification == .verified else { return nil }
            } catch {
                let reason = switch error as? AudioStationError {
                case .httpStatus(let status): "http=\(status)"
                case .dsmCode(let code): "api=\(code)"
                case .permissionDenied: "api=permission-denied"
                case .sessionExpired: "api=session-expired"
                case .invalidResponse: "format-mismatch"
                default: "url-code=\((error as? URLError)?.code.rawValue ?? 0)"
                }
                TVAudioArtworkCandidate.traceLookup(.album, track: track, event: "edition-check-failed \(reason)")
                return nil
            }
        } else {
            return nil
        }
        return await fetchArtwork(request, source: .album, track: track, using: session)
    }

    private static func fetchArtwork(_ request: AudioStationArtworkRequest?, source: TVAudioArtworkCandidate.Source,
                                     track: String, using session: URLSession) async -> TVAudioArtworkCandidate? {
        guard let request else { return nil }
        guard let cover = await AudioStationArtwork.load(request, using: session,
            maxPixelSize: TVAudioArtworkCandidate.decodeLimit, observe: { event in
                TVAudioArtworkCandidate.traceLookup(source, track: track, event: event)
            }) else { return nil }
        return TVAudioArtworkCandidate(source: source, data: cover.data, decoded: cover.decoded)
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
        seekState.reset(wantsPlayback: true)
        awaitingInitialReady = false
        #if DEBUG
        seekClockProbe = nil
        #endif
        playerLayer?.delegate = nil
        playerLayer?.stop()
        playerLayer = nil
    }

    static func audioSessionOutputMetrics(
        sampleRateHz: Double,
        outputChannels: Int,
        ioBufferDuration: TimeInterval,
        outputLatency: TimeInterval
    ) -> String {
        let rate = String(format: "%.2f", sampleRateHz)
        let bufferMs = String(format: "%.3f", ioBufferDuration * 1_000)
        let latencyMs = String(format: "%.3f", outputLatency * 1_000)
        return "sampleRateHz=\(rate) outChannels=\(outputChannels) ioBufferMs=\(bufferMs) latencyMs=\(latencyMs)"
    }

    private func currentAudioSessionMetricsSuffix() -> String {
        let session = AVAudioSession.sharedInstance()
        return Self.audioSessionOutputMetrics(
            sampleRateHz: session.sampleRate,
            outputChannels: session.outputNumberOfChannels,
            ioBufferDuration: session.ioBufferDuration,
            outputLatency: session.outputLatency
        )
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
        let routes = AudioSessionRoutingPolicy.portTypes(from: session.currentRoute)
        routeTracker.seedIfUnobserved(routes)
        let event = "event=audioSessionConfigured gen=\(playbackGeneration) routes=\(routes) \(currentAudioSessionMetricsSuffix()) speakerAudio=manualRecordingRequired"
        lastAudioSessionEvent = event
        Self.sessionLogger.info("\(event, privacy: .public)")
    }

    private func installLifecycleObservers() {
        let center = NotificationCenter.default
        for name in [UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification, UIApplication.willEnterForegroundNotification] {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if notification.name != UIApplication.willEnterForegroundNotification {
                        self.saveCurrentResume(force: true)
                    }
                    let routes = AudioSessionRoutingPolicy.portTypes(from: AVAudioSession.sharedInstance().currentRoute)
                    let event = "event=\(notification.name.rawValue) gen=\(self.playbackGeneration) allowsBg=true wantsPlay=\(self.seekState.wantsPlayback) playing=\(self.isPlaying) pos=\(String(format: "%.2f", self.elapsedSeconds)) routes=\(routes) \(self.currentAudioSessionMetricsSuffix()) speakerAudio=manualRecordingRequired"
                    self.lastAudioSessionEvent = event
                    Self.sessionLogger.info("\(event, privacy: .public)")
                }
            }
            lifecycleTokens.append(token)
        }
        let routeToken = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let reasonRaw = (notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt) ?? 0
            let previousRoute = notification.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription
            let prevPorts = AudioSessionRoutingPolicy.portTypes(from: previousRoute)
            let previousRoutePresent = previousRoute != nil
            Task { @MainActor [weak self] in
                self?.handleAudioRouteChange(
                    reasonRaw: reasonRaw,
                    previousPorts: prevPorts,
                    previousRoutePresent: previousRoutePresent
                )
            }
        }
        lifecycleTokens.append(routeToken)
        let interruptionToken = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsValue = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor [weak self] in
                self?.handleAudioInterruption(typeValue: typeValue, optionsValue: optionsValue)
            }
        }
        lifecycleTokens.append(interruptionToken)
    }

    private func handleAudioRouteChange(reasonRaw: UInt, previousPorts: String, previousRoutePresent: Bool) {
        guard !stopped else { return }
        let toPorts = AudioSessionRoutingPolicy.portTypes(from: AVAudioSession.sharedInstance().currentRoute)
        let routeSnapshot = routeTracker.recordTransition(
            notificationPreviousRoutes: previousPorts,
            currentRoutes: toPorts
        )
        let action = AudioSessionRoutingPolicy.routeChangeDecision(
            reasonRaw: reasonRaw,
            wantsPlayback: seekState.wantsPlayback,
            isStopped: stopped
        )
        if action == .pauseOnDeviceDisconnect {
            setPlaybackIntent(false)
        }
        let event = "event=routeChange gen=\(playbackGeneration) reason=\(AudioSessionRoutingPolicy.reasonLabel(for: reasonRaw)) from=\(routeSnapshot.notificationPreviousRoutes) notifPrev=\(routeSnapshot.notificationPreviousRoutes) lastObserved=\(routeSnapshot.lastObservedRoutes) prevPresent=\(previousRoutePresent) to=\(routeSnapshot.currentRoutes) action=\(action.rawValue) wantsPlay=\(seekState.wantsPlayback) pos=\(String(format: "%.2f", elapsedSeconds)) \(currentAudioSessionMetricsSuffix()) speakerAudio=manualRecordingRequired"
        lastAudioSessionEvent = event
        Self.sessionLogger.info("\(event, privacy: .public)")
    }

    private func handleAudioInterruption(typeValue: UInt?, optionsValue: UInt?) {
        guard let typeValue, let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        switch type {
        case .began:
            interruptedWhilePlaying = seekState.wantsPlayback && !stopped && !pausedBySleepTimer
            if interruptedWhilePlaying {
                setPlaybackIntent(false)
            }
            let action: AudioInterruptionAction = interruptedWhilePlaying ? .pausedOnBegan : .keptPausedOnBegan
            let event = "event=interruption phase=began gen=\(playbackGeneration) action=\(action.rawValue) pos=\(String(format: "%.2f", elapsedSeconds)) speakerAudio=manualRecordingRequired"
            lastAudioSessionEvent = event
            Self.sessionLogger.info("\(event, privacy: .public)")
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue ?? 0)
            let resume = AudioSessionRoutingPolicy.shouldResumeAfterInterruption(
                wasPlayingBeforeInterruption: interruptedWhilePlaying,
                isStopped: stopped,
                pausedBySleepTimer: pausedBySleepTimer,
                isPausedByUser: false,
                shouldResumeOption: options.contains(.shouldResume)
            )
            interruptedWhilePlaying = false
            if resume {
                setPlaybackIntent(true)
            }
            let action: AudioInterruptionAction = resume ? .resumedOnEnded : .keptPausedOnEnded
            let event = "event=interruption phase=ended gen=\(playbackGeneration) shouldResume=\(options.contains(.shouldResume)) action=\(action.rawValue) pos=\(String(format: "%.2f", elapsedSeconds)) speakerAudio=manualRecordingRequired"
            lastAudioSessionEvent = event
            Self.sessionLogger.info("\(event, privacy: .public)")
        @unknown default:
            break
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
                if !self.seekState.wantsPlayback { self.setPlaybackIntent(true) }
                return .success
            }),
            (center.pauseCommand, { [weak self] _ in
                guard let self else { return .commandFailed }
                if self.seekState.wantsPlayback { self.setPlaybackIntent(false) }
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
        @Environment(\.accessibilityReduceMotion) private var reducesMotion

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
                .scaleEffect(reducesMotion ? 1.0 : (configuration.isPressed ? 0.98 : (isFocused ? 1.015 : 1.0)))
                .animation(reducesMotion ? nil : .easeOut(duration: 0.16), value: isFocused)
                .animation(reducesMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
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
        @Environment(\.accessibilityReduceMotion) private var reducesMotion

        var body: some View {
            configuration.label
                .fixedSize(horizontal: true, vertical: true)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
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
                .scaleEffect(reducesMotion ? 1.0 : (configuration.isPressed ? 0.96 : (isFocused ? 1.06 : 1.0)))
                .animation(reducesMotion ? nil : .easeOut(duration: 0.16), value: isFocused)
                .animation(reducesMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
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
struct TVAudioArtworkLayout {
    let image: CGRect
    let fillsCanvas: Bool
    let isLowResolution: Bool
    let scale: CGFloat

    static func canFill(canvas: CGSize, pixels: CGSize) -> Bool {
        guard canvas.width > 0, canvas.height > 0, pixels.width > pixels.height else { return false }
        let aspect = pixels.width / pixels.height
        let canvasAspect = canvas.width / canvas.height
        return (0.88...1.12).contains(aspect / canvasAspect)
            && pixels.width >= canvas.width && pixels.height >= canvas.height
    }

    init(canvas: CGSize, pixels: CGSize) {
        guard canvas.width > 0, canvas.height > 0, pixels.width > 0, pixels.height > 0 else {
            image = .zero
            fillsCanvas = false
            isLowResolution = false
            scale = 0
            return
        }
        fillsCanvas = Self.canFill(canvas: canvas, pixels: pixels)
        isLowResolution = !fillsCanvas && min(pixels.width, pixels.height) < 600
        // Keep complete square/portrait subject above the dock, and never magnify low-res art into blur.
        let artArea = fillsCanvas ? canvas : CGSize(width: canvas.width * 0.93, height: canvas.height * 0.68)
        let widthScale = artArea.width / pixels.width
        let heightScale = artArea.height / pixels.height
        let maxContainScale: CGFloat = isLowResolution ? 1.0 : 1.35
        scale = fillsCanvas ? max(widthScale, heightScale) : min(widthScale, heightScale, maxContainScale)
        let size = CGSize(width: pixels.width * scale, height: pixels.height * scale)
        let centerY = fillsCanvas ? canvas.height / 2 : canvas.height * 0.355
        image = CGRect(x: (canvas.width - size.width) / 2, y: centerY - size.height / 2,
                       width: size.width, height: size.height)
    }
}

struct TVAudioStageArtworkBackdropView: View {
    let artworkImage: UIImage?
    let palette: AudioArtworkPalette
    let animatesBackdrop: Bool
    let showParticles: Bool
    let animatesParticles: Bool
    let staticParticleTime: TimeInterval?
    let canvasSize: CGSize
    let onTraceLayout: ((TVAudioArtworkLayout) -> Void)?

    init(
        artworkImage: UIImage?,
        palette: AudioArtworkPalette,
        isPlaying: Bool,
        showParticles: Bool = false,
        animatesParticles: Bool = false,
        staticParticleTime: TimeInterval? = nil,
        canvasSize: CGSize,
        onTraceLayout: ((TVAudioArtworkLayout) -> Void)? = nil
    ) {
        self.artworkImage = artworkImage
        self.palette = palette
        self.animatesBackdrop = artworkImage != nil && isPlaying
        self.showParticles = artworkImage != nil && showParticles
        self.animatesParticles = artworkImage != nil && showParticles && animatesParticles
        self.staticParticleTime = staticParticleTime
        self.canvasSize = canvasSize
        self.onTraceLayout = onTraceLayout
    }

    var body: some View {
        let plan = artworkImage?.cgImage.map {
            TVAudioArtworkLayout(canvas: canvasSize, pixels: CGSize(width: $0.width, height: $0.height))
        }
        ZStack {
            AudioNowPlayingBackdrop(
                artwork: (plan?.fillsCanvas == true) ? nil : artworkImage,
                primary: palette.primaryColor,
                secondary: palette.secondaryColor,
                accent: palette.accentGlow,
                isPlaying: animatesBackdrop
            )
            .accessibilityHidden(true)

            if let image = artworkImage, let plan {
                if plan.fillsCanvas {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: plan.image.width, height: plan.image.height)
                        .position(x: plan.image.midX, y: plan.image.midY)
                        .accessibilityLabel("专辑封面")
                        .accessibilityIdentifier("tv.audio.artwork")
                        .task(id: canvasSize) {
                            onTraceLayout?(plan)
                        }
                    if showParticles {
                        TVAudioAmbientParticlesView(
                            accentColor: palette.accentGlow,
                            canvasSize: canvasSize,
                            animates: animatesParticles,
                            fixedTime: staticParticleTime
                        )
                    }
                } else {
                    if showParticles {
                        TVAudioAmbientParticlesView(
                            accentColor: palette.accentGlow,
                            canvasSize: canvasSize,
                            animates: animatesParticles,
                            fixedTime: staticParticleTime
                        )
                    }

                    // Ambient vignette softening into the matching low-frequency extension (no rounded card).
                    RadialGradient(
                        colors: [.clear, .black.opacity(plan.isLowResolution ? 0.48 : 0.38)],
                        center: UnitPoint(x: 0.5, y: plan.image.midY / max(1, canvasSize.height)),
                        startRadius: max(plan.image.width, plan.image.height) * 0.38,
                        endRadius: max(canvasSize.width, canvasSize.height) * 0.72
                    )
                    .allowsHitTesting(false)

                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: plan.image.width, height: plan.image.height)
                        .mask {
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .white.opacity(0.55), location: 0.07),
                                    .init(color: .white, location: 0.16),
                                    .init(color: .white, location: 0.84),
                                    .init(color: .white.opacity(0.55), location: 0.93),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        }
                        .mask {
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .white.opacity(0.84), location: 0.06),
                                    .init(color: .white, location: 0.12),
                                    .init(color: .white, location: 0.86),
                                    .init(color: .white.opacity(0.48), location: 0.94),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                        .position(x: plan.image.midX, y: plan.image.midY)
                        .accessibilityLabel("专辑封面")
                        .accessibilityIdentifier("tv.audio.artwork")
                        .task(id: canvasSize) {
                            onTraceLayout?(plan)
                        }
                }
            }

            // Wide bottom legibility scrim below the artwork subject (clear 0.20...0.48, deep over dock).
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.20), location: 0.0),
                    .init(color: .clear, location: 0.20),
                    .init(color: .clear, location: 0.48),
                    .init(color: .black.opacity(0.56), location: 0.66),
                    .init(color: .black.opacity(0.88), location: 0.80),
                    .init(color: .black.opacity(0.96), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        .clipped()
    }
}

@MainActor
private final class TVAudioOwnedSessionBox: ObservableObject {
    let session: TVAudioPlaybackSession?

    init(session: TVAudioPlaybackSession? = nil) {
        self.session = session
    }
}

struct TVAudioPlayerView: View {
    @StateObject private var ownedSessionBox: TVAudioOwnedSessionBox
    private let externalSession: TVAudioPlaybackSession?
    private let onMinimize: (() -> Void)?
    private let onStopAndClear: (() -> Void)?

    init(
        requests: [TVAudioTrackRequest],
        startingIndex: Int,
        client: TVDSMClient?,
        metadataSession: URLSession? = nil,
        initialRepeatMode: RepeatMode = .off,
        initialShuffleEnabled: Bool = false,
        onQueueChange: ((OrderedPlaybackQueue<TVAudioTrackRequest>) -> Void)? = nil
    ) {
        let standalone = TVAudioPlaybackSession(
            requests: requests,
            startingIndex: startingIndex,
            initialRepeatMode: initialRepeatMode,
            initialShuffleEnabled: initialShuffleEnabled,
            onQueueChange: onQueueChange,
            tagSession: metadataSession ?? client?.transportSession ?? .shared
        )
        _ownedSessionBox = StateObject(wrappedValue: TVAudioOwnedSessionBox(session: standalone))
        externalSession = nil
        onMinimize = nil
        onStopAndClear = nil
    }

    init(
        session: TVAudioPlaybackSession,
        minimize: (() -> Void)? = nil,
        stopAndClear: (() -> Void)? = nil
    ) {
        _ownedSessionBox = StateObject(wrappedValue: TVAudioOwnedSessionBox(session: nil))
        externalSession = session
        onMinimize = minimize
        onStopAndClear = stopAndClear
    }

    var body: some View {
        if let activeSession = externalSession ?? ownedSessionBox.session {
            TVAudioPlayerStageView(
                session: activeSession,
                ownsLifecycle: externalSession == nil,
                onMinimize: onMinimize,
                onStopAndClear: onStopAndClear
            )
        }
    }
}

private struct TVAudioPlayerStageView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale
    @ObservedObject var session: TVAudioPlaybackSession
    let ownsLifecycle: Bool
    let onMinimize: (() -> Void)?
    let onStopAndClear: (() -> Void)?
    @State private var stageMode: TVAudioStageMode = .cover
    @State private var showingPlaybackOptions = false
    @State private var showingSleepTimerSheet = false
    @State private var showingPlaylistSheet = false
    @State private var currentTrackIsFavorite = false
    @State private var panelTrigger = "transport.play"
    @State private var preferredFocus = "transport.play"
    @FocusState private var focusedID: String?
    @AppStorage(AudioTextDisplayPreferences.storageKey) private var audioTextDisplayRaw = AudioTextDisplayMode.system.rawValue
    @AppStorage(TVAudioStagePreferences.particlesEnabledKey) private var particlesEnabled = true

    var body: some View {
        ZStack {
            artworkBackdrop
            if stageMode != .cover || showingPlaybackOptions {
                Color.black.opacity(0.74)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .transition(reducesMotion ? .identity : .opacity)
            }
            stageContent
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .defaultFocus($focusedID, preferredFocus, priority: .userInitiated)
        .onAppear {
            session.start()
            currentTrackIsFavorite = session.currentTrack?.resolvedSongActions?.isFavorite() ?? false
        }
        .onDisappear {
            if ownsLifecycle {
                session.stop()
            }
        }
        .onChange(of: session.currentTrack?.id) { _ in
            currentTrackIsFavorite = session.currentTrack?.resolvedSongActions?.isFavorite() ?? false
            if focusedID == "transport.next" && !session.queue.canGoNext {
                moveFocus(to: "transport.play")
            } else if focusedID == "transport.prev" && !session.queue.canGoPrevious {
                moveFocus(to: "transport.play")
            } else if focusedID == "dock.favorite" && session.currentTrack?.resolvedSongActions == nil {
                moveFocus(to: "transport.options")
            }
        }
        .onChange(of: audioTextDisplayRaw) { _ in
            session.refreshTextDisplayMode()
        }
        .onPlayPauseCommand {
            session.togglePlayback()
        }
        .onExitCommand {
            if showingPlaybackOptions || stageMode != .cover {
                switchStage(to: .cover, focusTarget: panelTrigger)
            } else if focusedID?.hasPrefix("lyric.") == true || focusedID == "lyrics.heading" {
                moveFocus(to: panelTrigger == "mode.lyrics" ? "mode.lyrics" : "transport.play")
            } else if let onMinimize {
                onMinimize()
            } else {
                session.stop()
                dismiss()
            }
        }
        .onChange(of: session.didFinishQueue) { finished in
            if finished {
                if let onMinimize {
                    onMinimize()
                } else {
                    dismiss()
                }
            }
        }
        .fullScreenCover(isPresented: $showingSleepTimerSheet) {
            TVAudioSleepTimerOverlay()
                .onPlayPauseCommand { session.togglePlayback() }
        }
        .onChange(of: showingSleepTimerSheet) { shown in
            if !shown && showingPlaybackOptions { moveFocus(to: "transport.sleepTimer") }
        }
        .fullScreenCover(isPresented: $showingPlaylistSheet) {
            if let songActions = session.currentTrack?.resolvedSongActions {
                TVAudioTrackActionOverlay(actions: songActions, onFavoriteChange: { liked in
                    currentTrackIsFavorite = liked
                })
                .onPlayPauseCommand { session.togglePlayback() }
            }
        }
        .onChange(of: showingPlaylistSheet) { shown in
            if !shown {
                currentTrackIsFavorite = session.currentTrack?.resolvedSongActions?.isFavorite() ?? false
                if showingPlaybackOptions { moveFocus(to: "transport.addPlaylist") }
            }
        }
    }

    private var artworkBackdrop: some View {
        // Default split cover+lyrics view steps back full-screen imagery & ambient particles for calm legibility.
        AudioNowPlayingBackdrop(
            artwork: nil,
            primary: session.ambientPalette.primaryColor,
            secondary: session.ambientPalette.secondaryColor,
            accent: session.ambientPalette.accentGlow,
            isPlaying: false
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Panel controls

    private func dockIconButton(
        _ title: String,
        symbol: String,
        id: String,
        active: Bool = false,
        accent: Color = TVTheme.accent,
        accessibilityLabel: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        ZStack {
            Button(action: action) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .semibold))
                    .frame(width: 56, height: 56)
            }
            .buttonStyle(TVDockIconButtonStyle(active: active, accent: accent))
            .focused($focusedID, equals: id)
            .accessibilityLabel(accessibilityLabel ?? title)
            .accessibilityIdentifier("tv.audio." + id)
        }
        .overlay(alignment: .bottom) {
            if focusedID == id {
                TVDockFocusLabelPill(text: title)
                    .offset(y: 44)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private func modeTabButton(
        _ title: String,
        symbol: String,
        mode: TVAudioStageMode,
        id: String,
        secondary: Bool = false
    ) -> some View {
        let active: Bool = switch mode {
        case .lyrics:
            (focusedID?.hasPrefix("lyric.") == true || focusedID == "lyrics.heading") && !showingPlaybackOptions
        case .queue:
            stageMode == .queue && !showingPlaybackOptions
        case .cover:
            stageMode == .cover && !showingPlaybackOptions
        }
        return dockIconButton(title, symbol: symbol, id: id, active: active) {
            panelTrigger = id
            if mode == .lyrics {
                showingPlaybackOptions = false
                stageMode = .cover
                moveFocus(to: focusDestination(for: .lyrics))
            } else {
                switchStage(to: mode, focusTarget: focusDestination(for: mode))
            }
        }
    }

    private func switchStage(to mode: TVAudioStageMode, focusTarget: String? = nil) {
        withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.22)) {
            showingPlaybackOptions = false
            stageMode = mode
        }
        moveFocus(to: focusTarget)
    }

    private func togglePlaybackOptions() {
        panelTrigger = "transport.options"
        withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.22)) { showingPlaybackOptions.toggle() }
        moveFocus(to: showingPlaybackOptions ? "transport.repeat" : "transport.options")
    }

    private func moveFocus(to target: String?) {
        guard let target else { return }
        preferredFocus = target
        focusedID = target
        DispatchQueue.main.async {
            if self.focusedID != target {
                self.focusedID = target
            }
        }
    }

    private func focusDestination(for mode: TVAudioStageMode) -> String? {
        switch mode {
        case .cover:
            return "transport.play"
        case .lyrics:
            if let currentID = session.displayedLyricID,
               session.lyricLines.contains(where: { $0.id == currentID && $0.seconds != nil && !$0.text.isEmpty }) {
                return "lyric.\(currentID)"
            }
            if let firstTimed = session.lyricLines.first(where: { $0.seconds != nil && !$0.text.isEmpty }) {
                return "lyric.\(firstTimed.id)"
            }
            return "lyrics.heading"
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
        let transition: AnyTransition = reducesMotion ? .identity : .opacity
        if showingPlaybackOptions {
            playbackOptions.padding(80).transition(transition)
        } else {
            switch stageMode {
            case .cover: coverHeroStage.transition(transition)
            case .lyrics: lyricsFullStage.padding(.horizontal, 80).padding(.vertical, 56).transition(transition)
            case .queue: queueFullStage.padding(.horizontal, 80).padding(.vertical, 56).transition(transition)
            }
        }
    }

    private var coverHeroStage: some View {
        VStack(spacing: 20) {
            HStack(alignment: .center, spacing: 56) {
                leftCoverAndMetaColumn
                    .frame(width: 460)

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Text("歌词")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(focusedID == "lyrics.heading" ? TVTheme.accent : .white.opacity(0.66))
                            .focusable(!session.hasTimedLyrics || focusedID == "lyrics.heading")
                            .focused($focusedID, equals: "lyrics.heading")
                            .accessibilityIdentifier("tv.audio.lyrics.heading")
                        if session.hasTimedLyrics {
                            Text("上下选词 · 确定跳至此句")
                                .font(.system(size: 18))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        Spacer()
                    }
                    lyricsPanel
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .focusSection()
            }
            .frame(maxHeight: .infinity)

            bottomControlDock
        }
        .frame(maxWidth: 1620)
        .padding(.horizontal, 80)
        .padding(.bottom, 42)
        .padding(.top, 44)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            if let error = session.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange).lineLimit(2).padding(12)
                    .background(.black.opacity(0.75), in: Capsule())
                    .padding(.top, 16)
            } else if session.isLoading {
                ProgressView().padding(12)
                    .background(.black.opacity(0.50), in: Capsule())
                    .padding(.top, 16)
            }
        }
    }

    private var leftCoverAndMetaColumn: some View {
        VStack(alignment: .leading, spacing: 20) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.white.opacity(0.06))
                if let image = session.artworkImage, let cg = image.cgImage {
                    let pixels = CGSize(width: cg.width, height: cg.height)
                    let isLowRes = min(pixels.width, pixels.height) < 600
                    let targetW = isLowRes ? min(380, pixels.width) : 380
                    let targetH = isLowRes ? min(380, pixels.height) : 380
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: targetW, maxHeight: targetH)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 84, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            .frame(width: 400, height: 400)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 1)
            )
            .accessibilityLabel("专辑封面")
            .accessibilityIdentifier("tv.audio.artwork")

            VStack(alignment: .leading, spacing: 8) {
                Text(session.trackTitle)
                    .font(.system(size: 36, weight: .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .accessibilityIdentifier("tv.audio.title")

                if !session.trackSubtitle.isEmpty {
                    Text(session.trackSubtitle)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(1)
                }

                HStack(spacing: 12) {
                    if !session.formatBadge.isEmpty {
                        Text(session.formatBadge)
                            .font(.system(size: 17, weight: .medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.60))
                            .lineLimit(1)
                    }
                    if let songActions = session.currentTrack?.resolvedSongActions {
                        Text(songActions.scopeBadgeText)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(songActions.favoritesSyncToServer ? .green.opacity(0.9) : .white.opacity(0.72))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(.white.opacity(0.10), in: Capsule())
                            .accessibilityIdentifier("tv.audio.favorite_scope_badge")
                    }
                }
            }
            .frame(maxWidth: 420, alignment: .leading)
        }
    }

    // MARK: - Selectable Seekable Lyrics Full Stage

    private var lyricsFullStage: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                Text("歌词")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(focusedID == "lyrics.heading" ? TVTheme.accent : Color.white)
                    .accessibilityAddTraits(.isHeader)
                    .focusable(!session.hasTimedLyrics || focusedID == "lyrics.heading")
                    .focused($focusedID, equals: "lyrics.heading")
                    .accessibilityIdentifier("tv.audio.lyrics.heading")
                if session.hasTimedLyrics {
                    Text("遥控器上下选词，按确定跳至此句")
                        .font(.system(size: 19))
                        .foregroundStyle(.white.opacity(0.56))
                }
                Spacer()
            }

            lyricsPanel

            if !session.lyricCredits.isEmpty {
                Text(session.lyricCredits.joined(separator: " · "))
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: 1420, maxHeight: .infinity)
        .frame(maxWidth: .infinity)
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
            GeometryReader { geometry in
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(session.lyricLines) { line in
                                lyricRow(line)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, max(0, (geometry.size.height - 92) / 2))
                    }
                    .onAppear {
                        let initial = session.displayedLyricID
                            ?? session.lyricLines.first(where: { $0.seconds != nil && !$0.text.isEmpty })?.id
                        if let initial { proxy.scrollTo(initial, anchor: .center) }
                    }
                    .onChange(of: session.displayedLyricID) { targetID in
                        guard let targetID, !(focusedID?.hasPrefix("lyric.") ?? false) else { return }
                        withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.30)) {
                            proxy.scrollTo(targetID, anchor: .center)
                        }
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
                Text("播放队列")
                    .font(.system(size: 32, weight: .bold))
                if let index = session.queue.currentIndex {
                    Text("第 \(index + 1) / \(session.queue.count) 首")
                        .font(.system(size: 21, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.70))
                }
                Spacer()
                Text("长按曲目管理队列")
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
                                        Text(AudioDisplayText.display((item.title as NSString).deletingPathExtension))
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
                            .accessibilityIdentifier("tv.audio.queue.track.\(index)")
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

    // MARK: - Full-Width Uncrowded Bottom Control Dock

    private var bottomControlDock: some View {
        let hasPrev = session.queue.count > 1 && session.queue.canGoPrevious
        let hasNext = session.queue.count > 1 && session.queue.canGoNext
        let songActions = session.currentTrack?.resolvedSongActions
        let hasFavorite = songActions != nil

        return VStack(spacing: 18) {
            scrubberBar

            HStack(alignment: .center, spacing: 24) {
                // Left zone: "更多" + conditional source-scoped Heart (hidden when unsupported)
                HStack(alignment: .center, spacing: 18) {
                    dockIconButton("更多", symbol: "ellipsis", id: "transport.options", active: showingPlaybackOptions) {
                        togglePlaybackOptions()
                    }
                    .onMoveCommand { direction in
                        switch direction {
                        case .up: moveFocus(to: "transport.scrubber")
                        case .right:
                            if hasFavorite {
                                moveFocus(to: "dock.favorite")
                            } else {
                                moveFocus(to: hasPrev ? "transport.prev" : "transport.play")
                            }
                        default: break
                        }
                    }

                    if let songActions {
                        let shortHeartLabel = songActions.favoritesSyncToServer
                            ? (currentTrackIsFavorite ? "已喜欢·服务" : "喜欢·服务")
                            : (currentTrackIsFavorite ? "已本机收藏" : "本机收藏")
                        dockIconButton(
                            shortHeartLabel,
                            symbol: currentTrackIsFavorite ? "heart.fill" : "heart",
                            id: "dock.favorite",
                            active: currentTrackIsFavorite,
                            accent: .pink,
                            accessibilityLabel: songActions.favoriteTitle(currentTrackIsFavorite)
                        ) {
                            Task { @MainActor in
                                let outcome = await songActions.toggleFavorite()
                                currentTrackIsFavorite = outcome.liked
                            }
                        }
                        .onMoveCommand { direction in
                            switch direction {
                            case .up: moveFocus(to: "transport.scrubber")
                            case .left: moveFocus(to: "transport.options")
                            case .right: moveFocus(to: hasPrev ? "transport.prev" : "transport.play")
                            default: break
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Center zone: ONLY Prev / Play / Next (Play stays dead-center; all icons share midY)
                HStack(alignment: .center, spacing: 26) {
                    if hasPrev {
                        transportButton("上一曲", symbol: "backward.end.fill", id: "transport.prev") {
                            session.playPrevious()
                        }
                        .onMoveCommand { direction in
                            switch direction {
                            case .up: moveFocus(to: "transport.scrubber")
                            case .left: moveFocus(to: hasFavorite ? "dock.favorite" : "transport.options")
                            case .right: moveFocus(to: "transport.play")
                            default: break
                            }
                        }
                    } else {
                        Color.clear.frame(width: 56, height: 56).accessibilityHidden(true)
                    }

                    transportButton(
                        session.isPlaying ? "暂停" : "播放",
                        symbol: session.isPlaying ? "pause.fill" : "play.fill",
                        id: "transport.play",
                        emphasized: true
                    ) {
                        session.togglePlayback()
                    }
                    .onMoveCommand { direction in
                        switch direction {
                        case .up:
                            moveFocus(to: "transport.scrubber")
                        case .left:
                            moveFocus(to: hasPrev ? "transport.prev" : (hasFavorite ? "dock.favorite" : "transport.options"))
                        case .right:
                            moveFocus(to: hasNext ? "transport.next" : "mode.lyrics")
                        default:
                            break
                        }
                    }

                    if hasNext {
                        transportButton("下一曲", symbol: "forward.end.fill", id: "transport.next") {
                            session.playNext()
                        }
                        .onMoveCommand { direction in
                            switch direction {
                            case .up: moveFocus(to: "transport.scrubber")
                            case .left: moveFocus(to: "transport.play")
                            case .right: moveFocus(to: "mode.lyrics")
                            default: break
                            }
                        }
                    } else {
                        Color.clear.frame(width: 56, height: 56).accessibilityHidden(true)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)

                // Right zone: Lyrics focus jump & Queue drawer
                HStack(alignment: .center, spacing: 18) {
                    modeTabButton("歌词", symbol: "quote.bubble", mode: .lyrics, id: "mode.lyrics")
                        .onMoveCommand { direction in
                            switch direction {
                            case .up: moveFocus(to: "transport.scrubber")
                            case .left: moveFocus(to: hasNext ? "transport.next" : "transport.play")
                            case .right: moveFocus(to: "mode.queue")
                            default: break
                            }
                        }
                    modeTabButton("队列", symbol: "list.bullet", mode: .queue, id: "mode.queue", secondary: true)
                        .onMoveCommand { direction in
                            switch direction {
                            case .up: moveFocus(to: "transport.scrubber")
                            case .left: moveFocus(to: "mode.lyrics")
                            default: break
                            }
                        }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.bottom, 16)
            .focusSection()
        }
    }

    private var playbackOptions: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("播放选项")
                .font(.system(size: 34, weight: .bold))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 20), GridItem(.flexible())], spacing: 16) {
                playbackOption("循环", value: repeatTitle,
                    symbol: session.queue.repeatMode == .one ? "repeat.1" : "repeat", id: "transport.repeat",
                    active: session.queue.repeatMode != .off) { session.cycleRepeatMode() }
                playbackOption("随机", value: session.queue.shuffleEnabled ? "开" : "关",
                    symbol: "shuffle", id: "transport.shuffle", active: session.queue.shuffleEnabled) { session.toggleShuffle() }
                playbackOption("播放速度", value: "\(String(format: "%g", session.playbackRate))×",
                    symbol: "speedometer", id: "transport.rate",
                    active: abs(session.playbackRate - 1) > 0.01) { session.cyclePlaybackRate() }
                playbackOption("从头播放", symbol: "arrow.counterclockwise", id: "transport.restart") {
                    session.restartFromBeginning()
                }
                TVAudioSleepTimerOption(focusedID: $focusedID) { showingSleepTimerSheet = true }
                playbackOption(
                    "背景微粒",
                    value: particlesEnabled ? "开" : "关",
                    symbol: "sparkles",
                    id: "transport.particles",
                    active: particlesEnabled
                ) {
                    particlesEnabled.toggle()
                }
                if let onStopAndClear {
                    playbackOption("停止播放", value: "清空队列", symbol: "stop.circle", id: "transport.stop") {
                        onStopAndClear()
                    }
                }
            }
            .focusSection()
            if let songActions = session.currentTrack?.resolvedSongActions {
                VStack(alignment: .leading, spacing: 12) {
                    Text("曲目操作 · \(songActions.sourceLabel)")
                        .font(.system(size: 26, weight: .bold))
                    HStack(spacing: 20) {
                        playbackOption(
                            songActions.favoriteTitle(currentTrackIsFavorite),
                            value: currentTrackIsFavorite ? songActions.scopeBadgeText : nil,
                            symbol: currentTrackIsFavorite ? "heart.fill" : "heart",
                            id: "transport.favorite",
                            active: currentTrackIsFavorite
                        ) {
                            Task { @MainActor in
                                let outcome = await songActions.toggleFavorite()
                                currentTrackIsFavorite = outcome.liked
                            }
                        }
                        if songActions.supportsPlaylists {
                            playbackOption(
                                "加入歌单…",
                                symbol: "text.badge.plus",
                                id: "transport.addPlaylist"
                            ) {
                                showingPlaylistSheet = true
                            }
                        }
                    }
                    .focusSection()
                    Text(songActions.favoriteDisclosure)
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("tv.audio.favorite_disclosure")
                }
            }
            Text([session.formatBadge, session.lyricsSourceLabel].compactMap { $0 }.joined(separator: " · "))
                .font(.system(size: 21).monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("tv.audio.format_details")
            Label("音频输出在 Apple TV 控制中心", systemImage: "airplay.audio")
                .font(.system(size: 20))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 1080)
        .padding(.horizontal, 26)
    }

    private func playbackOption(
        _ title: String, value: String? = nil, symbol: String, id: String, active: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            TVAudioPlaybackOptionLabel(title: title, value: value, symbol: symbol)
        }
        .buttonStyle(TVStageRowButtonStyle(accent: TVTheme.accent, selected: active))
        .focused($focusedID, equals: id)
        .accessibilityIdentifier("tv.audio." + id)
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
                    if session.durationSeconds > 0 { session.jump(by: -15) }
                case .right:
                    if session.durationSeconds > 0 { session.jump(by: 15) }
                case .down:
                    focusedID = "transport.play"
                default:
                    break
                }
            }
            .accessibilityLabel(session.durationSeconds > 0 ? "进度条，左右方向键快退或快进 15 秒" : "进度条，当前不可定位")
            .accessibilityIdentifier("tv.audio.transport.scrubber")

            HStack {
                Text(clockText(session.elapsedSeconds)).accessibilityIdentifier("tv.audio.elapsed")
                Spacer()
                if scrubberFocused && session.durationSeconds > 0 {
                    Text("按左右键快进 / 快退 15 秒")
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
        ZStack {
            Button(action: action) {
                Image(systemName: symbol)
                    .font(.system(size: emphasized ? 30 : 24, weight: .semibold))
                    .frame(width: emphasized ? 72 : 56, height: emphasized ? 72 : 56)
            }
            .buttonStyle(TVPrimaryTransportButtonStyle(emphasized: emphasized))
            .disabled(disabled)
            .focused($focusedID, equals: id)
            .accessibilityLabel(label)
            .accessibilityIdentifier("tv.audio." + id)
        }
        .overlay(alignment: .bottom) {
            if focusedID == id, !label.isEmpty {
                TVDockFocusLabelPill(text: label)
                    .offset(y: emphasized ? 36 : 44)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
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

private struct TVDockFocusLabelPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(.black.opacity(0.84), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 1))
    }
}

private struct TVDockIconButtonStyle: ButtonStyle {
    var active: Bool = false
    var accent: Color = TVTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        BodyView(configuration: configuration, active: active, accent: accent)
    }

    private struct BodyView: View {
        let configuration: Configuration
        let active: Bool
        let accent: Color
        @Environment(\.isFocused) private var isFocused
        @Environment(\.accessibilityReduceMotion) private var reducesMotion

        var body: some View {
            configuration.label
                .foregroundStyle(isFocused ? .black : (active ? accent : Color.white.opacity(0.84)))
                .background {
                    Circle()
                        .fill(isFocused ? Color.white : (active ? accent.opacity(0.20) : Color.white.opacity(0.08)))
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    isFocused ? Color.white : (active ? accent.opacity(0.55) : Color.white.opacity(0.14)),
                                    lineWidth: isFocused ? 2.5 : 1
                                )
                        }
                }
                .shadow(color: isFocused ? Color.white.opacity(0.32) : .clear, radius: 14, y: 4)
                .scaleEffect(reducesMotion ? 1.0 : (configuration.isPressed ? 0.94 : (isFocused ? 1.10 : 1.0)))
                .animation(reducesMotion ? nil : .easeOut(duration: 0.16), value: isFocused)
                .animation(reducesMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
        }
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
        @Environment(\.accessibilityReduceMotion) private var reducesMotion

        var body: some View {
            configuration.label
                .foregroundStyle(foreground)
                .background {
                    Circle()
                        .fill(background)
                        .overlay {
                            Circle()
                                .strokeBorder(isFocused ? Color.white : Color.white.opacity(0.14),
                                              lineWidth: isFocused ? 2.5 : 1)
                        }
                }
                .shadow(color: isFocused ? Color.white.opacity(0.36) : .clear, radius: 18, y: 6)
                .opacity(isEnabled ? 1 : 0.35)
                .scaleEffect(reducesMotion ? 1.0 : (configuration.isPressed ? 0.94 : (isFocused ? 1.09 : 1.0)))
                .animation(reducesMotion ? nil : .easeOut(duration: 0.16), value: isFocused)
                .animation(reducesMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
        }

        private var foreground: Color {
            if isFocused || emphasized { return .black }
            return .white
        }

        private var background: Color {
            if isFocused { return .white }
            if emphasized { return Color.white.opacity(0.92) }
            return Color.white.opacity(0.08)
        }
    }
}

private struct TVAudioPlaybackOptionLabel: View {
    let title: String
    let value: String?
    let symbol: String

    var body: some View {
        HStack(spacing: 16) {
            Label(title, systemImage: symbol)
                .font(.system(size: 23, weight: .semibold))
            Spacer(minLength: 14)
            if let value {
                Text(value).font(.system(size: 21, weight: .medium).monospacedDigit())
            }
        }
        .padding(.horizontal, 22)
        .frame(minHeight: 64)
        .accessibilityElement(children: .combine)
    }
}

private struct TVAudioSleepTimerOption: View {
    var focusedID: FocusState<String?>.Binding
    let openSheet: () -> Void
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        Button(action: openSheet) {
            TVAudioPlaybackOptionLabel(title: "睡眠定时", value: sleepTimer.compactBadgeText ?? "关",
                symbol: sleepTimer.isActive ? "moon.zzz.fill" : "moon.zzz")
        }
        .buttonStyle(TVStageRowButtonStyle(accent: TVTheme.accent, selected: sleepTimer.isActive))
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
                        .accessibilityIdentifier("tv.audio.sleep_timer.sheet")
                    Text("定时到达后将自动暂停播放并清理锁屏与控制中心状态（当前：\(sleepTimer.statusDescription)）")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                MediaNavigationActionButton(Text("完成"), accent: TVTheme.accent) { dismiss() }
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

struct TVAudioTrackActionOverlay: View {
    let actions: TVAudioSongActions
    var onFavoriteChange: ((Bool) -> Void)? = nil

    init(actions: TVAudioSongActions, onFavoriteChange: ((Bool) -> Void)? = nil) {
        self.actions = actions
        self.onFavoriteChange = onFavoriteChange
    }

    init(bridge: AudioStationTrackActionBridge, onFavoriteChange: ((Bool) -> Void)? = nil) {
        self.actions = .audioStation(bridge)
        self.onFavoriteChange = onFavoriteChange
    }

    @Environment(\.dismiss) private var dismiss
    @State private var liked = false
    @State private var loading = true
    @State private var playlists: [TVAudioEditablePlaylistOption] = []
    @State private var writingPlaylistID: String?
    @State private var statusMessage: String?
    @State private var showingCreateAlert = false
    @State private var newPlaylistName = ""
    @State private var isCreating = false
    @State private var pendingCreatedPlaylist: TVAudioEditablePlaylistOption?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("歌曲操作 · \(actions.sourceLabel)")
                        .font(.system(size: 42, weight: .bold))
                        .accessibilityIdentifier("tv.audio.playlist.sheet")
                    Text([actions.trackTitle, actions.trackSubtitle]
                        .filter { !$0.isEmpty }
                        .joined(separator: " · "))
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                MediaNavigationActionButton(Text("完成"), accent: TVTheme.accent) { dismiss() }
                    .accessibilityIdentifier("tv.audio.playlist.done")
            }

            Button {
                Task { @MainActor in
                    let outcome = await actions.toggleFavorite()
                    liked = outcome.liked
                    onFavoriteChange?(outcome.liked)
                    if let error = outcome.error, !error.isEmpty {
                        statusMessage = error
                    }
                }
            } label: {
                HStack(spacing: 18) {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 26))
                        .foregroundStyle(liked ? TVTheme.accent : .secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(actions.favoriteTitle(liked))
                            .font(.system(size: 26, weight: .semibold))
                        Text(actions.favoriteDisclosure)
                            .font(.system(size: 19))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
            }
            .buttonStyle(TVStageRowButtonStyle(accent: TVTheme.accent, selected: liked, baseFill: Color.white.opacity(0.08)))
            .frame(maxWidth: 960, alignment: .leading)
            .accessibilityIdentifier("tv.audio.playlist.favorite")

            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityIdentifier("tv.audio.playlist.status")
            }

            if !actions.supportsPlaylists || !actions.canEditPlaylists() {
                Text("当前账号缺少可写歌单权限（只读）或授权已切换，无法写入歌单。")
                    .font(.system(size: 24))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("tv.audio.playlist.readonly")
            } else if loading {
                HStack(spacing: 14) {
                    ProgressView()
                    Text("正在读取可编辑歌单…").font(.system(size: 24))
                }
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        if playlists.isEmpty {
                            Text("暂无可编辑的普通歌单（系统预设、共享或智能歌单不可写入）")
                                .font(.system(size: 24))
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("tv.audio.playlist.empty")
                        }
                        ForEach(playlists) { playlist in
                            Button {
                                Task {
                                    writingPlaylistID = playlist.id
                                    let result = await actions.addToPlaylist(playlist)
                                    writingPlaylistID = nil
                                    statusMessage = result.message
                                }
                            } label: {
                                HStack(spacing: 18) {
                                    Image(systemName: "music.note.list")
                                        .font(.system(size: 24))
                                        .foregroundStyle(TVTheme.accent)
                                    Text(AudioDisplayText.simplified(playlist.name))
                                        .font(.system(size: 26, weight: .semibold))
                                    Spacer()
                                    if writingPlaylistID == playlist.id {
                                        ProgressView()
                                    }
                                }
                                .padding(.horizontal, 24)
                                .padding(.vertical, 18)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .disabled(writingPlaylistID != nil || isCreating)
                            .buttonStyle(TVStageRowButtonStyle(accent: TVTheme.accent, selected: false, baseFill: Color.white.opacity(0.08)))
                            .accessibilityIdentifier("tv.audio.playlist.target." + playlist.id)
                        }

                        if actions.createAndAddToPlaylist != nil {
                            if let pendingCreatedPlaylist {
                                Button {
                                    Task {
                                        guard let handler = actions.createAndAddToPlaylist else { return }
                                        isCreating = true
                                        let outcome = await handler(pendingCreatedPlaylist.name, pendingCreatedPlaylist)
                                        isCreating = false
                                        switch outcome {
                                        case .added(let created, let count):
                                            self.pendingCreatedPlaylist = nil
                                            statusMessage = TVAudioPlaylistWriteFeedback.added(playlistName: created.name, trackCount: count).message
                                        case .createdNeedsAddRetry(_, let reason):
                                            statusMessage = "仅重试加入「\(pendingCreatedPlaylist.name)」仍失败：\(reason)"
                                        case .readOnly:
                                            self.pendingCreatedPlaylist = nil
                                            statusMessage = TVAudioPlaylistWriteFeedback.readOnly.message
                                        case .accountChanged:
                                            self.pendingCreatedPlaylist = nil
                                            statusMessage = TVAudioPlaylistWriteFeedback.accountChanged.message
                                        case .failed(let reason):
                                            statusMessage = reason
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 18) {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.system(size: 24))
                                            .foregroundStyle(.orange)
                                        Text("仅重试加入「\(pendingCreatedPlaylist.name)」（不重复建表）")
                                            .font(.system(size: 24, weight: .semibold))
                                        Spacer()
                                    }
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 18)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .disabled(writingPlaylistID != nil || isCreating)
                                .buttonStyle(TVStageRowButtonStyle(accent: .orange, selected: false, baseFill: Color.white.opacity(0.08)))
                                .accessibilityIdentifier("tv.audio.playlist.retry_add")
                            }

                            Button {
                                newPlaylistName = ""
                                showingCreateAlert = true
                            } label: {
                                HStack(spacing: 18) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 24))
                                        .foregroundStyle(TVTheme.accent)
                                    Text("新建歌单并加入此曲目")
                                        .font(.system(size: 26, weight: .semibold))
                                    Spacer()
                                    if isCreating { ProgressView() }
                                }
                                .padding(.horizontal, 24)
                                .padding(.vertical, 18)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .disabled(writingPlaylistID != nil || isCreating)
                            .buttonStyle(TVStageRowButtonStyle(accent: TVTheme.accent, selected: false, baseFill: Color.white.opacity(0.08)))
                            .accessibilityIdentifier("tv.audio.playlist.create")
                        }
                    }
                    .frame(maxWidth: 960, alignment: .leading)
                }
            }

            Spacer()
        }
        .alert("新建歌单并加入", isPresented: $showingCreateAlert) {
            TextField("输入新歌单名称", text: $newPlaylistName)
            Button("取消", role: .cancel) {}
            Button("创建并加入") {
                let targetName = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !targetName.isEmpty, let handler = actions.createAndAddToPlaylist else { return }
                Task {
                    isCreating = true
                    let outcome = await handler(targetName, pendingCreatedPlaylist)
                    isCreating = false
                    switch outcome {
                    case .added(let created, let count):
                        pendingCreatedPlaylist = nil
                        if !playlists.contains(where: { $0.id == created.id }) {
                            playlists.insert(created, at: 0)
                        }
                        statusMessage = TVAudioPlaylistWriteFeedback.added(playlistName: created.name, trackCount: count).message
                    case .createdNeedsAddRetry(let created, let reason):
                        pendingCreatedPlaylist = created
                        if !playlists.contains(where: { $0.id == created.id }) {
                            playlists.insert(created, at: 0)
                        }
                        statusMessage = "已创建「\(created.name)」，但加歌失败：\(reason)"
                    case .readOnly:
                        pendingCreatedPlaylist = nil
                        statusMessage = TVAudioPlaylistWriteFeedback.readOnly.message
                    case .accountChanged:
                        pendingCreatedPlaylist = nil
                        statusMessage = TVAudioPlaylistWriteFeedback.accountChanged.message
                    case .failed(let reason):
                        statusMessage = reason
                    }
                }
            }
        } message: {
            Text("创建个人私有歌单并将《\(actions.trackTitle)》加入其中。")
        }
        .padding(70)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(TVTheme.background.ignoresSafeArea())
        .onExitCommand { dismiss() }
        .onAppear {
            liked = actions.isFavorite()
        }
        .task {
            loading = true
            playlists = await actions.loadEditablePlaylists()
            loading = false
        }
    }
}

/// Concept sketch (16:9) of Apple TV album detail: left cover & album info + Play All, right vertical track list
/// preserving original track order, full-album queue semantics, and Back-return focus highlight.
struct TVAlbumDetailSketchView: View {
    let artworkImage: UIImage?
    let canvasSize: CGSize

    var body: some View {
        let palette = AudioArtworkPalette.extract(from: artworkImage)
        let sampleTracks: [(num: String, title: String, artist: String, duration: String, current: Bool)] = [
            ("01", "夜曲", "周杰伦", "03:46", true),
            ("02", "蓝色风暴", "周杰伦", "04:44", false),
            ("03", "发如雪", "周杰伦", "04:59", false),
            ("04", "黑色毛衣", "周杰伦", "04:09", false),
            ("05", "四面楚歌", "周杰伦", "04:04", false),
            ("06", "枫", "周杰伦", "04:35", false),
            ("07", "浪漫手机", "周杰伦", "03:57", false),
            ("08", "逆鳞", "周杰伦", "03:51", false)
        ]

        ZStack {
            AudioNowPlayingBackdrop(
                artwork: nil,
                primary: palette.primaryColor,
                secondary: palette.secondaryColor,
                accent: palette.accentGlow,
                isPlaying: false
            )

            HStack(alignment: .top, spacing: 64) {
                // Left Pane: Cover + Album metadata + "播放全部"
                VStack(alignment: .leading, spacing: 26) {
                    Group {
                        if let artworkImage {
                            Image(uiImage: artworkImage)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Color.white.opacity(0.08)
                                .overlay(Image(systemName: "music.note").font(.system(size: 72)).foregroundStyle(.white.opacity(0.4)))
                        }
                    }
                    .frame(width: 420, height: 420)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 1.5))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("十一月的肖邦")
                            .font(.system(size: 46, weight: .bold))
                            .foregroundStyle(.white)
                        Text("周杰伦 · 2005 · 12 首曲目 · 直通 FLAC")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(.white.opacity(0.76))
                    }

                    HStack(spacing: 18) {
                        Label("全部播放", systemImage: "play.fill")
                            .font(.system(size: 23, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 34)
                            .padding(.vertical, 16)
                            .background(Color.white, in: Capsule())
                        Text("保持专辑原曲序与整张入队")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.62))
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: 450, alignment: .topLeading)

                // Right Pane: Vertical track list with aligned numbers, artist, duration, and Back-return marker
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("曲目列表（按原序 · 确定起播并入整专队列）")
                            .font(.system(size: 21, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.65))
                        Spacer()
                        Text("Back 返回保持原曲焦点")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.50))
                    }

                    VStack(spacing: 10) {
                        ForEach(sampleTracks, id: \.num) { row in
                            HStack(spacing: 20) {
                                Group {
                                    if row.current {
                                        Image(systemName: "speaker.wave.2.fill")
                                            .foregroundStyle(TVTheme.accent)
                                    } else {
                                        Text(row.num)
                                            .foregroundStyle(.white.opacity(0.50))
                                    }
                                }
                                .font(.system(size: 22, weight: .semibold).monospacedDigit())
                                .frame(width: 42, alignment: .trailing)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(row.title)
                                        .font(.system(size: 26, weight: row.current ? .bold : .medium))
                                        .foregroundStyle(.white)
                                    Text(row.artist)
                                        .font(.system(size: 18))
                                        .foregroundStyle(.white.opacity(0.60))
                                }
                                Spacer()
                                if row.current {
                                    Text("当前焦点 / 在播")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 4)
                                        .background(Color.white, in: Capsule())
                                }
                                Text(row.duration)
                                    .font(.system(size: 22, weight: .medium).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.75))
                                    .frame(width: 84, alignment: .trailing)
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 16)
                            .background(row.current ? Color.white.opacity(0.20) : Color.white.opacity(0.06),
                                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay {
                                if row.current {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.85), lineWidth: 2)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(.horizontal, 84)
            .padding(.vertical, 68)
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        .environment(\.colorScheme, .dark)
    }
}

struct TVAudioStageStaticPreview: View {
    let artworkImage: UIImage?
    let title: String
    let subtitle: String
    let canvasSize: CGSize
    var showParticles: Bool = false
    var particleTime: TimeInterval? = nil

    var body: some View {
        let palette = AudioArtworkPalette.extract(from: artworkImage)
        ZStack(alignment: .bottom) {
            TVAudioStageArtworkBackdropView(
                artworkImage: artworkImage,
                palette: palette,
                isPlaying: false,
                showParticles: showParticles,
                animatesParticles: false,
                staticParticleTime: particleTime,
                canvasSize: canvasSize
            )

            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.20)).frame(height: 6)
                        Capsule().fill(TVTheme.accent).frame(width: (canvasSize.width - 160) * 0.34, height: 6)
                        Circle().fill(.white).frame(width: 14, height: 14)
                            .offset(x: (canvasSize.width - 160) * 0.34 - 7)
                    }
                    HStack {
                        Text("01:36")
                        Spacer()
                        Text("-03:10")
                    }
                    .font(.system(size: 21, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.72))
                }

                HStack(alignment: .center, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(title)
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(subtitle)
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(.white.opacity(0.80))
                                .lineLimit(1)
                        }
                        Label("更多", systemImage: "ellipsis")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 18)
                            .frame(height: 46)
                            .background(Color.white.opacity(0.10), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1.5))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 22) {
                        Circle()
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 64, height: 64)
                            .overlay(Image(systemName: "backward.end.fill").font(.system(size: 25, weight: .semibold)).foregroundStyle(.white))
                        Circle()
                            .fill(Color.white)
                            .frame(width: 86, height: 86)
                            .overlay(Image(systemName: "pause.fill").font(.system(size: 34, weight: .semibold)).foregroundStyle(.black))
                        Circle()
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 64, height: 64)
                            .overlay(Image(systemName: "forward.end.fill").font(.system(size: 25, weight: .semibold)).foregroundStyle(.white))
                    }

                    HStack(spacing: 14) {
                        Label("歌词", systemImage: "quote.bubble")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 18)
                            .frame(height: 54)
                            .background(Color.white.opacity(0.10), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1.5))
                        Label("队列", systemImage: "list.bullet")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 18)
                            .frame(height: 54)
                            .background(Color.white.opacity(0.10), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1.5))
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .frame(maxWidth: 1520)
            .padding(.horizontal, 80)
            .padding(.bottom, 34)
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        .environment(\.colorScheme, .dark)
    }
}

/// Shared tvOS two-column album detail shell: pinned left artwork/metadata/Play All pane,
/// scrollable right vertical track list preserving original order and Back-return focus.
struct TVAlbumDetailSplitContainer<Cover: View, PlayAll: View, TrackRows: View>: View {
    private var stacked = TVActiveStackedTheme()
    let title: String
    let titleIdentifier: String
    let metadataItems: [String]
    let tracksHeader: String
    let isLoading: Bool
    let errorMessage: String?
    let emptyText: String
    let isEmpty: Bool
    @ViewBuilder let cover: () -> Cover
    @ViewBuilder let playAll: () -> PlayAll
    @ViewBuilder let trackRows: () -> TrackRows

    var body: some View {
        HStack(alignment: .top, spacing: stacked.isActive ? TVLayout.gap : 56) {
            VStack(alignment: .leading, spacing: 24) {
                cover()
                    .frame(width: 380, height: 380)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(stacked.isActive ? 0 : 0.16), lineWidth: 1.5)
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 10) {
                    Text(title)
                        .font(.system(size: 46, weight: stacked.isActive ? .regular : .bold))
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(titleIdentifier)
                    let summary = metadataItems.filter { !$0.isEmpty }.joined(separator: " · ")
                    if !summary.isEmpty {
                        Text(summary)
                            .font(TVType.caption)
                            .foregroundStyle(.white.opacity(0.74))
                            .lineLimit(2)
                    }
                }

                playAll()

                Spacer(minLength: 0)
            }
            .frame(width: 440, alignment: .topLeading)
            .focusSection()

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(tracksHeader)
                        .font(TVType.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.72))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(stacked.isActive ? "tv.album.stacked.trackHeading" : "tv.album.trackHeading")
                    Spacer()
                }
                Rectangle()
                    .fill(.white.opacity(0.15))
                    .frame(height: 1)
                    .accessibilityHidden(true)

                if isLoading {
                    ProgressView("正在加载曲目…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(TVType.body)
                        .foregroundStyle(.orange)
                } else if isEmpty {
                    Text(emptyText)
                        .font(TVType.body)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            trackRows()
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .tvStackedFocusSection(active: stacked.isActive)
        }
        .tvPageInsets()
    }
}

/// Shared tvOS track row content separating track number, active-playing badge, and focus ring.
struct TVAlbumTrackRowContent: View {
    let trackNumber: Int
    let title: String
    let subtitle: String
    let durationText: String
    let isCurrentlyPlaying: Bool
    let isFavorite: Bool

    var body: some View {
        HStack(spacing: 18) {
            Text(String(format: "%02d", max(1, trackNumber)))
                .font(.system(size: 22, weight: .semibold).monospacedDigit())
                .foregroundStyle(isCurrentlyPlaying ? TVTheme.accent : .white.opacity(0.62))
                .frame(width: 42, alignment: .trailing)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(TVType.body.weight(isCurrentlyPlaying ? .bold : .semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(TVType.caption)
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Keep badge nodes structurally present (zero-sized + accessibilityHidden when inactive)
            // so track switches under fullScreenCover never rebuild the Button hierarchy or drop focus.
            HStack(spacing: isCurrentlyPlaying ? 16 : 0) {
                Label("在播", systemImage: "speaker.wave.2.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, isCurrentlyPlaying ? 12 : 0)
                    .padding(.vertical, isCurrentlyPlaying ? 5 : 0)
                    .background(TVTheme.accent, in: Capsule())
                    .frame(width: isCurrentlyPlaying ? nil : 0, height: isCurrentlyPlaying ? nil : 0)
                    .opacity(isCurrentlyPlaying ? 1 : 0)
                    .clipped()
                    .accessibilityHidden(!isCurrentlyPlaying)

                Image(systemName: "heart.fill")
                    .font(.system(size: 19))
                    .foregroundStyle(TVTheme.accent)
                    .frame(width: isFavorite ? nil : 0, height: isFavorite ? nil : 0)
                    .opacity(isFavorite ? 1 : 0)
                    .clipped()
                    .accessibilityLabel("已喜欢")
                    .accessibilityHidden(!isFavorite)

                Text(durationText)
                    .font(TVType.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.76))
                    .frame(minWidth: 74, alignment: .trailing)
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 76)
        .contentShape(Rectangle())
    }
}

struct TVAlbumTrackRowStyle: ButtonStyle {
    let focused: Bool
    let isCurrentlyPlaying: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                .white.opacity(focused ? 0.16 : (isCurrentlyPlaying ? 0.10 : 0.055)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        focused ? TVTheme.accent : (isCurrentlyPlaying ? .white.opacity(0.28) : .clear),
                        lineWidth: focused ? 2.5 : 1
                    )
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
