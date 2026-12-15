import SwiftUI
import NetworkMedia
import UIKit

struct AppTabRootView: View {
    @State private var selectedSection: AppSection? = .launchpad
    /// Bumped when the selected tab is tapped again, which returns that tab to its root page.
    @State private var tabRootGeneration: [AppSection: Int] = [:]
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
            // Keep each tab's NavigationStack stable. On iPadOS 18, nesting
            // those stacks inside NavigationSplitView caused continuous layout
            // and preference updates, including behind a presented media library.
            // Adaptive tabs provide the sidebar without a second navigation owner.
            if UIDevice.current.userInterfaceIdiom == .pad, #available(iOS 18.0, *) {
                phoneTabs.tabViewStyle(.sidebarAdaptable)
            } else if UIDevice.current.userInterfaceIdiom == .pad {
                NavigationSplitView {
                    List(AppSection.allCases, selection: $selectedSection) { section in
                        Label(LocalizedStringKey(section.titleKey), systemImage: section.symbolName)
                            .font(AppTheme.rowTitleFont)
                            .frame(minHeight: 48)
                            .tag(section)
                    }
                    .scrollContentBackground(.hidden)
                    .background { NastartThemeBackground() }
                    .navigationTitle("Nastart")
                    .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 300)
                } detail: {
                    VStack(spacing: 0) {
                        ZStack {
                            ForEach(AppSection.allCases) { section in
                                let isActive = (selectedSection ?? .launchpad) == section
                                resolvedSectionContent(section)
                                    .opacity(isActive ? 1 : 0)
                                    .allowsHitTesting(isActive)
                                    .accessibilityHidden(!isActive)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        miniPlayer
                    }
                }
                .navigationSplitViewStyle(.balanced)
                .tint(AppTheme.accent)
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
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            MediaNavigationActionButton(Text("action.done")) {
                                mediaLibraryRouter.presentation = nil
                            }
                        }
                    }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }
            .environment(\.appPlaybackHost, playbackHost)
            .environmentObject(playbackHost)
        }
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
