import XCTest
import AVFoundation
import Combine
@testable import KSPlayer
import Network
@testable import NetworkMedia
import SwiftUI
import UIKit
@testable import NastartTV

#if targetEnvironment(simulator)
final class TVHLSPlaybackEvidenceTests: XCTestCase {
    @MainActor func testInstalledTranscodeWithNoSupplyRenegotiatesFromResumePoint() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let good = environment["NASTART_TV_HLS_EVIDENCE_FIXTURE"].flatMap(URL.init(string:)),
              let stalled = environment["NASTART_TV_HLS_STALLED_FIXTURE"].flatMap(URL.init(string:)) else {
            throw XCTSkip("Requires the suspended local HLS request")
        }
        XCTAssertEqual(good.host, "127.0.0.1")
        XCTAssertEqual(stalled.host, "127.0.0.1")
        let start = 6.0
        var retryPositions: [Double] = []
        func resource(_ url: URL, _ position: Double) -> TVPlaybackSourceAdapter.Resource {
            .init(url: url, origin: url, kind: .jellyfin, identity: "startup-watchdog-fixture",
                start: position, duration: 20,
                serverRoute: .init(url: url, sourceID: "fixture", playSessionID: nil, playMethod: "Transcode"),
                weakLinkRendition: true)
        }
        let session = TVUnifiedPlaybackSession(source: .init(title: "Fixture",
            load: { resource(stalled, start) }, weakLinkTranscode: { position, _ in
                retryPositions.append(position)
                return resource(good, position)
            }))
        defer { session.stop() }
        await session.prepare()
        let deadline = ProcessInfo.processInfo.systemUptime + 39
        while retryPositions.isEmpty || session.loading || session.controls.seconds < start + 0.25 {
            guard ProcessInfo.processInfo.systemUptime < deadline else { break }
            try await Task.sleep(for: .milliseconds(200))
        }
        XCTAssertEqual(retryPositions, [start])
        XCTAssertNil(session.error)
        XCTAssertFalse(session.loading)
        XCTAssertGreaterThanOrEqual(session.controls.seconds, start + 0.25)
    }

    @MainActor func testAVRenditionWritesSupplyAndBufferEvidence() async throws {
        guard let fixture = ProcessInfo.processInfo.environment["NASTART_TV_HLS_EVIDENCE_FIXTURE"] else {
            throw XCTSkip("Requires the local synthetic HLS fixture")
        }
        let url = try XCTUnwrap(URL(string: fixture))
        guard url.host == "127.0.0.1" else { return XCTFail("Expected a loopback media fixture") }
        let intent = PlaybackIntent(sourceKind: .jellyfin, contentKind: .video,
            itemIdentity: PlaybackItemIdentity(sourceKind: .jellyfin), displayTitle: "Fixture", directURL: url)
        let plan = PlaybackPlanningPolicy.makePlan(intent: intent, url: url, duration: 20)
        XCTAssertEqual(plan.enginePolicy, .systemAVPlayer)
        let controls = TVUnifiedPlaybackControls()
        controls.configure(plan, source: .init(url: url, origin: url, kind: .jellyfin, identity: "fixture",
            serverRoute: .init(url: url, sourceID: "fixture", playSessionID: nil, playMethod: "Transcode")))
        defer { controls.stop() }
        controls.record("fixtureRenditionStarted", immediate: true)
        let evidence = try FileManager.default.url(for: .cachesDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
            .appendingPathComponent(TVPlaybackEvidence.filename)
        var sessionLines: [Substring] = []
        var restoredIntent = false
        for _ in 0..<20 {
            if !restoredIntent, controls.player?.currentItem?.status == .readyToPlay {
                controls.av.restorePlaybackIntent()
                restoredIntent = true
            }
            _ = controls.sampleNetworkReserve()
            try await Task.sleep(nanoseconds: 500_000_000)
            let log = try? String(contentsOf: evidence, encoding: .utf8)
            let lines = log?.split(separator: "\n") ?? []
            if let marker = lines.last(where: { $0.contains("fixtureRenditionStarted") }),
               let session = marker.split(separator: " ").first {
                sessionLines = lines.filter { $0.hasPrefix(String(session) + " ") }
            }
            if sessionLines.contains(where: { $0.contains("transcodeRenditionObserved") })
                && sessionLines.contains(where: { $0.contains("supplySample") && $0.contains("buffering=0") }) { break }
        }
        XCTAssertTrue(sessionLines.contains { $0.contains("bufferTransition") && $0.contains("bufferedAheadSeconds=") })
        XCTAssertTrue(sessionLines.contains { $0.contains("supplySample") && $0.contains("bodyDeltaBytes=") })
        XCTAssertTrue(sessionLines.contains { $0.contains("bufferTransition") && $0.contains("buffering=0") })
        XCTAssertGreaterThan(controls.seconds, 0)
        XCTAssertTrue(sessionLines.contains {
            $0.contains("transcodeRenditionObserved") && $0.contains("transcoded=1")
                && $0.contains("width=320") && $0.contains("height=180") && $0.contains("demandBps=350000")
        })
        XCTAssertFalse(sessionLines.contains { $0.contains("127.0.0.1") || $0.contains(".m3u8") })
    }
}
#endif

final class TVClientTests: XCTestCase {
    func testTranscodeStartupDeadlineRespectsSupplyAndPause() {
        var stalled = TVTranscodeStartupDeadline(installedAt: 100)
        XCTAssertFalse(stalled.expired(now: 125.9, wantsPlayback: true, receivedSupply: false))
        XCTAssertTrue(stalled.expired(now: 126, wantsPlayback: true, receivedSupply: false))

        var slow = TVTranscodeStartupDeadline(installedAt: 100)
        XCTAssertFalse(slow.expired(now: 123.2, wantsPlayback: true, receivedSupply: true))
        XCTAssertFalse(slow.expired(now: 137, wantsPlayback: true, receivedSupply: false))
        XCTAssertTrue(slow.expired(now: 145, wantsPlayback: true, receivedSupply: true))
        XCTAssertFalse(slow.expired(now: 170, wantsPlayback: false, receivedSupply: false))
        XCTAssertFalse(slow.expired(now: 174, wantsPlayback: true, receivedSupply: false))
    }

    func testPlaybackMenuReturnWindowRefreshesOnDismissal() {
        var window = TVPlaybackExitWindow()
        XCTAssertTrue(window.acceptsExit(at: 7))
        window.returned(at: 7)
        XCTAssertFalse(window.acceptsExit(at: 7.1))
        window.returned(at: 7.3)
        XCTAssertFalse(window.acceptsExit(at: 7.5))
        XCTAssertTrue(window.acceptsExit(at: 7.76))
    }

    func testReadAheadPacingSlicesDebtAndImmediatelyReleasesOnUrgentRead() {
        var pacer = KSReadAheadPacer()
        XCTAssertEqual(pacer.delay(bytes: 1_000_000, elapsed: 0.002, rate: 8_000_000), 0.025)
        XCTAssertEqual(pacer.delay(bytes: 0, elapsed: 0.002, rate: 8_000_000), 0.025)
        XCTAssertEqual(pacer.delay(bytes: 0, elapsed: 0.002, rate: nil), 0)
        XCTAssertEqual(pacer.delay(bytes: 0, elapsed: 0.002, rate: 8_000_000), 0)
        XCTAssertEqual(pacer.delay(bytes: 32_768, elapsed: 0.020, rate: 8_000_000), 0)
    }

    func testReserveWatermarksUseSupplyAndRTTWithHysteresis() {
        var reserve = PlaybackNetworkReserve()
        reserve.sample(now: 0, ahead: 0, supply: 30, demand: 50)
        reserve.sample(now: 3, ahead: 1, supply: 30, demand: 50)
        XCTAssertEqual(reserve.watermarks(base: 16), .init(high: 30, low: 24))
        reserve.sample(now: 10, ahead: 1, supply: nil, demand: 50, rttMilliseconds: 300)
        XCTAssertEqual(reserve.watermarks(base: 16), .init(high: 60, low: 48))
        for seconds in stride(from: 11.0, through: 61.0, by: 1) {
            reserve.sample(now: seconds, ahead: 12, supply: nil, demand: 50)
        }
        XCTAssertEqual(reserve.watermarks(base: 16), .init(high: 16, low: 8))
    }

    func testWeakLinkJellyfinNegotiatesCappedTranscodeOnly() throws {
        let client = client()
        let request = try client.playbackRequest("movie", weakLinkBitrate: 12_000_000)
        let data = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(body["StartTimeTicks"] as? Int, 0)
        XCTAssertEqual(body["MaxStreamingBitrate"] as? Int, 12_000_000)
        XCTAssertEqual(body["EnableDirectPlay"] as? Bool, false)
        XCTAssertEqual(body["AllowVideoStreamCopy"] as? Bool, false)
        let response = try info(#"[{"Id":"source","Container":"mp4","SupportsDirectPlay":true,"TranscodingUrl":"Videos/movie/master.m3u8"}]"#)
        XCTAssertEqual(try client.route(response, itemID: "movie", originalStream: true).playMethod, "DirectPlay")
        XCTAssertEqual(try client.route(response, itemID: "movie", transcodeOnly: true).playMethod, "Transcode")
    }

    func testWeakLinkRequestsDuringRepeatedOrSustainedLowReserve() {
        var repeated = PlaybackTVWeakLink()
        var trigger: PlaybackTVWeakLink.Trigger?
        for tick in 0...20 {
            let now = Double(tick) / 2
            let buffering = tick < 7 || tick >= 10
            trigger = repeated.sample(now: now, ahead: buffering ? 0.1 : 0.98,
                                      buffering: buffering, supply: 24_000_000, demand: 48_000_000)
            if trigger != nil { break }
        }
        XCTAssertEqual(trigger, .repeatedBuffering)
        XCTAssertEqual(repeated.transitions, 2)
        XCTAssertLessThan(repeated.lowSeconds, 10)

        var sustained = PlaybackTVWeakLink()
        for tick in 0..<15 {
            XCTAssertNil(sustained.sample(now: Double(tick) / 2, ahead: 0.1, buffering: true,
                                          supply: 10_000_000, demand: 48_000_000))
        }
        XCTAssertEqual(sustained.sample(now: 7.5, ahead: 0.1, buffering: true,
                                        supply: 10_000_000, demand: 48_000_000), .sustainedBuffering)
    }

    func testWeakLinkKeepsHealthyOriginalAndIgnoresBriefDipsAndGaps() {
        var monitor = PlaybackTVWeakLink()
        for tick in 0...180 {
            let dip = (30...32).contains(tick) || (100...101).contains(tick)
            XCTAssertNil(monitor.sample(now: Double(tick) / 2, ahead: dip ? 0.15 : 11.47,
                buffering: dip, supply: dip ? 12_000_000 : 24_000_000, demand: 25_400_000))
        }
        XCTAssertEqual(monitor.transitions, 0)
        XCTAssertNil(monitor.sample(now: 120, ahead: 0, buffering: true, supply: 0, demand: 25_000_000))
        XCTAssertEqual(monitor.bufferingSeconds, 0)
    }

    func testTVSubtitlePriorityAndLegacyOffMigration() throws {
        let tracks: [PlaybackDefaultSubtitlePolicy.Track] = [
            .init(index: 2, language: "eng"),
            .init(index: 3, language: "zho"),
            .init(index: 4, language: "fra", isDefault: true),
            .init(index: 5, language: "spa", isForced: true)
        ]
        func pick(_ candidates: [PlaybackDefaultSubtitlePolicy.Track], choice: Int? = nil, server: Int? = nil) -> Int? {
            TVPlaybackKSOptions.initialSubtitle(tracks: candidates, choice: choice, serverDefault: server,
                                                 preferredLanguages: ["zh-Hans", "en"])
        }
        XCTAssertEqual(pick(tracks, server: 3), 3)
        XCTAssertEqual(pick(tracks), 5)
        XCTAssertEqual(pick(Array(tracks.prefix(3))), 4)
        XCTAssertEqual(pick(Array(tracks.prefix(2))), 3)
        XCTAssertEqual(pick(Array(tracks.prefix(1))), 2)
        XCTAssertEqual(pick(tracks, choice: -1, server: 3), -1)
        XCTAssertEqual(pick(tracks, choice: 2, server: 3), 2)
        let data = Data(#"{"positionSeconds":12,"durationSeconds":60,"subtitlesDisabled":true,"updatedAt":0}"#.utf8)
        let prior = try JSONDecoder().decode(LocalPlaybackResumeStore.Entry.self, from: data)
        XCTAssertTrue(prior.subtitlesDisabled)
        XCTAssertNil(prior.tvSubtitleSelection)
        let suite = "tv-subtitles-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = LocalPlaybackResumeStore(defaults: defaults)
        store.save(key: "chosen", position: 12, duration: 600, audioTrackID: nil, subtitleTrackID: nil,
                   subtitlesDisabled: true, explicitTVSubtitleChoice: true)
        store.save(key: "unselected", position: 12, duration: 600, audioTrackID: nil, subtitleTrackID: nil,
                   subtitlesDisabled: nil)
        let reread = LocalPlaybackResumeStore(defaults: defaults)
        XCTAssertEqual(reread.entry(for: "chosen")?.tvSubtitleSelection, -1)
        XCTAssertNil(reread.entry(for: "unselected")?.tvSubtitleSelection)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(defaults.data(forKey: "playback.localResume.v1")))
            as? [String: [String: Any]])
        XCTAssertNil(json["unselected"]?["subtitlesDisabled"])
    }

    @MainActor func testAwaitedSourceChangeDoesNotReplaceAnInvalidatedTimeline() async throws {
        let requested = expectation(description: "candidate requested")
        let discarded = expectation(description: "candidate discarded")
        let originalReleased = expectation(description: "original released on exit")
        var continuation: CheckedContinuation<TVPlaybackSourceAdapter.Resource, Never>?
        let source = TVPlaybackSourceAdapter(title: "Offline fixture", load: {
            .init(url: URL(string: "https://fixture.example.test/original.mkv")!, origin: nil,
                kind: .jellyfin, identity: "original", release: { originalReleased.fulfill() })
        }, tracks: { _, _ in
            await withCheckedContinuation { continuation = $0; requested.fulfill() }
        })
        let session = TVUnifiedPlaybackSession(source: source)
        await session.prepare()
        let original = try XCTUnwrap(session.plan?.id)
        session.controls.av.onSelectSource?(.init(sourceID: "fixture", audioIndex: 1, subtitleIndex: -1))
        await fulfillment(of: [requested], timeout: 2)
        session.controls.ks.stop() // A reset, like a new seek, invalidates the timeline generation.
        continuation?.resume(returning: .init(url: URL(string: "https://fixture.example.test/candidate.mkv")!,
            origin: nil, kind: .jellyfin, identity: "candidate", release: { discarded.fulfill() }))
        await fulfillment(of: [discarded], timeout: 2)
        for _ in 0..<100 where session.switching { await Task.yield() }
        XCTAssertEqual(session.plan?.id, original)
        XCTAssertFalse(session.switching)
        XCTAssertNil(session.error, "a superseded candidate is not a playback failure")
        session.stop()
        await fulfillment(of: [originalReleased], timeout: 2)
    }

    @MainActor func testAllUnifiedSourcesUseOnePlanLifetimeAndReleaseOnceOnExit() async throws {
        for kind in [PlaybackSourceKind.jellyfin, .dsmFile, .webDAVFile] {
            let released = expectation(description: "release \(kind)")
            released.assertForOverFulfill = true
            let source = TVPlaybackSourceAdapter(title: "Offline fixture", load: {
                .init(url: URL(string: "https://fixture.example.test/movie.mkv")!,
                      origin: nil, kind: kind, identity: "fixture", release: { released.fulfill() })
            })
            let session = TVUnifiedPlaybackSession(source: source)
            await session.prepare()
            XCTAssertEqual(session.plan?.intent.sourceKind, kind)
            XCTAssertEqual(session.plan?.enginePolicy, .ksPlayer)
            session.stop(); session.stop()
            await fulfillment(of: [released], timeout: 2)
            XCTAssertNil(session.plan)
            XCTAssertNil(session.error)
        }
    }

    @MainActor func testUnifiedExitDiscardsNonCooperativeLateSourceWithoutMountingIt() async {
        let requested = expectation(description: "source requested")
        let released = expectation(description: "late source released")
        released.assertForOverFulfill = true
        var continuation: CheckedContinuation<TVPlaybackSourceAdapter.Resource, Never>?
        let source = TVPlaybackSourceAdapter(title: "Offline fixture", load: {
            await withCheckedContinuation { continuation = $0; requested.fulfill() }
        })
        let session = TVUnifiedPlaybackSession(source: source)
        let pending = Task { await session.prepare() }
        await fulfillment(of: [requested], timeout: 2)
        session.stop(); pending.cancel()
        continuation?.resume(returning: .init(url: URL(string: "https://fixture.example.test/movie.mkv")!,
            origin: nil, kind: .webDAVFile, identity: "fixture", release: {
                XCTAssertFalse(Task.isCancelled)
                released.fulfill()
            }))
        await pending.value
        await fulfillment(of: [released], timeout: 2)
        XCTAssertNil(session.plan)
        XCTAssertNil(session.error)
    }

    private func client() -> TVJellyfinClient {
        TVJellyfinClient(server: URL(string: "https://media.example.test/jellyfin")!,
            token: "fixture-token", userID: "user", deviceID: "tv-fixture")
    }
    private func info(_ sources: String) throws -> TVPlaybackInfo {
        try JSONDecoder().decode(TVPlaybackInfo.self,
            from: Data("{\"MediaSources\":\(sources),\"PlaySessionId\":\"own-session\"}".utf8))
    }
    func testMediaGridWrapsReadingOrderAndPreservesColumns() {
        XCTAssertEqual(TVMediaGridNavigation.target(from: 3, count: 10, columns: 4, direction: .right), 4)
        XCTAssertEqual(TVMediaGridNavigation.target(from: 4, count: 10, columns: 4, direction: .left), 3)
        for i in 0..<4 {
            XCTAssertEqual(TVMediaGridNavigation.target(from: i, count: 12, columns: 4, direction: .down), i + 4)
            XCTAssertEqual(TVMediaGridNavigation.target(from: i + 4, count: 12, columns: 4, direction: .up), i)
        }
        XCTAssertEqual(TVMediaGridNavigation.target(from: 7, count: 10, columns: 4, direction: .down), 9)
        XCTAssertNil(TVMediaGridNavigation.target(from: 9, count: 10, columns: 4, direction: .down))
        XCTAssertNil(TVMediaGridNavigation.target(from: 0, count: 10, columns: 4, direction: .up))
        XCTAssertNil(TVMediaGridNavigation.target(from: 0, count: 0, columns: 4, direction: .right))
        XCTAssertNil(TVMediaGridNavigation.target(from: -1, count: 10, columns: 4, direction: .right))
        XCTAssertNil(TVMediaGridNavigation.target(from: 0, count: 10, columns: 0, direction: .right))
    }

    func testDetailFactsDecodeSourceStreamsAndOmitAbsentMetadata() throws {
        let json = #"{"Id":"movie","Name":"Movie","MediaSources":[{"MediaStreams":[{"Type":"Video","Height":2160,"Codec":"hevc","VideoRangeType":"HDR10"},{"Type":"Audio","Codec":"eac3","Channels":6}]}]}"#
        let item = try JSONDecoder().decode(TVMediaItem.self, from: Data(json.utf8))
        XCTAssertEqual(item.videoDescription, "4K · H.265 · HDR")
        XCTAssertEqual(item.audioDescription, "E-AC3 · 5.1")
        let missing = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"series","Name":"Series"}"#.utf8))
        XCTAssertNil(missing.videoDescription)
        XCTAssertNil(missing.audioDescription)
        let sparse = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"m","Name":"M","MediaStreams":[{"Type":"Audio","DisplayTitle":"Source audio"}]}"#.utf8))
        XCTAssertEqual(sparse.audioDescription, "Source audio")
        XCTAssertNil(sparse.videoDescription)
    }

    func testOverviewFoldingUsesActualWidthAndSubstantialSavedLines() {
        let medium = String(repeating: "这是影片简介，", count: 20)
        XCTAssertFalse(TVOverviewLayout.shouldCollapse(medium, width: 1500))
        XCTAssertTrue(TVOverviewLayout.shouldCollapse(String(repeating: medium, count: 5), width: 1500))
        XCTAssertTrue(TVOverviewLayout.shouldCollapse(medium, width: 350))
        XCTAssertFalse(TVOverviewLayout.shouldCollapse(medium, width: 0))
    }

    func testLivePreviewHighlightOffsetBounds() {
        XCTAssertNil(MediaLivePreviewSource.highlightStartSeconds(forDuration: 90))
        XCTAssertNil(MediaLivePreviewSource.highlightStartSeconds(forDuration: .nan))
        XCTAssertEqual(MediaLivePreviewSource.highlightStartSeconds(forDuration: 120), 30)
        XCTAssertEqual(MediaLivePreviewSource.highlightStartSeconds(forDuration: 9000), 900)
    }

    func testServerValidationPreservesReverseProxyMount() throws {
        XCTAssertEqual(try TVJellyfinClient.serverURL(" https://media.example.test/jellyfin/ ").absoluteString,
                       "https://media.example.test/jellyfin")
        XCTAssertEqual(client().endpoint(["Users", "user", "Views"]).path, "/jellyfin/Users/user/Views")
        for invalid in ["media.example.test", "file:///tmp/a", "https://user:secret@media.example.test", "https://media.example.test?token=secret", "https://media.example.test/#a"] {
            XCTAssertThrowsError(try TVJellyfinClient.serverURL(invalid))
        }
    }
    func testLoginAndAPIKeepCredentialsInHeadersOrBody() throws {
        let request = try client().request(["Users", "AuthenticateByName"], method: "POST",
            body: ["Username": "name", "Pw": "private-password"])
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Authorization")?.contains("Token=\"fixture-token\"") == true)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: String])
        XCTAssertEqual(body["Pw"], "private-password")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Authorization")?.contains("Nastart TV") == true)
    }
    func testPlaybackWireRequestLimitsActualEncoderDimensions() throws {
        let request = try client().playbackRequest("movie")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["StartTimeTicks"] as? Int, 0)
        XCTAssertEqual(body["EnableTranscoding"] as? Bool, true)
        XCTAssertEqual(body["MaxStreamingBitrate"] as? Int, 20_000_000)
        let profile = try XCTUnwrap(body["DeviceProfile"] as? [String: Any])
        let codec = try XCTUnwrap((profile["CodecProfiles"] as? [[String: Any]])?.first)
        let conditions = try XCTUnwrap(codec["Conditions"] as? [[String: Any]])
        XCTAssertEqual(conditions.map { $0["Value"] as? String }, ["1920", "1080"])
        XCTAssertTrue(conditions.allSatisfy { $0["IsRequired"] as? Bool == true })
    }
    func testUnifiedOriginalMKVUsesSharedKSPlanAndKeepsServerSession() async throws {
        let data = try info(#"[{"Id":"source","Container":"mkv","SupportsDirectPlay":false,"TranscodingUrl":"Videos/movie/master.m3u8"}]"#)
        let route = try client().route(data, itemID: "movie", originalStream: true)
        XCTAssertEqual(route.playMethod, "DirectPlay")
        XCTAssertEqual(route.playSessionID, "own-session")
        XCTAssertEqual(route.url.path, "/jellyfin/Videos/movie/stream.mkv")
        let intent = PlaybackIntent(sourceKind: .jellyfin, itemIdentity: PlaybackItemIdentity(sourceKind: .jellyfin), displayTitle: "Fixture", directURL: route.url)
        let plan = try await URLPlaybackSourceResolver(sourceKind: .jellyfin).resolve(intent)
        XCTAssertEqual(plan.enginePolicy, .ksPlayer)
    }
    func testUnifiedCompatibilityHLSUsesSharedAVPlanAndPreservesResumeTimeline() async throws {
        let data = try info(#"[{"Id":"source","Container":"mkv","TranscodingUrl":"Videos/movie/master.m3u8"}]"#)
        let route = try client().route(data, itemID: "movie")
        let intent = PlaybackIntent(sourceKind: .jellyfin, itemIdentity: PlaybackItemIdentity(sourceKind: .jellyfin), displayTitle: "Fixture", directURL: route.url, preferredStartTime: 125)
        let plan = try await URLPlaybackSourceResolver(sourceKind: .jellyfin).resolve(intent)
        XCTAssertEqual(plan.enginePolicy, .systemAVPlayer)
        XCTAssertEqual(plan.timeline.startTime, 125)
    }
    func testUnifiedOriginalDoesNotTreatDiscImagesAsDirectContainers() throws {
        let data = try info(#"[{"Id":"source","Container":"iso"}]"#)
        XCTAssertThrowsError(try client().route(data, itemID: "movie", originalStream: true))
    }
    func testJellyfinOriginalRecognizesISOPathWithoutTrustingContainerOrAnotherVersion() throws {
        for sources in [
            #"[{"Id":"disc","Path":"/media/Disc.ISO","TranscodingUrl":"/Videos/movie/master.m3u8"}]"#,
            #"[{"Id":"disc","Path":"/media/Disc.iso","Container":"ts","TranscodingUrl":"/Videos/movie/master.m3u8"}]"#
        ] {
            let data = try info(sources)
            let route = try client().route(data, itemID: "movie", originalStream: true, allowDiscImage: true)
            XCTAssertEqual(route.playMethod, "DirectPlay")
            XCTAssertEqual(route.url.path, "/jellyfin/Videos/movie/stream.iso")
            XCTAssertEqual(try client().route(data, itemID: "movie", originalStream: true).playMethod, "Transcode")
        }
        let hints = try JSONDecoder().decode([TVDetailSource].self, from: Data(#"[{"Id":"disc","Path":"/media/Disc.iso"}]"#.utf8))
        let movie = try info(#"[{"Id":"regular","Container":"mkv"},{"Id":"disc"}]"#)
        XCTAssertEqual(try client().route(movie, itemID: "movie", originalStream: true,
            allowDiscImage: true, discImageHints: hints).url.pathExtension, "mkv")
        let disc = try info(#"[{"Id":"disc","Container":"ts"}]"#)
        XCTAssertEqual(try client().route(disc, itemID: "movie", originalStream: true,
            allowDiscImage: true, discImageHints: hints).url.pathExtension, "iso")
    }
    func testUnifiedNetworkCapabilityKeepsActualOriginSeparate() async throws {
        let local = URL(string: "http://127.0.0.1:12345/private-capability/movie.mkv")!
        let origin = URL(string: "https://nas.example.test:5006/video")!
        let intent = PlaybackIntent(sourceKind: .webDAVFile, itemIdentity: PlaybackItemIdentity(sourceKind: .webDAVFile), displayTitle: "Fixture", directURL: local)
        let plan = try await URLPlaybackSourceResolver(sourceKind: .webDAVFile, originURL: origin).resolve(intent)
        XCTAssertEqual(plan.primaryRoute.url, local)
        XCTAssertEqual(plan.primaryRoute.originURL, origin)
        XCTAssertEqual(plan.enginePolicy, .ksPlayer)
    }
    @MainActor func testUnifiedKSRestorationKeepsPausedRateAndMuteIntentBeforeReady() {
        let controls = TVKSPlaybackControls()
        controls.restoreIntent(playing: false, muted: true, rate: 1.5, fillsScreen: true)
        XCTAssertFalse(controls.playing)
        XCTAssertTrue(controls.muted)
        XCTAssertEqual(controls.rate, 1.5)
        XCTAssertTrue(controls.fillsScreen)
        controls.stop()
    }

    func testMKVUsesNegotiatedHLSWithoutProbingOriginalOrGuessingFormat() throws {
        let data = try info("[{\"Id\":\"source\",\"SupportsDirectPlay\":true,\"Container\":\"mkv\",\"TranscodingUrl\":\"Videos/movie/master.m3u8?PlaySessionId=own-session\"}]")
        let route = try client().route(data, itemID: "movie")
        XCTAssertEqual(route.url.path, "/jellyfin/Videos/movie/master.m3u8")
        XCTAssertEqual(route.playMethod, "Transcode")
        XCTAssertEqual(route.playSessionID, "own-session")
        XCTAssertEqual(URLComponents(url: route.url, resolvingAgainstBaseURL: false)?.queryItems?.filter { $0.name == "api_key" }.count, 1)
    }
    func testSupportedMP4RetainsAuthenticatedOriginal() throws {
        let data = try info("[{\"Id\":\"source\",\"SupportsDirectPlay\":true,\"Container\":\"mp4\",\"TranscodingUrl\":\"Videos/movie/master.m3u8\"}]")
        let route = try client().route(data, itemID: "movie")
        XCTAssertEqual(route.playMethod, "DirectPlay")
        XCTAssertEqual(route.url.path, "/jellyfin/Videos/movie/stream.mp4")
        XCTAssertEqual(route.sourceID, "source")
    }
    func testMediaURLRejectsForeignOriginAndDoesNotDuplicateToken() throws {
        for value in ["https://other.example.test/video.m3u8", "http://media.example.test/video.m3u8", "https://media.example.test:444/video.m3u8", "https://user:secret@media.example.test/video.m3u8", "//other.example.test/video.m3u8"] {
            XCTAssertThrowsError(try client().mediaURL(value))
        }
        let url = try client().mediaURL("/jellyfin/Videos/m/master.m3u8?api_key=existing")
        let tokens = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.filter { $0.name == "api_key" }
        XCTAssertEqual(tokens?.count, 1)
        XCTAssertEqual(tokens?.first?.value, "existing")
    }
    func testNoPlayableSourceIsAnExplicitFailure() throws {
        let empty = try info("[]")
        XCTAssertThrowsError(try client().route(empty, itemID: "movie"))
        let mkv = try info("[{\"Id\":\"source\",\"SupportsDirectPlay\":true,\"Container\":\"mkv\"}]")
        XCTAssertThrowsError(try client().route(mkv, itemID: "movie"))
    }
    func testAudioUsesAudioEndpointAndNegotiatedSessionRatherThanVideoEndpoint() throws {
        let data = try info("[{\"Id\":\"song-source\",\"SupportsDirectPlay\":true,\"Container\":\"flac\"}]")
        let route = try client().route(data, itemID: "song", isAudio: true)
        XCTAssertEqual(route.url.path, "/jellyfin/Audio/song/stream.flac")
        XCTAssertEqual(route.playMethod, "DirectPlay")
        let query = URLComponents(url: route.url, resolvingAgainstBaseURL: false)!.queryItems!
        XCTAssertEqual(query.first { $0.name == "PlaySessionId" }?.value, "own-session")
        XCTAssertEqual(query.first { $0.name == "DeviceId" }?.value, "tv-fixture")
        let album = try JSONDecoder().decode(TVMediaItem.self, from: Data("{\"Id\":\"album\",\"Name\":\"Album\",\"Type\":\"MusicAlbum\"}".utf8))
        XCTAssertTrue(album.isFolder)
    }
    func testSourceCatalogKeepsSparseOriginalIndicesAndExternalIdentity() throws {
        let data = try info(#"[{"Id":"source","Container":"mkv","TranscodingUrl":"Videos/movie/master.m3u8?AudioStreamIndex=7&SubtitleStreamIndex=31","DefaultAudioStreamIndex":7,"DefaultSubtitleStreamIndex":31,"MediaStreams":[{"Index":0,"Type":"Video"},{"Index":7,"Type":"Audio","DisplayTitle":"原声 DTS"},{"Index":12,"Type":"Audio","Language":"zho","Codec":"aac"},{"Index":31,"Type":"Subtitle","Language":"zho","Codec":"srt","IsExternal":true}]}]"#)
        let route = try client().route(data, itemID: "movie")
        XCTAssertEqual(route.tracks.map(\.Index), [7, 12, 31])
        XCTAssertEqual(route.audioIndex, 7); XCTAssertEqual(route.subtitleIndex, 31)
        XCTAssertEqual(route.tracks.last?.name, "zho · SRT · 外置")
        XCTAssertFalse(TVSourceSelection(sourceID: "source", audioIndex: 1, subtitleIndex: 31).isValid(in: route))
        XCTAssertFalse(TVSourceSelection(sourceID: "other", audioIndex: 7, subtitleIndex: -1).isValid(in: route))
    }
    func testExplicitSourceSelectionPinsWireIndicesAndKeepsAbsoluteTimeline() throws {
        let selection = TVSourceSelection(sourceID: "source", audioIndex: 12, subtitleIndex: 31)
        let request = try client().playbackRequest("movie", selection: selection)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["MediaSourceId"] as? String, "source")
        XCTAssertEqual(body["AudioStreamIndex"] as? Int, 12)
        XCTAssertEqual(body["SubtitleStreamIndex"] as? Int, 31)
        XCTAssertEqual(body["EnableDirectPlay"] as? Bool, false)
        XCTAssertEqual(body["EnableDirectStream"] as? Bool, false)
        XCTAssertEqual(body["StartTimeTicks"] as? Int, 0)
        let data = try info(#"[{"Id":"source","SupportsDirectPlay":true,"Container":"mp4","TranscodingUrl":"Videos/movie/master.m3u8?AudioStreamIndex=12&SubtitleStreamIndex=31","MediaStreams":[{"Index":12,"Type":"Audio"},{"Index":31,"Type":"Subtitle"}]}]"#)
        let route = try client().route(data, itemID: "movie", selection: selection)
        XCTAssertEqual(route.playMethod, "Transcode", "A static MP4 cannot apply source stream indices")
        XCTAssertEqual(route.audioIndex, 12); XCTAssertEqual(route.subtitleIndex, 31)
    }
    func testSubtitleOffAcceptsServerOmissionButRejectsConflictingOrDuplicateIndices() throws {
        let selection = TVSourceSelection(sourceID: "source", audioIndex: 7, subtitleIndex: -1)
        func source(_ query: String) throws -> TVPlaybackInfo {
            try info("[{\"Id\":\"source\",\"TranscodingUrl\":\"Videos/movie/master.m3u8?\(query)\",\"MediaStreams\":[{\"Index\":7,\"Type\":\"Audio\"},{\"Index\":31,\"Type\":\"Subtitle\"}]}]")
        }
        let off = try client().route(source("AudioStreamIndex=7"), itemID: "movie", selection: selection)
        XCTAssertEqual(off.subtitleIndex, -1)
        XCTAssertEqual(URLComponents(url: off.url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "SubtitleStreamIndex" }?.value, "-1")
        for query in ["AudioStreamIndex=7&SubtitleStreamIndex=31", "AudioStreamIndex=12", "AudioStreamIndex=7&AudioStreamIndex=12", "AudioStreamIndex=7&SubtitleStreamIndex=-1&SubtitleStreamIndex=-1"] {
            XCTAssertThrowsError(try client().route(source(query), itemID: "movie", selection: selection))
        }
    }
    func testSelectionRejectsMissingCatalogAndDifferentMediaVersion() throws {
        let selection = TVSourceSelection(sourceID: "source", audioIndex: 7, subtitleIndex: 31)
        for json in [#"[{"Id":"other","TranscodingUrl":"Videos/movie/master.m3u8?AudioStreamIndex=7&SubtitleStreamIndex=31"}]"#,
                     #"[{"Id":"source","TranscodingUrl":"Videos/movie/master.m3u8?AudioStreamIndex=7&SubtitleStreamIndex=31"}]"#,
                     #"[{"Id":"source","Container":"mp4","SupportsDirectPlay":true}]"#] {
            XCTAssertThrowsError(try client().route(info(json), itemID: "movie", selection: selection))
        }
    }
    func testFolderAndResumeDecodeUseAbsoluteTicks() throws {
        let data = Data("{\"Id\":\"series\",\"Name\":\"剧集\",\"Type\":\"Series\",\"UserData\":{\"PlaybackPositionTicks\":1230000000}}".utf8)
        let item = try JSONDecoder().decode(TVMediaItem.self, from: data)
        XCTAssertTrue(item.isFolder)
        XCTAssertEqual(item.resumeSeconds, 123)
    }
}

/// Public discovery deliberately owns a separate transport. Inject its fixture
/// explicitly rather than expecting the authenticated DSM session stub to leak
/// into the production anonymous probe.
private struct TVPublicProbeFixture: PublicMediaServiceTransport {
    let session: URLSession
    func send(_ request: URLRequest) async throws -> PublicMediaServiceResponse {
        let (data, response) = try await session.data(for: request)
        return PublicMediaServiceResponse(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0, data: data)
    }
}

private final class TVDSMStub: URLProtocol {
    static var reply: ((URLRequest) throws -> [String: Any])?
    static var status: ((URLRequest) -> Int)?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let object = try Self.reply!(request)
            let data = try JSONSerialization.data(withJSONObject: object)
            let status = Self.status?(request) ?? 200
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}

final class TVJellyfinLibraryRoutingTests: XCTestCase {
    override func tearDown() {
        TVDSMStub.reply = nil
        TVDSMStub.status = nil
        super.tearDown()
    }

    private func fixture() -> TVJellyfinClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [TVDSMStub.self]
        return TVJellyfinClient(server: URL(string: "https://media.example.test/jellyfin")!,
            token: "fixture-token", userID: "viewer", deviceID: "fixture-tv",
            session: URLSession(configuration: configuration))
    }

    func testCurrentLibraryRoutePreservesMountUserAndToken() async throws {
        let client = fixture(); defer { client.session.invalidateAndCancel() }
        TVDSMStub.reply = { request in
            let url = try XCTUnwrap(request.url)
            XCTAssertEqual(url.path, "/jellyfin/UserViews")
            XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
                           [URLQueryItem(name: "UserId", value: "viewer")])
            XCTAssertTrue(request.value(forHTTPHeaderField: "Authorization")?.contains("Token=\"fixture-token\"") == true)
            return ["Items": [["Id": "movie-lib", "Name": "Movies"]]]
        }
        let libraries = try await client.libraries()
        XCTAssertEqual(libraries.first?.Id, "movie-lib")
    }

    func testModernAuthorizationWorksWhenLegacyHeadersAreIgnored() async throws {
        let client = fixture(); defer { client.session.invalidateAndCancel() }
        var paths: [String] = []
        TVDSMStub.reply = { request in
            paths.append(try XCTUnwrap(request.url?.lastPathComponent))
            return ["Items": [["Id": "movie-lib", "Name": "Movies"]]]
        }
        TVDSMStub.status = { request in
            request.value(forHTTPHeaderField: "Authorization")?.contains("Token=\"fixture-token\"") == true ? 200 : 401
        }
        let libraries = try await client.libraries()
        XCTAssertEqual(libraries.count, 1)
        _ = try await client.homeItems(resuming: true)
        _ = try await client.homeItems(resuming: false)
        XCTAssertEqual(paths, ["UserViews", "Resume", "Items"])
    }

    func testRejectedTokenThenLoginUsesNewTokenOnAllHomeRequests() async throws {
        let old = fixture(); defer { old.session.invalidateAndCancel() }
        var paths: [String] = []
        TVDSMStub.reply = { request in
            let leaf = try XCTUnwrap(request.url?.lastPathComponent)
            paths.append(leaf)
            if leaf == "AuthenticateByName" {
                return ["AccessToken": "refreshed", "User": ["Id": "viewer", "Name": "Viewer"]]
            }
            return ["Items": [["Id": "library", "Name": "Movies"]]]
        }
        TVDSMStub.status = { request in
            request.url?.lastPathComponent == "AuthenticateByName" || request.value(forHTTPHeaderField: "Authorization")?.contains("Token=\"refreshed\"") == true ? 200 : 401
        }
        do { _ = try await old.libraries(); XCTFail("Old token must be rejected") }
        catch TVClientError.http(401) { }
        let account = try await old.login(user: "Viewer", password: "fixture-password")
        let renewed = TVJellyfinClient(server: account.server, token: account.token, userID: account.userID,
                                      deviceID: old.deviceID, session: old.session)
        _ = try await renewed.libraries()
        _ = try await renewed.homeItems(resuming: true)
        _ = try await renewed.homeItems(resuming: false)
        XCTAssertEqual(paths, ["UserViews", "AuthenticateByName", "UserViews", "Resume", "Items"])
    }

    func testUnauthenticatedLoginDoesNotSendTokenParameter() throws {
        let client = TVJellyfinClient(server: URL(string: "https://fixture.test")!, deviceID: "tv")
        XCTAssertFalse(try client.request(["Users", "AuthenticateByName"]).value(forHTTPHeaderField: "Authorization")!.contains("Token="))
    }

    func testUnsupportedRouteFallsBackButUnauthorizedDoesNot() async throws {
        let client = fixture(); defer { client.session.invalidateAndCancel() }
        var paths: [String] = []
        TVDSMStub.reply = { request in
            paths.append(try XCTUnwrap(request.url?.path))
            return ["Items": []]
        }
        TVDSMStub.status = { $0.url?.lastPathComponent == "UserViews" ? 404 : 200 }
        _ = try await client.libraries()
        XCTAssertEqual(paths, ["/jellyfin/UserViews", "/jellyfin/Users/viewer/Views"])
        paths.removeAll()
        TVDSMStub.status = { _ in 401 }
        do {
            _ = try await client.libraries()
            XCTFail("401 should reach the session renewal layer")
        } catch TVClientError.http(401) {
            XCTAssertEqual(paths, ["/jellyfin/UserViews"])
        }
    }
}

final class TVSourceProtocolTests: XCTestCase {
    override func tearDown() { TVDSMStub.reply = nil; super.tearDown() }
    @MainActor func testJellyfinISOIndexFailureReleasesSessionWithoutRequestingHLS() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [TVDSMStub.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        var requests: [String] = []
        TVDSMStub.reply = { request in
            let path = request.url?.path ?? ""
            requests.append(path)
            if path.hasSuffix("PlaybackInfo") {
                return ["PlaySessionId": "disc-session", "MediaSources": [["Id": "disc", "Path": "/media/Disc.iso",
                    "TranscodingUrl": "/Videos/movie/master.m3u8"]]]
            }
            XCTAssertEqual(request.httpMethod, "DELETE")
            return [:]
        }
        let client = TVJellyfinClient(server: URL(string: "https://fixture.test")!, deviceID: "tv-fixture", session: session)
        let item = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"movie","Name":"Disc"}"#.utf8))
        let adapter = TVPlaybackSourceAdapter.jellyfin(client: client, item: item, resume: false) { url in
            XCTAssertEqual(url.pathExtension, "iso")
            throw ISOPlaybackError.rangeUnsupported
        }
        do {
            _ = try await adapter.load()
            XCTFail("An unreadable ISO must fail instead of transcoding")
        } catch { XCTAssertEqual(error as? ISOPlaybackError, .rangeUnsupported) }
        XCTAssertEqual(requests, ["/Items/movie/PlaybackInfo", "/Videos/ActiveEncodings"])
    }
    func testRejectedCandidateCleansOnlyItsNegotiatedSession() async throws {
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [TVDSMStub.self]
        let session = URLSession(configuration: config); defer { session.invalidateAndCancel() }
        var paths: [String] = []
        TVDSMStub.reply = { request in
            paths.append(request.url!.path)
            if request.url!.path.hasSuffix("PlaybackInfo") {
                return ["PlaySessionId": "candidate-only", "MediaSources": [["Id": "different-version", "TranscodingUrl": "Videos/movie/master.m3u8"]]]
            }
            XCTAssertEqual(request.httpMethod, "DELETE")
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!
            XCTAssertEqual(query.first { $0.name == "playSessionId" }?.value, "candidate-only")
            XCTAssertEqual(query.first { $0.name == "deviceId" }?.value, "tv-fixture")
            return [:]
        }
        let client = TVJellyfinClient(server: URL(string: "https://fixture.test")!, deviceID: "tv-fixture", session: session)
        do {
            _ = try await client.prepare("movie", selection: .init(sourceID: "committed-version", audioIndex: 12, subtitleIndex: -1))
            XCTFail("A different source must not replace current playback")
        } catch TVClientError.noPlayableSource { }
        XCTAssertEqual(paths, ["/Items/movie/PlaybackInfo", "/Videos/ActiveEncodings"])
    }
}

final class TVDSMClientTests: XCTestCase {
    private let server = URL(string: "https://nas.example.test:5001")!
    private var apis: [String: TVDSMAPI] {
        ["SYNO.API.Auth": TVDSMAPI(path: "auth.cgi", minVersion: 1, maxVersion: 7),
         "SYNO.FileStation.List": TVDSMAPI(path: "FileStation/list.cgi", minVersion: 1, maxVersion: 2),
         "SYNO.FileStation.Download": TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 2)]
    }
    private var account: TVNASAccount { TVNASAccount(server: server, user: "fixture", sid: "fixture-sid", apis: apis) }
    private func stubSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [TVDSMStub.self]
        return URLSession(configuration: config)
    }
    private func form(_ request: URLRequest) throws -> [String: String] {
        var data = request.httpBody
        if data == nil, let stream = request.httpBodyStream {
            stream.open(); defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 1024), body = Data()
            while stream.hasBytesAvailable { let n = stream.read(&buffer, maxLength: buffer.count); if n <= 0 { break }; body.append(buffer, count: n) }
            data = body
        }
        let body = try XCTUnwrap(String(data: try XCTUnwrap(data), encoding: .utf8))
        let query = try XCTUnwrap(URLComponents(string: "https://form.test/?" + body.replacingOccurrences(of: "+", with: "%20"))?.queryItems)
        return Dictionary(query.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, b in b })
    }
    override func tearDown() { TVDSMStub.reply = nil; super.tearDown() }
    func testResourceSnapshotAggregatesVolumesWithoutCountingRAIDTwice() {
        var snapshot = TVNASStatusSnapshot()
        snapshot.apply(storage: ["volumes": [["size": ["total": "1000", "used": "250"]], ["size": ["total": 3000, "free": 1500]]],
            "disks": [["total": 999999, "used": 99999]]])
        XCTAssertEqual(snapshot.storageTotal, 4000); XCTAssertEqual(snapshot.storageUsed, 1750)
        XCTAssertEqual(snapshot.storage ?? -1, 43.75, accuracy: 0.001)
        var missing = TVNASStatusSnapshot(); missing.apply(storage: ["volumes": [["size": ["total": 100, "used": 101]]]])
        XCTAssertNil(missing.storage); XCTAssertNil(missing.storageTotal)

        var multi = TVNASStatusSnapshot()
        multi.apply(storage: [
            "volumes": [
                ["id": "volume_2", "size": ["total": 20_000, "used": 4_200]],
                ["id": "volume_1", "size": ["total": 7_700, "used": 462]],
            ]
        ])
        XCTAssertEqual(multi.storageTotal, 7_700)
        XCTAssertEqual(multi.storageUsed, 462)
        XCTAssertEqual(multi.storage ?? -1, 6.0, accuracy: 0.001)
        XCTAssertEqual(multi.storageUsedRatio ?? -1, 0.06, accuracy: 0.0001)
    }
    func testUptimeUsesNASReportedDurationAndMissingMetricsRemainUnknown() {
        XCTAssertEqual(TVNASStatusSnapshot.uptime(90061), 1501)
        XCTAssertEqual(TVNASStatusSnapshot.uptime("02:01:02:03"), 2942)
        XCTAssertEqual(TVNASStatusSnapshot.uptime("49:02:03"), 2942)
        XCTAssertNil(TVNASStatusSnapshot.uptime("unknown"))
        var value = TVNASStatusSnapshot(); value.apply(system: ["uptime": "01:02:03", "temperature": 42], utilization: [:])
        XCTAssertNil(value.cpu); XCTAssertNil(value.memory); XCTAssertNil(value.storage)
        XCTAssertEqual(value.uptimeMinutes, 62); XCTAssertEqual(value.temperature, 42)
    }
    func testExistingSessionDiscoversStorageAPIAndNeverMovesSIDToURL() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }; var calls = 0
        TVDSMStub.reply = { [self] request in
            calls += 1; XCTAssertNil(request.url?.query); XCTAssertEqual(request.url?.host, server.host)
            let body = try form(request)
            if calls == 1 {
                XCTAssertEqual(body["query"], "SYNO.Storage.CGI.Storage"); XCTAssertNil(body["_sid"])
                return ["success": true, "data": ["SYNO.Storage.CGI.Storage": ["path": "storage/info.cgi", "minVersion": 1, "maxVersion": 1]]]
            }
            XCTAssertEqual(request.url?.path, "/webapi/storage/info.cgi")
            XCTAssertEqual(body["_sid"], "fixture-sid"); XCTAssertEqual(body["method"], "load_info")
            return ["success": true, "data": ["volumes": []]]
        }
        _ = try await TVDSMClient(account: account, session: session).readDiscovered("SYNO.Storage.CGI.Storage", method: "load_info")
        XCTAssertEqual(calls, 2)
    }
    func testOlderLocalTaskDecodesWithoutLosingItsCompletionState() throws {
        let original = TVTaskRecord(title: "Existing", due: Date(timeIntervalSince1970: 100))
        let data = try JSONEncoder().encode(original)
        let restored = try JSONDecoder().decode(TVTaskRecord.self, from: data)
        XCTAssertEqual(restored.id, original.id); XCTAssertEqual(restored.title, "Existing")
        XCTAssertNil(restored.kind); XCTAssertNil(restored.target); XCTAssertNil(restored.createdAt)
    }
    func testLoginDiscoversAuthPathAndKeepsPasswordAndOTPOutOfURL() async throws {
        let direct = try TVDSMClient(server: server).request(path: "auth.cgi", values: [.init(name: "passwd", value: "p+a&ss=中")])
        XCTAssertTrue(String(data: try XCTUnwrap(direct.httpBody), encoding: .utf8)!.contains("%2B"))
        let session = stubSession(); defer { session.invalidateAndCancel() }
        var calls = 0
        TVDSMStub.reply = { [self] request in
            calls += 1
            XCTAssertEqual(request.httpMethod, "POST"); XCTAssertNil(request.url?.query)
            XCTAssertEqual(request.url?.host, server.host); XCTAssertEqual(request.url?.port, 5001)
            let values = try form(request)
            if calls == 1 {
                XCTAssertEqual(values["api"], "SYNO.API.Info")
                return ["success": true, "data": ["SYNO.API.Auth": ["path": "auth/session.cgi", "minVersion": 1, "maxVersion": 7]]]
            }
            XCTAssertEqual(request.url?.path, "/webapi/auth/session.cgi")
            XCTAssertEqual(values["passwd"], "p+a&ss=中"); XCTAssertEqual(values["otp_code"], "123456")
            XCTAssertEqual(values["account"], "fixture"); XCTAssertEqual(values["version"], "7")
            return ["success": true, "data": ["sid": "own-sid"]]
        }
        let account = try await TVDSMClient(server: server, session: session).login(user: "fixture", password: "p+a&ss=中", otp: " 123456 ")
        XCTAssertEqual(account.server, server); XCTAssertEqual(account.sid, "own-sid"); XCTAssertEqual(calls, 2)
    }
    func testListingUsesDiscoveredPathPaginationAndDecodedSharePaths() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        TVDSMStub.reply = { [self] request in
            XCTAssertEqual(request.url?.path, "/webapi/FileStation/list.cgi"); XCTAssertNil(request.url?.query)
            let values = try form(request)
            XCTAssertEqual(values["method"], "list"); XCTAssertEqual(values["folder_path"], "/video/中 文")
            XCTAssertEqual(values["offset"], "100"); XCTAssertEqual(values["limit"], "100"); XCTAssertEqual(values["_sid"], "fixture-sid")
            return ["success": true, "data": ["total": 101, "files": [["name": "电影.mkv", "path": "/video/中 文/电影.mkv", "isdir": false, "additional": ["size": 12345]]]]]
        }
        let page = try await TVDSMClient(account: account, session: session).files(path: "/video/中 文", offset: 100)
        XCTAssertEqual(page.total, 101); XCTAssertEqual(page.items.count, 1)
        XCTAssertEqual(page.items.first?.path, "/video/中 文/电影.mkv"); XCTAssertEqual(page.items.first?.isMedia, true)
    }
    func testSessionExpiryIsExplicitWithoutAutomaticCredentialRetry() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }; var calls = 0
        TVDSMStub.reply = { _ in calls += 1; return ["success": false, "error": ["code": 119]] }
        do { _ = try await TVDSMClient(account: account, session: session).files(path: "/"); XCTFail("Expected expired session") }
        catch TVDSMError.api(let code) { XCTAssertEqual(code, 119) }
        XCTAssertEqual(calls, 1)
    }
    func testDirectorySortIsSentToNASOnEveryPageAndKeepsCredentialsInBody() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        var calls = 0
        TVDSMStub.reply = { [self] request in
            let values = try form(request)
            XCTAssertNil(request.url?.query)
            XCTAssertEqual(values["_sid"], "fixture-sid")
            XCTAssertEqual(values["method"], "list")
            XCTAssertEqual(values["folder_path"], "/video/中 文")
            XCTAssertEqual(values["sort_by"], "mtime")
            XCTAssertEqual(values["sort_direction"], "desc")
            XCTAssertEqual(values["offset"], calls == 0 ? "0" : "100")
            XCTAssertEqual(values["limit"], "100")
            XCTAssertEqual(values["additional"], "[\"size\",\"type\",\"time\"]")
            calls += 1
            return ["success": true, "data": ["files": [], "total": 0]]
        }
        let client = TVDSMClient(account: account, session: session)
        _ = try await client.files(path: "/video/中 文", sort: .modified, ascending: false)
        _ = try await client.files(path: "/video/中 文", offset: 100, sort: .modified, ascending: false)
        XCTAssertEqual(calls, 2)
    }
    func testSharedDirectoryNeverSendsUnsupportedSizeOrTypeSort() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        TVDSMStub.reply = { [self] request in
            let values = try form(request)
            XCTAssertEqual(values["method"], "list_share")
            XCTAssertEqual(values["sort_by"], "name")
            XCTAssertNil(values["folder_path"])
            XCTAssertEqual(values["offset"], "0")
            XCTAssertEqual(values["additional"], "[\"time\"]")
            return ["success": true, "data": ["shares": [], "total": 0]]
        }
        let client = TVDSMClient(account: account, session: session)
        _ = try await client.files(path: "/", offset: -1, sort: .size)
        _ = try await client.files(path: "/", sort: .kind)
    }
    func testFileInformationUsesRealMetadataAndDoesNotReportFolderInodeSizeAsContents() throws {
        func file(_ additional: String, directory: Bool = false) throws -> TVNASFile {
            try JSONDecoder().decode(TVNASFile.self, from: Data("{\"name\":\"样本.txt\",\"path\":\"/video/样本.txt\",\"isdir\":\(directory),\"additional\":\(additional)}".utf8))
        }
        let normal = try file("{\"size\":2048,\"time\":{\"mtime\":1700000000}}")
        XCTAssertEqual(normal.modifiedAt?.timeIntervalSince1970, 1700000000)
        XCTAssertEqual(normal.kindDescription, "TXT 文件")
        XCTAssertFalse(normal.isMedia)
        XCTAssertEqual(try file("{\"size\":4096}", directory: true).formattedSize, "未提供")
        XCTAssertEqual(try file("{\"size\":-1,\"time\":{\"mtime\":0}}").formattedSize, "未提供")
        XCTAssertNil(try file("{\"time\":{\"mtime\":0}}").modifiedAt)
        XCTAssertNil(try file("{}").modifiedAt)
    }
    func testServiceFilterIncludesImageAndKindWithoutChangingDiscoveredRows() {
        let service = TVDiscoveredService(id: "1", name: "电影", detail: "jellyfin/jellyfin:latest", kind: "容器", running: true, ports: [])
        XCTAssertTrue(service.matches(" JELLYFIN "))
        XCTAssertTrue(service.matches("容器"))
        XCTAssertTrue(service.matches("电影"))
        XCTAssertTrue(service.matches("  "))
        XCTAssertFalse(service.matches("absent"))
        XCTAssertEqual(service.name, "电影")
    }
    func testUntrustedAPIPathsCannotMoveCredentialsOffConfiguredOrigin() throws {
        for path in ["https://foreign.test/login", "//foreign.test/login", "../login", "auth/../login", "auth%2f..%2flogin", "auth.cgi?target=x", "auth\\login", "/webapi/auth.cgi"] {
            XCTAssertThrowsError(try TVDSMClient.apiURL(server: server, path: path))
        }
        XCTAssertEqual(try TVDSMClient.apiURL(server: server, path: "FileStation/list.cgi").absoluteString,
                       "https://nas.example.test:5001/webapi/FileStation/list.cgi")
    }
    func testFilePlaybackKeepsConfiguredDomainPortAndJSONEncodedPath() throws {
        let url = try TVDSMClient(account: account).mediaURL(path: "/video/中 & ?.mp4")
        XCTAssertEqual(url.host, server.host); XCTAssertEqual(url.port, 5001)
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
        let values = Dictionary(uniqueKeysWithValues: query.map { ($0.name, $0.value ?? "") })
        let path = try JSONDecoder().decode([String].self, from: Data(values["path"]!.utf8))
        XCTAssertEqual(path, ["/video/中 & ?.mp4"]); XCTAssertEqual(values["mode"], "\"open\"")
        XCTAssertEqual(values["_sid"], "fixture-sid")
    }
    func testContainerPortsAndReverseProxyMatchActualPublishedPort() throws {
        let rows: [[String: Any]] = [["name": "Jellyfin", "image": "jellyfin/jellyfin", "state": "running",
            "PortBindings": ["8096/tcp": [["HostPort": "18096"]]]],
            ["name": "stopped", "state": "exited", "ports": [["container_port": 8096, "local_port": 28096]]]]
        let services = TVDSMClient.containerServices(rows)
        XCTAssertEqual(services[0].ports, [18096]); XCTAssertTrue(services[0].isJellyfin)
        XCTAssertEqual(services[1].running, false)
        let proxies: [[String: Any]] = [
            ["source": ["protocol": "https", "hostname": "media.example.test", "port": 443], "destination": ["port": 18096]],
            ["source": ["protocol": "https", "hostname": "wrong.example.test", "port": 443], "destination": ["port": 8096]]]
        XCTAssertEqual(TVDSMClient.reverseProxyEndpoints(proxies, ports: services[0].ports, fallbackHost: server.host),
                       [URL(string: "https://media.example.test:443")!])
        XCTAssertEqual(TVDSMClient.publishedPorts(["ports": [["container_port": 8096]]]), [])
    }
    func testDiscoveryRefreshesCatalogForExistingLoginAndPublicProbeNeverReceivesSID() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        var authenticated = 0, publicProbes = 0
        TVDSMStub.reply = { [self] request in
            if request.url?.path == "/System/Info/Public" {
                publicProbes += 1; XCTAssertEqual(request.httpMethod, "GET")
                XCTAssertNil(request.httpBody); XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
                XCTAssertNil(request.value(forHTTPHeaderField: "X-Emby-Token")); XCTAssertNil(request.url?.query)
                return ["Id": "public-id", "ProductName": "Jellyfin Server", "Version": "10.10.0"]
            }
            let values = try form(request)
            if values["api"] == "SYNO.API.Info" {
                XCTAssertNil(values["_sid"])
                return ["success": true, "data": ["SYNO.Docker.Container": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 1]]]
            }
            authenticated += 1; XCTAssertEqual(values["_sid"], "fixture-sid")
            XCTAssertEqual(values["api"], "SYNO.Docker.Container"); XCTAssertEqual(values["method"], "list")
            return ["success": true, "data": ["containers": [["name": "Jellyfin", "status": "running", "ports": [["local_port": 8096]]]]]]
        }
        let found = try await TVDSMClient(account: account, session: session)
            .discoverServices(publicTransport: TVPublicProbeFixture(session: session))
        XCTAssertEqual(authenticated, 1); XCTAssertEqual(publicProbes, 1)
        XCTAssertEqual(found.services.count, 1)
        XCTAssertEqual(found.services[0].verifiedJellyfin, URL(string: "https://nas.example.test:8096"))
        XCTAssertEqual(found.warnings.count, 1) // Missing package API must not silently mean no packages.
    }
    func testDiscoverySniffsUndocumentedWebUIContainerAndHidesInfrastructureContainers() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        TVDSMStub.reply = { [self] request in
            let values = try form(request)
            if values["api"] == "SYNO.API.Info" {
                return ["success": true, "data": [
                    "SYNO.Docker.Container": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 1],
                    "SYNO.Core.Package": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 2],
                    "SYNO.Core.AppPortal.ReverseProxy": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 1],
                ]]
            }
            switch values["api"] {
            case "SYNO.Docker.Container":
                return ["success": true, "data": ["containers": [
                    ["name": "custom-reader", "image": "ghcr.io/custom/ebook-reader:latest", "state": "running", "ports": [["local_port": 8084]]],
                    ["name": "postgres", "image": "postgres:16-alpine", "state": "running", "ports": [["local_port": 5432]]],
                ]]]
            case "SYNO.Core.Package":
                return ["success": true, "data": ["packages": []]]
            case "SYNO.Core.AppPortal.ReverseProxy":
                return ["success": true, "data": ["entries": [
                    ["source": ["protocol": "https", "hostname": "books.example.test", "port": 443], "destination": ["port": 8084]],
                    ["source": ["protocol": "https", "hostname": "db.example.test", "port": 443], "destination": ["port": 5432]],
                ]]]
            default:
                return ["success": false]
            }
        }
        let found = try await TVDSMClient(account: account, session: session).discoverServices(
            publicTransport: TVPublicProbeFixture(session: session),
            probeTransport: { request in
                if request.url?.host == "books.example.test" {
                    return ServiceWebUIProber.HTTPResponseSnapshot(
                        statusCode: 200,
                        contentType: "text/html",
                        finalURL: URL(string: "https://books.example.test/library"),
                        bodyPrefix: Data("<html><head><title>Calibre Media Reader</title></head></html>".utf8)
                    )
                }
                throw URLError(.badServerResponse)
            }
        )
        let reader = try XCTUnwrap(found.services.first { $0.name == "custom-reader" })
        XCTAssertTrue(reader.isWebUISniffed)
        XCTAssertEqual(reader.sniffedWebTitle, "Calibre Media Reader")
        XCTAssertTrue(reader.defaultLaunchpadVisible)
        XCTAssertEqual(reader.category, .media)
        XCTAssertEqual(reader.endpoints.first?.absoluteString, "https://books.example.test/library")

        let db = try XCTUnwrap(found.services.first { $0.name == "postgres" })
        XCTAssertFalse(db.isWebUISniffed)
        XCTAssertFalse(db.defaultLaunchpadVisible)
    }
    func testDeniedDiscoveryRemainsAnExplicitWarningAndDoesNotInvalidateLogin() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        TVDSMStub.reply = { [self] request in
            let values = try form(request)
            if values["api"] == "SYNO.API.Info" {
                return ["success": true, "data": ["SYNO.Docker.Container": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 1]]]
            }
            return ["success": false, "error": ["code": 105]]
        }
        let result = try await TVDSMClient(account: account, session: session).discoverServices()
        XCTAssertTrue(result.services.isEmpty); XCTAssertTrue(result.warnings.contains { $0.contains("105") })
        XCTAssertEqual(account.sid, "fixture-sid")
    }
    func testNASAndJellyfinAccountsRemainSeparateAndServerValidationRejectsCredentials() throws {
        let restored = try JSONDecoder().decode(TVNASAccount.self, from: JSONEncoder().encode(account))
        XCTAssertEqual(restored, account)
        for invalid in ["nas.example.test", "https://u:p@nas.example.test:5001", "https://nas.example.test/webman", "https://nas.example.test?sid=x"] {
            XCTAssertThrowsError(try TVDSMClient.serverURL(invalid))
        }
        XCTAssertEqual(try TVDSMClient.serverURL(" https://nas.example.test:5001/ ").host, server.host)
    }

    func testDSMStagedCoreReturnsImmediatelyWhenOptionalMetricsTimeoutAndSupportsRetry() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        var utilAttempt = 0
        var storageAttempt = 0
        TVDSMStub.reply = { [self] request in
            let values = try form(request)
            let api = values["api"] ?? ""
            switch api {
            case "SYNO.Core.System":
                return ["success": true, "data": ["server_name": "NastartNAS", "model": "DS923+", "firmware_ver": "7.2.2", "uptime": 7200]]
            case "SYNO.Core.System.Utilization":
                utilAttempt += 1
                if utilAttempt == 1 {
                    throw URLError(.timedOut)
                }
                return ["success": true, "data": ["cpu": ["total_load": 18], "memory": ["real_usage": 42]]]
            case "SYNO.API.Info":
                return ["success": true, "data": ["SYNO.Storage.CGI.Storage": ["path": "entry.cgi", "minVersion": 1, "maxVersion": 1]]]
            case "SYNO.Storage.CGI.Storage":
                storageAttempt += 1
                if storageAttempt == 1 {
                    return ["success": false, "error": ["code": 105]]
                }
                return ["success": true, "data": ["volumes": [["id": "volume_1", "display_name": "Volume 1", "size": ["total": 1000, "used": 250]]]]]
            default:
                return ["success": true, "data": [:]]
            }
        }
        var fullAPIs = apis
        fullAPIs["SYNO.Core.System"] = TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 3)
        fullAPIs["SYNO.Core.System.Utilization"] = TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 1)
        let stagedAccount = TVNASAccount(server: server, user: "fixture", sid: "fixture-sid", apis: fullAPIs)
        let client = TVDSMClient(account: stagedAccount, session: session)
        let (core, coreDiag) = try await client.loadCoreSystemSnapshot()
        XCTAssertTrue(core.reachable)
        XCTAssertEqual(core.name, "NastartNAS")
        XCTAssertEqual(core.model, "DS923+")
        XCTAssertEqual(coreDiag.stage, .systemInfo)
        XCTAssertEqual(coreDiag.outcome, .ok)

        let (util1, utilDiag1) = try await client.loadUtilizationWithDiagnostic(attempt: 1)
        XCTAssertNil(util1)
        XCTAssertEqual(utilDiag1.stage, .utilization)
        XCTAssertEqual(utilDiag1.outcome, .timeout)

        let (storage1, storageDiags1) = try await client.loadStorageWithDiagnostics(attempt: 1)
        XCTAssertNil(storage1)
        XCTAssertEqual(storageDiags1.last?.stage, .storageInfo)
        XCTAssertEqual(storageDiags1.last?.outcome, .failed)

        // Independent retries succeed without affecting or clearing core system status.
        let (util2, utilDiag2) = try await client.loadUtilizationWithDiagnostic(attempt: 2)
        XCTAssertNotNil(util2)
        XCTAssertEqual(utilDiag2.outcome, .ok)
        XCTAssertEqual(utilDiag2.attempt, 2)

        let (storage2, storageDiags2) = try await client.loadStorageWithDiagnostics(attempt: 2)
        XCTAssertNotNil(storage2)
        XCTAssertEqual(storageDiags2.last?.outcome, .ok)
        XCTAssertEqual(storageDiags2.last?.attempt, 2)
    }

    func testDSMLoadCoreFailurePreservesMeasuredDurationAndSanitizedErrorCode() async throws {
        let session = stubSession(); defer { session.invalidateAndCancel() }
        TVDSMStub.reply = { request in
            _ = try self.form(request)
            return ["success": false, "error": ["code": 119]]
        }

        var fullAPIs = apis
        fullAPIs["SYNO.Core.System"] = TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 3)
        let stagedAccount = TVNASAccount(server: server, user: "fixture", sid: "fixture-sid", apis: fullAPIs)
        let client = TVDSMClient(account: stagedAccount, session: session)
        do {
            _ = try await client.loadCoreSystemSnapshot(batchID: "F01-CORE", batchKind: .fullRefresh, attempt: 1)
            XCTFail("Expected loadCoreSystemSnapshot to throw TVDSMStageError")
        } catch let staged as TVDSMStageError {
            XCTAssertEqual(staged.diagnostic.batchID, "F01-CORE")
            XCTAssertEqual(staged.diagnostic.batchKind, .fullRefresh)
            XCTAssertEqual(staged.diagnostic.stage, .systemInfo)
            XCTAssertEqual(staged.diagnostic.outcome, .failed)
            XCTAssertEqual(staged.diagnostic.errorCode, "DSM-119")
            XCTAssertGreaterThanOrEqual(staged.diagnostic.durationMs, 0)
            XCTAssertFalse(staged.diagnostic.message?.contains("fixture-sid") ?? false)
            XCTAssertFalse(staged.diagnostic.message?.contains("nas.example.test") ?? false)
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }

        let leakedURL = NSError(
            domain: NSURLErrorDomain,
            code: NSURLErrorTimedOut,
            userInfo: [
                NSLocalizedDescriptionKey: "timed out https://secret.example.com:5001/webapi/entry.cgi?_sid=topsecret&passwd=123",
                NSURLErrorFailingURLStringErrorKey: "https://secret.example.com:5001/webapi/entry.cgi?_sid=topsecret"
            ]
        )
        let code = TVDSMClient.sanitizedErrorCode(for: leakedURL)
        XCTAssertEqual(code, "URLError--1001")
        XCTAssertFalse(code.contains("secret.example.com"))
        XCTAssertFalse(code.contains("topsecret"))
    }

    @MainActor
    func testDSMDashboardUsesOnlyCurrentCoreAndShareEvidence() throws {
        let coordinator = TVDSMDashboardCoordinator()
        func phase(_ stage: TVDSMDiagnosticStage, _ outcome: TVDSMPhaseOutcome,
                   _ batch: String, code: String? = nil) -> TVDSMPhaseDiagnostic {
            TVDSMPhaseDiagnostic(stage: stage, outcome: outcome, batchID: batch,
                                 durationMs: 2, attempt: 1, errorCode: code)
        }

        let first = coordinator.beginBatch(kind: .fullRefresh)
        XCTAssertTrue(coordinator.recordDiagnostic(phase(.sessionRestore, .localOnly, first)))
        XCTAssertEqual(coordinator.connectionStatus, .checking)
        XCTAssertFalse(coordinator.status.reachable)
        XCTAssertTrue(coordinator.applyCoreResult(batchID: first, core: nil,
            diagnostic: phase(.systemInfo, .timeout, first, code: "URLError--1001"), errorMessage: "timeout"))
        XCTAssertEqual(coordinator.connectionStatus, .checking)
        XCTAssertTrue(coordinator.applySharesResult(batchID: first, count: 0, diagnostic: phase(.directoryShares, .ok, first)))
        XCTAssertEqual(coordinator.connectionStatus, .partial(stage: .systemInfo, failure: .timeout))
        XCTAssertEqual(coordinator.connectionStatus.title, "NAS 可达，系统信息读取超时")
        XCTAssertTrue(coordinator.status.reachable)
        XCTAssertNil(coordinator.error)

        let second = coordinator.beginBatch(kind: .fullRefresh)
        XCTAssertTrue(coordinator.sharesIsStale)
        XCTAssertEqual(coordinator.sharedFolderCount, 0)
        XCTAssertFalse(coordinator.status.reachable)
        XCTAssertFalse(coordinator.applySharesResult(batchID: first, count: 8, diagnostic: phase(.directoryShares, .ok, first)))
        XCTAssertFalse(coordinator.applyCoreResult(batchID: first, core: TVNASStatusSnapshot(reachable: true),
            diagnostic: phase(.systemInfo, .ok, first), errorMessage: nil))
        XCTAssertTrue(coordinator.applySharesResult(batchID: second, count: nil,
            diagnostic: phase(.directoryShares, .failed, second, code: "URLError--1004")))
        XCTAssertTrue(coordinator.applyCoreResult(batchID: second, core: nil,
            diagnostic: phase(.systemInfo, .timeout, second, code: "URLError--1001"), errorMessage: "timeout"))
        XCTAssertEqual(coordinator.connectionStatus, .connectionFailed)
        XCTAssertFalse(coordinator.status.reachable)

        let third = coordinator.beginBatch(kind: .fullRefresh)
        XCTAssertTrue(coordinator.applySharesResult(batchID: third, count: 2, diagnostic: phase(.directoryShares, .ok, third)))
        XCTAssertTrue(coordinator.applyCoreResult(batchID: third, core: nil,
            diagnostic: phase(.systemInfo, .failed, third, code: "DSM-106"), errorMessage: nil))
        XCTAssertEqual(coordinator.connectionStatus, .sessionExpired)
        XCTAssertFalse(coordinator.status.reachable)
        XCTAssertNotNil(coordinator.error)

        let fourth = coordinator.beginBatch(kind: .fullRefresh)
        XCTAssertTrue(coordinator.applyCoreResult(batchID: fourth, core: TVNASStatusSnapshot(reachable: true),
            diagnostic: phase(.systemInfo, .ok, fourth), errorMessage: nil))
        XCTAssertTrue(coordinator.applySharesResult(batchID: fourth, count: 3, diagnostic: phase(.directoryShares, .ok, fourth)))
        XCTAssertTrue(coordinator.applyUtilizationResult(batchID: fourth, utilization: nil,
            diagnostic: phase(.utilization, .timeout, fourth, code: "URLError--1001")))
        XCTAssertEqual(coordinator.connectionStatus, .online)
        XCTAssertTrue(coordinator.hasCurrentBatchOptionalFailure)
        _ = coordinator.beginBatch(kind: .optionalRetry)
        XCTAssertEqual(coordinator.connectionStatus, .online)
        XCTAssertFalse(coordinator.hasCurrentBatchOptionalFailure)
    }

    func testDSMCoreFailureCategoriesPreserveSuccessfulSibling() {
        func core(_ stage: TVDSMDiagnosticStage, _ outcome: TVDSMPhaseOutcome, _ code: String? = nil) -> TVDSMPhaseDiagnostic {
            TVDSMPhaseDiagnostic(stage: stage, outcome: outcome, durationMs: 12, attempt: 1, errorCode: code)
        }
        let infoOK = core(.systemInfo, .ok)
        let sharesOK = core(.directoryShares, .ok)
        let infoAuth = core(.systemInfo, .failed, "HTTP-401")
        let sharesAuth = core(.directoryShares, .failed, "DSM-105")
        let sharesTimeout = core(.directoryShares, .timeout, "URLError--1001")
        XCTAssertEqual(TVDSMConnectionStatus(systemInfo: infoAuth, shares: sharesAuth), .authenticationFailed)
        XCTAssertEqual(TVDSMConnectionStatus(systemInfo: infoAuth, shares: sharesOK),
                       .partial(stage: .systemInfo, failure: .authentication))
        XCTAssertEqual(TVDSMConnectionStatus(systemInfo: infoOK, shares: sharesTimeout),
                       .partial(stage: .directoryShares, failure: .timeout))
        XCTAssertEqual(TVDSMConnectionStatus(systemInfo: core(.systemInfo, .timeout), shares: sharesTimeout), .timedOut)
        XCTAssertEqual(TVDSMConnectionStatus(systemInfo: core(.systemInfo, .failed, "HTTP-500"),
                                             shares: core(.directoryShares, .failed, "InvalidResponse")), .unconfirmed)
    }

    @MainActor
    func testDSMFullRefreshUsesAuthenticatedSharesWhenSystemInfoTimesOut() async throws {
        let session = stubSession()
        defer { session.invalidateAndCancel() }
        var fullAPIs = apis
        fullAPIs["SYNO.Core.System"] = TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 1)
        let saved = TVNASAccount(server: server, user: "fixture", sid: "fixture-sid", apis: fullAPIs)
        TVDSMStub.reply = { request in
            let values = try self.form(request)
            switch values["api"] {
            case "SYNO.Core.System": throw URLError(.timedOut)
            case "SYNO.FileStation.List":
                XCTAssertEqual(values["_sid"], saved.sid)
                XCTAssertEqual(values["method"], "list_share")
                return ["success": true, "data": ["shares": [], "total": 0]]
            default: return ["success": true, "data": [:]]
            }
        }
        let coordinator = TVDSMDashboardCoordinator()
        defer { coordinator.cancelAll() }
        coordinator.startFullRefresh(client: TVDSMClient(account: saved, session: session), expectedAccount: saved,
                                     errorMapper: { _ in "timeout" }, onMigrateDiscovery: { _ in })
        XCTAssertEqual(coordinator.diagnosticsByStage[.sessionRestore]?.outcome, .localOnly)
        for _ in 0..<150 {
            if coordinator.connectionStatus == .partial(stage: .systemInfo, failure: .timeout) { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(coordinator.connectionStatus.title, "NAS 可达，系统信息读取超时")
        XCTAssertTrue(coordinator.status.reachable)
        XCTAssertEqual(coordinator.diagnosticsByStage[.systemInfo]?.batchID, coordinator.diagnosticsByStage[.directoryShares]?.batchID)
        XCTAssertEqual(coordinator.diagnosticsByStage[.directoryShares]?.outcome, .ok)
        XCTAssertEqual(coordinator.diagnosticsByStage[.utilization]?.outcome, .skipped)
    }

    @MainActor
    func testDSMDiagnosticExportUsesAllowlistedFieldsAndPreservesBatchAttribution() throws {
        let coordinator = TVDSMDashboardCoordinator()
        let first = coordinator.beginBatch(kind: .fullRefresh)
        XCTAssertTrue(coordinator.applySharesResult(batchID: first, count: 2, diagnostic:
            TVDSMPhaseDiagnostic(stage: .directoryShares, outcome: .ok, batchID: first,
                                 connectMs: 18, ttfbMs: 221, durationMs: 244, attempt: 1)))
        let second = coordinator.beginBatch(kind: .fullRefresh)
        let privateMessage = "https://nas.private.test:5001/video/private.mov?_sid=private-token"
        XCTAssertTrue(coordinator.applyCoreResult(batchID: second, core: nil, diagnostic:
            TVDSMPhaseDiagnostic(stage: .systemInfo, outcome: .timeout, batchID: second,
                                 durationMs: 10_002, attempt: 1, errorCode: "URLError--1001", message: privateMessage),
            errorMessage: privateMessage))
        XCTAssertTrue(coordinator.applySharesResult(batchID: second, count: nil, diagnostic:
            TVDSMPhaseDiagnostic(stage: .directoryShares, outcome: .failed, batchID: second,
                                 durationMs: 11, attempt: 1, errorCode: privateMessage, message: privateMessage)))
        let retry = coordinator.beginBatch(kind: .optionalRetry)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try coordinator.diagnosticReport(at: Date(timeIntervalSince1970: 10)).write(to: directory)
        XCTAssertEqual(file.lastPathComponent, TVDSMDiagnosticReport.filename)
        let data = try Data(contentsOf: file)
        let text = String(decoding: data, as: UTF8.self)
        for secret in ["nas.private.test", "private-token", "private.mov", "message"] {
            XCTAssertFalse(text.contains(secret))
        }
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["latestBatchID"] as? String, retry)
        let phases = try XCTUnwrap(object["phases"] as? [[String: Any]])
        XCTAssertEqual(phases.compactMap { $0["stage"] as? String }, TVDSMDiagnosticStage.allCases.map(\.rawValue))
        let systemInfo = try XCTUnwrap(phases.first { $0["stage"] as? String == "system_info" })
        XCTAssertEqual(systemInfo["batchID"] as? String, second)
        XCTAssertEqual(systemInfo["errorCode"] as? String, "URLError--1001")
        XCTAssertNil(systemInfo["connectMs"])
        XCTAssertNil(systemInfo["ttfbMs"])
        XCTAssertEqual(systemInfo["totalMs"] as? Int, 10_002)
        let shares = try XCTUnwrap(phases.first { $0["stage"] as? String == "directory_shares" })
        XCTAssertEqual(shares["valueBatchID"] as? String, first)
        XCTAssertEqual(shares["valueIsStale"] as? Bool, true)
        XCTAssertEqual(shares["errorCode"] as? String, "Unclassified")
        let utilization = try XCTUnwrap(phases.first { $0["stage"] as? String == "utilization" })
        XCTAssertEqual(utilization["batchID"] as? String, retry)
        XCTAssertNil(utilization["totalMs"])
    }

    @MainActor
    func testFailedDSMDiscoveryRetainsOnlySameAccountInventory() {
        let coordinator = TVDSMDashboardCoordinator()
        let endpoint = URL(string: "http://127.0.0.1:1")!
        let first = TVNASAccount(server: endpoint, user: "fixture-a", sid: "a", apis: [:])
        let second = TVNASAccount(server: endpoint, user: "fixture-b", sid: "b", apis: [:])
        let service = TVDiscoveredService(id: "fixture-service", name: "Jellyfin", detail: "", kind: "容器",
                                          running: true, ports: [])
        let validBatch = coordinator.beginBatch(kind: .fullRefresh)
        let success = TVDSMPhaseDiagnostic(stage: .serviceDiscovery, outcome: .ok, batchID: validBatch,
                                           durationMs: 1, attempt: 1)
        XCTAssertTrue(coordinator.applyDiscoveryResult(batchID: validBatch, account: first,
            result: TVServiceDiscovery(services: [service]), diagnostic: success))

        for account in [first, second] {
            let retry = coordinator.beginBatch(kind: .discoveryRetry)
            let failure = TVDSMPhaseDiagnostic(stage: .serviceDiscovery, outcome: .timeout, batchID: retry,
                                               durationMs: 10_000, attempt: 1, errorCode: "URLError--1001")
            XCTAssertTrue(coordinator.applyDiscoveryResult(batchID: retry, account: account, result: nil, diagnostic: failure))
            XCTAssertTrue(coordinator.discoveryRefreshFailed)
            XCTAssertEqual(coordinator.discovery.services.map(\.id), account == first ? [service.id] : [])
            XCTAssertEqual(coordinator.discoveryAccount, account == first ? first : nil)
        }
    }

    @MainActor
    func testDSMDashboardCoordinatorSeparatesBatchesLabelsStaleValuesAndRejectsLateResponses() async throws {
        let coordinator = TVDSMDashboardCoordinator()

        // Round 1: full refresh succeeds with CPU/Memory/Storage and storage_info [ok].
        let batch1 = coordinator.beginBatch(kind: .fullRefresh)
        var core1 = TVNASStatusSnapshot(reachable: true)
        core1.name = "HomeNAS"
        core1.model = "DS923+"
        let coreDiag1 = TVDSMPhaseDiagnostic(
            stage: .systemInfo,
            outcome: .ok,
            batchID: batch1,
            batchKind: .fullRefresh,
            connectMs: 18,
            ttfbMs: 65,
            durationMs: 92,
            attempt: 1
        )
        XCTAssertTrue(coordinator.applyCoreResult(batchID: batch1, core: core1, diagnostic: coreDiag1, errorMessage: nil))

        let utilDiag1 = TVDSMPhaseDiagnostic(
            stage: .utilization,
            outcome: .ok,
            batchID: batch1,
            batchKind: .fullRefresh,
            connectMs: 10,
            ttfbMs: 42,
            durationMs: 55,
            attempt: 1
        )
        XCTAssertTrue(coordinator.applyUtilizationResult(
            batchID: batch1,
            utilization: ["cpu": ["total_load": 22], "memory": ["real_usage": 41]],
            diagnostic: utilDiag1
        ))

        let storageCatDiag1 = TVDSMPhaseDiagnostic(
            stage: .storageCatalog,
            outcome: .ok,
            batchID: batch1,
            batchKind: .fullRefresh,
            connectMs: 9,
            ttfbMs: 30,
            durationMs: 44,
            attempt: 1
        )
        let storageInfoDiag1 = TVDSMPhaseDiagnostic(
            stage: .storageInfo,
            outcome: .ok,
            batchID: batch1,
            batchKind: .fullRefresh,
            connectMs: 12,
            ttfbMs: 3500,
            durationMs: 3636,
            attempt: 1
        )
        XCTAssertTrue(coordinator.applyStorageResult(
            batchID: batch1,
            storage: ["volumes": [["id": "volume_1", "size": ["total": 4_000_000_000_000.0, "used": 1_800_000_000_000.0]]]],
            diagnostics: [storageCatDiag1, storageInfoDiag1]
        ))
        XCTAssertEqual(coordinator.status.cpu, 22.0)
        XCTAssertEqual(coordinator.status.storage ?? -1, 45.0, accuracy: 0.1)
        XCTAssertFalse(coordinator.utilizationIsStale)
        XCTAssertFalse(coordinator.storageIsStale)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.batchID, batch1)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.outcome, .ok)

        // Round 2: full refresh hits core ok, but utilization & storage_catalog timeout at 6002ms.
        let batch2 = coordinator.beginBatch(kind: .fullRefresh)
        let coreDiag2 = TVDSMPhaseDiagnostic(
            stage: .systemInfo,
            outcome: .ok,
            batchID: batch2,
            batchKind: .fullRefresh,
            connectMs: 14,
            ttfbMs: 88,
            durationMs: 112,
            attempt: 1
        )
        XCTAssertTrue(coordinator.applyCoreResult(batchID: batch2, core: core1, diagnostic: coreDiag2, errorMessage: nil))

        let utilTimeout2 = TVDSMPhaseDiagnostic(
            stage: .utilization,
            outcome: .timeout,
            batchID: batch2,
            batchKind: .fullRefresh,
            durationMs: 6002,
            attempt: 1,
            errorCode: "URLError--1001",
            message: "URLError--1001"
        )
        XCTAssertTrue(coordinator.applyUtilizationResult(batchID: batch2, utilization: nil, diagnostic: utilTimeout2))

        let session = stubSession(); defer { session.invalidateAndCancel() }
        TVDSMStub.reply = { request in
            let values = try self.form(request)
            if values["api"] == "SYNO.API.Info" {
                throw URLError(.timedOut)
            }
            return ["success": true, "data": [:]]
        }
        let client = TVDSMClient(account: account, session: session)
        let (storage2, storageDiags2) = try await client.loadStorageWithDiagnostics(
            batchID: batch2,
            batchKind: .fullRefresh,
            attempt: 1,
            timeoutInterval: 1
        )
        XCTAssertNil(storage2)
        XCTAssertEqual(storageDiags2.map { $0.stage }, [.storageCatalog, .storageInfo])
        XCTAssertEqual(storageDiags2.last?.outcome, .skipped)
        XCTAssertEqual(storageDiags2.last?.errorCode, "CatalogFailed")
        XCTAssertTrue(coordinator.applyStorageResult(batchID: batch2, storage: storage2, diagnostics: storageDiags2))

        // Verify previous round values are explicitly flagged stale and storage_info is no longer Round 1's 3636ms [ok].
        XCTAssertEqual(coordinator.currentBatchID, batch2)
        XCTAssertEqual(coordinator.status.cpu, 22.0)
        XCTAssertTrue(coordinator.utilizationIsStale)
        XCTAssertEqual(coordinator.utilizationBatchID, batch1)
        XCTAssertEqual(coordinator.utilizationFailureCode, "URLError--1001")
        XCTAssertEqual(coordinator.status.storage ?? -1, 45.0, accuracy: 0.1)
        XCTAssertTrue(coordinator.storageIsStale)
        XCTAssertEqual(coordinator.storageBatchID, batch1)
        XCTAssertEqual(coordinator.storageFailureCode, "URLError--1001")
        XCTAssertTrue(coordinator.hasCurrentBatchOptionalFailure)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.batchID, batch2)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.outcome, .skipped)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.errorCode, "CatalogFailed")

        // Round 3: independent optional retry supersedes only optional stages (setting them pending for batch3); core stays tagged batch2 (earlier batch).
        let batch3 = coordinator.beginBatch(kind: .optionalRetry)
        XCTAssertEqual(coordinator.currentBatchID, batch3)
        XCTAssertEqual(coordinator.currentBatchKind, .optionalRetry)
        XCTAssertEqual(coordinator.diagnosticsByStage[.utilization]?.batchID, batch3)
        XCTAssertEqual(coordinator.diagnosticsByStage[.utilization]?.outcome, .pending)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageCatalog]?.batchID, batch3)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageCatalog]?.outcome, .pending)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.batchID, batch3)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.outcome, .pending)
        let coreStay = try XCTUnwrap(coordinator.diagnosticsByStage[.systemInfo])
        XCTAssertEqual(coreStay.batchID, batch2)
        XCTAssertTrue(coordinator.isDiagnosticFromEarlierBatch(coreStay))

        // Late-arriving completions from batch1/batch2 MUST be dropped.
        XCTAssertFalse(coordinator.applyCoreResult(batchID: batch1, core: core1, diagnostic: coreDiag1, errorMessage: nil))
        XCTAssertFalse(coordinator.applyUtilizationResult(
            batchID: batch2,
            utilization: ["cpu": ["total_load": 99], "memory": ["real_usage": 99]],
            diagnostic: utilDiag1
        ))
        XCTAssertFalse(coordinator.applyStorageResult(batchID: batch1, storage: [:], diagnostics: [storageInfoDiag1]))
        XCTAssertFalse(coordinator.applySharesResult(batchID: batch1, count: 99, diagnostic: coreDiag1))
        XCTAssertEqual(coordinator.status.cpu, 22.0)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.batchID, batch3)
        XCTAssertEqual(coordinator.diagnosticsByStage[.storageInfo]?.outcome, .pending)

        // Optional retry batch3 succeeds and clears stale flags.
        let utilDiag3 = TVDSMPhaseDiagnostic(
            stage: .utilization,
            outcome: .ok,
            batchID: batch3,
            batchKind: .optionalRetry,
            connectMs: 8,
            ttfbMs: 39,
            durationMs: 51,
            attempt: 1
        )
        XCTAssertTrue(coordinator.applyUtilizationResult(
            batchID: batch3,
            utilization: ["cpu": ["total_load": 14], "memory": ["real_usage": 38]],
            diagnostic: utilDiag3
        ))
        XCTAssertEqual(coordinator.status.cpu, 14.0)
        XCTAssertFalse(coordinator.utilizationIsStale)
        XCTAssertEqual(coordinator.utilizationBatchID, batch3)
    }
}

final class TVQuickConnectTests: XCTestCase {
    override func tearDown() { TVDSMStub.reply = nil; super.tearDown() }
    func testQuickConnectWaitsForApprovalThenExchangesSecretForSeparateTVAccount() async throws {
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [TVDSMStub.self]
        let session = URLSession(configuration: config); defer { session.invalidateAndCancel() }
        let base = URL(string: "https://media.example.test/jellyfin")!
        let client = TVJellyfinClient(server: base, deviceID: "tv-fixture", session: session)
        var approved = false, exchanges = 0
        TVDSMStub.reply = { request in
            XCTAssertNil(request.value(forHTTPHeaderField: "X-Emby-Token"))
            switch request.url!.path {
            case "/jellyfin/QuickConnect/Initiate":
                XCTAssertEqual(request.httpMethod, "POST"); XCTAssertNil(request.url?.query)
                return ["Secret": "own-secret", "Code": "123456", "Authenticated": false]
            case "/jellyfin/QuickConnect/Connect":
                XCTAssertEqual(request.httpMethod, "GET")
                XCTAssertEqual(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "own-secret")
                return ["Secret": "own-secret", "Code": "123456", "Authenticated": approved]
            case "/jellyfin/Users/AuthenticateWithQuickConnect":
                exchanges += 1; XCTAssertTrue(approved)
                XCTAssertEqual(request.httpMethod, "POST"); XCTAssertNil(request.url?.query)
                return ["AccessToken": "tv-token", "User": ["Id": "tv-user", "Name": "Fixture"]]
            default: throw TVClientError.invalidResponse
            }
        }
        let code = try await client.initiateQuickConnect(); XCTAssertEqual(code.Code, "123456")
        let pending = try await client.completeQuickConnect(code.Secret); XCTAssertNil(pending); XCTAssertEqual(exchanges, 0)
        approved = true
        let account = try await client.completeQuickConnect(code.Secret)
        XCTAssertEqual(account?.server, base); XCTAssertEqual(account?.token, "tv-token"); XCTAssertEqual(exchanges, 1)
    }
    func testQuickConnectDisabledDoesNotFallBackToPasswordOrReuseAnotherToken() async throws {
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [TVDSMStub.self]
        let session = URLSession(configuration: config); defer { session.invalidateAndCancel() }; var calls = 0
        TVDSMStub.reply = { _ in calls += 1; throw TVClientError.http(401) }
        let client = TVJellyfinClient(server: URL(string: "https://media.example.test")!, deviceID: "tv-fixture", session: session)
        do { _ = try await client.initiateQuickConnect(); XCTFail("Expected disabled server failure") }
        catch { XCTAssertEqual(calls, 1) }
    }
}

final class TVMediaHomeTests: XCTestCase {
    func testLaunchpadFocusKeepsExistingResumeNeighborAfterRefresh() {
        let removed = TVLaunchpadFocus.resume("finished")
        let neighbor = TVLaunchpadFocus.resume("queued")
        let inserted = TVLaunchpadFocus.resume("fresh")
        let previous: [TVLaunchpadFocus] = [removed, neighbor, .storage]

        XCTAssertEqual(removed.resolved(in: [inserted, neighbor, .storage], previously: previous), neighbor)
        XCTAssertEqual(neighbor.resolved(in: [neighbor, inserted, .storage], previously: previous), neighbor)
        XCTAssertEqual(removed.resolved(in: [inserted, .storage], previously: previous), inserted)
        XCTAssertEqual(removed.resolved(in: [.storage, .connection], previously: previous), .storage)
        XCTAssertNil(removed.resolved(in: [], previously: previous))
    }

    func testLaunchpadFocusPrefersNeighborInTheSameMediaColumn() throws {
        func source(_ product: MediaServiceProduct, _ mount: String) throws -> TVLaunchpadFocus {
            let url = try XCTUnwrap(URL(string: "http://127.0.0.1:1/" + mount))
            let source = try XCTUnwrap(TVLaunchpadSource(product: product, endpoint: url))
            return .source(source.id)
        }
        let video = try source(.jellyfin, "video")
        let before = try source(.navidrome, "first")
        let removed = try source(.navidrome, "removed")
        let after = try source(.subsonic, "next")
        let previous: [TVLaunchpadFocus] = [.resume("film"), video, before, removed, after, .storage]

        XCTAssertEqual(removed.resolved(in: [.resume("film"), video, before, after, .storage], previously: previous), after)
        XCTAssertEqual(removed.resolved(in: [video, before, .storage], previously: previous), before)
        XCTAssertEqual(removed.resolved(in: [video, .storage], previously: previous), video)
    }

    override func tearDown() { TVDSMStub.reply = nil; super.tearDown() }
    func testHomeRowsUseUserProgressAndRecentOrderWithoutPlaybackOrQueryCredentials() async throws {
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [TVDSMStub.self]
        let session = URLSession(configuration: config); defer { session.invalidateAndCancel() }
        let client = TVJellyfinClient(server: URL(string: "https://media.example.test/jellyfin")!, token: "private-token", userID: "viewer", deviceID: "tv", session: session)
        var paths: [String] = []
        TVDSMStub.reply = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Emby-Token"), "private-token")
            let url = try XCTUnwrap(request.url); paths.append(url.path)
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            XCTAssertEqual(query.first { $0.name == "Limit" }?.value, "12")
            XCTAssertFalse(query.contains { $0.name == "api_key" || $0.value == "private-token" })
            if url.path.hasSuffix("/Resume") {
                return ["Items": [["Id": "movie", "Name": "Fixture", "Type": "Movie", "RunTimeTicks": 6_000_000_000, "UserData": ["PlaybackPositionTicks": 1_200_000_000]]]]
            }
            XCTAssertEqual(query.first { $0.name == "SortBy" }?.value, "DateCreated")
            XCTAssertEqual(query.first { $0.name == "SortOrder" }?.value, "Descending")
            XCTAssertEqual(query.first { $0.name == "Recursive" }?.value, "true")
            return ["Items": []]
        }
        let resume = try await client.homeItems(resuming: true)
        XCTAssertEqual(resume.first?.resumeSeconds, 120)
        let recent = try await client.homeItems(resuming: false); XCTAssertTrue(recent.isEmpty)
        XCTAssertEqual(paths, ["/jellyfin/Users/viewer/Items/Resume", "/jellyfin/Users/viewer/Items"])
    }
    func testPhoneManagementURLsExcludeCredentialsAndNonWebRoutes() throws {
        let service = TVDiscoveredService(id: "container:fixture", name: "Fixture", detail: "image:1", kind: "容器", running: true, ports: [8080], endpoints: [
            URL(string: "https://nas.example.test/service")!, URL(string: "https://u:p@nas.example.test/")!,
            URL(string: "file:///tmp/private")!, URL(string: "https://nas.example.test/?_sid=secret")!,
            URL(string: "https://nas.example.test/?api_key=secret")!])
        XCTAssertEqual(service.managementEndpoints.map(\.absoluteString), ["https://nas.example.test/service"])
    }
    func testEpisodeUsesSeriesPosterWithoutChangingPlaybackItemAndMissingPosterFallsBack() throws {
        let episode = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"episode-9","Name":"Episode title","Type":"Episode","SeriesId":"series","SeriesName":"Show","SeriesPrimaryImageTag":"poster-tag","IndexNumber":9}"#.utf8))
        XCTAssertEqual(episode.Id, "episode-9")
        XCTAssertEqual(episode.posterID, "series")
        XCTAssertEqual(episode.posterTitle, "Show")
        XCTAssertEqual(episode.posterSubtitle, "第9集 · Episode title")
        let missing = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"episode-no-poster","Name":"Episode title","Type":"Episode","SeriesId":"series"}"#.utf8))
        XCTAssertEqual(missing.posterID, missing.Id)
        let client = TVJellyfinClient(server: URL(string: "https://media.example.test/jellyfin")!, token: "image-token", userID: "viewer", deviceID: "tv")
        let url = client.imageURL(episode.posterID)
        XCTAssertEqual(url.path, "/jellyfin/Items/series/Images/Primary")
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
        XCTAssertEqual(query.first { $0.name == "maxWidth" }?.value, "1000")
        XCTAssertEqual(query.first { $0.name == "quality" }?.value, "92")
    }
    func testDetailDecodesCreditsWithMissingPersonIDAndSimilarItemsUseCurrentUser() async throws {
        let data = Data(#"{"Id":"movie","Name":"Fixture","Genres":["Action"],"CommunityRating":8.1,"People":[{"Name":"No ID","Role":"Lead","Type":"Actor"},{"Id":"director","Name":"Director","Type":"Director"}],"Studios":[{"Name":"Studio"}]}"#.utf8)
        let item = try JSONDecoder().decode(TVMediaItem.self, from: data)
        XCTAssertEqual(item.People?.count, 2); XCTAssertNil(item.People?.first?.Id)
        XCTAssertEqual(item.People?.first?.id, "No IDLead"); XCTAssertEqual(item.CommunityRating, 8.1)
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [TVDSMStub.self]
        let session = URLSession(configuration: config); defer { session.invalidateAndCancel() }
        TVDSMStub.reply = { request in
            XCTAssertEqual(request.url?.path, "/jellyfin/Items/movie/Similar")
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!
            XCTAssertEqual(query.first { $0.name == "UserId" }?.value, "viewer")
            XCTAssertEqual(query.first { $0.name == "Limit" }?.value, "12")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Emby-Token"), "private-token")
            return ["Items": [["Id": "other", "Name": "Another movie", "ProductionYear": 2000]]]
        }
        let client = TVJellyfinClient(server: URL(string: "https://media.example.test/jellyfin")!, token: "private-token", userID: "viewer", deviceID: "tv", session: session)
        let similar = try await client.similar("movie"); XCTAssertEqual(similar.first?.Id, "other")
    }
}

final class TVSubtitleGeometryTests: XCTestCase {
    func testLetterboxUsesVideoBoundsRatherThanTheScreenBottom() throws {
        let screen = CGSize(width: 1920, height: 1080)
        let rect = try XCTUnwrap(SubtitleViewportGeometry.videoRect(viewport: screen,
            video: CGSize(width: 3840, height: 1632)))
        XCTAssertEqual(rect, CGRect(x: 0, y: 132, width: 1920, height: 816))
        XCTAssertEqual(SubtitleViewportGeometry.bottomInset(viewport: screen,
            videoRect: rect, screenBottomInset: 60), 12)
    }
    func testAuthoredBitmapGeometryPreservesCanvasAndFillCrop() throws {
        let viewport = CGSize(width: 960, height: 540)
        let frame = try XCTUnwrap(SubtitleViewportGeometry.videoFrame(viewport: viewport,
            video: CGSize(width: 3840, height: 2160)))
        XCTAssertEqual(SubtitleViewportGeometry.imageRect(origin: CGPoint(x: 96, y: 54),
            image: CGSize(width: 120, height: 60), canvas: CGSize(width: 1920, height: 1080),
            videoFrame: frame), CGRect(x: 48, y: 27, width: 60, height: 30))
        let fill = try XCTUnwrap(SubtitleViewportGeometry.videoFrame(viewport: CGSize(width: 1920, height: 1080),
            video: CGSize(width: 1440, height: 1080), fillsScreen: true))
        XCTAssertEqual(fill, CGRect(x: 0, y: -180, width: 1920, height: 1440))
        let top = try XCTUnwrap(SubtitleViewportGeometry.imageRect(origin: .zero,
            image: CGSize(width: 120, height: 60), canvas: CGSize(width: 1440, height: 1080), videoFrame: fill))
        XCTAssertEqual(top, CGRect(x: 0, y: -180, width: 160, height: 80),
            "An offscreen authored cue is cropped, not squeezed into the visible rectangle")
        XCTAssertNil(SubtitleViewportGeometry.imageRect(origin: CGPoint(x: CGFloat.nan, y: 0),
            image: CGSize(width: 120, height: 60), canvas: CGSize(width: 1920, height: 1080), videoFrame: frame))
    }

    func testFillUsesVisibleIntersectionAndUnknownDimensionsStayAbsent() {
        let screen = CGSize(width: 1920, height: 1080)
        XCTAssertEqual(SubtitleViewportGeometry.videoRect(viewport: screen,
            video: CGSize(width: 1440, height: 1080), fillsScreen: true),
            CGRect(origin: .zero, size: screen))
        XCTAssertNil(SubtitleViewportGeometry.videoRect(viewport: screen, video: .zero))
        XCTAssertNil(SubtitleViewportGeometry.videoRect(viewport: screen,
            video: CGSize(width: CGFloat.infinity, height: 1080)))
    }
}

final class TVISOAudioSwitchDelayTests: XCTestCase {
    private final class Evidence: @unchecked Sendable {
        struct Event {
            let name: String
            let fields: [String: String]
            let time: TimeInterval
        }
        private let lock = NSLock()
        private var events: [Event] = []
        private var firstPacket: TimeInterval?
        private var seekTarget: TimeInterval = 0
        private var heldReserve = false
        private var heldVideo = false

        func record(_ name: String, _ fields: [String: String] = [:]) {
            let event = Event(name: name, fields: fields, time: CACurrentMediaTime())
            lock.withLock {
                if name == "seekRequested", let target = fields["target"].flatMap(Double.init) { seekTarget = target }
                events.append(event)
            }
        }

        func snapshot() -> [Event] { lock.withLock { events } }

        func delayFirstVideo(at pts: TimeInterval) -> TimeInterval {
            lock.withLock {
                guard !heldVideo else { return 0 }
                heldVideo = true
                events.append(Event(name: "holdFirstVideo", fields: ["pts": String(pts)], time: CACurrentMediaTime()))
                return 0.65
            }
        }

        func delayPacket(at pts: TimeInterval, initialDelay: TimeInterval = 0.45) -> TimeInterval {
            lock.withLock {
                if let firstPacket {
                    guard !heldReserve, pts >= max(firstPacket, seekTarget) + 0.48 else { return 0 }
                    heldReserve = true
                    events.append(Event(name: "holdFollowingPackets", fields: ["pts": String(pts)], time: CACurrentMediaTime()))
                    return 0.9
                }
                firstPacket = pts
                events.append(Event(name: "holdFirstPacket", fields: ["pts": String(pts)], time: CACurrentMediaTime()))
                return initialDelay
            }
        }
    }

    func testRangePhaseReportsLateCompletionsAndDistinctTimeoutAndCancellation() throws {
        let evidence = Evidence()
        let phase = ISOPlaybackProxy.SeekRangeTrace(id: "test", generation: "7", phase: "demux", log: evidence.record)
        let tickets = (0..<8).map { phase.begin(virtual: Int64($0), source: Int64($0), count: 1) }
        for ticket in tickets.prefix(5) { phase.complete(ticket, error: nil) }
        phase.seal(reason: "demuxComplete")
        phase.complete(tickets[5], error: URLError(.timedOut))
        phase.complete(tickets[6], error: CancellationError())
        phase.complete(tickets[7], error: URLError(.cancelled))
        let events = evidence.snapshot()
        XCTAssertEqual(events.filter { $0.name == "rangeStarted" }.count, 6)
        let summaries = events.filter { $0.name == "rangePhaseSummary" }
        XCTAssertEqual(summaries.map { $0.fields["pending"] }, ["3", "0"])
        let fields = try XCTUnwrap(summaries.last?.fields)
        XCTAssertEqual(fields["phaseMs"], summaries.first?.fields["phaseMs"])
        XCTAssertEqual(fields["requested"], "8")
        XCTAssertEqual(fields["timedOut"], "1")
        XCTAssertEqual(fields["cancelled"], "2")
        XCTAssertEqual(fields["outcomes"], "cancelledTask=1,cancelledURLSession=1,returned=5,urlSessionTimedOut=1")
    }

    func testEarlyRecoveryRequiresAlignedContiguousDecodedPTS() {
        func reserve(_ spans: [(Double, Double)]) -> DecodedReserve {
            DecodedReserve(count: spans.count, intervals: spans.compactMap { DecodedInterval(start: $0.0, duration: $0.1) })
        }
        let audio = reserve([(9.99, 0.60)])
        XCTAssertEqual(AudioSwitchDecodedQueues(audio: audio, video: reserve([(10.68, 0.50)])).blocker(at: 10),
                       "videoStartsAfterTargetWindow")
        XCTAssertEqual(AudioSwitchDecodedQueues(audio: audio, video: reserve([(10, 0.10), (10.20, 0.35)])).blocker(at: 10),
                       "videoDecodedReserve")
        XCTAssertEqual(AudioSwitchDecodedQueues(audio: reserve([(10.04, 0.10)]), video: reserve([(10.01, 0.40)])).blocker(at: 10),
                       "newAudioDecodedReserve")
        XCTAssertNil(AudioSwitchDecodedQueues(audio: audio, video: reserve([(10.22, 0.30)])).blocker(at: 10))
    }

    @MainActor func testPlayingSwitchWithDelayedISOByteRange() async throws {
        try await runSwitch(delayRange: true)
    }

    @MainActor func testPlayingSwitchWithDelayedAudioPacketSupply() async throws {
        try await runSwitch(delayRange: false)
    }

    @MainActor func testPlayingSwitchWaitsForDelayedPresentableVideo() async throws {
        try await runSwitch(delayRange: false, delayVideo: true)
    }

    @MainActor func testAudioSwitchDoesNotResumeAfterUserPausesWhileWaitingForVideo() async throws {
        try await runSwitch(delayRange: false, delayVideo: true, pauseDuringSwitch: true)
    }

    @MainActor func testSupersededSwitchOnlyOutputsAudioFromLatestGeneration() async throws {
        try await runSwitch(delayRange: false, delayVideo: true, supersede: true)
    }

    private struct LongGOPAnchor {
        let time: TimeInterval
        let nextKeyframe: TimeInterval
        let usesShortReserve: Bool
    }

    @MainActor func testLongGOPSwitchJustBeforeKeyframeCanUseShortReserve() async throws {
        try await runSwitch(delayRange: false, longGOPAnchor: .init(time: 2.82, nextKeyframe: 3.005333, usesShortReserve: true))
    }

    @MainActor func testLongGOPSwitchJustAfterKeyframeWaitsForSteadyBuffer() async throws {
        try await runSwitch(delayRange: false, longGOPAnchor: .init(time: 3.08, nextKeyframe: 6.005333, usesShortReserve: false))
    }

    @MainActor private func runSwitch(delayRange: Bool, delayVideo: Bool = false,
                                      pauseDuringSwitch: Bool = false, supersede: Bool = false,
                                      longGOPAnchor: LongGOPAnchor? = nil) async throws {
        let resource = longGOPAnchor == nil ? "audio-switch-intra" : "audio-switch-long-gop"
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: resource, withExtension: "m2ts"))
        let bytes = try Data(contentsOf: fixture)
        var transport = Data()
        // Pad with legal null packets so seeking leaves FFmpeg's in-memory IO window.
        let null = Data([0, 0, 0, 0, 0x47, 0x1f, 0xff, 0x10] + Array(repeating: 255, count: 184))
        for offset in stride(from: 0, to: bytes.count, by: 192) {
            transport.append(bytes[offset..<min(offset + 192, bytes.count)])
            for _ in 0..<3 { transport.append(null) }
        }
        let origin = try TVAudioRangeOrigin(transport)
        defer { origin.stop() }
        await fulfillment(of: [origin.ready], timeout: 3)
        let url = try await ISOPlaybackProxy.shared.register(sourceURL: try XCTUnwrap(origin.url),
            allowsSelfSignedCertificates: false, segments: [ISOSegment(sourceOffset: 0, length: Int64(transport.count))], fileExtension: "m2ts")
        defer { ISOPlaybackProxy.shared.unregister(url) }

        let evidence = Evidence()
        let options = KSOptions()
        options.registerRemoteControll = false
        options.autoSelectEmbedSubtitle = false
        options.hardwareDecode = false
        options.decoderOptions["threads"] = 1
        options.forcedInputFormatName = "mpegts"
        options.prefersTimestampSeeking = true
        options.isAccurateSeek = true
        options.preferredForwardBufferDuration = 1
        options.maxBufferDuration = 6
        options.formatContextOptions["seekable"] = 1
        let log: (String, [String: String]) -> Void = { evidence.record($0, $1) }
        options.seekDiagnostic = { event, fields in
            log(event, fields)
            if event == "nativeSeekStarted", delayRange { origin.delayNextRange() }
            ISOPlaybackProxy.shared.traceSeekRange(for: url, event: event, fields: fields, log: log)
        }
        options.audioPCMDequeued = { id, pts, _ in evidence.record("pcm", ["track": String(id), "pts": String(pts)]) }

        let controls = TVKSPlaybackControls()
        controls.restoreIntent(playing: true, muted: false, rate: 1, fillsScreen: false)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previousKey = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView:
            KSVideoPlayerSurface(coordinator: controls.coordinator, url: url, options: options))
        window.makeKeyAndVisible()
        controls.start()
        defer {
            controls.stop()
            window.isHidden = true
            previousKey?.makeKey()
        }
        let started = await wait { controls.audio.count == 2 && controls.seconds >= 1.2 }
        XCTAssertTrue(started)
        guard started else { return }
        let next = controls.audio[1].id
        if delayVideo {
            options.audioSwitchVideoDecodeDelayForTesting = { _, pts in evidence.delayFirstVideo(at: pts) }
        }
        if !delayRange, !pauseDuringSwitch, !supersede, longGOPAnchor?.usesShortReserve ?? true {
            options.audioPacketSupplyDelayForTesting = { id, pts in
                id == Int32(next) ? evidence.delayPacket(at: pts, initialDelay: delayVideo || longGOPAnchor != nil ? 0 : 0.45) : 0
            }
        }
        let videoBeforeSwitch = options.lastDiagnosticVideoPTS ?? 0
        if let longGOPAnchor {
            // Fix the native seek anchor while playing, independent of scheduling
            // of a UI tap or integer-second overlay. Use the real ISO seek path.
            let layer = try XCTUnwrap(controls.coordinator.playerLayer)
            let player = try XCTUnwrap(layer.player as? KSMEPlayer)
            let track = try XCTUnwrap(player.tracks(mediaType: .audio).first { Int($0.trackID) == next })
            XCTAssertTrue(layer.wantsPlayback)
            XCTAssertTrue(player.selectAudioTrackForSeek(track))
            evidence.record("audioSelected", ["track": String(next)])
            controls.seekToAbsolute(longGOPAnchor.time, on: layer, synchronizingTracks: true, playingAudioTrackID: Int32(next))
        } else {
            controls.selectAudio(next)
        }
        if pauseDuringSwitch || supersede {
            let waitingForVideo = await wait { evidence.snapshot().contains { $0.name == "holdFirstVideo" } }
            XCTAssertTrue(waitingForVideo)
            if supersede {
                controls.selectAudio(controls.audio[0].id)
            } else {
                controls.toggle()
                XCTAssertFalse(controls.playing)
                let playableWhilePaused = await wait {
                    evidence.snapshot().contains { $0.name == "playableAfterSeek" }
                }
                XCTAssertTrue(playableWhilePaused)
                XCTAssertFalse(controls.playing)
                XCTAssertFalse(evidence.snapshot().contains { $0.name == "firstPCMDequeued" })
                controls.toggle()
            }
        }
        let finalTrack = supersede ? controls.audio[0].id : next
        let recovered = await wait {
            let events = evidence.snapshot()
            let resumed = events.last { $0.name == "demuxSeek" }
            let videoAdvanced = events.contains { event in
                guard event.name == "playbackClock", let submittedPTS = event.fields["videoPTS"].flatMap(Double.init) else { return false }
                guard let longGOPAnchor else { return submittedPTS > videoBeforeSwitch + 0.15 }
                guard event.fields["id"] == resumed?.fields["id"],
                      let origin = resumed?.fields["originPTS"].flatMap(Double.init),
                      let clock = event.fields["time"].flatMap(Double.init) else { return false }
                let mediaPTS = submittedPTS - origin
                return mediaPTS >= longGOPAnchor.nextKeyframe - 0.001 && abs(clock - mediaPTS) < 0.25
            }
            return events.contains { $0.name == "firstPCMDequeued" && $0.fields["track"] == String(finalTrack) }
                && videoAdvanced
                && (delayRange || controls.seconds > (events.last { $0.name == "seekRequested" }?.fields["target"].flatMap(Double.init) ?? 0) + 0.8)
        }
        let events = evidence.snapshot()
        for event in events where event.name != "pcm" {
            print("AudioSwitch \(longGOPAnchor.map { "gop-\($0.time)" } ?? (delayRange ? "range" : "supply")) \(event.name) time=\(event.time) \(event.fields)")
        }
        XCTAssertTrue(recovered)
        let selected = try XCTUnwrap(events.last { $0.name == "audioSelected" })
        let seek = try XCTUnwrap(events.last { $0.name == "demuxSeek" })
        let current = events.filter { $0.fields["id"] == seek.fields["id"] }
        let packet = try XCTUnwrap(current.first { $0.name == "firstAudioPacket" })
        let frame = try XCTUnwrap(current.first { $0.name == "firstFrameReady" && $0.fields["media"] == "soun" })
        let video = try XCTUnwrap(current.first { $0.name == "firstFrameReady" && $0.fields["media"] == "vide" })
        let output = try XCTUnwrap(current.first { $0.name == "firstPCMDequeued" })
        let pull = try XCTUnwrap(current.last { $0.name == "audioOutputPull" })
        let playable = try XCTUnwrap(current.first { $0.name == "playableAfterSeek" })
        XCTAssertEqual(seek.fields["id"], output.fields["id"])
        for event in [packet, frame, video, pull] { XCTAssertEqual(event.fields["id"], seek.fields["id"]) }
        XCTAssertEqual(pull.fields["frameTrack"], String(finalTrack))
        XCTAssertEqual(playable.fields["track"], String(finalTrack))
        XCTAssertEqual(playable.fields["generation"], seek.fields["generation"])
        XCTAssertGreaterThan(Double(playable.fields["audioDecodedSeconds"] ?? "") ?? 0, 0)
        XCTAssertGreaterThan(Double(playable.fields["videoDecodedSeconds"] ?? "") ?? 0, 0)
        XCTAssertLessThanOrEqual(playable.time, output.time)
        XCTAssertLessThanOrEqual(seek.time, packet.time)
        XCTAssertLessThanOrEqual(packet.time, frame.time)
        XCTAssertLessThanOrEqual(frame.time, output.time)
        XCTAssertLessThanOrEqual(video.time, output.time)
        XCTAssertLessThanOrEqual(pull.time, output.time)
        XCTAssertTrue(events.filter { $0.name == "pcm" && $0.time >= seek.time }.allSatisfy { $0.fields["track"] == String(finalTrack) })
        let phases = current.filter { $0.name == "rangePhaseSummary" && $0.fields["final"] == "true" }
        for phase in ["demux", "supply"] {
            let summary = try XCTUnwrap(phases.first { $0.fields["phase"] == phase })
            XCTAssertEqual(summary.fields["requested"], summary.fields["completed"])
            XCTAssertEqual(summary.fields["pending"], "0")
            XCTAssertNotNil(Double(summary.fields["phaseMs"] ?? ""))
            XCTAssertNotNil(Double(summary.fields["sumRequestMs"] ?? ""))
        }
        if let longGOPAnchor {
            let read = try XCTUnwrap(current.first { $0.name == "firstPacket" && $0.fields["media"] == "vide" })
            let key = try XCTUnwrap(current.first { $0.name == "firstVideoKeyPacket" })
            let requestedPTS = try XCTUnwrap(seek.fields["requestedReadFrom"].flatMap(Double.init))
            let readPTS = try XCTUnwrap(read.fields["time"].flatMap(Double.init))
            let keyPTS = try XCTUnwrap(key.fields["time"].flatMap(Double.init))
            let firstVideoPTS = try XCTUnwrap(video.fields["time"].flatMap(Double.init))
            let demuxByte = try XCTUnwrap(seek.fields["byteAfterSeek"].flatMap(Int64.init))
            let readByte = try XCTUnwrap(read.fields["byte"].flatMap(Int64.init))
            let keyByte = try XCTUnwrap(key.fields["byte"].flatMap(Int64.init))
            XCTAssertEqual(requestedPTS, longGOPAnchor.time, accuracy: 0.001)
            XCTAssertEqual(seek.fields["result"], "0")
            XCTAssertGreaterThanOrEqual(demuxByte, 0)
            XCTAssertGreaterThanOrEqual(readByte, demuxByte)
            XCTAssertLessThan(readByte, keyByte)
            XCTAssertLessThan(readPTS, keyPTS)
            XCTAssertEqual(read.fields["key"], "false")
            XCTAssertEqual(firstVideoPTS, keyPTS, accuracy: 0.001)
            XCTAssertEqual(keyPTS, longGOPAnchor.nextKeyframe, accuracy: 0.005)
            XCTAssertEqual(video.fields["presentable"], "true")
            XCTAssertEqual(key.fields["generation"], seek.fields["generation"])
            let videoOffset = firstVideoPTS - longGOPAnchor.time
            let audioSeconds = try XCTUnwrap(playable.fields["audioDecodedSeconds"].flatMap(Double.init))
            let videoSeconds = try XCTUnwrap(playable.fields["videoDecodedSeconds"].flatMap(Double.init))
            if longGOPAnchor.usesShortReserve {
                XCTAssertGreaterThan(videoOffset, 0)
                XCTAssertLessThanOrEqual(videoOffset, 0.25)
                XCTAssertEqual(playable.fields["reason"], "decodedAudioSwitchReserve")
                XCTAssertGreaterThanOrEqual(min(audioSeconds, videoSeconds), 0.25)
            } else {
                XCTAssertGreaterThan(videoOffset, 0.25)
                XCTAssertEqual(playable.fields["earlyBlocker"], "videoStartsAfterTargetWindow")
                XCTAssertEqual(playable.fields["reason"], "steadyBuffer")
            }
        } else if supersede {
            XCTAssertEqual(Set(events.filter { $0.name == "demuxSeek" }.compactMap { $0.fields["id"] }).count, 2)
            XCTAssertTrue(events.filter { $0.name == "firstPCMDequeued" }.allSatisfy { $0.fields["id"] == seek.fields["id"] })
        } else if delayVideo {
            let hold = try XCTUnwrap(events.first { $0.name == "holdFirstVideo" })
            let wait = try XCTUnwrap(current.first {
                $0.name == "audioSwitchBufferWait" && $0.fields["reason"] == "presentableVideoMissing"
            })
            XCTAssertLessThan(wait.time, video.time)
            XCTAssertGreaterThanOrEqual(video.time - hold.time, 0.60)
            XCTAssertEqual(wait.fields["videoMatchedFrames"], "0")
            if !pauseDuringSwitch {
                XCTAssertEqual(playable.fields["reason"], "decodedAudioSwitchReserve")
                let held = try XCTUnwrap(events.first { $0.name == "holdFollowingPackets" })
                XCTAssertLessThan(playable.time, held.time + 0.85)
            } else {
                let intents = events.filter { $0.name == "playIntent" }
                XCTAssertEqual(intents.map { $0.fields["play"] }, ["false", "true"])
                if let resumed = intents.last { XCTAssertGreaterThan(output.time, resumed.time) }
            }
        }
        if delayRange {
            let start = try XCTUnwrap(events.first { $0.name == "rangeStarted" && $0.fields["phase"] == "demux" })
            let end = try XCTUnwrap(events.first { $0.name == "rangeReturned" && $0.fields["phase"] == "demux" })
            XCTAssertEqual(start.fields["id"], seek.fields["id"])
            XCTAssertEqual(start.fields["request"], end.fields["request"])
            XCTAssertGreaterThanOrEqual(end.time - start.time, 0.55)
            XCTAssertLessThanOrEqual(end.time, seek.time)
            let summary = try XCTUnwrap(phases.first { $0.fields["phase"] == "demux" })
            XCTAssertGreaterThan(Int(summary.fields["requested"] ?? "") ?? 0, 6)
            XCTAssertGreaterThan(Double(summary.fields["sumRequestMs"] ?? "") ?? 0, 550)
        } else if !delayVideo && longGOPAnchor == nil {
            XCTAssertLessThan(seek.time - selected.time, 0.45)
            XCTAssertGreaterThanOrEqual(packet.time - seek.time, 0.4)
            XCTAssertEqual(playable.fields["reason"], "decodedAudioSwitchReserve")
            let hold = try XCTUnwrap(events.first { $0.name == "holdFollowingPackets" })
            XCTAssertLessThan(output.time, hold.time + 0.8, "Decoded queues should resume before the steady reserve arrives")
        }
    }

    @MainActor private func wait(_ predicate: () -> Bool) async -> Bool {
        let deadline = CACurrentMediaTime() + 10
        repeat {
            if predicate() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        } while CACurrentMediaTime() < deadline
        return false
    }
}

private actor TVEmbyActionTransport {
    private var responses: [PublicMediaServiceResponse]
    private var pause: XCTestExpectation?
    private var continuation: CheckedContinuation<Void, Never>?
    private(set) var requests: [URLRequest] = []

    init(_ responses: [PublicMediaServiceResponse], paused: XCTestExpectation? = nil) {
        self.responses = responses
        self.pause = paused
    }

    func send(_ request: URLRequest) async throws -> PublicMediaServiceResponse {
        requests.append(request)
        if let pause {
            self.pause = nil
            await withCheckedContinuation {
                continuation = $0
                pause.fulfill()
            }
        }
        guard !responses.isEmpty else { throw URLError(.badServerResponse) }
        return responses.removeFirst()
    }

    func release() {
        continuation?.resume()
        continuation = nil
    }
}

private final class TVAudioRangeOrigin: @unchecked Sendable {
    let ready = XCTestExpectation(description: "Audio Range origin listening")
    private let queue = DispatchQueue(label: "NastartTVTests.audioRange")
    private let listener: NWListener
    private let data: Data
    private var delay = false
    private var connections: [ObjectIdentifier: NWConnection] = [:]

    var url: URL? { listener.port.flatMap { URL(string: "http://127.0.0.1:\($0.rawValue)/sample.m2ts") } }

    init(_ data: Data) throws {
        self.data = data
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.stateUpdateHandler = { [weak self] state in if case .ready = state { self?.ready.fulfill() } }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { connection.cancel(); return }
            self.connections[ObjectIdentifier(connection)] = connection
            connection.start(queue: self.queue)
            self.receive(connection)
        }
        listener.start(queue: queue)
    }

    func delayNextRange() { queue.sync { delay = true } }

    func stop() {
        queue.sync {
            listener.cancel()
            connections.values.forEach { $0.cancel() }
            connections.removeAll()
        }
    }

    private func receive(_ connection: NWConnection, accumulated: Data = Data()) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] bytes, _, done, error in
            guard let self else { connection.cancel(); return }
            let request = accumulated + (bytes ?? Data())
            guard request.range(of: Data("\r\n\r\n".utf8)) != nil else {
                if !done, error == nil, request.count < 16384 { self.receive(connection, accumulated: request) }
                else { self.finish(connection) }
                return
            }
            let headers = String(decoding: request, as: UTF8.self).components(separatedBy: "\r\n")
            guard let range = headers.first(where: { $0.lowercased().hasPrefix("range: bytes=") }) else {
                self.finish(connection)
                return
            }
            let bounds = range.dropFirst("range: bytes=".count).split(separator: "-", omittingEmptySubsequences: false)
            guard bounds.count == 2, let start = Int(bounds[0]), let end = Int(bounds[1]),
                  start >= 0, end >= start, end < self.data.count else { self.finish(connection); return }
            let body = self.data[start...end]
            let header = "HTTP/1.1 206 Partial Content\r\nContent-Range: bytes \(start)-\(end)/\(self.data.count)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
            let response = Data(header.utf8) + body
            let extra = self.delay ? 0.65 : 0
            self.delay = false
            self.queue.asyncAfter(deadline: .now() + extra) { [weak self] in
                guard let self, self.connections[ObjectIdentifier(connection)] != nil else { return }
                connection.send(content: response, completion: .contentProcessed { [weak self] _ in self?.finish(connection) })
            }
        }
    }

    private func finish(_ connection: NWConnection) {
        connections.removeValue(forKey: ObjectIdentifier(connection))
        connection.cancel()
    }
}

final class TVPausedPGSPlaybackTests: XCTestCase {
    private final class Timing: @unchecked Sendable {
        struct Sample {
            let stage: String
            let track: Int32
            let pts: TimeInterval
            let time: TimeInterval
        }
        private let lock = NSLock()
        private var values: [Sample] = []
        var samples: [Sample] { lock.withLock { values } }
        func record(_ stage: String, track: Int32 = -1, pts: TimeInterval = -1,
                    time: TimeInterval = CACurrentMediaTime()) {
            lock.withLock { values.append(.init(stage: stage, track: track, pts: pts, time: time)) }
        }
    }

    @MainActor func testRealPGSRedrawsPausedSurfaceAndNewAudioWaitsForResume() async throws {
        try await verifyPausedPGSAndSeek(hardwareDecode: true)
    }

    @MainActor func testSoftwareDecodePausedPGSAndSeek() async throws {
        try await verifyPausedPGSAndSeek(hardwareDecode: false)
    }

    @MainActor private func verifyPausedPGSAndSeek(hardwareDecode: Bool) async throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "paused-pgs", withExtension: "m2ts"))
        let options = KSOptions()
        options.registerRemoteControll = false
        options.autoSelectEmbedSubtitle = false
        options.preferredForwardBufferDuration = 0.25
        options.forcedInputFormatName = "mpegts"
        options.prefersTimestampSeeking = true
        options.isAccurateSeek = true
        options.hardwareDecode = hardwareDecode
        let timing = Timing()
        options.seekDiagnostic = { event, fields in
            let details = fields.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
            print("TVSeek \(event) monotonic=\(CACurrentMediaTime()) \(details)")
        }
        options.videoDecoderSelected = { timing.record("decoder:\($0)") }
        options.pausedSeekPreviewSubmitted = { timing.record("previewSubmitted", pts: $0) }
        options.embeddedSubtitleDisplaySetDecoded = { id, pts, image, time in
            timing.record(image ? "bitmapDecoded" : "clearDecoded", track: id, pts: pts, time: time)
        }
        options.audioPCMDequeued = { id, pts, time in
            timing.record("pcmDequeued", track: id, pts: pts, time: time)
        }
        let controls = TVKSPlaybackControls()
        controls.restoreIntent(playing: false, muted: false, rate: 1, fillsScreen: false)
        let seekCompletion = controls.$isSynchronizingTracks.removeDuplicates().dropFirst().sink { waiting in
            if !waiting { timing.record("seekCompleted") }
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previousKey = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: KSVideoPlayerSurface(coordinator: controls.coordinator, url: url, options: options)
            .ignoresSafeArea().background(.black))
        window.rootViewController = host
        window.makeKeyAndVisible()
        controls.start()
        defer {
            for event in timing.samples where event.stage != "pcmDequeued" {
                print("PGS fixture \(event.stage) track=\(event.track) pts=\(event.pts) monotonic=\(event.time)")
            }
            seekCompletion.cancel()
            controls.stop()
            window.isHidden = true
            previousKey?.makeKey()
        }

        guard await waitFor({ controls.subtitles.count == 2 && controls.audio.count == 2 }) else {
            return XCTFail("Fixture did not expose its two embedded tracks of each type")
        }
        let layer = try XCTUnwrap(controls.coordinator.playerLayer)
        let eng = Int32(controls.subtitles[0].id), zho = Int32(controls.subtitles[1].id)
        let nextAudio = Int32(controls.audio[1].id)

        controls.seekToAbsolute(2, on: layer)
        guard await waitFor({ layer.player.playbackState == .paused && abs(layer.player.currentPlaybackTime - 2) < 0.15 }) else {
            return XCTFail("Fixture did not reach active cue PTS 2")
        }
        var displayedTracks = Set<Int32>()
        for track in [eng, -1, eng, zho, eng, zho] {
            let requested = CACurrentMediaTime()
            let generation = controls.seekGeneration
            timing.record("selected", track: track, pts: layer.player.currentPlaybackTime, time: requested)
            controls.selectSubtitle(Int(track))
            let expected = track == eng ? "yellow" : (track == zho ? "red" : "none")
            let shown = await waitFor({ self.subtitlePixels(in: host.view) == expected })
            if shown { timing.record("firstPixels:\(expected)", track: track, pts: layer.player.currentPlaybackTime) }
            let displayed = controls.coordinator.subtitleModel.parts.map { "\($0.start) \($0.image?.size ?? .zero) \($0.origin) \($0.imageCanvasSize)" }
            let attachment = XCTAttachment(image: capture(host.view))
            attachment.name = "paused-pgs-\(expected)-\(track)"; attachment.lifetime = .keepAlways
            add(attachment)
            XCTAssertTrue(shown, "Expected \(expected) at PTS 2. Model: \(displayed). Events: \(timing.samples.filter { $0.time >= requested }.map(\.stage))")
            if track >= 0 {
                if displayedTracks.insert(track).inserted {
                    XCTAssertTrue(timing.samples.contains {
                        $0.stage == "bitmapDecoded" && $0.track == track && abs($0.pts - 1.255) < 0.02 && $0.time >= requested
                    }, "An unseen track must decode the cue at the known preceding PTS")
                } else {
                    XCTAssertEqual(controls.seekGeneration, generation, "Restore a previously displayed cue at this paused position")
                }
            }
            XCTAssertFalse(layer.wantsPlayback)
            XCTAssertFalse(layer.player.isPlaying)
            XCTAssertEqual(layer.player.currentPlaybackTime, 2, accuracy: 0.15)
        }

        controls.seekToAbsolute(3.75, on: layer)
        guard await waitFor({ layer.player.playbackState == .paused && abs(layer.player.currentPlaybackTime - 3.75) < 0.15 }) else {
            return XCTFail("Fixture did not reach the gap between cues")
        }
        let gapRequest = CACurrentMediaTime()
        var gapPublishedImage = false
        let gapPublication = controls.coordinator.subtitleModel.$parts.sink { parts in
            if parts.contains(where: { $0.image != nil }) { gapPublishedImage = true }
        }
        timing.record("selectedInGap", track: eng, pts: layer.player.currentPlaybackTime, time: gapRequest)
        controls.selectSubtitle(Int(eng))
        let gapSeekComplete = await waitFor({ !controls.isSynchronizingTracks })
        XCTAssertTrue(gapSeekComplete)
        let gapDecoded = await waitFor({ timing.samples.contains {
            $0.stage == "clearDecoded" && $0.track == eng && $0.pts < 3.75 && $0.time >= gapRequest
        } })
        XCTAssertTrue(gapDecoded, "The decoded clear set before the paused position should supersede the earlier image")
        gapPublication.cancel()
        XCTAssertFalse(gapPublishedImage, "An earlier display set must not flash in the gap while the decoder reads its clear set")
        XCTAssertEqual(subtitlePixels(in: host.view), "none")
        XCTAssertFalse(layer.wantsPlayback)

        let audioRequest = CACurrentMediaTime()
        timing.record("audioSelected", track: nextAudio, pts: layer.player.currentPlaybackTime, time: audioRequest)
        controls.selectAudio(Int(nextAudio))
        let audioSeekComplete = await waitFor({ !controls.isSynchronizingTracks })
        XCTAssertTrue(audioSeekComplete)
        XCTAssertFalse(timing.samples.contains { $0.stage == "pcmDequeued" && $0.track == nextAudio && $0.time >= audioRequest })
        let resume = CACurrentMediaTime()
        timing.record("resumed", pts: layer.player.currentPlaybackTime, time: resume)
        controls.toggle()
        let newAudio = await waitFor({ timing.samples.contains { $0.stage == "pcmDequeued" && $0.track == nextAudio && $0.time >= resume } })
        XCTAssertTrue(newAudio)
        if let first = timing.samples.first(where: { $0.stage == "pcmDequeued" && $0.track == nextAudio && $0.time >= resume }) {
            print("PGS fixture firstNewPCM track=\(first.track) pts=\(first.pts) monotonic=\(first.time)")
        }
        let playbackCue = await waitFor({ self.subtitlePixels(in: host.view) == "yellow" })
        XCTAssertTrue(playbackCue)
        if playbackCue { timing.record("firstResumedPixels:yellow", track: eng, pts: layer.player.currentPlaybackTime) }
        XCTAssertTrue((5.25...7.25).contains(layer.player.currentPlaybackTime))

        controls.toggle()
        let skippedFrom = layer.player.currentPlaybackTime
        let skipRequested = CACurrentMediaTime()
        timing.record("skipRequested", pts: skippedFrom, time: skipRequested)
        controls.seek(delta: 15)
        let skipped = await waitFor({
            layer.player.playbackState == .paused && abs(layer.player.currentPlaybackTime - (skippedFrom + 15)) < 0.3
        })
        XCTAssertTrue(skipped, "Expected +15 from \(skippedFrom), got \(layer.player.currentPlaybackTime)")
        if skipped { timing.record("skipClock", pts: layer.player.currentPlaybackTime) }
        // The transport stream starts at raw PTS 1.400 s.
        let output = await waitFor({ timing.samples.contains { $0.stage == "previewSubmitted" && $0.time >= skipRequested } })
        XCTAssertTrue(output, "The output API must accept a preview after +15 (hardware requested: \(hardwareDecode))")
        if let first = timing.samples.first(where: { $0.stage == "previewSubmitted" && $0.time >= skipRequested }) {
            XCTAssertEqual(first.pts - 1.4, skippedFrom + 15, accuracy: 0.3)
            XCTAssertEqual(layer.player.currentPlaybackTime, skippedFrom + 15, accuracy: 0.3)
        }
        XCTAssertFalse(layer.wantsPlayback)
        XCTAssertEqual(subtitlePixels(in: host.view), "none")

        // A playing audio switch should complete the seek, render the new track and keep the clock moving.
        let firstAudio = Int32(controls.audio[0].id)
        controls.toggle()
        let advancing = await waitFor({ layer.player.currentPlaybackTime > skippedFrom + 15.1 })
        XCTAssertTrue(advancing)
        let playingSelection = CACurrentMediaTime()
        let playingAnchor = layer.player.currentPlaybackTime
        controls.selectAudio(Int(firstAudio))
        let playingSwitch = await waitFor({ !controls.isSynchronizingTracks && controls.selectedAudio == Int(firstAudio) })
        XCTAssertTrue(playingSwitch)
        let returnedPCM = await waitFor({ timing.samples.contains {
            $0.stage == "pcmDequeued" && $0.track == firstAudio && $0.time >= playingSelection
        } })
        XCTAssertTrue(returnedPCM)
        let continued = await waitFor({ layer.player.isPlaying && layer.player.currentPlaybackTime > playingAnchor + 0.1 })
        XCTAssertTrue(continued)
    }

    @MainActor private func waitFor(_ predicate: () -> Bool) async -> Bool {
        let deadline = CACurrentMediaTime() + 5
        repeat {
            if predicate() { return true }
            try? await Task.sleep(for: .milliseconds(25))
        } while CACurrentMediaTime() < deadline
        return false
    }

    @MainActor private func subtitlePixels(in view: UIView) -> String {
        let image = capture(view)
        guard let cg = image.cgImage, let context = CGContext(data: nil, width: 2, height: 1,
            bitsPerComponent: 8, bytesPerRow: 8, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return "unavailable" }
        for (index, x) in [448.0, 1248.0].enumerated() {
            let px = Int(x * CGFloat(cg.width) / 1920), py = Int(816.0 * CGFloat(cg.height) / 1080)
            if let crop = cg.cropping(to: CGRect(x: px, y: py, width: 1, height: 1)) {
                context.draw(crop, in: CGRect(x: index, y: 0, width: 1, height: 1))
            }
        }
        let yellow = pixels[0] > 160 && pixels[1] > 160 && pixels[2] < 120
        let red = pixels[4] > 120 && Int(pixels[4]) > Int(pixels[5]) + 60
        if yellow && red { return "both" }
        if yellow { return "yellow" }
        if red { return "red" }
        return "none"
    }

    @MainActor private func capture(_ view: UIView) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: view.bounds.size, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
    }
}

@MainActor
final class TVTransportControlTests: XCTestCase {
    private func seekFixture(playing: Bool) -> (TVKSPlaybackControls, KSPlayerLayer, DeferredSeekNativePlayer) {
        let controls = TVKSPlaybackControls()
        let options = KSOptions(); options.registerRemoteControll = false
        let layer = KSPlayerLayer(url: URL(fileURLWithPath: "/unused-command-fixture.mkv"),
                                  isAutoPlay: false, options: options)
        let native = DeferredSeekNativePlayer(url: layer.url, options: options)
        layer.player = native; controls.coordinator.playerLayer = layer
        controls.restoreIntent(playing: playing, muted: false, rate: 1, fillsScreen: false)
        if playing { layer.play() } else { layer.pause() }
        controls.start()
        return (controls, layer, native)
    }

    func testPendingKSSeekRestoresLatestPlayAndRate() async {
        let (controls, layer, native) = seekFixture(playing: false)
        defer { controls.stop() }
        controls.seek(delta: 15)
        controls.toggle(); controls.setRate(1.5)
        native.completeNext(true)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertTrue(native.isPlaying)
        XCTAssertTrue(layer.wantsPlayback)
        XCTAssertEqual(native.playbackRate, 1.5)
    }

    func testTrackSynchronizationWaitsForCurrentSeekAndKeepsPause() async {
        let (controls, layer, native) = seekFixture(playing: false)
        defer { controls.stop() }
        controls.seekToAbsolute(100, on: layer, synchronizingTracks: true)
        XCTAssertTrue(controls.isSynchronizingTracks)
        controls.seek(delta: 15)
        native.completeNext(true)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertTrue(controls.isSynchronizingTracks)
        native.completeNext(true)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertFalse(controls.isSynchronizingTracks)
        XCTAssertFalse(native.isPlaying)
        XCTAssertEqual(controls.seconds, 115, accuracy: 0.01)
    }

    func testDVDVOBUsesSeekableMPEGWithPTSDurationEstimation() async throws {
        let url = URL(string: "http://127.0.0.1:1/fixture.vob")!
        let intent = PlaybackIntent(sourceKind: .webDAVFile, contentKind: .discImage,
            itemIdentity: PlaybackItemIdentity(sourceKind: .webDAVFile), displayTitle: "DVD", directURL: url)
        let plan = try await URLPlaybackSourceResolver(sourceKind: .webDAVFile, fileExtensionHint: "vob").resolve(intent)
        let options = KSOptions()
        PlaybackKSOptionsPolicy.apply(plan, to: options)
        XCTAssertEqual(options.forcedInputFormatName, "mpeg")
        XCTAssertEqual(options.formatContextOptions["seekable"] as? Int, 1)
        XCTAssertEqual(options.formatContextOptions["skip_estimate_duration_from_pts"] as? Int, 0)
        XCTAssertTrue(options.prefersTimestampSeeking)
    }

    func testMediaRemotePauseSynchronizesChromeAndScreenToggleResumesOnce() {
        let (controls, layer, native) = seekFixture(playing: true)
        defer { controls.stop() }
        layer.delegate = controls.coordinator
        var transportEvents: [String] = []
        layer.options.seekDiagnostic = { event, fields in
            if event == "mediaRemoteCommand" || event == "playIntent" {
                transportEvents.append(event + ":" + (fields["command"] ?? fields["play"] ?? "-"))
            }
        }
        let pauses = native.pauseCalls
        let plays = native.playCalls
        XCTAssertEqual(layer.handleMediaRemoteTransport(.pause), .success)
        XCTAssertFalse(layer.wantsPlayback)
        XCTAssertFalse(native.isPlaying)
        XCTAssertFalse(controls.playing)
        XCTAssertEqual(native.pauseCalls, pauses + 1)
        XCTAssertEqual(native.playCalls, plays)
        XCTAssertEqual(transportEvents, ["mediaRemoteCommand:pause"])

        controls.toggle()
        XCTAssertTrue(layer.wantsPlayback)
        XCTAssertTrue(controls.playing)
        XCTAssertTrue(native.isPlaying)
        XCTAssertEqual(native.playCalls, plays + 1)
        XCTAssertEqual(transportEvents, ["mediaRemoteCommand:pause", "playIntent:true"])
        XCTAssertEqual(native.pauseCalls, pauses + 1)
    }

    func testKSSeekCompletionUsesNativeRemoteIntentInsteadOfStaleChrome() async {
        for initiallyPlaying in [false, true] {
            let (controls, layer, native) = seekFixture(playing: initiallyPlaying)
            controls.seek(delta: 15)
            layer.delegate = nil // Exercise completion before the chrome sees the native change.
            XCTAssertEqual(layer.handleMediaRemoteTransport(initiallyPlaying ? .pause : .play), .success)
            XCTAssertEqual(controls.playing, initiallyPlaying, "fixture must leave chrome stale")
            native.completeNext(true)
            for _ in 0..<20 { await Task.yield() }
            XCTAssertEqual(native.isPlaying, !initiallyPlaying)
            XCTAssertEqual(layer.wantsPlayback, !initiallyPlaying)
            XCTAssertEqual(controls.playing, !initiallyPlaying)
            controls.stop()
        }
    }

    func testOldAndPostStopKSCallbacksNeverResumePlayback() async {
        let (controls, layer, native) = seekFixture(playing: true)
        defer { controls.stop() }
        controls.seek(delta: 15); controls.seek(delta: 15)
        controls.toggle()
        let plays = native.playCalls
        native.completeNext(true)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertFalse(native.isPlaying)
        XCTAssertFalse(layer.wantsPlayback)
        XCTAssertEqual(native.playCalls, plays)
        controls.stop()
        native.completeNext(true)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(native.playCalls, plays)
    }

    func testUnreadyKSSeekDoesNotOverwriteDesiredPlay() async {
        let (controls, layer, native) = seekFixture(playing: true)
        defer { controls.stop() }
        native.isReadyToPlay = false
        controls.seek(delta: 15)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(native.pendingCount, 0)
        XCTAssertTrue(layer.wantsPlayback)
        XCTAssertTrue(controls.playing)
    }

    func testFailedKSSeekDoesNotIntroduceAutoplay() async {
        let (controls, layer, native) = seekFixture(playing: false)
        defer { controls.stop() }
        controls.seek(delta: 15)
        native.completeNext(false)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(native.playCalls, 0)
        XCTAssertFalse(native.isPlaying)
        XCTAssertFalse(layer.wantsPlayback)
    }

    func testPendingKSSeekMustNotResumeAfterTheUserPauses() async throws {
        let controls = TVKSPlaybackControls()
        let options = KSOptions(); options.registerRemoteControll = false
        let layer = KSPlayerLayer(url: URL(fileURLWithPath: "/unused-command-fixture.mkv"),
                                  isAutoPlay: false, options: options)
        let native = DeferredSeekNativePlayer(url: layer.url, options: options)
        layer.player = native
        controls.coordinator.playerLayer = layer
        defer { controls.stop() }
        layer.play(); controls.start()
        controls.seek(delta: 15)
        XCTAssertEqual(native.pendingCount, 1)
        controls.toggle()
        XCTAssertFalse(controls.playing)
        XCTAssertFalse(layer.wantsPlayback)
        native.completeNext(true)
        for _ in 0..<20 { await Task.yield() }
        XCTAssertFalse(native.isPlaying, "the completion must apply the latest pause, not captured autoPlay")
        XCTAssertFalse(layer.wantsPlayback)
    }

    func testSeekBoundsAndUnknownTimelineDoNotEmitInvalidTargets() {
        XCTAssertEqual(TVPlayerControlsModel.seekTarget(current: 3, delta: -15, duration: 100), 0)
        XCTAssertEqual(TVPlayerControlsModel.seekTarget(current: 95, delta: 15, duration: 100), 99.9)
        XCTAssertNil(TVPlayerControlsModel.seekTarget(current: .nan, delta: 15, duration: 100))
        XCTAssertNil(TVPlayerControlsModel.seekTarget(current: 10, delta: 15, duration: .infinity))
        XCTAssertNil(TVPlayerControlsModel.seekTarget(current: 0, delta: 15, duration: 0))
    }
    func testTransportIntentSurvivesWaitingAndPausedCandidateReplacement() {
        let first = AVPlayer(), next = AVPlayer()
        let controls = TVPlayerControlsModel(); controls.attach(first)
        controls.startPlayback(); controls.setRate(1.5); controls.toggleMute()
        XCTAssertTrue(controls.wantsPlayback, "A zero decoder rate while waiting does not mean user pause")
        controls.toggle()
        XCTAssertFalse(controls.wantsPlayback)
        let snapshot = controls.runtimeSnapshot
        controls.attach(next, restoring: snapshot)
        XCTAssertFalse(controls.wantsPlayback); XCTAssertEqual(next.rate, 0)
        XCTAssertEqual(next.defaultRate, 1.5); XCTAssertTrue(next.isMuted)
        controls.detach()
    }
    func testSourceMenusDoNotOverwritePendingOtherTrackOrUseOutputOrdinals() throws {
        let player = AVPlayer(), controls = TVPlayerControlsModel(); controls.attach(player)
        let data = Data(#"{"MediaSources":[{"Id":"source","Container":"mkv","TranscodingUrl":"Videos/movie/master.m3u8","DefaultAudioStreamIndex":7,"MediaStreams":[{"Type":"Audio","Index":7},{"Type":"Audio","Index":12},{"Type":"Subtitle","Index":31}]}]}"#.utf8)
        controls.sourceRoute = try TVJellyfinClient(server: URL(string: "https://fixture.test")!, deviceID: "tv").route(JSONDecoder().decode(TVPlaybackInfo.self, from: data), itemID: "movie")
        var choices: [TVSourceSelection] = []
        controls.onSelectSource = { choices.append($0); controls.pendingSourceSelection = $0 }
        controls.selectAudio(12); controls.selectSubtitle(31)
        XCTAssertEqual(choices.last, TVSourceSelection(sourceID: "source", audioIndex: 12, subtitleIndex: 31))
        XCTAssertEqual(controls.audio.map(\.id), [7, 12]); XCTAssertEqual(controls.selectedAudio, 7, "Do not show a candidate as committed")
        controls.selectAudio(1); XCTAssertEqual(choices.count, 2)
        controls.onSelectSource = nil; controls.detach()
    }
    func testRateChoiceKeepsPausedPlayerPausedAndUsesSharedMobileOptions() {
        let player = AVPlayer()
        let controls = TVPlayerControlsModel()
        controls.attach(player)
        controls.setRate(0.5)
        XCTAssertEqual(player.defaultRate, 0.5)
        XCTAssertEqual(player.rate, 0)
        XCTAssertEqual(controls.rate, 0.5)
        controls.setRate(3)
        XCTAssertEqual(player.defaultRate, 0.5)
        controls.toggleMute()
        XCTAssertTrue(player.isMuted)
        controls.detach()
        controls.toggleMute()
        XCTAssertTrue(player.isMuted, "Detached controls must not mutate the previous player")
    }
}

/// No decoder, network or media surface. Completions are delivered only when
/// the test requests them, including after pause/reset, to control the race.
private final class DeferredSeekNativePlayer: MediaPlayerProtocol {
    weak var delegate: MediaPlayerDelegate?
    var view: UIView? { nil }
    var duration: TimeInterval { 600 }
    var fileSize: Double { 1 }
    var naturalSize: CGSize { .zero }
    var chapters: [Chapter] { [] }
    var currentPlaybackTime: TimeInterval = 100
    var playableTime: TimeInterval { 150 }
    var isReadyToPlay = true
    var seekable = true
    var playbackState: MediaPlaybackState = .paused
    var loadState: MediaLoadState = .playable
    var isPlaying: Bool { playbackState == .playing }
    var isMuted = false
    var allowsExternalPlayback = false
    var usesExternalPlaybackWhileExternalScreenIsActive = false
    var isExternalPlaybackActive: Bool { false }
    var playbackRate: Float = 1
    var playbackVolume: Float = 1
    var contentMode: UIView.ContentMode = .scaleAspectFit
    var subtitleDataSouce: SubtitleDataSouce? { nil }
    private let clockPlayer = AVPlayer()
    var playbackCoordinator: AVPlaybackCoordinator { clockPlayer.playbackCoordinator }
    var pipController: KSPictureInPictureController? { nil }
    var dynamicInfo: DynamicInfo? { nil }
    private(set) var playCalls = 0
    private(set) var pauseCalls = 0
    private var pending: [(TimeInterval, (Bool) -> Void)] = []
    var pendingCount: Int { pending.count }
    init(url: URL, options: KSOptions) {}
    func prepareToPlay() {}
    func replace(url: URL, options: KSOptions) {}
    func play() { playCalls += 1; playbackState = .playing }
    func pause() { pauseCalls += 1; playbackState = .paused }
    func shutdown() { playbackState = .stopped }
    func seek(time: TimeInterval, completion: @escaping (Bool) -> Void) {
        pending.append((time, completion))
    }
    func completeNext(_ completed: Bool) {
        guard !pending.isEmpty else { return }
        let next = pending.removeFirst()
        if completed { currentPlaybackTime = next.0 }
        next.1(completed)
    }
    func enterBackground() {}
    func enterForeground() {}
    func thumbnailImageAtCurrentTime() async -> CGImage? { nil }
    func tracks(mediaType: AVMediaType) -> [MediaPlayerTrack] { [] }
    func select(track: some MediaPlayerTrack) {}
}

@MainActor
final class TVAudioAndPictureAdaptationTests: XCTestCase {
    func testTVAudioArtworkKeepsSquareAndPortraitEdgesAndDoesNotMagnifyThumbnailsAcrossTheStage() {
        let canvas = CGSize(width: 1920, height: 1080)
        let empty = TVAudioArtworkLayout(canvas: canvas, pixels: .zero)
        XCTAssertEqual(empty.image, .zero)
        let thumbnail = TVAudioArtworkLayout(canvas: canvas, pixels: CGSize(width: 240, height: 240))
        XCTAssertFalse(thumbnail.fillsCanvas)
        XCTAssertTrue(thumbnail.isLowResolution)
        XCTAssertLessThanOrEqual(thumbnail.scale, 1.0)
        XCTAssertEqual(thumbnail.scale, 1.0, accuracy: 0.001)
        let square = TVAudioArtworkLayout(canvas: canvas, pixels: CGSize(width: 1600, height: 1600))
        let portrait = TVAudioArtworkLayout(canvas: canvas, pixels: CGSize(width: 1440, height: 2160))
        for contained in [square, portrait] {
            XCTAssertFalse(contained.fillsCanvas)
            XCTAssertEqual(contained.image.height, canvas.height * 0.68, accuracy: 0.01)
            XCTAssertLessThan(contained.image.maxY, canvas.height * 0.73)
            XCTAssertTrue(CGRect(origin: .zero, size: canvas).contains(contained.image))
        }
        let lowWide = TVAudioArtworkLayout(canvas: canvas, pixels: CGSize(width: 1280, height: 720))
        XCTAssertFalse(lowWide.fillsCanvas)
        let wide = TVAudioArtworkLayout(canvas: canvas, pixels: CGSize(width: 2560, height: 1440))
        XCTAssertTrue(wide.fillsCanvas)
        XCTAssertEqual(wide.image, CGRect(origin: .zero, size: canvas))
    }

    func testRenderYequFourArtworkStatePreviews() throws {
        let canvas = CGSize(width: 1920, height: 1080)
        let previewDir = ProcessInfo.processInfo.environment["NASTART_TV_PREVIEW_DIR"] ?? NSTemporaryDirectory()
        let outDir = URL(fileURLWithPath: previewDir, isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        func drawCover(size: CGSize, banner: Bool, lowRes: Bool) -> UIImage {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                let cg = ctx.cgContext
                let colors = banner
                    ? [UIColor(red: 0.14, green: 0.10, blue: 0.08, alpha: 1).cgColor,
                       UIColor(red: 0.56, green: 0.32, blue: 0.14, alpha: 1).cgColor,
                       UIColor(red: 0.09, green: 0.12, blue: 0.18, alpha: 1).cgColor]
                    : [UIColor(red: 0.45, green: 0.22, blue: 0.15, alpha: 1).cgColor,
                       UIColor(red: 0.18, green: 0.16, blue: 0.24, alpha: 1).cgColor,
                       UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1).cgColor]
                let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.5, 1])!
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])

                // Warm amber spotlight + piano / silhouette shape so subject & head/text preservation are visually obvious
                let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
                    UIColor(red: 0.98, green: 0.72, blue: 0.36, alpha: 0.65).cgColor,
                    UIColor.clear.cgColor
                ] as CFArray, locations: [0, 1])!
                let glowCenter = CGPoint(x: size.width * 0.50, y: size.height * 0.36)
                cg.drawRadialGradient(glow, startCenter: glowCenter, startRadius: 4, endCenter: glowCenter, endRadius: min(size.width, size.height) * 0.46, options: [])

                UIColor(white: 0.06, alpha: 0.85).setFill()
                // Head & shoulders near upper third (must not get cropped off!)
                let headR = min(size.width, size.height) * 0.11
                cg.fillEllipse(in: CGRect(x: size.width * 0.50 - headR, y: size.height * 0.18, width: headR * 2, height: headR * 2))
                cg.fill(CGRect(x: size.width * 0.34, y: size.height * 0.42, width: size.width * 0.32, height: size.height * 0.34))

                let labelAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: lowRes ? 20 : 54, weight: .bold),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.92)
                ]
                let tag = NSString(string: banner ? "NOCTURNE · 16:9 BANNER" : (lowRes ? "240px LOW-RES" : "十一月的肖邦"))
                let tagSize = tag.size(withAttributes: labelAttrs)
                tag.draw(at: CGPoint(x: (size.width - tagSize.width) / 2, y: size.height * 0.80), withAttributes: labelAttrs)
            }
        }

        let cases: [(name: String, image: UIImage?, expectFill: Bool, expectLowRes: Bool)] = [
            ("yequ_square", drawCover(size: CGSize(width: 1200, height: 1200), banner: false, lowRes: false), false, false),
            ("yequ_banner", drawCover(size: CGSize(width: 2560, height: 1440), banner: true, lowRes: false), true, false),
            ("yequ_lowres", drawCover(size: CGSize(width: 240, height: 240), banner: false, lowRes: true), false, true),
            ("yequ_noart", nil, false, false),
        ]

        for entry in cases {
            if let cg = entry.image?.cgImage {
                let plan = TVAudioArtworkLayout(canvas: canvas, pixels: CGSize(width: cg.width, height: cg.height))
                XCTAssertEqual(plan.fillsCanvas, entry.expectFill, entry.name)
                XCTAssertEqual(plan.isLowResolution, entry.expectLowRes, entry.name)
                if entry.expectLowRes {
                    XCTAssertLessThanOrEqual(plan.scale, 1.0, entry.name)
                }
            }
            let view = TVAudioStageStaticPreview(
                artworkImage: entry.image,
                title: "夜曲",
                subtitle: "周杰伦 · 十一月的肖邦",
                canvasSize: canvas
            )
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let rendered = try XCTUnwrap(renderer.uiImage, "Failed to render \(entry.name)")
            XCTAssertEqual(Int(rendered.size.width.rounded()), 1920, entry.name)
            XCTAssertEqual(Int(rendered.size.height.rounded()), 1080, entry.name)
            let png = try XCTUnwrap(rendered.pngData(), "Failed PNG for \(entry.name)")
            let url = outDir.appendingPathComponent("\(entry.name).png")
            try png.write(to: url, options: .atomic)
        }
        print("YEQU_PREVIEW_DIR=\(outDir.path)")
    }

    func testTVAudioAmbientParticlePolicyStopsWhenPausedOrHiddenAndStaysInWings() {
        XCTAssertFalse(TVAudioAmbientParticlePolicy.shouldShow(particlesEnabled: false, hasArtwork: true))
        XCTAssertFalse(TVAudioAmbientParticlePolicy.shouldShow(particlesEnabled: true, hasArtwork: false))
        XCTAssertTrue(TVAudioAmbientParticlePolicy.shouldShow(particlesEnabled: true, hasArtwork: true))

        XCTAssertTrue(TVAudioAmbientParticlePolicy.shouldAnimate(
            particlesEnabled: true,
            hasArtwork: true,
            isPlaying: true,
            stageMode: .cover,
            showingOptions: false,
            showingOverlaySheet: false,
            scenePhase: .active,
            reducesMotion: false
        ))

        let stopCases: [(String, Bool, Bool, Bool, TVAudioStageMode, Bool, Bool, ScenePhase, Bool)] = [
            ("disabled", false, true, true, .cover, false, false, .active, false),
            ("noArtwork", true, false, true, .cover, false, false, .active, false),
            ("paused", true, true, false, .cover, false, false, .active, false),
            ("lyricsOpen", true, true, true, .lyrics, false, false, .active, false),
            ("queueOpen", true, true, true, .queue, false, false, .active, false),
            ("optionsOpen", true, true, true, .cover, true, false, .active, false),
            ("sheetOpen", true, true, true, .cover, false, true, .active, false),
            ("background", true, true, true, .cover, false, false, .background, false),
            ("inactive", true, true, true, .cover, false, false, .inactive, false),
            ("reduceMotion", true, true, true, .cover, false, false, .active, true),
        ]
        for (name, enabled, hasArt, playing, mode, options, sheet, phase, reduce) in stopCases {
            XCTAssertFalse(
                TVAudioAmbientParticlePolicy.shouldAnimate(
                    particlesEnabled: enabled,
                    hasArtwork: hasArt,
                    isPlaying: playing,
                    stageMode: mode,
                    showingOptions: options,
                    showingOverlaySheet: sheet,
                    scenePhase: phase,
                    reducesMotion: reduce
                ),
                name
            )
        }

        let canvas = CGSize(width: 1920, height: 1080)
        for t in [0.0, 2.5, 6.0, 14.0, 29.0, 60.0] {
            for particle in TVAudioAmbientParticle.defaultField {
                let sample = particle.position(in: canvas, elapsedTime: t)
                XCTAssertGreaterThanOrEqual(sample.point.y, canvas.height * 0.06, "Particle must stay below top margin")
                XCTAssertLessThanOrEqual(sample.point.y, canvas.height * 0.65, "Particle must stay above dock & controls")
                if particle.wing == .left {
                    XCTAssertLessThanOrEqual(sample.point.x, canvas.width * 0.25, "Left wing must not overlap center cover")
                } else {
                    XCTAssertGreaterThanOrEqual(sample.point.x, canvas.width * 0.75, "Right wing must not overlap center cover")
                }
                XCTAssertLessThanOrEqual(sample.opacity, 0.30, "Particles must remain low luminance without flashing")
            }
        }
    }

    @MainActor func testRenderYequStaticVsParticlesAndShortVideo() async throws {
        let canvas = CGSize(width: 1920, height: 1080)
        let outDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("yequ_tv_particles_export", isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let artSize = CGSize(width: 1200, height: 1200)
        let yequCover = UIGraphicsImageRenderer(size: artSize, format: format).image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor(red: 0.45, green: 0.22, blue: 0.15, alpha: 1).cgColor,
                UIColor(red: 0.18, green: 0.16, blue: 0.24, alpha: 1).cgColor,
                UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1).cgColor
            ] as CFArray
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1])!
            cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: artSize.width, y: artSize.height), options: [])
            let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
                UIColor(red: 0.98, green: 0.72, blue: 0.36, alpha: 0.65).cgColor,
                UIColor.clear.cgColor
            ] as CFArray, locations: [0, 1])!
            let center = CGPoint(x: artSize.width * 0.50, y: artSize.height * 0.36)
            cg.drawRadialGradient(glow, startCenter: center, startRadius: 4, endCenter: center, endRadius: artSize.width * 0.46, options: [])
            UIColor(white: 0.06, alpha: 0.85).setFill()
            let headR = artSize.width * 0.11
            cg.fillEllipse(in: CGRect(x: artSize.width * 0.50 - headR, y: artSize.height * 0.18, width: headR * 2, height: headR * 2))
            cg.fill(CGRect(x: artSize.width * 0.34, y: artSize.height * 0.42, width: artSize.width * 0.32, height: artSize.height * 0.34))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 54, weight: .bold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92)
            ]
            let tag = NSString(string: "十一月的肖邦")
            let tagSize = tag.size(withAttributes: attrs)
            tag.draw(at: CGPoint(x: (artSize.width - tagSize.width) / 2, y: artSize.height * 0.80), withAttributes: attrs)
        }

        // Same-frame 1920x1080 static vs particles PNG comparison
        for (name, hasParticles, pTime) in [
            ("yequ_tv_static", false, nil as TimeInterval?),
            ("yequ_tv_particles", true, 4.5 as TimeInterval?)
        ] {
            let renderer = ImageRenderer(content: TVAudioStageStaticPreview(
                artworkImage: yequCover,
                title: "夜曲",
                subtitle: "周杰伦 · 十一月的肖邦",
                canvasSize: canvas,
                showParticles: hasParticles,
                particleTime: pTime
            ))
            renderer.scale = 1
            let img = try XCTUnwrap(renderer.uiImage)
            XCTAssertEqual(Int(img.size.width.rounded()), 1920)
            XCTAssertEqual(Int(img.size.height.rounded()), 1080)
            try XCTUnwrap(img.pngData()).write(to: outDir.appendingPathComponent("\(name).png"), options: .atomic)
        }

        // Render 4-second 24fps 1280x720 MP4 showing calm side-wing particle drift.
        let videoSize = CGSize(width: 1280, height: 720)
        let videoURL = outDir.appendingPathComponent("yequ_tv_particles.mp4")
        try? FileManager.default.removeItem(at: videoURL)
        let writer = try AVAssetWriter(outputURL: videoURL, fileType: .mp4)
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(videoSize.width),
            AVVideoHeightKey: Int(videoSize.height)
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false
        let pixelAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32ARGB),
            kCVPixelBufferWidthKey as String: Int(videoSize.width),
            kCVPixelBufferHeightKey as String: Int(videoSize.height)
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: pixelAttrs)
        XCTAssertTrue(writer.canAdd(input))
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)

        let fps = 24
        let totalFrames = fps * 4
        let rgbColorSpace = CGColorSpaceCreateDeviceRGB()
        for frame in 0..<totalFrames {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            let view = TVAudioStageStaticPreview(
                artworkImage: yequCover,
                title: "夜曲",
                subtitle: "周杰伦 · 十一月的肖邦",
                canvasSize: canvas,
                showParticles: true,
                particleTime: Double(frame) / Double(fps)
            )
            .frame(width: canvas.width, height: canvas.height)
            .scaleEffect(videoSize.width / canvas.width, anchor: .topLeading)
            .frame(width: videoSize.width, height: videoSize.height, alignment: .topLeading)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let uiImage = try XCTUnwrap(renderer.uiImage)
            let cgImage = try XCTUnwrap(uiImage.cgImage)

            var pb: CVPixelBuffer?
            let pool = try XCTUnwrap(adaptor.pixelBufferPool)
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pb)
            XCTAssertEqual(status, kCVReturnSuccess)
            let buffer = try XCTUnwrap(pb)
            CVPixelBufferLockBaseAddress(buffer, [])
            if let ctx = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer),
                width: Int(videoSize.width),
                height: Int(videoSize.height),
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: rgbColorSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
            ) {
                ctx.draw(cgImage, in: CGRect(origin: .zero, size: videoSize))
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            XCTAssertTrue(adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(frame), timescale: Int32(fps))))
        }
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed)
        let attrs = try FileManager.default.attributesOfItem(atPath: videoURL.path)
        let bytes = (attrs[.size] as? NSNumber)?.intValue ?? 0
        XCTAssertGreaterThan(bytes, 10_000)
        print("YEQU_PARTICLE_OUTPUT_DIR=\(outDir.path)")
    }

    func testTVBackgroundPlaybackPermitsPerInstanceAudioAndGuardsInterruptions() {
        // Default video options stay paused on background (global canBackgroundPlay remains false).
        let videoOptions = KSOptions()
        XCTAssertFalse(KSOptions.canBackgroundPlay)
        XCTAssertFalse(videoOptions.allowsBackgroundPlayback)
        XCTAssertTrue(KSPlayerLayer.shouldPauseOnBackground(
            globalCanBackgroundPlay: false,
            instanceAllowsBackgroundPlayback: videoOptions.allowsBackgroundPlayback
        ))

        // Per-instance music playback permits background continuation without touching global video settings.
        let audioOptions = KSOptions()
        audioOptions.allowsBackgroundPlayback = true
        XCTAssertFalse(KSOptions.canBackgroundPlay)
        XCTAssertFalse(KSPlayerLayer.shouldPauseOnBackground(
            globalCanBackgroundPlay: false,
            instanceAllowsBackgroundPlayback: audioOptions.allowsBackgroundPlayback
        ))

        // Interruption rules: paused/stopped/sleep-timer or missing .shouldResume never steal or hijack playback.
        XCTAssertFalse(TVAudioPlaybackSession.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: false, isStopped: false, pausedBySleepTimer: false, shouldResumeOption: true))
        XCTAssertFalse(TVAudioPlaybackSession.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: true, isStopped: true, pausedBySleepTimer: false, shouldResumeOption: true))
        XCTAssertFalse(TVAudioPlaybackSession.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: true, isStopped: false, pausedBySleepTimer: true, shouldResumeOption: true))
        XCTAssertFalse(TVAudioPlaybackSession.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: true, isStopped: false, pausedBySleepTimer: false, shouldResumeOption: false))
        XCTAssertTrue(TVAudioPlaybackSession.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: true, isStopped: false, pausedBySleepTimer: false, shouldResumeOption: true))
    }

    func testTVSourceScopedFavoriteAuthorizationAndNilOnUnsupported() async throws {
        var recordedPaths: [String] = []
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [TVDSMStub.self]
        let stubSession = URLSession(configuration: config)
        defer { stubSession.invalidateAndCancel() }
        TVDSMStub.reply = { request in
            if let path = request.url?.path { recordedPaths.append(path) }
            return ["subsonic-response": ["status": "ok", "version": "1.16.1"]]
        }

        let transport: SubsonicClient.Transport = { request, _ in
            let (data, response) = try await stubSession.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            return PublicMediaServiceResponse(statusCode: status, data: data)
        }

        let endpoint = URL(string: "http://navidrome.example.test:4533")!
        let unauthenticatedStore = TVNavidromeStore(
            initialServer: endpoint,
            makeClient: { try SubsonicClient(endpoint: $0, transport: transport) },
            loadSavedSession: { _ in nil }
        )
        let song = SubsonicSong(
            id: "song-1", title: "夜曲", album: "十一月的肖邦", albumId: "alb-1",
            artist: "周杰伦", track: 1, size: 1000, suffix: "flac", duration: 226, path: "/1.flac"
        )
        let unauthToggle = await unauthenticatedStore.toggleFavorite(for: song)
        XCTAssertFalse(unauthToggle.liked)
        XCTAssertNotNil(unauthToggle.error)
        XCTAssertTrue(recordedPaths.isEmpty, "Unauthorized store must never write to Navidrome")

        // Unsupported file source leaves songActions nil so UI renders zero fake heart buttons.
        let fileRequest = TVAudioTrackRequest(title: "夜曲.flac", url: URL(string: "http://127.0.0.1/1.flac")!,
                                              fileExtension: "flac", path: "/Music/1.flac", resumeKey: nil)
        XCTAssertNil(fileRequest.resolvedSongActions)

        // Navidrome authenticated store injects server-synced favorites; Audio Station stays local-only.
        let navSession = SubsonicSession(endpoint: endpoint, username: "demo", password: "pw", serverType: "Navidrome", serverVersion: "0.52")
        let authedStore = TVNavidromeStore(
            initialServer: endpoint,
            makeClient: { try SubsonicClient(endpoint: $0, transport: transport) },
            loadSavedSession: { _ in navSession }
        )
        await authedStore.restoreIfAvailable()
        recordedPaths.removeAll()
        let navActions = authedStore.songActions(for: song)
        XCTAssertTrue(navActions.favoritesSyncToServer)
        let liked = await navActions.toggleFavorite()
        XCTAssertTrue(liked.liked)
        XCTAssertNil(liked.error)
        XCTAssertTrue(recordedPaths.contains { $0.hasSuffix("rest/star.view") })

        let unliked = await navActions.toggleFavorite()
        XCTAssertFalse(unliked.liked)
        XCTAssertTrue(recordedPaths.contains { $0.hasSuffix("rest/unstar.view") })

        let audioStationBridge = AudioStationTrackActionBridge(
            song: AudioStationSong(
                id: "as-1",
                title: "夜曲",
                path: "/Audio/1.flac",
                codec: "flac",
                artist: nil,
                album: nil,
                albumArtist: nil,
                trackNumber: 1,
                discNumber: 1,
                year: nil,
                durationSeconds: 226,
                filesize: 1000
            ),
            isFavorite: { false },
            toggleFavorite: { false },
            canEditPlaylists: { false },
            loadEditablePlaylists: { [] },
            addToPlaylist: { _ in .readOnly }
        )
        XCTAssertFalse(TVAudioSongActions.audioStation(audioStationBridge).favoritesSyncToServer)
    }

    func testTVAudioPlaybackGenerationDiagnosticsAndPCMTrace() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("tv-startup-trace-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        func makeWav(name: String) throws -> URL {
            let url = dir.appendingPathComponent(name)
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_000 * 2),
                  let channel = buffer.floatChannelData?[0] else { throw CocoaError(.fileWriteUnknown) }
            buffer.frameLength = buffer.frameCapacity
            channel.update(repeating: 0, count: Int(buffer.frameLength))
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: buffer)
            return url
        }

        let r1 = TVAudioTrackRequest(title: "夜曲.wav", url: try makeWav(name: "1.wav"), fileExtension: "wav",
                                     path: "/1.wav", resumeKey: nil, durationSeconds: 2, allowsSelfSignedCertificates: false)
        let r2 = TVAudioTrackRequest(title: "晴天.wav", url: try makeWav(name: "2.wav"), fileExtension: "wav",
                                     path: "/2.wav", resumeKey: nil, durationSeconds: 2, allowsSelfSignedCertificates: false)
        let session = TVAudioPlaybackSession(requests: [r1, r2], managesEngine: false, launchOrigin: "coldStart")
        session.start()
        let first = try XCTUnwrap(session.lastStartupTrace)
        XCTAssertEqual(first.generation, 1)
        XCTAssertEqual(first.origin, "coldStart")
        XCTAssertGreaterThanOrEqual(first.queueBuiltMs, 0)
        XCTAssertGreaterThanOrEqual(first.teardownOldLayerMs, 0)

        XCTAssertTrue(session.playNext())
        let second = try XCTUnwrap(session.lastStartupTrace)
        XCTAssertEqual(second.generation, 2)
        XCTAssertEqual(second.origin, "nextTrack")
        session.stop()
    }

    func testRenderTVAlbumDetailSketch() throws {
        let canvas = CGSize(width: 1920, height: 1080)
        let outDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("yequ_tv_album_sketch_export", isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let artSize = CGSize(width: 800, height: 800)
        let cover = UIGraphicsImageRenderer(size: artSize, format: format).image { ctx in
            let cg = ctx.cgContext
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
                UIColor(red: 0.45, green: 0.22, blue: 0.15, alpha: 1).cgColor,
                UIColor(red: 0.12, green: 0.13, blue: 0.19, alpha: 1).cgColor
            ] as CFArray, locations: [0, 1])!
            cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: artSize.width, y: artSize.height), options: [])
            let label = NSString(string: "十一月的肖邦")
            label.draw(at: CGPoint(x: 210, y: 630), withAttributes: [
                .font: UIFont.systemFont(ofSize: 44, weight: .bold),
                .foregroundColor: UIColor.white
            ])
        }

        let renderer = ImageRenderer(content: TVAlbumDetailSketchView(artworkImage: cover, canvasSize: canvas))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.uiImage)
        XCTAssertEqual(Int(image.size.width.rounded()), 1920)
        XCTAssertEqual(Int(image.size.height.rounded()), 1080)
        let url = outDir.appendingPathComponent("yequ_tv_album_detail_sketch.png")
        try XCTUnwrap(image.pngData()).write(to: url, options: .atomic)
        print("TV_ALBUM_SKETCH_PATH=\(url.path)")
    }

    func testTVAudioArtworkChoosesSharpMatchingSourceAndRecordsPredecodeDimensions() throws {
        func candidate(_ source: TVAudioArtworkCandidate.Source, _ width: CGFloat, _ height: CGFloat) throws -> TVAudioArtworkCandidate {
            let size = CGSize(width: width, height: height)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            let data = UIGraphicsImageRenderer(size: size, format: format).pngData { context in
                UIColor.red.setFill()
                context.fill(CGRect(origin: .zero, size: size))
            }
            return try XCTUnwrap(TVAudioArtworkCandidate(source: source, data: data))
        }
        let tiny = try candidate(.embedded, 240, 240)
        let song = try candidate(.song, 900, 900)
        let album = try candidate(.album, 4096, 2304)
        let hdSong = try candidate(.song, 1920, 1080)
        XCTAssertEqual(album.originalPixels, CGSize(width: 4096, height: 2304))
        XCTAssertEqual(album.decodedPixels, CGSize(width: 3840, height: 2160))
        XCTAssertEqual(TVAudioArtworkCandidate.best([tiny, song])?.source, .song)
        XCTAssertEqual(TVAudioArtworkCandidate.best([tiny, song, album])?.source, .album)
        XCTAssertEqual(TVAudioArtworkCandidate.best([hdSong, album])?.source, .album)
        XCTAssertNil(TVAudioArtworkCandidate.best([]))
    }

    func testTVAudioAlbumArtworkVerifiesOriginalSongAndRejectsMixedEditions() async throws {
        let auth = AudioStationSession(baseURL: URL(string: "http://127.0.0.1:1")!,
            sid: "fixture", username: "fixture")
        let album = AudioStationAlbum(name: "合成专辑", albumArtist: "合成歌手", year: 2005)
        let rows: [[String: Any]] = [2005, 2020].enumerated().map { index, year in
            ["id": "synthetic-\(index)", "title": "合成曲目", "additional": [
                "song_tag": ["album": "合成专辑", "album_artist": "合成歌手", "year": year]
            ]]
        }
        for (listing, total, selected, expected): ([[String: Any]], Int, String, AudioStationClient.AlbumCoverIdentity) in [
            ([rows[0]], 1, "synthetic-0", .verified),
            (rows, 2, "synthetic-0", .conflictingAlbumOrEdition),
            ([rows[0]], 2, "synthetic-0", .incompleteListing),
            ([rows[0]], 1, "synthetic-unknown", .selectedSongMissing),
            ([["id": "synthetic-0", "title": "合成缺标签"]], 1, "synthetic-0", .conflictingAlbumOrEdition)
        ] {
            let payload = try JSONSerialization.data(withJSONObject: ["success": true,
                "data": ["songs": listing, "total": total]])
            let client = AudioStationClient { request in
                let url = try XCTUnwrap(request.url)
                XCTAssertEqual(url.host, "127.0.0.1")
                return (payload, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            let verified = try await client.verifyAlbumCoverIdentity(auth, album: album, selectedSongID: selected)
            XCTAssertEqual(verified, expected)
        }
    }

    @MainActor func testTVAudioSeekCoalescesRealWAVSeeksAndHonorsPauseAndFailure() async throws {
        let fixture = try TVOfflineAudioStationScene.makeAudioFixture()
        let bridge = WebDAVPlaybackSession(reader: fixture)
        defer { bridge.stop() }
        let url = try await bridge.start()
        let track = TVAudioTrackRequest(title: "合成曲目.wav", url: url, fileExtension: "wav", path: "/synthetic.wav",
            resumeKey: nil, subtitleLyricsURL: URL(string: "http://audio-stage-fixture.test/lyrics"),
            durationSeconds: 60, allowsSelfSignedCertificates: false)
        let session = TVAudioPlaybackSession(requests: [track], tagSession: TVOfflineAudioStageProtocol.session)
        defer { session.stop() }
        var targets: [Double] = []
        var submitNativeSeek: (() -> Void)?
        var failSeek: (() -> Void)?
        var reportFailureAfterNativeSeek = false
        session.seekTransportOverride = { layer, target, completion in
            targets.append(target)
            let reportsFailure = reportFailureAfterNativeSeek
            reportFailureAfterNativeSeek = false
            submitNativeSeek = {
                layer.seek(time: target, autoPlay: false) { completion(!reportsFailure && $0) }
            }
            failSeek = { completion(false) }
        }

        session.start()
        let started = await waitForAudio { session.elapsedSeconds > 0.2 }
        XCTAssertTrue(started)
        guard started else { return }
        session.seek(toSeconds: 8)
        session.jump(by: 15)
        session.jump(by: 15)
        XCTAssertEqual(targets, [8])
        XCTAssertEqual(session.elapsedSeconds, 38)
        session.togglePlayback()
        XCTAssertFalse(session.isPlaying)
        submitNativeSeek?()
        let latestSubmitted = await waitForAudio { targets.count == 2 }
        XCTAssertTrue(latestSubmitted)
        guard latestSubmitted else { return }
        XCTAssertEqual(targets, [8, 38])
        XCTAssertEqual(session.elapsedSeconds, 38)
        XCTAssertFalse(session.isPlaying)
        submitNativeSeek?()
        let settled = await waitForAudio { session.displayedLyricID == 5 }
        XCTAssertTrue(settled)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.elapsedSeconds, 38, accuracy: 0.2)
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(session.currentTrack?.id, track.id)

        session.togglePlayback()
        session.seek(toSeconds: 10)
        XCTAssertEqual(targets.last, 10)
        failSeek?()
        let recovered = await waitForAudio { session.elapsedSeconds > 38.25 }
        XCTAssertTrue(recovered)
        XCTAssertTrue(session.isPlaying)
        session.togglePlayback()
        let pausedAt = session.elapsedSeconds
        session.seek(toSeconds: 12)
        XCTAssertEqual(targets.last, 12)
        failSeek?()
        let restored = await waitForAudio { abs(session.elapsedSeconds - pausedAt) < 0.3 }
        XCTAssertTrue(restored)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.elapsedSeconds, pausedAt, accuracy: 0.3)
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(session.currentTrack?.id, track.id)

        reportFailureAfterNativeSeek = true
        session.seek(toSeconds: 25)
        submitNativeSeek?()
        let recoverySubmitted = await waitForAudio { targets.count == 6 }
        XCTAssertTrue(recoverySubmitted)
        guard recoverySubmitted, let recovery = targets.last else { return }
        XCTAssertEqual(recovery, pausedAt, accuracy: 0.3)
        submitNativeSeek?()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.elapsedSeconds, pausedAt, accuracy: 0.3)
        XCTAssertFalse(session.isPlaying)
    }

    @MainActor private func waitForAudio(_ predicate: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while !predicate() && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return predicate()
    }

    private func makeTestStore() -> (LocalPlaybackResumeStore, UserDefaults, String) {
        let suite = "TVAudioAdaptation.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (LocalPlaybackResumeStore(defaults: defaults), defaults, suite)
    }

    func testTVAudioFolderQueueBuilderMatchesLRCPlusEncodingAndResume() throws {
        let (store, defaults, suite) = makeTestStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let apis = ["SYNO.FileStation.Download": TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 2)]
        let account = TVNASAccount(server: URL(string: "https://nas.example.test:5001")!,
                                   user: "tester", sid: "sid1", apis: apis)
        let client = TVDSMClient(account: account)

        let files = [
            TVNASFile(name: "Cover.jpg", path: "/music/Cover.jpg", isdir: false, additional: nil),
            TVNASFile(name: "Track+One.flac", path: "/Podcasts/Track+One.flac", isdir: false,
                      additional: .init(size: 1024, time: nil)),
            TVNASFile(name: "Track+One.lrc", path: "/music/Track+One.lrc", isdir: false, additional: nil),
            TVNASFile(name: "TrackTwo.mp3", path: "/music/TrackTwo.mp3", isdir: false,
                      additional: .init(size: 2048, time: nil)),
        ]
        let key = TVAudioFolderQueueBuilder.resumeKey(client: client, file: files[1])
        XCTAssertEqual(
            store.save(
                key: key,
                position: 42,
                duration: 180,
                audioTrackID: nil,
                subtitleTrackID: nil,
                subtitlesDisabled: false
            ).status,
            .submitted
        )
        let saved = try XCTUnwrap(TVAudioFolderQueueBuilder.savedResume(for: files[1], client: client, resumeStore: store))
        XCTAssertEqual(saved.position, 42, accuracy: 0.1)

        let resumed = TVAudioFolderQueueBuilder.build(from: files, selected: files[1], client: client,
                                                      resumeStore: store, playFromBeginning: false)
        XCTAssertEqual(resumed.requests.count, 2)
        XCTAssertEqual(resumed.startingIndex, 0)
        XCTAssertEqual(resumed.requests[0].initialPosition, 42, accuracy: 0.1)
        XCTAssertNotNil(resumed.requests[0].subtitleLyricsURL)
        XCTAssertNotNil(resumed.requests[0].artworkURL)
        XCTAssertTrue(resumed.requests[0].artworkURL?.absoluteString.contains("Cover.jpg") ?? false)
        XCTAssertTrue(resumed.requests[0].url.absoluteString.contains("%2B"))
        XCTAssertNil(resumed.requests[1].subtitleLyricsURL)
        XCTAssertNotNil(resumed.requests[1].artworkURL)

        let chapter = TVNASFile(name: "Chapter.m4b", path: "/Books/Chapter.m4b", isdir: false, additional: nil)
        XCTAssertTrue(chapter.isAudio)
        XCTAssertTrue(chapter.isMedia)

        let songKey = TVAudioFolderQueueBuilder.resumeKey(client: client, file: files[3])
        store.save(key: songKey, position: 32, duration: 120, audioTrackID: nil,
                   subtitleTrackID: nil, subtitlesDisabled: false)
        let ordinary = TVAudioFolderQueueBuilder.build(from: files, selected: files[3], client: client,
                                                       resumeStore: store, playFromBeginning: false)
        XCTAssertEqual(ordinary.requests[1].initialPosition, 0)
        XCTAssertNil(ordinary.requests[1].resumeKey)
        XCTAssertEqual(store.entry(for: songKey)?.positionSeconds, 32)

        let restarted = TVAudioFolderQueueBuilder.build(from: files, selected: files[1], client: client,
                                                        resumeStore: store, playFromBeginning: true)
        XCTAssertEqual(restarted.requests[0].initialPosition, 0, accuracy: 0.001)
    }

    func testTVAudioSessionQueueLoopShuffleAndCompletionClearsResume() {
        let (store, defaults, suite) = makeTestStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let t1 = TVAudioTrackRequest(title: "Alpha.flac", url: URL(string: "https://nas.example.test/1.flac")!,
                                     fileExtension: "flac", path: "/music/Alpha.flac",
                                     resumeKey: "tv.audio.1", durationSeconds: 120, initialPosition: 0)
        let t2 = TVAudioTrackRequest(title: "Beta.mp3", url: URL(string: "https://nas.example.test/2.mp3")!,
                                     fileExtension: "mp3", path: "/music/Beta.mp3",
                                     resumeKey: "tv.audio.2", durationSeconds: 150, initialPosition: 35)
        XCTAssertEqual(
            store.save(
                key: "tv.audio.1",
                position: 45,
                duration: 120,
                audioTrackID: nil,
                subtitleTrackID: nil,
                subtitlesDisabled: false
            ).status,
            .submitted
        )

        let session = TVAudioPlaybackSession(requests: [t1, t2], startingIndex: 1,
                                             resumeStore: store, managesEngine: false)
        session.start()
        XCTAssertEqual(session.currentTrack?.id, t2.id)
        XCTAssertEqual(session.elapsedSeconds, 35, accuracy: 0.1)

        // > 3s on track 2 restarts track 2; second previous steps back to track 1
        XCTAssertTrue(session.playPrevious())
        XCTAssertEqual(session.currentTrack?.id, t2.id)
        XCTAssertEqual(session.elapsedSeconds, 0, accuracy: 0.1)
        XCTAssertTrue(session.playPrevious())
        XCTAssertEqual(session.currentTrack?.id, t1.id)

        // Cycle repeat modes & shuffle
        XCTAssertEqual(session.queue.repeatMode, .off)
        session.cycleRepeatMode()
        XCTAssertEqual(session.queue.repeatMode, .all)
        session.toggleShuffle()
        XCTAssertTrue(session.queue.shuffleEnabled)
        session.toggleShuffle()
        XCTAssertFalse(session.queue.shuffleEnabled)

        XCTAssertEqual(TVAudioStageMode.allCases, [.cover, .lyrics, .queue])
        let line = AudioLyricLine(id: 7, seconds: 64.5, text: "窗外的麻雀")
        session.seekToLyric(line)
        XCTAssertEqual(session.elapsedSeconds, 64.5, accuracy: 0.1)
        XCTAssertEqual(session.displayedLyricID, 7)

        // Reset repeat off & finish track 1 naturally -> resets bookmark 1 to 0 & starts track 2 at 0
        session.cycleRepeatMode() // .one
        session.cycleRepeatMode() // .off
        session.handleNaturalTrackCompletion()
        XCTAssertEqual(store.entry(for: "tv.audio.1")?.positionSeconds ?? -1, 0, accuracy: 0.001)
        XCTAssertNil(TVAudioFolderQueueBuilder.savedResumeTimeline(for: "tv.audio.1", playsFromBeginning: false, resumeStore: store))
        XCTAssertEqual(session.currentTrack?.id, t2.id)
        XCTAssertEqual(session.elapsedSeconds, 0, accuracy: 0.1)
    }

    func testTVPictureModeSupportsFitFillAndStretch() {
        let controls = TVUnifiedPlaybackControls()
        XCTAssertEqual(controls.pictureMode, .fit)
        XCTAssertFalse(controls.fillsScreen)

        controls.pictureMode = .fill
        XCTAssertTrue(controls.fillsScreen)
        controls.pictureMode = .stretch
        XCTAssertFalse(controls.fillsScreen)
        XCTAssertEqual(controls.pictureMode, .stretch)
    }

    @MainActor
    func testTVAudioSleepTimerStopsAtEndOfCurrentTrackAndCancelsOnExpiration() {
        let (store, defaults, suite) = makeTestStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let timer = PlaybackSleepTimer(clearNowPlaying: {})
        let t1 = TVAudioTrackRequest(
            title: "First Song.flac",
            url: URL(string: "https://nas.example.test/1.flac")!,
            fileExtension: "flac",
            path: "/music/First Song.flac",
            resumeKey: "tv.sleep.1",
            durationSeconds: 180,
            initialPosition: 0
        )
        let t2 = TVAudioTrackRequest(
            title: "Second Song.flac",
            url: URL(string: "https://nas.example.test/2.flac")!,
            fileExtension: "flac",
            path: "/music/Second Song.flac",
            resumeKey: "tv.sleep.2",
            durationSeconds: 180,
            initialPosition: 0
        )

        let session = TVAudioPlaybackSession(
            requests: [t1, t2],
            startingIndex: 0,
            resumeStore: store,
            managesEngine: false,
            sleepTimer: timer
        )
        session.start()
        defer { session.stop() }

        timer.select(.afterCurrentItem)
        session.handleNaturalTrackCompletion()

        // Must stop on track 1 and NOT advance to track 2.
        XCTAssertEqual(session.currentTrack?.id, t1.id)
        XCTAssertTrue(session.didFinishQueue)
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(timer.mode, .off)
    }

    @MainActor
    func testTVAudioSessionQueueAppendInsertNextMoveAndClearNotifyObserver() {
        let store = LocalPlaybackResumeStore()
        let t1 = TVAudioTrackRequest(title: "One.flac", url: URL(string: "https://nas.example.test/1.flac")!, fileExtension: "flac", path: "/1.flac", resumeKey: "tv.q.1", sourceSongID: "s1")
        let t2 = TVAudioTrackRequest(title: "Two.flac", url: URL(string: "https://nas.example.test/2.flac")!, fileExtension: "flac", path: "/2.flac", resumeKey: "tv.q.2", sourceSongID: "s2")
        let t3 = TVAudioTrackRequest(title: "Three.flac", url: URL(string: "https://nas.example.test/3.flac")!, fileExtension: "flac", path: "/3.flac", resumeKey: "tv.q.3", sourceSongID: "s3")
        let t4 = TVAudioTrackRequest(title: "Four.flac", url: URL(string: "https://nas.example.test/4.flac")!, fileExtension: "flac", path: "/4.flac", resumeKey: "tv.q.4", sourceSongID: "s4")

        var changeCount = 0
        let session = TVAudioPlaybackSession(
            requests: [t1, t2],
            startingIndex: 0,
            initialRepeatMode: .all,
            initialShuffleEnabled: false,
            onQueueChange: { _ in changeCount += 1 },
            resumeStore: store,
            managesEngine: false
        )
        session.append([t3])
        XCTAssertEqual(session.queue.playbackOrder.map(\.id), [t1.id, t2.id, t3.id])
        XCTAssertEqual(session.queue.repeatMode, .all)

        session.insertNext([t4])
        XCTAssertEqual(session.queue.playbackOrder.map(\.id), [t1.id, t4.id, t2.id, t3.id])

        session.moveTrack(id: t3.id, by: -1)
        XCTAssertEqual(session.queue.playbackOrder.map(\.id), [t1.id, t4.id, t3.id, t2.id])
        XCTAssertGreaterThanOrEqual(changeCount, 3)

        session.clearQueue()
        XCTAssertEqual(session.queue.count, 0)
        XCTAssertTrue(session.didFinishQueue)
    }

    @MainActor
    func testTVTaskSyncMigrationMuteCompleteDeleteAndAutoDetection() async throws {
        let suiteName = "com.nastart.tv.tasks.test." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let legacy = [
            TVTaskRecord(title: "Legacy Cert", due: now.addingTimeInterval(3 * 86_400), kind: "certificate", target: "nas.test"),
            TVTaskRecord(title: "Legacy Done", due: now.addingTimeInterval(-86_400), completed: true, kind: "service", target: "done.test")
        ]
        defaults.set(try JSONEncoder().encode(legacy), forKey: TVCloudSyncStore.legacyTasksKey)

        let store = TVCloudSyncStore(defaults: defaults, now: { now })
        XCTAssertEqual(store.taskWorkspace.pendingTasks.count, 1)
        XCTAssertEqual(store.taskWorkspace.completedTasks.count, 1)

        // Auto-detect expiring cert on TV and mute/delete transitions.
        await store.applyAutoDetection(
            input: TaskAutoInput(
                certificateHost: "tv.nas.local",
                certificateValidUntil: now.addingTimeInterval(4 * 86_400),
                storageTarget: "tv-nas",
                storageUsedRatio: 0.90
            )
        )
        let certID = TaskAutoDetectionEngine.stableID(forAutoKey: "cert:tv.nas.local")
        let storageID = TaskAutoDetectionEngine.stableID(forAutoKey: "storage:tv-nas")
        XCTAssertTrue(store.taskWorkspace.pendingTasks.contains { $0.id == certID && $0.isUrgent })
        XCTAssertTrue(store.taskWorkspace.pendingTasks.contains { $0.id == storageID })

        await store.setTaskMuted(certID, muted: true)
        XCTAssertTrue(store.taskWorkspace.pendingTasks.first(where: { $0.id == certID })?.isMuted == true)

        await store.deleteTask(storageID)
        XCTAssertFalse(store.taskWorkspace.pendingTasks.contains { $0.id == storageID })
        XCTAssertTrue(store.taskWorkspace.deletedTasks.contains { $0.id == storageID })

        // Re-running detection never resurrects deleted storage task.
        await store.applyAutoDetection(
            input: TaskAutoInput(
                certificateHost: "tv.nas.local",
                certificateValidUntil: now.addingTimeInterval(4 * 86_400),
                storageTarget: "tv-nas",
                storageUsedRatio: 0.90
            )
        )
        XCTAssertFalse(store.taskWorkspace.pendingTasks.contains { $0.id == storageID })
    }

    @MainActor
    func testSavedVideoLaunchpadEndpointsKeepMountAndProductScope() throws {
        let base = "http://127.0.0.1:1/\(UUID().uuidString.lowercased())"
        let emby = URL(string: base + "/emby")!
        let plex = URL(string: base + "/plex")!
        defer {
            try? TVAccountVault.clearEmbySession(endpoint: emby)
            try? TVAccountVault.clearPlexServerSession(endpoint: plex)
        }
        let session = try JSONDecoder().decode(EmbySession.self, from: Data("""
            {"endpoint":"\(emby.absoluteString)","serverID":"fixture","userID":"fixture",
             "username":"fixture","token":"fixture","authorization":"password"}
            """.utf8))
        do {
            try TVAccountVault.saveEmbySession(session)
            try TVAccountVault.savePlexServerSession(.init(endpoint: plex, serverID: "fixture",
                serverName: "fixture", token: "fixture", clientIdentifier: "fixture"))
        } catch TVClientError.keychain(-34018) {
            throw XCTSkip("Keychain entitlement unavailable in this simulator test host")
        }
        XCTAssertTrue(TVAccountVault.savedEmbyEndpoints().contains(emby))
        XCTAssertFalse(TVAccountVault.savedEmbyEndpoints().contains(plex))
        XCTAssertTrue(TVAccountVault.savedPlexEndpoints().contains(plex))
        XCTAssertFalse(TVAccountVault.savedPlexEndpoints().contains(emby))
        try TVAccountVault.clearEmbySession(endpoint: emby)
        XCTAssertFalse(TVAccountVault.savedEmbyEndpoints().contains(emby))
        XCTAssertTrue(TVAccountVault.savedPlexEndpoints().contains(plex))
    }

    @MainActor
    func testSavedSubsonicEndpointsRemainScopedToAnExactBasePath() throws {
        let key = UUID().uuidString.lowercased()
        let left = URL(string: "http://127.0.0.1:1/\(key)/left")!
        let right = URL(string: "http://127.0.0.1:1/\(key)/right")!
        let unknown = URL(string: "http://127.0.0.1:1/\(key)/unconfigured")!
        defer {
            try? TVAccountVault.clearSubsonicSession(endpoint: left)
            try? TVAccountVault.clearSubsonicSession(endpoint: right)
        }
        do {
            try TVAccountVault.saveSubsonicSession(.init(endpoint: left, username: "left", password: "fixture"))
            try TVAccountVault.saveSubsonicSession(.init(endpoint: right, username: "right", password: "fixture"))
        } catch TVClientError.keychain(-34018) {
            throw XCTSkip("Keychain entitlement unavailable in this simulator test host")
        }
        let endpoints = TVAccountVault.savedSubsonicEndpoints()
        XCTAssertTrue(endpoints.contains { MediaServiceEndpoint.matches($0, left) })
        XCTAssertTrue(endpoints.contains { MediaServiceEndpoint.matches($0, right) })
        XCTAssertEqual(TVAccountVault.loadSubsonicSession(endpoint: left)?.username, "left")
        XCTAssertEqual(TVAccountVault.loadSubsonicSession(endpoint: right)?.username, "right")
        XCTAssertNil(TVAccountVault.loadSubsonicSession(endpoint: unknown))
    }

    @MainActor func testTVEmbyFavoritesUseServerPagingAndConfirmedState() async throws {
        let session = try embyActionSession(user: "viewer-a")
        let entry = try embyActionItem()
        let transport = TVEmbyActionTransport([
            .init(statusCode: 200, data: Data(#"{"Items":[],"TotalRecordCount":50}"#.utf8)),
            .init(statusCode: 200, data: Data(#"{"IsFavorite":true}"#.utf8)),
            .init(statusCode: 403, data: Data()),
            .init(statusCode: 200, data: Data(#"{"IsFavorite":false}"#.utf8))
        ])
        let client = try EmbyClient(endpoint: session.endpoint, deviceID: "device-fixture", version: "0.1.0") { request, _ in
            try await transport.send(request)
        }
        let store = TVEmbyStore()
        store.activate(session, client: client, views: [])
        let revision = store.favoritesRevision
        _ = try await store.items(parentID: nil, start: 48)
        try await store.updateItem(entry, action: .favorite(true))
        XCTAssertEqual(store.presentedItem(entry).UserData?.IsFavorite, true)
        XCTAssertEqual(store.presentedItem(entry).UserData?.PlaybackPositionTicks, 420_000_000)

        do {
            try await store.updateItem(entry, action: .favorite(false))
            XCTFail("A rejected request must leave the confirmed favorite in place")
        } catch EmbyClient.Failure.http(403) {}
        XCTAssertEqual(store.presentedItem(entry).UserData?.IsFavorite, true)
        XCTAssertEqual(store.favoritesRevision, revision + 1)

        try await store.updateItem(entry, action: .favorite(false))
        XCTAssertEqual(store.presentedItem(entry).UserData?.IsFavorite, false)
        XCTAssertEqual(store.favoritesRevision, revision + 2)
        XCTAssertTrue(store.pendingItemActions.isEmpty)
        let requests = await transport.requests
        let query = URLComponents(url: try XCTUnwrap(requests.first?.url), resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertTrue(query?.contains(.init(name: "StartIndex", value: "48")) == true)
        XCTAssertTrue(query?.contains(.init(name: "IsFavorite", value: "true")) == true)
        XCTAssertEqual(requests.dropFirst().compactMap(\.httpMethod), ["POST", "DELETE", "DELETE"])
        XCTAssertEqual(requests.last?.url?.path, "/emby/Users/viewer-a/FavoriteItems/100")
    }

    @MainActor func testTVEmbyWatchedStateRetiresResumeButPreservesTrackPreferences() async throws {
        let session = try embyActionSession(user: "viewer-a")
        let entry = try embyActionItem()
        let emptyPage = #"{"Items":[],"TotalRecordCount":0}"#
        let resumePage = #"{"Items":[{"Id":"100","Name":"Film","Type":"Movie","UserData":{"PlaybackPositionTicks":420000000,"Played":false}}],"TotalRecordCount":1}"#
        let transport = TVEmbyActionTransport([
            .init(statusCode: 200, data: Data(#"{"ProductName":"Emby Server","Version":"4.9.0","Id":"server-a"}"#.utf8)),
            .init(statusCode: 200, data: Data(emptyPage.utf8)),
            .init(statusCode: 200, data: Data(resumePage.utf8)),
            .init(statusCode: 200, data: Data(#"{"Played":true,"PlaybackPositionTicks":0}"#.utf8)),
            .init(statusCode: 200, data: Data(resumePage.utf8)),
            .init(statusCode: 200, data: Data(#"{"Played":false}"#.utf8)),
            .init(statusCode: 200, data: Data(emptyPage.utf8))
        ])
        let client = try EmbyClient(endpoint: session.endpoint, deviceID: "device-fixture", version: "0.1.0") { request, _ in
            try await transport.send(request)
        }
        let suite = "tv.emby.test.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let bookmarkStore = LocalPlaybackResumeStore(defaults: defaults)
        let key = TVPlaybackSourceAdapter.embyResumeKey(session: session, itemID: entry.id)
        bookmarkStore.save(key: key, position: 42, duration: 3600, audioTrackID: 2,
                           subtitleTrackID: 5, subtitlesDisabled: false)
        let store = TVEmbyStore(resumeStore: bookmarkStore)
        store.activate(session, client: client, views: [])
        await store.refresh()
        XCTAssertEqual(store.resumeItems.map(\.id), [entry.id])

        try await store.updateItem(entry, action: .played(true))
        XCTAssertEqual(store.presentedItem(entry).UserData?.Played, true)
        XCTAssertTrue(store.resumeItems.isEmpty)
        XCTAssertEqual(store.resumeTicks(for: entry), 0)

        try await store.updateItem(entry, action: .played(false))
        XCTAssertEqual(store.presentedItem(entry).UserData?.Played, false)
        XCTAssertEqual(store.resumeTicks(for: entry), 0)
        XCTAssertEqual(bookmarkStore.entry(for: key)?.audioTrackID, 2)
        XCTAssertEqual(bookmarkStore.entry(for: key)?.subtitleTrackID, 5)
        let requests = await transport.requests
        let mutations = requests.filter { $0.url?.path.hasSuffix("/PlayedItems/100") == true }
        XCTAssertEqual(mutations.compactMap(\.httpMethod), ["POST", "DELETE"])
    }

    @MainActor func testTVEmbyLateMutationCannotPublishIntoAnotherAccount() async throws {
        let sessionA = try embyActionSession(user: "viewer-a")
        let sessionB = try embyActionSession(user: "viewer-b")
        let item = try embyActionItem()
        let sent = expectation(description: "A's favorite request was sent")
        let transport = TVEmbyActionTransport([
            .init(statusCode: 200, data: Data(#"{"IsFavorite":true}"#.utf8))
        ], paused: sent)
        let client = try EmbyClient(endpoint: sessionA.endpoint, deviceID: "device-fixture", version: "0.1.0") { request, _ in
            try await transport.send(request)
        }
        let store = TVEmbyStore()
        store.activate(sessionA, client: client, views: [])
        let update = Task { try await store.updateItem(item, action: .favorite(true)) }
        await fulfillment(of: [sent], timeout: 3)
        store.activate(sessionB, client: client, views: [])
        let revisionB = store.favoritesRevision
        await transport.release()
        do {
            try await update.value
            XCTFail("The result is scoped to the original session generation")
        } catch is CancellationError {}
        XCTAssertEqual(store.presentedItem(item).UserData?.IsFavorite, false)
        XCTAssertEqual(store.favoritesRevision, revisionB)
        XCTAssertTrue(store.pendingItemActions.isEmpty)
        let requests = await transport.requests
        XCTAssertEqual(requests.compactMap { $0.url?.path }, ["/emby/Users/viewer-a/FavoriteItems/100"])
    }

    private func embyActionSession(user: String) throws -> EmbySession {
        try JSONDecoder().decode(EmbySession.self, from: Data("""
        {"endpoint":"https://emby.invalid/emby","serverID":"server-a","userID":"\(user)",
         "username":"\(user)","token":"fixture-\(user)","authorization":"apiKey"}
        """.utf8))
    }

    private func embyActionItem() throws -> EmbyMediaEntry {
        try JSONDecoder().decode(EmbyMediaEntry.self, from: Data(#"{"Id":"100","Name":"Film","Type":"Movie","RunTimeTicks":36000000000,"UserData":{"IsFavorite":false,"Played":false,"PlaybackPositionTicks":420000000}}"#.utf8))
    }

    func testTVEmbySessionIsolationAndJellyfinParityFields() throws {
        let epA = URL(string: "http://emby-a.local:8096/")!
        let epANoSlash = URL(string: "http://EMBY-A.LOCAL:8096")!
        let epB = URL(string: "http://emby-b.local:8096")!
        XCTAssertEqual(TVAccountVault.embySlot(for: epA), TVAccountVault.embySlot(for: epANoSlash))
        XCTAssertNotEqual(TVAccountVault.embySlot(for: epA), TVAccountVault.embySlot(for: epB))

        let sessionData = Data(#"""
        {
          "endpoint": "http://emby-a.local:8096/",
          "serverID": "srv-a",
          "userID": "user-1",
          "username": "alice",
          "token": "tok-a",
          "authorization": "password"
        }
        """#.utf8)
        let sessionA = try JSONDecoder().decode(EmbySession.self, from: sessionData)
        XCTAssertEqual(sessionA.token, "tok-a")
        XCTAssertEqual(sessionA.authorization, .password)
        if (try? TVAccountVault.saveEmbySession(sessionA)) != nil {
            XCTAssertTrue(TVAccountVault.hasEmbySession(endpoint: URL(string: "http://emby-a.local:8096")!))
            XCTAssertFalse(TVAccountVault.hasEmbySession(endpoint: epB))
            XCTAssertEqual(TVAccountVault.loadEmbySession(endpoint: epA)?.token, "tok-a")
            try? TVAccountVault.clearEmbySession(endpoint: epA)
        }

        let json = Data(#"""
        {
          "Id": "m-hdr",
          "Name": "HDR Movie",
          "UserData": { "PlaybackPositionTicks": 120000000, "IsFavorite": true, "Played": true },
          "MediaSources": [{
            "MediaStreams": [
              { "Type": "Video", "Height": 2160, "Codec": "hevc", "VideoRangeType": "DOVI" },
              { "Type": "Audio", "Codec": "eac3", "Channels": 6 }
            ]
          }]
        }
        """#.utf8)
        let decoded = try JSONDecoder().decode(TVMediaItem.self, from: json)
        XCTAssertTrue(decoded.isFavorite)
        XCTAssertTrue(decoded.isPlayed)
        XCTAssertEqual(decoded.videoDynamicRangeHint, "DOVI")
        XCTAssertEqual(TVHDRPreferences.detectedSourceRange(from: decoded.videoDynamicRangeHint), .dolbyVision)
    }

    @MainActor
    func testTVUnifiedControlsSubtitlePreferencesHDRAndSidecar() {
        let originalSubs = TVSubtitlePreferences.load()
        let originalHDR = TVHDRPreferences.load()
        defer {
            originalSubs.save()
            originalHDR.save()
        }

        let controls = TVUnifiedPlaybackControls()
        controls.updateSubtitlePreferences(TVSubtitlePreferences(sizePreset: .extraLarge, verticalPosition: .raised, delaySeconds: 1.5))
        XCTAssertEqual(SubtitleModel.textFontSize, CGFloat(TVSubtitleSizePreset.extraLarge.tvFontSize), accuracy: 0.01)
        XCTAssertEqual(SubtitleModel.textPosition.verticalMargin, CGFloat(TVSubtitleVerticalPosition.raised.verticalMargin), accuracy: 0.01)
        XCTAssertEqual(controls.ks.coordinator.subtitleModel.subtitleDelay, 1.5, accuracy: 0.01)

        controls.updateHDRPreferences(TVHDRPreferences(dynamicRangeMode: .sdrOnly, matchFrameRate: false))
        XCTAssertEqual(controls.resolvedHDRMode, .sdr)
        XCTAssertEqual(controls.options.destinationDynamicRange, .sdr)

        controls.updateHDRPreferences(TVHDRPreferences(dynamicRangeMode: .auto, matchFrameRate: true))
        XCTAssertNil(controls.options.destinationDynamicRange)

        let matched = SidecarSubtitleMatcher.matchingPaths(
            videoPath: "/video/TestMovie.mkv",
            candidates: ["/video/TestMovie.en.srt", "/video/TestMovie.zh.ass", "/video/Other.srt"]
        )
        XCTAssertEqual(matched, ["/video/TestMovie.zh.ass", "/video/TestMovie.en.srt"])
    }

    @MainActor
    func testTVPlusEntitlementEffectiveThemeGatingAndControlCapabilities() throws {
        XCTAssertFalse(TVLaunchpadTheme.cleanGrid.requiresPlus)
        XCTAssertFalse(TVLaunchpadTheme.commandCenter.requiresPlus)
        XCTAssertTrue(TVLaunchpadTheme.glassDeck.requiresPlus)

        XCTAssertEqual(TVPlusEntitlement.effectiveTheme(rawTheme: "glassDeck", hasPlus: false), "cleanGrid")
        XCTAssertEqual(TVPlusEntitlement.effectiveTheme(rawTheme: "commandCenter", hasPlus: false), "commandCenter")
        XCTAssertEqual(TVPlusEntitlement.effectiveTheme(rawTheme: "cleanGrid", hasPlus: false), "cleanGrid")
        XCTAssertEqual(TVPlusEntitlement.effectiveTheme(rawTheme: "glassDeck", hasPlus: true), "glassDeck")
        XCTAssertEqual(TVPlusEntitlement.effectiveTheme(rawTheme: "commandCenter", hasPlus: true), "commandCenter")
        XCTAssertEqual(TVPlusEntitlement.effectiveTheme(rawTheme: "unknown", hasPlus: true), "cleanGrid")

        // Saved Glass Deck preset renders as cleanGrid when Plus lapses without erasing stored preference.
        let suiteName = "TVClientTests.themePreservation.\(UUID().uuidString)"
        let suite = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { suite.removePersistentDomain(forName: suiteName) }
        suite.set(TVLaunchpadTheme.glassDeck.rawValue, forKey: TVPlusEntitlement.themeStorageKey)
        XCTAssertEqual(
            TVPlusEntitlement.effectiveTheme(rawTheme: suite.string(forKey: TVPlusEntitlement.themeStorageKey) ?? "", hasPlus: false),
            TVLaunchpadTheme.cleanGrid.rawValue
        )
        XCTAssertEqual(suite.string(forKey: TVPlusEntitlement.themeStorageKey), TVLaunchpadTheme.glassDeck.rawValue)
        XCTAssertEqual(
            TVPlusEntitlement.effectiveTheme(rawTheme: suite.string(forKey: TVPlusEntitlement.themeStorageKey) ?? "", hasPlus: true),
            TVLaunchpadTheme.glassDeck.rawValue
        )

        let unified = TVUnifiedPlaybackControls()
        XCTAssertTrue(unified.supportsSubtitlePreferences)
        XCTAssertTrue(unified.supportsHDRPreferences)

        let nativeControls = TVPlayerControlsModel()
        XCTAssertFalse(nativeControls.supportsSubtitlePreferences)
        XCTAssertFalse(nativeControls.supportsHDRPreferences)

        let embySessionData = Data(#"""
        {
          "endpoint": "http://nas.local:8096",
          "serverID": "srv-1",
          "userID": "user-1",
          "username": "alice",
          "token": "tok",
          "authorization": "password"
        }
        """#.utf8)
        let embySession = try JSONDecoder().decode(EmbySession.self, from: embySessionData)
        let keyA = TVPlaybackSourceAdapter.embyResumeKey(session: embySession, itemID: "movie-42")
        let keyB = TVPlaybackSourceAdapter.embyResumeKey(session: embySession, itemID: "movie-42")
        XCTAssertEqual(keyA, keyB)
        XCTAssertTrue(keyA.hasPrefix("emby:"))
        XCTAssertEqual(TVCloudSyncStore.containerIdentifier, "iCloud.com.changliwen.nastart")
    }

    @MainActor
    func testJellyfinISORouteUsesOriginalStreamAndControlsRetainFallbackDuration() throws {
        let client = TVJellyfinClient(server: URL(string: "http://nas.local:8096")!, token: "tok", userID: "u1", deviceID: "dev1")
        let infoData = Data(#"""
        {
          "PlaySessionId": "sess-iso",
          "MediaSources": [
            {
              "Id": "src-iso",
              "Container": "iso",
              "SupportsDirectPlay": false,
              "SupportsDirectStream": false,
              "TranscodingUrl": "/Videos/item-iso/master.m3u8"
            }
          ]
        }
        """#.utf8)
        let info = try JSONDecoder().decode(TVPlaybackInfo.self, from: infoData)
        XCTAssertEqual(try client.route(info, itemID: "item-iso", isAudio: false, originalStream: true).playMethod, "Transcode")
        let route = try client.route(info, itemID: "item-iso", isAudio: false, originalStream: true, allowDiscImage: true)
        XCTAssertEqual(route.playMethod, "DirectPlay")
        XCTAssertTrue(route.url.path.hasSuffix("/Videos/item-iso/stream.iso"))

        let itemJSON = Data(#"""
        {
          "Id": "item-iso",
          "Name": "Transformers 2",
          "RunTimeTicks": 90000000000,
          "MediaSources": [{ "Path": "/media/Transformers 2.iso", "Container": "iso" }]
        }
        """#.utf8)
        let item = try JSONDecoder().decode(TVMediaItem.self, from: itemJSON)
        XCTAssertTrue(item.isDiscImage)

        let controls = TVUnifiedPlaybackControls()
        controls.ks.configureDuration(9_000)
        XCTAssertEqual(controls.ks.duration, 9_000, accuracy: 0.01)
    }

    @MainActor
    func testTVAudioStationCatalogPagesUseRawOffsetsAndRetainLoadedCollections() async throws {
        actor CatalogFixture {
            var requests: [String: [Int]] = [:]

            func respond(to request: URLRequest) throws -> (Data, HTTPURLResponse) {
                let url = try XCTUnwrap(request.url)
                let params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
                let api = try XCTUnwrap(params.first { $0.name == "api" }?.value)
                let offset = try XCTUnwrap(params.first { $0.name == "offset" }?.value.flatMap(Int.init))
                let limit = params.first { $0.name == "limit" }?.value
                requests[api, default: []].append(offset)
                var payload: [String: Any]
                switch api {
                case "SYNO.AudioStation.Album":
                    let titleRows: [[String: String]]
                    switch offset {
                    case 0: titleRows = [["name": "A"], [:], ["name": "B"]]
                    case 3: titleRows = [["name": "B"], ["name": "C"]]
                    case 5: titleRows = [["name": "D"], ["name": "E"]]
                    default: throw URLError(.badServerResponse)
                    }
                    payload = ["albums": titleRows, "total": 7]
                case "SYNO.AudioStation.Song":
                    let ids = offset == 0 ? ["s1", "s2"] : ["s3", "s4"]
                    payload = ["songs": ids.map { ["id": $0, "title": $0, "path": "/Fixture/\($0).wav"] }, "total": 4]
                case "SYNO.AudioStation.Artist":
                    let names = offset < 2 ? [["name": "Artist \(offset)"]] : []
                    payload = ["artists": names]
                case "SYNO.AudioStation.Playlist":
                    let ids = limit == "200" ? ["Picker only"] : (offset == 0 ? ["p1"] : ["p2"])
                    payload = ["playlists": ids.map { ["id": $0, "name": $0, "library": "personal"] }, "total": 2]
                default: payload = ["items": []]
                }
                return (try JSONSerialization.data(withJSONObject: ["success": true, "data": payload]),
                        HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
        }
        let fixture = CatalogFixture()
        let client = AudioStationClient { try await fixture.respond(to: $0) }
        let store = TVAudioStationStore(offlineClient: client, playbackURL: URL(string: "http://127.0.0.1:1/audio.wav")!)
        await store.loadOverview()
        XCTAssertEqual(store.albums.map(\.name), ["A", "B"])
        XCTAssertTrue(store.canLoadMoreActiveTab)
        let secondAlbumPage = await store.loadMoreActiveTab()
        XCTAssertEqual(secondAlbumPage, "|C|0")
        XCTAssertEqual(store.albums.map(\.name), ["A", "B", "C"])
        XCTAssertTrue(store.canLoadMoreActiveTab)

        store.tab = .songs
        await store.loadActiveTab(reuseCatalog: true)
        let secondSongPage = await store.loadMoreActiveTab()
        XCTAssertEqual(secondSongPage, "s3")
        XCTAssertFalse(store.canLoadMoreActiveTab)
        let songs = store.songs
        let selected = try XCTUnwrap(songs.first { $0.id == "s3" })
        let playback = try XCTUnwrap(store.buildPlayback(from: songs, selected: selected, fromBeginning: true))
        XCTAssertEqual(playback.requests.map(\.sourceSongID), ["s1", "s2", "s3", "s4"])
        XCTAssertEqual(playback.startingIndex, 2)

        store.tab = .albums
        await store.loadActiveTab(reuseCatalog: true)
        XCTAssertEqual(store.albums.map(\.name), ["A", "B", "C"])
        _ = await store.loadMoreActiveTab()
        XCTAssertEqual(store.albums.map(\.name), ["A", "B", "C", "D", "E"])
        XCTAssertFalse(store.canLoadMoreActiveTab)

        store.tab = .artists
        await store.loadActiveTab(reuseCatalog: true)
        _ = await store.loadMoreActiveTab()
        XCTAssertEqual(store.artists.map(\.name), ["Artist 0", "Artist 1"])
        XCTAssertTrue(store.canLoadMoreActiveTab)
        _ = await store.loadMoreActiveTab()
        XCTAssertFalse(store.canLoadMoreActiveTab)

        store.tab = .playlists
        let editable = await store.loadEditablePlaylists()
        XCTAssertEqual(editable.map(\.id), ["Picker only"])
        XCTAssertEqual(store.playlists.map(\.id), ["p1"])
        _ = await store.loadMoreActiveTab()
        XCTAssertEqual(store.playlists.map(\.id), ["p1", "p2"])
        XCTAssertFalse(store.canLoadMoreActiveTab)
        let offsets = await fixture.requests
        XCTAssertEqual(offsets["SYNO.AudioStation.Album"], [0, 3, 5])
        XCTAssertEqual(offsets["SYNO.AudioStation.Artist"], [0, 1, 2])
        XCTAssertEqual(offsets["SYNO.AudioStation.Playlist"], [0, 0, 1])
    }

    @MainActor
    func testTVAudioStationCatalogDropsLatePageAfterNewSearch() async throws {
        actor SearchFixture {
            private(set) var holding = false
            private var continuation: CheckedContinuation<Void, Never>?

            func hold() async {
                await withCheckedContinuation { continuation in
                    self.continuation = continuation
                    holding = true
                }
            }
            func release() {
                continuation?.resume()
                continuation = nil
            }
        }
        let fixture = SearchFixture()
        let client = AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            let params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let keyword = params.first { $0.name == "keyword" }?.value
            let offset = params.first { $0.name == "offset" }?.value
            let title: String
            if keyword == "新条件" {
                title = offset == "0" ? "新首集" : "新后一项"
            } else if offset == "1" {
                await fixture.hold()
                title = "旧的迟到项"
            } else {
                title = "旧首项"
            }
            return (try JSONSerialization.data(withJSONObject: [
                "success": true, "data": ["albums": [["name": title]], "total": 2],
            ]), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let store = TVAudioStationStore(offlineClient: client, playbackURL: URL(string: "http://127.0.0.1:1/audio.wav")!)
        await store.loadActiveTab()
        let late = Task { await store.loadMoreActiveTab() }
        for _ in 0..<100 {
            if await fixture.holding { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        guard await fixture.holding else {
            late.cancel()
            XCTFail("The old page did not enter the fixture")
            return
        }
        store.keyword = " 新条件 "
        await store.loadActiveTab()
        XCTAssertEqual(store.albums.map(\.name), ["新首集"])
        await fixture.release()
        let oldResult = await late.value
        XCTAssertNil(oldResult)
        XCTAssertTrue(store.canLoadMoreActiveTab)
        XCTAssertFalse(store.isLoadingMore)
        _ = await store.loadMoreActiveTab()
        XCTAssertEqual(store.albums.map(\.name), ["新首集", "新后一项"])
        XCTAssertFalse(store.canLoadMoreActiveTab)
    }

    @MainActor
    func testTVAudioStationStoreFolderGuardsLoopDoubleTapOutOfOrderAndSameNameSubfolders() async throws {
        var delayedDir2: CheckedContinuation<(Data, HTTPURLResponse), Error>?
        var holdDir2 = false
        var requestsForDir2 = 0
        let client = AudioStationClient { request in
            let url = try XCTUnwrap(request.url)
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let api = items.first(where: { $0.name == "api" })?.value
            if api == "SYNO.AudioStation.Folder" {
                let parentID = items.first(where: { $0.name == "id" })?.value
                if parentID == "dir_2" {
                    requestsForDir2 += 1
                    if holdDir2 {
                        holdDir2 = false
                        return try await withCheckedThrowingContinuation { delayedDir2 = $0 }
                    }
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
                        ["id": "dir_30", "title": "周杰伦", "path": "/video/media/music/周杰伦", "is_dir": true],
                        ["id": "dir_99", "title": "music", "path": "/video/media/music/music", "is_dir": true],
                    ]
                case "dir_30":
                    rows = [
                        ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
                        ["id": "dir_30", "title": "周杰伦", "path": "/video/media/music/周杰伦", "is_dir": true],
                        ["id": "dir_38", "title": "十一月的肖邦", "path": "/video/media/music/周杰伦/十一月的肖邦", "is_dir": true],
                    ]
                default:
                    rows = []
                }
                let data = try JSONSerialization.data(withJSONObject: ["success": true, "data": ["items": rows]])
                return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            let empty = try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]])
            return (empty, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }

        let store = TVAudioStationStore(offlineClient: client, playbackURL: URL(string: "http://127.0.0.1:1/a.wav")!)
        await store.loadOverview()
        XCTAssertEqual(store.folderEntries.map(\.id), ["dir_1", "dir_2"])

        holdDir2 = true
        let dir2 = try XCTUnwrap(store.folderEntries.last)
        let first = Task { await store.openFolder(dir2) }
        for _ in 0..<50 where delayedDir2 == nil { await Task.yield() }
        await store.openFolder(dir2)
        XCTAssertEqual(requestsForDir2, 1)
        let dir2Data = try JSONSerialization.data(withJSONObject: ["success": true, "data": ["items": [
            ["id": "dir_2", "title": "music", "path": "/video/media/music", "is_dir": true],
            ["id": "dir_30", "title": "周杰伦", "path": "/video/media/music/周杰伦", "is_dir": true],
            ["id": "dir_99", "title": "music", "path": "/video/media/music/music", "is_dir": true],
        ]]])
        delayedDir2?.resume(returning: (dir2Data, HTTPURLResponse(url: URL(string: "http://127.0.0.1:1")!, statusCode: 200, httpVersion: nil, headerFields: nil)!))
        await first.value
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), ["dir_2"])
        XCTAssertEqual(store.folderEntries.map(\.id), ["dir_30", "dir_99"])

        let dir30 = try XCTUnwrap(store.folderEntries.first)
        await store.openFolder(dir30)
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), ["dir_2", "dir_30"])
        XCTAssertEqual(store.folderEntries.map(\.id), ["dir_38"])

        await store.navigateFolder(to: 0)
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), ["dir_2"])
        await store.navigateFolder(to: nil)
        XCTAssertEqual(store.folderBreadcrumbs.map(\.id), [])
    }

    @MainActor
    func testTVAudioStationStoreSongActionsPlaylistWriteErrorsAccountSwitchAndPlayerBridge() async throws {
        actor TVPlaylistFixture {
            var rows: [[String: Any]] = [["id": "seed", "title": "Seed", "path": "/seed.wav"]]
            func append(_ id: String) {
                if !rows.contains(where: { ($0["id"] as? String) == id }) {
                    rows.append(["id": id, "title": "夜曲", "path": "/nocturne.flac"])
                }
            }
            func currentRows() -> [[String: Any]] { rows }
        }
        let fixture = TVPlaylistFixture()
        let suiteName = "tv.test.favorites.\(UUID().uuidString)"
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
                    let data = try JSONSerialization.data(withJSONObject: [
                        "success": true,
                        "data": ["playlists": [["id": "editable", "additional": ["songs": await fixture.currentRows()]]]],
                    ])
                    return (data, response)
                case "updatesongs":
                    if let songID = param("songs") { await fixture.append(songID) }
                    return (Data(#"{"success":true,"data":{}}"#.utf8), response)
                default:
                    let data = try JSONSerialization.data(withJSONObject: [
                        "success": true,
                        "data": ["playlists": [
                            ["id": "shared", "name": "__SYNO_AUDIO_SHARED_SONGS__", "library": "shared"],
                            ["id": "readonly", "name": "只读歌单", "is_readonly": true],
                            ["id": "editable", "name": "电视可写歌单", "library": "personal"],
                        ]],
                    ])
                    return (data, response)
                }
            default:
                return (Data(#"{"success":true,"data":{}}"#.utf8), response)
            }
        }

        let store = TVAudioStationStore(
            offlineClient: client,
            playbackURL: URL(string: "http://127.0.0.1:1/a.wav")!,
            favoritesStore: favoritesStore,
            canEditPlaylists: true
        )
        await store.loadOverview()
        let song = AudioStationSong(id: "tv-song-1", title: "夜曲", path: "/Music/nocturne.flac", codec: "flac")
        let sheet = try XCTUnwrap(store.buildPlayback(from: [song], selected: song, fromBeginning: false))
        let bridge = try XCTUnwrap(sheet.requests.first?.trackActions)

        XCTAssertTrue(bridge.canEditPlaylists())
        let editable = await bridge.loadEditablePlaylists()
        XCTAssertEqual(editable.map(\.id), ["editable"])

        let target = try XCTUnwrap(editable.first)
        let addResult = await bridge.addToPlaylist(target)
        XCTAssertEqual(addResult, .added(playlistName: "电视可写歌单", trackCount: 2))
        XCTAssertEqual(store.cachedPlaylistSongs["editable"]?.map(\.id), ["seed", "tv-song-1"])
        let dupResult = await bridge.addToPlaylist(target)
        XCTAssertEqual(dupResult, .alreadyExists(playlistName: "电视可写歌单"))

        let roResult = await store.addSong(song, to: AudioStationPlaylist(id: "readonly", name: "只读歌单", isReadOnly: true))
        XCTAssertEqual(roResult, .readOnly)

        XCTAssertTrue(bridge.toggleFavorite())
        XCTAssertTrue(store.isFavorite(song))

        store.disconnect()
        let switchedResult = await bridge.addToPlaylist(target)
        XCTAssertEqual(switchedResult, .accountChanged)
        XCTAssertFalse(bridge.canEditPlaylists())
        XCTAssertFalse(bridge.isFavorite())

        // Read-only account test
        let roStore = TVAudioStationStore(
            offlineClient: client,
            playbackURL: URL(string: "http://127.0.0.1:1/a.wav")!,
            favoritesStore: favoritesStore,
            canEditPlaylists: false
        )
        XCTAssertFalse(roStore.canEditPlaylists())
        let roAccountResult = await roStore.addSong(song, to: target)
        XCTAssertEqual(roAccountResult, .readOnly)
    }

    @MainActor
    func testTVAudioPlaybackHostSharesSessionAcrossSourcesMinimizePresentAndExplicitStop() {
        let host = TVAudioPlaybackHost()
        defer { host.stopAndClear() }

        XCTAssertFalse(host.isActive)
        XCTAssertFalse(host.isPresented)
        XCTAssertNil(host.session)

        let audioStationTrack = TVAudioTrackRequest(
            title: "夜曲.flac",
            url: URL(string: "https://nas.example.test/nocturne.flac")!,
            fileExtension: "flac",
            path: "/Music/夜曲.flac",
            resumeKey: nil,
            sourceArtist: "周杰伦",
            durationSeconds: 226,
            sourceSongID: "song-1"
        )
        host.open(requests: [audioStationTrack], startingIndex: 0, sourceTitle: "Audio Station")
        XCTAssertTrue(host.isActive)
        XCTAssertTrue(host.isPresented)
        XCTAssertEqual(host.sourceTitle, "Audio Station")
        let firstSession = host.session
        XCTAssertNotNil(firstSession)

        // Minimize must hide UI without stopping the background session.
        host.minimize()
        XCTAssertFalse(host.isPresented)
        XCTAssertTrue(host.isActive)
        XCTAssertTrue(host.session === firstSession)

        // Re-present returns to the exact same live session.
        host.present()
        XCTAssertTrue(host.isPresented)
        XCTAssertTrue(host.session === firstSession)

        // Opening from Navidrome atomically stops the old session and replaces host ownership.
        let navTrack = TVAudioTrackRequest(
            title: "七里香.flac",
            url: URL(string: "https://nav.example.test/stream/1")!,
            fileExtension: "flac",
            path: "navidrome://1",
            resumeKey: nil,
            sourceArtist: "周杰伦",
            durationSeconds: 299,
            sourceSongID: "nav-1"
        )
        host.open(requests: [navTrack], startingIndex: 0, sourceTitle: "Navidrome")
        XCTAssertTrue(host.isActive)
        XCTAssertTrue(host.isPresented)
        XCTAssertEqual(host.sourceTitle, "Navidrome")
        XCTAssertFalse(host.session === firstSession)

        // Explicit stopAndClear terminates playback and clears active state.
        host.stopAndClear()
        XCTAssertFalse(host.isActive)
        XCTAssertFalse(host.isPresented)
        XCTAssertNil(host.session)
    }

    @MainActor
    func testTVAudioSessionDuplicateQueueInstancesThreeByTwoMatrixAndSeekIntentPreservation() {
        let store = LocalPlaybackResumeStore()
        let url = URL(string: "https://nas.example.test/nocturne.flac")!
        let dupA = TVAudioTrackRequest(title: "夜曲.flac", url: url, fileExtension: "flac", path: "/Music/夜曲.flac", resumeKey: nil, durationSeconds: 240, sourceSongID: "song-1")
        let mid = TVAudioTrackRequest(title: "发如雪.flac", url: URL(string: "https://nas.example.test/mid.flac")!, fileExtension: "flac", path: "/Music/发如雪.flac", resumeKey: nil, durationSeconds: 240, sourceSongID: "song-2")
        let dupB = TVAudioTrackRequest(title: "夜曲.flac", url: url, fileExtension: "flac", path: "/Music/夜曲.flac", resumeKey: nil, durationSeconds: 240, sourceSongID: "song-1")
        XCTAssertNotEqual(dupA.id, dupB.id)

        let session = TVAudioPlaybackSession(
            requests: [dupA, mid, dupB],
            startingIndex: 0,
            resumeStore: store,
            managesEngine: false
        )
        session.start()
        defer { session.stop() }

        XCTAssertEqual(session.queue.count, 3)
        session.selectTrack(id: dupB.id)
        XCTAssertEqual(session.currentTrack?.id, dupB.id)
        XCTAssertEqual(session.queue.currentIndex, 2)

        // Verify 3x2 RepeatMode x Shuffle matrix preserves all 3 instances cleanly.
        for shuffle in [false, true] {
            if session.queue.shuffleEnabled != shuffle { session.toggleShuffle() }
            XCTAssertEqual(session.queue.playbackOrder.count, 3)
            for mode in [RepeatMode.off, .all, .one] {
                while session.queue.repeatMode != mode { session.cycleRepeatMode() }
                XCTAssertEqual(session.queue.repeatMode, mode)
            }
        }
        if session.queue.shuffleEnabled { session.toggleShuffle() }
        XCTAssertEqual(session.queue.playbackOrder.map(\.id), [dupA.id, mid.id, dupB.id])

        // Verify consecutive jumps & lyric seek never mutate paused intent.
        session.togglePlayback()
        XCTAssertFalse(session.isPlaying)
        session.jump(by: 15)
        session.jump(by: 15)
        session.jump(by: -15)
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(session.elapsedSeconds, 15, accuracy: 0.1)

        session.seekToLyric(AudioLyricLine(id: 3, seconds: 64.5, text: "为你弹奏萧邦的夜曲"))
        XCTAssertFalse(session.isPlaying)
        XCTAssertEqual(session.elapsedSeconds, 64.5, accuracy: 0.1)
    }

    @MainActor
    func testTVAudioStationWholeLibraryVsCollectionSwitchingAndTextDisplayMode() async throws {
        let originalScope = AudioQueueSwitchingPreferences.scope()
        let originalDisplayRaw = UserDefaults.standard.string(forKey: AudioTextDisplayPreferences.storageKey)
        defer {
            AudioQueueSwitchingPreferences.save(originalScope)
            if let originalDisplayRaw {
                UserDefaults.standard.set(originalDisplayRaw, forKey: AudioTextDisplayPreferences.storageKey)
            } else {
                UserDefaults.standard.removeObject(forKey: AudioTextDisplayPreferences.storageKey)
            }
        }

        let client = AudioStationClient { req in
            let url = try XCTUnwrap(req.url)
            let method = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "api" })?.value ?? ""
            let json: String
            switch method {
            case "SYNO.AudioStation.Song":
                json = #"{"success":true,"data":{"songs":[{"id":"s1","title":"A-晴天","path":"/Music/s1.flac"},{"id":"s2","title":"B-夜曲","path":"/Music/s2.flac"},{"id":"s3","title":"C-七里香","path":"/Music/s3.flac"}]}}"#
            case "SYNO.AudioStation.Album":
                json = #"{"success":true,"data":{"albums":[]}}"#
            case "SYNO.AudioStation.Artist":
                json = #"{"success":true,"data":{"artists":[]}}"#
            case "SYNO.AudioStation.Playlist":
                json = #"{"success":true,"data":{"playlists":[]}}"#
            case "SYNO.AudioStation.Folder":
                json = #"{"success":true,"data":{"items":[]}}"#
            default:
                json = #"{"success":true,"data":{}}"#
            }
            return (Data(json.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }

        let store = TVAudioStationStore(offlineClient: client, playbackURL: URL(fileURLWithPath: "/tmp/fixture.wav"))
        await store.loadOverview()
        XCTAssertEqual(store.songs.map(\.id), ["s1", "s2", "s3"])

        let singleTrackAlbum = [AudioStationSong(id: "s2", title: "B-夜曲", path: "/Music/s2.flac", codec: "flac")]
        AudioQueueSwitchingPreferences.save(.library)
        let expanded = try XCTUnwrap(store.buildPlayback(from: singleTrackAlbum, selected: singleTrackAlbum[0], fromBeginning: true))
        XCTAssertEqual(expanded.requests.map(\.sourceSongID), ["s1", "s2", "s3"])
        XCTAssertEqual(expanded.startingIndex, 1)

        // Playlists/folders keep collection scope even when whole-library switching is active.
        let scoped = try XCTUnwrap(store.buildPlayback(from: singleTrackAlbum, selected: singleTrackAlbum[0], fromBeginning: true, keepCollectionScoped: true))
        XCTAssertEqual(scoped.requests.map(\.sourceSongID), ["s2"])

        // Collection preference keeps single album isolated.
        AudioQueueSwitchingPreferences.save(.collection)
        let collectionOnly = try XCTUnwrap(store.buildPlayback(from: singleTrackAlbum, selected: singleTrackAlbum[0], fromBeginning: true))
        XCTAssertEqual(collectionOnly.requests.map(\.sourceSongID), ["s2"])

        // Display text preference switches TVAudioPlaybackSession title between Simplified and Original cleanly.
        let traditionalTitle = "愛在西元前"
        UserDefaults.standard.set(AudioTextDisplayMode.original.rawValue, forKey: AudioTextDisplayPreferences.storageKey)
        let session = TVAudioPlaybackSession(
            requests: [TVAudioTrackRequest(title: "\(traditionalTitle).flac", url: URL(fileURLWithPath: "/tmp/fixture.wav"), fileExtension: "flac", path: "/Music/s.flac", resumeKey: nil, durationSeconds: 60, sourceSongID: "s-trad")],
            startingIndex: 0,
            managesEngine: false
        )
        session.start()
        defer { session.stop() }
        XCTAssertEqual(session.trackTitle, "愛在西元前")

        UserDefaults.standard.set(AudioTextDisplayMode.simplified.rawValue, forKey: AudioTextDisplayPreferences.storageKey)
        session.refreshTextDisplayMode()
        XCTAssertEqual(session.trackTitle, "爱在西元前")
    }

    func testTVNavidromeTranscodeSeekURLWiringAndDisabledWhenRaw() async throws {
        let client = try SubsonicClient(
            endpoint: URL(string: "https://navidrome.example.test:4533")!,
            saltProvider: { "tvsalt" }
        )
        let session = SubsonicSession(
            endpoint: URL(string: "https://navidrome.example.test:4533")!,
            username: "alice",
            password: "pw"
        )
        let rawURL = try client.streamURL(session, songID: "song-7", mode: .raw, timeOffset: 60)
        XCTAssertFalse(rawURL.absoluteString.contains("timeOffset"))
        let transcodedURL = try client.streamURL(session, songID: "song-7", mode: .mp3_320, timeOffset: 60)
        XCTAssertTrue(transcodedURL.absoluteString.contains("timeOffset=60"))

        let trackWithOffset = TVAudioTrackRequest(
            title: "夜曲.mp3",
            url: try client.streamURL(session, songID: "song-7", mode: .mp3_320),
            fileExtension: "mp3",
            path: "/Music/夜曲.flac",
            resumeKey: nil,
            durationSeconds: 226,
            sourceSongID: "song-7",
            transcodeSeekURL: { offset in
                try? client.streamURL(session, songID: "song-7", mode: .mp3_320, timeOffset: offset)
            }
        )
        XCTAssertEqual(
            trackWithOffset.transcodeSeekURL?(88)?.absoluteString.contains("timeOffset=88"),
            true
        )
    }
}

@MainActor
final class TVFavoritesRecentsCreatePlaylistAndRoutePolicyTests: XCTestCase {
    func testTVAudioStationCreatePlaylistRetryAddFavoritesRecentsAndRoutePolicy() async throws {
        var createCount = 0
        var updateCount = 0
        var createdSongs: [[String: Any]] = []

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
                let name = param("name") ?? "TV歌单"
                return (try JSONSerialization.data(withJSONObject: [
                    "success": true,
                    "data": [
                        "id": "tv-created-\(createCount)",
                        "playlist": ["id": "tv-created-\(createCount)", "name": name, "library": "personal", "is_readonly": false]
                    ]
                ]), response)
            case ("SYNO.AudioStation.Playlist", "getinfo"):
                return (try JSONSerialization.data(withJSONObject: [
                    "success": true,
                    "data": ["playlists": [["id": param("id") ?? "tv-created-1", "additional": ["songs": createdSongs]]]]
                ]), response)
            case ("SYNO.AudioStation.Playlist", "updatesongs"):
                updateCount += 1
                if updateCount == 1 {
                    throw AudioStationError.invalidResponse
                }
                createdSongs = [["id": param("songs") ?? "", "title": "夜曲", "path": "/Music/夜曲.flac"]]
                return (try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]]), response)
            default:
                return (try JSONSerialization.data(withJSONObject: ["success": true, "data": [:]]), response)
            }
        }

        let favSuite = "TVFavTest.\(UUID().uuidString)"
        let favDefaults = UserDefaults(suiteName: favSuite)!
        defer { favDefaults.removePersistentDomain(forName: favSuite) }

        let store = TVAudioStationStore(
            offlineClient: client,
            playbackURL: URL(string: "http://127.0.0.1:1/fixture.wav")!,
            favoritesStore: AudioStationLocalFavoritesStore(defaults: favDefaults),
            canEditPlaylists: true
        )
        let song = AudioStationSong(
            id: "tv-song-1",
            title: "夜曲",
            path: "/Music/夜曲.flac",
            codec: "flac",
            artist: "周杰伦",
            album: "十一月的萧邦",
            durationSeconds: 226
        )

        XCTAssertTrue(store.toggleFavorite(song))
        XCTAssertEqual(store.favoriteSongs.map(\.id), ["tv-song-1"])

        store.recordRecentSong(song)
        XCTAssertEqual(store.recentSongs.map(\.id), ["tv-song-1"])
        store.clearRecentSongs()
        XCTAssertTrue(store.recentSongs.isEmpty)

        let first = await store.createPlaylistAndAddSong(song, named: "客厅歌单")
        guard case let .createdNeedsAddRetry(created, _) = first else {
            return XCTFail("Expected createdNeedsAddRetry on TV updatesongs failure, got \(first)")
        }
        XCTAssertEqual(created.id, "tv-created-1")
        XCTAssertEqual(createCount, 1)

        let retried = await store.createPlaylistAndAddSong(song, named: "客厅歌单", existingCreatedPlaylist: created)
        guard case let .added(finalPlaylist, count) = retried else {
            return XCTFail("Expected added after TV retry-add-only, got \(retried)")
        }
        XCTAssertEqual(finalPlaylist.id, "tv-created-1")
        XCTAssertEqual(count, 1)
        XCTAssertEqual(createCount, 1)

        XCTAssertEqual(
            AudioSessionRoutingPolicy.routeChangeDecision(
                reasonRaw: AudioSessionRoutingPolicy.oldDeviceUnavailableReasonRaw,
                wantsPlayback: true,
                isStopped: false
            ),
            .pauseOnDeviceDisconnect
        )
        XCTAssertFalse(AudioSessionRoutingPolicy.shouldResumeAfterInterruption(
            wasPlayingBeforeInterruption: true,
            isStopped: false,
            pausedBySleepTimer: true,
            isPausedByUser: false,
            shouldResumeOption: true
        ))
    }

    func testTVNavidromeFavoritesCreatePlaylistAndRecentsRespectScopeAndRetry() async throws {
        final class State: @unchecked Sendable {
            var createCalls = 0
            var updateCalls = 0
        }
        let state = State()
        let client = try SubsonicClient(
            endpoint: URL(string: "https://tv-nav.example.com")!,
            transport: { request, _ in
                guard let url = request.url else { throw SubsonicError.invalidResponse }
                let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
                func q(_ name: String) -> String? { components?.queryItems?.first(where: { $0.name == name })?.value }
                switch url.lastPathComponent {
                case "ping.view":
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok","version":"1.16.1","type":"navidrome","openSubsonic":true}}"#.utf8))
                case "getAlbumList2.view", "getSongsByGenre.view", "getArtists.view":
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok","albumList2":{"album":[]},"songsByGenre":{"song":[]},"artists":{"index":[]}}}"#.utf8))
                case "getPlaylists.view":
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok","playlists":{"playlist":[]}}}"#.utf8))
                case "getStarred2.view":
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok","starred2":{"song":[]}}}"#.utf8))
                case "star.view":
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok"}}"#.utf8))
                case "createPlaylist.view":
                    state.createCalls += 1
                    let name = q("name") ?? "TV新建"
                    let json: [String: Any] = [
                        "subsonic-response": [
                            "status": "ok",
                            "playlist": ["id": "tv-nav-\(state.createCalls)", "name": name, "owner": "tvuser", "songCount": 0]
                        ]
                    ]
                    return PublicMediaServiceResponse(statusCode: 200, data: try JSONSerialization.data(withJSONObject: json))
                case "getPlaylist.view":
                    let songs: [[String: Any]] = state.updateCalls >= 2
                        ? [["id": "tv-sub-1", "title": "七里香", "album": "七里香", "artist": "周杰伦"]]
                        : []
                    let json: [String: Any] = [
                        "subsonic-response": [
                            "status": "ok",
                            "playlist": ["id": q("id") ?? "tv-nav-1", "name": "客厅精选", "owner": "tvuser", "songCount": songs.count, "entry": songs]
                        ]
                    ]
                    return PublicMediaServiceResponse(statusCode: 200, data: try JSONSerialization.data(withJSONObject: json))
                case "updatePlaylist.view":
                    state.updateCalls += 1
                    if state.updateCalls == 1 { throw URLError(.cannotConnectToHost) }
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok"}}"#.utf8))
                default:
                    return PublicMediaServiceResponse(statusCode: 200, data: Data(#"{"subsonic-response":{"status":"ok"}}"#.utf8))
                }
            },
            saltProvider: { "salt" }
        )

        let store = TVNavidromeStore(
            initialServer: URL(string: "https://tv-nav.example.com")!,
            makeClient: { _ in client },
            loadSavedSession: { _ in nil }
        )
        await store.signIn(server: "https://tv-nav.example.com", username: "tvuser", password: "pw")
        XCTAssertNotNil(store.session)

        let song = SubsonicSong(
            id: "tv-sub-1",
            title: "七里香",
            album: "七里香",
            albumId: "alb-7",
            artist: "周杰伦",
            coverArt: "al-7",
            duration: 299,
            path: "/周杰伦/七里香/七里香.flac"
        )
        let actions = store.songActions(for: song)
        let toggled = await actions.toggleFavorite()
        XCTAssertTrue(toggled.liked)
        XCTAssertEqual(store.favoriteSongs.map(\.id), ["tv-sub-1"])

        store.recordRecentSong(song)
        XCTAssertEqual(store.recentSongs.map(\.id), ["tv-sub-1"])
        store.clearRecentSongs()
        XCTAssertTrue(store.recentSongs.isEmpty)

        let createAndAdd = try XCTUnwrap(actions.createAndAddToPlaylist)
        let first = await createAndAdd("客厅精选", nil)
        guard case let .createdNeedsAddRetry(created, _) = first else {
            return XCTFail("Expected createdNeedsAddRetry on TV Navidrome update failure, got \(first)")
        }
        XCTAssertEqual(created.id, "tv-nav-1")
        XCTAssertEqual(state.createCalls, 1)

        let second = await createAndAdd("客厅精选", created)
        guard case let .added(added, trackCount) = second else {
            return XCTFail("Expected added after TV Navidrome retry-add-only, got \(second)")
        }
        XCTAssertEqual(added.id, "tv-nav-1")
        XCTAssertEqual(trackCount, 1)
        XCTAssertEqual(state.createCalls, 1)
    }

    func testSleepTimerPauseRecordsDedicatedGenerationEventAndHostPublishesActiveSongID() throws {
        let track = TVAudioTrackRequest(
            title: "夜曲.wav",
            url: URL(fileURLWithPath: "/tmp/nonexistent-sleep-timer-fixture.wav"),
            fileExtension: "wav",
            path: "/sleep-timer.wav",
            resumeKey: nil,
            durationSeconds: 180,
            allowsSelfSignedCertificates: false,
            sourceSongID: "song-sleep-1"
        )
        let session = TVAudioPlaybackSession(requests: [track], managesEngine: false, launchOrigin: "sleepTimerTest")
        session.start()
        defer { session.stop() }

        session.pauseForSleepTimer()
        let event = try XCTUnwrap(session.lastAudioSessionEvent)
        XCTAssertTrue(event.contains("event=sleepTimerPause"), event)
        XCTAssertTrue(event.contains("gen=1"), event)
        XCTAssertTrue(event.contains("pausedBySleepTimer=true"), event)
        XCTAssertTrue(event.contains("wantsPlay=false"), event)
        XCTAssertTrue(event.contains("speakerAudio=manualRecordingRequired"), event)

        let host = TVAudioPlaybackHost()
        host.open(requests: [track], sourceTitle: "Audio Station", launchOrigin: "hostTest")
        XCTAssertEqual(host.activeSourceSongID, "song-sleep-1")
        host.stopAndClear()
        XCTAssertNil(host.activeSourceSongID)
    }

    func testTVAudioSessionOutputMetricsFormatting() {
        let formatted = TVAudioPlaybackSession.audioSessionOutputMetrics(
            sampleRateHz: 48_000,
            outputChannels: 2,
            ioBufferDuration: 0.0232,
            outputLatency: 0.0155
        )
        XCTAssertEqual(
            formatted,
            "sampleRateHz=48000.00 outChannels=2 ioBufferMs=23.200 latencyMs=15.500"
        )
    }

    func testTVVideoFolderQueueBuilderFiltersAudioAndSelectsTargetVideo() {
        let apis = ["SYNO.FileStation.Download": TVDSMAPI(path: "entry.cgi", minVersion: 1, maxVersion: 2)]
        let account = TVNASAccount(server: URL(string: "https://nas.example.test:5001")!,
                                   user: "tester", sid: "sid1", apis: apis)
        let client = TVDSMClient(account: account)
        let files = [
            TVNASFile(name: "SubFolder", path: "/videos/SubFolder", isdir: true, additional: nil),
            TVNASFile(name: "OST.flac", path: "/videos/OST.flac", isdir: false, additional: nil),
            TVNASFile(name: "EP01.mkv", path: "/videos/EP01.mkv", isdir: false, additional: .init(size: 1000, time: nil)),
            TVNASFile(name: "EP01.ass", path: "/videos/EP01.ass", isdir: false, additional: nil),
            TVNASFile(name: "EP02.mp4", path: "/videos/EP02.mp4", isdir: false, additional: .init(size: 2000, time: nil)),
        ]
        let queue = TVVideoFolderQueueBuilder.build(from: files, selected: files[4], client: client)
        XCTAssertEqual(queue.items.map(\.stableID), ["/videos/EP01.mkv", "/videos/EP02.mp4"])
        XCTAssertEqual(queue.startingIndex, 1)
    }

    func testTVJellyfinVideoQueueBuilderBuildsOrderedEpisodeQueue() throws {
        let client = TVJellyfinClient(server: URL(string: "https://jf.example.test")!, deviceID: "tv-test")
        let ep1 = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"ep1","Name":"第一集","Type":"Episode","SeriesId":"s1","SeriesName":"繁花","ParentIndexNumber":1,"IndexNumber":1}"#.utf8))
        let ep2 = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"ep2","Name":"第二集","Type":"Episode","SeriesId":"s1","SeriesName":"繁花","ParentIndexNumber":1,"IndexNumber":2}"#.utf8))
        let folder = try JSONDecoder().decode(TVMediaItem.self, from: Data(#"{"Id":"season1","Name":"第一季","Type":"Season","IsFolder":true}"#.utf8))

        let queue = TVJellyfinVideoQueueBuilder.build(client: client, selected: ep2, resumeSelected: false, episodes: [ep1, folder, ep2])
        XCTAssertEqual(queue.items.map(\.stableID), ["ep1", "ep2"])
        XCTAssertEqual(queue.startingIndex, 1)
        XCTAssertEqual(queue.items[0].subtitle, "S1E1 · 繁花")
    }

    func testTVUnifiedPlaybackSessionQueueAndSleepTimerGate() {
        PlaybackSleepTimer.shared.cancel()
        defer { PlaybackSleepTimer.shared.cancel() }

        let items = (1...3).map { index in
            TVVideoPlaybackQueueItem(
                stableID: "vid-\(index)",
                title: "第\(index)集",
                subtitle: "剧集",
                adapter: TVPlaybackSourceAdapter(title: "第\(index)集", subtitle: "剧集", load: {
                    throw CancellationError()
                })
            )
        }
        let session = TVUnifiedPlaybackSession(items: items, startingIndex: 0)
        defer { session.stop() }

        XCTAssertEqual(session.title, "第1集")
        XCTAssertTrue(session.controls.hasVideoQueue)
        XCTAssertFalse(session.controls.canGoPreviousItem)
        XCTAssertTrue(session.controls.canGoNextItem)
        XCTAssertEqual(session.controls.queueRows.map(\.isCurrent), [true, false, false])

        session.nextItem()
        XCTAssertEqual(session.title, "第2集")
        XCTAssertTrue(session.controls.canGoPreviousItem)
        XCTAssertTrue(session.controls.canGoNextItem)
        XCTAssertEqual(session.controls.queueRows.map(\.isCurrent), [false, true, false])

        session.previousItem()
        XCTAssertEqual(session.title, "第1集")

        session.selectQueueItem(id: items[2].id)
        XCTAssertEqual(session.title, "第3集")
        XCTAssertFalse(session.controls.canGoNextItem)

        // Repeat all wraps to first item on next
        session.cycleRepeatMode()
        XCTAssertEqual(session.controls.repeatMode, .all)
        XCTAssertTrue(session.controls.canGoNextItem)
        session.nextItem()
        XCTAssertEqual(session.title, "第1集")

        // Shuffle keeps current item first and disables back to ordered order cleanly
        session.toggleShuffle()
        XCTAssertTrue(session.controls.shuffleEnabled)
        XCTAssertEqual(session.controls.queueRows.first?.id, items[0].id)
        session.toggleShuffle()
        XCTAssertFalse(session.controls.shuffleEnabled)
        XCTAssertEqual(session.controls.queueRows.map(\.title), ["第1集", "第2集", "第3集"])
    }

    @MainActor
    func testTVChapterMetadataAndMultiSeasonQueueGrouping() throws {
        let json = """
        {
          "Id": "tv-ep-1",
          "Name": "Winterfell",
          "Type": "Episode",
          "SeriesId": "series-got",
          "ParentIndexNumber": 2,
          "IndexNumber": 1,
          "RunTimeTicks": 30000000000,
          "Chapters": [
            {"Name": "Intro", "StartPositionTicks": 0},
            {"Name": "King's Landing", "StartPositionTicks": 6000000000}
          ]
        }
        """
        let mediaItem = try JSONDecoder().decode(TVMediaItem.self, from: Data(json.utf8))
        XCTAssertEqual(mediaItem.playbackChapters.count, 2)
        XCTAssertEqual(mediaItem.playbackChapters[0].title, "Intro")
        XCTAssertEqual(mediaItem.playbackChapters[0].endSeconds, 600)
        XCTAssertEqual(mediaItem.playbackChapters[1].title, "King's Landing")
        XCTAssertEqual(mediaItem.playbackChapters[1].endSeconds, 3000)

        let queueItems = [
            TVVideoPlaybackQueueItem(
                stableID: "s1e1",
                title: "S1 Pilot",
                subtitle: "S1E1",
                seasonNumber: 1,
                episodeNumber: 1,
                adapter: TVPlaybackSourceAdapter(title: "S1 Pilot", load: { throw CancellationError() })
            ),
            TVVideoPlaybackQueueItem(
                stableID: "s2e1",
                title: "S2 Premiere",
                subtitle: "S2E1",
                seasonNumber: 2,
                episodeNumber: 1,
                adapter: TVPlaybackSourceAdapter(title: "S2 Premiere", load: { throw CancellationError() })
            )
        ]
        let session = TVUnifiedPlaybackSession(items: queueItems, startingIndex: 1)
        defer { session.stop() }
        XCTAssertEqual(session.controls.queueRows.map(\.seasonNumber), [1, 2])
        XCTAssertEqual(session.controls.queueRows.map(\.episodeNumber), [1, 1])
        let seasons = PlaybackEpisodeCatalogPolicy.seasons(
            from: session.controls.queueRows.map {
                PlaybackEpisodeOption(
                    id: $0.id.uuidString,
                    seasonNumber: $0.seasonNumber,
                    episodeNumber: $0.episodeNumber,
                    title: $0.title,
                    isCurrent: $0.isCurrent
                )
            }
        )
        XCTAssertEqual(seasons.map(\.seasonNumber), [1, 2])
        XCTAssertEqual(seasons[1].episodes.first?.isCurrent, true)
    }

    func testP2TVThemeNoteContrastMeetsWCAGAA() {
        func luminance(_ c: UIColor) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            XCTAssertTrue(c.getRed(&r, green: &g, blue: &b, alpha: &a))
            func lin(_ v: CGFloat) -> Double {
                let d = Double(v)
                return d <= 0.03928 ? d / 12.92 : pow((d + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        }
        func contrast(_ a: UIColor, _ b: UIColor) -> Double {
            let l1 = luminance(a), l2 = luminance(b)
            return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
        }

        let note = UIColor(TVTheme.note)
        let bg = UIColor(TVTheme.background)
        let surface = UIColor(TVTheme.surface)
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            let resolvedNote = note.resolvedColor(with: traits)
            XCTAssertGreaterThanOrEqual(contrast(resolvedNote, bg.resolvedColor(with: traits)), 4.5)
            XCTAssertGreaterThanOrEqual(contrast(resolvedNote, surface.resolvedColor(with: traits)), 4.5)
        }
    }

    func testP2TVMigratedViewsKeepContinuousCanvasContract() throws {
        let tvSourcesRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources")

        let continuousFiles = [
            "TVEmbyView.swift",
            "TVPlexView.swift",
            "TVNavidromeView.swift",
            "TVAudioStationView.swift",
            "TVNASViews.swift",
            "TVTaskViews.swift",
        ]
        for file in continuousFiles {
            let source = try String(contentsOf: tvSourcesRoot.appendingPathComponent(file), encoding: .utf8)
            XCTAssertFalse(source.contains(".tvPageTheme()"),
                           "\(file) regressed to non-continuous .tvPageTheme()")
        }

        // TVViews.swift keeps only TVMediaDetailOfflineScene on bare .tvPageTheme() outside helper declaration.
        let tvViewsLines = try String(contentsOf: tvSourcesRoot.appendingPathComponent("TVViews.swift"), encoding: .utf8)
            .components(separatedBy: .newlines)
        let bareUsages = tvViewsLines.enumerated().compactMap { idx, line -> Int? in
            line.contains(".tvPageTheme()") ? idx + 1 : nil
        }
        XCTAssertEqual(bareUsages.count, 1, "Expected only TVMediaDetailOfflineScene to keep bare .tvPageTheme()")
    }
}
