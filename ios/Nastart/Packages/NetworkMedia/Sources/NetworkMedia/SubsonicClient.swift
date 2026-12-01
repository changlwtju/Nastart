import CryptoKit
import Foundation

public struct SubsonicSession: Codable, Equatable, Sendable {
    public let endpoint: URL
    public let username: String
    public let password: String
    public let serverType: String?
    public let serverVersion: String?
    public let openSubsonic: Bool

    public init(
        endpoint: URL,
        username: String,
        password: String,
        serverType: String? = nil,
        serverVersion: String? = nil,
        openSubsonic: Bool = false
    ) {
        self.endpoint = endpoint
        self.username = username
        self.password = password
        self.serverType = serverType
        self.serverVersion = serverVersion
        self.openSubsonic = openSubsonic
    }

    public var displayServerType: String {
        if let serverType, !serverType.isEmpty {
            return serverType.lowercased() == "navidrome" ? "Navidrome" : serverType
        }
        return "Subsonic"
    }
}

public enum SubsonicTranscodeMode: String, CaseIterable, Codable, Sendable {
    case raw
    case mp3_320
    case mp3_192
    case aac_256

    public var title: String {
        switch self {
        case .raw: return networkL("原流直出")
        case .mp3_320: return networkL("MP3 320 kbps")
        case .mp3_192: return networkL("MP3 192 kbps")
        case .aac_256: return networkL("AAC 256 kbps")
        }
    }

    public var badgeText: String {
        switch self {
        case .raw: return networkL("原流")
        case .mp3_320: return "MP3 320"
        case .mp3_192: return "MP3 192"
        case .aac_256: return "AAC 256"
        }
    }
}

public enum SubsonicAlbumListType: String, CaseIterable, Sendable {
    case newest
    case frequent
    case recent
    case alphabeticalByName
    case starred

    public var title: String {
        switch self {
        case .newest: return networkL("最新添加")
        case .frequent: return networkL("常听专辑")
        case .recent: return networkL("最近播放")
        case .alphabeticalByName: return networkL("按名称")
        case .starred: return networkL("已收藏")
        }
    }
}

public struct SubsonicArtist: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let coverArt: String?
    public let albumCount: Int?

    public init(id: String, name: String, coverArt: String? = nil, albumCount: Int? = nil) {
        self.id = id
        self.name = name
        self.coverArt = coverArt
        self.albumCount = albumCount
    }
}

public struct SubsonicAlbum: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let artist: String?
    public let artistId: String?
    public let coverArt: String?
    public let songCount: Int?
    public let duration: Int?
    public let year: Int?
    public let genre: String?

    public init(
        id: String,
        name: String,
        artist: String? = nil,
        artistId: String? = nil,
        coverArt: String? = nil,
        songCount: Int? = nil,
        duration: Int? = nil,
        year: Int? = nil,
        genre: String? = nil
    ) {
        self.id = id
        self.name = name
        self.artist = artist
        self.artistId = artistId
        self.coverArt = coverArt
        self.songCount = songCount
        self.duration = duration
        self.year = year
        self.genre = genre
    }
}

public struct SubsonicPlaylist: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let comment: String?
    public let owner: String?
    public let songCount: Int?
    public let duration: Int?
    public let coverArt: String?

    public init(
        id: String,
        name: String,
        comment: String? = nil,
        owner: String? = nil,
        songCount: Int? = nil,
        duration: Int? = nil,
        coverArt: String? = nil
    ) {
        self.id = id
        self.name = name
        self.comment = comment
        self.owner = owner
        self.songCount = songCount
        self.duration = duration
        self.coverArt = coverArt
    }
}

public struct SubsonicSong: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let parent: String?
    public let title: String
    public let album: String?
    public let albumId: String?
    public let artist: String?
    public let artistId: String?
    public let track: Int?
    public let discNumber: Int?
    public let year: Int?
    public let genre: String?
    public let coverArt: String?
    public let size: Int64?
    public let contentType: String?
    public let suffix: String?
    public let duration: Int?
    public let bitRate: Int?
    public let path: String?

    public init(
        id: String,
        parent: String? = nil,
        title: String,
        album: String? = nil,
        albumId: String? = nil,
        artist: String? = nil,
        artistId: String? = nil,
        track: Int? = nil,
        discNumber: Int? = nil,
        year: Int? = nil,
        genre: String? = nil,
        coverArt: String? = nil,
        size: Int64? = nil,
        contentType: String? = nil,
        suffix: String? = nil,
        duration: Int? = nil,
        bitRate: Int? = nil,
        path: String? = nil
    ) {
        self.id = id
        self.parent = parent
        self.title = title
        self.album = album
        self.albumId = albumId
        self.artist = artist
        self.artistId = artistId
        self.track = track
        self.discNumber = discNumber
        self.year = year
        self.genre = genre
        self.coverArt = coverArt
        self.size = size
        self.contentType = contentType
        self.suffix = suffix
        self.duration = duration
        self.bitRate = bitRate
        self.path = path
    }

    public var displayArtist: String {
        if let artist, !artist.isEmpty { return artist }
        if let album, !album.isEmpty { return album }
        return networkL("未知艺人")
    }

    public var formatBadgeText: String? {
        var parts: [String] = []
        if let suffix, !suffix.isEmpty { parts.append(suffix.uppercased()) }
        if let bitRate, bitRate > 0 { parts.append("\(bitRate) kbps") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

public struct SubsonicSearchResult: Equatable, Sendable {
    public let artists: [SubsonicArtist]
    public let albums: [SubsonicAlbum]
    public let songs: [SubsonicSong]

    public init(artists: [SubsonicArtist] = [], albums: [SubsonicAlbum] = [], songs: [SubsonicSong] = []) {
        self.artists = artists
        self.albums = albums
        self.songs = songs
    }

    public var isEmpty: Bool {
        artists.isEmpty && albums.isEmpty && songs.isEmpty
    }
}

public enum SubsonicError: Error, LocalizedError, Equatable, Sendable {
    case invalidAddress
    case invalidCredentials
    case unauthorized(String)
    case serverError(code: Int, message: String)
    case httpStatus(Int)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .invalidAddress:
            return networkL("Navidrome / Subsonic 服务地址无效")
        case .invalidCredentials:
            return networkL("请输入用户名和密码")
        case .unauthorized(let message):
            return message.isEmpty ? networkL("用户名或密码错误") : message
        case .serverError(let code, let message):
            return message.isEmpty ? "Subsonic 错误 (\(code))" : "\(message) (\(code))"
        case .httpStatus(let status):
            return "HTTP \(status)"
        case .invalidResponse:
            return networkL("Navidrome / Subsonic 返回了无法识别的响应")
        }
    }
}

/// First-party Subsonic / OpenSubsonic v1.16.1 REST client using salted MD5 token authentication.
public struct SubsonicClient: Sendable {
    public typealias Transport = @Sendable (URLRequest, Int) async throws -> PublicMediaServiceResponse
    public typealias SaltProvider = @Sendable () -> String

    public static let apiVersion = "1.16.1"
    public static let clientName = "Nastart"
    private static let defaultLimit = 4 * 1024 * 1024

    public let endpoint: URL
    private let transport: Transport
    private let saltProvider: SaltProvider

    public init(
        endpoint: URL,
        certificate: Data? = nil,
        deadline: TimeInterval = 12,
        transport: Transport? = nil,
        saltProvider: @escaping SaltProvider = { SubsonicClient.generateSalt() }
    ) throws {
        _ = try MediaServiceEndpoint(endpoint)
        guard let scheme = endpoint.scheme?.lowercased(), ["http", "https"].contains(scheme), endpoint.host != nil else {
            throw SubsonicError.invalidAddress
        }
        self.endpoint = endpoint
        self.transport = transport ?? { request, limit in
            let operation = MediaServiceReadRequest(request, certificate: certificate, limit: limit, deadline: deadline)
            return try await withTaskCancellationHandler {
                try await operation.run()
            } onCancel: {
                operation.cancel()
            }
        }
        self.saltProvider = saltProvider
    }

    public static func generateSalt() -> String {
        UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12).lowercased()
    }

    public static func md5Token(password: String, salt: String) -> String {
        let digest = Insecure.MD5.hash(data: Data((password + salt).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func redactedURL(_ url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.host ?? "subsonic"
        }
        if let items = components.queryItems {
            components.queryItems = items.map { item in
                ["t", "s", "p"].contains(item.name) ? URLQueryItem(name: item.name, value: "REDACTED") : item
            }
        }
        return components.string ?? url.host ?? "subsonic"
    }

    public func ping(username: String, password: String) async throws -> SubsonicSession {
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUser.isEmpty, !password.isEmpty else {
            throw SubsonicError.invalidCredentials
        }
        let candidate = SubsonicSession(endpoint: endpoint, username: trimmedUser, password: password)
        let envelope: SubsonicEnvelope = try await request("rest/ping.view", session: candidate)
        return SubsonicSession(
            endpoint: endpoint,
            username: trimmedUser,
            password: password,
            serverType: envelope.type,
            serverVersion: envelope.serverVersion ?? envelope.version,
            openSubsonic: envelope.openSubsonic ?? false
        )
    }

    public func albums(
        _ session: SubsonicSession,
        type: SubsonicAlbumListType = .newest,
        size: Int = 60,
        offset: Int = 0
    ) async throws -> [SubsonicAlbum] {
        let clampedSize = max(1, min(200, size))
        let clampedOffset = max(0, offset)
        let envelope: SubsonicEnvelope = try await request(
            "rest/getAlbumList2.view",
            session: session,
            extraQuery: [
                URLQueryItem(name: "type", value: type.rawValue),
                URLQueryItem(name: "size", value: "\(clampedSize)"),
                URLQueryItem(name: "offset", value: "\(clampedOffset)")
            ]
        )
        return envelope.albumList2?.album ?? []
    }

    public func album(_ session: SubsonicSession, id: String) async throws -> (album: SubsonicAlbum, songs: [SubsonicSong]) {
        let cleanID = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanID.isEmpty else { throw SubsonicError.invalidResponse }
        let envelope: SubsonicEnvelope = try await request(
            "rest/getAlbum.view",
            session: session,
            extraQuery: [URLQueryItem(name: "id", value: cleanID)]
        )
        guard let detail = envelope.album else { throw SubsonicError.invalidResponse }
        return (detail.asAlbum, detail.song ?? [])
    }

    public func artists(_ session: SubsonicSession) async throws -> [SubsonicArtist] {
        let envelope: SubsonicEnvelope = try await request("rest/getArtists.view", session: session)
        let groups = envelope.artists?.index ?? []
        return groups.flatMap { $0.artist ?? [] }
    }

    public func artist(_ session: SubsonicSession, id: String) async throws -> (artist: SubsonicArtist, albums: [SubsonicAlbum]) {
        let cleanID = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanID.isEmpty else { throw SubsonicError.invalidResponse }
        let envelope: SubsonicEnvelope = try await request(
            "rest/getArtist.view",
            session: session,
            extraQuery: [URLQueryItem(name: "id", value: cleanID)]
        )
        guard let detail = envelope.artist else { throw SubsonicError.invalidResponse }
        return (detail.asArtist, detail.album ?? [])
    }

    public func playlists(_ session: SubsonicSession) async throws -> [SubsonicPlaylist] {
        let envelope: SubsonicEnvelope = try await request("rest/getPlaylists.view", session: session)
        return envelope.playlists?.playlist ?? []
    }

    public func playlist(_ session: SubsonicSession, id: String) async throws -> (playlist: SubsonicPlaylist, songs: [SubsonicSong]) {
        let cleanID = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanID.isEmpty else { throw SubsonicError.invalidResponse }
        let envelope: SubsonicEnvelope = try await request(
            "rest/getPlaylist.view",
            session: session,
            extraQuery: [URLQueryItem(name: "id", value: cleanID)]
        )
        guard let detail = envelope.playlist else { throw SubsonicError.invalidResponse }
        return (detail.asPlaylist, detail.entry ?? [])
    }

    public func search(
        _ session: SubsonicSession,
        query: String,
        songCount: Int = 50,
        albumCount: Int = 25,
        artistCount: Int = 20
    ) async throws -> SubsonicSearchResult {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return SubsonicSearchResult() }
        let envelope: SubsonicEnvelope = try await request(
            "rest/search3.view",
            session: session,
            extraQuery: [
                URLQueryItem(name: "query", value: trimmed),
                URLQueryItem(name: "songCount", value: "\(max(0, min(100, songCount)))"),
                URLQueryItem(name: "albumCount", value: "\(max(0, min(100, albumCount)))"),
                URLQueryItem(name: "artistCount", value: "\(max(0, min(100, artistCount)))")
            ]
        )
        let payload = envelope.searchResult3
        return SubsonicSearchResult(
            artists: payload?.artist ?? [],
            albums: payload?.album ?? [],
            songs: payload?.song ?? []
        )
    }

    public func streamURL(
        _ session: SubsonicSession,
        songID: String,
        mode: SubsonicTranscodeMode = .raw,
        salt: String? = nil
    ) throws -> URL {
        let cleanID = songID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanID.isEmpty else { throw SubsonicError.invalidResponse }
        var extra = [URLQueryItem(name: "id", value: cleanID)]
        switch mode {
        case .raw:
            extra.append(URLQueryItem(name: "format", value: "raw"))
        case .mp3_320:
            extra.append(URLQueryItem(name: "format", value: "mp3"))
            extra.append(URLQueryItem(name: "maxBitRate", value: "320"))
        case .mp3_192:
            extra.append(URLQueryItem(name: "format", value: "mp3"))
            extra.append(URLQueryItem(name: "maxBitRate", value: "192"))
        case .aac_256:
            extra.append(URLQueryItem(name: "format", value: "aac"))
            extra.append(URLQueryItem(name: "maxBitRate", value: "256"))
        }
        return try buildURL(path: "rest/stream.view", session: session, extraQuery: extra, salt: salt)
    }

    public func coverArtURL(
        _ session: SubsonicSession,
        coverArtID: String?,
        size: Int = 600,
        salt: String? = nil
    ) throws -> URL? {
        guard let cleanID = coverArtID?.trimmingCharacters(in: .whitespacesAndNewlines), !cleanID.isEmpty else {
            return nil
        }
        return try buildURL(
            path: "rest/getCoverArt.view",
            session: session,
            extraQuery: [
                URLQueryItem(name: "id", value: cleanID),
                URLQueryItem(name: "size", value: "\(max(64, min(1600, size)))")
            ],
            salt: salt
        )
    }

    public func fetchCoverArt(
        _ session: SubsonicSession,
        coverArtID: String?,
        size: Int = 600
    ) async throws -> Data? {
        guard let url = try coverArtURL(session, coverArtID: coverArtID, size: size) else {
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        let response = try await transport(request, Self.defaultLimit)
        try Task.checkCancellation()
        guard (200..<300).contains(response.statusCode), !response.data.isEmpty else {
            return nil
        }
        return response.data
    }

    private func buildURL(
        path: String,
        session: SubsonicSession,
        extraQuery: [URLQueryItem] = [],
        salt: String? = nil
    ) throws -> URL {
        guard MediaServiceEndpoint.matches(endpoint, session.endpoint) else {
            throw SubsonicError.invalidAddress
        }
        let chosenSalt = salt ?? saltProvider()
        let token = Self.md5Token(password: session.password, salt: chosenSalt)
        var target = endpoint
        for segment in path.split(separator: "/") {
            target = target.appendingPathComponent(String(segment))
        }
        guard var components = URLComponents(url: target, resolvingAgainstBaseURL: false) else {
            throw SubsonicError.invalidAddress
        }
        var items = [
            URLQueryItem(name: "u", value: session.username),
            URLQueryItem(name: "t", value: token),
            URLQueryItem(name: "s", value: chosenSalt),
            URLQueryItem(name: "v", value: Self.apiVersion),
            URLQueryItem(name: "c", value: Self.clientName),
            URLQueryItem(name: "f", value: "json")
        ]
        items.append(contentsOf: extraQuery)
        components.queryItems = items
        guard let finalURL = components.url else { throw SubsonicError.invalidAddress }
        return finalURL
    }

    private func request(
        _ path: String,
        session: SubsonicSession,
        extraQuery: [URLQueryItem] = []
    ) async throws -> SubsonicEnvelope {
        let url = try buildURL(path: path, session: session, extraQuery: extraQuery)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let response = try await transport(request, Self.defaultLimit)
        try Task.checkCancellation()
        if [401, 403].contains(response.statusCode) {
            throw SubsonicError.unauthorized(networkL("用户名或密码错误"))
        }
        guard (200..<300).contains(response.statusCode) else {
            throw SubsonicError.httpStatus(response.statusCode)
        }
        let wrapper: SubsonicResponseWrapper
        do {
            wrapper = try JSONDecoder().decode(SubsonicResponseWrapper.self, from: response.data)
        } catch {
            throw SubsonicError.invalidResponse
        }
        let envelope = wrapper.subsonicResponse
        if envelope.status.lowercased() == "ok" {
            return envelope
        }
        if let err = envelope.error {
            if [40, 41, 50].contains(err.code) {
                throw SubsonicError.unauthorized(err.message ?? networkL("用户名或密码错误"))
            }
            throw SubsonicError.serverError(code: err.code, message: err.message ?? "")
        }
        throw SubsonicError.invalidResponse
    }
}

private struct SubsonicResponseWrapper: Decodable {
    let subsonicResponse: SubsonicEnvelope

    enum CodingKeys: String, CodingKey {
        case subsonicResponse = "subsonic-response"
    }
}

private struct SubsonicEnvelope: Decodable {
    let status: String
    let version: String?
    let type: String?
    let serverVersion: String?
    let openSubsonic: Bool?
    let error: SubsonicAPIErrorPayload?
    let albumList2: SubsonicAlbumListPayload?
    let album: SubsonicAlbumDetailPayload?
    let artists: SubsonicArtistsPayload?
    let artist: SubsonicArtistDetailPayload?
    let playlists: SubsonicPlaylistsPayload?
    let playlist: SubsonicPlaylistDetailPayload?
    let searchResult3: SubsonicSearchPayload?
}

private struct SubsonicAPIErrorPayload: Decodable {
    let code: Int
    let message: String?
}

private struct SubsonicAlbumListPayload: Decodable {
    let album: [SubsonicAlbum]?
}

private struct SubsonicAlbumDetailPayload: Decodable {
    let id: String
    let name: String
    let artist: String?
    let artistId: String?
    let coverArt: String?
    let songCount: Int?
    let duration: Int?
    let year: Int?
    let genre: String?
    let song: [SubsonicSong]?

    var asAlbum: SubsonicAlbum {
        SubsonicAlbum(
            id: id,
            name: name,
            artist: artist,
            artistId: artistId,
            coverArt: coverArt,
            songCount: songCount,
            duration: duration,
            year: year,
            genre: genre
        )
    }
}

private struct SubsonicArtistsPayload: Decodable {
    let index: [SubsonicArtistIndexPayload]?
}

private struct SubsonicArtistIndexPayload: Decodable {
    let artist: [SubsonicArtist]?
}

private struct SubsonicArtistDetailPayload: Decodable {
    let id: String
    let name: String
    let coverArt: String?
    let albumCount: Int?
    let album: [SubsonicAlbum]?

    var asArtist: SubsonicArtist {
        SubsonicArtist(id: id, name: name, coverArt: coverArt, albumCount: albumCount)
    }
}

private struct SubsonicPlaylistsPayload: Decodable {
    let playlist: [SubsonicPlaylist]?
}

private struct SubsonicPlaylistDetailPayload: Decodable {
    let id: String
    let name: String
    let comment: String?
    let owner: String?
    let songCount: Int?
    let duration: Int?
    let coverArt: String?
    let entry: [SubsonicSong]?

    var asPlaylist: SubsonicPlaylist {
        SubsonicPlaylist(
            id: id,
            name: name,
            comment: comment,
            owner: owner,
            songCount: songCount,
            duration: duration,
            coverArt: coverArt
        )
    }
}

private struct SubsonicSearchPayload: Decodable {
    let artist: [SubsonicArtist]?
    let album: [SubsonicAlbum]?
    let song: [SubsonicSong]?
}

public struct SubsonicMusicQueueSnapshot: Codable, Equatable, Sendable {
    public let endpointURLString: String
    public let username: String
    public let songs: [SubsonicSong]
    public let currentSongID: String?
    public let repeatModeRaw: String
    public let shuffleEnabled: Bool
    public let transcodeModeRaw: String
    public let updatedAt: Date

    public init(
        endpointURLString: String,
        username: String,
        songs: [SubsonicSong],
        currentSongID: String?,
        repeatModeRaw: String = "off",
        shuffleEnabled: Bool = false,
        transcodeModeRaw: String = SubsonicTranscodeMode.raw.rawValue,
        updatedAt: Date = Date()
    ) {
        self.endpointURLString = endpointURLString
        self.username = username
        self.songs = Array(songs.prefix(500))
        self.currentSongID = currentSongID
        self.repeatModeRaw = repeatModeRaw
        self.shuffleEnabled = shuffleEnabled
        self.transcodeModeRaw = transcodeModeRaw
        self.updatedAt = updatedAt
    }

    public var currentIndex: Int {
        guard let currentSongID, let found = songs.firstIndex(where: { $0.id == currentSongID }) else {
            return 0
        }
        return found
    }

    public var transcodeMode: SubsonicTranscodeMode {
        SubsonicTranscodeMode(rawValue: transcodeModeRaw) ?? .raw
    }
}

/// Lightweight persistent music queue store keeping only song metadata (zero secrets or signed tokens).
public enum SubsonicMusicQueueStore {
    private static let keyPrefix = "nastart.subsonic.queue.v1."

    public static func storageKey(for endpoint: URL) -> String {
        let canonical = ((try? MediaServiceEndpoint(endpoint))?.url ?? endpoint).absoluteString
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
        let digest = SHA256.hash(data: Data(canonical.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        return keyPrefix + digest
    }

    public static func load(
        endpoint: URL,
        username: String,
        from defaults: UserDefaults = .standard
    ) -> SubsonicMusicQueueSnapshot? {
        guard let data = defaults.data(forKey: storageKey(for: endpoint)),
              let snapshot = try? JSONDecoder().decode(SubsonicMusicQueueSnapshot.self, from: data),
              snapshot.username == username,
              !snapshot.songs.isEmpty else {
            return nil
        }
        if let savedURL = URL(string: snapshot.endpointURLString),
           !MediaServiceEndpoint.matches(savedURL, endpoint) {
            return nil
        }
        return snapshot
    }

    public static func save(
        _ snapshot: SubsonicMusicQueueSnapshot,
        endpoint: URL,
        to defaults: UserDefaults = .standard
    ) {
        if snapshot.songs.isEmpty {
            clear(endpoint: endpoint, from: defaults)
            return
        }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: storageKey(for: endpoint))
    }

    public static func clear(endpoint: URL, from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey(for: endpoint))
    }
}
