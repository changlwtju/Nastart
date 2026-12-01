import UIKit
import XCTest
@testable import Nastart

final class AudioLyricsTests: XCTestCase {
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
        let result = await LRCLIBClient(cache: AudioLyricsCache(file: nil), session: session).lyrics(for: try makeQuery())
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
