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

public struct AudioStationSong: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let path: String
    public let codec: String
    public let artist: String?
    public let album: String?
    public let albumArtist: String?
    public let trackNumber: Int?
    public let discNumber: Int?
    public let year: Int?
    public let durationSeconds: Double?
    public let bitrateKbps: Int?
    public let sampleRateHz: Int?
    public let filesize: Int64?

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
}

public struct AudioStationAlbum: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { "\(albumArtist ?? "")|\(name)|\(year ?? 0)" }
    public let name: String
    public let albumArtist: String?
    public let displayArtist: String?
    public let year: Int?
    public let songCount: Int?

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

public struct AudioStationFolderEntry: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let path: String
    public let isFolder: Bool
    public let song: AudioStationSong?
}

public struct AudioStationPlaylist: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let type: String?
    public let sharingStatus: String?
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
        let rows = ((body["data"] as? [String: Any])?["albums"] as? [[String: Any]]) ?? []
        return rows.compactMap { row in
            guard let name = nonEmptyString(row["name"]) else { return nil }
            let additional = row["additional"] as? [String: Any]
            let year = intValue(row["year"]).flatMap { $0 > 0 ? $0 : nil }
            let songCount = intValue(row["song_count"] ?? additional?["song_count"]).flatMap { $0 > 0 ? $0 : nil }
            return AudioStationAlbum(
                name: name,
                albumArtist: nonEmptyString(row["album_artist"]),
                displayArtist: nonEmptyString(row["display_artist"]) ?? nonEmptyString(row["artist"]),
                year: year,
                songCount: songCount
            )
        }
    }

    public func artists(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100, keyword: String? = nil) async throws -> [AudioStationArtist] {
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
        let rows = ((body["data"] as? [String: Any])?["artists"] as? [[String: Any]]) ?? []
        return rows.compactMap { nonEmptyString($0["name"]).map { AudioStationArtist(name: $0) } }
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
        let endpoint = session.endpoint(for: "SYNO.AudioStation.Song", fallbackPath: "AudioStation/song.cgi", preferredVersion: 3)
        let trimmedKeyword = keyword?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasFilter = (album != nil) || (artist != nil) || (trimmedKeyword?.isEmpty == false)
        var items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Song"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "method", value: hasFilter ? "list" : "list"),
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
        let body = try await requestJSONData(baseURL: session.baseURL, cgiPath: endpoint.path, queryItems: items)
        let rows = ((body["data"] as? [String: Any])?["songs"] as? [[String: Any]]) ?? []
        return rows.compactMap(parseSong)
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
        return rows.compactMap { row in
            guard let id = nonEmptyString(row["id"]),
                  let title = nonEmptyString(row["title"]) else { return nil }
            let isFolder = (row["is_dir"] as? Bool) ?? ((row["type"] as? String) == "folder")
            let path = nonEmptyString(row["path"]) ?? title
            let song = isFolder ? nil : parseSong(row)
            return AudioStationFolderEntry(id: id, name: title, path: path, isFolder: isFolder, song: song)
        }
    }

    public func playlists(_ session: AudioStationSession, offset: Int = 0, limit: Int = 100) async throws -> [AudioStationPlaylist] {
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
        let rows = ((body["data"] as? [String: Any])?["playlists"] as? [[String: Any]]) ?? []
        return rows.compactMap { row in
            guard let id = nonEmptyString(row["id"]),
                  let name = nonEmptyString(row["name"]) else { return nil }
            return AudioStationPlaylist(
                id: id,
                name: name,
                type: nonEmptyString(row["type"]),
                sharingStatus: nonEmptyString(row["sharing_status"])
            )
        }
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
        var items = [
            URLQueryItem(name: "api", value: "SYNO.AudioStation.Cover"),
            URLQueryItem(name: "version", value: String(endpoint.version)),
            URLQueryItem(name: "method", value: "getcover"),
            URLQueryItem(name: "album_name", value: album.name),
            URLQueryItem(name: "_sid", value: session.sid),
        ]
        if let artist = album.albumArtist ?? album.displayArtist, !artist.isEmpty {
            items.append(URLQueryItem(name: "album_artist_name", value: artist))
        }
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

    private func requestJSONData(baseURL: URL, cgiPath: String, queryItems: [URLQueryItem]) async throws -> [String: Any] {
        guard let url = buildURL(baseURL: baseURL, cgiPath: cgiPath, queryItems: queryItems) else {
            throw AudioStationError.invalidAddress
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        return try await executeJSONRequest(request)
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

    private func executeJSONRequest(_ request: URLRequest) async throws -> [String: Any] {
        let (data, http) = try await send(request)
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

        return AudioStationSong(
            id: id,
            title: title,
            path: path,
            codec: codec == "song" ? URL(fileURLWithPath: path).pathExtension.lowercased() : codec,
            artist: nonEmptyString(tag["artist"]),
            album: nonEmptyString(tag["album"]),
            albumArtist: nonEmptyString(tag["album_artist"]),
            trackNumber: intValue(tag["track"]),
            discNumber: intValue(tag["disc"]),
            year: intValue(tag["year"]),
            durationSeconds: doubleValue(audio["duration"]),
            bitrateKbps: intValue(audio["bitrate"]),
            sampleRateHz: intValue(audio["frequency"]),
            filesize: int64Value(audio["filesize"])
        )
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
