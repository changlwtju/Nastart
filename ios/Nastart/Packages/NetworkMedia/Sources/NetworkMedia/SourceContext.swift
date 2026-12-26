import Foundation

/// Display only. Never use the result to connect, persist or identify a server.
public enum NetworkConnectionAddress {
    public static func displayText(for url: URL) -> String? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.user = nil; parts.password = nil; parts.query = nil; parts.fragment = nil
        return parts.url?.absoluteString
    }
}

#if os(iOS) || os(tvOS)
import SwiftUI

@MainActor public struct NetworkMediaDestinations {
    let files: AnyView
    let media: AnyView
    let audioStation: AnyView?
    let audioStationSubtitle: String?
    let playback: ((NetworkMediaPlaybackSource, @escaping () -> Void) -> AnyView)?
    let credits: NetworkMediaCreditsContext?
    /// Saved position for a source's `stableID`. A host without one offers a single Play action.
    let resumeSeconds: ((String) -> Double?)?
    public init(files: AnyView, media: AnyView,
                audioStation: AnyView? = nil,
                audioStationSubtitle: String? = nil,
                playback: ((NetworkMediaPlaybackSource, @escaping () -> Void) -> AnyView)? = nil, credits: NetworkMediaCreditsContext? = nil,
                resumeSeconds: ((String) -> Double?)? = nil) {
        self.files = files; self.media = media; self.audioStation = audioStation; self.audioStationSubtitle = audioStationSubtitle
        self.playback = playback; self.credits = credits
        self.resumeSeconds = resumeSeconds
    }
}

/// A logged-in host session owns this adapter; a rotated login cannot publish
/// results or use an old token for an image request.
@MainActor public struct NetworkMediaCreditsContext {
    public let source: JellyfinCreditsSource
    let isCurrent: @MainActor () -> Bool
    public init(source: JellyfinCreditsSource, isCurrent: @escaping @MainActor () -> Bool) {
        self.source = source; self.isCurrent = isCurrent
    }
    func people(for metadata: LocalMediaMetadata) async throws -> [MediaCredit] {
        guard isCurrent() else { CreditReadDiagnostics.record("staleContext"); throw CancellationError() }
        let people = try await source.people(for: metadata)
        guard isCurrent(), !Task.isCancelled else { throw CancellationError() }
        return people
    }
    func artwork(for person: MediaCredit) async throws -> Data? {
        guard isCurrent() else { throw CancellationError() }
        let data = try await source.artwork(for: person)
        guard isCurrent(), !Task.isCancelled else { throw CancellationError() }
        return data
    }
}

/// Host-owned identity and transport factory. Authentication stays in the host session.
@MainActor public struct NetworkNASContext {
    public let name: String
    public let address: String
    public let account: String
    public let makeSource: @MainActor () throws -> any ReadOnlyDirectorySource
    public init(name: String, address: String, account: String,
                makeSource: @escaping @MainActor () throws -> any ReadOnlyDirectorySource) {
        self.name = name; self.address = address; self.account = account; self.makeSource = makeSource
    }
    func matches(_ library: NetworkLibrary) -> Bool {
        library.fileStationAccount == account
            && (try? WebDAVScope(address: address).baseURL.absoluteString) == library.address
    }
    func source(for library: NetworkLibrary) throws -> any ReadOnlyDirectorySource {
        guard matches(library) else { throw NetworkMediaError.fileStationUnavailable }
        return try makeSource()
    }

    func playbackReader(for library: NetworkLibrary, file: RemoteMediaEntry) async throws -> any NetworkMediaByteReader {
        guard let source = try source(for: library) as? FileStationSource else {
            throw NetworkMediaError.fileStationUnavailable
        }
        return try await source.playbackReader(library: library, file: file)
    }
}

/// Actual app surfaces are supplied by the host, including entitled theme selection.
public struct NetworkMediaAppearance {
    let accent: Color
    let background: AnyView
    let surface: AnyView
    let commandStyle: Bool
    let offlineDynamicTypeSize: DynamicTypeSize?
    public init(
        accent: Color,
        background: AnyView,
        surface: AnyView,
        commandStyle: Bool = false,
        offlineDynamicTypeSize: DynamicTypeSize? = nil
    ) {
        self.accent = accent; self.background = background; self.surface = surface
        self.commandStyle = commandStyle; self.offlineDynamicTypeSize = offlineDynamicTypeSize
    }
    static var standard: Self { Self(accent: .accentColor, background: AnyView(Color.clear), surface: AnyView(Color.clear)) }
}
struct NetworkAppearanceKey: EnvironmentKey {
    static var defaultValue: NetworkMediaAppearance { .standard }
}
extension EnvironmentValues {
    var networkAppearance: NetworkMediaAppearance {
        get { self[NetworkAppearanceKey.self] }
        set { self[NetworkAppearanceKey.self] = newValue }
    }
}
struct OfflineDynamicTypeModifier: ViewModifier {
    let size: DynamicTypeSize?
    @Environment(\.dynamicTypeSize) private var currentTypeSize
    func body(content: Content) -> some View {
        content.environment(\.dynamicTypeSize, size ?? currentTypeSize)
    }
}
struct NetworkPageStyle: ViewModifier {
    @Environment(\.networkAppearance) private var appearance
    func body(content: Content) -> some View {
        #if os(iOS)
        content.scrollContentBackground(.hidden).background { appearance.background }
            .tint(appearance.accent).labelStyle(NetworkIconLabelStyle())
        #else
        content.background { appearance.background }.tint(appearance.accent)
            .labelStyle(NetworkIconLabelStyle()).buttonStyle(.plain)
        #endif
    }
}
private struct NetworkIconLabelStyle: LabelStyle {
    @Environment(\.networkAppearance) private var appearance
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.icon.foregroundStyle(appearance.accent)
            configuration.title
        }
    }
}
struct NetworkSectionStyle: ViewModifier {
    @Environment(\.networkAppearance) private var appearance
    func body(content: Content) -> some View {
        #if os(iOS)
        content.listRowInsets(EdgeInsets(top: 6, leading: MediaInformationPageLayout.rowInset,
                                        bottom: 6, trailing: MediaInformationPageLayout.rowInset))
            .listRowBackground(appearance.surface.mediaInformationRowMeasurement())
        #else
        content.listRowBackground(appearance.surface)
        #endif
    }
}

public struct MediaNavigationActionButton: View {
    private let title: Text
    private let systemImage: String
    private let accent: Color?
    private let action: () -> Void

    public init(_ title: Text, systemImage: String = "xmark", accent: Color? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.accent = accent
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            #if os(tvOS)
            Label { title } icon: { Image(systemName: systemImage) }
            #else
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .foregroundStyle(.primary)
            #endif
        }
        #if os(tvOS)
        .buttonStyle(MediaTVToolbarStyle(accent: accent))
        #endif
        .accessibilityLabel(title)
    }
}

#if os(tvOS)
/// Page-level commands use fixed focus geometry so the remote can move between
/// peers without shifting their frames or competing with surrounding cards.
public struct MediaTVToolbarStyle: ButtonStyle {
    public static let height: CGFloat = 56
    public static let spacing: CGFloat = 16

    private let accent: Color?
    private let minimumWidth: CGFloat?
    private let focusStroke: CGFloat
    @Environment(\.networkAppearance) private var appearance
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isFocused) private var focused
    @Environment(\.isEnabled) private var enabled

    public init(accent: Color? = nil, minimumWidth: CGFloat? = nil, focusStroke: CGFloat = 2) {
        self.accent = accent
        self.minimumWidth = minimumWidth
        self.focusStroke = focusStroke
    }

    public func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let hasFocus = focused && enabled
        let invertedInk = scheme == .dark ? Color(white: 0.13) : Color(white: 0.97)
        let focusFill = scheme == .dark ? Color(white: 0.94) : Color(white: 0.17)
        let warningInk = scheme == .dark ? Color(red: 1, green: 0.67, blue: 0.62)
            : Color(red: 0.62, green: 0.19, blue: 0.16)
        let idleInk = configuration.role == .destructive ? warningInk : .primary
        return configuration.label
            .labelStyle(MediaTVToolbarLabelStyle())
            .font(.system(size: 24, weight: .medium))
            .foregroundStyle(hasFocus ? invertedInk : idleInk.opacity(enabled ? 1 : 0.48))
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .frame(minWidth: minimumWidth, minHeight: Self.height)
            .background(hasFocus ? focusFill : Color.primary.opacity(enabled ? 0.065 : 0.025), in: shape)
            .overlay {
                shape.strokeBorder(hasFocus ? (accent ?? appearance.accent) : Color.primary.opacity(0.16),
                                   lineWidth: hasFocus ? focusStroke : 1)
            }
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.76 : 1)
    }
}

private struct MediaTVToolbarLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon.font(.system(size: 21, weight: .medium)).frame(width: 24)
                .accessibilityHidden(true)
            configuration.title
        }
    }
}
#endif

struct NetworkPageDismissal {
    var title: LocalizedStringKey = "取消"
    let identifier: String
    var enabled = true
    let action: () -> Void

    var button: some View {
        MediaNavigationActionButton(Text(title), action: action)
            .disabled(!enabled)
            .accessibilityIdentifier(identifier)
    }
}

/// Keep one information hierarchy while allowing the television to use the
/// host's card surfaces and remote focus instead of a full-width system list.
struct NetworkContentPage<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var headerActionTitle: String? = nil
    var headerActionSymbol: String = "plus"
    var headerActionIdentifier: String = "network.page.action"
    var headerAction: (() -> Void)? = nil
    var backAction: (() -> Void)? = nil
    var usesNativeBack = false
    var headerBackTitle: String? = nil
    var dismissal: NetworkPageDismissal? = nil
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        #if os(tvOS)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .center, spacing: MediaTVToolbarStyle.spacing) {
                    if let headerBackTitle, let backAction {
                        MediaNavigationActionButton(Text(networkText(headerBackTitle)), systemImage: "chevron.backward", action: backAction)
                            .disabled(dismissal?.enabled == false)
                            .accessibilityIdentifier("network.folder.back")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(networkText(title)).font(.system(size: 40, weight: .semibold)).accessibilityAddTraits(.isHeader)
                        if let subtitle { Text(networkText(subtitle)).font(NetworkType.caption).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 24)
                    if let headerActionTitle, let headerAction {
                        Button(action: headerAction) { Label(networkText(headerActionTitle), systemImage: headerActionSymbol) }
                            .buttonStyle(MediaTVToolbarStyle()).accessibilityIdentifier(headerActionIdentifier)
                    }
                    if let dismissal { dismissal.button }
                }
                .focusSection()
                content
            }.modifier(NetworkTVPageContainerFrame())
        }.font(.system(size: 28)).buttonStyle(NetworkTVActionStyle())
            .modifier(NetworkPageStyle()).navigationTitle("")
            .onExitCommand(perform: usesNativeBack ? nil : exitPage)
        #else
        List { content }
            .listStyle(.insetGrouped)
            .modifier(MediaInformationListMargins())
            .modifier(NetworkPageStyle())
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle(networkText(title))
            .toolbar {
                if let dismissal {
                    ToolbarItem(placement: usesNativeBack || headerBackTitle != nil ? .confirmationAction : .cancellationAction) {
                        dismissal.button
                    }
                }
            }
        #endif
    }
    #if os(tvOS)
    private func exitPage() {
        if let backAction { backAction() }
        else if let dismissal {
            if dismissal.enabled { dismissal.action() }
        }
        else { dismiss() }
    }
    #endif
}

#if os(tvOS)
private struct NetworkTVPageContainerFrame: ViewModifier {
    func body(content: Content) -> some View {
        if #available(tvOS 17.0, *) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 70)
                .padding(.top, 24)
                .padding(.bottom, 60)
                .containerRelativeFrame(.horizontal, alignment: .leading)
        } else {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 70)
                .padding(.top, 24)
                .padding(.bottom, 60)
                .frame(maxWidth: .infinity)
        }
    }
}
#endif

#if os(iOS)
/// The exterior of App-owned information cards. Posters, articles and
/// system presentations choose their own column widths.
public enum MediaInformationPageLayout {
    public static let edge: CGFloat = 16
    public static let maximumContentWidth: CGFloat = 1080
    public static let rowInset: CGFloat = 16
    public static let stackedColumnSpacing: CGFloat = 24
    public static let sectionHeaderHeight: CGFloat = 40

    public static func usesStackedColumns(width: CGFloat, accessibilitySize: Bool) -> Bool {
        width >= 900 && !accessibilitySize
    }

    public static func stackedLeadingWidth(for width: CGFloat) -> CGFloat {
        min(320, max(248, contentWidth(for: width) * 0.31))
    }
    static let legacyGroupedInset: CGFloat = 20

    public static func margin(for width: CGFloat) -> CGFloat {
        max(edge, (width - maximumContentWidth) / 2)
    }

    public static func contentWidth(for width: CGFloat) -> CGFloat {
        max(0, width - 2 * margin(for: width))
    }

    static func legacyListWidth(for width: CGFloat, nativeInset: CGFloat) -> CGFloat {
        contentWidth(for: width) + 2 * nativeInset
    }
}

/// Use the native grouped list and leave its navigation links, swipe actions
/// and edit controls in place. Before iOS 17 the list supplies its own
/// horizontal inset, so compensate in the layout width of the scroll view.
public struct MediaInformationListMargins: ViewModifier {
    private struct LegacyGutter {
        let viewport: CGFloat
        let inset: CGFloat
    }

    @State private var legacyGutter: LegacyGutter?

    public init() {}

    public func body(content: Content) -> some View {
        GeometryReader { proxy in
            let margin = MediaInformationPageLayout.margin(for: proxy.size.width)
            if #available(iOS 17.0, *) {
                content.contentMargins(.horizontal, margin, for: .scrollContent)
            } else {
                let viewport = proxy.size.width
                let inset = legacyGutter?.viewport == viewport ? legacyGutter?.inset : nil
                let proposed = MediaInformationPageLayout.legacyListWidth(
                    for: viewport, nativeInset: inset ?? MediaInformationPageLayout.legacyGroupedInset
                )
                content.frame(width: proposed)
                    .environment(\.mediaInformationRowWidth) { width in
                        // The native card background reports the actual row, even
                        // when the system's grouped margin varies with its viewport.
                        let measured = (proposed - width) / 2
                        guard legacyGutter?.viewport != viewport, width > 0,
                              (0...80).contains(measured) else { return }
                        legacyGutter = LegacyGutter(viewport: viewport, inset: measured)
                    }
                    .frame(width: viewport)
                    .clipped()
            }
        }
    }
}

private enum MediaInformationRowWidthKey: EnvironmentKey {
    static let defaultValue: ((CGFloat) -> Void)? = nil
}

private extension EnvironmentValues {
    var mediaInformationRowWidth: ((CGFloat) -> Void)? {
        get { self[MediaInformationRowWidthKey.self] }
        set { self[MediaInformationRowWidthKey.self] = newValue }
    }
}

private struct MediaInformationRowMeasurement: ViewModifier {
    @Environment(\.mediaInformationRowWidth) private var record

    func body(content: Content) -> some View {
        content.background {
            if let record {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { record(proxy.size.width) }
                        .onChange(of: proxy.size.width, perform: record)
                }
            }
        }
    }
}

public extension View {
    /// Attach to the surface of a full-width native list row.
    func mediaInformationRowMeasurement() -> some View {
        modifier(MediaInformationRowMeasurement())
    }
}
#endif

struct NetworkContentSection<Content: View>: View {
    var title: String? = nil
    var headerIdentifier: String? = nil
    var eagerlyLoadsControls = false
    @ViewBuilder let content: Content
    var body: some View {
        #if os(tvOS)
        Group {
            if eagerlyLoadsControls { VStack(alignment: .leading, spacing: 16) { televisionContent } }
            else { LazyVStack(alignment: .leading, spacing: 16) { televisionContent } }
        }.frame(maxWidth: .infinity, alignment: .leading).focusSection()
        #else
        Group {
            if let title {
                Section { content } header: {
                    if let headerIdentifier {
                        Text(networkText(title))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(MediaReadableInk.secondary)
                            .textCase(nil)
                            .frame(maxWidth: .infinity, minHeight: MediaInformationPageLayout.sectionHeaderHeight,
                                   alignment: .bottomLeading)
                            .padding(.bottom, 4)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier(headerIdentifier)
                    } else {
                        Text(networkText(title)).foregroundStyle(MediaReadableInk.secondary)
                    }
                }
            }
            else { Section { content } }
        }.modifier(NetworkSectionStyle())
        #endif
    }
    #if os(tvOS)
    @ViewBuilder private var televisionContent: some View {
        if let title {
            Text(networkText(title)).font(.system(size: 32, weight: .semibold)).accessibilityAddTraits(.isHeader)
        }
        content
    }
    #endif
}

enum NetworkType {
    static var caption: Font {
        #if os(tvOS)
        .system(size: 24)
        #else
        .caption
        #endif
    }
}

struct NetworkGroupedRows<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.networkAppearance) private var appearance
    var body: some View {
        #if os(tvOS)
        VStack(spacing: 4) { content }.padding(8)
            .background { appearance.surface }.clipShape(RoundedRectangle(cornerRadius: 22))
            .buttonStyle(NetworkTVActionStyle(inset: true))
        #else
        content
        #endif
    }
}

struct NetworkInputStyle: ViewModifier {
    @Environment(\.networkAppearance) private var appearance
    @Environment(\.isFocused) private var focused
    func body(content: Content) -> some View {
        #if os(tvOS)
        content.padding(20).background { appearance.surface }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).stroke(focused ? appearance.accent : Color.primary.opacity(0.08), lineWidth: focused ? 3 : 1) }
        #else
        content
        #endif
    }
}

#if os(tvOS)
struct NetworkTVActionStyle: ButtonStyle {
    var inset = false
    var clipsLabel = true
    @Environment(\.networkAppearance) private var appearance
    @Environment(\.isFocused) private var focused
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let label = configuration.label
            .foregroundStyle(Color.primary.opacity(enabled ? 1 : 0.4))
            .padding(24).frame(maxWidth: .infinity, minHeight: appearance.commandStyle ? 90 : 106, alignment: .leading)
            .background {
                if !inset { appearance.surface }
                if focused {
                    if clipsLabel { appearance.accent.opacity(0.18) }
                    else { shape.fill(appearance.accent.opacity(0.18)) }
                }
            }
        return Group {
            if clipsLabel { label.clipShape(shape) }
            else {
                // The padded label is also the focus highlight and the hit region.
                label.contentShape(shape)
                    #if DEBUG
                    .stackedEpisodeLayoutProbe("focusFrame")
                    #endif
            }
        }
            .overlay {
                shape.stroke(focused ? appearance.accent : (inset || appearance.commandStyle ? Color.clear : Color.primary.opacity(0.08)), lineWidth: focused ? 3 : 1)
            }
            .shadow(color: .black.opacity(focused && !inset ? 0.3 : 0), radius: 18, y: 10)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
    }
}
#endif
#endif
