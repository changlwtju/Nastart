import Foundation
import XCTest
@testable import NetworkMedia

final class AudioStationClientTests: XCTestCase {
    private let baseURL = URL(string: "https://nas.example.test:5001")!

    func testArtworkUsesDecodedBytesAndKeepsTheSlotScopedToItsAlbum() async throws {
        let session = AudioStationArtworkFixtureProtocol.session()
        defer { session.invalidateAndCancel() }
        let station = AudioStationSession(baseURL: URL(string: "http://127.0.0.1:1/")!, sid: "fixture", username: "fixture")
        let client = AudioStationClient(session: session)
        func request(_ number: Int) -> AudioStationArtworkRequest {
            let album = AudioStationAlbum(name: "合成专辑 \(number)", albumArtist: "合成歌手")
            return .init(kind: .album, identity: album.id, url: client.albumCoverURL(station, album: album))
        }
        let first = request(1)
        let second = request(2)
        let missing = request(3)
        let a = await AudioStationArtwork.load(first, using: session, maxPixelSize: 300)
        let b = await AudioStationArtwork.load(second, using: session, maxPixelSize: 300)
        let valid = try XCTUnwrap(a)
        XCTAssertEqual(valid.decoded.width, 300)
        XCTAssertNotEqual(valid.data, b?.data)

        var slot = AudioStationArtworkSlot()
        slot.set(valid.decoded, for: first)
        XCTAssertNotNil(slot.image(for: first))
        XCTAssertNil(slot.image(for: second))
        XCTAssertNil(slot.image(for: .init(kind: .album, identity: "other", url: first.url)))
        XCTAssertNil(slot.image(for: missing))
        slot.set(b?.decoded, for: second)
        XCTAssertNil(slot.image(for: first))
        XCTAssertNotNil(slot.image(for: second))
        for number in 3...7 {
            let invalid = await AudioStationArtwork.load(request(number), using: session, maxPixelSize: 300)
            XCTAssertNil(invalid)
        }

        XCTAssertEqual(AudioStationArtwork.inspect(Data(), status: 403, maxPixelSize: 300).outcome, "authorization")
        XCTAssertEqual(AudioStationArtwork.inspect(Data(), status: 404, maxPixelSize: 300).outcome, "no-resource")
        XCTAssertEqual(AudioStationArtwork.inspect(Data(), status: 503, maxPixelSize: 300).outcome, "temporarily-unavailable")
        XCTAssertEqual(AudioStationArtwork.inspect(Data("<html>login</html>".utf8), status: 200, maxPixelSize: 300).outcome,
                       "non-image-body")
    }

    func testListResumeDefaultsToStartForMusicAndRetainsSpoken() {
        XCTAssertFalse(AudioListResumePolicy.allowsResume(path: "/music/Track.flac", duration: 190))
        XCTAssertFalse(AudioListResumePolicy.allowsResume(path: "/music/Track.flac", duration: nil))
        XCTAssertTrue(AudioListResumePolicy.allowsResume(path: "/Podcasts/Episode.mp3", duration: 190))
        XCTAssertTrue(AudioListResumePolicy.allowsResume(path: nil, genre: "spoken word", duration: 190))
        XCTAssertTrue(AudioListResumePolicy.allowsResume(path: "/books/Chapter.m4b", duration: nil))
        XCTAssertTrue(AudioListResumePolicy.allowsResume(path: "/media/Meeting.wav", duration: 1_200))
        XCTAssertFalse(AudioListResumePolicy.isSpokenAudio(path: "/music/Long live track.flac", fileExtension: "flac", genre: "Music"))
        XCTAssertTrue(AudioListResumePolicy.isSpokenAudio(path: "/Recordings/Meeting.wav", fileExtension: "wav", genre: nil))
    }

    func testMissingAlbumArtworkOnlyLoadsExactTaggedTrackAndNeverFallsBackOn403OrNonImage() async throws {
        let session = AudioStationArtworkFixtureProtocol.session()
        defer { session.invalidateAndCancel() }
        let authorization = AudioStationSession(baseURL: try XCTUnwrap(URL(string: "http://127.0.0.1:1")),
                                                sid: "fixture", username: "fixture")
        let client = AudioStationClient(session: session)
        for (name, expected) in [("合成专辑可回退", true), ("合成专辑无精确候选", false),
                                 ("合成专辑 4", false), ("合成专辑 5", false)] {
            let album = AudioStationAlbum(name: name, albumArtist: "合成歌手", year: 2005)
            let request = AudioStationArtworkRequest(kind: .album, identity: album.id,
                url: client.albumCoverURL(authorization, album: album))
            var events: [String] = []
            let image = await AudioStationArtwork.loadAlbum(request, album: album,
                authorization: authorization, using: session, maxPixelSize: 256) { events.append($0) }
            XCTAssertEqual(image != nil, expected)
            if expected {
                XCTAssertEqual(image?.decoded.width, 256)
                XCTAssertEqual(image?.decoded.height, 256)
                XCTAssertTrue(events.contains("event=exact-track-candidates count=1"))
                let filter = try XCTUnwrap(events.first { $0.hasPrefix("event=exact-track-filter") })
                for expected in ["parsed=4", "exact=1", "missingAlbumName=1", "differentAlbumName=1", "differentEdition=1"] {
                    XCTAssertTrue(filter.contains(expected), filter)
                }
                XCTAssertTrue(events.contains("event=exact-track-cover-decoded"))
            } else if name == "合成专辑无精确候选" {
                XCTAssertTrue(events.contains("event=exact-track-candidates count=0"))
                XCTAssertTrue(events.contains { $0.hasPrefix("event=exact-track-filter") && $0.contains("differentAlbumArtist=1") })
                XCTAssertEqual(events.filter { $0.hasPrefix("generated") }.count, 1)
            } else {
                XCTAssertFalse(events.contains { $0.hasPrefix("event=exact-track") })
            }
        }
    }

    func testAlbumArtworkRejectsRequestFromOtherAuthorizationBeforeAnyGET() async throws {
        let session = AudioStationArtworkFixtureProtocol.session()
        defer { session.invalidateAndCancel() }
        let origin = try XCTUnwrap(URL(string: "http://127.0.0.1:1"))
        let owner = AudioStationSession(baseURL: origin, sid: "fixture-owner", username: "fixture")
        let other = AudioStationSession(baseURL: origin, sid: "fixture-different", username: "fixture")
        let album = AudioStationAlbum(name: "合成专辑 1", albumArtist: "合成歌手")
        let url = AudioStationClient(session: session).albumCoverURL(other, album: album)
        var observed: [String] = []
        let image = await AudioStationArtwork.loadAlbum(.init(kind: .album, identity: album.id, url: url),
            album: album, authorization: owner, using: session, maxPixelSize: 64) { observed.append($0) }
        XCTAssertNil(image)
        XCTAssertEqual(observed, ["event=album-authorization-or-identity-mismatch"])
    }

    func testAlbumCoverFallbackDistinguishesEmptyMalformedAndUnparseableSongLists() async throws {
        let fixtures = [
            (#"{"success":true,"data":{"songs":[]}}"#, "songRows", "0", "0"),
            (#"{"success":true}"#, "missingData", "unknown", "unknown"),
            (#"{"success":true,"data":[]}"#, "malformedData", "unknown", "unknown"),
            (#"{"success":true,"data":{"total":0}}"#, "missingSongs", "unknown", "unknown"),
            (#"{"success":true,"data":{"songs":{}}}"#, "malformedSongs", "unknown", "unknown"),
            (#"{"success":true,"data":{"songs":[{"id":"example-row","title":"Example"},"bad-row"]}}"#, "mixedSongRows", "2", "2"),
            (#"{"success":true,"data":{"songs":[{"id":"example-row"},{}]}}"#, "songRows", "2", "2"),
        ]
        let authorization = AudioStationSession(baseURL: baseURL, sid: "fixture-sid", username: "fixture-user")
        let album = AudioStationAlbum(name: "Example album", albumArtist: "Example artist", year: 2005)
        for (body, shape, raw, unparsed) in fixtures {
            let transport = Transport([(200, body), (200, body)])
            let client = AudioStationClient { try await transport.send($0) }
            let report = try await client.exactAlbumCoverCandidates(authorization, album: album)
            XCTAssertTrue(report.songs.isEmpty)
            XCTAssertEqual(report.diagnostic, "requested=true reply=\(shape) raw=\(raw) parsed=0 unparsed=\(unparsed) examined=0 rejected=0")
            let catalog = try await client.songs(authorization, album: album.name, albumArtist: album.albumArtist)
            XCTAssertTrue(catalog.isEmpty, "Regular catalog must preserve its handling of \(shape)")
            let requests = await transport.requests
            XCTAssertEqual(query(requests.first?.url)["limit"], "4")
            XCTAssertEqual(query(requests.first?.url)["offset"], "0")
        }
    }

    func testAlbumCoverFallbackCountsRejectedTagsWithoutChangingStrictMatching() async throws {
        let body = """
        {"success":true,"data":{"songs":[
          {"id":"safe-1","title":"One","additional":{"song_tag":{"album":"Example album","album_artist":"Example artist","year":2005}}},
          {"id":"safe-2","title":"Two","additional":{"song_tag":{"album":"Example album","year":2005}}},
          {"id":"safe-3","title":"Three","additional":{"song_tag":{"album":"Example album","album_artist":"Example artist"}}},
          {"id":"safe-4","title":"Four","additional":{"song_tag":{"album":"Example album","album_artist":"Example artist","year":2006}}}
        ]}}
        """
        let transport = Transport([(200, body)])
        let client = AudioStationClient { try await transport.send($0) }
        let authorization = AudioStationSession(baseURL: baseURL, sid: "fixture-sid", username: "fixture-user")
        let album = AudioStationAlbum(name: "Example album", albumArtist: "Example artist", year: 2005)
        let report = try await client.exactAlbumCoverCandidates(authorization, album: album)
        XCTAssertEqual(report.songs.map(\.id), ["safe-1"])
        XCTAssertEqual(report.diagnostic, "requested=true reply=songRows raw=4 parsed=4 unparsed=0 examined=4 rejected=3 exact=1 missingAlbumArtist=1 missingEdition=1 differentEdition=1")
        let notRequested = try await client.exactAlbumCoverCandidates(authorization, album: .init(name: album.name))
        XCTAssertFalse(notRequested.wasRequested)
        XCTAssertFalse(notRequested.hasSongRows)
        XCTAssertEqual(notRequested.diagnostic, "requested=false reply=not-requested")
        let requests = await transport.requests
        XCTAssertEqual(requests.count, 1)
    }

    func testAlbumIdentifierCandidatesCountSameFieldMatchesWithoutPublishingValues() async throws {
        let transport = Transport([
            (200, #"{"success":true,"data":{"albums":[{"name":"Example","id":"private-catalog","album_id":"private-album","album_version_id":123,"edition_id":"private-edition"}]}}"#),
            (200, #"{"success":true,"data":{"total":2,"songs":[{"id":"private-track1","title":"One","album_id":"private-album","album_version_id":123},{"id":"private-track2","title":"Two","additional":{"song_tag":{"album_id":"private-album","album_version_id":456,"edition_id":"private-other"}}}]}}"#)
        ])
        let client = AudioStationClient { try await transport.send($0) }
        let authorization = AudioStationSession(baseURL: baseURL, sid: "private-sid", username: "private-user")
        let albums = try await client.albums(authorization)
        let album = try XCTUnwrap(albums.first)
        let page = try await client.albumTracks(authorization, album: album, offset: 0, limit: 100)
        XCTAssertTrue(page.matchesAuthorizedRequest)
        let evidence = album.identifierCandidates.diagnostic(tracks: page.originalSongs)
        XCTAssertTrue(evidence.contains("row-id-to-album-id=true/2/0/1"))
        XCTAssertTrue(evidence.contains("album-id=true/2/2/1"))
        XCTAssertTrue(evidence.contains("version-id=true/2/1/2"))
        XCTAssertTrue(evidence.contains("edition-id=true/1/0/1"))
        XCTAssertFalse(evidence.contains("private-"))
        XCTAssertFalse(evidence.contains("123"))
        XCTAssertFalse(evidence.contains("456"))
        XCTAssertEqual(album.id, "|Example|0")
        XCTAssertTrue(album.identifierCandidates.hasConflictingCandidates(tracks: page.originalSongs))
    }

    func testReservedAudioStationNamesAreLocalizedForDisplayOnly() {
        let shared = AudioStationPlaylist(id: "shared", name: "__SYNO_AUDIO_SHARED_SONGS__", type: nil, sharingStatus: nil)
        let personal = AudioStationFolderEntry(id: "personal", name: "__SYNO_AUDIO_PERSONAL_SONGS__", path: "/music", isFolder: true, song: nil)
        let user = AudioStationPlaylist(id: "user", name: "__SYNO_AUDIO_USER_TITLE__", type: nil, sharingStatus: nil)
        XCTAssertEqual(shared.displayName, networkL("共享歌曲"))
        XCTAssertEqual(personal.displayName, networkL("个人歌曲"))
        XCTAssertEqual(shared.name, "__SYNO_AUDIO_SHARED_SONGS__")
        XCTAssertEqual(personal.path, "/music")
        XCTAssertEqual(user.displayName, user.name)
    }

    private actor Transport {
        private var replies: [(Int, String)]
        private(set) var requests: [URLRequest] = []

        init(_ replies: [(Int, String)]) {
            self.replies = replies
        }

        func send(_ request: URLRequest) throws -> (Data, HTTPURLResponse) {
            requests.append(request)
            guard !replies.isEmpty else { throw URLError(.badServerResponse) }
            let (status, body) = replies.removeFirst()
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status,
                httpVersion: "HTTP/1.1",
                headerFields: nil
            )!
            return (Data(body.utf8), response)
        }
    }

    private func query(_ url: URL?) -> [String: String] {
        guard let url, let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return [:]
        }
        return Dictionary(uniqueKeysWithValues: items.compactMap { item in item.value.map { (item.name, $0) } })
    }

    func testVerifySessionRejectsMissingPackageAndPermissionDenied() async {
        let missingTransport = Transport([
            (200, #"{"success":true,"data":{}}"#),
        ])
        let missingClient = AudioStationClient { try await missingTransport.send($0) }
        do {
            _ = try await missingClient.verifySession(baseURL: baseURL, sid: "sid-1", username: "tester")
            XCTFail("Expected packageNotInstalled")
        } catch {
            XCTAssertEqual(error as? AudioStationError, .packageNotInstalled)
        }

        let catalog = #"{"success":true,"data":{"SYNO.AudioStation.Info":{"path":"AudioStation/info.cgi","maxVersion":6},"SYNO.AudioStation.Song":{"path":"AudioStation/song.cgi","maxVersion":3},"SYNO.AudioStation.Stream":{"path":"AudioStation/stream.cgi","maxVersion":2}}}"#
        let deniedTransport = Transport([
            (200, catalog),
            (200, #"{"success":false,"error":{"code":102}}"#),
        ])
        let deniedClient = AudioStationClient { try await deniedTransport.send($0) }
        do {
            _ = try await deniedClient.verifySession(baseURL: baseURL, sid: "sid-1", username: "tester")
            XCTFail("Expected permissionDenied")
        } catch {
            XCTAssertEqual(error as? AudioStationError, .permissionDenied)
        }
    }

    func testCoverAlbumIdentityRequiresTheAlbumArtistAndRejectsConflictingScope() async throws {
        let rows = #"{"success":true,"data":{"songs":[{"id":"expected","title":"样片","additional":{"song_tag":{"artist":"曲目艺人","album":"同名专辑"}}},{"id":"different","title":"另一首","additional":{"song_tag":{"artist":"曲目艺人","album":"同名专辑","album_artist":"另一专辑艺人"}}}]}}"#
        let transport = Transport([(200, rows), (200, rows)])
        let client = AudioStationClient { try await transport.send($0) }
        let session = AudioStationSession(baseURL: baseURL, sid: "session", username: "fixture")
        let unscoped = try await client.songs(session)
        XCTAssertNil(unscoped.first?.coverAlbum)
        let scoped = try await client.songs(session, album: "同名专辑", albumArtist: "所选专辑艺人")
        XCTAssertEqual(scoped.first?.coverAlbum?.albumArtist, "所选专辑艺人")
        XCTAssertEqual(scoped.last?.coverAlbum?.albumArtist, "另一专辑艺人")
        XCTAssertEqual(scoped.first?.artist, "曲目艺人")
    }

    func testVerifySessionStreamPassthroughTranscodeAndBrowsing() async throws {
        let catalog = """
        {
          "success": true,
          "data": {
            "SYNO.AudioStation.Info": {"path": "AudioStation/info.cgi", "maxVersion": 6},
            "SYNO.AudioStation.Album": {"path": "AudioStation/album.cgi", "maxVersion": 3},
            "SYNO.AudioStation.Song": {"path": "AudioStation/song.cgi", "maxVersion": 3},
            "SYNO.AudioStation.Folder": {"path": "AudioStation/folder.cgi", "maxVersion": 3},
            "SYNO.AudioStation.Stream": {"path": "AudioStation/stream.cgi", "maxVersion": 2},
            "SYNO.AudioStation.Lyrics": {"path": "AudioStation/lyrics.cgi", "maxVersion": 2},
            "SYNO.AudioStation.Cover": {"path": "AudioStation/cover.cgi", "maxVersion": 3}
          }
        }
        """
        let info = #"{"success":true,"data":{"version_string":"7.3.0-5640","privilege":{"playlist_edit":true}}}"#
        let albumsJSON = #"{"success":true,"data":{"albums":[{"name":"七里香","album_artist":"周杰伦","display_artist":"周杰伦","year":2004}]}}"#
        let songsJSON = #"{"success":true,"data":{"songs":[{"id":"music_1+a","title":"七里香","path":"/music/七里香.flac","type":"flac","additional":{"song_tag":{"artist":"周杰伦","album":"七里香","track":1},"song_audio":{"codec":"flac","duration":299,"frequency":44100,"bitrate":912,"filesize":34000000}}}]}}"#
        let transport = Transport([(200, catalog), (200, info), (200, albumsJSON), (200, songsJSON)])
        let client = AudioStationClient { try await transport.send($0) }

        let session = try await client.verifySession(baseURL: baseURL, sid: "sid+ok", username: "tester")
        XCTAssertEqual(session.version, "7.3.0-5640")
        XCTAssertTrue(session.canEditPlaylists)

        let albums = try await client.albums(session)
        XCTAssertEqual(albums.count, 1)
        XCTAssertEqual(albums[0].name, "七里香")

        let songs = try await client.songs(session, album: "七里香", albumArtist: "周杰伦")
        XCTAssertEqual(songs.count, 1)
        XCTAssertEqual(songs[0].codec, "flac")
        XCTAssertEqual(songs[0].qualityBadge, "FLAC · 44.1 kHz")

        let directURL = try XCTUnwrap(client.streamURL(session, songID: songs[0].id, mode: .directPassthrough))
        XCTAssertEqual(query(directURL)["method"], "stream")
        XCTAssertTrue(directURL.absoluteString.contains("music_1%2Ba"))
        XCTAssertTrue(directURL.absoluteString.contains("sid%2Bok"))

        let mp3URL = try XCTUnwrap(client.streamURL(session, songID: songs[0].id, mode: .transcodeMP3))
        XCTAssertEqual(query(mp3URL)["method"], "transcode")
        XCTAssertEqual(query(mp3URL)["format"], "mp3")
        XCTAssertEqual(query(mp3URL)["bitrate"], "320000")

        let lyricsRaw = Data(#"{"success":true,"data":{"lyrics":"[00:18.00]窗外的麻雀"}}"#.utf8)
        XCTAssertEqual(AudioStationClient.unwrapLyricsJSON(lyricsRaw), "[00:18.00]窗外的麻雀")

        let suite = "AudioStationPrefs.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = AudioStationPassthroughPreferences(deliveryMode: .directPassthrough, transcodesOnCellular: true)
        prefs.save(to: defaults)
        let loaded = AudioStationPassthroughPreferences.load(from: defaults)
        XCTAssertEqual(loaded.effectiveMode(isCellularNetwork: false), .directPassthrough)
        XCTAssertEqual(loaded.effectiveMode(isCellularNetwork: true), .transcodeMP3)
    }

    func testAlbumParsingFiltersZeroYearAndReadsSongCount() async throws {
        let albumsJSON = """
        {
          "success": true,
          "data": {
            "albums": [
              {"name": "未设年份专辑", "year": 0},
              {"name": "十一月的萧邦", "display_artist": "周杰伦", "year": 2005, "song_count": 12}
            ]
          }
        }
        """
        let transport = Transport([(200, albumsJSON)])
        let client = AudioStationClient { try await transport.send($0) }
        let session = AudioStationSession(baseURL: baseURL, sid: "sid", username: "tester", version: nil, canEditPlaylists: false, apiCatalog: [:])
        let albums = try await client.albums(session)
        XCTAssertEqual(albums.count, 2)
        XCTAssertNil(albums[0].year)
        XCTAssertNil(albums[0].songCount)
        XCTAssertEqual(albums[1].year, 2005)
        XCTAssertEqual(albums[1].songCount, 12)
    }

    func testSignInPostsCredentialsInFormBodyInsteadOfURLQuery() async throws {
        let authInfo = #"{"success":true,"data":{"SYNO.API.Auth":{"path":"auth.cgi","maxVersion":7}}}"#
        let loginOK = #"{"success":true,"data":{"sid":"sid-post-1"}}"#
        let catalog = #"{"success":true,"data":{"SYNO.AudioStation.Info":{"path":"AudioStation/info.cgi","maxVersion":6},"SYNO.AudioStation.Song":{"path":"AudioStation/song.cgi","maxVersion":3},"SYNO.AudioStation.Stream":{"path":"AudioStation/stream.cgi","maxVersion":2}}}"#
        let infoOK = #"{"success":true,"data":{"version_string":"7.0","privilege":{"playlist_edit":false}}}"#

        let transport = Transport([
            (200, authInfo),
            (200, loginOK),
            (200, catalog),
            (200, infoOK),
        ])
        let client = AudioStationClient { try await transport.send($0) }
        let session = try await client.signIn(baseURL: baseURL, username: "alice", password: "p+w")
        XCTAssertEqual(session.sid, "sid-post-1")

        let requests = await transport.requests
        XCTAssertEqual(requests.count, 4)
        let loginReq = requests[1]
        XCTAssertEqual(loginReq.httpMethod, "POST")
        XCTAssertNil(loginReq.url?.query)
        let bodyText = String(data: loginReq.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(bodyText.contains("passwd=p%2Bw"))
        XCTAssertTrue(bodyText.contains("account=alice"))
    }

    func testAlbumCoverURLAlwaysIncludesAlbumArtistParameterMatchingWebClient() throws {
        let client = AudioStationClient(session: .shared)
        let session = AudioStationSession(baseURL: baseURL, sid: "sid-cover", username: "tester")

        let noArtist = AudioStationAlbum(name: "十一月的肖邦", albumArtist: nil, displayArtist: nil, year: 2005)
        let noArtistURL = try XCTUnwrap(client.albumCoverURL(session, album: noArtist))
        let noArtistItems = try XCTUnwrap(URLComponents(url: noArtistURL, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(noArtistItems.first(where: { $0.name == "album_name" })?.value, "十一月的肖邦")
        XCTAssertEqual(noArtistItems.first(where: { $0.name == "album_artist_name" })?.value, "")

        let displayOnly = AudioStationAlbum(name: "十一月的肖邦", albumArtist: nil, displayArtist: "周杰伦", year: 2005)
        let displayOnlyURL = try XCTUnwrap(client.albumCoverURL(session, album: displayOnly))
        let displayOnlyItems = try XCTUnwrap(URLComponents(url: displayOnlyURL, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(displayOnlyItems.first(where: { $0.name == "album_artist_name" })?.value, "")

        let withArtist = AudioStationAlbum(name: "七里香", albumArtist: "周杰伦", displayArtist: "周杰伦", year: 2004)
        let withArtistURL = try XCTUnwrap(client.albumCoverURL(session, album: withArtist))
        let withArtistItems = try XCTUnwrap(URLComponents(url: withArtistURL, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(withArtistItems.first(where: { $0.name == "album_artist_name" })?.value, "周杰伦")
    }

    func testFoldersSanitizeSelfLoopDuplicateIDsAndPreserveLegitimateSameNameSubfolders() async throws {
        let session = AudioStationSession(baseURL: baseURL, sid: "sid-folder", username: "tester")
        let client = AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            let parentID = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "id" })?.value
            let items: [[String: Any]]
            switch parentID {
            case nil:
                items = [
                    ["id": "dir_1", "title": "music", "path": "/music", "is_dir": true],
                    ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                    ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                ]
            case "dir_2":
                items = [
                    ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                    ["id": "dir_30", "title": "周杰伦合集", "path": "/video/media/music/周杰伦合集", "is_dir": true],
                    ["id": "dir_99", "title": "music", "path": "/video/media/music/music", "is_dir": true],
                ]
            default:
                items = []
            }
            let data = try JSONSerialization.data(withJSONObject: ["success": true, "data": ["items": items]])
            return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }

        let root = try await client.folders(session)
        XCTAssertEqual(root.map(\.id), ["dir_1", "dir_2"])
        XCTAssertEqual(root.map(\.name), ["music", "music"])

        let insideDir2 = try await client.folders(session, id: "dir_2")
        XCTAssertEqual(insideDir2.map(\.id), ["dir_30", "dir_99"])
    }

    func testFolderNavigationGuardsCycleDoubleTapOutOfOrderAndNavigateUp() throws {
        var nav = AudioStationFolderNavigationState()
        let dir1 = AudioStationFolderEntry(id: "dir_1", name: "music", path: "/music", isFolder: true)
        let dir2 = AudioStationFolderEntry(id: "dir_2", name: "music", path: "/video/media/music", isFolder: true)
        let child = AudioStationFolderEntry(id: "dir_30", name: "专辑", path: "/video/media/music/专辑", isFolder: true)
        let nestedSameName = AudioStationFolderEntry(id: "dir_99", name: "music", path: "/video/media/music/music", isFolder: true)

        let rootLoad = nav.beginReloadCurrent()
        XCTAssertNotNil(nav.commit(page: [dir1, dir2, dir2], for: rootLoad))
        XCTAssertEqual(nav.entries.map(\.id), ["dir_1", "dir_2"])

        // Rapid double-tap on dir_2 rejects second concurrent open.
        let openDir2 = try XCTUnwrap(nav.beginOpen(dir2))
        XCTAssertNil(nav.beginOpen(dir2))

        // While dir_2 is pending, navigating back up cancels/supersedes dir_2.
        let goUp = nav.beginBreadcrumb(to: nil)
        XCTAssertNil(nav.commit(page: [child], for: openDir2))
        XCTAssertNotNil(nav.commit(page: [dir1, dir2], for: goUp))
        XCTAssertEqual(nav.breadcrumbs.map(\.id), [])

        // Re-open dir_2 cleanly, ensure self-loop & ancestor cycle are filtered while nested same-name ID passes.
        let openDir2Again = try XCTUnwrap(nav.beginOpen(dir2))
        let dir2Page = nav.commit(page: [dir2, child, nestedSameName], for: openDir2Again)
        XCTAssertEqual(dir2Page?.droppedSelfLoopCount, 1)
        XCTAssertEqual(nav.entries.map(\.id), ["dir_30", "dir_99"])
        XCTAssertNil(nav.beginOpen(dir2))

        // Open child, verify ancestor dir_2 cycle filtered and cannot reopen dir_2.
        let openChild = try XCTUnwrap(nav.beginOpen(child))
        let childPage = nav.commit(page: [dir2, child, nestedSameName], for: openChild)
        XCTAssertEqual(childPage?.droppedSelfLoopCount, 1)
        XCTAssertEqual(childPage?.droppedAncestorCycleCount, 1)
        XCTAssertEqual(nav.entries.map(\.id), ["dir_99"])
        XCTAssertNil(nav.beginOpen(dir2))

        // Open nestedSameName (different ID despite same title "music").
        let openNested = try XCTUnwrap(nav.beginOpen(nestedSameName))
        XCTAssertNotNil(nav.commit(page: [], for: openNested))
        XCTAssertEqual(nav.breadcrumbs.map(\.id), ["dir_2", "dir_30", "dir_99"])

        // Navigate back up to index 0 (dir_2).
        let backToDir2 = nav.beginBreadcrumb(to: 0)
        XCTAssertNotNil(nav.commit(page: [child, nestedSameName], for: backToDir2))
        XCTAssertEqual(nav.breadcrumbs.map(\.id), ["dir_2"])
    }

    func testPlaylistEditabilityAddSongRefreshesChecksDuplicatesAndRejectsReadOnly() async throws {
        let editableSession = AudioStationSession(
            baseURL: baseURL,
            sid: "sid-edit",
            username: "editor",
            canEditPlaylists: true
        )
        let readOnlySession = AudioStationSession(
            baseURL: baseURL,
            sid: "sid-ro",
            username: "viewer",
            canEditPlaylists: false
        )

        let normal = AudioStationPlaylist(id: "pl_1", name: "常听清单", type: "normal", sharingStatus: "none", library: "personal")
        let smart = AudioStationPlaylist(id: "pl_smart", name: "智能歌单", type: "smart", sharingStatus: "none", library: "personal")
        let sharedPseudo = AudioStationPlaylist(
            id: "playlist_personal_normal/__SYNO_AUDIO_SHARED_SONGS__",
            name: "__SYNO_AUDIO_SHARED_SONGS__",
            type: "normal",
            sharingStatus: "none",
            library: "personal"
        )
        let explicitReadOnly = AudioStationPlaylist(id: "pl_ro", name: "只读歌单", type: "normal", sharingStatus: "none", library: "shared", isReadOnly: true)

        XCTAssertEqual(
            AudioStationPlaylist.editablePlaylists(from: [normal, smart, sharedPseudo, explicitReadOnly], in: editableSession).map(\.id),
            ["pl_1"]
        )
        XCTAssertEqual(
            AudioStationPlaylist.editablePlaylists(from: [normal, smart, sharedPseudo, explicitReadOnly], in: readOnlySession),
            []
        )

        actor ServerMock {
            var playlistTrackIDs = ["song_existing"]
            var updateCalls = 0

            func handle(_ request: URLRequest) throws -> (Data, HTTPURLResponse) {
                let url = try XCTUnwrap(request.url)
                let bodyText = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                if request.httpMethod == "POST" {
                    let comps = URLComponents(string: "http://fixture.invalid?" + bodyText)
                    let method = comps?.queryItems?.first(where: { $0.name == "method" })?.value ?? ""
                    if method == "updatesongs" {
                        updateCalls += 1
                        let added = comps?.queryItems?.first(where: { $0.name == "songs" })?.value ?? ""
                        playlistTrackIDs.append(added)
                        return (Data(#"{"success":true,"data":{}}"#.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
                    }
                } else {
                    let method = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "method" })?.value ?? ""
                    if method == "getinfo" {
                        let songsJSON: [[String: Any]] = playlistTrackIDs.map { ["id": $0, "title": "Track \($0)", "path": "/music/\($0).flac"] }
                        let data = try JSONSerialization.data(withJSONObject: [
                            "success": true,
                            "data": ["playlists": [["id": "pl_1", "additional": ["songs": songsJSON]]]]
                        ])
                        return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
                    }
                }
                return (Data(#"{"success":false,"error":{"code":400}}"#.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
        }
        let serverMock = ServerMock()
        let client = AudioStationClient { request in
            try await serverMock.handle(request)
        }

        // Duplicate detection skips updatesongs write.
        let dupOutcome = try await client.addSong("song_existing", to: normal, in: editableSession)
        XCTAssertEqual(dupOutcome, .alreadyExists(playlist: normal))
        let callsAfterDup = await serverMock.updateCalls
        XCTAssertEqual(callsAfterDup, 0)

        // New track triggers POST updatesongs and refreshes songs using same authorization.
        let addedOutcome = try await client.addSong("song_new", to: normal, in: editableSession)
        let callsAfterAdd = await serverMock.updateCalls
        XCTAssertEqual(callsAfterAdd, 1)
        if case let .added(playlist, refreshedSongs) = addedOutcome {
            XCTAssertEqual(playlist.id, "pl_1")
            XCTAssertEqual(refreshedSongs.map(\.id), ["song_existing", "song_new"])
        } else {
            XCTFail("Expected .added outcome")
        }

        // Read-only session or playlist throws readOnlyPermission without calling server.
        do {
            _ = try await client.addSong("song_other", to: normal, in: readOnlySession)
            XCTFail("Expected readOnlyPermission")
        } catch let error as AudioStationPlaylistWriteError {
            XCTAssertEqual(error, .readOnlyPermission)
        }
    }

    @MainActor
    func testLocalFavoritesStoreIsClearlyLocalAndScopedPerServerAndAccount() {
        XCTAssertFalse(AudioStationSongFavoriteCapability.supportsServerLikeSync)
        let suiteName = "AudioStationLocalFavoritesTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let store = AudioStationLocalFavoritesStore(defaults: defaults)
        let alice = AudioStationSession(baseURL: baseURL, sid: "s1", username: "Alice")
        let bob = AudioStationSession(baseURL: baseURL, sid: "s2", username: "Bob")
        let song = AudioStationSong(id: "music_1", title: "夜曲", path: "/music/夜曲.flac", codec: "flac",
                                    artist: "周杰伦", album: "十一月的肖邦", albumArtist: nil, genre: nil,
                                    trackNumber: 1, discNumber: 1, year: 2005, durationSeconds: 226,
                                    bitrateKbps: nil, sampleRateHz: 44100, filesize: 1000)

        XCTAssertFalse(store.isFavorite(song.id, in: alice))
        XCTAssertTrue(store.toggle(song, in: alice))
        XCTAssertTrue(store.isFavorite(song.id, in: alice))
        XCTAssertFalse(store.isFavorite(song.id, in: bob))

        let reloaded = AudioStationLocalFavoritesStore(defaults: defaults)
        XCTAssertTrue(reloaded.isFavorite(song.id, in: alice))
        XCTAssertFalse(reloaded.isFavorite(song.id, in: bob))
        XCTAssertFalse(reloaded.toggle(song, in: alice))
        XCTAssertFalse(reloaded.isFavorite(song.id, in: alice))
    }

    @MainActor
    func testCreatePlaylistPostsPersonalFormAndRecentStoreSeparatesAccountsWithoutPositions() async throws {
        let baseURL = URL(string: "https://nas.example.test:5001")!
        let session = AudioStationSession(baseURL: baseURL, sid: "sid-create", username: "Alice", canEditPlaylists: true)
        var capturedBody = ""
        let client = AudioStationClient { request in
            capturedBody = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let payload = #"{"success":true,"data":{"id":"pl-new-1"}}"#
            return (Data(payload.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }

        let created = try await client.createPlaylist(session, name: "  夜曲精选  ")
        XCTAssertEqual(created.id, "pl-new-1")
        XCTAssertEqual(created.name, "夜曲精选")
        XCTAssertTrue(created.isEditable(in: session))
        XCTAssertTrue(capturedBody.contains("method=create"))
        XCTAssertTrue(capturedBody.contains("library=personal"))

        let readOnlySession = AudioStationSession(baseURL: baseURL, sid: "sid-ro", username: "Guest", canEditPlaylists: false)
        do {
            _ = try await client.createPlaylist(readOnlySession, name: "不可写")
            XCTFail("Read-only account must fail")
        } catch AudioStationPlaylistWriteError.readOnlyPermission {}

        let suiteName = "AudioRecentPlaybackTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let recentStore = AudioRecentPlaybackStore(defaults: defaults)
        let aliceScope = AudioRecentPlaybackStore.audioStationScopeKey(for: session)
        let bobScope = AudioRecentPlaybackStore.audioStationScopeKey(for: readOnlySession)
        let song = AudioStationSong(id: "s-1", title: "夜曲", path: "/music/夜曲.flac", codec: "flac",
                                    artist: "周杰伦", album: "十一月的肖邦", durationSeconds: 226)
        recentStore.record(AudioRecentSongRecord(audioStationSong: song), inScope: aliceScope)
        XCTAssertEqual(recentStore.records(forScopeKey: aliceScope).map(\.songID), ["s-1"])
        XCTAssertTrue(recentStore.records(forScopeKey: bobScope).isEmpty)
        XCTAssertFalse(song.allowsListResume)
    }

    func testExtractPlaylistArtworkCandidatesKeepsMissingAlbumArtistAndDedupesSameAlbum() {
        let empty = AudioStationPlaylist.extractPlaylistArtworkCandidates(from: [])
        XCTAssertTrue(empty.candidates.isEmpty)
        XCTAssertEqual(empty.filteredMissingAlbumArtistCount, 0)

        let songs: [AudioStationSong] = [
            AudioStationSong(id: "s1", title: "跨时代", path: "/1.flac", codec: "flac", artist: "周杰伦", album: "跨时代", albumArtist: "周杰伦"),
            AudioStationSong(id: "s2", title: "明明就", path: "/2.flac", codec: "flac", artist: "周杰伦", album: "十二新作", albumArtist: nil),
            AudioStationSong(id: "s3", title: "告白气球", path: "/3.flac", codec: "flac", artist: "周杰伦", album: "周杰伦的床边故事", albumArtist: nil),
            AudioStationSong(id: "s4", title: "以父之名", path: "/4.flac", codec: "flac", artist: "周杰伦", album: "叶惠美", albumArtist: nil),
            AudioStationSong(id: "s5", title: "晴天", path: "/5.flac", codec: "flac", artist: "周杰伦", album: "叶惠美", albumArtist: nil),
        ]
        let extracted = AudioStationPlaylist.extractPlaylistArtworkCandidates(from: songs)
        XCTAssertEqual(extracted.candidates.map(\.song.id), ["s1", "s2", "s3", "s4"])
        XCTAssertEqual(extracted.filteredMissingAlbumArtistCount, 3)
    }
}
