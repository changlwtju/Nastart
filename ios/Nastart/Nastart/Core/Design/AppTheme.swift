import SwiftUI
import NetworkMedia
#if os(iOS)
import StoreKit
#endif

/// Shared film-detail vocabulary; device layouts keep their own input model.
enum MediaDetailDesign {
    static func videoDescription(height: Int?, codec: String?, isHDR: Bool, fallback: String?) -> String? {
        var parts: [String] = []
        if let height {
            parts.append(height >= 2_000 ? "4K" : height >= 1_000 ? "1080p" : height >= 700 ? "720p" : "\(height)p")
        }
        if let codec = codec?.uppercased() {
            switch codec {
            case "HEVC", "H265": parts.append("H.265")
            case "H264", "AVC": parts.append("H.264")
            default: parts.append(codec)
            }
        }
        if isHDR { parts.append("HDR") }
        return parts.isEmpty ? fallback : parts.joined(separator: " · ")
    }
    static func audioDescription(codec: String?, channels: Int?, fallback: String?) -> String? {
        var parts: [String] = []
        if let codec = codec?.uppercased() { parts.append(codec == "EAC3" ? "E-AC3" : codec) }
        if let channels {
            switch channels {
            case 1: parts.append("Mono")
            case 2: parts.append("2.0")
            case 6: parts.append("5.1")
            case 8: parts.append("7.1")
            default: parts.append("\(channels) ch")
            }
        }
        return parts.isEmpty ? fallback : parts.joined(separator: " · ")
    }
    static let artworkRadius: CGFloat = 12
    static let sectionSpacing: CGFloat = 22
    static let scrim = [Color.black.opacity(0.08), .black.opacity(0.22), .black.opacity(0.94)]
}

struct NastartMediaFact: View {
    let value: String
    let symbol: String
    var accent: Color = .secondary
    var body: some View { MediaDetailFact(value: value, symbol: symbol, accent: accent) }
}

/// One ordered vocabulary for Mine/settings. Destinations retain platform APIs.
enum NastartSettingsDestination: String, CaseIterable, Identifiable {
    case plus, appearance, player, icloud, privacy, help
    var id: String { rawValue }
    var titleKey: String {
        switch self {
        case .plus: return "mine.plus.title"
        case .appearance: return "mine.appearance.title"
        case .player: return "mine.players.title"
        case .icloud: return "mine.sync.title"
        case .privacy: return "mine.privacy.title"
        case .help: return "mine.about.title"
        }
    }
    var title: String {
        switch self {
        case .plus: return "Nastart Plus"
        case .appearance: return "外观"
        case .player: return "播放器"
        case .icloud: return "iCloud 同步"
        case .privacy: return "隐私与安全"
        case .help: return "帮助与关于"
        }
    }
    var symbol: String {
        switch self {
        case .plus: return "sparkles"
        case .appearance: return "paintpalette"
        case .player: return "play.rectangle"
        case .icloud: return "icloud"
        case .privacy: return "lock.shield"
        case .help: return "questionmark.circle"
        }
    }
    var televisionSubtitle: String {
        switch self {
        case .plus: return "会员与权益"
        case .appearance: return "主题与显示"
        case .player: return "音轨与字幕"
        case .icloud: return "范围与状态"
        case .privacy: return "凭据与连接"
        case .help: return "使用与说明"
        }
    }
}

/// Mobile retains its locale environment; TV retains its existing Chinese copy.
/// Full TV localization is a separate task, not implied by sharing this label.
struct NastartSettingsText: View {
    let key: String
    let fallback: String
    var body: some View {
        #if os(tvOS)
        Text(fallback)
        #else
        Text(LocalizedStringKey(key))
        #endif
    }
}

struct NastartSettingsItemLabel: View {
    let titleKey: String
    let fallback: String
    let symbolName: String
    let televisionSubtitle: String

    init(destination: NastartSettingsDestination) {
        titleKey = destination.titleKey
        fallback = destination.title
        symbolName = destination.symbol
        televisionSubtitle = destination.televisionSubtitle
    }

    init(titleKey: String, fallback: String, symbol: String, televisionSubtitle: String = "") {
        self.titleKey = titleKey
        self.fallback = fallback
        self.symbolName = symbol
        self.televisionSubtitle = televisionSubtitle
    }

    var body: some View {
        #if os(tvOS)
        // Same badge-and-text rhythm as TVFeatureTile, so settings tiles match the other TV cards.
        HStack(spacing: 22) {
            TVIconBadge(symbol: symbolName).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                title.font(TVType.body.weight(.semibold)).lineLimit(1)
                if !televisionSubtitle.isEmpty {
                    Text(televisionSubtitle).font(TVType.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading).frame(height: TVLayout.cardHeight)
        #else
        HStack(spacing: AppTheme.informationRowGap) {
            symbol(size: 16, side: AppTheme.informationIconWidth, radius: 8)
            title.foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in AppTheme.informationTitleOffset }
        .padding(.vertical, 2)
        #endif
    }
    private var title: some View { NastartSettingsText(key: titleKey, fallback: fallback) }
    private func symbol(size: CGFloat, side: CGFloat, radius: CGFloat) -> some View {
        NastartIconBadge(symbol: symbolName, side: side, iconSize: size, cornerRadius: radius)
    }
}

/// Shared Claude-benchmark monochrome/terracotta icon badge across cards and rows.
struct NastartIconBadge: View {
    let symbol: String
    var side: CGFloat = AppTheme.iconBadgeSize
    var iconSize: CGFloat = 16
    var cornerRadius: CGFloat = AppTheme.iconBadgeCornerRadius
    var foreground: Color = AppTheme.accent
    var background: Color = AppTheme.accent.opacity(0.11)

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: iconSize, weight: .medium))
            .foregroundStyle(foreground)
            .frame(width: side, height: side)
            .background(background, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The host owns preferences; previews provide in-memory bindings only.
struct NastartLaunchpadCardRows: View {
    @Binding var compactMetrics: Bool
    @Binding var showServiceStatus: Bool
    @Binding var showCardSubtitle: Bool
    var identifierPrefix = "appearance.cards"
    var body: some View {
        Toggle(isOn: $compactMetrics) {
            option("mine.appearance.compact_metrics", "紧凑指标", "rectangle.compress.vertical")
        }.accessibilityIdentifier(identifierPrefix + ".compactMetrics")
        Toggle(isOn: $showServiceStatus) {
            option("mine.appearance.status_dot", "显示服务状态", "circle.circle")
        }.accessibilityIdentifier(identifierPrefix + ".showServiceStatus")
        Toggle(isOn: $showCardSubtitle) {
            option("mine.appearance.item.subtitle", "显示卡片副标题", "text.alignleft")
        }.accessibilityIdentifier(identifierPrefix + ".showCardSubtitle")
    }
    private func option(_ key: String, _ fallback: String, _ symbol: String) -> some View {
        NastartLaunchpadCardOptionLabel(key: key, fallback: fallback, symbol: symbol)
    }
}

/// Shared monochrome/terracotta icon column so vector symbols align on one vertical rail across cards.
struct NastartRowIcon: View {
    let symbol: String
    var color: Color = AppTheme.accent
    var size: CGFloat = 16

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size, weight: .medium))
            .foregroundStyle(color)
            .frame(width: AppTheme.informationIconWidth, height: 22, alignment: .center)
            .accessibilityHidden(true)
    }
}

struct NastartIconRowLabel: View {
    let title: LocalizedStringKey
    let symbol: String
    var color: Color = AppTheme.accent

    init(_ title: LocalizedStringKey, symbol: String, color: Color = AppTheme.accent) {
        self.title = title
        self.symbol = symbol
        self.color = color
    }

    var body: some View {
        HStack(spacing: AppTheme.informationRowGap) {
            NastartRowIcon(symbol: symbol, color: color)
            Text(title)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        #if os(iOS)
        .alignmentGuide(.listRowSeparatorLeading) { _ in AppTheme.informationTitleOffset }
        #endif
    }
}

struct NastartIconValueRow<Value: View>: View {
    let title: LocalizedStringKey
    let symbol: String
    var color: Color = AppTheme.accent
    @ViewBuilder let value: () -> Value
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ title: LocalizedStringKey, symbol: String, color: Color = AppTheme.accent, @ViewBuilder value: @escaping () -> Value) {
        self.title = title
        self.symbol = symbol
        self.color = color
        self.value = value
    }

    init(_ title: LocalizedStringKey, symbol: String, value text: String, color: Color = AppTheme.accent) where Value == Text {
        self.title = title
        self.symbol = symbol
        self.color = color
        self.value = { Text(text) }
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    NastartIconRowLabel(title, symbol: symbol, color: color)
                    value()
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, AppTheme.informationTitleOffset)
                }
            } else {
                LabeledContent {
                    value()
                        .foregroundStyle(AppTheme.secondaryInk)
                        .multilineTextAlignment(.trailing)
                } label: {
                    NastartIconRowLabel(title, symbol: symbol, color: color)
                }
            }
        }
        #if os(iOS)
        .alignmentGuide(.listRowSeparatorLeading) { _ in AppTheme.informationTitleOffset }
        #endif
    }
}

#if !os(tvOS)
/// Shared adaptive single-select menu row: title left and value+chevron right at standard size,
/// wrapping the full selected value onto line 2 under accessibility sizes without truncation.
struct NastartAdaptiveMenuRow<Value: Hashable>: View {
    let title: LocalizedStringKey
    let symbol: String
    let selectedTitle: String
    @Binding var selection: Value
    let options: [(Value, String)]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Menu {
            Picker("", selection: $selection) {
                ForEach(options, id: \.0) { option in
                    Text(option.1).tag(option.0)
                }
            }
        } label: {
            Group {
                if typeSize.isAccessibilitySize {
                    stackedContent
                } else {
                    HStack(alignment: .center, spacing: 8) {
                        NastartIconRowLabel(title, symbol: symbol)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        valueBadge(multiline: false)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: AppTheme.settingsRowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .accessibilityElement(children: .combine)
        .alignmentGuide(.listRowSeparatorLeading) { _ in AppTheme.informationTitleOffset }
    }

    private var stackedContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            NastartIconRowLabel(title, symbol: symbol)
                .multilineTextAlignment(.leading)
            valueBadge(multiline: true)
                .padding(.leading, AppTheme.informationTitleOffset)
        }
    }

    private func valueBadge(multiline: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(selectedTitle)
                .font(.subheadline)
                .foregroundStyle(AppTheme.accentDeep)
                .multilineTextAlignment(multiline ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.accentDeep)
                .accessibilityHidden(true)
        }
    }
}
#endif

private struct NastartLaunchpadCardOptionLabel: View {
    let key: String
    let fallback: String
    let symbol: String
    @Environment(\.isFocused) private var focused
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(iconColor)
                .frame(width: 28, height: 22, alignment: .center)
                .accessibilityHidden(true)
            NastartSettingsText(key: key, fallback: fallback)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(textColor)
        }
    }
    private var iconColor: Color {
        #if os(tvOS)
        focused ? .black : AppTheme.accent
        #else
        AppTheme.accent
        #endif
    }
    private var textColor: Color {
        #if os(tvOS)
        focused ? .black : .primary
        #else
        .primary
        #endif
    }
}

/// Copy and layout only. Availability and all sync operations stay with the host.
enum NastartSyncScope: String, CaseIterable, Identifiable {
    case preferences, credentials, media
    var id: String { rawValue }
    var title: String {
        switch self {
        case .preferences: return "设置与事项"
        case .credentials: return "账号与授权"
        case .media: return "媒体资料与进度"
        }
    }
    var detail: String {
        switch self {
        case .preferences: return "在支持同步的设备上，可同步启动台卡片、服务显示、提醒、主题和布局。"
        case .credentials: return "密码、登录会话和访问令牌保存在本机，不参与 iCloud 同步。各设备仍需分别授权。"
        case .media: return "网络媒体库索引与海报保存在本机；Jellyfin 观看进度由对应的媒体服务器管理。"
        }
    }
    var symbol: String {
        switch self {
        case .preferences: return "slider.horizontal.3"
        case .credentials: return "key"
        case .media: return "play.rectangle"
        }
    }
}

struct NastartSyncScopeRow: View {
    let scope: NastartSyncScope
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                NastartSettingsText(key: "mine.sync.scope." + scope.id + ".title", fallback: scope.title)
            } icon: {
                Image(systemName: scope.symbol).foregroundStyle(AppTheme.accent).accessibilityHidden(true)
            }.font(titleFont)
            NastartSettingsText(key: "mine.sync.scope." + scope.id + ".detail", fallback: scope.detail)
                .font(bodyFont).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.sync.scope." + scope.id)
    }
    private var titleFont: Font {
        #if os(tvOS)
        TVType.body.weight(.semibold)
        #else
        .headline
        #endif
    }
    private var bodyFont: Font {
        #if os(tvOS)
        TVType.caption
        #else
        .body
        #endif
    }
}

enum NastartSyncUnavailableReason: Equatable {
    case installation, television
    var title: String { self == .television ? "此电视暂未提供 iCloud 同步" : "此版本暂不支持 iCloud 同步" }
    var detail: String {
        self == .television
            ? "此电视目前仅在本机保存设置和事项，不会自动同步手机或平板的内容。"
            : "本机内容会继续保留。请使用支持 iCloud 同步的 App 版本，再开启同步。"
    }
    var titleKey: String { self == .television ? "mine.sync.tv_unavailable" : "mine.sync.installation_unavailable" }
    var detailKey: String { self == .television ? "mine.sync.tv_unavailable_detail" : "mine.sync.error.missing_entitlement" }
}

struct NastartSyncUnavailableNotice: View {
    let reason: NastartSyncUnavailableReason
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                NastartSettingsText(key: reason.titleKey, fallback: reason.title)
            } icon: { Image(systemName: "icloud.slash").foregroundStyle(AppTheme.accent).accessibilityHidden(true) }
            .font(titleFont)
            NastartSettingsText(key: reason.detailKey, fallback: reason.detail)
                .font(bodyFont).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine).accessibilityIdentifier("settings.sync.unavailable")
    }
    private var titleFont: Font {
        #if os(tvOS)
        TVType.section
        #else
        .headline
        #endif
    }
    private var bodyFont: Font {
        #if os(tvOS)
        TVType.body
        #else
        .body
        #endif
    }
}

#if os(tvOS)
/// Shared presentation for the TV settings page and its offline preview.
struct NastartTVSyncOverview: View {
    let surface: AnyView
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Label("服务显示同步", systemImage: "icloud").font(TVType.section)
                Text("配置 iCloud 后可同步启动台的服务显示开关。电视的设置与事项保存在本机。")
                    .font(TVType.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(30)
            .background { surface }.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius))
            .accessibilityElement(children: .combine).accessibilityIdentifier("settings.sync.services").focusable()
            NastartSettingsText(key: "mine.sync.scope.title", fallback: "同步范围与本机数据")
                .font(TVType.section).accessibilityAddTraits(.isHeader)
            if typeSize.isAccessibilitySize {
                VStack(spacing: 24) { scopeCards }
            } else {
                HStack(alignment: .top, spacing: 24) { scopeCards }
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    private var scopeCards: some View {
        ForEach(NastartSyncScope.allCases) { scope in
            NastartSyncScopeRow(scope: scope).padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background { surface }.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)).focusable()
        }
    }
}
#endif

/// The membership shown by the iOS Plus page and the shared previews.
enum NastartPlusMembership: Equatable {
    case free, active, expired, unavailable
    var key: String {
        switch self {
        case .free: return "plus.status.free"
        case .active: return "plus.status.active"
        case .expired: return "plus.status.expired"
        case .unavailable: return "plus.overview.unavailable_status"
        }
    }
    var title: String {
        switch self {
        case .free: return "免费版"
        case .active: return "Plus 已开通"
        case .expired: return "Plus 已过期"
        case .unavailable: return "会员暂未开放"
        }
    }
}

struct NastartPlusOverview: View {
    let membership: NastartPlusMembership
    let surface: AnyView
    var showsMembership = true
    #if os(iOS)
    var subscriptionStore: EntitlementStore? = nil
    #endif
    @Environment(\.dynamicTypeSize) private var typeSize
    private let features: [(key: String, title: String, symbol: String, detail: String)] = [
        ("themes", "流光高级外观", "sparkles", "解锁通透渐变「流光」界面，「清流」与「栈列」排版永久免费"),
        ("icloud", "自动 iCloud 云同步", "icloud", "自动同步已支持的启动台布局、外观偏好与事项，过期保留本机数据")
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if showsMembership {
                panel {
                    VStack(alignment: .leading, spacing: 16) {
                        Label("Nastart Plus", systemImage: "sparkles")
                            .font(titleFont).foregroundStyle(AppTheme.accent)
                        NastartSettingsText(key: "plus.overview.intro", fallback: "为常用的设备、服务与日常管理，留出更多可能。")
                            .font(bodyFont).fixedSize(horizontal: false, vertical: true)
                        Label {
                            NastartSettingsText(key: membership.key, fallback: membership.title)
                        } icon: {
                            Image(systemName: membership == .active ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(membership == .active ? Color.green : .secondary)
                        }.font(bodyFont).accessibilityIdentifier("plus.overview.status")
                        #if os(iOS) && DEBUG
                        if subscriptionStore?.isDebugPlusActive == true {
                            Text("plus.status.debug_active")
                                .font(captionFont).foregroundStyle(.secondary)
                        }
                        #elseif os(tvOS) && DEBUG
                        if membership == .active {
                            Text("plus.status.debug_active")
                                .font(captionFont).foregroundStyle(.secondary)
                        }
                        #endif
                    }
                }
                #if os(iOS)
                if let subscriptionStore {
                    panel { NastartPlusPurchaseOptions(store: subscriptionStore) }
                }
                #else
                if membership != .active {
                    panel {
                        VStack(alignment: .leading, spacing: 10) {
                            NastartSettingsText(key: "plus.overview.purchase_title", fallback: "购买暂未开放")
                                .font(sectionFont).accessibilityAddTraits(.isHeader)
                            NastartSettingsText(key: "plus.overview.purchase_detail", fallback: "当前版本尚未开放购买与恢复。正式价格和购买方式将在开放时展示。")
                                .font(bodyFont).fixedSize(horizontal: false, vertical: true)
                        }.accessibilityIdentifier("plus.overview.availability")
                    }
                }
                #endif
            }
            featureSection
        }.frame(maxWidth: contentWidth, alignment: .leading).frame(maxWidth: .infinity)
    }
    private var featureSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            NastartSettingsText(key: "plus.overview.features", fallback: "Plus 功能预览")
                .font(sectionFont).accessibilityAddTraits(.isHeader)
            if typeSize.isAccessibilitySize {
                ForEach(features, id: \.key) { feature in featurePanel(feature) }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(features, id: \.key) { feature in featurePanel(feature) }
                }.fixedSize(horizontal: false, vertical: true)
            }
            NastartSettingsText(key: "plus.overview.scope", fallback: "核心功能（含卡片、多服务连接、提醒与「清流／栈列」主题）永久免费；Plus 到期后自动保留本机数据。")
                .font(captionFont).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: contentWidth, alignment: .leading).frame(maxWidth: .infinity)
    }
    private func featurePanel(_ feature: (key: String, title: String, symbol: String, detail: String)) -> some View {
        panel {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: feature.symbol).foregroundStyle(AppTheme.accent)
                    .font(sectionFont).accessibilityHidden(true)
                NastartSettingsText(key: "plus.feature." + feature.key, fallback: feature.title)
                    .font(sectionFont).fixedSize(horizontal: false, vertical: true)
                if feature.key == "icloud" {
                    #if os(tvOS) && !NASTART_TV_ICLOUD
                    NastartSettingsText(key: "plus.overview.tv_sync", fallback: "此电视暂未提供 iCloud 同步")
                        .font(bodyFont).fixedSize(horizontal: false, vertical: true)
                    #else
                    featureDetail(feature)
                    #endif
                } else { featureDetail(feature) }
                Spacer(minLength: 0)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func featureDetail(_ feature: (key: String, title: String, symbol: String, detail: String)) -> some View {
        NastartSettingsText(key: "plus.overview." + feature.key, fallback: feature.detail)
            .font(bodyFont).fixedSize(horizontal: false, vertical: true)
    }
    private func panel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content().frame(maxWidth: .infinity, alignment: .leading).padding(20)
            .background { surface }.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius))
            .overlay(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius).stroke(AppTheme.hairline, lineWidth: 1))
            #if os(tvOS)
            .focusable()
            #endif
    }
    private var contentWidth: CGFloat {
        #if os(tvOS)
        1100
        #else
        760
        #endif
    }
    private var titleFont: Font {
        #if os(tvOS)
        TVType.title
        #else
        .title2.weight(.bold)
        #endif
    }
    private var sectionFont: Font {
        #if os(tvOS)
        TVType.body.weight(.semibold)
        #else
        .subheadline.weight(.semibold)
        #endif
    }
    private var bodyFont: Font {
        #if os(tvOS)
        TVType.body
        #else
        .subheadline
        #endif
    }
    private var captionFont: Font {
        #if os(tvOS)
        TVType.caption
        #else
        .caption
        #endif
    }
}

#if os(iOS)
private struct NastartPlusPurchaseOptions: View {
    @ObservedObject var store: EntitlementStore
    @State private var showsSubscriptionManagement = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if store.plusStatus == .active {
                Button("plus.action.manage") { showsSubscriptionManagement = true }
                    .accessibilityIdentifier("plus.subscription.manage")
            } else {
                Text("plus.pricing").font(.headline).accessibilityAddTraits(.isHeader)
                catalog
            }
            Button("plus.action.restore") {
                Task { await store.restorePurchases() }
            }.accessibilityIdentifier("plus.purchase.restore")

            if store.isOperating {
                ProgressView().accessibilityLabel(Text("plus.purchase.processing"))
            }
            if let feedback = store.feedback {
                Text(LocalizedStringKey(feedback.rawValue))
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("plus.purchase.feedback")
            }
            Text("plus.subscription.footer")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .disabled(store.isOperating)
        .manageSubscriptionsSheet(isPresented: $showsSubscriptionManagement)
        .onChange(of: showsSubscriptionManagement) { isPresented in
            if !isPresented { Task { await store.refreshEntitlements() } }
        }
    }

    @ViewBuilder
    private var catalog: some View {
        if !AppStore.canMakePayments {
            Text("plus.error.restricted").font(.footnote).foregroundStyle(.secondary)
        } else {
            switch store.catalog {
            case .loading:
                ProgressView("plus.pricing.loading")
            case .unavailable:
                retryCatalog
            case .available(let products):
                ForEach(PlusStore.Plan.allCases, id: \.self) { plan in
                    if let product = products[plan] {
                        planButton(plan, product: product)
                    }
                }
                if products.count < PlusStore.Plan.allCases.count { retryCatalog }
                Text("plus.pricing.note").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var retryCatalog: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("plus.purchase.unavailable").font(.footnote).foregroundStyle(.secondary)
            Button("plus.action.retry") { Task { await store.loadProducts() } }
        }
    }

    private func planButton(_ plan: PlusStore.Plan, product: Product) -> some View {
        let title: LocalizedStringKey = plan == .monthly ? "plus.plan.monthly" : "plus.plan.yearly"
        let price: LocalizedStringKey = plan == .monthly
            ? "plus.plan.monthly.display_price \(product.displayPrice)"
            : "plus.plan.yearly.display_price \(product.displayPrice)"
        return Button {
            Task { await store.purchase(plan) }
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(title).fontWeight(.semibold)
                    Spacer()
                    Text(price)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).fontWeight(.semibold)
                    Text(price)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.vertical, 5)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier(plan.rawValue)
    }
}
#endif

/// Storage scope, not a query of saved accounts or cached media.
struct NastartPrivacyDataRows: View {
    #if os(iOS)
    var showsPolicyLink = false
    #endif

    private let rows: [(id: String, title: String, symbol: String, detail: String)] = [
        ("credentials", "登录凭据", "key", "保存在当前设备的系统钥匙串中"),
        ("local", "本机内容", "internaldrive", "媒体索引、设备文件进度、事项与外观保存在本机"),
        ("progress", "Jellyfin 观看进度", "play.rectangle", "由当前授权的 Jellyfin 服务器保存"),
        ("sync", "跨设备同步", "icloud", "以 iCloud 同步设置中支持的项目为准")
    ]
    var body: some View {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            #if os(tvOS)
            if index > 0 { Divider() }
            #endif
            HStack(alignment: .top, spacing: 12) {
                NastartRowIcon(symbol: row.symbol)
                VStack(alignment: .leading, spacing: 6) {
                    NastartSettingsText(key: "privacy.summary." + row.id + ".title", fallback: row.title)
                        .font(labelFont)
                    if row.id == "sync" {
                        #if os(tvOS)
                        NastartSettingsText(key: "privacy.summary.tv_sync", fallback: "此电视暂未提供 iCloud 同步")
                        #else
                        detail(row)
                        #endif
                    } else { detail(row) }
                }.fixedSize(horizontal: false, vertical: true)
            }.font(bodyFont).foregroundStyle(.primary).padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
        }
        #if os(iOS)
        if showsPolicyLink, let policyURL = URL(string: "https://nastart.lagransun.cn/privacy.html") {
            Link(destination: policyURL) {
                NastartPrivacyActionLabel(key: "mine.privacy.policy", symbol: "arrow.up.right.square")
            }.accessibilityIdentifier("privacy.policy.link")
        }
        #endif
    }
    private func detail(_ row: (id: String, title: String, symbol: String, detail: String)) -> some View {
        NastartSettingsText(key: "privacy.summary." + row.id + ".detail", fallback: row.detail)
    }
    private var labelFont: Font {
        #if os(tvOS)
        TVType.body.weight(.semibold)
        #else
        .subheadline.weight(.semibold)
        #endif
    }
    private var bodyFont: Font {
        #if os(tvOS)
        TVType.body
        #else
        .body
        #endif
    }
}

struct NastartPrivacyActionLabel: View {
    let key: String
    let symbol: String
    var body: some View {
        HStack(spacing: 12) {
            NastartRowIcon(symbol: symbol)
            Text(LocalizedStringKey(key)).foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#if os(iOS)
/// Receives saved-state only; never opens Keychain or checks server reachability.
struct NastartSavedCredentialRow: View {
    let hasCredential: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) { label; status }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    label
                    Spacer(minLength: 12)
                    status.fixedSize(horizontal: true, vertical: false)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("privacy.credentials.dsm.status")
    }
    private var label: some View {
        NastartPrivacyActionLabel(key: "mine.privacy.keychain.dsm", symbol: "key")
    }
    private var status: some View {
        Text(LocalizedStringKey(hasCredential ? "privacy.credentials.saved" : "privacy.credentials.unavailable"))
            .foregroundStyle(.secondary)
    }
}

/// Bindings stay with the owner; there is no export, sharing or persistence here.
struct NastartExportSelectionRows: View {
    @Binding var includeLaunchpad: Bool
    @Binding var includeReminders: Bool
    @Binding var includeSettings: Bool
    var body: some View {
        Toggle(isOn: $includeLaunchpad) {
            NastartPrivacyActionLabel(key: "mine.privacy.export.launchpad", symbol: "square.grid.2x2")
        }.accessibilityIdentifier("privacy.export.launchpad")
        Toggle(isOn: $includeReminders) {
            NastartPrivacyActionLabel(key: "mine.privacy.export.reminders", symbol: "bell")
        }.accessibilityIdentifier("privacy.export.reminders")
        Toggle(isOn: $includeSettings) {
            NastartPrivacyActionLabel(key: "mine.privacy.export.settings", symbol: "gearshape")
        }.accessibilityIdentifier("privacy.export.settings")
    }
}

/// Presentation only. The host supplies cleanup; previews only change a memory note.
struct NastartCacheClearPrompt: ViewModifier {
    @Binding var isPresented: Bool
    var note: LocalizedStringKey? = nil
    let onClear: () -> Void
    /// 点击取消按钮时调用（点空白处关闭不一定会调用）；正式页面不需要，离线预览用于计数。
    var onCancel: () -> Void = {}
    /// 与重置证书一致用居中 alert：单个破坏性操作，在各系统版本和 iPad 上位置一致，不会盖住页面标题。
    func body(content: Content) -> some View {
        content.alert("mine.privacy.clear_cache_confirm", isPresented: $isPresented) {
            Button("mine.privacy.clear_cache", role: .destructive, action: onClear)
            Button("action.cancel", role: .cancel, action: onCancel)
        } message: { message }
    }
    private var message: Text {
        if let note { return Text("privacy.cache.clear.detail") + Text("\n\n") + Text(note) }
        return Text("privacy.cache.clear.detail")
    }
}

/// The caller owns the action. Offline previews supply an in-memory no-op.
struct NastartCertificateResetPrompt: ViewModifier {
    @Binding var isPresented: Bool
    var note: LocalizedStringKey? = nil
    let onReset: () -> Void
    func body(content: Content) -> some View {
        content.alert("privacy.reset.title", isPresented: $isPresented) {
            Button("mine.privacy.reset_certificates", role: .destructive, action: onReset)
            Button("action.cancel", role: .cancel) {}
        } message: { message }
    }
    private var message: Text {
        if let note { return Text("privacy.reset.detail") + Text("\n\n") + Text(note) }
        return Text("privacy.reset.detail")
    }
}
#endif

/// Shared, read-only help content. No accounts, transport or persistence required.
enum NastartHelpTopic: String, CaseIterable, Identifiable {
    case connection, media, privacy, remote
    var id: String { rawValue }
    static var available: [Self] {
        #if os(tvOS)
        [.remote, .connection, .media, .privacy]
        #else
        [.connection, .media, .privacy]
        #endif
    }
    var title: String {
        switch self {
        case .connection: return "连接与媒体服务"
        case .media: return "浏览与播放"
        case .privacy: return "隐私与本机数据"
        case .remote: return "遥控器与 iPhone 输入"
        }
    }
    var subtitle: String {
        switch self {
        case .connection: return "DSM、Jellyfin 与媒体文件夹"
        case .media: return "海报、资料与播放控制"
        case .privacy: return "授权、索引与同步范围"
        case .remote: return "选择、返回与键盘协作"
        }
    }
    var symbol: String {
        switch self {
        case .connection: return "network"
        case .media: return "play.rectangle"
        case .privacy: return "lock.shield"
        case .remote: return "appletvremote.gen4"
        }
    }
    var sections: [NastartHelpSection] {
        switch self {
        case .connection: return [
            NastartHelpSection(id: "connection.nas", title: "设备与文件", detail: "连接 DSM 后，可以查看设备状态和共享文件。发现媒体服务后，仍需完成该服务自己的登录授权。"),
            NastartHelpSection(id: "connection.library", title: "媒体库与文件夹", detail: "Jellyfin 使用服务器已有的媒体库。WebDAV 在连接后选择媒体文件夹，也可以在连接管理中复用已有连接，添加其他文件夹。"),
            NastartHelpSection(id: "connection.edit", title: "修改连接或文件夹", detail: "在连接管理中编辑连接信息；更换媒体文件夹时，先验证并读取新目录，成功后再替换客户端索引。未完成验证或取消时保留原资料。")]
        case .media: return [
            NastartHelpSection(id: "media.posters", title: "海报与影片详情", detail: "在海报墙中浏览电影与剧集，进入详情可查看简介和演职人员。内容和图片以媒体库已有资料为准，部分影片可能暂时缺少封面或人物照片。"),
            NastartHelpSection(id: "media.files", title: "本地资料与只读整理", detail: "WebDAV 整理只读取所选目录中的文件、已有 NFO 与海报。索引保存在客户端，不改写 NAS 的文件、文件名或目录；尚未接入独立在线影片资料服务。"),
            NastartHelpSection(id: "media.controls", title: "播放控制", detail: "播放时可以暂停、继续和跳转进度。音轨、字幕及其他选项以片源和当前播放器实际提供的内容为准；首帧与跳转速度还受连接和文件格式影响。")]
        case .privacy: return [
            NastartHelpSection(id: "privacy.accounts", title: "账号与授权", detail: "登录凭据保存在当前设备的系统钥匙串中。DSM、Jellyfin 和 WebDAV 分别授权，识别到 NAS 不代表已经获得所有文件和媒体服务的访问权限。"),
            NastartHelpSection(id: "privacy.transport", title: "连接协议", detail: "WebDAV 可选择 HTTP 或 HTTPS。HTTP 不加密传输；服务支持时建议使用 HTTPS。具体连接地址和证书状态应以连接设置及实际服务为准。"),
            NastartHelpSection(id: "privacy.sync", title: "本机与跨设备", detail: "网络媒体库索引保存在客户端，Jellyfin 观看进度由服务器管理。iCloud 同步仅覆盖已接入的项目；Apple TV 当前未接入 iCloud 同步，不会自动复制手机或平板的账号与资料。")]
        case .remote: return [
            NastartHelpSection(id: "remote.navigation", title: "选择与返回", detail: "滑动遥控器移动焦点，按下确认。按返回键回到上一层。移动到顶部 Tab 即可切换页面，无需额外按下确认。"),
            NastartHelpSection(id: "remote.keyboard", title: "使用 iPhone 输入", detail: "选中输入框并进入 Apple TV 系统键盘后，可使用 iPhone 的 Apple TV 键盘通知输入。通知由系统提供，电视仍保留遥控器输入方式。")]
        }
    }
}
struct NastartHelpSection: Identifiable {
    let id: String
    let title: String
    let detail: String
}
struct NastartHelpTopicLabel: View {
    let topic: NastartHelpTopic
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NastartRowIcon(symbol: topic.symbol)
            VStack(alignment: .leading, spacing: 6) {
                NastartSettingsText(key: "help." + topic.id + ".title", fallback: topic.title)
                    .font(titleFont).foregroundStyle(.primary)
                NastartSettingsText(key: "help." + topic.id + ".subtitle", fallback: topic.subtitle)
                    .font(subtitleFont).foregroundStyle(.secondary)
            }.fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
    }
    private var titleFont: Font {
        #if os(tvOS)
        TVType.body.weight(.semibold)
        #else
        .headline
        #endif
    }
    private var subtitleFont: Font {
        #if os(tvOS)
        TVType.caption
        #else
        .subheadline
        #endif
    }
}
/// Real mobile/TV help articles and offline scenes use this exact body.
struct NastartHelpSectionBody: View {
    let section: NastartHelpSection
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NastartSettingsText(key: "help." + section.id + ".title", fallback: section.title)
                .font(titleFont).accessibilityAddTraits(.isHeader)
            NastartSettingsText(key: "help." + section.id + ".body", fallback: section.detail)
                .font(bodyFont).foregroundStyle(.primary).lineSpacing(4)
        }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
    private var titleFont: Font {
        #if os(tvOS)
        TVType.section
        #else
        .headline
        #endif
    }
    private var bodyFont: Font {
        #if os(tvOS)
        TVType.body
        #else
        .body
        #endif
    }

}

/// Presentation states describe inventory or a saved authorization, not a login probe.
enum NastartPlayerServiceState: String {
    case notObserved, discovered, savedAuthorization, online, installed, warning, stopped, unknown
    var title: String {
        switch self {
        case .notObserved: return "尚未确认"
        case .discovered: return "已发现服务线索"
        case .savedAuthorization: return "已保存独立授权"
        case .online: return "清单显示在线"
        case .installed: return "清单显示已安装"
        case .warning: return "清单状态异常"
        case .stopped: return "清单显示未运行"
        case .unknown: return "清单状态未知"
        }
    }
}

enum NastartPlayerIntegrations {
    static let products: [MediaServiceProduct] = [.jellyfin, .emby, .plex, .audioStation, .navidrome, .subsonic]
    static func symbol(for product: MediaServiceProduct) -> String {
        switch product {
        case .jellyfin: return "play.rectangle"
        case .emby: return "play.tv"
        case .plex: return "play.circle"
        case .navidrome: return "music.note.list"
        case .subsonic: return "music.note"
        case .audioStation: return "hifispeaker"
        }
    }
}

/// Hosts adapt their existing inventory. No credential reads or service discovery here.
struct NastartPlayerIntegrationRows: View {
    let state: (MediaServiceProduct) -> NastartPlayerServiceState
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        ForEach(NastartPlayerIntegrations.products, id: \.self) { product in
            VStack(alignment: .leading, spacing: 8) {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) { label(product); status(product) }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        label(product)
                        Spacer(minLength: 8)
                        status(product).multilineTextAlignment(.trailing)
                    }
                }
                NastartSettingsText(key: "mine.players.integration.native_ready", fallback: "已支持原生媒体库与播放")
                    .font(captionFont).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("player.integration." + product.rawValue)
            #if os(tvOS)
            if product != NastartPlayerIntegrations.products.last { Divider() }
            #endif
        }
    }
    private func label(_ product: MediaServiceProduct) -> some View {
        HStack(spacing: 12) {
            NastartRowIcon(symbol: NastartPlayerIntegrations.symbol(for: product))
            Text(product.title).fixedSize(horizontal: false, vertical: true)
        }
        #if os(tvOS)
        .font(TVType.body)
        #endif
    }
    private func status(_ product: MediaServiceProduct) -> some View {
        let value = state(product)
        return NastartSettingsText(key: "mine.players.integration." + value.rawValue, fallback: value.title)
            .font(captionFont).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
    private var captionFont: Font {
        #if os(tvOS)
        TVType.caption
        #else
        .caption
        #endif
    }
}

struct NastartPlayerIntegrationNotice: View {
    var body: some View {
        NastartSettingsText(key: "mine.players.integration.notice",
            fallback: "服务清单与登录授权分别管理。清单或发现状态不代表已登录；各媒体服务需单独授权。")
            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            #if os(tvOS)
            .font(TVType.caption)
            #else
            .font(.footnote)
            #endif
    }
}

/// Used by the two real player settings pages and the isolated settings scene.
struct NastartPlayerDefaultsRows: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        row(key: "mine.players.video_engine", title: "视频播放引擎", symbol: "play.rectangle") {
            Text(PlaybackEngineAvailability.videoEngineSummary)
        }
        #if os(tvOS)
        Divider()
        #endif
        row(key: "mine.players.opening_mode", title: "默认打开方式", symbol: "arrow.up.forward.app") {
            NastartSettingsText(key: "mine.players.internal_first", fallback: "App 内优先")
        }
    }
    private func row<Value: View>(key: String, title: String, symbol: String,
                                  @ViewBuilder value: () -> Value) -> some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    label(key: key, title: title, symbol: symbol)
                    value().foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    label(key: key, title: title, symbol: symbol)
                    Spacer(minLength: 4)
                    value().foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
        #if os(tvOS)
        .font(TVType.body)
        #endif
    }
    private func label(key: String, title: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            NastartRowIcon(symbol: symbol)
            NastartSettingsText(key: key, fallback: title)
        }.fixedSize(horizontal: false, vertical: true)
    }
}

enum AppTheme {
    // Claude-inspired warm monochrome visual language: warm paper #F9F9F7 in
    // light mode, deep obsidian #121214 in dark mode, pure cards, full-pill
    // capsules, and terracotta #CC7D5F / #D97953 accents.
    #if os(tvOS)
    private static func adaptiveRGB(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
        })
    }
    #else
    private static func adaptiveRGB(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
        })
    }
    #endif

    static let accent = adaptiveRGB(
        light: (0.800, 0.490, 0.373), // #CC7D5F
        dark: (0.851, 0.475, 0.325)   // #D97953
    )
    static let accentDeep = adaptiveRGB(
        light: (0.651, 0.361, 0.255), // #A65C41
        dark: (0.910, 0.560, 0.410)
    )
    static let softAccent = adaptiveRGB(
        light: (0.953, 0.890, 0.863),
        dark: (0.259, 0.165, 0.133)
    )
    static let primaryAction = Color(red: 0.122, green: 0.122, blue: 0.122) // #1F1F1F
    static let primaryInk = adaptiveRGB(
        light: (0.122, 0.122, 0.122), // #1F1F1F
        dark: (0.957, 0.957, 0.945)   // #F4F4F1
    )
    static let secondaryInk = adaptiveRGB(
        light: (0.340, 0.330, 0.310), // >= 7.5:1 on warm paper & white surfaces
        dark: (0.745, 0.737, 0.718)   // >= 9.0:1 on dark surfaces
    )
    static let pillFill = adaptiveRGB(
        light: (0.941, 0.937, 0.937), // #F0EFEF
        dark: (0.204, 0.204, 0.204)   // #343434
    )
    static let pillFillSubtle = adaptiveRGB(
        light: (0.933, 0.929, 0.914), // #EEEDE9
        dark: (0.173, 0.173, 0.180)   // #2C2C2E
    )
    static let selectedRowFill = adaptiveRGB(
        light: (0.937, 0.937, 0.918), // #EFEFEA
        dark: (0.255, 0.255, 0.255)   // #414141
    )
    static let background = adaptiveRGB(
        light: (0.976, 0.976, 0.969), // #F9F9F7
        dark: (0.071, 0.071, 0.078)   // #121214
    )
    static let groupedBackground = background
    static let secondarySurface = adaptiveRGB(
        light: (1.000, 1.000, 1.000), // #FFFFFF
        dark: (0.110, 0.110, 0.118)   // #1C1C1E
    )
    static let elevatedSurface = pillFill
    static let hairline = adaptiveRGB(
        light: (0.890, 0.886, 0.875),
        dark: (0.220, 0.220, 0.235)
    )
    static let invertedBackground = adaptiveRGB(
        light: (0.122, 0.122, 0.122), // #1F1F1F
        dark: (0.957, 0.957, 0.945)   // #F4F4F1
    )
    static let invertedForeground = adaptiveRGB(
        light: (1.000, 1.000, 1.000), // #FFFFFF
        dark: (0.071, 0.071, 0.078)   // #121214
    )

    static let cardCornerRadius: CGFloat = 20
    static let innerCardCornerRadius: CGFloat = 14
    static let iconBadgeCornerRadius: CGFloat = 10
    static let iconBadgeSize: CGFloat = 34
    static let sheetCornerRadius: CGFloat = 24
    static let barCornerRadius: CGFloat = 24
    static let actionCornerRadius: CGFloat = 14
    static let smallCapsuleHeight: CGFloat = 36
    static let mediumCapsuleHeight: CGFloat = 44
    static let controlSpacing: CGFloat = 10
    static let sectionSpacing: CGFloat = 12
    static let inlineContentSpacing: CGFloat = 16
    static let sectionHeaderHeight: CGFloat = 28
    static let settingsRowMinHeight: CGFloat = 44
    static let floatingMenuRowHeight: CGFloat = 42
    static let floatingMenuRightMargin: CGFloat = 14
    static let grabberWidth: CGFloat = 98
    static let grabberHeight: CGFloat = 24
    static let closeButtonSize: CGFloat = 36
    static let backButtonSize: CGFloat = 44

    static let statusHealthy = adaptiveRGB(
        light: (0.180, 0.545, 0.341), // #2E8B57
        dark: (0.310, 0.780, 0.490)   // #4FC77D
    )
    static let statusWarning = adaptiveRGB(
        light: (0.765, 0.467, 0.078), // #C37714
        dark: (0.961, 0.659, 0.145)   // #F5A825
    )
    static let statusDanger = adaptiveRGB(
        light: (0.784, 0.243, 0.231), // #C83E3B
        dark: (0.937, 0.325, 0.314)   // #EF5350
    )

    static let informationIconWidth: CGFloat = 28
    static let informationRowGap: CGFloat = 12
    static let informationTitleOffset = informationIconWidth + informationRowGap

    static let heroSerifFont = Font.system(.title2, design: .serif)
    static let pageTitleFont = Font.headline.weight(.semibold)
    static let rowTitleFont = Font.body
    static let bodyFont = Font.body
    static let captionDetailFont = Font.subheadline
    static let capsuleFont = Font.subheadline.weight(.medium)

    static func glassColors(dark: Bool) -> [Color] {
        dark
            ? [Color(red: 0.13, green: 0.16, blue: 0.36), Color(red: 0.32, green: 0.15, blue: 0.24), Color(red: 0.07, green: 0.31, blue: 0.34)]
            : [Color(red: 0.90, green: 0.90, blue: 0.99), Color(red: 0.99, green: 0.86, blue: 0.80), Color(red: 0.78, green: 0.90, blue: 0.94)]
    }
    static let screenGradient = LinearGradient(
        colors: [
            groupedBackground,
            accent.opacity(0.03),
            groupedBackground
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let accentGradient = LinearGradient(
        colors: [accent, accentDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// Shared by the mobile transport and the TV remote transport. Keep command
// values, symbols and button hierarchy together instead of copying defaults.
enum PlaybackControlDesign {
    static let seekStep = 15
    static let rates: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 2]
    static let backwardSymbol = "gobackward.15"
    static let forwardSymbol = "goforward.15"
    static let restartSymbol = "arrow.counterclockwise"
}

struct NastartPlaybackButtonStyle: ButtonStyle {
    var chrome = false
    @Environment(\.isEnabled) private var enabled
    #if os(tvOS)
    @Environment(\.isFocused) private var focused
    #else
    private let focused = false
    #endif
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(focused ? Color.black : Color.white)
            .background(focused ? AppTheme.accent : (chrome ? Color.black.opacity(0.46) : .clear), in: Circle())
            .overlay(Circle().strokeBorder(focused ? AppTheme.accent : (chrome ? .white.opacity(0.24) : .clear), lineWidth: focused ? 3 : 1))
            .opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.35)
    }
}

/// Continue and Start Over are peer playback actions on every terminal.
struct NastartMediaActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        MediaDetailActionStyle(accent: AppTheme.accent).makeBody(configuration: configuration)
    }
}

struct NastartPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if os(tvOS)
    @Environment(\.isFocused) private var focused
    #else
    private let focused = false
    #endif

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(foregroundColor)
            .modifier(NastartPrimaryButtonSize())
            .padding(.horizontal, 18)
            .background(backgroundColor, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(focused ? AppTheme.accent : Color.primary.opacity(colorScheme == .dark ? 0.16 : 0), lineWidth: focused ? 3 : 1)
            }
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.12),
                value: configuration.isPressed
            )
    }

    private var foregroundColor: Color {
        guard isEnabled else { return AppTheme.secondaryInk }
        return focused ? .black : AppTheme.invertedForeground
    }

    private var backgroundColor: Color {
        guard isEnabled else {
            return AppTheme.pillFill
        }
        return focused ? AppTheme.accent : AppTheme.invertedBackground
    }
}

private struct NastartPrimaryButtonSize: ViewModifier {
    func body(content: Content) -> some View {
        #if os(tvOS)
        content.frame(minWidth: 220, minHeight: 56)
        #else
        content.frame(maxWidth: .infinity, minHeight: AppTheme.mediumCapsuleHeight)
        #endif
    }
}

/// Full-pill capsule button adhering to Claude v0.1 heights (35.7pt small / 44pt medium)
/// and automatic black<->white inversion across light and dark mode.
struct NastartPillButtonStyle: ButtonStyle {
    enum Size {
        case small
        case medium

        var height: CGFloat {
            switch self {
            case .small: return AppTheme.smallCapsuleHeight
            case .medium: return AppTheme.mediumCapsuleHeight
            }
        }

        var minWidth: CGFloat {
            switch self {
            case .small: return 0
            case .medium: return 104
            }
        }
    }

    enum Tone {
        case inverted
        case tonal
        case accent
    }

    var size: Size = .medium
    var tone: Tone = .inverted
    var expandsHorizontally = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if os(tvOS)
    @Environment(\.isFocused) private var focused
    #else
    private let focused = false
    #endif

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTheme.capsuleFont)
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 18)
            .frame(minWidth: size.minWidth, maxWidth: expandsHorizontally ? .infinity : nil, minHeight: size.height, maxHeight: size.height)
            .background(backgroundColor, in: Capsule())
            .overlay {
                if focused {
                    Capsule().stroke(AppTheme.accent, lineWidth: 3)
                } else {
                    Capsule().stroke(AppTheme.hairline.opacity(tone == .tonal ? 0.85 : 0.25), lineWidth: 1)
                }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1) : 0.45)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
    }

    private var foregroundColor: Color {
        if focused { return .black }
        switch tone {
        case .inverted: return AppTheme.invertedForeground
        case .tonal: return AppTheme.primaryInk
        case .accent: return .white
        }
    }

    private var backgroundColor: Color {
        if focused { return AppTheme.accent }
        switch tone {
        case .inverted: return AppTheme.invertedBackground
        case .tonal: return AppTheme.pillFill
        case .accent: return AppTheme.accent
        }
    }
}

struct NastartSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if os(tvOS)
    @Environment(\.isFocused) private var focused
    #else
    private let focused = false
    #endif

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTheme.capsuleFont)
            .foregroundStyle(focused && isEnabled ? Color.black : (isEnabled ? AppTheme.primaryInk : .secondary))
            .frame(minHeight: AppTheme.mediumCapsuleHeight)
            .padding(.horizontal, 18)
            .background(focused && isEnabled ? AppTheme.accent : AppTheme.pillFill.opacity(isEnabled ? 1 : 0.55))
            .clipShape(Capsule())
            .overlay {
                Capsule()
                    .stroke(focused ? AppTheme.accent : AppTheme.hairline, lineWidth: focused ? 3 : 1)
            }
            .opacity(configuration.isPressed && !reduceMotion ? 0.72 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
    }
}

struct NastartStatusChip: View {
    let titleKey: LocalizedStringKey
    let symbol: String
    let color: Color

    var body: some View {
        Label(titleKey, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(color.opacity(0.11))
            .clipShape(Capsule())
            .overlay {
                Capsule().stroke(color.opacity(0.20), lineWidth: 1)
            }
    }
}

#if !os(tvOS)

extension View {
    func nastartCard(cornerRadius: CGFloat = AppTheme.cardCornerRadius, elevated: Bool = false) -> some View {
        self
            .modifier(NastartCardSurface())
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppTheme.hairline, lineWidth: 1)
            }
    }

    func nastartScreenBackground() -> some View {
        background(AppTheme.screenGradient.ignoresSafeArea())
    }

    func nastartSectionTitle() -> some View {
        font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .tracking(0.7)
    }
}

// One theme canvas for root pages and destinations, including modal forms.
struct NastartThemeBackground: View {
    var continuousCanvas = false
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @Environment(\.colorScheme) private var scheme
    private var theme: LaunchpadTheme {
        entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme)
    }
    var body: some View {
        ZStack {
            AppTheme.groupedBackground
            if theme == .glassDeck {
                LinearGradient(colors: AppTheme.glassColors(dark: scheme == .dark),
                    startPoint: .topLeading, endPoint: .bottomTrailing)
            } else if theme == .commandCenter && !continuousCanvas {
                LinearGradient(
                    colors: [
                        AppTheme.accent.opacity(scheme == .dark ? 0.14 : 0.08),
                        AppTheme.groupedBackground,
                        AppTheme.groupedBackground,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }.ignoresSafeArea()
    }
}

private struct NastartPageTheme: ViewModifier {
    var continuousCanvas = false
    @ViewBuilder func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { NastartThemeBackground(continuousCanvas: continuousCanvas) }
    }
}

private struct NastartAlignedInformationRowsKey: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var nastartAlignedInformationRows: Bool {
        get { self[NastartAlignedInformationRowsKey.self] }
        set { self[NastartAlignedInformationRowsKey.self] = newValue }
    }
}

extension View {
    func nastartPageList() -> some View {
        listStyle(.insetGrouped)
            .modifier(MediaInformationListMargins())
            .environment(\.nastartAlignedInformationRows, true)
    }

    func nastartPageContent() -> some View {
        nastartContentColumn(maxWidth: MediaInformationPageLayout.maximumContentWidth)
    }

    func nastartArticleContent() -> some View {
        nastartContentColumn(maxWidth: 700)
    }

    private func nastartContentColumn(maxWidth: CGFloat) -> some View {
        frame(maxWidth: maxWidth, alignment: .leading)
            .padding(.horizontal, MediaInformationPageLayout.edge)
            .frame(maxWidth: .infinity)
    }

    func nastartPageTheme(continuousCanvas: Bool = false) -> some View {
        modifier(NastartPageTheme(continuousCanvas: continuousCanvas))
    }

    @ViewBuilder func nastartListTopMargin(_ spacing: CGFloat? = AppTheme.inlineContentSpacing) -> some View {
        if #available(iOS 17.0, *), let spacing {
            contentMargins(.top, spacing, for: .scrollContent)
        } else {
            self
        }
    }

    func nastartRootNavigationTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline.weight(.regular))
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }
    func nastartSurface() -> some View { background { NastartSurfaceBackground() } }
    func nastartStackedGroup(highlightBorder: Bool = true) -> some View {
        nastartSurface()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(highlightBorder ? AppTheme.accent.opacity(0.18) : AppTheme.hairline, lineWidth: 1)
            }
    }

    func nastartStackedRoot() -> some View { modifier(NastartStackedRootStyle()) }
    func nastartStackedPageList(
        continuousCanvas: Bool = false,
        topMargin: CGFloat? = nil
    ) -> some View {
        nastartListTopMargin(topMargin)
            .nastartPageList()
            .nastartStackedRoot()
            .nastartPageTheme(continuousCanvas: continuousCanvas)
    }
    func nastartInlineStackedPageList() -> some View {
        nastartStackedPageList(continuousCanvas: true, topMargin: AppTheme.inlineContentSpacing)
    }
    @ViewBuilder func nastartPaneNavigationTitle(_ title: LocalizedStringKey, embedded: Bool) -> some View {
        if embedded { self } else { navigationTitle(title) }
    }
    func nastartListSection() -> some View { modifier(NastartListSectionStyle()) }
    @ViewBuilder func nastartCompactListSpacing() -> some View {
        if #available(iOS 17.0, *) {
            self.listSectionSpacing(AppTheme.sectionSpacing)
        } else {
            self
        }
    }
}

struct NastartStackedPage<Content: View>: View {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let content: (CGFloat?) -> Content

    var body: some View {
        if entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .commandCenter {
            GeometryReader { proxy in
                let width = proxy.size.width
                let split = UIDevice.current.userInterfaceIdiom == .pad &&
                    MediaInformationPageLayout.usesStackedColumns(width: width, accessibilitySize: typeSize.isAccessibilitySize)
                content(split ? MediaInformationPageLayout.stackedLeadingWidth(for: width) : nil)
                    .frame(maxWidth: split ? MediaInformationPageLayout.maximumContentWidth + 2 * MediaInformationPageLayout.edge : .infinity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            content(nil)
        }
    }
}

private struct NastartStackedRootStyle: ViewModifier {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore

    func body(content: Content) -> some View {
        let stacked = entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .commandCenter
        // A nil value inherits the existing system or screen-specific row floor.
        content.transformEnvironment(\.defaultMinListRowHeight) { height in
            if stacked { height = max(height, 44) }
        }
    }
}

/// Preserve native controls, grouping and Dynamic Type while aligning information rows.
private struct NastartListSectionStyle: ViewModifier {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @Environment(\.nastartAlignedInformationRows) private var alignsRows

    private var isStacked: Bool {
        entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .commandCenter
    }

    @ViewBuilder func body(content: Content) -> some View {
        let rowInset = MediaInformationPageLayout.rowInset
        let insets = EdgeInsets(top: 6, leading: rowInset, bottom: 6, trailing: rowInset)
        if isStacked {
            content
                .listRowInsets(insets)
                .listRowBackground(NastartSurfaceBackground().mediaInformationRowMeasurement())
                .listRowSeparatorTint(.primary.opacity(0.12))
                .monospacedDigit()
        } else if alignsRows {
            content.listRowInsets(insets).listRowBackground(NastartSurfaceBackground().mediaInformationRowMeasurement())
        } else {
            content.listRowBackground(NastartSurfaceBackground())
        }
    }
}

/// The canvas supplies the color; surfaces only separate content from it.
/// System material is deliberately avoided here because its light-mode tint
/// turns large cards into opaque white islands, especially on iOS 16.
struct NastartSurfaceBackground: View {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder var body: some View {
        if entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .glassDeck {
            if reduceTransparency {
                scheme == .dark ? Color(red: 0.16, green: 0.20, blue: 0.30) : Color(red: 0.86, green: 0.88, blue: 0.95)
            } else {
                Color.white.opacity(scheme == .dark ? 0.07 : 0.18)
            }
        } else { AppTheme.secondarySurface }
    }
}

private struct NastartCardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content.nastartSurface()
    }
}

/// 40pt grouped section header matching Claude v0.1 spacing rhythm.
struct NastartSectionHeader40: View {
    let title: LocalizedStringKey
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppTheme.secondaryInk)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
            }
        }
        .frame(minHeight: AppTheme.sectionHeaderHeight, alignment: .bottom)
        .padding(.bottom, 4)
    }
}

/// Three-row skeleton placeholder (circle avatar + long bar + short bar) for loading states.
struct NastartSkeletonRows: View {
    var rowCount: Int = 3
    @State private var shimmer = false

    var body: some View {
        VStack(spacing: 14) {
            ForEach(0..<max(1, rowCount), id: \.self) { _ in
                HStack(spacing: 12) {
                    Circle()
                        .fill(AppTheme.pillFill)
                        .frame(width: 42, height: 42)
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule()
                            .fill(AppTheme.pillFill)
                            .frame(maxWidth: .infinity)
                            .frame(height: 12)
                            .padding(.trailing, 32)
                        Capsule()
                            .fill(AppTheme.pillFillSubtle)
                            .frame(width: 120, height: 10)
                    }
                }
                .opacity(shimmer ? 0.55 : 0.95)
            }
        }
        .padding(.vertical, 8)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                shimmer = true
            }
        }
    }
}

/// Unified empty state: centered icon badge, title, concise next-step description,
/// and at most one primary/recovery action button.
struct NastartEmptyStateCard: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var actionTitle: LocalizedStringKey? = nil
    var actionIdentifier: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .frame(width: 56, height: 56)
                .background(AppTheme.pillFill, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(AppTheme.rowTitleFont.weight(.medium))
                .foregroundStyle(AppTheme.primaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(message)
                .font(AppTheme.captionDetailFont)
                .foregroundStyle(AppTheme.secondaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(NastartSecondaryButtonStyle())
                    .tint(AppTheme.accentDeep)
                    .padding(.top, 4)
                    .accessibilityIdentifier(actionIdentifier ?? "")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 20)
    }
}

/// Aesthetic/connection mode option card (115x102 proportion from Claude spec).
struct NastartChoiceCard: View {
    let title: LocalizedStringKey
    let symbol: String
    let isSelected: Bool
    var badge: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.primaryInk)
                    .frame(width: 36, height: 36)
                    .background(isSelected ? AppTheme.softAccent : AppTheme.pillFill, in: Circle())
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(AppTheme.primaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let badge {
                    Text(badge)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 102)
            .padding(.horizontal, 6)
            .background(AppTheme.secondarySurface, in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius - 4, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius - 4, style: .continuous)
                    .stroke(isSelected ? AppTheme.accent : AppTheme.hairline, lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
    }
}

/// My Servers style 6-cell OTP box backed by an accessible TextField for native paste/keypad.
struct NastartSixDigitOTPEntry: View {
    @Binding var code: String
    @FocusState private var focused: Bool

    var body: some View {
        let digits = Array(code.filter(\.isNumber).prefix(6))
        ZStack {
            TextField("", text: Binding(
                get: { code },
                set: { code = String($0.filter(\.isNumber).prefix(6)) }
            ))
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .focused($focused)
            .opacity(0.015)
            .frame(height: 52)
            .accessibilityLabel("6 位配对码")

            HStack(spacing: AppTheme.controlSpacing) {
                ForEach(0..<6, id: \.self) { index in
                    let charText = index < digits.count ? String(digits[index]) : ""
                    let isCursor = focused && index == min(digits.count, 5)
                    Text(charText.isEmpty ? "•" : charText)
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .foregroundStyle(charText.isEmpty ? AppTheme.secondaryInk.opacity(0.45) : AppTheme.primaryInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(AppTheme.pillFillSubtle, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(isCursor ? AppTheme.accent : AppTheme.hairline, lineWidth: isCursor ? 2 : 1)
                        }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
        }
    }
}

/// Floating "..." action card (right edge 14pt, row height 42pt, 24pt radius + shadow, tap outside to close).
struct NastartFloatingMenuOverlay<MenuContent: View>: View {
    @Binding var isPresented: Bool
    var topOffset: CGFloat = 58
    @ViewBuilder let menuContent: () -> MenuContent

    var body: some View {
        if isPresented {
            ZStack(alignment: .topTrailing) {
                Color.black.opacity(0.18)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) { isPresented = false }
                    }

                VStack(alignment: .leading, spacing: 2) {
                    menuContent()
                }
                .padding(8)
                .frame(width: 236)
                .background(AppTheme.secondarySurface, in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                        .stroke(AppTheme.hairline, lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.16), radius: 22, x: 0, y: 10)
                .padding(.top, topOffset)
                .padding(.trailing, AppTheme.floatingMenuRightMargin)
                .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .topTrailing)))
            }
            .zIndex(50)
        }
    }
}

struct NastartFloatingMenuRow: View {
    let title: LocalizedStringKey
    let symbol: String
    var role: ButtonRole? = nil
    var isSelected: Bool = false
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: AppTheme.controlSpacing) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(role == .destructive ? .red : AppTheme.primaryInk)
                Spacer()
                Image(systemName: symbol)
                    .font(.subheadline)
                    .foregroundStyle(role == .destructive ? .red : (isSelected ? AppTheme.accent : AppTheme.secondaryInk))
            }
            .padding(.horizontal, 12)
            .frame(height: AppTheme.floatingMenuRowHeight)
            .background(isSelected ? AppTheme.selectedRowFill : .clear, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Half-height sheet shell with centered 98x24 grabber and top-left 36x36 close button.
struct NastartHalfSheetShell<Content: View>: View {
    let title: LocalizedStringKey
    @Environment(\.dismiss) private var dismiss
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.primaryInk)
                            .frame(width: AppTheme.closeButtonSize, height: AppTheme.closeButtonSize)
                            .background(AppTheme.pillFill, in: Circle())
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                    Spacer()
                }
                Capsule()
                    .fill(AppTheme.secondaryInk.opacity(0.35))
                    .frame(width: 40, height: 4)
                    .frame(width: AppTheme.grabberWidth, height: AppTheme.grabberHeight)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            HStack {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryInk)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)

            content()
        }
        .background(AppTheme.groupedBackground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        .nastartSheetCornerRadius(AppTheme.sheetCornerRadius)
    }
}

private extension View {
    @ViewBuilder func nastartSheetCornerRadius(_ radius: CGFloat) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationCornerRadius(radius)
        } else {
            self
        }
    }
}

#endif

#if DEBUG
/// This root never constructs account, sync or discovery stores. The only appearance store it builds is the
/// settings-appearance scene's, bound to a temporary synthetic preferences suite with change notification
/// disabled (see `OfflineAppearanceHost`); it never reads or writes the user's standard defaults.
struct NastartOfflineUIRoot: View {
    let configuration: OfflineUIConfiguration
    @Environment(\.dynamicTypeSize) private var systemTypeSize
    private var dark: Bool { configuration.appearance == .dark }
    private var background: AnyView {
        switch configuration.theme {
        case .cleanGrid: return AnyView(AppTheme.background)
        case .commandCenter: return AnyView(AppTheme.screenGradient)
        case .glassDeck: return AnyView(LinearGradient(colors: AppTheme.glassColors(dark: dark),
            startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
    private var surface: AnyView {
        configuration.theme == .glassDeck
            ? AnyView(Color.white.opacity(dark ? 0.07 : 0.18))
            : AnyView(AppTheme.secondarySurface)
    }
    var body: some View {
        Group {
            #if os(iOS)
            if configuration.scenario == .themeGallery {
                NastartOfflineThemeGalleryScene(background: background, surface: surface)
            } else if configuration.scenario == .localLibrary {
                NastartOfflineLocalLibraryScene(configuration: configuration, background: background, surface: surface)
            } else if configuration.scenario == .audioStationScroll {
                NastartOfflineAudioStationScrollScene(configuration: configuration)
            } else if configuration.scenario == .audioNowPlaying {
                if ProcessInfo.processInfo.arguments.contains("--offline-video-panels") {
                    OfflineVideoAccessoryScene(theme: LaunchpadTheme(rawValue: configuration.theme.rawValue) ?? .cleanGrid)
                } else {
                    OfflineAudioNowPlayingScene()
                }
            } else if [.launchpadRoot, .devicesRoot, .tasksRoot].contains(configuration.scenario) {
                NastartOfflineRootScene(configuration: configuration)
            } else if [.mineInfo, .diagnostics].contains(configuration.scenario) {
                NastartOfflineMineComponentsScene(configuration: configuration, background: background, surface: surface)
            } else {
                existingScene
            }
            #else
            existingScene
            #endif
        }
        .preferredColorScheme(dark ? .dark : .light)
        .environment(\.dynamicTypeSize, configuration.textSize == .large ? .accessibility2 : systemTypeSize)
        .tint(AppTheme.accent)
    }
    @ViewBuilder private var existingScene: some View {
        let mediaAppearance = NetworkMediaAppearance(
            accent: AppTheme.accent,
            background: background,
            surface: surface,
            commandStyle: configuration.theme == .commandCenter,
            offlineDynamicTypeSize: configuration.textSize == .large ? .accessibility2 : nil
        )
        if [.settings, .syncSettings, .privacy, .privacyReset, .privacyCache, .privacyExport, .playerSettings, .help, .helpDetail, .plus, .plusActive, .plusExpired, .plusFeatures].contains(configuration.scenario) {
            NastartOfflineSettingsScene(configuration: configuration, background: background, surface: surface)
        } else if [.connection, .connectionHTTP, .connectionEdit, .connectionError, .connectionBusy, .connectionActions].contains(configuration.scenario) {
            NavigationStack {
                OfflineWebDAVFormScene(configuration: configuration, appearance: mediaAppearance)
            }
        } else {
            OfflineMediaScene(configuration: configuration, appearance: mediaAppearance)
        }
    }
}
#if os(iOS)
private actor OfflineAudioPlaylistState {
    var createdPlaylists: [[String: Any]] = []
    var songsByPlaylist: [String: [[String: Any]]] = [
        "personal-1": [["id": "seed-1", "title": "初始曲目", "path": "/Fixture/seed-1.mp3"]],
    ]

    func createPlaylist(named name: String) -> [String: Any] {
        let id = "personal-created-\(createdPlaylists.count + 1)"
        let row: [String: Any] = ["id": id, "name": name, "library": "personal", "is_readonly": false]
        createdPlaylists.append(row)
        songsByPlaylist[id] = []
        return row
    }

    func allPlaylists() -> [[String: Any]] {
        [
            ["id": "shared", "name": "__SYNO_AUDIO_SHARED_SONGS__", "library": "shared"],
            ["id": "readonly-1", "name": "只读精选歌单", "is_readonly": true, "library": "personal"],
            ["id": "personal-1", "name": "合成可写歌单", "library": "personal"],
        ] + createdPlaylists
    }

    func append(_ songID: String, to playlistID: String) {
        var rows = songsByPlaylist[playlistID] ?? []
        if !rows.contains(where: { ($0["id"] as? String) == songID }) {
            rows.append(["id": songID, "title": "合成回填曲目", "path": "/Fixture/\(songID).mp3"])
            songsByPlaylist[playlistID] = rows
        }
    }

    func songsJSON(for playlistID: String) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "success": true,
            "data": ["playlists": [["id": playlistID, "additional": ["songs": songsByPlaylist[playlistID] ?? []]]]],
        ])
    }
}

private struct NastartOfflineAudioStationScrollScene: View {
    @StateObject private var host: OfflineRootStoresHost
    @StateObject private var store: AudioStationStore
    @StateObject private var navidromeStore: NavidromeStore
    private let showsNavidrome: Bool

    init(configuration: OfflineUIConfiguration) {
        _host = StateObject(wrappedValue: OfflineRootStoresHost(
            theme: LaunchpadTheme(rawValue: configuration.theme.rawValue) ?? .cleanGrid,
            dark: configuration.appearance == .dark))
        let navidromeCollections = ProcessInfo.processInfo.arguments.contains("--offline-navidrome-collections")
        self.showsNavidrome = navidromeCollections
        let collectionTracks = ProcessInfo.processInfo.arguments.contains("--offline-stacked-collection-tracks")
        let playedArtworkDirectory = ProcessInfo.processInfo.environment["NASTART_OFFLINE_PLAYED_ARTWORK"]
            .flatMap(UUID.init(uuidString:)).map {
                FileManager.default.temporaryDirectory.appendingPathComponent("audio-played-fixture-\($0.uuidString)")
            }
        let playedArtworkFixture = playedArtworkDirectory != nil
        let songActionsFixture = ProcessInfo.processInfo.arguments.contains("--offline-audio-song-actions")
        let readOnlyPlaylistFixture = ProcessInfo.processInfo.arguments.contains("--offline-audio-readonly-playlist")
        var audioURL: URL?
        if let directory = playedArtworkDirectory {
            let file = directory.appendingPathComponent("fixture.mp3")
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try OfflineAudioNowPlayingScene.playedArtworkMP3().write(to: file, options: .atomic)
                audioURL = file
            } catch { audioURL = nil }
        }
        let playlistFixtureState = OfflineAudioPlaylistState()
        _store = StateObject(wrappedValue: AudioStationStore(offlineClient: AudioStationClient { request in
            guard let url = request.url, url.host == "127.0.0.1" else { throw AudioStationError.invalidResponse }
            var params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let httpBody = request.httpBody, let form = String(data: httpBody, encoding: .utf8) {
                params.append(contentsOf: URLComponents(string: "http://127.0.0.1/?" + form)?.queryItems ?? [])
            }
            func param(_ name: String) -> String? { params.first(where: { $0.name == name })?.value }
            guard let api = param("api") else { throw AudioStationError.invalidResponse }
            let data: [String: Any]
            switch api {
            case "SYNO.AudioStation.Album" where playedArtworkFixture:
                data = ["albums": [["id": "fixture-album", "name": "合成回填专辑", "song_count": 1]]]
            case "SYNO.AudioStation.Song" where playedArtworkFixture:
                let insideAlbum = param("album") == "合成回填专辑"
                let track: [String: Any] = ["id": "fixture-member", "title": "合成回填曲目", "album_id": "fixture-album",
                    "additional": ["song_tag": ["album": "合成回填专辑", "album_artist": "合成专辑艺人", "year": 2005],
                                   "song_audio": ["codec": "mp3", "duration": 46]]]
                data = (insideAlbum || songActionsFixture) ? ["songs": [track], "total": 1] : ["songs": [], "total": 0]
            case "SYNO.AudioStation.Song" where param("album") == "合成专辑 1" &&
                ProcessInfo.processInfo.arguments.contains("--offline-stacked-album-tracks"):
                let tracks: [[String: Any]] = (1...2).map { number in
                    ["id": "stacked-album-\(number)", "title": "合成曲目 \(number)",
                     "path": "/Fixture/\(number).mp3",
                     "additional": ["song_tag": ["track": number, "album": "合成专辑 1", "artist": "合成歌手"],
                                    "song_audio": ["codec": "mp3", "duration": 60]]]
                }
                data = ["songs": tracks, "total": tracks.count]
            case "SYNO.AudioStation.Song" where collectionTracks && param("artist") == "合成歌手 1":
                let tracks: [[String: Any]] = (1...2).map { number in
                    ["id": "stacked-artist-\(number)", "title": "歌手曲目 \(number)",
                     "path": "/Fixture/artist-\(number).mp3",
                     "additional": ["song_tag": ["track": number, "album": "合成专辑 1", "artist": "合成歌手 1"],
                                    "song_audio": ["codec": "flac", "duration": 95]]]
                }
                data = ["songs": tracks, "total": tracks.count]
            case "SYNO.AudioStation.Artist" where collectionTracks:
                data = ["artists": [["name": "合成歌手 1"]], "total": 1]
            case "SYNO.AudioStation.Album":
                let featured = ["合成专辑 1", "合成专辑 2", "合成发现红", "合成发现绿", "合成发现蓝"]
                let catalog = (3...39).map { "合成专辑 \($0)" } + ["JAY"]
                data = ["albums": (featured + catalog).map { ["name": $0, "album_artist": "合成歌手"] }]
            case "SYNO.AudioStation.Playlist" where collectionTracks && param("method") == "getinfo":
                let songs: [[String: Any]] = (1...2).map { number in
                    ["id": "stacked-pl-\(number)", "title": "歌单曲目 \(number)",
                     "path": "/Fixture/pl-\(number).flac",
                     "additional": ["song_tag": ["track": number, "album": "合成专辑 1", "artist": "合成歌手 1"],
                                    "song_audio": ["codec": "flac", "duration": 110]]]
                }
                data = ["playlists": [["id": param("id") ?? "playlist-1", "additional": ["songs": songs]]]]
            case "SYNO.AudioStation.Playlist" where songActionsFixture:
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                if param("method") == "getinfo" {
                    let id = param("id") ?? "personal-1"
                    return (try await playlistFixtureState.songsJSON(for: id), response)
                } else if param("method") == "create" {
                    let name = param("name")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "新建歌单"
                    let created = await playlistFixtureState.createPlaylist(named: name.isEmpty ? "新建歌单" : name)
                    data = ["id": created["id"] as? String ?? "personal-created-1", "playlist": created]
                } else if param("method") == "updatesongs" {
                    if let id = param("id"), let songID = param("songs") {
                        await playlistFixtureState.append(songID, to: id)
                    }
                    data = [:]
                } else {
                    data = ["playlists": await playlistFixtureState.allPlaylists()]
                }
            case "SYNO.AudioStation.Playlist":
                data = ["playlists": (1...8).map { ["id": "playlist-\($0)", "name": "合成歌单 \($0)"] }]
            default: data = [:]
            }
            return (try JSONSerialization.data(withJSONObject: ["success": true, "data": data]),
                    HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }, playedArtworkCache: .init(directory: playedArtworkDirectory?.appendingPathComponent("cache")),
           authorization: AudioStationSession(
               baseURL: URL(string: "http://127.0.0.1:1/")!,
               sid: "fixture",
               username: "fixture",
               canEditPlaylists: !readOnlyPlaylistFixture
           ),
           offlinePlaybackURL: audioURL))
        let navSuite = "offline.navidrome." + UUID().uuidString
        let navDefaults = UserDefaults(suiteName: navSuite) ?? .standard
        let navEndpoint = URL(string: "https://nav.example.test:4533")!
        let navStore = NavidromeStore(
            title: "Navidrome",
            endpoint: navEndpoint,
            defaults: navDefaults,
            clientFactory: { url, _ in
                try SubsonicClient(endpoint: url, transport: { req, _ in
                    let path = req.url?.path ?? ""
                    let body: String
                    if path.hasSuffix("rest/getAlbumList2.view") {
                        body = #"{"subsonic-response":{"status":"ok","albumList2":{"album":[{"id":"al-1","name":"合成专辑 A","artist":"合成歌手 1","songCount":2,"year":2024}]}}}"#
                    } else if path.hasSuffix("rest/getArtists.view") {
                        body = #"{"subsonic-response":{"status":"ok","artists":{"index":[{"name":"H","artist":[{"id":"ar-1","name":"合成歌手 1","albumCount":1}]}]}}}"#
                    } else if path.hasSuffix("rest/getArtist.view") {
                        body = #"{"subsonic-response":{"status":"ok","artist":{"id":"ar-1","name":"合成歌手 1","albumCount":1,"album":[{"id":"al-1","name":"合成专辑 A","artist":"合成歌手 1","songCount":2,"year":2024}]}}}"#
                    } else if path.hasSuffix("rest/getAlbum.view") {
                        body = #"{"subsonic-response":{"status":"ok","album":{"id":"al-1","name":"合成专辑 A","artist":"合成歌手 1","songCount":2,"song":[{"id":"s-1","title":"专辑曲目 1","artist":"合成歌手 1","album":"合成专辑 A","track":1,"duration":180,"suffix":"flac"},{"id":"s-2","title":"专辑曲目 2","artist":"合成歌手 1","album":"合成专辑 A","track":2,"duration":190,"suffix":"flac"}]}}}"#
                    } else if path.hasSuffix("rest/getPlaylists.view") {
                        body = #"{"subsonic-response":{"status":"ok","playlists":{"playlist":[{"id":"pl-1","name":"合成歌单 A","owner":"alice","songCount":2,"duration":370}]}}}"#
                    } else if path.hasSuffix("rest/getPlaylist.view") {
                        body = #"{"subsonic-response":{"status":"ok","playlist":{"id":"pl-1","name":"合成歌单 A","owner":"alice","songCount":2,"duration":370,"entry":[{"id":"s-1","title":"歌单曲目 1","artist":"合成歌手 1","album":"合成专辑 A","track":1,"duration":180,"suffix":"flac"},{"id":"s-2","title":"歌单曲目 2","artist":"合成歌手 1","album":"合成专辑 A","track":2,"duration":190,"suffix":"flac"}]}}}"#
                    } else {
                        body = #"{"subsonic-response":{"status":"ok"}}"#
                    }
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(body.utf8))
                }, saltProvider: { "s1" })
            }
        )
        if navidromeCollections {
            navStore.installAuthenticatedSessionForTesting(SubsonicSession(endpoint: navEndpoint, username: "alice", password: "pw", serverType: "navidrome"))
        }
        _navidromeStore = StateObject(wrappedValue: navStore)
    }

    var body: some View {
        AppTabRootView(sectionOverride: { section in
            if section == .launchpad {
                return AnyView(NavigationStack {
                    if showsNavidrome {
                        NavidromeLibraryView(offlineStore: navidromeStore)
                            .task {
                                if navidromeStore.playlists.isEmpty { await navidromeStore.loadOverview() }
                            }
                    } else {
                        GeometryReader { viewport in
                            let testsShortViewport = ProcessInfo.processInfo.arguments.contains("--offline-audio-short-portrait")
                            AudioStationLibraryView(offlineStore: store)
                                .frame(maxHeight: testsShortViewport ? min(480, viewport.size.height) : .infinity)
                                .task {
                                    if store.albums.isEmpty { await store.loadOverview() }
                                }
                        }
                    }
                })
            }
            return AnyView(Color.clear)
        })
        .environmentObject(host.connectionStore)
        .environmentObject(host.appearanceStore)
        .environmentObject(host.entitlementStore)
        .environmentObject(host.dataStore)
    }
}

/// 真实“存储与媒体”页，不带 NAS 上下文、服务或文件入口，因此不会恢复 NAS 会话或做局域网发现。
/// 测试者手动添加本机回环只读 WebDAV（如 http://127.0.0.1:8089）。媒体库与连接写入本安装的
/// 正式存储，仅在自建模拟器上使用。
private struct NastartOfflineLocalLibraryScene: View {
    let configuration: OfflineUIConfiguration
    let background: AnyView
    let surface: AnyView
    var body: some View {
        NavigationStack {
            networkMediaLibraryView(nas: nil, appearance: NetworkMediaAppearance(
                accent: AppTheme.accent, background: background, surface: surface,
                commandStyle: configuration.theme == .commandCenter))
        }
        .safeAreaInset(edge: .bottom) {
            Text("离线界面测试 · 仅连接手动添加的本机 WebDAV").font(.caption2).dynamicTypeSize(.large)
                .foregroundStyle(.secondary).padding(.vertical, 8)
                .frame(maxWidth: .infinity).background(.background)
                .accessibilityIdentifier("offline.local-library.banner")
        }
    }
}

/// 正式的启动台、设备、事项根页面，承载在隔离 store 上：示例数据、临时偏好域（含 `@AppStorage`），
/// 不读写钥匙串，不联网，不排通知，不写同步标记，也不读取本机保存的 NAS 快照。
@MainActor final class OfflineRootStoresHost: ObservableObject {
    static let suiteName = "nastart.offline-ui.roots"
    let suite: UserDefaults
    let dataStore: AppDataStore
    let connectionStore: NASConnectionStore
    let appearanceStore: AppearanceStore
    let entitlementStore: EntitlementStore
    let cloudSyncStore: CloudSyncStore
    let mediaLibraryRouter = MediaLibraryRouter()

    /// `theme`/`dark` 来自 `--offline-ui-theme`/`--offline-ui-appearance`，只写进临时域。
    init(theme: LaunchpadTheme = .cleanGrid, dark: Bool = false) {
        UserDefaults.standard.removePersistentDomain(forName: Self.suiteName)
        guard let suite = UserDefaults(suiteName: Self.suiteName) else {
            preconditionFailure("离线界面测试：无法创建临时偏好域")
        }
        suite.set(theme.rawValue, forKey: LaunchpadTheme.storageKey)
        suite.set((dark ? AppThemeMode.dark : .light).rawValue, forKey: AppThemeMode.storageKey)
        self.suite = suite
        let unconnected = ProcessInfo.processInfo.arguments.contains("--offline-ui-unconnected")
        let recoveryFailed = ProcessInfo.processInfo.arguments.contains("--offline-ui-recovery-failed")
        dataStore = AppDataStore.offlineFixture(
            defaults: suite,
            provider: unconnected ? DisconnectedAppDataProvider() : MockAppDataProvider()
        )
        if recoveryFailed {
            dataStore.setTestingConnectionRecoveryFailed()
        }
        if ProcessInfo.processInfo.arguments.contains("--offline-ui-p1-layout") {
            dataStore.setTestingP1Layout(
                includesImageDigest: ProcessInfo.processInfo.arguments.contains("--offline-ui-p1-image-digest"),
                emptyServices: ProcessInfo.processInfo.arguments.contains("--offline-ui-p1-empty")
            )
        }
        if ProcessInfo.processInfo.arguments.contains("--offline-ui-p1-tasks") {
            dataStore.setTestingP1Tasks(empty: ProcessInfo.processInfo.arguments.contains("--offline-ui-p1-empty"))
        }
        if ProcessInfo.processInfo.arguments.contains("--offline-ui-healthy-services") {
            dataStore.setTestingHealthyServices()
        }
        connectionStore = NASConnectionStore(
            offlineFixture: dataStore.device,
            connected: !unconnected && !recoveryFailed
        )
        appearanceStore = AppearanceStore(defaults: suite, noteChange: {})
        cloudSyncStore = CloudSyncStore(defaults: suite)
        let freeEntitlement = ProcessInfo.processInfo.arguments.contains("--offline-ios-free-entitlement")
        entitlementStore = EntitlementStore(offlineFixtureStatus: freeEntitlement ? .free : .active)
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: Self.suiteName)
    }
}

private struct NastartOfflineRootScene: View {
    let scenario: OfflineUIConfiguration.Scenario
    @StateObject private var host: OfflineRootStoresHost
    private var usesNarrowViewport: Bool {
        ProcessInfo.processInfo.arguments.contains("--offline-ui-p1-narrow")
    }
    init(configuration: OfflineUIConfiguration) {
        scenario = configuration.scenario
        _host = StateObject(wrappedValue: OfflineRootStoresHost(
            theme: LaunchpadTheme(rawValue: configuration.theme.rawValue) ?? .cleanGrid,
            dark: configuration.appearance == .dark))
    }
    var body: some View {
        Group {
            switch scenario {
            case .devicesRoot: DevicesView()
            case .tasksRoot: TasksView()
            default:
                if ProcessInfo.processInfo.arguments.contains("--offline-ui-mine-root") { MineView() }
                else { LaunchpadView() }
            }
        }
        .environmentObject(host.dataStore)
        .environmentObject(host.connectionStore)
        .environmentObject(host.entitlementStore)
        .environmentObject(host.appearanceStore)
        .environmentObject(host.cloudSyncStore)
        .environmentObject(host.mediaLibraryRouter)
        .environmentObject(DiagnosticLogStore.shared)
        .defaultAppStorage(host.suite)
        .transformEnvironment(\.horizontalSizeClass) { if usesNarrowViewport { $0 = .compact } }
        .frame(maxWidth: usesNarrowViewport ? 440 : .infinity)
        .safeAreaInset(edge: .bottom) {
            Text("离线界面测试 · 示例数据，不联网、不保存").font(.caption2).dynamicTypeSize(.large)
                .foregroundStyle(.secondary).padding(.vertical, 8)
                .frame(maxWidth: .infinity).background(.background)
                .accessibilityIdentifier("offline.roots.banner")
        }
    }
}

/// 临时合成偏好域 + 绑定到它的 `AppearanceStore`。每次创建都先清空同名域（场景启动即为空），
/// 销毁时再清一次；变更通知为空，不写 iCloud 本地改动标记，也不读写标准偏好域。
final class OfflineAppearanceHost: ObservableObject {
    static let suiteName = "nastart.offline-ui.appearance"
    let suite: UserDefaults
    let store: AppearanceStore

    init(theme: LaunchpadTheme? = nil) {
        UserDefaults.standard.removePersistentDomain(forName: Self.suiteName)
        guard let suite = UserDefaults(suiteName: Self.suiteName) else {
            preconditionFailure("离线界面测试：无法创建临时偏好域")
        }
        if let theme { suite.set(theme.rawValue, forKey: LaunchpadTheme.storageKey) }
        self.suite = suite
        self.store = AppearanceStore(defaults: suite, noteChange: {})
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: Self.suiteName)
    }
}

/// 读回临时偏好域的合成取值，并显示标准偏好域同名键（应始终不变）。只含布尔/枚举原始值。
private struct OfflineAppearanceReadback: View {
    @AppStorage private var language: String
    @AppStorage private var mode: String
    @AppStorage private var theme: String
    @AppStorage private var compact: Bool
    @AppStorage private var status: Bool
    @AppStorage private var subtitle: Bool

    init(suite: UserDefaults) {
        _language = AppStorage(wrappedValue: AppLanguage.system.rawValue, AppLanguage.storageKey, store: suite)
        _mode = AppStorage(wrappedValue: AppThemeMode.system.rawValue, AppThemeMode.storageKey, store: suite)
        _theme = AppStorage(wrappedValue: LaunchpadTheme.cleanGrid.rawValue, LaunchpadTheme.storageKey, store: suite)
        _compact = AppStorage(wrappedValue: true, AppearancePreferenceKeys.compactMetrics, store: suite)
        _status = AppStorage(wrappedValue: true, AppearancePreferenceKeys.showServiceStatus, store: suite)
        _subtitle = AppStorage(wrappedValue: false, AppearancePreferenceKeys.showCardSubtitle, store: suite)
    }

    private func onOff(_ value: Bool) -> String { value ? "开" : "关" }

    private var standardSubtitle: String {
        guard let value = UserDefaults.standard.object(forKey: AppearancePreferenceKeys.showCardSubtitle) as? Bool else {
            return "未设置"
        }
        return onOff(value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("临时域 · 语言 \(language) · 显示 \(mode) · 主题 \(theme)")
                .accessibilityIdentifier("offline.appearance.readback.choices")
            Text("临时域 · 紧凑指标 \(onOff(compact)) · 服务状态 \(onOff(status)) · 卡片副标题 \(onOff(subtitle))")
                .accessibilityIdentifier("offline.appearance.readback.toggles")
            Text("标准偏好域同名键（卡片副标题，应保持不变）：\(standardSubtitle)")
                .accessibilityIdentifier("offline.appearance.readback.standard")
        }.font(.caption).foregroundStyle(.secondary)
    }
}
#endif

/// Previews real settings labels and default rows, without instantiating the
/// account-backed Mine/TVSettings roots or their discovery/sync side effects.
private struct NastartOfflineSettingsScene: View {
    let configuration: OfflineUIConfiguration
    let background: AnyView
    let surface: AnyView
    @State private var showPrivacyReset = false
    @State private var showPrivacyCache = false
    @State private var privacyMessage: String?
    @State private var fixtureCompactMetrics = true
    @State private var fixtureShowServiceStatus = true
    @State private var fixtureShowCardSubtitle = false
    @State private var cacheClearRequests = 0
    @State private var cacheCancelRequests = 0
    #if os(iOS)
    @State private var fixtureHasCredential = true
    @StateObject private var appearanceHost = OfflineAppearanceHost()
    #endif
    var body: some View {
        NavigationStack {
            Group {
                if configuration.scenario == .privacyExport {
                    #if os(iOS)
                    exportSelectionPreview
                    #else
                    privacyPreview
                    #endif
                }
                else if [.privacy, .privacyReset, .privacyCache].contains(configuration.scenario) { privacyPreview }
                else if configuration.scenario == .syncSettings { syncPreview }
                else if configuration.scenario == .playerSettings { playerDefaults }
                else if configuration.scenario == .help { helpOverview }
                else if configuration.scenario == .helpDetail { helpArticle(.media) }
                else if [.plus, .plusActive, .plusExpired, .plusFeatures].contains(configuration.scenario) { plusPreview }
                else { settings }
            }
            #if os(iOS)
            .nastartPageList()
            #endif
            .background { background.ignoresSafeArea() }
            .navigationTitle(previewTitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }.tint(AppTheme.accent)
    }
    private var banner: some View {
        Text("离线界面测试 · 设置内容预览").font(.caption).foregroundStyle(.secondary)
            .accessibilityIdentifier("offline.settings.banner")
    }
    @ViewBuilder private var settings: some View {
        #if os(tvOS)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                banner
                Text("设置").font(TVType.section)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: TVLayout.gap), count: 3), spacing: TVLayout.gap) {
                    links
                }.buttonStyle(NastartOfflineSettingsTileStyle(glass: configuration.theme == .glassDeck))
            }.padding(70)
        }
        #else
        List {
            Section { links } header: { Text("设置") } footer: { banner }
                .listRowBackground(surface)
        }.scrollContentBackground(.hidden)
        #endif
    }
    private var links: some View {
        ForEach(NastartSettingsDestination.allCases) { destination in
            NavigationLink {
                if destination == .player { playerDefaults.navigationTitle("播放器") }
                else if destination == .icloud { syncPreview.navigationTitle("iCloud 同步") }
                else if destination == .help { helpOverview.navigationTitle("帮助与关于") }
                else if destination == .plus { plusPreview.navigationTitle("Nastart Plus") }
                else if destination == .privacy { privacyPreview.navigationTitle("隐私与安全") }
                else if destination == .appearance { appearanceCardsPreview.navigationTitle("外观") }
                else {
                    VStack(alignment: .leading, spacing: 20) {
                        banner
                        NastartSettingsItemLabel(destination: destination)
                        Text("此场景仅预览设置入口，不打开账户、连接或系统设置。")
                            .foregroundStyle(.secondary)
                    }.padding(24).background { background.ignoresSafeArea() }
                }
            } label: { NastartSettingsItemLabel(destination: destination) }
                .accessibilityIdentifier("offline.settings." + destination.rawValue)
        }
    }
    @ViewBuilder private var appearanceCardsPreview: some View {
        #if os(tvOS)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                banner
                Text("启动台卡片").font(TVType.section)
                VStack(alignment: .leading, spacing: 20) { appearanceCardRows }
                    .font(TVType.body)
                Text("切换仅用于离线预览，不会保存外观偏好。")
                    .font(TVType.caption).foregroundStyle(.secondary)
            }.padding(70)
        }.background { background.ignoresSafeArea() }
        #elseif os(iOS)
        Form {
            Section {
                AppearanceModeRows()
                LaunchpadCardOptionRows()
            } header: {
                NastartSettingsText(key: "mine.appearance.launchpad", fallback: "启动台")
            } footer: {
                Text("离线界面测试 · 使用正式偏好绑定，只写入临时合成偏好域，不修改已保存的外观。")
            }.listRowBackground(surface)
            Section {
                OfflineAppearanceReadback(suite: appearanceHost.suite)
            } header: {
                Text("临时偏好域读回")
            }.listRowBackground(surface)
        }.scrollContentBackground(.hidden).background { background.ignoresSafeArea() }
            .environmentObject(appearanceHost.store)
            .defaultAppStorage(appearanceHost.suite)
        #endif
    }
    private var appearanceCardRows: some View {
        NastartLaunchpadCardRows(compactMetrics: $fixtureCompactMetrics,
            showServiceStatus: $fixtureShowServiceStatus, showCardSubtitle: $fixtureShowCardSubtitle)
    }
    private var previewTitle: Text {
        if configuration.scenario == .syncSettings {
            #if os(tvOS)
            return Text("iCloud 同步")
            #else
            return Text(LocalizedStringKey("mine.sync.title"))
            #endif
        }
        if configuration.scenario == .privacyExport {
            #if os(iOS)
            return Text(LocalizedStringKey("mine.privacy.export"))
            #else
            return Text("隐私与安全")
            #endif
        }
        if [.privacy, .privacyReset, .privacyCache].contains(configuration.scenario) {
            #if os(tvOS)
            return Text("隐私与安全")
            #else
            return Text(LocalizedStringKey("mine.privacy.title"))
            #endif
        }
        if [.plus, .plusActive, .plusExpired, .plusFeatures].contains(configuration.scenario) { return Text("Nastart Plus") }
        if configuration.scenario == .helpDetail {
            return helpTitle(.media)
        }
        if configuration.scenario == .help {
            #if os(tvOS)
            return Text("帮助与关于")
            #else
            return Text(LocalizedStringKey("mine.about.title"))
            #endif
        }
        return Text(configuration.scenario == .playerSettings ? "播放器" : "我的")
    }
    private var privacyMarker: some View {
        NastartSettingsText(key: "privacy.offline", fallback: "离线界面测试 · 数据保存说明")
            .font(.caption).dynamicTypeSize(.large).foregroundStyle(.secondary)
    }
    @ViewBuilder private var privacyPreview: some View {
        #if os(tvOS)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                privacyMarker
                NastartSettingsText(key: "privacy.summary.title", fallback: "数据保存").font(TVType.section)
                VStack(alignment: .leading, spacing: 16) { NastartPrivacyDataRows() }
                    .padding(30).background { surface.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)) }
            }.padding(helpInsets)
        }.background { background.ignoresSafeArea() }
        #else
        Form {
            Section { privacyMarker }.listRowBackground(surface)
            Section { NastartPrivacyDataRows() } header: { Text("privacy.summary.title") }.listRowBackground(surface)
            Section {
                NavigationLink { credentialStatusPreview } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.keychain", symbol: "key")
                }.accessibilityIdentifier("offline.privacy.credentials")
                NavigationLink { exportSelectionPreview } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.export", symbol: "square.and.arrow.up")
                }.accessibilityIdentifier("offline.privacy.export")
                Button { showPrivacyReset = true } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.reset_certificates", symbol: "checkmark.shield")
                }.accessibilityIdentifier("offline.privacy.reset")
                if let privacyMessage { Text(privacyMessage) }
            } header: { Text("privacy.preview.actions") }.listRowBackground(surface)
            Section {
                Button { showPrivacyCache = true } label: {
                    NastartPrivacyActionLabel(key: "mine.privacy.clear_cache", symbol: "trash")
                }.accessibilityIdentifier("offline.privacy.clear-cache")
                Text("离线预览 · 确认清理 \(cacheClearRequests) 次 · 点击取消 \(cacheCancelRequests) 次")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("offline.privacy.cache-counters")
            } header: { Text("privacy.management.title") }
                footer: { Text("mine.privacy.cache.footer") }.listRowBackground(surface)
        }.scrollContentBackground(.hidden)
            .modifier(NastartCertificateResetPrompt(isPresented: $showPrivacyReset, note: "privacy.offline", onReset: {
                privacyMessage = "离线预览：未更改任何证书或账号。"
            }))
            .modifier(NastartCacheClearPrompt(isPresented: $showPrivacyCache, note: "privacy.offline", onClear: {
                cacheClearRequests += 1
                privacyMessage = String(localized: "privacy.cache.offline_result")
            }, onCancel: {
                cacheCancelRequests += 1
            }))
            .task {
                if configuration.scenario == .privacyReset { await Task.yield(); showPrivacyReset = true }
                else if configuration.scenario == .privacyCache { await Task.yield(); showPrivacyCache = true }
            }
        #endif
    }
    #if os(iOS)
    private var credentialStatusPreview: some View {
        Form {
            Section {
                privacyMarker
                Toggle("合成已保存凭据", isOn: $fixtureHasCredential)
            }.listRowBackground(surface)
            Section {
                Text("mine.privacy.keychain_desc").font(.subheadline).foregroundStyle(.secondary)
            }.listRowBackground(surface)
            Section { NastartSavedCredentialRow(hasCredential: fixtureHasCredential) }
                header: { Text("mine.privacy.keychain_items") }.listRowBackground(surface)
        }.scrollContentBackground(.hidden).background { background.ignoresSafeArea() }
            .navigationTitle("mine.privacy.keychain")
    }
    private var exportSelectionPreview: some View {
        NastartDataExportContent(isolatedStyle: .init(background: background, surface: surface), launchpad: {
            [.init(name: "合成媒体入口", category: .media, visible: true)]
        }, pending: {
            [TaskItem(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
                      title: "合成提醒", subtitle: "合成目标", symbol: "bell",
                      isUrgent: false, createdAt: Date(timeIntervalSince1970: 0), daysBefore: 7)]
        }, history: { [] }, settings: {
            .init(theme: configuration.theme.rawValue, language: AppLanguage.system.rawValue,
                  displayMode: configuration.appearance.rawValue)
        })
        .safeAreaInset(edge: .top) { privacyMarker.padding(.horizontal) }
        .modifier(NastartOfflineShareProbeHost())
    }
    #endif
    private var plusPreview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                NastartSettingsText(key: "plus.overview.offline", fallback: "离线界面测试 · 合成会员状态")
                    .font(.caption).dynamicTypeSize(.large).foregroundStyle(.secondary)
                if configuration.scenario == .plusFeatures {
                    NastartPlusOverview(membership: .free, surface: surface, showsMembership: false)
                } else {
                    NastartPlusOverview(membership: previewMembership, surface: surface)
                }
            }.padding(helpInsets)
        }.background { background.ignoresSafeArea() }
    }
    private var previewMembership: NastartPlusMembership {
        if configuration.scenario == .plusActive { return .active }
        if configuration.scenario == .plusExpired { return .expired }
        #if os(tvOS)
        return .unavailable
        #else
        return .free
        #endif
    }
    private func helpTitle(_ topic: NastartHelpTopic) -> Text {
        #if os(tvOS)
        Text(topic.title)
        #else
        Text(LocalizedStringKey("help." + topic.id + ".title"))
        #endif
    }
    private var helpMarker: some View {
        NastartSettingsText(key: "help.offline", fallback: "离线界面测试 · 帮助内容预览")
            .font(.caption).dynamicTypeSize(.large).foregroundStyle(.secondary)
    }
    private var helpOverview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                helpMarker
                ForEach(NastartHelpTopic.available) { topic in
                    NavigationLink { helpArticle(topic).navigationTitle(helpTitle(topic)) }
                        label: { NastartHelpTopicLabel(topic: topic).padding(18)
                            .background { surface.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)) } }
                        #if os(tvOS)
                        .buttonStyle(NastartOfflineSettingsTileStyle(glass: configuration.theme == .glassDeck))
                        #else
                        .buttonStyle(.plain)
                        #endif
                        .accessibilityIdentifier("offline.help.topic." + topic.id)
                }
            }.padding(helpInsets)
        }
    }
    private func helpArticle(_ topic: NastartHelpTopic) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                helpMarker
                ForEach(topic.sections) { section in
                    NastartHelpSectionBody(section: section).padding(18)
                        .background { surface.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)) }
                }
            }.padding(helpInsets)
        }.background { background.ignoresSafeArea() }
    }
    private var helpInsets: CGFloat {
        #if os(tvOS)
        70
        #else
        16
        #endif
    }
    @ViewBuilder private var syncPreview: some View {
        #if os(tvOS)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                banner
                NastartTVSyncOverview(surface: surface)
            }.padding(70)
        }
        #else
        Form {
            Section { NastartSyncUnavailableNotice(reason: .installation) }
                .listRowBackground(surface)
            Section {
                ForEach(NastartSyncScope.allCases) { scope in NastartSyncScopeRow(scope: scope) }
            } header: { Text("mine.sync.scope.title") }.listRowBackground(surface)
            Section { banner }.listRowBackground(surface)
        }.scrollContentBackground(.hidden)
        #endif
    }
    @ViewBuilder private var playerDefaults: some View {
        #if os(tvOS)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                banner
                NastartSettingsText(key: "mine.players.defaults", fallback: "默认方式").font(TVType.section)
                VStack(alignment: .leading, spacing: 20) { NastartPlayerDefaultsRows() }
                    .padding(30).background { surface.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)) }
                    .focusable()
                NastartSettingsText(key: "mine.players.integrations", fallback: "服务集成").font(TVType.section)
                VStack(alignment: .leading, spacing: 16) { playerIntegrationFixtureRows }
                    .padding(30).background { surface.clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)) }
                    .focusable()
                NastartPlayerIntegrationNotice().focusable()
            }.padding(70)
        }
        #else
        Form {
            Section { NastartPlayerDefaultsRows() } header: {
                NastartSettingsText(key: "mine.players.defaults", fallback: "默认方式")
            } footer: {
                NastartSettingsText(key: "mine.players.behavior_footer", fallback: "")
            }.listRowBackground(surface)
            Section { playerIntegrationFixtureRows } header: {
                NastartSettingsText(key: "mine.players.integrations", fallback: "服务集成")
            } footer: { NastartPlayerIntegrationNotice() }.listRowBackground(surface)
            Section { banner }.listRowBackground(surface)
        }.scrollContentBackground(.hidden)
        #endif
    }
    private var playerIntegrationFixtureRows: some View {
        NastartPlayerIntegrationRows { product in
            switch product {
            case .jellyfin: return .savedAuthorization
            case .emby: return .notObserved
            case .plex: return .stopped
            case .navidrome: return .installed
            default: return .unknown
            }
        }
    }
}
#if os(tvOS)
/// A store-free preview adapter matching the real TV tile's surface/focus
/// hierarchy. Do not use a solid accent action style for a navigation tile.
private struct NastartOfflineSettingsTileStyle: ButtonStyle {
    let glass: Bool
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(Color.primary)
            .background {
                if focused {
                    RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius).fill(TVTheme.surface)
                        .overlay(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius).fill(AppTheme.accent.opacity(0.22)))
                } else if glass {
                    RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius).fill(.regularMaterial)
                } else { RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius).fill(TVTheme.surface) }
            }
            .overlay(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)
                .stroke(focused ? AppTheme.accent : AppTheme.hairline, lineWidth: focused ? 3 : 1))
            .scaleEffect(focused && !reduceMotion ? 1.025 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
#endif
#endif
