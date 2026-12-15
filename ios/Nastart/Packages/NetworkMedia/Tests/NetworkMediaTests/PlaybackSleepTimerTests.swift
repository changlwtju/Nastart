import XCTest
@testable import NetworkMedia

@MainActor
final class PlaybackSleepTimerTests: XCTestCase {
    func testSelectingMinutesCountsDownPausesAndClearsNowPlayingOnExpiration() async throws {
        let start = Date(timeIntervalSince1970: 1_000)
        var current = start
        var pauseCalls = 0
        var clearedNowPlaying = 0

        let timer = PlaybackSleepTimer(
            now: { current },
            tickNanoseconds: 10_000_000,
            clearNowPlaying: { clearedNowPlaying += 1 }
        )
        let owner = UUID()
        timer.registerPauseHandler(owner: owner) {
            pauseCalls += 1
        }

        timer.startCountdown(seconds: 2)
        XCTAssertTrue(timer.isActive)
        XCTAssertEqual(timer.remainingSeconds, 2)
        XCTAssertEqual(timer.compactBadgeText, "00:02")

        current = start.addingTimeInterval(1)
        XCTAssertFalse(timer.evaluateCountdown())
        XCTAssertEqual(timer.remainingSeconds, 1)
        XCTAssertEqual(pauseCalls, 0)
        XCTAssertEqual(clearedNowPlaying, 0)

        current = start.addingTimeInterval(2.1)
        XCTAssertTrue(timer.evaluateCountdown())
        XCTAssertFalse(timer.isActive)
        XCTAssertEqual(timer.mode, .off)
        XCTAssertNil(timer.remainingSeconds)
        XCTAssertEqual(pauseCalls, 1)
        XCTAssertEqual(clearedNowPlaying, 1)
    }

    func testAfterCurrentItemStopsOnCompletionAndResetsTimer() {
        var pauseCalls = 0
        var clearedNowPlaying = 0
        let timer = PlaybackSleepTimer(clearNowPlaying: { clearedNowPlaying += 1 })
        let owner = UUID()
        timer.registerPauseHandler(owner: owner) {
            pauseCalls += 1
        }

        // Inactive timer never intercepts natural track advancement.
        XCTAssertFalse(timer.handleCurrentItemCompleted())

        timer.select(.afterCurrentItem)
        XCTAssertTrue(timer.isActive)
        XCTAssertEqual(timer.compactBadgeText, "播完停止")

        XCTAssertTrue(timer.handleCurrentItemCompleted())
        XCTAssertFalse(timer.isActive)
        XCTAssertEqual(timer.mode, .off)
        XCTAssertEqual(pauseCalls, 1)
        XCTAssertEqual(clearedNowPlaying, 1)
    }

    func testCancelingAndStaleOwnerReleaseDoNotClobberNewerHandler() {
        var firstPaused = 0
        var secondPaused = 0
        let timer = PlaybackSleepTimer(clearNowPlaying: {})
        let firstOwner = UUID()
        let secondOwner = UUID()

        timer.registerPauseHandler(owner: firstOwner) { firstPaused += 1 }
        timer.registerPauseHandler(owner: secondOwner) { secondPaused += 1 }
        // Stale owner cleanup must not erase secondOwner's handler.
        timer.clearPauseHandler(owner: firstOwner)

        timer.select(.minutes(15))
        XCTAssertEqual(timer.mode, .minutes(15))
        XCTAssertEqual(timer.remainingSeconds, 900)
        timer.cancel()
        XCTAssertEqual(timer.mode, .off)
        XCTAssertNil(timer.remainingSeconds)

        timer.select(.afterCurrentItem)
        XCTAssertTrue(timer.handleCurrentItemCompleted())
        XCTAssertEqual(firstPaused, 0)
        XCTAssertEqual(secondPaused, 1)
    }
}
