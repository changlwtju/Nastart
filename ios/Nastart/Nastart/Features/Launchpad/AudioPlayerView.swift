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

private final class AudioPlayerLayoutCoordinator: ObservableObject {
    var isWide = false
}

enum AudioStageSwipePolicy {
    enum Lock: Equatable {
        case undecided
        case horizontal
        case rejected
    }

    static let minimumDistance: CGFloat = 22
    static let horizontalEdgeInset: CGFloat = 16
    static let verticalEdgeInset: CGFloat = 8
    static let dominanceRatio: CGFloat = 1.65

    static func allowsStart(location: CGPoint, in stageSize: CGSize) -> Bool {
        guard stageSize.width.isFinite, stageSize.height.isFinite,
              stageSize.width > horizontalEdgeInset * 2,
              stageSize.height > verticalEdgeInset * 2,
              location.x.isFinite, location.y.isFinite else {
            return false
        }
        return location.x >= horizontalEdgeInset
            && location.x <= stageSize.width - horizontalEdgeInset
            && location.y >= verticalEdgeInset
            && location.y <= stageSize.height - verticalEdgeInset
    }

    static func step(
        lock: Lock,
        startLocation: CGPoint,
        translation: CGSize,
        stageSize: CGSize,
        showsLyrics: Bool
    ) -> (lock: Lock, translationX: CGFloat) {
        guard lock != .rejected else { return (.rejected, 0) }
        let dx = translation.width
        let dy = translation.height
        var activeLock = lock
        if activeLock == .undecided {
            guard allowsStart(location: startLocation, in: stageSize) else {
                return (.rejected, 0)
            }
            guard max(abs(dx), abs(dy)) >= minimumDistance else {
                return (.undecided, 0)
            }
            guard abs(dx) >= abs(dy) * dominanceRatio else {
                return (.rejected, 0)
            }
            let validDirection = showsLyrics ? dx > 0 : dx < 0
            guard validDirection else {
                return (.rejected, 0)
            }
            activeLock = .horizontal
        }
        let clampedX = showsLyrics
            ? min(stageSize.width, max(0, dx))
            : max(-stageSize.width, min(0, dx))
        return (activeLock, clampedX)
    }

    static func shouldCommit(
        lock: Lock,
        translation: CGSize,
        predictedEndTranslation: CGSize,
        stageSize: CGSize,
        showsLyrics: Bool
    ) -> Bool {
        guard lock == .horizontal, stageSize.width > 0 else { return false }
        let dx = translation.width
        let predictedDx = predictedEndTranslation.width
        let matchesDirection = showsLyrics ? (dx > 0 && predictedDx >= 0) : (dx < 0 && predictedDx <= 0)
        guard matchesDirection else { return false }
        let distanceThreshold = min(84, stageSize.width * 0.24)
        let flickDistance = max(44, stageSize.width * 0.14)
        let predictedThreshold = max(140, stageSize.width * 0.45)
        return abs(dx) >= distanceThreshold || (abs(dx) >= flickDistance && abs(predictedDx) >= predictedThreshold)
    }
}

struct DedicatedAudioPlayerView: View {
    @ObservedObject var track: AudioPlaybackTrack
    var folderPlayback: FolderPlaybackSession?
    private let minimizePresentation: (() -> Void)?
    private let lyricsPresentation: Binding<Bool>?
    private let queuePresentation: Binding<Bool>?
    private enum AudioOptionsSheetMode: String, Identifiable {
        case options, playlistPicker
        var id: String { rawValue }
    }

    @State private var fallbackShowsLyrics = false
    @State private var optionsSheet: AudioOptionsSheetMode?
    @State private var showsOutput = false
    @AccessibilityFocusState private var optionsFocus: AudioOptionsSheetMode?
    @State private var optionsOrigin: AudioOptionsSheetMode?
    @State private var isFavorite = false
    @State private var isUpdatingFavorite = false
    @State private var actionNotice: String?
    @State private var actionNoticeTask: Task<Void, Never>?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ObservedObject private var session: AudioPlaybackSession
    @StateObject private var layoutCoordinator = AudioPlayerLayoutCoordinator()
    @State private var scrubPosition = 0.0
    @State private var isScrubbing = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @AppStorage(AudioTextDisplayPreferences.storageKey) private var audioTextDisplayRaw = AudioTextDisplayMode.system.rawValue
    private var request: MediaPlaybackRequest { track.request }
    private var lyricPresentation: AudioLyricsPresentation { track.lyricPresentation }
    private var trackDisplay: AudioPlaybackTrack.TrackDisplay { track.display }
    @State private var pendingLyricSeek: LyricSeek?
    @State private var stageDragLock: AudioStageSwipePolicy.Lock = .undecided
    @State private var stageDragOffset: CGFloat = 0
    @State private var suppressStageTapUntil: Date = .distantPast
    @GestureState private var isStageDragging = false

    private var showsLyrics: Bool {
        get { lyricsPresentation?.wrappedValue ?? fallbackShowsLyrics }
        nonmutating set {
            if let lyricsPresentation {
                lyricsPresentation.wrappedValue = newValue
            } else {
                fallbackShowsLyrics = newValue
            }
        }
    }

    private struct LyricSeek: Equatable {
        let id = UUID()
        let line: AudioLyricLine
    }

    init(track: AudioPlaybackTrack, folderPlayback: FolderPlaybackSession? = nil,
         minimizePresentation: (() -> Void)? = nil,
         lyricsPresentation: Binding<Bool>? = nil,
         queuePresentation: Binding<Bool>? = nil) {
        self.track = track
        session = track.session
        self.folderPlayback = folderPlayback
        self.minimizePresentation = minimizePresentation
        self.lyricsPresentation = lyricsPresentation
        self.queuePresentation = queuePresentation
        _scrubPosition = State(initialValue: track.session.position)
    }

    var body: some View {
        GeometryReader { container in
            let wide = horizontalSizeClass == .regular && container.size.width >= 760 && container.size.width > container.size.height
            let _ = (layoutCoordinator.isWide = wide)
            VStack(spacing: 8) {
                toolbar(wide: wide, containerWidth: container.size.width)
                if !wide {
                    compactStageSwitcher
                }
                mediaStage(wide: wide)
                    .frame(maxHeight: .infinity)
                VStack(spacing: 8) {
                    trackDetails
                    progressControls
                    transportControls
                }
                .frame(maxWidth: 520)
                .overlay(alignment: .top) {
                    if let actionNotice {
                        Text(actionNotice)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.black.opacity(0.78), in: Capsule())
                            .offset(y: -34)
                            .transition(.opacity)
                            .accessibilityIdentifier("audio.player.action_notice")
                    } else if session.errorMessage != nil || session.isBuffering {
                        playbackStatus
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(.black.opacity(0.72), in: Capsule())
                            .offset(y: -32)
                    }
                }
            }
            .padding(.horizontal, wide ? 36 : 24)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .sheet(isPresented: Binding(
                get: { !layoutCoordinator.isWide && queuePresentation?.wrappedValue == true },
                set: { presented in
                    // Rotation from compact portrait back to wide landscape tears down the compact sheet;
                    // read the live reference coordinator so stale portrait closures cannot clear queuePresentation.
                    guard !layoutCoordinator.isWide else { return }
                    queuePresentation?.wrappedValue = presented
                }
            )) {
                if let folderPlayback {
                    NowPlayingListView(
                        playback: folderPlayback,
                        alignsToCurrent: true,
                        close: { queuePresentation?.wrappedValue = false }
                    )
                        .environment(\.colorScheme, .dark)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                        .modifier(AudioPlayerPanelAppearance())
                }
            }
        }
        .sheet(item: $optionsSheet, onDismiss: {
            showsOutput = false
            optionsFocus = optionsOrigin
            optionsOrigin = nil
        }) { mode in
            Group {
                if showsOutput {
                    ScrollView {
                        VStack(spacing: 20) {
                            Text("audio.player.output").font(.headline)
                            PlaybackAirPlayRouteButton(prioritizesVideoDevices: false, accessibilityID: "audio.player.airplay")
                                .frame(width: 56, height: 56)
                                .accessibilityLabel(Text("audio.player.output"))
                                .accessibilityIdentifier("audio.player.airplay")
                            Button("action.done") {
                                showsOutput = false
                                optionsSheet = nil
                            }
                                .buttonStyle(.plain)
                                .frame(minWidth: 44, minHeight: 44)
                                .accessibilityIdentifier("audio.player.output.close")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                    }
                } else {
                    AudioPlayerOptionsPanel(
                        session: session,
                        format: audioFormat,
                        trackActions: request.resolvedSongActions,
                        initialShowingPlaylistPicker: mode == .playlistPicker,
                        lyricsVisible: lyricPresentation.canToggle ? Binding(
                            get: { showsLyrics }, set: { setLyricsVisible($0) }
                        ) : nil,
                        onFavoriteChanged: { liked in
                            isFavorite = liked
                        },
                        openOutput: { showsOutput = true },
                        close: {
                            showsOutput = false
                            optionsSheet = nil
                        },
                        jump: jump
                    )
                }
            }
            .foregroundStyle(.white)
            .modifier(AudioPlayerPanelAppearance())
            .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .background(ambientBackdrop.ignoresSafeArea())
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if !isScrubbing { scrubPosition = session.position }
            isFavorite = request.resolvedSongActions?.isFavorite() ?? false
        }
        .onChange(of: request.id) { _ in
            actionNoticeTask?.cancel()
            actionNotice = nil
            isFavorite = request.resolvedSongActions?.isFavorite() ?? false
        }
        .onChange(of: session.position) { position in
            if !isScrubbing { scrubPosition = position }
        }
        .onChange(of: session.elapsedSeconds) { seconds in
            if let requested = pendingLyricSeek?.line.seconds, abs(seconds - requested) < 1 {
                pendingLyricSeek = nil
            }
        }
        .onChange(of: audioTextDisplayRaw) { _ in
            track.refreshTextDisplayMode()
        }
        .task(id: pendingLyricSeek?.id) {
            guard pendingLyricSeek != nil else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if !Task.isCancelled { pendingLyricSeek = nil }
        }
    }

    private var ambientBackdrop: some View {
        let palette = track.ambientPalette
        return AudioNowPlayingBackdrop(artwork: track.artwork, primary: palette.primaryColor,
            secondary: palette.secondaryColor, accent: palette.accentGlow, isPlaying: session.isPlaying)
    }

    private func toolbar(wide: Bool, containerWidth: CGFloat) -> some View {
        let compactQueuePill = !wide && containerWidth >= 360 && !dynamicTypeSize.isAccessibilitySize
        return HStack(spacing: 8) {
            Button {
                if let minimizePresentation { minimizePresentation() } else { dismiss() }
            } label: {
                Image(systemName: "chevron.down").font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text(minimizePresentation == nil ? "action.done" : "audio.player.minimize"))
            .accessibilityIdentifier("audio.player.minimize")
            Spacer()
            if wide {
                inspectorButton("歌词", symbol: "quote.bubble", active: showsLyrics, id: "audio.player.lyrics_toggle") {
                    toggleLyrics()
                }
                if let queuePresentation {
                    inspectorButton("播放队列", symbol: "list.bullet", active: queuePresentation.wrappedValue, id: "playback.queue.open") {
                        toggleQueue()
                    }
                }
            } else if let queuePresentation {
                compactTopQueueButton(isPresented: queuePresentation.wrappedValue, showText: compactQueuePill)
            }
            quickAirPlayButton
            Button {
                showsOutput = false
                optionsOrigin = .options
                optionsSheet = .options
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("player.more_controls"))
            .accessibilityIdentifier("audio.player.more_menu")
            .accessibilityFocused($optionsFocus, equals: .options)
        }
        .buttonStyle(.plain)
    }

    private func compactTopQueueButton(isPresented: Bool, showText: Bool) -> some View {
        Button(action: toggleQueue) {
            Group {
                if showText {
                    Label("队列", systemImage: "list.bullet")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                } else {
                    Image(systemName: "list.bullet")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
            }
            .foregroundStyle(.white)
            .background(
                isPresented ? AppTheme.accent.opacity(0.28) : Color.white.opacity(0.10),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        isPresented ? AppTheme.accent.opacity(0.75) : Color.white.opacity(0.14),
                        lineWidth: 1
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("播放队列"))
        .accessibilityAddTraits(isPresented ? .isSelected : [])
        .accessibilityIdentifier("playback.queue.open")
    }

    private var quickAirPlayButton: some View {
        PlaybackAirPlayRouteButton(prioritizesVideoDevices: false, accessibilityID: "audio.player.airplay_quick")
            .frame(width: 44, height: 44)
            .background(Color.white.opacity(0.10), in: Circle())
            .accessibilityLabel(Text("audio.player.output"))
            .accessibilityIdentifier("audio.player.airplay_quick")
    }

    private func inspectorButton(_ title: String, symbol: String, active: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(active ? AppTheme.accent.opacity(0.28) : Color.white.opacity(0.10), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(active ? AppTheme.accent.opacity(0.75) : Color.white.opacity(0.12), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private var compactStageSwitcher: some View {
        HStack {
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                stageModePill("封面", active: !showsLyrics, id: "audio.player.cover_tab") {
                    setLyricsVisible(false)
                }
                stageModePill("歌词", active: showsLyrics, id: "audio.player.lyrics_tab") {
                    setLyricsVisible(true)
                }
            }
            .padding(4)
            .background(Color.white.opacity(0.10), in: Capsule())
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("audio.player.stage_switcher")
            Spacer(minLength: 0)
        }
    }

    private func stageModePill(_ title: String, active: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(active ? .black : .white.opacity(0.84))
                .padding(.horizontal, 16)
                .frame(minHeight: 36)
                .background(active ? Color.white : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func toggleQueue() {
        withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.24)) {
            if queuePresentation?.wrappedValue != true { showsLyrics = false }
            queuePresentation?.wrappedValue.toggle()
        }
    }

    private func setLyricsVisible(_ visible: Bool) {
        withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.24)) {
            queuePresentation?.wrappedValue = false
            showsLyrics = visible
        }
    }

    @ViewBuilder private func mediaStage(wide: Bool) -> some View {
        if wide && (showsLyrics || queuePresentation?.wrappedValue == true) {
            HStack(spacing: 32) {
                artworkPanel
                    .frame(maxWidth: 410)
                if queuePresentation?.wrappedValue == true, let folderPlayback {
                    NowPlayingListView(playback: folderPlayback, alignsToCurrent: true, close: { queuePresentation?.wrappedValue = false })
                        .environment(\.colorScheme, .dark)
                        .frame(maxWidth: 480, maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .transition(.opacity)
                } else {
                    lyricsPanel
                        .frame(maxWidth: 500, maxHeight: .infinity)
                        .transition(.opacity)
                }
            }
        } else {
            GeometryReader { geometry in
                let stageSize = geometry.size
                ZStack {
                    if showsLyrics {
                        lyricsPanel
                            .offset(x: stageDragOffset)
                            .transition(.opacity)
                    } else {
                        artworkPanel
                            .offset(x: stageDragOffset)
                            .transition(.opacity)
                    }
                }
                .frame(width: stageSize.width, height: stageSize.height)
                .clipped()
                .contentShape(Rectangle())
                .simultaneousGesture(compactStageSwipeGesture(stageSize: stageSize))
                .onChange(of: isStageDragging) { dragging in
                    if !dragging, stageDragLock != .undecided || stageDragOffset != 0 {
                        withAnimation(reducesMotion ? nil : .spring(response: 0.24, dampingFraction: 0.88)) {
                            stageDragOffset = 0
                        }
                        stageDragLock = .undecided
                    }
                }
                .onChange(of: showsLyrics) { _ in
                    stageDragOffset = 0
                    stageDragLock = .undecided
                }
                .onChange(of: queuePresentation?.wrappedValue ?? false) { presented in
                    if presented {
                        stageDragOffset = 0
                        stageDragLock = .undecided
                    }
                }
            }
            .frame(maxWidth: 520)
        }
    }

    private func compactStageSwipeGesture(stageSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .updating($isStageDragging) { _, state, _ in
                state = true
            }
            .onChanged { value in
                suppressStageTapUntil = Date().addingTimeInterval(0.22)
                guard queuePresentation?.wrappedValue != true, optionsSheet == nil else {
                    stageDragLock = .rejected
                    stageDragOffset = 0
                    return
                }
                let step = AudioStageSwipePolicy.step(
                    lock: stageDragLock,
                    startLocation: value.startLocation,
                    translation: value.translation,
                    stageSize: stageSize,
                    showsLyrics: showsLyrics
                )
                stageDragLock = step.lock
                stageDragOffset = reducesMotion ? 0 : step.translationX
            }
            .onEnded { value in
                suppressStageTapUntil = Date().addingTimeInterval(0.22)
                defer {
                    stageDragLock = .undecided
                }
                guard queuePresentation?.wrappedValue != true, optionsSheet == nil else {
                    stageDragOffset = 0
                    return
                }
                let shouldSwitch = AudioStageSwipePolicy.shouldCommit(
                    lock: stageDragLock,
                    translation: value.translation,
                    predictedEndTranslation: value.predictedEndTranslation,
                    stageSize: stageSize,
                    showsLyrics: showsLyrics
                )
                if shouldSwitch {
                    let target = !showsLyrics
                    withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.24)) {
                        stageDragOffset = 0
                        queuePresentation?.wrappedValue = false
                        showsLyrics = target
                    }
                } else {
                    withAnimation(reducesMotion ? nil : .spring(response: 0.24, dampingFraction: 0.88)) {
                        stageDragOffset = 0
                    }
                }
            }
    }

    private func toggleLyrics() {
        withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.24)) {
            queuePresentation?.wrappedValue = false
            showsLyrics.toggle()
        }
    }

    private var artworkPanel: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height, 470)
            Button {
                guard !isStageDragging, Date() >= suppressStageTapUntil else { return }
                toggleLyrics()
            } label: {
                artworkView.frame(width: side, height: side)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("audio.player.lyrics"))
            .accessibilityIdentifier("audio.player.artwork_toggle")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var lyricsPanel: some View {
        ZStack {
            if track.lyricsAreLoading && lyricPresentation.lines.isEmpty {
                lyricsBlank
                ProgressView().allowsHitTesting(false)
            } else if lyricPresentation.lines.isEmpty {
                lyricsBlank
                VStack(spacing: 6) {
                    Text(lyricPresentation.lowConfidenceSkipped ? "在线歌词匹配差异较大，已跳过展示" : "audio.player.no_lyrics")
                        .foregroundStyle(.secondary)
                    if lyricPresentation.lowConfidenceSkipped {
                        Text("仅在歌名、歌手与时长一致时展示在线歌词，防止错配")
                            .font(.caption)
                            .foregroundStyle(.secondary.opacity(0.8))
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .allowsHitTesting(false)
            } else {
                lyricsView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var lyricsBlank: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isStageDragging, Date() >= suppressStageTapUntil else { return }
                toggleLyrics()
            }
            .accessibilityHidden(true)
    }

    private var audioFormat: String {
        let policyNote: String? = switch request.audioStationMetadata?.delivery {
        case .transcodeMP3: "320k 策略"
        case .transcodeWAV: "WAV 策略"
        case .directPassthrough: "直通"
        case nil: nil
        }
        var items = AudioStreamFormatEvidence.summary(
            requestedExtension: request.fileExtensionHint,
            requestedPolicyNote: policyNote,
            metadataSampleRateHz: trackDisplay.sampleRate,
            httpProbe: session.httpProbeSummary,
            decodedTrack: session.decodedTrackSnapshot
        )
        if items.isEmpty { items = [session.formatLabel] }
        if let metadata = request.audioStationMetadata, metadata.delivery != .directPassthrough {
            items.append(String.localizedStringWithFormat(NSLocalizedString("audio.player.source_format", comment: ""), metadata.sourceQuality))
        }
        if lyricPresentation.usesOnlineLyrics { items.append(NSLocalizedString("audio.player.lyrics_provider", comment: "")) }
        return items.joined(separator: " · ")
    }

    private var trackDetails: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(trackDisplay.title)
                    .font(.title2.weight(.bold))
                    .lineLimit(2)
                    .accessibilityIdentifier("audio.player.track_title")
                if let byline = trackDisplay.artist ?? trackDisplay.album {
                    Text(byline)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .accessibilityIdentifier("audio.player.track_details")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let trackActions = request.resolvedSongActions {
                HStack(spacing: 4) {
                    Button {
                        toggleMainFavorite(trackActions)
                    } label: {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(isFavorite ? Color.pink : .white.opacity(0.84))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isUpdatingFavorite)
                    .accessibilityLabel(Text(trackActions.favoriteTitle(isFavorite)))
                    .accessibilityAddTraits(isFavorite ? .isSelected : [])
                    .accessibilityIdentifier("audio.player.favorite_button")

                    if trackActions.supportsPlaylists {
                        Button {
                            showsOutput = false
                            optionsOrigin = .playlistPicker
                            optionsSheet = .playlistPicker
                        } label: {
                            Image(systemName: "text.badge.plus")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.84))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("加入歌单"))
                        .accessibilityIdentifier("audio.player.quick_playlist_button")
                        .accessibilityFocused($optionsFocus, equals: .playlistPicker)
                    }
                }
            }
        }
    }

    private func toggleMainFavorite(_ trackActions: AudioPlaybackSongActions) {
        guard !isUpdatingFavorite else { return }
        isUpdatingFavorite = true
        Task { @MainActor in
            let outcome = await trackActions.toggleFavorite()
            isFavorite = outcome.liked
            isUpdatingFavorite = false
            if let error = outcome.error, !error.isEmpty {
                showActionNotice(error)
            } else if outcome.liked {
                showActionNotice(trackActions.favoritesSyncToServer ? "已喜欢 · 已同步至 \(trackActions.sourceLabel)" : "已加入本机收藏（不同步服务端）")
            } else {
                showActionNotice("已取消喜欢")
            }
        }
    }

    private func showActionNotice(_ message: String) {
        actionNoticeTask?.cancel()
        withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.2)) {
            actionNotice = message
        }
        actionNoticeTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(reducesMotion ? nil : .easeInOut(duration: 0.2)) {
                actionNotice = nil
            }
        }
    }

    private var progressControls: some View {
        VStack(spacing: 2) {
            Slider(value: $scrubPosition, in: 0...1, onEditingChanged: { editing in
                isScrubbing = editing
                if !editing {
                    pendingLyricSeek = nil
                    session.seek(to: scrubPosition)
                }
            })
            .disabled(!session.isSeekable)
            .tint(AppTheme.accent)
            .accessibilityIdentifier("audio.player.progress")
            HStack {
                Text((isScrubbing && session.durationSeconds > 0)
                    ? AudioPlaybackSession.timeText(scrubPosition * session.durationSeconds)
                    : session.currentTimeText)
                    .accessibilityIdentifier("audio.player.elapsed")
                Spacer()
                Text(session.durationText)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var transportControls: some View {
        let controls = folderPlayback?.transportControls(from: request.id, openQueue: {}) { pendingLyricSeek = nil }
        let hasMultiple = (folderPlayback?.queue.count ?? 0) > 1
        let isShuffled = folderPlayback?.queue.shuffleEnabled == true
        let repeatMode = controls?.repeatMode ?? .off

        return HStack(spacing: 14) {
            Button {
                folderPlayback?.setShuffleEnabled(!isShuffled)
            } label: {
                Image(systemName: "shuffle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(isShuffled ? AppTheme.accent : .white.opacity(hasMultiple ? 0.65 : 0.28))
                    .frame(width: 44, height: 48)
                    .contentShape(Rectangle())
            }
            .disabled(!hasMultiple)
            .accessibilityLabel(Text("随机播放"))
            .accessibilityAddTraits(isShuffled ? .isSelected : [])
            .accessibilityIdentifier("audio.player.shuffle")

            skipButton("backward.end.fill", label: "player.queue.previous", id: "playback.queue.previous",
                       visible: hasMultiple, action: controls?.previous)
            playButton
            skipButton("forward.end.fill", label: "player.queue.next", id: "playback.queue.next",
                       visible: hasMultiple, action: controls?.next)

            Button {
                controls?.cycleRepeat?()
            } label: {
                Image(systemName: repeatMode.symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(repeatMode == .off ? .white.opacity(folderPlayback == nil ? 0.28 : 0.65) : AppTheme.accent)
                    .frame(width: 44, height: 48)
                    .contentShape(Rectangle())
            }
            .disabled(controls?.cycleRepeat == nil)
            .accessibilityLabel(Text("player.queue.repeat"))
            .accessibilityValue(Text(repeatMode.label))
            .accessibilityIdentifier("playback.queue.repeat")
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.plain)
    }

    @ViewBuilder private func skipButton(_ icon: String, label: LocalizedStringKey, id: String,
                                         visible: Bool, action: (() -> Void)?) -> some View {
        if visible {
            Button {
                action?()
            } label: {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 48)
                    .contentShape(Rectangle())
            }
            .disabled(action == nil)
            .opacity(action == nil ? 0.30 : 1)
            .accessibilityLabel(Text(label))
            .accessibilityIdentifier(id)
        } else {
            Color.clear.frame(width: 44, height: 1).accessibilityHidden(true)
        }
    }

    private var playButton: some View {
        Button { session.togglePlayback() } label: {
            Image(systemName: session.showsPauseControl ? "pause.fill" : "play.fill")
                .font(.title2.weight(.bold))
                .foregroundStyle(.black)
                .frame(width: 60, height: 60)
                .background(.white, in: Circle())
        }
        .accessibilityLabel(Text(session.showsPauseControl ? "player.pause" : "player.play"))
        .accessibilityIdentifier("audio.player.play_pause")
    }

    private func jump(_ seconds: Double) {
        pendingLyricSeek = nil
        session.jump(by: seconds)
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
                        if lyricPresentation.lines.first?.seconds != nil {
                            lyricsBlank.frame(height: centerInset)
                        }
                        lyricsCredits.id(LyricsAnchor.start)
                        if lyricPresentation.isPlainTextOnly {
                            Text("纯文本歌词（无时间轴）")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.68))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(.white.opacity(0.10), in: Capsule())
                                .padding(.bottom, 6)
                                .accessibilityIdentifier("audio.player.lyrics_plain_badge")
                        }
                        ForEach(lyricPresentation.lines) { line in
                            lyricRow(line).id(line.id)
                        }
                        lyricsBlank.frame(minHeight: centerInset)
                    }
                    .padding(.horizontal, 4)
                    .frame(minHeight: geometry.size.height, alignment: .top)
                }
                .accessibilityIdentifier("audio.player.lyrics_scroll")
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
                guard !isStageDragging, Date() >= suppressStageTapUntil else { return }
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
    private var playedArtworkGate = AudioStationPlayedArtworkGate()
    private var rawMetadata = AudioTrackMetadata()
    private var rawTitle: String?

    struct TrackDisplay {
        let title: String
        let artist: String?
        let album: String?
        var artistAndAlbum: String { [artist, album].compactMap { $0 }.joined(separator: " · ") }
        let lyricist: String?
        let composer: String?
        let arranger: String?
        let sampleRate: Double?

        init(_ metadata: AudioTrackMetadata = AudioTrackMetadata(), title: String?, fallbackTitle: String,
             source: AudioStationPlaybackMetadata? = nil) {
            self.title = AudioDisplayText.preferred(title ?? source?.title.audioTagText ?? fallbackTitle.audioTagText
                ?? NSLocalizedString("audio.player.unknown_title", comment: ""))
            artist = (metadata.artist?.audioTagText ?? source?.artist?.audioTagText).map { AudioDisplayText.preferred($0) }
            album = (metadata.album?.audioTagText ?? source?.album?.audioTagText).map { AudioDisplayText.preferred($0) }
            lyricist = metadata.lyricist.map { AudioDisplayText.preferred($0) }
            composer = metadata.composer.map { AudioDisplayText.preferred($0) }
            arranger = metadata.arranger.map { AudioDisplayText.preferred($0) }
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
        self.rawTitle = request.audioStationMetadata?.title ?? title
        session = AudioPlaybackSession(
            request: request,
            initialTitle: title,
            initialPlaybackRate: initialPlaybackRate,
            onPlaybackRateChanged: onPlaybackRateChanged,
            resumeStore: resumeStore
        )
        display = TrackDisplay(title: rawTitle, fallbackTitle: request.title,
                               source: request.audioStationMetadata)
    }

    func refreshTextDisplayMode() {
        let mode = AudioTextDisplayPreferences.load()
        lyricPresentation.applyDisplayMode(mode)
        display = TrackDisplay(rawMetadata, title: rawTitle, fallbackTitle: request.title,
                               source: request.audioStationMetadata)
        session.setNowPlayingMetadata(title: display.title, artist: display.artist, album: display.album, artwork: artwork)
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
        if let metadata = request.audioStationMetadata {
            let streamScheme = request.url.scheme?.lowercased() == "https" ? "https" : "http"
            trace("playback", "delivery=\(metadata.delivery.rawValue) stream=\(streamScheme) pin-policy=\(request.allowsSelfSignedCertificates)")
            session.setNowPlayingMetadata(title: display.title, artist: display.artist, album: display.album, artwork: nil)
        }
        if request.audioStationMetadata?.savePlayedArtwork != nil
            || request.audioStationMetadata?.onSongArtworkDecoded != nil {
            session.onFirstPlaybackClock = { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.playedArtworkGate.confirmPlayback()
                    self.deliverPlayedArtwork()
                }
            }
        }
        session.play()
        loadTask = Task { [weak self] in await self?.loadTrack() }
    }

    func stop() {
        loadTask?.cancel()
        loadTask = nil
        session.onPlaybackEnded = nil
        session.onDurationChanged = nil
        session.onFirstPlaybackClock = nil
        playedArtworkGate = AudioStationPlayedArtworkGate()
        session.stop()
    }

    func toggleLyrics() { lyricPresentation.toggle() }

    private func loadTrack() async {
        defer { if !Task.isCancelled { lyricsAreLoading = false } }
        async let tags = loadTags()
        if request.audioStationMetadata != nil {
            let server = await loadLyrics(at: request.audioLyricsURL, stage: "lyrics-audio-station")
            guard !Task.isCancelled else { return }
            if Self.hasTimedLyrics(server) {
                lyricPresentation.setLines(server)
                trace("lyrics-selected", "audio-station-timed")
                traceLyricsOnline("not-requested reason=audio-station-timed")
                _ = await tags
                return
            }
            if !server.isEmpty { lyricPresentation.setLines(server) }
            let embedded = await tags
            guard !Task.isCancelled else { return }
            if Self.hasTimedLyrics(embedded.lyrics) {
                lyricPresentation.setLines(embedded.lyrics)
                trace("lyrics-selected", "embedded-timed")
                traceLyricsOnline("not-requested reason=embedded-timed")
                return
            }
            if server.isEmpty, !embedded.lyrics.isEmpty { lyricPresentation.setLines(embedded.lyrics) }
            let lookupResult: LRCLIBLookupResult
            if let query = await lyricsQuery(embedded), !Task.isCancelled {
                lookupResult = await LRCLIBClient().lookup(for: query, observe: { self.traceLyricsOnline($0) })
            } else {
                traceLyricsOnline("not-requested reason=query-unavailable-or-cancelled")
                lookupResult = .notFound
            }
            guard !Task.isCancelled else { return }
            switch lookupResult {
            case .found(let online):
                if Self.hasTimedLyrics(online.lines) || lyricPresentation.lines.isEmpty {
                    lyricPresentation.setLines(online.lines, online: true)
                    trace("lyrics-selected", Self.hasTimedLyrics(online.lines) ? "lrclib-timed" : "lrclib-plain")
                } else {
                    trace("lyrics-selected", lyricPresentation.lines.isEmpty ? "none" : server.isEmpty ? "embedded-plain" : "audio-station-plain")
                }
            case .lowConfidenceSkipped:
                if lyricPresentation.lines.isEmpty {
                    lyricPresentation.markLowConfidenceOnlineMatchSkipped()
                }
                trace("lyrics-selected", "lrclib-low-confidence-skipped")
            case .notFound:
                trace("lyrics-selected", lyricPresentation.lines.isEmpty ? "none" : server.isEmpty ? "embedded-plain" : "audio-station-plain")
            }
            return
        }
        let jellyfinLyrics = request.source == .jellyfin ? request.audioLyricsURL : nil
        let sidecar = request.source == .jellyfin ? nil : request.audioLyricsURL ?? inferredSidecar
        let sidecarLyrics = await loadLyrics(at: sidecar)
        if !Task.isCancelled, !sidecarLyrics.isEmpty { lyricPresentation.setLines(sidecarLyrics) }

        let track = await tags
        guard !Task.isCancelled else { return }
        guard sidecarLyrics.isEmpty else { return }
        if Self.hasTimedLyrics(track.lyrics) {
            lyricPresentation.setLines(track.lyrics)
            return
        }
        if let customLyricsLoader = request.audioLyricsLoader {
            let customLyrics = await customLyricsLoader()
            guard !Task.isCancelled else { return }
            if !customLyrics.isEmpty {
                lyricPresentation.setLines(customLyrics)
                return
            }
        }
        if !track.lyrics.isEmpty {
            lyricPresentation.setLines(track.lyrics)
            return
        }
        let serverLyrics = await loadLyrics(at: jellyfinLyrics)
        guard !Task.isCancelled else { return }
        lyricPresentation.setLines(serverLyrics)
        var skippedOnline = false
        let result = await lyricPresentation.lookupIfNeeded {
            AudioLyricsDiagnostics.record("local lyrics exhausted")
            return await lyricsQuery(track)
        } fetch: { query in
            switch await LRCLIBClient().lookup(for: query) {
            case .found(let found):
                return found
            case .lowConfidenceSkipped:
                skippedOnline = true
                return nil
            case .notFound:
                return nil
            }
        }
        guard !Task.isCancelled else { return }
        if let result {
            lyricPresentation.setLines(result.lines, online: true)
            AudioLyricsDiagnostics.record("online lyrics delivered")
        } else {
            if skippedOnline && lyricPresentation.lines.isEmpty {
                lyricPresentation.markLowConfidenceOnlineMatchSkipped()
            }
            if serverLyrics.isEmpty { AudioLyricsDiagnostics.record("no online lyrics delivered; cancelled=\(Task.isCancelled)") }
        }
    }

    private static func hasTimedLyrics(_ lines: [AudioLyricLine]) -> Bool {
        lines.contains { $0.seconds != nil && !$0.text.isEmpty }
    }

    private func lyricsQuery(_ track: AudioTrackMetadata) async -> AudioLyricsQuery? {
        let source = request.audioStationMetadata
        let duration: Double?
        let available = [track.duration, source == nil ? nil : request.totalDurationSeconds].compactMap { $0 }
        if let known = available.first(where: { $0.isFinite && (0.5...3_600).contains($0) }) { duration = known }
        else { duration = await session.waitForLyricsDuration() }
        return Self.makeLyricsQuery(request: request, track: track, duration: duration)
    }

    static func makeLyricsQuery(request: MediaPlaybackRequest, track: AudioTrackMetadata, duration: Double?) -> AudioLyricsQuery? {
        let source = request.audioStationMetadata
        return AudioLyricsQuery(filename: request.title, fileExtension: request.fileExtensionHint,
            title: track.title?.audioTagText ?? source?.title, artist: track.artist?.audioTagText ?? source?.artist,
            album: track.album?.audioTagText ?? source?.album, duration: duration)
    }

    private func loadTags() async -> AudioTrackMetadata {
        let client = previewSession(for: request.url, stage: "embedded-tags")
        defer { client.invalidateAndCancel() }
        let track = await AudioTrackMetadata.read(url: request.url, fileExtension: request.fileExtensionHint,
                                                  session: client)
        guard !Task.isCancelled else { return track }
        let source = request.audioStationMetadata
        let taggedTitle = track.title?.audioTagText ?? source?.title
        let title = folder?.queue.displayTitle(taggedTitle: taggedTitle) ?? taggedTitle
        rawMetadata = track
        rawTitle = title
        display = TrackDisplay(track, title: title, fallbackTitle: request.title, source: source)
        trace("tags", "embedded-artist=\(track.artist?.audioTagText != nil) source-artist=\(source?.artist?.audioTagText != nil) lyric-lines=\(track.lyrics.count) timed-lyrics=\(Self.hasTimedLyrics(track.lyrics))")
        folder?.recordMetadata(itemID: request.id, title: display.title,
                                       duration: session.durationSeconds > 0 ? session.durationSeconds : track.duration)
        let stationCoverLoader: (@MainActor (URL, String) async -> CGImage?)?
        if source != nil {
            stationCoverLoader = { url, stage in await self.loadAudioStationArtwork(at: url, stage: stage) }
        } else {
            stationCoverLoader = nil
        }
        let embeddedReceiver: ((AudioStationPlayedArtwork) -> Void)?
        if source?.savePlayedArtwork != nil || source?.onSongArtworkDecoded != nil {
            embeddedReceiver = {
                self.playedArtworkGate.decoded($0)
                self.deliverPlayedArtwork()
            }
        } else {
            embeddedReceiver = nil
        }
        if let source {
            trace("artwork-route-source", "delivery=\(source.delivery.rawValue) stream-ext=\(request.fileExtensionHint) embedded=\(track.artwork != nil) has-song-cover=\(request.audioArtworkURL != nil) has-album-cover=\(source.albumArtworkURL != nil) has-same-song-tag-fallback=\(source.embeddedTagFallback != nil)")
        }
        var result = await Self.resolveArtwork(embedded: track.artwork, primary: request.audioArtworkURL,
            album: source?.albumArtworkURL, origin: source == nil ? nil : request.networkOriginURL,
            load: loadFolderArtworkData, loadValidated: stationCoverLoader, onEmbedded: embeddedReceiver,
            observe: { trace($0, $1) })
        if result == nil, !Task.isCancelled, let source {
            if let cachedSong = source.cachedSongArtwork?() {
                trace("artwork-same-song-fallback", "source=same-song-cache")
                trace("artwork-selected", "same-song-cache")
                result = cachedSong.image
            } else if let tagFallback = source.embeddedTagFallback,
                      AudioStationPlaybackDiagnostics.isSameOrigin(tagFallback.url, request.networkOriginURL) {
                let fallbackClient = previewSession(for: tagFallback.url, stage: "artwork-embedded-fallback")
                defer { fallbackClient.invalidateAndCancel() }
                let fallbackTrack = await AudioTrackMetadata.read(
                    url: tagFallback.url,
                    fileExtension: tagFallback.fileExtension,
                    session: fallbackClient
                )
                if !Task.isCancelled, let fallbackData = fallbackTrack.artwork,
                   let fallbackDecoded = Self.decodeEmbeddedArtworkData(fallbackData) {
                    trace("artwork-same-song-fallback", "source=direct-embedded-prefix ext=\(tagFallback.fileExtension)")
                    trace("artwork-selected", "same-song-embedded-fallback")
                    embeddedReceiver?(fallbackDecoded)
                    result = fallbackDecoded.image
                } else {
                    trace("artwork-same-song-fallback", "source=absent ext=\(tagFallback.fileExtension)")
                }
            }
        }
        guard !Task.isCancelled else { return track }
        if let image = result {
            let uiImage = UIImage(cgImage: image)
            artwork = uiImage
            ambientPalette = AudioArtworkPalette.extract(from: uiImage)
            trace("artwork-presentation", "view-state=image")
        } else {
            trace("artwork-presentation", "view-state=placeholder")
        }
        session.setNowPlayingMetadata(title: display.title, artist: display.artist, album: display.album, artwork: artwork)
        return track
    }

    private func deliverPlayedArtwork() {
        guard folder?.audioTrack === self, let artwork = playedArtworkGate.take() else { return }
        request.audioStationMetadata?.savePlayedArtwork?(artwork)
        request.audioStationMetadata?.onSongArtworkDecoded?(artwork)
    }

    private static func decodeEmbeddedArtworkData(_ data: Data) -> AudioStationPlayedArtwork? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let size = AudioStationPlayedArtwork.sourceDimensions(source),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 1_170
              ] as CFDictionary) else { return nil }
        return AudioStationPlayedArtwork(image: image, originalWidth: size.width, originalHeight: size.height)
    }

    static func resolveArtwork(embedded: Data?, primary: URL?, album: URL?, origin: URL?,
                               load: (URL, String) async -> Data?,
                               loadValidated: (@MainActor (URL, String) async -> CGImage?)? = nil,
                               onEmbedded: ((AudioStationPlayedArtwork) -> Void)? = nil,
                               observe: (String, String) -> Void) async -> CGImage? {
        func decode(_ data: Data?, stage: String) -> CGImage? {
            guard let data else { return nil }
            let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
            let image = source.flatMap {
                CGImageSourceCreateThumbnailAtIndex($0, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 1_170
                ] as CFDictionary)
            }
            let outcome = image == nil ? "decode-failed" : "decoded"
            if stage == "artwork-embedded" {
                let size = AudioStationPlayedArtwork.sourceDimensions(source)
                let original = size.map { "\($0.width)x\($0.height)" } ?? "unknown"
                let decoded = image.map { "\($0.width)x\($0.height)" } ?? "none"
                observe(stage, "\(outcome) source=embedded original=\(original) decoded=\(decoded)")
                if !Task.isCancelled, let size, let image {
                    onEmbedded?(AudioStationPlayedArtwork(image: image, originalWidth: size.width, originalHeight: size.height))
                }
            } else {
                observe(stage, outcome)
            }
            return image
        }
        let candidates = [(primary, "artwork-song"), (album, "artwork-album")]
        if embedded == nil { observe("artwork-embedded", "absent") }
        if let image = decode(embedded, stage: "artwork-embedded") {
            for (_, stage) in candidates { observe(stage, "not-requested reason=embedded-selected") }
            observe("artwork-selected", "embedded")
            return image
        }
        for (index, item) in candidates.enumerated() {
            let (url, stage) = item
            guard !Task.isCancelled else {
                for (_, remainingStage) in candidates.dropFirst(index) {
                    observe(remainingStage, "not-requested reason=cancelled")
                }
                return nil
            }
            guard let url else { observe(stage, "not-requested reason=url-unavailable"); continue }
            if let origin, !AudioStationPlaybackDiagnostics.isSameOrigin(url, origin) {
                observe(stage, "not-requested reason=origin-rejected")
                continue
            }
            let image: CGImage?
            if let loadValidated {
                image = await loadValidated(url, stage)
            } else {
                image = decode(await load(url, stage), stage: stage)
            }
            guard !Task.isCancelled else {
                observe(stage, "discarded reason=cancelled")
                for (_, remainingStage) in candidates.dropFirst(index + 1) {
                    observe(remainingStage, "not-requested reason=cancelled")
                }
                return nil
            }
            if let image {
                for (_, remainingStage) in candidates.dropFirst(index + 1) {
                    observe(remainingStage, "not-requested reason=earlier-cover-selected")
                }
                observe("artwork-selected", stage)
                return image
            }
        }
        observe("artwork-selected", "none")
        return nil
    }

    private func loadAudioStationArtwork(at url: URL, stage: String) async -> CGImage? {
        let kind: AudioStationArtworkRequest.Kind = stage == "artwork-album" ? .album : .song
        let songID = request.sourceTrackID ?? request.id.uuidString
        let identity = kind == .album ? request.audioStationMetadata?.albumArtworkID ?? songID : songID
        let asset = AudioStationArtworkRequest(kind: kind, identity: identity, url: url)
        let client = previewSession(for: url, stage: stage)
        defer { client.invalidateAndCancel() }
        return await AudioStationArtwork.load(asset, using: client, maxPixelSize: 1170,
            observe: { self.trace(stage, $0) })?.decoded
    }

    private func loadFolderArtworkData(at url: URL, stage: String) async -> Data? {
        guard !Task.isCancelled else { return nil }
        let limit = 8 * 1_024 * 1_024
        if url.isFileURL {
            guard let data = try? Data(contentsOf: url), data.count <= limit else { return nil }
            return data
        }
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
        let client = previewSession(for: url, stage: stage)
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

    private func previewSession(for url: URL, stage: String) -> URLSession {
        let allowsPin = request.allowsSelfSignedCertificates && url.host == request.networkOriginURL.host
        let delegate: any URLSessionDelegate
        if request.audioStationMetadata != nil {
            trace(stage, "client=urlsession pin-policy=\(allowsPin)")
            delegate = AudioStationSideRequestDelegate(origin: request.networkOriginURL, allowsSelfSignedCertificates: allowsPin,
                                                       stage: stage, track: request.id)
        } else {
            delegate = FilePreviewTrustDelegate(
                trustedHost: url.host,
                allowsSelfSignedCertificates: allowsPin,
                stage: "audioSide:\(stage)",
                requestID: String(request.id.uuidString.prefix(8)),
                targetURL: url
            )
        }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 5
        config.timeoutIntervalForRequest = 5
        return URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }

    static func inspectAudioStationLyrics(_ data: Data, advertisedJSON: Bool) -> (result: String, lines: [AudioLyricLine]) {
        if data.isEmpty { return ("api=not-available parse=empty-body", []) }
        if let value = try? JSONSerialization.jsonObject(with: data) {
            guard let json = value as? [String: Any] else { return ("api=unknown parse=format-mismatch", []) }
            if json["success"] as? Bool == false {
                let code = (json["error"] as? [String: Any])?["code"] as? Int
                return (code.map { "api=error-\($0) parse=not-attempted" } ?? "api=error parse=not-attempted", [])
            }
            if json["success"] as? Bool == true {
                guard let payload = json["data"] as? [String: Any], let lyrics = payload["lyrics"] else {
                    return ("api=success parse=format-mismatch", [])
                }
                if lyrics is NSNull { return ("api=success parse=empty-lyrics", []) }
                guard let lyrics = lyrics as? String else { return ("api=success parse=format-mismatch", []) }
                guard lyrics.audioTagText != nil else { return ("api=success parse=empty-lyrics", []) }
                let lines = AudioLyricsParser.parse(lyrics)
                return ("api=success " + lyricsParseResult(lines), lines)
            }
            let lines = AudioLyricsParser.parse(data)
            return ("api=unknown " + lyricsParseResult(lines), lines)
        }
        let lines = AudioLyricsParser.parse(data)
        if advertisedJSON { return ("api=invalid-json " + lyricsParseResult(lines), lines) }
        return ("api=not-applicable " + lyricsParseResult(lines), lines)
    }

    private static func lyricsParseResult(_ lines: [AudioLyricLine]) -> String {
        let format = lines.isEmpty ? "format-mismatch" : hasTimedLyrics(lines) ? "timed" : "plain"
        return "parse=\(format) lines=\(lines.count)"
    }

    private func loadLyrics(at url: URL?, stage: String = "lyrics") async -> [AudioLyricLine] {
        guard let url else { trace(stage, "not-requested reason=url-unavailable"); return [] }
        guard !Task.isCancelled else { trace(stage, "not-requested reason=cancelled"); return [] }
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
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            trace(stage, "not-requested reason=unsupported-scheme")
            return []
        }
        let isAudioStation = request.audioStationMetadata != nil
        if isAudioStation, !AudioStationPlaybackDiagnostics.isSameOrigin(url, request.networkOriginURL) {
            trace(stage, "not-requested reason=origin-rejected")
            return []
        }
        let client = previewSession(for: url, stage: stage)
        defer { client.invalidateAndCancel() }
        trace(stage, "requested")
        do {
            let (bytes, response) = try await client.bytes(from: url)
            defer { bytes.task.cancel() }
            guard let status = (response as? HTTPURLResponse)?.statusCode else {
                trace(stage, "no-http-response parse=not-attempted")
                return []
            }
            let mime = AudioStationPlaybackDiagnostics.lyricsContentType(response.mimeType)
            trace(stage, "http=\(status) type=\(mime)")
            guard status == 200 else {
                trace(stage, "api=not-read parse=not-attempted")
                return []
            }
            var data = Data()
            for try await byte in bytes {
                guard data.count < limit else { trace(stage, "body-limit parse=not-attempted"); return [] }
                data.append(byte)
            }
            if isAudioStation {
                let result = Self.inspectAudioStationLyrics(data, advertisedJSON: mime == "application/json")
                trace(stage, "\(result.result) parsed-count=\(result.lines.count)")
                return result.lines
            }
            if let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               envelope["success"] as? Bool == false { return [] }
            let lyricData = AudioStationClient.unwrapLyricsJSON(data).map { Data($0.utf8) } ?? data
            return AudioLyricsParser.parse(lyricData)
        } catch {
            trace(stage, "transport=\(AudioStationPlaybackDiagnostics.result(for: error)) parse=not-attempted")
            return []
        }
    }

    private func traceLyricsOnline(_ result: String) {
        AudioStationPlaybackDiagnostics.record("lyrics-online", endpoint: LRCLIBClient.origin, result: result, track: request.id)
    }

    private func trace(_ stage: String, _ result: String) {
        guard request.audioStationMetadata != nil else { return }
        AudioStationPlaybackDiagnostics.record(stage, endpoint: request.networkOriginURL, result: result, track: request.id)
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
    @Published private(set) var lastSeekLatencyMs: Int?
    @Published private(set) var decodedTrackSnapshot: AudioDecodedTrackSnapshot?
    @Published private(set) var httpProbeSummary: AudioHTTPProbeSummary?

    let formatLabel: String
    private let request: MediaPlaybackRequest
    private let resumeStore: LocalPlaybackResumeStore
    private let player: VLCMediaPlayer
    private var activeStreamURL: URL
    private var streamBaseOffsetSeconds = 0.0
    private var pendingOpeningSeekSeconds: Double?
    private var isReloadingTranscodeOffset = false
    private var isReopeningForRouteChange = false
    private var airPlayReopenWorkItem: DispatchWorkItem?
    private var lastAirPlayReopenAt: Date = .distantPast
    private var pendingTranscodePauseRestore = false
    private var lastNowPlayingUpdateAt: Date = .distantPast
    private var isPausedByUser = false
    private var pausedSeekSeconds: Double?
    private var pausedBySleepTimer = false
    private var interruptedWhilePlaying = false
    private var routeTracker = AudioRouteObservationTracker()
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
    private var didReportStationFirstClock = false
    private var didReportDecodedStreamSpec = false
    private var didRequestStop = false
    private var lastPlaybackSeconds = 0.0
    private var knownPlaybackDuration = 0.0
    private var seekCoordinator = AudioSeekCoordinator()
    private let startupRequestedUptimeNs = DispatchTime.now().uptimeNanoseconds
    let playbackGeneration = AudioOutputDiagnostics.nextGeneration()
    private lazy var outputDiagnostics = AudioOutputDiagnostics(generation: playbackGeneration,
        engine: "MobileVLCKitAudio", isLocal: request.url.isFileURL)
    #if DEBUG
    private var vlcOutputTap: AudioVLCOutputTap?
    #endif
    private var didLogStartupStateReady = false
    private var didLogStartupFirstClock = false
    var onPlaybackEnded: (() -> Void)?
    var onDurationChanged: ((Double) -> Void)?
    var onFirstPlaybackClock: (() -> Void)?
    private let onPlaybackRateChanged: ((Double) -> Void)?

    init(request: MediaPlaybackRequest, initialTitle: String? = nil,
         initialPlaybackRate: Double = 1.0,
         onPlaybackRateChanged: ((Double) -> Void)? = nil,
         resumeStore: LocalPlaybackResumeStore = .shared) {
        self.request = request
        self.activeStreamURL = request.url
        self.resumeStore = resumeStore
        self.onPlaybackRateChanged = onPlaybackRateChanged
        self.playbackRate = initialPlaybackRate.isFinite ? min(max(initialPlaybackRate, 0.5), 2.0) : 1.0
        nowPlayingMetadata = [MPMediaItemPropertyTitle: AudioDisplayText.simplified(initialTitle ?? request.title)]
        formatLabel = request.fileExtensionHint.isEmpty
            ? NSLocalizedString("audio.player.audio", comment: "")
            : request.fileExtensionHint.uppercased()
        let trustOptions = VLCTrustDirectory.options(for: request)
        player = trustOptions.isEmpty ? VLCMediaPlayer() : VLCMediaPlayer(options: trustOptions)
        if request.audioStationMetadata != nil {
            AudioStationPlaybackDiagnostics.record("vlc-stream", endpoint: request.url,
                result: "event=configured pin-policy=\(request.allowsSelfSignedCertificates) trust-directory=\(!trustOptions.isEmpty)",
                track: request.id)
        }
        super.init()
        player.delegate = self
        player.media = makeMedia(url: request.url)
        installResumeLifecycleObservers()
    }

    private func makeMedia(url: URL? = nil) -> VLCMedia {
        let targetURL = url ?? activeStreamURL
        let media = VLCMedia(url: targetURL)
        let cache = audioCachingMs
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

    private var isAirPlayOutputActive: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .airPlay }
    }

    private var audioCachingMs: Int {
        let base: Int
        if activeStreamURL.isFileURL {
            base = 150
        } else {
            base = NetworkHostClassifier.isPrivate(request.networkOriginURL.host) ? 250 : 500
        }
        return isAirPlayOutputActive ? max(base, 2_000) : base
    }

    private var supportsServerTimeOffsetSeek: Bool {
        request.audioTranscodeSeekURL != nil && durationSeconds > 0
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
        updateNowPlaying(force: true)
    }

    func play() {
        didSignalEnd = false
        didReportStationFirstClock = false
        didReportDecodedStreamSpec = false
        didRequestStop = false
        hasClearedResumeOnCompletion = false
        lastPlaybackSeconds = 0
        isPausedByUser = false
        pausedBySleepTimer = false
        interruptedWhilePlaying = false
        pausedSeekSeconds = nil
        errorMessage = nil
        configureAudioSession(phase: "start")
        #if DEBUG
        if vlcOutputTap == nil {
            vlcOutputTap = AudioVLCOutputTap(library: player.libraryInstance, generation: playbackGeneration)
        }
        #endif
        installRemoteCommandsIfNeeded()
        didReissueStartupPlay = false
        if !didStartTracking {
            didStartTracking = true
            let networkKind = PlaybackNetworkObserver.shared.connectionKind()
            let requested = AudioStreamSpecTelemetry.requestedDetails(
                for: request,
                networkKind: networkKind,
                cacheMs: audioCachingMs
            )
            let details = MediaPlaybackProbe.baseDetails(for: request)
                .merging(requested) { _, new in new }
                .merging([
                    "generation": "\(playbackGeneration)",
                    "engine": "MobileVLCKitAudio",
                    "content": "audio",
                    "demux": Self.avFormatAudioExtensions.contains(request.fileExtensionHint)
                        ? "avformat"
                        : "auto",
                    "cacheMs": "\(audioCachingMs)"
                ]) { current, _ in current }
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_started",
                details: details
            )
            if let scheme = request.url.scheme?.lowercased(),
               (scheme == "http" || scheme == "https"),
               (request.url.host != "127.0.0.1" || request.audioTranscodeSeekURL != nil) {
                let probeRequest = request
                Task { [weak self] in
                    let summary = await MediaPlaybackProbe.probeAudio(probeRequest)
                    await MainActor.run { [weak self] in
                        self?.httpProbeSummary = summary
                    }
                }
            }
        }
        isPlaying = false
        isBuffering = true
        elapsedSeconds = 0
        position = 0
        currentTimeText = "00:00"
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
        airPlayReopenWorkItem?.cancel()
        airPlayReopenWorkItem = nil
        seekCoordinator.reset()
        didRequestStop = true
        outputDiagnostics.stop()
        let finalSeconds = pausedSeekSeconds
            ?? max(streamBaseOffsetSeconds + Double(player.time.intValue) / 1_000, lastPlaybackSeconds)
        let finalDuration = durationSeconds
        resumeSubscriptions.removeAll()
        player.stop()
        #if DEBUG
        vlcOutputTap?.detach()
        vlcOutputTap = nil
        #endif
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
        pausedBySleepTimer = true
        setPaused(true)
        removeRemoteCommands()
        PlayerNowPlaying.clear(owner: request.id)
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.audio_sleep_timer_pause",
            details: [
                "generation": "\(playbackGeneration)",
                "pausedBySleepTimer": "true",
                "wantsPlayback": "\(!isPausedByUser)",
                "isPlaying": "\(isPlaying)",
                "positionSeconds": String(format: "%.2f", currentSeconds),
                "speakerAudio": "manualRecordingRequired"
            ]
        )
    }

    private func setPaused(_ paused: Bool) {
        guard !didRequestStop else { return }
        isPausedByUser = paused
        if !paused {
            pausedBySleepTimer = false
        }
        startupWorkItem?.cancel()
        if paused {
            pendingTranscodePauseRestore = false
            player.pause()
            saveResumeProgress(position: currentSeconds, duration: durationSeconds, force: true)
            syncState()
            updateNowPlaying(force: true)
        } else {
            pausedSeekSeconds = nil
            pendingTranscodePauseRestore = false
            installRemoteCommandsIfNeeded()
            player.play()
            player.rate = Float(playbackRate)
            syncState()
            updateNowPlaying(claim: true, force: true)
        }
    }

    func togglePlayback() {
        let activelyPlayingOrBuffering = player.isPlaying || isBuffering
        setPaused(!isPausedByUser && activelyPlayingOrBuffering)
    }

    func seek(to normalizedPosition: Double) {
        guard !didRequestStop else { return }
        let target = min(max(normalizedPosition, 0), 1)
        let duration = durationSeconds
        if duration.isFinite, duration > 0 {
            performSeek(toSeconds: target * duration, origin: "slider")
        } else if player.isSeekable {
            lastPlaybackSeconds = 0
            hasClearedResumeOnCompletion = false
            player.position = Float(target)
            syncState()
        }
    }

    var isPausedIntent: Bool { isPausedByUser }

    /// Reflects active user play intent during initial buffering so re-selected tracks
    /// do not render a misleading "Play" icon while opening.
    var showsPauseControl: Bool {
        !isPausedByUser && !didRequestStop && errorMessage == nil && (isPlaying || isBuffering)
    }

    func seekToLyric(at seconds: Double) -> Bool {
        let duration = durationSeconds
        guard (isSeekable || supportsServerTimeOffsetSeek), duration.isFinite, duration > 0,
              seconds.isFinite, seconds >= 0, seconds <= duration else { return false }
        performSeek(toSeconds: seconds, origin: "lyric")
        return true
    }

    func restartTrack() -> Bool {
        guard isSeekable || supportsServerTimeOffsetSeek else { return false }
        performSeek(toSeconds: 0, origin: "restart")
        return true
    }

    func jump(by seconds: Double) {
        let duration = durationSeconds
        guard (player.isSeekable || supportsServerTimeOffsetSeek), duration > 0 else { return }
        let target = min(max(currentSeconds + seconds, 0), duration)
        performSeek(toSeconds: target, origin: seconds >= 0 ? "jumpForward" : "jumpBackward")
    }

    private func performSeek(toSeconds seconds: Double, origin: String) {
        guard !didRequestStop else { return }
        let duration = durationSeconds
        let clampedSeconds = duration > 0 ? min(max(seconds, 0), duration) : max(seconds, 0)
        let holdDuration = AudioSeekCoordinator.recommendedHoldDuration(
            isLocalFile: activeStreamURL.isFileURL,
            isPrivateNetwork: request.isPrivateNetworkRoute
        )
        let serverConfirmedByteRange = httpProbeSummary?.statusCode == 206
        let canReloadTranscode = supportsServerTimeOffsetSeek
            && (!player.isSeekable || !serverConfirmedByteRange || clampedSeconds < streamBaseOffsetSeconds)
        if canReloadTranscode {
            let maxOffset = duration > 1 ? Int(duration.rounded(.down)) - 1 : 0
            let offsetSeconds = min(max(Int(clampedSeconds.rounded(.down)), 0), max(0, maxOffset))
            guard let offsetURL = request.audioTranscodeSeekURL?(offsetSeconds) else { return }
            let targetDisplaySeconds = Double(offsetSeconds)
            _ = seekCoordinator.beginSeek(
                targetSeconds: targetDisplaySeconds,
                origin: origin,
                holdDuration: max(holdDuration, 3.0)
            )
            pendingOpeningSeekSeconds = nil
            isReloadingTranscodeOffset = true
            pendingTranscodePauseRestore = isPausedByUser
            streamBaseOffsetSeconds = targetDisplaySeconds
            activeStreamURL = offsetURL
            lastPlaybackSeconds = targetDisplaySeconds
            lastClockSeconds = targetDisplaySeconds
            hasClearedResumeOnCompletion = false
            pausedSeekSeconds = isPausedByUser ? targetDisplaySeconds : nil
            player.stop()
            player.media = makeMedia(url: offsetURL)
            player.play()
            player.rate = Float(playbackRate)
            if duration > 0 {
                hasConfirmedResumeTimeline = true
                saveResumeProgress(position: targetDisplaySeconds, duration: duration, force: true)
            }
            elapsedSeconds = targetDisplaySeconds
            position = duration > 0 ? min(max(targetDisplaySeconds / duration, 0), 1) : 0
            currentTimeText = Self.timeText(targetDisplaySeconds)
            durationText = duration > 0 ? Self.timeText(duration) : "--:--"
            request.playbackTracker?.progressed(positionSeconds: targetDisplaySeconds, isPaused: isPausedByUser)
            updateNowPlaying(force: true)
            return
        }
        guard player.isSeekable else {
            if duration > 0 && (player.state == .opening || player.state == .buffering) {
                pendingOpeningSeekSeconds = clampedSeconds
                _ = seekCoordinator.beginSeek(
                    targetSeconds: clampedSeconds,
                    origin: origin,
                    holdDuration: holdDuration
                )
                elapsedSeconds = clampedSeconds
                position = min(max(clampedSeconds / duration, 0), 1)
                currentTimeText = Self.timeText(clampedSeconds)
                updateNowPlaying(force: true)
            }
            return
        }
        pendingOpeningSeekSeconds = nil
        _ = seekCoordinator.beginSeek(
            targetSeconds: clampedSeconds,
            origin: origin,
            holdDuration: holdDuration
        )
        lastPlaybackSeconds = clampedSeconds
        hasClearedResumeOnCompletion = false
        if isPausedByUser { pausedSeekSeconds = clampedSeconds }
        let engineTargetSeconds = max(0, clampedSeconds - streamBaseOffsetSeconds)
        let targetMs = (engineTargetSeconds * 1_000).rounded()
        if duration > 0, targetMs <= Double(Int32.max) {
            player.time = VLCTime(int: Int32(max(0, targetMs)))
        } else if duration > 0 {
            player.position = Float(min(max(clampedSeconds / duration, 0), 1))
        }
        if duration > 0 {
            hasConfirmedResumeTimeline = true
            saveResumeProgress(position: clampedSeconds, duration: duration, force: true)
        }
        if isPausedByUser {
            syncState()
        } else {
            elapsedSeconds = clampedSeconds
            position = duration > 0 ? min(max(clampedSeconds / duration, 0), 1) : max(Double(player.position), 0)
            currentTimeText = Self.timeText(clampedSeconds)
            durationText = duration > 0 ? Self.timeText(duration) : "--:--"
            request.playbackTracker?.progressed(positionSeconds: clampedSeconds, isPaused: false)
        }
        updateNowPlaying(force: true)
    }

    func mediaPlayerStateChanged(_ notification: Notification) {
        if !didLogStartupStateReady && (player.state == .playing || player.state == .paused || player.state == .buffering) {
            didLogStartupStateReady = true
            let elapsedMs = Int((DispatchTime.now().uptimeNanoseconds - startupRequestedUptimeNs) / 1_000_000)
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_ready",
                details: [
                    "generation": "\(playbackGeneration)",
                    "engine": "MobileVLCKitAudio",
                    "stateEnum": "\(player.state.rawValue)",
                    "sinceInitMs": "\(elapsedMs)",
                    "format": formatLabel
                ]
            )
        }
        if request.audioStationMetadata != nil {
            AudioStationPlaybackDiagnostics.record("vlc-stream", endpoint: request.url,
                result: "generation=\(playbackGeneration) event=state enum=\(player.state.rawValue)", track: request.id)
        }
        let state = player.state
        if isReloadingTranscodeOffset && (state == .playing || state == .paused || state == .error) {
            isReloadingTranscodeOffset = false
        }
        if isReopeningForRouteChange && (state == .playing || state == .paused || state == .error) {
            isReopeningForRouteChange = false
        }
        syncState()
        guard !didRequestStop, !didSignalEnd, !isPausedByUser, !isReloadingTranscodeOffset, !isReopeningForRouteChange, errorMessage == nil else { return }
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
        if let pausedSeekSeconds { return pausedSeekSeconds }
        if let optimistic = seekCoordinator.optimisticSeconds { return optimistic }
        return streamBaseOffsetSeconds + max(Double(player.time.intValue) / 1_000, 0)
    }

    private var rawEngineSeconds: Double {
        pausedSeekSeconds ?? (streamBaseOffsetSeconds + max(Double(player.time.intValue) / 1_000, 0))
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
        if player.isPlaying { outputDiagnostics.observeWhilePlaying() }
        let state = player.state
        let duration = durationSeconds
        if lyricsDuration == nil, duration.isFinite, (0.5...3_600).contains(duration) {
            lyricsDuration = duration
        }
        let resolved = seekCoordinator.resolveClock(engineClock: rawEngineSeconds)
        if let settled = resolved.settled {
            lastSeekLatencyMs = settled.latencyMs
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.audio_seek_settled",
                details: [
                    "origin": settled.origin,
                    "latencyMs": "\(settled.latencyMs)",
                    "clockMetric": "vlcClockSettleOnly",
                    "audioOutputLatencyMeasured": "no",
                    "targetSeconds": String(format: "%.2f", settled.targetSeconds),
                    "clockSeconds": String(format: "%.2f", settled.settledClockSeconds),
                    "format": formatLabel,
                    "cacheMs": "\(audioCachingMs)"
                ]
            )
            if request.audioStationMetadata != nil {
                AudioStationPlaybackDiagnostics.record(
                    "seek-settled",
                    endpoint: request.url,
                    result: "origin=\(settled.origin) latencyMs=\(settled.latencyMs) format=\(formatLabel)",
                    track: request.id
                )
            }
        }
        let current = resolved.displaySeconds
        if duration.isFinite, duration > 0, knownPlaybackDuration != duration {
            knownPlaybackDuration = duration
            DispatchQueue.main.async { [weak self] in self?.onDurationChanged?(duration) }
        }
        if current > 0, player.isPlaying {
            lastPlaybackSeconds = current
            if !didReportDecodedStreamSpec {
                didReportDecodedStreamSpec = true
                recordDecodedStreamTelemetry()
            }
            if !didReportStationFirstClock {
                didReportStationFirstClock = true
                if !didLogStartupFirstClock {
                    didLogStartupFirstClock = true
                    let firstClockMs = Int((DispatchTime.now().uptimeNanoseconds - startupRequestedUptimeNs) / 1_000_000)
                    DiagnosticLogStore.shared.record(
                        .info,
                        categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.media.audio_first_clock",
                        details: [
                            "generation": "\(playbackGeneration)",
                            "engine": "MobileVLCKitAudio",
                            "sinceInitMs": "\(firstClockMs)",
                            "format": formatLabel,
                            "speakerAudio": "manualRecordingRequired"
                        ]
                    )
                }
                traceStationBookmark("generation=\(playbackGeneration) event=first-clock seconds=\(current) seekable=\(player.isSeekable) submitted=\(didApplyInitialPosition)")
                onFirstPlaybackClock?()
            }
        }
        elapsedSeconds = current
        if !didApplyInitialPosition,
           player.isSeekable,
           player.isPlaying,
           let initialPosition = request.initialPosition,
           initialPosition > 0 {
            didApplyInitialPosition = true
            initialSeekAppliedAt = Date()
            player.position = Float(initialPosition)
            traceStationBookmark("event=seek-submitted target=\(initialPosition * duration) preceding-clock=\(current)")
        }
        if !hasConfirmedResumeTimeline, duration > 0 {
            if pausedSeekSeconds != nil {
                hasConfirmedResumeTimeline = true
            } else if let initial = request.initialPosition, initial > 0 {
                let targetSeconds = initial * duration
                if didApplyInitialPosition, let appliedAt = initialSeekAppliedAt {
                    let reached = request.audioStationMetadata != nil
                        ? AudioStationPlaybackDiagnostics.confirmsBookmark(clock: current, target: targetSeconds)
                        : current > 0 && abs(current - targetSeconds) <= 5
                    let legacyElapsed = request.audioStationMetadata == nil && Date().timeIntervalSince(appliedAt) >= 1.5
                    if reached || legacyElapsed {
                        hasConfirmedResumeTimeline = true
                        traceStationBookmark("event=seek-confirmed seconds=\(current) target=\(targetSeconds)")
                    }
                }
            } else if player.isPlaying || current > 0 || lastPlaybackSeconds > 0 {
                hasConfirmedResumeTimeline = true
            }
        }
        if let queuedSeek = pendingOpeningSeekSeconds, player.isSeekable {
            pendingOpeningSeekSeconds = nil
            performSeek(toSeconds: queuedSeek, origin: "openingQueued")
            return
        }
        if pendingOpeningSeekSeconds != nil, state == .playing || state == .error || state == .ended {
            pendingOpeningSeekSeconds = nil
        }
        if pendingTranscodePauseRestore, (player.isPlaying || current > streamBaseOffsetSeconds + 0.05) {
            pendingTranscodePauseRestore = false
            isReloadingTranscodeOffset = false
            player.pause()
        }
        if isPausedByUser && player.isPlaying {
            player.pause()
        }
        isPlaying = player.isPlaying && !isPausedByUser
        isSeekable = (player.isSeekable || supportsServerTimeOffsetSeek) && duration > 0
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
                .sink { [weak self] notification in
                    guard let self, !self.didRequestStop, !self.hasClearedResumeOnCompletion else { return }
                    let liveSeconds = self.pausedSeekSeconds
                        ?? max(Double(self.player.time.intValue) / 1_000, self.lastPlaybackSeconds)
                    self.saveResumeProgress(position: liveSeconds, duration: self.durationSeconds, force: true)
                    if notification.name == UIApplication.didEnterBackgroundNotification {
                        DiagnosticLogStore.shared.record(
                            .info,
                            categoryKey: "diagnostics.category.media",
                            messageKey: "diagnostics.media.audio_session_lifecycle",
                            details: [
                                "generation": "\(self.playbackGeneration)",
                                "event": "didEnterBackground",
                                "wantsPlayback": "\(!self.isPausedByUser)",
                                "isPlaying": "\(self.isPlaying)",
                                "positionSeconds": String(format: "%.2f", liveSeconds),
                                "routes": AudioSessionRoutingPolicy.portTypes(from: AVAudioSession.sharedInstance().currentRoute),
                                "speakerAudio": "manualRecordingRequired"
                            ]
                        )
                    }
                }
                .store(in: &resumeSubscriptions)
        }

        NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                self?.handleAudioRouteChange(notification)
            }
            .store(in: &resumeSubscriptions)

        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                self?.handleAudioInterruption(notification)
            }
            .store(in: &resumeSubscriptions)
    }

    private func handleAudioRouteChange(_ notification: Notification) {
        guard !didRequestStop else { return }
        let reasonRaw = (notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt) ?? 0
        let previousRoute = notification.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription
        let notificationPreviousPorts = AudioSessionRoutingPolicy.portTypes(from: previousRoute)
        let toPorts = AudioSessionRoutingPolicy.portTypes(from: AVAudioSession.sharedInstance().currentRoute)
        let routeSnapshot = routeTracker.recordTransition(
            notificationPreviousRoutes: notificationPreviousPorts,
            currentRoutes: toPorts
        )
        let wantsPlayback = !isPausedByUser && (player.isPlaying || isPlaying || isBuffering)
        let action = AudioSessionRoutingPolicy.routeChangeDecision(
            reasonRaw: reasonRaw,
            wantsPlayback: wantsPlayback,
            isStopped: didRequestStop
        )
        if action == .pauseOnDeviceDisconnect {
            setPaused(true)
        }
        let previousHasAirPlay = previousRoute?.outputs.contains { $0.portType == .airPlay } == true
            || routeSnapshot.lastObservedRoutes.contains(AVAudioSession.Port.airPlay.rawValue)
        let currentHasAirPlay = AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .airPlay }
        let shouldReopenForAirPlay = wantsPlayback
            && action != .pauseOnDeviceDisconnect
            && previousHasAirPlay != currentHasAirPlay
            && Date().timeIntervalSince(lastAirPlayReopenAt) >= 2.0
        if shouldReopenForAirPlay {
            scheduleAirPlayReopen(fromRoutes: routeSnapshot.lastObservedRoutes, toRoutes: routeSnapshot.currentRoutes)
        }
        outputDiagnostics.routeChanged(previous: previousRoute, reason: reasonRaw)
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.audio_route_change",
            details: [
                "generation": "\(playbackGeneration)",
                "reason": AudioSessionRoutingPolicy.reasonLabel(for: reasonRaw),
                "fromRoutes": routeSnapshot.notificationPreviousRoutes,
                "notificationPreviousRoutes": routeSnapshot.notificationPreviousRoutes,
                "lastObservedRoutes": routeSnapshot.lastObservedRoutes,
                "previousRoutePresent": "\(previousRoute != nil)",
                "toRoutes": routeSnapshot.currentRoutes,
                "action": shouldReopenForAirPlay ? "reopenOnAirPlayTransition" : action.rawValue,
                "wantsPlayback": "\(!isPausedByUser)",
                "isPlaying": "\(isPlaying)",
                "positionSeconds": String(format: "%.2f", currentSeconds),
                "speakerAudio": "manualRecordingRequired"
            ]
        )
    }

    private func scheduleAirPlayReopen(fromRoutes: String, toRoutes: String) {
        airPlayReopenWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  !self.didRequestStop,
                  !self.isPausedByUser,
                  self.errorMessage == nil else { return }
            self.reopenOutputForAirPlayRouteChange(fromRoutes: fromRoutes, toRoutes: toRoutes)
        }
        airPlayReopenWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: workItem)
    }

    private func reopenOutputForAirPlayRouteChange(fromRoutes: String, toRoutes: String) {
        lastAirPlayReopenAt = Date()
        let resumeSeconds = currentSeconds
        let duration = durationSeconds
        isReopeningForRouteChange = true
        if duration > 0, resumeSeconds > 0.5, resumeSeconds >= streamBaseOffsetSeconds {
            pendingOpeningSeekSeconds = resumeSeconds
        } else {
            pendingOpeningSeekSeconds = nil
        }
        player.stop()
        player.media = makeMedia(url: activeStreamURL)
        configureAudioSession(phase: "airPlayReopen")
        player.play()
        player.rate = Float(playbackRate)
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.audio_route_change",
            details: [
                "generation": "\(playbackGeneration)",
                "reason": "airPlayOutputReopen",
                "fromRoutes": fromRoutes,
                "toRoutes": toRoutes,
                "action": "reopenCompleted",
                "resumeSeconds": String(format: "%.2f", resumeSeconds),
                "cacheMs": "\(audioCachingMs)",
                "speakerAudio": "manualRecordingRequired"
            ]
        )
    }

    private func handleAudioInterruption(_ notification: Notification) {
        guard !didRequestStop,
              let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        switch type {
        case .began:
            let wasPlaying = !isPausedByUser && !pausedBySleepTimer && (player.isPlaying || isPlaying || isBuffering)
            interruptedWhilePlaying = wasPlaying
            if wasPlaying {
                player.pause()
                syncState()
                updateNowPlaying(force: true)
            }
            let action: AudioInterruptionAction = wasPlaying ? .pausedOnBegan : .keptPausedOnBegan
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.audio_interruption",
                details: [
                    "generation": "\(playbackGeneration)",
                    "phase": "began",
                    "wasPlaying": "\(wasPlaying)",
                    "action": action.rawValue,
                    "positionSeconds": String(format: "%.2f", currentSeconds),
                    "speakerAudio": "manualRecordingRequired"
                ]
            )
        case .ended:
            let optionsRaw = (notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt) ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
            let shouldResume = AudioSessionRoutingPolicy.shouldResumeAfterInterruption(
                wasPlayingBeforeInterruption: interruptedWhilePlaying,
                isStopped: didRequestStop,
                pausedBySleepTimer: pausedBySleepTimer,
                isPausedByUser: isPausedByUser,
                shouldResumeOption: options.contains(.shouldResume)
            )
            interruptedWhilePlaying = false
            if shouldResume {
                setPaused(false)
            }
            let action: AudioInterruptionAction = shouldResume ? .resumedOnEnded : .keptPausedOnEnded
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.audio_interruption",
                details: [
                    "generation": "\(playbackGeneration)",
                    "phase": "ended",
                    "shouldResumeOption": "\(options.contains(.shouldResume))",
                    "action": action.rawValue,
                    "positionSeconds": String(format: "%.2f", currentSeconds),
                    "speakerAudio": "manualRecordingRequired"
                ]
            )
        @unknown default:
            break
        }
    }

    private func recordDecodedStreamTelemetry() {
        let tracks = (player.media?.tracksInformation as? [[AnyHashable: Any]]) ?? []
        let audioTrack = tracks.first {
            ($0[VLCMediaTracksInformationType] as? String) == VLCMediaTracksInformationTypeAudio
        }
        let snapshot = audioTrack.map { track in
            AudioDecodedTrackSnapshot(
                codecFourCC: (track[VLCMediaTracksInformationCodec] as? NSNumber)?.uint32Value,
                sampleRateHz: (track[VLCMediaTracksInformationAudioRate] as? NSNumber)?.intValue,
                channels: (track[VLCMediaTracksInformationAudioChannelsNumber] as? NSNumber)?.intValue,
                bitrateBps: (track[VLCMediaTracksInformationBitrate] as? NSNumber)?.intValue
            )
        }
        decodedTrackSnapshot = snapshot
        let networkKind = PlaybackNetworkObserver.shared.connectionKind()
        let requested = AudioStreamSpecTelemetry.requestedDetails(
            for: request,
            networkKind: networkKind,
            cacheMs: audioCachingMs
        )
        let decoded = AudioStreamSpecTelemetry.decodedDetails(from: snapshot)
        var details = requested.merging(decoded) { _, new in new }
        details["generation"] = "\(playbackGeneration)"
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.audio_stream_decoded",
            details: details
        )
        if request.audioStationMetadata != nil {
            AudioStationPlaybackDiagnostics.record(
                "decoded-spec",
                endpoint: request.url,
                result: "requestedExt=\(requested["requestedExtension"] ?? "-") policyKbps=\(requested["requestedPolicyBitrateKbps"] ?? "-") codec=\(decoded["decodedCodec"] ?? "unknown") rateHz=\(decoded["decodedSampleRateHz"] ?? "unknown") channels=\(decoded["decodedChannels"] ?? "unknown") decodedBitrateBps=\(decoded["decodedBitrateBps"] ?? "unknown") bitrateSource=\(decoded["bitrateSource"] ?? "unavailableInDecoder")",
                track: request.id
            )
        }
    }

    private func traceStationBookmark(_ result: String) {
        guard request.audioStationMetadata != nil else { return }
        AudioStationPlaybackDiagnostics.recordBookmark(endpoint: request.networkOriginURL, key: request.localResumeKey,
            result: result, track: request.id)
    }

    private func saveResumeProgress(position: Double, duration: Double, force: Bool = false) {
        guard (request.source != .directURL || request.networkSource != nil),
              let key = request.localResumeKey,
              hasConfirmedResumeTimeline || hasClearedResumeOnCompletion,
              duration.isFinite, duration > 0, position.isFinite, position >= 0 else {
            if force {
                traceStationBookmark("event=write-skipped key-present=\(request.localResumeKey != nil) timeline-confirmed=\(hasConfirmedResumeTimeline) seekable=\(player.isSeekable) seconds=\(position)")
            }
            return
        }
        if !force && Date().timeIntervalSince(lastResumeSaveAt) < 2 { return }
        lastResumeSaveAt = Date()
        let observe = force && request.audioStationMetadata != nil
        let save = resumeStore.save(
            key: key,
            position: position,
            duration: duration,
            audioTrackID: nil,
            subtitleTrackID: nil,
            subtitlesDisabled: false,
            observeMemory: observe
        )
        if observe {
            traceStationBookmark("event=write status=\(save.status.rawValue) readback=\(save.memoryReadbackMatches == true) seconds=\(resumeStore.entry(for: key)?.positionSeconds ?? 0)")
        }
    }

    private func scheduleStartupPlayRetry() {
        startupWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  !self.didRequestStop,
                  !self.isPausedByUser,
                  self.errorMessage == nil,
                  !self.didReissueStartupPlay,
                  !self.player.isPlaying else {
                return
            }
            self.didReissueStartupPlay = true
            self.configureAudioSession(phase: "startupRetry")
            self.player.play()
            self.player.rate = Float(self.playbackRate)
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_state",
                details: [
                    "generation": "\(self.playbackGeneration)",
                    "engine": "MobileVLCKitAudio",
                    "state": "startupPlayReissued",
                    "reason": "audioBufferingWithoutClock"
                ]
            )
        }
        startupWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: workItem)
    }

    private func configureAudioSession(phase: String) {
        let session = AVAudioSession.sharedInstance()
        outputDiagnostics.configure(phase)
        routeTracker.seedIfUnobserved(AudioSessionRoutingPolicy.portTypes(from: session.currentRoute))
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

    private func updateNowPlaying(claim: Bool = false, force: Bool = false) {
        let now = Date()
        if !claim && !force && now.timeIntervalSince(lastNowPlayingUpdateAt) < 1.0 {
            return
        }
        lastNowPlayingUpdateAt = now
        var info = nowPlayingMetadata
        info[MPNowPlayingInfoPropertyMediaType] = MPNowPlayingInfoMediaType.audio.rawValue
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentSeconds
        info[MPNowPlayingInfoPropertyPlaybackRate] = player.isPlaying ? playbackRate : 0
        if durationSeconds > 0 { info[MPMediaItemPropertyPlaybackDuration] = durationSeconds }
        if claim { PlayerNowPlaying.set(info, owner: request.id) }
        else { PlayerNowPlaying.update(info, owner: request.id) }
    }

    static func timeText(_ seconds: Double) -> String {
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
    @Published private(set) var lastSeekLatencyMs: Int?
    @Published private(set) var decodedTrackSnapshot: AudioDecodedTrackSnapshot?
    @Published private(set) var httpProbeSummary: AudioHTTPProbeSummary?
    func setPlaybackRate(_ rate: Double) {}
    let formatLabel = "Audio"
    fileprivate func waitForLyricsDuration() async -> Double? { nil }
    var onPlaybackEnded: (() -> Void)?
    var onDurationChanged: ((Double) -> Void)?
    var onFirstPlaybackClock: (() -> Void)?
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
    static func timeText(_ seconds: Double) -> String { "00:00" }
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

#if DEBUG
@MainActor struct OfflineAudioNowPlayingScene: View {
    @State private var folder: FolderPlaybackSession?
    @State private var fixtureDirectory: URL?
    @State private var failed = false
    @State private var minimized = false

    var body: some View {
        Group {
            if let folder {
                if minimized {
                    Button("展开隔离播放器") { minimized = false }
                        .accessibilityIdentifier("audio.offline.expand")
                } else {
                    FolderPlaybackPresentation(playback: folder, close: { minimized = true }, minimizeVideo: { _ in },
                                               minimizeAudio: { minimized = true }, restore: { completion in completion(false) },
                                               playbackScene: { nil })
                }
            } else if failed { Text("隔离音频无法载入") }
            else { ProgressView() }
        }
        .task {
            guard folder == nil else { return }
            do { try start() } catch { failed = true }
        }
        .onDisappear {
            folder?.stop()
            if let fixtureDirectory { try? FileManager.default.removeItem(at: fixtureDirectory) }
        }
    }

    private func start() throws {
        let arguments = ProcessInfo.processInfo.arguments
        let single = arguments.contains("--audio-single")
        let yequ = arguments.contains("--audio-yequ")
        let folderURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        fixtureDirectory = folderURL
        let wav = folderURL.appendingPathComponent("sample.wav")
        let lyrics = folderURL.appendingPathComponent("sample.lrc")
        let art = folderURL.appendingPathComponent("cover.png")
        let size = yequ ? CGSize(width: 800, height: 800) : CGSize(width: 320, height: 320)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let coverImage = UIGraphicsImageRenderer(size: size, format: format).image { painter in
            let cg = painter.cgContext
            if yequ {
                let colors = [
                    UIColor(red: 0.45, green: 0.22, blue: 0.15, alpha: 1).cgColor,
                    UIColor(red: 0.18, green: 0.16, blue: 0.24, alpha: 1).cgColor,
                    UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1).cgColor
                ] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1])!
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
                let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
                    UIColor(red: 0.98, green: 0.72, blue: 0.36, alpha: 0.65).cgColor,
                    UIColor.clear.cgColor
                ] as CFArray, locations: [0, 1])!
                let center = CGPoint(x: size.width * 0.50, y: size.height * 0.36)
                cg.drawRadialGradient(glow, startCenter: center, startRadius: 4, endCenter: center, endRadius: size.width * 0.46, options: [])
                UIColor(white: 0.06, alpha: 0.85).setFill()
                let headR = size.width * 0.11
                cg.fillEllipse(in: CGRect(x: size.width * 0.50 - headR, y: size.height * 0.18, width: headR * 2, height: headR * 2))
                cg.fill(CGRect(x: size.width * 0.34, y: size.height * 0.42, width: size.width * 0.32, height: size.height * 0.34))
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 40, weight: .bold),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.92)
                ]
                let tag = NSString(string: "十一月的肖邦")
                let tagSize = tag.size(withAttributes: attrs)
                tag.draw(at: CGPoint(x: (size.width - tagSize.width) / 2, y: size.height * 0.80), withAttributes: attrs)
            } else {
                UIColor(red: 0.19, green: 0.37, blue: 0.73, alpha: 1).setFill()
                painter.fill(CGRect(origin: .zero, size: size))
                UIColor(red: 0.34, green: 0.84, blue: 0.77, alpha: 1).setFill()
                cg.fillEllipse(in: CGRect(x: 30, y: 35, width: 215, height: 215))
            }
        }
        if let png = coverImage.pngData() {
            try png.write(to: art)
        }
        let yequCGArtwork = yequ ? coverImage.cgImage.map {
            AudioStationPlayedArtwork(image: $0, originalWidth: Int(size.width), originalHeight: Int(size.height))
        } : nil
        if yequ {
            let text = """
            [00:01.00]一群嗜血的蚂蚁 被腐肉所吸引
            [00:08.00]我面无表情 看孤独的风景
            [00:15.00]失去你 爱恨开始分明
            [00:22.00]失去你 还有什么事好关心
            [00:29.00]当鸽子不再象征和平
            [00:36.00]我终于被提醒 广场上喂食的是秃鹰
            [00:43.00]为你弹奏萧邦的夜曲
            [00:50.00]纪念我死去的爱情
            """
            try Data(text.utf8).write(to: lyrics)
        } else if !single {
            try Data("[00:01.00]合成第一句\n[00:18.00]合成第二句\n[00:35.00]合成第三句".utf8).write(to: lyrics)
        }
        if !arguments.contains("--audio-unseekable") { try Self.audio().write(to: wav) }
        let yequActions: AudioPlaybackSongActions? = yequ ? AudioPlaybackSongActions(
            sourceLabel: "Audio Station",
            favoritesSyncToServer: false,
            favoriteTitle: { $0 ? "取消喜欢（本机收藏）" : "喜欢（仅本机收藏）" },
            favoriteDisclosure: AudioStationSongFavoriteCapability.localDisclosure,
            supportsPlaylists: true,
            isFavorite: { false },
            toggleFavorite: { (true, nil) },
            canEditPlaylists: { true },
            loadEditablePlaylists: { [AudioEditablePlaylistOption(id: "yequ-list", name: "夜曲精选", songCount: 12)] },
            addToPlaylist: { .added(playlistName: $0.name, trackCount: 13) }
        ) : nil
        let requests: [MediaPlaybackRequest] = if yequ {
            ["夜曲", "蓝色风暴", "发如雪", "黑色毛衣", "枫"].map { title in
                MediaPlaybackRequest(
                    url: wav,
                    title: title,
                    contentKind: .audio,
                    fileExtensionOverride: "flac",
                    audioLyricsURL: lyrics,
                    audioArtworkURL: nil,
                    audioStationMetadata: AudioStationPlaybackMetadata(
                        title: title,
                        artist: "周杰伦",
                        album: "十一月的肖邦",
                        albumArtworkURL: nil,
                        albumArtworkID: nil,
                        sourceQuality: "FLAC 44.1 kHz",
                        delivery: .directPassthrough,
                        cachedSongArtwork: { yequCGArtwork }
                    ),
                    audioSongActions: yequActions
                )
            }
        } else {
            (0..<(single ? 1 : 9)).map { index in
                MediaPlaybackRequest(url: wav, title: index == 4 ? "一首用来检查小屏幕截断和固定控制区的长标题合成曲目" : "合成曲目 \(index + 1)",
                                     contentKind: .audio, fileExtensionOverride: "wav",
                                     audioLyricsURL: single ? nil : lyrics, audioArtworkURL: single ? nil : art)
            }
        }
        let start = (single || yequ) ? 0 : 4
        let session = FolderPlaybackSession(queue: MediaPlaybackQueue(requests: requests, startingIndex: start),
            initial: PreparedFolderPlayback(requests[start]), prepare: { item, _ in PreparedFolderPlayback(item) })
        folder = session
        session.start()
    }

    static func silentMP3(frameCount: Int) throws -> Data {
        // Reconstruct 320 kbps silent MPEG frames from libmp3lame with Xing and ID3 disabled.
        // Store the two frame headers and reconstruct the repeated encoder padding.
        func silentFrame(header: String, count: Int, encoderOffset: Int) throws -> Data {
            guard let prefix = Data(base64Encoded: header) else { throw CocoaError(.fileReadCorruptFile) }
            let encoder = Data("LAME4.0".utf8)
            var bytes = Data(repeating: 0x55, count: count)
            bytes.replaceSubrange(0..<prefix.count, with: prefix)
            bytes.replaceSubrange(encoderOffset..<(encoderOffset + encoder.count), with: encoder)
            return bytes
        }
        let first = try silentFrame(header: "//vgZAAP8AAAaQAAAAgAAA0gAAABAAABpAAAACAAADSAAAAETEFNRTQuMFVVVQ==", count: 1044, encoderOffset: 533)
        let padded = try silentFrame(header: "//viZAAP8AAAaQAAAAgAAA0gAAABAAABpAAAACAAADSAAAAETEFNRTQuMFVVVQ==", count: 1045, encoderOffset: 534)
        var fixture = first
        for _ in 1..<frameCount { fixture.append(padded) }
        return fixture
    }

    static func playedArtworkMP3() throws -> Data {
        let size = CGSize(width: 160, height: 100)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let cover = UIGraphicsImageRenderer(size: size, format: format).pngData { painter in
            UIColor(red: 0.08, green: 0.19, blue: 0.94, alpha: 1).setFill()
            painter.fill(CGRect(origin: .zero, size: size))
        }
        func integer(_ size: Int, bits: Int) -> [UInt8] {
            (0..<4).reversed().map { UInt8((size >> ($0 * bits)) & ((1 << bits) - 1)) }
        }
        var picture = Data([3])
        picture.append(Data("image/png\0".utf8))
        picture.append(contentsOf: [3, 0])
        picture.append(cover)
        var frame = Data("APIC".utf8)
        frame.append(contentsOf: integer(picture.count, bits: 8))
        frame.append(contentsOf: [0, 0])
        frame.append(picture)
        var tags = Data("ID3".utf8)
        tags.append(contentsOf: [3, 0, 0])
        tags.append(contentsOf: integer(frame.count, bits: 7))
        tags.append(frame)
        tags.append(try silentMP3(frameCount: 1_800))
        return tags
    }

    static func audio() -> Data {
        func bytes<T: FixedWidthInteger>(_ number: T) -> Data {
            var little = number.littleEndian
            return withUnsafeBytes(of: &little) { Data($0) }
        }
        let sampleRate: UInt32 = 8_000, count = 90 * sampleRate * 2
        var data = Data("RIFF".utf8)
        data.append(bytes(count + 36)); data.append(Data("WAVEfmt ".utf8)); data.append(bytes(UInt32(16)))
        data.append(bytes(UInt16(1))); data.append(bytes(UInt16(1))); data.append(bytes(sampleRate)); data.append(bytes(sampleRate * 2))
        data.append(bytes(UInt16(2))); data.append(bytes(UInt16(16))); data.append(Data("data".utf8))
        data.append(bytes(count)); data.append(Data(count: Int(count)))
        return data
    }
}
#endif
