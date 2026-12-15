import Foundation

/// Audio delivery mode when streaming tracks from Synology Audio Station.
public enum AudioStationDeliveryMode: String, CaseIterable, Codable, Sendable {
    /// Original file bytes via `SYNO.AudioStation.Stream` `method=stream` without transcoding.
    case directPassthrough
    /// Server-side transcode to MP3 320 kbps for cellular bandwidth savings.
    case transcodeMP3
    /// Server-side transcode to uncompressed WAV PCM when needed for niche codecs.
    case transcodeWAV

    public var title: String {
        switch self {
        case .directPassthrough: return networkL("音频直通（原流直出）")
        case .transcodeMP3: return networkL("兼容转码（MP3 320k）")
        case .transcodeWAV: return networkL("无损转码（WAV PCM）")
        }
    }

    public var badgeText: String {
        switch self {
        case .directPassthrough: return networkL("音频直通")
        case .transcodeMP3: return networkL("转码 MP3")
        case .transcodeWAV: return networkL("转码 WAV")
        }
    }

    public var subtitle: String {
        switch self {
        case .directPassthrough: return networkL("跳过 NAS 转码，直接传输原始 FLAC / ALAC / WAV / DSD 音频流")
        case .transcodeMP3: return networkL("由 Audio Station 实时转为 320 kbps MP3，降低网络流量占用")
        case .transcodeWAV: return networkL("由 Audio Station 实时解码为 PCM WAV 输出")
        }
    }
}

/// Persisted user preference for Audio Station direct pass-through vs compatible transcode.
public struct AudioStationPassthroughPreferences: Equatable, Sendable {
    public static let modeDefaultsKey = "audioStation.playback.deliveryMode"
    public static let cellularFallbackDefaultsKey = "audioStation.playback.cellularTranscode"

    public var deliveryMode: AudioStationDeliveryMode
    public var transcodesOnCellular: Bool

    public init(deliveryMode: AudioStationDeliveryMode = .directPassthrough, transcodesOnCellular: Bool = false) {
        self.deliveryMode = deliveryMode
        self.transcodesOnCellular = transcodesOnCellular
    }

    public static func load(from defaults: UserDefaults = .standard) -> Self {
        let raw = defaults.string(forKey: modeDefaultsKey)
        let mode = raw.flatMap(AudioStationDeliveryMode.init(rawValue:)) ?? .directPassthrough
        let cellular = defaults.bool(forKey: cellularFallbackDefaultsKey)
        return Self(deliveryMode: mode, transcodesOnCellular: cellular)
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(deliveryMode.rawValue, forKey: Self.modeDefaultsKey)
        defaults.set(transcodesOnCellular, forKey: Self.cellularFallbackDefaultsKey)
    }

    public func effectiveMode(isCellularNetwork: Bool) -> AudioStationDeliveryMode {
        if deliveryMode == .directPassthrough && isCellularNetwork && transcodesOnCellular {
            return .transcodeMP3
        }
        return deliveryMode
    }
}

public struct AudioStationEndpointDescriptor: Codable, Equatable, Sendable {
    public let path: String
    public let maxVersion: Int

    public init(path: String, maxVersion: Int) {
        self.path = path
        self.maxVersion = max(1, maxVersion)
    }
}

public struct AudioStationSession: Codable, Equatable, Sendable {
    public let baseURL: URL
    public let sid: String
    public let username: String
    public let version: String?
    public let canEditPlaylists: Bool
    public let apiCatalog: [String: AudioStationEndpointDescriptor]

    public init(
        baseURL: URL,
        sid: String,
        username: String,
        version: String? = nil,
        canEditPlaylists: Bool = false,
        apiCatalog: [String: AudioStationEndpointDescriptor] = [:]
    ) {
        self.baseURL = baseURL
        self.sid = sid
        self.username = username
        self.version = version
        self.canEditPlaylists = canEditPlaylists
        self.apiCatalog = apiCatalog
    }

    public func endpoint(for apiName: String, fallbackPath: String, preferredVersion: Int) -> (path: String, version: Int) {
        if let descriptor = apiCatalog[apiName] {
            return (descriptor.path, min(max(1, preferredVersion), descriptor.maxVersion))
        }
        return (fallbackPath, max(1, preferredVersion))
    }
}

/// Candidate fields exposed by a server. Their presence alone does not establish edition semantics.
public struct AudioStationCatalogIdentifiers: Hashable, Sendable {
    fileprivate var catalogRowID: String?
    fileprivate var albumID: String?
    fileprivate var versionID: String?
    fileprivate var editionID: String?
    fileprivate var releaseID: String?

    public init() {}

    public func hasConflictingCandidates(tracks: [AudioStationSong]) -> Bool {
        let fields: [KeyPath<Self, String?>] = [\.albumID, \.versionID, \.editionID, \.releaseID]
        return fields.contains { field in
            var values = Set(tracks.compactMap { $0.albumIdentifierCandidates[keyPath: field] })
            if let catalog = self[keyPath: field] { values.insert(catalog) }
            return values.count > 1
        }
    }

    public func diagnostic(tracks: [AudioStationSong]) -> String {
        let evidence = tracks.map(\.albumIdentifierCandidates)
        func report(_ field: String, catalog: String?, memberKey: KeyPath<Self, String?>) -> String {
            let values = evidence.compactMap { $0[keyPath: memberKey] }
            let matching = catalog.map { expected in values.filter { $0 == expected }.count } ?? 0
            return "\(field)=\(catalog != nil)/\(values.count)/\(matching)/\(Set(values).count)"
        }
        return [
            report("row-id-to-album-id", catalog: catalogRowID, memberKey: \.albumID),
            report("album-id", catalog: albumID, memberKey: \.albumID),
            report("version-id", catalog: versionID, memberKey: \.versionID),
            report("edition-id", catalog: editionID, memberKey: \.editionID),
            report("release-id", catalog: releaseID, memberKey: \.releaseID)
        ].joined(separator: " ")
    }
}

public struct AudioStationSong: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let path: String
    public let codec: String
    public let artist: String?
    public let album: String?
    public let albumArtist: String?
    public let genre: String?
    public let trackNumber: Int?
    public let discNumber: Int?
    public let year: Int?
    public let durationSeconds: Double?
    public let bitrateKbps: Int?
    public let sampleRateHz: Int?
    public let filesize: Int64?
    public fileprivate(set) var artworkLookupUsesAlbumScope = false
    public fileprivate(set) var albumIdentifierCandidates = AudioStationCatalogIdentifiers()

    public init(
        id: String,
        title: String,
        path: String,
        codec: String = "",
        artist: String? = nil,
        album: String? = nil,
        albumArtist: String? = nil,
        genre: String? = nil,
        trackNumber: Int? = nil,
        discNumber: Int? = nil,
        year: Int? = nil,
        durationSeconds: Double? = nil,
        bitrateKbps: Int? = nil,
        sampleRateHz: Int? = nil,
        filesize: Int64? = nil
    ) {
        self.id = id
        self.title = title
        self.path = path
        self.codec = codec
        self.artist = artist
        self.album = album
        self.albumArtist = albumArtist
        self.genre = genre
        self.trackNumber = trackNumber
        self.discNumber = discNumber
        self.year = year
        self.durationSeconds = durationSeconds
        self.bitrateKbps = bitrateKbps
        self.sampleRateHz = sampleRateHz
        self.filesize = filesize
    }

    public var displaySubtitle: String {
        let parts = [artist, album].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    public var qualityBadge: String {
        var tokens: [String] = []
        if !codec.isEmpty { tokens.append(codec.uppercased()) }
        if let sampleRateHz, sampleRateHz > 0 {
            let khz = Double(sampleRateHz) / 1_000.0
            tokens.append(khz.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(khz)) kHz"
                : String(format: "%.1f kHz", khz))
        }
        if let bitrateKbps, bitrateKbps > 0, sampleRateHz == nil {
            tokens.append("\(bitrateKbps) kbps")
        }
        return tokens.isEmpty ? "AUDIO" : tokens.joined(separator: " · ")
    }

    /// A reusable album cover needs the album identity, not the performer's name alone.
    public var coverAlbum: AudioStationAlbum? {
        guard let album, let albumArtist else { return nil }
        return AudioStationAlbum(name: album, albumArtist: albumArtist, year: year)
    }

    fileprivate func withAlbumScope(name: String, artist: String) -> Self {
        guard (album == nil || album == name), (albumArtist == nil || albumArtist == artist) else { return self }
        var scoped = Self(id: id, title: title, path: path, codec: codec, artist: self.artist, album: album ?? name,
                          albumArtist: albumArtist ?? artist, genre: genre, trackNumber: trackNumber, discNumber: discNumber,
                          year: year, durationSeconds: durationSeconds, bitrateKbps: bitrateKbps,
                          sampleRateHz: sampleRateHz, filesize: filesize)
        scoped.artworkLookupUsesAlbumScope = album == nil || albumArtist == nil
        scoped.albumIdentifierCandidates = albumIdentifierCandidates
        return scoped
    }
}

public struct AudioStationAlbum: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { "\(albumArtist ?? "")|\(name)|\(year ?? 0)" }
    public let name: String
    public let albumArtist: String?
    public let displayArtist: String?
    public let year: Int?
    public let songCount: Int?
    public fileprivate(set) var identifierCandidates = AudioStationCatalogIdentifiers()

    public init(
        name: String,
        albumArtist: String? = nil,
        displayArtist: String? = nil,
        year: Int? = nil,
        songCount: Int? = nil
    ) {
        self.name = name
        self.albumArtist = albumArtist
        self.displayArtist = displayArtist
        self.year = year.flatMap { $0 > 0 ? $0 : nil }
        self.songCount = songCount.flatMap { $0 > 0 ? $0 : nil }
    }
}

public struct AudioStationArtist: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
}

/// DSM sends reserved names as keys. Resolve them only for presentation.
private func audioStationDisplayName(_ name: String) -> String {
    switch name {
    case "__SYNO_AUDIO_SHARED_SONGS__": return networkL("共享歌曲")
    case "__SYNO_AUDIO_PERSONAL_SONGS__": return networkL("个人歌曲")
    default: return name
    }
}

public struct AudioStationFolderEntry: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public var displayName: String { audioStationDisplayName(name) }
    public let path: String
    public let isFolder: Bool
    public let song: AudioStationSong?

    public init(id: String, name: String, path: String, isFolder: Bool, song: AudioStationSong? = nil) {
        self.id = id
        self.name = name
        self.path = path
        self.isFolder = isFolder
        self.song = song
    }
}

/// Guards Audio Station folder traversal against self-loops, ancestor cycles,
/// same-parent duplicate IDs, rapid double taps, and out-of-order responses while
/// keeping legitimate same-name subfolders with distinct server IDs.
public struct AudioStationFolderNavigationState: Sendable {
    public struct PendingNavigation: Equatable, Sendable {
        public let generation: UInt64
        public let targetBreadcrumbs: [AudioStationFolderEntry]
        public var parentID: String? { targetBreadcrumbs.last?.id }
    }

    public struct SanitizedPage: Equatable, Sendable {
        public let entries: [AudioStationFolderEntry]
        public let droppedSelfLoopCount: Int
        public let droppedAncestorCycleCount: Int
        public let droppedDuplicateIDCount: Int
    }

    public private(set) var breadcrumbs: [AudioStationFolderEntry] = []
    public private(set) var entries: [AudioStationFolderEntry] = []
    public private(set) var activeGeneration: UInt64 = 0
    public private(set) var inFlightTargetID: String?
    public private(set) var inFlightIsNavigating = false

    public var currentFolderID: String? { breadcrumbs.last?.id }

    public init() {}

    public static func sanitize(
        _ entries: [AudioStationFolderEntry],
        parentID: String?,
        ancestorIDs: Set<String>,
        existingIDs: Set<String> = []
    ) -> SanitizedPage {
        let trimmedParent = parentID?.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentParentID = (trimmedParent?.isEmpty == false) ? trimmedParent : nil
        var blockedFolderIDs = ancestorIDs
        if let currentParentID {
            blockedFolderIDs.insert(currentParentID)
        }
        var seenIDs = existingIDs
        var kept: [AudioStationFolderEntry] = []
        var droppedSelf = 0
        var droppedAncestor = 0
        var droppedDuplicate = 0

        for entry in entries {
            if entry.isFolder, blockedFolderIDs.contains(entry.id) {
                if entry.id == currentParentID {
                    droppedSelf += 1
                } else {
                    droppedAncestor += 1
                }
                continue
            }
            guard seenIDs.insert(entry.id).inserted else {
                droppedDuplicate += 1
                continue
            }
            kept.append(entry)
        }
        return SanitizedPage(
            entries: kept,
            droppedSelfLoopCount: droppedSelf,
            droppedAncestorCycleCount: droppedAncestor,
            droppedDuplicateIDCount: droppedDuplicate
        )
    }

    public mutating func reset() {
        breadcrumbs = []
        entries = []
        activeGeneration &+= 1
        inFlightTargetID = nil
        inFlightIsNavigating = false
    }

    public mutating func beginOpen(_ folder: AudioStationFolderEntry) -> PendingNavigation? {
        guard folder.isFolder else { return nil }
        let ancestorIDs = Set(breadcrumbs.map(\.id))
        guard !ancestorIDs.contains(folder.id) else { return nil }
        if inFlightIsNavigating && inFlightTargetID == folder.id { return nil }
        activeGeneration &+= 1
        inFlightTargetID = folder.id
        inFlightIsNavigating = true
        return PendingNavigation(generation: activeGeneration, targetBreadcrumbs: breadcrumbs + [folder])
    }

    public mutating func beginBreadcrumb(to index: Int?) -> PendingNavigation {
        let targetBreadcrumbs: [AudioStationFolderEntry]
        if let index, breadcrumbs.indices.contains(index) {
            targetBreadcrumbs = Array(breadcrumbs.prefix(index + 1))
        } else {
            targetBreadcrumbs = []
        }
        activeGeneration &+= 1
        inFlightTargetID = targetBreadcrumbs.last?.id
        inFlightIsNavigating = true
        return PendingNavigation(generation: activeGeneration, targetBreadcrumbs: targetBreadcrumbs)
    }

    public mutating func beginReloadCurrent() -> PendingNavigation {
        activeGeneration &+= 1
        inFlightTargetID = breadcrumbs.last?.id
        inFlightIsNavigating = false
        return PendingNavigation(generation: activeGeneration, targetBreadcrumbs: breadcrumbs)
    }

    @discardableResult
    public mutating func commit(
        page: [AudioStationFolderEntry],
        for navigation: PendingNavigation,
        append: Bool = false
    ) -> SanitizedPage? {
        guard navigation.generation == activeGeneration else { return nil }
        inFlightIsNavigating = false
        inFlightTargetID = nil
        let ancestorIDs = Set(navigation.targetBreadcrumbs.map(\.id))
        let existingIDs = append ? Set(entries.map(\.id)) : []
        let sanitized = Self.sanitize(
            page,
            parentID: navigation.parentID,
            ancestorIDs: ancestorIDs,
            existingIDs: existingIDs
        )
        breadcrumbs = navigation.targetBreadcrumbs
        if append {
            entries.append(contentsOf: sanitized.entries)
        } else {
            entries = sanitized.entries
        }
        return sanitized
    }

    @discardableResult
    public mutating func fail(for navigation: PendingNavigation) -> Bool {
        guard navigation.generation == activeGeneration else { return false }
        inFlightIsNavigating = false
        inFlightTargetID = nil
        return true
    }
}

public struct AudioStationPlaylist: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public var displayName: String { audioStationDisplayName(name) }
    public let type: String?
    public let sharingStatus: String?
    public let library: String?
    public let isReadOnly: Bool

    public init(
        id: String,
        name: String,
        type: String? = nil,
        sharingStatus: String? = nil,
        library: String? = nil,
        isReadOnly: Bool = false
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.sharingStatus = sharingStatus
        self.library = library
        self.isReadOnly = isReadOnly
    }

    public func isEditable(in session: AudioStationSession) -> Bool {
        guard session.canEditPlaylists, !isReadOnly else { return false }
        if name == "__SYNO_AUDIO_SHARED_SONGS__" || name == "__SYNO_AUDIO_PERSONAL_SONGS__" || id.hasSuffix("/__SYNO_AUDIO_SHARED_SONGS__") {
            return false
        }
        if let normalizedType = type?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !normalizedType.isEmpty, normalizedType != "normal" {
            return false
        }
        return true
    }

    public static func editablePlaylists(from playlists: [AudioStationPlaylist], in session: AudioStationSession) -> [AudioStationPlaylist] {
        playlists.filter { $0.isEditable(in: session) }
    }

    /// Deduplicates playlist tracks by distinct album identity without dropping songs that
    /// omit `album_artist` in `SYNO.AudioStation.Playlist` (`method=getinfo`).
    public static func extractPlaylistArtworkCandidates(from songs: [AudioStationSong]) -> (
        candidates: [AudioStationPlaylistArtworkCandidate],
        filteredMissingAlbumArtistCount: Int
    ) {
        var seen: Set<String> = []
        var candidates: [AudioStationPlaylistArtworkCandidate] = []
        var missingAlbumArtistCount = 0

        for song in songs {
            let trimmedAlbum = song.album?.trimmingCharacters(in: .whitespacesAndNewlines)
            let artistScope = (song.albumArtist ?? song.artist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let albumKey: String
            if let albumID = song.albumIdentifierCandidates.albumID?.trimmingCharacters(in: .whitespacesAndNewlines),
               !albumID.isEmpty {
                albumKey = "id:\(albumID.lowercased())"
            } else if let trimmedAlbum, !trimmedAlbum.isEmpty {
                albumKey = "album:\(trimmedAlbum.lowercased())|\(artistScope.lowercased())"
            } else {
                albumKey = "song:\(song.id)"
            }
            guard seen.insert(albumKey).inserted else { continue }
            if song.coverAlbum == nil {
                missingAlbumArtistCount += 1
            }
            candidates.append(AudioStationPlaylistArtworkCandidate(albumKey: albumKey, song: song))
        }
        return (candidates, missingAlbumArtistCount)
    }
}

public struct AudioStationPlaylistArtworkCandidate: Equatable, Hashable, Sendable {
    public let albumKey: String
    public let song: AudioStationSong

    public init(albumKey: String, song: AudioStationSong) {
        self.albumKey = albumKey
        self.song = song
    }
}

public enum AudioStationPlaylistWriteOutcome: Equatable, Sendable {
    case added(playlist: AudioStationPlaylist, refreshedSongs: [AudioStationSong])
    case alreadyExists(playlist: AudioStationPlaylist)
}

public enum AudioStationPlaylistActionResult: Equatable, Sendable {
    case added(playlistName: String, trackCount: Int)
    case alreadyExists(playlistName: String)
    case readOnly
    case accountChanged
    case failed(String)

    public var message: String {
        switch self {
        case let .added(playlistName, trackCount):
            return String(format: networkL("已加入「%@」（当前 %lld 首）"), playlistName, Int64(trackCount))
        case let .alreadyExists(playlistName):
            return String(format: networkL("「%@」中已包含此曲目，未重复写入"), playlistName)
        case .readOnly:
            return networkL("当前账号或目标歌单为只读权限，无法添加歌曲。")
        case .accountChanged:
            return networkL("账号或授权已切换，已取消写入原账号歌单。")
        case let .failed(reason):
            return reason
        }
    }
}

public enum AudioStationPlaylistWriteError: LocalizedError, Equatable, Sendable {
    case readOnlyPermission
    case accountChanged

    public var errorDescription: String? {
        switch self {
        case .readOnlyPermission:
            return networkL("当前账号或目标歌单为只读权限，无法添加歌曲。")
        case .accountChanged:
            return networkL("账号或授权已切换，已取消写入原账号歌单。")
        }
    }
}

public enum AudioStationCreatePlaylistResult: Equatable, Sendable {
    case added(playlist: AudioStationPlaylist, trackCount: Int)
    case createdNeedsAddRetry(playlist: AudioStationPlaylist, reason: String)
    case readOnly
    case accountChanged
    case failed(String)
}

/// Truthful capability descriptor for Audio Station song likes: DSM `SYNO.AudioStation.*`
/// exposes homepage pins and 1-5 star ratings, not a cross-device user like toggle.
public enum AudioStationSongFavoriteCapability {
    public static let supportsServerLikeSync = false
    public static let localDisclosure = networkL("Audio Station 服务端暂不支持跨端同步「喜欢」；该收藏仅保存在本机当前账号，不会改动 NAS 评分或播放队列。")
}

public struct AudioStationLocalFavoriteRecord: Codable, Equatable, Identifiable, Sendable {
    public let songID: String
    public let title: String
    public let artist: String?
    public let album: String?
    public let path: String?
    public let codec: String?
    public let durationSeconds: Double?
    public let filesize: Int64?
    public let savedAt: Date

    public var id: String { songID }

    public init(
        songID: String,
        title: String,
        artist: String? = nil,
        album: String? = nil,
        path: String? = nil,
        codec: String? = nil,
        durationSeconds: Double? = nil,
        filesize: Int64? = nil,
        savedAt: Date = Date()
    ) {
        self.songID = songID
        self.title = title
        self.artist = artist
        self.album = album
        self.path = path
        self.codec = codec
        self.durationSeconds = durationSeconds
        self.filesize = filesize
        self.savedAt = savedAt
    }

    public init(song: AudioStationSong, savedAt: Date = Date()) {
        self.init(
            songID: song.id,
            title: song.title,
            artist: song.artist,
            album: song.album,
            path: song.path,
            codec: song.codec,
            durationSeconds: song.durationSeconds,
            filesize: song.filesize,
            savedAt: savedAt
        )
    }

    public var asAudioStationSong: AudioStationSong {
        AudioStationSong(
            id: songID,
            title: title,
            path: (path?.isEmpty == false) ? path! : title,
            codec: codec ?? "",
            artist: artist,
            album: album,
            durationSeconds: durationSeconds,
            filesize: filesize
        )
    }
}

/// Per-server, per-account local favorite store for Audio Station tracks when the server lacks a user like API.
@MainActor
public final class AudioStationLocalFavoritesStore: ObservableObject {
    public static let shared = AudioStationLocalFavoritesStore()
    private static let storageKey = "nastart.audiostation.localFavorites.v1"

    @Published private var recordsByScope: [String: [AudioStationLocalFavoriteRecord]]
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([String: [AudioStationLocalFavoriteRecord]].self, from: data) {
            recordsByScope = decoded
        } else {
            recordsByScope = [:]
        }
    }

    public static func scopeKey(for session: AudioStationSession) -> String {
        let scheme = session.baseURL.scheme?.lowercased() ?? ""
        let host = session.baseURL.host?.lowercased() ?? ""
        let port = session.baseURL.port ?? (scheme == "https" ? 443 : 80)
        return "\(scheme)://\(host):\(port)|\(session.username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())"
    }

    public func isFavorite(_ songID: String, in session: AudioStationSession?) -> Bool {
        guard let session, !songID.isEmpty else { return false }
        let key = Self.scopeKey(for: session)
        return recordsByScope[key]?.contains(where: { $0.songID == songID }) ?? false
    }

    public func favoriteIDs(in session: AudioStationSession?) -> Set<String> {
        guard let session else { return [] }
        let key = Self.scopeKey(for: session)
        return Set((recordsByScope[key] ?? []).map(\.songID))
    }

    public func records(in session: AudioStationSession?) -> [AudioStationLocalFavoriteRecord] {
        guard let session else { return [] }
        return recordsByScope[Self.scopeKey(for: session)] ?? []
    }

    @discardableResult
    public func toggle(_ song: AudioStationSong, in session: AudioStationSession?) -> Bool {
        guard let session, !song.id.isEmpty else { return false }
        let key = Self.scopeKey(for: session)
        var list = recordsByScope[key] ?? []
        let nowLiked: Bool
        if let index = list.firstIndex(where: { $0.songID == song.id }) {
            list.remove(at: index)
            nowLiked = false
        } else {
            list.insert(
                AudioStationLocalFavoriteRecord(song: song),
                at: 0
            )
            nowLiked = true
        }
        recordsByScope[key] = list
        persist()
        return nowLiked
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(recordsByScope) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

/// Cross-platform bridge connecting Now Playing "更多" (iPhone, iPad, Apple TV) back to the
/// owning Audio Station authorization and local favorites store without leaking stale accounts.
public struct AudioStationTrackActionBridge: Sendable {
    public let song: AudioStationSong
    public let isFavorite: @MainActor @Sendable () -> Bool
    public let toggleFavorite: @MainActor @Sendable () -> Bool
    public let canEditPlaylists: @MainActor @Sendable () -> Bool
    public let loadEditablePlaylists: @MainActor @Sendable () async -> [AudioStationPlaylist]
    public let addToPlaylist: @MainActor @Sendable (AudioStationPlaylist) async -> AudioStationPlaylistActionResult
    public let createAndAddToPlaylist: (@MainActor @Sendable (_ name: String, _ existingCreatedPlaylist: AudioStationPlaylist?) async -> AudioStationCreatePlaylistResult)?

    public init(
        song: AudioStationSong,
        isFavorite: @escaping @MainActor @Sendable () -> Bool,
        toggleFavorite: @escaping @MainActor @Sendable () -> Bool,
        canEditPlaylists: @escaping @MainActor @Sendable () -> Bool,
        loadEditablePlaylists: @escaping @MainActor @Sendable () async -> [AudioStationPlaylist],
        addToPlaylist: @escaping @MainActor @Sendable (AudioStationPlaylist) async -> AudioStationPlaylistActionResult,
        createAndAddToPlaylist: (@MainActor @Sendable (_ name: String, _ existingCreatedPlaylist: AudioStationPlaylist?) async -> AudioStationCreatePlaylistResult)? = nil
    ) {
        self.song = song
        self.isFavorite = isFavorite
        self.toggleFavorite = toggleFavorite
        self.canEditPlaylists = canEditPlaylists
        self.loadEditablePlaylists = loadEditablePlaylists
        self.addToPlaylist = addToPlaylist
        self.createAndAddToPlaylist = createAndAddToPlaylist
    }
}

public enum AudioStationError: LocalizedError, Equatable, Sendable {
    case invalidAddress
    case packageNotInstalled
    case permissionDenied
    case sessionExpired
    case invalidCredentials
    case otpRequired
    case dsmCode(Int)
    case httpStatus(Int)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .invalidAddress:
            return networkL("Audio Station 服务器地址无效，请检查协议、主机与端口。")
        case .packageNotInstalled:
            return networkL("NAS 尚未安装或启用 Audio Station 套件，无法直连音频库。")
        case .permissionDenied:
            return networkL("当前账号缺少 Audio Station 应用权限，请在 DSM 控制面板中开启授权后再试。")
        case .sessionExpired:
            return networkL("NAS 会话已失效，请重新验证或登录 Audio Station。")
        case .invalidCredentials:
            return networkL("账号或密码不正确，请核对后重试。")
        case .otpRequired:
            return networkL("此账号开启了两步验证，请输入验证码。")
        case .dsmCode(let code):
            return networkL("Audio Station 返回错误代码 \(code)，请检查服务状态后重试。")
        case .httpStatus(let code):
            return networkL("Audio Station 连接失败（HTTP \(code)）。")
        case .invalidResponse:
            return networkL("Audio Station 返回数据格式异常。")
        }
    }
}

/// Client for Synology Audio Station REST APIs (`SYNO.AudioStation.*`), verifying explicit
/// package availability and account privileges instead of assuming DSM sign-in grants audio access.
public struct AudioStationCatalogPage<Item: Sendable>: Sendable {
    public let items: [Item]
    public let rawCount: Int?
    public let total: Int?
}

public struct AudioStationClient: Sendable {
    public typealias Send = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    private static let requestedAPIs = [
        "SYNO.AudioStation.Info",
        "SYNO.AudioStation.Album",
        "SYNO.AudioStation.Artist",
        "SYNO.AudioStation.Folder",
        "SYNO.AudioStation.Song",
        "SYNO.AudioStation.Playlist",
        "SYNO.AudioStation.Lyrics",
        "SYNO.AudioStation.Cover",
        "SYNO.AudioStation.Stream",
    ]

    private let send: Send

    public init(send: @escaping Send) {
        self.send = send
    }

    public init(session: URLSession) {
        self.send = { request in
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw AudioStationError.invalidResponse
            }
            return (data, http)
        }
    }

    // MARK: - Discovery & Explicit Authorization

    public func verifySession(baseURL: URL, sid: String, username: String = "") async throws -> AudioStationSession {
        guard !sid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AudioStationError.sessionExpired
        }
        let catalog = try await queryAPICatalog(baseURL: baseURL)
        guard catalog["SYNO.AudioStation.Info"] != nil,
              catalog["SYNO.AudioStation.Song"] != nil,
              catalog["SYNO.AudioStation.Stream"] != nil else {
            throw AudioStationError.packageNotInstalled
        }

        let seed = AudioStationSession(baseURL: baseURL, sid: sid, username: username, apiCatalog: catalog)
        let endpoint = seed.endpoint(for: "SYNO.AudioStation.Info", fallbackPath: "AudioStation/info.cgi", preferredVersion: 6)
        let data = try await requestJSONData(
            baseURL: baseURL,
            cgiPath: endpoint.path,
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.AudioStation.Info"),
                URLQueryItem(name: "version", value: String(endpoint.version)),
                URLQueryItem(name: "method", value: "getinfo"),
                URLQueryItem(name: "_sid", value: sid),
            ]
        )

        let info = data["data"] as? [String: Any]
        let versionString = info?["version_string"] as? String
        let privilege = info?["privilege"] as? [String: Any]
        let playlistEdit = (privilege?["playlist_edit"] as? Bool) ?? false

        return AudioStationSession(
            baseURL: baseURL,
            sid: sid,
            username: username,
            version: versionString,
            canEditPlaylists: playlistEdit,
            apiCatalog: catalog
        )
    }

    public func signIn(baseURL: URL, username: String, password: String, otpCode: String? = nil) async throws -> AudioStationSession {
        let infoData = try await queryRawJSONData(
            baseURL: baseURL,
            cgiPath: "query.cgi",
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.API.Info"),
                URLQueryItem(name: "version", value: "1"),
                URLQueryItem(name: "method", value: "query"),
                URLQueryItem(name: "query", value: "SYNO.API.Auth"),
            ]
        )
        let authInfo = (infoData["data"] as? [String: Any])?["SYNO.API.Auth"] as? [String: Any]
        let authPath = (authInfo?["path"] as? String) ?? "auth.cgi"
        let authVersion = min(max(1, (authInfo?["maxVersion"] as? Int) ?? 3), 7)

        var items = [
            URLQueryItem(name: "api", value: "SYNO.API.Auth"),
            URLQueryItem(name: "version", value: String(authVersion)),
            URLQueryItem(name: "method", value: "login"),
            URLQueryItem(name: "account", value: username),
            URLQueryItem(name: "passwd", value: password),
            URLQueryItem(name: "session", value: "AudioStation"),
            URLQueryItem(name: "format", value: "sid"),
        ]
        if let otp = otpCode?.trimmingCharacters(in: .whitespacesAndNewlines), !otp.isEmpty {
            items.append(URLQueryItem(name: "otp_code", value: otp))
        }

        let loginResponse = try await postFormJSONData(baseURL: baseURL, cgiPath: authPath, formItems: items)
        guard let sid = (loginResponse["data"] as? [String: Any])?["sid"] as? String, !sid.isEmpty else {
            throw AudioStationError.invalidResponse
        }
        return try await verifySession(baseURL: baseURL, sid: sid, username: username)
    }

    // MARK: - Browsing

    public func albums(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100, keyword: String? = nil) async throws -> [AudioStationAlbum] {
        try await albumPage(session, offset: offset, limit: limit, keyword: keyword).items
    }

    public func albumPage(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100,
                          keyword: String? = nil) async throws -> AudioStationCatalogPage<AudioStationAlbum> {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Album", fallbackPath: "AudioStation/album.cgi", preferredVersion: 3)
        var items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Album"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "method", value: "list"),
            URLQueryItem(name: "offset", value: String(max(0, offset))),
            URLQueryItem(name: "limit", value: String(max(1, limit))),
            URLQueryItem(name: "sort_by", value: "name"),
            URLQueryItem(name: "sort_direction", value: "asc"),
            URLQueryItem(name: "additional", value: "avg_rating"),
            URLQueryItem(name: "_sid", value: session.sid),
        ]
        if let keyword = keyword?.trimmingCharacters(in: .whitespacesAndNewlines), !keyword.isEmpty {
            items.append(URLQueryItem(name: "keyword", value: keyword))
        }
        let body = try await requestJSONData(baseURL: session.baseURL, cgiPath: endpoint.path, queryItems: items)
        return catalogPage(body, key: "albums") { row in
            guard let name = nonEmptyString(row["name"]) else { return nil }
            let additional = row["additional"] as? [String: Any]
            let year = intValue(row["year"]).flatMap { $0 > 0 ? $0 : nil }
            let songCount = intValue(row["song_count"] ?? additional?["song_count"]).flatMap { $0 > 0 ? $0 : nil }
            var album = AudioStationAlbum(
                name: name,
                albumArtist: nonEmptyString(row["album_artist"]),
                displayArtist: nonEmptyString(row["display_artist"]) ?? nonEmptyString(row["artist"]),
                year: year,
                songCount: songCount
            )
            album.identifierCandidates = catalogIdentifiers(row, additional: additional ?? [:], albumRow: true)
            return album
        }
    }

    public func artists(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100, keyword: String? = nil) async throws -> [AudioStationArtist] {
        try await artistPage(session, offset: offset, limit: limit, keyword: keyword).items
    }

    public func artistPage(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100,
                           keyword: String? = nil) async throws -> AudioStationCatalogPage<AudioStationArtist> {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Artist", fallbackPath: "AudioStation/artist.cgi", preferredVersion: 4)
        var items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Artist"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "method", value: "list"),
            URLQueryItem(name: "offset", value: String(max(0, offset))),
            URLQueryItem(name: "limit", value: String(max(1, limit))),
            URLQueryItem(name: "sort_by", value: "name"),
            URLQueryItem(name: "sort_direction", value: "asc"),
            URLQueryItem(name: "_sid", value: session.sid),
        ]
        if let keyword = keyword?.trimmingCharacters(in: .whitespacesAndNewlines), !keyword.isEmpty {
            items.append(URLQueryItem(name: "keyword", value: keyword))
        }
        let body = try await requestJSONData(baseURL: session.baseURL, cgiPath: endpoint.path, queryItems: items)
        return catalogPage(body, key: "artists") { nonEmptyString($0["name"]).map { AudioStationArtist(name: $0) } }
    }

    public func songs(
        _ session: AudioStationSession,
        offset: Int = 0,
        limit: Int = 100,
        album: String? = nil,
        albumArtist: String? = nil,
        artist: String? = nil,
        keyword: String? = nil
    ) async throws -> [AudioStationSong] {
        let songs = try await listedSongs(session, offset: offset, limit: limit, album: album,
                                         albumArtist: albumArtist, artist: artist, keyword: keyword).songs
        if let album = nonEmptyString(album), let albumArtist = nonEmptyString(albumArtist) {
            return songs.map { $0.withAlbumScope(name: album, artist: albumArtist) }
        }
        return songs
    }

    public func songPage(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100,
                         keyword: String? = nil) async throws -> AudioStationCatalogPage<AudioStationSong> {
        let listing = try await listedSongs(session, offset: offset, limit: limit, album: nil,
                                             albumArtist: nil, artist: nil, keyword: keyword)
        return AudioStationCatalogPage(items: listing.songs, rawCount: listing.shape == .songRows ? listing.rawCount : nil,
                                       total: listing.reportedTotal)
    }

    public struct AlbumTrackPage {
        public let songs: [AudioStationSong]
        public let originalSongs: [AudioStationSong]
        public let rawCount: Int?
        public let total: Int?
        public let matchesAuthorizedRequest: Bool
    }

    public func albumTracks(_ session: AudioStationSession, album: AudioStationAlbum,
                            offset: Int, limit: Int) async throws -> AlbumTrackPage {
        let listing = try await listedSongs(session, offset: offset, limit: limit, album: album.name,
                                            albumArtist: album.albumArtist, artist: nil, keyword: nil)
        let scopedSongs = album.albumArtist.map { artist in
            listing.songs.map { $0.withAlbumScope(name: album.name, artist: artist) }
        } ?? listing.songs
        return AlbumTrackPage(songs: scopedSongs, originalSongs: listing.songs,
                             rawCount: listing.shape == .songRows ? listing.rawCount : nil, total: listing.reportedTotal,
                             matchesAuthorizedRequest: listing.matchesAuthorizedRequest)
    }

    public enum AlbumCoverIdentity: String, Sendable {
        case verified, missingIdentity, incompleteListing, selectedSongMissing, conflictingAlbumOrEdition
    }

    /// The name-and-artist cover endpoint cannot select an edition. Verify its original song rows
    /// match the selected track and resolve to a single identity before using that cover in playback.
    public func verifyAlbumCoverIdentity(_ session: AudioStationSession, album: AudioStationAlbum,
                                         selectedSongID: String) async throws -> AlbumCoverIdentity {
        guard let artist = album.albumArtist, !artist.isEmpty, !album.name.isEmpty else { return .missingIdentity }
        let limit = 120
        let listing = try await listedSongs(session, offset: 0, limit: limit, album: album.name,
                                            albumArtist: artist, artist: nil, keyword: nil)
        guard listing.shape == .songRows, let rawCount = listing.rawCount,
              rawCount == listing.songs.count else { return .incompleteListing }
        guard listing.songs.contains(where: { $0.id == selectedSongID }) else { return .selectedSongMissing }
        guard listing.songs.allSatisfy({ Self.coverCandidateMatch($0, album: album) == .exact }) else {
            return .conflictingAlbumOrEdition
        }
        if let total = listing.reportedTotal { return total == rawCount ? .verified : .incompleteListing }
        guard rawCount < limit else { return .incompleteListing }
        let tail = try await listedSongs(session, offset: rawCount, limit: 1, album: album.name,
                                         albumArtist: artist, artist: nil, keyword: nil)
        return tail.shape == .songRows && tail.rawCount == 0 ? .verified : .incompleteListing
    }

    enum CoverCandidateMatch: String, CaseIterable {
        case exact
        case missingAlbumName, differentAlbumName
        case missingAlbumArtist, differentAlbumArtist
        case missingEdition, differentEdition
    }

    struct AlbumCoverCandidates {
        var songs: [AudioStationSong] = []
        var counts: [CoverCandidateMatch: Int] = [:]
        fileprivate var listing: SongListing? = nil

        var wasRequested: Bool { listing != nil }
        var hasSongRows: Bool { listing?.shape == .songRows }

        var diagnostic: String {
            guard let listing else { return "requested=false reply=not-requested" }
            let examined = counts.values.reduce(0, +)
            let reasons = CoverCandidateMatch.allCases.compactMap { reason in
                counts[reason].map { "\(reason.rawValue)=\($0)" }
            }
            return (["requested=true", "reply=\(listing.shape.rawValue)",
                     "raw=\(listing.rawCount.map(String.init) ?? "unknown")",
                     "parsed=\(listing.songs.count)",
                     "unparsed=\(listing.rawCount.map { String($0 - listing.songs.count) } ?? "unknown")",
                     "examined=\(examined)", "rejected=\(examined - songs.count)"] + reasons).joined(separator: " ")
        }
    }

    fileprivate struct SongListing {
        enum Shape: String {
            case missingData, malformedData, missingSongs, malformedSongs, mixedSongRows, songRows
        }
        let shape: Shape
        let rawCount: Int?
        var songs: [AudioStationSong] = []
        var reportedTotal: Int? = nil
        var matchesAuthorizedRequest = false
    }

    /// Checks the original track tags before a filtered catalog can fill missing labels for display.
    func exactAlbumCoverCandidates(_ session: AudioStationSession, album: AudioStationAlbum) async throws -> AlbumCoverCandidates {
        guard let artist = album.albumArtist, !artist.isEmpty, !album.name.isEmpty else { return AlbumCoverCandidates() }
        let listing = try await listedSongs(session, offset: 0, limit: 4, album: album.name,
                                            albumArtist: artist, artist: nil, keyword: nil)
        var report = AlbumCoverCandidates(listing: listing)
        for song in listing.songs.prefix(4) {
            let match = Self.coverCandidateMatch(song, album: album)
            report.counts[match, default: 0] += 1
            if match == .exact { report.songs.append(song) }
        }
        return report
    }

    private static func coverCandidateMatch(_ song: AudioStationSong, album: AudioStationAlbum) -> CoverCandidateMatch {
        guard let name = song.album else { return .missingAlbumName }
        guard name == album.name else { return .differentAlbumName }
        guard let artist = song.albumArtist else { return .missingAlbumArtist }
        guard artist == album.albumArtist else { return .differentAlbumArtist }
        let year = song.year.flatMap { $0 > 0 ? $0 : nil }
        if year == album.year { return .exact }
        return year == nil || album.year == nil ? .missingEdition : .differentEdition
    }

    private func listedSongs(_ session: AudioStationSession, offset: Int, limit: Int, album: String?,
                             albumArtist: String?, artist: String?, keyword: String?) async throws -> SongListing {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Song", fallbackPath: "AudioStation/song.cgi", preferredVersion: 3)
        let trimmedKeyword = keyword?.trimmingCharacters(in: .whitespacesAndNewlines)
        var items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Song"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "method", value: "list"),
            URLQueryItem(name: "offset", value: String(max(0, offset))),
            URLQueryItem(name: "limit", value: String(max(1, limit))),
            URLQueryItem(name: "additional", value: "song_tag,song_audio"),
            URLQueryItem(name: "_sid", value: session.sid),
        ]
        if let album {
            items.append(URLQueryItem(name: "album", value: album))
            if let albumArtist, !albumArtist.isEmpty {
                items.append(URLQueryItem(name: "album_artist", value: albumArtist))
            }
            items.append(URLQueryItem(name: "sort_by", value: "track"))
            items.append(URLQueryItem(name: "sort_direction", value: "asc"))
        } else if let artist {
            items.append(URLQueryItem(name: "artist", value: artist))
            items.append(URLQueryItem(name: "sort_by", value: "title"))
            items.append(URLQueryItem(name: "sort_direction", value: "asc"))
        } else {
            items.append(URLQueryItem(name: "sort_by", value: "title"))
            items.append(URLQueryItem(name: "sort_direction", value: "asc"))
        }
        if let trimmedKeyword, !trimmedKeyword.isEmpty {
            items.append(URLQueryItem(name: "keyword", value: trimmedKeyword))
        }
        var matchesAuthorizedRequest = false
        let body = try await requestJSONData(baseURL: session.baseURL, cgiPath: endpoint.path, queryItems: items,
                                             observeRequestMatch: { matchesAuthorizedRequest = $0 })
        guard let dataValue = body["data"] else { return SongListing(shape: .missingData, rawCount: nil, matchesAuthorizedRequest: matchesAuthorizedRequest) }
        guard let data = dataValue as? [String: Any] else { return SongListing(shape: .malformedData, rawCount: nil, matchesAuthorizedRequest: matchesAuthorizedRequest) }
        guard let songsValue = data["songs"] else { return SongListing(shape: .missingSongs, rawCount: nil, matchesAuthorizedRequest: matchesAuthorizedRequest) }
        guard let rawRows = songsValue as? [Any] else { return SongListing(shape: .malformedSongs, rawCount: nil, matchesAuthorizedRequest: matchesAuthorizedRequest) }
        // Preserve the usual catalog behavior: a mixed array is not a parseable list of song objects.
        guard let rows = rawRows as? [[String: Any]] else {
            return SongListing(shape: .mixedSongRows, rawCount: rawRows.count, matchesAuthorizedRequest: matchesAuthorizedRequest)
        }
        return SongListing(shape: .songRows, rawCount: rows.count, songs: rows.compactMap(parseSong),
                           reportedTotal: data["total"] as? Int, matchesAuthorizedRequest: matchesAuthorizedRequest)
    }

    public func folders(_ session: AudioStationSession, id: String? = nil, offset: Int = 0, limit: Int = 100) async throws -> [AudioStationFolderEntry] {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Folder", fallbackPath: "AudioStation/folder.cgi", preferredVersion: 3)
        var items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Folder"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "method", value: "list"),
            URLQueryItem(name: "offset", value: String(max(0, offset))),
            URLQueryItem(name: "limit", value: String(max(1, limit))),
            URLQueryItem(name: "sort_by", value: "title"),
            URLQueryItem(name: "sort_direction", value: "asc"),
            URLQueryItem(name: "additional", value: "song_tag,song_audio"),
            URLQueryItem(name: "_sid", value: session.sid),
        ]
        if let id, !id.isEmpty {
            items.append(URLQueryItem(name: "id", value: id))
        }
        let body = try await requestJSONData(baseURL: session.baseURL, cgiPath: endpoint.path, queryItems: items)
        let rows = ((body["data"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
        let parsed: [AudioStationFolderEntry] = rows.compactMap { row in
            guard let id = nonEmptyString(row["id"]),
                  let title = nonEmptyString(row["title"]) else { return nil }
            let isFolder = (row["is_dir"] as? Bool) ?? ((row["type"] as? String) == "folder")
            let path = nonEmptyString(row["path"]) ?? title
            let song = isFolder ? nil : parseSong(row)
            return AudioStationFolderEntry(id: id, name: title, path: path, isFolder: isFolder, song: song)
        }
        return AudioStationFolderNavigationState.sanitize(parsed, parentID: id, ancestorIDs: []).entries
    }

    public func playlists(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100) async throws -> [AudioStationPlaylist] {
        try await playlistPage(session, offset: offset, limit: limit).items
    }

    public func playlistPage(_ session: AudioStationSession, offset: Int = 0,
                             limit: Int = 100) async throws -> AudioStationCatalogPage<AudioStationPlaylist> {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Playlist", fallbackPath: "AudioStation/playlist.cgi", preferredVersion: 3)
        let body = try await requestJSONData(
            baseURL: session.baseURL,
            cgiPath: endpoint.path,
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.AudioStation.Playlist"),
                URLQueryItem(name: "version", value: String(endpoint.version)),
                URLQueryItem(name: "method", value: "list"),
                URLQueryItem(name: "library", value: "all"),
                URLQueryItem(name: "offset", value: String(max(0, offset))),
                URLQueryItem(name: "limit", value: String(max(1, limit))),
                URLQueryItem(name: "_sid", value: session.sid),
            ]
        )
        return catalogPage(body, key: "playlists") { row in
            guard let id = nonEmptyString(row["id"]),
                  let name = nonEmptyString(row["name"]) else { return nil }
            let readOnlyFlag = (row["is_readonly"] as? Bool) ?? ((row["editable"] as? Bool).map { !$0 }) ?? false
            return AudioStationPlaylist(
                id: id,
                name: name,
                type: nonEmptyString(row["type"]),
                sharingStatus: nonEmptyString(row["sharing_status"]),
                library: nonEmptyString(row["library"]),
                isReadOnly: readOnlyFlag
            )
        }
    }

    private func catalogPage<Item: Sendable>(_ body: [String: Any], key: String,
                                             parse: ([String: Any]) -> Item?) -> AudioStationCatalogPage<Item> {
        let data = body["data"] as? [String: Any]
        let rows = data?[key] as? [[String: Any]]
        return AudioStationCatalogPage(items: rows?.compactMap(parse) ?? [], rawCount: rows?.count,
                                       total: intValue(data?["total"]))
    }

    public func playlistSongs(_ session: AudioStationSession, playlistID: String) async throws -> [AudioStationSong] {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Playlist", fallbackPath: "AudioStation/playlist.cgi", preferredVersion: 3)
        let body = try await requestJSONData(
            baseURL: session.baseURL,
            cgiPath: endpoint.path,
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.AudioStation.Playlist"),
                URLQueryItem(name: "version", value: String(endpoint.version)),
                URLQueryItem(name: "method", value: "getinfo"),
                URLQueryItem(name: "id", value: playlistID),
                URLQueryItem(name: "additional", value: "songs_song_tag,songs_song_audio"),
                URLQueryItem(name: "songs_offset", value: "0"),
                URLQueryItem(name: "songs_limit", value: "500"),
                URLQueryItem(name: "_sid", value: session.sid),
            ]
        )
        let playlists = ((body["data"] as? [String: Any])?["playlists"] as? [[String: Any]]) ?? []
        let songs = ((playlists.first?["additional"] as? [String: Any])?["songs"] as? [[String: Any]]) ?? []
        return songs.compactMap(parseSong)
    }

    public func createPlaylist(_ session: AudioStationSession, name: String) async throws -> AudioStationPlaylist {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AudioStationError.invalidResponse }
        guard session.canEditPlaylists else {
            throw AudioStationPlaylistWriteError.readOnlyPermission
        }
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Playlist", fallbackPath: "AudioStation/playlist.cgi", preferredVersion: 3)
        let body: [String: Any]
        do {
            body = try await postFormJSONData(
                baseURL: session.baseURL,
                cgiPath: endpoint.path,
                formItems: [
                    URLQueryItem(name: "api", value: "SYNO.AudioStation.Playlist"),
                    URLQueryItem(name: "version", value: String(endpoint.version)),
                    URLQueryItem(name: "method", value: "create"),
                    URLQueryItem(name: "name", value: trimmed),
                    URLQueryItem(name: "library", value: "personal"),
                    URLQueryItem(name: "type", value: "normal"),
                    URLQueryItem(name: "_sid", value: session.sid),
                ]
            )
        } catch AudioStationError.permissionDenied, AudioStationError.httpStatus(403) {
            throw AudioStationPlaylistWriteError.readOnlyPermission
        }
        let data = body["data"] as? [String: Any]
        if let rawID = nonEmptyString(data?["id"]) ?? (data?["id"] as? NSNumber)?.stringValue {
            return AudioStationPlaylist(id: rawID, name: trimmed, type: "normal", sharingStatus: "private", library: "personal", isReadOnly: false)
        }
        let list = try await playlists(session, offset: 0, limit: 200)
        if let created = list.first(where: { $0.name == trimmed && $0.isEditable(in: session) })
            ?? list.first(where: { $0.name == trimmed }) {
            return created
        }
        throw AudioStationError.invalidResponse
    }

    public func addSong(
        _ songID: String,
        to playlist: AudioStationPlaylist,
        in session: AudioStationSession
    ) async throws -> AudioStationPlaylistWriteOutcome {
        let trimmedSongID = songID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSongID.isEmpty else {
            throw AudioStationError.invalidResponse
        }
        guard playlist.isEditable(in: session) else {
            throw AudioStationPlaylistWriteError.readOnlyPermission
        }
        let existing = try await playlistSongs(session, playlistID: playlist.id)
        if existing.contains(where: { $0.id == trimmedSongID }) {
            return .alreadyExists(playlist: playlist)
        }
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Playlist", fallbackPath: "AudioStation/playlist.cgi", preferredVersion: 3)
        do {
            _ = try await postFormJSONData(
                baseURL: session.baseURL,
                cgiPath: endpoint.path,
                formItems: [
                    URLQueryItem(name: "api", value: "SYNO.AudioStation.Playlist"),
                    URLQueryItem(name: "version", value: String(endpoint.version)),
                    URLQueryItem(name: "method", value: "updatesongs"),
                    URLQueryItem(name: "id", value: playlist.id),
                    URLQueryItem(name: "offset", value: "-1"),
                    URLQueryItem(name: "limit", value: "0"),
                    URLQueryItem(name: "songs", value: trimmedSongID),
                    URLQueryItem(name: "_sid", value: session.sid),
                ]
            )
        } catch AudioStationError.permissionDenied, AudioStationError.httpStatus(403) {
            throw AudioStationPlaylistWriteError.readOnlyPermission
        }
        let refreshed = try await playlistSongs(session, playlistID: playlist.id)
        return .added(playlist: playlist, refreshedSongs: refreshed)
    }

    // MARK: - Media, Cover & Lyrics URLs

    public func streamURL(_ session: AudioStationSession, songID: String, mode: AudioStationDeliveryMode) -> URL? {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Stream", fallbackPath: "AudioStation/stream.cgi", preferredVersion: 2)
        var items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Stream"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "id", value: songID),
            URLQueryItem(name: "_sid", value: session.sid),
        ]
        switch mode {
        case .directPassthrough:
            items.append(URLQueryItem(name: "method", value: "stream"))
        case .transcodeMP3:
            items.append(URLQueryItem(name: "method", value: "transcode"))
            items.append(URLQueryItem(name: "format", value: "mp3"))
            items.append(URLQueryItem(name: "bitrate", value: "320000"))
        case .transcodeWAV:
            items.append(URLQueryItem(name: "method", value: "transcode"))
            items.append(URLQueryItem(name: "format", value: "wav"))
        }
        return buildURL(baseURL: session.baseURL, cgiPath: endpoint.path, queryItems: items)
    }

    public func coverURL(_ session: AudioStationSession, songID: String) -> URL? {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Cover", fallbackPath: "AudioStation/cover.cgi", preferredVersion: 3)
        return buildURL(
            baseURL: session.baseURL,
            cgiPath: endpoint.path,
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.AudioStation.Cover"),
                URLQueryItem(name: "version", value: String(endpoint.version)),
                URLQueryItem(name: "method", value: "getsongcover"),
                URLQueryItem(name: "song_id", value: songID),
                URLQueryItem(name: "_sid", value: session.sid),
            ]
        )
    }

    public func albumCoverURL(_ session: AudioStationSession, album: AudioStationAlbum) -> URL? {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Cover", fallbackPath: "AudioStation/cover.cgi", preferredVersion: 3)
        let items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Cover"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "method", value: "getcover"),
            URLQueryItem(name: "album_name", value: album.name),
            URLQueryItem(name: "album_artist_name", value: album.albumArtist ?? ""),
            URLQueryItem(name: "_sid", value: session.sid),
        ]
        return buildURL(baseURL: session.baseURL, cgiPath: endpoint.path, queryItems: items)
    }

    public func lyricsURL(_ session: AudioStationSession, songID: String) -> URL? {
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Lyrics", fallbackPath: "AudioStation/lyrics.cgi", preferredVersion: 2)
        return buildURL(
            baseURL: session.baseURL,
            cgiPath: endpoint.path,
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.AudioStation.Lyrics"),
                URLQueryItem(name: "version", value: String(endpoint.version)),
                URLQueryItem(name: "method", value: "getlyrics"),
                URLQueryItem(name: "id", value: songID),
                URLQueryItem(name: "_sid", value: session.sid),
            ]
        )
    }

    /// Unwraps Synology `SYNO.AudioStation.Lyrics` JSON (`{"success":true,"data":{"lyrics":"..."}}`).
    public static func unwrapLyricsJSON(_ data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (object["success"] as? Bool) == true,
              let lyrics = (object["data"] as? [String: Any])?["lyrics"] as? String else {
            return nil
        }
        let trimmed = lyrics.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    // MARK: - Private HTTP & JSON Helpers

    private func queryAPICatalog(baseURL: URL) async throws -> [String: AudioStationEndpointDescriptor] {
        let body = try await queryRawJSONData(
            baseURL: baseURL,
            cgiPath: "query.cgi",
            queryItems: [
                URLQueryItem(name: "api", value: "SYNO.API.Info"),
                URLQueryItem(name: "version", value: "1"),
                URLQueryItem(name: "method", value: "query"),
                URLQueryItem(name: "query", value: Self.requestedAPIs.joined(separator: ",")),
            ]
        )
        let data = (body["data"] as? [String: Any]) ?? [:]
        var result: [String: AudioStationEndpointDescriptor] = [:]
        for (name, value) in data {
            guard let info = value as? [String: Any],
                  let path = nonEmptyString(info["path"]) else { continue }
            let maxVer = intValue(info["maxVersion"]) ?? 1
            result[name] = AudioStationEndpointDescriptor(path: path, maxVersion: maxVer)
        }
        return result
    }

    private func queryRawJSONData(baseURL: URL, cgiPath: String, queryItems: [URLQueryItem]) async throws -> [String: Any] {
        try await requestJSONData(baseURL: baseURL, cgiPath: cgiPath, queryItems: queryItems)
    }

    private func requestJSONData(baseURL: URL, cgiPath: String, queryItems: [URLQueryItem],
                                 observeRequestMatch: ((Bool) -> Void)? = nil) async throws -> [String: Any] {
        guard let url = buildURL(baseURL: baseURL, cgiPath: cgiPath, queryItems: queryItems) else {
            throw AudioStationError.invalidAddress
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        return try await executeJSONRequest(request, observeRequestMatch: observeRequestMatch)
    }

    private func postFormJSONData(baseURL: URL, cgiPath: String, formItems: [URLQueryItem]) async throws -> [String: Any] {
        guard let url = buildURL(baseURL: baseURL, cgiPath: cgiPath, queryItems: nil),
              let body = encodeFormItems(formItems) else {
            throw AudioStationError.invalidAddress
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return try await executeJSONRequest(request)
    }

    private func executeJSONRequest(_ request: URLRequest,
                                    observeRequestMatch: ((Bool) -> Void)? = nil) async throws -> [String: Any] {
        let (data, http) = try await send(request)
        observeRequestMatch?(http.url != nil && http.url == request.url)
        guard (200..<300).contains(http.statusCode) else {
            throw AudioStationError.httpStatus(http.statusCode)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let success = json["success"] as? Bool else {
            throw AudioStationError.invalidResponse
        }
        if !success {
            let code = ((json["error"] as? [String: Any])?["code"] as? Int) ?? 0
            switch code {
            case 105, 106, 107, 119:
                throw AudioStationError.sessionExpired
            case 101, 102, 103, 104:
                throw AudioStationError.permissionDenied
            case 400:
                throw AudioStationError.invalidCredentials
            case 403, 404, 406:
                throw AudioStationError.otpRequired
            default:
                throw AudioStationError.dsmCode(code)
            }
        }
        return json
    }

    private func buildURL(baseURL: URL, cgiPath: String, queryItems: [URLQueryItem]?) -> URL? {
        var cleaned = cgiPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !cleaned.lowercased().hasPrefix("webapi/") {
            cleaned = "webapi/" + cleaned
        }
        guard var components = URLComponents(url: baseURL.appendingPathComponent(cleaned), resolvingAgainstBaseURL: false) else {
            return nil
        }
        if let queryItems, !queryItems.isEmpty {
            components.queryItems = queryItems
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        return components.url
    }

    private func encodeFormItems(_ items: [URLQueryItem]) -> Data? {
        var components = URLComponents()
        components.queryItems = items
        guard let encoded = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B") else {
            return nil
        }
        return Data(encoded.utf8)
    }

    private func parseSong(_ row: [String: Any]) -> AudioStationSong? {
        guard let id = nonEmptyString(row["id"]),
              let title = nonEmptyString(row["title"]) else { return nil }
        let path = nonEmptyString(row["path"]) ?? title
        let additional = row["additional"] as? [String: Any]
        let tag = (additional?["song_tag"] as? [String: Any]) ?? [:]
        let audio = (additional?["song_audio"] as? [String: Any]) ?? [:]
        let codec = (nonEmptyString(audio["codec"]) ?? nonEmptyString(row["type"]) ?? URL(fileURLWithPath: path).pathExtension).lowercased()

        var song = AudioStationSong(
            id: id,
            title: title,
            path: path,
            codec: codec == "song" ? URL(fileURLWithPath: path).pathExtension.lowercased() : codec,
            artist: nonEmptyString(tag["artist"]),
            album: nonEmptyString(tag["album"]),
            albumArtist: nonEmptyString(tag["album_artist"]),
            genre: nonEmptyString(tag["genre"]),
            trackNumber: intValue(tag["track"]),
            discNumber: intValue(tag["disc"]),
            year: intValue(tag["year"]),
            durationSeconds: doubleValue(audio["duration"]),
            bitrateKbps: intValue(audio["bitrate"]),
            sampleRateHz: intValue(audio["frequency"]),
            filesize: int64Value(audio["filesize"])
        )
        song.albumIdentifierCandidates = catalogIdentifiers(row, additional: tag, albumRow: false)
        return song
    }

    private func catalogIdentifiers(_ row: [String: Any], additional: [String: Any],
                                    albumRow: Bool) -> AudioStationCatalogIdentifiers {
        func identifier(_ value: Any?) -> String? {
            if let text = nonEmptyString(value) { return text }
            if let number = value as? NSNumber, String(cString: number.objCType) != "c" { return number.stringValue }
            return nil
        }
        func field(_ name: String) -> String? { identifier(row[name]) ?? identifier(additional[name]) }
        var result = AudioStationCatalogIdentifiers()
        if albumRow { result.catalogRowID = identifier(row["id"]) }
        result.albumID = field("album_id")
        result.versionID = field("album_version_id")
        result.editionID = field("edition_id")
        result.releaseID = field("release_id")
        return result
    }

    private func nonEmptyString(_ raw: Any?) -> String? {
        guard let text = raw as? String else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func intValue(_ raw: Any?) -> Int? {
        if let value = raw as? Int { return value }
        if let value = raw as? Double { return Int(value) }
        if let text = raw as? String { return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }

    private func int64Value(_ raw: Any?) -> Int64? {
        if let value = raw as? Int64 { return value }
        if let value = raw as? Int { return Int64(value) }
        if let value = raw as? Double { return Int64(value) }
        if let text = raw as? String { return Int64(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }

    private func doubleValue(_ raw: Any?) -> Double? {
        if let value = raw as? Double { return value > 0 ? value : nil }
        if let value = raw as? Int { return value > 0 ? Double(value) : nil }
        if let text = raw as? String, let val = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return val > 0 ? val : nil
        }
        return nil
    }
}
