import SwiftUI
import UIKit

enum PhotoDisplayMode: String, CaseIterable, Identifiable {
    case day
    case month
    case year
    case folders

    var id: String { rawValue }

    var title: String {
        switch self {
        case .day: return "天"
        case .month: return "月"
        case .year: return "年"
        case .folders: return "文件夹"
        }
    }

    var granularity: PhotoTimelineGranularity? {
        switch self {
        case .day: return .day
        case .month: return .month
        case .year: return .year
        case .folders: return nil
        }
    }
}

private enum PhotoModalSheet: Identifiable {
    case peopleAndIntelligence
    case locations
    case scenesAndOCR

    var id: String {
        switch self {
        case .peopleAndIntelligence: return "peopleAndIntelligence"
        case .locations: return "locations"
        case .scenesAndOCR: return "scenesAndOCR"
        }
    }
}

private struct PhotoPreviewPresentation: Identifiable {
    let id = UUID()
    let photos: [PhotoAssetItem]
    let initialIndex: Int
}

/// Presents UIActivityViewController directly on the top-most UIViewController,
/// avoiding the SwiftUI fullScreenCover + .sheet white-screen bug and supporting iPad popovers.
@MainActor
private enum PhotoNativeSharePresenter {
    static func present(items: [Any]) {
        guard !items.isEmpty else { return }
        guard let topVC = topViewController() else { return }
        let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = topVC.view
            popover.sourceRect = CGRect(
                x: topVC.view.bounds.midX,
                y: topVC.view.bounds.maxY - 64,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = [.down, .up]
        }
        topVC.present(activityVC, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
        let keyWindow = scenes
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? scenes.flatMap(\.windows).first
        var top = keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

struct PhotoAlbumView: View {
    @EnvironmentObject private var connection: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @ObservedObject private var cloudSyncStore = CloudSyncStore.shared
    @StateObject private var store = PhotoAlbumStore()
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var displayMode: PhotoDisplayMode = .day
    @State private var isCompactGrid = false
    @State private var isSearchVisible = false
    @State private var activeModalSheet: PhotoModalSheet?

    // Multi-select mode (Apple Photos style)
    @State private var isSelecting = false
    @State private var selectedPhotoIDs: Set<String> = []
    @State private var isPerformingBatchAction = false
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?

    @State private var previewPresentation: PhotoPreviewPresentation?

    @State private var clusterToRename: PhotoFaceCluster?
    @State private var synologyPersonToRename: SynologyPersonItem?
    @State private var renameDraft: String = ""
    @State private var clusterToMerge: PhotoFaceCluster?

    private var hasPhotoPlus: Bool {
        entitlementStore.canUse(.photoIntelligence)
    }

    private var isRegularWidth: Bool {
        horizontalSizeClass == .regular
    }

    private var dayGridColumns: [GridItem] {
        let base = isRegularWidth ? 6 : 4
        let count = isCompactGrid ? (base + 1) : base
        return Array(repeating: GridItem(.flexible(), spacing: 2), count: count)
    }

    private var monthGridColumns: [GridItem] {
        let base = isRegularWidth ? 9 : 6
        let count = isCompactGrid ? (base + 2) : base
        return Array(repeating: GridItem(.flexible(), spacing: 1.5), count: count)
    }

    private var yearGridColumns: [GridItem] {
        let count = isRegularWidth ? 2 : 1
        return Array(repeating: GridItem(.flexible(), spacing: 14), count: count)
    }

    private var folderGridColumns: [GridItem] {
        let count = isRegularWidth ? 6 : 4
        return Array(repeating: GridItem(.flexible(), spacing: 12), count: count)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                if isSearchVisible {
                    inlineSearchBar
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                contentBody
            }

            if store.selectedSource != nil {
                if isSelecting {
                    floatingBatchActionBar
                        .padding(.horizontal, isRegularWidth ? 120 : 14)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    floatingBottomModeBar
                        .padding(.horizontal, isRegularWidth ? 120 : 14)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.82), in: Capsule())
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if isSelecting {
                    Text(selectedPhotoIDs.isEmpty ? "选择项目" : "已选 \(selectedPhotoIDs.count) 项")
                        .font(.headline.weight(.semibold))
                } else {
                    spaceSwitcherMenu
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if isSelecting {
                    Button("取消") {
                        exitSelectionMode()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("photos.toolbar.cancelSelect")
                } else {
                    if store.selectedSource != nil && displayMode != .year {
                        Button("选择") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isSelecting = true
                                selectedPhotoIDs.removeAll()
                            }
                        }
                        .accessibilityIdentifier("photos.toolbar.select")
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isSearchVisible.toggle()
                            if !isSearchVisible {
                                store.searchQuery = ""
                            }
                        }
                    } label: {
                        Image(systemName: isSearchVisible ? "magnifyingglass.circle.fill" : "magnifyingglass")
                    }
                    .accessibilityIdentifier("photos.toolbar.search")

                    Menu {
                        Button {
                            Task {
                                await store.refreshSources(dataStore: dataStore, connection: connection)
                                await store.loadCurrentFolder(dataStore: dataStore, connection: connection)
                                await store.refreshTimeline(dataStore: dataStore, connection: connection)
                                await store.refreshSynologyPersons(connection: connection)
                            }
                        } label: {
                            Label("刷新相册与空间", systemImage: "arrow.clockwise")
                        }

                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isCompactGrid.toggle()
                            }
                        } label: {
                            Label(
                                isCompactGrid ? "切换为标准网格" : "切换为紧凑网格",
                                systemImage: isCompactGrid ? "square.grid.2x2" : "square.grid.3x3"
                            )
                        }

                        Button {
                            activeModalSheet = .peopleAndIntelligence
                        } label: {
                            Label("人物与智能索引", systemImage: "sparkles")
                        }

                        if hasPhotoPlus {
                            Divider()
                            Button {
                                store.startVisionIndexing(
                                    dataStore: dataStore,
                                    connection: connection,
                                    entitlementStore: entitlementStore,
                                    maxPhotosToIndex: 200
                                )
                            } label: {
                                Label(
                                    store.isIndexing
                                        ? "正在端侧索引 (\(store.indexProgressCompleted)/\(store.indexProgressTotal))…"
                                        : "端侧 Vision 索引（200 张）",
                                    systemImage: "face.smiling"
                                )
                            }
                            .disabled(store.isIndexing || store.selectedSource == nil || store.unindexedPhotoCount == 0)

                            Button {
                                Task {
                                    await store.syncIndexWithCloud(
                                        cloudSyncStore: cloudSyncStore,
                                        entitlementStore: entitlementStore
                                    )
                                }
                            } label: {
                                Label("同步 iCloud 相册索引", systemImage: "icloud.and.arrow.up")
                            }
                            .disabled(store.isSyncingIndex)
                        }
                    } label: {
                        if store.isIndexing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                    .accessibilityIdentifier("photos.toolbar.menu")
                }
            }
        }
        .task {
            await store.refreshSources(dataStore: dataStore, connection: connection)
        }
        .fullScreenCover(item: $previewPresentation) { presentation in
            PhotoFullScreenPreviewSheet(
                photos: presentation.photos,
                initialIndex: presentation.initialIndex,
                store: store,
                hasPlus: hasPhotoPlus
            )
            .environmentObject(connection)
            .environmentObject(dataStore)
            .environmentObject(entitlementStore)
        }
        .sheet(item: $activeModalSheet) { sheet in
            switch sheet {
            case .peopleAndIntelligence:
                PhotoIntelligenceHubSheet(
                    store: store,
                    hasPlus: hasPhotoPlus,
                    cloudSyncStore: cloudSyncStore,
                    onSelectSynologyPerson: { person in
                        activeModalSheet = nil
                        displayMode = .day
                        Task {
                            await store.selectSynologyPerson(person, connection: connection)
                        }
                    },
                    onRenameSynologyPerson: { person in
                        renameDraft = person.trimmedName ?? ""
                        synologyPersonToRename = person
                    },
                    onSelectCluster: { cluster in
                        store.clearAllFilters()
                        store.selectedClusterID = cluster.id
                        displayMode = .day
                        activeModalSheet = nil
                    },
                    onSelectKeyword: { keyword in
                        store.clearAllFilters()
                        store.searchQuery = keyword
                        isSearchVisible = true
                        displayMode = .day
                        activeModalSheet = nil
                    },
                    onRenameCluster: { cluster in
                        renameDraft = cluster.trimmedName ?? ""
                        clusterToRename = cluster
                    },
                    onMergeCluster: { cluster in
                        clusterToMerge = cluster
                    }
                )
                .environmentObject(connection)
                .environmentObject(dataStore)
                .environmentObject(entitlementStore)

            case .locations:
                PhotoLocationsSheet(
                    store: store,
                    onSelectLocation: { location in
                        store.clearAllFilters()
                        store.selectedLocationFilter = location
                        displayMode = .day
                        activeModalSheet = nil
                    }
                )
                .environmentObject(connection)
                .environmentObject(dataStore)

            case .scenesAndOCR:
                PhotoScenesSheet(
                    store: store,
                    hasPlus: hasPhotoPlus,
                    onSelectKeyword: { keyword in
                        store.clearAllFilters()
                        store.searchQuery = keyword
                        isSearchVisible = true
                        displayMode = .day
                        activeModalSheet = nil
                    },
                    onOpenIntelligence: {
                        activeModalSheet = .peopleAndIntelligence
                    }
                )
                .environmentObject(connection)
                .environmentObject(dataStore)
                .environmentObject(entitlementStore)
            }
        }
        .sheet(item: $clusterToRename) { cluster in
            PhotoClusterRenameSheet(
                currentName: cluster.trimmedName ?? "",
                draft: $renameDraft,
                onSave: { newName in
                    store.renameCluster(id: cluster.id, name: newName, entitlementStore: entitlementStore)
                    clusterToRename = nil
                },
                onCancel: {
                    clusterToRename = nil
                }
            )
            .presentationDetents([.fraction(0.32)])
        }
        .sheet(item: $synologyPersonToRename) { person in
            PhotoClusterRenameSheet(
                currentName: person.trimmedName ?? "",
                draft: $renameDraft,
                onSave: { newName in
                    let target = person
                    synologyPersonToRename = nil
                    Task {
                        await store.renameSynologyPerson(target, name: newName ?? "", connection: connection)
                    }
                },
                onCancel: {
                    synologyPersonToRename = nil
                }
            )
            .presentationDetents([.fraction(0.32)])
        }
        .sheet(item: $clusterToMerge) { sourceCluster in
            PhotoClusterMergeSheet(
                sourceCluster: sourceCluster,
                candidates: store.activeClusters.filter { $0.id != sourceCluster.id },
                store: store,
                onMerge: { targetID in
                    _ = store.mergeClusters(
                        sourceID: sourceCluster.id,
                        into: targetID,
                        entitlementStore: entitlementStore
                    )
                    clusterToMerge = nil
                },
                onCancel: {
                    clusterToMerge = nil
                }
            )
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: - Selection & Batch Actions

    private var currentSelectablePhotos: [PhotoAssetItem] {
        switch displayMode {
        case .folders:
            return store.folderPhotos
        case .day, .month, .year:
            return store.filteredPhotos(from: store.allLoadedPhotos, hasPlus: hasPhotoPlus)
        }
    }

    private var selectedPhotosList: [PhotoAssetItem] {
        let lookup = Dictionary(currentSelectablePhotos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return currentSelectablePhotos.filter { selectedPhotoIDs.contains($0.id) && lookup[$0.id] != nil }
    }

    private func exitSelectionMode() {
        withAnimation(.easeInOut(duration: 0.2)) {
            isSelecting = false
            selectedPhotoIDs.removeAll()
        }
    }

    private func toggleSelection(for photo: PhotoAssetItem) {
        if selectedPhotoIDs.contains(photo.id) {
            selectedPhotoIDs.remove(photo.id)
        } else {
            selectedPhotoIDs.insert(photo.id)
        }
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) {
            toastMessage = message
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                toastMessage = nil
            }
        }
    }

    private func saveSinglePhoto(_ photo: PhotoAssetItem) {
        Task {
            showToast("正在保存原图到系统相册…")
            do {
                try await store.savePhotoToSystemLibrary(photo, connection: connection)
                showToast("已保存到系统相册")
            } catch {
                showToast(error.localizedDescription)
            }
        }
    }

    private func sharePhotos(_ photos: [PhotoAssetItem]) {
        guard !photos.isEmpty else { return }
        Task {
            isPerformingBatchAction = true
            showToast("正在准备分享…")
            defer { isPerformingBatchAction = false }
            let urls = await store.exportShareFiles(for: photos, connection: connection)
            if urls.isEmpty {
                showToast("照片数据加载失败，无法分享")
            } else {
                toastMessage = nil
                PhotoNativeSharePresenter.present(items: urls)
            }
        }
    }

    private var floatingBatchActionBar: some View {
        HStack(spacing: 12) {
            Button {
                let targets = selectedPhotosList
                guard !targets.isEmpty else { return }
                Task {
                    isPerformingBatchAction = true
                    showToast("正在保存 \(targets.count) 张照片到系统相册…")
                    defer { isPerformingBatchAction = false }
                    do {
                        let count = try await store.savePhotosToSystemLibrary(targets, connection: connection)
                        showToast("已保存 \(count) 张照片到系统相册")
                        exitSelectionMode()
                    } catch {
                        showToast(error.localizedDescription)
                    }
                }
            } label: {
                Label("保存到相册", systemImage: "square.and.arrow.down")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .disabled(selectedPhotoIDs.isEmpty || isPerformingBatchAction)
            .accessibilityIdentifier("photos.batch.save")

            Divider().frame(height: 20)

            Button {
                let targets = selectedPhotosList
                sharePhotos(targets)
            } label: {
                Label("分享", systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .disabled(selectedPhotoIDs.isEmpty || isPerformingBatchAction)
            .accessibilityIdentifier("photos.batch.share")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }

    // MARK: - Top Space / Source Switcher

    private var spaceSwitcherMenu: some View {
        Menu {
            if store.sources.isEmpty {
                Text("未发现可用照片源")
            } else {
                let synoSources = store.sources.filter { $0.kind.isSynologyPhotos }
                let otherSources = store.sources.filter { !$0.kind.isSynologyPhotos }

                if !synoSources.isEmpty {
                    Section("Synology Photos（自动同步）") {
                        ForEach(synoSources) { source in
                            Button {
                                Task {
                                    await store.selectSource(source, dataStore: dataStore, connection: connection)
                                }
                            } label: {
                                Label {
                                    Text(source.title)
                                } icon: {
                                    Image(systemName: store.selectedSource?.id == source.id ? "checkmark" : source.kind.symbolName)
                                }
                            }
                        }
                    }
                }

                if !otherSources.isEmpty {
                    Section("其他存储源") {
                        ForEach(otherSources) { source in
                            Button {
                                Task {
                                    await store.selectSource(source, dataStore: dataStore, connection: connection)
                                }
                            } label: {
                                Label {
                                    Text("\(source.kind.displayLabel) · \(source.title)")
                                } icon: {
                                    Image(systemName: store.selectedSource?.id == source.id ? "checkmark" : source.kind.symbolName)
                                }
                            }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(store.selectedSource?.title ?? "相册")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("photos.toolbar.spaceSwitcher")
    }

    // MARK: - Inline Search Bar

    private var inlineSearchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(
                hasPhotoPlus ? "搜索文件名、地点、OCR 文字、场景或人物" : "搜索文件名或地点",
                text: $store.searchQuery
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            if !store.searchQuery.isEmpty {
                Button {
                    store.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Main Content Switch

    @ViewBuilder
    private var contentBody: some View {
        if store.selectedSource == nil {
            PhotoEmptyStateView(
                title: "尚未连接照片源",
                systemImage: "photo.on.rectangle.angled",
                description: "登录群晖 DSM 后会自动同步 Synology Photos 个人空间与共享空间；也可在「存储与媒体」中添加 SMB / WebDAV。"
            )
        } else {
            switch displayMode {
            case .day:
                timelineGalleryView(granularity: .day)
            case .month:
                timelineGalleryView(granularity: .month)
            case .year:
                yearGalleryView
            case .folders:
                folderGridBrowserView
            }
        }
    }

    // MARK: - Floating Bottom Pill Bar (天 / 月 / 年 / 文件夹)

    private var floatingBottomModeBar: some View {
        HStack(spacing: 4) {
            ForEach(PhotoDisplayMode.allCases) { mode in
                let isSelected = displayMode == mode
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        displayMode = mode
                    }
                    if mode == .folders && store.folders.isEmpty && store.folderPhotos.isEmpty {
                        Task {
                            await store.loadCurrentFolder(dataStore: dataStore, connection: connection)
                        }
                    }
                } label: {
                    Text(mode.title)
                        .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color(.systemBackground))
                                    .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("photos.mode.\(mode.rawValue)")
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.10), radius: 12, y: 4)
    }

    // MARK: - Smart Categories Carousel (2x2 Mosaic Cards)

    private var smartCategoriesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("分类")
                    .font(.headline.weight(.bold))
                Spacer()
                if let source = store.selectedSource, source.kind.isSynologyPhotos {
                    Label(
                        source.usesSynologyPhotosAPI ? "已同步 Synology Photos" : "自动索引目录",
                        systemImage: "checkmark.seal.fill"
                    )
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    // 1. 最近添加 (Free)
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.clearAllFilters()
                            store.showRecentOnly = true
                            displayMode = .day
                        }
                    } label: {
                        PhotoCategoryMosaicCard(
                            title: "最近添加",
                            subtitle: store.recentPhotos.isEmpty ? nil : "\(store.recentPhotos.count)",
                            photos: Array(store.recentPhotos.prefix(4)),
                            fallbackSymbol: "clock.arrow.circlepath",
                            accentColor: .blue,
                            showPlusBadge: false,
                            store: store
                        )
                    }
                    .buttonStyle(.plain)

                    // 2. 人物 (Synology Server People first, fallback to Vision Face Clustering)
                    Button {
                        activeModalSheet = .peopleAndIntelligence
                    } label: {
                        PhotoPeopleCategoryCard(
                            synologyPersons: Array(store.synologyPersons.prefix(4)),
                            totalSynologyCount: store.synologyPersons.count,
                            clusters: Array(store.activeClusters.prefix(4)),
                            totalClusterCount: store.activeClusters.count,
                            hasPlus: hasPhotoPlus,
                            store: store
                        )
                    }
                    .buttonStyle(.plain)

                    // 3. 位置 (Auto from Synology Photos address)
                    Button {
                        activeModalSheet = .locations
                    } label: {
                        let locPhotos = store.locationGroups.prefix(4).compactMap(\.photos.first)
                        PhotoCategoryMosaicCard(
                            title: "位置",
                            subtitle: store.locationGroups.isEmpty ? nil : "\(store.locationGroups.count) 处",
                            photos: locPhotos,
                            fallbackSymbol: "map.fill",
                            accentColor: .green,
                            showPlusBadge: false,
                            store: store
                        )
                    }
                    .buttonStyle(.plain)

                    // 4. 标签与文字 (Nastart Plus OCR + Scene Keywords)
                    Button {
                        activeModalSheet = .scenesAndOCR
                    } label: {
                        let indexedIDs = Set(store.indexPayload.records.keys)
                        let indexedPhotos = store.allLoadedPhotos.filter { indexedIDs.contains($0.id) }
                        PhotoCategoryMosaicCard(
                            title: "标签与文字",
                            subtitle: store.topSceneLabels.isEmpty ? nil : "\(store.topSceneLabels.count) 类",
                            photos: Array(indexedPhotos.prefix(4)),
                            fallbackSymbol: "text.viewfinder",
                            accentColor: .purple,
                            showPlusBadge: !hasPhotoPlus,
                            store: store
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Active Filter Banner

    @ViewBuilder
    private var activeFilterBanner: some View {
        if store.hasActiveFilter {
            HStack(spacing: 8) {
                Image(systemName: "line.3.horizontal.decrease.circle.fill")
                    .foregroundStyle(Color.accentColor)
                Text(activeFilterSummaryText)
                    .font(.footnote.weight(.medium))
                    .lineLimit(1)
                Spacer()
                Button("清除") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.clearAllFilters()
                    }
                }
                .font(.footnote.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 14)
        }
    }

    private var activeFilterSummaryText: String {
        var parts: [String] = []
        if store.showRecentOnly { parts.append("最近添加") }
        if let year = store.selectedYearFilter { parts.append("\(year)年") }
        if let loc = store.selectedLocationFilter { parts.append(loc) }
        if let person = store.selectedSynologyPerson {
            parts.append("人物：\(store.displayName(for: person))")
        } else if let clusterID = store.selectedClusterID,
                  let cluster = store.indexPayload.clusters[clusterID], !cluster.isDeleted {
            parts.append("人物：\(store.displayName(for: cluster))")
        }
        let q = store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty { parts.append("关键词：\(q)") }
        return parts.joined(separator: " · ")
    }

    // MARK: - Timeline Gallery View (Day & Month)

    private func timelineGalleryView(granularity: PhotoTimelineGranularity) -> some View {
        let sections = store.timelineSections(granularity: granularity, hasPlus: hasPhotoPlus)
        let flatPhotos = sections.flatMap(\.items)
        let columns = granularity == .day ? dayGridColumns : monthGridColumns
        let spacing: CGFloat = granularity == .day ? 2 : 1.5

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !store.hasActiveFilter && !isSearchVisible && !isSelecting {
                    smartCategoriesSection
                }

                activeFilterBanner

                if store.isIndexing, store.indexProgressTotal > 0 {
                    indexingProgressBanner
                }

                if let error = store.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding(.horizontal, 14)
                }

                if (store.isLoadingTimeline || store.isLoadingSynologyPersonPhotos) && flatPhotos.isEmpty {
                    ProgressView("正在同步相册时间轴…")
                        .frame(maxWidth: .infinity, minHeight: 240)
                } else if sections.isEmpty {
                    PhotoEmptyStateView(
                        title: store.hasActiveFilter ? "没有匹配的照片" : "当前空间暂无照片",
                        systemImage: "photo.stack",
                        description: store.hasActiveFilter
                            ? "可清除筛选条件，或升级 Nastart Plus 搜索 OCR 文字、场景与人物。"
                            : "可在顶部切换「个人空间 / 共享空间」或前往底部「文件夹」浏览。"
                    )
                    .padding(.top, 28)
                } else {
                    LazyVStack(alignment: .leading, spacing: granularity == .day ? 18 : 14) {
                        ForEach(sections) { section in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(section.title)
                                        .font(granularity == .day ? .headline.weight(.bold) : .subheadline.weight(.bold))
                                        .foregroundStyle(.primary)
                                    if let loc = section.locationSummary {
                                        Text("· \(loc)")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 8)
                                    Text("\(section.items.count)")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 14)

                                LazyVGrid(columns: columns, spacing: spacing) {
                                    ForEach(section.items) { photo in
                                        gridCellView(for: photo, in: flatPhotos)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 84)
        }
        .refreshable {
            await store.refreshTimeline(dataStore: dataStore, connection: connection)
            await store.refreshSynologyPersons(connection: connection)
        }
    }

    @ViewBuilder
    private func gridCellView(for photo: PhotoAssetItem, in list: [PhotoAssetItem]) -> some View {
        let isSelected = selectedPhotoIDs.contains(photo.id)
        PhotoGridCell(
            photo: photo,
            store: store,
            isSelecting: isSelecting,
            isSelected: isSelected
        )
        .onTapGesture {
            if isSelecting {
                toggleSelection(for: photo)
            } else {
                openPreview(photo: photo, in: list)
            }
        }
        .contextMenu {
            Button {
                openPreview(photo: photo, in: list)
            } label: {
                Label("查看大图", systemImage: "eye")
            }
            Button {
                saveSinglePhoto(photo)
            } label: {
                Label("保存到系统相册", systemImage: "square.and.arrow.down")
            }
            Button {
                sharePhotos([photo])
            } label: {
                Label("分享照片", systemImage: "square.and.arrow.up")
            }
            if !isSelecting {
                Divider()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isSelecting = true
                        selectedPhotoIDs = [photo.id]
                    }
                } label: {
                    Label("多选", systemImage: "checkmark.circle")
                }
            }
        }
    }

    // MARK: - Year Hero Cards View

    private var yearGalleryView: some View {
        let sections = store.timelineSections(granularity: .year, hasPlus: hasPhotoPlus)

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                activeFilterBanner

                if store.isLoadingTimeline && sections.isEmpty {
                    ProgressView("正在加载年度视图…")
                        .frame(maxWidth: .infinity, minHeight: 240)
                } else if sections.isEmpty {
                    PhotoEmptyStateView(
                        title: "暂无年度照片",
                        systemImage: "calendar",
                        description: "切换其他空间或下拉刷新以同步照片。"
                    )
                    .padding(.top, 36)
                } else {
                    LazyVGrid(columns: yearGridColumns, spacing: 14) {
                        ForEach(sections) { section in
                            let yearValue = Calendar.current.component(.year, from: section.date)
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    store.selectedYearFilter = yearValue
                                    displayMode = .month
                                }
                            } label: {
                                PhotoYearHeroCard(section: section, store: store)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                }
            }
            .padding(.bottom, 84)
        }
        .refreshable {
            await store.refreshTimeline(dataStore: dataStore, connection: connection)
        }
    }

    // MARK: - Folders Grid Browser

    private var folderGridBrowserView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if store.folderBreadcrumbs.count > 1 {
                    HStack(spacing: 8) {
                        Button {
                            Task {
                                await store.navigateUp(dataStore: dataStore, connection: connection)
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.subheadline.weight(.semibold))
                                .padding(7)
                                .background(Color(.secondarySystemGroupedBackground), in: Circle())
                        }
                        .buttonStyle(.plain)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(Array(store.folderBreadcrumbs.enumerated()), id: \.element.id) { idx, crumb in
                                    if idx > 0 {
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                    Button(crumb.title) {
                                        Task {
                                            await store.openFolderCrumb(crumb, dataStore: dataStore, connection: connection)
                                        }
                                    }
                                    .font(.subheadline.weight(idx == store.folderBreadcrumbs.count - 1 ? .semibold : .regular))
                                    .foregroundStyle(idx == store.folderBreadcrumbs.count - 1 ? .primary : .secondary)
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                }

                if store.isLoadingFolder && store.folders.isEmpty && store.folderPhotos.isEmpty {
                    ProgressView("正在加载文件夹…")
                        .frame(maxWidth: .infinity, minHeight: 220)
                } else {
                    if !store.folders.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("文件夹")
                                .font(.headline.weight(.bold))
                                .padding(.horizontal, 14)

                            LazyVGrid(columns: folderGridColumns, spacing: 14) {
                                ForEach(store.folders) { folder in
                                    Button {
                                        Task {
                                            await store.openFolder(folder, dataStore: dataStore, connection: connection)
                                        }
                                    } label: {
                                        PhotoVisualFolderCard(folder: folder)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 14)
                        }
                        .padding(.top, 8)
                    }

                    if !store.folderPhotos.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("照片（\(store.folderPhotos.count)）")
                                    .font(.headline.weight(.bold))
                                Spacer()
                            }
                            .padding(.horizontal, 14)

                            LazyVGrid(columns: dayGridColumns, spacing: 2) {
                                ForEach(store.folderPhotos) { photo in
                                    gridCellView(for: photo, in: store.folderPhotos)
                                }
                            }
                        }
                    } else if store.folders.isEmpty {
                        PhotoEmptyStateView(
                            title: "空文件夹",
                            systemImage: "folder",
                            description: "当前目录下没有子文件夹或受支持的图片。"
                        )
                        .padding(.top, 36)
                    }
                }
            }
            .padding(.bottom, 84)
        }
        .refreshable {
            await store.loadCurrentFolder(dataStore: dataStore, connection: connection)
        }
    }

    private var indexingProgressBanner: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
            VStack(alignment: .leading, spacing: 2) {
                Text("端侧 Vision 正在索引（\(store.indexProgressCompleted)/\(store.indexProgressTotal)）")
                    .font(.caption.weight(.semibold))
                if let notice = store.indexingThermalNotice {
                    Text(notice)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
                ProgressView(
                    value: Double(store.indexProgressCompleted),
                    total: Double(max(1, store.indexProgressTotal))
                )
            }
            Button("暂停") {
                store.cancelVisionIndexing()
            }
            .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 14)
    }

    private func openPreview(photo: PhotoAssetItem, in list: [PhotoAssetItem]) {
        guard !list.isEmpty else { return }
        let fullIndex = list.firstIndex(where: { $0.id == photo.id }) ?? 0
        let halfWindow = 200
        let start = max(0, fullIndex - halfWindow)
        let end = min(list.count, fullIndex + halfWindow)
        let slice = Array(list[start..<end])
        previewPresentation = PhotoPreviewPresentation(
            photos: slice,
            initialIndex: fullIndex - start
        )
    }
}

// MARK: - Category 2x2 Mosaic Card

private struct PhotoCategoryMosaicCard: View {
    let title: String
    let subtitle: String?
    let photos: [PhotoAssetItem]
    let fallbackSymbol: String
    let accentColor: Color
    let showPlusBadge: Bool
    @ObservedObject var store: PhotoAlbumStore

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if photos.isEmpty {
                        ZStack {
                            Color(.secondarySystemGroupedBackground)
                            Image(systemName: fallbackSymbol)
                                .font(.system(size: 26, weight: .medium))
                                .foregroundStyle(accentColor.opacity(0.85))
                        }
                    } else if photos.count == 1, let first = photos.first {
                        PhotoGridCell(photo: first, store: store)
                    } else {
                        VStack(spacing: 1.5) {
                            HStack(spacing: 1.5) {
                                mosaicSlot(at: 0)
                                mosaicSlot(at: 1)
                            }
                            HStack(spacing: 1.5) {
                                mosaicSlot(at: 2)
                                mosaicSlot(at: 3)
                            }
                        }
                    }
                }
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 0.5)
                )

                if showPlusBadge {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(Color.accentColor, in: Circle())
                        .padding(5)
                }
            }

            VStack(spacing: 1) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(width: 88)
        }
    }

    @ViewBuilder
    private func mosaicSlot(at index: Int) -> some View {
        if photos.indices.contains(index) {
            PhotoGridCell(photo: photos[index], store: store)
        } else {
            Color(.tertiarySystemFill)
        }
    }
}

private struct PhotoPeopleCategoryCard: View {
    let synologyPersons: [SynologyPersonItem]
    let totalSynologyCount: Int
    let clusters: [PhotoFaceCluster]
    let totalClusterCount: Int
    let hasPlus: Bool
    @ObservedObject var store: PhotoAlbumStore

    private var usesServerPeople: Bool { !synologyPersons.isEmpty }
    private var totalCount: Int { usesServerPeople ? totalSynologyCount : totalClusterCount }

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if usesServerPeople {
                        if synologyPersons.count == 1, let first = synologyPersons.first {
                            SynologyPersonAvatarView(person: first, store: store, size: 88, isCircle: false)
                        } else {
                            VStack(spacing: 1.5) {
                                HStack(spacing: 1.5) {
                                    synologyFaceSlot(at: 0)
                                    synologyFaceSlot(at: 1)
                                }
                                HStack(spacing: 1.5) {
                                    synologyFaceSlot(at: 2)
                                    synologyFaceSlot(at: 3)
                                }
                            }
                        }
                    } else if clusters.isEmpty {
                        ZStack {
                            Color(.secondarySystemGroupedBackground)
                            Image(systemName: "person.2.crop.square.stack.fill")
                                .font(.system(size: 26, weight: .medium))
                                .foregroundStyle(.orange.opacity(0.85))
                        }
                    } else if clusters.count == 1, let first = clusters.first {
                        PhotoFaceAvatarView(cluster: first, store: store, size: 88, isCircle: false)
                    } else {
                        VStack(spacing: 1.5) {
                            HStack(spacing: 1.5) {
                                faceSlot(at: 0)
                                faceSlot(at: 1)
                            }
                            HStack(spacing: 1.5) {
                                faceSlot(at: 2)
                                faceSlot(at: 3)
                            }
                        }
                    }
                }
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 0.5)
                )

                if !usesServerPeople && !hasPlus {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(Color.accentColor, in: Circle())
                        .padding(5)
                }
            }

            VStack(spacing: 1) {
                Text("人物")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                if totalCount > 0 {
                    Text("\(totalCount) 位")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 88)
        }
    }

    @ViewBuilder
    private func synologyFaceSlot(at index: Int) -> some View {
        if synologyPersons.indices.contains(index) {
            SynologyPersonAvatarView(person: synologyPersons[index], store: store, size: 43, isCircle: false)
        } else {
            Color(.tertiarySystemFill)
        }
    }

    @ViewBuilder
    private func faceSlot(at index: Int) -> some View {
        if clusters.indices.contains(index) {
            PhotoFaceAvatarView(cluster: clusters[index], store: store, size: 43, isCircle: false)
        } else {
            Color(.tertiarySystemFill)
        }
    }
}

// MARK: - Synology Server Person Avatar View

private struct SynologyPersonAvatarView: View {
    let person: SynologyPersonItem
    @ObservedObject var store: PhotoAlbumStore
    let size: CGFloat
    var isCircle: Bool = true

    @EnvironmentObject private var connection: NASConnectionStore
    @State private var avatar: UIImage?

    var body: some View {
        Group {
            if let avatar {
                Image(uiImage: avatar)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color(.tertiarySystemFill)
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.42))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(isCircle ? AnyShape(Circle()) : AnyShape(Rectangle()))
        .task(id: person.id) {
            avatar = await store.loadSynologyPersonAvatar(for: person, connection: connection)
        }
    }
}

// MARK: - Cropped Face Avatar View

private struct PhotoFaceAvatarView: View {
    let cluster: PhotoFaceCluster
    @ObservedObject var store: PhotoAlbumStore
    let size: CGFloat
    var isCircle: Bool = true

    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore
    @State private var avatar: UIImage?

    var body: some View {
        Group {
            if let avatar {
                Image(uiImage: avatar)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color(.tertiarySystemFill)
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.42))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(isCircle ? AnyShape(Circle()) : AnyShape(Rectangle()))
        .task(id: "\(cluster.id)::\(store.selectedSource?.id ?? "")::\(store.allLoadedPhotos.count)") {
            avatar = await store.loadFaceAvatar(for: cluster, dataStore: dataStore, connection: connection)
        }
    }
}

// MARK: - Year Hero Card (Full-Width Cover without Square Aspect Constraint)

private struct PhotoYearCoverImage: View {
    let photo: PhotoAssetItem
    @ObservedObject var store: PhotoAlbumStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(.secondarySystemGroupedBackground)
                if let resolved = image ?? store.cachedThumbnail(for: photo.id) {
                    Image(uiImage: resolved)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            }
        }
        .task(id: photo.id) {
            image = await store.loadThumbnail(
                for: photo,
                dataStore: dataStore,
                connection: connection,
                maxPixelSize: 960
            )
        }
    }
}

private struct PhotoYearHeroCard: View {
    let section: PhotoTimelineSection
    @ObservedObject var store: PhotoAlbumStore

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let cover = section.items.first {
                PhotoYearCoverImage(photo: cover, store: store)
                    .frame(maxWidth: .infinity, minHeight: 190, maxHeight: 190)
            } else {
                Color(.secondarySystemGroupedBackground)
                    .frame(maxWidth: .infinity, minHeight: 190, maxHeight: 190)
            }

            LinearGradient(
                colors: [.clear, .black.opacity(0.68)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(section.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                HStack(spacing: 6) {
                    Text("\(section.items.count) 张照片")
                    if let loc = section.locationSummary {
                        Text("· \(loc)")
                            .lineLimit(1)
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
    }
}

// MARK: - Visual Folder Card

private struct PhotoVisualFolderCard: View {
    let folder: PhotoFolderItem

    private var folderSymbol: String {
        let lower = folder.name.lowercased()
        if lower.contains("backup") { return "arrow.down.doc.fill" }
        if lower.contains("request") { return "tray.and.arrow.down.fill" }
        if lower.contains("library") || lower.contains("photo") { return "photo.stack.fill" }
        return "folder.fill"
    }

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                Image(systemName: folderSymbol)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(Color.accentColor.opacity(0.82))
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
            )

            Text(folder.name)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

// MARK: - People & Intelligence Hub Sheet

private struct PhotoIntelligenceHubSheet: View {
    @ObservedObject var store: PhotoAlbumStore
    let hasPlus: Bool
    @ObservedObject var cloudSyncStore: CloudSyncStore
    let onSelectSynologyPerson: (SynologyPersonItem) -> Void
    let onRenameSynologyPerson: (SynologyPersonItem) -> Void
    let onSelectCluster: (PhotoFaceCluster) -> Void
    let onSelectKeyword: (String) -> Void
    let onRenameCluster: (PhotoFaceCluster) -> Void
    let onMergeCluster: (PhotoFaceCluster) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var connection: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var entitlementStore: EntitlementStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if store.usesSynologyServerPeople {
                        synologyPeopleGridSection
                    }

                    if !hasPlus {
                        plusGateCard
                    } else {
                        indexingStatusCard
                        if !store.usesSynologyServerPeople {
                            localVisionPeopleGridSection
                        }
                        if !store.topSceneLabels.isEmpty {
                            sceneTagsSection
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("人物与智能索引")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private var synologyPeopleGridSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("人物（\(store.synologyPersons.count)）")
                    .font(.headline)
                Spacer()
                Label("Synology Photos 服务端识别", systemImage: "server.rack")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 14)], spacing: 16) {
                ForEach(store.synologyPersons) { person in
                    VStack(spacing: 8) {
                        Button {
                            onSelectSynologyPerson(person)
                        } label: {
                            VStack(spacing: 6) {
                                SynologyPersonAvatarView(person: person, store: store, size: 84, isCircle: true)
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                                Text(store.displayName(for: person))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text("\(person.itemCount) 张")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)

                        Button("命名") {
                            onRenameSynologyPerson(person)
                        }
                        .font(.caption2.weight(.medium))
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            }
        }
    }

    private var plusGateCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nastart Plus 智能相册")
                        .font(.headline)
                    Text("基础时间轴、文件夹与大图预览永久免费")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Label("端侧 Apple Vision 人脸检测聚类、人物命名与合并", systemImage: "person.2.crop.square.stack")
                Label("端侧 OCR 中英文文字识别与场景关键字搜索", systemImage: "text.viewfinder")
                Label("人物命名与索引通过 iCloud 私有数据库跨设备同步", systemImage: "icloud.and.arrow.up")
            }
            .font(.subheadline)

            Text("可在「我的 → Nastart Plus」中开通或恢复权益。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var indexingStatusCard: some View {
        let totalCount = store.allLoadedPhotos.count
        let indexedCount = store.indexedPhotoCount
        let remainingCount = store.unindexedPhotoCount

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("端侧 Vision 智能索引")
                        .font(.headline)
                    Spacer()
                    if store.usesSynologyServerPeople {
                        Text("OCR + 场景")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                    }
                }
                Text("已索引 \(indexedCount) / 共 \(totalCount) 张\(remainingCount > 0 ? " · 剩余 \(remainingCount) 张" : " · 已全部完成")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if store.isIndexing, store.indexProgressTotal > 0 {
                ProgressView(
                    value: Double(store.indexProgressCompleted),
                    total: Double(store.indexProgressTotal)
                )
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("正在端侧分析：\(store.indexProgressCompleted) / \(store.indexProgressTotal)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let notice = store.indexingThermalNotice {
                            Text(notice)
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                    Spacer()
                    Button("暂停") {
                        store.cancelVisionIndexing()
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        store.startVisionIndexing(
                            dataStore: dataStore,
                            connection: connection,
                            entitlementStore: entitlementStore,
                            maxPhotosToIndex: 200
                        )
                    } label: {
                        Text("索引 200 张")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(remainingCount == 0 || store.selectedSource == nil)

                    Button {
                        store.startVisionIndexing(
                            dataStore: dataStore,
                            connection: connection,
                            entitlementStore: entitlementStore,
                            maxPhotosToIndex: nil
                        )
                    } label: {
                        Text("索引全部")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(remainingCount == 0 || store.selectedSource == nil)
                }
            }

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("iCloud 索引同步")
                        .font(.subheadline.weight(.medium))
                    if let syncedAt = store.lastIndexSyncAt ?? cloudSyncStore.lastSuccessfulSyncAt(for: .photoIndex) {
                        Text("上次同步：\(syncedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("同步人脸命名、合并关系、OCR 与场景关键字")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let err = store.indexSyncError {
                        Text(err)
                            .font(.caption2)
                            .foregroundStyle(.red)
                    }
                }
                Spacer()
                Button {
                    Task {
                        await store.syncIndexWithCloud(
                            cloudSyncStore: cloudSyncStore,
                            entitlementStore: entitlementStore
                        )
                    }
                } label: {
                    if store.isSyncingIndex {
                        ProgressView()
                    } else {
                        Label("同步", systemImage: "icloud.and.arrow.up")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(store.isSyncingIndex)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var localVisionPeopleGridSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("人物（\(store.activeClusters.count)）")
                    .font(.headline)
                Spacer()
                Text("端侧 Vision 聚类")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if store.activeClusters.isEmpty {
                PhotoEmptyStateView(
                    title: "暂无已识别人物",
                    systemImage: "person.crop.circle.badge.questionmark",
                    description: "点击上方「索引 200 张」或「索引全部」，端侧 Vision 会自动检测人脸并完成聚类。"
                )
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 14)], spacing: 16) {
                    ForEach(store.activeClusters) { cluster in
                        VStack(spacing: 8) {
                            Button {
                                onSelectCluster(cluster)
                            } label: {
                                VStack(spacing: 6) {
                                    PhotoFaceAvatarView(cluster: cluster, store: store, size: 84, isCircle: true)
                                        .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                                    Text(store.displayName(for: cluster))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(store.clusterPhotoCount(for: cluster)) 张")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)

                            HStack(spacing: 6) {
                                Button("命名") {
                                    onRenameCluster(cluster)
                                }
                                .font(.caption2.weight(.medium))
                                .buttonStyle(.bordered)
                                .controlSize(.mini)

                                if store.activeClusters.count > 1 {
                                    Button("合并") {
                                        onMergeCluster(cluster)
                                    }
                                    .font(.caption2.weight(.medium))
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var sceneTagsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("热门场景关键字")
                .font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                ForEach(store.topSceneLabels, id: \.label) { item in
                    Button {
                        onSelectKeyword(item.label)
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.label).lineLimit(1)
                            Text("\(item.count)").foregroundStyle(.secondary)
                        }
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Locations Sheet

private struct PhotoLocationsSheet: View {
    @ObservedObject var store: PhotoAlbumStore
    let onSelectLocation: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if store.locationGroups.isEmpty {
                    PhotoEmptyStateView(
                        title: "暂无地点信息",
                        systemImage: "map",
                        description: "带有 Synology Photos 地理定位信息的照片会自动按地区归类。"
                    )
                } else {
                    List(store.locationGroups) { group in
                        Button {
                            onSelectLocation(group.title)
                        } label: {
                            HStack(spacing: 12) {
                                if let cover = group.photos.first {
                                    PhotoGridCell(photo: cover, store: store)
                                        .frame(width: 56, height: 56)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(group.title)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text("\(group.photos.count) 张照片")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("位置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Scenes & OCR Sheet

private struct PhotoScenesSheet: View {
    @ObservedObject var store: PhotoAlbumStore
    let hasPlus: Bool
    let onSelectKeyword: (String) -> Void
    let onOpenIntelligence: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !hasPlus {
                        PhotoEmptyStateView(
                            title: "Nastart Plus 专属能力",
                            systemImage: "sparkles",
                            description: "开通 Nastart Plus 可自动提取照片场景标签与中英文 OCR 文字，支持一键检索。"
                        )
                    } else if store.topSceneLabels.isEmpty {
                        VStack(spacing: 14) {
                            PhotoEmptyStateView(
                                title: "尚未生成场景标签",
                                systemImage: "text.viewfinder",
                                description: "运行一次端侧 Vision 索引后，自动识别的物体、场景与文字关键字将展示在这里。"
                            )
                            Button("前往开启端侧索引") {
                                onOpenIntelligence()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 10)], spacing: 10) {
                            ForEach(store.topSceneLabels, id: \.label) { item in
                                Button {
                                    onSelectKeyword(item.label)
                                } label: {
                                    HStack {
                                        Text(item.label)
                                            .font(.subheadline.weight(.medium))
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(item.count)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("标签与文字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

// MARK: - iOS 16+ Empty State

private struct PhotoEmptyStateView: View {
    let title: String
    let systemImage: String
    let description: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
            Text(description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 32)
    }
}

// MARK: - Thumbnail Grid Cell

private struct PhotoGridCell: View {
    let photo: PhotoAssetItem
    @ObservedObject var store: PhotoAlbumStore
    var isSelecting: Bool = false
    var isSelected: Bool = false

    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore
    @State private var thumbnail: UIImage?

    var body: some View {
        Color(.tertiarySystemFill)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = thumbnail ?? store.cachedThumbnail(for: photo.id) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .font(.caption)
                        .foregroundStyle(.secondary.opacity(0.6))
                }
            }
            .overlay {
                if isSelecting && isSelected {
                    Color.black.opacity(0.18)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if isSelecting {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.white)
                        .background(
                            Circle()
                                .fill(isSelected ? Color.white : Color.black.opacity(0.32))
                                .padding(2)
                        )
                        .padding(6)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: photo.id) {
                if thumbnail == nil {
                    thumbnail = await store.loadThumbnail(for: photo, dataStore: dataStore, connection: connection)
                }
            }
    }
}

// MARK: - Full-Screen Immersive Apple Photos-Style Preview

private struct PhotoFullScreenPreviewSheet: View {
    let photos: [PhotoAssetItem]
    let initialIndex: Int
    @ObservedObject var store: PhotoAlbumStore
    let hasPlus: Bool

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var connection: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore

    @State private var currentIndex: Int = 0
    @State private var showChrome = true
    @State private var showInfoSheet = false
    @State private var isPreparingShare = false
    @State private var isSavingPhoto = false
    @State private var isPlayingSlideshow = false
    @State private var slideshowTask: Task<Void, Never>?
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var verticalDismissOffset: CGFloat = 0

    private var currentPhoto: PhotoAssetItem? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex]
    }

    private var backdropOpacity: Double {
        let progress = min(1.0, abs(verticalDismissOffset) / 260.0)
        return max(0.25, 1.0 - progress * 0.75)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(backdropOpacity).ignoresSafeArea()

            if !photos.isEmpty {
                TabView(selection: $currentIndex) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                        PhotoZoomablePage(
                            photo: photo,
                            store: store,
                            onSingleTap: {
                                if isPlayingSlideshow {
                                    stopSlideshow()
                                }
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    showChrome.toggle()
                                }
                            },
                            onVerticalDragChanged: { offsetY in
                                verticalDismissOffset = offsetY
                            },
                            onVerticalDragEnded: { offsetY in
                                if offsetY > 110 {
                                    stopSlideshow()
                                    dismiss()
                                } else {
                                    withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                        verticalDismissOffset = 0
                                    }
                                }
                            }
                        )
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .offset(y: verticalDismissOffset)
                .ignoresSafeArea()
            }

            if showChrome && abs(verticalDismissOffset) < 24 {
                VStack(spacing: 0) {
                    // Top Frosted Chrome
                    HStack(spacing: 12) {
                        Button {
                            stopSlideshow()
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .accessibilityIdentifier("photos.preview.close")

                        VStack(alignment: .leading, spacing: 2) {
                            Text(currentPhoto?.effectiveDate.formatted(date: .abbreviated, time: .shortened) ?? "")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            if let loc = currentPhoto?.locationText, !loc.isEmpty {
                                Text(loc)
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.8))
                                    .lineLimit(1)
                            } else if let name = currentPhoto?.name {
                                Text(name)
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.8))
                                    .lineLimit(1)
                            }
                        }

                        Spacer()

                        if !photos.isEmpty {
                            Text("\(currentIndex + 1) / \(photos.count)")
                                .font(.caption.monospacedDigit().weight(.medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    Spacer()

                    // Bottom Filmstrip Scrubber (Apple Photos style)
                    if photos.count > 1 {
                        PhotoFilmstripScrubber(
                            photos: photos,
                            currentIndex: $currentIndex,
                            store: store
                        )
                        .padding(.bottom, 10)
                    }

                    // Bottom Frosted Action Bar: 分享 · 保存 · 幻灯片 · 详情
                    HStack(spacing: 26) {
                        Button {
                            shareCurrentPhoto()
                        } label: {
                            VStack(spacing: 4) {
                                if isPreparingShare {
                                    ProgressView()
                                        .tint(.white)
                                        .frame(width: 22, height: 22)
                                } else {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.title3)
                                }
                                Text("分享")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.white)
                            .frame(minWidth: 44)
                        }
                        .disabled(currentPhoto == nil || isPreparingShare)
                        .accessibilityIdentifier("photos.preview.share")

                        Button {
                            saveCurrentPhoto()
                        } label: {
                            VStack(spacing: 4) {
                                if isSavingPhoto {
                                    ProgressView()
                                        .tint(.white)
                                        .frame(width: 22, height: 22)
                                } else {
                                    Image(systemName: "square.and.arrow.down")
                                        .font(.title3)
                                }
                                Text("保存")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.white)
                            .frame(minWidth: 44)
                        }
                        .disabled(currentPhoto == nil || isSavingPhoto)
                        .accessibilityIdentifier("photos.preview.save")

                        if photos.count > 1 {
                            Button {
                                toggleSlideshow()
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: isPlayingSlideshow ? "pause.fill" : "play.fill")
                                        .font(.title3)
                                    Text(isPlayingSlideshow ? "暂停" : "幻灯片")
                                        .font(.caption2)
                                }
                                .foregroundStyle(.white)
                                .frame(minWidth: 44)
                            }
                            .accessibilityIdentifier("photos.preview.slideshow")
                        }

                        Button {
                            stopSlideshow()
                            showInfoSheet = true
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "info.circle")
                                    .font(.title3)
                                Text("详情")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.white)
                            .frame(minWidth: 44)
                        }
                        .disabled(currentPhoto == nil)
                        .accessibilityIdentifier("photos.preview.info")
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 16)
                }
                .environment(\.colorScheme, .dark)
                .transition(.opacity)
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .environment(\.colorScheme, .dark)
                    .padding(.top, 64)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .statusBarHidden(!showChrome)
        .sheet(isPresented: $showInfoSheet) {
            if let photo = currentPhoto {
                PhotoDetailInfoSheet(photo: photo, store: store, hasPlus: hasPlus)
                    .environmentObject(dataStore)
                    .environmentObject(connection)
                    .presentationDetents([.medium, .large])
            }
        }
        .onAppear {
            currentIndex = min(max(0, initialIndex), max(0, photos.count - 1))
        }
        .onDisappear {
            stopSlideshow()
            toastTask?.cancel()
        }
    }

    private func shareCurrentPhoto() {
        guard let photo = currentPhoto, !isPreparingShare else { return }
        stopSlideshow()
        isPreparingShare = true
        Task {
            defer { isPreparingShare = false }
            let urls = await store.exportShareFiles(for: [photo], connection: connection)
            if !urls.isEmpty {
                PhotoNativeSharePresenter.present(items: urls)
            } else if let img = await store.loadPreviewImage(for: photo, connection: connection) {
                PhotoNativeSharePresenter.present(items: [img])
            } else {
                showPreviewToast("照片加载失败，无法分享")
            }
        }
    }

    private func saveCurrentPhoto() {
        guard let photo = currentPhoto, !isSavingPhoto else { return }
        stopSlideshow()
        isSavingPhoto = true
        Task {
            defer { isSavingPhoto = false }
            do {
                try await store.savePhotoToSystemLibrary(photo, connection: connection)
                showPreviewToast("已保存到系统相册")
            } catch {
                showPreviewToast(error.localizedDescription)
            }
        }
    }

    private func toggleSlideshow() {
        if isPlayingSlideshow {
            stopSlideshow()
        } else {
            isPlayingSlideshow = true
            withAnimation(.easeInOut(duration: 0.25)) {
                showChrome = false
            }
            slideshowTask = Task { @MainActor in
                while !Task.isCancelled && isPlayingSlideshow {
                    try? await Task.sleep(nanoseconds: 3_500_000_000)
                    guard !Task.isCancelled, isPlayingSlideshow, !photos.isEmpty else { break }
                    withAnimation(.easeInOut(duration: 0.35)) {
                        currentIndex = (currentIndex + 1) % photos.count
                    }
                }
            }
        }
    }

    private func stopSlideshow() {
        isPlayingSlideshow = false
        slideshowTask?.cancel()
        slideshowTask = nil
    }

    private func showPreviewToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) {
            toastMessage = message
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                toastMessage = nil
            }
        }
    }
}

// MARK: - Bottom Horizontal Filmstrip Scrubber

private struct PhotoFilmstripScrubber: View {
    let photos: [PhotoAssetItem]
    @Binding var currentIndex: Int
    @ObservedObject var store: PhotoAlbumStore

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 4) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                        let isCurrent = index == currentIndex
                        PhotoGridCell(photo: photo, store: store)
                            .frame(width: isCurrent ? 44 : 32, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .stroke(isCurrent ? Color.white : Color.clear, lineWidth: 2)
                            )
                            .padding(.horizontal, isCurrent ? 4 : 0)
                            .id(index)
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    currentIndex = index
                                }
                            }
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(height: 50)
            .onAppear {
                proxy.scrollTo(currentIndex, anchor: .center)
            }
            .onChange(of: currentIndex) { newIndex in
                withAnimation(.easeInOut(duration: 0.18)) {
                    proxy.scrollTo(newIndex, anchor: .center)
                }
            }
        }
    }
}

// MARK: - Zoomable, Pannable & Swipe-Down-Dismissable Photo Page

private struct PhotoZoomablePage: View {
    let photo: PhotoAssetItem
    @ObservedObject var store: PhotoAlbumStore
    let onSingleTap: () -> Void
    let onVerticalDragChanged: (CGFloat) -> Void
    let onVerticalDragEnded: (CGFloat) -> Void
    @EnvironmentObject private var connection: NASConnectionStore

    @State private var image: UIImage?
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(scale)
                        .offset(offset)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    scale = min(max(1.0, lastScale * value), 5.0)
                                }
                                .onEnded { _ in
                                    if scale <= 1.05 {
                                        withAnimation(.spring(response: 0.25)) {
                                            scale = 1.0
                                            lastScale = 1.0
                                            offset = .zero
                                            lastOffset = .zero
                                        }
                                    } else {
                                        lastScale = scale
                                    }
                                }
                        )
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 12)
                                .onChanged { value in
                                    if scale > 1.05 {
                                        let maxX = geo.size.width * (scale - 1.0) * 0.5
                                        let maxY = geo.size.height * (scale - 1.0) * 0.5
                                        let nextX = min(max(-maxX, lastOffset.width + value.translation.width), maxX)
                                        let nextY = min(max(-maxY, lastOffset.height + value.translation.height), maxY)
                                        offset = CGSize(width: nextX, height: nextY)
                                    } else if abs(value.translation.height) > abs(value.translation.width),
                                              value.translation.height > 0 {
                                        onVerticalDragChanged(value.translation.height)
                                    }
                                }
                                .onEnded { value in
                                    if scale > 1.05 {
                                        lastOffset = offset
                                    } else if value.translation.height > 0 && abs(value.translation.height) > abs(value.translation.width) {
                                        onVerticalDragEnded(value.translation.height)
                                    } else {
                                        onVerticalDragEnded(0)
                                    }
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation(.spring(response: 0.25)) {
                                if scale > 1.05 {
                                    scale = 1.0
                                    lastScale = 1.0
                                    offset = .zero
                                    lastOffset = .zero
                                } else {
                                    scale = 2.5
                                    lastScale = 2.5
                                }
                            }
                        }
                        .onTapGesture(count: 1) {
                            onSingleTap()
                        }
                } else {
                    ProgressView()
                        .tint(.white)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: photo.id) {
            image = await store.loadPreviewImage(for: photo, connection: connection)
        }
    }
}

private struct PhotoDetailInfoSheet: View {
    let photo: PhotoAssetItem
    @ObservedObject var store: PhotoAlbumStore
    let hasPlus: Bool

    var body: some View {
        NavigationStack {
            List {
                Section("基础信息") {
                    LabeledContent("文件名", value: photo.name)
                    LabeledContent("来源", value: photo.sourceKind.displayLabel)
                    if let loc = photo.locationText, !loc.isEmpty {
                        LabeledContent("地点", value: loc)
                    }
                    LabeledContent("路径", value: photo.path)
                    LabeledContent("大小", value: ByteCountFormatter.string(fromByteCount: photo.size, countStyle: .file))
                    LabeledContent("拍摄时间", value: photo.effectiveDate.formatted(date: .abbreviated, time: .shortened))
                }

                if hasPlus, let record = store.intelligenceRecord(for: photo.id) {
                    let people = store.clusters(for: photo.id)
                    if !people.isEmpty {
                        Section("识别人物") {
                            ForEach(people) { cluster in
                                HStack(spacing: 10) {
                                    PhotoFaceAvatarView(cluster: cluster, store: store, size: 34, isCircle: true)
                                    Text(store.displayName(for: cluster))
                                }
                            }
                        }
                    }
                    let displayLabels = store.displaySceneLabels(for: photo.id)
                    if !displayLabels.isEmpty {
                        Section("场景与物体关键字") {
                            Text(displayLabels.joined(separator: " · "))
                                .font(.subheadline)
                        }
                    }
                    if !record.ocrText.isEmpty {
                        Section("OCR 识别文字") {
                            Text(record.ocrText)
                                .font(.subheadline)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .navigationTitle("照片详情")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Cluster Rename & Merge Sheets

private struct PhotoClusterRenameSheet: View {
    let currentName: String
    @Binding var draft: String
    let onSave: (String?) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("人物名称") {
                    TextField("输入姓名或称呼（留空清除）", text: $draft)
                }
            }
            .navigationTitle("命名人物")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(draft)
                    }
                }
            }
        }
    }
}

private struct PhotoClusterMergeSheet: View {
    let sourceCluster: PhotoFaceCluster
    let candidates: [PhotoFaceCluster]
    @ObservedObject var store: PhotoAlbumStore
    let onMerge: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("将「\(store.displayName(for: sourceCluster))」合并至：") {
                    ForEach(candidates) { candidate in
                        Button {
                            onMerge(candidate.id)
                        } label: {
                            HStack {
                                Label(store.displayName(for: candidate), systemImage: "person.crop.circle")
                                Spacer()
                                Text("\(candidate.photoCount) 张")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("合并人物聚类")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: onCancel)
                }
            }
        }
    }
}
