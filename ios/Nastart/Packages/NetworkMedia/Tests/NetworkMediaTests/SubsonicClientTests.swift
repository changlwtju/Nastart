import XCTest
@testable import NetworkMedia

final class SubsonicClientTests: XCTestCase {
    private let endpoint = URL(string: "https://music.example.test:4533/navidrome")!

    private actor MockTransport {
        var requests: [URLRequest] = []
        private var responses: [PublicMediaServiceResponse]

        init(_ responses: [PublicMediaServiceResponse]) {
            self.responses = responses
        }

        func send(_ request: URLRequest, limit _: Int) -> PublicMediaServiceResponse {
            let index = min(requests.count, max(0, responses.count - 1))
            requests.append(request)
            return responses[index]
        }
    }

    private func jsonResponse(_ object: Any, statusCode: Int = 200) throws -> PublicMediaServiceResponse {
        let data = try JSONSerialization.data(withJSONObject: object)
        return PublicMediaServiceResponse(statusCode: statusCode, data: data)
    }

    func testPingUsesSaltedMD5TokenNeverPlainPasswordAndCapturesServerInfo() async throws {
        let payload: [String: Any] = [
            "subsonic-response": [
                "status": "ok",
                "version": "1.16.1",
                "type": "navidrome",
                "serverVersion": "0.53.3",
                "openSubsonic": true
            ]
        ]
        let transport = MockTransport([try jsonResponse(payload)])
        let client = try SubsonicClient(
            endpoint: endpoint,
            transport: { request, limit in await transport.send(request, limit: limit) },
            saltProvider: { "deadbeef12" }
        )

        let session = try await client.ping(username: "alice", password: "secret-password")
        XCTAssertEqual(session.username, "alice")
        XCTAssertEqual(session.displayServerType, "Navidrome")
        XCTAssertEqual(session.serverVersion, "0.53.3")
        XCTAssertTrue(session.openSubsonic)

        let captured = await transport.requests
        XCTAssertEqual(captured.count, 1)
        let components = URLComponents(url: captured[0].url!, resolvingAgainstBaseURL: false)!
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(components.path, "/navidrome/rest/ping.view")
        XCTAssertEqual(query["u"], "alice")
        XCTAssertEqual(query["s"], "deadbeef12")
        XCTAssertEqual(query["t"], SubsonicClient.md5Token(password: "secret-password", salt: "deadbeef12"))
        XCTAssertNil(query["p"])
        XCTAssertEqual(query["v"], "1.16.1")
        XCTAssertEqual(query["c"], "Nastart")
        XCTAssertEqual(query["f"], "json")

        let redacted = SubsonicClient.redactedURL(captured[0].url!)
        XCTAssertFalse(redacted.contains("deadbeef12"))
        XCTAssertFalse(redacted.contains(query["t"] ?? ""))
        XCTAssertFalse(redacted.contains("secret-password"))
    }

    func testPingError40MapsToUnauthorized() async throws {
        let payload: [String: Any] = [
            "subsonic-response": [
                "status": "failed",
                "version": "1.16.1",
                "error": ["code": 40, "message": "Wrong username or password"]
            ]
        ]
        let transport = MockTransport([try jsonResponse(payload)])
        let client = try SubsonicClient(
            endpoint: endpoint,
            transport: { request, limit in await transport.send(request, limit: limit) },
            saltProvider: { "salt1" }
        )

        do {
            _ = try await client.ping(username: "alice", password: "wrong")
            XCTFail("Expected unauthorized error")
        } catch let error as SubsonicError {
            XCTAssertEqual(error, .unauthorized("Wrong username or password"))
        }
    }

    func testAlbumsAlbumArtistsPlaylistsAndSearchDecodeCleanly() async throws {
        let albumListPayload: [String: Any] = [
            "subsonic-response": [
                "status": "ok",
                "version": "1.16.1",
                "albumList2": [
                    "album": [
                        ["id": "alb-1", "name": "叶惠美", "artist": "周杰伦", "artistId": "art-1", "coverArt": "al-1", "songCount": 11, "duration": 2700, "year": 2003]
                    ]
                ]
            ]
        ]
        let albumDetailPayload: [String: Any] = [
            "subsonic-response": [
                "status": "ok",
                "version": "1.16.1",
                "album": [
                    "id": "alb-1",
                    "name": "叶惠美",
                    "artist": "周杰伦",
                    "song": [
                        ["id": "tr-1", "title": "以父之名", "album": "叶惠美", "albumId": "alb-1", "artist": "周杰伦", "coverArt": "al-1", "suffix": "flac", "duration": 342, "bitRate": 1020, "track": 1]
                    ]
                ]
            ]
        ]
        let artistsPayload: [String: Any] = [
            "subsonic-response": [
                "status": "ok",
                "version": "1.16.1",
                "artists": [
                    "index": [
                        ["name": "Z", "artist": [["id": "art-1", "name": "周杰伦", "albumCount": 14]]]
                    ]
                ]
            ]
        ]
        let playlistsPayload: [String: Any] = [
            "subsonic-response": [
                "status": "ok",
                "version": "1.16.1",
                "playlists": [
                    "playlist": [["id": "pl-1", "name": "夜听精选", "owner": "alice", "songCount": 20, "duration": 4200]]
                ]
            ]
        ]
        let searchPayload: [String: Any] = [
            "subsonic-response": [
                "status": "ok",
                "version": "1.16.1",
                "searchResult3": [
                    "artist": [["id": "art-1", "name": "周杰伦"]],
                    "album": [["id": "alb-1", "name": "叶惠美"]],
                    "song": [["id": "tr-2", "title": "晴天", "artist": "周杰伦", "suffix": "flac", "duration": 269]]
                ]
            ]
        ]

        let transport = MockTransport([
            try jsonResponse(albumListPayload),
            try jsonResponse(albumDetailPayload),
            try jsonResponse(artistsPayload),
            try jsonResponse(playlistsPayload),
            try jsonResponse(searchPayload)
        ])
        let client = try SubsonicClient(
            endpoint: endpoint,
            transport: { request, limit in await transport.send(request, limit: limit) },
            saltProvider: { "fixedsalt" }
        )
        let session = SubsonicSession(endpoint: endpoint, username: "alice", password: "pw")

        let albums = try await client.albums(session, type: .newest, size: 30, offset: 0)
        XCTAssertEqual(albums.map(\.name), ["叶惠美"])

        let detail = try await client.album(session, id: "alb-1")
        XCTAssertEqual(detail.songs.map(\.title), ["以父之名"])
        XCTAssertEqual(detail.songs.first?.formatBadgeText, "FLAC · 1020 kbps")

        let artists = try await client.artists(session)
        XCTAssertEqual(artists.map(\.name), ["周杰伦"])

        let playlists = try await client.playlists(session)
        XCTAssertEqual(playlists.map(\.name), ["夜听精选"])

        let search = try await client.search(session, query: "晴天")
        XCTAssertEqual(search.songs.map(\.title), ["晴天"])
        XCTAssertEqual(search.albums.count, 1)
        XCTAssertEqual(search.artists.count, 1)
    }

    func testStreamAndCoverArtURLsRespectEndpointScopeAndTranscodeMode() throws {
        let client = try SubsonicClient(endpoint: endpoint, saltProvider: { "s123" })
        let session = SubsonicSession(endpoint: endpoint, username: "alice", password: "pw")

        let rawURL = try client.streamURL(session, songID: "song-9", mode: .raw, salt: "s123")
        let rawQuery = Dictionary(uniqueKeysWithValues: (URLComponents(url: rawURL, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(rawQuery["format"], "raw")
        XCTAssertNil(rawQuery["maxBitRate"])

        let mp3URL = try client.streamURL(session, songID: "song-9", mode: .mp3_320, salt: "s123")
        let mp3Query = Dictionary(uniqueKeysWithValues: (URLComponents(url: mp3URL, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(mp3Query["format"], "mp3")
        XCTAssertEqual(mp3Query["maxBitRate"], "320")

        let artURL = try client.coverArtURL(session, coverArtID: "al-1", size: 480, salt: "s123")
        XCTAssertNotNil(artURL)
        XCTAssertNil(try client.coverArtURL(session, coverArtID: "   "))

        let foreignSession = SubsonicSession(endpoint: URL(string: "https://other.example.test:4533")!, username: "alice", password: "pw")
        XCTAssertThrowsError(try client.streamURL(foreignSession, songID: "song-9")) { error in
            XCTAssertEqual(error as? SubsonicError, .invalidAddress)
        }
    }

    func testMusicQueueSnapshotPersistenceRoundTripsWithoutLeakingSecrets() throws {
        let suiteName = "SubsonicQueueStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let song1 = SubsonicSong(id: "s-1", title: "晴天", artist: "周杰伦", suffix: "flac", duration: 269)
        let song2 = SubsonicSong(id: "s-2", title: "七里香", artist: "周杰伦", suffix: "flac", duration: 299)
        let snapshot = SubsonicMusicQueueSnapshot(
            endpointURLString: endpoint.absoluteString,
            username: "alice",
            songs: [song1, song2],
            currentSongID: "s-2",
            repeatModeRaw: "all",
            shuffleEnabled: true,
            transcodeModeRaw: SubsonicTranscodeMode.mp3_320.rawValue
        )

        SubsonicMusicQueueStore.save(snapshot, endpoint: endpoint, to: defaults)
        let loaded = SubsonicMusicQueueStore.load(endpoint: endpoint, username: "alice", from: defaults)
        XCTAssertEqual(loaded?.songs.map(\.id), ["s-1", "s-2"])
        XCTAssertEqual(loaded?.currentIndex, 1)
        XCTAssertEqual(loaded?.repeatModeRaw, "all")
        XCTAssertEqual(loaded?.shuffleEnabled, true)
        XCTAssertEqual(loaded?.transcodeMode, .mp3_320)

        XCTAssertNil(SubsonicMusicQueueStore.load(endpoint: endpoint, username: "bob", from: defaults))
        XCTAssertNil(SubsonicMusicQueueStore.load(endpoint: URL(string: "https://other.example.test:4533")!, username: "alice", from: defaults))

        SubsonicMusicQueueStore.clear(endpoint: endpoint, from: defaults)
        XCTAssertNil(SubsonicMusicQueueStore.load(endpoint: endpoint, username: "alice", from: defaults))
    }
}
