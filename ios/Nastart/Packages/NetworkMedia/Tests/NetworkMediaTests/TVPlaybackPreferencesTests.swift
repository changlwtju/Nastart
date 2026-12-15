import XCTest
@testable import NetworkMedia

final class TVPlaybackPreferencesTests: XCTestCase {
    func testSubtitlePreferencesClampStepAndPersist() {
        let suiteName = "nastart.subtitle.prefs.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var prefs = TVSubtitlePreferences(sizePreset: .large, verticalPosition: .raised, delaySeconds: 9.8)
        XCTAssertEqual(prefs.delaySeconds, 10.0, accuracy: 0.001)
        prefs.stepDelay(by: 1.5)
        XCTAssertEqual(prefs.delaySeconds, 10.0, accuracy: 0.001)
        prefs.stepDelay(by: -1.5)
        XCTAssertEqual(prefs.delaySeconds, 8.5, accuracy: 0.001)
        XCTAssertEqual(prefs.formattedDelay, "+8.5 秒")

        prefs.save(to: defaults)
        let loaded = TVSubtitlePreferences.load(from: defaults)
        XCTAssertEqual(loaded, prefs)

        loaded.save(to: defaults)
        var reset = loaded
        reset.resetDelay()
        XCTAssertEqual(reset.delaySeconds, 0.0, accuracy: 0.001)
        XCTAssertEqual(reset.formattedDelay, "0.0 秒")
    }

    func testHDRPolicyResolvesContentAndHardwareCapabilities() {
        let auto = TVHDRPreferences(dynamicRangeMode: .auto, matchFrameRate: true)
        XCTAssertEqual(auto.resolvedOutputMode(contentRangeType: "DOVI", deviceSupportsHDR: true), .dolbyVision)
        XCTAssertEqual(auto.resolvedOutputMode(contentRangeType: "HDR10", deviceSupportsHDR: true), .hdr10)
        XCTAssertEqual(auto.resolvedOutputMode(contentRangeType: "HLG", deviceSupportsHDR: true), .hlg)
        XCTAssertEqual(auto.resolvedOutputMode(contentRangeType: "SDR", deviceSupportsHDR: true), .sdr)
        XCTAssertEqual(auto.resolvedOutputMode(contentRangeType: "DOVI", deviceSupportsHDR: false), .sdr)

        let hdrPreferred = TVHDRPreferences(dynamicRangeMode: .hdrPreferred, matchFrameRate: true)
        XCTAssertEqual(hdrPreferred.resolvedOutputMode(contentRangeType: "SDR", deviceSupportsHDR: true), .hdr10)

        let sdrOnly = TVHDRPreferences(dynamicRangeMode: .sdrOnly, matchFrameRate: false)
        XCTAssertEqual(sdrOnly.resolvedOutputMode(contentRangeType: "DOVI", deviceSupportsHDR: true), .sdr)
    }

    func testSidecarSubtitleMatcherPrioritizesExactAndChineseTracksInSameFolder() {
        let video = "/video/Movies/Inception.mkv"
        let siblings = [
            "/video/Movies/Inception.en.srt",
            "/video/Movies/Inception.chs.ass",
            "/video/Movies/Inception.srt",
            "/video/Movies/Inception.2010.mkv",
            "/video/Other/Inception.srt",
            "/video/Movies/OtherFilm.chs.srt",
            "/video/Movies/Inception.vtt"
        ]
        let matched = SidecarSubtitleMatcher.matchingPaths(videoPath: video, candidates: siblings)
        XCTAssertEqual(matched, [
            "/video/Movies/Inception.srt",
            "/video/Movies/Inception.vtt",
            "/video/Movies/Inception.chs.ass",
            "/video/Movies/Inception.en.srt"
        ])
    }
}
