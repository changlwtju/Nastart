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

    func testSubsonicStarPlaylistEditabilityAndOpenSubsonicLyricsFallback() async throws {
        var recordedPaths: [String] = []
        let client = try SubsonicClient(
            endpoint: endpoint,
            transport: { request, _ in
                let path = request.url?.path ?? ""
                recordedPaths.append(path)
                let body: String
                if path.hasSuffix("rest/star.view") || path.hasSuffix("rest/unstar.view") || path.hasSuffix("rest/updatePlaylist.view") {
                    body = #"{"subsonic-response":{"status":"ok","version":"1.16.1"}}"#
                } else if path.hasSuffix("rest/getLyricsBySongId.view") {
                    let query = request.url?.query ?? ""
                    if query.contains("id=s-synced") {
                        body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","lyricsList":{"structuredLyrics":[{"synced":true,"line":[{"start":1200,"value":"第一句歌词"},{"start":4500,"value":"第二句歌词"}]}]}}}"#
                    } else {
                        body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","lyricsList":{"structuredLyrics":[]}}}"#
                    }
                } else if path.hasSuffix("rest/getLyrics.view") {
                    body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","lyrics":{"artist":"周杰伦","title":"夜曲","value":"一群嗜血的蚂蚁\n被腐肉所吸引"}}}"#
                } else {
                    body = #"{"subsonic-response":{"status":"failed","error":{"code":70,"message":"not found"}}}"#
                }
                return PublicMediaServiceResponse(
                    statusCode: 200,
                    data: Data(body.utf8)
                )
            },
            saltProvider: { "s999" }
        )
        let session = SubsonicSession(endpoint: endpoint, username: "alice", password: "pw")

        try await client.star(session, songID: "s-1")
        try await client.unstar(session, songID: "s-1")
        try await client.addSongs(["s-1"], toPlaylist: "pl-mine", session: session)
        XCTAssertEqual(recordedPaths.prefix(3), ["/navidrome/rest/star.view", "/navidrome/rest/unstar.view", "/navidrome/rest/updatePlaylist.view"])

        let ownPlaylist = SubsonicPlaylist(id: "pl-1", name: "我的收藏", owner: "alice")
        let sharedPlaylist = SubsonicPlaylist(id: "pl-2", name: "他人歌单", owner: "bob")
        XCTAssertTrue(ownPlaylist.isEditable(by: "ALICE"))
        XCTAssertFalse(sharedPlaylist.isEditable(by: "alice"))

        let synced = try await client.lyrics(session, songID: "s-synced", artist: "周杰伦", title: "夜曲")
        XCTAssertEqual(synced?.isSynced, true)
        XCTAssertEqual(synced?.lines.first?.startSeconds, 1.2)
        XCTAssertEqual(synced?.lines.last?.text, "第二句歌词")

        let fallback = try await client.lyrics(session, songID: "s-plain", artist: "周杰伦", title: "夜曲")
        XCTAssertEqual(fallback?.isSynced, false)
        XCTAssertEqual(fallback?.lines.map(\.text), ["一群嗜血的蚂蚁", "被腐肉所吸引"])
    }

    func testSubsonicLibrarySongsAndRandomSongsFallback() async throws {
        let endpoint = URL(string: "https://navidrome.example.test:4533/navidrome")!
        let session = SubsonicSession(endpoint: endpoint, username: "alice", password: "pw")

        let search3Client = try SubsonicClient(
            endpoint: endpoint,
            transport: { request, _ in
                let path = request.url?.path ?? ""
                let body: String
                if path.hasSuffix("rest/search3.view") {
                    body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","searchResult3":{"song":[{"id":"song-1","title":"晴天","suffix":"flac","duration":269},{"id":"song-2","title":"七里香","suffix":"flac","duration":299}]}}}"#
                } else {
                    body = #"{"subsonic-response":{"status":"failed","error":{"code":70,"message":"unexpected"}}}"#
                }
                return PublicMediaServiceResponse(statusCode: 200, data: Data(body.utf8))
            },
            saltProvider: { "s1" }
        )
        let fetched = try await search3Client.librarySongs(session, offset: 0, count: 50)
        XCTAssertEqual(fetched.map(\.id), ["song-1", "song-2"])

        let randomFallbackClient = try SubsonicClient(
            endpoint: endpoint,
            transport: { request, _ in
                let path = request.url?.path ?? ""
                let body: String
                if path.hasSuffix("rest/search3.view") {
                    body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","searchResult3":{}}}"#
                } else if path.hasSuffix("rest/getRandomSongs.view") {
                    body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","randomSongs":{"song":[{"id":"rnd-1","title":"夜曲","suffix":"mp3","duration":226}]}}}"#
                } else {
                    body = #"{"subsonic-response":{"status":"failed","error":{"code":70,"message":"unexpected"}}}"#
                }
                return PublicMediaServiceResponse(statusCode: 200, data: Data(body.utf8))
            },
            saltProvider: { "s2" }
        )
        let fallbackSongs = try await randomFallbackClient.librarySongs(session, offset: 0, count: 50)
        XCTAssertEqual(fallbackSongs.map(\.id), ["rnd-1"])
    }

    func testSubsonicStreamURLIncludesTimeOffsetOnlyWhenTranscodingAndPositive() throws {
        let endpoint = URL(string: "https://navidrome.example.test:4533/navidrome")!
        let session = SubsonicSession(endpoint: endpoint, username: "alice", password: "pw")
        let client = try SubsonicClient(endpoint: endpoint, saltProvider: { "fixedsalt" })

        let rawWithOffset = try client.streamURL(session, songID: "song-9", mode: .raw, timeOffset: 45)
        let rawQuery = URLComponents(url: rawWithOffset, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(rawQuery.first(where: { $0.name == "format" })?.value, "raw")
        XCTAssertNil(rawQuery.first(where: { $0.name == "timeOffset" }))

        let mp3Zero = try client.streamURL(session, songID: "song-9", mode: .mp3_320, timeOffset: 0)
        let mp3ZeroQuery = URLComponents(url: mp3Zero, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(mp3ZeroQuery.first(where: { $0.name == "format" })?.value, "mp3")
        XCTAssertEqual(mp3ZeroQuery.first(where: { $0.name == "maxBitRate" })?.value, "320")
        XCTAssertNil(mp3ZeroQuery.first(where: { $0.name == "timeOffset" }))

        let mp3Seek = try client.streamURL(session, songID: "song-9", mode: .mp3_320, timeOffset: 45)
        let mp3SeekQuery = URLComponents(url: mp3Seek, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(mp3SeekQuery.first(where: { $0.name == "timeOffset" })?.value, "45")

        let aacSeek = try client.streamURL(session, songID: "song-9", mode: .aac_256, timeOffset: 120)
        let aacSeekQuery = URLComponents(url: aacSeek, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(aacSeekQuery.first(where: { $0.name == "format" })?.value, "aac")
        XCTAssertEqual(aacSeekQuery.first(where: { $0.name == "timeOffset" })?.value, "120")
    }

    func testSubsonicStarredSongsAndCreatePlaylist() async throws {
        let endpoint = URL(string: "https://navidrome.example.test:4533/navidrome")!
        let session = SubsonicSession(endpoint: endpoint, username: "alice", password: "pw")
        let client = try SubsonicClient(
            endpoint: endpoint,
            transport: { request, _ in
                let path = request.url?.path ?? ""
                let body: String
                if path.hasSuffix("rest/getStarred2.view") {
                    body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","starred2":{"song":[{"id":"fav-1","title":"晴天","artist":"周杰伦","suffix":"flac","duration":269}]}}}"#
                } else if path.hasSuffix("rest/createPlaylist.view") {
                    body = #"{"subsonic-response":{"status":"ok","version":"1.16.1","playlist":{"id":"pl-created-1","name":"驾驶常听","owner":"alice","songCount":0,"public":false}}}"#
                } else {
                    body = #"{"subsonic-response":{"status":"failed","error":{"code":70,"message":"unexpected"}}}"#
                }
                return PublicMediaServiceResponse(statusCode: 200, data: Data(body.utf8))
            },
            saltProvider: { "s3" }
        )

        let starred = try await client.starredSongs(session)
        XCTAssertEqual(starred.map(\.id), ["fav-1"])
        let created = try await client.createPlaylist(session, name: " 驾驶常听 ")
        XCTAssertEqual(created.id, "pl-created-1")
        XCTAssertEqual(created.name, "驾驶常听")
        XCTAssertTrue(created.isEditable(by: "alice"))
    }
}
