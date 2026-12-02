import Foundation
import XCTest
@testable import NetworkMedia

final class AudioStationClientTests: XCTestCase {
    private let baseURL = URL(string: "https://nas.example.test:5001")!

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
}
