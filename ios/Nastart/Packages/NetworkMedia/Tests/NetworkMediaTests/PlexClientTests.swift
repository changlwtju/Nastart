import XCTest
@testable import NetworkMedia

final class PlexClientTests: XCTestCase {
    private let endpoint = URL(string: "https://plex.example.test:32400")!

    private actor MockTransport {
        var requests: [URLRequest] = []
        private var responses: [PublicMediaServiceResponse]

        init(_ responses: [PublicMediaServiceResponse]) {
            self.responses = responses
        }

        func send(_ request: URLRequest, limit _: Int) -> PublicMediaServiceResponse {
            let idx = min(requests.count, max(0, responses.count - 1))
            requests.append(request)
            return responses[idx]
        }
    }

    private func json(_ object: Any, statusCode: Int = 200) throws -> PublicMediaServiceResponse {
        let data = try JSONSerialization.data(withJSONObject: object)
        return PublicMediaServiceResponse(statusCode: statusCode, data: data)
    }

    func testPINFlowAndServerDiscoveryDecodeResourcesAndOrderConnections() async throws {
        let transport = MockTransport([
            try json(["id": 9876, "code": "ABCD", "expiresAt": "2026-11-30T12:00:00Z"]),
            try json(["id": 9876, "code": "ABCD", "authToken": NSNull()]),
            try json(["id": 9876, "code": "ABCD", "authToken": "plex-account-token"]),
            try json(["username": "chang", "email": "chang@example.test"]),
            try json([
                [
                    "name": "HomeNAS Plex",
                    "clientIdentifier": "machine-1",
                    "accessToken": "server-token-1",
                    "owned": true,
                    "provides": "server",
                    "connections": [
                        ["uri": "https://relay.plex.tv:443", "protocol": "https", "local": false, "relay": true],
                        ["uri": "https://nas.example.test:32400", "protocol": "https", "local": false, "relay": false],
                        ["uri": "http://192.168.1.50:32400", "protocol": "http", "local": true, "relay": false]
                    ]
                ],
                [
                    "name": "Web Client",
                    "clientIdentifier": "web-client",
                    "provides": "client",
                    "connections": [["uri": "https://app.plex.tv", "protocol": "https", "local": false, "relay": false]]
                ]
            ])
        ])

        let clientID = "nastart-test-device"
        let challenge = try await PlexClient.requestPIN(
            clientIdentifier: clientID,
            transport: { req, lim in await transport.send(req, limit: lim) }
        )
        XCTAssertEqual(challenge.id, 9876)
        XCTAssertEqual(challenge.code, "ABCD")
        XCTAssertTrue(challenge.authURL.absoluteString.contains("code=ABCD"))

        let pending = try await PlexClient.checkPIN(
            challenge,
            transport: { req, lim in await transport.send(req, limit: lim) }
        )
        XCTAssertNil(pending)

        let authed = try await PlexClient.checkPIN(
            challenge,
            transport: { req, lim in await transport.send(req, limit: lim) }
        )
        XCTAssertEqual(authed?.authToken, "plex-account-token")
        XCTAssertEqual(authed?.username, "chang")

        let servers = try await PlexClient.discoverServers(
            account: authed!,
            transport: { req, lim in await transport.send(req, limit: lim) }
        )
        XCTAssertEqual(servers.count, 1)
        XCTAssertEqual(servers[0].accessToken, "server-token-1")
        XCTAssertEqual(servers[0].orderedConnections(prefersLocal: true).first?.uri.absoluteString, "http://192.168.1.50:32400")
        XCTAssertEqual(servers[0].orderedConnections(prefersLocal: false).first?.uri.absoluteString, "https://nas.example.test:32400")
        XCTAssertEqual(servers[0].orderedConnections(prefersLocal: true).last?.relay, true)
    }

    func testVerifyServerSectionsItemsPlaybackRoutesAndTimeline() async throws {
        let verifyPayload: [String: Any] = [
            "MediaContainer": [
                "machineIdentifier": "plex-srv-1",
                "friendlyName": "My Plex"
            ]
        ]
        let sectionsPayload: [String: Any] = [
            "MediaContainer": [
                "Directory": [
                    ["key": "1", "title": "电影", "type": "movie"],
                    ["key": "2", "title": "剧集", "type": "show"]
                ]
            ]
        ]
        let itemsPayload: [String: Any] = [
            "MediaContainer": [
                "totalSize": 1,
                "Metadata": [[
                    "ratingKey": "555",
                    "key": "/library/metadata/555",
                    "type": "movie",
                    "title": "Demo Movie",
                    "year": 2025,
                    "duration": 7_200_000,
                    "viewOffset": 1_800_000,
                    "Media": [[
                        "id": 10,
                        "container": "mkv",
                        "videoResolution": "1080",
                        "Part": [[
                            "id": 20,
                            "key": "/library/parts/20/17000/file.mkv",
                            "container": "mkv",
                            "size": 4_000_000_000,
                            "Stream": [
                                ["id": 101, "streamType": 2, "displayTitle": "中文 (AAC 5.1)", "selected": true, "index": 1],
                                ["id": 201, "streamType": 3, "displayTitle": "简体中文 (SRT)", "selected": false, "index": 2]
                            ]
                        ]]
                    ]]
                ]]
            ]
        ]
        let timelineAck: [String: Any] = ["MediaContainer": ["size": 0]]

        let transport = MockTransport([
            try json(verifyPayload),
            try json(sectionsPayload),
            try json(itemsPayload),
            try json(timelineAck)
        ])
        let client = try PlexClient(
            endpoint: endpoint,
            transport: { req, lim in await transport.send(req, limit: lim) }
        )

        let session = try await client.verifyServer(token: "srv-tok", clientIdentifier: "dev-1")
        XCTAssertEqual(session.serverID, "plex-srv-1")
        XCTAssertEqual(session.serverName, "My Plex")

        let sections = try await client.sections(session)
        XCTAssertEqual(sections.map(\.title), ["电影", "剧集"])

        let page = try await client.items(session, sectionKey: "1")
        XCTAssertEqual(page.totalSize, 1)
        let movie = page.items[0]
        XCTAssertEqual(movie.resumeSeconds, 1800)
        XCTAssertEqual(movie.durationSeconds, 7200)

        let direct = try client.playback(session, item: movie, transcodeOnly: false)
        XCTAssertEqual(direct.method, .directPlay)
        XCTAssertEqual(direct.fileExtension, "mkv")
        XCTAssertTrue(direct.url.absoluteString.contains("/library/parts/20/17000/file.mkv"))
        XCTAssertTrue(PlexClient.redactedURL(direct.url).contains("REDACTED"))
        XCTAssertFalse(PlexClient.redactedURL(direct.url).contains("srv-tok"))

        let hls = try client.playback(session, item: movie, transcodeOnly: true, audioStreamID: 101, subtitleStreamID: 201, playSessionID: "sess-1")
        XCTAssertEqual(hls.method, .hlsTranscode)
        XCTAssertEqual(hls.fileExtension, "m3u8")
        XCTAssertTrue(hls.url.absoluteString.contains("/video/:/transcode/universal/start.m3u8"))

        try await client.reportTimeline(session, ratingKey: movie.ratingKey, state: .paused, timeMs: 1_850_000, durationMs: 7_200_000)
        let reqs = await transport.requests
        XCTAssertEqual(reqs.last?.url?.path, "/:/timeline")
        XCTAssertEqual(reqs.last?.value(forHTTPHeaderField: "X-Plex-Token"), "srv-tok")
    }

    func testResumePositionRespectsTimestampsAndChildrenPageUsesContainerWindow() async throws {
        let newerServer = PlexMediaItem(
            ratingKey: "1",
            key: "/library/metadata/1",
            type: "movie",
            title: "Movie",
            durationMs: 1_000_000,
            viewOffsetMs: 420_000,
            viewCount: 0,
            lastViewedAt: 1_700_000_200
        )
        XCTAssertEqual(
            PlexResumePosition.seconds(
                for: newerServer,
                localPosition: 90,
                localUpdatedAt: Date(timeIntervalSince1970: 1_700_000_100)
            ),
            420
        )
        XCTAssertEqual(
            PlexResumePosition.seconds(
                for: newerServer,
                localPosition: 90,
                localUpdatedAt: Date(timeIntervalSince1970: 1_700_000_300)
            ),
            90
        )

        let finishedOnOtherDevice = PlexMediaItem(
            ratingKey: "2",
            key: "/library/metadata/2",
            type: "episode",
            title: "Episode",
            durationMs: 1_000_000,
            viewOffsetMs: 0,
            viewCount: 1,
            lastViewedAt: 1_700_000_200
        )
        XCTAssertNil(
            PlexResumePosition.seconds(
                for: finishedOnOtherDevice,
                localPosition: 200,
                localUpdatedAt: Date(timeIntervalSince1970: 1_700_000_100)
            )
        )

        let transport = MockTransport([
            try json([
                "MediaContainer": [
                    "totalSize": 120,
                    "Metadata": [[
                        "ratingKey": "61",
                        "key": "/library/metadata/61",
                        "type": "episode",
                        "title": "Ep 61"
                    ]]
                ]
            ])
        ])
        let client = try PlexClient(endpoint: endpoint) { req, lim in await transport.send(req, limit: lim) }
        let session = PlexServerSession(
            endpoint: endpoint,
            serverID: "srv",
            serverName: "Plex",
            token: "tok",
            clientIdentifier: "dev"
        )
        let page = try await client.childrenPage(session, ratingKey: "10", start: 60, size: 60)
        XCTAssertEqual(page.totalSize, 120)
        XCTAssertEqual(page.items.first?.ratingKey, "61")
        let req = await transport.requests.last
        let queryItems = URLComponents(url: try XCTUnwrap(req?.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(queryItems.first { $0.name == "X-Plex-Container-Start" }?.value, "60")
        XCTAssertEqual(queryItems.first { $0.name == "X-Plex-Container-Size" }?.value, "60")
    }

    func testShowEpisodesFollowsServerPageWindowsAndPreservesEpisodeOrder() async throws {
        let transport = MockTransport([
            try page(offset: 0, total: 5, rows: [("1", "episode"), ("extra", "clip")]),
            try page(headerOffset: 2, headerTotal: 5, rows: [("1", "episode"), ("3", "episode")]),
            try page(offset: 4, total: 5, rows: [("4", "episode")])
        ])
        let client = try PlexClient(endpoint: endpoint) { request, limit in await transport.send(request, limit: limit) }
        let episodes = try await client.showEpisodes(pagingSession, showRatingKey: "show")
        XCTAssertEqual(episodes.map(\.ratingKey), ["1", "3", "4"])
        let requests = await transport.requests
        XCTAssertEqual(requests.map { $0.url?.path }, Array(repeating: "/library/metadata/show/allLeaves", count: 3))
        XCTAssertEqual(requests.map(startIndex), ["0", "2", "4"])
    }

    func testChildrenFollowsOffsetWithoutTotalUntilEmptyPage() async throws {
        let transport = MockTransport([
            try page(headerOffset: 0, rows: [("1", "season")]),
            try page(headerOffset: 1, rows: [("2", "season")]),
            try page(headerOffset: 2, rows: [])
        ])
        let client = try PlexClient(endpoint: endpoint) { request, limit in await transport.send(request, limit: limit) }
        let children = try await client.children(pagingSession, ratingKey: "show")
        XCTAssertEqual(children.map(\.ratingKey), ["1", "2"])
        let requests = await transport.requests
        XCTAssertEqual(requests.map { $0.url?.path }, Array(repeating: "/library/metadata/show/children", count: 3))
        XCTAssertEqual(requests.map(startIndex), ["0", "1", "2"])
    }

    func testReportedWindowThatDoesNotAdvanceFailsWithoutLooping() async throws {
        let transport = MockTransport([
            try page(offset: 0, total: 2, rows: [("1", "season")]),
            try page(offset: 0, total: 2, rows: [("1", "season")])
        ])
        let client = try PlexClient(endpoint: endpoint) { request, limit in await transport.send(request, limit: limit) }
        do {
            _ = try await client.children(pagingSession, ratingKey: "show")
            XCTFail("An explicitly repeated page should fail before publishing a partial list.")
        } catch let error as PlexClientError {
            XCTAssertEqual(error, .invalidResponse)
        }
        let requests = await transport.requests
        XCTAssertEqual(requests.map(startIndex), ["0", "1"])
    }

    private var pagingSession: PlexServerSession {
        .init(endpoint: endpoint, serverID: "srv", serverName: "Plex", token: "fixture", clientIdentifier: "dev")
    }

    private func page(offset: Int? = nil, total: Int? = nil, headerOffset: Int? = nil,
                      headerTotal: Int? = nil, rows: [(String, String)]) throws -> PublicMediaServiceResponse {
        var container: [String: Any] = ["Metadata": rows.map { id, type in
            ["ratingKey": id, "key": "/library/metadata/\(id)", "type": type, "title": "Item \(id)"]
        }]
        container["offset"] = offset
        container["totalSize"] = total
        return .init(statusCode: 200, data: try JSONSerialization.data(withJSONObject: ["MediaContainer": container]),
                     plexContainerStart: headerOffset, plexContainerTotalSize: headerTotal)
    }

    private func startIndex(_ request: URLRequest) -> String? {
        request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
            .queryItems?.first { $0.name == "X-Plex-Container-Start" }?.value
    }
}
