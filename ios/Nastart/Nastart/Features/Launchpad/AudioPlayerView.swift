import AVFoundation
import Combine
import ImageIO
import MediaPlayer
import NetworkMedia
import SwiftUI
import UIKit
#if canImport(MobileVLCKit)
import MobileVLCKit
#endif

struct DedicatedAudioPlayerView: View {
    @ObservedObject var track: AudioPlaybackTrack
    var folderPlayback: FolderPlaybackSession?
    private let minimizePresentation: (() -> Void)?
    private let openQueue: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ObservedObject private var session: AudioPlaybackSession
    @State private var scrubPosition = 0.0
    @State private var isScrubbing = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    private var request: MediaPlaybackRequest { track.request }
    private var lyricPresentation: AudioLyricsPresentation { track.lyricPresentation }
    private var trackDisplay: AudioPlaybackTrack.TrackDisplay { track.display }
    @State private var pendingLyricSeek: LyricSeek?

    private struct LyricSeek: Equatable {
        let id = UUID()
        let line: AudioLyricLine
    }

    init(track: AudioPlaybackTrack, folderPlayback: FolderPlaybackSession? = nil,
         minimizePresentation: (() -> Void)? = nil, openQueue: (() -> Void)? = nil) {
        self.track = track
        session = track.session
        self.folderPlayback = folderPlayback
        self.minimizePresentation = minimizePresentation
        self.openQueue = openQueue
        _scrubPosition = State(initialValue: track.session.position)
    }

    var body: some View {
        GeometryReader { container in
            let usesWideStage = horizontalSizeClass == .regular && container.size.width >= 760
            Group {
                if usesWideStage {
                    wideStageLayout
                } else {
                    compactLayout
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(ambientBackdrop.ignoresSafeArea())
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if !isScrubbing { scrubPosition = session.position } }
        .onChange(of: session.position) { position in
            if !isScrubbing { scrubPosition = position }
        }
        .onChange(of: session.elapsedSeconds) { seconds in
            if let requested = pendingLyricSeek?.line.seconds, abs(seconds - requested) < 1 {
                pendingLyricSeek = nil
            }
        }
        .task(id: pendingLyricSeek?.id) {
            guard pendingLyricSeek != nil else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if !Task.isCancelled { pendingLyricSeek = nil }
        }
    }

    private var ambientBackdrop: some View {
        let palette = track.ambientPalette
        return ZStack {
            LinearGradient(
                colors: [
                    palette.primaryColor,
                    palette.secondaryColor,
                    Color(red: 0.045, green: 0.052, blue: 0.068),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [palette.accentGlow.opacity(0.32), .clear],
                center: .top,
                startRadius: 24,
                endRadius: 520
            )
            Color.black.opacity(0.24)
        }
        .animation(reducesMotion ? nil : .easeInOut(duration: 0.55), value: palette)
    }

    private var compactLayout: some View {
        VStack(spacing: 12) {
            toolbar
            mediaPanel
            mediaControls
            trackDetails
            progressControls
            transportControls
            playbackStatus
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .frame(maxWidth: 580)
    }

    private var wideStageLayout: some View {
        VStack(spacing: 16) {
            toolbar
            HStack(spacing: 36) {
                VStack(spacing: 16) {
                    Spacer(minLength: 0)
                    artworkView
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 340, maxHeight: 340)
                        .shadow(color: track.ambientPalette.accentGlow.opacity(0.35), radius: 28, y: 12)
                    trackDetails
                    progressControls
                    transportControls
                    playbackStatus
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: 420)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("audio.player.lyrics")
                            .font(.headline)
                        Spacer()
                        if lyricPresentation.usesOnlineLyrics {
                            Text("audio.player.lyrics_provider")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("audio.player.lyrics_provider")
                        }
                    }
                    if lyricPresentation.canToggle {
                        lyricsView
                    } else {
                        VStack(spacing: 10) {
                            Spacer()
                            Image(systemName: "quote.bubble")
                                .font(.system(size: 38))
                                .foregroundStyle(.white.opacity(0.42))
                            Text("audio.player.no_lyrics")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(24)
                .frame(maxWidth: 540, maxHeight: .infinity)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, 36)
        .padding(.bottom, 20)
    }

    private var toolbar: some View {
        HStack {
            Button {
                if let minimizePresentation { minimizePresentation() } else { dismiss() }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text(minimizePresentation == nil ? "action.done" : "audio.player.minimize"))
            .accessibilityIdentifier("audio.player.minimize")
            Spacer()
            Text("audio.player.now_playing")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            AudioSleepTimerToolbarBadge()
            PlaybackAirPlayRouteButton(prioritizesVideoDevices: false)
                .frame(width: 44, height: 44)
                .accessibilityLabel(Text("player.airplay"))
                .accessibilityIdentifier("audio.player.airplay")
            AudioPlayerMoreMenu(session: session)
        }
        .buttonStyle(.plain)
    }

    private var mediaPanel: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            Group {
                if lyricPresentation.showsLyrics {
                    lyricsView
                } else {
                    artworkView
                        .frame(width: side, height: side)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minHeight: 88, maxHeight: 500)
    }

    @ViewBuilder private var mediaControls: some View {
        if lyricPresentation.canToggle {
            VStack(spacing: 8) {
                if !lyricPresentation.showsLyrics, let previewLine = currentCompactLyricPreview {
                    Button { track.toggleLyrics() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "quote.opening")
                                .font(.caption2)
                                .foregroundStyle(track.ambientPalette.accentGlow)
                            Text(previewLine)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white.opacity(0.9))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                HStack(spacing: 14) {
                    Button { track.toggleLyrics() } label: {
                        Label(lyricPresentation.showsLyrics ? "audio.player.artwork" : "audio.player.lyrics",
                              systemImage: lyricPresentation.showsLyrics ? "square" : "text.alignleft")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(.white.opacity(0.09), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("audio.player.lyrics_toggle")
                    if lyricPresentation.showsLyrics, lyricPresentation.usesOnlineLyrics {
                        Text("audio.player.lyrics_provider")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("audio.player.lyrics_provider")
                    }
                }
            }
        } else if !track.lyricsAreLoading {
            Text("audio.player.no_lyrics")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var currentCompactLyricPreview: String? {
        if let active = currentLyricID,
           let line = lyricPresentation.lines.first(where: { $0.id == active }),
           !line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return line.text
        }
        return lyricPresentation.lines.first {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }?.text
    }

    private var trackDetails: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(trackDisplay.title)
                .font(.title2.weight(.bold))
                .lineLimit(2)
                .accessibilityIdentifier("audio.player.track_title")
            if !trackDisplay.artistAndAlbum.isEmpty {
                Text(trackDisplay.artistAndAlbum)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("audio.player.track_details")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var progressControls: some View {
        VStack(spacing: 2) {
            HStack {
                transportJump(-15, icon: "gobackward.15", label: "player.seek_backward")
                Slider(value: $scrubPosition, in: 0...1, onEditingChanged: { editing in
                    isScrubbing = editing
                    if !editing {
                        pendingLyricSeek = nil
                        session.seek(to: scrubPosition)
                    }
                })
                .disabled(!session.isSeekable)
                .tint(AppTheme.accent)
                transportJump(15, icon: "goforward.15", label: "player.seek_forward")
            }
            .buttonStyle(.plain)
            HStack {
                Text(session.currentTimeText)
                    .accessibilityIdentifier("audio.player.elapsed")
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let rate = trackDisplay.sampleRate, !request.fileExtensionHint.isEmpty {
                    let kilohertz = (rate / 1_000).formatted(.number.precision(.fractionLength(0...2)))
                    Text(verbatim: "\(kilohertz) kHz | \(session.formatLabel)")
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.white.opacity(0.08), in: Capsule())
                        .accessibilityIdentifier("audio.player.quality")
                }
                Text(session.durationText)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var transportControls: some View {
        if let folderPlayback, let openQueue {
            let controls = folderPlayback.transportControls(from: request.id, openQueue: openQueue) {
                pendingLyricSeek = nil
            }
            FolderTransportRow(controls: controls) { playButton }
        } else {
            HStack(spacing: AppTheme.controlSpacing) {
                playButton
            }
            .frame(maxWidth: .infinity)
            .buttonStyle(.plain)
        }
    }

    private var playButton: some View {
        Button { session.togglePlayback() } label: {
            Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                .font(.title2.weight(.bold))
                .foregroundStyle(.black)
                .frame(width: 60, height: 60)
                .background(.white, in: Circle())
        }
        .accessibilityLabel(Text(session.isPlaying ? "player.pause" : "player.play"))
        .accessibilityIdentifier("audio.player.play_pause")
    }

    private func transportJump(_ seconds: Double, icon: String, label: LocalizedStringKey) -> some View {
        Button {
            pendingLyricSeek = nil
            session.jump(by: seconds)
        } label: {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 48, height: 48)
        }
        .disabled(!session.isSeekable)
        .accessibilityLabel(Text(label))
    }

    @ViewBuilder private var playbackStatus: some View {
        if let errorMessage = session.errorMessage {
            HStack {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Button("action.retry") { session.play() }
            }
            .font(.caption)
        } else if session.isBuffering {
            ProgressView("audio.player.buffering")
                .font(.caption)
        }
    }

    private var currentLyricID: Int? {
        if let pendingLyricSeek { return pendingLyricSeek.line.id }
        return lyricPresentation.lines.last { $0.seconds.map { $0 <= session.elapsedSeconds } == true }?.id
    }

    private var artworkView: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.white.opacity(0.075))
                if let artwork = track.artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .accessibilityLabel(Text("audio.player.artwork"))
                        .accessibilityIdentifier("audio.player.album_cover")
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: min(geometry.size.width * 0.19, 74), weight: .light))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private enum LyricsAnchor: Hashable { case start }

    private var lyricsView: some View {
        GeometryReader { geometry in
            let centerInset = max(0, (geometry.size.height - 44) / 2)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        lyricsCredits.id(LyricsAnchor.start)
                        ForEach(lyricPresentation.lines) { line in
                            lyricRow(line).id(line.id)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, lyricPresentation.lines.first?.seconds == nil ? 0 : centerInset)
                    .padding(.bottom, centerInset)
                }
                .onAppear {
                    if let currentLyricID { proxy.scrollTo(currentLyricID, anchor: .center) }
                }
                .onChange(of: currentLyricID) { id in
                    withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.28)) {
                        if let id { proxy.scrollTo(id, anchor: .center) }
                        else { proxy.scrollTo(LyricsAnchor.start, anchor: .center) }
                    }
                }
            }
        }
    }

    private var lyricsCredits: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let text = trackDisplay.lyricist { Text("audio.player.credit.lyricist \(text)") }
            if let text = trackDisplay.composer { Text("audio.player.credit.composer \(text)") }
            if let text = trackDisplay.arranger { Text("audio.player.credit.arranger \(text)") }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder private func lyricRow(_ line: AudioLyricLine) -> some View {
        let isCurrent = line.id == currentLyricID
        let label = Text(line.text)
            .font(.title3.weight(isCurrent ? .semibold : .regular))
            .foregroundStyle(isCurrent || line.seconds == nil ? .white : .white.opacity(0.53))
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        if let seconds = line.seconds, !line.text.isEmpty {
            Button {
                if session.seekToLyric(at: seconds) { pendingLyricSeek = LyricSeek(line: line) }
            } label: {
                label
            }
            .buttonStyle(.plain)
            .disabled(!session.isSeekable)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
            .accessibilityIdentifier("audio.player.lyric.\(line.id)")
        } else {
            label.accessibilityHidden(line.text.isEmpty)
        }
    }

}

/// Used when playback is launched outside the app tabs, such as the playback lab.
struct StandaloneAudioPlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var folder: FolderPlaybackSession

    init(request: MediaPlaybackRequest) {
        _folder = StateObject(wrappedValue: FolderPlaybackSession(
            queue: MediaPlaybackQueue(requests: [request]), initial: PreparedFolderPlayback(request),
            prepare: { _, _ in nil }))
    }

    var body: some View {
        Group {
            if let track = folder.audioTrack { DedicatedAudioPlayerView(track: track) }
        }
        .onAppear {
            folder.onAudioClosed = { dismiss() }
            folder.start()
        }
        .onDisappear { folder.stop() }
    }
}

@MainActor
final class AudioPlaybackTrack: ObservableObject {
    let request: MediaPlaybackRequest
    let session: AudioPlaybackSession
    @Published private(set) var display: TrackDisplay
    @Published private(set) var artwork: UIImage?
    @Published private(set) var ambientPalette: AudioArtworkPalette = .fallback
    @Published private(set) var lyricPresentation = AudioLyricsPresentation()
    @Published private(set) var lyricsAreLoading = true

    private weak var folder: FolderPlaybackSession?
    private var loadTask: Task<Void, Never>?

    struct TrackDisplay {
        let title: String
        let artist: String?
        let album: String?
        var artistAndAlbum: String { [artist, album].compactMap { $0 }.joined(separator: " · ") }
        let lyricist: String?
        let composer: String?
        let arranger: String?
        let sampleRate: Double?

        init(_ metadata: AudioTrackMetadata = AudioTrackMetadata(), title: String?, fallbackTitle: String) {
            self.title = AudioDisplayText.simplified(title ?? fallbackTitle.audioTagText
                ?? NSLocalizedString("audio.player.unknown_title", comment: ""))
            artist = metadata.artist.map(AudioDisplayText.simplified)
            album = metadata.album.map(AudioDisplayText.simplified)
            lyricist = metadata.lyricist.map(AudioDisplayText.simplified)
            composer = metadata.composer.map(AudioDisplayText.simplified)
            arranger = metadata.arranger.map(AudioDisplayText.simplified)
            sampleRate = metadata.sampleRate
        }
    }

    init(request: MediaPlaybackRequest, folder: FolderPlaybackSession,
         initialPlaybackRate: Double = 1.0,
         onPlaybackRateChanged: ((Double) -> Void)? = nil,
         resumeStore: LocalPlaybackResumeStore = .shared) {
        self.request = request
        self.folder = folder
        let title = folder.currentTitle
        session = AudioPlaybackSession(
            request: request,
            initialTitle: title,
            initialPlaybackRate: initialPlaybackRate,
            onPlaybackRateChanged: onPlaybackRateChanged,
            resumeStore: resumeStore
        )
        display = TrackDisplay(title: title, fallbackTitle: request.title)
    }

    func start() {
        let itemID = request.id
        folder?.connect(itemID: itemID,
            clock: { [weak session] in session?.elapsedSeconds ?? 0 },
            restart: { [weak session] in session?.restartTrack() ?? false })
        session.onPlaybackEnded = { [weak folder] in folder?.finished(itemID: itemID) }
        session.onDurationChanged = { [weak folder] duration in
            folder?.recordMetadata(itemID: itemID, duration: duration)
        }
        session.play()
        loadTask = Task { [weak self] in await self?.loadTrack() }
    }

    func stop() {
        loadTask?.cancel()
        loadTask = nil
        session.onPlaybackEnded = nil
        session.onDurationChanged = nil
        session.stop()
    }

    func toggleLyrics() { lyricPresentation.toggle() }

    private func loadTrack() async {
        defer { if !Task.isCancelled { lyricsAreLoading = false } }
        async let tags = loadTags()
        let jellyfinLyrics = request.source == .jellyfin ? request.audioLyricsURL : nil
        let sidecar = request.source == .jellyfin ? nil : request.audioLyricsURL ?? inferredSidecar
        let sidecarLyrics = await loadLyrics(at: sidecar)
        if !Task.isCancelled, !sidecarLyrics.isEmpty { lyricPresentation.setLines(sidecarLyrics) }

        let track = await tags
        guard !Task.isCancelled else { return }
        guard sidecarLyrics.isEmpty else { return }
        if !track.lyrics.isEmpty {
            lyricPresentation.setLines(track.lyrics)
            return
        }
        let serverLyrics = await loadLyrics(at: jellyfinLyrics)
        guard !Task.isCancelled else { return }
        lyricPresentation.setLines(serverLyrics)
        let result = await lyricPresentation.lookupIfNeeded {
            AudioLyricsDiagnostics.record("local lyrics exhausted")
            let duration: Double?
            if let taggedDuration = track.duration, taggedDuration.isFinite, (0.5...3_600).contains(taggedDuration) {
                duration = taggedDuration
            } else {
                duration = await session.waitForLyricsDuration()
            }
            return AudioLyricsQuery(filename: request.title, fileExtension: request.fileExtensionHint,
                                    title: track.title, artist: track.artist, album: track.album, duration: duration)
        } fetch: { query in
            await LRCLIBClient().lyrics(for: query)
        }
        guard !Task.isCancelled, let result else {
            if serverLyrics.isEmpty { AudioLyricsDiagnostics.record("no online lyrics delivered; cancelled=\(Task.isCancelled)") }
            return
        }
        lyricPresentation.setLines(result.lines, online: true)
        AudioLyricsDiagnostics.record("online lyrics delivered")
    }

    private func loadTags() async -> AudioTrackMetadata {
        let client = previewSession(for: request.url)
        defer { client.invalidateAndCancel() }
        let track = await AudioTrackMetadata.read(url: request.url, fileExtension: request.fileExtensionHint,
                                                  session: client)
        guard !Task.isCancelled else { return track }
        let title = folder?.queue.displayTitle(taggedTitle: track.title) ?? track.title
        display = TrackDisplay(track, title: title, fallbackTitle: request.title)
        folder?.recordMetadata(itemID: request.id, title: display.title,
                                       duration: session.durationSeconds > 0 ? session.durationSeconds : track.duration)
        let resolvedArtData: Data?
        if let embedded = track.artwork {
            resolvedArtData = embedded
        } else if let fallbackURL = request.audioArtworkURL {
            resolvedArtData = await loadFolderArtworkData(at: fallbackURL)
        } else {
            resolvedArtData = nil
        }
        guard !Task.isCancelled else { return track }
        if let data = resolvedArtData,
           let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
           let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
               kCGImageSourceCreateThumbnailFromImageAlways: true,
               kCGImageSourceCreateThumbnailWithTransform: true,
               kCGImageSourceThumbnailMaxPixelSize: 1_170
           ] as CFDictionary) {
            let uiImage = UIImage(cgImage: image)
            artwork = uiImage
            ambientPalette = AudioArtworkPalette.extract(from: uiImage)
        }
        session.setNowPlayingMetadata(title: display.title, artist: display.artist,
                                      album: display.album, artwork: artwork)
        return track
    }

    private func loadFolderArtworkData(at url: URL) async -> Data? {
        guard !Task.isCancelled else { return nil }
        let limit = 8 * 1_024 * 1_024
        if url.isFileURL {
            guard let data = try? Data(contentsOf: url), data.count <= limit else { return nil }
            return data
        }
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
        let client = previewSession(for: url)
        defer { client.invalidateAndCancel() }
        guard let (data, response) = try? await client.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              data.count <= limit else {
            return nil
        }
        return data
    }

    private var inferredSidecar: URL? {
        guard request.url.query == nil,
              AudioFormatPolicy.extensions.contains(request.url.pathExtension.lowercased())
        else { return nil }
        return request.url.deletingPathExtension().appendingPathExtension("lrc")
    }

    private func previewSession(for url: URL) -> URLSession {
        let delegate = FilePreviewTrustDelegate(trustedHost: url.host,
            allowsSelfSignedCertificates: request.allowsSelfSignedCertificates
                && url.host == request.networkOriginURL.host)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 5
        config.timeoutIntervalForRequest = 5
        return URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }

    private func loadLyrics(at url: URL?) async -> [AudioLyricLine] {
        guard let url, !Task.isCancelled else { return [] }
        let limit = 512 * 1_024
        if url.isFileURL {
            guard let file = try? FileHandle(forReadingFrom: url) else { return [] }
            defer { try? file.close() }
            guard let data = try? file.read(upToCount: limit + 1), data.count <= limit else { return [] }
            if let unwrapped = AudioStationClient.unwrapLyricsJSON(data) {
                return AudioLyricsParser.parse(unwrapped)
            }
            return AudioLyricsParser.parse(data)
        }
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return [] }
        let client = previewSession(for: url)
        defer { client.invalidateAndCancel() }
        do {
            let (bytes, response) = try await client.bytes(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            var data = Data()
            for try await byte in bytes {
                guard data.count < limit else { return [] }
                data.append(byte)
            }
            if let unwrapped = AudioStationClient.unwrapLyricsJSON(data) {
                return AudioLyricsParser.parse(unwrapped)
            }
            return AudioLyricsParser.parse(data)
        } catch { return [] }
    }

}

#if canImport(MobileVLCKit)
final class AudioPlaybackSession: NSObject, ObservableObject, VLCMediaPlayerDelegate {
    @Published private(set) var isPlaying = false
    @Published private(set) var isBuffering = true
    @Published private(set) var isSeekable = false
    @Published private(set) var elapsedSeconds = 0.0
    @Published private(set) var position = 0.0
    @Published private(set) var currentTimeText = "00:00"
    @Published private(set) var durationText = "--:--"
    @Published private var lyricsDuration: Double?
    @Published private(set) var errorMessage: String?

    @Published private(set) var playbackRate = 1.0

    let formatLabel: String
    private let request: MediaPlaybackRequest
    private let resumeStore: LocalPlaybackResumeStore
    private let player: VLCMediaPlayer
    private var isPausedByUser = false
    private var pausedSeekSeconds: Double?
    private var lastClockSeconds = 0.0
    private var lastClockAdvanceAt: Date?
    private var didApplyInitialPosition = false
    private var initialSeekAppliedAt: Date?
    private var hasConfirmedResumeTimeline = false
    private var hasClearedResumeOnCompletion = false
    private var lastResumeSaveAt: Date = .distantPast
    private var resumeSubscriptions: Set<AnyCancellable> = []
    private var didStartTracking = false
    private var didReissueStartupPlay = false
    private var startupWorkItem: DispatchWorkItem?
    private var remoteTargets: [(MPRemoteCommand, Any)] = []
    private var nowPlayingMetadata: [String: Any]
    private var didSignalEnd = false
    private var didRequestStop = false
    private var lastPlaybackSeconds = 0.0
    private var knownPlaybackDuration = 0.0
    var onPlaybackEnded: (() -> Void)?
    var onDurationChanged: ((Double) -> Void)?
    private let onPlaybackRateChanged: ((Double) -> Void)?

    init(request: MediaPlaybackRequest, initialTitle: String? = nil,
         initialPlaybackRate: Double = 1.0,
         onPlaybackRateChanged: ((Double) -> Void)? = nil,
         resumeStore: LocalPlaybackResumeStore = .shared) {
        self.request = request
        self.resumeStore = resumeStore
        self.onPlaybackRateChanged = onPlaybackRateChanged
        self.playbackRate = initialPlaybackRate.isFinite ? min(max(initialPlaybackRate, 0.5), 2.0) : 1.0
        nowPlayingMetadata = [MPMediaItemPropertyTitle: AudioDisplayText.simplified(initialTitle ?? request.title)]
        formatLabel = request.fileExtensionHint.isEmpty
            ? NSLocalizedString("audio.player.audio", comment: "")
            : request.fileExtensionHint.uppercased()
        let trustOptions = VLCTrustDirectory.options(for: request)
        player = trustOptions.isEmpty ? VLCMediaPlayer() : VLCMediaPlayer(options: trustOptions)
        super.init()
        player.delegate = self
        player.media = makeMedia()
        installResumeLifecycleObservers()
    }

    private func makeMedia() -> VLCMedia {
        let media = VLCMedia(url: request.url)
        let cache = NetworkHostClassifier.isPrivate(request.networkOriginURL.host) ? 900 : 1_500
        media.addOption(":network-caching=\(cache)")
        media.addOption(":file-caching=\(cache)")
        media.addOption(":http-reconnect")
        media.addOption(":input-fast-seek")
        // File Station/Jellyfin stream URLs are often API endpoints without
        // the original filename extension. Give FFmpeg the container hint so
        // FLAC/ALAC/APE/WMA and remote MP4 audio are demuxed deterministically
        // instead of waiting for VLC's URL/content-type guesser.
        if Self.avFormatAudioExtensions.contains(request.fileExtensionHint) {
            media.addOption(":demux=avformat")
        }
        return media
    }

    private static let avFormatAudioExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "flac", "ogg", "opus", "wma",
        "ape", "alac", "aiff", "aif", "amr", "ac3", "dts", "caf",
        "mp2", "m4b", "wave", "oga", "aifc", "eac3", "wv", "tta", "mka", "au", "snd", "dsf", "dff"
    ]

    func setPlaybackRate(_ rate: Double) {
        guard rate.isFinite else { return }
        playbackRate = min(max(rate, 0.5), 2)
        player.rate = Float(playbackRate)
        onPlaybackRateChanged?(playbackRate)
        updateNowPlaying()
    }

    func play() {
        didSignalEnd = false
        didRequestStop = false
        hasClearedResumeOnCompletion = false
        lastPlaybackSeconds = 0
        isPausedByUser = false
        pausedSeekSeconds = nil
        errorMessage = nil
        configureAudioSession()
        installRemoteCommandsIfNeeded()
        didReissueStartupPlay = false
        if !didStartTracking {
            didStartTracking = true
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_started",
                details: MediaPlaybackProbe.baseDetails(for: request).merging([
                    "engine": "MobileVLCKitAudio",
                    "content": "audio",
                    "demux": Self.avFormatAudioExtensions.contains(request.fileExtensionHint)
                        ? "avformat"
                        : "auto",
                    "cacheMs": NetworkHostClassifier.isPrivate(request.networkOriginURL.host)
                        ? "900"
                        : "1500"
                ]) { current, _ in current }
            )
        }
        player.play()
        player.rate = Float(playbackRate)
        scheduleStartupPlayRetry()
        let sleepOwner = request.id
        Task { @MainActor [weak self] in
            PlaybackSleepTimer.shared.registerPauseHandler(owner: sleepOwner) { [weak self] in
                self?.pauseForSleepTimer()
            }
        }
        updateNowPlaying(claim: true)
    }

    func stop() {
        let sleepOwner = request.id
        Task { @MainActor in
            PlaybackSleepTimer.shared.clearPauseHandler(owner: sleepOwner)
        }
        guard !didRequestStop else { return }
        startupWorkItem?.cancel()
        startupWorkItem = nil
        didRequestStop = true
        let finalSeconds = pausedSeekSeconds ?? max(Double(player.time.intValue) / 1_000, lastPlaybackSeconds)
        let finalDuration = durationSeconds
        resumeSubscriptions.removeAll()
        player.stop()
        if !hasClearedResumeOnCompletion {
            saveResumeProgress(position: finalSeconds, duration: finalDuration, force: true)
        }
        request.playbackTracker?.progressed(
            positionSeconds: finalSeconds,
            isPaused: true,
            force: true
        )
        request.playbackTracker?.stopped(failed: errorMessage != nil)
        removeRemoteCommands()
        PlayerNowPlaying.clear(owner: request.id)
    }

    func pauseForSleepTimer() {
        setPaused(true)
        removeRemoteCommands()
        PlayerNowPlaying.clear(owner: request.id)
    }

    private func setPaused(_ paused: Bool) {
        guard !didRequestStop else { return }
        isPausedByUser = paused
        startupWorkItem?.cancel()
        if paused {
            player.pause()
            saveResumeProgress(position: currentSeconds, duration: durationSeconds, force: true)
        } else {
            pausedSeekSeconds = nil
            installRemoteCommandsIfNeeded()
            player.play()
            player.rate = Float(playbackRate)
            updateNowPlaying(claim: true)
        }
        syncState()
    }

    func togglePlayback() {
        setPaused(!isPausedByUser && player.isPlaying)
    }

    func seek(to normalizedPosition: Double) {
        guard !didRequestStop, player.isSeekable else { return }
        let target = min(max(normalizedPosition, 0), 1)
        let targetSeconds = target * durationSeconds
        lastPlaybackSeconds = targetSeconds
        hasClearedResumeOnCompletion = false
        if isPausedByUser { pausedSeekSeconds = targetSeconds }
        player.position = Float(target)
        if durationSeconds > 0 {
            hasConfirmedResumeTimeline = true
            saveResumeProgress(position: targetSeconds, duration: durationSeconds, force: true)
        }
        syncState()
    }

    func seekToLyric(at seconds: Double) -> Bool {
        let duration = durationSeconds
        guard isSeekable, duration.isFinite, duration > 0,
              seconds.isFinite, seconds >= 0, seconds <= duration else { return false }
        seek(to: seconds / duration)
        if isPausedByUser { setPaused(false) }
        return true
    }

    func restartTrack() -> Bool {
        guard isSeekable else { return false }
        seek(to: 0)
        return true
    }

    func jump(by seconds: Double) {
        let duration = durationSeconds
        guard player.isSeekable, duration > 0 else { return }
        let target = min(max(currentSeconds + seconds, 0), duration)
        seek(to: target / duration)
    }

    func mediaPlayerStateChanged(_ notification: Notification) {
        syncState()
        guard !didRequestStop, !didSignalEnd, !isPausedByUser, errorMessage == nil else { return }
        let state = player.state
        guard state == .ended || state == .stopped else { return }
        // MobileVLCKit can go directly to stopped at EOF and clear its clock.
        let duration = knownPlaybackDuration
        let reachedEnd = duration > 0 && lastPlaybackSeconds >= duration - min(1, duration * 0.2)
        guard reachedEnd || (state == .ended && duration == 0) else { return }
        didSignalEnd = true
        hasClearedResumeOnCompletion = true
        let completionDuration = duration > 0 ? duration : max(lastPlaybackSeconds, 1)
        saveResumeProgress(position: completionDuration, duration: completionDuration, force: true)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let ended = self.onPlaybackEnded {
                ended()
            } else {
                Task { @MainActor in
                    _ = PlaybackSleepTimer.shared.handleCurrentItemCompleted()
                }
            }
        }
    }
    func mediaPlayerTimeChanged(_ notification: Notification) { syncState() }

    private var currentSeconds: Double {
        pausedSeekSeconds ?? max(Double(player.time.intValue) / 1_000, 0)
    }

    var durationSeconds: Double {
        request.totalDurationSeconds
            ?? max(Double(player.media?.length.intValue ?? 0) / 1_000, 0)
    }

    fileprivate func waitForLyricsDuration() async -> Double? {
        for await duration in $lyricsDuration.values {
            if Task.isCancelled { return nil }
            if let duration { return duration }
        }
        return nil
    }

    private func syncState() {
        guard !didRequestStop else { return }
        let state = player.state
        let duration = durationSeconds
        if lyricsDuration == nil, duration.isFinite, (0.5...3_600).contains(duration) {
            lyricsDuration = duration
        }
        let current = currentSeconds
        if duration.isFinite, duration > 0, knownPlaybackDuration != duration {
            knownPlaybackDuration = duration
            DispatchQueue.main.async { [weak self] in self?.onDurationChanged?(duration) }
        }
        if current > 0, player.isPlaying { lastPlaybackSeconds = current }
        elapsedSeconds = current
        if !didApplyInitialPosition,
           player.isSeekable,
           player.isPlaying,
           let initialPosition = request.initialPosition,
           initialPosition > 0 {
            didApplyInitialPosition = true
            initialSeekAppliedAt = Date()
            player.position = Float(initialPosition)
        }
        if !hasConfirmedResumeTimeline, duration > 0 {
            if pausedSeekSeconds != nil {
                hasConfirmedResumeTimeline = true
            } else if let initial = request.initialPosition, initial > 0 {
                let targetSeconds = initial * duration
                if didApplyInitialPosition,
                   let appliedAt = initialSeekAppliedAt,
                   (current > 0 && abs(current - targetSeconds) <= 5)
                    || Date().timeIntervalSince(appliedAt) >= 1.5 {
                    hasConfirmedResumeTimeline = true
                }
            } else if player.isPlaying || current > 0 || lastPlaybackSeconds > 0 {
                hasConfirmedResumeTimeline = true
            }
        }
        isPlaying = player.isPlaying && !isPausedByUser
        isSeekable = player.isSeekable && duration > 0
        position = duration > 0 ? min(max(current / duration, 0), 1) : max(Double(player.position), 0)
        currentTimeText = Self.timeText(current)
        durationText = duration > 0 ? Self.timeText(duration) : "--:--"
        if current > lastClockSeconds + 0.01 { lastClockAdvanceAt = Date() }
        lastClockSeconds = current
        let clockIsAdvancing = lastClockAdvanceAt.map { Date().timeIntervalSince($0) < 2 } ?? false
        isBuffering = !isPausedByUser && (state == .opening || state == .buffering)
            && !(player.isPlaying && clockIsAdvancing)
        if state == .error {
            errorMessage = NSLocalizedString("audio.player.load_failed", comment: "")
        }
        if isPlaying {
            startupWorkItem?.cancel()
            startupWorkItem = nil
            errorMessage = nil
            if !didStartTracking {
                didStartTracking = true
            }
            request.playbackTracker?.started(positionSeconds: current)
            saveResumeProgress(position: current, duration: duration)
        }
        request.playbackTracker?.progressed(positionSeconds: current, isPaused: !isPlaying)
        updateNowPlaying()
    }

    private func installResumeLifecycleObservers() {
        for name in [UIScene.willDeactivateNotification, UIScene.didEnterBackgroundNotification,
                     UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification] {
            NotificationCenter.default.publisher(for: name)
                .sink { [weak self] _ in
                    guard let self, !self.didRequestStop, !self.hasClearedResumeOnCompletion else { return }
                    let liveSeconds = self.pausedSeekSeconds
                        ?? max(Double(self.player.time.intValue) / 1_000, self.lastPlaybackSeconds)
                    self.saveResumeProgress(position: liveSeconds, duration: self.durationSeconds, force: true)
                }
                .store(in: &resumeSubscriptions)
        }
    }

    private func saveResumeProgress(position: Double, duration: Double, force: Bool = false) {
        guard (request.source != .directURL || request.networkSource != nil),
              let key = request.localResumeKey,
              hasConfirmedResumeTimeline || hasClearedResumeOnCompletion,
              duration.isFinite, duration > 0, position.isFinite, position >= 0 else {
            return
        }
        if !force && Date().timeIntervalSince(lastResumeSaveAt) < 2 { return }
        lastResumeSaveAt = Date()
        resumeStore.save(
            key: key,
            position: position,
            duration: duration,
            audioTrackID: nil,
            subtitleTrackID: nil,
            subtitlesDisabled: false
        )
    }

    private func scheduleStartupPlayRetry() {
        startupWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  !self.didReissueStartupPlay,
                  !self.player.isPlaying,
                  self.player.state == .opening || self.player.state == .buffering else {
                return
            }
            self.didReissueStartupPlay = true
            self.player.play()
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_state",
                details: [
                    "engine": "MobileVLCKitAudio",
                    "state": "startupPlayReissued",
                    "reason": "audioBufferingWithoutClock"
                ]
            )
        }
        startupWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: workItem)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.allowAirPlay])
        try? session.setActive(true)
    }

    private func installRemoteCommandsIfNeeded() {
        guard remoteTargets.isEmpty else { return }
        let center = MPRemoteCommandCenter.shared()
        func register(_ command: MPRemoteCommand, action: @escaping (MPRemoteCommandEvent) -> Void) {
            let target = command.addTarget { event in
                DispatchQueue.main.async { action(event) }
                return .success
            }
            remoteTargets.append((command, target))
        }
        register(center.playCommand) { [weak self] _ in self?.setPaused(false) }
        register(center.pauseCommand) { [weak self] _ in self?.setPaused(true) }
        register(center.togglePlayPauseCommand) { [weak self] _ in self?.togglePlayback() }
        center.skipForwardCommand.preferredIntervals = [15]
        register(center.skipForwardCommand) { [weak self] _ in self?.jump(by: 15) }
        center.skipBackwardCommand.preferredIntervals = [15]
        register(center.skipBackwardCommand) { [weak self] _ in self?.jump(by: -15) }
        let seek = center.changePlaybackPositionCommand
        let target = seek.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.durationSeconds > 0 else { return }
                self.seek(to: event.positionTime / self.durationSeconds)
            }
            return .success
        }
        remoteTargets.append((seek, target))
    }

    private func removeRemoteCommands() {
        for (command, target) in remoteTargets { command.removeTarget(target) }
        remoteTargets.removeAll()
    }

    func setNowPlayingMetadata(title: String, artist: String?, album: String?, artwork: UIImage?) {
        nowPlayingMetadata = [MPMediaItemPropertyTitle: title]
        nowPlayingMetadata[MPMediaItemPropertyArtist] = artist
        nowPlayingMetadata[MPMediaItemPropertyAlbumTitle] = album
        if let artwork {
            nowPlayingMetadata[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artwork.size) { _ in artwork }
        }
        updateNowPlaying()
    }

    private func updateNowPlaying(claim: Bool = false) {
        var info = nowPlayingMetadata
        info[MPNowPlayingInfoPropertyMediaType] = MPNowPlayingInfoMediaType.audio.rawValue
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentSeconds
        info[MPNowPlayingInfoPropertyPlaybackRate] = player.isPlaying ? playbackRate : 0
        if durationSeconds > 0 { info[MPMediaItemPropertyPlaybackDuration] = durationSeconds }
        if claim { PlayerNowPlaying.set(info, owner: request.id) }
        else { PlayerNowPlaying.update(info, owner: request.id) }
    }

    private static func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "--:--" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let remaining = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, remaining)
            : String(format: "%02d:%02d", minutes, remaining)
    }
}
#else
final class AudioPlaybackSession: ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var isBuffering = false
    @Published private(set) var isSeekable = false
    @Published private(set) var elapsedSeconds = 0.0
    @Published private(set) var position = 0.0
    @Published private(set) var currentTimeText = "00:00"
    @Published private(set) var durationText = "--:--"
    let durationSeconds = 0.0
    @Published private(set) var errorMessage: String? = NSLocalizedString("player.compatibility_unavailable", comment: "")
    @Published private(set) var playbackRate = 1.0
    func setPlaybackRate(_ rate: Double) {}
    let formatLabel = "Audio"
    fileprivate func waitForLyricsDuration() async -> Double? { nil }
    var onPlaybackEnded: (() -> Void)?
    var onDurationChanged: ((Double) -> Void)?
    init(request: MediaPlaybackRequest, initialTitle: String? = nil,
         initialPlaybackRate: Double = 1.0,
         onPlaybackRateChanged: ((Double) -> Void)? = nil,
         resumeStore: LocalPlaybackResumeStore = .shared) {}
    func setNowPlayingMetadata(title: String, artist: String?, album: String?, artwork: UIImage?) {}
    func restartTrack() -> Bool { false }
    func play() {}
    func stop() {}
    func togglePlayback() {}
    func seek(to position: Double) {}
    func seekToLyric(at seconds: Double) -> Bool { false }
    func jump(by seconds: Double) {}
}
#endif

private struct AudioSleepTimerToolbarBadge: View {
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        if let badge = sleepTimer.compactBadgeText {
            Menu {
                SleepTimerMenuItems(sleepTimer: sleepTimer)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.caption.weight(.semibold))
                    Text(badge)
                        .font(.caption.monospacedDigit().weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppTheme.accent.opacity(0.22), in: Capsule())
                .foregroundStyle(AppTheme.accent)
            }
            .accessibilityLabel(Text("player.sleep_timer"))
            .accessibilityIdentifier("audio.player.sleep_timer_badge")
        }
    }
}

private struct AudioPlayerMoreMenu: View {
    @ObservedObject var session: AudioPlaybackSession
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    private var sleepTimerHeaderTitle: String {
        sleepTimer.compactBadgeText.map {
            "\(NSLocalizedString("player.sleep_timer", comment: "")) · \($0)"
        } ?? NSLocalizedString("player.sleep_timer", comment: "")
    }

    var body: some View {
        Menu {
            Picker("audio.player.speed", selection: Binding(
                get: { session.playbackRate },
                set: { session.setPlaybackRate($0) }
            )) {
                ForEach(PlaybackControlDesign.rates.map(Double.init), id: \.self) { rate in
                    Text("\(rate.formatted())×").tag(rate)
                }
            }

            // Inline Section keeps sleep options 1-tap reachable across iOS 16–27 where nested Menu fails to expand.
            Section(header: Text(sleepTimerHeaderTitle)) {
                SleepTimerMenuItems(sleepTimer: sleepTimer)
            }
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(Text("player.more_controls"))
        .accessibilityIdentifier("audio.player.more_menu")
    }
}

private struct SleepTimerMenuItems: View {
    @ObservedObject var sleepTimer: PlaybackSleepTimer

    var body: some View {
        Button {
            sleepTimer.select(.off)
        } label: {
            if sleepTimer.mode == .off {
                Label("player.sleep_timer.off", systemImage: "checkmark")
            } else {
                Text("player.sleep_timer.off")
            }
        }
        Button {
            sleepTimer.select(.afterCurrentItem)
        } label: {
            if sleepTimer.mode == .afterCurrentItem {
                Label("player.sleep_timer.after_current", systemImage: "checkmark")
            } else {
                Text("player.sleep_timer.after_current")
            }
        }
        ForEach(SleepTimerMode.presetMinutes, id: \.self) { minutes in
            Button {
                sleepTimer.select(.minutes(minutes))
            } label: {
                let title = String.localizedStringWithFormat(
                    NSLocalizedString("player.sleep_timer.minutes", comment: ""),
                    minutes
                )
                if sleepTimer.mode == .minutes(minutes) {
                    Label(title, systemImage: "checkmark")
                } else {
                    Text(title)
                }
            }
        }
    }
}
