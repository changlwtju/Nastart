import SwiftUI
import OSLog
import MediaPlayer
import NetworkMedia
import AVKit

enum TVTheme {
    private static func adaptive(_ light: (Double, Double, Double), _ dark: (Double, Double, Double)) -> Color {
        Color(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: value.0, green: value.1, blue: value.2, alpha: 1)
        })
    }
    static let accent = AppTheme.accent
    static let background = adaptive((0.976, 0.976, 0.969), (0.071, 0.071, 0.078))
    static let surface = adaptive((1, 1, 1), (0.110, 0.110, 0.118))
    static let note = adaptive((0.34, 0.33, 0.31), (0.80, 0.79, 0.77))
    static let warningInk = adaptive((0.50, 0.29, 0.10), (1.0, 0.72, 0.43))
    static let focusSurface = adaptive((0.92, 0.93, 0.94), (0.255, 0.255, 0.255))
    static let glassSurface = adaptive((0.98, 0.98, 1), (0.16, 0.17, 0.20))
    static let glassStart = adaptive((0.94, 0.94, 1), (0.10, 0.10, 0.22))
    static let glassMiddle = adaptive((1.0, 0.86, 0.72), (0.23, 0.13, 0.16))
    static let glassEdge = adaptive((0.72, 0.86, 0.99), (0.06, 0.22, 0.27))
    static let separator = Color.primary.opacity(0.08)
}

// A root-only header stays outside every tab's scroll view. tvOS 18 can leave
// the native scrolling tab bar offscreen even after focus has returned to it.
enum TVRootTab: String, CaseIterable, Identifiable {
    case launchpad, devices, tasks, mine
    var id: String { rawValue }
    var title: String {
        switch self { case .launchpad: return "启动台"; case .devices: return "设备"; case .tasks: return "事项"; case .mine: return "我的" }
    }
    var symbol: String {
        switch self { case .launchpad: return "square.grid.2x2"; case .devices: return "externaldrive"; case .tasks: return "checklist"; case .mine: return "person.crop.circle" }
    }
}

/// Each tab retains its own navigation stack. Only a stack's root participates
/// in the global tab bar; a pushed library/detail/settings page owns Back.
/// Observe the real root lifecycle (view-based NavigationLinks do not populate
/// a bound NavigationPath). Keep the bar mounted to avoid stealing restored focus.
struct TVRootNavigationShell<Root: View>: View {
    @ViewBuilder let root: (TVRootTab) -> Root
    let onSelect: (TVRootTab) -> Void
    @State private var selectedTab: TVRootTab
    @State private var visitedTabs: Set<TVRootTab>
    @State private var rootTabs = Set(TVRootTab.allCases)
    init(initialTab: TVRootTab = .launchpad, onSelect: @escaping (TVRootTab) -> Void = { _ in },
         @ViewBuilder root: @escaping (TVRootTab) -> Root) {
        self.root = root
        self.onSelect = onSelect
        _selectedTab = State(initialValue: initialTab)
        _visitedTabs = State(initialValue: [initialTab])
    }
    private var showsTabs: Bool { rootTabs.contains(selectedTab) }
    var body: some View {
        VStack(spacing: 0) {
            TVRootTabBar(selection: $selectedTab)
                .frame(height: showsTabs ? nil : 0)
                .opacity(showsTabs ? 1 : 0).clipped()
                .disabled(!showsTabs).allowsHitTesting(showsTabs)
                .accessibilityHidden(!showsTabs)
            ZStack {
                ForEach(TVRootTab.allCases) { tab in
                    if visitedTabs.contains(tab) || selectedTab == tab {
                        NavigationStack {
                            root(tab)
                                .onAppear { rootTabs.insert(tab) }
                                .onDisappear { rootTabs.remove(tab) }
                        }
                        .opacity(selectedTab == tab ? 1 : 0)
                        .allowsHitTesting(selectedTab == tab)
                        .disabled(selectedTab != tab)
                        .accessibilityHidden(selectedTab != tab)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }.tvPageTheme(continuousCanvas: true)
            .onChange(of: selectedTab) { tab in
                visitedTabs.insert(tab)
                onSelect(tab)
            }
    }
}

struct TVRootTabBar: View {
    @Binding var selection: TVRootTab
    @FocusState private var focusedTab: TVRootTab?
    @Namespace private var tabFocusScope
    var body: some View {
        HStack(spacing: TVLayout.labelGap) {
            ForEach(TVRootTab.allCases) { tab in
                Button { selection = tab } label: {
                    Label(tab.title, systemImage: tab.symbol)
                        .font(TVType.section)
                        .labelStyle(.titleAndIcon)
                        .padding(.horizontal, TVLayout.tabInset)
                        .frame(minHeight: TVLayout.tabHeight)
                }
                .buttonStyle(TVRootTabStyle(selected: selection == tab))
                .focused($focusedTab, equals: tab)
                .prefersDefaultFocus(selection == tab, in: tabFocusScope)
                .accessibilityIdentifier("tv.tab." + tab.id)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(TVLayout.labelGap).background(.thinMaterial, in: Capsule())
        .frame(maxWidth: .infinity).padding(.top, 8).padding(.bottom, 18)
        .focusSection()
        .focusScope(tabFocusScope)
        .defaultFocus($focusedTab, selection, priority: .userInitiated)
        .onAppear { focusedTab = selection }
        .onChange(of: focusedTab) { tab in
            if let tab { selection = tab }
        }
    }
}

private struct TVRootTabStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(selected || focused ? AppTheme.invertedForeground : .primary)
            .background(selected || focused ? AppTheme.invertedBackground : .clear, in: Capsule())
            .overlay(Capsule().strokeBorder(focused ? TVTheme.accent : .clear, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

enum TVPosterDensity: Int, CaseIterable, Identifiable {
    case large = 3, comfortable = 4, compact = 5
    var id: Int { rawValue }
    var title: String { switch self { case .large: return "舒展 · 每排 3 张"; case .comfortable: return "标准 · 每排 4 张"; case .compact: return "紧凑 · 每排 5 张" } }
}

struct TVPosterStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        MediaPosterFocusStyle(accent: TVTheme.accent).makeBody(configuration: configuration)
    }
}


// tvOS uses the remote Back/Menu key. Keep the dismissal boundary without
// adding a duplicate row that consumes space and becomes a focus stop.
private struct TVBackNavigation: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let enabled: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if enabled {
            content.onExitCommand { dismiss() }
        } else { content }
    }
}
extension View {
    func tvNavigationBack(enabled: Bool = true) -> some View {
        modifier(TVBackNavigation(enabled: enabled))
    }
}

enum TVType {
    static let hero = Font.system(size: 46, weight: .semibold)
    static let title = Font.system(size: 40, weight: .semibold)
    static let section = Font.system(size: 30, weight: .semibold)
    static let body = Font.system(size: 26, weight: .regular)
    static let caption = Font.system(size: 24, weight: .regular)
    static let micro = Font.system(size: 20, weight: .medium)
    static let rowTitle = body.weight(.medium)
    static let action = body.weight(.semibold)
}

enum TVLayout {
    static let gap: CGFloat = 24
    static let featureColumns = 3
    static let cardHeight: CGFloat = 160
    static let radius: CGFloat = 16
    static let informationRowHeight: CGFloat = 128
    static let shortcutHeight: CGFloat = 96
    static let shortcutVerticalInset: CGFloat = 12
    static let pageTop: CGFloat = 24
    static let pageSide: CGFloat = 70
    static let pageBottom: CGFloat = 40
    static let sectionGap: CGFloat = 24
    static let sectionHeadingGap: CGFloat = 14
    static let cardInset: CGFloat = 24
    static let cardVerticalInset: CGFloat = 16
    static let rowInset: CGFloat = 22
    static let rowRadius: CGFloat = 12
    static let stackedRowHeight: CGFloat = 76
    static let labelGap: CGFloat = 8
    static let actionGap = MediaTVToolbarStyle.spacing
    static let actionHeight = MediaTVToolbarStyle.height
    static let connectionActionWidth: CGFloat = 184
    static let actionInset: CGFloat = 24
    static let tabHeight: CGFloat = 72
    static let tabInset: CGFloat = 28
    static let focusStroke: CGFloat = 3
    static let loginInfoWidth: CGFloat = 500
    static let loginFormWidth: CGFloat = 820
    static let loginColumnGap: CGFloat = 86
    static let loginFieldHeight: CGFloat = 72
    static let loginFeedbackHeight: CGFloat = 60
    static let compactConnectionVerticalInset: CGFloat = 12
}

enum TVStatusCapsuleSize {
    case badge, status

    var font: Font { self == .badge ? TVType.micro : TVType.caption.weight(.medium) }
    var height: CGFloat { self == .badge ? 32 : 38 }
    var inset: CGFloat { self == .badge ? 10 : 14 }
}

extension View {
    func tvStatusCapsule(_ size: TVStatusCapsuleSize = .status, emphasized: Bool = false) -> some View {
        font(size.font)
            .foregroundStyle(emphasized ? AppTheme.primaryInk : TVTheme.note)
            .padding(.horizontal, size.inset)
            .padding(.vertical, 3)
            .frame(minHeight: size.height)
            .background(emphasized ? AppTheme.softAccent : AppTheme.pillFill, in: Capsule())
    }
}

/// Built-in feature sets keep equal columns across themes. User-managed
/// collections use full-width rows; poster browsing keeps its own density.
struct TVFixedFeatureGrid<Content: View>: View {
    let columns: Int
    @ViewBuilder let content: Content
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: TVLayout.gap), count: columns), spacing: TVLayout.gap) {
            content
        }
        .environment(\.tvCompactInformation, false)
        .buttonStyle(TVTileStyle())
        .focusSection()
    }
}

private struct TVCompactInformationKey: EnvironmentKey {
    static let defaultValue = false
}
extension EnvironmentValues {
    var tvCompactInformation: Bool {
        get { self[TVCompactInformationKey.self] }
        set { self[TVCompactInformationKey.self] = newValue }
    }
}
struct TVActiveStackedTheme: DynamicProperty {
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif
    var isActive: Bool {
        #if DEBUG
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: debugPlusOverride) == TVLaunchpadTheme.commandCenter.rawValue
        #else
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false) == TVLaunchpadTheme.commandCenter.rawValue
        #endif
    }
}

private struct TVInformationLayout: ViewModifier {
    private var stacked = TVActiveStackedTheme()

    func body(content: Content) -> some View {
        content.environment(\.tvCompactInformation, stacked.isActive)
    }
}

private struct TVStackedRootRowKey: EnvironmentKey { static let defaultValue = false }

private extension EnvironmentValues {
    var tvStackedRootRow: Bool {
        get { self[TVStackedRootRowKey.self] }
        set { self[TVStackedRootRowKey.self] = newValue }
    }
}

struct TVFeatureSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: TVLayout.sectionHeadingGap) {
            Text(title).font(TVType.section).accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

struct TVRootFeatureGroup<Content: View>: View {
    @Environment(\.tvCompactInformation) private var stacked
    var columns = TVLayout.featureColumns
    @ViewBuilder let content: () -> Content

    var body: some View {
        if stacked {
            VStack(spacing: 2, content: content)
                .environment(\.tvStackedRootRow, true)
                .buttonStyle(TVStackedRowStyle(featureSurface: true))
                .tvStackedGroupSurface()
                .focusSection()
        } else {
            TVFixedFeatureGrid(columns: columns, content: content)
        }
    }
}

struct TVStackedRowStyle: ButtonStyle {
    var selected = false
    var featureSurface = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(TVStackedRowFocus(selected: selected, featureSurface: featureSurface))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

private struct TVStackedRowFocus: ViewModifier {
    @Environment(\.isFocused) private var focused
    @Environment(\.colorScheme) private var scheme
    let selected: Bool
    let featureSurface: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: TVLayout.rowRadius)
        let usesInvertedInk = focused && !featureSurface
        content
            .foregroundStyle(usesInvertedInk ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
            .background(focused ? (featureSurface ? TVTheme.focusSurface : .primary) : .primary.opacity(selected ? 0.14 : 0), in: shape)
            .overlay(shape.stroke(focused && featureSurface ? TVTheme.accent : .clear, lineWidth: TVLayout.focusStroke))
            .contentShape(shape)
    }
}

extension View {
    func tvStackedGroupSurface() -> some View {
        background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: TVLayout.radius))
    }

    func tvMediaGroup(card: Bool = false, inset: CGFloat = 22) -> some View {
        modifier(TVMediaGroup(card: card, inset: inset))
    }

    @ViewBuilder func tvStackedFocusSection(active: Bool) -> some View {
        if active { focusSection() } else { self }
    }
}

private struct TVMediaGroup: ViewModifier {
    private var stacked = TVActiveStackedTheme()
    let card: Bool
    let inset: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(stacked.isActive || card ? inset : 0)
            .background {
                if stacked.isActive {
                    Color.clear.tvStackedGroupSurface()
                } else if card {
                    Color.clear.tvCardSurface()
                }
            }
            .focusSection()
    }
}

private struct TVReturnFocus<Value: Hashable>: ViewModifier {
    let focus: FocusState<Value?>.Binding
    let initial: Value?
    @State private var last: Value?

    func body(content: Content) -> some View {
        content.defaultFocus(focus, last ?? initial)
            .onChange(of: focus.wrappedValue) { value in
                if let value { last = value }
            }
            .onAppear {
                if let last { focus.wrappedValue = last }
            }
    }
}

extension View {
    func tvReturnFocus<Value: Hashable>(_ focus: FocusState<Value?>.Binding, initial: Value? = nil) -> some View {
        modifier(TVReturnFocus(focus: focus, initial: initial))
    }
}
extension View {
    func tvInformationLayout() -> some View { modifier(TVInformationLayout()) }
    func tvContinuousInformationPage() -> some View {
        tvPageTheme(continuousCanvas: true).tvInformationLayout()
    }

    /// Keep the remote focus clearance at the edges, without a large blank
    /// header above every information page.
    @ViewBuilder func tvPageInsets() -> some View {
        if #available(tvOS 17.0, *) {
            // Resolve against the scroll viewport, not the intrinsic width of a
            // short title or a NavigationLink's originating grid cell.
            frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, TVLayout.pageSide).padding(.top, TVLayout.pageTop).padding(.bottom, TVLayout.pageBottom)
                .containerRelativeFrame(.horizontal, alignment: .leading)
        } else {
            frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, TVLayout.pageSide).padding(.top, TVLayout.pageTop).padding(.bottom, TVLayout.pageBottom)
        }
    }
}

private extension View {
    @ViewBuilder func tvUnclippedScroll() -> some View {
        if #available(tvOS 17.0, *) { scrollClipDisabled() } else { self }
    }
}

enum TVPlusEntitlement {
    static let debugOverrideKey = "debug.nastart.plusOverride"
    static let themeStorageKey = "appearance.launchpadTheme"

    static var isActive: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: debugOverrideKey)
        #else
        return false
        #endif
    }

    static func effectiveTheme(rawTheme: String, hasPlus: Bool = isActive) -> String {
        let resolved = TVLaunchpadTheme(rawValue: rawTheme) ?? .cleanGrid
        if resolved.requiresPlus && !hasPlus { return TVLaunchpadTheme.cleanGrid.rawValue }
        return resolved.rawValue
    }
}

enum TVLaunchpadTheme: String, CaseIterable, Identifiable {
    case cleanGrid, commandCenter, glassDeck
    var id: String { rawValue }
    var title: String { switch self { case .cleanGrid: return "清流"; case .commandCenter: return "栈列"; case .glassDeck: return "流光" } }
    var summary: String { switch self { case .cleanGrid: return "清晰分组，轻盈卡片"; case .commandCenter: return "紧凑横列，状态一览"; case .glassDeck: return "柔和渐层，通透层次" } }
    var requiresPlus: Bool { self == .glassDeck }
}

/// Television page commands share the media toolbar's focus and typography.
struct TVHeaderActionButton: View {
    let title: String
    var systemImage: String? = nil
    var role: ButtonRole? = nil
    var minimumWidth: CGFloat? = nil
    var focusStroke: CGFloat = 2
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .buttonStyle(MediaTVToolbarStyle(accent: TVTheme.accent, minimumWidth: minimumWidth, focusStroke: focusStroke))
    }
}

/// Canonical form/detail action button so secondary stacked actions share TVType.body typography and focus surface.
struct TVFormActionButton: View {
    let title: String
    var systemImage: String? = nil
    var role: ButtonRole? = nil
    var fullWidth: Bool = false
    var prominent: Bool = false
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
            .font(TVType.action)
            .foregroundStyle(role == .destructive ? .red : (prominent ? Color.black : .primary))
            .padding(.horizontal, TVLayout.actionInset)
            .padding(.vertical, TVLayout.labelGap)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: prominent ? TVLayout.loginFieldHeight : TVLayout.actionHeight,
                   alignment: prominent ? .center : .leading)
        }
        .buttonStyle(TVTileStyle(scalesOnFocus: !prominent, prominent: prominent))
    }
}

struct TVFocusSegmentItem<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    let identifier: String
    var id: Value { value }
}

/// Segmented selector whose active section follows remote directional focus, eliminating redundant Select presses.
struct TVFocusSegmentedBar<Value: Hashable>: View {
    let items: [TVFocusSegmentItem<Value>]
    @Binding var selection: Value
    @FocusState private var focusedItem: Value?
    @Namespace private var focusScope

    var body: some View {
        HStack(spacing: TVLayout.gap) {
            ForEach(items) { item in
                let selected = selection == item.value
                Button {
                    selection = item.value
                } label: {
                    HStack(spacing: 12) {
                        Text(item.title)
                            .font(TVType.body.weight(selected ? .semibold : .regular))
                        if selected {
                            Image(systemName: "checkmark")
                                .font(TVType.caption.weight(.semibold))
                                .foregroundStyle(TVTheme.accent)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                }
                .buttonStyle(TVTileStyle())
                .focused($focusedItem, equals: item.value)
                .prefersDefaultFocus(selected, in: focusScope)
                .accessibilityIdentifier(item.identifier)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .focusSection()
        .focusScope(focusScope)
        .defaultFocus($focusedItem, selection, priority: .userInitiated)
        .onChange(of: focusedItem) { next in
            if let next, selection != next {
                selection = next
            }
        }
    }
}

/// Shared graphite/amber hierarchy, with a visible remote focus treatment.
struct TVTileStyle: ButtonStyle {
    var scalesOnFocus = true
    var prominent = false
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif
    @Environment(\.isFocused) private var focused
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var effectiveTheme: String {
        #if DEBUG
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: debugPlusOverride)
        #else
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false)
        #endif
    }
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: TVLayout.radius)
        return configuration.label
            .foregroundStyle(Color.primary.opacity(enabled ? 1 : 0.4))
            .background {
                if prominent {
                    shape.fill(focused ? Color.white : TVTheme.accent.opacity(enabled ? 1 : 0.65))
                } else if focused {
                    shape.fill(TVTheme.focusSurface)
                } else if effectiveTheme == "glassDeck" {
                    shape.fill(.regularMaterial)
                } else {
                    shape.fill(TVTheme.surface)
                }
            }
            .overlay(shape.strokeBorder(focused ? TVTheme.accent : TVTheme.separator,
                                        lineWidth: focused ? TVLayout.focusStroke : 1))
            .scaleEffect(focused && scalesOnFocus && !reduceMotion ? 1.05 : 1)
            .shadow(color: .black.opacity(focused ? 0.3 : 0), radius: 18, y: 10)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
    }
}

/// Crisp, non-glaring dark-surface + accent-ring toggle row for tvOS settings.
struct TVSettingsToggleRow: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    @Binding var isOn: Bool
    var identifier: String? = nil
    @Environment(\.isFocused) private var focused

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 20) {
                TVIconBadge(symbol: symbol, emphasized: isOn)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(TVType.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(TVType.caption)
                            .foregroundStyle(TVTheme.note)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 16)
                Text(isOn ? "已开启" : "已关闭")
                    .font(TVType.caption.weight(.semibold))
                    .foregroundStyle(isOn ? TVTheme.accent : TVTheme.note)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(isOn ? TVTheme.accent.opacity(0.18) : Color.white.opacity(0.08))
                    )
                    .overlay(
                        Capsule().strokeBorder(isOn ? TVTheme.accent.opacity(0.45) : TVTheme.separator, lineWidth: 1)
                    )
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(TVTileStyle(scalesOnFocus: false))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .modifier(TVOptionalAccessibilityID(identifier: identifier))
    }
}

private struct TVOptionalAccessibilityID: ViewModifier {
    let identifier: String?
    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

/// Uniform-width selectable option card for tvOS settings grids.
struct TVOptionCard: View {
    let title: String
    var subtitle: String? = nil
    var symbol: String? = nil
    let selected: Bool
    var identifier: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(selected ? TVTheme.accent : TVTheme.note)
                        .frame(width: 28)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(TVType.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(TVType.caption)
                            .foregroundStyle(TVTheme.note)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(selected ? TVTheme.accent : TVTheme.note.opacity(0.45))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        }
        .buttonStyle(TVTileStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .modifier(TVOptionalAccessibilityID(identifier: identifier))
    }
}

/// Miniature visual preview swatch for each tvOS App theme card.
struct TVThemePreviewSwatch: View {
    let theme: TVLaunchpadTheme

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(backgroundColor)
            .overlay {
                previewLayout
                    .padding(10)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            )
            .frame(width: 96, height: 60)
    }

    private var backgroundColor: Color {
        switch theme {
        case .cleanGrid:
            return Color(red: 0.14, green: 0.15, blue: 0.17)
        case .commandCenter:
            return Color(red: 0.08, green: 0.10, blue: 0.13)
        case .glassDeck:
            return Color(red: 0.15, green: 0.12, blue: 0.22)
        }
    }

    @ViewBuilder
    private var previewLayout: some View {
        switch theme {
        case .cleanGrid:
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)], spacing: 5) {
                ForEach(0..<4, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(index == 0 ? TVTheme.accent.opacity(0.85) : Color.white.opacity(0.20))
                        .frame(height: 16)
                }
            }
        case .commandCenter:
            VStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(index == 0 ? TVTheme.accent : Color.white.opacity(0.45))
                            .frame(width: 6, height: 9)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white.opacity(index == 0 ? 0.35 : 0.18))
                            .frame(height: 9)
                    }
                }
            }
        case .glassDeck:
            ZStack {
                Circle()
                    .fill(TVTheme.accent.opacity(0.45))
                    .frame(width: 34, height: 34)
                    .offset(x: -18, y: -10)
                    .blur(radius: 6)
                Circle()
                    .fill(Color.cyan.opacity(0.40))
                    .frame(width: 30, height: 30)
                    .offset(x: 18, y: 12)
                    .blur(radius: 6)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white.opacity(0.24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.38), lineWidth: 1)
                    )
                    .frame(height: 28)
            }
        }
    }
}

struct TVSpotlightPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(TVType.body.weight(.semibold))
            .frame(minHeight: 56)
            .padding(.horizontal, 28)
            .foregroundStyle(
                enabled
                    ? (focused ? Color(red: 0.08, green: 0.08, blue: 0.10) : .white)
                    : Color.secondary
            )
            .background(
                enabled
                    ? (focused ? Color.white : TVTheme.accent.opacity(0.90))
                    : Color.gray.opacity(0.25),
                in: Capsule()
            )
            .overlay(
                Capsule().stroke(.white.opacity(focused ? 0.95 : 0.24), lineWidth: focused ? 3 : 1)
            )
            .scaleEffect(focused && !reduceMotion ? 1.05 : 1)
            .shadow(color: .black.opacity(focused ? 0.36 : 0.18), radius: 14, y: 6)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
    }
}

struct TVSpotlightCircleButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(TVType.body.weight(.semibold))
            .frame(width: 56, height: 56)
            .foregroundStyle(focused ? Color(red: 0.08, green: 0.08, blue: 0.10) : .white)
            .background(focused ? Color.white : Color.white.opacity(0.16), in: Circle())
            .overlay(
                Circle().stroke(.white.opacity(focused ? 0.95 : 0.26), lineWidth: focused ? 3 : 1)
            )
            .scaleEffect(focused && !reduceMotion ? 1.07 : 1)
            .shadow(color: .black.opacity(focused ? 0.32 : 0.14), radius: 10, y: 4)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
    }
}

struct TVHeroSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(TVType.body.weight(.semibold))
            .frame(minHeight: 56)
            .padding(.horizontal, 24)
            .foregroundStyle(
                enabled
                    ? (focused ? Color(red: 0.08, green: 0.08, blue: 0.10) : Color(red: 0.96, green: 0.96, blue: 0.95))
                    : Color.secondary
            )
            .background(
                enabled
                    ? (focused ? TVTheme.accent : Color.white.opacity(0.14))
                    : Color.gray.opacity(0.25),
                in: Capsule()
            )
            .overlay(
                Capsule().stroke(focused ? .white : .white.opacity(0.24), lineWidth: focused ? 3 : 1)
            )
            .scaleEffect(focused && !reduceMotion ? 1.05 : 1)
            .shadow(color: .black.opacity(focused ? 0.32 : 0.12), radius: 12, y: 6)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
    }
}

extension Text {
    func tvPageTitle() -> some View {
        font(TVType.title).foregroundStyle(.primary).accessibilityAddTraits(.isHeader)
    }
}

struct TVPageHeading: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: TVLayout.labelGap) {
            if !title.isEmpty { Text(title).tvPageTitle() }
            if !subtitle.isEmpty {
                Text(subtitle).font(TVType.caption).foregroundStyle(TVTheme.note)
            }
        }
    }
}

struct TVFeatureTile: View {
    @Environment(\.tvCompactInformation) private var compact
    @Environment(\.tvStackedRootRow) private var stackedRootRow
    let title: String
    let subtitle: String
    let symbol: String
    var compactHeight = false

    private var minimumHeight: CGFloat {
        if compactHeight { return TVLayout.shortcutHeight }
        return compact ? TVLayout.informationRowHeight : TVLayout.cardHeight
    }

    var body: some View {
        if stackedRootRow {
            HStack(spacing: 20) {
                Image(systemName: symbol).frame(width: 36)
                Text(title).font(TVType.rowTitle).frame(width: 300, alignment: .leading)
                Text(subtitle).font(TVType.caption).foregroundStyle(TVTheme.note).lineLimit(2)
                Spacer(minLength: TVLayout.labelGap)
                Image(systemName: "chevron.right").font(TVType.micro).accessibilityHidden(true)
            }
            .padding(.horizontal, TVLayout.rowInset).padding(.vertical, 12)
            .frame(minHeight: TVLayout.stackedRowHeight)
        } else {
            HStack(spacing: TVLayout.gap) {
                TVIconBadge(symbol: symbol)
                if compact {
                    Text(title).font(TVType.rowTitle)
                        .frame(width: 320, alignment: .leading).lineLimit(2)
                    Text(subtitle).font(TVType.caption).foregroundStyle(TVTheme.note).lineLimit(2)
                } else {
                    VStack(alignment: .leading, spacing: TVLayout.labelGap) {
                        Text(title).font(TVType.rowTitle).lineLimit(2)
                        Text(subtitle).font(TVType.caption).foregroundStyle(TVTheme.note).lineLimit(2)
                    }
                }
                Spacer(minLength: TVLayout.labelGap)
                Image(systemName: "chevron.right").font(TVType.micro).foregroundStyle(TVTheme.note).accessibilityHidden(true)
            }
            .padding(.horizontal, TVLayout.cardInset)
            .padding(.vertical, compactHeight ? TVLayout.shortcutVerticalInset : TVLayout.cardVerticalInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: minimumHeight)
        }
    }
}

struct TVIconBadge: View {
    let symbol: String
    var emphasized: Bool = false
    var body: some View {
        Image(systemName: symbol).font(.system(size: 32, weight: .medium))
            .foregroundStyle(emphasized ? TVTheme.accent : TVTheme.accent.opacity(0.85))
            .frame(width: 72, height: 72)
            .background(TVTheme.accent.opacity(emphasized ? 0.18 : 0.11), in: RoundedRectangle(cornerRadius: TVLayout.radius))
    }
}

struct TVLoginView: View {
    @EnvironmentObject private var state: TVAppState
    @State private var server = ""
    @State private var user = ""
    @State private var password = ""
    @State private var connectionKind = "DSM"
    @State private var otp = ""
    @State private var showsOTP = false
    private let allowsDismiss: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var loading = false
    @State private var error: String?
    @State private var quickCode: String?
    @State private var loginTask: Task<Void, Never>?
    @FocusState private var field: Field?
    private enum Field: Hashable { case server, user, password, otpToggle, otp }
    init(initialKind: String = "DSM", initialServer: URL? = nil, initialUser: String = "", allowsDismiss: Bool = false) {
        self.allowsDismiss = allowsDismiss
        _connectionKind = State(initialValue: initialKind)
        _server = State(initialValue: initialServer?.absoluteString ?? "")
        _user = State(initialValue: initialUser)
    }
    private var firstField: Field { server.isEmpty || user.isEmpty ? .server : .password }
    private var disabledReason: String? {
        if loading { return "正在连接服务器…" }
        if server.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "请输入服务器地址。" }
        if user.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "请输入用户名。" }
        if password.isEmpty { return "请输入密码。" }
        return nil
    }

    var body: some View {
        HStack(alignment: .center, spacing: TVLayout.loginColumnGap) {
            VStack(alignment: .leading, spacing: 28) {
                Label("Nastart", systemImage: "play.rectangle.fill").font(TVType.title).foregroundStyle(TVTheme.accent)
                Text("你的 NAS，\n在大屏上。").font(TVType.title)
                Text("设备文件 · 影音媒体库 · 设备概览").foregroundStyle(.secondary)
                Text("连接后可随时添加其他服务器。") .font(TVType.caption).foregroundStyle(.secondary)
                if let code = quickCode {
                    Text(code).font(TVType.hero.monospacedDigit()).accessibilityIdentifier("tv.jf.quick.code")
                    Text("在已登录的 Jellyfin 客户端或网页中，打开“快速连接”并输入此码。")
                        .font(TVType.caption).foregroundStyle(TVTheme.note)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }.frame(width: TVLayout.loginInfoWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: TVLayout.labelGap) {
            Text("连接服务器").font(TVType.section)
            TVFocusSegmentedBar(items: [
                .init(value: "DSM", title: "Synology DSM", identifier: "tv.connection.kind.dsm"),
                .init(value: "Jellyfin", title: "Jellyfin", identifier: "tv.connection.kind.jellyfin")
            ], selection: $connectionKind)
            .disabled(loading)
            .accessibilityElement(children: .contain).accessibilityIdentifier("tv.connection.kind")
            Text("选中输入框后，可用 iPhone 键盘输入")
                .font(TVType.caption).foregroundStyle(TVTheme.note)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            TextField("服务器地址", text: $server).textInputAutocapitalization(.never).autocorrectionDisabled()
                .textContentType(.URL).keyboardType(.URL).submitLabel(.next)
                .focused($field, equals: .server).onSubmit { field = .user }
                .disabled(loading).frame(minHeight: TVLayout.loginFieldHeight).accessibilityIdentifier("tv.server")
            TextField("用户名", text: $user).textInputAutocapitalization(.never).autocorrectionDisabled()
                .textContentType(.username).submitLabel(.next)
                .focused($field, equals: .user).onSubmit { field = .password }
                .disabled(loading).frame(minHeight: TVLayout.loginFieldHeight).accessibilityIdentifier("tv.username")
            SecureField("密码", text: $password).textContentType(.password)
                .focused($field, equals: .password).disabled(loading)
                .frame(minHeight: TVLayout.loginFieldHeight).accessibilityIdentifier("tv.password")
            if connectionKind == "DSM" {
                HStack(spacing: TVLayout.gap) {
                    TVFormActionButton(title: showsOTP ? "收起验证码" : "使用两步验证码", systemImage: "number") {
                        showsOTP.toggle()
                        if showsOTP { field = .otp } else { otp = ""; field = .otpToggle }
                    }.focused($field, equals: .otpToggle).disabled(loading)
                        .accessibilityIdentifier("tv.otp.toggle")
                    if showsOTP {
                        TextField("验证码", text: $otp).textContentType(.oneTimeCode).keyboardType(.numberPad)
                            .focused($field, equals: .otp).disabled(loading)
                            .frame(minHeight: TVLayout.loginFieldHeight).accessibilityIdentifier("tv.otp")
                    }
                }.frame(minHeight: TVLayout.loginFieldHeight)
            }
            Group {
                if let message = error ?? disabledReason {
                    Text(message).foregroundStyle(error == nil ? TVTheme.note : TVTheme.warningInk)
                        .lineLimit(2).accessibilityIdentifier("tv.login.feedback")
                } else { Color.clear.accessibilityHidden(true) }
            }
            .font(TVType.caption)
            .frame(height: TVLayout.loginFeedbackHeight, alignment: .leading)
            TVFormActionButton(title: loading ? "正在连接…" : "登录", fullWidth: true, prominent: true) {
                loading = true; error = nil
                loginTask = Task {
                    defer { loading = false }
                    do {
                        if connectionKind == "DSM" {
                            let url = try TVDSMClient.serverURL(server)
                            let account = try await TVDSMClient(server: url).login(user: user, password: password, otp: otp)
                            guard !Task.isCancelled else { await TVDSMClient(account: account).logout(); return }
                            do { try state.signInNAS(account) }
                            catch { await TVDSMClient(account: account).logout(); throw error }
                        } else {
                            let url = try TVJellyfinClient.serverURL(server)
                            let account = try await TVJellyfinClient(server: url, deviceID: state.deviceID)
                                .login(user: user, password: password)
                            _ = try await TVJellyfinClient(account: account, deviceID: state.deviceID).libraries()
                            try Task.checkCancellation()
                            try state.signIn(account, password: password)
                        }
                        password = ""
                        otp = ""
                        dismiss()
                    } catch {
                        guard !Task.isCancelled else { return }
                        if case .api(let code) = error as? TVDSMError, code == 403 || code == 404 {
                            showsOTP = true
                            DispatchQueue.main.async { field = .otp }
                        }
                        self.error = (error as? TVDSMError)?.localizedDescription
                            ?? (error as? TVClientError)?.localizedDescription ?? "连接失败，请检查地址和网络。"
                    }
                }
            }
            .accessibilityIdentifier("tv.login")
            .disabled(disabledReason != nil)
            .onChange(of: connectionKind) { _ in
                loginTask?.cancel(); loading = false; quickCode = nil; error = nil; otp = ""; showsOTP = false
            }
            if connectionKind == "Jellyfin" {
                Button(quickCode == nil ? "通过已登录设备授权" : "取消授权") {
                    if quickCode != nil { loginTask?.cancel(); quickCode = nil; loading = false; return }
                    loading = true; error = nil
                    loginTask = Task {
                        defer { loading = false; quickCode = nil }
                        do {
                            let url = try TVJellyfinClient.serverURL(server)
                            let client = TVJellyfinClient(server: url, deviceID: state.deviceID)
                            let pending = try await client.initiateQuickConnect()
                            try Task.checkCancellation(); quickCode = pending.Code
                            for _ in 0..<90 {
                                try await Task.sleep(nanoseconds: 2_000_000_000)
                                if let account = try await client.completeQuickConnect(pending.Secret) {
                                    _ = try await TVJellyfinClient(account: account, deviceID: state.deviceID).libraries()
                                    try Task.checkCancellation(); try state.signIn(account)
                                    password = ""; dismiss(); return
                                }
                            }
                            self.error = "授权等待已超时，请重新生成连接码。"
                        } catch {
                            guard !Task.isCancelled else { return }
                            self.error = "快速连接不可用或已过期，可改用账号密码登录。"
                        }
                    }
                }.disabled(server.isEmpty || (loading && quickCode == nil)).accessibilityIdentifier("tv.jf.quick.connect")
            }
        }
        .tvMediaGroup(card: true, inset: TVLayout.cardInset).frame(width: TVLayout.loginFormWidth)
        }
        .font(TVType.body).padding(.horizontal, TVLayout.pageSide).frame(maxWidth: .infinity, maxHeight: .infinity)
        .tvPageTheme(continuousCanvas: true)
        .defaultFocus($field, firstField, priority: .userInitiated)
        .onAppear { field = firstField }
        .tvNavigationBack(enabled: allowsDismiss || state.nasAccount != nil || state.account != nil)
        .onDisappear { loginTask?.cancel(); quickCode = nil; password = ""; otp = "" }
    }
}

struct TVLibraryView: View {
    @EnvironmentObject private var state: TVAppState
    @Environment(\.dismiss) private var dismiss
    let client: TVJellyfinClient
    var canGoBack = false
    var reconnect: (() -> Void)? = nil
    var reconnectDismissal: Int = 0
    @FocusState private var focusedRetry: Bool
    @State private var libraries: [TVMediaItem] = []
    @State private var loading = true
    @State private var error: String?
    @State private var authorizationRejected = false
    @State private var reload = UUID()
    @State private var resuming: [TVMediaItem] = []
    @State private var recent: [TVMediaItem] = []
    @State private var resumeLoading = true
    @State private var recentLoading = true
    @State private var resumeError = false
    @State private var recentError = false
    var body: some View {
        Group {
            ScrollView {
                VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                    HStack(alignment: .bottom, spacing: TVLayout.actionGap) {
                        TVPageHeading(title: "影音媒体库", subtitle: "Jellyfin · 电影、剧集与音乐")
                        Spacer()
                        MediaLibraryToolbar {
                            if canGoBack {
                                TVHeaderActionButton(title: "返回", systemImage: "chevron.left") { dismiss() }
                            }
                            NavigationLink { TVMediaGrid(client: client, title: "搜索", parent: nil, searchMode: true) } label: {
                                Label("搜索媒体", systemImage: "magnifyingglass")
                            }
                            .buttonStyle(MediaTVToolbarStyle(accent: TVTheme.accent))
                            MediaLibraryMenu {
                                Button("刷新", systemImage: "arrow.clockwise") { reload = UUID() }
                                    .disabled(loading).accessibilityIdentifier("tv.media.refresh")
                            }
                            .buttonStyle(MediaTVToolbarStyle(accent: TVTheme.accent))
                            .accessibilityIdentifier("tv.media.more")
                        }
                    }.focusSection()
                    if loading { ProgressView("正在加载媒体库") }
                    if let error {
                        MediaLibraryLoadFailure(hasContent: !libraries.isEmpty || !resuming.isEmpty || !recent.isEmpty,
                            title: Text("媒体库读取未完成"), message: Text(error),
                            accent: TVTheme.accent, messageIdentifier: "tv.media.home.error") {
                            homeRetryAction
                        }
                    }
                    if !spotlightItems.isEmpty {
                        TVJellyfinSpotlightCarousel(client: client, items: spotlightItems)
                    }
                    if !libraries.isEmpty {
                        TVFeatureSection(title: "我的媒体库") {
                            TVFixedFeatureGrid(columns: TVLayout.featureColumns) {
                                ForEach(libraries) { library in
                                    NavigationLink {
                                        TVMediaGrid(client: client, title: library.Name, parent: library.Id)
                                    } label: {
                                        ZStack(alignment: .bottomLeading) {
                                            TVLibraryArtwork(library: library, client: client)
                                            LinearGradient(
                                                colors: [.clear, .black.opacity(0.64), .black.opacity(0.94)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                            VStack(alignment: .leading, spacing: TVLayout.labelGap) {
                                                Text(library.Name).font(TVType.rowTitle).lineLimit(2)
                                                Label("浏览媒体库", systemImage: "arrow.right").font(TVType.caption)
                                            }
                                            .foregroundStyle(.white)
                                            .padding(TVLayout.cardInset)
                                        }
                                        .frame(height: TVLayout.cardHeight)
                                        .clipShape(RoundedRectangle(cornerRadius: TVLayout.radius))
                                    }
                                }
                            }
                        }
                    }
                    if resumeLoading { ProgressView("正在读取观看进度").font(TVType.caption) }
                    if !resuming.isEmpty { TVMediaShelf(title: "继续观看", items: resuming, client: client, progress: true) }
                    if resumeError {
                        MediaLibraryNotice(title: Text("继续观看"), message: Text("观看进度读取失败"),
                            accent: TVTheme.accent, messageIdentifier: "tv.media.home.resume.error") {
                            homeRetryAction
                        }
                    }
                    if recentLoading { ProgressView("正在读取最近添加").font(TVType.caption) }
                    if !recent.isEmpty { TVMediaShelf(title: "最近添加", items: recent, client: client) }
                    if recentError {
                        MediaLibraryNotice(title: Text("最近添加"), message: Text("最近添加读取失败"),
                            accent: TVTheme.accent, messageIdentifier: "tv.media.home.recent.error") {
                            homeRetryAction
                        }
                    }
                    if !loading && libraries.isEmpty && error == nil {
                        MediaLibraryEmptyState(systemImage: "rectangle.stack", title: Text("暂无可见媒体库"),
                            detail: Text("当前账号没有可见媒体库。"), accent: TVTheme.accent)
                    }
                }.tvPageInsets()
            }
            .tvPageTheme(continuousCanvas: true)
            .onChange(of: reconnectDismissal) { _ in if authorizationRejected { focusedRetry = true } }
            .task(id: reload) {
                loading = true; error = nil; authorizationRejected = false
                defer { loading = false }
                do { let result = try await client.libraries(); try Task.checkCancellation(); libraries = result }
                catch TVClientError.http(let status) where status == 401 || status == 403 {
                    if status == 401, !Task.isCancelled, await state.renewJellyfinSession(rejected: client) { return }
                    guard !Task.isCancelled else { return }
                    await client.diagnoseLibraryAuthorization()
                    guard !Task.isCancelled else { return }
                    authorizationRejected = true
                    error = TVClientError.http(status).localizedDescription
                }
                catch { if !Task.isCancelled { self.error = (error as? TVClientError)?.localizedDescription ?? "媒体库加载失败。" } }
            }
            .task(id: reload) {
                resumeLoading = true; resumeError = false
                defer { resumeLoading = false }
                do { let rows = try await client.homeItems(resuming: true); try Task.checkCancellation(); resuming = rows }
                catch TVClientError.http(401) {
                    if !Task.isCancelled, await state.renewJellyfinSession(rejected: client) { return }
                    if !Task.isCancelled { resumeError = true }
                }
                catch { if !Task.isCancelled { resumeError = true } }
            }
            .task(id: reload) {
                recentLoading = true; recentError = false
                defer { recentLoading = false }
                do { let rows = try await client.homeItems(resuming: false); try Task.checkCancellation(); recent = rows }
                catch TVClientError.http(401) {
                    if !Task.isCancelled, await state.renewJellyfinSession(rejected: client) { return }
                    if !Task.isCancelled { recentError = true }
                }
                catch { if !Task.isCancelled { recentError = true } }
            }
        }
    }
    private var spotlightItems: [TVMediaItem] {
        var seen = Set<String>()
        var merged: [TVMediaItem] = []
        for item in resuming + recent {
            guard !item.isFolder, seen.insert(item.Id).inserted else { continue }
            merged.append(item)
            if merged.count == 5 { break }
        }
        return merged
    }
    private var homeRetryAction: some View {
        Button {
            if authorizationRejected, let reconnect { reconnect() }
            else { reload = UUID() }
        } label: {
            Label { Text(authorizationRejected && reconnect != nil ? "重新登录" : "重试").foregroundStyle(Color.primary) } icon: {
                Image(systemName: "arrow.clockwise").foregroundStyle(TVTheme.accent)
            }.padding(.horizontal, 18).padding(.vertical, 12)
        }.buttonStyle(TVTileStyle())
            .focused($focusedRetry)
            .accessibilityIdentifier(authorizationRejected && reconnect != nil ? "tv.media.reauthenticate" : "tv.media.retry")
    }
}

struct TVMediaGrid: View {
    @AppStorage(MediaPosterGridLayout.televisionDensityPreference) private var posterDensity = MediaPosterGridLayout.defaultTelevisionDensity
    @Environment(\.dynamicTypeSize) private var typeSize
    let client: TVJellyfinClient
    let title: String
    let parent: String?
    var searchMode = false
    @State private var search = ""
    @State private var submittedSearch = ""
    @State private var favoritesOnly = false
    @State private var items: [TVMediaItem] = []
    @State private var loading = true
    @State private var loadingMore = false
    @State private var pageTask: Task<Void, Never>?
    @State private var hasMore = false
    @State private var nextOffset = 0
    @State private var loadedGeneration: UUID?
    @State private var error: String?
    @State private var reload = UUID()
    @FocusState private var focusedItemID: String?
    @State private var requestedItemID: String?
    @State private var columnCount = MediaPosterGridLayout.defaultTelevisionDensity
    var body: some View {
        GeometryReader { geometry in
        let layout = MediaPosterGridLayout.television(viewportWidth: geometry.size.width, density: posterDensity, accessibility: typeSize.isAccessibilitySize)
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 35) {
                HStack {
                    TVPageHeading(title: title, subtitle: searchMode ? "查找电影、剧集与音乐" : "选择喜欢的内容，开始播放")
                    Spacer(minLength: 20)
                    MediaLibraryToolbar {
                        if !searchMode {
                            Button {
                                favoritesOnly.toggle()
                                reload = UUID()
                            } label: {
                                Label(favoritesOnly ? "仅看收藏" : "全部内容", systemImage: favoritesOnly ? "heart.fill" : "heart")
                            }
                            .buttonStyle(MediaTVToolbarStyle(accent: TVTheme.accent))
                            .accessibilityIdentifier("tv.media.favorites")
                        }
                        MediaLibraryMenu {
                            Button("刷新", systemImage: "arrow.clockwise") { reload = UUID() }
                                .disabled(loading || loadingMore).accessibilityIdentifier("tv.media.refresh")
                        }.buttonStyle(MediaTVToolbarStyle(accent: TVTheme.accent)).accessibilityIdentifier("tv.media.more")
                    }
                }.focusSection()
                if searchMode {
                    MediaLibraryToolbar {
                        TextField("影片、剧集或音乐名称", text: $search)
                            .onSubmit { submittedSearch = search; reload = UUID() }.accessibilityIdentifier("tv.media.search")
                        Button("搜索") { submittedSearch = search; reload = UUID() }.disabled(search.isEmpty)
                    }.focusSection()
                }
                if loading { ProgressView("正在加载") }
                if let error, items.isEmpty {
                    MediaLibraryEmptyState(systemImage: "exclamationmark.triangle",
                        title: Text(searchMode ? "暂时无法完成搜索" : "暂时无法读取媒体库"),
                        detail: Text(error), accent: TVTheme.accent) {
                        Button { reload = UUID() } label: {
                            Label { Text("重试").foregroundStyle(Color.primary) } icon: {
                                Image(systemName: "arrow.clockwise").foregroundStyle(TVTheme.accent)
                            }.padding(.horizontal, 18).padding(.vertical, 12)
                        }.buttonStyle(TVTileStyle()).accessibilityIdentifier("tv.media.retry")
                    }
                }
                MediaPosterGrid(layout: layout) {
                    ForEach(Array(items.enumerated()), id: \.element.Id) { index, item in
                        NavigationLink {
                            if item.isFolder { TVMediaGrid(client: client, title: item.Name, parent: item.Id) }
                            else { TVDetailView(client: client, initialItem: item) }
                        } label: { TVMediaCard(item: item, client: client).frame(width: max(1, layout.itemWidth - 20), alignment: .topLeading) }
                        .buttonStyle(TVPosterStyle())
                        .id(item.Id)
                        .accessibilityIdentifier("tv.media.item." + item.Id)
                        .focused($focusedItemID, equals: item.Id)
                        .onMoveCommand { direction in move(from: index, direction: direction, proxy: proxy) }
                        .onAppear {
                            if requestedItemID == item.Id { focusedItemID = item.Id; requestedItemID = nil }
                            if index >= items.count - 12 { loadNextPage() }
                        }
                    }
                }
                if loadingMore { ProgressView("正在接续海报").font(TVType.caption) }
                if let error, !items.isEmpty {
                    MediaLibraryNotice(title: Text("后续内容暂未加载"), message: Text(error),
                        detail: Text("已显示的海报仍可浏览。重新加载会从头刷新列表。"),
                        accent: TVTheme.accent, messageIdentifier: "tv.media.error.retained.message") {
                        Button { reload = UUID() } label: {
                            Label { Text("重新加载").foregroundStyle(Color.primary) } icon: {
                                Image(systemName: "arrow.clockwise").foregroundStyle(TVTheme.accent)
                            }.padding(.horizontal, 18).padding(.vertical, 12)
                        }.buttonStyle(TVTileStyle()).accessibilityIdentifier("tv.media.reload.afterFailure")
                    }
                }
                if !loading && items.isEmpty && error == nil {
                    MediaLibraryEmptyState(systemImage: searchMode ? "magnifyingglass" : "film.stack",
                        title: Text(searchMode && submittedSearch.isEmpty ? "开始搜索"
                            : searchMode ? "没有找到影片" : "媒体库暂无作品"),
                        detail: Text(searchMode && submittedSearch.isEmpty ? "输入片名开始搜索。"
                            : searchMode ? "可尝试其他关键词，或返回媒体库浏览。" : "当前媒体库没有可展示的内容。"),
                        accent: TVTheme.accent)
                }
            }.frame(width: layout.contentWidth, alignment: .leading).padding(.vertical, 70).frame(maxWidth: .infinity)
        }
        .tvPageTheme(continuousCanvas: true).tvNavigationBack()
        .task(id: reload) {
            guard loadedGeneration != reload else { return }
            pageTask?.cancel(); pageTask = nil; loadingMore = false
            items = []; nextOffset = 0
            error = nil; loading = true; hasMore = false
            defer { loading = false }
            guard !searchMode || !submittedSearch.isEmpty else { return }
            do {
                let page = try await client.items(parent: parent, search: submittedSearch, favoritesOnly: favoritesOnly)
                try Task.checkCancellation()
                items = page; nextOffset = page.count; hasMore = page.count == 60; loadedGeneration = reload
            } catch { if !Task.isCancelled { self.error = (error as? TVClientError)?.localizedDescription ?? "加载失败，请检查网络。" } }
        }
        .onDisappear { pageTask?.cancel(); pageTask = nil; loadingMore = false; requestedItemID = nil }
        .onAppear { columnCount = layout.columns }
        .onChange(of: layout.columns) { columnCount = $0 }
        }
        }
    }
    private func move(from index: Int, direction: MoveCommandDirection, proxy: ScrollViewProxy) {
        let logical: TVMediaGridNavigation.Direction
        switch direction {
        case .left: logical = .left
        case .right: logical = .right
        case .up: logical = .up
        case .down: logical = .down
        default: return
        }
        guard let target = TVMediaGridNavigation.target(from: index, count: items.count,
            columns: columnCount, direction: logical) else { return }
        let id = items[target].Id
        requestedItemID = id
        // A nil anchor moves only enough to reveal an offscreen target.
        // Never centre each new row: already visible rows must remain stationary.
        proxy.scrollTo(id)
        DispatchQueue.main.async {
            guard requestedItemID == id else { return }
            focusedItemID = id
        }
    }
    private func loadNextPage() {
        guard hasMore, !loading, !loadingMore, error == nil else { return }
        loadingMore = true
        let generation = reload, query = submittedSearch, onlyFavorites = favoritesOnly, offset = nextOffset
        pageTask = Task {
            defer { if reload == generation { loadingMore = false } }
            do {
                let page = try await client.items(parent: parent, search: query, favoritesOnly: onlyFavorites, start: offset)
                try Task.checkCancellation()
                guard reload == generation else { return }
                let ids = Set(items.map(\.Id))
                let added = page.filter { !ids.contains($0.Id) }
                items += added; nextOffset += page.count
                hasMore = page.count == 60 && !added.isEmpty
            } catch { if !Task.isCancelled && reload == generation { self.error = "后续海报读取失败，请重试。" } }
        }
    }
}

private struct TVJellyfinSpotlightCarousel: View {
    let client: TVJellyfinClient
    let items: [TVMediaItem]
    @AppStorage("appearance.livePosterPreview") private var livePosterPreview = true
    @AppStorage("appearance.liveClipPreviewOnWiFi") private var liveClipPreviewOnWiFi = true
    @ObservedObject private var networkPolicy = MediaLiveNetworkPolicy.shared
    @State private var selection = 0
    @State private var previewSource: MediaLivePreviewSource?
    @State private var isPlayingLiveTrailer = false
    @FocusState private var isSpotlightFocused: Bool

    private var activeItem: TVMediaItem {
        let index = max(0, min(selection, items.count - 1))
        return items[index]
    }

    var body: some View {
        let item = activeItem
        ZStack(alignment: .leading) {
            MediaMotionBackdrop {
                TVBackdrop(item: item, client: client, width: 2400, cyclesBackdrops: true)
                    .id(item.Id)
                    .transition(.opacity)
            }
            MediaLiveTrailerOverlay(
                source: previewSource,
                paused: false,
                isMuted: .constant(true),
                isPlayingLive: $isPlayingLiveTrailer
            )
            LinearGradient(
                colors: [.black.opacity(0.18), .black.opacity(0.56), .black.opacity(0.90)],
                startPoint: .top,
                endPoint: .bottom
            )
            LinearGradient(
                colors: [.black.opacity(0.86), .black.opacity(0.54), .black.opacity(0.20)],
                startPoint: .leading,
                endPoint: .trailing
            )

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Text(item.resumeSeconds > 0 ? "继续观看" : "精选推荐")
                        .font(TVType.micro.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(TVTheme.accent.opacity(0.90), in: Capsule())
                    if isPlayingLiveTrailer {
                        HStack(spacing: 6) {
                            Circle().fill(Color.orange).frame(width: 7, height: 7)
                            Text(previewSource?.kind == .highlightClip ? "实况片花" : "实况预告")
                        }
                        .font(TVType.micro.weight(.medium))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.45), in: Capsule())
                    }
                }

                Text(item.Name)
                    .font(TVType.hero)
                    .foregroundStyle(.white)
                    .lineLimit(2)

                MediaDetailFacts(.init(
                    rating: item.CommunityRating,
                    officialRating: item.OfficialRating,
                    duration: item.duration,
                    video: item.videoDescription,
                    audio: item.audioDescription,
                    date: item.ProductionYear.map(String.init),
                    genres: Array((item.Genres ?? []).prefix(3))
                ))
                .foregroundStyle(.white.opacity(0.86))

                if let overview = MediaDetailSummary.normalized(item.Overview) {
                    Text(overview)
                        .font(TVType.body)
                        .foregroundStyle(Color(white: 0.90))
                        .lineLimit(2)
                        .lineSpacing(4)
                        .frame(maxWidth: 920, alignment: .leading)
                }

                HStack(spacing: 16) {
                    NavigationLink {
                        TVDetailView(client: client, initialItem: item)
                    } label: {
                        Label(
                            item.resumeSeconds > 0 ? "继续观看" : "立即查看",
                            systemImage: item.resumeSeconds > 0 ? "play.fill" : "chevron.forward.circle"
                        )
                    }
                    .buttonStyle(TVSpotlightPrimaryButtonStyle())
                    .focused($isSpotlightFocused)
                    .accessibilityIdentifier("tv.media.spotlight.open")

                    if items.count > 1 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.45)) {
                                selection = (selection + 1) % items.count
                            }
                        } label: {
                            Image(systemName: "chevron.forward")
                        }
                        .buttonStyle(TVSpotlightCircleButtonStyle())
                        .focused($isSpotlightFocused)
                        .accessibilityLabel("下一部（\(selection + 1)/\(items.count)）")
                        .accessibilityIdentifier("tv.media.spotlight.next")
                    }
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 52)
            .padding(.vertical, 40)
        }
        .frame(height: 450)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            if items.count > 1 {
                HStack(spacing: 8) {
                    ForEach(items.indices, id: \.self) { index in
                        Capsule()
                            .fill(.white.opacity(index == selection ? 0.95 : 0.38))
                            .frame(width: index == selection ? 22 : 8, height: 8)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.black.opacity(0.36), in: Capsule())
                .padding(22)
                .allowsHitTesting(false)
            }
        }
        .focusSection()
        .task(id: "\(item.Id)-\(livePosterPreview)-\(liveClipPreviewOnWiFi)-\(networkPolicy.allowsClipPreview)") {
            previewSource = nil
            isPlayingLiveTrailer = false
            guard livePosterPreview else { return }
            let allowClip = liveClipPreviewOnWiFi && networkPolicy.allowsClipPreview
            previewSource = await client.livePreviewSource(for: item, allowClip: allowClip)
        }
        .task(id: "\(items.map(\.Id).joined())-\(isSpotlightFocused)") {
            guard items.count > 1, !isSpotlightFocused else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled, !isSpotlightFocused else { return }
                withAnimation(.easeInOut(duration: 0.5)) {
                    selection = (selection + 1) % items.count
                }
            }
        }
    }
}

private struct TVLibraryArtwork: View {
    let library: TVMediaItem
    let client: TVJellyfinClient
    @State private var artwork: TVMediaItem?
    var body: some View {
        MediaMotionBackdrop(subtle: true) {
            AsyncImage(url: artwork.map { client.backdropURL($0.Id, width: 1600) } ?? client.imageURL(library.Id, width: 1600)) { image in
                image.resizable().scaledToFill()
            } placeholder: { TVTheme.surface }
        }
        .task(id: library.Id) { artwork = try? await client.libraryArtwork(library.Id) }
    }
}

/// Episode art always belongs to the episode; a series poster is not an episode still.
private struct TVEpisodeArtwork: View {
    let item: TVMediaItem
    let client: TVJellyfinClient
    var body: some View {
        AsyncImage(url: client.imageURL(item.Id)) { phase in
            if let image = phase.image { image.resizable().scaledToFill() }
            else {
                TVTheme.surface.overlay {
                    VStack(spacing: 10) {
                        Image(systemName: "play.rectangle").font(.system(size: 40))
                        Text(item.IndexNumber.map { "第\($0)集" } ?? item.Name).font(TVType.caption)
                    }.foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct TVBackdrop: View {
    let item: TVMediaItem
    let client: TVJellyfinClient
    var blursFallback = true
    var width = 1920
    var cyclesBackdrops = false
    @State private var backdropIndex = 0
    private var backdropCount: Int {
        min(4, max(1, item.BackdropImageTags?.count ?? 1))
    }
    var body: some View {
        GeometryReader { geometry in
            Group {
                if item.kind == "Episode" { TVEpisodeArtwork(item: item, client: client) }
                else {
                    let currentIndex = backdropIndex % backdropCount
                    AsyncImage(url: client.backdropURL(item.Id, index: currentIndex, width: width)) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() }
                        else {
                            AsyncImage(url: client.imageURL(item.posterID)) { image in image.resizable().scaledToFill() }
                                placeholder: { Color(white: 0.12) }.blur(radius: blursFallback ? 8 : 0)
                        }
                    }
                    .id("\(item.Id)-\(currentIndex)")
                    .transition(.opacity)
                }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
        .task(id: cyclesBackdrops ? "\(item.Id)-\(backdropCount)" : "") {
            backdropIndex = 0
            guard cyclesBackdrops, item.kind != "Episode", backdropCount > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 1.4)) {
                    backdropIndex = (backdropIndex + 1) % backdropCount
                }
            }
        }
    }
}

private struct TVMediaCard: View {
    let item: TVMediaItem
    let client: TVJellyfinClient
    private var episode: Bool { item.kind == "Episode" }
    var body: some View {
        MediaPosterCard(title: episode ? item.Name : item.posterTitle,
                        subtitle: episode ? item.IndexNumber.map { "第\($0)集" } ?? "剧集" : item.posterSubtitle,
                        aspect: episode ? 16.0 / 9.0 : 2.0 / 3.0, canvas: TVTheme.surface, accent: TVTheme.accent) {
            if episode { TVEpisodeArtwork(item: item, client: client) }
            else {
                AsyncImage(url: client.imageURL(item.posterID)) { image in image.resizable().scaledToFill() }
                    placeholder: { TVTheme.surface.overlay(Image(systemName: item.isFolder ? "folder" : "film").font(.system(size: 48)).foregroundStyle(.secondary)) }
            }
        }
    }
}

struct TVMediaShelf: View {
    let title: String
    let items: [TVMediaItem]
    let client: TVJellyfinClient
    var progress = false
    var detailFocus: FocusState<String?>.Binding? = nil
    var requestedDetailFocus: Binding<String?>? = nil
    var moveDetailFocus: ((String, MoveCommandDirection) -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(TVType.section)
            ScrollViewReader { horizontal in
            ScrollView(.horizontal) {
                if detailFocus != nil {
                    // Detail shelves are bounded (12 recommendations). Keep real
                    // focus targets mounted instead of lazy placeholder items.
                    HStack(alignment: .top, spacing: 28) { shelfItems }.padding(12)
                } else {
                    LazyHStack(alignment: .top, spacing: 28) { shelfItems }.padding(12)
                }
            }.tvUnclippedScroll()
                .onChange(of: requestedDetailFocus?.wrappedValue) { target in
                    guard let target, let item = items.first(where: { "tv.detail.similar." + $0.Id == target }), let detailFocus else { return }
                    // Use the ForEach identity so lazy, offscreen items can be realised.
                    horizontal.scrollTo(item.Id)
                    DispatchQueue.main.async {
                        guard requestedDetailFocus?.wrappedValue == target else { return }
                        detailFocus.wrappedValue = target
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).focusSection()
            .tvDetailDefaultFocus(detailFocus, items.first.map { "tv.detail.similar." + $0.Id })
    }
    private var shelfItems: some View {
                    ForEach(items) { item in
                        NavigationLink {
                            if item.isFolder { TVMediaGrid(client: client, title: item.Name, parent: item.Id) }
                            else { TVDetailView(client: client, initialItem: item) }
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                if progress {
                                    TVBackdrop(item: item, client: client, blursFallback: false).frame(height: 202).clipShape(RoundedRectangle(cornerRadius: 13))
                                    Text(item.Name).font(TVType.body.weight(.medium)).lineLimit(1)
                                } else { TVMediaCard(item: item, client: client) }
                                if progress, let duration = item.RunTimeTicks, duration > 0 {
                                    let ratio = min(1, max(0, item.resumeSeconds / (Double(duration) / 10_000_000)))
                                    GeometryReader { barGeo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color.primary.opacity(0.22))
                                            Capsule().fill(TVTheme.accent)
                                                .frame(width: max(6, barGeo.size.width * ratio))
                                        }
                                    }
                                    .frame(height: 6)
                                    Text("已观看 \(Int(item.resumeSeconds / 60)) 分钟")
                                        .font(TVType.caption)
                                        .foregroundStyle(.primary.opacity(0.76))
                                }
                            }.frame(width: progress ? 360 : 300)
                        }.buttonStyle(TVPosterStyle())
                            .modifier(TVDetailShelfFocus(focus: detailFocus, requested: requestedDetailFocus, id: "tv.detail.similar." + item.Id, move: moveDetailFocus))
                            .id(item.Id)
                    }
    }

}

private struct TVDetailShelfFocus: ViewModifier {
    let focus: FocusState<String?>.Binding?
    let requested: Binding<String?>?
    let id: String
    let move: ((String, MoveCommandDirection) -> Void)?
    @ViewBuilder func body(content: Content) -> some View {
        if let focus, let move {
            content.focused(focus, equals: id).accessibilityIdentifier(id)
                .tvDetailFocusFrame(id)
                .onMoveCommand { move(id, $0) }
                .onAppear {
                    guard requested?.wrappedValue == id else { return }
                    DispatchQueue.main.async {
                        guard requested?.wrappedValue == id else { return }
                        focus.wrappedValue = id
                    }
                }
        } else { content }
    }
}

struct TVPlaybackExitWindow {
    private var heldUntil: TimeInterval = 0

    mutating func returned(at now: TimeInterval) { heldUntil = now + 0.45 }
    func acceptsExit(at now: TimeInterval) -> Bool { now >= heldUntil }
}

struct TVDetailView: View {
    let client: TVJellyfinClient
    let initialItem: TVMediaItem
    @Environment(\.dismiss) private var dismiss
    @State private var detail: TVMediaItem?
    @State private var similar: [TVMediaItem] = []
    @State private var error: String?
    @State private var similarError = false
    @State private var detailRead = MediaReadState()
    @State private var expandedOverview = false
    @State private var overviewWidth: CGFloat = 0
    @State private var reload = UUID()
    @State private var seriesEpisodes: [TVMediaItem] = []
    @State private var playback: TVPlayIntent?
    @State private var playbackReturnFocus = "tv.play"
    @State private var playbackFocusRestoreID: UUID?
    @Namespace private var detailFocusScope
    @Environment(\.resetFocus) private var resetDetailFocus
    #if DEBUG
    var offlinePlaybackSource: TVPlaybackSourceAdapter? = nil
    #endif
    @State private var playbackExitWindow = TVPlaybackExitWindow()
    @State private var previewSource: MediaLivePreviewSource?
    @AppStorage("appearance.livePosterPreview") private var livePosterPreview = true
    @AppStorage("appearance.liveClipPreviewOnWiFi") private var liveClipPreviewOnWiFi = true
    @ObservedObject private var networkPolicy = MediaLiveNetworkPolicy.shared
    @State private var favoriteOverride: Bool?
    @State private var playedOverride: Bool?
    @State private var savingUserData = false
    @FocusState private var focusedDetail: String?
    @State private var requestedDetailFocus: String?
    @State private var lastActionFocus = "tv.play"
    @State private var lastPersonFocus: String?
    @State private var lastRelatedFocus: String?
    @State private var scrollHeroOnActionRequest = false
    private var people: [TVPerson] { Array((item.People ?? []).prefix(20)) }
    private var personFocusIDs: [String] { people.map { "tv.detail.person." + $0.id } }
    private var similarFocusIDs: [String] { similar.map { "tv.detail.similar." + $0.Id } }
    private var personEntryFocus: String? {
        if let focusedDetail, (similarFocusIDs.contains(focusedDetail) || focusedDetail == relatedRetryFocusID),
           let lastPersonFocus, personFocusIDs.contains(lastPersonFocus) { return lastPersonFocus }
        return personFocusIDs.first
    }
    private var isFavoriteState: Bool { favoriteOverride ?? item.isFavorite }
    private var isPlayedState: Bool { playedOverride ?? item.isPlayed }
    private var actionFocusIDs: [String] {
        ["tv.play"] + (item.resumeSeconds > 0 ? ["tv.play.restart"] : [])
            + ["tv.detail.favorite", "tv.detail.played"]
            + (foldsOverview ? ["tv.detail.overview"] : []) + (error == nil ? [] : ["tv.detail.retry"])
    }
    private var item: TVMediaItem { detail ?? initialItem }
    private var fileProperties: MediaDetailFileProperties {
        let source = item.MediaSources?.first
        return MediaDetailFileProperties(path: source?.Path, container: source?.Container,
            size: source?.Size, bitrate: source?.Bitrate)
    }
    private var fileFocusID: String? { fileProperties.hasValues ? "tv.detail.files" : nil }
    private var relatedRetryFocusID: String? { similarError ? "tv.detail.similar.retry" : nil }
    private var focusMap: MediaDetailFocusMap {
        .init(actions: actionFocusIDs, people: personFocusIDs, related: similarFocusIDs,
            relatedRetry: relatedRetryFocusID, files: fileFocusID)
    }

    private var foldsOverview: Bool {
        guard let text = MediaDetailSummary.normalized(item.Overview) else { return false }
        return TVOverviewLayout.shouldCollapse(text, width: overviewWidth)
    }
    var body: some View {
        let logoURL = client.logoURL(for: item)
        let playTitle = item.resumeSeconds > 0
            ? "从 \(Self.resumeClock(item.resumeSeconds)) 继续播放"
            : "立即播放"
        let heroPills = [item.OfficialRating, item.videoDescription, item.audioDescription]
            .compactMap { $0 }
            .filter { !$0.isEmpty }

        ScrollViewReader { vertical in
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                MediaCinemaDetailHero(
                    ambientColor: Color(red: 0.04, green: 0.05, blue: 0.07),
                    preview: previewSource,
                    previewPaused: playback != nil
                ) {
                    TVBackdrop(item: item, client: client, width: 2800, cyclesBackdrops: true)
                } logo: {
                    if let logoURL {
                        AsyncImage(url: logoURL) { phase in
                            MediaEditorialImageTitle(title: item.Name, centered: false, image: phase.image)
                        }
                    } else {
                        MediaEditorialTitleBlock(title: item.Name, centered: false)
                    }
                } content: {
                    VStack(alignment: .leading, spacing: 18) {
                        MediaEditorialSpecStrip(
                            rating: item.CommunityRating,
                            yearOrDate: item.ProductionYear.map(String.init),
                            duration: item.duration,
                            genres: Array((item.Genres ?? []).prefix(4)),
                            pills: heroPills,
                            centered: false
                        )
                        if let tagline = item.Taglines?.first, !tagline.isEmpty {
                            Text(tagline).font(TVType.caption).foregroundStyle(.white.opacity(0.84))
                        }
                        if let overview = MediaDetailSummary.normalized(item.Overview) {
                            MediaFrostedOverviewCard {
                                MediaDetailSummary(overview, lines: foldsOverview && !expandedOverview ? 4 : nil)
                            }
                            .background(GeometryReader { geometry in
                                Color.clear.onAppear { overviewWidth = geometry.size.width }
                                    .onChange(of: geometry.size.width) { overviewWidth = $0 }
                            })
                        }

                        HStack(spacing: 16) {
                            Button {
                                playbackReturnFocus = "tv.play"
                                playback = TVPlayIntent(item: item, resume: item.resumeSeconds > 0, queueItems: seriesEpisodes)
                            } label: {
                                MediaCinemaPlayLabel(Text(playTitle))
                            }
                            .buttonStyle(MediaCinemaPrimaryButtonStyle(accent: TVTheme.accent))
                            .accessibilityIdentifier("tv.play")
                            .focused($focusedDetail, equals: "tv.play")
                            .prefersDefaultFocus(playbackFocusRestoreID != nil && playbackReturnFocus == "tv.play",
                                in: detailFocusScope)
                            .tvDetailFocusFrame("tv.play")
                            .onMoveCommand { moveDetailFocus(from: "tv.play", direction: $0) }

                            if item.resumeSeconds > 0 {
                                Button {
                                    playbackReturnFocus = "tv.play.restart"
                                    playback = TVPlayIntent(item: item, resume: false, queueItems: seriesEpisodes)
                                } label: {
                                    Image(systemName: PlaybackControlDesign.restartSymbol)
                                }
                                .buttonStyle(MediaCinemaCircleIconStyle())
                                .accessibilityLabel(Text("从头播放"))
                                .accessibilityIdentifier("tv.play.restart")
                                .focused($focusedDetail, equals: "tv.play.restart")
                                .prefersDefaultFocus(playbackFocusRestoreID != nil && playbackReturnFocus == "tv.play.restart",
                                    in: detailFocusScope)
                                .tvDetailFocusFrame("tv.play.restart")
                                .onMoveCommand { moveDetailFocus(from: "tv.play.restart", direction: $0) }
                            }
                            Button { toggleFavorite() } label: {
                                Image(systemName: isFavoriteState ? "heart.fill" : "heart")
                                    .foregroundStyle(isFavoriteState ? TVTheme.accent : .white)
                            }
                            .buttonStyle(MediaCinemaCircleIconStyle())
                            .disabled(savingUserData)
                            .accessibilityLabel(Text(isFavoriteState ? "已收藏" : "收藏"))
                            .accessibilityAddTraits(isFavoriteState ? .isSelected : [])
                            .accessibilityIdentifier("tv.detail.favorite")
                            .focused($focusedDetail, equals: "tv.detail.favorite")
                            .tvDetailFocusFrame("tv.detail.favorite")
                            .onMoveCommand { moveDetailFocus(from: "tv.detail.favorite", direction: $0) }

                            Button { togglePlayed() } label: {
                                Image(systemName: isPlayedState ? "checkmark.circle.fill" : "checkmark")
                            }
                            .buttonStyle(MediaCinemaCircleIconStyle())
                            .disabled(savingUserData)
                            .accessibilityLabel(Text(isPlayedState ? "已看完" : "标为已看"))
                            .accessibilityAddTraits(isPlayedState ? .isSelected : [])
                            .accessibilityIdentifier("tv.detail.played")
                            .focused($focusedDetail, equals: "tv.detail.played")
                            .tvDetailFocusFrame("tv.detail.played")
                            .onMoveCommand { moveDetailFocus(from: "tv.detail.played", direction: $0) }

                            if foldsOverview {
                                Button { expandedOverview.toggle() } label: {
                                    Image(systemName: expandedOverview ? "chevron.up" : "text.alignleft")
                                }
                                .buttonStyle(MediaCinemaCircleIconStyle())
                                .accessibilityLabel(Text(expandedOverview ? "收起简介" : "展开简介"))
                                .accessibilityIdentifier("tv.detail.overview")
                                .focused($focusedDetail, equals: "tv.detail.overview")
                                .tvDetailFocusFrame("tv.detail.overview")
                                .onMoveCommand { moveDetailFocus(from: "tv.detail.overview", direction: $0) }
                            }
                        }

                        if let error {
                            MediaLibraryNotice(title: Text("详情暂未更新"), message: Text(error),
                                accent: TVTheme.accent, messageIdentifier: "tv.detail.error") {
                            retryDetailContent("重试详情", identifier: "tv.detail.retry")
                                .focused($focusedDetail, equals: "tv.detail.retry")
                                .tvDetailFocusFrame("tv.detail.retry")
                                .onMoveCommand { moveDetailFocus(from: "tv.detail.retry", direction: $0) }
                            }.environment(\.colorScheme, .dark)
                        }
                    }
                }
                .focusSection().id("tv.detail.hero")
                .defaultFocus($focusedDetail, focusMap.preferredAction(lastActionFocus), priority: .userInitiated)

                MediaDetailInformation(studios: (item.Studios ?? []).map(\.Name)) {
                    if !people.isEmpty {
                        MediaDetailSection(title: Text("演职人员")) {
                            ScrollViewReader { horizontal in
                                MediaDetailPeopleScroller {
                                    HStack(alignment: .top, spacing: 28) {
                                        ForEach(people) { person in
                                            let id = "tv.detail.person." + person.id
                                            TVPersonCard(person: person, client: client, focus: $focusedDetail, focusID: id)
                                                .id(person.id).accessibilityIdentifier(id)
                                                .tvDetailFocusFrame(id)
                                                .onMoveCommand { moveDetailFocus(from: id, direction: $0) }
                                                .onAppear {
                                                    guard requestedDetailFocus == id else { return }
                                                    DispatchQueue.main.async {
                                                        guard requestedDetailFocus == id else { return }
                                                        focusedDetail = id
                                                    }
                                                }
                                        }
                                    }
                                }
                                    .onChange(of: requestedDetailFocus) { target in
                                        guard let target, let person = people.first(where: { "tv.detail.person." + $0.id == target }) else { return }
                                        horizontal.scrollTo(person.id)
                                        DispatchQueue.main.async {
                                            guard requestedDetailFocus == target else { return }
                                            focusedDetail = target
                                        }
                                    }
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).tvMediaGroup().id("tv.detail.cast")
                            .defaultFocus($focusedDetail, personEntryFocus, priority: .userInitiated)
                    } else if let availability = MediaCreditsAvailability.resolve(hasPeople: false,
                        metadata: detailRead.phase(for: initialItem.Id), credits: .ready) {
                        MediaDetailSection(title: Text("演职人员")) {
                            MediaDetailCreditsNotice(availability: availability)
                        }
                    }
                } related: {
                    if !similar.isEmpty {
                        TVMediaShelf(title: "相似影片", items: similar, client: client,
                            detailFocus: $focusedDetail, requestedDetailFocus: $requestedDetailFocus,
                            moveDetailFocus: { moveDetailFocus(from: $0, direction: $1) })
                            .id("tv.detail.related")
                    }
                    if similarError {
                        MediaLibraryNotice(title: Text("相似影片"), message: Text("相似影片读取失败"),
                            accent: TVTheme.accent, messageIdentifier: "tv.detail.similar.error") {
                            retryDetailContent("重试", identifier: "tv.detail.similar.retry")
                                .focused($focusedDetail, equals: "tv.detail.similar.retry")
                                .tvDetailFocusFrame("tv.detail.similar.retry")
                                .onMoveCommand { moveDetailFocus(from: "tv.detail.similar.retry", direction: $0) }
                        }
                        .focusSection().id("tv.detail.related.retry")
                    }
                } supplement: {
                    if let fileFocusID {
                        MediaDetailDisclosure(title: Text("文件信息"), identifier: fileFocusID,
                            focus: $focusedDetail, focusID: fileFocusID) {
                            MediaDetailMetadataRows { fileProperties }
                        }.id("tv.detail.fileInfo")
                            .tvDetailFocusFrame(fileFocusID)
                            .onMoveCommand { moveDetailFocus(from: fileFocusID, direction: $0) }
                    }
                }
                .padding(.horizontal, 84)
                .padding(.bottom, 68)
            }
        }
        .background { Color(red: 0.04, green: 0.05, blue: 0.07).ignoresSafeArea() }
        .ignoresSafeArea(.container, edges: [.top, .horizontal])
        .onExitCommand {
            guard playback == nil, playbackExitWindow.acceptsExit(at: ProcessInfo.processInfo.systemUptime) else { return }
            dismiss()
        }
        .task(id: "\(initialItem.Id)-\(livePosterPreview)-\(liveClipPreviewOnWiFi)-\(networkPolicy.allowsClipPreview)-\(detail?.RunTimeTicks ?? 0)") {
            previewSource = nil
            guard livePosterPreview else { return }
            let allowClip = liveClipPreviewOnWiFi && networkPolicy.allowsClipPreview
            previewSource = await client.livePreviewSource(for: item, allowClip: allowClip)
        }
        .onChange(of: requestedDetailFocus) { target in
            guard let target else { return }
            // Reveal the destination region only as needed, never centre a row.
            if personFocusIDs.contains(target) { vertical.scrollTo("tv.detail.cast") }
            else if similarFocusIDs.contains(target) { vertical.scrollTo("tv.detail.related") }
            else if target == relatedRetryFocusID {
                vertical.scrollTo("tv.detail.related.retry")
                DispatchQueue.main.async {
                    guard requestedDetailFocus == target, relatedRetryFocusID == target else { return }
                    focusedDetail = target
                }
            }
            else if target == fileFocusID {
                vertical.scrollTo("tv.detail.fileInfo")
                DispatchQueue.main.async {
                    guard requestedDetailFocus == target else { return }
                    focusedDetail = target
                }
            }
            else if actionFocusIDs.contains(target) {
                guard scrollHeroOnActionRequest else { return }
                scrollHeroOnActionRequest = false
                vertical.scrollTo("tv.detail.hero")
                DispatchQueue.main.async {
                    guard requestedDetailFocus == target, actionFocusIDs.contains(target) else { return }
                    focusedDetail = target
                }
            }
        }
        .onChange(of: focusedDetail) { target in
            guard let target else { return }
            // Native spatial focus may briefly land on an adjacent item while
            // a cross-region request is being realised. Do not remember that
            // intermediate landing as the user's selected actor or movie.
            if requestedDetailFocus == target {
                if personFocusIDs.contains(target) { lastPersonFocus = target }
                else if actionFocusIDs.contains(target) { lastActionFocus = target }
                else if similarFocusIDs.contains(target) { lastRelatedFocus = target }
            }
        }
        .onChange(of: actionFocusIDs) { [previousActions = actionFocusIDs] _ in
            let target = focusMap.recoveryAfterActionChange(previousActions: previousActions,
                focused: focusedDetail, requested: requestedDetailFocus, lastAction: lastActionFocus)
            lastActionFocus = focusMap.preferredAction(lastActionFocus) ?? "tv.play"
            if let target { requestedDetailFocus = target; focusedDetail = target }
        }
        .onChange(of: relatedRetryFocusID) { value in
            guard value == nil, focusedDetail == "tv.detail.similar.retry"
                || (focusedDetail == nil && requestedDetailFocus == "tv.detail.similar.retry") else { return }
            recoverRelatedRetryFocus()
        }
        .task(id: reload) {
            let ticket = detailRead.begin(initialItem.Id)
            error = nil
            do {
                let result = try await client.detail(initialItem.Id); try Task.checkCancellation()
                detail = result
                detailRead.succeed(ticket)
            } catch {
                if !Task.isCancelled {
                    self.error = "影片详情更新失败，仍可尝试播放。"
                    detailRead.fail(ticket)
                } else { detailRead.cancel(ticket) }
            }
        }
        .task(id: reload) {
            similarError = false
            do { let result = try await client.similar(initialItem.Id); try Task.checkCancellation(); similar = result.filter { $0.Id != initialItem.Id } }
            catch { if !Task.isCancelled { similarError = true } }
        }
        .task(id: item.SeriesId ?? initialItem.Id) {
            guard item.kind == "Episode", let seriesID = item.SeriesId, !seriesID.isEmpty else {
                seriesEpisodes = []
                return
            }
            if let loaded = try? await client.episodes(seriesID: seriesID), !Task.isCancelled {
                seriesEpisodes = loaded.filter { !$0.isFolder && !$0.isAudio }
            }
        }
        .focusScope(detailFocusScope)
        .accessibilityHidden(playback != nil)
        .task(id: playbackFocusRestoreID) {
            guard let request = playbackFocusRestoreID, playback == nil else { return }
            let target = playbackReturnFocus
            // The tvOS focus engine can finish restoring the presenting
            // window after SwiftUI's onDismiss callback.
            await Task.yield()
            for delay in [0, 80, 160] {
                if delay > 0 {
                    do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
                }
                guard !Task.isCancelled, playback == nil, playbackFocusRestoreID == request else { return }
                if focusedDetail == target && delay > 0 { break }
                resetDetailFocus(in: detailFocusScope)
                focusedDetail = target
            }
            if playbackFocusRestoreID == request { playbackFocusRestoreID = nil }
        }
        .fullScreenCover(item: $playback, onDismiss: {
            playbackExitWindow.returned(at: ProcessInfo.processInfo.systemUptime)
            let target = actionFocusIDs.contains(playbackReturnFocus) ? playbackReturnFocus : "tv.play"
            playbackReturnFocus = target
            lastActionFocus = target
            requestedDetailFocus = target
            focusedDetail = nil
            vertical.scrollTo("tv.detail.hero")
            playbackFocusRestoreID = UUID()
            Logger(subsystem: "com.changliwen.nastart", category: "playback").notice("focusRestoreRequested")
        }) { intent in
            #if DEBUG
            if let offlinePlaybackSource {
                TVUnifiedPlaybackView(source: offlinePlaybackSource, close: dismissPlayback)
            } else {
                TVPlayerView(client: client, intent: intent, onClose: dismissPlayback)
            }
            #else
            TVPlayerView(client: client, intent: intent, onClose: dismissPlayback)
            #endif
        }
        }
    }

    private func dismissPlayback() {
        playbackExitWindow.returned(at: ProcessInfo.processInfo.systemUptime)
        playback = nil
    }

    private func retryDetailContent(_ title: String, identifier: String) -> some View {
        TVDetailRetryButton(title: title, identifier: identifier) {
            if identifier == "tv.detail.similar.retry" { recoverRelatedRetryFocus() }
            else if identifier == "tv.detail.retry" {
                // The reload immediately clears this error button.
                lastActionFocus = "tv.play"
                requestedDetailFocus = "tv.play"; focusedDetail = "tv.play"
            }
            reload = UUID()
        }
    }
    private func recoverRelatedRetryFocus() {
        let target = focusMap.fallbackAfterRetry(lastAction: lastActionFocus,
            lastPerson: lastPersonFocus, lastRelated: lastRelatedFocus)
        scrollHeroOnActionRequest = target.map { actionFocusIDs.contains($0) } ?? false
        requestedDetailFocus = target; focusedDetail = target
    }
    private static func resumeClock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%02d:%02d:%02d", total / 3600, (total / 60) % 60, total % 60)
    }

    private func moveDetailFocus(from source: String, direction: MoveCommandDirection) {
        playbackFocusRestoreID = nil
        let move: MediaDetailFocusMap.Direction
        switch direction {
        case .up: move = .up
        case .down: move = .down
        case .left: move = .left
        case .right: move = .right
        default: return
        }
        if actionFocusIDs.contains(source) { lastActionFocus = source }
        else if personFocusIDs.contains(source) { lastPersonFocus = source }
        else if similarFocusIDs.contains(source) { lastRelatedFocus = source }
        if let target = focusMap.target(from: source, direction: move, lastAction: lastActionFocus,
            lastPerson: lastPersonFocus, lastRelated: lastRelatedFocus) {
            scrollHeroOnActionRequest = !actionFocusIDs.contains(source) && actionFocusIDs.contains(target)
            focusedDetail = target
            requestedDetailFocus = target
        }
    }
    private func toggleFavorite() {
        guard !savingUserData else { return }
        let next = !isFavoriteState
        savingUserData = true
        favoriteOverride = next
        Task {
            defer { savingUserData = false }
            do { try await client.setFavorite(item.Id, isFavorite: next) }
            catch { favoriteOverride = !next }
        }
    }
    private func togglePlayed() {
        guard !savingUserData else { return }
        let next = !isPlayedState
        savingUserData = true
        playedOverride = next
        Task {
            defer { savingUserData = false }
            do { try await client.setPlayed(item.Id, isPlayed: next) }
            catch { playedOverride = !next }
        }
    }
}

private struct TVDetailRetryButton: View {
    let title: String
    let identifier: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label { Text(title).foregroundStyle(Color.primary) } icon: {
                Image(systemName: "arrow.clockwise").foregroundStyle(TVTheme.accent)
            }.padding(.horizontal, 18).padding(.vertical, 12)
        }.buttonStyle(TVTileStyle()).accessibilityIdentifier(identifier)
    }
}

#if DEBUG
/// Isolated native focus surface. No account, client, store, media or network tasks.
struct TVDetailFocusOfflineScene: View {
    let configuration: OfflineUIConfiguration
    @FocusState private var focused: String?
    @State private var requested: String?
    @State private var lastPerson: String?
    @State private var lastRelated: String?
    @State private var retryVisible = true
    @State private var retries = 0
    @State private var heroRetryVisible = true
    @State private var overviewVisible = true
    @State private var lastAction = "tv.play"
    private var actionScenario: Bool { configuration.scenario == .detailFocusActions }
    private var actionIDs: [String] {
        ["tv.play"] + (actionScenario && overviewVisible ? ["tv.detail.overview"] : [])
            + (actionScenario && heroRetryVisible ? ["tv.detail.retry"] : [])
    }
    private let retryID = "tv.detail.similar.retry"
    private var full: Bool { configuration.scenario == .detailFocusRetry || actionScenario }
    private var files: String? { configuration.scenario == .detailFocusRetryOnly ? nil : "tv.detail.files" }
    private var map: MediaDetailFocusMap {
        .init(actions: actionIDs, people: full ? ["tv.detail.person.p1", "tv.detail.person.p2"] : [],
            related: full ? ["tv.detail.similar.r1", "tv.detail.similar.r2"] : [],
            relatedRetry: retryVisible && !actionScenario ? retryID : nil, files: files)
    }
    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 38) {
                        Text("离线界面测试 · 合成遥控焦点").font(TVType.section)
                        VStack(alignment: .leading, spacing: 18) {
                            MediaDetailActionRow {
                                Button {} label: { Text("播放（合成操作）").padding(24) }.buttonStyle(TVTileStyle())
                                    .accessibilityIdentifier("tv.play").focused($focused, equals: "tv.play")
                                    .onMoveCommand { move("tv.play", $0) }
                                if actionScenario && overviewVisible {
                                    Button { overviewVisible = false } label: { Text("展开简介（合成更新）").padding(24) }
                                        .buttonStyle(TVTileStyle())
                                        .accessibilityIdentifier("tv.detail.overview").focused($focused, equals: "tv.detail.overview")
                                        .onMoveCommand { move("tv.detail.overview", $0) }
                                }
                            }
                            if actionScenario && heroRetryVisible {
                                TVDetailRetryButton(title: "重试详情", identifier: "tv.detail.retry") {
                                    lastAction = "tv.play"; requested = "tv.play"; focused = "tv.play"
                                    retries += 1; heroRetryVisible = false
                                }.focused($focused, equals: "tv.detail.retry")
                                    .onMoveCommand { move("tv.detail.retry", $0) }
                            }
                        }.focusSection().id("fixture.hero")
                            .defaultFocus($focused, map.preferredAction(lastAction), priority: .userInitiated)
                            .frame(minHeight: 180, alignment: .topLeading)
                        if full {
                            HStack(spacing: 30) {
                                ForEach(Array(map.people.enumerated()), id: \.element) { index, id in
                                    MediaPersonFocusFrame(focused: focused == id, accent: TVTheme.accent) {
                                        MediaDetailPersonCard(name: "合成人物 \(index + 1)", role: "演员") {
                                            MediaPersonPlaceholder()
                                        }
                                    }.focusable().focused($focused, equals: id)
                                        .accessibilityElement(children: .combine).accessibilityIdentifier(id)
                                        .onMoveCommand { move(id, $0) }
                                }
                            }.focusSection().id("fixture.cast")
                            HStack(spacing: 30) {
                                ForEach(Array(map.related.enumerated()), id: \.element) { index, id in
                                    Button {} label: {
                                        MediaPosterCard(title: "合成相关作品 \(index + 1)", subtitle: "离线资料", aspect: 16.0 / 9.0) {
                                            Color.blue.opacity(0.4).overlay(Image(systemName: "film"))
                                        }.frame(width: 260)
                                    }.buttonStyle(TVPosterStyle()).focused($focused, equals: id)
                                        .accessibilityIdentifier(id).onMoveCommand { move(id, $0) }
                                }
                            }.focusSection().id("fixture.related")
                        }
                        if retryVisible && !actionScenario {
                            MediaLibraryNotice(title: Text("相似影片"), message: Text("合成读取失败"), accent: TVTheme.accent) {
                                TVDetailRetryButton(title: "重试", identifier: retryID) {
                                    recover()
                                    retries += 1; retryVisible = false
                                }.focused($focused, equals: retryID)
                                    .onMoveCommand { move(retryID, $0) }
                            }.focusSection().id("fixture.retry")
                        }
                        if let files {
                            MediaDetailDisclosure(title: Text("文件信息"), identifier: files, focus: $focused, focusID: files) {
                                Text("合成文件，不读取源目录")
                            }.onMoveCommand { move(files, $0) }.id("fixture.files")
                        }
                        Text("重试次数：\(retries)").accessibilityIdentifier("offline.focus.receipt")
                    }.padding(70)
                }
                .onChange(of: requested) { target in
                    guard let target else { return }
                    let anchor = map.people.contains(target) ? "fixture.cast"
                        : map.related.contains(target) ? "fixture.related"
                        : target == retryID ? "fixture.retry"
                        : target == files ? "fixture.files" : "fixture.hero"
                    scroll.scrollTo(anchor)
                    DispatchQueue.main.async {
                        guard requested == target, target != retryID || retryVisible,
                              !["tv.play", "tv.detail.overview", "tv.detail.retry"].contains(target) || map.actions.contains(target) else { return }
                        focused = target
                    }
                }
                .onChange(of: actionIDs) { [previousActions = actionIDs] _ in
                    let target = map.recoveryAfterActionChange(previousActions: previousActions,
                        focused: focused, requested: requested, lastAction: lastAction)
                    lastAction = map.preferredAction(lastAction) ?? "tv.play"
                    if let target { requested = target; focused = target }
                }
                .onChange(of: retryVisible) { visible in
                    guard !visible, focused == retryID || (focused == nil && requested == retryID) else { return }
                    recover()
                }
                .onAppear { DispatchQueue.main.async { requested = "tv.play"; focused = "tv.play" } }
            }.tvPageTheme().font(TVType.body).tint(TVTheme.accent)
        }.preferredColorScheme(configuration.appearance == .dark ? .dark : .light)
    }
    private func recover() {
        let target = map.fallbackAfterRetry(lastAction: lastAction, lastPerson: lastPerson, lastRelated: lastRelated)
        requested = target; focused = target
    }
    private func move(_ source: String, _ direction: MoveCommandDirection) {
        let move: MediaDetailFocusMap.Direction
        switch direction {
        case .up: move = .up
        case .down: move = .down
        case .left: move = .left
        case .right: move = .right
        default: return
        }
        if map.actions.contains(source) { lastAction = source }
        if map.people.contains(source) { lastPerson = source }
        if map.related.contains(source) { lastRelated = source }
        if let target = map.target(from: source, direction: move, lastAction: lastAction, lastPerson: lastPerson, lastRelated: lastRelated) {
            requested = target; focused = target
        }
    }
}
#endif

#if DEBUG
struct TVDetailFocusFrames: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}
#endif
private extension View {
    @ViewBuilder func tvDetailDefaultFocus(_ focus: FocusState<String?>.Binding?, _ id: String?) -> some View {
        if let focus { defaultFocus(focus, id, priority: .userInitiated) }
        else { self }
    }
    @ViewBuilder func tvDetailFocusFrame(_ id: String) -> some View {
        #if DEBUG
        background(GeometryReader { geometry in
            Color.clear.preference(key: TVDetailFocusFrames.self, value: [id: geometry.frame(in: .global)])
        })
        #else
        self
        #endif
    }
}

/// A short synopsis should not acquire a redundant expansion stop. Collapse
/// only when the measured text would save at least three full lines on this TV.
enum TVOverviewLayout {
    static func shouldCollapse(_ text: String, width: CGFloat) -> Bool {
        guard width > 0, !text.isEmpty else { return false }
        let font = UIFont.systemFont(ofSize: 26)
        let height = (text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil).height
        return height > font.lineHeight * 6.5
    }
}

/// Cast remains readable and horizontally navigable without a hollow biography
/// destination. A useful filmography can become a destination when supported.
private struct TVPersonCard: View {
    let person: TVPerson
    let client: TVJellyfinClient
    let focus: FocusState<String?>.Binding
    let focusID: String
    private var focused: Bool { focus.wrappedValue == focusID }
    var body: some View {
        MediaPersonFocusFrame(focused: focused, accent: TVTheme.accent) {
            MediaDetailPersonCard(name: person.Name,
                role: person.Role ?? (person.kind == "Director" ? "导演" : "演职人员")) {
                AsyncImage(url: person.Id.map { client.imageURL($0, width: 480) }) { image in image.resizable().scaledToFill() }
                    placeholder: { MediaPersonPlaceholder() }
            }
        }.focusable().focused(focus, equals: focusID)
            .accessibilityElement(children: .combine)
    }
}

struct TVPlayIntent: Identifiable {
    let id = UUID()
    let item: TVMediaItem
    let resume: Bool
    var queueItems: [TVMediaItem] = []
}
struct TVPlayerView: View {
    let client: TVJellyfinClient
    let intent: TVPlayIntent
    let onClose: () -> Void
    var body: some View {
        let queue = TVJellyfinVideoQueueBuilder.build(
            client: client,
            selected: intent.item,
            resumeSelected: intent.resume,
            episodes: intent.queueItems
        )
        if queue.items.count > 1 {
            TVUnifiedPlaybackView(items: queue.items, startingIndex: queue.startingIndex, close: onClose)
        } else {
            TVUnifiedPlaybackView(source: .jellyfin(client: client, item: intent.item, resume: intent.resume), close: onClose)
        }
    }
}

enum TVJellyfinVideoQueueBuilder {
    @MainActor
    static func build(
        client: TVJellyfinClient,
        selected: TVMediaItem,
        resumeSelected: Bool,
        episodes: [TVMediaItem]
    ) -> (items: [TVVideoPlaybackQueueItem], startingIndex: Int) {
        let playable = episodes.filter { !$0.isFolder && !$0.isAudio }
        guard playable.count > 1, let startIndex = playable.firstIndex(where: { $0.Id == selected.Id }) else {
            return ([TVVideoPlaybackQueueItem(
                stableID: selected.Id,
                title: selected.Name,
                subtitle: selected.SeriesName,
                adapter: .jellyfin(client: client, item: selected, resume: resumeSelected)
            )], 0)
        }
        let items = playable.map { entry in
            let episodePrefix = [entry.ParentIndexNumber.map { "S\($0)" }, entry.IndexNumber.map { "E\($0)" }]
                .compactMap { $0 }
                .joined()
            let queueSubtitle = [episodePrefix.isEmpty ? nil : episodePrefix, entry.SeriesName]
                .compactMap { $0 }
                .joined(separator: " · ")
            return TVVideoPlaybackQueueItem(
                stableID: entry.Id,
                title: entry.Name,
                subtitle: queueSubtitle.isEmpty ? nil : queueSubtitle,
                seasonNumber: entry.ParentIndexNumber,
                episodeNumber: entry.IndexNumber,
                adapter: .jellyfin(client: client, item: entry, resume: entry.Id == selected.Id ? resumeSelected : true)
            )
        }
        return (items, startIndex)
    }
}

/// Shared playback functions with remote-specific chrome: Back closes playback,
/// Play/Pause uses the remote, and audio/settings retain discoverable fallbacks.
@MainActor protocol TVPlaybackControlling: ObservableObject {
    var seekGeneration: Int { get }
    var seconds: Double { get }
    var duration: Double { get }
    var playing: Bool { get }
    var muted: Bool { get }
    var rate: Float { get }
    var audio: [TVPlayerControlsModel.Track] { get }
    var subtitles: [TVPlayerControlsModel.Track] { get }
    var selectedAudio: Int { get }
    var selectedSubtitle: Int { get }
    var chapters: [PlaybackChapter] { get }
    var canDisableSubtitles: Bool { get }
    var fillsScreen: Bool { get set }
    var pictureMode: VideoPictureMode { get set }
    var subtitlePreferences: TVSubtitlePreferences { get }
    var hdrPreferences: TVHDRPreferences { get }
    var resolvedHDRMode: TVResolvedHDRMode { get }
    var deviceSupportsHDR: Bool { get }
    var supportsSubtitlePreferences: Bool { get }
    var supportsHDRPreferences: Bool { get }
    var queueRows: [TVVideoQueueRow] { get }
    var hasVideoQueue: Bool { get }
    var canGoPreviousItem: Bool { get }
    var canGoNextItem: Bool { get }
    var repeatMode: RepeatMode { get }
    var shuffleEnabled: Bool { get }
    func toggle()
    func toggleMute()
    func seek(delta: Double)
    func seek(toSeconds seconds: Double)
    func restart()
    func setRate(_ rate: Float)
    func selectAudio(_ index: Int)
    func selectSubtitle(_ index: Int)
    func updateSubtitlePreferences(_ next: TVSubtitlePreferences)
    func updateHDRPreferences(_ next: TVHDRPreferences)
    func previousItem()
    func nextItem()
    func selectQueueItem(id: UUID)
    func cycleRepeatMode()
    func toggleShuffle()
}

extension TVPlaybackControlling {
    var subtitlePreferences: TVSubtitlePreferences { TVSubtitlePreferences.load() }
    var hdrPreferences: TVHDRPreferences { TVHDRPreferences.load() }
    var resolvedHDRMode: TVResolvedHDRMode { .sdr }
    var deviceSupportsHDR: Bool { AVPlayer.eligibleForHDRPlayback }
    var supportsSubtitlePreferences: Bool { false }
    var supportsHDRPreferences: Bool { false }
    var chapters: [PlaybackChapter] { [] }
    var queueRows: [TVVideoQueueRow] { [] }
    var hasVideoQueue: Bool { queueRows.count > 1 }
    var canGoPreviousItem: Bool { false }
    var canGoNextItem: Bool { false }
    var repeatMode: RepeatMode { .off }
    var shuffleEnabled: Bool { false }
    func updateSubtitlePreferences(_ next: TVSubtitlePreferences) { next.save() }
    func updateHDRPreferences(_ next: TVHDRPreferences) { next.save() }
    func seek(toSeconds seconds: Double) { seek(delta: seconds - self.seconds) }
    func previousItem() {}
    func nextItem() {}
    func selectQueueItem(id: UUID) {}
    func cycleRepeatMode() {}
    func toggleShuffle() {}

    func pauseForSleepTimer() {
        if playing { toggle() }
    }
}

struct TVNativePlayer: View {
    let player: AVPlayer
    let title: String
    let info: String
    let finish: () -> Void
    @StateObject private var controls: TVPlayerControlsModel
    init(player: AVPlayer, title: String, info: String, controls: TVPlayerControlsModel? = nil, finish: @escaping () -> Void) {
        self.player = player; self.title = title; self.info = info; self.finish = finish
        _controls = StateObject(wrappedValue: controls ?? TVPlayerControlsModel())
    }
    var body: some View {
        TVPlaybackPresentation(title: title, info: info, controls: controls, finish: finish) { pictureMode in
            TVAVVideoSurface(player: player, pictureMode: pictureMode)
        }
        .onAppear { controls.attach(player) }
        .onChange(of: player) { controls.attach($0) }
        .onDisappear { controls.detach() }
    }
}

/// The existing Jellyfin chrome is shared by every source on this terminal.
/// A backend supplies only video pixels, state and control actions.
struct TVPlaybackPresentation<Controls: TVPlaybackControlling, Surface: View>: View {
    let title: String
    let info: String
    let finish: () -> Void
    @ObservedObject var controls: Controls
    let surface: (VideoPictureMode) -> Surface
    init(title: String, info: String, controls: Controls, renditionGeneration: Int = 0,
         finish: @escaping () -> Void,
         @ViewBuilder surface: @escaping (VideoPictureMode) -> Surface) {
        self.title = title; self.info = info; self.controls = controls
        self.renditionGeneration = renditionGeneration
        self.finish = finish; self.surface = surface
    }
    let renditionGeneration: Int
    @State private var visible = true
    @State private var panel: Panel?
    @State private var panelOrigin: String?
    private var stacked = TVActiveStackedTheme()
    @State private var revision = 0
    @State private var sleepOwner = UUID()
    @State private var selectedQueueSeason: Int?
    @State private var showsAllQueueSeasons = false
    @FocusState private var focused: String?
    private enum Panel: String { case audio = "音轨", subtitles = "字幕", chapters = "章节", queue = "播放列表", settings = "更多设置" }

    var body: some View {
        ZStack {
            surface(controls.pictureMode).ignoresSafeArea()
                .accessibilityIdentifier("tv.player.surface")
            Color.clear.contentShape(Rectangle()).focusable(!visible)
                .focused($focused, equals: "video")
                .accessibilityLabel("显示播放控制")
                .accessibilityIdentifier("tv.player.reveal")
                .onTapGesture { reveal() }

                .onMoveCommand { _ in reveal() }
            if visible {
                VStack {
                    HStack(spacing: 20) {
                        Text(title).font(.system(size: 28, weight: .semibold)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        if controls.supportsHDRPreferences && (controls.resolvedHDRMode.isHDR || controls.hdrPreferences.dynamicRangeMode != .auto) {
                            Text(controls.resolvedHDRMode.badgeText)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(controls.resolvedHDRMode.isHDR ? AppTheme.accent : Color.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(.black.opacity(0.65), in: Capsule())
                        }
                        TVSleepTimerHeaderBadge()
                    }.padding(.horizontal, 60).padding(.top, 30)
                        .background(LinearGradient(colors: [.black.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom))
                    Spacer()
                    if let panel { panelView(panel) }
                    VStack(spacing: 12) {
                        Button { controls.toggle(); reveal() } label: {
                            VStack(spacing: 10) {
                                TVPlaybackTimeline(seconds: controls.seconds, duration: controls.duration, focused: focused == "seek")
                                HStack { Text(clock(controls.seconds)); Spacer(); Text("−" + clock(max(0, controls.duration - controls.seconds))) }
                                    .font(.system(size: 24, design: .monospaced))
                            }.padding(14)
                        }.buttonStyle(TVPlaybackTimelineStyle()).focused($focused, equals: "seek")
                            .accessibilityLabel("播放进度，左右调整15秒，按确定暂停或继续")
                            .accessibilityIdentifier("tv.player.seek").tvDetailFocusFrame("tv.player.seek")

                            .onMoveCommand { direction in
                                if direction == .left { controls.seek(delta: -Double(PlaybackControlDesign.seekStep)); revision += 1 }
                                if direction == .right { controls.seek(delta: Double(PlaybackControlDesign.seekStep)); revision += 1 }
                            }
                        HStack(spacing: 24) {
                            if controls.hasVideoQueue {
                                command("上一项", "backward.end.fill", id: "prev") { controls.previousItem() }
                            }
                            command("后退15秒", PlaybackControlDesign.backwardSymbol, id: "backward") { controls.seek(delta: -Double(PlaybackControlDesign.seekStep)) }
                            command(controls.playing ? "暂停" : "播放", controls.playing ? "pause.fill" : "play.fill", id: "play") { controls.toggle() }
                            command("前进15秒", PlaybackControlDesign.forwardSymbol, id: "forward") { controls.seek(delta: Double(PlaybackControlDesign.seekStep)) }
                            if controls.hasVideoQueue {
                                command("下一项", "forward.end.fill", id: "next") { controls.nextItem() }
                                    .disabled(!controls.canGoNextItem)
                            }
                            Spacer()
                            command("音轨", "waveform", id: "audio") { open(.audio) }
                            command("字幕", controls.selectedSubtitle >= 0 ? "captions.bubble.fill" : "captions.bubble", id: "subtitles") { open(.subtitles) }
                            if controls.hasVideoQueue {
                                command("播放列表", "list.bullet", id: "queue") { open(.queue) }
                            }
                            command("更多设置", "gearshape", id: "more") { open(.settings) }
                        }
                    }.padding(.horizontal, 60).padding(.bottom, 28)
                        .background(LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom))
                }
            }
        }
        .foregroundStyle(.white).environment(\.colorScheme, .dark)
        .onChange(of: renditionGeneration) { _ in
            if panel == nil { reveal() }
        }
        .onExitCommand(perform: exit)
        .onAppear {
            focused = "play"
            PlaybackSleepTimer.shared.registerPauseHandler(owner: sleepOwner) {
                controls.pauseForSleepTimer()
                MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            }
        }
        .onDisappear {
            PlaybackSleepTimer.shared.clearPauseHandler(owner: sleepOwner)
        }
        .onPlayPauseCommand {
            #if DEBUG
            TVTransportDiagnostics.record(visible ? "playPauseCommand.visible" : "playPauseCommand.hidden",
                panel: panel?.rawValue, focus: focused)
            #endif
            controls.toggle()
            reveal()
        }
        .onChange(of: focused) { _ in
            revision += 1
            #if DEBUG
            TVTransportDiagnostics.record("focus", panel: panel?.rawValue, focus: focused)
            #endif
        }
        .task(id: revision) {
            guard visible, panel == nil else { return }
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            guard !Task.isCancelled, panel == nil, controls.playing else { return }
            visible = false; focused = "video"
        }
    }
    private func exit() {
        #if DEBUG
        TVTransportDiagnostics.record("back", panel: panel?.rawValue, focus: focused)
        #endif
        if panel != nil {
            panel = nil
            focused = panelOrigin ?? "play"
            panelOrigin = nil
            revision += 1
        } else { finish() }
    }
    private func reveal() { visible = true; focused = "play"; revision += 1 }
    private func open(_ value: Panel) {
        if panel == nil { panelOrigin = focused }
        panel = value; revision += 1; focused = "panel.first"
        #if DEBUG
        TVTransportDiagnostics.record("panel.open", panel: value.rawValue, focus: focused)
        #endif
    }
    private func command(_ label: String, _ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button { action(); revision += 1 } label: {
            Image(systemName: symbol).font(.system(size: 27, weight: .semibold)).frame(width: 68, height: 68)
        }.buttonStyle(NastartPlaybackButtonStyle(chrome: true))
            .focused($focused, equals: id).accessibilityLabel(label).accessibilityIdentifier("tv.player." + id)
            .tvDetailFocusFrame("tv.player." + id)
            .onExitCommand(perform: exit)
    }
    private func option(_ label: String, id: String, selected: Bool = false, action: @escaping () -> Void) -> some View {
        Button { action(); revision += 1 } label: {
            HStack { Text(label).font(TVType.body); Spacer(); if selected { Image(systemName: "checkmark").foregroundStyle(AppTheme.accent) } }
                .padding(16).frame(maxWidth: .infinity)
        }.modifier(TVPlaybackPanelOptionStyle(stacked: stacked.isActive, selected: selected))
            .focused($focused, equals: id).accessibilityIdentifier("tv.player.option." + id)
            .accessibilityValue(selected ? "已选择" : "未选择")
            .accessibilityAddTraits(selected ? .isSelected : [])
            .tvDetailFocusFrame("tv.player.option." + id)
            .onExitCommand(perform: exit)
    }
    private func panelView(_ panel: Panel) -> some View {
        HStack {
            Spacer()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(panel.rawValue).font(TVType.section)
                    switch panel {
                    case .audio:
                        if controls.audio.isEmpty { Text("当前媒体流未提供可切换的音轨。").font(TVType.body).focusable().focused($focused, equals: "panel.first") }
                        ForEach(Array(controls.audio.enumerated()), id: \.element.id) { offset, track in
                            option(track.name, id: offset == 0 ? "panel.first" : "audio.\(track.id)", selected: controls.selectedAudio == track.id) { controls.selectAudio(track.id) }
                        }
                        option(controls.muted ? "取消静音" : "静音", id: "mute", selected: controls.muted) { controls.toggleMute() }
                    case .subtitles:
                        if controls.subtitles.isEmpty && !controls.canDisableSubtitles {
                            Button(action: exit) {
                                Text("当前播放流无可切换字幕 · 返回")
                                    .font(TVType.body).padding(16).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .modifier(TVPlaybackPanelOptionStyle(stacked: stacked.isActive, selected: false))
                            .focused($focused, equals: "panel.first")
                            .accessibilityIdentifier("tv.player.subtitles.unavailable")
                            .onExitCommand(perform: exit)
                        } else {
                            if controls.canDisableSubtitles {
                                option("关闭字幕", id: "panel.first", selected: controls.selectedSubtitle == -1) { controls.selectSubtitle(-1) }
                            }
                            ForEach(Array(controls.subtitles.enumerated()), id: \.element.id) { offset, track in
                                option(track.name, id: offset == 0 && !controls.canDisableSubtitles ? "panel.first" : "subtitle.\(track.id)", selected: controls.selectedSubtitle == track.id) { controls.selectSubtitle(track.id) }
                            }
                        }
                        if controls.supportsSubtitlePreferences && (!controls.subtitles.isEmpty || controls.canDisableSubtitles) {
                            Text("字幕样式与同步").font(TVType.caption).foregroundStyle(.secondary)
                            ForEach(TVSubtitleSizePreset.allCases) { preset in
                                option(
                                    "字号 · \(preset.title)",
                                    id: "sub.size.\(preset.rawValue)",
                                    selected: controls.subtitlePreferences.sizePreset == preset
                                ) {
                                    var next = controls.subtitlePreferences
                                    next.sizePreset = preset
                                    controls.updateSubtitlePreferences(next)
                                }
                            }
                            ForEach(TVSubtitleVerticalPosition.allCases) { pos in
                                option(
                                    "位置 · \(pos.title)",
                                    id: "sub.pos.\(pos.rawValue)",
                                    selected: controls.subtitlePreferences.verticalPosition == pos
                                ) {
                                    var next = controls.subtitlePreferences
                                    next.verticalPosition = pos
                                    controls.updateSubtitlePreferences(next)
                                }
                            }
                            Text("时间微调：\(controls.subtitlePreferences.formattedDelay)")
                                .font(.system(size: 23))
                                .foregroundStyle(.secondary)
                            option("提前 0.5 秒 (-0.5s)", id: "sub.delay.minus") {
                                var next = controls.subtitlePreferences
                                next.stepDelay(by: -0.5)
                                controls.updateSubtitlePreferences(next)
                            }
                            option("重置同步 (0.0s)", id: "sub.delay.reset", selected: abs(controls.subtitlePreferences.delaySeconds) < 0.01) {
                                var next = controls.subtitlePreferences
                                next.resetDelay()
                                controls.updateSubtitlePreferences(next)
                            }
                            option("延后 0.5 秒 (+0.5s)", id: "sub.delay.plus") {
                                var next = controls.subtitlePreferences
                                next.stepDelay(by: 0.5)
                                controls.updateSubtitlePreferences(next)
                            }
                        }
                    case .chapters:
                        let activeChapter = PlaybackChapterCatalogPolicy.activeChapter(
                            in: controls.chapters,
                            at: controls.seconds
                        )
                        ForEach(Array(controls.chapters.enumerated()), id: \.element.id) { offset, chapter in
                            let label = "\(chapter.formattedStartTime) · \(chapter.displayTitle)"
                            option(
                                label,
                                id: offset == 0 ? "panel.first" : "chapter.\(offset)",
                                selected: chapter.id == activeChapter?.id
                            ) {
                                controls.seek(toSeconds: chapter.startSeconds)
                                self.panel = nil
                                focused = "play"
                            }
                        }
                    case .queue:
                        option(repeatTitle, id: "panel.first", selected: controls.repeatMode != .off) {
                            controls.cycleRepeatMode()
                        }
                        option(controls.shuffleEnabled ? "随机播放 · 已开启" : "随机播放 · 关闭",
                               id: "queue.shuffle",
                               selected: controls.shuffleEnabled) {
                            controls.toggleShuffle()
                        }
                        let seasonSections = PlaybackEpisodeCatalogPolicy.seasons(
                            from: controls.queueRows.map {
                                PlaybackEpisodeOption(
                                    id: $0.id.uuidString,
                                    seasonNumber: $0.seasonNumber,
                                    episodeNumber: $0.episodeNumber,
                                    title: $0.title,
                                    subtitle: $0.subtitle,
                                    isCurrent: $0.isCurrent
                                )
                            }
                        )
                        if seasonSections.count > 1 {
                            let activeSeason = selectedQueueSeason
                                ?? controls.queueRows.first(where: \.isCurrent)?.seasonNumber
                                ?? seasonSections.first?.seasonNumber
                            Text("按季筛选").font(TVType.caption).foregroundStyle(.secondary)
                            option("全部剧集（\(controls.queueRows.count)）", id: "queue.season.all", selected: showsAllQueueSeasons) {
                                showsAllQueueSeasons = true
                            }
                            ForEach(seasonSections) { section in
                                let isSelected = !showsAllQueueSeasons && section.seasonNumber == activeSeason
                                option("\(section.title)（\(section.episodes.count)）", id: "queue.season.\(section.id)", selected: isSelected) {
                                    showsAllQueueSeasons = false
                                    selectedQueueSeason = section.seasonNumber
                                }
                            }
                        }
                        let visibleRows: [(offset: Int, element: TVVideoQueueRow)] = {
                            let indexed = Array(controls.queueRows.enumerated())
                            guard seasonSections.count > 1, !showsAllQueueSeasons else { return indexed }
                            let activeSeason = selectedQueueSeason
                                ?? controls.queueRows.first(where: \.isCurrent)?.seasonNumber
                                ?? seasonSections.first?.seasonNumber
                            return indexed.filter { $0.element.seasonNumber == activeSeason }
                        }()
                        Text("共 \(visibleRows.count) 项")
                            .font(TVType.caption)
                            .foregroundStyle(.secondary)
                        ForEach(visibleRows, id: \.element.id) { offset, row in
                            let rowLabel = row.subtitle.map { "\(row.title) · \($0)" } ?? row.title
                            option(rowLabel, id: "queue.item.\(offset)", selected: row.isCurrent) {
                                controls.selectQueueItem(id: row.id)
                                self.panel = nil
                                focused = "play"
                            }
                        }
                    case .settings:
                        if controls.hasVideoQueue {
                            Text("连续播放与列表").font(TVType.caption).foregroundStyle(.secondary)
                            option("上一项", id: "panel.first") { controls.previousItem() }
                            if controls.canGoNextItem {
                                option("下一项", id: "queue.next") { controls.nextItem() }
                            }
                            option("打开播放列表（\(controls.queueRows.count) 项）", id: "queue.open") {
                                open(.queue)
                            }
                            option(repeatTitle, id: "queue.repeat", selected: controls.repeatMode != .off) {
                                controls.cycleRepeatMode()
                            }
                            option(controls.shuffleEnabled ? "随机播放 · 已开启" : "随机播放 · 关闭",
                                   id: "queue.shuffle",
                                   selected: controls.shuffleEnabled) {
                                controls.toggleShuffle()
                            }
                        }
                        if !controls.chapters.isEmpty {
                            Text("章节导航").font(TVType.caption).foregroundStyle(.secondary)
                            option(
                                "章节（\(controls.chapters.count)）",
                                id: controls.hasVideoQueue ? "chapters.open" : "panel.first"
                            ) {
                                open(.chapters)
                            }
                        }
                        Text("播放速度").font(TVType.caption).foregroundStyle(.secondary)
                        ForEach(Array(PlaybackControlDesign.rates.enumerated()), id: \.offset) { offset, rate in
                            let isSettingsFirst = !controls.hasVideoQueue && controls.chapters.isEmpty
                            option(String(format: "%gx", rate), id: isSettingsFirst && offset == 0 ? "panel.first" : "rate.\(offset)", selected: abs(controls.rate-rate) < 0.01) { controls.setRate(rate) }
                        }
                        Text("画面比例").font(TVType.caption).foregroundStyle(.secondary)
                        option("适合画面", id: "fit", selected: controls.pictureMode == .fit) { controls.pictureMode = .fit }
                        option("填满屏幕（裁切）", id: "fill", selected: controls.pictureMode == .fill) { controls.pictureMode = .fill }
                        option("拉伸填满", id: "stretch", selected: controls.pictureMode == .stretch) { controls.pictureMode = .stretch }
                        if controls.supportsHDRPreferences {
                            Text("动态范围与 HDR（\(controls.deviceSupportsHDR ? "设备支持 HDR" : "当前显示为 SDR")）")
                                .font(TVType.caption)
                                .foregroundStyle(.secondary)
                            ForEach(TVDynamicRangeMode.allCases) { mode in
                                option(
                                    mode.title,
                                    id: "hdr.\(mode.rawValue)",
                                    selected: controls.hdrPreferences.dynamicRangeMode == mode
                                ) {
                                    var next = controls.hdrPreferences
                                    next.dynamicRangeMode = mode
                                    controls.updateHDRPreferences(next)
                                }
                            }
                        }
                        option("从头播放", id: "restart") { controls.restart() }
                        TVSleepTimerPanelSection(focused: $focused) {
                            revision += 1
                        }
                        Text(info).font(TVType.caption).foregroundStyle(.secondary).focusable()
                        option("结束播放", id: "finish", action: finish)
                    }
                }.tvMediaGroup(inset: 14).padding(stacked.isActive ? 10 : 24)
            }.frame(width: stacked.isActive ? 560 : 490, height: 380)
                .background(.black.opacity(0.9), in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius))
        }.padding(.horizontal, 60).padding(.bottom, 25)
    }
    private var repeatTitle: String {
        switch controls.repeatMode {
        case .off: return "循环模式 · 关闭"
        case .all: return "循环模式 · 列表循环"
        case .one: return "循环模式 · 单集循环"
        }
    }
    private func clock(_ seconds: Double) -> String {
        let n = Int(seconds.isFinite ? max(0, seconds) : 0)
        return n >= 3600 ? String(format: "%d:%02d:%02d", n/3600, (n/60)%60, n%60) : String(format: "%d:%02d", n/60, n%60)
    }
}

private struct TVPlaybackPanelOptionStyle: ViewModifier {
    let stacked: Bool
    let selected: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if stacked {
            content.buttonStyle(TVStackedRowStyle(selected: selected))
        } else {
            content.buttonStyle(TVTileStyle())
        }
    }
}

#if DEBUG
private enum TVTransportDiagnostics {
    private static var rows: [[String: String]] = []
    static func record(_ event: String, panel: String?, focus: String?) {
        rows.append(["event": event, "panel": panel ?? "none", "focus": focus ?? "none", "mono": String(ProcessInfo.processInfo.systemUptime)])
        rows = Array(rows.suffix(64))
        let path = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("tv-transport-interaction-debug.json")
        if let data = try? JSONSerialization.data(withJSONObject: rows) { try? data.write(to: path, options: .atomic) }
    }
}
#endif

/// Returning only our label suppresses tvOS's default filled focus platter.
private struct TVPlaybackTimelineStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.85 : 1)
    }
}

private struct TVPlaybackTimeline: View {
    let seconds: Double
    let duration: Double
    let focused: Bool
    private var fraction: CGFloat { CGFloat(min(1, max(0, seconds / max(1, duration)))) }
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.28)).frame(height: focused ? 6 : 4)
                Capsule().fill(AppTheme.accent).frame(width: width * fraction, height: focused ? 6 : 4)
                Circle().fill(focused ? AppTheme.accent : .white)
                    .frame(width: focused ? 18 : 10, height: focused ? 18 : 10)
                    .shadow(color: focused ? AppTheme.accent.opacity(0.5) : .clear, radius: 6)
                    .offset(x: max(0, min(width - 18, width * fraction - 9)))
            }.frame(height: 22)
        }.frame(height: 22).accessibilityHidden(true)
    }
}

/// A fixed video layer has no system transport menus/safe-area reflow. AV's
/// legible output stays tied to the video rectangle when app panels open.
struct TVAVVideoSurface: UIViewRepresentable {
    let player: AVPlayer
    let pictureMode: VideoPictureMode
    init(player: AVPlayer, fillsScreen: Bool) {
        self.player = player
        self.pictureMode = fillsScreen ? .fill : .fit
    }
    init(player: AVPlayer, pictureMode: VideoPictureMode) {
        self.player = player
        self.pictureMode = pictureMode
    }
    final class VideoView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var videoLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    func makeUIView(context: Context) -> VideoView { let v = VideoView(); v.backgroundColor = .black; v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ view: VideoView, context: Context) {
        if view.videoLayer.player !== player { view.videoLayer.player = player }
        view.videoLayer.videoGravity = pictureMode.avVideoGravity
    }
    static func dismantleUIView(_ view: VideoView, coordinator: ()) { view.videoLayer.player = nil }
}

struct TVPageBackground: View {
    var continuousCanvas = false
    @Environment(\.colorScheme) private var scheme
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif
    private var effectiveTheme: String {
        #if DEBUG
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: debugPlusOverride)
        #else
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false)
        #endif
    }
    var body: some View {
        ZStack {
            TVTheme.background
            if effectiveTheme == "glassDeck" {
                LinearGradient(colors: AppTheme.glassColors(dark: scheme == .dark), startPoint: .topLeading, endPoint: .bottomTrailing)
            } else if effectiveTheme == "commandCenter" {
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.10, blue: 0.13),
                        Color(red: 0.06, green: 0.07, blue: 0.09),
                        Color(red: 0.05, green: 0.06, blue: 0.08)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                if !continuousCanvas {
                    VStack(spacing: 0) {
                        LinearGradient(
                            colors: [TVTheme.accent.opacity(0.22), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 220)
                        Spacer()
                    }
                }
            }
        }.ignoresSafeArea()
    }
}
extension View {
    func tvPageTheme(continuousCanvas: Bool = false) -> some View {
        background { TVPageBackground(continuousCanvas: continuousCanvas) }
    }
}

private struct TVCardSurface: ViewModifier {
    let radius: CGFloat
    let neutralBorder: Bool
    @AppStorage("appearance.launchpadTheme") private var theme = "cleanGrid"
    #if DEBUG
    @AppStorage(TVPlusEntitlement.debugOverrideKey) private var debugPlusOverride = false
    #endif
    private var effectiveTheme: String {
        #if DEBUG
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: debugPlusOverride)
        #else
        TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false)
        #endif
    }
    @ViewBuilder func body(content: Content) -> some View {
        let isCommand = effectiveTheme == "commandCenter"
        let effectiveRadius = isCommand ? max(14, radius - 4) : radius
        content
            .background {
                if effectiveTheme == "glassDeck" {
                    RoundedRectangle(cornerRadius: effectiveRadius, style: .continuous).fill(.regularMaterial)
                } else {
                    RoundedRectangle(cornerRadius: effectiveRadius, style: .continuous).fill(TVTheme.surface)
                }
            }
            .overlay(alignment: .leading) {
                if isCommand && !neutralBorder {
                    Rectangle()
                        .fill(TVTheme.accent.opacity(0.82))
                        .frame(width: 4)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: effectiveRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: effectiveRadius, style: .continuous)
                    .stroke(
                        isCommand && !neutralBorder ? TVTheme.accent.opacity(0.32) : TVTheme.separator,
                        lineWidth: isCommand && !neutralBorder ? 1.5 : 1
                    )
            )
    }
}
extension View {
    func tvCardSurface(radius: CGFloat = TVLayout.radius, neutralBorder: Bool = false) -> some View {
        modifier(TVCardSurface(radius: radius, neutralBorder: neutralBorder))
    }
}

private struct TVSleepTimerHeaderBadge: View {
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        if let badge = sleepTimer.compactBadgeText {
            HStack(spacing: 8) {
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 20, weight: .semibold))
                Text("定时 · \(badge)")
                    .font(.system(size: 22, weight: .semibold).monospacedDigit())
            }
            .foregroundStyle(AppTheme.accent)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.black.opacity(0.65), in: Capsule())
        }
    }
}

private struct TVSleepTimerPanelSection: View {
    @FocusState.Binding var focused: String?
    let onSelect: () -> Void
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared

    var body: some View {
        Text("睡眠定时").font(TVType.caption).foregroundStyle(.secondary)
        option("关闭", id: "sleep.off", selected: sleepTimer.mode == .off) {
            sleepTimer.select(.off)
        }
        option("播完当前后停止", id: "sleep.after", selected: sleepTimer.mode == .afterCurrentItem) {
            sleepTimer.select(.afterCurrentItem)
        }
        ForEach(SleepTimerMode.presetMinutes, id: \.self) { minutes in
            option("\(minutes) 分钟后停止", id: "sleep.\(minutes)", selected: sleepTimer.mode == .minutes(minutes)) {
                sleepTimer.select(.minutes(minutes))
            }
        }
    }

    private func option(_ label: String, id: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            onSelect()
        } label: {
            HStack {
                Text(label).font(TVType.body)
                Spacer()
                if selected {
                    Image(systemName: "checkmark").foregroundStyle(AppTheme.accent)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(TVTileStyle())
        .focused($focused, equals: id)
        .accessibilityIdentifier("tv.player.option." + id)
        .accessibilityValue(selected ? "已选择" : "未选择")
    }
}
