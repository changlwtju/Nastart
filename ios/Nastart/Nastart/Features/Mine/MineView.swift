import SwiftUI
import StoreKit
import UIKit
import WebKit
import NetworkMedia
import UniformTypeIdentifiers

struct MineView: View {
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @EnvironmentObject private var appearanceStore: AppearanceStore
    @State private var showSignOutConfirm = false

    private enum AppearancePane {
        case appearance, themes, preview(LaunchpadTheme)

        var title: LocalizedStringKey {
            switch self {
            case .appearance: "mine.appearance.title"
            case .themes: "mine.appearance.theme.gallery"
            case .preview: "mine.appearance.theme.preview"
            }
        }
    }

    @State private var appearancePane: AppearancePane?

    private enum AppearanceLevel: Hashable {
        case settings, gallery, preview
    }

    private var appearanceLevel: AppearanceLevel? {
        switch appearancePane {
        case .appearance: .settings
        case .themes: .gallery
        case .preview: .preview
        case nil: nil
        }
    }

    var body: some View {
        NavigationStack {
            NastartStackedPage { leadingWidth in
                HStack(alignment: .top, spacing: 0) {
                    settingsList(inlineAppearance: leadingWidth != nil)
                        .frame(width: appearancePane == nil ? nil : leadingWidth)
                        .accessibilityHidden(appearancePane != nil && leadingWidth == nil)
                        .allowsHitTesting(appearancePane == nil || leadingWidth != nil)
                        .frame(width: appearancePane != nil && leadingWidth == nil ? 0 : nil)
                        .clipped()
                    if let appearancePane {
                        embeddedAppearance(appearancePane)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .nastartPageTheme(continuousCanvas: true)
            .nastartRootNavigationTitle("tab.mine")
            .confirmationDialog("mine.sign_out.confirm", isPresented: $showSignOutConfirm, titleVisibility: .visible) {
                Button("mine.sign_out", role: .destructive) {
                    Task {
                        dataStore.clearConnectionData()
                        await connectionStore.signOut()
                    }
                }
                Button("action.cancel", role: .cancel) {}
            } message: {
                Text("mine.sign_out.message")
            }
        }
        .onChange(of: appearanceStore.launchpadTheme) { selected in
            if selected != .commandCenter { appearancePane = nil }
        }
        .onChange(of: entitlementStore.hasPlus) { _ in
            if entitlementStore.effectiveLaunchpadTheme(appearanceStore.launchpadTheme) != .commandCenter {
                appearancePane = nil
            }
        }
    }

    private func settingsList(inlineAppearance: Bool) -> some View {
        List {
            Section {
                settingsRowLink(destination: .plus)
                #if DEBUG
                Toggle(isOn: $entitlementStore.isDebugPlusOverrideEnabled) {
                    NastartSettingsItemLabel(titleKey: "plus.debug.override.title",
                                             fallback: "调试模式 · 模拟 Plus 会员",
                                             symbol: "wrench.and.screwdriver")
                }
                .tint(AppTheme.accent)
                .frame(minHeight: AppTheme.standardRowContentMinHeight)
                .accessibilityIdentifier("mine.plus.debug_toggle")
                #endif
                settingsRowLink(destination: .icloud)
            } header: {
                NastartSectionHeader40(title: "mine.section.account", isFirstSection: true)
                    .accessibilityIdentifier("mine.section.account")
            }
            .nastartListSection()

            Section {
                settingsRowLink(destination: .appearance, inlineAppearance: inlineAppearance)
                settingsRowLink(destination: .player)
                settingsRowLink(destination: .privacy)
            } header: {
                NastartSectionHeader40(title: "mine.section.preferences")
                    .accessibilityIdentifier("mine.section.preferences")
            }
            .nastartListSection()

            Section {
                settingsRowLink(destination: .help)
                NavigationLink {
                    ThirdPartyAcknowledgementsView()
                } label: {
                    NastartSettingsItemLabel(
                        titleKey: "mine.licenses.title",
                        fallback: "第三方许可与致谢",
                        symbol: "doc.text"
                    )
                    .frame(minHeight: AppTheme.standardRowContentMinHeight)
                }
                .accessibilityIdentifier("mine.settings.licenses")
            } header: {
                NastartSectionHeader40(title: "mine.section.support")
                    .accessibilityIdentifier("mine.section.support")
            }
            .nastartListSection()

            Section {
                MineSignOutRow(canSignOut: connectionStore.isConnected, message: signOutInfoText) {
                    showSignOutConfirm = true
                }
                .frame(minHeight: AppTheme.standardRowContentMinHeight)

                if !connectionStore.isConnected && dataStore.isRestoringConnection {
                    Label("mine.sign_out.restoring", systemImage: "arrow.triangle.2.circlepath")
                        .font(.footnote)
                        .foregroundStyle(DeviceInformationStyle.note)
                } else if !connectionStore.isConnected && dataStore.connectionRecoveryState == .failed {
                    Label(dataStore.connectionRecoveryRejection?.errorDescription
                            ?? NSLocalizedString("connect.restore.failed_detail", comment: ""),
                          systemImage: "wifi.exclamationmark")
                        .font(.footnote)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
            } header: {
                NastartSectionHeader40(title: "mine.section.nas_connection")
                    .accessibilityIdentifier("mine.section.nas_connection")
            }
            .nastartListSection()
        }
        .environment(\.defaultMinListRowHeight, AppTheme.standardRowMinHeight)
        .nastartFeatureListSpacing()
        .nastartPageList()
        .nastartStackedRoot()
        .scrollContentBackground(.hidden)
    }

    private func embeddedAppearance(_ pane: AppearancePane) -> some View {
        let goBack = {
            switch pane {
            case .appearance: appearancePane = nil
            case .themes: appearancePane = .appearance
            case .preview: appearancePane = .themes
            }
        }
        return VStack(spacing: 0) {
            HStack {
                MediaNavigationActionButton(Text("action.back"), systemImage: "chevron.backward", action: goBack)
                    .accessibilityIdentifier("mine.stacked.appearance.back")
                Text(pane.title).font(.headline.weight(.regular)).accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .padding(.horizontal, MediaInformationPageLayout.edge)
            // The embedded stack does not get NavigationStack's retained parent views.
            // Keep each already-opened parent mounted; hide it from both touch and VoiceOver.
            ZStack {
                AppearanceSettingsView(showThemes: { appearancePane = .themes })
                    .modifier(AppearancePaneVisibility(isVisible: appearanceLevel == .settings))
                if appearanceLevel != .settings {
                    LaunchpadThemeGalleryView(showPreview: { appearancePane = .preview($0) })
                        .modifier(AppearancePaneVisibility(isVisible: appearanceLevel == .gallery))
                }
                if case .preview(let theme) = pane {
                    LaunchpadThemePreviewDetailView(theme: theme, closePreview: { appearancePane = nil })
                }
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .accessibilityAction(.escape) { goBack() }
    }

    private func settingsRowLink(destination: NastartSettingsDestination, inlineAppearance: Bool = false) -> some View {
        Group {
            if destination == .appearance && inlineAppearance {
                Button { appearancePane = .appearance } label: {
                    settingsLabel(destination).contentShape(Rectangle())
                }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(appearancePane == nil ? [] : .isSelected)
            } else {
                NavigationLink { settingsDestination(destination) } label: { settingsLabel(destination) }
            }
        }
        .accessibilityIdentifier("mine.settings." + destination.rawValue)
    }

    @ViewBuilder private func settingsLabel(_ destination: NastartSettingsDestination) -> some View {
        if destination == .plus || destination == .appearance {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppTheme.controlSpacing) {
                    NastartSettingsItemLabel(destination: destination).fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 8)
                    settingsValue(destination).fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: 6) {
                    NastartSettingsItemLabel(destination: destination)
                    settingsValue(destination).padding(.leading, AppTheme.informationTitleOffset)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: AppTheme.standardRowContentMinHeight)
        } else {
            NastartSettingsItemLabel(destination: destination)
                .frame(maxWidth: .infinity, minHeight: AppTheme.standardRowContentMinHeight, alignment: .leading)
        }
    }

    @ViewBuilder private func settingsValue(_ destination: NastartSettingsDestination) -> some View {
        if destination == .plus {
            Text(LocalizedStringKey(entitlementStore.hasPlus
                 ? (entitlementStore.isDebugPlusActive ? "plus.status.debug_active" : entitlementStore.plusStatus.titleKey)
                 : "plus.status.free"))
                .nastartCapsule(.status,
                                foreground: entitlementStore.hasPlus ? AppTheme.accentText : AppTheme.secondaryInk,
                                fill: entitlementStore.hasPlus ? AppTheme.softAccent : AppTheme.pillFill)
        } else if destination == .appearance {
            let active = entitlementStore.effectiveLaunchpadTheme(appearanceStore.launchpadTheme)
            HStack(spacing: 6) {
                if appearancePane != nil {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text(LocalizedStringKey(active.titleKey))
                    .nastartTextRole(.helperStatus)
                    .foregroundStyle(AppTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func settingsDestination(_ destination: NastartSettingsDestination) -> some View {
        switch destination {
        case .plus: PlusView()
        case .appearance: AppearanceSettingsView()
        case .player: PlayerSettingsView()
        case .icloud: SyncSettingsView()
        case .privacy: PrivacySecurityView()
        case .help: HelpAboutView()
        }
    }

    private var signOutInfoText: String {
        if connectionStore.isConnected {
            return String(
                format: NSLocalizedString("mine.sign_out.connected_footer %@", comment: ""),
                dataStore.device.name
            )
        }
        return NSLocalizedString("mine.sign_out.footer", comment: "")
    }
}

/// The account-backed root owns the action; the row itself never reads account state.
private struct MineSignOutRow: View {
    let canSignOut: Bool
    let message: String
    let requestSignOut: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(role: .destructive, action: requestSignOut) {
                HStack(spacing: AppTheme.informationRowGap) {
                    NastartRowIcon(symbol: "rectangle.portrait.and.arrow.right", color: .red)
                    Text("mine.sign_out")
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(!canSignOut)
            .accessibilityIdentifier("mine.sign_out.action")
            ContextInfoButton(message: message)
        }
    }
}

private struct ContextInfoButton: View {
    let message: String
    @State private var showMessage = false

    var body: some View {
        Button {
            showMessage = true
        } label: {
            Image(systemName: "exclamationmark.circle")
                .font(.body.weight(.medium))
                .foregroundStyle(AppTheme.accent)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        // Borderless keeps this a separate tap target from the sign-out button in the same List row.
        .buttonStyle(.borderless)
        .accessibilityLabel(Text("action.info"))
        .accessibilityIdentifier("mine.sign_out.info")
        .alert(Text("action.info"), isPresented: $showMessage) {
            Button("action.ok", role: .cancel) {}
        } message: {
            Text(message)
        }
    }
}

private struct AppearancePaneVisibility: ViewModifier {
    let isVisible: Bool

    func body(content: Content) -> some View {
        content.opacity(isVisible ? 1 : 0)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
    }
}

private struct PlusView: View {
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @State private var showOfferCodeRedemption = false
    private var membership: NastartPlusMembership {
        if entitlementStore.hasPlus {
            return .active
        }
        switch entitlementStore.plusStatus {
        case .free: return .free
        case .active: return .active
        case .expired: return .expired
        case .unavailable: return .unavailable
        }
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                NastartPlusOverview(membership: membership, surface: AnyView(NastartSurfaceBackground()),
                                    subscriptionStore: entitlementStore)

                Button {
                    showOfferCodeRedemption = true
                } label: {
                    HStack(spacing: 12) {
                        NastartIconBadge(symbol: "ticket", side: 32, iconSize: 15, cornerRadius: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("兑换 App Store 优惠码")
                                .nastartTextRole(.rowTitle, weight: .medium)
                                .foregroundStyle(AppTheme.primaryInk)
                            Text("支持官方订阅优惠码；永久版促销码可在 App Store 兑换后恢复购买")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                    .padding(16)
                    .frame(maxWidth: 640, alignment: .leading)
                    .nastartCard()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("plus.redeem_offer_code")

                #if DEBUG
                PlusDebugSimulationCard(
                    titleKey: "plus.debug.override.title",
                    detailKey: "plus.debug.override.detail"
                )
                .frame(maxWidth: 640)
                #endif
            }
            .nastartFeaturePageContent().padding(.bottom, 24)
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle("mine.plus.title").navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .offerCodeRedemption(isPresented: $showOfferCodeRedemption) { _ in
            Task { await entitlementStore.refreshEntitlements() }
        }
        .task {
            async let catalog: Void = entitlementStore.loadProducts()
            await entitlementStore.refreshEntitlements()
            await catalog
        }
    }
}

#if DEBUG
private struct PlusDebugSimulationCard: View {
    @EnvironmentObject private var entitlementStore: EntitlementStore
    let titleKey: LocalizedStringKey
    let detailKey: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $entitlementStore.isDebugPlusOverrideEnabled) {
                HStack(spacing: 10) {
                    NastartIconBadge(symbol: "wrench.and.screwdriver", side: 32, iconSize: 14, cornerRadius: 8)
                    Text(titleKey)
                        .nastartTextRole(.rowTitle, weight: .medium)
                        .foregroundStyle(AppTheme.primaryInk)
                }
            }
            .tint(AppTheme.accent)
            .accessibilityIdentifier("plus.debug.override.toggle")

            Text(detailKey)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background { NastartSurfaceBackground() }
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(entitlementStore.isDebugPlusOverrideEnabled ? AppTheme.accent.opacity(0.35) : AppTheme.hairline, lineWidth: 0.75)
        }
        .frame(maxWidth: 760, alignment: .leading)
        .frame(maxWidth: .infinity)
    }
}
#endif

/// 语言与显示模式两行。正式设置页与离线界面测试共用同一份绑定代码；
/// 存储位置由宿主的 `defaultAppStorage` 决定（正式环境为标准偏好域）。
struct AppearanceModeRows: View {
    @AppStorage(AppLanguage.storageKey) private var appLanguageRaw = AppLanguage.system.rawValue
    @AppStorage(AppThemeMode.storageKey) private var appThemeModeRaw = AppThemeMode.system.rawValue

    var body: some View {
        NastartAdaptiveMenuRow(
            title: "mine.appearance.language",
            symbol: "globe",
            selectedKey: LocalizedStringKey(selectedLanguage.titleKey),
            selection: $appLanguageRaw,
            localizedOptions: AppLanguage.allCases.map { ($0.rawValue, LocalizedStringKey($0.titleKey)) }
        )
        .accessibilityIdentifier("mine.appearance.language")

        NastartAdaptiveMenuRow(
            title: "mine.appearance.display",
            symbol: "circle.lefthalf.filled",
            selectedKey: LocalizedStringKey(selectedMode.titleKey),
            selection: $appThemeModeRaw,
            localizedOptions: AppThemeMode.allCases.map { ($0.rawValue, LocalizedStringKey($0.titleKey)) }
        )
        .accessibilityIdentifier("mine.appearance.display")
    }

    private var selectedLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRaw) ?? .system
    }

    private var selectedMode: AppThemeMode {
        AppThemeMode(rawValue: appThemeModeRaw) ?? .system
    }
}

/// 启动台卡片三项开关。紧凑指标/服务状态走 `AppearanceStore`，卡片副标题走 `@AppStorage`，
/// 与以往的绑定方式一致；宿主决定偏好域。
struct LaunchpadCardOptionRows: View {
    @EnvironmentObject private var appearanceStore: AppearanceStore
    @AppStorage(AppearancePreferenceKeys.showCardSubtitle) private var showCardSubtitle = false

    var body: some View {
        NastartLaunchpadCardRows(compactMetrics: $appearanceStore.compactMetrics,
            showServiceStatus: $appearanceStore.showServiceStatus, showCardSubtitle: $showCardSubtitle)
    }
}

private struct AppearanceSettingsView: View {
    @EnvironmentObject private var appearanceStore: AppearanceStore
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @Environment(\.dynamicTypeSize) private var textSize
    @ObservedObject private var mediaAppearance = MediaAppearancePreferences.shared

    var showThemes: (() -> Void)? = nil

    var body: some View {
        Form {
            #if DEBUG
            Section {
                Toggle(isOn: $entitlementStore.isDebugPlusOverrideEnabled) {
                    NastartIconRowLabel("plus.debug.override.title", symbol: "wrench.and.screwdriver")
                }
                .tint(AppTheme.accent)
                .accessibilityIdentifier("appearance.plus.debug_toggle")
            } footer: {
                Text("plus.debug.theme_banner")
            }.nastartListSection()
            #endif

            Section {
                AppearanceModeRows()
            }.nastartListSection()

            Section {
                Group {
                    if let showThemes {
                        Button(action: showThemes) { themeRow }.buttonStyle(.plain)
                    } else {
                        NavigationLink { LaunchpadThemeGalleryView() } label: { themeRow }
                    }
                }
                .accessibilityIdentifier("mine.appearance.theme.route")
                LaunchpadCardOptionRows()
                NavigationLink {
                    LaunchpadGroupOrderView()
                } label: {
                    NastartIconRowLabel("mine.appearance.group_order", symbol: "line.3.horizontal.decrease")
                }
            } header: {
                NastartSectionHeader40(title: "mine.appearance.launchpad")
            } footer: {
                Text("mine.appearance.theme.scope")
                    .nastartTextRole(.helperStatus)
            }.nastartListSection()

            Section {
                Toggle(isOn: $mediaAppearance.livePosterPreview) {
                    NastartIconRowLabel("mine.appearance.live_poster_preview", symbol: "film.stack")
                }
                .tint(AppTheme.accent)
                .accessibilityIdentifier("appearance.livePosterPreview")
                if mediaAppearance.livePosterPreview {
                    Toggle(isOn: $mediaAppearance.liveClipPreviewOnWiFi) {
                        NastartIconRowLabel("mine.appearance.live_clip_preview", symbol: "wifi")
                    }
                    .tint(AppTheme.accent)
                    .accessibilityIdentifier("appearance.liveClipPreviewOnWiFi")
                }
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .nastartFeatureSectionSpacing()
        .nastartPaneNavigationTitle("mine.appearance.title", embedded: showThemes != nil)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var themeRow: some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return HStack(spacing: 8) {
            layout {
                NastartIconRowLabel("mine.appearance.theme", symbol: "paintpalette")
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(LocalizedStringKey(selectedTheme.titleKey))
                    .nastartTextRole(.helperStatus)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, textSize.isAccessibilitySize ? AppTheme.informationTitleOffset : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showThemes != nil {
                Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: AppTheme.standardRowContentMinHeight)
        .contentShape(Rectangle())
    }

    private var selectedTheme: LaunchpadTheme {
        entitlementStore.effectiveLaunchpadTheme(appearanceStore.launchpadTheme)
    }
}

private struct LaunchpadThemeGalleryView: View {
    @EnvironmentObject private var appearanceStore: AppearanceStore
    @EnvironmentObject private var entitlementStore: EntitlementStore

    var showPreview: ((LaunchpadTheme) -> Void)? = nil

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                #if DEBUG
                PlusDebugSimulationCard(
                    titleKey: "plus.debug.override.title",
                    detailKey: "plus.debug.theme_banner"
                )
                #endif
                ForEach(LaunchpadTheme.allCases) { theme in
                    if let showPreview {
                        Button { showPreview(theme) } label: {
                            HStack(spacing: AppTheme.informationRowGap) {
                                NastartIconRowLabel(LocalizedStringKey(theme.titleKey), symbol: theme.symbolName)
                                Spacer(minLength: 8)
                                Image(systemName: theme == effectiveSelectedTheme ? "checkmark" : "chevron.forward")
                                    .foregroundStyle(AppTheme.secondaryInk)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, AppTheme.cardHorizontalInset)
                            .padding(.vertical, AppTheme.cardVerticalInset)
                            .frame(maxWidth: .infinity, minHeight: AppTheme.standardRowMinHeight, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .nastartSurface()
                        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous)
                                .stroke(theme == effectiveSelectedTheme ? AppTheme.accent.opacity(0.35) : AppTheme.hairline, lineWidth: 0.75)
                        }
                        .accessibilityIdentifier("mine.stacked.theme." + theme.rawValue)
                        .accessibilityAddTraits(theme == effectiveSelectedTheme ? .isSelected : [])
                    } else {
                        NavigationLink {
                            LaunchpadThemePreviewDetailView(theme: theme)
                        } label: {
                            LaunchpadThemeCardLabel(theme: theme, isSelected: theme == effectiveSelectedTheme)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("mine.theme.card." + theme.rawValue)
                    }
                }
            }
            .nastartPageContent()
        }
        .nastartPageTheme(continuousCanvas: true)
        .nastartPaneNavigationTitle("mine.appearance.theme.gallery", embedded: showPreview != nil)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var effectiveSelectedTheme: LaunchpadTheme {
        entitlementStore.effectiveLaunchpadTheme(appearanceStore.launchpadTheme)
    }
}

/// Gallery card content. Isolated hosts inject surfaces to avoid the production theme stores.
/// The decorative artwork is hidden from accessibility; title, description and status are read
/// together as one element of the surrounding link. At accessibility sizes the description is no
/// longer truncated and the status moves below the text instead of competing for the same row.
private struct LaunchpadThemeCardLabel: View {
    let theme: LaunchpadTheme
    let isSelected: Bool
    var isolatedSurface: AnyView? = nil
    var isolatedArtworkBackground: AnyView? = nil

    @Environment(\.dynamicTypeSize) private var typeSize

    private var textLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            LaunchpadThemePreviewArtwork(theme: theme, isolatedBackground: isolatedArtworkBackground)

            textLayout {
                VStack(alignment: .leading, spacing: 5) {
                    Text(LocalizedStringKey(theme.titleKey))
                        .nastartTextRole(.sectionTitle)
                        .foregroundStyle(.primary)
                    Text(LocalizedStringKey(theme.descriptionKey))
                        .nastartTextRole(.helperStatus)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .multilineTextAlignment(.leading)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                }
                .layoutPriority(1)

                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 8)
                }

                if isSelected {
                    Label("mine.appearance.theme.active", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accentText)
                        .fixedSize()
                } else if theme.isPremium {
                    Text("mine.appearance.theme.plus_badge")
                        .nastartCapsule(.badge, foreground: AppTheme.invertedForeground, fill: AppTheme.invertedBackground)
                }
            }
        }
        .padding(14)
        .background {
            if let isolatedSurface { isolatedSurface }
            else { NastartSurfaceBackground() }
        }
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 0.75)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LaunchpadThemePreviewDetailView: View {
    @Environment(\.showLaunchpad) private var showLaunchpad
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @EnvironmentObject private var appearanceStore: AppearanceStore

    let theme: LaunchpadTheme
    var closePreview: (() -> Void)? = nil
    @State private var appliedTheme = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    if theme.isPremium {
                        Text("mine.appearance.theme.plus_badge")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    Label(LocalizedStringKey(theme.titleKey), systemImage: theme.symbolName)
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("appearance.theme.preview.title")
                        .fixedSize(horizontal: false, vertical: true)
                    Text(LocalizedStringKey(theme.descriptionKey))
                        .font(.body)
                        .foregroundStyle(DeviceInformationStyle.note)
                }

                LaunchpadThemeTaskPreview(theme: theme)

                #if DEBUG
                if theme.isPremium {
                    PlusDebugSimulationCard(
                        titleKey: "plus.debug.override.title",
                        detailKey: "plus.debug.theme_banner"
                    )
                }
                #endif

                if isActive {
                    Label("mine.appearance.theme.active", systemImage: "checkmark.circle")
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("appearance.theme.preview.active")
                } else if canApply {
                    Button("mine.appearance.theme.apply") {
                        applyTheme()
                    }
                    .buttonStyle(NastartPillButtonStyle(size: .medium, tone: .inverted, expandsHorizontally: true))
                    .accessibilityIdentifier("appearance.theme.apply")
                } else {
                    #if DEBUG
                    Button("plus.debug.apply_theme") {
                        entitlementStore.isDebugPlusOverrideEnabled = true
                        applyTheme()
                    }
                    .buttonStyle(NastartPillButtonStyle(size: .medium, tone: .inverted, expandsHorizontally: true))
                    .accessibilityIdentifier("appearance.theme.debug_unlock_and_apply")
                    #else
                    NavigationLink {
                        PlusView()
                    } label: {
                        HStack {
                            Text("mine.appearance.theme.unlock")
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                    }
                    .buttonStyle(NastartPillButtonStyle(size: .medium, tone: .inverted, expandsHorizontally: true))

                    Text("mine.appearance.theme.locked_hint")
                        .font(.footnote)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .frame(maxWidth: .infinity, alignment: .center)
                    #endif
                }
            }
            .nastartPageContent()
        }
        .nastartPageTheme(continuousCanvas: true)
        .nastartPaneNavigationTitle("mine.appearance.theme.preview", embedded: closePreview != nil)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            guard appliedTheme else { return }
            appliedTheme = false
            showLaunchpad()
        }
    }

    private var isActive: Bool {
        entitlementStore.effectiveLaunchpadTheme(appearanceStore.launchpadTheme) == theme
    }

    private var canApply: Bool {
        !theme.isPremium || entitlementStore.canUse(.advancedThemes)
    }

    private func applyTheme() {
        appliedTheme = true
        appearanceStore.launchpadTheme = theme
        if let closePreview { closePreview() } else { dismiss() }
    }
}

private struct LaunchpadThemePreviewArtwork: View {
    let theme: LaunchpadTheme
    var isolatedBackground: AnyView? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            switch theme {
            case .cleanGrid:
                cleanPreview
            case .commandCenter:
                commandPreview
            case .glassDeck:
                glassPreview
            }
        }
        // This is a miniature illustration, not readable UI. Keep its composition stable while
        // the separate title, description and status continue to follow the user's text size.
        .dynamicTypeSize(.large)
        .frame(maxWidth: .infinity)
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 1)
        }
        // Decorative mock-up with fixed sample values (DSM, 11%, 2.9 TB); never real NAS state.
        .accessibilityHidden(true)
    }

    private var cleanPreview: some View {
        let bg = isolatedBackground ?? AnyView(AppTheme.groupedBackground)
        return VStack(alignment: .leading, spacing: 10) {
            previewHeader
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppTheme.secondarySurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
                }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                cleanGridCard(symbol: "server.rack", title: "DSM")
                cleanGridCard(symbol: "play.rectangle", title: "Jellyfin")
                cleanGridCard(symbol: "photo.on.rectangle", title: "相册")
                cleanGridCard(symbol: "arrow.down.circle", title: "下载")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(bg)
    }

    private var commandPreview: some View {
        let isDark = colorScheme == .dark
        let canvasColors: [Color] = isDark
            ? [Color(red: 0.05, green: 0.06, blue: 0.08), Color(red: 0.07, green: 0.09, blue: 0.12)]
            : [Color(red: 0.87, green: 0.89, blue: 0.93), Color(red: 0.91, green: 0.92, blue: 0.95)]
        let panelSurface = isDark ? Color(red: 0.11, green: 0.13, blue: 0.16) : Color(red: 0.985, green: 0.99, blue: 1.0)
        let strokeColor = AppTheme.accent.opacity(isDark ? 0.36 : 0.30)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Capsule().fill(AppTheme.accent).frame(width: 3, height: 14)
                Text("NAS 控制台")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryInk)
                Spacer()
                Text("CPU 11% · 2.9 TB")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(AppTheme.accent)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(panelSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(strokeColor, lineWidth: 1)
            }

            VStack(spacing: 4) {
                commandRow(symbol: "server.rack", title: "DSM", metric: "ONLINE", surface: panelSurface, stroke: strokeColor)
                commandRow(symbol: "play.rectangle", title: "Jellyfin", metric: "12 ms", surface: panelSurface, stroke: strokeColor)
                commandRow(symbol: "externaldrive", title: "存储池 1", metric: "24%", surface: panelSurface, stroke: strokeColor)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(LinearGradient(colors: canvasColors, startPoint: .top, endPoint: .bottom))
    }

    private var glassPreview: some View {
        let surface = Color.white.opacity(colorScheme == .dark ? 0.08 : 0.34)
        let borderColor = Color.white.opacity(colorScheme == .dark ? 0.18 : 0.45)
        return VStack(alignment: .leading, spacing: 7) {
            previewHeader
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(borderColor, lineWidth: 0.75)
                }

            VStack(spacing: 0) {
                previewService(symbol: "server.rack", title: "DSM", surface: surface, borderColor: borderColor)
                Divider().padding(.leading, 34)
                previewService(symbol: "play.rectangle", title: "Jellyfin", surface: surface, borderColor: borderColor)
            }
            .background(surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(borderColor, lineWidth: 0.75)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            LinearGradient(
                colors: AppTheme.glassColors(dark: colorScheme == .dark),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private func cleanGridCard(symbol: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: symbol)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 22, height: 22)
                    .background(AppTheme.softAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                Spacer()
                Circle().fill(Color.green).frame(width: 5, height: 5)
            }
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(AppTheme.primaryInk)
                .lineLimit(1)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.secondarySurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
        }
    }

    private func commandRow(symbol: String, title: String, metric: String, surface: Color, stroke: Color) -> some View {
        HStack(spacing: 7) {
            Rectangle()
                .fill(AppTheme.accent.opacity(0.85))
                .frame(width: 2.5, height: 18)
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 16)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.primaryInk)
                .lineLimit(1)
            Spacer()
            Text(metric)
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(AppTheme.secondaryInk)
            Circle().fill(Color.green).frame(width: 5, height: 5)
        }
        .padding(.trailing, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(surface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(stroke, lineWidth: 0.85)
        }
    }

    private var previewHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Nastart NAS")
                    .font(Font.caption.weight(.semibold))
                Text("DSM")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryInk)
            }
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryInk)
        }
        .foregroundStyle(AppTheme.primaryInk)
    }

    private func previewService(symbol: String, title: String, surface: Color, borderColor: Color) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.caption2)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 22, height: 22)
                .background(AppTheme.softAccent)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            Text(title)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
            Spacer()
            Circle().fill(Color.green).frame(width: 5, height: 5)
        }
        .foregroundStyle(AppTheme.primaryInk)
        .padding(.horizontal, 8)
        .frame(minHeight: 30)
        .background(surface)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(borderColor, lineWidth: 0.75)
        }
    }
}

private struct LaunchpadGroupOrderView: View {
    @AppStorage(AppearancePreferenceKeys.groupFavoritesExpanded) private var expandedFavorites = true
    @AppStorage(AppearancePreferenceKeys.groupMediaExpanded) private var expandedMedia = true
    @AppStorage(AppearancePreferenceKeys.groupDownloadsExpanded) private var expandedDownloads = true
    @AppStorage(AppearancePreferenceKeys.groupNetworkExpanded) private var expandedNetwork = true
    @AppStorage(AppearancePreferenceKeys.groupToolsExpanded) private var expandedTools = true
    @AppStorage(AppearancePreferenceKeys.groupOrder) private var groupOrderRaw = ServiceCategory.defaultOrderStorageValue

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $expandedFavorites) {
                    NastartIconRowLabel("category.favorites", symbol: ServiceCategory.favorites.symbolName)
                }
                Toggle(isOn: $expandedMedia) {
                    NastartIconRowLabel("category.media", symbol: ServiceCategory.media.symbolName)
                }
                Toggle(isOn: $expandedDownloads) {
                    NastartIconRowLabel("category.downloads", symbol: ServiceCategory.downloads.symbolName)
                }
                Toggle(isOn: $expandedNetwork) {
                    NastartIconRowLabel("category.network", symbol: ServiceCategory.network.symbolName)
                }
                Toggle(isOn: $expandedTools) {
                    NastartIconRowLabel("category.tools", symbol: ServiceCategory.tools.symbolName)
                }
            } header: {
                NastartSectionHeader40(title: "mine.appearance.group_default", isFirstSection: true)
            } footer: {
                Text("mine.appearance.group_footer")
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()

            Section {
                ForEach(orderedCategories) { category in
                    HStack {
                        NastartIconRowLabel(LocalizedStringKey(category.titleKey), symbol: category.symbolName)
                        Spacer()
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    .frame(minHeight: AppTheme.standardRowContentMinHeight)
                }
                .onMove(perform: moveGroup)
            } header: {
                NastartSectionHeader40(title: "mine.appearance.group_order")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("mine.appearance.group_order")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            EditButton()
        }
    }

    private var orderedCategories: [ServiceCategory] {
        ServiceCategory.ordered(from: groupOrderRaw)
    }

    private func moveGroup(from source: IndexSet, to destination: Int) {
        var categories = orderedCategories
        categories.move(fromOffsets: source, toOffset: destination)
        groupOrderRaw = ServiceCategory.storageValue(for: categories)
    }
}

private struct PlayerSettingsView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @AppStorage(AudioTextDisplayPreferences.storageKey) private var audioTextDisplayRaw = AudioTextDisplayMode.system.rawValue
    @AppStorage(AudioQueueSwitchingPreferences.defaultsKey) private var audioQueueScopeRaw = AudioQueueSwitchingScope.library.rawValue
    @State private var audioPassthrough = AudioStationPassthroughPreferences.load()

    var body: some View {
        Form {
            Section {
                NastartPlayerDefaultsRows()
            } header: {
                NastartSectionHeader40(title: "视频播放", isFirstSection: true)
            } footer: {
                Text("默认使用内置播放器，打开文件时也可切换外部播放器。")
                    .nastartTextRole(.helperStatus)
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()

            Section {
                NastartAdaptiveMenuRow(
                    title: "歌词与文本",
                    symbol: "text.bubble",
                    selectedTitle: AudioTextDisplayMode(rawValue: audioTextDisplayRaw)?.title
                        ?? AudioTextDisplayMode.system.title,
                    selection: $audioTextDisplayRaw,
                    options: AudioTextDisplayMode.allCases.map { ($0.rawValue, $0.title) }
                )
                .accessibilityIdentifier("mine.players.audio.text_display")

                NastartAdaptiveMenuRow(
                    title: "切歌范围",
                    symbol: "forward.end",
                    selectedTitle: compactQueueScopeTitle(
                        AudioQueueSwitchingScope(rawValue: audioQueueScopeRaw) ?? .library
                    ),
                    selection: $audioQueueScopeRaw,
                    options: AudioQueueSwitchingScope.allCases.map { ($0.rawValue, $0.title) }
                )
                .accessibilityIdentifier("mine.players.audio.queue_scope")

                NastartAdaptiveMenuRow(
                    title: "音频输出策略",
                    symbol: "waveform",
                    selectedTitle: compactDeliveryTitle(audioPassthrough.deliveryMode),
                    selection: $audioPassthrough.deliveryMode,
                    options: AudioStationDeliveryMode.allCases.map { ($0, $0.title) }
                )
                .accessibilityIdentifier("mine.players.audio.delivery_mode")

                if audioPassthrough.deliveryMode == .directPassthrough {
                    Toggle(isOn: $audioPassthrough.transcodesOnCellular) {
                        NastartIconRowLabel("mine.players.audio.cellular_mp3", symbol: "antenna.radiowaves.left.and.right")
                    }
                    .accessibilityIdentifier("mine.players.audio.cellular_mp3")
                }

                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("mine.players.audio.text_display_help")
                        Text("mine.players.audio.queue_scope_help")
                        Text("mine.players.audio.delivery_help")
                    }
                    .nastartTextRole(.helperStatus)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 4)
                } label: {
                    NastartIconRowLabel("mine.players.audio.rules_help", symbol: "info.circle")
                }
                .accessibilityIdentifier("mine.players.audio.help")
            } header: {
                NastartSectionHeader40(title: "音频播放")
            }
            .nastartListSection()
            .onChange(of: audioPassthrough) { prefs in
                prefs.save()
            }

            Section {
                if ExternalOpenTarget.installedPlayers.isEmpty {
                    HStack(spacing: AppTheme.informationRowGap) {
                        NastartRowIcon(symbol: "app.dashed", color: DeviceInformationStyle.note)
                        Text("mine.players.external_none")
                            .nastartTextRole(.rowTitle)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    .frame(minHeight: AppTheme.standardRowContentMinHeight, alignment: .leading)
                } else {
                    ForEach(ExternalOpenTarget.installedPlayers) { target in
                        HStack(spacing: AppTheme.informationRowGap) {
                            NastartRowIcon(symbol: "checkmark.circle")
                            Text(target.displayName)
                                .nastartTextRole(.rowTitle)
                        }
                        .frame(minHeight: AppTheme.standardRowContentMinHeight, alignment: .leading)
                    }
                }
            } header: {
                NastartSectionHeader40(title: "mine.players.external_installed")
            }.nastartListSection()

            Section {
                NastartPlayerIntegrationRows(state: integrationState)
            } header: {
                NastartSectionHeader40(title: "mine.players.integrations")
            } footer: { NastartPlayerIntegrationNotice() }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .nastartFeatureSectionSpacing()
        .navigationTitle("mine.players.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func compactQueueScopeTitle(_ scope: AudioQueueSwitchingScope) -> String {
        switch scope {
        case .library: return "整个曲库"
        case .collection: return "当前列表"
        }
    }

    private func compactDeliveryTitle(_ mode: AudioStationDeliveryMode) -> String {
        mode.badgeText
    }

    private func integrationState(for product: MediaServiceProduct) -> NastartPlayerServiceState {
        guard let status = dataStore.services.first(where: {
            $0.name.localizedCaseInsensitiveContains(product.rawValue)
                || $0.name.localizedCaseInsensitiveContains(product.title)
        })?.status else { return .notObserved }
        switch status {
        case .online: return .online
        case .installed: return .installed
        case .warning: return .warning
        case .offline: return .stopped
        case .unknown: return .unknown
        }
    }
}

struct SyncSettingsPresentation {
    enum LastSuccess: Equatable { case waiting, time(Date) }
    enum SyncNow: Equatable { case hidden, ready, syncing }

    let canUseSync: Bool
    let isEnabled: Bool
    let status: CloudSyncAvailability
    let lastSuccessfulSyncAt: Date?
    let hasPendingChanges: Bool

    var isToggleDisabled: Bool { !canUseSync }
    var showsPlusLink: Bool { !canUseSync }
    var syncNow: SyncNow {
        guard isEnabled else { return .hidden }
        return status == .syncing ? .syncing : .ready
    }
    var lastSuccess: LastSuccess {
        lastSuccessfulSyncAt.map(LastSuccess.time) ?? .waiting
    }
    var statusTitleKey: String {
        status == .available && hasPendingChanges ? "mine.sync.status.ready" : status.titleKey
    }

    var syncErrorDetailKey: String? {
        guard case .failed(let code) = status else { return nil }
        switch code {
        case "missing-icloud-entitlement": return "mine.sync.error.missing_entitlement"
        case CloudSyncError.payloadTooLarge.diagnosticCode: return "mine.sync.error.payload_too_large"
        case CloudSyncError.conflictRetryLimit.diagnosticCode: return "mine.sync.error.conflict_retry_limit"
        case CloudSyncError.incompatibleRemoteSnapshot.diagnosticCode: return "mine.sync.error.incompatible_remote_snapshot"
        case CloudSyncError.localChangesDuringSync.diagnosticCode: return "mine.sync.error.local_changes_during_sync"
        default: return "mine.sync.error.generic"
        }
    }
}

private struct SyncSettingsView: View {
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @EnvironmentObject private var cloudSyncStore: CloudSyncStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var appearanceStore: AppearanceStore
    #if DEBUG
    @EnvironmentObject private var connectionStore: NASConnectionStore
    #endif

    var body: some View {
        let presentation = offlinePresentation ?? SyncSettingsPresentation(
            canUseSync: entitlementStore.canUse(.iCloudSync),
            isEnabled: cloudSyncStore.isEnabled,
            status: cloudSyncStore.status,
            lastSuccessfulSyncAt: cloudSyncStore.lastSuccessfulSyncAt,
            hasPendingChanges: cloudSyncStore.hasPendingChanges
        )
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: offlinePresentation.map { .constant($0.isEnabled) } ?? syncBinding) {
                        NastartIconRowLabel("mine.sync.enable", symbol: "icloud")
                    }
                    .disabled(presentation.isToggleDisabled)
                    .accessibilityIdentifier("mine.sync.enable")

                    Text("mine.sync.credentials_notice")
                        .font(.footnote)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if presentation.status != .disabled {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            if presentation.status == .checking || presentation.status == .syncing {
                                ProgressView().controlSize(.small)
                            } else {
                                Circle().fill(syncStatusColor(presentation.status))
                                    .frame(width: 7, height: 7)
                                    .accessibilityHidden(true)
                            }
                            Text(LocalizedStringKey(presentation.statusTitleKey))
                                .font(.subheadline.weight(.medium))
                        }
                        .accessibilityIdentifier("mine.sync.current_status")

                        if let detail = presentation.syncErrorDetailKey {
                            Text(LocalizedStringKey(detail))
                                .font(.subheadline)
                                .foregroundStyle(DeviceInformationStyle.note)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                    }
                }

                if case .time(let lastSync) = presentation.lastSuccess {
                    NastartIconValueRow("mine.sync.last_success", symbol: "clock") {
                        Text(lastSync, style: .relative)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    .accessibilityIdentifier("mine.sync.last_success")
                }

                if presentation.hasPendingChanges {
                    Text("mine.sync.pending_detail")
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("mine.sync.pending_changes")
                }
            }.nastartListSection()

            if presentation.syncNow != .hidden {
                Section {
                    Button {
                        guard offlinePresentation == nil else { return }
                        Task {
                            await cloudSyncStore.syncNow(
                                dataStore: dataStore,
                                appearanceStore: appearanceStore
                            )
                        }
                    } label: {
                        NastartIconRowLabel("mine.sync.now", symbol: "arrow.triangle.2.circlepath")
                    }
                    .disabled(presentation.syncNow == .syncing)
                }.nastartListSection()
            }

            Section {
                scopeSummary("mine.sync.summary.synced", detail: "mine.sync.summary.synced.detail")
                scopeSummary("mine.sync.summary.local", detail: "mine.sync.summary.local.detail")
                scopeSummary("mine.sync.summary.server", detail: "mine.sync.summary.server.detail")
                NavigationLink {
                    Form {
                        Section {
                            ForEach(NastartSyncScope.allCases) { NastartSyncScopeRow(scope: $0) }
                        }.nastartListSection()
                    }
                    .nastartListTopMargin()
                    .nastartPageList()
                    .nastartStackedRoot()
                    .nastartPageTheme(continuousCanvas: true)
                    .navigationTitle("mine.sync.scope.title")
                    .navigationBarTitleDisplayMode(.inline)
                } label: {
                    Text("mine.sync.scope.open").font(.body)
                }
                .accessibilityIdentifier("mine.sync.scope.open")
            } header: {
                NastartSectionHeader40(title: "mine.sync.scope.title")
            }.nastartListSection()

            if presentation.showsPlusLink {
                Section {
                    NavigationLink {
                        PlusView()
                    } label: {
                        NastartIconRowLabel("plus.locked.icloud", symbol: "lock")
                    }
                } header: {
                    NastartSectionHeader40(title: "mine.sync.scope")
                }.nastartListSection()
            }
        }
        .nastartListTopMargin()
        .nastartPageList()
        .nastartStackedRoot()
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle("mine.sync.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard offlinePresentation == nil else { return }
            await cloudSyncStore.refreshAccountStatus()
        }
    }

    private func scopeSummary(_ title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.body)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(DeviceInformationStyle.note)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var syncBinding: Binding<Bool> {
        Binding(
            get: { cloudSyncStore.isEnabled },
            set: { enabled in
                cloudSyncStore.setEnabled(
                    enabled,
                    dataStore: dataStore,
                    appearanceStore: appearanceStore
                )
            }
        )
    }

    private func syncStatusColor(_ status: CloudSyncAvailability) -> Color {
        switch status {
        case .available: return .green
        case .failed, .noAccount, .restricted: return .orange
        case .disabled, .checking, .syncing: return .secondary
        }
    }

    private var offlinePresentation: SyncSettingsPresentation? {
        #if DEBUG
        guard connectionStore.isOfflineFixture else { return nil }
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "--offline-ui-p1-sync"),
              arguments.indices.contains(flag + 1) else { return nil }
        let variant = arguments[flag + 1]
        let status: CloudSyncAvailability
        switch variant {
        case "on": status = .available
        case "syncing": status = .syncing
        case "failed": status = .failed(CloudSyncError.conflictRetryLimit.diagnosticCode)
        default: status = .disabled
        }
        return SyncSettingsPresentation(canUseSync: true, isEnabled: status != .disabled,
            status: status,
            lastSuccessfulSyncAt: ["history", "on", "syncing", "failed"].contains(variant)
                ? Date().addingTimeInterval(-7200) : nil,
            hasPendingChanges: ["pending", "syncing", "failed"].contains(variant))
        #else
        return nil
        #endif
    }
}

private struct PrivacySecurityView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var showCacheHint = false
    @State private var cacheClearPartial = false
    @State private var cacheClearing = false
    @State private var showCertificateResetHint = false
    @State private var showCacheConfirmation = false
    @State private var showCertificateResetConfirmation = false

    var body: some View {
        Form {
            Section {
                NavigationLink {
                    KeychainSettingsView()
                } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.keychain", symbol: "key")
                }
                Button {
                    showCertificateResetConfirmation = true
                } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.reset_certificates", symbol: "checkmark.shield")
                }
            } header: {
                NastartSectionHeader40(title: "mine.privacy.security", isFirstSection: true)
            } footer: {
                Text("凭据仅存系统钥匙串，数据仅保留在本机与你授权的 NAS / iCloud，无第三方追踪。")
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()

            Section {
                NavigationLink {
                    DataExportView()
                } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.export", symbol: "square.and.arrow.up")
                }
                NastartIconValueRow("mine.privacy.cache.status", symbol: "tray.full") {
                    Text(LocalizedStringKey(dataStore.cachedSnapshotStatusKey))
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                if let savedAt = dataStore.cachedDSMSnapshotSavedAt {
                    NastartIconValueRow("mine.privacy.cache.updated", symbol: "clock") {
                        Text(savedAt, style: .relative)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                }
                Button {
                    showCacheConfirmation = true
                } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.clear_cache", symbol: "trash")
                }.disabled(cacheClearing)
            } header: {
                NastartSectionHeader40(title: "privacy.management.title")
            } footer: {
                Text("mine.privacy.cache.footer")
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()

            Section {
                NavigationLink {
                    PrivacyDataStorageDetailView()
                } label: {
                    NastartPrivacyActionLabel(key: "privacy.summary.title", symbol: "doc.text")
                }
                .accessibilityIdentifier("privacy.storage.detail")
                if let policyURL = URL(string: "https://nastart.lagransun.cn/privacy.html") {
                    Link(destination: policyURL) {
                        NastartPrivacyActionLabel(key: "mine.privacy.policy", symbol: "arrow.up.right.square")
                    }
                    .accessibilityIdentifier("privacy.policy.link")
                }
            } header: {
                NastartSectionHeader40(title: "说明与政策")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("mine.privacy.title")
        .navigationBarTitleDisplayMode(.inline)
        .alert(cacheHintTitle, isPresented: $showCacheHint) {
            Button("action.ok", role: .cancel) {}
        }
        .modifier(NastartCacheClearPrompt(isPresented: $showCacheConfirmation, onClear: {
            // 取消不会走到这里；清理开始后不可取消，期间入口禁用并忽略重复确认。
            guard !cacheClearing else { return }
            cacheClearing = true
            Task { @MainActor in
                let outcome = await PrivacyCacheCleaner.live(dataStore: dataStore).clear()
                cacheClearPartial = outcome != .cleared
                cacheClearing = false
                showCacheHint = true
            }
        }))
        .modifier(NastartCertificateResetPrompt(isPresented: $showCertificateResetConfirmation, onReset: {
            CertificatePinStore.shared.clearAll()
            showCertificateResetHint = true
        }))
        .alert("mine.privacy.reset_certificates_hint", isPresented: $showCertificateResetHint) {
            Button("action.ok", role: .cancel) {}
        }
    }

    private var cacheHintTitle: LocalizedStringKey {
        cacheClearPartial ? "mine.privacy.clear_cache_partial" : "mine.privacy.clear_cache_hint"
    }
}

private struct PrivacyDataStorageDetailView: View {
    var body: some View {
        Form {
            Section {
                NastartPrivacyDataRows(showsPolicyLink: true)
            } header: {
                NastartSectionHeader40(title: "privacy.summary.title", isFirstSection: true)
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("privacy.summary.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension PrivacyCacheCleaner {
    /// 清理快照、文件缩略图、在线歌词、URLCache、临时文件和网页数据。
    @MainActor
    static func live(dataStore: AppDataStore) -> PrivacyCacheCleaner {
        PrivacyCacheCleaner(steps: [
            Step(name: "snapshot") { dataStore.clearCachedSnapshot() },
            Step(name: "fileThumbnails") { try await FileThumbnailCache.shared.clear() },
            Step(name: "audioLyrics") { try await AudioLyricsCache.shared.clear() },
            Step(name: "urlCache") { URLCache.shared.removeAllCachedResponses() },
            Step(name: "temporaryFiles") {
                try PrivacyCacheCleaner.removeTemporaryDirectories(
                    named: ["NastartDownloads", "NastartPreviews"],
                    in: FileManager.default.temporaryDirectory)
            },
            Step(name: "webData") {
                await WKWebsiteDataStore.default().removeData(
                    ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                    modifiedSince: .distantPast)
            }
        ])
    }
}

private struct KeychainSettingsView: View {
    @State private var hasDSMCredential = false
    @State private var showClearConfirmation = false
    @State private var showClearedHint = false

    var body: some View {
        List {
            Section {
                Text("mine.privacy.keychain_desc")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .padding(.vertical, 6)
            }.nastartListSection()

            Section {
                NastartSavedCredentialRow(hasCredential: hasDSMCredential)
            } header: {
                NastartSectionHeader40(title: "mine.privacy.keychain_items")
            }.nastartListSection()

            Section {
                Button(role: .destructive) {
                    showClearConfirmation = true
                } label: {
                    NastartIconRowLabel("mine.privacy.keychain.clear", symbol: "trash", color: .red)
                }
                .disabled(!hasDSMCredential)
            } header: {
                NastartSectionHeader40(title: "mine.privacy.keychain_actions")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("mine.privacy.keychain")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            hasDSMCredential = KeychainStore.shared.loadNASCredential() != nil
        }
        .confirmationDialog(
            "mine.privacy.keychain.clear_confirm",
            isPresented: $showClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("mine.privacy.keychain.clear", role: .destructive) {
                KeychainStore.shared.clearNASCredentials()
                hasDSMCredential = false
                showClearedHint = true
            }
            Button("action.cancel", role: .cancel) {}
        }
        .alert("mine.privacy.keychain_clear_hint", isPresented: $showClearedHint) {
            Button("action.ok", role: .cancel) {}
        }
    }
}

/// Generates the existing export schema from explicit, lazily supplied snapshots.
/// It never reads preferences, accounts or storage itself.
enum DataExportPayload {
    struct Selection {
        let launchpad: Bool
        let reminders: Bool
        let settings: Bool
        var hasSelection: Bool { launchpad || reminders || settings }
    }

    struct Service {
        let name: String
        let category: ServiceCategory
        let visible: Bool
    }

    struct Preferences {
        let theme: LaunchpadTheme
        let language: AppLanguage
        let displayMode: AppThemeMode
        let compactMetrics: Bool
        let showServiceStatus: Bool

        init(theme: String? = nil, language: String? = nil, displayMode: String? = nil,
             compactMetrics: Bool? = nil, showServiceStatus: Bool? = nil) {
            self.theme = LaunchpadTheme(rawValue: theme ?? "") ?? .cleanGrid
            self.language = AppLanguage(rawValue: language ?? "") ?? .system
            self.displayMode = AppThemeMode(rawValue: displayMode ?? "") ?? .system
            self.compactMetrics = compactMetrics ?? true
            self.showServiceStatus = showServiceStatus ?? true
        }

        static func read(from defaults: UserDefaults) -> Self {
            .init(theme: defaults.string(forKey: LaunchpadTheme.storageKey),
                  language: defaults.string(forKey: AppLanguage.storageKey),
                  displayMode: defaults.string(forKey: AppThemeMode.storageKey),
                  compactMetrics: defaults.object(forKey: AppearancePreferenceKeys.compactMetrics) as? Bool,
                  showServiceStatus: defaults.object(forKey: AppearancePreferenceKeys.showServiceStatus) as? Bool)
        }
    }

    private static let exportISOFormatterLock = NSLock()
    private static let exportISOFormatter = ISO8601DateFormatter()

    private static func isoString(from date: Date) -> String {
        exportISOFormatterLock.lock()
        defer { exportISOFormatterLock.unlock() }
        return exportISOFormatter.string(from: date)
    }

    static func text(selection: Selection, exportedAt: Date,
                     launchpad: () -> [Service], pending: () -> [TaskItem],
                     history: () -> [TaskItem], settings: () -> Preferences) -> String {
        var payload: [String: Any] = [
            "formatVersion": 1,
            "exportedAt": isoString(from: exportedAt)
        ]
        if selection.launchpad {
            payload["launchpad"] = launchpad().map { service in
                ["name": DiagnosticLogStore.redactedExportText(service.name),
                 "category": service.category.rawValue, "visible": service.visible] as [String: Any]
            }
        }
        if selection.reminders {
            payload["reminders"] = ["pending": pending().map(taskValue), "history": history().map(taskValue)]
        }
        if selection.settings {
            let preferences = settings()
            payload["settings"] = [
                "launchpadTheme": preferences.theme.rawValue,
                "language": preferences.language.rawValue,
                "displayMode": preferences.displayMode.rawValue,
                "compactMetrics": preferences.compactMetrics,
                "showServiceStatus": preferences.showServiceStatus
            ] as [String: Any]
        }
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    private static func taskValue(_ task: TaskItem) -> [String: Any] {
        var value: [String: Any] = [
            "id": task.id.uuidString,
            "title": DiagnosticLogStore.redactedExportText(task.title),
            "target": DiagnosticLogStore.redactedExportText(task.subtitle),
            "createdAt": isoString(from: task.createdAt),
            "daysBefore": task.daysBefore,
            "muted": task.isMuted
        ]
        if let raw = task.kindRawValue, let kind = ReminderKind(rawValue: raw) { value["kind"] = kind.rawValue }
        if let date = task.completedAt { value["completedAt"] = isoString(from: date) }
        if let date = task.targetDate { value["targetDate"] = isoString(from: date) }
        return value
    }
}

private struct DataExportView: View {
    @EnvironmentObject private var dataStore: AppDataStore

    var body: some View {
        NastartDataExportContent(launchpad: {
            dataStore.services.map { service in
                .init(name: service.name, category: service.category,
                      visible: dataStore.isServiceVisibleOnLaunchpad(service))
            }
        }, pending: { dataStore.tasks }, history: { dataStore.completedTasks }, settings: {
            .read(from: UserDefaults.standard)
        })
    }
}

/// The production form receives lazy snapshots. The isolated host supplies only fixtures.
struct NastartDataExportContent: View {
    struct IsolatedStyle {
        let background: AnyView
        let surface: AnyView
    }
    var isolatedStyle: IsolatedStyle? = nil
    let launchpad: () -> [DataExportPayload.Service]
    let pending: () -> [TaskItem]
    let history: () -> [TaskItem]
    let settings: () -> DataExportPayload.Preferences
    @State private var includeLaunchpad = true
    @State private var includeReminders = true
    @State private var includeSettings = true

    var body: some View {
        themedForm
            .navigationTitle("mine.privacy.export")
            .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var themedForm: some View {
        if let isolatedStyle {
            form.scrollContentBackground(.hidden)
                .background { isolatedStyle.background.ignoresSafeArea() }
        } else {
            form.nastartInlineStackedPageList()
        }
    }

    private var form: some View {
        Form {
            Section {
                NastartExportSelectionRows(includeLaunchpad: $includeLaunchpad,
                    includeReminders: $includeReminders, includeSettings: $includeSettings)
            } header: {
                NastartSectionHeader40(title: "mine.privacy.export_scope", isFirstSection: true)
            } footer: {
                Text("mine.privacy.export_footer")
            }.modifier(SectionStyle(surface: isolatedStyle?.surface))

            Section {
                NastartShareButton(text: { exportText }) {
                    Label("mine.privacy.export", systemImage: "square.and.arrow.up")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(!hasExportSelection)
            } footer: {
                if !hasExportSelection { Text("privacy.export.no_selection") }
            }.modifier(SectionStyle(surface: isolatedStyle?.surface))
        }
    }

    private struct SectionStyle: ViewModifier {
        let surface: AnyView?
        @ViewBuilder func body(content: Content) -> some View {
            if let surface { content.listRowBackground(surface) }
            else { content.nastartListSection() }
        }
    }

    private var exportSelection: DataExportPayload.Selection {
        .init(launchpad: includeLaunchpad, reminders: includeReminders, settings: includeSettings)
    }

    private var hasExportSelection: Bool { exportSelection.hasSelection }

    private var exportText: String {
        DataExportPayload.text(selection: exportSelection, exportedAt: Date(),
            launchpad: launchpad, pending: pending, history: history, settings: settings)
    }
}

// MARK: - 分享：完成 / 取消 / 失败

/// 系统分享面板的三种结果。完成与取消不提示（分享目标不一定产生导出，不能当作“已送达”）；
/// 只有失败才向用户说明。结果不含导出内容、目标应用名或任何标识。
enum NastartShareOutcome: Equatable {
    case completed, cancelled, failed

    /// 对应 `UIActivityViewController.completionWithItemsHandler`：有错误即失败，
    /// 否则按 `completed` 区分完成与取消。
    init(completed: Bool, error: Error?) {
        if error != nil {
            self = .failed
        } else {
            self = completed ? .completed : .cancelled
        }
    }
}

/// 宿主可注入的探针。正式环境为 `.production`（不模拟、不记录）；
/// 离线界面测试用它不打开系统面板，直接走同一条结果处理路径并计数。
struct NastartShareProbe {
    var simulated: NastartShareOutcome? = nil
    var record: (NastartShareOutcome) -> Void = { _ in }
    static let production = NastartShareProbe()
}

private struct NastartShareProbeKey: EnvironmentKey {
    static let defaultValue = NastartShareProbe.production
}

extension EnvironmentValues {
    var nastartShareProbe: NastartShareProbe {
        get { self[NastartShareProbeKey.self] }
        set { self[NastartShareProbeKey.self] = newValue }
    }
}

/// 替代 `ShareLink` 的按钮：点击时才生成要分享的文本，并通过系统分享面板拿到结果。
/// 失败时在面板收起后弹出说明；完成/取消不弹任何提示。
struct NastartShareButton<ButtonLabel: View>: View {
    let text: () -> String
    @ViewBuilder let label: () -> ButtonLabel
    @Environment(\.nastartShareProbe) private var probe
    @State private var presented = false
    @State private var payload = ""
    @State private var failurePending = false
    @State private var showFailure = false

    var body: some View {
        Button {
            if let simulated = probe.simulated {
                handle(simulated)
                presentPendingFailure()
            } else {
                payload = text()
                presented = true
            }
        } label: {
            label()
        }
        .sheet(isPresented: $presented, onDismiss: presentPendingFailure) {
            NastartActivitySheet(items: [payload]) { outcome in
                handle(outcome)
                presented = false
            }
            .presentationDetents([.medium, .large])
            .ignoresSafeArea()
        }
        .alert("mine.share.failed", isPresented: $showFailure) {
            Button("action.ok", role: .cancel) {}
        }
    }

    private func handle(_ outcome: NastartShareOutcome) {
        probe.record(outcome)
        if outcome == .failed { failurePending = true }
    }

    private func presentPendingFailure() {
        guard failurePending else { return }
        failurePending = false
        showFailure = true
    }
}

private struct NastartActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    let onFinish: (NastartShareOutcome) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, error in
            let outcome = NastartShareOutcome(completed: completed, error: error)
            DispatchQueue.main.async { onFinish(outcome) }
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private struct HelpAboutView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                ForEach(NastartHelpTopic.available) { topic in
                    NavigationLink { HelpTopicView(topic: topic) } label: { NastartHelpTopicLabel(topic: topic) }
                        .accessibilityIdentifier("help.topic." + topic.id)
                }
            } header: { NastartSectionHeader40(title: "help.guide", isFirstSection: true) }.nastartListSection()
            Section {
                NastartIconValueRow("Nastart", symbol: "app.badge", value: versionText)
                NastartIconValueRow("mine.about.compatibility", symbol: "server.rack", value: "DSM 7.2+")
            }.nastartListSection()

            Section {
                NavigationLink {
                    DiagnosticLogsView()
                } label: {
                    NastartIconRowLabel("diagnostics.title", symbol: "stethoscope")
                }
                Button {
                    if let url = URL(string: "https://github.com/changlwtju/Nastart/issues") {
                        openURL(url)
                    }
                } label: {
                    NastartIconRowLabel("mine.about.feedback", symbol: "bubble.left.and.bubble.right")
                }
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("mine.about.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "-"
        return "\(version) (\(build))"
    }
}

private struct HelpTopicView: View {
    let topic: NastartHelpTopic
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(topic.sections) { section in
                    NastartHelpSectionBody(section: section).padding(18)
                        .nastartSurface().clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius))
                }
            }
            .padding(.top, AppTheme.inlineContentSpacing)
            .padding(.bottom, 18)
            .nastartArticleContent()
        }.nastartPageTheme(continuousCanvas: true)
            .navigationTitle(Text(LocalizedStringKey("help." + topic.id + ".title")))
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("help.article." + topic.id)
    }
}

private struct DiagnosticLogsView: View {
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var diagnostics: DiagnosticLogStore
    @State private var showCopiedHint = false
    @State private var currentLaunchOnly = true
    @State private var exportFile: DiagnosticTextFile?
    @State private var showingExport = false
    @State private var exportFailed = false
    @State private var showClearConfirmation = false
    @State private var selectedLevelFilter: DiagnosticLevelFilter = .all
    @State private var selectedCategoryKey = DiagnosticCategoryFilter.allKey

    private var reversedEntries: [DiagnosticLogEntry] {
        diagnostics.entries.reversed().filter {
            !currentLaunchOnly || $0.date >= diagnostics.launchStartedAt
        }
    }

    private var filteredEntries: [DiagnosticLogEntry] {
        reversedEntries.filter { entry in
            selectedLevelFilter.includes(entry.level)
                && DiagnosticCategoryFilter.includes(entry.categoryKey, selected: selectedCategoryKey)
        }
    }

    private var availableCategoryKeys: [String] {
        Array(Set(diagnostics.entries.map(\.categoryKey))).sorted {
            NSLocalizedString($0, comment: "").localizedCaseInsensitiveCompare(
                NSLocalizedString($1, comment: "")
            ) == .orderedAscending
        }
    }

    private var diagnosticExportText: String {
        diagnostics.exportText(context: diagnosticExportContext, currentLaunchOnly: currentLaunchOnly)
    }

    private var diagnosticExportContext: DiagnosticExportContext {
        DiagnosticExportContext(
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-",
            build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "-",
            deviceName: dataStore.device.name,
            dsmVersion: dataStore.device.dsmVersion,
            connectionMode: dataStore.device.mode.rawValue,
            activeRoute: connectionStore.actualRoute?.rawValue ?? "-",
            cachedSnapshotSavedAt: dataStore.cachedDSMSnapshotSavedAt
        )
    }

    var body: some View {
        List {
            Section {
                DiagnosticActions(exportText: diagnosticExportText, isEmpty: reversedEntries.isEmpty,
                    export: {
                        exportFile = DiagnosticTextFile(text: diagnosticExportText)
                        showingExport = true
                    },
                    copy: {
                        UIPasteboard.general.string = diagnosticExportText
                        showCopiedHint = true
                    }, clear: { showClearConfirmation = true })
            } header: {
                NastartSectionHeader40(title: "diagnostics.actions", isFirstSection: true)
            }.nastartListSection()

            Section {
                DiagnosticSummaryView(
                    total: reversedEntries.count,
                    warnings: currentLaunchOnly ? diagnostics.launchWarningCount : reversedEntries.filter { $0.level == .warning }.count,
                    errors: currentLaunchOnly ? diagnostics.launchErrorCount : reversedEntries.filter { $0.level == .error }.count,
                    latestTime: reversedEntries.first?.displayTime
                )
            } header: {
                NastartSectionHeader40(title: "diagnostics.summary")
            }.nastartListSection()

            #if DEBUG && canImport(MobileVLCKit)
            Section {
                NavigationLink {
                    AudioAirPlayComparisonScene()
                } label: {
                    NastartIconRowLabel("AirPlay 音频 A/B 对照", symbol: "airplayaudio")
                }
                .accessibilityIdentifier("diagnostics.airplay_audio_comparison")
            }.nastartListSection()
            #endif

            Section {
                Picker("diagnostics.filter.window", selection: $currentLaunchOnly) {
                    Text("diagnostics.filter.launch").tag(true)
                    Text("diagnostics.filter.all").tag(false)
                }
                .accessibilityIdentifier("diagnostics.filter.window")
                Picker("diagnostics.filter.level", selection: $selectedLevelFilter) {
                    ForEach(DiagnosticLevelFilter.allCases) { filter in
                        Text(filter.titleKey).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                Picker("diagnostics.filter.category", selection: $selectedCategoryKey) {
                    Text("diagnostics.filter.category.all")
                        .tag(DiagnosticCategoryFilter.allKey)
                    ForEach(availableCategoryKeys, id: \.self) { categoryKey in
                        Text(LocalizedStringKey(categoryKey)).tag(categoryKey)
                    }
                }
            } header: {
                NastartSectionHeader40(title: "diagnostics.filter")
            }.nastartListSection()

            Section {
                if filteredEntries.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.seal")
                            .font(.title2)
                            .foregroundStyle(DeviceInformationStyle.note)
                        Text(LocalizedStringKey(
                            reversedEntries.isEmpty ? "diagnostics.empty" : "diagnostics.empty_filtered"
                        ))
                            .font(.subheadline)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                } else {
                    ForEach(filteredEntries) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(DiagnosticLogDisplay.title(forKey: entry.messageKey))
                                    .font(.headline.weight(.medium))
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.82)
                                Spacer(minLength: 8)
                                Text(entry.displayTime)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                            HStack(spacing: 8) {
                                Text(LocalizedStringKey(entry.categoryKey))
                                Text(LocalizedStringKey(entry.level.titleKey))
                            }
                            .font(.caption.weight(.medium))
                            .foregroundStyle(levelColor(entry.level))

                            if !entry.detail.isEmpty {
                                Text(DiagnosticLogStore.redactedDetail(entry.detail))
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                                    .textSelection(.enabled)
                            }
                        }
                        .padding(.vertical, 5)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint(Text("diagnostics.entry.hint"))
                    }
                }
            } header: {
                NastartSectionHeader40(title: "diagnostics.recent")
            } footer: {
                Text("diagnostics.footer")
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("diagnostics.title")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $showingExport, document: exportFile, contentType: .plainText,
                      defaultFilename: "Nastart-Diagnostics.txt") { result in
            exportFile = nil
            if case .failure = result { exportFailed = true }
        }
        .alert("mine.share.failed", isPresented: $exportFailed) {
            Button("action.ok", role: .cancel) {}
        }
        .alert("diagnostics.copy_done", isPresented: $showCopiedHint) {
            Button("action.ok", role: .cancel) {}
        }
        .confirmationDialog(
            "diagnostics.clear.confirm",
            isPresented: $showClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("diagnostics.clear", role: .destructive) {
                diagnostics.clear()
            }
            Button("action.cancel", role: .cancel) {}
        }
    }

    private func levelColor(_ level: DiagnosticLogLevel) -> Color {
        switch level {
        case .info: return .secondary
        case .warning: return AppTheme.accent
        case .error: return .red
        }
    }
}

private enum DiagnosticLevelFilter: String, CaseIterable, Identifiable {
    case all
    case warnings
    case errors

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .all: return "diagnostics.filter.all"
        case .warnings: return "diagnostics.filter.warnings"
        case .errors: return "diagnostics.filter.errors"
        }
    }

    func includes(_ level: DiagnosticLogLevel) -> Bool {
        switch self {
        case .all: return true
        case .warnings: return level == .warning
        case .errors: return level == .error
        }
    }
}

private enum DiagnosticCategoryFilter {
    static let allKey = "__all__"

    static func includes(_ categoryKey: String, selected: String) -> Bool {
        selected == allKey || categoryKey == selected
    }
}

/// Production supplies its existing side effects; isolated fixtures supply local counters.
struct DiagnosticTextFile: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    let text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        makeFileWrapper()
    }

    func makeFileWrapper() -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private struct DiagnosticActions: View {
    var isolatedSurface: AnyView? = nil
    let exportText: String
    let isEmpty: Bool
    var export: (() -> Void)? = nil
    let copy: () -> Void
    let clear: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Stack the three actions at accessibility sizes so each short title keeps its own full-width tile.
    private var actionLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
    }

    private var exportTile: some View {
        DiagnosticActionTile(isolatedSurface: isolatedSurface, titleKey: "diagnostics.export.short",
                             systemImage: "square.and.arrow.up")
    }

    var body: some View {
        actionLayout {
            Group {
                if let export {
                    Button(action: export) { exportTile }
                } else {
                    NastartShareButton(text: { exportText }) { exportTile }
                }
            }
            .accessibilityLabel(Text("diagnostics.export"))
            .accessibilityIdentifier("diagnostics.action.export")
            .disabled(isEmpty)

            Button(action: copy) {
                DiagnosticActionTile(
                    isolatedSurface: isolatedSurface, titleKey: "diagnostics.copy.short",
                    systemImage: "doc.on.doc"
                )
            }
            .accessibilityLabel(Text("diagnostics.copy"))
            .accessibilityIdentifier("diagnostics.action.copy")
            .disabled(isEmpty)

            Button(role: .destructive, action: clear) {
                DiagnosticActionTile(
                    isolatedSurface: isolatedSurface, titleKey: "diagnostics.clear.short",
                    systemImage: "trash",
                    foregroundColor: .red
                )
            }
            .disabled(isEmpty)
            .accessibilityLabel(Text("diagnostics.clear"))
            .accessibilityIdentifier("diagnostics.action.clear")
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
    }
}

private struct DiagnosticActionTile: View {
    var isolatedSurface: AnyView? = nil
    let titleKey: LocalizedStringKey
    let systemImage: String
    var foregroundColor: Color = .primary

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
            Text(titleKey)
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(foregroundColor)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background {
            if let isolatedSurface { isolatedSurface }
            else { AnyView(NastartSurfaceBackground()) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 1)
        }
    }
}

private struct DiagnosticSummaryView: View {
    let total: Int
    let warnings: Int
    let errors: Int
    let latestTime: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Stack the three counters at accessibility sizes instead of squeezing three columns.
    private var metricLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            metricLayout {
                DiagnosticSummaryMetric(
                    titleKey: "diagnostics.summary.total",
                    value: total,
                    color: .secondary
                )
                DiagnosticSummaryMetric(
                    titleKey: "diagnostics.summary.warnings",
                    value: warnings,
                    color: AppTheme.accent
                )
                DiagnosticSummaryMetric(
                    titleKey: "diagnostics.summary.errors",
                    value: errors,
                    color: .red
                )
            }

            if let latestTime {
                Label {
                    Text(latestTime)
                } icon: {
                    Image(systemName: "clock")
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(DeviceInformationStyle.note)
                .accessibilityLabel(Text("diagnostics.summary.latest"))
            }
        }
        .padding(.vertical, 4)
    }
}

private struct DiagnosticSummaryMetric: View {
    let titleKey: LocalizedStringKey
    let value: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(value)")
                .font(.title3.monospacedDigit().weight(.semibold))
                .foregroundStyle(color)
            Text(titleKey)
                .font(.caption)
                .foregroundStyle(DeviceInformationStyle.note)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
/// 离线界面测试：选择“系统面板/完成/取消/失败”。后三者不打开系统面板，直接走与正式相同的结果处理并计数。
struct NastartOfflineShareProbeHost: ViewModifier {
    var enabled = true
    @State private var choice = 0
    @State private var counts = [0, 0, 0]

    private var simulated: NastartShareOutcome? {
        let options: [NastartShareOutcome?] = [nil, .completed, .cancelled, .failed]
        return options[choice]
    }

    @ViewBuilder func body(content: Content) -> some View {
        if enabled {
            content
                .environment(\.nastartShareProbe, NastartShareProbe(simulated: simulated, record: { outcome in
                    switch outcome {
                    case .completed: counts[0] += 1
                    case .cancelled: counts[1] += 1
                    case .failed: counts[2] += 1
                    }
                }))
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 4) {
                        Picker("合成分享结果", selection: $choice) {
                            Text("系统面板").tag(0)
                            Text("完成").tag(1)
                            Text("取消").tag(2)
                            Text("失败").tag(3)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("offline.share.outcome")
                        Text("合成分享 · 完成 \(counts[0]) · 取消 \(counts[1]) · 失败 \(counts[2])")
                            .font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("offline.share.counts")
                    }
                    .padding(.horizontal, 16).padding(.vertical, 6)
                    .dynamicTypeSize(.large)
                    .background(.regularMaterial)
                }
        } else {
            content
        }
    }
}

/// Uses the production components with fixture-only closures, without constructing
/// account, diagnostics, appearance, discovery, sync or persistence stores.
struct NastartOfflineMineComponentsScene: View {
    let configuration: OfflineUIConfiguration
    let background: AnyView
    let surface: AnyView
    @State private var fixtureConnected = true
    @State private var fixtureEmpty = false
    @State private var signOutRequests = 0
    @State private var copyRequests = 0
    @State private var clearRequests = 0

    var body: some View {
        NavigationStack {
            List {
                if configuration.scenario == .mineInfo {
                    Section {
                        MineSignOutRow(canSignOut: fixtureConnected, message: fixtureMessage) {
                            signOutRequests += 1
                        }
                    }.listRowBackground(surface)
                    Section {
                        Toggle("Connected fixture", isOn: $fixtureConnected)
                            .accessibilityIdentifier("offline.mine.connected")
                        Text("Sign-out requests: \(signOutRequests)")
                            .accessibilityIdentifier("offline.mine.sign-out-count")
                    }.listRowBackground(surface)
                } else {
                    Section {
                        DiagnosticActions(isolatedSurface: surface,
                            exportText: "Nastart synthetic diagnostic fixture", isEmpty: fixtureEmpty,
                            copy: { copyRequests += 1 }, clear: { clearRequests += 1 })
                    } header: {
                        Text("diagnostics.actions")
                    }.listRowBackground(surface)
                    Section {
                        DiagnosticSummaryView(total: 123, warnings: 4, errors: 2, latestTime: "12:34:56")
                    } header: {
                        Text("diagnostics.summary")
                    }.listRowBackground(surface)
                    Section {
                        Toggle("Empty fixture", isOn: $fixtureEmpty)
                            .accessibilityIdentifier("offline.diagnostics.empty")
                        Text("Copy requests: \(copyRequests); clear requests: \(clearRequests)")
                            .accessibilityIdentifier("offline.diagnostics.action-counts")
                    }.listRowBackground(surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background { background.ignoresSafeArea() }
            .modifier(NastartOfflineShareProbeHost(enabled: configuration.scenario != .mineInfo))
            .navigationTitle(LocalizedStringKey(configuration.scenario == .mineInfo ? "tab.mine" : "diagnostics.title"))
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Text("Offline fixture · production components")
                    .font(.caption).dynamicTypeSize(.large).foregroundStyle(.secondary).padding(.vertical, 8)
                    .frame(maxWidth: .infinity).background(.background)
                    .accessibilityIdentifier("offline.mine-components.banner")
            }
        }
    }

    private var fixtureMessage: String {
        fixtureConnected
            ? String(format: NSLocalizedString("mine.sign_out.connected_footer %@", comment: ""), "Nastart Fixture")
            : NSLocalizedString("mine.sign_out.footer", comment: "")
    }
}

/// Uses the production card and artwork with static surfaces and local selection only.
struct NastartOfflineThemeGalleryScene: View {
    let background: AnyView
    let surface: AnyView
    @State private var selectedFixture: LaunchpadTheme? = .cleanGrid
    @State private var nextFixtureIndex = 0

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(LaunchpadTheme.allCases) { theme in
                        NavigationLink {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 18) {
                                    LaunchpadThemeTaskPreview(theme: theme)
                                    Text(LocalizedStringKey(theme.titleKey)).font(.title2)
                                    Text(LocalizedStringKey(theme.descriptionKey)).font(.body)
                                    Text("Offline fixture · no theme applied").font(.caption)
                                }.padding(16)
                            }
                            .background { background.ignoresSafeArea() }
                            .navigationTitle("mine.appearance.theme.preview")
                            .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            LaunchpadThemeCardLabel(theme: theme, isSelected: selectedFixture == theme,
                                isolatedSurface: surface, isolatedArtworkBackground: background)
                        }
                        .buttonStyle(.plain)
                        .id(theme.rawValue)
                        .accessibilityIdentifier("offline.theme.card." + theme.rawValue)
                    }
                    Text("Fixture selection: " + (selectedFixture?.rawValue ?? "none"))
                        .font(.caption)
                        .accessibilityIdentifier("offline.theme.selection")
                    Text("Offline fixture · production theme cards")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(16)
            }
            .background { background.ignoresSafeArea() }
            .navigationTitle("mine.appearance.theme.gallery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        switch selectedFixture {
                        case .some(.cleanGrid): selectedFixture = .commandCenter
                        case .some(.commandCenter): selectedFixture = .glassDeck
                        case .some(.glassDeck): selectedFixture = nil
                        case nil: selectedFixture = .cleanGrid
                        }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Cycle selected fixture")
                    .accessibilityIdentifier("offline.theme.cycle-selection")
                    Button {
                        nextFixtureIndex = (nextFixtureIndex + 1) % LaunchpadTheme.allCases.count
                        proxy.scrollTo(LaunchpadTheme.allCases[nextFixtureIndex].rawValue, anchor: .center)
                    } label: {
                        Image(systemName: "arrow.down.to.line")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Show next card fixture")
                    .accessibilityIdentifier("offline.theme.next-card")
                }
            }
            }
        }
    }
}
#endif

enum DiagnosticLogDisplay {
    /// Playback event keys are generated from event names and have no table entry,
    /// so a missing translation shows the event name rather than the full internal key.
    static func title(forKey key: String) -> String {
        let text = NSLocalizedString(key, comment: "")
        guard text == key, key.hasPrefix("diagnostics.") else { return text }
        return (key.split(separator: ".").last.map(String.init) ?? key).replacingOccurrences(of: "_", with: " ")
    }
}
