import SwiftUI
import UIKit
import ImageIO

// MARK: - Models

enum TVSynologyPhotoSpace: String, CaseIterable, Identifiable, Sendable {
    case personal
    case shared

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personal: return "个人空间"
        case .shared: return "共享空间"
        }
    }

    var browseItemAPI: String {
        switch self {
        case .personal: return "SYNO.Foto.Browse.Item"
        case .shared: return "SYNO.FotoTeam.Browse.Item"
        }
    }

    var browseFolderAPI: String {
        switch self {
        case .personal: return "SYNO.Foto.Browse.Folder"
        case .shared: return "SYNO.FotoTeam.Browse.Folder"
        }
    }

    var browsePersonAPI: String {
        switch self {
        case .personal: return "SYNO.Foto.Browse.Person"
        case .shared: return "SYNO.FotoTeam.Browse.Person"
        }
    }

    var thumbnailAPI: String {
        switch self {
        case .personal: return "SYNO.Foto.Thumbnail"
        case .shared: return "SYNO.FotoTeam.Thumbnail"
        }
    }
}

enum TVPhotosTab: String, CaseIterable, Identifiable {
    case photos
    case people
    case locations
    case folders

    var id: String { rawValue }

    var title: String {
        switch self {
        case .photos: return "照片"
        case .people: return "人物"
        case .locations: return "位置"
        case .folders: return "文件夹"
        }
    }
}

enum TVPhotoGranularity: String, CaseIterable, Identifiable {
    case day
    case month
    case year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .day: return "天"
        case .month: return "月"
        case .year: return "年"
        }
    }
}

struct TVPhotoItem: Identifiable, Hashable, Sendable {
    let id: String
    let itemID: Int
    let unitID: Int
    let space: TVSynologyPhotoSpace
    let filename: String
    let filesize: Int64
    let takenAt: Date
    let cacheKey: String?
    let locationText: String?
}

struct TVPhotoPerson: Identifiable, Hashable, Sendable {
    let id: String
    let personID: Int
    let space: TVSynologyPhotoSpace
    let name: String?
    let itemCount: Int
    let cacheKey: String?

    var trimmedName: String? {
        guard let name else { return nil }
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}

struct TVPhotoFolder: Identifiable, Hashable, Sendable {
    let id: String
    let folderID: Int
    let space: TVSynologyPhotoSpace
    let name: String
    let path: String
}

struct TVPhotoSection: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let locationSummary: String?
    let items: [TVPhotoItem]
}

struct TVPhotoLocationGroup: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let items: [TVPhotoItem]
}

// MARK: - Synology Photos Client for tvOS

private struct TVSynologyPhotosClient {
    let client: TVDSMClient

    private var sid: String? { client.account?.sid }

    func probeSpaces() async -> [TVSynologyPhotoSpace] {
        guard sid != nil else { return [] }
        guard let json = try? await requestJSON(
            path: "query.cgi",
            values: [
                URLQueryItem(name: "api", value: "SYNO.API.Info"),
                URLQueryItem(name: "version", value: "1"),
                URLQueryItem(name: "method", value: "query"),
                URLQueryItem(
                    name: "query",
                    value: "SYNO.Foto.Browse.Item,SYNO.FotoTeam.Browse.Item"
                )
            ],
            timeout: 10
        ),
        let data = json["data"] as? [String: Any] else {
            return []
        }
        var spaces: [TVSynologyPhotoSpace] = []
        if data["SYNO.Foto.Browse.Item"] != nil { spaces.append(.personal) }
        if data["SYNO.FotoTeam.Browse.Item"] != nil { spaces.append(.shared) }
        return spaces
    }

    func fetchPhotos(
        space: TVSynologyPhotoSpace,
        folderID: Int? = nil,
        personID: Int? = nil,
        maxPhotos: Int = 2000,
        onBatch: (@MainActor ([TVPhotoItem]) -> Void)? = nil
    ) async throws -> [TVPhotoItem] {
        var collected: [TVPhotoItem] = []
        var seen = Set<String>()
        var offset = 0
        let pageSize = min(500, maxPhotos)

        while collected.count < maxPhotos {
            try Task.checkCancellation()
            let json = try await requestBrowseItems(
                space: space,
                folderID: folderID,
                personID: personID,
                offset: offset,
                limit: pageSize
            )
            let list = (json["data"] as? [String: Any])?["list"] as? [[String: Any]] ?? []
            if list.isEmpty { break }

            for raw in list {
                if let item = parsePhotoItem(raw, space: space), seen.insert(item.id).inserted {
                    collected.append(item)
                    if collected.count >= maxPhotos { break }
                }
            }
            if let onBatch {
                let snapshot = collected.sorted { $0.takenAt > $1.takenAt }
                await onBatch(snapshot)
            }
            if list.count < pageSize { break }
            offset += list.count
        }
        return collected.sorted { $0.takenAt > $1.takenAt }
    }

    func fetchPersons(space: TVSynologyPhotoSpace, limit: Int = 200) async throws -> [TVPhotoPerson] {
        guard let sid else { throw TVDSMError.unavailableAPI }
        let attempts: [(version: String, additional: String?)] = [
            ("1", "[\"thumbnail\"]"),
            ("2", "[\"thumbnail\"]"),
            ("1", nil),
            ("2", nil)
        ]
        var json: [String: Any]?
        var lastError: Error = TVDSMError.invalidResponse
        for attempt in attempts {
            var values: [URLQueryItem] = [
                URLQueryItem(name: "api", value: space.browsePersonAPI),
                URLQueryItem(name: "version", value: attempt.version),
                URLQueryItem(name: "method", value: "list"),
                URLQueryItem(name: "offset", value: "0"),
                URLQueryItem(name: "limit", value: "\(limit)"),
                URLQueryItem(name: "show_more", value: "true"),
                URLQueryItem(name: "_sid", value: sid)
            ]
            if let additional = attempt.additional {
                values.append(URLQueryItem(name: "additional", value: additional))
            }
            do {
                json = try await requestJSON(path: "entry.cgi", values: values, timeout: 15)
                break
            } catch {
                lastError = error
            }
        }
        guard let json else { throw lastError }
        let list = (json["data"] as? [String: Any])?["list"] as? [[String: Any]] ?? []
        var result: [TVPhotoPerson] = []
        for raw in list {
            guard let personID = raw["id"] as? Int else { continue }
            if let show = raw["show"] as? Bool, !show { continue }
            let name = raw["name"] as? String
            let itemCount = (raw["item_count"] as? Int) ?? 0
            let thumb = (raw["additional"] as? [String: Any])?["thumbnail"] as? [String: Any]
            let cacheKey = (thumb?["cache_key"] as? String) ?? (raw["cache_key"] as? String)
            result.append(
                TVPhotoPerson(
                    id: "\(space.rawValue):person:\(personID)",
                    personID: personID,
                    space: space,
                    name: name,
                    itemCount: itemCount,
                    cacheKey: cacheKey
                )
            )
        }
        return result.sorted { lhs, rhs in
            if lhs.itemCount != rhs.itemCount { return lhs.itemCount > rhs.itemCount }
            return (lhs.trimmedName ?? "") < (rhs.trimmedName ?? "")
        }
    }

    func fetchFolder(
        space: TVSynologyPhotoSpace,
        folderID: Int?
    ) async throws -> (folders: [TVPhotoFolder], photos: [TVPhotoItem]) {
        guard let sid else { throw TVDSMError.unavailableAPI }
        var values: [URLQueryItem] = [
            URLQueryItem(name: "api", value: space.browseFolderAPI),
            URLQueryItem(name: "version", value: "1"),
            URLQueryItem(name: "method", value: "list"),
            URLQueryItem(name: "offset", value: "0"),
            URLQueryItem(name: "limit", value: "200"),
            URLQueryItem(name: "_sid", value: sid)
        ]
        if let folderID {
            values.append(URLQueryItem(name: "id", value: "\(folderID)"))
        }
        let folderJSON = try await requestJSON(path: "entry.cgi", values: values, timeout: 15)
        let folderList = (folderJSON["data"] as? [String: Any])?["list"] as? [[String: Any]] ?? []
        var folders: [TVPhotoFolder] = []
        for raw in folderList {
            guard let id = raw["id"] as? Int,
                  let rawName = raw["name"] as? String else { continue }
            let trimmed = rawName.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let displayName = (trimmed as NSString).lastPathComponent
            guard !displayName.isEmpty, !displayName.hasPrefix("."), !displayName.hasPrefix("@") else { continue }
            folders.append(
                TVPhotoFolder(
                    id: "\(space.rawValue):folder:\(id)",
                    folderID: id,
                    space: space,
                    name: displayName,
                    path: rawName
                )
            )
        }
        folders.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        var photos: [TVPhotoItem] = []
        if let folderID {
            photos = try await fetchPhotos(space: space, folderID: folderID, maxPhotos: 400)
        }
        return (folders, photos)
    }

    func loadThumbnail(
        for item: TVPhotoItem,
        size: String = "m",
        maxPixelSize: Int = 540
    ) async -> UIImage? {
        guard let sid else { return nil }
        for version in ["1", "2"] {
            var values: [URLQueryItem] = [
                URLQueryItem(name: "api", value: item.space.thumbnailAPI),
                URLQueryItem(name: "version", value: version),
                URLQueryItem(name: "method", value: "get"),
                URLQueryItem(name: "id", value: "\(item.unitID)"),
                URLQueryItem(name: "type", value: "unit"),
                URLQueryItem(name: "size", value: size),
                URLQueryItem(name: "_sid", value: sid)
            ]
            if let cacheKey = item.cacheKey, !cacheKey.isEmpty {
                values.append(URLQueryItem(name: "cache_key", value: cacheKey))
            }
            if let data = await fetchRawGET(path: "entry.cgi", values: values, timeout: 20),
               let img = Self.downsampleImage(data: data, maxPixelSize: maxPixelSize) {
                return img
            }
        }
        return nil
    }

    func loadPersonAvatar(for person: TVPhotoPerson, maxPixelSize: Int = 360) async -> UIImage? {
        guard let sid else { return nil }
        for size in ["m", "sm"] {
            for version in ["1", "2"] {
                var values: [URLQueryItem] = [
                    URLQueryItem(name: "api", value: person.space.thumbnailAPI),
                    URLQueryItem(name: "version", value: version),
                    URLQueryItem(name: "method", value: "get"),
                    URLQueryItem(name: "id", value: "\(person.personID)"),
                    URLQueryItem(name: "type", value: "person"),
                    URLQueryItem(name: "size", value: size),
                    URLQueryItem(name: "_sid", value: sid)
                ]
                if let cacheKey = person.cacheKey, !cacheKey.isEmpty {
                    values.append(URLQueryItem(name: "cache_key", value: cacheKey))
                }
                if let data = await fetchRawGET(path: "entry.cgi", values: values, timeout: 15),
                   let img = Self.downsampleImage(data: data, maxPixelSize: maxPixelSize) {
                    return img
                }
            }
        }
        return nil
    }

    private func requestBrowseItems(
        space: TVSynologyPhotoSpace,
        folderID: Int?,
        personID: Int?,
        offset: Int,
        limit: Int
    ) async throws -> [String: Any] {
        guard let sid else { throw TVDSMError.unavailableAPI }
        let attempts: [(version: String, additional: String)] = [
            ("1", "[\"thumbnail\",\"address\",\"resolution\"]"),
            ("1", "[\"thumbnail\",\"resolution\"]"),
            ("2", "[\"thumbnail\",\"address\",\"resolution\"]"),
            ("2", "[\"thumbnail\",\"resolution\"]")
        ]
        var lastError: Error = TVDSMError.invalidResponse
        for attempt in attempts {
            var values: [URLQueryItem] = [
                URLQueryItem(name: "api", value: space.browseItemAPI),
                URLQueryItem(name: "version", value: attempt.version),
                URLQueryItem(name: "method", value: "list"),
                URLQueryItem(name: "offset", value: "\(offset)"),
                URLQueryItem(name: "limit", value: "\(limit)"),
                URLQueryItem(name: "type", value: "photo"),
                URLQueryItem(name: "additional", value: attempt.additional),
                URLQueryItem(name: "_sid", value: sid)
            ]
            if let folderID {
                values.append(URLQueryItem(name: "folder_id", value: "\(folderID)"))
            }
            if let personID {
                values.append(URLQueryItem(name: "person_id", value: "\(personID)"))
            }
            do {
                return try await requestJSON(path: "entry.cgi", values: values, timeout: 20)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private func requestJSON(path: String, values: [URLQueryItem], timeout: TimeInterval) async throws -> [String: Any] {
        let req = try client.request(path: path, values: values, timeoutInterval: timeout)
        let (data, response) = try await client.session.data(for: req)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw TVDSMError.invalidResponse
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TVDSMError.invalidResponse
        }
        if let success = obj["success"] as? Bool, !success {
            let code = (obj["error"] as? [String: Any])?["code"] as? Int ?? -1
            throw TVDSMError.api(code)
        }
        return obj
    }

    private func fetchRawGET(path: String, values: [URLQueryItem], timeout: TimeInterval) async -> Data? {
        guard let base = try? TVDSMClient.apiURL(server: client.server, path: path),
              var comps = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            return nil
        }
        comps.queryItems = values
        comps.percentEncodedQuery = comps.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = comps.url else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = timeout
        guard let (data, response) = try? await client.session.data(for: req),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty,
              data.first != UInt8(ascii: "{") else {
            return nil
        }
        return data
    }

    private func parsePhotoItem(_ raw: [String: Any], space: TVSynologyPhotoSpace) -> TVPhotoItem? {
        guard let itemID = raw["id"] as? Int,
              let filename = raw["filename"] as? String else { return nil }
        if let type = raw["type"] as? String, type.lowercased() != "photo" { return nil }
        let filesize = (raw["filesize"] as? Int64) ?? Int64(raw["filesize"] as? Int ?? 0)
        let timeUnix: Double = {
            if let num = raw["time"] as? NSNumber { return num.doubleValue }
            if let str = raw["time"] as? String, let val = Double(str) { return val }
            return 0
        }()
        let takenAt = timeUnix > 0 ? Date(timeIntervalSince1970: timeUnix) : Date()
        let additional = raw["additional"] as? [String: Any]
        let thumb = additional?["thumbnail"] as? [String: Any]
        let unitID = (thumb?["unit_id"] as? Int) ?? itemID
        let cacheKey = thumb?["cache_key"] as? String
        let locationText = Self.parseAddress(additional?["address"] as? [String: Any])
        return TVPhotoItem(
            id: "\(space.rawValue):photo:\(itemID)",
            itemID: itemID,
            unitID: unitID,
            space: space,
            filename: filename,
            filesize: filesize,
            takenAt: takenAt,
            cacheKey: cacheKey,
            locationText: locationText
        )
    }

    private static func parseAddress(_ address: [String: Any]?) -> String? {
        guard let address else { return nil }
        let parts = [
            address["district"] as? String,
            address["city"] as? String,
            address["county"] as? String,
            address["state"] as? String,
            address["country"] as? String
        ].compactMap { raw -> String? in
            guard let t = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
            return t
        }
        var unique: [String] = []
        var seen = Set<String>()
        for part in parts where seen.insert(part).inserted {
            unique.append(part)
            if unique.count == 2 { break }
        }
        return unique.isEmpty ? nil : unique.joined(separator: " · ")
    }

    private static func downsampleImage(data: Data, maxPixelSize: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return UIImage(data: data)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(data: data)
    }
}

// MARK: - Store

@MainActor
private final class TVPhotosStore: ObservableObject {
    @Published var availableSpaces: [TVSynologyPhotoSpace] = []
    @Published var selectedSpace: TVSynologyPhotoSpace = .personal
    @Published var photos: [TVPhotoItem] = []
    @Published var persons: [TVPhotoPerson] = []
    @Published var folders: [TVPhotoFolder] = []
    @Published var folderPhotos: [TVPhotoItem] = []
    @Published var folderTrail: [TVPhotoFolder] = []

    @Published var selectedPersonFilter: TVPhotoPerson?
    @Published var selectedPersonPhotos: [TVPhotoItem] = []
    @Published var selectedLocationFilter: String?

    @Published var isLoading = false
    @Published var isLoadingFolder = false
    @Published var errorMessage: String?

    private let api: TVSynologyPhotosClient
    private let thumbCache = NSCache<NSString, UIImage>()
    private let previewCache = NSCache<NSString, UIImage>()
    private let avatarCache = NSCache<NSString, UIImage>()

    init(client: TVDSMClient) {
        self.api = TVSynologyPhotosClient(client: client)
        thumbCache.countLimit = 400
        previewCache.countLimit = 20
        avatarCache.countLimit = 120
    }

    var activePhotos: [TVPhotoItem] {
        if selectedPersonFilter != nil {
            return selectedPersonPhotos
        }
        if let loc = selectedLocationFilter {
            return photos.filter { $0.locationText == loc }
        }
        return photos
    }

    var locationGroups: [TVPhotoLocationGroup] {
        var map: [String: [TVPhotoItem]] = [:]
        for item in photos {
            guard let loc = item.locationText, !loc.isEmpty else { continue }
            map[loc, default: []].append(item)
        }
        return map.map { key, items in
            TVPhotoLocationGroup(id: key, title: key, items: items.sorted { $0.takenAt > $1.takenAt })
        }
        .sorted {
            if $0.items.count != $1.items.count { return $0.items.count > $1.items.count }
            return $0.title < $1.title
        }
    }

    func sections(granularity: TVPhotoGranularity) -> [TVPhotoSection] {
        let items = activePhotos.sorted { $0.takenAt > $1.takenAt }
        guard !items.isEmpty else { return [] }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)

        let fmt = DateFormatter()
        fmt.calendar = cal
        fmt.locale = Locale.current
        switch granularity {
        case .day: fmt.dateFormat = "yyyy-MM-dd"
        case .month: fmt.dateFormat = "yyyy年M月"
        case .year: fmt.dateFormat = "yyyy年"
        }

        var buckets: [Date: [TVPhotoItem]] = [:]
        var ordered: [Date] = []
        for item in items {
            let start: Date
            switch granularity {
            case .day:
                start = cal.startOfDay(for: item.takenAt)
            case .month:
                start = cal.date(from: cal.dateComponents([.year, .month], from: item.takenAt)) ?? cal.startOfDay(for: item.takenAt)
            case .year:
                start = cal.date(from: cal.dateComponents([.year], from: item.takenAt)) ?? cal.startOfDay(for: item.takenAt)
            }
            if buckets[start] == nil { ordered.append(start) }
            buckets[start, default: []].append(item)
        }

        return ordered.compactMap { date in
            guard let group = buckets[date], !group.isEmpty else { return nil }
            let title: String
            if granularity == .day {
                if date == today { title = "今天" }
                else if let yesterday, date == yesterday { title = "昨天" }
                else { title = fmt.string(from: date) }
            } else {
                title = fmt.string(from: date)
            }
            var locs: [String] = []
            var seen = Set<String>()
            for item in group {
                if let loc = item.locationText, !loc.isEmpty, seen.insert(loc).inserted {
                    locs.append(loc)
                    if locs.count == 2 { break }
                }
            }
            return TVPhotoSection(
                id: "\(granularity.rawValue):\(date.timeIntervalSince1970)",
                title: title,
                locationSummary: locs.isEmpty ? nil : locs.joined(separator: ", "),
                items: group
            )
        }
    }

    func displayName(for person: TVPhotoPerson) -> String {
        if let name = person.trimmedName { return name }
        if let idx = persons.firstIndex(where: { $0.id == person.id }) {
            return "未命名人物 #\(idx + 1)"
        }
        return "未命名人物"
    }

    func bootstrap() async {
        isLoading = true
        errorMessage = nil
        let probed = await api.probeSpaces()
        availableSpaces = probed
        guard let first = probed.first else {
            isLoading = false
            errorMessage = "当前 NAS 未检测到 Synology Photos 接口，请确认已安装并启用 Synology Photos 套件。"
            return
        }
        if !probed.contains(selectedSpace) {
            selectedSpace = first
        }
        await loadSpace(selectedSpace)
    }

    func switchSpace(_ space: TVSynologyPhotoSpace) async {
        guard selectedSpace != space else { return }
        selectedSpace = space
        await loadSpace(space)
    }

    func loadSpace(_ space: TVSynologyPhotoSpace) async {
        isLoading = true
        errorMessage = nil
        selectedPersonFilter = nil
        selectedPersonPhotos = []
        selectedLocationFilter = nil
        folderTrail = []
        folders = []
        folderPhotos = []

        async let timelineTask: [TVPhotoItem]? = try? api.fetchPhotos(
            space: space,
            maxPhotos: 2000,
            onBatch: { [weak self] batch in
                guard let self, self.selectedSpace == space else { return }
                self.photos = batch
            }
        )
        async let personsTask: [TVPhotoPerson]? = try? api.fetchPersons(space: space)
        async let folderTask: (folders: [TVPhotoFolder], photos: [TVPhotoItem])? = try? api.fetchFolder(space: space, folderID: nil)

        let (loadedPhotos, loadedPersons, loadedFolder) = await (timelineTask, personsTask, folderTask)
        guard selectedSpace == space else { return }

        if let loadedPhotos {
            photos = loadedPhotos
        } else if photos.isEmpty {
            errorMessage = "无法读取 \(space.title) 照片，请检查账号权限或网络连接。"
        }
        persons = loadedPersons ?? []
        if let loadedFolder {
            folders = loadedFolder.folders
            folderPhotos = loadedFolder.photos
        }
        isLoading = false
    }

    func applyPersonFilter(_ person: TVPhotoPerson) async {
        selectedLocationFilter = nil
        selectedPersonFilter = person
        selectedPersonPhotos = []
        let targetID = person.id
        if let loaded = try? await api.fetchPhotos(space: person.space, personID: person.personID, maxPhotos: 1500),
           selectedPersonFilter?.id == targetID {
            selectedPersonPhotos = loaded
        }
    }

    func clearFilters() {
        selectedPersonFilter = nil
        selectedPersonPhotos = []
        selectedLocationFilter = nil
    }

    func openFolder(_ folder: TVPhotoFolder) async {
        folderTrail.append(folder)
        await loadCurrentFolder()
    }

    func navigateFolderUp() async {
        guard !folderTrail.isEmpty else { return }
        folderTrail.removeLast()
        await loadCurrentFolder()
    }

    func loadCurrentFolder() async {
        let targetSpace = selectedSpace
        let targetFolderID = folderTrail.last?.folderID
        isLoadingFolder = true
        defer {
            if selectedSpace == targetSpace, folderTrail.last?.folderID == targetFolderID {
                isLoadingFolder = false
            }
        }
        if let listing = try? await api.fetchFolder(space: targetSpace, folderID: targetFolderID),
           selectedSpace == targetSpace,
           folderTrail.last?.folderID == targetFolderID {
            folders = listing.folders
            folderPhotos = listing.photos
        }
    }

    func cachedThumbnail(for id: String) -> UIImage? {
        thumbCache.object(forKey: id as NSString)
    }

    func loadThumbnail(for item: TVPhotoItem) async -> UIImage? {
        if let cached = thumbCache.object(forKey: item.id as NSString) {
            return cached
        }
        if let img = await api.loadThumbnail(for: item, size: "m", maxPixelSize: 540) {
            thumbCache.setObject(img, forKey: item.id as NSString)
            return img
        }
        return nil
    }

    func loadFullImage(for item: TVPhotoItem) async -> UIImage? {
        if let cached = previewCache.object(forKey: item.id as NSString) {
            return cached
        }
        if let img = await api.loadThumbnail(for: item, size: "xl", maxPixelSize: 2400) {
            previewCache.setObject(img, forKey: item.id as NSString)
            return img
        }
        return await loadThumbnail(for: item)
    }

    func loadAvatar(for person: TVPhotoPerson) async -> UIImage? {
        if let cached = avatarCache.object(forKey: person.id as NSString) {
            return cached
        }
        if let img = await api.loadPersonAvatar(for: person, maxPixelSize: 360) {
            avatarCache.setObject(img, forKey: person.id as NSString)
            return img
        }
        return nil
    }
}

// MARK: - Main tvOS Photos View

struct TVPhotosView: View {
    let client: TVDSMClient
    @StateObject private var store: TVPhotosStore
    @State private var selectedTab: TVPhotosTab = .photos
    @State private var granularity: TVPhotoGranularity = .day
    @State private var viewerSession: TVPhotoViewerSession?

    init(client: TVDSMClient) {
        self.client = client
        _store = StateObject(wrappedValue: TVPhotosStore(client: client))
    }

    private struct TVPhotoViewerSession: Identifiable {
        let id = UUID()
        let photos: [TVPhotoItem]
        let startIndex: Int
    }

    private let photoColumns = Array(repeating: GridItem(.flexible(), spacing: 22), count: 5)
    private let peopleColumns = Array(repeating: GridItem(.flexible(), spacing: 28), count: 5)
    private let folderColumns = Array(repeating: GridItem(.flexible(), spacing: 24), count: 4)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                headerBar

                if !store.availableSpaces.isEmpty {
                    TVFocusSegmentedBar(
                        items: TVPhotosTab.allCases.map {
                            TVFocusSegmentItem(value: $0, title: $0.title, identifier: "tv.photos.tab.\($0.rawValue)")
                        },
                        selection: $selectedTab
                    )
                }

                if let error = store.errorMessage, store.photos.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(error).font(TVType.body).foregroundStyle(TVTheme.note)
                        TVHeaderActionButton(title: "重试", systemImage: "arrow.clockwise") {
                            Task { await store.bootstrap() }
                        }
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tvCardSurface(neutralBorder: true)
                } else if store.isLoading && store.photos.isEmpty {
                    HStack(spacing: 16) {
                        ProgressView()
                        Text("正在同步 Synology Photos…").font(TVType.body).foregroundStyle(TVTheme.note)
                    }
                    .padding(.vertical, 60)
                } else {
                    tabContent
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .task {
            if store.availableSpaces.isEmpty {
                await store.bootstrap()
            }
        }
        .fullScreenCover(item: $viewerSession) { session in
            TVPhotoFullScreenViewer(
                photos: session.photos,
                initialIndex: session.startIndex,
                store: store
            )
        }
    }

    private var headerBar: some View {
        HStack(alignment: .bottom, spacing: 20) {
            TVPageHeading(
                title: "相册",
                subtitle: "Synology Photos · \(store.selectedSpace.title)（\(store.photos.count) 张）"
            )
            Spacer()
            if store.availableSpaces.count > 1 {
                ForEach(store.availableSpaces) { space in
                    TVHeaderActionButton(
                        title: space.title,
                        systemImage: store.selectedSpace == space ? "checkmark.circle.fill" : (space == .personal ? "person" : "person.2")
                    ) {
                        Task { await store.switchSpace(space) }
                    }
                    .accessibilityIdentifier("tv.photos.space.\(space.rawValue)")
                }
            }
            TVHeaderActionButton(title: "刷新", systemImage: "arrow.clockwise") {
                Task { await store.loadSpace(store.selectedSpace) }
            }
            .disabled(store.isLoading)
            .accessibilityIdentifier("tv.photos.refresh")
        }
        .focusSection()
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .photos:
            photosTimelineTab
        case .people:
            peopleTab
        case .locations:
            locationsTab
        case .folders:
            foldersTab
        }
    }

    private var photosTimelineTab: some View {
        let sections = store.sections(granularity: granularity)
        let flatPhotos = sections.flatMap(\.items)

        return VStack(alignment: .leading, spacing: 26) {
            HStack(spacing: 18) {
                ForEach(TVPhotoGranularity.allCases) { mode in
                    TVHeaderActionButton(
                        title: mode.title,
                        systemImage: granularity == mode ? "checkmark.circle.fill" : "calendar"
                    ) {
                        granularity = mode
                    }
                    .accessibilityIdentifier("tv.photos.granularity.\(mode.rawValue)")
                }

                if let person = store.selectedPersonFilter {
                    TVHeaderActionButton(title: "人物：\(store.displayName(for: person)) · 清除", systemImage: "xmark.circle") {
                        store.clearFilters()
                    }
                } else if let loc = store.selectedLocationFilter {
                    TVHeaderActionButton(title: "位置：\(loc) · 清除", systemImage: "xmark.circle") {
                        store.clearFilters()
                    }
                }

                Spacer()
                if !flatPhotos.isEmpty {
                    TVHeaderActionButton(title: "幻灯片播放", systemImage: "play.fill") {
                        viewerSession = TVPhotoViewerSession(photos: flatPhotos, startIndex: 0)
                    }
                    .accessibilityIdentifier("tv.photos.slideshow")
                }
            }
            .focusSection()

            if sections.isEmpty {
                Text("当前视图暂无照片。").font(TVType.body).foregroundStyle(TVTheme.note)
                    .padding(.vertical, 40)
            } else {
                LazyVStack(alignment: .leading, spacing: 30) {
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(section.title).font(TVType.section)
                                if let loc = section.locationSummary {
                                    Text("· \(loc)").font(TVType.caption).foregroundStyle(TVTheme.note)
                                }
                                Spacer()
                                Text("\(section.items.count) 张").font(TVType.caption).foregroundStyle(TVTheme.note)
                            }
                            LazyVGrid(columns: photoColumns, spacing: 22) {
                                ForEach(section.items) { photo in
                                    Button {
                                        let idx = flatPhotos.firstIndex(where: { $0.id == photo.id }) ?? 0
                                        viewerSession = TVPhotoViewerSession(photos: flatPhotos, startIndex: idx)
                                    } label: {
                                        TVPhotoGridTile(photo: photo, store: store)
                                    }
                                    .buttonStyle(TVTileStyle())
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var peopleTab: some View {
        VStack(alignment: .leading, spacing: 20) {
            if store.persons.isEmpty {
                Text("当前空间暂无 Synology Photos 服务端识别的人物。").font(TVType.body).foregroundStyle(TVTheme.note)
                    .padding(.vertical, 40)
            } else {
                LazyVGrid(columns: peopleColumns, spacing: 32) {
                    ForEach(store.persons) { person in
                        Button {
                            selectedTab = .photos
                            Task { await store.applyPersonFilter(person) }
                        } label: {
                            VStack(spacing: 14) {
                                TVPhotoPersonAvatar(person: person, store: store)
                                Text(store.displayName(for: person))
                                    .font(TVType.rowTitle)
                                    .lineLimit(1)
                                Text("\(person.itemCount) 张")
                                    .font(TVType.caption)
                                    .foregroundStyle(TVTheme.note)
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
            }
        }
    }

    private var locationsTab: some View {
        VStack(alignment: .leading, spacing: 20) {
            if store.locationGroups.isEmpty {
                Text("当前空间暂无地理定位信息。").font(TVType.body).foregroundStyle(TVTheme.note)
                    .padding(.vertical, 40)
            } else {
                LazyVGrid(columns: folderColumns, spacing: 26) {
                    ForEach(store.locationGroups) { group in
                        Button {
                            store.selectedPersonFilter = nil
                            store.selectedPersonPhotos = []
                            store.selectedLocationFilter = group.title
                            selectedTab = .photos
                        } label: {
                            VStack(alignment: .leading, spacing: 12) {
                                if let cover = group.items.first {
                                    TVPhotoGridTile(photo: cover, store: store, height: 190)
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(group.title).font(TVType.rowTitle).lineLimit(1)
                                    Text("\(group.items.count) 张照片").font(TVType.caption).foregroundStyle(TVTheme.note)
                                }
                                .padding(.horizontal, 14)
                                .padding(.bottom, 14)
                            }
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
            }
        }
    }

    private var foldersTab: some View {
        VStack(alignment: .leading, spacing: 24) {
            if !store.folderTrail.isEmpty {
                HStack(spacing: 16) {
                    TVHeaderActionButton(title: "返回上一级", systemImage: "chevron.left") {
                        Task { await store.navigateFolderUp() }
                    }
                    Text(store.folderTrail.map(\.name).joined(separator: " / "))
                        .font(TVType.caption)
                        .foregroundStyle(TVTheme.note)
                }
                .focusSection()
            }

            if store.isLoadingFolder {
                ProgressView("正在加载文件夹…")
            } else {
                if !store.folders.isEmpty {
                    LazyVGrid(columns: folderColumns, spacing: 24) {
                        ForEach(store.folders) { folder in
                            Button {
                                Task { await store.openFolder(folder) }
                            } label: {
                                TVFeatureTile(title: folder.name, subtitle: "文件夹", symbol: "folder.fill", compactHeight: true)
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }
                }

                if !store.folderPhotos.isEmpty {
                    Text("照片（\(store.folderPhotos.count)）").font(TVType.section)
                    LazyVGrid(columns: photoColumns, spacing: 22) {
                        ForEach(Array(store.folderPhotos.enumerated()), id: \.element.id) { idx, photo in
                            Button {
                                viewerSession = TVPhotoViewerSession(photos: store.folderPhotos, startIndex: idx)
                            } label: {
                                TVPhotoGridTile(photo: photo, store: store)
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }
                } else if store.folders.isEmpty {
                    Text("该目录为空。").font(TVType.body).foregroundStyle(TVTheme.note)
                }
            }
        }
    }
}

// MARK: - Grid Cells & Person Avatars

private struct TVPhotoGridTile: View {
    let photo: TVPhotoItem
    @ObservedObject var store: TVPhotosStore
    var height: CGFloat = 220
    @State private var image: UIImage?

    var body: some View {
        Color.primary.opacity(0.08)
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .overlay {
                if let img = image ?? store.cachedThumbnail(for: photo.id) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 36))
                        .foregroundStyle(TVTheme.note)
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .task(id: photo.id) {
                if image == nil {
                    image = await store.loadThumbnail(for: photo)
                }
            }
    }
}

private struct TVPhotoPersonAvatar: View {
    let person: TVPhotoPerson
    @ObservedObject var store: TVPhotosStore
    @State private var avatar: UIImage?

    var body: some View {
        ZStack {
            Circle().fill(Color.primary.opacity(0.08))
            if let avatar {
                Image(uiImage: avatar)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(TVTheme.note)
            }
        }
        .frame(width: 150, height: 150)
        .clipShape(Circle())
        .task(id: person.id) {
            if avatar == nil {
                avatar = await store.loadAvatar(for: person)
            }
        }
    }
}

// MARK: - Full-Screen Viewer with Siri Remote Navigation & Auto-Slideshow

private struct TVPhotoFullScreenViewer: View {
    let photos: [TVPhotoItem]
    let initialIndex: Int
    @ObservedObject var store: TVPhotosStore

    @Environment(\.dismiss) private var dismiss
    @State private var currentIndex: Int = 0
    @State private var currentImage: UIImage?
    @State private var isSlideshowRunning = false
    @State private var showOverlay = true
    @FocusState private var isStageFocused: Bool

    private var currentPhoto: TVPhotoItem? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let currentImage {
                Image(uiImage: currentImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
            } else {
                ProgressView()
                    .tint(.white)
            }

            if showOverlay, let photo = currentPhoto {
                VStack {
                    HStack {
                        if isSlideshowRunning {
                            Label("幻灯片播放中", systemImage: "play.circle.fill")
                                .font(TVType.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        Spacer()
                        Text("\(currentIndex + 1) / \(photos.count)")
                            .font(TVType.caption.monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .padding(48)

                    Spacer()

                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(photo.takenAt.formatted(date: .abbreviated, time: .shortened))
                                .font(TVType.section)
                                .foregroundStyle(.white)
                            HStack(spacing: 12) {
                                if let loc = photo.locationText, !loc.isEmpty {
                                    Text(loc)
                                }
                                Text(photo.filename)
                            }
                            .font(TVType.caption)
                            .foregroundStyle(.white.opacity(0.78))
                        }
                        Spacer()
                        Text("左右键切换 · 播放/暂停键开启幻灯片 · Menu 返回")
                            .font(TVType.micro)
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.horizontal, 56)
                    .padding(.vertical, 32)
                    .background(
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.72)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .environment(\.colorScheme, .dark)
            }
        }
        .focusable(true)
        .focused($isStageFocused)
        .onAppear {
            currentIndex = min(max(0, initialIndex), max(0, photos.count - 1))
            isStageFocused = true
        }
        .onMoveCommand { direction in
            switch direction {
            case .left:
                move(by: -1)
            case .right:
                move(by: 1)
            case .up, .down:
                withAnimation(.easeInOut(duration: 0.2)) {
                    showOverlay.toggle()
                }
            @unknown default:
                break
            }
        }
        .onPlayPauseCommand {
            isSlideshowRunning.toggle()
        }
        .onExitCommand {
            isSlideshowRunning = false
            dismiss()
        }
        .task(id: currentIndex) {
            guard let photo = currentPhoto else { return }
            if let thumb = store.cachedThumbnail(for: photo.id) {
                currentImage = thumb
            }
            if let full = await store.loadFullImage(for: photo) {
                currentImage = full
            }
        }
        .task(id: isSlideshowRunning) {
            guard isSlideshowRunning, photos.count > 1 else { return }
            while !Task.isCancelled && isSlideshowRunning {
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                guard !Task.isCancelled && isSlideshowRunning else { break }
                move(by: 1)
            }
        }
    }

    private func move(by delta: Int) {
        guard !photos.isEmpty else { return }
        let next = (currentIndex + delta + photos.count) % photos.count
        withAnimation(.easeInOut(duration: 0.2)) {
            currentIndex = next
        }
    }
}
