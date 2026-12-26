import Foundation
import CoreGraphics
import Photos
import UIKit

struct PhotoLocationGroup: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let photos: [PhotoAssetItem]
}

struct PhotoFolderCrumb: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let path: String
    let synologyFolderID: Int?
}

enum PhotoLibrarySaveError: LocalizedError {
    case permissionDenied
    case noPhotoData
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "未获得系统相册写入权限，请在「系统设置 → Nastart → 照片」中允许添加照片。"
        case .noPhotoData:
            return "无法从 NAS 读取照片数据，请检查连接后重试。"
        case .saveFailed(let detail):
            return "保存到系统相册失败：\(detail)"
        }
    }
}

@MainActor
final class PhotoAlbumStore: ObservableObject {
    @Published var sources: [PhotoSourceDescriptor] = []
    @Published var selectedSource: PhotoSourceDescriptor?
    @Published var currentFolderPath: String = "/"
    @Published var currentSynologyFolderID: Int?
    @Published var folderStack: [PhotoFolderCrumb] = []
    @Published var folders: [PhotoFolderItem] = []
    @Published var folderPhotos: [PhotoAssetItem] = []
    @Published var timelinePhotos: [PhotoAssetItem] = []
    @Published var isLoadingFolder = false
    @Published var isLoadingTimeline = false
    @Published var errorMessage: String?

    @Published var searchQuery: String = ""
    @Published var selectedClusterID: String?
    @Published var selectedLocationFilter: String?
    @Published var selectedYearFilter: Int?
    @Published var showRecentOnly = false

    // Synology Photos Server-Side People
    @Published private(set) var synologyPersons: [SynologyPersonItem] = []
    @Published private(set) var isLoadingSynologyPersons = false
    @Published var selectedSynologyPerson: SynologyPersonItem?
    @Published private(set) var selectedSynologyPersonPhotos: [PhotoAssetItem] = []
    @Published private(set) var isLoadingSynologyPersonPhotos = false

    @Published private(set) var indexPayload: PhotoIndexSyncPayload = .empty
    @Published private(set) var isIndexing = false
    @Published private(set) var indexProgressCompleted = 0
    @Published private(set) var indexProgressTotal = 0
    @Published private(set) var indexingThermalNotice: String?
    @Published private(set) var isSyncingIndex = false
    @Published private(set) var lastIndexSyncAt: Date?
    @Published private(set) var indexSyncError: String?

    private let storageURL: URL
    private var recordByStableKey: [String: PhotoIntelligenceRecord] = [:]
    private let thumbnailCache = NSCache<NSString, UIImage>()
    private let previewCache = NSCache<NSString, UIImage>()
    private let faceAvatarCache = NSCache<NSString, UIImage>()
    private let synologyPersonAvatarCache = NSCache<NSString, UIImage>()
    private var indexingTask: Task<Void, Never>?

    init(storageURL: URL? = nil) {
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Nastart", isDirectory: true)
                .appendingPathComponent("Photos", isDirectory: true)
            self.storageURL = root.appendingPathComponent("photo-index-v1.json")
        }
        thumbnailCache.countLimit = 450
        previewCache.countLimit = 28
        faceAvatarCache.countLimit = 120
        synologyPersonAvatarCache.countLimit = 160
        loadIndexFromDisk()
    }

    private var activeSourceID: String? {
        selectedSource?.id
    }

    var usesSynologyServerPeople: Bool {
        guard let source = selectedSource else { return false }
        return source.usesSynologyPhotosAPI && !synologyPersons.isEmpty
    }

    var activeClusters: [PhotoFaceCluster] {
        guard let sourceID = activeSourceID else {
            return indexPayload.activeClusters
        }
        return indexPayload.activeClusters
            .filter { cluster in
                cluster.photoIDs.contains { PhotoAssetItem.sourceID(fromPhotoID: $0) == sourceID }
            }
            .sorted { lhs, rhs in
                let lc = clusterPhotoCount(for: lhs)
                let rc = clusterPhotoCount(for: rhs)
                if lc != rc { return lc > rc }
                return (lhs.trimmedName ?? lhs.id) < (rhs.trimmedName ?? rhs.id)
            }
    }

    func clusterPhotoCount(for cluster: PhotoFaceCluster) -> Int {
        guard let sourceID = activeSourceID else { return cluster.photoCount }
        return Set(cluster.photoIDs.filter { PhotoAssetItem.sourceID(fromPhotoID: $0) == sourceID }).count
    }

    func existingRecord(for photo: PhotoAssetItem) -> PhotoIntelligenceRecord? {
        if let direct = indexPayload.records[photo.id] {
            return direct
        }
        return recordByStableKey[PhotoAssetItem.stableRecordKey(fromPhotoID: photo.id)]
    }

    var indexedPhotoCount: Int {
        let loaded = allLoadedPhotos
        if !loaded.isEmpty {
            return loaded.reduce(0) { count, photo in
                guard let existing = existingRecord(for: photo) else { return count }
                return photo.modifiedAt > existing.contentModifiedAt ? count : count + 1
            }
        }
        guard let sourceID = activeSourceID else { return indexPayload.records.count }
        return indexPayload.records.keys.filter { PhotoAssetItem.sourceID(fromPhotoID: $0) == sourceID }.count
    }

    var unindexedPhotoCount: Int {
        allLoadedPhotos.reduce(0) { count, photo in
            guard let existing = existingRecord(for: photo) else { return count + 1 }
            return photo.modifiedAt > existing.contentModifiedAt ? count + 1 : count
        }
    }

    var allLoadedPhotos: [PhotoAssetItem] {
        timelinePhotos.isEmpty ? folderPhotos : timelinePhotos
    }

    var recentPhotos: [PhotoAssetItem] {
        Array(allLoadedPhotos.sorted { $0.effectiveDate > $1.effectiveDate }.prefix(60))
    }

    var locationGroups: [PhotoLocationGroup] {
        var map: [String: [PhotoAssetItem]] = [:]
        for photo in allLoadedPhotos {
            guard let loc = photo.locationText?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !loc.isEmpty else { continue }
            map[loc, default: []].append(photo)
        }
        return map.map { key, items in
            PhotoLocationGroup(
                id: key,
                title: key,
                photos: items.sorted { $0.effectiveDate > $1.effectiveDate }
            )
        }
        .sorted {
            if $0.photos.count != $1.photos.count {
                return $0.photos.count > $1.photos.count
            }
            return $0.title < $1.title
        }
    }

    func displaySceneLabels(for photoID: String, isChinese: Bool = PhotoVisionIndexer.isChineseDisplayLanguage()) -> [String] {
        guard let record = intelligenceRecord(for: photoID) else { return [] }
        return PhotoVisionIndexer.localizedDisplayLabels(from: record.sceneLabels, isChinese: isChinese)
    }

    var topSceneLabels: [(label: String, count: Int)] {
        topSceneLabels(isChinese: PhotoVisionIndexer.isChineseDisplayLanguage())
    }

    func topSceneLabels(isChinese: Bool) -> [(label: String, count: Int)] {
        let scopedRecords: [PhotoIntelligenceRecord]
        if let sourceID = activeSourceID {
            scopedRecords = indexPayload.records.values.filter {
                PhotoAssetItem.sourceID(fromPhotoID: $0.photoID) == sourceID
            }
        } else {
            scopedRecords = Array(indexPayload.records.values)
        }
        var counts: [String: Int] = [:]
        for record in scopedRecords {
            let localized = PhotoVisionIndexer.localizedDisplayLabels(from: record.sceneLabels, isChinese: isChinese)
            for label in localized {
                counts[label, default: 0] += 1
            }
        }
        return counts
            .sorted {
                if $0.value != $1.value { return $0.value > $1.value }
                return $0.key < $1.key
            }
            .prefix(24)
            .map { (label: $0.key, count: $0.value) }
    }

    var hasActiveFilter: Bool {
        selectedClusterID != nil
            || selectedSynologyPerson != nil
            || selectedLocationFilter != nil
            || selectedYearFilter != nil
            || showRecentOnly
            || !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var folderBreadcrumbs: [PhotoFolderCrumb] {
        if !folderStack.isEmpty {
            return folderStack
        }
        let rootTitle = selectedSource?.title ?? "根目录"
        let rootPath = selectedSource?.rootPath ?? "/"
        return [PhotoFolderCrumb(id: "root", title: rootTitle, path: rootPath, synologyFolderID: nil)]
    }

    func clearAllFilters() {
        selectedClusterID = nil
        selectedSynologyPerson = nil
        selectedSynologyPersonPhotos = []
        selectedLocationFilter = nil
        selectedYearFilter = nil
        showRecentOnly = false
        searchQuery = ""
    }

    func refreshSources(dataStore: AppDataStore, connection: NASConnectionStore) async {
        let discovered = await PhotoSourceAdapter.availableSources(dataStore: dataStore, connection: connection)
        sources = discovered
        if let current = selectedSource,
           let updated = discovered.first(where: { $0.id == current.id }) {
            selectedSource = updated
            if timelinePhotos.isEmpty && !isLoadingTimeline {
                async let timelineTask: Void = refreshTimeline(dataStore: dataStore, connection: connection)
                async let personsTask: Void = refreshSynologyPersons(connection: connection)
                _ = await (timelineTask, personsTask)
            } else if synologyPersons.isEmpty && updated.usesSynologyPhotosAPI {
                await refreshSynologyPersons(connection: connection)
            }
            return
        }
        selectedSource = discovered.first
        resetFolderNavigation()
        synologyPersons = []
        selectedSynologyPerson = nil
        selectedSynologyPersonPhotos = []
        if selectedSource != nil {
            async let folderTask: Void = loadCurrentFolder(dataStore: dataStore, connection: connection)
            async let timelineTask: Void = refreshTimeline(dataStore: dataStore, connection: connection)
            async let personsTask: Void = refreshSynologyPersons(connection: connection)
            _ = await (folderTask, timelineTask, personsTask)
        } else {
            folders = []
            folderPhotos = []
            timelinePhotos = []
        }
    }

    func selectSource(_ source: PhotoSourceDescriptor, dataStore: AppDataStore, connection: NASConnectionStore) async {
        guard selectedSource?.id != source.id else { return }
        selectedSource = source
        clearAllFilters()
        resetFolderNavigation()
        synologyPersons = []
        errorMessage = nil
        async let folderTask: Void = loadCurrentFolder(dataStore: dataStore, connection: connection)
        async let timelineTask: Void = refreshTimeline(dataStore: dataStore, connection: connection)
        async let personsTask: Void = refreshSynologyPersons(connection: connection)
        _ = await (folderTask, timelineTask, personsTask)
    }

    func refreshSynologyPersons(connection: NASConnectionStore) async {
        guard let source = selectedSource, source.usesSynologyPhotosAPI else {
            synologyPersons = []
            return
        }
        let targetSourceID = source.id
        isLoadingSynologyPersons = true
        defer {
            if selectedSource?.id == targetSourceID {
                isLoadingSynologyPersons = false
            }
        }
        if let fetched = try? await PhotoSourceAdapter.listSynologyPersons(source: source, connection: connection),
           selectedSource?.id == targetSourceID {
            synologyPersons = fetched
        }
    }

    func selectSynologyPerson(_ person: SynologyPersonItem, connection: NASConnectionStore) async {
        guard let source = selectedSource, source.id == person.sourceID else { return }
        clearAllFilters()
        selectedSynologyPerson = person
        isLoadingSynologyPersonPhotos = true
        defer {
            if selectedSynologyPerson?.id == person.id {
                isLoadingSynologyPersonPhotos = false
            }
        }
        if let photos = try? await PhotoSourceAdapter.listSynologyPersonPhotos(
            source: source,
            personID: person.personID,
            connection: connection
        ) {
            if selectedSynologyPerson?.id == person.id {
                selectedSynologyPersonPhotos = photos
            }
        }
    }

    func renameSynologyPerson(
        _ person: SynologyPersonItem,
        name: String,
        connection: NASConnectionStore
    ) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await PhotoSourceAdapter.renameSynologyPerson(
                person: person,
                name: trimmed,
                connection: connection
            )
            if let idx = synologyPersons.firstIndex(where: { $0.id == person.id }) {
                let existing = synologyPersons[idx]
                let updated = SynologyPersonItem(
                    sourceID: existing.sourceID,
                    personID: existing.personID,
                    space: existing.space,
                    name: trimmed.isEmpty ? nil : trimmed,
                    itemCount: existing.itemCount,
                    cacheKey: existing.cacheKey,
                    coverID: existing.coverID
                )
                synologyPersons[idx] = updated
                if selectedSynologyPerson?.id == existing.id {
                    selectedSynologyPerson = updated
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func displayName(for person: SynologyPersonItem) -> String {
        if let name = person.trimmedName {
            return name
        }
        if let idx = synologyPersons.firstIndex(where: { $0.id == person.id }) {
            return "未命名人物 #\(idx + 1)"
        }
        return "未命名人物"
    }

    func loadSynologyPersonAvatar(
        for person: SynologyPersonItem,
        connection: NASConnectionStore
    ) async -> UIImage? {
        let key = person.id as NSString
        if let cached = synologyPersonAvatarCache.object(forKey: key) {
            return cached
        }
        guard let cg = await PhotoSourceAdapter.loadSynologyPersonAvatar(person: person, connection: connection) else {
            return nil
        }
        let image = UIImage(cgImage: cg)
        synologyPersonAvatarCache.setObject(image, forKey: key)
        return image
    }

    func openFolder(
        _ folder: PhotoFolderItem,
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async {
        currentFolderPath = folder.path
        currentSynologyFolderID = folder.synologyFolderID
        let crumb = PhotoFolderCrumb(
            id: folder.id,
            title: folder.name,
            path: folder.path,
            synologyFolderID: folder.synologyFolderID
        )
        if let existingIdx = folderStack.firstIndex(where: { $0.path == folder.path && $0.synologyFolderID == folder.synologyFolderID }) {
            folderStack = Array(folderStack.prefix(existingIdx + 1))
        } else {
            folderStack.append(crumb)
        }
        await loadCurrentFolder(dataStore: dataStore, connection: connection)
    }

    func openFolderCrumb(
        _ crumb: PhotoFolderCrumb,
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async {
        currentFolderPath = crumb.path
        currentSynologyFolderID = crumb.synologyFolderID
        if let idx = folderStack.firstIndex(where: { $0.id == crumb.id }) {
            folderStack = Array(folderStack.prefix(idx + 1))
        }
        await loadCurrentFolder(dataStore: dataStore, connection: connection)
    }

    func openFolder(_ path: String, dataStore: AppDataStore, connection: NASConnectionStore) async {
        currentFolderPath = path.isEmpty ? "/" : path
        currentSynologyFolderID = nil
        await loadCurrentFolder(dataStore: dataStore, connection: connection)
    }

    func navigateUp(dataStore: AppDataStore, connection: NASConnectionStore) async {
        if folderStack.count > 1 {
            folderStack.removeLast()
            if let top = folderStack.last {
                currentFolderPath = top.path
                currentSynologyFolderID = top.synologyFolderID
                await loadCurrentFolder(dataStore: dataStore, connection: connection)
                return
            }
        }
        let parent = PhotoImageSupport.normalizedFolderPath(for: currentFolderPath)
        await openFolder(parent, dataStore: dataStore, connection: connection)
    }

    func loadCurrentFolder(dataStore: AppDataStore, connection: NASConnectionStore) async {
        guard let source = selectedSource else { return }
        let targetSourceID = source.id
        let targetPath = currentFolderPath
        let targetFolderID = currentSynologyFolderID
        isLoadingFolder = true
        errorMessage = nil
        defer {
            if selectedSource?.id == targetSourceID,
               currentFolderPath == targetPath,
               currentSynologyFolderID == targetFolderID {
                isLoadingFolder = false
            }
        }
        do {
            let listing = try await PhotoSourceAdapter.listFolder(
                source: source,
                path: targetPath,
                synologyFolderID: targetFolderID,
                dataStore: dataStore,
                connection: connection
            )
            guard selectedSource?.id == targetSourceID,
                  currentFolderPath == targetPath,
                  currentSynologyFolderID == targetFolderID else { return }
            folders = listing.folders
            folderPhotos = listing.photos
        } catch is CancellationError {
            return
        } catch {
            if selectedSource?.id == targetSourceID,
               currentFolderPath == targetPath,
               currentSynologyFolderID == targetFolderID {
                errorMessage = error.localizedDescription
            }
        }
    }

    func refreshTimeline(dataStore: AppDataStore, connection: NASConnectionStore) async {
        guard let source = selectedSource else { return }
        let targetSourceID = source.id
        isLoadingTimeline = true
        errorMessage = nil
        defer {
            if selectedSource?.id == targetSourceID {
                isLoadingTimeline = false
            }
        }
        do {
            let scanned = try await PhotoSourceAdapter.scanPhotos(
                source: source,
                rootPath: source.rootPath,
                dataStore: dataStore,
                connection: connection,
                onBatch: { [weak self] partial in
                    guard let self, self.selectedSource?.id == targetSourceID else { return }
                    self.timelinePhotos = partial
                }
            )
            guard selectedSource?.id == targetSourceID else { return }
            timelinePhotos = scanned
        } catch is CancellationError {
            return
        } catch {
            if selectedSource?.id == targetSourceID {
                errorMessage = error.localizedDescription
            }
        }
    }

    func filteredPhotos(
        from base: [PhotoAssetItem],
        hasPlus: Bool,
        calendar: Calendar = .current
    ) -> [PhotoAssetItem] {
        var result = selectedSynologyPerson != nil ? selectedSynologyPersonPhotos : base

        if showRecentOnly {
            result = Array(result.sorted { $0.effectiveDate > $1.effectiveDate }.prefix(60))
        }

        if let year = selectedYearFilter {
            result = result.filter { calendar.component(.year, from: $0.effectiveDate) == year }
        }

        if let location = selectedLocationFilter {
            result = result.filter { $0.locationText == location }
        }

        if hasPlus, selectedSynologyPerson == nil, let clusterID = selectedClusterID,
           let cluster = indexPayload.clusters[clusterID], !cluster.isDeleted {
            let allowed = Set(cluster.photoIDs)
            result = result.filter { allowed.contains($0.id) }
        }

        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return result }

        let tokens = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return result.filter { photo in
            matches(photo: photo, tokens: tokens, hasPlus: hasPlus)
        }
    }

    func timelineSections(
        granularity: PhotoTimelineGranularity = .day,
        hasPlus: Bool,
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> [PhotoTimelineSection] {
        let filtered = filteredPhotos(from: allLoadedPhotos, hasPlus: hasPlus, calendar: calendar)
        return PhotoTimelineSection.group(filtered, granularity: granularity, calendar: calendar, now: now)
    }

    func intelligenceRecord(for photoID: String) -> PhotoIntelligenceRecord? {
        if let direct = indexPayload.records[photoID] {
            return direct
        }
        return recordByStableKey[PhotoAssetItem.stableRecordKey(fromPhotoID: photoID)]
    }

    func clusters(for photoID: String) -> [PhotoFaceCluster] {
        guard let record = intelligenceRecord(for: photoID) else { return [] }
        let clusterIDs = Set(record.faceIDs.compactMap { indexPayload.faces[$0]?.clusterID })
        return clusterIDs.compactMap { indexPayload.clusters[$0] }.filter { !$0.isDeleted }
    }

    func displayName(for cluster: PhotoFaceCluster) -> String {
        if let name = cluster.trimmedName {
            return name
        }
        if let idx = activeClusters.firstIndex(where: { $0.id == cluster.id }) {
            return "未命名人物 #\(idx + 1)"
        }
        return "未命名人物"
    }

    // MARK: - Thumbnails, Face Avatars, Preview, Save & Share

    func cachedThumbnail(for photoID: String) -> UIImage? {
        thumbnailCache.object(forKey: photoID as NSString)
    }

    func loadThumbnail(
        for photo: PhotoAssetItem,
        dataStore: AppDataStore,
        connection: NASConnectionStore,
        maxPixelSize: Int = 360
    ) async -> UIImage? {
        if maxPixelSize <= 400, let cached = thumbnailCache.object(forKey: photo.id as NSString) {
            return cached
        }
        guard let source = selectedSource else { return nil }
        guard let cgImage = await PhotoSourceAdapter.loadThumbnail(
            for: photo,
            source: source,
            dataStore: dataStore,
            connection: connection,
            maxPixelSize: maxPixelSize
        ) else {
            return nil
        }
        let image = UIImage(cgImage: cgImage)
        if maxPixelSize <= 400 {
            thumbnailCache.setObject(image, forKey: photo.id as NSString)
        }
        return image
    }

    func loadFaceAvatar(
        for cluster: PhotoFaceCluster,
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async -> UIImage? {
        let cacheKey = "\(selectedSource?.id ?? "all")::\(cluster.id)" as NSString
        if let cached = faceAvatarCache.object(forKey: cacheKey) {
            return cached
        }
        guard let source = selectedSource else { return nil }
        let photoMap = Dictionary(allLoadedPhotos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let resolvedPhoto: PhotoAssetItem?
        let resolvedBox: CGRect
        if let rep = photoMap[cluster.representativePhotoID] {
            resolvedPhoto = rep
            resolvedBox = cluster.representativeBox.cgRect
        } else if let fallbackID = cluster.photoIDs.first(where: { photoMap[$0] != nil }),
                  let fallbackPhoto = photoMap[fallbackID] {
            resolvedPhoto = fallbackPhoto
            if let face = indexPayload.faces.values.first(where: { $0.clusterID == cluster.id && $0.photoID == fallbackID }) {
                resolvedBox = face.boundingBox.cgRect
            } else {
                resolvedBox = cluster.representativeBox.cgRect
            }
        } else {
            resolvedPhoto = nil
            resolvedBox = cluster.representativeBox.cgRect
        }
        guard let photo = resolvedPhoto,
              let cg = await PhotoSourceAdapter.loadThumbnail(
                for: photo,
                source: source,
                dataStore: dataStore,
                connection: connection,
                maxPixelSize: 960
              ) else {
            return nil
        }
        let box = resolvedBox
        let width = CGFloat(cg.width)
        let height = CGFloat(cg.height)
        let padX = box.width * 0.28
        let padY = box.height * 0.28
        let x = max(0, (box.origin.x - padX) * width)
        let w = min(width - x, (box.width + padX * 2) * width)
        let topY = (1.0 - (box.origin.y + box.height + padY)) * height
        let y = max(0, topY)
        let h = min(height - y, (box.height + padY * 2) * height)
        let cropRect = CGRect(x: x, y: y, width: w, height: h).integral
        let cropped = (cropRect.width >= 20 && cropRect.height >= 20) ? cg.cropping(to: cropRect) : nil
        let avatar = cropped.map(UIImage.init(cgImage:)) ?? UIImage(cgImage: cg)
        faceAvatarCache.setObject(avatar, forKey: cacheKey)
        return avatar
    }

    func loadPreviewImage(
        for photo: PhotoAssetItem,
        connection: NASConnectionStore
    ) async -> UIImage? {
        if let cached = previewCache.object(forKey: photo.id as NSString) {
            return cached
        }
        guard let source = selectedSource else { return nil }
        guard let data = try? await PhotoSourceAdapter.loadImageData(
            for: photo,
            source: source,
            connection: connection,
            preferHighResThumbnail: true
        ),
        let cgImage = PhotoVisionIndexer.downsampleCGImage(from: data, maxPixelSize: 2400) else {
            return nil
        }
        let image = UIImage(cgImage: cgImage)
        previewCache.setObject(image, forKey: photo.id as NSString)
        return image
    }

    /// Exports one or more photos into a temporary directory preserving original filenames
    /// for native UIActivityViewController sharing (AirDrop, Save to Files, Messages, etc.).
    func exportShareFiles(
        for photos: [PhotoAssetItem],
        connection: NASConnectionStore
    ) async -> [URL] {
        guard let source = selectedSource else { return [] }
        let shareDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nastart-photo-share-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: shareDir, withIntermediateDirectories: true)

        var urls: [URL] = []
        var usedNames = Set<String>()
        for photo in photos {
            guard let data = try? await PhotoSourceAdapter.loadImageData(
                for: photo,
                source: source,
                connection: connection,
                preferHighResThumbnail: false,
                maxBytes: 48 * 1024 * 1024
            ), !data.isEmpty else {
                continue
            }
            let baseName = Self.sanitizedShareFilename(photo.name)
            var fileName = baseName
            var suffix = 2
            while !usedNames.insert(fileName.lowercased()).inserted {
                let stem = (baseName as NSString).deletingPathExtension
                let ext = (baseName as NSString).pathExtension
                fileName = ext.isEmpty ? "\(stem)-\(suffix)" : "\(stem)-\(suffix).\(ext)"
                suffix += 1
            }
            let targetURL = shareDir.appendingPathComponent(fileName)
            if (try? data.write(to: targetURL, options: .atomic)) != nil {
                urls.append(targetURL)
            }
        }
        return urls
    }

    static func sanitizedShareFilename(_ rawName: String) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let last = (trimmed as NSString).lastPathComponent
        let cleaned = last.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        return cleaned.isEmpty ? "photo.jpg" : cleaned
    }

    /// Saves a single photo (original format & EXIF preserved) into the iOS system Photos library.
    func savePhotoToSystemLibrary(
        _ photo: PhotoAssetItem,
        connection: NASConnectionStore
    ) async throws {
        let saved = try await savePhotosToSystemLibrary([photo], connection: connection)
        if saved == 0 {
            throw PhotoLibrarySaveError.noPhotoData
        }
    }

    /// Batch saves photos into the iOS system Photos library and returns the count saved.
    @discardableResult
    func savePhotosToSystemLibrary(
        _ photos: [PhotoAssetItem],
        connection: NASConnectionStore
    ) async throws -> Int {
        guard let source = selectedSource else {
            throw PhotoLibrarySaveError.noPhotoData
        }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoLibrarySaveError.permissionDenied
        }

        var payloads: [(data: Data, filename: String)] = []
        for photo in photos {
            if let data = try? await PhotoSourceAdapter.loadImageData(
                for: photo,
                source: source,
                connection: connection,
                preferHighResThumbnail: false,
                maxBytes: 48 * 1024 * 1024
            ), !data.isEmpty {
                payloads.append((data, Self.sanitizedShareFilename(photo.name)))
            }
        }
        guard !payloads.isEmpty else {
            throw PhotoLibrarySaveError.noPhotoData
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                for item in payloads {
                    let request = PHAssetCreationRequest.forAsset()
                    let options = PHAssetResourceCreationOptions()
                    options.originalFilename = item.filename
                    request.addResource(with: .photo, data: item.data, options: options)
                }
            }
            return payloads.count
        } catch {
            throw PhotoLibrarySaveError.saveFailed(error.localizedDescription)
        }
    }

    // MARK: - Nastart Plus: On-Device Vision Indexing, Face Naming/Merging & iCloud Sync

    func startVisionIndexing(
        dataStore: AppDataStore,
        connection: NASConnectionStore,
        entitlementStore: EntitlementStore,
        maxPhotosToIndex: Int? = 200
    ) {
        guard entitlementStore.canUse(.photoIntelligence), !isIndexing else { return }
        guard let source = selectedSource else { return }

        let allPending = allLoadedPhotos.filter { photo in
            guard let existing = existingRecord(for: photo) else { return true }
            return photo.modifiedAt > existing.contentModifiedAt
        }
        let batch: [PhotoAssetItem]
        if let limit = maxPhotosToIndex {
            batch = Array(allPending.prefix(limit))
        } else {
            batch = allPending
        }
        guard !batch.isEmpty else { return }

        let shouldDetectFaces = !usesSynologyServerPeople
        let flushInterval = 25
        indexingTask?.cancel()
        isIndexing = true
        indexingThermalNotice = nil
        indexProgressCompleted = 0
        indexProgressTotal = batch.count

        indexingTask = Task { @MainActor [weak self] in
            guard let self else { return }
            var stagedPayload = self.indexPayload
            var dirtySinceFlush = 0
            var didMutate = false
            var prefetchTask: Task<Data?, Never>? = Self.makeIndexPrefetchTask(
                for: batch[0],
                source: source,
                connection: connection
            )
            defer {
                prefetchTask?.cancel()
                if dirtySinceFlush > 0 {
                    self.indexPayload = stagedPayload
                    self.rebuildStableRecordLookup()
                }
                self.isIndexing = false
                if didMutate {
                    self.saveIndexToDiskAsync(snapshot: self.indexPayload)
                    CloudSyncStore.shared.observeDataStoreChange(in: .photoIndex)
                }
            }

            for idx in batch.indices {
                if Task.isCancelled { break }

                // Adaptive thermal protection to prevent iPhone overheating
                switch ProcessInfo.processInfo.thermalState {
                case .nominal:
                    self.indexingThermalNotice = nil
                case .fair:
                    self.indexingThermalNotice = nil
                    try? await Task.sleep(nanoseconds: 150_000_000)
                case .serious:
                    self.indexingThermalNotice = "设备温度偏高，已自动降速保护"
                    try? await Task.sleep(nanoseconds: 650_000_000)
                case .critical:
                    self.indexingThermalNotice = "设备温度过高，已自动暂停并保存当前进度"
                    break
                @unknown default:
                    break
                }
                if Task.isCancelled || ProcessInfo.processInfo.thermalState == .critical { break }

                let photo = batch[idx]
                let currentData = await prefetchTask?.value
                if idx + 1 < batch.count {
                    prefetchTask = Self.makeIndexPrefetchTask(
                        for: batch[idx + 1],
                        source: source,
                        connection: connection
                    )
                } else {
                    prefetchTask = nil
                }

                if let data = currentData,
                   let analysis = try? await PhotoVisionIndexer.analyze(
                    imageData: data,
                    includeFaces: shouldDetectFaces,
                    maxPixelSize: 640
                   ) {
                    Self.mergeVisionResult(analysis, for: photo, into: &stagedPayload, now: Date())
                    dirtySinceFlush += 1
                    didMutate = true
                }
                self.indexProgressCompleted = idx + 1

                if dirtySinceFlush >= flushInterval {
                    self.indexPayload = stagedPayload
                    self.rebuildStableRecordLookup()
                    self.saveIndexToDiskAsync(snapshot: stagedPayload)
                    dirtySinceFlush = 0
                }
            }
        }
    }

    private static func makeIndexPrefetchTask(
        for photo: PhotoAssetItem,
        source: PhotoSourceDescriptor,
        connection: NASConnectionStore
    ) -> Task<Data?, Never> {
        Task(priority: .utility) {
            try? await PhotoSourceAdapter.loadImageData(
                for: photo,
                source: source,
                connection: connection,
                preferHighResThumbnail: true,
                preferMediumThumbnail: true,
                maxBytes: 12 * 1024 * 1024
            )
        }
    }

    func cancelVisionIndexing() {
        indexingTask?.cancel()
        indexingTask = nil
        isIndexing = false
    }

    private static func mergeVisionResult(
        _ result: PhotoVisionAnalysisResult,
        for photo: PhotoAssetItem,
        into payload: inout PhotoIndexSyncPayload,
        now: Date
    ) {
        var faceIDs: [String] = []
        for (idx, face) in result.faces.enumerated() {
            let faceID = "\(photo.id)#face-\(idx)"
            PhotoFaceClusteringEngine.assignFace(
                observationID: faceID,
                photoID: photo.id,
                boundingBox: face.boundingBox,
                rawVector: face.featureVector,
                into: &payload.clusters,
                faces: &payload.faces,
                sourceScope: photo.sourceID,
                now: now
            )
            faceIDs.append(faceID)
        }

        payload.records[photo.id] = PhotoIntelligenceRecord(
            photoID: photo.id,
            ocrText: result.ocrText,
            sceneLabels: result.sceneLabels,
            faceIDs: faceIDs,
            indexedAt: now,
            contentModifiedAt: photo.modifiedAt
        )
        payload.updatedAt = now
    }

    func applyVisionResult(
        _ result: PhotoVisionAnalysisResult,
        for photo: PhotoAssetItem,
        now: Date = Date(),
        persist: Bool = true
    ) {
        var payload = indexPayload
        Self.mergeVisionResult(result, for: photo, into: &payload, now: now)
        indexPayload = payload
        recordByStableKey[PhotoAssetItem.stableRecordKey(fromPhotoID: photo.id)] = payload.records[photo.id]
        if persist {
            saveIndexToDisk()
        }
    }

    func renameCluster(
        id: String,
        name: String?,
        entitlementStore: EntitlementStore,
        now: Date = Date()
    ) {
        guard entitlementStore.canUse(.photoIntelligence) else { return }
        PhotoFaceClusteringEngine.renameCluster(id: id, name: name, in: &indexPayload.clusters, now: now)
        indexPayload.updatedAt = now
        saveIndexToDisk()
        CloudSyncStore.shared.observeDataStoreChange(in: .photoIndex)
    }

    @discardableResult
    func mergeClusters(
        sourceID: String,
        into targetID: String,
        entitlementStore: EntitlementStore,
        now: Date = Date()
    ) -> Bool {
        guard entitlementStore.canUse(.photoIntelligence) else { return false }
        var payload = indexPayload
        let merged = PhotoFaceClusteringEngine.mergeClusters(
            sourceID: sourceID,
            into: targetID,
            clusters: &payload.clusters,
            faces: &payload.faces,
            now: now
        )
        guard merged else { return false }
        if selectedClusterID == sourceID {
            selectedClusterID = targetID
        }
        payload.updatedAt = now
        indexPayload = payload
        saveIndexToDisk()
        CloudSyncStore.shared.observeDataStoreChange(in: .photoIndex)
        return true
    }

    func syncIndexWithCloud(
        cloudSyncStore: CloudSyncStore? = nil,
        entitlementStore: EntitlementStore
    ) async {
        guard entitlementStore.canUse(.photoIntelligence),
              entitlementStore.canUse(.iCloudSync),
              !isSyncingIndex else { return }
        let resolvedCloudSync = cloudSyncStore ?? .shared
        isSyncingIndex = true
        indexSyncError = nil
        defer { isSyncingIndex = false }

        let result = await resolvedCloudSync.syncPhotoIndex(
            readLocal: { [weak self] in self?.indexPayload ?? .empty },
            applyRemote: { [weak self] merged in self?.applyRemoteIndexPayload(merged) }
        )
        switch result {
        case .success(let date):
            lastIndexSyncAt = date
            indexSyncError = nil
        case .failure(let error):
            indexSyncError = error.localizedDescription
        }
    }

    func applyRemoteIndexPayload(_ payload: PhotoIndexSyncPayload) {
        indexPayload = indexPayload.merging(with: payload)
        rebuildStableRecordLookup()
        saveIndexToDisk()
    }

    // MARK: - Private Helpers

    private func rebuildStableRecordLookup() {
        var map: [String: PhotoIntelligenceRecord] = [:]
        map.reserveCapacity(indexPayload.records.count)
        for (photoID, record) in indexPayload.records {
            let key = PhotoAssetItem.stableRecordKey(fromPhotoID: photoID)
            if let existing = map[key] {
                if record.indexedAt > existing.indexedAt {
                    map[key] = record
                }
            } else {
                map[key] = record
            }
        }
        recordByStableKey = map
    }

    private func resetFolderNavigation() {
        let rootPath = selectedSource?.rootPath ?? "/"
        let rootTitle = selectedSource?.title ?? "根目录"
        currentFolderPath = rootPath
        currentSynologyFolderID = nil
        folderStack = [
            PhotoFolderCrumb(id: "root:\(rootPath)", title: rootTitle, path: rootPath, synologyFolderID: nil)
        ]
    }

    private func matches(photo: PhotoAssetItem, tokens: [String], hasPlus: Bool) -> Bool {
        var haystack = "\(photo.name.lowercased()) \(photo.folderPath.lowercased())"
        if let loc = photo.locationText, !loc.isEmpty {
            haystack += " " + loc.lowercased()
        }
        if hasPlus, let record = existingRecord(for: photo) {
            if !record.ocrText.isEmpty {
                haystack += " " + record.ocrText.lowercased()
            }
            if !record.sceneLabels.isEmpty {
                let zhLabels = PhotoVisionIndexer.localizedDisplayLabels(from: record.sceneLabels, isChinese: true)
                let enLabels = PhotoVisionIndexer.localizedDisplayLabels(from: record.sceneLabels, isChinese: false)
                haystack += " " + (record.sceneLabels + zhLabels + enLabels).joined(separator: " ").lowercased()
            }
            let personNames = clusters(for: photo.id).compactMap(\.trimmedName).map { $0.lowercased() }
            if !personNames.isEmpty {
                haystack += " " + personNames.joined(separator: " ")
            }
        }
        return tokens.allSatisfy { haystack.contains($0) }
    }

    private func loadIndexFromDisk() {
        guard FileManager.default.fileExists(atPath: storageURL.path),
              let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode(PhotoIndexSyncPayload.self, from: data) else {
            return
        }
        indexPayload = decoded
        rebuildStableRecordLookup()
    }

    private func saveIndexToDisk() {
        let snapshot = indexPayload
        let targetURL = storageURL
        Self.writeIndexSnapshot(snapshot, to: targetURL)
    }

    private func saveIndexToDiskAsync(snapshot: PhotoIndexSyncPayload) {
        let targetURL = storageURL
        Task.detached(priority: .utility) {
            Self.writeIndexSnapshot(snapshot, to: targetURL)
        }
    }

    nonisolated private static func writeIndexSnapshot(_ snapshot: PhotoIndexSyncPayload, to targetURL: URL) {
        do {
            try FileManager.default.createDirectory(
                at: targetURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: targetURL, options: .atomic)
        } catch {
            // Keep in-memory state intact even if local disk write fails transiently.
        }
    }
}
