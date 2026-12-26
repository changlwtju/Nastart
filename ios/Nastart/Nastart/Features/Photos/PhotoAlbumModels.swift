import Foundation
import CoreGraphics

enum SynologyPhotoSpace: String, Codable, Hashable, Sendable {
    case personal
    case shared

    var displayTitle: String {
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

    var thumbnailAPI: String {
        switch self {
        case .personal: return "SYNO.Foto.Thumbnail"
        case .shared: return "SYNO.FotoTeam.Thumbnail"
        }
    }

    var downloadAPI: String {
        switch self {
        case .personal: return "SYNO.Foto.Download"
        case .shared: return "SYNO.FotoTeam.Download"
        }
    }

    var browsePersonAPI: String {
        switch self {
        case .personal: return "SYNO.Foto.Browse.Person"
        case .shared: return "SYNO.FotoTeam.Browse.Person"
        }
    }

    var defaultFileStationRoot: String {
        switch self {
        case .personal: return "/home/Photos"
        case .shared: return "/photo"
        }
    }
}

struct SynologyPersonItem: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let sourceID: String
    let personID: Int
    let space: SynologyPhotoSpace
    var name: String?
    let itemCount: Int
    let cacheKey: String?
    let coverID: Int?

    var trimmedName: String? {
        guard let name else { return nil }
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    init(
        sourceID: String,
        personID: Int,
        space: SynologyPhotoSpace,
        name: String?,
        itemCount: Int,
        cacheKey: String?,
        coverID: Int? = nil
    ) {
        self.id = "syno-person:\(sourceID)::\(personID)"
        self.sourceID = sourceID
        self.personID = personID
        self.space = space
        self.name = name
        self.itemCount = itemCount
        self.cacheKey = cacheKey
        self.coverID = coverID
    }
}

enum PhotoSourceKind: String, Codable, Hashable, Sendable, CaseIterable {
    case synologyPhotosPersonal
    case synologyPhotosShared
    case dsm
    case smb
    case webdav

    var displayLabel: String {
        switch self {
        case .synologyPhotosPersonal: return "个人空间"
        case .synologyPhotosShared: return "共享空间"
        case .dsm: return "DSM 文件"
        case .smb: return "SMB"
        case .webdav: return "WebDAV"
        }
    }

    var symbolName: String {
        switch self {
        case .synologyPhotosPersonal: return "person.crop.rectangle.stack"
        case .synologyPhotosShared: return "person.2.crop.square.stack"
        case .dsm: return "externaldrive.connected.to.line.below"
        case .smb: return "server.rack"
        case .webdav: return "globe"
        }
    }

    var synologySpace: SynologyPhotoSpace? {
        switch self {
        case .synologyPhotosPersonal: return .personal
        case .synologyPhotosShared: return .shared
        default: return nil
        }
    }

    var isSynologyPhotos: Bool {
        synologySpace != nil
    }
}

struct PhotoSourceDescriptor: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let kind: PhotoSourceKind
    let title: String
    let subtitle: String
    let rootPath: String
    let dsmServerID: UUID?
    let networkConnectionID: UUID?
    let usesSynologyPhotosAPI: Bool

    init(
        id: String,
        kind: PhotoSourceKind,
        title: String,
        subtitle: String,
        rootPath: String,
        dsmServerID: UUID?,
        networkConnectionID: UUID?,
        usesSynologyPhotosAPI: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.rootPath = rootPath
        self.dsmServerID = dsmServerID
        self.networkConnectionID = networkConnectionID
        self.usesSynologyPhotosAPI = usesSynologyPhotosAPI
    }

    static func synologyPhotos(
        serverID: UUID,
        space: SynologyPhotoSpace,
        serverTitle: String,
        subtitle: String,
        usesAPI: Bool
    ) -> PhotoSourceDescriptor {
        let kind: PhotoSourceKind = space == .personal ? .synologyPhotosPersonal : .synologyPhotosShared
        return PhotoSourceDescriptor(
            id: "syno-photos:\(space.rawValue):\(serverID.uuidString)",
            kind: kind,
            title: space.displayTitle,
            subtitle: usesAPI ? "\(serverTitle) · Synology Photos 已自动同步" : "\(serverTitle) · \(space.defaultFileStationRoot)",
            rootPath: usesAPI ? "/" : space.defaultFileStationRoot,
            dsmServerID: serverID,
            networkConnectionID: nil,
            usesSynologyPhotosAPI: usesAPI
        )
    }

    static func dsm(serverID: UUID, title: String, subtitle: String, rootPath: String = "/") -> PhotoSourceDescriptor {
        PhotoSourceDescriptor(
            id: "dsm:\(serverID.uuidString):\(rootPath)",
            kind: .dsm,
            title: title,
            subtitle: subtitle,
            rootPath: rootPath,
            dsmServerID: serverID,
            networkConnectionID: nil,
            usesSynologyPhotosAPI: false
        )
    }

    static func network(
        connectionID: UUID,
        kind: PhotoSourceKind,
        title: String,
        subtitle: String,
        rootPath: String = "/"
    ) -> PhotoSourceDescriptor {
        PhotoSourceDescriptor(
            id: "\(kind.rawValue):\(connectionID.uuidString)",
            kind: kind,
            title: title,
            subtitle: subtitle,
            rootPath: rootPath,
            dsmServerID: nil,
            networkConnectionID: connectionID,
            usesSynologyPhotosAPI: false
        )
    }
}

enum PhotoImageSupport {
    static let supportedExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "webp", "gif",
        "bmp", "tif", "tiff", "dng", "cr2", "nef", "arw", "raf"
    ]

    static func isImageFileName(_ name: String) -> Bool {
        let ext = (name as NSString).pathExtension.lowercased()
        guard !ext.isEmpty else { return false }
        return supportedExtensions.contains(ext)
    }

    static func normalizedFolderPath(for path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "/" else { return "/" }
        let ns = trimmed as NSString
        let parent = ns.deletingLastPathComponent
        return parent.isEmpty ? "/" : parent
    }
}

struct PhotoFolderItem: Identifiable, Hashable, Sendable {
    let id: String
    let sourceID: String
    let path: String
    let name: String
    let modifiedAt: Date?
    let synologyFolderID: Int?
    let itemCount: Int?

    init(
        sourceID: String,
        path: String,
        name: String,
        modifiedAt: Date? = nil,
        synologyFolderID: Int? = nil,
        itemCount: Int? = nil
    ) {
        self.id = "\(sourceID)::dir::\(path)"
        self.sourceID = sourceID
        self.path = path
        self.name = name
        self.modifiedAt = modifiedAt
        self.synologyFolderID = synologyFolderID
        self.itemCount = itemCount
    }
}

struct PhotoAssetItem: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let sourceID: String
    let sourceKind: PhotoSourceKind
    let path: String
    let folderPath: String
    let name: String
    let size: Int64
    let modifiedAt: Date
    let takenAt: Date?
    let locationText: String?
    let synologyItemID: Int?
    let synologyCacheKey: String?
    let synologySpace: SynologyPhotoSpace?

    var effectiveDate: Date {
        takenAt ?? modifiedAt
    }

    static func sourceID(fromPhotoID photoID: String) -> String? {
        guard let range = photoID.range(of: "::") else { return nil }
        let prefix = String(photoID[..<range.lowerBound])
        return prefix.isEmpty ? nil : prefix
    }

    /// Produces a server-UUID-independent key (e.g. `syno-photos:personal::/home/Photos/1/IMG.JPG`)
    /// so local Vision index records survive even if a NAS entry is deleted and re-added.
    static func stableRecordKey(fromPhotoID photoID: String) -> String {
        guard let range = photoID.range(of: "::") else { return photoID }
        let prefix = String(photoID[..<range.lowerBound])
        let pathPart = String(photoID[range.upperBound...])
        let parts = prefix.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        if parts.count >= 3, parts[0] == "syno-photos" {
            return "syno-photos:\(parts[1])::\(pathPart)"
        }
        if parts.count >= 2, UUID(uuidString: parts[1]) != nil {
            let tail = parts.dropFirst(2).joined(separator: ":")
            return tail.isEmpty ? "\(parts[0])::\(pathPart)" : "\(parts[0]):\(tail)::\(pathPart)"
        }
        return photoID
    }

    init(
        sourceID: String,
        sourceKind: PhotoSourceKind,
        path: String,
        name: String,
        size: Int64,
        modifiedAt: Date,
        takenAt: Date? = nil,
        locationText: String? = nil,
        synologyItemID: Int? = nil,
        synologyCacheKey: String? = nil,
        synologySpace: SynologyPhotoSpace? = nil
    ) {
        self.id = "\(sourceID)::\(path)"
        self.sourceID = sourceID
        self.sourceKind = sourceKind
        self.path = path
        self.folderPath = PhotoImageSupport.normalizedFolderPath(for: path)
        self.name = name
        self.size = size
        self.modifiedAt = modifiedAt
        self.takenAt = takenAt
        self.locationText = locationText
        self.synologyItemID = synologyItemID
        self.synologyCacheKey = synologyCacheKey
        self.synologySpace = synologySpace
    }
}

enum PhotoTimelineGranularity: String, CaseIterable, Identifiable, Sendable {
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

struct PhotoTimelineSection: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let locationSummary: String?
    let date: Date
    let items: [PhotoAssetItem]

    static func group(
        _ items: [PhotoAssetItem],
        granularity: PhotoTimelineGranularity = .day,
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> [PhotoTimelineSection] {
        guard !items.isEmpty else { return [] }
        let sorted = items.sorted { lhs, rhs in
            if lhs.effectiveDate != rhs.effectiveDate {
                return lhs.effectiveDate > rhs.effectiveDate
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }

        var buckets: [Date: [PhotoAssetItem]] = [:]
        var orderedDates: [Date] = []
        for item in sorted {
            let bucketDate = Self.bucketStart(for: item.effectiveDate, granularity: granularity, calendar: calendar)
            if buckets[bucketDate] == nil {
                orderedDates.append(bucketDate)
            }
            buckets[bucketDate, default: []].append(item)
        }

        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)

        return orderedDates.compactMap { bucketDate in
            guard let sectionItems = buckets[bucketDate], !sectionItems.isEmpty else { return nil }
            let components = calendar.dateComponents([.year, .month, .day], from: bucketDate)
            let year = components.year ?? 0
            let month = components.month ?? 1
            let day = components.day ?? 1
            let sectionKey: String
            let title: String
            switch granularity {
            case .day:
                let formatted = String(format: "%04d-%02d-%02d", year, month, day)
                sectionKey = formatted
                if bucketDate == today {
                    title = "今天"
                } else if let yesterday, bucketDate == yesterday {
                    title = "昨天"
                } else {
                    title = formatted
                }
            case .month:
                sectionKey = String(format: "%04d-%02d", year, month)
                title = "\(year)年\(month)月"
            case .year:
                sectionKey = String(format: "%04d", year)
                title = "\(year)年"
            }

            let locations = sectionItems.compactMap { item -> String? in
                guard let loc = item.locationText?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !loc.isEmpty else { return nil }
                return loc
            }
            var uniqueLocations: [String] = []
            var seenLoc = Set<String>()
            for loc in locations {
                if seenLoc.insert(loc).inserted {
                    uniqueLocations.append(loc)
                    if uniqueLocations.count == 2 { break }
                }
            }
            let locationSummary = uniqueLocations.isEmpty ? nil : uniqueLocations.joined(separator: ", ")

            return PhotoTimelineSection(
                id: "\(granularity.rawValue):\(sectionKey)",
                title: title,
                locationSummary: locationSummary,
                date: bucketDate,
                items: sectionItems
            )
        }
    }

    private static func bucketStart(
        for date: Date,
        granularity: PhotoTimelineGranularity,
        calendar: Calendar
    ) -> Date {
        switch granularity {
        case .day:
            return calendar.startOfDay(for: date)
        case .month:
            let comps = calendar.dateComponents([.year, .month], from: date)
            return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
        case .year:
            let comps = calendar.dateComponents([.year], from: date)
            return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
        }
    }
}

struct PhotoNormalizedRect: Hashable, Codable, Sendable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    init(cgRect: CGRect) {
        self.x = Double(cgRect.origin.x)
        self.y = Double(cgRect.origin.y)
        self.width = Double(cgRect.size.width)
        self.height = Double(cgRect.size.height)
    }

    var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

struct PhotoFaceObservationRecord: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let photoID: String
    let boundingBox: PhotoNormalizedRect
    let featureVector: [Float]
    var clusterID: String
}

struct PhotoFaceCluster: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var name: String?
    var representativePhotoID: String
    var representativeBox: PhotoNormalizedRect
    var centroid: [Float]
    var faceIDs: [String]
    var photoIDs: [String]
    var updatedAt: Date
    var isDeleted: Bool

    var trimmedName: String? {
        guard let name else { return nil }
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    var photoCount: Int {
        Set(photoIDs).count
    }
}

struct PhotoIntelligenceRecord: Identifiable, Hashable, Codable, Sendable {
    var id: String { photoID }
    let photoID: String
    var ocrText: String
    var sceneLabels: [String]
    var faceIDs: [String]
    var indexedAt: Date
    var contentModifiedAt: Date
}

struct PhotoIndexSyncPayload: Codable, Equatable, Sendable {
    var schemaVersion: Int
    var updatedAt: Date
    var records: [String: PhotoIntelligenceRecord]
    var faces: [String: PhotoFaceObservationRecord]
    var clusters: [String: PhotoFaceCluster]

    static let empty = PhotoIndexSyncPayload(
        schemaVersion: 1,
        updatedAt: .distantPast,
        records: [:],
        faces: [:],
        clusters: [:]
    )

    var activeClusters: [PhotoFaceCluster] {
        clusters.values
            .filter { !$0.isDeleted && !$0.photoIDs.isEmpty }
            .sorted { lhs, rhs in
                if lhs.photoCount != rhs.photoCount {
                    return lhs.photoCount > rhs.photoCount
                }
                return (lhs.trimmedName ?? lhs.id) < (rhs.trimmedName ?? rhs.id)
            }
    }

    func merging(with other: PhotoIndexSyncPayload) -> PhotoIndexSyncPayload {
        var mergedRecords = records
        for (photoID, remoteRecord) in other.records {
            if let localRecord = mergedRecords[photoID] {
                if remoteRecord.indexedAt > localRecord.indexedAt {
                    mergedRecords[photoID] = remoteRecord
                }
            } else {
                mergedRecords[photoID] = remoteRecord
            }
        }

        var mergedClusters = clusters
        for (clusterID, remoteCluster) in other.clusters {
            if let localCluster = mergedClusters[clusterID] {
                if remoteCluster.updatedAt > localCluster.updatedAt {
                    var winner = remoteCluster
                    if winner.trimmedName == nil, let localName = localCluster.trimmedName, !winner.isDeleted {
                        winner.name = localName
                    }
                    mergedClusters[clusterID] = winner
                } else if localCluster.trimmedName == nil, let remoteName = remoteCluster.trimmedName, !localCluster.isDeleted {
                    var updated = localCluster
                    updated.name = remoteName
                    mergedClusters[clusterID] = updated
                }
            } else {
                mergedClusters[clusterID] = remoteCluster
            }
        }

        var mergedFaces = faces
        for (faceID, remoteFace) in other.faces {
            if let localFace = mergedFaces[faceID] {
                let localClusterDate = mergedClusters[localFace.clusterID]?.updatedAt ?? .distantPast
                let remoteClusterDate = mergedClusters[remoteFace.clusterID]?.updatedAt ?? .distantPast
                if remoteClusterDate > localClusterDate {
                    mergedFaces[faceID] = remoteFace
                }
            } else {
                mergedFaces[faceID] = remoteFace
            }
        }

        // Reconcile cluster membership from merged faces while keeping deleted tombstones intact.
        for clusterID in mergedClusters.keys {
            guard var cluster = mergedClusters[clusterID], !cluster.isDeleted else { continue }
            let matchingFaces = mergedFaces.values.filter { $0.clusterID == clusterID }
            if !matchingFaces.isEmpty {
                cluster.faceIDs = Array(Set(matchingFaces.map(\.id))).sorted()
                cluster.photoIDs = Array(Set(matchingFaces.map(\.photoID))).sorted()
                mergedClusters[clusterID] = cluster
            }
        }

        return PhotoIndexSyncPayload(
            schemaVersion: max(schemaVersion, other.schemaVersion),
            updatedAt: max(updatedAt, other.updatedAt),
            records: mergedRecords,
            faces: mergedFaces,
            clusters: mergedClusters
        )
    }
}

enum PhotoFaceClusteringEngine {
    static let defaultSimilarityThreshold: Float = 0.80

    static func normalize(_ vector: [Float]) -> [Float] {
        guard !vector.isEmpty else { return [] }
        var sumSquares: Float = 0
        for value in vector {
            sumSquares += value * value
        }
        let norm = sqrt(sumSquares)
        guard norm > 1e-6 else { return vector }
        return vector.map { $0 / norm }
    }

    static func cosineSimilarity(_ lhs: [Float], _ rhs: [Float]) -> Float {
        guard !lhs.isEmpty, lhs.count == rhs.count else { return 0 }
        var dot: Float = 0
        var normL: Float = 0
        var normR: Float = 0
        for index in 0..<lhs.count {
            let a = lhs[index]
            let b = rhs[index]
            dot += a * b
            normL += a * a
            normR += b * b
        }
        let denom = sqrt(normL) * sqrt(normR)
        guard denom > 1e-6 else { return 0 }
        return dot / denom
    }

    @discardableResult
    static func assignFace(
        observationID: String,
        photoID: String,
        boundingBox: PhotoNormalizedRect,
        rawVector: [Float],
        into clusters: inout [String: PhotoFaceCluster],
        faces: inout [String: PhotoFaceObservationRecord],
        sourceScope: String? = nil,
        threshold: Float = defaultSimilarityThreshold,
        now: Date = Date()
    ) -> String {
        let normalized = normalize(rawVector)
        var bestClusterID: String?
        var bestScore: Float = threshold

        for (clusterID, cluster) in clusters where !cluster.isDeleted {
            if let sourceScope {
                let matchesScope = PhotoAssetItem.sourceID(fromPhotoID: cluster.representativePhotoID) == sourceScope
                    || cluster.photoIDs.contains { PhotoAssetItem.sourceID(fromPhotoID: $0) == sourceScope }
                guard matchesScope else { continue }
            }
            let score = cosineSimilarity(normalized, cluster.centroid)
            if score >= bestScore {
                bestScore = score
                bestClusterID = clusterID
            }
        }

        if let targetID = bestClusterID, var cluster = clusters[targetID] {
            let previousCount = Float(max(cluster.faceIDs.count, 1))
            if cluster.centroid.count == normalized.count {
                var blended = [Float](repeating: 0, count: normalized.count)
                for index in 0..<normalized.count {
                    blended[index] = (cluster.centroid[index] * previousCount + normalized[index]) / (previousCount + 1)
                }
                cluster.centroid = normalize(blended)
            }
            if !cluster.faceIDs.contains(observationID) {
                cluster.faceIDs.append(observationID)
            }
            if !cluster.photoIDs.contains(photoID) {
                cluster.photoIDs.append(photoID)
            }
            cluster.updatedAt = now
            clusters[targetID] = cluster

            faces[observationID] = PhotoFaceObservationRecord(
                id: observationID,
                photoID: photoID,
                boundingBox: boundingBox,
                featureVector: normalized,
                clusterID: targetID
            )
            return targetID
        } else {
            let newClusterID = "person-\(UUID().uuidString.lowercased())"
            let newCluster = PhotoFaceCluster(
                id: newClusterID,
                name: nil,
                representativePhotoID: photoID,
                representativeBox: boundingBox,
                centroid: normalized,
                faceIDs: [observationID],
                photoIDs: [photoID],
                updatedAt: now,
                isDeleted: false
            )
            clusters[newClusterID] = newCluster
            faces[observationID] = PhotoFaceObservationRecord(
                id: observationID,
                photoID: photoID,
                boundingBox: boundingBox,
                featureVector: normalized,
                clusterID: newClusterID
            )
            return newClusterID
        }
    }

    static func renameCluster(
        id: String,
        name: String?,
        in clusters: inout [String: PhotoFaceCluster],
        now: Date = Date()
    ) {
        guard var cluster = clusters[id], !cluster.isDeleted else { return }
        let cleaned = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        cluster.name = (cleaned?.isEmpty == false) ? cleaned : nil
        cluster.updatedAt = now
        clusters[id] = cluster
    }

    @discardableResult
    static func mergeClusters(
        sourceID: String,
        into targetID: String,
        clusters: inout [String: PhotoFaceCluster],
        faces: inout [String: PhotoFaceObservationRecord],
        now: Date = Date()
    ) -> Bool {
        guard sourceID != targetID,
              var source = clusters[sourceID],
              var target = clusters[targetID],
              !source.isDeleted,
              !target.isDeleted else {
            return false
        }

        for faceID in source.faceIDs {
            if var face = faces[faceID] {
                face.clusterID = targetID
                faces[faceID] = face
            }
        }
        for (faceID, face) in faces where face.clusterID == sourceID {
            var updated = face
            updated.clusterID = targetID
            faces[faceID] = updated
        }

        let mergedFaceIDs = Array(Set(target.faceIDs + source.faceIDs)).sorted()
        let mergedPhotoIDs = Array(Set(target.photoIDs + source.photoIDs)).sorted()

        let vectors = mergedFaceIDs.compactMap { faces[$0]?.featureVector }.filter { !$0.isEmpty }
        if let dim = vectors.first?.count, vectors.allSatisfy({ $0.count == dim }) {
            var sum = [Float](repeating: 0, count: dim)
            for vec in vectors {
                for i in 0..<dim { sum[i] += vec[i] }
            }
            target.centroid = normalize(sum.map { $0 / Float(vectors.count) })
        }

        if target.trimmedName == nil, let sourceName = source.trimmedName {
            target.name = sourceName
        }
        target.faceIDs = mergedFaceIDs
        target.photoIDs = mergedPhotoIDs
        target.updatedAt = now
        clusters[targetID] = target

        source.isDeleted = true
        source.faceIDs = []
        source.photoIDs = []
        source.updatedAt = now
        clusters[sourceID] = source
        return true
    }
}
