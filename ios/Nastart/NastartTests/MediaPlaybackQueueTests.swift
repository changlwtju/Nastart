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

    @MainActor
    func testFolderSessionRemovalKeepsActiveItemUntilItsOwnRemoval() async {
        let items = [request("first.mp4"), request("current.mp4"), request("next.mp4")]
        let session = FolderPlaybackSession(
            queue: MediaPlaybackQueue(requests: items, startingIndex: 1),
            initial: PreparedFolderPlayback(items[1]),
            prepare: { item, _ in PreparedFolderPlayback(item) }
        )
        session.start()
        defer { session.stop() }
        session.connect(itemID: items[1].id, clock: { 27 }, restart: { false })
        XCTAssertTrue(session.canEditQueue)

        session.remove(id: items[0].id)
        XCTAssertEqual(session.queue.playbackOrder.map(\.id), [items[1].id, items[2].id])
        XCTAssertEqual(session.active?.request.id, items[1].id)
        XCTAssertFalse(session.isPreparing)

        let advance = expectation(description: "Removing current selects its successor")
        session.onVideoSelected = { advance.fulfill() }
        session.remove(id: items[1].id)
        await fulfillment(of: [advance], timeout: 3)
        XCTAssertEqual(session.queue.current?.id, items[2].id)
        XCTAssertEqual(session.active?.request.id, items[2].id)
        session.onVideoSelected = nil
        session.connect(itemID: items[2].id, clock: { 0 }, restart: { false })

        session.remove(id: items[2].id)
        XCTAssertEqual(session.queue.count, 0)
        XCTAssertNil(session.active)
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

    func testDuplicateQueueInstancesAndThreeByTwoRepeatShuffleMatrix() {
        let sameURL = URL(fileURLWithPath: "/fixture/nocturne.flac")
        let dupA = MediaPlaybackRequest(url: sameURL, title: "nocturne.flac", sourceTrackID: "song-1")
        let other = MediaPlaybackRequest(url: URL(fileURLWithPath: "/fixture/qilixiang.flac"), title: "qilixiang.flac", sourceTrackID: "song-2")
        let dupB = MediaPlaybackRequest(url: sameURL, title: "nocturne.flac", sourceTrackID: "song-1")
        XCTAssertNotEqual(dupA.id, dupB.id)

        var queue = MediaPlaybackQueue(requests: [dupA, other], startingIndex: 0)
        queue.append([dupB])
        XCTAssertEqual(queue.count, 3)
        XCTAssertEqual(queue.playbackOrder.map(\.id), [dupA.id, other.id, dupB.id])

        // Select the second occurrence of the exact same song and verify identity isolation.
        XCTAssertEqual(queue.select(id: dupB.id)?.id, dupB.id)
        XCTAssertEqual(queue.currentIndex, 2)
        XCTAssertEqual(queue.current?.id, dupB.id)

        // Removing the first instance must leave the second instance selected and playing cleanly.
        let removal = queue.remove(id: dupA.id)
        if case .unchanged = removal {} else {
            XCTFail("Expected .unchanged when removing non-current duplicate instance")
        }
        XCTAssertEqual(queue.count, 2)
        XCTAssertEqual(queue.current?.id, dupB.id)
        XCTAssertEqual(queue.currentIndex, 1)

        // Orthogonal 3x2 RepeatMode x Shuffle matrix over a queue containing duplicate instances.
        let dupC = MediaPlaybackRequest(url: sameURL, title: "nocturne.flac", sourceTrackID: "song-1")
        queue.insertNext([dupC])
        XCTAssertEqual(queue.select(id: other.id)?.id, other.id)
        for shuffle in [false, true] {
            queue.setShuffleEnabled(shuffle)
            if shuffle {
                XCTAssertEqual(queue.playbackOrder.count, 3)
                XCTAssertEqual(queue.playbackOrder.first?.id, other.id)
            } else {
                XCTAssertEqual(queue.playbackOrder.map(\.id), [other.id, dupB.id, dupC.id])
            }
            for repeatMode in [RepeatMode.off, .all, .one] {
                queue.repeatMode = repeatMode
                let startID = queue.current?.id
                if repeatMode == .one {
                    XCTAssertEqual(queue.advance(afterPlaybackEnded: true)?.id, startID)
                }
                let second = queue.advance(afterPlaybackEnded: false)
                XCTAssertNotNil(second)
                let third = queue.advance(afterPlaybackEnded: false)
                XCTAssertNotNil(third)
                switch repeatMode {
                case .off, .one:
                    XCTAssertNil(queue.advance(afterPlaybackEnded: false))
                case .all:
                    XCTAssertEqual(queue.advance(afterPlaybackEnded: false)?.id, startID)
                }
                XCTAssertEqual(queue.select(id: startID!)?.id, startID)
            }
        }
        queue.setShuffleEnabled(false)
        XCTAssertEqual(queue.playbackOrder.map(\.id), [other.id, dupB.id, dupC.id])
    }

    func testAudioLibraryQueueBuilderExpandsSingleAndMultiTrackAlbumsWithoutBreakingPlaylists() {
        let l1 = request("A-晴天.mp3")
        let l2 = request("B-夜曲.mp3")
        let single = request("C-以父之名.mp3")
        let l4 = request("D-七里香.mp3")
        let library = [l1, l2, single, l4]

        // 1. Single-track album expands with surrounding library tracks so Prev & Next both work.
        let singleExpanded = AudioLibraryQueueBuilder.build(
            selected: single,
            contextItems: [single],
            libraryItems: library,
            scope: .library,
            keepCollectionScoped: false,
            key: { $0.title },
            title: { $0.title }
        )
        XCTAssertEqual(singleExpanded.items.map(\.title), [l1.title, l2.title, single.title, l4.title])
        XCTAssertEqual(singleExpanded.startingIndex, 2)
        let singleQueue = MediaPlaybackQueue(requests: singleExpanded.items, startingIndex: singleExpanded.startingIndex)
        XCTAssertTrue(singleQueue.canGoPrevious)
        XCTAssertTrue(singleQueue.canGoNext)

        // 2. Multi-track album not present in initial library page inserts alphabetically while keeping album tracks contiguous.
        let m1 = request("M1-花海.flac")
        let m2 = request("M2-兰亭序.flac")
        let unindexedAlbum = AudioLibraryQueueBuilder.build(
            selected: m1,
            contextItems: [m1, m2],
            libraryItems: library,
            scope: .library,
            keepCollectionScoped: false,
            key: { $0.title },
            title: { $0.title }
        )
        XCTAssertEqual(
            unindexedAlbum.items.map(\.title),
            [l1.title, l2.title, single.title, l4.title, m1.title, m2.title]
        )
        XCTAssertEqual(unindexedAlbum.startingIndex, 4)

        // 3. Collection scope or explicit playlist/folder scope does not inject unrelated library tracks.
        let collectionOnly = AudioLibraryQueueBuilder.build(
            selected: single,
            contextItems: [single],
            libraryItems: library,
            scope: .collection,
            keepCollectionScoped: false,
            key: { $0.title },
            title: { $0.title }
        )
        XCTAssertEqual(collectionOnly.items.map(\.title), [single.title])
        XCTAssertEqual(collectionOnly.startingIndex, 0)

        let playlistScoped = AudioLibraryQueueBuilder.build(
            selected: single,
            contextItems: [single],
            libraryItems: library,
            scope: .library,
            keepCollectionScoped: true,
            key: { $0.title },
            title: { $0.title }
        )
        XCTAssertEqual(playlistScoped.items.map(\.title), [single.title])
    }

    func testAudioSeekCoordinatorOptimisticWindowAndLatencyMeasurement() {
        var coordinator = AudioSeekCoordinator()
        let t0 = Date(timeIntervalSince1970: 1_000)

        _ = coordinator.beginSeek(targetSeconds: 42.0, origin: "lyric", holdDuration: 1.5, now: t0)
        // Stale engine callback still near 10s must not snap UI clock backward before deadline.
        let held = coordinator.resolveClock(engineClock: 10.2, toleranceSeconds: 1.75, now: t0.addingTimeInterval(0.18))
        XCTAssertEqual(held.displaySeconds, 42.0, accuracy: 0.001)
        XCTAssertNil(held.settled)

        // Once engine catches up within tolerance, lock releases and settled latency is recorded.
        let settled = coordinator.resolveClock(engineClock: 41.8, toleranceSeconds: 1.75, now: t0.addingTimeInterval(0.32))
        XCTAssertEqual(settled.displaySeconds, 41.8, accuracy: 0.001)
        XCTAssertEqual(settled.settled?.origin, "lyric")
        XCTAssertEqual(settled.settled?.latencyMs, 320)
        XCTAssertEqual(coordinator.lastSettledLatencyMs, 320)

        // After deadline expires with unresponsive engine, optimistic lock clears gracefully.
        let t1 = Date(timeIntervalSince1970: 2_000)
        _ = coordinator.beginSeek(targetSeconds: 90.0, origin: "slider", holdDuration: 0.5, now: t1)
        let expired = coordinator.resolveClock(engineClock: 25.0, toleranceSeconds: 1.75, now: t1.addingTimeInterval(0.6))
        XCTAssertEqual(expired.displaySeconds, 25.0, accuracy: 0.001)
        XCTAssertNil(expired.settled)
        XCTAssertNil(coordinator.optimisticSeconds)

        // Adaptive hold window gives remote LAN/public HTTP Range seeks longer protection against snapback.
        XCTAssertEqual(AudioSeekCoordinator.recommendedHoldDuration(isLocalFile: true, isPrivateNetwork: true), 1.5, accuracy: 0.01)
        XCTAssertEqual(AudioSeekCoordinator.recommendedHoldDuration(isLocalFile: false, isPrivateNetwork: true), 2.5, accuracy: 0.01)
        XCTAssertEqual(AudioSeekCoordinator.recommendedHoldDuration(isLocalFile: false, isPrivateNetwork: false), 4.0, accuracy: 0.01)
        let publicHold = AudioSeekCoordinator.recommendedHoldDuration(isLocalFile: false, isPrivateNetwork: false)
        _ = coordinator.beginSeek(targetSeconds: 120.0, origin: "slider", holdDuration: publicHold, now: t1)
        let stillHeld = coordinator.resolveClock(engineClock: 5.0, toleranceSeconds: 1.75, now: t1.addingTimeInterval(2.2))
        XCTAssertEqual(stillHeld.displaySeconds, 120.0, accuracy: 0.001)
    }

    func testAudioStreamFormatEvidenceSeparatesRequestedPolicyHTTPProbeAndDecodedTrack() {
        // Policy alone without decoder bitrate must never invent "320 kbps".
        let unmeasured = AudioStreamFormatEvidence.summary(
            requestedExtension: "mp3",
            requestedPolicyNote: "320k 策略",
            metadataSampleRateHz: nil,
            httpProbe: AudioHTTPProbeSummary(statusCode: 206, mimeType: "audio/mpeg", contentLength: "2", contentRange: "bytes 0-1/9040000"),
            decodedTrack: AudioDecodedTrackSnapshot(codecFourCC: 0x6167706d, sampleRateHz: 44_100, channels: 2, bitrateBps: 0)
        )
        XCTAssertEqual(unmeasured[0], "请求 MP3 (320k 策略)")
        XCTAssertEqual(unmeasured[1], "实测解码 mpga / 44.1 kHz / 2 ch")
        XCTAssertEqual(unmeasured[2], "HTTP 206 audio/mpeg")
        XCTAssertFalse(unmeasured.joined(separator: " ").contains("kbps"))

        // Measured bitrate from decoder renders separately alongside HTTP response & request policy.
        let measured = AudioStreamFormatEvidence.summary(
            requestedExtension: "mp3",
            requestedPolicyNote: "320k 策略",
            metadataSampleRateHz: 44_100,
            httpProbe: AudioHTTPProbeSummary(statusCode: 206, mimeType: "audio/mpeg", contentLength: "2", contentRange: "bytes 0-1/9040000"),
            decodedTrack: AudioDecodedTrackSnapshot(codecFourCC: 0x6167706d, sampleRateHz: 44_100, channels: 2, bitrateBps: 320_000)
        )
        XCTAssertEqual(measured, [
            "请求 MP3 (320k 策略)",
            "实测解码 mpga / 44.1 kHz / 2 ch / 320 kbps",
            "HTTP 206 audio/mpeg"
        ])
    }

    private func request(_ name: String) -> MediaPlaybackRequest {
        MediaPlaybackRequest(url: URL(fileURLWithPath: "/fixture/" + name), title: name)
    }

    private func file(_ name: String, _ kind: FileKind) -> FileItem {
        FileItem(id: UUID(), name: name, subtitle: name, kind: kind, sizeText: nil, children: [])
    }
}
