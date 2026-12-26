import AVFoundation
import Network
import AVFoundation
import NetworkMedia
import Security
import SwiftUI
import UIKit
import XCTest
@testable import Nastart

final class AudioLyricsTests: XCTestCase {
    func testAudioCollectionSearchAcceptsEitherChineseScriptAndLocalizedLatinText() {
        XCTAssertTrue(AudioCollectionQuery(" 夜曲 ").matches("夜曲", "周杰倫"))
        XCTAssertTrue(AudioCollectionQuery("周杰伦").matches("夜曲", "周杰倫", nil))
        XCTAssertTrue(AudioCollectionQuery("葉惠美").matches("晴天", nil, "叶惠美"))
        XCTAssertTrue(AudioCollectionQuery("cafe").matches("Café del Mar"))
        XCTAssertTrue(AudioCollectionQuery("ａｂ").matches("AB album"))
        XCTAssertFalse(AudioCollectionQuery("现场").matches("夜曲", "周杰倫", nil))
        XCTAssertFalse(AudioCollectionQuery("杰伦").matches(nil, "王菲"))
        XCTAssertTrue(AudioCollectionQuery(" \n\t").matches(nil))
    }

    @MainActor
    func testAudioStationPlayedEmbeddedArtworkSharesOneVerifiedEditionAndReopensFromDisk() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = AudioStationPlayedArtworkCache(directory: root)
        let store = AudioStationStore(offlineClient: try playedAlbumClient(tags: [playedAlbumTags()]), playedArtworkCache: cache)
        let album = AudioStationAlbum(name: "合成同名专辑", displayArtist: "合成演唱者")
        let songs = try await store.loadAlbumSongs(album)
        let song = try XCTUnwrap(songs.first)
        let authorization = try XCTUnwrap(store.session)
        let request = try XCTUnwrap(store.playbackQueue(from: songs, selected: song, playFromBeginning: true,
                                                        dsmSession: nil, album: album)?.initial.request)
        let receive = try XCTUnwrap(request.audioStationMetadata?.savePlayedArtwork)
        let png = playedArtworkPNG(.red)
        var gate = AudioStationPlayedArtworkGate()
        _ = await AudioPlaybackTrack.resolveArtwork(embedded: png, primary: nil, album: nil, origin: nil,
            load: { _, _ in XCTFail("Fallback must not request other assets"); return nil },
            onEmbedded: { gate.decoded($0) }, observe: { _, _ in })
        XCTAssertNil(gate.take())
        XCTAssertNil(store.playedArtwork(for: album, authorization: authorization))
        gate.confirmPlayback()
        let played = try XCTUnwrap(gate.take())
        XCTAssertNil(gate.take())
        XCTAssertEqual(played.originalWidth, 16)
        XCTAssertEqual(played.originalHeight, 12)
        receive(played)
        let published = try XCTUnwrap(store.playedArtwork(for: album, authorization: authorization))
        XCTAssertTrue(published.image === played.image)

        let proof = try AudioStationPlayedArtworkProof.verify(album: album, originals: songs, authorization: authorization).get()
        for _ in 0..<100 {
            if await cache.load(key: proof.cacheKey) != nil { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        let reopened = AudioStationStore(offlineClient: try playedAlbumClient(tags: [playedAlbumTags()]),
            playedArtworkCache: .init(directory: root), authorization: authorization)
        XCTAssertNil(reopened.playedArtwork(for: album, authorization: authorization))
        _ = try await reopened.loadAlbumSongs(album)
        let restored = try XCTUnwrap(reopened.playedArtwork(for: album, authorization: authorization))
        XCTAssertEqual(restored.originalWidth, played.originalWidth)
        XCTAssertEqual(restored.image.width, played.image.width)
        let playedPixels = try XCTUnwrap(UIImage(cgImage: played.image).pngData())
        let restoredPixels = try XCTUnwrap(UIImage(cgImage: restored.image).pngData())
        XCTAssertEqual(restoredPixels, playedPixels)

        let replacement = AudioStationStore(offlineClient: try playedAlbumClient(tags: [playedAlbumTags()], prefix: "reissued-"),
            playedArtworkCache: .init(directory: root), authorization: authorization)
        _ = try await replacement.loadAlbumSongs(album)
        XCTAssertNil(replacement.playedArtwork(for: album, authorization: authorization))

        for other in [
            AudioStationSession(baseURL: authorization.baseURL, sid: authorization.sid, username: "other"),
            AudioStationSession(baseURL: authorization.baseURL, sid: "other", username: authorization.username),
            AudioStationSession(baseURL: URL(string: "http://127.0.0.1:2/")!, sid: authorization.sid, username: authorization.username)
        ] {
            let isolated = AudioStationStore(offlineClient: try playedAlbumClient(tags: [playedAlbumTags()]),
                playedArtworkCache: .init(directory: root), authorization: other)
            _ = try await isolated.loadAlbumSongs(album)
            XCTAssertNil(isolated.playedArtwork(for: album, authorization: other))
            XCTAssertNil(store.playedArtwork(for: album, authorization: other))
        }
    }

    @MainActor
    func testAudioStationPlayedArtworkRejectsOtherEditionsMissingArtistAndIncompleteCatalog() async throws {
        let album = AudioStationAlbum(name: "合成同名专辑", displayArtist: "合成演唱者")
        let cases = [
            (album, [playedAlbumTags(year: 2005), playedAlbumTags(year: 2020)], 2, AudioStationPlayedArtworkProof.Rejection.mixedEditions),
            (AudioStationAlbum(name: album.name, year: 2010), [playedAlbumTags()], 1, .editionMismatch),
            (album, [playedAlbumTags(albumArtist: nil)], 1, .missingOriginalAlbumArtist),
            (album, [playedAlbumTags(year: nil)], 1, .missingOriginalEdition),
            (album, [playedAlbumTags()], 2, .incompleteDirectory),
        ]
        for (directory, tags, total, expected) in cases {
            let store = AudioStationStore(offlineClient: try playedAlbumClient(tags: tags, total: total))
            let songs = try await store.loadAlbumSongs(directory)
            if expected != .incompleteDirectory {
                let authorization = try XCTUnwrap(store.session)
                let verified = AudioStationPlayedArtworkProof.verify(album: directory, originals: songs, authorization: authorization)
                XCTAssertEqual(verified, .failure(expected))
            }
            let song = try XCTUnwrap(songs.first)
            let request = try XCTUnwrap(store.playbackQueue(from: songs, selected: song, playFromBeginning: true,
                dsmSession: nil, album: directory)?.initial.request)
            XCTAssertNil(request.audioStationMetadata?.savePlayedArtwork)
        }
        let redirected = AudioStationStore(offlineClient: try playedAlbumClient(tags: [playedAlbumTags()],
            responseURL: URL(string: "http://127.0.0.1:3/")))
        let songs = try await redirected.loadAlbumSongs(album)
        let song = try XCTUnwrap(songs.first)
        let request = try XCTUnwrap(redirected.playbackQueue(from: songs, selected: song, playFromBeginning: true,
            dsmSession: nil, album: album)?.initial.request)
        XCTAssertNil(request.audioStationMetadata?.savePlayedArtwork)
    }

    @MainActor
    func testAudioStationEmbeddedDecodeReportsPixelsWithNoBackfillReceiver() async throws {
        let png = playedArtworkPNG(.blue)
        var events: [String] = []
        let image = await AudioPlaybackTrack.resolveArtwork(embedded: png, primary: nil, album: nil, origin: nil,
            load: { _, _ in nil }, observe: { stage, event in events.append("\(stage) \(event)") })
        XCTAssertNotNil(image)
        XCTAssertTrue(events.contains("artwork-embedded decoded source=embedded original=16x12 decoded=16x12"))

        events.removeAll()
        _ = await AudioPlaybackTrack.resolveArtwork(embedded: Data([0xff, 0x00]), primary: nil, album: nil, origin: nil,
            load: { _, _ in nil }, observe: { stage, event in events.append("\(stage) \(event)") })
        XCTAssertTrue(events.contains("artwork-embedded decode-failed source=embedded original=unknown decoded=none"))
    }

    @MainActor
    func testAudioStationPlayedArtworkPreserves200SourceAndRejectsAuthorizationFailure() async throws {
        let authorization = AudioStationSession(baseURL: URL(string: "https://station.invalid/")!,
            sid: "synthetic", username: "synthetic")
        let album = AudioStationAlbum(name: "合成同名专辑")
        let request = AudioStationArtworkRequest(kind: .album, identity: album.id,
            url: AudioStationClient(session: .shared).albumCoverURL(authorization, album: album))
        let png = playedArtworkPNG(.red)
        let fallback = try await decodePlayedArtwork(embedded: png)
        let original = playedArtworkPNG(.green)
        for status in [200, 404, 401, 403] {
            let transport = makeSession { _ in (status, ["Content-Type": "image/png"], status == 200 ? original : Data()) }
            var events: [String] = []
            let fetched = await AudioStationArtwork.loadAlbumResult(request, album: album, authorization: authorization,
                using: transport, maxPixelSize: 640, observe: { events.append($0) })
            let isMissing: Bool
            if case .missing = fetched { isMissing = true } else { isMissing = false }
            let selected = AudioStationPlayedArtwork.fallback(fallback, original: fetched.image?.decoded,
                confirmedMissing: isMissing)
            switch status {
            case 200:
                XCTAssertEqual(fetched.image?.data, original)
                XCTAssertNil(selected)
            case 404:
                XCTAssertTrue(selected?.image === fallback.image)
                XCTAssertTrue(events.contains("event=exact-track-filter requested=false reply=not-requested reason=missing-album-artist"))
                XCTAssertFalse(events.contains { $0.contains("exact-track-candidates count=0") })
            default:
                XCTAssertFalse(isMissing)
                XCTAssertNil(selected)
            }
        }

        var playbackFirst = AudioStationPlayedArtworkGate()
        playbackFirst.confirmPlayback()
        XCTAssertNil(playbackFirst.take())
        playbackFirst.decoded(fallback)
        XCTAssertTrue(playbackFirst.take()?.image === fallback.image)
    }

    @MainActor
    func testAudioStationPlayedArtworkFromNativeMP3Clock() async throws {
        let store = AudioStationStore(offlineClient: try playedAlbumClient(tags: [playedAlbumTags()]))
        let album = AudioStationAlbum(name: "合成同名专辑")
        let songs = try await store.loadAlbumSongs(album)
        let song = try XCTUnwrap(songs.first)
        let verified = try XCTUnwrap(store.playbackQueue(from: songs, selected: song, playFromBeginning: true,
            dsmSession: nil, album: album)?.initial.request.audioStationMetadata)
        let receive = try XCTUnwrap(verified.savePlayedArtwork)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp3")
        defer { try? FileManager.default.removeItem(at: file) }
        let png = playedArtworkPNG(.blue)
        var fileBytes = id3([
            frame("APIC", bytes([3], Data("image/png\0".utf8), [3, 0], png))
        ])
        fileBytes.append(try OfflineAudioNowPlayingScene.silentMP3(frameCount: 200))
        try fileBytes.write(to: file)
        let request = MediaPlaybackRequest(url: file, title: "合成歌曲.mp3", contentKind: .audio,
            audioStationMetadata: AudioStationPlaybackMetadata(title: verified.title, artist: nil, album: nil,
                albumArtworkURL: nil, albumArtworkID: nil, sourceQuality: verified.sourceQuality, delivery: verified.delivery,
                savePlayedArtwork: receive))
        let folder = FolderPlaybackSession(queue: MediaPlaybackQueue(requests: [request], startingIndex: 0),
            initial: PreparedFolderPlayback(request), prepare: { item, _ in PreparedFolderPlayback(item) })
        defer { folder.stop() }
        let authorization = try XCTUnwrap(store.session)
        XCTAssertNil(store.playedArtwork(for: album, authorization: authorization))
        folder.start()
        let track = try XCTUnwrap(folder.audioTrack)
        for _ in 0..<160 {
            if store.playedArtwork(for: album, authorization: authorization) != nil { break }
            try await Task.sleep(for: .milliseconds(25))
        }
        let artwork = try XCTUnwrap(store.playedArtwork(for: album, authorization: authorization))
        XCTAssertEqual(artwork.originalWidth, 16)
        XCTAssertEqual(artwork.originalHeight, 12)
        XCTAssertGreaterThan(track.session.elapsedSeconds, 0)
    }

    @MainActor private func decodePlayedArtwork(embedded: Data) async throws -> AudioStationPlayedArtwork {
        var result: AudioStationPlayedArtwork?
        _ = await AudioPlaybackTrack.resolveArtwork(embedded: embedded, primary: nil, album: nil, origin: nil,
            load: { _, _ in nil }, onEmbedded: { result = $0 }, observe: { _, _ in })
        return try XCTUnwrap(result)
    }

    private func playedArtworkPNG(_ color: UIColor) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 16, height: 12), format: format).pngData { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 16, height: 12))
        }
    }

    private func playedAlbumTags(albumArtist: String? = "合成专辑艺人", year: Int? = 2005) -> [String: Any] {
        var tags: [String: Any] = ["album": "合成同名专辑", "artist": "合成演唱者"]
        tags["album_artist"] = albumArtist
        tags["year"] = year
        return tags
    }

    private func playedAlbumClient(tags: [[String: Any]], total: Int? = nil, prefix: String = "",
                                   responseURL: URL? = nil) throws -> AudioStationClient {
        let songs = tags.enumerated().map { index, tag in
            ["id": "\(prefix)fixture-\(index)", "title": "合成歌曲", "additional": ["song_tag": tag]] as [String: Any]
        }
        let payload = try JSONSerialization.data(withJSONObject: [
            "success": true, "data": ["total": total ?? tags.count, "songs": songs]
        ])
        return AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            XCTAssertEqual(query.first(where: { $0.name == "api" })?.value, "SYNO.AudioStation.Song")
            XCTAssertEqual(query.first(where: { $0.name == "album" })?.value, "合成同名专辑")
            return (payload, try XCTUnwrap(HTTPURLResponse(url: responseURL ?? url, statusCode: 200, httpVersion: nil, headerFields: nil)))
        }
    }

    @MainActor
    func testAudioStationMP3KeepsSourceIdentityWithoutEmbeddedTags() async throws {
        let store = AudioStationStore(offlineClient: AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            let body = #"{"success":true,"data":{"songs":[{"id":"fixture-track","title":"合成歌曲","path":"music/sample.flac","additional":{"song_tag":{"artist":"合成艺人"},"song_audio":{"codec":"flac","frequency":44100,"duration":40}}}]}}"#
            return (Data(body.utf8), try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)))
        })
        store.passthrough.deliveryMode = .transcodeMP3
        let album = AudioStationAlbum(name: "同名合成专辑", albumArtist: "合成专辑艺人")
        let songs = try await store.loadAlbumSongs(album)
        let song = try XCTUnwrap(songs.first)
        let request = try XCTUnwrap(store.playbackQueue(from: songs, selected: song, playFromBeginning: true, dsmSession: nil)?.initial.request)
        let items = try XCTUnwrap(URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertTrue(items.contains(URLQueryItem(name: "method", value: "transcode")))
        XCTAssertTrue(items.contains(URLQueryItem(name: "bitrate", value: "320000")))
        XCTAssertEqual(request.fileExtensionHint, "mp3")
        let metadata = try XCTUnwrap(request.audioStationMetadata)
        XCTAssertEqual(metadata.sourceQuality, "FLAC · 44.1 kHz")
        let artURL = try XCTUnwrap(metadata.albumArtworkURL)
        let artQuery = URLComponents(url: artURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(artQuery.contains(URLQueryItem(name: "album_name", value: "同名合成专辑")))
        XCTAssertTrue(artQuery.contains(URLQueryItem(name: "album_artist_name", value: "合成专辑艺人")))
        XCTAssertEqual(metadata.artist, "合成艺人")

        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp3")
        defer { try? FileManager.default.removeItem(at: file) }
        try OfflineAudioNowPlayingScene.silentMP3(frameCount: 8).write(to: file)
        let embedded = await AudioTrackMetadata.read(url: file, fileExtension: "mp3", session: .shared)
        XCTAssertEqual(embedded.sampleRate, 44_100)
        XCTAssertNil(embedded.title)
        XCTAssertNil(embedded.artist)
        XCTAssertNil(embedded.album)
        XCTAssertNil(embedded.artwork)
        XCTAssertTrue(embedded.lyrics.isEmpty)
        let display = AudioPlaybackTrack.TrackDisplay(embedded, title: nil, fallbackTitle: request.title, source: metadata)
        XCTAssertEqual(display.title, "合成歌曲")
        XCTAssertEqual(display.artist, "合成艺人")
        XCTAssertEqual(display.album, "同名合成专辑")
        let query = try XCTUnwrap(AudioPlaybackTrack.makeLyricsQuery(request: request, track: embedded, duration: request.totalDurationSeconds))
        XCTAssertEqual(query.track, "合成歌曲")
        XCTAssertEqual(query.artist, "合成艺人")
        XCTAssertEqual(query.album, "同名合成专辑")
        XCTAssertEqual(query.duration, 40)
    }

    @MainActor
    func testArtworkUsesExactOriginAlbumAfterMissingOrInvalidSongArt() async throws {
        let origin = try XCTUnwrap(URL(string: "https://station.invalid/webapi/stream.cgi"))
        let song = try XCTUnwrap(URL(string: "https://station.invalid:443/webapi/cover.cgi?role=song"))
        let album = try XCTUnwrap(URL(string: "https://station.invalid/webapi/cover.cgi?role=album"))
        let wrongAlbum = try XCTUnwrap(URL(string: "https://station.invalid:8443/webapi/cover.cgi?role=album"))
        let size = CGSize(width: 9, height: 11)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.systemTeal.setFill(); context.fill(CGRect(origin: .zero, size: size))
        }
        for failedSong in [nil, Data("{\"success\":false}".utf8)] as [Data?] {
            var requested: [URL] = [], events: [String] = []
            let art = await AudioPlaybackTrack.resolveArtwork(embedded: nil, primary: song, album: album, origin: origin,
                load: { url, _ in requested.append(url); return url == song ? failedSong : png },
                observe: { stage, result in events.append("\(stage):\(result)") })
            XCTAssertEqual(requested, [song, album])
            XCTAssertEqual(art?.width, 9)
            XCTAssertTrue(events.contains("artwork-album:decoded"))
            XCTAssertEqual(events.last, "artwork-selected:artwork-album")
            XCTAssertEqual(events.contains("artwork-song:decode-failed"), failedSong != nil)
        }
        let blocked = await AudioPlaybackTrack.resolveArtwork(embedded: nil, primary: nil, album: wrongAlbum, origin: origin,
            load: { _, _ in XCTFail("Different-origin album art was requested"); return png }, observe: { _, _ in })
        XCTAssertNil(blocked)
        var embeddedEvents: [String] = []
        let embedded = await AudioPlaybackTrack.resolveArtwork(embedded: png, primary: song, album: album, origin: origin,
            load: { _, _ in XCTFail("Valid embedded art should win"); return nil },
            observe: { embeddedEvents.append("\($0):\($1)") })
        XCTAssertEqual(embedded?.width, 9)
        XCTAssertTrue(embeddedEvents.contains("artwork-song:not-requested reason=embedded-selected"))
        XCTAssertTrue(embeddedEvents.contains("artwork-album:not-requested reason=embedded-selected"))
        XCTAssertEqual(AudioStationPlaybackDiagnostics.result(for: URLError(.serverCertificateUntrusted)), "tls--1202")
        XCTAssertEqual(AudioStationPlaybackDiagnostics.result(for: URLError(.timedOut)), "url--1001")
    }

    @MainActor
    func testStationLyricsSeparatesAPIErrorEmptySuccessAndFormatMismatch() {
        let cases: [(String, Bool, String, Int)] = [
            (#"{"success":true,"data":{"lyrics":""}}"#, true, "api=success parse=empty-lyrics", 0),
            (#"{"success":true,"data":{"lyrics":null}}"#, true, "api=success parse=empty-lyrics", 0),
            (#"{"success":true,"data":{"unexpected":"fixture-private"}}"#, true, "api=success parse=format-mismatch", 0),
            (#"{"success":true,"data":{"lyrics":[42]}}"#, true, "api=success parse=format-mismatch", 0),
            (#"{"success":false,"error":{"code":119,"message":"fixture-private"}}"#, true, "api=error-119 parse=not-attempted", 0),
            (#"{"success":true,"data":{"lyrics":"[00:12.5]fixture-private"}}"#, true, "api=success parse=timed lines=1", 1),
            ("<html>fixture-private</html>", true, "api=invalid-json parse=format-mismatch lines=0", 0),
            ("[00:03]fixture-private", false, "api=not-applicable parse=timed lines=1", 1)
        ]
        for (body, json, expectedResult, count) in cases {
            let result = AudioPlaybackTrack.inspectAudioStationLyrics(Data(body.utf8), advertisedJSON: json)
            XCTAssertEqual(result.result, expectedResult)
            XCTAssertEqual(result.lines.count, count)
        }
        XCTAssertEqual(AudioStationPlaybackDiagnostics.lyricsContentType("fixture-private"), "other")
    }

    @MainActor
    func testAlbumCatalogDiagnosticReferenceDoesNotWidenConnectionTrust() throws {
        let endpoint = try XCTUnwrap(URL(string: "https://nas.invalid:5001"))
        let reference = DSMSession(baseURL: endpoint, sid: "fixture-sid", fileStationSID: nil, account: "fixture",
                                   allowsSelfSignedCertificates: true, deviceID: nil)
        let store = AudioStationStore(initialServer: endpoint)
        let catalog = store.makeSession(for: endpoint, dsmSession: nil)
        let catalogDelegate = try XCTUnwrap(catalog.delegate as? AudioStationSideRequestDelegate)
        XCTAssertFalse(catalogDelegate.trust.allowsSelfSignedCertificates)
        XCTAssertFalse(AudioStationPlaybackDiagnostics.permitsStoredCertificate(endpoint: endpoint, explicit: false, dsmSession: nil))
        XCTAssertTrue(AudioStationPlaybackDiagnostics.permitsStoredCertificate(endpoint: endpoint, explicit: false, dsmSession: reference))

        let artwork = store.makeSession(for: endpoint, dsmSession: reference)
        let artworkDelegate = try XCTUnwrap(artwork.delegate as? AudioStationSideRequestDelegate)
        XCTAssertTrue(artworkDelegate.trust.allowsSelfSignedCertificates)
        XCTAssertFalse(catalog === artwork)
        XCTAssertTrue(store.makeSession(for: endpoint, dsmSession: nil) === catalog,
            "An artwork request may not retire the independently trusted album catalog session")
        XCTAssertTrue(store.makeSession(for: endpoint, dsmSession: reference) === artwork)
        XCTAssertFalse(catalogDelegate.trust.allowsSelfSignedCertificates)
        XCTAssertNotEqual(catalogDelegate.sessionID, artworkDelegate.sessionID)
        let other = try XCTUnwrap(URL(string: "https://unrelated.invalid"))
        XCTAssertFalse(AudioStationPlaybackDiagnostics.permitsStoredCertificate(endpoint: other, explicit: false, dsmSession: reference))
        XCTAssertTrue(catalogDelegate.permitsRedirect(to: other))
        let side = AudioStationSideRequestDelegate(origin: endpoint, allowsSelfSignedCertificates: false, stage: "fixture")
        XCTAssertTrue(side.permitsRedirect(to: endpoint.appendingPathComponent("other")))
        XCTAssertFalse(side.permitsRedirect(to: other))
        let redirectedPort = try XCTUnwrap(URL(string: "https://nas.invalid:5002"))
        XCTAssertFalse(side.permitsRedirect(to: redirectedPort))
    }

    @MainActor
    func testStationArtworkDiagnosticsDistinguishBadImageAPIFailureAndNetworkFailure() async throws {
        let url = try XCTUnwrap(URL(string: "https://station.invalid/cover?_sid=fixture-private"))
        let asset = AudioStationArtworkRequest(kind: .song, identity: "fixture-identity", url: url)
        let png = UIGraphicsImageRenderer(size: CGSize(width: 9, height: 11)).pngData { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 9, height: 11))
        }
        let bad = makeSession { _ in (200, ["Content-Type": "image/png"], Data(png.prefix(36))) }
        defer { bad.invalidateAndCancel() }
        var events: [String] = []
        let corrupt = await AudioStationArtwork.load(asset, using: bad, maxPixelSize: 32, observe: { events.append($0) })
        XCTAssertNil(corrupt)
        XCTAssertTrue(events.contains { $0.contains("http=200 type=image/png") && $0.contains("decode=failed") })
        let denied = makeSession { _ in (200, ["Content-Type": "application/json"],
            Data(#"{"success":false,"error":{"code":119,"message":"fixture-private"}}"#.utf8)) }
        defer { denied.invalidateAndCancel() }
        let invalid = await AudioStationArtwork.load(asset, using: denied, maxPixelSize: 32, observe: { events.append($0) })
        XCTAssertNil(invalid)
        XCTAssertTrue(events.contains { $0.contains("http=200 type=application/json") && $0.contains("api=api-error-119 decode=not-attempted") })
        let missing = makeSession { _ in (404, ["Content-Type": "text/html"], Data("<html>fixture-private</html>".utf8)) }
        defer { missing.invalidateAndCancel() }
        let absent = await AudioStationArtwork.load(asset, using: missing, maxPixelSize: 480, observe: { events.append($0) })
        XCTAssertNil(absent)
        XCTAssertTrue(events.contains { $0.contains("http=404 type=text/html") && $0.contains("decode=not-attempted no-resource") })
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let jpeg = UIGraphicsImageRenderer(size: CGSize(width: 480, height: 480), format: format).jpegData(withCompressionQuality: 0.75) {
            UIColor.systemRed.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 480, height: 480))
        }
        let valid = makeSession { _ in (200, ["Content-Type": "image/jpeg"], jpeg) }
        defer { valid.invalidateAndCancel() }
        let decoded = await AudioStationArtwork.load(
            .init(kind: .album, identity: "fixture-album", url: url), using: valid, maxPixelSize: 480,
            observe: { events.append($0) })
        XCTAssertEqual(decoded?.decoded.width, 480)
        XCTAssertTrue(events.contains { $0.contains("http=200 type=image/jpeg") && $0.contains("decoded source=480x480") })
        let timedOut = makeSession { _ in throw URLError(.timedOut) }
        defer { timedOut.invalidateAndCancel() }
        let failed = await AudioStationArtwork.load(asset, using: timedOut, maxPixelSize: 32, observe: { events.append($0) })
        XCTAssertNil(failed)
        XCTAssertTrue(events.contains("transport url-code=-1001"))
        let unrequested = AudioStationArtworkRequest(kind: .album, identity: "fixture-identity", url: nil)
        _ = await AudioStationArtwork.load(unrequested, using: timedOut, maxPixelSize: 32, observe: { events.append($0) })
        XCTAssertEqual(events.last, "not-generated")
        XCTAssertTrue(events.allSatisfy { !$0.contains("fixture-private") && !$0.contains("_sid") && !$0.contains("station.invalid") })
    }

    @MainActor
    func testDiscoverySnapsNativeProjectionAndKeepsAccessibilityDirectionSeparateFromActivation() throws {
        let step: CGFloat = 137
        for delta: CGFloat in [-18, 18] {
            let offset = AudioDiscoverySnap.offset(start: step, current: step + delta, projected: step + delta * 6,
                                                  velocity: 0.048, stride: step, limit: 800)
            XCTAssertEqual(offset, step)
        }
        XCTAssertEqual(AudioDiscoverySnap.offset(start: 0, current: 160, projected: 281,
            velocity: 0.8, stride: step, limit: 800), 274)
        XCTAssertEqual(AudioDiscoverySnap.offset(start: 274, current: 138, projected: 90,
            velocity: -0.8, stride: step, limit: 800), 137)
        XCTAssertEqual(AudioDiscoverySnap.offset(start: 685, current: 775, projected: 900,
            velocity: 1.2, stride: step, limit: 800), 800)

        typealias Shelf = AudioStationDiscoveryShelf<EmptyView>
        let view = Shelf.ShelfCollectionView(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout())
        let cell = Shelf.AlbumCell()
        var steps: [Int] = []
        var opened = 0
        view.moveAlbum = { steps.append($0); return true }
        cell.openAlbum = { opened += 1 }
        cell.configureAccessibilityPresentation()
        XCTAssertTrue(cell.accessibilityTraits.contains(.button))
        XCTAssertFalse(cell.accessibilityTraits.contains(.selected))
        XCTAssertEqual(cell.layer.borderWidth, 0)
        XCTAssertTrue(view.accessibilityScroll(.left))
        XCTAssertTrue(view.accessibilityScroll(.right))
        XCTAssertEqual(opened, 0)
        XCTAssertTrue(cell.accessibilityActivate())
        XCTAssertEqual(opened, 1)
        XCTAssertEqual(steps, [1, -1])

        // Reverse-flick / touching while decelerating must fail tap immediately without opening.
        final class StubDeceleratingScrollView: UIScrollView {
            var stubDecelerating = false
            override var isDecelerating: Bool { stubDecelerating }
        }
        let decelView = StubDeceleratingScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
        decelView.stubDecelerating = true
        XCTAssertTrue(FeaturedAlbumTouchTapRecognizer.shouldRejectTouch(in: decelView))
        decelView.stubDecelerating = false
        XCTAssertFalse(FeaturedAlbumTouchTapRecognizer.shouldRejectTouch(in: decelView))
    }

    @MainActor
    func testFeaturedAlbumTapAndPageThresholdsAndNativeAccessibilityActions() throws {
        let start = CGPoint(x: 210, y: 307)
        XCTAssertTrue(FeaturedAlbumInteraction.isWithinTapTolerance(start: start, point: CGPoint(x: 202, y: 307)))
        for point in [CGPoint(x: 201, y: 307), CGPoint(x: 192, y: 307), CGPoint(x: 210, y: 325),
                      CGPoint(x: 204, y: 313)] {
            XCTAssertFalse(FeaturedAlbumInteraction.isWithinTapTolerance(start: start, point: point))
        }
        for distance: CGFloat in [-55, -35, -18, -16, 16, 18, 35, 55] {
            XCTAssertNil(FeaturedAlbumInteraction.pageDirection(translation: distance))
        }
        XCTAssertEqual(FeaturedAlbumInteraction.pageDirection(translation: -56), 1)
        XCTAssertEqual(FeaturedAlbumInteraction.pageDirection(translation: 56), -1)
        XCTAssertEqual(FeaturedAlbumInteraction.nextBatchItem(from: 1, count: 8), 4)
        XCTAssertEqual(FeaturedAlbumInteraction.nextBatchItem(from: 7, count: 8), 2)

        let surface = FeaturedAlbumGestureSurface.HitSurface()
        var opened = 0
        var pages: [Int] = []
        surface.configure(title: "隔离专辑", open: { opened += 1 }, page: { pages.append($0) })
        XCTAssertTrue(surface.accessibilityActivate())
        let actions = try XCTUnwrap(surface.accessibilityCustomActions)
        XCTAssertEqual(actions.map(\.name), [
            NSLocalizedString("audio.featured.previous", comment: ""),
            NSLocalizedString("audio.featured.next", comment: "")
        ])
        for action in actions { XCTAssertEqual(action.actionHandler?(action), true) }
        XCTAssertEqual(opened, 1)
        XCTAssertEqual(pages, [-1, 1])
        surface.configure(title: "隔离单张专辑", open: { opened += 1 }, page: nil)
        XCTAssertNil(surface.accessibilityCustomActions)
        XCTAssertTrue(surface.accessibilityActivate())
        XCTAssertEqual(opened, 2)
    }

    @MainActor
    func testAudioStationSongStartsFromZeroAndPodcastKeepsFreshBookmark() async throws {
        let name = "nastart.audio.resume.fixture." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let resume = LocalPlaybackResumeStore(defaults: defaults)
        let store = AudioStationStore(offlineClient: AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            let body = #"{"success":true,"data":{"songs":[{"id":"fixture-song","title":"合成普通歌曲","path":"/Music/item.wav","additional":{"song_audio":{"codec":"wav","duration":90}}},{"id":"fixture-podcast","title":"合成播客","path":"/Spoken/item.wav","additional":{"song_tag":{"genre":"Podcast"},"song_audio":{"codec":"wav","duration":90}}}]}}"#
            return (Data(body.utf8), try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)))
        }, resumeStore: resume)
        let songs = try await store.loadAlbumSongs(.init(name: "Fixture", albumArtist: "Fixture"))
        XCTAssertEqual(songs.count, 2)
        let wav = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: wav) }
        try OfflineAudioNowPlayingScene.audio().write(to: wav)
        let resource = MediaPlaybackResource(url: wav, fileExtensionOverride: "wav")
        func request(_ index: Int) throws -> MediaPlaybackRequest {
            try XCTUnwrap(store.playbackQueue(from: songs, selected: songs[index], playFromBeginning: false,
                                             dsmSession: nil)?.initial.request).playbackRequest(using: resource)
        }
        func waitForClock(_ session: AudioPlaybackSession, minimum: Double) async throws {
            for _ in 0..<100 {
                if session.isSeekable && session.elapsedSeconds >= minimum { return }
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            XCTFail("Isolated audio clock did not reach \(minimum) s")
            throw CocoaError(.fileReadUnknown)
        }
        func playAndSave(_ index: Int, at seconds: Double) async throws -> (key: String, entry: LocalPlaybackResumeStore.Entry) {
            let descriptor = try request(index)
            let key = try XCTUnwrap(descriptor.localResumeKey)
            XCTAssertNil(resume.entry(for: key))
            let session = AudioPlaybackSession(request: descriptor, resumeStore: resume)
            defer { session.stop() }
            session.play()
            try await waitForClock(session, minimum: 0.1)
            session.seek(to: seconds / 90)
            try await waitForClock(session, minimum: seconds - 1)
            session.stop()
            let newlyOpened = LocalPlaybackResumeStore(defaults: try XCTUnwrap(UserDefaults(suiteName: name)))
            let entry = try XCTUnwrap(newlyOpened.entry(for: key))
            XCTAssertEqual(entry.positionSeconds, seconds, accuracy: 2)
            return (key, entry)
        }
        func verifyRestored(_ index: Int, bookmark: Double) async throws {
            let descriptor = try request(index)
            XCTAssertEqual((descriptor.initialPosition ?? 0) * 90, bookmark, accuracy: 0.01)
            let session = AudioPlaybackSession(request: descriptor, resumeStore: resume)
            defer { session.stop() }
            session.play()
            try await waitForClock(session, minimum: bookmark - 2)
            XCTAssertEqual(session.elapsedSeconds, bookmark, accuracy: 3)
        }
        // Simulate upgrading from the version that allowed resuming ordinary songs.
        defaults.set(true, forKey: "audio.resume.songs")
        let fixture = try XCTUnwrap(store.session)
        let songKey = LocalPlaybackResumeStore.key(server: fixture.baseURL, account: fixture.username,
            path: "audiostation://fixture-song", byteLength: nil, modifiedAt: nil)
        resume.save(key: songKey, position: 25, duration: 90, audioTrackID: nil,
                    subtitleTrackID: nil, subtitlesDisabled: false)
        let songBook = try XCTUnwrap(resume.entry(for: songKey))
        XCTAssertNil(store.savedResumeSeconds(for: songs[0]))
        let fresh = try request(0)
        XCTAssertNil(fresh.localResumeKey)
        XCTAssertEqual(fresh.initialPosition, 0)
        let music = AudioPlaybackSession(request: fresh, resumeStore: resume)
        music.play()
        defer { music.stop() }
        try await waitForClock(music, minimum: 0.1)
        XCTAssertLessThan(music.elapsedSeconds, 3)
        music.stop()
        XCTAssertEqual(resume.entry(for: songKey), songBook)
        XCTAssertFalse(AudioStationPlaybackDiagnostics.confirmsBookmark(clock: 1.6, target: songBook.positionSeconds))

        let podcastBook = try await playAndSave(1, at: 32)
        XCTAssertNotEqual(podcastBook.key, songKey)
        XCTAssertEqual(store.savedResumeSeconds(for: songs[1]), podcastBook.entry.positionSeconds)
        try await verifyRestored(1, bookmark: podcastBook.entry.positionSeconds)
    }

    func testLRCWithOffsetMultipleTimestampsAndMetadata() {
        let lrc = "[ti:测试]\n[offset:-250]\n[00:03.750][00:01.5]第一段\n[01:02.00]第二段"
        let parsed = AudioLyricsParser.parse(Data(lrc.utf8))
        XCTAssertEqual(parsed.map(\.seconds), [1.25, 3.5, 61.75])
        XCTAssertEqual(parsed.map(\.text), ["第一段", "第一段", "第二段"])
    }

    func testPlainJellyfinAndEmptyLyrics() throws {
        XCTAssertEqual(AudioLyricsParser.parse("第一段\n[副歌]\n第二段"), [
            AudioLyricLine(id: 0, seconds: nil, text: "第一段"),
            AudioLyricLine(id: 1, seconds: nil, text: "[副歌]"),
            AudioLyricLine(id: 2, seconds: nil, text: "第二段")
        ])
        let json = Data(#"{"Lyrics":[{"Start":12500000,"Text":"同步"},{"Text":" "}]}"#.utf8)
        XCTAssertEqual(AudioLyricsParser.parse(json), [AudioLyricLine(id: 0, seconds: 1.25, text: "同步")])
        XCTAssertTrue(AudioLyricsParser.parse("[ar:歌手]\n[00:01.5]").isEmpty)
        let utf16 = try XCTUnwrap("[00:01.5]文本".data(using: .utf16))
        XCTAssertEqual(AudioLyricsParser.parse(utf16).first?.text, "文本")
        XCTAssertTrue(AudioLyricsParser.parse(Data(#"{"error":{}}"#.utf8)).isEmpty)
        XCTAssertTrue(AudioLyricsParser.parse(Data("<!DOCTYPE html>not lyrics".utf8)).isEmpty)
    }

    func testFilenameFallbackAndTagPrecedence() throws {
        let name = "01. 周杰伦 - 晴天 (Official Audio).MP3"
        let fallback = try XCTUnwrap(AudioLyricsQuery(filename: name, fileExtension: "mp3", title: nil,
                                                     artist: nil, album: nil, duration: 269.9))
        XCTAssertEqual(fallback.artist, "周杰伦")
        XCTAssertEqual(fallback.track, "晴天")
        XCTAssertEqual(fallback.duration, 270)

        let fromTags = try XCTUnwrap(AudioLyricsQuery(filename: name, fileExtension: "mp3", title: "标签歌名",
                                                     artist: "标签歌手", album: "标签专辑", duration: 275))
        XCTAssertEqual(fromTags.artist, "标签歌手")
        XCTAssertEqual(fromTags.track, "标签歌名")
        XCTAssertEqual(fromTags.album, "标签专辑")
        XCTAssertNil(AudioLyricsQuery(filename: "01 晴天.mp3", fileExtension: "mp3", title: nil,
                                      artist: nil, album: nil, duration: 270))
        let fromArtistTag = AudioLyricsQuery(filename: "01 晴天（Live）.mp3", fileExtension: "mp3", title: nil,
                                             artist: "周杰伦", album: nil, duration: 280)
        XCTAssertEqual(fromArtistTag?.track, "晴天（Live）")
        XCTAssertNil(AudioLyricsQuery(filename: name, fileExtension: "mp3", title: nil,
                                       artist: nil, album: nil, duration: 3_601))
    }

    func testID3USLTTextAndArtwork() throws {
        let data = id3([
            frame("TIT2", bytes([3], Data("原始歌名".utf8))),
            frame("TPE1", bytes([3], Data("原始歌手".utf8))),
            frame("TALB", bytes([3], Data("专辑".utf8))),
            frame("USLT", bytes([3], Data("engDescription\0一行\n二行".utf8))),
            frame("APIC", bytes([3], Data("image/png\0".utf8), [3, 0], pictureBytes))
        ])
        let tags = try XCTUnwrap(AudioTrackMetadata.fallbackTags(data, fileExtension: "mp3"))
        XCTAssertEqual(tags.title, "原始歌名")
        XCTAssertEqual(tags.artist, "原始歌手")
        XCTAssertEqual(tags.album, "专辑")
        XCTAssertEqual(tags.artwork, pictureBytes)
        XCTAssertEqual(tags.lyrics.map(\.text), ["一行", "二行"])
        XCTAssertTrue(tags.lyrics.allSatisfy { $0.seconds == nil })
    }

    func testID3SYLTMillisecondsPreferTimedLyricsAndGroupSyllables() throws {
        let sylt = bytes([3], Data("eng".utf8), [2, 1, 0], Data("\n第\0".utf8), integer(500),
                         Data("一行\0".utf8), integer(750), Data("\n第二行\0".utf8), integer(2_750))
        let data = id3([frame("USLT", bytes([3], Data("eng\0旧版\n第二行".utf8))), frame("SYLT", sylt)])
        let tags = try XCTUnwrap(AudioTrackMetadata.fallbackTags(data, fileExtension: "mp3"))
        XCTAssertEqual(tags.lyrics.map(\.text), ["第一行", "第二行"])
        XCTAssertEqual(tags.lyrics.map(\.seconds), [0.5, 2.75])
    }

    func testID3V24UTF16AndMPEGFrameTimestamps() throws {
        let text = try XCTUnwrap("同步".data(using: .utf16LittleEndian))
        let description = bytes([0xFF, 0xFE], try XCTUnwrap("说明".data(using: .utf16LittleEndian)), [0, 0])
        let sylt = bytes([1], Data("eng".utf8), [1, 1], description, text, [0, 0], integer(50))
        let data = id3([frame("SYLT", sylt, version: 4)], version: 4) + Data([0xFF, 0xFB, 0x90, 0])
        let tags = try XCTUnwrap(AudioTrackMetadata.fallbackTags(data, fileExtension: "mp3"))
        XCTAssertEqual(tags.lyrics.map(\.text), ["同步"])
        let timestamp = try XCTUnwrap(tags.lyrics.first?.seconds)
        XCTAssertEqual(timestamp, 50 * 1_152 / 44_100.0, accuracy: 0.0001)
    }

    func testFLACCommentsPictureAndDuration() async throws {
        let data = flacTags(["TiTlE=测试", "Artist=歌手", "ALBUM=专辑", "lyrics=[00:01.25]内嵌\n[00:03.25]歌词"])
        let tags = try XCTUnwrap(AudioTrackMetadata.fallbackTags(data, fileExtension: "flac"))
        XCTAssertEqual(tags.duration, 10)
        XCTAssertEqual(tags.lyrics.map(\.seconds), [1.25, 3.25])
        XCTAssertEqual(tags.artwork, pictureBytes)
        XCTAssertEqual(tags.title, "测试")
        XCTAssertEqual(tags.artist, "歌手")
        XCTAssertEqual(tags.album, "专辑")
    }

    func testTruncatedTagsKeepCompleteEarlierFrames() throws {
        let tags = id3([frame("USLT", bytes([3], Data("eng\0可用".utf8))),
                        frame("TIT2", bytes([3], Data("截断".utf8)))])
        let result = try XCTUnwrap(AudioTrackMetadata.fallbackTags(Data(tags.dropLast(2)), fileExtension: "mp3"))
        XCTAssertEqual(result.lyrics.first?.text, "可用")
        XCTAssertNil(result.title)
        XCTAssertNil(AudioTrackMetadata.fallbackTags(Data("fLaC".utf8), fileExtension: "mp3"))
    }

    func testExtensionlessFLACFetchesLargeCommentUsingRanges() async throws {
        let data = flacTags(["LYRICS=[00:02.00]真实", "TITLE=测试", "PADDING=" + String(repeating: "x", count: 90_000)])
        let session = rangeSession(data)
        defer { session.invalidateAndCancel() }
        let tags = await AudioTrackMetadata.read(url: URL(string: "https://nas.example/webapi/entry.cgi")!,
                                                fileExtension: "flac", session: session)
        XCTAssertEqual(tags.lyrics.first?.text, "真实")
        XCTAssertEqual(tags.title, "测试")
        XCTAssertEqual(tags.duration, 10)
        XCTAssertEqual(AudioLyricsURLProtocol.requests.count, 2)
    }

    func testMP4AtomAtTailOverExtensionlessHTTP() async throws {
        let type = atom(Array("ftyp".utf8), bytes(Data("M4A ".utf8), integer(0), Data("isom".utf8)))
        let matrix = [0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000].flatMap { integer($0) }
        let header = atom(Array("mvhd".utf8), bytes(integer(0), integer(0), integer(0),
             integer(1_000), integer(1_000), integer(0x10000), integer(0x100, count: 2),
             Data(repeating: 0, count: 10), matrix, Data(repeating: 0, count: 24), integer(1)))
        let tags = iTunesTag("lyr", "[00:00.25]容器内歌词") + iTunesTag("nam", "容器歌名")
            + iTunesTag("ART", "容器歌手") + iTunesTag("alb", "容器专辑")
        let handler = atom(Array("hdlr".utf8), bytes(integer(0), integer(0), Data("mdirappl".utf8), integer(0), integer(0), [0]))
        let userData = atom(Array("udta".utf8), atom(Array("meta".utf8),
            bytes(integer(0), handler, atom(Array("ilst".utf8), tags))))
        let data = type + atom(Array("mdat".utf8), Data(repeating: 0, count: 200_000))
            + atom(Array("moov".utf8), header + userData)
        let session = rangeSession(data)
        defer { session.invalidateAndCancel() }
        let result = await AudioTrackMetadata.read(url: URL(string: "https://nas.example/webapi/entry.cgi")!,
                                                  fileExtension: "m4a", session: session)
        XCTAssertEqual(result.lyrics.first?.text, "容器内歌词")
        XCTAssertEqual(result.lyrics.first?.seconds, 0.25)
        XCTAssertEqual(result.duration ?? 0, 1, accuracy: 0.1)
        XCTAssertEqual(result.title, "容器歌名")
        XCTAssertEqual(result.artist, "容器歌手")
        XCTAssertEqual(result.album, "容器专辑")
        let movieStart = type.count + 200_008
        let requests = AudioLyricsURLProtocol.requests.compactMap { $0.value(forHTTPHeaderField: "Range") }
        XCTAssertEqual(requests, [
            "bytes=0-15", "bytes=0-\(type.count - 1)", "bytes=\(type.count)-\(type.count + 15)",
            "bytes=\(movieStart)-\(movieStart + 15)", "bytes=\(movieStart)-\(data.count - 1)"
        ])
    }

    func testSimplifiesOnlyDisplayAndPreservesOriginalLyricsAndQueryKey() throws {
        let original = "[00:01.0]從出生那年就飄著\n[00:04.0]作詞：方文山"
        let online = OnlineAudioLyrics(text: original, isSynced: true)
        var presentation = AudioLyricsPresentation()
        presentation.setLines(online.lines, online: true)
        XCTAssertEqual(presentation.lines.map(\.text), ["从出生那年就飘着", "作词：方文山"])
        XCTAssertEqual(presentation.lines.map(\.seconds), [1, 4])
        XCTAssertEqual(online.text, original)
        XCTAssertEqual(online.lines.first?.text, "從出生那年就飄著")

        let raw = try XCTUnwrap(AudioLyricsQuery(filename: "算什麼男人.flac", fileExtension: "flac",
                                                title: "算什麼男人", artist: "周杰倫", album: "哎呦，不錯哦",
                                                duration: 288))
        XCTAssertEqual(["晴天", "葉惠美", raw.artist, raw.track, raw.album ?? ""].map(AudioDisplayText.simplified),
                       ["晴天", "叶惠美", "周杰伦", "算什么男人", "哎呦，不错哦"])
        XCTAssertEqual(raw.track, "算什麼男人")
        let simplified = try XCTUnwrap(AudioLyricsQuery(filename: "算什么男人.flac", fileExtension: "flac",
                                                       title: "算什么男人", artist: "周杰伦", album: "哎呦，不错哦",
                                                       duration: 288))
        XCTAssertNotEqual(raw.cacheKey, simplified.cacheKey)
        XCTAssertEqual(AudioDisplayText.simplified("测试歌手 · FLAC 44.1 kHz"), "测试歌手 · FLAC 44.1 kHz")
    }

    func testReadsFLACQualityAndCreditsWithoutChangingTags() throws {
        let data = flacTags(["TITLE=算什麼男人", "LYRICIST=周杰倫", "COMPOSER=周杰倫", "ARRANGER=黃雨勳"])
        let tags = try XCTUnwrap(AudioTrackMetadata.fallbackTags(data, fileExtension: "flac"))
        XCTAssertEqual(tags.sampleRate, 44_100)
        XCTAssertEqual(tags.title, "算什麼男人")
        XCTAssertEqual(tags.lyricist, "周杰倫")
        XCTAssertEqual(tags.composer, "周杰倫")
        XCTAssertEqual(tags.arranger, "黃雨勳")
        XCTAssertEqual(tags.arranger.map(AudioDisplayText.simplified), "黄雨勋")
    }

    func testOnlinePlaybackWaitsForDurationAndReusesCacheOnReopen() async throws {
        let (durations, input) = AsyncStream<Double>.makeStream()
        let session = makeSession { _ in
            (200, [:], self.track(270, artist: "Jay Chou (周杰伦)", synced: "[00:29.36]同步歌词"))
        }
        defer { session.invalidateAndCancel() }
        let client = LRCLIBClient(cache: AudioLyricsCache(file: nil), session: session)
        let playback = Task {
            await AudioLyricsPresentation().lookupIfNeeded {
                for await duration in durations where duration > 0 {
                    return AudioLyricsQuery(filename: "晴天.flac", fileExtension: "flac", title: "晴天",
                                            artist: "Jay Chou (周杰伦)", album: "Ye Hui Mei (葉惠美)",
                                            duration: duration)
                }
                return nil
            } fetch: { query in
                await client.lyrics(for: query)
            }
        }

        input.yield(0)
        XCTAssertTrue(AudioLyricsURLProtocol.requests.isEmpty)
        input.yield(269.5)
        input.yield(268.1)
        input.finish()
        let loaded = await playback.value
        let result = try XCTUnwrap(loaded)
        XCTAssertEqual(result.lines.first?.seconds, 29.36)
        XCTAssertEqual(AudioLyricsURLProtocol.requests.count, 1)
        let cached = await AudioLyricsPresentation().lookupIfNeeded {
            try? makeQuery(artist: "Jay Chou (周杰伦)", album: "Ye Hui Mei (葉惠美)")
        } fetch: { query in
            await client.lyrics(for: query)
        }
        XCTAssertEqual(cached?.lines, result.lines)
        XCTAssertEqual(AudioLyricsURLProtocol.requests.count, 1)
    }

    func testOnlineLyricsCompletionMakesLyricsAndAttributionReachable() {
        var presentation = AudioLyricsPresentation()
        XCTAssertFalse(presentation.canToggle)
        XCTAssertFalse(presentation.showsLyrics)
        presentation.setLines(AudioLyricsParser.parse("[00:29.36]同步歌词"), online: true)
        XCTAssertTrue(presentation.canToggle)
        XCTAssertTrue(presentation.showsLyrics)
        XCTAssertTrue(presentation.usesOnlineLyrics)
        presentation.toggle()
        XCTAssertFalse(presentation.showsLyrics)
        XCTAssertTrue(presentation.canToggle)
        presentation.toggle()
        XCTAssertTrue(presentation.showsLyrics)
        XCTAssertEqual(presentation.lines.first?.text, "同步歌词")
    }

    func testEmbeddedAndSidecarLyricsSkipOnlineLookup() async {
        for text in ["内嵌歌词", "旁路歌词", "Jellyfin 歌词"] {
            var presentation = AudioLyricsPresentation()
            presentation.setLines(AudioLyricsParser.parse("[00:01.00]\(text)"))
            let result = await presentation.lookupIfNeeded {
                XCTFail("Local lyrics should skip query creation")
                return nil
            } fetch: { _ in
                XCTFail("Local lyrics should skip LRCLIB")
                return nil
            }
            XCTAssertNil(result)
            XCTAssertTrue(presentation.showsLyrics)
            XCTAssertTrue(presentation.canToggle)
            XCTAssertFalse(presentation.usesOnlineLyrics)
            XCTAssertEqual(presentation.lines.first?.text, text)
        }
    }

    func testLRCLIBExactIsEncodedAndCachedWithoutRepeatRequest() async throws {
        let query = try makeQuery(artist: "歌手 A+B", album: "专辑 &")
        let session = makeSession { _ in
            (200, [:], self.track(270, artist: query.artist, synced: "[00:02.00]同步", plain: "纯文本"))
        }
        defer { session.invalidateAndCancel() }
        let client = LRCLIBClient(cache: AudioLyricsCache(file: nil), session: session)
        let first = await client.lyrics(for: query)
        let second = await client.lyrics(for: query)
        XCTAssertEqual(first?.lines.first?.seconds, 2)
        XCTAssertEqual(second?.text, first?.text)
        XCTAssertEqual(AudioLyricsURLProtocol.requests.count, 1)
        let request = try XCTUnwrap(AudioLyricsURLProtocol.requests.first)
        let url = try XCTUnwrap(request.url)
        XCTAssertEqual(url.host, "lrclib.net")
        XCTAssertEqual(url.path, "/api/get")
        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(queryItems.first(where: { $0.name == "artist_name" })?.value, "歌手 A+B")
        XCTAssertEqual(queryItems.first(where: { $0.name == "album_name" })?.value, "专辑 &")
        XCTAssertEqual(queryItems.first(where: { $0.name == "duration" })?.value, "270")
        XCTAssertTrue(url.absoluteString.contains("A%2BB"))
        XCTAssertTrue(request.value(forHTTPHeaderField: "User-Agent")?.hasPrefix("Nastart/") == true)
    }

    func testLRCLIBSearchSelectsClosestMatchingRecordingAndUsesPlainLyrics() async throws {
        let session = makeSession { request in
            if request.url?.path == "/api/get" { return (404, [:], Data()) }
            return (200, [:], Data("[".utf8) + [
                self.track(270, artist: "同名歌手", synced: "[00:03.00]无关"),
                self.track(272.7, synced: "[00:03.00]较远"),
                self.track(270.5, synced: "[ti:空数据]", plain: "[主歌]\n更近"),
                self.track(302, synced: "[00:03.00]超出范围")
            ].enumerated().reduce(into: Data()) { buffer, item in
                if item.offset > 0 { buffer.append(0x2C) }
                buffer.append(item.element)
            } + Data("]".utf8))
        }
        defer { session.invalidateAndCancel() }
        var events: [String] = []
        let result = await LRCLIBClient(cache: AudioLyricsCache(file: nil), session: session)
            .lyrics(for: try makeQuery(), observe: { events.append($0) })
        XCTAssertEqual(events, ["phase=exact requested", "phase=exact http=404",
                                "phase=search requested", "phase=search http=200", "phase=search api=match parse=plain"])
        XCTAssertEqual(result?.lines.map(\.text), ["[主歌]", "更近"])
        XCTAssertEqual(result?.isSynced, false)
        XCTAssertEqual(AudioLyricsURLProtocol.requests.compactMap { $0.url?.path }, ["/api/get", "/api/search"])
    }

    func testLRCLIBNoMatchRateLimitAndTimeoutAreSilent() async throws {
        let query = try makeQuery()
        let session = makeSession { request in
            request.url?.path == "/api/get" ? (404, [:], Data()) : (200, [:], Data("[]".utf8))
        }
        defer { session.invalidateAndCancel() }
        let empty = await LRCLIBClient(cache: AudioLyricsCache(file: nil), session: session).lyrics(for: query)
        XCTAssertNil(empty)
        let rateLimited = makeSession { _ in (429, ["Retry-After": "60"], Data()) }
        defer { rateLimited.invalidateAndCancel() }
        let limited = await LRCLIBClient(cache: AudioLyricsCache(file: nil), session: rateLimited).lyrics(for: query)
        XCTAssertNil(limited)
        XCTAssertEqual(AudioLyricsURLProtocol.requests.count, 1)
        let timeout = makeSession { _ in throw URLError(.timedOut) }
        defer { timeout.invalidateAndCancel() }
        let failure = await LRCLIBClient(cache: AudioLyricsCache(file: nil), session: timeout).lyrics(for: query)
        XCTAssertNil(failure)
        XCTAssertEqual(AudioLyricsURLProtocol.requests.count, 1)
    }

    func testCachePersistsExpiresAndSeparatesDurations() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("lyrics.json")
        let cache = AudioLyricsCache(file: file, lifetime: 10, capacity: 1)
        let query = try makeQuery()
        let alternate = try makeQuery(duration: 271)
        let time = Date()
        await cache.store(OnlineAudioLyrics(text: "歌词", isSynced: false), for: query, now: time)
        let reopened = AudioLyricsCache(file: file, lifetime: 10)
        let saved = await reopened.lyrics(for: query, now: time.addingTimeInterval(1))
        let wrongDuration = await reopened.lyrics(for: alternate, now: time.addingTimeInterval(1))
        let expired = await reopened.lyrics(for: query, now: time.addingTimeInterval(10))
        XCTAssertEqual(saved?.text, "歌词")
        XCTAssertNil(wrongDuration)
        XCTAssertNil(expired)
        await cache.store(OnlineAudioLyrics(text: "另一个版本", isSynced: false), for: alternate,
                          now: time.addingTimeInterval(1))
        let evicted = await cache.lyrics(for: query, now: time.addingTimeInterval(2))
        XCTAssertNil(evicted)
        try await cache.clear()
        let afterClear = await cache.lyrics(for: alternate, now: time.addingTimeInterval(2))
        XCTAssertNil(afterClear)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    private let pictureBytes = Data([0x89, 0x50, 0x4E, 0x47])

    private func bytes(_ elements: any Collection<UInt8>...) -> Data {
        elements.reduce(into: Data()) { $0.append(contentsOf: $1) }
    }

    private func integer(_ value: Int, count: Int = 4, bits: Int = 8, littleEndian: Bool = false) -> [UInt8] {
        (0..<count).map { offset in
            let shift = (littleEndian ? offset : count - offset - 1) * bits
            return UInt8((value >> shift) & ((1 << bits) - 1))
        }
    }

    private func frame(_ id: String, _ body: Data, version: UInt8 = 3) -> Data {
        bytes(Data(id.utf8), integer(body.count, bits: version == 4 ? 7 : 8), [0, 0], body)
    }

    private func id3(_ frames: [Data], version: UInt8 = 3) -> Data {
        let body = frames.reduce(into: Data()) { $0.append($1) }
        return bytes(Data("ID3".utf8), [version, 0, 0], integer(body.count, bits: 7), body)
    }

    private func flacTags(_ comments: [String]) -> Data {
        let streamInfo = bytes(Data(repeating: 0, count: 10), integer(44_100 << 44 | 441_000, count: 8),
                               Data(repeating: 0, count: 16))
        var vorbis = bytes(integer(0, littleEndian: true), integer(comments.count, littleEndian: true))
        for comment in comments {
            vorbis.append(bytes(integer(comment.utf8.count, littleEndian: true), Data(comment.utf8)))
        }
        let pic = bytes(integer(3), integer(9), Data("image/png".utf8), integer(0),
                        integer(1), integer(1), integer(24), integer(0), integer(pictureBytes.count), pictureBytes)
        return bytes(Data("fLaC".utf8), [0], integer(streamInfo.count, count: 3), streamInfo,
                     [4], integer(vorbis.count, count: 3), vorbis, [0x86], integer(pic.count, count: 3), pic)
    }

    private func iTunesTag(_ type: String, _ text: String) -> Data {
        atom([0xA9] + Array(type.utf8),
             atom(Array("data".utf8), bytes(integer(1), integer(0), Data(text.utf8))))
    }

    private func atom(_ type: [UInt8], _ body: Data) -> Data {
        bytes(integer(body.count + 8), type, body)
    }

    private func makeQuery(artist: String = "歌手", album: String? = nil, duration: Double = 270) throws -> AudioLyricsQuery {
        try XCTUnwrap(AudioLyricsQuery(filename: "ignored.mp3", fileExtension: "mp3", title: "晴天",
                                       artist: artist, album: album, duration: duration))
    }

    private func track(_ duration: Double, artist: String = "歌手", synced: String = "", plain: String = "") -> Data {
        try! JSONSerialization.data(withJSONObject: [
            "trackName": "晴天", "artistName": artist, "duration": duration,
            "syncedLyrics": synced, "plainLyrics": plain
        ])
    }

    private func makeSession(_ response: @escaping (URLRequest) throws -> (Int, [String: String], Data)) -> URLSession {
        AudioLyricsURLProtocol.configure(response)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [AudioLyricsURLProtocol.self]
        return URLSession(configuration: config)
    }

    func testFolderArtworkMatcherPrefersSidecarThenStandardCoverNames() {
        let items = [
            AudioFolderArtworkMatcher.Candidate(filename: "Cover", isDirectory: true),
            AudioFolderArtworkMatcher.Candidate(filename: "folder.png"),
            AudioFolderArtworkMatcher.Candidate(filename: "Cover.jpg"),
            AudioFolderArtworkMatcher.Candidate(filename: "七里香.webp"),
        ]
        XCTAssertEqual(
            AudioFolderArtworkMatcher.bestMatchIndex(
                in: items,
                forTrackFilename: "七里香.flac",
                filename: \.filename,
                isDirectory: \.isDirectory
            ),
            3
        )
        XCTAssertEqual(
            AudioFolderArtworkMatcher.bestMatchIndex(
                in: items,
                forTrackFilename: "借口.flac",
                filename: \.filename,
                isDirectory: \.isDirectory
            ),
            2
        )
    }

    func testArtworkPaletteExtractsDarkenedColorFromImageAndFallsBackWhenNil() {
        XCTAssertEqual(AudioArtworkPalette.extract(from: nil as Data?), .fallback)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24))
        let blueImage = renderer.image { ctx in
            UIColor(red: 0.15, green: 0.45, blue: 0.90, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 24, height: 24))
        }
        let palette = AudioArtworkPalette.extract(from: blueImage)
        XCTAssertNotEqual(palette, .fallback)
        XCTAssertGreaterThan(palette.primaryBlue, palette.primaryRed)
    }

    @MainActor
    func testAudioStationStoreFolderGuardsLoopDoubleTapStaleResponsesAndSameNameSubfolders() async throws {
        var requestedParentIDs: [String?] = []
        var dir2Continuation: CheckedContinuation<(Data, HTTPURLResponse), Error>?
        var suspendDir2 = false
        let store = AudioStationStore(offlineClient: AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let api = items.first(where: { $0.name == "api" })?.value
            if api == "SYNO.AudioStation.Folder" {
                let parentID = items.first(where: { $0.name == "id" })?.value
                requestedParentIDs.append(parentID)
                if parentID == "dir_2" && suspendDir2 {
                    suspendDir2 = false
                    return try await withCheckedThrowingContinuation { dir2Continuation = $0 }
                }
                let rows: [[String: Any]]
                switch parentID {
                case nil:
                    rows = [
                        ["id": "dir_1", "title": "music", "path": "/music", "is_dir": true],
                        ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                        ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                    ]
                case "dir_2":
                    rows = [
                        ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                        ["id": "dir_30", "title": "周杰伦合集", "path": "/video/media/music/周杰伦合集", "is_dir": true],
                        ["id": "dir_99", "title": "music", "path": "/video/media/music/music", "is_dir": true],
                    ]
                case "dir_30":
                    rows = [
                        ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                        ["id": "dir_30", "title": "周杰伦合集", "path": "/video/media/music/周杰伦合集", "is_dir": true],
                        ["id": "song_1", "title": "夜曲", "path": "/video/media/music/周杰伦合集/夜曲.flac", "is_dir": false],
                    ]
                default:
                    rows = []
                }
                let payload = try JSONSerialization.data(withJSONObject: ["success": true, "data": ["items": rows]])
                return (payload, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            let payload = try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]])
            return (payload, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        })

        // Keep default selectedTab == .albums (reproducing Audio Station -> 曲库 -> 文件夹 without tab switch).
        XCTAssertEqual(store.selectedTab, .albums)
        await store.loadOverview()
        XCTAssertEqual(store.folderEntries.map(\.id), ["dir_1", "dir_2"])

        // Rapid double-tap on dir_2 while suspended only triggers one request & never duplicates breadcrumbs.
        suspendDir2 = true
        let dir2 = try XCTUnwrap(store.folderEntries.last)
        let firstTap = Task { await store.openFolder(dir2) }
        for _ in 0..<50 where dir2Continuation == nil { await Task.yield() }
        let secondTap = Task { await store.openFolder(dir2) }
        await secondTap.value
        let continuation = try XCTUnwrap(dir2Continuation)
        let dir2Body = try JSONSerialization.data(withJSONObject: ["success": true, "data": ["items": [
            ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
            ["id": "dir_30", "title": "周杰伦合集", "path": "/video/media/music/周杰伦合集", "is_dir": true],
            ["id": "dir_99", "title": "music", "path": "/video/media/music/music", "is_dir": true],
        ]]])
        continuation.resume(returning: (dir2Body, HTTPURLResponse(url: URL(string: "http://127.0.0.1:1")!, statusCode: 200, httpVersion: nil, headerFields: nil)!))
        await firstTap.value
        XCTAssertEqual(requestedParentIDs.filter { $0 == "dir_2" }.count, 1)
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), ["dir_2"])
        XCTAssertEqual(store.folderEntries.map(\.id), ["dir_30", "dir_99"])

        // Open child dir_30: ancestor dir_2 & self dir_30 must be stripped.
        let dir30 = try XCTUnwrap(store.folderEntries.first)
        await store.openFolder(dir30)
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), ["dir_2", "dir_30"])
        XCTAssertEqual(store.folderEntries.map(\.id), ["song_1"])

        // Navigate back up to dir_2, then simulate out-of-order delayed response to dir_2 when going to root.
        await store.navigateFolderBreadcrumb(to: 0)
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), ["dir_2"])
        suspendDir2 = true
        dir2Continuation = nil
        let staleGoBack = Task { await store.navigateFolderBreadcrumb(to: 0) }
        for _ in 0..<50 where dir2Continuation == nil { await Task.yield() }
        await store.navigateFolderBreadcrumb(to: nil)
        dir2Continuation?.resume(returning: (dir2Body, HTTPURLResponse(url: URL(string: "http://127.0.0.1:1")!, statusCode: 200, httpVersion: nil, headerFields: nil)!))
        await staleGoBack.value
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), [])
        XCTAssertEqual(store.folderEntries.map(\.id), ["dir_1", "dir_2"])
    }

    @MainActor
    func testAudioStationStoreSongActionsPlaylistWriteErrorsAccountSwitchAndLocalFavorites() async throws {
        actor IsolatedPlaylistFixture {
            var playlists: [[String: Any]] = [
                ["id": "shared", "name": "__SYNO_AUDIO_SHARED_SONGS__", "library": "shared"],
                ["id": "readonly", "name": "只读歌单", "is_readonly": true, "library": "personal"],
                ["id": "smart", "name": "智能歌单", "type": "smart", "library": "personal"],
                ["id": "editable", "name": "可写歌单", "library": "personal"],
            ]
            var songs: [String: [[String: Any]]] = [
                "editable": [["id": "seed", "title": "已有曲目", "path": "/Music/seed.flac"]],
            ]
            var failNextUpdate = false
            var updateCalls = 0

            func setFailNextUpdate(_ value: Bool) { failNextUpdate = value }
            func incrementUpdates() -> Int { updateCalls += 1; return updateCalls }
            func append(_ songID: String, to playlistID: String) {
                var list = songs[playlistID] ?? []
                if !list.contains(where: { ($0["id"] as? String) == songID }) {
                    list.append(["id": songID, "title": "夜曲", "path": "/Music/nocturne.flac"])
                    songs[playlistID] = list
                }
            }
            func currentPlaylists() -> [[String: Any]] { playlists }
            func currentSongs(for id: String) -> [[String: Any]] { songs[id] ?? [] }
            func consumeFailNextUpdate() -> Bool {
                defer { failNextUpdate = false }
                return failNextUpdate
            }
        }

        let fixture = IsolatedPlaylistFixture()
        let suiteName = "nastart.test.store.favorites.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let favoritesStore = AudioStationLocalFavoritesStore(defaults: defaults)

        let client = AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            var params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let body = request.httpBody, let form = String(data: body, encoding: .utf8) {
                params.append(contentsOf: URLComponents(string: "http://127.0.0.1/?" + form)?.queryItems ?? [])
            }
            func param(_ name: String) -> String? { params.first(where: { $0.name == name })?.value }
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            switch param("api") {
            case "SYNO.AudioStation.Playlist":
                switch param("method") {
                case "getinfo":
                    let id = param("id") ?? ""
                    let rows = await fixture.currentSongs(for: id)
                    let data = try JSONSerialization.data(withJSONObject: [
                        "success": true,
                        "data": ["playlists": [["id": id, "additional": ["songs": rows]]]],
                    ])
                    return (data, response)
                case "updatesongs":
                    _ = await fixture.incrementUpdates()
                    if await fixture.consumeFailNextUpdate() {
                        return (Data(#"{"success":false,"error":{"code":105}}"#.utf8), response)
                    }
                    if let id = param("id"), let songID = param("songs") {
                        await fixture.append(songID, to: id)
                    }
                    return (Data(#"{"success":true,"data":{}}"#.utf8), response)
                default:
                    let data = try JSONSerialization.data(withJSONObject: [
                        "success": true,
                        "data": ["playlists": await fixture.currentPlaylists()],
                    ])
                    return (data, response)
                }
            default:
                return (Data(#"{"success":true,"data":{}}"#.utf8), response)
            }
        }

        let authA = AudioStationSession(
            baseURL: URL(string: "https://nas.example:5001/")!,
            sid: "sid-a",
            username: "userA",
            canEditPlaylists: true
        )
        let store = AudioStationStore(
            offlineClient: client,
            favoritesStore: favoritesStore,
            authorization: authA,
            offlinePlaybackURL: URL(string: "http://127.0.0.1:1/test.flac")!
        )
        await store.loadOverview()
        let song = AudioStationSong(id: "song-nocturne", title: "夜曲", path: "/Music/nocturne.flac", codec: "flac")

        // Editable list filters out shared, smart, and read-only playlists.
        let editable = await store.loadEditablePlaylists()
        XCTAssertEqual(editable.map(\.id), ["editable"])
        XCTAssertTrue(store.canEditPlaylists())

        // Read-only playlist must be rejected directly.
        let roPlaylist = AudioStationPlaylist(id: "readonly", name: "只读歌单", library: "personal", isReadOnly: true)
        let roResult = await store.addSong(song, to: roPlaylist)
        XCTAssertEqual(roResult, .readOnly)

        // Failure on write returns .failed without crashing or falsifying state.
        await fixture.setFailNextUpdate(true)
        let target = try XCTUnwrap(editable.first)
        let failResult = await store.addSong(song, to: target)
        if case .failed = failResult {
            // Expected server failure path.
        } else {
            XCTFail("Expected failed result, got \(failResult)")
        }
        XCTAssertFalse(store.cachedPlaylistSongs["editable"]?.contains(where: { $0.id == song.id }) ?? false)

        // Successful write refreshes playlist songs cache.
        let addResult = await store.addSong(song, to: target)
        XCTAssertEqual(addResult, .added(playlistName: "可写歌单", trackCount: 2))
        XCTAssertEqual(store.cachedPlaylistSongs["editable"]?.map(\.id), ["seed", "song-nocturne"])

        // Duplicate write returns .alreadyExists and does not double-add.
        let dupResult = await store.addSong(song, to: target)
        XCTAssertEqual(dupResult, .alreadyExists(playlistName: "可写歌单"))

        // Local favorite works truthfully & toggles cleanly; playback metadata exposes bridge.
        let bridge = store.makeTrackActionBridge(for: song)
        XCTAssertFalse(bridge.isFavorite())
        XCTAssertTrue(bridge.toggleFavorite())
        XCTAssertTrue(store.isFavorite(song))
        XCTAssertTrue(bridge.isFavorite())

        // Stale authorization bridge (after disconnect / account switch) rejects writes & stops returning liked state.
        store.disconnect()
        let switchedResult = await bridge.addToPlaylist(target)
        XCTAssertEqual(switchedResult, .accountChanged)
        XCTAssertFalse(bridge.canEditPlaylists())
        XCTAssertFalse(bridge.isFavorite())
    }

    @MainActor
    func testAudioPlaybackSessionSeekLyricAndRapidJumpPreservePlayAndPauseIntent() async throws {
        let wav = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: wav) }
        try OfflineAudioNowPlayingScene.audio().write(to: wav)

        let request = MediaPlaybackRequest(
            url: wav,
            title: "Intent.wav",
            source: .directURL,
            contentKind: .audio,
            fileExtensionOverride: "wav",
            totalDurationSeconds: 90
        )
        let session = AudioPlaybackSession(request: request)
        defer { session.stop() }
        session.play()

        for _ in 0..<100 where !session.isSeekable {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(session.isSeekable)
        XCTAssertFalse(session.isPausedIntent)

        // Playing state: lyric seek and +/- 15s keep playback running.
        XCTAssertTrue(session.seekToLyric(at: 20))
        XCTAssertFalse(session.isPausedIntent)
        session.jump(by: 15)
        session.jump(by: -15)
        XCTAssertFalse(session.isPausedIntent)

        // Switch to paused state and verify lyric seek, scrub seek, and consecutive +/- 15s keep pause intent.
        session.togglePlayback()
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertFalse(session.isPlaying)

        XCTAssertTrue(session.seekToLyric(at: 30))
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(session.elapsedSeconds, 30, accuracy: 0.5)

        session.jump(by: 15)
        session.jump(by: 15)
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(session.elapsedSeconds, 60, accuracy: 0.5)

        session.jump(by: -15)
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(session.elapsedSeconds, 45, accuracy: 0.5)

        session.seek(to: 0.5)
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertFalse(session.isPlaying)
    }

    func testAudioTextDisplayModesAndLowConfidenceOnlineLyricsGate() async throws {
        let original = "[00:01.0]為你彈奏蕭邦的夜曲"
        let parsed = AudioLyricsParser.parse(original)

        var presentation = AudioLyricsPresentation()
        presentation.setLines(parsed, online: false, displayMode: .original)
        XCTAssertEqual(presentation.lines.first?.text, "為你彈奏蕭邦的夜曲")
        XCTAssertEqual(presentation.rawLines.first?.text, "為你彈奏蕭邦的夜曲")

        presentation.applyDisplayMode(.simplified)
        XCTAssertEqual(presentation.lines.first?.text, "为你弹奏萧邦的夜曲")
        XCTAssertEqual(presentation.rawLines.first?.text, "為你彈奏蕭邦的夜曲")

        XCTAssertEqual(AudioDisplayText.preferred("葉惠美", mode: .system, preferredLanguages: ["zh-Hant-TW"]), "葉惠美")
        XCTAssertEqual(AudioDisplayText.preferred("葉惠美", mode: .system, preferredLanguages: ["zh-Hans-CN"]), "叶惠美")

        var plainPresentation = AudioLyricsPresentation()
        plainPresentation.setLines(AudioLyricsParser.plain("第一行纯文本\n第二行纯文本"), displayMode: .system)
        XCTAssertTrue(plainPresentation.isPlainTextOnly)
        XCTAssertFalse(plainPresentation.hasTimedLines)

        let query = try makeQuery(artist: "周杰伦", album: "十一月的肖邦")
        let mismatchedSession = makeSession { request in
            if request.url?.path == "/api/get" {
                return (404, [:], Data())
            }
            return (200, [:], Data("[".utf8) + self.track(270, artist: "Other Artist", synced: "[00:05.00]错误歌词") + Data("]".utf8))
        }
        defer { mismatchedSession.invalidateAndCancel() }
        let client = LRCLIBClient(cache: AudioLyricsCache(file: nil), session: mismatchedSession)
        let lookup = await client.lookup(for: query)
        switch lookup {
        case .lowConfidenceSkipped:
            presentation = AudioLyricsPresentation()
            presentation.markLowConfidenceOnlineMatchSkipped()
            XCTAssertTrue(presentation.lowConfidenceSkipped)
            XCTAssertTrue(presentation.lines.isEmpty)
        default:
            XCTFail("Expected .lowConfidenceSkipped for mismatched artist candidate")
        }
    }

    @MainActor
    func testNavidromeStoreStarredEditablePlaylistsAndAccountIsolation() async throws {
        let suite = "navidrome.store.actions." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let endpoint = URL(string: "https://nav.example.test:4533")!
        var playlistSongs = ["existing-song"]
        var failStar = false
        let store = NavidromeStore(
            title: "Navidrome",
            endpoint: endpoint,
            defaults: defaults,
            clientFactory: { url, _ in
                try SubsonicClient(endpoint: url, transport: { req, _ in
                    let path = req.url?.path ?? ""
                    let body: String
                    if path.hasSuffix("rest/star.view") {
                        if failStar {
                            return PublicMediaServiceResponse(statusCode: 500, data: Data())
                        }
                        body = #"{"subsonic-response":{"status":"ok"}}"#
                    } else if path.hasSuffix("rest/unstar.view") {
                        body = #"{"subsonic-response":{"status":"ok"}}"#
                    } else if path.hasSuffix("rest/getPlaylists.view") {
                        body = #"{"subsonic-response":{"status":"ok","playlists":{"playlist":[{"id":"own","name":"我喜欢的歌单","owner":"alice","songCount":1},{"id":"other","name":"他人只读歌单","owner":"bob","songCount":3}]}}}"#
                    } else if path.hasSuffix("rest/getPlaylist.view") {
                        let entries = playlistSongs.map { #"{"id":"\#($0)","title":"曲目 \#($0)"}"# }.joined(separator: ",")
                        body = #"{"subsonic-response":{"status":"ok","playlist":{"id":"own","name":"我喜欢的歌单","owner":"alice","songCount":\#(playlistSongs.count),"entry":[\#(entries)]}}}"#
                    } else if path.hasSuffix("rest/updatePlaylist.view") {
                        let songID = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "songIdToAdd" })?.value ?? ""
                        if !songID.isEmpty, !playlistSongs.contains(songID) {
                            playlistSongs.append(songID)
                        }
                        body = #"{"subsonic-response":{"status":"ok"}}"#
                    } else {
                        body = #"{"subsonic-response":{"status":"ok"}}"#
                    }
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(body.utf8))
                }, saltProvider: { "s1" })
            }
        )

        let session = SubsonicSession(endpoint: endpoint, username: "alice", password: "pw")
        store.installAuthenticatedSessionForTesting(session)

        let song = SubsonicSong(id: "nav-s-2", title: "夜曲", artist: "周杰伦", duration: 226)
        let actions = store.songActions(for: song)
        XCTAssertFalse(actions.isFavorite())

        // Server 500 failure leaves favorite unchanged and surfaces error.
        failStar = true
        let failedStar = await actions.toggleFavorite()
        XCTAssertFalse(failedStar.liked)
        XCTAssertNotNil(failedStar.error)

        // Successful star -> unstar round trip.
        failStar = false
        let starred = await actions.toggleFavorite()
        XCTAssertTrue(starred.liked)
        XCTAssertNil(starred.error)
        XCTAssertTrue(actions.isFavorite())

        // Editable playlists exclude foreign owner's read-only playlist.
        let editable = await actions.loadEditablePlaylists()
        XCTAssertEqual(editable.map(\.id), ["own"])
        let addFirst = await actions.addToPlaylist(editable[0])
        XCTAssertEqual(addFirst, .added(playlistName: "我喜欢的歌单", trackCount: 2))
        let addDuplicate = await actions.addToPlaylist(editable[0])
        XCTAssertEqual(addDuplicate, .alreadyExists(playlistName: "我喜欢的歌单"))

        // Read-only foreign playlist rejected cleanly.
        let roWrite = await store.addSong(song, to: SubsonicPlaylist(id: "other", name: "他人只读歌单", owner: "bob"))
        XCTAssertEqual(roWrite, .readOnly)

        // Signing out invalidates captured bridge authorization.
        store.signOut()
        XCTAssertFalse(actions.canEditPlaylists())
        let afterSignOut = await actions.addToPlaylist(editable[0])
        XCTAssertEqual(afterSignOut, .accountChanged)
    }

    private func rangeSession(_ data: Data) -> URLSession {
        makeSession { request in
            let field = try XCTUnwrap(request.value(forHTTPHeaderField: "Range"))
            let parts = field.dropFirst("bytes=".count).split(separator: "-").compactMap { Int($0) }
            guard parts.count == 2, parts[0] < data.count else { return (416, [:], Data()) }
            let start = parts[0], end = min(parts[1], data.count - 1)
            return (206, ["Content-Range": "bytes \(start)-\(end)/\(data.count)"],
                    data.subdata(in: start..<(end + 1)))
        }
    }
}

private final class AudioLyricsURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var handler: ((URLRequest) throws -> (Int, [String: String], Data))?
    private static var captured: [URLRequest] = []
    static var requests: [URLRequest] { lock.withLock { captured } }

    static func configure(_ callback: @escaping (URLRequest) throws -> (Int, [String: String], Data)) {
        lock.withLock {
            handler = callback
            captured = []
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let handler = Self.lock.withLock {
            Self.captured.append(request)
            return Self.handler
        }
        do {
            let (status, headers, data) = try XCTUnwrap(handler)(request)
            let response = try XCTUnwrap(HTTPURLResponse(url: try XCTUnwrap(request.url), statusCode: status,
                                                       httpVersion: "HTTP/1.1", headerFields: headers))
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

extension AudioLyricsTests {
    @MainActor
    func testAudioMultiFormatHTTPDecodeAndSeekLatencyBenchmarks() async throws {
        let fixtures: [(ext: String, contentType: String, data: Data)] = [
            ("wav", "audio/wav", AudioMultiFormatFixtures.wav6s()),
            ("mp3", "audio/mpeg", try OfflineAudioNowPlayingScene.silentMP3(frameCount: 240)),
            ("m4a", "audio/mp4", AudioMultiFormatFixtures.decoded(AudioMultiFormatFixtures.aacM4ABase64)),
            ("alac", "audio/mp4", AudioMultiFormatFixtures.decoded(AudioMultiFormatFixtures.alacM4ABase64)),
            ("flac", "audio/flac", AudioMultiFormatFixtures.decoded(AudioMultiFormatFixtures.flacBase64)),
            ("ogg", "audio/ogg", AudioMultiFormatFixtures.decoded(AudioMultiFormatFixtures.oggBase64)),
            ("opus", "audio/opus", AudioMultiFormatFixtures.decoded(AudioMultiFormatFixtures.opusBase64))
        ]

        for entry in fixtures {
            XCTAssertTrue(
                AudioFormatPolicy.extensions.contains(entry.ext),
                "Missing container recognition for \(entry.ext)"
            )
        }

        let server = try AudioMultiFormatHTTPFixtureServer(
            routes: Dictionary(
                uniqueKeysWithValues: fixtures.enumerated().map { idx, entry in
                    ("/track_\(idx).\(entry.ext)", (entry.contentType, entry.data))
                }
            )
        )
        try await server.start()
        defer { server.stop() }

        var failures: [String] = []
        var summary: [String] = []
        for (idx, entry) in fixtures.enumerated() {
            let extForURL = entry.ext == "alac" ? "m4a" : entry.ext
            let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)/track_\(idx).\(entry.ext)"))
            let request = MediaPlaybackRequest(
                url: url,
                title: "sample_\(entry.ext).\(extForURL)",
                source: .directURL,
                contentKind: .audio,
                fileExtensionOverride: entry.ext == "alac" ? "alac" : extForURL,
                totalDurationSeconds: 6.0,
                byteLength: Int64(entry.data.count),
                isPrivateNetworkRoute: true
            )
            let session = AudioPlaybackSession(request: request)
            defer { session.stop() }
            session.play()

            for _ in 0..<80 where !(session.isSeekable && session.elapsedSeconds > 0.05) {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            if let error = session.errorMessage {
                failures.append("\(entry.ext):error=\(error)")
                session.stop()
                continue
            }
            guard session.elapsedSeconds > 0.05, session.isSeekable else {
                failures.append("\(entry.ext):elapsed=\(session.elapsedSeconds) seekable=\(session.isSeekable)")
                session.stop()
                continue
            }

            guard session.seekToLyric(at: 3.2) else {
                failures.append("\(entry.ext):seekToLyric=false")
                session.stop()
                continue
            }
            XCTAssertEqual(session.elapsedSeconds, 3.2, accuracy: 0.2, "Immediate optimistic clock expected for \(entry.ext)")
            for _ in 0..<80 where session.lastSeekLatencyMs == nil {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            if let latencyMs = session.lastSeekLatencyMs {
                summary.append("\(entry.ext)=\(latencyMs)ms")
            } else {
                failures.append("\(entry.ext):seek-timeout")
            }
            session.stop()
        }
        XCTAssertTrue(failures.isEmpty, "Failed formats: \(failures.joined(separator: "; ")); Passed: \(summary.joined(separator: ", ")) (serverRequests=\(server.recordedRequests.joined(separator: " | ")))")
        XCTAssertEqual(summary.count, fixtures.count)
    }

    @MainActor
    func testAudioColdFormatsAndNonFaststartHTTPDecodeAndSeek() async throws {
        let fixtures: [(ext: String, contentType: String, data: Data)] = [
            ("aiff", "audio/aiff", AudioMultiFormatFixtures.aiff6s()),
            ("wma", "audio/x-ms-wma", AudioMultiFormatFixtures.decompressRawDeflate(AudioMultiFormatFixtures.wmaRawDeflateBase64)),
            ("dts", "audio/vnd.dts", AudioMultiFormatFixtures.decompressRawDeflate(AudioMultiFormatFixtures.dtsRawDeflateBase64)),
            ("m4a", "audio/mp4", AudioMultiFormatFixtures.decompressRawDeflate(AudioMultiFormatFixtures.nonFaststartM4ARawDeflateBase64)),
            ("dsf", "audio/dsf", AudioMultiFormatFixtures.dsf6s())
        ]

        let server = try AudioMultiFormatHTTPFixtureServer(
            routes: Dictionary(
                uniqueKeysWithValues: fixtures.enumerated().map { idx, entry in
                    ("/cold_\(idx).\(entry.ext)", (entry.contentType, entry.data))
                }
            )
        )
        try await server.start()
        defer { server.stop() }

        var failures: [String] = []
        var summary: [String] = []
        for (idx, entry) in fixtures.enumerated() {
            let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)/cold_\(idx).\(entry.ext)"))
            let request = MediaPlaybackRequest(
                url: url,
                title: "cold_\(entry.ext).\(entry.ext)",
                source: .directURL,
                contentKind: .audio,
                fileExtensionOverride: entry.ext,
                totalDurationSeconds: 6.0,
                byteLength: Int64(entry.data.count),
                isPrivateNetworkRoute: true
            )
            let session = AudioPlaybackSession(request: request)
            defer { session.stop() }
            session.play()

            for _ in 0..<80 where !(session.isSeekable && session.elapsedSeconds > 0.05) {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            if let error = session.errorMessage {
                failures.append("\(entry.ext):error=\(error)")
                session.stop()
                continue
            }
            guard session.elapsedSeconds > 0.05, session.isSeekable else {
                failures.append("\(entry.ext):elapsed=\(session.elapsedSeconds) seekable=\(session.isSeekable)")
                session.stop()
                continue
            }
            guard session.seekToLyric(at: 3.1) else {
                failures.append("\(entry.ext):seekToLyric=false")
                session.stop()
                continue
            }
            for _ in 0..<80 where session.lastSeekLatencyMs == nil {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            if let latencyMs = session.lastSeekLatencyMs {
                summary.append("\(entry.ext)=\(latencyMs)ms")
            } else {
                failures.append("\(entry.ext):seek-timeout")
            }
            session.stop()
        }
        XCTAssertTrue(failures.isEmpty, "Failed cold formats: \(failures.joined(separator: "; ")); Passed: \(summary.joined(separator: ", "))")
        XCTAssertEqual(summary.count, fixtures.count)
    }

    @MainActor
    func testLiveTranscodeStreamSeeksViaSubsonicTimeOffsetAndPreservesPauseIntent() async throws {
        let baseMP3 = try OfflineAudioNowPlayingScene.silentMP3(frameCount: 240)
        let server = try AudioMultiFormatHTTPFixtureServer(
            routes: [
                "/rest/stream.view": ("audio/mpeg", baseMP3)
            ],
            supportsRanges: false
        )
        try await server.start()
        defer { server.stop() }

        let baseURL = try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)/rest/stream.view?id=nav-9&format=mp3"))
        let request = MediaPlaybackRequest(
            url: baseURL,
            title: "夜曲 (Transcoded).mp3",
            source: .directURL,
            contentKind: .audio,
            fileExtensionOverride: "mp3",
            totalDurationSeconds: 180.0,
            isPrivateNetworkRoute: true,
            audioTranscodeSeekURL: { offset in
                URL(string: "http://127.0.0.1:\(server.port)/rest/stream.view?id=nav-9&format=mp3&timeOffset=\(offset)")
            }
        )
        let session = AudioPlaybackSession(request: request)
        defer { session.stop() }
        session.play()

        for _ in 0..<80 where session.elapsedSeconds <= 0.05 {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(session.isSeekable, "Live unseekable transcode stream with timeOffset provider must stay seekable")

        // Seek while playing: reloads stream with timeOffset=42 and advances from 42s.
        XCTAssertTrue(session.seekToLyric(at: 42.0))
        XCTAssertFalse(session.isPausedIntent)
        for _ in 0..<80 where !server.recordedRequests.contains(where: { $0.contains("timeOffset=42") }) {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(server.recordedRequests.contains(where: { $0.contains("timeOffset=42") }))
        XCTAssertGreaterThanOrEqual(session.elapsedSeconds, 41.5)

        // Pause, then seek to 95s: must request timeOffset=95 and remain paused.
        session.togglePlayback()
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertTrue(session.seekToLyric(at: 95.0))
        for _ in 0..<80 where !server.recordedRequests.contains(where: { $0.contains("timeOffset=95") }) {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertTrue(server.recordedRequests.contains(where: { $0.contains("timeOffset=95") }))
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertEqual(session.elapsedSeconds, 95.0, accuracy: 0.6)
    }

    @MainActor
    func testPauseDuringInitialBufferingKeepsDecoderPausedThenResumesCleanly() async throws {
        let baseMP3 = try OfflineAudioNowPlayingScene.silentMP3(frameCount: 240)
        let server = try AudioMultiFormatHTTPFixtureServer(
            routes: ["/gated.mp3": ("audio/mpeg", baseMP3)],
            holdsResponsesUntilReleased: true
        )
        try await server.start()
        defer { server.stop() }

        let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)/gated.mp3"))
        let request = MediaPlaybackRequest(
            url: url,
            title: "夜曲 (BufferingPause).mp3",
            source: .directURL,
            contentKind: .audio,
            fileExtensionOverride: "mp3",
            totalDurationSeconds: 6.0,
            isPrivateNetworkRoute: true
        )
        let session = AudioPlaybackSession(request: request)
        defer { session.stop() }
        session.play()

        // Wait until the engine enters initial buffering while HTTP body is gated.
        for _ in 0..<40 where server.pendingHoldCount == 0 {
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        XCTAssertGreaterThan(server.pendingHoldCount, 0)
        XCTAssertTrue(session.isBuffering)
        XCTAssertFalse(session.isPlaying)

        // Tap pause during buffering, then release HTTP audio body.
        session.togglePlayback()
        XCTAssertTrue(session.isPausedIntent)
        server.releaseHeldResponses()

        // Even after buffering bytes arrive, decoder must remain paused without sneaking audio/clock forward.
        try await Task.sleep(nanoseconds: 450_000_000)
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertFalse(session.isPlaying)
        XCTAssertLessThan(session.elapsedSeconds, 0.05)

        // Resume explicitly and confirm engine starts advancing normally.
        session.togglePlayback()
        XCTAssertFalse(session.isPausedIntent)
        for _ in 0..<80 where !(session.isPlaying && session.elapsedSeconds > 0.1) {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(session.isPlaying)
        XCTAssertGreaterThan(session.elapsedSeconds, 0.1)

        // Keep scrub/VLC settle telemetry strictly separated from speaker output.
        XCTAssertTrue(session.seekToLyric(at: 2.0))
        for _ in 0..<80 where session.lastSeekLatencyMs == nil {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        var settledEntry: DiagnosticLogEntry?
        for _ in 0..<40 {
            if let entry = DiagnosticLogStore.shared.entries.last(where: { $0.messageKey == "diagnostics.media.audio_seek_settled" }) {
                settledEntry = entry
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        let unwrappedSettled = try XCTUnwrap(settledEntry)
        XCTAssertTrue(unwrappedSettled.detail.contains("clockMetric=vlcClockSettleOnly"))
        XCTAssertTrue(unwrappedSettled.detail.contains("audioOutputLatencyMeasured=no"))
    }

    @MainActor
    func testAudioStationTranscodeUsesSameSongEmbeddedArtworkWithoutCrossSongOrCrossAuthFallback() async throws {
        // 1) Construct synthetic MP3 (no embedded art) vs FLAC-tagged MP3/embedded MP3 on direct passthrough,
        //    plus AudioStationStore under transcodeMP3 mode with 404 cover.cgi responses.
        let pngRed = playedArtworkPNG(.red)
        var directStreamBytes = id3([
            frame("APIC", bytes([3], Data("image/png\0".utf8), [3, 0], pngRed))
        ])
        directStreamBytes.append(try OfflineAudioNowPlayingScene.silentMP3(frameCount: 180))
        let transcodedMP3Bytes = try OfflineAudioNowPlayingScene.silentMP3(frameCount: 180)

        let server = try AudioMultiFormatHTTPFixtureServer(
            routes: [
                "/direct_song1.mp3": ("audio/mpeg", directStreamBytes),
                "/transcode_song1.mp3": ("audio/mpeg", transcodedMP3Bytes),
                "/transcode_song2.mp3": ("audio/mpeg", transcodedMP3Bytes)
            ]
        )
        try await server.start()
        defer { server.stop() }

        let base = try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)"))
        let store = AudioStationStore(
            offlineClient: try playedAlbumClient(tags: [playedAlbumTags(albumArtist: nil, year: nil)]),
            authorization: AudioStationSession(baseURL: base, sid: "sid-A", username: "userA")
        )
        store.passthrough = AudioStationPassthroughPreferences(deliveryMode: .transcodeMP3, transcodesOnCellular: false)

        let song1 = AudioStationSong(id: "song-1", title: "夜曲", path: "/Music/s1.flac", codec: "flac",
                                     artist: "周杰伦", album: "十一月的肖邦", durationSeconds: 180)
        let song2 = AudioStationSong(id: "song-2", title: "发如雪", path: "/Music/s2.flac", codec: "flac",
                                     artist: "周杰伦", album: "十一月的肖邦", durationSeconds: 180)

        // Test AudioPlaybackTrack using transcode URL (no APIC), 404 cover URLs, nil albumArtworkURL (missing albumArtist),
        // and same-song/same-auth embeddedTagFallback pointing to direct_song1.
        let transcodeReq = MediaPlaybackRequest(
            url: base.appendingPathComponent("transcode_song1.mp3"),
            title: "夜曲.mp3",
            source: .dsmFile,
            contentKind: .audio,
            fileExtensionOverride: "mp3",
            totalDurationSeconds: 180,
            audioArtworkURL: nil,
            audioStationMetadata: AudioStationPlaybackMetadata(
                title: song1.title,
                artist: song1.artist,
                album: song1.album,
                albumArtworkURL: nil,
                albumArtworkID: nil,
                sourceQuality: "FLAC",
                delivery: .transcodeMP3,
                embeddedTagFallback: (url: base.appendingPathComponent("direct_song1.mp3"), fileExtension: "mp3"),
                cachedSongArtwork: { [weak store] in
                    guard let auth = store?.session else { return nil }
                    return store?.playedSongArtwork(for: song1.id, authorization: auth)
                },
                onSongArtworkDecoded: nil
            ),
            sourceTrackID: song1.id
        )
        let queue = MediaPlaybackQueue(requests: [transcodeReq], startingIndex: 0)
        let folder = FolderPlaybackSession(queue: queue, initial: PreparedFolderPlayback(transcodeReq),
                                           prepare: { item, _ in PreparedFolderPlayback(item) })
        defer { folder.stop() }
        folder.start()
        let track = try XCTUnwrap(folder.audioTrack)
        for _ in 0..<80 where track.artwork == nil {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertNotNil(track.artwork, "Transcode mode must recover embedded artwork from the exact same song's direct tag block")

        // Different song without cover must NOT inherit song-1's artwork, and switching authorization rejects cache.
        let playbackBuilt = store.playbackQueue(from: [song1, song2], selected: song2, playFromBeginning: true, dsmSession: nil)
        let song2Meta = try XCTUnwrap(playbackBuilt?.initial.request.audioStationMetadata)
        XCTAssertNil(song2Meta.cachedSongArtwork?(), "Song 2 must never inherit Song 1's cached artwork")
        XCTAssertEqual(store.playedSongArtwork(for: song1.id, authorization: AudioStationSession(baseURL: base, sid: "sid-other", username: "userB")).map { _ in true }, nil)
    }

    func testServiceHealthTLSAttributionKeepsOtherChallengesDistinct() throws {
        let delegate = DSMCertificateTrustDelegate()
        var request = URLRequest(url: try XCTUnwrap(URL(string: "https://example.invalid:18444/")))
        request.httpMethod = "HEAD"
        XCTAssertEqual(delegate.diagnosticStage(for: request), "dsmClient")
        request.setValue("Nastart-ServiceHealth/1", forHTTPHeaderField: "User-Agent")
        XCTAssertEqual(delegate.diagnosticStage(for: request), "serviceHealth")
        XCTAssertEqual(DSMCertificateTrustDelegate(stage: "media").diagnosticStage(for: request), "media")
        request.httpMethod = "GET"
        XCTAssertEqual(delegate.diagnosticStage(for: request), "dsmClient")
        XCTAssertEqual(delegate.diagnosticStage(for: nil), "dsmClient")
    }

    @MainActor
    func testCertificatePinMismatchLogsRedactedRequestCorrelationWithoutBypass() async throws {
        let store = CertificatePinStore(servicePrefix: "tests.pin.corr.\(UUID().uuidString)")
        defer { store.clearAll() }

        let host = "pinned.example.test"
        let originalCert = Data("cert-v1".utf8)
        let rotatedCert = Data("cert-v2-mismatch".utf8)
        XCTAssertTrue(store.acceptPresentedCertificate(originalCert, host: host, port: 5443, systemTrusted: false))

        let reqID = String(UUID().uuidString.prefix(8))
        let target = URL(string: "https://\(host):5443/webapi/AudioStation/stream.cgi?id=s1&_sid=secret")!
        let rejected = store.acceptPresentedCertificate(
            rotatedCert,
            host: host,
            port: 5443,
            systemTrusted: true,
            context: TLSPinDiagnosticsContext(stage: "mediaProbe", requestID: reqID, targetURL: target)
        )
        XCTAssertFalse(rejected, "pin_mismatch must strictly reject even if systemTrusted == true")

        var mismatchEntry: DiagnosticLogEntry?
        for _ in 0..<40 {
            if let entry = DiagnosticLogStore.shared.entries.last(where: {
                $0.messageKey == "diagnostics.certificate.pin_mismatch" && $0.detail.contains("requestID=\(reqID)")
            }) {
                mismatchEntry = entry
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        let mismatch = try XCTUnwrap(mismatchEntry)
        XCTAssertTrue(mismatch.detail.contains("stage=mediaProbe"))
        XCTAssertTrue(mismatch.detail.contains("requestID=\(reqID)"))
        XCTAssertTrue(mismatch.detail.contains("systemTrusted=yes"))
        XCTAssertTrue(mismatch.detail.contains("storedPinPrefix="))
        XCTAssertTrue(mismatch.detail.contains("presentedPinPrefix="))
        XCTAssertFalse(mismatch.detail.contains("secret"))
        XCTAssertFalse(mismatch.detail.contains(host))

        // Verify another stream probe succeeds with its own independent requestID while mismatch remains isolated.
        let okServer = try AudioMultiFormatHTTPFixtureServer(routes: ["/ok.mp3": ("audio/mpeg", try OfflineAudioNowPlayingScene.silentMP3(frameCount: 60))])
        try await okServer.start()
        defer { okServer.stop() }
        let okURL = try XCTUnwrap(URL(string: "http://127.0.0.1:\(okServer.port)/ok.mp3"))
        let probeRequest = MediaPlaybackRequest(url: okURL, title: "ok.mp3", source: .directURL, contentKind: .audio, fileExtensionOverride: "mp3")
        let probeSummary = await MediaPlaybackProbe.probeAudio(probeRequest)
        XCTAssertEqual(probeSummary?.statusCode, 206)
        let probeReqID = String(probeRequest.id.uuidString.prefix(8))
        var okProbe: DiagnosticLogEntry?
        for _ in 0..<40 {
            if let entry = DiagnosticLogStore.shared.entries.last(where: {
                $0.messageKey == "diagnostics.media.probe_succeeded" && $0.detail.contains("requestID=\(probeReqID)")
            }) {
                okProbe = entry
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        let okProbeEntry = try XCTUnwrap(okProbe)
        XCTAssertTrue(okProbeEntry.detail.contains("requestID=\(probeReqID)"))
        XCTAssertTrue(okProbeEntry.detail.contains("tlsCallback=notObserved"))
        XCTAssertFalse(okProbeEntry.detail.contains("requestID=\(reqID)"))

        var notObservedDecision: DiagnosticLogEntry?
        for _ in 0..<40 {
            if let entry = DiagnosticLogStore.shared.entries.last(where: {
                $0.messageKey == "diagnostics.media.probe_tls_decision" && $0.detail.contains("requestID=\(probeReqID)")
            }) {
                notObservedDecision = entry
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        let notObservedEntry = try XCTUnwrap(notObservedDecision)
        XCTAssertTrue(notObservedEntry.detail.contains("decision=notObserved"))
        XCTAssertTrue(notObservedEntry.detail.contains("reason=plaintextHTTP"))
    }

    @MainActor
    func testDSMClientRequestIDCorrelationMultiPortPinMismatchAndProbeCallbackStates() async throws {
        let store = CertificatePinStore(servicePrefix: "tests.dsm.multiport.\(UUID().uuidString)")
        defer { store.clearAll() }

        let certAData = Data([
            0x30, 0x82, 0x01, 0x6f, 0x30, 0x82, 0x01, 0x14, 0xa0, 0x03, 0x02, 0x01, 0x02, 0x02, 0x14, 0x75,
            0xbe, 0xd0, 0x4c, 0xb5, 0x17, 0x04, 0xe7, 0x79, 0xaa, 0x87, 0xed, 0x03, 0xec, 0x60, 0xf3, 0x2b,
            0xbd, 0xe1, 0xf1, 0x30, 0x0a, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x04, 0x03, 0x02, 0x30,
            0x1d, 0x31, 0x1b, 0x30, 0x19, 0x06, 0x03, 0x55, 0x04, 0x03, 0x0c, 0x12, 0x63, 0x65, 0x72, 0x74,
            0x41, 0x2e, 0x65, 0x78, 0x61, 0x6d, 0x70, 0x6c, 0x65, 0x2e, 0x74, 0x65, 0x73, 0x74, 0x30, 0x1e,
            0x17, 0x0d, 0x32, 0x36, 0x31, 0x32, 0x30, 0x37, 0x30, 0x39, 0x34, 0x32, 0x35, 0x38, 0x5a, 0x17,
            0x0d, 0x33, 0x36, 0x31, 0x32, 0x30, 0x34, 0x30, 0x39, 0x34, 0x32, 0x35, 0x38, 0x5a, 0x30, 0x1d,
            0x31, 0x1b, 0x30, 0x19, 0x06, 0x03, 0x55, 0x04, 0x03, 0x0c, 0x12, 0x63, 0x65, 0x72, 0x74, 0x41,
            0x2e, 0x65, 0x78, 0x61, 0x6d, 0x70, 0x6c, 0x65, 0x2e, 0x74, 0x65, 0x73, 0x74, 0x30, 0x59, 0x30,
            0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce,
            0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00, 0x04, 0x04, 0xaf, 0x06, 0x3f, 0xd8, 0x4d, 0xee, 0xc3,
            0x8f, 0xb1, 0x03, 0x0f, 0x0c, 0x6a, 0x3b, 0xfb, 0x0d, 0xc9, 0x5f, 0x0f, 0x50, 0x1c, 0xc9, 0xa6,
            0xd5, 0x00, 0x7d, 0x7a, 0xce, 0x9c, 0x6e, 0x5f, 0xc8, 0x78, 0xce, 0x50, 0xae, 0x9a, 0x9b, 0x65,
            0xf4, 0xda, 0xb5, 0xa6, 0xf3, 0xe4, 0x16, 0xfc, 0xa9, 0xd9, 0x0a, 0x92, 0x65, 0x7e, 0xbe, 0x90,
            0x50, 0x48, 0x06, 0x73, 0x0a, 0x55, 0x65, 0xf4, 0xa3, 0x32, 0x30, 0x30, 0x30, 0x1d, 0x06, 0x03,
            0x55, 0x1d, 0x0e, 0x04, 0x16, 0x04, 0x14, 0xff, 0xd4, 0x55, 0x96, 0x64, 0xaa, 0x3f, 0x87, 0x1f,
            0x84, 0x0e, 0xee, 0x7f, 0x7e, 0x01, 0xba, 0x69, 0x33, 0x4a, 0x50, 0x30, 0x0f, 0x06, 0x03, 0x55,
            0x1d, 0x13, 0x01, 0x01, 0xff, 0x04, 0x05, 0x30, 0x03, 0x01, 0x01, 0xff, 0x30, 0x0a, 0x06, 0x08,
            0x2a, 0x86, 0x48, 0xce, 0x3d, 0x04, 0x03, 0x02, 0x03, 0x49, 0x00, 0x30, 0x46, 0x02, 0x21, 0x00,
            0xf2, 0x10, 0x38, 0x69, 0xb3, 0x6a, 0x40, 0x5f, 0xd7, 0x8c, 0xf1, 0xd5, 0xa5, 0xec, 0xd5, 0x2d,
            0x2d, 0x47, 0x6e, 0x20, 0x5e, 0x48, 0x6d, 0x68, 0x2b, 0x85, 0xa4, 0x14, 0x2b, 0x6c, 0xd5, 0xfb,
            0x02, 0x21, 0x00, 0xf3, 0x24, 0xb5, 0xed, 0xae, 0x9b, 0x77, 0xc7, 0x04, 0xb4, 0xbc, 0xa3, 0xa3,
            0x25, 0x5a, 0xb7, 0xb2, 0x50, 0x42, 0xa3, 0x8a, 0x2c, 0xc2, 0x7d, 0xdc, 0xd7, 0x0a, 0x43, 0x8a,
            0xb2, 0x75, 0xf2
        ])
        let certBData = Data([
            0x30, 0x82, 0x01, 0x6f, 0x30, 0x82, 0x01, 0x14, 0xa0, 0x03, 0x02, 0x01, 0x02, 0x02, 0x14, 0x3e,
            0x5e, 0xe4, 0xbc, 0xe9, 0x2d, 0x22, 0xce, 0x7a, 0x36, 0x1c, 0x2c, 0xbc, 0x51, 0xaf, 0x13, 0x02,
            0x1d, 0xab, 0x25, 0x30, 0x0a, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x04, 0x03, 0x02, 0x30,
            0x1d, 0x31, 0x1b, 0x30, 0x19, 0x06, 0x03, 0x55, 0x04, 0x03, 0x0c, 0x12, 0x63, 0x65, 0x72, 0x74,
            0x42, 0x2e, 0x65, 0x78, 0x61, 0x6d, 0x70, 0x6c, 0x65, 0x2e, 0x74, 0x65, 0x73, 0x74, 0x30, 0x1e,
            0x17, 0x0d, 0x32, 0x36, 0x31, 0x32, 0x30, 0x37, 0x30, 0x39, 0x34, 0x32, 0x35, 0x38, 0x5a, 0x17,
            0x0d, 0x33, 0x36, 0x31, 0x32, 0x30, 0x34, 0x30, 0x39, 0x34, 0x32, 0x35, 0x38, 0x5a, 0x30, 0x1d,
            0x31, 0x1b, 0x30, 0x19, 0x06, 0x03, 0x55, 0x04, 0x03, 0x0c, 0x12, 0x63, 0x65, 0x72, 0x74, 0x42,
            0x2e, 0x65, 0x78, 0x61, 0x6d, 0x70, 0x6c, 0x65, 0x2e, 0x74, 0x65, 0x73, 0x74, 0x30, 0x59, 0x30,
            0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce,
            0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00, 0x04, 0x50, 0x87, 0x36, 0x0c, 0xb9, 0x7e, 0xec, 0x7c,
            0x6a, 0x74, 0xff, 0x8b, 0xcc, 0x7d, 0x7f, 0xf8, 0x98, 0xee, 0x6a, 0x45, 0x9b, 0x36, 0x77, 0xcf,
            0x32, 0x13, 0x7c, 0x76, 0x89, 0x10, 0x07, 0xc1, 0x51, 0x0e, 0xa1, 0x5d, 0x2e, 0x0e, 0x84, 0xca,
            0x18, 0x70, 0x33, 0xd8, 0x0f, 0x73, 0x9a, 0x23, 0xd4, 0x31, 0x31, 0x98, 0xca, 0xa7, 0x0e, 0xe2,
            0x91, 0x06, 0x13, 0xab, 0x4a, 0x40, 0x7d, 0x78, 0xa3, 0x32, 0x30, 0x30, 0x30, 0x1d, 0x06, 0x03,
            0x55, 0x1d, 0x0e, 0x04, 0x16, 0x04, 0x14, 0x02, 0xa1, 0xc4, 0x68, 0x7d, 0x86, 0x28, 0x2c, 0x8b,
            0xe1, 0x04, 0xa2, 0xba, 0xb1, 0x0a, 0x4a, 0x78, 0xa6, 0x99, 0xc6, 0x30, 0x0f, 0x06, 0x03, 0x55,
            0x1d, 0x13, 0x01, 0x01, 0xff, 0x04, 0x05, 0x30, 0x03, 0x01, 0x01, 0xff, 0x30, 0x0a, 0x06, 0x08,
            0x2a, 0x86, 0x48, 0xce, 0x3d, 0x04, 0x03, 0x02, 0x03, 0x49, 0x00, 0x30, 0x46, 0x02, 0x21, 0x00,
            0xba, 0x3b, 0xc2, 0xfb, 0xed, 0x7b, 0xe7, 0x16, 0xe8, 0x04, 0xd9, 0x1c, 0xdd, 0x20, 0x8d, 0xda,
            0x01, 0x8d, 0xbc, 0xc7, 0x91, 0x16, 0x9e, 0x2e, 0x2d, 0xdf, 0x2f, 0xb7, 0xe8, 0x4b, 0xad, 0x73,
            0x02, 0x21, 0x00, 0x8f, 0x57, 0x95, 0x99, 0x3a, 0x43, 0x76, 0x91, 0x54, 0xe4, 0xbe, 0xb1, 0x6b,
            0x82, 0xbf, 0xcb, 0x2f, 0x8d, 0x7b, 0xfa, 0x3f, 0xa1, 0x1b, 0xa4, 0x87, 0x6d, 0x4c, 0xda, 0x36,
            0x6e, 0x11, 0x1a
        ])

        func makeChallenge(certData: Data, host: String, port: Int) throws -> URLAuthenticationChallenge {
            let cert = try XCTUnwrap(SecCertificateCreateWithData(nil, certData as CFData))
            var trust: SecTrust?
            let status = SecTrustCreateWithCertificates(cert, SecPolicyCreateSSL(true, host as CFString), &trust)
            XCTAssertEqual(status, errSecSuccess)
            let serverTrust = try XCTUnwrap(trust)
            final class ProtectionSpaceStub: URLProtectionSpace, @unchecked Sendable {
                private let stubTrust: SecTrust
                init(host: String, port: Int, serverTrust: SecTrust) {
                    self.stubTrust = serverTrust
                    super.init(
                        host: host,
                        port: port,
                        protocol: NSURLProtectionSpaceHTTPS,
                        realm: nil,
                        authenticationMethod: NSURLAuthenticationMethodServerTrust
                    )
                }
                required init?(coder: NSCoder) { fatalError() }
                override var serverTrust: SecTrust? { stubTrust }
            }
            final class ChallengeSenderStub: NSObject, URLAuthenticationChallengeSender {
                func use(_ credential: URLCredential, for challenge: URLAuthenticationChallenge) {}
                func continueWithoutCredential(for challenge: URLAuthenticationChallenge) {}
                func cancel(_ challenge: URLAuthenticationChallenge) {}
            }
            return URLAuthenticationChallenge(
                protectionSpace: ProtectionSpaceStub(host: host, port: port, serverTrust: serverTrust),
                proposedCredential: nil,
                previousFailureCount: 0,
                failureResponse: nil,
                error: nil,
                sender: ChallengeSenderStub()
            )
        }

        let host = "dualport.example.test"
        let dsmPort = 5001
        let streamPort = 5006
        let dsmDelegate = DSMCertificateTrustDelegate(
            trustedHost: host,
            stage: "dsmClient",
            fallbackRequestID: "CLNTFB01",
            pinStore: store
        )
        let dummySession = URLSession(configuration: .ephemeral)
        defer { dummySession.invalidateAndCancel() }

        // 1. Pin certA on dsmPort, then challenge dsmPort with certB using a DSM per-request taskDescription ID.
        let dsmEnrollURL = try XCTUnwrap(URL(string: "https://\(host):\(dsmPort)/webapi/entry.cgi?_sid=secret1"))
        let enrollTask = dummySession.dataTask(with: dsmEnrollURL)
        enrollTask.taskDescription = "DSMENR01"
        let enrollResult = await withCheckedContinuation { (cont: CheckedContinuation<(URLSession.AuthChallengeDisposition, Bool), Never>) in
            guard let challenge = try? makeChallenge(certData: certAData, host: host, port: dsmPort) else {
                XCTFail("Failed to build enrollment challenge")
                cont.resume(returning: (.cancelAuthenticationChallenge, false))
                return
            }
            dsmDelegate.urlSession(dummySession, task: enrollTask, didReceive: challenge) { disp, cred in
                cont.resume(returning: (disp, cred != nil))
            }
        }
        XCTAssertEqual(enrollResult.0, .useCredential)
        XCTAssertTrue(enrollResult.1)

        let dsmReqID = "DSMREQ99"
        let dsmMismatchTask = dummySession.dataTask(with: dsmEnrollURL)
        dsmMismatchTask.taskDescription = dsmReqID
        let mismatchResult = await withCheckedContinuation { (cont: CheckedContinuation<(URLSession.AuthChallengeDisposition, Bool), Never>) in
            guard let challenge = try? makeChallenge(certData: certBData, host: host, port: dsmPort) else {
                XCTFail("Failed to build mismatch challenge")
                cont.resume(returning: (.performDefaultHandling, false))
                return
            }
            dsmDelegate.urlSession(dummySession, task: dsmMismatchTask, didReceive: challenge) { disp, cred in
                cont.resume(returning: (disp, cred != nil))
            }
        }
        XCTAssertEqual(mismatchResult.0, .cancelAuthenticationChallenge)
        XCTAssertFalse(mismatchResult.1, "dsmClient must strictly cancel on pin_mismatch")

        // When taskDescription is absent, fallbackRequestID must prevent requestID=-.
        let noTaskDescTask = dummySession.dataTask(with: dsmEnrollURL)
        let fallbackResult = await withCheckedContinuation { (cont: CheckedContinuation<URLSession.AuthChallengeDisposition, Never>) in
            guard let challenge = try? makeChallenge(certData: certBData, host: host, port: dsmPort) else {
                XCTFail("Failed to build fallback challenge")
                cont.resume(returning: .performDefaultHandling)
                return
            }
            dsmDelegate.urlSession(dummySession, task: noTaskDescTask, didReceive: challenge) { disp, _ in
                cont.resume(returning: disp)
            }
        }
        XCTAssertEqual(fallbackResult, .cancelAuthenticationChallenge)

        // 2. Port isolation: streamPort (5006) on the same host has its own independent pin (certB) and probe states.
        let probeAllowReqID = "PRBOK001"
        let probeDelegateAllow = MediaProbeTrustDelegate(
            trustedHost: host,
            allowsSelfSignedCertificates: true,
            requestID: probeAllowReqID,
            stage: "mediaProbe",
            pinStore: store
        )
        let probeAllowResult = await withCheckedContinuation { (cont: CheckedContinuation<(URLSession.AuthChallengeDisposition, Bool), Never>) in
            guard let challenge = try? makeChallenge(certData: certBData, host: host, port: streamPort) else {
                XCTFail("Failed to build streamPort challenge")
                cont.resume(returning: (.cancelAuthenticationChallenge, false))
                return
            }
            probeDelegateAllow.urlSession(dummySession, didReceive: challenge) { disp, cred in
                cont.resume(returning: (disp, cred != nil))
            }
        }
        XCTAssertEqual(probeAllowResult.0, .useCredential)
        XCTAssertTrue(probeAllowResult.1)
        XCTAssertEqual(probeDelegateAllow.callbackState(), "executed:storedCertificate")
        XCTAssertEqual(store.trustedCertificateData(host: host, port: dsmPort), certAData)
        XCTAssertEqual(store.trustedCertificateData(host: host, port: streamPort), certBData)

        // Mismatch on streamPort must reject explicitly without falling back or relaxing verification.
        let probeRejectReqID = "PRBRJ002"
        let probeDelegateReject = MediaProbeTrustDelegate(
            trustedHost: host,
            allowsSelfSignedCertificates: true,
            requestID: probeRejectReqID,
            stage: "mediaProbe",
            pinStore: store
        )
        let probeRejectResult = await withCheckedContinuation { (cont: CheckedContinuation<(URLSession.AuthChallengeDisposition, Bool), Never>) in
            guard let challenge = try? makeChallenge(certData: certAData, host: host, port: streamPort) else {
                XCTFail("Failed to build streamPort mismatch challenge")
                cont.resume(returning: (.performDefaultHandling, true))
                return
            }
            probeDelegateReject.urlSession(dummySession, didReceive: challenge) { disp, cred in
                cont.resume(returning: (disp, cred != nil))
            }
        }
        XCTAssertEqual(probeRejectResult.0, .cancelAuthenticationChallenge)
        XCTAssertFalse(probeRejectResult.1)
        XCTAssertEqual(probeDelegateReject.callbackState(), "rejected")

        // 3. No challenge observed on HTTPS -> explicitly logs notObserved with noChallengeFromURLSession.
        let probeNoChallengeReqID = "PRBNC003"
        let streamURL = try XCTUnwrap(URL(string: "https://\(host):\(streamPort)/webapi/AudioStation/stream.cgi?_sid=secret2"))
        let probeDelegateNoChallenge = MediaProbeTrustDelegate(
            trustedHost: host,
            allowsSelfSignedCertificates: true,
            requestID: probeNoChallengeReqID,
            stage: "mediaProbe",
            pinStore: store
        )
        probeDelegateNoChallenge.recordUnobservedIfNeeded(scheme: "https", targetURL: streamURL)
        XCTAssertEqual(probeDelegateNoChallenge.callbackState(), "notObserved")

        // 4. Verify real DSMClient.data(for:on:requestID:) executes cleanly against local server.
        let localServer = try AudioMultiFormatHTTPFixtureServer(routes: ["/probe.mp3": ("audio/mpeg", try OfflineAudioNowPlayingScene.silentMP3(frameCount: 20))])
        try await localServer.start()
        defer { localServer.stop() }
        let localURL = try XCTUnwrap(URL(string: "http://127.0.0.1:\(localServer.port)/probe.mp3"))
        let (data, response) = try await DSMClient.data(for: URLRequest(url: localURL), on: dummySession, requestID: "DSMDATA1")
        XCTAssertFalse(data.isEmpty)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)

        var entriesSnapshot: [DiagnosticLogEntry] = []
        for _ in 0..<40 {
            entriesSnapshot = DiagnosticLogStore.shared.entries
            let hasDSM = entriesSnapshot.contains {
                $0.messageKey == "diagnostics.certificate.pin_mismatch" && $0.detail.contains("requestID=\(dsmReqID)")
            }
            let hasFallback = entriesSnapshot.contains {
                $0.messageKey == "diagnostics.certificate.pin_mismatch" && $0.detail.contains("requestID=CLNTFB01")
            }
            let hasAllow = entriesSnapshot.contains {
                $0.messageKey == "diagnostics.media.probe_tls_decision" && $0.detail.contains("requestID=\(probeAllowReqID)")
            }
            let hasReject = entriesSnapshot.contains {
                $0.messageKey == "diagnostics.media.probe_tls_decision" && $0.detail.contains("requestID=\(probeRejectReqID)")
            }
            let hasNoChallenge = entriesSnapshot.contains {
                $0.messageKey == "diagnostics.media.probe_tls_decision" && $0.detail.contains("requestID=\(probeNoChallengeReqID)")
            }
            if hasDSM && hasFallback && hasAllow && hasReject && hasNoChallenge {
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }

        let dsmMismatchEntry = try XCTUnwrap(entriesSnapshot.last {
            $0.messageKey == "diagnostics.certificate.pin_mismatch" && $0.detail.contains("requestID=\(dsmReqID)")
        })
        XCTAssertTrue(dsmMismatchEntry.detail.contains("stage=dsmClient"))
        XCTAssertFalse(dsmMismatchEntry.detail.contains("requestID=-"))
        XCTAssertFalse(dsmMismatchEntry.detail.contains("secret1"))
        XCTAssertFalse(dsmMismatchEntry.detail.contains(host))

        let fallbackMismatchEntry = try XCTUnwrap(entriesSnapshot.last {
            $0.messageKey == "diagnostics.certificate.pin_mismatch" && $0.detail.contains("requestID=CLNTFB01")
        })
        XCTAssertTrue(fallbackMismatchEntry.detail.contains("stage=dsmClient"))

        let allowEntry = try XCTUnwrap(entriesSnapshot.last {
            $0.messageKey == "diagnostics.media.probe_tls_decision" && $0.detail.contains("requestID=\(probeAllowReqID)")
        })
        XCTAssertTrue(allowEntry.detail.contains("decision=storedCertificate"))

        let rejectDecisionEntry = try XCTUnwrap(entriesSnapshot.last {
            $0.messageKey == "diagnostics.media.probe_tls_decision" && $0.detail.contains("requestID=\(probeRejectReqID)")
        })
        XCTAssertTrue(rejectDecisionEntry.detail.contains("decision=rejected"))

        let noChallengeEntry = try XCTUnwrap(entriesSnapshot.last {
            $0.messageKey == "diagnostics.media.probe_tls_decision" && $0.detail.contains("requestID=\(probeNoChallengeReqID)")
        })
        XCTAssertTrue(noChallengeEntry.detail.contains("decision=notObserved"))
        XCTAssertTrue(noChallengeEntry.detail.contains("reason=noChallengeFromURLSession"))
        XCTAssertFalse(noChallengeEntry.detail.contains("secret2"))
        XCTAssertFalse(noChallengeEntry.detail.contains(host))
    }

    @MainActor
    func testWiFiToCellularPrunesLANAndRebuildsAudioStationSessionWithoutMutatingEndpointsOrCertPolicy() async throws {
        let suite = "nastart.test.cellular.route.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let lanURL = URL(string: "http://192.168.10.20:5000")!
        let externalURL = URL(string: "https://nas.example.com:5443")!
        let device = NASDevice(
            id: UUID(), name: "HomeNAS", subtitle: "DSM", model: "DS918+", dsmVersion: "7.2",
            mode: .dsmOnly, cpu: 0.1, memory: 0.2, memoryUsedText: "1 GB", memoryTotalText: "8 GB",
            storageUsed: 0.2, storageUsedText: "2 TB", storageTotalText: "10 TB", storageFreeText: "8 TB",
            uptimeMinutes: 10, temperatureText: "35C", certificate: nil, sshStatus: .enabled
        )
        let connStore = NASConnectionStore(offlineFixture: device)
        let wifiSession = DSMSession(
            baseURL: lanURL,
            sid: "sid-dsm-1",
            fileStationSID: "fs-1",
            account: "tester",
            allowsSelfSignedCertificates: false,
            deviceID: "device-audio-1",
            endpoints: DSMConnectionEndpoints(primaryDomain: externalURL, lanAddress: lanURL, publicAddress: nil)
        )
        connStore.connect(device: device, session: wifiSession)

        // While on Wi-Fi, AudioStationEndpointResolver keeps LAN endpoint.
        XCTAssertEqual(
            AudioStationEndpointResolver.resolveTarget(
                preferredEndpoint: lanURL,
                dsmSession: wifiSession,
                networkKind: .wifi
            ),
            lanURL
        )

        // Leaving Wi-Fi prunes stale LAN and restores baseURL back to the saved external domain+port.
        let appStore = AppDataStore.isolatedTestingStore(
            provider: DisconnectedAppDataProvider(),
            defaults: defaults
        )
        appStore.activateDSMSession(session: wifiSession, useAgent: false)
        let pruned = appStore.pruneStaleLANAddressIfNeeded(using: connStore, isOnLocalWiFi: false)
        XCTAssertEqual(pruned?.baseURL, externalURL)
        XCTAssertEqual(pruned?.endpoints.primaryDomain, externalURL)
        XCTAssertNil(pruned?.endpoints.lanAddress)
        XCTAssertEqual(pruned?.actualRoute, .external)
        XCTAssertEqual(pruned?.allowsSelfSignedCertificates, false)
        XCTAssertEqual(pruned?.authenticationGeneration, wifiSession.authenticationGeneration)

        // Switching to cellular when Audio Station had only cached a private LAN initialServer
        // reselects the saved external DSM domain+port and keeps strict TLS checks intact.
        let reselected = AudioStationEndpointResolver.resolveTarget(
            preferredEndpoint: lanURL,
            activeSessionURL: lanURL,
            dsmSession: pruned,
            networkKind: .cellular
        )
        XCTAssertEqual(reselected, externalURL)
        XCTAssertFalse(
            AudioStationPlaybackDiagnostics.permitsStoredCertificate(
                endpoint: externalURL,
                explicit: false,
                dsmSession: pruned
            )
        )

        // Even if playbackQueue runs on a store whose session was still bound to LAN on Wi-Fi,
        // the resulting stream URL switches to externalURL with routePrivate=no and strict TLS.
        let audioStore = AudioStationStore(initialServer: lanURL, allowsSelfSignedCertificates: true)
        audioStore.seedTestingSession(AudioStationSession(baseURL: lanURL, sid: "sid-audio-1", username: "tester"))
        let song = AudioStationSong(id: "song-nocturne", title: "夜曲", path: "/Music/nocturne.flac", codec: "flac")
        let queue = audioStore.playbackQueue(
            from: [song],
            selected: song,
            playFromBeginning: true,
            dsmSession: pruned
        )
        let request = try XCTUnwrap(queue?.initial.request)
        XCTAssertEqual(audioStore.session?.baseURL, externalURL)
        XCTAssertEqual(request.url.host, "nas.example.com")
        XCTAssertEqual(request.url.port, 5443)
        XCTAssertEqual(request.isPrivateNetworkRoute, false)
        XCTAssertFalse(request.allowsSelfSignedCertificates)
    }

    func testAudioStreamSpecTelemetrySeparatesRequestedPolicyFromDecodedTrack() {
        let request = MediaPlaybackRequest(
            url: URL(string: "https://secret.example.com:5443/webapi/AudioStation/stream.cgi?id=song_1&_sid=topsecret")!,
            title: "夜曲.mp3",
            allowsSelfSignedCertificates: false,
            source: .dsmFile,
            contentKind: .audio,
            fileExtensionOverride: "mp3",
            isPrivateNetworkRoute: false,
            audioStationMetadata: AudioStationPlaybackMetadata(
                title: "夜曲",
                artist: "周杰伦",
                album: "十一月的萧邦",
                albumArtworkURL: nil,
                albumArtworkID: nil,
                sourceQuality: "FLAC 16-bit",
                delivery: .transcodeMP3
            )
        )

        let requested = AudioStreamSpecTelemetry.requestedDetails(
            for: request,
            networkKind: .cellular,
            cacheMs: 800
        )
        XCTAssertEqual(requested["requestedExtension"], "mp3")
        XCTAssertEqual(requested["requestedDelivery"], "transcodeMP3")
        XCTAssertEqual(requested["requestedPolicyBitrateKbps"], "320")
        XCTAssertEqual(requested["network"], "cellular")
        XCTAssertEqual(requested["routePrivate"], "no")
        XCTAssertEqual(requested["cacheMs"], "800")
        XCTAssertFalse((requested["target"] ?? "").contains("secret.example.com"))
        XCTAssertFalse((requested["target"] ?? "").contains("topsecret"))

        // Missing or zero decoder bitrate must never be fabricated from the 320k policy or .mp3 extension.
        let unmeasuredDecoded = AudioStreamSpecTelemetry.decodedDetails(
            from: AudioDecodedTrackSnapshot(codecFourCC: 0x6167706d, sampleRateHz: 44_100, channels: 2, bitrateBps: 0)
        )
        XCTAssertEqual(unmeasuredDecoded["decodedCodec"], "mpga")
        XCTAssertEqual(unmeasuredDecoded["decodedSampleRateHz"], "44100")
        XCTAssertEqual(unmeasuredDecoded["decodedChannels"], "2")
        XCTAssertEqual(unmeasuredDecoded["decodedBitrateBps"], "unknown")
        XCTAssertEqual(unmeasuredDecoded["bitrateSource"], "unavailableInDecoder")

        let measuredDecoded = AudioStreamSpecTelemetry.decodedDetails(
            from: AudioDecodedTrackSnapshot(codecFourCC: 0x6134706d, sampleRateHz: 48_000, channels: 2, bitrateBps: 256_000)
        )
        XCTAssertEqual(measuredDecoded["decodedCodec"], "mp4a")
        XCTAssertEqual(measuredDecoded["decodedBitrateBps"], "256000")
        XCTAssertEqual(measuredDecoded["bitrateSource"], "decoderTrack")
    }

    @MainActor
    func testPrivateSessionOnCellularRebuildsSessionAndDistinguishesRouteOutcomes() async throws {
        let lanURL = URL(string: "http://192.168.10.20:5000")!
        let externalURL = URL(string: "https://nas.example.com:5443")!
        let song = AudioStationSong(id: "song-nocturne", title: "夜曲", path: "/Music/nocturne.flac", codec: "flac")

        // 1. Distinguish kept vs reselected vs failed outcomes cleanly in resolver.
        let wifiSession = DSMSession(
            baseURL: lanURL,
            sid: "sid-dsm",
            fileStationSID: nil,
            account: "tester",
            allowsSelfSignedCertificates: false,
            deviceID: "dev-1",
            endpoints: DSMConnectionEndpoints(primaryDomain: externalURL, lanAddress: lanURL, publicAddress: nil)
        )
        let keptWiFi = AudioStationEndpointResolver.evaluate(
            preferredEndpoint: lanURL,
            activeSessionURL: lanURL,
            dsmSession: wifiSession,
            networkKind: .wifi
        )
        XCTAssertEqual(keptWiFi.status, .kept)
        XCTAssertEqual(keptWiFi.reason, .localWiFiKept)
        XCTAssertEqual(keptWiFi.targetURL, lanURL)

        let keptExternal = AudioStationEndpointResolver.evaluate(
            preferredEndpoint: externalURL,
            activeSessionURL: externalURL,
            dsmSession: wifiSession,
            networkKind: .cellular
        )
        XCTAssertEqual(keptExternal.status, .kept)
        XCTAssertEqual(keptExternal.reason, .alreadyExternal)
        XCTAssertEqual(keptExternal.targetURL, externalURL)

        let reselectedCellular = AudioStationEndpointResolver.evaluate(
            preferredEndpoint: lanURL,
            activeSessionURL: lanURL,
            dsmSession: wifiSession,
            networkKind: .cellular
        )
        XCTAssertEqual(reselectedCellular.status, .reselected)
        XCTAssertEqual(reselectedCellular.reason, .cellularExternalFallback)
        XCTAssertEqual(reselectedCellular.targetURL, externalURL)
        XCTAssertTrue(reselectedCellular.fromPrivate)
        XCTAssertFalse(reselectedCellular.toPrivate)

        let lanOnlySession = DSMSession(
            baseURL: lanURL,
            sid: "sid-lan-only",
            fileStationSID: nil,
            account: "tester",
            allowsSelfSignedCertificates: false,
            deviceID: "dev-2",
            endpoints: DSMConnectionEndpoints(primaryDomain: nil, lanAddress: lanURL, publicAddress: nil)
        )
        let failedCellular = AudioStationEndpointResolver.evaluate(
            preferredEndpoint: lanURL,
            activeSessionURL: lanURL,
            dsmSession: lanOnlySession,
            networkKind: .cellular
        )
        XCTAssertEqual(failedCellular.status, .failed)
        XCTAssertEqual(failedCellular.reason, .noExternalEndpointOnCellular)
        XCTAssertNil(failedCellular.targetURL)

        // 2. Full store rebuild from old private session -> cellular -> saved external domain:
        //    clears stale LAN, verifies against externalURL, preserves strict TLS, and builds routePrivate=no.
        let store = AudioStationStore(initialServer: lanURL, allowsSelfSignedCertificates: true)
        store.seedTestingSession(AudioStationSession(baseURL: lanURL, sid: "sid-old-lan", username: "tester"))
        var verifiedURLs: [URL] = []
        store.setTestingClientFactory { targetURL, _, _ in
            AudioStationClient { req in
                let url = try XCTUnwrap(req.url)
                let bodyText = req.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                let combined = url.absoluteString + "&" + bodyText
                if combined.contains("SYNO.API.Info") {
                    verifiedURLs.append(targetURL)
                    let catalog = #"{"success":true,"data":{"SYNO.AudioStation.Info":{"path":"AudioStation/info.cgi","minVersion":1,"maxVersion":6},"SYNO.AudioStation.Song":{"path":"AudioStation/song.cgi","minVersion":1,"maxVersion":3},"SYNO.AudioStation.Stream":{"path":"AudioStation/stream.cgi","minVersion":1,"maxVersion":2},"SYNO.AudioStation.Album":{"path":"AudioStation/album.cgi","minVersion":1,"maxVersion":3},"SYNO.AudioStation.Artist":{"path":"AudioStation/artist.cgi","minVersion":1,"maxVersion":4},"SYNO.AudioStation.Playlist":{"path":"AudioStation/playlist.cgi","minVersion":1,"maxVersion":3},"SYNO.AudioStation.Folder":{"path":"AudioStation/folder.cgi","minVersion":1,"maxVersion":3}}}"#
                    return (Data(catalog.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
                }
                if combined.contains("SYNO.AudioStation.Info") {
                    let payload = #"{"success":true,"data":{"version":1,"version_string":"7.0","is_manager":false,"privilege":{"playlist_edit":true},"support_virtual_library":true}}"#
                    return (Data(payload.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
                }
                let empty = #"{"success":true,"data":{"albums":[],"songs":[],"artists":[],"playlists":[],"items":[],"total":0,"offset":0}}"#
                return (Data(empty.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
        }
        await store.refreshEndpointIfNeeded(
            dsmSession: wifiSession,
            preferredEndpoint: lanURL,
            preferredAllowsSelfSigned: true,
            networkKind: .cellular
        )
        XCTAssertEqual(verifiedURLs.first, externalURL)
        XCTAssertEqual(store.session?.baseURL, externalURL)
        XCTAssertFalse(store.allowsSelfSignedCertificates)
        let built = store.playbackQueue(from: [song], selected: song, playFromBeginning: true, dsmSession: wifiSession)
        let streamRequest = try XCTUnwrap(built?.initial.request)
        XCTAssertEqual(streamRequest.url.host, "nas.example.com")
        XCTAssertEqual(streamRequest.url.port, 5443)
        XCTAssertEqual(streamRequest.isPrivateNetworkRoute, false)
        XCTAssertFalse(streamRequest.allowsSelfSignedCertificates)

        // 3. No external endpoint on cellular clears the stale private session instead of routing to dead LAN.
        let lanOnlyStore = AudioStationStore(initialServer: lanURL, allowsSelfSignedCertificates: true)
        lanOnlyStore.seedTestingSession(AudioStationSession(baseURL: lanURL, sid: "sid-old-lan", username: "tester"))
        await lanOnlyStore.refreshEndpointIfNeeded(
            dsmSession: lanOnlySession,
            preferredEndpoint: lanURL,
            preferredAllowsSelfSigned: true,
            networkKind: .cellular
        )
        XCTAssertNil(lanOnlyStore.session)
        XCTAssertNotNil(lanOnlyStore.errorMessage)
        XCTAssertNil(lanOnlyStore.playbackQueue(from: [song], selected: song, playFromBeginning: true, dsmSession: lanOnlySession))
    }

    @MainActor
    func testCellularRouteReselectionStrictlyBlocksUntrustedHTTPSCertificate() async throws {
        let lanURL = URL(string: "http://192.168.10.20:5000")!
        let externalURL = URL(string: "https://nas.example.com:5443")!
        let song = AudioStationSong(id: "song-nocturne", title: "夜曲", path: "/Music/nocturne.flac", codec: "flac")
        let dsmSession = DSMSession(
            baseURL: externalURL,
            sid: "sid-dsm-tls",
            fileStationSID: nil,
            account: "tester",
            allowsSelfSignedCertificates: false,
            deviceID: "dev-tls",
            endpoints: DSMConnectionEndpoints(primaryDomain: externalURL, lanAddress: lanURL, publicAddress: nil)
        )

        // Strict delegate must reject untrusted server trust when self-signed bypass is disabled.
        let delegate = AudioStationSideRequestDelegate(
            origin: externalURL,
            allowsSelfSignedCertificates: false,
            stage: "tls-strict-test",
            restrictRedirects: true
        )
        XCTAssertFalse(
            AudioStationPlaybackDiagnostics.permitsStoredCertificate(
                endpoint: externalURL,
                explicit: false,
                dsmSession: dsmSession
            )
        )
        XCTAssertEqual(delegate.stage, "tls-strict-test")

        // When reselection from private LAN to external HTTPS encounters an untrusted cert (-1202),
        // the stale private session must be cleared, cert policy stays strict, and playback stays blocked.
        let store = AudioStationStore(initialServer: lanURL, allowsSelfSignedCertificates: true)
        store.seedTestingSession(AudioStationSession(baseURL: lanURL, sid: "sid-lan", username: "tester"))
        store.setTestingClientFactory { targetURL, _, _ in
            AudioStationClient { _ in
                XCTAssertEqual(targetURL, externalURL)
                throw URLError(.serverCertificateUntrusted)
            }
        }
        await store.refreshEndpointIfNeeded(
            dsmSession: dsmSession,
            preferredEndpoint: lanURL,
            preferredAllowsSelfSigned: true,
            networkKind: .cellular
        )
        XCTAssertFalse(store.allowsSelfSignedCertificates)
        XCTAssertNil(store.session)
        XCTAssertNotNil(store.errorMessage)
        XCTAssertNil(store.playbackQueue(from: [song], selected: song, playFromBeginning: true, dsmSession: dsmSession))
    }

    func testAudioStageSwipePolicyRequiresClearHorizontalDragInsideStage() {
        let stage = CGSize(width: 342, height: 380)
        let center = CGPoint(x: 171, y: 190)

        // Screen/stage edge starts stay rejected to protect system edge gestures.
        XCTAssertFalse(AudioStageSwipePolicy.allowsStart(location: CGPoint(x: 4, y: 190), in: stage))
        XCTAssertFalse(AudioStageSwipePolicy.allowsStart(location: CGPoint(x: 336, y: 190), in: stage))
        XCTAssertFalse(AudioStageSwipePolicy.allowsStart(location: CGPoint(x: 171, y: 2), in: stage))
        XCTAssertTrue(AudioStageSwipePolicy.allowsStart(location: center, in: stage))

        // Vertical / diagonal lyric scrolling permanently rejects horizontal switch for the gesture.
        let vertical = AudioStageSwipePolicy.step(
            lock: .undecided,
            startLocation: center,
            translation: CGSize(width: 10, height: 48),
            stageSize: stage,
            showsLyrics: true
        )
        XCTAssertEqual(vertical.lock, .rejected)
        XCTAssertEqual(vertical.translationX, 0)
        let driftedAfterVertical = AudioStageSwipePolicy.step(
            lock: vertical.lock,
            startLocation: center,
            translation: CGSize(width: 130, height: 48),
            stageSize: stage,
            showsLyrics: true
        )
        XCTAssertEqual(driftedAfterVertical.lock, .rejected)
        XCTAssertFalse(AudioStageSwipePolicy.shouldCommit(
            lock: driftedAfterVertical.lock,
            translation: CGSize(width: 130, height: 48),
            predictedEndTranslation: CGSize(width: 220, height: 48),
            stageSize: stage,
            showsLyrics: true
        ))

        // Short horizontal drag locks horizontally but rebounds without switching pages.
        let shortCoverDrag = AudioStageSwipePolicy.step(
            lock: .undecided,
            startLocation: center,
            translation: CGSize(width: -36, height: 4),
            stageSize: stage,
            showsLyrics: false
        )
        XCTAssertEqual(shortCoverDrag.lock, .horizontal)
        XCTAssertFalse(AudioStageSwipePolicy.shouldCommit(
            lock: shortCoverDrag.lock,
            translation: CGSize(width: -36, height: 4),
            predictedEndTranslation: CGSize(width: -42, height: 4),
            stageSize: stage,
            showsLyrics: false
        ))

        // Opposite swipe directions do not switch pages.
        let wrongDirCover = AudioStageSwipePolicy.step(
            lock: .undecided,
            startLocation: center,
            translation: CGSize(width: 120, height: 0),
            stageSize: stage,
            showsLyrics: false
        )
        XCTAssertEqual(wrongDirCover.lock, .rejected)
        let wrongDirLyrics = AudioStageSwipePolicy.step(
            lock: .undecided,
            startLocation: center,
            translation: CGSize(width: -120, height: 0),
            stageSize: stage,
            showsLyrics: true
        )
        XCTAssertEqual(wrongDirLyrics.lock, .rejected)

        // Deliberate cover left swipe -> lyrics, and deliberate lyrics right swipe -> cover.
        let leftCommit = AudioStageSwipePolicy.step(
            lock: .undecided,
            startLocation: center,
            translation: CGSize(width: -108, height: 8),
            stageSize: stage,
            showsLyrics: false
        )
        XCTAssertEqual(leftCommit.lock, .horizontal)
        XCTAssertTrue(AudioStageSwipePolicy.shouldCommit(
            lock: leftCommit.lock,
            translation: CGSize(width: -108, height: 8),
            predictedEndTranslation: CGSize(width: -190, height: 8),
            stageSize: stage,
            showsLyrics: false
        ))

        let rightCommit = AudioStageSwipePolicy.step(
            lock: .undecided,
            startLocation: center,
            translation: CGSize(width: 108, height: -6),
            stageSize: stage,
            showsLyrics: true
        )
        XCTAssertEqual(rightCommit.lock, .horizontal)
        XCTAssertTrue(AudioStageSwipePolicy.shouldCommit(
            lock: rightCommit.lock,
            translation: CGSize(width: 108, height: -6),
            predictedEndTranslation: CGSize(width: 190, height: -6),
            stageSize: stage,
            showsLyrics: true
        ))
    }

    func testAudioHomeSearchRowAdaptiveLayoutPolicy() {
        // Normal Dynamic Type keeps compact inline roam beside search when width >= 340pt.
        XCTAssertTrue(AudioHomeSearchRow.showsInlineRoam(hasRoamAction: true, containerWidth: 358, dynamicTypeSize: .large))
        XCTAssertTrue(AudioHomeSearchRow.showsInlineRoam(hasRoamAction: true, containerWidth: 398, dynamicTypeSize: .xLarge))
        XCTAssertFalse(AudioHomeSearchRow.showsInlineRoam(hasRoamAction: false, containerWidth: 398, dynamicTypeSize: .large))

        // Narrow screens (< 340pt) drop inline roam so search takes full width.
        XCTAssertFalse(AudioHomeSearchRow.showsInlineRoam(hasRoamAction: true, containerWidth: 288, dynamicTypeSize: .large))

        // Accessibility Dynamic Type always gives search the full row, moving roam to Discovery / Menu.
        for size in [DynamicTypeSize.accessibility1, .accessibility2, .accessibility3, .accessibility5] {
            XCTAssertFalse(AudioHomeSearchRow.showsInlineRoam(hasRoamAction: true, containerWidth: 358, dynamicTypeSize: size))
            XCTAssertFalse(AudioHomeSearchRow.showsInlineRoam(hasRoamAction: true, containerWidth: 408, dynamicTypeSize: size))
            XCTAssertFalse(AudioHomeSearchRow.showsInlineRoam(hasRoamAction: true, containerWidth: 800, dynamicTypeSize: size))
        }
    }
}

private enum AudioMultiFormatFixtures {
    static func decoded(_ base64: String) -> Data {
        guard let data = Data(base64Encoded: base64) else {
            fatalError("Invalid embedded audio test fixture")
        }
        return data
    }

    static func decompressRawDeflate(_ base64: String) -> Data {
        let compressed = decoded(base64)
        do {
            return try (compressed as NSData).decompressed(using: .zlib) as Data
        } catch {
            fatalError("Failed to decompress embedded audio test fixture: \(error)")
        }
    }

    static func aiff6s() -> Data {
        func be<T: FixedWidthInteger>(_ value: T) -> Data {
            var big = value.bigEndian
            return withUnsafeBytes(of: &big) { Data($0) }
        }
        // 80-bit IEEE 754 extended float for 8000 Hz (0x400B FA00000000000000).
        let extended8000 = Data([0x40, 0x0B, 0xFA, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
        let sampleRate: UInt32 = 8_000
        let numSampleFrames: UInt32 = 6 * sampleRate
        let pcmBytes = Int(numSampleFrames) * 2
        let ssndSize = UInt32(8 + pcmBytes)
        let commChunkSize: UInt32 = 18
        let formSize = UInt32(4 + (8 + commChunkSize) + (8 + ssndSize))
        var data = Data("FORM".utf8)
        data.append(be(formSize))
        data.append(Data("AIFFCOMM".utf8))
        data.append(be(commChunkSize))
        data.append(be(Int16(1)))
        data.append(be(numSampleFrames))
        data.append(be(Int16(16)))
        data.append(extended8000)
        data.append(Data("SSND".utf8))
        data.append(be(ssndSize))
        data.append(be(UInt32(0)))
        data.append(be(UInt32(0)))
        data.append(Data(count: pcmBytes))
        return data
    }

    static func dsf6s() -> Data {
        func le<T: FixedWidthInteger>(_ value: T) -> Data {
            var little = value.littleEndian
            return withUnsafeBytes(of: &little) { Data($0) }
        }
        let sampleRate: UInt32 = 2_822_400
        let channels: UInt32 = 1
        let blockSize: UInt32 = 4_096
        let sampleCount: UInt64 = UInt64(sampleRate) * 6
        let bytesPerChannel = Int(sampleCount / 8)
        let paddedBytes = ((bytesPerChannel + Int(blockSize) - 1) / Int(blockSize)) * Int(blockSize)
        let dataChunkSize = UInt64(12 + paddedBytes)
        let totalSize = UInt64(28 + 52) + dataChunkSize
        var data = Data("DSD ".utf8)
        data.append(le(UInt64(28)))
        data.append(le(totalSize))
        data.append(le(UInt64(0)))
        data.append(Data("fmt ".utf8))
        data.append(le(UInt64(52)))
        data.append(le(UInt32(1))) // format_version
        data.append(le(UInt32(0))) // DSD raw
        data.append(le(UInt32(1))) // mono
        data.append(le(channels))
        data.append(le(sampleRate))
        data.append(le(UInt32(1))) // bits per sample
        data.append(le(sampleCount))
        data.append(le(blockSize))
        data.append(le(UInt32(0)))
        data.append(Data("data".utf8))
        data.append(le(dataChunkSize))
        data.append(Data(repeating: 0x69, count: paddedBytes))
        return data
    }

    static let wmaRawDeflateBase64 = [
        "7dprUFRlGAfw57DCIiBwQK4uuoAXFFtAi+wi7goImhiJQlwWWgWUQlCudt9wsnIVp5lmmm6Gl8zyU6SDWZPO1BcrBTE/NOM0",
        "DZg11TR9Kmuyes+e5T+O47e+/GdnnzPnnHffPbvv7znPh7PPzObPH+4dbB3Vj34j78umC+2/auKPcLVrYQevHN9b9t6oPnhV",
        "zsbYq1q2yu1jqDYw8BZd/vaDtzTr1BvRXcYXiTP8NYtxtsWY02HGpTHmftYtctJypslhrDNpruMIfFwfv3T8tDF/zZyP8M86",
        "j4yNWyfH9Vd/k6FzjccqmwNXa5IjNVIheVIqHbJZOqVZ2tRoi1RJi/SozXzV7b/aJmvFI33SKoWyVBxSoM7GMV9tIi9br4yM",
        "3LRyV2AN54G26xX1o/qxG+JtaijJrTz/2Zn9nlHdN6zu34kJ+1TiNrVH+k1GeDRNsqpFTkWL+CReogJe/9GnptTQuf7i7oyC",
        "Mf3wEZWVpfz3qaxct8xr/vuXojI1smlWWfarjOwq7xZ/vh41dkmvf9ypxtWyLHDPPVrhLdUerrl9Pafqp2kDItPdxca4y/KK",
        "5hdH+gKV9Il3xZi62LuOILQw2NbQ2Syw7aSzTYPtXTpbOGyX6WwRsE2bwWazwraEzhYJm4fONh22/XS2KNg+pbNFw/YLnS0G",
        "tvRYNtsM2FbT2WJh66ezxcF2lM4WD9vXdDYdNkscmy0BtgI6WyJsTXS2mbANstnk/4fZfwypH9Ddqv9IQq6f0NUhGbaf6Wwp",
        "sKXFs9lSYSuns6XB1kdnS4ftHTrbLNgu0dlssBmPQy5bBmz5dLbZsDXS2ebAto/OZoftYzpbJmw/0dmyYEtNYLNlw1ZGZ5sL",
        "Wy+dbR5sh+ls82Ebp7MtgE0S2Ww5sOUlBmv/4bKa/cdC5Oqmq8Mi2PbS2XJhO01nWwzbj3S2O2BLmclmc8BWSmfLg62HzpYP",
        "2yE6WwFsF+lsS2D7l862FDZHEpvtTtga6Gx3wbaHzlYI20d0trth+4HOtgy25GQ22z2wldDZ7oWtm852H2wH6Wz3wzaWHKz9",
        "x0SU+f+r5cj1H7o6FMG2OIXNtgK2ejqbE7aX6Gwu2E7R2VbCdo3OVgxbUiqbrQS2YjpbKWw76GyrYBuis5XBdoHOVg7bDTrb",
        "athy09hsa2Cro7M9ANuLdLa1sI3Q2Spg+57Otg62xHQ224OwraSzVcK2PT1Y+49dsWb/8RByfZuuDuthO09nq4LtbzrbBtgW",
        "zWKzbYStls5WDdsLdLYa2E7S2R6G7SqdrRa2BBubrQ42F52tHrZOOlsDbAfobG7YvqKzNcL2F52tCbaFGWy2R2CrobN5YNtN",
        "Z9sE2wk622bYJulszbDps4O1/5ibYPYfLcjVyZar1gpbB51tC2xv0tm2wvYlna0Ntj/pbI/CljOHzfYYbNV0tnbYnqezbYPt",
        "QzpbB2wTdLZO2OLtbLbtsBXR2XbAto3O1gXbG3S2bti+oLP1wHadztYL24JMNlsfbBvpbP2w7aKz7YRtODMo+w/dXRfxeZLI",
        "IW2P9jiS/Y6uEE/AFpfFZnsStuV0tqdga6ezPQ3b63S2Z2A7R2d7FrY/6Gxe2OZls9meg20DnW0AtoHs4HvQhCIUoQhFKEJx",
        "U/wH",
    ].joined()

    static let nonFaststartM4ARawDeflateBase64 = [
        "7RXLTsJAcFqKeiCGRI3GYFINHEyEABKOBm8e8GTkYLwsbAuVXdp0FxI9kXjxNzz6HyZe/AZvfgfObkEWMSbemXQyszPTeWxn",
        "OgCQ8+V9dFk7dwFsUDQQIUesAsCGH3seygucEvlhQ5OMOvXTUrVWqpTLqG9sArjrK1whgDPhYTjCpmB81KOwAK0jsJ13sEA9",
        "c7AWrX6eG/An2BjzWMakj/yt7OuYqSVvKq4hs/4fN+9RKZDmPCbk9xvarzN9N/XMaUCQcTn9rfYMXL/qQ7FHWTzTiHA4MC2v",
        "8EwvyIAyT9mkmjwY+MhkBV9wmqeJPEdjzzdKyAxj5iZ8KitkmyF/J6Sghs0Nj2pkqWwLstNUFdQ9QYUuazweF1DpIN1t7Gjl",
        "2Rjv9C2NkvTWU+sT1pCz8FPAnpD6mmaeH/X1YJaYQceQT3WK2i7qHozKlFyFcVa4QsRtITuh0TsniPuiG1F1iEPGkt8AWJOJ",
        "7rR2N4K5xug0aA+pJLr/PTnr/0NzGHGAYxJFzBzIYpBMfOFFhiqNA9yCZDY4uAt93IWVutqFXw==",
    ].joined()

    static let dtsRawDeflateBase64 = [
        "7dChakJRGMDxcxXWzGJb2AMsGhSsWsetYrppwbJ8bzT7BqurgmFvMLAviONmhd2mZegOKGLxAcTfn48vnMNXfvm+SP46zef3",
        "kLRDvcrLh6+kbMyXoxCrhVOt6u17uJtlWbZ+KUK9+/u5+dm+LharwThc9tgrwrWu/qXptP8UZ3LR8SVOGvs4d/Onh0NcOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPmzJkzZ86cOXPm",
        "zJkzZ86cOXPmzJkzZ8787s3/AQ==",
    ].joined()

    static func wav6s() -> Data {
        func bytes<T: FixedWidthInteger>(_ number: T) -> Data {
            var little = number.littleEndian
            return withUnsafeBytes(of: &little) { Data($0) }
        }
        let sampleRate: UInt32 = 16_000
        let count = 6 * sampleRate * 2
        var data = Data("RIFF".utf8)
        data.append(bytes(count + 36))
        data.append(Data("WAVEfmt ".utf8))
        data.append(bytes(UInt32(16)))
        data.append(bytes(UInt16(1)))
        data.append(bytes(UInt16(1)))
        data.append(bytes(sampleRate))
        data.append(bytes(sampleRate * 2))
        data.append(bytes(UInt16(2)))
        data.append(bytes(UInt16(16)))
        data.append(Data("data".utf8))
        data.append(bytes(count))
        data.append(Data(count: Int(count)))
        return data
    }

    static let aacM4ABase64 = [
        "AAAAHGZ0eXBNNEEgAAACAE00QSBpc29taXNvMgAABxhtb292AAAAbG12aGQAAAAAAAAAAAAAAAAAAKxEAAQKKAABAAABAAAA",
        "AAAAAAAAAAAAAQAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC",
        "AAAGQnRyYWsAAABcdGtoZAAAAAMAAAAAAAAAAAAAAAEAAAAAAAQKKAAAAAAAAAAAAAAAAQEAAAAAAQAAAAAAAAAAAAAAAAAA",
        "AAEAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAACRlZHRzAAAAHGVsc3QAAAAAAAAAAQAECigAAAhAAAEAAAAABbptZGlh",
        "AAAAIG1kaGQAAAAAAAAAAAAAAAAAAKxEAAQWaFXEAAAAAAAtaGRscgAAAAAAAAAAc291bgAAAAAAAAAAAAAAAFNvdW5kSGFu",
        "ZGxlcgAAAAVlbWluZgAAABBzbWhkAAAAAAAAAAAAAAAkZGluZgAAABxkcmVmAAAAAAAAAAEAAAAMdXJsIAAAAAEAAAUpc3Ri",
        "bAAAAGdzdHNkAAAAAAAAAAEAAABXbXA0YQAAAAAAAAABAAAAAAAAAAAAAQAQAAAAAKxEAAAAAAAzZXNkcwAAAAADgICAIgAB",
        "AASAgIAUQBUAAAAAAH0AAAB81wWAgIACEggGgICAAQIAAAAoc3R0cwAAAAAAAAADAAABBAAABAAAAAABAAACaAAAAAEAAAQA",
        "AAAAHHN0c2MAAAAAAAAAAQAAAAEAAAEGAAAAAQAABCxzdHN6AAAAAAAAAAAAAAEGAAAAGQAAAF0AAABdAAAAXQAAAF0AAABd",
        "AAAAXQAAAF0AAABcAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABd",
        "AAAAXAAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABc",
        "AAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABd",
        "AAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABcAAAAXQAAAF0AAABd",
        "AAAAXQAAAF0AAABdAAAAXQAAAF0AAABcAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABdAAAAXQAAAF0AAABd",
        "AAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABd",
        "AAAAXQAAAF0AAABcAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABd",
        "AAAAXQAAAFwAAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABc",
        "AAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABcAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABd",
        "AAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABd",
        "AAAAXQAAAF0AAABdAAAAXQAAAF0AAABcAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABdAAAAXQAAAF0AAABd",
        "AAAAXQAAAF0AAABdAAAAXQAAAFwAAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABd",
        "AAAAXQAAAF0AAABcAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAFwAAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABd",
        "AAAAXQAAAFwAAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABdAAAAXAAAAF0AAABdAAAAXQAAAF0AAABdAAAAXQAAAF0AAABc",
        "AAAAXQAAAF0AAABdAAAAXQAAABRzdGNvAAAAAAAAAAEAAAdEAAAAGnNncGQBAAAAcm9sbAAAAAIAAAAB//8AAAAcc2JncAAA",
        "AAByb2xsAAAAAQAAAQYAAAABAAAAYnVkdGEAAABabWV0YQAAAAAAAAAhaGRscgAAAAAAAAAAbWRpcmFwcGwAAAAAAAAAAAAA",
        "AAAtaWxzdAAAACWpdG9vAAAAHWRhdGEAAAABAAAAAExhdmY2My4xNi4xMDAAAAAIZnJlZQAAXtNtZGF0ANAgBvBQAAAAAAAA",
        "AAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0",
        "kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAg",
        "BvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A",
        "0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9IAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "DgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQ",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG",
        "9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAA4A0CAG9IAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQ",
        "IAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAO",
        "ANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAOANAgBvSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9IAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0",
        "kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQ",
        "IAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAO",
        "ANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9IAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0",
        "kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAg",
        "BvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A",
        "0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9IAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "DgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQ",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG",
        "9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAA4A0CAG9IAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQ",
        "IAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAO",
        "ANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAOANAgBvSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9IAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0",
        "kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQ",
        "IAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAO",
        "ANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9IAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0",
        "kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAg",
        "BvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A",
        "0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9IAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "DgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQ",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG",
        "9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4A0CAG9JAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAA4A0CAG9IAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQ",
        "IAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0kAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAADgDQIAb0kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADgDQIAb0gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAO",
        "ANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOANAgBvSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAO",
    ].joined()

    static let alacM4ABase64 = [
        "AAAAHGZ0eXBNNEEgAAACAE00QSBpc29taXNvMgAAAxNtb292AAAAbG12aGQAAAAAAAAAAAAAAAAAAD6AAAF3AAABAAABAAAA",
        "AAAAAAAAAAAAAQAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC",
        "AAACPXRyYWsAAABcdGtoZAAAAAMAAAAAAAAAAAAAAAEAAAAAAAF3AAAAAAAAAAAAAAAAAQEAAAAAAQAAAAAAAAAAAAAAAAAA",
        "AAEAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAACRlZHRzAAAAHGVsc3QAAAAAAAAAAQABdwAAAAAAAAEAAAAAAbVtZGlh",
        "AAAAIG1kaGQAAAAAAAAAAAAAAAAAAD6AAAF3AFXEAAAAAAAtaGRscgAAAAAAAAAAc291bgAAAAAAAAAAAAAAAFNvdW5kSGFu",
        "ZGxlcgAAAAFgbWluZgAAABBzbWhkAAAAAAAAAAAAAAAkZGluZgAAABxkcmVmAAAAAAAAAAEAAAAMdXJsIAAAAAEAAAEkc3Ri",
        "bAAAAFhzdHNkAAAAAAAAAAEAAABIYWxhYwAAAAAAAAABAAAAAAAAAAAAAQAQAAAAAD6AAAAAAAAkYWxhYwAAAAAAABAAABAo",
        "Cg4BAAAAACAEAAPoAAAAPoAAAAAgc3R0cwAAAAAAAAACAAAAFwAAEAAAAAABAAAHAAAAABxzdHNjAAAAAAAAAAEAAAABAAAA",
        "GAAAAAEAAAB0c3RzegAAAAAAAAAAAAAAGAAAABMAAAATAAAAEwAAABMAAAATAAAAEwAAABMAAAATAAAAEwAAABMAAAATAAAA",
        "EwAAABMAAAATAAAAEwAAABMAAAATAAAAEwAAABMAAAATAAAAEwAAABMAAAATAAAAFwAAABRzdGNvAAAAAAAAAAEAAAM/AAAA",
        "YnVkdGEAAABabWV0YQAAAAAAAAAhaGRscgAAAAAAAAAAbWRpcmFwcGwAAAAAAAAAAAAAAAAtaWxzdAAAACWpdG9vAAAAHWRh",
        "dGEAAAABAAAAAExhdmY2My4xNi4xMDAAAAAIZnJlZQAAAdRtZGF0AAAAAAAPCAEAAAAAAAAA/4f/8AAAAAAADwgBAAAAAAAA",
        "AP+H//AAAAAAAA8IAQAAAAAAAAD/h//wAAAAAAAPCAEAAAAAAAAA/4f/8AAAAAAADwgBAAAAAAAAAP+H//AAAAAAAA8IAQAA",
        "AAAAAAD/h//wAAAAAAAPCAEAAAAAAAAA/4f/8AAAAAAADwgBAAAAAAAAAP+H//AAAAAAAA8IAQAAAAAAAAD/h//wAAAAAAAP",
        "CAEAAAAAAAAA/4f/8AAAAAAADwgBAAAAAAAAAP+H//AAAAAAAA8IAQAAAAAAAAD/h//wAAAAAAAPCAEAAAAAAAAA/4f/8AAA",
        "AAAADwgBAAAAAAAAAP+H//AAAAAAAA8IAQAAAAAAAAD/h//wAAAAAAAPCAEAAAAAAAAA/4f/8AAAAAAADwgBAAAAAAAAAP+H",
        "//AAAAAAAA8IAQAAAAAAAAD/h//wAAAAAAAPCAEAAAAAAAAA/4f/8AAAAAAADwgBAAAAAAAAAP+H//AAAAAAAA8IAQAAAAAA",
        "AAD/h//wAAAAAAAPCAEAAAAAAAAA/4f/8AAAAAAADwgBAAAAAAAAAP+H//AAABAAAA4AAAAPCAEAAAAAAAAA/4N/8A==",
    ].joined()

    static let opusBase64 = [
        "T2dnUwACAAAAAAAAAAC32i5cAAAAADkxwvgBE09wdXNIZWFkAQE4AYA+AAAAAABPZ2dTAAAAAAAAAAAAALfaLlwBAAAAoqdQ",
        "sAE+T3B1c1RhZ3MNAAAATGF2ZjYzLjE2LjEwMAEAAAAdAAAAZW5jb2Rlcj1MYXZjNjMuMjQuMTAwIGxpYm9wdXNPZ2dTAACA",
        "uwAAAAAAALfaLlwCAAAA6ONTZjIHBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBggL",
        "5LmgvIQIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYI",
        "B8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYI",
        "B8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYI",
        "B8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYI",
        "B8azDsYIB8azDsZPZ2dTAAAAdwEAAAAAALfaLlwDAAAAw/TTjDIGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYG",
        "BgYGBgYGBgYGBgYGBgYGBggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggH",
        "xrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggH",
        "xrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggH",
        "xrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggH",
        "xrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxk9nZ1MAAIAyAgAAAAAAt9ouXAQAAADrNMA5MgYGBgYGBgYGBgYGBgYGBgYG",
        "BgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfG",
        "sw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfG",
        "sw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfG",
        "sw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfG",
        "sw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GT2dnUwAAAO4CAAAAAAC32i5cBQAAALQqQvYy",
        "BgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYIB8azDsYIB8azDsYIB8azDsYIB8az",
        "DsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8az",
        "DsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8az",
        "DsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8az",
        "DsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsYIB8azDsZPZ2dTAACAqQMA",
        "AAAAALfaLlwGAAAAjQ6MJDIGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBggHxrMO",
        "xggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMO",
        "xggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMO",
        "xggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMO",
        "xggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMOxggHxrMO",
        "xggHxrMOxk9nZ1MAAABlBAAAAAAAt9ouXAcAAACEBxacMgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYG",
        "BgYGBgYGBgYGBgYGCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7G",
        "CAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7G",
        "CAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7G",
        "CAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7G",
        "CAfGsw7GCAfGsw7GCAfGsw7GCAfGsw7GT2dnUwAEOGYEAAAAAAC32i5cCAAAALuWLUYBBggHxrMOxg==",
    ].joined()

    static let flacBase64 = [
        "ZkxhQwAAACIEAAQAAAALAAANA+gA8AABdwD+OE9mjaKCaUwpqE69M0gdBAAALg0AAABMYXZmNjMuMTYuMTAwAQAAABUAAABl",
        "bmNvZGVyPUxhdmY2My4xNi4xMDCBACAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAD/+KUIAKoAAABHd//4pQgBrQAAACsP//ilCAKkAAAAn4f/+KUIA6MAAADz///4pQgEtgAAAHaS//ilCAWxAAAA",
        "Gur/+KUIBrgAAACuYv/4pQgHvwAAAMIa//ilCAiSAAAAJL3/+KUICZUAAABIxf/4pQgKnAAAAPxN//ilCAubAAAAkDX/+KUI",
        "DI4AAAAVWP/4pQgNiQAAAHkg//ilCA6AAAAAzaj/+KUID4cAAACh0P/4pQgQ2gAAAIDj//ilCBHdAAAA7Jv/+KUIEtQAAABY",
        "E//4pQgT0wAAADRr//ilCBTGAAAAsQb/+KUIFcEAAADdfv/4pQgWyAAAAGn2//ilCBfPAAAABY7/+KUIGOIAAADjKf/4pQgZ",
        "5QAAAI9R//ilCBrsAAAAO9n/+KUIG+sAAABXof/4pQgc/gAAANLM//ilCB35AAAAvrT/+KUIHvAAAAAKPP/4pQgf9wAAAGZE",
        "//ilCCBKAAAASFr/+KUIIU0AAAAkIv/4pQgiRAAAAJCq//ilCCNDAAAA/NL/+KUIJFYAAAB5v//4pQglUQAAABXH//ilCCZY",
        "AAAAoU//+KUIJ18AAADNN//4pQgocgAAACuQ//ilCCl1AAAAR+j/+KUIKnwAAADzYP/4pQgrewAAAJ8Y//ilCCxuAAAAGnX/",
        "+KUILWkAAAB2Df/4pQguYAAAAMKF//ilCC9nAAAArv3/+KUIMDoAAACPzv/4pQgxPQAAAOO2//ilCDI0AAAAVz7/+KUIMzMA",
        "AAA7Rv/4pQg0JgAAAL4r//ilCDUhAAAA0lP/+KUINigAAABm2//4pQg3LwAAAAqj//ilCDgCAAAA7AT/+KUIOQUAAACAfP/4",
        "pQg6DAAAADT0//ilCDsLAAAAWIz/+KUIPB4AAADd4f/4pQg9GQAAALGZ//ilCD4QAAAABRH/+KUIPxcAAABpaf/4pQhAbQAA",
        "ADVV//ilCEFqAAAAWS3/+KUIQmMAAADtpf/4pQhDZAAAAIHd//ilCERxAAAABLD/+KUIRXYAAABoyP/4pQhGfwAAANxA//il",
        "CEd4AAAAsDj/+KUISFUAAABWn//4pQhJUgAAADrn//ilCEpbAAAAjm//+KUIS1wAAADiF//4pQhMSQAAAGd6//ilCE1OAAAA",
        "CwL/+KUITkcAAAC/iv/4pQhPQAAAANPy//ilCFAdAAAA8sH/+KUIURoAAACeuf/4pQhSEwAAACox//ilCFMUAAAARkn/+KUI",
        "VAEAAADDJP/4pQhVBgAAAK9c//ilCFYPAAAAG9T/+KUIVwgAAAB3rP/4pQhYJQAAAJEL//ilCFkiAAAA/XP/+KUIWisAAABJ",
        "+//4pQhbLAAAACWD//ilCFw5AAAAoO7/+HUIXQL/mwAAALFZ",
    ].joined()

    static let oggBase64 = [
        "T2dnUwACAAAAAAAAAACC7ALXAAAAAFmNV00BHgF2b3JiaXMAAAAAAkSsAAAAAAAAAAAAAAAAAAC7AU9nZ1MAAAAAAAAAAAAA",
        "guwC1wEAAADlKbuyDj3///////////////+7A3ZvcmJpcw0AAABMYXZmNjMuMTYuMTAwAQAAABwAAABlbmNvZGVyPUxhdmM2",
        "My4yNC4xMDAgdm9yYmlzAQV2b3JiaXMcQkNWAgAQAACEdJpZqgEizECGgdCQlQAAAgAAYIQiDDEgNGQlAAAQAAAghpKDaEJr",
        "zjfnOGiWg6ZSbE4HJ1JtnuSmYm7OOeecc7I5Z4xzzjmnKGcWg2ZCa845JzFoloJmQmvOOedJbB60pkprzjlnnHM6GGeEcc45",
        "p0lrHqRmY23OOWdBa5qj5lJszjknUm6e1OZSbc4555xzzjnnnHPOOad6cToH54Rzzjknam+u5SZ0cc4555NxujcnhHPOOeec",
        "c84555xzzjknCA1ZCQAAAQAQhGFjGHcKgvQ5GohRhJiGTHrQPTpMgsYgp5B6NDoaKaUOQkllnJTSCUJDVgIAgAAAEEJIIYUU",
        "UkghhRRSSCGFGGKIIYaccsopqKCSSiqqKKPMMssss8wyyyyzDjvrrMMOQwwxxNBKK7HUVFuNNdaae8655iCtldZaa62UUkop",
        "pZSC0JCVAAAIAACBkEEGGWQUUkghhRhiyimnnIIKKiA0ZCUAAAYAwCFnoIEGGmiggQYaaKBxxhmIIIIIIqikkkw6Cim12GrM",
        "Mddegw46955777n4HIRSSimllFJKKaWUUkopJQgNWQkAgAAAAAghhBBSSCGFFFKKMcYccw46CSUEQkNWAgBgAAAMMcQYZJBB",
        "SCGFGGKKKccccww6CCGUUlJooYVcaoglllZaiaWlmGqLsdZYc+0x1t5777333nvvvffee86B0JCVAEAEAACDDCKIIIKMMQYh",
        "BISGrAQAQAAAEGKIMcYghBBSiCGnnIJMMumko5ACoSErAQAnAACEEUckcQQSZ6CBCCqpIKPMQiyxtdZaa6211lprrbXWWmut",
        "tdZaa6211lprrbXWWmstEBqyEgCIAABgkEEGGUQQQQQZZIDQkJUAAAgAACOMQAQZpRRjjjnmGHTQQScdhRZaIDRkJQDgBABA",
        "IKGIMswwBBFVVFFGFVUUUkcppZRSSimllFJKKaWUUkoppZRSSimllFJKKaVUSimlBEJDVgIAZAAAkKKUUiktRYIipRikGEtG",
        "FXNQWoqocgxSzalSziDmJJaIMYSUk1Qy5hRCDELqHHVMKQYtlRhCxhik2HJLoXMOCA1ZIQCEZgA4HAeQLAuQLAsAAAAAAAAA",
        "JE0DNM8DLM0DAAAAAAAAAEnTAMvTAM3zAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAACQNA3QPA/QPA8AAAAAAAAANM8DPE8EPFEEAAAAAAAAAMvzAE30AE8UAQAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACQNA3QPA/QPA8AAAAAAAAA",
        "LM8DPFEENE8EAAAAAAAAAMvzAE8UAU/0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABAAACjgAAApY",
        "CIWGrAgA4gQAHJIESYIkQfMAkmVB06BpME2AZFnQNGgaTBMAAAAAAAAAAAAASdOgadA0iCJA0jRoGjQNoggAAAAAAAAAAACA",
        "pGnQNGgaRBEgaRo0DZoGUQQAAAAAAAAAAADAM02IIkQRpgnwTBOiCFGEaQIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAACRwA",
        "AAVMKAOFhqwIAOIEAByOYlkAAOA4jmUBAIDjOJYFAACWZYkiAABYliaKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACAAAJHAAABUwoA4WGrAQAogAAHIpiWcBxLAs4jmUBSbIsgGUB",
        "NA+gaQBRBAACAAANHAAABWzQlFgcoNCQlQBAFACAQXEsS9NEkSRpmuaJIknSNM8TRZrmeZ5nmvA8zzNNiKIomiZEURRNE6Zp",
        "mqoKTFNVBQAAGjgAAArYoCmxOEChISsBgJAAAIeiWJameZ7niaJpqiZJ0jTPE0VRNE3TVFWSpGmeJ4qiaJqmqaosS9M8TxRF",
        "0TRVVVWhaZ4niqJomqqquvA8zxNFUTRNVXVdeJ7niaIomqaqui5EURRN0zRVU1VdF4iiaZqmqqqq6wLRE0XTVFXXdV3geaJo",
        "mqrqqq4LRNM0VVVVXVeWAaZpmqrqurIMUFVVdV3XlWWAqqqq67quLANU1XVdV5ZlGYDruq4sy7IAAEAEBwBAASPoJKPKImw0",
        "4cIDUGjIigAgCgAAMIYpxZQyjEkIKYSGMQkhhZBJSam0lCoIqZRUSgUhlZJKySillFpKFYRUSiqlgpBKSaUUAACL4AAAi2Ah",
        "FBqyEgDIAwAgjFGKMcackwgpxZhzzkmElGLMOeekUow555xzUkrGHHPOOSmlc84555yUkjnnnHNOSumcc845J6WU0jnnnJNS",
        "Sgmhc9BJKaV0zjnnBACAGjgAAArYKLI5wUhQoSErAYBUAACD41iWpnmeKJqmJUma5nmeJ4qmqUmSpnme54miavI8zxNFUTRN",
        "VeV5nieKomiaqsp1RdE0TVNVVZcsi6Jpmqaqui5M0zRV1XVdF6Zpmqrquq4L21ZVVXVdWYZtq6qquq4sA9d1XVm2ZSDLriu7",
        "tiwAAF7BAQDUwIbVEU6KxgILDVkJAGQAABDGIKQQQkgZhJBCCCGlFEICAAAJHAAABUwoA4WGrAQAUgEAAGOstdZaa6010Flr",
        "rbXWWisgs9Zaa6211lprrbXWWmuttdRaa6211lprrbXWWmuttdZaa6211lprrbXWWmuttdZaa6211lprrbXWWmuttdZaa621",
        "1lpLKaWUUkoppZRSSimllFJKKaWUUgFAvxYOAP8QNqyOcFI0FlhoyEoAIBwAADBGKcYcg1BKKRVCjDknHZXWYqwQYsw5CSm1",
        "FlvxnHMQSkiltRiL55yDUEpKsdVYVAqhlJRSiy3WolLoqKSUUms1FmNMKqm11mKrsRhjUgottdZijMUIW1NqLbbaaizG2JpK",
        "Cy3GGGMxwhcZW4uptlqDMcLIFktLtdYajDFG99Ziqa3mYowPvrYUS4w1FwDg7uAAgKhg4wwrSWeFo8GFhqwEAEICAAiElGKM",
        "Mcacc845qRRjjjnnnIMQQiiVYowx55yDEEIIJWOMOecchBBCCKGUkjHnHIQQQgghpJQ65xyEEEIIIYRSSuecgxBCCCGEUErp",
        "IIQQQgghhBJKKSmFEEIIIYQQQioppRBCCKGUEEpIJaUUQgghhFBKCSmllEIIoZQQQighpZRSSiGEEEIppaSUUkqphFJCCaGE",
        "VEpKKYUSQgillJJSSimVUkIooYRSSkkppZRSCCGEUkoBAIAIDgCAAkbQSUaVRdhowoUHIAAAAAQAIAiRGSJRsAAMDlQAQsIU",
        "AFBYYJADAA0OD2kXF9BlgAu6uOtACEEIQhCLAyggAQcn3PDEG55wgxN0ikoNCAAAAAAAGQB8AAAkD0BERDRzEBESExQVFhcY",
        "GRobHAAAgAACAAAQAAAAAAAIAAAAABBPZ2dTAAAArAAAAAAAAILsAtcCAAAAGIbz0yweHh4eHh4eHh4eHh4eHh4eHh4eHh4e",
        "Hh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4A",
        "AAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAE",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4A",
        "AAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAE",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4A",
        "AAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAE",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4A",
        "AAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE9nZ1MAAABcAQAAAAAAguwC1wMAAABHsv72",
        "LB4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAA",
        "AAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAA",
        "AAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAA",
        "AAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAT2dn",
        "UwAAAAwCAAAAAACC7ALXBAAAAP7dqYwsHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eAAAA",
        "AAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAA",
        "AAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAA",
        "AAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAA",
        "AAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAeAAAAAAAABAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAABPZ2dTAAAAvAIAAAAAAILsAtcFAAAA96RlOiweHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4e",
        "Hh4eHh4eHh4eHh4eHh4eHh4eHh4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAA",
        "AAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAA",
        "AAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAA",
        "AAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAA",
        "AAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE9nZ1MAAABsAwAAAAAAguwC1wYAAAACHVg5LB4e",
        "Hh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "HgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAA",
        "AAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "HgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAA",
        "AAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "HgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAA",
        "AAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "HgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAT2dnUwAE",
        "mAkEAAAAAACC7ALXBwAAACLgMTYoHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4AAAAAAAAEAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAA",
        "AAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAA",
        "AAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAA",
        "AAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAA",
        "AAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "AB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAA",
        "AAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAA",
        "AAAAAAAAAB4AAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA==",
    ].joined()
}

private final class AudioMultiFormatHTTPFixtureServer: @unchecked Sendable {
    private let routes: [String: (contentType: String, data: Data)]
    private let supportsRanges: Bool
    private var isHoldingResponses: Bool
    private let listener: NWListener
    private let queue = DispatchQueue(label: "nastart.tests.audio.multiformat")
    private var connections: [NWConnection] = []
    private var heldDeliveries: [() -> Void] = []
    private(set) var recordedRequests: [String] = []
    private(set) var port: UInt16 = 0
    var pendingHoldCount: Int { queue.sync { heldDeliveries.count } }

    init(
        routes: [String: (contentType: String, data: Data)],
        supportsRanges: Bool = true,
        holdsResponsesUntilReleased: Bool = false
    ) throws {
        self.routes = routes
        self.supportsRanges = supportsRanges
        self.isHoldingResponses = holdsResponsesUntilReleased
        listener = try NWListener(using: .tcp, on: .any)
    }

    func releaseHeldResponses() {
        let pending: [() -> Void] = queue.sync {
            isHoldingResponses = false
            let items = heldDeliveries
            heldDeliveries.removeAll()
            return items
        }
        for item in pending {
            queue.async(execute: item)
        }
    }

    func start() async throws {
        try await withCheckedThrowingContinuation { continuation in
            var resumed = false
            listener.stateUpdateHandler = { [weak self] state in
                guard !resumed else { return }
                switch state {
                case .ready:
                    self?.port = self?.listener.port?.rawValue ?? 0
                    resumed = true
                    continuation.resume()
                case .failed(let error):
                    resumed = true
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                self?.serve(connection)
            }
            listener.start(queue: queue)
        }
    }

    func stop() {
        listener.cancel()
        queue.sync {
            connections.forEach { $0.cancel() }
            connections.removeAll()
        }
    }

    private func serve(_ connection: NWConnection) {
        connections.append(connection)
        connection.start(queue: queue)
        receiveRequest(on: connection, accumulated: Data())
    }

    private func receiveRequest(on connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] chunk, _, isComplete, _ in
            guard let self else { connection.cancel(); return }
            var buffer = accumulated
            if let chunk { buffer.append(chunk) }
            guard let headerEnd = buffer.range(of: Data("\r\n\r\n".utf8)) else {
                if isComplete { connection.cancel() }
                else { self.receiveRequest(on: connection, accumulated: buffer) }
                return
            }
            let headerText = String(decoding: buffer[..<headerEnd.lowerBound], as: UTF8.self)
            self.handleHTTPRequest(headerText, on: connection)
        }
    }

    private func handleHTTPRequest(_ rawHeader: String, on connection: NWConnection) {
        let lines = rawHeader.components(separatedBy: "\r\n")
        let parts = (lines.first ?? "").split(separator: " ")
        let method = parts.first.map(String.init) ?? "GET"
        let rawPath = parts.dropFirst().first.map(String.init) ?? "/"
        let path = rawPath.split(separator: "?", maxSplits: 1).first.map(String.init) ?? rawPath

        guard let asset = routes[path] else {
            let notFound = Data("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
            connection.send(content: notFound, completion: .contentProcessed { _ in connection.cancel() })
            return
        }

        let total = asset.data.count
        let rangeHeader = lines.first { $0.lowercased().hasPrefix("range:") }
        recordedRequests.append("\(method) \(rawPath) [\(rangeHeader ?? "no-range")]")
        let header: String
        let body: Data
        if supportsRanges,
           let rangeHeader,
           let eq = rangeHeader.firstIndex(of: "="),
           let dash = rangeHeader[eq...].firstIndex(of: "-") {
            let startStr = String(rangeHeader[rangeHeader.index(after: eq)..<dash]).trimmingCharacters(in: .whitespaces)
            let endStr = String(rangeHeader[rangeHeader.index(after: dash)...]).trimmingCharacters(in: .whitespaces)
            let start = max(0, min(total - 1, Int(startStr) ?? 0))
            let end = max(start, min(total - 1, Int(endStr) ?? (total - 1)))
            let slice = Data(asset.data[start...end])
            header = [
                "HTTP/1.1 206 Partial Content",
                "Content-Type: \(asset.contentType)",
                "Accept-Ranges: bytes",
                "Content-Range: bytes \(start)-\(end)/\(total)",
                "Content-Length: \(slice.count)",
                "Connection: close",
                "",
                ""
            ].joined(separator: "\r\n")
            body = method == "HEAD" ? Data() : slice
        } else if supportsRanges {
            header = [
                "HTTP/1.1 200 OK",
                "Content-Type: \(asset.contentType)",
                "Accept-Ranges: bytes",
                "Content-Length: \(total)",
                "Connection: close",
                "",
                ""
            ].joined(separator: "\r\n")
            body = method == "HEAD" ? Data() : asset.data
        } else {
            // Simulate a live chunked server transcode (no Content-Length / Accept-Ranges) so engines treat it as unseekable.
            let chunkHeader = [
                "HTTP/1.1 200 OK",
                "Content-Type: \(asset.contentType)",
                "Transfer-Encoding: chunked",
                "Connection: close",
                "",
                ""
            ].joined(separator: "\r\n")
            if method == "HEAD" {
                let emptyEnd = chunkHeader + "0\r\n\r\n"
                connection.send(content: Data(emptyEnd.utf8), completion: .contentProcessed { _ in connection.cancel() })
            } else {
                let initialSlice = Data(asset.data.prefix(min(asset.data.count, 32_768)))
                var initialPayload = Data(chunkHeader.utf8)
                initialPayload.append(Data(String(format: "%x\r\n", initialSlice.count).utf8))
                initialPayload.append(initialSlice)
                initialPayload.append(Data("\r\n".utf8))
                connection.send(content: initialPayload, completion: .contentProcessed { [weak self] error in
                    guard error == nil, let self else { connection.cancel(); return }
                    self.streamChunkedContinuation(on: connection, source: asset.data, offset: initialSlice.count, iterationsLeft: 30)
                })
            }
            return
        }
        var payload = Data(header.utf8)
        payload.append(body)
        let sendResponse: () -> Void = {
            connection.send(content: payload, completion: .contentProcessed { _ in connection.cancel() })
        }
        if isHoldingResponses {
            heldDeliveries.append(sendResponse)
        } else {
            sendResponse()
        }
    }

    private func streamChunkedContinuation(on connection: NWConnection, source: Data, offset: Int, iterationsLeft: Int) {
        guard iterationsLeft > 0, !source.isEmpty else {
            connection.send(content: Data("0\r\n\r\n".utf8), completion: .contentProcessed { _ in connection.cancel() })
            return
        }
        queue.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self else { connection.cancel(); return }
            let start = offset % source.count
            let chunkLen = min(8_192, source.count - start)
            let slice = Data(source[start..<(start + chunkLen)])
            var packet = Data(String(format: "%x\r\n", slice.count).utf8)
            packet.append(slice)
            packet.append(Data("\r\n".utf8))
            connection.send(content: packet, completion: .contentProcessed { [weak self] error in
                guard error == nil, let self else { connection.cancel(); return }
                self.streamChunkedContinuation(on: connection, source: source, offset: start + chunkLen, iterationsLeft: iterationsLeft - 1)
            })
        }
    }
}

@MainActor
final class AudioPlaylistRecentsCarPlayTests: XCTestCase {
    func testAudioStationCreateAndRetryAddPreservesCreatedPlaylistIDAndDedupesCollage() async throws {
        var createCount = 0
        var addAttemptCount = 0
        var songsInCreated: [[String: Any]] = []

        let client = AudioStationClient { request in
            guard let url = request.url else { throw AudioStationError.invalidResponse }
            var params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let body = request.httpBody, let form = String(data: body, encoding: .utf8) {
                params.append(contentsOf: URLComponents(string: "http://127.0.0.1/?" + form)?.queryItems ?? [])
            }
            func param(_ name: String) -> String? { params.first(where: { $0.name == name })?.value }
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            switch (param("api"), param("method")) {
            case ("SYNO.AudioStation.Playlist", "create"):
                createCount += 1
                let name = param("name") ?? "新建歌单"
                return (try JSONSerialization.data(withJSONObject: [
                    "success": true,
                    "data": [
                        "id": "personal-new-\(createCount)",
                        "playlist": ["id": "personal-new-\(createCount)", "name": name, "library": "personal", "is_readonly": false]
                    ]
                ]), response)
            case ("SYNO.AudioStation.Playlist", "getinfo"):
                let pid = param("id") ?? "personal-new-1"
                return (try JSONSerialization.data(withJSONObject: [
                    "success": true,
                    "data": ["playlists": [["id": pid, "additional": ["songs": songsInCreated]]]]
                ]), response)
            case ("SYNO.AudioStation.Playlist", "updatesongs"):
                addAttemptCount += 1
                if addAttemptCount == 1 {
                    throw AudioStationError.invalidResponse
                }
                let songID = param("songs") ?? ""
                songsInCreated = [["id": songID, "title": "夜曲", "path": "/Music/夜曲.flac",
                                   "additional": ["song_tag": ["album": "十一月的萧邦", "album_artist": "周杰伦"]]]]
                return (try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]]), response)
            default:
                return (try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]]), response)
            }
        }

        let suite = "AudioPlaylistRecentsCarPlayTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = AudioStationStore(
            offlineClient: client,
            recentStore: AudioRecentPlaybackStore(defaults: defaults),
            authorization: AudioStationSession(
                baseURL: URL(string: "http://127.0.0.1:5000/")!,
                sid: "sid-1",
                username: "alice",
                canEditPlaylists: true
            )
        )
        let song = AudioStationSong(
            id: "song-yequ",
            title: "夜曲",
            path: "/Music/夜曲.flac",
            codec: "flac",
            artist: "周杰伦",
            album: "十一月的萧邦",
            albumArtist: "周杰伦",
            durationSeconds: 226
        )

        let firstResult = await store.createPlaylistAndAddSong(song, named: "深夜歌单")
        guard case let .createdNeedsAddRetry(createdPlaylist, _) = firstResult else {
            return XCTFail("Expected createdNeedsAddRetry when create succeeded and updatesongs failed: \(firstResult)")
        }
        XCTAssertEqual(createdPlaylist.id, "personal-new-1")
        XCTAssertEqual(createCount, 1)

        // Retrying with existingCreatedPlaylist must NOT call method=create again.
        let retryResult = await store.createPlaylistAndAddSong(
            song,
            named: "深夜歌单",
            existingCreatedPlaylist: createdPlaylist
        )
        guard case let .added(retriedPlaylist, count) = retryResult else {
            return XCTFail("Expected added on retry-add-only: \(retryResult)")
        }
        XCTAssertEqual(retriedPlaylist.id, "personal-new-1")
        XCTAssertEqual(count, 1)
        XCTAssertEqual(createCount, 1)
        XCTAssertEqual(addAttemptCount, 2)

        // Recording a normal music song stores lightweight recent metadata without resume forcing.
        store.recordRecentSong(song)
        XCTAssertEqual(store.recentSongs.map(\.id), ["song-yequ"])
        XCTAssertFalse(song.allowsListResume)
        XCTAssertFalse(AudioListResumePolicy.allowsResume(path: song.path, fileExtension: song.codec, genre: song.genre, duration: song.durationSeconds))

        // Account switch clears visibility of previous account recents.
        store.seedTestingSession(AudioStationSession(
            baseURL: URL(string: "http://127.0.0.1:5000/")!,
            sid: "sid-2",
            username: "bob",
            canEditPlaylists: false
        ))
        XCTAssertTrue(store.recentSongs.isEmpty)
        let readOnlyResult = await store.createPlaylistAndAddSong(song, named: "无权限歌单")
        XCTAssertEqual(readOnlyResult, .readOnly)
    }

    func testNavidromeFavoritesCreatePlaylistAndRecentsRespectScopeAndRetryAdd() async throws {
        final class State: @unchecked Sendable {
            var createCalls = 0
            var addCalls = 0
            var serverStarred = false
        }
        let state = State()

        let client = try SubsonicClient(
            endpoint: URL(string: "https://nav.example.com")!,
            transport: { request, _ in
                guard let url = request.url else { throw SubsonicError.invalidResponse }
                let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
                let endpointName = url.lastPathComponent
                func q(_ name: String) -> String? { components?.queryItems?.first(where: { $0.name == name })?.value }

                switch endpointName {
                case "ping.view":
                    return PublicMediaServiceResponse(
                        statusCode: 200,
                        data: Data(#"{"subsonic-response":{"status":"ok","version":"1.16.1","type":"navidrome","openSubsonic":true}}"#.utf8)
                    )
                case "star.view":
                    state.serverStarred = true
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok"}}"#.utf8))
                case "unstar.view":
                    state.serverStarred = false
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok"}}"#.utf8))
                case "createPlaylist.view":
                    state.createCalls += 1
                    let name = q("name") ?? "新建"
                    let json: [String: Any] = [
                        "subsonic-response": [
                            "status": "ok",
                            "playlist": ["id": "nav-pl-\(state.createCalls)", "name": name, "owner": "tester", "songCount": 0]
                        ]
                    ]
                    return PublicMediaServiceResponse(statusCode: 200, data: try JSONSerialization.data(withJSONObject: json))
                case "getPlaylist.view":
                    let songs: [[String: Any]] = state.addCalls >= 2
                        ? [["id": "nav-song-1", "title": "稻香", "album": "魔杰座", "artist": "周杰伦"]]
                        : []
                    let json: [String: Any] = [
                        "subsonic-response": [
                            "status": "ok",
                            "playlist": [
                                "id": q("id") ?? "nav-pl-1",
                                "name": "车载歌单",
                                "owner": "tester",
                                "songCount": songs.count,
                                "entry": songs
                            ]
                        ]
                    ]
                    return PublicMediaServiceResponse(statusCode: 200, data: try JSONSerialization.data(withJSONObject: json))
                case "updatePlaylist.view":
                    state.addCalls += 1
                    if state.addCalls == 1 {
                        throw URLError(.timedOut)
                    }
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok"}}"#.utf8))
                case "getStarred2.view":
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok","starred2":{"song":[]}}}"#.utf8))
                default:
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok"}}"#.utf8))
                }
            },
            saltProvider: { "salt" }
        )

        let suite = "NavidromeStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = NavidromeStore(
            title: "Test Navidrome",
            endpoint: URL(string: "https://nav.example.com")!,
            defaults: defaults,
            clientFactory: { _, _ in client }
        )
        store.installAuthenticatedSessionForTesting(
            SubsonicSession(endpoint: URL(string: "https://nav.example.com")!, username: "tester", password: "pw", serverType: "navidrome")
        )

        let song = SubsonicSong(
            id: "nav-song-1",
            title: "稻香",
            album: "魔杰座",
            albumId: "alb-1",
            artist: "周杰伦",
            coverArt: "al-1",
            duration: 223,
            path: "/周杰伦/魔杰座/稻香.flac"
        )

        let favResult = await store.toggleFavorite(for: song)
        XCTAssertTrue(favResult.liked)
        XCTAssertNil(favResult.error)
        XCTAssertTrue(state.serverStarred)
        XCTAssertEqual(store.favoriteSongs.map(\.id), ["nav-song-1"])

        let createdFeedback = await store.createPlaylistAndAddSong(song, named: "车载歌单")
        guard case let .createdNeedsAddRetry(createdOption, _) = createdFeedback else {
            return XCTFail("Expected createdNeedsAddRetry on updatePlaylist timeout, got \(createdFeedback)")
        }
        XCTAssertEqual(createdOption.id, "nav-pl-1")
        XCTAssertEqual(state.createCalls, 1)

        // Reuse existing playlist on retry without recreating.
        let existingPlaylist = SubsonicPlaylist(id: createdOption.id, name: createdOption.name, owner: "tester")
        let retryFeedback = await store.createPlaylistAndAddSong(song, named: "车载歌单", existingCreatedPlaylist: existingPlaylist)
        guard case let .added(addedOption, trackCount) = retryFeedback else {
            return XCTFail("Expected added on retry, got \(retryFeedback)")
        }
        XCTAssertEqual(addedOption.id, "nav-pl-1")
        XCTAssertEqual(trackCount, 1)
        XCTAssertEqual(state.createCalls, 1)

        store.recordRecentSong(song)
        XCTAssertEqual(store.recentSongs.map(\.id), ["nav-song-1"])
        XCTAssertFalse(song.allowsListResume)
    }

    func testAudioSessionRoutingPolicyGuardsAndCarPlayEntitlementGate() {
        XCTAssertEqual(
            AudioSessionRoutingPolicy.routeChangeDecision(
                reasonRaw: AudioSessionRoutingPolicy.oldDeviceUnavailableReasonRaw,
                wantsPlayback: true,
                isStopped: false
            ),
            .pauseOnDeviceDisconnect
        )
        XCTAssertEqual(
            AudioSessionRoutingPolicy.routeChangeDecision(
                reasonRaw: AudioSessionRoutingPolicy.oldDeviceUnavailableReasonRaw,
                wantsPlayback: false,
                isStopped: false
            ),
            .routeUpdated
        )
        XCTAssertFalse(AudioSessionRoutingPolicy.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: true,
            isStopped: false,
            pausedBySleepTimer: true,
            isPausedByUser: false,
            shouldResumeOption: true
        ))
        XCTAssertFalse(AudioSessionRoutingPolicy.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: false,
            isStopped: false,
            pausedBySleepTimer: false,
            isPausedByUser: true,
            shouldResumeOption: true
        ))
        XCTAssertTrue(AudioSessionRoutingPolicy.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: true,
            isStopped: false,
            pausedBySleepTimer: false,
            isPausedByUser: false,
            shouldResumeOption: true
        ))

        // Info.plist-only scene claim MUST fail readiness when profile lacks com.apple.developer.carplay-audio.
        let fakePlist: [String: Any] = [
            "UIApplicationSceneManifest": [
                "UISceneConfigurations": [
                    CarPlayEntitlementGate.carPlaySceneRole: [["UISceneClassName": "CPTemplateApplicationScene"]]
                ]
            ]
        ]
        let plistOnly = CarPlayEntitlementGate.evaluateReadiness(
            infoDictionary: fakePlist,
            compileFlagEnabled: true,
            embeddedProfileText: "no-carplay-entitlement"
        )
        XCTAssertFalse(plistOnly.isReadyForParkedCarValidation)
        XCTAssertTrue(plistOnly.blockers.contains(.missingAppleAudioEntitlementApproval))
        XCTAssertTrue(plistOnly.blockers.contains(.missingProvisioningProfile))

        // Actual bundle today must report not ready (do not claim fake CarPlay support).
        let currentBundle = CarPlayEntitlementGate.evaluateReadiness(embeddedProfileText: nil)
        XCTAssertFalse(currentBundle.isReadyForParkedCarValidation)
        XCTAssertFalse(currentBundle.infoPlistHasCarPlayScene)

        // When Apple entitlement, profile, scene, and compile flag all exist, readiness turns true.
        let fullyEntitled = CarPlayEntitlementGate.evaluateReadiness(
            infoDictionary: fakePlist,
            compileFlagEnabled: true,
            embeddedProfileText: "<key>com.apple.developer.carplay-audio</key><true/>"
        )
        XCTAssertTrue(fullyEntitled.isReadyForParkedCarValidation)
        XCTAssertTrue(fullyEntitled.blockers.isEmpty)
        XCTAssertEqual(CarPlayAudioCatalogAdapter.supportedSections, [.recent, .favorites, .playlists])
    }

    @MainActor
    func testSleepTimerPauseLogsDedicatedGenerationAndClearsIntent() async throws {
        defer { PlaybackSleepTimer.shared.cancel() }
        let wav = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: wav) }
        try OfflineAudioNowPlayingScene.audio().write(to: wav)

        let previousIDs = Set(DiagnosticLogStore.shared.entries.map(\.id))
        let request = MediaPlaybackRequest(
            url: wav,
            title: "SleepTimerDiag.wav",
            source: .directURL,
            contentKind: .audio,
            fileExtensionOverride: "wav",
            totalDurationSeconds: 90
        )
        let session = AudioPlaybackSession(request: request)
        defer { session.stop() }
        session.play()
        PlaybackSleepTimer.shared.select(.afterCurrentItem)

        for _ in 0..<40 where !session.isPlaying {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(PlaybackSleepTimer.shared.handleCurrentItemCompleted())

        var sleepEntry: DiagnosticLogEntry?
        for _ in 0..<40 {
            if let entry = DiagnosticLogStore.shared.entries.last(where: {
                !previousIDs.contains($0.id) && $0.messageKey == "diagnostics.media.audio_sleep_timer_pause"
            }) {
                sleepEntry = entry
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }

        let unwrapped = try XCTUnwrap(sleepEntry)
        XCTAssertEqual(unwrapped.messageKey, "diagnostics.media.audio_sleep_timer_pause")
        XCTAssertTrue(unwrapped.detail.contains("generation="))
        XCTAssertTrue(unwrapped.detail.contains("pausedBySleepTimer=true"))
        XCTAssertTrue(unwrapped.detail.contains("speakerAudio=manualRecordingRequired"))
        XCTAssertTrue(session.isPausedIntent)
        XCTAssertFalse(PlaybackSleepTimer.shared.isActive)
    }

    func testAudioStationPlaylistCollageCoversZeroOneValidFourValidReopenAndAccountIsolation() async throws {
        func makePNG(_ color: UIColor) -> Data {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24), format: format).pngData { context in
                color.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 24, height: 24))
            }
        }

        let token = UUID().uuidString
        let songImages: [String: Data] = [
            "s-valid-only": makePNG(.red),
            "s-nas-2": makePNG(.green),
            "s-nas-3": makePNG(.blue),
            "s-nas-4": makePNG(.orange),
        ]
        let albumImages: [String: Data] = [
            "跨时代": makePNG(.purple),
        ]
        PlaylistCollageFixtureProtocol.register(token: token) { request in
            guard let url = request.url,
                  let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
                return (404, "application/json", Data())
            }
            func q(_ name: String) -> String? { items.first(where: { $0.name == name })?.value }
            if q("_sid") == "sid-bob" {
                return (403, "application/json", Data())
            }
            if q("method") == "getsongcover", let songID = q("song_id"), let png = songImages[songID] {
                return (200, "image/png", png)
            }
            if q("method") == "getcover", let album = q("album_name"), let png = albumImages[album] {
                return (200, "image/png", png)
            }
            // Invalid/missing artwork returns HTTP 404 (must never fall back to guessing another album).
            return (404, "text/plain", Data("missing".utf8))
        }
        defer { PlaylistCollageFixtureProtocol.unregister(token: token) }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PlaylistCollageFixtureProtocol.self]
        let artworkSession = URLSession(configuration: config)
        defer { artworkSession.invalidateAndCancel() }

        let playlistsJSON: [[String: Any]] = [
            ["id": "pl-empty", "name": "共享歌曲", "library": "personal"],
            ["id": "pl-one-valid", "name": "四首仅一图", "library": "personal"],
            ["id": "pl-four-valid", "name": "Muse UAT 1208 0445", "library": "personal"],
        ]

        func songRow(id: String, title: String, album: String, albumArtist: String?) -> [String: Any] {
            var tag: [String: Any] = ["album": album, "artist": "周杰伦"]
            if let albumArtist { tag["album_artist"] = albumArtist }
            return [
                "id": id,
                "title": title,
                "path": "/Music/\(id).flac",
                "additional": ["song_tag": tag, "song_audio": ["codec": "flac", "duration": 220]]
            ]
        }

        let songsByPlaylist: [String: [[String: Any]]] = [
            "pl-empty": [],
            "pl-one-valid": [
                songRow(id: "s-valid-only", title: "第一首有效", album: "专辑A", albumArtist: nil),
                songRow(id: "s-404-2", title: "第二首缺图", album: "专辑B", albumArtist: nil),
                songRow(id: "s-404-3", title: "第三首缺图", album: "专辑C", albumArtist: nil),
                songRow(id: "s-404-4", title: "第四首缺图", album: "专辑D", albumArtist: nil),
            ],
            // Real-NAS shape: song 1 has album_artist ("跨时代"), songs 2-4 omit album_artist while having valid song covers.
            "pl-four-valid": [
                songRow(id: "s-nas-1", title: "跨时代", album: "跨时代", albumArtist: "周杰伦"),
                songRow(id: "s-nas-2", title: "明明就", album: "十二新作", albumArtist: nil),
                songRow(id: "s-nas-3", title: "告白气球", album: "周杰伦的床边故事", albumArtist: nil),
                songRow(id: "s-nas-4", title: "以父之名", album: "叶惠美", albumArtist: nil),
            ],
        ]

        func makeStore(username: String, sid: String) -> AudioStationStore {
            let client = AudioStationClient { request in
                guard let url = request.url else { throw AudioStationError.invalidResponse }
                let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
                func q(_ name: String) -> String? { items.first(where: { $0.name == name })?.value }
                let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                switch (q("api"), q("method")) {
                case ("SYNO.AudioStation.Album", _):
                    return (try JSONSerialization.data(withJSONObject: ["success": true, "data": ["albums": [], "total": 0]]), resp)
                case ("SYNO.AudioStation.Song", _):
                    return (try JSONSerialization.data(withJSONObject: ["success": true, "data": ["songs": [], "total": 0]]), resp)
                case ("SYNO.AudioStation.Artist", _):
                    return (try JSONSerialization.data(withJSONObject: ["success": true, "data": ["artists": [], "total": 0]]), resp)
                case ("SYNO.AudioStation.Folder", _):
                    return (try JSONSerialization.data(withJSONObject: ["success": true, "data": ["items": [], "total": 0]]), resp)
                case ("SYNO.AudioStation.Playlist", "getinfo"):
                    let pid = q("id") ?? ""
                    return (try JSONSerialization.data(withJSONObject: [
                        "success": true,
                        "data": ["playlists": [["id": pid, "additional": ["songs": songsByPlaylist[pid] ?? []]]]]
                    ]), resp)
                case ("SYNO.AudioStation.Playlist", _):
                    return (try JSONSerialization.data(withJSONObject: ["success": true, "data": ["playlists": playlistsJSON]]), resp)
                default:
                    return (try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]]), resp)
                }
            }
            let authSession = AudioStationSession(
                baseURL: URL(string: "http://\(token).invalid:5000/")!,
                sid: sid,
                username: username,
                canEditPlaylists: true
            )
            let store = AudioStationStore(
                offlineClient: client,
                authorization: authSession,
                testingArtworkSession: artworkSession
            )
            return store
        }

        let store = makeStore(username: "alice", sid: "sid-alice")
        await store.loadOverview()

        let plEmpty = AudioStationPlaylist(id: "pl-empty", name: "共享歌曲", library: "personal")
        let plOne = AudioStationPlaylist(id: "pl-one-valid", name: "四首仅一图", library: "personal")
        let plFour = AudioStationPlaylist(id: "pl-four-valid", name: "Muse UAT 1208 0445", library: "personal")

        await store.ensurePlaylistArtworkResolved(for: plEmpty)
        await store.ensurePlaylistArtworkResolved(for: plOne)
        await store.ensurePlaylistArtworkResolved(for: plFour)

        // 0 songs: no collage tiles, explicit "0 首" distinction.
        XCTAssertTrue(store.playlistCollageTiles(for: plEmpty).isEmpty)
        XCTAssertEqual(store.playlistSubtitle(for: plEmpty), "0 首")

        // 4 songs where only 1 resolves a real image: MUST stay 1 tile (single cover), never 4 tiles by track count.
        XCTAssertEqual(store.playlistCollageTiles(for: plOne).count, 1)
        XCTAssertEqual(store.playlistSubtitle(for: plOne), "4 首")

        // 4 songs from 4 albums (3 missing albumArtist): MUST resolve 4 distinct verified tiles.
        let fourTiles = store.playlistCollageTiles(for: plFour)
        XCTAssertEqual(fourTiles.count, 4)
        XCTAssertEqual(Set(fourTiles.map(\.id)).count, 4)

        // Reopening detail refreshes songs & retains 4 verified collage tiles.
        _ = try await store.loadPlaylistSongs(plFour)
        await store.ensurePlaylistArtworkResolved(for: plFour)
        XCTAssertEqual(store.playlistCollageTiles(for: plFour).count, 4)

        // Account switch / disconnect MUST immediately clear Alice's collage tiles & never leak into Bob.
        store.seedTestingSession(AudioStationSession(
            baseURL: URL(string: "http://\(token).invalid:5000/")!,
            sid: "sid-bob",
            username: "bob",
            canEditPlaylists: false
        ))
        XCTAssertTrue(store.playlistCollageTiles(for: plFour).isEmpty)
        XCTAssertTrue(store.playlistCollageTiles(for: plOne).isEmpty)

        // Fresh reopened store for Alice cleanly re-resolves all 4 verified covers.
        let reopenedAlice = makeStore(username: "alice", sid: "sid-alice")
        await reopenedAlice.loadOverview()
        await reopenedAlice.ensurePlaylistArtworkResolved(for: plFour)
        XCTAssertEqual(reopenedAlice.playlistCollageTiles(for: plFour).count, 4)
    }

    func testRecentPlaybackReselectOrdinaryPausedSongStartsFromZeroWithActivePlayIntentWhilePodcastKeepsResume() async throws {
        let wav = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: wav) }
        try OfflineAudioNowPlayingScene.audio().write(to: wav)

        let suite = "RecentReselectTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let resumeStore = LocalPlaybackResumeStore(defaults: defaults)
        let recentStore = AudioRecentPlaybackStore(defaults: defaults)

        let client = AudioStationClient { request in
            let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]]), resp)
        }
        let session = AudioStationSession(baseURL: URL(string: "http://127.0.0.1:5000/")!, sid: "sid-r", username: "alice")
        let store = AudioStationStore(
            offlineClient: client,
            resumeStore: resumeStore,
            recentStore: recentStore,
            authorization: session,
            offlinePlaybackURL: wav
        )

        let ordinarySong = AudioStationSong(
            id: "song-love-flight",
            title: "爱的飞行日记",
            path: "/Music/爱的飞行日记.flac",
            codec: "flac",
            artist: "周杰伦",
            album: "跨时代",
            durationSeconds: 60
        )
        let podcastSong = AudioStationSong(
            id: "pod-1",
            title: "技术播客",
            path: "/Podcasts/ep01.m4b",
            codec: "m4b",
            durationSeconds: 60
        )

        // Save paused bookmark at 00:05 for the ordinary song AND pause an existing minimized session.
        let ordinaryKey = LocalPlaybackResumeStore.key(
            server: session.baseURL,
            account: session.username,
            path: "audiostation://" + ordinarySong.id,
            byteLength: ordinarySong.filesize,
            modifiedAt: nil
        )
        _ = resumeStore.save(
            key: ordinaryKey,
            position: 5,
            duration: 60,
            audioTrackID: nil,
            subtitleTrackID: nil,
            subtitlesDisabled: false
        )

        let host = AppPlaybackHost()
        let firstBuild = try XCTUnwrap(store.playbackQueue(
            from: [ordinarySong],
            selected: ordinarySong,
            playFromBeginning: !ordinarySong.allowsListResume,
            dsmSession: nil
        ))
        let firstFolder = FolderPlaybackSession(queue: firstBuild.queue, initial: firstBuild.initial) { req, _ in PreparedFolderPlayback(req) }
        host.open(firstFolder)
        firstFolder.start()
        defer { host.stop() }
        let firstSession = try XCTUnwrap(firstFolder.audioTrack?.session)
        firstSession.togglePlayback()
        XCTAssertTrue(firstSession.isPausedIntent)
        XCTAssertFalse(firstSession.showsPauseControl)
        host.minimizeAudio(firstFolder)

        // Record in lightweight recents & re-select the ordinary song while paused/minimized.
        store.recordRecentSong(ordinarySong)
        let recentTarget = try XCTUnwrap(store.recentSongs.first)
        XCTAssertFalse(recentTarget.allowsListResume)

        let reselectBuild = try XCTUnwrap(store.playbackQueue(
            from: store.recentSongs,
            selected: recentTarget,
            playFromBeginning: !recentTarget.allowsListResume,
            dsmSession: nil
        ))
        // Product rule: ordinary song resets to 00:00 (0.0 initialPosition), NO resume prompt, and auto-plays.
        XCTAssertEqual(reselectBuild.initial.request.initialPosition ?? 0, 0, accuracy: 0.001)
        let reselectFolder = FolderPlaybackSession(queue: reselectBuild.queue, initial: reselectBuild.initial) { req, _ in PreparedFolderPlayback(req) }
        host.open(reselectFolder)
        reselectFolder.start()
        let reselectSession = try XCTUnwrap(reselectFolder.audioTrack?.session)
        XCTAssertFalse(reselectSession.isPausedIntent)
        XCTAssertTrue(reselectSession.showsPauseControl, "Re-selecting a paused ordinary song from Recent must immediately expose active pause control")
        XCTAssertEqual(reselectSession.currentTimeText, "00:00")

        for _ in 0..<80 where !(reselectSession.isPlaying && reselectSession.elapsedSeconds > 0.1) {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(reselectSession.isPlaying, "Ordinary song re-selected from Recent must start playing instead of remaining silently paused")
        XCTAssertGreaterThan(reselectSession.elapsedSeconds, 0.1)

        // Spoken podcast/audiobook MUST still preserve list resume bookmark.
        let podKey = LocalPlaybackResumeStore.key(
            server: session.baseURL,
            account: session.username,
            path: "audiostation://" + podcastSong.id,
            byteLength: podcastSong.filesize,
            modifiedAt: nil
        )
        _ = resumeStore.save(
            key: podKey,
            position: 15,
            duration: 60,
            audioTrackID: nil,
            subtitleTrackID: nil,
            subtitlesDisabled: false
        )
        let podBuild = try XCTUnwrap(store.playbackQueue(
            from: [podcastSong],
            selected: podcastSong,
            playFromBeginning: !podcastSong.allowsListResume,
            dsmSession: nil
        ))
        XCTAssertEqual(try XCTUnwrap(podBuild.initial.request.initialPosition), 0.25, accuracy: 0.01)
    }

    func testAudioRouteObservationTrackerDistinguishesNotificationPreviousRouteFromLastObservedRoute() {
        var tracker = AudioRouteObservationTracker()
        tracker.seedIfUnobserved("Speaker")

        let switchToAirPlay = tracker.recordTransition(
            notificationPreviousRoutes: "Speaker",
            currentRoutes: "AirPlay"
        )
        XCTAssertEqual(switchToAirPlay.notificationPreviousRoutes, "Speaker")
        XCTAssertEqual(switchToAirPlay.lastObservedRoutes, "Speaker")
        XCTAssertEqual(switchToAirPlay.currentRoutes, "AirPlay")

        // CoreAudio teardown/category transitions while paused can report notificationPreviousRoutes == "Speaker"
        // even though the app's last observed steady-state route was "AirPlay".
        let pausedSwitchBack = tracker.recordTransition(
            notificationPreviousRoutes: "Speaker",
            currentRoutes: "Speaker"
        )
        XCTAssertEqual(pausedSwitchBack.notificationPreviousRoutes, "Speaker")
        XCTAssertEqual(pausedSwitchBack.lastObservedRoutes, "AirPlay")
        XCTAssertEqual(pausedSwitchBack.currentRoutes, "Speaker")

        var unobservedTracker = AudioRouteObservationTracker()
        let unobservedFirstTransition = unobservedTracker.recordTransition(
            notificationPreviousRoutes: "Speaker",
            currentRoutes: "Speaker"
        )
        XCTAssertEqual(unobservedFirstTransition.lastObservedRoutes, "unobserved")
    }

    func testAudioOutputDiagnosticsLogsOperationsAndCorrelatedRouteSnapshots() {
        var events: [(DiagnosticLogLevel, String, [String: String])] = []
        var categoryAttempt = 0
        var activeAttempt = 0
        var currentSnapshot = AudioOutputDiagnostics.Snapshot(
            sampledAt: 100_000_000_000,
            routeIdentity: ["Speaker|BuiltInSpeaker"],
            details: [
                "outputPorts": "Speaker",
                "sampleRateHz": "44100.00",
                "ioBufferDurationMs": "23.220",
                "outputChannels": "2",
                "outputLatencyMs": "5.000",
                "category": AVAudioSession.Category.playback.rawValue,
                "mode": AVAudioSession.Mode.default.rawValue,
                "routeSharingPolicy": "0",
                "categoryOptions": "0",
                "sampleUptimeMs": "100000",
            ]
        )

        let diagnostics = AudioOutputDiagnostics(
            generation: 7001,
            engine: "vlc",
            isLocal: true,
            session: AudioOutputDiagnostics.SessionInterface(
                setCategory: {
                    categoryAttempt += 1
                    if categoryAttempt == 2 {
                        throw NSError(domain: "NSOSStatusErrorDomain", code: 561015905)
                    }
                },
                setActive: {
                    activeAttempt += 1
                    if activeAttempt == 1 {
                        throw NSError(domain: "NSOSStatusErrorDomain", code: 560030580)
                    }
                },
                currentSnapshot: { currentSnapshot },
                recordEvent: { level, key, details in
                    events.append((level, key, details))
                }
            )
        )

        diagnostics.configure("start")

        let categoryStart = events.first {
            $0.1 == "diagnostics.media.audio_session_operation" && $0.2["operation"] == "setCategory"
        }
        XCTAssertEqual(categoryStart?.0, .info)
        XCTAssertEqual(categoryStart?.2["generation"], "7001")
        XCTAssertEqual(categoryStart?.2["phase"], "start")
        XCTAssertEqual(categoryStart?.2["result"], "ok")

        let activeFailed = events.first {
            $0.1 == "diagnostics.media.audio_session_operation" && $0.2["operation"] == "setActive"
        }
        XCTAssertEqual(activeFailed?.0, .warning)
        XCTAssertEqual(activeFailed?.2["result"], "failed")
        XCTAssertEqual(activeFailed?.2["errorDomain"], "NSOSStatusErrorDomain")
        XCTAssertEqual(activeFailed?.2["errorCode"], "560030580")

        let startSnapshot = events.first {
            $0.1 == "diagnostics.media.audio_output_snapshot" && $0.2["stage"] == "start"
        }
        XCTAssertEqual(startSnapshot?.2["generation"], "7001")
        XCTAssertEqual(startSnapshot?.2["measurement"], "senderAVAudioSession")
        XCTAssertEqual(startSnapshot?.2["sampleRateHz"], "44100.00")

        currentSnapshot = AudioOutputDiagnostics.Snapshot(
            sampledAt: 102_500_000_000,
            routeIdentity: ["AirPlay|AirPlayPort"],
            details: [
                "outputPorts": "AirPlay",
                "sampleRateHz": "48000.00",
                "ioBufferDurationMs": "21.333",
                "outputChannels": "2",
                "outputLatencyMs": "45.000",
                "category": AVAudioSession.Category.playback.rawValue,
                "mode": AVAudioSession.Mode.default.rawValue,
                "routeSharingPolicy": "0",
                "categoryOptions": "0",
                "sampleUptimeMs": "102500",
            ]
        )
        diagnostics.routeChanged(previousIdentity: ["Speaker|BuiltInSpeaker"], previousPorts: "Speaker", reason: 1)

        let firstBefore = events.first {
            $0.1 == "diagnostics.media.audio_output_snapshot"
                && $0.2["stage"] == "routeBefore"
                && $0.2["transition"] == "1"
        }
        XCTAssertEqual(firstBefore?.2["generation"], "7001")
        XCTAssertEqual(firstBefore?.2["basis"], "previousRouteMatched")
        XCTAssertEqual(firstBefore?.2["sampleRateHz"], "44100.00")
        XCTAssertEqual(firstBefore?.2["sampleAgeMs"], "2500")

        let firstAfter = events.first {
            $0.1 == "diagnostics.media.audio_output_snapshot"
                && $0.2["stage"] == "routeImmediate"
                && $0.2["transition"] == "1"
        }
        XCTAssertEqual(firstAfter?.2["generation"], "7001")
        XCTAssertEqual(firstAfter?.2["outputPorts"], "AirPlay")
        XCTAssertEqual(firstAfter?.2["sampleRateHz"], "48000.00")

        diagnostics.configure("resume")
        let categoryFailed = events.last {
            $0.1 == "diagnostics.media.audio_session_operation" && $0.2["operation"] == "setCategory"
        }
        XCTAssertEqual(categoryFailed?.2["phase"], "resume")
        XCTAssertEqual(categoryFailed?.2["result"], "failed")
        XCTAssertEqual(categoryFailed?.2["errorCode"], "561015905")

        diagnostics.routeChanged(previousIdentity: ["BluetoothA2DP|Transient"], previousPorts: "Bluetooth", reason: 2)
        let secondBefore = events.last {
            $0.1 == "diagnostics.media.audio_output_snapshot" && $0.2["stage"] == "routeBefore"
        }
        XCTAssertEqual(secondBefore?.2["transition"], "2")
        XCTAssertEqual(secondBefore?.2["basis"], "lastObservedRouteMismatch")
        XCTAssertEqual(secondBefore?.2["sampleRateHz"], "48000.00")

        let countBeforeStop = events.count
        diagnostics.stop()
        diagnostics.routeChanged(previousIdentity: nil, previousPorts: "none", reason: 2)
        XCTAssertEqual(events.count, countBeforeStop)
    }

    func testAudioOutputDiagnosticsKeepsCheckpointsThroughSameOutputConfigurationChanges() {
        let speaker = ["Speaker|BuiltInSpeaker"]
        let receiver = ["AirPlay|ReceiverA"]
        let otherReceiver = ["AirPlay|ReceiverB"]
        var snapshot = AudioOutputDiagnostics.Snapshot(sampledAt: 1, routeIdentity: speaker, details: [:])
        var snapshots: [[String: String]] = []
        var checkpoints: [(delay: TimeInterval, work: @Sendable () -> Void)] = []
        let diagnostics = AudioOutputDiagnostics(
            generation: 7002,
            engine: "vlc",
            isLocal: true,
            session: .init(
                setCategory: {},
                setActive: {},
                currentSnapshot: { snapshot },
                recordEvent: { _, key, details in
                    if key == "diagnostics.media.audio_output_snapshot" { snapshots.append(details) }
                },
                scheduleCheckpoint: { delay, work in checkpoints.append((delay, work)) }
            )
        )

        diagnostics.configure("start")
        snapshot = .init(sampledAt: 2, routeIdentity: receiver, details: ["outputPorts": "AirPlay"])
        diagnostics.routeChanged(previousIdentity: speaker, previousPorts: "Speaker", reason: 1)
        XCTAssertEqual(checkpoints.map(\.delay), [1, 30, 1, 30])
        let firstRouteCheckpoints = Array(checkpoints.suffix(2))
        checkpoints[0].work()
        XCTAssertFalse(snapshots.contains { $0["stage"] == "startAfter1s" })

        diagnostics.routeChanged(previousIdentity: receiver, previousPorts: "AirPlay", reason: 3)
        diagnostics.routeChanged(previousIdentity: nil, previousPorts: "none", reason: 8)
        XCTAssertEqual(checkpoints.map(\.delay), [1, 30, 1, 30])
        XCTAssertEqual(snapshots.filter { $0["stage"] == "routeOutputUnchanged" }.map { $0["reason"] },
                       ["categoryChange", "routeConfigurationChange"])
        firstRouteCheckpoints.forEach { $0.work() }
        let steady = snapshots.filter { ["routeAfter1s", "routeAfter30s"].contains($0["stage"] ?? "") }
        XCTAssertEqual(steady.map { $0["stage"] }, ["routeAfter1s", "routeAfter30s"])
        XCTAssertEqual(steady.map { $0["transition"] }, ["1", "1"])

        // A new receiver can have the same port type while changing the actual output.
        snapshot = .init(sampledAt: 3, routeIdentity: otherReceiver, details: ["outputPorts": "AirPlay"])
        diagnostics.routeChanged(previousIdentity: receiver, previousPorts: "AirPlay", reason: 8)
        XCTAssertEqual(checkpoints.map(\.delay), [1, 30, 1, 30, 1, 30])
        XCTAssertEqual(snapshots.last?["transition"], "2")
        let activeCount = snapshots.count
        firstRouteCheckpoints.forEach { $0.work() }
        XCTAssertEqual(snapshots.count, activeCount)

        diagnostics.stop()
        checkpoints.suffix(2).forEach { $0.work() }
        XCTAssertEqual(snapshots.count, activeCount)
    }

    func testAudioVLCOutputEventParserMatchesRebuildsLatencyTimingAndRedactsOtherLogs() {
        let opened = AudioVLCOutputEventParser.parse(
            module: "audiounit_ios",
            objectType: "audio output",
            message: "analog AudioUnit output successfully opened"
        )
        XCTAssertEqual(opened, .init(signal: "audioUnitOpened", isWarning: false, isHighFrequency: false, fields: [:]))

        let errorWithStatus = AudioVLCOutputEventParser.parse(
            module: "audiounit_ios",
            objectType: "audio output",
            message: "AVAudioSession playback change failed, OSStatus: -50"
        )
        XCTAssertEqual(
            errorWithStatus,
            .init(signal: "audioUnitError", isWarning: true, isHighFrequency: false, fields: ["osStatus": "-50"])
        )

        let removed = AudioVLCOutputEventParser.parse(
            module: "coreaudio_common",
            objectType: "audio output",
            message: "removing module \"audiounit_ios\""
        )
        XCTAssertEqual(removed?.signal, "audioUnitModuleRemoved")

        let routeChanged = AudioVLCOutputEventParser.parse(
            module: "audiounit_ios",
            objectType: "audio output",
            message: "Audio route changed: 1"
        )
        XCTAssertEqual(routeChanged?.signal, "vlcRouteCallback")
        XCTAssertEqual(routeChanged?.fields["reasonRaw"], "1")

        let auFormat = AudioVLCOutputEventParser.parse(
            module: "coreaudio_common",
            objectType: "audio output",
            message: "Current AU format: [48000.000000][lpcm]"
        )
        XCTAssertEqual(auFormat?.signal, "auFormat")
        XCTAssertEqual(auFormat?.fields["auSampleRateHz"], "48000.000000")
        XCTAssertEqual(auFormat?.fields["auFourCC"], "lpcm")

        let outputConfig = AudioVLCOutputEventParser.parse(
            module: "audiounit_ios",
            objectType: "audio output",
            message: "Output on AirPlay, channel count: 2, spatialAudioEnabled 0"
        )
        XCTAssertEqual(
            outputConfig?.fields,
            ["vlcPortKind": "AirPlay", "vlcChannelCount": "2", "spatialAudioEnabled": "0"]
        )

        let latency = AudioVLCOutputEventParser.parse(
            module: "coreaudio_common",
            objectType: "audio output",
            message: "Current device has a new latency of 125000 us"
        )
        XCTAssertEqual(latency?.signal, "vlcLatency")
        XCTAssertEqual(latency?.fields["latencyUs"], "125000")

        let clamped = AudioVLCOutputEventParser.parse(
            module: "coreaudio_common",
            objectType: "audio output",
            message: "VLC can't handle this device latency, lowering it to 200000 us"
        )
        XCTAssertEqual(clamped?.signal, "vlcLatencyClamped")
        XCTAssertEqual(clamped?.isWarning, true)
        XCTAssertEqual(clamped?.fields["clampedLatencyUs"], "200000")

        let underrun = AudioVLCOutputEventParser.parse(
            module: nil,
            objectType: "audio output",
            message: "underrun of 4096 bytes"
        )
        XCTAssertEqual(underrun?.signal, "underrunReported")
        XCTAssertEqual(underrun?.isHighFrequency, true)
        XCTAssertEqual(underrun?.fields["reportedUnderrunBytes"], "4096")

        let flush = AudioVLCOutputEventParser.parse(
            module: nil,
            objectType: "audio output",
            message: "playback way too late (120000): flushing buffers"
        )
        XCTAssertEqual(flush?.signal, "lateBufferFlush")
        XCTAssertEqual(flush?.isHighFrequency, true)

        let drift = AudioVLCOutputEventParser.parse(
            module: nil,
            objectType: "audio output",
            message: "timing screwed (drift: 5000 us): stopping resampling"
        )
        XCTAssertEqual(drift?.signal, "timingDrift")
        XCTAssertEqual(drift?.isHighFrequency, true)

        XCTAssertNil(
            AudioVLCOutputEventParser.parse(
                module: "http",
                objectType: "stream",
                message: "opening http://192.168.1.10/secret.flac"
            )
        )
    }

    #if DEBUG && canImport(MobileVLCKit)
    func testAudioAirPlayComparisonFixtureCreates120sStereoAACAndCleansUp() async throws {
        let fixture = try AudioAirPlayFixture.create()
        defer { fixture.remove() }

        XCTAssertEqual(fixture.digest.count, 64)
        XCTAssertTrue(FileManager.default.fileExists(atPath: fixture.url.path))

        let asset = AVURLAsset(url: fixture.url)
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, 120.0, accuracy: 2.0)

        let tracks = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(tracks.count, 1)
        let descriptions = try await tracks[0].load(.formatDescriptions)
        let basic = descriptions.first.flatMap { CMAudioFormatDescriptionGetStreamBasicDescription($0)?.pointee }
        XCTAssertEqual(basic?.mSampleRate, 44_100)
        XCTAssertEqual(basic?.mChannelsPerFrame, 2)

        fixture.remove()
        XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.url.deletingLastPathComponent().path))
    }

    func testAudioAirPlayMultibandFLACFixtureHasHighFrequencyBandAndCleansUp() async throws {
        let fixture = try AudioAirPlayFixture.create(.multibandFLAC)
        defer { fixture.remove() }

        XCTAssertEqual(fixture.kind, .multibandFLAC)
        XCTAssertEqual(fixture.digest.count, 64)
        XCTAssertTrue(["FLAC", "WAV"].contains(fixture.actualFormat), fixture.actualFormat)
        XCTAssertTrue(fixture.url.lastPathComponent.hasSuffix("." + fixture.actualFormat.lowercased()))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fixture.url.path))

        let asset = AVURLAsset(url: fixture.url)
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, 36.0, accuracy: 0.5)

        let tracks = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(tracks.count, 1)
        let descriptions = try await tracks[0].load(.formatDescriptions)
        let basic = descriptions.first.flatMap { CMAudioFormatDescriptionGetStreamBasicDescription($0)?.pointee }
        XCTAssertEqual(basic?.mSampleRate, 48_000)
        XCTAssertEqual(basic?.mChannelsPerFrame, 2)

        // Verify the final 24-36 s segment (6 kHz / 6.5 kHz) has substantially higher
        // high-frequency differential energy than the initial 0-12 s segment (500 / 750 Hz).
        let file = try AVAudioFile(forReading: fixture.url)
        let sampleFrames: AVAudioFrameCount = 4_096
        guard let lowBuf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: sampleFrames),
              let highBuf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: sampleFrames) else {
            return XCTFail("Unable to allocate PCM read buffers")
        }
        file.framePosition = 48_000 * 6
        try file.read(into: lowBuf, frameCount: sampleFrames)
        file.framePosition = 48_000 * 30
        try file.read(into: highBuf, frameCount: sampleFrames)

        func highFreqDiffRMS(_ buffer: AVAudioPCMBuffer) -> Double {
            guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 1 else { return 0 }
            let count = Int(buffer.frameLength)
            var sumSq = 0.0
            for i in 1..<count {
                let diff = Double(samples[i] - samples[i - 1])
                sumSq += diff * diff
            }
            return sqrt(sumSq / Double(count - 1))
        }

        let lowDiff = highFreqDiffRMS(lowBuf)
        let highDiff = highFreqDiffRMS(highBuf)
        XCTAssertGreaterThan(lowDiff, 0.001)
        XCTAssertGreaterThan(highDiff / lowDiff, 8.0)

        fixture.remove()
        XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.url.deletingLastPathComponent().path))
    }
    #endif
}

private final class PlaylistCollageFixtureProtocol: URLProtocol {
    typealias Handler = @Sendable (URLRequest) -> (Int, String, Data)
    private static let lock = NSLock()
    private static var handlers: [String: Handler] = [:]

    static func register(token: String, handler: @escaping Handler) {
        lock.lock()
        handlers[token] = handler
        lock.unlock()
    }

    static func unregister(token: String) {
        lock.lock()
        handlers.removeValue(forKey: token)
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        guard let host = request.url?.host, host.hasSuffix(".invalid") else { return false }
        let token = String(host.dropLast(".invalid".count))
        lock.lock()
        let exists = handlers[token] != nil
        lock.unlock()
        return exists
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let host = request.url?.host else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let token = String(host.dropLast(".invalid".count))
        Self.lock.lock()
        let handler = Self.handlers[token]
        Self.lock.unlock()
        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.cancelled))
            return
        }
        let (status, mime, data) = handler(request)
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": mime, "Content-Length": "\(data.count)"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
