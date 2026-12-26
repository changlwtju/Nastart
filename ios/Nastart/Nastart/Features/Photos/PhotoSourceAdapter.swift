import Foundation
import CoreGraphics
import NetworkMedia

enum PhotoSourceAdapterError: LocalizedError {
    case unavailableSource
    case invalidImageURL
    case imageTooLarge
    case httpStatus(Int)
    case synologyAPIError(Int)

    var errorDescription: String? {
        switch self {
        case .unavailableSource:
            return "当前照片源不可用，请检查 NAS 或 SMB/WebDAV 连接状态。"
        case .invalidImageURL:
            return "无法生成该图片的访问地址。"
        case .imageTooLarge:
            return "图片体积超过单张加载上限。"
        case .httpStatus(let code):
            return "图片请求失败（HTTP \(code)）。"
        case .synologyAPIError(let code):
            return "Synology Photos 请求失败（错误码 \(code)）。"
        }
    }
}

private final class PhotoDSMTrustDelegate: NSObject, URLSessionDelegate, @unchecked Sendable {
    private let expectedHost: String
    private let allowsSelfSigned: Bool

    init(expectedHost: String, allowsSelfSigned: Bool) {
        self.expectedHost = expectedHost
        self.allowsSelfSigned = allowsSelfSigned
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        if let pinned = CertificatePinStore.shared.credential(
            for: challenge,
            expectedHost: expectedHost,
            context: TLSPinDiagnosticsContext(stage: "photo-download")
        ) {
            completionHandler(.useCredential, pinned)
            return
        }
        if allowsSelfSigned,
           challenge.protectionSpace.host.caseInsensitiveCompare(expectedHost) == .orderedSame {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }
}

private struct SynologyAPIProbeResult: Sendable {
    let hasPersonalPhotos: Bool
    let hasSharedPhotos: Bool
}

enum PhotoSourceAdapter {
    private static let ignoredDirectoryNames: Set<String> = [
        "@eadir", "#recycle", "#snapshot", ".trash", ".trashes", ".ds_store", "$recycle.bin"
    ]

    // MARK: - Auto-Discovery of Synology Photos + FileStation + SMB/WebDAV Sources

    @MainActor
    static func availableSources(
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async -> [PhotoSourceDescriptor] {
        var result: [PhotoSourceDescriptor] = []

        if let session = connection.dsmSession {
            let device = connection.connectedDevice
            let serverID = device?.id ?? dataStore.folderSourceID
            let serverTitle: String = {
                if let name = device?.name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return name
                }
                return "群晖 DSM"
            }()
            let hostSubtitle = session.baseURL.host ?? device?.subtitle ?? session.baseURL.absoluteString

            let probe = await probeSynologyPhotosAPIs(session: session)
            if probe.hasPersonalPhotos {
                result.append(
                    .synologyPhotos(
                        serverID: serverID,
                        space: .personal,
                        serverTitle: serverTitle,
                        subtitle: hostSubtitle,
                        usesAPI: true
                    )
                )
            }
            if probe.hasSharedPhotos {
                result.append(
                    .synologyPhotos(
                        serverID: serverID,
                        space: .shared,
                        serverTitle: serverTitle,
                        subtitle: hostSubtitle,
                        usesAPI: true
                    )
                )
            }

            // Fallback auto-discovery of standard Synology Photos directories on FileStation
            if !probe.hasPersonalPhotos && !probe.hasSharedPhotos {
                if await fileStationPathExists("/home/Photos", dataStore: dataStore, connection: connection) {
                    result.append(
                        .synologyPhotos(
                            serverID: serverID,
                            space: .personal,
                            serverTitle: serverTitle,
                            subtitle: hostSubtitle,
                            usesAPI: false
                        )
                    )
                }
                if await fileStationPathExists("/photo", dataStore: dataStore, connection: connection) {
                    result.append(
                        .synologyPhotos(
                            serverID: serverID,
                            space: .shared,
                            serverTitle: serverTitle,
                            subtitle: hostSubtitle,
                            usesAPI: false
                        )
                    )
                }
            }

            // Also keep full DSM FileStation root as a secondary option in the switcher
            result.append(
                .dsm(
                    serverID: serverID,
                    title: "\(serverTitle) · 全部文件",
                    subtitle: hostSubtitle,
                    rootPath: "/"
                )
            )
        }

        let networkConnections = await NetworkPhotoBridge.savedConnections()
        for netConn in networkConnections {
            let kind: PhotoSourceKind = netConn.protocolKind == .smb ? .smb : .webdav
            result.append(
                .network(
                    connectionID: netConn.id,
                    kind: kind,
                    title: netConn.name,
                    subtitle: netConn.address,
                    rootPath: "/"
                )
            )
        }

        return result
    }

    @MainActor
    private static func fileStationPathExists(
        _ path: String,
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async -> Bool {
        (try? await dataStore.loadFolderListing(path: path, forceRefresh: false, using: connection)) != nil
    }

    private static func probeSynologyPhotosAPIs(session: DSMSession) async -> SynologyAPIProbeResult {
        guard let json = try? await performDSMJSONRequest(
            session: session,
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.API.Info"),
                URLQueryItem(name: "version", value: "1"),
                URLQueryItem(name: "method", value: "query"),
                URLQueryItem(
                    name: "query",
                    value: "SYNO.Foto.Browse.Item,SYNO.Foto.Browse.Folder,SYNO.FotoTeam.Browse.Item,SYNO.FotoTeam.Browse.Folder"
                )
            ],
            timeout: 8
        ),
        let data = json["data"] as? [String: Any] else {
            return SynologyAPIProbeResult(hasPersonalPhotos: false, hasSharedPhotos: false)
        }

        let hasPersonal = data["SYNO.Foto.Browse.Item"] != nil
        let hasShared = data["SYNO.FotoTeam.Browse.Item"] != nil
        return SynologyAPIProbeResult(hasPersonalPhotos: hasPersonal, hasSharedPhotos: hasShared)
    }

    // MARK: - Folder Listing

    static func listFolder(
        source: PhotoSourceDescriptor,
        path: String,
        synologyFolderID: Int? = nil,
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async throws -> (folders: [PhotoFolderItem], photos: [PhotoAssetItem]) {
        if let space = source.kind.synologySpace, source.usesSynologyPhotosAPI {
            if let session = await MainActor.run(body: { connection.dsmSession }) {
                do {
                    return try await listSynologyPhotosFolder(
                        session: session,
                        source: source,
                        space: space,
                        folderID: synologyFolderID,
                        displayPath: path
                    )
                } catch {
                    // Fall back seamlessly to FileStation if Foto folder API rejects this account.
                    let fallbackPath = (path == "/" || path.isEmpty) ? space.defaultFileStationRoot : path
                    return try await listFileStationFolder(
                        source: source,
                        path: fallbackPath,
                        dataStore: dataStore,
                        connection: connection
                    )
                }
            }
        }

        switch source.kind {
        case .dsm, .synologyPhotosPersonal, .synologyPhotosShared:
            return try await listFileStationFolder(
                source: source,
                path: path,
                dataStore: dataStore,
                connection: connection
            )

        case .smb, .webdav:
            guard let connectionID = source.networkConnectionID else {
                throw PhotoSourceAdapterError.unavailableSource
            }
            let entries = try await NetworkPhotoBridge.listDirectory(connectionID: connectionID, path: path)
            var folders: [PhotoFolderItem] = []
            var photos: [PhotoAssetItem] = []
            for entry in entries {
                let displayPath = "/" + entry.path.displayPath
                let name = entry.path.name
                if entry.isDirectory {
                    guard !shouldIgnoreDirectory(name) else { continue }
                    folders.append(
                        PhotoFolderItem(
                            sourceID: source.id,
                            path: displayPath,
                            name: name,
                            modifiedAt: parseRemoteModifiedDate(entry.modified)
                        )
                    )
                } else if PhotoImageSupport.isImageFileName(name) {
                    photos.append(
                        PhotoAssetItem(
                            sourceID: source.id,
                            sourceKind: source.kind,
                            path: displayPath,
                            name: name,
                            size: entry.size ?? 0,
                            modifiedAt: parseRemoteModifiedDate(entry.modified) ?? Date()
                        )
                    )
                }
            }
            folders.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            photos.sort { $0.effectiveDate > $1.effectiveDate }
            return (folders, photos)
        }
    }

    private static func listFileStationFolder(
        source: PhotoSourceDescriptor,
        path: String,
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async throws -> (folders: [PhotoFolderItem], photos: [PhotoAssetItem]) {
        let normalized = path.isEmpty ? "/" : path
        let listing = try await dataStore.loadFolderListing(
            path: normalized,
            forceRefresh: false,
            using: connection
        )
        var folders: [PhotoFolderItem] = []
        var photos: [PhotoAssetItem] = []
        for item in listing.items {
            if item.isFolder {
                guard !shouldIgnoreDirectory(item.name) else { continue }
                folders.append(
                    PhotoFolderItem(
                        sourceID: source.id,
                        path: item.path,
                        name: item.name,
                        modifiedAt: item.modifiedAt
                    )
                )
            } else if PhotoImageSupport.isImageFileName(item.name) {
                photos.append(
                    PhotoAssetItem(
                        sourceID: source.id,
                        sourceKind: source.kind,
                        path: item.path,
                        name: item.name,
                        size: item.sizeBytes ?? 0,
                        modifiedAt: item.modifiedAt ?? Date()
                    )
                )
            }
        }
        folders.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        photos.sort { $0.effectiveDate > $1.effectiveDate }
        return (folders, photos)
    }

    // MARK: - Timeline Scanning (Native Synology Photos Auto-Index + FileStation/SMB/WebDAV Scan)

    static func scanPhotos(
        source: PhotoSourceDescriptor,
        rootPath: String,
        maxDepth: Int = 4,
        maxDirectories: Int = 120,
        maxPhotos: Int = 20_000,
        dataStore: AppDataStore,
        connection: NASConnectionStore,
        onBatch: (@MainActor ([PhotoAssetItem]) -> Void)? = nil
    ) async throws -> [PhotoAssetItem] {
        if let space = source.kind.synologySpace, source.usesSynologyPhotosAPI {
            if let session = await MainActor.run(body: { connection.dsmSession }) {
                do {
                    return try await fetchSynologyPhotosTimeline(
                        session: session,
                        source: source,
                        space: space,
                        maxPhotos: maxPhotos,
                        onBatch: onBatch
                    )
                } catch {
                    // Fall back to FileStation default space root if Foto API is unavailable for this account.
                    return try await scanDirectoryPhotos(
                        source: source,
                        rootPath: space.defaultFileStationRoot,
                        maxDepth: maxDepth,
                        maxDirectories: maxDirectories,
                        maxPhotos: min(maxPhotos, 2_000),
                        dataStore: dataStore,
                        connection: connection
                    )
                }
            }
        }

        return try await scanDirectoryPhotos(
            source: source,
            rootPath: rootPath,
            maxDepth: maxDepth,
            maxDirectories: maxDirectories,
            maxPhotos: min(maxPhotos, 2_000),
            dataStore: dataStore,
            connection: connection
        )
    }

    private static func scanDirectoryPhotos(
        source: PhotoSourceDescriptor,
        rootPath: String,
        maxDepth: Int,
        maxDirectories: Int,
        maxPhotos: Int,
        dataStore: AppDataStore,
        connection: NASConnectionStore
    ) async throws -> [PhotoAssetItem] {
        var collected: [PhotoAssetItem] = []
        var seenPhotoIDs = Set<String>()
        var queue: [(path: String, depth: Int)] = [(rootPath.isEmpty ? "/" : rootPath, 0)]
        var visitedDirs = 0

        while !queue.isEmpty && visitedDirs < maxDirectories && collected.count < maxPhotos {
            try Task.checkCancellation()
            let (currentPath, depth) = queue.removeFirst()
            visitedDirs += 1

            let listing: (folders: [PhotoFolderItem], photos: [PhotoAssetItem])
            do {
                listing = try await listFolder(
                    source: source,
                    path: currentPath,
                    dataStore: dataStore,
                    connection: connection
                )
            } catch {
                if visitedDirs == 1 {
                    throw error
                }
                continue
            }

            for photo in listing.photos {
                if seenPhotoIDs.insert(photo.id).inserted {
                    collected.append(photo)
                    if collected.count >= maxPhotos { break }
                }
            }

            if depth < maxDepth {
                for folder in listing.folders {
                    queue.append((folder.path, depth + 1))
                }
            }
        }

        return collected.sorted { $0.effectiveDate > $1.effectiveDate }
    }

    // MARK: - Synology Photos Native WebAPI

    private static func fetchSynologyPhotosTimeline(
        session: DSMSession,
        source: PhotoSourceDescriptor,
        space: SynologyPhotoSpace,
        maxPhotos: Int,
        onBatch: (@MainActor ([PhotoAssetItem]) -> Void)? = nil
    ) async throws -> [PhotoAssetItem] {
        var collected: [PhotoAssetItem] = []
        var seenIDs = Set<String>()
        var offset = 0
        let pageSize = min(500, maxPhotos)

        while collected.count < maxPhotos {
            try Task.checkCancellation()
            let json = try await requestSynologyBrowseItems(
                session: session,
                space: space,
                folderID: nil,
                offset: offset,
                limit: pageSize
            )
            let dataObj = json["data"] as? [String: Any]
            let list = dataObj?["list"] as? [[String: Any]] ?? []
            if list.isEmpty { break }

            for raw in list {
                if let asset = parseSynologyPhotoItem(raw, source: source, space: space, folderDisplayPath: "/"),
                   seenIDs.insert(asset.id).inserted {
                    collected.append(asset)
                    if collected.count >= maxPhotos { break }
                }
            }

            if let onBatch {
                let snapshot = collected.sorted { $0.effectiveDate > $1.effectiveDate }
                await onBatch(snapshot)
            }

            if list.count < pageSize { break }
            offset += list.count
        }

        return collected.sorted { $0.effectiveDate > $1.effectiveDate }
    }

    // MARK: - Synology Photos Server-Side People (SYNO.Foto.Browse.Person / SYNO.FotoTeam.Browse.Person)

    static func listSynologyPersons(
        source: PhotoSourceDescriptor,
        connection: NASConnectionStore,
        limit: Int = 200
    ) async throws -> [SynologyPersonItem] {
        guard let space = source.kind.synologySpace,
              source.usesSynologyPhotosAPI,
              let session = await MainActor.run(body: { connection.dsmSession }) else {
            return []
        }

        let attempts: [(version: String, additional: String?)] = [
            ("1", "[\"thumbnail\"]"),
            ("2", "[\"thumbnail\"]"),
            ("1", nil),
            ("2", nil)
        ]

        var json: [String: Any]?
        var lastError: Error = PhotoSourceAdapterError.invalidImageURL
        for attempt in attempts {
            var items: [URLQueryItem] = [
                URLQueryItem(name: "api", value: space.browsePersonAPI),
                URLQueryItem(name: "version", value: attempt.version),
                URLQueryItem(name: "method", value: "list"),
                URLQueryItem(name: "offset", value: "0"),
                URLQueryItem(name: "limit", value: "\(limit)"),
                URLQueryItem(name: "show_more", value: "true")
            ]
            if let additional = attempt.additional {
                items.append(URLQueryItem(name: "additional", value: additional))
            }
            do {
                json = try await performDSMJSONRequest(session: session, queryItems: items, timeout: 15)
                break
            } catch {
                lastError = error
            }
        }
        guard let json else { throw lastError }

        let list = (json["data"] as? [String: Any])?["list"] as? [[String: Any]] ?? []
        var persons: [SynologyPersonItem] = []
        for raw in list {
            guard let personID = raw["id"] as? Int else { continue }
            if let show = raw["show"] as? Bool, !show { continue }
            let name = raw["name"] as? String
            let itemCount = (raw["item_count"] as? Int) ?? 0
            let additional = raw["additional"] as? [String: Any]
            let thumb = additional?["thumbnail"] as? [String: Any]
            let cacheKey = (thumb?["cache_key"] as? String) ?? (raw["cache_key"] as? String)
            let coverID = raw["cover_id"] as? Int
            persons.append(
                SynologyPersonItem(
                    sourceID: source.id,
                    personID: personID,
                    space: space,
                    name: name,
                    itemCount: itemCount,
                    cacheKey: cacheKey,
                    coverID: coverID
                )
            )
        }
        return persons.sorted { lhs, rhs in
            if lhs.itemCount != rhs.itemCount { return lhs.itemCount > rhs.itemCount }
            return (lhs.trimmedName ?? "") < (rhs.trimmedName ?? "")
        }
    }

    static func listSynologyPersonPhotos(
        source: PhotoSourceDescriptor,
        personID: Int,
        connection: NASConnectionStore,
        maxPhotos: Int = 2_000
    ) async throws -> [PhotoAssetItem] {
        guard let space = source.kind.synologySpace,
              source.usesSynologyPhotosAPI,
              let session = await MainActor.run(body: { connection.dsmSession }) else {
            return []
        }

        var collected: [PhotoAssetItem] = []
        var seenIDs = Set<String>()
        var offset = 0
        let pageSize = min(500, maxPhotos)

        while collected.count < maxPhotos {
            try Task.checkCancellation()
            let json = try await requestSynologyBrowseItems(
                session: session,
                space: space,
                folderID: nil,
                personID: personID,
                offset: offset,
                limit: pageSize
            )
            let list = (json["data"] as? [String: Any])?["list"] as? [[String: Any]] ?? []
            if list.isEmpty { break }

            for raw in list {
                if let asset = parseSynologyPhotoItem(raw, source: source, space: space, folderDisplayPath: "/"),
                   seenIDs.insert(asset.id).inserted {
                    collected.append(asset)
                    if collected.count >= maxPhotos { break }
                }
            }
            if list.count < pageSize { break }
            offset += list.count
        }
        return collected.sorted { $0.effectiveDate > $1.effectiveDate }
    }

    static func loadSynologyPersonAvatar(
        person: SynologyPersonItem,
        connection: NASConnectionStore,
        maxPixelSize: Int = 360
    ) async -> CGImage? {
        guard let session = await MainActor.run(body: { connection.dsmSession }) else {
            return nil
        }
        for size in ["m", "sm"] {
            for version in ["1", "2"] {
                var items: [URLQueryItem] = [
                    URLQueryItem(name: "api", value: person.space.thumbnailAPI),
                    URLQueryItem(name: "version", value: version),
                    URLQueryItem(name: "method", value: "get"),
                    URLQueryItem(name: "id", value: "\(person.personID)"),
                    URLQueryItem(name: "type", value: "person"),
                    URLQueryItem(name: "size", value: size)
                ]
                if let cacheKey = person.cacheKey, !cacheKey.isEmpty {
                    items.append(URLQueryItem(name: "cache_key", value: cacheKey))
                }
                if let data = try? await performDSMRawRequest(
                    session: session,
                    queryItems: items,
                    timeout: 15,
                    maxBytes: 6 * 1024 * 1024
                ), !data.isEmpty, data.first != UInt8(ascii: "{"),
                   let image = PhotoVisionIndexer.downsampleCGImage(from: data, maxPixelSize: maxPixelSize) {
                    return image
                }
            }
        }
        return nil
    }

    static func renameSynologyPerson(
        person: SynologyPersonItem,
        name: String,
        connection: NASConnectionStore
    ) async throws {
        guard let session = await MainActor.run(body: { connection.dsmSession }) else {
            throw PhotoSourceAdapterError.unavailableSource
        }
        var lastError: Error = PhotoSourceAdapterError.invalidImageURL
        for version in ["1", "2"] {
            do {
                _ = try await performDSMJSONRequest(
                    session: session,
                    queryItems: [
                        URLQueryItem(name: "api", value: person.space.browsePersonAPI),
                        URLQueryItem(name: "version", value: version),
                        URLQueryItem(name: "method", value: "set"),
                        URLQueryItem(name: "id", value: "\(person.personID)"),
                        URLQueryItem(name: "name", value: name)
                    ],
                    timeout: 12
                )
                return
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private static func requestSynologyBrowseItems(
        session: DSMSession,
        space: SynologyPhotoSpace,
        folderID: Int?,
        personID: Int? = nil,
        offset: Int,
        limit: Int
    ) async throws -> [String: Any] {
        let attempts: [(version: String, additional: String)] = [
            ("1", "[\"thumbnail\",\"address\",\"resolution\"]"),
            ("1", "[\"thumbnail\",\"resolution\"]"),
            ("2", "[\"thumbnail\",\"address\",\"resolution\"]"),
            ("2", "[\"thumbnail\",\"resolution\"]")
        ]
        var lastError: Error = PhotoSourceAdapterError.invalidImageURL
        for attempt in attempts {
            var items: [URLQueryItem] = [
                URLQueryItem(name: "api", value: space.browseItemAPI),
                URLQueryItem(name: "version", value: attempt.version),
                URLQueryItem(name: "method", value: "list"),
                URLQueryItem(name: "offset", value: "\(offset)"),
                URLQueryItem(name: "limit", value: "\(limit)"),
                URLQueryItem(name: "type", value: "photo"),
                URLQueryItem(name: "additional", value: attempt.additional)
            ]
            if let folderID {
                items.append(URLQueryItem(name: "folder_id", value: "\(folderID)"))
            }
            if let personID {
                items.append(URLQueryItem(name: "person_id", value: "\(personID)"))
            }
            do {
                return try await performDSMJSONRequest(session: session, queryItems: items, timeout: 20)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private static func listSynologyPhotosFolder(
        session: DSMSession,
        source: PhotoSourceDescriptor,
        space: SynologyPhotoSpace,
        folderID: Int?,
        displayPath: String
    ) async throws -> (folders: [PhotoFolderItem], photos: [PhotoAssetItem]) {
        var folderQuery: [URLQueryItem] = [
            URLQueryItem(name: "api", value: space.browseFolderAPI),
            URLQueryItem(name: "version", value: "1"),
            URLQueryItem(name: "method", value: "list"),
            URLQueryItem(name: "offset", value: "0"),
            URLQueryItem(name: "limit", value: "200")
        ]
        if let folderID {
            folderQuery.append(URLQueryItem(name: "id", value: "\(folderID)"))
        }

        let folderJSON = try await performDSMJSONRequest(session: session, queryItems: folderQuery, timeout: 15)
        let folderList = (folderJSON["data"] as? [String: Any])?["list"] as? [[String: Any]] ?? []

        var folders: [PhotoFolderItem] = []
        for raw in folderList {
            guard let id = raw["id"] as? Int,
                  let rawName = raw["name"] as? String else { continue }
            let trimmed = rawName.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let displayName = (trimmed as NSString).lastPathComponent
            guard !shouldIgnoreDirectory(displayName) else { continue }
            let fullPath = rawName.hasPrefix("/") ? rawName : (displayPath == "/" ? "/\(displayName)" : "\(displayPath)/\(displayName)")
            folders.append(
                PhotoFolderItem(
                    sourceID: source.id,
                    path: fullPath,
                    name: displayName,
                    modifiedAt: nil,
                    synologyFolderID: id
                )
            )
        }
        folders.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        var photos: [PhotoAssetItem] = []
        if let folderID {
            let itemJSON = try await requestSynologyBrowseItems(
                session: session,
                space: space,
                folderID: folderID,
                offset: 0,
                limit: 300
            )
            let itemList = (itemJSON["data"] as? [String: Any])?["list"] as? [[String: Any]] ?? []
            for raw in itemList {
                if let asset = parseSynologyPhotoItem(raw, source: source, space: space, folderDisplayPath: displayPath) {
                    photos.append(asset)
                }
            }
            photos.sort { $0.effectiveDate > $1.effectiveDate }
        }

        return (folders, photos)
    }

    private static func parseSynologyPhotoItem(
        _ raw: [String: Any],
        source: PhotoSourceDescriptor,
        space: SynologyPhotoSpace,
        folderDisplayPath: String
    ) -> PhotoAssetItem? {
        guard let itemID = raw["id"] as? Int,
              let filename = raw["filename"] as? String else {
            return nil
        }
        if let type = raw["type"] as? String, type.lowercased() != "photo" {
            return nil
        }
        let size = (raw["filesize"] as? Int64) ?? Int64(raw["filesize"] as? Int ?? 0)
        let timeUnix: Double = {
            if let num = raw["time"] as? NSNumber { return num.doubleValue }
            if let str = raw["time"] as? String, let val = Double(str) { return val }
            return 0
        }()
        let takenDate = timeUnix > 0 ? Date(timeIntervalSince1970: timeUnix) : Date()

        let additional = raw["additional"] as? [String: Any]
        let thumb = additional?["thumbnail"] as? [String: Any]
        let cacheKey = thumb?["cache_key"] as? String
        let unitID = (thumb?["unit_id"] as? Int) ?? itemID
        let locationText = parseSynologyAddress(additional?["address"] as? [String: Any])

        let folderID = raw["folder_id"] as? Int
        let basePrefix = folderDisplayPath == "/" ? "\(space.defaultFileStationRoot)/\(folderID ?? 0)" : folderDisplayPath
        let syntheticPath = "\(basePrefix)/\(filename)"

        return PhotoAssetItem(
            sourceID: source.id,
            sourceKind: source.kind,
            path: syntheticPath,
            name: filename,
            size: size,
            modifiedAt: takenDate,
            takenAt: takenDate,
            locationText: locationText,
            synologyItemID: unitID,
            synologyCacheKey: cacheKey,
            synologySpace: space
        )
    }

    private static func parseSynologyAddress(_ address: [String: Any]?) -> String? {
        guard let address else { return nil }
        let candidates = [
            address["district"] as? String,
            address["city"] as? String,
            address["county"] as? String,
            address["state"] as? String,
            address["country"] as? String
        ].compactMap { raw -> String? in
            guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !trimmed.isEmpty else { return nil }
            return trimmed
        }
        guard !candidates.isEmpty else { return nil }
        var unique: [String] = []
        var seen = Set<String>()
        for part in candidates {
            if seen.insert(part).inserted {
                unique.append(part)
                if unique.count == 2 { break }
            }
        }
        return unique.joined(separator: " · ")
    }

    // MARK: - Image & Thumbnail Loading

    static func loadImageData(
        for photo: PhotoAssetItem,
        source: PhotoSourceDescriptor,
        connection: NASConnectionStore,
        preferHighResThumbnail: Bool = false,
        preferMediumThumbnail: Bool = false,
        maxBytes: Int = 24 * 1024 * 1024
    ) async throws -> Data {
        if let itemID = photo.synologyItemID,
           let space = photo.synologySpace ?? source.kind.synologySpace {
            guard let session = await MainActor.run(body: { connection.dsmSession }) else {
                throw PhotoSourceAdapterError.unavailableSource
            }
            if preferMediumThumbnail, let cacheKey = photo.synologyCacheKey {
                if let mData = try? await fetchSynologyPhotoThumbnailData(
                    session: session,
                    space: space,
                    itemID: itemID,
                    cacheKey: cacheKey,
                    size: "m"
                ), !mData.isEmpty {
                    return mData
                }
            }
            if preferHighResThumbnail, let cacheKey = photo.synologyCacheKey {
                if let xlData = try? await fetchSynologyPhotoThumbnailData(
                    session: session,
                    space: space,
                    itemID: itemID,
                    cacheKey: cacheKey,
                    size: "xl"
                ), !xlData.isEmpty {
                    return xlData
                }
            }
            // Full original download via SYNO.Foto.Download / SYNO.FotoTeam.Download
            for version in ["2", "1"] {
                if let original = try? await performDSMRawRequest(
                    session: session,
                    queryItems: [
                        URLQueryItem(name: "api", value: space.downloadAPI),
                        URLQueryItem(name: "version", value: version),
                        URLQueryItem(name: "method", value: "download"),
                        URLQueryItem(name: "unit_id", value: "[\(itemID)]")
                    ],
                    timeout: 35,
                    maxBytes: maxBytes
                ), !original.isEmpty, original.first != UInt8(ascii: "{") {
                    return original
                }
            }
            // Fallback to xl thumbnail if original download is restricted
            if let cacheKey = photo.synologyCacheKey {
                return try await fetchSynologyPhotoThumbnailData(
                    session: session,
                    space: space,
                    itemID: itemID,
                    cacheKey: cacheKey,
                    size: "xl"
                )
            }
            throw PhotoSourceAdapterError.invalidImageURL
        }

        switch source.kind {
        case .dsm, .synologyPhotosPersonal, .synologyPhotosShared:
            let sessionInfo: (URL?, String, Bool)? = await MainActor.run {
                guard let session = connection.dsmSession else { return nil }
                return (
                    session.fileStationOpenURL(path: photo.path),
                    session.baseURL.host ?? "",
                    session.allowsSelfSignedCertificates
                )
            }
            guard let (openURL, host, allowsSelfSigned) = sessionInfo else {
                throw PhotoSourceAdapterError.unavailableSource
            }
            guard let url = openURL else {
                throw PhotoSourceAdapterError.invalidImageURL
            }
            return try await fetchURLData(
                url: url,
                host: host,
                allowsSelfSigned: allowsSelfSigned,
                timeout: 30,
                maxBytes: maxBytes
            )

        case .smb, .webdav:
            guard let connectionID = source.networkConnectionID else {
                throw PhotoSourceAdapterError.unavailableSource
            }
            return try await NetworkPhotoBridge.readImageData(
                connectionID: connectionID,
                path: photo.path,
                maxBytes: maxBytes
            )
        }
    }

    static func loadThumbnail(
        for photo: PhotoAssetItem,
        source: PhotoSourceDescriptor,
        dataStore: AppDataStore,
        connection: NASConnectionStore,
        maxPixelSize: Int = 360
    ) async -> CGImage? {
        if let itemID = photo.synologyItemID,
           let cacheKey = photo.synologyCacheKey,
           let space = photo.synologySpace ?? source.kind.synologySpace,
           let session = await MainActor.run(body: { connection.dsmSession }) {
            let sizeParam = maxPixelSize >= 900 ? "xl" : (maxPixelSize > 480 ? "m" : "sm")
            if let data = try? await fetchSynologyPhotoThumbnailData(
                session: session,
                space: space,
                itemID: itemID,
                cacheKey: cacheKey,
                size: sizeParam
            ),
            let image = PhotoVisionIndexer.downsampleCGImage(from: data, maxPixelSize: maxPixelSize) {
                return image
            }
        }

        if photo.synologyItemID == nil && (source.kind == .dsm || source.kind.isSynologyPhotos) {
            let folderSourceID = await MainActor.run { dataStore.folderSourceID }
            let fileItem = FileItem(
                id: UUID(),
                name: photo.name,
                subtitle: photo.folderPath,
                path: photo.path,
                kind: .image,
                sizeText: nil,
                children: [],
                sizeBytes: photo.size,
                modifiedAt: photo.modifiedAt
            )
            if let cachedOrThumb = await dataStore.loadFileThumbnail(fileItem, sourceID: folderSourceID) {
                return cachedOrThumb
            }
        }

        guard let data = try? await loadImageData(
            for: photo,
            source: source,
            connection: connection,
            preferHighResThumbnail: true,
            maxBytes: 18 * 1024 * 1024
        ) else {
            return nil
        }
        return PhotoVisionIndexer.downsampleCGImage(from: data, maxPixelSize: maxPixelSize)
    }

    private static func fetchSynologyPhotoThumbnailData(
        session: DSMSession,
        space: SynologyPhotoSpace,
        itemID: Int,
        cacheKey: String,
        size: String
    ) async throws -> Data {
        var lastError: Error = PhotoSourceAdapterError.invalidImageURL
        for version in ["1", "2"] {
            do {
                let data = try await performDSMRawRequest(
                    session: session,
                    queryItems: [
                        URLQueryItem(name: "api", value: space.thumbnailAPI),
                        URLQueryItem(name: "version", value: version),
                        URLQueryItem(name: "method", value: "get"),
                        URLQueryItem(name: "id", value: "\(itemID)"),
                        URLQueryItem(name: "cache_key", value: cacheKey),
                        URLQueryItem(name: "type", value: "unit"),
                        URLQueryItem(name: "size", value: size)
                    ],
                    timeout: 20,
                    maxBytes: 12 * 1024 * 1024
                )
                if !data.isEmpty, data.first != UInt8(ascii: "{") {
                    return data
                }
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    // MARK: - Low-Level DSM Request Helpers

    private static func buildEntryURL(session: DSMSession, queryItems: [URLQueryItem]) -> URL? {
        guard let base = DSMURLBuilder.url(baseURL: session.baseURL, appending: "/webapi/entry.cgi"),
              var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            return nil
        }
        var items = queryItems
        items.append(URLQueryItem(name: "_sid", value: session.sid))
        components.percentEncodedQuery = DSMURLBuilder.formEncodedQuery(items)
        return components.url
    }

    private static func performDSMJSONRequest(
        session: DSMSession,
        queryItems: [URLQueryItem],
        timeout: TimeInterval
    ) async throws -> [String: Any] {
        guard let url = buildEntryURL(session: session, queryItems: queryItems) else {
            throw PhotoSourceAdapterError.invalidImageURL
        }
        let data = try await fetchURLData(
            url: url,
            host: session.baseURL.host ?? "",
            allowsSelfSigned: session.allowsSelfSignedCertificates,
            timeout: timeout,
            maxBytes: 8 * 1024 * 1024
        )
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PhotoSourceAdapterError.invalidImageURL
        }
        if let success = object["success"] as? Bool, !success {
            let code = (object["error"] as? [String: Any])?["code"] as? Int ?? -1
            throw PhotoSourceAdapterError.synologyAPIError(code)
        }
        return object
    }

    private static func performDSMRawRequest(
        session: DSMSession,
        queryItems: [URLQueryItem],
        timeout: TimeInterval,
        maxBytes: Int
    ) async throws -> Data {
        guard let url = buildEntryURL(session: session, queryItems: queryItems) else {
            throw PhotoSourceAdapterError.invalidImageURL
        }
        return try await fetchURLData(
            url: url,
            host: session.baseURL.host ?? "",
            allowsSelfSigned: session.allowsSelfSignedCertificates,
            timeout: timeout,
            maxBytes: maxBytes
        )
    }

    private static func fetchURLData(
        url: URL,
        host: String,
        allowsSelfSigned: Bool,
        timeout: TimeInterval,
        maxBytes: Int
    ) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = max(timeout + 15, 30)
        let delegate = PhotoDSMTrustDelegate(expectedHost: host, allowsSelfSigned: allowsSelfSigned)
        let urlSession = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { urlSession.finishTasksAndInvalidate() }

        let (data, response) = try await urlSession.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw PhotoSourceAdapterError.httpStatus(http.statusCode)
        }
        guard data.count <= maxBytes else {
            throw PhotoSourceAdapterError.imageTooLarge
        }
        return data
    }

    private static func shouldIgnoreDirectory(_ name: String) -> Bool {
        let lower = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower.isEmpty || lower.hasPrefix(".") || ignoredDirectoryNames.contains(lower)
    }

    private static let modifiedDateFormatterLock = NSLock()
    private static let rfc1123DateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()
    private static let iso8601ModifiedDateFormatter = ISO8601DateFormatter()

    private static func parseRemoteModifiedDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        if let unix = Double(raw), unix > 0 {
            return Date(timeIntervalSince1970: unix)
        }
        modifiedDateFormatterLock.lock()
        defer { modifiedDateFormatterLock.unlock() }
        if let date = rfc1123DateFormatter.date(from: raw) {
            return date
        }
        return iso8601ModifiedDateFormatter.date(from: raw)
    }
}
