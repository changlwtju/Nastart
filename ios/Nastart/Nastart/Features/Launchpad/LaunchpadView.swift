import SwiftUI
import NetworkMedia
import UIKit
import WebKit
import SafariServices
import AVFoundation
import AVKit
import CoreText
import MediaPlayer
import Network
import CryptoKit
import JellyfinAPI
import UniformTypeIdentifiers
#if canImport(MobileVLCKit)
import MobileVLCKit
#endif

@MainActor
final class LaunchpadGroupPreferences: ObservableObject {
    static let shared = LaunchpadGroupPreferences()
    private let defaults: UserDefaults

    @Published var showCardSubtitle: Bool {
        didSet { if showCardSubtitle != oldValue { defaults.set(showCardSubtitle, forKey: AppearancePreferenceKeys.showCardSubtitle) } }
    }
    @Published var groupFavoritesExpanded: Bool {
        didSet { if groupFavoritesExpanded != oldValue { defaults.set(groupFavoritesExpanded, forKey: AppearancePreferenceKeys.groupFavoritesExpanded) } }
    }
    @Published var groupMediaExpanded: Bool {
        didSet { if groupMediaExpanded != oldValue { defaults.set(groupMediaExpanded, forKey: AppearancePreferenceKeys.groupMediaExpanded) } }
    }
    @Published var groupDownloadsExpanded: Bool {
        didSet { if groupDownloadsExpanded != oldValue { defaults.set(groupDownloadsExpanded, forKey: AppearancePreferenceKeys.groupDownloadsExpanded) } }
    }
    @Published var groupNetworkExpanded: Bool {
        didSet { if groupNetworkExpanded != oldValue { defaults.set(groupNetworkExpanded, forKey: AppearancePreferenceKeys.groupNetworkExpanded) } }
    }
    @Published var groupToolsExpanded: Bool {
        didSet { if groupToolsExpanded != oldValue { defaults.set(groupToolsExpanded, forKey: AppearancePreferenceKeys.groupToolsExpanded) } }
    }
    @Published var groupOrderRaw: String {
        didSet { if groupOrderRaw != oldValue { defaults.set(groupOrderRaw, forKey: AppearancePreferenceKeys.groupOrder) } }
    }
    @Published var groupDefaultVersion: Int {
        didSet { if groupDefaultVersion != oldValue { defaults.set(groupDefaultVersion, forKey: AppearancePreferenceKeys.groupDefaultVersion) } }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.showCardSubtitle = defaults.object(forKey: AppearancePreferenceKeys.showCardSubtitle) as? Bool ?? false
        self.groupFavoritesExpanded = defaults.object(forKey: AppearancePreferenceKeys.groupFavoritesExpanded) as? Bool ?? true
        self.groupMediaExpanded = defaults.object(forKey: AppearancePreferenceKeys.groupMediaExpanded) as? Bool ?? true
        self.groupDownloadsExpanded = defaults.object(forKey: AppearancePreferenceKeys.groupDownloadsExpanded) as? Bool ?? true
        self.groupNetworkExpanded = defaults.object(forKey: AppearancePreferenceKeys.groupNetworkExpanded) as? Bool ?? true
        self.groupToolsExpanded = defaults.object(forKey: AppearancePreferenceKeys.groupToolsExpanded) as? Bool ?? true
        self.groupOrderRaw = defaults.string(forKey: AppearancePreferenceKeys.groupOrder) ?? ServiceCategory.defaultOrderStorageValue
        self.groupDefaultVersion = defaults.object(forKey: AppearancePreferenceKeys.groupDefaultVersion) as? Int ?? 0
    }

    func reloadFromDefaults() {
        let subtitle = defaults.object(forKey: AppearancePreferenceKeys.showCardSubtitle) as? Bool ?? false
        if showCardSubtitle != subtitle { showCardSubtitle = subtitle }
        let favorites = defaults.object(forKey: AppearancePreferenceKeys.groupFavoritesExpanded) as? Bool ?? true
        if groupFavoritesExpanded != favorites { groupFavoritesExpanded = favorites }
        let media = defaults.object(forKey: AppearancePreferenceKeys.groupMediaExpanded) as? Bool ?? true
        if groupMediaExpanded != media { groupMediaExpanded = media }
        let downloads = defaults.object(forKey: AppearancePreferenceKeys.groupDownloadsExpanded) as? Bool ?? true
        if groupDownloadsExpanded != downloads { groupDownloadsExpanded = downloads }
        let network = defaults.object(forKey: AppearancePreferenceKeys.groupNetworkExpanded) as? Bool ?? true
        if groupNetworkExpanded != network { groupNetworkExpanded = network }
        let tools = defaults.object(forKey: AppearancePreferenceKeys.groupToolsExpanded) as? Bool ?? true
        if groupToolsExpanded != tools { groupToolsExpanded = tools }
        let order = defaults.string(forKey: AppearancePreferenceKeys.groupOrder) ?? ServiceCategory.defaultOrderStorageValue
        if groupOrderRaw != order { groupOrderRaw = order }
        let version = defaults.object(forKey: AppearancePreferenceKeys.groupDefaultVersion) as? Int ?? 0
        if groupDefaultVersion != version { groupDefaultVersion = version }
    }
}

struct LaunchpadView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @EnvironmentObject private var appearanceStore: AppearanceStore
    @ObservedObject private var groupPrefs = LaunchpadGroupPreferences.shared
    private var showCardSubtitle: Bool { groupPrefs.showCardSubtitle }
    private var groupFavoritesExpanded: Bool {
        get { groupPrefs.groupFavoritesExpanded }
        nonmutating set { groupPrefs.groupFavoritesExpanded = newValue }
    }
    private var groupMediaExpanded: Bool {
        get { groupPrefs.groupMediaExpanded }
        nonmutating set { groupPrefs.groupMediaExpanded = newValue }
    }
    private var groupDownloadsExpanded: Bool {
        get { groupPrefs.groupDownloadsExpanded }
        nonmutating set { groupPrefs.groupDownloadsExpanded = newValue }
    }
    private var groupNetworkExpanded: Bool {
        get { groupPrefs.groupNetworkExpanded }
        nonmutating set { groupPrefs.groupNetworkExpanded = newValue }
    }
    private var groupToolsExpanded: Bool {
        get { groupPrefs.groupToolsExpanded }
        nonmutating set { groupPrefs.groupToolsExpanded = newValue }
    }
    private var groupOrderRaw: String { groupPrefs.groupOrderRaw }
    private var groupDefaultVersion: Int {
        get { groupPrefs.groupDefaultVersion }
        nonmutating set { groupPrefs.groupDefaultVersion = newValue }
    }
    @State private var showSearch = false
    @State private var showConnectionFlow = false
    @State private var showAgentPairing = false
    @State private var showManualServiceEditor = false
    @State private var showServiceManager = false
    @State private var showMoreMenu = false
    @State private var refreshPulseID = UUID()
    @State private var isToolbarRefreshing = false

    var body: some View {
        NavigationStack {
            Group {
                if connectionStore.isConnected || !dataStore.services.isEmpty || pairedAgentHealth != nil {
                    GeometryReader { viewport in
                        ScrollViewReader { proxy in
                            ScrollView {
                                VStack(alignment: .leading, spacing: NastartPageRhythm.cardGap) {
                                    if !connectionStore.isConnected, dataStore.connectionRecoveryState != .idle {
                                        NASConnectionRecoveryView(state: dataStore.connectionRecoveryState,
                                            compact: true,
                                            rejection: dataStore.connectionRecoveryRejection,
                                            cachedAt: dataStore.hasCachedDSMSnapshot ? dataStore.cachedDSMSnapshotSavedAt : nil,
                                            retry: { Task { await dataStore.reconnectDSM(using: connectionStore) } },
                                            settings: { showConnectionFlow = true })
                                    }
                                    // The recovery card above already explains the state and offers retry.
                                    if dataStore.shouldShowDataStatus,
                                       connectionStore.isConnected || dataStore.connectionRecoveryState == .idle {
                                        LaunchpadDataStatusBanner(
                                            state: dataStore.dataRefreshState,
                                            sourceKey: dataStore.dataSourceLabelKey,
                                            dsmConnected: connectionStore.dsmSession != nil,
                                            cachedAt: dataStore.cachedDSMSnapshotSavedAt,
                                            retry: {
                                                if connectionStore.dsmSession == nil {
                                                    showConnectionFlow = true
                                                } else {
                                                    Task { await refreshLaunchpad() }
                                                }
                                            }
                                        )
                                    }
                                    LaunchpadAgentHealthRow(health: pairedAgentHealth) {
                                        showAgentPairing = true
                                    }
                                    launchpadContent(scroll: proxy, contentWidth: MediaInformationPageLayout.contentWidth(for: viewport.size.width))
                                }
                                .nastartFeaturePageContent()
                                .padding(.bottom, NastartPageRhythm.groupGap)
                            }
                            .background {
                                if !connectionStore.isConnected { NastartThemeBackground() }
                            }
                            .refreshable {
                                await refreshLaunchpad()
                            }
                        }
                    }
                } else if dataStore.connectionRecoveryState != .idle {
                    NASConnectionRecoveryView(state: dataStore.connectionRecoveryState,
                        rejection: dataStore.connectionRecoveryRejection,
                        retry: { Task { await dataStore.reconnectDSM(using: connectionStore) } },
                        settings: { showConnectionFlow = true })
                } else {
                    NASConnectionWelcomeView(
                        addNASAction: {
                            showConnectionFlow = true
                        }
                    )
                }
            }
            .nastartPageTheme(continuousCanvas: connectionStore.isConnected)
            .nastartRootNavigationTitle("tab.launchpad")
            .navigationDestination(isPresented: $showAgentPairing) {
                AgentSetupGuideView()
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !dataStore.services.isEmpty {
                        Button {
                            showSearch = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .accessibilityLabel(Text("search.title"))
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if connectionStore.isConnected {
                        Menu {
                            Button {
                                refreshFromMenu()
                            } label: {
                                Label("action.refresh", systemImage: "arrow.clockwise")
                            }
                            if !dataStore.services.isEmpty {
                                Button { showServiceManager = true } label: {
                                    Label("launchpad.services.manage", systemImage: "slider.horizontal.3")
                                }
                            }
                            Button { showConnectionFlow = true } label: {
                                Label("connect.repair.nav", systemImage: "wrench.and.screwdriver")
                            }
                            Button { showManualServiceEditor = true } label: {
                                Label("manual.service.add", systemImage: "server.rack")
                            }
                        } label: {
                            moreActionsIcon
                        }
                        .accessibilityIdentifier("launchpad.more.menu")
                        .accessibilityLabel(Text("更多操作"))
                    } else {
                        Button {
                            withAnimation(.easeOut(duration: 0.16)) {
                                showMoreMenu.toggle()
                            }
                        } label: {
                            moreActionsIcon
                        }
                        .accessibilityIdentifier("launchpad.more.menu")
                        .accessibilityLabel(Text("更多操作"))
                    }
                }
            }
            .overlay {
                NastartFloatingMenuOverlay(isPresented: $showMoreMenu, topOffset: 10) {
                    if connectionStore.isConnected {
                        NastartFloatingMenuRow(title: "action.refresh", symbol: "arrow.clockwise", action: refreshFromMenu)
                    }
                    if !dataStore.services.isEmpty {
                        NastartFloatingMenuRow(title: "launchpad.services.manage", symbol: "slider.horizontal.3") {
                            showMoreMenu = false
                            showServiceManager = true
                        }
                    }
                    NastartFloatingMenuRow(
                        title: (connectionStore.isConnected || dataStore.connectionRecoveryState != .idle)
                            ? "connect.repair.nav"
                            : "connect.welcome.action",
                        symbol: (connectionStore.isConnected || dataStore.connectionRecoveryState != .idle)
                            ? "wrench.and.screwdriver"
                            : "plus.circle"
                    ) {
                        showMoreMenu = false
                        showConnectionFlow = true
                    }
                    NastartFloatingMenuRow(title: "manual.service.add", symbol: "server.rack") {
                        showMoreMenu = false
                        showManualServiceEditor = true
                    }
                }
            }
            .sheet(isPresented: $showConnectionFlow) {
                NavigationStack {
                    DSMConnectionFlowView(
                        isRecovery: connectionStore.isConnected || dataStore.connectionRecoveryState != .idle
                    ) {
                        showConnectionFlow = false
                    }
                }
            }
            .sheet(isPresented: $showManualServiceEditor) {
                NavigationStack {
                    ManualServiceEditorView()
                }
            }
            .sheet(isPresented: $showServiceManager) {
                NavigationStack {
                    LaunchpadServiceManagementView()
                }
                .nastartLargeSheetOnPad()
            }
            .sheet(isPresented: $showSearch) {
                LaunchpadSearchView(services: launchpadServices)
            }
            .onAppear {
                groupPrefs.reloadFromDefaults()
                applyGroupDefaultMigrationIfNeeded()
            }
            .task {
                await dataStore.refreshServiceHealth()
            }
        }
    }

    private var moreActionsIcon: some View {
        Image(systemName: "ellipsis").font(.subheadline.weight(.semibold))
    }

    @MainActor
    private func refreshFromMenu() {
        showMoreMenu = false
        refreshPulseID = UUID()
        Task(priority: .userInitiated) {
            await refreshLaunchpad(showToolbarProgress: true)
        }
    }

    @MainActor
    private func refreshLaunchpad(showToolbarProgress: Bool = false) async {
        guard !dataStore.isRefreshing else { return }
        if showToolbarProgress {
            isToolbarRefreshing = true
        }
        defer {
            if showToolbarProgress {
                isToolbarRefreshing = false
            }
        }
        if let session = connectionStore.dsmSession {
            await dataStore.refreshDSM(session: session, useAgent: connectionStore.usesAgent, force: true)
        } else {
            dataStore.refreshAll()
            await dataStore.refreshServiceHealth()
        }
    }

    @ViewBuilder
    private func launchpadContent(scroll: ScrollViewProxy, contentWidth: CGFloat) -> some View {
        ProductLaunchpad(device: dataStore.device, services: launchpadServices, hiddenServices: hiddenLaunchpadServices,
                         categories: orderedCategories, options: displayOptions, isConnected: liveNASConnectionState,
                         nasStatus: nasStatus, groupDefaultExpanded: isGroupExpandedByDefault)
            .id(themedGroupIdentity)
    }

    private var themedGroupIdentity: String {
        "\(selectedTheme.rawValue)-\(groupExpansionSignature)-\(groupOrderSignature)-\(displayOptionsSignature)"
    }

    /// Cached DSM data may be rendered while the app restores its live
    /// session. It must never make the launchpad claim that NAS actions are
    /// online before the same live session has reached the connection store.
    private var liveNASConnectionState: Bool {
        connectionStore.isConnected && dataStore.isDSMAvailableForDisplay
    }

    private var pairedAgentHealth: AgentHealthSnapshot? {
        guard let health = dataStore.agentHealth,
              connectionStore.agentConnection?.agentID == health.agentID else { return nil }
        return health
    }

    private var launchpadServices: [LaunchpadService] {
        dataStore.uniqueLaunchpadServices(dataStore.services.filter(dataStore.isServiceVisibleOnLaunchpad))
    }

    private var hiddenLaunchpadServices: [LaunchpadService] {
        dataStore.services.filter { !dataStore.isServiceVisibleOnLaunchpad($0) }
    }

    private var selectedTheme: LaunchpadTheme {
        entitlementStore.effectiveLaunchpadTheme(appearanceStore.launchpadTheme)
    }

    private var nasStatus: LaunchpadNASStatus {
        LaunchpadNASStatus(connected: liveNASConnectionState, recovery: dataStore.connectionRecoveryState,
                           data: dataStore.dataRefreshState, device: dataStore.device)
    }

    private var displayOptions: LaunchpadDisplayOptions {
        LaunchpadDisplayOptions(
            compactMetrics: appearanceStore.compactMetrics,
            showServiceStatus: appearanceStore.showServiceStatus,
            showSubtitle: showCardSubtitle
        )
    }

    private var groupExpansionSignature: String {
        return [
            groupFavoritesExpanded,
            groupMediaExpanded,
            groupDownloadsExpanded,
            groupNetworkExpanded,
            groupToolsExpanded
        ].map { $0 ? "1" : "0" }.joined()
    }

    private var orderedCategories: [ServiceCategory] {
        ServiceCategory.ordered(from: groupOrderRaw)
    }

    private var groupOrderSignature: String {
        orderedCategories.map(\.rawValue).joined(separator: "-")
    }

    private var displayOptionsSignature: String {
        [
            appearanceStore.compactMetrics,
            appearanceStore.showServiceStatus,
            showCardSubtitle
        ].map { $0 ? "1" : "0" }.joined()
    }

    private func isGroupExpandedByDefault(_ category: ServiceCategory) -> Bool {
        switch category {
        case .favorites:
            return groupFavoritesExpanded
        case .media:
            return groupMediaExpanded
        case .downloads:
            return groupDownloadsExpanded
        case .network:
            return groupNetworkExpanded
        case .tools:
            return groupToolsExpanded
        }
    }

    private func applyGroupDefaultMigrationIfNeeded() {
        guard groupDefaultVersion < 1 else { return }
        groupFavoritesExpanded = true
        groupMediaExpanded = true
        groupDownloadsExpanded = true
        groupNetworkExpanded = true
        groupToolsExpanded = true
        groupDefaultVersion = 1
    }

}

private struct LaunchpadVisibilityToolbarIcon: View {
    let hiddenCount: Int

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Image(systemName: "eye.slash")
                .symbolRenderingMode(.hierarchical)

            if hiddenCount > 0 {
                Circle()
                    .fill(AppTheme.accent)
                    .frame(width: 8, height: 8)
                    .offset(x: 3, y: -3)
            }
        }
        .frame(width: 24, height: 24)
    }
}

private final class MediaPlayerSession: ObservableObject {
    let player: AVPlayer
    @Published private(set) var errorMessage: String?
    @Published private(set) var isReady = false
    @Published private(set) var fallbackReason: String?
    private var request: MediaPlaybackRequest
    private var statusObservation: NSKeyValueObservation?
    private var bufferObservation: NSKeyValueObservation?
    private var presentationObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var periodicTimeObserver: Any?
    private var lastTimeControlStatus: AVPlayer.TimeControlStatus?
    private var lastObservedBufferStart: Double?
    private var lastObservedBufferEnd: Double?
    private var lastObservedBufferPlayhead: Double?
    private var didRecordFirstFrame = false
    private var playbackStartedAt: Date?
    private var didApplyInitialPosition = false
    private var pendingInitialPosition: Double?
    private var autoplayPending = false
    private var didAutoplayAfterReady = false
    private var stallWorkItem: DispatchWorkItem?
    private var startupWorkItem: DispatchWorkItem?

    init(request: MediaPlaybackRequest) {
        self.request = request
        pendingInitialPosition = request.initialPosition
        player = AVPlayer()
    }

    private static func makePlayerItem(for request: MediaPlaybackRequest) -> AVPlayerItem {
        let options: [String: Any]? = request.mimeTypeHint.map {
            ["AVURLAssetOutOfBandMIMETypeKey": $0 as Any]
        }
        let asset = AVURLAsset(url: request.url, options: options)
        let item = AVPlayerItem(asset: asset)
        // AVPlayer's default anti-stall policy deliberately waits for a larger
        // buffer before starting HLS. That is safe for VOD but makes a newly
        // negotiated Jellyfin stream feel frozen. A small explicit forward
        // buffer keeps startup and seeks responsive while VLC remains the
        // engine for raw NAS files.
        item.preferredForwardBufferDuration = request.fileExtensionHint == "m3u8"
            ? 1.5
            : 0.5
        return item
    }

    private static func configure(_ player: AVPlayer, for request: MediaPlaybackRequest) {
        player.automaticallyWaitsToMinimizeStalling = request.fileExtensionHint != "m3u8"
    }

    func replaceRequest(
        _ request: MediaPlaybackRequest,
        normalizedPosition: Double?
    ) {
        pause()
        removeObservers()
        self.request = request
        pendingInitialPosition = normalizedPosition ?? request.initialPosition
        didApplyInitialPosition = false
        didAutoplayAfterReady = false
        lastTimeControlStatus = nil
        lastObservedBufferStart = nil
        lastObservedBufferEnd = nil
        lastObservedBufferPlayhead = nil
        didRecordFirstFrame = false
        playbackStartedAt = nil
        errorMessage = nil
        fallbackReason = nil
        isReady = false
        startupWorkItem?.cancel()
        startupWorkItem = nil
        Self.configure(player, for: request)
        player.replaceCurrentItem(with: Self.makePlayerItem(for: request))
    }

    private func prepareCurrentItemIfNeeded() {
        guard player.currentItem == nil else { return }
        Self.configure(player, for: request)
        player.replaceCurrentItem(with: Self.makePlayerItem(for: request))
    }

    private func activateIfNeeded() {
        guard statusObservation == nil, let item = player.currentItem else { return }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.player_started",
            details: MediaPlaybackProbe.baseDetails(for: request).merging([
                "engine": "AVPlayer",
                "mimeHint": request.mimeTypeHint ?? "-"
            ]) { current, _ in current }
        )
        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                switch item.status {
                case .readyToPlay:
                    let shouldSeek = !self.didApplyInitialPosition
                        && self.pendingInitialPosition != nil
                        && item.duration.seconds.isFinite
                        && item.duration.seconds > 0
                    if shouldSeek,
                       let progress = self.pendingInitialPosition {
                        self.didApplyInitialPosition = true
                        self.pendingInitialPosition = nil
                        self.player.seek(
                            to: CMTime(seconds: item.duration.seconds * progress, preferredTimescale: 600),
                            toleranceBefore: CMTime(seconds: 0.5, preferredTimescale: 600),
                            toleranceAfter: CMTime(seconds: 0.5, preferredTimescale: 600)
                        ) { [weak self] _ in
                            DispatchQueue.main.async {
                                self?.autoplayAfterReadyIfNeeded(reason: "initialSeekCompleted")
                            }
                        }
                    }
                    self.isReady = true
                    self.errorMessage = nil
                    if !shouldSeek {
                        self.autoplayAfterReadyIfNeeded(reason: "itemReady")
                    }
                    DiagnosticLogStore.shared.record(
                        .info,
                        categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.media.player_ready",
                        details: MediaPlaybackProbe.baseDetails(for: self.request).merging([
                            "engine": "AVPlayer",
                            "durationSeconds": item.duration.seconds.isFinite
                                ? String(format: "%.1f", item.duration.seconds)
                                : "-",
                            "presentationSize": "\(Int(item.presentationSize.width))x\(Int(item.presentationSize.height))",
                            "initialPositionApplied": self.didApplyInitialPosition ? "yes" : "no"
                        ]) { current, _ in current }
                    )
                case .failed:
                    self.isReady = false
                    let error = item.error as NSError?
                    self.errorMessage = item.error?.localizedDescription
                        ?? NSLocalizedString("player.load_failed", comment: "")
                    self.fallbackReason = "playerError"
                    DiagnosticLogStore.shared.record(
                        .error,
                        categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.media.player_failed",
                        details: MediaPlaybackProbe.baseDetails(for: self.request).merging([
                            "engine": "AVPlayer",
                            "errorDomain": error?.domain ?? "-",
                            "errorCode": error.map { "\($0.code)" } ?? "-",
                            "errorDescription": item.error?.localizedDescription ?? "-"
                        ]) { current, _ in current }
                    )
                case .unknown:
                    break
                @unknown default:
                    break
                }
            }
        }
        bufferObservation = item.observe(\.loadedTimeRanges, options: [.initial, .new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self,
                      let timeRange = Self.bufferRange(for: item),
                      timeRange.isValid,
                      timeRange.start.seconds.isFinite,
                      timeRange.duration.seconds.isFinite else {
                    return
                }
                let bufferedEnd = timeRange.start.seconds + timeRange.duration.seconds
                guard bufferedEnd.isFinite else { return }
                let currentSeconds = self.player.currentTime().seconds
                if let previousStart = self.lastObservedBufferStart,
                   let previousEnd = self.lastObservedBufferEnd,
                   let previousPlayhead = self.lastObservedBufferPlayhead,
                   abs(timeRange.start.seconds - previousStart) < 0.5,
                   abs(bufferedEnd - previousEnd) < 0.5,
                   (!currentSeconds.isFinite || abs(currentSeconds - previousPlayhead) < 1.0) {
                    return
                }
                self.lastObservedBufferStart = timeRange.start.seconds
                self.lastObservedBufferEnd = bufferedEnd
                self.lastObservedBufferPlayhead = currentSeconds.isFinite ? currentSeconds : nil
                let bufferAhead = currentSeconds.isFinite
                    ? max(bufferedEnd - currentSeconds, 0)
                    : 0
                DiagnosticLogStore.shared.record(
                    .info,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.player_state",
                    details: MediaPlaybackProbe.baseDetails(for: self.request).merging([
                        "engine": "AVPlayer",
                        "state": "bufferUpdated",
                        "bufferStartSeconds": String(format: "%.1f", timeRange.start.seconds),
                        "bufferEndSeconds": String(format: "%.1f", bufferedEnd),
                        "bufferAheadSeconds": String(format: "%.1f", bufferAhead),
                        "bufferEmpty": item.isPlaybackBufferEmpty ? "yes" : "no",
                        "likelyToKeepUp": item.isPlaybackLikelyToKeepUp ? "yes" : "no"
                    ]) { current, _ in current }
                )
            }
        }
        presentationObservation = item.observe(\.presentationSize, options: [.initial, .new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self,
                      !self.didRecordFirstFrame,
                      item.presentationSize.width > 0,
                      item.presentationSize.height > 0 else {
                    return
                }
                self.didRecordFirstFrame = true
                DiagnosticLogStore.shared.record(
                    .info,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.first_frame",
                    details: MediaPlaybackProbe.baseDetails(for: self.request).merging([
                        "engine": "AVPlayer",
                        "firstFrameMs": self.playbackStartedAt.map {
                            String(Int(max(Date().timeIntervalSince($0), 0) * 1_000))
                        } ?? "-",
                        "presentationSize": "\(Int(item.presentationSize.width))x\(Int(item.presentationSize.height))"
                    ]) { current, _ in current }
                )
            }
        }
        timeControlObservation = player.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] player, _ in
            DispatchQueue.main.async {
                guard let self, player.timeControlStatus != self.lastTimeControlStatus else { return }
                self.lastTimeControlStatus = player.timeControlStatus
                let state: String
                switch player.timeControlStatus {
                case .paused: state = "paused"
                case .playing: state = "playing"
                case .waitingToPlayAtSpecifiedRate: state = "waiting"
                @unknown default: state = "unknown"
                }
                DiagnosticLogStore.shared.record(
                    state == "waiting" ? .warning : .info,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.player_state",
                    details: MediaPlaybackProbe.baseDetails(for: self.request).merging([
                        "engine": "AVPlayer",
                        "state": state,
                        "waitingReason": player.reasonForWaitingToPlay?.rawValue ?? "-",
                        "currentSeconds": player.currentTime().seconds.isFinite
                            ? String(format: "%.1f", player.currentTime().seconds)
                            : "-"
                    ]) { current, _ in current }
                )
                let currentSeconds = player.currentTime().seconds
                if currentSeconds.isFinite {
                    if player.timeControlStatus == .playing {
                        self.request.playbackTracker?.started(positionSeconds: currentSeconds)
                    }
                    self.request.playbackTracker?.progressed(
                        positionSeconds: currentSeconds,
                        isPaused: player.timeControlStatus != .playing,
                        force: true
                    )
                }
                self.updateStallDetection(for: player.timeControlStatus)
            }
        }
        periodicTimeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard let self, time.seconds.isFinite else { return }
            if self.player.timeControlStatus == .playing {
                self.request.playbackTracker?.started(positionSeconds: time.seconds)
            }
            self.request.playbackTracker?.progressed(
                positionSeconds: time.seconds,
                isPaused: self.player.timeControlStatus != .playing
            )
        }
    }

    func play(from normalizedPosition: Double? = nil) {
        autoplayPending = true
        didAutoplayAfterReady = false
        if playbackStartedAt == nil {
            playbackStartedAt = Date()
        }
        if let normalizedPosition {
            pendingInitialPosition = min(max(normalizedPosition, 0), 1)
            didApplyInitialPosition = false
        }
        prepareCurrentItemIfNeeded()
        activateIfNeeded()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        applyPendingPositionIfReady()
        player.play()
        scheduleStartupFrameWatchdog()
    }

    func pause() {
        autoplayPending = false
        stallWorkItem?.cancel()
        startupWorkItem?.cancel()
        player.pause()
    }

    private func autoplayAfterReadyIfNeeded(reason: String) {
        guard autoplayPending,
              !didAutoplayAfterReady,
              player.currentItem?.status == .readyToPlay else {
            return
        }
        didAutoplayAfterReady = true
        player.play()
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.player_autoplay",
            details: MediaPlaybackProbe.baseDetails(for: request).merging([
                "engine": "AVPlayer",
                "reason": reason,
                "position": player.currentTime().seconds.isFinite
                    ? String(format: "%.1f", player.currentTime().seconds)
                    : "-"
            ]) { current, _ in current }
        )
    }

    private func scheduleStartupFrameWatchdog() {
        startupWorkItem?.cancel()
        guard request.fileExtensionHint == "m3u8" else { return }
        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  self.fallbackReason == nil,
                  let item = self.player.currentItem,
                  self.player.timeControlStatus != .paused,
                  item.presentationSize == .zero else {
                return
            }
            self.fallbackReason = "startupNoVideoFrame"
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_fallback",
                details: [
                    "from": "AVPlayer",
                    "to": "MobileVLCKit",
                    "reason": "startupNoVideoFrame",
                    "watchdogSeconds": "4"
                ]
            )
        }
        startupWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: workItem)
    }

    var normalizedPosition: Double? {
        guard let item = player.currentItem else { return nil }
        let duration = item.duration.seconds
        let current = player.currentTime().seconds
        guard duration.isFinite, duration > 0, current.isFinite else { return nil }
        return min(max(current / duration, 0), 1)
    }

    private func applyPendingPositionIfReady() {
        guard
            !didApplyInitialPosition,
            let progress = pendingInitialPosition,
            let item = player.currentItem,
            item.status == .readyToPlay,
            item.duration.seconds.isFinite,
            item.duration.seconds > 0
        else {
            return
        }
        didApplyInitialPosition = true
        pendingInitialPosition = nil
        player.seek(
            to: CMTime(seconds: item.duration.seconds * progress, preferredTimescale: 600),
            toleranceBefore: CMTime(seconds: 0.5, preferredTimescale: 600),
            toleranceAfter: CMTime(seconds: 0.5, preferredTimescale: 600)
        )
    }

    private func updateStallDetection(for status: AVPlayer.TimeControlStatus) {
        stallWorkItem?.cancel()
        stallWorkItem = nil
        guard request.fileExtensionHint == "m3u8", hasAlternateTransport else { return }
        guard status == .waitingToPlayAtSpecifiedRate, fallbackReason == nil else { return }
        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  self.player.timeControlStatus == .waitingToPlayAtSpecifiedRate,
                  self.fallbackReason == nil else {
                return
            }
            self.fallbackReason = "playbackStall"
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_fallback",
                details: [
                    "from": "AVPlayer",
                    "to": "MobileVLCKit",
                    "reason": "playbackStall",
                    "waitingReason": self.player.reasonForWaitingToPlay?.rawValue ?? "-"
                ]
            )
        }
        stallWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: workItem)
    }

    private func removeObservers() {
        stallWorkItem?.cancel()
        stallWorkItem = nil
        startupWorkItem?.cancel()
        startupWorkItem = nil
        statusObservation?.invalidate()
        statusObservation = nil
        bufferObservation?.invalidate()
        bufferObservation = nil
        presentationObservation?.invalidate()
        presentationObservation = nil
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        if let periodicTimeObserver {
            player.removeTimeObserver(periodicTimeObserver)
            self.periodicTimeObserver = nil
        }
    }

    private static func bufferRange(for item: AVPlayerItem) -> CMTimeRange? {
        let currentSeconds = item.currentTime().seconds
        let ranges = item.loadedTimeRanges.compactMap(\.timeRangeValue).filter {
            $0.isValid && $0.start.seconds.isFinite && $0.duration.seconds.isFinite
        }
        guard !ranges.isEmpty else { return nil }
        guard currentSeconds.isFinite else { return ranges.first }
        return ranges.first(where: { range in
            let start = range.start.seconds
            let end = start + range.duration.seconds
            return currentSeconds >= start && currentSeconds <= end
        }) ?? ranges.first
    }

    private var hasAlternateTransport: Bool {
        request.compatibilityResource != nil
            || request.compatibilityResourceLoader != nil
            || request.compatibilityFallbackResource != nil
            || request.compatibilityFallbackResourceLoader != nil
            || request.compatibilityFallbackRequestLoader != nil
    }

    deinit {
        removeObservers()
        player.pause()
    }
}

struct BuiltInMediaPlayerView: View {
    let request: MediaPlaybackRequest
    @Environment(\.dismiss) private var dismiss
    @StateObject private var session: MediaPlayerSession
    @State private var activeEngine: MediaPlaybackEngine
    @State private var didAutomaticallyFallback = false
    @State private var showExternalPicker = false
    @State private var sharePayload: ServiceSharePayload?
    @State private var pendingExternalTarget: ExternalOpenTarget?
    @State private var pendingShareHandoff = false
    @State private var showCredentialHandoffWarning = false
    @State private var resolvedCompatibilityRequest: MediaPlaybackRequest?
    @State private var resolvedExternalHandoffRequest: MediaPlaybackRequest?
    @State private var compatibilityLoadTask: Task<MediaPlaybackResource?, Never>?
    @State private var compatibilityFallbackLoadTask: Task<MediaPlaybackResource?, Never>?
    @State private var compatibilityFallbackRequestLoadTask: Task<MediaPlaybackRequest?, Never>?
    @State private var externalHandoffLoadTask: Task<MediaPlaybackResource?, Never>?
    @State private var sourceTrackLoadTask: Task<Void, Never>?
    @State private var serverSeekLoadTask: Task<Void, Never>?
    @State private var qualityLoadTask: Task<Void, Never>?
    @State private var isPreparingAlternative = false
    @State private var didUseCompatibilityFallback = false
    @State private var compatibilityFallbackAttemptCount = 0
    @State private var compatibilityResumePosition: Double?
    @State private var compatibilityDidFail = false
    @State private var systemQualityPanelPresented = false
    @State private var shouldStartPictureInPicture = false

    init(request: MediaPlaybackRequest) {
        self.request = request
        _session = StateObject(wrappedValue: MediaPlayerSession(request: request))
        _activeEngine = State(initialValue: MediaPlaybackPolicy.preferredEngine(for: request))
        if request.compatibilityResourceLoader == nil {
            _resolvedCompatibilityRequest = State(
                initialValue: request.compatibilityPlaybackRequest
            )
        }
    }

    var body: some View {
        if request.isAudioOnly {
            StandaloneAudioPlayerView(request: request).id(request.id)
        } else {
            videoPlayerBody
        }
    }

    private var videoPlayerBody: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch activeEngine {
            case .system:
                ZStack {
                    SystemPlayerController(
                        player: session.player,
                        startPictureInPicture: shouldStartPictureInPicture,
                        onSeekCommitted: {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        },
                        onPictureInPictureEvent: { phase, error in
                            var details = ["phase": phase]
                            if let error {
                                details["error"] = error.localizedDescription
                            }
                            DiagnosticLogStore.shared.record(
                                phase == "failed" ? .warning : .info,
                                categoryKey: "diagnostics.category.media",
                                messageKey: "diagnostics.media.player_switch",
                                details: details.merging(["target": "pictureInPicture"]) { _, new in new }
                            )
                            if phase == "didStart" {
                                shouldStartPictureInPicture = false
                            }
                        }
                    )
                    .ignoresSafeArea(edges: .bottom)
                }

                if let errorMessage = session.errorMessage {
                    playbackErrorView(
                        (!MediaPlaybackPolicy.hasCompatibilityEngine
                            && MediaPlaybackPolicy.requiresCompatibilityEngine(for: request))
                            ? NSLocalizedString("player.compatibility_unavailable", comment: "")
                            : errorMessage
                    )
                }
            case .compatibility:
#if canImport(MobileVLCKit)
                if let compatibilityRequest = activeCompatibilityRequest {
                    VLCBuiltInPlayerView(
                        request: compatibilityRequest,
                        close: { dismiss() },
                        useSystemPlayer: canPrepareSystemPlayback(from: compatibilityRequest)
                            ? prepareSystemPlayback
                            : nil,
                        compatibilityFailed: handleCompatibilityFailure,
                        sourceTrackChange: compatibilityRequest.sourceTrackRequestLoader == nil
                            ? nil
                            : handleSourceTrackChange,
                        serverSeek: compatibilityRequest.serverSeekRequestLoader == nil
                            ? nil
                            : handleServerSeek,
                        qualityChange: compatibilityRequest.qualityRequestLoader == nil
                            ? nil
                            : handleQualityChange,
                        openExternal: {
                            if request.allowsExternalHandoff {
                                showExternalPicker = true
                            }
                        }
                    )
                    .id(compatibilityRequest.id)
                } else {
                    ProgressView()
                        .tint(.white)
                }
#else
                playbackErrorView(NSLocalizedString("player.compatibility_unavailable", comment: ""))
#endif
            }

            if isPreparingAlternative {
                ProgressView()
                    .tint(.white)
                    .padding(14)
                    .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 8))
            }

            if showExternalPicker {
                externalPlayerPicker
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(2)
            }

            if showCredentialHandoffWarning {
                credentialHandoffWarning
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(3)
            }

            if systemQualityPanelPresented {
                systemQualityPanel
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .zIndex(4)
            }
        }
        .nastartPageTheme()
        .navigationTitle(request.title.isEmpty ? "player.title" : request.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar(activeEngine == .compatibility ? .hidden : .visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                MediaNavigationActionButton(Text("action.done")) {
                    dismiss()
                }
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
#if canImport(MobileVLCKit)
                if MediaPlaybackPolicy.allowsSystemPlayer(for: request)
                    && MediaPlaybackPolicy.allowsCompatibilityPlayer(for: request) {
                    Menu {
                        Button {
                            selectEngine(.system)
                        } label: {
                            Label("player.engine.system", systemImage: activeEngine == .system ? "checkmark" : "play.rectangle")
                        }
                        Button {
                            selectEngine(.compatibility)
                        } label: {
                            Label("player.engine.compatibility", systemImage: activeEngine == .compatibility ? "checkmark" : "rectangle.stack")
                        }
                    } label: {
                        Image(systemName: "rectangle.stack")
                    }
                    .accessibilityLabel(Text("player.engine.choose"))
                }
#endif
                if request.allowsExternalHandoff {
                    Button {
                        showExternalPicker = true
                    } label: {
                        Image(systemName: "arrow.up.forward.app")
                    }
                    .accessibilityLabel(Text("devices.files.open_external"))
                }
                if activeEngine == .system {
                    Button {
                        togglePlayerOrientation()
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                    }
                    .accessibilityLabel(Text("player.fullscreen"))
                }
            }
        }
        .sheet(item: $sharePayload) { payload in
            SystemShareView(items: [payload.url], includesVideoPlayers: true)
        }
        .onAppear {
            PlayerOrientationController.setPlayerActive(
                true,
                initialMode: request.initialOrientationMode
            )
            if activeEngine == .system {
                session.play()
            } else if activeCompatibilityRequest == nil {
                Task { _ = await resolveCompatibilityRequest() }
            }
        }
        .task {
            // Jellyfin and DSM resources are validated while their final playback route is
            // prepared. A second probe would compete with the player's first-frame request.
            if request.source == .directURL, request.url.host != "127.0.0.1" {
                await MediaPlaybackProbe.run(request)
            }
        }
        .onDisappear {
            compatibilityLoadTask?.cancel()
            compatibilityFallbackLoadTask?.cancel()
            compatibilityFallbackRequestLoadTask?.cancel()
            externalHandoffLoadTask?.cancel()
            sourceTrackLoadTask?.cancel()
            serverSeekLoadTask?.cancel()
            qualityLoadTask?.cancel()
            session.pause()
            // A Jellyfin direct-play request can be replaced by a negotiated
            // HLS request before the user enters system AVPlayer/PiP.  The
            // replacement owns the live tracker; using the original direct
            // tracker here reports the stale zero position on close, so the
            // next "Continue Watching" launch starts from the beginning.
            let activeTracker = activeCompatibilityRequest?.playbackTracker
                ?? request.playbackTracker
            activeTracker?.stopped(
                failed: activeEngine == .system
                    ? session.errorMessage != nil
                    : compatibilityDidFail
            )
            PlayerOrientationController.setPlayerActive(false)
        }
        .onChange(of: session.errorMessage) { errorMessage in
            guard
                errorMessage != nil,
                activeEngine == .system,
                MediaPlaybackPolicy.shouldAutomaticallyFallback(for: request),
                !didAutomaticallyFallback
            else {
                return
            }
            didAutomaticallyFallback = true
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_fallback",
                details: [
                    "from": "AVPlayer",
                    "to": "MobileVLCKit",
                    "reason": "playerError"
                ]
            )
            selectEngine(.compatibility)
        }
        .onChange(of: session.fallbackReason) { reason in
            guard
                let reason,
                activeEngine == .system,
                MediaPlaybackPolicy.shouldAutomaticallyFallback(for: request),
                !didAutomaticallyFallback
            else {
                return
            }
            didAutomaticallyFallback = true
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_fallback",
                details: [
                    "from": "AVPlayer",
                    "to": "MobileVLCKit",
                    "reason": reason
                ]
            )
            selectEngine(.compatibility)
        }
    }

    @ViewBuilder
    private func playbackErrorView(_ errorMessage: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title2)
            Text("player.load_failed")
                .font(.headline)
            Text(errorMessage)
                .font(.caption)
                .multilineTextAlignment(.center)
                .lineLimit(4)
            if request.allowsExternalHandoff {
                Button {
                    showExternalPicker = true
                } label: {
                    Label("devices.files.open_external", systemImage: "arrow.up.forward.app")
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
            } else {
                switch request.source {
                case .emby:
                    Text("emby.error.playback")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                case .plex:
                    Text("Plex 播放准备失败，请检查服务器连通或转码设置")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                case .jellyfin:
                    Text("jellyfin.player.retry_hint")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                case .dsmFile:
                    Text("dsm.player.retry_hint")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                case .directURL:
                    EmptyView()
                }
                Button("action.done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
            }
        }
        .foregroundStyle(.white)
        .padding(22)
    }

    private var externalPlayerPicker: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { dismissExternalPicker() }

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("service.external.title")
                        .font(.headline)
                    Spacer()
                    Button(action: dismissExternalPicker) {
                        Image(systemName: "xmark")
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("action.cancel"))
                }
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .padding(.vertical, 8)

                Divider()

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(ExternalOpenTarget.installedPlayers) { target in
                            externalPickerRow(
                                title: target.displayName,
                                systemImage: "play.rectangle"
                            ) {
                                dismissExternalPicker()
                                requestExternalOpen(target)
                            }
                        }
                        externalPickerRow(
                            title: NSLocalizedString("external.browser", comment: ""),
                            systemImage: "safari"
                        ) {
                            dismissExternalPicker()
                            requestExternalOpen(.safari)
                        }
                        externalPickerRow(
                            title: NSLocalizedString("external.other_apps", comment: ""),
                            systemImage: "square.and.arrow.up"
                        ) {
                            dismissExternalPicker()
                            requestExternalShare()
                        }
                    }
                }
                .frame(maxHeight: 320)
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: 360)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .padding(24)
        }
    }

    private var credentialHandoffWarning: some View {
        ZStack {
            Color.black.opacity(0.48).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.shield")
                        .font(.title3)
                    Text("external.credential_warning.title")
                        .font(.headline)
                }

                Text("external.credential_warning.message")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    Button("action.cancel") {
                        cancelCredentialHandoff()
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button("external.credential_warning.continue") {
                        continueCredentialHandoff()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                }
            }
            .foregroundStyle(.primary)
            .padding(20)
            .frame(maxWidth: 420)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .padding(24)
        }
    }

    @ViewBuilder
    private func externalPickerRow(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .frame(width: 24)
                Text(title)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Divider().padding(.leading, 52)
    }

    private func dismissExternalPicker() {
        withAnimation(.easeOut(duration: 0.16)) {
            showExternalPicker = false
        }
    }

    private func continueCredentialHandoff() {
        showCredentialHandoffWarning = false
        if let target = pendingExternalTarget {
            openExternal(target)
        } else if pendingShareHandoff {
            sharePayload = ServiceSharePayload(url: handoffRequest.externalHandoffURL)
        }
        pendingExternalTarget = nil
        pendingShareHandoff = false
    }

    private func cancelCredentialHandoff() {
        showCredentialHandoffWarning = false
        pendingExternalTarget = nil
        pendingShareHandoff = false
    }

    private func selectEngine(
        _ engine: MediaPlaybackEngine,
        resumePosition: Double? = nil
    ) {
        guard activeEngine != engine else { return }
        didAutomaticallyFallback = true
        if engine == .compatibility {
            compatibilityResumePosition = resumePosition
                ?? session.normalizedPosition
                ?? request.initialPosition
        }
        session.pause()
        if engine == .compatibility,
           request.compatibilityResourceLoader != nil,
           resolvedCompatibilityRequest == nil {
            Task {
                _ = await resolveCompatibilityRequest()
                activeEngine = .compatibility
            }
            return
        }
        if engine == .compatibility,
           let currentRequest = resolvedCompatibilityRequest {
            let resource = MediaPlaybackResource(
                url: currentRequest.url,
                fileExtensionOverride: currentRequest.fileExtensionOverride,
                subtitleURL: currentRequest.externalSubtitleURL
            )
            // Build from the active replacement, not the original request.
            // This preserves timelineOffsetSeconds for a transcode stream and
            // carries the selected source tracks/quality into VLC.
            resolvedCompatibilityRequest = currentRequest.playbackRequest(
                using: resource,
                initialPositionOverride: compatibilityResumePosition
            )
        }
        activeEngine = engine
        if engine == .system {
            session.replaceRequest(
                activeCompatibilityRequest ?? request,
                normalizedPosition: resumePosition
            )
            session.play(from: resumePosition)
        }
    }

    private func canPrepareSystemPlayback(from activeRequest: MediaPlaybackRequest) -> Bool {
        MediaPlaybackPolicy.allowsSystemPlayer(for: activeRequest)
            || (activeRequest.source == .jellyfin
                && activeRequest.qualityRequestLoader != nil
                && activeRequest.qualityOptions.contains { $0.id == "12000000" })
    }

    private func prepareSystemPlayback(
        runtimeState: MediaPlaybackRuntimeState,
        startsPictureInPicture: Bool
    ) {
        guard let activeRequest = activeCompatibilityRequest else { return }
        if MediaPlaybackPolicy.allowsSystemPlayer(for: activeRequest) {
            shouldStartPictureInPicture = startsPictureInPicture
            selectEngine(.system, resumePosition: runtimeState.normalizedPosition)
            return
        }
        guard
            activeRequest.source == .jellyfin,
            let loader = activeRequest.qualityRequestLoader,
            activeRequest.qualityOptions.contains(where: { $0.id == "12000000" })
        else {
            return
        }

        sourceTrackLoadTask?.cancel()
        serverSeekLoadTask?.cancel()
        qualityLoadTask?.cancel()
        isPreparingAlternative = true
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.player_switch",
            details: [
                "from": "MobileVLCKit",
                "to": "AVPlayer",
                "reason": "pictureInPicture",
                "preparation": "serverHLS"
            ]
        )
        qualityLoadTask = Task { @MainActor in
            let startedAt = Date()
            let replacement = await loader("12000000", runtimeState)
            guard !Task.isCancelled else { return }
            qualityLoadTask = nil
            isPreparingAlternative = false
            guard let replacement,
                  MediaPlaybackPolicy.allowsSystemPlayer(for: replacement) else {
                DiagnosticLogStore.shared.record(
                    .error,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.quality_switch_failed",
                    details: ["target": "pictureInPicture"]
                )
                return
            }
            compatibilityDidFail = false
            compatibilityResumePosition = replacement.initialPosition
            resolvedCompatibilityRequest = replacement
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.quality_switch_ready",
                details: [
                    "target": "pictureInPicture",
                    "prepareMs": String(Int(max(Date().timeIntervalSince(startedAt), 0) * 1_000)),
                    "extension": replacement.fileExtensionHint
                ]
            )
            activateSystemPlayback(
                with: replacement,
                runtimeState: runtimeState,
                startsPictureInPicture: startsPictureInPicture
            )
        }
    }

    private func activateSystemPlayback(
        with replacement: MediaPlaybackRequest,
        runtimeState: MediaPlaybackRuntimeState,
        startsPictureInPicture: Bool
    ) {
        shouldStartPictureInPicture = startsPictureInPicture
        compatibilityResumePosition = replacement.initialPosition
        resolvedCompatibilityRequest = replacement
        let resumePosition = replacement.timelineOffsetSeconds > 0
            ? nil
            : runtimeState.normalizedPosition ?? replacement.initialPosition
        activeEngine = .system
        session.replaceRequest(replacement, normalizedPosition: resumePosition)
        session.play(from: resumePosition)
    }

    private var systemRuntimeState: MediaPlaybackRuntimeState {
        let currentSeconds = session.player.currentTime().seconds
        return MediaPlaybackRuntimeState(
            normalizedPosition: session.normalizedPosition,
            positionSeconds: currentSeconds.isFinite ? currentSeconds : nil,
            playbackRate: session.player.rate,
            audioTrackOrdinal: nil,
            subtitleTrackOrdinal: nil,
            subtitlesDisabled: false,
            subtitleSelectionKnown: false,
            orientationMode: request.initialOrientationMode
        )
    }

    private var systemQualityPanel: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { systemQualityPanelPresented = false }

            HStack {
                Spacer()
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("player.quality")
                            .font(.headline)
                        Spacer()
                        Button {
                            systemQualityPanelPresented = false
                        } label: {
                            Image(systemName: "xmark")
                                .frame(width: 36, height: 36)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    Divider()

                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach((activeCompatibilityRequest ?? request).qualityOptions) { option in
                                Button {
                                    systemQualityPanelPresented = false
                                    handleQualityChange(
                                        qualityID: option.id,
                                        runtimeState: systemRuntimeState
                                    )
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: (activeCompatibilityRequest ?? request).selectedQualityID == option.id
                                              ? "checkmark.circle.fill"
                                              : "circle")
                                        Text(option.title)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 48)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(width: 320)
                .foregroundStyle(.primary)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                .padding(.trailing, 18)
            }
        }
    }

    private func handleCompatibilityFailure(runtimeState: MediaPlaybackRuntimeState) {
        compatibilityDidFail = true
        guard
            compatibilityFallbackAttemptCount < 2,
            !isPreparingAlternative,
            let failingRequest = activeCompatibilityRequest,
            failingRequest.compatibilityFallbackResource != nil
                || failingRequest.compatibilityFallbackResourceLoader != nil
                || failingRequest.compatibilityFallbackRequestLoader != nil
        else {
            return
        }

        // The automatic path is intentionally bounded: one direct reconnect
        // may be followed by one server fallback. The replacement itself does
        // not create an unbounded retry loop.
        compatibilityFallbackAttemptCount += 1
        didUseCompatibilityFallback = true
        let resumePosition = runtimeState.normalizedPosition
            ?? failingRequest.initialPosition
            ?? compatibilityResumePosition
        DiagnosticLogStore.shared.record(
            .warning,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.player_fallback",
            details: [
                "from": "MobileVLCKit",
                "to": "compatibilityReplacement",
                "reason": "originalPlaybackFailed",
                "position": runtimeState.positionSeconds.map { String(format: "%.1f", $0) } ?? "-",
                "attempt": "\(compatibilityFallbackAttemptCount)"
            ]
        )

        // A DSM/direct stream can fail because its HTTP connection was dropped
        // even though the media itself is healthy. Reopen that same resource
        // once at the live playhead. A Jellyfin original has already passed
        // the server probe, so reopening its large Range resource after a
        // decoder/seek failure would repeat the iPad failure; Jellyfin switches
        // to its prepared compatibility request on the first real failure.
        if compatibilityFallbackAttemptCount == 1,
           failingRequest.fileExtensionHint != "m3u8",
           failingRequest.source != .jellyfin {
            let resource = MediaPlaybackResource(
                url: failingRequest.url,
                fileExtensionOverride: failingRequest.fileExtensionOverride,
                subtitleURL: failingRequest.externalSubtitleURL
            )
            let replacement = failingRequest.playbackRequest(
                using: resource,
                initialPositionOverride: resumePosition,
                runtimeState: runtimeState,
                retainsFallback: true
            )
            compatibilityDidFail = false
            compatibilityResumePosition = replacement.initialPosition ?? resumePosition
            resolvedCompatibilityRequest = replacement
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_fallback",
                details: [
                    "from": "MobileVLCKit",
                    "to": "MobileVLCKit",
                    "reason": "directResourceReconnect",
                    "position": resumePosition.map { String(format: "%.1f", $0) } ?? "-"
                ]
            )
            return
        }

        Task { @MainActor in
            let startedAt = Date()
            let replacement = await resolveCompatibilityFallbackRequest(
                from: failingRequest,
                resumePosition: resumePosition,
                runtimeState: runtimeState
            )
            guard !Task.isCancelled else { return }
            guard let replacement else {
                DiagnosticLogStore.shared.record(
                    .error,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.player_failed",
                    details: [
                        "engine": "MobileVLCKit",
                        "reason": "compatibilityReplacementUnavailable"
                    ]
                )
                return
            }
            compatibilityDidFail = false
            let preparedReplacement = replacement.applyingRuntimePreferences(runtimeState)
            compatibilityResumePosition = preparedReplacement.initialPosition ?? resumePosition
            resolvedCompatibilityRequest = preparedReplacement
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_fallback",
                details: [
                    "from": "MobileVLCKit",
                    "to": "MobileVLCKit",
                    "reason": "compatibilityReplacementReady",
                    "prepareMs": String(Int(max(Date().timeIntervalSince(startedAt), 0) * 1_000)),
                    "extension": replacement.fileExtensionHint
                ]
            )

            // A Jellyfin fallback is a negotiated HLS stream. Let AVPlayer own
            // the native HLS playlist/segment pipeline on both iPhone and iPad;
            // keep VLC only as the bounded fallback if AVPlayer cannot produce
            // a frame. Reopening the HLS stream in VLC here can report
            // `playing` while never advancing its playback clock on iPad.
            if preparedReplacement.fileExtensionHint == "m3u8",
               MediaPlaybackPolicy.allowsSystemPlayer(for: preparedReplacement) {
                activateSystemPlayback(
                    with: preparedReplacement,
                    runtimeState: runtimeState,
                    startsPictureInPicture: false
                )
            }
        }
    }

    private func handleSourceTrackChange(
        audioTrackID: Int?,
        subtitleTrackID: Int?,
        runtimeState: MediaPlaybackRuntimeState
    ) {
        guard let activeRequest = activeCompatibilityRequest,
              let loader = activeRequest.sourceTrackRequestLoader,
              activeRequest.selectedSourceAudioTrackID != audioTrackID
                || activeRequest.selectedSourceSubtitleTrackID != subtitleTrackID else {
            return
        }
        sourceTrackLoadTask?.cancel()
        serverSeekLoadTask?.cancel()
        isPreparingAlternative = true
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.source_track_switch_requested",
            details: [
                "audioStreamIndex": audioTrackID.map(String.init) ?? "default",
                "subtitleStreamIndex": subtitleTrackID.map(String.init) ?? "none",
                "position": runtimeState.normalizedPosition.map { String(format: "%.4f", $0) } ?? "-"
            ]
        )
        sourceTrackLoadTask = Task { @MainActor in
            let startedAt = Date()
            let replacement = await loader(audioTrackID, subtitleTrackID, runtimeState)
            guard !Task.isCancelled else { return }
            isPreparingAlternative = false
            sourceTrackLoadTask = nil
            guard let replacement else {
                DiagnosticLogStore.shared.record(
                    .error,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.source_track_switch_failed"
                )
                return
            }
            compatibilityDidFail = false
            didUseCompatibilityFallback = false
            compatibilityFallbackAttemptCount = 0
            compatibilityResumePosition = replacement.initialPosition
            resolvedCompatibilityRequest = replacement
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.source_track_switch_ready",
                details: [
                    "audioStreamIndex": audioTrackID.map(String.init) ?? "default",
                    "subtitleStreamIndex": subtitleTrackID.map(String.init) ?? "none",
                    "prepareMs": String(Int(max(Date().timeIntervalSince(startedAt), 0) * 1_000)),
                    "extension": replacement.fileExtensionHint
                ]
            )
        }
    }

    private func handleServerSeek(
        targetSeconds: Double,
        runtimeState: MediaPlaybackRuntimeState
    ) {
        guard let activeRequest = activeCompatibilityRequest,
              let loader = activeRequest.serverSeekRequestLoader,
              targetSeconds.isFinite else {
            return
        }
        sourceTrackLoadTask?.cancel()
        serverSeekLoadTask?.cancel()
        isPreparingAlternative = true
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.server_seek_requested",
            details: [
                "fromSeconds": runtimeState.positionSeconds.map { String(format: "%.1f", $0) } ?? "-",
                "targetSeconds": String(format: "%.1f", targetSeconds)
            ]
        )
        serverSeekLoadTask = Task { @MainActor in
            let startedAt = Date()
            let replacement = await loader(targetSeconds, runtimeState)
            guard !Task.isCancelled else { return }
            isPreparingAlternative = false
            serverSeekLoadTask = nil
            guard let replacement else {
                DiagnosticLogStore.shared.record(
                    .error,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.server_seek_failed"
                )
                return
            }
            compatibilityDidFail = false
            didUseCompatibilityFallback = false
            compatibilityFallbackAttemptCount = 0
            compatibilityResumePosition = replacement.initialPosition
            resolvedCompatibilityRequest = replacement
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.server_seek_ready",
                details: [
                    "targetSeconds": String(format: "%.1f", targetSeconds),
                    "prepareMs": String(Int(max(Date().timeIntervalSince(startedAt), 0) * 1_000)),
                    "extension": replacement.fileExtensionHint
                ]
            )
        }
    }

    private func handleQualityChange(
        qualityID: String,
        runtimeState: MediaPlaybackRuntimeState
    ) {
        guard let activeRequest = activeCompatibilityRequest,
              let loader = activeRequest.qualityRequestLoader,
              activeRequest.selectedQualityID != qualityID else {
            return
        }
        sourceTrackLoadTask?.cancel()
        serverSeekLoadTask?.cancel()
        qualityLoadTask?.cancel()
        isPreparingAlternative = true
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.quality_switch_requested",
            details: [
                "from": activeRequest.selectedQualityID ?? "auto",
                "target": qualityID,
                "positionSeconds": runtimeState.positionSeconds.map {
                    String(format: "%.1f", $0)
                } ?? "-"
            ]
        )
        qualityLoadTask = Task { @MainActor in
            let startedAt = Date()
            let replacement = await loader(qualityID, runtimeState)
            guard !Task.isCancelled else { return }
            isPreparingAlternative = false
            qualityLoadTask = nil
            guard let replacement else {
                DiagnosticLogStore.shared.record(
                    .error,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.quality_switch_failed",
                    details: ["target": qualityID]
                )
                return
            }
            compatibilityDidFail = false
            didUseCompatibilityFallback = false
            compatibilityFallbackAttemptCount = 0
            compatibilityResumePosition = replacement.initialPosition
            resolvedCompatibilityRequest = replacement
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.quality_switch_ready",
                details: [
                    "target": qualityID,
                    "prepareMs": String(Int(max(Date().timeIntervalSince(startedAt), 0) * 1_000)),
                    "extension": replacement.fileExtensionHint
                ]
            )
        }
    }

    private func openExternal(_ target: ExternalOpenTarget) {
        session.pause()
        guard let targetURL = target.url(
            endpoint: handoffRequest.externalHandoffURL,
            filename: handoffRequest.externalFilename,
            subtitleURL: handoffRequest.externalHandoffSubtitleURL
        ) else {
            sharePayload = ServiceSharePayload(url: handoffRequest.externalHandoffURL)
            return
        }
        UIApplication.shared.open(targetURL, options: [:]) { accepted in
            DiagnosticLogStore.shared.record(
                accepted ? .info : .error,
                categoryKey: "diagnostics.category.media",
                messageKey: accepted
                    ? "diagnostics.media.external_handoff_accepted"
                    : "diagnostics.media.external_handoff_failed",
                details: [
                    "targetApp": target.diagnosticName,
                    "extension": handoffRequest.externalHandoffFileExtensionHint.isEmpty
                        ? "-"
                        : handoffRequest.externalHandoffFileExtensionHint,
                    "mode": externalHandoffMode(for: handoffRequest)
                ]
            )
            guard !accepted else { return }
            DispatchQueue.main.async {
                sharePayload = ServiceSharePayload(url: handoffRequest.externalHandoffURL)
            }
        }
    }

    private func requestExternalOpen(_ target: ExternalOpenTarget) {
        Task {
            _ = await resolveExternalHandoffRequest()
            guard handoffRequest.containsSensitiveCredential else {
                openExternal(target)
                return
            }
            pendingExternalTarget = target
            showCredentialHandoffWarning = true
        }
    }

    private func externalHandoffMode(for request: MediaPlaybackRequest) -> String {
        switch request.externalHandoffFileExtensionHint {
        case "m3u8": return "serverNegotiatedHLS"
        case "ts": return "serverNegotiatedTransportStream"
        default: return "directHandoff"
        }
    }

    private func requestExternalShare() {
        Task {
            _ = await resolveExternalHandoffRequest()
            guard handoffRequest.containsSensitiveCredential else {
                sharePayload = ServiceSharePayload(url: handoffRequest.externalHandoffURL)
                return
            }
            pendingExternalTarget = nil
            pendingShareHandoff = true
            showCredentialHandoffWarning = true
        }
    }

    private var activeCompatibilityRequest: MediaPlaybackRequest? {
        resolvedCompatibilityRequest
    }

    private var handoffRequest: MediaPlaybackRequest {
        resolvedExternalHandoffRequest ?? request
    }

    @MainActor
    private func resolveCompatibilityRequest() async -> MediaPlaybackRequest {
        if let resolvedCompatibilityRequest { return resolvedCompatibilityRequest }
        guard let loader = request.compatibilityResourceLoader else {
            return request.compatibilityPlaybackRequest
        }
        isPreparingAlternative = true
        defer { isPreparingAlternative = false }
        let task: Task<MediaPlaybackResource?, Never>
        if let compatibilityLoadTask {
            task = compatibilityLoadTask
        } else {
            task = Task { await loader() }
            compatibilityLoadTask = task
        }
        let resource = await task.value
        compatibilityLoadTask = nil
        let resolved = resource.map {
            request.playbackRequest(
                using: $0,
                initialPositionOverride: compatibilityResumePosition
            )
        }
            ?? request.compatibilityPlaybackRequest
        resolvedCompatibilityRequest = resolved
        return resolved
    }

    @MainActor
    private func resolveCompatibilityFallbackRequest(
        from failingRequest: MediaPlaybackRequest,
        resumePosition: Double?,
        runtimeState: MediaPlaybackRuntimeState?
    ) async -> MediaPlaybackRequest? {
        if let loader = failingRequest.compatibilityFallbackRequestLoader {
            isPreparingAlternative = true
            defer { isPreparingAlternative = false }
            let task: Task<MediaPlaybackRequest?, Never>
            if let compatibilityFallbackRequestLoadTask {
                task = compatibilityFallbackRequestLoadTask
            } else {
                task = Task { await loader(runtimeState) }
                compatibilityFallbackRequestLoadTask = task
            }
            let replacement = await task.value
            compatibilityFallbackRequestLoadTask = nil
            return replacement
        }
        if let resource = failingRequest.compatibilityFallbackResource {
            return failingRequest.playbackRequest(
                using: resource,
                initialPositionOverride: resumePosition,
                runtimeState: runtimeState,
                retainsFallback: false
            )
        }
        guard let loader = failingRequest.compatibilityFallbackResourceLoader else { return nil }
        isPreparingAlternative = true
        defer { isPreparingAlternative = false }
        let task: Task<MediaPlaybackResource?, Never>
        if let compatibilityFallbackLoadTask {
            task = compatibilityFallbackLoadTask
        } else {
            task = Task { await loader(runtimeState) }
            compatibilityFallbackLoadTask = task
        }
        let resource = await task.value
        compatibilityFallbackLoadTask = nil
        return resource.map {
            failingRequest.playbackRequest(
                using: $0,
                initialPositionOverride: resumePosition,
                runtimeState: runtimeState,
                retainsFallback: false
            )
        }
    }

    @MainActor
    private func resolveExternalHandoffRequest() async -> MediaPlaybackRequest {
        if let resolvedExternalHandoffRequest { return resolvedExternalHandoffRequest }
        if request.externalHandoffResource != nil {
            resolvedExternalHandoffRequest = request
            return request
        }
        guard let loader = request.externalHandoffResourceLoader else {
            return request
        }
        isPreparingAlternative = true
        defer { isPreparingAlternative = false }
        let task: Task<MediaPlaybackResource?, Never>
        if let externalHandoffLoadTask {
            task = externalHandoffLoadTask
        } else {
            task = Task { await loader() }
            externalHandoffLoadTask = task
        }
        let resource = await task.value
        externalHandoffLoadTask = nil
        let resolved = resource.map { resource in
            MediaPlaybackRequest(
                url: request.url,
                title: request.title,
                allowsSelfSignedCertificates: request.allowsSelfSignedCertificates,
                source: request.source,
                fileExtensionOverride: request.fileExtensionOverride,
                initialPosition: request.initialPosition,
                externalSubtitleURL: request.externalSubtitleURL,
                preferredAudioTrackOrdinal: request.preferredAudioTrackOrdinal,
                preferredSubtitleTrackOrdinal: request.preferredSubtitleTrackOrdinal,
                prefersSubtitlesDisabled: request.prefersSubtitlesDisabled,
                initialOrientationMode: request.initialOrientationMode,
                initialPlaybackRate: request.initialPlaybackRate,
                isPrivateNetworkRoute: request.isPrivateNetworkRoute,
                playbackTracker: request.playbackTracker,
                compatibilityResource: request.compatibilityResource,
                compatibilityFallbackResource: request.compatibilityFallbackResource,
                externalHandoffResource: resource,
                compatibilityResourceLoader: request.compatibilityResourceLoader,
                compatibilityFallbackResourceLoader: request.compatibilityFallbackResourceLoader,
                compatibilityFallbackRequestLoader: request.compatibilityFallbackRequestLoader,
                playbackTraceID: request.playbackTraceID
            )
        } ?? request
        resolvedExternalHandoffRequest = resolved
        return resolved
    }

    private func togglePlayerOrientation() {
        let isLandscape = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .contains { $0.interfaceOrientation.isLandscape }
        PlayerOrientationController.requestPlayerOrientation(isLandscape ? .portrait : .landscape)
    }
}

struct PlaybackUITrack: Identifiable, Equatable {
    let id: Int32
    let name: String
}

#if canImport(MobileVLCKit)
private typealias VLCSubtitleTrack = PlaybackUITrack
private typealias VLCAudioTrack = PlaybackUITrack

enum VLCTrustDirectory {
    static func options(for request: MediaPlaybackRequest) -> [String] {
        guard
            request.allowsSelfSignedCertificates,
            let certificateData = CertificatePinStore.shared.trustedCertificateData(
                host: request.url.host,
                port: request.url.port
            ),
            let directory = writePEMCertificate(
                certificateData,
                host: request.url.host,
                port: request.url.port
            )
        else {
            return []
        }
        return ["--gnutls-dir-trust=\(directory.path)"]
    }

    private static func writePEMCertificate(
        _ certificateData: Data,
        host: String?,
        port: Int?
    ) -> URL? {
        guard let cachesURL = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else {
            return nil
        }
        let safeHost = (host ?? "server").map { character in
            character.isLetter || character.isNumber || character == "." ? character : "_"
        }
        let directory = cachesURL
            .appendingPathComponent("VLCTrust", isDirectory: true)
            .appendingPathComponent("\(String(safeHost))-\(port ?? 443)", isDirectory: true)
        let certificateURL = directory.appendingPathComponent("certificate.pem")
        let base64 = certificateData.base64EncodedString(options: .lineLength64Characters)
        let pem = "-----BEGIN CERTIFICATE-----\n\(base64)\n-----END CERTIFICATE-----\n"
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            try Data(pem.utf8).write(to: certificateURL, options: .atomic)
            return directory
        } catch {
            return nil
        }
    }
}

private enum VLCPlaybackRuntime {
    static let configureEventDelivery: Void = {
        VLCLibrary.sharedEventsConfiguration = VLCEventsLegacyConfiguration()
    }()
}

private enum VLCTrackSelectionKind: String {
    case audio
    case subtitle
}

private struct PendingVLCTrackSelection {
    let targetID: Int32
    let previousID: Int32
    let startedAt: Date
}

private final class VLCMediaPlayerSession: NSObject, ObservableObject, VLCMediaPlayerDelegate {
    let player: VLCMediaPlayer
    @Published private(set) var isPlaying = false
    @Published private(set) var isMuted = false
    @Published private(set) var position: Double = 0
    @Published private(set) var isSeekable = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var subtitleTracks: [VLCSubtitleTrack] = []
    @Published private(set) var selectedSubtitleTrackID: Int32 = -1
    @Published private(set) var audioTracks: [VLCAudioTrack] = []
    @Published private(set) var selectedAudioTrackID: Int32 = -1
    @Published private(set) var isBuffering = true
    @Published private(set) var hasStartedPlayback = false
    @Published private(set) var currentTimeText = "00:00"
    @Published private(set) var currentTimeSeconds = 0.0
    @Published private(set) var durationText = "--:--"
    @Published private(set) var durationSeconds = 0.0
    @Published private(set) var playbackRate: Float = 1
    private let request: MediaPlaybackRequest
    private let hasCustomTLSRoot: Bool
    private var lastStateDescription = ""
    private let initialPosition: Double?
    private let externalSubtitleURL: URL?
    private let preferredAudioTrackOrdinal: Int?
    private let preferredSubtitleTrackOrdinal: Int?
    private let prefersSubtitlesDisabled: Bool
    private var didApplyInitialPosition = false
    private var didApplyInitialAudioTrack = false
    private var didApplyInitialSubtitleTrack = false
    private var didApplyPlaybackRate = false
    private var desiredAudioTrackID: Int32?
    private var desiredSubtitleTrackID: Int32?
    private var pendingAudioTrackSelection: PendingVLCTrackSelection?
    private var pendingSubtitleTrackSelection: PendingVLCTrackSelection?
    private var audioTrackSelectionCheckWorkItem: DispatchWorkItem?
    private var subtitleTrackSelectionCheckWorkItem: DispatchWorkItem?
    private var desiredPlaybackRate: Float
    private var didApplySubtitleStyle = false
    private var didAddExternalSubtitle = false
    private var externalSubtitleSelectionWorkItem: DispatchWorkItem?
    private var subtitleTrackIDsBeforeExternalAdd: Set<Int32> = []
    private var lastSubtitleTrackIDs: [Int32] = []
    private var lastAudioTrackIDs: [Int32] = []
    private var cachedSubtitleTracks: [VLCSubtitleTrack] = []
    private var cachedAudioTracks: [VLCAudioTrack] = []
    private var trackInventoryNeedsRefresh = true
    private var trackInventoryRefreshDeadline = Date.distantPast
    private var lastTrackInventoryRefreshAt: Date?
    private var pendingJumpSeconds = 0
    private var pendingJumpWorkItem: DispatchWorkItem?
    private var startupPlayRetryWorkItem: DispatchWorkItem?
    private var startupPlayRetryCount = 0
    private var unexpectedPauseRecoveryWorkItem: DispatchWorkItem?
    private var didRecordStart = false
    private var didReissueStartupPlay = false
    private var didReachPlayback = false
    private var didRequestStop = false
    private var didFinishPlaybackNaturally = false
    private var reconnectAttempts = 0
    private var reconnectWorkItem: DispatchWorkItem?
    private var isReconnecting = false
    private var reconnectStartedAt: Date?
    private var reconnectRecoveryBaselineSeconds = 0.0
    private var highestPlaybackSeconds = 0.0
    private var lastObservedPlaybackSeconds: Double?
    private var lastPlaybackProgressAt: Date?
    private var pendingResumePosition: Double?
    private var suppressNextClockAdvanceForInitialSeek = false
    private var isUserPaused = false
    private var didRecordFirstFrame = false
    private var pendingSeekStartedAt: Date?
    private var pendingSeekOriginSeconds: Double?
    private var pendingSeekTargetSeconds: Double?
    private var bufferingStartedAt: Date?
    private var lastBufferingState = true
    private var lastTimeStateSyncAt = Date.distantPast
    private var pendingTimeStateSyncWorkItem: DispatchWorkItem?
    private let minimumTimeStateSyncInterval: TimeInterval = 0.25
    private let reconnectTimeout: TimeInterval = 24

    var initialLoadTimeoutNanoseconds: UInt64 {
        let isPrivateHost = request.isPrivateNetworkRoute
            ?? NetworkHostClassifier.isPrivate(request.networkOriginURL.host)
        switch request.source {
        case .emby, .plex:
            return isPrivateHost ? 12_000_000_000 : 15_000_000_000
        case .jellyfin where request.fileExtensionHint == "m3u8" && hasAlternateTransport:
            return isPrivateHost ? 12_000_000_000 : 15_000_000_000
        case .jellyfin:
            // A Jellyfin original can be a very large Matroska file whose
            // index is near the end of the object. Waiting 10–12 seconds for
            // VLC to open that Range input makes the player look black before
            // the already-available HLS fallback is even requested. Keep a
            // small direct-play grace for fast local files, then hand off to
            // the compatibility HLS route so the first visible frame wins.
            return isPrivateHost ? 6_000_000_000 : 5_000_000_000
        case .dsmFile where hasAlternateTransport:
            // DSM video is direct-first. Once the real player has had a
            // short opportunity to produce a frame, the compatibility loader
            // can take over. This avoids adding a probe delay while keeping a
            // bounded recovery path for a black/never-starting stream.
            return isPrivateHost ? 5_000_000_000 : 4_000_000_000
        case .dsmFile:
            return isPrivateHost ? 8_000_000_000 : 6_000_000_000
        case .directURL:
            return 30_000_000_000
        }
    }

    init(request: MediaPlaybackRequest) {
        _ = VLCPlaybackRuntime.configureEventDelivery
        self.request = request
        initialPosition = request.initialPosition
        externalSubtitleURL = request.externalSubtitleURL
        preferredAudioTrackOrdinal = request.preferredAudioTrackOrdinal
        preferredSubtitleTrackOrdinal = request.preferredSubtitleTrackOrdinal
        prefersSubtitlesDisabled = request.prefersSubtitlesDisabled
        desiredPlaybackRate = request.initialPlaybackRate
        // MobileVLCKit's `VLCMediaPlayer(options:)` is not safe on all iPad
        // runtime/library combinations when passed the GnuTLS trust
        // directory option: the native libvlc constructor can dereference a
        // null pointer before Swift receives an error.  This was the actual
        // device-file crash on iPad.  Keep player construction option-free;
        // self-signed HTTPS is handled by the authenticated URLSession-based
        // Range compatibility proxy, which is already the bounded fallback
        // for DSM files.  Plain HTTP and trusted HTTPS still use the same
        // direct-first player path on both device families.
        hasCustomTLSRoot = false
        player = VLCMediaPlayer()
        super.init()
        player.delegate = self
        player.media = makeMedia()
        resetTrackInventoryRefreshWindow()
    }

    private func makeMedia() -> VLCMedia {
        let media = VLCMedia(url: request.url)
        let networkCaching = networkCachingMilliseconds
        media.addOption(":network-caching=\(networkCaching)")
        media.addOption(":file-caching=\(networkCaching)")
        // Keep finite media as a seekable HTTP file even when it comes from
        // the authenticated localhost Range compatibility transport. VLC's
        // live/continuous HTTP helper is intended for an unbounded stream;
        // enabling it here makes a finite Matroska input look non-seekable
        // and can leave iPadOS waiting on a black surface after a Range hop.
        media.addOption(":http-reconnect")
        media.addOption(":input-fast-seek")
        if usesAVFormatDemux {
            media.addOption(":demux=avformat")
        }
        media.addOption(request.forcesSoftwareDecoding ? ":avcodec-hw=none" : ":avcodec-hw=any")
        // MobileVLCKit's freetype-font option expects a readable font file.
        // Copy the system CJK collection into the app cache once so embedded
        // subtitles can render on iOS without relying on a protected system
        // path. External normalized subtitles use the UIKit overlay below.
        media.addOption(":text-renderer=freetype")
        if let cjkFontPath = Self.cjkFontPath {
            media.addOption(":freetype-font=\(cjkFontPath)")
        }
        if request.externalSubtitleURL != nil {
            // External SRT/ASS is rendered by UIKit with a guaranteed CJK
            // font. Prevent VLC from drawing a second tofu/duplicate line.
            media.addOption(":no-spu")
        }
        // Chinese subtitle files in real NAS libraries are a mixture of UTF-8,
        // GBK and legacy GB18030.  Forcing UTF-8 makes the latter render as
        // mojibake (the problem seen in the Mission: Impossible 3 sample).
        // Keep GB18030 as the fallback while asking VLC to auto-detect UTF-8;
        // this preserves modern ASS/SRT files and decodes older ANSI files.
        media.addOption(":subsdec-encoding=GB18030")
        media.addOption(":subsdec-autodetect-utf8=1")
        // Keep text subtitles inside the safe video area. This prevents the
        // second Chinese line from being clipped by the iPhone/iPad bottom
        // inset while retaining a visible outline on bright scenes.
        media.addOption(":sub-margin=32")
        media.addOption(":freetype-outline-thickness=2")
        media.addOption(":freetype-shadow-opacity=128")
        media.addOption(":freetype-rel-fontsize=18")
        return media
    }

    private var networkCachingMilliseconds: Int {
        let isPrivateRoute = request.isPrivateNetworkRoute
            ?? NetworkHostClassifier.isPrivate(request.networkOriginURL.host)
        // Direct HTTP Range files benefit from a short buffer: it keeps
        // startup and seeking responsive. A Jellyfin HLS fallback, however,
        // gets its data one transcoded segment at a time. The old shared
        // 900 ms private-LAN value made a brief NAS transcoder or Wi-Fi jitter
        // immediately visible as repeated stalls. Give HLS enough runway to
        // bridge several segment boundaries without penalising direct play.
        if isHLSCompatibilityStream {
            return isPrivateRoute ? 5_000 : 7_500
        }
        return isPrivateRoute ? 900 : 1_500
    }

    private var isHLSCompatibilityStream: Bool {
        request.source == .jellyfin && request.fileExtensionHint == "m3u8"
    }

    private static var cjkFontPath: String? {
        var sourcePath: String?
        for family in ["PingFangSC-Regular", "HiraginoSansGB-W3"] {
            let font = CTFontCreateWithName(family as CFString, 18, nil)
            if let url = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL {
                sourcePath = url.path
                break
            }
        }
        sourcePath = sourcePath ?? [
            "/System/Library/Fonts/LanguageSupport/PingFang.ttc",
            "/System/Library/Fonts/LanguageSupport/Hiragino Sans GB.ttc",
            "/System/Library/Fonts/PingFang.ttc",
            "/System/Library/Fonts/Hiragino Sans GB.ttc"
        ].first { FileManager.default.fileExists(atPath: $0) }
        guard let sourcePath, FileManager.default.fileExists(atPath: sourcePath) else {
            return nil
        }

        let cacheDirectory = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("Nastart/Fonts", isDirectory: true)
        let cachedFontURL = cacheDirectory.appendingPathComponent("NastartCJK.ttc")
        if !FileManager.default.fileExists(atPath: cachedFontURL.path) {
            do {
                try FileManager.default.createDirectory(
                    at: cacheDirectory,
                    withIntermediateDirectories: true
                )
                let fontData = try Data(contentsOf: URL(fileURLWithPath: sourcePath))
                try fontData.write(to: cachedFontURL, options: .atomic)
            } catch {
                return sourcePath
            }
        }
        return cachedFontURL.path
    }

    private var usesAVFormatDemux: Bool {
        request.fileExtensionHint == "ts" || request.fileExtensionHint == "m2ts"
    }

    func attach(to view: UIView) {
        if let drawable = player.drawable as AnyObject?, drawable === view {
            return
        }
        player.drawable = view
        player.scaleFactor = 0
    }

    func detach(from view: UIView) {
        guard let drawable = player.drawable as AnyObject?, drawable === view else {
            return
        }
        player.drawable = nil
    }

    func play() {
        didRequestStop = false
        didFinishPlaybackNaturally = false
        isUserPaused = false
        didReissueStartupPlay = false
        if !didRecordStart {
            didRecordStart = true
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_started",
                details: MediaPlaybackProbe.baseDetails(for: request).merging([
                    "engine": "MobileVLCKit",
                    "customTLSRoot": hasCustomTLSRoot ? "on" : "off",
                    "decoder": request.forcesSoftwareDecoding ? "software" : "automatic",
                    "demux": usesAVFormatDemux ? "avformat" : "default",
                    "networkCachingMs": "\(networkCachingMilliseconds)",
                    "transport": isHLSCompatibilityStream ? "jellyfinHLS" : "directHTTP",
                    "httpMode": "file",
                    "subtitleFont": Self.cjkFontPath ?? "default",
                    "subtitleEncoding": "GB18030+UTF8Autodetect"
                ]) { current, _ in current }
            )
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        player.play()
        // External normalized subtitles are rendered by CJKSubtitleOverlay.
        // Do not add the same file as a VLC playback slave as well: that
        // produces a second subtitle layer (often tofu boxes) underneath the
        // UIKit-rendered Chinese text.
        scheduleStartupPlayRetries()
        syncState()
    }

    func togglePlayback() {
        if player.isPlaying {
            isUserPaused = true
            reconnectWorkItem?.cancel()
            reconnectWorkItem = nil
            startupPlayRetryWorkItem?.cancel()
            startupPlayRetryWorkItem = nil
            unexpectedPauseRecoveryWorkItem?.cancel()
            unexpectedPauseRecoveryWorkItem = nil
            player.pause()
        } else {
            isUserPaused = false
            lastPlaybackProgressAt = Date()
            player.play()
            scheduleStartupPlayRetries()
        }
        syncState()
    }

    func jump(by seconds: Int) {
        isBuffering = true
        cancelPendingReconnectForUserSeek()
        pendingJumpSeconds += seconds
        if pendingJumpWorkItem == nil {
            let originSeconds = max(Double(player.time.intValue) / 1_000, 0)
            beginSeekMeasurement(
                targetSeconds: max(originSeconds + Double(pendingJumpSeconds), 0)
            )
        } else if let pendingSeekOriginSeconds {
            pendingSeekTargetSeconds = max(
                pendingSeekOriginSeconds + Double(pendingJumpSeconds),
                0
            )
        }
        pendingJumpWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let seconds = self.pendingJumpSeconds
            self.pendingJumpSeconds = 0
            self.pendingJumpWorkItem = nil
            if seconds < 0 {
                self.player.jumpBackward(Int32(clamping: -seconds))
            } else if seconds > 0 {
                self.player.jumpForward(Int32(clamping: seconds))
            }
        }
        pendingJumpWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: workItem)
    }

    func seek(to newPosition: Double) {
        guard player.isSeekable else { return }
        isBuffering = true
        cancelPendingReconnectForUserSeek()
        let position = min(max(newPosition, 0), 1)
        let runtime = max(Double(player.media?.length.intValue ?? 0) / 1_000, 0)
        beginSeekMeasurement(targetSeconds: runtime > 0 ? runtime * position : nil)
        player.position = Float(position)
    }

    @discardableResult
    func seek(toAbsoluteSeconds targetSeconds: Double) -> Bool {
        guard player.isSeekable, targetSeconds.isFinite else { return false }
        let rawDuration = max(Double(player.media?.length.intValue ?? 0) / 1_000, 0)
        let rawTarget = targetSeconds - request.timelineOffsetSeconds
        guard rawDuration > 0, rawTarget >= 0, rawTarget <= rawDuration else { return false }
        isBuffering = true
        cancelPendingReconnectForUserSeek()
        beginSeekMeasurement(targetSeconds: targetSeconds)
        player.position = Float(min(max(rawTarget / rawDuration, 0), 1))
        return true
    }

    func setPlaybackRate(_ rate: Float) {
        let normalizedRate = min(max(rate, 0.25), 4)
        desiredPlaybackRate = normalizedRate
        didApplyPlaybackRate = true
        player.rate = normalizedRate
        playbackRate = normalizedRate
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.playback_rate_changed",
            details: ["rate": String(format: "%.2f", normalizedRate)]
        )
    }

    func toggleMute() {
        guard let audio = player.audio else { return }
        let muted = !audio.isMuted
        audio.isMuted = muted
        isMuted = muted
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.mute_changed",
            details: ["muted": muted ? "yes" : "no"]
        )
    }

    func selectSubtitle(_ track: VLCSubtitleTrack) {
        guard pendingSubtitleTrackSelection?.targetID != track.id,
              selectedSubtitleTrackID != track.id else {
            return
        }
        let selection = PendingVLCTrackSelection(
            targetID: track.id,
            previousID: player.currentVideoSubTitleIndex,
            startedAt: Date()
        )
        desiredSubtitleTrackID = track.id
        didApplyInitialSubtitleTrack = true
        pendingSubtitleTrackSelection = selection
        selectedSubtitleTrackID = track.id
        recordTrackSelectionRequested(selection, kind: .subtitle)
        player.currentVideoSubTitleIndex = track.id
        scheduleTrackSelectionCheck(kind: .subtitle)
    }

    @discardableResult
    func selectExternalSubtitle(_ url: URL?) -> Bool {
        didApplyInitialSubtitleTrack = true
        desiredSubtitleTrackID = -1
        selectedSubtitleTrackID = -1
        player.currentVideoSubTitleIndex = -1
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.external_subtitle",
            details: [
                "operation": "runtimeOverlaySelection",
                "selected": url == nil ? "off" : "normalizedUTF8"
            ]
        )
        return true
    }

    func selectAudio(_ track: VLCAudioTrack) {
        guard pendingAudioTrackSelection?.targetID != track.id,
              selectedAudioTrackID != track.id else {
            return
        }
        let selection = PendingVLCTrackSelection(
            targetID: track.id,
            previousID: player.currentAudioTrackIndex,
            startedAt: Date()
        )
        desiredAudioTrackID = track.id
        didApplyInitialAudioTrack = true
        pendingAudioTrackSelection = selection
        selectedAudioTrackID = track.id
        recordTrackSelectionRequested(selection, kind: .audio)
        player.currentAudioTrackIndex = track.id
        scheduleTrackSelectionCheck(kind: .audio)
    }

    func setSubtitleDelay(_ delaySeconds: Double) {
        let normalized = PlaybackSubtitleDelayStore.clampedDelay(delaySeconds)
        player.currentVideoSubTitleDelay = Int((normalized * 1_000_000).rounded())
    }

    func stop() {
        didRequestStop = true
        isUserPaused = false
        reconnectWorkItem?.cancel()
        startupPlayRetryWorkItem?.cancel()
        unexpectedPauseRecoveryWorkItem?.cancel()
        audioTrackSelectionCheckWorkItem?.cancel()
        subtitleTrackSelectionCheckWorkItem?.cancel()
        player.stop()
    }

    private func scheduleStartupPlayRetries() {
        startupPlayRetryWorkItem?.cancel()
        startupPlayRetryWorkItem = nil
        startupPlayRetryCount = 0

        guard !didRequestStop, !isUserPaused, !didReachPlayback else { return }
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.startupPlayRetryWorkItem = nil
            guard
                !self.didRequestStop,
                !self.isUserPaused,
                !self.didReachPlayback,
                !self.player.isPlaying,
                self.errorMessage == nil,
                self.startupPlayRetryCount < 12
            else {
                return
            }

            self.startupPlayRetryCount += 1
            self.player.play()
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_state",
                details: [
                    "engine": "MobileVLCKit",
                    "state": "startupPlayRetry",
                    "attempt": "\(self.startupPlayRetryCount)",
                    "reason": "playbackNotStarted"
                ]
            )
            self.scheduleNextStartupPlayRetry()
        }
        startupPlayRetryWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: workItem)
    }

    private func scheduleNextStartupPlayRetry() {
        guard
            !didRequestStop,
            !isUserPaused,
            !didReachPlayback,
            !player.isPlaying,
            startupPlayRetryCount < 12
        else {
            return
        }
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.startupPlayRetryWorkItem = nil
            guard
                !self.didRequestStop,
                !self.isUserPaused,
                !self.didReachPlayback,
                !self.player.isPlaying,
                self.errorMessage == nil,
                self.startupPlayRetryCount < 12
            else {
                return
            }
            self.startupPlayRetryCount += 1
            self.player.play()
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_state",
                details: [
                    "engine": "MobileVLCKit",
                    "state": "startupPlayRetry",
                    "attempt": "\(self.startupPlayRetryCount)",
                    "reason": "playbackNotStarted"
                ]
            )
            self.scheduleNextStartupPlayRetry()
        }
        startupPlayRetryWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: workItem)
    }

    private func scheduleUnexpectedPauseRecovery() {
        guard
            unexpectedPauseRecoveryWorkItem == nil,
            !didRequestStop,
            !didFinishPlaybackNaturally,
            !isUserPaused,
            didReachPlayback || player.time.intValue > 500,
            hasAlternateTransport,
            errorMessage == nil
        else {
            return
        }

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.unexpectedPauseRecoveryWorkItem = nil
            guard
                !self.didRequestStop,
                !self.didFinishPlaybackNaturally,
                !self.isUserPaused,
                self.didReachPlayback || self.player.time.intValue > 500,
                self.hasAlternateTransport,
                self.errorMessage == nil,
                !self.player.isPlaying
            else {
                return
            }
            self.fail(reason: "unexpectedPause")
        }
        unexpectedPauseRecoveryWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: workItem)
    }

    func pauseForExternalHandoff() {
        isUserPaused = true
        reconnectWorkItem?.cancel()
        reconnectWorkItem = nil
        player.pause()
        syncState()
    }

    func runtimeState(orientationMode: PlayerOrientationMode) -> MediaPlaybackRuntimeState {
        let selectableAudioIDs = audioTracks.map(\.id).filter { $0 >= 0 }
        let selectableSubtitleIDs = subtitleTracks.map(\.id).filter { $0 >= 0 }
        let audioOrdinal = selectableAudioIDs.firstIndex(of: selectedAudioTrackID)
        let subtitlesDisabled = selectedSubtitleTrackID < 0
        return MediaPlaybackRuntimeState(
            normalizedPosition: position,
            positionSeconds: currentTimeSeconds,
            playbackRate: desiredPlaybackRate,
            audioTrackOrdinal: audioOrdinal,
            subtitleTrackOrdinal: subtitlesDisabled
                ? nil
                : selectableSubtitleIDs.firstIndex(of: selectedSubtitleTrackID),
            subtitlesDisabled: subtitlesDisabled,
            subtitleSelectionKnown: didApplyInitialSubtitleTrack || !lastSubtitleTrackIDs.isEmpty,
            orientationMode: orientationMode
        )
    }

    func failIfStillLoading() {
        guard !didReachPlayback, errorMessage == nil else { return }
        let state = Self.stateDescription(player.state)
        let reason = player.isPlaying ? "playbackClockTimeout" : "loadTimeout"
        let videoSize = player.videoSize
        let hasVideoOutput = player.hasVideoOut
        errorMessage = NSLocalizedString("player.load_timeout", comment: "")
        isBuffering = false
        player.stop()
        DiagnosticLogStore.shared.record(
            .error,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.player_failed",
            details: [
                "requestID": String(request.id.uuidString.prefix(8)),
                "title": request.title,
                "engine": "MobileVLCKit",
                "state": state,
                "reason": reason,
                "decoder": request.forcesSoftwareDecoding ? "software" : "automatic",
                "hasVideoOutput": hasVideoOutput ? "yes" : "no",
                "videoSize": "\(Int(videoSize.width))x\(Int(videoSize.height))",
                "playbackClockSeconds": lastObservedPlaybackSeconds.map {
                    String(format: "%.1f", $0)
                } ?? "-",
                "fallbackAvailable": hasAlternateTransport ? "yes" : "no",
                "reconnectAttempts": "\(reconnectAttempts)"
            ]
        )
    }

    func initialLoadGraceNanosecondsIfNeeded() -> UInt64 {
        guard !didReachPlayback, errorMessage == nil else { return 0 }
        // An elementary-stream notification is not a rendered frame for an
        // original file. Only HLS is allowed the longer segment-start grace.
        guard request.fileExtensionHint == "m3u8" else { return 0 }
        let state = Self.stateDescription(player.state).lowercased()
        let hasActiveInput = player.isPlaying
            || state.contains("elementarystreamadded")
        guard hasActiveInput else { return 0 }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.player_state",
            details: [
                "requestID": String(request.id.uuidString.prefix(8)),
                "title": request.title,
                "engine": "MobileVLCKit",
                "state": "initialLoadGrace",
                "observedState": state,
                "graceSeconds": "20"
            ]
        )
        return 20_000_000_000
    }

    func recoverIfStalled() {
        guard
            !didRequestStop,
            !didFinishPlaybackNaturally,
            !isUserPaused,
            player.state != .paused,
            errorMessage == nil
        else {
            return
        }
        // Jellyfin original playback is deliberately attempted first, but a
        // device-specific decoder or a large Matroska seek can stop after the
        // first frame. In that case the already-negotiated server fallback is
        // the safe recovery. Do not wait forever just because the URL is not
        // an HLS playlist.
        guard hasAlternateTransport,
              request.source == .jellyfin || request.source == .dsmFile else {
            return
        }
        let now = Date()
        if didReachPlayback,
           let lastPlaybackProgressAt,
           now.timeIntervalSince(lastPlaybackProgressAt) >= 1.5,
           !isBuffering {
            isBuffering = true
            recordBufferingTransition(isBuffering: true)
        }
        guard didReachPlayback else { return }
        if isReconnecting {
            guard let reconnectStartedAt,
                  Date().timeIntervalSince(reconnectStartedAt) >= reconnectTimeout else {
                return
            }
            isReconnecting = false
            self.reconnectStartedAt = nil
            if reconnectAttempts < maximumReconnectAttempts {
                scheduleReconnect(reason: "reconnectTimeout")
            } else {
                fail(reason: "reconnectLimit")
            }
            return
        }
        guard let lastPlaybackProgressAt,
              now.timeIntervalSince(lastPlaybackProgressAt) >= stallTimeout,
              isBuffering || !player.isPlaying else {
            return
        }
        fail(reason: request.fileExtensionHint == "m3u8"
            ? "alternateTransportPreferred"
            : "originalPlaybackStall")
    }

    func mediaPlayerStateChanged(_ notification: Notification) {
        if player.state == .esAdded {
            trackInventoryNeedsRefresh = true
        }
        pendingTimeStateSyncWorkItem?.cancel()
        pendingTimeStateSyncWorkItem = nil
        lastTimeStateSyncAt = Date()
        syncState()
    }

    func mediaPlayerTimeChanged(_ notification: Notification) {
        let elapsed = Date().timeIntervalSince(lastTimeStateSyncAt)
        if elapsed >= minimumTimeStateSyncInterval {
            pendingTimeStateSyncWorkItem?.cancel()
            pendingTimeStateSyncWorkItem = nil
            lastTimeStateSyncAt = Date()
            syncState()
            return
        }
        guard pendingTimeStateSyncWorkItem == nil else { return }
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingTimeStateSyncWorkItem = nil
            self.lastTimeStateSyncAt = Date()
            self.syncState()
        }
        pendingTimeStateSyncWorkItem = workItem
        DispatchQueue.main.asyncAfter(
            deadline: .now() + max(minimumTimeStateSyncInterval - elapsed, 0),
            execute: workItem
        )
    }

    private func syncState() {
        let isPlaying = player.isPlaying
        let isSeekable = player.isSeekable
        let rawPosition = Double(max(player.position, 0))
        let stateDescription = Self.stateDescription(player.state)
        let normalizedState = stateDescription.lowercased()
        if !isPlaying,
           didReachPlayback || player.time.intValue > 500 {
            scheduleUnexpectedPauseRecovery()
        } else if isPlaying {
            unexpectedPauseRecoveryWorkItem?.cancel()
            unexpectedPauseRecoveryWorkItem = nil
        }
        let inputIsReadyForInitialSeek = isPlaying
            || player.state == .esAdded
            || didReachPlayback
        if !didApplyInitialPosition,
           request.timelineOffsetSeconds == 0,
           isSeekable,
           inputIsReadyForInitialSeek,
           let resumePosition = pendingResumePosition ?? initialPosition,
           resumePosition > 0 {
            didApplyInitialPosition = true
            pendingResumePosition = nil
            suppressNextClockAdvanceForInitialSeek = true
            player.position = Float(resumePosition)
        }
        let reportsBuffering = normalizedState.contains("opening") || normalizedState.contains("buffering")
        if reportsBuffering,
           !didReachPlayback,
           !isUserPaused,
           !didRequestStop,
           !player.isPlaying,
           !didReissueStartupPlay {
            // Some authenticated Jellyfin Range responses enter VLC's
            // buffering state without retaining the initial play command.
            // Reissue it once during startup so the user does not have to
            // tap Play manually after an otherwise valid first response.
            didReissueStartupPlay = true
            player.play()
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_state",
                details: [
                    "engine": "MobileVLCKit",
                    "state": "startupPlayReissued",
                    "reason": "bufferingWithoutPlaying"
                ]
            )
        }
        applySubtitleStyleIfNeeded(isRendererReady: reportsBuffering || player.isPlaying)
        let rawCurrentSeconds = max(Double(player.time.intValue) / 1_000, 0)
        let rawDurationSeconds = max(Double(player.media?.length.intValue ?? 0) / 1_000, 0)
        let durationSeconds = request.totalDurationSeconds ?? rawDurationSeconds
        let currentSeconds = min(
            request.timelineOffsetSeconds + rawCurrentSeconds,
            durationSeconds > 0 ? durationSeconds : .greatestFiniteMagnitude
        )
        let position = durationSeconds > 0
            ? min(max(currentSeconds / durationSeconds, 0), 1)
            : rawPosition
        let currentTimeText = Self.timeText(seconds: currentSeconds)
        let durationText = durationSeconds > 0
            ? Self.timeText(seconds: durationSeconds)
            : "--:--"
        let videoSize = player.videoSize
        let hasVideoOutput = player.hasVideoOut
            && videoSize.width > 0
            && videoSize.height > 0
        let rawPlaybackClockAdvanced = lastObservedPlaybackSeconds.map {
            abs(currentSeconds - $0) >= 0.2
        } ?? false
        let playbackClockAdvanced: Bool
        if suppressNextClockAdvanceForInitialSeek {
            // A resume seek can move VLC's clock by several minutes before a
            // single frame is rendered. Do not count that jump as first-frame
            // evidence; wait for the next real playback tick.
            suppressNextClockAdvanceForInitialSeek = false
            playbackClockAdvanced = false
        } else {
            playbackClockAdvanced = rawPlaybackClockAdvanced
        }
        let now = Date()
        if playbackClockAdvanced {
            lastPlaybackProgressAt = now
            if isReconnecting {
                isReconnecting = false
                reconnectStartedAt = nil
            }
        }
        // hasVideoOut only means that VLC created a video output object. It is
        // not proof that a frame reached the screen. Requiring the media clock
        // to advance prevents a black iPad surface from being marked ready and
        // lets the bounded Jellyfin fallback run.
        let presentedMedia = request.isAudioOnly
            ? playbackClockAdvanced
            : hasVideoOutput && playbackClockAdvanced
        if presentedMedia, !didReachPlayback {
            didReachPlayback = true
            lastPlaybackProgressAt = now
        }
        let playbackClockRecentlyAdvanced = playbackClockAdvanced
            // MobileVLCKit can publish its media clock at roughly one-second
            // intervals for HLS even while decoded frames continue flowing.
            // Keep the grace window above that cadence so the UI and
            // diagnostics do not report a 250 ms "buffer" once per second.
            || lastPlaybackProgressAt.map { now.timeIntervalSince($0) < 1.5 } == true
        let isWaitingForSeekRecovery = pendingSeekStartedAt != nil && !playbackClockAdvanced
        let hasActionableBufferingState = request.fileExtensionHint == "m3u8"
        let isBuffering = reportsBuffering
            && (!didReachPlayback
                || (hasActionableBufferingState
                    && (isWaitingForSeekRecovery || !playbackClockRecentlyAdvanced)))
        if player.isPlaying, !didApplyPlaybackRate {
            didApplyPlaybackRate = true
            player.rate = desiredPlaybackRate
        }
        if didReachPlayback, !didRecordFirstFrame {
            didRecordFirstFrame = true
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_ready",
                details: MediaPlaybackProbe.baseDetails(for: request).merging([
                    "engine": "MobileVLCKit",
                    "readySignal": request.isAudioOnly
                        ? "playbackClock"
                        : "videoOutput+playbackClock",
                    "tapToFirstFrameMs": Self.elapsedMilliseconds(since: request.requestedAt)
                ]) { current, _ in current }
            )
        }
        recordBufferingTransition(isBuffering: isBuffering)
        recordSeekRecoveryIfNeeded(currentSeconds: currentSeconds, isBuffering: isBuffering)
        lastObservedPlaybackSeconds = currentSeconds
        if currentSeconds > highestPlaybackSeconds + 0.2 {
            highestPlaybackSeconds = currentSeconds
            if reconnectAttempts > 0,
               currentSeconds >= reconnectRecoveryBaselineSeconds + 10 {
                reconnectAttempts = 0
                reconnectRecoveryBaselineSeconds = currentSeconds
            }
        }
        if isPlaying {
            request.playbackTracker?.started(positionSeconds: currentSeconds)
        }
        request.playbackTracker?.progressed(
            positionSeconds: currentSeconds,
            isPaused: !isPlaying
        )
        let stateErrorMessage = player.state == .error
            ? NSLocalizedString("player.compatibility_failed", comment: "")
            : nil
        refreshTrackInventoryIfNeeded()
        applyInitialTrackSelectionIfNeeded(
            audioIndexes: lastAudioTrackIDs,
            subtitleIndexes: lastSubtitleTrackIDs
        )
        let actualSubtitleTrackID = player.currentVideoSubTitleIndex
        let actualAudioTrackID = player.currentAudioTrackIndex
        let selectedSubtitleTrackID = reconciledTrackSelectionID(
            actualID: actualSubtitleTrackID,
            kind: .subtitle
        )
        let selectedAudioTrackID = reconciledTrackSelectionID(
            actualID: actualAudioTrackID,
            kind: .audio
        )
        let furthestPlaybackSeconds = max(currentSeconds, highestPlaybackSeconds)
        let naturalEndToleranceSeconds = min(max(durationSeconds * 0.01, 3), 10)
        let reachedNaturalEnd = durationSeconds > 0
            && furthestPlaybackSeconds >= max(
                durationSeconds - naturalEndToleranceSeconds,
                0
            )
        // A finite input can report `ended` when its current HTTP window is
        // exhausted. It is only a natural completion when the duration is
        // unknown; known-duration media must still pass the near-end check
        // above or recovery would be suppressed at a mid-stream EOF.
        let finiteInputEnded = player.state == .ended
            && request.fileExtensionHint != "m3u8"
            && durationSeconds <= 0
        let completedNaturally = reachedNaturalEnd || finiteInputEnded
        if completedNaturally
            && (player.state == .ended || player.state == .stopped) {
            didFinishPlaybackNaturally = true
        }
        let endedPrematurely = player.state == .ended
            && !completedNaturally
            && didRecordStart
            && didReachPlayback
            && !didRequestStop
            && !isUserPaused
            && errorMessage == nil
        if endedPrematurely {
            if hasAlternateTransport {
                fail(reason: "prematureEnd")
            } else if !isReconnecting,
                      reconnectAttempts < maximumReconnectAttempts,
                      reconnectWorkItem == nil {
                scheduleReconnect(reason: "prematureEnd")
            }
        }
        let previousState = lastStateDescription.lowercased()
        let inputEndedBeforeFirstFrame = (player.state == .ended || player.state == .stopped)
            && !didReachPlayback
            && didRecordStart
            && !didRequestStop
            && !isUserPaused
            && errorMessage == nil
            && (!lastAudioTrackIDs.isEmpty
                || previousState.contains("playing")
                || previousState.contains("elementarystreamadded")
                || previousState.contains("opening")
                || previousState.contains("buffering"))
        if inputEndedBeforeFirstFrame {
            if hasAlternateTransport {
                fail(reason: "prematureEndBeforeFirstFrame")
            } else if !isReconnecting,
                      reconnectAttempts < maximumReconnectAttempts,
                      reconnectWorkItem == nil {
                scheduleReconnect(reason: "prematureEndBeforeFirstFrame")
            }
        }
        let stoppedUnexpectedly = player.state == .stopped && !didFinishPlaybackNaturally
        if stoppedUnexpectedly,
           didRecordStart,
           didReachPlayback,
           !didRequestStop,
           errorMessage == nil,
           !isReconnecting {
            if hasAlternateTransport {
                fail(reason: "unexpectedStop")
            } else if reconnectAttempts < maximumReconnectAttempts,
                      reconnectWorkItem == nil {
                scheduleReconnect(reason: "unexpectedStop")
            }
        }

        if stateDescription != lastStateDescription {
            lastStateDescription = stateDescription
            DiagnosticLogStore.shared.record(
                player.state == .error ? .error : .info,
                categoryKey: "diagnostics.category.media",
                messageKey: player.state == .error
                    ? "diagnostics.media.player_failed"
                    : "diagnostics.media.player_state",
                details: [
                    "engine": "MobileVLCKit",
                    "state": stateDescription,
                    "seekable": isSeekable ? "yes" : "no"
                ]
            )
        }

        if self.isPlaying != isPlaying { self.isPlaying = isPlaying }
        let isMuted = player.audio?.isMuted ?? false
        if self.isMuted != isMuted { self.isMuted = isMuted }
        if abs(self.position - position) >= 0.0001 { self.position = position }
        if self.isSeekable != isSeekable { self.isSeekable = isSeekable }
        if let stateErrorMessage {
            if self.errorMessage != stateErrorMessage { self.errorMessage = stateErrorMessage }
        }
        if subtitleTracks != cachedSubtitleTracks {
            subtitleTracks = cachedSubtitleTracks
        }
        if self.selectedSubtitleTrackID != selectedSubtitleTrackID {
            self.selectedSubtitleTrackID = selectedSubtitleTrackID
        }
        if audioTracks != cachedAudioTracks {
            audioTracks = cachedAudioTracks
        }
        if self.selectedAudioTrackID != selectedAudioTrackID {
            self.selectedAudioTrackID = selectedAudioTrackID
        }
        if self.isBuffering != isBuffering { self.isBuffering = isBuffering }
        if hasStartedPlayback != didReachPlayback { hasStartedPlayback = didReachPlayback }
        if self.currentTimeText != currentTimeText { self.currentTimeText = currentTimeText }
        if abs(self.currentTimeSeconds - currentSeconds) >= 0.05 {
            self.currentTimeSeconds = currentSeconds
        }
        if self.durationText != durationText { self.durationText = durationText }
        if abs(self.durationSeconds - durationSeconds) >= 0.05 {
            self.durationSeconds = durationSeconds
        }
        let currentRate = player.rate
        if playbackRate != currentRate { playbackRate = currentRate }
    }

    private static func timeText(seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "--:--" }
        let totalSeconds = Int(seconds.rounded(.down))
        let hours = totalSeconds / 3_600
        let minutes = totalSeconds % 3_600 / 60
        let remainingSeconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
        }
        return String(format: "%02d:%02d", minutes, remainingSeconds)
    }

    private func applyInitialTrackSelectionIfNeeded(
        audioIndexes: [Int32],
        subtitleIndexes: [Int32]
    ) {
        let selectableAudioIndexes = audioIndexes.filter { $0 >= 0 }
        if !didApplyInitialAudioTrack {
            if let desiredAudioTrackID,
               selectableAudioIndexes.contains(desiredAudioTrackID) {
                didApplyInitialAudioTrack = true
                player.currentAudioTrackIndex = desiredAudioTrackID
            } else if let preferredAudioTrackOrdinal,
                      selectableAudioIndexes.indices.contains(preferredAudioTrackOrdinal) {
                didApplyInitialAudioTrack = true
                player.currentAudioTrackIndex = selectableAudioIndexes[preferredAudioTrackOrdinal]
            }
        }

        guard !didApplyInitialSubtitleTrack else { return }
        if let desiredSubtitleTrackID {
            guard desiredSubtitleTrackID < 0 || subtitleIndexes.contains(desiredSubtitleTrackID) else {
                return
            }
            didApplyInitialSubtitleTrack = true
            player.currentVideoSubTitleIndex = desiredSubtitleTrackID
            return
        }
        if prefersSubtitlesDisabled {
            didApplyInitialSubtitleTrack = true
            player.currentVideoSubTitleIndex = -1
            return
        }
        guard externalSubtitleURL == nil,
              let preferredSubtitleTrackOrdinal else {
            return
        }
        let selectableSubtitleIndexes = subtitleIndexes.filter { $0 >= 0 }
        guard selectableSubtitleIndexes.indices.contains(preferredSubtitleTrackOrdinal) else {
            return
        }
        didApplyInitialSubtitleTrack = true
        player.currentVideoSubTitleIndex = selectableSubtitleIndexes[preferredSubtitleTrackOrdinal]
    }

    private func resetTrackInventoryRefreshWindow() {
        trackInventoryNeedsRefresh = true
        trackInventoryRefreshDeadline = Date().addingTimeInterval(8)
        lastTrackInventoryRefreshAt = nil
    }

    private func refreshTrackInventoryIfNeeded() {
        let now = Date()
        let isWithinStartupWindow = now < trackInventoryRefreshDeadline
        let startupRetryIsDue = isWithinStartupWindow
            && (lastTrackInventoryRefreshAt.map { now.timeIntervalSince($0) >= 0.75 } ?? true)
        guard trackInventoryNeedsRefresh || startupRetryIsDue else { return }
        trackInventoryNeedsRefresh = false
        lastTrackInventoryRefreshAt = now

        let subtitleNames = player.videoSubTitlesNames.compactMap { $0 as? String }
        let subtitleIndexes = player.videoSubTitlesIndexes.compactMap(Self.subtitleTrackID)
        let selectableSubtitleIndexes = subtitleIndexes.filter { $0 >= 0 }
        let subtitleDisplayNames = trackDisplayNames(
            rawNames: subtitleNames,
            allIndexes: subtitleIndexes,
            selectableIndexes: selectableSubtitleIndexes,
            sourceTracks: request.sourceSubtitleTracks,
            fallbackPrefix: NSLocalizedString("player.subtitles", comment: "")
        )
        let subtitleTracks = [VLCSubtitleTrack(
            id: -1,
            name: NSLocalizedString("player.subtitles.off", comment: "")
        )] + selectableSubtitleIndexes.enumerated().map { ordinal, id in
            VLCSubtitleTrack(id: id, name: subtitleDisplayNames[ordinal])
        }

        let audioNames = player.audioTrackNames.compactMap { $0 as? String }
        let audioIndexes = player.audioTrackIndexes.compactMap(Self.subtitleTrackID)
        let selectableAudioIndexes = audioIndexes.filter { $0 >= 0 }
        let audioDisplayNames = trackDisplayNames(
            rawNames: audioNames,
            allIndexes: audioIndexes,
            selectableIndexes: selectableAudioIndexes,
            sourceTracks: request.sourceAudioTracks,
            fallbackPrefix: NSLocalizedString("player.audio_tracks", comment: "")
        )
        let audioTracks = selectableAudioIndexes.enumerated().map { ordinal, id in
            VLCAudioTrack(id: id, name: audioDisplayNames[ordinal])
        }

        cachedSubtitleTracks = subtitleTracks
        cachedAudioTracks = audioTracks
        if didReachPlayback, !audioIndexes.isEmpty {
            trackInventoryRefreshDeadline = .distantPast
        }
        if subtitleIndexes != lastSubtitleTrackIDs {
            lastSubtitleTrackIDs = subtitleIndexes
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.subtitle_tracks",
                details: [
                    "count": "\(subtitleIndexes.filter { $0 >= 0 }.count)",
                    "selected": "\(player.currentVideoSubTitleIndex)"
                ]
            )
        }
        if audioIndexes != lastAudioTrackIDs {
            lastAudioTrackIDs = audioIndexes
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.audio_tracks",
                details: [
                    "count": "\(selectableAudioIndexes.count)",
                    "selected": "\(player.currentAudioTrackIndex)"
                ]
            )
        }
    }

    private func trackDisplayNames(
        rawNames: [String],
        allIndexes: [Int32],
        selectableIndexes: [Int32],
        sourceTracks: [MediaPlaybackSourceTrack],
        fallbackPrefix: String
    ) -> [String] {
        let indexedNames = Dictionary(
            uniqueKeysWithValues: zip(allIndexes, rawNames).map { ($0.0, $0.1) }
        )
        return selectableIndexes.enumerated().map { ordinal, id in
            if sourceTracks.indices.contains(ordinal) {
                return sourceTracks[ordinal].name
            }
            if let indexedName = indexedNames[id], !indexedName.isEmpty {
                return indexedName
            }
            return "\(fallbackPrefix) \(ordinal + 1)"
        }
    }

    private func reconciledTrackSelectionID(
        actualID: Int32,
        kind: VLCTrackSelectionKind
    ) -> Int32 {
        let pendingSelection = kind == .audio
            ? pendingAudioTrackSelection
            : pendingSubtitleTrackSelection
        guard let pendingSelection else { return actualID }
        if actualID == pendingSelection.targetID {
            finishTrackSelection(pendingSelection, kind: kind, didConfirm: true)
            return actualID
        }
        if Date().timeIntervalSince(pendingSelection.startedAt) >= 4 {
            finishTrackSelection(pendingSelection, kind: kind, didConfirm: false)
            return actualID
        }
        return pendingSelection.targetID
    }

    private func recordTrackSelectionRequested(
        _ selection: PendingVLCTrackSelection,
        kind: VLCTrackSelectionKind
    ) {
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.track_switch_requested",
            details: [
                "requestID": String(request.id.uuidString.prefix(8)),
                "title": request.title,
                "engine": "MobileVLCKit",
                "kind": kind.rawValue,
                "from": "\(selection.previousID)",
                "target": "\(selection.targetID)"
            ]
        )
    }

    private func scheduleTrackSelectionCheck(kind: VLCTrackSelectionKind) {
        let pendingSelection = kind == .audio
            ? pendingAudioTrackSelection
            : pendingSubtitleTrackSelection
        guard pendingSelection != nil else { return }

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if kind == .audio {
                self.audioTrackSelectionCheckWorkItem = nil
            } else {
                self.subtitleTrackSelectionCheckWorkItem = nil
            }
            let actualID = kind == .audio
                ? self.player.currentAudioTrackIndex
                : self.player.currentVideoSubTitleIndex
            let selectedID = self.reconciledTrackSelectionID(actualID: actualID, kind: kind)
            if kind == .audio {
                self.selectedAudioTrackID = selectedID
                if self.pendingAudioTrackSelection != nil {
                    self.scheduleTrackSelectionCheck(kind: kind)
                }
            } else {
                self.selectedSubtitleTrackID = selectedID
                if self.pendingSubtitleTrackSelection != nil {
                    self.scheduleTrackSelectionCheck(kind: kind)
                }
            }
        }
        if kind == .audio {
            audioTrackSelectionCheckWorkItem?.cancel()
            audioTrackSelectionCheckWorkItem = workItem
        } else {
            subtitleTrackSelectionCheckWorkItem?.cancel()
            subtitleTrackSelectionCheckWorkItem = workItem
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: workItem)
    }

    private func finishTrackSelection(
        _ selection: PendingVLCTrackSelection,
        kind: VLCTrackSelectionKind,
        didConfirm: Bool
    ) {
        if kind == .audio {
            pendingAudioTrackSelection = nil
            audioTrackSelectionCheckWorkItem?.cancel()
            audioTrackSelectionCheckWorkItem = nil
        } else {
            pendingSubtitleTrackSelection = nil
            subtitleTrackSelectionCheckWorkItem?.cancel()
            subtitleTrackSelectionCheckWorkItem = nil
        }
        DiagnosticLogStore.shared.record(
            didConfirm ? .info : .warning,
            categoryKey: "diagnostics.category.media",
            messageKey: didConfirm
                ? "diagnostics.media.track_switch_confirmed"
                : "diagnostics.media.track_switch_timeout",
            details: [
                "requestID": String(request.id.uuidString.prefix(8)),
                "title": request.title,
                "engine": "MobileVLCKit",
                "kind": kind.rawValue,
                "target": "\(selection.targetID)",
                "selectionMs": Self.elapsedMilliseconds(since: selection.startedAt)
            ]
        )
    }

    private func scheduleReconnect(reason: String) {
        guard
            reconnectWorkItem == nil,
            !isReconnecting,
            !isUserPaused,
            !didRequestStop
        else {
            return
        }
        reconnectAttempts += 1
        let resumePosition = max(Double(player.position), 0)
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.reconnectWorkItem = nil
            guard !self.didRequestStop, !self.isUserPaused else { return }
            self.isReconnecting = true
            self.reconnectStartedAt = Date()
            self.reconnectRecoveryBaselineSeconds = self.highestPlaybackSeconds
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.player_state",
                details: [
                    "engine": "MobileVLCKit",
                    "state": "reconnecting",
                    "attempt": "\(self.reconnectAttempts)",
                    "reason": reason
                ]
            )
            self.pendingResumePosition = resumePosition
            if self.desiredAudioTrackID == nil, self.player.currentAudioTrackIndex >= 0 {
                self.desiredAudioTrackID = self.player.currentAudioTrackIndex
            }
            if self.desiredSubtitleTrackID == nil {
                self.desiredSubtitleTrackID = self.player.currentVideoSubTitleIndex
            }
            self.desiredPlaybackRate = self.player.rate
            self.lastPlaybackProgressAt = Date()
            self.lastObservedPlaybackSeconds = nil
            self.didApplyInitialPosition = false
            self.didApplyInitialAudioTrack = false
            self.didApplyInitialSubtitleTrack = false
            self.didApplyPlaybackRate = false
            self.didAddExternalSubtitle = false
            self.pendingAudioTrackSelection = nil
            self.pendingSubtitleTrackSelection = nil
            self.audioTrackSelectionCheckWorkItem?.cancel()
            self.subtitleTrackSelectionCheckWorkItem?.cancel()
            self.audioTrackSelectionCheckWorkItem = nil
            self.subtitleTrackSelectionCheckWorkItem = nil
            self.resetTrackInventoryRefreshWindow()
            self.player.stop()
            self.player.media = self.makeMedia()
            self.player.play()
        }
        reconnectWorkItem = workItem
        let delay = min(Double(reconnectAttempts), 3) * 0.75
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func fail(reason: String) {
        guard errorMessage == nil else { return }
        errorMessage = NSLocalizedString("player.compatibility_failed", comment: "")
        isBuffering = false
        player.stop()
        DiagnosticLogStore.shared.record(
            .error,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.player_failed",
            details: [
                "requestID": String(request.id.uuidString.prefix(8)),
                "title": request.title,
                "engine": "MobileVLCKit",
                "reason": reason,
                "reconnectAttempts": "\(reconnectAttempts)",
                "decoder": request.forcesSoftwareDecoding ? "software" : "automatic"
            ]
        )
    }

    private func cancelPendingReconnectForUserSeek() {
        reconnectWorkItem?.cancel()
        reconnectWorkItem = nil
        isReconnecting = false
        reconnectStartedAt = nil
        pendingResumePosition = nil
        lastObservedPlaybackSeconds = nil
        lastPlaybackProgressAt = Date()
    }

    private func beginSeekMeasurement(targetSeconds: Double?) {
        pendingSeekStartedAt = Date()
        pendingSeekOriginSeconds = max(Double(player.time.intValue) / 1_000, 0)
        pendingSeekTargetSeconds = targetSeconds
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.seek_requested",
            details: [
                "engine": "MobileVLCKit",
                "fromSeconds": String(format: "%.1f", pendingSeekOriginSeconds ?? 0),
                "targetSeconds": targetSeconds.map { String(format: "%.1f", $0) } ?? "-"
            ]
        )
    }

    private func recordSeekRecoveryIfNeeded(currentSeconds: Double, isBuffering: Bool) {
        guard
            let pendingSeekStartedAt,
            let pendingSeekOriginSeconds,
            !isBuffering,
            player.isPlaying
        else {
            return
        }
        let reachedRequestedRegion = pendingSeekTargetSeconds.map {
            abs(currentSeconds - $0) <= 1.5
        } ?? (abs(currentSeconds - pendingSeekOriginSeconds) >= 0.2)
        guard reachedRequestedRegion else { return }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.seek_ready",
            details: [
                "engine": "MobileVLCKit",
                "recoveryMs": Self.elapsedMilliseconds(since: pendingSeekStartedAt),
                "fromSeconds": String(format: "%.1f", pendingSeekOriginSeconds),
                "targetSeconds": pendingSeekTargetSeconds.map { String(format: "%.1f", $0) } ?? "-",
                "actualSeconds": String(format: "%.1f", currentSeconds)
            ]
        )
        self.pendingSeekStartedAt = nil
        self.pendingSeekOriginSeconds = nil
        self.pendingSeekTargetSeconds = nil
    }

    private func recordBufferingTransition(isBuffering: Bool) {
        guard isBuffering != lastBufferingState else { return }
        lastBufferingState = isBuffering
        if isBuffering {
            if didReachPlayback { bufferingStartedAt = Date() }
            return
        }
        guard let bufferingStartedAt else { return }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.buffer_recovered",
            details: [
                "engine": "MobileVLCKit",
                "bufferingMs": Self.elapsedMilliseconds(since: bufferingStartedAt)
            ]
        )
        self.bufferingStartedAt = nil
    }

    private static func elapsedMilliseconds(since date: Date) -> String {
        String(Int(max(Date().timeIntervalSince(date), 0) * 1_000))
    }

    private var hasAlternateTransport: Bool {
        request.compatibilityFallbackResource != nil
            || request.compatibilityFallbackResourceLoader != nil
            || request.compatibilityFallbackRequestLoader != nil
    }

    private var maximumReconnectAttempts: Int {
        request.source == .directURL ? 2 : 1
    }

    private var stallTimeout: TimeInterval {
        let isPrivateHost = request.isPrivateNetworkRoute
            ?? NetworkHostClassifier.isPrivate(request.networkOriginURL.host)
        switch request.source {
        case .emby, .plex:
            return isPrivateHost ? 18 : 30
        case .jellyfin:
            if request.fileExtensionHint == "m3u8", hasAlternateTransport {
                return isPrivateHost ? 12 : 10
            }
            // Keep original-stream grace aligned with the proven DSM route.
            // This is a transport policy, not a title-specific tuning knob.
            return isPrivateHost ? 18 : 30
        case .dsmFile:
            return isPrivateHost ? 18 : 30
        case .directURL:
            return 20
        }
    }

    private func applySubtitleStyleIfNeeded(isRendererReady: Bool) {
        guard isRendererReady, !didApplySubtitleStyle else { return }
        let selector = NSSelectorFromString("setTextRendererFontSize:")
        guard player.responds(to: selector) else { return }
        didApplySubtitleStyle = true
        _ = player.perform(selector, with: NSNumber(value: 18))
    }

    private func addExternalSubtitleIfNeeded() {
        guard !didAddExternalSubtitle, let externalSubtitleURL else { return }
        didAddExternalSubtitle = true
        subtitleTrackIDsBeforeExternalAdd = Set(
            player.videoSubTitlesIndexes.compactMap(Self.subtitleTrackID)
        )
        let result = player.addPlaybackSlave(
            externalSubtitleURL,
            type: .subtitle,
            enforce: true
        )
        DiagnosticLogStore.shared.record(
            result == 0 ? .info : .warning,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.external_subtitle",
                details: ["result": "\(result)"]
        )
        if result == 0 {
            selectNewExternalSubtitleTrack(after: 0.35, remainingAttempts: 12)
        }
    }

    private func selectNewExternalSubtitleTrack(
        after delay: TimeInterval,
        remainingAttempts: Int
    ) {
        externalSubtitleSelectionWorkItem?.cancel()
        guard remainingAttempts > 0 else { return }
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, !self.didRequestStop else { return }
            let indexes = self.player.videoSubTitlesIndexes
                .compactMap(Self.subtitleTrackID)
                .filter { $0 >= 0 }
            let names = self.player.videoSubTitlesNames.compactMap { $0 as? String }
            let externalFilename = self.externalSubtitleURL?.lastPathComponent.lowercased() ?? ""
            let newIndexes = indexes.filter {
                !self.subtitleTrackIDsBeforeExternalAdd.contains($0)
            }
            var namedExternalIndex: Int32?
            for (ordinal, index) in indexes.enumerated() {
                if names.indices.contains(ordinal) {
                    let name = names[ordinal].lowercased()
                    if (!externalFilename.isEmpty && name.contains(externalFilename))
                        || name.contains("jellyfin.utf8")
                        || name.contains("nastart") {
                        namedExternalIndex = index
                    }
                }
            }
            let onlyTrackIsNew = self.subtitleTrackIDsBeforeExternalAdd.isEmpty
                && indexes.count == 1
            if let externalTrackID = namedExternalIndex
                ?? (onlyTrackIsNew ? indexes.first : newIndexes.last) {
                // When the media stream has not exposed its embedded subtitle
                // IDs before addPlaybackSlave, a transient inventory can make
                // every track look new. Do not select the last embedded track
                // until VLC identifies the added file by name, or until there
                // was a pre-existing inventory to compare against.
                guard !self.subtitleTrackIDsBeforeExternalAdd.isEmpty
                    || namedExternalIndex != nil
                    || onlyTrackIsNew else {
                    self.selectNewExternalSubtitleTrack(
                        after: 0.35,
                        remainingAttempts: remainingAttempts - 1
                    )
                    return
                }
                self.didApplyInitialSubtitleTrack = true
                self.desiredSubtitleTrackID = externalTrackID
                self.selectedSubtitleTrackID = externalTrackID
                self.player.currentVideoSubTitleIndex = externalTrackID
                DiagnosticLogStore.shared.record(
                    .info,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.external_subtitle",
                    details: [
                        "operation": "selectAddedTrack",
                        "trackID": "\(externalTrackID)",
                        "trackCount": "\(indexes.count)"
                    ]
                )
                self.syncState()
                return
            }
            self.selectNewExternalSubtitleTrack(
                after: 0.35,
                remainingAttempts: remainingAttempts - 1
            )
        }
        externalSubtitleSelectionWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private static func subtitleTrackID(_ value: Any) -> Int32? {
        if let number = value as? NSNumber { return number.int32Value }
        if let value = value as? Int32 { return value }
        if let value = value as? Int { return Int32(clamping: value) }
        if let value = value as? String, let parsed = Int32(value) { return parsed }
        return nil
    }

    private static func stateDescription(_ state: VLCMediaPlayerState) -> String {
        switch state {
        case .stopped: return "stopped"
        case .opening: return "opening"
        case .buffering: return "buffering"
        case .ended: return "ended"
        case .error: return "error"
        case .playing: return "playing"
        case .paused: return "paused"
        case .esAdded: return "elementaryStreamAdded"
        @unknown default: return "unknown(\(state.rawValue))"
        }
    }

    deinit {
        pendingJumpWorkItem?.cancel()
        pendingTimeStateSyncWorkItem?.cancel()
        reconnectWorkItem?.cancel()
        externalSubtitleSelectionWorkItem?.cancel()
        player.stop()
    }
}

#endif

private struct VLCPlayerTrackOption: Identifiable {
    let id: Int32
    let name: String
}

private enum VLCPlayerPanel: String, Identifiable {
    case settings
    case audio
    case subtitles
    case quality
    case chapters
    case episodes
    case intro
    case credits

    var id: String { rawValue }
}

private enum VideoGestureHUD: Equatable {
    case brightness(Double)
    case volume(Double)
    case pictureMode(VideoPictureMode)
    case playbackState(isPlaying: Bool)
}

private struct PlaybackTopControlsHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct PlaybackBottomControlsHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

@MainActor
private final class PlaybackSystemVolumeController: ObservableObject {
    weak var volumeView: MPVolumeView?
    weak var volumeSlider: UISlider?

    var currentSystemVolume: Double {
        let value = Double(AVAudioSession.sharedInstance().outputVolume)
        return value.isFinite ? min(max(value, 0), 1) : 0.5
    }

    func applyVolume(_ normalized: Double) {
        let clamped = Float(min(max(normalized.isFinite ? normalized : 0, 0), 1))
        if volumeSlider == nil, let volumeView {
            volumeSlider = volumeView.subviews.compactMap { $0 as? UISlider }.first
        }
        guard let slider = volumeSlider else { return }
        slider.setValue(clamped, animated: false)
        slider.sendActions(for: .touchUpInside)
    }
}

private struct PlaybackSystemVolumeBridge: UIViewRepresentable {
    let controller: PlaybackSystemVolumeController

    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        view.alpha = 0.01
        view.isUserInteractionEnabled = false
        attachSlider(in: view)
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {
        attachSlider(in: uiView)
    }

    private func attachSlider(in volumeView: MPVolumeView) {
        controller.volumeView = volumeView
        if let slider = volumeView.subviews.compactMap({ $0 as? UISlider }).first {
            controller.volumeSlider = slider
        }
    }
}

private struct CJKSubtitleCue: Sendable {
    let start: Double
    let end: Double
    let text: String
}

/// Only share an in-flight, explicitly token-scoped Jellyfin extraction. Full
/// URLs remain the key; different credentials never share work or a global cache.
private actor CJKSubtitlePendingLoads {
    static let shared = CJKSubtitlePendingLoads()
    private struct Pending {
        let id: UUID
        let task: Task<[CJKSubtitleCue], Never>
        var waiters: Set<UUID>
    }
    private var pending: [URL: Pending] = [:]

    func load(_ url: URL, loader: @escaping @Sendable () async -> [CJKSubtitleCue]) async -> [CJKSubtitleCue] {
        guard !Task.isCancelled else { return [] }
        let waiter = UUID()
        var entry = pending[url] ?? Pending(id: UUID(), task: Task { await loader() }, waiters: [])
        entry.waiters.insert(waiter)
        pending[url] = entry
        let id = entry.id, task = entry.task
        return await withTaskCancellationHandler {
            let cues = await task.value
            release(url, id: id, waiter: waiter, cancelled: false)
            return Task.isCancelled ? [] : cues
        } onCancel: {
            Task { await self.release(url, id: id, waiter: waiter, cancelled: true) }
        }
    }

    private func release(_ url: URL, id: UUID, waiter: UUID, cancelled: Bool) {
        guard var entry = pending[url], entry.id == id else { return }
        entry.waiters.remove(waiter)
        if entry.waiters.isEmpty {
            pending.removeValue(forKey: url)
            if cancelled { entry.task.cancel() }
        } else { pending[url] = entry }
    }
}

final class CJKSubtitleOverlayModel: ObservableObject {
    static func resolvedURL(requestURL: URL?, requestDisabled: Bool,
                            usesCommittedSelection: Bool, state: MediaPlaybackRuntimeState) -> URL? {
        if usesCommittedSelection, state.subtitleSelectionKnown {
            return state.subtitlesDisabled ? nil : state.activeExternalSubtitleURL
        }
        return requestDisabled ? nil : requestURL
    }
    @Published private(set) var text: String?
    @Published private(set) var isEnabled = false
    private var cues: [CJKSubtitleCue] = []
    private var loadTask: Task<Void, Never>?
    private var subtitleURL: URL?
    private var currentTime = 0.0
    private var delaySeconds = 0.0
    private var cueCache: [URL: [CJKSubtitleCue]] = [:]
    private var cachedURLs: [URL] = []

    deinit {
        loadTask?.cancel()
    }

    func setURL(_ url: URL?) {
        guard subtitleURL != url else { return }
        subtitleURL = url
        isEnabled = url != nil
        text = nil
        cues = []
        loadTask?.cancel()
        guard let url else { return }
        if let cached = cueCache[url] {
            cues = cached
            applyCurrentTime()
            return
        }
        loadTask = Task { @MainActor [weak self] in
            let loadedCues = await Self.loadCues(from: url)
            guard !Task.isCancelled, let self, subtitleURL == url else { return }
            if !loadedCues.isEmpty {
                cueCache[url] = loadedCues
                cachedURLs.append(url)
                if cachedURLs.count > 4 { cueCache.removeValue(forKey: cachedURLs.removeFirst()) }
            } else {
                // Permit an explicit retry after a transient request failure.
                subtitleURL = nil
            }
            cues = loadedCues
            applyCurrentTime()
            DiagnosticLogStore.shared.record(loadedCues.isEmpty ? .warning : .info,
                categoryKey: "diagnostics.category.media", messageKey: "diagnostics.playback.subtitle_overlay_loaded",
                details: ["cueCount": String(loadedCues.count), "currentSeconds": String(currentTime),
                          "localFile": String(url.isFileURL), "visible": String(text != nil)])
        }
    }

    func update(time: Double) {
        currentTime = time
        applyCurrentTime()
    }

    func setDelay(_ delay: Double) {
        let normalized = PlaybackSubtitleDelayStore.clampedDelay(delay)
        guard delaySeconds != normalized else { return }
        delaySeconds = normalized
        applyCurrentTime()
    }

    private func applyCurrentTime() {
        guard !cues.isEmpty, currentTime.isFinite else {
            text = nil
            return
        }
        let effectiveTime = currentTime - delaySeconds
        text = cues.first(where: { effectiveTime >= $0.start && effectiveTime < $0.end })?.text
    }

    private static func loadCues(from url: URL) async -> [CJKSubtitleCue] {
        let tokenScoped = ["http", "https"].contains(url.scheme?.lowercased() ?? "")
            && URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .contains(where: { $0.name == "api_key" && $0.value?.isEmpty == false }) == true
        if tokenScoped {
            return await CJKSubtitlePendingLoads.shared.load(url) { await loadUnsharedCues(from: url) }
        }
        return await loadUnsharedCues(from: url)
    }

    private static func loadUnsharedCues(from url: URL) async -> [CJKSubtitleCue] {
        let task = Task.detached(priority: .userInitiated) { () -> [CJKSubtitleCue] in
            do {
                let data: Data
                if url.isFileURL { data = try Data(contentsOf: url) }
                else {
                    let (body, response) = try await URLSession.shared.data(from: url)
                    guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else { return [] }
                    data = body
                }
                guard let value = decode(data) else { return [] }
                return parse(value)
            } catch { return [] }
        }
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private static func decode(_ data: Data) -> String? {
        if data.starts(with: [0xFF, 0xFE]) {
            return String(data: data.dropFirst(2), encoding: .utf16LittleEndian)
        }
        if data.starts(with: [0xFE, 0xFF]) {
            return String(data: data.dropFirst(2), encoding: .utf16BigEndian)
        }
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            return String(data: data.dropFirst(3), encoding: .utf8)
        }
        return String(data: data, encoding: .utf8)
    }

    static func normalizedImportedText(_ data: Data, webVTT: Bool) -> Data? {
        guard let value = decode(data),
              !webVTT || value.hasPrefix("WEBVTT"),
              !parse(value).isEmpty else { return nil }
        return Data(value.utf8)
    }

    private static func parse(_ value: String) -> [CJKSubtitleCue] {
        value
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n\n")
            .compactMap { block in
                let lines = block.components(separatedBy: "\n")
                guard let timeIndex = lines.firstIndex(where: { $0.contains("-->") }) else {
                    return nil
                }
                let times = lines[timeIndex].components(separatedBy: "-->")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                guard times.count == 2,
                      let start = timestamp(times[0]),
                      let endToken = times[1].split(whereSeparator: \.isWhitespace).first,
                      let end = timestamp(String(endToken)), end > start else { return nil }
                let text = lines.dropFirst(timeIndex + 1)
                    .joined(separator: "\n")
                    .replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
                    .replacingOccurrences(of: #"\{\\[^}]+\}"#, with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                return CJKSubtitleCue(start: start, end: end, text: text)
            }
            .sorted { $0.start < $1.start }
    }

    private static func timestamp(_ value: String) -> Double? {
        let parts = value.replacingOccurrences(of: ",", with: ".").split(separator: ":", omittingEmptySubsequences: false)
        guard (2...3).contains(parts.count),
              let minutes = Double(parts[parts.count - 2]), (0..<60).contains(minutes),
              let seconds = Double(parts[parts.count - 1]), (0..<60).contains(seconds) else { return nil }
        guard let hours = parts.count == 3 ? Double(parts[0]) : 0, hours.isFinite, hours >= 0 else { return nil }
        let time = hours * 3_600 + minutes * 60 + seconds
        return time.isFinite ? time : nil
    }
}

struct PlaybackSubtitleViewport<Content: View>: View {
    let videoSize: CGSize
    let pictureMode: VideoPictureMode
    let screenBottomInset: CGFloat
    @ViewBuilder let content: (CGSize) -> Content
    @ObservedObject private var subtitleAppearance = PlaybackSubtitleAppearanceStore.shared

    init(videoSize: CGSize, fillsScreen: Bool, screenBottomInset: CGFloat,
         @ViewBuilder content: @escaping (CGSize) -> Content) {
        self.init(videoSize: videoSize, pictureMode: fillsScreen ? .fill : .fit,
                  screenBottomInset: screenBottomInset, content: content)
    }

    init(videoSize: CGSize, pictureMode: VideoPictureMode = .fit, screenBottomInset: CGFloat,
         @ViewBuilder content: @escaping (CGSize) -> Content) {
        self.videoSize = videoSize
        self.pictureMode = pictureMode
        self.screenBottomInset = screenBottomInset
        self.content = content
    }

    var body: some View {
        GeometryReader { geometry in
            if let rect = PlaybackSubtitleViewportPolicy.videoRect(viewport: geometry.size,
                video: videoSize, pictureMode: pictureMode.subtitlePictureMode) {
                let baseInset = PlaybackSubtitleViewportPolicy.bottomInset(viewport: geometry.size,
                    videoRect: rect, screenBottomInset: screenBottomInset)
                let inset = PlaybackSubtitleLayoutPolicy.resolvedBottomInset(
                    baseInset: baseInset,
                    videoRect: rect,
                    verticalOffsetFraction: subtitleAppearance.appearance.verticalOffsetFraction
                )
                let pointSize = PlaybackSubtitleLayoutPolicy.scaledPointSize(
                    baseSize: PlaybackSubtitleViewportPolicy.textPointSize(videoRect: rect),
                    preset: subtitleAppearance.appearance.scalePreset
                )
                content(rect.size)
                    .environment(\.playbackSubtitleTextPointSize, pointSize)
                    .padding(.bottom, inset)
                    .frame(width: rect.width, height: rect.height, alignment: .bottom)
                    .position(x: rect.midX, y: rect.midY)
            }
        }
        .allowsHitTesting(false)
    }
}

struct PlaybackSubtitleText: View {
    let text: String
    @Environment(\.playbackSubtitleTextPointSize) private var pointSize
    var body: some View {
        Text(text)
            .font(.system(size: pointSize, weight: .medium))
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.9), radius: 1, x: 1, y: 1)
            .shadow(color: .black.opacity(0.7), radius: 1, x: -1, y: -1)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 720)
            .allowsHitTesting(false)
    }
}

private struct PlaybackSubtitleTextPointSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat = 20
}

extension EnvironmentValues {
    var playbackSubtitleTextPointSize: CGFloat {
        get { self[PlaybackSubtitleTextPointSizeKey.self] }
        set { self[PlaybackSubtitleTextPointSizeKey.self] = newValue }
    }
}

private struct CJKSubtitleOverlay: View {
    @ObservedObject var model: CJKSubtitleOverlayModel
    var body: some View {
        if let text = model.text, !text.isEmpty { PlaybackSubtitleText(text: text) }
    }
}

#if canImport(MobileVLCKit)
private struct VLCBuiltInPlayerView: View {
    let request: MediaPlaybackRequest
    let close: () -> Void
    let useSystemPlayer: ((MediaPlaybackRuntimeState, Bool) -> Void)?
    let compatibilityFailed: (MediaPlaybackRuntimeState) -> Void
    let sourceTrackChange: ((Int?, Int?, MediaPlaybackRuntimeState) -> Void)?
    let serverSeek: ((Double, MediaPlaybackRuntimeState) -> Void)?
    let qualityChange: ((String, MediaPlaybackRuntimeState) -> Void)?
    let openExternal: () -> Void
    @StateObject private var session: VLCMediaPlayerSession

    init(request: MediaPlaybackRequest, close: @escaping () -> Void,
         useSystemPlayer: ((MediaPlaybackRuntimeState, Bool) -> Void)?,
         compatibilityFailed: @escaping (MediaPlaybackRuntimeState) -> Void,
         sourceTrackChange: ((Int?, Int?, MediaPlaybackRuntimeState) -> Void)?,
         serverSeek: ((Double, MediaPlaybackRuntimeState) -> Void)?,
         qualityChange: ((String, MediaPlaybackRuntimeState) -> Void)?,
         openExternal: @escaping () -> Void) {
        self.request = request; self.close = close; self.useSystemPlayer = useSystemPlayer
        self.compatibilityFailed = compatibilityFailed; self.sourceTrackChange = sourceTrackChange
        self.serverSeek = serverSeek; self.qualityChange = qualityChange; self.openExternal = openExternal
        _session = StateObject(wrappedValue: VLCMediaPlayerSession(request: request))
    }
    var body: some View {
        SharedBuiltInPlayerView(request: request, session: session, close: close,
            useSystemPlayer: useSystemPlayer, compatibilityFailed: compatibilityFailed,
            sourceTrackChange: sourceTrackChange, serverSeek: serverSeek,
            qualityChange: qualityChange, openExternal: openExternal) {
                VLCPlayerSurface(session: session)
            }
    }
}
extension VLCMediaPlayerSession: PlaybackUIEngineSession {
    var subtitleVideoSize: CGSize { player.videoSize }
}
#endif

@MainActor
protocol PlaybackUIEngineSession: ObservableObject {
    var isPlaying: Bool { get }
    var isMuted: Bool { get }
    var position: Double { get }
    var isSeekable: Bool { get }
    var chapters: [PlaybackChapter] { get }
    var errorMessage: String? { get }
    var subtitleTracks: [PlaybackUITrack] { get }
    var audioTracks: [PlaybackUITrack] { get }
    var selectedSubtitleTrackID: Int32 { get }
    var selectedAudioTrackID: Int32 { get }
    var isBuffering: Bool { get }
    var hasStartedPlayback: Bool { get }
    var showsLoadingIndicator: Bool { get }
    var hasPendingSeek: Bool { get }
    var downloadByteSample: PlaybackDownloadByteSample? { get }
    var currentTimeText: String { get }
    var currentTimeSeconds: Double { get }
    var durationText: String { get }
    var durationSeconds: Double { get }
    var playbackRate: Float { get }
    var initialLoadTimeoutNanoseconds: UInt64 { get }
    var usesSourceTrackSelectionForRuntimeState: Bool { get }
    var subtitleVideoSize: CGSize { get }
    var supportsPictureMode: Bool { get }
    var fillsScreen: Bool { get }
    var pictureMode: VideoPictureMode { get }
    func setFillsScreen(_ fills: Bool)
    func setPictureMode(_ mode: VideoPictureMode)
    func play()
    func stop()
    func togglePlayback()
    func toggleMute()
    func seek(to position: Double)
    func seek(toAbsoluteSeconds seconds: Double) -> Bool
    func jump(by seconds: Int)
    func setPlaybackRate(_ rate: Float)
    func selectAudio(_ track: PlaybackUITrack)
    func selectSubtitle(_ track: PlaybackUITrack)
    func selectExternalSubtitle(_ url: URL?) -> Bool
    func setSubtitleDelay(_ delaySeconds: Double)
    func pauseForExternalHandoff()
    func pauseForSleepTimer()
    func runtimeState(orientationMode: PlayerOrientationMode) -> MediaPlaybackRuntimeState
    func failIfStillLoading()
    func initialLoadGraceNanosecondsIfNeeded() -> UInt64
    func recoverIfStalled()
}
extension PlaybackUIEngineSession {
    var showsLoadingIndicator: Bool { isBuffering && !hasStartedPlayback }
    var chapters: [PlaybackChapter] { [] }
    var hasPendingSeek: Bool { false }
    var downloadByteSample: PlaybackDownloadByteSample? { nil }
    var usesSourceTrackSelectionForRuntimeState: Bool { false }
    var subtitleVideoSize: CGSize { .zero }
    var supportsPictureMode: Bool { false }
    var fillsScreen: Bool { false }
    var pictureMode: VideoPictureMode { fillsScreen ? .fill : .fit }
    func setFillsScreen(_ fills: Bool) {}
    func setPictureMode(_ mode: VideoPictureMode) { setFillsScreen(mode == .fill) }
    func setSubtitleDelay(_ delaySeconds: Double) {}
    func pauseForSleepTimer() { pauseForExternalHandoff() }
}

@MainActor
private enum PlaybackBatteryMonitoring {
    static var clients = 0
    static var wasEnabled = false
    static func acquire() {
        if clients == 0 {
            wasEnabled = UIDevice.current.isBatteryMonitoringEnabled
            UIDevice.current.isBatteryMonitoringEnabled = true
        }
        clients += 1
    }
    static func release() {
        clients -= 1
        if clients == 0 { UIDevice.current.isBatteryMonitoringEnabled = wasEnabled }
    }
}

@MainActor
final class PlaybackDownloadStatus: ObservableObject {
    @Published private(set) var text = PlaybackDownloadRateSampler.text(bytesPerSecond: nil)

    func follow<Session: PlaybackUIEngineSession>(_ session: Session, request: MediaPlaybackRequest) async {
        var sampler = PlaybackDownloadRateSampler()
        var hasObservedActivePlayback = session.hasStartedPlayback && !session.isBuffering
        let preparingText = NSLocalizedString("player.status.preparing_transcode", comment: "")
        let bufferedText = NSLocalizedString("player.status.buffered", comment: "")
        let mode: String?
        if let bitrate = request.streamBitrateCeiling {
            let value = (Double(bitrate) / 1_000_000).formatted(.number.precision(.fractionLength(0...2)))
            mode = String(format: NSLocalizedString("player.status.mode.transcode_bitrate", comment: ""), value)
        } else if request.source == .jellyfin, !request.url.isFileURL, !request.isServerTranscodeStream {
            mode = NSLocalizedString("player.status.mode.direct", comment: "")
        } else if request.source == .jellyfin, request.isServerTranscodeStream {
            mode = NSLocalizedString("player.status.mode.transcode", comment: "")
        } else {
            mode = nil
        }
        func withMode(_ status: String) -> String {
            mode.map { "\($0) · \(status)" } ?? status
        }
        text = withMode(PlaybackDownloadRateSampler.displayText(
            bytesPerSecond: nil,
            isPreparingTranscodeStream: PlaybackDownloadRateSampler.isPreparingTranscodeStream(
                isServerTranscodeStream: request.isServerTranscodeStream,
                hasStartedPlayback: session.hasStartedPlayback,
                isBuffering: session.isBuffering,
                hasObservedActivePlayback: hasObservedActivePlayback,
                hasPendingSeek: session.hasPendingSeek
            ),
            preparingText: preparingText
        ))
        while !Task.isCancelled {
            if session.hasStartedPlayback && !session.isBuffering {
                hasObservedActivePlayback = true
            }
            let sample = PlaybackDownloadMeter.shared.sample(traceID: request.playbackTraceID)
                ?? session.downloadByteSample
            let rate = sampler.update(sample, now: ProcessInfo.processInfo.systemUptime)
            text = withMode(PlaybackDownloadRateSampler.displayText(
                bytesPerSecond: rate,
                isPreparingTranscodeStream: PlaybackDownloadRateSampler.isPreparingTranscodeStream(
                    isServerTranscodeStream: request.isServerTranscodeStream,
                    hasStartedPlayback: session.hasStartedPlayback,
                    isBuffering: session.isBuffering,
                    hasObservedActivePlayback: hasObservedActivePlayback,
                    hasPendingSeek: session.hasPendingSeek
                ),
                preparingText: preparingText,
                isBufferedIdle: session.hasStartedPlayback && !session.isBuffering && session.isPlaying,
                bufferedText: bufferedText
            ))
            do { try await Task.sleep(nanoseconds: 1_000_000_000) }
            catch { break }
        }
    }
}

struct PlaybackDownloadSpeed: View {
    @ObservedObject var status: PlaybackDownloadStatus
    var body: some View {
        Text(status.text)
            .accessibilityLabel(Text("player.status.download_speed"))
            .accessibilityValue(status.text)
    }
}

/// Status refreshes stay outside the renderer and subtitle hierarchy.
private struct PlaybackStatusBar: View {
    let request: MediaPlaybackRequest
    let downloadStatus: PlaybackDownloadStatus
    @State private var now = Date()
    @State private var connection = PlaybackConnectionKind.unknown
    @State private var batteryPercent: Int?
    @State private var charging = false

    var body: some View {
        HStack(spacing: 12) {
            Text(now, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
                .accessibilityLabel(Text("player.status.time"))
                .accessibilityValue(now.formatted(date: .omitted, time: .shortened))
            if !request.url.isFileURL {
                PlaybackDownloadSpeed(status: downloadStatus)
                    .accessibilityIdentifier("playback.status.downloadSpeed")
            }
            Spacer(minLength: 8)
            Label(LocalizedStringKey(request.url.isFileURL ? "player.status.local" : connection.titleKey),
                  systemImage: request.url.isFileURL ? "internaldrive" : connection.symbol)
            HStack(spacing: 4) {
                Text(batteryPercent.map { "\($0)%" } ?? "—%")
                Image(systemName: charging ? "battery.100.bolt" : batterySymbol)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("player.status.battery"))
            .accessibilityValue((batteryPercent.map { "\($0)%" } ?? "—%")
                + (charging ? " " + NSLocalizedString("player.status.charging", comment: "") : ""))
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.white)
        .lineLimit(1)
        .padding(.horizontal, 24)
        .padding(.top, 4)
        .padding(.bottom, 2)
        .background(.black.opacity(0.45))
        .allowsHitTesting(false)
        .task(id: request.url) {
            PlaybackBatteryMonitoring.acquire()
            defer { PlaybackBatteryMonitoring.release() }
            while !Task.isCancelled {
                now = Date()
                connection = PlaybackNetworkObserver.shared.connectionKind()
                let level = UIDevice.current.batteryLevel
                batteryPercent = level >= 0 ? min(100, max(0, Int((level * 100).rounded()))) : nil
                charging = UIDevice.current.batteryState == .charging || UIDevice.current.batteryState == .full
                do { try await Task.sleep(nanoseconds: 1_000_000_000) }
                catch { break }
            }
        }
    }

    private var batterySymbol: String {
        guard let batteryPercent else { return "battery.0" }
        switch batteryPercent {
        case 0..<13: return "battery.0"
        case 13..<38: return "battery.25"
        case 38..<63: return "battery.50"
        case 63..<88: return "battery.75"
        default: return "battery.100"
        }
    }
}

/// Keep the elapsed-time label from moving the slider while scrubbing.
struct PlaybackTimelineClock: View {
    let timeText: String
    let durationText: String

    var body: some View {
        ZStack(alignment: .leading) {
            // The elapsed label can gain an hour digit and colon during one
            // drag. Reserve its final format before the thumb begins moving.
            Text(durationText).hidden()
            Text(timeText)
        }
        .fixedSize()
    }
}

/// Finger movement is local to the timeline; it must not rebuild the video
/// surface, track menus and subtitle hierarchy for every slider value.
private struct PlaybackSeekBar<Session: PlaybackUIEngineSession>: View {
    @ObservedObject var session: Session
    @Environment(\.layoutDirection) private var layoutDirection
    let canSeek: Bool
    let playbackTraceID: String?
    let commit: (Double) -> Void
    let editingChanged: (Bool) -> Void
    let coordinateSpace: Namespace.ID
    let trackFrameChanged: (CGRect) -> Void
    @State private var position = 0.0
    @State private var editing = false
    @GestureState private var trackingTouch = false

    private var hasDuration: Bool { session.durationSeconds.isFinite && session.durationSeconds > 0 }
    private var canCommit: Bool { canSeek && hasDuration }
    private var durationText: String { hasDuration ? session.durationText : "—" }

    private var timeText: String {
        guard editing, hasDuration else {
            return session.currentTimeText
        }
        let seconds = Int((session.durationSeconds * position).rounded(.down))
        return seconds >= 3600
            ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
            : String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        HStack(spacing: 10) {
            PlaybackTimelineClock(timeText: timeText, durationText: durationText)
            GeometryReader { proxy in
                let track = proxy.frame(in: .global)
                let width = proxy.size.width
                let progress = CGFloat(position) * width
                let direction: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
                ZStack(alignment: .leading) {
                    Capsule().fill(.secondary.opacity(0.4)).frame(height: 4)
                    Capsule().fill(AppTheme.accent).frame(width: progress, height: 4)
                    Circle().fill(AppTheme.accent).frame(width: 16, height: 16)
                        .offset(x: (progress - 8) * direction)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .updating($trackingTouch) { _, isTracking, _ in isTracking = true }
                    .onChanged { value in
                        guard canCommit, let fraction = normalizedPosition(at: value.location.x, width: width) else { return }
                        position = fraction
                        if !editing {
                            editing = true
                            recordEditingBoundary(active: true, x: value.location.x, track: track)
                            editingChanged(true)
                        }
                    }
                    .onEnded { value in
                        let wasEditing = editing
                        editing = false
                        if canCommit, let fraction = normalizedPosition(at: value.location.x, width: width) {
                            // Touch-up is sufficient for a stationary tap as well as a drag.
                            position = fraction
                            recordEditingBoundary(active: false, x: value.location.x, track: track,
                                input: hypot(value.translation.width, value.translation.height) > 4 ? "drag" : "tap")
                            commit(fraction)
                            editingChanged(false)
                        } else if wasEditing {
                            followClock(session.position)
                            editingChanged(false)
                        }
                    })
            }
            .frame(height: 44)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(coordinateSpace)) } action: { frame in
                if !frame.isEmpty { trackFrameChanged(frame) }
            }
            .accessibilityElement()
            .accessibilityLabel(Text("player.timeline"))
            .accessibilityValue(Text(timeText))
            .accessibilityIdentifier("playback.timeline.seek")
            .accessibilityAdjustableAction { direction in
                guard canCommit else { return }
                let step = 15 / session.durationSeconds
                switch direction {
                case .increment: commit(min(1, position + step))
                case .decrement: commit(max(0, position - step))
                @unknown default: break
                }
            }
            .disabled(!canCommit)
            Text(durationText)
                .accessibilityLabel(Text(verbatim: durationText))
                .accessibilityIdentifier("playback.timeline.duration")
        }
        .font(.caption.monospacedDigit())
        .onAppear {
            followClock(session.position)
            recordAvailability()
        }
        .onDisappear { recordAvailability(visible: false) }
        .onChange(of: session.position) { followClock($0) }
        .onChange(of: trackingTouch) { tracking in
            if !tracking { endCancelledEdit() }
        }
        .onChange(of: canCommit) { enabled in
            recordAvailability()
            if !enabled { endCancelledEdit() }
        }
    }

    private func endCancelledEdit() {
        guard editing else { return }
        editing = false
        followClock(session.position)
        editingChanged(false)
    }

    private func normalizedPosition(at x: CGFloat, width: CGFloat) -> Double? {
        VideoPlayerGesturePolicy.timelineFraction(at: x, width: width, rightToLeft: layoutDirection == .rightToLeft)
    }

    private func followClock(_ value: Double) {
        guard !editing, value.isFinite else { return }
        position = min(max(value, 0), 1)
    }

    private func recordAvailability(visible: Bool = true) {
        guard let playbackTraceID else { return }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.seek_control_available", details: [
                "playbackTraceID": playbackTraceID, "canSeek": String(canCommit),
                "durationSeconds": hasDuration ? String(session.durationSeconds) : "unknown",
                "visible": String(visible), "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime)
            ], retainForPlayback: true)
    }

    private func recordEditingBoundary(active: Bool, x: CGFloat, track: CGRect, input: String = "touch") {
        // The App's slider callback is distinct from physical touch-up and
        // the engine's seek_started event. Never use it as presentation proof.
        guard let playbackTraceID, position.isFinite, hasDuration else { return }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.seek_input_boundary", details: [
                "playbackTraceID": playbackTraceID,
                "phase": active ? "sliderEditingBegan" : "sliderEditingEndedBeforeCommit",
                "normalizedPosition": String(position),
                "input": input,
                "trackX": String(Double(x)),
                "trackWidth": String(Double(track.width)),
                "trackGlobalX": String(Double(track.minX)),
                "trackGlobalY": String(Double(track.minY)),
                "durationSeconds": String(session.durationSeconds),
                "seekTargetSeconds": String(session.durationSeconds * position),
                "currentSeconds": String(session.currentTimeSeconds),
                "isPlaying": String(session.isPlaying),
                "canSeek": String(canSeek),
                "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime),
                "evidence": "appSliderCallbackNotPhysicalTouchOrPresentation"
            ], retainForPlayback: !active)
    }
}

struct SharedBuiltInPlayerView<Session: PlaybackUIEngineSession, Surface: View>: View {
    let request: MediaPlaybackRequest
    let close: () -> Void
    let useSystemPlayer: ((MediaPlaybackRuntimeState, Bool) -> Void)?
    let compatibilityFailed: (MediaPlaybackRuntimeState) -> Void
    let sourceTrackChange: ((Int?, Int?, MediaPlaybackRuntimeState) -> Void)?
    let sourceTrackChangeInProgress: Bool
    private let acceptsTrackAndSeek: () -> Bool
    let serverSeek: ((Double, MediaPlaybackRuntimeState) -> Void)?
    let qualityChange: ((String, MediaPlaybackRuntimeState) -> Void)?
    let previousEpisode: (() -> Void)?
    let nextEpisode: (() -> Void)?
    let episodeNavigation: MediaPlaybackEpisodeNavigation?
    private let playbackScene: () -> UIWindowScene?
    let isLoadingEpisodeNavigation: Bool
    let episodeChangeInProgress: Bool
    let selectEpisode: ((String) -> Void)?
    let folderControls: FolderTransportControls?
    let openExternal: () -> Void
    private let allowsLocalSubtitlePresentation: Bool
    @ObservedObject private var session: Session
    private let surface: () -> Surface
    @State private var didInitializeSubtitleOverlay = false
    @State private var controlsVisible = true
    // Only the small speed labels observe its publisher. Keeping the stable
    // reference in State avoids rebuilding the video hierarchy every second.
    @State private var localDownloadStatus = PlaybackDownloadStatus()
    private let externalDownloadStatus: PlaybackDownloadStatus?
    private var downloadStatus: PlaybackDownloadStatus { externalDownloadStatus ?? localDownloadStatus }
    @State private var controlsLocked = false
    @State private var controlsRevision = 0
    @State private var controlsAutoHideDelayNanoseconds: UInt64 = 4_500_000_000
    @State private var gestureStartPosition: Double?
    @State private var gestureTargetPosition: Double?
    @State private var panMode: VideoPanMode?
    @State private var dragRejected = false
    @Namespace private var playerGestureSpace
    @State private var lastTimelineFrame: CGRect = .null
    @State private var topControlsHeight: CGFloat = 88
    @State private var bottomControlsHeight: CGFloat = 128
    @State private var brightnessGestureStart: Double?
    @State private var volumeGestureStart: Double?
    @State private var displayBrightness: Double
    @State private var displayVolume: Double
    @State private var activeHUD: VideoGestureHUD?
    @State private var hudVisible = false
    @State private var hudRevision = 0
    @State private var doubleTapZone: VideoDoubleTapZone?
    @State private var doubleTapDeltaSeconds = 0
    @State private var doubleTapLastAt: TimeInterval?
    @State private var doubleTapPendingTargetSeconds: Double?
    @State private var doubleTapHUDRevision = 0
    @StateObject private var volumeController = PlaybackSystemVolumeController()
    @State private var activePanel: VLCPlayerPanel?
    @State private var accessoryOrigin: VLCPlayerPanel?
    @AccessibilityFocusState private var accessoryFocus: VLCPlayerPanel?
    @Environment(\.dynamicTypeSize) private var accessoryTextSize
    @State private var orientationMode: PlayerOrientationMode
    @State private var selectedSourceAudioTrackID: Int?
    @State private var selectedSourceSubtitleTrackID: Int?
    @State private var showPiPUnavailableHint = false
    @State private var sleepTimerOwner = UUID()
    @StateObject private var subtitleOverlayModel: CJKSubtitleOverlayModel
    @ObservedObject private var subtitleAppearance = PlaybackSubtitleAppearanceStore.shared
    @ObservedObject private var subtitleDelayStore = PlaybackSubtitleDelayStore.shared
    @State private var subtitleDelaySeconds: Double = 0
    @State private var subtitlePanelTab: SubtitlePanelTab = .tracks
    @State private var selectedSeasonNumber: Int?
    @ObservedObject private var markerStore = PlaybackEpisodeMarkerStore.shared
    @State private var introScope: PlaybackIntroScope = .episode
    @State private var introDrafts: [PlaybackIntroScope: IntroDraft] = [:]
    @State private var creditsDraft: CreditsDraft?
    @State private var showingVideoAirPlay = false
    @State private var creditsAutoSkip = PlaybackCreditsAutoSkip()
    @State private var editingPlaybackTimeline = false
    @State private var localSubtitle: PlaybackLocalSubtitle?
    @State private var showsLocalSubtitlePicker = false
    @State private var localSubtitleImport: Task<Void, Never>?
    @State private var localSubtitleError: LocalizedStringKey?
    @State private var qualitySwitchBannerText: String?
    @State private var qualitySwitchBannerTask: Task<Void, Never>?

    init(
        request: MediaPlaybackRequest,
        session: Session,
        close: @escaping () -> Void,
        useSystemPlayer: ((MediaPlaybackRuntimeState, Bool) -> Void)?,
        compatibilityFailed: @escaping (MediaPlaybackRuntimeState) -> Void,
        sourceTrackChange: ((Int?, Int?, MediaPlaybackRuntimeState) -> Void)?,
        sourceTrackChangeInProgress: Bool = false,
        acceptsTrackAndSeek: @escaping () -> Bool = { true },
        serverSeek: ((Double, MediaPlaybackRuntimeState) -> Void)?,
        qualityChange: ((String, MediaPlaybackRuntimeState) -> Void)?,
        previousEpisode: (() -> Void)? = nil,
        nextEpisode: (() -> Void)? = nil,
        episodeNavigation: MediaPlaybackEpisodeNavigation? = nil,
        playbackScene: @escaping () -> UIWindowScene? = { nil },
        isLoadingEpisodeNavigation: Bool = false,
        episodeChangeInProgress: Bool = false,
        selectEpisode: ((String) -> Void)? = nil,
        folderControls: FolderTransportControls? = nil,
        downloadStatus: PlaybackDownloadStatus? = nil,
        allowsLocalSubtitlePresentation: Bool = false,
        openExternal: @escaping () -> Void,
        @ViewBuilder surface: @escaping () -> Surface
    ) {
        self.previousEpisode = previousEpisode
        self.nextEpisode = nextEpisode
        self.episodeNavigation = episodeNavigation
        self.playbackScene = playbackScene
        self.isLoadingEpisodeNavigation = isLoadingEpisodeNavigation
        self.episodeChangeInProgress = episodeChangeInProgress
        self.selectEpisode = selectEpisode
        self.folderControls = folderControls
        externalDownloadStatus = downloadStatus
        self.request = request
        self.close = close
        self.useSystemPlayer = useSystemPlayer
        self.compatibilityFailed = compatibilityFailed
        self.sourceTrackChange = sourceTrackChange
        self.sourceTrackChangeInProgress = sourceTrackChangeInProgress
        self.acceptsTrackAndSeek = acceptsTrackAndSeek
        self.serverSeek = serverSeek
        self.qualityChange = qualityChange
        self.openExternal = openExternal
        self.allowsLocalSubtitlePresentation = allowsLocalSubtitlePresentation
        _session = ObservedObject(wrappedValue: session)
        self.surface = surface
        _orientationMode = State(initialValue: request.initialOrientationMode)
        _displayBrightness = State(initialValue: Double(UIScreen.main.brightness))
        _displayVolume = State(initialValue: Double(AVAudioSession.sharedInstance().outputVolume))
        _selectedSourceAudioTrackID = State(initialValue: request.selectedSourceAudioTrackID)
        _selectedSourceSubtitleTrackID = State(
            initialValue: request.selectedSourceSubtitleTrackID
        )
        _subtitleOverlayModel = StateObject(
            wrappedValue: CJKSubtitleOverlayModel()
        )
    }

    var body: some View {
        GeometryReader { proxy in
            let landscapeLayout = proxy.size.width > proxy.size.height


            ZStack {
                surface()
                    // The renderer extends into the bottom safe area, whereas
                    // the toolbar is measured inside it.
                    .environment(\.playbackSubtitleBottomInset,
                        PlaybackSubtitleScreenEdgePolicy.bottomInset(safeAreaBottom: proxy.safeAreaInsets.bottom))
                    .ignoresSafeArea()

                // The chrome already shows the requested seek target while
                // the renderer may still hold its old frame. Do not put the
                // target's text over that frame before engine completion.
                if subtitleOverlayModel.isEnabled && !session.hasPendingSeek {
                    PlaybackSubtitleViewport(videoSize: session.subtitleVideoSize,
                        pictureMode: session.pictureMode,
                        screenBottomInset: PlaybackSubtitleScreenEdgePolicy.bottomInset(
                            safeAreaBottom: proxy.safeAreaInsets.bottom)) { _ in
                        CJKSubtitleOverlay(model: subtitleOverlayModel)
                            .padding(.horizontal, 24)
                    }
                    .ignoresSafeArea()
                    .transaction { $0.animation = nil }
                }

                PlaybackSystemVolumeBridge(controller: volumeController)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                Color.clear
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture(count: 2)
                            .onEnded { value in
                                handleDoubleTap(at: value.location, playerSize: proxy.size)
                            }
                            .exclusively(before:
                                SpatialTapGesture(count: 1)
                                    .onEnded { _ in
                                        toggleControls(from: .touch)
                                    }
                            )
                    )
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 18, coordinateSpace: .named(playerGestureSpace))
                            .onChanged { value in
                                updatePlayerGesture(value, playerSize: proxy.size)
                            }
                            .onEnded { _ in
                                finishPlayerGesture()
                            },
                        including: activePanel == nil ? .all : .none
                    )
                    .allowsHitTesting(!controlsLocked)
                    .accessibilityRepresentation {
                        Button {
                            toggleControls(from: .accessibility)
                        } label: {
                            Text("player.controls.toggle")
                        }
                        .accessibilityIdentifier("playback.controls.toggle")
                        .accessibilityValue(Text(LocalizedStringKey(controlsVisible
                            ? "player.controls.visible" : "player.controls.hidden")))
                        .accessibilityHidden(controlsLocked)
                    }

                if let zone = doubleTapZone, doubleTapDeltaSeconds != 0 {
                    doubleTapFeedbackView(zone: zone, deltaSeconds: doubleTapDeltaSeconds, playerSize: proxy.size)
                }

                if panMode == .seeking, let targetPosition = gestureTargetPosition, session.durationSeconds > 0 {
                    let targetSeconds = session.durationSeconds * targetPosition
                    let startSeconds = session.durationSeconds * (gestureStartPosition ?? session.position)
                    let deltaSeconds = Int((targetSeconds - startSeconds).rounded())
                    HStack(spacing: 8) {
                        Image(systemName: deltaSeconds >= 0 ? "forward.fill" : "backward.fill")
                            .font(.subheadline.weight(.semibold))
                        Text("\(Self.formatPlayerTime(targetSeconds)) / \(session.durationText)")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                        Text("(\(deltaSeconds >= 0 ? "+" : "")\(deltaSeconds)s)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 8))
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }

                if hudVisible, let activeHUD {
                    gestureHUDView(activeHUD)
                }

                if let bannerText = qualitySwitchBannerText {
                    HStack(spacing: 8) {
                        if sourceTrackChangeInProgress {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                        Text(bannerText)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.76), in: Capsule())
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("playback.quality.banner")
                    .transition(.opacity)
                }

                if controlsLocked {
                    HStack {
                        playerChromeButton(
                            systemImage: "lock.fill",
                            accessibilityKey: "player.controls.unlock"
                        ) {
                            controlsLocked = false
                            recordControlsLockChange(locked: false)
                            revealControls()
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .transition(.opacity)
                }

                if controlsVisible && !controlsLocked {
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            PlaybackStatusBar(request: request, downloadStatus: downloadStatus)
                            topControls
                        }
                        .background {
                            GeometryReader { barProxy in
                                Color.clear.preference(key: PlaybackTopControlsHeightKey.self, value: barProxy.size.height)
                            }
                        }
                        Spacer()
                        playbackControls(isLandscape: landscapeLayout)
                            .background {
                                GeometryReader { barProxy in
                                    Color.clear.preference(key: PlaybackBottomControlsHeightKey.self, value: barProxy.size.height)
                                }
                            }
                    }
                    .transition(.opacity)
                }

                if activePanel == nil, !controlsLocked, let destination = currentCreditsDestination {
                    playbackMarkerButton(
                        destination == .nextEpisode ? "player.episode.next" : "player.credits.skip",
                        identifier: "playback.credits.skip"
                    ) {
                        guard let position = markerPlaybackPosition, let destination = creditsDestination(at: position) else { return }
                        creditsAutoSkip.recordManualSkip()
                        performCreditsSkip(destination)
                    }
                } else if activePanel == nil, !controlsLocked, canSeek, let range = currentIntroRange,
                   range.contains(session.currentTimeSeconds) {
                    playbackMarkerButton("player.intro.skip", identifier: "playback.intro.skip") {
                        guard let position = markerPlaybackPosition, range.contains(position) else { return }
                        seekToAbsoluteSeconds(range.end)
                        revealControls()
                    }
                }

                if let errorMessage = session.errorMessage {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.title2)
                        Text("player.load_failed")
                            .font(.headline)
                        Text(errorMessage)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                        if request.allowsExternalHandoff {
                            Button {
                                session.pauseForExternalHandoff()
                                openExternal()
                            } label: {
                                Label("devices.files.open_external", systemImage: "arrow.up.forward.app")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.accent)
                            Button("action.done", action: close)
                                .buttonStyle(.bordered)
                        } else if let useSystemPlayer {
                            Button {
                                useSystemPlayer(
                                    runtimeStateForSourceChange(),
                                    false
                                )
                            } label: {
                                Label("player.engine.system", systemImage: "play.rectangle")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.accent)
                            Button("action.done", action: close)
                                .buttonStyle(.bordered)
                        } else {
                            Text(LocalizedStringKey(request.source == .jellyfin
                                ? "jellyfin.player.retry_hint"
                                : "dsm.player.retry_hint"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("action.done", action: close)
                                .buttonStyle(.borderedProminent)
                                .tint(AppTheme.accent)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(22)
                } else if session.showsLoadingIndicator {
                    VStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.large)
                            .tint(.white)
                        if !request.url.isFileURL {
                            PlaybackDownloadSpeed(status: downloadStatus)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.white)
                                .accessibilityIdentifier("playback.buffering.downloadSpeed")
                        }
                    }
                    .padding(14)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                    .allowsHitTesting(false)
                }

                if let activePanel, session.errorMessage == nil {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            playerPanel(activePanel, isLandscape: landscapeLayout, availableHeight: proxy.size.height)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, panelBottomInset(panel: activePanel, isLandscape: landscapeLayout, height: proxy.size.height))
                    .padding(.top, 8)
                    // Keep the episode panel's hit area in place during an
                    // explicit close/reopen instead of sliding it over controls.
                    .transition(activePanel == .episodes ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }

            }

            .coordinateSpace(name: playerGestureSpace)
            .onChange(of: proxy.size) { _ in
                if !controlsVisible { lastTimelineFrame = .null }
            }
        }
        .statusBarHidden(true)
        .overlay {
            if showingVideoAirPlay, let controls = session as? GreenfieldPlaybackControls {
                VideoAirPlayPanel(request: request, controls: controls, close: {
                    showingVideoAirPlay = false
                    revealControls()
                })
                .id(request.id)
            }
        }
        .onPreferenceChange(PlaybackTopControlsHeightKey.self) { height in
            if height > 0 { topControlsHeight = height }
        }
        .onPreferenceChange(PlaybackBottomControlsHeightKey.self) { height in
            if height > 0 { bottomControlsHeight = height }
        }
        .task(id: request.id) {
            if externalDownloadStatus == nil {
                await localDownloadStatus.follow(session, request: request)
            }
        }
        .task(id: localSubtitleMediaKey) {
            guard let key = localSubtitleMediaKey else { return }
            let saved = await PlaybackLocalSubtitleStore.shared.subtitle(for: key)
            if !Task.isCancelled { localSubtitle = saved }
        }
        .fileImporter(isPresented: $showsLocalSubtitlePicker,
            allowedContentTypes: PlaybackLocalSubtitleStore.extensions.compactMap { UTType(filenameExtension: $0) }) {
            importLocalSubtitle($0)
        }
        .onAppear {
            displayBrightness = Double(UIScreen.main.brightness)
            displayVolume = volumeController.currentSystemVolume
            if !didInitializeSubtitleOverlay {
                didInitializeSubtitleOverlay = true
                subtitleOverlayModel.setURL(resolvedOverlaySubtitleURL)
            }
            applyVideoSubtitleDelay(subtitleDelayStore.delay(forVideoKey: subtitleDelayVideoKey))
            session.play()
            revealControls()
            PlaybackSleepTimer.shared.registerPauseHandler(owner: sleepTimerOwner) { [weak session] in
                session?.pauseForSleepTimer()
                PlayerNowPlaying.clear(owner: request.id)
            }
        }
        .onDisappear {
            localSubtitleImport?.cancel()
            localSubtitleImport = nil
            qualitySwitchBannerTask?.cancel()
            qualitySwitchBannerTask = nil
            PlaybackSleepTimer.shared.clearPauseHandler(owner: sleepTimerOwner)
            session.stop()
        }
        .onChange(of: subtitleDelayVideoKey) { key in
            applyVideoSubtitleDelay(subtitleDelayStore.delay(forVideoKey: key))
        }
        .onChange(of: session.hasStartedPlayback) { started in
            if started {
                session.setSubtitleDelay(subtitleDelaySeconds)
            }
        }
        .onChange(of: session.currentTimeSeconds) { seconds in
            subtitleOverlayModel.update(time: seconds)
            observeCreditsProgress()
        }
        .onChange(of: sourceTrackChangeInProgress) { inProgress in
            creditsAutoSkip.resetSample()
            controlsRevision += 1
            guard !inProgress else { return }
            if qualitySwitchBannerText != nil {
                let title = currentQualityOption?.title ?? currentQualityBadgeText
                showQualitySwitchBanner("已切换到 \(title) · \(currentPlaybackModeLabel)", autoDismissSeconds: 2.2)
            }
            let state = session.runtimeState(orientationMode: orientationMode)
            subtitleOverlayModel.setDelay(subtitleDelaySeconds)
            session.setSubtitleDelay(subtitleDelaySeconds)
            if session.usesSourceTrackSelectionForRuntimeState, state.subtitleSelectionKnown {
                // A native selection can invalidate an automatic candidate
                // without rebuilding the request. Restore the live renderer's
                // committed selection, including Off, instead of that request.
                selectedSourceAudioTrackID = state.sourceAudioStreamIndex
                    ?? state.audioTrackOrdinal.flatMap { ordinal in
                        request.sourceAudioTracks.indices.contains(ordinal) ? request.sourceAudioTracks[ordinal].id : nil
                    }
                selectedSourceSubtitleTrackID = request.committedSourceSubtitleTrackID(forRuntimeState: state)
                subtitleOverlayModel.setURL(importedSubtitleURL ?? (state.subtitlesDisabled ? nil : state.activeExternalSubtitleURL))
                subtitleOverlayModel.update(time: session.currentTimeSeconds)
                return
            }
            // The menu selection is provisional until the replacement commits.
            // A failed preparation retains the old request and renderer, so
            // restore their selection instead of advertising an unapplied track.
            selectedSourceAudioTrackID = request.selectedSourceAudioTrackID
            selectedSourceSubtitleTrackID = request.selectedSourceSubtitleTrackID
            subtitleOverlayModel.setURL(importedSubtitleURL ?? initialOverlaySubtitleURL)
            subtitleOverlayModel.update(time: session.currentTimeSeconds)
        }
        .onChange(of: resolvedOverlaySubtitleURL) { url in
            subtitleOverlayModel.setDelay(subtitleDelaySeconds)
            subtitleOverlayModel.setURL(url)
            subtitleOverlayModel.update(time: session.currentTimeSeconds)
        }
        .onChange(of: session.isPlaying) { isPlaying in
            creditsAutoSkip.resetSample()
            if isPlaying {
                revealControls()
            } else {
                withAnimation(.easeInOut(duration: 0.2)) {
                    controlsVisible = true
                }
            }
        }
        .onChange(of: episodeChangeInProgress) { _ in
            creditsAutoSkip.resetSample()
            controlsRevision += 1
        }
        .onChange(of: session.isBuffering) { buffering in
            if !buffering, controlsVisible {
                controlsRevision += 1
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScene.willDeactivateNotification)) { notification in
            guard markerStore.autoSkipCredits, let scene = playbackScene(), notification.object as? UIScene === scene else { return }
            creditsAutoSkip.resetSample()
        }
        .onChange(of: activePanel) { _ in creditsAutoSkip.resetSample() }
        .onChange(of: markerStore.autoSkipCredits) { _ in creditsAutoSkip.resetSample() }
        .onChange(of: session.errorMessage) { errorMessage in
            if errorMessage != nil {
                compatibilityFailed(runtimeStateForSourceChange())
            }
        }
        .task {
            try? await Task.sleep(nanoseconds: session.initialLoadTimeoutNanoseconds)
            guard !Task.isCancelled else { return }
            let grace = session.initialLoadGraceNanosecondsIfNeeded()
            if grace > 0 {
                try? await Task.sleep(nanoseconds: grace)
                guard !Task.isCancelled else { return }
            }
            session.failIfStillLoading()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled else { return }
                session.recoverIfStalled()
            }
        }
        .task(id: controlsRevision) {
            guard controlsVisible, session.isPlaying, !session.isBuffering, !editingPlaybackTimeline, activePanel == nil, !episodeChangeInProgress, !sourceTrackChangeInProgress else { return }
            let delay = controlsAutoHideDelayNanoseconds
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, session.isPlaying, !session.isBuffering, !editingPlaybackTimeline, activePanel == nil, !episodeChangeInProgress, !sourceTrackChangeInProgress else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                controlsVisible = false
            }
        }
        .task(id: hudRevision) {
            guard hudVisible, panMode == nil else { return }
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !Task.isCancelled, panMode == nil else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
                hudVisible = false
            }
        }
        .task(id: doubleTapHUDRevision) {
            guard doubleTapDeltaSeconds != 0 else { return }
            try? await Task.sleep(nanoseconds: 850_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
                doubleTapZone = nil
                doubleTapDeltaSeconds = 0
                doubleTapPendingTargetSeconds = nil
            }
        }
        .alert("player.picture_in_picture", isPresented: $showPiPUnavailableHint) {
            Button("action.done", role: .cancel) {}
        } message: {
            Text("player.picture_in_picture_unavailable")
        }
    }

    private var topControls: some View {
        HStack(spacing: 12) {
            playerChromeButton(
                systemImage: "xmark",
                accessibilityKey: "action.done",
                action: close
            )

            let title = folderControls?.title ?? request.title
            Text(title.isEmpty ? NSLocalizedString("player.title", comment: "") : title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(-1)

            HStack(spacing: 12) {
                VideoSleepTimerBadge {
                    presentPanel(.settings)
                }

                if session is GreenfieldPlaybackControls {
                    playerChromeButton(systemImage: "airplayvideo", accessibilityKey: "player.airplay") {
                        showingVideoAirPlay = true
                    }
                    .disabled(sourceTrackChangeInProgress || episodeChangeInProgress)
                    .accessibilityIdentifier("playback.airplay")
                } else {
                    PlaybackAirPlayRouteButton(prioritizesVideoDevices: true, accessibilityID: "playback.airplay")
                        .frame(width: 44, height: 44)
                        .fixedSize()
                }

                playerChromeButton(
                    systemImage: session.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    accessibilityKey: session.isMuted ? "player.unmute" : "player.mute"
                ) {
                    session.toggleMute()
                    revealControls()
                }
                .accessibilityIdentifier("playback.mute")

                playerChromeButton(
                    systemImage: "lock.open",
                    accessibilityKey: "player.controls.lock"
                ) {
                    activePanel = nil
                    controlsLocked = true
                    controlsVisible = false
                    recordControlsLockChange(locked: true)
                }
                .accessibilityIdentifier("playback.lock")

                playerChromeButton(
                    systemImage: "ellipsis",
                    accessibilityKey: "player.more_controls"
                ) {
                    presentPanel(.settings)
                }
                .accessibilityIdentifier("playback.settingsMenu")
                .accessibilityFocused($accessoryFocus, equals: .settings)
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.76), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        )
    }

    private func playbackControls(isLandscape: Bool) -> some View {
        let fileControls = request.episodeNavigationLoader == nil ? folderControls : nil
        return VStack(spacing: isLandscape ? 8 : 10) {
            // Dedicated full-width seek bar above the right-clustered transport & utility row.
            PlaybackSeekBar(session: session, canSeek: canSeek, playbackTraceID: request.playbackTraceID,
                commit: commitSeek, editingChanged: { editing in
                    editingPlaybackTimeline = editing
                    creditsAutoSkip.resetSample()
                    revealControls(keepVisibleLonger: true)
                }, coordinateSpace: playerGestureSpace, trackFrameChanged: { lastTimelineFrame = $0 })
                .allowsHitTesting(activePanel == nil)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppTheme.controlSpacing) {
                    HStack(spacing: AppTheme.controlSpacing) { playbackUtilityButtons(isLandscape: isLandscape) }
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 8)
                    if let fileControls {
                        FolderTransportRow(controls: fileControls, didInteract: revealControls, layout: .inline) {
                            seekAndPlayButtons
                        }
                    } else {
                        seekAndPlayButtons
                    }
                }
                VStack(spacing: 6) {
                    if let fileControls {
                        ViewThatFits(in: .horizontal) {
                            FolderTransportRow(controls: fileControls, didInteract: revealControls, layout: .inline) {
                                seekAndPlayButtons
                            }
                            FolderTransportRow(controls: fileControls, didInteract: revealControls, layout: .stacked) {
                                seekAndPlayButtons
                            }
                        }
                    } else {
                        seekAndPlayButtons
                    }
                    HStack(spacing: AppTheme.controlSpacing) { playbackUtilityButtons(isLandscape: isLandscape) }
                }
            }
            .font(.system(size: 20, weight: .regular))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, isLandscape ? 28 : 18)
        .padding(.top, isLandscape ? 22 : 30)
        .padding(.bottom, (isLandscape ? 8 : 14) + PlaybackSubtitleScreenEdgePolicy.captionBand)
        .background(
            LinearGradient(
                colors: [.clear, .black.opacity(0.9)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private var seekAndPlayButtons: some View {
        HStack(spacing: AppTheme.controlSpacing) {
            seekStepButton(forward: false)
            playPauseButton
            seekStepButton(forward: true)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var playPauseButton: some View {
        controlButton(
            systemImage: session.isPlaying ? "pause.fill" : "play.fill",
            accessibilityKey: session.isPlaying ? "player.pause" : "player.play",
            emphasized: true
        ) {
            session.togglePlayback()
            revealControls()
        }
    }

    private func seekStepButton(forward: Bool) -> some View {
        let usesEpisodeNavigation = request.episodeNavigationLoader != nil
        let episode = forward ? nextEpisode : previousEpisode
        return controlButton(
            systemImage: usesEpisodeNavigation ? (forward ? "forward.end.fill" : "backward.end.fill")
                : (forward ? PlaybackControlDesign.forwardSymbol : PlaybackControlDesign.backwardSymbol),
            accessibilityKey: usesEpisodeNavigation ? (forward ? "player.episode.next" : "player.episode.previous")
                : (forward ? "player.seek_forward" : "player.seek_backward")
        ) {
            if usesEpisodeNavigation { episode?() }
            else { jump(by: forward ? PlaybackControlDesign.seekStep : -PlaybackControlDesign.seekStep) }
            revealControls(keepVisibleLonger: !usesEpisodeNavigation)
        }
        .accessibilityIdentifier(
            usesEpisodeNavigation
                ? (forward ? "playback.episode.next" : "playback.episode.previous")
                : (forward ? "playback.seek.forward15" : "playback.seek.backward15")
        )
        .disabled(usesEpisodeNavigation && episode == nil)
        .opacity(usesEpisodeNavigation && episode == nil ? 0.35 : 1)
    }

    @ViewBuilder private func playbackUtilityButtons(isLandscape: Bool) -> some View {
        Button {
            presentPanel(.audio)
        } label: {
            Image(systemName: "waveform")
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .disabled(availableAudioTrackCount <= 1)
        .accessibilityLabel(Text("player.audio_tracks"))
        .accessibilityIdentifier("playback.audioMenu")
        .accessibilityFocused($accessoryFocus, equals: .audio)
        .accessibilityValue(audioTrackOptions.first { $0.id == currentAudioTrackID }?.name ?? String(localized: "未选择"))

        Button {
            presentPanel(.subtitles)
        } label: {
            Image(systemName: hasSelectedSubtitle || importedSubtitleURL != nil ? "captions.bubble.fill" : "captions.bubble")
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .disabled(availableSubtitleTrackCount == 0 && localSubtitleMediaKey == nil)
        .accessibilityLabel(Text("player.subtitles"))
        .accessibilityIdentifier("playback.subtitleMenu")
        .accessibilityFocused($accessoryFocus, equals: .subtitles)


        if !availableChapters.isEmpty {
            Button {
                presentPanel(.chapters)
            } label: {
                Image(systemName: "list.bullet.rectangle")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("player.chapters"))
            .accessibilityIdentifier("playback.chapterMenu")
            .accessibilityFocused($accessoryFocus, equals: .chapters)
        }

        if request.episodeNavigationLoader != nil {
            Button {
                toggleEpisodePanel(from: "toolbar")
            } label: {
                Image(systemName: "rectangle.stack")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("player.episodes"))
            .accessibilityIdentifier("playback.episodeMenu")
            .accessibilityFocused($accessoryFocus, equals: .episodes)
        }

        if showsPictureInPictureControl {
            Button {
                if let useSystemPlayer {
                    useSystemPlayer(
                        runtimeStateForSourceChange(),
                        true
                    )
                } else {
                    showPiPUnavailableHint = true
                }
            } label: {
                Image(systemName: "pip.enter")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .foregroundStyle(useSystemPlayer == nil ? .white.opacity(0.45) : .white)
            .accessibilityLabel(Text("player.picture_in_picture"))
        }

        if session.supportsPictureMode, isLandscape {
            Button {
                let nextMode = session.pictureMode.next()
                applyPictureMode(nextMode)
                revealControls()
            } label: {
                Image(systemName: session.pictureMode.systemImage)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("player.picture_mode"))
            .accessibilityValue(Text(LocalizedStringKey(session.pictureMode.localizationKey)))
            .accessibilityIdentifier("playback.pictureMode.cycle")
        }

        controlButton(
            systemImage: isLandscape
                ? "arrow.down.right.and.arrow.up.left"
                : "arrow.up.left.and.arrow.down.right",
            accessibilityKey: isLandscape ? "player.exit_fullscreen" : "player.fullscreen"
        ) {
            let mode: PlayerOrientationMode = isLandscape ? .portrait : .landscape
            orientationMode = mode
            PlayerOrientationController.applyPlayerOrientationMode(mode)
            revealControls()
        }
    }

    private func accessoryBottomInset(isLandscape: Bool, height: CGFloat) -> CGFloat {
        let preferred = (isLandscape ? 56.0 : 92.0) + PlaybackSubtitleScreenEdgePolicy.captionBand
        return min(preferred, height / 3)
    }

    private func panelBottomInset(panel: VLCPlayerPanel, isLandscape: Bool, height: CGFloat) -> CGFloat {
        if panel == .subtitles, controlsVisible && !controlsLocked {
            return bottomControlsHeight + 8
        }
        return accessoryBottomInset(isLandscape: isLandscape, height: height)
    }

    private func playerPanel(
        _ panel: VLCPlayerPanel,
        isLandscape: Bool,
        availableHeight: CGFloat
    ) -> some View {
        let compactSubtitles = panel == .subtitles && isLandscape && availableHeight <= 440
        return VStack(spacing: 0) {
            if compactSubtitles {
                HStack(spacing: 0) {
                    subtitlePanelTabBar(compact: true)
                    if localSubtitleMediaKey != nil { compactLocalSubtitleMenu }
                    panelCloseButton
                }
                .padding(.trailing, 8)
            } else {
                HStack(spacing: 10) {
                    Image(systemName: panelSystemImage(panel))
                        .foregroundStyle(.secondary)
                    Text(panelTitle(panel))
                        .font(.subheadline.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    panelCloseButton
                }
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .frame(minHeight: 48)
            }

            Divider()

            panelContent(panel, compactSubtitles: compactSubtitles)
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: isLandscape ? 360 : 420)
        .frame(maxHeight: min(accessoryTextSize.isAccessibilitySize ? 420 : (isLandscape ? 320 : 366),
                              max(0, availableHeight - panelBottomInset(panel: panel, isLandscape: isLandscape, height: availableHeight) - 8)))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        }
        .contentShape(Rectangle())
        .environment(\.colorScheme, .dark)
    }

    private var panelCloseButton: some View {
        Button {
            dismissPanel()
        } label: {
            Image(systemName: "xmark")
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("action.close"))
        .accessibilityIdentifier("playback.accessory.close")
    }

    @ViewBuilder
    private func panelContent(_ panel: VLCPlayerPanel, compactSubtitles: Bool) -> some View {
        switch panel {
        case .settings:
            settingsPanel
        case .audio:
            if let sourceTrackChange {
                trackList(
                    tracks: audioTrackOptions,
                    selectedID: Int32(clamping: selectedSourceAudioTrackID ?? -1)
                ) { id in
                    guard acceptsTrackAndSeek() else { return }
                    if !sourceTrackChangeInProgress,
                       Int(id) == selectedSourceAudioTrackID,
                       Int(id) == request.selectedSourceAudioTrackID {
                        dismissPanel()
                        return
                    }
                    selectedSourceAudioTrackID = Int(id)
                    sourceTrackChange(
                        Int(id),
                        selectedSourceSubtitleTrackID,
                        runtimeStateForSourceChange()
                    )
                    dismissPanel()
                }
            } else {
                trackList(
                    tracks: audioTrackOptions,
                    selectedID: session.selectedAudioTrackID
                ) { id in
                    guard acceptsTrackAndSeek() else { return }
                    guard let track = session.audioTracks.first(where: { $0.id == id }) else { return }
                    session.selectAudio(track)
                    dismissPanel()
                }
            }
        case .subtitles:
            VStack(spacing: 0) {
                if !compactSubtitles {
                    subtitlePanelTabBar(compact: false)
                    Divider()
                }
                if subtitlePanelTab == .tracks {
                    ScrollView {
                        if !compactSubtitles { localSubtitleRows }
                        if let sourceTrackChange {
                            trackRows(
                                tracks: [VLCPlayerTrackOption(
                                    id: -1,
                                    name: NSLocalizedString("player.subtitles.off", comment: "")
                                )] + request.sourceSubtitleTracks.map {
                                    VLCPlayerTrackOption(id: Int32(clamping: $0.id), name: $0.name)
                                },
                                selectedID: importedSubtitleURL == nil ? Int32(clamping: selectedSourceSubtitleTrackID ?? -1) : nil,
                                accessibilityID: { $0.id == -1 ? "playback.subtitles.off" : "playback.subtitles.track.\($0.id)" }
                            ) { id in
                                guard acceptsTrackAndSeek() else { return }
                                let sourceID = id < 0 ? nil : Int(id)
                                let sourceTrack = sourceID.flatMap { selectedID in
                                    request.sourceSubtitleTracks.first { $0.id == selectedID }
                                }
                                if importedSubtitleURL != nil, sourceID == nil {
                                    selectedSourceSubtitleTrackID = nil
                                    _ = session.selectExternalSubtitle(nil)
                                    dismissPanel()
                                    return
                                }
                                if importedSubtitleURL == nil, sourceTrack?.externalURL == nil,
                                   sourceID == selectedSourceSubtitleTrackID,
                                   sourceID == request.selectedSourceSubtitleTrackID,
                                   sourceID != nil || request.greenfieldSubtitlesDisabled {
                                    dismissPanel()
                                    return
                                }
                                selectedSourceSubtitleTrackID = sourceID
                                if let externalURL = sourceTrack?.externalURL,
                                   !sourceTrackChangeInProgress,
                                   request.externalSubtitleURL != nil || request.greenfieldSubtitlesDisabled {
                                    subtitleOverlayModel.setDelay(subtitleDelaySeconds)
                                    subtitleOverlayModel.setURL(externalURL)
                                    _ = session.selectExternalSubtitle(externalURL)
                                    session.setSubtitleDelay(subtitleDelaySeconds)
                                } else {
                                    if sourceTrack?.externalURL == nil {
                                        subtitleOverlayModel.setURL(nil)
                                    }
                                    sourceTrackChange(
                                        selectedSourceAudioTrackID,
                                        sourceID,
                                        runtimeStateForSourceChange()
                                    )
                                }
                                dismissPanel()
                            }
                        } else {
                            let tracks = session.subtitleTracks.map { VLCPlayerTrackOption(id: $0.id, name: $0.name) }
                            let needsOff = importedSubtitleURL != nil && !tracks.contains { $0.id == -1 }
                            trackRows(
                                tracks: needsOff ? [VLCPlayerTrackOption(id: -1,
                                    name: NSLocalizedString("player.subtitles.off", comment: ""))] + tracks : tracks,
                                selectedID: importedSubtitleURL == nil ? session.selectedSubtitleTrackID : nil,
                                accessibilityID: { $0.id == -1 ? "playback.subtitles.off" : "playback.subtitles.track.\($0.id)" }
                            ) { id in
                                guard acceptsTrackAndSeek() else { return }
                                if importedSubtitleURL != nil, id == -1 {
                                    _ = session.selectExternalSubtitle(nil)
                                    dismissPanel()
                                    return
                                }
                                guard let track = session.subtitleTracks.first(where: { $0.id == id }) else { return }
                                session.selectSubtitle(track)
                                session.setSubtitleDelay(subtitleDelaySeconds)
                                dismissPanel()
                            }
                        }
                    }
                    .accessibilityIdentifier("playback.subtitles.trackList")
                    .padding(.bottom, compactSubtitles ? 0 : 12)
                } else {
                    ScrollView { subtitleTuningSection }
                        .accessibilityIdentifier("playback.subtitles.tuningList")
                }
            }
        case .quality:
            qualityList
        case .chapters:
            chaptersListPanel
        case .intro:
            if let context = episodeNavigation?.introContext {
                introPanel(context)
            }
        case .credits:
            if let context = episodeNavigation?.introContext {
                creditsPanel(context)
            }
        case .episodes:
            episodesListPanel
#if DEBUG
                .onAppear {
                    (session as? GreenfieldPlaybackControls)?.event("episode_panel_presented", metrics: [
                        "episodeChangeInProgress": String(episodeChangeInProgress),
                        "selectionEnabled": String(selectEpisode != nil),
                        "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime)
                    ])
                }
#endif
        }
    }

    private var initialOverlaySubtitleURL: URL? {
        let disabled = session.usesSourceTrackSelectionForRuntimeState
            ? request.greenfieldSubtitlesDisabled : request.prefersSubtitlesDisabled
        return disabled ? nil : request.externalSubtitleURL
    }

    private var resolvedOverlaySubtitleURL: URL? {
        // A retained PiP renderer can outlive the request's original selection.
        // A paused bitmap selection must not resurrect its old text sidecar
        // when the full-screen surface is recreated.
        importedSubtitleURL ?? CJKSubtitleOverlayModel.resolvedURL(requestURL: initialOverlaySubtitleURL,
            requestDisabled: initialOverlaySubtitleURL == nil,
            usesCommittedSelection: session.usesSourceTrackSelectionForRuntimeState,
            state: session.runtimeState(orientationMode: orientationMode))
    }

    private var localSubtitleMediaKey: String? {
        session is GreenfieldPlaybackControls ? request.localSubtitleMediaKey : nil
    }

    private var importedSubtitleURL: URL? {
        (session as? GreenfieldPlaybackControls)?.importedSubtitleURL
    }

    @ViewBuilder
    private var localSubtitleRows: some View {
        if localSubtitleMediaKey != nil {
            VStack(alignment: .leading, spacing: 12) {
                if let localSubtitle {
                    localSubtitleSelectionButton(localSubtitle)
                }
                localSubtitlePickerButton
                if !allowsLocalSubtitlePresentation {
                    Text("player.subtitles.import_burn_in").font(.footnote).foregroundStyle(.secondary)
                }
                if let localSubtitleError {
                    Text(localSubtitleError).font(.footnote).foregroundStyle(.secondary)
                        .accessibilityIdentifier("playback.subtitles.importError")
                }
                if localSubtitleImport != nil { ProgressView() }
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            Divider()
        }
    }

    private var compactLocalSubtitleMenu: some View {
        Menu {
            if let localSubtitle { localSubtitleSelectionButton(localSubtitle) }
            localSubtitlePickerButton
            if !allowsLocalSubtitlePresentation { Text("player.subtitles.import_burn_in") }
            if let localSubtitleError { Text(localSubtitleError) }
        } label: {
            Group {
                if localSubtitleImport != nil {
                    ProgressView()
                } else {
                    Image(systemName: localSubtitleError == nil ? "folder" : "exclamationmark.circle")
                }
            }
            .frame(width: 44, height: 44)
        }
        .accessibilityLabel(Text("player.subtitles.import"))
        .accessibilityIdentifier("playback.subtitles.localMenu")
    }

    private var localSubtitleActionsDisabled: Bool {
        !allowsLocalSubtitlePresentation || !session.hasStartedPlayback || localSubtitleImport != nil
            || sourceTrackChangeInProgress || episodeChangeInProgress
    }

    private var localSubtitlePickerButton: some View {
        Button {
            localSubtitleError = nil
            showsLocalSubtitlePicker = true
            revealControls()
        } label: {
            Label("player.subtitles.import", systemImage: "folder")
        }
        .disabled(localSubtitleActionsDisabled)
        .accessibilityIdentifier("playback.subtitles.import")
    }

    private func localSubtitleSelectionButton(_ subtitle: PlaybackLocalSubtitle) -> some View {
        Button {
            selectLocalSubtitle(subtitle)
        } label: {
            Label(subtitle.name, systemImage: importedSubtitleURL == subtitle.url ? "checkmark.circle.fill" : "doc.text")
                .lineLimit(2)
        }
        .disabled(localSubtitleActionsDisabled)
        .accessibilityIdentifier("playback.subtitles.localFile")
        .accessibilityAddTraits(importedSubtitleURL == subtitle.url ? .isSelected : [])
    }

    private func selectLocalSubtitle(_ subtitle: PlaybackLocalSubtitle) {
        guard allowsLocalSubtitlePresentation, acceptsTrackAndSeek(),
              let controls = session as? GreenfieldPlaybackControls,
              controls.selectImportedSubtitle(subtitle.url) else { return }
        localSubtitleError = nil
        subtitleOverlayModel.setURL(subtitle.url)
        subtitleOverlayModel.update(time: session.currentTimeSeconds)
        dismissPanel()
    }

    private func importLocalSubtitle(_ result: Result<URL, Error>) {
        guard allowsLocalSubtitlePresentation, let key = localSubtitleMediaKey,
              localSubtitleImport == nil, acceptsTrackAndSeek() else { return }
        localSubtitleImport = Task { @MainActor in
            defer { if !Task.isCancelled { localSubtitleImport = nil } }
            do {
                let file = try result.get()
                let subtitle = try await PlaybackLocalSubtitleStore.shared.importFile(file, for: key)
                guard !Task.isCancelled else { return }
                localSubtitle = subtitle
                selectLocalSubtitle(subtitle)
            } catch {
                guard !Task.isCancelled, (error as? CocoaError)?.code != .userCancelled else { return }
                switch error {
                case PlaybackLocalSubtitleStore.ImportError.tooLarge: localSubtitleError = "player.subtitles.import_large"
                case PlaybackLocalSubtitleStore.ImportError.invalidText: localSubtitleError = "player.subtitles.import_invalid"
                case PlaybackLocalSubtitleStore.ImportError.unsupportedFormat: localSubtitleError = "player.subtitles.import_format"
                default: localSubtitleError = "player.subtitles.import_read"
                }
                revealControls()
            }
        }
    }

    private func runtimeStateForSourceChange() -> MediaPlaybackRuntimeState {
        let state = session.runtimeState(orientationMode: orientationMode)
        guard session.usesSourceTrackSelectionForRuntimeState, sourceTrackChange != nil else { return state }
        // The source menu includes sidecars and server-burned subtitles that
        // never appear in AVPlayer's legible group. Preserve the user's current
        // source selection when a Greenfield request is rebuilt.
        return request.runtimeStateForSourceChange(state,
            selectedAudioID: selectedSourceAudioTrackID,
            selectedSubtitleID: selectedSourceSubtitleTrackID)
    }

    private var availableChapters: [PlaybackChapter] {
        let durationHint = session.durationSeconds > 0
            ? session.durationSeconds
            : request.totalDurationSeconds
        if !session.chapters.isEmpty {
            return PlaybackChapterCatalogPolicy.normalize(
                request.chapters + session.chapters,
                totalDuration: durationHint
            )
        }
        return PlaybackChapterCatalogPolicy.normalize(
            request.chapters,
            totalDuration: durationHint
        )
    }

    private struct IntroDraft {
        var start: TimeInterval = 0
        var end: TimeInterval?

        var range: PlaybackIntroRange? { end.map { PlaybackIntroRange(start: start, end: $0) } }
    }

    private var markerPlaybackPosition: TimeInterval? {
        guard acceptsTrackAndSeek(), !sourceTrackChangeInProgress,
              let controls = session as? GreenfieldPlaybackControls,
              controls.canPersistResumeProgress, !controls.isTransportBuffering else { return nil }
        let seconds = controls.preciseCurrentSeconds
        return seconds.isFinite && seconds >= 0 && seconds < session.durationSeconds ? seconds : nil
    }

    private var currentIntroRange: PlaybackIntroRange? {
        guard markerPlaybackPosition != nil, let context = episodeNavigation?.introContext else { return nil }
        return markerStore.effectiveRange(for: context, duration: session.durationSeconds)
    }

    private func introDraft(for context: PlaybackIntroContext, scope: PlaybackIntroScope) -> IntroDraft {
        if let draft = introDrafts[scope] { return draft }
        guard let range = markerStore.range(for: context, scope: scope) else { return IntroDraft() }
        return IntroDraft(start: range.start, end: range.end)
    }

    private func introPanel(_ context: PlaybackIntroContext) -> some View {
        let scope: PlaybackIntroScope = context.seasonKey == nil ? .episode : introScope
        let draft = introDraft(for: context, scope: scope)
        let saved = markerStore.range(for: context, scope: scope)
        let valid = draft.range?.fits(duration: session.durationSeconds) == true
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if context.seasonKey != nil {
                    Picker("player.intro.scope", selection: $introScope) {
                        Text("player.intro.episode").tag(PlaybackIntroScope.episode)
                        Text("player.intro.season").tag(PlaybackIntroScope.season)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("playback.intro.scope")
                }
                if scope == .season {
                    Text("player.intro.season_note")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                markerRow("player.intro.start", seconds: draft.start, identifier: "intro.start") {
                    guard let seconds = markerPlaybackPosition else { return }
                    introDrafts[scope] = IntroDraft(start: seconds, end: introDraft(for: context, scope: scope).end)
                }
                markerRow("player.intro.end", seconds: draft.end, identifier: "intro.end") {
                    guard let seconds = markerPlaybackPosition else { return }
                    introDrafts[scope] = IntroDraft(start: introDraft(for: context, scope: scope).start, end: seconds)
                }
                if draft.end != nil && !valid {
                    Text("player.intro.invalid").font(.footnote).foregroundStyle(.secondary)
                }
                HStack {
                    Button("action.save") {
                        guard let range = introDraft(for: context, scope: scope).range,
                              range.fits(duration: session.durationSeconds), acceptsTrackAndSeek(),
                              !sourceTrackChangeInProgress else { return }
                        markerStore.save(range, for: context, scope: scope, duration: session.durationSeconds)
                        introDrafts.removeValue(forKey: scope)
                        dismissPanel()
                        revealControls()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!valid || !acceptsTrackAndSeek() || sourceTrackChangeInProgress)
                    .accessibilityIdentifier("playback.intro.save")
                    if saved != nil {
                        Button("player.intro.remove", role: .destructive) {
                            guard acceptsTrackAndSeek(), !sourceTrackChangeInProgress else { return }
                            markerStore.remove(for: context, scope: scope)
                            introDrafts.removeValue(forKey: scope)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("playback.intro.delete")
                    }
                }
            }
            .padding(16)
        }
    }

    private func markerRow(_ title: LocalizedStringKey, seconds: TimeInterval?, identifier: String,
                           capture: @escaping () -> Void) -> some View {
        let layout = accessoryTextSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Text(title)
            if !accessoryTextSize.isAccessibilitySize { Spacer(minLength: 4) }
            Text(seconds.map(Self.formatPlayerTime) ?? "—")
                .monospacedDigit()
                .accessibilityIdentifier("playback.\(identifier).time")
            Button("player.intro.use_current", action: capture)
                .buttonStyle(.bordered)
                .disabled(markerPlaybackPosition == nil)
                .accessibilityIdentifier("playback.\(identifier).capture")
        }
        .font(.subheadline)
    }

    private struct CreditsDraft {
        var start: TimeInterval?
        var postCreditsStart: TimeInterval?

        var marker: PlaybackCreditsMarker? {
            start.map { PlaybackCreditsMarker(start: $0, postCreditsStart: postCreditsStart) }
        }
    }

    private func draftCredits(for context: PlaybackIntroContext) -> CreditsDraft {
        if let creditsDraft { return creditsDraft }
        let credits = markerStore.creditsMarker(for: context)
        return CreditsDraft(start: credits?.start, postCreditsStart: credits?.postCreditsStart)
    }

    private func creditsPanel(_ context: PlaybackIntroContext) -> some View {
        let draft = draftCredits(for: context)
        let saved = markerStore.creditsMarker(for: context)
        let valid = draft.marker?.fits(duration: session.durationSeconds) == true
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("player.credits.automatic", isOn: $markerStore.autoSkipCredits)
                    .accessibilityIdentifier("playback.credits.automatic")
                markerRow("player.credits.start", seconds: draft.start, identifier: "credits.start") {
                    guard let seconds = markerPlaybackPosition else { return }
                    creditsDraft = CreditsDraft(start: seconds, postCreditsStart: draftCredits(for: context).postCreditsStart)
                }
                markerRow("player.credits.post_start", seconds: draft.postCreditsStart, identifier: "credits.postStart") {
                    guard let seconds = markerPlaybackPosition else { return }
                    creditsDraft = CreditsDraft(start: draftCredits(for: context).start, postCreditsStart: seconds)
                }
                if draft.postCreditsStart != nil {
                    Button("player.credits.clear_post_start") {
                        creditsDraft = CreditsDraft(start: draftCredits(for: context).start)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("playback.credits.postStart.clear")
                }
                if (draft.start != nil || draft.postCreditsStart != nil) && !valid {
                    Text("player.credits.invalid").font(.footnote).foregroundStyle(.secondary)
                }
                HStack {
                    Button("action.save") {
                        guard let marker = draftCredits(for: context).marker,
                              marker.fits(duration: session.durationSeconds), acceptsTrackAndSeek(),
                              !sourceTrackChangeInProgress else { return }
                        markerStore.saveCredits(marker, for: context, duration: session.durationSeconds)
                        creditsDraft = nil
                        dismissPanel()
                        revealControls()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!valid || !acceptsTrackAndSeek() || sourceTrackChangeInProgress)
                    .accessibilityIdentifier("playback.credits.save")
                    if saved != nil {
                        Button("player.credits.remove", role: .destructive) {
                            guard acceptsTrackAndSeek(), !sourceTrackChangeInProgress else { return }
                            markerStore.removeCredits(for: context)
                            creditsDraft = nil
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("playback.credits.delete")
                    }
                }
            }
            .padding(16)
        }
    }

    private var savedCredits: PlaybackCreditsMarker? {
        episodeNavigation?.introContext.flatMap { markerStore.creditsMarker(for: $0) }
    }

    private var currentCreditsDestination: PlaybackCreditsMarker.Destination? {
        guard savedCredits != nil, markerPlaybackPosition != nil else { return nil }
        return creditsDestination(at: session.currentTimeSeconds)
    }

    private func creditsDestination(at position: TimeInterval) -> PlaybackCreditsMarker.Destination? {
        guard let destination = savedCredits?.destination(at: position, duration: session.durationSeconds,
                                                          hasNext: nextEpisode != nil) else { return nil }
        if case .seek = destination, !canSeek { return nil }
        return destination
    }

    private func observeCreditsProgress() {
        guard markerStore.autoSkipCredits, let marker = savedCredits else { return }
        // The UIKit full-screen host can report a stale SwiftUI scene phase.
        guard !showingVideoAirPlay, playbackScene()?.activationState == .foregroundActive, activePanel == nil, !controlsLocked,
              !editingPlaybackTimeline, panMode == nil, session.isPlaying,
              let controls = session as? GreenfieldPlaybackControls,
              !controls.isPictureInPictureActive, !controls.isPictureInPictureStarting,
              let position = markerPlaybackPosition, marker.postCreditsStart == nil || canSeek else {
            creditsAutoSkip.resetSample()
            return
        }
        if let destination = creditsAutoSkip.observe(marker, position: position, duration: session.durationSeconds,
            seekGeneration: controls.seekGeneration, hasNext: nextEpisode != nil,
            allowsNextEpisode: PlaybackSleepTimer.shared.mode != .afterCurrentItem) {
            performCreditsSkip(destination)
        }
    }

    private func performCreditsSkip(_ destination: PlaybackCreditsMarker.Destination) {
        switch destination {
        case .seek(let seconds): seekToAbsoluteSeconds(seconds)
        case .nextEpisode: nextEpisode?()
        }
        revealControls()
    }

    private func playbackMarkerButton(_ title: LocalizedStringKey, identifier: String,
                                      action: @escaping () -> Void) -> some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button(action: action) { Label(title, systemImage: "forward.end.fill") }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier(identifier)
            }
            .padding(.trailing, 16)
            .padding(.bottom, controlsVisible ? bottomControlsHeight + 16 : 64)
        }
    }

    private var chaptersListPanel: some View {
        let chapters = availableChapters
        let current = PlaybackChapterCatalogPolicy.activeChapter(
            in: chapters,
            at: session.currentTimeSeconds
        )
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                        let isActive = chapter.id == current?.id
                        Button {
                            guard acceptsTrackAndSeek() else { return }
                            seekToAbsoluteSeconds(chapter.startSeconds)
                            dismissPanel()
                            revealControls()
                        } label: {
                            HStack(spacing: 12) {
                                Text(chapter.formattedStartTime)
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(isActive ? AppTheme.accent : .secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        (isActive ? AppTheme.accent : Color.white).opacity(0.14),
                                        in: RoundedRectangle(cornerRadius: 5)
                                    )
                                Text(chapter.displayTitle)
                                    .font(.subheadline.weight(isActive ? .semibold : .regular))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                if isActive {
                                    Image(systemName: "play.fill")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .frame(minHeight: 44)
                            .background(isActive ? AppTheme.accent.opacity(0.12) : Color.clear)
                            .contentShape(Rectangle())
                        }
                        .id(chapter.id)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("playback.chapter.\(index)")
                        .accessibilityAddTraits(isActive ? .isSelected : [])
                        if index < chapters.count - 1 {
                            Divider().padding(.leading, 16)
                        }
                    }
                }
            }
            .onAppear {
                if let currentID = current?.id {
                    proxy.scrollTo(currentID, anchor: .center)
                }
            }
        }
        .accessibilityIdentifier("playback.chaptersList")
    }

    @ViewBuilder
    private var episodesListPanel: some View {
        let items = episodeNavigation?.episodes ?? []
        if isLoadingEpisodeNavigation && items.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                Text("player.episodes.loading")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 140)
            .padding(20)
        } else {
            let options = items.map(\.option)
            let sections = PlaybackEpisodeCatalogPolicy.seasons(from: options)
            let activeSection = sections.first(where: { $0.seasonNumber == selectedSeasonNumber })
                ?? sections.first(where: { $0.episodes.contains(where: \.isCurrent) })
                ?? sections.first
            VStack(spacing: 0) {
                if sections.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(sections) { section in
                                let isSelected = section.id == activeSection?.id
                                Button(section.title) {
                                    selectedSeasonNumber = section.seasonNumber
                                    revealControls()
                                }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .frame(height: 30)
                                .background(
                                    isSelected ? AppTheme.accent : Color.white.opacity(0.1),
                                    in: RoundedRectangle(cornerRadius: 6)
                                )
                                .accessibilityIdentifier("playback.season.\(section.id)")
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    }
                    Divider()
                }
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            let episodes = activeSection?.episodes ?? []
                            ForEach(episodes) { episode in
                                Button {
#if DEBUG
                                    (session as? GreenfieldPlaybackControls)?.event("episode_row_activated", metrics: [
                                        "episodeCode": episode.shortCode ?? "unknown",
                                        "isCurrent": String(episode.isCurrent),
                                        "episodeChangeInProgress": String(episodeChangeInProgress),
                                        "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime)
                                    ])
#endif
                                    if episode.isCurrent {
                                        dismissPanel()
                                        revealControls()
                                        return
                                    }
                                    // Keep the same list and scroll position
                                    // available until the new plan takes over.
                                    selectEpisode?(episode.id)
                                    revealControls()
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack(spacing: 6) {
                                                if let code = episode.shortCode {
                                                    Text(code)
                                                        .font(.caption2.monospacedDigit().weight(.semibold))
                                                        .foregroundStyle(episode.isCurrent ? AppTheme.accent : .secondary)
                                                }
                                                if episode.isCurrent {
                                                    Text("player.episodes.current")
                                                        .font(.caption2.weight(.semibold))
                                                        .padding(.horizontal, 6)
                                                        .padding(.vertical, 1)
                                                        .background(AppTheme.accent.opacity(0.24), in: Capsule())
                                                        .foregroundStyle(AppTheme.accent)
                                                } else if episode.isPlayed {
                                                    Text("player.episodes.played")
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                }
                                            }
                                            Text(episode.title)
                                                .font(.subheadline.weight(episode.isCurrent ? .semibold : .regular))
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                            if let progress = episode.progress, progress > 0, progress < 0.98 {
                                                ProgressView(value: progress)
                                                    .tint(episode.isCurrent ? AppTheme.accent : .white.opacity(0.65))
                                                    .frame(maxWidth: 180)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        if let duration = episode.durationSeconds {
                                            Text(PlaybackChapter.formatTime(duration))
                                                .font(.caption.monospacedDigit())
                                                .foregroundStyle(.secondary)
                                        }
                                        if episode.isCurrent {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(AppTheme.accent)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .frame(minHeight: 48)
                                    .background(episode.isCurrent ? AppTheme.accent.opacity(0.12) : Color.clear)
                                    .contentShape(Rectangle())
                                }
                                .id(episode.id)
                                .buttonStyle(.plain)
                                .disabled(selectEpisode == nil)
                                .accessibilityIdentifier("playback.episode.\(episode.id)")
                                if episode.id != episodes.last?.id {
                                    Divider().padding(.leading, 16)
                                }
                            }
                        }
                    }
                    .onAppear {
                        if selectedSeasonNumber == nil,
                           let currentSeason = sections.first(where: { $0.episodes.contains(where: \.isCurrent) })?.seasonNumber {
                            selectedSeasonNumber = currentSeason
                        }
                        if let currentID = activeSection?.episodes.first(where: \.isCurrent)?.id {
                            proxy.scrollTo(currentID, anchor: .center)
                        }
                    }
                }
            }
            .accessibilityIdentifier("playback.episodesList")
        }
    }

    private var currentQualityOption: MediaPlaybackQualityOption? {
        let activeID = request.selectedQualityID ?? "auto"
        return request.qualityOptions.first { $0.id == activeID }
            ?? request.qualityOptions.first { $0.id == "auto" }
    }

    private var currentQualityBadgeText: String {
        guard let option = currentQualityOption else { return NSLocalizedString("player.quality.auto", comment: "") }
        return option.title
    }

    private var currentPlaybackModeLabel: String {
        if request.streamBitrateCeiling != nil || request.fileExtensionHint == "m3u8" {
            return "转码"
        }
        return "直连"
    }

    private func showQualitySwitchBanner(_ text: String, autoDismissSeconds: Double? = nil) {
        qualitySwitchBannerTask?.cancel()
        qualitySwitchBannerTask = nil
        withAnimation(.easeInOut(duration: 0.18)) {
            qualitySwitchBannerText = text
        }
        guard let autoDismissSeconds else { return }
        qualitySwitchBannerTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(autoDismissSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.22)) {
                qualitySwitchBannerText = nil
            }
        }
    }

    private var qualityList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: currentPlaybackModeLabel == "转码" ? "arrow.triangle.2.circlepath" : "bolt.horizontal.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("当前：\(currentQualityBadgeText) · \(currentPlaybackModeLabel)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                Divider()
                ForEach(request.qualityOptions) { option in
                    Button {
                        let targetLabel = option.detail.map { "\(option.title) (\($0))" } ?? option.title
                        if (request.selectedQualityID ?? "auto") != option.id {
                            showQualitySwitchBanner("正在切换到 \(targetLabel)…", autoDismissSeconds: 8.0)
                        }
                        qualityChange?(
                            option.id,
                            runtimeStateForSourceChange()
                        )
                        dismissPanel()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: (request.selectedQualityID ?? "auto") == option.id
                                  ? "checkmark.circle.fill"
                                  : "circle")
                                .foregroundStyle((request.selectedQualityID ?? "auto") == option.id
                                                 ? AppTheme.accent
                                                 : .secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.title)
                                    .font(.subheadline)
                                if let detail = option.detail {
                                    Text(detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 8)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 42)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playback.qualityOption.\(option.id)")
                    .accessibilityAddTraits((request.selectedQualityID ?? "auto") == option.id ? .isSelected : [])
                    if option.id != request.qualityOptions.last?.id {
                        Divider().padding(.leading, 44)
                    }
                }
            }
        }
        .accessibilityIdentifier("playback.qualityList")
    }

    private var currentAudioTrackID: Int32 {
        sourceTrackChange == nil ? session.selectedAudioTrackID : Int32(clamping: selectedSourceAudioTrackID ?? -1)
    }

    private var audioTrackOptions: [VLCPlayerTrackOption] {
        let tracks = sourceTrackChange == nil
            ? session.audioTracks.map { VLCPlayerTrackOption(id: $0.id, name: $0.name) }
            : request.sourceAudioTracks.map { VLCPlayerTrackOption(id: Int32(clamping: $0.id), name: $0.name) }
        return tracks.enumerated().map { index, track in
            let name = track.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let heading = String(localized: "音轨 \(index + 1)")
            return VLCPlayerTrackOption(id: track.id, name: name.isEmpty ? heading : heading + " · " + name)
        }
    }

    private var availableAudioTrackCount: Int {
        sourceTrackChange == nil ? session.audioTracks.count : request.sourceAudioTracks.count
    }

    private var showsPictureInPictureControl: Bool {
        useSystemPlayer != nil
    }

    private func recordControlsLockChange(locked: Bool) {
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.controls_lock_changed",
            details: ["locked": locked ? "yes" : "no"]
        )
    }

    private var availableSubtitleTrackCount: Int {
        sourceTrackChange == nil
            ? max(session.subtitleTracks.count - 1, 0)
            : request.sourceSubtitleTracks.count
    }

    private var hasSelectedSubtitle: Bool {
        sourceTrackChange == nil
            ? session.selectedSubtitleTrackID >= 0
            : selectedSourceSubtitleTrackID != nil
    }

    private var settingsPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("player.speed")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(playbackRates, id: \.self) { rate in
                            Button(playbackRateLabel(rate)) {
                                session.setPlaybackRate(rate)
                                revealControls()
                            }
                            .buttonStyle(.plain)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(
                                abs(session.playbackRate - rate) < 0.01
                                    ? AppTheme.accent
                                    : Color.white.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                        }
                    }
                }

                if session.supportsPictureMode {
                    Text("player.picture_mode")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("player.picture_mode", selection: Binding(
                        get: { session.pictureMode },
                        set: { mode in
                            applyPictureMode(mode)
                            revealControls()
                        }
                    )) {
                        ForEach(VideoPictureMode.allCases) { mode in
                            Text(LocalizedStringKey(mode.localizationKey)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("playback.pictureMode.picker")
                    Text(LocalizedStringKey(session.pictureMode.hintLocalizationKey))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("player.orientation")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 0) {
                    ForEach(PlayerOrientationMode.allCases) { mode in
                        Button {
                            orientationMode = mode
                            PlayerOrientationController.applyPlayerOrientationMode(mode)
                            DiagnosticLogStore.shared.record(
                                .info,
                                categoryKey: "diagnostics.category.media",
                                messageKey: "diagnostics.media.orientation_changed",
                                details: ["mode": mode.rawValue]
                            )
                            revealControls()
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: mode.systemImage)
                                Text(mode.localizationKey)
                                    .font(.caption2)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(
                                orientationMode == mode
                                    ? Color.white.opacity(0.18)
                                    : Color.clear
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("playback.orientation.\(mode.rawValue)")
                        .accessibilityAddTraits(orientationMode == mode ? .isSelected : [])
                    }
                }
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                .clipShape(RoundedRectangle(cornerRadius: 6))

                VideoSleepTimerPanelSection(onSelect: revealControls)

                if !availableChapters.isEmpty || request.episodeNavigationLoader != nil {
                    Divider()
                }

                if !availableChapters.isEmpty {
                    panelCommand(
                        titleKey: "player.chapters",
                        systemImage: "list.bullet.rectangle"
                    ) {
                        presentPanel(.chapters)
                    }
                    .accessibilityIdentifier("playback.settings.chapters")
                }

                if episodeNavigation?.introContext != nil {
                    panelCommand(titleKey: "player.intro", systemImage: "flag") {
                        presentPanel(.intro)
                    }
                    .accessibilityIdentifier("playback.intro.editor")
                    panelCommand(titleKey: "player.credits", systemImage: "film") {
                        presentPanel(.credits)
                    }
                    .accessibilityIdentifier("playback.credits.editor")
                }

                if request.episodeNavigationLoader != nil {
                    panelCommand(
                        titleKey: "player.episodes",
                        systemImage: "rectangle.stack"
                    ) {
                        toggleEpisodePanel(from: "settings")
                    }
                }

                if canSeek || showsPictureInPictureControl || request.allowsExternalHandoff {
                    Divider()
                }

                if canSeek {
                    panelCommand(
                        titleKey: "player.play_from_beginning",
                        systemImage: PlaybackControlDesign.restartSymbol
                    ) {
                        commitSeek(to: 0)
                        if !session.isPlaying {
                            session.togglePlayback()
                        }
                        dismissPanel()
                        revealControls()
                    }
                }

                if showsPictureInPictureControl {
                    panelCommand(
                        titleKey: "player.picture_in_picture",
                        systemImage: "pip.enter"
                    ) {
                        dismissPanel()
                        if let useSystemPlayer {
                            useSystemPlayer(
                                runtimeStateForSourceChange(),
                                true
                            )
                        } else {
                            showPiPUnavailableHint = true
                        }
                    }
                }

                if request.allowsExternalHandoff {
                    panelCommand(
                        titleKey: "devices.files.open_external",
                        systemImage: "arrow.up.forward.app"
                    ) {
                        dismissPanel()
                        session.pauseForExternalHandoff()
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 300_000_000)
                            openExternal()
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func trackList(
        tracks: [VLCPlayerTrackOption],
        selectedID: Int32,
        select: @escaping (Int32) -> Void
    ) -> some View {
        ScrollView {
            trackRows(tracks: tracks, selectedID: selectedID, select: select)
        }
    }

    private func trackRows(
        tracks: [VLCPlayerTrackOption],
        selectedID: Int32?,
        accessibilityID: ((VLCPlayerTrackOption) -> String)? = nil,
        select: @escaping (Int32) -> Void
    ) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(tracks, id: \.id) { track in
                let isSelected = selectedID == track.id
                Button {
                    select(track.id)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isSelected ? AppTheme.accent : .secondary)
                        Text(track.name)
                            .font(.subheadline)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                        Spacer(minLength: 8)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(accessibilityID?(track) ?? "playback.track.\(track.id)")
                .accessibilityValue(isSelected ? "已选择" : "未选择")
                .accessibilityAddTraits(isSelected ? .isSelected : [])

                if track.id != tracks.last?.id {
                    Divider().padding(.leading, 44)
                }
            }
        }
    }

    private var subtitleDelayVideoKey: String {
        PlaybackSubtitleDelayStore.videoKey(
            localResumeKey: request.localResumeKey,
            sourceRawValue: request.source.rawValue,
            title: request.title
        )
    }

    private func applyVideoSubtitleDelay(_ delay: Double) {
        let normalized = PlaybackSubtitleDelayStore.clampedDelay(delay)
        subtitleDelaySeconds = normalized
        subtitleOverlayModel.setDelay(normalized)
        session.setSubtitleDelay(normalized)
    }

    private var subtitleVerticalOffsetLabel: String {
        let percent = Int((subtitleAppearance.appearance.verticalOffsetFraction * 100).rounded())
        if percent == 0 {
            return NSLocalizedString("player.subtitles.position.standard", comment: "")
        }
        if percent > 0 {
            return String.localizedStringWithFormat(
                NSLocalizedString("player.subtitles.position.up %lld", comment: ""),
                percent
            )
        }
        return String.localizedStringWithFormat(
            NSLocalizedString("player.subtitles.position.down %lld", comment: ""),
            abs(percent)
        )
    }

    private enum SubtitlePanelTab: String {
        case tracks
        case tuning
    }

    private func subtitlePanelTabBar(compact: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach([(SubtitlePanelTab.tracks, "player.subtitles.tab.tracks"),
                     (SubtitlePanelTab.tuning, "player.subtitles.tab.tuning")], id: \.0.rawValue) { tab, titleKey in
                let selected = subtitlePanelTab == tab
                Button {
                    subtitlePanelTab = tab
                    revealControls()
                } label: {
                    Text(LocalizedStringKey(titleKey))
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            selected ? AppTheme.accent : Color.white.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 6)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("playback.subtitles.tab.\(tab.rawValue)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, compact ? 2 : 6)
    }

    private var subtitleTuningSection: some View {
        let appearance = subtitleAppearance.appearance
        let row = accessoryTextSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 8))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("player.subtitles.size")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                if appearance.scalePreset != .standard {
                    Button("action.reset") {
                        subtitleAppearance.setScalePreset(.standard)
                        revealControls()
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playback.subtitles.size.reset")
                }
            }

            row {
                ForEach(PlaybackSubtitleScalePreset.allCases) { preset in
                    let selected = appearance.scalePreset == preset
                    Button {
                        subtitleAppearance.setScalePreset(preset)
                        revealControls()
                    } label: {
                        Text(LocalizedStringKey(preset.localizationKey))
                            .font(.caption.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(
                                selected ? AppTheme.accent : Color.white.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playback.subtitles.size.\(preset.rawValue)")
                }
            }

            HStack {
                Text("player.subtitles.position")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                if abs(appearance.verticalOffsetFraction) > 0.001 {
                    Button("action.reset") {
                        subtitleAppearance.resetVerticalOffset()
                        revealControls()
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playback.subtitles.position.reset")
                }
            }

            row {
                Button {
                    subtitleAppearance.stepVerticalOffset(by: -PlaybackSubtitleAppearance.verticalOffsetStep)
                    revealControls()
                } label: {
                    Label("player.subtitles.position.lower", systemImage: "arrow.down")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .disabled(appearance.verticalOffsetFraction <= PlaybackSubtitleAppearance.verticalOffsetRange.lowerBound + 0.001)
                .accessibilityIdentifier("playback.subtitles.position.down")

                Text(subtitleVerticalOffsetLabel)
                    .font(.caption.monospacedDigit().weight(.medium))
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("playback.subtitles.position.value")
                    .accessibilityLabel(Text("player.subtitles.position"))
                    .accessibilityValue(subtitleVerticalOffsetLabel)

                Button {
                    subtitleAppearance.stepVerticalOffset(by: PlaybackSubtitleAppearance.verticalOffsetStep)
                    revealControls()
                } label: {
                    Label("player.subtitles.position.raise", systemImage: "arrow.up")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .disabled(appearance.verticalOffsetFraction >= PlaybackSubtitleAppearance.verticalOffsetRange.upperBound - 0.001)
                .accessibilityIdentifier("playback.subtitles.position.up")
            }

            HStack {
                Text("player.subtitles.delay")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                if abs(subtitleDelaySeconds) >= 0.01 {
                    Button("action.reset") {
                        subtitleDelayStore.setDelay(0, forVideoKey: subtitleDelayVideoKey)
                        applyVideoSubtitleDelay(0)
                        revealControls()
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playback.subtitles.delay.reset")
                }
            }

            row {
                Button {
                    let updated = subtitleDelayStore.stepDelay(
                        forVideoKey: subtitleDelayVideoKey,
                        by: -PlaybackSubtitleDelayStore.stepSeconds
                    )
                    applyVideoSubtitleDelay(updated)
                    revealControls()
                } label: {
                    Text("player.subtitles.delay.step_earlier")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .disabled(subtitleDelaySeconds <= PlaybackSubtitleDelayStore.delayRange.lowerBound + 0.01)
                .accessibilityIdentifier("playback.subtitles.delay.earlier")

                let delayText = PlaybackSubtitleDelayStore.formattedDelay(subtitleDelaySeconds)
                Text(delayText)
                    .font(.caption.monospacedDigit().weight(.medium))
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("playback.subtitles.delay.value")
                    .accessibilityLabel(Text("player.subtitles.delay"))
                    .accessibilityValue(delayText)

                Button {
                    let updated = subtitleDelayStore.stepDelay(
                        forVideoKey: subtitleDelayVideoKey,
                        by: PlaybackSubtitleDelayStore.stepSeconds
                    )
                    applyVideoSubtitleDelay(updated)
                    revealControls()
                } label: {
                    Text("player.subtitles.delay.step_later")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .disabled(subtitleDelaySeconds >= PlaybackSubtitleDelayStore.delayRange.upperBound - 0.01)
                .accessibilityIdentifier("playback.subtitles.delay.later")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func panelCommand(
        titleKey: LocalizedStringKey,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(titleKey, systemImage: systemImage)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func panelTitle(_ panel: VLCPlayerPanel) -> LocalizedStringKey {
        switch panel {
        case .settings: return "player.more_controls"
        case .audio: return "player.audio_tracks"
        case .subtitles: return "player.subtitles"
        case .quality: return "player.quality"
        case .chapters: return "player.chapters"
        case .episodes: return "player.episodes"
        case .intro: return "player.intro"
        case .credits: return "player.credits"
        }
    }

    private func panelSystemImage(_ panel: VLCPlayerPanel) -> String {
        switch panel {
        case .settings: return "gearshape"
        case .audio: return "waveform"
        case .subtitles: return "captions.bubble"
        case .quality: return "4k.tv"
        case .chapters: return "list.bullet.rectangle"
        case .episodes: return "rectangle.stack"
        case .intro: return "flag"
        case .credits: return "film"
        }
    }

    private func controlButton(
        systemImage: String,
        accessibilityKey: String,
        emphasized: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: emphasized ? 26 : 20, weight: emphasized ? .semibold : .regular))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(NastartPlaybackButtonStyle())
        .accessibilityLabel(Text(LocalizedStringKey(accessibilityKey)))
    }

    private func playerChromeButton(
        systemImage: String,
        accessibilityKey: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(NastartPlaybackButtonStyle(chrome: true))
        .fixedSize()
        .foregroundStyle(.white)
        .accessibilityLabel(Text(LocalizedStringKey(accessibilityKey)))
    }

    private enum ControlsInput: String {
        case touch, accessibility
    }

    private func toggleControls(from input: ControlsInput) {
        guard !controlsLocked else { return }
        let wasVisible = controlsVisible
        let dismissedPanel = activePanel != nil
        if dismissedPanel {
            dismissPanel()
        } else if wasVisible {
            withAnimation(.easeInOut(duration: 0.2)) {
                controlsVisible = false
            }
        } else {
            revealControls(keepVisibleLonger: true)
        }
#if DEBUG
        (session as? GreenfieldPlaybackControls)?.event("controls_toggle", metrics: [
            "input": input.rawValue,
            "wasVisible": String(wasVisible),
            "visible": String(controlsVisible),
            "dismissedPanel": String(dismissedPanel)
        ])
#endif
    }

    private func toggleEpisodePanel(from source: String) {
        let wasOpen = activePanel == .episodes
        let keepOpen = wasOpen && episodeChangeInProgress
#if DEBUG
        (session as? GreenfieldPlaybackControls)?.event("episode_menu_activated", metrics: [
            "source": source,
            "action": keepOpen ? "keepOpen" : (wasOpen ? "close" : "open"),
            "episodeChangeInProgress": String(episodeChangeInProgress),
            "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime)
        ])
#endif
        if keepOpen { revealControls() }
        else { presentPanel(.episodes) }
    }

    private func presentPanel(_ panel: VLCPlayerPanel) {
        if activePanel == panel {
            dismissPanel()
            return
        }
        if activePanel == nil { accessoryOrigin = panel }
        withAnimation(.easeInOut(duration: 0.2)) {
            controlsVisible = true
            activePanel = panel
        }
        controlsRevision += 1
    }

    private func dismissPanel() {
        withAnimation(.easeInOut(duration: 0.2)) {
            activePanel = nil
            controlsVisible = true
        }
        controlsRevision += 1
        if let accessoryOrigin {
            accessoryFocus = accessoryOrigin
            self.accessoryOrigin = nil
        }
    }

    private var playbackRates: [Float] { PlaybackControlDesign.rates }

    private func playbackRateLabel(_ rate: Float) -> String {
        switch rate {
        case 0.5: return "0.5x"
        case 0.75: return "0.75x"
        case 1: return "1x"
        case 1.25: return "1.25x"
        case 1.5: return "1.5x"
        case 2: return "2x"
        default: return "\(rate)x"
        }
    }

    private func applyPictureMode(_ mode: VideoPictureMode) {
        session.setPictureMode(mode)
        if activePanel == nil {
            showGestureHUD(.pictureMode(mode))
        }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.picture_mode_changed",
            details: ["mode": mode.rawValue]
        )
    }

    private func handleDoubleTap(at location: CGPoint, playerSize: CGSize) {
        if activePanel != nil {
            dismissPanel()
            return
        }
        guard session.errorMessage == nil,
              let action = VideoPlayerGesturePolicy.doubleTapAction(at: location.x, playerWidth: playerSize.width) else {
            return
        }
        switch action {
        case .togglePlayPause:
            let willPlay = !session.isPlaying
            session.togglePlayback()
            showGestureHUD(.playbackState(isPlaying: willPlay), animated: true)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if controlsVisible {
                revealControls()
            }
        case .seek(let zone):
            guard canSeek else { return }
            let now = ProcessInfo.processInfo.systemUptime
            let accumulated = VideoPlayerGesturePolicy.accumulatedDoubleTapDelta(
                previousDelta: doubleTapDeltaSeconds == 0 ? nil : doubleTapDeltaSeconds,
                zone: zone,
                lastTapAt: doubleTapLastAt,
                now: now
            )
            let baseSeconds = (doubleTapLastAt.map { now - $0 <= 0.9 } == true)
                ? doubleTapPendingTargetSeconds
                : nil
            let targetSeconds = jump(by: zone.deltaSeconds, baseSeconds: baseSeconds)
            doubleTapZone = zone
            doubleTapDeltaSeconds = accumulated
            doubleTapLastAt = now
            doubleTapPendingTargetSeconds = targetSeconds
            doubleTapHUDRevision += 1
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if controlsVisible {
                revealControls()
            }
        }
    }

    private func updatePlayerGesture(_ value: DragGesture.Value, playerSize: CGSize) {
        guard session.errorMessage == nil, !dragRejected else { return }
        if panMode == nil {
            guard VideoPlayerGesturePolicy.allowsDragStart(
                location: value.startLocation,
                playerSize: playerSize,
                controlsVisible: controlsVisible,
                topBarExclusion: topControlsHeight,
                bottomBarExclusion: bottomControlsHeight,
                panelOpen: activePanel != nil
            ) else {
                dragRejected = true
                return
            }
            guard let mode = VideoPlayerGesturePolicy.panMode(
                startX: value.startLocation.x,
                translation: value.translation,
                playerWidth: playerSize.width
            ) else {
                return
            }
            if mode == .volume, !VideoPlayerGesturePolicy.allowsVolumeDrag(at: value.startLocation, playerSize: playerSize) {
                dragRejected = true
                return
            }
            if mode == .seeking, !controlsVisible, lastTimelineFrame.contains(value.startLocation) {
                // A drag on the last visible timeline must never turn into a relative seek.
                dragRejected = true
                recordSurfaceSeekInput(phase: "hiddenTimelineRevealed", target: nil)
                revealControls(keepVisibleLonger: true)
                return
            }
            panMode = mode
            switch mode {
            case .seeking:
                break
            case .brightness:
                let current = Double(UIScreen.main.brightness)
                brightnessGestureStart = current
                displayBrightness = current
                showGestureHUD(.brightness(current), animated: true)
            case .volume:
                let current = volumeController.currentSystemVolume
                volumeGestureStart = current
                displayVolume = current
                showGestureHUD(.volume(current), animated: true)
            }
        }

        guard activePanel == nil else { return }
        switch panMode {
        case .seeking:
            updateSeekGesture(value, playerWidth: playerSize.width)
        case .brightness:
            updateVerticalLevelGesture(value, playerHeight: playerSize.height, isVolume: false)
        case .volume:
            updateVerticalLevelGesture(value, playerHeight: playerSize.height, isVolume: true)
        case nil:
            break
        }
    }

    private func finishPlayerGesture() {
        dragRejected = false
        let completedMode = panMode
        panMode = nil
        switch completedMode {
        case .seeking:
            finishSeekGesture()
        case .brightness:
            brightnessGestureStart = nil
            hudRevision += 1
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.brightness_changed",
                details: [
                    "percent": "\(Int((displayBrightness * 100).rounded()))"
                ]
            )
        case .volume:
            volumeGestureStart = nil
            hudRevision += 1
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.volume_changed",
                details: [
                    "percent": "\(Int((displayVolume * 100).rounded()))"
                ]
            )
        case nil:
            break
        }
    }

    @ViewBuilder
    private func doubleTapFeedbackView(zone: VideoDoubleTapZone, deltaSeconds: Int, playerSize: CGSize) -> some View {
        let sign = deltaSeconds > 0 ? "+" : ""
        let horizontalOffset = playerSize.width * (zone == .rewind ? -0.25 : 0.25)
        VStack(spacing: 6) {
            Image(systemName: zone == .rewind ? "gobackward.10" : "goforward.10")
                .font(.title2.weight(.semibold))
            Text("\(sign)\(deltaSeconds)s")
                .font(.subheadline.monospacedDigit().weight(.semibold))
        }
        .foregroundStyle(.white)
        .frame(width: 84, height: 74)
        .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 10))
        .offset(x: horizontalOffset)
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    @ViewBuilder
    private func gestureHUDView(_ hud: VideoGestureHUD) -> some View {
        switch hud {
        case .brightness(let level):
            meterHUDView(symbol: "sun.max.fill", level: level)
        case .volume(let level):
            meterHUDView(symbol: volumeSymbol(for: level), level: level)
        case .pictureMode(let mode):
            VStack(spacing: 6) {
                Image(systemName: mode.systemImage)
                    .font(.title2)
                Text(LocalizedStringKey(mode.localizationKey))
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(minWidth: 100, minHeight: 78)
            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 10))
            .allowsHitTesting(false)
            .transition(.opacity)
        case .playbackState(let isPlaying):
            VStack(spacing: 6) {
                Image(systemName: isPlaying ? "play.fill" : "pause.fill")
                    .font(.title2.weight(.semibold))
                Text(LocalizedStringKey(isPlaying ? "player.play" : "player.pause"))
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(minWidth: 96, minHeight: 78)
            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 10))
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }

    private func meterHUDView(symbol: String, level: Double) -> some View {
        let clamped = min(max(level.isFinite ? level : 0, 0), 1)
        return VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title2)
            ProgressView(value: clamped)
                .tint(.white)
                .frame(width: 64)
            Text("\(Int((clamped * 100).rounded()))%")
                .font(.caption.monospacedDigit().weight(.semibold))
        }
        .foregroundStyle(.white)
        .frame(width: 96, height: 88)
        .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 10))
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    private func volumeSymbol(for level: Double) -> String {
        if level <= 0.01 { return "speaker.slash.fill" }
        if level < 0.34 { return "speaker.wave.1.fill" }
        if level < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }

    private func showGestureHUD(_ hud: VideoGestureHUD, animated: Bool = false) {
        activeHUD = hud
        if animated {
            withAnimation(.easeInOut(duration: 0.15)) {
                hudVisible = true
            }
        } else {
            hudVisible = true
        }
        hudRevision += 1
    }

    private func updateSeekGesture(_ value: DragGesture.Value, playerWidth: CGFloat) {
        guard
            canSeek,
            session.durationSeconds.isFinite,
            session.durationSeconds > 0,
            playerWidth > 0
        else {
            return
        }
        let startPosition = gestureStartPosition ?? session.position
        gestureStartPosition = startPosition
        let secondsPerPoint = min(max(session.durationSeconds / 7_200, 0.35), 1.2)
        let rawOffset = Double(value.translation.width) * secondsPerPoint
        let boundedOffset = min(max(rawOffset, -300), 300)
        let targetPosition = min(
            max(startPosition + boundedOffset / session.durationSeconds, 0),
            1
        )
        gestureTargetPosition = targetPosition
        controlsVisible = true
        controlsRevision += 1
    }

    private func finishSeekGesture() {
        defer {
            gestureStartPosition = nil
            gestureTargetPosition = nil
        }
        guard acceptsTrackAndSeek(), let targetPosition = gestureTargetPosition else { return }
        recordSurfaceSeekInput(phase: "surfaceDragEndedBeforeCommit", target: targetPosition * session.durationSeconds)
        commitSeek(to: targetPosition)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        revealControls()
    }

    private func recordSurfaceSeekInput(phase: String, target: Double?) {
        guard let traceID = request.playbackTraceID else { return }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.seek_input_boundary", details: [
                "playbackTraceID": traceID, "phase": phase, "input": "surfaceDrag",
                "durationSeconds": String(session.durationSeconds), "currentSeconds": String(session.currentTimeSeconds),
                "seekTargetSeconds": target.map { String($0) } ?? "none", "canSeek": String(canSeek),
                "uptimeSeconds": String(ProcessInfo.processInfo.systemUptime)
            ], retainForPlayback: true)
    }

    private static func formatPlayerTime(_ seconds: Double) -> String {
        let totalSeconds = max(Int(seconds.rounded(.down)), 0)
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let remainder = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainder)
        }
        return String(format: "%02d:%02d", minutes, remainder)
    }

    private var canSeek: Bool {
        acceptsTrackAndSeek() && (session.isSeekable || (serverSeek != nil && session.durationSeconds > 0))
    }

    private func commitSeek(to normalizedPosition: Double) {
        guard acceptsTrackAndSeek() else { return }
        let position = min(max(normalizedPosition, 0), 1)
        let targetSeconds = session.durationSeconds * position
        if serverSeek != nil, session.seek(toAbsoluteSeconds: targetSeconds) {
            return
        }
        guard let serverSeek else {
            session.seek(to: position)
            return
        }
        serverSeek(
            targetSeconds,
            runtimeStateForSourceChange()
        )
    }

    private func seekToAbsoluteSeconds(_ rawSeconds: Double) {
        guard acceptsTrackAndSeek(), rawSeconds.isFinite else { return }
        let duration = session.durationSeconds
        let upper = duration > 0 ? duration : rawSeconds
        let targetSeconds = min(max(rawSeconds, 0), upper)
        if let serverSeek {
            if session.seek(toAbsoluteSeconds: targetSeconds) {
                return
            }
            serverSeek(
                targetSeconds,
                runtimeStateForSourceChange()
            )
            return
        }
        if session.seek(toAbsoluteSeconds: targetSeconds) {
            return
        }
        if duration > 0 {
            session.seek(to: min(max(targetSeconds / duration, 0), 1))
        }
    }

    @discardableResult
    private func jump(by seconds: Int, baseSeconds: Double? = nil) -> Double? {
        guard acceptsTrackAndSeek() else { return nil }
        let startSeconds = baseSeconds ?? session.currentTimeSeconds
        let rawTarget = startSeconds + Double(seconds)
        let targetSeconds: Double
        if session.durationSeconds.isFinite, session.durationSeconds > 0 {
            targetSeconds = min(max(rawTarget, 0), session.durationSeconds)
        } else {
            targetSeconds = max(rawTarget, 0)
        }
        if baseSeconds != nil || serverSeek != nil, session.seek(toAbsoluteSeconds: targetSeconds) {
            return targetSeconds
        }
        guard let serverSeek else {
            session.jump(by: seconds)
            return targetSeconds
        }
        serverSeek(
            targetSeconds,
            runtimeStateForSourceChange()
        )
        return targetSeconds
    }

    private func updateVerticalLevelGesture(_ value: DragGesture.Value, playerHeight: CGFloat, isVolume: Bool) {
        guard playerHeight > 0 else { return }
        if isVolume {
            let start = volumeGestureStart ?? volumeController.currentSystemVolume
            volumeGestureStart = start
            let target = VideoPlayerGesturePolicy.volumeLevel(
                startValue: start,
                translationHeight: value.translation.height,
                playerHeight: playerHeight
            )
            displayVolume = target
            volumeController.applyVolume(target)
            showGestureHUD(.volume(target))
        } else {
            let start = brightnessGestureStart ?? Double(UIScreen.main.brightness)
            brightnessGestureStart = start
            let target = VideoPlayerGesturePolicy.clampedLevel(
                startValue: start,
                translationHeight: value.translation.height,
                playerHeight: playerHeight
            )
            displayBrightness = target
            UIScreen.main.brightness = CGFloat(target)
            showGestureHUD(.brightness(target))
        }
    }

    private func revealControls() {
        revealControls(keepVisibleLonger: false)
    }

    private func revealControls(keepVisibleLonger: Bool) {
        controlsAutoHideDelayNanoseconds = keepVisibleLonger ? 8_000_000_000 : 4_500_000_000
        withAnimation(.easeInOut(duration: 0.2)) {
            controlsVisible = true
        }
        controlsRevision += 1
    }
}

#if canImport(MobileVLCKit)
private struct VLCPlayerSurface: UIViewRepresentable {
    let session: VLCMediaPlayerSession

    func makeCoordinator() -> Coordinator {
        Coordinator(session: session)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        session.attach(to: view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        session.attach(to: view)
    }

    static func dismantleUIView(_ view: UIView, coordinator: Coordinator) {
        coordinator.session?.detach(from: view)
    }

    final class Coordinator {
        weak var session: VLCMediaPlayerSession?

        init(session: VLCMediaPlayerSession) {
            self.session = session
        }
    }
}
#endif

private struct SystemPlayerController: UIViewControllerRepresentable {
    let player: AVPlayer
    let startPictureInPicture: Bool
    let onSeekCommitted: () -> Void
    let onPictureInPictureEvent: (String, Error?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.videoGravity = .resizeAspect
        context.coordinator.installGesture(on: controller)
        context.coordinator.installPictureInPicture(on: controller)
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        context.coordinator.parent = self
        if controller.player !== player {
            controller.player = player
        }
        // The representable can be created before AVPlayerViewController has
        // its final bounds.  A zero-sized auxiliary layer is still eligible
        // for PiP, so AVPictureInPictureController may report success while
        // capturing a black frame. Keep the PiP source layer in sync with the
        // actual controller bounds on every SwiftUI update.
        controller.view.layoutIfNeeded()
        context.coordinator.updatePictureInPictureLayerFrame(
            controller.view.bounds,
            player: player
        )
        context.coordinator.updatePictureInPictureRequest(startPictureInPicture)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate, AVPictureInPictureControllerDelegate {
        var parent: SystemPlayerController
        private weak var controller: AVPlayerViewController?
        private var gestureStartSeconds: Double?
        private var gestureTargetSeconds: Double?
        private var wasPlaying = false
        private var pictureInPictureController: AVPictureInPictureController?
        private var pictureInPictureLayer: AVPlayerLayer?
        private var pictureInPictureStartWorkItem: DispatchWorkItem?
        private var pictureInPictureStartRequested = false

        init(parent: SystemPlayerController) {
            self.parent = parent
        }

        func installGesture(on controller: AVPlayerViewController) {
            self.controller = controller
            let gesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            gesture.maximumNumberOfTouches = 1
            gesture.cancelsTouchesInView = false
            gesture.delegate = self
            controller.view.addGestureRecognizer(gesture)
        }

        func installPictureInPicture(on controller: AVPlayerViewController) {
            let layer = AVPlayerLayer(player: parent.player)
            layer.videoGravity = .resizeAspect
            // Keep this as a real rendered layer. A transparent auxiliary
            // layer can make AVPictureInPictureController report a successful
            // transition while capturing a black frame on iPadOS.
            layer.opacity = 1
            layer.frame = controller.view.bounds
            controller.view.layer.insertSublayer(layer, at: 0)
            pictureInPictureLayer = layer

            guard AVPictureInPictureController.isPictureInPictureSupported() else {
                parent.onPictureInPictureEvent("unavailable", nil)
                return
            }
            guard let pictureInPictureController = AVPictureInPictureController(playerLayer: layer) else {
                parent.onPictureInPictureEvent("unavailable", nil)
                return
            }
            pictureInPictureController.delegate = self
            self.pictureInPictureController = pictureInPictureController
            updatePictureInPictureRequest(parent.startPictureInPicture)
        }

        func updatePictureInPictureLayerFrame(_ frame: CGRect, player: AVPlayer) {
            pictureInPictureLayer?.player = player
            guard frame.width > 0, frame.height > 0 else { return }
            pictureInPictureLayer?.frame = frame
        }

        func updatePictureInPictureRequest(_ requested: Bool) {
            guard requested else { return }
            guard let pictureInPictureController,
                  !pictureInPictureController.isPictureInPictureActive,
                  !pictureInPictureStartRequested else {
                return
            }
            pictureInPictureStartRequested = true
            attemptPictureInPictureStart(controller: pictureInPictureController, remainingAttempts: 40)
        }

        private func attemptPictureInPictureStart(
            controller: AVPictureInPictureController,
            remainingAttempts: Int
        ) {
            guard remainingAttempts > 0,
                  !controller.isPictureInPictureActive else {
                pictureInPictureStartRequested = false
                if !controller.isPictureInPictureActive {
                    parent.onPictureInPictureEvent("unavailable", nil)
                }
                return
            }
            let ready = parent.player.currentItem?.status == .readyToPlay
                && (parent.player.currentItem?.presentationSize.width ?? 0) > 0
                && (parent.player.currentItem?.presentationSize.height ?? 0) > 0
                && pictureInPictureLayer?.isReadyForDisplay == true
                && (pictureInPictureLayer?.bounds.width ?? 0) > 0
                && (pictureInPictureLayer?.bounds.height ?? 0) > 0
            if ready, controller.isPictureInPicturePossible {
                parent.onPictureInPictureEvent("willStart", nil)
                controller.startPictureInPicture()
                return
            }
            pictureInPictureStartWorkItem?.cancel()
            let workItem = DispatchWorkItem { [weak self, weak controller] in
                guard let self, let controller else { return }
                self.attemptPictureInPictureStart(
                    controller: controller,
                    remainingAttempts: remainingAttempts - 1
                )
            }
            pictureInPictureStartWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: workItem)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard
                let pan = gestureRecognizer as? UIPanGestureRecognizer,
                let view = pan.view,
                playbackDuration > 0
            else {
                return false
            }
            let velocity = pan.velocity(in: view)
            return abs(velocity.x) > abs(velocity.y) * 1.2
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldReceive touch: UITouch
        ) -> Bool {
            var view = touch.view
            while let currentView = view, currentView !== controller?.view {
                if currentView is UIControl { return false }
                view = currentView.superview
            }
            return true
        }

        @objc
        private func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            let duration = playbackDuration
            guard duration > 0 else { return }

            switch gesture.state {
            case .began:
                let currentSeconds = parent.player.currentTime().seconds
                gestureStartSeconds = currentSeconds.isFinite ? max(currentSeconds, 0) : 0
                gestureTargetSeconds = gestureStartSeconds
                wasPlaying = parent.player.timeControlStatus == .playing
            case .changed:
                guard let startSeconds = gestureStartSeconds else { return }
                let translation = gesture.translation(in: view)
                guard abs(translation.x) > abs(translation.y) * 1.2 else { return }
                let secondsPerPoint = min(max(duration / 7_200, 0.35), 1.2)
                let offset = min(max(Double(translation.x) * secondsPerPoint, -300), 300)
                let target = min(max(startSeconds + offset, 0), duration)
                gestureTargetSeconds = target
            case .ended:
                commitSeek()
            case .cancelled, .failed:
                gestureStartSeconds = nil
                gestureTargetSeconds = nil
            default:
                break
            }
        }

        private func commitSeek() {
            defer {
                gestureStartSeconds = nil
                gestureTargetSeconds = nil
            }
            guard
                let startSeconds = gestureStartSeconds,
                let targetSeconds = gestureTargetSeconds,
                abs(targetSeconds - startSeconds) >= 0.5
            else {
                return
            }
            let targetTime = CMTime(seconds: targetSeconds, preferredTimescale: 600)
            parent.player.seek(
                to: targetTime,
                toleranceBefore: CMTime(seconds: 0.25, preferredTimescale: 600),
                toleranceAfter: CMTime(seconds: 0.25, preferredTimescale: 600)
            ) { [weak self] _ in
                guard let self, self.wasPlaying else { return }
                self.parent.player.play()
            }
            parent.onSeekCommitted()
        }

        private var playbackDuration: Double {
            guard let item = parent.player.currentItem else { return 0 }
            let seconds = item.duration.seconds
            guard seconds.isFinite, seconds > 0 else { return 0 }
            return seconds
        }

        func pictureInPictureControllerWillStartPictureInPicture(
            _ pictureInPictureController: AVPictureInPictureController
        ) {
            parent.onPictureInPictureEvent("willStart", nil)
        }

        func pictureInPictureControllerDidStartPictureInPicture(
            _ pictureInPictureController: AVPictureInPictureController
        ) {
            pictureInPictureStartRequested = false
            parent.onPictureInPictureEvent("didStart", nil)
        }

        func pictureInPictureController(
            _ pictureInPictureController: AVPictureInPictureController,
            failedToStartPictureInPictureWithError error: Error
        ) {
            pictureInPictureStartRequested = false
            parent.onPictureInPictureEvent("failed", error)
        }

        func pictureInPictureControllerWillStopPictureInPicture(
            _ pictureInPictureController: AVPictureInPictureController
        ) {
            parent.onPictureInPictureEvent("willStop", nil)
        }

        func pictureInPictureControllerDidStopPictureInPicture(
            _ pictureInPictureController: AVPictureInPictureController
        ) {
            pictureInPictureStartRequested = false
            parent.onPictureInPictureEvent("didStop", nil)
        }

        func pictureInPictureController(
            _ pictureInPictureController: AVPictureInPictureController,
            restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
        ) {
            parent.onPictureInPictureEvent("restore", nil)
            completionHandler(true)
        }
    }
}

private enum JellyfinEntryKind: String {
    case library
    case movie
    case series
    case episode
    case musicAlbum
    case audio
    case video
    case unknown
}

private struct JellyfinMediaTrack: Identifiable, Hashable {
    let index: Int
    let title: String
    let codec: String?
    let profile: String?
    let audioSpatialFormat: String?
    let isDefault: Bool
    let isForced: Bool

    var id: Int { index }
}

private struct JellyfinPlaybackSelection: Equatable {
    let audioStreamIndex: Int?
    let subtitleStreamIndex: Int?
}

private struct JellyfinPreparedPlayback {
    let resource: MediaPlaybackResource
    let externalHandoffResource: MediaPlaybackResource
    let playSessionID: String?
    let mediaSourceID: String?
    let playMethod: PlayMethod
    let mode: String
    let isPrivateNetworkRoute: Bool
    let allowsSelfSignedCertificates: Bool
    let playbackTraceID: String?
}

private struct JellyfinDirectPlaybackRoute {
    let url: URL
    let handoffURL: URL
    let source: String
    let allowsSelfSignedCertificates: Bool
    let isPrivateNetworkRoute: Bool
}

private struct JellyfinPlaybackBitrateDecision {
    let maximumBitrate: Int
    let directPlayMaximumBitrate: Int
    let isPrivateRoute: Bool
    let basis: String
    let networkKey: String
}

private struct JellyfinPersonEntry: Identifiable, Hashable {
    let id: String
    let imageItemID: String?
    let name: String
    let role: String?
    let type: String?
    let imageTag: String?
}

private struct JellyfinExternalLink: Identifiable, Hashable {
    let name: String
    let url: URL

    var id: String { url.absoluteString }
}

private struct JellyfinMediaEntry: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let overview: String
    let kind: JellyfinEntryKind
    let collectionType: String?
    let imageItemID: String
    let imageTag: String?
    let logoImageTag: String?
    let thumbImageTag: String?
    let backdropImageTag: String?
    let backdropImageTags: [String]
    let container: String?
    let mediaSourceID: String?
    let defaultAudioStreamIndex: Int?
    let preferredSubtitleStreamIndex: Int?
    let preferredSubtitleCodec: String?
    let audioTracks: [JellyfinMediaTrack]
    let subtitleTracks: [JellyfinMediaTrack]
    var progress: Double?
    var playbackPositionTicks: Int?
    var serverLastPlayedAt: Date? = nil
    var serverMarkedPlayed = false
    let runTimeTicks: Int?
    let seriesID: String?
    let seriesName: String?
    let seasonNumber: Int?
    let episodeNumber: Int?
    let chapters: [PlaybackChapter]
    let isFavorite: Bool
    let genres: [String]
    let communityRating: Double?
    let officialRating: String?
    let videoDescription: String?
    let audioDescription: String?
    let originalTitle: String?
    let tagline: String?
    let productionYear: Int?
    let premiereDate: Date?
    let people: [JellyfinPersonEntry]
    let studios: [String]
    let externalLinks: [JellyfinExternalLink]
    let mediaPath: String?
    let mediaSize: Int?
    let mediaBitrate: Int?
    let dolbyVideo: PlaybackDolbySourceInfo

    var isPlayable: Bool {
        [.movie, .episode, .audio, .video].contains(kind)
    }

    var effectivePlaybackProgress: Double? {
        guard let runTimeTicks, runTimeTicks > 0, let ticks = effectivePlaybackPositionTicks else {
            return nil
        }
        return Double(ticks) / Double(runTimeTicks)
    }

    var effectivePlaybackPositionTicks: Int? {
        if serverMarkedPlayed && playbackPositionTicks == nil { return 0 }
        return JellyfinResumePosition.serverTicks(position: playbackPositionTicks,
            duration: runTimeTicks, playedFraction: progress)
    }

}

private final class JellyfinCertificateTrustDelegate: NSObject, URLSessionDelegate {
    let trustedHost: String?
    let allowsSelfSignedCertificates: Bool

    init(trustedHost: String?, allowsSelfSignedCertificates: Bool) {
        self.trustedHost = trustedHost
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trustedHost,
           challenge.protectionSpace.host.caseInsensitiveCompare(trustedHost) != .orderedSame {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        guard
            allowsSelfSignedCertificates,
            let credential = CertificatePinStore.shared.credential(
                for: challenge,
                expectedHost: trustedHost,
                context: TLSPinDiagnosticsContext(stage: "jellyfinClient")
            )
        else {
            let shouldReject = allowsSelfSignedCertificates
                && challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust
            completionHandler(shouldReject ? .cancelAuthenticationChallenge : .performDefaultHandling, nil)
            return
        }
        completionHandler(.useCredential, credential)
    }
}

/// The identity request sends an endpoint's own token only to that endpoint.
/// Redirects are observations, never authorization to forward credentials.
final class JellyfinIdentityProbeDelegate: NSObject, URLSessionTaskDelegate {
    private let trust: JellyfinCertificateTrustDelegate

    init(host: String?, allowsSelfSignedCertificates: Bool) {
        trust = JellyfinCertificateTrustDelegate(trustedHost: host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates)
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        trust.urlSession(session, didReceive: challenge, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// Jellyfin can expose an ASS/SSA subtitle as an SRT endpoint, but the
/// returned bytes may still carry legacy Chinese encoding or styling that
/// MobileVLCKit renders as tofu on iOS.  Normalize only the problematic text
/// codecs to a local UTF-8 SRT; image subtitles and ordinary SRT tracks keep
/// their original path.
private enum JellyfinSubtitleNormalizer {
    private static let maximumSubtitleBytes = 16 * 1024 * 1024

    static func normalize(
        url: URL,
        sourceCodec: String?,
        allowsSelfSignedCertificates: Bool
    ) async -> URL? {
        let codec = sourceCodec?.lowercased()
        guard codec == "ass" || codec == "ssa" else { return nil }

        let delegate = JellyfinCertificateTrustDelegate(
            trustedHost: url.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
        )
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 12
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.allowsCellularAccess = true
        configuration.allowsExpensiveNetworkAccess = true
        configuration.waitsForConnectivity = true
        let session = URLSession(
            configuration: configuration,
            delegate: delegate,
            delegateQueue: nil
        )
        defer { session.invalidateAndCancel() }

        var request = URLRequest(url: url)
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode),
                  data.count <= maximumSubtitleBytes,
                  let decoded = decode(data),
                  let normalized = normalizeToSRT(decoded),
                  !normalized.isEmpty else {
                return nil
            }
            let cacheDirectory = FileManager.default.urls(
                for: .cachesDirectory,
                in: .userDomainMask
            )[0].appendingPathComponent("Nastart/Subtitles", isDirectory: true)
            try FileManager.default.createDirectory(
                at: cacheDirectory,
                withIntermediateDirectories: true
            )
            let outputURL = cacheDirectory.appendingPathComponent(
                "\(UUID().uuidString).jellyfin.utf8.srt"
            )
            guard let outputData = normalized.data(using: .utf8) else { return nil }
            try outputData.write(to: outputURL, options: .atomic)
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.subtitle_normalized",
                details: [
                    "source": DiagnosticLogStore.redactedURL(url),
                    "sourceCodec": codec ?? "-",
                    "encoding": detectedEncoding(data),
                    "bytes": "\(data.count)",
                    "format": "utf8-srt",
                    "convertedASS": decoded.lowercased().contains("[events]") ? "yes" : "no"
                ]
            )
            return outputURL
        } catch is CancellationError {
            return nil
        } catch {
            return nil
        }
    }

    private static func decode(_ data: Data) -> String? {
        if data.starts(with: [0xFF, 0xFE]) {
            return String(data: data, encoding: .utf16LittleEndian)
        }
        if data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16BigEndian)
        }
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            return String(data: data.dropFirst(3), encoding: .utf8)
        }
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }
        let gb18030 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        ))
        return String(data: data, encoding: gb18030)
            ?? String(data: data, encoding: .isoLatin1)
    }

    private static func detectedEncoding(_ data: Data) -> String {
        if data.starts(with: [0xFF, 0xFE]) { return "UTF-16LE" }
        if data.starts(with: [0xFE, 0xFF]) { return "UTF-16BE" }
        if data.starts(with: [0xEF, 0xBB, 0xBF]) { return "UTF-8-BOM" }
        if String(data: data, encoding: .utf8) != nil { return "UTF-8" }
        return "GB18030-or-ISO-8859-1"
    }

    private static func normalizeToSRT(_ value: String) -> String? {
        let normalized = value
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        if normalized.contains("-->") {
            // Jellyfin's ASS endpoint can return an SRT-shaped document while
            // retaining ASS override tags such as {\\blur3}. Strip those
            // tags even on the SRT-shaped path; otherwise VLC treats them as
            // literal subtitle text and CJK rendering falls back to tofu.
            return normalized
                .components(separatedBy: "\n")
                .map { assTextToPlainText($0) }
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
        }

        let lines = normalized.components(separatedBy: "\n")
        let formatLine = lines.first {
            $0.trimmingCharacters(in: .whitespaces).lowercased().hasPrefix("format:")
        }
        let formatFields = formatLine.map {
            String($0.drop { $0 != ":" }.dropFirst())
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        } ?? []
        guard let startIndex = formatFields.firstIndex(of: "start"),
              let endIndex = formatFields.firstIndex(of: "end"),
              let textIndex = formatFields.firstIndex(of: "text") else {
            return nil
        }

        var cues: [(start: String, end: String, text: String)] = []
        for line in lines {
            guard line.lowercased().hasPrefix("dialogue:") else { continue }
            let payload = String(line.drop { $0 != ":" }.dropFirst())
            let fields = payload.split(separator: ",", maxSplits: max(formatFields.count - 1, 0))
                .map(String.init)
            guard fields.indices.contains(startIndex),
                  fields.indices.contains(endIndex),
                  fields.indices.contains(textIndex),
                  let start = assTimestamp(fields[startIndex]),
                  let end = assTimestamp(fields[endIndex]) else { continue }
            let text = assTextToPlainText(fields[textIndex])
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            cues.append((start, end, text))
        }
        guard !cues.isEmpty else { return nil }
        return cues.enumerated().map { index, cue in
            "\(index + 1)\n\(cue.start) --> \(cue.end)\n\(cue.text)"
        }.joined(separator: "\n\n") + "\n"
    }

    private static func assTimestamp(_ value: String) -> String? {
        let fields = value.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
        guard fields.count == 3,
              let hours = Int(fields[0]),
              let minutes = Int(fields[1]) else { return nil }
        let secondParts = fields[2].split(separator: ".", maxSplits: 1).map(String.init)
        guard let seconds = Int(secondParts[0]), seconds < 60 else { return nil }
        let centiseconds = secondParts.count > 1
            ? Int(String(secondParts[1].prefix(2)).padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0
            : 0
        return String(format: "%02d:%02d:%02d,%03d", hours, minutes, seconds, centiseconds * 10)
    }

    private static func assTextToPlainText(_ value: String) -> String {
        var text = value
        while let start = text.firstIndex(of: "{") {
            guard let end = text[start...].firstIndex(of: "}") else { break }
            text.removeSubrange(start...end)
        }
        return text
            .replacingOccurrences(of: "\\N", with: "\n")
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\h", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Values are inherited only by this preparation's child tasks. Concurrent
/// playback/library tasks never observe a temporary global client or endpoint.
struct JellyfinPreparedContext: @unchecked Sendable {
    let client: JellyfinClient
    let endpoint: URL
    let owner: UUID
    let session: UUID
    let network: PlaybackNetworkSnapshot
    let primary: StoredJellyfinSession?
    let selected: StoredJellyfinSession?
    let selection: String
}

enum JellyfinPreparedContextScope {
    @TaskLocal static var current: JellyfinPreparedContext?
}

@MainActor
private final class JellyfinLibraryStore: ObservableObject {
    @Published private(set) var endpoint: URL
    private let configuredPlaybackEndpoint: URL?
    private var lanPlaybackRouteCache = JellyfinLANPlaybackRouteCache()
    private var verifiedLANRestoreIdentity: (endpoint: URL, serverID: String)?
    private var verifiedLANPlaybackEndpoint: URL? {
        lanPlaybackRouteCache.endpoint(on: PlaybackNetworkObserver.shared.snapshot())
    }
    private var lanPlaybackProbeRetryTask: Task<Void, Never>?
    private var lanPlaybackProbePolicy = JellyfinLANPlaybackProbePolicy()
    private var scopedPlaybackContext: JellyfinPreparedContext? {
        JellyfinPreparedContextScope.current.flatMap {
            $0.owner == playbackContextOwnerID ? $0 : nil
        }
    }
    var playbackEndpoint: URL? {
        scopedPlaybackContext?.endpoint ?? verifiedLANPlaybackEndpoint ?? configuredPlaybackEndpoint
    }
    let allowsSelfSignedCertificates: Bool

    @Published private(set) var isAuthenticated = false
    @Published private(set) var isLoading = true
    @Published private(set) var username = ""
    @Published private(set) var libraries: [JellyfinMediaEntry] = []
    @Published private(set) var continueWatching: [JellyfinMediaEntry] = []
    @Published private(set) var movies: [JellyfinMediaEntry] = []
    @Published private(set) var series: [JellyfinMediaEntry] = []
    @Published private(set) var recentlyAdded: [JellyfinMediaEntry] = []
    @Published private(set) var favorites: [JellyfinMediaEntry] = []
    @Published private(set) var favoriteItemIDs: Set<String> = []
    @Published var errorMessage: String?

    private let playbackContextOwnerID = UUID()
    private let playbackActivity = PlaybackActivityScope()
    private var responseScope = PlaybackResponseScope()
    private var client: JellyfinClient? {
        get { scopedPlaybackContext?.client ?? libraryClient }
        set { libraryClient = newValue }
    }
    private var libraryClient: JellyfinClient? {
        didSet {
            identityVerificationTask?.cancel()
            verifiedPrimaryIdentity = nil
            verifiedFallbackContext = nil
            responseScope.invalidateSession()
            playbackActivity.invalidate()
            playbackStopSnapshot = nil
        }
    }
    private var identityVerificationTask: Task<Void, Never>?
    private var verifiedPrimaryIdentity: (identity: JellyfinAuthenticatedIdentity,
        session: UUID, observedAt: Date)?
    private var verifiedFallbackContext: (context: JellyfinPreparedContext, observedAt: Date)?
    private var userID: String?
    /// The access token minted by the most recent silent re-authentication.
    /// If that token is rejected, the same stored password cannot produce a
    /// working token for it, so no second silent attempt is made for it.
    private var silentReauthMintedToken: String?
    private var silentReauthentication: (sessionID: UUID, task: Task<Bool, Never>)?
    private var didRestore = false
    private var awaitingRestoredLibrary = false
    private var restoredLibraryRejected = false
    private var restoredSessionModificationDate: Date?
    private var recoveringRestoredLibrary = false
    private var attemptedRejectedPublicRestore = false
    private var trustDelegate: JellyfinCertificateTrustDelegate?
    private let endpointCandidates: [URL]
    private var bitrateMeasurements: [String: (bitrate: Int, rawBitrate: Int, measuredAt: Date, wasMeasured: Bool, capacityQualified: Bool)] = [:]
    private var bitrateMeasurementTasks: [String: Task<Void, Never>] = [:]
    private var dsmSession: DSMSession?
    private var dsmSharedFolderPaths: [String]
    private var dsmPlaybackContextObserver: JellyfinDSMPlaybackContextObserver?
    private var unavailableDSMPlaybackPaths: [String: Date] = [:]
    @Published private(set) var playbackStopSnapshot: (itemID: String, position: Double, revision: UUID)?
    private var originalRouteWarmup: (itemID: String, startedAt: Date,
        endpoint: URL, network: String, task: Task<URL?, Never>)?

    init(
        endpoint: URL,
        playbackEndpoint: URL?,
        allowsSelfSignedCertificates: Bool,
        dsmSession: DSMSession? = nil,
        dsmSharedFolderPaths: [String] = [],
        fallbackEndpoints: [URL] = [],
        connectionStore: NASConnectionStore? = nil
    ) {
        self.endpoint = endpoint
        self.configuredPlaybackEndpoint = playbackEndpoint.flatMap(Self.originURL)
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.dsmSession = dsmSession
        self.dsmSharedFolderPaths = dsmSharedFolderPaths
        self.endpointCandidates = JellyfinSessionEndpointPolicy.candidates(
            from: [endpoint] + fallbackEndpoints
        )
        if let connectionStore {
            dsmPlaybackContextObserver = JellyfinDSMPlaybackContextObserver(
                connectionStore: connectionStore
            ) { [weak self] session in
                guard let self else { return }
                self.updateDSMPlaybackContext(
                    session: session, sharedFolderPaths: self.dsmSharedFolderPaths
                )
            }
        }
        // Start observing while the library opens, before the first Play tap.
        // NWPathMonitor's first update is asynchronous.
        _ = PlaybackNetworkObserver.shared
        Task { @MainActor [weak self] in
            await self?.refreshPlaybackRouteClassification()
            await self?.verifyLANPlaybackEndpoint()
        }
    }

    private func verifyLANPlaybackEndpoint() async {
        guard configuredPlaybackEndpoint == nil,
              verifiedLANPlaybackEndpoint == nil else {
            recordPlaybackRouteState(stage: "probeSkipped")
            return
        }
        let candidate = endpointCandidates.first(where: {
            NetworkHostClassifier.isPrivate($0.host) && $0.host != endpoint.host
        }) ?? Self.defaultLANPlaybackEndpoint(for: dsmSession?.endpoints.lanAddress)
        guard let candidate else {
            recordPlaybackRouteState(stage: "probeSkipped", reason: "noPrivateCandidate")
            return
        }
        let probeStartedAt = ProcessInfo.processInfo.systemUptime
        let probeNetwork = PlaybackNetworkObserver.shared.snapshot()
        recordPlaybackRouteState(stage: "probeStarted")
        defer {
            recordPlaybackRouteState(stage: "probeFinished", extra: [
                "probeMs": String(Int(max(ProcessInfo.processInfo.systemUptime - probeStartedAt, 0) * 1_000))
            ])
        }
        guard let publicID = await Self.publicServerID(at: endpoint) else {
            record("diagnostics.jellyfin.playback_route_probe", level: .info,
                   details: ["result": "publicInfoUnavailable"])
            scheduleLANPlaybackProbeRetry(publicID: nil, lanID: nil)
            return
        }
        guard let lanID = await Self.publicServerID(at: candidate) else {
            record("diagnostics.jellyfin.playback_route_probe", level: .info,
                   details: ["result": "lanInfoUnavailable",
                             "target": DiagnosticLogStore.redactedURL(candidate)])
            scheduleLANPlaybackProbeRetry(publicID: publicID, lanID: nil)
            return
        }
        guard lanPlaybackProbePolicy.evaluate(publicID: publicID, lanID: lanID) == .verified else {
            record("diagnostics.jellyfin.playback_route_probe", level: .warning,
                   details: ["result": "differentServer",
                             "target": DiagnosticLogStore.redactedURL(candidate)])
            return
        }
        lanPlaybackProbeRetryTask?.cancel()
        lanPlaybackProbeRetryTask = nil
        guard let origin = Self.originURL(for: candidate),
              lanPlaybackRouteCache.publish(origin, startedOn: probeNetwork,
                  current: PlaybackNetworkObserver.shared.snapshot()) else {
            recordPlaybackRouteState(stage: "probeDiscarded", reason: "networkPathChanged")
            return
        }
        verifiedLANRestoreIdentity = (origin, lanID)
        await refreshPlaybackRouteClassification()
        record("diagnostics.jellyfin.playback_route_verified", level: .info,
               details: ["route": "sameServerLAN", "target": DiagnosticLogStore.redactedURL(candidate)])
        _ = await recoverRejectedStoredSessionIfNeeded()
    }

    private func recordPlaybackRouteState(stage: String, reason: String? = nil,
                                          extra: [String: String] = [:]) {
        let network = PlaybackNetworkObserver.shared.snapshot()
        let selected = playbackEndpoint ?? endpoint
        let selection = scopedPlaybackContext?.selection ?? (verifiedLANPlaybackEndpoint != nil ? "verifiedSameServerLAN"
            : (configuredPlaybackEndpoint != nil ? "configuredPlaybackEndpoint" : "libraryEndpoint"))
        let details = [
            "stage": stage, "selection": selection, "reason": reason ?? selection,
            "network": network.cacheKey, "networkPathGeneration": String(network.pathGeneration),
            "selectedAddressKind": PlaybackConnectionContext.make(url: selected).addressKind.rawValue,
            "selectedScheme": selected.scheme ?? "-", "selectedPort": selected.port.map(String.init) ?? "default",
            "candidateCount": String(endpointCandidates.count),
            "hasPrivateCandidate": String(endpointCandidates.contains { NetworkHostClassifier.isPrivate($0.host) }),
            "hasDSMLANCandidate": String(Self.defaultLANPlaybackEndpoint(for: dsmSession?.endpoints.lanAddress) != nil),
            "retryCount": String(lanPlaybackProbePolicy.retryCount)
        ].merging(extra) { _, new in new }
        record("diagnostics.jellyfin.playback_route_state", level: .info, details: details)
    }

    private func scheduleLANPlaybackProbeRetry(publicID: String?, lanID: String?) {
        guard lanPlaybackProbeRetryTask == nil,
              case let .retryAfter(delay) = lanPlaybackProbePolicy.evaluate(
                publicID: publicID, lanID: lanID) else { return }
        lanPlaybackProbeRetryTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: delay)
            } catch {
                return
            }
            guard let self else { return }
            self.lanPlaybackProbeRetryTask = nil
            await self.verifyLANPlaybackEndpoint()
        }
    }

    private static func defaultLANPlaybackEndpoint(for dsmLAN: URL?) -> URL? {
        guard let host = dsmLAN?.host, NetworkHostClassifier.isPrivate(host) else { return nil }
        var components = URLComponents()
        components.scheme = "http"
        components.host = host
        components.port = 8096
        return components.url
    }

    private static func publicServerID(at endpoint: URL, rejectsRedirects: Bool = false) async -> String? {
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else { return nil }
        let base = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.path = (base.isEmpty ? "" : "/\(base)") + "/System/Info/Public"
        components.query = nil
        components.fragment = nil
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        let session: URLSession
        if rejectsRedirects {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForResource = 5
            session = URLSession(configuration: configuration,
                delegate: JellyfinIdentityProbeDelegate(host: url.host, allowsSelfSignedCertificates: false),
                delegateQueue: nil)
        } else {
            session = .shared
        }
        defer { if rejectsRedirects { session.invalidateAndCancel() } }
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = object["Id"] as? String, !id.isEmpty else { return nil }
        return id
    }

    func updateDSMPlaybackContext(
        session: DSMSession?,
        sharedFolderPaths: [String]
    ) {
        let normalizedSharedFolderPaths = Array(Set(sharedFolderPaths)).sorted()
        guard dsmSession?.sid != session?.sid
            || dsmSession?.baseURL != session?.baseURL
            || dsmSession?.endpoints != session?.endpoints
            || dsmSharedFolderPaths != normalizedSharedFolderPaths else {
            return
        }
        dsmSession = session
        dsmSharedFolderPaths = normalizedSharedFolderPaths
        unavailableDSMPlaybackPaths.removeAll()
        Task { await verifyLANPlaybackEndpoint() }
    }

    nonisolated private static func originURL(for url: URL) -> URL? {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.path = ""
        components.query = nil
        components.fragment = nil
        return components.url
    }

    func restoreIfNeeded() async {
        guard !didRestore else { return }
        didRestore = true
        var candidates = endpointCandidates
        if let verifiedLANPlaybackEndpoint, !candidates.contains(verifiedLANPlaybackEndpoint) {
            candidates.append(verifiedLANPlaybackEndpoint)
        }
        let storedCandidates = candidates.compactMap {
            KeychainStore.shared.loadJellyfinRestoreCandidate(endpoint: $0)
        }
        let selected = JellyfinSessionEndpointPolicy.preferredSavedSession(storedCandidates)
#if DEBUG
        // Presence is deliberately separate from server/authentication validity.
        // Reuse the restore reads; never log account identifiers or credentials.
        for (index, candidate) in candidates.enumerated() {
            let stored = storedCandidates.first { $0.endpoint == candidate }?.session
            let accountMatch = stored.flatMap { session in
                selected.map { session.userID == $0.session.userID ? "yes" : "no" }
            } ?? "unknown"
            let path = candidate.path
            record("diagnostics.jellyfin.playback_route_state", level: .info, details: [
                "stage": "restoredCandidateScope", "candidateOrdinal": String(index),
                "candidateCount": String(candidates.count),
                "candidateAddressKind": PlaybackConnectionContext.make(url: candidate).addressKind.rawValue,
                "candidateScheme": candidate.scheme ?? "unknown",
                "candidatePort": candidate.port.map(String.init) ?? "default",
                "candidatePathKind": path.isEmpty || path == "/" ? "root"
                    : path == "/jellyfin" ? "jellyfin" : path == "/emby" ? "emby" : "custom",
                "hasStoredSession": String(stored != nil),
                "hasNonemptyUserID": String(stored.map { !$0.userID.isEmpty } ?? false),
                "hasNonemptyToken": String(stored.map { !$0.accessToken.isEmpty } ?? false),
                "sameSelectedUser": accountMatch,
                "selectedCandidate": String(selected?.endpoint == candidate),
                "network": PlaybackNetworkObserver.shared.snapshot().cacheKey
            ])
        }
#endif
        guard let restored = selected else {
            if let borrowed = await borrowSameServerSessionForPublicCandidate() {
                await activateStoredLibrarySession(borrowed, allowsRecovery: false)
                return
            }
            isLoading = false
            return
        }
        await activateStoredLibrarySession(restored, allowsRecovery: true)
    }

    /// No candidate has its own login (for example on cellular, where only
    /// public HTTPS candidates exist but the login was made on the LAN
    /// address). Reuse a login whose recorded server ID matches the public
    /// server, prove it on that endpoint, then save a separate copy there.
    private func borrowSameServerSessionForPublicCandidate(
        replacing rejected: JellyfinSessionEndpointPolicy.SavedCandidate? = nil
    ) async -> JellyfinSessionEndpointPolicy.SavedCandidate? {
        let session = responseScope.sessionID
        let network = PlaybackNetworkObserver.shared.snapshot()
        func isCurrent() -> Bool {
            guard responseScope.acceptsSession(session), !Task.isCancelled else { return false }
            guard let rejected else { return true }
            return awaitingRestoredLibrary && restoredLibraryRejected && endpoint == rejected.endpoint
                && JellyfinAuthenticatedIdentity.canPublish(startedOn: network,
                    current: PlaybackNetworkObserver.shared.snapshot(), startedSession: session,
                    currentSession: responseScope.sessionID, cancelled: Task.isCancelled)
                && rejected.matchesSession(KeychainStore.shared.loadJellyfinSession(endpoint: rejected.endpoint))
        }

        let saved = KeychainStore.shared.loadAllJellyfinRestoreCandidates()
        guard saved.contains(where: { $0.hasOwnSession && $0.session.serverID?.isEmpty == false }) else {
            recordCrossEndpointRestore(saved.isEmpty ? "noSavedSession" : "noSavedServerID")
            return nil
        }
        let targets = rejected.map { [$0.endpoint] } ?? endpointCandidates
        for candidate in targets where candidate.scheme?.lowercased() == "https"
            && !NetworkHostClassifier.isPrivate(candidate.host) {
            guard isCurrent() else { return nil }
            guard let publicID = await Self.publicServerID(at: candidate, rejectsRedirects: rejected != nil) else {
                recordCrossEndpointRestore("publicInfoUnavailable", candidate: candidate)
                continue
            }
            guard isCurrent() else { return nil }
            guard let source = JellyfinSessionEndpointPolicy.crossEndpointSource(
                for: candidate, publicServerID: publicID, saved: saved, replacing: rejected) else {
                recordCrossEndpointRestore(rejected == nil ? "differentServer" : "noMatchingReplacement",
                                           candidate: candidate)
                continue
            }
            if rejected != nil,
               !source.matchesSession(KeychainStore.shared.loadJellyfinSession(endpoint: source.endpoint)) {
                recordCrossEndpointRestore("sourceSessionChanged", candidate: candidate)
                return nil
            }
            let copy = JellyfinSessionEndpointPolicy.copy(source.session, for: candidate)
            let probe = await probeAuthenticatedIdentity(endpoint: candidate, stored: copy)
            guard isCurrent() else { return nil }
            guard JellyfinSessionEndpointPolicy.acceptsCrossEndpointIdentity(probe.identity, source: source) else {
                recordCrossEndpointRestore(probe.failure ?? (probe.identity == nil ? "httpRejected" : "identityMismatch"),
                                           candidate: candidate, httpStatus: probe.status)
                continue
            }
            if rejected != nil {
                guard source.matchesSession(KeychainStore.shared.loadJellyfinSession(endpoint: source.endpoint)) else {
                    recordCrossEndpointRestore("sourceSessionChanged", candidate: candidate)
                    return nil
                }
            } else if let current = KeychainStore.shared.loadJellyfinRestoreCandidate(endpoint: candidate),
                      current.hasOwnSession {
                recordCrossEndpointRestore("ownSessionAppeared", candidate: candidate)
                return current
            }
            do {
                try KeychainStore.shared.saveJellyfinSession(copy, endpoint: candidate)
            } catch {
                recordCrossEndpointRestore("saveFailed", candidate: candidate)
                return nil
            }
            recordCrossEndpointRestore(rejected == nil ? "accepted" : "replacedRejected", candidate: candidate,
                                       httpStatus: probe.status,
                                       sourceAddressKind: PlaybackConnectionContext.make(url: source.endpoint).addressKind.rawValue)
            return KeychainStore.shared.loadJellyfinRestoreCandidate(endpoint: candidate)
        }
        return nil
    }

    private func recordCrossEndpointRestore(_ result: String, candidate: URL? = nil, httpStatus: Int? = nil,
                                            sourceAddressKind: String? = nil) {
        var details = ["stage": "crossEndpointRestore", "result": result,
                       "network": PlaybackNetworkObserver.shared.snapshot().cacheKey]
        if let candidate {
            details["candidateAddressKind"] = PlaybackConnectionContext.make(url: candidate).addressKind.rawValue
            details["candidatePort"] = candidate.port.map(String.init) ?? "default"
        }
        if let httpStatus { details["httpStatus"] = String(httpStatus) }
        if let sourceAddressKind { details["sourceAddressKind"] = sourceAddressKind }
        record("diagnostics.jellyfin.playback_route_state", level: .info, details: details)
    }

    /// Record the server ID of the active login from an authenticated
    /// `/Users/Me` on its own endpoint, so it can later be matched against a
    /// public candidate. The probe also backfills the account name, so the
    /// login form prefills the current server-side name after a rename. The
    /// saved token must be unchanged when written back; nothing is written
    /// when the probe reports no change.
    private func recordServerIDIfMissing() async {
        guard let client = libraryClient, let expectedUser = userID else { return }
        let ownEndpoint = client.configuration.url
        guard let saved = KeychainStore.shared.loadJellyfinSession(endpoint: ownEndpoint),
              saved.endpointString == ownEndpoint.absoluteString,
              saved.userID == expectedUser, saved.accessToken == client.accessToken else { return }
        let probe = await probeAuthenticatedIdentity(endpoint: ownEndpoint, stored: saved)
        guard let identity = probe.identity, identity.userID == expectedUser,
              var current = KeychainStore.shared.loadJellyfinSession(endpoint: ownEndpoint),
              current.accessToken == saved.accessToken, current.userID == saved.userID else {
            recordCrossEndpointRestore("serverIDBackfillSkipped", candidate: ownEndpoint, httpStatus: probe.status)
            return
        }
        var changed = false
        if current.serverID == nil {
            current.serverID = identity.serverID
            changed = true
        }
        if let name = identity.name, !name.isEmpty, name != current.username {
            current.username = name
            changed = true
        }
        guard changed else { return }
        do {
            try KeychainStore.shared.saveJellyfinSession(current, endpoint: ownEndpoint)
            if self.username != current.username {
                self.username = current.username
            }
            recordCrossEndpointRestore("serverIDRecorded", candidate: ownEndpoint, httpStatus: probe.status)
        } catch {
            recordCrossEndpointRestore("serverIDSaveFailed", candidate: ownEndpoint)
        }
    }

    private func activateStoredLibrarySession(_ restored: JellyfinSessionEndpointPolicy.SavedCandidate,
                                              allowsRecovery: Bool, rejectsRedirects: Bool = false) async {
        endpoint = restored.endpoint
        let stored = restored.session
        username = stored.username
        userID = stored.userID
        client = makeClient(accessToken: stored.accessToken, at: rejectsRedirects ? restored.endpoint : nil)
        isAuthenticated = true
        awaitingRestoredLibrary = allowsRecovery
        restoredLibraryRejected = false
        attemptedRejectedPublicRestore = false
        restoredSessionModificationDate = restored.modificationDate
        let session = responseScope.sessionID
        await refreshPlaybackRouteClassification()
        guard responseScope.acceptsSession(session), !Task.isCancelled else { return }
        scheduleAuthenticatedOriginVerification(stage: "libraryRestore")
        Task { [weak self] in await self?.recordServerIDIfMissing() }
        await refresh()
    }

    private func recoverRejectedStoredSessionIfNeeded() async -> Bool {
        guard awaitingRestoredLibrary, restoredLibraryRejected, !recoveringRestoredLibrary else { return false }
        recoveringRestoredLibrary = true
        defer { recoveringRestoredLibrary = false }
        let session = responseScope.sessionID
        if await recoverRejectedStoredSessionOnLAN() { return true }
        guard responseScope.acceptsSession(session), !Task.isCancelled, awaitingRestoredLibrary,
              restoredLibraryRejected, !attemptedRejectedPublicRestore,
              endpointCandidates.contains(endpoint), endpoint.scheme?.lowercased() == "https",
              !NetworkHostClassifier.isPrivate(endpoint.host),
              let rejected = KeychainStore.shared.loadJellyfinRestoreCandidate(endpoint: endpoint),
              rejected.hasOwnSession, rejected.session.userID == userID,
              rejected.session.accessToken == libraryClient?.accessToken else { return false }
        attemptedRejectedPublicRestore = true
        let network = PlaybackNetworkObserver.shared.snapshot()
        guard let replacement = await borrowSameServerSessionForPublicCandidate(replacing: rejected),
              awaitingRestoredLibrary, restoredLibraryRejected, endpoint == rejected.endpoint,
              JellyfinAuthenticatedIdentity.canPublish(startedOn: network,
                current: PlaybackNetworkObserver.shared.snapshot(), startedSession: session,
                currentSession: responseScope.sessionID, cancelled: Task.isCancelled),
              replacement.matchesSession(KeychainStore.shared.loadJellyfinSession(endpoint: replacement.endpoint))
        else { return false }
        await activateStoredLibrarySession(replacement, allowsRecovery: false, rejectsRedirects: true)
        return true
    }

    private func recoverRejectedStoredSessionOnLAN() async -> Bool {
        guard let rejectedUserID = userID, let verified = verifiedLANRestoreIdentity else {
            recordStoredLibraryRecovery("waitingForIdentity")
            return false
        }
        guard let candidate = KeychainStore.shared.loadJellyfinRestoreCandidate(endpoint: verified.endpoint) else {
            recordStoredLibraryRecovery("noSavedLANSession")
            return false
        }
        guard JellyfinSessionEndpointPolicy.canRecoverRejectedSession(candidate, from: endpoint,
                restoredUserID: rejectedUserID, savedAt: restoredSessionModificationDate,
                verifiedLANEndpoint: verifiedLANPlaybackEndpoint) else {
            recordStoredLibraryRecovery("candidateIneligible")
            return false
        }
        let session = responseScope.sessionID
        let network = PlaybackNetworkObserver.shared.snapshot()
        // The LAN server proof alone does not authenticate its saved account.
        // Probe only that endpoint's own session before changing the library.
        let probe = await probeAuthenticatedIdentity(endpoint: candidate.endpoint, stored: candidate.session)
        guard awaitingRestoredLibrary, restoredLibraryRejected,
              JellyfinAuthenticatedIdentity.canPublish(startedOn: network,
                current: PlaybackNetworkObserver.shared.snapshot(), startedSession: session,
                currentSession: responseScope.sessionID, cancelled: Task.isCancelled),
              verifiedLANPlaybackEndpoint == candidate.endpoint,
              verifiedLANRestoreIdentity?.serverID == verified.serverID else {
            recordStoredLibraryRecovery("contextChanged", httpStatus: probe.status)
            return false
        }
        guard let identity = probe.identity else {
            recordStoredLibraryRecovery(probe.failure ?? (probe.status == 200 ? "identityMissing" : "httpRejected"),
                                        httpStatus: probe.status)
            return false
        }
        guard identity.serverID == verified.serverID, identity.userID == candidate.session.userID else {
            recordStoredLibraryRecovery("identityMismatch", httpStatus: probe.status)
            return false
        }
        guard let current = KeychainStore.shared.loadJellyfinSession(endpoint: candidate.endpoint),
              current.userID == candidate.session.userID,
              current.accessToken == candidate.session.accessToken else {
            recordStoredLibraryRecovery("savedSessionChanged", httpStatus: probe.status)
            return false
        }
        recordStoredLibraryRecovery("accepted", httpStatus: probe.status)
        let reason = candidate.session.userID == rejectedUserID ? "sameAccountVerifiedLAN" : "newerVerifiedOwnSession"
        recordPlaybackRouteState(stage: "recoveredStoredLibrarySession", reason: reason)
        await activateStoredLibrarySession(candidate, allowsRecovery: false)
        return true
    }

    private func recordStoredLibraryRecovery(_ result: String, httpStatus: Int? = nil) {
#if DEBUG
        var details = ["stage": "storedLibraryRecovery", "result": result]
        if let httpStatus { details["httpStatus"] = String(httpStatus) }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                                         messageKey: "diagnostics.jellyfin.playback_route_state", details: details)
#endif
    }

    private func scheduleAuthenticatedOriginVerification(stage: String) {
        guard let client = libraryClient, let expectedUser = userID,
              let primary = KeychainStore.shared.loadJellyfinSession(endpoint: client.configuration.url),
              primary.endpointString == client.configuration.url.absoluteString,
              primary.userID == expectedUser, primary.accessToken == client.accessToken else { return }
        let primaryEndpoint = client.configuration.url
        let candidates = endpointCandidates.compactMap { endpoint -> (URL, StoredJellyfinSession)? in
            guard endpoint != primaryEndpoint, !NetworkHostClassifier.isPrivate(endpoint.host),
                  let saved = KeychainStore.shared.loadJellyfinSession(endpoint: endpoint),
                  saved.endpointString == endpoint.absoluteString else { return nil }
            return (endpoint, saved)
        }
        guard !candidates.isEmpty else { return }
        identityVerificationTask?.cancel()
        let session = responseScope.sessionID
        let network = PlaybackNetworkObserver.shared.snapshot()
        identityVerificationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            @MainActor func isCurrent() -> Bool {
                JellyfinAuthenticatedIdentity.canPublish(startedOn: network,
                    current: PlaybackNetworkObserver.shared.snapshot(), startedSession: session,
                    currentSession: self.responseScope.sessionID, cancelled: Task.isCancelled)
                    && KeychainStore.shared.loadJellyfinSession(endpoint: primaryEndpoint)?.accessToken == primary.accessToken
                    && KeychainStore.shared.loadJellyfinSession(endpoint: primaryEndpoint)?.userID == expectedUser
            }
            guard isCurrent() else { return }
            let base = await self.probeAuthenticatedIdentity(endpoint: primaryEndpoint, stored: primary)
            guard isCurrent() else {
                self.recordPlaybackRouteState(stage: "authenticatedOriginProbeDiscarded", reason: "ownershipChanged")
                return
            }
            if let identity = base.identity, identity.userID == expectedUser {
                self.verifiedPrimaryIdentity = (identity, session, Date())
            }
            let previous = self.verifiedPrimaryIdentity.flatMap { $0.session == session ? $0 : nil }
            let reference = base.identity ?? previous?.identity
            for (endpoint, saved) in candidates {
                guard isCurrent() else { return }
                guard saved.userID == expectedUser, !saved.accessToken.isEmpty else {
                    self.recordPlaybackRouteState(stage: "authenticatedOriginProbe",
                        reason: "storedAccountMismatch", extra: ["trigger": stage])
                    continue
                }
                let probe = await self.probeAuthenticatedIdentity(endpoint: endpoint, stored: saved)
                guard isCurrent(),
                      KeychainStore.shared.loadJellyfinSession(endpoint: endpoint)?.accessToken == saved.accessToken,
                      KeychainStore.shared.loadJellyfinSession(endpoint: endpoint)?.userID == expectedUser else {
                    self.recordPlaybackRouteState(stage: "authenticatedOriginProbeDiscarded", reason: "ownershipChanged")
                    return
                }
                let matches = JellyfinAuthenticatedIdentity.matches(primary: reference,
                    candidate: probe.identity, expectedUserID: expectedUser)
                self.recordPlaybackRouteState(stage: "authenticatedOriginProbe",
                    reason: matches ? "sameServerAndAccount" : "unverifiedIdentity", extra: [
                        "trigger": stage,
                        "candidateAddressKind": PlaybackConnectionContext.make(url: endpoint).addressKind.rawValue,
                        "candidateScheme": endpoint.scheme ?? "unknown",
                        "candidatePort": endpoint.port.map(String.init) ?? "default",
                        "primaryHTTPStatus": base.status.map(String.init) ?? "none",
                        "primaryFailure": base.failure ?? "none",
                        "currentPrimaryAuthenticated": String(base.identity?.userID == expectedUser),
                        "primaryIdentityBasis": base.identity != nil ? "currentNetworkResponse"
                            : (previous != nil ? "priorResponseSameLoginSession" : "none"),
                        "primaryIdentityAgeMs": previous.map { String(Int(max(0, Date().timeIntervalSince($0.observedAt)) * 1000)) } ?? "none",
                        "candidateHTTPStatus": probe.status.map(String.init) ?? "none",
                        "candidateFailure": probe.failure ?? "none",
                        "candidateAuthenticated": String(probe.identity != nil),
                        "candidateExpectedUser": String(probe.identity?.userID == expectedUser),
                        "sameServerAndAccount": String(matches),
                        "ownEndpointTokenUsed": "true", "redirectsAllowed": "false",
                        "playbackRouteChanged": "false"
                    ])
            }
        }
    }

    private func probeAuthenticatedIdentity(endpoint: URL, stored: StoredJellyfinSession) async
        -> (identity: JellyfinAuthenticatedIdentity?, status: Int?, failure: String?) {
        guard stored.endpointString == endpoint.absoluteString, !stored.accessToken.isEmpty,
              var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            return (nil, nil, "invalidStoredScope")
        }
        let basePath = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.path = (basePath.isEmpty ? "" : "/" + basePath) + "/Users/Me"
        components.query = nil
        components.fragment = nil
        guard let url = components.url else { return (nil, nil, "invalidEndpoint") }
        let config = URLSessionConfiguration.ephemeral
        // These bounded control-plane probes never change media request budgets.
        config.timeoutIntervalForRequest = 3
        config.timeoutIntervalForResource = 5
        config.waitsForConnectivity = false
        let delegate = JellyfinIdentityProbeDelegate(host: endpoint.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates)
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        let tokenCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        guard let token = stored.accessToken.addingPercentEncoding(withAllowedCharacters: tokenCharacters) else {
            return (nil, nil, "invalidStoredScope")
        }
        request.setValue("MediaBrowser Token=\"\(token)\"", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return (nil, nil, "nonHTTPResponse") }
            return (JellyfinAuthenticatedIdentity.response(data: data, status: http.statusCode),
                http.statusCode, nil)
        } catch {
            let ns = error as NSError
            return (nil, nil, ns.domain == NSURLErrorDomain ? "URL_\(ns.code)" : "requestFailed")
        }
    }

    func signIn(username: String, password: String) async {
        let cleanedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedUsername.isEmpty else {
            errorMessage = NSLocalizedString("jellyfin.login.required", comment: "")
            return
        }
        silentReauthentication?.task.cancel()
        responseScope.invalidateSession()
        awaitingRestoredLibrary = false
        isLoading = true
        errorMessage = nil
        do {
            var authenticatedClient: JellyfinClient?
            var authenticatedAccessToken: String?
            var authenticatedUserID: String?
            var authenticatedUsername: String?
            var authenticatedServerID: String?
            var lastError: Error?
            for candidate in endpointCandidates {
                endpoint = candidate
                let candidateClient = makeClient(accessToken: nil)
                do {
                    let result = try await candidateClient.signIn(
                        username: cleanedUsername,
                        password: password
                    )
                    guard let accessToken = result.accessToken,
                          let userID = result.user?.id else {
                        throw JellyfinLibraryError.missingSession
                    }
                    authenticatedClient = candidateClient
                    authenticatedAccessToken = accessToken
                    authenticatedUserID = userID
                    authenticatedUsername = result.user?.name
                    authenticatedServerID = result.serverID
                    break
                } catch {
                    lastError = error
                }
            }
            guard
                let newClient = authenticatedClient,
                let accessToken = authenticatedAccessToken,
                let authenticatedUserID
            else {
                throw lastError ?? JellyfinLibraryError.missingSession
            }
            client = newClient
            userID = authenticatedUserID
            self.username = authenticatedUsername ?? cleanedUsername
            isAuthenticated = true
            silentReauthMintedToken = nil
            try KeychainStore.shared.saveJellyfinSession(
                StoredJellyfinSession(
                    endpointString: endpoint.absoluteString,
                    userID: authenticatedUserID,
                    username: self.username,
                    accessToken: accessToken,
                    serverID: authenticatedServerID
                ),
                endpoint: endpoint
            )
            // Keep the password in the keychain (never in UserDefaults or
            // logs) so a later revoked token can be renewed silently. A
            // missing server ID leaves the password unstorable; the next
            // rejection then falls back to the login page as before.
            if let authenticatedServerID, !authenticatedServerID.isEmpty {
                try? KeychainStore.shared.saveJellyfinPassword(
                    password, serverID: authenticatedServerID, userID: authenticatedUserID)
            }
            record("diagnostics.jellyfin.login_succeeded", level: .info, details: ["stage": "signIn"])
            Task { [weak self] in await self?.recordServerIDIfMissing() }
            await refreshPlaybackRouteClassification()
            await loadHome()
        } catch {
            try? await client?.signOut()
            client = nil
            userID = nil
            self.username = ""
            isAuthenticated = false
            errorMessage = loginErrorMessage(for: error)
            isLoading = false
            record(
                "diagnostics.jellyfin.login_failed",
                level: .error,
                details: diagnosticDetails(for: error)
            )
        }
    }

    func refresh() async {
        guard isAuthenticated else {
            isLoading = false
            return
        }
        isLoading = true
        errorMessage = nil
        await loadHome()
    }

    func signOut() async {
        silentReauthentication?.task.cancel()
        awaitingRestoredLibrary = false
        originalRouteWarmup?.task.cancel()
        originalRouteWarmup = nil
        playbackStopSnapshot = nil
        let activeClient = client
        var candidateEndpoints = endpointCandidates
        if let playbackOrigin = configuredPlaybackEndpoint,
           !candidateEndpoints.contains(playbackOrigin) {
            candidateEndpoints.append(playbackOrigin)
        }
        if !candidateEndpoints.contains(endpoint) {
            candidateEndpoints.append(endpoint)
        }
        for candidate in candidateEndpoints {
            KeychainStore.shared.clearJellyfinSession(endpoint: candidate)
        }
        if let userID {
            KeychainStore.shared.clearJellyfinPasswords(userID: userID)
        }
        silentReauthMintedToken = nil
        client = nil
        userID = nil
        username = ""
        isAuthenticated = false
        isLoading = false
        libraries = []
        continueWatching = []
        movies = []
        series = []
        recentlyAdded = []
        favorites = []
        favoriteItemIDs = []
        try? await activeClient?.signOut()
    }

    func loadLibrary(_ library: JellyfinMediaEntry) async throws -> [JellyfinMediaEntry] {
        let kinds: [BaseItemKind]
        switch library.collectionType {
        case CollectionType.tvshows.rawValue:
            kinds = [.series]
        case CollectionType.music.rawValue, CollectionType.musicvideos.rawValue:
            kinds = [.musicAlbum, .audio, .musicVideo]
        default:
            kinds = [.movie, .series, .video]
        }
        let items = try await loadItems(parentID: library.id, kinds: kinds, limit: 250)
        registerFavoriteState(from: items)
        return items
    }

    func loadEpisodes(seriesID: String) async throws -> [JellyfinMediaEntry] {
        guard let client, let userID else { throw JellyfinLibraryError.missingSession }
        var parameters = Paths.GetEpisodesParameters()
        parameters.userID = userID
        parameters.fields = itemFields
        parameters.limit = 500
        parameters.enableImages = true
        parameters.enableImageTypes = [.primary, .thumb, .backdrop, .logo]
        parameters.enableUserData = true
        parameters.sortBy = .sortName
        let response = try await client.send(
            Paths.getEpisodes(seriesID: seriesID, parameters: parameters)
        ).value
        let items = (response.items ?? [])
            .compactMap(mapItem)
            .sorted { lhs, rhs in
                let left = (lhs.seasonNumber ?? Int.max, lhs.episodeNumber ?? Int.max, lhs.title)
                let right = (rhs.seasonNumber ?? Int.max, rhs.episodeNumber ?? Int.max, rhs.title)
                if left.0 != right.0 { return left.0 < right.0 }
                if left.1 != right.1 { return left.1 < right.1 }
                return left.2.localizedStandardCompare(right.2) == .orderedAscending
            }
        registerFavoriteState(from: items)
        return items
    }

    func loadAlbumTracks(albumID: String) async throws -> [JellyfinMediaEntry] {
        let items = try await loadItems(parentID: albumID, kinds: [.audio], limit: 500)
        registerFavoriteState(from: items)
        return items
    }

    func imageURL(
        for entry: JellyfinMediaEntry,
        width: Int = 480,
        landscape: Bool = false,
        prefersBackdrop: Bool = false,
        quality: Int? = nil,
        backdropIndex: Int? = nil
    ) -> URL? {
        guard let client else { return nil }
        let useBackdrop = prefersBackdrop && entry.backdropImageTag != nil
        let useThumb = !useBackdrop && landscape && entry.thumbImageTag != nil
        let imageType: ImageType = useBackdrop ? .backdrop : (useThumb ? .thumb : .primary)
        let resolvedBackdropIndex: Int? = useBackdrop
            ? backdropIndex.flatMap { idx in
                (idx >= 0 && idx < entry.backdropImageTags.count) ? idx : nil
            }
            : nil
        let imageTag = useBackdrop
            ? (resolvedBackdropIndex.map { entry.backdropImageTags[$0] } ?? entry.backdropImageTag)
            : (useThumb ? entry.thumbImageTag : entry.imageTag)
        if let resolvedBackdropIndex {
            var parameters = Paths.GetItemImageByIndexParameters()
            parameters.maxWidth = width
            parameters.quality = quality ?? 94
            parameters.tag = imageTag
            return client.url(
                with: Paths.getItemImageByIndex(
                    itemID: entry.id,
                    imageType: imageType.rawValue,
                    imageIndex: resolvedBackdropIndex,
                    parameters: parameters
                ),
                queryAPIKey: true
            )
        }
        var parameters = Paths.GetItemImageParameters()
        parameters.maxWidth = width
        parameters.quality = quality ?? (prefersBackdrop ? 94 : 88)
        parameters.tag = imageTag
        return client.url(
            with: Paths.getItemImage(
                itemID: useBackdrop || useThumb ? entry.id : entry.imageItemID,
                imageType: imageType.rawValue,
                parameters: parameters
            ),
            queryAPIKey: true
        )
    }

    func logoURL(for entry: JellyfinMediaEntry, width: Int = 800) -> URL? {
        guard let client, let tag = entry.logoImageTag, !tag.isEmpty else { return nil }
        var parameters = Paths.GetItemImageParameters()
        parameters.maxWidth = width
        parameters.quality = 94
        parameters.tag = tag
        return client.url(
            with: Paths.getItemImage(
                itemID: entry.id,
                imageType: ImageType.logo.rawValue,
                parameters: parameters
            ),
            queryAPIKey: true
        )
    }

    /// Resolve a playable local trailer stream on this Jellyfin server when available.
    /// Silent and bounded so missing trailers never block detail loading or log playback failures.
    func localTrailerStreamURL(for entry: JellyfinMediaEntry) async -> URL? {
        guard let client, let userID,
              [.movie, .series, .video].contains(entry.kind) else { return nil }
        guard let trailers = try? await client.send(
            Paths.getLocalTrailers(itemID: entry.id, userID: userID)
        ).value,
              let trailer = trailers.first,
              let trailerID = trailer.id else {
            return nil
        }
        let nativeContainers: Set<String> = ["mp4", "m4v", "mov"]
        let container = trailer.container?.lowercased() ?? ""
        let mediaSourceID = trailer.mediaSources?.first?.id ?? trailerID
        if nativeContainers.contains(container) {
            var parameters = Paths.GetVideoStreamParameters()
            parameters.isStatic = true
            parameters.tag = trailer.etag
            parameters.mediaSourceID = mediaSourceID
            return client.url(
                with: Paths.getVideoStream(itemID: trailerID, parameters: parameters),
                queryAPIKey: true
            )
        }
        var hlsParameters = Paths.GetMasterHlsVideoPlaylistParameters(mediaSourceID: mediaSourceID)
        hlsParameters.videoCodec = "h264"
        hlsParameters.audioCodec = "aac"
        hlsParameters.videoBitRate = 8_000_000
        hlsParameters.transcodingMaxAudioChannels = 2
        return client.url(
            with: Paths.getMasterHlsVideoPlaylist(itemID: trailerID, parameters: hlsParameters),
            queryAPIKey: true
        )
    }

    /// Resolve a Hero live backdrop video source: prefers local trailers, then falls back on
    /// unmetered Wi-Fi links to a bounded 12-second 720p feature highlight loop.
    func livePreviewSource(for entry: JellyfinMediaEntry, allowClip: Bool) async -> MediaLivePreviewSource? {
        if let trailerURL = await localTrailerStreamURL(for: entry) {
            return MediaLivePreviewSource(url: trailerURL, kind: .trailer)
        }
        guard allowClip, entry.isPlayable, entry.kind != .audio,
              let client,
              let durationTicks = entry.runTimeTicks,
              let startSeconds = MediaLivePreviewSource.highlightStartSeconds(
                  forDuration: Double(durationTicks) / 10_000_000
              ) else {
            return nil
        }
        let startTicks = Int(startSeconds * 10_000_000)
        var hlsParameters = Paths.GetMasterHlsVideoPlaylistParameters(
            mediaSourceID: entry.mediaSourceID ?? entry.id
        )
        hlsParameters.startTimeTicks = startTicks
        hlsParameters.videoCodec = "h264"
        hlsParameters.audioCodec = "aac"
        hlsParameters.maxWidth = 1280
        hlsParameters.maxHeight = 720
        hlsParameters.videoBitRate = 4_000_000
        hlsParameters.transcodingMaxAudioChannels = 2
        guard let url = client.url(
            with: Paths.getMasterHlsVideoPlaylist(itemID: entry.id, parameters: hlsParameters),
            queryAPIKey: true
        ) else {
            return nil
        }
        return MediaLivePreviewSource(url: url, kind: .highlightClip, clipDuration: 12)
    }

    /// Prefer an actual landscape still over the server's small generated mosaic.
    /// Metadata only; independent of playback preparation and scoped to this login.
    func libraryArtwork(_ library: JellyfinMediaEntry) async throws -> JellyfinMediaEntry? {
        let generation = responseScope.sessionID
        let entries = try await loadItems(parentID: library.id, kinds: [.movie, .series], limit: 6)
        try Task.checkCancellation()
        guard responseScope.acceptsSession(generation) else { throw CancellationError() }
        return entries.first { $0.backdropImageTag != nil }
    }

    func isFavorite(_ entry: JellyfinMediaEntry) -> Bool {
        favoriteItemIDs.contains(entry.id)
    }

    func toggleFavorite(_ entry: JellyfinMediaEntry) async {
        guard let client, let userID else { return }
        let shouldFavorite = !isFavorite(entry)
        do {
            if shouldFavorite {
                _ = try await client.send(
                    Paths.markFavoriteItem(itemID: entry.id, userID: userID)
                ).value
                favoriteItemIDs.insert(entry.id)
                if !favorites.contains(where: { $0.id == entry.id }) {
                    favorites.insert(entry, at: 0)
                }
            } else {
                _ = try await client.send(
                    Paths.unmarkFavoriteItem(itemID: entry.id, userID: userID)
                ).value
                favoriteItemIDs.remove(entry.id)
                favorites.removeAll { $0.id == entry.id }
            }
        } catch {
            errorMessage = NSLocalizedString("jellyfin.favorite.failed", comment: "")
        }
    }

    func search(query: String, allowSilentRenewal: Bool = true) async throws -> [JellyfinMediaEntry] {
        let cleanedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedQuery.isEmpty else { return [] }
        let sessionID = responseScope.sessionID
        do {
            let items = try await loadItems(
                parentID: nil,
                kinds: [.movie, .series, .episode, .audio, .video, .musicAlbum, .musicVideo],
                limit: 80,
                searchTerm: cleanedQuery
            )
            registerFavoriteState(from: items)
            return items
        } catch {
            guard JellyfinSessionRejectionPolicy.requiresSignIn(after: error),
                  responseScope.acceptsSession(sessionID), !Task.isCancelled else {
                throw error
            }
            record("diagnostics.jellyfin.session_unauthorized", level: .warning,
                   details: ["stage": "search", "httpStatus": "401"])
            if allowSilentRenewal, await attemptSilentReauthentication(stage: "search") {
                return try await search(query: cleanedQuery, allowSilentRenewal: false)
            }
            if responseScope.acceptsSession(sessionID) { expireRejectedSession(stage: "search") }
            throw error
        }
    }

    /// Renew a rejected token with the password stored at sign-in, without
    /// showing the login page. Returns true when the store is authenticated
    /// again; the caller retries the failed request once on true, and falls
    /// through to `expireRejectedSession` on false.
    private func attemptSilentReauthentication(stage: String) async -> Bool {
        let sessionID = responseScope.sessionID
        if let existing = silentReauthentication, existing.sessionID == sessionID {
            return await existing.task.value
        }
        guard isAuthenticated, let rejectedUserID = userID, !username.isEmpty,
              let rejectedToken = libraryClient?.accessToken else { return false }
        let rejectedEndpoint = endpoint
        let rejectedUsername = username
        let serverID = KeychainStore.shared.loadJellyfinSession(endpoint: rejectedEndpoint)?.serverID
        let details = ["stage": stage]
        record("diagnostics.jellyfin.session_silent_reauth_attempt", level: .info, details: details)
        guard rejectedToken != silentReauthMintedToken,
              let serverID, let password = KeychainStore.shared.loadJellyfinPassword(
                serverID: serverID, userID: rejectedUserID) else {
            record("diagnostics.jellyfin.session_silent_reauth_failed", level: .warning,
                   details: ["stage": stage, "reason": rejectedToken == silentReauthMintedToken
                       ? "renewedTokenRejected" : "passwordUnavailable"])
            return false
        }
        let task = Task { @MainActor [weak self] () -> Bool in
            guard let self else { return false }
            let candidate = makeClient(accessToken: nil, at: rejectedEndpoint)
            do {
                let result = try await candidate.signIn(username: rejectedUsername, password: password)
                guard !Task.isCancelled, responseScope.acceptsSession(sessionID), endpoint == rejectedEndpoint,
                      userID == rejectedUserID, libraryClient?.accessToken == rejectedToken,
                      isAuthenticated else { return false }
                guard let token = result.accessToken, !token.isEmpty,
                      result.user?.id == rejectedUserID,
                      result.serverID == nil || result.serverID == serverID else {
                    throw JellyfinLibraryError.missingSession
                }
                try KeychainStore.shared.saveJellyfinSession(.init(
                    endpointString: rejectedEndpoint.absoluteString, userID: rejectedUserID,
                    username: rejectedUsername, accessToken: token, serverID: serverID),
                    endpoint: rejectedEndpoint)
                libraryClient = candidate
                silentReauthMintedToken = token
                awaitingRestoredLibrary = false
                errorMessage = nil
                record("diagnostics.jellyfin.session_silent_reauth_succeeded", level: .info, details: details)
                return true
            } catch {
                guard !Task.isCancelled, responseScope.acceptsSession(sessionID) else { return false }
                let status = JellyfinHTTPStatus.code(for: error)
                if status == 401 {
                    KeychainStore.shared.clearJellyfinPassword(serverID: serverID, userID: rejectedUserID)
                }
                record("diagnostics.jellyfin.session_silent_reauth_failed", level: .warning,
                       details: ["stage": stage, "httpStatus": status.map(String.init) ?? "none"])
                return false
            }
        }
        silentReauthentication = (sessionID, task)
        let result = await task.value
        if silentReauthentication?.sessionID == sessionID { silentReauthentication = nil }
        return result
    }

    /// The server rejected the held token. Return to sign-in with the account
    /// name kept and say why, instead of leaving pages that fail one by one.
    /// The rejected token stays in the Keychain untouched; a successful sign-in
    /// replaces it, and a verified same-server LAN recovery may still reactivate
    /// a working saved session (it needs `userID`, which is kept).
    private func expireRejectedSession(stage: String) {
        guard isAuthenticated else { return }
        record("diagnostics.jellyfin.session_rejected", level: .warning, details: ["stage": stage, "httpStatus": "401"])
        originalRouteWarmup?.task.cancel()
        originalRouteWarmup = nil
        isAuthenticated = false
        isLoading = false
        errorMessage = NSLocalizedString("jellyfin.login.session_expired", comment: "")
    }

    func loadDetail(itemID: String, allowSilentRenewal: Bool = true) async throws -> JellyfinMediaEntry {
        guard let client, let userID else { throw JellyfinLibraryError.missingSession }
        let sessionID = responseScope.sessionID
        let response: BaseItemDto
        do {
            response = try await client.send(Paths.getItem(itemID: itemID, userID: userID)).value
        } catch where JellyfinSessionRejectionPolicy.requiresSignIn(after: error) {
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { throw CancellationError() }
            record("diagnostics.jellyfin.session_unauthorized", level: .warning,
                   details: ["stage": "detail", "httpStatus": "401"])
            if allowSilentRenewal, await attemptSilentReauthentication(stage: "detail") {
                return try await loadDetail(itemID: itemID, allowSilentRenewal: false)
            }
            if responseScope.acceptsSession(sessionID) { expireRejectedSession(stage: "detail") }
            throw error
        }
        try Task.checkCancellation()
        guard responseScope.acceptsSession(sessionID) else { throw CancellationError() }
        guard let item = mapItem(response) else {
            throw JellyfinLibraryError.missingItem
        }
        record("diagnostics.jellyfin.resume_detail_received", level: .info,
               details: resumeDiagnosticDetails(for: item))
        registerFavoriteState(from: [item])
        scheduleAuthenticatedOriginVerification(stage: "detailLoaded")
        // The detail page is useful lead time for the existing bounded probe.
        // Recheck a stale restrictive sample for this source before Play is tapped.
        if item.kind == .movie || item.kind == .episode || item.kind == .video {
            scheduleBitrateMeasurementIfNeeded(client: client, originalSourceBitrate: item.mediaBitrate)
            // Authenticate the two-byte original route while the detail is being
            // read. No decoder, media download, or transcoding session is opened.
            if playbackRouteIsPrivate || PlaybackNetworkObserver.shared.snapshot().cacheKey == "wifi",
               originalRouteWarmup?.itemID != item.id
                || Date().timeIntervalSince(originalRouteWarmup?.startedAt ?? .distantPast) >= 30 {
                originalRouteWarmup?.task.cancel()
                let task = Task { [weak self] in
                    await self?.probeJellyfinOriginalURL(for: item, client: client, playbackTraceID: nil)
                }
                originalRouteWarmup = (item.id, Date(), playbackEndpoint ?? endpoint,
                    PlaybackNetworkObserver.shared.snapshot().cacheKey, task)
            }
        }
        return item
    }

    func loadSimilarItems(itemID: String) async throws -> [JellyfinMediaEntry] {
        guard let client, let userID else { throw JellyfinLibraryError.missingSession }
        var parameters = Paths.GetSimilarItemsParameters()
        parameters.userID = userID
        parameters.limit = 12
        parameters.fields = itemFields
        let response = try await client.send(
            Paths.getSimilarItems(itemID: itemID, parameters: parameters)
        ).value
        let items = (response.items ?? []).compactMap(mapItem)
        registerFavoriteState(from: items)
        return items
    }

    func personImageURL(for person: JellyfinPersonEntry, width: Int = 320) -> URL? {
        guard let client, let imageItemID = person.imageItemID, person.imageTag != nil else {
            return nil
        }
        var parameters = Paths.GetItemImageParameters()
        parameters.maxWidth = width
        parameters.quality = 88
        parameters.tag = person.imageTag
        return client.url(
            with: Paths.getItemImage(
                itemID: imageItemID,
                imageType: ImageType.primary.rawValue,
                parameters: parameters
            ),
            queryAPIKey: true
        )
    }

    func playbackRequest(
        for entry: JellyfinMediaEntry,
        selection: JellyfinPlaybackSelection? = nil,
        forcedServerBitrate: Int? = nil,
        forcedStartTimeTicks: Int? = nil,
        forcedServerReason: String? = nil,
        forcesOriginalPlayback: Bool = false,
        forcesExperimentalOriginalPlayback: Bool = false,
        prefersFastStartupDirectPlay: Bool = false,
        selectedQualityID: String? = nil,
        usesGreenfieldPlayback: Bool = false,
        playbackTraceID: String? = nil,
        entrySource: String? = nil
    ) async throws -> MediaPlaybackRequest? {
        let preferenceKey = playbackPreferenceKey(for: entry)
        let resumeEntry = usesGreenfieldPlayback && forcedStartTimeTicks == nil && forcedServerReason == nil
            ? entryWithLocalCheckpoint(entry) : entry
        var effectiveSelection = selection
        if usesGreenfieldPlayback, selection == nil,
           let saved = savedPlaybackTrackSelection(for: entry) {
            effectiveSelection = saved
        }
        let requestedAt = Date()
        let loginSession = responseScope.sessionID
        let primaryEndpoint = libraryClient?.configuration.url
        let initialCredentials = primaryEndpoint.flatMap { KeychainStore.shared.loadJellyfinSession(endpoint: $0) }
        for attempt in 0..<2 {
            let startedOn = PlaybackNetworkObserver.shared.snapshot()
            recordPlaybackRouteState(stage: "playbackContextRequested",
                extra: ["contextAttempt": String(attempt), "libraryClientAvailable": String(libraryClient != nil)])
            do {
                let context = try await resolvePlaybackContext()
                return try await JellyfinPreparedContextScope.$current.withValue(context) {
                    // Finish/cancel the structured child before the final path
                    // check, so scope-exit cleanup cannot suspend after publishing.
                    let prepared = try await { () async throws -> (request: MediaPlaybackRequest?,
                        reference: (identity: JellyfinAuthenticatedIdentity, observedAt: Date)?) in
                        async let libraryReference = preparedLibraryReference(context)
                        let request = try await makePlaybackRequest(for: resumeEntry, selection: effectiveSelection,
                            forcedServerBitrate: forcedServerBitrate, forcedStartTimeTicks: forcedStartTimeTicks,
                            forcedServerReason: forcedServerReason, forcesOriginalPlayback: forcesOriginalPlayback,
                            forcesExperimentalOriginalPlayback: forcesExperimentalOriginalPlayback,
                            prefersFastStartupDirectPlay: prefersFastStartupDirectPlay, selectedQualityID: selectedQualityID,
                            usesGreenfieldPlayback: usesGreenfieldPlayback, requestedAt: requestedAt,
                            playbackTraceID: attempt == 0 ? playbackTraceID : nil, entrySource: entrySource)
                        guard !Task.isCancelled else {
                            request?.playbackTracker?.releasePreparedResources()
                            throw CancellationError()
                        }
                        let reference = playbackContextIsCurrent(context) ? nil : await libraryReference
                        return (request, reference)
                    }()
                    var request = prepared.request
                    var published = false
                    defer { if !published { request?.playbackTracker?.releasePreparedResources() } }
                    try Task.checkCancellation()
                    var publicationContext = context
                    if !playbackContextIsCurrent(context) {
                        if let reference = prepared.reference,
                           let refreshed = await revalidatePreparedLibrary(context, reference: reference) {
                            publicationContext = refreshed
                        } else if let refreshed = await revalidatePreparedFallback(context) {
                            publicationContext = refreshed
                        }
                    }
                    let publication = playbackContextAssessment(publicationContext)
                    guard publication.accepted else {
                        recordPlaybackRouteState(stage: "preparedPublicationRejected",
                            reason: publication.reason, extra: publication.details)
                        throw CancellationError()
                    }
                    let publishedOn = PlaybackNetworkObserver.shared.snapshot()
                    if publicationContext.selection == "libraryEndpoint",
                       context.network.pathGeneration != publishedOn.pathGeneration {
                        recordPlaybackRouteState(stage: "publicCellularPreparationRetained",
                            extra: ["startedPathGeneration": String(context.network.pathGeneration),
                                    "preparedPathGeneration": String(publishedOn.pathGeneration)])
                    }
                    // The canonical library key and source selection survive a route change.
                    if usesGreenfieldPlayback { request?.localResumeKey = preferenceKey }
                    published = true
                    return request
                }
            } catch is CancellationError {
                let current = PlaybackNetworkObserver.shared.snapshot()
                let latestCredentials = primaryEndpoint.flatMap { KeychainStore.shared.loadJellyfinSession(endpoint: $0) }
                let sameCredentials = initialCredentials?.endpointString == latestCredentials?.endpointString
                    && initialCredentials?.accessToken == latestCredentials?.accessToken
                    && initialCredentials?.userID == latestCredentials?.userID
                recordPlaybackRouteState(stage: "playbackContextDiscarded", reason: "ownershipChanged",
                    extra: ["contextAttempt": String(attempt), "startedPathGeneration": String(startedOn.pathGeneration),
                        "credentialsCurrent": String(sameCredentials), "sessionCurrent": String(responseScope.acceptsSession(loginSession)),
                        "cancelled": String(Task.isCancelled)])
                // One genuinely new path gets a new preparation, never the old response.
                guard JellyfinAuthenticatedFallbackPolicy.canRestart(attempt: attempt, startedOn: startedOn,
                    current: current, startedSession: loginSession, currentSession: responseScope.sessionID,
                    credentialsUnchanged: sameCredentials, cancelled: Task.isCancelled) else { throw CancellationError() }
                var settling = JellyfinPlaybackPathSettling()
                let settlingStarted = ProcessInfo.processInfo.systemUptime
                while true {
                    try Task.checkCancellation()
                    let nowCredentials = primaryEndpoint.flatMap { KeychainStore.shared.loadJellyfinSession(endpoint: $0) }
                    guard responseScope.acceptsSession(loginSession),
                          initialCredentials?.endpointString == nowCredentials?.endpointString,
                          initialCredentials?.accessToken == nowCredentials?.accessToken,
                          initialCredentials?.userID == nowCredentials?.userID else { throw CancellationError() }
                    let elapsed = ProcessInfo.processInfo.systemUptime - settlingStarted
                    let result = settling.observe(PlaybackNetworkObserver.shared.snapshot(), elapsed: elapsed)
                    if result == .ready {
                        recordPlaybackRouteState(stage: "playbackPathSettled", reason: "freshPreparationAfterPathChange",
                            extra: ["elapsedMs": String(Int(elapsed * 1000))])
                        break
                    }
                    if result == .expired {
                        recordPlaybackRouteState(stage: "playbackContextDiscarded", reason: "pathDidNotSettleWithinBudget")
                        throw CancellationError()
                    }
                    try await Task.sleep(nanoseconds: 100_000_000)
                }
            }
        }
        throw CancellationError()
    }

    private func playbackContextCredentialsCurrent(_ context: JellyfinPreparedContext) -> Bool {
        guard responseScope.acceptsSession(context.session) else { return false }
        for saved in [context.primary, context.selected].compactMap({ $0 }) {
            guard let url = URL(string: saved.endpointString),
                  let current = KeychainStore.shared.loadJellyfinSession(endpoint: url),
                  current.endpointString == saved.endpointString,
                  current.accessToken == saved.accessToken, current.userID == saved.userID else { return false }
        }
        return true
    }

    private func playbackContextIsCurrent(_ context: JellyfinPreparedContext) -> Bool {
        playbackContextAssessment(context).accepted
    }

    private func playbackContextAssessment(_ context: JellyfinPreparedContext)
        -> (accepted: Bool, reason: String?, details: [String: String]) {
        guard !Task.isCancelled else { return (false, "taskCancelled", [:]) }
        guard playbackContextCredentialsCurrent(context) else { return (false, "credentialsOrSessionChanged", [:]) }
        let current = PlaybackNetworkObserver.shared.snapshot()
        if JellyfinAuthenticatedIdentity.canPublish(startedOn: context.network,
            current: current, startedSession: context.session,
            currentSession: responseScope.sessionID, cancelled: Task.isCancelled) { return (true, nil, [:]) }
        let connection = PlaybackNetworkObserver.shared.connectionKind()
        let reason = JellyfinPublicCellularPreparationPolicy.rejectionReason(
            startedOn: context.network, current: current,
            currentConnectionIsCellular: connection == .cellular,
            endpoint: context.endpoint, libraryEndpoint: context.client.configuration.url,
            selectsLibraryEndpoint: context.selection == "libraryEndpoint" && context.selected == nil,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates)
        return (reason == nil, reason, [
            "startedNetwork": context.network.cacheKey, "currentNetwork": current.cacheKey,
            "startedPathGeneration": String(context.network.pathGeneration),
            "evaluatedPathGeneration": String(current.pathGeneration),
            "connectionKind": String(describing: connection), "contextSelection": context.selection,
            "selectedAlternate": String(context.selected != nil),
            "endpointMatchesLibrary": String(context.endpoint == context.client.configuration.url),
            "certificateOverrideEnabled": String(allowsSelfSignedCertificates)
        ])
    }

    private func preparedLibraryReference(_ context: JellyfinPreparedContext) async
        -> (identity: JellyfinAuthenticatedIdentity, observedAt: Date)? {
        // System-trusted unchanged public origins already have their narrower
        // retention policy. Only the override-enabled case needs this reference.
        guard allowsSelfSignedCertificates, preparedLibraryOriginIsOwned(context),
              let primary = context.primary else { return nil }
        let response = await probeAuthenticatedIdentity(endpoint: context.endpoint, stored: primary)
        guard !Task.isCancelled, preparedLibraryOriginIsOwned(context),
              let identity = response.identity, identity.userID == primary.userID else { return nil }
        return (identity, Date())
    }

    private func preparedLibraryOriginIsOwned(_ context: JellyfinPreparedContext) -> Bool {
        guard playbackContextCredentialsCurrent(context), let primary = context.primary,
              let saved = URL(string: primary.endpointString) else { return false }
        return JellyfinPreparedLibraryRevalidation.permitsReference(startedOn: context.network,
            endpoint: context.endpoint, libraryEndpoint: context.client.configuration.url, savedEndpoint: saved,
            librarySelected: context.selection == "libraryEndpoint" && context.selected == nil,
            ownCredentialsMatch: !primary.accessToken.isEmpty && primary.accessToken == context.client.accessToken
                && primary.userID == userID)
    }

    private func revalidatePreparedLibrary(_ context: JellyfinPreparedContext,
        reference: (identity: JellyfinAuthenticatedIdentity, observedAt: Date)) async -> JellyfinPreparedContext? {
        guard preparedLibraryOriginIsOwned(context), let primary = context.primary,
              JellyfinPreparedLibraryRevalidation.permitsRevalidation(startedOn: context.network,
                current: PlaybackNetworkObserver.shared.snapshot(),
                cellular: PlaybackNetworkObserver.shared.connectionKind() == .cellular,
                referenceAge: Date().timeIntervalSince(reference.observedAt)) else { return nil }
        func ownsContext() -> Bool {
            preparedLibraryOriginIsOwned(context) && reference.identity.userID == primary.userID
                && JellyfinAuthenticatedFallbackPolicy.canUsePrimaryIdentity(age: Date().timeIntervalSince(reference.observedAt))
        }
        recordPlaybackRouteState(stage: "preparedLibraryRevalidationStarted", reason: "freshSameOriginAfterCellularPathChange")
        let started = Date()
        let outcome = await JellyfinPreparedLibraryRevalidation.authenticate(expected: reference.identity,
            userID: primary.userID, session: context.session,
            network: { PlaybackNetworkObserver.shared.snapshot() }, ownershipCurrent: ownsContext,
            probe: { (await self.probeAuthenticatedIdentity(endpoint: context.endpoint, stored: primary)).identity },
            observed: { attempt, result in
                self.recordPlaybackRouteState(stage: "preparedLibraryRevalidationAttempt",
                    reason: result.rejection?.rawValue ?? "authenticatedCurrentPath",
                    extra: ["attempt": String(attempt), "maximumAttempts": "2",
                        "willRetry": String(attempt == 1 && result.rejection == .pathChanged),
                        "mediaRenegotiated": "false"])
            })
        guard let network = outcome.network else {
            recordPlaybackRouteState(stage: "preparedLibraryRevalidationRejected", reason: outcome.rejection?.rawValue ?? "unknown",
                extra: ["elapsedMs": Self.elapsedMilliseconds(since: started)])
            return nil
        }
        let refreshed = JellyfinPreparedContext(client: context.client, endpoint: context.endpoint,
            owner: context.owner, session: context.session, network: network,
            primary: primary, selected: nil, selection: context.selection)
        guard playbackContextIsCurrent(refreshed) else { return nil }
        recordPlaybackRouteState(stage: "preparedLibraryRevalidated", reason: "sameServerAndAccountOnCurrentPath",
            extra: ["elapsedMs": Self.elapsedMilliseconds(since: started), "mediaRenegotiated": "false",
                "ownEndpointTokenUsed": "true", "preparedPathGeneration": String(network.pathGeneration)])
        return refreshed
    }

    private func revalidatePreparedFallback(_ context: JellyfinPreparedContext) async -> JellyfinPreparedContext? {
        guard let selected = context.selected, let savedURL = URL(string: selected.endpointString),
              let expectedUser = userID,
              let reference = verifiedPrimaryIdentity, reference.session == context.session,
              JellyfinPreparedFallbackRevalidation.permitsProbe(startedOn: context.network,
                  current: PlaybackNetworkObserver.shared.snapshot(), endpoint: context.endpoint,
                  savedEndpoint: savedURL, ownFallback: context.selection == "authenticatedOwnSessionFallback",
                  cellular: PlaybackNetworkObserver.shared.connectionKind() == .cellular,
                  allowsSelfSignedCertificates: allowsSelfSignedCertificates) else { return nil }
        func ownsContext() -> Bool {
            playbackContextCredentialsCurrent(context) && userID == expectedUser
                && selected.userID == expectedUser
                && PlaybackNetworkObserver.shared.connectionKind() == .cellular
                && JellyfinAuthenticatedFallbackPolicy.canUsePrimaryIdentity(
                    age: Date().timeIntervalSince(reference.observedAt))
        }
        guard ownsContext() else { return nil }
        recordPlaybackRouteState(stage: "preparedFallbackRevalidationStarted",
            reason: "freshOwnOriginAfterCellularPathChange")
        let started = Date()
        let network = await JellyfinPreparedFallbackRevalidation.authenticate(
            expected: reference.identity, userID: expectedUser, session: context.session,
            network: { PlaybackNetworkObserver.shared.snapshot() }, ownershipCurrent: ownsContext,
            probe: { (await self.probeAuthenticatedIdentity(endpoint: context.endpoint, stored: selected)).identity })
        guard let network else {
            recordPlaybackRouteState(stage: "preparedFallbackRevalidationRejected",
                reason: "identityPathOrOwnershipChanged", extra: ["elapsedMs": Self.elapsedMilliseconds(since: started)])
            return nil
        }
        let refreshed = JellyfinPreparedContext(client: context.client, endpoint: context.endpoint,
            owner: context.owner, session: context.session, network: network,
            primary: context.primary, selected: selected, selection: context.selection)
        guard playbackContextIsCurrent(refreshed) else { return nil }
        verifiedFallbackContext = (refreshed, Date())
        recordPlaybackRouteState(stage: "preparedFallbackRevalidated", reason: "sameServerAndAccountOnCurrentPath",
            extra: ["startedPathGeneration": String(context.network.pathGeneration),
                "preparedPathGeneration": String(network.pathGeneration), "ownEndpointTokenUsed": "true",
                "elapsedMs": Self.elapsedMilliseconds(since: started), "mediaRenegotiated": "false"])
        return refreshed
    }

    private func resolvePlaybackContext() async throws -> JellyfinPreparedContext {
        guard let primaryClient = libraryClient else {
            recordPlaybackRouteState(stage: "contextResolutionRejected", reason: "missingLibraryClient")
            throw JellyfinLibraryError.missingSession
        }
        try Task.checkCancellation()
        let network = PlaybackNetworkObserver.shared.snapshot()
        let session = responseScope.sessionID
        let selectedEndpoint = verifiedLANPlaybackEndpoint ?? configuredPlaybackEndpoint ?? endpoint
        let primary = KeychainStore.shared.loadJellyfinSession(endpoint: primaryClient.configuration.url)
        let original = JellyfinPreparedContext(client: primaryClient, endpoint: selectedEndpoint,
            owner: playbackContextOwnerID, session: session, network: network, primary: primary, selected: nil,
            selection: verifiedLANPlaybackEndpoint != nil ? "verifiedSameServerLAN"
                : configuredPlaybackEndpoint != nil ? "configuredPlaybackEndpoint" : "libraryEndpoint")
        guard network.cacheKey == "cellular", NetworkHostClassifier.isPrivate(selectedEndpoint.host),
              let expectedUser = userID, let primary,
              primary.endpointString == primaryClient.configuration.url.absoluteString,
              primary.accessToken == primaryClient.accessToken, primary.userID == expectedUser else { return original }
        if let cached = verifiedFallbackContext,
           JellyfinAuthenticatedFallbackPolicy.canReuse(age: Date().timeIntervalSince(cached.observedAt)),
           playbackContextIsCurrent(cached.context) {
            recordPlaybackRouteState(stage: "authenticatedPlaybackContext", reason: "cachedCurrentNetworkOwnSession",
                extra: ["selection": cached.context.selection, "selectedAddressKind": "publicDomain",
                        "selectedScheme": cached.context.endpoint.scheme ?? "unknown",
                        "selectedPort": cached.context.endpoint.port.map(String.init) ?? "default",
                        "playbackRouteChanged": "true", "ownEndpointTokenUsed": "true"])
            return cached.context
        }
        identityVerificationTask?.cancel()
        let started = Date()
        let reference = verifiedPrimaryIdentity.flatMap {
            $0.session == session && JellyfinAuthenticatedFallbackPolicy.canUsePrimaryIdentity(
                age: Date().timeIntervalSince($0.observedAt)) ? $0.identity : nil
        }
        let candidates = endpointCandidates.compactMap { target -> (URL, StoredJellyfinSession)? in
            guard target != primaryClient.configuration.url, !NetworkHostClassifier.isPrivate(target.host),
                  let saved = KeychainStore.shared.loadJellyfinSession(endpoint: target),
                  saved.endpointString == target.absoluteString, saved.userID == expectedUser,
                  !saved.accessToken.isEmpty else { return nil }
            return (target, saved)
        }
        guard !candidates.isEmpty else { return original }
        let overlapping: JellyfinOverlappingIdentityProbes?
        if reference != nil, network.pathGeneration != 0, let first = candidates.first {
            overlapping = JellyfinOverlappingIdentityProbes(candidateEndpoint: first.0,
                network: network, session: session,
                primary: { await self.probeAuthenticatedIdentity(endpoint: primaryClient.configuration.url, stored: primary) },
                candidate: { await self.probeAuthenticatedIdentity(endpoint: first.0, stored: first.1) })
            recordPlaybackRouteState(stage: "authenticatedOriginProbesStarted", reason: "overlapFirstOwnPublicSession",
                extra: ["publicProbeCount": "1", "candidateProbePathGeneration": String(network.pathGeneration)])
        } else {
            overlapping = nil
        }
        defer { overlapping?.cancel() }
        let base: JellyfinOverlappingIdentityProbes.Result
        if let overlapping {
            base = await overlapping.primaryResult()
        } else {
            base = await probeAuthenticatedIdentity(endpoint: primaryClient.configuration.url, stored: primary)
        }
        try Task.checkCancellation()
        guard playbackContextCredentialsCurrent(original) else { throw CancellationError() }
        if let identity = base.identity, identity.userID == expectedUser {
            // A positive primary response may publish only on the path it tested.
            guard playbackContextIsCurrent(original) else { throw CancellationError() }
            verifiedPrimaryIdentity = (identity, session, Date())
            recordPlaybackRouteState(stage: "authenticatedPlaybackContext", reason: "primaryReachable",
                extra: ["primaryHTTPStatus": "200", "playbackRouteChanged": "false"])
            return original
        }
        // The failed private attempt is only a trigger to test a CURRENT public
        // path. It is never authorization to reuse a response across paths.
        guard JellyfinAuthenticatedFallbackPolicy.primaryIsUnreachable(status: base.status, failure: base.failure),
              let reference else {
            recordPlaybackRouteState(stage: "contextResolutionRejected", reason: "primaryNotTransportFailureOrIdentityUnavailable",
                extra: ["primaryHTTPStatus": base.status.map(String.init) ?? "none", "primaryFailure": base.failure ?? "none",
                        "hasFreshPrimaryIdentity": String(reference != nil)])
            guard playbackContextIsCurrent(original) else { throw CancellationError() }
            return original
        }
        for (target, saved) in candidates {
            // At most one new own-origin probe if the path changes during it.
            for candidateAttempt in 0..<2 {
                var candidateNetwork = PlaybackNetworkObserver.shared.snapshot()
                guard JellyfinAuthenticatedFallbackPolicy.canProbeCurrentPublic(startedOn: network,
                    current: candidateNetwork, startedSession: session, currentSession: responseScope.sessionID,
                    primaryStatus: base.status, primaryFailure: base.failure,
                    credentialsUnchanged: playbackContextCredentialsCurrent(original), cancelled: Task.isCancelled) else {
                    throw CancellationError()
                }
                guard let currentSaved = KeychainStore.shared.loadJellyfinSession(endpoint: target),
                      currentSaved.endpointString == saved.endpointString,
                      currentSaved.accessToken == saved.accessToken,
                      currentSaved.userID == saved.userID else { throw CancellationError() }
                let probe: JellyfinOverlappingIdentityProbes.Result
                let reusedOverlap: Bool
                if candidateAttempt == 0, let overlapping, overlapping.candidateEndpoint == target {
                    guard let result = await overlapping.candidateResult(on: candidateNetwork,
                        session: responseScope.sessionID,
                        credentialsCurrent: playbackContextCredentialsCurrent(original)) else {
                        recordPlaybackRouteState(stage: "authenticatedOriginProbeDiscarded", reason: "overlapOwnershipChanged",
                            extra: ["candidateAttempt": String(candidateAttempt)])
                        // The speculative request consumes attempt zero even
                        // when its path changed before we could await it.
                        continue
                    }
                    candidateNetwork = overlapping.candidateNetwork
                    probe = result
                    reusedOverlap = true
                } else {
                    probe = await probeAuthenticatedIdentity(endpoint: target, stored: saved)
                    reusedOverlap = false
                }
                recordPlaybackRouteState(stage: "authenticatedOriginProbeCompleted",
                    reason: reusedOverlap ? "overlappedOwnSession" : "freshOwnSession",
                    extra: ["candidateAttempt": String(candidateAttempt),
                        "candidateProbePathGeneration": String(candidateNetwork.pathGeneration)])
                try Task.checkCancellation()
                guard playbackContextCredentialsCurrent(original),
                      KeychainStore.shared.loadJellyfinSession(endpoint: target)?.endpointString == saved.endpointString,
                      KeychainStore.shared.loadJellyfinSession(endpoint: target)?.accessToken == saved.accessToken,
                      KeychainStore.shared.loadJellyfinSession(endpoint: target)?.userID == expectedUser else { throw CancellationError() }
                let current = PlaybackNetworkObserver.shared.snapshot()
                guard JellyfinAuthenticatedIdentity.canPublish(startedOn: candidateNetwork, current: current,
                    startedSession: session, currentSession: responseScope.sessionID, cancelled: Task.isCancelled) else {
                    recordPlaybackRouteState(stage: "authenticatedOriginProbeDiscarded", reason: "candidatePathChanged",
                        extra: ["candidateAttempt": String(candidateAttempt)])
                    if candidateAttempt == 0 { continue }
                    throw CancellationError()
                }
                guard JellyfinAuthenticatedIdentity.matches(primary: reference, candidate: probe.identity,
                    expectedUserID: expectedUser) else { break }
                let chosen = JellyfinPreparedContext(client: makeClient(accessToken: saved.accessToken, at: target),
                    endpoint: target, owner: playbackContextOwnerID, session: session, network: candidateNetwork,
                    primary: primary, selected: saved, selection: "authenticatedOwnSessionFallback")
                verifiedFallbackContext = (chosen, Date())
                recordPlaybackRouteState(stage: "authenticatedPlaybackContext", reason: "sameServerAndAccountCurrentPublicReachable",
                    extra: ["selection": chosen.selection, "selectedAddressKind": "publicDomain",
                        "selectedScheme": target.scheme ?? "unknown", "selectedPort": target.port.map(String.init) ?? "default",
                        "primaryHTTPStatus": base.status.map(String.init) ?? "none", "primaryFailure": base.failure ?? "none",
                        "primaryProbePathGeneration": String(network.pathGeneration),
                        "candidateProbePathGeneration": String(candidateNetwork.pathGeneration),
                        "primaryFailureOnlyTriggersProbe": "true", "candidateHTTPStatus": probe.status.map(String.init) ?? "none",
                        "candidateExpectedUser": "true", "sameServerAndAccount": "true", "ownEndpointTokenUsed": "true",
                        "redirectsAllowed": "false", "playbackRouteChanged": "true",
                        "contextProbeMs": Self.elapsedMilliseconds(since: started)])
                return chosen
            }
        }
        guard playbackContextIsCurrent(original) else { throw CancellationError() }
        return original
    }

    private func playbackPreferenceKey(for entry: JellyfinMediaEntry) -> String? {
        userID.map {
            LocalPlaybackResumeStore.key(server: endpoint, account: "jellyfin:\($0)",
                path: "jellyfin:\(entry.id):\(entry.mediaSourceID ?? "")",
                byteLength: entry.mediaSize.map(Int64.init), modifiedAt: nil)
        }
    }

    func entryWithLocalCheckpoint(_ entry: JellyfinMediaEntry) -> JellyfinMediaEntry {
        guard let key = playbackPreferenceKey(for: entry),
              let local = LocalPlaybackResumeStore.shared.entry(for: key),
              JellyfinResumePosition.prefersLocal(updatedAt: local.updatedAt,
                serverPlayedAt: entry.serverLastPlayedAt,
                serverHasPosition: entry.effectivePlaybackPositionTicks != nil,
                serverMarkedPlayed: entry.serverMarkedPlayed) else { return entry }
        var resolved = entry
        resolved.playbackPositionTicks = PlaybackPositionPolicy.ticks(for: local.positionSeconds)
        return resolved
    }

    func savedPlaybackTrackSelection(for entry: JellyfinMediaEntry) -> JellyfinPlaybackSelection? {
        guard let key = playbackPreferenceKey(for: entry),
              let saved = LocalPlaybackResumeStore.shared.entry(for: key) else { return nil }
        let restored = saved.restoredTrackSelection(
            audioIDs: entry.audioTracks.map(\.index), subtitleIDs: entry.subtitleTracks.map(\.index),
            defaultAudio: entry.defaultAudioStreamIndex, defaultSubtitle: entry.preferredSubtitleStreamIndex)
        return JellyfinPlaybackSelection(audioStreamIndex: restored.audio, subtitleStreamIndex: restored.subtitle)
    }

    private func makePlaybackRequest(
        for entry: JellyfinMediaEntry,
        selection: JellyfinPlaybackSelection? = nil,
        forcedServerBitrate: Int? = nil,
        forcedStartTimeTicks: Int? = nil,
        forcedServerReason: String? = nil,
        forcesOriginalPlayback: Bool = false,
        forcesExperimentalOriginalPlayback: Bool = false,
        prefersFastStartupDirectPlay: Bool = false,
        selectedQualityID: String? = nil,
        usesGreenfieldPlayback: Bool = false,
        requestedAt: Date,
        playbackTraceID providedTraceID: String? = nil,
        entrySource: String? = nil
    ) async throws -> MediaPlaybackRequest? {
        guard let client, entry.isPlayable else { return nil }
        if let context = scopedPlaybackContext, !playbackContextIsCurrent(context) { throw CancellationError() }
        recordPlaybackRouteState(stage: "playbackPreparation")
        let playbackTraceID = (providedTraceID?.isEmpty == false ? providedTraceID! : PlaybackColdStartTracer.makeTraceID())
        if entry.kind != .audio {
            let plannedTicks = max(forcedStartTimeTicks ?? entry.effectivePlaybackPositionTicks ?? 0, 0)
            let plannedSeconds = Double(plannedTicks) / 10_000_000
            PlaybackColdStartTracer.shared.recordPlayTap(
                traceID: playbackTraceID,
                entrySource: entrySource ?? forcedServerReason ?? "jellyfin.store",
                isResume: plannedTicks > 0,
                plannedStartSeconds: plannedSeconds,
                container: Self.firstContainer(entry.container),
                bitrate: entry.mediaBitrate,
                networkType: PlaybackNetworkObserver.shared.snapshot().cacheKey
            )
        }
        record("diagnostics.jellyfin.resume_request_created", level: .info,
               details: resumeDiagnosticDetails(for: entry).merging([
                   "playbackTraceID": playbackTraceID,
                   "forcedStartTimeTicks": forcedStartTimeTicks.map(String.init) ?? "none"
               ]) { _, new in new })
        if entry.kind == .audio {
            var parameters = Paths.GetAudioStreamParameters()
            parameters.container = entry.container
            parameters.isStatic = true
            guard let apiStreamURL = client.url(
                with: Paths.getAudioStream(itemID: entry.id, parameters: parameters),
                queryAPIKey: true
            ) else {
                throw JellyfinLibraryError.missingPlaybackURL
            }
            let streamURL = preferredPlaybackURL(apiStreamURL)
            let extensionHint = entry.container
                .flatMap { $0.split(separator: ",", maxSplits: 1).first }
                .map(String.init)
            return MediaPlaybackRequest(
                requestedAt: requestedAt,
                url: streamURL,
                title: entry.title,
                allowsSelfSignedCertificates: requiresCertificateBypass(for: streamURL),
                source: .jellyfin,
                contentKind: .audio,
                fileExtensionOverride: extensionHint,
                initialPosition: entry.effectivePlaybackProgress,
                initialOrientationMode: .automatic,
                isPrivateNetworkRoute: playbackRouteIsPrivate,
                playbackTracker: makePlaybackTracker(
                    for: entry,
                    playbackTraceID: playbackTraceID,
                    playMethod: .directPlay,
                    playSessionID: nil,
                    mediaSourceID: entry.mediaSourceID,
                    subtitleStreamIndex: nil
                ),
                playbackTraceID: playbackTraceID,
                audioLyricsURL: client.url(with: Paths.getLyrics(itemID: entry.id), queryAPIKey: true)
            )
        }

        let requestedAudioStreamIndex = selection?.audioStreamIndex
            ?? entry.defaultAudioStreamIndex
        let selectedSubtitleStreamIndex = selection == nil
            ? entry.preferredSubtitleStreamIndex
            : selection?.subtitleStreamIndex
        let isDiscImage = Self.firstContainer(entry.container) == "iso"
            || entry.mediaPath.map { ($0 as NSString).pathExtension.lowercased() == "iso" } == true
        if usesGreenfieldPlayback && isDiscImage {
            guard let route = await preferredOriginalPlaybackRoute(for: entry, client: client,
                playbackTraceID: playbackTraceID) else {
                throw JellyfinLibraryError.missingPlaybackURL
            }
            let isoCacheKey = ISOIndexCacheKey(
                sourceIdentity: "jellyfin|\(endpoint.host ?? "")|\(entry.id)|\(entry.mediaSourceID ?? "")|\(entry.mediaPath ?? "")",
                fileSize: entry.mediaSize.map(Int64.init),
                modifiedAt: nil
            )
            let prepared = try await ISOPlaybackAdapter.prepare(
                sourceURL: route.handoffURL,
                allowsSelfSignedCertificates: route.allowsSelfSignedCertificates,
                playbackTraceID: playbackTraceID,
                cacheKey: isoCacheKey
            )
            return MediaPlaybackRequest(
                requestedAt: requestedAt,
                url: prepared.playbackURL,
                title: entry.title,
                source: .jellyfin,
                contentKind: .discImage,
                fileExtensionOverride: prepared.fileExtension,
                initialPosition: entry.effectivePlaybackProgress,
                prefersSubtitlesDisabled: selectedSubtitleStreamIndex == nil,
                initialOrientationMode: .landscape,
                totalDurationSeconds: entry.runTimeTicks.map { Double($0) / 10_000_000 },
                isPrivateNetworkRoute: route.isPrivateNetworkRoute,
                playbackTracker: prepared.makePlaybackTracker(reportingTo: makePlaybackTracker(for: entry, playbackTraceID: playbackTraceID, playMethod: .directPlay,
                    playSessionID: nil, mediaSourceID: entry.mediaSourceID,
                    subtitleStreamIndex: selectedSubtitleStreamIndex)),
                externalHandoffResource: MediaPlaybackResource(url: route.handoffURL,
                    fileExtensionOverride: "iso", allowsSelfSignedCertificates: route.allowsSelfSignedCertificates),
                // The extracted title retains its embedded stream indexes.
                // Carry the detail selection through this early return too.
                sourceAudioTracks: entry.audioTracks.map {
                    MediaPlaybackSourceTrack(id: $0.index, name: $0.title)
                },
                sourceSubtitleTracks: entry.subtitleTracks.map {
                    MediaPlaybackSourceTrack(id: $0.index, name: $0.title)
                },
                selectedSourceAudioTrackID: requestedAudioStreamIndex,
                selectedSourceSubtitleTrackID: selectedSubtitleStreamIndex,
                playbackTraceID: playbackTraceID,
                chapters: entry.chapters
            )
        }

        let selectedSubtitleCodec = entry.subtitleTracks
            .first(where: { $0.index == selectedSubtitleStreamIndex })?
            .codec
        let rendersBitmapSubtitleLocally = usesGreenfieldPlayback
            && GreenfieldPlaybackControls.canDecodeBitmapSubtitle(selectedSubtitleCodec)
        var selectedAudioStreamIndex = requestedAudioStreamIndex
        var selectedAudioCodec = entry.audioTracks
            .first(where: { $0.index == selectedAudioStreamIndex })?
            .codec
        let selectedSubtitleTrackOrdinal = selectedSubtitleStreamIndex.flatMap { selectedIndex in
            entry.subtitleTracks.firstIndex { $0.index == selectedIndex }
        }

        // The route's delivery evidence can rule out an original whose
        // bitrate is far beyond what the route delivers. Start, resume and
        // restart read the same assessment, so they make the same choice.
        // Never wait for a new probe on the Play path.
        let startupNetwork = PlaybackNetworkObserver.shared.snapshot()
        let startupRoute = playbackEndpoint ?? endpoint
        recordPlaybackRouteState(stage: "playRequested", extra: ["playbackTraceID": playbackTraceID])
        let startupOrigin = Self.originURL(for: startupRoute)?.absoluteString
            ?? startupRoute.absoluteString
        let startupRouteKey = "\(startupOrigin)|\(startupNetwork.cacheKey)"
        let routeAssessment = routeCapacityAssessment(
            routeKey: startupRouteKey, networkKey: startupNetwork.cacheKey)
        let knownCapacity = routeAssessment.capacity
        let exploresCellularRoute = usesGreenfieldPlayback && startupNetwork.cacheKey == "cellular"
            && !playbackRouteIsPrivate && forcedServerBitrate == nil && forcedServerReason == nil
            && !forcesOriginalPlayback && !forcesExperimentalOriginalPlayback
        let originalVerdict = PlaybackRouteDecisionPolicy.originalVerdict(
            sourceBitrate: entry.mediaBitrate, assessment: routeAssessment,
            exploresCellular: exploresCellularRoute)
        let exploresOriginal = exploresCellularRoute
            && (originalVerdict == .explore || originalVerdict == .unknownDemand)
        PlaybackRecentThroughputStore.shared.bindRoute(traceID: playbackTraceID, routeKey: startupRouteKey,
            awaitingOriginalValidation: exploresOriginal || forcedServerReason == "bitrateUpshift")
        if exploresOriginal {
            scheduleBitrateMeasurementIfNeeded(client: client, originalSourceBitrate: entry.mediaBitrate,
                networkSnapshot: startupNetwork)
        }
        record("diagnostics.jellyfin.playback_preparing", level: .info, details: [
            "stage": "routeCapacityEvidence", "playbackTraceID": playbackTraceID,
            "network": startupNetwork.cacheKey,
            "capacitySource": routeAssessment.basis.rawValue,
            "capacity": knownCapacity.map(String.init) ?? "none",
            "capacityBoundsBothSides": String(routeAssessment.boundsBothSides),
            "playbackCapacity": routeAssessment.sustained.map(String.init) ?? "none",
            "renditionLowerBound": routeAssessment.renditionLowerBound.map(String.init) ?? "none",
            "probeCapacity": routeAssessment.probe.map(String.init) ?? "none",
            "probeAgeSeconds": bitrateMeasurements[startupRouteKey].map {
                String(Int(Date().timeIntervalSince($0.measuredAt)))
            } ?? "none",
            "sourceBitrate": entry.mediaBitrate.map(String.init) ?? "unknown",
            "originalVerdict": originalVerdict.rawValue,
            "restoredSamples": String(PlaybackRecentThroughputStore.shared.restoredRouteSampleCount)
        ])
        // Private routes and an explicit original keep the original whatever
        // the evidence says.
        let knownInsufficientOriginalBandwidth = usesGreenfieldPlayback
            && forcedServerBitrate == nil
            && !playbackRouteIsPrivate
            && !forcesOriginalPlayback && !forcesExperimentalOriginalPlayback
            && originalVerdict.prefersServerRendition
        let prefersOriginalStream = usesGreenfieldPlayback
            && forcedServerBitrate == nil && !knownInsufficientOriginalBandwidth
        // Probe without creating a proxy or opening a decoder.
        let startsOriginalProbe = usesGreenfieldPlayback
            && !knownInsufficientOriginalBandwidth
            && !playbackRouteIsPrivate
            && !forcesOriginalPlayback && !forcesExperimentalOriginalPlayback
            && forcedServerReason == nil
            && GreenfieldOriginalPlaybackPolicy.allowsOriginal(
                forcedServerBitrate: forcedServerBitrate,
                audioRequiresTranscode: Self.requiresPlaybackAudioTranscode(
                    audioCodec: selectedAudioCodec, usesGreenfieldPlayback: true),
                subtitleRequiresServer: selectedSubtitleStreamIndex != nil
                    && !rendersBitmapSubtitleLocally
                    && !prefersFastStartupDirectPlay
                    && Self.requiresBurnIn(subtitleCodec: selectedSubtitleCodec),
                routeIsPrivate: false, explicitOriginal: false, remoteBitrateFits: true)
        let warmup = originalRouteWarmup.flatMap {
            $0.itemID == entry.id && Date().timeIntervalSince($0.startedAt) < 30 ? $0 : nil
        }
        let originalProbeTask: Task<URL?, Never>? = (startsOriginalProbe || warmup != nil) ? Task {
            if let warmup {
                @MainActor func stillMatches() -> Bool {
                    PlaybackOriginalWarmupPolicy.matches(warmedEndpoint: warmup.endpoint,
                        currentEndpoint: playbackEndpoint ?? endpoint, warmedNetwork: warmup.network,
                        currentNetwork: PlaybackNetworkObserver.shared.snapshot().cacheKey)
                }
                if stillMatches(), let url = await PlaybackOriginalRouteRace.consume(warmup.task),
                   !Task.isCancelled, stillMatches() {
                    record("diagnostics.jellyfin.playback_preparing", level: .info,
                        details: ["stage": "originalRouteWarmupReused", "playbackTraceID": playbackTraceID])
                    return url
                }
                warmup.task.cancel()
                record("diagnostics.jellyfin.playback_preparing", level: .info,
                    details: ["stage": "originalRouteWarmupInvalidated",
                              "reason": "routeOrNetworkChangedOrUnavailable", "playbackTraceID": playbackTraceID])
            }
            guard !Task.isCancelled else { return nil }
            return await probeJellyfinOriginalURL(for: entry, client: client,
                playbackTraceID: playbackTraceID)
        } : nil
        defer { originalProbeTask?.cancel() }
        let originalSourceBitrate = startsOriginalProbe ? entry.mediaBitrate : nil

        if !prefersOriginalStream,
           forcedServerBitrate == nil,
           forcedServerReason == nil,
           !forcesOriginalPlayback,
           !forcesExperimentalOriginalPlayback,
           // Greenfield takes its rendition from the route assessment, so
           // its first frame does not wait behind a new probe.
           !usesGreenfieldPlayback {
            await ensureBitrateMeasurementIfNeeded(client: client,
                originalSourceBitrate: originalSourceBitrate)
        }

        let bitrateDecision = playbackBitrateDecision(originalSourceBitrate: originalSourceBitrate,
            usesGreenfieldPlayback: usesGreenfieldPlayback)
        // Direct-play eligibility and the server transcoding target solve two
        // different problems. A measured 60+ Mbps Wi-Fi route should be allowed
        // to direct-play a matching source instead of being forced through the
        // old 30 Mbps transcoding ceiling. When transcoding really is needed,
        // cap automatic remote HLS at 20 Mbps so the server can produce the first
        // segment quickly; explicit quality choices remain exact.
        let directPlayBudget = bitrateDecision.directPlayMaximumBitrate
        let automaticCeiling = playbackRouteIsPrivate
            ? directPlayBudget
            : min(directPlayBudget, 20_000_000)
        // Greenfield on a public route takes its automatic rendition from
        // the same route assessment as the original verdict, under the
        // policy ceiling. The legacy probe budget above no longer caps it.
        let renditionCeiling = PlaybackRouteDecisionPolicy.renditionCeiling(
            networkBitrateCap: startupNetwork.bitrateCap)
        let deliveryRendition: Int? = usesGreenfieldPlayback && !playbackRouteIsPrivate
            ? PlaybackRouteDecisionPolicy.startupBitrate(
                capacity: knownCapacity, ceiling: renditionCeiling,
                unknownCapacityBitrate: startupNetwork.fallbackBitrate)
            : nil
        let assessedRendition = deliveryRendition.map { ceiling in
            knownInsufficientOriginalBandwidth && ceiling >= 8_000_000
                ? PlaybackTranscodeSupplyPolicy.reserveRendition(ceiling) : ceiling
        }
#if DEBUG
        // A one-process, explicitly launched test fixture can hold the initial
        // rendition constant while the media proxy changes delivery speed.
        let testStartupCeiling = Int(ProcessInfo.processInfo.environment[
            "NASTART_TEST_STARTUP_HLS_BPS"] ?? "").flatMap {
                (1_000_000...20_000_000).contains($0) ? $0 : nil
            }
#else
        let testStartupCeiling: Int? = nil
#endif
        let maxBitrate = forcedServerBitrate
            ?? (usesGreenfieldPlayback ? testStartupCeiling : nil)
            ?? assessedRendition
            ?? automaticCeiling
        let sourceBitrateFitsDirectBudget = entry.mediaBitrate.map {
            $0 <= directPlayBudget
        } ?? false
        let largeRemoteOriginalRisk = !prefersOriginalStream && Self.requiresServerPlaybackForLargeRemoteOriginal(
            container: entry.container,
            bitrate: entry.mediaBitrate,
            byteSize: entry.mediaSize,
            routeIsPrivate: playbackRouteIsPrivate
        ) && (!usesGreenfieldPlayback || GreenfieldOriginalPlaybackPolicy.retainsLargeRemoteGuard(
            networkKey: bitrateDecision.networkKey, bandwidthBasis: bitrateDecision.basis,
            sourceBitrate: entry.mediaBitrate, originalBudget: directPlayBudget))
        let automaticSourceBitrateFitsDirectBudget = sourceBitrateFitsDirectBudget
            && !largeRemoteOriginalRisk
            // One verdict per request: the legacy budget does not reopen an
            // original the route assessment has ruled out.
            && !knownInsufficientOriginalBandwidth
        let canUseExperimentalOriginalPlayback = forcesExperimentalOriginalPlayback
            && forcedServerBitrate == nil
            && forcedServerReason == nil
        let routeCanAttemptOriginalPlayback = prefersOriginalStream || playbackRouteIsPrivate
            || forcesOriginalPlayback
            || canUseExperimentalOriginalPlayback
            || automaticSourceBitrateFitsDirectBudget
        if routeCanAttemptOriginalPlayback,
           forcedServerBitrate == nil,
           forcedServerReason == nil,
           let startupAudioTrack = Self.directPlayableStartupAudioTrack(
               in: entry,
               selectedAudioStreamIndex: selectedAudioStreamIndex,
               usesGreenfieldPlayback: usesGreenfieldPlayback
           ) {
            record(
                "diagnostics.jellyfin.playback_preparing",
                level: .info,
                details: [
                    "mode": "directPlayableAudioSelected",
                    "fromAudioStreamIndex": selectedAudioStreamIndex.map(String.init) ?? "default",
                    "fromAudioCodec": selectedAudioCodec ?? "-",
                    "toAudioStreamIndex": "\(startupAudioTrack.index)",
                    "toAudioCodec": startupAudioTrack.codec ?? "-",
                    "playbackTraceID": playbackTraceID,
                    "reason": "avoidInitialServerHLS",
                    "network": bitrateDecision.networkKey,
                    "sourceBitrate": entry.mediaBitrate.map(String.init) ?? "-"
                ]
            )
            selectedAudioStreamIndex = startupAudioTrack.index
            selectedAudioCodec = startupAudioTrack.codec
        }
        let selectedAudioTrackOrdinal = selectedAudioStreamIndex.flatMap { selectedIndex in
            entry.audioTracks.firstIndex { $0.index == selectedIndex }
        }
        record(
            "diagnostics.jellyfin.playback_preparing",
            level: .info,
            details: [
                "itemKind": entry.kind.rawValue,
                "container": entry.container ?? "-",
                "subtitleCodec": selectedSubtitleCodec ?? "-",
                "audioCodec": selectedAudioCodec ?? "-",
                "subtitleStreamIndex": selectedSubtitleStreamIndex.map(String.init) ?? "none",
                "audioStreamIndex": selectedAudioStreamIndex.map(String.init) ?? "default",
                "bitrateBasis": bitrateDecision.basis,
                "maximumBitrate": "\(maxBitrate)",
                "originalVerdict": originalVerdict.rawValue,
                "renditionCeiling": assessedRendition == nil ? "legacyBudget" : "\(renditionCeiling)",
                "networkMaximumBitrate": "\(bitrateDecision.maximumBitrate)",
                "directPlayMaximumBitrate": "\(directPlayBudget)",
                    "largeRemoteOriginalRisk": largeRemoteOriginalRisk ? "yes" : "no",
                    "requestReason": forcedServerReason ?? "initialPlayback",
                    "playbackTraceID": playbackTraceID,
                    "allowsDirectPlay": "preferred",
                    "experimentalOriginal": canUseExperimentalOriginalPlayback ? "yes" : "no",
                "defaultMode": prefersOriginalStream ? "originalFirst" : "adaptiveAuto",
                "deviceFamily": MediaPlaybackCapabilities.current.deviceFamily,
                "osVersion": MediaPlaybackCapabilities.current.osVersion
            ]
        )
        do {
            let requestedStartTimeTicks = max(
                forcedStartTimeTicks ?? entry.effectivePlaybackPositionTicks ?? 0,
                0
            )
            let prepared: JellyfinPreparedPlayback
            // Use the same original-stream engine as device files. Explicit quality
            // and unsupported audio/subtitles retain server negotiation.
            let requiresSelectedAudioTranscode = Self.requiresPlaybackAudioTranscode(
                audioCodec: selectedAudioCodec, usesGreenfieldPlayback: usesGreenfieldPlayback)
            let prefersRemoteOriginalPlayback = (prefersOriginalStream || automaticSourceBitrateFitsDirectBudget)
                && !requiresSelectedAudioTranscode
            let requiresDeviceCompatibilityTranscode = !usesGreenfieldPlayback && Self.requiresDeviceCompatibilityTranscode(
                audioCodec: selectedAudioCodec
            )
            let defersServerRenderedSubtitleForFastStartup = prefersFastStartupDirectPlay
                && !rendersBitmapSubtitleLocally
                && forcedServerBitrate == nil
                && forcedServerReason == nil
                && selectedSubtitleStreamIndex != nil
                && Self.requiresBurnIn(subtitleCodec: selectedSubtitleCodec)
            if defersServerRenderedSubtitleForFastStartup {
                record(
                    "diagnostics.jellyfin.playback_preparing",
                    level: .info,
                    details: [
                        "mode": "fastStartupSubtitleDeferred",
                        "playbackTraceID": playbackTraceID,
                        "reason": "avoidInitialServerHLS",
                        "subtitleCodec": selectedSubtitleCodec ?? "-",
                        "subtitleStreamIndex": selectedSubtitleStreamIndex.map(String.init) ?? "none",
                        "network": bitrateDecision.networkKey,
                        "sourceBitrate": entry.mediaBitrate.map(String.init) ?? "-"
                    ]
                )
            }
            let requiresServerSubtitleRendering = selectedSubtitleStreamIndex != nil
                && !rendersBitmapSubtitleLocally
                && !defersServerRenderedSubtitleForFastStartup
                && Self.requiresBurnIn(subtitleCodec: selectedSubtitleCodec)
            // The Debug fixture must hold the starting HLS rendition even if
            // the device has rejoined Wi-Fi or discovered a private NAS route.
            // Otherwise this test can unexpectedly fetch the 82 Mbps original.
            let shouldAttemptDirectPlayback = testStartupCeiling == nil
                && GreenfieldOriginalPlaybackPolicy.allowsOriginal(
                forcedServerBitrate: forcedServerBitrate,
                audioRequiresTranscode: requiresSelectedAudioTranscode || requiresDeviceCompatibilityTranscode,
                subtitleRequiresServer: requiresServerSubtitleRendering,
                routeIsPrivate: playbackRouteIsPrivate, explicitOriginal: forcesOriginalPlayback,
                remoteBitrateFits: prefersRemoteOriginalPlayback,
                experimentalOriginal: canUseExperimentalOriginalPlayback,
                originalFirst: prefersOriginalStream)
            if !shouldAttemptDirectPlayback { originalProbeTask?.cancel() }
            try Task.checkCancellation()
            let directRoute = shouldAttemptDirectPlayback
                ? await preferredOriginalPlaybackRoute(
                    for: entry,
                    client: client,
                    usesGreenfieldPlayback: usesGreenfieldPlayback,
                    playbackTraceID: playbackTraceID,
                    originalProbeTask: originalProbeTask
                )
                : nil
            try Task.checkCancellation()
            if let directRoute {
                let directURL = directRoute.url
                let extensionHint = Self.firstContainer(entry.container) ?? "mp4"
                let directSubtitleSourceURL = Self.requiresBurnIn(subtitleCodec: selectedSubtitleCodec)
                    ? nil
                    : externalSubtitleURL(
                        for: entry,
                        subtitleStreamIndex: selectedSubtitleStreamIndex,
                        client: client
                )
                let directSubtitleURL: URL?
                if let directSubtitleSourceURL,
                   !usesGreenfieldPlayback || requiresCertificateBypass(for: directSubtitleSourceURL) {
                    directSubtitleURL = await JellyfinSubtitleNormalizer.normalize(
                        url: directSubtitleSourceURL,
                        sourceCodec: selectedSubtitleCodec,
                        allowsSelfSignedCertificates: requiresCertificateBypass(
                            for: directSubtitleSourceURL
                        )
                    ) ?? directSubtitleSourceURL
                } else {
                    // Jellyfin's endpoint already returns SRT; Greenfield's
                    // overlay loads/cleans it asynchronously. Do not download
                    // the whole subtitle before opening the video. Keep the
                    // certificate-aware normalizer for self-signed sources.
                    directSubtitleURL = directSubtitleSourceURL
                }
                let externalResource = MediaPlaybackResource(
                    url: directRoute.handoffURL,
                    fileExtensionOverride: extensionHint,
                    subtitleURL: directSubtitleSourceURL
                )
                let internalResource = MediaPlaybackResource(
                    url: directURL,
                    fileExtensionOverride: extensionHint,
                    // Use Jellyfin's UTF-8 SRT conversion for text subtitles
                    // in the in-app VLC path as well as external handoff. This
                    // avoids relying on an embedded ASS font/style that can
                    // render Chinese glyphs as tofu boxes on iOS.
                    subtitleURL: directSubtitleURL,
                    allowsSelfSignedCertificates: directRoute.allowsSelfSignedCertificates
                )
                let mode = "\(directRoute.source)DirectPlay"
                prepared = JellyfinPreparedPlayback(
                    resource: internalResource,
                    externalHandoffResource: externalResource,
                    playSessionID: nil,
                    mediaSourceID: entry.mediaSourceID,
                    playMethod: .directPlay,
                    mode: mode,
                    isPrivateNetworkRoute: directRoute.isPrivateNetworkRoute,
                    allowsSelfSignedCertificates: directRoute.allowsSelfSignedCertificates,
                    playbackTraceID: playbackTraceID
                )
                record(
                    "diagnostics.jellyfin.playback_prepared",
                    level: .info,
                    details: [
                        "mode": mode,
                        "playbackTraceID": playbackTraceID,
                        "container": extensionHint,
                        "playSession": "notRequired",
                        "subtitleCodec": selectedSubtitleCodec ?? "-",
                        "audioCodec": selectedAudioCodec ?? "-",
                        "deviceCompatibilityTranscode": requiresDeviceCompatibilityTranscode ? "yes" : "no",
                        "subtitleStreamIndex": selectedSubtitleStreamIndex.map(String.init) ?? "none",
                        "audioStreamIndex": selectedAudioStreamIndex.map(String.init) ?? "default",
                        "maxBitrate": "unlimitedOriginal",
                        "directPlay": "selected",
                        "remoteOriginalPreferred": prefersRemoteOriginalPlayback ? "yes" : "no",
                        "experimentalOriginal": canUseExperimentalOriginalPlayback ? "yes" : "no",
                        "sourceBitrate": entry.mediaBitrate.map(String.init) ?? "-",
                        "upstream": directRoute.source,
                        "transport": directURL.host == "127.0.0.1" ? "localRangeProxy" : "sourceURL",
                        "prepareMs": Self.elapsedMilliseconds(since: requestedAt)
                    ]
                )
                PlaybackColdStartTracer.shared.recordMediaURLReady(
                    traceID: playbackTraceID,
                    playbackInfoMs: nil,
                    route: .direct,
                    viaLocalProxy: PlaybackColdStartTracer.isLoopbackProxy(directURL)
                )
            } else {
                // A failed explicit original switch must leave the previous
                // stream playing, not label a new server transcode as original.
                if usesGreenfieldPlayback && forcesOriginalPlayback {
                    throw JellyfinLibraryError.missingPlaybackURL
                }
                let isForcedServerPlayback = forcedServerBitrate != nil
                let originalRouteWasSkipped = !shouldAttemptDirectPlayback
                let automaticFallbackReason: String
                if knownInsufficientOriginalBandwidth {
                    automaticFallbackReason = originalVerdict == .lowerBoundTooFar
                        ? "lowerBoundFarBelowSource" : "measuredBandwidthInsufficient"
                } else if largeRemoteOriginalRisk,
                   !playbackRouteIsPrivate,
                   !forcesOriginalPlayback,
                   !canUseExperimentalOriginalPlayback {
                    automaticFallbackReason = "largeRemoteOriginalRisk"
                } else if !routeCanAttemptOriginalPlayback {
                    automaticFallbackReason = "automaticBitrateBudget"
                } else if requiresSelectedAudioTranscode {
                    automaticFallbackReason = "audioTranscodeRequired"
                } else if requiresDeviceCompatibilityTranscode {
                    automaticFallbackReason = "deviceCompatibilityTranscode"
                } else if requiresServerSubtitleRendering {
                    automaticFallbackReason = "serverSubtitleRendering"
                } else {
                    automaticFallbackReason = "routeUnavailable"
                }
                record(
                    "diagnostics.jellyfin.playback_preparing",
                    level: originalRouteWasSkipped || isForcedServerPlayback ? .info : .warning,
                    details: [
                        "mode": isForcedServerPlayback
                            ? "serverHLSRequested"
                            : originalRouteWasSkipped
                                ? "originalRangeSkipped"
                                : "originalRangeUnavailable",
                        "reason": isForcedServerPlayback
                            ? forcedServerReason ?? "runtimeReconfigure"
                                : originalRouteWasSkipped
                                    ? automaticFallbackReason
                                : "routeUnavailable",
                        "playbackTraceID": playbackTraceID,
                        "fallback": "serverHLS",
                        "remoteOriginalPreferred": prefersRemoteOriginalPlayback ? "yes" : "no",
                        "experimentalOriginal": canUseExperimentalOriginalPlayback ? "yes" : "no",
                        "routeCanAttemptOriginal": routeCanAttemptOriginalPlayback ? "yes" : "no",
                        "largeRemoteOriginalRisk": largeRemoteOriginalRisk ? "yes" : "no",
                        "audioTranscodeRequired": requiresSelectedAudioTranscode ? "yes" : "no",
                        "deviceCompatibilityTranscode": requiresDeviceCompatibilityTranscode ? "yes" : "no",
                        "serverSubtitleRendering": requiresServerSubtitleRendering ? "yes" : "no",
                        "maximumBitrate": "\(maxBitrate)",
                        "sourceBitrate": entry.mediaBitrate.map(String.init) ?? "-",
                        "audioCodec": selectedAudioCodec ?? "-",
                        "network": bitrateDecision.networkKey,
                        "directSource": directRoute?.source ?? "-"
                    ]
                )
                prepared = try await negotiatedVideoPlayback(
                    for: entry,
                    audioStreamIndex: selectedAudioStreamIndex,
                    subtitleStreamIndex: selectedSubtitleStreamIndex,
                    subtitleCodec: selectedSubtitleCodec,
                    client: client,
                    maxStreamingBitrate: maxBitrate,
                    allowsDirectPlay: false,
                    startTimeTicks: requestedStartTimeTicks,
                    requestedAt: requestedAt,
                    playbackTraceID: playbackTraceID,
                    usesGreenfieldPlayback: usesGreenfieldPlayback,
                    prewarmsCellularVOD: forcedServerReason == nil && forcedServerBitrate == nil
                )
            }
            if usesGreenfieldPlayback {
                var dolby = entry.dolbyVideo
                let audio = entry.audioTracks.first { $0.index == selectedAudioStreamIndex }
                dolby.audioCodec = audio?.codec
                dolby.audioProfile = audio?.profile
                dolby.audioSpatialFormat = audio?.audioSpatialFormat
                record("diagnostics.jellyfin.playback_prepared", level: .info,
                    details: dolby.diagnosticDetails.merging([
                        "stage": "sourceCapabilities", "playbackTraceID": playbackTraceID,
                        "playMethod": prepared.playMethod.rawValue,
                        "audioCodec": audio?.codec ?? "unknown",
                        "audioDecoderAvailable": String(GreenfieldPlaybackControls.canDecodeOriginalAudio(audio?.codec)),
                        "audioPath": prepared.playMethod == .directPlay ? "ksPlayerPCM" : "serverNegotiated",
                        "metadataEvidence": "jellyfinMediaStream"
                    ]) { _, new in new })
            }
            let playbackTracker = makePlaybackTracker(
                for: entry,
                playbackTraceID: playbackTraceID,
                playMethod: prepared.playMethod,
                playSessionID: prepared.playSessionID,
                mediaSourceID: prepared.mediaSourceID ?? entry.mediaSourceID,
                subtitleStreamIndex: selectedSubtitleStreamIndex,
                proxyURL: prepared.resource.url
            )
            // A private original route may carry the 360 Mbps direct-play
            // budget. Feeding half of that value into a compatibility HLS
            // request would ask Jellyfin for an impractical 180 Mbps
            // transcode. Compatibility startup is latency-oriented, so cap
            // the direct-play fallback envelope before applying the one-step
            // bitrate reduction. Explicit quality choices remain unchanged.
            // On a public Greenfield route the envelope is the policy ceiling:
            // the rendition figured for a start that then played the original
            // must not cap the fallback from it.
            let compatibilityFallbackInitialBitrate = prepared.playMethod == .directPlay
                ? min(assessedRendition == nil ? maxBitrate : renditionCeiling, 20_000_000)
                : maxBitrate
            // Direct-play ASS/SSA subtitles are normalized to an external SRT
            // so VLC does not draw tofu glyphs from the embedded styled track.
            // That also makes VLC report the native subtitle track as disabled.
            // A server HLS fallback still needs the original Jellyfin stream
            // index, otherwise the fallback silently starts without subtitles.
            let preservesServerSubtitleSelection = prepared.playMethod == .directPlay
                && prepared.resource.subtitleURL != nil
            func resolveFallbackRuntime(_ runtimeState: MediaPlaybackRuntimeState?) -> (
                audioStreamIndex: Int?,
                subtitleStreamIndex: Int?,
                subtitleCodec: String?,
                positionSeconds: Double
            ) {
                let runtimeAudioStreamIndex: Int?
                let runtimeSubtitleStreamIndex: Int?
                if prepared.playMethod == .transcode {
                    runtimeAudioStreamIndex = selectedAudioStreamIndex
                    runtimeSubtitleStreamIndex = selectedSubtitleStreamIndex
                } else {
                    runtimeAudioStreamIndex = runtimeState?.audioTrackOrdinal.flatMap { ordinal in
                        entry.audioTracks.indices.contains(ordinal)
                            ? entry.audioTracks[ordinal].index
                            : nil
                    } ?? selectedAudioStreamIndex
                    if runtimeState?.subtitlesDisabled == true,
                       runtimeState?.subtitleSelectionKnown == true,
                       (!preservesServerSubtitleSelection || usesGreenfieldPlayback) {
                        runtimeSubtitleStreamIndex = nil
                    } else {
                        runtimeSubtitleStreamIndex = runtimeState?.subtitleTrackOrdinal.flatMap { ordinal in
                            entry.subtitleTracks.indices.contains(ordinal)
                                ? entry.subtitleTracks[ordinal].index
                                : nil
                        } ?? selectedSubtitleStreamIndex
                    }
                }
                let runtimeSubtitleCodec = entry.subtitleTracks
                    .first(where: { $0.index == runtimeSubtitleStreamIndex })?
                    .codec
                let positionSeconds = runtimeState?.positionSeconds
                    .flatMap { $0 > 0.5 ? $0 : nil }
                    ?? Double(requestedStartTimeTicks) / 10_000_000
                return (runtimeAudioStreamIndex, runtimeSubtitleStreamIndex, runtimeSubtitleCodec, positionSeconds)
            }
            let compatibilityFallbackRequestLoader: ((MediaPlaybackRuntimeState?) async -> MediaPlaybackRequest?)? =
                { [weak self] runtimeState in
                    let resolved = resolveFallbackRuntime(runtimeState)
                    return await self?.adaptiveFallbackRequest(
                        for: entry,
                        audioStreamIndex: resolved.audioStreamIndex,
                        subtitleStreamIndex: resolved.subtitleStreamIndex,
                        subtitleCodec: resolved.subtitleCodec,
                        initialBitrate: compatibilityFallbackInitialBitrate,
                        sourceTraceID: playbackTraceID,
                        startTimeTicks: Self.jellyfinTicks(for: resolved.positionSeconds),
                        runtimeState: runtimeState,
                        usesGreenfieldPlayback: usesGreenfieldPlayback,
                        reducesOriginalWiFiDemand: prepared.playMethod == .directPlay
                    )
                }
            let adaptiveUpgradeRequestLoader: ((Int?, MediaPlaybackRuntimeState?) async -> MediaPlaybackRequest?)? =
                PlaybackAdaptiveBitratePolicy.allowsAutomaticAdjustment(selectedQualityID: selectedQualityID)
                ? { [weak self] targetBitrate, runtimeState in
                    let resolved = resolveFallbackRuntime(runtimeState)
                    return await self?.adaptiveUpgradeRequest(
                        for: entry,
                        audioStreamIndex: resolved.audioStreamIndex,
                        subtitleStreamIndex: resolved.subtitleStreamIndex,
                        currentBitrate: compatibilityFallbackInitialBitrate,
                        targetBitrate: targetBitrate,
                        sourceTraceID: playbackTraceID,
                        startTimeTicks: Self.jellyfinTicks(for: resolved.positionSeconds),
                        runtimeState: runtimeState,
                        usesGreenfieldPlayback: usesGreenfieldPlayback
                    )
                }
                : nil
            // Track changes must use the same negotiated request path for
            // original and transcoded playback. Re-opening the current source
            // with the live playhead prevents a direct-play selection from
            // updating only the VLC menu while the old stream keeps playing.
            let sourceTrackRequestLoader: ((Int?, Int?, MediaPlaybackRuntimeState) async -> MediaPlaybackRequest?) = {
                [weak self] audioStreamIndex, subtitleStreamIndex, runtimeState in
                guard let self else { return nil }
                do {
                    let replacement = try await self.playbackRequest(
                        for: entry,
                        selection: JellyfinPlaybackSelection(
                            audioStreamIndex: audioStreamIndex,
                            subtitleStreamIndex: subtitleStreamIndex
                        ),
                        forcedServerBitrate: prepared.playMethod == .transcode
                            ? maxBitrate
                            : nil,
                        forcedStartTimeTicks: runtimeState.positionSeconds.map {
                            Self.jellyfinTicks(for: $0)
                        },
                        forcedServerReason: "sourceTrackSwitch",
                        forcesOriginalPlayback: forcesOriginalPlayback,
                        forcesExperimentalOriginalPlayback: forcesExperimentalOriginalPlayback,
                        selectedQualityID: selectedQualityID,
                        usesGreenfieldPlayback: usesGreenfieldPlayback
                    )
                    return replacement?.applyingSourceTrackRuntimePreferences(runtimeState)
                } catch {
                    self.record(
                        "diagnostics.jellyfin.playback_failed",
                        level: .error,
                        details: self.diagnosticDetails(for: error).merging([
                            "stage": "sourceTrackSwitch",
                            "audioStreamIndex": audioStreamIndex.map(String.init) ?? "default",
                            "subtitleStreamIndex": subtitleStreamIndex.map(String.init) ?? "none"
                        ]) { current, _ in current }
                    )
                    return nil
                }
            }
            let serverSeekRequestLoader: ((Double, MediaPlaybackRuntimeState) async -> MediaPlaybackRequest?)?
            if prepared.playMethod == .transcode {
                serverSeekRequestLoader = { [weak self] targetSeconds, runtimeState in
                    guard let self else { return nil }
                    do {
                        let replacement = try await self.playbackRequest(
                            for: entry,
                            selection: JellyfinPlaybackSelection(
                                audioStreamIndex: selectedAudioStreamIndex,
                                subtitleStreamIndex: selectedSubtitleStreamIndex
                            ),
                            forcedServerBitrate: maxBitrate,
                            forcedStartTimeTicks: Self.jellyfinTicks(for: targetSeconds),
                            forcedServerReason: "serverSeek",
                            usesGreenfieldPlayback: usesGreenfieldPlayback
                        )
                        return replacement?
                        .applyingParentTraceID(playbackTraceID)
                        .applyingRuntimePreferences(runtimeState)
                    } catch {
                        self.record(
                            "diagnostics.jellyfin.playback_failed",
                            level: .error,
                            details: self.diagnosticDetails(for: error).merging([
                                "stage": "serverSeek",
                                "targetSeconds": String(format: "%.1f", targetSeconds)
                            ]) { current, _ in current }
                        )
                        return nil
                    }
                }
            } else {
                serverSeekRequestLoader = nil
            }
            let qualityOptions = Self.videoQualityOptions(
                sourceBitrate: entry.mediaBitrate,
                sourceVideoDescription: entry.videoDescription
            )
            let effectiveQualityID = selectedQualityID ?? "auto"
            let qualityRequestLoader: ((String, MediaPlaybackRuntimeState) async -> MediaPlaybackRequest?) = {
                [weak self] qualityID, runtimeState in
                guard let self else { return nil }
                let runtimeAudioStreamIndex = runtimeState.audioTrackOrdinal.flatMap { ordinal in
                    entry.audioTracks.indices.contains(ordinal) ? entry.audioTracks[ordinal].index : nil
                } ?? selectedAudioStreamIndex
                let runtimeSubtitleStreamIndex: Int?
                // Greenfield supplies the live source-menu selection, including
                // an explicit Off. The legacy engine still needs its sidecar
                // preservation rule because it reports that sidecar as disabled.
                if runtimeState.subtitlesDisabled,
                   runtimeState.subtitleSelectionKnown,
                   (!preservesServerSubtitleSelection || usesGreenfieldPlayback) {
                    runtimeSubtitleStreamIndex = nil
                } else {
                    runtimeSubtitleStreamIndex = runtimeState.sourceSubtitleStreamIndex
                        ?? runtimeState.activeExternalSubtitleURL.flatMap { url in
                            entry.subtitleTracks.first(where: { track in
                                self.externalSubtitleURL(for: entry, subtitleStreamIndex: track.index, client: client) == url
                            })?.index
                        }
                        ?? runtimeState.subtitleTrackOrdinal.flatMap { ordinal in
                            entry.subtitleTracks.indices.contains(ordinal)
                                ? entry.subtitleTracks[ordinal].index
                                : nil
                        }
                        ?? selectedSubtitleStreamIndex
                }
                let bitrate = Int(qualityID)
                do {
                    let replacement = try await self.playbackRequest(
                        for: entry,
                        selection: JellyfinPlaybackSelection(
                            audioStreamIndex: runtimeAudioStreamIndex,
                            subtitleStreamIndex: runtimeSubtitleStreamIndex
                        ),
                        forcedServerBitrate: bitrate,
                        forcedStartTimeTicks: runtimeState.positionSeconds.map(Self.jellyfinTicks(for:)),
                        forcedServerReason: "qualitySwitch",
                        forcesOriginalPlayback: qualityID == "original",
                        selectedQualityID: qualityID,
                        usesGreenfieldPlayback: usesGreenfieldPlayback
                    )
                    return replacement?
                        .applyingParentTraceID(playbackTraceID)
                        .applyingRuntimePreferences(runtimeState)
                } catch {
                    self.record(
                        "diagnostics.jellyfin.playback_failed",
                        level: .error,
                        details: self.diagnosticDetails(for: error).merging([
                            "stage": "qualitySwitch",
                            "quality": qualityID
                        ]) { current, _ in current }
                    )
                    return nil
                }
            }
            let timelineOffsetSeconds = prepared.playMethod == .transcode
                ? Double(requestedStartTimeTicks) / 10_000_000
                : 0
            let totalDurationSeconds = entry.runTimeTicks.map { Double($0) / 10_000_000 }
            let usesExternalNormalizedSubtitle = prepared.playMethod == .directPlay
                && prepared.resource.subtitleURL != nil
            let disablesServerRenderedSubtitleForFastStartup = prepared.playMethod == .directPlay
                && defersServerRenderedSubtitleForFastStartup
            let validatesOriginal = prepared.playMethod == .directPlay
                && (exploresOriginal || forcedServerReason == "bitrateUpshift")
            if !validatesOriginal {
                PlaybackRecentThroughputStore.shared.validateOriginalRoute(traceID: playbackTraceID)
            }
            let bandwidthRendition = forcedServerReason == "bitrateFallback" || forcedServerReason == "bitrateUpshift"
            let permitsShadowRoute = !playbackRouteIsPrivate || (startupNetwork.cacheKey == "wifi" && bandwidthRendition)
            let canProbeOriginal = usesGreenfieldPlayback && prepared.playMethod == .transcode
                && permitsShadowRoute && (startupNetwork.cacheKey == "cellular" || startupNetwork.cacheKey == "wifi")
                && PlaybackAdaptiveBitratePolicy.allowsAutomaticAdjustment(selectedQualityID: selectedQualityID)
                && !requiresSelectedAudioTranscode && !requiresDeviceCompatibilityTranscode
                && !requiresServerSubtitleRendering
            let probeContext = JellyfinPreparedContextScope.current
            let shadowProbe: (() async -> PlaybackShadowCapacityResult)?
            if canProbeOriginal, let probeContext {
                shadowProbe = { [weak self] in
                    guard let self else { return .init(.ownerReleased) }
                    return await self.measureOriginalHeadroom(context: probeContext, network: startupNetwork)
                }
            } else {
                shadowProbe = nil
            }
            if usesGreenfieldPlayback, prepared.playMethod == .transcode {
                record("diagnostics.jellyfin.shadow_capacity_route", level: .info, details: [
                    "playbackTraceID": playbackTraceID, "enabled": String(shadowProbe != nil),
                    "network": startupNetwork.cacheKey, "privateRoute": String(playbackRouteIsPrivate),
                    "bandwidthRendition": String(bandwidthRendition),
                    "automatic": String(PlaybackAdaptiveBitratePolicy.allowsAutomaticAdjustment(selectedQualityID: selectedQualityID)),
                    "audioRequiresTranscode": String(requiresSelectedAudioTranscode),
                    "deviceRequiresTranscode": String(requiresDeviceCompatibilityTranscode),
                    "subtitleRequiresTranscode": String(requiresServerSubtitleRendering),
                    "contextAvailable": String(probeContext != nil)
                ])
            }
            return MediaPlaybackRequest(
                requestedAt: requestedAt,
                url: prepared.resource.url,
                title: entry.title,
                allowsSelfSignedCertificates: prepared.allowsSelfSignedCertificates,
                source: .jellyfin,
                contentKind: .video,
                fileExtensionOverride: prepared.resource.fileExtensionOverride,
                initialPosition: prepared.playMethod == .transcode
                    ? nil
                    : entry.runTimeTicks.flatMap { duration in
                        guard duration > 0 else { return nil }
                        return min(Double(requestedStartTimeTicks) / Double(duration), 1)
                    },
                externalSubtitleURL: prepared.resource.subtitleURL,
                // Jellyfin has already selected the requested source audio track for HLS.
                // Its single output track can receive a transient VLC identifier while the
                // playlist is opening, so selecting ordinal zero here can abort startup with
                // "Track identifier not found". Let VLC adopt that sole output track itself.
                preferredAudioTrackOrdinal: prepared.playMethod == .transcode
                    ? nil
                    : selectedAudioTrackOrdinal,
                preferredSubtitleTrackOrdinal: prepared.playMethod == .transcode
                    || disablesServerRenderedSubtitleForFastStartup
                    ? nil
                    : selectedSubtitleTrackOrdinal,
                // When Jellyfin supplies a normalized SRT for an ASS/SSA
                // source, disable the embedded styled track first. VLC then
                // renders only the external text track, avoiding tofu boxes
                // and duplicate subtitle lines.
                prefersSubtitlesDisabled: selectedSubtitleStreamIndex == nil
                    || disablesServerRenderedSubtitleForFastStartup
                    || usesExternalNormalizedSubtitle,
                timelineOffsetSeconds: timelineOffsetSeconds,
                totalDurationSeconds: totalDurationSeconds,
                byteLength: entry.mediaSize.map(Int64.init),
                estimatedBitrate: entry.mediaBitrate,
                streamBitrateCeiling: prepared.playMethod == .transcode ? maxBitrate : nil,
                isPrivateNetworkRoute: prepared.isPrivateNetworkRoute,
                playbackTracker: playbackTracker,
                externalHandoffResource: prepared.externalHandoffResource,
                compatibilityFallbackRequestLoader: compatibilityFallbackRequestLoader,
                adaptiveUpgradeRequestLoader: adaptiveUpgradeRequestLoader,
                exploresCellularOriginal: validatesOriginal,
                originalCapacityProbe: shadowProbe,
                sourceAudioTracks: entry.audioTracks.map {
                    MediaPlaybackSourceTrack(id: $0.index, name: $0.title)
                },
                sourceSubtitleTracks: entry.subtitleTracks.map { track in
                    MediaPlaybackSourceTrack(
                        id: track.index,
                        name: track.title,
                        externalURL: Self.requiresBurnIn(subtitleCodec: track.codec)
                            ? nil
                            : externalSubtitleURL(
                                for: entry,
                                subtitleStreamIndex: track.index,
                                client: client
                            )
                    )
                },
                selectedSourceAudioTrackID: selectedAudioStreamIndex,
                selectedSourceSubtitleTrackID: disablesServerRenderedSubtitleForFastStartup
                    ? nil
                    : selectedSubtitleStreamIndex,
                sourceTrackRequestLoader: sourceTrackRequestLoader,
                serverSeekRequestLoader: serverSeekRequestLoader,
                qualityOptions: qualityOptions,
                selectedQualityID: effectiveQualityID,
                qualityRequestLoader: qualityRequestLoader,
                playbackTraceID: playbackTraceID,
                episodeNavigationLoader: usesGreenfieldPlayback && entry.kind == .episode ? { [weak self] in
                    guard let self, let seriesID = entry.seriesID,
                          let episodes = try? await self.loadEpisodes(seriesID: seriesID),
                          let index = episodes.firstIndex(where: { $0.id == entry.id }) else { return nil }
                    func loader(at index: Int) -> (() async -> MediaPlaybackRequest?)? {
                        guard episodes.indices.contains(index) else { return nil }
                        let episode = episodes[index]
                        return { [weak self] in
                            guard let self else { return nil }
                            return try? await self.playbackRequest(for: episode,
                                forcedStartTimeTicks: 0, usesGreenfieldPlayback: usesGreenfieldPlayback)
                        }
                    }
                    let episodeItems = episodes.map { candidate in
                        let option = PlaybackEpisodeOption(
                            id: candidate.id,
                            seasonNumber: candidate.seasonNumber,
                            episodeNumber: candidate.episodeNumber,
                            title: candidate.title,
                            subtitle: candidate.subtitle.isEmpty ? nil : candidate.subtitle,
                            durationSeconds: candidate.runTimeTicks.map { Double($0) / 10_000_000 },
                            progress: candidate.effectivePlaybackProgress,
                            isPlayed: candidate.serverMarkedPlayed,
                            isCurrent: candidate.id == entry.id
                        )
                        return MediaPlaybackEpisodeItem(option: option) { [weak self] preferences in
                            guard let self else { return nil }
                            let qualityID = preferences.selectedQualityID
                            let forcedBitrate = qualityID.flatMap(Int.init)
                            return try? await self.playbackRequest(
                                for: candidate,
                                forcedServerBitrate: forcedBitrate,
                                forcedServerReason: forcedBitrate != nil ? "episodeSwitchQuality" : nil,
                                forcesOriginalPlayback: qualityID == "original",
                                selectedQualityID: qualityID,
                                usesGreenfieldPlayback: usesGreenfieldPlayback
                            )
                        }
                    }
                    return MediaPlaybackEpisodeNavigation(
                        seriesTitle: entry.seriesName,
                        currentEpisodeID: entry.id,
                        introContext: self.userID.flatMap { userID in
                            PlaybackIntroContext(source: .jellyfin, endpoint: self.endpoint, account: userID,
                                seriesID: seriesID, episodeID: entry.id,
                                mediaVersion: entry.mediaSourceID, season: entry.seasonNumber)
                        },
                        previous: loader(at: index - 1),
                        next: loader(at: index + 1),
                        episodes: episodeItems
                    )
                } : nil,
                chapters: entry.chapters
            )
        } catch {
            record(
                "diagnostics.jellyfin.playback_failed",
                level: .error,
                details: diagnosticDetails(for: error)
            )
            throw error
        }
    }

    private static func videoQualityOptions(
        sourceBitrate: Int?,
        sourceVideoDescription: String? = nil
    ) -> [MediaPlaybackQualityOption] {
        let sourceHeight = Self.sourceResolutionHeight(from: sourceVideoDescription)
        let originalDetailParts = [
            sourceHeight.map { Self.resolutionLabel(for: $0) },
            sourceBitrate.flatMap { $0 > 0 ? Self.bitrateLabel($0) : nil }
        ].compactMap { $0 }
        var options = [
            MediaPlaybackQualityOption(
                id: "auto",
                title: NSLocalizedString("player.quality.auto", comment: ""),
                detail: NSLocalizedString("player.quality.auto.detail", comment: "")
            ),
            MediaPlaybackQualityOption(
                id: "original",
                title: NSLocalizedString("player.quality.original", comment: ""),
                detail: originalDetailParts.isEmpty ? nil : originalDetailParts.joined(separator: " · ")
            )
        ]
        let ladder: [(bitrate: Int, tierHeight: Int, title: String)] = [
            (30_000_000, 2160, "4K"),
            (20_000_000, 1080, "1080p"),
            (12_000_000, 1080, "1080p"),
            (10_000_000, 1080, "1080p"),
            (8_000_000, 720, "720p"),
            (4_000_000, 480, "480p"),
            (2_000_000, 480, "480p")
        ]
        let filtered = ladder.filter { tier in
            if let sourceHeight, tier.tierHeight > sourceHeight {
                return false
            }
            if let sourceBitrate, sourceBitrate > 0, tier.bitrate >= sourceBitrate {
                return false
            }
            return true
        }
        options.append(contentsOf: filtered.map { tier in
            MediaPlaybackQualityOption(
                id: String(tier.bitrate),
                title: tier.title,
                detail: Self.bitrateLabel(tier.bitrate)
            )
        })
        return options
    }

    private static func sourceResolutionHeight(from description: String?) -> Int? {
        guard let normalized = description?.uppercased(), !normalized.isEmpty else { return nil }
        if normalized.contains("4K") || normalized.contains("2160") { return 2160 }
        if normalized.contains("1080") { return 1080 }
        if normalized.contains("720") { return 720 }
        if normalized.contains("480") { return 480 }
        if normalized.contains("360") { return 360 }
        return nil
    }

    private static func resolutionLabel(for height: Int) -> String {
        height >= 2000 ? "4K" : "\(height)p"
    }

    private static func qualityTitle(for bitrate: Int) -> String {
        switch bitrate {
        case 25_000_000...: return "4K"
        case 10_000_000...: return "1080p"
        case 5_000_000...: return "720p"
        default: return "480p"
        }
    }

    private static func bitrateLabel(_ bitrate: Int) -> String {
        let mbps = Double(bitrate) / 1_000_000
        if mbps >= 10 || abs(mbps.rounded() - mbps) < 0.05 {
            return String(format: "%.0f Mbps", mbps)
        }
        return String(format: "%.1f Mbps", mbps)
    }

    private func adaptiveFallbackRequest(
        for entry: JellyfinMediaEntry,
        audioStreamIndex: Int?,
        subtitleStreamIndex: Int?,
        subtitleCodec: String?,
        initialBitrate: Int,
        sourceTraceID: String,
        startTimeTicks: Int?,
        runtimeState: MediaPlaybackRuntimeState?,
        usesGreenfieldPlayback: Bool,
        reducesOriginalWiFiDemand: Bool
    ) async -> MediaPlaybackRequest? {
        guard client != nil else { return nil }
        let network = PlaybackNetworkObserver.shared.snapshot()
        let observedCapacity = PlaybackRecentThroughputStore.shared.estimate(
            traceID: sourceTraceID, now: ProcessInfo.processInfo.systemUptime)
        let route = playbackEndpoint ?? endpoint
        let origin = Self.originURL(for: route)?.absoluteString ?? route.absoluteString
        // The same route assessment the start used, held to what the
        // struggling stream is getting now.
        let routeAssessment = routeCapacityAssessment(
            routeKey: "\(origin)|\(network.cacheKey)", networkKey: network.cacheKey)
        let measuredCapacity = routeAssessment.capacity
        let capacity = PlaybackRouteDecisionPolicy.fallbackCapacity(
            live: observedCapacity, route: measuredCapacity)
        guard let target = PlaybackAdaptiveBitratePolicy.target(
            currentCeiling: initialBitrate, capacity: capacity,
            networkKey: network.cacheKey) else { return nil }
        let boundedOriginal = reducesOriginalWiFiDemand && network.cacheKey == "wifi"
        let boundedTarget = min(target, PlaybackRouteDecisionPolicy.renditionCeiling(
            networkBitrateCap: network.bitrateCap))
        let computedFallback = boundedOriginal
            ? PlaybackTranscodeSupplyPolicy.reserveRendition(
                PlaybackRouteDecisionPolicy.conservativeWiFiRendition(target: target, capacity: capacity))
            : (reducesOriginalWiFiDemand ? PlaybackTranscodeSupplyPolicy.reserveRendition(boundedTarget)
                                         : boundedTarget)
#if DEBUG
        let debugFallbackOverride = Int(ProcessInfo.processInfo.environment[
            "NASTART_TEST_DOWNSHIFT_TARGET_BPS"] ?? "").flatMap {
                PlaybackAdaptiveBitratePolicy.ladder.contains($0) && $0 < initialBitrate ? $0 : nil
            }
        let fallbackBitrate = debugFallbackOverride ?? computedFallback
#else
        let fallbackBitrate = computedFallback
#endif
        do {
            let replacement = try await playbackRequest(
                for: entry,
                selection: JellyfinPlaybackSelection(
                    audioStreamIndex: audioStreamIndex,
                    subtitleStreamIndex: subtitleStreamIndex
                ),
                forcedServerBitrate: fallbackBitrate,
                forcedStartTimeTicks: startTimeTicks,
                forcedServerReason: "bitrateFallback",
                usesGreenfieldPlayback: usesGreenfieldPlayback
            )
            guard let replacement else { return nil }
            record(
                "diagnostics.jellyfin.playback_downshifted",
                level: .warning,
                details: [
                    "fromBitrate": "\(initialBitrate)",
                    "toBitrate": "\(fallbackBitrate)",
                    "capacityBitrate": capacity.map(String.init) ?? "unknown",
                    "capacityBasis": observedCapacity != nil ? "recentTransfer" :
                        (measuredCapacity != nil ? "routeEvidence" : "conservativeFallback"),
                    "liveCapacity": observedCapacity.map(String.init) ?? "none",
                    "routeCapacity": measuredCapacity.map(String.init) ?? "none",
                    "routeCapacitySource": routeAssessment.basis.rawValue,
                    "playbackTraceID": replacement.playbackTraceID ?? "-",
                    "parentPlaybackTraceID": sourceTraceID,
                    "network": network.cacheKey,
                    "mode": "serverNegotiatedHLS",
                    "subtitleCodec": subtitleCodec ?? "-"
                ]
            )
            let updated = replacement.applyingParentTraceID(sourceTraceID)
            return runtimeState.map { updated.applyingRuntimePreferences($0) } ?? updated
        } catch {
            record(
                "diagnostics.jellyfin.playback_downshift_failed",
                level: .error,
                details: diagnosticDetails(for: error).merging([
                    "fromBitrate": "\(initialBitrate)",
                    "toBitrate": "\(fallbackBitrate)",
                    "playbackTraceID": "-",
                    "parentPlaybackTraceID": sourceTraceID,
                    "network": network.cacheKey
                ]) { current, _ in current }
            )
            return nil
        }
    }

    private func adaptiveUpgradeRequest(
        for entry: JellyfinMediaEntry,
        audioStreamIndex: Int?,
        subtitleStreamIndex: Int?,
        currentBitrate: Int,
        targetBitrate: Int?,
        sourceTraceID: String,
        startTimeTicks: Int?,
        runtimeState: MediaPlaybackRuntimeState?,
        usesGreenfieldPlayback: Bool
    ) async -> MediaPlaybackRequest? {
        guard client != nil else { return nil }
        let network = PlaybackNetworkObserver.shared.snapshot()
        let cappedTarget = targetBitrate.map { target in
            let limit = min(target, network.bitrateCap ?? target)
            return PlaybackAdaptiveBitratePolicy.ladder.first { $0 <= limit } ?? limit
        }
        if let cappedTarget, cappedTarget <= currentBitrate { return nil }
        let observedCapacity = PlaybackRecentThroughputStore.shared.estimate(
            traceID: sourceTraceID, now: ProcessInfo.processInfo.systemUptime)
        do {
            let replacement = try await playbackRequest(
                for: entry,
                selection: JellyfinPlaybackSelection(
                    audioStreamIndex: audioStreamIndex,
                    subtitleStreamIndex: subtitleStreamIndex
                ),
                forcedServerBitrate: cappedTarget,
                forcedStartTimeTicks: startTimeTicks,
                forcedServerReason: "bitrateUpshift",
                forcesOriginalPlayback: targetBitrate == nil,
                usesGreenfieldPlayback: usesGreenfieldPlayback
            )
            guard let replacement else { return nil }
            if let resolvedCeiling = replacement.streamBitrateCeiling, resolvedCeiling <= currentBitrate {
                replacement.playbackTracker?.releasePreparedResources()
                return nil
            }
            record(
                "diagnostics.jellyfin.playback_upshifted",
                level: .info,
                details: [
                    "fromBitrate": "\(currentBitrate)",
                    "toBitrate": replacement.streamBitrateCeiling.map(String.init) ?? "original",
                    "capacityBitrate": observedCapacity.map(String.init) ?? "unknown",
                    "playbackTraceID": replacement.playbackTraceID ?? "-",
                    "parentPlaybackTraceID": sourceTraceID,
                    "network": network.cacheKey,
                    "mode": replacement.streamBitrateCeiling == nil ? "directOrUncapped" : "serverNegotiatedHLS"
                ]
            )
            let updated = replacement.applyingParentTraceID(sourceTraceID)
            return runtimeState.map { updated.applyingRuntimePreferences($0) } ?? updated
        } catch {
            record(
                "diagnostics.jellyfin.playback_upshift_failed",
                level: .warning,
                details: diagnosticDetails(for: error).merging([
                    "fromBitrate": "\(currentBitrate)",
                    "toBitrate": targetBitrate.map(String.init) ?? "original",
                    "playbackTraceID": "-",
                    "parentPlaybackTraceID": sourceTraceID,
                    "network": network.cacheKey
                ]) { current, _ in current }
            )
            return nil
        }
    }

    func externalPlaybackRequest(
        for entry: JellyfinMediaEntry,
        selection: JellyfinPlaybackSelection? = nil
    ) async throws -> MediaPlaybackRequest? {
        // A third-party player owns decoding and subtitle selection. Do not
        // apply the legacy in-app device profile here: PGS/TrueHD can otherwise
        // force a server transcode before an external player even opens.
        if entry.kind == .movie || entry.kind == .episode || entry.kind == .video {
            guard let client, isAuthenticated else { throw JellyfinLibraryError.missingSession }
            let startedAt = Date()
            let traceID = String(UUID().uuidString.prefix(8))
            guard let originalURL = await probeJellyfinOriginalURL(
                for: entry, client: client, playbackTraceID: traceID
            ) else {
                throw JellyfinLibraryError.missingPlaybackURL
            }
            try Task.checkCancellation()
            let subtitleIndex = selection == nil
                ? entry.preferredSubtitleStreamIndex : selection?.subtitleStreamIndex
            let subtitleCodec = entry.subtitleTracks.first { $0.index == subtitleIndex }?.codec
            record("diagnostics.jellyfin.playback_prepared", level: .info, details: [
                "mode": "externalOriginal", "playbackTraceID": traceID,
                "prepareMs": Self.elapsedMilliseconds(since: startedAt),
                "container": Self.firstContainer(entry.container) ?? "-",
                "transport": originalURL.scheme ?? "-"
            ])
            return MediaPlaybackRequest(
                requestedAt: startedAt,
                url: originalURL,
                title: entry.title,
                allowsSelfSignedCertificates: requiresCertificateBypass(for: originalURL),
                source: .jellyfin,
                fileExtensionOverride: Self.firstContainer(entry.container),
                initialPosition: entry.effectivePlaybackProgress,
                externalSubtitleURL: Self.requiresBurnIn(subtitleCodec: subtitleCodec) ? nil
                    : externalSubtitleURL(for: entry, subtitleStreamIndex: subtitleIndex, client: client),
                isPrivateNetworkRoute: NetworkHostClassifier.isPrivate(originalURL.host),
                playbackTraceID: traceID
            )
        }
        guard let prepared = try await playbackRequest(for: entry, selection: selection) else {
            return nil
        }
        let resource = prepared.externalHandoffResource ?? MediaPlaybackResource(
            url: prepared.url,
            fileExtensionOverride: prepared.fileExtensionOverride,
            subtitleURL: prepared.externalSubtitleURL
        )
        return MediaPlaybackRequest(
            requestedAt: prepared.requestedAt,
            url: resource.url,
            title: entry.title,
            allowsSelfSignedCertificates: requiresCertificateBypass(for: resource.url),
            source: .jellyfin,
            fileExtensionOverride: resource.fileExtensionOverride,
            initialPosition: entry.effectivePlaybackProgress,
            externalSubtitleURL: resource.subtitleURL,
            preferredAudioTrackOrdinal: prepared.preferredAudioTrackOrdinal,
            preferredSubtitleTrackOrdinal: prepared.preferredSubtitleTrackOrdinal,
            prefersSubtitlesDisabled: prepared.prefersSubtitlesDisabled,
            initialOrientationMode: prepared.initialOrientationMode,
            initialPlaybackRate: prepared.initialPlaybackRate,
            isPrivateNetworkRoute: prepared.isPrivateNetworkRoute,
            playbackTraceID: prepared.playbackTraceID
        )
    }

    private func negotiatedVideoPlayback(
        for entry: JellyfinMediaEntry,
        audioStreamIndex: Int?,
        subtitleStreamIndex: Int?,
        subtitleCodec: String?,
        client: JellyfinClient,
        maxStreamingBitrate: Int,
        allowsDirectPlay: Bool,
        startTimeTicks: Int?,
        requestedAt: Date,
        playbackTraceID: String?,
        usesGreenfieldPlayback: Bool,
        prewarmsCellularVOD: Bool
    ) async throws -> JellyfinPreparedPlayback {
        let usesExternalTextSubtitle = usesGreenfieldPlayback && subtitleStreamIndex != nil
            && !Self.requiresBurnIn(subtitleCodec: subtitleCodec)
        let requestBody = PlaybackInfoDto(
            allowAudioStreamCopy: false,
            allowVideoStreamCopy: false,
            audioStreamIndex: audioStreamIndex,
            deviceProfile: Self.vlcPlaybackProfile(
                maxBitrate: maxStreamingBitrate,
                hlsSegmentContainer: usesGreenfieldPlayback ? "ts" : "mp4"
            ),
            enableDirectPlay: allowsDirectPlay,
            // Public routes must stay on Jellyfin's segmented HLS path. A
            // direct-stream/remux response can still be a long-lived raw
            // connection and defeats the cellular startup policy.
            enableDirectStream: playbackRouteIsPrivate,
            enableTranscoding: true,
            // Greenfield renders normalized text subtitles in its CJK overlay.
            // Only image subtitles and the legacy renderer need server burn-in.
            isAlwaysBurnInSubtitleWhenTranscoding: subtitleStreamIndex != nil && !usesExternalTextSubtitle,
            maxStreamingBitrate: maxStreamingBitrate,
            mediaSourceID: entry.mediaSourceID,
            startTimeTicks: startTimeTicks,
            subtitleStreamIndex: PlaybackJellyfinSubtitleDeliveryPolicy.serverIndex(
                selected: subtitleStreamIndex, usesExternalText: usesExternalTextSubtitle,
                usesGreenfield: usesGreenfieldPlayback),
            userID: userID
        )
        let playbackInfoStartedAt = ProcessInfo.processInfo.systemUptime
        let response = try await client.send(
            Paths.getPostedPlaybackInfo(
                itemID: entry.id,
                parameters: nil,
                requestBody
            )
        ).value
        let playbackInfoMs = Int(((ProcessInfo.processInfo.systemUptime - playbackInfoStartedAt) * 1000).rounded())
        let mediaSource = response.mediaSources?.first(where: { source in
            source.id == entry.mediaSourceID
        }) ?? response.mediaSources?.first
        guard let mediaSource else {
            throw JellyfinLibraryError.missingPlaybackURL
        }
        let streamURL: URL
        let extensionHint: String
        let playMethod: PlayMethod
        let mode: String
        if let transcodingPath = mediaSource.transcodingURL,
           let transcodingURL = authenticatedJellyfinURL(path: transcodingPath, client: client) {
            streamURL = transcodingURL
            extensionHint = mediaSource.transcodingSubProtocol == .hls
                ? "m3u8"
                : Self.firstContainer(mediaSource.transcodingContainer) ?? "mp4"
            playMethod = .transcode
            mode = mediaSource.transcodingSubProtocol == .hls
                ? "serverNegotiatedHLS"
                : "serverNegotiatedTranscode"
        } else {
            guard let directURL = negotiatedDirectURL(
                for: entry,
                mediaSource: mediaSource,
                playSessionID: response.playSessionID,
                client: client
            ) else {
                throw JellyfinLibraryError.missingPlaybackURL
            }
            streamURL = directURL
            extensionHint = Self.firstContainer(mediaSource.container)
                ?? Self.firstContainer(entry.container)
                ?? "mp4"
            playMethod = .directPlay
            mode = "serverNegotiatedDirectPlay"
        }
        // AVPlayer must be able to request every child playlist/segment with
        // the Jellyfin credentials. A plain authenticated m3u8 URL is not
        // sufficient on cellular routes because AVPlayer does not inherit the
        // client's X-Emby-Token header for child requests. The local proxy
        // rewrites child URIs and forwards the authenticated requests while
        // keeping external handoff on the original server URL.
        let internalStreamURL: URL
        if playMethod == .transcode,
           extensionHint == "m3u8" {
            internalStreamURL = (try? await AuthenticatedMediaStreamProxy.shared.register(
                upstreamURL: streamURL,
                filename: entry.title + ".m3u8",
                allowsSelfSignedCertificates: requiresCertificateBypass(for: streamURL),
                playbackTraceID: playbackTraceID,
                jellyfinMediaPath: PlaybackJellyfinOutputDiagnostics.mediaPath(
                    path: mediaSource.path, encoderPath: mediaSource.encoderPath,
                    hasEncoderProtocol: mediaSource.encoderProtocol != nil)
            )) ?? streamURL
        } else {
            internalStreamURL = streamURL
        }
        if prewarmsCellularVOD, usesGreenfieldPlayback, playMethod == .transcode,
           extensionHint == "m3u8", internalStreamURL.host == "127.0.0.1",
           AuthenticatedMediaStreamProxy.shared.isRegisteredPlaylistRoot(internalStreamURL),
           entry.kind == .movie || entry.kind == .episode {
            let startSeconds = PlaybackCellularVODPrewarmPolicy.startSeconds(for: startTimeTicks)
            if startSeconds > 0 {
                AuthenticatedMediaStreamProxy.shared.setPlaylistStart(internalStreamURL, seconds: startSeconds,
                                                                      primesResume: true)
            } else if PlaybackNetworkObserver.shared.snapshot().cacheKey == "cellular" {
                let started = ProcessInfo.processInfo.systemUptime
                do {
                    let warmed = try await AuthenticatedMediaStreamProxy.shared.prewarmVODPlaylist(
                        internalStreamURL, primesFirstSegment: true)
                    try Task.checkCancellation()
                    record("diagnostics.jellyfin.playback_preparing", level: .info, details: [
                        "stage": "cellularVODPlaylistPrewarm", "result": warmed ? "cachedVOD" : "notCacheable",
                        "primesFirstSegment": "1",
                        "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000)),
                        "playbackTraceID": playbackTraceID ?? "-", "network": "cellular"
                    ])
                } catch {
                    AuthenticatedMediaStreamProxy.shared.unregister(internalStreamURL)
                    throw error
                }
            }
        }
        let externalHandoffResource = MediaPlaybackResource(
            url: streamURL,
            fileExtensionOverride: extensionHint,
            subtitleURL: Self.requiresBurnIn(subtitleCodec: subtitleCodec)
                ? nil
                : externalSubtitleURL(
                    for: entry,
                    subtitleStreamIndex: subtitleStreamIndex,
                    client: client
                )
        )
        let resource: MediaPlaybackResource
        if playMethod == .directPlay {
            resource = MediaPlaybackResource(
                url: internalStreamURL,
                fileExtensionOverride: extensionHint,
                // Keep direct-play subtitle behavior identical to the
                // handoff path: text tracks use Jellyfin's normalized SRT,
                // image tracks stay on the server burn-in path.
                subtitleURL: externalHandoffResource.subtitleURL,
                allowsSelfSignedCertificates: requiresCertificateBypass(for: streamURL)
            )
        } else {
            resource = MediaPlaybackResource(
                url: internalStreamURL,
                fileExtensionOverride: extensionHint,
                // Preserve the source subtitle choice without forcing video
                // re-encoding through the server's subtitle filter.
                subtitleURL: usesExternalTextSubtitle ? externalHandoffResource.subtitleURL : nil,
                allowsSelfSignedCertificates: false
            )
        }
        record(
            "diagnostics.jellyfin.playback_prepared",
            level: .info,
            details: [
                "mode": mode,
                "playMethod": playMethod.rawValue,
                "playbackTraceID": playbackTraceID ?? "-",
                "container": extensionHint,
                "playSession": response.playSessionID == nil ? "missing" : "present",
                "subtitleCodec": subtitleCodec ?? "-",
                "subtitleStreamIndex": subtitleStreamIndex.map(String.init) ?? "none",
                "requestedServerSubtitleIndex": requestBody.subtitleStreamIndex.map(String.init) ?? "default",
                "negotiatedSubtitleIndex": URLComponents(url: streamURL, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name.caseInsensitiveCompare("SubtitleStreamIndex") == .orderedSame })?.value ?? "none",
                "negotiatedSubtitleMethod": URLComponents(url: streamURL, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name.caseInsensitiveCompare("SubtitleMethod") == .orderedSame })?.value ?? "none",
                "audioStreamIndex": audioStreamIndex.map(String.init) ?? "default",
                "startTimeTicks": startTimeTicks.map(String.init) ?? "0",
                "maxBitrate": "\(maxStreamingBitrate)",
                "directPlay": allowsDirectPlay ? "allowed" : "disabled",
                "sourceBitrate": mediaSource.bitrate.map(String.init) ?? "-",
                // The selected ceiling and source bitrate do not establish
                // whether Jellyfin actually encoded or copied the video.
                // Record only allowlisted negotiation fields, never the URL.
                "negotiatedVideoCodec": URLComponents(url: streamURL, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name.caseInsensitiveCompare("VideoCodec") == .orderedSame })?.value ?? "-",
                "negotiatedVideoBitrate": URLComponents(url: streamURL, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name.caseInsensitiveCompare("VideoBitrate") == .orderedSame })?.value ?? "-",
                "negotiatedAudioCodec": URLComponents(url: streamURL, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name.caseInsensitiveCompare("AudioCodec") == .orderedSame })?.value ?? "-",
                "transport": resource.url.host == "127.0.0.1"
                    ? "localHLSProxy"
                    : resource.url.scheme?.lowercased() ?? "serverURL",
                "prepareMs": Self.elapsedMilliseconds(since: requestedAt)
            ]
        )
        PlaybackColdStartTracer.shared.recordMediaURLReady(
            traceID: playbackTraceID,
            playbackInfoMs: playbackInfoMs,
            route: playMethod == .transcode ? .transcode : .direct,
            viaLocalProxy: PlaybackColdStartTracer.isLoopbackProxy(resource.url)
        )
        return JellyfinPreparedPlayback(
            resource: resource,
            externalHandoffResource: externalHandoffResource,
            playSessionID: response.playSessionID,
            mediaSourceID: mediaSource.id,
            playMethod: playMethod,
            mode: mode,
            isPrivateNetworkRoute: playbackRouteIsPrivate,
            allowsSelfSignedCertificates: requiresCertificateBypass(for: resource.url),
            playbackTraceID: playbackTraceID
        )
    }

    private var playbackRouteIsPrivate: Bool {
        NetworkHostClassifier.isPrivate((playbackEndpoint ?? endpoint).host)
    }

    private func refreshPlaybackRouteClassification() async {
        let isPrivate = NetworkHostClassifier.isPrivate((playbackEndpoint ?? endpoint).host)
        if isPrivate {
            bitrateMeasurementTasks.values.forEach { $0.cancel() }
            bitrateMeasurementTasks.removeAll()
        }
    }

    /// Everything known about what this route delivers, as one assessment:
    /// the latest pre-play probe for as long as its measurement counts, and
    /// the delivery recorded while playing on the route.
    private func routeCapacityAssessment(routeKey: String, networkKey: String)
        -> PlaybackRouteCapacityPolicy.Assessment {
        let probe = bitrateMeasurements[routeKey].flatMap { sample -> PlaybackRouteCapacityPolicy.Probe? in
            guard sample.wasMeasured, sample.capacityQualified else { return nil }
            return PlaybackRouteCapacityPolicy.Probe(bitrate: sample.rawBitrate,
                age: Date().timeIntervalSince(sample.measuredAt),
                boundsBothSides: PlaybackRouteCapacityPolicy.probeBoundsBothSides(networkKey: networkKey))
        }
        let evidence = PlaybackRecentThroughputStore.shared.routeEvidence(
            routeKey: routeKey, now: ProcessInfo.processInfo.systemUptime)
        return PlaybackRouteCapacityPolicy.assess(
            sustained: evidence.sustained, rendition: evidence.rendition, probe: probe)
    }

    private func playbackBitrateDecision(originalSourceBitrate: Int? = nil,
                                         usesGreenfieldPlayback: Bool = false) -> JellyfinPlaybackBitrateDecision {
        let route = playbackEndpoint ?? endpoint
        let network = PlaybackNetworkObserver.shared.snapshot()
        if playbackRouteIsPrivate {
            return JellyfinPlaybackBitrateDecision(
                maximumBitrate: 360_000_000,
                directPlayMaximumBitrate: 360_000_000,
                isPrivateRoute: true,
                basis: "privateRoute",
                networkKey: network.cacheKey
            )
        }
        let originKey = Self.originURL(for: route)?.absoluteString ?? route.absoluteString
        let cacheKey = "\(originKey)|\(network.cacheKey)"
        if let cached = bitrateMeasurements[cacheKey],
           GreenfieldBandwidthSamplePolicy.canReuse(age: Date().timeIntervalSince(cached.measuredAt),
               networkKey: network.cacheKey, wasMeasured: cached.wasMeasured,
               safeBitrate: cached.bitrate, originalSourceBitrate: originalSourceBitrate,
               rawBitrate: cached.rawBitrate) {
            // Greenfield compares original bitrate with measured delivery
            // capacity. Legacy retains its previous capped burst allowance.
            // HLS keeps the separate conservative encoder budget in both cases.
            let directPlayMaximumBitrate: Int
            if usesGreenfieldPlayback {
                directPlayMaximumBitrate = GreenfieldOriginalPlaybackPolicy.maximumOriginalBitrate(
                    networkKey: network.cacheKey, wasMeasured: cached.wasMeasured,
                    rawBitrate: cached.rawBitrate, conservativeBitrate: cached.bitrate)
            } else if network.cacheKey == "wifi" {
                directPlayMaximumBitrate = min(
                    max(Int(Double(cached.rawBitrate) * 1.25), cached.bitrate),
                    network.bitrateCap ?? 80_000_000
                )
            } else {
                directPlayMaximumBitrate = cached.bitrate
            }
            return JellyfinPlaybackBitrateDecision(
                maximumBitrate: cached.bitrate,
                directPlayMaximumBitrate: directPlayMaximumBitrate,
                isPrivateRoute: false,
                basis: cached.wasMeasured ? "measured" : "measurementFailed",
                networkKey: network.cacheKey
            )
        }
        // Initial Auto playback awaits the route probe. If no fresh sample is
        // available here, keep the decision conservative so public Wi-Fi does
        // not mistake the adapter cap for measured WAN throughput.
        let fallbackBitrate = min(
            network.bitrateCap ?? network.fallbackBitrate,
            network.fallbackBitrate
        )
        return JellyfinPlaybackBitrateDecision(
            maximumBitrate: fallbackBitrate,
            directPlayMaximumBitrate: fallbackBitrate,
            isPrivateRoute: false,
            basis: "networkFallback",
            networkKey: network.cacheKey
        )
    }

    private func scheduleBitrateMeasurementIfNeeded(client: JellyfinClient, originalSourceBitrate: Int? = nil,
                                                    networkSnapshot: PlaybackNetworkSnapshot? = nil) {
        let route = playbackEndpoint ?? endpoint
        guard !playbackRouteIsPrivate else { return }
        let network = networkSnapshot ?? PlaybackNetworkObserver.shared.snapshot()
        let originKey = Self.originURL(for: route)?.absoluteString ?? route.absoluteString
        let cacheKey = "\(originKey)|\(network.cacheKey)"
        if let cached = bitrateMeasurements[cacheKey],
           GreenfieldBandwidthSamplePolicy.canReuse(age: Date().timeIntervalSince(cached.measuredAt),
               networkKey: network.cacheKey, wasMeasured: cached.wasMeasured,
               safeBitrate: cached.bitrate, originalSourceBitrate: originalSourceBitrate,
               rawBitrate: cached.rawBitrate) {
            return
        }
        guard bitrateMeasurementTasks[cacheKey] == nil else { return }
        bitrateMeasurementTasks[cacheKey] = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.measureMaximumBitrate(
                client: client,
                network: network,
                cacheKey: cacheKey
            )
            self.bitrateMeasurementTasks[cacheKey] = nil
        }
    }

    private func ensureBitrateMeasurementIfNeeded(client: JellyfinClient, maximumWait: TimeInterval? = nil,
                                                 originalSourceBitrate: Int? = nil) async {
        let route = playbackEndpoint ?? endpoint
        guard !playbackRouteIsPrivate else { return }
        let network = PlaybackNetworkObserver.shared.snapshot()
        let originKey = Self.originURL(for: route)?.absoluteString ?? route.absoluteString
        let cacheKey = "\(originKey)|\(network.cacheKey)"
        if let cached = bitrateMeasurements[cacheKey],
           GreenfieldBandwidthSamplePolicy.canReuse(age: Date().timeIntervalSince(cached.measuredAt),
               networkKey: network.cacheKey, wasMeasured: cached.wasMeasured,
               safeBitrate: cached.bitrate, originalSourceBitrate: originalSourceBitrate,
               rawBitrate: cached.rawBitrate) {
            return
        }
        // Re-reading NWPath here can schedule a Wi-Fi task while this function
        // waits on the old "unknown" key, reporting completed after zero ms.
        scheduleBitrateMeasurementIfNeeded(client: client, originalSourceBitrate: originalSourceBitrate,
            networkSnapshot: network)
        if let maximumWait {
            // The shared measurement continues for later decisions. A slow
            // probe must not hold the first frame behind its network timeout.
            let started = ProcessInfo.processInfo.systemUptime
            while bitrateMeasurementTasks[cacheKey] != nil,
                  ProcessInfo.processInfo.systemUptime - started < maximumWait,
                  !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            record("diagnostics.jellyfin.playback_preparing", level: .info, details: [
                "stage": "bandwidthWait", "waitMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000)),
                "network": network.cacheKey,
                "measurement": bitrateMeasurementTasks[cacheKey] == nil ? "completed" : "continuingInBackground"
            ])
            return
        }
        let task = bitrateMeasurementTasks[cacheKey]
        await task?.value
    }

    private func measureOriginalHeadroom(context: JellyfinPreparedContext,
                                         network: PlaybackNetworkSnapshot) async -> PlaybackShadowCapacityResult {
        let client = context.client
        // The playback client was selected in a task-local context. The
        // library's unscoped endpoint can be different during the rendition.
        let route = context.endpoint
        func rejectionReason() -> PlaybackShadowCapacityResult.Reason? {
            if Task.isCancelled { return .cancelled }
            guard context.owner == playbackContextOwnerID, playbackContextCredentialsCurrent(context)
            else { return .credentialsOrSessionChanged }
            let current = PlaybackNetworkObserver.shared.snapshot()
            guard current.pathGeneration == network.pathGeneration,
                  current.cacheKey == network.cacheKey else { return .pathChanged }
            guard let routeOrigin = Self.originURL(for: route),
                  Self.originURL(for: client.configuration.url) == routeOrigin else { return .originMismatch }
            return nil
        }
        if let reason = rejectionReason() { return .init(reason) }
        let started = ProcessInfo.processInfo.systemUptime
        let size = PlaybackShadowCapacityPolicy.probeBytes
        let budget = AuthenticationRequestBudget.current
        do {
            let result = try await withThrowingTaskGroup(of: PlaybackShadowCapacityResult.self) { group in
                group.addTask {
                    let ticket = try await budget.acquire(.playback)
                    var rejection: AuthenticationRequestBudget.Rejection?
                    defer { budget.complete(ticket, rejection: rejection) }
                    try Task.checkCancellation()
                    do {
                        let response = try await client.send(Paths.getBitrateTestBytes(size: size)) { request in
                            request.cachePolicy = .reloadIgnoringLocalCacheData
                            request.setValue("no-cache, no-store", forHTTPHeaderField: "Cache-Control")
                            request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
                        }
                        if response.statusCode == 401 { rejection = .httpUnauthorized }
                        if response.statusCode == 407 { rejection = .sourceBlocked }
                        return PlaybackShadowCapacityResult.response(status: response.statusCode ?? 0,
                            bytes: response.value.count, fetch: response.metrics?.transactionMetrics.last?.resourceFetchType,
                            originMatches: response.response.url.flatMap(Self.originURL(for:)) == Self.originURL(for: route),
                            elapsed: ProcessInfo.processInfo.systemUptime - started, origin: route)
                    } catch {
                        switch JellyfinHTTPStatus.code(for: error) {
                        case 401: rejection = .httpUnauthorized
                        case 407: rejection = .sourceBlocked
                        default: break
                        }
                        throw error
                    }
                }
                group.addTask {
                    try await Task.sleep(for: .seconds(PlaybackShadowCapacityPolicy.deadlineSeconds))
                    return .init(.timedOut)
                }
                defer { group.cancelAll() }
                return try await group.next() ?? .init(.cancelled)
            }
            if let reason = rejectionReason() { return .init(reason) }
            return result
        } catch {
            if Task.isCancelled { return .init(.cancelled) }
            if error is AuthenticationRequestBudget.Cooldown { return .init(.cooldown) }
            let status = JellyfinHTTPStatus.code(for: error)
            if status == 401 || status == 407 { return .init(.authenticationRejected, statusCode: status) }
            return .init(status == nil ? .transport : .status, statusCode: status)
        }
    }

    private func measureMaximumBitrate(
        client: JellyfinClient,
        network: PlaybackNetworkSnapshot,
        cacheKey: String
    ) async {
        let testSize: Int
        switch network.cacheKey {
        case "wifi": testSize = 4 * 1024 * 1024
        case "cellular": testSize = 1024 * 1024
        default: testSize = 512 * 1024
        }
        let startedAt = Date()
        let startedUptime = ProcessInfo.processInfo.systemUptime
        let delegate = PlaybackBandwidthProbeDelegate()
        let authBudget = AuthenticationRequestBudget.current
        var ticket: AuthenticationRequestBudget.Ticket?
        var rejection: AuthenticationRequestBudget.Rejection?
        defer {
            if let ticket { authBudget.complete(ticket, rejection: rejection) }
        }
        do {
            ticket = try await authBudget.acquire(.preload)
            try Task.checkCancellation()
            let data = try await client.send(Paths.getBitrateTestBytes(size: testSize), delegate: delegate).value
            try Task.checkCancellation()
            guard PlaybackNetworkObserver.shared.snapshot().pathGeneration == network.pathGeneration else { return }
            guard data.count == testSize,
                  let sample = delegate.sample(bytes: data.count,
                    totalSeconds: ProcessInfo.processInfo.systemUptime - startedUptime)
            else { throw URLError(.zeroByteResource) }
            let measured = Double(sample.bitrate)
            let measuredSafeBitrate = max(Int(measured * 0.80), 1_500_000)
            let safeBitrate = min(measuredSafeBitrate, network.bitrateCap ?? 80_000_000)
            bitrateMeasurements[cacheKey] = (safeBitrate, Int(measured), Date(), true, sample.usesNetworkBodyTiming)
            record(
                "diagnostics.jellyfin.bitrate_measured",
                level: .info,
                details: [
                    "measuredBitrate": "\(Int(measured))",
                    "selectedBitrate": "\(safeBitrate)",
                    "durationMs": Self.elapsedMilliseconds(since: startedAt),
                    "sampleBytes": "\(data.count)",
                    "measurementBasis": sample.usesNetworkBodyTiming ? "networkBody" : "totalRequest",
                    "totalMs": String(Int(sample.totalSeconds * 1000)),
                    "bodyMs": sample.bodySeconds.map { String(Int($0 * 1000)) } ?? "unknown",
                    "network": network.cacheKey
                ]
            )
        } catch {
            guard !Task.isCancelled else { return }
            let status = JellyfinHTTPStatus.code(for: error)
            if status == 401 { rejection = .httpUnauthorized }
            if status == 407 { rejection = .sourceBlocked }
            if rejection != nil || error is AuthenticationRequestBudget.Cooldown {
                record("diagnostics.jellyfin.bitrate_measured", level: .warning, details: [
                    "mode": "authenticationStopped", "responseStatusCode": status.map(String.init) ?? "-",
                    "network": network.cacheKey
                ])
                return
            }
            let fallbackBitrate = min(
                network.bitrateCap ?? network.fallbackBitrate,
                network.fallbackBitrate
            )
            bitrateMeasurements[cacheKey] = (fallbackBitrate, fallbackBitrate, Date(), false, false)
            record(
                "diagnostics.jellyfin.bitrate_measured",
                level: .warning,
                details: diagnosticDetails(for: error).merging([
                    "selectedBitrate": "\(fallbackBitrate)",
                    "mode": "fallback",
                    "network": network.cacheKey
                ]) { current, _ in current }
            )
        }
    }

    private func negotiatedDirectURL(
        for entry: JellyfinMediaEntry,
        mediaSource: MediaSourceInfo,
        playSessionID: String?,
        client: JellyfinClient
    ) -> URL? {
        guard let container = Self.firstContainer(mediaSource.container)
            ?? Self.firstContainer(entry.container) else { return nil }
        var parameters = Paths.GetVideoStreamByContainerParameters()
        parameters.isStatic = true
        parameters.tag = mediaSource.eTag
        parameters.playSessionID = playSessionID
        parameters.mediaSourceID = mediaSource.id ?? entry.mediaSourceID
        return client.url(
            with: Paths.getVideoStreamByContainer(
                itemID: entry.id,
                container: container,
                parameters: parameters
            ),
            queryAPIKey: true
        ).map(preferredPlaybackURL)
    }

    private func originalVideoPlaybackURLs(
        for entry: JellyfinMediaEntry,
        client: JellyfinClient
    ) -> [URL] {
        guard let container = Self.firstContainer(entry.container) else { return [] }
        var parameters = Paths.GetVideoStreamByContainerParameters()
        parameters.isStatic = true
        parameters.mediaSourceID = entry.mediaSourceID
        guard let serverURL = client.url(
            with: Paths.getVideoStreamByContainer(
                itemID: entry.id,
                container: container,
                parameters: parameters
            ),
            queryAPIKey: true
        ) else {
            return []
        }
        var result: [URL] = []
        var seen = Set<String>()
        for candidate in [preferredPlaybackURL(serverURL), serverURL] {
            if seen.insert(candidate.absoluteString).inserted {
                result.append(candidate)
            }
        }
        return result
    }

    private func preferredOriginalPlaybackRoute(
        for entry: JellyfinMediaEntry,
        client: JellyfinClient,
        usesGreenfieldPlayback: Bool = false,
        playbackTraceID: String? = nil,
        originalProbeTask: Task<URL?, Never>? = nil
    ) async -> JellyfinDirectPlaybackRoute? {
        guard !Task.isCancelled else { return nil }
        let started = ProcessInfo.processInfo.systemUptime
        var fileStationProbe: (@MainActor () async -> URL?)?
        let dsmTrust = dsmSession?.allowsSelfSignedCertificates ?? false
        if let dsmSession,
           let mediaPath = entry.mediaPath,
           !shouldSkipDSMPlaybackPath(mediaPath) {
            let candidates = dsmOriginalVideoPlaybackURLs(mediaPath: mediaPath, session: dsmSession)
            if !candidates.isEmpty {
                fileStationProbe = {
                    let url = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
                        candidates: candidates, allowsSelfSignedCertificates: dsmTrust,
                        diagnosticStage: "jellyfinDSMRange", timeout: 3,
                        expectedContentLength: entry.mediaSize)
                    // A losing/cancelled probe says nothing about path validity.
                    guard !Task.isCancelled else { return nil }
                    if url != nil {
                        self.unavailableDSMPlaybackPaths.removeValue(forKey: mediaPath)
                    } else {
                        self.unavailableDSMPlaybackPaths[mediaPath] = Date()
                        self.record("diagnostics.jellyfin.playback_preparing", level: .warning,
                            details: ["mode": "dsmPathUnavailable", "fallback": "remainingRoute",
                                      "candidateCount": "\(candidates.count)"])
                    }
                    return url
                }
            }
        }
        let route = await PlaybackOriginalRouteRace.resolve(jellyfin: {
            if let originalProbeTask { return await PlaybackOriginalRouteRace.consume(originalProbeTask) }
            return await self.probeJellyfinOriginalURL(for: entry, client: client, playbackTraceID: playbackTraceID)
        }, fileStation: fileStationProbe)
        guard !Task.isCancelled, let route else { return nil }
        let isFileStation = route.source == .fileStation
        let trust = isFileStation ? dsmTrust : requiresCertificateBypass(for: route.url)
        let playbackURL = await preferredDirectPlaybackURL(route.url, filename: entry.title,
            allowsSelfSignedCertificates: trust, usesGreenfieldPlayback: usesGreenfieldPlayback,
            playbackTraceID: playbackTraceID)
        guard !Task.isCancelled else { return nil }
        let source = isFileStation ? "dsmFileStation" : "jellyfinOriginal"
        record("diagnostics.jellyfin.playback_preparing", level: .info,
            details: ["stage": "originalRouteRace", "source": source,
                      "elapsedMs": "\(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))",
                      "hasFileStationProbe": String(fileStationProbe != nil),
                      "playbackTraceID": playbackTraceID ?? "-"])
        return JellyfinDirectPlaybackRoute(url: playbackURL, handoffURL: route.url, source: source,
            allowsSelfSignedCertificates: trust,
            isPrivateNetworkRoute: NetworkHostClassifier.isPrivate(route.url.host))
    }

    private func probeJellyfinOriginalURL(
        for entry: JellyfinMediaEntry, client: JellyfinClient,
        playbackTraceID: String?, overlapsBandwidth: Bool = false
    ) async -> URL? {
        guard !Task.isCancelled else { return nil }
        let started = ProcessInfo.processInfo.systemUptime
        let url = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
            candidates: originalVideoPlaybackURLs(for: entry, client: client),
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            diagnosticStage: "jellyfinRange", timeout: 4,
            expectedContentLength: entry.mediaSize)
        guard !Task.isCancelled else { return nil }
        record("diagnostics.jellyfin.playback_preparing", level: .info, details: [
            "stage": "originalRouteProbe",
            "probeMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000)),
            "overlapsBandwidth": String(overlapsBandwidth),
            "result": url == nil ? "unavailable" : "available",
            "playbackTraceID": playbackTraceID ?? "-"
        ])
        return url
    }

    private func dsmOriginalVideoPlaybackURLs(
        mediaPath: String,
        session: DSMSession
    ) -> [URL] {
        var result: [URL] = []
        var seen = Set<String>()
        for path in Self.dsmFileStationPathCandidates(
            mediaPath,
            sharedFolderPaths: dsmSharedFolderPaths
        ) {
            for url in session.fileStationOpenURLs(path: path)
            where seen.insert(url.absoluteString).inserted {
                result.append(url)
            }
        }
        return result
    }

    private func preferredDirectPlaybackURL(
        _ url: URL,
        filename: String,
        allowsSelfSignedCertificates: Bool,
        usesGreenfieldPlayback: Bool = false,
        playbackTraceID: String? = nil
    ) async -> URL {
        let needsCertificateProxy = url.scheme?.lowercased() == "https"
            && allowsSelfSignedCertificates
        if usesGreenfieldPlayback {
            return (try? await AuthenticatedMediaStreamProxy.shared.registerOriginalStream(
                upstreamURL: url, filename: filename,
                allowsSelfSignedCertificates: allowsSelfSignedCertificates,
                playbackTraceID: playbackTraceID)) ?? url
        }
        guard needsCertificateProxy
                || !NetworkHostClassifier.isPrivate(url.host) else { return url }
        return (try? await AuthenticatedMediaStreamProxy.shared.register(
            upstreamURL: url,
            filename: filename,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            playbackTraceID: playbackTraceID
        )) ?? url
    }

    private func shouldSkipDSMPlaybackPath(_ mediaPath: String) -> Bool {
        guard let failedAt = unavailableDSMPlaybackPaths[mediaPath] else { return false }
        if Date().timeIntervalSince(failedAt) < 5 * 60 {
            return true
        }
        unavailableDSMPlaybackPaths.removeValue(forKey: mediaPath)
        return false
    }

    private static func dsmFileStationPathCandidates(
        _ mediaPath: String,
        sharedFolderPaths: [String]
    ) -> [String] {
        let normalized = mediaPath
            .replacingOccurrences(of: "\\", with: "/")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.hasPrefix("/") else { return [] }

        var result: [String] = []
        var seen = Set<String>()
        func append(_ path: String) {
            let cleaned = path.replacingOccurrences(of: "//", with: "/")
            guard cleaned.hasPrefix("/"), seen.insert(cleaned).inserted else { return }
            result.append(cleaned)
        }
        let components = normalized.split(separator: "/", omittingEmptySubsequences: true)
        let isVolumePath: Bool
        if let volume = components.first?.lowercased(),
           volume.hasPrefix("volume"),
           !volume.dropFirst("volume".count).isEmpty,
           volume.dropFirst("volume".count).allSatisfy(\.isNumber),
           components.count > 1 {
            append("/" + components.dropFirst().joined(separator: "/"))
            isVolumePath = true
        } else {
            isVolumePath = false
        }
        append(normalized)
        guard !isVolumePath, components.count > 1 else { return result }

        let sharedRoots = sharedFolderPaths.compactMap { path -> String? in
            let normalizedShare = path
                .replacingOccurrences(of: "\\", with: "/")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard normalizedShare.hasPrefix("/") else { return nil }
            let shareComponents = normalizedShare.split(separator: "/", omittingEmptySubsequences: true)
            if let first = shareComponents.first?.lowercased(),
               first.hasPrefix("volume"),
               !first.dropFirst("volume".count).isEmpty,
               first.dropFirst("volume".count).allSatisfy(\.isNumber),
               shareComponents.count > 1 {
                return "/" + shareComponents.dropFirst().joined(separator: "/")
            }
            return normalizedShare
        }
        for sharedRoot in sharedRoots {
            let sharedName = sharedRoot.split(separator: "/").last?.lowercased()
            if let sharedName,
               let matchingIndex = components.firstIndex(where: {
                   $0.lowercased() == sharedName
               }) {
                let suffix = components.dropFirst(matchingIndex + 1).joined(separator: "/")
                append(suffix.isEmpty ? sharedRoot : "\(sharedRoot)/\(suffix)")
            }
            append("\(sharedRoot)/\(components.dropFirst().joined(separator: "/"))")
        }

        let commonContainerRoots: Set<String> = [
            "data", "media", "mnt", "movie", "movies", "storage", "tv", "video", "videos"
        ]
        if components.count > 2,
           let first = components.first?.lowercased(),
           commonContainerRoots.contains(first) {
            for sharedRoot in sharedRoots {
                append("\(sharedRoot)/\(components.dropFirst(2).joined(separator: "/"))")
            }
        }
        return result
    }

    private func externalSubtitleURL(
        for entry: JellyfinMediaEntry,
        subtitleStreamIndex: Int?,
        client: JellyfinClient
    ) -> URL? {
        guard
            let mediaSourceID = entry.mediaSourceID,
            let subtitleIndex = subtitleStreamIndex,
            let url = client.url(
                with: Paths.getSubtitle(
                    routeItemID: entry.id,
                    routeMediaSourceID: mediaSourceID,
                    routeIndex: subtitleIndex,
                    routeFormat: "srt"
                ),
                queryAPIKey: true
            )
        else {
            return nil
        }
        return preferredPlaybackURL(url)
    }

    private static func directPlayableStartupAudioTrack(
        in entry: JellyfinMediaEntry,
        selectedAudioStreamIndex: Int?,
        usesGreenfieldPlayback: Bool = false
    ) -> JellyfinMediaTrack? {
        guard
            let selectedAudioStreamIndex,
            let selectedTrack = entry.audioTracks.first(where: { $0.index == selectedAudioStreamIndex }),
            // Keep the user's/default track when the active engine can decode
            // it, including TrueHD and iPad FLAC under KSPlayer.
            !usesGreenfieldPlayback,
            requiresPlaybackAudioTranscode(audioCodec: selectedTrack.codec,
                usesGreenfieldPlayback: usesGreenfieldPlayback)
        else {
            return nil
        }

        let candidates = entry.audioTracks.filter { track in
            !requiresAudioTranscode(audioCodec: track.codec)
                && !requiresDeviceCompatibilityTranscode(audioCodec: track.codec)
        }
        guard !candidates.isEmpty else { return nil }
        return candidates.first(where: \.isDefault) ?? candidates.first
    }

    private static func requiresBurnIn(subtitleCodec: String?) -> Bool {
        guard let subtitleCodec = subtitleCodec?.lowercased() else { return false }
        return [
            "dvbsub", "dvb_subtitle",
            "pgssub", "hdmv_pgs_subtitle",
            "dvdsub", "dvd_subtitle",
            "xsub"
        ].contains(subtitleCodec)
    }

    private static func requiresServerPlaybackForLargeRemoteOriginal(
        container: String?,
        bitrate: Int?,
        byteSize: Int?,
        routeIsPrivate: Bool
    ) -> Bool {
        guard !routeIsPrivate else { return false }
        let normalizedContainers = container?
            .lowercased()
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? []
        let isMatroska = normalizedContainers.contains("mkv")
            || normalizedContainers.contains("matroska")
            || normalizedContainers.contains("webm")
        guard isMatroska else { return false }

        let highBitrate = bitrate.map { $0 >= 40_000_000 } ?? false
        let largeFile = byteSize.map { $0 >= 20_000_000_000 } ?? false
        return highBitrate || largeFile
    }

    private static func requiresAudioTranscode(audioCodec: String?) -> Bool {
        guard let audioCodec = audioCodec?.lowercased() else { return false }
        // MobileVLCKit on iOS can enumerate these streams but may not expose
        // a usable PCM output, especially for TrueHD/MLP in MKV/BD sources.
        // Ask Jellyfin for AAC HLS so the video keeps its position while the
        // server performs the audio-only compatibility conversion.
        return [
            "truehd", "mlp", "ac4", "dts-hd", "dtshd", "dts-hd ma",
            "eac3-joc", "atmos"
        ].contains(audioCodec)
    }

    private static func requiresPlaybackAudioTranscode(audioCodec: String?, usesGreenfieldPlayback: Bool) -> Bool {
        if usesGreenfieldPlayback {
            return GreenfieldOriginalPlaybackPolicy.requiresAudioTranscode(codec: audioCodec,
                decoderAvailable: GreenfieldPlaybackControls.canDecodeOriginalAudio(audioCodec))
        }
        return requiresAudioTranscode(audioCodec: audioCodec)
            || requiresDeviceCompatibilityTranscode(audioCodec: audioCodec)
    }

    private static func requiresDeviceCompatibilityTranscode(audioCodec: String?) -> Bool {
#if os(iOS)
        // iPad's native playback path is less tolerant of FLAC carried in a
        // remote Matroska stream than iPhone's path. Restrict this decision to
        // that codec/device combination; ordinary MP4/MKV playback remains
        // original-first and can still fall back if the real stream fails.
        return UIDevice.current.userInterfaceIdiom == .pad
            && audioCodec?.lowercased() == "flac"
#else
        return false
#endif
    }

    private func makePlaybackTracker(
        for entry: JellyfinMediaEntry,
        playbackTraceID: String,
        playMethod: PlayMethod,
        playSessionID: String?,
        mediaSourceID: String?,
        subtitleStreamIndex: Int?,
        proxyURL: URL? = nil
    ) -> MediaPlaybackTracker {
        let encodingClient = client
        let reportingContext = scopedPlaybackContext
        let reportingSessionID = responseScope.sessionID
        let activity = playbackActivity
        let activityTicket = activity.prepare()
        let reports = MediaPlaybackReportQueue { [weak self] event in
            guard let self else { return }
            if let reportingContext, !self.playbackContextCredentialsCurrent(reportingContext) { return }
            await JellyfinPreparedContextScope.$current.withValue(reportingContext) {
            await self.reportPlayback(
                event,
                playbackTraceID: playbackTraceID,
                reportingClient: encodingClient,
                reportingSessionID: reportingSessionID,
                activityTicket: activityTicket,
                entry: entry,
                playMethod: playMethod,
                playSessionID: playSessionID,
                mediaSourceID: mediaSourceID,
                subtitleStreamIndex: subtitleStreamIndex
            )
            }
        }
        return MediaPlaybackTracker(progressIntervalSeconds: 4, localMediaKey: playbackPreferenceKey(for: entry), releaseResources: {
            if let proxyURL { AuthenticatedMediaStreamProxy.shared.unregister(proxyURL) }
            guard let encodingClient, let playSessionID, playMethod == .transcode else { return }
            Task {
                _ = try? await encodingClient.send(Paths.stopEncodingProcess(
                    deviceID: encodingClient.configuration.deviceID,
                    playSessionID: playSessionID
                )).value
            }
        }) { [weak self] event in
            if case .started = event { activity.activate(activityTicket) }
            // Preserve immediate local exit feedback while earlier HTTP reports drain.
            if case .stopped(let position, _) = event {
                Task { @MainActor [weak self] in
                    guard let self, self.responseScope.acceptsSession(reportingSessionID),
                          activity.isCurrent(activityTicket), position.isFinite, position >= 0 else { return }
                    self.playbackStopSnapshot = (entry.id, position, UUID())
                }
            }
            reports.enqueue(event)
        }
    }

    private func reportPlayback(
        _ event: MediaPlaybackTrackingEvent,
        playbackTraceID: String,
        reportingClient: JellyfinClient?,
        reportingSessionID: UUID,
        activityTicket: PlaybackActivityScope.Ticket,
        entry: JellyfinMediaEntry,
        playMethod: PlayMethod,
        playSessionID: String?,
        mediaSourceID: String?,
        subtitleStreamIndex: Int?
    ) async {
        guard let client = reportingClient, responseScope.acceptsSession(reportingSessionID), !Task.isCancelled else { return }
        let phase: String
        let position: Double
        var details = ["playbackTraceID": playbackTraceID,
                       "reportID": UUID().uuidString.prefix(8).description,
                       "itemFingerprint": resumeItemFingerprint(entry.id)]
        switch event {
        case .started(let seconds):
            phase = "started"; position = seconds
        case .progressed(let seconds, let paused):
            phase = "progressed"; position = seconds
            details["isPaused"] = String(paused)
        case .stopped(let seconds, let failed):
            phase = "stopped"; position = seconds
            details["isFailed"] = String(failed)
        }
        details["phase"] = phase
        details["reportingAddressKind"] = PlaybackConnectionContext.make(url: client.configuration.url).addressKind.rawValue
        details["reportingScheme"] = client.configuration.url.scheme ?? "unknown"
        details["reportingPort"] = client.configuration.url.port.map(String.init) ?? "default"
        details["positionTicks"] = String(Self.jellyfinTicks(for: position))
        let submittedAt = Date()
        record("diagnostics.jellyfin.playback_report_submitted", level: .info, details: details)
        var receivedHTTPResponse = false
        do {
            switch event {
            case .started(let positionSeconds):
                let body = PlaybackStateInfo(
                    canSeek: true,
                    isPaused: false,
                    itemID: entry.id,
                    mediaSourceID: mediaSourceID,
                    playMethod: playMethod,
                    playSessionID: playSessionID,
                    positionTicks: Self.jellyfinTicks(for: positionSeconds),
                    subtitleStreamIndex: subtitleStreamIndex,
                    volumeLevel: 100
                )
                _ = try await client.send(Paths.reportPlaybackStart(body)).value
            case .progressed(let positionSeconds, let isPaused):
                let body = PlaybackStateInfo(
                    canSeek: true,
                    isPaused: isPaused,
                    itemID: entry.id,
                    mediaSourceID: mediaSourceID,
                    playMethod: playMethod,
                    playSessionID: playSessionID,
                    positionTicks: Self.jellyfinTicks(for: positionSeconds),
                    subtitleStreamIndex: subtitleStreamIndex,
                    volumeLevel: 100
                )
                _ = try await client.send(Paths.reportPlaybackProgress(body)).value
            case .stopped(let positionSeconds, let failed):
                let body = PlaybackStopInfo(
                    isFailed: failed,
                    itemID: entry.id,
                    mediaSourceID: mediaSourceID,
                    playSessionID: playSessionID,
                    positionTicks: Self.jellyfinTicks(for: positionSeconds)
                )
                _ = try await client.send(Paths.reportPlaybackStopped(body)).value
            }
            receivedHTTPResponse = true
            // A successful HTTP response acknowledges this request only; it
            // does not establish durable server storage or local persistence.
            details["elapsedMs"] = Self.elapsedMilliseconds(since: submittedAt)
            details["sessionCurrent"] = String(responseScope.acceptsSession(reportingSessionID))
            record("diagnostics.jellyfin.playback_report_http_accepted", level: .info, details: details)
            if case .stopped = event {
                guard responseScope.acceptsSession(reportingSessionID), !Task.isCancelled else { return }
                guard playbackActivity.isCurrent(activityTicket) else { return }
                try await refreshResumeItems(sessionID: reportingSessionID, activityTicket: activityTicket)
            }
        } catch {
            guard responseScope.acceptsSession(reportingSessionID) else { return }
            if !isExpectedCancellation(error) {
                record(
                    receivedHTTPResponse
                        ? "diagnostics.jellyfin.resume_refresh_failed"
                        : "diagnostics.jellyfin.playback_report_failed",
                    level: .warning,
                    details: details.merging(diagnosticDetails(for: error)) { _, new in new }
                )
            }
        }
    }

    private static func jellyfinTicks(for seconds: Double) -> Int {
        PlaybackPositionPolicy.ticks(for: seconds)
    }

    private func resumeItemFingerprint(_ itemID: String) -> String {
        SHA256.hash(data: Data(itemID.utf8)).prefix(12)
            .map { String(format: "%02x", $0) }.joined()
    }

    private func resumeDiagnosticDetails(for entry: JellyfinMediaEntry) -> [String: String] {
        ["itemFingerprint": resumeItemFingerprint(entry.id),
         "entryProgress": entry.progress.map(String.init(describing:)) ?? "none",
         "entryPositionTicks": entry.playbackPositionTicks.map(String.init) ?? "none",
         "runTimeTicks": entry.runTimeTicks.map(String.init) ?? "none",
         "effectiveProgress": entry.effectivePlaybackProgress.map(String.init(describing:)) ?? "none",
         "effectivePositionTicks": entry.effectivePlaybackPositionTicks.map(String.init) ?? "none"]
    }

    private static func firstContainer(_ value: String?) -> String? {
        value?
            .split(separator: ",", maxSplits: 1)
            .first
            .map(String.init)
            .flatMap { $0.isEmpty ? nil : $0.lowercased() }
    }

    private static func elapsedMilliseconds(since date: Date) -> String {
        String(Int(max(Date().timeIntervalSince(date), 0) * 1_000))
    }

    private func authenticatedJellyfinURL(path: String, client: JellyfinClient) -> URL? {
        guard
            let url = client.url(path: path),
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else {
            return nil
        }
        if components.queryItems?.contains(where: { $0.name.caseInsensitiveCompare("api_key") == .orderedSame }) != true,
           let accessToken = client.accessToken {
            var queryItems = components.queryItems ?? []
            queryItems.append(URLQueryItem(name: "api_key", value: accessToken))
            components.queryItems = queryItems
        }
        return components.url.map(preferredPlaybackURL)
    }

    private func preferredPlaybackURL(_ url: URL) -> URL {
        guard
            let playbackEndpoint,
            var streamComponents = URLComponents(url: url, resolvingAgainstBaseURL: false),
            let playbackComponents = URLComponents(
                url: playbackEndpoint,
                resolvingAgainstBaseURL: false
            )
        else {
            return url
        }
        streamComponents.scheme = playbackComponents.scheme
        streamComponents.host = playbackComponents.host
        streamComponents.port = playbackComponents.port
        let prefix = playbackComponents.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !prefix.isEmpty, !streamComponents.path.hasPrefix("/\(prefix)/") {
            streamComponents.path = "/\(prefix)" + streamComponents.path
        }
        return streamComponents.url ?? url
    }

    private func requiresCertificateBypass(for url: URL) -> Bool {
        guard allowsSelfSignedCertificates, url.scheme?.lowercased() == "https" else {
            return false
        }
        return CertificatePinStore.shared.trustedCertificateData(
            host: url.host,
            port: url.port
        ) != nil
    }

    private static func vlcPlaybackProfile(
        maxBitrate: Int,
        hlsSegmentContainer: String
    ) -> DeviceProfile {
        let audioCodecs = [
            "aac", "ac3", "alac", "amr_nb", "amr_wb", "dts", "eac3", "flac",
            "mp1", "mp2", "mp3", "opus", "pcm_alaw", "pcm_bluray", "pcm_dvd",
            "pcm_mulaw", "pcm_s16be", "pcm_s16le", "pcm_s24be", "pcm_s24le",
            "pcm_u8", "speex", "vorbis", "wavpack", "wmalossless", "wmapro",
            "wmav1", "wmav2"
        ].joined(separator: ",")
        let videoCodecs = [
            "av1", "dirac", "dv", "ffv1", "flv1", "h261", "h263", "h264", "hevc",
            "mjpeg", "mpeg1video", "mpeg2video", "mpeg4", "msmpeg4v1",
            "msmpeg4v2", "msmpeg4v3", "prores", "theora", "vc1", "vp8", "vp9",
            "wmv1", "wmv2", "wmv3"
        ].joined(separator: ",")
        let videoContainers = [
            "3g2", "3gp", "avi", "flv", "m2ts", "m4v", "mkv", "mov", "mp4",
            "mpeg", "mpegts", "mts", "ogm", "ogv", "ts", "vob", "webm", "wmv"
        ].joined(separator: ",")
        let textSubtitles = [
            "ass", "cc_dec", "mov_text", "mpl2", "pjs", "realtext", "sami",
            "srt", "ssa", "subrip", "subviewer", "subviewer1", "text", "ttml",
            "vplayer", "vtt"
        ]
        let imageSubtitles = ["dvbsub", "dvdsub", "pgssub", "xsub"]
        return DeviceProfile(
            codecProfiles: ["h264", "hevc", "vp9", "av1"].map { codec in
                CodecProfile(
                    codec: codec,
                    conditions: (hlsSegmentContainer == "ts" ? [
                        ProfileCondition(condition: .lessThanEqual, isRequired: true, property: .width,
                            value: String(GreenfieldQualityPolicy.maximumVideoSize(bitrate: maxBitrate).width)),
                        ProfileCondition(condition: .lessThanEqual, isRequired: true, property: .height,
                            value: String(GreenfieldQualityPolicy.maximumVideoSize(bitrate: maxBitrate).height))
                    ] : []) + [
                        ProfileCondition(
                            condition: .equalsAny,
                            isRequired: false,
                            property: .videoRangeType,
                            value: "SDR|Unknown"
                        )
                    ],
                    type: .video
                )
            },
            directPlayProfiles: [
                DirectPlayProfile(
                    audioCodec: audioCodecs,
                    container: videoContainers,
                    type: .video,
                    videoCodec: videoCodecs
                ),
                DirectPlayProfile(
                    audioCodec: audioCodecs,
                    container: "aac,ac3,alac,flac,m4a,mp3,ogg,opus,wav,wma",
                    type: .audio
                )
            ],
            maxStaticBitrate: 360_000_000,
            maxStaticMusicBitrate: min(maxBitrate, 8_000_000),
            maxStreamingBitrate: maxBitrate,
            musicStreamingTranscodingBitrate: 320_000,
            name: "Nastart MobileVLCKit \(MediaPlaybackCapabilities.current.deviceFamily)",
            subtitleProfiles: textSubtitles.map {
                SubtitleProfile(format: $0, method: .embed)
            } + textSubtitles.map {
                SubtitleProfile(format: $0, method: .external)
            } + imageSubtitles.map {
                SubtitleProfile(format: $0, method: .embed)
            },
            transcodingProfiles: [
                TranscodingProfile(
                    protocol: .hls,
                    audioCodec: "aac",
                    // Jellyfin fMP4 random starts retain pre-seek keyframes
                    // (-noaccurate_seek), but its VOD playlist starts at the
                    // requested segment time. H.264/AAC TS uses accurate seek
                    // to preserve content position across Greenfield switches.
                    container: hlsSegmentContainer,
                    context: .streaming,
                    isBreakOnNonKeyFrames: true,
                    maxAudioChannels: "8",
                    minSegments: hlsSegmentContainer == "ts" ? 1 : 2,
                    // A one-second VOD segment turns a multi-hour movie into
                    // thousands of entries and delays the first playlist by
                    // tens of seconds. Four seconds keeps seeks responsive
                    // without making the playlist itself a startup bottleneck.
                    segmentLength: hlsSegmentContainer == "ts" ? 4 : nil,
                    transcodeSeekInfo: .auto,
                    type: .video,
                    videoCodec: "h264"
                )
            ]
        )
    }

    private func loadHome() async {
        let sessionID = responseScope.sessionID
        let startedAt = Date()
        record(
            "diagnostics.jellyfin.library_loading",
            level: .info,
            details: ["stage": "started"]
        )
        do {
            let loadedLibraries = try await loadViews()
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            awaitingRestoredLibrary = false
            libraries = loadedLibraries
            isLoading = false
            record(
                "diagnostics.jellyfin.library_loaded",
                level: .info,
                details: [
                    "stage": "views",
                    "libraries": "\(loadedLibraries.count)",
                    "durationMs": Self.elapsedMilliseconds(since: startedAt)
                ]
            )
        } catch {
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            if isExpectedCancellation(error) {
                isLoading = false
                return
            }
            let sessionRejected = JellyfinSessionRejectionPolicy.requiresSignIn(after: error)
            if sessionRejected {
                record("diagnostics.jellyfin.session_unauthorized", level: .warning,
                       details: ["stage": "library", "httpStatus": "401"])
            }
            if awaitingRestoredLibrary, sessionRejected {
                guard !recoveringRestoredLibrary else { return }
                restoredLibraryRejected = true
                if await recoverRejectedStoredSessionIfNeeded() { return }
                guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            }
            isLoading = false
            record(
                "diagnostics.jellyfin.library_failed",
                level: .error,
                details: diagnosticDetails(for: error)
            )
            if sessionRejected {
                if await attemptSilentReauthentication(stage: "library") {
                    await loadHome()
                    return
                }
                if responseScope.acceptsSession(sessionID) { expireRejectedSession(stage: "library") }
                return
            }
            errorMessage = NSLocalizedString("jellyfin.library.load_failed", comment: "")
            return
        }

        do {
            let shelfStartedAt = Date()
            try await refreshResumeItems(sessionID: sessionID)
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            recordHomeShelfLoaded("resume", count: continueWatching.count, since: shelfStartedAt)
        } catch {
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            recordHomeShelfFailed("resume", error: error)
        }

        do {
            let shelfStartedAt = Date()
            let loaded = try await loadItems(parentID: nil, kinds: [.movie], limit: 36)
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            movies = loaded
            registerFavoriteState(from: movies)
            recordHomeShelfLoaded("movies", count: movies.count, since: shelfStartedAt)
        } catch {
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            recordHomeShelfFailed("movies", error: error)
        }

        do {
            let shelfStartedAt = Date()
            let loaded = try await loadItems(parentID: nil, kinds: [.series], limit: 36)
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            series = loaded
            registerFavoriteState(from: series)
            recordHomeShelfLoaded("series", count: series.count, since: shelfStartedAt)
        } catch {
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            recordHomeShelfFailed("series", error: error)
        }

        do {
            let shelfStartedAt = Date()
            let loaded = try await loadItems(
                parentID: nil,
                kinds: [.movie, .series],
                limit: 24,
                sortBy: [.dateCreated],
                sortOrder: [.descending]
            )
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            recentlyAdded = loaded
            registerFavoriteState(from: recentlyAdded)
            recordHomeShelfLoaded("recentlyAdded", count: recentlyAdded.count, since: shelfStartedAt)
        } catch {
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            recordHomeShelfFailed("recentlyAdded", error: error)
        }

        do {
            let shelfStartedAt = Date()
            let loaded = try await loadItems(
                parentID: nil,
                kinds: [.movie, .series, .episode, .audio, .video, .musicAlbum, .musicVideo],
                limit: 60,
                favoriteOnly: true
            )
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            favorites = loaded
            registerFavoriteState(from: favorites)
            recordHomeShelfLoaded("favorites", count: favorites.count, since: shelfStartedAt)
        } catch {
            guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { return }
            recordHomeShelfFailed("favorites", error: error)
        }

        let serverFavoriteIDs = (continueWatching + movies + series + recentlyAdded + favorites)
            .filter(\.isFavorite)
            .map(\.id)
        favoriteItemIDs = Set(serverFavoriteIDs + favorites.map(\.id))
        record(
            "diagnostics.jellyfin.library_loaded",
            level: .info,
            details: [
                "stage": "completed",
                "libraries": "\(libraries.count)",
                "resume": "\(continueWatching.count)",
                "movies": "\(movies.count)",
                "series": "\(series.count)",
                "recentlyAdded": "\(recentlyAdded.count)",
                "favorites": "\(favorites.count)",
                "durationMs": Self.elapsedMilliseconds(since: startedAt)
            ]
        )
        if let client {
            scheduleBitrateMeasurementIfNeeded(client: client)
        }
    }

    private func recordHomeShelfLoaded(
        _ shelf: String,
        count: Int,
        since startedAt: Date
    ) {
        record(
            "diagnostics.jellyfin.library_loaded",
            level: .info,
            details: [
                "stage": shelf,
                "count": "\(count)",
                "durationMs": Self.elapsedMilliseconds(since: startedAt)
            ]
        )
    }

    private func recordHomeShelfFailed(_ shelf: String, error: Error) {
        if isExpectedCancellation(error) {
            return
        }
        record(
            "diagnostics.jellyfin.library_failed",
            level: .warning,
            details: diagnosticDetails(for: error).merging([
                "stage": shelf
            ]) { current, _ in current }
        )
    }

    private func isExpectedCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        let value = error as NSError
        return value.domain == NSURLErrorDomain && value.code == NSURLErrorCancelled
    }

    private func loadViews() async throws -> [JellyfinMediaEntry] {
        guard let client, let userID else { throw JellyfinLibraryError.missingSession }
        var parameters = Paths.GetUserViewsParameters()
        parameters.userID = userID
        parameters.isIncludeHidden = false
        let response = try await client.send(Paths.getUserViews(parameters: parameters)).value
        return (response.items ?? []).compactMap(mapItem)
    }

    private func refreshResumeItems(
        sessionID: UUID,
        activityTicket: PlaybackActivityScope.Ticket? = nil
    ) async throws {
        guard responseScope.acceptsSession(sessionID), !Task.isCancelled else { throw CancellationError() }
        guard let client, let userID else { throw JellyfinLibraryError.missingSession }
        if let activityTicket, !playbackActivity.isCurrent(activityTicket) { throw CancellationError() }
        let request = responseScope.beginResumeRequest()
        var parameters = Paths.GetResumeItemsParameters()
        parameters.userID = userID
        parameters.limit = 20
        parameters.fields = itemFields
        parameters.mediaTypes = [.video, .audio]
        parameters.enableUserData = true
        parameters.enableImages = true
        parameters.enableImageTypes = [.primary, .thumb, .backdrop, .logo]
        parameters.includeItemTypes = [.movie, .episode, .audio, .video]
        let response = try await client.send(Paths.getResumeItems(parameters: parameters)).value
        try Task.checkCancellation()
        guard responseScope.acceptsResumeResponse(request) else { throw CancellationError() }
        if let activityTicket, !playbackActivity.isCurrent(activityTicket) { throw CancellationError() }
        // Validate and publish in one actor turn; returning an unchecked array
        // to a suspended caller would reopen the stale-response race.
        continueWatching = (response.items ?? []).compactMap(mapItem)
        registerFavoriteState(from: continueWatching)
    }

    private func loadItems(
        parentID: String?,
        kinds: [BaseItemKind],
        limit: Int,
        searchTerm: String? = nil,
        favoriteOnly: Bool? = nil,
        sortBy: [ItemSortBy] = [.sortName],
        sortOrder: [JellyfinAPI.SortOrder] = [.ascending]
    ) async throws -> [JellyfinMediaEntry] {
        guard let client, let userID else { throw JellyfinLibraryError.missingSession }
        var parameters = Paths.GetItemsParameters()
        parameters.userID = userID
        parameters.parentID = parentID
        parameters.limit = limit
        parameters.isRecursive = true
        parameters.searchTerm = searchTerm
        parameters.isFavorite = favoriteOnly
        parameters.fields = itemFields
        parameters.includeItemTypes = kinds
        parameters.sortBy = sortBy
        parameters.sortOrder = sortOrder
        parameters.enableUserData = true
        parameters.enableImages = true
        parameters.imageTypeLimit = 1
        parameters.enableImageTypes = [.primary, .thumb, .backdrop, .logo]
        let response = try await client.send(Paths.getItems(parameters: parameters)).value
        return (response.items ?? []).compactMap(mapItem)
    }

    private var itemFields: [ItemFields] {
        [
            .overview,
            .primaryImageAspectRatio,
            .mediaSources,
            .mediaStreams,
            .chapters,
            .path,
            .genres,
            .dateCreated
        ]
    }

    private func registerFavoriteState(from items: [JellyfinMediaEntry]) {
        favoriteItemIDs.formUnion(items.filter(\.isFavorite).map(\.id))
    }

    private func mapItem(_ item: BaseItemDto) -> JellyfinMediaEntry? {
        guard let id = item.id, let title = item.name, !title.isEmpty else { return nil }
        let kind: JellyfinEntryKind
        switch item.type {
        case .collectionFolder, .folder: kind = .library
        case .movie: kind = .movie
        case .series: kind = .series
        case .episode: kind = .episode
        case .musicAlbum: kind = .musicAlbum
        case .audio: kind = .audio
        case .video, .musicVideo: kind = .video
        default: kind = .unknown
        }
        let imageItemID = item.imageTags?[ImageType.primary.rawValue] == nil
            ? (item.parentPrimaryImageItemID ?? id)
            : id
        let imageTag = item.imageTags?[ImageType.primary.rawValue] ?? item.parentPrimaryImageTag
        let mediaSource = preferredMediaSource(from: item.mediaSources ?? [])
        let mediaStreams = mediaSource?.mediaStreams ?? item.mediaStreams ?? []
        let videoStream = mediaStreams.first { $0.type == .video }
        let audioStreams = mediaStreams.filter { $0.type == .audio }
        let audioStream = audioStreams.first
        let subtitleStreams = mediaStreams.filter { $0.type == .subtitle }
        let audioTracks = audioStreams.compactMap(Self.mediaTrack)
        let subtitleTracks = subtitleStreams.compactMap(Self.mediaTrack)
        let defaultAudioStreamIndex = mediaSource?.defaultAudioStreamIndex
            ?? audioStreams.first(where: { $0.isDefault == true })?.index
            ?? audioStreams.first?.index
        let preferredSubtitleIndex = PlaybackDefaultSubtitlePolicy.select(
            tracks: subtitleStreams.compactMap { stream in
                stream.index.map {
                    .init(index: $0, language: stream.language,
                          isForced: stream.isForced == true, isDefault: stream.isDefault == true)
                }
            },
            serverDefault: mediaSource?.defaultSubtitleStreamIndex
        )
        let preferredSubtitle = preferredSubtitleIndex.flatMap { index in
            subtitleStreams.first { $0.index == index }
        }
        let people = (item.people ?? []).compactMap { person -> JellyfinPersonEntry? in
            guard let name = person.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else {
                return nil
            }
            return JellyfinPersonEntry(
                id: person.id ?? "\(name)|\(person.role ?? "")",
                imageItemID: person.id,
                name: name,
                role: person.role,
                type: person.type?.rawValue,
                imageTag: person.primaryImageTag
            )
        }
        let resolvedTitles = MediaFilenameParser.resolveDisplayTitles(
            rawTitle: title,
            originalTitle: item.originalTitle
        )
        let itemDurationSeconds = (item.runTimeTicks ?? mediaSource?.runTimeTicks).map { Double($0) / 10_000_000 }
        let normalizedChapters = PlaybackChapterCatalogPolicy.normalize(
            (item.chapters ?? []).compactMap { chapter in
                guard let ticks = chapter.startPositionTicks, ticks >= 0 else { return nil }
                return PlaybackChapter(
                    title: chapter.name ?? "",
                    startSeconds: Double(ticks) / 10_000_000
                )
            },
            totalDuration: itemDurationSeconds
        )
        return JellyfinMediaEntry(
            id: id,
            title: resolvedTitles.primary,
            subtitle: subtitle(for: item, kind: kind),
            overview: item.overview ?? "",
            kind: kind,
            collectionType: item.collectionType?.rawValue,
            imageItemID: imageItemID,
            imageTag: imageTag,
            logoImageTag: item.imageTags?[ImageType.logo.rawValue],
            thumbImageTag: item.imageTags?[ImageType.thumb.rawValue],
            backdropImageTag: item.backdropImageTags?.first,
            backdropImageTags: Array((item.backdropImageTags ?? []).prefix(4)),
            container: item.container ?? mediaSource?.container,
            mediaSourceID: mediaSource?.id,
            defaultAudioStreamIndex: defaultAudioStreamIndex,
            preferredSubtitleStreamIndex: preferredSubtitle?.index,
            preferredSubtitleCodec: preferredSubtitle?.codec,
            audioTracks: audioTracks,
            subtitleTracks: subtitleTracks,
            progress: item.userData?.playedPercentage.map { min(max($0 / 100, 0), 1) },
            playbackPositionTicks: item.userData?.playbackPositionTicks,
            serverLastPlayedAt: item.userData?.lastPlayedDate,
            serverMarkedPlayed: item.userData?.isPlayed == true,
            runTimeTicks: item.runTimeTicks ?? mediaSource?.runTimeTicks,
            seriesID: item.seriesID,
            seriesName: item.seriesName,
            seasonNumber: item.parentIndexNumber,
            episodeNumber: item.indexNumber,
            chapters: normalizedChapters,
            isFavorite: item.userData?.isFavorite == true,
            genres: item.genres ?? [],
            communityRating: item.communityRating.map(Double.init),
            officialRating: item.officialRating,
            videoDescription: Self.videoDescription(for: videoStream),
            audioDescription: Self.audioDescription(for: audioStream),
            originalTitle: resolvedTitles.secondary,
            tagline: item.taglines?.first(where: { !$0.isEmpty }),
            productionYear: item.productionYear,
            premiereDate: item.premiereDate,
            people: people,
            studios: (item.studios ?? []).compactMap(\.name).filter { !$0.isEmpty },
            externalLinks: Self.externalLinks(for: item),
            mediaPath: mediaSource?.path ?? item.path,
            mediaSize: mediaSource?.size,
            mediaBitrate: mediaSource?.bitrate,
            dolbyVideo: PlaybackDolbySourceInfo(visionProfile: videoStream?.dvProfile,
                visionLevel: videoStream?.dvLevel, baseLayerCompatibilityID: videoStream?.dvBlSignalCompatibilityID)
        )
    }

    private func preferredMediaSource(from sources: [MediaSourceInfo]) -> MediaSourceInfo? {
        guard !sources.isEmpty else { return nil }
        // Automatic playback must describe the original asset consistently.
        // Never choose a lower-bitrate MediaSource just because a previous
        // throughput sample was conservative; that silently changes the title
        // before the player has had a chance to try the original route. Manual
        // quality selection is the only place that should request HLS.
        return sources.max { lhs, rhs in
            (lhs.bitrate ?? 0) < (rhs.bitrate ?? 0)
        } ?? sources.first
    }

    private static func externalLinks(for item: BaseItemDto) -> [JellyfinExternalLink] {
        var links: [JellyfinExternalLink] = []
        var seen = Set<String>()

        for link in item.externalURLs ?? [] {
            guard let value = link.url,
                  let url = URL(string: value),
                  ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
                  seen.insert(url.absoluteString).inserted else {
                continue
            }
            links.append(JellyfinExternalLink(name: link.name ?? url.host ?? value, url: url))
        }

        let providers = item.providerIDs ?? [:]
        let providerLinks: [(String, String?)] = [
            ("IMDb", providers.first { $0.key.caseInsensitiveCompare("imdb") == .orderedSame }
                .map { "https://www.imdb.com/title/\($0.value)/" }),
            ("TMDB", providers.first { $0.key.caseInsensitiveCompare("tmdb") == .orderedSame }
                .map { "https://www.themoviedb.org/\(item.type == .series ? "tv" : "movie")/\($0.value)" })
        ]
        for (name, value) in providerLinks {
            guard let value,
                  let url = URL(string: value),
                  seen.insert(url.absoluteString).inserted else {
                continue
            }
            links.append(JellyfinExternalLink(name: name, url: url))
        }
        return links
    }

    private static func mediaTrack(_ stream: MediaStream) -> JellyfinMediaTrack? {
        guard let index = stream.index else { return nil }
        let fallbackTitle = [stream.language, stream.codec?.uppercased()]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        let displayTitle = stream.displayTitle
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0.isEmpty ? nil : $0 }
        return JellyfinMediaTrack(
            index: index,
            title: displayTitle ?? (fallbackTitle.isEmpty ? "#\(index)" : fallbackTitle),
            codec: stream.codec,
            profile: stream.profile,
            audioSpatialFormat: stream.audioSpatialFormat?.rawValue,
            isDefault: stream.isDefault == true,
            isForced: stream.isForced == true
        )
    }

    private static func videoDescription(for stream: MediaStream?) -> String? {
        guard let stream else { return nil }
        return MediaDetailDesign.videoDescription(height: stream.height, codec: stream.codec,
            isHDR: stream.videoRangeType.map { $0 != .unknown && $0 != .sdr } ?? false,
            fallback: stream.displayTitle)
    }

    private static func audioDescription(for stream: MediaStream?) -> String? {
        guard let stream else { return nil }
        return MediaDetailDesign.audioDescription(codec: stream.codec, channels: stream.channels, fallback: stream.displayTitle)
    }

    private func subtitle(for item: BaseItemDto, kind: JellyfinEntryKind) -> String {
        if kind == .episode {
            let season = item.parentIndexNumber.map { "S\($0)" } ?? ""
            let episode = item.indexNumber.map { "E\($0)" } ?? ""
            return [item.seriesName, season + episode].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
        let duration = item.runTimeTicks.flatMap { ticks -> String? in
            guard ticks > 0 else { return nil }
            let minutes = Int(ticks / 600_000_000)
            guard minutes > 0 else { return nil }
            return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
        }
        return [item.productionYear.map(String.init), duration]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func makeClient(accessToken: String?, at target: URL? = nil) -> JellyfinClient {
        let clientEndpoint = target ?? endpoint
        let delegate = JellyfinCertificateTrustDelegate(
            trustedHost: clientEndpoint.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
        )
        if target == nil { trustDelegate = delegate }
        let configuration = JellyfinPlaybackSessionPolicy.configuration()
        let deviceID = JellyfinDeviceIdentity.persistentDeviceID
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1"
        return JellyfinClient(
            configuration: .init(
                url: clientEndpoint,
                accessToken: accessToken,
                client: "Nastart",
                deviceName: UIDevice.current.model,
                deviceID: deviceID,
                version: appVersion
            ),
            sessionConfiguration: configuration,
            sessionDelegate: target == nil ? delegate : JellyfinIdentityProbeDelegate(
                host: clientEndpoint.host, allowsSelfSignedCertificates: allowsSelfSignedCertificates)
        )
    }

    private func record(
        _ messageKey: String,
        level: DiagnosticLogLevel,
        details: [String: String] = [:]
    ) {
        var fields = details
        fields["target"] = fields["target"] ?? DiagnosticLogStore.redactedURL(endpoint)
        if messageKey == "diagnostics.jellyfin.login_succeeded" ||
            messageKey == "diagnostics.jellyfin.session_rejected" ||
            messageKey.hasPrefix("diagnostics.jellyfin.session_silent_reauth_") || fields["httpStatus"] == "401" {
            let id = client?.configuration.deviceID ?? JellyfinDeviceIdentity.persistentDeviceID
            fields["deviceIDPrefix"] = String(id.prefix(8))
            fields["deviceIDStorage"] = JellyfinDeviceIdentity.storageStatus
        }
        DiagnosticLogStore.shared.record(level, categoryKey: "diagnostics.category.media",
                                         messageKey: messageKey, details: fields)
    }

    func recordPlaybackPreparationFailure(_ error: Error, preparationID: UUID) {
        guard let messageKey = JellyfinPlaybackPreparationErrorPolicy.messageKey(for: error) else { return }
        record("diagnostics.jellyfin.playback_failed", level: .error,
            details: diagnosticDetails(for: error).merging([
                "stage": "detailPreparation",
                "preparationID": String(preparationID.uuidString.prefix(8)),
                "failureMessageKey": messageKey,
                "network": PlaybackNetworkObserver.shared.snapshot().cacheKey
            ]) { _, new in new })
    }

    private func diagnosticDetails(for error: Error) -> [String: String] {
        let value = error as NSError
        var details = [
            "errorDomain": value.domain,
            "errorCode": "\(value.code)",
            "description": value.localizedDescription,
            "errorType": String(reflecting: type(of: error)),
            "transport": endpoint.scheme?.lowercased() ?? "-"
        ]
        if let status = httpStatusCode(for: error) {
            details["httpStatus"] = "\(status)"
        }
        return details
    }

    private func loginErrorMessage(for error: Error) -> String {
        switch httpStatusCode(for: error) {
        case 401:
            return NSLocalizedString("jellyfin.login.invalid_credentials", comment: "")
        case 403:
            return NSLocalizedString("jellyfin.login.denied", comment: "")
        case 429:
            return NSLocalizedString("jellyfin.login.rate_limited", comment: "")
        default:
            return NSLocalizedString("jellyfin.login.failed", comment: "")
        }
    }

    private func httpStatusCode(for error: Error) -> Int? {
        JellyfinHTTPStatus.code(for: error)
    }
}

struct JellyfinLibraryView: View {
    let service: LaunchpadService
    let dsmSession: DSMSession?
    let dsmSharedFolderPaths: [String]
    @StateObject private var store: JellyfinLibraryStore

    init(
        service: LaunchpadService,
        endpoint: URL,
        allowsSelfSignedCertificates: Bool,
        dsmSession: DSMSession? = nil,
        dsmSharedFolderPaths: [String] = [],
        fallbackEndpoints: [URL] = [],
        connectionStore: NASConnectionStore? = nil
    ) {
        self.service = service
        self.dsmSession = dsmSession
        self.dsmSharedFolderPaths = dsmSharedFolderPaths
        _store = StateObject(wrappedValue: JellyfinLibraryStore(
            endpoint: endpoint,
            playbackEndpoint: nil,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            dsmSession: dsmSession,
            dsmSharedFolderPaths: dsmSharedFolderPaths,
            fallbackEndpoints: fallbackEndpoints,
            connectionStore: connectionStore
        ))
    }

    var body: some View {
        Group {
            if store.isLoading && !store.isAuthenticated {
                ProgressView("jellyfin.library.connecting")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !store.isAuthenticated {
                JellyfinLoginView(store: store)
            } else {
                JellyfinHomeView(store: store)
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(service.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: dsmPlaybackContextID) {
            store.updateDSMPlaybackContext(
                session: dsmSession,
                sharedFolderPaths: dsmSharedFolderPaths
            )
            await store.restoreIfNeeded()
        }
        .toolbar {
            if store.isAuthenticated {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    NavigationLink {
                        JellyfinFavoritesView(store: store)
                    } label: {
                        Image(systemName: "heart")
                    }
                    .accessibilityLabel(Text("jellyfin.favorites.title"))

                    NavigationLink {
                        JellyfinSearchView(store: store)
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel(Text("jellyfin.search.title"))

                    MediaLibraryMenu {
                        Button {
                            Task { await store.refresh() }
                        } label: {
                            Label("action.refresh", systemImage: "arrow.clockwise")
                        }
                        Button(role: .destructive) {
                            Task { await store.signOut() }
                        } label: {
                            Label("jellyfin.logout", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }
            }
        }
    }

    private var dsmPlaybackContextID: String {
        ([dsmSession?.sid ?? "-",
          dsmSession?.baseURL.absoluteString ?? "-",
          dsmSession?.endpoints.lanAddress?.absoluteString ?? "-"]
            + dsmSharedFolderPaths.sorted()).joined(separator: "|")
    }
}

private struct JellyfinLoginView: View {
    @ObservedObject var store: JellyfinLibraryStore
    @State private var username = ""
    @State private var password = ""
    @State private var showsPassword = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(AppTheme.accent)
                    Text("jellyfin.login.title")
                        .font(.title2.weight(.bold))
                    Text("jellyfin.login.description")
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                }

                VStack(spacing: 0) {
                    compactLoginTextField(
                        titleKey: "jellyfin.login.username",
                        placeholderKey: "jellyfin.login.username.example",
                        text: $username,
                        keyboardType: .asciiCapable
                    )
                    .textContentType(.username)
                    Divider()
                    HStack(spacing: 12) {
                        Text("jellyfin.login.password")
                            .foregroundStyle(.primary)
                        Group {
                            if showsPassword {
                                TextField("jellyfin.login.password.example", text: $password)
                            } else {
                                SecureField("jellyfin.login.password.example", text: $password)
                            }
                        }
                        .textContentType(.password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)

                        Button {
                            showsPassword.toggle()
                        } label: {
                            Image(systemName: showsPassword ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(showsPassword ? "jellyfin.login.password.hide" : "jellyfin.login.password.show"))
                    }
                    .padding(16)
                }
                .nastartSurface()
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                if let errorMessage = store.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    Task { await store.signIn(username: username, password: password) }
                } label: {
                    HStack(spacing: 8) {
                        if store.isLoading { ProgressView().tint(AppTheme.invertedForeground) }
                        Text("jellyfin.login.action")
                    }
                }
                .buttonStyle(NastartPrimaryButtonStyle())
                .disabled(store.isLoading || username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(24)
        }
        .onAppear {
            // After the server rejects a saved session, keep the account name.
            if username.isEmpty { username = store.username }
        }
    }

    private func compactLoginTextField(
        titleKey: LocalizedStringKey,
        placeholderKey: LocalizedStringKey,
        text: Binding<String>,
        keyboardType: UIKeyboardType
    ) -> some View {
        HStack(spacing: 12) {
            Text(titleKey)
                .foregroundStyle(.primary)
            TextField(placeholderKey, text: text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(keyboardType)
                .multilineTextAlignment(.trailing)
        }
        .padding(16)
    }
}

private struct JellyfinHomeView: View {
    @ObservedObject var store: JellyfinLibraryStore

    var body: some View {
        GeometryReader { viewport in
        let availableWidth = min(1400, max(0, viewport.size.width - 32))
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 12) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(AppTheme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.username)
                            .font(.headline.weight(.semibold))
                        Text("jellyfin.library.connected")
                            .font(.caption)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    Spacer()
                    if store.isLoading { ProgressView() }
                }

                if let errorMessage = store.errorMessage {
                    MediaLibraryLoadFailure(hasContent: hasVisibleContent,
                        title: Text("jellyfin.library.load_incomplete"), message: Text(errorMessage),
                        accent: AppTheme.accent, messageIdentifier: "jellyfin.home.error") {
                        Button("action.retry") {
                            Task { await store.refresh() }
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if !featuredItems.isEmpty {
                    JellyfinHeroCarousel(store: store, items: featuredItems,
                        landscape: viewport.size.width > viewport.size.height)
                }

                if !store.libraries.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        JellyfinShelfHeader(
                            titleKey: "jellyfin.library.mine",
                            count: store.libraries.count
                        )
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 12) {
                                ForEach(store.libraries) { library in
                                    NavigationLink {
                                        JellyfinCollectionView(store: store, library: library)
                                    } label: {
                                        JellyfinLibraryCard(store: store, library: library,
                                            width: shelfItemWidth(available: availableWidth, preferred: 220))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("jellyfin.home.library." + library.id)
                                }
                            }
                        }
                    }
                }

                if !store.continueWatching.isEmpty {
                    JellyfinPosterShelf(
                        store: store,
                        titleKey: "media.continue.title",
                        items: store.continueWatching,
                        posterWidth: shelfItemWidth(available: availableWidth, preferred: 230),
                        landscape: true, identifier: "continue"
                    )
                }

                if !store.favorites.isEmpty {
                    JellyfinPosterShelf(
                        store: store,
                        titleKey: "jellyfin.favorites.title",
                        items: Array(store.favorites.prefix(18)),
                        posterWidth: shelfItemWidth(available: availableWidth, preferred: 128),
                        landscape: false, identifier: "favorites"
                    )
                }

                if !store.movies.isEmpty {
                    JellyfinPosterShelf(
                        store: store,
                        titleKey: "media.movies.title",
                        items: store.movies,
                        posterWidth: shelfItemWidth(available: availableWidth, preferred: 128),
                        landscape: false, identifier: "movies"
                    )
                }

                if !store.series.isEmpty {
                    JellyfinPosterShelf(
                        store: store,
                        titleKey: "jellyfin.series.title",
                        items: store.series,
                        posterWidth: shelfItemWidth(available: availableWidth, preferred: 128),
                        landscape: false, identifier: "series"
                    )
                }

                if !store.isLoading,
                   store.libraries.isEmpty,
                   store.continueWatching.isEmpty,
                   store.movies.isEmpty,
                   store.series.isEmpty,
                   store.errorMessage == nil {
                    VStack(spacing: 12) {
                        Image(systemName: "rectangle.stack.badge.play")
                            .font(.system(size: 34))
                            .foregroundStyle(DeviceInformationStyle.note)
                        Text("jellyfin.library.empty")
                            .font(.headline)
                        Text("jellyfin.library.empty_detail")
                            .font(.subheadline)
                            .foregroundStyle(DeviceInformationStyle.note)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 44)
                }
            }
            .frame(maxWidth: 1400, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await store.refresh() }
        }
    }

    private func shelfItemWidth(available: CGFloat, preferred: CGFloat) -> CGFloat {
        let columns = available < 280 ? 1 : (available < 600 ? 2 : max(2, Int((available + 12) / (preferred + 12))))
        return max(1, ((available - CGFloat(columns - 1) * 12) / CGFloat(columns)).rounded(.down))
    }

    private var hasVisibleContent: Bool {
        !featuredItems.isEmpty || !store.libraries.isEmpty || !store.continueWatching.isEmpty
            || !store.favorites.isEmpty || !store.movies.isEmpty || !store.series.isEmpty
    }

    private var featuredItems: [JellyfinMediaEntry] {
        var seen = Set<String>()
        let resumableMovies = store.continueWatching.filter { $0.kind == .movie }
        return (resumableMovies + store.recentlyAdded + store.favorites + store.movies + store.series)
            .filter { item in
                guard
                    item.kind == .movie || item.kind == .series,
                    item.backdropImageTag != nil
                else {
                    return false
                }
                return seen.insert(item.id).inserted
            }
            .prefix(6)
            .map { $0 }
    }
}

private struct JellyfinShelfHeader: View {
    let titleKey: LocalizedStringKey
    let count: Int?

    init(titleKey: LocalizedStringKey, count: Int? = nil) {
        self.titleKey = titleKey
        self.count = count
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(titleKey)
                .font(.title2.weight(.bold))
            Spacer()
            if let count {
                Text("\(count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(DeviceInformationStyle.note)
            }
        }
    }
}

private struct JellyfinHeroCarousel: View {
    @ObservedObject var store: JellyfinLibraryStore
    let items: [JellyfinMediaEntry]
    var landscape = false
    @Environment(\.displayScale) private var displayScale
    @State private var selection = 0

    var body: some View {
        GeometryReader { geometry in
            TabView(selection: $selection) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    NavigationLink {
                        JellyfinMediaRouteView(store: store, item: item)
                    } label: {
                        JellyfinHeroSlide(store: store, item: item,
                            imageWidth: min(2400, max(880, Int(geometry.size.width * displayScale))))
                            .frame(width: geometry.size.width, height: geometry.size.height)
                    }
                    .buttonStyle(.plain)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(width: geometry.size.width, height: geometry.size.height)
            .overlay(alignment: .topTrailing) {
                if items.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(items.indices, id: \.self) { index in
                            Capsule()
                                .fill(.white.opacity(index == selection ? 0.95 : 0.48))
                                .frame(width: index == selection ? 18 : 6, height: 6)
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(.black.opacity(0.32), in: Capsule())
                    .padding(14).accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: MediaDetailDesign.artworkRadius, style: .continuous))
        }
        .aspectRatio(landscape ? 21.0 / 9.0 : 16.0 / 9.0, contentMode: .fit)
        .accessibilityIdentifier("jellyfin.home.hero")
        .task(id: items.map(\.id)) {
            selection = min(selection, max(items.count - 1, 0))
            guard items.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.35)) { selection = (selection + 1) % items.count }
            }
        }
    }
}

private struct JellyfinCyclingBackdrop: View {
    @ObservedObject var store: JellyfinLibraryStore
    let item: JellyfinMediaEntry
    let imageWidth: Int
    var prefersBackdrop: Bool = true
    var onImageLoaded: ((UIImage) -> Void)? = nil
    @ObservedObject private var mediaAppearance = MediaAppearancePreferences.shared
    private var livePosterPreview: Bool { mediaAppearance.livePosterPreview }
    @State private var backdropIndex = 0

    private var backdropCount: Int {
        prefersBackdrop ? min(4, max(1, item.backdropImageTags.count)) : 1
    }

    var body: some View {
        let index = (prefersBackdrop && !item.backdropImageTags.isEmpty) ? (backdropIndex % backdropCount) : nil
        JellyfinPosterImage(
            url: store.imageURL(
                for: item,
                width: imageWidth,
                landscape: prefersBackdrop,
                prefersBackdrop: prefersBackdrop,
                quality: 94,
                backdropIndex: index
            ),
            onImageLoaded: onImageLoaded
        )
        .id("\(item.id)-\(prefersBackdrop ? "bd" : "pri")-\(index ?? 0)")
        .transition(.opacity)
        .task(id: "\(item.id)-\(backdropCount)-\(livePosterPreview)-\(prefersBackdrop)") {
            backdropIndex = 0
            guard prefersBackdrop, livePosterPreview, backdropCount > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 4_500_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 1.4)) {
                    backdropIndex = (backdropIndex + 1) % backdropCount
                }
            }
        }
    }
}

private struct JellyfinHeroSlide: View {
    @ObservedObject var store: JellyfinLibraryStore
    let item: JellyfinMediaEntry
    let imageWidth: Int
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        GeometryReader { geometry in
        ZStack(alignment: .bottomLeading) {
            MediaMotionBackdrop(subtle: true) {
                JellyfinCyclingBackdrop(store: store, item: item, imageWidth: imageWidth)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.28),
                    .init(color: .black.opacity(0.18), location: 0.52),
                    .init(color: .black.opacity(0.88), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 7) {
                Text(LocalizedStringKey(
                    item.kind == .series ? "jellyfin.series.title" : "media.movies.title"
                ))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.78))
                Text(item.title)
                    .font(
                        horizontalSizeClass == .regular
                            ? .title2.weight(.bold)
                            : .title3.weight(.bold)
                    )
                    .foregroundStyle(.white)
                    .lineLimit(2)
                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                }
                Label {
                    Text(LocalizedStringKey(
                        item.isPlayable ? "player.play_in_app" : "jellyfin.view_details"
                    ))
                } icon: {
                    Image(systemName: item.isPlayable ? "play.fill" : "arrow.right")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(horizontalSizeClass == .regular ? 20 : 14)
            .accessibilityIdentifier("jellyfin.home.hero.caption")
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .background(Color.black)
        .contentShape(Rectangle())
        }
    }
}

private struct JellyfinLibraryCard: View {
    @ObservedObject var store: JellyfinLibraryStore
    let library: JellyfinMediaEntry
    let width: CGFloat
    @State private var artwork: JellyfinMediaEntry?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            JellyfinPosterImage(
                url: store.imageURL(for: artwork ?? library, width: 880, landscape: true, prefersBackdrop: artwork != nil, quality: 94)
            )
            LinearGradient(
                colors: [.clear, .black.opacity(0.72)],
                startPoint: .center,
                endPoint: .bottom
            )
            Text(library.title)
                .font(.headline)
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(12)
        }
        .frame(width: width, height: width * 9 / 16)
        .clipShape(RoundedRectangle(cornerRadius: MediaDetailDesign.artworkRadius, style: .continuous))
        .task(id: library.id) {
            artwork = try? await store.libraryArtwork(library)
        }
    }
}

private struct JellyfinPosterShelf: View {
    @ObservedObject var store: JellyfinLibraryStore
    let titleKey: LocalizedStringKey
    let items: [JellyfinMediaEntry]
    let posterWidth: CGFloat
    let landscape: Bool
    let identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            JellyfinShelfHeader(titleKey: titleKey, count: items.count)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink {
                            JellyfinMediaRouteView(store: store, item: item)
                        } label: {
                            JellyfinPosterCard(
                                store: store,
                                item: item,
                                width: posterWidth,
                                landscape: landscape
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("jellyfin.home." + identifier + "." + item.id)
                    }
                }
            }
        }
    }
}

private struct JellyfinPosterCard: View {
    @ObservedObject var store: JellyfinLibraryStore
    let item: JellyfinMediaEntry
    let width: CGFloat
    let landscape: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .bottomLeading) {
                JellyfinPosterImage(
                    url: store.imageURL(
                        for: item,
                        width: Int(width * 3),
                        landscape: landscape
                    )
                )
                if let progress = item.effectivePlaybackProgress, progress > 0 {
                    GeometryReader { geometry in
                        VStack {
                            Spacer()
                            Rectangle()
                                .fill(Color.accentColor)
                                .frame(width: geometry.size.width * progress, height: 4)
                        }
                    }
                }
            }
            .frame(width: width, height: landscape ? width * 0.58 : width * 1.48)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

            Text(item.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
            if !item.subtitle.isEmpty {
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .lineLimit(1)
            }
        }
        .frame(width: width, alignment: .leading)
    }
}

private struct JellyfinGridPosterCard: View {
    @ObservedObject var store: JellyfinLibraryStore
    let item: JellyfinMediaEntry
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        MediaPosterCard(title: item.title, subtitle: item.subtitle,
                        progress: item.effectivePlaybackProgress,
                        canvas: Color(.tertiarySystemFill), accent: AppTheme.accent) {
            JellyfinPosterImage(url: store.imageURL(for: item, width: 540))
        }
    }
}

private struct JellyfinFavoritesView: View {
    @ObservedObject var store: JellyfinLibraryStore

    var body: some View {
        Group {
            if store.favorites.isEmpty {
                JellyfinEmptyState(
                    systemImage: "heart",
                    titleKey: "jellyfin.favorites.empty",
                    detailKey: "jellyfin.favorites.empty_detail"
                )
            } else {
                JellyfinResultGrid(store: store, items: store.favorites)
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle("jellyfin.favorites.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct JellyfinSearchView: View {
    @ObservedObject var store: JellyfinLibraryStore
    @State private var query = ""
    @State private var results: [JellyfinMediaEntry] = []
    @State private var readState = MediaReadState()
    @State private var retry = UUID()
    private struct Trigger: Equatable { let query: String; let retry: UUID }
    private var cleanedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Group {
            if cleanedQuery.isEmpty {
                JellyfinEmptyState(
                    systemImage: "magnifyingglass",
                    titleKey: "jellyfin.search.start",
                    detailKey: "jellyfin.search.start_detail"
                )
            } else if readState.phase(for: cleanedQuery) == .idle || readState.phase(for: cleanedQuery) == .loading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if readState.phase(for: cleanedQuery) == .failed {
                MediaLibraryEmptyState(systemImage: "exclamationmark.magnifyingglass",
                    title: Text("jellyfin.search.failed"), detail: Text("jellyfin.search.failed_detail"),
                    accent: AppTheme.accent) {
                    Button("action.retry") { retry = UUID() }.buttonStyle(.bordered)
                        .accessibilityIdentifier("jellyfin.search.retry")
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if results.isEmpty {
                JellyfinEmptyState(
                    systemImage: "rectangle.stack.badge.minus",
                    titleKey: "jellyfin.search.empty",
                    detailKey: "jellyfin.search.empty_detail"
                )
            } else {
                JellyfinResultGrid(store: store, items: results)
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle("jellyfin.search.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .searchable(text: $query,
                    placement: UIDevice.current.userInterfaceIdiom == .pad ? .navigationBarDrawer(displayMode: .always) : .automatic,
                    prompt: "jellyfin.search.placeholder")
        .task(id: Trigger(query: query, retry: retry)) {
            guard !cleanedQuery.isEmpty else {
                results = []
                readState = MediaReadState()
                return
            }
            let ticket = readState.begin(cleanedQuery)
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            do {
                let matches = try await store.search(query: ticket.identity)
                guard !Task.isCancelled, cleanedQuery == ticket.identity, readState.succeed(ticket) else { return }
                results = matches
            } catch {
                guard !Task.isCancelled, cleanedQuery == ticket.identity, readState.fail(ticket) else { return }
                results = []
            }
        }
    }
}

#if DEBUG
/// The real grid, empty state and search screens with no server or restored credentials.
struct NastartOfflineJellyfinPresentation: View {
    @StateObject private var store = JellyfinLibraryStore(
        endpoint: URL(string: "https://jellyfin.invalid")!,
        playbackEndpoint: URL(string: "https://jellyfin.invalid")!, allowsSelfSignedCertificates: false)

    var body: some View {
        List {
            NavigationLink("搜索") { JellyfinSearchView(store: store) }
                .accessibilityIdentifier("offline.jellyfin.search")
            NavigationLink("收藏") { JellyfinFavoritesView(store: store) }
                .accessibilityIdentifier("offline.jellyfin.favorites")
            NavigationLink("电影") {
                JellyfinResultGrid(store: store, items: [movie])
                    .nastartPageTheme(continuousCanvas: true)
                    .navigationTitle("电影")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .accessibilityIdentifier("offline.jellyfin.grid")
            NavigationLink("回退条目") { NastartOfflineFallbackMediaDetail() }
                .accessibilityIdentifier("offline.media.fallback")
        }
        .nastartInlineStackedPageList()
        .nastartRootNavigationTitle("Jellyfin")
    }

    private let movie = JellyfinMediaEntry(
        id: "offline-movie", title: "合成电影", subtitle: "2026", overview: "", kind: .movie,
        collectionType: nil, imageItemID: "", imageTag: nil, logoImageTag: nil, thumbImageTag: nil,
        backdropImageTag: nil, backdropImageTags: [], container: nil, mediaSourceID: nil,
        defaultAudioStreamIndex: nil, preferredSubtitleStreamIndex: nil, preferredSubtitleCodec: nil,
        audioTracks: [], subtitleTracks: [], progress: nil, playbackPositionTicks: nil, runTimeTicks: nil,
        seriesID: nil, seriesName: nil, seasonNumber: nil, episodeNumber: nil, chapters: [], isFavorite: false,
        genres: [], communityRating: nil, officialRating: nil, videoDescription: nil, audioDescription: nil,
        originalTitle: nil, tagline: nil, productionYear: 2026, premiereDate: nil, people: [], studios: [],
        externalLinks: [], mediaPath: nil, mediaSize: nil, mediaBitrate: nil, dolbyVideo: PlaybackDolbySourceInfo())
}
#endif

private struct JellyfinResultGrid: View {
    @ObservedObject var store: JellyfinLibraryStore
    let items: [JellyfinMediaEntry]
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var keyboard = SearchKeyboardObserver()

    var body: some View {
        GeometryReader { geometry in
        let layout = MediaPosterGridLayout.mobile(viewportWidth: geometry.size.width, compact: horizontalSizeClass == .compact, accessibility: typeSize.isAccessibilitySize)
        ScrollView {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: layout.horizontalSpacing, alignment: .top), count: layout.columns),
                spacing: layout.verticalSpacing
            ) {
                ForEach(items) { item in
                    NavigationLink {
                        JellyfinMediaRouteView(store: store, item: item)
                    } label: {
                        JellyfinGridPosterCard(store: store, item: item).frame(width: layout.itemWidth, alignment: .topLeading)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(width: layout.contentWidth)
            .padding(.top, 18)
            .padding(.bottom, max(24, keyboard.overlapHeight + 24))
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        }
    }
}

@MainActor
private final class SearchKeyboardObserver: ObservableObject {
    @Published private(set) var overlapHeight: CGFloat = 0
    private var showObserver: NSObjectProtocol?
    private var hideObserver: NSObjectProtocol?

    init() {
        let center = NotificationCenter.default
        showObserver = center.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification, object: nil, queue: .main) { [weak self] note in
            let frame = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue ?? .zero
            let screenHeight = UIScreen.main.bounds.height
            let overlap = max(0, screenHeight - frame.minY)
            Task { @MainActor in self?.overlapHeight = overlap }
        }
        hideObserver = center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.overlapHeight = 0 }
        }
    }

    deinit {
        if let showObserver { NotificationCenter.default.removeObserver(showObserver) }
        if let hideObserver { NotificationCenter.default.removeObserver(hideObserver) }
    }
}

private struct JellyfinEmptyState: View {
    let systemImage: String
    let titleKey: LocalizedStringKey
    let detailKey: LocalizedStringKey

    var body: some View {
        MediaLibraryEmptyState(systemImage: systemImage, title: Text(titleKey), detail: Text(detailKey), accent: AppTheme.accent)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct JellyfinCollectionView: View {
    @ObservedObject var store: JellyfinLibraryStore
    let library: JellyfinMediaEntry
    @State private var items: [JellyfinMediaEntry] = []
    @State private var isLoading = true
    @State private var failed = false
    @State private var query = ""
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geometry in
        let layout = MediaPosterGridLayout.mobile(viewportWidth: geometry.size.width, compact: horizontalSizeClass == .compact, accessibility: typeSize.isAccessibilitySize)
        ScrollView {
            MediaLibraryContent(isLoading: isLoading, hasContent: !items.isEmpty,
                failure: failed ? Text("jellyfin.library.load_failed") : nil,
                failureTitle: Text("jellyfin.library.load_incomplete"), accent: AppTheme.accent,
                messageIdentifier: "jellyfin.collection.error") {
                if visibleItems.isEmpty {
                    JellyfinEmptyState(
                        systemImage: query.isEmpty ? "rectangle.stack.badge.minus" : "magnifyingglass",
                        titleKey: query.isEmpty ? "jellyfin.library.empty" : "jellyfin.search.empty",
                        detailKey: query.isEmpty ? "jellyfin.library.empty_detail" : "jellyfin.search.empty_detail"
                    )
                    .frame(minHeight: 420)
                } else {
                    MediaPosterGrid(layout: layout) {
                        ForEach(visibleItems) { item in
                            NavigationLink {
                                JellyfinMediaRouteView(store: store, item: item)
                            } label: {
                                JellyfinGridPosterCard(store: store, item: item).frame(width: layout.itemWidth, alignment: .topLeading)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("jellyfin.collection.item." + item.id)
                        }
                    }
                    .frame(width: layout.contentWidth)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity)
                }
            } recovery: {
                Button("action.retry") { Task { await load() } }
                    .buttonStyle(.bordered)
            }
            .frame(minHeight: items.isEmpty ? max(0, geometry.size.height - 32) : nil)
            .padding(.horizontal, 16).padding(.vertical, 16)
        }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(library.title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "jellyfin.search.placeholder")
        .task { await load() }
    }

    private var visibleItems: [JellyfinMediaEntry] {
        let cleanedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedQuery.isEmpty else { return items }
        return items.filter {
            $0.title.localizedCaseInsensitiveContains(cleanedQuery)
                || $0.subtitle.localizedCaseInsensitiveContains(cleanedQuery)
        }
    }

    private func load() async {
        isLoading = true
        failed = false
        do {
            items = try await store.loadLibrary(library)
        } catch {
            failed = true
        }
        isLoading = false
    }
}

private struct JellyfinMediaRouteView: View {
    @ObservedObject var store: JellyfinLibraryStore
    let item: JellyfinMediaEntry

    var body: some View {
        if item.kind == .series {
            JellyfinSeriesView(store: store, series: item)
        } else if item.kind == .musicAlbum {
            JellyfinMusicAlbumView(store: store, album: item)
        } else {
            JellyfinMediaDetailView(store: store, item: item)
        }
    }
}

private struct JellyfinMusicAlbumView: View {
    @ObservedObject var store: JellyfinLibraryStore
    let album: JellyfinMediaEntry
    @State private var tracks: [JellyfinMediaEntry] = []
    @State private var isLoading = true
    @State private var failed = false

    var body: some View {
        GeometryReader { proxy in
            let contentWidth = min(max(proxy.size.width - 36, 0), 820)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    JellyfinDetailHeader(store: store, item: album)

                    LazyVStack(alignment: .leading, spacing: 20) {
                        JellyfinMetadataStrip(item: album)

                        MediaLibraryContent(
                            isLoading: isLoading,
                            hasContent: !tracks.isEmpty,
                            failure: failed ? Text("jellyfin.episodes.load_failed") : nil,
                            failureTitle: Text("jellyfin.episodes.load_incomplete"),
                            accent: AppTheme.accent,
                            messageIdentifier: "jellyfin.album.error"
                        ) {
                            if tracks.isEmpty {
                                NastartEmptyStateCard(
                                    symbol: "music.note",
                                    title: "暂无曲目",
                                    message: "此音乐专辑暂无可读取的音频文件"
                                )
                            } else {
                                ForEach(tracks) { track in
                                    NavigationLink {
                                        JellyfinMediaDetailView(store: store, item: track)
                                    } label: {
                                        JellyfinEpisodeRow(store: store, episode: track)
                                    }
                                    .buttonStyle(.plain)
                                    if track.id != tracks.last?.id {
                                        Divider()
                                    }
                                }
                            }
                        } recovery: {
                            Button("action.retry") { Task { await loadTracks() } }
                                .buttonStyle(.bordered)
                        }
                    }
                    .frame(width: contentWidth, alignment: .leading)
                    .padding(.top, 22)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity)
            }
            .mediaDetailScrollContainer()
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: album.id) { await loadTracks() }
    }

    private func loadTracks() async {
        isLoading = true
        failed = false
        do {
            tracks = try await store.loadAlbumTracks(albumID: album.id)
        } catch {
            failed = true
        }
        isLoading = false
    }
}

private struct JellyfinSeriesView: View {
    @ObservedObject var store: JellyfinLibraryStore
    let series: JellyfinMediaEntry
    @State private var episodes: [JellyfinMediaEntry] = []
    @State private var isLoading = true
    @State private var failed = false
    @State private var ambientPalette: MediaAmbientPalette = .fallback

    var body: some View {
        GeometryReader { proxy in
            let contentWidth = min(max(proxy.size.width - 36, 0), 820)

            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        JellyfinDetailHeader(
                            store: store,
                            item: series,
                            ambientPalette: ambientPalette,
                            onPaletteChange: { palette in
                                withAnimation(.easeInOut(duration: 0.45)) { ambientPalette = palette }
                            }
                        )

                        LazyVStack(alignment: .leading, spacing: 22) {
                            if !series.overview.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("jellyfin.overview.title")
                                        .font(.title3.weight(.bold))
                                    Text(series.overview)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .lineSpacing(4)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            JellyfinShelfHeader(
                                titleKey: "jellyfin.episodes.title",
                                count: isLoading ? nil : episodes.count
                            )

                            let groups = seasonGroups
                            if groups.count > 1 {
                                MediaSeasonShortcutBar {
                                    ForEach(groups, id: \.number) { season in
                                        let title = seasonTitle(season.number)
                                        Button(title) { withAnimation { scroll.scrollTo(title, anchor: .top) } }
                                            .buttonStyle(MediaLibraryCategoryStyle(selected: false, accent: AppTheme.accent))
                                    }
                                }
                            }

                            MediaLibraryContent(isLoading: isLoading, hasContent: !episodes.isEmpty,
                                failure: failed ? Text("jellyfin.episodes.load_failed") : nil,
                                failureTitle: Text("jellyfin.episodes.load_incomplete"), accent: AppTheme.accent,
                                messageIdentifier: "jellyfin.episodes.error") {
                                if episodes.isEmpty {
                                    JellyfinEmptyState(
                                        systemImage: "rectangle.stack.badge.minus",
                                        titleKey: "jellyfin.episodes.empty",
                                        detailKey: "jellyfin.episodes.empty_detail"
                                    )
                                    .frame(minHeight: 240)
                                } else {
                                    ForEach(groups, id: \.number) { season in
                                        LazyVStack(alignment: .leading, spacing: 12) {
                                            Text(seasonTitle(season.number))
                                                .font(.headline.weight(.bold))

                                            ForEach(season.episodes) { episode in
                                                NavigationLink {
                                                    JellyfinMediaDetailView(store: store, item: episode)
                                                } label: {
                                                    JellyfinEpisodeRow(store: store, episode: episode)
                                                }
                                                .buttonStyle(.plain)
                                                if episode.id != season.episodes.last?.id {
                                                    Divider()
                                                }
                                            }
                                        }
                                        .id(seasonTitle(season.number))
                                    }
                                }
                            } recovery: {
                                Button("action.retry") { Task { await loadEpisodes() } }
                                    .buttonStyle(.bordered)
                            }
                        }
                        .frame(width: contentWidth, alignment: .leading)
                        .padding(.top, 22)
                        .padding(.bottom, 32)
                        .frame(maxWidth: .infinity)
                    }
                    .frame(maxWidth: .infinity)
                }
                .mediaDetailScrollContainer()
                .ignoresSafeArea(.container, edges: .top)
            }
        }
        .background { MediaAmbientBackdropCanvas(palette: ambientPalette) }
        .mediaCinemaDetailChrome()
        .navigationTitle(series.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadEpisodes() }
    }

    private func loadEpisodes() async {
        isLoading = true
        failed = false
        do {
            episodes = try await store.loadEpisodes(seriesID: series.id)
        } catch {
            failed = true
        }
        isLoading = false
    }

    private var seasonGroups: [(number: Int?, episodes: [JellyfinMediaEntry])] {
        let grouped = Dictionary(grouping: episodes, by: \.seasonNumber)
        return grouped
            .map { (number: $0.key, episodes: $0.value) }
            .sorted { ($0.number ?? Int.max) < ($1.number ?? Int.max) }
    }

    private func seasonTitle(_ number: Int?) -> String {
        guard let number else {
            return NSLocalizedString("jellyfin.season.unknown", comment: "")
        }
        if number == 0 {
            return NSLocalizedString("jellyfin.season.specials", comment: "")
        }
        return String.localizedStringWithFormat(
            NSLocalizedString("jellyfin.season.format", comment: ""),
            number
        )
    }
}

private struct JellyfinEpisodeRow: View {
    @ObservedObject var store: JellyfinLibraryStore
    let episode: JellyfinMediaEntry

    var body: some View {
        MediaEpisodeRow(title: episode.title, subtitle: episode.subtitle,
            progress: episode.effectivePlaybackProgress, accent: AppTheme.accent) {
            JellyfinPosterImage(url: store.imageURL(for: episode, width: 480, landscape: true))
        }
    }
}

private struct JellyfinMediaDetailView: View {
    @Environment(\.appPlaybackHost) private var playbackHost
    @ObservedObject var store: JellyfinLibraryStore
    @Environment(\.dynamicTypeSize) private var typeSize
    let item: JellyfinMediaEntry
    @State private var playbackRequest: MediaPlaybackRequest?
    private let usesGreenfieldPlayer = true
    @State private var greenfieldPlaybackRequest: GreenfieldPlaybackLaunchRequest?
    @StateObject private var preparation = PlaybackPreparation()
    private var isPreparingPlayback: Bool { preparation.isPreparing }
    @State private var showPlaybackError = false
    @State private var playbackErrorMessageKey = "jellyfin.player.prepare_failed_detail"
    @State private var pendingExternalPlayback: PendingExternalPlayback?
    @State private var pendingShareRequest: MediaPlaybackRequest?
    @State private var showCredentialHandoffWarning = false
    @State private var sharePayload: ServiceSharePayload?
    @State private var selectedAudioStreamIndex: Int?
    @State private var selectedSubtitleStreamIndex: Int?
    @State private var didEditDetailTracks = false
    @State private var detailedItem: JellyfinMediaEntry?
    @State private var localPlaybackStopSnapshot: (itemID: String, position: Double, revision: UUID)?
    @State private var similarItems: [JellyfinMediaEntry] = []
    @State private var isLoadingDetails = false
    @State private var detailRead = MediaReadState()
    @State private var isOverviewExpanded = false
    @State private var ambientPalette: MediaAmbientPalette = .fallback

    init(store: JellyfinLibraryStore, item: JellyfinMediaEntry) {
        self.store = store
        self.item = item
        _selectedAudioStreamIndex = State(initialValue: item.defaultAudioStreamIndex)
        _selectedSubtitleStreamIndex = State(initialValue: item.preferredSubtitleStreamIndex)
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    JellyfinDetailHeader(
                        store: store,
                        item: mediaItem,
                        isPlaybackPresented: playbackRequest != nil || greenfieldPlaybackRequest != nil,
                        ambientPalette: ambientPalette,
                        onPaletteChange: { palette in
                            withAnimation(.easeInOut(duration: 0.45)) { ambientPalette = palette }
                        }
                    )

                    VStack(alignment: .leading, spacing: MediaDetailDesign.sectionSpacing) {
                    if let tagline = mediaItem.tagline, !tagline.isEmpty {
                        Text(tagline)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if mediaItem.isPlayable {
                        playbackActionRow

                        if mediaItem.audioTracks.count > 1 || !mediaItem.subtitleTracks.isEmpty {
                            playbackTrackControls
                        }
                    }

                    if let overview = MediaDetailSummary.normalized(mediaItem.overview) {
                        JellyfinDetailSection(titleKey: "jellyfin.overview.title") {
                            MediaDetailSummary(overview, lines: isOverviewExpanded ? nil : 6)
                            if overview.count > 180 && !typeSize.isAccessibilitySize {
                                Button(isOverviewExpanded ? "jellyfin.overview.collapse" : "jellyfin.overview.expand") {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        isOverviewExpanded.toggle()
                                    }
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                            }
                        }
                    }

                    MediaDetailInformation(studios: mediaItem.studios) {
                        if !mediaItem.people.isEmpty {
                            JellyfinPeopleShelf(store: store, people: Array(mediaItem.people.prefix(18)))
                        } else if let availability = MediaCreditsAvailability.resolve(hasPeople: false,
                            metadata: detailRead.phase(for: item.id), credits: .ready) {
                            JellyfinDetailSection(titleKey: "jellyfin.people.title") {
                                MediaDetailCreditsNotice(availability: availability,
                                    loading: Text("jellyfin.people.loading"), missing: Text("jellyfin.people.missing"),
                                    unavailable: Text("jellyfin.people.unavailable"))
                            }
                        }
                    } related: {
                        if !similarItems.isEmpty {
                            JellyfinSimilarShelf(store: store, items: similarItems)
                        }
                    } supplement: {
                        if !mediaItem.externalLinks.isEmpty {
                            JellyfinExternalLinksSection(links: mediaItem.externalLinks)
                        }

                        if mediaItem.mediaPath != nil || mediaItem.mediaSize != nil || mediaItem.mediaBitrate != nil {
                            JellyfinFileInformation(item: mediaItem)
                        }

                        if isLoadingDetails {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .accessibilityLabel(Text("jellyfin.details.loading"))
                        }
                    }
                    }
                    .frame(
                        width: min(820, max(geometry.size.width - 36, 0)),
                        alignment: .leading
                    )
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 56)
                    .frame(maxWidth: .infinity)
                    .zIndex(1)
                }
                .frame(width: geometry.size.width, alignment: .leading)
            }
            .mediaDetailScrollContainer()
            .ignoresSafeArea(.container, edges: .top)
        }
        .background { MediaAmbientBackdropCanvas(palette: ambientPalette) }
        .mediaCinemaDetailChrome()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: store.playbackStopSnapshot?.revision) { _ in
            guard let snapshot = store.playbackStopSnapshot else {
                localPlaybackStopSnapshot = nil
                return
            }
            guard snapshot.itemID == item.id else { return }
            localPlaybackStopSnapshot = snapshot
            didEditDetailTracks = false
            restoreSavedTrackSelection()
        }
        .onDisappear { preparation.cancel() }
        .task(id: item.id) {
            await loadDetailContent()
        }
        .alert("jellyfin.player.prepare_failed", isPresented: $showPlaybackError) {
            Button("action.ok", role: .cancel) {}
        } message: {
            Text(LocalizedStringKey(playbackErrorMessageKey))
        }
        .alert(
            "external.credential_warning.title",
            isPresented: $showCredentialHandoffWarning
        ) {
            Button("external.credential_warning.continue") {
                if let pendingExternalPlayback {
                    openExternalPlayback(pendingExternalPlayback)
                } else if let pendingShareRequest {
                    sharePayload = ServiceSharePayload(url: pendingShareRequest.url)
                }
                pendingExternalPlayback = nil
                pendingShareRequest = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingExternalPlayback = nil
                pendingShareRequest = nil
            }
        } message: {
            Text("external.credential_warning.message")
        }
        .sheet(item: $sharePayload) { payload in
            SystemShareView(items: [payload.url], includesVideoPlayers: true)
        }
        .fullScreenCover(item: $playbackRequest, onDismiss: {
            PlayerOrientationController.setPlayerActive(false)
        }) { request in
            NavigationStack {
                BuiltInMediaPlayerView(request: request)
            }
        }
        .greenfieldPlaybackCover(item: $greenfieldPlaybackRequest)
    }

    private var mediaItem: JellyfinMediaEntry {
        var result = detailedItem ?? item
        // Keep the confirmed local stop separate from fetched metadata: a
        // request started before exit can finish afterwards with an old position.
        // Retain this view's snapshot even if another item's stop is published.
        // A newly opened detail view uses fresh server data, not a historical
        // store snapshot that might predate playback on another device.
        if let snapshot = localPlaybackStopSnapshot, snapshot.itemID == item.id {
            let ticks = PlaybackPositionPolicy.ticks(for: snapshot.position)
            result.playbackPositionTicks = ticks
            result.progress = result.runTimeTicks.flatMap { duration in
                duration > 0 ? min(Double(ticks) / Double(duration), 1) : nil
            }
            return result
        }
        return store.entryWithLocalCheckpoint(result)
    }

    @MainActor
    private func loadDetailContent() async {
        let ticket = detailRead.begin(item.id)
        isLoadingDetails = true
        defer { isLoadingDetails = false }
        do {
            let loadedItem = try await store.loadDetail(itemID: item.id)
            try Task.checkCancellation()
            detailedItem = loadedItem
            if selectedAudioStreamIndex == nil {
                selectedAudioStreamIndex = loadedItem.defaultAudioStreamIndex
            }
            if selectedSubtitleStreamIndex == nil {
                selectedSubtitleStreamIndex = loadedItem.preferredSubtitleStreamIndex
            }
            restoreSavedTrackSelection()
            detailRead.succeed(ticket)
        } catch {
            guard !Task.isCancelled else { detailRead.cancel(ticket); return }
            detailedItem = nil
            detailRead.fail(ticket)
        }
        do {
            let loadedSimilarItems = try await store.loadSimilarItems(itemID: item.id)
            try Task.checkCancellation()
            similarItems = loadedSimilarItems
        } catch {
            guard !Task.isCancelled else { return }
            similarItems = []
        }
    }

    private var playbackActionRow: some View {
        let hasResume = (mediaItem.effectivePlaybackPositionTicks ?? 0) > 0
        let playTitleKey = isPreparingPlayback ? "jellyfin.player.preparing"
            : (hasResume ? "media.continue.title" : "player.play_in_app")
        let playSubtitle: String = {
            if let ep = mediaItem.episodeNumber, let spec = mediaItem.videoDescription {
                return "第 \(ep) 集 · \(spec)"
            }
            if let ticks = mediaItem.effectivePlaybackPositionTicks, ticks > 0 {
                return Self.resumeClock(ticks)
            }
            return mediaItem.videoDescription ?? ""
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button { preparePlayback() } label: {
                    MediaCinemaPlayLabel(Text(LocalizedStringKey(playTitleKey)), subtitle: playSubtitle,
                        isPreparing: isPreparingPlayback)
                }
                .buttonStyle(MediaCinemaPrimaryButtonStyle(accent: AppTheme.accent))
                .accessibilityIdentifier("jellyfin.detail.continue")

                if hasResume {
                    Button { preparePlayback(fromBeginning: true) } label: {
                        VStack(spacing: 2) {
                            Image(systemName: PlaybackControlDesign.restartSymbol)
                                .font(.system(size: 14, weight: .semibold))
                            Text("从头")
                                .font(.caption2.weight(.medium))
                        }
                    }
                    .buttonStyle(MediaCinemaAuxButtonStyle())
                    .accessibilityLabel(Text("player.play_from_beginning"))
                    .accessibilityIdentifier("jellyfin.detail.restart")
                }

                Button {
                    Task { await store.toggleFavorite(mediaItem) }
                } label: {
                    Image(systemName: store.isFavorite(mediaItem) ? "heart.fill" : "heart")
                        .foregroundStyle(store.isFavorite(mediaItem) ? AppTheme.accent : .white)
                }
                .buttonStyle(MediaCinemaCircleIconStyle())
                .accessibilityLabel(Text("jellyfin.favorite.toggle"))

                Menu {
                    if !ExternalOpenTarget.installedPlayers.isEmpty {
                        Section {
                            ForEach(ExternalOpenTarget.installedPlayers) { target in
                                Button(target.displayName) {
                                    prepareExternalPlayback(target)
                                }
                            }
                        } header: {
                            Text("external.installed_players")
                        }.nastartListSection()
                    }
                    Section {
                        Button("external.other_apps") {
                            prepareSharePlayback()
                        }
                    }.nastartListSection()
                } label: {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.15), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 0.85))
                }
                .accessibilityLabel(Text("devices.files.open_external"))
            }
            .accessibilityElement(children: .contain)
            .disabled(isPreparingPlayback)
            if let ticks = mediaItem.effectivePlaybackPositionTicks, ticks > 0,
               let duration = mediaItem.runTimeTicks, duration > 0 {
                Text("\(Self.resumeClock(ticks)) / \(Self.resumeClock(duration))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.72))
                    .accessibilityIdentifier("jellyfin.detail.resumePosition")
            }
            if isPreparingPlayback {
                Button("action.cancel") { preparation.cancel() }
                    .font(.subheadline)
            }
#if DEBUG
            if usesGreenfieldPlayer &&
                ProcessInfo.processInfo.environment["NASTART_TEST_STATIC_HLS"] == "1" {
                Button("静态 HLS 弱网测试") { prepareStaticHLSPlayback() }
                    .font(.subheadline.weight(.semibold))
                    .disabled(isPreparingPlayback)
            }
#endif
        }
    }

#if DEBUG
    private func prepareStaticHLSPlayback() {
        preparation.start { preparationID in
            let request = await DebugStaticHLSFixture.makeRequest()
            guard preparation.isCurrent(preparationID) else {
                request?.playbackTracker?.releasePreparedResources()
                return
            }
            guard let request else { presentPreparationError(JellyfinLibraryError.missingPlaybackURL, id: preparationID); return }
            PlayerOrientationController.prepareForPresentation(request.initialOrientationMode)
            greenfieldPlaybackRequest = request.greenfieldPlaybackLaunchRequest()
        }
    }
#endif

    private static func resumeClock(_ ticks: Int) -> String {
        let seconds = max(0, ticks / 10_000_000)
        return String(format: "%02ld:%02ld:%02ld", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    private func preparePlayback(fromBeginning: Bool = false) {
        var itemToPlay = mediaItem
        if fromBeginning {
            itemToPlay.progress = 0
            itemToPlay.playbackPositionTicks = 0
        }
        let entry = itemToPlay
        let coldStartTraceID = PlaybackColdStartTracer.makeTraceID()
        let plannedTicks = fromBeginning ? 0 : max(entry.effectivePlaybackPositionTicks ?? 0, 0)
        let plannedStartSeconds = Double(plannedTicks) / 10_000_000
        let isResume = !fromBeginning && plannedTicks > 0
        let entrySource = fromBeginning ? "jellyfin.detail.restart" : (isResume ? "jellyfin.detail.continue" : "jellyfin.detail.play")
        if entry.kind != .audio {
            let containerHint = entry.container?.split(separator: ",", maxSplits: 1).first.map(String.init)
            PlaybackColdStartTracer.shared.recordPlayTap(
                traceID: coldStartTraceID,
                entrySource: entrySource,
                isResume: isResume,
                plannedStartSeconds: plannedStartSeconds,
                container: containerHint,
                bitrate: entry.mediaBitrate,
                networkType: PlaybackNetworkObserver.shared.snapshot().cacheKey
            )
        }
        preparation.start { preparationID in
            do {
                let requestsGreenfield = usesGreenfieldPlayer
                let request = try await store.playbackRequest(
                    for: entry,
                    selection: JellyfinPlaybackSelection(
                        audioStreamIndex: selectedAudioStreamIndex,
                        subtitleStreamIndex: selectedSubtitleStreamIndex
                    ),
                    forcedStartTimeTicks: fromBeginning ? 0 : nil,
                    prefersFastStartupDirectPlay: requestsGreenfield,
                    usesGreenfieldPlayback: requestsGreenfield,
                    playbackTraceID: coldStartTraceID,
                    entrySource: entrySource
                )
                if request != nil {
                    await preparation.holdPreparedResultForDebugIfRequested(preparationID, entry: "jellyfin")
                }
                guard preparation.isCurrent(preparationID) else {
                    request?.playbackTracker?.releasePreparedResources()
                    if let request { AuthenticatedMediaStreamProxy.shared.unregister(request.url) }
                    return
                }
                guard let request else { throw JellyfinLibraryError.missingPlaybackURL }
                if requestsGreenfield && !request.isAudioOnly {
                    DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.playback.next.detail_track_request", details: [
                            "playbackTraceID": request.playbackTraceID ?? "-",
                            "detailSubtitleID": selectedSubtitleStreamIndex.map(String.init) ?? "none",
                            "requestSubtitleID": request.selectedSourceSubtitleTrackID.map(String.init) ?? "none",
                            "requestSubtitleDisabled": String(request.prefersSubtitlesDisabled),
                            "requestSubtitleCount": String(request.sourceSubtitleTracks.count)
                        ])
                    PlayerOrientationController.prepareForPresentation(request.initialOrientationMode)
                    greenfieldPlaybackRequest = request.greenfieldPlaybackLaunchRequest()
                    return
                }
                if request.isAudioOnly, let playbackHost {
                    playbackHost.openAudio(request)
                    return
                }
                if !request.isAudioOnly { playbackHost?.stopAudio() }
                PlayerOrientationController.prepareForPresentation(
                    request.initialOrientationMode
                )
                playbackRequest = request
            } catch {
                guard preparation.isCurrent(preparationID) else { return }
                presentPreparationError(error, id: preparationID)
            }
        }
    }

    private func presentPreparationError(_ error: Error, id: UUID) {
        guard let key = JellyfinPlaybackPreparationErrorPolicy.messageKey(for: error) else { return }
        store.recordPlaybackPreparationFailure(error, preparationID: id)
        playbackErrorMessageKey = key
        showPlaybackError = true
    }

    private func restoreSavedTrackSelection() {
        guard usesGreenfieldPlayer, !didEditDetailTracks,
              let saved = store.savedPlaybackTrackSelection(for: mediaItem) else { return }
        selectedAudioStreamIndex = saved.audioStreamIndex
        selectedSubtitleStreamIndex = saved.subtitleStreamIndex
    }

    private var playbackTrackControls: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 240), spacing: 10, alignment: .leading)],
            alignment: .leading,
            spacing: 10
        ) {
            if mediaItem.audioTracks.count > 1 {
                Menu {
                    ForEach(mediaItem.audioTracks) { track in
                        Button {
                            selectedAudioStreamIndex = track.index
                            didEditDetailTracks = true
                        } label: {
                            if selectedAudioStreamIndex == track.index {
                                Label(track.title, systemImage: "checkmark")
                            } else {
                                Text(track.title)
                            }
                        }
                    }
                } label: {
                    playbackTrackLabel(
                        systemImage: "waveform",
                        titleKey: "player.audio_tracks",
                        value: mediaItem.audioTracks
                            .first(where: { $0.index == selectedAudioStreamIndex })?
                            .title
                    )
                }
                .frame(maxWidth: .infinity)
            }

            if !mediaItem.subtitleTracks.isEmpty {
                Menu {
                    Button {
                        selectedSubtitleStreamIndex = nil
                        didEditDetailTracks = true
                    } label: {
                        if selectedSubtitleStreamIndex == nil {
                            Label("player.subtitles.off", systemImage: "checkmark")
                        } else {
                            Text("player.subtitles.off")
                        }
                    }
                    ForEach(mediaItem.subtitleTracks) { track in
                        Button {
                            selectedSubtitleStreamIndex = track.index
                            didEditDetailTracks = true
                        } label: {
                            if selectedSubtitleStreamIndex == track.index {
                                Label(track.title, systemImage: "checkmark")
                            } else {
                                Text(track.title)
                            }
                        }
                    }
                } label: {
                    playbackTrackLabel(
                        systemImage: "captions.bubble",
                        titleKey: "player.subtitles",
                        value: mediaItem.subtitleTracks
                            .first(where: { $0.index == selectedSubtitleStreamIndex })?
                            .title
                            ?? NSLocalizedString("player.subtitles.off", comment: "")
                    )
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func playbackTrackLabel(
        systemImage: String,
        titleKey: LocalizedStringKey,
        value: String?
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            VStack(alignment: .leading, spacing: 1) {
                Text(titleKey)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value ?? "-")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 48)
        .nastartSurface()
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func prepareExternalPlayback(_ target: ExternalOpenTarget) {
        preparation.start { preparationID in
            do {
                guard let request = try await store.externalPlaybackRequest(
                    for: mediaItem,
                    selection: JellyfinPlaybackSelection(
                        audioStreamIndex: selectedAudioStreamIndex,
                        subtitleStreamIndex: selectedSubtitleStreamIndex
                    )
                ) else {
                    throw JellyfinLibraryError.missingPlaybackURL
                }
                guard preparation.isCurrent(preparationID) else { return }
                let pending = PendingExternalPlayback(request: request, target: target)
                if request.containsSensitiveCredential {
                    pendingExternalPlayback = pending
                    showCredentialHandoffWarning = true
                } else {
                    openExternalPlayback(pending)
                }
            } catch {
                guard preparation.isCurrent(preparationID) else { return }
                presentPreparationError(error, id: preparationID)
            }
        }
    }

    private func prepareSharePlayback() {
        preparation.start { preparationID in
            do {
                guard let request = try await store.externalPlaybackRequest(
                    for: mediaItem,
                    selection: JellyfinPlaybackSelection(
                        audioStreamIndex: selectedAudioStreamIndex,
                        subtitleStreamIndex: selectedSubtitleStreamIndex
                    )
                ) else {
                    throw JellyfinLibraryError.missingPlaybackURL
                }
                guard preparation.isCurrent(preparationID) else { return }
                if request.containsSensitiveCredential {
                    pendingExternalPlayback = nil
                    pendingShareRequest = request
                    showCredentialHandoffWarning = true
                } else {
                    sharePayload = ServiceSharePayload(url: request.url)
                }
            } catch {
                guard preparation.isCurrent(preparationID) else { return }
                presentPreparationError(error, id: preparationID)
            }
        }
    }

    private func openExternalPlayback(_ pending: PendingExternalPlayback) {
        guard let targetURL = pending.target.url(
            endpoint: pending.request.url,
            filename: pending.request.externalFilename,
            subtitleURL: pending.request.externalSubtitleURL
        ) else {
            recordExternalHandoff(accepted: false, pending: pending, reason: "invalidCallbackURL")
            sharePayload = ServiceSharePayload(url: pending.request.url)
            return
        }
        UIApplication.shared.open(targetURL, options: [:]) { accepted in
            recordExternalHandoff(
                accepted: accepted,
                pending: pending,
                reason: accepted ? "accepted" : "applicationRejectedURL"
            )
            if !accepted {
                DispatchQueue.main.async {
                    sharePayload = ServiceSharePayload(url: pending.request.url)
                }
            }
        }
    }

    private func recordExternalHandoff(
        accepted: Bool,
        pending: PendingExternalPlayback,
        reason: String
    ) {
        DiagnosticLogStore.shared.record(
            accepted ? .info : .error,
            categoryKey: "diagnostics.category.media",
            messageKey: accepted
                ? "diagnostics.media.external_handoff_accepted"
                : "diagnostics.media.external_handoff_failed",
            details: [
                "targetApp": pending.target.diagnosticName,
                "extension": pending.request.fileExtensionHint.isEmpty
                    ? "-"
                    : pending.request.fileExtensionHint,
                "mode": pending.request.fileExtensionHint == "m3u8"
                    ? "serverNegotiatedHLS"
                    : "serverNegotiatedMedia",
                "reason": reason
            ]
        )
    }
}

private struct PendingExternalPlayback {
    let request: MediaPlaybackRequest
    let target: ExternalOpenTarget
}

private struct JellyfinDetailHeader: View {
    @ObservedObject var store: JellyfinLibraryStore
    let item: JellyfinMediaEntry
    var isPlaybackPresented = false
    var ambientPalette: MediaAmbientPalette = .fallback
    var onPaletteChange: ((MediaAmbientPalette) -> Void)? = nil
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ObservedObject private var mediaAppearance = MediaAppearancePreferences.shared
    private var livePosterPreview: Bool { mediaAppearance.livePosterPreview }
    private var liveClipPreviewOnWiFi: Bool { mediaAppearance.liveClipPreviewOnWiFi }
    @ObservedObject private var networkPolicy = MediaLiveNetworkPolicy.shared
    @State private var previewSource: MediaLivePreviewSource?
    @StateObject private var logo = JellyfinPosterImageLoader()

    private var prefersVerticalHero: Bool {
        horizontalSizeClass != .regular && item.imageTag != nil && item.kind != .musicAlbum
    }

    private var specPills: [String] {
        var values: [String] = []
        if let video = item.videoDescription, !video.isEmpty { values.append(video) }
        if let audio = item.audioDescription, !audio.isEmpty { values.append(audio) }
        if let container = item.container, !container.isEmpty { values.append(container.uppercased()) }
        if let size = item.mediaSize, size > 0 {
            values.append(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
        }
        values.append("Jellyfin")
        return values
    }

    var body: some View {
        MediaCinemaDetailHero(
            ambientColor: ambientPalette.primaryColor,
            preview: previewSource,
            previewPaused: isPlaybackPresented
        ) {
            JellyfinCyclingBackdrop(
                store: store,
                item: item,
                imageWidth: horizontalSizeClass == .regular ? 2400 : 1280,
                prefersBackdrop: !prefersVerticalHero,
                onImageLoaded: { image in
                    Task.detached(priority: .utility) {
                        let palette = MediaAmbientPalette.extract(from: image)
                        await MainActor.run { onPaletteChange?(palette) }
                    }
                }
            )
        } logo: {
            MediaEditorialImageTitle(title: item.title, originalTitle: item.originalTitle,
                image: logo.image.map { Image(uiImage: $0) })
                .task(id: store.logoURL(for: item, width: 800)) {
                    await logo.load(store.logoURL(for: item, width: 800))
                }
        } content: {
            MediaEditorialSpecStrip(
                rating: item.communityRating,
                yearOrDate: item.premiereDate?.formatted(date: .abbreviated, time: .omitted) ?? item.productionYear.map(String.init),
                duration: item.runTimeTicks.flatMap { $0 > 0 ? "\($0 / 600_000_000) 分钟" : nil },
                genres: item.genres,
                pills: specPills,
                centered: true
            )
        }
        .task(id: "\(item.id)-\(livePosterPreview)-\(liveClipPreviewOnWiFi)-\(networkPolicy.allowsClipPreview)-\(item.runTimeTicks ?? 0)") {
            previewSource = nil
            guard livePosterPreview else { return }
            let allowClip = liveClipPreviewOnWiFi && networkPolicy.allowsClipPreview
            previewSource = await store.livePreviewSource(for: item, allowClip: allowClip)
        }
    }
}

private struct JellyfinMetadataStrip: View {
    let item: JellyfinMediaEntry
    var body: some View {
        MediaDetailFacts(.init(rating: item.communityRating, officialRating: item.officialRating,
            video: item.videoDescription, audio: item.audioDescription,
            date: item.premiereDate?.formatted(date: .abbreviated, time: .omitted) ?? item.productionYear.map(String.init),
            genres: item.genres))
    }
}

private struct JellyfinDetailSection<Content: View>: View {
    let titleKey: LocalizedStringKey
    let content: Content

    init(titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.titleKey = titleKey
        self.content = content()
    }

    var body: some View {
        MediaDetailSection(title: Text(titleKey)) { content }
    }
}

private struct JellyfinPeopleShelf: View {
    @ObservedObject var store: JellyfinLibraryStore
    let people: [JellyfinPersonEntry]

    var body: some View {
        JellyfinDetailSection(titleKey: "jellyfin.people.title") {
            MediaDetailPeopleScroller {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(people) { person in
                        MediaDetailPersonCard(name: person.name,
                            role: person.role.flatMap { $0.isEmpty ? nil : $0 } ?? (person.type ?? "")) {
                            JellyfinPosterImage(url: store.personImageURL(for: person, width: 280), personPortrait: true)
                        }
                    }
                }
            }
        }
    }
}

private struct JellyfinSimilarShelf: View {
    @ObservedObject var store: JellyfinLibraryStore
    let items: [JellyfinMediaEntry]

    var body: some View {
        JellyfinDetailSection(titleKey: "jellyfin.similar.title") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink {
                            JellyfinMediaDetailView(store: store, item: item)
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                JellyfinPosterImage(url: store.imageURL(for: item, width: 360))
                                    .frame(width: 126, height: 186)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                Text(item.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2, reservesSpace: true)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !item.subtitle.isEmpty {
                                    Text(item.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(width: 126, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct JellyfinExternalLinksSection: View {
    let links: [JellyfinExternalLink]

    var body: some View {
        JellyfinDetailSection(titleKey: "jellyfin.links.title") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(links) { link in
                        Link(destination: link.url) {
                            Label(link.name, systemImage: "arrow.up.right.square")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                }
            }
        }
    }
}

private struct JellyfinFileInformation: View {
    let item: JellyfinMediaEntry

    var body: some View {
        let properties = MediaDetailFileProperties(path: item.mediaPath, container: item.container,
            size: item.mediaSize.map(Int64.init), bitrate: item.mediaBitrate.map(Int64.init),
            nameLabel: Text("jellyfin.file.name"), containerLabel: Text("jellyfin.file.container"),
            sizeLabel: Text("jellyfin.file.size"), bitrateLabel: Text("jellyfin.file.bitrate"))
        if properties.hasValues {
            MediaDetailDisclosure(title: Text("jellyfin.file.title"), identifier: "jellyfin.file.information") {
                MediaDetailMetadataRows { properties }
            }
        }
    }

}

#if DEBUG
/// Explicit test source for exercising adaptive handoff without opening a NAS
/// encoder. Both renditions are pre-encoded Apple HLS example playlists.
@MainActor
enum DebugStaticHLSFixture {
    private static let base = "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_adv_example_hevc"

    static func makeRequest(low: Bool = false,
                            source: MediaPlaybackSource = .jellyfin) async -> MediaPlaybackRequest? {
        let upstream = URL(string: "\(base)/\(low ? "v4" : "v9")/prog_index.m3u8")!
        let traceID = String(UUID().uuidString.prefix(8))
        guard let proxyURL = try? await AuthenticatedMediaStreamProxy.shared.register(
            upstreamURL: upstream, filename: "static-hls-fixture.m3u8",
            allowsSelfSignedCertificates: false, playbackTraceID: traceID) else { return nil }
        let tracker = MediaPlaybackTracker(releaseResources: {
            AuthenticatedMediaStreamProxy.shared.unregister(proxyURL)
        }, eventHandler: { _ in })
        let bitrate = low ? 1_300_000 : 8_000_000
        return MediaPlaybackRequest(
            url: proxyURL, title: "Static HLS fixture", source: source,
            contentKind: .video, fileExtensionOverride: "m3u8",
            prefersSubtitlesDisabled: true, timelineOffsetSeconds: 0,
            totalDurationSeconds: 600, estimatedBitrate: bitrate,
            streamBitrateCeiling: bitrate, isPrivateNetworkRoute: false,
            playbackTracker: tracker,
            compatibilityFallbackRequestLoader: low ? nil : { _ in
                await makeRequest(low: true, source: source)
            },
            selectedQualityID: "auto", playbackTraceID: traceID)
    }
}
#endif

private extension View {
    /// The default iPad form sheet shows only a few rows of a long service list.
    @ViewBuilder func nastartLargeSheetOnPad() -> some View {
        if #available(iOS 18.0, *) { presentationSizing(.page) } else { self }
    }
}

private struct VideoSleepTimerBadge: View {
    let openSettings: () -> Void
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        if let badge = sleepTimer.compactBadgeText {
            Button(action: openSettings) {
                HStack(spacing: 4) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.caption.weight(.semibold))
                    Text(badge)
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(AppTheme.accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityLabel(Text("player.sleep_timer"))
            .accessibilityIdentifier("playback.sleepTimerBadge")
        }
    }
}

private struct VideoSleepTimerPanelSection: View {
    let onSelect: () -> Void
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    heading
                    Spacer(minLength: 8)
                    status
                }
                .fixedSize(horizontal: true, vertical: false)

                VStack(alignment: .leading, spacing: 4) {
                    heading.fixedSize(horizontal: false, vertical: true)
                    status.fixedSize(horizontal: false, vertical: true)
                }
            }

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 6) {
                    timerChoices(alignment: .leading, singleLine: false)
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        timerChoices(alignment: .center, singleLine: true)
                    }
                    .fixedSize(horizontal: true, vertical: false)

                    VStack(spacing: 6) {
                        timerChoices(alignment: .leading, singleLine: false)
                    }
                }
            }
        }
    }

    private var heading: some View {
        Text("player.sleep_timer")
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var status: some View {
        if sleepTimer.isActive {
            Text(sleepTimer.statusDescription)
                .font(.caption.monospacedDigit())
                .foregroundStyle(AppTheme.accent)
        }
    }

    @ViewBuilder private func timerChoices(alignment: Alignment, singleLine: Bool) -> some View {
        timerChoice(Text("player.sleep_timer.off"), mode: .off, id: "off", alignment: alignment, singleLine: singleLine)
        timerChoice(Text("player.sleep_timer.after_current"), mode: .afterCurrentItem,
                    id: "afterCurrent", alignment: alignment, singleLine: singleLine)
        ForEach(SleepTimerMode.presetMinutes, id: \.self) { minutes in
            timerChoice(Text(String.localizedStringWithFormat(
                NSLocalizedString("player.sleep_timer.minutes", comment: ""), minutes
            )), mode: .minutes(minutes), id: String(minutes), alignment: alignment, singleLine: singleLine)
        }
    }

    private func timerChoice(_ title: Text, mode: SleepTimerMode, id: String, alignment: Alignment, singleLine: Bool) -> some View {
        let selected = sleepTimer.mode == mode
        return Button {
            sleepTimer.select(mode)
            onSelect()
        } label: {
            HStack(spacing: 8) {
                Group {
                    if singleLine {
                        title.lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    } else {
                        title.fixedSize(horizontal: false, vertical: true)
                    }
                }
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: singleLine ? nil : .infinity, minHeight: 44, alignment: alignment)
            .background(selected ? AppTheme.accent : Color.white.opacity(0.1),
                        in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("playback.sleepTimer." + id)
    }
}
