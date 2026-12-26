import SwiftUI
import NetworkMedia
import UIKit

struct AppTabRootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedSection: AppSection? = .launchpad
    /// Bumped when the selected tab is tapped again on phone, which returns that tab to its root page.
    @State private var tabRootGeneration: [AppSection: Int] = [:]
    @SceneStorage("ipad.sidebar.expanded") private var isWideSidebarExpanded = true
    @State private var isNarrowOverlayPresented = false
    @StateObject private var playbackHost: AppPlaybackHost
    @StateObject private var mediaLibraryRouter = MediaLibraryRouter()
    private let sectionOverride: ((AppSection) -> AnyView)?

    @MainActor
    init(playbackHost: AppPlaybackHost? = nil,
         sectionOverride: ((AppSection) -> AnyView)? = nil) {
        _playbackHost = StateObject(wrappedValue: playbackHost ?? AppPlaybackHost())
        self.sectionOverride = sectionOverride
    }

    var body: some View {
        Group {
            // A large iPhone becomes regular-width during landscape playback.
            // Replacing its TabView then destroys the selected tab and each
            // NavigationStack, so dismissing the player loses the file detail.
            // Keep iPhone on bottom tabs and Apple TV on TVRootNavigationShell.
            // On iPad, replace system sidebarAdaptable/NavigationSplitView with a
            // custom collapsible sidebar whose ZStack keeps all four tabs alive
            // across sidebar toggles, rotation and Split View width changes.
            if UIDevice.current.userInterfaceIdiom == .pad {
                iPadSidebarShell
            } else {
                phoneTabs
            }
        }
        .folderPlaybackCover(host: playbackHost)
        .environment(\.appPlaybackHost, playbackHost)
        .environmentObject(playbackHost)
        .environment(\.showLaunchpad) { selectedSection = .launchpad }
        .onAppear {
            if NastartAppDelegate.consumePendingOpenTasksTab() {
                selectedSection = .tasks
                mediaLibraryRouter.presentation = nil
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .nastartOpenTasksTab)) { _ in
            _ = NastartAppDelegate.consumePendingOpenTasksTab()
            selectedSection = .tasks
            mediaLibraryRouter.presentation = nil
        }
        .environmentObject(mediaLibraryRouter)
        .fullScreenCover(item: $mediaLibraryRouter.presentation) { presentation in
            NavigationStack {
                MediaLibraryView(service: presentation.service)
                    .nastartModalClose(identifier: "media.library.close") {
                        mediaLibraryRouter.presentation = nil
                    }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }
            .environment(\.appPlaybackHost, playbackHost)
            .environmentObject(playbackHost)
        }
    }

    private var sidebarAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.22)
    }

    private var iPadSidebarShell: some View {
        GeometryReader { viewport in
            let isWideWindow = horizontalSizeClass == .regular && viewport.size.width >= 700
            let persistentWidth = min(276, max(224, viewport.size.width * 0.26))
            let showsPersistentSidebar = isWideWindow && isWideSidebarExpanded
            let showsFloatingOverlay = !isWideWindow && isNarrowOverlayPresented
            let showsTopBarToggle = !showsPersistentSidebar
            let toggleLabel = showsFloatingOverlay
                ? NSLocalizedString("sidebar.toggle.hide", comment: "")
                : NSLocalizedString("sidebar.toggle.show", comment: "")
            let toggleAction = {
                withAnimation(sidebarAnimation) {
                    if isWideWindow {
                        isWideSidebarExpanded.toggle()
                    } else {
                        isNarrowOverlayPresented.toggle()
                    }
                }
            }

            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    if showsPersistentSidebar {
                        iPadSidebarPanel(isOverlay: false, onToggleOrClose: {
                            withAnimation(sidebarAnimation) {
                                isWideSidebarExpanded = false
                            }
                        })
                        .frame(width: persistentWidth)
                        .frame(maxHeight: .infinity)
                        .transition(.move(edge: .leading).combined(with: .opacity))
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("ipad.sidebar.panel")

                        Divider()
                    }

                    VStack(spacing: 0) {
                        ZStack {
                            ForEach(AppSection.allCases) { section in
                                let isActive = (selectedSection ?? .launchpad) == section
                                resolvedSectionContent(section)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .zIndex(isActive ? 1 : 0)
                                    .opacity(isActive ? 1 : 0)
                                    .allowsHitTesting(isActive && !showsFloatingOverlay)
                                    .accessibilityHidden(!isActive || showsFloatingOverlay)
                                    .environment(\.iPadSectionAccessibilityHidden, !isActive || showsFloatingOverlay)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        miniPlayer
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .environment(\.iPadSidebarShowsNavButton, showsTopBarToggle)
                    .environment(\.iPadSidebarButtonTitle, toggleLabel)
                    .environment(\.iPadSidebarToggleAction, toggleAction)
                }
                .frame(width: viewport.size.width, height: viewport.size.height)

                if showsFloatingOverlay {
                    Color.black.opacity(0.28)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: closeSidebarOverlay)
                        .accessibilityLabel(Text("action.close"))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("ipad.sidebar.backdrop")
                        .transition(.opacity)

                    iPadSidebarPanel(isOverlay: true, onToggleOrClose: closeSidebarOverlay)
                    .frame(width: min(296, max(248, viewport.size.width * 0.78)))
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .trailing) { Divider() }
                    .shadow(color: .black.opacity(0.14), radius: 16, x: 4, y: 0)
                    .transition(.move(edge: .leading))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("ipad.sidebar.overlay")
                    .accessibilityAction(.escape) { closeSidebarOverlay() }
                }
            }
            .onChange(of: isWideWindow) { wide in
                if !wide {
                    isNarrowOverlayPresented = false
                }
            }
        }
    }

    private func closeSidebarOverlay() {
        withAnimation(sidebarAnimation) {
            isNarrowOverlayPresented = false
        }
    }

    private func iPadSidebarPanel(isOverlay: Bool, onToggleOrClose: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("Nastart")
                    .nastartTextRole(.navigationTitle)
                    .foregroundStyle(AppTheme.primaryInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Button(action: onToggleOrClose) {
                    Image(systemName: isOverlay ? "xmark" : "sidebar.left")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(isOverlay ? "action.close" : "sidebar.toggle.hide"))
                .accessibilityIdentifier(isOverlay ? "ipad.sidebar.close" : "ipad.sidebar.collapse")
            }
            .padding(.horizontal, AppTheme.cardHorizontalInset)
            .padding(.top, 10)
            .padding(.bottom, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(AppSection.allCases) { section in
                        let isSelected = (selectedSection ?? .launchpad) == section
                        Button {
                            selectedSection = section
                            if isOverlay { closeSidebarOverlay() }
                        } label: {
                            HStack(spacing: AppTheme.informationRowGap) {
                                NastartRowIcon(
                                    symbol: section.symbolName,
                                    color: isSelected ? AppTheme.accentDeep : AppTheme.secondaryInk,
                                    boxed: false
                                )
                                Text(LocalizedStringKey(section.titleKey))
                                    .nastartTextRole(.rowTitle, weight: isSelected ? .medium : .regular)
                                    .foregroundStyle(isSelected ? AppTheme.primaryInk : AppTheme.primaryInk.opacity(0.88))
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.accentDeep)
                                        .accessibilityHidden(true)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(minHeight: AppTheme.cardRowMinHeight, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(AppTheme.selectedRowFill)
                                }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("ipad.sidebar.item." + section.rawValue)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
        }
        .background { NastartThemeBackground(continuousCanvas: true) }
    }

    @ViewBuilder private var miniPlayer: some View {
        if playbackHost.isAudioMinimized, let folder = playbackHost.folder {
            MiniPlayerBar(folder: folder, expand: playbackHost.expandAudio, close: { playbackHost.stop(folder) })
        }
    }

    private var phoneTabs: some View {
        TabView(selection: Binding(get: { selectedSection }, set: { section in
            // On iOS 16 (iPhone 13, 16.3.1) navigation links in a rebuilt tab stop responding.
            if #available(iOS 17.0, *), section == selectedSection, let section {
                tabRootGeneration[section, default: 0] += 1
            }
            selectedSection = section
        })) {
            tabItemContent(section: .launchpad,
                           titleKey: "tab.launchpad", symbol: "square.grid.2x2")
            tabItemContent(section: .devices,
                           titleKey: "tab.devices", symbol: "server.rack")
            tabItemContent(section: .tasks,
                           titleKey: "tab.tasks", symbol: "checklist")
            tabItemContent(section: .mine,
                           titleKey: "tab.mine", symbol: "person")
        }
        .tint(AppTheme.accent)
    }

    private func tabItemContent(
        section: AppSection,
        titleKey: LocalizedStringKey,
        symbol: String
    ) -> some View {
        VStack(spacing: 0) {
            resolvedSectionContent(section)
                .id(tabRootGeneration[section, default: 0])
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            miniPlayer
        }
        .tag(Optional(section))
        .tabItem {
            Label(titleKey, systemImage: symbol)
        }
    }

    @ViewBuilder
    private func resolvedSectionContent(_ section: AppSection) -> some View {
        if let sectionOverride {
            sectionOverride(section)
        } else {
            sectionContent(section)
        }
    }

    @ViewBuilder
    private func sectionContent(_ section: AppSection) -> some View {
        switch section {
        case .launchpad: LaunchpadView()
        case .devices: DevicesView()
        case .tasks: TasksView()
        case .mine: MineView()
        }
    }
}

@MainActor
final class MediaLibraryRouter: ObservableObject {
    @Published var presentation: MediaLibraryPresentation?

    func open(_ service: LaunchpadService) {
        presentation = MediaLibraryPresentation(service: service)
    }
}

struct MediaLibraryPresentation: Identifiable {
    let id = UUID()
    let service: LaunchpadService
}

enum AppSection: String, CaseIterable, Identifiable {
    case launchpad
    case devices
    case tasks
    case mine

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .launchpad: return "tab.launchpad"
        case .devices: return "tab.devices"
        case .tasks: return "tab.tasks"
        case .mine: return "tab.mine"
        }
    }

    var symbolName: String {
        switch self {
        case .launchpad: return "square.grid.2x2"
        case .devices: return "server.rack"
        case .tasks: return "checklist"
        case .mine: return "person"
        }
    }
}

private struct ShowLaunchpadKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var showLaunchpad: () -> Void {
        get { self[ShowLaunchpadKey.self] }
        set { self[ShowLaunchpadKey.self] = newValue }
    }
}
