import SwiftUI
import UIKit
import QuickLook
import Network
import JellyfinAPI
import NetworkMedia
import UniformTypeIdentifiers

struct DevicesView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @State private var showRediscoverHint = false
    @State private var rediscoverSummaryKey = "devices.discovery.hint"

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        DeviceStatusView(device: dataStore.device)
                    } label: {
                        NastartIconRowLabel("devices.resource.overview", symbol: "chart.line.uptrend.xyaxis")
                    }
                    NavigationLink {
                        ServiceResourcesView()
                    } label: {
                        resourceLabel(
                            "devices.resource.services",
                            systemImage: "chart.bar.xaxis",
                            count: runningContainers.count
                        )
                    }
                    NavigationLink {
                        DockerContainersView(containers: dataStore.containers)
                    } label: {
                        resourceLabel(
                            "devices.resource.containers",
                            systemImage: "shippingbox",
                            count: dataStore.containers.count
                        )
                    }
                    .accessibilityIdentifier("devices.containers.open")
                    NavigationLink {
                        PackageServicesView(services: packageServices)
                    } label: {
                        resourceLabel(
                            "devices.resource.packages",
                            systemImage: "square.stack.3d.up",
                            count: packageServices.count
                        )
                    }
                    NavigationLink {
                        // The persisted snapshot may contain an empty or stale
                        // root on a second device. Treat the root like every
                        // nested folder and load `/` from the active DSM session.
                        FileBrowserView(
                            titleKey: "devices.resource.files",
                            items: dataStore.files,
                            folderPath: "/"
                        )
                    } label: {
                        NastartIconRowLabel("devices.resource.files", symbol: "folder")
                    }
                    .accessibilityIdentifier("devices.files.open")
                    NavigationLink {
                        NetworkDetailView(
                            services: dataStore.services,
                            baseURL: connectionStore.dsmSession?.baseURL,
                            endpoints: connectionStore.connectionEndpoints,
                            actualRoute: connectionStore.actualRoute
                        )
                    } label: {
                        NastartIconRowLabel("devices.resource.network", symbol: "network")
                    }
                } header: {
                    NastartSectionHeader40(title: "devices.section.resources", isFirstSection: true)
                }.nastartListSection()

                Section {
                    NavigationLink {
                        CertificateSecurityView()
                    } label: {
                        NastartIconRowLabel("devices.maintenance.certificate", symbol: "lock.shield")
                    }
                    Button {
                        Task {
                            let summaryKey: String
                            if let session = connectionStore.dsmSession {
                                _ = await dataStore.refreshDSM(
                                    session: session,
                                    useAgent: connectionStore.usesAgent
                                )
                                summaryKey = await MainActor.run {
                                    dataStore.lastRefreshSummaryKey
                                }
                            } else {
                                await MainActor.run {
                                    dataStore.refreshAll()
                                }
                                summaryKey = await MainActor.run {
                                    dataStore.lastRefreshSummaryKey
                                }
                            }
                            await MainActor.run {
                                rediscoverSummaryKey = summaryKey
                                showRediscoverHint = true
                            }
                        }
                    } label: {
                        HStack {
                            NastartIconRowLabel("devices.maintenance.discovery", symbol: "magnifyingglass")
                            Spacer()
                            if dataStore.isRefreshing {
                                ProgressView()
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                    .disabled(dataStore.isRefreshing)
                    NavigationLink {
                        AgentStatusView()
                    } label: {
                        NastartIconRowLabel("devices.maintenance.agent", symbol: "antenna.radiowaves.left.and.right")
                    }
                } header: {
                    NastartSectionHeader40(title: "devices.section.maintenance")
                }.nastartListSection()
            }
            .nastartFeatureListSpacing()
            .nastartPageList()
            .nastartStackedRoot()
            .nastartPageTheme(continuousCanvas: true)
            .nastartRootNavigationTitle("tab.devices")
            .refreshable {
                if let session = connectionStore.dsmSession {
                    _ = await dataStore.refreshDSM(session: session, useAgent: connectionStore.usesAgent, force: true)
                } else {
                    dataStore.refreshAll()
                }
            }
            .alert("devices.discovery.result", isPresented: $showRediscoverHint) {
                Button("action.ok", role: .cancel) {}
            } message: {
                Text(LocalizedStringKey(rediscoverSummaryKey))
            }
        }
    }

    private var packageServices: [LaunchpadService] {
        dataStore.services.filter { $0.source == .package }
    }

    private var runningContainers: [DockerContainer] {
        dataStore.containers.filter { $0.status == .online }
    }

    private func resourceLabel(_ key: String, systemImage: String, count: Int) -> some View {
        HStack {
            NastartIconRowLabel(LocalizedStringKey(key), symbol: systemImage)
            Spacer()
            Text("\(count)")
                .font(.caption.monospacedDigit().weight(.medium))
                .foregroundStyle(DeviceInformationStyle.note)
        }
    }
}

enum FileBrowserReturnResolution {
    case exact(FileItem)
    case adjacent(FileItem)
    case groupRoot
}

enum FileBrowserReturnResolver {
    static func resolve(
        targetPath: String,
        wasFolder: Bool,
        previousItems: [FileItem],
        updatedItems: [FileItem]
    ) -> FileBrowserReturnResolution {
        if let exact = updatedItems.first(where: { $0.path == targetPath }) {
            return .exact(exact)
        }
        let updatedGroup = updatedItems.filter { $0.isFolder == wasFolder }
        guard !updatedGroup.isEmpty else { return .groupRoot }
        let previousGroup = previousItems.filter { $0.isFolder == wasFolder }
        let oldIndex = previousGroup.firstIndex(where: { $0.path == targetPath }) ?? 0
        return .adjacent(updatedGroup[min(oldIndex, updatedGroup.count - 1)])
    }
}

@MainActor
final class FileBrowserPreferences: ObservableObject {
    static let shared = FileBrowserPreferences()
    private let defaults: UserDefaults

    @Published var sort: FileBrowserSort {
        didSet { if sort != oldValue { defaults.set(sort.rawValue, forKey: "devices.files.sort") } }
    }
    @Published var sortAscending: Bool {
        didSet { if sortAscending != oldValue { defaults.set(sortAscending, forKey: "devices.files.sort.ascending") } }
    }
    @Published var showsSystemItems: Bool {
        didSet { if showsSystemItems != oldValue { defaults.set(showsSystemItems, forKey: "devices.files.showSystemItems") } }
    }
    @Published var viewMode: FileBrowserViewMode {
        didSet { if viewMode != oldValue { defaults.set(viewMode.rawValue, forKey: "devices.files.view_mode") } }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.sort = defaults.string(forKey: "devices.files.sort").flatMap(FileBrowserSort.init(rawValue:)) ?? .name
        self.sortAscending = defaults.object(forKey: "devices.files.sort.ascending") as? Bool ?? true
        self.showsSystemItems = defaults.object(forKey: "devices.files.showSystemItems") as? Bool ?? false
        self.viewMode = defaults.string(forKey: "devices.files.view_mode").flatMap(FileBrowserViewMode.init(rawValue:)) ?? .list
    }
}

enum FileBrowserTitleSearch {
    static func matches(_ query: String, title: String) -> Bool {
        if title.localizedCaseInsensitiveContains(query) { return true }
        let normalizedQuery = normalized(query)
        return !normalizedQuery.isEmpty && normalized(title).contains(normalizedQuery)
    }

    private static func normalized(_ title: String) -> String {
        title.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .split { !$0.isLetter && !$0.isNumber }
            .joined(separator: " ")
    }
}

struct FileBrowserView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let titleKey: LocalizedStringKey
    let items: [FileItem]
    let folderPath: String?
    @State private var query = ""
    @ObservedObject private var browserPreferences = FileBrowserPreferences.shared
    private var sort: FileBrowserSort {
        get { browserPreferences.sort }
        nonmutating set { browserPreferences.sort = newValue }
    }
    private var sortAscending: Bool {
        get { browserPreferences.sortAscending }
        nonmutating set { browserPreferences.sortAscending = newValue }
    }
    private var showsSystemItems: Bool {
        get { browserPreferences.showsSystemItems }
        nonmutating set { browserPreferences.showsSystemItems = newValue }
    }
    private var viewMode: FileBrowserViewMode {
        get { browserPreferences.viewMode }
        nonmutating set { browserPreferences.viewMode = newValue }
    }
    @State private var mediaFilter: FileBrowserMediaFilter = .all
    @StateObject private var loader = FolderBrowserLoader()
    @State private var retryRevision = 0
    @State private var detailFile: FileItem?
    @State private var showingCompactFile = false
    @State private var openedFolder: FileItem?
    @State private var showingFolderDestination = false
    @State private var returnAnchorPath: String?
    @State private var returnAnchorWasFolder = false
    @State private var lastAnchorSnapshot: [FileItem] = []
    @State private var returnNoticeKey: String?
    @State private var fileChangeDraft: FileBrowserChangeDraft?
    @State private var showsFileImporter = false
    @State private var uploadDestination: (path: String, sourceID: UUID)?
    @State private var showsFileImportError = false
    @State private var scrollRequest: (path: String, id: UUID)?
    @AccessibilityFocusState(for: .voiceOver) private var focusedFilePath: String?

    private struct LoadID: Equatable {
        let sourceID: UUID
        let folderPath: String?
        let retry: Int
    }
    private var isLoading: Bool { folderPath != nil && (loader.isLoading || loader.sourceID != dataStore.folderSourceID) }
    private var loadErrorKey: String? {
        loader.sourceID == dataStore.folderSourceID ? loader.errorKey : nil
    }

    init(titleKey: LocalizedStringKey, items: [FileItem], folderPath: String? = nil) {
        self.titleKey = titleKey
        self.items = items
        self.folderPath = folderPath
    }

    private var canManageFolder: Bool {
        guard let folderPath, DSMFileChange.validFolder(folderPath) else { return false }
        #if DEBUG
        if dataStore.suppliesOfflineFolderListings,
           ProcessInfo.processInfo.arguments.contains("--offline-ui-files-actions") { return true }
        #endif
        return connectionStore.dsmSession?.fileStationSID?.isEmpty == false
    }

    private var baseItems: [FileItem] {
        if folderPath == nil { return items }
        return loader.sourceID == dataStore.folderSourceID ? loader.items : []
    }

    private var itemsBeforeMediaFilter: [FileItem] {
        let shown = showsSystemItems ? baseItems : baseItems.filter { !FileBrowserSystemItems.isSystemItem(named: $0.name) }
        return sort.sorted(filteredItems(shown), ascending: sortAscending)
    }

    private var visibleItems: [FileItem] {
        FileBrowserMediaFilter.filtered(itemsBeforeMediaFilter, filter: mediaFilter)
    }

    private var gridFilteredItems: [FileItem] {
        visibleItems
    }

    var body: some View {
        NastartStackedPage { leadingWidth in
            HStack(alignment: .top, spacing: 0) {
                Group {
                    switch viewMode {
                    case .list: listBody(inline: leadingWidth != nil)
                    case .grid: gridBody(inline: leadingWidth != nil)
                    }
                }
                .frame(width: detailFile != nil && !showingCompactFile ? leadingWidth : nil)

                if leadingWidth != nil, let detailFile, !showingCompactFile {
                    VStack(spacing: 0) {
                        HStack {
                            Text("devices.files.detail").font(.headline.weight(.regular)).accessibilityAddTraits(.isHeader)
                            Spacer()
                            Button { closeInlineDetail() } label: {
                                Image(systemName: "xmark.circle")
                                    .font(.title3).frame(minWidth: 44, minHeight: 44)
                            }
                            .accessibilityLabel(Text("action.close"))
                            .accessibilityIdentifier("devices.files.stacked.close")
                        }
                        .padding(.horizontal, MediaInformationPageLayout.edge)
                        FilePreviewView(item: detailFile, embedded: true)
                            .id(detailFile.path)
                    }
                    .padding(.leading, MediaInformationPageLayout.stackedColumnSpacing / 2)
                }
            }
            .onChange(of: leadingWidth != nil) { hasColumns in
                if !hasColumns && detailFile != nil { showingCompactFile = true }
            }
        }
        .navigationDestination(isPresented: $showingCompactFile) {
            if let detailFile { FilePreviewView(item: detailFile) }
        }
        .navigationDestination(isPresented: $showingFolderDestination) {
            if let openedFolder {
                FileBrowserView(titleKey: LocalizedStringKey(openedFolder.name),
                                items: openedFolder.children, folderPath: openedFolder.path)
                    .id(openedFolder.path)
            }
        }
        .onChange(of: showingCompactFile) { isPresented in
            if !isPresented { closeInlineDetail() }
        }
        .onChange(of: showingFolderDestination) { isPresented in
            if !isPresented {
                openedFolder = nil
                restoreReturnAnchor()
            }
        }
        .onChange(of: viewMode) { _ in
            if let activePath = detailFile?.path ?? returnAnchorPath {
                scrollRequest = (activePath, UUID())
            }
        }
        .onChange(of: query) { newValue in
            if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               returnAnchorPath != nil, !showingFolderDestination {
                restoreReturnAnchor()
            }
        }
        .onChange(of: loader.items.map(\.path)) { _ in
            reconcileSelectionAndAnchor()
        }
        .onChange(of: dataStore.folderSourceID) { _ in
            reconcileSelectionAndAnchor()
        }
        .nastartPageTheme(continuousCanvas: true)
        .safeAreaInset(edge: .top, spacing: 0) {
            if (loadErrorKey != nil && !visibleItems.isEmpty) || returnNoticeKey != nil {
                VStack(spacing: 0) {
                    VStack(spacing: 8) {
                        if let loadErrorKey, !visibleItems.isEmpty {
                            partialFailureBanner(errorKey: loadErrorKey)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .nastartSurface()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        if let returnNoticeKey {
                            returnFallbackBanner(messageKey: returnNoticeKey)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .nastartSurface()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    Divider()
                }
                .background(AppTheme.groupedBackground)
            }
        }
        .navigationTitle(titleKey)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic),
                    prompt: Text("devices.files.search"))
        .onSubmit(of: .search) {
            guard let folderPath, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            let matches = filteredItems(baseItems)
            let depth = folderPath.split(separator: "/").count
            let operationID = loader.sourceID == dataStore.folderSourceID ? loader.listingOperationID : nil
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.dsm_api",
                messageKey: "diagnostics.files.folder_search", details: [
                    "folderOperationID": operationID ?? "unavailable",
                    "pathDepth": String(depth), "searchScope": "loadedFolder",
                    "loadedEntries": String(baseItems.count),
                    "matchedEntries": String(matches.count), "visibleMatches": String(visibleItems.count),
                    "loading": String(isLoading), "truncated": String(loader.isTruncated),
                    "listingFailed": String(loadErrorKey != nil)
                ])
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if canManageFolder {
                    Button {
                        prepareFileChange(.createFolder)
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    .accessibilityLabel(Text("devices.files.change.create"))
                    .accessibilityIdentifier("devices.files.change.create")
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewMode = viewMode.toggled
                    }
                } label: {
                    Image(systemName: viewMode.toggled.symbolName)
                }
                .accessibilityIdentifier("devices.files.view_mode.toggle")
                .accessibilityLabel(Text(viewMode.toggled.title))

                Menu {
                    if canManageFolder, let folderPath {
                        Button {
                            prepareFileChange(.createText)
                        } label: {
                            Label("devices.files.edit.create", systemImage: "doc.badge.plus")
                        }
                        .accessibilityIdentifier("devices.files.edit.create")
                        Button {
                            uploadDestination = (folderPath, dataStore.folderSourceID)
                            showsFileImporter = true
                        } label: {
                            Label("devices.files.upload.title", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("devices.files.upload.picker")
                    }
                    if folderPath != nil {
                        Button {
                            retryRevision += 1
                        } label: {
                            Label("action.refresh", systemImage: "arrow.clockwise")
                        }
                        .accessibilityIdentifier("devices.files.options.refresh")
                        Divider()
                    }
                    Picker("视图模式", selection: $browserPreferences.viewMode) {
                        ForEach(FileBrowserViewMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.symbolName).tag(mode)
                        }
                    }
                    Divider()
                    Picker("devices.files.sort", selection: $browserPreferences.sort) {
                        ForEach(FileBrowserSort.allCases) { option in
                            Label(LocalizedStringKey(option.titleKey), systemImage: option.symbolName).tag(option)
                        }
                    }
                    Menu {
                        ForEach(FileBrowserMediaFilter.allCases) { filter in
                            Button {
                                mediaFilter = filter
                            } label: {
                                if mediaFilter == filter {
                                    Label(filter.title, systemImage: "checkmark")
                                } else {
                                    Text(filter.title)
                                }
                            }
                            .accessibilityIdentifier("devices.files.filter.\(filter.rawValue)")
                        }
                    } label: {
                        Label("devices.files.filter", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityIdentifier("devices.files.options.filter")
                    Picker("devices.files.sort.direction", selection: $browserPreferences.sortAscending) {
                        Label("devices.files.sort.ascending", systemImage: "arrow.up").tag(true)
                        Label("devices.files.sort.descending", systemImage: "arrow.down").tag(false)
                    }
                    Text("devices.files.sort.folders_first")
                    Divider()
                    Toggle("devices.files.show_system", isOn: $browserPreferences.showsSystemItems)
                    if let folderPath {
                        Divider()
                        Text(folderPath)
                        Button {
                            UIPasteboard.general.string = folderPath
                        } label: {
                            Label("devices.files.copy_path", systemImage: "doc.on.doc")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("devices.files.options")
                .accessibilityLabel(Text("devices.files.options"))
            }
        }
        .fileImporter(isPresented: $showsFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            defer { uploadDestination = nil }
            switch result {
            case .success(let files):
                guard let destination = uploadDestination, !files.isEmpty else { return }
                fileChangeDraft = FileBrowserChangeDraft(folderPath: destination.path, sourceID: destination.sourceID,
                                                        action: .upload(files))
            case .failure:
                showsFileImportError = true
            }
        }
        .alert("devices.files.upload.unreadable", isPresented: $showsFileImportError) {
            Button("action.cancel", role: .cancel) {}
        }
        .sheet(item: $fileChangeDraft) { draft in
            FileBrowserChangeSheet(draft: draft, loadText: { item in
                try await dataStore.loadEditableDSMText(folderPath: draft.folderPath, item: item,
                    sourceID: draft.sourceID, using: connectionStore)
            }) { change in
                defer {
                    if draft.sourceID == dataStore.folderSourceID { retryRevision += 1 }
                }
                try await dataStore.changeDSMFile(folderPath: draft.folderPath, change: change,
                                                 sourceID: draft.sourceID, using: connectionStore)
            }
        }
        .task(id: LoadID(sourceID: dataStore.folderSourceID, folderPath: folderPath, retry: retryRevision)) {
            let needsRecoveryRetry = loader.sourceID == dataStore.folderSourceID && loader.needsRetry
            await loadFolder(forceRefresh: retryRevision > 0 || needsRecoveryRetry)
        }
        .refreshable { await loadFolder(forceRefresh: true) }
        .onDisappear { loader.invalidate() }
    }

    private func prepareFileChange(_ action: FileBrowserChangeDraft.Action) {
        guard canManageFolder, let folderPath else { return }
        fileChangeDraft = FileBrowserChangeDraft(folderPath: folderPath, sourceID: dataStore.folderSourceID, action: action)
    }

    @ViewBuilder
    private func fileChangeActions(for item: FileItem) -> some View {
        if canManageFolder, let folderPath, DSMFileChange.isDirectChild(item, of: folderPath) {
            Button {
                prepareFileChange(.rename(item))
            } label: {
                Label("devices.files.change.rename", systemImage: "pencil")
            }
            .accessibilityIdentifier("devices.files.change.rename")
            if !item.isFolder && DSMTextFormat.supports(item.name) {
                Button {
                    prepareFileChange(.editText(item))
                } label: {
                    Label("devices.files.edit.title", systemImage: "square.and.pencil")
                }
                .accessibilityIdentifier("devices.files.edit.open")
            }
            if !item.isFolder {
                Button(role: .destructive) {
                    prepareFileChange(.deleteFile(item))
                } label: {
                    Label("devices.files.change.delete", systemImage: "trash")
                }
                .accessibilityIdentifier("devices.files.change.delete")
            }
        }
    }

    private func listBody(inline: Bool) -> some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    if isLoading && visibleItems.isEmpty {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    }

                    ForEach(visibleItems) { item in
                        Button {
                            if item.isFolder {
                                openFolder(item, snapshot: visibleItems)
                            } else {
                                openFile(item, snapshot: visibleItems, inline: inline)
                            }
                        } label: {
                            HStack {
                                FileItemRow(item: item)
                                if inline && !item.isFolder && detailFile?.path == item.path {
                                    Image(systemName: "checkmark").accessibilityHidden(true)
                                } else if !inline || item.isFolder {
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                        .accessibilityHidden(true)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .id(item.path)
                        .accessibilityAddTraits(inline && !item.isFolder && detailFile?.path == item.path ? .isSelected : [])
                        .accessibilityFocused($focusedFilePath, equals: item.path)
                        .contextMenu { fileChangeActions(for: item) }
                    }

                    if let loadErrorKey, visibleItems.isEmpty {
                        errorStateView(errorKey: loadErrorKey)
                    }

                    if !isLoading && loader.needsRetry && loadErrorKey == nil {
                        Button("action.retry") { retryRevision += 1 }
                    }
                    if !isLoading && !loader.needsRetry && visibleItems.isEmpty && loadErrorKey == nil {
                        emptyStateView(forGridFilter: mediaFilter != .all && !itemsBeforeMediaFilter.isEmpty)
                    }
                } header: {
                    NastartSectionHeader40(title: folderPath == nil ? "devices.files.favorites" : "devices.resource.files", isFirstSection: true)
                } footer: {
                    if !isLoading && loader.isTruncated && folderPath != nil {
                        Text("devices.files.truncated")
                    }
                }.nastartListSection()
            }
            .nastartListTopMargin()
            .nastartPageList()
            .nastartStackedRoot()
            .scrollContentBackground(.hidden)
            .onChange(of: scrollRequest?.id) { _ in
                guard let target = scrollRequest?.path else { return }
                withAnimation {
                    proxy.scrollTo(target, anchor: .center)
                }
            }
        }
    }

    private func gridBody(inline: Bool) -> some View {
        let filtered = gridFilteredItems
        let folders = filtered.filter(\.isFolder)
        let files = filtered.filter { !$0.isFolder }
        let mediaCount = itemsBeforeMediaFilter.filter { $0.kind == .image || $0.kind == .video }.count
        let imageCount = itemsBeforeMediaFilter.filter { $0.kind == .image }.count
        let videoCount = itemsBeforeMediaFilter.filter { $0.kind == .video }.count
        let gridColumns = Array(
            repeating: GridItem(.flexible(), spacing: 6),
            count: horizontalSizeClass == .compact ? 4 : 6
        )
        let folderColumns = Array(
            repeating: GridItem(.flexible(), spacing: 10),
            count: horizontalSizeClass == .compact ? 2 : 3
        )

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if mediaCount > 0 || mediaFilter != .all {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(FileBrowserMediaFilter.allCases) { filter in
                                    Button {
                                        mediaFilter = filter
                                    } label: {
                                        Text(filter.title)
                                            .nastartTextRole(.helperStatus, weight: .medium)
                                            .padding(.horizontal, 14)
                                            .frame(minHeight: AppTheme.smallCapsuleHeight)
                                            .background {
                                                if mediaFilter == filter {
                                                    AppTheme.accent
                                                } else {
                                                    NastartSurfaceBackground()
                                                }
                                            }
                                            .clipShape(Capsule())
                                            .overlay {
                                                Capsule()
                                                    .stroke(mediaFilter == filter ? AppTheme.accent : AppTheme.hairline, lineWidth: 0.75)
                                            }
                                            .foregroundStyle(mediaFilter == filter ? .white : .primary)
                                            .frame(minHeight: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(mediaFilter == filter ? .isSelected : [])
                                }
                            }
                        }
                        if mediaCount > 0 {
                            Text("\(imageCount) 张照片 · \(videoCount) 段视频")
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("devices.files.mediaCount")
                        }
                    }

                    if isLoading && visibleItems.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: 160)
                    } else if let loadErrorKey, visibleItems.isEmpty {
                        errorStateView(errorKey: loadErrorKey)
                            .nastartSurface()
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else if filtered.isEmpty {
                        emptyStateView(forGridFilter: mediaFilter != .all && !itemsBeforeMediaFilter.isEmpty)
                            .nastartSurface()
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        if !folders.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("目录（\(folders.count)）")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DeviceInformationStyle.note)
                                LazyVGrid(columns: folderColumns, spacing: 10) {
                                    ForEach(folders) { folder in
                                        Button {
                                            openFolder(folder, snapshot: filtered)
                                        } label: {
                                            HStack(spacing: 10) {
                                                Image(systemName: "folder.fill")
                                                    .font(.title3)
                                                    .foregroundStyle(.yellow)
                                                Text(folder.name)
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                Spacer(minLength: 4)
                                                Image(systemName: "chevron.right")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.tertiary)
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 10)
                                            .nastartSurface()
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        }
                                        .buttonStyle(.plain)
                                        .id(folder.path)
                                        .accessibilityFocused($focusedFilePath, equals: folder.path)
                                        .contextMenu { fileChangeActions(for: folder) }
                                    }
                                }
                            }
                        }

                        if !files.isEmpty {
                            LazyVGrid(columns: gridColumns, spacing: 6) {
                                ForEach(files) { file in
                                    Button {
                                        openFile(file, snapshot: filtered, inline: inline)
                                    } label: {
                                        FileGridThumbnailCell(item: file)
                                            .overlay(alignment: .topTrailing) {
                                                if inline && detailFile?.path == file.path {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .padding(6).accessibilityHidden(true)
                                                }
                                            }
                                    }
                                    .buttonStyle(.plain)
                                    .id(file.path)
                                    .accessibilityAddTraits(inline && detailFile?.path == file.path ? .isSelected : [])
                                    .accessibilityFocused($focusedFilePath, equals: file.path)
                                    .contextMenu { fileChangeActions(for: file) }
                                }
                            }
                        }
                    }

                    if !isLoading && loader.needsRetry && loadErrorKey == nil {
                        Button("action.retry") { retryRevision += 1 }
                            .buttonStyle(.bordered)
                    }

                    if !isLoading && loader.isTruncated && folderPath != nil {
                        Text("devices.files.truncated")
                            .font(.caption)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                }
                .nastartPageContent()
                .padding(.vertical, 12)
            }
            .onChange(of: scrollRequest?.id) { _ in
                guard let target = scrollRequest?.path else { return }
                withAnimation {
                    proxy.scrollTo(target, anchor: .center)
                }
            }
        }
    }

    private func openFile(_ item: FileItem, snapshot: [FileItem], inline: Bool) {
        returnNoticeKey = nil
        returnAnchorPath = item.path
        returnAnchorWasFolder = false
        lastAnchorSnapshot = snapshot
        detailFile = item
        if !inline {
            showingCompactFile = true
        }
    }

    private func openFolder(_ folder: FileItem, snapshot: [FileItem]) {
        returnNoticeKey = nil
        returnAnchorPath = folder.path
        returnAnchorWasFolder = true
        lastAnchorSnapshot = snapshot
        openedFolder = folder
        showingFolderDestination = true
    }

    private func closeInlineDetail() {
        if let path = detailFile?.path {
            returnAnchorPath = path
            returnAnchorWasFolder = false
        }
        detailFile = nil
        restoreReturnAnchor()
    }

    private var currentDisplayedItems: [FileItem] {
        viewMode == .grid ? gridFilteredItems : visibleItems
    }

    private func restoreReturnAnchor() {
        guard let targetPath = returnAnchorPath else { return }
        switch FileBrowserReturnResolver.resolve(
            targetPath: targetPath,
            wasFolder: returnAnchorWasFolder,
            previousItems: lastAnchorSnapshot,
            updatedItems: currentDisplayedItems
        ) {
        case .exact(let item):
            returnAnchorPath = item.path
            focusedFilePath = item.path
            scrollRequest = (item.path, UUID())
        case .adjacent(let fallback):
            returnAnchorPath = fallback.path
            focusedFilePath = fallback.path
            scrollRequest = (fallback.path, UUID())
            returnNoticeKey = "devices.files.item_missing_fallback"
        case .groupRoot:
            returnAnchorPath = nil
            focusedFilePath = nil
            returnNoticeKey = "devices.files.item_missing_group_root"
        }
    }

    private func reconcileSelectionAndAnchor() {
        guard !isLoading else { return }
        if let active = detailFile {
            if let matched = visibleItems.first(where: { $0.path == active.path }) {
                detailFile = matched
                returnAnchorPath = matched.path
                lastAnchorSnapshot = currentDisplayedItems
                return
            }
            detailFile = nil
            showingCompactFile = false
            restoreReturnAnchor()
            return
        }
        if !showingFolderDestination, returnAnchorPath != nil {
            restoreReturnAnchor()
        }
    }

    private func partialFailureBanner(errorKey: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    partialFailureIcon
                    VStack(alignment: .leading, spacing: 2) {
                        partialFailureTitle
                        partialFailureDetail(errorKey: errorKey)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 8)
                partialFailureRetry
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    partialFailureIcon
                    partialFailureTitle
                }
                partialFailureDetail(errorKey: errorKey)
                partialFailureRetry
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("devices.files.partial_error")
    }

    private var partialFailureIcon: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
            .accessibilityHidden(true)
    }

    private var partialFailureTitle: some View {
        Text("devices.files.partial_error")
            .font(.subheadline.weight(.medium))
    }

    private func partialFailureDetail(errorKey: String) -> some View {
        Text(LocalizedStringKey(errorKey))
            .font(.caption)
            .foregroundStyle(DeviceInformationStyle.note)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var partialFailureRetry: some View {
        Button("action.retry") {
            retryRevision += 1
        }
        .buttonStyle(.bordered)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityIdentifier("devices.files.partial_retry")
    }

    private func returnFallbackBanner(messageKey: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle")
                .foregroundStyle(AppTheme.accent)
            Text(LocalizedStringKey(messageKey))
                .font(.caption)
                .foregroundStyle(DeviceInformationStyle.note)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button {
                returnNoticeKey = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DeviceInformationStyle.note)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("action.dismiss"))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("devices.files.return_notice")
    }

    private func errorStateView(errorKey: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.folder")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(LocalizedStringKey(errorKey))
                .font(.subheadline)
                .foregroundStyle(DeviceInformationStyle.note)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("action.retry") {
                retryRevision += 1
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private func emptyStateView(forGridFilter: Bool) -> some View {
        let hasQuery = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if hasQuery {
            return NastartEmptyStateCard(
                symbol: "magnifyingglass",
                title: "devices.files.search.empty.title",
                message: mediaFilter != .all || sort != .name
                    ? "devices.files.search.empty.clear_keep"
                    : "devices.files.search.empty",
                actionTitle: "devices.files.search.clear",
                actionIdentifier: "devices.files.search.clear"
            ) {
                query = ""
            }
        } else if forGridFilter {
            return NastartEmptyStateCard(
                symbol: "line.3.horizontal.decrease.circle",
                title: "devices.files.filter.empty.title",
                message: "devices.files.filter.empty",
                actionTitle: "devices.files.filter.reset",
                actionIdentifier: "devices.files.filter.reset"
            ) {
                mediaFilter = .all
            }
        } else {
            return NastartEmptyStateCard(
                symbol: "tray",
                title: "devices.files.empty.title",
                message: "devices.files.empty.subtitle",
                actionTitle: folderPath != nil ? "action.refresh" : nil,
                actionIdentifier: folderPath != nil ? "devices.files.empty.refresh" : nil,
                action: folderPath != nil ? { retryRevision += 1 } : nil
            )
        }
    }

    private func filteredItems(_ items: [FileItem]) -> [FileItem] {
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedQuery.isEmpty else { return items }
        return items.filter {
            FileBrowserTitleSearch.matches(normalizedQuery, title: $0.name)
                || ($0.subtitle != $0.path && $0.subtitle.localizedCaseInsensitiveContains(normalizedQuery))
        }
    }

    @MainActor
    private func loadFolder(forceRefresh: Bool) async {
        guard let folderPath else { return }
        let sourceID = dataStore.folderSourceID
        await loader.loadListing(sourceID: sourceID, forceRefresh: forceRefresh,
                                 isConnected: {
            #if DEBUG
            if dataStore.suppliesOfflineFolderListings { return true }
            #endif
            return connectionStore.dsmSession != nil
        }) {
            var listing = try await dataStore.loadFolderListing(
                path: folderPath,
                forceRefresh: forceRefresh,
                using: connectionStore
            )
            try Task.checkCancellation()
            guard sourceID == dataStore.folderSourceID else { throw CancellationError() }
            if !forceRefresh, folderPath == "/", listing.items.isEmpty, let session = connectionStore.dsmSession {
                // Only refresh the empty root snapshot, not empty subfolders.
                _ = await dataStore.refreshDSM(session: session, useAgent: connectionStore.usesAgent)
                try Task.checkCancellation()
                guard sourceID == dataStore.folderSourceID else { throw CancellationError() }
                listing = try await dataStore.loadFolderListing(
                    path: folderPath,
                    forceRefresh: true,
                    using: connectionStore
                )
                try Task.checkCancellation()
                guard sourceID == dataStore.folderSourceID else { throw CancellationError() }
            }
            if listing.items.isEmpty, folderPath == "/", dataStore.folderSnapshotMatchesSource, !dataStore.files.isEmpty {
                listing = DSMFolderListing(items: dataStore.files, isTruncated: false)
            }
            return listing
        }
    }
}

private struct FileBrowserChangeDraft: Identifiable {
    enum Action {
        case createFolder
        case upload([URL])
        case createText
        case editText(FileItem)
        case rename(FileItem)
        case deleteFile(FileItem)

        var title: LocalizedStringKey {
            switch self {
            case .createFolder: "devices.files.change.create"
            case .upload: "devices.files.upload.title"
            case .createText: "devices.files.edit.create"
            case .editText: "devices.files.edit.title"
            case .rename: "devices.files.change.rename"
            case .deleteFile: "devices.files.change.delete"
            }
        }
    }

    let id = UUID()
    let folderPath: String
    let sourceID: UUID
    let action: Action
}

private struct FileBrowserChangeSheet: View {
    @Environment(\.dismiss) private var dismiss
    let draft: FileBrowserChangeDraft
    let loadText: (FileItem) async throws -> Data
    let submit: (DSMFileChange) async throws -> Void
    @State private var name: String
    @State private var isSubmitting = false
    @State private var message: String?
    @State private var requiresReview = false
    @State private var submission: Task<Void, Never>?
    @State private var text = ""
    @State private var format = DSMTextFormat.txt
    @State private var original: Data?
    @State private var initialText = ""
    @State private var showsDiscard = false
    @State private var uploadResults: [String] = []
    @State private var showsConflictRecovery = false
    @State private var copyName = ""
    @State private var copiedDraftFeedback = false
    @State private var textLoadAttempt = 0
    @State private var canRetryTextLoad = false

    init(draft: FileBrowserChangeDraft, loadText: @escaping (FileItem) async throws -> Data,
         submit: @escaping (DSMFileChange) async throws -> Void) {
        self.draft = draft
        self.loadText = loadText
        self.submit = submit
        if case .rename(let item) = draft.action { _name = State(initialValue: item.name) }
        else { _name = State(initialValue: "") }
    }

    private var proposedChange: DSMFileChange? {
        switch draft.action {
        case .createFolder:
            return DSMFileChange.validName(name) ? .createFolder(name: name) : nil
        case .upload:
            return nil
        case .createText:
            let filename = DSMTextFormat.normalizedCreateName(name, format: format)
            return DSMFileChange.validName(name) && DSMFileChange.validName(filename) && textFits
                ? .createText(name: filename, text: text) : nil
        case .editText(let item):
            guard let original, textHasChanged, textFits else { return nil }
            return .editText(item: item, original: original, text: text)
        case .rename(let item):
            return DSMFileChange.validName(name) && name != item.name ? .rename(item: item, name: name) : nil
        case .deleteFile(let item):
            return .deleteFile(item: item)
        }
    }

    private var isDeleting: Bool {
        if case .deleteFile = draft.action { return true }
        return false
    }

    private var isUploadingFile: Bool {
        if case .upload = draft.action { return true }
        return false
    }

    private var isTextEditor: Bool {
        switch draft.action {
        case .createText, .editText: true
        default: false
        }
    }

    private var hasTextChanges: Bool {
        isTextEditor && (textHasChanged || (!name.isEmpty && original == nil))
    }

    private var textHasChanged: Bool { !text.utf8.elementsEqual(initialText.utf8) }

    private var showsTextInput: Bool {
        if case .createText = draft.action { return true }
        return original != nil
    }

    private var textFits: Bool { DSMTextFormat.fits(text, preservingBOMFrom: original) }

    private var conflictSourceName: String? {
        if case .editText(let item) = draft.action { return item.name }
        return nil
    }

    private var validCopyName: Bool {
        let trimmed = copyName.trimmingCharacters(in: .whitespacesAndNewlines)
        return DSMFileChange.validName(trimmed) && DSMTextFormat.supports(trimmed) && trimmed != conflictSourceName
    }

    private var canSaveCopy: Bool {
        showsConflictRecovery && conflictSourceName != nil && validCopyName && DSMTextFormat.fits(text)
    }

    private var canSubmit: Bool {
        if case .upload(let files) = draft.action { return !files.isEmpty }
        return proposedChange != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if case .deleteFile(let item) = draft.action {
                        Text(item.name)
                        Text("devices.files.change.delete_warning")
                            .foregroundStyle(.secondary)
                    } else if case .upload(let files) = draft.action {
                        ForEach(Array(files.enumerated()), id: \.offset) { entry in Text(verbatim: entry.element.lastPathComponent) }
                        Text("devices.files.upload.description").foregroundStyle(.secondary)
                    } else if case .editText(let item) = draft.action {
                        Text(verbatim: item.name)
                        if original == nil, message == nil { ProgressView("devices.files.edit.checking") }
                    } else {
                        TextField("devices.files.change.name", text: $name)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(isSubmitting)
                            .accessibilityIdentifier("devices.files.change.name")
                        if !name.isEmpty && !DSMFileChange.validName(name) {
                            Text("devices.files.change.invalid_name").foregroundStyle(.secondary)
                        }
                        if case .createText = draft.action {
                            Picker("devices.files.edit.format", selection: $format) {
                                ForEach(DSMTextFormat.allCases) { value in Text(verbatim: "." + value.rawValue).tag(value) }
                            }
                            .disabled(isSubmitting)
                        }
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if case .createText = draft.action {
                            Text("devices.files.edit.hint_custom_ext")
                        }
                        Text(draft.folderPath).monospaced()
                    }
                }
                if showsTextInput {
                    Section {
                        TextEditor(text: $text)
                            .font(.body.monospaced())
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .frame(minHeight: 180)
                            .disabled(isSubmitting || requiresReview)
                            .accessibilityLabel(Text("devices.files.edit.content"))
                            .accessibilityIdentifier("devices.files.edit.content")
                    } header: {
                        Text("devices.files.edit.content")
                    } footer: {
                        if !textFits { Text("devices.files.edit.unsupported") }
                    }
                }
                if isSubmitting {
                    if isUploadingFile { ProgressView("devices.files.upload.in_progress") }
                    else { ProgressView() }
                }
                if let errorMessage = message {
                    Text(errorMessage)
                        .accessibilityIdentifier("devices.files.change.error")
                    if canRetryTextLoad {
                        Button("action.retry") {
                            canRetryTextLoad = false
                            message = nil
                            textLoadAttempt += 1
                        }
                        .accessibilityIdentifier("devices.files.edit.retryLoad")
                    }
                }
                if showsConflictRecovery, conflictSourceName != nil {
                    Section {
                        Text("devices.files.edit.conflict_hint")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button {
                            UIPasteboard.general.string = text
                            copiedDraftFeedback = true
                        } label: {
                            Label(
                                copiedDraftFeedback ? "devices.files.copied" : "devices.files.edit.copy_draft",
                                systemImage: copiedDraftFeedback ? "checkmark" : "doc.on.doc"
                            )
                        }
                        .accessibilityIdentifier("devices.files.edit.copyDraft")
                        TextField("devices.files.edit.copy_name", text: $copyName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(isSubmitting)
                            .accessibilityIdentifier("devices.files.edit.copyName")
                        if !copyName.isEmpty && !validCopyName {
                            Text("devices.files.edit.copy_invalid_name").foregroundStyle(.secondary)
                        }
                        Button("devices.files.edit.save_copy", action: saveAsCopy)
                            .disabled(!canSaveCopy || isSubmitting)
                            .accessibilityIdentifier("devices.files.edit.saveCopy")
                    } header: {
                        Text("devices.files.edit.conflict_title")
                    }
                }
                if !uploadResults.isEmpty {
                    Section("devices.files.upload.results") {
                        ForEach(Array(uploadResults.enumerated()), id: \.offset) { entry in Text(verbatim: entry.element) }
                    }
                }
            }
            .navigationTitle(draft.action.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isSubmitting && isUploadingFile ? "devices.files.upload.cancel" : "action.cancel") {
                        if isSubmitting { submission?.cancel() }
                        else if hasTextChanges { showsDiscard = true }
                        else { dismiss() }
                    }
                    .disabled(isSubmitting && (!isUploadingFile || submission?.isCancelled == true))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isDeleting || isUploadingFile ? draft.action.title : LocalizedStringKey("devices.files.change.save"),
                           role: isDeleting ? .destructive : nil, action: save)
                        .disabled(!canSubmit || isSubmitting || requiresReview)
                        .accessibilityIdentifier("devices.files.change.confirm")
                }
            }
        }
        .interactiveDismissDisabled(isSubmitting || hasTextChanges)
        .confirmationDialog("devices.files.edit.discard", isPresented: $showsDiscard, titleVisibility: .visible) {
            Button("devices.files.edit.discard_action", role: .destructive) { dismiss() }
            Button("action.cancel", role: .cancel) {}
        }
        .task(id: textLoadAttempt) {
            guard case .editText(let item) = draft.action, original == nil else { return }
            do {
                let bytes = try await loadText(item)
                let content = try DSMTextFormat.decode(bytes)
                try Task.checkCancellation()
                initialText = content
                text = content
                original = bytes
            } catch {
                guard !Task.isCancelled else { return }
                message = displayMessage(error)
                if let failure = error as? URLError {
                    canRetryTextLoad = [.timedOut, .networkConnectionLost, .notConnectedToInternet,
                                        .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed].contains(failure.code)
                }
            }
        }
    }

    private func save() {
        guard canSubmit, !isSubmitting, !requiresReview else { return }
        isSubmitting = true
        message = nil
        submission = Task {
            defer {
                isSubmitting = false
                submission = nil
            }
            if case .upload(let files) = draft.action {
                await upload(files)
                return
            }
            guard let change = proposedChange else { return }
            do {
                try await submit(change)
                dismiss()
            } catch is CancellationError {
                if isTextEditor { message = NSLocalizedString("devices.files.change.unavailable", comment: "") }
                else { dismiss() }
            } catch let error as DSMFileChangeError {
                message = error.localizedDescription
                switch error {
                case .unconfirmed, .itemChanged:
                    requiresReview = true
                    if case .editText(let item) = draft.action {
                        showsConflictRecovery = true
                        if copyName.isEmpty {
                            copyName = DSMTextFormat.conflictCopyName(for: item.name)
                        }
                    }
                case .sourceChanged, .permissionDenied:
                    requiresReview = true
                default: break
                }
            } catch DSMClientError.apiFailed(let code) {
                message = displayMessage(DSMClientError.apiFailed(code: code))
            } catch {
                if Task.isCancelled && !isTextEditor { dismiss() }
                else { message = NSLocalizedString("devices.files.change.unavailable", comment: "") }
            }
        }
    }

    private func saveAsCopy() {
        guard canSaveCopy, !isSubmitting else { return }
        let targetName = copyName.trimmingCharacters(in: .whitespacesAndNewlines)
        isSubmitting = true
        message = nil
        submission = Task {
            defer {
                isSubmitting = false
                submission = nil
            }
            do {
                try await submit(.createText(name: targetName, text: text))
                dismiss()
            } catch is CancellationError {
                message = NSLocalizedString("devices.files.change.unavailable", comment: "")
            } catch let error as DSMFileChangeError {
                message = error.localizedDescription
            } catch DSMClientError.apiFailed(let code) {
                message = displayMessage(DSMClientError.apiFailed(code: code))
            } catch {
                message = NSLocalizedString("devices.files.change.unavailable", comment: "")
            }
        }
    }

    private func upload(_ files: [URL]) async {
        var successes = 0
        for file in files {
            guard !Task.isCancelled else { break }
            do {
                try await submit(.upload(file: file))
                successes += 1
                uploadResults.append(file.lastPathComponent + " — " + NSLocalizedString("devices.files.upload.done", comment: ""))
            } catch is CancellationError {
                break
            } catch {
                uploadResults.append(file.lastPathComponent + " — " + displayMessage(error))
                if let changeError = error as? DSMFileChangeError,
                   [.unconfirmed, .sourceChanged, .busy, .permissionDenied].contains(changeError) { break }
            }
        }
        if successes == files.count || (uploadResults.isEmpty && Task.isCancelled) {
            dismiss()
            return
        }
        requiresReview = true
        if uploadResults.count < files.count {
            message = NSLocalizedString("devices.files.upload.remaining", comment: "")
        }
    }

    private func displayMessage(_ error: Error) -> String {
        if let error = error as? DSMFileChangeError { return error.localizedDescription }
        if case DSMClientError.apiFailed(code: 119) = error {
            return NSLocalizedString("devices.files.session_required", comment: "")
        }
        if (error as? URLError)?.code == .timedOut {
            return NSLocalizedString("devices.files.edit.timeout", comment: "")
        }
        if case DSMClientError.apiFailed(let code) = error {
            return String(format: NSLocalizedString("devices.files.change.rejected", comment: ""), code.map(String.init) ?? "—")
        }
        return NSLocalizedString("devices.files.change.unavailable", comment: "")
    }
}

private struct FileMediaThumbnailView<Placeholder: View>: View {
    let item: FileItem
    @ViewBuilder let placeholder: () -> Placeholder
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var thumbnail: (id: ThumbnailID, image: CGImage)?

    private struct ThumbnailID: Equatable {
        let sourceID: UUID
        let path: String
        let modifiedAt: Date?
        let sizeBytes: Int64?
    }

    private var thumbnailID: ThumbnailID? {
        guard item.kind == .video || item.kind == .image else { return nil }
        return ThumbnailID(
            sourceID: dataStore.folderSourceID,
            path: item.path,
            modifiedAt: item.modifiedAt,
            sizeBytes: item.sizeBytes
        )
    }

    var body: some View {
        let request = thumbnailID
        Group {
            if let request, let thumbnail, thumbnail.id == request {
                Image(decorative: thumbnail.image, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: request) {
            guard let request, thumbnail?.id != request else { return }
            let image = await dataStore.loadFileThumbnail(item, sourceID: request.sourceID)
            guard !Task.isCancelled else { return }
            thumbnail = image.map { (request, $0) }
        }
        .onDisappear { thumbnail = nil }
    }
}

private struct FileGridThumbnailCell: View {
    let item: FileItem
    private static let videoBadgeHeight: CGFloat = 18
    private static let badgeInset: CGFloat = 5

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                FileMediaThumbnailView(item: item) {
                    ZStack {
                        NastartSurfaceBackground()
                        VStack(spacing: 2) {
                            Image(systemName: item.kind.symbolName)
                                .font(.title3.weight(.medium))
                                .foregroundStyle(item.kind == .video ? AppTheme.accent : .secondary)
                            if item.kind != .image {
                                Text(item.name)
                                    .font(.caption2)
                                    .foregroundStyle(DeviceInformationStyle.note)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 6)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                        .padding(.bottom, item.kind == .video ? Self.videoBadgeHeight + Self.badgeInset : 0)
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if item.kind == .video {
                    HStack(spacing: 3) {
                        Image(systemName: "play.fill")
                        Text(item.sizeText ?? "视频")
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .lineLimit(1)
                    .frame(height: Self.videoBadgeHeight)
                    .background(.black.opacity(0.72), in: Capsule())
                    .padding(Self.badgeInset)
                    .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 0.5)
            )
            .accessibilityLabel(Text(item.name))
            .accessibilityValue(Text(item.kind == .video ? item.sizeText ?? "" : ""))
    }
}

private struct FileItemRow: View {
    let item: FileItem
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: 12) {
            FileMediaThumbnailView(item: item) {
                Image(systemName: item.kind.symbolName)
                    .font(.title3)
                    .foregroundStyle(item.isFolder ? .yellow : .primary)
            }
            .frame(width: 36, height: 36)
            .clipped()
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                if item.subtitle != item.path {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                }
                if dynamicTypeSize.isAccessibilitySize, !item.isFolder, let sizeText = item.sizeText {
                    Text(sizeText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                if let modifiedAt = item.modifiedAt {
                    Text(modifiedAt, format: .dateTime.year().month().day().hour().minute())
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(DeviceInformationStyle.note)
                }
            }
            Spacer(minLength: 4)
            if !dynamicTypeSize.isAccessibilitySize, !item.isFolder, let sizeText = item.sizeText {
                Text(sizeText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(DeviceInformationStyle.note)
            }
        }
        .padding(.vertical, 3)
    }
}

private struct FilePreviewView: View {
    let item: FileItem
    var embedded = false
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @State private var externalMessageKey = "external.open_failed"
    @State private var showExternalHint = false
    @Environment(\.appPlaybackHost) private var playbackHost
    @ObservedObject private var browserPreferences = FileBrowserPreferences.shared
    private var fileSort: FileBrowserSort { browserPreferences.sort }
    private var fileSortAscending: Bool { browserPreferences.sortAscending }
    @ObservedObject private var resumeStore = LocalPlaybackResumeStore.shared
    private let usesGreenfieldPlayer = true
    @State private var greenfieldPlaybackRequest: GreenfieldPlaybackLaunchRequest?
    @State private var localPreview: LocalFilePreview?
    @StateObject private var preparation = PlaybackPreparation()
    private var isPreparingPreview: Bool { preparation.isPreparing }
    @State private var verifiedStreamLookup: Task<JellyfinMatchedFileStream.Match?, Never>?
    @State private var playsFromBeginning = false
    @State private var recordingIdentityTask: Task<String?, Never>?
    @State private var recordingResumeKey: String?
    @State private var externalPlaybackURL: URL?
    @State private var showExternalPicker = false
    @State private var externalSharePayload: FileExternalSharePayload?
    @State private var pendingExternalTarget: ExternalOpenTarget?
    @State private var pendingExternalShare = false
    @State private var showCredentialHandoffWarning = false
    @State private var changeDraft: FileBrowserChangeDraft?
    @State private var pendingEditAfterPreview = false
    @State private var localShareURL: FileExternalSharePayload?

    private var parentFolderPath: String {
        (item.path as NSString).deletingLastPathComponent
    }

    private var canManageItem: Bool {
        #if DEBUG
        if dataStore.suppliesOfflineFolderListings { return false }
        #endif
        return connectionStore.dsmSession?.fileStationSID?.isEmpty == false
            && DSMFileChange.validFolder(parentFolderPath)
            && DSMFileChange.isDirectChild(item, of: parentFolderPath)
    }

    private var hasLocalResumePosition: Bool {
        guard let key = localResumeKey else { return false }
        guard let entry = resumeStore.entry(for: key), entry.positionSeconds > 0 else { return false }
        return item.kind != .audio || AudioListResumePolicy.allowsResume(path: item.path, duration: entry.durationSeconds)
    }

    private var previewTitleKey: String {
        if usesGreenfieldPlayer, hasLocalResumePosition {
            return item.kind == .audio ? "audio.player.continue" : "media.continue.title"
        }
        return item.kind == .video || item.kind == .discImage ? "player.play" : "devices.files.preview"
    }

    private var localResumeKey: String? {
        guard let session = connectionStore.dsmSession else { return nil }
        if isTransportStreamRecording { return recordingResumeKey }
        return LocalPlaybackResumeStore.key(server: session.endpoints.primaryDomain ?? session.endpoints.publicAddress ?? session.endpoints.lanAddress ?? session.baseURL,
            account: session.account, path: item.path, byteLength: item.sizeBytes, modifiedAt: item.modifiedAt)
    }

    private var isTransportStreamRecording: Bool {
        item.kind == .video && ["ts", "m2ts", "mts"].contains((item.name as NSString).pathExtension.lowercased())
    }

    private func prepareRecordingIdentity() {
        guard isTransportStreamRecording, recordingIdentityTask == nil,
              let session = connectionStore.dsmSession else { return }
        let file = item
        recordingIdentityTask = Task {
            let key = await Self.fileResumeKey(file, session: session, warm: nil)
            guard !Task.isCancelled else { return nil }
            recordingResumeKey = key
            return key
        }
    }

    private static func fileResumeKey(_ file: FileItem, session: DSMSession, warm: Task<String?, Never>?) async -> String? {
        guard file.kind == .video || file.kind == .discImage || file.kind == .audio else { return nil }
        let server = session.endpoints.primaryDomain ?? session.endpoints.publicAddress
            ?? session.endpoints.lanAddress ?? session.baseURL
        guard file.kind == .video, ["ts", "m2ts", "mts"].contains((file.name as NSString).pathExtension.lowercased())
        else {
            return LocalPlaybackResumeStore.key(server: server, account: session.account, path: file.path,
                byteLength: file.sizeBytes, modifiedAt: file.modifiedAt)
        }
        if let warm { return await warm.value }
        guard let url = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
            candidates: session.fileStationOpenURLs(path: file.path),
            allowsSelfSignedCertificates: session.allowsSelfSignedCertificates,
            diagnosticStage: "recordingIdentity", timeout: 2,
            expectedContentLength: file.sizeBytes.flatMap(Int.init(exactly:)), allowsContentGrowth: true),
              !Task.isCancelled else { return nil }
        return await LocalPlaybackResumeStore.shared.prepareRecordingKey(
            server: server, account: session.account, path: file.path,
            byteLength: file.sizeBytes, modifiedAt: file.modifiedAt,
            readRange: { offset, count in
                await AuthenticatedMediaPlaybackResolver.recordingIdentityBytes(
                    url: url, offset: offset, count: count,
                    allowsSelfSignedCertificates: session.allowsSelfSignedCertificates,
                    minimumLength: file.sizeBytes ?? 0)
            })
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: item.kind.symbolName)
                        .font(.system(size: 44, weight: .regular))
                    Text(item.name)
                        .font(.title2.weight(embedded ? .regular : .bold))
                    Text(item.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                .padding(.vertical, 8)
            }.nastartListSection()

            Section {
                Button {
                    playsFromBeginning = false
                    previewFile()
                } label: {
                    if isPreparingPreview {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("devices.files.preparing_preview")
                        }
                    } else {
                        Label(LocalizedStringKey(previewTitleKey), systemImage: previewSymbolName)
                    }
                }
                .disabled(isPreparingPreview)
                if usesGreenfieldPlayer && (item.kind == .video || item.kind == .discImage || item.kind == .audio), hasLocalResumePosition {
                    Button {
                        playsFromBeginning = true
                        previewFile()
                    } label: {
                        Label("player.play_from_beginning", systemImage: PlaybackControlDesign.restartSymbol)
                    }
                    .disabled(isPreparingPreview)
                }
                if item.kind == .video || item.kind == .audio || item.kind == .discImage {
                    Button {
                        if externalPlaybackURL == nil {
                            externalPlaybackURL = authenticatedURL
                        }
                        if externalPlaybackURL != nil {
                            showExternalPicker = true
                        } else {
                            showFailure("devices.files.session_required")
                        }
                    } label: {
                        Label("devices.files.open_external", systemImage: "arrow.up.forward.app")
                    }
                    .disabled(isPreparingPreview)
                }
                if item.kind == .image || item.kind == .text || item.kind == .archive {
                    if canManageItem && DSMTextFormat.supports(item.name) {
                        Button {
                            openFileChange(.editText(item))
                        } label: {
                            Label("devices.files.edit.title", systemImage: "square.and.pencil")
                        }
                        .accessibilityIdentifier("devices.files.edit.open")
                        .disabled(isPreparingPreview)
                    } else if DSMTextFormat.supports(item.name),
                              let session = connectionStore.dsmSession, session.fileStationSID?.isEmpty != false {
                        Text("devices.files.edit.file_station_session_required")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("devices.files.edit.sessionUnavailable")
                    }
                    Button {
                        prepareLocalShare()
                    } label: {
                        Label("devices.files.share_or_open", systemImage: "square.and.arrow.up")
                    }
                    .disabled(isPreparingPreview)
                }
                if canManageItem && !item.isFolder {
                    Button {
                        openFileChange(.rename(item))
                    } label: {
                        Label("devices.files.change.rename", systemImage: "pencil")
                    }
                    .accessibilityIdentifier("devices.files.change.rename")
                    .disabled(isPreparingPreview)
                    Button(role: .destructive) {
                        openFileChange(.deleteFile(item))
                    } label: {
                        Label("devices.files.change.delete", systemImage: "trash")
                    }
                    .accessibilityIdentifier("devices.files.change.delete")
                    .disabled(isPreparingPreview)
                }
#if DEBUG
                if usesGreenfieldPlayer && item.kind == .video &&
                    ProcessInfo.processInfo.environment["NASTART_TEST_STATIC_HLS"] == "1" {
                    Button("静态 HLS 弱网测试") { prepareStaticHLSPlayback() }
                        .disabled(isPreparingPreview)
                }
#endif
            } header: {
                NastartSectionHeader40(title: "devices.files.actions")
            } footer: {
                if item.kind == .discImage {
                    Text("devices.files.iso_playback_hint")
                }
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .nastartPaneNavigationTitle("devices.files.detail", embedded: embedded)
        .onAppear { warmVerifiedStreamMatch(); prepareRecordingIdentity() }
        .onDisappear {
            preparation.cancel()
            verifiedStreamLookup?.cancel()
            verifiedStreamLookup = nil
            recordingIdentityTask?.cancel()
            recordingIdentityTask = nil
        }
        .alert(LocalizedStringKey(externalMessageKey), isPresented: $showExternalHint) {
            Button("action.ok", role: .cancel) {}
        }
        .greenfieldPlaybackCover(item: $greenfieldPlaybackRequest)
        .fullScreenCover(item: $localPreview, onDismiss: {
            if pendingEditAfterPreview {
                pendingEditAfterPreview = false
                openFileChange(.editText(item))
            }
        }) { preview in
            LocalFilePreviewScreen(
                preview: preview,
                onEdit: (canManageItem && !item.isFolder && DSMTextFormat.supports(item.name))
                    ? {
                        pendingEditAfterPreview = true
                        localPreview = nil
                    } : nil
            )
        }
        .sheet(item: $localShareURL, onDismiss: {
            if let url = localShareURL?.url {
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
        }) { payload in
            SystemShareView(items: [payload.url], includesVideoPlayers: false)
        }
        .sheet(item: $changeDraft) { draft in
            FileBrowserChangeSheet(
                draft: draft,
                loadText: { target in
                    try await dataStore.loadEditableDSMText(
                        folderPath: draft.folderPath,
                        item: target,
                        sourceID: draft.sourceID,
                        using: connectionStore
                    )
                },
                submit: { change in
                    try await dataStore.changeDSMFile(
                        folderPath: draft.folderPath,
                        change: change,
                        sourceID: draft.sourceID,
                        using: connectionStore
                    )
                }
            )
        }
        .confirmationDialog("service.external.title", isPresented: $showExternalPicker) {
            if showExternalPicker {
                ForEach(ExternalOpenTarget.installedPlayers) { target in
                    Button(target.displayName) { requestExternalOpen(target) }
                }
            }
            Button("external.other_apps") { requestExternalShare() }
            Button("action.cancel", role: .cancel) {}
        }
        .sheet(item: $externalSharePayload) { payload in
            SystemShareView(items: [payload.url], includesVideoPlayers: item.kind == .video)
        }
        .confirmationDialog(
            "external.credential_warning.title",
            isPresented: $showCredentialHandoffWarning,
            titleVisibility: .visible
        ) {
            Button("external.credential_warning.continue") {
                if let target = pendingExternalTarget {
                    openExternal(target)
                } else if pendingExternalShare, let externalPlaybackURL {
                    externalSharePayload = FileExternalSharePayload(url: externalPlaybackURL)
                }
                pendingExternalTarget = nil
                pendingExternalShare = false
            }
            Button("action.cancel", role: .cancel) {
                pendingExternalTarget = nil
                pendingExternalShare = false
            }
        } message: {
            Text("external.credential_warning.message")
        }
    }

    private func previewFile() {
        guard let url = authenticatedURL else {
            showFailure("devices.files.session_required")
            return
        }
        switch item.kind {
        case .video, .audio, .discImage:
            prepareFolderPlayback(from: url)
        case .image, .text, .archive:
            prepareLocalPreview(from: url)
        case .folder:
            break
        }
    }

#if DEBUG
    private func prepareStaticHLSPlayback() {
        preparation.start { preparationID in
            let request = await DebugStaticHLSFixture.makeRequest(source: .dsmFile)
            guard preparation.isCurrent(preparationID) else {
                request?.playbackTracker?.releasePreparedResources()
                return
            }
            guard let request else {
                showFailure("external.open_failed")
                return
            }
            PlayerOrientationController.prepareForPresentation(request.initialOrientationMode)
            greenfieldPlaybackRequest = request.greenfieldPlaybackLaunchRequest()
        }
    }
#endif

    @MainActor
    private func prepareFolderPlayback(from url: URL) {
        guard let session = connectionStore.dsmSession, let playbackHost else { return }
        let store = dataStore
        let sourceID = store.folderSourceID
        let greenfieldEnabled = usesGreenfieldPlayer
        let selected = item
        let sort = fileSort
        let ascending = fileSortAscending
        let fromBeginning = playsFromBeginning
        let warmMatch = verifiedStreamLookup
        let warmRecording = recordingIdentityTask
        let directory = (selected.path as NSString).deletingLastPathComponent
        preparation.start { preparationID in
            let siblings = try? await dataStore.loadFolder(path: directory)
            guard preparation.isCurrent(preparationID), dataStore.folderSourceID == sourceID else { return }

            var files = MediaPlaybackQueue.orderedFiles(siblings ?? [], sort: sort, ascending: ascending)
            if !files.contains(where: { $0.path == selected.path }) {
                files = MediaPlaybackQueue.orderedFiles(files + [selected], sort: sort, ascending: ascending)
            }
            var filesByID: [UUID: FileItem] = [:]
            var startingIndex = 0
            let requests = files.compactMap { file -> MediaPlaybackRequest? in
                guard let fileURL = file.path == selected.path ? url : session.fileStationOpenURL(path: file.path)
                else { return nil }
                if file.path == selected.path { startingIndex = filesByID.count }
                let content: MediaPlaybackContentKind = file.kind == .audio ? .audio
                    : (file.kind == .discImage ? .discImage : .video)
                let request = MediaPlaybackRequest(url: fileURL, title: file.name,
                    allowsSelfSignedCertificates: session.allowsSelfSignedCertificates
                        && fileURL.scheme?.lowercased() == "https",
                    source: .dsmFile, contentKind: content)
                filesByID[request.id] = file
                return request
            }
            let queue = MediaPlaybackQueue(requests: requests, startingIndex: startingIndex)
            // Queue transitions can run after the originating file detail is removed.
            @MainActor func prepareFile(_ descriptor: MediaPlaybackRequest, fromBeginning: Bool,
                initialPreparation: (owner: PlaybackPreparation, id: UUID)? = nil,
                warmMatch: Task<JellyfinMatchedFileStream.Match?, Never>? = nil,
                warmRecording: Task<String?, Never>? = nil,
                onResolvedURL: ((URL) -> Void)? = nil) async -> PreparedFolderPlayback? {
                let isCurrent: @MainActor () -> Bool = {
                    !Task.isCancelled && store.folderSourceID == sourceID
                        && (initialPreparation.map { $0.owner.isCurrent($0.id) } ?? true)
                }
                guard let file = filesByID[descriptor.id], isCurrent() else { return nil }
                let resumeKey = await Self.fileResumeKey(file, session: session, warm: warmRecording)
                guard isCurrent() else { return nil }
                if file.kind == .discImage {
                    return await Self.makeDiscImagePlayback(file, session: session, fallbackURL: descriptor.url,
                        playsFromBeginning: fromBeginning, resumeKey: resumeKey, isCurrent: isCurrent,
                        onResolvedURL: onResolvedURL)
                }
                return await Self.makeMediaPlayback(file, session: session, from: descriptor.url, siblings: siblings,
                    playsFromBeginning: fromBeginning, resumeKey: resumeKey,
                    jellyfinServices: store.services.filter(\.isJellyfin), greenfieldEnabled: greenfieldEnabled,
                    warmMatch: warmMatch, initialPreparation: initialPreparation, isCurrent: isCurrent)
            }
            guard let descriptor = queue.current,
                  let initial = await prepareFile(descriptor, fromBeginning: fromBeginning,
                    initialPreparation: (preparation, preparationID), warmMatch: warmMatch, warmRecording: warmRecording,
                    onResolvedURL: { externalPlaybackURL = $0 }) else {
                guard preparation.isCurrent(preparationID), dataStore.folderSourceID == sourceID else { return }
                if selected.kind == .discImage {
                    showExternalPicker = true
                } else {
                    showFailure("player.load_failed")
                }
                return
            }
            guard preparation.isCurrent(preparationID), dataStore.folderSourceID == sourceID else {
                initial.request.playbackTracker?.releasePreparedResources()
                return
            }
            playbackHost.open(FolderPlaybackSession(queue: queue, initial: initial, prepare: { descriptor, restart in
                await prepareFile(descriptor, fromBeginning: restart)
            }))
        }
    }

    private static func makeDiscImagePlayback(_ file: FileItem, session: DSMSession,
                                       fallbackURL: URL, playsFromBeginning: Bool, resumeKey: String?,
                                       isCurrent: @MainActor () -> Bool,
                                       onResolvedURL: ((URL) -> Void)?) async -> PreparedFolderPlayback? {
        let selectedURL = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
            candidates: session.fileStationOpenURLs(path: file.path),
            allowsSelfSignedCertificates: session.allowsSelfSignedCertificates,
            diagnosticStage: "dsmDiscImageRange"
        ) ?? fallbackURL
        guard isCurrent() else { return nil }
        onResolvedURL?(selectedURL)
        let traceID = String(UUID().uuidString.prefix(8))
        do {
            let isoCacheKey = ISOIndexCacheKey(
                sourceIdentity: "dsm|\(session.baseURL.host ?? "")|\(file.path)",
                fileSize: file.sizeBytes,
                modifiedAt: file.modifiedAt.map { String(Int64($0.timeIntervalSince1970)) }
            )
            let prepared = try await ISOPlaybackAdapter.prepare(
                sourceURL: selectedURL,
                allowsSelfSignedCertificates: session.allowsSelfSignedCertificates,
                playbackTraceID: traceID,
                cacheKey: isoCacheKey)
            guard isCurrent() else { ISOPlaybackAdapter.release(prepared.playbackURL); return nil }
            let request = MediaPlaybackRequest(
                url: prepared.playbackURL,
                title: file.name,
                source: .dsmFile,
                contentKind: .discImage,
                fileExtensionOverride: prepared.fileExtension,
                initialPosition: playsFromBeginning ? 0 : nil,
                initialOrientationMode: .landscape,
                isPrivateNetworkRoute: NetworkHostClassifier.isPrivate(selectedURL.host),
                playbackTracker: prepared.makePlaybackTracker(),
                externalHandoffResource: MediaPlaybackResource(
                    url: selectedURL,
                    fileExtensionOverride: "iso",
                    allowsSelfSignedCertificates: session.allowsSelfSignedCertificates
                ),
                playbackTraceID: traceID,
                localResumeKey: resumeKey
            )
            DiagnosticLogStore.shared.record(
                .info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.preview_stream_started",
                details: ["target": DiagnosticLogStore.redactedURL(selectedURL), "extension": "iso",
                          "mode": "builtInDiscImage", "selectedPath": prepared.selectedPath,
                          "titleCount": String(prepared.titleCount)])
            return PreparedFolderPlayback(request)
        } catch {
            DiagnosticLogStore.shared.record(
                .warning, categoryKey: "diagnostics.category.media", messageKey: "diagnostics.media.iso_failed",
                details: ["target": DiagnosticLogStore.redactedURL(selectedURL),
                          "error": String(describing: error), "fallback": "externalDiscImage"])
            return nil
        }
    }

    private func warmVerifiedStreamMatch() {
        guard usesGreenfieldPlayer, item.kind == .video,
              (item.sizeBytes ?? 0) >= 16 * 1024 * 1024 * 1024,
              PlaybackNetworkObserver.shared.snapshot().cacheKey != "wifi",
              verifiedStreamLookup == nil else { return }
        let file = item
        let services = dataStore.services.filter(\.isJellyfin)
        let session = connectionStore.dsmSession
        let store = dataStore
        verifiedStreamLookup = Task {
            let directory = (file.path as NSString).deletingLastPathComponent
            let siblings = try? await store.loadFolder(path: directory)
            return await JellyfinMatchedFileStream.resolve(
                file: file, services: services,
                siblingItems: siblings, dsmSession: session)
        }
    }

    private static func makeMediaPlayback(_ item: FileItem, session: DSMSession?, from url: URL,
                                   siblings siblingItems: [FileItem]?, playsFromBeginning: Bool,
                                   resumeKey playbackResumeKey: String?,
                                   jellyfinServices: [LaunchpadService], greenfieldEnabled: Bool,
                                   warmMatch: Task<JellyfinMatchedFileStream.Match?, Never>?,
                                   initialPreparation: (owner: PlaybackPreparation, id: UUID)?,
                                   isCurrent: @escaping @MainActor () -> Bool) async -> PreparedFolderPlayback? {
        let requestedAt = Date()
        let playbackTraceID = String(UUID().uuidString.prefix(8))
        let preparationStartedAt = ProcessInfo.processInfo.systemUptime
        // Bounded phase timing separates metadata/route waiting from decoder
        // startup without recording file paths, credentials or folder contents.
        func recordPhase(_ phase: String, result: String, startedAt: TimeInterval) {
#if DEBUG
            let now = ProcessInfo.processInfo.systemUptime
            DiagnosticLogStore.shared.record(.info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.playback_preparation_phase",
                details: ["phase": phase, "result": result,
                          "elapsedMs": String(Int(max(0, now - startedAt) * 1_000)),
                          "sinceRequestMs": String(Int(max(0, now - preparationStartedAt) * 1_000)),
                          "playbackTraceID": playbackTraceID])
#endif
        }
        func measured<T>(_ phase: String, operation: () async -> T) async -> T {
            let startedAt = ProcessInfo.processInfo.systemUptime
            recordPhase(phase, result: "started", startedAt: startedAt)
            let value = await operation()
            recordPhase(phase, result: Task.isCancelled ? "cancelled" : "completed", startedAt: startedAt)
            return value
        }
        let fileExtension = (item.name as NSString).pathExtension.lowercased()
        let candidates = session?.fileStationOpenURLs(path: item.path) ?? [url]
        let expectedContentLength = item.sizeBytes.flatMap { $0 > 0 ? Int(exactly: $0) : nil }
        // A transport-stream recording can grow after the directory snapshot.
        // Keep exact length checks for other files and reject TS truncation.
        let allowsContentGrowth = ["ts", "m2ts", "mts"].contains(fileExtension)
        let greenfieldRequested = greenfieldEnabled && item.kind == .video
        let lyricsItem = item.kind == .audio ? siblingItems?.first {
            ($0.name as NSString).pathExtension.lowercased() == "lrc"
                && ($0.name as NSString).deletingPathExtension.caseInsensitiveCompare(
                    (item.name as NSString).deletingPathExtension) == .orderedSame
        } : nil
        let lyricsURL = lyricsItem.flatMap { session?.fileStationOpenURL(path: $0.path) }
        let artworkItem = (item.kind == .audio && siblingItems != nil) ? siblingItems.flatMap { siblings in
            AudioFolderArtworkMatcher.bestMatchIndex(
                in: siblings,
                forTrackFilename: item.name,
                filename: { $0.name },
                isDirectory: { $0.isFolder }
            ).map { siblings[$0] }
        } : nil
        let artworkURL = artworkItem.flatMap { session?.fileStationOpenURL(path: $0.path) }
        async let sidecarSubtitle = measured("sidecarSubtitle") {
            await NASSubtitleAssetResolver.resolve(
                videoPath: item.path, videoName: item.name,
                session: session, siblingItems: siblingItems)
        }
        // A verified Jellyfin copy can supply a sustainable stream before
        // a large original repeatedly stalls on cellular.
        let fileNetwork = PlaybackNetworkObserver.shared.snapshot()
        let matchedStreamStartedAt = ProcessInfo.processInfo.systemUptime
        recordPhase("verifiedStreamMatch", result: "started", startedAt: matchedStreamStartedAt)
        let matchedStream: JellyfinMatchedFileStream.Match?
        if greenfieldRequested, fileNetwork.cacheKey != "wifi" {
            if let warm = await warmMatch?.value,
               Date().timeIntervalSince(warm.measuredAt) < 30 {
                matchedStream = warm
            } else {
                matchedStream = await JellyfinMatchedFileStream.resolve(
                    file: item, services: jellyfinServices,
                    siblingItems: siblingItems, dsmSession: session)
            }
        } else {
            matchedStream = nil
        }
        recordPhase("verifiedStreamMatch", result: matchedStream == nil ? "unavailable" : "matched",
                    startedAt: matchedStreamStartedAt)
        if let match = matchedStream,
           let sourceBitrate = match.sourceBitrate ?? match.durationSeconds.flatMap({ duration in
                duration > 0 ? Int(Double(item.sizeBytes ?? 0) * 8 / duration) : nil
           }),
           // The same verdict and rendition ceiling as the Jellyfin entry
           // on this network, with this lookup's probe as the evidence.
           let bitrate = JellyfinMatchedFileStream.startupRendition(
                sourceBitrate: sourceBitrate, probe: match.measuredCapacity,
                probeAge: Date().timeIntervalSince(match.measuredAt),
                networkBitrateCap: fileNetwork.bitrateCap),
           let selection = JellyfinMatchedFileStream.initialSelection(
                match: match,
                resume: playbackResumeKey.flatMap { LocalPlaybackResumeStore.shared.entry(for: $0) },
                playsFromBeginning: playsFromBeginning,
                externalSubtitleURL: (await sidecarSubtitle)?.playbackURL),
           let request = await JellyfinMatchedFileStream.playbackRequest(
                file: item, match: match, bitrate: bitrate,
                startSeconds: nil, initialPosition: selection.initialPosition,
                subtitleURL: selection.tracks.externalSubtitleURL,
                localResumeKey: playbackResumeKey, requestedAt: requestedAt,
                preferredAudioStreamIndex: selection.tracks.audioIndex,
                preferredSubtitleStreamIndex: selection.tracks.subtitleIndex,
                availableExternalSubtitleURL: (await sidecarSubtitle)?.playbackURL) {
            if let (owner, id) = initialPreparation {
                await owner.holdPreparedResultForDebugIfRequested(id, entry: "dsmMatchedHLS")
            }
            guard isCurrent() else {
                request.playbackTracker?.releasePreparedResources()
                AuthenticatedMediaStreamProxy.shared.unregister(request.url)
                return nil
            }
            DiagnosticLogStore.shared.record(.info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.preview_stream_started",
                details: ["transport": "verifiedJellyfinHLS", "bitrate": String(bitrate),
                          "sourceBitrate": String(sourceBitrate),
                          "probeCapacity": match.measuredCapacity.map(String.init) ?? "none",
                          "prepareMs": String(Int(Date().timeIntervalSince(requestedAt) * 1_000)),
                          "playbackTraceID": request.playbackTraceID ?? "-"])
            return PreparedFolderPlayback(request)
        }
        guard isCurrent() else { return nil }
        // Validate DSM's authenticated Range endpoint before passing it
        // to KSPlayer; a login/error JSON response is not a media stream.
        var matchingJellyfinOriginal: URL?
        let selectedURL: URL
        if greenfieldRequested {
            let localCandidates = candidates.filter { NetworkHostClassifier.isPrivate($0.host) }
            let remoteCandidates = candidates.filter { !NetworkHostClassifier.isPrivate($0.host) }
            let resolved = await PlaybackFileOriginalRouteSelection.resolve(
                publicFirst: PlaybackFileOriginalRouteSelection.prefersPublicFirst(
                    networkKey: PlaybackNetworkObserver.shared.snapshot().cacheKey,
                    remoteCandidates: remoteCandidates),
                isCurrent: isCurrent,
                local: {
                    // Both routes authenticate the same original file. A
                    // slow optional Jellyfin lookup must not delay a valid
                    // File Station Range response on the local network.
                    let winner = await PlaybackOriginalRouteRace.resolve(jellyfin: {
                        guard !Task.isCancelled, isCurrent() else { return nil }
                        let startedAt = ProcessInfo.processInfo.systemUptime
                        recordPhase("verifiedOriginalRoute", result: "started", startedAt: startedAt)
                        let matching = await JellyfinOriginalFileRouteResolver.resolve(
                            file: item, services: jellyfinServices, dsmSession: session)
                        recordPhase("verifiedOriginalRoute",
                                    result: Task.isCancelled ? "cancelled" : (matching == nil ? "unavailable" : "matched"),
                                    startedAt: startedAt)
                        return matching
                    }, fileStation: {
                        guard !Task.isCancelled, isCurrent() else { return nil }
                        let startedAt = ProcessInfo.processInfo.systemUptime
                        recordPhase("localRange", result: "started", startedAt: startedAt)
                        let localURL = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
                            candidates: localCandidates,
                            allowsSelfSignedCertificates: session?.allowsSelfSignedCertificates == true,
                            diagnosticStage: "dsmGreenfieldLANRange", timeout: 2,
                            expectedContentLength: expectedContentLength,
                            allowsContentGrowth: allowsContentGrowth)
                        recordPhase("localRange",
                                    result: Task.isCancelled ? "cancelled" : (localURL == nil ? "unavailable" : "validated"),
                                    startedAt: startedAt)
                        return localURL
                    })
                    guard !Task.isCancelled, isCurrent() else { return nil }
                    matchingJellyfinOriginal = winner?.source == .jellyfin ? winner?.url : nil
                    return winner?.url
                }, remote: {
                    let startedAt = ProcessInfo.processInfo.systemUptime
                    recordPhase("remoteRange", result: "started", startedAt: startedAt)
                    let remoteURL = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
                        candidates: remoteCandidates,
                        allowsSelfSignedCertificates: session?.allowsSelfSignedCertificates == true,
                        diagnosticStage: "dsmGreenfieldRange", timeout: 4,
                        expectedContentLength: expectedContentLength,
                        allowsContentGrowth: allowsContentGrowth)
                    recordPhase("remoteRange", result: remoteURL == nil ? "unavailable" : "validated",
                                startedAt: startedAt)
                    return remoteURL
                })
            guard let resolved else { return nil }
            selectedURL = resolved
        } else {
            selectedURL = candidates.first ?? url
        }
        guard isCurrent() else { return nil }
        let subtitleAsset = await sidecarSubtitle
        guard isCurrent() else { return nil }
        let isPrivateRoute = NetworkHostClassifier.isPrivate(selectedURL.host)
        // Greenfield/KSPlayer needs the authenticated local Range proxy
        // up front so DSM cookies, redirects, and Range behavior stay under
        // Nastart's control instead of being delegated to the renderer.
        let fallbackCandidates = candidates
        let fallbackUpstreamURL = selectedURL
        let fallbackFilename = item.name
        let fallbackAllowsSelfSigned = session?.allowsSelfSignedCertificates == true
        let fallbackSubtitleURL = subtitleAsset?.playbackURL
        let shouldPrepareLocalProxy = item.kind == .video
            && (greenfieldRequested
                || isPrivateRoute
                || NetworkHostClassifier.isLiteralAddress(selectedURL.host))
        let preparedProxyURL: URL?
        if shouldPrepareLocalProxy {
            preparedProxyURL = try? await AuthenticatedMediaStreamProxy.shared.registerOriginalStream(
                upstreamURL: selectedURL,
                filename: item.name,
                allowsSelfSignedCertificates: fallbackAllowsSelfSigned,
                usesGreenfieldPlayback: greenfieldRequested,
                playbackTraceID: playbackTraceID
            )
        } else {
            preparedProxyURL = nil
        }
        let playbackURL = preparedProxyURL ?? selectedURL
        let playbackUsesLocalProxy = preparedProxyURL != nil
        // Healthy Wi-Fi keeps the original route. Resolve and negotiate a
        // verified candidate only when the common downshift policy asks.
        let originalFallbackLoader = greenfieldRequested
            ? JellyfinMatchedFileStream.originalFallbackRequestLoader(
                file: item, sourceTraceID: playbackTraceID,
                networkKey: fileNetwork.cacheKey, subtitleURL: subtitleAsset?.playbackURL,
                localResumeKey: playbackResumeKey, resolveMatch: {
                    if let matchedStream,
                       Date().timeIntervalSince(matchedStream.measuredAt) < 30 {
                        return matchedStream
                    }
                    return await JellyfinMatchedFileStream.resolve(
                        file: item, services: jellyfinServices,
                        siblingItems: siblingItems, dsmSession: session)
                }) : nil
        let lease = preparedProxyURL.map { PlaybackProxyRouteLease(url: $0) }
        if let (owner, id) = initialPreparation {
            await owner.holdPreparedResultForDebugIfRequested(id, entry: "dsmOriginal")
        }
        guard isCurrent() else { return nil }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.files.preview_stream_started",
            details: [
                "target": DiagnosticLogStore.redactedURL(playbackURL),
                "extension": fileExtension.isEmpty ? "-" : fileExtension,
                "sidecarSubtitle": subtitleAsset == nil ? "none" : "normalizedUTF8",
                "selfSigned": session?.allowsSelfSignedCertificates == true ? "on" : "off",
                "transport": playbackUsesLocalProxy ? "localRangeProxy" : (selectedURL.scheme?.lowercased() ?? "-"),
                "upstream": DiagnosticLogStore.redactedURL(selectedURL),
                "fallbackTransport": item.kind == .video ? "lazyLocalRangeProxy" : "none",
                "greenfield": greenfieldRequested ? "on" : "off",
                "playbackTraceID": playbackTraceID,
                "upstreamSource": matchingJellyfinOriginal == nil ? "dsmFileStation" : "jellyfinVerifiedOriginal"
            ]
        )
        let audioBookmark = item.kind == .audio
            ? playbackResumeKey.flatMap { LocalPlaybackResumeStore.shared.entry(for: $0) } : nil
        let audioCanResume = AudioListResumePolicy.allowsResume(path: item.path, duration: audioBookmark?.durationSeconds)
        let audioResume = item.kind == .audio
            ? LocalPlaybackResumeStore.shared.initialTimeline(for: playbackResumeKey,
                playsFromBeginning: playsFromBeginning || !audioCanResume)
            : (initialPosition: playsFromBeginning ? Double?(0) : nil, durationSeconds: Double?(nil))
        let requestResumeKey: String? = switch item.kind {
        case .audio: audioCanResume || audioBookmark == nil ? playbackResumeKey : nil
        case .video: playbackResumeKey
        default: nil
        }
        let request = MediaPlaybackRequest(
            requestedAt: requestedAt,
            url: playbackURL,
            title: item.name,
            allowsSelfSignedCertificates: !playbackUsesLocalProxy
                && session?.allowsSelfSignedCertificates == true
                && selectedURL.scheme?.lowercased() == "https",
            source: .dsmFile,
            contentKind: item.kind == .audio ? .audio : .video,
            fileExtensionOverride: fileExtension.isEmpty ? nil : fileExtension,
            initialPosition: audioResume.initialPosition,
            externalSubtitleURL: subtitleAsset?.playbackURL,
            initialOrientationMode: item.kind == .video ? .landscape : .automatic,
            totalDurationSeconds: audioResume.durationSeconds,
            byteLength: item.sizeBytes,
            isPrivateNetworkRoute: isPrivateRoute,
            externalHandoffResource: MediaPlaybackResource(
                url: selectedURL,
                fileExtensionOverride: fileExtension.isEmpty ? nil : fileExtension,
                subtitleURL: subtitleAsset?.sourceURL,
                allowsSelfSignedCertificates: session?.allowsSelfSignedCertificates == true
                    && selectedURL.scheme?.lowercased() == "https"
            ),
            compatibilityFallbackResourceLoader: item.kind == .video
                ? { _ in
                    let resolvedFallbackURL = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
                        candidates: fallbackCandidates,
                        allowsSelfSignedCertificates: fallbackAllowsSelfSigned,
                        diagnosticStage: "dsmRangeFallback",
                        timeout: 3
                    ) ?? fallbackUpstreamURL
                    guard let proxyURL = try? await AuthenticatedMediaStreamProxy.shared.registerOriginalStream(
                        upstreamURL: resolvedFallbackURL,
                        filename: fallbackFilename,
                        allowsSelfSignedCertificates: fallbackAllowsSelfSigned,
                        usesGreenfieldPlayback: greenfieldRequested,
                        playbackTraceID: playbackTraceID
                    ) else {
                        return nil
                    }
                    return MediaPlaybackResource(
                        url: proxyURL,
                        fileExtensionOverride: fileExtension.isEmpty ? nil : fileExtension,
                        subtitleURL: fallbackSubtitleURL,
                        forcesSoftwareDecoding: true
                    )
                }
                : nil,
            compatibilityFallbackRequestLoader: originalFallbackLoader,
            playbackTraceID: playbackTraceID,
            audioLyricsURL: lyricsURL,
            audioArtworkURL: artworkURL,
            localResumeKey: requestResumeKey
        )
        return PreparedFolderPlayback(request, lease: lease)
    }

    private func prepareLocalPreview(from url: URL) {
        preparation.start { preparationID in
            do {
                let fileURL = try await AuthenticatedFilePreviewLoader.download(
                    from: url,
                    filename: item.name,
                    allowsSelfSignedCertificates: connectionStore.dsmSession?.allowsSelfSignedCertificates == true
                )
                await MainActor.run {
                    guard preparation.isCurrent(preparationID) else { return }
                    localPreview = LocalFilePreview(url: fileURL)
                }
            } catch {
                await MainActor.run {
                    guard preparation.isCurrent(preparationID) else { return }
                    showFailure("devices.files.preview_failed")
                }
            }
        }
    }

    private func openFileChange(_ action: FileBrowserChangeDraft.Action) {
        guard canManageItem else {
            showFailure("devices.files.session_required")
            return
        }
        changeDraft = FileBrowserChangeDraft(folderPath: parentFolderPath, sourceID: dataStore.folderSourceID, action: action)
    }

    private func prepareLocalShare() {
        guard let url = authenticatedURL else {
            showFailure("devices.files.session_required")
            return
        }
        preparation.start { preparationID in
            do {
                let fileURL = try await AuthenticatedFilePreviewLoader.download(
                    from: url,
                    filename: item.name,
                    allowsSelfSignedCertificates: connectionStore.dsmSession?.allowsSelfSignedCertificates == true
                )
                await MainActor.run {
                    guard preparation.isCurrent(preparationID) else { return }
                    localShareURL = FileExternalSharePayload(url: fileURL)
                }
            } catch {
                await MainActor.run {
                    guard preparation.isCurrent(preparationID) else { return }
                    showFailure("devices.files.preview_failed")
                }
            }
        }
    }

    private func showFailure(_ key: String) {
        externalMessageKey = key
        showExternalHint = true
    }

    private func requestExternalOpen(_ target: ExternalOpenTarget) {
        guard let externalPlaybackURL else {
            showFailure("external.open_failed")
            return
        }
        guard !externalRequest(for: externalPlaybackURL).containsSensitiveCredential else {
            pendingExternalTarget = target
            pendingExternalShare = false
            showCredentialHandoffWarning = true
            return
        }
        openExternal(target)
    }

    private func requestExternalShare() {
        guard let externalPlaybackURL else {
            showFailure("external.open_failed")
            return
        }
        guard !externalRequest(for: externalPlaybackURL).containsSensitiveCredential else {
            pendingExternalTarget = nil
            pendingExternalShare = true
            showCredentialHandoffWarning = true
            return
        }
        externalSharePayload = FileExternalSharePayload(url: externalPlaybackURL)
    }

    private func openExternal(_ target: ExternalOpenTarget) {
        guard let externalPlaybackURL,
              let targetURL = target.url(endpoint: externalPlaybackURL, filename: item.name) else {
            showFailure("external.open_failed")
            return
        }
        UIApplication.shared.open(targetURL, options: [:]) { accepted in
            guard !accepted else { return }
            DispatchQueue.main.async {
                externalSharePayload = FileExternalSharePayload(url: externalPlaybackURL)
            }
        }
    }

    private func externalRequest(for url: URL) -> MediaPlaybackRequest {
        MediaPlaybackRequest(
            url: url,
            title: item.name,
            source: .dsmFile,
            fileExtensionOverride: "iso",
            externalHandoffResource: MediaPlaybackResource(
                url: url,
                fileExtensionOverride: "iso"
            )
        )
    }

    private var authenticatedURL: URL? {
        connectionStore.dsmSession?.fileStationOpenURL(path: item.path)
    }

    private var previewSymbolName: String {
        item.kind == .video || item.kind == .audio || item.kind == .discImage
            ? "play.rectangle"
            : "doc.text.magnifyingglass"
    }
}

private struct FileExternalSharePayload: Identifiable {
    let id = UUID()
    let url: URL
}

private struct NASSubtitleAsset {
    let sourceURL: URL
    let playbackURL: URL
}

/// File Station does not expose sidecar subtitles as part of the video item.
/// Probe same-directory basename variants and normalize legacy Chinese
/// encodings before handing the subtitle to VLC. The original authenticated
/// URL remains available for external-player handoff.
private enum NASSubtitleAssetResolver {
    private static let sidecarExtensions = ["srt", "ass", "ssa", "vtt", "sub"]
    private static let maximumSubtitleBytes = 16 * 1024 * 1024

    static func resolve(
        videoPath: String,
        videoName: String,
        session: DSMSession?,
        siblingItems: [FileItem]? = nil
    ) async -> NASSubtitleAsset? {
        guard let session else { return nil }
        let basename = (videoName as NSString).deletingPathExtension
        guard !basename.isEmpty else { return nil }
        let directory = (videoPath as NSString).deletingLastPathComponent
        let suffixes = [
            "",
            ".zh", ".zh-cn", ".zh-tw", ".zh-hans", ".zh-hant",
            ".zh_cn", ".zh_tw", ".chs", ".cht", ".chi", ".sc", ".tc",
            ".简", ".繁", "-zh", "-chs", "-cht"
        ]
        var paths: [(path: String, name: String)] = []
        var seen = Set<String>()
        if let siblingItems {
            for item in siblingItems where !item.isFolder && sidecarExtensions.contains(
                (item.name as NSString).pathExtension.lowercased()
            ) && subtitleNameMatches(videoBaseName: basename, subtitleName: item.name) {
                guard seen.insert(item.path.lowercased()).inserted else { continue }
                paths.append((path: item.path, name: item.name))
            }
        }
        // When File Station returned a directory listing, it is authoritative.
        // Do not fan out dozens of 404 probes over a cellular route after the
        // directory has already proved that no matching sidecar exists.
        if siblingItems == nil {
            for suffix in suffixes {
                for fileExtension in sidecarExtensions {
                    let name = "\(basename)\(suffix).\(fileExtension)"
                    let path = directory == "." || directory.isEmpty ? "/\(name)" : "\(directory)/\(name)"
                    guard seen.insert(path.lowercased()).inserted else { continue }
                    paths.append((path, name))
                }
            }
        }

        return await withTaskGroup(of: NASSubtitleAsset?.self, returning: NASSubtitleAsset?.self) { group in
            for candidate in paths {
                group.addTask {
                    let urls = session.fileStationOpenURLs(path: candidate.path)
                    guard let sourceURL = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
                        candidates: urls,
                        allowsSelfSignedCertificates: session.allowsSelfSignedCertificates,
                        diagnosticStage: "dsmSidecarSubtitle",
                        timeout: 1.5
                    ) else {
                        return nil
                    }
                    return await normalize(
                        sourceURL: sourceURL,
                        filename: candidate.name,
                        allowsSelfSignedCertificates: session.allowsSelfSignedCertificates
                    )
                }
            }
            while let asset = await group.next() {
                if let asset {
                    group.cancelAll()
                    return asset
                }
            }
            return nil
        }
    }

    private static func subtitleNameMatches(videoBaseName: String, subtitleName: String) -> Bool {
        let video = normalizedName(videoBaseName)
        let subtitle = normalizedName((subtitleName as NSString).deletingPathExtension)
        guard !video.isEmpty, !subtitle.isEmpty else { return false }
        return subtitle == video
            || subtitle.hasPrefix(video + ".")
            || subtitle.hasPrefix(video + "_")
            || subtitle.hasPrefix(video + "-")
            || subtitle.hasPrefix(video + " ")
    }

    private static func normalizedName(_ value: String) -> String {
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private static func normalize(
        sourceURL: URL,
        filename: String,
        allowsSelfSignedCertificates: Bool
    ) async -> NASSubtitleAsset? {
        let delegate = FilePreviewTrustDelegate(
            trustedHost: sourceURL.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
                && sourceURL.scheme?.lowercased() == "https"
        )
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 8
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.allowsCellularAccess = true
        configuration.allowsExpensiveNetworkAccess = true
        configuration.waitsForConnectivity = true
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        var request = URLRequest(url: sourceURL)
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode),
                  data.count <= maximumSubtitleBytes,
                  let decoded = decode(data),
                  looksLikeSubtitle(decoded) else {
                return nil
            }
            let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Nastart/Subtitles", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let outputExtension = (filename as NSString).pathExtension.isEmpty
                ? "srt"
                : (filename as NSString).pathExtension
            let outputURL = directory.appendingPathComponent("\(UUID().uuidString).utf8.\(outputExtension)")
            guard let outputData = decoded
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
                .data(using: .utf8) else {
                return nil
            }
            try outputData.write(to: outputURL, options: .atomic)
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.subtitle_normalized",
                details: [
                    "source": DiagnosticLogStore.redactedURL(sourceURL),
                    "encoding": detectedEncoding(data),
                    "bytes": "\(data.count)"
                ]
            )
            return NASSubtitleAsset(sourceURL: sourceURL, playbackURL: outputURL)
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
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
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

    private static func looksLikeSubtitle(_ value: String) -> Bool {
        let text = value.lowercased()
        return text.contains("-->")
            || text.contains("[script info]")
            || text.contains("[v4+ styles]")
            || text.contains("{\\an")
    }
}

actor MediaPlaybackRouteCache {
    static let shared = MediaPlaybackRouteCache()

    private var entries: [String: (url: URL, validatedAt: Date)] = [:]

    func url(for key: String, candidates: [URL]) -> URL? {
        guard let entry = entries[key],
              Date().timeIntervalSince(entry.validatedAt) < 5 * 60,
              candidates.contains(entry.url) else {
            entries[key] = nil
            return nil
        }
        return entry.url
    }

    func store(_ url: URL, for key: String) {
        entries[key] = (url, Date())
    }
}

/// A large DSM file may be served more efficiently by the same NAS's
/// Jellyfin original endpoint. Keep the device-file identity and controls;
/// switch only the authenticated bytes, after checking server and file identity.
@MainActor
enum JellyfinOriginalFileRouteResolver {
    private struct Match {
        let itemID: String
        let sourceID: String?
        let container: String
        let path: String
    }

    static func resolve(file: FileItem, services: [LaunchpadService],
                        dsmSession: DSMSession?) async -> URL? {
        guard let size = file.sizeBytes, size >= 16 * 1024 * 1024 * 1024,
              let expectedLength = Int(exactly: size),
              let lanHost = dsmSession?.endpoints.lanAddress?.host,
              NetworkHostClassifier.isPrivate(lanHost) else { return nil }
        let endpoints = services.flatMap {
            JellyfinSessionEndpointPolicy.configuredEndpoints(for: $0, dsmBaseURL: dsmSession?.baseURL)
        }
        let restored = JellyfinSessionEndpointPolicy.candidates(from: endpoints).lazy
            .compactMap { candidate in
                KeychainStore.shared.loadJellyfinSession(endpoint: candidate).map {
                    (endpoint: candidate, session: $0)
                }
            }
            .first
        guard let restored else { return nil }
        let stored = restored.session
        let publicEndpoint = restored.endpoint
        guard let lanEndpoint = URL(string: "http://\(lanHost):8096"),
              let publicID = await publicServerID(at: publicEndpoint),
              let lanID = await publicServerID(at: lanEndpoint),
              publicID == lanID else { return nil }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 10
        configuration.waitsForConnectivity = false
        let client = JellyfinClient(
            configuration: .init(
                url: lanEndpoint,
                accessToken: stored.accessToken,
                client: "Nastart",
                deviceName: UIDevice.current.model,
                deviceID: JellyfinDeviceIdentity.persistentDeviceID,
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1"
            ), sessionConfiguration: configuration
        )
        var parameters = Paths.GetItemsParameters()
        parameters.userID = stored.userID
        parameters.isRecursive = true
        parameters.limit = 500
        parameters.fields = [.mediaSources, .path]
        parameters.includeItemTypes = [.movie, .episode, .video, .musicVideo]
        let items: [BaseItemDto]
        do {
            items = try await client.send(Paths.getItems(parameters: parameters)).value.items ?? []
        } catch {
            if JellyfinHTTPStatus.code(for: error) == 401 {
                DiagnosticLogStore.shared.record(.warning, categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.files.jellyfin_original_lookup",
                    details: ["stage": "originalRouteLookup", "httpStatus": "401",
                              "deviceIDPrefix": String(client.configuration.deviceID.prefix(8))])
            }
            return nil
        }
        let filename = file.name.lowercased()
        let matches: [Match] = items.flatMap { item in
            (item.mediaSources ?? []).compactMap { source -> Match? in
                guard let itemID = item.id,
                      let sourceSize = source.size, Int64(sourceSize) == size,
                      let path = source.path ?? item.path,
                      (path.replacingOccurrences(of: "\\", with: "/") as NSString)
                        .lastPathComponent.lowercased() == filename,
                      let container = (source.container ?? item.container)?
                        .split(separator: ",", maxSplits: 1).first.map(String.init),
                      !container.isEmpty else { return nil }
                return Match(itemID: itemID, sourceID: source.id,
                             container: container, path: path)
            }
        }
        let exactPathMatches = matches.filter {
            $0.path.replacingOccurrences(of: "\\", with: "/")
                .lowercased().hasSuffix(file.path.lowercased())
        }
        guard let match = (exactPathMatches.count == 1 ? exactPathMatches : matches).onlyElement else {
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "ambiguousOrUnavailable",
                          "sizeAndNameMatches": String(matches.count),
                          "exactPathMatches": String(exactPathMatches.count)])
            return nil
        }
        var streamParameters = Paths.GetVideoStreamByContainerParameters()
        streamParameters.isStatic = true
        streamParameters.mediaSourceID = match.sourceID
        guard let url = client.url(with: Paths.getVideoStreamByContainer(
            itemID: match.itemID, container: match.container,
            parameters: streamParameters), queryAPIKey: true),
            let validated = await AuthenticatedMediaPlaybackResolver.firstPlayableURL(
                candidates: [url], allowsSelfSignedCertificates: false,
                diagnosticStage: "dsmMatchedJellyfinOriginal", timeout: 3,
                expectedContentLength: expectedLength
            ) else { return nil }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.files.jellyfin_original_lookup",
            details: ["result": "verifiedOriginal", "identity": "sizeAndFilename",
                      "exactPath": exactPathMatches.count == 1 ? "yes" : "no"])
        return validated
    }

    private static func publicServerID(at endpoint: URL) async -> String? {
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else { return nil }
        let base = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.path = (base.isEmpty ? "" : "/\(base)") + "/System/Info/Public"
        components.query = nil
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return object["Id"] as? String
    }
}

/// A DSM file can use Jellyfin's lower bitrate stream only after the server
/// reports the same source file. The exact DSM path suffix, size, and filename
/// must identify one media source; title matching is never sufficient.
@MainActor
enum JellyfinMatchedFileStream {
    struct Match {
        let client: JellyfinClient
        let itemID: String
        let mediaSourceID: String
        let sourceBitrate: Int?
        let durationSeconds: Double?
        let measuredCapacity: Int?
        let measuredAt: Date
        var firstAudioStreamIndex: Int? = nil
        var mediaStreams: [MediaStream] = []
    }

    /// The rendition to start on instead of the original, or nil to play the
    /// original. The lookup's 1 MB probe is the only evidence here; like the
    /// Jellyfin entry's small probe it shows the route does at least that
    /// much, so the original is left only when the source is clearly beyond
    /// it. The rendition stays within the public ceiling for this network.
    nonisolated static func startupRendition(sourceBitrate: Int, probe: Int?, probeAge: TimeInterval,
                                             networkBitrateCap: Int?) -> Int? {
        let assessment = PlaybackRouteCapacityPolicy.assess(sustained: [], rendition: [],
            probe: probe.map { .init(bitrate: $0, age: max(probeAge, 0), boundsBothSides: false) })
        guard let capacity = assessment.capacity,
              PlaybackRouteDecisionPolicy.originalVerdict(
                sourceBitrate: sourceBitrate, assessment: assessment).prefersServerRendition else { return nil }
        let ceiling = PlaybackRouteDecisionPolicy.renditionCeiling(networkBitrateCap: networkBitrateCap)
        let rendition = PlaybackRouteDecisionPolicy.startupBitrate(
            capacity: capacity, ceiling: ceiling, unknownCapacityBitrate: ceiling)
        // The lowest rung is not a step down from a source already below it.
        return rendition < sourceBitrate ? rendition : nil
    }

    static func resolve(file: FileItem, services: [LaunchpadService],
                        siblingItems: [FileItem]?, dsmSession: DSMSession?) async -> Match? {
        guard let size = file.sizeBytes, size >= 16 * 1024 * 1024 * 1024 else { return nil }
        let rawEndpoints = services.flatMap { [$0.endpoint, $0.alternateEndpoint].compactMap { $0 } }
        let endpoints = services.flatMap {
            JellyfinSessionEndpointPolicy.configuredEndpoints(for: $0, dsmBaseURL: dsmSession?.baseURL)
        }
        let candidates = JellyfinSessionEndpointPolicy.candidates(from: endpoints)
        let sessions = candidates.compactMap { candidate in
            KeychainStore.shared.loadJellyfinSession(endpoint: candidate).map {
                (endpoint: candidate, session: $0)
            }
        }
        let selected = sessions.first(where: {
            !NetworkHostClassifier.isPrivate($0.endpoint.host)
        }) ?? sessions.first
        let rawSessionCount = rawEndpoints.filter {
            KeychainStore.shared.loadJellyfinSession(endpoint: $0) != nil
        }.count
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.files.jellyfin_original_lookup",
            details: ["result": "sessionCandidates", "serviceCount": String(services.count),
                      "candidateCount": String(candidates.count), "rawSessionCount": String(rawSessionCount),
                      "storedSessionCount": String(sessions.count),
                      "selectedPath": selected.map {
                          let path = $0.endpoint.path
                          return path.isEmpty || path == "/" ? "root"
                              : path == "/jellyfin" ? "jellyfin" : path == "/emby" ? "emby" : "custom"
                      } ?? "none"])
        guard let selected else {
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "noStoredJellyfinSession"])
            return nil
        }
        let stored = selected.session
        let endpoint = selected.endpoint
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 10
        configuration.waitsForConnectivity = false
        let client = JellyfinClient(configuration: .init(
            url: endpoint, accessToken: stored.accessToken, client: "Nastart",
            deviceName: UIDevice.current.model,
            deviceID: JellyfinDeviceIdentity.persistentDeviceID,
            version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1"
        ), sessionConfiguration: configuration)
        let playbackClient = JellyfinClient(configuration: client.configuration,
            sessionConfiguration: JellyfinPlaybackSessionPolicy.configuration())
        var parameters = Paths.GetItemsParameters()
        parameters.userID = stored.userID
        parameters.isRecursive = true
        parameters.limit = 200
        parameters.fields = [.mediaSources, .path]
        let pathLower = file.path.lowercased()
        let itemTypes: [BaseItemKind] = pathLower.contains("/movie/")
            ? [.movie]
            : pathLower.contains("/tv/") ? [.episode] : [.movie, .episode, .video, .musicVideo]
        parameters.includeItemTypes = itemTypes
        let probeTask = Task { () -> Int? in
            let started = ProcessInfo.processInfo.systemUptime
            let delegate = PlaybackBandwidthProbeDelegate()
            guard let data = try? await playbackClient.send(
                Paths.getBitrateTestBytes(size: 1024 * 1024), delegate: delegate).value,
                !Task.isCancelled, data.count == 1024 * 1024,
                let sample = delegate.sample(bytes: data.count,
                    totalSeconds: ProcessInfo.processInfo.systemUptime - started) else { return nil }
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "bandwidthProbe", "sampleBytes": String(data.count),
                          "measuredBitrate": String(sample.bitrate),
                          "measurementBasis": sample.usesNetworkBodyTiming ? "networkBody" : "totalRequest",
                          "totalMs": String(Int(sample.totalSeconds * 1000)),
                          "bodyMs": sample.bodySeconds.map { String(Int($0 * 1000)) } ?? "unknown"])
            return sample.usesNetworkBodyTiming ? sample.bitrate : nil
        }
        let parentName = ((file.path as NSString).deletingLastPathComponent as NSString)
            .lastPathComponent
        let folderName = parentName.replacingOccurrences(
            of: #"\s*\(\d{4}\)$"#, with: "", options: .regularExpression)
        let nfoName = await nfoTitle(siblingItems: siblingItems, dsmSession: dsmSession)
        let searchName = nfoName ?? folderName
        if itemTypes == [.movie], searchName.count >= 4 {
            parameters.searchTerm = searchName
        }
        func exactMatches(in items: [BaseItemDto]) -> [(String, String, Int?, Double?, Int?, [MediaStream])] {
            items.flatMap { item in
                (item.mediaSources ?? []).compactMap { source -> (String, String, Int?, Double?, Int?, [MediaStream])? in
                    guard let itemID = item.id, let sourceID = source.id,
                          let sourceSize = source.size, Int64(sourceSize) == size,
                          let path = source.path ?? item.path,
                          VerifiedFileIdentityPolicy.matches(
                            dsmPath: file.path, dsmSize: size,
                            jellyfinPath: path, jellyfinSize: Int64(sourceSize)) else { return nil }
                    return (itemID, sourceID, source.bitrate,
                            item.runTimeTicks.map { Double($0) / 10_000_000 },
                            source.mediaStreams?.first(where: { $0.type == .audio })?.index,
                            source.mediaStreams ?? [])
                }
            }
        }
        let lookup: VerifiedFileLookupPolicy.Outcome<BaseItemDto>
        do {
            lookup = try await VerifiedFileLookupPolicy.load(searchHint: parameters.searchTerm,
                fetch: { hint, startIndex in
                    var query = parameters
                    query.searchTerm = hint
                    query.startIndex = startIndex
                    let page = try await client.send(Paths.getItems(parameters: query)).value
                    return .init(items: page.items ?? [], totalCount: page.totalRecordCount)
                }, hasExactMatch: { !exactMatches(in: $0).isEmpty })
        } catch {
            probeTask.cancel()
            let nsError = error as NSError
            var details = ["result": "mediaLookupFailed",
                           "errorDomain": nsError.domain, "errorCode": String(nsError.code),
                           "target": DiagnosticLogStore.redactedURL(endpoint)]
            if let status = JellyfinHTTPStatus.code(for: error) {
                details["httpStatus"] = String(status)
                if status == 401 {
                    details["stage"] = "mediaLookup"
                    details["deviceIDPrefix"] = String(client.configuration.deviceID.prefix(8))
                }
            }
            DiagnosticLogStore.shared.record(.warning, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: details)
            return nil
        }
        let items = lookup.items
        let filename = file.name.lowercased()
        let sources = items.flatMap { $0.mediaSources ?? [] }
        let matchingSizes = sources.filter {
            $0.size.map { Int64($0) == size } == true
        }
        let matchingNames = matchingSizes.filter { source in
            source.path.map {
                ($0.replacingOccurrences(of: "\\", with: "/") as NSString)
                    .lastPathComponent.lowercased() == filename
            } == true
        }
        let matches = exactMatches(in: items)
        guard lookup.isComplete, matches.count == 1, let match = matches.first else {
            probeTask.cancel()
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "noUniqueExactFile", "exactPathMatches": String(matches.count),
                          "items": String(items.count), "sources": String(sources.count),
                          "sizeMatches": String(matchingSizes.count),
                          "nameMatches": String(matchingNames.count),
                          "movieFolder": pathLower.contains("/movie/") ? "yes" : "no",
                          "searchUsed": parameters.searchTerm == nil ? "no" : "yes",
                          "searchBroadened": lookup.broadenedSearch ? "yes" : "no",
                          "lookupComplete": lookup.isComplete ? "yes" : "no",
                          "searchSource": nfoName == nil ? "folder" : "nfo"])
            return nil
        }
        let capacity = await probeTask.value
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.files.jellyfin_original_lookup",
            details: ["result": "verifiedTranscodeSource", "identity": "parentTailSizeAndFilename",
                      "searchBroadened": lookup.broadenedSearch ? "yes" : "no",
                      "lookupComplete": "yes",
                      "measuredBitrate": capacity.map(String.init) ?? "unknown"])
        return Match(client: playbackClient, itemID: match.0, mediaSourceID: match.1,
                     sourceBitrate: match.2, durationSeconds: match.3,
                     measuredCapacity: capacity, measuredAt: Date(), firstAudioStreamIndex: match.4,
                     mediaStreams: match.5)
    }

    struct TrackSelection: Equatable {
        let audioIndex: Int
        let subtitleIndex: Int?
        let externalSubtitleURL: URL?
    }

    struct InitialSelection: Equatable {
        let tracks: TrackSelection
        let initialPosition: Double?
    }

    /// An initial HLS renderer's ordinal zero is not a source stream identity.
    /// Verify the saved selection before taking this shortcut, as we do for a
    /// runtime handoff. Otherwise leave preparation on the original-file path.
    static func initialSelection(match: Match, resume: LocalPlaybackResumeStore.Entry?,
                                 playsFromBeginning: Bool,
                                 externalSubtitleURL: URL?) -> InitialSelection? {
        guard let audio = resume?.audioTrackID ?? match.firstAudioStreamIndex else { return nil }
        let subtitle: Int?
        let external: URL?
        if let resume {
            if resume.subtitlesDisabled {
                subtitle = nil; external = nil
            } else if resume.subtitleTrackID == -2 {
                guard let externalSubtitleURL else { return nil }
                subtitle = nil; external = externalSubtitleURL
            } else {
                guard let savedSubtitle = resume.subtitleTrackID, savedSubtitle >= 0 else { return nil }
                subtitle = savedSubtitle; external = nil
            }
        } else {
            subtitle = nil; external = externalSubtitleURL
        }
        let state = MediaPlaybackRuntimeState(
            normalizedPosition: 0, positionSeconds: 0, playbackRate: 1,
            audioTrackOrdinal: nil, subtitleTrackOrdinal: subtitle == nil ? nil : 0,
            subtitlesDisabled: subtitle == nil && external == nil,
            subtitleSelectionKnown: true, orientationMode: .landscape,
            sourceAudioStreamIndex: audio, sourceSubtitleStreamIndex: subtitle,
            activeExternalSubtitleURL: external)
        guard let tracks = verifiedTracks(match: match, runtime: state) else { return nil }
        let position: Double?
        if playsFromBeginning {
            position = 0
        } else if let resume {
            guard resume.positionSeconds.isFinite, resume.positionSeconds >= 0,
                  let duration = match.durationSeconds, duration.isFinite, duration > 0,
                  resume.positionSeconds <= duration else { return nil }
            position = resume.positionSeconds / duration
        } else {
            position = nil
        }
        return InitialSelection(tracks: tracks, initialPosition: position)
    }

    static func verifiedTracks(match: Match, runtime: MediaPlaybackRuntimeState) -> TrackSelection? {
        guard runtime.subtitleSelectionKnown, let audio = runtime.sourceAudioStreamIndex,
              audio >= 0, match.mediaStreams.filter({ $0.index == audio }).count == 1,
              match.mediaStreams.first(where: { $0.index == audio })?.type == .audio else { return nil }
        if runtime.subtitlesDisabled {
            guard runtime.subtitleTrackOrdinal == nil, runtime.activeExternalSubtitleURL == nil else { return nil }
            return .init(audioIndex: audio, subtitleIndex: nil, externalSubtitleURL: nil)
        }
        if let external = runtime.activeExternalSubtitleURL {
            return .init(audioIndex: audio, subtitleIndex: nil, externalSubtitleURL: external)
        }
        guard let subtitle = runtime.sourceSubtitleStreamIndex, subtitle >= 0,
              match.mediaStreams.filter({ $0.index == subtitle }).count == 1,
              match.mediaStreams.filter({ $0.type == .subtitle && $0.index == subtitle
                  && $0.isExternal != true && $0.codec?.isEmpty == false }).count == 1 else { return nil }
        return .init(audioIndex: audio, subtitleIndex: subtitle, externalSubtitleURL: nil)
    }

    static func originalFallbackRequestLoader(
        file: FileItem, sourceTraceID: String, networkKey: String,
        subtitleURL: URL?, localResumeKey: String?,
        resolveMatch: @escaping () async -> Match?,
        prepareRequest: ((Match, Int, Double, TrackSelection) async -> MediaPlaybackRequest?)? = nil
    ) -> ((MediaPlaybackRuntimeState?) async -> MediaPlaybackRequest?)? {
        guard file.kind == .video, (file.sizeBytes ?? 0) >= 16 * 1024 * 1024 * 1024 else { return nil }
        return { runtime in
            guard !Task.isCancelled else { return nil }
            guard let runtime, let position = runtime.positionSeconds,
                  position.isFinite, position >= 0, runtime.subtitleSelectionKnown,
                  runtime.sourceAudioStreamIndex != nil,
                  runtime.subtitlesDisabled
                    ? (runtime.subtitleTrackOrdinal == nil && runtime.activeExternalSubtitleURL == nil)
                    : (runtime.activeExternalSubtitleURL != nil || runtime.sourceSubtitleStreamIndex != nil) else {
                recordTrackDecline(runtime, traceID: sourceTraceID, reason: "runtimeTracks")
                return nil
            }
            guard let match = await resolveMatch(), !Task.isCancelled else { return nil }
            guard let tracks = verifiedTracks(match: match, runtime: runtime) else {
                recordTrackDecline(runtime, traceID: sourceTraceID, reason: "unverifiedSourceTracks")
                return nil
            }
            let sourceBitrate = match.sourceBitrate.flatMap { $0 > 0 ? $0 : nil }
                ?? match.durationSeconds.flatMap { duration -> Int? in
                    guard duration.isFinite, duration > 0, let size = file.sizeBytes else { return nil }
                    let value = Double(size) * 8 / duration
                    return value.isFinite && value > 0 && value < Double(Int.max) ? Int(value) : nil
                }
            let observed = PlaybackRecentThroughputStore.shared.estimate(
                traceID: sourceTraceID, now: ProcessInfo.processInfo.systemUptime)
            let freshProbe = Date().timeIntervalSince(match.measuredAt) < 30 ? match.measuredCapacity : nil
            let capacity = PlaybackRouteDecisionPolicy.fallbackCapacity(live: observed, route: freshProbe)
            guard let sourceBitrate, let bitrate = PlaybackAdaptiveBitratePolicy.target(
                currentCeiling: sourceBitrate, capacity: capacity, networkKey: networkKey) else { return nil }
            let request: MediaPlaybackRequest?
            if let prepareRequest { request = await prepareRequest(match, bitrate, position, tracks) }
            else {
                request = await playbackRequest(file: file, match: match, bitrate: bitrate,
                    startSeconds: position, initialPosition: nil, subtitleURL: tracks.externalSubtitleURL,
                    localResumeKey: localResumeKey, preferredAudioStreamIndex: tracks.audioIndex,
                    preferredSubtitleStreamIndex: tracks.subtitleIndex,
                    availableExternalSubtitleURL: tracks.externalSubtitleURL ?? subtitleURL)
            }
            guard let request else { return nil }
            guard !Task.isCancelled else {
                request.playbackTracker?.releasePreparedResources()
                return nil
            }
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "originalFallbackPrepared", "bitrate": String(bitrate),
                          "audioStreamIndex": String(tracks.audioIndex),
                          "subtitleStreamIndex": tracks.subtitleIndex.map(String.init) ?? "-1",
                          "externalSubtitleActive": tracks.externalSubtitleURL == nil ? "no" : "yes",
                          "playbackTraceID": sourceTraceID])
            return request.applyingRuntimePreferences(runtime)
        }
    }

    private static func recordTrackDecline(_ runtime: MediaPlaybackRuntimeState?, traceID: String, reason: String) {
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.files.jellyfin_original_lookup",
            details: ["result": "originalFallbackUnavailable", "reason": reason,
                      "audioOrdinal": runtime?.audioTrackOrdinal.map(String.init) ?? "unknown",
                      "audioStreamIndex": runtime?.sourceAudioStreamIndex.map(String.init) ?? "unknown",
                      "subtitleOrdinal": runtime?.subtitleTrackOrdinal.map(String.init) ?? "none",
                      "subtitleStreamIndex": runtime?.sourceSubtitleStreamIndex.map(String.init) ?? "none",
                      "subtitleSelectionKnown": runtime?.subtitleSelectionKnown == true ? "yes" : "no",
                      "subtitlesDisabled": runtime?.subtitlesDisabled == true ? "yes" : "no",
                      "externalSubtitleActive": runtime?.activeExternalSubtitleURL == nil ? "no" : "yes",
                      "playbackTraceID": traceID])
    }

    static func negotiatedTracksMatch(url: URL, audioIndex: Int, subtitleIndex: Int?,
        negotiatedAudioIndex: Int? = nil, negotiatedSubtitleIndex: Int? = nil) -> Bool {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func values(_ name: String) -> [String] {
            items.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }.map { $0.value ?? "" }
        }
        guard values("AudioStreamIndex") == [String(audioIndex)],
              negotiatedAudioIndex == nil || negotiatedAudioIndex == audioIndex else { return false }
        let subtitles = values("SubtitleStreamIndex")
        if let subtitleIndex {
            return subtitles == [String(subtitleIndex)]
                && (negotiatedSubtitleIndex == nil || negotiatedSubtitleIndex == subtitleIndex)
                && values("SubtitleMethod").map { $0.lowercased() } == ["encode"]
        }
        guard negotiatedSubtitleIndex == nil || negotiatedSubtitleIndex == -1 else { return false }
        // Jellyfin StreamInfo.ToUrl deliberately omits SubtitleStreamIndex=-1.
        // Accept that form only when PlaybackInfo explicitly confirms Off;
        // an absent query on its own is never proof of the user's selection.
        return subtitles == ["-1"] || (subtitles.isEmpty && negotiatedSubtitleIndex == -1)
    }

    private static func queryIndex(_ name: String, in url: URL) -> String {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let values = items.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        guard values.count == 1, let value = values.first?.value, let index = Int(value) else {
            return values.isEmpty ? "none" : "invalidOrRepeated"
        }
        return String(index)
    }

    private static func nfoTitle(siblingItems: [FileItem]?,
                                 dsmSession: DSMSession?) async -> String? {
        guard let nfo = siblingItems?.first(where: {
            $0.name.lowercased() == "movie.nfo" && ($0.sizeBytes ?? 0) < 128 * 1024
        }), let url = dsmSession?.fileStationOpenURL(path: nfo.path),
            let local = try? await AuthenticatedFilePreviewLoader.download(
                from: url, filename: nfo.name,
                allowsSelfSignedCertificates: dsmSession?.allowsSelfSignedCertificates == true,
                timeoutInterval: 5)
        else { return nil }
        defer { try? FileManager.default.removeItem(at: local.deletingLastPathComponent()) }
        guard let xml = try? String(contentsOf: local, encoding: .utf8),
              let range = xml.range(of: #"<title>[^<]{2,120}</title>"#,
                                    options: [.regularExpression, .caseInsensitive])
        else { return nil }
        let title = String(xml[range]).replacingOccurrences(of: "<title>", with: "")
            .replacingOccurrences(of: "</title>", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }

    private struct PreparedStream {
        let url: URL
        let playSessionID: String?
    }

    private static func stopEncoding(match: Match, playSessionID: String?) {
        guard let playSessionID else { return }
        Task {
            _ = try? await match.client.send(Paths.stopEncodingProcess(
                deviceID: match.client.configuration.deviceID,
                playSessionID: playSessionID
            )).value
        }
    }

    static func playbackInfoRequest(for match: Match, bitrate: Int, startSeconds: Double?,
                                    preferredAudioStreamIndex: Int? = nil,
                                    preferredSubtitleStreamIndex: Int? = nil) -> PlaybackInfoDto {
        let size = GreenfieldQualityPolicy.maximumVideoSize(bitrate: bitrate)
        // A bitrate ceiling does not constrain the encoder's pixel workload.
        // Keep this verified-file HLS route on the same resolution ladder as
        // Jellyfin playback; the 20 Mbps rung otherwise negotiated 1440p.
        let profile = DeviceProfile(codecProfiles: [CodecProfile(codec: "h264", conditions: [
            ProfileCondition(condition: .lessThanEqual, isRequired: true,
                property: .width, value: String(size.width)),
            ProfileCondition(condition: .lessThanEqual, isRequired: true,
                property: .height, value: String(size.height))
        ], type: .video)], maxStreamingBitrate: bitrate,
            name: "Nastart Verified File HLS",
            subtitleProfiles: preferredSubtitleStreamIndex.flatMap { index in
                match.mediaStreams.first { $0.type == .subtitle && $0.index == index }?.codec
            }.map { [SubtitleProfile(format: $0, method: .encode)] },
            transcodingProfiles: [TranscodingProfile(
                protocol: .hls, audioCodec: "aac", container: "ts",
                context: .streaming, isBreakOnNonKeyFrames: true,
                maxAudioChannels: "8", minSegments: 1, segmentLength: 4,
                transcodeSeekInfo: .auto, type: .video, videoCodec: "h264")])
        var request = PlaybackInfoDto(allowAudioStreamCopy: false,
            allowVideoStreamCopy: false, deviceProfile: profile,
            enableDirectPlay: false, enableDirectStream: false,
            enableTranscoding: true, maxStreamingBitrate: bitrate,
            mediaSourceID: match.mediaSourceID,
            startTimeTicks: startSeconds.map { Int(max($0, 0) * 10_000_000) })
        if let preferredAudioStreamIndex {
            request.audioStreamIndex = preferredAudioStreamIndex
            request.subtitleStreamIndex = preferredSubtitleStreamIndex ?? -1
        }
        return request
    }

    private static func stream(for match: Match, bitrate: Int, startSeconds: Double?,
                               playbackTraceID: String, preferredAudioStreamIndex: Int? = nil,
                               preferredSubtitleStreamIndex: Int? = nil) async -> PreparedStream? {
        let request = playbackInfoRequest(for: match, bitrate: bitrate, startSeconds: startSeconds,
            preferredAudioStreamIndex: preferredAudioStreamIndex,
            preferredSubtitleStreamIndex: preferredSubtitleStreamIndex)
        let started = ProcessInfo.processInfo.systemUptime
        let response: PlaybackInfoResponse
        do {
            response = try await match.client.send(Paths.getPostedPlaybackInfo(
                itemID: match.itemID, parameters: nil, request)).value
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "playbackInfoPrepared", "bitrate": String(bitrate),
                          "requestedMaxWidth": String(GreenfieldQualityPolicy.maximumVideoSize(bitrate: bitrate).width),
                          "requestedMaxHeight": String(GreenfieldQualityPolicy.maximumVideoSize(bitrate: bitrate).height),
                          "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))])
        } catch {
            let error = error as NSError
            DiagnosticLogStore.shared.record(.warning, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "playbackInfoFailed", "errorDomain": error.domain,
                          "errorCode": String(error.code), "bitrate": String(bitrate),
                          "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))])
            return nil
        }
        guard let mediaSource = response.mediaSources?.first(where: { $0.id == match.mediaSourceID }),
              mediaSource.transcodingSubProtocol == .hls,
              let path = mediaSource.transcodingURL,
              let serverURL = match.client.url(path: path),
              var components = URLComponents(url: serverURL, resolvingAgainstBaseURL: false)
        else {
            stopEncoding(match: match, playSessionID: response.playSessionID)
            return nil
        }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.files.jellyfin_original_lookup",
            details: ["result": "negotiatedDimensions", "bitrate": String(bitrate),
                      "maxWidth": queryIndex("MaxWidth", in: serverURL),
                      "maxHeight": queryIndex("MaxHeight", in: serverURL),
                      "playbackTraceID": playbackTraceID])
        if let audio = preferredAudioStreamIndex,
           !negotiatedTracksMatch(url: serverURL, audioIndex: audio, subtitleIndex: preferredSubtitleStreamIndex,
                negotiatedAudioIndex: mediaSource.defaultAudioStreamIndex,
                negotiatedSubtitleIndex: mediaSource.defaultSubtitleStreamIndex) {
            stopEncoding(match: match, playSessionID: response.playSessionID)
            DiagnosticLogStore.shared.record(.warning, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.jellyfin_original_lookup",
                details: ["result": "negotiatedTracksRejected", "audioStreamIndex": String(audio),
                          "subtitleStreamIndex": preferredSubtitleStreamIndex.map(String.init) ?? "-1",
                          "returnedAudioIndex": mediaSource.defaultAudioStreamIndex.map(String.init) ?? "none",
                          "returnedSubtitleIndex": mediaSource.defaultSubtitleStreamIndex.map(String.init) ?? "none",
                          "urlAudioIndex": queryIndex("AudioStreamIndex", in: serverURL),
                          "urlSubtitleIndex": queryIndex("SubtitleStreamIndex", in: serverURL),
                          "playbackTraceID": playbackTraceID])
            return nil
        }
        if components.queryItems?.contains(where: {
            $0.name.caseInsensitiveCompare("api_key") == .orderedSame
        }) != true, let token = match.client.accessToken {
            components.queryItems = (components.queryItems ?? []) + [
                URLQueryItem(name: "api_key", value: token)
            ]
        }
        guard let authenticatedURL = components.url else {
            stopEncoding(match: match, playSessionID: response.playSessionID)
            return nil
        }
        guard let proxyURL = try? await AuthenticatedMediaStreamProxy.shared.register(
            upstreamURL: authenticatedURL, filename: "verified-file.m3u8",
            allowsSelfSignedCertificates: false, playbackTraceID: playbackTraceID,
            jellyfinMediaPath: PlaybackJellyfinOutputDiagnostics.mediaPath(
                path: mediaSource.path, encoderPath: mediaSource.encoderPath,
                hasEncoderProtocol: mediaSource.encoderProtocol != nil)) else {
            stopEncoding(match: match, playSessionID: response.playSessionID)
            return nil
        }
        if startSeconds == nil, PlaybackNetworkObserver.shared.snapshot().cacheKey == "cellular" {
            let started = ProcessInfo.processInfo.systemUptime
            do {
                let warmed = try await AuthenticatedMediaStreamProxy.shared.prewarmVODPlaylist(proxyURL)
                try Task.checkCancellation()
                DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.files.jellyfin_original_lookup",
                    details: ["result": warmed ? "cachedVOD" : "notCacheable",
                              "stage": "cellularVODPlaylistPrewarm",
                              "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))])
            } catch {
                AuthenticatedMediaStreamProxy.shared.unregister(proxyURL)
                stopEncoding(match: match, playSessionID: response.playSessionID)
                let error = error as NSError
                DiagnosticLogStore.shared.record(.warning, categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.files.jellyfin_original_lookup",
                    details: ["result": "playlistPrewarmFailed", "errorDomain": error.domain,
                              "errorCode": String(error.code)])
                return nil
            }
        }
        return PreparedStream(url: proxyURL, playSessionID: response.playSessionID)
    }

    static func playbackRequest(file: FileItem, match: Match, bitrate: Int,
                                startSeconds: Double?, initialPosition: Double?,
                                subtitleURL: URL?, localResumeKey: String?,
                                requestedAt: Date = Date(),
                                preferredAudioStreamIndex: Int? = nil,
                                preferredSubtitleStreamIndex: Int? = nil,
                                availableExternalSubtitleURL: URL? = nil) async -> MediaPlaybackRequest? {
        let traceID = String(UUID().uuidString.prefix(8))
        guard let prepared = await stream(for: match, bitrate: bitrate,
                                          startSeconds: startSeconds, playbackTraceID: traceID,
                                          preferredAudioStreamIndex: preferredAudioStreamIndex,
                                          preferredSubtitleStreamIndex: preferredSubtitleStreamIndex) else { return nil }
        let url = prepared.url
        let tracker = MediaPlaybackTracker(releaseResources: {
            AuthenticatedMediaStreamProxy.shared.unregister(url)
            stopEncoding(match: match, playSessionID: prepared.playSessionID)
        }, eventHandler: { _ in })
        let networkKey = PlaybackNetworkObserver.shared.snapshot().cacheKey
        let hasVerifiedSelection = preferredAudioStreamIndex != nil
        let audioTracks = hasVerifiedSelection ? match.mediaStreams.filter { $0.type == .audio }
            .compactMap { stream -> MediaPlaybackSourceTrack? in
                guard let index = stream.index, index >= 0 else { return nil }
                return .init(id: index, name: stream.displayTitle ?? stream.title ?? stream.language ?? String(index))
            }.sorted { $0.id < $1.id } : []
        let availableSidecar = availableExternalSubtitleURL ?? subtitleURL
        let subtitleTracks = hasVerifiedSelection
            ? subtitleCatalog(match: match, availableExternalSubtitleURL: availableSidecar) : []
        let selectedSubtitle = subtitleURL == nil ? preferredSubtitleStreamIndex : -2
        let trackLoader: ((Int?, Int?, MediaPlaybackRuntimeState) async -> MediaPlaybackRequest?)? = hasVerifiedSelection ? { audio, subtitle, state in
            let selected = MediaPlaybackRuntimeState(normalizedPosition: state.normalizedPosition,
                positionSeconds: state.positionSeconds, playbackRate: state.playbackRate,
                audioTrackOrdinal: state.audioTrackOrdinal,
                subtitleTrackOrdinal: subtitle == nil ? nil : 0,
                subtitlesDisabled: subtitle == nil, subtitleSelectionKnown: true,
                orientationMode: state.orientationMode,
                sourceAudioStreamIndex: audio ?? state.sourceAudioStreamIndex ?? preferredAudioStreamIndex,
                sourceSubtitleStreamIndex: subtitle == -2 ? nil : subtitle,
                activeExternalSubtitleURL: subtitle == -2 ? availableSidecar : nil)
            return await requestForVerifiedRuntime(file: file, match: match, bitrate: bitrate,
                runtime: selected, localResumeKey: localResumeKey, availableExternalSubtitleURL: availableSidecar)
        } : nil
        let seekLoader: ((Double, MediaPlaybackRuntimeState) async -> MediaPlaybackRequest?)? = hasVerifiedSelection ? { seconds, state in
            await requestForVerifiedRuntime(file: file, match: match, bitrate: bitrate,
                runtime: state, position: seconds, localResumeKey: localResumeKey, availableExternalSubtitleURL: availableSidecar)
        } : nil
        return MediaPlaybackRequest(
            requestedAt: requestedAt, url: url, title: file.name,
            source: .dsmFile, contentKind: .video,
            fileExtensionOverride: "m3u8", initialPosition: initialPosition,
            externalSubtitleURL: subtitleURL,
            prefersSubtitlesDisabled: hasVerifiedSelection && preferredSubtitleStreamIndex == nil && subtitleURL == nil,
            initialOrientationMode: .landscape,
            timelineOffsetSeconds: startSeconds ?? 0,
            timelineDomain: .sourceAbsolute,
            totalDurationSeconds: match.durationSeconds,
            estimatedBitrate: bitrate,
            streamBitrateCeiling: bitrate,
            isPrivateNetworkRoute: false,
            playbackTracker: tracker,
            compatibilityFallbackRequestLoader: { runtime in
                let observed = PlaybackRecentThroughputStore.shared.estimate(
                    traceID: traceID, now: ProcessInfo.processInfo.systemUptime)
                let freshProbe = Date().timeIntervalSince(match.measuredAt) < 30 ? match.measuredCapacity : nil
                let capacity = PlaybackRouteDecisionPolicy.fallbackCapacity(live: observed, route: freshProbe)
                guard let lower = PlaybackAdaptiveBitratePolicy.target(
                    currentCeiling: bitrate, capacity: capacity,
                    networkKey: networkKey) else { return nil }
                if hasVerifiedSelection {
                    guard let runtime else { return nil }
                    return await requestForVerifiedRuntime(file: file, match: match, bitrate: lower,
                        runtime: runtime, localResumeKey: localResumeKey, availableExternalSubtitleURL: availableSidecar)
                }
                guard let replacement = await playbackRequest(file: file, match: match,
                    bitrate: lower, startSeconds: runtime?.positionSeconds,
                    initialPosition: nil, subtitleURL: subtitleURL,
                    localResumeKey: localResumeKey) else { return nil }
                return runtime.map { replacement.applyingRuntimePreferences($0) } ?? replacement
            },
            sourceAudioTracks: audioTracks, sourceSubtitleTracks: subtitleTracks,
            selectedSourceAudioTrackID: preferredAudioStreamIndex,
            selectedSourceSubtitleTrackID: selectedSubtitle,
            sourceTrackRequestLoader: trackLoader, serverSeekRequestLoader: seekLoader,
            selectedQualityID: "auto", playbackTraceID: traceID,
            localResumeKey: localResumeKey)
    }

    static func subtitleCatalog(match: Match, availableExternalSubtitleURL: URL?) -> [MediaPlaybackSourceTrack] {
        var tracks = match.mediaStreams.filter { $0.type == .subtitle && $0.isExternal != true }
            .compactMap { stream -> MediaPlaybackSourceTrack? in
                guard let index = stream.index, index >= 0 else { return nil }
                return .init(id: index, name: stream.displayTitle ?? stream.title ?? stream.language ?? String(index))
            }.sorted { $0.id < $1.id }
        if let url = availableExternalSubtitleURL {
            tracks.append(.init(id: -2, name: NSLocalizedString("player.subtitles.external", comment: ""), externalURL: url))
        }
        return tracks
    }

    private static func requestForVerifiedRuntime(file: FileItem, match: Match, bitrate: Int,
        runtime: MediaPlaybackRuntimeState, position: Double? = nil, localResumeKey: String?,
        availableExternalSubtitleURL: URL?) async -> MediaPlaybackRequest? {
        guard !Task.isCancelled, let seconds = position ?? runtime.positionSeconds,
              seconds.isFinite, seconds >= 0, let tracks = verifiedTracks(match: match, runtime: runtime) else { return nil }
        guard let request = await playbackRequest(file: file, match: match, bitrate: bitrate,
            startSeconds: seconds, initialPosition: nil, subtitleURL: tracks.externalSubtitleURL,
            localResumeKey: localResumeKey, preferredAudioStreamIndex: tracks.audioIndex,
            preferredSubtitleStreamIndex: tracks.subtitleIndex,
            availableExternalSubtitleURL: availableExternalSubtitleURL) else { return nil }
        guard !Task.isCancelled else { request.playbackTracker?.releasePreparedResources(); return nil }
        return request.applyingRuntimePreferences(runtime)
    }

}

private extension Collection {
    var onlyElement: Element? { count == 1 ? first : nil }
}

enum AuthenticatedMediaPlaybackResolver {
    static func recordingIdentityResponseIsValid(_ response: HTTPURLResponse,
                                                 offset: Int64, count: Int, minimumLength: Int64) -> Bool {
        guard response.statusCode == 206,
              isPlayableResponse(response, expectedContentLength: nil, allowsContentGrowth: true),
              let range = MediaRangePolicy.contentRange(from: response.value(forHTTPHeaderField: "Content-Range")),
              range.start == offset, range.bodyLength == Int64(count),
              range.totalLength >= minimumLength else { return false }
        return response.value(forHTTPHeaderField: "Content-Encoding").map {
            $0.caseInsensitiveCompare("identity") == .orderedSame
        } ?? true
    }

    static func recordingIdentityBytes(url: URL, offset: Int64, count: Int,
                                       allowsSelfSignedCertificates: Bool, minimumLength: Int64) async -> Data? {
        guard offset >= 0, count > 0, count <= LocalPlaybackResumeStore.recordingSampleBytes,
              offset <= Int64.max - Int64(count) else { return nil }
        let delegate = FilePreviewTrustDelegate(trustedHost: url.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates && url.scheme?.lowercased() == "https")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 2
        configuration.timeoutIntervalForResource = 4
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        request.setValue("bytes=\(offset)-\(offset + Int64(count) - 1)", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        do {
            let (bytes, response) = try await session.bytes(for: request)
            guard let response = response as? HTTPURLResponse,
                  recordingIdentityResponseIsValid(response, offset: offset, count: count,
                                                   minimumLength: minimumLength) else { return nil }
            var data = Data()
            data.reserveCapacity(count)
            for try await byte in bytes {
                guard !Task.isCancelled else { return nil }
                data.append(byte)
                if data.count == count { return data }
            }
            return nil
        } catch { return nil }
    }

    static func contentLengthMatches(expected: Int?, actual: Int64?, allowsGrowth: Bool) -> Bool {
        guard let expected, expected > 0, let actual else { return true }
        return allowsGrowth ? actual >= Int64(expected) : actual == Int64(expected)
    }

    static func isPlayableResponse(_ response: HTTPURLResponse,
                                  expectedContentLength: Int?, allowsContentGrowth: Bool) -> Bool {
        let mime = response.mimeType?.lowercased() ?? ""
        return contentLengthMatches(expected: expectedContentLength,
                                    actual: totalContentLength(from: response), allowsGrowth: allowsContentGrowth)
            && (response.statusCode == 200 || response.statusCode == 206)
            && !mime.contains("json") && !mime.contains("html")
    }

    static func firstPlayableURL(
        candidates: [URL],
        allowsSelfSignedCertificates: Bool,
        diagnosticStage: String,
        timeout: TimeInterval = 8,
        expectedContentLength: Int? = nil,
        allowsContentGrowth: Bool = false
    ) async -> URL? {
        let cacheKey = candidates.map(\.absoluteString).joined(separator: "|")
            + "|length=\(expectedContentLength.map(String.init) ?? "unknown")"
            + "|growth=\(allowsContentGrowth)"
        if let cached = await MediaPlaybackRouteCache.shared.url(
            for: cacheKey,
            candidates: candidates
        ) {
            return cached
        }
        let selected: URL? = await withTaskGroup(
            of: URL?.self,
            returning: URL?.self
        ) { group in
            for candidate in candidates {
                group.addTask {
                    return await playableURL(
                        candidate,
                        allowsSelfSignedCertificates: allowsSelfSignedCertificates,
                        diagnosticStage: diagnosticStage,
                        timeout: timeout,
                        expectedContentLength: expectedContentLength,
                        allowsContentGrowth: allowsContentGrowth
                    )
                }
            }
            while let url = await group.next() {
                if let url {
                    group.cancelAll()
                    return url
                }
            }
            return nil
        }
        if let selected {
            await MediaPlaybackRouteCache.shared.store(selected, for: cacheKey)
        }
        return selected
    }

    private static func playableURL(
        _ candidate: URL,
        allowsSelfSignedCertificates: Bool,
        diagnosticStage: String,
        timeout: TimeInterval,
        expectedContentLength: Int?,
        allowsContentGrowth: Bool
    ) async -> URL? {
        let delegate = FilePreviewTrustDelegate(
            trustedHost: candidate.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
                && candidate.scheme?.lowercased() == "https"
        )
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout + 4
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
        var request = URLRequest(url: candidate)
        request.setValue("bytes=0-1", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        do {
            let (_, response) = try await session.bytes(for: request)
            guard let response = response as? HTTPURLResponse else { return nil }
            let mimeType = response.mimeType?.lowercased() ?? ""
            let responseContentLength = totalContentLength(from: response)
            let contentLengthMatches = Self.contentLengthMatches(expected: expectedContentLength,
                actual: responseContentLength, allowsGrowth: allowsContentGrowth)
            let isMediaResponse = isPlayableResponse(response,
                expectedContentLength: expectedContentLength, allowsContentGrowth: allowsContentGrowth)
            DiagnosticLogStore.shared.record(
                isMediaResponse ? .info : .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: isMediaResponse
                    ? "diagnostics.media.probe_succeeded"
                    : "diagnostics.media.probe_invalid_response",
                details: [
                    "target": DiagnosticLogStore.redactedURL(candidate),
                    "stage": diagnosticStage,
                    "status": "\(response.statusCode)",
                    "mime": mimeType.isEmpty ? "-" : mimeType,
                    "acceptRanges": response.value(forHTTPHeaderField: "Accept-Ranges") ?? "-",
                    "lengthCheck": contentLengthMatches ? "matchedOrUnavailable" : "mismatch",
                    "allowsContentGrowth": String(allowsContentGrowth),
                    "expectedBytes": expectedContentLength.map(String.init) ?? "-",
                    "responseTotalBytes": responseContentLength.map(String.init) ?? "-"
                ]
            )
            return isMediaResponse ? (response.url ?? candidate) : nil
        } catch is CancellationError {
            return nil
        } catch {
            let value = error as NSError
            guard !Task.isCancelled,
                  !(value.domain == NSURLErrorDomain && value.code == NSURLErrorCancelled) else {
                return nil
            }
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.probe_failed",
                details: [
                    "target": DiagnosticLogStore.redactedURL(candidate),
                    "stage": diagnosticStage,
                    "errorDomain": value.domain,
                    "errorCode": "\(value.code)"
                ]
            )
            return nil
        }
    }

    private static func totalContentLength(from response: HTTPURLResponse) -> Int64? {
        if let contentRange = response.value(forHTTPHeaderField: "Content-Range"),
           let total = contentRange.split(separator: "/").last,
           total != "*" {
            return Int64(total)
        }
        guard response.statusCode == 200,
              let value = response.value(forHTTPHeaderField: "Content-Length") else {
            return nil
        }
        return Int64(value)
    }
}

enum MediaRangePolicy {
    struct ContentRange: Equatable {
        let start: Int64
        let end: Int64
        let totalLength: Int64

        var bodyLength: Int64 { end - start + 1 }
    }

    // The client-facing response stays open; this is only the maximum amount
    // fetched from the upstream in one URLSession task. It bounds memory and
    // remote connection lifetime without making a playback decision based on
    // a particular title, container, or bitrate.
    static let upstreamWindowBytes: Int64 = 32 * 1024 * 1024

    enum RequestedRange: Equatable {
        case offset(start: Int64, end: Int64?)
        case suffix(Int64)
    }

    static func requestedRange(_ value: String) -> RequestedRange? {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let rangeText: Substring?
        if normalized.lowercased().hasPrefix("bytes=") {
            rangeText = normalized.dropFirst("bytes=".count)
        } else {
            let components = normalized.split(
                maxSplits: 1,
                whereSeparator: { $0 == " " || $0 == "\t" }
            )
            rangeText = components.count == 2 && components[0].lowercased() == "bytes"
                ? components[1]
                : nil
        }
        guard let firstRange = rangeText, !firstRange.contains(","),
              let separator = firstRange.firstIndex(of: "-"),
              firstRange.filter({ $0 == "-" }).count == 1 else { return nil }
        func decimal(_ text: Substring) -> Int64? {
            guard !text.isEmpty, text.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            return Int64(text)
        }
        let startText = firstRange[..<separator]
        let endText = firstRange[firstRange.index(after: separator)...]
        if startText.isEmpty {
            guard let count = decimal(endText), count > 0 else { return nil }
            return .suffix(count)
        }
        guard let start = decimal(startText) else { return nil }
        if endText.isEmpty { return .offset(start: start, end: nil) }
        guard let end = decimal(endText), end >= start else { return nil }
        return .offset(start: start, end: end)
    }

    // A suffix cannot be converted into offsets until the upstream length is
    // known. Never substitute the file head or issue an unbounded suffix read.
    static func boundedRange(_ value: String, maximumLength: Int64 = upstreamWindowBytes,
                             totalLength: Int64? = nil) -> String? {
        guard maximumLength > 0, let range = requestedRange(value) else { return nil }
        let start: Int64
        let requestedEnd: Int64?
        switch range {
        case let .offset(offset, end):
            start = offset
            requestedEnd = end
        case let .suffix(count):
            guard let totalLength, totalLength > 0 else { return nil }
            start = totalLength - min(count, totalLength)
            requestedEnd = totalLength - 1
        }
        if let totalLength, start >= totalLength { return nil }
        let remaining = min(maximumLength - 1, Int64.max - start)
        var end = min(requestedEnd ?? Int64.max, start + remaining)
        if let totalLength { end = min(end, totalLength - 1) }
        return "bytes=\(start)-\(end)"
    }

    static func isOpenEnded(_ value: String) -> Bool {
        if case .offset(_, nil) = requestedRange(value) { return true }
        return false
    }

    /// Resolve the full client interval when a versioned Reader already
    /// knows the length. The serving transport applies finite upstream windows
    /// independently of the client-facing interval.
    static func readerRange(_ value: String?, totalLength: Int64) -> ContentRange? {
        guard totalLength > 0 else { return nil }
        let end = totalLength - 1
        guard let value else { return .init(start: 0, end: end, totalLength: totalLength) }
        switch requestedRange(value) {
        case .offset(let start, let requestedEnd) where start < totalLength:
            return .init(start: start, end: min(end, requestedEnd ?? end), totalLength: totalLength)
        case .suffix(let count):
            return .init(start: totalLength - min(totalLength, count), end: end, totalLength: totalLength)
        default:
            return nil
        }
    }

    static func requestedRangeStart(from value: String?) -> Int64? {
        guard let value else { return nil }
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let rangeText: Substring?
        if normalized.lowercased().hasPrefix("bytes=") {
            rangeText = normalized.dropFirst("bytes=".count)
        } else {
            let components = normalized.split(
                maxSplits: 1,
                whereSeparator: { $0 == " " || $0 == "\t" }
            )
            rangeText = components.count == 2 && components[0].lowercased() == "bytes"
                ? components[1]
                : nil
        }
        guard let firstRange = rangeText?.split(separator: ",", maxSplits: 1).first,
              let separator = firstRange.firstIndex(of: "-") else {
            return nil
        }
        let startValue = firstRange[..<separator]
        guard !startValue.isEmpty,
              let start = Int64(startValue),
              start >= 0 else {
            return nil
        }
        return start
    }

    static func contentRange(from value: String?) -> ContentRange? {
        guard let value else { return nil }
        let components = value.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ", maxSplits: 1)
        guard components.count == 2,
              components[0].lowercased() == "bytes" else {
            return nil
        }
        let rangeAndTotal = components[1].split(separator: "/", maxSplits: 1)
        guard rangeAndTotal.count == 2,
              rangeAndTotal[0] != "*",
              let totalLength = Int64(rangeAndTotal[1]),
              totalLength > 0 else {
            return nil
        }
        let bounds = rangeAndTotal[0].split(separator: "-", maxSplits: 1)
        guard bounds.count == 2,
              let start = Int64(bounds[0]),
              let end = Int64(bounds[1]),
              start >= 0,
              end >= start,
              end < totalLength else {
            return nil
        }
        return ContentRange(start: start, end: end, totalLength: totalLength)
    }

    static func validatedPartialResponse(
        statusCode: Int,
        contentRange: String?,
        expectedStart: Int64
    ) -> ContentRange? {
        guard statusCode == 206,
              let range = Self.contentRange(from: contentRange),
              range.start == expectedStart else {
            return nil
        }
        return range
    }
}

/// Structural HLS evidence only. Do not include URIs, paths or query values.
enum PlaybackHLSRequestDiagnostics {
    static func segmentOrdinal(_ url: URL) -> Int? {
        guard ["ts", "m4s", "mp4", "aac"].contains(url.pathExtension.lowercased()) else { return nil }
        let name = url.deletingPathExtension().lastPathComponent
        guard !name.isEmpty, name.utf8.allSatisfy({ (48...57).contains($0) }),
              let ordinal = Int(name), ordinal >= 0 else { return nil }
        return ordinal
    }

    static func playlistFields(_ playlist: String) -> [String: String] {
        let lines = playlist.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let sequence = lines.first { $0.hasPrefix("#EXT-X-MEDIA-SEQUENCE:") }
            .flatMap { Int($0.dropFirst("#EXT-X-MEDIA-SEQUENCE:".count)) }
        let durations = lines.filter { $0.hasPrefix("#EXTINF:") }.compactMap {
            Double($0.dropFirst(8).split(separator: ",").first ?? "")
        }.filter { $0.isFinite && $0 >= 0 }
        let segments = lines.filter { !$0.isEmpty && !$0.hasPrefix("#") }
        let firstOrdinal = segments.first.flatMap(URL.init(string:)).flatMap(segmentOrdinal)
        let targets = lines.filter { $0.hasPrefix("#EXT-X-TARGETDURATION:") }
        let target = targets.count == 1 ? targets[0].dropFirst("#EXT-X-TARGETDURATION:".count) : ""
        let targetSeconds = !target.isEmpty && target.utf8.allSatisfy({ (48...57).contains($0) })
            ? Int(target).flatMap { $0 > 0 ? $0 : nil } : nil
        // Use the first declared duration, never the next parsable duration.
        // Otherwise a malformed first segment would silently acquire a peer's time.
        let firstDuration = lines.first { $0.hasPrefix("#EXTINF:") }.flatMap {
            Double($0.dropFirst(8).split(separator: ",", omittingEmptySubsequences: false).first ?? "")
        }.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        return [
            "playlistMediaSequence": sequence.map(String.init) ?? "unknown",
            "playlistSegments": String(durations.count),
            "playlistDurationSeconds": String(durations.reduce(0, +)),
            "playlistEndlist": String(lines.contains("#EXT-X-ENDLIST")),
            "playlistFirstSegmentOrdinal": firstOrdinal.map(String.init) ?? "unknown",
            "playlistTargetDurationSeconds": targetSeconds.map(String.init) ?? "unknown",
            "playlistFirstSegmentDurationSeconds": firstDuration.map { String($0) } ?? "unknown"
        ]
    }
}

enum PlaybackHLSStartOffset {
    static func applying(_ seconds: Double?, to playlist: String) -> String {
        guard let seconds, seconds.isFinite, seconds > 0 else { return playlist }
        var lines = playlist.components(separatedBy: "\n")
        let tags = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        // Only complete, zero-based VOD timelines use absolute media seconds.
        // Live/sliding playlists and master playlists retain server semantics.
        guard tags.contains("#EXTM3U"), tags.contains("#EXT-X-ENDLIST"),
              tags.contains(where: { $0.hasPrefix("#EXTINF:") }),
              !tags.contains(where: { $0.hasPrefix("#EXT-X-MEDIA-SEQUENCE:") && $0 != "#EXT-X-MEDIA-SEQUENCE:0" }) else { return playlist }
        let duration = tags.filter { $0.hasPrefix("#EXTINF:") }.compactMap {
            Double($0.dropFirst(8).split(separator: ",").first ?? "")
        }.reduce(0, +)
        guard duration.isFinite, duration > seconds else { return playlist }
        lines.removeAll { $0.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("#EXT-X-START:") }
        lines.insert(String(format: "#EXT-X-START:TIME-OFFSET=%.3f,PRECISE=YES",
                            locale: Locale(identifier: "en_US_POSIX"), seconds), at: 1)
        return lines.joined(separator: "\n")
    }
}

#if DEBUG
/// Process-local test fixture. Only a devicectl launch with explicit values
/// can enable it (optionally supporting a second pulse for anti-ping-pong
/// tests); it never changes the device's cellular configuration.
private final class DebugMediaDeliveryThrottle: @unchecked Sendable {
    static let shared = DebugMediaDeliveryThrottle()

    private struct Window {
        let pulseIndex: Int
        let bitsPerSecond: Double
        let delaySeconds: Double
        let durationSeconds: Double
        var loggedStart = false
        var loggedEnd = false
    }

    private let lock = NSLock()
    private var windows: [Window]
    private var firstMediaAt: TimeInterval?
    private var nextDeliveryAt: TimeInterval?

    private init() {
        let environment = ProcessInfo.processInfo.environment
        var configured: [Window] = []
        let specs = [
            (1, "NASTART_TEST_MEDIA_CAP_BPS", "NASTART_TEST_MEDIA_DELAY_SECONDS", "NASTART_TEST_MEDIA_DURATION_SECONDS"),
            (2, "NASTART_TEST_MEDIA_SECOND_CAP_BPS", "NASTART_TEST_MEDIA_SECOND_DELAY_SECONDS", "NASTART_TEST_MEDIA_SECOND_DURATION_SECONDS")
        ]
        for (index, capKey, delayKey, durationKey) in specs {
            let cap = Double(environment[capKey] ?? "") ?? 0
            let delay = Double(environment[delayKey] ?? "") ?? -1
            let duration = Double(environment[durationKey] ?? "") ?? -1
            if (500_000...50_000_000).contains(cap),
               (5...600).contains(delay), (5...600).contains(duration) {
                configured.append(Window(pulseIndex: index, bitsPerSecond: cap, delaySeconds: delay, durationSeconds: duration))
            }
        }
        windows = configured
    }

    var isCurrentlyThrottling: Bool {
        let now = ProcessInfo.processInfo.systemUptime
        lock.lock(); defer { lock.unlock() }
        guard !windows.isEmpty, let firstMediaAt else { return false }
        let age = now - firstMediaAt
        return windows.contains { age >= $0.delaySeconds && age < $0.delaySeconds + $0.durationSeconds }
    }

    func deliveryDelay(bytes: Int, isMedia: Bool) -> TimeInterval {
        guard bytes > 0, isMedia else { return 0 }
        let now = ProcessInfo.processInfo.systemUptime
        lock.lock()
        guard !windows.isEmpty else { lock.unlock(); return 0 }
        if firstMediaAt == nil { firstMediaAt = now }
        let age = now - (firstMediaAt ?? now)
        var events: [(stage: String, pulse: Int, capBps: Int)] = []
        var activeCapBps: Double?
        for index in windows.indices {
            let window = windows[index]
            let active = age >= window.delaySeconds && age < window.delaySeconds + window.durationSeconds
            if active {
                activeCapBps = window.bitsPerSecond
                if !window.loggedStart {
                    windows[index].loggedStart = true
                    events.append(("debugThrottleStarted", window.pulseIndex, Int(window.bitsPerSecond)))
                }
            } else if age >= window.delaySeconds + window.durationSeconds,
                      window.loggedStart, !window.loggedEnd {
                windows[index].loggedEnd = true
                events.append(("debugThrottleRestored", window.pulseIndex, Int(window.bitsPerSecond)))
            }
        }
        if activeCapBps == nil, events.contains(where: { $0.stage == "debugThrottleRestored" }) {
            nextDeliveryAt = nil
        }
        let wait: TimeInterval
        if let activeCapBps {
            let deadline = max(now, nextDeliveryAt ?? now) + Double(bytes) * 8 / activeCapBps
            nextDeliveryAt = deadline
            wait = deadline - now
        } else {
            wait = 0
        }
        lock.unlock()
        for event in events {
            DiagnosticLogStore.shared.record(.info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_started",
                details: ["stage": event.stage,
                          "pulse": String(event.pulse),
                          "capBps": String(event.capBps),
                          "elapsedSeconds": String(Int(age))])
        }
        return wait
    }
}
#endif

/// The presentation keeps the capability alive across dismissal for PiP.
final class PlaybackProxyRouteLease {
    let url: URL
    private let release: () -> Void

    convenience init(url: URL) {
        self.init(url: url) { AuthenticatedMediaStreamProxy.shared.unregister(url) }
    }
    init(url: URL, release: @escaping () -> Void) {
        self.url = url
        self.release = release
    }

    deinit { release() }
}

final class AuthenticatedMediaStreamProxy: @unchecked Sendable {
    static let shared = AuthenticatedMediaStreamProxy()

    private enum Upstream: Sendable {
        case http(URL)
        case networkReader(any NetworkMediaByteReader, origin: URL, byteCount: Int64)

        var url: URL {
            switch self {
            case .http(let url): return url
            case .networkReader(_, let origin, _): return origin
            }
        }
        var isHTTP: Bool { if case .http = self { return true }; return false }
    }

    private struct Route {
        let upstream: Upstream
        var upstreamURL: URL { upstream.url }
        let allowsSelfSignedCertificates: Bool
        let filename: String
        let isPlaylist: Bool
        let prefersFiniteRangeResponse: Bool
        let upstreamIsNetworkLibraryBridge: Bool
        let confinesUpstreamOrigin: Bool
        let playbackTraceID: String?
        let jellyfinMediaPath: String?
        let localPort: NWEndpoint.Port
        let createdAt: Date
        let pinnedTransport: PlaybackPinnedRouteTransport?
        var playlistStartSeconds: Double? = nil
        var resumePrimerSeconds: Double? = nil
        let children = PlaybackPlaylistChildren()
        let requestDiagnostics = PlaybackProxyRequestDiagnostics()
        var startupPrimer: PlaybackHLSStartupPrimer?
        var originalReadStarted = false
    }

    private let queue = DispatchQueue(label: "com.nastart.authenticated-media-stream-proxy")
    private var listener: NWListener?
    private var port: NWEndpoint.Port?
    private var routes: [String: Route] = [:]
    private let vodPlaylistCache = PlaybackVODPlaylistCache()
    private var transfers: [UUID: AuthenticatedMediaProxyTransfer] = [:]
    private var readerTransfers: [UUID: NetworkMediaProxyTransfer] = [:]
    private var manifestPreparations: [UUID: (permit: PlaybackStartupPrimerPermit, route: String, port: NWEndpoint.Port)] = [:]
    private var listenerWaiters: [(Result<NWEndpoint.Port, Error>) -> Void] = []
    private var originalPrefixPreparation: (
        route: String, id: UUID, task: Task<PlaybackOriginalStartupPrefix?, Error>
    )?
    private var originalStartupPrefix: (route: String, id: UUID, prefix: PlaybackOriginalStartupPrefix)?
    private var preparedOriginal: (route: String, transferID: UUID, deadline: DispatchTime)?
#if DEBUG
    private struct CandidateSegmentLease {
        let id: UUID
        let route: String
        let port: NWEndpoint.Port
        let segments: Set<URL>
        var used = false
        var transfer: PlaybackCandidateSegmentRetry?
    }
    private var candidateSegmentLease: CandidateSegmentLease?
#endif

    private init() {}

    /// Read-only lookup on this exact route; revoked/other routes stay unknown.
    func diagnosticResource(_ uri: String?, for rootURL: URL) -> [String: String] {
        guard rootURL.host == "127.0.0.1" else { return ["binding": "notLocalProxy"] }
        let parts = rootURL.path.split(separator: "/")
        guard parts.count == 3, parts[0] == "media" else { return ["binding": "invalidRoot"] }
        return queue.sync {
            guard let route = routes[String(parts[1])],
                  rootURL.port == Int(route.localPort.rawValue) else { return ["binding": "routeInactive"] }
            var fields = route.requestDiagnostics.fields(uri: uri)
            fields["proxyPlaybackTraceID"] = PlaybackProxyRequestDiagnostics.safeTrace(route.playbackTraceID)
            return fields
        }
    }

    func unregister(_ url: URL) {
        guard url.host == "127.0.0.1" else { return }
        let parts = url.path.split(separator: "/")
        guard parts.count >= 3, parts[0] == "media" else { return }
        let token = String(parts[1])
        queue.async {
            guard let route = self.routes[token], url.port == Int(route.localPort.rawValue) else { return }
            route.startupPrimer?.cancel()
            route.pinnedTransport?.invalidate()
            self.discardOriginalPrefix(for: token)
            self.discardPreparedOriginal(for: token)
#if DEBUG
            if self.candidateSegmentLease?.route == token { self.cancelCandidateSegmentRetry() }
#endif
            self.routes[token] = nil
            self.vodPlaylistCache.remove(route: token)
            // Removing the URL must also release already accepted readers.
            // Each transfer belongs to this route, even when its upstream
            // transport session is shared with another playing source.
            for transfer in self.transfers.values {
                transfer.cancelIfOwned(byRoute: token, port: route.localPort)
            }
            self.cancelReaderTransfers(for: token, reason: "routeRevoked")
        }
    }

    func setPlaylistStart(_ url: URL, seconds: Double, primesResume: Bool = false) {
        guard url.host == "127.0.0.1", seconds.isFinite, seconds >= 0 else { return }
        let parts = url.path.split(separator: "/")
        guard parts.count >= 3, parts[0] == "media" else { return }
        queue.sync {
            let token = String(parts[1])
            guard let route = routes[token], route.isPlaylist,
                  url.port == Int(route.localPort.rawValue) else { return }
            if seconds != (route.playlistStartSeconds ?? 0) {
                route.startupPrimer?.cancel()
                routes[token]?.resumePrimerSeconds = nil
            }
            if primesResume && seconds > 0 { routes[token]?.resumePrimerSeconds = seconds }
            routes[token]?.playlistStartSeconds = seconds
        }
    }

    /// Candidate preparation may only read a route already owned by this proxy.
    /// A loopback host alone does not identify one of our HLS registrations.
    func isRegisteredPlaylistRoot(_ url: URL) -> Bool {
        guard url.host == "127.0.0.1", url.pathExtension.lowercased() == "m3u8" else { return false }
        let parts = url.path.split(separator: "/")
        guard parts.count == 3, parts[0] == "media" else { return false }
        return queue.sync {
            guard let route = routes[String(parts[1])], route.isPlaylist,
                  url.port == Int(route.localPort.rawValue) else { return false }
            return true
        }
    }

#if DEBUG
    /// Only the warmup of a complete, simple TS candidate can arm this probe.
    /// The first matching decoder GET owns the single global bounded slot.
    func beginCandidateSegmentRetry(_ url: URL) -> UUID? {
        guard url.scheme == "http", url.host == "127.0.0.1", url.query == nil,
              url.fragment == nil, url.user == nil, url.password == nil else { return nil }
        let parts = url.path.split(separator: "/")
        guard parts.count == 3, parts[0] == "media" else { return nil }
        let token = String(parts[1])
        return queue.sync {
            guard candidateSegmentLease == nil, let route = routes[token], route.isPlaylist,
                  port == route.localPort, url.port == Int(route.localPort.rawValue),
                  url.path == "/media/\(token)/\(route.filename)",
                  !route.allowsSelfSignedCertificates || route.upstreamURL.scheme == "http",
                  let (body, mediaURL) = vodPlaylistCache.candidateMedia(route: token, root: route.upstreamURL),
                  let segments = PlaybackCandidateSegmentRetry.segmentURLs(body, mediaURL: mediaURL,
                      root: route.upstreamURL) else { return nil }
            let id = UUID()
            candidateSegmentLease = CandidateSegmentLease(id: id, route: token, port: route.localPort,
                segments: segments)
            return id
        }
    }

    func endCandidateSegmentRetry(_ id: UUID) {
        queue.sync {
            if candidateSegmentLease?.id == id { cancelCandidateSegmentRetry() }
        }
    }

    private func cancelCandidateSegmentRetry() {
        let transfer = candidateSegmentLease?.transfer
        candidateSegmentLease = nil
        transfer?.cancel()
    }
#endif

    /// Both media-library and file-browser originals use the same response
    /// semantics, regardless of initial launch, quality switch, or TLS policy.
    func registerOriginalStream(
        upstreamURL: URL,
        filename: String,
        allowsSelfSignedCertificates: Bool,
        usesGreenfieldPlayback: Bool = true,
        playbackTraceID: String? = nil,
        upstreamIsNetworkLibraryBridge: Bool = false
    ) async throws -> URL {
        try await register(upstreamURL: upstreamURL, filename: filename,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            prefersFiniteRangeResponse: usesGreenfieldPlayback,
            playbackTraceID: playbackTraceID,
            upstreamIsNetworkLibraryBridge: upstreamIsNetworkLibraryBridge)
    }

    func registerNetworkReader(_ reader: any NetworkMediaByteReader, originURL: URL,
                               playbackTraceID: String? = nil) async throws -> URL {
        let byteCount = reader.byteCount
        guard byteCount > 0 else { throw URLError(.badURL) }
        let ext = (reader.fileName as NSString).pathExtension.lowercased()
        let safeExtension = ext.utf8.count <= 12 && ext.utf8.allSatisfy {
            (97...122).contains($0) || (48...57).contains($0)
        } && !ext.isEmpty ? ext : "bin"
        return try await register(upstream: .networkReader(reader, origin: originURL, byteCount: byteCount),
            filename: "video." + safeExtension, allowsSelfSignedCertificates: false,
            prefersFiniteRangeResponse: true, playbackTraceID: playbackTraceID,
            jellyfinMediaPath: nil, upstreamIsNetworkLibraryBridge: false)
    }

    func ownsAirPlayOriginal(_ url: URL) -> Bool {
        let parts = url.path.split(separator: "/")
        guard url.scheme == "http", url.host == "127.0.0.1", url.query == nil,
              url.user == nil, url.password == nil, url.fragment == nil,
              parts.count == 3, parts[0] == "media" else { return false }
        let token = String(parts[1])
        return queue.sync {
            guard let route = routes[token], port == route.localPort else { return false }
            return url.port == Int(route.localPort.rawValue)
                && url.path == "/media/\(token)/\(route.filename)"
                && route.prefersFiniteRangeResponse && !route.isPlaylist
        }
    }

    /// Starts the same bounded upstream GET that an unconditional renderer
    /// read from byte zero would start. The caller does not wait for a reply.
    func prepareOriginalResponse(_ url: URL) -> Bool {
        let parts = url.path.split(separator: "/")
        guard url.scheme == "http", url.host == "127.0.0.1", url.query == nil,
              parts.count == 3, parts[0] == "media", !Task.isCancelled else { return false }
        let token = String(parts[1])
        return queue.sync {
            guard let route = routes[token], port == route.localPort,
                  url.port == Int(route.localPort.rawValue),
                  url.path == "/media/\(token)/\(route.filename)",
                  route.upstream.isHTTP, route.prefersFiniteRangeResponse, !route.isPlaylist,
                  !route.originalReadStarted,
                  !route.upstreamIsNetworkLibraryBridge, !route.allowsSelfSignedCertificates,
                  ["http", "https"].contains(route.upstreamURL.scheme?.lowercased() ?? ""),
                  preparedOriginal == nil, originalPrefixPreparation == nil,
                  originalStartupPrefix == nil else { return false }
            let id = UUID()
            let transfer = makeTransfer(id: id, route: route, token: token,
                connection: nil, upstreamURL: route.upstreamURL, method: "GET",
                headers: ["range": "bytes=0-"])
            let deadline = DispatchTime.now() + .seconds(2)
            preparedOriginal = (token, id, deadline)
            transfer.startOriginalPreparation(on: queue)
            queue.asyncAfter(deadline: deadline) {
                guard self.preparedOriginal?.transferID == id else { return }
                self.discardPreparedOriginal(for: token)
            }
            return true
        }
    }

    // Accessed on the proxy queue, which also serializes the prepared transfer.
    private func discardPreparedOriginal(for token: String) {
        guard let slot = preparedOriginal, slot.route == token else { return }
        preparedOriginal = nil
        transfers[slot.transferID]?.abandonOriginalPreparation()
    }

    /// Explicit preparation for the first open-ended original GET. This stage
    /// is opt-in and is independent of the coordinator's observation-only I/O.
    func prepareOriginalStartupPrefix(_ url: URL, byteCount: Int) async throws -> Int {
        let parts = url.path.split(separator: "/")
        guard url.host == "127.0.0.1", url.query == nil, parts.count == 3,
              parts[0] == "media", (1...PlaybackOriginalStartupPrefix.maximumBytes).contains(byteCount) else {
            return 0
        }
        try Task.checkCancellation()
        let token = String(parts[1])
        let id = UUID()
        let task = queue.sync { () -> Task<PlaybackOriginalStartupPrefix?, Error>? in
            guard let route = routes[token], url.port == Int(route.localPort.rawValue),
                  url.path == "/media/\(token)/\(route.filename)",
                  route.upstream.isHTTP, route.prefersFiniteRangeResponse, !route.isPlaylist,
                  !route.upstreamIsNetworkLibraryBridge, !route.allowsSelfSignedCertificates,
                  preparedOriginal == nil, originalPrefixPreparation == nil,
                  originalStartupPrefix == nil else { return nil }
            let task = Task { try await PlaybackOriginalStartupPrefix.fetch(route.upstreamURL, count: byteCount) }
            originalPrefixPreparation = (token, id, task)
            return task
        }
        guard let task else { return 0 }
        defer {
            queue.sync {
                if originalPrefixPreparation?.id == id { originalPrefixPreparation = nil }
            }
        }
        return try await withTaskCancellationHandler {
            let prefix = try await task.value
            try Task.checkCancellation()
            return queue.sync {
                guard !Task.isCancelled, originalPrefixPreparation?.id == id, let prefix else { return 0 }
                originalStartupPrefix = (token, id, prefix)
                queue.asyncAfter(deadline: .now() + .seconds(2)) {
                    if self.originalStartupPrefix?.id == id { self.originalStartupPrefix = nil }
                }
                DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.proxy_transfer_finished", details: [
                        "stage": "originalPrefixPrepared", "bytes": String(prefix.data.count),
                        "playbackTraceID": routes[token]?.playbackTraceID ?? "-",
                        "measurementBoundary": "sourceReadForPreload"
                    ])
                return prefix.data.count
            }
        } onCancel: {
            task.cancel()
            self.queue.async {
                if self.originalPrefixPreparation?.id == id || self.originalStartupPrefix?.id == id {
                    self.discardOriginalPrefix(for: token)
                }
            }
        }
    }

    // Accessed only on the proxy queue.
    private func discardOriginalPrefix(for token: String) {
        if originalPrefixPreparation?.route == token {
            originalPrefixPreparation?.task.cancel()
            originalPrefixPreparation = nil
        }
        if originalStartupPrefix?.route == token { originalStartupPrefix = nil }
    }

    func register(
        upstreamURL: URL,
        filename: String,
        allowsSelfSignedCertificates: Bool,
        prefersFiniteRangeResponse: Bool = false,
        playbackTraceID: String? = nil,
        jellyfinMediaPath: String? = nil,
        upstreamIsNetworkLibraryBridge: Bool = false,
        confinesUpstreamOrigin: Bool = false
    ) async throws -> URL {
        if upstreamIsNetworkLibraryBridge {
            guard upstreamURL.scheme == "http", upstreamURL.host == "127.0.0.1",
                  upstreamURL.port != nil, upstreamURL.user == nil, upstreamURL.password == nil,
                  upstreamURL.query == nil, upstreamURL.fragment == nil else {
                throw URLError(.badURL)
            }
        }
        return try await register(upstream: .http(upstreamURL), filename: filename,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            prefersFiniteRangeResponse: prefersFiniteRangeResponse, playbackTraceID: playbackTraceID,
            jellyfinMediaPath: jellyfinMediaPath, upstreamIsNetworkLibraryBridge: upstreamIsNetworkLibraryBridge,
            confinesUpstreamOrigin: confinesUpstreamOrigin)
    }

    private func register(upstream: Upstream, filename: String, allowsSelfSignedCertificates: Bool,
                          prefersFiniteRangeResponse: Bool, playbackTraceID: String?, jellyfinMediaPath: String?,
                          upstreamIsNetworkLibraryBridge: Bool, confinesUpstreamOrigin: Bool = false) async throws -> URL {
        let port = try await healthyListenerPort()
        try Task.checkCancellation()
        let token = UUID().uuidString.lowercased()
        let safeFilename = filename
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
        var components = URLComponents()
        components.scheme = "http"
        components.host = "127.0.0.1"
        components.port = Int(port.rawValue)
        components.path = "/media/\(token)/\(safeFilename)"
        guard let url = components.url else { throw URLError(.badURL) }
        let registered = await withCheckedContinuation { continuation in
            queue.async {
                guard self.port == port else { continuation.resume(returning: false); return }
                let cutoff = Date().addingTimeInterval(-6 * 60 * 60)
                for (expired, route) in self.routes where route.createdAt <= cutoff {
                    route.startupPrimer?.cancel()
                    route.pinnedTransport?.invalidate()
                    self.discardOriginalPrefix(for: expired)
                    self.discardPreparedOriginal(for: expired)
#if DEBUG
                    if self.candidateSegmentLease?.route == expired { self.cancelCandidateSegmentRetry() }
#endif
                    self.cancelReaderTransfers(for: expired, reason: "routeExpired")
                    self.vodPlaylistCache.remove(route: expired)
                }
                self.routes = self.routes.filter { $0.value.createdAt > cutoff }
                self.routes[token] = Route(
                    upstream: upstream,
                    allowsSelfSignedCertificates: allowsSelfSignedCertificates,
                    filename: safeFilename,
                    isPlaylist: upstream.isHTTP && !upstreamIsNetworkLibraryBridge && upstream.url.pathExtension.lowercased() == "m3u8",
                    prefersFiniteRangeResponse: prefersFiniteRangeResponse,
                    upstreamIsNetworkLibraryBridge: upstreamIsNetworkLibraryBridge,
                    confinesUpstreamOrigin: confinesUpstreamOrigin,
                    playbackTraceID: playbackTraceID?.isEmpty == false ? playbackTraceID : nil,
                    jellyfinMediaPath: jellyfinMediaPath,
                    localPort: port,
                    createdAt: Date(),
                    pinnedTransport: allowsSelfSignedCertificates
                        ? PlaybackPinnedRouteTransport(upstreamURL: upstream.url) : nil
                )
                continuation.resume(returning: true)
            }
        }
        guard registered else { throw URLError(.cannotConnectToHost) }
        if Task.isCancelled {
            unregister(url)
            throw CancellationError()
        }
        return url
    }

    private func cancelReaderTransfers(for token: String, reason: String) {
        for transfer in readerTransfers.values where transfer.routeToken == token { transfer.cancel(reason) }
    }

    private func revokeReaderRoutes(on port: NWEndpoint.Port?) {
        guard let port else { return }
        let tokens = routes.compactMap { token, route in !route.upstream.isHTTP && route.localPort == port ? token : nil }
        for token in tokens {
            routes[token] = nil
            cancelReaderTransfers(for: token, reason: "listenerInvalidated")
        }
    }

    /// Slow cellular manifests can exceed AVFoundation's initial resource wait.
    /// Fetch text before creating the decoder; its subsequent VOD read is local.
    /// Optional from-head priming only starts after complete VOD validation.
    /// It never waits for segment generation on the preparation return path.
    func prewarmVODPlaylist(_ url: URL, primesFirstSegment: Bool = false) async throws -> Bool {
        try Task.checkCancellation()
        guard url.host == "127.0.0.1" else { return false }
        // An adopted speculative candidate has already filled the route cache.
        // The renderer's own GET will apply the new playhead and resume primer.
        if !primesFirstSegment, hasReusableVODPlaylist(url) { return true }
        let permit = PlaybackStartupPrimerPermit()
        let preparationID = UUID()
        let registered = queue.sync { () -> Bool in
            let parts = url.path.split(separator: "/")
            guard parts.count == 3, parts[0] == "media", let route = routes[String(parts[1])],
                  route.isPlaylist, url.port == Int(route.localPort.rawValue) else { return false }
            manifestPreparations[preparationID] = (permit, String(parts[1]), route.localPort)
            return true
        }
        guard registered else { return false }
        defer { queue.sync { _ = manifestPreparations.removeValue(forKey: preparationID) } }
        do { return try await withTaskCancellationHandler(operation: {
            try await withThrowingTaskGroup(of: Bool.self) { group in
                group.addTask { try await self.loadVODPlaylist(url, primesFirstSegment: primesFirstSegment,
                    permit: permit, preparationID: preparationID) }
                group.addTask {
                    try await Task.sleep(nanoseconds: 35_000_000_000)
                    throw URLError(.timedOut)
                }
                defer { group.cancelAll() }
                return try await group.next() ?? false
            }
        }, onCancel: {
            permit.cancel()
            guard primesFirstSegment else { return }
            let parts = url.path.split(separator: "/")
            guard parts.count >= 3, parts[0] == "media" else { return }
            let token = String(parts[1])
            self.queue.async {
                guard let route = self.routes[token], url.port == Int(route.localPort.rawValue) else { return }
                route.startupPrimer?.cancel()
            }
        }) } catch {
            // The local reader closing is not proof that its proxy upstream
            // stopped. Cancel only the transfers attached to this preparation.
            permit.cancel()
            throw error
        }
    }

    func hasReusableVODPlaylist(_ url: URL) -> Bool {
        let parts = url.path.split(separator: "/")
        guard url.host == "127.0.0.1", parts.count == 3, parts[0] == "media" else { return false }
        return queue.sync {
            let token = String(parts[1])
            guard let route = routes[token], route.isPlaylist, parts[2] == route.filename,
                  url.port == Int(route.localPort.rawValue) else { return false }
            return vodPlaylistCache.data(route: token, url: route.upstreamURL) != nil
        }
    }

    private func loadVODPlaylist(_ url: URL, primesFirstSegment: Bool, permit: PlaybackStartupPrimerPermit,
                                preparationID: UUID) async throws -> Bool {
        let configuration = URLSessionConfiguration.ephemeral
        // The proxy buffers a complete manifest before sending its headers.
        // Use the enclosing 35-second prewarm deadline, rather than expiring
        // an otherwise progressing child manifest at 30 seconds.
        configuration.timeoutIntervalForRequest = 35
        configuration.timeoutIntervalForResource = 35
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = ["X-Nastart-Manifest-Preparation": preparationID.uuidString]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let started = ProcessInfo.processInfo.systemUptime
        let trace = queue.sync { routes[String(url.path.split(separator: "/")[1])]?.playbackTraceID }
        func report(_ stage: String, _ before: TimeInterval, _ bytes: Int) {
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.hls_warmup_" + stage, details: [
                    "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(trace),
                    "elapsedMs": String(Int((ProcessInfo.processInfo.systemUptime - before) * 1_000)),
                    "bytes": String(bytes)
                ])
        }
        var rootRequest = URLRequest(url: url)
        rootRequest.networkServiceType = .responsiveData
        let (root, response) = try await session.data(for: rootRequest)
        report("root", started, root.count)
        try Task.checkCancellation()
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let text = String(data: root, encoding: .utf8), text.hasPrefix("#EXTM3U") else {
            throw URLError(.cannotParseResponse)
        }
        if text.components(separatedBy: .newlines).contains("#EXT-X-ENDLIST") {
            let cached = hasReusableVODPlaylist(url)
            if cached && primesFirstSegment { startStartupPrimer(text: text, playlistURL: url, permit: permit) }
            return cached
        }
        guard text.contains("#EXT-X-STREAM-INF:"),
              let child = text.components(separatedBy: .newlines)
                .map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) })
                .first(where: { !$0.isEmpty && !$0.hasPrefix("#") }).flatMap(URL.init(string:)),
              child.scheme == url.scheme, child.host == url.host, child.port == url.port,
              child.path.hasPrefix(url.deletingLastPathComponent().path + "/child/") else { return false }
        let childStarted = ProcessInfo.processInfo.systemUptime
        var childRequest = URLRequest(url: child)
        childRequest.networkServiceType = .responsiveData
        let (childData, childResponse) = try await session.data(for: childRequest)
        report("media", childStarted, childData.count)
        try Task.checkCancellation()
        guard (childResponse as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let cached = hasReusableVODPlaylist(url)
        if cached && primesFirstSegment, let text = String(data: childData, encoding: .utf8) {
            startStartupPrimer(text: text, playlistURL: child, permit: permit)
        }
        return cached
    }

    private func startStartupPrimer(text: String, playlistURL: URL, permit: PlaybackStartupPrimerPermit) {
        guard !Task.isCancelled,
              let local = PlaybackHLSStartupPrimerPolicy.candidate(in: text, playlistURL: playlistURL) else { return }
        queue.sync {
            guard permit.isActive else { return }
            startStartupPrimer(local, startSeconds: 0)
        }
    }

    // Called when the playback request already has a complete media playlist.
    // Reuse those bytes and start a one-shot range without awaiting the
    // optional primer or issuing a second manifest request.
    private func startResumePrimer(text: String, playlistURL: URL, seconds: Double) {
        queue.async {
            guard let local = PlaybackHLSStartupPrimerPolicy.candidate(
                in: text, playlistURL: playlistURL, startSeconds: seconds) else { return }
            self.startStartupPrimer(local, startSeconds: seconds)
        }
    }

    private func startStartupPrimer(_ local: URL, startSeconds: Double) {
        let parts = local.path.split(separator: "/")
        guard parts.count == 4, parts[0] == "media", parts[2] == "child" else { return }
        let token = String(parts[1])
        guard let route = routes[token], local.port == Int(route.localPort.rawValue),
              route.startupPrimer == nil, (route.playlistStartSeconds ?? 0) == startSeconds,
              startSeconds == 0 || route.resumePrimerSeconds == startSeconds,
              route.jellyfinMediaPath != nil,
              let upstream = route.children.url(for: String(parts[3])),
              upstream.scheme == route.upstreamURL.scheme, upstream.host == route.upstreamURL.host,
              upstream.port == route.upstreamURL.port,
              let ordinal = PlaybackHLSRequestDiagnostics.segmentOrdinal(upstream),
              startSeconds > 0 || ordinal == 0 else { return }
        let localPort = route.localPort
        let primer = PlaybackHLSStartupPrimer(url: local, traceID: route.playbackTraceID,
            startSeconds: startSeconds, segmentOrdinal: ordinal) { [weak self] in
            self?.queue.async { [weak self] in
                guard let self else { return }
                for transfer in self.transfers.values {
                    transfer.cancelStartupPrimerIfOwned(byRoute: token, port: localPort)
                }
            }
        }
        routes[token]?.startupPrimer = primer
        primer.start()
    }

    private func listenerPort() async throws -> NWEndpoint.Port {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                if let port = self.port {
                    continuation.resume(returning: port)
                    return
                }
                self.listenerWaiters.append { result in
                    continuation.resume(with: result)
                }
                guard self.listener == nil else { return }
                self.startListener()
            }
        }
    }

    /// A listener can retain its last ready port after an iOS network or app
    /// lifecycle transition even though new loopback requests no longer reach
    /// the proxy. Verify the HTTP handler before handing its URL to FFmpeg.
    private func healthyListenerPort() async throws -> NWEndpoint.Port {
        try Task.checkCancellation()
        let firstPort = try await listenerPort()
        let firstHealthy = await respondsOnLoopback(firstPort)
        try Task.checkCancellation()
        if firstHealthy { return firstPort }
        DiagnosticLogStore.shared.record(.warning,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_listener_restarting",
            details: ["port": String(firstPort.rawValue)])
        await invalidateListener(ifUsing: firstPort)
        let replacementPort = try await listenerPort()
        let replacementHealthy = await respondsOnLoopback(replacementPort)
        try Task.checkCancellation()
        guard replacementHealthy else {
            await invalidateListener(ifUsing: replacementPort)
            throw URLError(.cannotConnectToHost)
        }
        return replacementPort
    }

    private func respondsOnLoopback(_ port: NWEndpoint.Port) async -> Bool {
        guard let url = URL(string: "http://127.0.0.1:\(port.rawValue)/health") else {
            return false
        }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 1.5
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return response is HTTPURLResponse
        } catch {
            return false
        }
    }

    private func invalidateListener(ifUsing stalePort: NWEndpoint.Port) async {
        await withCheckedContinuation { continuation in
            queue.async {
                if self.port?.rawValue == stalePort.rawValue {
                    if let slot = self.preparedOriginal { self.discardPreparedOriginal(for: slot.route) }
#if DEBUG
                    if self.candidateSegmentLease?.port == stalePort { self.cancelCandidateSegmentRetry() }
#endif
                    self.revokeReaderRoutes(on: stalePort)
                    self.listener?.cancel()
                    self.listener = nil
                    self.port = nil
                }
                continuation.resume()
            }
        }
    }

    private func startListener() {
        do {
            let parameters = NWParameters.tcp
            parameters.allowLocalEndpointReuse = true
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
            let listener = try NWListener(using: parameters, on: .any)
            self.listener = listener
            listener.stateUpdateHandler = { [weak self, weak listener] state in
                guard let self, self.listener === listener else { return }
                switch state {
                case .ready:
                    guard let port = listener?.port else {
                        self.failListener(URLError(.cannotCreateFile))
                        return
                    }
                    self.port = port
                    DiagnosticLogStore.shared.record(.info,
                        categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.media.proxy_listener_ready",
                        details: ["port": String(port.rawValue)])
                    let waiters = self.listenerWaiters
                    self.listenerWaiters.removeAll()
                    waiters.forEach { $0(.success(port)) }
                case .failed(let error):
                    DiagnosticLogStore.shared.record(.warning,
                        categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.media.proxy_listener_failed",
                        details: ["state": "failed", "error": String(describing: error)])
                    self.failListener(error)
                case .waiting(let error):
                    DiagnosticLogStore.shared.record(.warning,
                        categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.media.proxy_listener_failed",
                        details: ["state": "waiting", "error": String(describing: error)])
                    self.failListener(error)
                case .cancelled:
                    self.failListener(URLError(.cannotConnectToHost))
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                self?.accept(connection)
            }
            listener.start(queue: queue)
        } catch {
            failListener(error)
        }
    }

    private func failListener(_ error: Error) {
        if let slot = preparedOriginal { discardPreparedOriginal(for: slot.route) }
#if DEBUG
        cancelCandidateSegmentRetry()
#endif
        revokeReaderRoutes(on: port)
        listener?.cancel()
        listener = nil
        port = nil
        let waiters = listenerWaiters
        listenerWaiters.removeAll()
        waiters.forEach { $0(.failure(error)) }
    }

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveRequest(on: connection, buffer: Data())
    }

    private func receiveRequest(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 32 * 1024) {
            [weak self] data, _, isComplete, error in
            guard let self else { return }
            var requestData = buffer
            if let data { requestData.append(data) }
            let headerDelimiter = Data([13, 10, 13, 10])
            if requestData.range(of: headerDelimiter) != nil {
                self.handleRequest(requestData, on: connection,
                    initialReadComplete: isComplete, initialReadError: error)
                return
            }
            if error != nil || isComplete || requestData.count > 64 * 1024 {
                self.sendError(400, on: connection)
                return
            }
            self.receiveRequest(on: connection, buffer: requestData)
        }
    }

    private func handleRequest(_ data: Data, on connection: NWConnection,
                               initialReadComplete: Bool, initialReadError: NWError?) {
        guard
            let header = String(data: data, encoding: .isoLatin1),
            let requestLine = header.components(separatedBy: "\r\n").first
        else {
            sendError(400, on: connection)
            return
        }
        let requestParts = requestLine.split(separator: " ", maxSplits: 2).map(String.init)
        guard requestParts.count == 3,
              requestParts[0] == "GET" || requestParts[0] == "HEAD" else {
            sendError(405, on: connection)
            return
        }
        let requestTarget = requestParts[1]
        let requestComponents = URLComponents(
            string: "http://127.0.0.1\(requestTarget.hasPrefix("/") ? requestTarget : "/\(requestTarget)")"
        )
        let path = requestComponents?.path ?? requestTarget.split(separator: "?", maxSplits: 1).first.map(String.init) ?? ""
        let pathParts = path.split(separator: "/", omittingEmptySubsequences: true)
        guard pathParts.count >= 2, pathParts[0] == "media" else {
            sendError(404, on: connection)
            return
        }
        let token = String(pathParts[1])
        guard let route = routes[token] else {
            DiagnosticLogStore.shared.record(.warning,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_request_rejected",
                details: ["reason": "missingRoute", "routeCount": String(routes.count)])
            sendError(404, on: connection)
            return
        }
        var headers: [String: String] = [:]
        var repeatedReaderHeader = false
#if DEBUG
        var repeatedCandidateSessionHeader = false
#endif
        for line in header.components(separatedBy: "\r\n").dropFirst() {
            if line.isEmpty { break }
            guard let separator = line.firstIndex(of: ":") else { continue }
            let key = line[..<separator].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            if headers.updateValue(value, forKey: key) != nil {
                if ["range", "if-range", "content-length", "transfer-encoding"].contains(key) {
                    repeatedReaderHeader = true
                }
#if DEBUG
                if key == "x-playback-session-id" { repeatedCandidateSessionHeader = true }
#endif
            }
        }
        if case let .networkReader(reader, origin, byteCount) = route.upstream {
            guard let requestComponents, requestTarget.hasPrefix("/"), requestComponents.query == nil,
                  requestComponents.fragment == nil, path == "/media/\(token)/\(route.filename)" else {
                sendError(404, on: connection); return
            }
            guard initialReadError == nil, data.count <= 16 * 1024,
                  !repeatedReaderHeader, headers["transfer-encoding"] == nil,
                  ["HTTP/1.0", "HTTP/1.1"].contains(requestParts[2]),
                  headers["content-length"].map({ $0 == "0" }) ?? true,
                  data.range(of: Data([13, 10, 13, 10]))?.upperBound == data.endIndex else {
                sendError(400, on: connection); return
            }
            // This local capability does not advertise a validator. An
            // If-Range supplied by the decoder therefore cannot match it.
            let range = headers["if-range"] == nil ? headers["range"] : nil
            guard let interval = MediaRangePolicy.readerRange(range, totalLength: byteCount) else {
                sendError(416, on: connection, extraHeaders: "Content-Range: bytes */\(byteCount)\r\n")
                return
            }
            guard readerTransfers.values.lazy.filter({ $0.routeToken == token }).prefix(4).count < 4 else {
                sendError(503, on: connection, extraHeaders: "Retry-After: 1\r\n")
                return
            }
            let id = UUID()
            if let localURL = URL(string: "http://127.0.0.1:\(route.localPort.rawValue)\(requestTarget)") {
                route.requestDiagnostics.record(localURL: localURL, upstreamURL: origin, transferID: id, childID: nil)
            }
            let transfer = NetworkMediaProxyTransfer(queue: queue, connection: connection,
                routeToken: token, reader: reader, interval: interval, partial: range != nil,
                head: requestParts[0] == "HEAD", traceID: route.playbackTraceID, id: id) { [weak self] in
                    self?.readerTransfers[id] = nil
                }
            readerTransfers[id] = transfer
            transfer.start(watchClient: !initialReadComplete)
            return
        }
        let requestedUpstreamURL: URL
        if route.upstreamIsNetworkLibraryBridge {
            guard path == "/media/\(token)/\(route.filename)", requestComponents?.percentEncodedQuery == nil else {
                sendError(404, on: connection)
                return
            }
            requestedUpstreamURL = route.upstreamURL
        } else if pathParts.count == 4, pathParts[2] == "child" {
            guard let child = route.children.url(for: String(pathParts[3])) else {
                sendError(404, on: connection)
                return
            }
            requestedUpstreamURL = child
        } else if let redirected = requestComponents?.queryItems?.first(where: {
            $0.name.caseInsensitiveCompare("u") == .orderedSame
        })?.value,
           let redirectedURL = URL(string: redirected),
           ["http", "https"].contains(redirectedURL.scheme?.lowercased() ?? "") {
            requestedUpstreamURL = redirectedURL
        } else {
            requestedUpstreamURL = route.upstreamURL
        }
        if route.confinesUpstreamOrigin {
            // A playlist child can inherit the master request's token. Bind
            // authenticated requests to the configured origin before sending.
            guard PlaybackConnectionContext.make(url: requestedUpstreamURL) == PlaybackConnectionContext.make(url: route.upstreamURL),
                  requestedUpstreamURL.user == nil, requestedUpstreamURL.password == nil,
                  requestComponents?.percentEncodedQuery == nil else {
                sendError(403, on: connection)
                return
            }
        }
        var manifestPermit: PlaybackStartupPrimerPermit?
        if let identity = headers["x-nastart-manifest-preparation"] {
            guard requestParts[0] == "GET", requestedUpstreamURL.pathExtension.lowercased() == "m3u8",
                  let id = UUID(uuidString: identity), let preparation = manifestPreparations[id],
                  preparation.route == token, preparation.port == route.localPort,
                  preparation.permit.isActive else { sendError(410, on: connection); return }
            manifestPermit = preparation.permit
        }

        let isStartupPrimer = headers["x-nastart-startup-primer"] == "1"
        if isStartupPrimer && (requestParts[0] != "GET" || headers["range"] != "bytes=0-0"
            || pathParts.count != 4 || pathParts[2] != "child") {
            sendError(400, on: connection); return
        }
        if isStartupPrimer && (route.startupPrimer?.accepts(path: "/" + pathParts.joined(separator: "/")) != true) {
            sendError(410, on: connection); return
        }
        let childID = pathParts.count == 4 && pathParts[2] == "child" ? String(pathParts[3]) : nil
#if DEBUG
        let clientSession = headers["x-playback-session-id"]
        let validClientSession = !repeatedCandidateSessionHeader && (clientSession.map {
            !$0.isEmpty && $0.utf8.count <= 128 && $0.utf8.allSatisfy { byte in
                (48...57).contains(byte) || (65...90).contains(byte) || (97...122).contains(byte)
                    || byte == 45 || byte == 95
            }
        } ?? true)
        let hasOtherPrivateHeader = headers.keys.contains { key in
            key.hasPrefix("if-") || (key.hasPrefix("x-") && key != "x-playback-session-id")
                || ["authorization", "cookie", "range", "transfer-encoding"].contains(key)
        }
        if let lease = candidateSegmentLease, lease.route == token, lease.port == route.localPort,
           lease.segments.contains(requestedUpstreamURL),
           let childID, path == "/media/\(token)/child/\(childID)", requestTarget == path,
           requestParts[0] == "GET", ["HTTP/1.0", "HTTP/1.1"].contains(requestParts[2]),
           initialReadError == nil, data.count <= 16 * 1024, !repeatedReaderHeader, headers["content-length"] == nil,
           data.range(of: Data([13, 10, 13, 10]))?.upperBound == data.endIndex,
           validClientSession, !hasOtherPrivateHeader {
            let fallback: () -> Void = { [weak self] in
                self?.handleRequest(data, on: connection,
                    initialReadComplete: initialReadComplete, initialReadError: initialReadError)
            }
            if let transfer = lease.transfer,
               transfer.join(connection, url: requestedUpstreamURL, clientSession: clientSession,
                   fallback: fallback) { return }
            if !lease.used {
                let transfer = PlaybackCandidateSegmentRetry(url: requestedUpstreamURL,
                    clientSession: clientSession, queue: queue, trace: route.playbackTraceID) { [weak self] in
                        if self?.candidateSegmentLease?.id == lease.id {
                            self?.candidateSegmentLease?.transfer = nil
                        }
                    }
                candidateSegmentLease?.used = true
                candidateSegmentLease?.transfer = transfer
                if transfer.join(connection, url: requestedUpstreamURL, clientSession: clientSession, fallback: fallback) {
                    transfer.start()
                    return
                }
            }
        } else if let lease = candidateSegmentLease, lease.route == token, !lease.used,
                  childID != nil, requestedUpstreamURL.pathExtension.lowercased() == "ts" {
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_started", details: [
                    "stage": "candidateSegmentProbeBypassed",
                    "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(route.playbackTraceID),
                    "manifestMember": String(lease.segments.contains(requestedUpstreamURL)),
                    "clientSessionValid": String(validClientSession),
                    "clientSessionPresent": String(clientSession != nil),
                    "otherPrivateHeader": String(hasOtherPrivateHeader),
                    "rangePresent": String(headers["range"] != nil),
                    "contentLengthPresent": String(headers["content-length"] != nil),
                    "requestIsExact": String(requestTarget == path),
                    "requestFramingComplete": String(data.range(of: Data([13, 10, 13, 10]))?.upperBound == data.endIndex)
                ])
        }
#endif
        let originalRootGET = route.prefersFiniteRangeResponse && !route.isPlaylist && requestParts[0] == "GET"
            && path == "/media/\(token)/\(route.filename)"
        let originalGET = originalRootGET && requestComponents?.percentEncodedQuery == nil
        let requestedRange = MediaRangePolicy.requestedRange(headers["range"] ?? "bytes=0-")
        if originalRootGET, requestedRange != nil {
            routes[token]?.originalReadStarted = true
        }
        let canAdoptOriginal = requestedRange == .offset(start: 0, end: nil)
            && !headers.keys.contains { $0.hasPrefix("if-") || $0.hasPrefix("x-nastart-")
                || ["authorization", "cookie", "x-emby-token"].contains($0) }
        if originalRootGET, let slot = preparedOriginal, slot.route == token {
            if originalGET, canAdoptOriginal, DispatchTime.now() < slot.deadline,
               let transfer = transfers[slot.transferID],
               transfer.adoptOriginalPreparation(connection, initialReadComplete: initialReadComplete,
                                                 initialReadError: initialReadError) {
                preparedOriginal = nil
                if let localURL = URL(string: "http://127.0.0.1:\(route.localPort.rawValue)\(requestTarget)") {
                    route.requestDiagnostics.record(localURL: localURL, upstreamURL: requestedUpstreamURL,
                        transferID: slot.transferID, childID: nil)
                }
                return
            }
            if requestedRange != nil { discardPreparedOriginal(for: token) }
        }
        let transferID = UUID()
        if let localURL = URL(string: "http://127.0.0.1:\(route.localPort.rawValue)\(requestTarget)") {
            route.requestDiagnostics.record(localURL: localURL, upstreamURL: requestedUpstreamURL,
                transferID: transferID, childID: childID)
        }
        var originalPrefix: PlaybackOriginalStartupPrefix?
        if originalGET, requestedRange == .offset(start: 0, end: nil) {
            if originalStartupPrefix?.route == token,
               !headers.keys.contains(where: { $0.hasPrefix("if-") || $0 == "authorization" || $0 == "cookie" }) {
                originalPrefix = originalStartupPrefix?.prefix
            }
            discardOriginalPrefix(for: token)
        }
        let transfer = makeTransfer(id: transferID, route: route, token: token,
            connection: connection, upstreamURL: requestedUpstreamURL, method: requestParts[0],
            headers: headers, childID: childID, isStartupPrimer: isStartupPrimer, originalPrefix: originalPrefix)
        if let manifestPermit, !manifestPermit.registerCancellation({ [weak self, weak transfer] in
            self?.queue.async { transfer?.cancelManifestPreparation() }
        }) {
            transfers[transferID] = nil
            sendError(410, on: connection)
            return
        }
        transfer.start(initialReadComplete: initialReadComplete, initialReadError: initialReadError)
    }

    private func makeTransfer(id: UUID, route: Route, token: String, connection: NWConnection?,
                              upstreamURL: URL, method: String, headers: [String: String],
                              childID: String? = nil, isStartupPrimer: Bool = false,
                              originalPrefix: PlaybackOriginalStartupPrefix? = nil) -> AuthenticatedMediaProxyTransfer {
        let transfer = AuthenticatedMediaProxyTransfer(
            connection: connection, upstreamURL: upstreamURL, method: method, requestHeaders: headers,
            diagnosticTransferID: id, isStartupPrimer: isStartupPrimer, originalPrefix: originalPrefix,
            allowsSelfSignedCertificates: route.allowsSelfSignedCertificates,
            pinnedTransport: route.pinnedTransport,
            prefersFiniteRangeResponse: route.prefersFiniteRangeResponse,
            upstreamIsNetworkLibraryBridge: route.upstreamIsNetworkLibraryBridge,
            rejectsRedirects: route.confinesUpstreamOrigin,
            isPlaylist: route.isPlaylist
                && upstreamURL.pathExtension.lowercased() == "m3u8",
            isHLSChildRequest: route.isPlaylist
                && upstreamURL.pathExtension.lowercased() != "m3u8",
            playbackTraceID: route.playbackTraceID,
            jellyfinMediaPath: route.jellyfinMediaPath,
            playlistToken: token,
            playlistFilename: route.filename,
            playlistPort: route.localPort,
            playlistStartSeconds: route.playlistStartSeconds,
            playlistChildren: route.children,
            vodPlaylistCache: vodPlaylistCache,
            playlistChildID: childID,
            onResumePlaylist: route.resumePrimerSeconds.map { seconds in
                { [weak self] text, playlistURL in
                    self?.startResumePrimer(text: text, playlistURL: playlistURL, seconds: seconds)
                }
            }
        ) { [weak self] in
            self?.queue.async {
                self?.transfers[id] = nil
                if self?.preparedOriginal?.transferID == id { self?.preparedOriginal = nil }
            }
        }
        transfers[id] = transfer
        return transfer
    }

    private func sendError(_ statusCode: Int, on connection: NWConnection, extraHeaders: String = "") {
        let reason = HTTPURLResponse.localizedString(forStatusCode: statusCode).capitalized
        let response = "HTTP/1.1 \(statusCode) \(reason)\r\n\(extraHeaders)Content-Length: 0\r\nConnection: close\r\n\r\n"
        connection.send(content: Data(response.utf8), isComplete: true, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}

/// Low-frequency timing for one Reader-backed local Range response. Each
/// delivered chunk splits its interval into waiting for the Reader to return
/// the chunk and waiting for the local player socket to accept it. Times use
/// monotonic system uptime. This is local delivery evidence only: it carries
/// no URL, account, path or payload and is not an upstream throughput sample.
enum AuthenticatedMediaProxyBodyCoalescer {
    static let defaultMinimumFlushBytes = 256 * 1024
    static let defaultMaximumHoldSeconds: TimeInterval = 0.025

    /// Holds small mid-stream callbacks briefly so loopback `NWConnection.send`
    /// receives coalesced 256–512 KB writes instead of one write per TCP packet.
    /// First body chunk and EOF always flush immediately to preserve TTFB.
    static func shouldWaitForMore(
        pendingBytes: Int,
        hasSentFirstChunk: Bool,
        upstreamCompleted: Bool,
        minimumBytes: Int = defaultMinimumFlushBytes
    ) -> Bool {
        guard hasSentFirstChunk, !upstreamCompleted, pendingBytes > 0, minimumBytes > 0 else {
            return false
        }
        return pendingBytes < minimumBytes
    }

    /// Coalesces adjacent small upstream `Data` callbacks into a single send
    /// buffer up to `maxBytes`, avoiding loopback `NWConnection.send` storms.
    static func dequeue(from chunks: inout [Data], pendingBytes: inout Int, maxBytes: Int) -> Data? {
        guard maxBytes > 0, pendingBytes > 0, !chunks.isEmpty else { return nil }
        let targetBytes = min(maxBytes, pendingBytes)
        let first = chunks[0]
        if first.count > targetBytes {
            chunks[0] = first.subdata(in: targetBytes..<first.count)
            pendingBytes -= targetBytes
            return first.subdata(in: 0..<targetBytes)
        }
        if first.count == targetBytes || chunks.count == 1 {
            chunks.removeFirst()
            pendingBytes -= first.count
            return first
        }
        var combined = Data()
        combined.reserveCapacity(targetBytes)
        var consumedChunks = 0
        while consumedChunks < chunks.count, combined.count < targetBytes {
            let remaining = targetBytes - combined.count
            let next = chunks[consumedChunks]
            if next.count <= remaining {
                combined.append(next)
                consumedChunks += 1
            } else {
                combined.append(next.subdata(in: 0..<remaining))
                chunks[consumedChunks] = next.subdata(in: remaining..<next.count)
                break
            }
        }
        if consumedChunks > 0 {
            chunks.removeFirst(consumedChunks)
        }
        pendingBytes -= combined.count
        return combined.isEmpty ? nil : combined
    }
}

enum PlaybackProxyTermination {
    static func isCancelledReaderTerminal(_ terminal: String) -> Bool {
        terminal == "playerClosedRequest" || terminal == "cancelled" || terminal.hasPrefix("cancelled:")
    }

    static func cancellationReason(source: String, error: Error?) -> String? {
        guard let error else { return nil }
        if ["routeRevoked", "manifestPreparationCancelled", "originalPreparationAbandoned"].contains(source) {
            return source
        }
        guard source.hasPrefix("client") || source.hasPrefix("playlist") else { return nil }
        if (error as? URLError)?.code == .cancelled || error is CancellationError { return "playerClosedRequest" }
        if case NWError.posix(let code) = error,
           [POSIXErrorCode.EPIPE, .ECONNRESET, .ENOTCONN, .ECANCELED].contains(code) {
            return "playerClosedRequest"
        }
        return nil
    }
}

struct NetworkMediaProxyTransferTimeline: Equatable, Sendable {
    enum Phase: String, Sendable { case reader, consumer }

    struct Summary: Equatable, Sendable {
        var startedAt: TimeInterval
        var endedAt: TimeInterval
        var chunks = 0
        var bytes: Int64 = 0
        var firstOffset: Int64?
        var endOffset: Int64?
        var readerWait: TimeInterval = 0
        var consumerWait: TimeInterval = 0
        var maxReaderWait: TimeInterval = 0
        var maxConsumerWait: TimeInterval = 0
        var pending: Phase?
        var pendingWait: TimeInterval = 0
        // Inside the Reader wait, for a Reader that reports it: how long its
        // reads queued behind an earlier read on the same connection, and how
        // long they spent on that connection. The rest of the Reader wait is
        // scheduling between the two.
        var readerReads = 0
        var readerQueueWait: TimeInterval = 0
        var readerReadTime: TimeInterval = 0
        var maxReaderQueueWait: TimeInterval = 0
        var maxReaderReadTime: TimeInterval = 0

        var wall: TimeInterval { max(0, endedAt - startedAt) }

        /// True when a trailing window closed with zero delivered bytes and
        /// zero reader wait while blocked purely on consumer backpressure.
        var isEmptyConsumerDisconnect: Bool {
            chunks == 0 && bytes == 0 && readerWait == 0 && pending == .consumer
        }

        var isEmptyRead: Bool {
            bytes == 0 && chunks == 0 && !isEmptyConsumerDisconnect
                && (pending == .reader || readerReads > 0 || readerWait > 0)
        }

        /// The side that held this window. A side must cover at least half
        /// the window and twice the other side's wait to be named alone.
        var dominantWait: String {
            let wall = max(self.wall, 0.001)
            if readerWait + consumerWait < wall * 0.5 { return "unattributed" }
            if readerWait >= wall * 0.5, readerWait >= consumerWait * 2 { return "reader" }
            if consumerWait >= wall * 0.5, consumerWait >= readerWait * 2 { return "consumer" }
            return "mixed"
        }

        func fields(terminalKind: String? = nil) -> [String: String] {
            func ms(_ value: TimeInterval) -> String { String(Int((value * 1000).rounded())) }
            let cancelled = terminalKind.map(PlaybackProxyTermination.isCancelledReaderTerminal) ?? false
            var fields = [
                "windowStartUptimeMs": ms(startedAt), "windowEndUptimeMs": ms(endedAt),
                "windowMs": ms(wall), "chunks": "\(chunks)", "windowBytes": "\(bytes)",
                "w0": isEmptyRead && !cancelled ? "1" : "0",
                "readerWaitMs": ms(readerWait), "consumerWaitMs": ms(consumerWait),
                "maxReaderWaitMs": ms(maxReaderWait), "maxConsumerWaitMs": ms(maxConsumerWait),
                "dominantWait": dominantWait,
                "deliveredOffsets": firstOffset.flatMap { start in
                    endOffset.map { "\(start)-\($0 - 1)" }
                } ?? "none"
            ]
            if isEmptyRead { fields["readerZeroWindowKind"] = cancelled ? "cancelled" : "readerWait" }
            if let terminalKind { fields["readerTerminalKind"] = terminalKind }
            if let pending {
                fields["pendingWait"] = pending.rawValue
                fields["pendingWaitMs"] = ms(pendingWait)
            }
            if readerReads > 0 {
                fields["readerReads"] = "\(readerReads)"
                fields["readerQueueWaitMs"] = ms(readerQueueWait)
                fields["readerReadMs"] = ms(readerReadTime)
                fields["maxReaderQueueWaitMs"] = ms(maxReaderQueueWait)
                fields["maxReaderReadMs"] = ms(maxReaderReadTime)
            }
            return fields
        }

        mutating func add(_ timing: NetworkMediaReadTimingRecorder.Summary?) {
            guard let timing, timing.reads > 0 else { return }
            readerReads += timing.reads
            readerQueueWait += timing.queueWait
            readerReadTime += timing.readTime
            maxReaderQueueWait = max(maxReaderQueueWait, timing.maxQueueWait)
            maxReaderReadTime = max(maxReaderReadTime, timing.maxReadTime)
        }

        mutating func add(offset: Int64, bytes count: Int, readerWait: TimeInterval,
                          consumerWait: TimeInterval, now: TimeInterval) {
            chunks += 1
            bytes += Int64(count)
            if firstOffset == nil { firstOffset = offset }
            endOffset = offset + Int64(count)
            self.readerWait += readerWait
            self.consumerWait += consumerWait
            maxReaderWait = max(maxReaderWait, readerWait)
            maxConsumerWait = max(maxConsumerWait, consumerWait)
            endedAt = now
        }

        mutating func close(pending phase: Phase?, wait: TimeInterval, now: TimeInterval) {
            if let phase, wait > 0 {
                pending = phase
                pendingWait = wait
                switch phase {
                case .reader:
                    readerWait += wait; maxReaderWait = max(maxReaderWait, wait)
                case .consumer:
                    consumerWait += wait; maxConsumerWait = max(maxConsumerWait, wait)
                }
            }
            endedAt = max(endedAt, now)
        }
    }

    let reportInterval: TimeInterval
    private(set) var window: Summary
    private(set) var total: Summary

    init(startedAt: TimeInterval, reportInterval: TimeInterval = 1) {
        self.reportInterval = reportInterval
        window = Summary(startedAt: startedAt, endedAt: startedAt)
        total = Summary(startedAt: startedAt, endedAt: startedAt)
    }

    /// Adds one delivered chunk and returns the closed window once it spans
    /// the report interval. A long single wait closes in one window.
    /// `readTiming` is what the Reader reported for the reads behind this chunk.
    mutating func record(offset: Int64, bytes: Int, readerWait: TimeInterval,
                         consumerWait: TimeInterval, now: TimeInterval,
                         readTiming: NetworkMediaReadTimingRecorder.Summary? = nil) -> Summary? {
        window.add(offset: offset, bytes: bytes, readerWait: readerWait,
                   consumerWait: consumerWait, now: now)
        total.add(offset: offset, bytes: bytes, readerWait: readerWait,
                  consumerWait: consumerWait, now: now)
        window.add(readTiming)
        total.add(readTiming)
        guard now - window.startedAt >= reportInterval else { return nil }
        let closed = window
        window = Summary(startedAt: now, endedAt: now)
        return closed
    }

    /// Closes the open window and the transfer total. An unfinished wait at
    /// termination is charged to the phase that was still waiting.
    /// `readTiming` is a read the Reader finished without delivering a chunk:
    /// one that failed, or one the transfer no longer wanted.
    mutating func finish(pending phase: Phase?, wait: TimeInterval, now: TimeInterval,
                         readTiming: NetworkMediaReadTimingRecorder.Summary? = nil)
        -> (window: Summary?, total: Summary) {
        window.close(pending: phase, wait: wait, now: now)
        total.close(pending: phase, wait: wait, now: now)
        window.add(readTiming)
        total.add(readTiming)
        let open = window.chunks > 0 || window.pending != nil || window.readerReads > 0 ? window : nil
        window = Summary(startedAt: now, endedAt: now)
        return (open, total)
    }
}

/// Reader credentials and version validation stay in NetworkMedia. The local
/// transport sends one chunk at a time; a slow client naturally delays reads.
/// Lifecycle, socket operations and the pending send live on the proxy queue.
private final class NetworkMediaProxyTransfer: @unchecked Sendable {
    let routeToken: String
    private let queue: DispatchQueue
    private let connection: NWConnection
    private let reader: any NetworkMediaByteReader
    private let interval: MediaRangePolicy.ContentRange
    private let partial: Bool
    private let head: Bool
    private let traceID: String?
    private let id: UUID
    private let onFinish: () -> Void
    private var task: Task<Void, Never>?
    private var idle: DispatchWorkItem?
    private var pendingSend: (UUID, CheckedContinuation<Void, Error>)?
    private var cancellation: String?

    init(queue: DispatchQueue, connection: NWConnection, routeToken: String,
         reader: any NetworkMediaByteReader, interval: MediaRangePolicy.ContentRange,
         partial: Bool, head: Bool, traceID: String?, id: UUID, onFinish: @escaping () -> Void) {
        self.queue = queue; self.connection = connection; self.routeToken = routeToken
        self.reader = reader; self.interval = interval; self.partial = partial; self.head = head
        self.traceID = traceID; self.id = id; self.onFinish = onFinish
    }

    func start(watchClient: Bool) {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.cancel("clientDisconnected")
            default: break
            }
        }
        if watchClient {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { [weak self] data, _, _, error in
                // A client may half-close its write direction and still
                // consume the entire response. Only errors or a second
                // request (unsupported on this socket) stop the transfer.
                if error != nil || data?.isEmpty == false { self?.cancel("clientDisconnected") }
            }
        }
        touch()
        task = Task { [self] in await run() }
    }

    func cancel(_ reason: String) {
        guard cancellation == nil else { return }
        cancellation = reason
        task?.cancel()
        closeSocket()
    }

    private func closeSocket() {
        idle?.cancel()
        idle = nil
        if let pendingSend {
            self.pendingSend = nil
            pendingSend.1.resume(throwing: CancellationError())
        }
        connection.stateUpdateHandler = nil
        connection.cancel()
    }

    private func touch() {
        idle?.cancel()
        let timeout = DispatchWorkItem { [weak self] in self?.cancel("readerIdleTimeout") }
        idle = timeout
        queue.asyncAfter(deadline: .now() + 30, execute: timeout)
    }

    private func send(_ data: Data?, final: Bool = false) async throws {
        try Task.checkCancellation()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                guard self.cancellation == nil else { continuation.resume(throwing: CancellationError()); return }
                let token = UUID()
                self.pendingSend = (token, continuation)
                self.touch()
                self.connection.send(content: data, contentContext: final ? .finalMessage : .defaultMessage,
                    isComplete: true, completion: .contentProcessed { error in
                        guard let pending = self.pendingSend, pending.0 == token else { return }
                        self.pendingSend = nil
                        if let error { pending.1.resume(throwing: error) } else { pending.1.resume() }
                    })
            }
        }
    }

    private func run() async {
        let started = ProcessInfo.processInfo.systemUptime
        let status = partial ? 206 : 200
        let length = interval.bodyLength
        var headers = "HTTP/1.1 \(partial ? "206 Partial Content" : "200 OK")\r\nContent-Length: \(length)\r\nAccept-Ranges: bytes\r\nContent-Type: application/octet-stream\r\nConnection: close\r\n"
        if partial {
            headers += "Content-Range: bytes \(interval.start)-\(interval.end)/\(interval.totalLength)\r\n"
        }
        let header = Data((headers + "\r\n").utf8)
        var sentHeaders = false
        var delivered: Int64 = 0
        var outcome = "complete"
        var errorKind: String?
        var responseStatus = status
        // The proxy waits on exactly one side at a time: the Reader for the
        // next chunk, or the local player socket for the chunk just read.
        var timeline = NetworkMediaProxyTransferTimeline(startedAt: started)
        var phase = NetworkMediaProxyTransferTimeline.Phase.reader
        var phaseStartedAt = started
        let timingBase = timingFields()
        // A Reader that can tell queueing from time on its connection reports
        // each read here; the chunk that read produced takes it on arrival.
        let readTiming = NetworkMediaReadTimingRecorder()
        do {
            if head {
                try await send(header, final: true)
            } else {
                while delivered < length {
                    let offset = interval.start + delivered
                    let count = min(MediaRangePolicy.upstreamWindowBytes, length - delivered)
                    let windowEnd = delivered + count
                    try await reader.stream(offset: offset, count: count, timing: readTiming) { data in
                        try Task.checkCancellation()
                        let arrived = ProcessInfo.processInfo.systemUptime
                        let readerWait = arrived - phaseStartedAt
                        let chunkReadTiming = readTiming.take()
                        phase = .consumer
                        phaseStartedAt = arrived
                        guard !data.isEmpty, Int64(data.count) <= windowEnd - delivered else {
                            outcome = "invalidReaderChunk"
                            throw NetworkMediaPlaybackError.invalidRangeResponse
                        }
                        do {
                            if !sentHeaders {
                                sentHeaders = true
                                try await send(header)
                            }
                            try await send(data)
                        } catch {
                            outcome = "clientSendError"
                            throw error
                        }
                        let accepted = ProcessInfo.processInfo.systemUptime
                        phase = .reader
                        phaseStartedAt = accepted
                        if let closed = timeline.record(offset: interval.start + delivered, bytes: data.count,
                                                        readerWait: readerWait, consumerWait: accepted - arrived,
                                                        now: accepted, readTiming: chunkReadTiming) {
                            recordWindow(closed, base: timingBase, closedBy: "sampleInterval")
                        }
                        if delivered == 0 {
                            var firstChunk = [
                                "stage": "readerFirstChunkDelivered", "transportScope": "networkReader",
                                "measurementBoundary": "readerDelivery",
                                "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(traceID),
                                "transferID": id.uuidString, "bytes": "\(data.count)",
                                "readerToDeliveryMs": "\(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))"
                            ]
                            // How much of a request's first-chunk delay was
                            // spent behind an earlier read, and how much reading.
                            if chunkReadTiming.reads > 0 {
                                firstChunk["firstReadQueueWaitMs"] = "\(Int((chunkReadTiming.queueWait * 1000).rounded()))"
                                firstChunk["firstReadMs"] = "\(Int((chunkReadTiming.readTime * 1000).rounded()))"
                            }
                            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                                messageKey: "diagnostics.media.proxy_transfer_started", details: firstChunk)
                            PlaybackColdStartTracer.shared.recordFirstByte(
                                traceID: traceID,
                                responseKind: responseStatus == 206 ? .directRange206 : .directHTTP(responseStatus),
                                httpStatus: responseStatus
                            )
                        }
                        delivered += Int64(data.count)
                        PlaybackDownloadMeter.shared.receive(bytes: data.count, traceID: traceID)
                    }
                    guard delivered == windowEnd else {
                        outcome = "shortReaderWindow"
                        throw NetworkMediaPlaybackError.invalidRangeResponse
                    }
                }
                phase = .consumer
                phaseStartedAt = ProcessInfo.processInfo.systemUptime
                do { try await send(nil, final: true) } catch {
                    outcome = "clientSendError"
                    throw error
                }
            }
        } catch {
            if Task.isCancelled || error is CancellationError {
                outcome = "cancelled"
            } else if outcome == "clientSendError",
                      PlaybackProxyTermination.cancellationReason(source: "clientBodySend", error: error) != nil {
                outcome = "clientDisconnected"
            } else if outcome == "complete" {
                // Not raised by the chunk checks or the socket send above.
                outcome = "readerError"
            }
            if outcome == "readerError" || outcome == "clientSendError" {
                errorKind = Self.safeErrorKind(error)
            }
            if !sentHeaders, !head, !Task.isCancelled {
                switch error {
                case WebDAVPlaybackFailure.coolingDown: responseStatus = 429
                case WebDAVPlaybackFailure.unauthorized, NetworkMediaError.http(401): responseStatus = 401
                default: responseStatus = 502
                }
                let reason = HTTPURLResponse.localizedString(forStatusCode: responseStatus)
                let errorHeader = Data("HTTP/1.1 \(responseStatus) \(reason)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
                try? await send(errorHeader, final: true)
            }
        }
        let finishedAt = ProcessInfo.processInfo.systemUptime
        let unfinished = outcome != "complete"
        let closing = timeline.finish(pending: unfinished ? phase : nil,
                                      wait: unfinished ? finishedAt - phaseStartedAt : 0, now: finishedAt,
                                      readTiming: readTiming.take())
        let result = (delivered, outcome, responseStatus)
        queue.async { [self] in
            let terminal = Self.terminalKind(outcome: result.1, cancellation: cancellation)
            if !head, let open = closing.window {
                recordWindow(open, base: timingBase, closedBy: "transferEnd", terminalKind: terminal)
            }
            var details = [
                "stage": "readerTransferFinished", "transportScope": "networkReader",
                "measurementBoundary": "readerDelivery", "adaptiveMeasurementBoundary": "ineligibleReaderDelivery",
                "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(traceID),
                "transferID": id.uuidString, "method": head ? "HEAD" : "GET",
                "range": "bytes=\(interval.start)-\(interval.end)", "status": "\(result.2)",
                "deliveredBytes": "\(result.0)", "expectedBytes": head ? "0" : "\(length)",
                "result": cancellation ?? result.1,
                // Distinguishes a finite Range that ended normally, a player
                // that closed or replaced its request, and a real read error.
                "terminalKind": terminal,
                "finishedUptimeMs": "\(Int((finishedAt * 1000).rounded()))"
            ]
            if let errorKind { details["errorKind"] = errorKind }
            if !head {
                for (key, value) in closing.total.fields() where key != "dominantWait" && key != "w0" {
                    details["total" + key.prefix(1).uppercased() + key.dropFirst()] = value
                }
                details["totalDominantWait"] = closing.total.dominantWait
            }
            let cancelled = PlaybackProxyTermination.isCancelledReaderTerminal(terminal)
            DiagnosticLogStore.shared.record(cancelled || result.1 == "complete" ? .info : .warning,
                categoryKey: "diagnostics.category.media",
                messageKey: cancelled ? "diagnostics.media.proxy_transfer_cancelled" : "diagnostics.media.proxy_transfer_finished",
                details: details)
            closeSocket()
            task = nil
            onFinish()
        }
    }

    private func recordWindow(_ window: NetworkMediaProxyTransferTimeline.Summary, base: [String: String],
                              closedBy: String, terminalKind: String? = nil) {
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_progress",
            details: base.merging(window.fields(terminalKind: terminalKind)) { _, new in new }.merging([
                "stage": "readerTimingWindow", "windowClosedBy": closedBy,
                "emptyConsumerDisconnect": String(window.isEmptyConsumerDisconnect)
            ]) { _, new in new })
    }

    private func timingFields() -> [String: String] {
        [
            "transportScope": "networkReader", "measurementBoundary": "readerDelivery",
            "adaptiveMeasurementBoundary": "ineligibleReaderDelivery",
            "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(traceID),
            "transferID": id.uuidString, "method": head ? "HEAD" : "GET",
            "range": "bytes=\(interval.start)-\(interval.end)"
        ]
    }

    static func terminalKind(outcome: String, cancellation: String?) -> String {
        switch cancellation {
        case "clientDisconnected": return "playerClosedRequest"
        case "readerIdleTimeout": return "idleTimeout"
        case let reason?: return "cancelled:" + reason
        case nil: break
        }
        switch outcome {
        case "complete": return "rangeComplete"
        case "cancelled": return "cancelled"
        case "clientDisconnected": return "playerClosedRequest"
        case "clientSendError": return "playerSocketError"
        default: return "readerFailure"
        }
    }

    /// Error identity without messages, which could include paths or hosts.
    static func safeErrorKind(_ error: Error) -> String {
        if let error = error as? WebDAVPlaybackFailure {
            switch error {
            case .unauthorized: return "webdav.server401"
            case .coolingDown: return "webdav.localCooldown"
            case .unreachable: return "webdav.unreachable"
            }
        }
        if let error = error as? NetworkMediaPlaybackError { return "networkMedia.\(error)" }
        if let error = error as? URLError { return "url.\(error.code.rawValue)" }
        let ns = error as NSError
        let domain = ns.domain.utf8.count <= 64 && ns.domain.allSatisfy {
            $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "_")
        } ? ns.domain : "other"
        return "\(domain).\(ns.code)"
    }
}

private struct PlaybackOriginalStartupPrefix: Sendable {
    static let maximumBytes = 256 * 1024
    let data: Data
    let totalLength: Int64
    let etag: String

    private final class RejectRedirects: NSObject, URLSessionTaskDelegate, Sendable {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    static func fetch(_ url: URL, count: Int) async throws -> Self? {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 2
        configuration.timeoutIntervalForResource = 2
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        request.setValue("bytes=0-\(count - 1)", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if let token = AuthenticatedMediaProxyTransfer.authenticationToken(from: url) {
            request.setValue(token, forHTTPHeaderField: "X-Emby-Token")
        }
        let (bytes, response) = try await session.bytes(for: request, delegate: RejectRedirects())
        guard let response = response as? HTTPURLResponse, response.url == url,
              let range = MediaRangePolicy.validatedPartialResponse(statusCode: response.statusCode,
                  contentRange: response.value(forHTTPHeaderField: "Content-Range"), expectedStart: 0),
              range.bodyLength == Int64(count), range.totalLength > range.bodyLength,
              response.expectedContentLength == range.bodyLength, acceptsRepresentation(response),
              let etag = strongETag(response.value(forHTTPHeaderField: "ETag")) else {
            return nil
        }
        var data = Data()
        data.reserveCapacity(count)
        for try await byte in bytes {
            guard data.count < count else { return nil }
            data.append(byte)
        }
        guard data.count == count else { return nil }
        return Self(data: data, totalLength: range.totalLength, etag: etag)
    }

    static func strongETag(_ value: String?) -> String? {
        guard let value, value.count >= 2, value.first == "\"", value.last == "\"",
              value.utf8.dropFirst().dropLast().allSatisfy({
                  $0 == 0x21 || (0x23...0x7e).contains($0) || $0 >= 0x80
              }) else { return nil }
        return value
    }

    static func validatorEvidence(_ response: HTTPURLResponse, upstreamURL: URL,
                                  usesPinnedTrust: Bool, isBridge: Bool) -> [String: String] {
        let etag = response.value(forHTTPHeaderField: "ETag")
        let tagKind: String
        if strongETag(etag) != nil {
            tagKind = "strong"
        } else if let etag {
            tagKind = etag.hasPrefix("W/") && strongETag(String(etag.dropFirst(2))) != nil ? "weak" : "invalid"
        } else {
            tagKind = "missing"
        }
        return [
            "originalETagKind": tagKind,
            "originalLastModifiedPresent": String(response.value(forHTTPHeaderField: "Last-Modified") != nil),
            "originalURLUnchanged": String(response.url == upstreamURL),
            "originalPrefixCompatibleHeaders": String(acceptsRepresentation(response)),
            "originalPrefixTransportSupported": String(!usesPinnedTrust && !isBridge)
        ]
    }

    static func acceptsRepresentation(_ response: HTTPURLResponse) -> Bool {
        let cacheControl = response.value(forHTTPHeaderField: "Cache-Control") ?? ""
        let vary = response.value(forHTTPHeaderField: "Vary")?.lowercased() ?? ""
        return (response.value(forHTTPHeaderField: "Content-Encoding").map { $0.lowercased() == "identity" } ?? true)
            && !cacheControl.lowercased().split(separator: ",").contains {
                $0.trimmingCharacters(in: .whitespaces) == "no-store"
            }
            && (vary.isEmpty || vary == "accept-encoding")
    }
}

private final class PlaybackStartupPrimerPermit: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    private var cancellations: [@Sendable () -> Void] = []
    var isActive: Bool { lock.lock(); defer { lock.unlock() }; return !cancelled }
    func registerCancellation(_ action: @escaping @Sendable () -> Void) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard !cancelled else { return false }
        cancellations.append(action)
        return true
    }
    func cancel() {
        lock.lock()
        guard !cancelled else { lock.unlock(); return }
        cancelled = true
        let actions = cancellations
        cancellations.removeAll()
        lock.unlock()
        actions.forEach { $0() }
    }
}

private final class PlaybackHLSStartupPrimer: @unchecked Sendable {
    private let url: URL
    private let traceID: String?
    private let startSeconds: Double
    private let segmentOrdinal: Int
    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.nastart.startup-segment-primer")
    private var connection: NWConnection?
    private var timeout: DispatchWorkItem?
    private var stopped = false

    private let onCancel: @Sendable () -> Void
    init(url: URL, traceID: String?, startSeconds: Double, segmentOrdinal: Int,
         onCancel: @escaping @Sendable () -> Void) {
        self.url = url
        self.traceID = traceID
        self.startSeconds = startSeconds
        self.segmentOrdinal = segmentOrdinal
        self.onCancel = onCancel
    }

    func start() {
        lock.lock(); defer { lock.unlock() }
        guard !stopped, connection == nil, let port = url.port.flatMap({ NWEndpoint.Port(rawValue: UInt16($0)) }) else { return }
        // A one-shot loopback request has no automatic HTTP retries. The proxy
        // still owns the authenticated upstream task, telemetry and cancellation.
        let connection = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection else { return }
            switch state {
            case .ready:
                let request = "GET \(self.url.path) HTTP/1.1\r\nHost: 127.0.0.1\r\nRange: bytes=0-0\r\nX-Nastart-Startup-Primer: 1\r\nConnection: close\r\n\r\n"
                connection.send(content: Data(request.utf8), completion: .contentProcessed { [weak self] error in
                    if error != nil { self?.cancel() } else { self?.read(connection, data: Data()) }
                })
            case .failed, .cancelled: self.cancel()
            default: break
            }
        }
        let timeout = DispatchWorkItem { [weak self] in self?.cancel() }
        self.timeout = timeout
        queue.asyncAfter(deadline: .now() + 5, execute: timeout)
        connection.start(queue: queue)
    }

    func accepts(path: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return !stopped && connection != nil && path == url.path
    }

    private func read(_ connection: NWConnection, data: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] chunk, _, complete, error in
            guard let self else { return }
            let received = data + (chunk ?? Data())
            if let boundary = received.range(of: Data("\r\n\r\n".utf8)) {
                let lines = String(decoding: received[..<boundary.lowerBound], as: UTF8.self).components(separatedBy: "\r\n")
                let status = lines.first?.split(separator: " ").dropFirst().first.flatMap { Int($0) } ?? 0
                var headers: [String: String] = [:]
                for line in lines.dropFirst() {
                    guard let colon = line.firstIndex(of: ":") else { continue }
                    headers[String(line[..<colon]).lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                }
                guard PlaybackHLSStartupPrimerPolicy.accepts(status: status,
                    contentRange: headers["content-range"], contentLength: headers["content-length"]) else { self.cancel(); return }
                let bodyCount = received.distance(from: boundary.upperBound, to: received.endIndex)
                if bodyCount == 1 { self.finish(complete: true); return }
                if bodyCount > 1 { self.cancel(); return }
            }
            guard error == nil, !complete, received.count < 16 * 1024 else { self.cancel(); return }
            self.read(connection, data: received)
        }
    }

    func cancel() { finish(complete: false) }

    private func finish(complete: Bool) {
        lock.lock()
        guard !stopped else { lock.unlock(); return }
        stopped = true
        let connection = self.connection; self.connection = nil
        timeout?.cancel(); timeout = nil
        lock.unlock()
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        if !complete { onCancel() }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.startup_segment_primer",
            details: ["result": complete ? "complete" : "stopped", "playbackTraceID": traceID ?? "-",
                      "startSeconds": String(startSeconds), "segmentOrdinal": String(segmentOrdinal), "optional": "true"])
    }
}

// Keep long authenticated segment URLs in the route, rather than duplicating
// and percent-encoding them in every line sent to AVPlayer. The route owns the
// index so nested playlists and repeated requests share stable, isolated IDs.
private final class PlaybackPlaylistContext {
    let baseURL: URL
    let key: String
    let inheritedQueryItems: [URLQueryItem]

    init(_ baseURL: URL) {
        self.baseURL = baseURL
        key = baseURL.absoluteString
        let names = Set(["api_key", "apikey", "token", "access_token",
                         "deviceid", "mediasourceid", "playsessionid"])
        inheritedQueryItems = (URLComponents(url: baseURL, resolvingAgainstBaseURL: false)?.queryItems ?? [])
            .filter { names.contains($0.name.lowercased()) }
    }

    func resolve(_ uri: String) -> URL? {
        guard let target = URL(string: uri, relativeTo: baseURL)?.absoluteURL,
              ["http", "https"].contains(target.scheme?.lowercased() ?? "") else { return nil }
        guard !inheritedQueryItems.isEmpty,
              var components = URLComponents(url: target, resolvingAgainstBaseURL: false) else { return target }
        var items = components.queryItems ?? []
        let names = Set(items.map { $0.name.lowercased() })
        items.append(contentsOf: inheritedQueryItems.filter { !names.contains($0.name.lowercased()) })
        components.queryItems = items
        return components.url ?? target
    }
}

#if DEBUG
/// The experimental candidate owns at most one ordinary full TS response.
/// URLSession callbacks, peer attachment and route revocation share the proxy queue.
private final class PlaybackCandidateSegmentRetry: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private struct Peer {
        let connection: NWConnection
        let fallback: () -> Void
    }
    private static let maximumBytes = 4 * 1024 * 1024
    private let url: URL
    private let clientSession: String?
    private let queue: DispatchQueue
    private let trace: String?
    private let finished: () -> Void
    private var peers: [ObjectIdentifier: Peer] = [:]
    private var acceptedPeers = 0
    private var session: URLSession?
    private var expectedBytes: Int?
    private var body = Data()
    private var accepting = true
    private var ended = false

    init(url: URL, clientSession: String?, queue: DispatchQueue, trace: String?, finished: @escaping () -> Void) {
        self.url = url
        self.clientSession = clientSession
        self.queue = queue
        self.trace = trace
        self.finished = finished
    }

    static func segmentURLs(_ data: Data, mediaURL: URL, root: URL) -> Set<URL>? {
        func sameOrigin(_ url: URL) -> Bool {
            url.scheme == root.scheme && url.host == root.host && url.port == root.port
                && url.user == nil && url.password == nil && url.fragment == nil
        }
        guard sameOrigin(mediaURL), let text = String(data: data, encoding: .utf8) else { return nil }
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard lines.first == "#EXTM3U", lines.last == "#EXT-X-ENDLIST" else { return nil }
        let context = PlaybackPlaylistContext(mediaURL)
        var urls = Set<URL>()
        var pendingSegment = false
        for line in lines.dropFirst().dropLast() {
            if line.hasPrefix("#EXTINF:") {
                guard !pendingSegment,
                      let seconds = Double(line.dropFirst(8).prefix { $0 != "," }),
                      seconds.isFinite, seconds > 0 else { return nil }
                pendingSegment = true
            } else if line.hasPrefix("#") {
                guard !pendingSegment,
                      line == "#EXT-X-INDEPENDENT-SEGMENTS" || line == "#EXT-X-PLAYLIST-TYPE:VOD"
                        || ["#EXT-X-VERSION:", "#EXT-X-TARGETDURATION:", "#EXT-X-MEDIA-SEQUENCE:"]
                            .contains(where: { line.hasPrefix($0) }) else { return nil }
            } else {
                guard pendingSegment, urls.count < 8192, let url = context.resolve(line),
                      sameOrigin(url), url.pathExtension.lowercased() == "ts" else { return nil }
                pendingSegment = false
                urls.insert(url)
            }
        }
        return !pendingSegment && !urls.isEmpty ? urls : nil
    }

    func join(_ connection: NWConnection, url: URL, clientSession: String?,
              fallback: @escaping () -> Void) -> Bool {
        guard self.url == url, self.clientSession == clientSession, accepting, acceptedPeers < 4 else { return false }
        let id = ObjectIdentifier(connection)
        acceptedPeers += 1
        peers[id] = Peer(connection: connection, fallback: fallback)
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.removePeer(id)
            default: break
            }
        }
        record(acceptedPeers == 1 ? "candidateSegmentProbeStarted" : "candidateSegmentProbeJoined")
        return true
    }

    func start() {
        let delegateQueue = OperationQueue()
        delegateQueue.maxConcurrentOperationCount = 1
        delegateQueue.underlyingQueue = queue
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: delegateQueue)
        self.session = session
        var request = URLRequest(url: url)
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if let token = AuthenticatedMediaProxyTransfer.authenticationToken(from: url) {
            request.setValue(token, forHTTPHeaderField: "X-Emby-Token")
        }
        session.dataTask(with: request).resume()
        queue.asyncAfter(deadline: .now() + .seconds(6)) { [weak self] in
            guard let self, !self.ended else { return }
            if self.accepting { self.fallback() }
            else { self.cancel() }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard accepting, let response = response as? HTTPURLResponse,
              response.url == url, response.statusCode == 200,
              response.value(forHTTPHeaderField: "Content-Range") == nil,
              (response.value(forHTTPHeaderField: "Content-Encoding")?.lowercased() ?? "identity") == "identity",
              response.value(forHTTPHeaderField: "Vary") == nil,
              response.value(forHTTPHeaderField: "Set-Cookie") == nil,
              ["video/mp2t", "application/octet-stream"].contains(response.mimeType?.lowercased() ?? ""),
              (1...Int64(Self.maximumBytes)).contains(response.expectedContentLength) else {
            completionHandler(.cancel)
            if accepting { fallback() }
            return
        }
        expectedBytes = Int(response.expectedContentLength)
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard accepting else { return }
        guard let expectedBytes, data.count <= expectedBytes - body.count else { fallback(); return }
        body.append(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard accepting else { return }
        guard error == nil, let expectedBytes, body.count == expectedBytes else { fallback(); return }
        accepting = false
        session.finishTasksAndInvalidate()
        self.session = nil
        record("candidateSegmentProbeReady")
        let header = Data(("HTTP/1.1 200 OK\r\nContent-Type: video/mp2t\r\n"
            + "Content-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n").utf8)
        let response = body
        body = Data()
        for (id, peer) in peers {
            peer.connection.batch {
                peer.connection.send(content: header, completion: .idempotent)
                peer.connection.send(content: response, isComplete: true, completion: .contentProcessed { [weak self] error in
                    if error == nil { self?.record("candidateSegmentProbeDelivered", bytes: response.count) }
                    self?.removePeer(id)
                })
            }
        }
        if peers.isEmpty { end() }
    }

    private func record(_ stage: String, bytes: Int? = nil) {
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_finished", details: [
                "stage": stage, "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(trace),
                "acceptedReaders": String(acceptedPeers), "bytes": String(bytes ?? body.count)
            ])
    }

    private func removePeer(_ id: ObjectIdentifier) {
        guard let peer = peers.removeValue(forKey: id) else { return }
        peer.connection.stateUpdateHandler = nil
        peer.connection.cancel()
        if !accepting, peers.isEmpty { end() }
    }

    private func fallback() {
        record("candidateSegmentProbeFallback")
        let remaining = peers.values
        peers.removeAll()
        end()
        for peer in remaining {
            peer.connection.stateUpdateHandler = nil
            peer.fallback()
        }
    }

    func cancel() {
        record("candidateSegmentProbeCancelled")
        let remaining = peers.values
        peers.removeAll()
        end()
        for peer in remaining {
            peer.connection.stateUpdateHandler = nil
            peer.connection.cancel()
        }
    }

    private func end() {
        guard !ended else { return }
        ended = true
        accepting = false
        body = Data()
        session?.invalidateAndCancel()
        session = nil
        finished()
    }
}
#endif

private final class PlaybackPlaylistChildren {
    private struct Child {
        let uri: String
        let context: PlaybackPlaylistContext
    }
    private let lock = NSLock()
    private var identifiers: [String: [String: String]] = [:]
    private var children: [String: Child] = [:]

    func identifier(for uri: String, context: PlaybackPlaylistContext) -> String? {
        // Preserve non-HTTP schemes (e.g. data keys) instead of routing them to
        // the HTTP proxy. Resolve/parse long URLs only when a segment is read.
        let path = uri.prefix { $0 != "?" && $0 != "#" }
        if let colon = path.firstIndex(of: ":"),
           !path[..<colon].contains("/"),
           !["http", "https"].contains(path[..<colon].lowercased()) { return nil }
        let ext = path.split(separator: "/").last?.split(separator: ".").last.map(String.init) ?? ""
        let safeExtension = !ext.isEmpty && ext.utf8.allSatisfy {
            (97...122).contains($0) || (48...57).contains($0)
        } ? ".\(ext)" : ""
        lock.lock()
        defer { lock.unlock() }
        if let existing = identifiers[context.key]?[uri] { return existing }
        let identifier = String(children.count, radix: 36) + safeExtension
        identifiers[context.key, default: [:]][uri] = identifier
        children[identifier] = Child(uri: uri, context: context)
        return identifier
    }

    func url(for identifier: String) -> URL? {
        lock.lock()
        let child = children[identifier]
        lock.unlock()
        return child.flatMap { $0.context.resolve($0.uri) }
    }
}

/// One registration owns this connection pool. Pinned trust must never become
/// a process-wide session decision or survive revocation of its route.
final class PlaybackPinnedRouteTransport {
    let session: URLSession
    private let origin: URL

    init(upstreamURL: URL) {
        origin = upstreamURL
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 24 * 60 * 60
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpMaximumConnectionsPerHost = 4
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.allowsCellularAccess = true
        configuration.allowsExpensiveNetworkAccess = true
        configuration.waitsForConnectivity = true
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        session = URLSession(configuration: configuration,
            delegate: PlaybackPinnedRouteTrustDelegate(host: upstreamURL.host), delegateQueue: queue)
    }

    func accepts(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty else { return false }
        func port(_ url: URL) -> Int? { url.port ?? (url.scheme?.lowercased() == "https" ? 443 : 80) }
        return scheme == origin.scheme?.lowercased()
            && host.lowercased() == origin.host?.lowercased() && port(url) == port(origin)
    }

    func invalidate() { session.invalidateAndCancel() }
    deinit { session.invalidateAndCancel() }
}

private final class PlaybackPinnedRouteTrustDelegate: NSObject, URLSessionDelegate {
    let host: String?
    init(host: String?) { self.host = host }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        // Identical pin lookup and rejection behavior to the isolated transfer.
        guard let credential = CertificatePinStore.shared.credential(
            for: challenge,
            expectedHost: host,
            context: TLSPinDiagnosticsContext(stage: "playbackPinnedRoute")
        ) else {
            completionHandler(challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust
                ? .cancelAuthenticationChallenge : .performDefaultHandling, nil)
            return
        }
        completionHandler(.useCredential, credential)
    }
}

private final class AuthenticatedMediaProxyTransfer: NSObject, URLSessionDataDelegate, URLSessionTaskDelegate {
    // Share transport connections, not request credentials or cookies. Creating
    // a session per HLS segment repeatedly pays DNS/TCP/TLS costs on WAN routes.
    private static let transportSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 24 * 60 * 60
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpMaximumConnectionsPerHost = 4
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.allowsCellularAccess = true
        configuration.allowsExpensiveNetworkAccess = true
        configuration.waitsForConnectivity = true
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        return URLSession(configuration: configuration, delegate: nil, delegateQueue: queue)
    }()
    private var usesSharedTransport = false
    // Metrics can arrive after finish() releases session. Preserve the selected
    // transport instead of comparing optional session identities at callback time.
    private var selectedTransportScope = "unselected"
    private var connection: NWConnection?
    private let upstreamURL: URL
    private let method: String
    private let requestHeaders: [String: String]
    private let allowsSelfSignedCertificates: Bool
    private let pinnedTransport: PlaybackPinnedRouteTransport?
    private let prefersFiniteRangeResponse: Bool
    private let upstreamIsNetworkLibraryBridge: Bool
    private let rejectsRedirects: Bool
    private let isPlaylist: Bool
    private let isHLSChildRequest: Bool
    private let playbackTraceID: String?
    private let jellyfinMediaPath: String?
    // Task indices restart for every transfer, including concurrent HLS
    // children. Correlate metrics/completion without exposing request URLs.
    private let diagnosticTransferID: String
    private var playlistDeliveryDiagnostics = PlaybackPlaylistDeliveryDiagnostics()
    private let playlistToken: String?
    private let playlistFilename: String?
    private let playlistPort: NWEndpoint.Port?
    private let playlistStartSeconds: Double?
    private let playlistChildren: PlaybackPlaylistChildren
    private let vodPlaylistCache: PlaybackVODPlaylistCache
    private let playlistChildID: String?
    private let onResumePlaylist: ((String, URL) -> Void)?
    private let playlistContext: PlaybackPlaylistContext
    private let completion: () -> Void
    private let finishLock = NSLock()
    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var finished = false
    private var didSendResponseHeaders = false
    private var responseStartOffset: Int64?
    private var responseEndOffset: Int64?
    private var expectedBodyBytes: Int64?
    private var deliveredBodyBytes: Int64 = 0
    private var retryAttempts = 0
    private var consecutiveRetryFailures = 0
    private var bodyBytesAtTaskStart: Int64 = 0
    private var activeRequestedRange: String?
    private var activeRequestedRangeStart: Int64?
    private var resolvingSuffixLength = false
    private var suffixTotalLength: Int64?
    private var suffixValidator: String?
    private var originalPrefix: PlaybackOriginalStartupPrefix?
    private var originalPrefixValidator: (etag: String, totalLength: Int64)?
    private var pendingOriginalPrefixBytes = 0
    private let preparesOriginalResponse: Bool
    private var heldOriginalHeader: Data?
    private var heldOriginalCompletion = false
    private var preparedOriginalIdentity: (url: URL?, total: Int64, etag: String?)?
    private var preparedOriginalTaskID: Int?
    private var lastStatusCode: Int?
    private let isStartupPrimer: Bool
    private let startedAt = Date()
    private let startedUptime = ProcessInfo.processInfo.systemUptime
    private let bufferLock = NSLock()
    // Keep received chunks independent after they leave the URLSession
    // callback. Mutating one large Data buffer while a slice is still owned by
    // NWConnection.send can trip Swift Data's copy-on-write assertion during
    // long Range transfers.
    private var pendingBodyChunks: [Data] = []
    private var pendingBodyBytes = 0
    private var playlistBody = Data()
    private var playlistStatusCode = 200
    private var playlistContentType = "application/vnd.apple.mpegurl"
    private var playlistExpectedBodyBytes: Int64?
    private var responseTotalLength: Int64?
    private var isSendingBody = false
    private var didSendFirstBodyChunk = false
    private var coalesceFlushItem: DispatchWorkItem?
    private let coalesceQueue = DispatchQueue(label: "nastart.proxy.bodyCoalesce", qos: .userInitiated)
    private var suspendedDataTask: URLSessionDataTask?
    private var suspendedSinceUptime: TimeInterval?
    private var upstreamSuspendedSeconds: TimeInterval = 0
    private var upstreamSuspendCount = 0
    private var upstreamCompleted = false
    private var didScheduleConnectionClose = false
    private var didRecordColdStartFirstByte = false
    private var upstreamTaskIndex = 0
    private let taskDiagnostics = PlaybackProxyTaskDiagnostics()
    private var bodyWindowSampler = PlaybackBodyWindowSampler()
    private var retriesUncompactedPlaylist = false
    private var usesCompactedPlaylistQuery = false
#if DEBUG
    private var firstShapedSendAt: TimeInterval?
    private var shapedBodyBytes: Int64 = 0
    private var shapedWindowStartedAt: TimeInterval?
    private var shapedWindowBytes: Int64 = 0
#endif
    private let sendChunkSize = 512 * 1024
    private let coalesceMinimumBytes = AuthenticatedMediaProxyBodyCoalescer.defaultMinimumFlushBytes
    private let coalesceMaxWaitSeconds = AuthenticatedMediaProxyBodyCoalescer.defaultMaximumHoldSeconds
    private let highWaterMark = 8 * 1024 * 1024
    private let lowWaterMark = 3 * 1024 * 1024
    private let preparedHighWaterMark = 64 * 1024
    private let preparedMaximumBytes = 256 * 1024
    private let maximumConsecutiveRetryFailures = 5
    private let maximumMediaSegmentBytes = MediaRangePolicy.upstreamWindowBytes

    private var clientUsesChunkedMediaResponse: Bool {
        guard !prefersFiniteRangeResponse else { return false }
        guard !isPlaylist, !isHLSChildRequest else { return false }
        return clientRequestsThroughEnd
    }

    private var clientUsesContinuousRangeResponse: Bool {
        guard prefersFiniteRangeResponse, !isPlaylist, !isHLSChildRequest else { return false }
        return clientRequestsThroughEnd
    }

    private var clientRequestsThroughEnd: Bool {
        let value = requestHeaders["range"] ?? "bytes=0-"
        if case .suffix = MediaRangePolicy.requestedRange(value) { return true }
        return MediaRangePolicy.isOpenEnded(value)
    }

    private var proxyKind: String {
        if isPlaylist { return "hlsPlaylist" }
        if isHLSChildRequest { return "hlsChild" }
        return "mediaRange"
    }

    private var hlsRole: String {
        guard isPlaylist || isHLSChildRequest else { return "-" }
        let path = upstreamURL.path.lowercased()
        let ext = upstreamURL.pathExtension.lowercased()
        if ext == "m3u8" {
            if path.contains("master") { return "masterPlaylist" }
            return "mediaPlaylist"
        }
        if ["m4s", "ts", "mp4", "aac", "mp3", "ac3", "vtt"].contains(ext) {
            return "segment"
        }
        if ["key", "bin"].contains(ext) {
            return "key"
        }
        return ext.isEmpty ? "unknown" : ext
    }

    private var coldStartResponseKind: PlaybackColdStartTracer.ResponseKind {
        if isPlaylist || isHLSChildRequest {
            switch hlsRole {
            case "masterPlaylist": return .hlsMaster
            case "mediaPlaylist": return .hlsPlaylist
            case "segment": return .hlsSegment
            default: return isPlaylist ? .hlsPlaylist : .hlsSegment
            }
        }
        let status = lastStatusCode ?? 200
        return status == 206 ? .directRange206 : .directHTTP(status)
    }

    private var diagnosticContext: [String: String] {
        [
            "proxyKind": proxyKind,
            "startupPrimer": String(isStartupPrimer),
            "hlsRole": hlsRole,
            "pathExtension": upstreamURL.pathExtension.lowercased().isEmpty
                ? "-"
                : upstreamURL.pathExtension.lowercased(),
            "upstreamTaskIndex": "\(upstreamTaskIndex)",
            "transferID": diagnosticTransferID,
            "playlistChildID": playlistChildID ?? "root",
            "segmentOrdinal": isHLSChildRequest
                ? PlaybackHLSRequestDiagnostics.segmentOrdinal(upstreamURL).map(String.init) ?? "unknown" : "-",
            "playbackTraceID": playbackTraceID ?? "-",
            "transportScope": selectedTransportScope
        ]
    }

    private func diagnosticDetails(_ details: [String: String]) -> [String: String] {
        var fields = diagnosticContext.merging(details) { _, new in new }
        if upstreamIsNetworkLibraryBridge {
            fields["measurementBoundary"] = "bridgeDelivery"
            fields["upstreamKind"] = "networkLibraryBridge"
        }
        return fields
    }

    init(
        connection: NWConnection?,
        upstreamURL: URL,
        method: String,
        requestHeaders: [String: String],
        diagnosticTransferID: UUID = UUID(),
        isStartupPrimer: Bool = false,
        originalPrefix: PlaybackOriginalStartupPrefix? = nil,
        allowsSelfSignedCertificates: Bool,
        pinnedTransport: PlaybackPinnedRouteTransport?,
        prefersFiniteRangeResponse: Bool,
        upstreamIsNetworkLibraryBridge: Bool,
        rejectsRedirects: Bool,
        isPlaylist: Bool,
        isHLSChildRequest: Bool,
        playbackTraceID: String?,
        jellyfinMediaPath: String?,
        playlistToken: String?,
        playlistFilename: String?,
        playlistPort: NWEndpoint.Port?,
        playlistStartSeconds: Double? = nil,
        playlistChildren: PlaybackPlaylistChildren,
        vodPlaylistCache: PlaybackVODPlaylistCache,
        playlistChildID: String? = nil,
        onResumePlaylist: ((String, URL) -> Void)? = nil,
        completion: @escaping () -> Void
    ) {
        self.connection = connection
        self.preparesOriginalResponse = connection == nil
        self.upstreamURL = upstreamURL
        self.method = method
        self.requestHeaders = requestHeaders
        self.isStartupPrimer = isStartupPrimer
        self.originalPrefix = originalPrefix
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.pinnedTransport = pinnedTransport
        self.prefersFiniteRangeResponse = prefersFiniteRangeResponse
        self.upstreamIsNetworkLibraryBridge = upstreamIsNetworkLibraryBridge
        self.rejectsRedirects = rejectsRedirects
        self.isPlaylist = isPlaylist
        self.isHLSChildRequest = isHLSChildRequest
        self.playbackTraceID = playbackTraceID?.isEmpty == false ? playbackTraceID : nil
        self.jellyfinMediaPath = jellyfinMediaPath
        self.playlistToken = playlistToken
        self.playlistFilename = playlistFilename
        self.playlistPort = playlistPort
        self.playlistStartSeconds = playlistStartSeconds
        self.playlistChildren = playlistChildren
        self.vodPlaylistCache = vodPlaylistCache
        self.playlistChildID = playlistChildID
        self.onResumePlaylist = onResumePlaylist
        self.diagnosticTransferID = diagnosticTransferID.uuidString
        self.playlistContext = PlaybackPlaylistContext(upstreamURL)
        self.completion = completion
    }

    func cancelStartupPrimerIfOwned(byRoute token: String, port: NWEndpoint.Port) {
        guard isStartupPrimer else { return }
        cancelIfOwned(byRoute: token, port: port)
    }

    func cancelManifestPreparation() {
        let cancel = { [self] in finish(with: URLError(.cancelled), source: "manifestPreparationCancelled") }
        if let session { session.delegateQueue.addOperation(cancel) }
        else { cancel() }
    }

    func cancelIfOwned(byRoute token: String, port: NWEndpoint.Port) {
        guard playlistToken == token, playlistPort == port else { return }
        let cancel = { [self] in
            finish(with: URLError(.cancelled), source: "routeRevoked")
            // A previously queued playlist callback may have populated the
            // cache after the route was removed; release that data as well.
            vodPlaylistCache.remove(route: token)
        }
        if let session {
            // Serialize with upstream completion and continuation callbacks.
            // Do not invalidate the shared session or another route's tasks.
            session.delegateQueue.addOperation(cancel)
        } else {
            cancel()
        }
    }

    // This optional transfer uses the proxy queue for both the upstream
    // delegate and client attachment. Neither side can race the handoff.
    func startOriginalPreparation(on queue: DispatchQueue) {
        configureIsolatedSession(underlyingQueue: queue)
        selectedTransportScope = "preparedOriginal"
        startUpstreamTask()
    }

    func abandonOriginalPreparation() {
        guard connection == nil else { return }
        finish(with: URLError(.cancelled), source: "originalPreparationAbandoned")
    }

    func adoptOriginalPreparation(_ connection: NWConnection, initialReadComplete: Bool,
                                  initialReadError: NWError?) -> Bool {
        guard self.connection == nil, !isFinished, initialReadError == nil else { return false }
        self.connection = connection
        observeClient(connection, initialReadComplete: initialReadComplete, initialReadError: nil)
        pendingOriginalPrefixBytes = pendingBodyBytes
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_started", details: diagnosticDetails([
                "stage": "originalResponseAdopted",
                "preparedBytes": String(pendingOriginalPrefixBytes),
                "headersReady": String(heldOriginalHeader != nil)
            ]))
        if pendingOriginalPrefixBytes > 0 {
            PlaybackDownloadMeter.shared.receive(bytes: pendingOriginalPrefixBytes, traceID: playbackTraceID)
            if !didRecordColdStartFirstByte && !isStartupPrimer && method == "GET" {
                didRecordColdStartFirstByte = true
                PlaybackColdStartTracer.shared.recordFirstByte(
                    traceID: playbackTraceID,
                    responseKind: coldStartResponseKind,
                    httpStatus: lastStatusCode ?? 206
                )
            }
        }
        if let header = heldOriginalHeader {
            heldOriginalHeader = nil
            sendResponseHeader(header, on: connection)
        }
        drainBufferedBody()
        if heldOriginalCompletion { completeMediaBody(after: nil) }
        return true
    }

    func start(initialReadComplete: Bool, initialReadError: NWError?) {
        guard let connection else { return }
        observeClient(connection, initialReadComplete: initialReadComplete, initialReadError: initialReadError)
        if isPlaylist, method == "GET", requestHeaders["range"] == nil,
           let token = playlistToken,
           let cached = vodPlaylistCache.data(route: token, url: upstreamURL) {
            playlistBody = cached
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_started",
                details: diagnosticDetails(["stage": "vodPlaylistCacheHit", "bytes": String(cached.count)]))
            if !didRecordColdStartFirstByte && !isStartupPrimer {
                didRecordColdStartFirstByte = true
                PlaybackColdStartTracer.shared.recordFirstByte(
                    traceID: playbackTraceID,
                    responseKind: coldStartResponseKind,
                    httpStatus: 200
                )
            }
            sendPlaylist()
            return
        }
        let firstRange = originalPrefix.map {
            "bytes=\($0.data.count)-\(min(maximumMediaSegmentBytes, $0.totalLength) - 1)"
        }
        if !allowsSelfSignedCertificates {
            usesSharedTransport = true
            selectedTransportScope = "systemShared"
            session = Self.transportSession
        } else if let pinnedTransport, pinnedTransport.accepts(upstreamURL) {
            usesSharedTransport = true
            selectedTransportScope = "pinnedRoute"
            session = pinnedTransport.session
        } else {
            configureIsolatedSession()
        }
        startUpstreamTask(rangeOverride: firstRange)
    }

    private func observeClient(_ connection: NWConnection, initialReadComplete: Bool, initialReadError: NWError?) {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .cancelled:
                self?.finish(with: URLError(.cancelled), source: "clientCancelled")
            case .failed(let error):
                self?.finish(with: error, source: "clientFailed")
            default:
                break
            }
        }
        if initialReadComplete || initialReadError != nil {
            recordClientReadEnd(isComplete: initialReadComplete, error: initialReadError,
                bytes: 0, observation: "requestHeader")
        } else {
            observeClientReadEnd()
        }
    }

    private func configureIsolatedSession(underlyingQueue: DispatchQueue? = nil) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 24 * 60 * 60
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpMaximumConnectionsPerHost = 4
        if underlyingQueue != nil {
            configuration.httpCookieStorage = nil
            configuration.urlCredentialStorage = nil
        }
        configuration.allowsCellularAccess = true
        configuration.allowsExpensiveNetworkAccess = true
        configuration.waitsForConnectivity = true
        let delegateQueue = OperationQueue()
        delegateQueue.maxConcurrentOperationCount = 1
        delegateQueue.underlyingQueue = underlyingQueue
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: delegateQueue)
        selectedTransportScope = "isolated"
        self.session = session
    }

    // TCP receive completion describes the peer's write direction. A valid
    // GET may send FIN and still read our entire response. Observe EOF/errors
    // without cancelling upstream or changing the existing send/state rules.
    private func observeClientReadEnd() {
        guard let connection, !isFinished else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 32 * 1024) {
            [weak self] data, _, isComplete, error in
            guard let self else { return }
            if isComplete || error != nil {
                self.recordClientReadEnd(isComplete: isComplete, error: error,
                    bytes: data?.count ?? 0, observation: "afterRequest")
                return
            }
            self.observeClientReadEnd()
        }
    }

    private func recordClientReadEnd(isComplete: Bool, error: NWError?, bytes: Int,
                                     observation: String) {
        let transport = transportErrorDetails(error)
        let details: [String: String] = [
            "stage": "clientReadEnded",
            "clientReadComplete": String(isComplete),
            "clientReadAfterFinish": String(isFinished),
            "clientReadObservation": observation,
            "clientReadBytes": String(bytes),
            "clientReadErrorKind": transport["transportErrorKind"] ?? "unknown",
            "clientReadErrorCode": transport["transportErrorCode"] ?? "unknown",
            "requestReceivedToReadEndMs": String(Int(max(
                ProcessInfo.processInfo.systemUptime - startedUptime, 0) * 1_000))
        ]
        DiagnosticLogStore.shared.record(error == nil ? .info : .warning,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_started",
            details: diagnosticDetails(details))
    }

    private func startUpstreamTask(rangeOverride: String? = nil) {
        bufferLock.lock()
        suspendedSinceUptime = nil
        upstreamSuspendedSeconds = 0
        upstreamSuspendCount = 0
        bufferLock.unlock()
        upstreamTaskIndex += 1
        bodyBytesAtTaskStart = deliveredBodyBytes
        expectedBodyBytes = nil
        responseEndOffset = nil
        let activeRange: String?
        if isPlaylist || isHLSChildRequest {
            activeRange = rangeOverride ?? requestHeaders["range"]
        } else {
            let requestedRange = rangeOverride ?? requestHeaders["range"] ?? "bytes=0-"
            guard let parsed = MediaRangePolicy.requestedRange(requestedRange) else {
                rejectClientRange()
                return
            }
            // Never turn a client's open-ended first request into a
            // progressive 200 response. VLC can retain the resulting
            // Matroska stream while probing/seeking and push the app past
            // iOS's per-process memory limit. Every media request therefore
            // starts with a finite Range window; interrupted transfers are
            // resumed from the received offset below.
            resolvingSuffixLength = false
            if case .suffix = parsed, suffixTotalLength == nil {
                // Learn only the length from a one-byte Range response header.
                // Cancel before accepting its body, then request finite tail
                // windows using that length and an If-Range validator if given.
                resolvingSuffixLength = true
                activeRange = "bytes=0-0"
            } else {
                guard let bounded = MediaRangePolicy.boundedRange(requestedRange,
                    maximumLength: maximumMediaSegmentBytes, totalLength: suffixTotalLength) else {
                    rejectClientRange(totalLength: suffixTotalLength)
                    return
                }
                activeRange = bounded
            }
        }
        activeRequestedRange = activeRange
        activeRequestedRangeStart = MediaRangePolicy.requestedRangeStart(from: activeRange)
        let compacted = isPlaylist && activeRange == nil && !retriesUncompactedPlaylist
            ? PlaybackJellyfinPlaylistQuery.compact(upstreamURL) : nil
        usesCompactedPlaylistQuery = compacted != nil
        let requestURL = compacted ?? upstreamURL
        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        // Let URLSession negotiate/decompress full text playlists. Binary and
        // byte-range responses must retain their original byte offsets.
        if !isPlaylist || activeRange != nil {
            request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        }
        for name in ["range", "if-range", "if-none-match", "if-modified-since"] {
            if let value = requestHeaders[name] {
                request.setValue(value, forHTTPHeaderField: name)
            }
        }
        // AVPlayer does not propagate custom headers from the master HLS
        // request to child playlists or segments. Query authentication is
        // already inherited when the local playlist is rewritten, but some
        // Jellyfin reverse proxies only honor X-Emby-Token on the media
        // request itself. Re-emit the token for every upstream HLS request;
        // never include it in diagnostics or the local response URL.
        if requestHeaders["x-emby-token"] == nil,
           let token = Self.authenticationToken(from: upstreamURL) {
            request.setValue(token, forHTTPHeaderField: "X-Emby-Token")
        }
        if let activeRange {
            request.setValue(activeRange, forHTTPHeaderField: "Range")
        }
        if let validator = originalPrefix?.etag ?? originalPrefixValidator?.etag
            ?? preparedOriginalIdentity?.etag ?? suffixValidator {
            request.setValue(validator, forHTTPHeaderField: "If-Range")
        }
        guard let session else {
            finish(with: URLError(.cancelled))
            return
        }
        // Playlist and first segment requests compete with the original's
        // Range on the same host. Give the small control response preference
        // without opening a second manifest request or changing auth budget.
        if isPlaylist { request.networkServiceType = .responsiveData }
        let task = session.dataTask(with: request)
        if isPlaylist { task.priority = URLSessionTask.highPriority }
        if usesSharedTransport { task.delegate = self }
        self.task = task
        if preparesOriginalResponse && upstreamTaskIndex == 1 { preparedOriginalTaskID = task.taskIdentifier }
        taskDiagnostics.issued(taskID: task.taskIdentifier, now: ProcessInfo.processInfo.systemUptime)
        if method == "GET" {
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_started", details: diagnosticDetails([
                    "stage": "upstreamRequestIssued", "method": method,
                    "range": activeRange ?? "full", "suffixLengthProbe": String(resolvingSuffixLength),
                    "playlistQueryCompacted": String(usesCompactedPlaylistQuery),
                    "queryBytesBefore": String(URLComponents(url: upstreamURL, resolvingAgainstBaseURL: false)?.percentEncodedQuery?.utf8.count ?? 0),
                    "queryBytesAfter": String(URLComponents(url: requestURL, resolvingAgainstBaseURL: false)?.percentEncodedQuery?.utf8.count ?? 0),
                    "requestReceivedToIssueMs": String(Int(Date().timeIntervalSince(startedAt) * 1_000))
                ]))
        }
        task.resume()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        // Optional work must never follow another endpoint with inherited auth.
        completionHandler(rejectsRedirects || connection == nil || isStartupPrimer || originalPrefix != nil
            || originalPrefixValidator != nil ? nil : request)
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        guard !isFinished, task === dataTask else {
            completionHandler(.cancel)
            return
        }
        guard let response = response as? HTTPURLResponse else {
            completionHandler(.cancel)
            finish(with: URLError(.badServerResponse))
            return
        }
        taskDiagnostics.responseHeadersReceived(taskID: dataTask.taskIdentifier,
            now: ProcessInfo.processInfo.systemUptime)
        if isPlaylist, usesCompactedPlaylistQuery, !retriesUncompactedPlaylist,
           [400, 422].contains(response.statusCode) {
            retriesUncompactedPlaylist = true
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_finished", details: diagnosticDetails([
                    "stage": "playlistQueryCompatibilityFallback", "status": String(response.statusCode)
                ]))
            completionHandler(.cancel)
            startUpstreamTask()
            return
        }
        lastStatusCode = response.statusCode
        if isStartupPrimer && !PlaybackHLSStartupPrimerPolicy.accepts(status: response.statusCode,
            contentRange: response.value(forHTTPHeaderField: "Content-Range"),
            contentLength: response.value(forHTTPHeaderField: "Content-Length")) {
            completionHandler(.cancel)
            finish(with: URLError(.badServerResponse), source: "startupPrimerRejected")
            return
        }
        bodyWindowSampler.beginResponse(now: ProcessInfo.processInfo.systemUptime)
        if isPlaylist {
            playlistStatusCode = response.statusCode
            playlistContentType = response.value(forHTTPHeaderField: "Content-Type")
                ?? "application/vnd.apple.mpegurl"
            if let contentLength = response.value(forHTTPHeaderField: "Content-Length"),
               let parsedLength = Int64(contentLength), parsedLength >= 0 {
                playlistExpectedBodyBytes = parsedLength
            }
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_started",
                details: diagnosticDetails([
                    "method": method,
                    "range": activeRequestedRange ?? "full",
                    "status": "\(response.statusCode)",
                    "contentLength": playlistExpectedBodyBytes.map(String.init) ?? "-",
                    "contentRange": response.value(forHTTPHeaderField: "Content-Range") ?? "-",
                    "clientResponse": "finitePlaylist"
                ])
            )
            completionHandler(.allow)
            return
        }
        let contentRange = response.value(forHTTPHeaderField: "Content-Range")
        let parsedRange = MediaRangePolicy.contentRange(from: contentRange)
        if let identity = preparedOriginalIdentity,
           response.url != identity.url || parsedRange?.totalLength != identity.total
            || (identity.etag != nil && response.value(forHTTPHeaderField: "ETag") != identity.etag) {
            completionHandler(.cancel)
            rejectUpstreamResponse()
            return
        }
        if let prefix = originalPrefix, !matchesOriginalPrefix(response, range: parsedRange,
                                                               etag: prefix.etag, totalLength: prefix.totalLength) {
            completionHandler(.cancel)
            restartOriginalWithoutPrefix()
            return
        }
        if let validator = originalPrefixValidator, !matchesOriginalPrefix(response, range: parsedRange,
                                            etag: validator.etag, totalLength: validator.totalLength) {
            completionHandler(.cancel)
            rejectUpstreamResponse()
            return
        }
        if !isHLSChildRequest, !didSendResponseHeaders, response.statusCode == 416 {
            completionHandler(.cancel)
            let total = contentRange.flatMap { value -> Int64? in
                guard value.hasPrefix("bytes */") else { return nil }
                let text = value.dropFirst("bytes */".count)
                guard !text.isEmpty, text.utf8.allSatisfy({ (48...57).contains($0) }),
                      let length = Int64(text), length >= 0 else { return nil }
                return length
            }
            rejectClientRange(totalLength: total)
            return
        }
        if resolvingSuffixLength {
            completionHandler(.cancel)
            guard response.statusCode == 206, let parsedRange,
                  parsedRange.start == 0, parsedRange.end == 0,
                  response.value(forHTTPHeaderField: "Content-Length").map({ $0 == "1" }) ?? true,
                  response.value(forHTTPHeaderField: "Content-Encoding").map({ $0.lowercased() == "identity" }) ?? true else {
                rejectUpstreamResponse()
                return
            }
            suffixTotalLength = parsedRange.totalLength
            let etag = response.value(forHTTPHeaderField: "ETag")
            suffixValidator = etag.flatMap { $0.hasPrefix("W/") ? nil : $0 }
                ?? response.value(forHTTPHeaderField: "Last-Modified")
            resolvingSuffixLength = false
            startUpstreamTask()
            return
        }
        if let suffixTotalLength, parsedRange?.totalLength != suffixTotalLength {
            completionHandler(.cancel)
            rejectUpstreamResponse()
            return
        }
        if !isHLSChildRequest, let parsedRange,
           let activeRequestedRange,
           case let .offset(_, requestedEnd) = MediaRangePolicy.requestedRange(activeRequestedRange) {
            let bodyLength = response.value(forHTTPHeaderField: "Content-Length")
            let encoding = response.value(forHTTPHeaderField: "Content-Encoding")
            guard requestedEnd.map({ parsedRange.end <= $0 }) ?? false,
                  bodyLength.map({ Int64($0) == parsedRange.bodyLength }) ?? true,
                  encoding.map({ $0.lowercased() == "identity" }) ?? true else {
                completionHandler(.cancel)
                rejectUpstreamResponse()
                return
            }
        }
        responseTotalLength = parsedRange?.totalLength
        if !isHLSChildRequest,
           let requestedStart = activeRequestedRangeStart,
           MediaRangePolicy.validatedPartialResponse(
                statusCode: response.statusCode,
                contentRange: contentRange,
                expectedStart: requestedStart
           ) == nil {
                completionHandler(.cancel)
                rejectUpstreamResponse()
                return
        }
        if didSendResponseHeaders {
            let expectedStart = responseStartOffset.map { $0 + deliveredBodyBytes }
            guard let expectedStart,
                  let parsedRange = MediaRangePolicy.validatedPartialResponse(
                    statusCode: response.statusCode,
                    contentRange: contentRange,
                    expectedStart: expectedStart
                  ) else {
                completionHandler(.cancel)
                finish(with: URLError(.cannotParseResponse))
                return
            }
            // Each finite upstream window has its own body length. Keep that
            // per-task expectation current so an interrupted continuation is
            // resumed from the exact delivered offset instead of being
            // mistaken for a completed first window.
            responseEndOffset = parsedRange.end
            if let contentLength = response.value(forHTTPHeaderField: "Content-Length"),
               let parsedLength = Int64(contentLength), parsedLength >= 0 {
                expectedBodyBytes = parsedLength
            } else {
                expectedBodyBytes = parsedRange.bodyLength
            }
            responseTotalLength = parsedRange.totalLength
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_started",
                details: diagnosticDetails([
                    "stage": "continuationResponse",
                    "range": activeRequestedRange ?? "-",
                    "status": "\(response.statusCode)",
                    "contentRange": contentRange ?? "-",
                    "contentLength": expectedBodyBytes.map(String.init) ?? "-",
                    "cumulativeReceivedBytes": "\(deliveredBodyBytes)"
                ])
            )
            completionHandler(.allow)
            return
        }

        didSendResponseHeaders = true
        responseStartOffset = originalPrefix == nil ? parsedRange?.start ?? 0 : 0
        responseEndOffset = parsedRange?.end
        if let contentLength = response.value(forHTTPHeaderField: "Content-Length"),
           let parsedLength = Int64(contentLength), parsedLength >= 0 {
            expectedBodyBytes = parsedLength
        }
        if preparesOriginalResponse, let parsedRange {
            preparedOriginalIdentity = (response.url, parsedRange.totalLength,
                PlaybackOriginalStartupPrefix.strongETag(response.value(forHTTPHeaderField: "ETag")))
            expectedBodyBytes = parsedRange.bodyLength
        }
        let shouldExposeContinuousRange = clientUsesContinuousRangeResponse && parsedRange != nil
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_started",
            details: diagnosticDetails([
                "stage": "upstreamResponseHeaders",
                "method": method,
                "range": activeRequestedRange ?? "full",
                "status": "\(response.statusCode)",
                "contentLength": expectedBodyBytes.map(String.init) ?? "-",
                "contentRange": contentRange ?? "-",
                "clientResponse": shouldExposeContinuousRange
                    ? "continuousRange"
                    : (clientUsesChunkedMediaResponse ? "chunkedRange" : "finiteRange")
            ].merging(
                !isHLSChildRequest && method == "GET" && response.statusCode == 206
                    ? PlaybackOriginalStartupPrefix.validatorEvidence(response, upstreamURL: upstreamURL,
                        usesPinnedTrust: allowsSelfSignedCertificates, isBridge: upstreamIsNetworkLibraryBridge)
                    : [:]
            ) { _, new in new })
        )
        let reason = HTTPURLResponse.localizedString(forStatusCode: response.statusCode).capitalized
        var lines = ["HTTP/1.1 \(response.statusCode) \(reason)"]
        for name in [
            "Content-Type", "Content-Length", "Content-Range", "Accept-Ranges",
            "ETag", "Last-Modified", "Content-Disposition"
        ] {
            if (clientUsesChunkedMediaResponse || shouldExposeContinuousRange)
                && (name == "Content-Length" || name == "Content-Range") {
                continue
            }
            if let value = response.value(forHTTPHeaderField: name) {
                lines.append("\(name): \(value)")
            }
        }
        if shouldExposeContinuousRange,
           let start = responseStartOffset,
           let total = responseTotalLength,
           total > start {
            lines.append("Content-Length: \(total - start)")
            lines.append("Content-Range: bytes \(start)-\(total - 1)/\(total)")
        }
        if clientUsesChunkedMediaResponse {
            if let start = parsedRange?.start, let total = responseTotalLength, total > start {
                lines.append("Content-Range: bytes \(start)-\(total - 1)/\(total)")
            }
            lines.append("Transfer-Encoding: chunked")
        }
        lines.append("Cache-Control: no-store")
        lines.append("Connection: close")
        let header = Data((lines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        if let connection {
            sendResponseHeader(header, on: connection)
        } else {
            heldOriginalHeader = header
        }
        if let prefix = originalPrefix {
            originalPrefix = nil
            originalPrefixValidator = (prefix.etag, prefix.totalLength)
            deliveredBodyBytes = Int64(prefix.data.count)
            bodyBytesAtTaskStart = deliveredBodyBytes
            if !didRecordColdStartFirstByte && !isStartupPrimer && method == "GET" && !prefix.data.isEmpty {
                didRecordColdStartFirstByte = true
                PlaybackColdStartTracer.shared.recordFirstByte(
                    traceID: playbackTraceID,
                    responseKind: coldStartResponseKind,
                    httpStatus: response.statusCode
                )
            }
            bufferLock.lock()
            pendingBodyChunks.append(prefix.data)
            pendingBodyBytes += prefix.data.count
            pendingOriginalPrefixBytes = prefix.data.count
            bufferLock.unlock()
            drainBufferedBody()
        }
        completionHandler(.allow)
    }

    private func sendResponseHeader(_ header: Data, on connection: NWConnection) {
        connection.send(content: header, completion: .contentProcessed { [weak self] error in
            if let error { self?.finish(with: error, source: "clientHeaderSend") }
        })
    }

    private func matchesOriginalPrefix(_ response: HTTPURLResponse, range: MediaRangePolicy.ContentRange?,
                                       etag: String, totalLength: Int64) -> Bool {
        guard response.statusCode == 206, response.url == upstreamURL, let range,
              range.start == activeRequestedRangeStart, range.totalLength == totalLength,
              let activeRequestedRange,
              case let .offset(_, end?) = MediaRangePolicy.requestedRange(activeRequestedRange),
              range.end <= end, response.expectedContentLength == range.bodyLength,
              response.value(forHTTPHeaderField: "ETag") == etag else { return false }
        return PlaybackOriginalStartupPrefix.acceptsRepresentation(response)
    }

    private func restartOriginalWithoutPrefix() {
        originalPrefix = nil
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_started",
            details: diagnosticDetails(["stage": "originalPrefixRejected"]))
        startUpstreamTask()
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard !isFinished, task === dataTask else { return }
        if preparesOriginalResponse, let expectedBodyBytes,
           Int64(data.count) > expectedBodyBytes - (deliveredBodyBytes - bodyBytesAtTaskStart) {
            finish(with: URLError(.cannotParseResponse), source: "preparedOriginalInvalidBodyLength")
            return
        }
        taskDiagnostics.receivedBody(taskID: dataTask.taskIdentifier, bytes: Int64(data.count),
            now: ProcessInfo.processInfo.systemUptime)
        if isPlaylist {
            if !didRecordColdStartFirstByte && !isStartupPrimer && method == "GET" && !data.isEmpty {
                didRecordColdStartFirstByte = true
                PlaybackColdStartTracer.shared.recordFirstByte(
                    traceID: playbackTraceID,
                    responseKind: coldStartResponseKind,
                    httpStatus: lastStatusCode ?? 200
                )
            }
            playlistBody.append(data)
            return
        }
        bufferLock.lock()
        let waitingForOriginalClient = connection == nil
        if waitingForOriginalClient && data.count > preparedMaximumBytes - pendingBodyBytes {
            bufferLock.unlock()
            finish(with: URLError(.dataLengthExceedsMaximum), source: "originalPreparationOverflow")
            return
        }
        deliveredBodyBytes += Int64(data.count)
        pendingBodyChunks.append(Data(data))
        pendingBodyBytes += data.count
        var pausedPreparationBytes: Int?
        if pendingBodyBytes >= (waitingForOriginalClient ? preparedHighWaterMark : highWaterMark),
           suspendedDataTask == nil {
            suspendedDataTask = dataTask
            suspendedSinceUptime = ProcessInfo.processInfo.systemUptime
            upstreamSuspendCount += 1
            dataTask.suspend()
            if waitingForOriginalClient { pausedPreparationBytes = pendingBodyBytes }
        }
        bufferLock.unlock()
        if let pausedPreparationBytes {
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_finished", details: diagnosticDetails([
                    "stage": "originalResponsePreparationPaused", "preparedBytes": String(pausedPreparationBytes)
                ]))
        }
        guard !waitingForOriginalClient else { return }
        if !didRecordColdStartFirstByte && !isStartupPrimer && method == "GET" && !data.isEmpty {
            didRecordColdStartFirstByte = true
            PlaybackColdStartTracer.shared.recordFirstByte(
                traceID: playbackTraceID,
                responseKind: coldStartResponseKind,
                httpStatus: lastStatusCode ?? 200
            )
        }
        recordBodyProgress(bytes: data.count)
        drainBufferedBody()
    }

    /// Two stable, unthrottled Range windows can supply a short-lived estimate
    /// before completion, superseding older startup/tail completions. A newer
    /// completed transfer can still replace this short-lived estimate.
    private func recordBodyProgress(bytes: Int) {
        guard !isStartupPrimer, method == "GET", !isPlaylist,
              !isHLSChildRequest || hlsRole == "segment" else { return }
        PlaybackDownloadMeter.shared.receive(bytes: bytes, traceID: playbackTraceID)
        let now = ProcessInfo.processInfo.systemUptime
        bufferLock.lock()
        let pressure = upstreamSuspendedSeconds
            + (suspendedSinceUptime.map { max(now - $0, 0) } ?? 0)
        // Bytes held only by the 256 KB / 25 ms coalesce window are not
        // backpressure; exclude them so body-window capacity qualification
        // still measures upstream supply rather than the coalesce hold.
        let coalesceHeldBytes = (didSendFirstBodyChunk && !upstreamCompleted)
            ? min(pendingBodyBytes, coalesceMinimumBytes) : 0
        let queued = pendingBodyBytes - coalesceHeldBytes
        bufferLock.unlock()
        guard let window = bodyWindowSampler.receive(bytes: bytes, now: now,
            totalBackpressure: pressure, queuedBytes: queued,
            eligible: !upstreamIsNetworkLibraryBridge && !isHLSChildRequest
                && !(preparesOriginalResponse && upstreamTaskIndex == 1)
                && lastStatusCode == 206 && activeRequestedRange != nil) else { return }
        let capacity = window.capacity
        if let capacity {
            PlaybackRecentThroughputStore.shared.recordQualifiedBodyWindow(
                traceID: playbackTraceID, bitrate: capacity, now: now)
        }
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_finished", details: diagnosticDetails([
                "stage": "upstreamBodyProgress", "measurementBoundary": "receivedBodyWindow",
                "bytes": String(window.bytes), "elapsedMs": String(Int(window.seconds * 1_000)),
                "effectiveBps": String(Int(Double(window.bytes) * 8 / window.seconds)),
                "bodyWindowIncludesRangeBoundaries": "true",
                "bodyWindowMinimumBytes": "131072",
                "bodyWindowPressured": String(window.pressured),
                "proxyBackpressureMs": String(Int(pressure * 1_000)),
                "proxyQueuedBytes": String(queued),
                "qualifiedBodyCapacity": capacity.map(String.init) ?? "unknown",
                "recordedForAdaptiveEstimate": String(capacity != nil)
            ]))
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didFinishCollecting metrics: URLSessionTaskMetrics
    ) {
        guard let observation = taskDiagnostics.callback(taskID: task.taskIdentifier) else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard let transaction = metrics.transactionMetrics.last else {
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_finished",
                details: diagnosticDetails(observation.fields(at: now).merging([
                    "stage": "urlSessionTaskMetrics", "transactionCount": "0",
                    "taskIntervalMs": String(Int(metrics.taskInterval.duration * 1_000))
                ]) { _, new in new }))
            return
        }
        bufferLock.lock()
        let backpressureSeconds = observation.clientFinished ? observation.finalBackpressure
            : upstreamSuspendedSeconds + (suspendedSinceUptime.map { max(now - $0, 0) } ?? 0)
        let suspendCount = observation.clientFinished ? observation.finalSuspendCount : upstreamSuspendCount
        let queuedBytes = observation.clientFinished ? observation.finalQueuedBytes : pendingBodyBytes
#if DEBUG
        let hadDebugShapedChunks = firstShapedSendAt != nil
#else
        let hadDebugShapedChunks = false
#endif
        bufferLock.unlock()
#if DEBUG
        let debugThrottleActive = hadDebugShapedChunks || DebugMediaDeliveryThrottle.shared.isCurrentlyThrottling
#else
        let debugThrottleActive = false
#endif
        let isHLSSegment = isHLSChildRequest && hlsRole == "segment"
        let measurementSeconds = PlaybackTransferCapacityPolicy.seconds(
            isHLSSegment: isHLSSegment,
            fetchStart: transaction.fetchStartDate,
            responseStart: transaction.responseStartDate,
            responseEnd: transaction.responseEndDate
        )
        let preparedWindow = task.taskIdentifier == preparedOriginalTaskID
        let httpStatusCode = (transaction.response as? HTTPURLResponse)?.statusCode
        let isLocalCacheHit = transaction.resourceFetchType == .localCache
        let isLoopbackHost = ["127.0.0.1", "localhost", "::1"].contains(upstreamURL.host?.lowercased() ?? "")
        let fetchTypeLabel: String = {
            switch transaction.resourceFetchType {
            case .networkLoad: return "networkLoad"
            case .localCache: return "localCache"
            case .serverPush: return "serverPush"
            case .unknown: return "unknown"
            @unknown default: return "other"
            }
        }()
        let throughputOutcome: PlaybackRecentThroughputStore.TransferSampleOutcome
        if upstreamIsNetworkLibraryBridge {
            throughputOutcome = .rejected(reason: "networkLibraryBridge")
        } else if isStartupPrimer {
            throughputOutcome = .rejected(reason: "startupPrimer")
        } else if preparedWindow {
            throughputOutcome = .rejected(reason: "preparedOriginalWindow")
        } else if debugThrottleActive {
            throughputOutcome = .rejected(reason: "debugThrottleActive")
        } else if observation.clientFinished || isFinished || task !== self.task {
            throughputOutcome = .rejected(reason: "clientFinishedOrSuperseded")
        } else if isPlaylist {
            throughputOutcome = .rejected(reason: "playlistManifest")
        } else if isHLSChildRequest && !isHLSSegment {
            throughputOutcome = .rejected(reason: "nonSegmentHLSChild_\(hlsRole)")
        } else if isLoopbackHost {
            throughputOutcome = .rejected(reason: "loopbackOrigin")
        } else if isLocalCacheHit {
            throughputOutcome = .rejected(reason: "localCache")
        } else if let status = httpStatusCode, !(200..<300).contains(status) {
            throughputOutcome = .rejected(reason: "nonSuccessStatus_\(status)")
        } else if httpStatusCode == nil {
            throughputOutcome = .rejected(reason: "missingHTTPStatus")
        } else if let measurementSeconds {
            if isHLSSegment {
                throughputOutcome = PlaybackRecentThroughputStore.shared.recordHLSSegment(
                    traceID: playbackTraceID,
                    bytes: task.countOfBytesReceived,
                    seconds: measurementSeconds,
                    backpressureSeconds: backpressureSeconds,
                    now: now,
                    isLoopbackHost: isLoopbackHost,
                    isLocalCacheHit: isLocalCacheHit,
                    httpStatusCode: httpStatusCode
                )
            } else {
                throughputOutcome = PlaybackRecentThroughputStore.shared.record(
                    traceID: playbackTraceID,
                    bytes: task.countOfBytesReceived,
                    seconds: measurementSeconds,
                    backpressureSeconds: backpressureSeconds,
                    now: now,
                    isServerRendition: false
                )
            }
        } else {
            throughputOutcome = .rejected(reason: "missingTiming")
        }
        func milliseconds(_ start: Date?, _ end: Date?) -> String {
            guard let start, let end else { return "-" }
            return String(Int(max(end.timeIntervalSince(start), 0) * 1_000))
        }
        let hlsSupply: [String: String]
        if isHLSSegment, !isStartupPrimer, transaction.resourceFetchType == .networkLoad,
           httpStatusCode == 200, transaction.countOfResponseBodyBytesReceived > 0,
           backpressureSeconds < 0.1,
           let ordinal = PlaybackHLSRequestDiagnostics.segmentOrdinal(upstreamURL),
           let request = transaction.requestStartDate, let firstByte = transaction.responseStartDate,
           let complete = transaction.responseEndDate {
            hlsSupply = PlaybackRecentThroughputStore.shared.hlsSupplyFields(traceID: playbackTraceID,
                ordinal: ordinal, requestedAt: request.timeIntervalSinceReferenceDate,
                firstByteAt: firstByte.timeIntervalSinceReferenceDate,
                completedAt: complete.timeIntervalSinceReferenceDate)
        } else { hlsSupply = [:] }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_finished",
            details: diagnosticDetails(observation.fields(at: now).merging(
                PlaybackRequestPhaseDiagnostics.fields(
                    created: metrics.taskInterval.start,
                    firstFetch: metrics.transactionMetrics.first?.fetchStartDate,
                    lastFetch: transaction.fetchStartDate,
                    requestStart: transaction.requestStartDate,
                    requestEnd: transaction.requestEndDate,
                    responseStart: transaction.responseStartDate,
                    responseEnd: transaction.responseEndDate,
                    callback: Date())) { _, new in new }.merging(
                PlaybackResponseBodyDiagnostics.fields(
                    received: transaction.countOfResponseBodyBytesReceived,
                    decoded: transaction.countOfResponseBodyBytesAfterDecoding,
                    contentLength: (transaction.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Length"),
                    contentEncoding: (transaction.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Encoding"),
                    status: (transaction.response as? HTTPURLResponse)?.statusCode)
            ) { _, new in new }.merging(
                PlaybackJellyfinOutputDiagnostics.fields(mediaPath: jellyfinMediaPath,
                    request: transaction.request, redirectCount: metrics.redirectCount)
            ) { _, new in new }.merging([
                "stage": "urlSessionTaskMetrics",
                "transactionCount": String(metrics.transactionMetrics.count),
                "redirectCount": String(metrics.redirectCount),
                "taskIntervalMs": String(Int(metrics.taskInterval.duration * 1_000)),
                "adaptiveMeasurementBoundary": upstreamIsNetworkLibraryBridge ? "ineligibleBridgeDelivery"
                    : preparedWindow ? "ineligiblePreparedResponse" : isHLSSegment ? "fetchToResponseEnd" : "responseBody",
                "adaptiveTransferMs": upstreamIsNetworkLibraryBridge || preparedWindow ? "unknown"
                    : measurementSeconds.map { String(Int($0 * 1_000)) } ?? "unknown",
                "httpResourceFetchType": fetchTypeLabel,
                "throughputOutcome": throughputOutcome.diagnosticLabel,
                "target": DiagnosticLogStore.redactedURL(upstreamURL),
                "dnsMs": milliseconds(
                    transaction.domainLookupStartDate,
                    transaction.domainLookupEndDate
                ),
                "tcpMs": milliseconds(
                    transaction.connectStartDate,
                    transaction.connectEndDate
                ),
                "tlsMs": milliseconds(
                    transaction.secureConnectionStartDate,
                    transaction.secureConnectionEndDate
                ),
                "requestMs": milliseconds(
                    transaction.requestStartDate,
                    transaction.responseStartDate
                ),
                "responseMs": milliseconds(
                    transaction.responseStartDate,
                    transaction.responseEndDate
                ),
                "totalMs": milliseconds(
                    transaction.fetchStartDate,
                    transaction.responseEndDate
                ),
                "proxyBackpressureMs": String(Int(backpressureSeconds * 1_000)),
                "proxySuspendCount": String(suspendCount),
                "proxyQueuedBytes": String(queuedBytes),
                "protocol": transaction.networkProtocolName ?? "-",
                "connectionReused": transaction.isReusedConnection ? "yes" : "no",
                "cellular": transaction.isCellular ? "yes" : "no",
                "expensive": transaction.isExpensive ? "yes" : "no",
                "constrained": transaction.isConstrained ? "yes" : "no",
                "remoteAddress": transaction.remoteAddress ?? "-"
            ]) { _, new in new }.merging(hlsSupply) { _, new in new })
        )
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let observation = taskDiagnostics.callback(taskID: task.taskIdentifier, completed: true) else { return }
        // Built key by key: the .merging() dictionary literal times out the type checker.
        // Plain assignment overwrites duplicate keys, same as merging with { _, new in new }.
        var mergedFields = observation.fields(at: ProcessInfo.processInfo.systemUptime)
        mergedFields["stage"] = "upstreamTaskCompleted"
        mergedFields["range"] = activeRequestedRange ?? "-"
        mergedFields["taskReceivedBytes"] = String(observation.receivedBodyBytes)
        mergedFields["cumulativeReceivedBytes"] = String(isPlaylist ? Int64(playlistBody.count) : deliveredBodyBytes)
        mergedFields["expectedBytes"] = (isPlaylist ? playlistExpectedBodyBytes : expectedBodyBytes).map(String.init) ?? "-"
        let cancelled = (observation.cancelledAt != nil || observation.clientFinished)
            && (error as? URLError)?.code == .cancelled
        let failure = cancelled ? nil : error
        mergedFields["errorDomain"] = failure.map { ($0 as NSError).domain } ?? "-"
        mergedFields["errorCode"] = failure.map { String(($0 as NSError).code) } ?? "-"
        if cancelled { mergedFields["terminalKind"] = "cancelled" }
        DiagnosticLogStore.shared.record(
            failure == nil ? .info : .warning,
            categoryKey: "diagnostics.category.media",
            messageKey: cancelled ? "diagnostics.media.proxy_transfer_cancelled" : "diagnostics.media.proxy_transfer_finished",
            details: diagnosticDetails(mergedFields)
        )
        // A late completion is evidence only; never resume a closed client.
        guard !isFinished, task === self.task else { return }
        if originalPrefix != nil {
            restartOriginalWithoutPrefix()
            return
        }
        if isPlaylist {
            guard error == nil else { finish(with: error); return }
            sendPlaylist()
            return
        }
        if connection == nil {
            // A complete first window can wait for its client. Starting a
            // continuation here would consume media without a reader.
            if error == nil, let expectedBodyBytes, deliveredBodyBytes == expectedBodyBytes {
                heldOriginalCompletion = true
            } else {
                finish(with: error ?? URLError(.cannotParseResponse), source: "originalPreparationIncomplete")
            }
            return
        }
        completeMediaBody(after: error)
    }

    private func completeMediaBody(after error: Error?) {
        if retryInterruptedTransfer(after: error) {
            return
        }
        guard error == nil else {
            finish(with: error)
            return
        }
        // A HEAD completes after the headers. Its zero body bytes must never
        // advance an open-ended Range or repeat the first upstream request.
        if method == "GET",
           continueChunkedMediaResponseIfNeeded() || continueContinuousRangeResponseIfNeeded() {
            return
        }
        bufferLock.lock()
        upstreamCompleted = true
        bufferLock.unlock()
        drainBufferedBody()
    }

    private func sendPlaylist() {
        guard let connection, !isFinished else { return }
        if playlistStatusCode == 200, activeRequestedRange == nil, let token = playlistToken {
            vodPlaylistCache.store(playlistBody, route: token, url: upstreamURL)
            if let text = String(data: playlistBody, encoding: .utf8),
               let uri = PlaybackVODPlaylistCache.singleVariantURI(in: text),
               let child = playlistContext.resolve(uri) {
                vodPlaylistCache.storeMaster(playlistBody, route: token, url: upstreamURL, childURL: child)
            }
        }
        let rewriteStarted = Date()
        let body = rewritePlaylist(playlistBody)
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_finished", details: diagnosticDetails([
                "stage": "playlistRewritten", "inputBytes": String(playlistBody.count),
                "outputBytes": String(body.count),
                "rewriteMs": String(Int(Date().timeIntervalSince(rewriteStarted) * 1_000))
            ].merging(PlaybackHLSRequestDiagnostics.playlistFields(String(decoding: playlistBody, as: UTF8.self))) { _, new in new }))
        let reason = HTTPURLResponse.localizedString(forStatusCode: playlistStatusCode).capitalized
        let header = [
            "HTTP/1.1 \(playlistStatusCode) \(reason)",
            "Content-Type: \(playlistContentType)",
            "Content-Length: \(body.count)",
            "Cache-Control: no-store",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        connection.send(content: Data(header.utf8), completion: .contentProcessed { [weak self] error in
            guard let self else { return }
            if let error {
                self.finish(with: error)
                return
            }
            self.bufferLock.lock()
            self.playlistDeliveryDiagnostics.headerCompleted()
            let headerEvidence = self.playlistDeliveryDiagnostics.fields(upstreamReceived: self.playlistBody.count)
            self.bufferLock.unlock()
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_finished",
                details: self.diagnosticDetails(headerEvidence.merging([
                    "stage": "playlistClientHeaderSendCompleted",
                    "callbackAfterClientFinish": String(self.isFinished)
                ]) { _, new in new }))
            connection.send(content: body, isComplete: true, completion: .contentProcessed { [weak self] error in
                guard let self else { return }
                if let error { self.finish(with: error) } else {
                    self.bufferLock.lock()
                    self.playlistDeliveryDiagnostics.bodyCompleted(bytes: body.count)
                    let bodyEvidence = self.playlistDeliveryDiagnostics.fields(upstreamReceived: self.playlistBody.count)
                    self.bufferLock.unlock()
                    DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.media.proxy_transfer_finished",
                        details: self.diagnosticDetails(bodyEvidence.merging([
                            "stage": "playlistClientBodySendCompleted",
                            "callbackAfterClientFinish": String(self.isFinished)
                        ]) { _, new in new }))
                    self.finish(with: nil)
                }
            })
        })
    }

    fileprivate static func authenticationToken(from url: URL) -> String? {
        guard let queryItems = URLComponents(
            url: url,
            resolvingAgainstBaseURL: false
        )?.queryItems else {
            return nil
        }
        let names = Set(["api_key", "apikey", "token", "access_token"])
        return queryItems.first {
            names.contains($0.name.lowercased()) && !($0.value ?? "").isEmpty
        }?.value
    }

    private func rewritePlaylist(_ data: Data) -> Data {
        guard
            let token = playlistToken,
            let filename = playlistFilename,
            let port = playlistPort,
            let playlist = String(data: data, encoding: .utf8)
        else { return data }

        let lines = playlist.components(separatedBy: "\n").map { line -> String in
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return line }
            if trimmed.hasPrefix("#") {
                return rewriteURIAttributes(
                    in: line,
                    token: token,
                    filename: filename,
                    port: port
                )
            }
            return localPlaylistURL(
                for: trimmed,
                token: token,
                filename: filename,
                port: port
            ) ?? line
        }
        let rewritten = lines.joined(separator: "\n")
        let positioned = PlaybackHLSStartOffset.applying(playlistStartSeconds, to: rewritten)
        if playlistStatusCode == 200, activeRequestedRange == nil, positioned != rewritten,
           let onResumePlaylist, let playlistURL = URL(string: "http://127.0.0.1:\(port.rawValue)/media/\(token)/index.m3u8") {
            onResumePlaylist(rewritten, playlistURL)
        }
        return Data(positioned.utf8)
    }

    private func rewriteURIAttributes(
        in line: String,
        token: String,
        filename: String,
        port: NWEndpoint.Port
    ) -> String {
        var result = line
        var searchStart = result.startIndex
        while let start = result.range(of: "URI=\"", range: searchStart..<result.endIndex) {
            guard let end = result[start.upperBound...].firstIndex(of: "\"") else { break }
            let uri = String(result[start.upperBound..<end])
            guard let localURL = localPlaylistURL(
                for: uri,
                token: token,
                filename: filename,
                port: port
            ) else {
                searchStart = result.index(after: end)
                continue
            }
            result.replaceSubrange(start.lowerBound..<result.index(after: end), with: "URI=\"\(localURL)\"")
            searchStart = result.index(start.lowerBound, offsetBy: "URI=\"\(localURL)\"".count, limitedBy: result.endIndex)
                ?? result.endIndex
        }
        return result
    }

    private func localPlaylistURL(
        for uri: String,
        token: String,
        filename: String,
        port: NWEndpoint.Port
    ) -> String? {
        guard let identifier = playlistChildren.identifier(for: uri, context: playlistContext) else { return nil }
        return "http://127.0.0.1:\(port.rawValue)/media/\(token)/child/\(identifier)"
    }

    private func drainBufferedBody(allowCoalesceWait: Bool = true) {
        guard let connection else { return }
        var chunk: Data?
        var originalPrefixBytes = 0
        var taskToResume: URLSessionDataTask?
        var shouldClose = false
        var flushToSchedule: DispatchWorkItem?

        bufferLock.lock()
        if !isSendingBody, pendingBodyBytes > 0, !pendingBodyChunks.isEmpty {
            let shouldWait = allowCoalesceWait && AuthenticatedMediaProxyBodyCoalescer.shouldWaitForMore(
                pendingBytes: pendingBodyBytes,
                hasSentFirstChunk: didSendFirstBodyChunk,
                upstreamCompleted: upstreamCompleted,
                minimumBytes: coalesceMinimumBytes
            )
            if shouldWait {
                if coalesceFlushItem == nil {
                    let item = DispatchWorkItem { [weak self] in
                        guard let self else { return }
                        self.bufferLock.lock()
                        self.coalesceFlushItem = nil
                        self.bufferLock.unlock()
                        self.drainBufferedBody(allowCoalesceWait: false)
                    }
                    coalesceFlushItem = item
                    flushToSchedule = item
                }
            } else {
                coalesceFlushItem?.cancel()
                coalesceFlushItem = nil
                chunk = AuthenticatedMediaProxyBodyCoalescer.dequeue(
                    from: &pendingBodyChunks,
                    pendingBytes: &pendingBodyBytes,
                    maxBytes: sendChunkSize
                )
                if chunk != nil {
                    didSendFirstBodyChunk = true
                    originalPrefixBytes = min(chunk?.count ?? 0, pendingOriginalPrefixBytes)
                    pendingOriginalPrefixBytes -= originalPrefixBytes
                    isSendingBody = true
                }
            }
        } else if pendingBodyBytes == 0 || upstreamCompleted {
            coalesceFlushItem?.cancel()
            coalesceFlushItem = nil
        }
        if pendingBodyBytes <= lowWaterMark, let suspendedDataTask {
            taskToResume = suspendedDataTask
            self.suspendedDataTask = nil
            if let suspendedSinceUptime {
                upstreamSuspendedSeconds += max(ProcessInfo.processInfo.systemUptime - suspendedSinceUptime, 0)
                self.suspendedSinceUptime = nil
            }
        }
        if pendingBodyBytes == 0,
           !isSendingBody,
           upstreamCompleted,
           !didScheduleConnectionClose {
            didScheduleConnectionClose = true
            shouldClose = true
        }
        bufferLock.unlock()

        if let flushToSchedule {
            coalesceQueue.asyncAfter(deadline: .now() + coalesceMaxWaitSeconds, execute: flushToSchedule)
        }
        taskToResume?.resume()
        if let chunk {
            let cachedBytes = originalPrefixBytes
            let wireChunk: Data
            if clientUsesChunkedMediaResponse {
                wireChunk = Data("\(String(chunk.count, radix: 16))\r\n".utf8)
                    + chunk
                    + Data("\r\n".utf8)
            } else {
                wireChunk = chunk
            }
#if DEBUG
            let delay = DebugMediaDeliveryThrottle.shared.deliveryDelay(
                bytes: chunk.count,
                isMedia: method == "GET" && !isPlaylist
                    && (!isHLSChildRequest || hlsRole == "segment"))
            bufferLock.lock()
            if delay > 0 {
                let now = ProcessInfo.processInfo.systemUptime
                if firstShapedSendAt == nil { firstShapedSendAt = now }
                if shapedWindowStartedAt == nil { shapedWindowStartedAt = now }
            } else {
                shapedWindowStartedAt = nil
                shapedWindowBytes = 0
            }
            bufferLock.unlock()
#endif
            let send = { [weak self] in
                guard let self else { return }
                guard !self.isFinished else { return }
                connection.send(content: wireChunk, completion: .contentProcessed { [weak self] error in
                    guard let self else { return }
                    if let error {
                        self.finish(with: error, source: "clientBodySend")
                        return
                    }
                    if cachedBytes > 0 {
                        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                            messageKey: "diagnostics.media.proxy_transfer_finished", details: self.diagnosticDetails([
                                "stage": self.preparesOriginalResponse ? "originalResponsePreparedBytesDelivered"
                                    : "originalPrefixDelivered",
                                "bytes": String(cachedBytes),
                                "measurementBoundary": "clientDeliveryFromPreload"
                            ]))
                    }
#if DEBUG
                    var shapedWindow: (bytes: Int64, seconds: TimeInterval)?
                    let deliveredAt = ProcessInfo.processInfo.systemUptime
                    self.bufferLock.lock()
                    if self.firstShapedSendAt != nil { self.shapedBodyBytes += Int64(chunk.count) }
                    if delay > 0, let startedAt = self.shapedWindowStartedAt {
                        self.shapedWindowBytes += Int64(chunk.count)
                        // Open-ended originals can outlive the entire test.
                        // Publish actual capped delivery before connection EOF;
                        // never treat this fixture as upstream network capacity.
                        if self.shapedWindowBytes >= 8 * 1024 * 1024 {
                            shapedWindow = (self.shapedWindowBytes, deliveredAt - startedAt)
                            self.shapedWindowBytes = 0
                            self.shapedWindowStartedAt = deliveredAt
                        }
                    }
                    self.bufferLock.unlock()
                    if !self.upstreamIsNetworkLibraryBridge, let window = shapedWindow, window.seconds >= 0.25 {
                        PlaybackRecentThroughputStore.shared.record(
                            traceID: self.playbackTraceID, bytes: window.bytes,
                            seconds: window.seconds, backpressureSeconds: 0, now: deliveredAt)
                        DiagnosticLogStore.shared.record(.info,
                            categoryKey: "diagnostics.category.media",
                            messageKey: "diagnostics.media.proxy_transfer_finished",
                            details: self.diagnosticDetails([
                                "stage": "debugThrottleWindow",
                                "measurementBoundary": "cappedClientDelivery",
                                "bytes": String(window.bytes),
                                "elapsedMs": String(Int(window.seconds * 1_000)),
                                "effectiveBps": String(Int(Double(window.bytes) * 8 / window.seconds))]))
                    }
#endif
                    self.bufferLock.lock()
                    self.isSendingBody = false
                    self.bufferLock.unlock()
                    self.drainBufferedBody()
                })
            }
#if DEBUG
            if delay > 0 {
                DispatchQueue.global(qos: .utility).asyncAfter(
                    deadline: .now() + delay, execute: send)
            } else {
                send()
            }
#else
            send()
#endif
        } else if shouldClose {
            let terminalChunk = method == "GET" && clientUsesChunkedMediaResponse
                ? Data("0\r\n\r\n".utf8)
                : nil
            connection.send(content: terminalChunk, isComplete: true, completion: .contentProcessed { [weak self] error in
                self?.finish(with: error, source: "clientTerminalSend")
            })
        }
    }

    private func continueChunkedMediaResponseIfNeeded() -> Bool {
        guard clientUsesChunkedMediaResponse,
              let total = responseTotalLength,
              let responseStartOffset else {
            return false
        }
        let (nextOffset, overflow) = responseStartOffset.addingReportingOverflow(deliveredBodyBytes)
        guard !overflow, nextOffset < total else {
            return false
        }
        upstreamCompleted = false
        let end = nextOffset + min(maximumMediaSegmentBytes - 1, total - 1 - nextOffset)
        let nextRange = "bytes=\(nextOffset)-\(end)"
        startUpstreamTask(rangeOverride: nextRange)
        return true
    }

    private func continueContinuousRangeResponseIfNeeded() -> Bool {
        guard clientUsesContinuousRangeResponse,
              let total = responseTotalLength,
              let responseStartOffset else {
            return false
        }
        let (nextOffset, overflow) = responseStartOffset.addingReportingOverflow(deliveredBodyBytes)
        guard !overflow, nextOffset < total else {
            return false
        }
        upstreamCompleted = false
        let end = nextOffset + min(maximumMediaSegmentBytes - 1, total - 1 - nextOffset)
        let nextRange = "bytes=\(nextOffset)-\(end)"
        startUpstreamTask(rangeOverride: nextRange)
        return true
    }

    private func retryInterruptedTransfer(after error: Error?) -> Bool {
        let madeProgress = deliveredBodyBytes > bodyBytesAtTaskStart
        if madeProgress {
            consecutiveRetryFailures = 0
        } else {
            consecutiveRetryFailures += 1
        }
        let deliveredBytesInTask = max(deliveredBodyBytes - bodyBytesAtTaskStart, 0)
        guard !isFinished,
              method == "GET",
              let expectedBodyBytes,
              deliveredBytesInTask < expectedBodyBytes,
              (madeProgress || consecutiveRetryFailures < maximumConsecutiveRetryFailures),
              let responseStartOffset else {
            return false
        }
        retryAttempts += 1
        let nextOffset = responseStartOffset + deliveredBodyBytes
        let rangeEnd = responseEndOffset.flatMap { end in
            end >= nextOffset ? end : nil
        } ?? responseTotalLength.map { total in
            nextOffset + min(maximumMediaSegmentBytes - 1, max(total - 1 - nextOffset, 0))
        }
        let range = "bytes=\(nextOffset)-\(rangeEnd.map { String($0) } ?? "")"
        DiagnosticLogStore.shared.record(
            .warning,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.proxy_transfer_retry",
            details: diagnosticDetails([
                "attempt": "\(retryAttempts)",
                "consecutiveFailures": "\(consecutiveRetryFailures)",
                "deliveredBytes": "\(deliveredBodyBytes)",
                "expectedBytes": "\(expectedBodyBytes)",
                "reason": error?.localizedDescription ?? "prematureEOF"
            ])
        )
        startUpstreamTask(rangeOverride: range)
        return true
    }

    private func rejectClientRange(totalLength: Int64? = nil) {
        guard let connection else {
            finish(with: URLError(.badURL), source: "originalPreparationInvalidRange")
            return
        }
        lastStatusCode = 416
        let lengthHeader = totalLength.map { "Content-Range: bytes */\($0)\r\n" } ?? ""
        let response = "HTTP/1.1 416 Range Not Satisfiable\r\n\(lengthHeader)Content-Length: 0\r\nConnection: close\r\n\r\n"
        connection.send(content: Data(response.utf8), isComplete: true,
            completion: .contentProcessed { [weak self] _ in
                self?.finish(with: URLError(.badURL), source: "invalidOrUnsatisfiableRange")
            })
    }

    private func rejectUpstreamResponse() {
        guard let connection else {
            finish(with: URLError(.cannotParseResponse), source: "originalPreparationRejected")
            return
        }
        guard !didSendResponseHeaders else {
            finish(with: URLError(.cannotParseResponse), source: "invalidContinuationResponse")
            return
        }
        let response = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
        connection.send(
            content: Data(response.utf8),
            isComplete: true,
            completion: .contentProcessed { [weak self] _ in
                self?.finish(with: URLError(.cannotParseResponse))
            }
        )
        lastStatusCode = 502
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard
            allowsSelfSignedCertificates,
            let credential = CertificatePinStore.shared.credential(
                for: challenge,
                expectedHost: upstreamURL.host,
                context: TLSPinDiagnosticsContext(stage: "authenticatedMediaProxy", targetURL: upstreamURL)
            )
        else {
            let shouldReject = allowsSelfSignedCertificates
                && challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust
            completionHandler(shouldReject ? .cancelAuthenticationChallenge : .performDefaultHandling, nil)
            return
        }
        completionHandler(.useCredential, credential)
    }

    private func transportErrorDetails(_ error: Error?) -> [String: String] {
        guard let error else { return ["transportErrorKind": "none"] }
        if let networkError = error as? NWError {
            switch networkError {
            case .posix(let code): return ["transportErrorKind": "posix", "transportErrorCode": String(code.rawValue)]
            case .dns(let code): return ["transportErrorKind": "dns", "transportErrorCode": String(code)]
            case .tls(let code): return ["transportErrorKind": "tls", "transportErrorCode": String(code)]
            @unknown default: return ["transportErrorKind": "unknown"]
            }
        }
        return ["transportErrorKind": "other", "transportErrorCode": String((error as NSError).code)]
    }

    private func finish(with error: Error?, source: String = #function) {
        finishLock.lock()
        guard !finished else {
            finishLock.unlock()
            return
        }
        finished = true
        finishLock.unlock()
        bufferLock.lock()
#if DEBUG
        let shapedStart = firstShapedSendAt
        let shapedBytes = shapedBodyBytes
#endif
        taskDiagnostics.clientFinished(
            backpressure: upstreamSuspendedSeconds
                + (suspendedSinceUptime.map { max(ProcessInfo.processInfo.systemUptime - $0, 0) } ?? 0),
            suspendCount: upstreamSuspendCount, queuedBytes: pendingBodyBytes)
        coalesceFlushItem?.cancel()
        coalesceFlushItem = nil
        suspendedDataTask = nil
        suspendedSinceUptime = nil
        pendingBodyChunks.removeAll(keepingCapacity: false)
        pendingBodyBytes = 0
        let playlistDeliveryEvidence = isPlaylist
            ? playlistDeliveryDiagnostics.fields(upstreamReceived: playlistBody.count) : [:]
        bufferLock.unlock()
#if DEBUG
        if !upstreamIsNetworkLibraryBridge, error == nil, let shapedStart, shapedBytes >= 1_048_576 {
            let elapsed = ProcessInfo.processInfo.systemUptime - shapedStart
            PlaybackRecentThroughputStore.shared.record(
                traceID: playbackTraceID, bytes: shapedBytes,
                seconds: elapsed, backpressureSeconds: 0,
                now: ProcessInfo.processInfo.systemUptime)
            DiagnosticLogStore.shared.record(.info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_finished",
                details: diagnosticDetails(["stage": "debugThrottleMeasured",
                    "bytes": String(shapedBytes),
                    "elapsedMs": String(Int(elapsed * 1_000)),
                    "effectiveBps": String(Int(Double(shapedBytes) * 8 / max(elapsed, 0.001)))])
            )
        }
#endif
        let cancelReason = PlaybackProxyTermination.cancellationReason(source: source, error: error)
        let failure = cancelReason == nil ? error : nil
        let terminalDetails: [String: String] = [
                "status": lastStatusCode.map(String.init) ?? "-",
                "finishSource": cancelReason ?? source,
                "terminalKind": cancelReason == nil ? (failure == nil ? "complete" : "failure") : "cancelled",
                "errorDomain": failure.map { ($0 as NSError).domain } ?? "-",
                "errorCode": failure.map { String(($0 as NSError).code) } ?? "-",
                "taskReceivedBytes": task.flatMap {
                    taskDiagnostics.callback(taskID: $0.taskIdentifier).map { String($0.receivedBodyBytes) }
                } ?? "unknown",
                "responseStartOffset": responseStartOffset.map(String.init) ?? "-",
                "responseEndOffset": responseEndOffset.map(String.init) ?? "-",
                "range": activeRequestedRange ?? "-",
                "deliveredBytes": "\(isPlaylist ? Int64(playlistBody.count) : deliveredBodyBytes)",
                "expectedBytes": (isPlaylist ? playlistExpectedBodyBytes : expectedBodyBytes)
                    .map(String.init) ?? "-",
                "durationMs": "\(Int(Date().timeIntervalSince(startedAt) * 1_000))",
                "retries": "\(retryAttempts)",
                "result": cancelReason ?? (failure == nil ? "complete" : "failed")
        ]
        let terminalWithTransport = terminalDetails.merging(transportErrorDetails(failure)) { _, new in new }
            .merging(playlistDeliveryEvidence) { _, new in new }
        DiagnosticLogStore.shared.record(
            failure == nil ? .info : .warning,
            categoryKey: "diagnostics.category.media",
            messageKey: cancelReason == nil ? "diagnostics.media.proxy_transfer_finished" : "diagnostics.media.proxy_transfer_cancelled",
            details: diagnosticDetails(terminalWithTransport)
        )
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        if let task, task.state != .completed {
            taskDiagnostics.cancellationRequested(now: ProcessInfo.processInfo.systemUptime)
            DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.media.proxy_transfer_finished",
                details: diagnosticDetails(["stage": "upstreamCancellationRequested"]))
        }
        task?.cancel()
        task = nil
        if !usesSharedTransport { session?.invalidateAndCancel() }
        session = nil
        completion()
    }

    private var isFinished: Bool {
        finishLock.lock()
        defer { finishLock.unlock() }
        return finished
    }
}

private struct LocalFilePreview: Identifiable {
    let id = UUID()
    let url: URL
}

final class FilePreviewTrustDelegate: NSObject, URLSessionDelegate {
    let trustedHost: String?
    let allowsSelfSignedCertificates: Bool
    let stage: String
    let requestID: String?
    let targetURL: URL?

    init(trustedHost: String?, allowsSelfSignedCertificates: Bool,
         stage: String = "filePreview", requestID: String? = nil, targetURL: URL? = nil) {
        self.trustedHost = trustedHost
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.stage = stage
        self.requestID = requestID
        self.targetURL = targetURL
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
                context: TLSPinDiagnosticsContext(stage: stage, requestID: requestID, targetURL: targetURL)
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

private enum AuthenticatedFilePreviewLoader {
    static func download(
        from url: URL,
        filename: String,
        allowsSelfSignedCertificates: Bool,
        timeoutInterval: TimeInterval = 20
    ) async throws -> URL {
        let diagnostics = DiagnosticLogStore.shared
        let details = [
            "target": DiagnosticLogStore.redactedURL(url),
            "extension": (filename as NSString).pathExtension.lowercased(),
            "selfSigned": allowsSelfSignedCertificates ? "on" : "off"
        ]
        diagnostics.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.files.preview_download_started",
            details: details
        )

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeoutInterval
        configuration.timeoutIntervalForResource = min(180, timeoutInterval * 9)
        let delegate = FilePreviewTrustDelegate(
            trustedHost: url.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
        )
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        do {
            let (temporaryURL, response) = try await session.download(from: url)
            let expectedExtension = (filename as NSString).pathExtension.lowercased()
            let mimeType = response.mimeType?.lowercased() ?? ""
            let expectsJSON = expectedExtension == "json" || expectedExtension == "geojson"
            guard
                let httpResponse = response as? HTTPURLResponse,
                (200...299).contains(httpResponse.statusCode),
                expectsJSON || !mimeType.contains("json"),
                !mimeType.contains("html")
            else {
                throw URLError(.badServerResponse)
            }

            let safeName = safeFilename(filename)
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("NastartPreviews", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            let destination = directory.appendingPathComponent(safeName)
            try FileManager.default.moveItem(at: temporaryURL, to: destination)
            diagnostics.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.preview_download_succeeded",
                details: details.merging([
                    "status": "\(httpResponse.statusCode)",
                    "mime": httpResponse.mimeType ?? "-",
                    "bytes": "\(httpResponse.expectedContentLength)"
                ]) { current, _ in current }
            )
            return destination
        } catch {
            let nsError = error as NSError
            diagnostics.record(
                .error,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.files.preview_download_failed",
                details: details.merging([
                    "errorDomain": nsError.domain,
                    "errorCode": "\(nsError.code)"
                ]) { current, _ in current }
            )
            throw error
        }
    }

    private static func safeFilename(_ value: String) -> String {
        let candidate = (value as NSString).lastPathComponent
            .replacingOccurrences(of: ":", with: "-")
        return candidate.isEmpty ? "preview" : candidate
    }
}

private struct LocalFilePreviewScreen: View {
    let preview: LocalFilePreview
    var onEdit: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var loadedText: String?
    @State private var byteCount: Int = 0
    @State private var usesQuickLook = false
    @State private var showShare = false
    @State private var didCopy = false
    @State private var didLoad = false

    private var supportsTextViewer: Bool {
        DSMTextFormat.supports(preview.url.lastPathComponent)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let loadedText, !usesQuickLook {
                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            Text(ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file))
                            Text("·")
                            Text("\(loadedText.split(separator: "\n", omittingEmptySubsequences: false).count) 行")
                            Spacer()
                            if didCopy {
                                Label("devices.files.copied", systemImage: "checkmark")
                                    .foregroundStyle(.green)
                            }
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        Divider()
                        ScrollView([.vertical, .horizontal]) {
                            Text(verbatim: loadedText)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(16)
                        }
                    }
                } else {
                    QuickLookPreviewController(url: preview.url)
                        .ignoresSafeArea(edges: .bottom)
                }
            }
            .nastartPageTheme(continuousCanvas: true)
            .navigationTitle(preview.url.lastPathComponent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    MediaNavigationActionButton(Text("action.done")) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 12) {
                        if loadedText != nil {
                            Button {
                                usesQuickLook.toggle()
                            } label: {
                                Image(systemName: usesQuickLook ? "doc.text" : "eye")
                            }
                            .accessibilityLabel(Text(usesQuickLook ? "devices.files.text_view" : "devices.files.quicklook"))
                        }
                        if let loadedText {
                            Button {
                                UIPasteboard.general.string = loadedText
                                didCopy = true
                                Task {
                                    try? await Task.sleep(for: .seconds(1.5))
                                    didCopy = false
                                }
                            } label: {
                                Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                            }
                            .accessibilityLabel(Text("devices.files.copy_content"))
                        }
                        Button {
                            showShare = true
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel(Text("devices.files.share_or_open"))
                        if let onEdit {
                            Button {
                                onEdit()
                            } label: {
                                Image(systemName: "square.and.pencil")
                            }
                            .accessibilityLabel(Text("devices.files.edit.title"))
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showShare) {
            SystemShareView(items: [preview.url], includesVideoPlayers: false)
        }
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            guard supportsTextViewer,
                  let data = try? Data(contentsOf: preview.url) else { return }
            byteCount = data.count
            loadedText = DSMTextFormat.previewableText(data: data)
        }
        .onDisappear {
            if !showShare {
                try? FileManager.default.removeItem(at: preview.url.deletingLastPathComponent())
            }
        }
    }
}

private struct QuickLookPreviewController: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
            1
        }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}

private struct NetworkDetailView: View {
    let services: [LaunchpadService]
    let baseURL: URL?
    let endpoints: DSMConnectionEndpoints?
    let actualRoute: DSMConnectionRoute?

    var body: some View {
        List {
            Section {
                NastartIconValueRow("devices.network.address", symbol: "link", value: baseURL?.absoluteString ?? "-")
                NastartIconValueRow("devices.network.protocol", symbol: "lock.shield", value: baseURL?.scheme?.uppercased() ?? "-")
                NastartIconValueRow("devices.network.scope", symbol: "globe") {
                    Text(LocalizedStringKey(networkScopeKey))
                }
                NastartIconValueRow("devices.network.actual_route", symbol: "point.topleft.down.to.point.bottomright.curvepath") {
                    Text(LocalizedStringKey(actualRoute?.titleKey ?? "status.unknown"))
                }
            } header: {
                NastartSectionHeader40(title: "devices.network.connection", isFirstSection: true)
            }.nastartListSection()

            Section {
                NastartIconValueRow("devices.network.primary_domain", symbol: "network", value: endpointSummary(endpoints?.primaryDomain))
                NastartIconValueRow("devices.network.lan_address", symbol: "wifi", value: endpointSummary(endpoints?.lanAddress))
                NastartIconValueRow("devices.network.public_address", symbol: "antenna.radiowaves.left.and.right", value: endpointSummary(endpoints?.publicAddress))
            } header: {
                NastartSectionHeader40(title: "devices.network.endpoints")
            }.nastartListSection()

            Section {
                NastartIconValueRow("devices.network.online_count", symbol: "checkmark.circle", value: "\(reachableEntries.count)")
                NastartIconValueRow("devices.network.proxy_count", symbol: "arrow.triangle.branch", value: "\(reverseProxyCount)")
            } header: {
                NastartSectionHeader40(title: "devices.network.summary")
            }.nastartListSection()

            Section {
                if reachableEntries.isEmpty {
                    Text("devices.network.entries.empty")
                        .foregroundStyle(DeviceInformationStyle.note)
                } else {
                    ForEach(reachableEntries) { service in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(service.name)
                                    .font(.body.weight(.medium))
                                Spacer()
                                Text(LocalizedStringKey(service.sourceTitleKey))
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                            Text(endpointSummary(service.preferredEndpoint(for: baseURL)))
                                .font(.footnote.monospaced())
                                .foregroundStyle(DeviceInformationStyle.note)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 3)
                    }
                }
            } header: {
                NastartSectionHeader40(title: "devices.network.available_entries")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("devices.resource.network")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reachableEntries: [LaunchpadService] {
        var seen = Set<String>()
        return services.filter { service in
            guard
                service.status == .online,
                let endpoint = service.preferredEndpoint(for: baseURL)
            else {
                return false
            }
            return seen.insert(endpoint.absoluteString.lowercased()).inserted
        }
    }

    private var reverseProxyCount: Int {
        reachableEntries.filter { $0.source == .reverseProxy }.count
    }

    private var networkScopeKey: String {
        guard let host = baseURL?.host?.lowercased() else {
            return "status.unknown"
        }
        if NetworkHostClassifier.isPrivate(host) {
            return "devices.network.scope.lan"
        }
        return "devices.network.scope.remote"
    }

    private func endpointSummary(_ endpoint: URL?) -> String {
        guard let endpoint else { return "-" }
        let scheme = endpoint.scheme.map { "\($0)://" } ?? ""
        let host = endpoint.host ?? endpoint.absoluteString
        if let port = endpoint.port {
            return "\(scheme)\(host):\(port)"
        }
        return "\(scheme)\(host)"
    }
}

private func certificateTrustText(_ certificate: NASCertificateInfo?) -> String {
    guard let certificate else { return "-" }
    return NSLocalizedString(
        certificate.usesCustomTrust ? "devices.cert.trust.custom" : "devices.cert.trust.system",
        comment: ""
    )
}

private struct CertificateSecurityView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @State private var isChecking = false
    @State private var showCheckResult = false

    private var device: NASDevice {
        dataStore.device
    }

    var body: some View {
        List {
            Section {
                NastartIconValueRow("devices.detail.certificate", symbol: "checkmark.seal", value: certificateDaysText(device.certificateDaysRemaining))
                NastartIconValueRow("devices.cert.domain", symbol: "globe", value: device.certificate?.subject ?? "-")
                NastartIconValueRow("devices.cert.issuer", symbol: "building.columns", value: device.certificate?.issuer ?? "-")
                NastartIconValueRow("devices.cert.trust", symbol: "lock.shield", value: certificateTrustText(device.certificate))
                if let validFrom = device.certificate?.validFrom {
                    NastartIconValueRow("devices.cert.valid_from", symbol: "calendar") {
                        Text(validFrom, style: .date)
                    }
                }
                if let validUntil = device.certificate?.validUntil {
                    NastartIconValueRow("devices.cert.valid_until", symbol: "calendar.badge.clock") {
                        Text(validUntil, style: .date)
                    }
                }
            } header: {
                NastartSectionHeader40(title: "devices.cert.https", isFirstSection: true)
            }.nastartListSection()

            Section {
                NastartIconValueRow("devices.security.ssh", symbol: "terminal", value: sshStatusText(device.sshStatus))
            } footer: {
                Text("devices.security.ssh.footer")
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()

            Section {
                NavigationLink {
                    ReminderCreateView(defaultKind: .certificate)
                } label: {
                    NastartIconRowLabel("devices.cert.create_task", symbol: "bell.badge")
                }
                Button {
                    checkNow()
                } label: {
                    HStack {
                        NastartIconRowLabel("devices.cert.check_now", symbol: "arrow.clockwise")
                        Spacer()
                        if isChecking {
                            ProgressView()
                        }
                    }
                }
                .disabled(isChecking || connectionStore.dsmSession == nil)
            } header: {
                NastartSectionHeader40(title: "devices.cert.actions")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("devices.maintenance.certificate")
        .navigationBarTitleDisplayMode(.inline)
        .alert(
            LocalizedStringKey(
                device.certificate == nil ? "devices.cert.check_unavailable" : "devices.cert.check_complete"
            ),
            isPresented: $showCheckResult
        ) {
            Button("action.ok", role: .cancel) {}
        }
    }

    private func checkNow() {
        guard let session = connectionStore.dsmSession else { return }
        isChecking = true
        Task {
            await dataStore.refreshDSM(session: session, useAgent: connectionStore.usesAgent)
            await MainActor.run {
                isChecking = false
                showCheckResult = true
            }
        }
    }
}

private struct AgentStatusView: View {
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var isCheckingAgent = false

    private var pairedHealth: AgentHealthSnapshot? {
        guard let connection = connectionStore.agentConnection,
              let health = dataStore.agentHealth,
              health.agentID == connection.agentID else {
            return nil
        }
        return health
    }

    private func statusDisplayKey(at now: Date) -> String {
        AgentMonitoringPresentation.statusKey(
            isPaired: connectionStore.usesAgent,
            health: pairedHealth,
            at: now
        )
    }

    private func statusMessageKey(at now: Date) -> String {
        guard connectionStore.usesAgent else { return "devices.agent.state.not_configured" }
        switch pairedHealth?.state(at: now) {
        case .connected:
            return "devices.agent.connected"
        case .stale:
            return "devices.agent.state.stale"
        case .failed:
            return "devices.agent.state.failed"
        case nil:
            return "devices.agent.state.awaiting"
        }
    }

    private func statusColor(at now: Date) -> Color {
        guard connectionStore.usesAgent else { return .secondary }
        switch pairedHealth?.state(at: now) {
        case .connected: return .green
        case .stale: return .orange
        case .failed: return .red
        case nil: return .secondary
        }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let now = context.date
            List {
                Section {
                    NastartIconValueRow(
                        "devices.agent.mode",
                        symbol: "antenna.radiowaves.left.and.right",
                        value: NSLocalizedString(statusDisplayKey(at: now), comment: "")
                    )
                    if let seenAt = pairedHealth?.lastSeenAt {
                        NastartIconValueRow("devices.agent.last_seen", symbol: "clock") {
                            Text(seenAt, style: .time)
                        }
                    }
                    NastartIconValueRow(
                        "devices.security.ssh",
                        symbol: "terminal",
                        value: sshStatusText(dataStore.device.sshStatus)
                    )
                }.nastartListSection()

                Section {
                    NavigationLink {
                        AgentSetupGuideView()
                    } label: {
                        NastartIconRowLabel(
                            connectionStore.usesAgent ? "devices.agent.ssh.desktop" : "agent.action.pair",
                            symbol: "desktopcomputer"
                        )
                    }
                    if connectionStore.usesAgent {
                        Button {
                            guard !isCheckingAgent else { return }
                            isCheckingAgent = true
                            Task {
                                defer { isCheckingAgent = false }
                                await dataStore.refreshAgentStatusOrSnapshot(using: connectionStore, force: true)
                            }
                        } label: {
                            HStack {
                                NastartIconRowLabel("devices.agent.refresh", symbol: "arrow.clockwise")
                                Spacer()
                                if isCheckingAgent { ProgressView() }
                            }
                        }
                        .disabled(isCheckingAgent)
                    }
                } header: {
                    NastartSectionHeader40(title: "devices.agent.setup_paths")
                } footer: {
                    Text("devices.agent.ssh.footer")
                        .foregroundStyle(DeviceInformationStyle.note)
                }.nastartListSection()

                Section {
                    HStack(alignment: .top, spacing: 12) {
                        NastartRowIcon(symbol: "antenna.radiowaves.left.and.right", color: statusColor(at: now))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(LocalizedStringKey(statusMessageKey(at: now)))
                            if !connectionStore.usesAgent {
                                Text("tasks.watch.agent.detail_unpaired")
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            } else if pairedHealth?.state(at: now) == .failed,
                                      let reasonKey = pairedHealth?.failureReasonKey {
                                Text(LocalizedStringKey(reasonKey))
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                        }
                    }
                    .foregroundStyle(statusColor(at: now))
                }.nastartListSection()
            }
            .nastartInlineStackedPageList()
            .navigationTitle("devices.maintenance.agent")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// DSM and macOS bookkeeping such as `#recycle`, `@eaDir` and `.fseventsd`.
enum FileBrowserSystemItems {
    static func isSystemItem(named name: String) -> Bool {
        name.hasPrefix(".") || name.hasPrefix("#") || name.hasPrefix("@")
    }
}
