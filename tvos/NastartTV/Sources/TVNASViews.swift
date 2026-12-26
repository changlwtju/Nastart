import SwiftUI
import AVKit
import Network
import NetworkMedia
import KSPlayer
import CryptoKit
import Combine
import CoreImage.CIFilterBuiltins

struct TVHomeView: View {
    @EnvironmentObject private var state: TVAppState
    @EnvironmentObject private var serviceSync: TVCloudSyncStore
    @State private var dashboard: TVDSMDashboardCoordinator
    @State private var dashboardAccount: TVNASAccount?
    @State private var activeTab: TVRootTab
    private let initialTab: TVRootTab
    private let offlineLaunchpad: TVLaunchpadOfflineData?

    init(initialTab: TVRootTab = .launchpad, offlineDashboard: TVDSMDashboardCoordinator? = nil,
         offlineLaunchpad: TVLaunchpadOfflineData? = nil) {
        self.initialTab = initialTab
        self.offlineLaunchpad = offlineLaunchpad
        _dashboard = State(initialValue: offlineDashboard ?? TVDSMDashboardCoordinator())
        _activeTab = State(initialValue: initialTab)
    }

    private var currentClient: TVDSMClient? {
        guard offlineLaunchpad != nil || dashboardAccount == state.nasAccount else { return nil }
        return state.nasAccount.map { TVDSMClient(account: $0) }
    }

    var body: some View {
        TVRootNavigationShell(initialTab: initialTab, onSelect: { activeTab = $0 }) { tab in page(tab) }
            .task(id: state.nasAccount) {
                guard offlineLaunchpad == nil else { return }
                if dashboardAccount != state.nasAccount {
                    dashboard.cancelAll()
                    dashboard = TVDSMDashboardCoordinator()
                    dashboardAccount = state.nasAccount
                }
                refreshConnection()
            }
            .onDisappear { dashboard.cancelAll() }
    }

    @ViewBuilder private func page(_ tab: TVRootTab) -> some View {
        switch tab {
        case .launchpad:
            TVNASOverview(client: currentClient, dashboard: dashboard, refreshConnection: refreshConnection,
                          isActive: activeTab == .launchpad, offline: offlineLaunchpad)
        case .devices:
            if let account = state.nasAccount {
                TVDevicesView(client: TVDSMClient(account: account), dashboard: currentClient == nil ? nil : dashboard,
                              refreshConnection: refreshConnection, loadsNetworkInfo: offlineLaunchpad == nil)
            }
            else { TVConnectDeviceView() }
        case .tasks:
            TVTasksView(services: dashboard.discoveryAccount == state.nasAccount ? dashboard.discovery.services : [])
        case .mine: TVSettingsView(dashboard: dashboard)
        }
    }

    private func refreshConnection() {
        guard offlineLaunchpad == nil, let client = currentClient else { return }
        dashboard.startFullRefresh(client: client, expectedAccount: client.account, errorMapper: nasError) {
            serviceSync.migrateLegacyVisibility(using: $0)
        }
    }
}

struct TVJellyfinEntry: View {
    var canGoBack = true
    var initialServer: URL?
    @EnvironmentObject private var state: TVAppState
    @State private var connect = false
    @State private var reconnectDismissal = 0
    @FocusState private var connectFocused: Bool
    var body: some View {
        Group {
            if let account = state.account,
               initialServer.map({ MediaServiceEndpoint.matches($0, account.server) }) ?? true {
                TVLibraryView(client: TVJellyfinClient(account: account, deviceID: state.deviceID),
                              canGoBack: canGoBack,
                              reconnect: { connect = true }, reconnectDismissal: reconnectDismissal)
                    .id(state.jellyfinSessionRevision)
            } else {
                VStack(spacing: 30) {
                    Image(systemName: "play.rectangle.fill").font(.system(size: 90)).foregroundStyle(TVTheme.accent)
                    Text("Jellyfin 媒体库").font(TVType.title)
                    Text("连接 Jellyfin，浏览电影、剧集和音乐。DSM 与 Jellyfin 可以同时保持登录。")
                        .foregroundStyle(TVTheme.note).multilineTextAlignment(.center)
                    Button("连接 Jellyfin") { connect = true }.focused($connectFocused).accessibilityIdentifier("tv.connect.jellyfin")
                }.padding(90).frame(maxWidth: .infinity, maxHeight: .infinity).background(TVTheme.background)
            }
        }.tvNavigationBack(enabled: canGoBack).fullScreenCover(isPresented: $connect, onDismiss: {
            reconnectDismissal += 1
            connectFocused = true
        }) {
            TVLoginView(initialKind: "Jellyfin", initialServer: initialServer ?? state.account?.server,
                        initialUser: state.account?.userName ?? "", allowsDismiss: true)
        }
    }
}

struct TVSettingsView: View {
    private enum SettingsFocus: Hashable {
        case destination(NastartSettingsDestination)
        case connections
        case storage
    }

    let dashboard: TVDSMDashboardCoordinator
    @FocusState private var settingsFocus: SettingsFocus?
    @State private var rememberedSettingsFocus: SettingsFocus?
    @Namespace private var mediaFocusScope

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                Text("我的").tvPageTitle()
                TVFeatureSection(title: "影音与显示") {
                    TVRootFeatureGroup {
                        settingsLink(.player)
                            .prefersDefaultFocus(rememberedSettingsFocus == nil || rememberedSettingsFocus == .destination(.player),
                                                 in: mediaFocusScope)
                        settingsLink(.appearance)
                    }
                    .focusSection()
                    .focusScope(mediaFocusScope)
                }

                TVFeatureSection(title: "连接与同步") {
                    TVRootFeatureGroup {
                        NavigationLink { TVConnectionsView() } label: {
                            TVFeatureTile(title: "连接管理", subtitle: "NAS 与影音服务授权", symbol: "externaldrive.badge.person.crop")
                        }
                        .focused($settingsFocus, equals: .connections)
                        .accessibilityIdentifier("tv.settings.connections")
                        NavigationLink { TVStorageEntry() } label: {
                            TVFeatureTile(title: "存储与媒体", subtitle: "浏览文件 · 已添加的媒体库", symbol: "externaldrive.badge.wifi")
                        }
                        .focused($settingsFocus, equals: .storage)
                        .accessibilityIdentifier("tv.settings.storage")
                        settingsLink(.icloud)
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "账户与支持") {
                    TVRootFeatureGroup {
                        settingsLink(.plus)
                        settingsLink(.privacy)
                        settingsLink(.help)
                    }
                    .focusSection()
                }
            }.tvPageInsets()
        }.tvContinuousInformationPage()
        .defaultFocus($settingsFocus, rememberedSettingsFocus ?? .destination(.player), priority: .userInitiated)
        .onChange(of: settingsFocus) { focus in
            if let focus { rememberedSettingsFocus = focus }
        }
        .onAppear {
            if let rememberedSettingsFocus { settingsFocus = rememberedSettingsFocus }
        }
    }

    private func settingsLink(_ destination: NastartSettingsDestination) -> some View {
        NavigationLink { settingsDestination(destination) } label: {
            TVFeatureTile(title: destination.title, subtitle: destination.televisionSubtitle, symbol: destination.symbol)
        }
        .focused($settingsFocus, equals: .destination(destination))
        .accessibilityIdentifier("tv.settings." + destination.rawValue)
    }

    @ViewBuilder private func settingsDestination(_ destination: NastartSettingsDestination) -> some View {
        switch destination {
        case .plus: TVPlusView()
        case .appearance: TVAppearanceSettings(dashboard: dashboard)
        case .player: TVPlayerSettingsView()
        case .icloud: TVCloudSyncStatusView()
        case .privacy: TVPrivacySecurity()
        case .help: TVHelpView()
        }
    }
}

struct TVCloudSyncStatusView: View {
    @EnvironmentObject private var store: TVCloudSyncStore
    @FocusState private var scopeFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                Text("sync.title", tableName: "P1").font(TVType.title).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 12) {
                    Text(store.hasCloudDatabase ? "sync.configured" : "sync.local_status", tableName: "P1")
                        .font(TVType.section)
                    if store.hasPendingChanges {
                        Text("sync.pending", tableName: "P1").font(TVType.body)
                    }
                    Text("sync.credentials", tableName: "P1")
                        .font(TVType.caption).foregroundStyle(TVTheme.note)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
                .tvCardSurface(neutralBorder: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("settings.sync.services")

                scopeRows(detailed: false)

                NavigationLink {
                    ScrollView {
                        VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                            Text("sync.scope", tableName: "P1").font(TVType.title).accessibilityAddTraits(.isHeader)
                            scopeRows(detailed: true)
                                .focusable()
                                .accessibilityElement(children: .contain)
                        }.tvPageInsets()
                    }
                    .tvPageTheme(continuousCanvas: true)
                    .tvNavigationBack()
                } label: {
                    TVSettingsNavRow(
                        title: String(localized: "sync.scope.open", table: "P1"),
                        value: "同步与本机说明",
                        symbol: "icloud"
                    )
                }
                .buttonStyle(TVTileStyle(scalesOnFocus: false))
                .focused($scopeFocused)
                .accessibilityIdentifier("tv.sync.scope.open")
                .focusSection()
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .defaultFocus($scopeFocused, true, priority: .userInitiated)
    }

    private func scopeRows(detailed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            scopeRow("sync.scope.synced",
                     detail: detailed ? "sync.scope.synced.full" : "sync.scope.synced.short")
            Divider()
            scopeRow("sync.scope.local",
                     detail: detailed ? "sync.scope.local.full" : "sync.scope.local.short")
            Divider()
            scopeRow("sync.scope.server", detail: "sync.scope.server.detail")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .tvCardSurface(neutralBorder: true)
    }

    private func scopeRow(_ title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title, tableName: "P1").font(TVType.body.weight(.medium))
            Text(detail, tableName: "P1").font(TVType.caption).foregroundStyle(TVTheme.note)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
struct TVConnectionsView: View {
    private enum ConnectionFocus: Hashable {
        case nasConnect, nasDisconnect, jfConnect, jfDisconnect, storage, emby, plex, navidrome
    }

    @EnvironmentObject private var state: TVAppState
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: ConnectionFocus?
    @State private var rememberedFocus: ConnectionFocus?
    @State private var connect = false
    @State private var kind = "DSM"
    @State private var confirmNAS = false
    @State private var confirmJF = false
    @State private var error: String?
    @State private var savedServerCounts: [MediaServiceProduct: Int] = [:]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "连接管理", subtitle: "管理此电视的设备与媒体访问")
                    .accessibilityIdentifier("tv.connections.back")
                TVFixedFeatureGrid(columns: 2) {
                    TVConnectionPanel(summary: TVSavedConnectionSummary(kind: .nas, server: state.nasAccount?.server)) {
                        Button { kind = "DSM"; connect = true } label: {
                            Label(state.nasAccount == nil ? "连接 NAS" : "更换连接", systemImage: "link")
                        }
                        .focused($focused, equals: .nasConnect)
                        .accessibilityIdentifier("tv.connections.add")
                        if state.nasAccount != nil {
                            Button("断开连接", systemImage: "link.badge.minus", role: .destructive) { confirmNAS = true }
                                .focused($focused, equals: .nasDisconnect)
                                .accessibilityIdentifier("tv.connections.manage-nas")
                        }
                    }
                    TVConnectionPanel(summary: TVSavedConnectionSummary(kind: .jellyfin, server: state.account?.server)) {
                        Button { kind = "Jellyfin"; connect = true } label: {
                            Label(state.account == nil ? "连接 Jellyfin" : "更换授权", systemImage: "link")
                        }
                        .focused($focused, equals: .jfConnect)
                        .accessibilityIdentifier("tv.connections.connect-jf")
                        if state.account != nil {
                            Button("移除授权", systemImage: "key.slash", role: .destructive) { confirmJF = true }
                                .focused($focused, equals: .jfDisconnect)
                                .accessibilityIdentifier("tv.connections.manage-jf")
                        }
                    }
                }
                .focusSection()
                TVFeatureSection(title: "网络存储") {
                    VStack(spacing: 12) {
                        NavigationLink { TVStorageEntry() } label: {
                            TVSettingsNavRow(
                                title: "存储与媒体",
                                value: "WebDAV / FTP / SMB / SFTP 与海报墙",
                                symbol: "externaldrive.badge.wifi"
                            )
                        }
                        .focused($focused, equals: .storage)
                        .accessibilityIdentifier("tv.connections.storage")
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focusSection()
                }
                TVFeatureSection(title: "其他影音服务器") {
                    VStack(spacing: 12) {
                        NavigationLink { TVEmbyEntry() } label: {
                            TVSettingsNavRow(
                                title: "Emby",
                                value: serverSubtitle(.emby, fallback: "密码或 API Key 授权"),
                                symbol: "play.tv"
                            )
                        }
                        .focused($focused, equals: .emby)
                        .accessibilityIdentifier("tv.connections.emby")
                        NavigationLink { TVPlexEntry() } label: {
                            TVSettingsNavRow(
                                title: "Plex",
                                value: serverSubtitle(.plex, fallback: "PIN 码或服务器令牌授权"),
                                symbol: "play.circle"
                            )
                        }
                        .focused($focused, equals: .plex)
                        .accessibilityIdentifier("tv.connections.plex")
                        NavigationLink { TVNavidromeEntry() } label: {
                            TVSettingsNavRow(
                                title: "Navidrome / Subsonic",
                                value: serverSubtitle(.navidrome, fallback: "连接独立音乐库"),
                                symbol: "music.note.list"
                            )
                        }
                        .focused($focused, equals: .navidrome)
                        .accessibilityIdentifier("tv.connections.navidrome")
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focusSection()
                }
                Text("NAS、影音服务与网络存储分别保存连接。DSM 未登录时，仍可使用已添加的 WebDAV / FTP / SMB / SFTP 媒体库和独立影音授权。")
                    .font(TVType.caption).foregroundStyle(TVTheme.note)
                if let error { Text(error).font(TVType.caption).foregroundStyle(.red) }
            }.tvPageInsets()
        }.tvPageTheme(continuousCanvas: true).onExitCommand { dismiss() }
        .defaultFocus($focused, rememberedFocus ?? .nasConnect)
        .onChange(of: focused) { value in
            if let value { rememberedFocus = value }
        }
        .onAppear {
            savedServerCounts = [
                .emby: TVAccountVault.savedEmbyEndpoints().count,
                .plex: TVAccountVault.savedPlexEndpoints().count,
                .navidrome: TVAccountVault.savedSubsonicEndpoints().count,
            ]
            if let rememberedFocus { focused = rememberedFocus }
        }
        .fullScreenCover(isPresented: $connect, onDismiss: {
            focused = kind == "DSM" ? .nasConnect : .jfConnect
        }) { TVLoginView(initialKind: kind, allowsDismiss: true) }
        .tvDisconnectConfirmation(.connectionNAS, isPresented: $confirmNAS) {
            self.error = nil; Task { do { try await state.signOutNAS() } catch { self.error = error.localizedDescription } }
        }
        .tvDisconnectConfirmation(.jellyfin, isPresented: $confirmJF) {
            self.error = nil; do { try state.signOut() } catch { self.error = error.localizedDescription }
        }
    }

    private func serverSubtitle(_ product: MediaServiceProduct, fallback: String) -> String {
        let count = savedServerCounts[product, default: 0]
        return count > 0 ? "\(count) 项已保存授权" : fallback
    }
}

/// The connection page uses the same native confirmation UI for NAS and Jellyfin.
/// Actions remain at the call site; this component never reads accounts or performs logout.
private enum TVDisconnectKind: String, CaseIterable, Identifiable {
    case connectionNAS, jellyfin
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .connectionNAS: "断开此电视的 NAS 连接？影音授权将保留。"
        case .jellyfin: "移除此电视上的影音授权？NAS 连接保持不变。"
        }
    }
    var actionTitle: LocalizedStringKey {
        switch self {
        case .connectionNAS: "断开 DSM 连接"
        case .jellyfin: "移除影音授权"
        }
    }
}

private struct TVDisconnectConfirmation: ViewModifier {
    let kind: TVDisconnectKind
    @Binding var isPresented: Bool
    let confirmed: () -> Void
    func body(content: Content) -> some View {
        content.confirmationDialog(kind.title, isPresented: $isPresented) {
            Button(kind.actionTitle, role: .destructive, action: confirmed)
                .accessibilityIdentifier("tv.disconnect.confirm." + kind.rawValue)
            Button("取消", role: .cancel) {}
                .accessibilityIdentifier("tv.disconnect.cancel." + kind.rawValue)
        }
    }
}

private extension View {
    func tvDisconnectConfirmation(_ kind: TVDisconnectKind, isPresented: Binding<Bool>,
                                  confirmed: @escaping () -> Void) -> some View {
        modifier(TVDisconnectConfirmation(kind: kind, isPresented: isPresented, confirmed: confirmed))
    }
}

struct TVAppearanceSettings: View {
    private enum RowFocus: Hashable {
        case displayMode, posterDensity, theme, launchpadCards, serviceVisibility, livePosterPreview, liveClipPreview, debugPlus
    }

    var dashboard: TVDSMDashboardCoordinator? = nil

    @AppStorage("appearance.themeMode") private var themeMode = "system"
    @AppStorage("tv.library.posterDensity") private var posterDensity = 4
    @AppStorage("tv.show.service.details") private var showDetails = false
    @AppStorage("appearance.compactMetrics") private var compactMetrics = true
    @AppStorage("appearance.showServiceStatus") private var showServiceStatus = true
    @AppStorage("appearance.card.showSubtitle") private var showCardSubtitle = false
    @AppStorage("appearance.livePosterPreview") private var livePosterPreview = true
    @AppStorage("appearance.liveClipPreviewOnWiFi") private var liveClipPreviewOnWiFi = true
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif

    @FocusState private var focusedRow: RowFocus?
    @State private var rememberedRow: RowFocus?

    private var hasPlus: Bool {
        #if DEBUG
        debugPlusOverride
        #else
        false
        #endif
    }

    private var displayModeTitle: String {
        switch themeMode {
        case "light": return "浅色"
        case "dark": return "深色"
        default: return "跟随系统"
        }
    }

    private var posterDensityTitle: String {
        TVPosterDensity(rawValue: posterDensity)?.title ?? "标准"
    }

    private var selectedThemeTitle: String {
        let effectiveRaw = TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: hasPlus)
        return (TVLaunchpadTheme(rawValue: effectiveRaw) ?? .cleanGrid).title
    }

    private var enabledCardOptionsSummary: String {
        let count = [compactMetrics, showServiceStatus, showCardSubtitle, showDetails].filter { $0 }.count
        return "已开启 \(count)/4 项"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "外观与启动台", subtitle: "显示、主题与启动台偏好")

                TVFeatureSection(title: "显示") {
                    VStack(spacing: 12) {
                        NavigationLink { TVDisplayModeSettingsView() } label: {
                            TVSettingsNavRow(
                                title: "显示模式",
                                value: displayModeTitle,
                                symbol: "circle.lefthalf.filled"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .displayMode)
                        .accessibilityIdentifier("tv.appearance.nav.displayMode")

                        NavigationLink { TVPosterDensitySettingsView() } label: {
                            TVSettingsNavRow(
                                title: "海报大小",
                                value: posterDensityTitle,
                                symbol: "rectangle.grid.2x2"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .posterDensity)
                        .accessibilityIdentifier("tv.appearance.nav.posterDensity")
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "启动台") {
                    VStack(spacing: 12) {
                        NavigationLink { TVThemeGalleryView() } label: {
                            TVSettingsNavRow(
                                title: "App 主题",
                                value: selectedThemeTitle,
                                symbol: "paintbrush"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .theme)
                        .accessibilityIdentifier("tv.appearance.nav.theme")

                        NavigationLink { TVLaunchpadCardsSettingsView() } label: {
                            TVSettingsNavRow(
                                title: "启动台卡片",
                                value: enabledCardOptionsSummary,
                                symbol: "square.grid.2x2"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .launchpadCards)
                        .accessibilityIdentifier("tv.appearance.nav.launchpadCards")

                        if let dashboard {
                            NavigationLink { TVServiceVisibilityView(dashboard: dashboard) } label: {
                                TVSettingsNavRow(
                                    title: "服务入口显隐",
                                    value: "管理影音入口",
                                    symbol: "slider.horizontal.3"
                                )
                            }
                            .buttonStyle(TVTileStyle(scalesOnFocus: false))
                            .focused($focusedRow, equals: .serviceVisibility)
                            .accessibilityIdentifier("tv.services.manageVisibility")
                        }
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "动态预览") {
                    VStack(spacing: 12) {
                        TVSettingsToggleRow(
                            title: "实况动态海报与预告预览",
                            subtitle: "焦点停留时自动播放动态海报与预告片",
                            symbol: "play.rectangle.on.rectangle",
                            isOn: $livePosterPreview,
                            identifier: "tv.appearance.livePosterPreview"
                        )
                        .focused($focusedRow, equals: .livePosterPreview)

                        if livePosterPreview {
                            TVSettingsToggleRow(
                                title: "无预告时用正片 12 秒精选片段",
                                subtitle: "无可用预告片时，焦点停留自动预览正片片段",
                                symbol: "film",
                                isOn: $liveClipPreviewOnWiFi,
                                identifier: "tv.appearance.liveClipPreviewOnWiFi"
                            )
                            .focused($focusedRow, equals: .liveClipPreview)
                        }
                    }
                    .focusSection()
                }

                #if DEBUG
                TVFeatureSection(title: "调试") {
                    Button {
                        debugPlusOverride.toggle()
                    } label: {
                        HStack(spacing: 18) {
                            TVIconBadge(symbol: "wrench.and.screwdriver", emphasized: false)
                            Text("模拟 Nastart Plus 权益")
                                .font(TVType.body)
                                .foregroundStyle(TVTheme.note)
                            Spacer(minLength: 16)
                            Text(debugPlusOverride ? "已开启" : "已关闭")
                                .tvStatusCapsule(emphasized: debugPlusOverride)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focused($focusedRow, equals: .debugPlus)
                    .focusSection()
                    .accessibilityIdentifier("tv.appearance.debugPlusToggle")
                }
                #endif
            }.tvPageInsets()
        }
        .tvContinuousInformationPage()
        .tvNavigationBack()
        .defaultFocus($focusedRow, rememberedRow ?? .displayMode, priority: .userInitiated)
        .onChange(of: focusedRow) { value in
            if let value { rememberedRow = value }
        }
        .onAppear {
            if let rememberedRow { focusedRow = rememberedRow }
        }
    }
}

private struct TVDisplayModeSettingsView: View {
    @AppStorage("appearance.themeMode") private var themeMode = "system"
    @FocusState private var focusedMode: String?

    private let options: [(value: String, title: String, subtitle: String, symbol: String)] = [
        ("system", "跟随系统", "随 Apple TV 系统外观自动切换", "circle.lefthalf.filled"),
        ("light", "浅色", "始终保持明亮浅色界面", "sun.max"),
        ("dark", "深色", "始终保持深色影院界面", "moon.stars")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "显示模式", subtitle: "浅色、深色或跟随系统")

                TVFeatureSection(title: "外观模式") {
                    VStack(spacing: 12) {
                        ForEach(options, id: \.value) { item in
                            TVOptionCard(
                                title: item.title,
                                subtitle: item.subtitle,
                                symbol: item.symbol,
                                selected: themeMode == item.value,
                                identifier: "tv.appearance.mode." + item.value
                            ) {
                                themeMode = item.value
                            }
                            .focused($focusedMode, equals: item.value)
                        }
                    }
                    .focusSection()
                }
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .defaultFocus($focusedMode, themeMode, priority: .userInitiated)
    }
}

private struct TVPosterDensitySettingsView: View {
    @AppStorage("tv.library.posterDensity") private var posterDensity = 4
    @FocusState private var focusedDensity: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "海报大小", subtitle: "调整媒体库每行展示的海报密度")

                TVFeatureSection(title: "每行海报尺寸") {
                    HStack(spacing: TVLayout.gap) {
                        ForEach(TVPosterDensity.allCases) { option in
                            TVOptionCard(
                                title: option.title,
                                symbol: "rectangle.grid.2x2",
                                selected: posterDensity == option.rawValue,
                                identifier: "tv.appearance.posters." + String(option.rawValue)
                            ) {
                                posterDensity = option.rawValue
                            }
                            .focused($focusedDensity, equals: option.rawValue)
                        }
                    }
                    .focusSection()
                }
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .defaultFocus($focusedDensity, posterDensity, priority: .userInitiated)
    }
}

private struct TVThemeGalleryView: View {
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif

    @FocusState private var focusedTheme: TVLaunchpadTheme?
    @State private var showPlusRequiredAlert = false
    @State private var pendingUnlockTheme: TVLaunchpadTheme?

    private var hasPlus: Bool {
        #if DEBUG
        debugPlusOverride
        #else
        false
        #endif
    }

    private var selectedTheme: String {
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: hasPlus)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "App 主题", subtitle: "选中主题卡片确认后立即生效")

                TVFeatureSection(title: "主题画廊") {
                    TVFixedFeatureGrid(columns: 3) {
                        ForEach(TVLaunchpadTheme.allCases) { option in
                            let isSelected = selectedTheme == option.rawValue
                            let isLocked = option.requiresPlus && !hasPlus
                            Button { selectTheme(option) } label: {
                                HStack(spacing: 18) {
                                    TVThemePreviewSwatch(theme: option)
                                    VStack(alignment: .leading, spacing: TVLayout.labelGap) {
                                        HStack(spacing: 8) {
                                            Text(option.title).font(TVType.rowTitle)
                                            if isSelected {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(TVTheme.accent)
                                            } else if isLocked {
                                                Label("Plus", systemImage: "lock.fill")
                                                    .tvStatusCapsule(.badge)
                                            }
                                        }
                                        Text(option.summary)
                                            .font(TVType.caption)
                                            .foregroundStyle(TVTheme.note)
                                            .lineLimit(2)
                                    }
                                    Spacer(minLength: 4)
                                }
                                .padding(TVLayout.cardInset)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .frame(minHeight: TVLayout.cardHeight + 12)
                            }
                            .buttonStyle(TVTileStyle())
                            .focused($focusedTheme, equals: option)
                            .accessibilityIdentifier("tv.theme." + option.rawValue)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                    .focusSection()
                }

                Text("主题应用于启动台、设备、事项、我的及其内容页面；播放画面和系统键盘保持原本显示。")
                    .font(TVType.caption)
                    .foregroundStyle(TVTheme.note)
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .defaultFocus($focusedTheme, TVLaunchpadTheme(rawValue: selectedTheme) ?? .cleanGrid, priority: .userInitiated)
        .alert("需要 Nastart Plus", isPresented: $showPlusRequiredAlert) {
            #if DEBUG
            if let pending = pendingUnlockTheme {
                Button("开启调试 Plus 并切换为「\(pending.title)」") {
                    debugPlusOverride = true
                    theme = pending.rawValue
                    pendingUnlockTheme = nil
                }
            }
            #endif
            Button("取消", role: .cancel) {
                pendingUnlockTheme = nil
            }
        } message: {
            Text("「流光」为 Nastart Plus 高级主题；「清流」与「栈列」可免费使用。Debug 版本可一键开启调试 Plus 立即体验流光效果。")
        }
    }

    private func selectTheme(_ option: TVLaunchpadTheme) {
        if option.requiresPlus && !hasPlus {
            pendingUnlockTheme = option
            showPlusRequiredAlert = true
        } else {
            theme = option.rawValue
        }
    }
}

private struct TVLaunchpadCardsSettingsView: View {
    private enum CardFocus: Hashable {
        case compactMetrics, showServiceStatus, showCardSubtitle, showDetails
    }

    @AppStorage("appearance.compactMetrics") private var compactMetrics = true
    @AppStorage("appearance.showServiceStatus") private var showServiceStatus = true
    @AppStorage("appearance.card.showSubtitle") private var showCardSubtitle = false
    @AppStorage("tv.show.service.details") private var showDetails = false
    @FocusState private var focusedCard: CardFocus?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "启动台卡片", subtitle: "控制服务卡片展示的信息密度")

                TVFeatureSection(title: "卡片内容") {
                    VStack(spacing: 12) {
                        TVSettingsToggleRow(
                            title: "紧凑指标",
                            subtitle: "在启动台卡片底部显示精简运行指标",
                            symbol: "gauge.with.dots.needle.33percent",
                            isOn: $compactMetrics,
                            identifier: "tv.appearance.compactMetrics"
                        )
                        .focused($focusedCard, equals: .compactMetrics)

                        TVSettingsToggleRow(
                            title: "显示服务状态",
                            subtitle: "显示在线、离线与连接状态徽章",
                            symbol: "dot.radiowaves.left.and.right",
                            isOn: $showServiceStatus,
                            identifier: "tv.appearance.showServiceStatus"
                        )
                        .focused($focusedCard, equals: .showServiceStatus)

                        TVSettingsToggleRow(
                            title: "显示卡片副标题",
                            subtitle: "在标题下方展示服务简介或状态说明",
                            symbol: "text.alignleft",
                            isOn: $showCardSubtitle,
                            identifier: "tv.appearance.showCardSubtitle"
                        )
                        .focused($focusedCard, equals: .showCardSubtitle)

                        TVSettingsToggleRow(
                            title: "显示服务镜像与详细信息",
                            subtitle: "在服务卡片内展示镜像名与附加部署参数",
                            symbol: "shippingbox",
                            isOn: $showDetails
                        )
                        .focused($focusedCard, equals: .showDetails)
                    }
                    .focusSection()
                }
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .defaultFocus($focusedCard, .compactMetrics, priority: .userInitiated)
    }
}

struct TVHelpView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedTopic: String?
    @State private var rememberedTopic: String?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "帮助与关于", subtitle: "了解 Nastart，让电视使用更顺手")
                TVFeatureSection(title: "使用指南") {
                    VStack(spacing: 12) {
                        ForEach(NastartHelpTopic.available) { topic in
                            NavigationLink { TVHelpTopicView(topic: topic) } label: {
                                TVSettingsNavRow(title: topic.title, value: topic.subtitle, symbol: topic.symbol)
                            }
                            .focused($focusedTopic, equals: topic.id)
                            .accessibilityIdentifier("tv.help." + topic.rawValue)
                        }
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focusSection()
                }
                HStack(spacing: 24) {
                    TVIconBadge(symbol: "externaldrive.fill")
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Nastart · Apple TV").font(TVType.section)
                        Text("版本 " + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"))
                            .font(TVType.caption).foregroundStyle(TVTheme.note)
                        Text("设备、文件与影音，一处掌握。").font(TVType.body).foregroundStyle(TVTheme.note)
                    }
                }.padding(30).frame(maxWidth: .infinity, alignment: .leading)
                    .tvCardSurface(radius: TVLayout.radius)
            }.tvPageInsets()
        }.tvPageTheme(continuousCanvas: true).onExitCommand { dismiss() }
        .defaultFocus($focusedTopic, rememberedTopic ?? NastartHelpTopic.available.first?.id, priority: .userInitiated)
        .onChange(of: focusedTopic) { value in
            if let value { rememberedTopic = value }
        }
        .onAppear {
            if let rememberedTopic { focusedTopic = rememberedTopic }
        }
    }
}
private struct TVHelpTopicView: View {
    let topic: NastartHelpTopic
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: topic.title, subtitle: topic.subtitle)
                ForEach(topic.sections) { section in
                    NastartHelpSectionBody(section: section)
                        .focusable().tvMediaGroup(card: true, inset: 30)
                }
            }.tvPageInsets()
        }.tvPageTheme(continuousCanvas: true).onExitCommand { dismiss() }
    }
}
struct TVConnectDeviceView: View {
    var body: some View { TVDevicesView(client: nil) }
}

/// Display-only snapshot. A saved configuration does not establish reachability.
private struct TVSavedConnectionSummary {
    enum Kind { case nas, jellyfin }
    let kind: Kind
    let server: URL?
    var title: String { kind == .nas ? "NAS 设备" : "Jellyfin" }
    var symbol: String { kind == .nas ? "externaldrive.fill" : "play.rectangle.fill" }
    var status: String {
        guard server != nil else { return "未连接" }
        return kind == .nas ? "已保存登录配置" : "已保存授权"
    }
    var detail: String {
        if let server { return tvDisplayAddress(server) }
        return kind == .nas
            ? "连接 Synology DSM，查看设备资源、文件和服务。"
            : "独立连接媒体服务，浏览海报墙并同步观看进度。"
    }
}

/// The same connection card and page surface are used in saved and empty states.
private struct TVConnectionPanel<Actions: View>: View {
    let summary: TVSavedConnectionSummary
    @ViewBuilder let actions: Actions
    var body: some View {
        VStack(alignment: .leading, spacing: TVLayout.sectionHeadingGap) {
            HStack(spacing: TVLayout.gap) {
                TVIconBadge(symbol: summary.symbol)
                VStack(alignment: .leading, spacing: 8) {
                    Text(summary.title).font(TVType.rowTitle)
                    Text(summary.status).font(TVType.caption).foregroundStyle(TVTheme.note)
                }
                Spacer(minLength: 0)
            }
            Text(summary.detail).font(TVType.caption).foregroundStyle(TVTheme.note)
                .lineLimit(2).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: 54, alignment: .topLeading)
            HStack(spacing: TVLayout.actionGap) { actions }
                .buttonStyle(MediaTVToolbarStyle(accent: TVTheme.accent, minimumWidth: 210))
        }.frame(maxWidth: .infinity, alignment: .leading).tvMediaGroup(card: true, inset: TVLayout.cardInset)
    }
}

#if DEBUG
/// Exercises the production native dialogs with local synthetic results, never TVAppState.
struct TVDisconnectConfirmationsOfflineScene: View {
    let configuration: OfflineUIConfiguration
    @State private var presented: TVDisconnectKind?
    @State private var feedback: String? = "旧错误（合成）"
    @State private var attempts = 0
    @State private var lastKind = "none"
    @State private var clearedAtStart = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("断开确认 · 离线合成动作").font(TVType.title)
            Text("仅测试正式确认框，未连接或移除任何服务器。")
                .font(TVType.caption).foregroundStyle(TVTheme.note)
            ForEach(TVDisconnectKind.allCases) { kind in
                Button(kind.actionTitle) { presented = kind }
                    .accessibilityIdentifier("offline.disconnect.open." + kind.rawValue)
                    .tvDisconnectConfirmation(kind, isPresented: Binding(
                        get: { presented == kind },
                        set: { if !$0 && presented == kind { presented = nil } }
                    )) {
                        feedback = nil
                        clearedAtStart = feedback == nil
                        attempts += 1
                        lastKind = kind.rawValue
                        feedback = "本次失败（合成）"
                    }
            }
            if let feedback {
                Text(feedback).font(TVType.caption).foregroundStyle(.red)
                    .accessibilityIdentifier("offline.disconnect.feedback")
            }
            Text("attempts=\(attempts) · kind=\(lastKind) · cleared=\(clearedAtStart ? "true" : "false")")
                .font(TVType.caption).accessibilityIdentifier("offline.disconnect.result")
            Button("恢复合成旧错误") { feedback = "旧错误（合成）"; clearedAtStart = false }
                .accessibilityIdentifier("offline.disconnect.reset")
        }
        .padding(64).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .tvPageTheme(continuousCanvas: true)
        .preferredColorScheme(configuration.appearance == .dark ? .dark : .light)
        .dynamicTypeSize(configuration.textSize == .large ? .accessibility2 : .large)
        .font(TVType.body).tint(AppTheme.accent)
    }
}

/// Uses the real connection cards, without TVAppState, accounts or clients.
struct TVAccountConnectionsOfflineScene: View {
    let configuration: OfflineUIConfiguration
    @State private var hasNAS = true
    @State private var hasJellyfin = false
    @State private var feedback: String?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "连接管理", subtitle: "离线界面测试 · 合成配置")
                TVFixedFeatureGrid(columns: 2) {
                    TVConnectionPanel(summary: TVSavedConnectionSummary(kind: .nas,
                        server: hasNAS ? URL(string: "https://fixture:fixture-only@nas.invalid:5001/dsm?token=fixture-only#fixture") : nil)) {
                        Button("切换合成 NAS 配置") { hasNAS.toggle(); changed() }
                            .accessibilityIdentifier("offline.accounts.nas")
                    }
                    TVConnectionPanel(summary: TVSavedConnectionSummary(kind: .jellyfin,
                        server: hasJellyfin ? URL(string: "https://fixture:fixture-only@media.invalid:8920/jellyfin?api_key=fixture-only#fixture") : nil)) {
                        Button("切换合成影音授权") { hasJellyfin.toggle(); changed() }
                            .accessibilityIdentifier("offline.accounts.jellyfin")
                    }
                }
                if let feedback { Text(feedback).font(TVType.caption).foregroundStyle(TVTheme.note) }
            }.tvPageInsets()
        }.tvPageTheme(continuousCanvas: true)
            .preferredColorScheme(configuration.appearance == .dark ? .dark : .light)
            .dynamicTypeSize(configuration.textSize == .large ? .accessibility2 : .large)
            .font(TVType.body).tint(AppTheme.accent)
    }
    private func changed() { feedback = "离线预览：仅切换合成配置，未连接、授权或移除任何服务器。" }
}

/// The TV root pages with an isolated app state, preference domain and fixture
/// dashboard. Login forms are available for focus testing.
@MainActor final class TVOfflineRootHost: ObservableObject {
    nonisolated static let suiteName = "nastart.offline-ui.tv-roots"
    let suite: UserDefaults
    let state = TVAppState(offlineFixture: ())
    let syncStore: TVCloudSyncStore
    let connectedDashboard: TVDSMDashboardCoordinator?
    let launchpadData: TVLaunchpadOfflineData
    init(configuration: OfflineUIConfiguration) {
        UserDefaults.standard.removePersistentDomain(forName: Self.suiteName)
        guard let suite = UserDefaults(suiteName: Self.suiteName) else {
            preconditionFailure("离线界面测试：无法创建临时偏好域")
        }
        suite.set(configuration.theme.rawValue, forKey: "appearance.launchpadTheme")
        suite.set(configuration.appearance.rawValue, forKey: "appearance.themeMode")
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--offline-stacked-first-batch") {
            suite.set(true, forKey: TVPlusEntitlement.debugOverrideKey)
        }
        if arguments.contains("--offline-connected-devices-tab") {
            state.nasAccount = TVNASAccount(server: URL(string: "http://127.0.0.1:1/")!, user: "offline", sid: "offline", apis: [:])
        }
        if arguments.contains("--offline-connected-tv-launchpad") {
            suite.set(!arguments.contains("--offline-tv-no-plus"), forKey: TVPlusEntitlement.debugOverrideKey)
            let account = TVNASAccount(server: URL(string: "http://127.0.0.1:1/")!, user: "offline", sid: "offline", apis: [:])
            state.nasAccount = account
            let jellyfin = URL(string: "http://127.0.0.1:1/jellyfin")!
            state.account = TVAccount(server: jellyfin, userID: "offline", userName: "offline", token: "offline")
            let music = TVLaunchpadSource(product: .navidrome, endpoint: URL(string: "http://127.0.0.1:1/music")!)!
            let resume = arguments.contains("--offline-tv-launchpad-no-resume") ? [] : try! JSONDecoder().decode([TVMediaItem].self, from: Data("""
                [{"Id":"sample-film-a","Name":"示例影片 A","Type":"Movie","UserData":{"PlaybackPositionTicks":1200000000}},
                 {"Id":"sample-film-b","Name":"示例影片 B","Type":"Movie","UserData":{"PlaybackPositionTicks":600000000}}]
                """.utf8))
            let refreshedResume = arguments.contains("--offline-tv-launchpad-refresh-resume")
                ? try! JSONDecoder().decode([TVMediaItem].self, from: Data("""
                    [{"Id":"sample-film-c","Name":"示例影片 C","Type":"Movie","UserData":{"PlaybackPositionTicks":900000000}}]
                    """.utf8)) + resume.dropFirst() : nil
            launchpadData = TVLaunchpadOfflineData(sources: [music], resumeItems: resume, refreshedResumeItems: refreshedResume)
            let dashboard = TVDSMDashboardCoordinator()
            let batch = dashboard.beginBatch(kind: .fullRefresh)
            func diagnostic(_ stage: TVDSMDiagnosticStage) -> TVDSMPhaseDiagnostic {
                TVDSMPhaseDiagnostic(stage: stage, outcome: .ok, batchID: batch, durationMs: 10, attempt: 1)
            }
            var snapshot = TVNASStatusSnapshot(reachable: true)
            snapshot.apply(system: ["server_name": "示例 NAS", "model": "DS923+", "firmware_ver": "DSM 7", "uptime": 10800],
                           utilization: [:])
            let failed = arguments.contains("--offline-tv-launchpad-failed")
            let partial = arguments.contains("--offline-tv-launchpad-partial")
            #if targetEnvironment(simulator)
            let expired = arguments.contains("--offline-tv-launchpad-dsm-expired")
            #else
            let expired = false
            #endif
            let timeout = TVDSMPhaseDiagnostic(stage: .systemInfo, outcome: .timeout, batchID: batch,
                                               durationMs: 10_000, attempt: 1, errorCode: "URLError--1001")
            if expired {
                for stage in [TVDSMDiagnosticStage.systemInfo, .directoryShares] {
                    let failure = TVDSMPhaseDiagnostic(stage: stage, outcome: .failed, batchID: batch,
                                                       durationMs: 10, attempt: 1, errorCode: "DSM-119")
                    if stage == .systemInfo {
                        dashboard.applyCoreResult(batchID: batch, core: nil, diagnostic: failure, errorMessage: nil)
                    } else {
                        dashboard.applySharesResult(batchID: batch, count: nil, diagnostic: failure)
                    }
                }
            } else {
                dashboard.applyCoreResult(batchID: batch, core: failed || partial ? nil : snapshot,
                                          diagnostic: failed || partial ? timeout : diagnostic(.systemInfo), errorMessage: nil)
                dashboard.applySharesResult(batchID: batch, count: failed ? nil : 2, diagnostic: failed
                    ? TVDSMPhaseDiagnostic(stage: .directoryShares, outcome: .timeout, batchID: batch,
                                           durationMs: 10_000, attempt: 1, errorCode: "URLError--1001")
                    : diagnostic(.directoryShares))
            }
            dashboard.applyUtilizationResult(batchID: batch, utilization: ["cpu": ["total_load": 11], "memory": ["real_usage": 32]],
                                             diagnostic: diagnostic(.utilization))
            dashboard.applyStorageResult(batchID: batch, storage: ["volumes": [["size": ["used": 78, "total": 100]]]],
                                         diagnostics: [diagnostic(.storageCatalog), diagnostic(.storageInfo)])
            let entries = [
                TVDiscoveredService(id: "sample-media", name: "示例 Jellyfin", detail: "", kind: "容器", running: true, ports: [],
                                    verifiedJellyfin: jellyfin, launchpadVisibilityKey: "offline-jellyfin", inferredCategory: .media),
                TVDiscoveredService(id: "sample-emby", name: "示例 Emby", detail: "", kind: "容器", running: true, ports: [],
                                    endpoints: [URL(string: "http://127.0.0.1:1/emby")!], inferredCategory: .media),
                TVDiscoveredService(id: "sample-network", name: "示例网络服务", detail: "", kind: "容器", running: false, ports: [],
                                    inferredCategory: .network, dockerLabels: ["nastart.visible": "true"])
            ]
            dashboard.applyDiscoveryResult(batchID: batch, account: account, result: TVServiceDiscovery(services: failed ? [] : entries),
                                           diagnostic: diagnostic(.serviceDiscovery))
            connectedDashboard = dashboard
        } else {
            connectedDashboard = nil
            launchpadData = TVLaunchpadOfflineData(sources: [], resumeItems: [])
        }
        let day: TimeInterval = 86_400, now = Date()
        let tasks = [
            TVTaskRecord(title: "证书到期检查（示例）", due: now + 3 * day, kind: "certificate", target: "nas.invalid"),
            TVTaskRecord(title: "域名续费检查（示例）", due: now + 20 * day, kind: "domain"),
            TVTaskRecord(title: "服务运行检查（示例）", due: now - 2 * day, completed: true, kind: "service"),
        ]
        suite.set(try? JSONEncoder().encode(tasks), forKey: "tv.tasks.local.v1")
        self.suite = suite
        self.syncStore = TVCloudSyncStore(defaults: suite, database: nil)
    }
    deinit { UserDefaults.standard.removePersistentDomain(forName: Self.suiteName) }
}

struct TVOfflineRootScene: View {
    let configuration: OfflineUIConfiguration
    private let tab: TVRootTab
    @StateObject private var host: TVOfflineRootHost
    /// `--offline-ui-tab launchpad|devices|tasks|mine` overrides the scene's tab.
    init(configuration: OfflineUIConfiguration) {
        self.configuration = configuration
        let arguments = ProcessInfo.processInfo.arguments
        let requested = arguments.firstIndex(of: "--offline-ui-tab").flatMap {
            arguments.indices.contains($0 + 1) ? TVRootTab(rawValue: arguments[$0 + 1]) : nil
        }
        switch configuration.scenario {
        case .devicesRoot: tab = requested ?? .devices
        case .tasksRoot: tab = requested ?? .tasks
        default: tab = requested ?? .launchpad
        }
        _host = StateObject(wrappedValue: TVOfflineRootHost(configuration: configuration))
    }
    var body: some View {
        Group {
            if ProcessInfo.processInfo.arguments.contains("--offline-tv-media-services") {
                NavigationStack {
                    TVOfflineMediaServicesView()
                }
            } else if tab == .devices && !Set(ProcessInfo.processInfo.arguments).isDisjoint(with: ["--offline-stacked-files", "--offline-stacked-containers"]) {
                NavigationStack { TVDevicesView(client: Self.fixtureDeviceClient) }
            } else {
                TVHomeView(initialTab: tab, offlineDashboard: host.connectedDashboard, offlineLaunchpad: host.launchpadData)
            }
        }
            .environmentObject(host.state)
            .environmentObject(host.syncStore)
            .defaultAppStorage(host.suite)
            .preferredColorScheme(configuration.appearance == .dark ? .dark : .light)
            .dynamicTypeSize(configuration.textSize == .large ? .accessibility2 : .large)
            .tint(TVTheme.accent).buttonStyle(NastartSecondaryButtonStyle()).font(TVType.body)
            .overlay(alignment: .bottomTrailing) {
                Text("离线界面测试 · 示例数据，未连接 NAS").font(.system(size: 18)).dynamicTypeSize(.large)
                    .foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 8)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.trailing, 24).padding(.bottom, 6).allowsHitTesting(false)
                    .accessibilityIdentifier("offline.tv-roots.banner")
            }
    }

    private static var fixtureDeviceClient: TVDSMClient {
        let session = URLSessionConfiguration.ephemeral
        session.protocolClasses = [TVOfflineStackedDeviceProtocol.self]
        let account = TVNASAccount(server: URL(string: "http://127.0.0.1:1")!, user: "offline", sid: "offline",
                                   apis: ["SYNO.FileStation.List": TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 2)])
        return TVDSMClient(account: account, session: URLSession(configuration: session))
    }
}

private struct TVOfflineMediaServicesView: View {
    @FocusState private var service: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            TVRootFeatureGroup(columns: 2) {
                NavigationLink { TVEmbyEntry(offlineMediaFixture: ()) } label: {
                    TVFeatureTile(title: "Emby", subtitle: "示例影片", symbol: "play.tv")
                }
                .focused($service, equals: "emby")
                .accessibilityIdentifier("fixture.tv.emby")
                NavigationLink { TVPlexEntry(offlineMediaFixture: ()) } label: {
                    TVFeatureTile(title: "Plex", subtitle: "示例影片", symbol: "play.circle")
                }
                .focused($service, equals: "plex")
                .accessibilityIdentifier("fixture.tv.plex")
            }
            .tvInformationLayout()
        }
        .tvPageInsets()
        .tvPageTheme(continuousCanvas: true)
        .tvReturnFocus($service, initial: "emby")
    }
}

private final class TVOfflineStackedDeviceProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var data = request.httpBody
        if data == nil, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 1024)
            var posted = Data()
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                posted.append(buffer, count: count)
            }
            data = posted
        }
        let body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        guard let url = request.url, url.host == "127.0.0.1" else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        let payload: [String: Any]
        if body.contains("api=SYNO.API.Info") {
            payload = ["SYNO.ContainerManager.Container": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 1],
                       "SYNO.Core.Package": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 2]]
        } else if body.contains("api=SYNO.ContainerManager.Container") {
            payload = ["containers": [
                ["id": "fixture-jellyfin", "name": "jellyfin", "image": "jellyfin/jellyfin:fixture", "status": "stopped"],
                ["id": "fixture-navidrome", "name": "navidrome", "image": "deluan/navidrome:fixture", "status": "stopped"]
            ]]
        } else if body.contains("api=SYNO.Core.Package") {
            payload = ["packages": [[String: String]]()]
        } else if body.contains("api=SYNO.FileStation.List") {
            let root = body.contains("method=list_share")
            let items: [[String: Any]] = root
                ? [["path": "/Backup", "name": "Backup", "isdir": true]]
                : [["path": "/Backup/archive.txt", "name": "archive.txt", "isdir": false],
                   ["path": "/Backup/server-notes.txt", "name": "server-notes.txt", "isdir": false, "additional": ["size": 2048]]]
            payload = [root ? "shares" : "files": items, "total": items.count]
        } else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        do {
            let data = try JSONSerialization.data(withJSONObject: ["success": true, "data": payload])
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
#endif

private struct TVConnectionStatusBadge: View {
    let title: String
    var status: TVDSMConnectionStatus?

    private var indicator: Color {
        switch status {
        case .online: .green
        case .checking, nil: TVTheme.note
        default: .orange
        }
    }

    var body: some View {
        HStack(spacing: TVLayout.labelGap) {
            Circle().fill(indicator).frame(width: 10, height: 10).accessibilityHidden(true)
            Text(title).accessibilityIdentifier("tv.nas.connectionStatus")
        }
        .tvStatusCapsule()
    }
}

private struct TVNASConnectionCard<Actions: View>: View {
    let title: String
    var note: Text? = nil
    let status: String
    var connection: TVDSMConnectionStatus? = nil
    var hasAction = false
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(spacing: TVLayout.gap) {
            TVIconBadge(symbol: "externaldrive.connected.to.line.below.fill")
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: TVLayout.labelGap) {
                Text(title).font(hasAction ? TVType.rowTitle : TVType.section).lineLimit(1).truncationMode(.middle)
                if let note {
                    note.font(TVType.caption).foregroundStyle(TVTheme.note)
                }
            }
            Spacer(minLength: TVLayout.labelGap)
            if hasAction {
                actions.layoutPriority(1)
            } else {
                TVConnectionStatusBadge(title: status, status: connection).layoutPriority(1)
            }
        }
        .padding(.horizontal, TVLayout.cardInset)
        .padding(.vertical, hasAction ? TVLayout.compactConnectionVerticalInset : TVLayout.cardVerticalInset)
        .frame(minHeight: hasAction ? TVLayout.shortcutHeight : TVLayout.informationRowHeight)
        .tvCardSurface(neutralBorder: true)
        .focusSection()
    }
}

private struct TVNASConnectionBanner: View {
    @State private var connect = false
    @FocusState private var focused: Bool
    var body: some View {
        TVNASConnectionCard(title: "DSM 连接", note: Text("连接后可查看设备资源和文件"),
                            status: "NAS 未连接", hasAction: true) {
            TVHeaderActionButton(title: "未连接 · 连接 NAS", systemImage: "link",
                                 minimumWidth: TVLayout.connectionActionWidth, focusStroke: TVLayout.focusStroke) { connect = true }
                .focused($focused).accessibilityIdentifier("tv.nas.connect")
        }
        .fullScreenCover(isPresented: $connect, onDismiss: { focused = true }) {
            TVLoginView(initialKind: "DSM", allowsDismiss: true)
        }
    }
}

/// Network media remains independent of the DSM login, using the existing library UI and playback host.
private struct TVStorageEntry: View {
    @EnvironmentObject private var state: TVAppState
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    var servicesOverride: NetworkMediaServicesContext? = nil
    var deviceName: String? = nil
    private var nas: NetworkNASContext? {
        guard let account = state.nasAccount else { return nil }
        return NetworkNASContext(name: deviceName ?? "NAS 设备", address: account.server.absoluteString, account: account.user) {
            guard state.nasAccount == account else { throw NetworkMediaError.fileStationUnavailable }
            return try FileStationSource(address: account.server.absoluteString, sid: account.sid) {
                try await MainActor.run {
                    guard state.nasAccount == account else { throw NetworkMediaError.fileStationUnavailable }
                }
            }
        }
    }
    private var credits: NetworkMediaCreditsContext? {
        guard let account = state.account,
              let source = try? JellyfinCreditsSource(endpoint: account.server, userID: account.userID, token: account.token) else { return nil }
        return NetworkMediaCreditsContext(source: source) { state.account == account }
    }
    fileprivate static func appendingSavedMusic(to candidates: [MediaServiceCandidate],
                                                endpoints: [URL] = TVAccountVault.savedSubsonicEndpoints()) -> [MediaServiceCandidate] {
        let saved = endpoints.enumerated().compactMap { index, endpoint -> MediaServiceCandidate? in
            guard !candidates.contains(where: {
                [.navidrome, .subsonic].contains($0.hint)
                    && $0.endpoints.contains(where: { MediaServiceEndpoint.matches($0.url, endpoint) })
            }) else { return nil }
            return MediaServiceCandidate(id: "saved-subsonic-\(index)", name: "Navidrome / Subsonic",
                hint: .navidrome, running: nil, endpoints: [endpoint], savedLoginEndpoints: [endpoint])
        }
        return saved + candidates
    }

    private var services: NetworkMediaServicesContext {
        let saved = state.account
        let nas = state.nasAccount
        var candidates: [MediaServiceCandidate] = saved.map {
            [MediaServiceCandidate(id: "saved-jellyfin", name: "Jellyfin", hint: .jellyfin,
                running: nil, endpoints: [$0.server], savedLoginEndpoints: [$0.server])]
        } ?? []
        if let nas {
            candidates.append(MediaServiceCandidate(
                id: "nas-audiostation",
                name: "Audio Station",
                hint: .audioStation,
                running: nil,
                endpoints: [nas.server],
                savedLoginEndpoints: []
            ))
        }
        let entries = Self.appendingSavedMusic(to: candidates)
        return NetworkMediaServicesContext(candidates: entries, inventory: .unavailable,
            savedLoginAvailable: { id, endpoint in
                if id.hasPrefix("saved-subsonic-") { return TVAccountVault.hasSubsonicSession(endpoint: endpoint) }
                return id == "saved-jellyfin" && (saved.map { state.account == $0 && MediaServiceEndpoint.matches(endpoint, $0.server) } ?? false)
            },
            reloadInventory: { nil }) { id, endpoint in
                if id == "nas-audiostation" {
                    return AnyView(TVAudioStationEntry(initialServer: endpoint))
                }
                if id.hasPrefix("saved-subsonic-"), entries.contains(where: { entry in
                    entry.id == id && entry.endpoints.contains { MediaServiceEndpoint.matches($0.url, endpoint) }
                }) {
                    return AnyView(TVNavidromeEntry(initialServer: endpoint))
                }
                guard id == "saved-jellyfin", let saved, state.account == saved,
                      MediaServiceEndpoint.matches(endpoint, saved.server) else { return nil }
                return AnyView(TVJellyfinEntry(initialServer: endpoint))
            }
    }
    var body: some View {
        networkMediaLibraryView(nas: nas,
            appearance: NetworkMediaAppearance(accent: TVTheme.accent, background: AnyView(TVPageBackground()),
                surface: AnyView(TVTheme.surface),
                commandStyle: TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false) == TVLaunchpadTheme.commandCenter.rawValue), services: servicesOverride ?? services,
            destinations: NetworkMediaDestinations(
                files: AnyView(files),
                media: AnyView(TVJellyfinEntry()),
                audioStation: AnyView(TVAudioStationEntry()),
                audioStationSubtitle: AudioStationPassthroughPreferences.load().deliveryMode.title + " · 音乐库",
                playback: { source, close in AnyView(TVNetworkLibraryPlayer(source: source, close: close)) },
                credits: credits
            ))
            .id(state.nasAccount?.sid)
    }
    @ViewBuilder private var files: some View {
        if let account = state.nasAccount { TVNASFiles(client: TVDSMClient(account: account), path: "/", title: "设备文件") }
        else { TVDeviceConnectionPrompt(feature: .files) }
    }
}

#if DEBUG
struct TVOfflineNavidromeServicesScene: View {
    @StateObject private var state = TVAppState(offlineFixture: ())
    private static let saved = URL(string: "http://127.0.0.1:1/saved")!
    private static let discovered = URL(string: "http://127.0.0.1:1/discovered")!

    private struct AnonymousProbe: PublicMediaServiceTransport {
        func send(_ request: URLRequest) async throws -> PublicMediaServiceResponse {
            guard let url = request.url, url.host == "127.0.0.1",
                  request.value(forHTTPHeaderField: "Authorization") == nil,
                  URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(where: {
                      ["u", "t", "p", "s"].contains($0.name)
                  }) == false else { throw URLError(.unsupportedURL) }
            return PublicMediaServiceResponse(statusCode: 200, data: Data(
                #"{"subsonic-response":{"status":"failed","version":"1.16.1","type":"navidrome","error":{"code":10}}}"#.utf8))
        }
    }

    private var services: NetworkMediaServicesContext {
        let saved = Self.saved
        let discovered = Self.discovered
        let candidates = TVStorageEntry.appendingSavedMusic(to: [
            MediaServiceCandidate(id: "discovered-navidrome", name: "发现的合成音乐服务", hint: .navidrome,
                running: true, endpoints: [discovered])
        ], endpoints: [saved])
        return NetworkMediaServicesContext(candidates: candidates, inventory: .available, transport: AnonymousProbe(), nativeDestination: { _, endpoint in
            return AnyView(TVNavidromeEntry(initialServer: endpoint, makeClient: { url in
                try SubsonicClient(endpoint: url, transport: { request, _ in
                    guard MediaServiceEndpoint.matches(url, saved),
                          let query = request.url.flatMap({ URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems }),
                          query.contains(URLQueryItem(name: "u", value: "music-fixture")),
                          query.contains(where: { $0.name == "t" }) else { throw URLError(.userAuthenticationRequired) }
                    let content: String
                    switch request.url?.lastPathComponent {
                    case "getAlbumList2.view":
                        content = #","albumList2":{"album":[{"id":"saved-album","name":"已验证的合成专辑"}]}"#
                    case "getArtists.view": content = #","artists":{}"#
                    case "getPlaylists.view": content = #","playlists":{}"#
                    default: content = ""
                    }
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(
                        ("{\"subsonic-response\":{\"status\":\"ok\",\"version\":\"1.16.1\",\"type\":\"navidrome\"" + content + "}}").utf8))
                })
            }, loadSavedSession: { url in
                guard MediaServiceEndpoint.matches(url, saved) else { return nil }
                return SubsonicSession(endpoint: saved, username: "music-fixture", password: "fixture-secret")
            }))
        })
    }

    private static let storageFixture: (NetworkLibrary, NetworkStorageConnection) = {
        let scope = try! WebDAVScope(address: "http://127.0.0.1:1/")
        let connection = NetworkStorageConnection(name: "合成 WebDAV 连接", scope: scope)
        var library = NetworkLibrary(name: "合成 WebDAV 媒体库", scope: scope, root: try! DAVPath("preview"),
                                     connectionID: connection.id)
        library.files = (0..<2304).map { index in
            RemoteMediaEntry(path: try! DAVPath("preview/Fixture-\(index).mkv"), isDirectory: false)
        }
        library.artworkScanVersion = 5
        library.lastCompletedScan = Date(timeIntervalSince1970: 1)
        return (library, connection)
    }()

    var body: some View {
        NavigationStack {
            offlineNetworkMediaLibraryView(libraries: [Self.storageFixture.0], connections: [Self.storageFixture.1], services: services)
        }
            .environmentObject(state)
            .preferredColorScheme(.dark)
    }
}
#endif

struct TVLaunchpadSource: Identifiable {
    struct ID: Hashable {
        let product: MediaServiceProduct
        let endpoint: MediaServiceEndpoint
    }

    let id: ID
    var product: MediaServiceProduct { id.product }
    var endpoint: URL { id.endpoint.url }

    init?(product: MediaServiceProduct, endpoint: URL) {
        guard let endpoint = try? MediaServiceEndpoint(endpoint) else { return nil }
        id = ID(product: product == .subsonic ? .navidrome : product, endpoint: endpoint)
    }

    var symbol: String { product.isMusic ? "music.note.list" : "play.rectangle.fill" }
}

private extension TVDiscoveredService {
    var launchpadMediaProduct: MediaServiceProduct? {
        verifiedJellyfin != nil ? .jellyfin : MediaServiceProduct.hint(name: name, detail: detail)
    }

    var canManageLaunchpadVisibility: Bool {
        kind == "容器" && launchpadMediaProduct != nil
    }
}

struct TVLaunchpadOfflineData {
    let sources: [TVLaunchpadSource]
    let resumeItems: [TVMediaItem]
    var refreshedResumeItems: [TVMediaItem]? = nil
}

enum TVLaunchpadFocus: Hashable {
    case connection, connectionDetails, photos, storage, source(TVLaunchpadSource.ID), resume(String)

    private enum Group { case connection, storage, video, music, resume }

    private var group: Group {
        switch self {
        case .connection: return .connection
        case .connectionDetails, .photos, .storage: return .storage
        case .source(let source): return source.product.isMusic ? .music : .video
        case .resume: return .resume
        }
    }

    func resolved(in available: [Self], previously previous: [Self]) -> Self? {
        guard !available.contains(self) else { return self }
        let oldGroup = previous.filter { $0.group == group }
        let newGroup = available.filter { $0.group == group }
        guard !newGroup.isEmpty else { return available.first }
        guard let position = oldGroup.firstIndex(of: self) else { return newGroup.first }

        // Prefer an existing neighbor over a newly inserted card. On a tie, move forward.
        let newGroupIDs = Set(newGroup)
        let neighbor = oldGroup.enumerated().filter { newGroupIDs.contains($0.element) }.min { lhs, rhs in
            let left = abs(lhs.offset - position)
            let right = abs(rhs.offset - position)
            return left == right ? lhs.offset > rhs.offset : left < right
        }
        return neighbor?.element ?? newGroup[min(position, newGroup.count - 1)]
    }
}

struct TVNASOverview: View {
    @EnvironmentObject private var state: TVAppState
    @EnvironmentObject private var serviceSync: TVCloudSyncStore
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif
    let client: TVDSMClient?
    @ObservedObject var dashboard: TVDSMDashboardCoordinator
    let refreshConnection: () -> Void
    let isActive: Bool
    let offline: TVLaunchpadOfflineData?
    @Namespace private var contentFocusScope
    @FocusState private var focus: TVLaunchpadFocus?
    @State private var rememberedFocus: TVLaunchpadFocus?
    @State private var previousFocusCandidates: [TVLaunchpadFocus] = []
    @State private var signIn = false
    @State private var savedSources: [TVLaunchpadSource] = []
    @State private var resumeAccount: TVAccount?
    @State private var resumeItems: [TVMediaItem] = []
    @State private var useRefreshedOfflineResume = false

    private var effectiveTheme: String {
        #if DEBUG
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: debugPlusOverride)
        #else
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false)
        #endif
    }

    private var currentInventory: [TVDiscoveredService] {
        guard let account = client?.account, dashboard.discoveryAccount == account else { return [] }
        return dashboard.discovery.services
    }

    private var sources: [TVLaunchpadSource] {
        let inventory = currentInventory
        let originals = (offline?.sources ?? savedSources).filter { $0.product != .jellyfin }
        var candidates = originals
        if let account = state.account, !account.token.isEmpty,
           let source = TVLaunchpadSource(product: .jellyfin, endpoint: account.server) {
            candidates.insert(source, at: 0)
        }
        if let account = client?.account, dashboard.connectionStatus.reachable,
           inventory.contains(where: {
               $0.running != false && $0.launchpadMediaProduct == .audioStation
           }),
           let source = TVLaunchpadSource(product: .audioStation, endpoint: account.server) {
            candidates.append(source)
        }
        let suppressed = Set(inventory.filter { service in
            service.running == false || (service.kind == "容器" && !serviceSync.isVisible(service))
        }.flatMap { service -> [TVLaunchpadSource.ID] in
            guard let product = service.launchpadMediaProduct else { return [] }
            return (service.managementEndpoints + [service.verifiedJellyfin].compactMap { $0 })
                .compactMap { TVLaunchpadSource(product: product, endpoint: $0)?.id }
        })
        var seen = Set<TVLaunchpadSource.ID>()
        return candidates.filter { !suppressed.contains($0.id) && seen.insert($0.id).inserted }
    }

    private var jellyfinAccount: TVAccount? {
        guard let account = state.account, sources.contains(where: { $0.product == .jellyfin }) else { return nil }
        return account
    }

    private var availableResumeItems: [TVMediaItem] {
        guard let jellyfinAccount else { return [] }
        if let offline {
            return useRefreshedOfflineResume ? offline.refreshedResumeItems ?? offline.resumeItems : offline.resumeItems
        }
        return resumeAccount == jellyfinAccount ? resumeItems : []
    }

    private var connectionStatus: TVDSMConnectionStatus {
        client == nil ? .checking : dashboard.connectionStatus
    }

    private var connectionAction: String? {
        if state.nasAccount == nil { return "连接 NAS" }
        switch connectionStatus {
        case .checking, .online, .partial: return nil
        case .sessionExpired, .authenticationFailed: return "重新连接"
        case .connectionFailed, .timedOut, .unconfirmed: return "重试"
        }
    }

    var body: some View {
        let entries = sources
        let items = availableResumeItems
        let itemsFocus = items.map { TVLaunchpadFocus.resume($0.Id) }
        let sourceFocus = entries.map { TVLaunchpadFocus.source($0.id) }
        let connectionFocus: [TVLaunchpadFocus] = connectionAction == nil ? [] : [.connection]
        let photosFocus: [TVLaunchpadFocus] = client == nil ? [] : [.photos]
        let detailsFocus: [TVLaunchpadFocus] = client == nil ? [] : [.connectionDetails]
        let candidates = connectionFocus + itemsFocus + sourceFocus + photosFocus + [.storage] + detailsFocus
        let preferredFocus = rememberedFocus?.resolved(in: candidates, previously: previousFocusCandidates)
            ?? itemsFocus.first ?? sourceFocus.first ?? candidates.first
        return ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                connectionSummary
                if let account = jellyfinAccount, !items.isEmpty {
                    resumeShelf(items: items, account: account)
                }
                if !entries.isEmpty {
                    HStack(alignment: .top, spacing: TVLayout.gap) {
                        sourceColumn("影视", entries: entries.filter { !$0.product.isMusic })
                        sourceColumn("音乐", entries: entries.filter { $0.product.isMusic })
                    }
                }
                if let client {
                    NavigationLink {
                        TVPhotosView(client: client)
                    } label: {
                        TVFeatureTile(title: "相册", subtitle: "Synology Photos · 时间轴、人物与大屏幻灯片",
                                      symbol: "photo.on.rectangle.angled", compactHeight: true)
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focused($focus, equals: .photos)
                    .accessibilityIdentifier("tv.launchpad.photos")
                    .focusSection()
                }
                NavigationLink {
                    TVStorageEntry(servicesOverride: networkServicesContext, deviceName: client == nil ? nil : dashboard.status.name)
                } label: {
                    TVFeatureTile(title: "存储与媒体", subtitle: "浏览文件 · 添加媒体库",
                                  symbol: "externaldrive.badge.wifi", compactHeight: true)
                }
                .buttonStyle(TVTileStyle(scalesOnFocus: false))
                .focused($focus, equals: .storage)
                .accessibilityIdentifier("tv.open.networkLibrary")
                .focusSection()
                if let client {
                    NavigationLink {
                        TVNASConnectionDetailsPage(client: client, dashboard: dashboard,
                            offline: offline != nil, refresh: refreshConnection)
                    } label: {
                        TVFeatureTile(
                            title: String(localized: "nas.details", table: "P1"),
                            subtitle: "查看资源与分阶段诊断",
                            symbol: "gauge.with.dots.needle.33percent",
                            compactHeight: true
                        )
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focused($focus, equals: .connectionDetails)
                    .accessibilityIdentifier("tv.launchpad.connectionDetails")
                    .focusSection()
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .accessibilityIdentifier("tv.launchpad." + effectiveTheme)
        .focusScope(contentFocusScope)
        .defaultFocus($focus, preferredFocus, priority: .userInitiated)
        .onChange(of: focus) { value in
            guard let value, rememberedFocus.map(candidates.contains) ?? true else { return }
            rememberedFocus = value
        }
        .onChange(of: candidates) { available in
            let previous = previousFocusCandidates
            previousFocusCandidates = available
            if let rememberedFocus, !available.contains(rememberedFocus) {
                let hadContentFocus = focus != nil
                let replacement = rememberedFocus.resolved(in: available, previously: previous)
                self.rememberedFocus = replacement
                if hadContentFocus { focus = replacement }
            }
        }
        .onAppear {
            if offline == nil { savedSources = readSavedSources() }
            if rememberedFocus != nil { focus = preferredFocus }
            if previousFocusCandidates.isEmpty { previousFocusCandidates = candidates }
        }
        .onChange(of: isActive) { active in
            if active && offline == nil { savedSources = readSavedSources() }
        }
        .fullScreenCover(isPresented: $signIn, onDismiss: {
            focus = connectionAction == nil ? preferredFocus : .connection
        }) {
            TVLoginView(initialKind: "DSM", initialServer: state.nasAccount?.server,
                        initialUser: state.nasAccount?.user ?? "", allowsDismiss: true)
        }
        .task(id: jellyfinAccount) {
            guard offline == nil else { return }
            guard let account = jellyfinAccount else {
                resumeAccount = nil
                resumeItems = []
                return
            }
            let items = (try? await TVJellyfinClient(account: account, deviceID: state.deviceID).homeItems(resuming: true)) ?? []
            guard !Task.isCancelled, state.account == account else { return }
            var seen = Set<String>()
            resumeItems = Array(items.filter {
                !$0.isFolder && !$0.isAudio && !$0.isPlayed && $0.resumeSeconds > 0 && seen.insert($0.Id).inserted
            }.prefix(2))
            resumeAccount = account
        }
    }

    private var connectionSummary: some View {
        let connected = state.nasAccount != nil
        let status = connected ? connectionStatus.title : "NAS 未连接"
        let note: Text
        if !connected {
            note = Text("连接后可查看设备资源和文件")
        } else if connectionAction != nil {
            note = Text("DSM 文件与相册暂不可用，Jellyfin 播放不受影响")
        } else {
            note = dashboard.hasCurrentBatchOptionalFailure
                ? Text("nas.partial_metrics", tableName: "P1") : Text("设备资源、共享文件与相册")
        }
        return TVNASConnectionCard(
            title: connected ? dashboard.status.name : "DSM 连接",
            note: note,
            status: status,
            connection: connected ? connectionStatus : nil,
            hasAction: connectionAction != nil
        ) {
            if let connectionAction {
                TVHeaderActionButton(title: status + " · " + connectionAction,
                                     systemImage: connectionAction == "重试" ? "arrow.clockwise" : "link",
                                     minimumWidth: TVLayout.connectionActionWidth, focusStroke: TVLayout.focusStroke) {
                    if connectionStatus == .sessionExpired || connectionStatus == .authenticationFailed || state.nasAccount == nil {
                        signIn = true
                    } else {
                        refreshConnection()
                    }
                }
                .focused($focus, equals: .connection)
                .accessibilityIdentifier("tv.launchpad.connectionAction")
            }
        }
    }

    private func resumeShelf(items: [TVMediaItem], account: TVAccount) -> some View {
        let jellyfin = TVJellyfinClient(account: account, deviceID: state.deviceID)
        return VStack(alignment: .leading, spacing: TVLayout.sectionHeadingGap) {
            Text("继续观看").font(TVType.section).accessibilityAddTraits(.isHeader)
            HStack(spacing: TVLayout.gap) {
                ForEach(items) { item in
                    NavigationLink {
                        if let offline {
                            let update: (() -> Void)? = offline.refreshedResumeItems == nil ? nil : { useRefreshedOfflineResume = true }
                            TVLaunchpadOfflineDestination(title: item.posterTitle, updateResume: update)
                        }
                        else { TVDetailView(client: jellyfin, initialItem: item) }
                    } label: {
                        HStack(spacing: TVLayout.gap) {
                            Group {
                                if offline != nil {
                                    Color.primary.opacity(0.08).overlay {
                                        Image(systemName: "film").font(TVType.title).foregroundStyle(.secondary)
                                    }
                                }
                                else { TVBackdrop(item: item, client: jellyfin, blursFallback: false, width: 960) }
                            }
                            .frame(width: 224, height: 126).clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: TVLayout.labelGap) {
                                Text(item.posterTitle).font(TVType.rowTitle).lineLimit(1)
                                let episode = item.posterSubtitle
                                Text([episode, "已观看 \(Int(item.resumeSeconds / 60)) 分钟"].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(TVType.caption).foregroundStyle(TVTheme.note).lineLimit(1)
                                if let duration = item.RunTimeTicks, duration > 0 {
                                    ProgressView(value: min(1, item.resumeSeconds * 10_000_000 / Double(duration)))
                                        .progressViewStyle(.linear)
                                        .tint(TVTheme.accent)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, TVLayout.cardInset)
                        .padding(.vertical, TVLayout.cardVerticalInset)
                        .frame(minHeight: TVLayout.cardHeight)
                    }
                    .buttonStyle(TVServiceInsetStyle(card: true))
                    .focused($focus, equals: .resume(item.Id))
                    .accessibilityIdentifier("tv.launchpad.resume." + item.Id)
                }
                if items.count == 1 { Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true) }
            }
        }
        .focusSection()
    }

    @ViewBuilder private func sourceColumn(_ title: String, entries: [TVLaunchpadSource]) -> some View {
        if !entries.isEmpty {
            let counts = Dictionary(grouping: entries, by: \.product).mapValues(\.count)
            VStack(alignment: .leading, spacing: TVLayout.labelGap) {
                Text(title).font(TVType.section).accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, TVLayout.rowInset).padding(.top, TVLayout.cardVerticalInset)
                ForEach(entries) { source in
                    Divider().padding(.horizontal, TVLayout.rowInset)
                    NavigationLink {
                        sourceDestination(source)
                    } label: {
                        let hasMultipleServers = (counts[source.product] ?? 0) > 1
                        let address = hasMultipleServers ? NetworkConnectionAddress.displayText(for: source.endpoint) : nil
                        HStack(spacing: TVLayout.gap) {
                            TVIconBadge(symbol: source.symbol)
                            VStack(alignment: .leading, spacing: TVLayout.labelGap) {
                                Text(source.product.title).font(TVType.rowTitle)
                                if let address { Text(address).font(TVType.caption).foregroundStyle(TVTheme.note).lineLimit(1) }
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right").font(TVType.micro).foregroundStyle(TVTheme.note)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, TVLayout.rowInset).padding(.vertical, TVLayout.shortcutVerticalInset)
                        .frame(maxWidth: .infinity, minHeight: TVLayout.shortcutHeight, alignment: .leading)
                    }
                    .buttonStyle(TVServiceInsetStyle())
                    .focused($focus, equals: .source(source.id))
                    .accessibilityIdentifier("tv.launchpad.source." + source.product.rawValue)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .tvCardSurface(neutralBorder: true)
            .focusSection()
        }
    }

    @ViewBuilder private func sourceDestination(_ source: TVLaunchpadSource) -> some View {
        if offline != nil { TVLaunchpadOfflineDestination(title: source.product.title) }
        else {
            switch source.product {
            case .jellyfin: TVJellyfinEntry(initialServer: source.endpoint)
            case .emby: TVEmbyEntry(initialServer: source.endpoint)
            case .plex: TVPlexEntry(initialServer: source.endpoint)
            case .navidrome, .subsonic: TVNavidromeEntry(initialServer: source.endpoint)
            case .audioStation: TVAudioStationEntry(initialServer: source.endpoint)
            }
        }
    }

    private func readSavedSources() -> [TVLaunchpadSource] {
        [(MediaServiceProduct.emby, TVAccountVault.savedEmbyEndpoints()),
         (.plex, TVAccountVault.savedPlexEndpoints()),
         (.navidrome, TVAccountVault.savedSubsonicEndpoints())].flatMap { product, endpoints in
            endpoints.compactMap { TVLaunchpadSource(product: product, endpoint: $0) }
        }
    }
    private var networkServicesContext: NetworkMediaServicesContext? {
        guard let client else { return nil }
        let account = state.nasAccount
        let current = account != nil && account == dashboard.discoveryAccount
        let services = current ? dashboard.discovery.services : []
        var candidates = services.compactMap { service -> MediaServiceCandidate? in
            guard let product = MediaServiceProduct.hint(name: service.name, detail: service.detail) else { return nil }
            var endpoints = service.verifiedJellyfin.map { [$0] } ?? []
            endpoints += service.managementEndpoints
            for port in service.ports.prefix(2) {
                for scheme in [client.server.scheme ?? "https", "http"] {
                    var parts = URLComponents(url: client.server, resolvingAgainstBaseURL: false)!
                    parts.scheme = scheme; parts.port = port; parts.path = ""; parts.query = nil; parts.fragment = nil
                    if let endpoint = parts.url { endpoints.append(endpoint) }
                }
            }
            let saved: [URL]
            if product == .jellyfin {
                saved = endpoints.filter { endpoint in
                    guard let saved = state.account else { return false }
                    return MediaServiceEndpoint.matches(endpoint, saved.server) && !saved.token.isEmpty
                }
            } else if [.navidrome, .subsonic].contains(product) {
                saved = endpoints.filter { TVAccountVault.hasSubsonicSession(endpoint: $0) }
            } else if product == .plex {
                saved = endpoints.filter { TVAccountVault.hasPlexServerSession(endpoint: $0) }
            } else if product == .emby {
                saved = endpoints.filter { TVAccountVault.hasEmbySession(endpoint: $0) }
            } else {
                saved = []
            }
            return MediaServiceCandidate(id: service.id, name: service.name, hint: product, running: service.running,
                endpoints: endpoints, savedLoginEndpoints: saved)
        }
        // A saved media login is its own source. Missing NAS inventory must not hide it
        // or imply that this independently configured server belongs to the NAS.
        if let saved = state.account, !saved.token.isEmpty,
           let endpoint = try? MediaServiceEndpoint(saved.server),
           !candidates.contains(where: { $0.hint == .jellyfin && $0.endpoints.contains(endpoint) }) {
            candidates.insert(MediaServiceCandidate(id: "saved-jellyfin", name: "已保存的 Jellyfin", hint: .jellyfin,
                running: nil, endpoints: [saved.server], savedLoginEndpoints: [saved.server]), at: 0)
        }
        let entries = TVStorageEntry.appendingSavedMusic(to: candidates)
        return NetworkMediaServicesContext(candidates: entries, inventory: !current ? .unavailable : (dashboard.discoveryRefreshFailed ? .cached : (dashboard.discovery.complete ? .available : .partial)), savedLoginAvailable: { id, endpoint in
            guard state.nasAccount == account, let candidate = entries.first(where: { $0.id == id }) else { return false }
            if [.navidrome, .subsonic].contains(candidate.hint) {
                return candidate.endpoints.contains { MediaServiceEndpoint.matches($0.url, endpoint) }
                    && TVAccountVault.hasSubsonicSession(endpoint: endpoint)
            }
            if candidate.hint == .plex {
                return candidate.endpoints.contains { MediaServiceEndpoint.matches($0.url, endpoint) }
                    && TVAccountVault.hasPlexServerSession(endpoint: endpoint)
            }
            if candidate.hint == .emby {
                return candidate.endpoints.contains { MediaServiceEndpoint.matches($0.url, endpoint) }
                    && TVAccountVault.hasEmbySession(endpoint: endpoint)
            }
            guard candidate.hint == .jellyfin, let saved = state.account else { return false }
            return MediaServiceEndpoint.matches(endpoint, saved.server) && !saved.token.isEmpty
        }, reloadInventory: {
            guard state.nasAccount == account, let account, client.account == account else { return nil }
            let startedAt = DispatchTime.now().uptimeNanoseconds
            let batchID = dashboard.beginBatch(kind: .discoveryRetry)
            do {
                let result = try await client.discoverServices()
                guard !Task.isCancelled, state.nasAccount == account else { return nil }
                let diag = TVDSMPhaseDiagnostic(
                    stage: .serviceDiscovery,
                    outcome: result.warnings.isEmpty ? .ok : .failed,
                    batchID: batchID,
                    batchKind: .discoveryRetry,
                    durationMs: Int((DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000),
                    attempt: 1,
                    errorCode: result.warnings.isEmpty ? nil : "PartialWarning",
                    message: result.warnings.first
                )
                _ = dashboard.applyDiscoveryResult(batchID: batchID, account: account, result: result, diagnostic: diag)
            } catch {
                guard !Task.isCancelled, state.nasAccount == account else { return nil }
                let code = TVDSMClient.sanitizedErrorCode(for: error)
                let diag = TVDSMPhaseDiagnostic(
                    stage: .serviceDiscovery,
                    outcome: .failed,
                    batchID: batchID,
                    batchKind: .discoveryRetry,
                    durationMs: Int((DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000),
                    attempt: 1,
                    errorCode: code,
                    message: code
                )
                _ = dashboard.applyDiscoveryResult(batchID: batchID, account: account, result: nil, diagnostic: diag)
            }
            return self.networkServicesContext
        }) { id, endpoint in
            guard state.nasAccount == account, let candidate = entries.first(where: { $0.id == id }),
                  let key = try? MediaServiceEndpoint(endpoint), candidate.endpoints.contains(key) else { return nil }
            if candidate.hint == .audioStation {
                return AnyView(TVAudioStationEntry(initialServer: endpoint))
            }
            if [.navidrome, .subsonic].contains(candidate.hint) {
                return AnyView(TVNavidromeEntry(initialServer: endpoint))
            }
            if candidate.hint == .plex {
                return AnyView(TVPlexEntry(initialServer: endpoint))
            }
            if candidate.hint == .emby {
                return AnyView(TVEmbyEntry(initialServer: endpoint))
            }
            guard candidate.hint == .jellyfin else { return nil }
            return AnyView(TVJellyfinEntry(initialServer: endpoint))
        }
    }
}

private struct TVLaunchpadOfflineDestination: View {
    let title: String
    var updateResume: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 24) {
            TVPageHeading(title: title, subtitle: "离线界面测试")
            if let updateResume {
                Button("更新示例续播并返回") {
                    updateResume()
                    dismiss()
                }
                .accessibilityIdentifier("tv.launchpad.offline.refreshResume")
            }
            Button("返回") { dismiss() }
                .accessibilityIdentifier("tv.launchpad.offline.back")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .tvPageTheme(continuousCanvas: true).tvNavigationBack()
    }
}

private struct TVNASConnectionDetailsPage: View {
    let client: TVDSMClient
    @ObservedObject var dashboard: TVDSMDashboardCoordinator
    let offline: Bool
    let refresh: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVLaunchpadConnectionDetails(
                    heading: TVPageHeading(title: String(localized: "nas.details", table: "P1"), subtitle: ""),
                    client: client, dashboard: dashboard, refresh: refresh,
                    isLaunchpadDetail: true, allowsNetworkActions: !offline)
                    .focusSection()
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
    }
}

private struct TVLaunchpadConnectionDetails: View {
    private enum Action: Hashable { case refresh, diagnostics }
    let heading: TVPageHeading
    let client: TVDSMClient
    @ObservedObject var dashboard: TVDSMDashboardCoordinator
    let refresh: () -> Void
    var isLaunchpadDetail = false
    var allowsNetworkActions = true
    @EnvironmentObject private var serviceSync: TVCloudSyncStore
    @State private var showDiagnosticsDetail = false
    @FocusState private var focusedAction: Action?
    private var stacked = TVActiveStackedTheme()

    var body: some View {
        VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
            HStack(alignment: .center, spacing: TVLayout.actionGap) {
                heading
                Spacer(minLength: TVLayout.actionGap)
                TVHeaderActionButton(title: "刷新连接", systemImage: "arrow.clockwise",
                                     minimumWidth: TVLayout.connectionActionWidth, action: refresh)
                    .focused($focusedAction, equals: .refresh)
                    .accessibilityIdentifier("tv.nas.refresh")
                    .disabled(!allowsNetworkActions)
                if !dashboard.orderedDiagnostics.isEmpty {
                    TVHeaderActionButton(title: showDiagnosticsDetail ? "收起诊断" : "加载诊断",
                                         systemImage: showDiagnosticsDetail ? "chevron.up" : "list.bullet.rectangle",
                                         minimumWidth: TVLayout.connectionActionWidth) {
                        showDiagnosticsDetail.toggle()
                    }
                    .focused($focusedAction, equals: .diagnostics)
                    .accessibilityIdentifier("tv.nas.toggleDiagnostics")
                    .accessibilityAddTraits(showDiagnosticsDetail ? .isSelected : [])
                }
            }
            .focusSection()
            VStack(alignment: .leading, spacing: TVLayout.sectionHeadingGap) {
                HStack(spacing: TVLayout.gap) {
                    TVConnectionStatusBadge(title: dashboard.connectionStatus.title, status: dashboard.connectionStatus)
                    Spacer(minLength: 0)
                    if isLaunchpadDetail, dashboard.connectionStatus.reachable,
                       dashboard.diagnosticsByStage[.systemInfo]?.outcome == .ok {
                        HStack(spacing: TVLayout.labelGap) {
                            Text("nas.uptime", tableName: "P1")
                            Text(dashboard.status.uptimeText).monospacedDigit()
                        }
                        .font(TVType.caption).foregroundStyle(TVTheme.note)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("tv.nas.uptime")
                    }
                }
                if let error = dashboard.error { Text(error).font(TVType.caption).foregroundStyle(TVTheme.warningInk) }
                Divider()
                inlineTelemetryBar
                dsmDiagnosticsStrip
                if !dashboard.discovering && (!dashboard.discovery.warnings.isEmpty || dashboard.discoveryRefreshFailed) {
                    TVHeaderActionButton(title: "重试服务发现", systemImage: "arrow.clockwise") {
                        dashboard.retryDiscovery(client: client, expectedAccount: client.account) {
                            serviceSync.migrateLegacyVisibility(using: $0)
                        }
                    }
                    .disabled(!allowsNetworkActions)
                    .accessibilityIdentifier("tv.nas.retryDiscovery")
                }
            }
            .padding(TVLayout.cardInset).tvCardSurface(neutralBorder: true)
            if showDiagnosticsDetail, !dashboard.orderedDiagnostics.isEmpty {
                TVDSMDiagnosticsList(dashboard: dashboard)
            }
        }
        .defaultFocus($focusedAction, dashboard.orderedDiagnostics.isEmpty ? .refresh : .diagnostics, priority: .userInitiated)
    }

    @ViewBuilder
    private var dsmDiagnosticsStrip: some View {
        let hasOptionalFailure = dashboard.hasCurrentBatchOptionalFailure
        if !dashboard.orderedDiagnostics.isEmpty {
            Divider()
            HStack(spacing: TVLayout.actionGap) {
                if dashboard.optionalMetricsLoading {
                    HStack(spacing: TVLayout.labelGap) {
                        ProgressView()
                        Text("批次 \(dashboard.currentBatchID)（\(dashboard.currentBatchKind.rawValue)）· 正在独立读取资源/存储可选项…")
                            .font(TVType.micro)
                            .foregroundStyle(TVTheme.note)
                    }
                } else if hasOptionalFailure {
                    Label("批次 \(dashboard.currentBatchID)（\(dashboard.currentBatchKind.rawValue)）· 部分可选项失败（已标失败与旧值）", systemImage: "exclamationmark.triangle")
                        .font(TVType.micro)
                        .foregroundStyle(TVTheme.warningInk)
                } else {
                    Label("批次 \(dashboard.currentBatchID)（\(dashboard.currentBatchKind.rawValue)）· 分阶段耗时已记录", systemImage: "gauge.with.dots.needle.33percent")
                        .font(TVType.micro)
                        .foregroundStyle(TVTheme.note)
                }
                Spacer()
                if allowsNetworkActions && hasOptionalFailure && !dashboard.optionalMetricsLoading && dashboard.status.reachable {
                    TVHeaderActionButton(title: "重试资源/存储", systemImage: "arrow.clockwise") {
                        dashboard.retryOptionalMetrics(client: client)
                    }
                    .accessibilityIdentifier("tv.nas.retryOptionalMetrics")
                }
            }
        }
    }

    private var inlineTelemetryBar: some View {
        let status = dashboard.status
        return HStack(spacing: 32) {
            inlineMetricPill(
                "CPU",
                symbol: "cpu",
                value: status.cpu,
                sourceBatchID: dashboard.utilizationBatchID,
                isStale: dashboard.utilizationIsStale,
                failureCode: dashboard.utilizationFailureCode
            )
            inlineMetricPill(
                "内存",
                symbol: "memorychip",
                value: status.memory,
                sourceBatchID: dashboard.utilizationBatchID,
                isStale: dashboard.utilizationIsStale,
                failureCode: dashboard.utilizationFailureCode
            )
            inlineMetricPill(
                "硬盘",
                symbol: "internaldrive",
                value: status.storage,
                sourceBatchID: dashboard.storageBatchID,
                isStale: dashboard.storageIsStale,
                failureCode: dashboard.storageFailureCode
            )
        }
    }

    @ViewBuilder private func inlineMetricPill(
        _ name: String,
        symbol: String,
        value: Double?,
        sourceBatchID: String?,
        isStale: Bool,
        failureCode: String?
    ) -> some View {
        let reading = value.flatMap { $0.isFinite ? min(100, max(0, $0)) : nil }
        let measurement = Text(reading.map { String(format: "%.0f%%", $0) } ?? "—")
            .font(TVType.body.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(isStale ? TVTheme.warningInk : .primary)
        let title = Label(name, systemImage: symbol)
            .font(TVType.caption.weight(.medium))
            .foregroundStyle(TVTheme.note)
        let track = GeometryReader { geometry in
            Capsule().fill(TVTheme.separator).overlay(alignment: .leading) {
                Capsule().fill(failureCode != nil || isStale ? TVTheme.warningInk : TVTheme.accent)
                    .frame(width: geometry.size.width * ((reading ?? 0) / 100))
            }
        }
        .frame(height: stacked.isActive ? 4 : 5)
        .accessibilityHidden(true)
        if stacked.isActive {
            VStack(alignment: .leading, spacing: 10) {
                HStack { title; Spacer(); measurement }
                track
                metricSourceNote(value: reading, sourceBatchID: sourceBatchID, isStale: isStale, failureCode: failureCode)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("tv.launchpad.stack.metric." + symbol)
        } else {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(TVType.caption)
                    .foregroundStyle(TVTheme.accent)
                Text(name)
                    .font(TVType.caption.weight(.medium))
                    .foregroundStyle(TVTheme.note)
                measurement
                metricSourceNote(value: reading, sourceBatchID: sourceBatchID, isStale: isStale, failureCode: failureCode)
                track
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func metricSourceNote(value: Double?, sourceBatchID: String?, isStale: Bool, failureCode: String?) -> some View {
        if let failureCode {
            Text(value != nil ? "旧值(\(sourceBatchID ?? "-")) · 失败 \(failureCode)" : "失败 \(failureCode)")
                .font(TVType.micro)
                .foregroundStyle(TVTheme.warningInk)
                .lineLimit(1)
        } else if isStale, let sourceBatchID {
            Text("旧值·\(sourceBatchID)")
                .font(TVType.micro)
                .foregroundStyle(TVTheme.warningInk)
                .lineLimit(1)
        }
    }
}

struct TVNASFiles: View {
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    @Environment(\.dismiss) private var dismiss
    private var stacked = TVActiveStackedTheme()
    @FocusState private var focusedFile: String?
    @FocusState private var closeInfoFocused: Bool
    @State private var loadedRequest: RequestID?
    @State private var lastFocusedFile: String?
    let client: TVDSMClient
    let path: String
    let title: String
    @State private var files: [TVNASFile] = []
    @State private var loading = true
    @State private var error: String?
    @State private var reload = UUID()
    @State private var hasMore = false
    @State private var offset = 0
    @State private var loadMore: Task<Void, Never>?
    @State private var search = ""
    @State private var playback: TVNASFile?
    @State private var audioPlayback: TVAudioPresentation?
    @State private var pendingAudioResume: (file: TVNASFile, position: Double)?
    @State private var information: TVNASFile?

    private struct TVAudioPresentation: Identifiable {
        let id = UUID()
        let requests: [TVAudioTrackRequest]
        let startingIndex: Int
    }
    @State private var sort = TVNASFileSort.name
    @State private var ascending = true
    @State private var total: Int?
    @State private var showingSort = false
    private struct RequestID: Equatable {
        let reload: UUID
        let sort: TVNASFileSort
        let ascending: Bool
    }
    private var requestID: RequestID { RequestID(reload: reload, sort: sort, ascending: ascending) }
    private var query: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var visibleFiles: [TVNASFile] { files.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) } }
    var body: some View {
        Group {
            if stacked.isActive {
                VStack(alignment: .leading, spacing: 18) {
                    fileHeader
                    HStack(alignment: .top, spacing: TVLayout.gap) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) { fileRows }
                        }
                            .frame(maxWidth: information == nil ? .infinity : 620)
                            .focusSection()

                        if let information {
                            VStack(alignment: .leading, spacing: 16) {
                                Button { closeFileInformation() } label: {
                                    Label("关闭", systemImage: "xmark")
                                        .padding(.horizontal, 20).frame(minHeight: 64)
                                }
                                .buttonStyle(TVStackedRowStyle())
                                .focused($closeInfoFocused)
                                .onMoveCommand { direction in
                                    if direction == .left { restoreFileFocus(information.path) }
                                }
                                .accessibilityIdentifier("tv.files.information.close")
                                TVPageHeading(title: "文件信息", subtitle: information.name)
                                TVNASFileInformationRows(file: information, focusable: false)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .focusSection()
                        }
                    }
                }
                .tvPageInsets()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        fileHeader
                        fileRows
                    }
                    .padding(.horizontal, 80).padding(.top, TVLayout.pageTop).padding(.bottom, 70)
                }
            }
        }
        .tvPageTheme(continuousCanvas: true)
        .onExitCommand {
            if stacked.isActive && information != nil { closeFileInformation() }
            else { dismiss() }
        }
        .task(id: requestID) {
            let generation = requestID
            if stacked.isActive, loadedRequest == generation {
                restoreFileFocus()
                return
            }
            loadMore?.cancel(); loading = true; error = nil; hasMore = false; files = []; offset = 0; total = nil
            defer { if generation == requestID { loading = false } }
            do {
                let page = try await client.files(path: path, sort: generation.sort, ascending: generation.ascending); try Task.checkCancellation()
                guard generation == requestID else { return }
                append(page)
                loadedRequest = generation
            } catch { if !Task.isCancelled && generation == requestID { self.error = nasError(error) } }
        }
        .onDisappear { loadMore?.cancel() }
        .fullScreenCover(item: $playback) { file in
            TVNASPlayerView(
                client: client,
                file: file,
                siblingSubtitles: matchingSubtitles(for: file),
                folderFiles: visibleFiles
            )
        }
        .fullScreenCover(item: $audioPlayback) { payload in
            TVAudioPlayerView(requests: payload.requests, startingIndex: payload.startingIndex, client: client)
        }
        .confirmationDialog(
            pendingAudioResume?.file.name ?? "",
            isPresented: Binding(
                get: { pendingAudioResume != nil },
                set: { if !$0 { pendingAudioResume = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pending = pendingAudioResume {
                Button("继续播放（\(audioResumeClock(pending.position))）") {
                    pendingAudioResume = nil
                    startAudioPlayback(for: pending.file, fromBeginning: false)
                }
                Button("从头播放") {
                    pendingAudioResume = nil
                    startAudioPlayback(for: pending.file, fromBeginning: true)
                }
                Button("取消", role: .cancel) {
                    pendingAudioResume = nil
                }
            }
        }
        .fullScreenCover(item: Binding(
            get: { stacked.isActive ? nil : information },
            set: { information = $0 }
        )) { file in TVNASFileInformation(file: file) }
        .onChange(of: focusedFile) { value in
            if stacked.isActive, let value { lastFocusedFile = value }
        }
        .fullScreenCover(isPresented: $showingSort) {
            TVNASFileSortOptions(sort: $sort, ascending: $ascending, sharedFolders: path == "/")
        }
    }
    @ViewBuilder private var fileHeader: some View {
        HStack(alignment: .bottom, spacing: 18) {
            TVPageHeading(title: title, subtitle: path == "/" ? "共享文件夹" : path)
            Spacer()
            if let audioHost {
                TVAudioNowPlayingHeaderButton(host: audioHost)
            }
            Text(total.map { "已加载 \(files.count) / \($0) 项" } ?? "已加载 \(files.count) 项")
                .font(TVType.caption).monospacedDigit().foregroundStyle(TVTheme.note)
        }
        HStack(spacing: 24) {
            TextField("筛选已加载的文件", text: $search)
                .font(TVType.body)
                .accessibilityIdentifier("tv.files.filter")
            TVHeaderActionButton(title: sort.title + (ascending ? "升序" : "降序"), systemImage: "arrow.up.arrow.down") {
                showingSort = true
            }
            .accessibilityIdentifier("tv.files.sort")
            TVHeaderActionButton(title: "刷新", systemImage: "arrow.clockwise") {
                reload = UUID()
            }
            .disabled(loading)
            .accessibilityIdentifier("tv.files.refresh")
        }.focusSection()
        Text(hasMore ? "筛选仅限已加载项目；继续加载可查看其余文件。长按项目可查看文件信息。" : "长按项目可查看文件信息；视频与音乐可直接播放。")
            .font(TVType.caption).foregroundStyle(TVTheme.note)
        if loading { ProgressView("正在加载文件") }
        if let error {
            Text(error).foregroundStyle(.red)
            TVFormActionButton(title: "重试", systemImage: "arrow.clockwise") { reload = UUID() }
        }
    }

    @ViewBuilder private var fileRows: some View {
        LazyVStack(spacing: stacked.isActive ? 2 : 14) {
            ForEach(visibleFiles) { file in
                Group {
                    if file.isdir {
                        NavigationLink { TVNASFiles(client: client, path: file.path, title: file.name) }
                            label: { fileRow(file) }
                    } else {
                        Button {
                            if file.isAudio {
                                if let saved = TVAudioFolderQueueBuilder.savedResume(for: file, client: client) {
                                    pendingAudioResume = (file, saved.position)
                                } else {
                                    startAudioPlayback(for: file, fromBeginning: false)
                                }
                            } else if file.isMedia {
                                playback = file
                            } else {
                                showFileInformation(file)
                            }
                        } label: { fileRow(file) }
                    }
                }
                .modifier(TVFileRowStyle(stacked: stacked.isActive, selected: information?.path == file.path) {
                    if information != nil { closeInfoFocused = true }
                })
                .focused($focusedFile, equals: file.path)
                .accessibilityIdentifier("tv.files.item." + file.path)
                .contextMenu { Button("文件信息", systemImage: "info.circle") { showFileInformation(file) } }
            }
        }
        if !loading && files.isEmpty && error == nil { Text("目录为空。").foregroundStyle(TVTheme.note) }
        if !loading && !files.isEmpty && !query.isEmpty && visibleFiles.isEmpty {
            Text(hasMore ? "已加载项目中没有匹配项，可继续加载。" : "当前目录没有匹配的文件。")
                .foregroundStyle(TVTheme.note).accessibilityIdentifier("tv.files.noMatches")
        }
        if hasMore {
            TVFormActionButton(title: loading ? "正在加载…" : "加载更多", systemImage: "arrow.down.circle") {
                loading = true; error = nil
                let generation = requestID
                loadMore = Task {
                    defer { if generation == requestID { loading = false } }
                    do {
                        let page = try await client.files(path: path, offset: offset, sort: generation.sort, ascending: generation.ascending); try Task.checkCancellation()
                        guard generation == requestID else { return }
                        append(page)
                    } catch { if !Task.isCancelled && generation == requestID { self.error = nasError(error) } }
                }
            }.disabled(loading).accessibilityIdentifier("tv.files.more")
        }
    }

    private func showFileInformation(_ file: TVNASFile) {
        information = file
        guard stacked.isActive else { return }
        lastFocusedFile = file.path
        Task { @MainActor in
            await Task.yield()
            if information?.path == file.path { closeInfoFocused = true }
        }
    }

    private func closeFileInformation() {
        let path = information?.path
        information = nil
        restoreFileFocus(path)
    }

    private func restoreFileFocus(_ path: String? = nil) {
        guard let target = path ?? lastFocusedFile, visibleFiles.contains(where: { $0.path == target }) else { return }
        Task { @MainActor in
            await Task.yield()
            focusedFile = target
        }
    }

    private func fileRow(_ file: TVNASFile) -> some View {
        HStack(spacing: 22) {
            Image(systemName: file.isdir ? "folder.fill" : (file.isAudio ? "music.note" : (file.isMedia ? "play.rectangle.fill" : "doc")))
                .font(.system(size: 28)).foregroundStyle(file.isdir ? TVTheme.accent : Color.secondary)
                .frame(width: 58, height: 58).background(TVTheme.separator, in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 6) {
                Text(file.name).font(TVType.body.weight(.medium)).lineLimit(2)
                if let modified = file.modifiedAt {
                    Text(modified, format: .dateTime.year().month().day().hour().minute()).font(TVType.caption).foregroundStyle(.secondary)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            Text(file.isdir ? "文件夹" : file.formattedSize).font(TVType.caption).foregroundStyle(.secondary)
            Image(systemName: stacked.isActive && information?.path == file.path ? "checkmark"
                  : file.isdir ? "chevron.right" : (file.isMedia ? "play.fill" : "info.circle"))
                .font(TVType.micro).foregroundStyle(.secondary).frame(width: 24)
        }.padding(.horizontal, 24).padding(.vertical, stacked.isActive ? 9 : 15)
    }
    private func matchingSubtitles(for file: TVNASFile) -> [TVNASFile] {
        let nonDirs = files.filter { !$0.isdir }
        let matchedPaths = SidecarSubtitleMatcher.matchingPaths(videoPath: file.path, candidates: nonDirs.map(\.path))
        let byPath = Dictionary(uniqueKeysWithValues: nonDirs.map { ($0.path, $0) })
        return matchedPaths.compactMap { byPath[$0] }
    }

    private func startAudioPlayback(for file: TVNASFile, fromBeginning: Bool) {
        let tapUptimeNs = DispatchTime.now().uptimeNanoseconds
        let built = TVAudioFolderQueueBuilder.build(
            from: visibleFiles,
            selected: file,
            client: client,
            playFromBeginning: fromBeginning
        )
        if let audioHost {
            audioHost.open(
                requests: built.requests,
                startingIndex: built.startingIndex,
                client: client,
                sourceTitle: title,
                launchOrigin: "folderFile",
                tapUptimeNs: tapUptimeNs
            )
        } else {
            audioPlayback = TVAudioPresentation(requests: built.requests, startingIndex: built.startingIndex)
        }
    }

    private func audioResumeClock(_ seconds: Double) -> String {
        let n = Int(seconds.isFinite ? max(0, seconds) : 0)
        return n >= 3600
            ? String(format: "%d:%02d:%02d", n / 3600, (n / 60) % 60, n % 60)
            : String(format: "%02d:%02d", (n / 60) % 60, n % 60)
    }

    private func append(_ page: TVNASFilePage) {
        var seen = Set(files.map(\.path))
        files += page.items.filter { seen.insert($0.path).inserted }
        offset += page.items.count
        total = page.total.flatMap { $0 >= 0 ? $0 : nil }
        hasMore = page.total.map { offset < $0 } ?? (page.items.count == 100)
        if page.items.isEmpty { hasMore = false }
    }
}

private struct TVFileRowStyle: ViewModifier {
    let stacked: Bool
    let selected: Bool
    let moveRight: () -> Void

    @ViewBuilder func body(content: Content) -> some View {
        if stacked {
            content.buttonStyle(TVStackedRowStyle(selected: selected))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .onMoveCommand { direction in if direction == .right { moveRight() } }
        } else {
            content.buttonStyle(TVTileStyle())
        }
    }
}

private struct TVNASFileSortOptions: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var sort: TVNASFileSort
    @Binding var ascending: Bool
    let sharedFolders: Bool
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .top) {
                    TVPageHeading(title: "文件排序", subtitle: "按所选顺序重新读取整个目录")
                    Spacer()
                    MediaNavigationActionButton(Text("关闭"), accent: TVTheme.accent) { dismiss() }
                        .accessibilityIdentifier("tv.files.sort.close")
                }.focusSection()
                Text("排序方式").font(TVType.section)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 24) {
                    ForEach(TVNASFileSort.allCases.filter { !sharedFolders || $0 == .name || $0 == .modified }) { option in
                        Button { sort = option; dismiss() } label: {
                            Label(option.title, systemImage: option == sort ? "checkmark.circle.fill" : "circle")
                                .font(TVType.body).frame(maxWidth: .infinity, alignment: .leading).padding(24)
                        }.buttonStyle(TVTileStyle()).accessibilityIdentifier("tv.files.sort." + option.rawValue)
                    }
                }
                Text("顺序").font(TVType.section)
                HStack(spacing: 24) {
                    Button { ascending = true; dismiss() } label: {
                        Label("升序", systemImage: ascending ? "checkmark.circle.fill" : "circle")
                            .frame(maxWidth: .infinity, alignment: .leading).padding(22)
                    }
                    .buttonStyle(TVTileStyle())
                    .accessibilityIdentifier("tv.files.sort.ascending")
                    Button { ascending = false; dismiss() } label: {
                        Label("降序", systemImage: !ascending ? "checkmark.circle.fill" : "circle")
                            .frame(maxWidth: .infinity, alignment: .leading).padding(22)
                    }
                    .buttonStyle(TVTileStyle())
                    .accessibilityIdentifier("tv.files.sort.descending")
                }.font(TVType.body)
            }.tvPageInsets()
        }.tvPageTheme(continuousCanvas: true).tvNavigationBack().onExitCommand { dismiss() }
    }
}

private struct TVNASFileInformation: View {
    @Environment(\.dismiss) private var dismiss
    let file: TVNASFile
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .top, spacing: 24) {
                    TVPageHeading(title: "文件信息", subtitle: file.name)
                    Spacer()
                    MediaNavigationActionButton(Text("关闭"), accent: TVTheme.accent) { dismiss() }
                        .accessibilityIdentifier("tv.files.information.close")
                }.focusSection()
                TVNASFileInformationRows(file: file)
            }.tvPageInsets()
        }.tvContinuousInformationPage().tvNavigationBack().onExitCommand { dismiss() }
            .accessibilityIdentifier("tv.files.information")
    }
}

private struct TVNASFileInformationRows: View {
    let file: TVNASFile
    var focusable = true

    var body: some View {
        TVInformationCard(rows: [
            ("类型", file.kindDescription),
            ("路径", file.path),
            ("大小", file.isdir ? "未统计文件夹内容" : file.formattedSize),
            ("修改时间", file.modifiedAt?.formatted(date: .abbreviated, time: .shortened) ?? "未提供"),
        ], acceptsFocus: focusable)
        if !file.isdir && !file.isMedia {
            Text("此类型暂未提供电视端预览，可在 iPhone 或 iPad 上继续查看。")
                .font(TVType.caption).foregroundStyle(TVTheme.note)
        }
    }
}

private func nasError(_ error: Error) -> String {
    let resolved = TVDSMClient.unwrapError(error)
    if (resolved as? URLError)?.code == .timedOut { return "NAS 请求超时，请稍后重试。" }
    return (resolved as? TVDSMError)?.localizedDescription
        ?? (resolved as? TVClientError)?.localizedDescription
        ?? "无法连接 NAS，请检查地址和网络后重试。"
}

enum TVVideoFolderQueueBuilder {
    @MainActor
    static func build(
        from files: [TVNASFile],
        selected: TVNASFile,
        fallbackSubtitles: [TVNASFile] = [],
        client: TVDSMClient
    ) -> (items: [TVVideoPlaybackQueueItem], startingIndex: Int) {
        let videos = files.filter { !$0.isdir && $0.isMedia && !$0.isAudio }
        guard videos.count > 1, let startIndex = videos.firstIndex(where: { $0.path == selected.path }) else {
            return ([TVVideoPlaybackQueueItem(
                stableID: selected.path,
                title: selected.name,
                adapter: .file(client: client, file: selected, subtitleFiles: fallbackSubtitles)
            )], 0)
        }
        let nonDirs = files.filter { !$0.isdir }
        let byPath = Dictionary(nonDirs.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        let candidatePaths = nonDirs.map(\.path)
        let items = videos.map { entry in
            let matchedPaths = SidecarSubtitleMatcher.matchingPaths(videoPath: entry.path, candidates: candidatePaths)
            let subtitles = matchedPaths.compactMap { byPath[$0] }
            let resolvedSubtitles = subtitles.isEmpty && entry.path == selected.path ? fallbackSubtitles : subtitles
            return TVVideoPlaybackQueueItem(
                stableID: entry.path,
                title: entry.name,
                adapter: .file(client: client, file: entry, subtitleFiles: resolvedSubtitles)
            )
        }
        return (items, startIndex)
    }
}

struct TVNASPlayerView: View {
    @Environment(\.dismiss) private var dismiss
    let client: TVDSMClient
    let file: TVNASFile
    var siblingSubtitles: [TVNASFile] = []
    var folderFiles: [TVNASFile] = []
    var body: some View {
        let queue = TVVideoFolderQueueBuilder.build(
            from: folderFiles,
            selected: file,
            fallbackSubtitles: siblingSubtitles,
            client: client
        )
        if queue.items.count > 1 {
            TVUnifiedPlaybackView(items: queue.items, startingIndex: queue.startingIndex) { dismiss() }
        } else {
            TVUnifiedPlaybackView(source: .file(client: client, file: file, subtitleFiles: siblingSubtitles)) { dismiss() }
        }
    }
}

private final class TVExternalSubtitleDataSource: SubtitleDataSouce {
    let infos: [any SubtitleInfo]

    init(tracks: [TVExternalSubtitleTrack]) {
        infos = tracks.enumerated().map { offset, track in
            URLSubtitleInfo(
                subtitleID: String(10_000 + offset),
                name: "外挂 · " + track.title,
                url: track.url
            )
        }
    }
}

/// Reuses the device-file KS renderer. Source authentication and lifetime are
/// owned by NetworkMedia; no NAS account or credential reaches the decoder.
private struct TVNetworkLibraryPlayer: View {
    let source: NetworkMediaPlaybackSource
    let close: () -> Void
    var body: some View {
        TVUnifiedPlaybackView(source: .network(source), close: close)
    }
}

/// Translates decoder actions into the same model contract used by Jellyfin.
/// It owns no buttons, panels, gestures or source credentials.
@MainActor final class TVKSPlaybackControls: ObservableObject, TVPlaybackControlling {
    let coordinator = KSVideoPlayer.Coordinator()
    @Published private(set) var seconds = 0.0
    @Published private(set) var duration = 0.0
    @Published private(set) var playing = true
    @Published private(set) var muted = false
    @Published private(set) var rate: Float = 1
    @Published private(set) var audio: [TVPlayerControlsModel.Track] = []
    @Published private(set) var subtitles: [TVPlayerControlsModel.Track] = []
    @Published private(set) var selectedAudio = -1
    @Published private(set) var selectedSubtitle = -1
    @Published private(set) var chapters: [PlaybackChapter] = []
    @Published private(set) var isSynchronizingTracks = false
    @Published var pictureMode: VideoPictureMode = .fit
    @Published private(set) var subtitlePreferences = TVSubtitlePreferences.load()
    var fillsScreen: Bool {
        get { pictureMode == .fill }
        set { pictureMode = newValue ? .fill : .fit }
    }
    var canDisableSubtitles: Bool { !subtitles.isEmpty || coordinator.subtitleModel.selectedSubtitleInfo != nil }
    var onReady: (() -> Void)?
    private var timer: AnyCancellable?
    private var seekState = PlaybackSeekState()
    private var waitingForBitmapPreroll = false
    #if DEBUG
    private var audioClockProbe: (generation: Int, previous: TimeInterval, sampledAt: TimeInterval, deadline: TimeInterval)?
    #endif
    private var pausedSubtitlePosition: (time: TimeInterval, token: String)?
    private var pendingSeek: Double? { seekState.pendingTarget }
    var seekGeneration: Int { seekState.generation }
    private var externalTracks: [TVExternalSubtitleTrack] = []
    private var preferredAudioTrackID: Int?
    private var preferredSubtitleTrackID: Int?
    private var preferredSubtitlesDisabled = false
    private var didApplySavedTracks = false
    private var fallbackDuration: Double?
    private var serverChapters: [PlaybackChapter] = []

    init() {
        KSOptions.firstPlayerType = KSMEPlayer.self
        applySubtitleAppearance(subtitlePreferences)
    }

    func configureDuration(_ duration: Double?) {
        if let duration, duration.isFinite, duration > 0 {
            fallbackDuration = duration
            if self.duration <= 0 { self.duration = duration }
        } else {
            fallbackDuration = nil
        }
    }

    func configureChapters(_ chapters: [PlaybackChapter]) {
        serverChapters = chapters
        let normalized = PlaybackChapterCatalogPolicy.normalize(
            chapters,
            totalDuration: fallbackDuration ?? (duration > 0 ? duration : nil)
        )
        if self.chapters != normalized {
            self.chapters = normalized
        }
    }

    func configureSubtitles(external: [TVExternalSubtitleTrack]) {
        externalTracks = external
        didApplySavedTracks = false
        subtitlePreferences = TVSubtitlePreferences.load()
        applySubtitleAppearance(subtitlePreferences)
    }

    func updateSubtitlePreferences(_ next: TVSubtitlePreferences) {
        if next.delaySeconds != subtitlePreferences.delaySeconds { pausedSubtitlePosition = nil }
        subtitlePreferences = next
        next.save()
        applySubtitleAppearance(next)
    }

    private func applySubtitleAppearance(_ prefs: TVSubtitlePreferences) {
        SubtitleModel.textFontSize = CGFloat(prefs.sizePreset.tvFontSize)
        var position = SubtitleModel.textPosition
        position.verticalAlign = .bottom
        position.verticalMargin = CGFloat(prefs.verticalPosition.verticalMargin)
        SubtitleModel.textPosition = position
        coordinator.subtitleModel.subtitleDelay = prefs.delaySeconds
    }

    func restoreIntent(playing: Bool, muted: Bool, rate: Float, fillsScreen: Bool) {
        restoreIntent(playing: playing, muted: muted, rate: rate, pictureMode: fillsScreen ? .fill : .fit)
    }

    func restoreIntent(
        playing: Bool,
        muted: Bool,
        rate: Float,
        pictureMode: VideoPictureMode,
        preferredAudioTrackID: Int? = nil,
        preferredSubtitleTrackID: Int? = nil,
        preferredSubtitlesDisabled: Bool = false,
        usesInitialEmbeddedSelection: Bool = false
    ) {
        self.playing = playing; self.muted = muted; self.rate = rate; self.pictureMode = pictureMode
        self.preferredAudioTrackID = preferredAudioTrackID
        self.preferredSubtitleTrackID = preferredSubtitleTrackID
        self.preferredSubtitlesDisabled = preferredSubtitlesDisabled
        didApplySavedTracks = false
        coordinator.onStateChanged = { [weak self] layer, state in
            guard let self else { return }
            if self.coordinator.playerLayer === layer, state == .paused || state.isPlaying {
                self.syncPlaybackIntent(from: layer)
            }
            if state.isPlaying { self.pausedSubtitlePosition = nil }
            guard state == .readyToPlay else { return }
            let player = layer.player
            layer.options.embeddedSubtitleFrameDecoded = { [weak self, weak layer, weak player] trackID in
                Task { @MainActor [weak self, weak layer, weak player] in
                    guard let self, let layer, let player, layer.player === player,
                          (self.coordinator.subtitleModel.selectedSubtitleInfo as? FFmpegAssetTrack)?.trackID == trackID else { return }
                    self.refreshPausedBitmap(on: layer, at: self.pausedSubtitlePosition?.time ?? player.currentPlaybackTime)
                }
            }
            layer.player.isMuted = self.muted
            layer.player.playbackRate = self.rate
            self.coordinator.isMuted = self.muted
            self.coordinator.videoContentMode = self.pictureMode.ksContentMode
            if !self.externalTracks.isEmpty {
                let source = TVExternalSubtitleDataSource(tracks: self.externalTracks)
                self.coordinator.subtitleModel.addSubtitle(dataSouce: source)
                self.externalTracks = []
            }
            self.applySubtitleAppearance(self.subtitlePreferences)
            if !self.didApplySavedTracks {
                self.didApplySavedTracks = true
                if let audioID = self.preferredAudioTrackID {
                    self.selectAudio(audioID)
                }
                if self.preferredSubtitlesDisabled {
                    self.selectSubtitle(-1)
                } else if let subID = self.preferredSubtitleTrackID, subID >= 10_000,
                          self.coordinator.subtitleModel.subtitleInfos.contains(where: { $0.subtitleID == String(subID) }) {
                    self.selectSubtitle(subID)
                } else if usesInitialEmbeddedSelection,
                          let embedded = player.tracks(mediaType: .subtitle).first(where: { $0.isEnabled }) as? any SubtitleInfo {
                    self.coordinator.subtitleModel.selectedSubtitleInfo = embedded
                } else if !usesInitialEmbeddedSelection, let subID = self.preferredSubtitleTrackID {
                    self.selectSubtitle(subID)
                } else if self.coordinator.subtitleModel.selectedSubtitleInfo == nil,
                          let firstExternal = self.coordinator.subtitleModel.subtitleInfos.first(where: { (Int($0.subtitleID) ?? -1) >= 10_000 }),
                          let extID = Int(firstExternal.subtitleID) {
                    self.selectSubtitle(extID)
                }
            }
            // pause() also clears the layer's autoplay flag before readyToPlay
            // proceeds, so a paused replacement cannot briefly resume itself.
            if !self.playing { layer.pause() }
            self.onReady?()
        }
    }
    func start() {
        guard timer == nil else { return }
        timer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect().sink { [weak self] _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        refresh()
    }
    func stop() {
        timer?.cancel(); timer = nil; seekState.invalidate(); fallbackDuration = nil
        serverChapters = []
        chapters = []
        #if DEBUG
        audioClockProbe = nil
        #endif
        isSynchronizingTracks = false
        waitingForBitmapPreroll = false
        pausedSubtitlePosition = nil
        coordinator.subtitleModel.endSeek()
        coordinator.playerLayer?.pause(); coordinator.resetPlayer(); onReady = nil
    }
    private func syncPlaybackIntent(from layer: KSPlayerLayer) {
        if playing != layer.wantsPlayback { playing = layer.wantsPlayback }
    }

    private func refresh() {
        guard let layer = coordinator.playerLayer else { return }
        if layer.state == .paused || layer.state.isPlaying { syncPlaybackIntent(from: layer) }
        let player = layer.player
        let t = player.currentPlaybackTime, d = player.duration
        #if DEBUG
        let now = CACurrentMediaTime()
        if let probe = audioClockProbe, probe.generation == seekGeneration, now < probe.deadline, t.isFinite,
           t >= probe.previous + 0.24 || now - probe.sampledAt >= 0.5 {
            let native = layer.options.diagnosticNativeSeek
            layer.options.seekDiagnostic?("playbackClock", ["generation": String(probe.generation), "time": String(t),
                "id": native?.generation == probe.generation ? native?.id ?? "-" : "-",
                "previous": String(probe.previous), "videoPTS": layer.options.lastDiagnosticVideoPTS.map { String($0) } ?? "-",
                "state": String(describing: player.playbackState), "pending": String(pendingSeek != nil)])
            audioClockProbe?.previous = t
            audioClockProbe?.sampledAt = now
        }
        #endif
        if pendingSeek == nil, t.isFinite { seconds = max(0, t) }
        let fallback = (fallbackDuration ?? 0).isFinite ? max(0, fallbackDuration ?? 0) : 0
        duration = (d.isFinite && d > 0) ? d : fallback
        muted = player.isMuted; rate = coordinator.playbackRate
        let tracks = player.tracks(mediaType: .audio)
        audio = tracks.enumerated().map { offset, track in
            let name = track.name.trimmingCharacters(in: .whitespacesAndNewlines)
            return TVPlayerControlsModel.Track(id: Int(track.trackID), name: "音轨 \(offset + 1)" + (name.isEmpty ? "" : " · " + name))
        }
        subtitles = coordinator.subtitleModel.subtitleInfos.compactMap { info in
            guard let id = Int(info.subtitleID) else { return nil }
            return TVPlayerControlsModel.Track(id: id, name: info.name)
        }
        if !isSynchronizingTracks {
            selectedAudio = tracks.first(where: { $0.isEnabled }).map { Int($0.trackID) } ?? -1
            selectedSubtitle = coordinator.subtitleModel.selectedSubtitleInfo.flatMap { Int($0.subtitleID) } ?? -1
        }
        if player.isReadyToPlay {
            let embedded = player.chapters.map {
                PlaybackChapter(title: $0.title, startSeconds: $0.start, endSeconds: $0.end)
            }
            let normalized = PlaybackChapterCatalogPolicy.normalize(
                serverChapters + embedded,
                totalDuration: duration > 0 ? duration : fallbackDuration
            )
            if chapters != normalized {
                chapters = normalized
            }
        }
    }
    func toggle() {
        guard let layer = coordinator.playerLayer else { return }
        pausedSubtitlePosition = nil
        // MediaRemote can change native intent before SwiftUI has refreshed.
        let hasNativeIntent = layer.state == .paused || layer.state.isPlaying
        let shouldPlay = layer.state == .playedToTheEnd || !(hasNativeIntent ? layer.wantsPlayback : playing)
        playing = shouldPlay
        #if DEBUG
        layer.options.seekDiagnostic?("playIntent", ["generation": String(seekGeneration), "play": String(shouldPlay),
            "pending": String(pendingSeek != nil), "nativeState": String(describing: layer.player.playbackState),
            "clock": String(layer.player.currentPlaybackTime), "videoPTS": layer.options.lastDiagnosticVideoPTS.map(String.init(describing:)) ?? "-"])
        #endif
        if shouldPlay { layer.play() } else { layer.pause() }
        refresh()
    }
    func toggleMute() { coordinator.isMuted.toggle(); refresh() }
    func seek(delta: Double) {
        guard let layer = coordinator.playerLayer else { return }
        let allowUnbounded = duration <= 0 && layer.player.seekable
        guard let target = seekState.target(relative: delta, clock: layer.player.currentPlaybackTime,
                  fallback: seconds, duration: duration, allowUnboundedWhenUnknown: allowUnbounded) else { return }
        seekToAbsolute(target, on: layer)
    }

    func seek(toSeconds rawSeconds: Double) {
        guard let layer = coordinator.playerLayer, rawSeconds.isFinite else { return }
        seekToAbsolute(max(0, rawSeconds), on: layer)
    }
    private func refreshPausedBitmap(on layer: KSPlayerLayer, at seconds: TimeInterval) {
        guard coordinator.playerLayer === layer, !layer.wantsPlayback, pendingSeek == nil, !waitingForBitmapPreroll,
              seconds.isFinite, seconds >= 0,
              let track = coordinator.subtitleModel.selectedSubtitleInfo as? FFmpegAssetTrack,
              track.isImageSubtitle else { return }
        querySubtitle(on: layer, at: seconds)
    }

    private func querySubtitle(on layer: KSPlayerLayer, at time: TimeInterval) {
        let model = coordinator.subtitleModel
        let changed = model.subtitle(currentTime: time)
        #if DEBUG
        let selected = model.selectedSubtitleInfo
        layer.options.seekDiagnostic?("subtitleQuery", ["generation": String(seekGeneration),
            "track": selected?.subtitleID ?? "-", "target": String(time),
            "lookupTime": String(time - (selected?.delay ?? 0) - model.subtitleDelay), "changed": String(changed),
            "bitmaps": model.parts.filter { $0.image != nil }.map { "\($0.start)..\($0.end)" }.joined(separator: ",")])
        #endif
    }
    func seekToAbsolute(_ absoluteSeconds: Double, on layer: KSPlayerLayer, synchronizingTracks: Bool = false,
                        reloadPausedBitmap: Bool = false, playingAudioTrackID: Int32? = nil) {
        let allowUnbounded = duration <= 0 && layer.player.seekable
        guard let request = seekState.begin(absolute: absoluteSeconds, duration: duration,
                  allowUnboundedWhenUnknown: allowUnbounded) else { return }
        if synchronizingTracks { isSynchronizingTracks = true }
        waitingForBitmapPreroll = reloadPausedBitmap && layer.player is KSMEPlayer
        coordinator.subtitleModel.beginSeek()
        if !reloadPausedBitmap {
            pausedSubtitlePosition = nil
            for case let track as FFmpegAssetTrack in layer.player.tracks(mediaType: .subtitle) {
                track.invalidatePausedImageSubtitle()
            }
        }
        seconds = request.target
        let native = layer.player
        #if DEBUG
        layer.options.seekDiagnosticGeneration = request.generation
        if layer.options.seekDiagnostic != nil, synchronizingTracks, !reloadPausedBitmap, layer.wantsPlayback {
            let now = CACurrentMediaTime()
            audioClockProbe = (request.generation, request.target, now, now + 20)
        }
        layer.options.seekDiagnostic?("seekRequested", ["generation": String(request.generation), "target": String(request.target),
            "tracks": String(synchronizingTracks), "pausedPGS": String(reloadPausedBitmap), "play": String(layer.wantsPlayback)])
        #endif
        PlaybackSeekCommandExecutor.submit(target: request.target,
            isCurrent: { [weak self, weak layer, weak native] in
                guard let self, let layer, let native else { return false }
                return self.coordinator.playerLayer === layer && layer.player === native
                    && self.seekState.owns(generation: request.generation)
            }, seek: { [weak layer] target, completion in
                guard let layer, layer.player.isReadyToPlay, layer.player.seekable else {
                    completion(false); return
                }
                if reloadPausedBitmap, let player = layer.player as? KSMEPlayer {
                    player.seekForPausedBitmapSubtitle(time: target, prerollReady: { [weak self, weak layer, weak player] in
                        guard let self, let layer, let player, self.coordinator.playerLayer === layer,
                              layer.player === player, self.seekGeneration == request.generation else { return }
                        self.waitingForBitmapPreroll = false
                        // The read head has crossed the target. A clear display set
                        // before it must win over an earlier, open-ended image.
                        if self.pendingSeek == nil {
                            self.coordinator.subtitleModel.endSeek()
                            self.refreshPausedBitmap(on: layer, at: target)
                        }
                    }, completion: completion)
                } else if let playingAudioTrackID, let player = layer.player as? KSMEPlayer {
                    player.seekForPlayingAudioSwitch(time: target, trackID: playingAudioTrackID, completion: completion)
                } else if !synchronizingTracks, !layer.wantsPlayback, let player = layer.player as? KSMEPlayer {
                    player.seekForPausedPreview(time: target, completion: completion)
                } else {
                    layer.seek(time: target, autoPlay: false, completion: completion)
                }
            }, willComplete: { [weak self] completed in
                guard let self else { return }
                if !completed { self.waitingForBitmapPreroll = false }
                if !self.waitingForBitmapPreroll { self.coordinator.subtitleModel.endSeek() }
                self.seekState.complete(generation: request.generation)
            }, restoreIntent: { [weak layer] in
                guard let layer else { return }
                if layer.wantsPlayback { layer.play() } else { layer.pause() }
            }, didComplete: { [weak self, weak layer] completed in
                guard let self, let layer else { return }
                self.isSynchronizingTracks = false
                if completed {
                    self.playing = layer.wantsPlayback
                    // Decode may have queued the display set while subtitle lookup
                    // was suspended. Pausing stops the normal progress callbacks.
                    self.refreshPausedBitmap(on: layer, at: request.target)
                }
                self.refresh()
                #if DEBUG
                layer.options.seekDiagnostic?("seekCompleted", ["generation": String(request.generation),
                    "success": String(completed), "clock": String(layer.player.currentPlaybackTime),
                    "nativeState": String(describing: layer.player.playbackState), "play": String(layer.wantsPlayback),
                    "selectedAudio": String(self.selectedAudio), "selectedSubtitle": String(self.selectedSubtitle)])
                #endif
            })
    }
    func restart() { seek(delta: -seconds) }
    func setRate(_ value: Float) {
        guard value.isFinite, value > 0 else { return }
        coordinator.playbackRate = value; refresh()
    }
    func selectAudio(_ index: Int) {
        guard let id = Int32(exactly: index), let layer = coordinator.playerLayer,
              let track = layer.player.tracks(mediaType: .audio).first(where: { $0.trackID == id }) else { return }
        guard !track.isEnabled else { return }
        #if DEBUG
        layer.options.seekDiagnostic?("audioSelected", ["track": String(id), "clock": String(layer.player.currentPlaybackTime),
            "pending": String(pendingSeek != nil), "play": String(layer.wantsPlayback)])
        #endif
        // Flush decoded audio packets via synchronized seek when supported so audio
        // switches immediately on MPEG-TS/ISO disc streams instead of lagging.
        if layer.player.isReadyToPlay, layer.player.seekable,
           (layer.player as? KSMEPlayer)?.selectAudioTrackForSeek(track) == true {
            let engineTime = layer.player.currentPlaybackTime
            let anchor = pendingSeek ?? (engineTime.isFinite && engineTime >= 0 ? engineTime : seconds)
            if anchor.isFinite, anchor >= 0 {
                seekToAbsolute(anchor, on: layer, synchronizingTracks: true,
                    playingAudioTrackID: layer.wantsPlayback && layer.options.prefersTimestampSeeking ? id : nil)
                refresh()
                return
            }
        }
        layer.player.select(track: track)
        refresh()
    }
    func selectSubtitle(_ index: Int) {
        guard let layer = coordinator.playerLayer else { return }
        let currentTime = layer.player.currentPlaybackTime
        let model = coordinator.subtitleModel
        #if DEBUG
        layer.options.seekDiagnostic?("subtitleSelected", ["track": String(index), "clock": String(currentTime),
            "submittedVideoPTS": layer.options.lastDiagnosticVideoPTS.map { String($0) } ?? "-",
            "pending": String(pendingSeek != nil), "play": String(layer.wantsPlayback)])
        #endif
        if !layer.wantsPlayback, pendingSeek == nil, !waitingForBitmapPreroll, currentTime.isFinite, currentTime >= 0 {
            if pausedSubtitlePosition == nil { pausedSubtitlePosition = (currentTime, UUID().uuidString) }
            if let position = pausedSubtitlePosition {
                model.rememberPausedImageSubtitle(currentTime: position.time, token: position.token)
            }
        }
        let tracks = layer.player.tracks(mediaType: .subtitle)
        if index == -1 {
            model.selectedSubtitleInfo = nil
            for track in tracks { track.isEnabled = false }
            refresh()
            return
        }
        let target = Int32(exactly: index).flatMap { id in tracks.first(where: { $0.trackID == id }) }
        let info = model.subtitleInfos.first(where: { $0.subtitleID == String(index) }) ?? (target as? any SubtitleInfo)
        let returningBitmap = target?.isImageSubtitle == true && target?.isEnabled == false
        let pausedPosition = layer.wantsPlayback ? nil : pausedSubtitlePosition
        let lookupTime = pausedPosition?.time ?? currentTime
        var reusedDisplay = false
        if returningBitmap, pendingSeek == nil, !waitingForBitmapPreroll, let position = pausedPosition,
           let bitmap = target as? FFmpegAssetTrack, bitmap.isPGSSubtitle {
            reusedDisplay = bitmap.restorePausedImageSubtitle(
                at: lookupTime - bitmap.delay - model.subtitleDelay, token: position.token)
        }
        #if DEBUG
        if reusedDisplay { layer.options.seekDiagnostic?("pausedBitmapReused", ["track": String(index), "target": String(lookupTime)]) }
        #endif
        if let target, !target.isEnabled {
            layer.player.select(track: target)
        } else if let track = info as? MediaPlayerTrack, !track.isEnabled {
            layer.player.select(track: track)
        }
        if let id = Int32(exactly: index) {
            for track in tracks where track.trackID != id { track.isEnabled = false }
        }
        model.selectedSubtitleInfo = info
        if returningBitmap, !reusedDisplay, layer.player.isReadyToPlay, layer.player.seekable,
           lookupTime.isFinite, lookupTime >= 0 {
            seekToAbsolute(pendingSeek ?? lookupTime, on: layer, synchronizingTracks: true,
                reloadPausedBitmap: !layer.wantsPlayback && (target as? FFmpegAssetTrack)?.isPGSSubtitle == true)
        } else if lookupTime.isFinite {
            querySubtitle(on: layer, at: lookupTime)
        }
        refresh()
    }
}


enum TVServiceCategory: String, CaseIterable, Identifiable {
    case favorites, media, downloads, network, tools
    var id: String { rawValue }
    var title: String { switch self { case .favorites: return "收藏"; case .media: return "媒体"; case .downloads: return "下载"; case .network: return "网络"; case .tools: return "工具" } }
    var symbol: String { switch self { case .favorites: return "star"; case .media: return "play.rectangle"; case .downloads: return "arrow.down.circle"; case .network: return "network"; case .tools: return "wrench.and.screwdriver" } }
}
extension TVDiscoveredService {
    var defaultLaunchpadVisible: Bool {
        let hints = ServiceWebUIProber.parseDockerLabels(dockerLabels)
        if let explicitVisibility = hints.explicitVisibility {
            return explicitVisibility
        }
        guard kind == "容器" else { return false }
        guard running != false else { return false }
        if ServiceWebUIProber.isInfrastructureImage(detail) { return false }
        if NASServiceCategory.defaultVisibleContainer(name: name, image: detail, hasAddress: true) {
            return true
        }
        return isWebUISniffed
    }
    var visibilityReasonText: String {
        if running == false { return "已停止" }
        if ServiceWebUIProber.isInfrastructureImage(detail) { return "后端基础设施" }
        if isWebUISniffed { return "自动嗅探 · Web" }
        if kind == "容器", NASServiceCategory.defaultVisibleContainer(name: name, image: detail, hasAddress: true) {
            return "已识别 Web UI"
        }
        if kind == "套件" { return "NAS 套件" }
        if ports.isEmpty && endpoints.isEmpty { return "未开放端口" }
        return "无网页或未识别"
    }
    var symbolName: String {
        NASServiceCategory.symbolName(name: name, detail: detail) ?? (kind == "容器" ? "shippingbox" : "app.dashed")
    }
    var category: TVServiceCategory {
        let resolved = inferredCategory ?? NASServiceCategory.matching(name: name, detail: detail) ?? .tools
        return TVServiceCategory(rawValue: resolved.rawValue) ?? .tools
    }
}
struct TVServiceGroup: View {
    let category: TVServiceCategory
    let services: [TVDiscoveredService]
    let client: TVDSMClient
    let showDetails: Bool
    @AppStorage("appearance.showServiceStatus") private var showServiceStatus = true
    @AppStorage("appearance.card.showSubtitle") private var showCardSubtitle = false
    @State private var expanded = true
    @State private var selectedService: TVDiscoveredService?
    @State private var showingService = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { expanded.toggle() } label: {
                HStack(spacing: 14) {
                    Label(category.title, systemImage: category.symbol).font(TVType.section)
                    Text(String(services.count)).font(TVType.caption).foregroundStyle(TVTheme.note)
                    Spacer(); Image(systemName: expanded ? "chevron.up" : "chevron.down").font(TVType.caption)
                }.padding(.horizontal, 18).padding(.vertical, 14)
            }.buttonStyle(TVServiceInsetStyle())
                .accessibilityIdentifier("tv.service.group." + category.rawValue + ".toggle")
                .accessibilityValue(expanded ? "已展开" : "已折叠")
                .accessibilityHint("选择以展开或折叠这一组服务")
            if expanded {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 8) {
                    ForEach(services) { service in
                        if let endpoint = service.verifiedJellyfin {
                            NavigationLink { TVJellyfinEntry(initialServer: endpoint) }
                                label: { row(service, action: "打开媒体库", interactive: true) }.buttonStyle(TVServiceInsetStyle(card: true))
                                .accessibilityIdentifier("tv.service.item." + service.id)
                        } else {
                            Button { selectedService = service; showingService = true }
                                label: { row(service, action: "查看状态与连接资料", interactive: true) }.buttonStyle(TVServiceInsetStyle(card: true))
                                .accessibilityIdentifier("tv.service.item." + service.id)

                        }
                    }
                }
            }
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .tvCardSurface(radius: TVLayout.radius)
            // Register the destination outside LazyVGrid's cells. The stack
            // owns the presentation and its native Menu pop.
            .navigationDestination(isPresented: $showingService) {
                if let selectedService { TVServiceDetailView(service: selectedService, client: client) }
            }
    }
    private func row(_ service: TVDiscoveredService, action: String, interactive: Bool) -> some View {
        HStack(spacing: 20) {
            TVIconBadge(symbol: service.symbolName)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text(service.name).font(TVType.rowTitle).lineLimit(1)
                    if service.isWebUISniffed {
                        Text("自动嗅探").tvStatusCapsule(.badge, emphasized: true)
                    }
                }
                if let sniffedTitle = service.sniffedWebTitle, !sniffedTitle.isEmpty {
                    Text(sniffedTitle).font(TVType.caption).foregroundStyle(.secondary).lineLimit(1)
                } else if showDetails {
                    Text(service.detail).font(TVType.caption).foregroundStyle(.secondary).lineLimit(1)
                } else if interactive && showCardSubtitle {
                    Text(action).font(TVType.caption).foregroundStyle(.secondary)
                }
            }; Spacer()
            if showServiceStatus {
                HStack(spacing: TVLayout.labelGap) {
                    Circle().fill(service.running == true ? .green : .gray)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    Text(service.running.map { $0 ? "运行中" : "已停止" } ?? "未知")
                }
                .tvStatusCapsule()
                .fixedSize(horizontal: true, vertical: false)
            }
            if interactive { Image(systemName: "chevron.right").font(TVType.micro).foregroundStyle(TVTheme.note).accessibilityHidden(true) }
        }.padding(TVLayout.rowInset).frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: TVLayout.informationRowHeight)
    }
}

/// Service groups share one surface; focus highlights the selected inset row.
private struct TVServiceInsetStyle: ButtonStyle {
    var card = false
    /// Text-only actions carry no padding of their own; keep the focus ring off the glyphs.
    var padded = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(.horizontal, padded ? 20 : 0).padding(.vertical, padded ? 10 : 0)
            .modifier(TVServiceInsetFocus(card: card))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

private struct TVServiceInsetFocus: ViewModifier {
    let card: Bool
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .foregroundStyle(.primary)
            .background(Color.primary.opacity(card ? 0.04 : 0), in: RoundedRectangle(cornerRadius: 16))
            .background(TVTheme.accent.opacity(focused ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(focused ? TVTheme.accent : (card ? Color.primary.opacity(0.18) : .clear), lineWidth: focused ? 3 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 16))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
    }
}
struct TVServiceVisibilityView: View {
    @EnvironmentObject private var state: TVAppState
    @EnvironmentObject private var serviceSync: TVCloudSyncStore
    @ObservedObject var dashboard: TVDSMDashboardCoordinator
    private var services: [TVDiscoveredService] {
        guard let account = state.nasAccount, dashboard.discoveryAccount == account else { return [] }
        return dashboard.discovery.services.filter(\.canManageLaunchpadVisibility)
    }
    var body: some View {
        GeometryReader { viewport in
            let horizontalInset: CGFloat = 70
            let contentWidth = max(0, viewport.size.width - 2 * horizontalInset)
            ScrollView {
                VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                    TVPageHeading(title: "服务入口显隐", subtitle: "管理启动台中显示的影音入口")
                    ForEach(TVServiceCategory.allCases) { category in
                        let rows = services.filter { $0.category == category }
                        if !rows.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Label(category.title, systemImage: category.symbol)
                                    .font(TVType.section)
                                    .padding(18)
                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 8) {
                                    ForEach(rows) { service in
                                        let isVisible = serviceSync.isVisible(service)
                                        Button { Task { await serviceSync.toggle(service) } } label: {
                                            HStack(spacing: 18) {
                                                TVIconBadge(symbol: service.symbolName, emphasized: isVisible)
                                                Text(service.name).font(TVType.body.weight(.semibold)).lineLimit(2)
                                                Spacer(minLength: 12)
                                                Text(isVisible ? "显示" : "隐藏")
                                                    .font(TVType.caption)
                                                    .foregroundStyle(isVisible ? TVTheme.accent : TVTheme.note)
                                                Image(systemName: isVisible ? "checkmark.circle.fill" : "circle")
                                                    .font(.system(size: 26))
                                                    .foregroundStyle(isVisible ? TVTheme.accent : TVTheme.note)
                                            }
                                            .padding(22)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .frame(minHeight: TVLayout.informationRowHeight)
                                        }
                                        .buttonStyle(TVServiceInsetStyle(card: true))
                                        .disabled(service.launchpadVisibilityKey == nil)
                                        .accessibilityIdentifier("tv.visibility." + service.id)
                                        .accessibilityLabel(service.name)
                                        .accessibilityValue(isVisible ? "显示" : "隐藏")
                                    }
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tvCardSurface()
                            .focusSection()
                        }
                    }
                    if services.isEmpty {
                        Text("暂无可管理的影音容器。可在「设备 → 网络」刷新服务发现。")
                            .font(TVType.body)
                            .foregroundStyle(TVTheme.note)
                    }
                }
                .frame(width: contentWidth, alignment: .leading)
                .padding(.horizontal, horizontalInset)
                .padding(.top, TVLayout.pageTop)
                .padding(.bottom, 40)
            }
            .accessibilityIdentifier("tv.services.visibility.page")
        }
        .tvPageTheme(continuousCanvas: true).tvNavigationBack()
    }
}
struct TVServiceDetailView: View {
    @EnvironmentObject private var serviceSync: TVCloudSyncStore
    let service: TVDiscoveredService
    let client: TVDSMClient
    var embedded = false
    @State private var endpoint: URL?
    private var redactedFingerprint: String {
        ServiceWebUIProber.redactedFingerprint(
            source: service.kind,
            serviceName: service.name,
            imageOrPackage: service.detail,
            ports: service.ports.map { "\($0)/tcp" },
            category: service.category.rawValue,
            visibilityReason: service.visibilityReasonText,
            sniffedTitle: service.sniffedWebTitle,
            endpoint: service.managementEndpoints.first,
            labels: service.dockerLabels
        )
    }
    var body: some View {
        GeometryReader { viewport in
            // Take the width outside the scroll content, where it is bounded.
            let horizontalInset: CGFloat = embedded ? 0 : 70
            let contentWidth = max(0, viewport.size.width - 2 * horizontalInset)
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    let state = service.running.map { $0 ? "运行中" : "已停止" } ?? "状态未知"
                    let subtitle = embedded ? service.kind + " · " + state : service.kind + " · " + state + " · " + service.visibilityReasonText
                    TVPageHeading(title: service.name, subtitle: subtitle)
                    if !embedded {
                        VStack(spacing: 12) { serviceActions }
                            .buttonStyle(TVTileStyle(scalesOnFocus: false))
                            .frame(width: contentWidth, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: 22) {
                        Text("当前服务").font(TVType.section)
                        Text(service.detail.isEmpty ? service.name : service.detail).font(TVType.body)
                        if let sniffedTitle = service.sniffedWebTitle, !sniffedTitle.isEmpty {
                            Text("网页标题：" + sniffedTitle).font(TVType.caption).foregroundStyle(TVTheme.accent)
                        }
                        Text("公布端口：" + (service.ports.isEmpty ? "无" : service.ports.map(String.init).joined(separator: "、"))).font(TVType.caption).foregroundStyle(TVTheme.note)
                        Text(service.managementEndpoints.isEmpty ? "当前未提供管理地址，可查看运行状态、服务信息和公布端口。" : "用手机扫码打开当前 NAS 提供的管理地址，访问范围取决于设备所在网络。")
                            .font(TVType.caption).foregroundStyle(TVTheme.note)
                    }
                    .padding(30)
                    .frame(width: contentWidth, alignment: .leading)
                    .contentShape(Rectangle())
                    .modifier(TVServiceInformationSurface(embedded: embedded))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("tv.service.info")

                    if embedded {
                        TVRootFeatureGroup(columns: 1) { serviceActions }
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Text("脱敏适配指纹（不含 IP、域名与凭据）").font(TVType.section)
                        Text(redactedFingerprint)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(TVTheme.note)
                    }
                    .padding(30)
                    .frame(width: contentWidth, alignment: .leading)
                    .modifier(TVServiceInformationSurface(embedded: embedded, focusableWhenEmbedded: true))
                    .accessibilityIdentifier("tv.service.fingerprint")
                }.frame(width: contentWidth, alignment: .leading)
                    .padding(.horizontal, horizontalInset)
                    .padding(.top, embedded ? 6 : TVLayout.pageTop)
                    .padding(.bottom, 40)
            }
            .accessibilityIdentifier(embedded ? "tv.container.detail" : "tv.service.detail")
        }.tvPageTheme(continuousCanvas: true)
        .fullScreenCover(isPresented: Binding(get: { endpoint != nil }, set: { if !$0 { endpoint = nil } })) {
            if let endpoint { TVServiceQRView(url: endpoint) }
        }
    }
    @ViewBuilder private var serviceActions: some View {
        if service.canManageLaunchpadVisibility {
            Button {
                Task { await serviceSync.toggle(service) }
            } label: {
                TVFeatureTile(
                    title: serviceSync.isVisible(service) ? "从启动台隐藏" : "显示到启动台",
                    subtitle: "当前策略：\(service.visibilityReasonText)",
                    symbol: serviceSync.isVisible(service) ? "eye.slash" : "eye"
                )
            }
        }
        if [.navidrome, .subsonic].contains(MediaServiceProduct.hint(name: service.name, detail: service.detail)) {
            NavigationLink {
                TVNavidromeEntry(initialServer: service.managementEndpoints.first)
            } label: {
                TVFeatureTile(
                    title: "打开音乐库（\(service.name)）",
                    subtitle: service.managementEndpoints.first?.host ?? "进入 Navidrome / Subsonic 音乐库",
                    symbol: "music.note.list"
                )
            }
        }
        if MediaServiceProduct.hint(name: service.name, detail: service.detail) == .plex {
            NavigationLink {
                TVPlexEntry(initialServer: service.managementEndpoints.first)
            } label: {
                TVFeatureTile(
                    title: "打开 Plex 媒体库",
                    subtitle: service.managementEndpoints.first?.host ?? "使用 PIN 码或服务器令牌连接",
                    symbol: "play.circle"
                )
            }
        }
        if MediaServiceProduct.hint(name: service.name, detail: service.detail) == .emby {
            NavigationLink {
                TVEmbyEntry(initialServer: service.managementEndpoints.first)
            } label: {
                TVFeatureTile(
                    title: "打开 Emby 媒体库",
                    subtitle: service.managementEndpoints.first?.host ?? "使用用户名密码或 API Key 连接",
                    symbol: "play.tv"
                )
            }
        }
        ForEach(service.managementEndpoints, id: \.self) { url in
            Button { endpoint = url } label: {
                TVFeatureTile(title: "在手机上管理", subtitle: url.host ?? "服务管理地址", symbol: "qrcode")
            }
        }
    }
}

private struct TVServiceInformationSurface: ViewModifier {
    let embedded: Bool
    var focusableWhenEmbedded = false

    @ViewBuilder func body(content: Content) -> some View {
        if embedded { content.tvStackedGroupSurface().focusable(focusableWhenEmbedded) }
        else { content.tvCardSurface(radius: TVLayout.radius).focusable() }
    }
}

private struct TVServiceQRView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    private var code: UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8); filter.correctionLevel = "M"
        guard let image = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
    var body: some View {
        VStack(spacing: 28) {
            Text("在手机上管理").font(TVType.title)
            if let code { Image(uiImage: code).interpolation(.none).resizable().scaledToFit().frame(width: 360, height: 360).padding(28).background(.white, in: RoundedRectangle(cornerRadius: 20)) }
            Text("使用手机相机扫描二维码，打开服务管理页。").font(TVType.body)
            Text(url.absoluteString).font(TVType.caption).foregroundStyle(TVTheme.note)
            MediaNavigationActionButton(Text("关闭"), accent: TVTheme.accent) { dismiss() }
        }.padding(70).frame(maxWidth: .infinity, maxHeight: .infinity).background(TVTheme.background)
            .focusable().onExitCommand { dismiss() }
    }
}

struct TVDeviceOverview: View {
    let client: TVDSMClient
    @State private var status = TVNASStatusSnapshot()
    @State private var loading = true
    @State private var error: String?
    @State private var reload = UUID()
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                HStack { TVPageHeading(title: "资源概览", subtitle: "设备状态 · 容量 · 诊断"); Spacer()
                    TVHeaderActionButton(title: "刷新", systemImage: "arrow.clockwise") { reload = UUID() }.disabled(loading)
                }.focusSection()
                if loading { ProgressView("读取设备状态") }
                if let error { Text(error).foregroundStyle(.red) }
                Text("设备状态").font(TVType.section)
                TVInformationCard(rows: [("设备名称", status.name), ("型号", status.model), ("DSM 版本", status.version),
                    ("开机时长", status.uptimeText), ("连接模式", "DSM 直连"),
                    ("温度", status.temperature.map { String(format: "%.0f °C", $0) } ?? "未提供")])
                Text("资源与容量").font(TVType.section)
                TVInformationCard(rows: [("CPU", percent(status.cpu)), ("内存", percent(status.memory)), ("硬盘", percent(status.storage)),
                    ("已用 / 总容量", status.capacityText),
                    ("可用空间", status.storageTotal.flatMap { total in status.storageUsed.map { TVNASStatusSnapshot.bytes(max(0, total - $0)) } } ?? "未提供")])
                Text("诊断状态").font(TVType.section)
                TVInformationCard(rows: [("设备可达性", loading ? "检查中" : (status.reachable ? "当前请求成功" : "未确认")),
                    ("传输保护", client.server.scheme == "https" ? "HTTPS · 系统证书校验" : "HTTP · 未加密"),
                    ("NAS Agent", "未连接 · 当前使用 DSM 直连")])
                ForEach(status.warnings, id: \.self) { Text($0).font(TVType.caption).foregroundStyle(TVTheme.note) }
            }.tvPageInsets()
        }.font(TVType.body).tvContinuousInformationPage().tvNavigationBack()
        .task(id: reload) {
            loading = true; error = nil
            defer { loading = false }
            do { status = try await client.statusSnapshot() }
            catch { if !Task.isCancelled { status.reachable = false; self.error = nasError(error) } }
        }
    }
    private func percent(_ value: Double?) -> String { value.map { String(format: "%.0f%%", min(100, max(0, $0))) } ?? "未提供" }
}

struct TVDSMDiagnosticsList: View {
    @ObservedObject var dashboard: TVDSMDashboardCoordinator
    @FocusState private var focusedStage: TVDSMDiagnosticStage?
    @State private var exportResult: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: TVLayout.actionGap) {
                Text("诊断记录").font(TVType.section).accessibilityAddTraits(.isHeader)
                if let exportResult {
                    Text(exportResult).font(TVType.caption).foregroundStyle(TVTheme.note)
                        .accessibilityIdentifier("tv.nas.exportDiagnosticsResult")
                }
                Spacer(minLength: 0)
                TVHeaderActionButton(title: "导出脱敏诊断", systemImage: "arrow.down.document") {
                    do {
                        try dashboard.diagnosticReport().write()
                        exportResult = "已导出，请从已配对的 Mac 取回。"
                    } catch {
                        exportResult = "导出失败，请重试。"
                    }
                }
                .accessibilityIdentifier("tv.nas.exportDiagnostics")
            }
            ForEach(dashboard.diagnosticReport().phases) { phase in
                stageRow(phase)
            }
        }
    }

    private func stageRow(_ phase: TVDSMDiagnosticReport.Phase) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(phase.stage.title).font(TVType.body.weight(.medium))
                Text(phase.failure?.stageDescription ?? phase.outcome.title)
                    .font(TVType.caption)
                    .foregroundStyle(phase.failure != nil ? TVTheme.warningInk : TVTheme.note)
                Spacer(minLength: 16)
                if let code = phase.errorCode {
                    Text(code).font(TVType.micro).monospaced()
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                Text("连接 \(timing(phase.connectMs))")
                Text("首字节 \(timing(phase.ttfbMs))")
                Text("总计 \(timing(phase.totalMs))")
            }
            .font(TVType.caption).monospacedDigit()
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                Text("批次 \(phase.batchID ?? "—") · \(phase.batchKind.rawValue) · 第 \(phase.attempt) 次")
                if let valueBatch = phase.valueBatchID, phase.valueIsStale {
                    Text("旧值来自 \(valueBatch)").foregroundStyle(TVTheme.warningInk)
                }
            }
            .font(TVType.micro)
            .foregroundStyle(TVTheme.note)
        }
        .padding(.horizontal, TVLayout.rowInset).padding(.vertical, TVLayout.cardVerticalInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(focusedStage == phase.stage ? TVTheme.focusSurface : TVTheme.surface,
                    in: RoundedRectangle(cornerRadius: TVLayout.rowRadius))
        .overlay {
            RoundedRectangle(cornerRadius: TVLayout.rowRadius)
                .strokeBorder(focusedStage == phase.stage ? TVTheme.accent : TVTheme.separator,
                              lineWidth: focusedStage == phase.stage ? TVLayout.focusStroke : 1)
        }
        .accessibilityElement(children: .combine)
        .focusable()
        .focused($focusedStage, equals: phase.stage)
        .accessibilityIdentifier("tv.nas.diagnostic.\(phase.stage.rawValue)")
    }

    private func timing(_ milliseconds: Int?) -> String {
        milliseconds.map { "\($0) ms" } ?? "未观测"
    }
}

#if DEBUG
struct TVDSMDiagnosticsOfflineScene: View {
    @StateObject private var dashboard = TVDSMDashboardCoordinator()
    @State private var expanded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Spacer()
                    TVHeaderActionButton(title: expanded ? "收起诊断" : "加载诊断",
                                         systemImage: expanded ? "chevron.up" : "list.bullet.rectangle",
                                         minimumWidth: TVLayout.connectionActionWidth) { expanded.toggle() }
                        .accessibilityIdentifier("tv.nas.toggleDiagnostics")
                }
                if expanded { TVDSMDiagnosticsList(dashboard: dashboard) }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .task {
            guard dashboard.currentBatchID.isEmpty else { return }
            let batch = dashboard.beginBatch(kind: .fullRefresh)
            _ = dashboard.recordDiagnostic(TVDSMPhaseDiagnostic(stage: .sessionRestore, outcome: .localOnly,
                batchID: batch, durationMs: 0, attempt: 1))
            _ = dashboard.applyCoreResult(batchID: batch, core: nil,
                diagnostic: TVDSMPhaseDiagnostic(stage: .systemInfo, outcome: .timeout, batchID: batch,
                    durationMs: 10_002, attempt: 1, errorCode: "URLError--1001"), errorMessage: nil)
            _ = dashboard.applySharesResult(batchID: batch, count: 1,
                diagnostic: TVDSMPhaseDiagnostic(stage: .directoryShares, outcome: .ok, batchID: batch,
                    connectMs: 18, ttfbMs: 221, durationMs: 244, attempt: 1))
        }
    }
}
#endif

struct TVInformationCard: View {
    let rows: [(String, String)]
    var acceptsFocus = true
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif
    private var compact: Bool {
        #if DEBUG
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: debugPlusOverride) == TVLaunchpadTheme.commandCenter.rawValue
        #else
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false) == TVLaunchpadTheme.commandCenter.rawValue
        #endif
    }
    var body: some View {
        if acceptsFocus {
            informationRows.tvCardSurface(radius: TVLayout.radius).focusable()
        } else {
            informationRows.tvStackedGroupSurface()
        }
    }

    private var informationRows: some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 20) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider() }
                HStack(alignment: .top, spacing: 28) {
                    Text(row.0).font(TVType.body).foregroundStyle(TVTheme.note).frame(width: compact ? 200 : 230, alignment: .leading)
                    Text(row.1).font(TVType.body).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                }
            }
        }.padding(compact ? 24 : 30).monospacedDigit().frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum TVDeviceFeature: String, CaseIterable, Identifiable {
    case files, photos, network, overview, services, containers, packages, security
    var id: String { rawValue }
    var isMaintenance: Bool { [.services, .containers, .packages, .security].contains(self) }
    var title: String {
        switch self {
        case .files: return "文件"
        case .photos: return "相册"
        case .network: return "网络"
        case .overview: return "资源概览"
        case .services: return "服务资源"
        case .containers: return "容器"
        case .packages: return "套件"
        case .security: return "证书与安全"
        }
    }
    var subtitle: String {
        switch self {
        case .files: return "共享目录 · 视频与音乐"
        case .photos: return "Synology Photos · 时间轴与幻灯片"
        case .network: return "连接诊断 · 地址 · 导出"
        case .overview: return "状态 · 容量 · 概览"
        case .services: return "Docker 与套件服务汇总"
        case .containers: return "Docker 服务与运行状态"
        case .packages: return "已安装的 NAS 套件"
        case .security: return "连接保护 · NAS 证书"
        }
    }
    var symbol: String {
        switch self {
        case .files: return "folder"
        case .photos: return "photo.on.rectangle.angled"
        case .network: return "network"
        case .overview: return "chart.line.uptrend.xyaxis"
        case .services: return "chart.bar.xaxis"
        case .containers: return "shippingbox"
        case .packages: return "square.stack.3d.up"
        case .security: return "lock.shield"
        }
    }
}

struct TVDevicesView: View {
    let client: TVDSMClient?
    var dashboard: TVDSMDashboardCoordinator? = nil
    var refreshConnection: () -> Void = {}
    var loadsNetworkInfo = true
    @FocusState private var focusedFeature: TVDeviceFeature?
    @State private var rememberedFeature: TVDeviceFeature?
    @Namespace private var mediaFocusScope

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "设备", subtitle: "媒体文件、连接诊断与设备资源")
                if client == nil { TVNASConnectionBanner() }
                TVFeatureSection(title: "媒体与网络") {
                    features(maintenance: false)
                }
                TVFeatureSection(title: "服务与维护") {
                    features(maintenance: true)
                }
            }.tvPageInsets()
        }.tvContinuousInformationPage()
        .defaultFocus($focusedFeature, rememberedFeature ?? .files, priority: .userInitiated)
        .onChange(of: focusedFeature) { value in
            if let value { rememberedFeature = value }
        }
        .onAppear {
            if let rememberedFeature { focusedFeature = rememberedFeature }
        }
    }
    @ViewBuilder
    private func features(maintenance: Bool) -> some View {
        let grid = TVRootFeatureGroup {
            ForEach(TVDeviceFeature.allCases.filter { $0.isMaintenance == maintenance }) { feature in
                NavigationLink { destination(feature) } label: {
                    TVFeatureTile(title: feature.title, subtitle: feature.subtitle, symbol: feature.symbol)
                }
                .focused($focusedFeature, equals: feature)
                .prefersDefaultFocus(!maintenance && feature == .files && focusedFeature == nil, in: mediaFocusScope)
                .accessibilityIdentifier("tv.device." + feature.id)
            }
        }
        .focusSection()
        if maintenance {
            grid
        } else {
            grid.focusScope(mediaFocusScope)
        }
    }
    @ViewBuilder private func destination(_ feature: TVDeviceFeature) -> some View {
        if let client {
            switch feature {
            case .files: TVNASFiles(client: client, path: "/", title: "设备文件")
            case .photos: TVPhotosView(client: client)
            case .network:
                TVConnectionInfo(client: client, dashboard: dashboard, refreshConnection: refreshConnection,
                                 loadsNetworkInfo: loadsNetworkInfo)
            case .overview: TVDeviceOverview(client: client)
            case .services: TVServiceDirectory(client: client, kind: nil, title: "服务资源")
            case .containers: TVServiceDirectory(client: client, kind: "容器", title: "Docker 容器")
            case .packages: TVServiceDirectory(client: client, kind: "套件", title: "套件服务")
            case .security: TVCertificateSecurity(client: client)
            }
        } else { TVDeviceConnectionPrompt(feature: feature) }
    }
}

private struct TVDeviceConnectionPrompt: View {
    let feature: TVDeviceFeature
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: feature.title, subtitle: feature.subtitle)
                TVNASConnectionBanner()
                TVFeatureSection(title: "继续使用") {
                    VStack(spacing: 12) {
                        NavigationLink { TVStorageEntry() } label: {
                            TVSettingsNavRow(title: "存储与媒体", value: "访问已添加的网络媒体库", symbol: "externaldrive.badge.wifi")
                        }
                        NavigationLink { TVConnectionsView() } label: {
                            TVSettingsNavRow(title: "连接管理", value: "管理设备与影音授权", symbol: "externaldrive.badge.person.crop")
                        }
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focusSection()
                }
            }.tvPageInsets()
        }.tvPageTheme(continuousCanvas: true).tvNavigationBack()
    }
}

struct TVServiceDirectory: View {
    @Environment(\.dismiss) private var dismiss
    private var stacked = TVActiveStackedTheme()
    let client: TVDSMClient
    let kind: String?
    let title: String
    @State private var discovery = TVServiceDiscovery()
    @State private var loading = true
    @State private var error: String?
    @State private var refresh = UUID()
    @State private var search = ""
    @State private var selectedKind = ""
    @State private var selectedContainerID: String?
    @FocusState private var focusedContainer: String?
    @FocusState private var closeContainerFocused: Bool

    private var usesStackedContainers: Bool { stacked.isActive && kind == "容器" }
    private var selectedContainer: TVDiscoveredService? { matchingServices.first { $0.id == selectedContainerID } }
    private var availableServices: [TVDiscoveredService] {
        let filter = kind ?? selectedKind
        return discovery.services.filter { filter.isEmpty || $0.kind == filter }
    }
    private var matchingServices: [TVDiscoveredService] { availableServices.filter { $0.matches(search) } }
    var body: some View {
        Group {
            if usesStackedContainers {
                VStack(alignment: .leading, spacing: 20) {
                    directoryHeader
                    HStack(alignment: .top, spacing: TVLayout.gap) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                discoveryStatus
                                stackedContainerRows
                                emptyMessage
                            }
                        }
                        .frame(maxWidth: selectedContainer == nil ? .infinity : 620)
                        .focusSection()
                        if let selectedContainer {
                            VStack(alignment: .leading, spacing: 12) {
                                Button(action: closeContainer) {
                                    Label("关闭", systemImage: "xmark").padding(.horizontal, 20).frame(minHeight: 64)
                                }
                                .buttonStyle(TVStackedRowStyle())
                                .focused($closeContainerFocused)
                                .onMoveCommand { direction in
                                    if direction == .left { focusedContainer = selectedContainer.id }
                                }
                                .accessibilityIdentifier("tv.container.detail.close")
                                TVServiceDetailView(service: selectedContainer, client: client, embedded: true)
                                    .id(selectedContainer.id)
                            }.frame(maxWidth: .infinity, alignment: .leading).focusSection()
                        }
                    }
                }.tvPageInsets()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        directoryHeader
                        discoveryStatus
                        ForEach(TVServiceCategory.allCases) { category in
                            let rows = matchingServices.filter { $0.category == category }
                            if !rows.isEmpty { TVServiceGroup(category: category, services: rows, client: client, showDetails: true) }
                        }
                        emptyMessage
                    }.tvPageInsets()
                }
            }
        }.tvContinuousInformationPage()
            .onExitCommand {
                if usesStackedContainers && selectedContainer != nil { closeContainer() }
                else { dismiss() }
            }
            .task(id: refresh) {
                loading = true; error = nil
                defer { loading = false }
                do {
                    let result = try await client.discoverServices()
                    try Task.checkCancellation()
                    discovery = result
                    if !result.services.contains(where: { $0.id == selectedContainerID }) { selectedContainerID = nil }
                }
                catch { if !Task.isCancelled { self.error = nasError(error) } }
            }
    }

    @ViewBuilder private var directoryHeader: some View {
        HStack {
            TVPageHeading(title: title, subtitle: "来自当前 NAS 的只读状态")
            Spacer()
            TVHeaderActionButton(title: "刷新", systemImage: "arrow.clockwise") { refresh = UUID() }.disabled(loading)
        }.focusSection()
        if kind == nil {
            TVFocusSegmentedBar(
                items: [
                    TVFocusSegmentItem(value: "", title: "全部", identifier: "tv.services.kind.all"),
                    TVFocusSegmentItem(value: "容器", title: "Docker", identifier: "tv.services.kind.docker"),
                    TVFocusSegmentItem(value: "套件", title: "套件", identifier: "tv.services.kind.packages")
                ], selection: $selectedKind)
        }
        HStack(spacing: 24) {
            TextField("筛选服务名称、镜像或类型", text: $search).accessibilityIdentifier("tv.services.filter")
            if !search.isEmpty {
                TVHeaderActionButton(title: "清除筛选", systemImage: "xmark.circle") { search = "" }
                    .accessibilityIdentifier("tv.services.clear")
            }
            Text("\(matchingServices.count) / \(availableServices.count) 项")
                .font(TVType.caption).monospacedDigit().foregroundStyle(TVTheme.note)
                .accessibilityIdentifier("tv.services.count")
        }.focusSection()
    }

    @ViewBuilder private var discoveryStatus: some View {
        if loading { ProgressView("正在读取服务") }
        if let error { Text(error).foregroundStyle(.red) }
        ForEach(discovery.warnings, id: \.self) { Text($0).font(TVType.caption).foregroundStyle(TVTheme.note) }
    }

    @ViewBuilder private var emptyMessage: some View {
        if !loading && error == nil && matchingServices.isEmpty {
            Text(availableServices.isEmpty ? "当前账号没有可见项目。" : "没有匹配的服务，可清除筛选查看全部项目。")
                .foregroundStyle(TVTheme.note).accessibilityIdentifier("tv.services.noMatches")
        }
    }

    private var stackedContainerRows: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(TVServiceCategory.allCases) { category in
                let rows = matchingServices.filter { $0.category == category }
                if !rows.isEmpty {
                    Text(category.title).font(TVType.section).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 2) {
                        ForEach(rows) { service in
                            let selected = selectedContainerID == service.id
                            Button {
                                selectedContainerID = service.id
                                Task { @MainActor in
                                    await Task.yield()
                                    if selectedContainerID == service.id { closeContainerFocused = true }
                                }
                            } label: {
                                HStack(spacing: 18) {
                                    Image(systemName: service.symbolName).frame(width: 32).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(service.name).font(TVType.body.weight(.medium))
                                        if !service.detail.isEmpty { Text(service.detail).font(TVType.micro).opacity(0.75).lineLimit(2) }
                                    }.layoutPriority(1)
                                    Spacer(minLength: 8)
                                    Text(service.running.map { $0 ? "运行中" : "已停止" } ?? "状态未知")
                                        .font(TVType.caption).fixedSize().opacity(0.75)
                                    Image(systemName: selected ? "checkmark" : "chevron.right")
                                        .font(TVType.micro).frame(width: 22).accessibilityHidden(true)
                                }.padding(.horizontal, 22).padding(.vertical, 12).frame(minHeight: 76)
                            }
                            .buttonStyle(TVStackedRowStyle(selected: selected))
                            .focused($focusedContainer, equals: service.id)
                            .onMoveCommand { direction in
                                if direction == .right && selectedContainer != nil { closeContainerFocused = true }
                            }
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityIdentifier("tv.container.item." + service.id)
                        }
                    }.tvStackedGroupSurface()
                }
            }
        }
    }

    private func closeContainer() {
        let origin = selectedContainerID
        selectedContainerID = nil
        Task { @MainActor in
            await Task.yield()
            if selectedContainerID == nil { focusedContainer = origin }
        }
    }
}
struct TVConnectionInfo: View {
    let client: TVDSMClient
    @ObservedObject private var dashboard: TVDSMDashboardCoordinator
    private let usesSharedDashboard: Bool
    private let refreshConnection: () -> Void
    private let loadsNetworkInfo: Bool
    @State private var standaloneInventory: TVServiceDiscovery?
    @State private var interfaces: [[String: String]] = []
    @State private var networkError: String?
    @State private var inventoryError: String?
    @State private var loading = true

    init(client: TVDSMClient, dashboard: TVDSMDashboardCoordinator? = nil,
         refreshConnection: @escaping () -> Void = {}, loadsNetworkInfo: Bool = true) {
        self.client = client
        self.dashboard = dashboard ?? TVDSMDashboardCoordinator()
        self.usesSharedDashboard = dashboard != nil
        self.refreshConnection = refreshConnection
        self.loadsNetworkInfo = loadsNetworkInfo
    }

    private var inventory: TVServiceDiscovery? {
        guard usesSharedDashboard else { return standaloneInventory }
        guard let account = client.account, dashboard.discoveryAccount == account else { return nil }
        return dashboard.discovery
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                let heading = TVPageHeading(title: "网络信息", subtitle: "此电视的连接配置与 NAS 返回的信息")
                if usesSharedDashboard {
                    TVLaunchpadConnectionDetails(heading: heading, client: client, dashboard: dashboard, refresh: refreshConnection)
                        .focusSection()
                } else {
                    heading
                }
                TVInformationCard(rows: [("会话配置地址", tvDisplayAddress(client.server)), ("协议", client.server.scheme?.uppercased() ?? "未提供"),
                    ("端口", String(client.server.port ?? (client.server.scheme == "https" ? 443 : 80))),
                    ("账号", client.account?.user ?? "未登录"), ("连接通道", "DSM API 直连"), ("Agent 通道", "尚未接通")])
                if loading { ProgressView("正在读取网络和服务信息") }
                if let networkError { Text(networkError).font(TVType.caption).foregroundStyle(TVTheme.note) }
                ForEach(Array(interfaces.enumerated()), id: \.offset) { _, fields in
                    TVInformationCard(rows: ["接口", "地址", "子网掩码", "网关", "MAC", "MTU", "速率", "状态"].compactMap { key in fields[key].map { (key, $0) } })
                }
                if let inventory {
                    Text("服务与地址").font(TVType.section)
                    TVInformationCard(rows: [("已发现项目", String(inventory.services.count)),
                        ("提供管理地址", String(inventory.services.filter { !$0.managementEndpoints.isEmpty }.count)),
                        ("已核对 Jellyfin 身份", String(inventory.services.filter { $0.verifiedJellyfin != nil }.count))])
                    ForEach(inventory.services.filter { !$0.managementEndpoints.isEmpty || $0.verifiedJellyfin != nil }) { service in
                        TVInformationCard(rows: [("服务", service.name)] + Array(Set(service.managementEndpoints + [service.verifiedJellyfin].compactMap { $0 })).sorted { $0.absoluteString < $1.absoluteString }.map { ("地址线索", tvDisplayAddress($0)) })
                    }
                    Text("地址线索不代表已登录或可从外网访问；此页不会修改 NAS 的网络配置。").font(TVType.caption).foregroundStyle(TVTheme.note)
                }
                if let inventoryError { Text(inventoryError).font(TVType.caption).foregroundStyle(TVTheme.note) }
            }.tvPageInsets()
        }.tvContinuousInformationPage().tvNavigationBack().accessibilityIdentifier("tv.network.info")
        .task {
            defer { loading = false }
            guard loadsNetworkInfo else { return }
            do {
                let reply = try await client.readDiscovered("SYNO.Core.Network.Interface", method: "list")
                try Task.checkCancellation()
                interfaces = (TVDSMClient.serviceRows(reply, keys: ["ifaces", "interfaces", "items", "list"]) ?? []).map { row in
                    let fields = [("接口", ["id", "name", "ifname"]), ("地址", ["ip", "ipaddr", "address"]), ("子网掩码", ["netmask", "mask"]),
                        ("网关", ["gateway"]), ("MAC", ["mac", "macaddr"]), ("MTU", ["mtu"]), ("速率", ["speed"]), ("状态", ["status", "link_status"])]
                    return Dictionary(uniqueKeysWithValues: fields.compactMap { label, keys in TVDSMClient.string(row, keys).map { (label, $0) } })
                }.filter { !$0.isEmpty }
                if interfaces.isEmpty { networkError = "DSM 未返回可展示的接口信息。" }
            } catch { if !Task.isCancelled { networkError = "网络接口信息未能读取：" + nasError(error) } }
            guard !Task.isCancelled, !usesSharedDashboard else { return }
            do { let result = try await client.discoverServices(); try Task.checkCancellation(); standaloneInventory = result }
            catch { if !Task.isCancelled { inventoryError = "服务信息未能读取：" + nasError(error) } }
        }
    }
}
private func tvDisplayAddress(_ url: URL) -> String {
    NetworkConnectionAddress.displayText(for: url) ?? "未提供"
}
@MainActor
private final class TVAgentLANDiscovery: ObservableObject {
    struct AgentCandidate: Identifiable, Equatable {
        let name: String
        let address: String
        let version: String?
        var id: String { name + "|" + address }
    }

    @Published private(set) var candidates: [AgentCandidate] = []
    @Published private(set) var isSearching = false
    private var browser: NWBrowser?

    func start() {
        stop()
        isSearching = true
        let params = NWParameters.tcp
        params.includePeerToPeer = false
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: "_nastart-agent._tcp", domain: nil), using: params)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            var parsed: [AgentCandidate] = []
            for result in results {
                guard case let .service(name, _, _, _) = result.endpoint else { continue }
                var address = ""
                var version: String?
                if case let .bonjour(record) = result.metadata {
                    let dict = record.dictionary
                    let host = dict["host"] ?? ""
                    let port = dict["port"] ?? "8787"
                    let scheme = dict["scheme"] ?? "http"
                    if !host.isEmpty { address = "\(scheme)://\(host):\(port)" }
                    version = dict["version"]
                }
                if !address.isEmpty {
                    parsed.append(AgentCandidate(name: name, address: address, version: version))
                }
            }
            Task { @MainActor [weak self] in
                self?.candidates = parsed.sorted { $0.name < $1.name }
            }
        }
        browser.stateUpdateHandler = { [weak self] state in
            if case .failed = state {
                Task { @MainActor [weak self] in self?.isSearching = false }
            }
        }
        self.browser = browser
        browser.start(queue: .main)
    }

    func stop() {
        browser?.cancel()
        browser = nil
        isSearching = false
    }
}

struct TVAgentStatusView: View {
    let client: TVDSMClient
    @State private var matches: [TVDiscoveredService] = []
    @State private var hostSnapshot: TVNASStatusSnapshot?
    @State private var loading = true
    @State private var error: String?
    @State private var reloadToken = UUID()
    @State private var showingMobilePairQR = false
    @StateObject private var lanDiscovery = TVAgentLANDiscovery()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .bottom) {
                    TVPageHeading(title: "Nastart Agent", subtitle: "局域网探测、主机实时监控与手机配对指引")
                    Spacer()
                    TVHeaderActionButton(title: "刷新探测", systemImage: "arrow.clockwise") {
                        reloadToken = UUID()
                        lanDiscovery.start()
                    }
                    .disabled(loading)
                }.focusSection()

                Text("通道与发现").font(TVType.section)
                TVInformationCard(rows: [
                    ("当前访问通道", "DSM HTTPS/HTTP 直连"),
                    ("局域网 mDNS 探测", lanSummaryText),
                    ("Docker Agent 容器", loading ? "检测中" : (matches.isEmpty ? "未在当前容器列表发现" : "\(matches.count) 项相关服务"))
                ])

                if !lanDiscovery.candidates.isEmpty {
                    Text("已发现的局域网 Agent").font(TVType.section)
                    ForEach(lanDiscovery.candidates) { candidate in
                        TVInformationCard(rows: [
                            ("服务名称", candidate.name),
                            ("访问地址", candidate.address),
                            ("Agent 版本", candidate.version ?? "未提供")
                        ])
                    }
                }

                ForEach(matches) { service in
                    TVInformationCard(rows: [
                        ("容器名称", service.name),
                        ("运行状态", service.running.map { $0 ? "运行中" : "已停止" } ?? "未提供"),
                        ("详情", service.detail)
                    ])
                }

                if let hostSnapshot {
                    Text("主机实时状态（DSM 通道）").font(TVType.section)
                    TVInformationCard(rows: [
                        ("主机型号", [hostSnapshot.name, hostSnapshot.model].joined(separator: " · ")),
                        ("CPU / 内存 / 硬盘", "\(percentText(hostSnapshot.cpu)) · \(percentText(hostSnapshot.memory)) · \(percentText(hostSnapshot.storage))"),
                        ("系统温度", hostSnapshot.temperature.map { String(format: "%.0f °C", $0) } ?? "未提供"),
                        ("在线时长", hostSnapshot.uptimeText)
                    ])
                }

                TVFeatureSection(title: "Agent 增强能力与配对") {
                    VStack(spacing: 12) {
                        Button { showingMobilePairQR = true } label: {
                            TVSettingsNavRow(
                                title: "在手机上配对 / 部署 Agent",
                                value: "扫码打开移动端的 6 位码配对与安装向导",
                                symbol: "qrcode"
                            )
                        }
                        .accessibilityIdentifier("tv.agent.mobileGuideQR")

                        NavigationLink { TVDeviceOverview(client: client) } label: {
                            TVSettingsNavRow(
                                title: "查看主机资源详况",
                                value: "存储容量、CPU、内存与系统温度监控",
                                symbol: "chart.line.uptrend.xyaxis"
                            )
                        }
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focusSection()
                }

                TVInformationCard(rows: [
                    ("主机遥测增强", "实时 CPU / 内存 / 磁盘温度与容器占用，支持 15 分钟健康巡检"),
                    ("证书与域名哨兵", "外网可用性与 SSL 证书到期预警（需在 iPhone/iPad 端配对认证）"),
                    ("只读安全原则", "Agent 与电视端均不改动或写入任何媒体源目录及 NAS 文件")
                ])

                if let error { Text(error).font(TVType.caption).foregroundStyle(TVTheme.accent) }
            }.tvPageInsets()
        }.tvContinuousInformationPage().tvNavigationBack().accessibilityIdentifier("tv.agent.status")
        .sheet(isPresented: $showingMobilePairQR) {
            if let guideURL = URL(string: "https://nastart.lagransun.cn/support.html#agent") {
                TVServiceQRView(url: guideURL)
            }
        }
        .onAppear { lanDiscovery.start() }
        .onDisappear { lanDiscovery.stop() }
        .task(id: reloadToken) {
            loading = true
            error = nil
            defer { loading = false }
            async let discoveryTask = client.discoverServices()
            async let snapshotTask = client.statusSnapshot()
            do {
                let result = try await discoveryTask
                try Task.checkCancellation()
                matches = result.services.filter {
                    ($0.name + $0.detail).lowercased().filter { $0.isLetter || $0.isNumber }.contains("nastartagent")
                }
            } catch {
                if !Task.isCancelled { self.error = nasError(error) }
            }
            hostSnapshot = try? await snapshotTask
        }
    }

    private var lanSummaryText: String {
        if !lanDiscovery.candidates.isEmpty {
            return "已发现 \(lanDiscovery.candidates.count) 台局域网节点"
        }
        return lanDiscovery.isSearching ? "正在扫描 _nastart-agent._tcp…" : "暂未发现局域网广播"
    }

    private func percentText(_ value: Double?) -> String {
        value.map { String(format: "%.0f%%", min(100, max(0, $0))) } ?? "—"
    }
}
struct TVPlayerSettingsView: View {
    private enum RowFocus: Hashable {
        case hdr, subtitles, audio, engine, openMode, connections
    }

    @FocusState private var focusedRow: RowFocus?
    @State private var rememberedRow: RowFocus?
    @State private var hdrPrefs = TVHDRPreferences.load()
    @State private var subtitlePrefs = TVSubtitlePreferences.load()
    @AppStorage(AudioTextDisplayPreferences.storageKey) private var audioTextDisplayRaw = AudioTextDisplayMode.system.rawValue
    @AppStorage(AudioQueueSwitchingPreferences.defaultsKey) private var audioQueueScopeRaw = AudioQueueSwitchingScope.library.rawValue

    private var audioTextDisplayTitle: String {
        (AudioTextDisplayMode(rawValue: audioTextDisplayRaw) ?? .system).title
    }

    private var audioQueueScopeTitle: String {
        (AudioQueueSwitchingScope(rawValue: audioQueueScopeRaw) ?? .library).title
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "播放器", subtitle: "画面、字幕与音频")

                TVFeatureSection(title: "播放偏好") {
                    VStack(spacing: 12) {
                        NavigationLink { TVHDRSettingsView() } label: {
                            TVSettingsNavRow(
                                title: "画面与 HDR",
                                value: "\(hdrPrefs.dynamicRangeMode.title) · \(hdrPrefs.matchFrameRate ? "匹配帧率" : "固定刷新率")",
                                symbol: "sparkles.tv"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .hdr)
                        .accessibilityIdentifier("tv.player.settings.hdr")

                        NavigationLink { TVSubtitleSettingsView() } label: {
                            TVSettingsNavRow(
                                title: "字幕样式",
                                value: "\(subtitlePrefs.sizePreset.title) · \(subtitlePrefs.verticalPosition.title)",
                                symbol: "captions.bubble"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .subtitles)
                        .accessibilityIdentifier("tv.player.settings.subtitles")

                        NavigationLink { TVAudioSettingsView() } label: {
                            TVSettingsNavRow(
                                title: "音频播放",
                                value: "\(audioTextDisplayTitle) · \(audioQueueScopeTitle)",
                                symbol: "music.note.list"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .audio)
                        .accessibilityIdentifier("tv.player.settings.audio")
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "默认方式") {
                    VStack(spacing: 12) {
                        Button {} label: {
                            TVSettingsInfoRow(
                                title: "视频播放引擎",
                                value: PlaybackEngineAvailability.videoEngineSummary,
                                symbol: "cpu"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .engine)
                        .accessibilityIdentifier("tv.player.settings.engine")

                        Button {} label: {
                            TVSettingsInfoRow(
                                title: "默认打开方式",
                                value: "App 内优先",
                                symbol: "play.rectangle"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .openMode)
                        .accessibilityIdentifier("tv.player.settings.openMode")
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "影音服务") {
                    NavigationLink { TVConnectionsView() } label: {
                        TVSettingsNavRow(
                            title: "连接管理",
                            value: "管理影音授权",
                            symbol: "externaldrive.badge.person.crop"
                        )
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focused($focusedRow, equals: .connections)
                    .accessibilityIdentifier("tv.player.settings.connections")
                    .focusSection()
                }
            }.tvPageInsets()
        }
        .tvContinuousInformationPage()
        .tvNavigationBack()
        .accessibilityIdentifier("tv.player.settings")
        .defaultFocus($focusedRow, rememberedRow ?? .hdr, priority: .userInitiated)
        .onChange(of: focusedRow) { value in
            if let value { rememberedRow = value }
        }
        .onAppear {
            hdrPrefs = TVHDRPreferences.load()
            subtitlePrefs = TVSubtitlePreferences.load()
            if let rememberedRow { focusedRow = rememberedRow }
        }
    }
}

private struct TVSettingsNavRow: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        HStack(spacing: 20) {
            TVIconBadge(symbol: symbol, emphasized: true)
            Text(title).font(TVType.body.weight(.semibold))
            Spacer(minLength: 16)
            Text(value)
                .font(TVType.caption)
                .foregroundStyle(TVTheme.note)
                .lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(TVTheme.note)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TVSettingsInfoRow: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        HStack(spacing: 20) {
            TVIconBadge(symbol: symbol, emphasized: true)
            Text(title).font(TVType.body.weight(.semibold))
            Spacer(minLength: 16)
            Text(value)
                .font(TVType.caption)
                .foregroundStyle(TVTheme.note)
                .lineLimit(1)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TVHDRSettingsView: View {
    private enum HDRFocus: Hashable {
        case mode(TVDynamicRangeMode), matchFrameRate
    }

    @State private var hdrPrefs = TVHDRPreferences.load()
    @FocusState private var focusedItem: HDRFocus?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "画面与 HDR", subtitle: "动态范围与刷新率输出")

                Text(AVPlayer.eligibleForHDRPlayback ? "当前显示通道支持 HDR / 杜比视界输出。" : "当前显示通道仅报告 SDR，可在系统设置开启匹配动态范围。")
                    .font(TVType.caption)
                    .foregroundStyle(TVTheme.note)

                TVFeatureSection(title: "动态范围模式") {
                    VStack(spacing: 12) {
                        ForEach(TVDynamicRangeMode.allCases) { mode in
                            TVOptionCard(
                                title: mode.title,
                                subtitle: mode.summary,
                                symbol: hdrPrefs.dynamicRangeMode == mode ? "tv.fill" : "tv",
                                selected: hdrPrefs.dynamicRangeMode == mode
                            ) {
                                hdrPrefs.dynamicRangeMode = mode
                                hdrPrefs.save()
                            }
                            .focused($focusedItem, equals: .mode(mode))
                        }
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "显示匹配") {
                    TVSettingsToggleRow(
                        title: "匹配片源帧率与动态范围",
                        subtitle: "随视频流自动切换刷新率与 HDR",
                        symbol: hdrPrefs.matchFrameRate ? "sparkles.tv.fill" : "sparkles.tv",
                        isOn: Binding(
                            get: { hdrPrefs.matchFrameRate },
                            set: { newValue in
                                hdrPrefs.matchFrameRate = newValue
                                hdrPrefs.save()
                            }
                        )
                    )
                    .focused($focusedItem, equals: .matchFrameRate)
                    .focusSection()
                }
            }.tvPageInsets()
        }
        .tvContinuousInformationPage()
        .tvNavigationBack()
        .defaultFocus($focusedItem, .mode(hdrPrefs.dynamicRangeMode), priority: .userInitiated)
        .onAppear { hdrPrefs = TVHDRPreferences.load() }
    }
}

private struct TVSubtitleSettingsView: View {
    private enum SubtitleFocus: Hashable {
        case size(TVSubtitleSizePreset), position(TVSubtitleVerticalPosition)
    }

    @State private var subtitlePrefs = TVSubtitlePreferences.load()
    @FocusState private var focusedItem: SubtitleFocus?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "字幕样式", subtitle: "默认字号与屏幕位置")

                Text("当前：字号 \(subtitlePrefs.sizePreset.title) · 位置 \(subtitlePrefs.verticalPosition.title)")
                    .font(TVType.caption)
                    .foregroundStyle(TVTheme.note)

                TVFeatureSection(title: "字号") {
                    HStack(spacing: TVLayout.gap) {
                        ForEach(TVSubtitleSizePreset.allCases) { preset in
                            TVOptionCard(
                                title: preset.title,
                                symbol: "textformat.size",
                                selected: subtitlePrefs.sizePreset == preset
                            ) {
                                subtitlePrefs.sizePreset = preset
                                subtitlePrefs.save()
                            }
                            .focused($focusedItem, equals: .size(preset))
                        }
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "位置") {
                    HStack(spacing: TVLayout.gap) {
                        ForEach(TVSubtitleVerticalPosition.allCases) { pos in
                            TVOptionCard(
                                title: pos.title,
                                symbol: "rectangle.bottomhalf.inset.filled",
                                selected: subtitlePrefs.verticalPosition == pos
                            ) {
                                subtitlePrefs.verticalPosition = pos
                                subtitlePrefs.save()
                            }
                            .focused($focusedItem, equals: .position(pos))
                        }
                    }
                    .focusSection()
                }

                Text("字幕时间微调可在视频播放控制栏中实时调整。")
                    .font(TVType.caption)
                    .foregroundStyle(TVTheme.note)
            }.tvPageInsets()
        }
        .tvContinuousInformationPage()
        .tvNavigationBack()
        .defaultFocus($focusedItem, .size(subtitlePrefs.sizePreset), priority: .userInitiated)
        .onAppear { subtitlePrefs = TVSubtitlePreferences.load() }
    }
}

private struct TVAudioSettingsView: View {
    private enum AudioFocus: Hashable {
        case textDisplay(AudioTextDisplayMode), queueScope(AudioQueueSwitchingScope), particles
    }

    @AppStorage(AudioTextDisplayPreferences.storageKey) private var audioTextDisplayRaw = AudioTextDisplayMode.system.rawValue
    @AppStorage(AudioQueueSwitchingPreferences.defaultsKey) private var audioQueueScopeRaw = AudioQueueSwitchingScope.library.rawValue
    @AppStorage(TVAudioStagePreferences.particlesEnabledKey) private var audioParticlesEnabled = true
    @FocusState private var focusedItem: AudioFocus?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "音频播放", subtitle: "歌词显示、切歌范围与视觉效果")

                TVFeatureSection(title: "歌词与曲目文本") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: TVLayout.gap) {
                            ForEach(AudioTextDisplayMode.allCases) { mode in
                                TVOptionCard(
                                    title: mode.title,
                                    symbol: "textformat",
                                    selected: audioTextDisplayRaw == mode.rawValue
                                ) {
                                    audioTextDisplayRaw = mode.rawValue
                                }
                                .focused($focusedItem, equals: .textDisplay(mode))
                            }
                        }
                        Text("仅影响界面展示，不改变曲目与歌词匹配。")
                            .font(TVType.caption)
                            .foregroundStyle(TVTheme.note)
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "上下曲切换范围") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: TVLayout.gap) {
                            ForEach(AudioQueueSwitchingScope.allCases) { scope in
                                TVOptionCard(
                                    title: scope.title,
                                    symbol: "music.note.list",
                                    selected: audioQueueScopeRaw == scope.rawValue,
                                    identifier: "tv.settings.audio_queue_scope.\(scope.rawValue)"
                                ) {
                                    audioQueueScopeRaw = scope.rawValue
                                }
                                .focused($focusedItem, equals: .queueScope(scope))
                            }
                        }
                        Text("歌单与文件夹始终保持当前列表内切换。")
                            .font(TVType.caption)
                            .foregroundStyle(TVTheme.note)
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "视觉效果") {
                    TVSettingsToggleRow(
                        title: "正在播放页两翼背景微粒",
                        subtitle: "播放时低亮度缓慢漂动，暂停自动停止",
                        symbol: audioParticlesEnabled ? "sparkles" : "circle.slash",
                        isOn: $audioParticlesEnabled,
                        identifier: "tv.settings.audio_particles"
                    )
                    .focused($focusedItem, equals: .particles)
                    .focusSection()
                }
            }.tvPageInsets()
        }
        .tvContinuousInformationPage()
        .tvNavigationBack()
        .defaultFocus($focusedItem, .textDisplay(AudioTextDisplayMode(rawValue: audioTextDisplayRaw) ?? .system), priority: .userInitiated)
    }
}
struct TVPlusView: View {
    #if DEBUG
    @AppStorage("debug.nastart.plusOverride") private var debugPlusOverride = false
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #endif

    private var membership: NastartPlusMembership {
        #if DEBUG
        return debugPlusOverride ? .active : .unavailable
        #else
        return .unavailable
        #endif
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                NastartPlusOverview(membership: membership,
                    surface: AnyView(Color.clear.tvCardSurface(radius: TVLayout.radius)))

                #if DEBUG
                TVFeatureSection(title: "调试") {
                    TVSettingsToggleRow(
                        title: "调试模式 · 模拟 Plus 会员",
                        subtitle: "仅 Debug 构建可见。开启后可验证 Plus 权益与主题联动预览。",
                        symbol: "wrench.and.screwdriver",
                        isOn: $debugPlusOverride,
                        identifier: "tv.plus.debug_override"
                    )
                    .opacity(0.86)
                }
                #endif
            }
            .tvPageInsets()
        }.tvContinuousInformationPage().tvNavigationBack().accessibilityIdentifier("tv.plus.info")
    }
}


struct TVPrivacySecurity: View {
    private enum PrivacyFocus: Hashable {
        case connections, dataStorage
    }

    @EnvironmentObject private var state: TVAppState
    @FocusState private var focusedRow: PrivacyFocus?
    @State private var rememberedRow: PrivacyFocus?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "隐私与安全", subtitle: "凭据存系统钥匙串，数据保留在本机与已授权服务")

                TVFeatureSection(title: "凭据与连接") {
                    VStack(spacing: 12) {
                        TVInformationCard(rows: [
                            ("NAS 登录配置", state.nasAccount == nil ? "未配置" : "已配置"),
                            ("影音授权配置", state.account == nil ? "未配置" : "已配置"),
                            ("NAS 协议配置", state.nasAccount.map { $0.server.scheme == "https" ? "HTTPS" : "HTTP · 未加密" } ?? "未配置")
                        ])

                        NavigationLink { TVConnectionsView() } label: {
                            TVSettingsNavRow(
                                title: "连接管理",
                                value: "查看或移除授权",
                                symbol: "key"
                            )
                        }
                        .buttonStyle(TVTileStyle(scalesOnFocus: false))
                        .focused($focusedRow, equals: .connections)
                        .accessibilityIdentifier("tv.privacy.connections")
                    }
                    .focusSection()
                }

                TVFeatureSection(title: "说明") {
                    NavigationLink { TVPrivacyDataDetailView() } label: {
                        TVSettingsNavRow(
                            title: "数据保存说明",
                            value: "钥匙串、本机与同步",
                            symbol: "doc.text"
                        )
                    }
                    .buttonStyle(TVTileStyle(scalesOnFocus: false))
                    .focused($focusedRow, equals: .dataStorage)
                    .focusSection()
                    .accessibilityIdentifier("tv.privacy.storageDetail")
                }
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .defaultFocus($focusedRow, rememberedRow ?? .connections, priority: .userInitiated)
        .onChange(of: focusedRow) { value in
            if let value { rememberedRow = value }
        }
        .onAppear {
            if let rememberedRow { focusedRow = rememberedRow }
        }
    }
}

private struct TVPrivacyDataDetailView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: "数据保存说明", subtitle: "此电视的凭据与本地内容存放方式")
                VStack(alignment: .leading, spacing: 16) { NastartPrivacyDataRows() }
                    .padding(30)
                    .tvCardSurface(radius: TVLayout.radius)
                    .focusable()
            }.tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
    }
}

struct TVCertificateSecurity: View {
    let client: TVDSMClient
    @State private var certificates: [[String: String]] = []
    @State private var error: String?
    @State private var loading = true
    @State private var reload = UUID()
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                HStack { TVPageHeading(title: "证书安全", subtitle: "当前连接保护与 NAS 证书清单"); Spacer()
                    TVHeaderActionButton(title: "检查证书", systemImage: "arrow.clockwise") { reload = UUID() }.disabled(loading)
                }.focusSection()
                TVInformationCard(rows: [("协议", client.server.scheme?.uppercased() ?? "未知"),
                    ("系统校验", client.server.scheme == "https" ? "使用系统 TLS 信任校验" : "当前为 HTTP，不提供 TLS 保护"),
                    ("自定义证书信任", "未配置")])
                Text("NAS 管理证书").font(TVType.section)
                Text("此清单由 DSM 提供；不据此推断当前连接使用了哪张证书。").font(TVType.caption).foregroundStyle(TVTheme.note)
                if loading { ProgressView("正在读取证书") }
                if let error { Text(error).font(TVType.body).foregroundStyle(TVTheme.note) }
                ForEach(Array(certificates.enumerated()), id: \.offset) { _, cert in
                    TVInformationCard(rows: [("证书", cert["name"] ?? "未提供"), ("签发者", cert["issuer"] ?? "未提供"), ("有效期至", cert["until"] ?? "未提供")])
                }
                if !loading && error == nil && certificates.isEmpty { Text("DSM 未返回证书条目。").font(TVType.body) }
            }.tvPageInsets()
        }.tvPageTheme(continuousCanvas: true).tvNavigationBack()
        .task(id: reload) {
            loading = true; error = nil
            defer { loading = false }
            do {
                let data = try await client.readDiscovered("SYNO.Core.Certificate.CRT", method: "list"); try Task.checkCancellation()
                let rows = (data["certificates"] ?? data["items"]) as? [[String: Any]] ?? []
                certificates = rows.map { row in
                    func text(_ keys: [String]) -> String {
                        for key in keys {
                            if let value = row[key] as? String, !value.isEmpty { return value }
                            if let date = row[key] as? NSNumber { return Date(timeIntervalSince1970: date.doubleValue).formatted(date: .abbreviated, time: .omitted) }
                        }
                        return "未提供"
                    }
                    return ["name": text(["desc", "subject", "common_name"]), "issuer": text(["issuer", "issuer_name"]), "until": text(["valid_till", "valid_until", "not_after"])]
                }
            } catch { if !Task.isCancelled { self.error = nasError(error) } }
        }
    }
}
