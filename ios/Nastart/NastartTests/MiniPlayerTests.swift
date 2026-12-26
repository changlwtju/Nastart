import KSPlayer
import MediaPlayer
import SwiftUI
import UIKit
import XCTest
@testable import Nastart

@MainActor
final class MiniPlayerTests: XCTestCase {
    func testMinimizeAndExpandKeepRendererClockLyricsAndRemoteCommands() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (first, _) = try fixture.track("First", frames: 240)
        let (second, _) = try fixture.track("Second")
        let host = makeHost([first, second])
        defer { host.stop() }
        let folder = try XCTUnwrap(host.folder)
        let track = try XCTUnwrap(folder.audioTrack)
        let session = track.session
        try await waitUntil { session.elapsedSeconds > 0 && track.lyricPresentation.canToggle }
        track.toggleLyrics()
        let before = session.elapsedSeconds

        host.minimizeAudio(folder)
        XCTAssertTrue(host.isAudioMinimized)
        XCTAssertTrue(host.folder === folder)
        XCTAssertTrue(folder.audioTrack?.session === session)
        XCTAssertTrue(MPRemoteCommandCenter.shared().nextTrackCommand.isEnabled)
        try await waitUntil { session.elapsedSeconds > before }

        host.expandAudio()
        XCTAssertFalse(host.isAudioMinimized)
        XCTAssertTrue(folder.audioTrack?.session === session)
        XCTAssertFalse(track.lyricPresentation.showsLyrics)
        XCTAssertGreaterThan(session.elapsedSeconds, before)
    }

    func testUIKitHostDismissesAndRestoresTheSamePlayer() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (request, _) = try fixture.track("First", frames: 480)
        let host = AppPlaybackHost()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        let root = UIHostingController(rootView: PlaybackHostFixture(host: host))
        window.rootViewController = root
        window.makeKeyAndVisible()
        defer {
            host.stop()
            window.isHidden = true
            previousWindow?.makeKey()
        }

        host.openAudio(request)
        try await waitUntil { root.presentedViewController?.viewIfLoaded?.window != nil }
        let player = try XCTUnwrap(root.presentedViewController)
        let folder = try XCTUnwrap(host.folder)
        let track = try XCTUnwrap(folder.audioTrack)
        try await waitUntil { track.session.elapsedSeconds > 0 }

        host.minimizeAudio(folder)
        try await waitUntil { root.presentedViewController == nil }
        let minimizedTime = track.session.elapsedSeconds
        try await waitUntil { track.session.elapsedSeconds > minimizedTime }

        host.expandAudio()
        try await waitUntil { root.presentedViewController === player }
        XCTAssertTrue(folder.audioTrack === track)
        host.stop()
        try await waitUntil { root.presentedViewController == nil }
    }

    func testNaturalEndAndManualNextStartAndLoadMetadataWhileMinimized() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (first, _) = try fixture.track("First", frames: 60)
        let (second, secondReleased) = try fixture.track("第二首", taggedTitle: "第二首樂曲", frames: 300)
        let (third, _) = try fixture.track("第三首", taggedTitle: "第三首樂曲", frames: 300)
        let host = makeHost([first, second, third])
        defer { host.stop() }
        let folder = try XCTUnwrap(host.folder)
        host.minimizeAudio(folder)

        try await waitUntil { folder.active?.request.id == second.id && folder.audioTrack?.display.title == "第二首乐曲" }
        XCTAssertTrue(host.isAudioMinimized)
        XCTAssertEqual(folder.currentTitle, "第二首乐曲")
        XCTAssertEqual(folder.audioTrack?.display.artist, "张国荣")
        XCTAssertNotNil(folder.audioTrack?.artwork)
        try await waitUntil { folder.audioTrack?.session.isPlaying == true }
        let secondSession = folder.audioTrack?.session

        folder.next(from: second.id)
        try await waitUntil { folder.active?.request.id == third.id && folder.audioTrack?.display.title == "第三首乐曲" }
        XCTAssertTrue(host.isAudioMinimized)
        XCTAssertFalse(folder.canGoNext)
        XCTAssertFalse(MPRemoteCommandCenter.shared().nextTrackCommand.isEnabled)
        XCTAssertEqual(folder.currentTitle, "第三首乐曲")
        XCTAssertEqual(folder.audioTrack?.display.artist, "张国荣")
        XCTAssertNotNil(folder.audioTrack?.artwork)
        XCTAssertFalse(folder.audioTrack?.session === secondSession)
        XCTAssertEqual(secondReleased.count, 1)
        try await waitUntil { folder.audioTrack?.session.elapsedSeconds ?? 0 > 0 }
    }

    func testCloseClearAndRemoveLastReleaseTheSession() throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let actions: [(AppPlaybackHost, FolderPlaybackSession, UUID) -> Void] = [
            { host, _, _ in host.stop() },
            { _, folder, _ in folder.clearQueue() },
            { _, folder, id in folder.remove(id: id) }
        ]
        for action in actions {
            let (request, released) = try fixture.track(UUID().uuidString)
            let host = makeHost([request])
            defer { host.stop() }
            let folder = try XCTUnwrap(host.folder)
            host.minimizeAudio(folder)

            action(host, folder, request.id)

            XCTAssertNil(folder.audioTrack)
            XCTAssertNil(host.folder)
            XCTAssertFalse(host.isAudioMinimized)
            XCTAssertEqual(released.count, 1)
        }
    }

    func testNonRepeatingQueueEndClosesMiniPlayer() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (request, released) = try fixture.track("Last", frames: 60)
        let host = makeHost([request])
        defer { host.stop() }
        let folder = try XCTUnwrap(host.folder)
        host.minimizeAudio(folder)

        try await waitUntil { host.folder == nil }

        XCTAssertNil(folder.audioTrack)
        XCTAssertFalse(host.isAudioMinimized)
        XCTAssertEqual(released.count, 1)
    }

    func testIndependentVideoAndNewFolderReplaceMinimizedAudio() throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (first, firstReleased) = try fixture.track("First")
        let host = makeHost([first])
        defer { host.stop() }
        let oldFolder = try XCTUnwrap(host.folder)
        host.minimizeAudio(oldFolder)

        // This is the same boundary used before the video presenter opens.
        host.stopAudio()
        XCTAssertNil(host.folder)
        XCTAssertNil(oldFolder.audioTrack)
        XCTAssertEqual(firstReleased.count, 1)
        XCTAssertFalse(host.isAudioMinimized)

        let (second, secondReleased) = try fixture.track("Second")
        host.openAudio(second)
        let audioFolder = try XCTUnwrap(host.folder)
        audioFolder.start()
        host.minimizeAudio(audioFolder)
        let video = MediaPlaybackRequest(url: fixture.directory.appendingPathComponent("video.mp4"), title: "Video")
        let videoFolder = makeFolder([video])
        host.open(videoFolder)
        XCTAssertTrue(host.folder === videoFolder)
        XCTAssertNil(audioFolder.audioTrack)
        XCTAssertEqual(secondReleased.count, 1)
        XCTAssertFalse(host.isAudioMinimized)
        host.stopAudio()
        XCTAssertTrue(host.folder === videoFolder)
    }

    func testMixedQueueStopsAudioAndRequestsFullScreenForNextVideo() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (audio, released) = try fixture.track("First")
        let video = MediaPlaybackRequest(url: fixture.directory.appendingPathComponent("video.mp4"), title: "Video")
        let host = makeHost([audio, video])
        defer { host.stop() }
        let folder = try XCTUnwrap(host.folder)
        host.minimizeAudio(folder)
        folder.next(from: audio.id)

        try await waitUntil { folder.active?.video != nil }

        XCTAssertTrue(host.folder === folder)
        XCTAssertFalse(host.isAudioMinimized)
        XCTAssertNil(folder.audioTrack)
        XCTAssertEqual(released.count, 1)
        XCTAssertEqual(folder.queue.current?.id, video.id)
    }

    func testAppTabRootMiniPlayerInsetsTabContentAboveTabBar() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (request, _) = try fixture.track("First", frames: 480)
        let host = AppPlaybackHost()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        var measuredContentBottomY: CGFloat = 0
        let rootView = AppTabRootView(playbackHost: host) { _ in
            AnyView(
                NavigationStack {
                    GeometryReader { proxy in
                        let effectiveBottom = proxy.frame(in: .global).maxY
                        Color.clear
                            .onAppear { measuredContentBottomY = effectiveBottom }
                            .onChange(of: effectiveBottom) { measuredContentBottomY = $0 }
                    }
                }
            )
        }
        let root = UIHostingController(rootView: rootView.environmentObject(MediaLibraryRouter()))
        window.rootViewController = root
        window.makeKeyAndVisible()
        defer {
            host.stop()
            window.isHidden = true
            previousWindow?.makeKey()
        }

        try await waitUntil { root.view.window != nil && measuredContentBottomY > 0 }
        let baselineContentBottomY = measuredContentBottomY

        host.openAudio(request)
        try await waitUntil { root.presentedViewController?.viewIfLoaded?.window != nil }
        let folder = try XCTUnwrap(host.folder)

        host.minimizeAudio(folder)
        try await waitUntil { root.presentedViewController == nil && measuredContentBottomY <= baselineContentBottomY - 55 }
        XCTAssertLessThanOrEqual(measuredContentBottomY, baselineContentBottomY - 58)

        if let tabBar = firstSubview(of: window, as: UITabBar.self), !tabBar.isHidden {
            let tabBarFrame = tabBar.convert(tabBar.bounds, to: window)
            XCTAssertLessThanOrEqual(baselineContentBottomY, tabBarFrame.minY + 1)
            XCTAssertLessThanOrEqual(measuredContentBottomY, tabBarFrame.minY - 58)
        }

        host.stop()
        try await waitUntil { abs(measuredContentBottomY - baselineContentBottomY) < 1 }
    }

    func testAudioSessionSavesResumeOnSeekPauseStopAndClearsOnNaturalEnd() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let suiteName = "MiniPlayerTests.resume.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = LocalPlaybackResumeStore(defaults: defaults)
        let key = "dsm-audio-resume-1"
        let (base, _) = try fixture.track("ResumeTrack", frames: 480)
        let firstRequest = MediaPlaybackRequest(
            url: base.url, title: base.title, source: .dsmFile, contentKind: .audio, localResumeKey: key
        )

        let session1 = AudioPlaybackSession(request: firstRequest, resumeStore: store)
        session1.play()
        try await waitUntil { session1.isSeekable && session1.durationSeconds > 5 }
        session1.seek(to: 0.45)
        try await waitUntil { session1.elapsedSeconds >= 3.5 }
        session1.togglePlayback() // pause forces save
        let pausedSaved = try XCTUnwrap(store.entry(for: key))
        XCTAssertGreaterThanOrEqual(pausedSaved.positionSeconds, 3.5)

        session1.stop()
        let stoppedSaved = try XCTUnwrap(store.entry(for: key))
        XCTAssertGreaterThanOrEqual(stoppedSaved.positionSeconds, 3.5)

        let timeline = store.initialTimeline(for: key, playsFromBeginning: false)
        XCTAssertNotNil(timeline.initialPosition)
        XCTAssertGreaterThan(timeline.initialPosition ?? 0, 0.25)

        let resumedRequest = MediaPlaybackRequest(
            url: base.url, title: base.title, source: .dsmFile, contentKind: .audio,
            initialPosition: timeline.initialPosition,
            totalDurationSeconds: timeline.durationSeconds,
            localResumeKey: key
        )
        let session2 = AudioPlaybackSession(request: resumedRequest, resumeStore: store)
        var ended = false
        session2.onPlaybackEnded = { ended = true }
        session2.play()
        try await waitUntil { session2.isSeekable && session2.elapsedSeconds >= 3.5 }
        session2.seek(to: 0.96)
        try await waitUntil { ended }
        session2.stop()

        let cleared = try XCTUnwrap(store.entry(for: key))
        XCTAssertEqual(cleared.positionSeconds, 0)
        XCTAssertEqual(store.initialTimeline(for: key, playsFromBeginning: true).initialPosition, 0)
    }

    func testFolderQueueSavesPerTrackResumeIndependentlyAndAdvancesFromBeginningOnNaturalEnd() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let suiteName = "MiniPlayerTests.queueResume.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = LocalPlaybackResumeStore(defaults: defaults)

        let (base1, _) = try fixture.track("TrackOne", frames: 480)
        let (base2, _) = try fixture.track("TrackTwo", frames: 480)
        let key1 = "queue-track-1"
        let key2 = "queue-track-2"
        store.save(key: key2, position: 5.0, duration: 12.5, audioTrackID: nil, subtitleTrackID: nil, subtitlesDisabled: false)

        let req1 = MediaPlaybackRequest(url: base1.url, title: base1.title, source: .dsmFile, contentKind: .audio, localResumeKey: key1)
        let req2 = MediaPlaybackRequest(url: base2.url, title: base2.title, source: .dsmFile, contentKind: .audio, localResumeKey: key2)
        var recordedFromBeginning: [Bool] = []
        let folder = FolderPlaybackSession(
            queue: MediaPlaybackQueue(requests: [req1, req2]),
            initial: PreparedFolderPlayback(req1),
            resumeStore: store,
            prepare: { req, fromBeginning in
                recordedFromBeginning.append(fromBeginning)
                let key = req.id == req1.id ? key1 : key2
                let timeline = store.initialTimeline(for: key, playsFromBeginning: fromBeginning)
                return PreparedFolderPlayback(MediaPlaybackRequest(
                    url: req.url, title: req.title, source: .dsmFile, contentKind: .audio,
                    initialPosition: timeline.initialPosition,
                    totalDurationSeconds: timeline.durationSeconds,
                    localResumeKey: key
                ))
            }
        )
        let host = AppPlaybackHost()
        host.open(folder)
        folder.start()
        defer { host.stop() }

        let session1 = try XCTUnwrap(folder.audioTrack?.session)
        try await waitUntil { session1.isSeekable && session1.durationSeconds > 5 }
        session1.seek(to: 0.4)
        try await waitUntil { session1.elapsedSeconds >= 3.0 }

        folder.next(from: req1.id)
        try await waitUntil { folder.queue.current?.id == req2.id && folder.active?.request.localResumeKey == key2 }
        XCTAssertEqual(recordedFromBeginning, [false])
        XCTAssertGreaterThanOrEqual(store.entry(for: key1)?.positionSeconds ?? 0, 3.0)

        let session2 = try XCTUnwrap(folder.audioTrack?.session)
        try await waitUntil { session2.isSeekable && session2.elapsedSeconds >= 3.5 }

        // Direct URL without networkSource must not persist into store.
        let directReq = MediaPlaybackRequest(url: base1.url, title: "Direct", source: .directURL, contentKind: .audio, localResumeKey: "direct-key")
        let directSession = AudioPlaybackSession(request: directReq, resumeStore: store)
        directSession.play()
        try await waitUntil { directSession.isSeekable }
        directSession.seek(to: 0.5)
        directSession.stop()
        XCTAssertNil(store.entry(for: "direct-key"))

        // Natural end on track 1 advances to track 2 with fromBeginning = true and clears track 1.
        let folder2 = FolderPlaybackSession(
            queue: MediaPlaybackQueue(requests: [req1, req2]),
            initial: PreparedFolderPlayback(req1),
            resumeStore: store,
            prepare: { req, fromBeginning in
                recordedFromBeginning.append(fromBeginning)
                return PreparedFolderPlayback(req)
            }
        )
        host.open(folder2)
        folder2.start()
        let firstEndSession = try XCTUnwrap(folder2.audioTrack?.session)
        try await waitUntil { firstEndSession.isSeekable && firstEndSession.durationSeconds > 5 }
        firstEndSession.seek(to: 0.96)
        try await waitUntil { folder2.queue.current?.id == req2.id && folder2.active?.request.id == req2.id }
        XCTAssertEqual(recordedFromBeginning.last, true)
        XCTAssertEqual(store.entry(for: key1)?.positionSeconds, 0)
    }

    func testAudioStationViewWorksWithEnvironmentPlaybackHostWithoutEnvironmentObjectCrash() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (req, _) = try fixture.track("AudioStationTrack", frames: 240)
        let host = AppPlaybackHost()
        let connection = NASConnectionStore()
        let hosted = UIHostingController(
            rootView: AudioStationLibraryView()
                .environmentObject(connection)
                .environment(\.appPlaybackHost, host)
        )
        hosted.loadViewIfNeeded()
        hosted.view.layoutIfNeeded()

        let session = FolderPlaybackSession(
            queue: MediaPlaybackQueue(requests: [req]),
            initial: PreparedFolderPlayback(req),
            prepare: { request, _ in PreparedFolderPlayback(request) }
        )
        host.open(session)
        session.start()
        defer { host.stop() }
        host.minimizeAudio(session)
        XCTAssertTrue(host.isAudioMinimized)
        XCTAssertTrue(host.folder === session)
    }

    private func firstSubview<T: UIView>(of view: UIView, as type: T.Type) -> T? {
        if let match = view as? T { return match }
        for child in view.subviews {
            if let match = firstSubview(of: child, as: type) { return match }
        }
        return nil
    }

    private func makeFolder(_ requests: [MediaPlaybackRequest]) -> FolderPlaybackSession {
        FolderPlaybackSession(queue: MediaPlaybackQueue(requests: requests),
                              initial: PreparedFolderPlayback(requests[0]),
                              prepare: { request, _ in PreparedFolderPlayback(request) })
    }

    private func makeHost(_ requests: [MediaPlaybackRequest]) -> AppPlaybackHost {
        let host = AppPlaybackHost()
        let folder = makeFolder(requests)
        host.open(folder)
        folder.start()
        return host
    }

    func testReplayAudioAfterMinimizedStopAndDismissingDialogPresentsNewPlayer() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (first, _) = try fixture.track("FirstTrack", frames: 480)
        let (second, _) = try fixture.track("SecondTrack", frames: 480)
        let host = AppPlaybackHost()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        let root = UIHostingController(rootView: PlaybackHostFixture(host: host))
        window.rootViewController = root
        window.makeKeyAndVisible()
        defer {
            host.stop()
            window.isHidden = true
            previousWindow?.makeKey()
        }

        // 1. Initial audio play -> minimize -> stopAudio() (mirrors Jellyfin video takeover).
        host.openAudio(first)
        try await waitUntil { root.presentedViewController?.viewIfLoaded?.window != nil }
        let firstFolder = try XCTUnwrap(host.folder)
        let firstTrack = try XCTUnwrap(firstFolder.audioTrack)
        try await waitUntil { firstTrack.session.elapsedSeconds > 0 }

        host.minimizeAudio(firstFolder)
        try await waitUntil { root.presentedViewController == nil && host.isAudioMinimized }

        host.stopAudio()
        XCTAssertNil(host.folder)
        XCTAssertFalse(host.isAudioMinimized)

        // 2. Replay while a UIAlertController confirmation dialog is mid-dismissal.
        let alert = UIAlertController(title: "继续播放", message: nil, preferredStyle: .actionSheet)
        root.present(alert, animated: false)
        alert.dismiss(animated: true)
        host.openAudio(second)

        try await waitUntil { root.presentedViewController?.viewIfLoaded?.window != nil && host.folder?.audioTrack != nil }
        let secondFolder = try XCTUnwrap(host.folder)
        let secondTrack = try XCTUnwrap(secondFolder.audioTrack)
        XCTAssertEqual(secondFolder.active?.request.id, second.id)
        try await waitUntil { secondTrack.session.elapsedSeconds > 0 }

        host.minimizeAudio(secondFolder)
        try await waitUntil { root.presentedViewController == nil && host.isAudioMinimized }
    }

    func testCloseDuringActiveAudioTransitionInvokesAfterCloseForNewPlayer() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (first, _) = try fixture.track("FirstTransition", frames: 480)
        let (second, _) = try fixture.track("SecondTransition", frames: 480)
        let host = AppPlaybackHost()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        let root = UIHostingController(rootView: PlaybackHostFixture(host: host))
        window.rootViewController = root
        window.makeKeyAndVisible()
        defer {
            host.stop()
            window.isHidden = true
            previousWindow?.makeKey()
        }

        // Start first audio, trigger animated minimize, then stop & open second while dismiss animation is in flight.
        host.openAudio(first)
        try await waitUntil {
            host.folder?.audioTrack != nil && root.presentedViewController?.viewIfLoaded?.window != nil
        }
        let firstFolder = try XCTUnwrap(host.folder)
        let firstController = try XCTUnwrap(root.presentedViewController)
        host.minimizeAudio(firstFolder)
        try await Task.sleep(nanoseconds: 20_000_000)
        host.stopAudio()
        host.openAudio(second)

        try await waitUntil {
            host.folder?.active?.request.id == second.id
                && host.folder?.audioTrack != nil
                && root.presentedViewController !== firstController
                && root.presentedViewController?.viewIfLoaded?.window != nil
        }
        let secondTrack = try XCTUnwrap(host.folder?.audioTrack)
        try await waitUntil { secondTrack.session.elapsedSeconds > 0 }
    }

    func testFolderQueuePreservesAudioPlaybackRateAcrossTrackChanges() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let (first, _) = try fixture.track("RateFirst", frames: 300)
        let (second, _) = try fixture.track("RateSecond", frames: 300)
        let host = makeHost([first, second])
        defer { host.stop() }
        let folder = try XCTUnwrap(host.folder)
        let track1 = try XCTUnwrap(folder.audioTrack)
        track1.session.setPlaybackRate(1.5)
        XCTAssertEqual(folder.audioPlaybackRate, 1.5, accuracy: 0.001)

        folder.next(from: first.id)
        try await waitUntil { folder.active?.request.id == second.id && folder.audioTrack != nil }
        let track2 = try XCTUnwrap(folder.audioTrack)
        XCTAssertEqual(track2.session.playbackRate, 1.5, accuracy: 0.001)
    }

    func testVideoPictureInPictureClosedAdvancesDeferredEndWhenQueued() async throws {
        let fixture = try AudioFixture()
        defer { fixture.remove() }
        let videoURL1 = fixture.directory.appendingPathComponent("video-1.mp4")
        let videoURL2 = fixture.directory.appendingPathComponent("video-2.mp4")
        let video1 = MediaPlaybackRequest(url: videoURL1, title: "Video 1", contentKind: .video)
        let video2 = MediaPlaybackRequest(url: videoURL2, title: "Video 2", contentKind: .video)

        var pipActive = true
        let folder = FolderPlaybackSession(
            queue: MediaPlaybackQueue(requests: [video1, video2]),
            initial: PreparedFolderPlayback(video1),
            prepare: { req, _ in PreparedFolderPlayback(req) }
        )
        folder.start()
        defer { folder.stop() }
        folder.connect(
            itemID: video1.id,
            clock: { 12 },
            restart: { true },
            canReplaceRenderer: { !pipActive }
        )
        folder.finished(itemID: video1.id)
        XCTAssertEqual(folder.active?.request.id, video1.id)

        pipActive = false
        let keptOpen = folder.handleVideoPictureInPictureClosed(itemID: video1.id)
        XCTAssertTrue(keptOpen)
        try await waitUntil { folder.active?.request.id == video2.id }
        XCTAssertEqual(folder.queue.current?.id, video2.id)
    }

    func testPlayerNowPlayingClearRespectsOwner() {
        let ownerA = UUID()
        let ownerB = UUID()
        PlayerNowPlaying.set([MPMediaItemPropertyTitle: "Owned Video"], owner: ownerA)
        XCTAssertEqual(
            MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPMediaItemPropertyTitle] as? String,
            "Owned Video"
        )

        PlayerNowPlaying.clear(owner: ownerB)
        XCTAssertEqual(
            MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPMediaItemPropertyTitle] as? String,
            "Owned Video"
        )

        PlayerNowPlaying.clear(owner: ownerA)
        XCTAssertNil(MPNowPlayingInfoCenter.default().nowPlayingInfo)
    }

    private func waitUntil(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
        for _ in 0..<100 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTFail("Playback condition timed out", file: file, line: line)
        throw CancellationError()
    }
}

private struct PlaybackHostFixture: View {
    @ObservedObject var host: AppPlaybackHost

    var body: some View {
        Color.clear
            .safeAreaInset(edge: .bottom) {
                if host.isAudioMinimized, let folder = host.folder {
                    MiniPlayerBar(folder: folder, expand: host.expandAudio, close: { host.stop(folder) })
                }
            }
            .folderPlaybackCover(host: host)
    }
}

private final class ReleaseCount {
    var count = 0
}

private struct AudioFixture {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func remove() { try? FileManager.default.removeItem(at: directory) }

    func track(_ filename: String, taggedTitle: String? = nil, frames: Int = 240) throws
        -> (MediaPlaybackRequest, ReleaseCount) {
        let url = directory.appendingPathComponent(filename).appendingPathExtension("mp3")
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        let tags = frame("TIT2", Data([3]) + Data((taggedTitle ?? filename).utf8))
            + frame("TPE1", Data([3]) + Data("張國榮".utf8))
            + frame("USLT", Data([3]) + Data("eng\0[00:00.01]測試".utf8))
            + frame("APIC", Data([3]) + Data("image/png\0".utf8) + Data([3, 0]) + picture)
        var file = Data([0x49, 0x44, 0x33, 4, 0, 0]) + length(tags.count) + tags
        // MPEG-1 Layer III, 128 kb/s and 44.1 kHz. Empty frames decode to silence.
        let audioFrame = Data([0xFF, 0xFB, 0x90, 0x64]) + Data(repeating: 0, count: 413)
        for _ in 0..<frames { file.append(audioFrame) }
        try file.write(to: url)
        let released = ReleaseCount()
        let tracker = MediaPlaybackTracker(releaseResources: { released.count += 1 }, eventHandler: { _ in })
        return (MediaPlaybackRequest(url: url, title: url.lastPathComponent, source: .dsmFile,
                                     contentKind: .audio, playbackTracker: tracker), released)
    }

    private func frame(_ id: String, _ body: Data) -> Data {
        Data(id.utf8) + length(body.count) + Data([0, 0]) + body
    }

    private func length(_ size: Int) -> Data {
        Data([21, 14, 7, 0].map { UInt8((size >> $0) & 0x7F) })
    }
}

@MainActor
final class VideoPlayerGestureAndPictureTests: XCTestCase {
    @MainActor
    func testSingleDragCannotRaiseVolumeMoreThanTenPercentagePoints() {
        XCTAssertEqual(VideoPlayerGesturePolicy.volumeLevel(
            startValue: 0.05, translationHeight: -400, playerHeight: 390), 0.15, accuracy: 0.0001)
        XCTAssertEqual(VideoPlayerGesturePolicy.volumeLevel(
            startValue: 0.05, translationHeight: 400, playerHeight: 390), 0, accuracy: 0.0001)
    }

    @MainActor
    func testVolumeZoneAvoidsSubtitleControlsAndPanelOwnsItsDrags() {
        let size = CGSize(width: 844, height: 390)
        let volumeZone = CGPoint(x: 700, y: 195)
        XCTAssertTrue(VideoPlayerGesturePolicy.allowsVolumeDrag(at: volumeZone, playerSize: size))
        XCTAssertFalse(VideoPlayerGesturePolicy.allowsVolumeDrag(at: CGPoint(x: 700, y: 290), playerSize: size))
        XCTAssertFalse(VideoPlayerGesturePolicy.allowsVolumeDrag(at: CGPoint(x: 530, y: 195), playerSize: size))
        XCTAssertFalse(VideoPlayerGesturePolicy.allowsDragStart(
            location: volumeZone, playerSize: size, controlsVisible: true, topBarExclusion: 50,
            bottomBarExclusion: 120, panelOpen: true))
    }

    func testDoubleTapZonesAndAccumulation() {
        XCTAssertEqual(VideoPlayerGesturePolicy.doubleTapZone(at: 0, playerWidth: 390), .rewind)
        XCTAssertEqual(VideoPlayerGesturePolicy.doubleTapZone(at: 194, playerWidth: 390), .rewind)
        XCTAssertEqual(VideoPlayerGesturePolicy.doubleTapZone(at: 195, playerWidth: 390), .forward)
        XCTAssertEqual(VideoPlayerGesturePolicy.doubleTapZone(at: 390, playerWidth: 390), .forward)
        XCTAssertNil(VideoPlayerGesturePolicy.doubleTapZone(at: -1, playerWidth: 390))
        XCTAssertNil(VideoPlayerGesturePolicy.doubleTapZone(at: 100, playerWidth: 0))

        XCTAssertEqual(VideoDoubleTapZone.rewind.deltaSeconds, -10)
        XCTAssertEqual(VideoDoubleTapZone.forward.deltaSeconds, 10)

        let first = VideoPlayerGesturePolicy.accumulatedDoubleTapDelta(
            previousDelta: nil, zone: .forward, lastTapAt: nil, now: 10.0)
        XCTAssertEqual(first, 10)
        let secondSameSide = VideoPlayerGesturePolicy.accumulatedDoubleTapDelta(
            previousDelta: first, zone: .forward, lastTapAt: 10.0, now: 10.4)
        XCTAssertEqual(secondSameSide, 20)
        let switchedSide = VideoPlayerGesturePolicy.accumulatedDoubleTapDelta(
            previousDelta: secondSameSide, zone: .rewind, lastTapAt: 10.4, now: 10.7)
        XCTAssertEqual(switchedSide, -10)
        let expiredWindow = VideoPlayerGesturePolicy.accumulatedDoubleTapDelta(
            previousDelta: -10, zone: .rewind, lastTapAt: 10.7, now: 12.0)
        XCTAssertEqual(expiredWindow, -10)

        // Default double-tap toggles play/pause anywhere within valid bounds.
        XCTAssertEqual(VideoPlayerGesturePolicy.doubleTapAction(at: 40, playerWidth: 390), .togglePlayPause)
        XCTAssertEqual(VideoPlayerGesturePolicy.doubleTapAction(at: 195, playerWidth: 390), .togglePlayPause)
        XCTAssertEqual(VideoPlayerGesturePolicy.doubleTapAction(at: 350, playerWidth: 390), .togglePlayPause)
        XCTAssertNil(VideoPlayerGesturePolicy.doubleTapAction(at: -1, playerWidth: 390))
        XCTAssertNil(VideoPlayerGesturePolicy.doubleTapAction(at: 100, playerWidth: 0))
        XCTAssertEqual(
            VideoPlayerGesturePolicy.doubleTapAction(at: 40, playerWidth: 390, seekOnDoubleTap: true),
            .seek(.rewind)
        )
    }

    func testPanAxisZonesAndControlBarNonConflict() {
        let size = CGSize(width: 844, height: 390)
        XCTAssertEqual(
            VideoPlayerGesturePolicy.panMode(startX: 120, translation: CGSize(width: 4, height: -40), playerWidth: size.width),
            .brightness
        )
        XCTAssertEqual(
            VideoPlayerGesturePolicy.panMode(startX: 700, translation: CGSize(width: -4, height: -40), playerWidth: size.width),
            .volume
        )
        XCTAssertEqual(
            VideoPlayerGesturePolicy.panMode(startX: 200, translation: CGSize(width: 48, height: 8), playerWidth: size.width),
            .seeking
        )
        XCTAssertNil(
            VideoPlayerGesturePolicy.panMode(startX: 200, translation: CGSize(width: 20, height: 19), playerWidth: size.width)
        )

        XCTAssertFalse(VideoPlayerGesturePolicy.allowsDragStart(
            location: CGPoint(x: 200, y: 12), playerSize: size,
            controlsVisible: false, topBarExclusion: 88, bottomBarExclusion: 120))
        XCTAssertFalse(VideoPlayerGesturePolicy.allowsDragStart(
            location: CGPoint(x: 200, y: 380), playerSize: size,
            controlsVisible: false, topBarExclusion: 88, bottomBarExclusion: 120))
        XCTAssertFalse(VideoPlayerGesturePolicy.allowsDragStart(
            location: CGPoint(x: 200, y: 60), playerSize: size,
            controlsVisible: true, topBarExclusion: 88, bottomBarExclusion: 120))
        XCTAssertFalse(VideoPlayerGesturePolicy.allowsDragStart(
            location: CGPoint(x: 200, y: 310), playerSize: size,
            controlsVisible: true, topBarExclusion: 88, bottomBarExclusion: 120))
        XCTAssertTrue(VideoPlayerGesturePolicy.allowsDragStart(
            location: CGPoint(x: 200, y: 60), playerSize: size,
            controlsVisible: false, topBarExclusion: 88, bottomBarExclusion: 120))
        XCTAssertTrue(VideoPlayerGesturePolicy.allowsDragStart(
            location: CGPoint(x: 700, y: 195), playerSize: size,
            controlsVisible: true, topBarExclusion: 88, bottomBarExclusion: 120))
    }

    func testVerticalLevelAdjustmentClampsRange() {
        XCTAssertEqual(VideoPlayerGesturePolicy.clampedLevel(
            startValue: 0.5, translationHeight: -1000, playerHeight: 390), 1.0, accuracy: 0.001)
        XCTAssertEqual(VideoPlayerGesturePolicy.clampedLevel(
            startValue: 0.5, translationHeight: 1000, playerHeight: 390), 0.0, accuracy: 0.001)
        XCTAssertGreaterThan(VideoPlayerGesturePolicy.clampedLevel(
            startValue: 0.4, translationHeight: -80, playerHeight: 390), 0.4)
        XCTAssertLessThan(VideoPlayerGesturePolicy.clampedLevel(
            startValue: 0.4, translationHeight: 80, playerHeight: 390), 0.4)
    }

    func testPictureModesSyncEnginesAndStretchSubtitles() throws {
        XCTAssertEqual(VideoPictureMode.fit.next(), .fill)
        XCTAssertEqual(VideoPictureMode.fill.next(), .stretch)
        XCTAssertEqual(VideoPictureMode.stretch.next(), .fit)

        XCTAssertEqual(VideoPictureMode.fit.avVideoGravity, .resizeAspect)
        XCTAssertEqual(VideoPictureMode.fill.avVideoGravity, .resizeAspectFill)
        XCTAssertEqual(VideoPictureMode.stretch.avVideoGravity, .resize)

        XCTAssertEqual(VideoPictureMode.fit.ksContentMode, .scaleAspectFit)
        XCTAssertEqual(VideoPictureMode.fill.ksContentMode, .scaleAspectFill)
        XCTAssertEqual(VideoPictureMode.stretch.ksContentMode, .scaleToFill)

        let controls = GreenfieldPlaybackControls()
        let coordinator = KSVideoPlayer.Coordinator()
        controls.updateScale = { coordinator.videoContentMode = $0.ksContentMode }
        XCTAssertEqual(controls.pictureMode, .fit)
        XCTAssertFalse(controls.fillsScreen)

        controls.setPictureMode(.stretch)
        XCTAssertEqual(controls.pictureMode, .stretch)
        XCTAssertFalse(controls.fillsScreen)
        XCTAssertEqual(coordinator.videoContentMode, .scaleToFill)
        XCTAssertFalse(coordinator.isScaleAspectFill)

        controls.setFillsScreen(true)
        XCTAssertEqual(controls.pictureMode, .fill)
        XCTAssertTrue(controls.fillsScreen)
        XCTAssertEqual(coordinator.videoContentMode, .scaleAspectFill)
        XCTAssertTrue(coordinator.isScaleAspectFill)

        // Switching from .fill to .stretch must not revert to .scaleAspectFit.
        controls.setPictureMode(.stretch)
        XCTAssertEqual(controls.pictureMode, .stretch)
        XCTAssertFalse(controls.fillsScreen)
        XCTAssertEqual(coordinator.videoContentMode, .scaleToFill)
        XCTAssertFalse(coordinator.isScaleAspectFill)

        let viewport = CGSize(width: 844, height: 390)
        let video = CGSize(width: 1920, height: 1080)
        let stretched = try XCTUnwrap(SubtitleViewportGeometry.videoFrame(
            viewport: viewport, video: video, pictureMode: .stretch))
        XCTAssertEqual(stretched, CGRect(origin: .zero, size: viewport))
        let stretchedRect = try XCTUnwrap(SubtitleViewportGeometry.videoRect(
            viewport: viewport, video: video, pictureMode: .stretch))
        XCTAssertEqual(stretchedRect, CGRect(origin: .zero, size: viewport))
        let bitmap = try XCTUnwrap(SubtitleViewportGeometry.imageRect(
            origin: CGPoint(x: 960, y: 540), image: CGSize(width: 192, height: 108),
            canvas: video, videoFrame: stretched))
        XCTAssertEqual(bitmap.minX, 422, accuracy: 0.001)
        XCTAssertEqual(bitmap.minY, 195, accuracy: 0.001)
        XCTAssertEqual(bitmap.width, 84.4, accuracy: 0.001)
        XCTAssertEqual(bitmap.height, 39.0, accuracy: 0.001)
    }

    @MainActor
    func testSubtitleAppearanceScaleOffsetPiPParityAndReset() {
        let suiteName = "nastart.tests.subtitleappearance.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let store = PlaybackSubtitleAppearanceStore(defaults: defaults)
        XCTAssertTrue(store.appearance.isDefaultAppearance)

        store.setScalePreset(.large)
        store.stepVerticalOffset(by: 0.04)
        XCTAssertEqual(store.appearance.scalePreset, .large)
        XCTAssertEqual(store.appearance.verticalOffsetFraction, 0.04, accuracy: 0.0001)

        // Persist and reload from UserDefaults.
        let reloaded = PlaybackSubtitleAppearanceStore(defaults: defaults)
        XCTAssertEqual(reloaded.appearance, store.appearance)

        // Clamping lower & upper vertical offset bounds keeps bilingual text inside the video rect.
        reloaded.stepVerticalOffset(by: 1.0)
        XCTAssertEqual(reloaded.appearance.verticalOffsetFraction, 0.16, accuracy: 0.0001)
        reloaded.stepVerticalOffset(by: -1.0)
        XCTAssertEqual(reloaded.appearance.verticalOffsetFraction, -0.02, accuracy: 0.0001)

        let landscapeVideo = CGRect(x: 0, y: 0, width: 844, height: 390)
        let standardSize = PlaybackSubtitleLayoutPolicy.scaledPointSize(baseSize: 20, preset: .standard)
        let extraLargeSize = PlaybackSubtitleLayoutPolicy.scaledPointSize(baseSize: 20, preset: .extraLarge)
        XCTAssertEqual(standardSize, 20, accuracy: 0.001)
        XCTAssertEqual(extraLargeSize, 30, accuracy: 0.001)

        let raisedInset = PlaybackSubtitleLayoutPolicy.resolvedBottomInset(
            baseInset: 16,
            videoRect: landscapeVideo,
            verticalOffsetFraction: 0.16
        )
        XCTAssertGreaterThan(raisedInset, 16)
        XCTAssertLessThanOrEqual(raisedInset, landscapeVideo.height * 0.45 + 0.001)

        let pipStandardFont = PlaybackSubtitleLayoutPolicy.pipFontSize(canvasHeight: 720, preset: .standard)
        let pipLargeFont = PlaybackSubtitleLayoutPolicy.pipFontSize(canvasHeight: 720, preset: .large)
        XCTAssertGreaterThan(pipLargeFont, pipStandardFont)

        let pipBaseY = PlaybackSubtitleLayoutPolicy.pipTextOriginY(
            canvasHeight: 720,
            textHeight: 40,
            verticalOffsetFraction: 0
        )
        let pipRaisedY = PlaybackSubtitleLayoutPolicy.pipTextOriginY(
            canvasHeight: 720,
            textHeight: 40,
            verticalOffsetFraction: 0.10
        )
        XCTAssertLessThan(pipRaisedY, pipBaseY)

        reloaded.resetAll()
        XCTAssertTrue(reloaded.appearance.isDefaultAppearance)
    }

    @MainActor
    func testSubtitleDelayPerVideoPersistenceAndEngineSync() throws {
        let suiteName = "nastart.tests.subtitledelay.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let keyA = PlaybackSubtitleDelayStore.videoKey(
            localResumeKey: "jellyfin:movie-a",
            sourceRawValue: "jellyfin",
            title: "Movie A"
        )
        let keyB = PlaybackSubtitleDelayStore.videoKey(
            localResumeKey: nil,
            sourceRawValue: "networkMedia",
            title: "Movie B"
        )

        let delayStore = PlaybackSubtitleDelayStore(defaults: defaults)
        XCTAssertEqual(delayStore.stepDelay(forVideoKey: keyA, by: 0.5), 0.5, accuracy: 0.001)
        XCTAssertEqual(delayStore.stepDelay(forVideoKey: keyA, by: 1.0), 1.5, accuracy: 0.001)
        XCTAssertEqual(delayStore.stepDelay(forVideoKey: keyB, by: -0.5), -0.5, accuracy: 0.001)

        let reloaded = PlaybackSubtitleDelayStore(defaults: defaults)
        XCTAssertEqual(reloaded.delay(forVideoKey: keyA), 1.5, accuracy: 0.001)
        XCTAssertEqual(reloaded.delay(forVideoKey: keyB), -0.5, accuracy: 0.001)

        // Clamps to [-10, 10] and deletes zero entries.
        XCTAssertEqual(reloaded.stepDelay(forVideoKey: keyA, by: 20), 10.0, accuracy: 0.001)
        reloaded.setDelay(0, forVideoKey: keyA)
        XCTAssertEqual(reloaded.delay(forVideoKey: keyA), 0, accuracy: 0.001)

        // Verify engine controls & external subtitle overlay cue shifting (+1.5s = later, -1.5s = earlier).
        let controls = GreenfieldPlaybackControls()
        let coordinator = KSVideoPlayer.Coordinator()
        controls.subtitleDelayAction = { delay in
            coordinator.subtitleModel.subtitleDelay = delay
        }
        controls.setSubtitleDelay(1.5)
        XCTAssertEqual(controls.subtitleDelaySeconds, 1.5, accuracy: 0.001)
        XCTAssertEqual(coordinator.subtitleModel.subtitleDelay, 1.5, accuracy: 0.001)

        let srtURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("subtitle-delay-test-\(UUID().uuidString).srt")
        try "1\n00:00:10,000 --> 00:00:12,000\nHello Delay\n".write(to: srtURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: srtURL) }

        let overlay = CJKSubtitleOverlayModel()
        overlay.setURL(srtURL)
        let deadline = Date().addingTimeInterval(2.0)
        overlay.update(time: 10.5)
        while overlay.text == nil && Date() < deadline {
            waitBriefRunLoopTick()
            overlay.update(time: 10.5)
        }
        XCTAssertEqual(overlay.text, "Hello Delay")

        // +1.5s (later): cue at 10..12 now shows at 11.5..13.5, hidden at 10.5.
        overlay.setDelay(1.5)
        XCTAssertNil(overlay.text)
        overlay.update(time: 12.0)
        XCTAssertEqual(overlay.text, "Hello Delay")

        // -1.5s (earlier): cue at 10..12 now shows at 8.5..10.5.
        overlay.setDelay(-1.5)
        overlay.update(time: 9.0)
        XCTAssertEqual(overlay.text, "Hello Delay")
    }

    func testWave3BIntegrationsAndLocalizationParity() throws {
        XCTAssertEqual(
            NastartPlayerIntegrations.products.map(\.rawValue),
            ["jellyfin", "emby", "plex", "audioStation", "navidrome", "subsonic"]
        )

        let enURL = try XCTUnwrap(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en"))
        let zhURL = try XCTUnwrap(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "zh-Hans"))
        let enDict = try XCTUnwrap(NSDictionary(contentsOf: enURL) as? [String: String])
        let zhDict = try XCTUnwrap(NSDictionary(contentsOf: zhURL) as? [String: String])
        XCTAssertEqual(Set(enDict.keys), Set(zhDict.keys))

        for key in [
            "mine.players.integration.native_ready",
            "devices.containers.empty",
            "devices.containers.empty_hint",
            "tasks.detail.delete_confirm",
            "launchpad.services.reset.confirm",
            "service.endpoint.restore_auto.confirm",
            "mine.licenses.notice_title",
            "mine.licenses.first_party_summary"
        ] {
            XCTAssertNotNil(enDict[key], "Missing en localization for \(key)")
            XCTAssertNotNil(zhDict[key], "Missing zh-Hans localization for \(key)")
        }
    }

    func testAcknowledgementNoticeParagraphsPreserveTextAndBoundAccessibilityNodes() throws {
        let app = Bundle(for: AppearanceStore.self)
        let url = try XCTUnwrap(app.url(forResource: "GPL-3.0", withExtension: "txt",
                                        subdirectory: "ThirdPartyAcknowledgements/Notices"))
        let license = try String(contentsOf: url, encoding: .utf8)
        for raw in [license, "one\r\n\r\ntwo\n \nthree",
                    String(repeating: "许可证🎵", count: 400),
                    String(repeating: "  long line ", count: 200)] {
            let paragraphs = AcknowledgementNoticeFormatter.paragraphs(from: raw)
            XCTAssertGreaterThan(paragraphs.count, 1)
            XCTAssertTrue(paragraphs.allSatisfy { $0.count <= AcknowledgementNoticeFormatter.maximumParagraphLength })
            XCTAssertEqual(Array(paragraphs.joined().utf8), Array(raw.utf8))
        }
        XCTAssertEqual(AcknowledgementNoticeFormatter.paragraphs(from: "First.\n\nSecond."),
                       ["First.\n\n", "Second."])
    }

    private func waitBriefRunLoopTick() {
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
    }
}
