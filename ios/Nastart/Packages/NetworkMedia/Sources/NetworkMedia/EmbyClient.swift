import Foundation

public struct EmbySession: Codable, Equatable, Sendable {
    public enum Authorization: String, Codable, Sendable { case password, apiKey }
    public let endpoint: URL
    public let serverID: String
    public let userID: String
    public let username: String
    public let token: String
    public let authorization: Authorization
}

public enum EmbyEntryKind: String, Decodable, Sendable {
    case collection = "CollectionFolder", folder = "Folder", series = "Series", season = "Season"
    case movie = "Movie", episode = "Episode", video = "Video", musicVideo = "MusicVideo", unknown

    public init(from decoder: Decoder) throws {
        self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .unknown
    }

    public var isVideo: Bool { [.movie, .episode, .video, .musicVideo].contains(self) }
}

public struct EmbyMediaEntry: Decodable, Identifiable, Sendable {
    public struct PlaybackUserData: Decodable, Equatable, Sendable {
        public let PlaybackPositionTicks: Int?
        public let PlayedPercentage: Double?
        public let Played: Bool?
        public let IsFavorite: Bool?
        public let LastPlayedDate: String?

        public func applying(_ confirmed: Self, action: EmbyClient.ItemAction) -> Self {
            switch action {
            case .favorite:
                return Self(PlaybackPositionTicks: PlaybackPositionTicks,
                            PlayedPercentage: PlayedPercentage, Played: Played,
                            IsFavorite: confirmed.IsFavorite, LastPlayedDate: LastPlayedDate)
            case .played:
                return Self(PlaybackPositionTicks: confirmed.PlaybackPositionTicks ?? 0,
                            PlayedPercentage: confirmed.PlayedPercentage, Played: confirmed.Played,
                            IsFavorite: confirmed.IsFavorite ?? IsFavorite, LastPlayedDate: confirmed.LastPlayedDate)
            }
        }
    }

    public struct Chapter: Decodable, Equatable, Sendable {
        public let Name: String?
        public let StartPositionTicks: Int?
    }

    public let Id: String
    public let Name: String
    public let `Type`: EmbyEntryKind?
    public let IsFolder: Bool?
    public let MediaType: String?
    public let CollectionType: String?
    public let ProductionYear: Int?
    public let Overview: String?
    public let SeriesId: String?
    public let SeasonId: String?
    public let ParentIndexNumber: Int?
    public let IndexNumber: Int?
    public let ImageTags: [String: String]?
    public let BackdropImageTags: [String]?
    public let RunTimeTicks: Int?
    public private(set) var UserData: PlaybackUserData?
    public let Chapters: [Chapter]?

    public var id: String { Id }
    public var isFolder: Bool {
        IsFolder == true || [.collection, .folder, .series, .season].contains(`Type` ?? .unknown)
    }
    public var isVideo: Bool { !isFolder && (MediaType == "Video" || `Type`?.isVideo == true) }
    public var duration: Double? { RunTimeTicks.flatMap { $0 > 0 ? Double($0) / 10_000_000 : nil } }
    public func applyingUserData(_ data: PlaybackUserData) -> Self {
        var item = self
        item.UserData = data
        return item
    }

    public var playbackChapters: [PlaybackChapter] {
        let raw = (Chapters ?? []).compactMap { chapter -> PlaybackChapter? in
            guard let ticks = chapter.StartPositionTicks, ticks >= 0 else { return nil }
            return PlaybackChapter(
                title: chapter.Name ?? "",
                startSeconds: Double(ticks) / 10_000_000
            )
        }
        return PlaybackChapterCatalogPolicy.normalize(raw, totalDuration: duration)
    }
}

public enum EmbyResumePosition {
    public static func ticks(for item: EmbyMediaEntry, localPosition: Double?, localUpdatedAt: Date?) -> Int {
        let data = item.UserData
        let duration = item.RunTimeTicks.flatMap { $0 > 0 ? $0 : nil }
        let serverTicks: Int
        if let position = data?.PlaybackPositionTicks {
            serverTicks = max(0, min(position, duration ?? position))
        } else if let duration, let percentage = data?.PlayedPercentage, percentage.isFinite {
            let fraction = max(0, min(1, percentage / 100))
            let position = Double(duration) * fraction
            serverTicks = position >= Double(duration) ? duration : Int(position)
        } else {
            serverTicks = 0
        }

        let serverUpdatedAt = data?.LastPlayedDate.flatMap { value -> Date? in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
        }
        if let localPosition, localPosition.isFinite, localPosition >= 0, let localUpdatedAt,
           serverUpdatedAt.map({ localUpdatedAt > $0 }) ?? (serverTicks == 0 && data?.Played != true) {
            let ticks = localPosition * 10_000_000
            let maximum = duration ?? Int.max
            return ticks >= Double(maximum) ? maximum : Int(ticks)
        }
        if data?.Played == true, let duration, serverTicks >= duration { return 0 }
        return serverTicks
    }
}

public struct EmbyMediaTrack: Decodable, Sendable {
    public let Index: Int?
    public let `Type`: String?
    public let DisplayTitle: String?
    public let Title: String?
    public let Language: String?
    public let Codec: String?
    public let IsExternal: Bool?
}

public struct EmbyClient: Sendable {
    public enum Failure: Error, Equatable {
        case http(Int), wrongServer, invalidCredentials, noPlayableStream
    }

    public struct User: Decodable, Identifiable, Sendable {
        public let Id: String
        public let Name: String
        public var id: String { Id }
    }

    public struct Page: Decodable, Sendable {
        public let Items: [EmbyMediaEntry]
        public let TotalRecordCount: Int?
    }

    public struct Playback: Sendable {
        public enum Method: String, Sendable { case direct = "DirectPlay", transcode = "Transcode" }
        public let url: URL
        public let fileExtension: String
        public let mediaSourceID: String
        public let playSessionID: String
        public let method: Method
        public let tracks: [EmbyMediaTrack]
        public let defaultSubtitleStreamIndex: Int?
    }

    public enum PlaybackEvent: Sendable {
        case start(positionTicks: Int)
        case progress(positionTicks: Int, paused: Bool)
        case stop(positionTicks: Int, failed: Bool)
    }

    private struct Login: Decodable {
        let User: User
        let AccessToken: String
        let ServerId: String
    }

    private struct PlaybackInfo: Decodable {
        struct Source: Decodable {
            let Id: String
            let Container: String?
            let SupportsDirectPlay: Bool?
            let TranscodingUrl: String?
            let MediaStreams: [EmbyMediaTrack]?
            let DefaultSubtitleStreamIndex: Int?
        }
        let MediaSources: [Source]?
        let PlaySessionId: String?
    }

    private let wire: MediaBrowserClient
    private let deviceID: String
    private let version: String
    public var endpoint: URL { wire.endpoint }

    /// Both bare server URLs and reverse proxies using /emby are accepted.
    /// Probe the exact configured path first, then its Emby API alias.
    public static func endpoints(startingAt endpoint: URL) -> [URL] {
        guard (try? MediaServiceEndpoint(endpoint)) != nil else { return [] }
        if endpoint.path.split(separator: "/").last?.lowercased() == "emby" { return [endpoint] }
        return [endpoint, endpoint.appendingPathComponent("emby")]
    }

    public init(endpoint: URL, deviceID: String, version: String, trustedCertificate: Data? = nil) throws {
        try self.init(endpoint: endpoint, deviceID: deviceID, version: version,
                      transport: MediaBrowserClient.transport(certificate: trustedCertificate, deadline: 15))
    }

    init(endpoint: URL, deviceID: String, version: String, transport: @escaping MediaBrowserClient.Transport) throws {
        guard MediaBrowserClient.identifier(deviceID),
              !version.isEmpty, version.count <= 32,
              version.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else {
            throw NetworkMediaError.invalidAddress
        }
        wire = try MediaBrowserClient(endpoint: endpoint, flavor: .emby, transport: transport)
        self.deviceID = deviceID
        self.version = version
    }

    public func serverIdentity() async throws -> String {
        let bytes = try await send(wire.request(["System", "Info", "Public"]), limit: 128 * 1024)
        guard let identity = try MediaServiceIdentityParser.parse(bytes, family: .emby),
              identity.product == .emby, let id = identity.serverID else { throw Failure.wrongServer }
        return id
    }

    public func signIn(username: String, password: String) async throws -> EmbySession {
        let serverID = try await serverIdentity()
        let result: Login = try await decode(["Users", "AuthenticateByName"],
            body: ["Username": username, "Pw": password])
        guard result.ServerId == serverID else { throw Failure.wrongServer }
        return try makeSession(user: result.User, serverID: serverID, token: result.AccessToken, authorization: .password)
    }

    public func users(apiKey: String) async throws -> [User] {
        _ = try await serverIdentity()
        try Self.validate(token: apiKey)
        let users: [User] = try await decode(["Users"], token: apiKey)
        return users.filter { MediaBrowserClient.identifier($0.id) }
    }

    public func signIn(apiKey: String, userID: String) async throws -> EmbySession {
        let serverID = try await serverIdentity()
        try Self.validate(token: apiKey)
        try Self.validate(id: userID)
        let user: User = try await decode(["Users", userID], token: apiKey)
        guard user.id == userID else { throw Failure.invalidCredentials }
        let session = try makeSession(user: user, serverID: serverID, token: apiKey, authorization: .apiKey)
        _ = try await views(session)
        return session
    }

    public func restore(_ session: EmbySession) async throws -> [EmbyMediaEntry] {
        try validate(session)
        guard try await serverIdentity() == session.serverID else { throw Failure.wrongServer }
        return try await views(session)
    }

    public func logout(_ session: EmbySession) async throws {
        try validate(session)
        guard session.authorization == .password, try await serverIdentity() == session.serverID else { return }
        _ = try await send(try request(["Sessions", "Logout"], session: session, body: [:]))
    }

    public func views(_ session: EmbySession) async throws -> [EmbyMediaEntry] {
        try validate(session)
        let page: Page = try await decode(["Users", session.userID, "Views"], session: session)
        return page.Items
    }

    public func items(_ session: EmbySession, parentID: String? = nil, start: Int = 0,
                      limit: Int = 48, resuming: Bool = false, searchTerm: String? = nil,
                      favoritesOnly: Bool = false) async throws -> Page {
        try validate(session)
        if let parentID { try Self.validate(id: parentID) }
        var query: [URLQueryItem] = [
            .init(name: "StartIndex", value: String(max(0, start))),
            .init(name: "Limit", value: String(min(max(1, limit), 100))),
            .init(name: "EnableTotalRecordCount", value: "true"),
            .init(name: "EnableUserData", value: "true"),
            .init(name: "EnableImages", value: "true"),
            .init(name: "Fields", value: "Overview,Chapters"),
            .init(name: "SortBy", value: resuming ? "DatePlayed" : "SortName"),
            .init(name: "SortOrder", value: resuming ? "Descending" : "Ascending")
        ]
        if let parentID { query.append(.init(name: "ParentId", value: parentID)) }
        if favoritesOnly {
            query += [
                .init(name: "Recursive", value: "true"),
                .init(name: "IsFavorite", value: "true"),
                .init(name: "IncludeItemTypes", value: "Movie,Series,Episode,Video,MusicVideo")
            ]
        } else if resuming {
            query += [.init(name: "Recursive", value: "true"), .init(name: "Filters", value: "IsResumable"),
                      .init(name: "MediaTypes", value: "Video")]
        } else if let searchTerm = searchTerm?.trimmingCharacters(in: .whitespacesAndNewlines), !searchTerm.isEmpty {
            query += [
                .init(name: "Recursive", value: "true"),
                .init(name: "SearchTerm", value: searchTerm),
                .init(name: "IncludeItemTypes", value: "Movie,Series,Episode,Video")
            ]
        }
        return try await decode(["Users", session.userID, "Items"], query: query, session: session)
    }

    public enum ItemAction: Sendable {
        case favorite(Bool)
        case played(Bool)

        fileprivate var resource: String {
            switch self {
            case .favorite: return "FavoriteItems"
            case .played: return "PlayedItems"
            }
        }

        fileprivate var enabled: Bool {
            switch self {
            case .favorite(let value), .played(let value): return value
            }
        }

        fileprivate func confirms(_ data: EmbyMediaEntry.PlaybackUserData) -> Bool {
            switch self {
            case .favorite(let value): return data.IsFavorite == value
            case .played(let value): return data.Played == value
            }
        }
    }

    public func updateItem(_ session: EmbySession, itemID: String,
                           action: ItemAction) async throws -> EmbyMediaEntry.PlaybackUserData {
        try validate(session)
        try Self.validate(id: itemID)
        var request = try request(["Users", session.userID, action.resource, itemID], session: session)
        request.httpMethod = action.enabled ? "POST" : "DELETE"
        let bytes = try await send(request)
        if let data = try? JSONDecoder().decode(EmbyMediaEntry.PlaybackUserData.self, from: bytes),
           action.confirms(data) {
            return data
        }
        // Some servers return an empty body after a successful mutation.
        let item = try await detail(session, itemID: itemID)
        guard let data = item.UserData, action.confirms(data) else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    public func detail(_ session: EmbySession, itemID: String) async throws -> EmbyMediaEntry {
        try validate(session)
        try Self.validate(id: itemID)
        return try await decode(
            ["Users", session.userID, "Items", itemID],
            query: [
                .init(name: "Fields", value: "Overview,Chapters"),
                .init(name: "EnableUserData", value: "true")
            ],
            session: session
        )
    }

    public func episodes(_ session: EmbySession, seriesID: String) async throws -> [EmbyMediaEntry] {
        try validate(session)
        try Self.validate(id: seriesID)
        let query: [URLQueryItem] = [
            .init(name: "UserId", value: session.userID),
            .init(name: "Fields", value: "Overview,Chapters"),
            .init(name: "EnableUserData", value: "true"),
            .init(name: "EnableImages", value: "true"),
            .init(name: "Limit", value: "100")
        ]
        var result: [EmbyMediaEntry] = []
        var seen = Set<String>()
        var start = 0
        var total: Int?
        while true {
            try Task.checkCancellation()
            let page: Page = try await decode(
                ["Shows", seriesID, "Episodes"],
                query: query + [.init(name: "StartIndex", value: String(start))],
                session: session
            )
            try Task.checkCancellation()
            total = page.TotalRecordCount ?? total
            if page.Items.isEmpty {
                if let total, start < total { throw URLError(.badServerResponse) }
                return result
            }

            let newItems = page.Items.filter { seen.insert($0.id).inserted }
            guard !newItems.isEmpty else { throw URLError(.badServerResponse) }
            result.append(contentsOf: newItems)
            // Servers can return fewer entries than requested. Use the raw page
            // length for the next offset and keep reading if there is no total.
            start += page.Items.count
            if let total, start >= total { return result }
        }
    }

    public func artwork(_ session: EmbySession, item: EmbyMediaEntry, maxWidth: Int = 720) async throws -> Data? {
        guard let tag = item.ImageTags?["Primary"] else { return nil }
        try validate(session)
        try Self.validate(id: item.id)
        let query: [URLQueryItem] = [.init(name: "MaxWidth", value: String(maxWidth)), .init(name: "tag", value: tag)]
        var request = try request(["Items", item.id, "Images", "Primary"], query: query, session: session)
        request.setValue("image/jpeg,image/png", forHTTPHeaderField: "Accept")
        let data = try await send(request, limit: LocalArtworkReference.maximumBytes)
        try LocalArtworkDecoder.validate(data)
        return data
    }

    public func logo(_ session: EmbySession, item: EmbyMediaEntry, maxWidth: Int = 800) async throws -> Data? {
        guard let tag = item.ImageTags?["Logo"] else { return nil }
        try validate(session)
        try Self.validate(id: item.id)
        let query: [URLQueryItem] = [.init(name: "MaxWidth", value: String(maxWidth)), .init(name: "tag", value: tag)]
        var request = try request(["Items", item.id, "Images", "Logo"], query: query, session: session)
        request.setValue("image/png,image/webp", forHTTPHeaderField: "Accept")
        let data = try await send(request, limit: LocalArtworkReference.maximumBytes)
        try LocalArtworkDecoder.validate(data)
        return data
    }

    public func livePreviewSource(
        _ session: EmbySession,
        item: EmbyMediaEntry,
        allowClip: Bool
    ) async -> MediaLivePreviewSource? {
        guard (try? validate(session)) != nil, (try? Self.validate(id: item.id)) != nil else { return nil }
        if let req = try? request(["Users", session.userID, "Items", item.id, "LocalTrailers"], session: session),
           let data = try? await send(req),
           let trailers = try? JSONDecoder().decode([EmbyMediaEntry].self, from: data),
           let trailer = trailers.first,
           let playback = try? await playback(session, itemID: trailer.id) {
            return MediaLivePreviewSource(url: playback.url, kind: .trailer)
        }
        guard allowClip, item.isVideo,
              let duration = item.duration,
              let startSeconds = MediaLivePreviewSource.highlightStartSeconds(forDuration: duration) else {
            return nil
        }
        let ticks = Int64(startSeconds * 10_000_000)
        let url = wire.url(["Videos", item.id, "master.m3u8"], query: [
            .init(name: "MediaSourceId", value: item.id),
            .init(name: "VideoCodec", value: "h264"),
            .init(name: "AudioCodec", value: "aac"),
            .init(name: "VideoBitRate", value: "4000000"),
            .init(name: "MaxWidth", value: "1280"),
            .init(name: "MaxHeight", value: "720"),
            .init(name: "StartTimeTicks", value: String(ticks)),
            .init(name: "TranscodingMaxAudioChannels", value: "2"),
            .init(name: "api_key", value: session.token)
        ])
        return MediaLivePreviewSource(url: url, kind: .highlightClip, clipDuration: 12)
    }

    public func playback(_ session: EmbySession, itemID: String,
                         transcodeOnly: Bool = false, mediaSourceID: String? = nil) async throws -> Playback {
        try validate(session)
        try Self.validate(id: itemID)
        if let mediaSourceID { try Self.validate(id: mediaSourceID) }
        let bitrate = 20_000_000
        var body: [String: Any] = [
            "UserId": session.userID, "IsPlayback": true, "AutoOpenLiveStream": false,
            "EnableDirectPlay": !transcodeOnly, "EnableDirectStream": false, "EnableTranscoding": true,
            "StartTimeTicks": 0, "MaxStreamingBitrate": bitrate,
            "DeviceProfile": [
                "Name": "Nastart", "SupportedMediaTypes": "Video", "MaxStreamingBitrate": bitrate,
                "DirectPlayProfiles": [["Type": "Video", "Container": "mp4,m4v,mov,mkv,webm,avi,mpeg,ts,m2ts"]],
                "TranscodingProfiles": [["Type": "Video", "Container": "ts", "Protocol": "hls",
                    "VideoCodec": "h264", "AudioCodec": "aac", "Context": "Streaming", "MaxAudioChannels": "2"]]
            ]
        ]
        if let mediaSourceID { body["MediaSourceId"] = mediaSourceID }
        let info: PlaybackInfo = try await decode(["Items", itemID, "PlaybackInfo"],
            query: [.init(name: "UserId", value: session.userID)], session: session, body: body)
        guard let playSessionID = info.PlaySessionId, !playSessionID.isEmpty else { throw Failure.noPlayableStream }
        let sources = (info.MediaSources ?? []).filter {
            MediaBrowserClient.identifier($0.Id) && (mediaSourceID == nil || $0.Id == mediaSourceID)
        }
        if !transcodeOnly, let source = sources.first(where: { $0.SupportsDirectPlay == true }) {
            let ext = source.Container?.lowercased().split(separator: ",").first.map(String.init)
                .flatMap { MediaBrowserClient.identifier($0) ? $0 : nil } ?? ""
            let url = wire.url(["Videos", itemID, ext.isEmpty ? "stream" : "stream." + ext], query: [
                .init(name: "Static", value: "true"), .init(name: "MediaSourceId", value: source.Id),
                .init(name: "PlaySessionId", value: playSessionID), .init(name: "DeviceId", value: deviceID),
                .init(name: "api_key", value: session.token)
            ])
            return .init(url: url, fileExtension: ext, mediaSourceID: source.Id, playSessionID: playSessionID,
                         method: .direct, tracks: source.MediaStreams ?? [],
                         defaultSubtitleStreamIndex: source.DefaultSubtitleStreamIndex)
        }
        for source in sources {
            if let path = source.TranscodingUrl, let url = transcodeURL(path, token: session.token) {
                return .init(url: url, fileExtension: "m3u8", mediaSourceID: source.Id, playSessionID: playSessionID,
                             method: .transcode, tracks: [], defaultSubtitleStreamIndex: nil)
            }
        }
        throw Failure.noPlayableStream
    }

    public func report(_ event: PlaybackEvent, session: EmbySession, itemID: String, playback: Playback) async throws {
        try validate(session)
        try Self.validate(id: itemID)
        let path: [String]
        let position: Int
        var usesDelete = false
        var body: [String: Any] = [
            "ItemId": itemID, "MediaSourceId": playback.mediaSourceID,
            "PlaySessionId": playback.playSessionID, "PlayMethod": playback.method.rawValue, "CanSeek": true
        ]
        switch event {
        case .start(let ticks):
            position = ticks
            path = session.authorization == .password ? ["Sessions", "Playing"] : ["Users", session.userID, "PlayingItems", itemID]
        case .progress(let ticks, let paused):
            position = ticks
            body["IsPaused"] = paused
            path = session.authorization == .password ? ["Sessions", "Playing", "Progress"] : ["Users", session.userID, "PlayingItems", itemID, "Progress"]
        case .stop(let ticks, let failed):
            // An API key is a server credential. Scope the write explicitly to
            // the chosen user, and never mark a failed playback as watched.
            if failed, session.authorization == .apiKey { return }
            position = ticks
            body["Failed"] = failed
            usesDelete = session.authorization == .apiKey
            path = usesDelete ? ["Users", session.userID, "PlayingItems", itemID] : ["Sessions", "Playing", "Stopped"]
        }
        body["PositionTicks"] = max(0, position)
        let query: [URLQueryItem] = session.authorization == .password ? [] : body.compactMap { key, value in
            guard ["PositionTicks", "MediaSourceId", "PlaySessionId", "PlayMethod", "CanSeek", "IsPaused"].contains(key) else { return nil }
            return .init(name: key, value: String(describing: value))
        }
        var request = try request(path, query: query, session: session, body: usesDelete ? nil : body)
        if usesDelete { request.httpMethod = "DELETE" }
        _ = try await send(request)
    }

    public func stopTranscoding(_ playback: Playback, session: EmbySession) async throws {
        guard playback.method == .transcode else { return }
        try validate(session)
        var request = try request(["Videos", "ActiveEncodings"], query: [
            .init(name: "DeviceId", value: deviceID), .init(name: "PlaySessionId", value: playback.playSessionID)
        ], session: session)
        request.httpMethod = "DELETE"
        _ = try await send(request)
    }

    private func transcodeURL(_ path: String, token: String) -> URL? {
        guard let base = URL(string: endpoint.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/") else { return nil }
        // Emby may return a relative API path or a root-relative one. Keep
        // generated /Videos paths under the verified reverse-proxy base.
        var relative = path
        if path.lowercased().hasPrefix("/videos/") {
            relative = String(path.dropFirst())
        } else if path.lowercased().hasPrefix("/emby/videos/"),
                  endpoint.path.lowercased().split(separator: "/").last == "emby" {
            relative = String(path.dropFirst("/emby/".count))
        }
        guard let url = URL(string: relative, relativeTo: base)?.absoluteURL,
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme?.lowercased() == endpoint.scheme?.lowercased(),
              parts.host?.lowercased() == endpoint.host?.lowercased(),
              (parts.port ?? (parts.scheme == "https" ? 443 : 80)) == (endpoint.port ?? (endpoint.scheme == "https" ? 443 : 80)),
              parts.user == nil, parts.password == nil, parts.fragment == nil,
              url.pathExtension.lowercased() == "m3u8" else { return nil }
        var query = (parts.queryItems ?? []).filter { $0.name.lowercased() != "api_key" }
        query.append(.init(name: "api_key", value: token))
        parts.queryItems = query
        return parts.url
    }

    private func makeSession(user: User, serverID: String, token: String,
                             authorization: EmbySession.Authorization) throws -> EmbySession {
        try Self.validate(id: user.id)
        try Self.validate(token: token)
        return .init(endpoint: endpoint, serverID: serverID, userID: user.id, username: user.Name,
                     token: token, authorization: authorization)
    }

    private func validate(_ session: EmbySession) throws {
        guard MediaServiceEndpoint.matches(session.endpoint, endpoint) else { throw Failure.wrongServer }
        try Self.validate(id: session.userID)
        try Self.validate(token: session.token)
    }

    private static func validate(id: String) throws {
        guard MediaBrowserClient.identifier(id) else { throw NetworkMediaError.invalidAddress }
    }

    private static func validate(token: String) throws {
        guard !token.isEmpty, token.count <= 8192,
              !token.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
            throw Failure.invalidCredentials
        }
    }

    private func request(_ path: [String], query: [URLQueryItem] = [], session: EmbySession? = nil,
                         token: String? = nil, body: [String: Any]? = nil) throws -> URLRequest {
        var request = wire.request(path, query: query, token: session?.token ?? token, deviceID: deviceID,
                                   userID: session?.userID, version: version)
        if let body {
            request.httpMethod = "POST"
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private func decode<T: Decodable>(_ path: [String], query: [URLQueryItem] = [], session: EmbySession? = nil,
                                      token: String? = nil, body: [String: Any]? = nil) async throws -> T {
        let bytes = try await send(try request(path, query: query, session: session, token: token, body: body))
        return try JSONDecoder().decode(T.self, from: bytes)
    }

    private func send(_ request: URLRequest, limit: Int = 2 * 1024 * 1024) async throws -> Data {
        let response = try await wire.send(request, limit: limit)
        guard (200...299).contains(response.statusCode) else { throw Failure.http(response.statusCode) }
        return response.data
    }
}
