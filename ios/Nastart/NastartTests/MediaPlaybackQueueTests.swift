import XCTest
import NetworkMedia
@testable import Nastart

final class MediaPlaybackQueueTests: XCTestCase {
    func testEmptyFolder() {
        var queue = MediaPlaybackQueue(requests: [])
        XCTAssertEqual(queue.count, 0)
        XCTAssertNil(queue.currentIndex)
        XCTAssertNil(queue.current)
        XCTAssertTrue(queue.isFirst)
        XCTAssertTrue(queue.isLast)
        XCTAssertNil(queue.previous())
        XCTAssertNil(queue.next())
    }

    func testSingleFileDisablesBothDirections() {
        let media = request("only.flac")
        var queue = MediaPlaybackQueue(requests: [media])
        XCTAssertEqual(queue.count, 1)
        XCTAssertEqual(queue.current?.id, media.id)
        XCTAssertTrue(queue.isFirst)
        XCTAssertTrue(queue.isLast)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: 20), .unavailable)
        XCTAssertNil(queue.previous())
        XCTAssertNil(queue.next())
        XCTAssertEqual(queue.currentIndex, 0)
    }

    func testSelectedStartTraversesAudioAndVideoInOneOrderWithoutWrapping() {
        let items = [request("01.flac"), request("02.mp4"), request("03.m4a")]
        var queue = MediaPlaybackQueue(requests: items, startingIndex: 1)
        XCTAssertEqual(queue.current?.id, items[1].id)
        XCTAssertFalse(queue.isFirst)
        XCTAssertFalse(queue.isLast)
        XCTAssertEqual(queue.previous()?.id, items[0].id)
        XCTAssertTrue(queue.isFirst)
        XCTAssertNil(queue.previous())
        XCTAssertEqual(queue.currentIndex, 0)
        XCTAssertEqual(queue.next()?.id, items[1].id)
        XCTAssertEqual(queue.next()?.id, items[2].id)
        XCTAssertTrue(queue.isLast)
        XCTAssertNil(queue.next())
        XCTAssertEqual(queue.currentIndex, 2)
    }

    func testPreviousRestartsAfterThreeSecondsOnlyWhenPreviousIsAvailable() {
        let queue = MediaPlaybackQueue(requests: [request("first.flac"), request("second.flac")], startingIndex: 1)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: 3), .previous)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: 3.001), .restartCurrent)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: 3.001, restartPending: true), .previous)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: .nan), .previous)
    }

    func testInvalidStartingIndexFallsBackToFirst() {
        let items = [request("first.flac"), request("second.flac")]
        for index in [-1, items.count] {
            let queue = MediaPlaybackQueue(requests: items, startingIndex: index)
            XCTAssertEqual(queue.current?.id, items[0].id)
            XCTAssertTrue(queue.isFirst)
        }
    }

    func testFolderKeepsBrowserOrderingAndExcludesNonMedia() {
        let files = [file("01.flac", .audio), file("02.jpg", .image), file("03.mp4", .video),
                     file("04", .folder), file("05.iso", .discImage), file("06.nfo", .text)]
        XCTAssertEqual(MediaPlaybackQueue.orderedFiles(files, sort: .name, ascending: false).map(\.name),
                       ["05.iso", "03.mp4", "01.flac"])
        XCTAssertEqual(MediaPlaybackQueue.orderedFiles(files, sort: .kind, ascending: true).map(\.name),
                       ["01.flac", "05.iso", "03.mp4"])
    }

    func testCopiedTagDoesNotIdentifyCurrentTrackAsPreviousSibling() {
        var queue = MediaPlaybackQueue(requests: [request("内嵌样本.flac"), request("旁路样本.flac")])
        XCTAssertEqual(queue.displayTitle(taggedTitle: "内嵌样本"), "内嵌样本")
        queue.next()
        XCTAssertEqual(queue.displayTitle(taggedTitle: "内嵌样本"), "旁路样本")
        XCTAssertEqual(queue.displayTitle(taggedTitle: nil), "旁路样本")
        XCTAssertEqual(queue.displayTitle(taggedTitle: "正式曲名"), "正式曲名")
    }

    func testRepeatAllWrapsManualAndNaturalAdvanceAndPreservesPreviousRule() {
        let items = [request("01.flac"), request("02.mp4")]
        var queue = MediaPlaybackQueue(requests: items, startingIndex: 1)
        XCTAssertEqual(queue.repeatMode, .off)
        XCTAssertNil(queue.advance(afterPlaybackEnded: true))
        queue.repeatMode = queue.repeatMode.nextMode
        XCTAssertEqual(queue.repeatMode, .all)
        XCTAssertTrue(queue.canGoNext)
        XCTAssertNil(queue.next())
        XCTAssertEqual(queue.advance(afterPlaybackEnded: true)?.id, items[0].id)
        XCTAssertTrue(queue.canGoPrevious)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: 3), .previous)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: 3.001), .restartCurrent)
        XCTAssertEqual(queue.previousAction(elapsedSeconds: 3.001, restartPending: true), .previous)
        XCTAssertEqual(queue.retreat()?.id, items[1].id)
        XCTAssertEqual(queue.advance()?.id, items[0].id)
    }

    func testRepeatOneReplaysOnEndAndKeepsManualNavigation() {
        let items = [request("01.flac"), request("02.mp4"), request("03.m4a")]
        var queue = MediaPlaybackQueue(requests: items, startingIndex: 1)
        queue.repeatMode = RepeatMode.all.nextMode
        XCTAssertEqual(queue.repeatMode, .one)
        XCTAssertEqual(queue.advance(afterPlaybackEnded: true)?.id, items[1].id)
        XCTAssertEqual(queue.currentIndex, 1)
        XCTAssertEqual(queue.advance()?.id, items[2].id)
        XCTAssertNil(queue.advance())
        XCTAssertEqual(queue.advance(afterPlaybackEnded: true)?.id, items[2].id)
        XCTAssertEqual(queue.retreat()?.id, items[1].id)
        XCTAssertEqual(queue.repeatMode.nextMode, .off)
    }

    func testShuffleKeepsCurrentAndRestoresOriginalOrderAtNewCurrent() {
        let items = [request("01.flac"), request("02.mp4"), request("03.m4a"), request("04.mp4")]
        var queue = MediaPlaybackQueue(requests: items, startingIndex: 1)
        queue.setShuffleEnabled(true)
        XCTAssertTrue(queue.shuffleEnabled)
        XCTAssertEqual(queue.current?.id, items[1].id)
        XCTAssertEqual(queue.requests.map(\.id), items.map(\.id))
        XCTAssertEqual(Set(queue.playbackOrder.map(\.id)), Set(items.map(\.id)))
        XCTAssertNotEqual(queue.playbackOrder.map(\.id), items.map(\.id))
        let shuffled = queue.playbackOrder
        XCTAssertEqual(queue.next()?.id, shuffled[1].id)
        XCTAssertEqual(queue.previous()?.id, items[1].id)
        XCTAssertEqual(queue.next()?.id, shuffled[1].id)
        queue.setShuffleEnabled(false)
        XCTAssertFalse(queue.shuffleEnabled)
        XCTAssertEqual(queue.playbackOrder.map(\.id), items.map(\.id))
        XCTAssertEqual(queue.current?.id, shuffled[1].id)
        XCTAssertEqual(queue.currentIndex, items.firstIndex { $0.id == shuffled[1].id })
    }

    func testShuffleUsesSameOrderForRepeatAndRemoval() {
        let items = [request("01.flac"), request("02.mp4"), request("03.m4a"), request("04.mp4")]
        var queue = MediaPlaybackQueue(requests: items)
        queue.setShuffleEnabled(true)
        let shuffled = queue.playbackOrder
        XCTAssertNotEqual(shuffled.map(\.id), items.map(\.id))
        XCTAssertEqual(queue.select(id: shuffled[3].id)?.id, shuffled[3].id)
        queue.repeatMode = .one
        XCTAssertEqual(queue.advance(afterPlaybackEnded: true)?.id, shuffled[3].id)
        queue.repeatMode = .all
        XCTAssertEqual(queue.advance(afterPlaybackEnded: true)?.id, shuffled[0].id)
        guard case .play(let next) = queue.remove(id: shuffled[0].id) else {
            return XCTFail("Removing the playing item should start the next shuffled item")
        }
        XCTAssertEqual(next.id, shuffled[1].id)
        queue.setShuffleEnabled(false)
        XCTAssertEqual(queue.playbackOrder.map(\.id), Array(items.dropFirst()).map(\.id))
        XCTAssertEqual(queue.current?.id, next.id)
    }

    func testRemovingCurrentPlaysFollowingItem() {
        let items = [request("01.flac"), request("02.mp4"), request("03.m4a")]
        var queue = MediaPlaybackQueue(requests: items, startingIndex: 1)
        guard case .play(let next) = queue.remove(id: items[1].id) else {
            return XCTFail("Removing the current item should play its successor")
        }
        XCTAssertEqual(next.id, items[2].id)
        XCTAssertEqual(queue.currentIndex, 1)
        XCTAssertEqual(queue.current?.id, next.id)
    }

    func testRemovingBeforeCurrentAndRemovingInactiveTailKeepCurrent() {
        let items = [request("01.flac"), request("02.mp4"), request("03.m4a")]
        var queue = MediaPlaybackQueue(requests: items, startingIndex: 1)
        guard case .unchanged = queue.remove(id: items[0].id) else {
            return XCTFail("Removing an earlier item should keep playback")
        }
        XCTAssertEqual(queue.currentIndex, 0)
        XCTAssertEqual(queue.current?.id, items[1].id)
        guard case .unchanged = queue.remove(id: items[2].id) else {
            return XCTFail("Removing an inactive tail should keep playback")
        }
        XCTAssertTrue(queue.isLast)
        XCTAssertEqual(queue.current?.id, items[1].id)
    }

    func testRemovingPlayingTailStopsEvenInRepeatAll() {
        let items = [request("01.flac"), request("02.mp4")]
        var queue = MediaPlaybackQueue(requests: items, startingIndex: 1)
        queue.repeatMode = .all
        guard case .stop = queue.remove(id: items[1].id) else {
            return XCTFail("Removing the playing tail should stop")
        }
        XCTAssertEqual(queue.count, 1)
        XCTAssertNil(queue.currentIndex)
        XCTAssertNil(queue.advance(afterPlaybackEnded: true))
        XCTAssertFalse(queue.canGoNext)
        XCTAssertFalse(queue.canGoPrevious)
        XCTAssertEqual(queue.select(id: items[0].id)?.id, items[0].id)
        guard case .stop = queue.remove(id: items[0].id) else {
            return XCTFail("Removing the last item should stop")
        }
        XCTAssertEqual(queue.count, 0)
        XCTAssertNil(queue.current)
    }

    func testSingleFileShuffleCanRepeatAndClearStopsInAnyMode() {
        let item = request("only.mp4")
        for mode in [RepeatMode.off, .all, .one] {
            var queue = MediaPlaybackQueue(requests: [item])
            queue.repeatMode = mode
            queue.setShuffleEnabled(true)
            XCTAssertEqual(queue.current?.id, item.id)
            XCTAssertEqual(queue.advance(afterPlaybackEnded: true)?.id, mode == .off ? nil : item.id)
            queue.clear()
            XCTAssertTrue(queue.playbackOrder.isEmpty)
            XCTAssertTrue(queue.requests.isEmpty)
            XCTAssertNil(queue.currentIndex)
            XCTAssertNil(queue.current)
            XCTAssertNil(queue.advance(afterPlaybackEnded: true))
            XCTAssertNil(queue.advance())
            XCTAssertNil(queue.retreat())
        }
    }

    @MainActor
    func testFolderPlaybackSleepTimerAfterCurrentItemStopsWithoutAdvancingQueue() {
        defer { PlaybackSleepTimer.shared.cancel() }
        let first = request("01.mp4")
        let second = request("02.mp4")
        let queue = MediaPlaybackQueue(requests: [first, second])
        let session = FolderPlaybackSession(
            queue: queue,
            initial: PreparedFolderPlayback(first),
            prepare: { req, _ in PreparedFolderPlayback(req) }
        )
        session.start()
        defer { session.stop() }

        var paused = false
        let owner = UUID()
        PlaybackSleepTimer.shared.registerPauseHandler(owner: owner) {
            paused = true
        }
        defer { PlaybackSleepTimer.shared.clearPauseHandler(owner: owner) }

        PlaybackSleepTimer.shared.select(.afterCurrentItem)
        session.finished(itemID: first.id)

        XCTAssertTrue(paused)
        XCTAssertEqual(session.queue.current?.id, first.id)
        XCTAssertFalse(PlaybackSleepTimer.shared.isActive)
    }

    func testAppendInsertNextAndMoveKeepCurrentTrackAndShuffleConsistent() {
        let a = request("01.flac")
        let b = request("02.flac")
        let c = request("03.flac")
        let d = request("04.flac")
        var queue = MediaPlaybackQueue(requests: [a, b])
        XCTAssertEqual(queue.current?.id, a.id)

        queue.append([c])
        XCTAssertEqual(queue.playbackOrder.map(\.id), [a.id, b.id, c.id])
        XCTAssertEqual(queue.current?.id, a.id)

        queue.insertNext([d])
        XCTAssertEqual(queue.playbackOrder.map(\.id), [a.id, d.id, b.id, c.id])
        XCTAssertEqual(queue.currentIndex, 0)

        queue.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(queue.playbackOrder.map(\.id), [d.id, b.id, a.id, c.id])
        XCTAssertEqual(queue.current?.id, a.id)
        XCTAssertEqual(queue.currentIndex, 2)

        queue.setShuffleEnabled(true)
        let extra = request("05.flac")
        queue.insertNext([extra])
        let idx = queue.currentIndex!
        XCTAssertEqual(queue.playbackOrder[idx].id, a.id)
        XCTAssertEqual(queue.playbackOrder[idx + 1].id, extra.id)
    }

    private func request(_ name: String) -> MediaPlaybackRequest {
        MediaPlaybackRequest(url: URL(fileURLWithPath: "/fixture/" + name), title: name)
    }

    private func file(_ name: String, _ kind: FileKind) -> FileItem {
        FileItem(id: UUID(), name: name, subtitle: name, kind: kind, sizeText: nil, children: [])
    }
}
