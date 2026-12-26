import SwiftUI
import AVFoundation
import AVKit
import Combine
import MediaPlayer
import NetworkMedia
#if canImport(KSPlayer)
import KSPlayer
#endif

struct GreenfieldPlaybackLaunchRequest: Identifiable {
    let id: UUID
    let intent: PlaybackIntent
    let orientationMode: PlayerOrientationMode
    let playbackTraceID: String?
    let fileExtensionHint: String?
    let mimeHint: String?
    let certificatePolicy: PlaybackCertificatePolicy
    let alternateRoutes: [PlaybackRoute]
    let byteLength: Int64?
    let duration: TimeInterval?
    let estimatedBitrate: Int?
    let tracks: TrackCatalog
    let subtitles: SubtitlePlan?
    let mediaRequest: MediaPlaybackRequest?
    let proxyRouteLease: PlaybackProxyRouteLease?

    init(
        id: UUID = UUID(),
        intent: PlaybackIntent,
        orientationMode: PlayerOrientationMode = .landscape,
        playbackTraceID: String? = nil,
        fileExtensionHint: String? = nil,
        mimeHint: String? = nil,
        certificatePolicy: PlaybackCertificatePolicy = .systemTrust,
        alternateRoutes: [PlaybackRoute] = [],
        byteLength: Int64? = nil,
        duration: TimeInterval? = nil,
        estimatedBitrate: Int? = nil,
        tracks: TrackCatalog = TrackCatalog(),
        subtitles: SubtitlePlan? = nil,
        mediaRequest: MediaPlaybackRequest? = nil,
        proxyRouteLease: PlaybackProxyRouteLease? = nil
    ) {
        self.id = id
        self.intent = intent
        self.orientationMode = orientationMode
        self.playbackTraceID = playbackTraceID?.isEmpty == false ? playbackTraceID : nil
        self.fileExtensionHint = fileExtensionHint
        self.mimeHint = mimeHint
        self.certificatePolicy = certificatePolicy
        self.alternateRoutes = alternateRoutes
        self.byteLength = byteLength
        self.duration = duration
        self.estimatedBitrate = estimatedBitrate
        self.tracks = tracks
        self.subtitles = subtitles
        self.mediaRequest = mediaRequest
        self.proxyRouteLease = proxyRouteLease
    }
}

struct GreenfieldKSPlayerRuntimeSnapshot {
    let playbackState: String
    let loadState: String
    let isReadyToPlay: Bool
    let isPlaying: Bool
    let isSeekable: Bool
    let currentSeconds: TimeInterval
    let durationSeconds: TimeInterval
    let playableSeconds: TimeInterval
    let bytesRead: Int64?
    let audioBitrate: Int?
    let videoBitrate: Int?
    let displayFPS: Double?

    var diagnostics: [String: String] {
        var metrics = [
            "ksPlaybackState": playbackState,
            "ksLoadState": loadState,
            "ksReady": isReadyToPlay ? "yes" : "no",
            "ksPlaying": isPlaying ? "yes" : "no",
            "ksSeekable": isSeekable ? "yes" : "no",
            "ksCurrentSeconds": Self.format(currentSeconds),
            "ksDurationSeconds": Self.format(durationSeconds),
            "ksPlayableSeconds": Self.format(playableSeconds)
        ]
        if let bytesRead {
            metrics["ksBytesRead"] = "\(bytesRead)"
        }
        if let audioBitrate {
            metrics["ksAudioBitrate"] = "\(audioBitrate)"
        }
        if let videoBitrate {
            metrics["ksVideoBitrate"] = "\(videoBitrate)"
        }
        if let displayFPS {
            metrics["ksDisplayFPS"] = Self.format(displayFPS)
        }
        return metrics
    }

    private static func format(_ value: TimeInterval) -> String {
        guard value.isFinite else { return "-" }
        return String(format: "%.3f", value)
    }
}

struct GreenfieldVideoPlayerView: View {
    @State private var request: GreenfieldPlaybackLaunchRequest
    private let closePresentation: (() -> Void)?
    private let minimizePresentation: ((@escaping () -> Void) -> Void)?
    private let restorePresentation: ((@escaping (Bool) -> Void) -> Void)?
    private let playbackScene: () -> UIWindowScene?
    private let folderPlayback: FolderPlaybackSession?
    private let folderItemID: UUID?
    private let openQueue: (() -> Void)?
    init(request: GreenfieldPlaybackLaunchRequest,
         closePresentation: (() -> Void)? = nil,
         minimizePresentation: ((@escaping () -> Void) -> Void)? = nil,
         restorePresentation: ((@escaping (Bool) -> Void) -> Void)? = nil,
         playbackScene: @escaping () -> UIWindowScene? = { nil },
         folderPlayback: FolderPlaybackSession? = nil,
         openQueue: (() -> Void)? = nil) {
        self.folderPlayback = folderPlayback
        self.openQueue = openQueue
        self.folderItemID = request.mediaRequest?.id
        self.closePresentation = closePresentation
        self.minimizePresentation = minimizePresentation
        self.restorePresentation = restorePresentation
        self.playbackScene = playbackScene
        _request = State(initialValue: request)
    }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var subtitleAppearance = PlaybackSubtitleAppearanceStore.shared
    @State private var lastLocalProgressSave = Date.distantPast
    @StateObject private var model = GreenfieldVideoPlayerModel()
    @StateObject private var ksControls = GreenfieldPlaybackControls()
    @StateObject private var avControls = GreenfieldPlaybackControls()
    @State private var downloadStatus = PlaybackDownloadStatus()
    private var controls: GreenfieldPlaybackControls { usesKSPlayer ? ksControls : avControls }
    #if canImport(KSPlayer)
    @State private var preparedKSCoordinator: KSVideoPlayer.Coordinator?
    #endif
    @State private var replacementRequest: GreenfieldPlaybackLaunchRequest?
    @State private var didInitializeSession = false
    @State private var episodeNavigation: (requestID: UUID, navigation: MediaPlaybackEpisodeNavigation)?
    @State private var isLoadingEpisodeNavigation = false
    @State private var sourceLoadTask: Task<Void, Never>?
    @State private var sourceChanges = PlaybackSourceChangeCoordinator()
    @State private var sourceChangeOrientation: PlayerOrientationMode?
    @State private var predictiveCooldown = PlaybackPredictiveCooldownPolicy()
    @State private var publicWiFiRecoveryHold = PlaybackWeakRouteHold()
    @State private var publicWiFiRecoveryNotice: LocalizedStringKey?
    @State private var upshiftPolicy = PlaybackAdaptiveUpshiftPolicy()
    @State private var attemptedShadowOriginalRecovery = false
    @State private var sourceChangeFailed = false
    private var changingSource: Bool { sourceChanges.isChanging }
#if DEBUG
    @State private var debugCandidateRequested = false
#endif
    @State private var handoffRequest: MediaPlaybackRequest?
    private var activeRequest: GreenfieldPlaybackLaunchRequest { replacementRequest ?? request }
    private var uiRequest: MediaPlaybackRequest {
        activeRequest.mediaRequest ?? MediaPlaybackRequest(url: activeRequest.intent.directURL ?? URL(fileURLWithPath: "/"),
            title: activeRequest.intent.displayTitle, initialOrientationMode: activeRequest.orientationMode)
    }


    var presentationOrientation: PlayerOrientationMode { activeRequest.orientationMode }

    private var usesKSPlayer: Bool {
        model.renderingPlan?.enginePolicy == .ksPlayer && PlaybackEngineAvailability.ksPlayerLinked
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let plan = model.renderingPlan,
               plan.enginePolicy == .ksPlayer,
               PlaybackEngineAvailability.ksPlayerLinked {
                SharedBuiltInPlayerView(request: uiRequest, session: ksControls,
                    close: { closePlayer() },
                    useSystemPlayer: { _, _ in controls.pictureInPictureAction?() },
                    compatibilityFailed: { _ in },
                    sourceTrackChange: sourceTrackCallback,
                    sourceTrackChangeInProgress: changingSource,
                    acceptsTrackAndSeek: { !sourceChanges.isChangingItem },
                    serverSeek: serverSeekCallback,
                    qualityChange: qualityCallback,
                    previousEpisode: episodeAction(-1),
                    nextEpisode: episodeAction(1),
                    episodeNavigation: activeEpisodeNavigation,
                    playbackScene: playbackScene,
                    isLoadingEpisodeNavigation: isLoadingEpisodeNavigation,
                    episodeChangeInProgress: sourceChanges.isChangingItem,
                    selectEpisode: selectEpisodeAction,
                    folderControls: folderTransportControls,
                    downloadStatus: downloadStatus,
                    allowsLocalSubtitlePresentation: allowsLocalSubtitlePresentation(plan),
                    openExternal: { handoffRequest = uiRequest }) {
                GreenfieldKSPlayerRenderer(
                    plan: plan,
                    controls: ksControls,
                    isCurrent: { model.renderingPlan?.id == plan.id },
                    onUnsupported: model.handleKSPlayerRendererUnsupported,
                    onStateChanged: model.handleKSPlayerStateChanged,
                    onPlaybackTime: model.handleKSPlayerPlaybackTime,
                    onFinished: { error, snapshot in
                        model.handleKSPlayerFinished(error, snapshot: snapshot)
                    },
                    onBufferChanged: model.handleKSPlayerBufferChanged,
                    preparedCoordinator: preparedKSCoordinator
                )
                .id(plan.primaryRoute.id)
                }
                .id(plan.id)
            } else if let plan = model.renderingPlan {
                SharedBuiltInPlayerView(request: uiRequest, session: avControls,
                    close: { closePlayer() },
                    useSystemPlayer: { _, _ in avControls.pictureInPictureAction?() },
                    compatibilityFailed: { _ in },
                    sourceTrackChange: sourceTrackCallback,
                    sourceTrackChangeInProgress: changingSource,
                    acceptsTrackAndSeek: { !sourceChanges.isChangingItem },
                    serverSeek: serverSeekCallback,
                    qualityChange: qualityCallback,
                    previousEpisode: episodeAction(-1),
                    nextEpisode: episodeAction(1),
                    episodeNavigation: activeEpisodeNavigation,
                    playbackScene: playbackScene,
                    isLoadingEpisodeNavigation: isLoadingEpisodeNavigation,
                    episodeChangeInProgress: sourceChanges.isChangingItem,
                    selectEpisode: selectEpisodeAction,
                    folderControls: folderTransportControls,
                    downloadStatus: downloadStatus,
                    allowsLocalSubtitlePresentation: allowsLocalSubtitlePresentation(plan),
                    openExternal: { handoffRequest = uiRequest }) {
                    GreenfieldAVPlayerSurface(player: model.player, controls: avControls)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .ignoresSafeArea()
                }
                // A committed AV plan owns new track selections and overlay
                // state, just as the KS branch above. Retaining old chrome can
                // let preparation completion restore the previous plan's menu.
                .id(plan.id)
            }

            if let errorMessage = model.errorMessage {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.title2)
                    Text("player.load_failed")
                        .font(.headline)
                    Text(errorMessage)
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                    Button("action.done") {
                        closePlayer()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.accentColor)
                }
                .foregroundStyle(.white)
                .padding(22)
                // The mounted renderer may still show its loading spinner underneath.
                .background(.black, in: RoundedRectangle(cornerRadius: 12))
            } else if (model.isPreparing || (changingSource && (sourceChanges.holdsPlayback || !controls.isPlaying)))
                        && !(model.renderingPlan != nil && controls.errorMessage == nil && controls.showsLoadingIndicator) {
                // The mounted player already presents its buffering speed and
                // spinner. Source preparation must not draw a second copy.
                VStack(spacing: 10) {
                    ProgressView().tint(.white)
                    if !uiRequest.url.isFileURL {
                        PlaybackDownloadSpeed(status: downloadStatus)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.white)
                            .accessibilityIdentifier("playback.buffering.downloadSpeed")
                    }
                }
                .padding(14)
                .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 8))
                .allowsHitTesting(false)
            }


        }
#if DEBUG
        .overlay(alignment: .topLeading) {
            if PlaybackLabLaunchRequest.candidateConfiguration(environment: ProcessInfo.processInfo.environment) != nil,
               !debugCandidateRequested {
                Button("验证候选") {
                    debugCandidateRequested = true
                    controls.event("debug_candidate_lab_requested")
                    submitSourceChange(.automatic, automatic: AutomaticSourceChange(load: {
                        try? await PlaybackLabLaunchRequest.makeCandidateRequest(environment: ProcessInfo.processInfo.environment)
                    }))
                }
                .accessibilityIdentifier("playback.lab.prepareCandidate")
                .buttonStyle(.borderedProminent)
                .disabled(!controls.isReady || controls.hasPendingSeek || changingSource)
                .padding(.leading, 130)
                .padding(.top, 54)
            }
        }
#endif
        .toolbar(.hidden, for: .navigationBar)
        .navigationTitle(activeRequest.intent.displayTitle.isEmpty ? "player.title" : activeRequest.intent.displayTitle)
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
#endif
        .toolbar {
#if os(iOS)
            ToolbarItem(placement: .navigationBarLeading) {
                MediaNavigationActionButton(Text("action.done")) {
                    closePlayer()
                }
            }
#else
            ToolbarItem(placement: .cancellationAction) {
                MediaNavigationActionButton(Text("action.done")) {
                    closePlayer()
                }
            }
#endif
        }
        .overlay(alignment: .top) {
            if let publicWiFiRecoveryNotice, controls.wantsPlayback,
               !controls.isPlaying || controls.isTransportBuffering {
                Text(publicWiFiRecoveryNotice)
                    .font(.callout).foregroundStyle(.white)
                    .padding(12).background(.black.opacity(0.8), in: Capsule())
                    .padding(.top, 36).allowsHitTesting(false)
            }
        }
        .alert("jellyfin.player.prepare_failed", isPresented: $sourceChangeFailed) {
            Button("action.ok", role: .cancel) {}
        }
        .alert("player.picture_in_picture", isPresented: Binding(get: { controls.pictureInPictureUnavailable }, set: { controls.pictureInPictureUnavailable = $0 })) {
            Button("action.done", role: .cancel) {}
        } message: { Text("player.picture_in_picture_unavailable") }
        .sheet(item: $handoffRequest) { request in
            SharedPlaybackExternalPicker(request: request)
        }
        .task(id: uiRequest.id) {
            let request = uiRequest
            episodeNavigation = nil
            guard let loader = request.episodeNavigationLoader else {
                isLoadingEpisodeNavigation = false
                return
            }
            isLoadingEpisodeNavigation = true
            let navigation = await loader()
            guard request.id == uiRequest.id else { return }
            isLoadingEpisodeNavigation = false
            guard !Task.isCancelled, let navigation else { return }
            episodeNavigation = (request.id, navigation)
        }
        .task(id: model.renderingPlan?.id) {
            folderRendererAvailable()
            await downloadStatus.follow(controls, request: uiRequest)
        }
        .onChange(of: controls.currentSeconds) { _ in
            saveLocalProgress()
            publishFolderClock()
        }
        .onChange(of: controls.isPictureInPictureActive) { _ in folderRendererAvailable() }
        .onChange(of: controls.isPictureInPictureStarting) { _ in folderRendererAvailable() }
        .onChange(of: changingSource) { isChanging in
            if let folderItemID { folderPlayback?.sourceChangeUpdated(isChanging, itemID: folderItemID) }
        }
        .onChange(of: controls.durationSeconds) { _ in publishFolderClock() }
        .onChange(of: subtitleAppearance.appearance) { appearance in
            model.applyAVSubtitleAppearance(appearance)
        }
        .onChange(of: controls.isPlaying) { playing in
            publishFolderClock()
            if !playing, uiRequest.source == .jellyfin, !controls.wantsPlayback {
                saveLocalProgress(force: true, boundary: .pause)
            }
        }
        .task(id: request.id) {
            var recovery = JellyfinStallRecovery()
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 1_000_000_000) }
                catch { return }
                let currentRequest = uiRequest
                let session = controls
                let position = session.preciseCurrentSeconds
                let eligible = currentRequest.source == .jellyfin && session.canPersistResumeProgress
                    && session.wantsPlayback && !session.isVideoAirPlayHandoff && model.errorMessage == nil
                    && !session.isPictureInPictureActive && !session.isPictureInPictureStarting
                    && (session.durationSeconds <= 0 || position < session.durationSeconds - 5)
                let now = ProcessInfo.processInfo.systemUptime
                let hasWeakRouteRecovery = model.renderingPlan?.isPublicWiFiJellyfinOriginal == true
                    && currentRequest.compatibilityFallbackRequestLoader != nil
                guard recovery.shouldReconnect(now: now, position: position,
                        eligible: eligible && !session.hasPendingSeek, canReconnect: !changingSource
                            && !hasWeakRouteRecovery
                            && publicWiFiRecoveryHold.allowsUpgradeOrReconnect(now: now)
                            && currentRequest.sourceTrackRequestLoader != nil),
                      let reopen = currentRequest.sourceTrackRequestLoader,
                      publicWiFiRecoveryHold.beginReopen(now: now) else { continue }
                let live = session.runtimeState(orientationMode: currentRequest.initialOrientationMode)
                let state = live.atSourcePosition(position, duration: session.durationSeconds)
                let audio = live.sourceAudioStreamIndex ?? currentRequest.selectedSourceAudioTrackID
                let subtitle = live.subtitleSelectionKnown && live.subtitlesDisabled ? nil
                    : live.sourceSubtitleStreamIndex ?? currentRequest.selectedSourceSubtitleTrackID
                session.event("jellyfin_stall_reconnect_requested", metrics: ["currentSeconds": String(position)])
                submitSourceChange(.automatic, automatic: AutomaticSourceChange(load: {
                    let replacement = await reopen(audio, subtitle, state)
                    if replacement == nil { session.event("jellyfin_stall_reconnect_unavailable") }
                    return replacement
                }))
            }
        }
        .task(id: model.errorMessage) {
            guard model.errorMessage != nil, uiRequest.source == .emby, !changingSource,
                  let load = uiRequest.compatibilityFallbackRequestLoader else { return }
            let state = controls.isReady ? controls.runtimeState(orientationMode: uiRequest.initialOrientationMode) : nil
            submitSourceChange(.automatic, automatic: AutomaticSourceChange(load: { await load(state) }))
        }
        .task(id: activeRequest.id) {
            // This loader negotiates a lower bitrate. A device file's Range
            // proxy fallback is not a transcode and must never be used here.
            guard PlaybackStallDownshiftPolicy.isEnabled,
                  (uiRequest.source == .jellyfin || uiRequest.source == .dsmFile),
                  PlaybackAdaptiveBitratePolicy.allowsAutomaticAdjustment(
                    selectedQualityID: uiRequest.selectedQualityID),
                  let loader = uiRequest.compatibilityFallbackRequestLoader else { return }
            var policy = PlaybackStallDownshiftPolicy()
            var emptySupplyRecovery = PlaybackEmptySupplyRecovery()
            var reservePolicy = PlaybackReserveDepletionPolicy()
#if DEBUG
            // Opt-in fixture isolation verifies the reserve branch on a device
            // without the existing static predictor winning the same sample.
            // Reactive stall recovery remains enabled; normal launches are unchanged.
            let reservePredictionIsolation = ProcessInfo.processInfo.environment[
                "NASTART_TEST_PREDICTION_ISOLATION"] == "reserveOnly"
            if reservePredictionIsolation {
                controls.event("debug_prediction_isolation", metrics: [
                    "scope": "staticPredictorDisabled_reactiveRecoveryRetained"
                ])
            }
#else
            let reservePredictionIsolation = false
#endif
            var attemptBudget = PlaybackDownshiftAttemptBudget()
            var failedCandidateRetry = PlaybackFailedCandidateRetry<
                (MediaPlaybackRuntimeState?) async -> MediaPlaybackRequest?>(sourceID: activeRequest.id)
            var predictiveGrace = PlaybackPredictiveGracePolicy()
            var staticDownshiftConfirmation = PlaybackStaticDownshiftConfirmationPolicy()
            var previousPlaybackSeconds: Double?
            var explorationStarted: TimeInterval?
            var explorationResolved = false
            var shadowPolicy = PlaybackShadowCapacityPolicy()
            var speculativePolicy = PlaybackSpeculativeDownshiftPolicy()
            var aheadStartedAt: TimeInterval?
            var lastShadowGate: String?
            var deficitSince: TimeInterval?
            var preparedAhead: Task<MediaPlaybackRequest?, Never>?
            var aheadContext: PlaybackSourceChangeCoordinator.Live?
            var speculativeBudget = PlaybackSpeculativeDownshiftBudget()
            var speculationOwner: PlaybackSourceChangeCoordinator.Live?
            var passedStartup = false
            @MainActor func discardEarlyPreparation(reason: String) {
                if let aheadStartedAt {
                    controls.event("replacement_speculative_cancelled", metrics: [
                        "reason": reason,
                        "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - aheadStartedAt) * 1000))
                    ])
                }
                discardEarlyDownshift(preparedAhead)
                aheadStartedAt = nil
                preparedAhead = nil
                aheadContext = nil
            }
            defer { discardEarlyPreparation(reason: "rendererChanged") }
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 1_000_000_000) }
                catch { return }
                let session = controls
                // A full-screen player can keep advancing while SwiftUI reports
                // this view's scene as background during XCTest or PiP. Gate on
                // actual playback activity instead; candidate preparation keeps
                // the current stream alive and abandons an unready replacement.
                let eligible = session.isReady && !session.isVideoAirPlayHandoff
                    && (session.isPlaying || session.isTransportBuffering)
                    && !session.hasPendingSeek && !changingSource && model.errorMessage == nil
                    && (session.durationSeconds <= 0 || session.currentSeconds < session.durationSeconds - 5)
#if DEBUG
                if session.isTransportBuffering {
                    session.event("automatic_downshift_sample", metrics: [
                        "eligible": String(eligible),
                        "scenePhase": String(describing: scenePhase),
                        "ready": String(session.isReady),
                        "playing": String(session.isPlaying),
                        "buffering": String(session.isTransportBuffering),
                        "pendingSeek": String(session.hasPendingSeek),
                        "changingSource": String(changingSource)
                    ])
                }
#endif
                let now = ProcessInfo.processInfo.systemUptime
                let clockAdvanced = previousPlaybackSeconds.map {
                    session.currentSeconds > $0 + 0.25
                } ?? false
                previousPlaybackSeconds = session.currentSeconds
                let repeatedStalls = policy.sample(now: now,
                    eligible: eligible, buffering: session.isTransportBuffering,
                    seekGeneration: session.seekGeneration)
                let deliveryEstimate = uiRequest.playbackTraceID.flatMap {
                    PlaybackRecentThroughputStore.shared.estimateSample(traceID: $0, now: now)
                }
                let deliveryCapacity = deliveryEstimate?.bitrate
                let graceAllowsPrediction = predictiveGrace.allows(now: now,
                    seekGeneration: session.seekGeneration,
                    qualifiedBodyWindow: deliveryEstimate?.source == .bodyWindow)
                let predictiveEligible = eligible && session.isPlaying
                    && !session.isTransportBuffering && !changingSource
                    && clockAdvanced && graceAllowsPrediction
                    && predictiveCooldown.allows(now: now)
                let runtime: [String: String] = session.readRuntimeTelemetry?() ?? [:]
                let bufferedAheadSeconds: Double? = runtime["bufferedAheadSeconds"].flatMap { Double($0) }
                let bufferTargetSeconds = runtime["bufferTargetSeconds"].flatMap(Double.init)
                let isWiFiOriginal = model.renderingPlan?.isWiFiJellyfinOriginal == true
                let initialPosition = model.renderingPlan?.timeline.startTime ?? 0
                let startup = session.preciseCurrentSeconds < initialPosition + 2
                if session.hasStartedPlayback, model.renderingPlan != nil,
                   !startup || session.hasUserSeekInSession { passedStartup = true }
                let videoBitrate: Int? = runtime["videoBitrate"].flatMap { Int($0) }
                let audioBitrate: Int? = runtime["audioBitrate"].flatMap { Int($0) }
                let demand = PlaybackReserveDepletionPolicy.demandBitrate(
                    video: videoBitrate, audio: audioBitrate, rate: Double(session.rate))
                let sourceBitrate = PlaybackAdaptiveBitratePolicy.sourceBitrate(
                    streamBitrateCeiling: uiRequest.streamBitrateCeiling,
                    estimatedBitrate: uiRequest.estimatedBitrate,
                    byteLength: uiRequest.source == .dsmFile ? uiRequest.byteLength : nil,
                    durationSeconds: session.durationSeconds)
                let qualifiedBodyBitrate = deliveryEstimate?.source == .bodyWindow
                    ? deliveryEstimate?.predictiveBitrate : nil
                let bodyBytes = PlaybackDownloadMeter.shared.sample(traceID: uiRequest.playbackTraceID)?.bytes
                if explorationStarted == nil { explorationStarted = now - 1 }
                let explorationElapsed = now - (explorationStarted ?? now)
                let exploresOriginal = uiRequest.exploresCellularOriginal && !explorationResolved
                    && !session.hasUserSeekInSession && session.wantsPlayback
                    && !session.isVideoAirPlayHandoff && !session.isPictureInPictureActive
                    && !session.isPictureInPictureStarting && !changingSource
                let explorationResult = exploresOriginal ? PlaybackOriginalExploration.result(
                    elapsed: explorationElapsed, bytes: bodyBytes ?? 0,
                    advanced: session.preciseCurrentSeconds - initialPosition,
                    started: session.hasStartedPlayback, buffering: session.isTransportBuffering) : nil
                let originalTrialExhausted = explorationResult == .byteLimit || explorationResult == .timeLimit
                if let explorationResult {
                    explorationResolved = true
                    if explorationResult == .advancing {
                        PlaybackRecentThroughputStore.shared.validateOriginalRoute(traceID: uiRequest.playbackTraceID)
                    }
                    session.event("original_exploration_finished", metrics: [
                        "reason": explorationResult.rawValue, "bodyBytes": String(bodyBytes ?? 0),
                        "elapsedMs": String(Int(explorationElapsed * 1_000))
                    ])
                }
                let emptyPublicSupply = emptySupplyRecovery.sample(now: now,
                    eligible: isWiFiOriginal && session.wantsPlayback && !session.hasPendingSeek
                        && AuthenticationRequestBudget.current.cooldown == nil
                        && !session.isVideoAirPlayHandoff && !changingSource && model.errorMessage == nil
                        && publicWiFiRecoveryHold.allowsDownshift(now: now),
                    position: session.preciseCurrentSeconds, ahead: bufferedAheadSeconds,
                    bodyBytes: bodyBytes, seekGeneration: session.seekGeneration,
                    demandBitrate: demand ?? sourceBitrate, startup: startup,
                    qualifiedBodyBitrate: qualifiedBodyBitrate)
                if emptyPublicSupply {
                    let fields: [String: String] = [
                        "bytes": bodyBytes.map(String.init) ?? "unknown",
                        "bufferedAheadSeconds": bufferedAheadSeconds.map { String($0) } ?? "unknown",
                        "phase": startup ? "startup" : "steady",
                        "reason": emptySupplyRecovery.trigger?.rawValue ?? "unknown",
                        "supplyBitrate": emptySupplyRecovery.measuredBitrate.map { String($0) } ?? "unknown",
                        "sourceBitrate": sourceBitrate.map(String.init) ?? "unknown",
                        "runtimeDemand": demand.map(String.init) ?? "unknown",
                        "bodyStoppedSeconds": String(emptySupplyRecovery.stoppedSeconds),
                        "constrainedSeconds": String(emptySupplyRecovery.constrainedSeconds)
                    ]
                    session.event("public_wifi_supply_stall", metrics: fields)
                }

                let runtimeDemand = demand
                let predictsReserveDepletion = reservePolicy.sample(now: now,
                    eligible: predictiveEligible, seekGeneration: session.seekGeneration,
                    currentSeconds: session.currentSeconds,
                    aheadSeconds: bufferedAheadSeconds,
                    targetSeconds: bufferTargetSeconds,
                    demandBitrate: runtimeDemand, measuredCapacity: deliveryCapacity)
                let rawUnsustainableDelivery = PlaybackAdaptiveBitratePolicy.isOriginalClearlyUnsustainable(
                    sourceBitrate: sourceBitrate,
                    measuredCapacity: deliveryEstimate?.predictiveBitrate,
                    isPrivateRoute: uiRequest.isPrivateNetworkRoute == true,
                    forcesOriginal: uiRequest.selectedQualityID == "original")
                let predictsUnsustainableDelivery = !reservePredictionIsolation
                    && staticDownshiftConfirmation.sample(
                        now: now,
                        eligible: predictiveEligible,
                        seekGeneration: session.seekGeneration,
                        unsustainable: rawUnsustainableDelivery,
                        aheadSeconds: bufferedAheadSeconds,
                        targetSeconds: bufferTargetSeconds)
                let routeDeficit = !reservePredictionIsolation && isWiFiOriginal && eligible
                    && !startup && graceAllowsPrediction && predictiveCooldown.allows(now: now)
                    && (bufferedAheadSeconds ?? .infinity) < 1.0
                    && demand.map { Double($0) > Double(deliveryEstimate?.predictiveBitrate ?? Int.max) * 1.15 } == true
                deficitSince = routeDeficit ? deficitSince ?? now : nil
                let predictsLowReserve = deficitSince.map { now - $0 >= 2 } ?? false
                let willRequestDownshift = publicWiFiRecoveryHold.allowsDownshift(now: now)
                    && AuthenticationRequestBudget.current.cooldown == nil
                    && (originalTrialExhausted || emptyPublicSupply || repeatedStalls
                        || predictsUnsustainableDelivery || predictsReserveDepletion || predictsLowReserve)
                let liveContext = sourceChangeLive(uiRequest, session)
                let canSpeculate = !reservePredictionIsolation && isWiFiOriginal
                    && session.wantsPlayback && !session.hasPendingSeek && !changingSource
                    && !session.isVideoAirPlayHandoff && !liveContext.pictureInPictureOwnsRenderer
                    && model.errorMessage == nil && publicWiFiRecoveryHold.allowsDownshift(now: now)
                    && AuthenticationRequestBudget.current.cooldown == nil
                if let speculationOwner, speculationOwner != liveContext {
                    speculativeBudget.invalidateSteadyRecovery()
                }
                speculationOwner = liveContext
                if speculativeBudget.observeSteadyRecovery(now: now, eligible: canSpeculate && passedStartup,
                    advancing: clockAdvanced && !session.isTransportBuffering,
                    ahead: bufferedAheadSeconds, target: bufferTargetSeconds) {
                    session.event("replacement_speculative_rearmed", metrics: ["healthySeconds": "20"])
                }
                let prepareAhead = speculativePolicy.sample(now: now, eligible: canSpeculate,
                    ahead: bufferedAheadSeconds ?? (startup ? 0 : nil),
                    buffering: session.isTransportBuffering || (startup && !session.hasStartedPlayback),
                    demand: demand ?? sourceBitrate, capacity: deliveryEstimate?.predictiveBitrate ?? deliveryCapacity,
                    evidenceUptime: deliveryEstimate?.latestEvidenceUptime)
                if preparedAhead != nil {
                    if !canSpeculate || aheadContext != liveContext {
                        discardEarlyPreparation(reason: "ownershipOrAuthorizationChanged")
                    } else if !prepareAhead && !willRequestDownshift {
                        speculativeBudget.supplyRecovered(now: now)
                        discardEarlyPreparation(reason: "supplyRecovered")
                    }
                }
                if prepareAhead, !willRequestDownshift,
                   speculativeBudget.begin(phase: passedStartup ? .steady : .startup, now: now) {
                    aheadContext = liveContext
                    aheadStartedAt = now
                    let liveState = session.runtimeState(orientationMode: uiRequest.initialOrientationMode)
                    let state = startup
                        ? liveState.atSourcePosition(max(initialPosition, 0), duration: session.durationSeconds)
                        : liveState
                    session.event("replacement_speculative_started", metrics: [
                        "bufferedAheadSeconds": bufferedAheadSeconds.map { String($0) } ?? "unknown",
                        "supplyBitrate": deliveryCapacity.map(String.init) ?? "unknown",
                        "demandBitrate": (demand ?? sourceBitrate).map(String.init) ?? "unknown",
                        "phase": passedStartup ? "steady" : "startup"
                    ])
                    preparedAhead = Task { @MainActor in
                        let candidate = await loader(state)
                        if !Task.isCancelled {
                            session.event("replacement_speculative_negotiated", metrics: [
                                "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - now) * 1000)),
                                "candidateAvailable": String(candidate != nil)
                            ])
                        }
                        guard let candidate else { return nil }
                        guard !Task.isCancelled else {
                            candidate.playbackTracker?.releasePreparedResources()
                            return nil
                        }
                        if candidate.isServerTranscodeStream {
                            let began = ProcessInfo.processInfo.systemUptime
                            do {
                                let prepared = try await AuthenticatedMediaStreamProxy.shared.prewarmVODPlaylist(candidate.url)
                                if !Task.isCancelled {
                                    session.event("replacement_speculative_manifest", metrics: [
                                        "cachedVOD": String(prepared),
                                        "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - began) * 1_000))
                                    ])
                                }
                            } catch {
                                if !Task.isCancelled {
                                    let failure = error as NSError
                                    session.event("replacement_speculative_manifest_failed", metrics: [
                                        "errorDomain": failure.domain, "errorCode": String(failure.code),
                                        "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - began) * 1_000))
                                    ])
                                }
                                candidate.playbackTracker?.releasePreparedResources()
                                return nil
                            }
                        }
                        if Task.isCancelled {
                            candidate.playbackTracker?.releasePreparedResources()
                            return nil
                        }
                        return candidate
                    }
                }
                let upshiftEvaluation: PlaybackAdaptiveUpshiftPolicy.Evaluation? =
                    (!willRequestDownshift && publicWiFiRecoveryHold.allowsUpgradeOrReconnect(now: now)
                        && uiRequest.adaptiveUpgradeRequestLoader != nil)
                    ? upshiftPolicy.evaluate(
                        now: now,
                        eligible: predictiveEligible,
                        selectedQualityID: uiRequest.selectedQualityID,
                        currentCeiling: uiRequest.streamBitrateCeiling,
                        sourceBitrate: sourceBitrate,
                        isPrivateRoute: uiRequest.isPrivateNetworkRoute == true,
                        allowsOriginalRecovery: uiRequest.originalCapacityProbe == nil,
                        aheadSeconds: runtime["bufferedAheadSeconds"].flatMap(Double.init),
                        targetSeconds: runtime["bufferTargetSeconds"].flatMap(Double.init),
                        runtimeDemand: runtimeDemand,
                        predictiveCapacity: deliveryEstimate?.predictiveBitrate ?? deliveryCapacity,
                        evidenceUptime: deliveryEstimate?.latestEvidenceUptime ?? deliveryEstimate?.predictionEvidenceUptime,
                        networkKey: PlaybackNetworkObserver.shared.snapshot().cacheKey,
                        recentStallObserved: repeatedStalls || session.isTransportBuffering
                    )
                    : nil
#if DEBUG
                // Preserve rejected predictions as well as requests. Do not
                // resample telemetry here: that would change stall accounting.
                var decisionMetrics: [String: String] = [
                    "eligible": String(eligible),
                    "ready": String(session.isReady),
                    "playing": String(session.isPlaying),
                    "buffering": String(session.isTransportBuffering),
                    "pendingSeek": String(session.hasPendingSeek),
                    "changingSource": String(changingSource),
                    "clockAdvanced": String(clockAdvanced),
                    "graceAllowsPrediction": String(graceAllowsPrediction),
                    "cooldownAllowsPrediction": String(predictiveCooldown.allows(now: now)),
                    "predictiveEligible": String(predictiveEligible),
                    "seekGeneration": String(session.seekGeneration),
                    "currentSeconds": String(session.currentSeconds),
                    "deliveryCapacity": deliveryCapacity.map(String.init) ?? "unknown",
                    "deliveryCapacitySource": deliveryEstimate?.source.rawValue ?? "unknown",
                    "predictiveDeliveryCapacity": deliveryEstimate?.predictiveBitrate.map(String.init) ?? "unknown",
                    "sourceBitrate": sourceBitrate.map(String.init) ?? "unknown",
                    "runtimeDemand": runtimeDemand.map(String.init) ?? "unknown",
                    "bufferedAheadSeconds": runtime["bufferedAheadSeconds"] ?? "unknown",
                    "bufferTargetSeconds": runtime["bufferTargetSeconds"] ?? "unknown",
                    "loadedRangeCount": runtime["loadedRangeCount"] ?? "unknown",
                    "nextRangeGapSeconds": runtime["nextRangeGapSeconds"] ?? "none",
                    "preferredForwardBufferSeconds": runtime["preferredForwardBufferSeconds"] ?? "unknown",
                    "selectedQualityID": uiRequest.selectedQualityID ?? "auto",
                    "predictsReserveDepletion": String(predictsReserveDepletion),
                    "predictsUnsustainableDelivery": String(predictsUnsustainableDelivery),
                    "repeatedStalls": String(repeatedStalls),
                    "attempt": String(attemptBudget.attempts)
                ]
                if let upshiftEvaluation {
                    decisionMetrics["upshiftGate"] = upshiftEvaluation.gate.rawValue
                    decisionMetrics["upshiftCandidate"] = upshiftEvaluation.candidate.map {
                        $0.targetBitrateCeiling.map(String.init) ?? "original"
                    } ?? "none"
                    decisionMetrics["upshiftDwellElapsedSeconds"] = upshiftEvaluation.dwellElapsedSeconds.map {
                        String(format: "%.1f", $0)
                    } ?? "unknown"
                    decisionMetrics["upshiftCooldownRemainingSeconds"] = upshiftEvaluation.cooldownRemainingSeconds.map {
                        String(format: "%.1f", $0)
                    } ?? "0.0"
                    decisionMetrics["upshiftEvidenceAgeSeconds"] = upshiftEvaluation.evidenceAgeSeconds.map {
                        String(format: "%.2f", $0)
                    } ?? "unknown"
                    decisionMetrics["upshiftRequiredAheadSeconds"] = upshiftEvaluation.requiredAheadSeconds.map {
                        String(format: "%.2f", $0)
                    } ?? "none"
                    decisionMetrics["upshiftHealthyElapsedSeconds"] = upshiftEvaluation.healthyElapsedSeconds.map {
                        String(format: "%.1f", $0)
                    } ?? "0.0"
                    decisionMetrics["upshiftPreviousHealthyRunSeconds"] = upshiftEvaluation.previousHealthyRunSeconds.map {
                        String(format: "%.1f", $0)
                    } ?? "0.0"
                    decisionMetrics["upshiftReserveResetCount"] = String(upshiftEvaluation.reserveResetCount)
                    decisionMetrics["upshiftMaxAllowedCeiling"] = upshiftEvaluation.maxAllowedCeiling.map(String.init)
                        ?? (upshiftEvaluation.locksOriginalRecovery ? "lockedOriginal" : "none")
                    decisionMetrics["upshiftOriginalLocked"] = String(upshiftEvaluation.locksOriginalRecovery)
                } else {
                    decisionMetrics["upshiftGate"] = willRequestDownshift ? "skippedForDownshift" : "noUpgradeLoader"
                }
                session.event("automatic_prediction_decision", metrics: decisionMetrics)
#endif
                let staticPredictionOnly = predictsUnsustainableDelivery
                    && !originalTrialExhausted && !emptyPublicSupply && !repeatedStalls
                    && !predictsReserveDepletion && !predictsLowReserve
                let mayWithdrawPrediction = staticPredictionOnly && attemptBudget.canWithdrawStaticPrediction
                if willRequestDownshift {
                    guard let attemptTicket = attemptBudget.begin(staticPrediction: staticPredictionOnly) else { continue }
                    let weakLinkRecovery = isWiFiOriginal || originalTrialExhausted
                    if weakLinkRecovery {
                        publicWiFiRecoveryHold.begin(now: now)
                        publicWiFiRecoveryNotice = "player.status.weak_link_switching"
                    }
                    predictiveCooldown.requested(now: now)
                    upshiftPolicy.recordDownshiftActivity(now: now, currentCeiling: uiRequest.streamBitrateCeiling)
                    let retryTicket = failedCandidateRetry.begin()
                    let attemptLoader = failedCandidateRetry.loader(or: loader)
                    let earlyPreparation = preparedAhead
                    let speculativeStartedAt = aheadStartedAt
                    preparedAhead = nil
                    aheadContext = nil
                    aheadStartedAt = nil
                    let live = session.runtimeState(orientationMode: uiRequest.initialOrientationMode)
                    let state = (emptyPublicSupply || originalTrialExhausted) && startup
                        ? live.atSourcePosition(max(initialPosition, 0), duration: session.durationSeconds) : live
                    session.event("automatic_downshift_requested", metrics: [
                        "reason": originalTrialExhausted ? "originalExplorationLimit"
                            : emptyPublicSupply ? (emptySupplyRecovery.trigger?.rawValue ?? "publicWiFiLowSupply")
                            : predictsLowReserve ? "sustainedLowReserveDeficit"
                            : repeatedStalls ? "sustainedRebuffering"
                            : predictsUnsustainableDelivery ? "deliveryBelowSourceBitrate" : "depletingOriginalReserve",
                        "attempt": String(attemptBudget.attempts),
                        "playbackTraceID": uiRequest.playbackTraceID ?? "-",
                        "deliveryCapacity": deliveryCapacity.map(String.init) ?? "unknown",
                        "deliveryCapacitySource": deliveryEstimate?.source.rawValue ?? "unknown",
                        "runtimeDemand": runtimeDemand.map(String.init) ?? "unknown",
                        "bufferedAheadSeconds": runtime["bufferedAheadSeconds"] ?? "unknown",
                        "bufferTargetSeconds": runtime["bufferTargetSeconds"] ?? "unknown"
                    ])
                    submitSourceChange(.automatic, automatic: AutomaticSourceChange(
                        isDownshift: true,
                        isWeakLinkRecovery: weakLinkRecovery,
                        earlyPreparation: earlyPreparation,
                        speculativeStartedAt: speculativeStartedAt,
                        staticPredictionBitrate: mayWithdrawPrediction ? sourceBitrate : nil,
                        onStaticPredictionRecovered: {
                            failedCandidateRetry.withdraw(ticket: retryTicket)
                            attemptBudget.withdrawRecoveredPrediction(ticket: attemptTicket)
                        }, onCandidatePreparationFailed: { candidate in
                            if failedCandidateRetry.failed(ticket: retryTicket,
                                currentSourceID: activeRequest.id, cancelled: Task.isCancelled,
                                candidateStillCurrent: true,
                                continuation: candidate.compatibilityFallbackRequestLoader) {
                                session.event("automatic_downshift_retry_context_updated", metrics: [
                                    "failedCandidateCeiling": candidate.streamBitrateCeiling.map(String.init) ?? "unknown",
                                    "failedCandidateTraceID": candidate.playbackTraceID ?? "unknown"
                                ])
                            }
                        }, load: { await attemptLoader(state) }))
                } else if !attemptedShadowOriginalRecovery,
                          let probe = uiRequest.originalCapacityProbe,
                          let upgradeLoader = uiRequest.adaptiveUpgradeRequestLoader,
                          let ceiling = uiRequest.streamBitrateCeiling,
                          let source = PlaybackAdaptiveBitratePolicy.sourceBitrate(
                            streamBitrateCeiling: nil, estimatedBitrate: uiRequest.estimatedBitrate,
                            byteLength: uiRequest.byteLength, durationSeconds: session.durationSeconds),
                          source > ceiling {
                    let network = PlaybackNetworkObserver.shared.snapshot()
                    let uninterrupted = eligible && session.isPlaying && !session.isTransportBuffering
                        && !session.isPictureInPictureActive && !session.isPictureInPictureStarting
                    let hasReserve = PlaybackShadowCapacityPolicy.hasReserve(bufferedAheadSeconds,
                        bufferTarget: runtime["preferredForwardBufferSeconds"].flatMap(Double.init),
                        advancing: clockAdvanced)
                    let holdOpen = publicWiFiRecoveryHold.allowsDownshift(now: now)
                    let authorized = AuthenticationRequestBudget.current.cooldown == nil
                    let healthy = uninterrupted && hasReserve && holdOpen && authorized
                    let gate = healthy ? "dwelling" : !uninterrupted ? "playback" :
                        !hasReserve ? "reserveOrClock" : !holdOpen ? "hold" : "authentication"
                    if gate != lastShadowGate, healthy || lastShadowGate == nil {
                        session.event("shadow_capacity_eligibility", metrics: [
                            "gate": gate, "ceilingBitrate": String(ceiling), "sourceBitrate": String(source),
                            "bufferedAheadSeconds": bufferedAheadSeconds.map { String($0) } ?? "unknown"
                        ])
                    }
                    lastShadowGate = gate
                    if shadowPolicy.shouldProbe(now: now, healthy: healthy, currentCeiling: ceiling,
                        networkCap: PlaybackRouteDecisionPolicy.renditionCeiling(networkBitrateCap: network.bitrateCap),
                        renditionCapacity: deliveryCapacity, canStart: (bufferedAheadSeconds ?? 0) >= 5) {
                        let requestID = uiRequest.id
                        let seekGeneration = session.seekGeneration
                        let probeStarted = ProcessInfo.processInfo.systemUptime
                        session.event("shadow_capacity_started", metrics: [
                            "requestedBytes": String(PlaybackShadowCapacityPolicy.probeBytes),
                            "sourceBitrate": String(source)
                        ])
                        let probeResult = await probe()
                        let capacity = probeResult.bitrate
                        guard !Task.isCancelled, uiRequest.id == requestID else { continue }
                        let stillEligible = !changingSource && session.seekGeneration == seekGeneration
                            && session.isPlaying && !session.isTransportBuffering && !session.isVideoAirPlayHandoff
                            && !session.isPictureInPictureActive && !session.isPictureInPictureStarting
                            && AuthenticationRequestBudget.current.cooldown == nil
                        let supportsOriginal = PlaybackShadowCapacityPolicy.supportsOriginal(capacity: capacity, source: source)
                        let reason: String
                        if probeResult.reason != .measured { reason = probeResult.reason.rawValue }
                        else if !stillEligible { reason = "playbackChanged" }
                        else { reason = supportsOriginal ? "measured" : "belowSourceHeadroom" }
                        session.event("shadow_capacity_finished", metrics: [
                            "result": !stillEligible ? "playbackChanged" : supportsOriginal ? "restoreOriginal" : "insufficientEvidence",
                            "capacityBitrate": capacity.map(String.init) ?? "unknown",
                            "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - probeStarted) * 1_000)),
                            "responseStatusCode": probeResult.statusCode.map(String.init) ?? "-",
                            "reason": reason
                        ])
                        guard stillEligible, supportsOriginal, let measuredOrigin = probeResult.origin else { continue }
                        attemptedShadowOriginalRecovery = true
                        let state = session.runtimeState(orientationMode: uiRequest.initialOrientationMode)
                        session.event("automatic_upshift_requested", metrics: [
                            "fromBitrate": String(ceiling), "toBitrate": "original",
                            "deliveryCapacity": capacity.map(String.init) ?? "unknown",
                            "deliveryCapacitySource": "authenticatedShadowProbe"
                        ])
                        submitSourceChange(.automatic, automatic: AutomaticSourceChange(isUpshift: true, load: {
                            guard let original = await upgradeLoader(nil, state) else { return nil }
                            guard PlaybackOriginalWarmupPolicy.matches(warmedEndpoint: measuredOrigin,
                                currentEndpoint: original.networkOriginURL, warmedNetwork: network.cacheKey,
                                currentNetwork: PlaybackNetworkObserver.shared.snapshot().cacheKey),
                                network.pathGeneration == PlaybackNetworkObserver.shared.snapshot().pathGeneration else {
                                original.playbackTracker?.releasePreparedResources()
                                session.event("shadow_capacity_recovery_rejected", metrics: ["reason": "originalRouteChanged"])
                                return nil
                            }
                            return original
                        }))
                    }
                }
                if !willRequestDownshift, !changingSource,
                          let upgradeLoader = uiRequest.adaptiveUpgradeRequestLoader,
                          let currentCeiling = uiRequest.streamBitrateCeiling,
                          let upgradeTarget = upshiftEvaluation?.target {
                    let state = session.runtimeState(orientationMode: uiRequest.initialOrientationMode)
                    session.event("automatic_upshift_requested", metrics: [
                        "fromBitrate": String(currentCeiling),
                        "toBitrate": upgradeTarget.targetBitrateCeiling.map(String.init) ?? "original",
                        "playbackTraceID": uiRequest.playbackTraceID ?? "-",
                        "deliveryCapacity": (deliveryEstimate?.predictiveBitrate ?? deliveryCapacity).map(String.init) ?? "unknown",
                        "deliveryCapacitySource": deliveryEstimate?.source.rawValue ?? "unknown",
                        "bufferedAheadSeconds": runtime["bufferedAheadSeconds"] ?? "unknown",
                        "bufferTargetSeconds": runtime["bufferTargetSeconds"] ?? "unknown",
                        "upshiftGate": upshiftEvaluation?.gate.rawValue ?? "triggered",
                        "upshiftHealthyElapsedSeconds": upshiftEvaluation?.healthyElapsedSeconds.map {
                            String(format: "%.1f", $0)
                        } ?? "0.0"
                    ])
                    submitSourceChange(.automatic, automatic: AutomaticSourceChange(
                        isUpshift: true,
                        load: { await upgradeLoader(upgradeTarget.targetBitrateCeiling, state) }
                    ))
                }
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active {
                saveLocalProgress(force: true, boundary: .sceneInactive)
                controls.event("scene_inactive", metrics: ["phase": String(describing: phase),
                    "pip": String(controls.isPictureInPictureActive),
                    "currentSeconds": String(controls.preciseCurrentSeconds)])
            } else if didInitializeSession {
                do {
                    try GreenfieldPlaybackAudioSession.activate()
                    controls.event("scene_active", metrics: ["pip": String(controls.isPictureInPictureActive),
                        "currentSeconds": String(controls.preciseCurrentSeconds),
                        "playing": String(controls.isPlaying)])
                } catch {
                    controls.event("foreground_audio_session_failed", metrics: ["error": error.localizedDescription])
                }
            }
        }
#if os(iOS)
        // The retained UIKit player host can keep a stale SwiftUI scene phase.
        // Observe the scene's real transitions independently of that environment.
        .onReceive(NotificationCenter.default.publisher(for: UIScene.willDeactivateNotification)) { _ in
            saveLocalProgress(force: true, boundary: .sceneWillDeactivate)
            controls.event("scene_notification_inactive", metrics: [
                "pip": String(controls.isPictureInPictureActive),
                "currentSeconds": String(controls.preciseCurrentSeconds)
            ])
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification)) { _ in
            saveLocalProgress(force: true, boundary: .sceneDidEnterBackground)
            controls.event("scene_notification_background", metrics: [
                "pip": String(controls.isPictureInPictureActive),
                "currentSeconds": String(controls.preciseCurrentSeconds)
            ])
        }
#endif
        .onAppear {
            guard !didInitializeSession else { return }
            PlayerOrientationController.setPlayerActive(
                true,
                initialMode: request.orientationMode
            )
            didInitializeSession = true
            let resumeRequest = uiRequest
            if let folderPlayback, let folderItemID, resumeRequest.episodeNavigationLoader == nil {
                folderPlayback.connect(itemID: folderItemID, clock: { [weak model, weak ksControls, weak avControls] in
                    Self.folderRenderer(model, ksControls, avControls)?.preciseCurrentSeconds ?? 0
                }, restart: { [weak model, weak ksControls, weak avControls] in
                    Self.folderRenderer(model, ksControls, avControls)?.seek(toAbsoluteSeconds: 0) == true
                }, canReplaceRenderer: { [weak model, weak ksControls, weak avControls] in
                    guard let renderer = Self.folderRenderer(model, ksControls, avControls) else { return false }
                    return !renderer.isPictureInPictureActive && !renderer.isPictureInPictureStarting
                })
                model.onPlaybackEnded = { [weak folderPlayback] in folderPlayback?.finished(itemID: folderItemID) }
            } else {
                model.onPlaybackEnded = { _ = PlaybackSleepTimer.shared.handleCurrentItemCompleted() }
            }
            for control in [ksControls, avControls] {
                control.resumeBoundaryAction = { [weak control, weak model] in
                    guard let control, let model else { return }
                    let activeControls = model.renderingPlan?.enginePolicy == .ksPlayer
                        && PlaybackEngineAvailability.ksPlayerLinked ? model.ksControls : model.avControls
                    guard activeControls === control else { return }
                    guard let activeRequest = model.currentMediaRequest else { return }
                    Self.persistLocalProgress(controls: control, request: activeRequest, boundary: .nativeCallback)
                    model.checkpointPlaybackProgress(controls: control)
                }
                control.observeResumeLifecycle()
                control.pipWillStart = { [weak control, weak model] in
                    guard let control, let model, let activeRequest = model.currentMediaRequest else { return }
                    Self.persistLocalProgress(controls: control, request: activeRequest, boundary: .pipWillStart)
                    model.checkpointPlaybackProgress(controls: control)
                }
                let stopRetainedPlayback: () -> Void = { [weak model, weak control] in
                    guard let control, let model, model.renderingPlan != nil else { return }
                    let activeRequest = model.currentMediaRequest ?? resumeRequest
                    Self.persistLocalProgress(controls: control, request: activeRequest, boundary: .pipDidClose)
                    model.checkpointPlaybackProgress(controls: control)
                    let position = control.preciseCurrentSeconds
                    control.stopPictureInPictureEngine?()
                    model.stopRetainedPictureInPicture(at: position)
                    PlayerNowPlaying.clear(owner: activeRequest.id)
                }
                control.pipDidStart = { minimizePresentation?(stopRetainedPlayback) }
                control.pipRestore = restorePresentation
                control.pipDidClose = { [weak folderPlayback, folderItemID, closePresentation, restorePresentation] in
                    if let folderPlayback, let folderItemID,
                       folderPlayback.handleVideoPictureInPictureClosed(itemID: folderItemID) {
                        restorePresentation? { restored in
                            if !restored { closePresentation?() }
                        }
                    } else if let closePresentation {
                        closePresentation()
                    } else {
                        stopRetainedPlayback()
                    }
                }
            }
            ksControls.onTimelineDiscontinuity = model.resetContinuity
            avControls.onTimelineDiscontinuity = model.resetContinuity
            ksControls.pipInitialExternalSubtitleURL = uiRequest.externalSubtitleURL
            ksControls.pipExternalSubtitle.setURL(uiRequest.externalSubtitleURL)
            avControls.pipInitialExternalSubtitleURL = uiRequest.externalSubtitleURL
            avControls.pipExternalSubtitle.setURL(uiRequest.externalSubtitleURL)
            ksControls.traceID = activeRequest.playbackTraceID
            avControls.traceID = activeRequest.playbackTraceID
            model.avControls = avControls
            model.ksControls = ksControls
            model.start(activeRequest)
        }
        .onDisappear {
            guard !ksControls.isPictureInPictureActive && !avControls.isPictureInPictureActive else { return }
            sourceLoadTask?.cancel()
            saveLocalProgress(force: true, boundary: .viewDisappear)
            model.stop(finalPositionSeconds: controls.currentSeconds)
            if folderPlayback == nil {
                PlayerNowPlaying.clear(owner: uiRequest.id)
                PlayerOrientationController.setPlayerActive(false)
            }
        }
    }

    private static func folderRenderer(_ model: GreenfieldVideoPlayerModel?, _ ks: GreenfieldPlaybackControls?,
                                       _ av: GreenfieldPlaybackControls?) -> GreenfieldPlaybackControls? {
        guard let plan = model?.renderingPlan else { return nil }
        return plan.enginePolicy == .ksPlayer && PlaybackEngineAvailability.ksPlayerLinked ? ks : av
    }

    private func allowsLocalSubtitlePresentation(_ plan: PlaybackPlan) -> Bool {
        guard plan.subtitles.mode != .serverBurnIn else { return false }
        // Jellyfin and Emby can put a selected bitmap track into the video on
        // their HLS routes. Require Off before layering a local file there.
        let server = uiRequest.source == .jellyfin || uiRequest.source == .emby
        let hls = plan.primaryRoute.routeKind == .localHLS || plan.primaryRoute.routeKind == .serverHLS
        return !(server && hls && uiRequest.selectedSourceSubtitleTrackID != nil && uiRequest.externalSubtitleURL == nil)
    }

    private var folderTransportControls: FolderTransportControls? {
        guard let folderPlayback, let folderItemID, let openQueue, uiRequest.episodeNavigationLoader == nil
        else { return nil }
        return folderPlayback.transportControls(from: folderItemID, openQueue: openQueue)
    }

    private func folderRendererAvailable() {
        if let folderItemID { folderPlayback?.rendererAvailable(itemID: folderItemID) }
    }

    private func publishFolderClock() {
        if let folderPlayback, let folderItemID, folderPlayback.active?.request.id == folderItemID {
            folderPlayback.publishVideoNowPlaying(seconds: controls.currentSeconds, duration: controls.durationSeconds,
                                                  rate: controls.isPlaying ? Double(controls.rate) : 0)
            return
        }
        guard folderPlayback == nil, controls.isReady else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: uiRequest.title,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: controls.currentSeconds,
            MPNowPlayingInfoPropertyPlaybackRate: controls.isPlaying ? Double(controls.rate) : 0
        ]
        if controls.durationSeconds > 0 { info[MPMediaItemPropertyPlaybackDuration] = controls.durationSeconds }
        PlayerNowPlaying.set(info, owner: uiRequest.id)
    }

    private enum ResumeSaveBoundary: String {
        case close, pause, viewDisappear, sceneInactive, sceneWillDeactivate, sceneDidEnterBackground, nativeCallback, pipWillStart, pipDidClose
    }
    private func saveLocalProgress(force: Bool = false, boundary: ResumeSaveBoundary? = nil) {
        // An abrupt process termination cannot run the pause/exit callbacks.
        // Keep periodic checkpoints close to playback without writing each tick.
        if force { model.checkpointPlaybackProgress(controls: controls) }
        guard force || Date().timeIntervalSince(lastLocalProgressSave) >= 2,
              Self.persistLocalProgress(controls: controls, request: uiRequest, boundary: boundary) else { return }
        lastLocalProgressSave = Date()
    }
    @discardableResult
    private static func persistLocalProgress(controls: GreenfieldPlaybackControls, request: MediaPlaybackRequest,
                                             boundary: ResumeSaveBoundary? = nil) -> Bool {
#if DEBUG
        let observeMemory = boundary != nil
#else
        let observeMemory = false
#endif
        let observation = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request,
                                                               observeMemory: observeMemory)
#if DEBUG
        if let boundary {
            controls.event("local_resume_save_boundary", metrics: observation.fields.merging([
                "boundary": boundary.rawValue
            ]) { _, new in new })
        }
#endif
        return observation.enteredStore
    }

    private func closePlayer() {
        saveLocalProgress(force: true, boundary: .close)
        sourceLoadTask?.cancel()
        // Keep the last frame visible through UIKit's dismissal animation.
        // onDisappear owns the final stop after the player is off screen.
        for control in [ksControls, avControls] {
            control.resumeBoundaryAction = nil
            control.pipWillStart = nil
            control.pipDidStart = nil
            control.pipDidClose = nil
            control.pipRestore = nil
        }
        if let closePresentation { closePresentation() } else { dismiss() }
    }
    private var sourceTrackCallback: ((Int?, Int?, MediaPlaybackRuntimeState) -> Void)? {
        let request = uiRequest
        guard request.sourceTrackRequestLoader != nil else { return nil }
        return { audio, subtitle, state in
            guard request.id == uiRequest.id, !sourceChanges.isChangingItem else { return }
            let externalURL = request.sourceSubtitleTracks.first { $0.id == subtitle }?.externalURL
            if !changingSource, usesKSPlayer, model.renderingPlan?.primaryRoute.playMethod == .directPlay,
               audio == nil || controls.audioTracks.contains(where: { Int($0.id) == audio }),
               subtitle == nil || externalURL != nil || controls.subtitleTracks.contains(where: { Int($0.id) == subtitle }) {
                if let audio, let track = controls.audioTracks.first(where: { Int($0.id) == audio }) {
                    controls.selectAudio(track)
                }
                controls.selectSourceSubtitle(subtitle.flatMap(Int32.init), externalURL: externalURL)
                controls.sourceRuntimeStreamIndexes = (audio, subtitle)
                controls.sourceRuntimeTracks = (
                    request.sourceAudioTracks.firstIndex { $0.id == audio },
                    request.sourceSubtitleTracks.firstIndex { $0.id == subtitle },
                    subtitle == nil
                )
            } else {
                submitSourceChange(.tracks(.init(audio: audio, subtitle: subtitle)), orientation: state.orientationMode)
            }
        }
    }
    private var serverSeekCallback: ((Double, MediaPlaybackRuntimeState) -> Void)? {
        let request = uiRequest
        guard request.serverSeekRequestLoader != nil else { return nil }
        return { seconds, state in
            guard request.id == uiRequest.id, !sourceChanges.isChangingItem else { return }
            submitSourceChange(.seek(seconds), orientation: state.orientationMode)
        }
    }
    private var qualityCallback: ((String, MediaPlaybackRuntimeState) -> Void)? {
        let request = uiRequest
        guard request.qualityRequestLoader != nil else { return nil }
        return { qualityID, state in
            guard request.id == uiRequest.id,
                  !sourceChanges.isChangingItem,
                  request.selectedQualityID != qualityID else { return }
            let resolvedTracks: PlaybackSourceChangeCoordinator.Tracks?
            if state.subtitleSelectionKnown {
                let audioID = state.sourceAudioStreamIndex
                    ?? state.audioTrackOrdinal.flatMap {
                        request.sourceAudioTracks.indices.contains($0) ? request.sourceAudioTracks[$0].id : nil
                    }
                    ?? request.selectedSourceAudioTrackID
                let subtitleID: Int?
                if state.subtitlesDisabled {
                    subtitleID = nil
                } else {
                    subtitleID = state.sourceSubtitleStreamIndex
                        ?? state.activeExternalSubtitleURL.flatMap { request.sourceSubtitleTrackID(forExternalURL: $0) }
                        ?? state.subtitleTrackOrdinal.flatMap {
                            request.sourceSubtitleTracks.indices.contains($0) ? request.sourceSubtitleTracks[$0].id : nil
                        }
                        ?? request.selectedSourceSubtitleTrackID
                }
                resolvedTracks = PlaybackSourceChangeCoordinator.Tracks(audio: audioID, subtitle: subtitleID)
            } else {
                resolvedTracks = PlaybackSourceChangeCoordinator.Tracks(
                    audio: request.selectedSourceAudioTrackID,
                    subtitle: request.greenfieldSubtitlesDisabled ? nil : request.selectedSourceSubtitleTrackID
                )
            }
            controls.event("quality_switch_requested", metrics: [
                "from": request.selectedQualityID ?? "auto",
                "target": qualityID,
                "audioStreamIndex": resolvedTracks?.audio.map(String.init) ?? "default",
                "subtitleStreamIndex": resolvedTracks?.subtitle.map(String.init) ?? "none",
                "playbackTraceID": request.playbackTraceID ?? "-",
                "positionSeconds": state.positionSeconds.map { String(format: "%.1f", $0) } ?? "-"
            ])
            submitSourceChange(.quality(qualityID, resolvedTracks), orientation: state.orientationMode)
        }
    }

    private var activeEpisodeNavigation: MediaPlaybackEpisodeNavigation? {
        guard let episodeNavigation, episodeNavigation.requestID == uiRequest.id else { return nil }
        return episodeNavigation.navigation
    }

    private func episodeLoader(
        _ target: PlaybackSourceChangeCoordinator.ItemTarget,
        for request: MediaPlaybackRequest,
        preferences: MediaPlaybackEpisodePreferences
    ) -> (() async -> MediaPlaybackRequest?)? {
        guard let episodeNavigation, episodeNavigation.requestID == request.id else { return nil }
        switch target {
        case .step(let direction):
            return direction < 0 ? episodeNavigation.navigation.previous : episodeNavigation.navigation.next
        case .episode(let id):
            guard let item = episodeNavigation.navigation.episodes.first(where: { $0.id == id }) else {
                return nil
            }
            return {
                await item.load(preferences)
            }
        }
    }

    private func episodeAction(_ direction: Int) -> (() -> Void)? {
        let request = uiRequest
        guard let episodeNavigation, episodeNavigation.requestID == request.id else { return nil }
        let hasTarget = direction < 0
            ? episodeNavigation.navigation.previous != nil
            : episodeNavigation.navigation.next != nil
        guard hasTarget else { return nil }
        return {
            guard request.id == uiRequest.id else { return }
            submitSourceChange(.item(direction))
        }
    }

    private var selectEpisodeAction: ((String) -> Void)? {
        let request = uiRequest
        guard let episodeNavigation, episodeNavigation.requestID == request.id,
              !episodeNavigation.navigation.episodes.isEmpty else { return nil }
        return { episodeID in
            guard request.id == uiRequest.id else { return }
            submitSourceChange(.episode(episodeID))
        }
    }

    private struct AutomaticSourceChange {
        var isDownshift: Bool = false
        var isUpshift: Bool = false
        var isWeakLinkRecovery: Bool = false
        var earlyPreparation: Task<MediaPlaybackRequest?, Never>? = nil
        var speculativeStartedAt: TimeInterval? = nil
        var staticPredictionBitrate: Int? = nil
        var onStaticPredictionRecovered: (() -> Void)? = nil
        var onCandidatePreparationFailed: ((MediaPlaybackRequest) -> Void)? = nil
        let load: () async -> MediaPlaybackRequest?
    }

    private func discardEarlyDownshift(_ task: Task<MediaPlaybackRequest?, Never>?) {
        guard let task else { return }
        task.cancel()
        Task { await task.value?.playbackTracker?.releasePreparedResources() }
    }

    private func sourceChangeLive(_ request: MediaPlaybackRequest, _ controls: GreenfieldPlaybackControls,
                                  includeTracks: Bool = true)
        -> PlaybackSourceChangeCoordinator.Live {
        return .init(seekGeneration: controls.seekGeneration,
            pictureInPictureGeneration: controls.pictureInPictureSessionGeneration,
            pictureInPictureOwnsRenderer: controls.isPictureInPictureStarting || controls.isPictureInPictureActive,
            wantsPlayback: controls.wantsPlayback,
            tracks: includeTracks ? request.confirmedSourceChangeTracks(for:
                controls.runtimeState(orientationMode: request.initialOrientationMode)) : nil,
            qualityID: request.selectedQualityID)
    }

    private func submitSourceChange(_ change: PlaybackSourceChangeCoordinator.Change,
                                    orientation: PlayerOrientationMode? = nil,
                                    automatic: AutomaticSourceChange? = nil) {
        guard !controls.isVideoAirPlayHandoff else {
            discardEarlyDownshift(automatic?.earlyPreparation)
            return
        }
#if DEBUG
        let inFlightAttemptID = sourceChanges.current?.id
#endif
        let submission = sourceChanges.submit(change, live: sourceChangeLive(uiRequest, controls))
#if DEBUG
        if case .episode(let episodeID) = change {
            let disposition: String = switch submission {
            case .start: "start"
            case .replaces: "replaces"
            case .queued: "queued"
            case .coalesced: "coalesced"
            case .cancels: "cancels"
            case .ignored: "ignored"
            }
            controls.event("episode_selection_submitted", metrics: [
                "episodeCode": episodeCode(for: episodeID),
                "disposition": disposition,
                "attemptID": sourceChanges.current.map { String($0.id) } ?? "-",
                "inFlightAttemptID": inFlightAttemptID.map(String.init) ?? "-",
                "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime)
            ])
        }
#endif
        switch submission {
        case .start(let attempt):
            sourceChangeOrientation = orientation
            prepareSourceChange(attempt, automatic: automatic)
            return
        case .replaces, .queued:
            sourceChangeOrientation = orientation
        case .coalesced:
            if case .tracks = change { controls.event("source_track_request_coalesced") }
        case .cancels, .ignored:
            break
        }
        discardEarlyDownshift(automatic?.earlyPreparation)
    }

#if DEBUG
    private func episodeCode(for id: String) -> String {
        activeEpisodeNavigation?.episodes.first(where: { $0.id == id })?.option.shortCode ?? "unknown"
    }
#endif

    private func prepareSourceChange(_ attempt: PlaybackSourceChangeCoordinator.Attempt,
                                     automatic: AutomaticSourceChange? = nil) {
        let target = attempt.target
        let trackPreparationStartedAt = ProcessInfo.processInfo.systemUptime
        let outgoingRequest = uiRequest
#if DEBUG
        let requestedEpisodeCode: String?
        if case .episode(let id)? = target.item { requestedEpisodeCode = episodeCode(for: id) }
        else { requestedEpisodeCode = nil }
#endif
        let recoveringEmby = outgoingRequest.source == .emby && model.errorMessage != nil
        let keepPlayingDuringPreparation = !target.holdsPlayback && !recoveringEmby
        let staticPredictionBitrate = automatic?.staticPredictionBitrate
        let orientation = sourceChangeOrientation ?? outgoingRequest.initialOrientationMode
        let oldControls = controls
        var startedEarlyPreparation = false
        if automatic?.isWeakLinkRecovery == true { oldControls.limitsReadAheadForReplacement = true }
        let initialSeekGeneration = oldControls.seekGeneration
        let initialTracks = oldControls.runtimeState(orientationMode: orientation)
        let loader: () async -> MediaPlaybackRequest?
        if let item = target.item {
            let preferences = MediaPlaybackEpisodePreferences(
                selectedQualityID: outgoingRequest.selectedQualityID,
                playbackRate: oldControls.rate,
                orientationMode: orientation
            )
            let loadEpisode = episodeLoader(item, for: outgoingRequest, preferences: preferences)
            loader = {
                guard let loaded = await loadEpisode?() else { return nil }
                if case .episode = item {
                    return loaded.applyingEpisodePreferences(preferences)
                }
                return loaded
            }
        } else if let qualityID = target.qualityID {
            let positionedState = target.seekSeconds.map {
                initialTracks.atSourcePosition($0, duration: oldControls.durationSeconds)
            } ?? initialTracks
            let state: MediaPlaybackRuntimeState
            if let tracks = target.tracks ?? target.qualityTracks {
                state = MediaPlaybackRuntimeState(
                    normalizedPosition: positionedState.normalizedPosition,
                    positionSeconds: positionedState.positionSeconds,
                    playbackRate: positionedState.playbackRate,
                    audioTrackOrdinal: tracks.audio.flatMap { id in
                        outgoingRequest.sourceAudioTracks.firstIndex { $0.id == id }
                    } ?? positionedState.audioTrackOrdinal,
                    subtitleTrackOrdinal: tracks.subtitle.flatMap { id in
                        outgoingRequest.sourceSubtitleTracks.firstIndex { $0.id == id }
                    },
                    subtitlesDisabled: tracks.subtitle == nil,
                    subtitleSelectionKnown: true,
                    orientationMode: positionedState.orientationMode,
                    sourceAudioStreamIndex: tracks.audio,
                    sourceSubtitleStreamIndex: tracks.subtitle,
                    activeExternalSubtitleURL: tracks.subtitle.flatMap { id in
                        outgoingRequest.sourceSubtitleTracks.first { $0.id == id }?.externalURL
                    }
                )
            } else {
                state = positionedState
            }
            loader = { await outgoingRequest.qualityRequestLoader?(qualityID, state) }
        } else if let tracks = target.tracks {
            let state = target.seekSeconds.map { initialTracks.atSourcePosition($0, duration: oldControls.durationSeconds) }
                ?? initialTracks
            loader = { await outgoingRequest.sourceTrackRequestLoader?(tracks.audio, tracks.subtitle, state) }
        } else if let seconds = target.seekSeconds {
            let state = initialTracks.atSourcePosition(seconds, duration: oldControls.durationSeconds)
            loader = { await outgoingRequest.serverSeekRequestLoader?(seconds, state) }
        } else {
            loader = {
                guard let early = automatic?.earlyPreparation else { return await automatic?.load() }
                startedEarlyPreparation = true
                let prepared = await withTaskCancellationHandler {
                    await early.value
                } onCancel: {
                    early.cancel()
                }
                if let prepared { return prepared }
                guard !Task.isCancelled, AuthenticationRequestBudget.current.cooldown == nil else { return nil }
                startedEarlyPreparation = false
                return await automatic?.load()
            }
        }
        var recovery = PlaybackPredictiveRecoveryPolicy(startedAt: ProcessInfo.processInfo.systemUptime)
        var recoveryReported = false
        var lastRecoveryProbeUptime: TimeInterval?
        func candidateStillCurrent() -> Bool {
            guard !Task.isCancelled, !oldControls.isVideoAirPlayHandoff,
                  sourceChanges.mayCommit(attempt.id, live: sourceChangeLive(outgoingRequest, oldControls, includeTracks: false)) else {
                return false
            }
            guard target.isAutomatic else { return true }
            let latest = oldControls.runtimeState(orientationMode: orientation)
            guard latest.audioTrackOrdinal == initialTracks.audioTrackOrdinal
                && latest.subtitleTrackOrdinal == initialTracks.subtitleTrackOrdinal
                && latest.subtitlesDisabled == initialTracks.subtitlesDisabled
                && latest.sourceAudioStreamIndex == initialTracks.sourceAudioStreamIndex
                && latest.sourceSubtitleStreamIndex == initialTracks.sourceSubtitleStreamIndex
                && latest.activeExternalSubtitleURL == initialTracks.activeExternalSubtitleURL else { return false }
            guard let staticPredictionBitrate else { return true }
            if recovery.recovered { return false }
            let now = ProcessInfo.processInfo.systemUptime
            if let lastRecoveryProbeUptime, now >= lastRecoveryProbeUptime,
               now - lastRecoveryProbeUptime < 0.75 { return true }
            lastRecoveryProbeUptime = now
            let estimate = outgoingRequest.playbackTraceID.flatMap {
                PlaybackRecentThroughputStore.shared.estimateSample(traceID: $0, now: now)
            }
            let runtime = oldControls.readRuntimeTelemetry?() ?? [:]
            let recovered = recovery.sample(now: now,
                eligible: oldControls.isPlaying && !oldControls.isTransportBuffering
                    && !oldControls.hasPendingSeek,
                currentSeconds: oldControls.preciseCurrentSeconds,
                aheadSeconds: runtime["bufferedAheadSeconds"].flatMap(Double.init),
                targetSeconds: runtime["bufferTargetSeconds"].flatMap(Double.init),
                sourceBitrate: staticPredictionBitrate,
                runtimeDemand: PlaybackReserveDepletionPolicy.demandBitrate(
                    video: runtime["videoBitrate"].flatMap(Int.init),
                    audio: runtime["audioBitrate"].flatMap(Int.init), rate: Double(oldControls.rate)),
                rate: Double(oldControls.rate), capacity: estimate?.predictiveBitrate,
                evidenceUptime: estimate?.predictionEvidenceUptime)
            if recovered, !recoveryReported {
                recoveryReported = true
                automatic?.onStaticPredictionRecovered?()
                oldControls.event("automatic_downshift_recovered", metrics: [
                    "reason": "staticPredictionNoLongerSupported",
                    "sourceBitrate": String(staticPredictionBitrate),
                    "predictiveCapacity": estimate?.predictiveBitrate.map(String.init) ?? "unknown",
                    "bufferedAheadSeconds": runtime["bufferedAheadSeconds"] ?? "unknown"
                ])
            }
            return !recovered
        }
        if target.holdsPlayback { oldControls.pauseForExternalHandoff() }
        sourceLoadTask = Task { @MainActor in
            var outcome: PlaybackSourceChangeCoordinator.Outcome = .abandoned
            // Observe the original while the loader is awaited too, rather
            // than starting confirmation only after a slow candidate is ready.
            let recoveryMonitor: Task<Void, Never>? = staticPredictionBitrate == nil ? nil : Task { @MainActor in
                while !Task.isCancelled {
                    guard candidateStillCurrent() else { return }
                    do { try await Task.sleep(nanoseconds: 1_000_000_000) }
                    catch { return }
                }
            }
            defer {
                if !startedEarlyPreparation { discardEarlyDownshift(automatic?.earlyPreparation) }
                oldControls.limitsReadAheadForReplacement = false
                recoveryMonitor?.cancel()
                sourceLoadTask = nil
                if Task.isCancelled { outcome = .cancelled }
                if outcome != .committed && outcome != .cancelled && target.isAutomatic {
                    oldControls.event("automatic_downshift_abandoned")
                }
                let live = outcome == .committed
                    ? sourceChangeLive(uiRequest, controls) : sourceChangeLive(outgoingRequest, oldControls)
                let completion = sourceChanges.finish(attempt.id, outcome, live: live)
                if let tracks = target.tracks, tracks.audio != initialTracks.sourceAudioStreamIndex {
                    oldControls.event("audio_track_route_finished", metrics: [
                        "audioTrackRoutePreparationMs": String(Int((ProcessInfo.processInfo.systemUptime - trackPreparationStartedAt) * 1_000)),
                        "outcome": String(describing: outcome),
                        "evidence": "routePreparationAndCommit"
                    ])
                }
#if DEBUG
                if let requestedEpisodeCode {
                    oldControls.event("episode_attempt_finished", metrics: [
                        "episodeCode": requestedEpisodeCode,
                        "attemptID": String(attempt.id),
                        "outcome": String(describing: outcome),
                        "nextAttemptID": completion.next.map { String($0.id) } ?? "-",
                        "fromTraceID": outgoingRequest.playbackTraceID ?? "-",
                        "toTraceID": outcome == .committed ? uiRequest.playbackTraceID ?? "-" : "-",
                        "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime)
                    ])
                }
#endif
                if automatic?.isWeakLinkRecovery == true, outcome == .failed {
                    publicWiFiRecoveryNotice = "player.status.weak_link_switch_failed"
                }
                if automatic?.isDownshift == true {
                    oldControls.event("automatic_downshift_finished", metrics: [
                        "outcome": String(describing: outcome),
                        "fromTraceID": outgoingRequest.playbackTraceID ?? "-",
                        "toTraceID": outcome == .committed ? uiRequest.playbackTraceID ?? "-" : "-"
                    ])
                }
                if completion.resumesOutgoing && !oldControls.wantsPlayback { oldControls.togglePlayback() }
                if completion.reportsFailure {
                    sourceChangeFailed = true
                    if let qualityID = target.qualityID {
                        DiagnosticLogStore.shared.record(
                            .error,
                            categoryKey: "diagnostics.category.media",
                            messageKey: "diagnostics.media.quality_switch_failed",
                            details: [
                                "from": outgoingRequest.selectedQualityID ?? "auto",
                                "target": qualityID,
                                "parentPlaybackTraceID": outgoingRequest.playbackTraceID ?? "-"
                            ]
                        )
                    }
                }
                if let next = completion.next {
                    if next.target == target, let tracks = target.tracks,
                       live.seekGeneration != initialSeekGeneration {
                        oldControls.event("source_track_retry_after_seek", metrics: [
                            "audio": tracks.audio.map(String.init) ?? "none",
                            "subtitle": tracks.subtitle.map(String.init) ?? "none"
                        ])
                    }
                    prepareSourceChange(next)
                } else {
                    sourceChangeOrientation = nil
                }
            }
            guard candidateStillCurrent() else { return }
            let negotiationStartedAt = ProcessInfo.processInfo.systemUptime
            guard var next = await loader() else {
                if candidateStillCurrent() { outcome = .failed }
                return
            }
            let negotiationMs = Int((ProcessInfo.processInfo.systemUptime - negotiationStartedAt) * 1000)
            defer {
                if outcome != .committed { next.playbackTracker?.releasePreparedResources() }
            }
            guard candidateStillCurrent() else { return }
            // Plan the renderer while the HLS manifest and segment load.
            // Revalidate position and reserve after both preparations return.
            if keepPlayingDuringPreparation {
                let liveState = oldControls.runtimeState(orientationMode: orientation)
                next = (target.tracks != nil || target.qualityID != nil)
                    ? next.applyingSourceTrackRuntimePreferences(liveState)
                    : next.applyingRuntimePreferences(liveState)
            }
            let launch = next.greenfieldPlaybackLaunchRequest(playbackModePreference: activeRequest.intent.playbackModePreference)
            async let sessionPreparation = GreenfieldVideoPlayerModel.prepareSession(launch)
            @MainActor func recoveringEmptyOriginal() -> Bool {
                automatic?.isWeakLinkRecovery == true && oldControls.isTransportBuffering
                    && (oldControls.readRuntimeTelemetry?()["bufferedAheadSeconds"].flatMap(Double.init) ?? 0) < 0.3
            }
            let minimumReserve: Double? = automatic?.isWeakLinkRecovery == true ? 0.8 : nil
            let preparedPlayer: AVPlayer?
            if next.fileExtensionHint == "m3u8" {
                oldControls.event("replacement_warmup_started")
                preparedPlayer = await GreenfieldAVPlayerWarmup.prepare(next,
                    liveClock: keepPlayingDuringPreparation ? { oldControls.preciseCurrentSeconds } : nil,
                    isPlaying: { keepPlayingDuringPreparation && oldControls.isPlaying },
                    isAdvancing: { keepPlayingDuringPreparation && oldControls.isPlaying
                        && !oldControls.isTransportBuffering },
                    liveReserve: keepPlayingDuringPreparation ? {
                        oldControls.readRuntimeTelemetry?()["bufferedAheadSeconds"].flatMap(Double.init)
                    } : nil,
                    candidateStillCurrent: candidateStillCurrent,
                    holdForCommit: keepPlayingDuringPreparation, manifestPreflightCompleted: startedEarlyPreparation,
                    recoveringEmptyOriginal: recoveringEmptyOriginal, minimumReserve: minimumReserve,
                    report: { stage, metrics in oldControls.event("replacement_" + stage, metrics: metrics) })
                guard candidateStillCurrent() else {
                    preparedPlayer?.pause()
                    preparedPlayer?.replaceCurrentItem(with: nil)
                    return
                }
                guard preparedPlayer != nil else {
                    automatic?.onCandidatePreparationFailed?(next)
                    outcome = .failed
                    return
                }
                oldControls.event("replacement_warmup_completed")
            } else { preparedPlayer = nil }
            defer {
                if outcome != .committed {
                    preparedPlayer?.pause()
                    preparedPlayer?.replaceCurrentItem(with: nil)
                }
            }
            let preparedSession: GreenfieldVideoPlayerModel.PreparedSession
            do { preparedSession = try await sessionPreparation }
            catch {
                if candidateStillCurrent() { outcome = .failed }
                return
            }
            guard candidateStillCurrent() else { return }
#if canImport(KSPlayer)
            var nextKSCoordinator: KSVideoPlayer.Coordinator?
            if preparedSession.result.plan.enginePolicy == .ksPlayer {
                oldControls.event("replacement_warmup_started", metrics: ["candidateEngine": "KSPlayer"])
                nextKSCoordinator = await GreenfieldKSPlayerRenderer.prepareReplacement(
                    plan: preparedSession.result.plan, controls: ksControls,
                    liveClock: { keepPlayingDuringPreparation ? oldControls.preciseCurrentSeconds : preparedSession.result.plan.timeline.startTime },
                    isPlaying: { keepPlayingDuringPreparation && oldControls.isPlaying },
                    report: { stage, metrics in oldControls.event("replacement_" + stage, metrics: metrics) })
                guard candidateStillCurrent() else { nextKSCoordinator?.resetPlayer(); return }
                guard nextKSCoordinator != nil else {
                    automatic?.onCandidatePreparationFailed?(next)
                    outcome = .failed
                    return
                }
            }
#endif
            guard candidateStillCurrent() else {
#if canImport(KSPlayer)
                nextKSCoordinator?.resetPlayer()
#endif
                return
            }
            let finalPaused = attempt.startsPaused ?? !oldControls.wantsPlayback
            let candidateRanges = preparedPlayer?.currentItem?.loadedTimeRanges.map {
                (start: $0.timeRangeValue.start.seconds, end: $0.timeRangeValue.end.seconds)
            } ?? []
            let candidateBufferAhead = PlaybackBufferedReservePolicy.seconds(
                at: preparedPlayer?.currentTime().seconds ?? -1, ranges: candidateRanges) ?? 0
            if let preparedPlayer, let item = preparedPlayer.currentItem {
                let candidateSeconds = preparedPlayer.currentTime().seconds
                let liveSeconds = keepPlayingDuringPreparation
                    ? oldControls.preciseCurrentSeconds : preparedPlayer.currentTime().seconds
                guard item.status == .readyToPlay, !item.isPlaybackBufferEmpty,
                      PlaybackHandoffReadinessPolicy.canCommit(candidate: candidateSeconds,
                          live: liveSeconds, ranges: candidateRanges,
                          recoveringEmptyOriginal: recoveringEmptyOriginal(), minimumReserve: minimumReserve) else {
                    oldControls.event("replacement_warmup_failed", metrics: [
                        "stage": "commitRevalidation", "candidateSeconds": String(candidateSeconds),
                        "liveSeconds": String(liveSeconds), "candidateBufferAheadSeconds": String(candidateBufferAhead)
                    ])
                    automatic?.onCandidatePreparationFailed?(next)
                    outcome = .failed
                    return
                }
            }
            let commitAt = ProcessInfo.processInfo.systemUptime
            oldControls.event("replacement_committed", metrics: ["seconds": String(oldControls.currentSeconds),
                "speculativeToCommitMs": automatic?.speculativeStartedAt.map { String(Int((commitAt - $0) * 1000)) } ?? "none",
                "candidateWaitIncludesSpeculation": String(automatic?.earlyPreparation != nil),
                "likelyToKeepUp": preparedPlayer?.currentItem.map { String($0.isPlaybackLikelyToKeepUp) } ?? "unknown",
                "decisionToCommitMs": String(Int((commitAt - trackPreparationStartedAt) * 1000)),
                "negotiationMs": automatic?.earlyPreparation == nil ? String(negotiationMs) : "seeSpeculativeNegotiated",
                "candidateAcquisitionMs": String(negotiationMs),
                "candidateSeconds": String(preparedPlayer?.currentTime().seconds ?? -1),
                "candidateBufferAheadSeconds": String(candidateBufferAhead),
                "startsPaused": String(finalPaused),
                "fromQualityID": outgoingRequest.selectedQualityID ?? "auto",
                "toQualityID": next.selectedQualityID ?? "auto",
                "fromTraceID": outgoingRequest.playbackTraceID ?? "-",
                "toTraceID": next.playbackTraceID ?? "-",
                "parentTraceID": next.parentPlaybackTraceID ?? outgoingRequest.playbackTraceID ?? "-"])
            if let qualityID = target.qualityID {
                DiagnosticLogStore.shared.record(
                    .info,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.quality_switch_ready",
                    details: [
                        "target": qualityID,
                        "extension": next.fileExtensionHint,
                        "playbackTraceID": next.playbackTraceID ?? "-",
                        "parentPlaybackTraceID": next.parentPlaybackTraceID ?? outgoingRequest.playbackTraceID ?? "-"
                    ]
                )
            }
            oldControls.pauseForExternalHandoff()
            let recoveryResume: GreenfieldVideoPlayerModel.RecoveryResume? =
                automatic?.isWeakLinkRecovery == true && !oldControls.hasUserSeekInSession
                ? model.pendingRecoveryResume : nil
            model.stop(reportStop: activeRequest.mediaRequest?.playbackTracker !== next.playbackTracker)
            ksControls.startsPaused = finalPaused
            avControls.startsPaused = finalPaused
            ksControls.traceID = launch.playbackTraceID
            avControls.traceID = launch.playbackTraceID
            ksControls.pipInitialExternalSubtitleURL = next.externalSubtitleURL
            ksControls.pipExternalSubtitle.setURL(next.externalSubtitleURL)
#if canImport(KSPlayer)
            preparedKSCoordinator = nextKSCoordinator
#endif
            replacementRequest = launch
            if target.item != nil { attemptedShadowOriginalRecovery = false }
            // Automatic replacements restart the sampling task above. Keep
            // their cooldown in this view; only a successful user source
            // change (including another episode) starts a new prediction budget.
            let now = ProcessInfo.processInfo.systemUptime
            if !target.isAutomatic {
                predictiveCooldown.manualSourceCommitted()
                publicWiFiRecoveryHold = PlaybackWeakRouteHold()
                publicWiFiRecoveryNotice = nil
                upshiftPolicy.manualSourceCommitted(now: now)
            } else {
                if automatic?.isWeakLinkRecovery == true {
                    publicWiFiRecoveryHold.commit()
                    publicWiFiRecoveryNotice = "player.status.weak_link_rendition"
                }
                upshiftPolicy.noteCommittedStream(
                    now: now,
                    ceiling: next.streamBitrateCeiling,
                    wasUpshift: automatic?.isUpshift == true,
                    wasDownshift: automatic?.isDownshift == true
                )
            }
            model.start(launch, preparedPlayer: preparedPlayer, preparedSession: preparedSession,
                        recoveryResume: recoveryResume)
            outcome = .committed
        }
    }

}

extension MediaPlaybackRuntimeState {
    func atSourcePosition(_ seconds: Double, duration: Double) -> Self {
        Self(normalizedPosition: duration.isFinite && duration > 0 ? min(max(seconds / duration, 0), 1) : nil,
            positionSeconds: seconds, playbackRate: playbackRate,
            audioTrackOrdinal: audioTrackOrdinal, subtitleTrackOrdinal: subtitleTrackOrdinal,
            subtitlesDisabled: subtitlesDisabled, subtitleSelectionKnown: subtitleSelectionKnown,
            orientationMode: orientationMode, sourceAudioStreamIndex: sourceAudioStreamIndex,
            sourceSubtitleStreamIndex: sourceSubtitleStreamIndex, activeExternalSubtitleURL: activeExternalSubtitleURL)
    }
}

extension MediaPlaybackRequest {
    func confirmedSourceChangeTracks(for state: MediaPlaybackRuntimeState) -> PlaybackSourceChangeCoordinator.Tracks? {
        guard state.subtitleSelectionKnown, let audio = state.sourceAudioStreamIndex,
              sourceAudioTracks.filter({ $0.id == audio }).count == 1 else { return nil }
        if let url = state.activeExternalSubtitleURL {
            let matches = sourceSubtitleTracks.filter { $0.externalURL == url }
            guard matches.count == 1 else { return nil }
            return .init(audio: audio, subtitle: matches[0].id)
        }
        if state.subtitlesDisabled {
            // A missing server subtitle index can still mean burn-in of the
            // server's default. Only an explicit Off proves this selection.
            return greenfieldSubtitlesDisabled ? .init(audio: audio, subtitle: nil) : nil
        }
        guard let subtitle = state.sourceSubtitleStreamIndex,
              sourceSubtitleTracks.filter({ $0.id == subtitle }).count == 1 else { return nil }
        return .init(audio: audio, subtitle: subtitle)
    }
}

@MainActor
final class GreenfieldVideoPlayerModel: ObservableObject {
    @Published private(set) var player: AVPlayer = {
        let local = AVPlayer()
        local.allowsExternalPlayback = false
        return local
    }()
    private var preparedPlayer: AVPlayer?
    weak var avControls: GreenfieldPlaybackControls?
    weak var ksControls: GreenfieldPlaybackControls?
    private var avWantsPlayback = true
    private var avInitialSeekPending = false
    private var avInitialSeekCompleted = false
    private var avItemWasPrewarmed = false
    private var avRetainsHandoffBuffer = false
    struct RecoveryResume {
        let traceID: String
        let start: TimeInterval
    }
    private var recoveryResume: RecoveryResume?
    var pendingRecoveryResume: RecoveryResume? {
        guard !didObserveResumeProgress, let traceID = request?.playbackTraceID,
              let plan = renderingPlan, plan.timeline.startTime > 0 else { return nil }
        return recoveryResume ?? RecoveryResume(traceID: traceID, start: plan.timeline.startTime)
    }
    private var shapesWiFiRendition: Bool {
        renderingPlan?.usesNamedWiFiJellyfinRoute == true
            && request?.mediaRequest?.isServerTranscodeStream == true
    }
    private var avTimelineOffset: Double {
        // Jellyfin VOD HLS exposes the full media timeline. StartTimeTicks is
        // the requested position, not a new zero for the returned playlist.
        // Keep the request's start position, but seek AVPlayer to that position
        // and report its absolute clock without adding the position again.
        if request?.intent.sourceKind == .jellyfin,
           request?.fileExtensionHint?.lowercased() == "m3u8" { return 0 }
        return request?.mediaRequest?.rendererTimelineOffsetSeconds ?? 0
    }

    @Published private(set) var isPreparing = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var debugBadge = "Greenfield"
    @Published private(set) var renderingPlan: PlaybackPlan?

    private var avChapterLoadTask: Task<Void, Never>?

    private var request: GreenfieldPlaybackLaunchRequest?
    var currentMediaRequest: MediaPlaybackRequest? { request?.mediaRequest }
    private var coordinator: PlaybackSessionCoordinator?
    private var recorder: PlaybackDiagnosticsRecorder?
    private var periodicTimeObserver: Any?
    private var itemStatusObservation: NSKeyValueObservation?
    private var endObservation: (any NSObjectProtocol)?
    var onPlaybackEnded: (() -> Void)?
    private var timeControlObservation: NSKeyValueObservation?
    private var avPiPRateObservation: (any NSObjectProtocol)?
#if DEBUG
    private var avFrameOutput: AVPlayerItemVideoOutput?
    private var avFrameProbeTask: Task<Void, Never>?
    private var avSeekObservationTask: Task<Void, Never>?
#endif
    private var telemetrySampler: PlaybackTelemetrySampler?
    private var didRecordFirstFrame = false
    private var didObserveResumeProgress = false
    private var startupClock = PlaybackClockStartupPolicy()
    private var lastResumeClock: (seconds: Double, uptime: TimeInterval)?
    private var didRecordThirtySecondCheckpoint = false
    private var continuitySample: (seconds: Double, uptime: Double)?
    private var continuousWallSeconds = 0.0
    func resetContinuity() { continuitySample = nil; continuousWallSeconds = 0 }
    private var lastTimeControlStatus: AVPlayer.TimeControlStatus?
    private var playbackTask: Task<Void, Never>?
    private let sessionLifetime = PlaybackSessionLifetime<PreparedSession> { prepared in
        await prepared.coordinator.finishPlayback(plan: prepared.finishingPlan)
    }
    private var failedRouteIDs = Set<UUID>()
    private var lastValidKSPlayerTime: (current: TimeInterval, total: TimeInterval?)?
    private var lastKSPlayerState: String?
    private var didRecordInvalidKSPlayerTime = false

    final class PreparedSession {
        let recorder: PlaybackDiagnosticsRecorder
        let coordinator: PlaybackSessionCoordinator
        let result: PlaybackSessionStartupResult
        // Alternate routes belong to this same session. Retire the installed
        // route rather than the original plan after an engine fallback.
        var finishingPlan: PlaybackPlan
        init(recorder: PlaybackDiagnosticsRecorder, coordinator: PlaybackSessionCoordinator,
             result: PlaybackSessionStartupResult) {
            self.recorder = recorder; self.coordinator = coordinator; self.result = result
            finishingPlan = result.plan
        }
    }

    static func prepareSession(
        _ request: GreenfieldPlaybackLaunchRequest,
        networkSnapshot: PlaybackNetworkSnapshot? = nil,
        enableOriginalResponseProbe: Bool = false
    ) async throws -> PreparedSession {
        let recorder = PlaybackDiagnosticsRecorder(playbackTraceID: request.playbackTraceID)
        var intent = request.intent
        var observedNetwork: PlaybackNetworkContext?
        if intent.directURL?.isFileURL != true, intent.connectionContext.addressKind != .loopback {
            let snapshot: PlaybackNetworkSnapshot
            if let networkSnapshot { snapshot = networkSnapshot }
            else { snapshot = try await PlaybackNetworkObserver.shared.snapshotForPlayback() }
            observedNetwork = snapshot.playbackContext
            intent.networkContext = intent.networkContext.observing(snapshot.playbackContext)
            await recorder.record(.networkConditionChanged, metrics: [
                "networkClass": intent.networkContext.networkClass.rawValue,
                "expensive": String(intent.networkContext.isExpensive),
                "constrained": String(intent.networkContext.isConstrained),
                "networkPathGeneration": String(snapshot.pathGeneration),
                "evidence": snapshot.playbackContext == nil ? "pathUnavailable" : "devicePathSnapshot"
            ])
        }
        #if DEBUG && os(iOS)
        // Keep the ordinary entry, resolver, route and tracks for a paired
        // resume probe. Only a matching private-LAN file may use the override.
        let environment = ProcessInfo.processInfo.environment
        if let rawSeconds = environment["NASTART_DEBUG_FIXED_START_SECONDS"],
           let seconds = Double(rawSeconds), seconds.isFinite, (0...86_400).contains(seconds),
           let rawLength = environment["NASTART_DEBUG_FIXED_START_BYTES"],
           let length = Int64(rawLength), length > 0, request.byteLength == length,
           request.duration.map({ seconds < $0 }) ?? true,
           intent.sourceKind == .dsmFile || intent.sourceKind == .jellyfin || intent.sourceKind == .webDAVFile,
           intent.connectionContext.addressKind == .privateIP,
           let observedNetwork, observedNetwork.networkClass == .wifi,
           !observedNetwork.isExpensive, !observedNetwork.isConstrained {
            intent.preferredStartTime = seconds
        }
        #endif
        let resolver = URLPlaybackSourceResolver(
            sourceKind: request.intent.sourceKind,
            originURL: request.mediaRequest?.networkSource?.originURL,
            fileExtensionHint: request.fileExtensionHint,
            mimeHint: request.mimeHint,
            certificatePolicy: request.certificatePolicy,
            byteLength: request.byteLength,
            duration: request.duration,
            estimatedBitrate: request.estimatedBitrate,
            tracks: request.tracks,
            subtitles: request.subtitles,
            alternateRoutes: request.alternateRoutes
        )
        let coordinator = PlaybackSessionCoordinator(
            resolver: resolver,
            diagnostics: recorder
        )
        #if DEBUG && os(iOS)
        let allowsDebugStartFromHead = enableOriginalResponseProbe
        #else
        let allowsDebugStartFromHead = false
        #endif
        let result = try await coordinator.prepare(intent, onPrimaryRouteSelected: { [observedNetwork] plan in
            guard let observedNetwork, observedNetwork.networkClass == .wifi,
                  !observedNetwork.isExpensive, !observedNetwork.isConstrained,
                  plan.intent.connectionContext.addressKind == .privateIP, plan.timeline.offset == 0,
                  plan.primaryRoute.routeKind == .localRangeProxy,
                  plan.primaryRoute.playMethod == .directPlay, plan.enginePolicy == .ksPlayer else { return }
            let container = plan.primaryRoute.containerHint ?? plan.primaryRoute.url.pathExtension
            let isLANResume = plan.timeline.startTime > 0 && plan.isWiFiJellyfinOriginal
                && container.lowercased() == "mkv"
            guard isLANResume || (allowsDebugStartFromHead && plan.timeline.startTime == 0) else { return }
            // A decoder opening this same route can take over the finite GET.
            // The proxy expires an unclaimed slot and keeps Range validation.
            _ = AuthenticatedMediaStreamProxy.shared.prepareOriginalResponse(plan.primaryRoute.url)
        })
        return PreparedSession(recorder: recorder, coordinator: coordinator, result: result)
    }

    func start(_ request: GreenfieldPlaybackLaunchRequest, preparedPlayer: AVPlayer? = nil,
               preparedSession: PreparedSession? = nil, recoveryResume: RecoveryResume? = nil) {
        guard playbackTask == nil, let ticket = sessionLifetime.beginInitial() else { return }
        self.preparedPlayer = preparedPlayer
        self.request = request
        self.recoveryResume = recoveryResume
        if preparedSession == nil, let traceID = request.playbackTraceID {
            let plannedStart = request.intent.preferredStartTime ?? 0
            PlaybackColdStartTracer.shared.recordPlayTap(
                traceID: traceID,
                entrySource: "player.\(request.intent.sourceKind.rawValue)",
                isResume: plannedStart > 0,
                plannedStartSeconds: plannedStart,
                container: request.fileExtensionHint,
                bitrate: request.estimatedBitrate,
                networkType: PlaybackNetworkObserver.shared.snapshot().cacheKey
            )
            if let directURL = request.intent.directURL {
                let isTranscode = request.mediaRequest?.isServerTranscodeStream == true
                PlaybackColdStartTracer.shared.recordMediaURLReady(
                    traceID: traceID,
                    playbackInfoMs: nil,
                    route: isTranscode ? .transcode : .direct,
                    viaLocalProxy: PlaybackColdStartTracer.isLoopbackProxy(directURL)
                )
            }
        }
        isPreparing = true
        errorMessage = nil
        debugBadge = "Greenfield preparing"
        do {
            // AVPlayer does not configure this itself. A public NAS may start
            // directly in AVPlayer without ever creating the KS renderer.
            try GreenfieldPlaybackAudioSession.activate()
            let audio = AVAudioSession.sharedInstance()
            avControls?.event("audio_session_ready", metrics: [
                "category": audio.category.rawValue, "mode": audio.mode.rawValue,
                "requestSubtitleMode": request.subtitles?.mode.rawValue ?? "none",
                "requestSubtitleID": request.tracks.selectedSourceSubtitleTrackID ?? "none",
                "requestAudioID": request.tracks.selectedSourceAudioTrackID ?? "none",
                "requestSubtitleCount": String(request.tracks.sourceSubtitleTracks.count),
                "mediaSubtitleID": request.mediaRequest?.selectedSourceSubtitleTrackID.map(String.init) ?? "none",
                "mediaSubtitleDisabled": request.mediaRequest.map { String($0.prefersSubtitlesDisabled) } ?? "unknown",
                "outputVolume": String(audio.outputVolume),
                "outputs": audio.currentRoute.outputs.map { $0.portType.rawValue }.joined(separator: ",")
            ])
        } catch {
            avControls?.event("audio_session_failed", metrics: ["error": error.localizedDescription])
        }

        if let preparedSession {
            // Publish the ready replacement in the same UI transaction as stop;
            // do not render an intermediate empty/loading surface.
            guard sessionLifetime.commit(preparedSession, for: ticket) else {
                Task { await sessionLifetime.discard(preparedSession) }
                return
            }
            installPreparedSession(preparedSession)
            playbackTask = Task {}
            return
        }
        playbackTask = Task { [weak self] in
            guard let self else { return }
            do {
                #if DEBUG && os(iOS)
                let probeEnabled = ProcessInfo.processInfo.environment["NASTART_ORIGINAL_RESPONSE_PROBE"] == "1"
                #else
                let probeEnabled = false
                #endif
                let prepared = try await Self.prepareSession(request, enableOriginalResponseProbe: probeEnabled)
                guard self.sessionLifetime.commit(prepared, for: ticket) else {
                    await self.sessionLifetime.discard(prepared)
                    return
                }
                self.installPreparedSession(prepared)
            } catch {
                guard self.sessionLifetime.fail(ticket), !Task.isCancelled else { return }
                self.isPreparing = false
                self.errorMessage = error.localizedDescription
                self.debugBadge = "Greenfield failed"
            }
        }
    }

    private func installPreparedSession(_ prepared: PreparedSession) {
        recorder = prepared.recorder
        coordinator = prepared.coordinator
        let result = prepared.result
        renderingPlan = result.plan
        if requiresLinkedKSPlayer(for: result.plan) {
            handleRequiredKSPlayerMissing(result.plan)
        } else if shouldUseKSPlayerRenderer(for: result.plan) {
            player.replaceCurrentItem(with: nil)
            installTelemetrySampler(for: result.plan, engineName: "KSPlayer")
            telemetrySampler?.sampleKSPlayer(state: "rendererSelected", reason: "planReady", force: true)
        } else { installPlayerItem(for: result.plan) }
        isPreparing = false
        recordPlanReady(result)
    }

    func stopRetainedPictureInPicture(at seconds: Double) {
        stop(finalPositionSeconds: seconds)
        // A restore interrupted by close can still deliver onDisappear.
        request = nil
    }

    func stop(reportStop: Bool = true, finalPositionSeconds: Double? = nil) {
        if reportStop {
            request?.mediaRequest?.playbackTracker?.stopped(failed: errorMessage != nil,
                                                         positionSeconds: finalPositionSeconds)
        }
        playbackTask?.cancel()
        playbackTask = nil
        avChapterLoadTask?.cancel()
        avChapterLoadTask = nil
        player.pause()
        if let periodicTimeObserver {
            player.removeTimeObserver(periodicTimeObserver)
            self.periodicTimeObserver = nil
        }
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
        removeEndObservation()
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        removeAVPiPRateObservation()
        telemetrySampler?.stop(reason: "viewDisappear")
        telemetrySampler = nil
        sessionLifetime.end()
        coordinator = nil
        player.replaceCurrentItem(with: nil)
#if DEBUG
        avFrameProbeTask?.cancel()
        avFrameProbeTask = nil
        avSeekObservationTask?.cancel()
        avSeekObservationTask = nil
        avFrameOutput = nil
#endif
        avControls?.disconnect()
        avInitialSeekPending = false
        avRetainsHandoffBuffer = false
        renderingPlan = nil
        failedRouteIDs.removeAll()
        resetRouteObservations()
    }

    private func resetRouteObservations() {
        lastValidKSPlayerTime = nil
        lastKSPlayerState = nil
        didRecordInvalidKSPlayerTime = false
        didRecordFirstFrame = false
        didObserveResumeProgress = false
        startupClock = PlaybackClockStartupPolicy()
        lastResumeClock = nil
        didRecordThirtySecondCheckpoint = false
        resetContinuity()
        lastTimeControlStatus = nil
    }

    func checkpointPlaybackProgress(controls: GreenfieldPlaybackControls) {
        let activeControls = renderingPlan?.enginePolicy == .ksPlayer
            && PlaybackEngineAvailability.ksPlayerLinked ? ksControls : avControls
        guard activeControls === controls else { return }
        controls.checkpointPlaybackProgress(using: request?.mediaRequest?.playbackTracker)
    }

    func handleKSPlayerRendererUnsupported() {
        guard let renderingPlan else { return }
        debugBadge = fallbackBadge(for: renderingPlan, reason: "unsupported")
        installPlayerItem(for: renderingPlan)
    }

    func handleKSPlayerStateChanged(_ state: String) {
        guard let plan = renderingPlan else { return }
        lastKSPlayerState = state
        if state == "paused" || state == "buffering" { resetContinuity() }
        debugBadge = [
            "Greenfield",
            "KSPlayer \(state)",
            plan.primaryRoute.routeKind.rawValue,
            plan.intent.connectionContext.addressKind.rawValue
        ].joined(separator: " / ")
        telemetrySampler?.sampleKSPlayer(
            state: state,
            runtimeMetrics: ksControls?.readRuntimeTelemetry?() ?? [:],
            reason: "stateChanged",
            force: state == "error"
        )
        let recorder = recorder
        Task {
            await recorder?.record(
                state == "error" ? .playbackFailed : .engineReady,
                plan: plan,
                engineName: "KSPlayer",
                metrics: ["state": state]
            )
        }
        if state == "error" {
            if activateAlternateRoute(after: plan, reason: "ksPlayerStateError") {
                return
            }
            errorMessage = NSLocalizedString("player.load_failed", comment: "")
        }
    }

    func handleKSPlayerPlaybackTime(_ currentTime: TimeInterval, _ totalTime: TimeInterval) {
        guard let plan = renderingPlan else { return }
        guard let playbackTime = sanitizedKSPlayerTime(
            currentTime: currentTime,
            totalTime: totalTime,
            plan: plan
        ) else {
            if !didRecordInvalidKSPlayerTime {
                didRecordInvalidKSPlayerTime = true
                telemetrySampler?.sampleKSPlayer(
                    state: "invalidTime",
                    reason: "invalidPlaybackTime",
                    force: true
                )
                let recorder = recorder
                let lastState = lastKSPlayerState ?? "-"
                Task {
                    await recorder?.record(
                        .engineReady,
                        plan: plan,
                        engineName: "KSPlayer",
                        metrics: [
                            "state": "invalidPlaybackTime",
                            "currentSecondsRaw": Self.formatDiagnosticSeconds(currentTime),
                            "durationSecondsRaw": Self.formatDiagnosticSeconds(totalTime),
                            "lastState": lastState
                        ]
                    )
                }
            }
            return
        }
        if isSyntheticKSPlayerFinishTime(playbackTime, plan: plan) {
            telemetrySampler?.sampleKSPlayer(
                state: "finishTimeBeforeFirstFrame",
                reason: "syntheticFinishTime",
                force: true
            )
            let recorder = recorder
            Task {
                await recorder?.record(
                    .engineReady,
                    plan: plan,
                    engineName: "KSPlayer",
                    metrics: [
                        "state": "syntheticFinishTime",
                        "currentSeconds": Self.formatDiagnosticSeconds(playbackTime.current),
                        "durationSeconds": Self.formatDiagnosticSeconds(playbackTime.total),
                        "lastState": lastKSPlayerState ?? "-"
                    ]
                )
            }
            return
        }

        let observedDuration = ksControls?.establishedKSTransportDuration(for: plan) ?? playbackTime.total
        lastValidKSPlayerTime = (playbackTime.current, observedDuration)
        handlePlaybackTime(playbackTime.current, usesKSPlayer: true)
        telemetrySampler?.sampleKSPlayer(
            currentTime: playbackTime.current,
            totalTime: observedDuration,
            runtimeMetrics: ksControls?.readRuntimeTelemetry?() ?? [:],
            reason: "playbackTick"
        )
        if let duration = observedDuration, duration > 0, plan.timeline.duration == nil {
            let recorder = recorder
            Task {
                await recorder?.record(
                    .bufferUpdated,
                    plan: plan,
                    engineName: "KSPlayer",
                    metrics: [
                        "currentSeconds": String(format: "%.1f", playbackTime.current),
                        "durationSeconds": String(format: "%.1f", duration)
                    ]
                )
            }
        }
    }

    func handleKSPlayerFinished(
        _ errorDescription: String?,
        snapshot: GreenfieldKSPlayerRuntimeSnapshot?
    ) {
        guard let plan = renderingPlan else { return }
        let isPrematureEnd = errorDescription == nil && isKSPlayerPrematureEnd(plan: plan)
        let finishState: String
        if isPrematureEnd {
            finishState = "prematureFinished"
        } else if errorDescription == nil {
            finishState = "finished"
        } else {
            finishState = "finishedWithError"
        }
        telemetrySampler?.sampleKSPlayer(
            state: finishState,
            reason: "finished",
            force: true
        )
        if let errorDescription {
            let sourceFailure = request?.mediaRequest?.networkSource?.playbackFailureMessage
            if sourceFailure == nil, activateAlternateRoute(after: plan, reason: "ksPlayerFinished") {
                return
            }
            // Engine text such as "avformat can't open input" stays in diagnostics only.
            errorMessage = sourceFailure ?? NSLocalizedString("player.load_failed.open_input", comment: "")
            debugBadge = "KSPlayer failed"
            recordPlayerFailure(
                plan: plan,
                error: nil,
                stage: "ksPlayerFinished:\(errorDescription)",
                snapshot: snapshot
            )
            return
        }
        if isPrematureEnd {
            let stage = didRecordFirstFrame
                ? "ksPlayerPrematureEnd"
                : "ksPlayerFinishedBeforeFirstFrame"
            recordKSPlayerPlaybackEnded(
                plan: plan,
                stage: stage,
                premature: true,
                snapshot: snapshot
            )
            let sourceFailure = request?.mediaRequest?.networkSource?.playbackFailureMessage
            if sourceFailure == nil, activateAlternateRoute(after: plan, reason: stage) {
                return
            }
            errorMessage = sourceFailure ?? NSLocalizedString("player.load_failed", comment: "")
            debugBadge = "KSPlayer ended early"
            recordPlayerFailure(plan: plan, error: nil, stage: stage, snapshot: snapshot)
            return
        }
        recordKSPlayerPlaybackEnded(
            plan: plan,
            stage: "ksPlayerFinished",
            premature: false,
            snapshot: snapshot
        )
        let coordinator = coordinator
        Task {
            await coordinator?.finishPlayback(plan: plan)
        }
        onPlaybackEnded?()
        ksControls?.isPlaying = false
        ksControls?.isTransportBuffering = false
    }

    private func sanitizedKSPlayerTime(
        currentTime: TimeInterval,
        totalTime: TimeInterval,
        plan: PlaybackPlan
    ) -> (current: TimeInterval, total: TimeInterval?)? {
        let maxStandaloneDuration: TimeInterval = 24 * 60 * 60
        guard currentTime.isFinite, currentTime >= 0 else { return nil }

        let sanitizedTotal: TimeInterval? = {
            guard totalTime.isFinite, totalTime > 0, totalTime <= maxStandaloneDuration else {
                return nil
            }
            return totalTime
        }()
        let expectedDuration = plan.timeline.duration ?? ksControls?.establishedKSTransportDuration(for: plan) ?? sanitizedTotal
        if let expectedDuration, expectedDuration > 0 {
            let upperBound = max(
                expectedDuration + 10,
                max(plan.timeline.startTime, 0) + 10
            )
            guard currentTime <= upperBound else { return nil }
        } else {
            guard currentTime <= maxStandaloneDuration else { return nil }
        }
        return (currentTime, sanitizedTotal)
    }

    private func isSyntheticKSPlayerFinishTime(
        _ playbackTime: (current: TimeInterval, total: TimeInterval?),
        plan: PlaybackPlan
    ) -> Bool {
        guard !didRecordFirstFrame,
              let total = playbackTime.total,
              total > 1,
              abs(playbackTime.current - total) < 0.001
        else {
            return false
        }
        let startTime = max(plan.timeline.startTime, 0)
        return playbackTime.current > startTime + 1
    }

    private func isKSPlayerPrematureEnd(plan: PlaybackPlan) -> Bool {
        if !didRecordFirstFrame {
            return true
        }
        let expectedDuration = plan.timeline.duration ?? lastValidKSPlayerTime?.total
        guard let expectedDuration, expectedDuration > 30 else {
            return false
        }
        let startTime = max(plan.timeline.startTime, 0)
        let lastCurrent = lastValidKSPlayerTime?.current ?? startTime
        return lastCurrent < min(startTime + 1, expectedDuration - 1)
    }

    private func recordKSPlayerPlaybackEnded(
        plan: PlaybackPlan,
        stage: String,
        premature: Bool,
        snapshot: GreenfieldKSPlayerRuntimeSnapshot? = nil
    ) {
        var metrics = [
            "stage": stage,
            "premature": premature ? "yes" : "no",
            "didRecordFirstFrame": didRecordFirstFrame ? "yes" : "no",
            "lastState": lastKSPlayerState ?? "-"
        ]
        if let lastValidKSPlayerTime {
            metrics["lastCurrentSeconds"] = Self.formatDiagnosticSeconds(lastValidKSPlayerTime.current)
            metrics["lastDurationSeconds"] = Self.formatDiagnosticSeconds(lastValidKSPlayerTime.total)
        }
        if let snapshot {
            metrics.merge(snapshot.diagnostics) { current, _ in current }
        }
        let recorder = recorder
        Task {
            await recorder?.record(
                .playbackEnded,
                plan: plan,
                engineName: "KSPlayer",
                metrics: metrics
            )
        }
    }

    private static func formatDiagnosticSeconds(_ value: TimeInterval?) -> String {
        guard let value, value.isFinite else { return "-" }
        return String(format: "%.3f", value)
    }

    func handleKSPlayerBufferChanged(_ bufferedCount: Int, _ consumeTime: TimeInterval) {
        guard let plan = renderingPlan else { return }
        telemetrySampler?.sampleKSPlayer(
            bufferedCount: bufferedCount,
            consumeTime: consumeTime,
            reason: "bufferChanged"
        )
        let recorder = recorder
        Task {
            await recorder?.record(
                .bufferUpdated,
                plan: plan,
                engineName: "KSPlayer",
                metrics: [
                    "bufferedCount": String(bufferedCount),
                    "consumeMs": String(Int((consumeTime * 1000).rounded()))
                ]
            )
        }
    }

    private func removeEndObservation() {
        if let endObservation { NotificationCenter.default.removeObserver(endObservation) }
        endObservation = nil
    }

    func applyAVSubtitleAppearance(
        _ appearance: PlaybackSubtitleAppearance,
        to targetItem: AVPlayerItem? = nil,
        plan: PlaybackPlan? = nil
    ) {
        guard let item = targetItem ?? player.currentItem else { return }
        let fontPercent = min(10.0, max(3.0, 5.0 * Double(appearance.scalePreset.multiplier)))
        let linePosition = min(95.0, max(12.0, 90.0 - PlaybackSubtitleAppearance.clampedVerticalOffset(appearance.verticalOffsetFraction) * 100.0))
        if let style = AVTextStyleRule(textMarkupAttributes: [
            kCMTextMarkupAttribute_ForegroundColorARGB as String: [1.0, 1.0, 1.0, 1.0],
            kCMTextMarkupAttribute_BackgroundColorARGB as String: [0.0, 0.0, 0.0, 0.0],
            kCMTextMarkupAttribute_CharacterBackgroundColorARGB as String: [0.0, 0.0, 0.0, 0.0],
            kCMTextMarkupAttribute_BaseFontSizePercentageRelativeToVideoHeight as String: fontPercent,
            kCMTextMarkupAttribute_TextPositionPercentageRelativeToWritingDirection as String: 50.0,
            kCMTextMarkupAttribute_OrthogonalLinePositionPercentageRelativeToWritingDirection as String: linePosition
        ]) {
            item.textStyleRules = [style]
            if let plan { recordAVHandoffBoundary("afterTextStyle", plan: plan) }
        }
    }

    private func removeAVPiPRateObservation() {
        if let observer = avPiPRateObservation {
            NotificationCenter.default.removeObserver(observer)
            avPiPRateObservation = nil
        }
    }

    private func installPlayerItem(for plan: PlaybackPlan) {
        removeEndObservation()
        removeAVPiPRateObservation()
        if plan.intent.sourceKind == .jellyfin {
            AuthenticatedMediaStreamProxy.shared.setPlaylistStart(plan.primaryRoute.url, seconds: plan.timeline.startTime)
        }
        let item: AVPlayerItem
        if let preparedPlayer, let preparedItem = preparedPlayer.currentItem,
           (preparedItem.asset as? AVURLAsset)?.url == plan.primaryRoute.url {
            player = preparedPlayer
            item = preparedItem
            avItemWasPrewarmed = true
            avRetainsHandoffBuffer = true
            recordAVHandoffBoundary("beforeConfiguration", plan: plan)
            // Warmup disables automatic waiting to align clocks. Restore normal
            // AVPlayer buffering before the candidate becomes the live stream.
            player.automaticallyWaitsToMinimizeStalling = true
            recordAVHandoffBoundary("afterWaitingPolicy", plan: plan)
            item.preferredForwardBufferDuration = 3
            recordAVHandoffBoundary("afterForwardBuffer", plan: plan)
        } else {
            item = AVPlayerItem(url: plan.primaryRoute.url)
            item.preferredForwardBufferDuration = 0.5
            avItemWasPrewarmed = false
            avRetainsHandoffBuffer = false
        }
        preparedPlayer = nil
        applyAVSubtitleAppearance(PlaybackSubtitleAppearanceStore.shared.appearance, to: item, plan: plan)
#if DEBUG
        // Adding an output to a decoded item can flush its pipeline and create
        // an empty-buffer wait caused by diagnostics. Adopt the warmup output
        // with the prepared item instead of attaching a second consumer.
        let output: AVPlayerItemVideoOutput
        if avRetainsHandoffBuffer,
           let decodedOutput = item.outputs.compactMap({ $0 as? AVPlayerItemVideoOutput }).first {
            output = decodedOutput
        } else {
            output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
            item.add(output)
        }
        output.suppressesPlayerRendering = false
        avFrameOutput = output
        recordAVHandoffBoundary("afterVideoOutput", plan: plan)
#endif
        installTelemetrySampler(for: plan, engineName: fallbackRendererName(for: plan))
        telemetrySampler?.sampleAVPlayer(player, item: item, reason: "itemInstalled", force: true)
        itemStatusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            Task { @MainActor [weak self] in
                guard self?.player.currentItem === item else { return }
                self?.handleItemStatus(item.status)
            }
        }
        if onPlaybackEnded != nil {
            endObservation = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self, weak item] _ in
                Task { @MainActor [weak self, weak item] in
                    guard let self, let item, self.player.currentItem === item,
                          self.renderingPlan?.id == plan.id else { return }
                    self.avWantsPlayback = false
                    self.avControls?.isPlaying = false
                    self.onPlaybackEnded?()
                }
            }
        }
        avPiPRateObservation = NotificationCenter.default.addObserver(forName: AVPlayer.rateDidChangeNotification,
            object: player, queue: .main) { [weak self, weak item] note in
            guard note.userInfo?[AVPlayer.rateDidChangeReasonKey] as? AVPlayer.RateDidChangeReason == .setRateCalled
            else { return }
            MainActor.assumeIsolated {
                guard let self, let item, self.player.currentItem === item,
                      let controls = self.avControls, controls.ownsSystemPiPPlayback(planID: plan.id),
                      !controls.hasPendingSeek else { return }
                let playing = self.player.rate != 0
                self.avWantsPlayback = playing
                controls.applySystemPiPPlayback(playing)
            }
        }
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) {
            [weak self] player, _ in
            Task { @MainActor [weak self] in
                guard self?.player === player else { return }
                self?.handleTimeControlStatus(player.timeControlStatus)
            }
        }
        periodicTimeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard self.player.currentItem === item else { return }
                self.updateAVClock(time.seconds)
                self.telemetrySampler?.sampleAVPlayer(
                    self.player,
                    item: self.player.currentItem,
                    reason: "playbackTick"
                )
            }
        }
        avWantsPlayback = !(avControls?.startsPaused ?? false)
        avInitialSeekPending = true
        avInitialSeekCompleted = false
        connectAVControls(plan: plan)
        avControls?.startsPaused = false
        if player.currentItem !== item { player.replaceCurrentItem(with: item) }
        if !avItemWasPrewarmed {
            // Queue the real resume target while the asset is loading, just as
            // in quality warmup. Waiting for ready first can prime then flush
            // the first segment a second time. Completion and readiness may
            // arrive in either order on iOS 16; both gate playback/preroll.
            let target = max(0, plan.timeline.startTime - avTimelineOffset)
            player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                        toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] completed in
                Task { @MainActor in
                    guard let self, self.player.currentItem === item else { return }
                    guard completed else {
                        self.errorMessage = NSLocalizedString("player.load_failed", comment: "")
                        self.recordPlayerFailure(plan: plan, error: nil, stage: "avInitialSeekFailed")
                        return
                    }
                    self.avInitialSeekCompleted = true
                    self.finishInitialAVSeek(item)
                }
            }
        }
    }

    /// Synchronous snapshots keep configuration boundaries independent of the
    /// telemetry sampler's asynchronous emissions and stall bookkeeping.
    private func recordAVHandoffBoundary(_ stage: String, plan: PlaybackPlan) {
#if DEBUG
        guard avRetainsHandoffBuffer, let item = player.currentItem else { return }
        let clock = player.currentTime().seconds
        let reserve = PlaybackBufferedReservePolicy.seconds(at: clock,
            ranges: item.loadedTimeRanges.map {
                (start: $0.timeRangeValue.start.seconds, end: $0.timeRangeValue.end.seconds)
            })
        let details: [String: String] = [
                "stage": stage, "engine": "AVPlayer",
                "playbackTraceID": request?.playbackTraceID ?? "-",
                "planID": String(plan.id.uuidString.prefix(8)),
                "routeID": String(plan.primaryRoute.id.uuidString.prefix(8)),
                "currentSeconds": String(clock), "rate": String(player.rate),
                "bufferAheadSeconds": reserve.map { String($0) } ?? "unknown",
                "avTimeControlState": String(player.timeControlStatus.rawValue),
                "waitingReason": player.reasonForWaitingToPlay?.rawValue ?? "-",
                "bufferEmpty": item.isPlaybackBufferEmpty ? "yes" : "no",
                "likelyToKeepUp": item.isPlaybackLikelyToKeepUp ? "yes" : "no",
                "loadedRangeCount": String(item.loadedTimeRanges.count),
                "automaticallyWaits": player.automaticallyWaitsToMinimizeStalling ? "yes" : "no",
                "preferredForwardBufferSeconds": String(item.preferredForwardBufferDuration),
                "videoOutputCount": String(item.outputs.filter { $0 is AVPlayerItemVideoOutput }.count)
            ]
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.playback.next.av_handoff_boundary", details: details)
#endif
    }

    private func connectAVControls(plan: PlaybackPlan) {
        guard let controls = avControls else { return }
        // A prepared handoff has already passed decoded alignment and reserve
        // checks. Its paused clock can be slightly below the requested target
        // after CMTime quantization and will not advance to that target.
        // Keep the cold-start guard, using the validated attached clock only
        // for an already-ready prepared item.
        let preparedClock = player.currentTime().seconds + avTimelineOffset
        let initialPosition = avItemWasPrewarmed && player.currentItem?.status == .readyToPlay
            && preparedClock.isFinite && preparedClock >= 0
            ? preparedClock : plan.timeline.startTime
        // The AV legible group cannot describe a shared text sidecar. Seed
        // the committed request separately so readiness does not erase it.
        let initialSidecar = request?.mediaRequest?.greenfieldSubtitlesDisabled == true
            ? nil : request?.mediaRequest?.externalSubtitleURL
        controls.beginSession(initialPosition: initialPosition, initialExternalSubtitleURL: initialSidecar,
                              renderingPlanID: plan.id)
        controls.engineName = "AVPlayer"
        if let catalog = request?.tracks, request?.mediaRequest?.sourceTrackRequestLoader != nil {
            controls.sourceRuntimeStreamIndexes = (
                catalog.selectedSourceAudioTrackID.flatMap(Int.init),
                catalog.selectedSourceSubtitleTrackID.flatMap(Int.init))
            controls.sourceRuntimeTracks = (
                catalog.sourceAudioTracks.firstIndex { $0.id == catalog.selectedSourceAudioTrackID },
                catalog.sourceSubtitleTracks.firstIndex { $0.id == catalog.selectedSourceSubtitleTrackID },
                request?.mediaRequest?.greenfieldSubtitlesDisabled ?? (catalog.selectedSourceSubtitleTrackID == nil)
            )
        } else { controls.sourceRuntimeTracks = nil; controls.sourceRuntimeStreamIndexes = nil }
        controls.planID = String(plan.id.uuidString.prefix(8))
        controls.routeID = String(plan.primaryRoute.id.uuidString.prefix(8))
        controls.rate = plan.intent.playbackRate
        controls.currentSeconds = plan.timeline.startTime
        controls.durationSeconds = plan.timeline.duration ?? 0
        controls.isReady = false
        controls.isPlaying = false
        controls.audioTracks = []; controls.subtitleTracks = []
        controls.selectedAudioTrackID = -1; controls.selectedSubtitleTrackID = -1
        player.isMuted = controls.isMuted
        player.defaultRate = controls.rate
        controls.pauseAction = { [weak self] in
            self?.avWantsPlayback = false
            self?.player.pause()
            self?.resetContinuity()
        }
        controls.togglePlaybackAction = { [weak self, weak controls] in
            guard let self, let controls else { return }
            self.avWantsPlayback.toggle()
            if self.avWantsPlayback {
                let isAtEnd = controls.durationSeconds > 1 && controls.currentSeconds >= controls.durationSeconds - 0.5
                if isAtEnd, controls.isSeekable {
                    controls.seekPlayback?(0)
                } else {
                    self.player.playImmediately(atRate: controls.rate)
                }
            }
            else { self.player.pause(); self.resetContinuity() }
            controls.isPlaying = self.avWantsPlayback
            controls.didTogglePlayback()
            controls.record(self.avWantsPlayback ? "play" : "pause")
        }
        controls.updateRate = { [weak self] rate in
            guard let self else { return }
            self.player.defaultRate = rate
            if self.avWantsPlayback {
                self.player.rate = rate
            }
        }
        controls.muteAction = { [weak self] in self?.player.isMuted = $0 }
        controls.canSeekAbsolute = { [weak self] seconds in
            guard let self, let item = self.player.currentItem else { return false }
            let raw = seconds - self.avTimelineOffset
            return raw >= 0 && item.seekableTimeRanges.contains {
                CMTimeRangeContainsTime($0.timeRangeValue, time: CMTime(seconds: raw, preferredTimescale: 600))
            }
        }
        controls.readPlaybackClock = { [weak self] in
            guard let self else { return .nan }
            return self.player.currentTime().seconds + self.avTimelineOffset
        }
        controls.readPlaybackIntent = { [weak self] in self?.avWantsPlayback ?? false }
        controls.readRuntimeTelemetry = { [weak self] in
            guard let self, let item = self.player.currentItem else { return [:] }
            let rawClock = self.player.currentTime().seconds
            let validRanges = item.loadedTimeRanges.map { range -> (start: Double, end: Double) in
                let timeRange = range.timeRangeValue
                return (start: timeRange.start.seconds, end: timeRange.end.seconds)
            }.filter {
                $0.start.isFinite && $0.end.isFinite && $0.start >= 0 && $0.end >= $0.start
            }.sorted { $0.start < $1.start }
            guard let ahead = PlaybackBufferedReservePolicy.seconds(
                at: rawClock,
                ranges: validRanges
            ) else { return [:] }
            var telemetry: [String: String] = [
                // AV loaded ranges use the item timeline, before the content offset.
                "bufferedAheadSeconds": String(ahead),
                "loadedRangeCount": String(validRanges.count),
                "preferredForwardBufferSeconds": String(item.preferredForwardBufferDuration)
            ]
            if let currentIndex = validRanges.firstIndex(where: { $0.start <= rawClock && rawClock <= $0.end }) {
                var currentEnd = validRanges[currentIndex].end
                var nextGap: Double?
                for range in validRanges.dropFirst(currentIndex + 1) {
                    if range.start <= currentEnd {
                        currentEnd = max(currentEnd, range.end)
                    } else {
                        nextGap = max(0, range.start - currentEnd)
                        break
                    }
                }
                if let nextGap {
                    telemetry["nextRangeGapSeconds"] = String(nextGap)
                }
            }
            return telemetry
        }
        controls.readDownloadedBytes = { [weak self] in
            guard !plan.primaryRoute.url.isFileURL,
                  let events = self?.player.currentItem?.accessLog()?.events, !events.isEmpty else { return nil }
            return events.reduce(Int64(0)) { $0 + max(0, $1.numberOfBytesTransferred) }
        }
        controls.seekPlayback = { [weak self, weak controls] seconds in
            guard let self, let controls, let item = self.player.currentItem else { return }
            let player = self.player, generation = controls.seekGeneration
            let target = max(0, seconds - self.avTimelineOffset)
#if DEBUG
            self.observeAVSeek(item: item, controls: controls, target: seconds, generation: generation)
#endif
            PlaybackSeekCommandExecutor.submit(target: target,
                isCurrent: { [weak self, weak controls, weak player] in
                    guard let self, let controls, let player else { return false }
                    return self.player === player && player.currentItem === item
                        && controls.ownsPendingSeek(generation: generation)
                }, seek: { [weak player] target, completion in
                    guard let player else { completion(false); return }
                    player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                        toleranceBefore: .zero, toleranceAfter: .zero, completionHandler: completion)
                }, willComplete: { [weak self, weak controls] completed in
                    guard let self, let controls else { return }
#if DEBUG
                    self.avSeekObservationTask?.cancel()
                    self.avSeekObservationTask = nil
                    self.recordAVSeekBoundary(item: item, controls: controls, target: seconds,
                                              stage: "completion", completed: completed)
#endif
                    controls.seekDidComplete(completed, generation: generation)
                }, restoreIntent: { [weak self, weak controls, weak player] in
                    guard let self, let controls, let player else { return }
                    if self.avWantsPlayback { player.playImmediately(atRate: controls.rate) }
                    else { player.pause() }
                }, didComplete: { [weak self, weak player] completed in
                    guard let self, let player else { return }
                    if completed {
                        self.updateAVClock(player.currentTime().seconds)
                        self.probeAVFrame(reason: "interactiveSeek")
                    }
                })
        }
        controls.audioAction = { [weak self] in self?.selectAVTrack($0, characteristic: .audible) }
        controls.subtitleAction = { [weak self] in self?.selectAVTrack($0, characteristic: .legible) }
        controls.externalSubtitleAction = { [weak self] _ in self?.selectAVTrack(-1, characteristic: .legible) }
    }

#if DEBUG
    private func recordAVSeekBoundary(item: AVPlayerItem, controls: GreenfieldPlaybackControls,
                                      target: Double, stage: String, completed: Bool? = nil) {
        func ranges(_ values: [NSValue]) -> [(start: Double, duration: Double)] {
            values.map { ($0.timeRangeValue.start.seconds, $0.timeRangeValue.duration.seconds) }
        }
        var metrics = PlaybackSeekRangeDiagnostics.fields(
            target: target - avTimelineOffset, current: player.currentTime().seconds,
            loaded: ranges(item.loadedTimeRanges), seekable: ranges(item.seekableTimeRanges))
        metrics["stage"] = stage
        metrics["seekGeneration"] = String(controls.seekGeneration)
        metrics["contentTimelineOffsetSeconds"] = String(avTimelineOffset)
        metrics["itemStatus"] = String(item.status.rawValue)
        metrics["timeControlStatus"] = String(player.timeControlStatus.rawValue)
        metrics["waitingReason"] = player.reasonForWaitingToPlay?.rawValue ?? "none"
        metrics["playbackIntent"] = String(avWantsPlayback)
        metrics["rate"] = String(player.rate)
        metrics["bufferEmpty"] = String(item.isPlaybackBufferEmpty)
        metrics["likelyToKeepUp"] = String(item.isPlaybackLikelyToKeepUp)
        metrics["completed"] = completed.map(String.init) ?? "pending"
        if let error = (item.error ?? player.error) as NSError? {
            metrics["errorDomain"] = error.domain
            metrics["errorCode"] = String(error.code)
        }
        if let access = item.accessLog()?.events.last {
            metrics["accessLogBytes"] = String(access.numberOfBytesTransferred)
            metrics["accessLogRequests"] = String(access.numberOfMediaRequests)
            metrics["accessLogStalls"] = String(access.numberOfStalls)
        }
        if let error = item.errorLog()?.events.last {
            // Error comments, URI and server address can contain private data.
            metrics["accessErrorDomain"] = error.errorDomain
            metrics["accessErrorCode"] = String(error.errorStatusCode)
        }
        controls.event("av_seek_boundary", metrics: metrics)
    }

    private func observeAVSeek(item: AVPlayerItem, controls: GreenfieldPlaybackControls,
                               target: Double, generation: Int) {
        avSeekObservationTask?.cancel()
        recordAVSeekBoundary(item: item, controls: controls, target: target, stage: "dispatch")
        avSeekObservationTask = Task { @MainActor [weak self, weak item, weak controls] in
            var previous = 0
            for seconds in [1, 3, 10, 30, 60] {
                do { try await Task.sleep(nanoseconds: UInt64(seconds - previous) * 1_000_000_000) }
                catch { return }
                previous = seconds
                guard let self, let item, let controls, self.player.currentItem === item,
                      controls.seekGeneration == generation, controls.hasPendingSeek else { return }
                self.recordAVSeekBoundary(item: item, controls: controls, target: target,
                                          stage: "pending\(seconds)s")
            }
        }
    }
#endif

    private func selectAVTrack(_ id: Int32, characteristic: AVMediaCharacteristic) {
        guard let item = player.currentItem,
              let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: characteristic) else { return }
        guard id < 0 || group.options.indices.contains(Int(id)) else { return }
        item.select(id < 0 ? nil : group.options[Int(id)], in: group)
        syncAVTracks()
        avControls?.record(characteristic == .audible ? "audioTrackRequested" : "subtitleTrackRequested", value: String(id))
    }

    private func syncAVChapters(for item: AVPlayerItem, durationHint: Double?) {
        avChapterLoadTask?.cancel()
        guard let controls = avControls else { return }
        let asset = item.asset
        avChapterLoadTask = Task { @MainActor [weak self, weak controls, weak item] in
            guard let self, let controls, let item, self.player.currentItem === item else { return }
            let locales: [Locale]
            do {
                locales = try await asset.load(.availableChapterLocales)
            } catch {
                return
            }
            guard !Task.isCancelled, self.player.currentItem === item else { return }
            let preferred = locales.isEmpty ? Locale.preferredLanguages : locales.map(\.identifier)
            let groups: [AVTimedMetadataGroup]
            do {
                groups = try await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: preferred)
            } catch {
                return
            }
            guard !Task.isCancelled, self.player.currentItem === item else { return }
            var extracted: [PlaybackChapter] = []
            extracted.reserveCapacity(groups.count)
            for (index, group) in groups.enumerated() {
                let start = group.timeRange.start.seconds
                guard start.isFinite, start >= 0 else { continue }
                let duration = group.timeRange.duration.seconds
                let end: Double? = (duration.isFinite && duration > 0) ? (start + duration) : nil
                var rawTitle = ""
                let titleItems = AVMetadataItem.metadataItems(
                    from: group.items,
                    filteredByIdentifier: .commonIdentifierTitle
                )
                if let titleItem = titleItems.first,
                   let loaded = try? await titleItem.load(.stringValue) {
                    rawTitle = loaded
                }
                guard !Task.isCancelled, self.player.currentItem === item else { return }
                let offsetStart = start + self.avTimelineOffset
                let offsetEnd = end.map { $0 + self.avTimelineOffset }
                extracted.append(PlaybackChapter(
                    id: "av-\(index)-\(Int((offsetStart * 1000).rounded()))",
                    title: rawTitle,
                    startSeconds: offsetStart,
                    endSeconds: offsetEnd
                ))
            }
            let totalDuration = durationHint ?? (controls.durationSeconds > 0 ? controls.durationSeconds : nil)
            let normalized = PlaybackChapterCatalogPolicy.normalize(extracted, totalDuration: totalDuration)
            if controls.chapters != normalized {
                controls.chapters = normalized
            }
        }
    }

    private func syncAVTracks() {
        guard let item = player.currentItem, let controls = avControls else { return }
        controls.subtitleVideoSize = item.presentationSize
        for characteristic: AVMediaCharacteristic in [.audible, .legible] {
            guard let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: characteristic) else { continue }
            let tracks = group.options.enumerated().map { PlaybackUITrack(id: Int32($0.offset), name: $0.element.displayName) }
            let selected = item.currentMediaSelection.selectedMediaOption(in: group)
            let id = selected.flatMap { group.options.firstIndex(of: $0) }.map(Int32.init) ?? -1
            if characteristic == .audible { controls.audioTracks = tracks; controls.selectedAudioTrackID = id }
            else { controls.subtitleTracks = tracks; controls.selectedSubtitleTrackID = id }
        }
    }

    private func updateAVClock(_ rawSeconds: Double) {
        guard rawSeconds.isFinite, !avInitialSeekPending, let controls = avControls else { return }
        if let size = player.currentItem?.presentationSize,
           size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0,
           controls.subtitleVideoSize != size { controls.subtitleVideoSize = size }
        let seconds = max(0, rawSeconds + avTimelineOffset)
        controls.pipExternalSubtitle.update(time: seconds)
        controls.updateClock(seconds)
        let rawDuration = player.currentItem?.duration.seconds ?? 0
        let duration = renderingPlan?.timeline.duration
            ?? (rawDuration.isFinite && rawDuration > 0 ? rawDuration + avTimelineOffset : nil)
        controls.updateTimelineMetadata(duration: duration,
            seekable: !(player.currentItem?.seekableTimeRanges.isEmpty ?? true))
        handlePlaybackTime(seconds, usesKSPlayer: false)
    }

    /// Diagnostic output sampling does not establish compositor presentation.
    /// Bound retries to this item/seek generation so stale results cannot cross plans.
    private func probeAVFrame(reason: String) {
#if DEBUG
        avFrameProbeTask?.cancel()
        guard let item = player.currentItem, let output = avFrameOutput,
              let controls = avControls else { return }
        let generation = controls.seekGeneration
        avFrameProbeTask = Task { @MainActor [weak self, weak controls] in
            for _ in 0..<20 {
                guard !Task.isCancelled, let self, let controls,
                      self.player.currentItem === item, controls.seekGeneration == generation else { return }
                let time = self.player.currentTime()
                var displayTime = CMTime.invalid
                if output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: &displayTime) != nil {
                    controls.event("video_output_sample", metrics: [
                        "rawClockSeconds": String(time.seconds),
                        "outputPTSSeconds": String(displayTime.seconds),
                        "controlSeconds": String(controls.currentSeconds),
                        "reason": reason,
                        "evidence": "AVPlayerItemVideoOutputNotPresentation"
                    ])
                    return
                }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            controls?.event("video_output_unavailable", metrics: ["reason": reason])
        }
#endif
    }

    private func handleItemStatus(_ status: AVPlayerItem.Status) {
        guard let plan = renderingPlan else { return }
        telemetrySampler?.sampleAVPlayer(
            player,
            item: player.currentItem,
            reason: "itemStatusChanged",
            force: status == .readyToPlay || status == .failed
        )
        switch status {
        case .readyToPlay:
            debugBadge = fallbackBadge(for: plan, reason: "ready")
            syncAVTracks()
            if let currentItem = player.currentItem {
                syncAVChapters(for: currentItem, durationHint: plan.timeline.duration)
            }
            guard avInitialSeekPending, let item = player.currentItem else { return }
            if avItemWasPrewarmed {
                avItemWasPrewarmed = false
                avInitialSeekPending = false
                avControls?.isReady = true
                updateAVClock(player.currentTime().seconds)
                recordAVHandoffBoundary("beforeResume", plan: plan)
                if avWantsPlayback { player.playImmediately(atRate: avControls?.rate ?? 1) }
                else { player.pause() }
                recordAVHandoffBoundary("afterResume", plan: plan)
                handleTimeControlStatus(player.timeControlStatus)
                probeAVFrame(reason: "preparedHandoff")
                return
            }
            finishInitialAVSeek(item)
        case .failed:
            let itemError = player.currentItem?.error
            errorMessage = request?.mediaRequest?.networkSource?.playbackFailureMessage
                ?? itemError?.localizedDescription
                ?? NSLocalizedString("player.load_failed", comment: "")
            debugBadge = "Greenfield player failed"
            recordPlayerFailure(plan: plan, error: itemError, stage: "avPlayerItemFailed")
        case .unknown:
            break
        @unknown default:
            break
        }
    }

    private func finishInitialAVSeek(_ item: AVPlayerItem) {
        guard player.currentItem === item, item.status == .readyToPlay,
              avInitialSeekPending, avInitialSeekCompleted else { return }
        avInitialSeekPending = false
        avControls?.isReady = true
        updateAVClock(player.currentTime().seconds)
        if avWantsPlayback {
            player.playImmediately(atRate: avControls?.rate ?? 1)
            probeAVFrame(reason: "initialSeek")
        } else {
            player.pause()
            player.preroll(atRate: avControls?.rate ?? 1) { [weak self] ready in
                Task { @MainActor in
                    guard let self, self.player.currentItem === item else { return }
                    self.avControls?.event("paused_preroll_completed", metrics: ["completed": String(ready)])
                    self.probeAVFrame(reason: "pausedPreroll")
                }
            }
        }
    }

    private func handleTimeControlStatus(_ status: AVPlayer.TimeControlStatus) {
        avControls?.isTransportBuffering = status == .waitingToPlayAtSpecifiedRate
        guard let plan = renderingPlan, lastTimeControlStatus != status else { return }
        if status == .playing && !avInitialSeekPending {
            // Small startup or handoff buffering must not cap the reserve during
            // normal playback on WAN connections. Let AVPlayer size it once
            // handoff resume has completed and active playback begins.
            avRetainsHandoffBuffer = false
            if let item = player.currentItem {
                let target: TimeInterval = shapesWiFiRendition ? 5 : 0
                if item.preferredForwardBufferDuration != target {
                    item.preferredForwardBufferDuration = target
                }
            }
        }
        avControls?.isPlaying = avWantsPlayback && status != .paused
        if status != .playing { resetContinuity() }
        let previousStatus = lastTimeControlStatus
        lastTimeControlStatus = status
        telemetrySampler?.sampleAVPlayer(
            player,
            item: player.currentItem,
            reason: "timeControlChanged",
            force: true
        )
        let coordinator = coordinator
        Task {
            if status == .paused, previousStatus == .playing {
                await coordinator?.pause(plan: plan)
            } else if status == .playing, previousStatus == .paused {
                try? await coordinator?.resume(plan: plan)
            }
        }
    }

    private func handlePlaybackTime(_ seconds: Double, usesKSPlayer: Bool) {
        guard let coordinator, let plan = renderingPlan, seconds.isFinite else { return }
        let paused = usesKSPlayer ? lastKSPlayerState == "paused" : player.timeControlStatus == .paused
        let controls = usesKSPlayer ? ksControls : avControls
        controls?.reportPlaybackTime(seconds, isPaused: paused, using: request?.mediaRequest?.playbackTracker)
        let isPlaying = usesKSPlayer
            ? controls?.isPlaying == true && controls?.isTransportBuffering == false && !paused
            : player.timeControlStatus == .playing && !avInitialSeekPending
        if !didRecordFirstFrame, startupClock.sample(seconds: seconds,
            uptime: ProcessInfo.processInfo.systemUptime,
            isPlaying: isPlaying && !(controls?.hasPendingSeek ?? false),
            seekGeneration: controls?.seekGeneration ?? 0, rate: Double(controls?.rate ?? 1)),
           seconds > max(plan.timeline.startTime, 0) + 0.05 {
            didRecordFirstFrame = true
            PlaybackColdStartTracer.shared.recordFirstFrame(
                traceID: request?.playbackTraceID,
                engine: usesKSPlayer ? "KSPlayer" : "AVPlayer",
                positionSeconds: seconds,
                resumed: plan.timeline.startTime > 0
            )
            if let recoveryResume, controls?.hasUserSeekInSession == false {
                PlaybackColdStartTracer.shared.recordFirstFrame(
                    traceID: recoveryResume.traceID, engine: usesKSPlayer ? "KSPlayer" : "AVPlayer",
                    positionSeconds: seconds, resumed: true, rendererTraceID: request?.playbackTraceID)
            }
            if let currentItem = player.currentItem {
                telemetrySampler?.sampleAVPlayer(
                    player,
                    item: currentItem,
                    reason: "firstFrame",
                    force: true
                )
            } else {
                telemetrySampler?.sampleKSPlayer(
                    currentTime: seconds,
                    reason: "firstFrame",
                    force: true
                )
            }
            Task {
                await coordinator.markFirstFrame(plan: plan, position: seconds)
            }
        }
        let uptime = ProcessInfo.processInfo.systemUptime
        let previousResumeClock = lastResumeClock
        if !didObserveResumeProgress, isPlaying, plan.timeline.startTime > 0,
           controls?.hasPendingSeek == false, controls?.hasUserSeekInSession == false {
            lastResumeClock = (seconds, uptime)
        } else {
            lastResumeClock = nil
        }
        if !didObserveResumeProgress, didRecordFirstFrame, isPlaying,
           plan.timeline.startTime > 0, seconds - plan.timeline.startTime >= 2,
           let controls, !controls.hasPendingSeek {
            didObserveResumeProgress = true
            PlaybackColdStartTracer.shared.recordResumeProgress(
                traceID: request?.playbackTraceID, initialSeconds: plan.timeline.startTime, positionSeconds: seconds,
                isPlaying: isPlaying, hasUserSeek: controls.hasUserSeekInSession,
                previousClock: previousResumeClock, now: uptime)
        }
        if let recoveryResume, let controls {
            if controls.hasUserSeekInSession { self.recoveryResume = nil }
            else if didRecordFirstFrame, isPlaying, !controls.hasPendingSeek,
                    seconds >= recoveryResume.start + 2 {
                PlaybackColdStartTracer.shared.recordResumeProgress(
                    traceID: recoveryResume.traceID, initialSeconds: recoveryResume.start,
                    positionSeconds: seconds, isPlaying: true, hasUserSeek: false,
                    rendererTraceID: request?.playbackTraceID, now: uptime)
                self.recoveryResume = nil
            }
        }
        if paused { resetContinuity() }
        else {
            if let previous = continuitySample {
                let wallDelta = uptime - previous.uptime
                let mediaDelta = seconds - previous.seconds
                // Repeated clock callbacks are not a discontinuity. Keep the
                // last advancing sample so a real stall still exceeds the
                // wall-time limit when progress resumes.
                if mediaDelta >= 0, mediaDelta <= 0.01, wallDelta < 2.5 { return }
                if wallDelta > 0, wallDelta < 2.5, mediaDelta > 0.01, mediaDelta < wallDelta * 4 + 0.5 {
                    continuousWallSeconds += wallDelta
                } else { continuousWallSeconds = 0 }
            }
            continuitySample = (seconds, uptime)
        }
        if !didRecordThirtySecondCheckpoint,
           didRecordFirstFrame,
           continuousWallSeconds >= 30 {
            didRecordThirtySecondCheckpoint = true
            Task {
                await coordinator.markContinuousPlayback(plan: plan, seconds: 30)
            }
        }
    }

    private func recordPlanReady(_ result: PlaybackSessionStartupResult) {
        let renderer = shouldUseKSPlayerRenderer(for: result.plan)
            ? "KSPlayer"
            : fallbackRendererName(for: result.plan)
        debugBadge = [
            "Greenfield",
            renderer,
            "plan=\(result.plan.enginePolicy.rawValue)",
            result.plan.primaryRoute.routeKind.rawValue,
            result.plan.intent.connectionContext.addressKind.rawValue
        ].joined(separator: " / ")
    }

    private func shouldUseKSPlayerRenderer(for plan: PlaybackPlan) -> Bool {
        plan.enginePolicy == .ksPlayer && PlaybackEngineAvailability.ksPlayerLinked
    }

    private func requiresLinkedKSPlayer(for plan: PlaybackPlan) -> Bool {
        plan.enginePolicy == .ksPlayer && !PlaybackEngineAvailability.ksPlayerLinked
    }

    private func handleRequiredKSPlayerMissing(_ plan: PlaybackPlan) {
        player.replaceCurrentItem(with: nil)
        errorMessage = "KSPlayer is required for this route but is not linked in this build."
        debugBadge = "Greenfield / KSPlayer required / not linked"
        recordPlayerFailure(plan: plan, error: nil, stage: "ksPlayerNotLinked")
    }

    private func fallbackRendererName(for plan: PlaybackPlan) -> String {
        if plan.enginePolicy == .ksPlayer {
            return "AVPlayer fallback"
        }
        return PlaybackEngineAvailability.displayName(for: plan.enginePolicy)
    }

    private func fallbackBadge(for plan: PlaybackPlan, reason: String) -> String {
        [
            "Greenfield",
            "\(fallbackRendererName(for: plan)) \(reason)",
            "plan=\(plan.enginePolicy.rawValue)",
            plan.primaryRoute.routeKind.rawValue,
            plan.intent.connectionContext.addressKind.rawValue
        ].joined(separator: " / ")
    }

    private func activateAlternateRoute(after plan: PlaybackPlan, reason: String) -> Bool {
        failedRouteIDs.insert(plan.primaryRoute.id)
        guard let fallbackRoute = plan.alternateRoutes.first(where: { route in
            !failedRouteIDs.contains(route.id)
                && route.url.absoluteString != plan.primaryRoute.url.absoluteString
        }) else {
            return false
        }

        let remainingRoutes = ([plan.primaryRoute] + plan.alternateRoutes).filter {
            $0.id != fallbackRoute.id
        }
        var replacementIntent = plan.intent
        replacementIntent.directURL = fallbackRoute.url
        replacementIntent.connectionContext = PlaybackConnectionContext.make(url: fallbackRoute.url)
        // Keep the established timeline when the alternate is another
        // byte-addressed route to this same transport stream.
        let sameTransport = GreenfieldPlaybackControls.preservesByteAddressedTransportDuration(plan)
            && fallbackRoute.playMethod == .directPlay
            && fallbackRoute.byteLength == plan.primaryRoute.byteLength
            && fallbackRoute.containerHint == plan.primaryRoute.containerHint
        let replacementDuration = fallbackRoute.duration
            ?? (sameTransport ? ksControls?.establishedKSTransportDuration(for: plan) : nil)
        let replacementPlan = PlaybackPlanningPolicy.makePlan(
            intent: replacementIntent,
            url: fallbackRoute.url,
            originURL: fallbackRoute.originURL,
            fileExtensionHint: fallbackRoute.containerHint,
            mimeHint: fallbackRoute.mimeHint,
            certificatePolicy: fallbackRoute.certificatePolicy,
            byteLength: fallbackRoute.byteLength,
            duration: replacementDuration,
            estimatedBitrate: fallbackRoute.codecSummary.bitrate,
            tracks: plan.tracks,
            subtitles: plan.subtitles,
            alternateRoutes: remainingRoutes
        )
        errorMessage = nil
        isPreparing = false
        resetRouteObservations()
        let coordinator = coordinator
        Task {
            await coordinator?.markStreamInterrupted(plan: plan, reason: reason, fallbackPlan: replacementPlan)
        }
        renderingPlan = replacementPlan
        sessionLifetime.current?.finishingPlan = replacementPlan
        player.replaceCurrentItem(with: nil)
        telemetrySampler?.stop(reason: "alternateRouteActivated")
        telemetrySampler = nil
        debugBadge = [
            "Greenfield",
            "fallback \(reason)",
            "renderer=\(fallbackRendererName(for: replacementPlan))",
            "plan=\(replacementPlan.enginePolicy.rawValue)",
            replacementPlan.primaryRoute.routeKind.rawValue,
            replacementPlan.intent.connectionContext.addressKind.rawValue
        ].joined(separator: " / ")
        if shouldUseKSPlayerRenderer(for: replacementPlan) {
            installTelemetrySampler(for: replacementPlan, engineName: "KSPlayer")
            telemetrySampler?.sampleKSPlayer(
                state: "alternateRouteSelected",
                reason: reason,
                force: true
            )
        } else {
            installPlayerItem(for: replacementPlan)
        }
        return true
    }

    private func installTelemetrySampler(for plan: PlaybackPlan, engineName: String) {
        guard let recorder else { return }
        telemetrySampler?.stop(reason: "routeReplaced")
        telemetrySampler = PlaybackTelemetrySampler(
            recorder: recorder,
            plan: plan,
            engineName: engineName
        )
    }

    private func recordPlayerFailure(
        plan: PlaybackPlan,
        error: Error?,
        stage: String,
        snapshot: GreenfieldKSPlayerRuntimeSnapshot? = nil
    ) {
        var details = [
            "stage": stage,
            "enginePolicy": plan.enginePolicy.rawValue,
            "routeKind": plan.primaryRoute.routeKind.rawValue,
            "sourceKind": plan.intent.sourceKind.rawValue,
            "contentKind": plan.intent.contentKind.rawValue,
            "addressKind": plan.intent.connectionContext.addressKind.rawValue,
            "ksPlayerLinked": "\(PlaybackEngineAvailability.ksPlayerLinked)",
            "playbackTraceID": request?.playbackTraceID ?? "-",
            "target": DiagnosticLogStore.redactedURL(plan.primaryRoute.url)
        ]
        if let error {
            let nsError = error as NSError
            details["errorDomain"] = nsError.domain
            details["errorCode"] = "\(nsError.code)"
            details["error"] = nsError.localizedDescription
        }
        if let snapshot {
            details.merge(snapshot.diagnostics) { current, _ in current }
        }
        DiagnosticLogStore.shared.record(
            .error,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.playback.next.playback_failed",
            details: details
        )
    }
}

// Uses the same targets and credential handoff policy as the legacy player.
private struct SharedPlaybackExternalPicker: View {
    let request: MediaPlaybackRequest
    var installedPlayers: [ExternalOpenTarget]?
    @Environment(\.dismiss) private var dismiss
    @State private var resolved: MediaPlaybackRequest?
    @State private var pendingTarget: ExternalOpenTarget?
    @State private var confirmsCredentials = false
    @State private var shareURL: URL?
    @State private var showsShare = false
    @State private var preparing = false
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(installedPlayers ?? ExternalOpenTarget.installedPlayers) { target in
                        Button(target.displayName) { prepare(target) }
                    }
                    Button("external.browser") { prepare(.safari) }
                    Button("external.other_apps") { prepare(nil) }
                }.nastartListSection()
            }
            .nastartInlineStackedPageList()
            .tint(Color.primary)
            .disabled(preparing)
            .overlay { if preparing { ProgressView() } }
            .navigationTitle("service.external.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                MediaNavigationActionButton(Text("action.done")) { dismiss() }
            } }
            .alert("external.credential_warning.title", isPresented: $confirmsCredentials) {
                Button("external.credential_warning.continue") { openResolved() }
                Button("action.cancel", role: .cancel) {}
            } message: { Text("external.credential_warning.message") }
            .sheet(isPresented: $showsShare) {
                if let shareURL { SystemShareView(items: [shareURL], includesVideoPlayers: true) }
            }
        }
    }
    private func prepare(_ target: ExternalOpenTarget?) {
        guard !preparing else { return }
        preparing = true
        pendingTarget = target
        Task { @MainActor in
            defer { preparing = false }
            if resolved == nil {
                if request.externalHandoffResource == nil,
                   let resource = await request.externalHandoffResourceLoader?() {
                    resolved = MediaPlaybackRequest(url: resource.url, title: request.title,
                        externalSubtitleURL: resource.subtitleURL)
                } else { resolved = request }
            }
            if (resolved ?? request).containsSensitiveCredential { confirmsCredentials = true }
            else { openResolved() }
        }
    }
    private func openResolved() {
        let current = resolved ?? request
        guard let target = pendingTarget,
              let url = target.url(endpoint: current.externalHandoffURL,
                  filename: current.externalFilename, subtitleURL: current.externalHandoffSubtitleURL) else {
            shareURL = current.externalHandoffURL; showsShare = true; return
        }
        UIApplication.shared.open(url, options: [:]) { accepted in
            DiagnosticLogStore.shared.record(accepted ? .info : .error, categoryKey: "diagnostics.category.media",
                messageKey: accepted ? "diagnostics.media.external_handoff_accepted" : "diagnostics.media.external_handoff_failed",
                details: ["targetApp": target.diagnosticName])
            if !accepted { shareURL = current.externalHandoffURL; showsShare = true }
        }
    }
}

// AVPlayer supplies video/PiP; the same app chrome owns every playback action.
struct GreenfieldAVPlayerSurface: UIViewRepresentable {
    let player: AVPlayer
    @ObservedObject var controls: GreenfieldPlaybackControls

    final class SurfaceView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

        override init(frame: CGRect) {
            super.init(frame: frame)
            // The shared chrome above this layer owns video gestures and AX.
            isUserInteractionEnabled = false
            accessibilityElementsHidden = true
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Use init(frame:)") }
    }
    @MainActor final class Coordinator: NSObject {
        var pictureInPicture: AVPictureInPictureController?
        var retainedSurface: SurfaceView?
        var displayObservation: NSKeyValueObservation?
        func connectControls(_ controls: GreenfieldPlaybackControls, surface: SurfaceView? = nil) {
            if let pictureInPicture, !controls.pipDelegate.bind(pictureInPicture, to: controls) { return }
            controls.retainRendererForPictureInPicture = { [weak self, weak controls, weak surface] retained in
                self?.retainedSurface = retained ? surface : nil
                controls?.pipRendererLifetime = retained ? self : nil
            }
            controls.pictureInPictureAction = { [weak self, weak controls] in
                guard let pip = self?.pictureInPicture, pip.isPictureInPicturePossible else {
                    controls?.pictureInPictureUnavailable = true
                    controls?.event("picture_in_picture_unavailable")
                    return
                }
                pip.startPictureInPicture()
                controls?.record("pictureInPictureRequested")
            }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> SurfaceView {
        let view = SurfaceView(frame: .zero)
        view.backgroundColor = .black
        view.playerLayer.player = player
        context.coordinator.displayObservation = view.playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak controls] layer, _ in
            guard layer.isReadyForDisplay else { return }
            Task { @MainActor in
                controls?.event("video_layer_ready", metrics: ["evidence": "AVPlayerLayer.readyForDisplay"])
            }
        }
        let pip = AVPictureInPictureController(playerLayer: view.playerLayer)
        pip?.canStartPictureInPictureAutomaticallyFromInline = true
        context.coordinator.pictureInPicture = pip
        context.coordinator.connectControls(controls, surface: view)
        return view
    }
    func updateUIView(_ view: SurfaceView, context: Context) {
        view.playerLayer.player = player
        view.playerLayer.videoGravity = controls.pictureMode.avVideoGravity
        // A quality change reuses this surface but disconnects the old session.
        // Rebind the action even when makeUIView is not called again.
        context.coordinator.connectControls(controls, surface: view)
    }
    static func dismantleUIView(_ view: SurfaceView, coordinator: Coordinator) {
        coordinator.displayObservation?.invalidate()
        coordinator.displayObservation = nil
        guard coordinator.retainedSurface == nil else { return }
        coordinator.pictureInPicture?.stopPictureInPicture()
        coordinator.pictureInPicture = nil
        view.playerLayer.player = nil
    }
}

@MainActor
enum GreenfieldPlaybackAudioSession {
    static func activate() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .moviePlayback, policy: .longFormVideo)
        try session.setActive(true)
    }
}

extension View {
    func greenfieldPlaybackCover(item: Binding<GreenfieldPlaybackLaunchRequest?>) -> some View {
        background(GreenfieldPlaybackPresenter(request: item).frame(width: 0, height: 0))
    }

    func folderPlaybackCover(host: AppPlaybackHost) -> some View {
        background(GreenfieldPlaybackPresenter(request: .constant(nil), folderHost: host).frame(width: 0, height: 0))
    }
}

private final class GreenfieldPlaybackHostingController<Content: View>: UIHostingController<Content> {
    // The full-screen surface can place a bitmap subtitle in the lower black
    // bar. Let UIKit hide the idle Home indicator instead of covering that cue.
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var childForHomeIndicatorAutoHidden: UIViewController? { nil }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }
}

private struct GreenfieldPlaybackPresenter: UIViewControllerRepresentable {
    @Binding var request: GreenfieldPlaybackLaunchRequest?
    var folderHost: AppPlaybackHost?
    @Environment(\.appPlaybackHost) private var appPlaybackHost
    final class Anchor: UIViewController {
        var becameVisible: (() -> Void)?
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becameVisible?()
        }
    }
    @MainActor final class Coordinator {
        private static var retainedPiP: Coordinator?
        // The background representable can be recreated when the underlying
        // Jellyfin detail view updates. Keep the presentation owner alive until
        // UIKit has finished dismissing the full-screen controller.
        private static var retainedPresentation: Coordinator?
        var binding: Binding<GreenfieldPlaybackLaunchRequest?>
        private weak var folderHost: AppPlaybackHost?
        private var folderUpdates: AnyCancellable?
        weak var appPlaybackHost: AppPlaybackHost?
        weak var anchor: Anchor?
        private weak var window: UIWindow?
        var host: UIViewController?
        var currentID: UUID?
        var minimized = false
        private var closing = false
        private var proxyRouteLease: PlaybackProxyRouteLease?
        private var presentationOrientation: (() -> PlayerOrientationMode)?
        private var folderSession: FolderPlaybackSession?

        private var audioIsDismissed = false
        private var isChangingAudioPresentation = false
        private var closePending = false
        private var afterClose: (() -> Void)?
        private var retryWorkItem: DispatchWorkItem?
        private var isChangingVideoPresentation = false
        private var restoreCallbacks: [(Bool) -> Void] = []
        private var stopRetainedVideo: (() -> Void)?
        private var videoOrientationAtMinimize = PlayerOrientationMode.automatic

        init(binding: Binding<GreenfieldPlaybackLaunchRequest?>) {
            self.binding = binding
        }

        func observeFolderHost(_ host: AppPlaybackHost?) {
            guard folderHost !== host else { return }
            folderHost = host
            // A dismissed hosting controller cannot rely on a view update to restore itself.
            folderUpdates = host?.objectWillChange.sink { [weak self] in
                DispatchQueue.main.async { self?.update() }
            }
        }

        func update() {
            guard !closing, !isChangingAudioPresentation, !isChangingVideoPresentation else { return }
            if let visibleWindow = anchor?.viewIfLoaded?.window { window = visibleWindow }
            let request = binding.wrappedValue
            let folder = folderHost?.folder
            let id = folder?.id ?? request?.id
            if let currentID {
                if !restoreCallbacks.isEmpty { restoreVideoIfPossible(); return }
                if id != currentID {
                    if folderHost != nil || !minimized { close() }
                } else if let folderHost, !minimized {
                    if host == nil || (!folderHost.isAudioMinimized && !audioIsDismissed && host?.presentingViewController == nil && host?.isBeingPresented == false) {
                        // Recover if an earlier UIKit presentation failed silently during an active transition.
                        self.currentID = nil
                        host = nil
                        folderSession = nil
                        if Self.retainedPresentation === self { Self.retainedPresentation = nil }
                        scheduleRetry()
                    } else {
                        updateAudioPresentation(minimized: folderHost.isAudioMinimized)
                    }
                }
                return
            }
            guard let id else { return }
            if let previous = Self.retainedPresentation, previous !== self, previous.currentID == id {
                previous.binding = binding
                previous.observeFolderHost(folderHost)
                return
            }
            guard let presenter = visiblePresenter() else { return }
            if request != nil { appPlaybackHost?.stopAudio() }
            if let prior = Self.retainedPresentation, prior !== self,
               prior.audioIsDismissed || prior.isChangingAudioPresentation
                || prior.folderSession?.active?.request.isAudioOnly == true || prior === Self.retainedPiP {
                prior.afterClose = { [weak self] in self?.update() }
                prior.close()
                return
            }
            currentID = id
            let onClose: () -> Void = { [weak self] in self?.close() }
            let onMinimize: (@escaping () -> Void) -> Void = { [weak self] stop in self?.minimize(stop: stop) }
            let onRestore: (@escaping (Bool) -> Void) -> Void = { [weak self] completion in
                guard let self else { completion(false); return }
                self.restore(completion)
            }
            let controller: UIViewController
            if let folder {
                folderSession = folder
                folder.start()
                presentationOrientation = {
                    guard let video = folder.active?.video else { return .automatic }
                    return video.orientationMode
                }
                PlayerOrientationController.prepareForPresentation(presentationOrientation?() ?? .automatic)
                controller = GreenfieldPlaybackHostingController(rootView: FolderPlaybackPresentation(
                    playback: folder, close: onClose, minimizeVideo: onMinimize, minimizeAudio: { [weak folderHost, weak folder] in
                        if let folder { folderHost?.minimizeAudio(folder) }
                    }, restore: onRestore, playbackScene: { [weak self] in self?.host?.viewIfLoaded?.window?.windowScene }))
            } else if let request {
                proxyRouteLease = request.proxyRouteLease
                PlayerOrientationController.prepareForPresentation(request.orientationMode)
                let video = GreenfieldPlaybackHostingController(rootView: GreenfieldVideoPlayerView(request: request,
                    closePresentation: onClose, minimizePresentation: onMinimize, restorePresentation: onRestore,
                    playbackScene: { [weak self] in self?.host?.viewIfLoaded?.window?.windowScene }))
                presentationOrientation = { [weak video] in video?.rootView.presentationOrientation ?? request.orientationMode }
                controller = video
            } else { return }
            controller.modalPresentationStyle = .fullScreen
            host = controller
            Self.retainedPresentation = self
            // Present from the visible hosting hierarchy, not the zero-sized
            // representable. Its anchor may be retired during a SwiftUI update,
            // which otherwise dismisses the player before its first frame.
            isChangingAudioPresentation = folder?.audioTrack != nil
            presenter.present(controller, animated: true) { [weak self, weak controller] in
                guard let self else { return }
                self.isChangingAudioPresentation = false
                if self.closePending {
                    self.closePending = false
                    self.close()
                    return
                }
                if let controller,
                   controller.presentingViewController == nil,
                   self.host === controller,
                   !self.closing,
                   !(self.folderHost?.isAudioMinimized ?? false) {
                    self.host = nil
                    self.currentID = nil
                    self.folderSession = nil
                    if Self.retainedPresentation === self { Self.retainedPresentation = nil }
                    self.scheduleRetry()
                    return
                }
                self.update()
            }
        }

        private func scheduleRetry(delay: TimeInterval = 0.06) {
            retryWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                self?.retryWorkItem = nil
                self?.update()
            }
            retryWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }

        private func visiblePresenter() -> UIViewController? {
            var presenter: UIViewController
            if let anchor, anchor.viewIfLoaded?.window != nil {
                presenter = anchor
                while let parent = presenter.parent { presenter = parent }
            } else if (folderHost != nil || minimized), let root = window?.rootViewController {
                // A full-screen library can detach the tab controller's view.
                presenter = root
            } else {
                return nil
            }
            while let presented = presenter.presentedViewController { presenter = presented }
            if presenter.isBeingDismissed || presenter.isBeingPresented {
                if let coordinator = presenter.transitionCoordinator {
                    coordinator.animate(alongsideTransition: nil) { [weak self] _ in
                        self?.update()
                    }
                } else {
                    scheduleRetry()
                }
                return nil
            }
            return presenter
        }

        private func updateAudioPresentation(minimized: Bool) {
            guard let host, minimized != audioIsDismissed else { return }
            if minimized {
                guard host.presentingViewController != nil else { return }
                isChangingAudioPresentation = true
                host.dismiss(animated: true) { [self] in
                    PlayerOrientationController.setPlayerActive(false)
                    audioIsDismissed = true
                    isChangingAudioPresentation = false
                    if closePending {
                        closePending = false
                        close()
                        return
                    }
                    update()
                }
            } else {
                guard let presenter = visiblePresenter() else { return }
                PlayerOrientationController.prepareForPresentation(presentationOrientation?() ?? .automatic)
                isChangingAudioPresentation = true
                presenter.present(host, animated: true) { [self] in
                    audioIsDismissed = host.presentingViewController == nil
                    isChangingAudioPresentation = false
                    if closePending {
                        closePending = false
                        close()
                        return
                    }
                    update()
                }
            }
        }

        func minimize(stop: @escaping () -> Void) {
            guard !closing, !minimized, let host else { return }
            stopRetainedVideo = stop
            videoOrientationAtMinimize = PlayerOrientationController.playerMode
            minimized = true
            Self.retainedPiP = self
            guard host.presentingViewController != nil else { return }
            isChangingVideoPresentation = true
            host.dismiss(animated: true) { [self] in
                PlayerOrientationController.setPlayerActive(false)
                isChangingVideoPresentation = false
                if closePending { close() }
                else { update() }
            }
        }

        func restore(_ completion: @escaping (Bool) -> Void) {
            guard !closing, !closePending, let host else { completion(false); return }
            if !minimized {
                completion(host.presentingViewController != nil && host.viewIfLoaded?.window != nil)
                return
            }
            restoreCallbacks.append(completion)
            restoreVideoIfPossible()
        }

        private func restoreVideoIfPossible() {
            guard !isChangingVideoPresentation, !restoreCallbacks.isEmpty else { return }
            guard let host, let window, window.rootViewController != nil, window.windowScene != nil else {
                completeVideoRestore(false)
                return
            }
            // Restore in the same scene, using the visible presenter chain.
            // If UIKit is transitioning, visiblePresenter schedules update().
            guard let presenter = visiblePresenter() else { return }
            guard presenter.viewIfLoaded?.window?.windowScene === window.windowScene else {
                completeVideoRestore(false)
                return
            }
            isChangingVideoPresentation = true
            PlayerOrientationController.prepareForPresentation(videoOrientationAtMinimize, restoring: true)
            presenter.present(host, animated: true) { [self, weak host] in
                isChangingVideoPresentation = false
                let restored = !closePending && host?.presentingViewController != nil && host?.viewIfLoaded?.window != nil
                if restored {
                    minimized = false
                    stopRetainedVideo = nil
                    if Self.retainedPiP === self { Self.retainedPiP = nil }
                }
                completeVideoRestore(restored)
                if closePending { close() }
            }
        }

        private func completeVideoRestore(_ restored: Bool) {
            let callbacks = restoreCallbacks
            restoreCallbacks.removeAll()
            for callback in callbacks { callback(restored) }
        }

        func close() {
            guard !closing else { return }
            if isChangingAudioPresentation || isChangingVideoPresentation {
                closePending = true
                return
            }
            retryWorkItem?.cancel()
            retryWorkItem = nil
            closePending = false
            closing = true
            completeVideoRestore(false)
            let stop = stopRetainedVideo
            stopRetainedVideo = nil
            stop?()
            let dismissedID = currentID
            if let folderSession { folderHost?.stop(folderSession) }
            let finish = { [self] in
                host = nil
                currentID = nil
                minimized = false
                audioIsDismissed = false
                if binding.wrappedValue?.id == dismissedID { binding.wrappedValue = nil }
                presentationOrientation = nil
                folderSession = nil
                proxyRouteLease = nil
                if Self.retainedPiP === self { Self.retainedPiP = nil }
                PlayerOrientationController.setPlayerActive(false)
                if Self.retainedPresentation === self { Self.retainedPresentation = nil }
                closing = false
                let nextPresentation = afterClose
                afterClose = nil
                if let nextPresentation { nextPresentation() }
                else { update() }
            }
            if let host, let presenter = host.presentingViewController {
                // A folder queue sheet can still be presented when clearing the queue.
                let dismissFrom = folderSession != nil && host.presentedViewController != nil ? presenter : host
                dismissFrom.dismiss(animated: true, completion: finish)
            } else {
                finish()
            }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(binding: $request) }
    func makeUIViewController(context: Context) -> Anchor {
        let anchor = Anchor()
        anchor.view.backgroundColor = .clear
        context.coordinator.anchor = anchor
        context.coordinator.observeFolderHost(folderHost)
        context.coordinator.appPlaybackHost = appPlaybackHost
        anchor.becameVisible = { [weak coordinator = context.coordinator] in coordinator?.update() }
        return anchor
    }
    func updateUIViewController(_ controller: Anchor, context: Context) {
        context.coordinator.binding = $request
        context.coordinator.observeFolderHost(folderHost)
        context.coordinator.appPlaybackHost = appPlaybackHost
        DispatchQueue.main.async { context.coordinator.update() }
    }
}

@MainActor
enum GreenfieldAVPlayerWarmup {
    // Retain the conservative cold estimate until a candidate has decoded.
    // Subsequent estimates cover renderer startup after manifest preparation,
    // which has already completed before the ahead target is chosen.
    private static var rendererPreparationSeconds = 11.0

    /// A slow complete VOD manifest can outlive AV's initial resource wait.
    /// Reuse the route's complete-text cache before creating that consumer,
    /// while keeping this work inside the existing candidate deadline.
    static func prepareManifest(_ request: MediaPlaybackRequest, deadline: TimeInterval,
        candidateStillCurrent: @escaping () -> Bool = { true },
        report: (String, [String: String]) -> Void = { _, _ in }) async throws {
        guard let duration = request.totalDurationSeconds, duration.isFinite, duration > 0,
              AuthenticatedMediaStreamProxy.shared.isRegisteredPlaylistRoot(request.url) else { return }
        try Task.checkCancellation()
        guard candidateStillCurrent() else { throw CancellationError() }
        guard deadline.isFinite, deadline > ProcessInfo.processInfo.systemUptime else { throw URLError(.timedOut) }
        let started = ProcessInfo.processInfo.systemUptime
        let url = request.url
        if AuthenticatedMediaStreamProxy.shared.hasReusableVODPlaylist(url) {
            report("candidate_manifest_prepared", ["cachedVOD": "true", "reusedWithoutPrewarmGET": "true",
                "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1_000))])
            return
        }
        report("candidate_manifest_preparing", [:])
        let cached = try await withThrowingTaskGroup(of: Bool.self) { group in
            group.addTask {
                try await AuthenticatedMediaStreamProxy.shared.prewarmVODPlaylist(url)
            }
            group.addTask { @MainActor in
                while candidateStillCurrent() {
                    try Task.checkCancellation()
                    guard ProcessInfo.processInfo.systemUptime < deadline else { throw URLError(.timedOut) }
                    try await Task.sleep(nanoseconds: 100_000_000)
                }
                throw CancellationError()
            }
            defer { group.cancelAll() }
            guard let result = try await group.next() else { throw CancellationError() }
            return result
        }
        try Task.checkCancellation()
        guard candidateStillCurrent() else { throw CancellationError() }
        guard ProcessInfo.processInfo.systemUptime < deadline else { throw URLError(.timedOut) }
        // A live/non-cacheable manifest still follows the ordinary AV path.
        report("candidate_manifest_prepared", ["cachedVOD": String(cached),
            "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))])
    }
    /// Keep the current renderer running while the muted candidate decodes.
    /// Catch up to the live playhead before committing; retain the old stream
    /// on timeout instead of moving the user to an unprepared replacement.
    static func prepare(_ request: MediaPlaybackRequest,
        liveClock: (() -> Double)? = nil, isPlaying: () -> Bool = { false },
        isAdvancing: (() -> Bool)? = nil,
        liveReserve: (() -> Double?)? = nil,
        candidateStillCurrent: @escaping () -> Bool = { true },
        holdForCommit: Bool = false, manifestPreflightCompleted: Bool = false,
        recoveringEmptyOriginal: () -> Bool = { false }, minimumReserve: Double? = nil,
        report: (String, [String: String]) -> Void = { _, _ in }) async -> AVPlayer? {
        guard candidateStillCurrent(), !Task.isCancelled else { return nil }
        let started = ProcessInfo.processInfo.systemUptime
        let deadline = started + (request.url.pathExtension.lowercased() == "m3u8" ? 40 : 20)
        do {
            if manifestPreflightCompleted {
                let reused = AuthenticatedMediaStreamProxy.shared.hasReusableVODPlaylist(request.url)
                report("candidate_manifest_prepared", ["cachedVOD": String(reused),
                    "preflightAlreadyCompleted": "true", "elapsedMs": "0"])
            } else {
                try await prepareManifest(request, deadline: deadline,
                    candidateStillCurrent: candidateStillCurrent, report: report)
            }
        } catch {
            let failure = error as NSError
            report("warmup_failed", ["stage": "manifestPreparation",
                "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000)),
                "deadlineRemainingMs": String(Int(max(deadline - ProcessInfo.processInfo.systemUptime, 0) * 1000)),
                "cancelled": String(Task.isCancelled || error is CancellationError),
                "errorDomain": failure.domain, "errorCode": String(failure.code)])
            return nil
        }
        guard candidateStillCurrent(), !Task.isCancelled,
              ProcessInfo.processInfo.systemUptime < deadline else { return nil }
#if DEBUG
        let segmentRetryLease = ProcessInfo.processInfo.environment["NASTART_CANDIDATE_SEGMENT_RETRY_PROBE"] == "1"
            ? AuthenticatedMediaStreamProxy.shared.beginCandidateSegmentRetry(request.url) : nil
        defer {
            if let segmentRetryLease { AuthenticatedMediaStreamProxy.shared.endCandidateSegmentRetry(segmentRetryLease) }
        }
#endif
        let rendererPreparationStarted = ProcessInfo.processInfo.systemUptime
        let manifestPreparationMilliseconds = Int((rendererPreparationStarted - started) * 1000)
        let initialSeconds = request.timelineOffsetSeconds > 0 ? request.timelineOffsetSeconds
            : (request.initialPosition ?? 0) * (request.totalDurationSeconds ?? 0)
        let availableReserve = liveReserve?()
        let preparationLead = PlaybackReplacementLeadPolicy.mediaSeconds(
            expectedPreparation: request.url.isFileURL ? 0.1 : rendererPreparationSeconds,
            rate: Double(request.initialPlaybackRate),
            isAdvancing: isAdvancing?() ?? isPlaying(), availableReserve: availableReserve)
        let target = min((liveClock?() ?? initialSeconds)
            // Playback intent remains true during buffering, but its clock stops.
            // An ahead candidate cannot align until the stalled clock catches up.
            + preparationLead,
            max((request.totalDurationSeconds ?? .greatestFiniteMagnitude) - 0.1, 0))
        AuthenticatedMediaStreamProxy.shared.setPlaylistStart(request.url, seconds: target,
            primesResume: minimumReserve != nil)
        let item = AVPlayerItem(url: request.url)
        item.preferredForwardBufferDuration = minimumReserve == nil ? (recoveringEmptyOriginal() ? 0.2 : 0.5) : 2
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
#if DEBUG
        output.suppressesPlayerRendering = false
#endif
        item.add(output)
        let candidate = AVPlayer()
        candidate.allowsExternalPlayback = false
        candidate.replaceCurrentItem(with: item)
        candidate.isMuted = true
        candidate.automaticallyWaitsToMinimizeStalling = false
        // Jellyfin may return a multi-megabyte VOD playlist for a long movie
        // before its first transcoded segment. Preserve the playing renderer
        // while allowing the HLS candidate enough time to produce a frame.
        var success = false
        defer {
            candidate.cancelPendingPrerolls()
#if DEBUG
            // Keep the already decoded diagnostic output attached through
            // adoption. Failed/invalidated candidates still release it here.
            if !success { item.remove(output) }
#else
            item.remove(output)
#endif
            if !success {
                candidate.pause()
                item.cancelPendingSeeks()
                candidate.replaceCurrentItem(with: nil)
            }
        }
        // Aim ahead by the measured decoder startup cost. The old player keeps
        // running until this frame's time; this avoids paying startup twice
        // (once decoding, again catching up from the stale selection position).
        var initialSeekResult: Bool?
        var bufferedSeekResult: Bool?
        var bufferedSeekTarget: Double?
        // A failed handoff needs phase, clock and buffer evidence. These are
        // snapshots only: never change readiness, deadlines or playback state.
        func warmupMetrics(_ extra: [String: String] = [:]) -> [String: String] {
            let now = ProcessInfo.processInfo.systemUptime
            let position = candidate.currentTime().seconds
            let error = (item.error ?? candidate.error).map { $0 as NSError }
            let access = item.accessLog()?.events.last
            let ranges = item.loadedTimeRanges.map { $0.timeRangeValue }
            let ahead = PlaybackBufferedReservePolicy.seconds(at: position,
                ranges: ranges.map { (start: $0.start.seconds, end: $0.end.seconds) }) ?? 0
            let activeSeekResult = bufferedSeekTarget == nil ? initialSeekResult : bufferedSeekResult
            var metrics: [String: String] = [
                "elapsedMs": String(Int((now - started) * 1000)),
                "manifestPrepareMs": String(manifestPreparationMilliseconds),
                "rendererPrepareMs": String(Int((now - rendererPreparationStarted) * 1000)),
                "deadlineRemainingMs": String(Int(max(deadline - now, 0) * 1000)),
                "target": String(target),
                "preparationLeadSeconds": String(preparationLead),
                "availableReserveSeconds": availableReserve.map { String($0) } ?? "unknown",
                "candidateSeconds": String(position),
                "liveSeconds": String(liveClock?() ?? initialSeconds),
                "candidateBufferAheadSeconds": String(ahead),
                "candidateRate": String(candidate.rate),
                "candidateStatus": String(candidate.status.rawValue),
                "itemStatus": String(item.status.rawValue),
                "timeControlStatus": String(candidate.timeControlStatus.rawValue),
                "waitingReason": candidate.reasonForWaitingToPlay?.rawValue ?? "-",
                "loadedRangeCount": String(item.loadedTimeRanges.count),
                "loadedRangeFirstStart": ranges.first.map { String($0.start.seconds) } ?? "unknown",
                "loadedRangeFirstEnd": ranges.first.map { String($0.end.seconds) } ?? "unknown",
                "bufferEmpty": String(item.isPlaybackBufferEmpty),
                "likelyToKeepUp": String(item.isPlaybackLikelyToKeepUp),
                "seekResult": activeSeekResult.map { String($0) } ?? "pending",
                "initialSeekResult": initialSeekResult.map { String($0) } ?? "pending",
                "cancelled": String(Task.isCancelled),
                "errorDomain": error?.domain ?? "-",
                "errorCode": error.map { String($0.code) } ?? "-"
            ]
            if let bufferedSeekTarget {
                metrics["bufferedTarget"] = String(bufferedSeekTarget)
                metrics["bufferedSeekResult"] = bufferedSeekResult.map { String($0) } ?? "pending"
            }
            if let access {
                metrics["observedBitrate"] = String(access.observedBitrate)
                metrics["indicatedBitrate"] = String(access.indicatedBitrate)
                metrics["mediaRequests"] = String(access.numberOfMediaRequests)
                metrics["transferredBytes"] = String(access.numberOfBytesTransferred)
                metrics["transferSeconds"] = String(access.transferDuration)
                metrics["downloadedMediaSeconds"] = String(access.segmentsDownloadedDuration)
                metrics["accessLogStalls"] = String(access.numberOfStalls)
            }
            return metrics.merging(extra) { _, new in new }
        }
        // Snapshot before deferred player teardown and caller route revocation.
        // Binding is exact and route-owned, never inferred from the current
        // global player, raw error comment, host or a previous candidate.
        func reportFailure(_ extra: [String: String]) {
            let errors = item.errorLog()?.events ?? []
            let events = errors.suffix(4).map {
                PlaybackAVFailureDiagnostics.ErrorEvent(domain: $0.errorDomain,
                    status: $0.errorStatusCode, date: $0.date, uri: $0.uri)
            }
            var evidence = PlaybackAVFailureDiagnostics.fields(events: events,
                eventCount: errors.count, candidateCurrent: candidateStillCurrent()) { uri in
                AuthenticatedMediaStreamProxy.shared.diagnosticResource(uri, for: request.url)
            }
            evidence.merge(PlaybackAVFailureDiagnostics.errorChainFields(
                (item.error ?? candidate.error).map { $0 as NSError }) { uri in
                    AuthenticatedMediaStreamProxy.shared.diagnosticResource(uri, for: request.url)
                }) { _, new in new }
            let resources = ["candidateRoot_": request.url.absoluteString,
                             "candidateAccessLast_": item.accessLog()?.events.last?.uri]
            for (prefix, uri) in resources {
                for (key, value) in AuthenticatedMediaStreamProxy.shared.diagnosticResource(uri, for: request.url) {
                    evidence[prefix + key] = value
                }
            }
            report("warmup_failed", warmupMetrics(extra).merging(evidence) { _, new in new })
        }
        // Preserve phase progress for failed candidates too. One snapshot per
        // second and phase is enough to distinguish loading from catch-up;
        // never log access-log URIs, server addresses or credential material.
        var lastProgressPhase = ""
        var lastProgressAt = -Double.infinity
        func reportProgress(_ phase: String, frame: Double? = nil) {
            let now = ProcessInfo.processInfo.systemUptime
            guard phase != lastProgressPhase || now - lastProgressAt >= 1 else { return }
            lastProgressPhase = phase
            lastProgressAt = now
            report("candidate_progress", warmupMetrics([
                "stage": phase, "framePTS": frame.map { String($0) } ?? "pending"
            ]))
        }
        report("candidate_preparing", warmupMetrics())
        // Queue the resume seek before readiness so VOD does not fetch segment zero.
        candidate.seek(to: CMTime(seconds: target, preferredTimescale: 600),
            toleranceBefore: .zero, toleranceAfter: .zero) { completed in
            Task { @MainActor in initialSeekResult = completed }
        }
        while (initialSeekResult == nil || candidate.status != .readyToPlay) && item.status != .failed && candidate.status != .failed && !Task.isCancelled && candidateStillCurrent(),
              ProcessInfo.processInfo.systemUptime < deadline {
            reportProgress("initialSeek")
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        guard candidateStillCurrent() else {
            reportFailure(["stage": "candidateInvalidated"]); return nil
        }
        guard initialSeekResult == true, candidate.status == .readyToPlay, !Task.isCancelled else {
            reportFailure(["stage": "initialSeek"]); return nil
        }
        // Full preroll may wait several seconds beyond the first decoded frame.
        // Use an actual output frame as the gate, with the old renderer running.
        if isPlaying() { candidate.playImmediately(atRate: request.initialPlaybackRate) }
        else { candidate.preroll(atRate: request.initialPlaybackRate) { _ in } }
        var firstFrame: Double?
        while firstFrame == nil, item.status != .failed, !Task.isCancelled, candidateStillCurrent(),
              ProcessInfo.processInfo.systemUptime < deadline {
            reportProgress("decodedFrame")
            var displayTime = CMTime.invalid
            let frameTime = candidate.currentTime()
            if output.copyPixelBuffer(forItemTime: frameTime,
                                      itemTimeForDisplay: &displayTime) != nil,
               displayTime.seconds.isFinite, abs(displayTime.seconds - frameTime.seconds) < 0.15 {
                firstFrame = displayTime.seconds
            } else { try? await Task.sleep(nanoseconds: 20_000_000) }
        }
        guard candidateStillCurrent() else {
            reportFailure(["stage": "candidateInvalidated"]); return nil
        }
        guard let firstFrame, !Task.isCancelled else {
            reportFailure(["stage": "decodedFrame"]); return nil
        }
        if !request.url.isFileURL {
            // Manifest latency is already paid before computing the target.
            // Including it here would make the next candidate aim too far ahead.
            rendererPreparationSeconds = min(max(ProcessInfo.processInfo.systemUptime - rendererPreparationStarted + 0.15, 3), 15)
        }
        candidate.cancelPendingPrerolls()
        let decodedAt = ProcessInfo.processInfo.systemUptime
        report("candidate_decoded", warmupMetrics(["framePTS": String(firstFrame),
            "prepareMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))]))
        var lastFrame = firstFrame
        var stalledLagSince: TimeInterval?
        while !Task.isCancelled, candidateStillCurrent(), item.status != .failed, ProcessInfo.processInfo.systemUptime < deadline {
            let current = candidate.currentTime().seconds
            let live = liveClock?() ?? initialSeconds
            var displayTime = CMTime.invalid
            if output.copyPixelBuffer(forItemTime: candidate.currentTime(), itemTimeForDisplay: &displayTime) != nil,
               displayTime.seconds.isFinite { lastFrame = displayTime.seconds }
            let delta = current - live
            reportProgress("alignment", frame: lastFrame)
            let isItemPlayable = item.status == .readyToPlay && !item.isPlaybackBufferEmpty
            let ranges = item.loadedTimeRanges.map {
                let range = $0.timeRangeValue
                return (start: range.start.seconds, end: range.end.seconds)
            }
            if isItemPlayable,
               PlaybackHandoffReadinessPolicy.isReady(candidate: current, live: live,
                   frame: lastFrame, ranges: ranges, recoveringEmptyOriginal: recoveringEmptyOriginal(), minimumReserve: minimumReserve) {
                if isPlaying(), !holdForCommit {
                    candidate.playImmediately(atRate: request.initialPlaybackRate)
                }
                else { candidate.pause() }
                // AV rate changes and catch-up can settle after the first clock
                // snapshot. Validate the frame actually held for commitment,
                // retaining the same clock, decoded-frame and reserve limits.
                // Access-log/range snapshots can take time while the original
                // clock advances. Collect them before the final clock check.
                var alignmentMetrics = warmupMetrics([
                    "framePTS": String(lastFrame), "evidence": "decodedFrameAndClock",
                    "alignmentMs": String(Int((ProcessInfo.processInfo.systemUptime - decodedAt) * 1000))
                ])
                let alignedRanges = item.loadedTimeRanges.map {
                    (start: $0.timeRangeValue.start.seconds, end: $0.timeRangeValue.end.seconds)
                }
                let alignedCurrent = candidate.currentTime().seconds
                let alignedLive = liveClock?() ?? initialSeconds
                if holdForCommit, !PlaybackHandoffReadinessPolicy.isReady(
                    candidate: alignedCurrent, live: alignedLive, frame: lastFrame,
                    ranges: alignedRanges, recoveringEmptyOriginal: recoveringEmptyOriginal(), minimumReserve: minimumReserve) { continue }
                alignmentMetrics["candidate"] = String(alignedCurrent)
                alignmentMetrics["candidateSeconds"] = String(alignedCurrent)
                alignmentMetrics["current"] = String(alignedLive)
                alignmentMetrics["liveSeconds"] = String(alignedLive)
                report("candidate_aligned", alignmentMetrics)
                success = true
                return candidate
            }
            let advancing = isAdvancing?() ?? isPlaying()
            let originalEmpty = recoveringEmptyOriginal()
            let now = ProcessInfo.processInfo.systemUptime
            stalledLagSince = originalEmpty && !advancing && live - current >= 2 ? stalledLagSince ?? now : nil
            let bufferedTarget = PlaybackBufferedHandoffSeekPolicy.target(
                candidate: current, live: live, rate: Double(request.initialPlaybackRate),
                isAdvancing: advancing, isItemPlayable: isItemPlayable,
                duration: request.totalDurationSeconds, ranges: ranges)
            let recoveryTarget = minimumReserve.flatMap {
                PlaybackStalledHLSHandoffPolicy.retarget(candidate: current, live: live, advancing: advancing,
                    originalEmpty: originalEmpty, lagDuration: now - (stalledLagSince ?? now),
                    timeRemaining: deadline - now, ranges: ranges, minimumReserve: $0)
            }
            if bufferedSeekTarget == nil, let seekTarget = bufferedTarget ?? recoveryTarget {
                let recovery = bufferedTarget == nil
                let event = recovery ? "candidate_stalled_retarget" : "candidate_buffered_seek"
                bufferedSeekTarget = seekTarget
                candidate.pause()
                // An earlier output frame must never validate the new position.
                lastFrame = .nan
                report(event + "_started", warmupMetrics([
                    "fromSeconds": String(current),
                    "reason": recovery ? "stalledOriginalOutsideCandidateReserve"
                        : current > live ? "stalledOvershoot" : "bufferedCatchup"
                ]))
                candidate.seek(to: CMTime(seconds: seekTarget, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { completed in
                    Task { @MainActor in bufferedSeekResult = completed }
                }
                while bufferedSeekResult == nil, !Task.isCancelled, candidateStillCurrent(),
                      item.status != .failed, ProcessInfo.processInfo.systemUptime < deadline {
                    reportProgress("bufferedSeek")
                    try? await Task.sleep(nanoseconds: 20_000_000)
                }
                guard bufferedSeekResult == true, !Task.isCancelled, candidateStillCurrent() else {
                    reportFailure([
                        "stage": candidateStillCurrent() ? event : "candidateInvalidated"
                    ])
                    return nil
                }
                report(event + "_completed", warmupMetrics())
                // Decode a fresh frame while the original reaches the small
                // lead; subsequent alignment still checks frame PTS and clock.
                candidate.preroll(atRate: request.initialPlaybackRate) { _ in }
                while !lastFrame.isFinite, !Task.isCancelled, candidateStillCurrent(),
                      item.status != .failed, ProcessInfo.processInfo.systemUptime < deadline {
                    var seekFrameTime = CMTime.invalid
                    let itemTime = candidate.currentTime()
                    if output.copyPixelBuffer(forItemTime: itemTime,
                        itemTimeForDisplay: &seekFrameTime) != nil,
                       seekFrameTime.seconds.isFinite,
                       abs(seekFrameTime.seconds - itemTime.seconds) <= 0.15,
                       abs(itemTime.seconds - seekTarget) <= 0.1 {
                        lastFrame = seekFrameTime.seconds
                    } else {
                        reportProgress("bufferedSeekDecodedFrame")
                        try? await Task.sleep(nanoseconds: 20_000_000)
                    }
                }
                guard lastFrame.isFinite, !Task.isCancelled, candidateStillCurrent() else {
                    reportFailure([
                        "stage": candidateStillCurrent() ? "bufferedSeekDecodedFrame" : "candidateInvalidated"
                    ])
                    return nil
                }
                candidate.cancelPendingPrerolls()
                continue
            }
            // Slow playlist/segment preparation can leave a valid candidate
            // far behind the playing source. Seek and track generations above,
            // rather than clock distance, determine whether it is stale.
            if delta > 0.04 { candidate.pause() }
            else if isPlaying() {
                // Catch up once, muted, instead of restarting server transcodes
                // with repeated seeks to a continually moving target.
                candidate.playImmediately(atRate: min(request.initialPlaybackRate * 2, 4))
            } else {
                // Pause is playback intent, not candidate cancellation. A decoded
                // still frame may precede readyToPlay and a contiguous reserve.
                // Keep it held while those asynchronous updates arrive; retain
                // the existing deadline, invalidation and readiness gates.
                candidate.pause()
            }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        reportFailure(["stage": "alignment",
            "reason": candidateStillCurrent() ? "notAlignedBeforeDeadlineOrPlaybackStopped" : "candidateInvalidated",
            "candidate": String(candidate.currentTime().seconds),
            "current": String(liveClock?() ?? initialSeconds),
            "framePTS": String(lastFrame)])
        return nil
    }

}

#if DEBUG
/// Exercises the shared player panels with a synthetic clock and no media engine.
struct OfflineVideoAccessoryScene: View {
    @StateObject private var controls = GreenfieldPlaybackControls()
    @StateObject private var appearanceHost: OfflineAppearanceHost
    @StateObject private var entitlementStore = EntitlementStore(offlineFixtureStatus: .free)
    @State private var qualityID = "original"
    @State private var selectedSubtitleTrackID: Int? = 1
    @State private var showsExternalPicker = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private let queueFixture = ProcessInfo.processInfo.arguments.contains("--offline-video-folder-queue")
    private let unknownTimelineFixture = ProcessInfo.processInfo.arguments.contains("--offline-video-unknown-timeline")
    private let subtitleLayoutFixture = ProcessInfo.processInfo.arguments.contains("--offline-video-subtitle-layout")
    private let forcesLandscape = ProcessInfo.processInfo.arguments.contains("--offline-video-landscape")
    private let movieFixture = ProcessInfo.processInfo.arguments.contains("--offline-video-movie-settings")
    private let externalPickerFixture = ProcessInfo.processInfo.arguments.contains("--offline-video-external-picker")
    private let preparingFixture = ProcessInfo.processInfo.arguments.contains("--offline-video-preparing-transcode")
    @StateObject private var preparingStatus = PlaybackDownloadStatus()
    private let episode = PlaybackIntroContext(
        source: .jellyfin, endpoint: URL(string: "https://video.invalid")!, account: "fixture",
        seriesID: "fixture-series", episodeID: "fixture-episode", season: 1
    )

    init(theme: LaunchpadTheme) {
        _appearanceHost = StateObject(wrappedValue: OfflineAppearanceHost(theme: theme))
    }

    private var request: MediaPlaybackRequest {
        let tracks = subtitleLayoutFixture ? (1...10).map {
            MediaPlaybackSourceTrack(id: $0, name: "示例字幕 \($0)")
        } : [MediaPlaybackSourceTrack(id: 1, name: "示例字幕"), MediaPlaybackSourceTrack(id: 2, name: "英文字幕")]
        return MediaPlaybackRequest(url: preparingFixture
            ? URL(string: "http://127.0.0.1:9/offline-preparing.m3u8")!
            : URL(fileURLWithPath: "/offline-video-panels.mp4"),
            title: movieFixture ? "示例影片：竖屏播放设置" : "示例影片",
            source: preparingFixture ? .jellyfin : .directURL,
            prefersSubtitlesDisabled: selectedSubtitleTrackID == nil,
            initialOrientationMode: forcesLandscape ? .landscape : .automatic, totalDurationSeconds: 120,
            streamBitrateCeiling: preparingFixture ? 10_000_000 : nil,
            externalHandoffResource: externalPickerFixture
                ? MediaPlaybackResource(url: URL(string: "https://video.invalid/fixture.mp4?token=fixture")!) : nil,
            sourceSubtitleTracks: tracks,
            selectedSourceSubtitleTrackID: selectedSubtitleTrackID,
            qualityOptions: [
                MediaPlaybackQualityOption(id: "original", title: "原画", detail: "离线示例"),
                MediaPlaybackQualityOption(id: "720p", title: "720p", detail: "离线示例")
            ],
            selectedQualityID: qualityID, episodeNavigationLoader: (movieFixture || queueFixture || subtitleLayoutFixture) ? nil : { nil },
            chapters: [PlaybackChapter(title: "开场", startSeconds: 0),
                       PlaybackChapter(title: "灯塔", startSeconds: 60)])
    }

    var body: some View {
        SharedBuiltInPlayerView(request: request, session: controls,
            close: {}, useSystemPlayer: nil, compatibilityFailed: { _ in },
            sourceTrackChange: { _, subtitleID, _ in selectedSubtitleTrackID = subtitleID },
            serverSeek: nil, qualityChange: { id, _ in qualityID = id },
            episodeNavigation: movieFixture || queueFixture || subtitleLayoutFixture ? nil : MediaPlaybackEpisodeNavigation(introContext: episode),
            folderControls: queueFixture ? FolderTransportControls(title: "示例队列", repeatMode: .off, cycleRepeat: {},
                previous: {}, next: {}, openQueue: {}) : nil,
            openExternal: { showsExternalPicker = true }) {
                if movieFixture {
                    Color.black
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("离线视频画面")
                        .accessibilityValue(typeSize == .accessibility5 ? "accessibility5" : (typeSize == .accessibility3 ? "accessibility3" : "other"))
                        .accessibilityIdentifier("offline.video.movie.canvas")
                } else {
                    Color.black
                }
            }
            .overlay(alignment: .center) {
                if preparingFixture {
                    PlaybackDownloadSpeed(status: preparingStatus)
                        .foregroundStyle(.white)
                        .accessibilityIdentifier("playback.buffering.downloadSpeed")
                        .task { await preparingStatus.follow(controls, request: request) }
                }
            }
            .sheet(isPresented: $showsExternalPicker) {
                SharedPlaybackExternalPicker(request: request,
                    installedPlayers: ExternalOpenTarget.allCases.filter { $0 != .safari })
                    .environmentObject(appearanceHost.store)
                    .environmentObject(entitlementStore)
                    .defaultAppStorage(appearanceHost.suite)
            }
            .onAppear {
                if queueFixture || subtitleLayoutFixture {
                    PlayerOrientationController.setPlayerActive(true, initialMode: request.initialOrientationMode)
                }
                controls.durationSeconds = unknownTimelineFixture ? 0 : 120
                controls.currentSeconds = preparingFixture ? 0 : 12
                controls.isReady = !preparingFixture
                controls.isSeekable = true
                controls.seekPlayback = { [weak controls] seconds in
                    controls?.seekDidComplete(true)
                    controls?.updateClock(seconds)
                }
            }
            .onDisappear {
                if queueFixture || subtitleLayoutFixture { PlayerOrientationController.setPlayerActive(false) }
            }
    }
}
#endif
