import Foundation

public struct PlexAccountSession: Codable, Equatable, Sendable {
    public let authToken: String
    public let clientIdentifier: String
    public let username: String?
    public let email: String?

    public init(
        authToken: String,
        clientIdentifier: String,
        username: String? = nil,
        email: String? = nil
    ) {
        self.authToken = authToken
        self.clientIdentifier = clientIdentifier
        self.username = username
        self.email = email
    }
}

public struct PlexPINChallenge: Codable, Equatable, Sendable {
    public let id: Int
    public let code: String
    public let clientIdentifier: String
    public let expiresAt: Date?

    public init(id: Int, code: String, clientIdentifier: String, expiresAt: Date? = nil) {
        self.id = id
        self.code = code
        self.clientIdentifier = clientIdentifier
        self.expiresAt = expiresAt
    }

    public var authURL: URL {
        var components = URLComponents(string: "https://app.plex.tv/auth")!
        var fragmentItems = URLComponents()
        fragmentItems.queryItems = [
            URLQueryItem(name: "clientID", value: clientIdentifier),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "context[device][product]", value: "Nastart")
        ]
        let query = fragmentItems.percentEncodedQuery ?? ""
        components.percentEncodedFragment = "?\(query)"
        return components.url!
    }

    public var linkURL: URL {
        URL(string: "https://plex.tv/link")!
    }
}

public struct PlexServerConnection: Codable, Equatable, Hashable, Sendable {
    public let uri: URL
    public let protocolName: String
    public let local: Bool
    public let relay: Bool

    public init(uri: URL, protocolName: String, local: Bool, relay: Bool) {
        self.uri = uri
        self.protocolName = protocolName
        self.local = local
        self.relay = relay
    }
}

public struct PlexServerResource: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let accessToken: String
    public let owned: Bool
    public let connections: [PlexServerConnection]

    public init(
        id: String,
        name: String,
        accessToken: String,
        owned: Bool,
        connections: [PlexServerConnection]
    ) {
        self.id = id
        self.name = name
        self.accessToken = accessToken
        self.owned = owned
        self.connections = connections
    }

    public func orderedConnections(prefersLocal: Bool) -> [PlexServerConnection] {
        connections.sorted { lhs, rhs in
            if lhs.relay != rhs.relay { return !lhs.relay && rhs.relay }
            if lhs.local != rhs.local { return prefersLocal ? lhs.local : !lhs.local }
            if lhs.protocolName != rhs.protocolName {
                return lhs.protocolName.lowercased() == "https"
            }
            return lhs.uri.absoluteString < rhs.uri.absoluteString
        }
    }
}

public struct PlexServerSession: Codable, Equatable, Sendable {
    public let endpoint: URL
    public let serverID: String
    public let serverName: String
    public let token: String
    public let clientIdentifier: String
    public let username: String?

    public init(
        endpoint: URL,
        serverID: String,
        serverName: String,
        token: String,
        clientIdentifier: String,
        username: String? = nil
    ) {
        self.endpoint = endpoint
        self.serverID = serverID
        self.serverName = serverName
        self.token = token
        self.clientIdentifier = clientIdentifier
        self.username = username
    }
}

public struct PlexLibrarySection: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let type: String

    public init(id: String, title: String, type: String) {
        self.id = id
        self.title = title
        self.type = type
    }

    public var isVideoLibrary: Bool {
        ["movie", "show"].contains(type.lowercased())
    }
}

public struct PlexStream: Identifiable, Equatable, Hashable, Sendable {
    public let id: Int
    public let streamType: Int
    public let codec: String?
    public let language: String?
    public let displayTitle: String?
    public let selected: Bool
    public let index: Int?

    public init(
        id: Int,
        streamType: Int,
        codec: String? = nil,
        language: String? = nil,
        displayTitle: String? = nil,
        selected: Bool = false,
        index: Int? = nil
    ) {
        self.id = id
        self.streamType = streamType
        self.codec = codec
        self.language = language
        self.displayTitle = displayTitle
        self.selected = selected
        self.index = index
    }
}

public struct PlexPart: Identifiable, Equatable, Hashable, Sendable {
    public let id: Int
    public let key: String
    public let container: String?
    public let size: Int64?
    public let streams: [PlexStream]

    public init(
        id: Int,
        key: String,
        container: String? = nil,
        size: Int64? = nil,
        streams: [PlexStream] = []
    ) {
        self.id = id
        self.key = key
        self.container = container
        self.size = size
        self.streams = streams
    }
}

public struct PlexMedia: Equatable, Hashable, Sendable {
    public let id: Int?
    public let container: String?
    public let videoCodec: String?
    public let audioCodec: String?
    public let videoResolution: String?
    public let parts: [PlexPart]

    public init(
        id: Int? = nil,
        container: String? = nil,
        videoCodec: String? = nil,
        audioCodec: String? = nil,
        videoResolution: String? = nil,
        parts: [PlexPart] = []
    ) {
        self.id = id
        self.container = container
        self.videoCodec = videoCodec
        self.audioCodec = audioCodec
        self.videoResolution = videoResolution
        self.parts = parts
    }
}

public struct PlexChapter: Equatable, Hashable, Sendable {
    public let tag: String?
    public let index: Int?
    public let startTimeOffsetMs: Int?
    public let endTimeOffsetMs: Int?

    public init(
        tag: String? = nil,
        index: Int? = nil,
        startTimeOffsetMs: Int? = nil,
        endTimeOffsetMs: Int? = nil
    ) {
        self.tag = tag
        self.index = index
        self.startTimeOffsetMs = startTimeOffsetMs
        self.endTimeOffsetMs = endTimeOffsetMs
    }
}

public struct PlexMediaItem: Identifiable, Equatable, Hashable, Sendable {
    public let ratingKey: String
    public let key: String
    public let type: String
    public let title: String
    public let parentTitle: String?
    public let grandparentTitle: String?
    public let parentRatingKey: String?
    public let grandparentRatingKey: String?
    public let index: Int?
    public let parentIndex: Int?
    public let year: Int?
    public let summary: String?
    public let thumb: String?
    public let art: String?
    public let durationMs: Int?
    public let viewOffsetMs: Int?
    public let viewCount: Int?
    public let lastViewedAt: Int?
    public let updatedAt: Int?
    public let media: [PlexMedia]
    public let chapters: [PlexChapter]

    public var id: String { ratingKey }

    public var playbackChapters: [PlaybackChapter] {
        let totalDuration = durationMs.flatMap { $0 > 0 ? Double($0) / 1000 : nil }
        let raw = chapters.compactMap { chapter -> PlaybackChapter? in
            guard let startMs = chapter.startTimeOffsetMs, startMs >= 0 else { return nil }
            let endSeconds = chapter.endTimeOffsetMs.flatMap { $0 > startMs ? Double($0) / 1000 : nil }
            let fallbackTitle = chapter.index.map { "章节 \($0)" } ?? ""
            return PlaybackChapter(
                title: (chapter.tag?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    ? (chapter.tag ?? "")
                    : fallbackTitle,
                startSeconds: Double(startMs) / 1000,
                endSeconds: endSeconds
            )
        }
        return PlaybackChapterCatalogPolicy.normalize(raw, totalDuration: totalDuration)
    }

    public init(
        ratingKey: String,
        key: String,
        type: String,
        title: String,
        parentTitle: String? = nil,
        grandparentTitle: String? = nil,
        parentRatingKey: String? = nil,
        grandparentRatingKey: String? = nil,
        index: Int? = nil,
        parentIndex: Int? = nil,
        year: Int? = nil,
        summary: String? = nil,
        thumb: String? = nil,
        art: String? = nil,
        durationMs: Int? = nil,
        viewOffsetMs: Int? = nil,
        viewCount: Int? = nil,
        lastViewedAt: Int? = nil,
        updatedAt: Int? = nil,
        media: [PlexMedia] = [],
        chapters: [PlexChapter] = []
    ) {
        self.ratingKey = ratingKey
        self.key = key
        self.type = type
        self.title = title
        self.parentTitle = parentTitle
        self.grandparentTitle = grandparentTitle
        self.parentRatingKey = parentRatingKey
        self.grandparentRatingKey = grandparentRatingKey
        self.index = index
        self.parentIndex = parentIndex
        self.year = year
        self.summary = summary
        self.thumb = thumb
        self.art = art
        self.durationMs = durationMs
        self.viewOffsetMs = viewOffsetMs
        self.viewCount = viewCount
        self.lastViewedAt = lastViewedAt
        self.updatedAt = updatedAt
        self.media = media
        self.chapters = chapters
    }

    public var isContainer: Bool {
        ["show", "season"].contains(type.lowercased())
    }

    public var isPlayableVideo: Bool {
        ["movie", "episode", "clip"].contains(type.lowercased())
    }

    public var durationSeconds: Double? {
        guard let durationMs, durationMs > 0 else { return nil }
        return Double(durationMs) / 1_000.0
    }

    public var resumeSeconds: Double? {
        guard let viewOffsetMs, viewOffsetMs > 0 else { return nil }
        let sec = Double(viewOffsetMs) / 1_000.0
        if let durationSeconds, sec >= durationSeconds - 5 { return nil }
        return sec
    }

    public var serverResumeTimestamp: Date? {
        guard let epoch = lastViewedAt ?? updatedAt, epoch > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(epoch))
    }

    public var displaySubtitle: String? {
        if type.lowercased() == "episode" {
            var parts: [String] = []
            if let show = grandparentTitle, !show.isEmpty { parts.append(show) }
            if let s = parentIndex, let e = index {
                parts.append(String(format: "S%02dE%02d", s, e))
            } else if let e = index {
                parts.append("E\(e)")
            }
            return parts.isEmpty ? parentTitle : parts.joined(separator: " · ")
        }
        var parts: [String] = []
        if let year { parts.append(String(year)) }
        if let res = media.first?.videoResolution, !res.isEmpty {
            parts.append(res.uppercased())
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

public enum PlexResumePosition {
    public static func seconds(
        for item: PlexMediaItem,
        localPosition: Double?,
        localUpdatedAt: Date?
    ) -> Double? {
        let serverResume = item.resumeSeconds
        let duration = item.durationSeconds
        let validLocal: Double? = {
            guard let localPosition, localPosition.isFinite, localPosition >= 3 else { return nil }
            if let duration, localPosition >= duration - 5 { return nil }
            return localPosition
        }()

        if let serverUpdatedAt = item.serverResumeTimestamp {
            if let localUpdatedAt, localUpdatedAt > serverUpdatedAt {
                return validLocal ?? serverResume
            }
            if serverResume != nil {
                return serverResume
            }
            if (item.viewCount ?? 0) > 0 && (item.viewOffsetMs ?? 0) == 0 {
                return nil
            }
        }
        return validLocal ?? serverResume
    }
}

public enum PlexPlaybackMethod: String, Sendable {
    case directPlay = "direct"
    case hlsTranscode = "transcode"
}

public struct PlexPlaybackRoute: Equatable, Sendable {
    public let url: URL
    public let fileExtension: String
    public let method: PlexPlaybackMethod
    public let playSessionID: String
    public let audioStreams: [PlexStream]
    public let subtitleStreams: [PlexStream]

    public init(
        url: URL,
        fileExtension: String,
        method: PlexPlaybackMethod,
        playSessionID: String,
        audioStreams: [PlexStream],
        subtitleStreams: [PlexStream]
    ) {
        self.url = url
        self.fileExtension = fileExtension
        self.method = method
        self.playSessionID = playSessionID
        self.audioStreams = audioStreams
        self.subtitleStreams = subtitleStreams
    }
}

public enum PlexTimelineState: String, Sendable {
    case playing
    case paused
    case stopped
}

public enum PlexClientError: Error, LocalizedError, Equatable, Sendable {
    case invalidAddress
    case unauthorized
    case wrongServer
    case noPlayableStream
    case httpStatus(Int)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .invalidAddress:
            return networkL("Plex 服务地址无效")
        case .unauthorized:
            return networkL("Plex 授权无效或已过期，请重新登录")
        case .wrongServer:
            return networkL("连接的服务器与已保存的 Plex serverID 不匹配")
        case .noPlayableStream:
            return networkL("未找到可播放的视频流")
        case .httpStatus(let code):
            return "HTTP \(code)"
        case .invalidResponse:
            return networkL("Plex 返回了无法识别的响应")
        }
    }
}

/// First-party pure Swift Plex Media Server & plex.tv client supporting PIN auth, resource discovery,
/// library browsing, direct play / universal HLS transcode, timeline reporting, and pinned cert verification.
public struct PlexClient: Sendable {
    public typealias Transport = @Sendable (URLRequest, Int) async throws -> PublicMediaServiceResponse

    public static let productName = "Nastart"
    public static let productVersion = "0.1.0"
    private static let defaultLimit = 8 * 1024 * 1024

    public let endpoint: URL
    private let transport: Transport

    public init(
        endpoint: URL,
        certificate: Data? = nil,
        deadline: TimeInterval = 14,
        transport: Transport? = nil
    ) throws {
        _ = try MediaServiceEndpoint(endpoint)
        guard let scheme = endpoint.scheme?.lowercased(), ["http", "https"].contains(scheme), endpoint.host != nil else {
            throw PlexClientError.invalidAddress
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
    }

    public static func defaultTransport(certificate: Data? = nil, deadline: TimeInterval = 14) -> Transport {
        { request, limit in
            let operation = MediaServiceReadRequest(request, certificate: certificate, limit: limit, deadline: deadline)
            return try await withTaskCancellationHandler {
                try await operation.run()
            } onCancel: {
                operation.cancel()
            }
        }
    }

    public static func plexHeaders(
        clientIdentifier: String,
        token: String? = nil,
        platform: String? = nil
    ) -> [String: String] {
        #if os(tvOS)
        let defaultPlatform = "tvOS"
        #else
        let defaultPlatform = "iOS"
        #endif
        var headers = [
            "Accept": "application/json",
            "X-Plex-Product": productName,
            "X-Plex-Version": productVersion,
            "X-Plex-Client-Identifier": clientIdentifier,
            "X-Plex-Platform": platform ?? defaultPlatform,
            "X-Plex-Device": platform ?? defaultPlatform
        ]
        if let token, !token.isEmpty {
            headers["X-Plex-Token"] = token
        }
        return headers
    }

    public static func redactedURL(_ url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.host ?? "plex"
        }
        if let items = components.queryItems {
            components.queryItems = items.map { item in
                ["X-Plex-Token", "authToken", "token"].contains(item.name)
                    ? URLQueryItem(name: item.name, value: "REDACTED")
                    : item
            }
        }
        return components.string ?? url.host ?? "plex"
    }

    // MARK: - plex.tv PIN Auth & Server Discovery

    public static func requestPIN(
        clientIdentifier: String,
        transport: Transport? = nil
    ) async throws -> PlexPINChallenge {
        var components = URLComponents(string: "https://plex.tv/api/v2/pins")!
        components.queryItems = [URLQueryItem(name: "strong", value: "true")]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.timeoutInterval = 12
        for (key, value) in plexHeaders(clientIdentifier: clientIdentifier) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        let sender = transport ?? defaultTransport()
        let response = try await sender(request, defaultLimit)
        guard (200..<300).contains(response.statusCode) else {
            throw PlexClientError.httpStatus(response.statusCode)
        }
        let decoded: PlexPINWireResponse
        do {
            decoded = try JSONDecoder().decode(PlexPINWireResponse.self, from: response.data)
        } catch {
            throw PlexClientError.invalidResponse
        }
        return PlexPINChallenge(
            id: decoded.id,
            code: decoded.code,
            clientIdentifier: clientIdentifier,
            expiresAt: decoded.expiresAt.flatMap { ISO8601DateFormatter().date(from: $0) }
        )
    }

    public static func checkPIN(
        _ challenge: PlexPINChallenge,
        transport: Transport? = nil
    ) async throws -> PlexAccountSession? {
        let sender = transport ?? defaultTransport()
        let url = URL(string: "https://plex.tv/api/v2/pins/\(challenge.id)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        for (key, value) in plexHeaders(clientIdentifier: challenge.clientIdentifier) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        let response = try await sender(request, defaultLimit)
        if response.statusCode == 404 {
            throw PlexClientError.unauthorized
        }
        guard (200..<300).contains(response.statusCode) else {
            throw PlexClientError.httpStatus(response.statusCode)
        }
        let decoded: PlexPINWireResponse
        do {
            decoded = try JSONDecoder().decode(PlexPINWireResponse.self, from: response.data)
        } catch {
            throw PlexClientError.invalidResponse
        }
        guard let token = decoded.authToken?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty else {
            return nil
        }
        // Best-effort account metadata lookup without blocking token return.
        var username: String?
        var email: String?
        var userReq = URLRequest(url: URL(string: "https://plex.tv/api/v2/user")!)
        userReq.httpMethod = "GET"
        userReq.timeoutInterval = 8
        for (key, value) in plexHeaders(clientIdentifier: challenge.clientIdentifier, token: token) {
            userReq.setValue(value, forHTTPHeaderField: key)
        }
        if let userResp = try? await sender(userReq, defaultLimit),
           (200..<300).contains(userResp.statusCode),
           let user = try? JSONDecoder().decode(PlexUserWireResponse.self, from: userResp.data) {
            username = user.username ?? user.title
            email = user.email
        }
        return PlexAccountSession(
            authToken: token,
            clientIdentifier: challenge.clientIdentifier,
            username: username,
            email: email
        )
    }

    public static func discoverServers(
        account: PlexAccountSession,
        transport: Transport? = nil
    ) async throws -> [PlexServerResource] {
        var components = URLComponents(string: "https://plex.tv/api/v2/resources")!
        components.queryItems = [
            URLQueryItem(name: "includeHttps", value: "1"),
            URLQueryItem(name: "includeRelay", value: "1")
        ]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        for (key, value) in plexHeaders(clientIdentifier: account.clientIdentifier, token: account.authToken) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        let sender = transport ?? defaultTransport()
        let response = try await sender(request, defaultLimit)
        if [401, 403].contains(response.statusCode) {
            throw PlexClientError.unauthorized
        }
        guard (200..<300).contains(response.statusCode) else {
            throw PlexClientError.httpStatus(response.statusCode)
        }
        let resources: [PlexResourceWireItem]
        do {
            resources = try JSONDecoder().decode([PlexResourceWireItem].self, from: response.data)
        } catch {
            throw PlexClientError.invalidResponse
        }
        return resources.compactMap { item -> PlexServerResource? in
            let provides = item.provides?.lowercased() ?? ""
            guard provides.split(separator: ",").contains("server") else { return nil }
            let token = item.accessToken?.trimmingCharacters(in: .whitespacesAndNewlines) ?? account.authToken
            let connections = (item.connections ?? []).compactMap { conn -> PlexServerConnection? in
                guard let url = URL(string: conn.uri), (try? MediaServiceEndpoint(url)) != nil else { return nil }
                return PlexServerConnection(
                    uri: url,
                    protocolName: conn.protocol ?? (url.scheme ?? "https"),
                    local: conn.local ?? false,
                    relay: conn.relay ?? false
                )
            }
            guard !connections.isEmpty else { return nil }
            return PlexServerResource(
                id: item.clientIdentifier,
                name: item.name,
                accessToken: token,
                owned: item.owned ?? false,
                connections: connections
            )
        }
    }

    // MARK: - Direct Plex Media Server Endpoints

    public func verifyServer(
        token: String,
        clientIdentifier: String,
        expectedServerID: String? = nil,
        username: String? = nil
    ) async throws -> PlexServerSession {
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else { throw PlexClientError.unauthorized }
        let tempSession = PlexServerSession(
            endpoint: endpoint,
            serverID: expectedServerID ?? "",
            serverName: endpoint.host ?? "Plex",
            token: trimmedToken,
            clientIdentifier: clientIdentifier,
            username: username
        )
        let data = try await send(path: [], session: tempSession).data
        if let container = try? JSONDecoder().decode(PlexEnvelope.self, from: data).MediaContainer,
           let machineID = container.machineIdentifier, !machineID.isEmpty {
            if let expectedServerID, !expectedServerID.isEmpty, machineID != expectedServerID {
                throw PlexClientError.wrongServer
            }
            return PlexServerSession(
                endpoint: endpoint,
                serverID: machineID,
                serverName: container.friendlyName ?? endpoint.host ?? "Plex",
                token: trimmedToken,
                clientIdentifier: clientIdentifier,
                username: username
            )
        }
        if let xmlIdentity = try? MediaServiceIdentityParser.parse(data, family: .plex),
           let machineID = xmlIdentity.serverID {
            if let expectedServerID, !expectedServerID.isEmpty, machineID != expectedServerID {
                throw PlexClientError.wrongServer
            }
            return PlexServerSession(
                endpoint: endpoint,
                serverID: machineID,
                serverName: endpoint.host ?? "Plex",
                token: trimmedToken,
                clientIdentifier: clientIdentifier,
                username: username
            )
        }
        throw PlexClientError.invalidResponse
    }

    public func sections(_ session: PlexServerSession) async throws -> [PlexLibrarySection] {
        let container = try await decodeContainer(path: ["library", "sections"], session: session)
        return (container.Directory ?? []).map {
            PlexLibrarySection(id: $0.key, title: $0.title, type: $0.type)
        }
    }

    public func continueWatching(_ session: PlexServerSession, count: Int = 20) async throws -> [PlexMediaItem] {
        let container = try await decodeContainer(
            path: ["hubs", "continueWatching"],
            query: [URLQueryItem(name: "X-Plex-Container-Size", value: "\(max(1, min(60, count)))")],
            session: session
        )
        return (container.Metadata ?? []).map(\.asItem)
    }

    public func items(
        _ session: PlexServerSession,
        sectionKey: String,
        start: Int = 0,
        size: Int = 60
    ) async throws -> (items: [PlexMediaItem], totalSize: Int) {
        let container = try await decodeContainer(
            path: ["library", "sections", sectionKey, "all"],
            query: [
                URLQueryItem(name: "X-Plex-Container-Start", value: "\(max(0, start))"),
                URLQueryItem(name: "X-Plex-Container-Size", value: "\(max(1, min(200, size)))")
            ],
            session: session
        )
        let list = (container.Metadata ?? []).map(\.asItem)
        return (list, container.totalSize ?? list.count)
    }

    public func children(_ session: PlexServerSession, ratingKey: String) async throws -> [PlexMediaItem] {
        try await allItems(session, path: ["library", "metadata", ratingKey, "children"])
    }

    public func childrenPage(
        _ session: PlexServerSession,
        ratingKey: String,
        start: Int = 0,
        size: Int = 60
    ) async throws -> (items: [PlexMediaItem], totalSize: Int) {
        let container = try await decodeContainer(
            path: ["library", "metadata", ratingKey, "children"],
            query: [
                URLQueryItem(name: "X-Plex-Container-Start", value: "\(max(0, start))"),
                URLQueryItem(name: "X-Plex-Container-Size", value: "\(max(1, min(200, size)))")
            ],
            session: session
        )
        let list = (container.Metadata ?? []).map(\.asItem)
        return (list, container.totalSize ?? list.count)
    }

    public func metadata(_ session: PlexServerSession, ratingKey: String) async throws -> PlexMediaItem {
        let container = try await decodeContainer(
            path: ["library", "metadata", ratingKey],
            query: [URLQueryItem(name: "includeChapters", value: "1")],
            session: session
        )
        guard let first = container.Metadata?.first else {
            throw PlexClientError.invalidResponse
        }
        return first.asItem
    }

    public func showEpisodes(_ session: PlexServerSession, showRatingKey: String) async throws -> [PlexMediaItem] {
        try await allItems(session, path: ["library", "metadata", showRatingKey, "allLeaves"])
            .filter { $0.type.lowercased() == "episode" }
    }

    private func allItems(_ session: PlexServerSession, path: [String]) async throws -> [PlexMediaItem] {
        let limit = 200
        var result: [PlexMediaItem] = []
        var seen = Set<String>()
        var start = 0
        while true {
            let response = try await send(path: path, query: [
                URLQueryItem(name: "X-Plex-Container-Start", value: String(start)),
                URLQueryItem(name: "X-Plex-Container-Size", value: String(limit))
            ], session: session)
            let container = try Self.decodeContainer(response.data)
            let offset = container.offset ?? response.plexContainerStart
            let total = container.totalSize ?? response.plexContainerTotalSize
            guard offset.map({ $0 == start }) ?? true else {
                throw PlexClientError.invalidResponse
            }
            let page = container.Metadata ?? []
            if page.isEmpty {
                if let total, start < total { throw PlexClientError.invalidResponse }
                return result
            }

            let newItems = page.filter { seen.insert($0.ratingKey).inserted }
            if newItems.isEmpty {
                // Some older servers ignore pagination and return an identical list.
                if offset != nil || total != nil { throw PlexClientError.invalidResponse }
                return result
            }
            result.append(contentsOf: newItems.map(\.asItem))
            start += page.count
            if let total {
                if start >= total { return result }
            } else if offset == nil, page.count != limit {
                return result
            }
        }
    }

    public func search(_ session: PlexServerSession, query: String) async throws -> [PlexMediaItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let container = try await decodeContainer(
            path: ["library", "search"],
            query: [URLQueryItem(name: "query", value: trimmed)],
            session: session
        )
        return (container.Metadata ?? []).map(\.asItem)
    }

    public func playback(
        _ session: PlexServerSession,
        item: PlexMediaItem,
        transcodeOnly: Bool = false,
        maxVideoBitrateKbps: Int = 20_000,
        audioStreamID: Int? = nil,
        subtitleStreamID: Int? = nil,
        playSessionID: String = UUID().uuidString
    ) throws -> PlexPlaybackRoute {
        guard MediaServiceEndpoint.matches(endpoint, session.endpoint) else {
            throw PlexClientError.invalidAddress
        }
        guard let media = item.media.first, let part = media.parts.first else {
            throw PlexClientError.noPlayableStream
        }
        let audio = part.streams.filter { $0.streamType == 2 }
        let subtitles = part.streams.filter { $0.streamType == 3 }

        if !transcodeOnly {
            let directURL = try authenticatedURL(rawPath: part.key, session: session)
            let ext = part.container ?? media.container ?? URL(fileURLWithPath: part.key).pathExtension
            return PlexPlaybackRoute(
                url: directURL,
                fileExtension: ext.isEmpty ? "mkv" : ext.lowercased(),
                method: .directPlay,
                playSessionID: playSessionID,
                audioStreams: audio,
                subtitleStreams: subtitles
            )
        }

        var transcodeQuery: [URLQueryItem] = [
            URLQueryItem(name: "hasMDE", value: "1"),
            URLQueryItem(name: "path", value: "/library/metadata/\(item.ratingKey)"),
            URLQueryItem(name: "mediaIndex", value: "0"),
            URLQueryItem(name: "partIndex", value: "0"),
            URLQueryItem(name: "protocol", value: "hls"),
            URLQueryItem(name: "fastSeek", value: "1"),
            URLQueryItem(name: "directPlay", value: "0"),
            URLQueryItem(name: "directStream", value: "1"),
            URLQueryItem(name: "maxVideoBitrate", value: "\(max(1_000, maxVideoBitrateKbps))"),
            URLQueryItem(name: "videoResolution", value: "1920x1080"),
            URLQueryItem(name: "audioBoost", value: "100"),
            URLQueryItem(name: "subtitles", value: "auto"),
            URLQueryItem(name: "session", value: playSessionID),
            URLQueryItem(name: "X-Plex-Client-Identifier", value: session.clientIdentifier),
            URLQueryItem(name: "X-Plex-Product", value: Self.productName),
            URLQueryItem(name: "X-Plex-Platform", value: "iOS"),
            URLQueryItem(name: "X-Plex-Token", value: session.token)
        ]
        if let audioStreamID {
            transcodeQuery.append(URLQueryItem(name: "audioStreamID", value: "\(audioStreamID)"))
        }
        if let subtitleStreamID {
            transcodeQuery.append(URLQueryItem(name: "subtitleStreamID", value: "\(subtitleStreamID)"))
        }
        let hlsURL = buildURL(path: ["video", ":", "transcode", "universal", "start.m3u8"], query: transcodeQuery)
        return PlexPlaybackRoute(
            url: hlsURL,
            fileExtension: "m3u8",
            method: .hlsTranscode,
            playSessionID: playSessionID,
            audioStreams: audio,
            subtitleStreams: subtitles
        )
    }

    public func stopTranscode(_ session: PlexServerSession, playSessionID: String) async {
        guard !playSessionID.isEmpty, MediaServiceEndpoint.matches(endpoint, session.endpoint) else { return }
        let url = buildURL(
            path: ["video", ":", "transcode", "universal", "stop"],
            query: [
                URLQueryItem(name: "session", value: playSessionID),
                URLQueryItem(name: "X-Plex-Token", value: session.token)
            ]
        )
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 5
        for (key, value) in Self.plexHeaders(clientIdentifier: session.clientIdentifier, token: session.token) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        _ = try? await transport(request, 64 * 1024)
    }

    public func reportTimeline(
        _ session: PlexServerSession,
        ratingKey: String,
        state: PlexTimelineState,
        timeMs: Int,
        durationMs: Int
    ) async throws {
        guard MediaServiceEndpoint.matches(endpoint, session.endpoint) else {
            throw PlexClientError.invalidAddress
        }
        let url = buildURL(
            path: [":", "timeline"],
            query: [
                URLQueryItem(name: "ratingKey", value: ratingKey),
                URLQueryItem(name: "key", value: "/library/metadata/\(ratingKey)"),
                URLQueryItem(name: "identifier", value: "com.plexapp.plugins.library"),
                URLQueryItem(name: "state", value: state.rawValue),
                URLQueryItem(name: "time", value: "\(max(0, timeMs))"),
                URLQueryItem(name: "duration", value: "\(max(0, durationMs))"),
                URLQueryItem(name: "X-Plex-Token", value: session.token)
            ]
        )
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        for (key, value) in Self.plexHeaders(clientIdentifier: session.clientIdentifier, token: session.token) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        _ = try await transport(request, 64 * 1024)
    }

    public func photoURL(_ session: PlexServerSession, path: String?, width: Int = 480) -> URL? {
        guard let clean = path?.trimmingCharacters(in: .whitespacesAndNewlines), !clean.isEmpty,
              MediaServiceEndpoint.matches(endpoint, session.endpoint) else {
            return nil
        }
        return buildURL(
            path: ["photo", ":", "transcode"],
            query: [
                URLQueryItem(name: "width", value: "\(max(80, min(1600, width)))"),
                URLQueryItem(name: "height", value: "\(max(80, min(2400, width * 3 / 2)))"),
                URLQueryItem(name: "minSize", value: "1"),
                URLQueryItem(name: "upscale", value: "1"),
                URLQueryItem(name: "url", value: clean),
                URLQueryItem(name: "X-Plex-Token", value: session.token)
            ]
        )
    }

    public func fetchPhoto(_ session: PlexServerSession, path: String?, width: Int = 480) async throws -> Data? {
        guard let url = photoURL(session, path: path, width: width) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        for (key, value) in Self.plexHeaders(clientIdentifier: session.clientIdentifier, token: session.token) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        let response = try await transport(request, Self.defaultLimit)
        try Task.checkCancellation()
        guard (200..<300).contains(response.statusCode), !response.data.isEmpty else {
            return nil
        }
        return response.data
    }

    // MARK: - Helpers

    private func buildURL(path: [String], query: [URLQueryItem] = []) -> URL {
        let base = path.reduce(endpoint) { partial, segment in
            partial.appendingPathComponent(segment)
        }
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.queryItems = query.isEmpty ? nil : query
        return components.url!
    }

    private func authenticatedURL(rawPath: String, session: PlexServerSession) throws -> URL {
        let clean = rawPath.hasPrefix("/") ? String(rawPath.dropFirst()) : rawPath
        guard var components = URLComponents(url: endpoint.appendingPathComponent(clean), resolvingAgainstBaseURL: false) else {
            throw PlexClientError.invalidAddress
        }
        var items = components.queryItems ?? []
        items.append(URLQueryItem(name: "X-Plex-Token", value: session.token))
        components.queryItems = items
        guard let url = components.url else { throw PlexClientError.invalidAddress }
        return url
    }

    private func send(path: [String], query: [URLQueryItem] = [], session: PlexServerSession) async throws -> PublicMediaServiceResponse {
        guard MediaServiceEndpoint.matches(endpoint, session.endpoint) else {
            throw PlexClientError.invalidAddress
        }
        var request = URLRequest(url: buildURL(path: path, query: query))
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        for (key, value) in Self.plexHeaders(clientIdentifier: session.clientIdentifier, token: session.token) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        let response = try await transport(request, Self.defaultLimit)
        try Task.checkCancellation()
        if [401, 403].contains(response.statusCode) {
            throw PlexClientError.unauthorized
        }
        guard (200..<300).contains(response.statusCode) else {
            throw PlexClientError.httpStatus(response.statusCode)
        }
        return response
    }

    private func decodeContainer(
        path: [String],
        query: [URLQueryItem] = [],
        session: PlexServerSession
    ) async throws -> PlexMediaContainerWire {
        try Self.decodeContainer(await send(path: path, query: query, session: session).data)
    }

    private static func decodeContainer(_ data: Data) throws -> PlexMediaContainerWire {
        do {
            return try JSONDecoder().decode(PlexEnvelope.self, from: data).MediaContainer
        } catch {
            throw PlexClientError.invalidResponse
        }
    }
}

private struct PlexPINWireResponse: Decodable {
    let id: Int
    let code: String
    let expiresAt: String?
    let authToken: String?
}

private struct PlexUserWireResponse: Decodable {
    let username: String?
    let title: String?
    let email: String?
}

private struct PlexResourceWireItem: Decodable {
    let name: String
    let clientIdentifier: String
    let accessToken: String?
    let owned: Bool?
    let provides: String?
    let connections: [PlexResourceConnectionWire]?
}

private struct PlexResourceConnectionWire: Decodable {
    let uri: String
    let `protocol`: String?
    let local: Bool?
    let relay: Bool?
}

private struct PlexEnvelope: Decodable {
    let MediaContainer: PlexMediaContainerWire
}

private struct PlexMediaContainerWire: Decodable {
    let machineIdentifier: String?
    let friendlyName: String?
    let totalSize: Int?
    let offset: Int?
    let Directory: [PlexDirectoryWire]?
    let Metadata: [PlexMetadataWire]?
}

private struct PlexDirectoryWire: Decodable {
    let key: String
    let title: String
    let type: String
}

private struct PlexMetadataWire: Decodable {
    let ratingKey: String
    let key: String
    let type: String
    let title: String
    let parentTitle: String?
    let grandparentTitle: String?
    let parentRatingKey: String?
    let grandparentRatingKey: String?
    let index: Int?
    let parentIndex: Int?
    let year: Int?
    let summary: String?
    let thumb: String?
    let art: String?
    let duration: Int?
    let viewOffset: Int?
    let viewCount: Int?
    let lastViewedAt: Int?
    let updatedAt: Int?
    let Media: [PlexMediaWire]?
    let Chapter: [PlexChapterWire]?

    var asItem: PlexMediaItem {
        PlexMediaItem(
            ratingKey: ratingKey,
            key: key,
            type: type,
            title: title,
            parentTitle: parentTitle,
            grandparentTitle: grandparentTitle,
            parentRatingKey: parentRatingKey,
            grandparentRatingKey: grandparentRatingKey,
            index: index,
            parentIndex: parentIndex,
            year: year,
            summary: summary,
            thumb: thumb,
            art: art,
            durationMs: duration,
            viewOffsetMs: viewOffset,
            viewCount: viewCount,
            lastViewedAt: lastViewedAt,
            updatedAt: updatedAt,
            media: (Media ?? []).map(\.asMedia),
            chapters: (Chapter ?? []).map(\.asChapter)
        )
    }
}

private struct PlexChapterWire: Decodable {
    let tag: String?
    let index: Int?
    let startTimeOffset: Int?
    let endTimeOffset: Int?

    var asChapter: PlexChapter {
        PlexChapter(
            tag: tag,
            index: index,
            startTimeOffsetMs: startTimeOffset,
            endTimeOffsetMs: endTimeOffset
        )
    }
}

private struct PlexMediaWire: Decodable {
    let id: Int?
    let container: String?
    let videoCodec: String?
    let audioCodec: String?
    let videoResolution: String?
    let Part: [PlexPartWire]?

    var asMedia: PlexMedia {
        PlexMedia(
            id: id,
            container: container,
            videoCodec: videoCodec,
            audioCodec: audioCodec,
            videoResolution: videoResolution,
            parts: (Part ?? []).map(\.asPart)
        )
    }
}

private struct PlexPartWire: Decodable {
    let id: Int
    let key: String
    let container: String?
    let size: Int64?
    let Stream: [PlexStreamWire]?

    var asPart: PlexPart {
        PlexPart(
            id: id,
            key: key,
            container: container,
            size: size,
            streams: (Stream ?? []).map(\.asStream)
        )
    }
}

private struct PlexStreamWire: Decodable {
    let id: Int
    let streamType: Int
    let codec: String?
    let language: String?
    let displayTitle: String?
    let selected: Bool?
    let index: Int?

    var asStream: PlexStream {
        PlexStream(
            id: id,
            streamType: streamType,
            codec: codec,
            language: language,
            displayTitle: displayTitle,
            selected: selected ?? false,
            index: index
        )
    }
}
