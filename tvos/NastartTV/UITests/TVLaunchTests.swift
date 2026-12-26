import XCTest
import UIKit

final class TVLaunchTests: XCTestCase {
    func testOfflineDarkVideoServicesReturnToOriginalCards() {
        verifyVideoServicesRoundTrip(theme: "cleanGrid", nextService: .right)
    }

    func testOfflineStackedVideoServicesReturnToOriginalCards() {
        verifyVideoServicesRoundTrip(theme: "commandCenter", nextService: .down)
    }

    func testOfflineLightVideoServicesReturnToOriginalCards() {
        verifyVideoServicesRoundTrip(theme: "commandCenter", nextService: .down, appearance: "light")
    }

    private func verifyVideoServicesRoundTrip(theme: String, nextService: XCUIRemote.Button, appearance: String = "dark") {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "launchpad-root", "--offline-ui-theme", theme,
                               "--offline-ui-appearance", appearance, "--offline-tv-media-services"]
        app.launchEnvironment = [:]
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["fixture.tv.emby"].waitForExistence(timeout: 10))
        let remote = XCUIRemote.shared

        assertOfflineFocus("fixture.tv.emby", in: app)
        remote.press(.select)
        let embyCard = app.buttons["tv.emby.resume.sample"]
        XCTAssertTrue(embyCard.waitForExistence(timeout: 5))
        XCTAssertTrue(focusByDown(embyCard, app: app, maxMoves: 3))
        if appearance == "light" { captureLaunchpad("p2-light-emby-catalog", app) }
        remote.press(.select)
        XCTAssertTrue(app.buttons["tv.emby.play"].waitForExistence(timeout: 5))
        if appearance == "light" { captureLaunchpad("p2-light-emby-detail", app) }
        XCTAssertEqual(app.buttons["tv.emby.item.favorite"].value as? String, "已收藏")
        XCTAssertEqual(app.buttons["tv.emby.item.played"].value as? String, "已看")
        offlineStep(.menu, "tv.emby.resume.sample", app)
        offlineStep(.menu, "fixture.tv.emby", app)
        if appearance == "light" { captureLaunchpad("p2-light-emby-return", app) }

        offlineStep(nextService, "fixture.tv.plex", app)
        remote.press(.select)
        let plexCard = app.buttons["tv.plex.resume.sample"]
        XCTAssertTrue(plexCard.waitForExistence(timeout: 5))
        XCTAssertTrue(focusByDown(plexCard, app: app, maxMoves: 5))
        if appearance == "light" { captureLaunchpad("p2-light-plex-catalog", app) }
        remote.press(.select)
        XCTAssertTrue(app.buttons["tv.plex.play"].waitForExistence(timeout: 5))
        if appearance == "light" { captureLaunchpad("p2-light-plex-detail", app) }
        offlineStep(.menu, "tv.plex.resume.sample", app)
        offlineStep(.menu, "fixture.tv.plex", app)
        if appearance == "light" { captureLaunchpad("p2-light-plex-return", app) }
    }

    func testStackedContainersOpensDetailsAndReturnsToSourceRow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "devices-root", "--offline-ui-theme", "commandCenter",
                               "--offline-stacked-first-batch", "--offline-stacked-containers"]
        app.launch()
        defer { app.terminate() }
        focusDown(to: "tv.device.containers", in: app)
        XCUIRemote.shared.press(.select)
        let source = "tv.container.item.container:fixture-navidrome"
        focusDown(to: source, in: app)
        XCUIRemote.shared.press(.select)
        let close = "tv.container.detail.close"
        assertOfflineFocus(close, in: app)
        XCTAssertTrue(app.staticTexts["当前服务"].exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "公布端口")).firstMatch.exists)
        let mediaEntry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "打开音乐库")).firstMatch
        XCTAssertTrue(mediaEntry.exists)
        XCTAssertLessThan(mediaEntry.frame.height, 100)
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "stacked-container-directory-detail"; image.lifetime = .keepAlways; add(image)
        offlineStep(.left, source, app)
        offlineStep(.right, close, app)
        let fingerprint = app.staticTexts.matching(NSPredicate(
            format: "identifier == %@ AND label CONTAINS %@", "tv.service.fingerprint", "productHint: navidrome"
        )).firstMatch
        for _ in 0..<5 where !fingerprint.hasFocus { XCUIRemote.shared.press(.down) }
        assertOfflineFocus(fingerprint, in: app)
        offlineStep(.menu, source, app)
        XCTAssertFalse(app.buttons[close].exists)
        offlineStep(.menu, "tv.device.containers", app)
    }

    func testStackedFilesRemoteReturnsThroughBothLevels() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "devices-root", "--offline-ui-theme", "commandCenter",
                               "--offline-stacked-first-batch", "--offline-stacked-files"]
        app.launch()
        defer { app.terminate() }

        focusDown(to: "tv.device.files", in: app)
        XCUIRemote.shared.press(.select)
        focusDown(to: "tv.files.item./Backup", in: app)
        XCUIRemote.shared.press(.select)
        let notes = "tv.files.item./Backup/server-notes.txt"
        focusDown(to: notes, in: app)
        XCUIRemote.shared.press(.select)
        let close = "tv.files.information.close"
        XCTAssertTrue(app.buttons[close].waitForExistence(timeout: 5))
        assertOfflineFocus(close, in: app)
        offlineStep(.left, notes, app)
        offlineStep(.right, close, app)
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "stacked-files-two-columns"; image.lifetime = .keepAlways; add(image)
        offlineStep(.menu, notes, app)
        XCTAssertFalse(app.buttons[close].exists)
        offlineStep(.menu, "tv.files.item./Backup", app)
    }

    func testStackedSettingsRemoteMovesBetweenColumnsAndReturns() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "launchpad-root", "--offline-ui-theme", "commandCenter",
                               "--offline-stacked-first-batch", "--offline-ui-tab", "mine"]
        app.launch()
        defer { app.terminate() }

        let appearance = "tv.settings.appearance"
        focusDown(to: appearance, in: app)
        XCUIRemote.shared.press(.select)
        let display = "tv.appearance.mode.light"
        focusDown(to: display, in: app)
        offlineStep(.right, "tv.theme.commandCenter", app)
        offlineStep(.down, "tv.theme.glassDeck", app)
        XCTAssertTrue(app.buttons["tv.theme.commandCenter"].isSelected)
        XCTAssertFalse(app.buttons["tv.theme.glassDeck"].isSelected)
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "stacked-appearance-focus-and-selection"; image.lifetime = .keepAlways; add(image)
        offlineStep(.left, display, app)
        offlineStep(.menu, appearance, app)
    }

    func testStackedAlbumRemoteMovesToTracksAndReturnsToPoster() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus",
                               "-appearance.launchpadTheme", "commandCenter", "-debug.nastart.plusOverride", "YES"]
        app.launch()
        defer { app.terminate() }
        let category = "tv.audiostation.stat.albums"
        let album = "tv.audiostation.album.合成歌手|合成专辑|0"
        XCTAssertTrue(app.buttons[category].waitForExistence(timeout: 10))
        assertOfflineFocus(category, in: app)
        offlineStep(.down, album, app)
        XCUIRemote.shared.press(.select)
        let playAll = "tv.audiostation.collection.playAll"
        XCTAssertTrue(app.staticTexts["tv.album.stacked.trackHeading"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[playAll].waitForExistence(timeout: 5))
        assertOfflineFocus(playAll, in: app)
        offlineStep(.right, "tv.audiostation.collection.track.0", app)
        offlineStep(.left, playAll, app)
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "stacked-album-remote"; image.lifetime = .keepAlways; add(image)
        offlineStep(.menu, album, app)
    }

    func testStackedAudioPlaylistRemoteMovesBetweenSplitColumnsAndRestoresFocus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus",
                               "-appearance.launchpadTheme", "commandCenter", "-debug.nastart.plusOverride", "YES"]
        app.launch()
        defer { app.terminate() }

        let playlistCard = app.buttons["tv.audiostation.playlist.local"]
        let firstPlaylistCard = app.buttons["tv.audiostation.playlist.shared"]
        XCTAssertTrue(playlistCard.waitForExistence(timeout: 10), app.debugDescription)
        // Navigate from Albums category down to the Playlists shelf row, then right to "合成歌单".
        for _ in 0..<8 where !firstPlaylistCard.hasFocus && !playlistCard.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        for _ in 0..<4 where !playlistCard.hasFocus {
            XCUIRemote.shared.press(.right)
        }
        XCTAssertTrue(playlistCard.hasFocus, "Expected playlist shelf card focused: \(app.debugDescription)")
        XCUIRemote.shared.press(.select)

        let playAll = "tv.audiostation.collection.playAll"
        XCTAssertTrue(app.staticTexts["tv.album.stacked.trackHeading"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[playAll].waitForExistence(timeout: 5))
        assertOfflineFocus(playAll, in: app)
        offlineStep(.right, "tv.audiostation.collection.track.0", app)
        offlineStep(.left, playAll, app)
        offlineStep(.menu, "tv.audiostation.playlist.local", app)
    }

    func testStackedNavidromePlaylistAndArtistSplitRemoteNavigation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus", "--offline-navidrome-collections",
                               "-appearance.launchpadTheme", "commandCenter", "-debug.nastart.plusOverride", "YES"]
        app.launch()
        defer { app.terminate() }

        let playlistsCat = app.buttons["tv.navidrome.cat.playlists"]
        XCTAssertTrue(playlistsCat.waitForExistence(timeout: 10), app.debugDescription)
        for _ in 0..<5 where !playlistsCat.hasFocus {
            XCUIRemote.shared.press(.right)
        }
        XCTAssertTrue(playlistsCat.hasFocus)
        XCUIRemote.shared.press(.select)

        let playlistCard = app.buttons["tv.navidrome.playlist.pl-1"]
        XCTAssertTrue(playlistCard.waitForExistence(timeout: 5))
        offlineStep(.down, "tv.navidrome.playlist.pl-1", app)
        XCUIRemote.shared.press(.select)

        let playlistPlayAll = "tv.navidrome.playlist.playAll"
        XCTAssertTrue(app.staticTexts["tv.album.stacked.trackHeading"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[playlistPlayAll].waitForExistence(timeout: 5))
        assertOfflineFocus(playlistPlayAll, in: app)
        offlineStep(.right, "tv.navidrome.track.0", app)
        offlineStep(.left, playlistPlayAll, app)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(playlistCard.waitForExistence(timeout: 5))

        let albumsCat = app.buttons["tv.navidrome.cat.albums"]
        let songsCat = app.buttons["tv.navidrome.cat.songs"]
        let artistsCat = app.buttons["tv.navidrome.cat.artists"]
        for _ in 0..<4 where !(albumsCat.hasFocus || songsCat.hasFocus || artistsCat.hasFocus || playlistsCat.hasFocus) {
            XCUIRemote.shared.press(.up)
        }
        for _ in 0..<4 where !artistsCat.hasFocus {
            if albumsCat.hasFocus || songsCat.hasFocus {
                XCUIRemote.shared.press(.right)
            } else {
                XCUIRemote.shared.press(.left)
            }
        }
        XCTAssertTrue(artistsCat.hasFocus, app.debugDescription)
        XCUIRemote.shared.press(.select)

        let artistRow = app.buttons["tv.navidrome.artist.ar-1"]
        XCTAssertTrue(artistRow.waitForExistence(timeout: 5))
        offlineStep(.down, "tv.navidrome.artist.ar-1", app)
        XCUIRemote.shared.press(.select)

        let artistSummary = app.descendants(matching: .any)["tv.navidrome.artist.stacked.summary"].firstMatch
        let secondAlbum = "tv.navidrome.artist.album.al-2"
        XCTAssertTrue(app.buttons[secondAlbum].waitForExistence(timeout: 5))
        XCTAssertTrue(artistSummary.exists)
        offlineStep(.down, secondAlbum, app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.navidrome.album.playAll"].waitForExistence(timeout: 5))
        offlineStep(.menu, secondAlbum, app)
    }

    func testStackedTasksUsesOneColumnAndKeepsFilterEntry() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tasks-root", "--offline-ui-theme", "commandCenter",
                               "--offline-stacked-first-batch"]
        app.launch()
        defer { app.terminate() }
        let certificate = app.descendants(matching: .any)["tv.tasks.monitor.certificate"].firstMatch
        let domain = app.descendants(matching: .any)["tv.tasks.monitor.domain"].firstMatch
        XCTAssertTrue(certificate.waitForExistence(timeout: 8))
        XCTAssertTrue(domain.exists)
        XCTAssertEqual(certificate.frame.minX, domain.frame.minX, accuracy: 1)
        XCTAssertGreaterThan(domain.frame.minY, certificate.frame.minY)
        XCTAssertFalse(app.buttons["tv.tasks.add"].exists)
        XCTAssertTrue(app.buttons["tv.tasks.pending"].exists)
    }

    private func focusDown(to id: String, in app: XCUIApplication) {
        let item = app.descendants(matching: .any)[id].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 8), "Missing \(id): \(app.debugDescription)")
        for _ in 0..<10 where !item.hasFocus { XCUIRemote.shared.press(.down) }
        assertOfflineFocus(item, in: app)
    }


    func testOfflineMediaFirstLaunchpadResumeAndSourceFocus() {
        continueAfterFailure = false
        let app = launchMediaFirst()
        defer { app.terminate() }
        let resume = "tv.launchpad.resume.sample-film-a"
        let video = "tv.launchpad.source.jellyfin"
        let music = "tv.launchpad.source.navidrome"
        XCTAssertEqual(app.staticTexts["tv.nas.connectionStatus"].label, "在线")
        XCTAssertFalse(app.descendants(matching: .any)["tv.nas.uptime"].exists)
        XCTAssertTrue(app.buttons[resume].exists)
        XCTAssertTrue(app.buttons[video].exists && app.buttons[music].exists)
        XCTAssertGreaterThan(app.buttons[video].frame.minY, app.buttons[resume].frame.maxY)
        XCTAssertGreaterThan(app.buttons[music].frame.minX, app.buttons[video].frame.minX)
        XCTAssertFalse(app.buttons["tv.launchpad.source.emby"].exists, "Discovered but unauthorized services stay in management")
        XCTAssertFalse(app.buttons["tv.service.item.sample-network"].exists)
        XCTAssertFalse(app.buttons["tv.services.manageVisibility"].exists)
        XCTAssertFalse(app.buttons["tv.nas.toggleDiagnostics"].exists)
        XCTAssertFalse(app.buttons["tv.nas.refresh"].exists)

        focusFromLaunchpadTab(resume, app)
        captureLaunchpad("tv-media-first-healthy", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["示例影片 A"].waitForExistence(timeout: 5))
        offlineStep(.menu, resume, app)
        offlineStep(.down, video, app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["Jellyfin"].waitForExistence(timeout: 5))
        offlineStep(.menu, video, app)
        offlineStep(.right, music, app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["Navidrome"].waitForExistence(timeout: 5))
        offlineStep(.menu, music, app)
        offlineStep(.up, "tv.launchpad.resume.sample-film-b", app)
        offlineStep(.left, resume, app)
    }

    func testOfflineMediaFirstLaunchpadKeepsLibrariesDuringDSMTimeout() {
        continueAfterFailure = false
        let app = launchMediaFirst(extra: ["--offline-tv-launchpad-failed"])
        defer { app.terminate() }
        let retry = "tv.launchpad.connectionAction"
        let resume = "tv.launchpad.resume.sample-film-a"
        XCTAssertFalse(app.staticTexts["tv.nas.connectionStatus"].exists)
        XCTAssertTrue(app.buttons[retry].label.contains("NAS 请求超时 · 重试"))
        XCTAssertEqual(app.buttons[retry].frame.height, 56, accuracy: 1)
        XCTAssertGreaterThanOrEqual(app.buttons[retry].frame.width, 184)
        XCTAssertFalse(app.descendants(matching: .any)["tv.nas.uptime"].exists)
        XCTAssertTrue(app.buttons["tv.launchpad.source.jellyfin"].exists)
        XCTAssertTrue(app.buttons["tv.launchpad.source.navidrome"].exists)
        focusFromLaunchpadTab(resume, app)
        captureLaunchpad("tv-media-first-timeout", app)
        offlineStep(.up, retry, app)
        offlineStep(.down, "tv.launchpad.resume.sample-film-b", app)
        offlineStep(.left, resume, app)
    }

    func testOfflineMediaFirstResumeRefreshFallsBackToPreviousNeighbor() {
        continueAfterFailure = false
        let app = launchMediaFirst(extra: ["--offline-tv-launchpad-refresh-resume"])
        defer { app.terminate() }
        let removed = "tv.launchpad.resume.sample-film-a"
        let neighbor = "tv.launchpad.resume.sample-film-b"
        let inserted = "tv.launchpad.resume.sample-film-c"
        focusFromLaunchpadTab(removed, app)
        XCTAssertTrue(app.buttons[neighbor].exists)
        XCUIRemote.shared.press(.select)
        let refresh = app.buttons["tv.launchpad.offline.refreshResume"]
        XCTAssertTrue(refresh.waitForExistence(timeout: 5))
        if !refresh.hasFocus { XCUIRemote.shared.press(.up) }
        assertOfflineFocus(refresh, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons[inserted].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons[removed].exists)
        assertOfflineFocus(neighbor, in: app)
        offlineStep(.left, inserted, app)
    }

    func testOfflineMediaFirstLaunchpadWithPartialDSMAndNoResume() {
        let app = launchMediaFirst(theme: "cleanGrid", extra: ["--offline-tv-launchpad-partial", "--offline-tv-launchpad-no-resume", "--offline-tv-no-plus"])
        defer { app.terminate() }
        XCTAssertTrue(app.staticTexts["tv.nas.connectionStatus"].label.contains("NAS 可达"))
        XCTAssertFalse(app.staticTexts["继续观看"].exists)
        XCTAssertFalse(app.buttons["tv.launchpad.connectionAction"].exists)
        XCTAssertTrue(app.buttons["tv.open.networkLibrary"].exists)
        focusFromLaunchpadTab("tv.launchpad.source.jellyfin", app)
        captureLaunchpad("tv-media-first-partial-clean", app)
    }

    func testOfflineMediaFirstLaunchpadWithoutAuthorizedSources() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "launchpad-root", "--offline-ui-theme", "cleanGrid"]
        app.launch()
        defer { app.terminate() }
        let connection = app.buttons["tv.launchpad.connectionAction"]
        XCTAssertTrue(connection.waitForExistence(timeout: 10))
        XCTAssertTrue(connection.label.contains("NAS 未连接 · 连接 NAS"))
        XCTAssertFalse(app.staticTexts["tv.nas.connectionStatus"].exists)
        XCTAssertFalse(app.staticTexts["继续观看"].exists)
        XCTAssertFalse(app.buttons["tv.launchpad.source.jellyfin"].exists)
        XCTAssertTrue(app.buttons["tv.open.networkLibrary"].exists)
        focusFromLaunchpadTab("tv.launchpad.connectionAction", app)
    }

    func testOfflineMediaFirstDiagnosticsMoveToNetwork() {
        continueAfterFailure = false
        let app = launchMediaFirst()
        defer { app.terminate() }
        let tab = "tv.tab.devices"
        if !app.buttons["tv.tab.launchpad"].hasFocus {
            XCUIRemote.shared.press(.up)
        }
        assertOfflineFocus("tv.tab.launchpad", in: app)
        offlineStep(.right, tab, app)
        offlineStep(.down, "tv.device.files", app)
        offlineStep(.down, "tv.device.network", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["网络信息"].waitForExistence(timeout: 5))
        captureLaunchpad("p1-tv-network-diagnostics-closed", app)
        XCTAssertTrue(app.buttons["tv.nas.refresh"].exists)
        let diagnostics = app.buttons["tv.nas.toggleDiagnostics"]
        XCTAssertTrue(diagnostics.exists)
        if !diagnostics.hasFocus { XCUIRemote.shared.press(.down) }
        assertOfflineFocus(diagnostics, in: app)
        offlineStep(.left, "tv.nas.refresh", app)
        offlineStep(.right, "tv.nas.toggleDiagnostics", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.nas.exportDiagnostics"].waitForExistence(timeout: 5))
        captureLaunchpad("p1-tv-network-diagnostics-open", app)
        offlineStep(.menu, "tv.device.network", app)
        captureLaunchpad("p1-tv-network-diagnostics-return", app)
    }

    func testP2SharedVideoEmptyStateDetailOnLightAndDarkCanvas() {
        for appearance in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["--offline-ui", "media-empty-library", "--offline-ui-theme", "commandCenter",
                                   "--offline-ui-appearance", appearance]
            app.launch()
            defer { app.terminate() }
            let detail = app.staticTexts["已整理的作品会显示在这里。"]
            XCTAssertTrue(detail.waitForExistence(timeout: 8))
            XCTAssertTrue(detail.isHittable)
            print("P2_VIDEO_EMPTY \(appearance) detail=\(detail.frame)")
            captureLaunchpad("p2-followup-video-empty-\(appearance)", app)
        }
    }

    func testP1TVSyncSample() {
        continueAfterFailure = false
        let app = launchMediaFirst(theme: "cleanGrid", extra: ["--offline-ui-tab", "mine", "--offline-tv-no-plus"])
        defer { app.terminate() }
        let player = app.buttons["tv.settings.player"]
        XCTAssertTrue(player.waitForExistence(timeout: 8))
        if !player.hasFocus { offlineStep(.down, "tv.settings.player", app) }
        offlineStep(.right, "tv.settings.appearance", app)
        offlineStep(.right, "tv.services.manageVisibility", app)
        offlineStep(.down, "tv.settings.icloud", app)
        captureLaunchpad("p1-tv-sync-entry", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["iCloud 同步"].waitForExistence(timeout: 5))
        captureLaunchpad("p1-tv-sync-page", app)
        let scope = app.buttons["tv.sync.scope.open"]
        if scope.exists {
            assertOfflineFocus(scope, in: app)
            XCUIRemote.shared.press(.select)
            XCTAssertTrue(app.staticTexts["同步范围与本机数据"].waitForExistence(timeout: 5))
            captureLaunchpad("p1-tv-sync-scope-detail", app)
            offlineStep(.menu, "tv.sync.scope.open", app)
        }
        offlineStep(.menu, "tv.settings.icloud", app)
        captureLaunchpad("p1-tv-sync-return", app)
    }

    func testP1TVLaunchpadConnectionDetailsAndBack() {
        continueAfterFailure = false
        for (theme, appearance) in [("commandCenter", "dark"), ("cleanGrid", "light")] {
            let app = launchMediaFirst(theme: theme, appearance: appearance)
            defer { app.terminate() }
            let resume = "tv.launchpad.resume.sample-film-a"
            let storage = app.buttons["tv.open.networkLibrary"]
            let details = app.buttons["tv.launchpad.connectionDetails"]
            XCTAssertTrue(app.staticTexts["tv.nas.connectionStatus"].exists)
            XCTAssertFalse(app.descendants(matching: .any)["tv.nas.uptime"].exists)
            focusFromLaunchpadTab(resume, app)
            captureLaunchpad("p1-tv-\(appearance)-home", app)
            var moves = 0
            for _ in 0..<6 where !details.hasFocus {
                let focusedStorage = storage.hasFocus
                XCUIRemote.shared.press(.down)
                moves += 1
                if focusedStorage { assertOfflineFocus(details, in: app) }
            }
            assertOfflineFocus(details, in: app)
            let originalY = details.frame.minY
            captureLaunchpad("p1-tv-\(appearance)-connection-entry", app)
            XCUIRemote.shared.press(.select)
            let diagnostics = app.buttons["tv.nas.toggleDiagnostics"]
            XCTAssertTrue(diagnostics.waitForExistence(timeout: 5))
            let refresh = app.buttons["tv.nas.refresh"]
            XCTAssertTrue(refresh.exists)
            let title = app.staticTexts["连接详情"]
            XCTAssertTrue(title.exists)
            XCTAssertEqual(title.frame.midY, refresh.frame.midY, accuracy: 3)
            XCTAssertEqual(refresh.frame.midY, diagnostics.frame.midY, accuracy: 1)
            XCTAssertEqual(refresh.frame.height, diagnostics.frame.height, accuracy: 1)
            XCTAssertEqual(refresh.frame.width, diagnostics.frame.width, accuracy: 1)
            XCTAssertGreaterThanOrEqual(diagnostics.frame.minX - refresh.frame.maxX, 12)
            let uptime = app.descendants(matching: .any)["tv.nas.uptime"]
            XCTAssertTrue(uptime.exists)
            XCTAssertGreaterThan(uptime.frame.minY, refresh.frame.maxY)
            assertOfflineFocus(diagnostics, in: app)
            captureLaunchpad("p1-tv-\(appearance)-connection-details", app)
            XCUIRemote.shared.press(.select)
            XCTAssertTrue(app.buttons["tv.nas.exportDiagnostics"].waitForExistence(timeout: 5))
            captureLaunchpad("p1-tv-\(appearance)-connection-diagnostics", app)
            XCTAssertEqual(diagnostics.label, "收起诊断")
            assertOfflineFocus(diagnostics, in: app)
            XCUIRemote.shared.press(.select)
            XCTAssertFalse(app.buttons["tv.nas.exportDiagnostics"].exists)
            XCTAssertEqual(diagnostics.label, "加载诊断")
            assertOfflineFocus(diagnostics, in: app)
            offlineStep(.menu, "tv.launchpad.connectionDetails", app)
            XCTAssertEqual(details.frame.minY, originalY, accuracy: 1)
            print("P1_TV_CONNECTION_RETURN \(appearance) y=\(originalY)->\(details.frame.minY) fromResumeDown=\(moves)")
            captureLaunchpad("p1-tv-\(appearance)-connection-return", app)
        }
    }

    func testOfflineStorageToolbarOpensAndRestoresConnectionManagement() {
        continueAfterFailure = false
        let app = launchMediaFirst(theme: "cleanGrid", appearance: "dark")
        defer { app.terminate() }
        focusFromLaunchpadTab("tv.launchpad.resume.sample-film-a", app)
        let storage = app.buttons["tv.open.networkLibrary"]
        for _ in 0..<5 where !storage.hasFocus { XCUIRemote.shared.press(.down) }
        assertOfflineFocus(storage, in: app)
        XCUIRemote.shared.press(.select)

        let manage = app.buttons["network.connections.manage"]
        XCTAssertTrue(manage.waitForExistence(timeout: 5))
        let heading = app.staticTexts["存储与媒体"]
        XCTAssertTrue(heading.exists)
        XCTAssertEqual(manage.frame.midY, heading.frame.midY, accuracy: 3)
        XCTAssertEqual(manage.frame.height, 56, accuracy: 1)
        XCTAssertGreaterThan(manage.frame.minX, heading.frame.maxX)
        for _ in 0..<5 where !manage.hasFocus { XCUIRemote.shared.press(.up) }
        assertOfflineFocus(manage, in: app)
        captureLaunchpad("polish-tv-storage-toolbar", app)

        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["network.source.add"].waitForExistence(timeout: 5))
        captureLaunchpad("polish-tv-storage-connections", app)
        offlineStep(.menu, "network.connections.manage", app)
        offlineStep(.menu, "tv.open.networkLibrary", app)
    }

    func testOfflineMediaFirstVisibilityMovesToSettings() {
        continueAfterFailure = false
        let app = launchMediaFirst(theme: "cleanGrid", extra: ["--offline-ui-tab", "mine", "--offline-tv-no-plus"])
        defer { app.terminate() }
        let settings = app.buttons["tv.services.manageVisibility"]
        XCTAssertTrue(settings.waitForExistence(timeout: 6))
        for _ in 0..<5 where !app.buttons["tv.tab.mine"].hasFocus { XCUIRemote.shared.press(.up) }
        assertOfflineFocus("tv.tab.mine", in: app)
        offlineStep(.down, "tv.settings.player", app)
        offlineStep(.right, "tv.settings.appearance", app)
        offlineStep(.right, "tv.services.manageVisibility", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["启动台设置"].exists)
        let visibility = app.buttons["tv.visibility.sample-media"]
        XCTAssertTrue(visibility.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["tv.visibility.sample-network"].exists)
        assertOfflineFocus(visibility, in: app)
        XCTAssertEqual(visibility.value as? String, "显示")
        XCUIRemote.shared.press(.select)
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "隐藏"), object: visibility)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 5), .completed)
        offlineStep(.menu, "tv.services.manageVisibility", app)
        for _ in 0..<6 where !app.buttons["tv.tab.mine"].hasFocus { XCUIRemote.shared.press(.up) }
        assertOfflineFocus("tv.tab.mine", in: app)
        offlineStep(.left, "tv.tab.tasks", app)
        offlineStep(.left, "tv.tab.devices", app)
        offlineStep(.left, "tv.tab.launchpad", app)
        XCTAssertTrue(app.buttons["tv.launchpad.source.navidrome"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["tv.launchpad.source.jellyfin"].exists)
        XCTAssertFalse(app.buttons["tv.launchpad.resume.sample-film-a"].exists)
    }

    private func launchMediaFirst(theme: String = "commandCenter", appearance: String = "dark",
                                  extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "launchpad-root", "--offline-ui-theme", theme,
                               "--offline-ui-appearance", appearance, "--offline-connected-tv-launchpad",
                               "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 10))
        return app
    }

    private func focusFromLaunchpadTab(_ id: String, _ app: XCUIApplication) {
        if app.buttons[id].hasFocus { return }
        assertOfflineFocus("tv.tab.launchpad", in: app)
        offlineStep(.down, id, app)
    }

    private func captureLaunchpad(_ name: String, _ app: XCUIApplication) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }

    func testOfflineAudioStationRemoteLoadsSecondAlbumPageAndOpensNewItem() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus", "--offline-audio-catalog-pages"]
        app.launchEnvironment = [:]
        app.launch()
        defer { app.terminate() }
        let category = "tv.audiostation.stat.albums"
        let first = "tv.audiostation.album.合成歌手|合成专辑|0"
        let more = "tv.audiostation.loadMore"
        let added = "tv.audiostation.album.合成歌手|分页测试专辑|0"
        XCTAssertTrue(app.buttons[more].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons[added].exists)
        assertOfflineFocus(category, in: app)
        offlineStep(.down, first, app)
        offlineStep(.down, more, app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons[added].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons[more].exists, "The known final page must not expose another load")
        assertOfflineFocus(added, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.audiostation.collection.track.0"].waitForExistence(timeout: 10))
        XCUIRemote.shared.press(.menu)
        assertOfflineFocus(added, in: app)
    }

    func testOfflineDSMDiagnosticsRemoteReachesLastStageAndExports() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-dsm-diagnostics"]
        app.launchEnvironment = [:]
        app.launch()
        defer { app.terminate() }
        let toggle = "tv.nas.toggleDiagnostics"
        let export = "tv.nas.exportDiagnostics"
        XCTAssertTrue(app.buttons[toggle].waitForExistence(timeout: 10))
        assertOfflineFocus(toggle, in: app)
        XCUIRemote.shared.press(.select)
        offlineStep(.down, export, app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["tv.nas.exportDiagnosticsResult"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["tv.nas.exportDiagnosticsResult"].label, "已导出，请从已配对的 Mac 取回。")
        let stages = ["session_restore", "system_info", "utilization", "storage_catalog",
                      "storage_info", "directory_shares", "service_discovery"]
        for stage in stages {
            offlineStep(.down, "tv.nas.diagnostic." + stage, app)
            if stage == "system_info" || stage == "directory_shares" {
                let attachment = XCTAttachment(screenshot: app.screenshot())
                attachment.name = "dsm-diagnostic-" + stage
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
        for stage in stages.dropLast().reversed() {
            offlineStep(.up, "tv.nas.diagnostic." + stage, app)
        }
        offlineStep(.up, export, app)
        offlineStep(.up, toggle, app)
        XCUIRemote.shared.press(.select)
        XCTAssertFalse(app.buttons[export].exists)
    }

    func testOfflineMineGroupsSettingsAndRoutesDisconnectToConnections() {
        continueAfterFailure = false
        let app = launchMediaFirst(theme: "cleanGrid", extra: ["--offline-ui-tab", "mine", "--offline-tv-no-plus"])
        defer { app.terminate() }
        let player = app.buttons["tv.settings.player"]
        let connections = app.buttons["tv.settings.connections"]
        let plus = app.buttons["tv.settings.plus"]
        XCTAssertTrue(player.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["影音与显示"].exists)
        XCTAssertTrue(app.staticTexts["连接与同步"].exists)
        XCTAssertTrue(app.staticTexts["账户与支持"].exists)
        XCTAssertEqual(player.frame.minY, app.buttons["tv.services.manageVisibility"].frame.minY, accuracy: 1)
        XCTAssertGreaterThan(connections.frame.minY, player.frame.maxY)
        XCTAssertGreaterThan(plus.frame.minY, connections.frame.maxY)
        XCTAssertFalse(app.buttons["tv.settings.debugPlusToggle"].exists)
        XCTAssertFalse(app.buttons["tv.settings.disconnectNAS"].exists)
        captureLaunchpad("tv-mine-structured-settings", app)

        if !player.hasFocus {
            assertOfflineFocus("tv.tab.mine", in: app)
            offlineStep(.down, "tv.settings.player", app)
        }
        offlineStep(.down, "tv.settings.connections", app)
        XCUIRemote.shared.press(.select)
        let disconnect = app.buttons["tv.connections.manage-nas"]
        XCTAssertTrue(disconnect.waitForExistence(timeout: 5))
        if !disconnect.hasFocus { XCUIRemote.shared.press(.right) }
        assertOfflineFocus(disconnect, in: app)
        XCUIRemote.shared.press(.select)
        let confirm = app.buttons["tv.disconnect.confirm.connectionNAS"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        assertOfflineFocus(disconnect, in: app)
        offlineStep(.menu, "tv.settings.connections", app)
        offlineStep(.down, "tv.settings.plus", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.plus.debug_override"].waitForExistence(timeout: 5))
        offlineStep(.menu, "tv.settings.plus", app)
    }

    func testOfflineStackedMineGivesMediaFirstDownAndSingleColumn() {
        continueAfterFailure = false
        let app = launchMediaFirst(extra: ["--offline-ui-tab", "mine"])
        defer { app.terminate() }
        let player = app.buttons["tv.settings.player"]
        let appearance = app.buttons["tv.settings.appearance"]
        let launchpad = app.buttons["tv.services.manageVisibility"]
        XCTAssertTrue(player.waitForExistence(timeout: 8))
        XCTAssertEqual(player.frame.minX, appearance.frame.minX, accuracy: 1)
        XCTAssertEqual(player.frame.minX, launchpad.frame.minX, accuracy: 1)
        XCTAssertGreaterThan(appearance.frame.minY, player.frame.minY)
        XCTAssertGreaterThan(launchpad.frame.minY, appearance.frame.minY)
        if !player.hasFocus {
            assertOfflineFocus("tv.tab.mine", in: app)
            offlineStep(.down, "tv.settings.player", app)
        }
        offlineStep(.down, "tv.settings.appearance", app)
        offlineStep(.down, "tv.services.manageVisibility", app)
        captureLaunchpad("tv-mine-structured-settings-stacked", app)
    }

    func testOfflineConnectionNASNativeConfirmCancelAndFocus() {
        assertOfflineDisconnectConfirmation(kind: "connectionNAS", index: 0)
    }

    func testOfflineJellyfinNativeConfirmCancelAndFocus() {
        assertOfflineDisconnectConfirmation(kind: "jellyfin", index: 1)
    }

    func testOfflineJellyfinNativeConfirmCancelAndFocusLarge() {
        assertOfflineDisconnectConfirmation(kind: "jellyfin", index: 1, textSize: "large")
    }

    private func assertOfflineDisconnectConfirmation(kind: String, index: Int, textSize: String = "standard") {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "account-connections", "--offline-ui-confirmations",
                               "--offline-ui-theme", "glassDeck", "--offline-ui-appearance", "dark",
                               "--offline-ui-text-size", textSize]
        app.launchEnvironment = [:]
        app.launch(); defer { app.terminate() }
        let kinds = ["connectionNAS", "jellyfin"]
        XCTAssertTrue(app.buttons["offline.disconnect.open.connectionNAS"].waitForExistence(timeout: 10))
        assertOfflineFocus("offline.disconnect.open.connectionNAS", in: app)
        if index > 0 {
            for offset in 1...index { offlineStep(.down, "offline.disconnect.open." + kinds[offset], app) }
        }
        let opener = "offline.disconnect.open." + kind
        let confirm = "tv.disconnect.confirm." + kind
        let cancel = "tv.disconnect.cancel." + kind
        let feedback = app.staticTexts["offline.disconnect.feedback"]
        let result = app.staticTexts["offline.disconnect.result"]
        XCTAssertEqual(feedback.label, "旧错误（合成）")
        XCTAssertEqual(result.label, "attempts=0 · kind=none · cleared=false")
        func open() {
            assertOfflineFocus(opener, in: app)
            XCUIRemote.shared.press(.select)
            XCTAssertTrue(app.buttons[confirm].waitForExistence(timeout: 5), app.debugDescription)
            XCTAssertTrue(app.buttons[cancel].exists)
            keepOfflineAccountScreenshot("disconnect-\(kind)-\(textSize)-native-dialog", app)
        }
        func choose(_ target: String, direction: XCUIRemote.Button) {
            // tvOS wraps the identified SwiftUI Button in a focus-owning UIKit Button.
            // Resolve that native parent from its identified descendant, within this sheet.
            let native = app.sheets.buttons.containing(.button, identifier: target).firstMatch
            XCTAssertTrue(native.exists, app.debugDescription)
            if !native.hasFocus { XCUIRemote.shared.press(direction) }
            let focused = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
                (object as? XCUIElement)?.hasFocus == true
            }, object: native)
            XCTAssertEqual(XCTWaiter.wait(for: [focused], timeout: 4), .completed, app.debugDescription)
            XCUIRemote.shared.press(.select)
            XCTAssertTrue(app.buttons[confirm].waitForNonExistence(timeout: 5))
            assertOfflineFocus(opener, in: app)
        }
        open()
        choose(cancel, direction: .left)
        XCTAssertEqual(feedback.label, "旧错误（合成）")
        XCTAssertEqual(result.label, "attempts=0 · kind=none · cleared=false")
        open()
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons[confirm].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
        assertOfflineFocus(opener, in: app)
        XCTAssertEqual(feedback.label, "旧错误（合成）")
        XCTAssertEqual(result.label, "attempts=0 · kind=none · cleared=false")
        open()
        choose(confirm, direction: .right)
        XCTAssertEqual(feedback.label, "本次失败（合成）")
        XCTAssertEqual(result.label, "attempts=1 · kind=\(kind) · cleared=true")
        open()
        choose(cancel, direction: .left)
        XCTAssertEqual(feedback.label, "本次失败（合成）")
        XCTAssertEqual(result.label, "attempts=1 · kind=\(kind) · cleared=true")
        keepOfflineAccountScreenshot("disconnect-\(kind)-\(textSize)-after-confirm-and-cancel", app)
    }

    func testOfflinePlayerServicesRemainReadableAndMenuReturns() {
        assertOfflinePlayerServices(theme: "glassDeck", appearance: "dark", textSize: "standard")
    }

    func testOfflinePlayerServicesCleanGridLightLarge() {
        assertOfflinePlayerServices(theme: "cleanGrid", appearance: "light", textSize: "large")
    }

    func testOfflinePlayerServicesCommandCenterDark() {
        assertOfflinePlayerServices(theme: "commandCenter", appearance: "dark", textSize: "standard")
    }

    private func assertOfflinePlayerServices(theme: String, appearance: String, textSize: String) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "settings", "--offline-ui-theme", theme,
                               "--offline-ui-appearance", appearance, "--offline-ui-text-size", textSize]
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["offline.settings.plus"].waitForExistence(timeout: 10))
        defer { app.terminate() }
        offlineStep(.right, "offline.settings.appearance", app)
        offlineStep(.right, "offline.settings.player", app)
        XCUIRemote.shared.press(.select)
        let products = ["jellyfin", "emby", "plex", "navidrome"]
        let states = ["已保存独立授权", "尚未确认", "清单显示未运行", "清单显示已安装"]
        var previousY: CGFloat = -.infinity
        for (product, state) in zip(products, states) {
            let row = app.descendants(matching: .any)["player.integration." + product]
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            XCTAssertTrue(row.label.contains(state), row.label)
            XCTAssertGreaterThan(row.frame.minY, previousY)
            previousY = row.frame.minY
        }
        let notice = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "服务清单与登录授权分别管理")).firstMatch
        XCTAssertTrue(notice.exists)
        let initialY = notice.frame.minY
        let initial = XCTAttachment(screenshot: app.screenshot())
        initial.name = "player-services-before-remote"; initial.lifetime = .keepAlways; add(initial)
        for _ in 0..<4 {
            if notice.frame.maxY <= app.frame.maxY { break }
            XCUIRemote.shared.press(.down)
        }
        let final = XCTAttachment(screenshot: app.screenshot())
        final.name = "player-services-after-remote"; final.lifetime = .keepAlways; add(final)
        let geometry = XCTAttachment(string: "notice.initialY=\(initialY)\nnotice.final=\(notice.frame)\nviewport=\(app.frame)\n" + app.debugDescription)
        geometry.name = "player-services-geometry"; geometry.lifetime = .keepAlways; add(geometry)
        XCTAssertGreaterThanOrEqual(notice.frame.minY, app.navigationBars.firstMatch.frame.maxY)
        XCTAssertLessThanOrEqual(notice.frame.maxY, app.frame.maxY, "Remote must reveal the full explanation within the visible page")
        XCUIRemote.shared.press(.menu)
        assertOfflineFocus("offline.settings.player", in: app)
    }

    func testOfflineAppearanceCardOptionsToggleAndReturn() {
        let app = launchOfflineRetryFocus("settings", first: "offline.settings.plus")
        defer { app.terminate() }
        assertOfflineFocus("offline.settings.plus", in: app)
        offlineStep(.right, "offline.settings.appearance", app)
        XCUIRemote.shared.press(.select)
        let ids = ["compactMetrics", "showServiceStatus", "showCardSubtitle"].map { "appearance.cards." + $0 }
        XCTAssertTrue(app.descendants(matching: .any)[ids[0]].waitForExistence(timeout: 5))
        assertOfflineFocus(ids[0], in: app)
        let before = XCTAttachment(screenshot: app.screenshot()); before.name = "appearance-card-options-initial"
        before.lifetime = .keepAlways; add(before)
        var originals: [String] = []
        var changed: [String] = []
        for (index, id) in ids.enumerated() {
            if index > 0 { offlineStep(.down, id, app) }
            let option = app.descendants(matching: .any)[id]
            XCTAssertTrue(option.isHittable)
            let original = option.value as? String
            XCTAssertNotNil(original, "Native toggle must expose its current state")
            originals.append(original ?? "")
            XCUIRemote.shared.press(.select)
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
                guard let value = (object as? XCUIElement)?.value as? String else { return false }
                return value != original
            }, object: option)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 3), .completed)
            changed.append(option.value as? String ?? "")
            assertOfflineFocus(id, in: app)
        }
        let after = XCTAttachment(screenshot: app.screenshot()); after.name = "appearance-card-options-toggled"
        after.lifetime = .keepAlways; add(after)
        XCUIRemote.shared.press(.menu)
        assertOfflineFocus("offline.settings.appearance", in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.descendants(matching: .any)[ids[0]].waitForExistence(timeout: 5))
        assertOfflineFocus(ids[0], in: app)
        for (index, id) in ids.enumerated() {
            if index > 0 { offlineStep(.down, id, app) }
            let option = app.descendants(matching: .any)[id]
            XCTAssertEqual(option.value as? String, changed[index], "Preview state should survive child navigation")
            XCUIRemote.shared.press(.select)
            let restored = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
                (object as? XCUIElement)?.value as? String == originals[index]
            }, object: option)
            XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 3), .completed)
            assertOfflineFocus(id, in: app)
        }
    }

    func testOfflineAccountCardsRemoteTransitionsKeepSafeAddresses() {
        let app = launchOfflineRetryFocus("account-connections", first: "offline.accounts.nas")
        defer { app.terminate() }
        let nas = app.buttons["offline.accounts.nas"]
        let jellyfin = app.buttons["offline.accounts.jellyfin"]
        XCTAssertTrue(nas.isHittable)
        XCTAssertTrue(jellyfin.isHittable)
        assertOfflineFocus("offline.accounts.nas", in: app)
        XCTAssertTrue(app.staticTexts["已保存登录配置"].exists)
        XCTAssertTrue(app.staticTexts["https://nas.invalid:5001/dsm"].exists)
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "未连接")).count, 1)
        assertOfflineAccountAddressPrivacy(app)
        keepOfflineAccountScreenshot("nas-saved-jellyfin-empty", app)

        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["已保存登录配置"].waitForNonExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "未连接")).count, 2)
        XCTAssertTrue(app.staticTexts["https://nas.invalid:5001/dsm"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["离线预览：仅切换合成配置，未连接、授权或移除任何服务器。"].exists)
        assertOfflineFocus("offline.accounts.nas", in: app)

        offlineStep(.right, "offline.accounts.jellyfin", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["已保存授权"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["https://media.invalid:8920/jellyfin"].exists)
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "未连接")).count, 1)
        assertOfflineFocus("offline.accounts.jellyfin", in: app)
        assertOfflineAccountAddressPrivacy(app)
        keepOfflineAccountScreenshot("nas-empty-jellyfin-saved", app)

        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["已保存授权"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["https://media.invalid:8920/jellyfin"].waitForNonExistence(timeout: 3))
        offlineStep(.left, "offline.accounts.nas", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["已保存登录配置"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["https://nas.invalid:5001/dsm"].exists)
        assertOfflineFocus("offline.accounts.nas", in: app)
        assertOfflineAccountAddressPrivacy(app)
    }

    private func assertOfflineAccountAddressPrivacy(_ app: XCUIApplication) {
        let sensitive = NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@ OR label CONTAINS %@ OR label CONTAINS %@",
                                    "fixture-only", "fixture:", "?api_key=", "#fixture")
        XCTAssertEqual(app.staticTexts.matching(sensitive).count, 0)
    }

    private func keepOfflineAccountScreenshot(_ name: String, _ app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }

    func testOfflineFolderEditorRemoteSaveCancelAndReturnToBrowse() {
        let app = launchOfflineRetryFocus("folder-edit", first: "network.folderEdit.browse")
        defer { app.terminate() }
        let save = app.buttons["network.folderEdit.save"]
        let note = app.staticTexts["network.folderEdit.note"]
        XCTAssertFalse(save.isEnabled)
        XCTAssertFalse(note.exists)
        reachFolderBrowse(app)
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.textFields["network.folderEdit.path"].value as? String, "/video/合成目录")
        XCTAssertTrue(save.isEnabled)
        offlineStep(.down, "network.folderEdit.save", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(note.waitForExistence(timeout: 3))
        XCTAssertEqual(note.label, "仅完成离线路径检查，未验证服务器或保存媒体库。")
        offlineStep(.up, "network.folderEdit.browse", app)
        offlineStep(.up, "network.folderEdit.path", app)
        offlineStep(.up, "network.folderEdit.cancel", app)
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(note.label, "已取消离线草稿，原配置未改动。")
        offlineStep(.down, "network.folderEdit.path", app)
        offlineStep(.down, "network.folderEdit.browse", app)
        // Selecting the same synthetic directory does not simulate a new edit.
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.staticTexts["network.folderEdit.currentPath"].label, "/video/电影 100%")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }

    func testOfflineFolderEditorBrowseClearsInitialFailure() {
        let app = launchOfflineRetryFocus("folder-edit-error", first: "network.folderEdit.browse")
        defer { app.terminate() }
        XCTAssertTrue(app.staticTexts["network.folderEdit.error"].exists)
        XCTAssertFalse(app.staticTexts["network.folderEdit.note"].exists)
        reachFolderBrowse(app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["network.folderEdit.error"].waitForNonExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["network.folderEdit.note"].exists)
        offlineStep(.down, "network.folderEdit.save", app)
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.staticTexts["network.folderEdit.note"].label, "仅完成离线路径检查，未验证服务器或保存媒体库。")
        XCTAssertEqual(app.staticTexts["network.folderEdit.currentPath"].label, "/video/电影 100%")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }

    private func reachFolderBrowse(_ app: XCUIApplication) {
        let browse = app.buttons["network.folderEdit.browse"]
        // Observe the native initial focus; do not assign focus from the test.
        for _ in 0..<5 {
            if browse.hasFocus { break }
            XCUIRemote.shared.press(.down)
        }
        assertOfflineFocus("network.folderEdit.browse", in: app)
        XCTAssertTrue(browse.isHittable)
    }

    func testOfflineRelatedRetryFocusReturnsAndRecoversAfterRetry() {
        let app = launchOfflineRetryFocus("detail-focus-retry")
        defer { app.terminate() }
        assertOfflineFocus("tv.play", in: app)
        offlineStep(.down, "tv.detail.person.p1", app)
        offlineStep(.right, "tv.detail.person.p2", app)
        offlineStep(.down, "tv.detail.similar.r1", app)
        offlineStep(.right, "tv.detail.similar.r2", app)
        offlineStep(.down, "tv.detail.similar.retry", app)
        XCTAssertTrue(app.buttons["tv.detail.similar.retry"].isHittable)
        offlineStep(.up, "tv.detail.similar.r2", app)
        offlineStep(.down, "tv.detail.similar.retry", app)
        offlineStep(.down, "tv.detail.files", app)
        offlineStep(.up, "tv.detail.similar.retry", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.detail.similar.retry"].waitForNonExistence(timeout: 3))
        assertOfflineFocus("tv.detail.similar.r2", in: app)
        XCTAssertEqual(app.staticTexts["offline.focus.receipt"].label, "重试次数：1")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }
    func testOfflineRetryReachableWithoutCastOrRelatedCards() {
        let app = launchOfflineRetryFocus("detail-focus-retry-empty")
        defer { app.terminate() }
        assertOfflineFocus("tv.play", in: app)
        offlineStep(.down, "tv.detail.similar.retry", app)
        offlineStep(.down, "tv.detail.files", app)
        offlineStep(.up, "tv.detail.similar.retry", app)
        offlineStep(.up, "tv.play", app)
        offlineStep(.down, "tv.detail.similar.retry", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.detail.similar.retry"].waitForNonExistence(timeout: 3))
        assertOfflineFocus("tv.detail.files", in: app)
        XCTAssertEqual(app.staticTexts["offline.focus.receipt"].label, "重试次数：1")
    }
    func testOfflineRetryRemovalFallsBackToHeroWhenNoLowerContentExists() {
        let app = launchOfflineRetryFocus("detail-focus-retry-only")
        defer { app.terminate() }
        assertOfflineFocus("tv.play", in: app)
        offlineStep(.down, "tv.detail.similar.retry", app)
        offlineStep(.up, "tv.play", app)
        offlineStep(.down, "tv.detail.similar.retry", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.detail.similar.retry"].waitForNonExistence(timeout: 3))
        assertOfflineFocus("tv.play", in: app)
        XCTAssertEqual(app.staticTexts["offline.focus.receipt"].label, "重试次数：1")
    }
    func testOfflineHeroActionsRecoverWhenRetryAndOverviewDisappear() {
        let app = launchOfflineRetryFocus("detail-focus-actions")
        defer { app.terminate() }
        assertOfflineFocus("tv.play", in: app)
        offlineStep(.right, "tv.detail.overview", app)
        offlineStep(.down, "tv.detail.person.p1", app)
        offlineStep(.up, "tv.detail.overview", app)
        // The semantic action order reaches retry even when it occupies its own visual row.
        offlineStep(.right, "tv.detail.retry", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.detail.retry"].waitForNonExistence(timeout: 3))
        assertOfflineFocus("tv.play", in: app)
        XCTAssertEqual(app.staticTexts["offline.focus.receipt"].label, "重试次数：1")
        offlineStep(.right, "tv.detail.overview", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.detail.overview"].waitForNonExistence(timeout: 3))
        assertOfflineFocus("tv.play", in: app)
        offlineStep(.down, "tv.detail.person.p1", app)
        offlineStep(.up, "tv.play", app)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }
    func testOfflineNetworkFilesReturnToSelectedSegmentAndKeepEditReachable() {
        let app = launchOfflineRetryFocus("network-focus-files", first: "network.file.overview")
        defer { app.terminate() }
        assertOfflineFocus("network.file.overview", in: app)
        offlineStep(.down, "network.file.member.one", app)
        offlineStep(.down, "network.file.member.two", app)
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.staticTexts["offline.file.receipt"].label, "选择次数：1")
        offlineStep(.down, "network.detail.person.one", app)
        offlineStep(.right, "network.detail.person.two", app)
        offlineStep(.up, "network.file.member.two", app)
        offlineStep(.up, "network.file.member.one", app)
        offlineStep(.up, "network.file.overview", app)
        offlineStep(.down, "network.file.member.one", app)
        offlineStep(.down, "network.file.member.two", app)
        offlineStep(.down, "network.detail.person.one", app)
        offlineStep(.down, "network.file.information", app)
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.buttons["network.file.information"].value as? String, "已展开")
        offlineStep(.down, "network.file.edit", app)
        offlineStep(.up, "network.file.information", app)
        XCTAssertFalse(app.buttons["network.file.readOnly"].exists)
        offlineStep(.up, "network.detail.person.one", app)
        offlineStep(.up, "network.file.member.two", app)
        offlineStep(.up, "network.file.member.one", app)
        offlineStep(.up, "network.file.overview", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["network.file.overview"].waitForNonExistence(timeout: 3))
        assertOfflineFocus("network.file.member.one", in: app)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }
    func testOfflineReadOnlyNetworkDetailStartsAtFileInformation() {
        let app = launchOfflineRetryFocus("network-focus-read-only", first: "network.file.information")
        defer { app.terminate() }
        assertOfflineFocus("network.file.information", in: app)
        XCTAssertFalse(app.buttons["network.file.readOnly"].exists)
        XCTAssertFalse(app.buttons["network.file.play"].exists)
        XCUIRemote.shared.press(.select)
        offlineStep(.down, "network.file.edit", app)
        offlineStep(.up, "network.file.information", app)
        XCTAssertEqual(app.staticTexts["offline.file.receipt"].label, "选择次数：0")
    }
    func testOfflineChangingFilesAndPeoplePreservesValidAndNativeFocus() {
        let app = launchOfflineRetryFocus("network-focus-dynamic", first: "offline.change.overview")
        defer { app.terminate() }
        assertOfflineFocus("offline.change.overview", in: app)
        offlineStep(.down, "offline.change.file.1", app)
        offlineStep(.down, "offline.change.file.2", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["offline.change.file.2"].waitForNonExistence(timeout: 3))
        assertOfflineFocus("offline.change.file.1", in: app)
        offlineStep(.down, "offline.change.person.A", app)
        offlineStep(.right, "offline.change.person.B", app)
        offlineAdvanceVersion(1, app)
        assertOfflineFocus("offline.change.person.B", in: app)
        offlineStep(.right, "offline.change.person.B", app)
        offlineStep(.left, "offline.change.person.A", app)
        offlineAdvanceVersion(2, app)
        assertOfflineFocus("offline.change.person.C", in: app)
        offlineAdvanceVersion(3, app)
        assertOfflineFocus("offline.change.person.C", in: app)
        XCTAssertFalse(app.buttons["offline.change.file.1"].exists)
        offlineStep(.down, "offline.change.info", app)
        XCUIRemote.shared.press(.select)
        offlineStep(.down, "offline.change.edit", app)
        offlineAdvanceVersion(4, app)
        assertOfflineFocus("offline.change.edit", in: app)
        offlineStep(.up, "offline.change.info", app)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }
    func testOfflineLongNetworkRowsRevealOffscreenFilesAndPeople() {
        let app = launchOfflineRetryFocus("network-focus-long", first: "offline.change.overview")
        defer { app.terminate() }
        assertOfflineFocus("offline.change.overview", in: app)
        let lastFile = app.buttons["offline.change.file.12"]
        let beforeY = lastFile.frame.minY
        XCTAssertGreaterThan(beforeY, app.frame.maxY)
        XCTAssertFalse(lastFile.isHittable)
        for i in 1...12 { offlineStep(.down, "offline.change.file.\(i)", app) }
        XCTAssertTrue(lastFile.isHittable)
        XCTAssertTrue(lastFile.frame.intersects(app.frame))
        let afterY = lastFile.frame.minY
        XCTAssertGreaterThan(beforeY - afterY, app.frame.height * 0.3)
        let fileShot = XCTAttachment(screenshot: app.screenshot()); fileShot.lifetime = .keepAlways; add(fileShot)
        offlineStep(.down, "offline.change.person.1", app)
        let lastPerson = app.descendants(matching: .any)["offline.change.person.18"]
        XCTAssertFalse(lastPerson.isHittable)
        for i in 2...18 { offlineStep(.right, "offline.change.person.\(i)", app) }
        XCTAssertTrue(lastPerson.isHittable)
        XCTAssertTrue(lastPerson.frame.intersects(app.frame))
        let personShot = XCTAttachment(screenshot: app.screenshot()); personShot.lifetime = .keepAlways; add(personShot)
        for i in stride(from: 17, through: 1, by: -1) { offlineStep(.left, "offline.change.person.\(i)", app) }
        offlineStep(.up, "offline.change.file.12", app)
        for i in stride(from: 11, through: 1, by: -1) { offlineStep(.up, "offline.change.file.\(i)", app) }
        offlineStep(.up, "offline.change.overview", app)
        XCTAssertTrue(app.buttons["offline.change.overview"].isHittable)
        let metrics = XCTAttachment(string: "vertical.beforeY=\(beforeY)\nvertical.afterY=\(afterY)\nvertical.displacement=\(beforeY - afterY)\nviewport.height=\(app.frame.height)\nhorizontal.initialHittable=false\nhorizontal.finalHittable=true\nframeTiming=notMeasured")
        metrics.lifetime = .keepAlways; add(metrics)
    }
    func testOfflineEditSheetReturnsToNativeEditAfterCloseAndMenu() {
        let app = launchOfflineRetryFocus("network-focus-presentation", first: "offline.presentation.overview")
        defer { app.terminate() }
        assertOfflineFocus("offline.presentation.overview", in: app)
        offlineStep(.down, "offline.presentation.file.1", app)
        offlineStep(.down, "offline.presentation.file.2", app)
        offlineStep(.down, "offline.presentation.info", app)
        XCUIRemote.shared.press(.select)
        offlineStep(.down, "offline.presentation.edit", app)
        for (index, close) in [XCUIRemote.Button.select, .menu].enumerated() {
            XCUIRemote.shared.press(.select)
            XCTAssertTrue(app.buttons["offline.presentation.sheet.close"].waitForExistence(timeout: 4))
            assertOfflineFocus("offline.presentation.sheet.close", in: app)
            XCUIRemote.shared.press(close)
            XCTAssertTrue(app.buttons["offline.presentation.sheet.close"].waitForNonExistence(timeout: 4))
            assertOfflineFocus("offline.presentation.edit", in: app)
            XCTAssertEqual(app.staticTexts["offline.presentation.receipt"].label, "编辑返回：\(index + 1)；全屏返回：0")
        }
        offlineStep(.up, "offline.presentation.info", app)
        offlineStep(.up, "offline.presentation.file.2", app)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }
    func testOfflineFullScreenReturnsToSelectedFileAfterCloseAndMenu() {
        let app = launchOfflineRetryFocus("network-focus-presentation", first: "offline.presentation.overview")
        defer { app.terminate() }
        assertOfflineFocus("offline.presentation.overview", in: app)
        offlineStep(.down, "offline.presentation.file.1", app)
        offlineStep(.down, "offline.presentation.file.2", app)
        for (index, close) in [XCUIRemote.Button.select, .menu].enumerated() {
            XCUIRemote.shared.press(.select)
            XCTAssertTrue(app.buttons["offline.presentation.cover.close"].waitForExistence(timeout: 4))
            assertOfflineFocus("offline.presentation.cover.close", in: app)
            XCUIRemote.shared.press(close)
            XCTAssertTrue(app.buttons["offline.presentation.cover.close"].waitForNonExistence(timeout: 4))
            assertOfflineFocus("offline.presentation.file.2", in: app)
            XCTAssertEqual(app.staticTexts["offline.presentation.receipt"].label, "编辑返回：0；全屏返回：\(index + 1)")
        }
        offlineStep(.up, "offline.presentation.file.1", app)
        offlineStep(.up, "offline.presentation.overview", app)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }
    // Diagnostic wrapper reuses identical assertions; it adds no acceptance coverage.
    func testOfflineDynamicFocusDiagnosticWindow() {
        testOfflineChangingFilesAndPeoplePreservesValidAndNativeFocus()
    }
    private func offlineAdvanceVersion(_ expected: Int, _ app: XCUIApplication) {
        XCUIRemote.shared.press(.playPause)
        let label = app.staticTexts["offline.change.version"]
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "资料版本：\(expected)"), object: label)
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 4), .completed)
    }
    private func launchOfflineRetryFocus(_ scene: String, first: String = "tv.play", extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", scene, "--offline-ui-theme", "glassDeck", "--offline-ui-appearance", "dark"] + extra
        if name.contains("DiagnosticWindow") { app.launchArguments.append("--offline-focus-trace") }
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons[first].waitForExistence(timeout: 10))
        return app
    }
    private func offlineStep(_ key: XCUIRemote.Button, _ id: String, _ app: XCUIApplication) {
        XCUIRemote.shared.press(key)
        assertOfflineFocus(id, in: app)
    }
    private func assertOfflineFocus(_ id: String, in app: XCUIApplication) {
        assertOfflineFocus(app.descendants(matching: .any)[id], in: app)
    }
    private func assertOfflineFocus(_ element: XCUIElement, in app: XCUIApplication) {
        let expected = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
            (object as? XCUIElement)?.hasFocus == true
        }, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [expected], timeout: 4), .completed, "Expected focus on \(element): \(app.debugDescription)")
    }
    func testOfflineAudioStationHeaderAndCategoriesUseRemoteFocus() {
        let app = launchOfflineRetryFocus("tv-audio-station-focus", first: "tv.audiostation.more")
        defer { app.terminate() }
        XCTAssertFalse(app.buttons["tv.audiostation.refresh"].exists, "Refresh must live inside More menu")
        let firstAlbum = app.buttons["tv.audiostation.album.合成歌手|合成专辑|0"]
        XCTAssertTrue(firstAlbum.waitForExistence(timeout: 10))
        let shelf = app.buttons["tv.audiostation.playlist.shared"]
        XCTAssertTrue(shelf.waitForExistence(timeout: 6))
        XCTAssertGreaterThan(shelf.frame.minY, firstAlbum.frame.maxY, "Playlists must sit below real albums")

        assertOfflineFocus("tv.audiostation.stat.albums", in: app)
        offlineStep(.right, "tv.audiostation.stat.songs", app)
        offlineStep(.right, "tv.audiostation.stat.artists", app)
        offlineStep(.right, "tv.audiostation.stat.playlists", app)
        offlineStep(.right, "tv.audiostation.stat.folders", app)
        offlineStep(.up, "tv.audiostation.search", app)
        offlineStep(.up, "tv.audiostation.more", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["刷新媒体库"].waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.menu)
        assertOfflineFocus("tv.audiostation.more", in: app)

        offlineStep(.down, "tv.audiostation.search", app)
        offlineStep(.down, "tv.audiostation.stat.albums", app)

        // Open first real album and confirm Menu pops back to the same focused album card.
        offlineStep(.down, "tv.audiostation.album.合成歌手|合成专辑|0", app)
        XCUIRemote.shared.press(.select)
        let track0 = app.buttons["tv.audiostation.collection.track.0"]
        XCTAssertTrue(track0.waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(track0.waitForNonExistence(timeout: 5))
        assertOfflineFocus("tv.audiostation.album.合成歌手|合成专辑|0", in: app)
    }

    func testOfflineAudioStationShortPlaylistShelfIsReachableFromAll() {
        let app = launchOfflineRetryFocus("tv-audio-station-focus", first: "tv.audiostation.more")
        defer { app.terminate() }
        let playlistsAll = app.buttons["tv.audiostation.playlists.all"]
        XCTAssertTrue(playlistsAll.waitForExistence(timeout: 10))
        assertOfflineFocus("tv.audiostation.stat.albums", in: app)
        offlineStep(.right, "tv.audiostation.stat.songs", app)
        offlineStep(.right, "tv.audiostation.stat.artists", app)
        offlineStep(.right, "tv.audiostation.stat.playlists", app)
        offlineStep(.right, "tv.audiostation.stat.folders", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["文件夹"].exists || app.buttons["tv.audiostation.stat.folders"].hasFocus)
    }

    func testOfflineAudioStationSpokenResumeFromVisibleAlbum() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus", "--offline-audio-resume", "--offline-spoken-track"]
        app.launch(); defer { app.terminate() }
        let remote = XCUIRemote.shared
        let secondID = "tv.audiostation.collection.track.1"
        let player = app.buttons["tv.audio.transport.play"]
        let trackTitle = app.staticTexts["tv.audio.title"]
        let resume = app.buttons["继续播放（00:23）"]
        let restart = app.buttons["从头播放"]

        openOfflineAudioAlbum(app)
        focusOfflineAudioSecondTrack(app)
        remote.press(.select)
        XCTAssertTrue(resume.waitForExistence(timeout: 5), app.debugDescription)
        attachAudioScreenshot(app, "Audio Station resume prompt")
        remote.press(.menu)
        assertStableAudioFocus(secondID, in: app) { !resume.exists && !player.exists }

        remote.press(.select)
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        assertDialogFocus("继续播放（00:23）", in: app)
        remote.press(.select)
        XCTAssertTrue(trackTitle.wait(for: \.label, toEqual: "合成第二首", timeout: 8))
        assertAudioElapsed(in: 24...45, app: app)
        remote.press(.menu)
        assertStableAudioFocus(secondID, in: app) { !player.exists }

        remote.press(.menu)
        XCTAssertTrue(app.buttons[secondID].waitForNonExistence(timeout: 5))
        openOfflineAudioAlbum(app)
        focusOfflineAudioSecondTrack(app)
        remote.press(.select)
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        XCTAssertTrue(restart.exists)
        remote.press(.down)
        assertDialogFocus("从头播放", in: app)
        remote.press(.select)
        XCTAssertTrue(trackTitle.wait(for: \.label, toEqual: "合成第二首", timeout: 8))
        assertAudioElapsed(in: 1...10, app: app)
        remote.press(.menu)
        assertStableAudioFocus(secondID, in: app) { !player.exists }
    }

    func testOfflineAudioStationOrdinarySongStartsOverWithStoredPosition() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus", "--offline-audio-resume"]
        app.launch()
        defer { app.terminate() }
        openOfflineAudioAlbum(app)
        focusOfflineAudioSecondTrack(app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["tv.audio.title"].wait(for: \.label, toEqual: "合成第二首", timeout: 8))
        XCTAssertFalse(app.buttons["tv.audiostation.resume.continue"].exists)
        assertAudioElapsed(in: 0...10, app: app)
    }

    private func assertDialogFocus(_ label: String, in app: XCUIApplication) {
        let wait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.buttons.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex.contains(where: \.hasFocus)
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 5), .completed, app.debugDescription)
    }

    private func assertAudioElapsed(in range: ClosedRange<Int>, app: XCUIApplication) {
        let wait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let components = app.staticTexts["tv.audio.elapsed"].label.split(separator: ":").compactMap { Int($0) }
            guard components.count == 2 else { return false }
            return range.contains(60 * components[0] + components[1])
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 6), .completed, app.debugDescription)
    }

    private func assertStableAudioFocus(_ id: String, in app: XCUIApplication, afterTransition: @escaping () -> Bool) {
        var consecutiveSamples = 0
        let wait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            // Resolve the focus target after the previous screen is gone, in fresh snapshots.
            let target = app.buttons[id]
            if afterTransition(), target.exists, target.hasFocus {
                consecutiveSamples += 1
            } else {
                consecutiveSamples = 0
            }
            return consecutiveSamples >= 2
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 7), .completed, app.debugDescription)
    }

    private func openOfflineAudioAlbum(_ app: XCUIApplication) {
        _ = focusOfflineAudioAlbum(app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.audiostation.collection.track.1"].waitForExistence(timeout: 5))
    }

    private func focusOfflineAudioAlbum(_ app: XCUIApplication) -> XCUIElement {
        let album = app.buttons["tv.audiostation.album.合成歌手|合成专辑|0"]
        let other = app.buttons["tv.audiostation.album.合成歌手|合成专辑无图|0"]
        XCTAssertTrue(album.waitForExistence(timeout: 10))
        for _ in 0..<6 {
            if album.hasFocus { break }
            XCUIRemote.shared.press(other.hasFocus ? .left : .down)
        }
        assertOfflineFocus(album, in: app)
        return album
    }

    private func focusOfflineAudioSecondTrack(_ app: XCUIApplication) {
        let first = app.buttons["tv.audiostation.collection.track.0"]
        let second = app.buttons["tv.audiostation.collection.track.1"]
        if !second.hasFocus && !first.hasFocus {
            offlineStep(.right, first.identifier, app)
        }
        if first.hasFocus {
            offlineStep(.down, second.identifier, app)
        }
        assertOfflineFocus(second, in: app)
    }

    func testOfflineAudioStationAlbumGridAndPlaybackOptions() {
        let app = launchOfflineRetryFocus("tv-audio-station-focus", first: "tv.audiostation.more")
        defer { app.terminate() }
        let remote = XCUIRemote.shared
        let album = focusOfflineAudioAlbum(app)
        assertAudioStationCoverPair(app, firstAlbum: album)
        remote.press(.select)

        let playAll = app.buttons["tv.audiostation.collection.playAll"]
        let first = app.buttons["tv.audiostation.collection.track.0"]
        let second = app.buttons["tv.audiostation.collection.track.1"]
        let third = app.buttons["tv.audiostation.collection.track.2"]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        XCTAssertTrue(playAll.exists)
        XCTAssertTrue(first.label.contains("01"))
        XCTAssertTrue(first.label.contains("合成第一首"))
        XCTAssertTrue(second.label.contains("02"))
        XCTAssertTrue(second.label.contains("合成第二首"))
        XCTAssertTrue(second.label.contains("合成歌手"))
        XCTAssertTrue(second.label.contains("1:00"))
        XCTAssertGreaterThan(first.frame.minX, playAll.frame.maxX)
        XCTAssertEqual(second.frame.midX, first.frame.midX, accuracy: 12)
        XCTAssertEqual(third.frame.midX, first.frame.midX, accuracy: 12)
        XCTAssertGreaterThan(second.frame.minY, first.frame.midY)
        XCTAssertGreaterThan(third.frame.minY, second.frame.midY)
        attachAudioScreenshot(app, "Audio Station album")

        focusOfflineAudioSecondTrack(app)
        // Confirm track number remains visible even while focused (separated from active-playing indicator).
        XCTAssertTrue(second.label.contains("02"))
        remote.press(.select)

        let trackTitle = app.staticTexts["tv.audio.title"]
        XCTAssertTrue(trackTitle.wait(for: \.label, toEqual: "合成第二首", timeout: 8))
        XCTAssertTrue(app.buttons["tv.audio.dock.favorite"].exists)
        XCTAssertTrue(app.staticTexts["tv.audio.favorite_scope_badge"].exists)
        XCTAssertTrue(app.buttons["tv.audio.mode.lyrics"].exists)
        XCTAssertTrue(app.buttons["tv.audio.mode.queue"].exists)
        XCTAssertFalse(app.buttons["tv.audio.transport.repeat"].exists)
        let play = app.buttons["tv.audio.transport.play"]
        assertOfflineFocus(play, in: app)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 8))
        XCTAssertFalse(app.buttons["tv.audio.close"].exists)
        XCTAssertTrue(app.staticTexts["当前曲目暂无歌词"].waitForExistence(timeout: 5))
        let artwork = app.descendants(matching: .any)["tv.audio.artwork"].firstMatch
        XCTAssertTrue(artwork.exists)
        XCTAssertLessThan(artwork.frame.midX, app.frame.midX)
        attachAudioScreenshot(app, "Audio player")
        remote.press(.select)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "播放", timeout: 5))
        remote.press(.select)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 5))
        XCTAssertFalse(app.buttons["tv.audio.transport.fwd15"].exists)
        offlineStep(.up, "tv.audio.transport.scrubber", app)
        let elapsed = app.staticTexts["tv.audio.elapsed"]
        func seconds(_ text: String) -> Int {
            text.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
        }
        let beforeJump = seconds(elapsed.label)
        remote.press(.right)
        let jump = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            seconds(elapsed.label) >= beforeJump + 12
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [jump], timeout: 6), .completed)
        offlineStep(.down, "tv.audio.transport.play", app)
        remote.press(.select)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "播放", timeout: 5))
        offlineStep(.left, "tv.audio.transport.prev", app)
        offlineStep(.left, "tv.audio.dock.favorite", app)
        offlineStep(.left, "tv.audio.transport.options", app)
        remote.press(.select)

        let repeatMode = app.buttons["tv.audio.transport.repeat"]
        assertOfflineFocus(repeatMode, in: app)
        attachAudioScreenshot(app, "Audio player options")
        remote.press(.select)
        XCTAssertTrue(repeatMode.label.contains("全循环"), repeatMode.label)
        offlineStep(.right, "tv.audio.transport.shuffle", app)
        remote.press(.select)
        XCTAssertTrue(app.buttons["tv.audio.transport.shuffle"].label.contains("开"))
        remote.press(.select)
        XCTAssertTrue(app.buttons["tv.audio.transport.shuffle"].label.contains("关"))
        offlineStep(.down, "tv.audio.transport.restart", app)
        offlineStep(.left, "tv.audio.transport.rate", app)
        remote.press(.select)
        XCTAssertTrue(app.buttons["tv.audio.transport.rate"].label.contains("1.25"))
        offlineStep(.down, "tv.audio.sleep_timer", app)
        offlineStep(.right, "tv.audio.transport.particles", app)
        let particles = app.buttons["tv.audio.transport.particles"]
        XCTAssertTrue(particles.label.contains("背景微粒"))
        let wasOn = particles.label.contains("开")
        remote.press(.select)
        XCTAssertTrue(particles.label.contains(wasOn ? "关" : "开"), particles.label)
        remote.press(.select)
        XCTAssertTrue(particles.label.contains(wasOn ? "开" : "关"), particles.label)
        offlineStep(.left, "tv.audio.sleep_timer", app)
        remote.press(.select)
        let sleepTimer = app.staticTexts["tv.audio.sleep_timer.sheet"]
        XCTAssertTrue(sleepTimer.waitForExistence(timeout: 5))
        remote.press(.menu)
        XCTAssertTrue(sleepTimer.waitForNonExistence(timeout: 5))
        remote.press(.menu)
        XCTAssertTrue(trackTitle.wait(for: \.label, toEqual: "合成第二首", timeout: 5))
        XCTAssertFalse(repeatMode.exists)
        assertOfflineFocus(app.buttons["tv.audio.transport.options"], in: app)
        offlineStep(.right, "tv.audio.dock.favorite", app)
        offlineStep(.right, "tv.audio.transport.prev", app)
        offlineStep(.right, "tv.audio.transport.play", app)
        remote.press(.select)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 5))
        offlineStep(.right, "tv.audio.transport.next", app)
        offlineStep(.right, "tv.audio.mode.lyrics", app)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["当前曲目暂无歌词"].waitForExistence(timeout: 5))
        assertOfflineFocus("tv.audio.lyrics.heading", in: app)
        XCTAssertFalse(app.buttons["返回专辑封面"].exists)
        XCTAssertFalse(app.buttons["定位当前句"].exists)
        attachAudioScreenshot(app, "Audio player lyrics")
        remote.press(.playPause)
        remote.press(.menu)
        assertOfflineFocus(app.buttons["tv.audio.mode.lyrics"], in: app)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "播放", timeout: 5))
        offlineStep(.right, "tv.audio.mode.queue", app)
        remote.press(.select)
        let queueCurrent = app.buttons["tv.audio.queue.track.1"]
        assertOfflineFocus(queueCurrent, in: app)
        XCTAssertTrue(app.staticTexts["第 2 / 10 首"].exists)
        attachAudioScreenshot(app, "Audio player queue")
        let firstSixTitles = ["合成第一首", "合成第二首", "合成第三首", "合成第四首", "合成第五首", "合成第六首"]
        for (index, title) in firstSixTitles.enumerated() {
            let id = "tv.audio.queue.track.\(index)"
            offlineStep(index == 0 ? .up : .down, id, app)
            XCTAssertTrue(app.buttons[id].label.contains(title), "Expected \(title) at queue position \(index + 1)")
        }
        for index in (2...4).reversed() {
            offlineStep(.up, "tv.audio.queue.track.\(index)", app)
        }
        remote.press(.select)
        remote.press(.menu)
        assertStableAudioFocus("tv.audio.mode.queue", in: app) {
            !app.buttons["tv.audio.queue.track.1"].exists && trackTitle.exists && trackTitle.label == "合成第三首"
        }
        remote.press(.menu)
        assertStableAudioFocus("tv.audiostation.collection.track.1", in: app) { !app.buttons["tv.audio.transport.play"].exists }
    }

    private func assertAudioStationCoverPair(_ app: XCUIApplication, firstAlbum: XCUIElement) {
        let missing = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@",
            "tv.audiostation.album.合成歌手|合成专辑无图|")).firstMatch
        XCTAssertTrue(missing.waitForExistence(timeout: 5))
        let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let image = XCUIScreen.main.screenshot().image.cgImage,
                  firstAlbum.isHittable, missing.isHittable else { return false }
            let first = firstAlbum.frame
            let second = missing.frame
            let screen = app.frame
            guard screen.width > 0, screen.height > 0 else { return false }
            let y = min(first.minY, second.minY) + 90
            return self.hasFixtureRed(image, x: first.midX / screen.width, y: y / screen.height)
                && !self.hasFixtureRed(image, x: second.midX / screen.width, y: y / screen.height)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [check], timeout: 8), .completed)
        attachAudioScreenshot(app, "Audio Station artwork and missing-cover comparison")
    }

    func testOfflineAudioStageUsesFullBleedOnlyForHDLandscape() {
        let app = launchOfflineAudioStage("artwork")
        defer { app.terminate() }
        let remote = XCUIRemote.shared
        let play = app.buttons["tv.audio.transport.play"]
        let next = app.buttons["tv.audio.transport.next"]
        let title = app.staticTexts["tv.audio.title"]
        let artwork = app.descendants(matching: .any)["tv.audio.artwork"].firstMatch

        // Default split stage keeps left complete cover + right quiet lyrics fallback and omits any fake heart on unsupported files.
        XCTAssertTrue(title.wait(for: \.label, toEqual: "合成无图", timeout: 6))
        XCTAssertTrue(artwork.exists)
        XCTAssertLessThan(artwork.frame.midX, app.frame.midX)
        XCTAssertFalse(app.buttons["tv.audio.dock.favorite"].exists, "Unsupported file source must not show a fake heart button")
        let lyricsHeading = app.staticTexts["tv.audio.lyrics.heading"]
        XCTAssertTrue(lyricsHeading.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(lyricsHeading.frame.minX, artwork.frame.maxX)
        assertOfflineFocus(play, in: app)

        offlineStep(.right, next.identifier, app)
        remote.press(.select)
        XCTAssertTrue(title.wait(for: \.label, toEqual: "合成低清方图", timeout: 6))
        XCTAssertLessThan(artwork.frame.midX, app.frame.midX)

        assertOfflineFocus(next, in: app)
        remote.press(.select)
        XCTAssertTrue(title.wait(for: \.label, toEqual: "合成高清方图", timeout: 6))
        XCTAssertLessThan(artwork.frame.midX, app.frame.midX)

        assertOfflineFocus(next, in: app)
        remote.press(.select)
        XCTAssertTrue(title.wait(for: \.label, toEqual: "合成高清横图", timeout: 6))
        XCTAssertLessThan(artwork.frame.midX, app.frame.midX)
    }

    func testOfflineAudioStageLyricsAndScrubberPreserveTransport() {
        let app = launchOfflineAudioStage("lyrics")
        defer { app.terminate() }
        let remote = XCUIRemote.shared
        let play = app.buttons["tv.audio.transport.play"]
        let elapsed = app.staticTexts["tv.audio.elapsed"]
        let title = app.staticTexts["tv.audio.title"]
        XCTAssertTrue(title.label.hasPrefix("合成长标题"))
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 8))
        assertOfflineFocus(play, in: app)

        offlineStep(.up, "tv.audio.transport.scrubber", app)
        let width = app.descendants(matching: .any)["tv.audio.transport.scrubber"].frame.width
        XCTAssertTrue((1440...1600).contains(width), "Scrubber width: \(width)")
        remote.press(.right)
        assertAudioClock(elapsed, atLeast: 16)
        offlineStep(.down, play.identifier, app)
        remote.press(.select)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "播放", timeout: 5))
        let pausedAt = audioClockSeconds(elapsed)
        let cueTimes = [0, 6, 12, 20, 29, 36]
        let current = cueTimes.lastIndex(where: { $0 <= pausedAt }) ?? 0
        XCTAssertLessThan(current, cueTimes.count - 1)
        let lyricsID = "tv.audio.mode.lyrics"
        offlineStep(.right, "tv.audio.transport.next", app)
        offlineStep(.right, lyricsID, app)
        remote.press(.select)
        let currentRow = app.buttons["tv.audio.lyric.\(current)"]
        assertOfflineFocus(currentRow, in: app)
        XCTAssertEqual(currentRow.frame.midY, app.frame.midY, accuracy: 170)
        XCTAssertFalse(app.buttons["返回专辑封面"].exists)
        XCTAssertFalse(app.buttons["定位当前句"].exists)
        let nextRowID = "tv.audio.lyric.\(current + 1)"
        offlineStep(.down, nextRowID, app)
        remote.press(.menu)
        assertOfflineFocus(lyricsID, in: app)
        XCTAssertEqual(audioClockSeconds(elapsed), pausedAt)
        XCTAssertEqual(play.label, "播放")

        remote.press(.select)
        assertOfflineFocus(currentRow, in: app)
        offlineStep(.down, nextRowID, app)
        remote.press(.select)
        remote.press(.menu)
        assertOfflineFocus(lyricsID, in: app)
        XCTAssertLessThanOrEqual(abs(audioClockSeconds(elapsed) - cueTimes[current + 1]), 1)
        XCTAssertEqual(play.label, "播放")
        let seekedWhilePaused = audioClockSeconds(elapsed)
        Thread.sleep(forTimeInterval: 0.7)
        XCTAssertEqual(audioClockSeconds(elapsed), seekedWhilePaused)

        offlineStep(.up, "tv.audio.transport.scrubber", app)
        offlineStep(.down, play.identifier, app)
        remote.press(.select)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 5))
        offlineStep(.right, "tv.audio.transport.next", app)
        offlineStep(.right, lyricsID, app)
        remote.press(.select)
        // A known cue near the start leaves enough time to verify advancing playback after Select.
        let visibleSecond = app.buttons["tv.audio.lyric.1"]
        for _ in 0..<5 where !visibleSecond.hasFocus { remote.press(.up) }
        assertOfflineFocus(visibleSecond, in: app)
        remote.press(.select)
        remote.press(.menu)
        assertOfflineFocus(lyricsID, in: app)
        XCTAssertEqual(play.label, "暂停")
        XCTAssertLessThan(audioClockSeconds(elapsed), seekedWhilePaused)
        assertAudioClock(elapsed, atLeast: audioClockSeconds(elapsed) + 1)
        XCTAssertTrue(title.label.hasPrefix("合成长标题"))
        attachAudioScreenshot(app, "Audio seek and centered transport")
        remote.press(.menu)
        assertOfflineFocus("tv.fixture.audio-stage.open", in: app)
    }

    func testOfflineAudioStageCentersTwoBottomGroupsAndKeepsPlayCenteredOnFirstMiddleLast() {
        let app = launchOfflineAudioStage("nocturne")
        defer { app.terminate() }
        let remote = XCUIRemote.shared
        let play = app.buttons["tv.audio.transport.play"]
        let next = app.buttons["tv.audio.transport.next"]
        let prev = app.buttons["tv.audio.transport.prev"]
        let lyrics = app.buttons["tv.audio.mode.lyrics"]
        let queue = app.buttons["tv.audio.mode.queue"]
        let options = app.buttons["tv.audio.transport.options"]
        let title = app.staticTexts["tv.audio.title"]

        // First track: no prev button, Play centered, 3-zone row (Left options, Center transport, Right lyrics/queue),
        // and Left from Play jumps directly to 更多 without landing in an empty slot.
        XCTAssertTrue(title.wait(for: \.label, toEqual: "以父之名", timeout: 6))
        XCTAssertFalse(prev.exists)
        XCTAssertTrue(next.exists)
        XCTAssertFalse(app.buttons["tv.audio.dock.favorite"].exists)
        let canvasMidX = app.frame.midX
        let firstPlayMidX = play.frame.midX
        XCTAssertEqual(firstPlayMidX, canvasMidX, accuracy: 4)
        XCTAssertLessThan(options.frame.maxX, play.frame.minX)
        XCTAssertLessThan(next.frame.maxX, lyrics.frame.minX)
        XCTAssertLessThan(lyrics.frame.maxX, queue.frame.minX)
        XCTAssertEqual(options.frame.midY, play.frame.midY, accuracy: 3)
        XCTAssertEqual(next.frame.midY, play.frame.midY, accuracy: 3)
        XCTAssertEqual(lyrics.frame.midY, play.frame.midY, accuracy: 3)
        XCTAssertEqual(queue.frame.midY, play.frame.midY, accuracy: 3)
        offlineStep(.left, options.identifier, app)
        offlineStep(.right, play.identifier, app)
        attachAudioScreenshot(app, "Nocturne track 1 first")

        // Middle track (夜曲): both prev and next visible, Play stays centered, all 5 buttons share same midY.
        offlineStep(.right, next.identifier, app)
        remote.press(.select)
        XCTAssertTrue(title.wait(for: \.label, toEqual: "夜曲", timeout: 6))
        XCTAssertTrue(prev.exists)
        XCTAssertTrue(next.exists)
        assertOfflineFocus(next.identifier, in: app)
        XCTAssertEqual(play.frame.midX, firstPlayMidX, accuracy: 2)
        XCTAssertEqual((prev.frame.midX + next.frame.midX) / 2, play.frame.midX, accuracy: 2)
        XCTAssertEqual(prev.frame.midY, play.frame.midY, accuracy: 3)
        attachAudioScreenshot(app, "Nocturne track 2 middle")

        // Last track: Next is already focused so Select advances to 七里香; Next disappears and focus
        // rescues onto Play without leaving a dead/empty slot, and Right from Play jumps directly to 歌词.
        remote.press(.select)
        XCTAssertTrue(title.wait(for: \.label, toEqual: "七里香", timeout: 6))
        XCTAssertTrue(prev.exists)
        XCTAssertFalse(next.exists)
        assertOfflineFocus(play.identifier, in: app)
        XCTAssertEqual(play.frame.midX, firstPlayMidX, accuracy: 2)
        offlineStep(.left, prev.identifier, app)
        offlineStep(.right, play.identifier, app)
        offlineStep(.right, lyrics.identifier, app)
        attachAudioScreenshot(app, "Nocturne track 3 last")
    }

    func testOfflineAudioSongActionsInOptionsPanel() {
        continueAfterFailure = false
        let app = launchOfflineRetryFocus("tv-audio-station-focus", first: "tv.audiostation.more")
        defer { app.terminate() }
        let remote = XCUIRemote.shared
        let album = focusOfflineAudioAlbum(app)
        assertAudioStationCoverPair(app, firstAlbum: album)
        remote.press(.select)

        let second = app.buttons["tv.audiostation.collection.track.1"]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        focusOfflineAudioSecondTrack(app)
        remote.press(.select)

        let trackTitle = app.staticTexts["tv.audio.title"]
        XCTAssertTrue(trackTitle.wait(for: \.label, toEqual: "合成第二首", timeout: 8))

        offlineStep(.left, "tv.audio.transport.prev", app)
        offlineStep(.left, "tv.audio.dock.favorite", app)
        offlineStep(.left, "tv.audio.transport.options", app)
        remote.press(.select)

        let repeatMode = app.buttons["tv.audio.transport.repeat"]
        XCTAssertTrue(repeatMode.waitForExistence(timeout: 6))
        offlineStep(.down, "tv.audio.transport.rate", app)
        offlineStep(.down, "tv.audio.sleep_timer", app)
        offlineStep(.down, "tv.audio.transport.stop", app)
        offlineStep(.down, "tv.audio.transport.favorite", app)

        let favButton = app.buttons["tv.audio.transport.favorite"]
        XCTAssertTrue(app.staticTexts["tv.audio.favorite_disclosure"].exists)
        remote.press(.select)
        XCTAssertTrue(favButton.label.contains("取消喜欢"), favButton.label)

        offlineStep(.right, "tv.audio.transport.addPlaylist", app)
        attachAudioScreenshot(app, "TV player options song actions")
        remote.press(.select)

        let targetPlaylist = app.buttons["tv.audio.playlist.target.local"]
        XCTAssertTrue(targetPlaylist.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["tv.audio.playlist.target.readonly-list"].exists)
        XCTAssertFalse(app.buttons["tv.audio.playlist.target.shared"].exists)

        for _ in 0..<6 where !targetPlaylist.hasFocus {
            remote.press(.down)
        }
        assertOfflineFocus(targetPlaylist, in: app)

        remote.press(.select)
        let status = app.staticTexts["tv.audio.playlist.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 6))
        XCTAssertTrue(status.label.contains("共 2 首"), status.label)
        attachAudioScreenshot(app, "TV playlist picker overlay")

        remote.press(.select)
        let dupExpectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            status.exists && status.label.contains("已包含此曲目")
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [dupExpectation], timeout: 6), .completed)

        remote.press(.menu)
        XCTAssertTrue(app.staticTexts["tv.audio.playlist.sheet"].waitForNonExistence(timeout: 5))
        assertOfflineFocus(app.buttons["tv.audio.transport.addPlaylist"], in: app)
        remote.press(.menu)
        XCTAssertTrue(trackTitle.wait(for: \.label, toEqual: "合成第二首", timeout: 6))
    }

    private func launchOfflineAudioStage(_ fixture: String) -> XCUIApplication {
        let app = launchOfflineRetryFocus("tv-audio-station-focus", first: "tv.fixture.audio-stage.open",
            extra: ["--offline-audio-stage-\(fixture)"])
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.audio.transport.play"].waitForExistence(timeout: 8))
        return app
    }

    private func assertAudioClock(_ elapsed: XCUIElement, atLeast minimum: Int) {
        let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.audioClockSeconds(elapsed) >= minimum
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [check], timeout: 6), .completed)
    }

    private func audioClockSeconds(_ elapsed: XCUIElement) -> Int {
        elapsed.label.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
    }

    private func assertAudioStagePixels(_ app: XCUIApplication, label: String, matches: @escaping (CGImage) -> Bool) {
        let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard app.state == .runningForeground, let image = XCUIScreen.main.screenshot().image.cgImage else {
                return false
            }
            return matches(image)
        }, object: nil)
        let result = XCTWaiter.wait(for: [check], timeout: 8)
        attachAudioScreenshot(app, label)
        XCTAssertEqual(result, .completed, label)
    }

    private func hasFixtureRed(_ image: CGImage, x: CGFloat, y: CGFloat) -> Bool {
        hasFixtureChannel(image, x: x, y: y, channel: 0)
    }

    private func hasFixtureChannel(_ image: CGImage, x: CGFloat, y: CGFloat, channel: Int) -> Bool {
        guard let color = fixturePixel(image, x: x, y: y) else { return false }
        return (0..<3).filter { $0 != channel }.allSatisfy { color[channel] > color[$0] + 70 }
    }

    private func fixturePixel(_ image: CGImage, x: CGFloat, y: CGFloat) -> [Int]? {
        guard let pixel = image.cropping(to: CGRect(x: CGFloat(image.width) * x,
            y: CGFloat(image.height) * y, width: 1, height: 1)) else { return nil }
        var color = [UInt8](repeating: 0, count: 4)
        color.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
               space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?
                .draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return color.map(Int.init)
    }

    func testOfflineWebDAVDirectoryDiagnosticOpensLibraryWithoutReadingDirectory() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "wall-webdav-artwork", "--offline-artwork-diagnostic"]
        app.launch(); defer { app.terminate() }
        let library = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@", "network.debug.artwork.library", "合成电影库")).firstMatch
        assertOfflineFocus(library, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.textFields["network.debug.artwork.query"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["network.debug.artwork.listing"].exists)
        XCUIRemote.shared.press(.menu)
        assertOfflineFocus(library, in: app)
    }

    func testOfflineNavidromeAlbumGridKeepsQueueOrder() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus", "--offline-navidrome-album"]
        app.launch(); defer { app.terminate() }
        let playAll = app.buttons["tv.navidrome.album.playAll"]
        let first = app.buttons["tv.navidrome.track.0"]
        let second = app.buttons["tv.navidrome.track.1"]
        let third = app.buttons["tv.navidrome.track.2"]
        XCTAssertTrue(third.waitForExistence(timeout: 5))
        XCTAssertTrue(playAll.exists)
        XCTAssertGreaterThan(first.frame.minX, playAll.frame.maxX)
        XCTAssertEqual(second.frame.midX, first.frame.midX, accuracy: 12)
        XCTAssertEqual(third.frame.midX, first.frame.midX, accuracy: 12)
        XCTAssertGreaterThan(second.frame.minY, first.frame.midY)
        XCTAssertGreaterThan(third.frame.minY, second.frame.midY)
        XCTAssertTrue(second.label.contains("03:08"))
        if !first.hasFocus && !second.hasFocus {
            offlineStep(.right, first.identifier, app)
        }
        offlineStep(.down, second.identifier, app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["tv.navidrome.offline.selection"].wait(
            for: \.label, toEqual: "合成曲目 2 · 5 首", timeout: 5))
        // Move focus away from the active row to verify playing indicator ("在播") stays on track 2 separately from focus border.
        offlineStep(.down, third.identifier, app)
        XCTAssertTrue(second.label.contains("在播"))
        XCTAssertFalse(third.label.contains("在播"))
        attachAudioScreenshot(app, "Navidrome album")
    }

    func testOfflineNavidromeLongAlbumScrollingAndLongTitleKeepDurationVisible() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus", "--offline-navidrome-album", "--offline-long-album"]
        app.launch(); defer { app.terminate() }
        let playAll = app.buttons["tv.navidrome.album.playAll"]
        let first = app.buttons["tv.navidrome.track.0"]
        let twelfth = app.buttons["tv.navidrome.track.11"]
        let fourteenth = app.buttons["tv.navidrome.track.13"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(first.frame.minX, playAll.frame.maxX)

        if !first.hasFocus {
            offlineStep(.right, first.identifier, app)
        }
        for index in 1...13 {
            offlineStep(.down, "tv.navidrome.track.\(index)", app)
        }
        XCTAssertTrue(twelfth.label.contains("12"))
        XCTAssertTrue(twelfth.label.contains("03:08"))
        XCTAssertTrue(fourteenth.label.contains("14"))
        XCTAssertLessThanOrEqual(twelfth.frame.maxX, app.frame.maxX)
        // Left pane stays pinned while right track list scrolled.
        XCTAssertTrue(playAll.exists)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["tv.navidrome.offline.selection"].wait(
            for: \.label, toEqual: "合成曲目 14 · 14 首", timeout: 5))
        attachAudioScreenshot(app, "Navidrome long album scrolled")
    }

    func testOfflineMediaServicesRemoteReachesNavidromeAndSeparatesAuthorization() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tv-audio-station-focus", "--offline-navidrome-services"]
        app.launch(); defer { app.terminate() }
        let remote = XCUIRemote.shared
        let storageManage = app.buttons["network.connections.manage"]
        let servicesManage = app.buttons["network.services.manage"]
        XCTAssertTrue(storageManage.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["network.browse.music.saved-subsonic-0"].exists)
        XCTAssertEqual(app.buttons.matching(identifier: "network.library.source").count, 1)
        XCTAssertTrue(app.buttons["network.library.source"].label.filter(\.isNumber).contains("2304"))
        if !storageManage.hasFocus { offlineStep(.up, "network.connections.manage", app) }
        remote.press(.select)
        XCTAssertTrue(servicesManage.waitForExistence(timeout: 5))
        assertOfflineFocus("network.connection.reuse", in: app)
        offlineStep(.down, "network.source.add", app)
        offlineStep(.down, "network.connection.editFolder", app)
        offlineStep(.down, "network.services.manage", app)
        remote.press(.select)
        assertOfflineFocus("network.service.product.jellyfin", in: app)
        offlineStep(.right, "network.service.product.navidrome", app)
        remote.press(.select)

        let saved = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "已保存的连接")).firstMatch
        let discovered = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "发现的合成音乐服务")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        assertOfflineFocus(saved, in: app)
        remote.press(.select)
        let open = app.buttons["network.service.open"]
        XCTAssertTrue(open.wait(for: \.label, toEqual: "使用已有登录进入媒体库", timeout: 5))
        assertOfflineFocus(open, in: app)
        remote.press(.select)
        let album = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "已验证的合成专辑")).firstMatch
        XCTAssertTrue(album.waitForExistence(timeout: 8))

        remote.press(.menu)
        XCTAssertTrue(album.waitForNonExistence(timeout: 5))
        remote.press(.menu)
        assertOfflineFocus(saved, in: app)
        remote.press(.down)
        assertOfflineFocus(discovered, in: app)
        remote.press(.select)
        XCTAssertTrue(open.wait(for: \.label, toEqual: "连接此媒体库", timeout: 5))
        assertOfflineFocus(open, in: app)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["tv.navidrome.login-status"].wait(for: \.label, toEqual: "未登录此音乐服务", timeout: 5))
        XCTAssertEqual(app.textFields["tv.navidrome.endpoint"].value as? String, "http://127.0.0.1:1/discovered")
        let username = app.textFields["tv.navidrome.username"]
        XCTAssertTrue([nil, "", username.placeholderValue].contains(username.value as? String))
        XCTAssertFalse(app.buttons["tv.navidrome.signin"].isEnabled)
    }

    private func attachAudioScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testOfflineDeletedConnectionDisappearsFromAddFolder() {
        let app = launchOfflineRetryFocus("connection-removal", first: "offline.connectionRemoval.add")
        defer { app.terminate() }
        assertOfflineFocus("offline.connectionRemoval.add", in: app)
        XCUIRemote.shared.press(.select)
        let addWebDAV = app.buttons["network.protocol.webdav"]
        let cancel = app.buttons["network.source.cancel"]
        XCTAssertTrue(addWebDAV.waitForExistence(timeout: 5))
        XCTAssertTrue(cancel.exists)
        XCTAssertLessThanOrEqual(cancel.frame.height, 70)
        let title = app.staticTexts.matching(identifier: "添加媒体文件夹").firstMatch
        XCTAssertTrue(title.exists)
        XCTAssertLessThan(abs(cancel.frame.midY - title.frame.midY), 24)
        let savedWebDAV = app.buttons.matching(identifier: "network.source.savedConnection")
            .matching(NSPredicate(format: "label CONTAINS %@", "我的 WebDAV")).firstMatch
        assertOfflineFocus(savedWebDAV, in: app)
        offlineStep(.up, "network.source.cancel", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        assertOfflineFocus("offline.connectionRemoval.add", in: app)
        offlineStep(.down, "offline.connectionRemoval.manage", app)
        XCUIRemote.shared.press(.select)
        let saved = app.buttons.matching(identifier: "network.connection.reuse")
        let removed = saved.matching(NSPredicate(format: "label CONTAINS %@", "我的 WebDAV")).firstMatch
        XCTAssertTrue(removed.waitForExistence(timeout: 5))
        assertOfflineFocus(removed, in: app)
        XCUIRemote.shared.press(.select)
        assertOfflineFocus("network.connection.edit", in: app)
        offlineStep(.down, "network.connection.addFolder", app)
        offlineStep(.down, "network.connection.delete", app)
        XCUIRemote.shared.press(.select)
        let confirmID = "network.connection.delete.confirm"
        XCTAssertTrue(app.buttons[confirmID].waitForExistence(timeout: 5))
        let confirm = app.buttons.containing(.button, identifier: confirmID).firstMatch
        if !confirm.hasFocus { XCUIRemote.shared.press(.right) }
        assertOfflineFocus(confirm, in: app)
        XCUIRemote.shared.press(.select)
        let retained = saved.matching(NSPredicate(format: "label CONTAINS %@", "另一连接")).firstMatch
        XCTAssertTrue(retained.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(removed.exists)
        XCUIRemote.shared.press(.menu)
        assertOfflineFocus("offline.connectionRemoval.manage", in: app)
        offlineStep(.up, "offline.connectionRemoval.add", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(addWebDAV.waitForExistence(timeout: 5))
        let available = app.buttons.matching(identifier: "network.source.savedConnection")
        XCTAssertFalse(available.matching(NSPredicate(format: "label CONTAINS %@", "我的 WebDAV")).firstMatch.exists)
        XCTAssertTrue(available.matching(NSPredicate(format: "label CONTAINS %@", "另一连接")).firstMatch.exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Add Folder after deleting WebDAV"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
    }

    func testOfflineDeletingLinkedConnectionConfirmsScopeAndKeepsOtherLibrary() {
        let app = launchOfflineRetryFocus("connection-removal-linked", first: "offline.connectionRemoval.add")
        defer { app.terminate() }
        assertOfflineFocus("offline.connectionRemoval.add", in: app)
        offlineStep(.down, "offline.connectionRemoval.manage", app)
        XCUIRemote.shared.press(.select)
        let saved = app.buttons.matching(identifier: "network.connection.reuse")
        let target = saved.matching(NSPredicate(format: "label CONTAINS %@", "我的 WebDAV")).firstMatch
        assertOfflineFocus(target, in: app)
        XCUIRemote.shared.press(.select)
        assertOfflineFocus("network.connection.edit", in: app)

        let folders = app.buttons.matching(identifier: "network.connection.editFolder")
        let movies = folders.matching(NSPredicate(format: "label CONTAINS %@", "电影样本")).firstMatch
        let series = folders.matching(NSPredicate(format: "label CONTAINS %@", "剧集样本")).firstMatch
        XCUIRemote.shared.press(.down)
        assertOfflineFocus(movies, in: app)
        XCUIRemote.shared.press(.down)
        assertOfflineFocus(series, in: app)
        offlineStep(.down, "network.connection.addFolder", app)
        offlineStep(.down, "network.connection.delete", app)

        let confirmID = "network.connection.delete.confirm"
        let confirm = app.buttons.containing(.button, identifier: confirmID).firstMatch
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons[confirmID].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "2 个媒体库")).firstMatch.exists)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons[confirmID].waitForNonExistence(timeout: 5))
        assertOfflineFocus("network.connection.delete", in: app)
        XCTAssertTrue(movies.exists)
        XCTAssertTrue(series.exists)

        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons[confirmID].waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.right)
        assertOfflineFocus(confirm, in: app)
        XCUIRemote.shared.press(.select)
        let other = saved.matching(NSPredicate(format: "label CONTAINS %@", "另一连接")).firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(folders.matching(NSPredicate(format: "label CONTAINS %@", "保留样本")).firstMatch.exists)
        XCTAssertFalse(target.exists)
        XCTAssertFalse(movies.exists)
        XCTAssertFalse(series.exists)
    }

    func testOfflineWebDAVNewPasswordVisibilityWithRemote() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "connection"]
        app.launch()
        defer { app.terminate() }
        assertWebDAVPasswordRoute(app, prefix: "offline.connection")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.staticTexts["offline.connection.cancelled"].waitForExistence(timeout: 4))
    }

    func testOfflineWebDAVChangeSavedPasswordVisibilityWithRemote() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "connection-edit"]
        app.launch()
        defer { app.terminate() }
        beginOfflineWebDAVPasswordChange(app, prefix: "offline.connection")
        assertWebDAVPasswordRoute(app, prefix: "offline.connection")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.staticTexts["offline.connection.cancelled"].waitForExistence(timeout: 4))
    }

    func testOfflineWebDAVRecoveryPasswordVisibilityWithRemote() {
        let app = launchOfflineRetryFocus("wall-webdav-recovery", first: "offline.webdav.affected")
        defer { app.terminate() }
        XCUIRemote.shared.press(.select)
        assertOfflineFocus("network.file.open", in: app)
        offlineStep(.up, "network.category.movies", app)
        offlineStep(.up, "network.library.updateCredentials", app)
        XCUIRemote.shared.press(.select)
        beginOfflineWebDAVPasswordChange(app, prefix: "network.connectionEdit")
        assertWebDAVPasswordRoute(app, prefix: "network.connectionEdit")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons["network.connectionEdit.changePassword"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["network.library.updateCredentials"].exists)
    }

    func testOfflineWebDAVArtworkRendersOnWallAndInDetails() {
        let app = launchOfflineRetryFocus("wall-webdav-artwork", first: "offline.artwork.movies",
            extra: ["-appearance.livePosterPreview", "NO"])
        defer { app.terminate() }
        let remote = XCUIRemote.shared
        assertOfflineFocus("offline.artwork.movies", in: app)
        remote.press(.select)
        assertOfflineFocus("network.file.open", in: app)
        assertFixtureArtworkPixels(app, name: "电影海报") { r, g, b in r > 160 && g < 110 && b < 110 }
        remote.press(.select)
        assertFixtureArtworkPixels(app, name: "电影横幅") { r, g, b in b > 105 && b > r + 45 && b > g + 38 }
        remote.press(.menu)
        assertOfflineFocus("network.file.open", in: app)
        remote.press(.menu)
        assertOfflineFocus("offline.artwork.movies", in: app)
        offlineStep(.down, "offline.artwork.series", app)
        remote.press(.select)
        assertOfflineFocus("network.series.open", in: app)
        assertFixtureArtworkPixels(app, name: "剧集海报") { r, g, b in r > 105 && g < 100 && b > 125 }
        remote.press(.select)
        assertFixtureArtworkPixels(app, name: "剧集横幅") { r, g, b in g > 95 && g > r + 50 && g > b + 35 }
    }

    private func assertFixtureArtworkPixels(_ app: XCUIApplication, name: String, pixel: @escaping (Int, Int, Int) -> Bool) {
        var evidence: XCUIScreenshot?
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard app.state == .runningForeground else { return false }
            let screenshot = XCUIScreen.main.screenshot()
            guard let image = screenshot.image.cgImage else { return false }
            let width = 80, height = 45
            var bytes = [UInt8](repeating: 0, count: width * height * 4)
            let found = bytes.withUnsafeMutableBytes { buffer in
                guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                let colors = buffer.bindMemory(to: UInt8.self)
                return stride(from: 0, to: colors.count, by: 4).filter {
                    pixel(Int(colors[$0]), Int(colors[$0 + 1]), Int(colors[$0 + 2]))
                }.count > 45
            }
            if found { evidence = screenshot }
            return found
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 8), .completed, name)
        if let evidence {
            let attachment = XCTAttachment(screenshot: evidence)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    private func beginOfflineWebDAVPasswordChange(_ app: XCUIApplication, prefix: String) {
        let change = app.buttons[prefix + ".changePassword"]
        XCTAssertTrue(change.waitForExistence(timeout: 5))
        for _ in 0..<7 where !change.hasFocus { XCUIRemote.shared.press(.down) }
        XCTAssertTrue(change.hasFocus, "Change Password must be reachable")
        if change.hasFocus { XCUIRemote.shared.press(.select) }
    }

    private func assertWebDAVPasswordRoute(_ app: XCUIApplication, prefix: String) {
        let remote = XCUIRemote.shared
        let password = app.secureTextFields[prefix + ".password"]
        let eye = app.buttons[prefix + ".togglePassword"]
        XCTAssertTrue(password.waitForExistence(timeout: 5))
        for _ in 0..<7 where !password.hasFocus { remote.press(.down) }
        XCTAssertTrue(password.hasFocus, "Password field must be reachable. Focus: \(webDAVFocusedID(app, prefix: prefix))")
        let hiddenValue = password.value as? String
        XCTAssertEqual(eye.label, "显示密码")
        remote.press(.right)
        XCTAssertTrue(eye.hasFocus, "Right should focus the password visibility button")
        guard eye.hasFocus else { return }
        remote.press(.select)
        XCTAssertTrue(app.textFields[prefix + ".password"].waitForExistence(timeout: 4))
        XCTAssertTrue(eye.hasFocus)
        XCTAssertEqual(eye.label, "隐藏密码")
        remote.press(.select)
        XCTAssertTrue(password.waitForExistence(timeout: 4))
        XCTAssertTrue(eye.hasFocus)
        XCTAssertEqual(eye.label, "显示密码")
        XCTAssertTrue(password.value as? String == hiddenValue, "Visibility must preserve the entry")
        remote.press(.left)
        XCTAssertTrue(password.hasFocus)
        remote.press(.down)
        XCTAssertTrue(app.textFields[prefix + ".path"].hasFocus, "Down should focus path. Focus: \(webDAVFocusedID(app, prefix: prefix))")
    }

    private func webDAVFocusedID(_ app: XCUIApplication, prefix: String) -> String {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            .allElementsBoundByIndex.filter(\.hasFocus).map(\.identifier).joined(separator: ",")
    }

    func testOfflineWebDAV401OpensOnlyTheAffectedLibraryConnection() {
        let app = launchOfflineRetryFocus("wall-webdav-recovery", first: "offline.webdav.affected")
        defer { app.terminate() }
        assertOfflineFocus("offline.webdav.affected", in: app)
        XCUIRemote.shared.press(.select)
        let poster = app.buttons["network.file.open"]
        XCTAssertTrue(poster.waitForExistence(timeout: 5))
        assertOfflineFocus("network.file.open", in: app)
        let notice = app.descendants(matching: .any)["network.library.error"]
        XCTAssertTrue(notice.waitForExistence(timeout: 3))
        let initialWall = XCTAttachment(screenshot: app.screenshot())
        initialWall.name = "webdav-401-with-initial-poster-focus"
        initialWall.lifetime = .keepAlways
        add(initialWall)
        let noticeFrame = notice.frame
        XCTAssertFalse(noticeFrame.isEmpty)
        XCTAssertTrue(app.frame.contains(noticeFrame), "Notice \(noticeFrame) should be within \(app.frame)")
        XCTAssertTrue(app.buttons["network.library.updateCredentials"].isHittable)
        XCTAssertTrue(notice.label.contains("HTTP 401"))
        XCTAssertTrue(notice.label.contains("上次的整理结果已保留"))
        offlineStep(.up, "network.category.movies", app)
        offlineStep(.up, "network.library.updateCredentials", app)
        XCUIRemote.shared.press(.select)
        let name = app.textFields["network.connectionEdit.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "待验证连接")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        XCTAssertTrue(poster.exists)
        XCTAssertTrue(notice.exists)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons["offline.webdav.other"].waitForExistence(timeout: 5))
        offlineStep(.down, "offline.webdav.other", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(poster.waitForExistence(timeout: 5))
        XCTAssertTrue(notice.label.contains("HTTP 403"))
        XCTAssertFalse(app.buttons["network.library.updateCredentials"].exists)

        XCUIRemote.shared.press(.menu)
        assertOfflineFocus("offline.webdav.other", in: app)
        offlineStep(.down, "offline.webdav.healthy", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(poster.waitForExistence(timeout: 5))
        XCTAssertFalse(notice.exists)
        XCTAssertFalse(app.buttons["network.library.updateCredentials"].exists)
    }

    func testOfflineNetworkSeasonSelectsSecondSeasonAndRestoresFocus() {
        let app = launchOfflineRetryFocus("network-season-focus", first: "network.season.first")
        defer { app.terminate() }
        let seasonButtons = app.buttons.matching(identifier: "network.season.open")
        let first = seasonButtons.matching(NSPredicate(format: "label == %@", "第 1 季")).firstMatch
        let second = seasonButtons.matching(NSPredicate(format: "label == %@", "第 2 季")).firstMatch
        assertOfflineFocus("network.season.first", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.down)
        assertOfflineFocus(first, in: app)
        XCUIRemote.shared.press(.right)
        assertOfflineFocus(second, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S1E1")).firstMatch.exists)
        let episodes = app.buttons.matching(identifier: "network.episode.open")
        let secondEpisode = episodes.matching(NSPredicate(format: "label CONTAINS %@", "S2E2")).firstMatch
        XCTAssertEqual(episodes.count, 2)
        XCUIRemote.shared.press(.right)
        assertOfflineFocus(secondEpisode, in: app)
        XCUIRemote.shared.press(.select)
        let fileInformation = app.buttons["network.file.information"]
        XCTAssertTrue(fileInformation.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E2")).firstMatch.exists)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(fileInformation.waitForNonExistence(timeout: 5))
        assertOfflineFocus(secondEpisode, in: app)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        assertOfflineFocus(second, in: app)
    }

    func testMenuClosesFullScreenWithButtonFocus() {
        assertMenuClosesFullScreen(mode: "button")
    }

    func testMenuClosesFullScreenWithPlayerSliderFocus() {
        assertMenuClosesFullScreen(mode: "slider")
    }

    func testMenuClosesUnpreparedKSPlayerSurface() { assertPlayerMenu(mode: "player-ks") }
    func testMenuClosesUnpreparedAVPlayerSurface() { assertPlayerMenu(mode: "player-av") }
    func testMenuClosesNativeJellyfinPlayerSurface() { assertPlayerMenu(mode: "player-native-av") }

    func testPlayPauseCommandReachesPlaybackWithChromeHidden() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "player-transport"]
        app.launchEnvironment = [:]
        app.launch(); defer { app.terminate() }
        XCTAssertTrue(app.buttons["tv.exit.probe.open"].waitForExistence(timeout: 10))
        XCUIRemote.shared.press(.select)
        let play = app.buttons["tv.player.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        XCTAssertEqual(play.label, "暂停")
        XCTAssertTrue(play.waitForNonExistence(timeout: 8), "Playback chrome must auto-hide")
        XCUIRemote.shared.press(.playPause)
        XCTAssertTrue(play.waitForExistence(timeout: 5), "The hidden surface must receive Play/Pause")
        XCTAssertEqual(play.label, "播放")
        XCUIRemote.shared.press(.playPause)
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 5))
        XCTAssertTrue(play.waitForNonExistence(timeout: 8), "A single resume must restart auto-hide")
    }

    func testNativePlayerMenuClosesPanelBeforeClosingPlayback() {
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "player-native-av"]
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.exit.probe.open"].waitForExistence(timeout: 10))
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.player.play"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["tv.player.play"].hasFocus)
        for _ in 0..<4 { XCUIRemote.shared.press(.right) }
        XCTAssertTrue(app.buttons["tv.player.more"].hasFocus)
        XCUIRemote.shared.press(.select)
        let option = app.buttons["tv.player.option.panel.first"]
        XCTAssertTrue(option.waitForExistence(timeout: 3))
        XCTAssertTrue(option.hasFocus)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(option.waitForNonExistence(timeout: 3), "Back must close the settings panel first")
        assertOfflineFocus("tv.player.more", in: app)
        XCTAssertTrue(app.buttons["tv.player.play"].exists)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons["tv.player.play"].waitForNonExistence(timeout: 3), "Second Back must close playback")
        XCTAssertTrue(app.staticTexts["tv.exit.probe.receipt"].label.contains("disappeared=1"))
        app.terminate()
    }

    func testSourceSubtitleMenuRemainsReachableAfterOffAndRepeatedSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "player-native-tracks"]; app.launchEnvironment = [:]
        app.launch(); defer { app.terminate() }
        func step(_ key: XCUIRemote.Button, _ id: String) {
            let before = app.staticTexts["tv.player.focus.events"].label
            XCUIRemote.shared.press(key)
            let trace = app.staticTexts["tv.player.focus.events"]
            let nativeTarget = NSPredicate { object, _ in
                (object as? XCUIElement)?.label.split(separator: "|").last.map(String.init) == id
            }
            let wait = XCTNSPredicateExpectation(predicate: nativeTarget, object: trace)
            XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 3), .completed, app.debugDescription)
            let events = String(app.staticTexts["tv.player.focus.events"].label.dropFirst(before.count)).split(separator: "|").map(String.init)
            XCTAssertTrue(events.allSatisfy { $0 == id }, "Unexpected intermediate native focus: \(events)")
        }
        XCTAssertTrue(app.buttons["tv.exit.probe.open"].waitForExistence(timeout: 10)); XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.player.play"].waitForExistence(timeout: 5))
        step(.right, "tv.player.forward"); step(.right, "tv.player.audio"); step(.right, "tv.player.subtitles")
        step(.select, "tv.player.option.panel.first")
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.staticTexts["tv.player.focus.events"].label.split(separator: "|").last.map(String.init), "tv.player.option.panel.first")
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.staticTexts["tv.player.focus.events"].label.split(separator: "|").last.map(String.init), "tv.player.option.panel.first")
        step(.down, "tv.player.option.subtitle.4")
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(app.staticTexts["tv.player.focus.events"].label.split(separator: "|").last.map(String.init), "tv.player.option.subtitle.4")
        step(.up, "tv.player.option.panel.first")
        XCUIRemote.shared.press(.select)
        step(.down, "tv.player.option.subtitle.4")
        XCUIRemote.shared.press(.menu)
        XCTAssertFalse(app.buttons["tv.player.option.panel.first"].exists); XCTAssertTrue(app.buttons["tv.player.play"].exists)
        XCUIRemote.shared.press(.menu); XCTAssertTrue(app.buttons["tv.player.play"].waitForNonExistence(timeout: 3))
    }

    func testRootTabsHideForPushedPagesAndReturnAfterTwoBacks() {
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "navigation"]
        app.launchEnvironment = [:]
        app.launch()
        let tab = app.buttons["tv.tab.launchpad"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        let open = app.buttons["tv.nav.probe.open"]
        for _ in 0..<8 {
            if open.hasFocus { break }
            XCUIRemote.shared.press(.down)
        }
        XCTAssertTrue(open.hasFocus)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["tv.nav.probe.child.1"].waitForExistence(timeout: 3))
        XCTAssertFalse(tab.isHittable, "Global navigation must be absent from child pages")
        let next = app.buttons["tv.nav.probe.next"]
        for _ in 0..<4 {
            if next.hasFocus { break }
            XCUIRemote.shared.press(.down)
        }
        XCTAssertTrue(next.hasFocus)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["tv.nav.probe.child.2"].waitForExistence(timeout: 3))
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(next.waitForExistence(timeout: 3))
        XCTAssertFalse(tab.isHittable)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(open.waitForExistence(timeout: 3))
        XCTAssertTrue(tab.isHittable)
        XCTAssertEqual(app.state, .runningForeground)
        let image = XCTAttachment(screenshot: app.screenshot()); image.lifetime = .keepAlways; add(image)
        app.terminate()
    }

    func testCastEdgesMoveUpToHeroAndDownToRelatedShelf() {
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "detail-focus"]
        app.launchEnvironment = [:]
        app.launch()
        defer { app.terminate() }
        let play = app.buttons["tv.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertTrue(play.hasFocus)
        XCUIRemote.shared.press(.down)
        let people = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.detail.person."))
        for _ in 0..<15 {
            if app.descendants(matching: .any)["tv.detail.person.cast-0"].hasFocus { break }
            XCUIRemote.shared.press(.left)
        }
        let first = app.descendants(matching: .any)["tv.detail.person.cast-0"]
        XCTAssertTrue(first.hasFocus, "First cast member must be reachable")
        XCUIRemote.shared.press(.up)
        XCTAssertTrue(play.hasFocus || app.buttons["tv.play.restart"].hasFocus,
            "Up from the cast below the poster must bridge the leading gap")
        XCUIRemote.shared.press(.down)
        for _ in 0..<14 { XCUIRemote.shared.press(.right) }
        let last = app.descendants(matching: .any)["tv.detail.person.cast-11"]
        XCTAssertTrue(last.hasFocus, "Right must reach the last cast member")
        XCUIRemote.shared.press(.up)
        XCTAssertTrue(play.hasFocus || app.buttons["tv.play.restart"].hasFocus,
            "Up from the far edge must also reach the hero")
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(people.allElementsBoundByIndex.contains(where: { $0.hasFocus }))
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(app.buttons.allElementsBoundByIndex.contains(where: { $0.label.contains("相似影片") && $0.hasFocus }),
            "Down must enter the related shelf rather than strand focus on the cast")
        let image = XCTAttachment(screenshot: app.screenshot()); image.lifetime = .keepAlways; add(image)
    }

    /// Every key has an exact expected target. No corrective Left presses or
    /// "any item in the next region" assertion may conceal a wrong landing.
    func testOrderedDetailFocusRoundTrip() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "detail-focus"]
        app.launchEnvironment = [:]
        app.launch()
        defer { app.terminate() }
        func target(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
        func step(_ key: XCUIRemote.Button, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
            let before = app.staticTexts["tv.detail.focus.events"].label
            XCUIRemote.shared.press(key)
            let element = target(id)
            let focused = NSPredicate(format: "hasFocus == true")
            let wait = XCTNSPredicateExpectation(predicate: focused, object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 3), .completed,
                "\(key) must land on \(id). \(app.debugDescription)", file: file, line: line)
            let after = app.staticTexts["tv.detail.focus.events"].label
            let events = String(after.dropFirst(before.count)).split(separator: "|").map(String.init)
            XCTAssertTrue(events.allSatisfy { $0 == id }, "Unexpected intermediate native focus: \(events)", file: file, line: line)
        }
        XCTAssertTrue(app.buttons["tv.play"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tv.play"].hasFocus)
        step(.down, "tv.detail.person.cast-0")
        step(.right, "tv.detail.person.cast-1")
        step(.right, "tv.detail.person.cast-2")
        step(.left, "tv.detail.person.cast-1")
        step(.down, "tv.detail.similar.related-0")
        step(.right, "tv.detail.similar.related-1")
        step(.right, "tv.detail.similar.related-2")
        step(.left, "tv.detail.similar.related-1")
        step(.up, "tv.detail.person.cast-1")
        step(.right, "tv.detail.person.cast-2")
        step(.left, "tv.detail.person.cast-1")
        step(.up, "tv.play")
        step(.right, "tv.play.restart")
        step(.down, "tv.detail.person.cast-0")
        step(.left, "tv.detail.person.cast-0")
        for index in 1..<12 { step(.right, "tv.detail.person.cast-\(index)") }
        step(.right, "tv.detail.person.cast-11")
        step(.down, "tv.detail.similar.related-0")
        for index in 1..<7 { step(.right, "tv.detail.similar.related-\(index)") }
        step(.right, "tv.detail.similar.related-6")
        step(.left, "tv.detail.similar.related-5")
        step(.up, "tv.detail.person.cast-11")
        step(.left, "tv.detail.person.cast-10")
        step(.up, "tv.play.restart")
        step(.down, "tv.detail.person.cast-0")
        step(.down, "tv.detail.similar.related-0")
        step(.up, "tv.detail.person.cast-0")
        step(.up, "tv.play.restart")
        step(.left, "tv.play")
        let image = XCTAttachment(screenshot: app.screenshot()); image.lifetime = .keepAlways; add(image)
    }

    private func assertPlayerMenu(mode: String) {
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", mode]
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.exit.probe.open"].waitForExistence(timeout: 10))
        XCUIRemote.shared.press(.select)
        let cover = app.staticTexts["tv.exit.probe.cover"]
        XCTAssertTrue(cover.waitForExistence(timeout: 5))
        for _ in 0..<3 {
            XCUIRemote.shared.press(.menu)
            if cover.waitForNonExistence(timeout: 1) { break }
        }
        let events = XCTAttachment(string: app.staticTexts["tv.exit.probe.events"].label + "\n" + app.debugDescription)
        events.lifetime = .keepAlways
        add(events)
        let image = XCTAttachment(screenshot: app.screenshot())
        image.lifetime = .keepAlways
        add(image)
        XCTAssertFalse(cover.exists, "Three Menu commands must close the full player surface")
        XCTAssertTrue(app.staticTexts["tv.exit.probe.receipt"].label.contains("disappeared=1"))
        app.terminate()
    }

    private func assertMenuClosesFullScreen(mode: String) {
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", mode]
        app.launchEnvironment = [:]
        app.launch()
        let open = app.buttons["tv.exit.probe.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        XCUIRemote.shared.press(.select)
        let cover = app.staticTexts["tv.exit.probe.cover"]
        XCTAssertTrue(cover.waitForExistence(timeout: 5))
        let target = app.descendants(matching: .any).matching(identifier: "tv.exit.probe.focus").firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 3))
        XCTAssertTrue(target.hasFocus, "The intended surface must own focus before Menu")
        add(XCTAttachment(string: app.debugDescription))
        XCUIRemote.shared.press(.menu)
        let closed = cover.waitForNonExistence(timeout: 3)
        let image = XCTAttachment(screenshot: app.screenshot())
        image.lifetime = .keepAlways
        add(image)
        XCTAssertTrue(closed, "Menu must dismiss the cover, not leave a focused playback control")
        XCTAssertTrue(app.staticTexts["tv.exit.probe.receipt"].label.contains("received=1 disappeared=1"))
        app.terminate()
    }

    func testFullScreenDSMLoginReturnsFocusToConnectionAction() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "launchpad-root", "--offline-ui-theme", "cleanGrid"]
        app.launch()
        defer { app.terminate() }
        let connection = "tv.launchpad.connectionAction"
        XCTAssertTrue(app.buttons[connection].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: connection).count, 1)
        XCTAssertTrue(app.buttons[connection].label.contains("NAS 未连接 · 连接 NAS"))
        focusFromLaunchpadTab(connection, app)
        XCUIRemote.shared.press(.select)
        let address = app.textFields["tv.server"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertTrue(address.hasFocus)
        XCTAssertGreaterThanOrEqual(address.frame.height, 64)
        let login = app.buttons["tv.login"]
        XCTAssertGreaterThanOrEqual(login.frame.width, 710)
        XCTAssertTrue(app.buttons["tv.connection.kind.dsm"].exists)
        XCTAssertTrue(app.buttons["tv.connection.kind.jellyfin"].exists)
        XCTAssertTrue(app.buttons["tv.otp.toggle"].exists)
        XCTAssertFalse(app.textFields["tv.otp"].exists)
        captureLaunchpad("tv-full-screen-dsm-login", app)
        XCUIRemote.shared.press(.up)
        let jellyfin = app.buttons["tv.connection.kind.jellyfin"]
        if !jellyfin.hasFocus { XCUIRemote.shared.press(.right) }
        assertOfflineFocus(jellyfin, in: app)
        XCTAssertTrue(app.buttons["tv.jf.quick.connect"].exists)
        XCTAssertFalse(app.buttons["tv.otp.toggle"].exists)
        captureLaunchpad("tv-full-screen-jellyfin-login", app)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(address.waitForNonExistence(timeout: 5))
        assertOfflineFocus(connection, in: app)
    }

    func testExpiredDSMShowsOneReconnectAndRestoresLaunchpadFocus() {
        continueAfterFailure = false
        let app = launchMediaFirst(extra: ["--offline-tv-launchpad-dsm-expired"])
        defer { app.terminate() }
        let action = "tv.launchpad.connectionAction"
        let resume = "tv.launchpad.resume.sample-film-a"
        XCTAssertTrue(app.buttons[action].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: action).count, 1)
        XCTAssertTrue(app.buttons[action].label.contains("DSM 会话已过期 · 重新连接"))
        XCTAssertFalse(app.staticTexts["tv.nas.connectionStatus"].exists)
        focusFromLaunchpadTab(resume, app)
        offlineStep(.up, action, app)
        XCUIRemote.shared.press(.select)
        let address = app.textFields["tv.server"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["tv.password"].hasFocus)
        XCTAssertTrue(app.buttons["tv.otp.toggle"].exists)
        XCTAssertFalse(app.textFields["tv.otp"].exists)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(address.waitForNonExistence(timeout: 5))
        assertOfflineFocus(action, in: app)
        offlineStep(.down, "tv.launchpad.resume.sample-film-b", app)
        offlineStep(.left, resume, app)
    }

    func testUnifiedLocalPlaybackMenuReturnsToDetailAndCanOpenAgain() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "detail-playback-local"]
        app.launch()
        defer { app.terminate() }
        let open = app.buttons["tv.exit.probe.openDetail"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        XCUIRemote.shared.press(.select)
        let play = app.buttons["tv.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        for _ in 0..<2 {
            assertOfflineFocus(play, in: app)
            XCUIRemote.shared.press(.select)
            let pause = app.buttons["tv.player.play"]
            XCTAssertTrue(pause.waitForExistence(timeout: 5))
            XCTAssertTrue(pause.wait(for: \.label, toEqual: "暂停", timeout: 5))
            XCTAssertTrue(pause.waitForNonExistence(timeout: 8), "Playback should advance and hide the chrome")
            XCUIRemote.shared.press(.menu)
            XCTAssertTrue(play.waitForExistence(timeout: 5))
        }
        assertOfflineFocus(play, in: app)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(open.waitForExistence(timeout: 5))
    }

    func testLoopbackTranscodeSubtitlePanelAndDetailMenuFocus() throws {
        guard let fixture = ProcessInfo.processInfo.environment["NASTART_TV_HLS_EVIDENCE_FIXTURE"] else {
            throw XCTSkip("Requires the local synthetic HLS fixture")
        }
        let app = XCUIApplication()
        app.launchArguments = ["--tv-exit-probe", "detail-playback-transcode"]
        let item = UUID().uuidString
        app.launchEnvironment = ["NASTART_TV_HLS_EVIDENCE_FIXTURE": fixture, "NASTART_TV_HLS_ITEM": item]
        app.launch()
        defer { app.terminate() }
        func openDetail() {
            XCTAssertTrue(app.buttons["tv.exit.probe.openDetail"].waitForExistence(timeout: 8))
            XCUIRemote.shared.press(.select)
        }
        func openSubtitles() {
            let play = app.buttons["tv.play"]
            assertOfflineFocus(play, in: app)
            XCUIRemote.shared.press(.select)
            let transport = app.buttons["tv.player.play"]
            XCTAssertTrue(transport.waitForExistence(timeout: 8))
            XCTAssertTrue(transport.waitForNonExistence(timeout: 10), "Check the hidden then revealed HUD")
            XCUIRemote.shared.press(.right)
            XCTAssertTrue(transport.waitForExistence(timeout: 4))
            let subtitles = app.buttons["tv.player.subtitles"]
            for _ in 0..<5 where !subtitles.hasFocus { XCUIRemote.shared.press(.right) }
            assertOfflineFocus(subtitles, in: app)
            XCUIRemote.shared.press(.select)
        }
        func returnToDetail() {
            let presentation = app.descendants(matching: .any)["tv.player.presentation"].firstMatch
            XCTAssertTrue(presentation.exists)
            XCUIRemote.shared.press(.menu)
            assertOfflineFocus("tv.player.subtitles", in: app)
            XCTAssertTrue(presentation.exists)
            XCUIRemote.shared.press(.menu)
            XCTAssertTrue(presentation.waitForNonExistence(timeout: 6))
            assertOfflineFocus("tv.play", in: app)
        }
        openDetail()
        openSubtitles()
        let off = app.buttons["tv.player.option.panel.first"]
        let subtitle = app.buttons["tv.player.option.subtitle.16"]
        XCTAssertTrue(subtitle.waitForExistence(timeout: 4))
        XCTAssertEqual(subtitle.value as? String, "已选择")
        assertOfflineFocus(off, in: app)
        XCUIRemote.shared.press(.select)
        let offSelected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (off.value as? String) == "已选择"
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [offSelected], timeout: 8), .completed)
        returnToDetail()
        openSubtitles()
        XCTAssertEqual(off.value as? String, "已选择")
        returnToDetail()

        app.terminate()
        app.launchEnvironment["NASTART_TV_HLS_ITEM"] = item + "-other"
        app.launch()
        openDetail()
        openSubtitles()
        XCTAssertEqual(subtitle.value as? String, "已选择")
        returnToDetail()

        app.terminate()
        app.launchEnvironment = ["NASTART_TV_HLS_EVIDENCE_FIXTURE": fixture,
                                 "NASTART_TV_HLS_ITEM": item + "-trackless", "NASTART_TV_HLS_TRACKLESS": "1"]
        app.launch()
        openDetail()
        openSubtitles()
        XCTAssertTrue(app.buttons["tv.player.subtitles.unavailable"].waitForExistence(timeout: 4), app.debugDescription)
        returnToDetail()
    }

    func testNormalLaunchPresentsFocusableLogin() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.textFields["tv.server"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.textFields["tv.username"].exists)
        XCTAssertTrue(app.secureTextFields["tv.password"].exists)
        XCTAssertTrue(app.buttons["tv.login"].exists)
        XCTAssertFalse(app.buttons["tv.login"].isEnabled)
        XCTAssertTrue(app.staticTexts["连接服务器"].exists)
        XCTAssertTrue(app.buttons["tv.otp.toggle"].exists)
        XCTAssertFalse(app.textFields["tv.otp"].exists)
        XCTAssertTrue(app.staticTexts["选中输入框后，可用 iPhone 键盘输入"].exists)
        XCTAssertGreaterThanOrEqual(app.buttons["tv.login"].frame.height, 64)
        XCTAssertGreaterThanOrEqual(app.buttons["tv.login"].frame.width, 710)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Diagnostic probe (2026-11-20): entering Jellyfin from the Launchpad shows
    /// no media library on the TV although DSM is logged in. Reports findings
    /// with diagnostic output and acceptance assertions in the xcodebuild log. tvOS has no tap()/click() on XCUIElement: focus is moved with the
    /// remote and the element is activated with .select.
    func testJellyfinEntryProbe() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        // Prefer the authorized media entry, with Storage & Media as fallback.
        var target: XCUIElement?
        var targetName = "none"
        if app.buttons["tv.launchpad.source.jellyfin"].exists {
            target = app.buttons["tv.launchpad.source.jellyfin"]; targetName = "tv.launchpad.source.jellyfin"
        } else if app.buttons["tv.open.networkLibrary"].exists {
            target = app.buttons["tv.open.networkLibrary"]; targetName = "tv.open.networkLibrary"
        } else {
            let byLabel = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Jellyfin")).firstMatch
            if byLabel.exists { target = byLabel; targetName = "label~Jellyfin" }
            else if app.buttons["tv.open.networkLibrary"].exists {
                target = app.buttons["tv.open.networkLibrary"]; targetName = "tv.open.networkLibrary"
            }
        }
        var opened = false
        var mediaOpened = false
        var mediaEntryExists = false
        if let entry = target {
            opened = focusAndSelect(entry, app: app)
        }
        // Inside the network library, the Jellyfin entry is the saved-media link.
        if opened && targetName == "tv.open.networkLibrary" {
            let media = app.buttons["network.browse.media"]
            mediaEntryExists = media.waitForExistence(timeout: 8)
            if mediaEntryExists {
                mediaOpened = focusAndSelect(media, app: app)
            }
        }
        let needsConnect = app.buttons["tv.connect.jellyfin"].exists
        for title in ["电影", "电视剧", "继续观看"] {
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 25), "Missing row: \(title)")
        }
        var seen: [String] = []
        for hint in ["电影", "电视剧", "继续观看", "我的媒体", "音乐"] where app.staticTexts[hint].exists {
            seen.append(hint)
        }
        var errors: [String] = []
        for hint in ["失败", "无法", "错误", "未连接", "登录已失效", "请检查"] {
            if app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", hint)).count > 0 {
                errors.append(hint)
            }
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "jellyfin-entry-probe"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE jellyfin: target=\(targetName) opened=\(opened) mediaEntryExists=\(mediaEntryExists) mediaOpened=\(mediaOpened) needsConnect=\(needsConnect) libraryTitles=\(seen) errorHints=\(errors)")
        XCTAssertTrue(opened)
        XCTAssertFalse(needsConnect)
        XCTAssertTrue(errors.isEmpty, "Unexpected errors: \(errors)")
        for title in ["电影", "电视剧", "继续观看"] { XCTAssertTrue(seen.contains(title), "Missing row: \(title)") }
        XCUIRemote.shared.press(.menu)
        sleep(2)
        if targetName == "tv.open.networkLibrary" {
            XCTAssertTrue(focusAndSelect(app.buttons["network.browse.media"], app: app))
        } else if let target { XCTAssertTrue(focusAndSelect(target, app: app)) }
        for title in ["电影", "电视剧", "继续观看"] { XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 12)) }
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "登录已失效")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "失败")).firstMatch.exists)
    }

    /// Diagnostic probe (2026-11-21): user reports subpages under Connection
    /// Management are compressed/squished on the TV. Captures the actual frame
    /// widths of the Connection Management page and its Storage & Media
    /// subpage, against the 1920pt viewport, so the layout defect is measured
    /// rather than described. Connection Management belongs to the Mine tab.
    func testConnectionsCompressionProbe() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        let mineOpened = focusTab("tv.tab.mine", app: app)
        XCTAssertTrue(mineOpened)
        let connID = "tv.settings.connections"
        let connections = app.buttons[connID]
        XCTAssertTrue(connections.waitForExistence(timeout: 8), "Connection Management tile must exist")
        let opened = focusAndSelect(connections, app: app)
        sleep(3)
        let heading = app.descendants(matching: .any)["tv.connections.back"]
        let headingExists = heading.exists
        let headingFrame = headingExists ? "\(heading.frame)" : "missing"
        var widest: CGFloat = 0
        var widestLabel = ""
        for el in app.buttons.allElementsBoundByIndex {
            let w = el.frame.width
            if w > widest && el.frame.minX >= 0 && el.frame.maxX <= 1920 {
                widest = w; widestLabel = el.label
            }
        }
        let storageLink = app.buttons["tv.connections.storage"]
        let storageExists = storageLink.exists
        var storageFrame = "missing"
        var subWidest: CGFloat = 0
        var subWidestLabel = ""
        if storageExists {
            storageFrame = "\(storageLink.frame)"
            let subOpened = focusAndSelect(storageLink, app: app)
            sleep(3)
            if subOpened {
                for el in app.buttons.allElementsBoundByIndex {
                    let w = el.frame.width
                    if w > subWidest && el.frame.minX >= 0 && el.frame.maxX <= 1920 {
                        subWidest = w; subWidestLabel = el.label
                    }
                }
            }
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "connections-compression-probe"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTFail("PROBE connections-compression: mineOpened=\(mineOpened) connID=\(connID) viewport=\(app.frame) opened=\(opened) headingExists=\(headingExists) headingFrame=\(headingFrame) widestButtonWidth=\(widest) widestLabel=\(widestLabel) storageExists=\(storageExists) storageFrame=\(storageFrame) subWidestButtonWidth=\(subWidest) subWidestLabel=\(subWidestLabel)")
    }

    /// Diagnostic probe (2026-11-21): user reports pressing Menu/back inside a
    /// Docker container detail (e.g. Jellyfin) does nothing and the app must be
    /// force-quit. The probe opens a Docker row from Devices → Service Resources,
    /// presses Menu once, and reports whether the detail dismissed.
    func testDockerBackButtonProbe() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        XCTAssertTrue(openDockerServiceDirectory(app: app))
        let container = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch
        let containerExists = container.waitForExistence(timeout: 10)
        var containerLabel = "none"
        if containerExists { containerLabel = container.label }
        var detailOpened = false
        if containerExists { detailOpened = focusAndSelect(container, app: app) }
        sleep(3)
        let detail = app.descendants(matching: .any)["tv.service.detail"]
        let onDetailBeforeMenu = detail.exists
        var onDetailAfterMenu = onDetailBeforeMenu
        var menuPressed = false
        if onDetailBeforeMenu {
            XCUIRemote.shared.press(.menu)
            menuPressed = true
            sleep(3)
            onDetailAfterMenu = detail.exists
        }
        let backInDirectory = app.textFields["tv.services.filter"].exists && app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch.exists
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "docker-back-probe"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE docker-back: containerExists=\(containerExists) containerLabel=\(containerLabel) detailOpened=\(detailOpened) onDetailBeforeMenu=\(onDetailBeforeMenu) menuPressed=\(menuPressed) onDetailAfterMenu=\(onDetailAfterMenu) backInDirectory=\(backInDirectory)")
        XCTAssertTrue(detailOpened && onDetailBeforeMenu)
        XCTAssertFalse(onDetailAfterMenu)
        XCTAssertTrue(backInDirectory)
        let identifiers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).allElementsBoundByIndex.map(\.identifier)
        XCTAssertGreaterThanOrEqual(identifiers.count, 3, "Need three visible containers for repeated-entry acceptance")
        for identifier in identifiers.filter({ $0 != container.identifier }).prefix(2) {
            XCTAssertTrue(focusAndSelect(app.buttons[identifier], app: app))
            XCTAssertTrue(detail.waitForExistence(timeout: 5))
            XCUIRemote.shared.press(.menu)
            sleep(2)
            XCTAssertFalse(detail.exists)
        }
    }

    /// Move focus to `element` with a bounded remote sweep, then press .select.
    /// Returns true only if the element had focus and select was pressed.
    private func focusAndSelect(_ element: XCUIElement, app: XCUIApplication) -> Bool {
        if element.hasFocus {
            XCUIRemote.shared.press(.select)
            sleep(6)
            return true
        }
        let moves: [XCUIRemote.Button] = [.down, .right, .down, .right, .down, .left, .down, .right, .up, .right, .down, .left, .down, .right]
        for move in moves {
            XCUIRemote.shared.press(move)
            Thread.sleep(forTimeInterval: 0.4)
            if element.hasFocus {
                XCUIRemote.shared.press(.select)
                sleep(6)
                return true
            }
        }
        return false
    }

    /// Diagnostic probe (2026-11-21): measure the actual content width of two
    /// reachable subpages (Storage & Media via tv.open.networkLibrary, and a
    /// Docker service detail via a service-directory row) against the
    /// 1920pt viewport. The user reports Connection Management subpages are
    /// compressed; these reachable pages share the same tvPageInsets /
    /// tvPageTheme layout, so a narrow width here points at the same cause.
    func testSubpageWidthProbe() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        // Page 1: Storage & Media (TVStorageEntry).
        let storage = app.buttons["tv.open.networkLibrary"]
        XCTAssertTrue(storage.waitForExistence(timeout: 10), "Storage & Media tile must exist")
        let storageOpened = focusAndSelect(storage, app: app)
        sleep(3)
        var storageWidest: CGFloat = 0
        var storageWidestLabel = ""
        for el in app.buttons.allElementsBoundByIndex {
            let w = el.frame.width
            if w > storageWidest && el.frame.minX >= 0 && el.frame.maxX <= 1920 {
                storageWidest = w; storageWidestLabel = el.label
            }
        }
        let storageViewport = "\(app.frame)"
        // Go back to the Launchpad, then open a Docker service detail.
        XCUIRemote.shared.press(.menu)
        sleep(3)
        XCTAssertTrue(openDockerServiceDirectory(app: app))
        let container = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch
        let containerExists = container.waitForExistence(timeout: 10)
        var detailOpened = false
        if containerExists { detailOpened = focusAndSelect(container, app: app) }
        sleep(3)
        var detailWidest: CGFloat = 0
        var detailWidestLabel = ""
        for el in app.buttons.allElementsBoundByIndex {
            let w = el.frame.width
            if w > detailWidest && el.frame.minX >= 0 && el.frame.maxX <= 1920 {
                detailWidest = w; detailWidestLabel = el.label
            }
        }
        let detailOnPage = app.descendants(matching: .any)["tv.service.detail"].exists
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "subpage-width-probe"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE subpage-width: storageOpened=\(storageOpened) storageViewport=\(storageViewport) storageWidestButtonWidth=\(storageWidest) storageWidestLabel=\(storageWidestLabel) containerExists=\(containerExists) detailOpened=\(detailOpened) detailOnPage=\(detailOnPage) detailWidestButtonWidth=\(detailWidest) detailWidestLabel=\(detailWidestLabel)")
        XCTAssertTrue(storageOpened && detailOpened && detailOnPage)
        XCTAssertGreaterThanOrEqual(storageWidest, 1400)
        verifyServiceInfoCardFrame(in: app)
    }

    /// Supplementary acceptance probe (2026-11-21, Muse): verifies the two items
    /// the Codex probes could not settle on their own — Docker Menu return for
    /// three consecutive containers, and the service-detail info-card width.
    /// Uses firstMatch (not cached identifiers) so a re-rendered list cannot
    /// break the lookup.
    func testFixVerificationDockerAndWidth() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        XCTAssertTrue(openDockerServiceDirectory(app: app))
        // --- Docker: three consecutive containers, Menu must return each time. ---
        var dockerResults: [String] = []
        var seenLabels: [String] = []
        for i in 1...3 {
            let container = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).allElementsBoundByIndex.first(where: { !seenLabels.contains($0.label) })
            guard let row = container else {
                dockerResults.append("container\(i)=not-found")
                break
            }
            seenLabels.append(row.label)
            let opened = focusAndSelect(row, app: app)
            sleep(3)
            let detail = app.descendants(matching: .any)["tv.service.detail"].firstMatch
            let onDetail = detail.exists
            var returned = false
            if onDetail {
                XCUIRemote.shared.press(.menu)
                sleep(3)
                returned = !detail.exists
            }
            dockerResults.append("container\(i)=\(row.label) opened=\(opened) onDetail=\(onDetail) menuReturned=\(returned)")
            // Back in the service directory for the next container.
            if !app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch.exists {
                XCUIRemote.shared.press(.menu)
                sleep(2)
            }
        }
        // --- Width: info-card width on a service detail (first container). ---
        var infoWidth: CGFloat = -1
        var infoExists = false
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch
        if first.waitForExistence(timeout: 10) {
            let opened = focusAndSelect(first, app: app)
            sleep(3)
            let info = app.descendants(matching: .any)["tv.service.info"].firstMatch
            infoExists = info.exists
            if infoExists { infoWidth = info.frame.width }
            _ = opened
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "fix-verification-docker-width"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE fix-verification: docker=[\(dockerResults.joined(separator: " | "))] infoExists=\(infoExists) infoWidth=\(infoWidth)")
        XCTAssertTrue(dockerResults.count == 3, "Need three containers: \(dockerResults)")
        XCTAssertTrue(dockerResults.allSatisfy { $0.contains("menuReturned=true") }, "Every container Menu must return: \(dockerResults)")
        XCTAssertTrue(infoExists, "Service info card must exist")
        XCTAssertGreaterThanOrEqual(infoWidth, 1400, "Service info card width must be >= 1400pt, got \(infoWidth)")
    }

    /// Supplementary acceptance probe round 2 (2026-11-21, Muse): Docker Menu
    /// return for three containers + service-detail info-card width, using a
    /// "press Down until focused" strategy instead of the fixed sweep, which
    /// could not reach the 2nd/3rd container rows after a Menu return.
    func testFixVerificationDockerAndWidth2() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        // Helper: focus a container row by pressing Down until it has focus.
        func openContainer(label: String) -> (opened: Bool, onDetail: Bool, menuReturned: Bool) {
            let row = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
            guard row.waitForExistence(timeout: 10) else { return (false, false, false) }
            var focused = row.hasFocus
            for _ in 0..<25 where !focused {
                XCUIRemote.shared.press(.down)
                Thread.sleep(forTimeInterval: 0.35)
                focused = row.hasFocus
            }
            if !focused {
                // Try moving right/left within the row's group, then down again.
                for _ in 0..<10 where !focused {
                    XCUIRemote.shared.press(.right)
                    Thread.sleep(forTimeInterval: 0.35)
                    if row.hasFocus { focused = true; break }
                    XCUIRemote.shared.press(.down)
                    Thread.sleep(forTimeInterval: 0.35)
                    focused = row.hasFocus
                }
            }
            guard focused else { return (false, false, false) }
            XCUIRemote.shared.press(.select)
            sleep(6)
            let detail = app.descendants(matching: .any)["tv.service.detail"].firstMatch
            let onDetail = detail.exists
            var returned = false
            if onDetail {
                XCUIRemote.shared.press(.menu)
                sleep(3)
                returned = !detail.exists
            }
            return (true, onDetail, returned)
        }
        XCTAssertTrue(openDockerServiceDirectory(app: app))
        // Discover the container rows in the service directory.
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).allElementsBoundByIndex
        let labels = rows.map(\.label)
        var dockerResults: [String] = []
        for label in labels.prefix(3) {
            let r = openContainer(label: label)
            dockerResults.append("\(label) opened=\(r.opened) onDetail=\(r.onDetail) menuReturned=\(r.menuReturned)")
            // Return to the service directory before the next container.
            if !app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch.exists {
                XCUIRemote.shared.press(.menu)
                sleep(2)
            }
        }
        // Width: open the first container again and measure the info card.
        var infoWidth: CGFloat = -1
        var infoExists = false
        if let firstLabel = labels.first {
            let r = openContainer(label: firstLabel)
            if r.onDetail {
                let info = app.descendants(matching: .any)["tv.service.info"].firstMatch
                infoExists = info.exists
                if infoExists { infoWidth = info.frame.width }
            }
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "fix-verification2-docker-width"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE fix-verification2: labels=\(labels) docker=[\(dockerResults.joined(separator: " | "))] infoExists=\(infoExists) infoWidth=\(infoWidth)")
        XCTAssertTrue(dockerResults.count == 3, "Need three containers, got \(dockerResults)")
        XCTAssertTrue(dockerResults.allSatisfy { $0.contains("menuReturned=true") }, "Every container Menu must return: \(dockerResults)")
        XCTAssertTrue(infoExists, "Service info card must exist")
        XCTAssertGreaterThanOrEqual(infoWidth, 1400, "Service info card width must be >= 1400pt, got \(infoWidth)")
    }

    /// Width-only probe (2026-11-21, Muse): opens the first Launchpad container
    /// with focusAndSelect (proven to work) and measures the service-detail
    /// info-card width. No Docker loop beforehand, so focus starts fresh.
    func testFixVerificationWidthOnly() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        XCTAssertTrue(openDockerServiceDirectory(app: app))
        let container = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch
        let containerExists = container.waitForExistence(timeout: 10)
        var containerLabel = "none"
        if containerExists { containerLabel = container.label }
        var detailOpened = false
        if containerExists { detailOpened = focusAndSelect(container, app: app) }
        sleep(3)
        let detail = app.descendants(matching: .any)["tv.service.detail"].firstMatch
        let onDetail = detail.exists
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "fix-verification-width-only"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE fix-verification-width-only: containerExists=\(containerExists) containerLabel=\(containerLabel) detailOpened=\(detailOpened) onDetail=\(onDetail)")
        XCTAssertTrue(detailOpened && onDetail, "Detail must open")
        guard detailOpened && onDetail else { return }
        verifyServiceInfoCardFrame(in: app)
    }

    private func verifyServiceInfoCardFrame(in app: XCUIApplication) {
        let detail = app.scrollViews.matching(identifier: "tv.service.detail").firstMatch
        XCTAssertTrue(detail.exists, "The service detail scroll view must exist")
        guard detail.exists else { return }
        let cards = detail.descendants(matching: .any).matching(identifier: "tv.service.info")
        XCTAssertEqual(cards.count, 1, "The ID must identify one info card, not its individual labels")
        guard cards.count == 1 else { return }

        let card = cards.element(boundBy: 0)
        let cardFrame = card.frame
        let viewport = detail.frame
        print("PROBE service-detail-card: type=\(card.elementType) frame=\(cardFrame) viewport=\(viewport)")
        XCTAssertGreaterThanOrEqual(cardFrame.width, 1400, "Service info card width")
        XCTAssertGreaterThanOrEqual(cardFrame.minX, viewport.minX - 1)
        XCTAssertLessThanOrEqual(cardFrame.maxX, viewport.maxX + 1)
    }

    /// Width probe per theme (2026-11-21, Muse): the app reads its theme from
    /// @AppStorage("appearance.launchpadTheme"); a launch argument of the same
    /// name overrides the stored value for this launch. Three entry points so
    /// xcodebuild -only-testing can run each theme in a fresh app launch.
    func testFixVerificationWidthCleanGrid() {
        verifyServiceDetailWidth(theme: "cleanGrid", themeName: "清流")
    }

    func testFixVerificationWidthCommandCenter() {
        verifyServiceDetailWidth(theme: "commandCenter", themeName: "栈列")
    }

    func testFixVerificationWidthGlassDeck() {
        verifyServiceDetailWidth(theme: "glassDeck", themeName: "流光")
    }

    private func verifyServiceDetailWidth(theme: String, themeName: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-appearance.launchpadTheme", theme]
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        XCTAssertTrue(openDockerServiceDirectory(app: app))
        let container = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:")).firstMatch
        let containerExists = container.waitForExistence(timeout: 10)
        var containerLabel = "none"
        if containerExists { containerLabel = container.label }
        var detailOpened = false
        if containerExists { detailOpened = focusAndSelect(container, app: app) }
        sleep(3)
        let detail = app.descendants(matching: .any)["tv.service.detail"].firstMatch
        let onDetail = detail.exists
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "fix-verification-width-\(theme)"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE fix-verification-width: theme=\(themeName)(\(theme)) containerExists=\(containerExists) containerLabel=\(containerLabel) detailOpened=\(detailOpened) onDetail=\(onDetail)")
        XCTAssertTrue(detailOpened && onDetail, "Detail must open (theme \(themeName))")
        guard detailOpened && onDetail else { return }
        verifyServiceInfoCardFrame(in: app)
    }

    /// Sheet width probe (2026-11-21, Muse): the user photographed the Manage
    /// Display and Connection Management sheets as narrow centred cards. The
    /// service-detail page fix does not cover sheets. Measure the Manage
    /// Launchpad Settings page (reachable from Mine) and report its frame.
    func testSheetWidthManageDisplay() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        XCTAssertTrue(focusTab("tv.tab.mine", app: app))
        let manageButton = app.buttons["tv.services.manageVisibility"]
        let buttonExists = manageButton.waitForExistence(timeout: 10)
        var opened = false
        if buttonExists { opened = focusAndSelect(manageButton, app: app) }
        sleep(3)
        // The sheet contains the "管理显示" heading. Measure the widest
        // element that belongs to the sheet (the sheet's own frame).
        let heading = app.staticTexts["启动台设置"]
        let headingExists = heading.waitForExistence(timeout: 5)
        var sheetFrame = "missing"
        var sheetWidth: CGFloat = -1
        if headingExists {
            // Walk up to the sheet container: the heading's ancestors include
            // the sheet. Take the widest ancestor that is still within the
            // viewport and narrower than full screen (i.e. the sheet card).
            var widest: CGFloat = 0
            var widestFrame = "none"
            for el in app.descendants(matching: .any).allElementsBoundByIndex {
                let w = el.frame.width
                if w > widest && w < 1920 && el.frame.minX >= 0 && el.frame.maxX <= 1920 {
                    widest = w; widestFrame = "\(el.frame) id=\(el.identifier) type=\(el.elementType.rawValue)"
                }
            }
            sheetWidth = widest
            sheetFrame = widestFrame
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "sheet-width-manage-display"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE sheet-width: view=管理显示 buttonExists=\(buttonExists) opened=\(opened) headingExists=\(headingExists) sheetWidth=\(sheetWidth) sheetFrame=\(sheetFrame)")
        XCTAssertTrue(buttonExists && opened && headingExists, "Manage Display sheet must open")
        XCTAssertGreaterThanOrEqual(sheetWidth, 1400, "Manage Display sheet width must be >= 1400pt, got \(sheetWidth)")
    }

    /// Management pages acceptance (2026-11-21, Muse): both pages were
    /// converted from narrow .sheet modals to full-page navigation
    /// destinations. Measure the VISIBLE group card frame (not the widest
    /// element in the hierarchy — that mistake voided the last sheet probe).
    /// A card is the smallest ancestor-like container that encloses its
    /// section title and stays inside the 1920pt viewport.

    /// Find the visible group card enclosing `anchor` (an element inside
    /// the card, e.g. a toggle or a row): among descendants that contain
    /// the anchor's centre and are >= 1400pt wide, take the one with the
    /// SMALLEST height. The page ScrollView (1840pt wide, whole-page tall)
    /// also contains the anchor, so "widest" is the wrong rule — it picks
    /// the ScrollView. The card is a single section, much shorter.
    private func visibleCardFrame(anchor: XCUIElement, in page: XCUIElement) -> CGRect {
        guard anchor.exists else { return .zero }
        let centre = CGPoint(x: anchor.frame.midX, y: anchor.frame.midY)
        var best = CGRect.zero
        var bestHeight = CGFloat.greatestFiniteMagnitude
        for el in page.descendants(matching: .any).allElementsBoundByIndex {
            let f = el.frame
            guard f.width >= 1400 && f.width < 1920 && f.height >= 40 else { continue }
            guard f.minX >= 0 && f.maxX <= 1920 else { continue }
            guard f.contains(centre) else { continue }
            if f.height < bestHeight {
                bestHeight = f.height
                best = f
            }
        }
        return best
    }

    func testMgmtManageDisplayAcceptance() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        XCTAssertTrue(focusTab("tv.tab.mine", app: app))
        let manageButton = app.buttons["tv.services.manageVisibility"]
        let buttonExists = manageButton.waitForExistence(timeout: 10)
        var opened = false
        if buttonExists { opened = focusAndSelect(manageButton, app: app) }
        sleep(3)
        let page = app.descendants(matching: .any)["tv.services.visibility.page"].firstMatch
        let onPage = page.exists
        var cardFrame = CGRect.zero
        var cardTitle = "none"
        var serviceNames: [String] = []
        if onPage {
            // Service names in the two-column grid: each toggle button label.
            let toggles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.visibility.")).allElementsBoundByIndex
            serviceNames = toggles.map(\.label)
            // Measure the 收藏 group card, anchored on its first toggle.
            // (The section title sits above the card, so it cannot anchor it.)
            if let first = toggles.first {
                cardFrame = visibleCardFrame(anchor: first, in: page)
                cardTitle = "收藏"
            }
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "mgmt-manage-display"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE mgmt-manage-display: buttonExists=\(buttonExists) opened=\(opened) onPage=\(onPage) cardTitle=\(cardTitle) cardFrame=\(cardFrame) serviceNames=\(serviceNames)")
        XCTAssertTrue(buttonExists && opened && onPage, "Manage Display must open as a full page")
        XCTAssertGreaterThanOrEqual(cardFrame.width, 1400, "Manage Display group card width must be >= 1400pt, got \(cardFrame.width)")
        XCTAssertGreaterThanOrEqual(cardFrame.minX, 0)
        XCTAssertLessThanOrEqual(cardFrame.maxX, 1920)
        // Back/Menu once must return to Launchpad Settings on Mine.
        XCUIRemote.shared.press(.menu)
        sleep(3)
        let backInSettings = manageButton.exists && manageButton.hasFocus
        print("PROBE mgmt-manage-display-back: backInSettings=\(backInSettings)")
        XCTAssertTrue(backInSettings, "One Menu press must return to Launchpad Settings on Mine")
    }

    func testMgmtConnectionsAcceptance() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        // Launchpad -> Storage & Media.
        let storage = app.buttons["tv.open.networkLibrary"]
        XCTAssertTrue(storage.waitForExistence(timeout: 10), "Storage & Media tile must exist")
        let storageOpened = focusAndSelect(storage, app: app)
        sleep(3)
        // Storage & Media -> Connection Management (header action, top
        // right). The focus sweep cannot reach a header button from the
        // content rows, so press Up repeatedly until it has focus.
        let manageButton = app.buttons["network.connections.manage"]
        let buttonExists = manageButton.waitForExistence(timeout: 10)
        var opened = false
        if buttonExists {
            for _ in 0..<8 {
                if manageButton.hasFocus { break }
                XCUIRemote.shared.press(.up)
                sleep(1)
            }
            if manageButton.hasFocus {
                XCUIRemote.shared.press(.select)
                opened = true
            } else {
                opened = focusAndSelect(manageButton, app: app)
            }
        }
        sleep(3)
        let page = app.descendants(matching: .any)["network.connections.page"].firstMatch
        let onPage = page.exists
        var cardFrame = CGRect.zero
        var dsmLabel = ""
        var webdavLabel = ""
        if onPage {
            // Synology DSM and WebDAV rows must display completely.
            let dsm = page.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Synology DSM")).firstMatch
            if dsm.exists { dsmLabel = dsm.label }
            let webdav = page.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "WebDAV")).firstMatch
            if webdav.exists { webdavLabel = webdav.label }
            // Measure the 存储连接 group card, anchored on the DSM row.
            if dsm.exists { cardFrame = visibleCardFrame(anchor: dsm, in: page) }
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "mgmt-connections"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("PROBE mgmt-connections: storageOpened=\(storageOpened) buttonExists=\(buttonExists) opened=\(opened) onPage=\(onPage) cardFrame=\(cardFrame) dsmLabel=\(dsmLabel) webdavLabel=\(webdavLabel)")
        XCTAssertTrue(storageOpened && buttonExists && opened && onPage, "Connection Management must open as a full page")
        XCTAssertGreaterThanOrEqual(cardFrame.width, 1400, "Storage Connections group card width must be >= 1400pt, got \(cardFrame.width)")
        XCTAssertGreaterThanOrEqual(cardFrame.minX, 0)
        XCTAssertLessThanOrEqual(cardFrame.maxX, 1920)
        XCTAssertTrue(dsmLabel.contains("Synology DSM"), "Synology DSM row must display, got '\(dsmLabel)'")
        XCTAssertTrue(webdavLabel.contains("WebDAV"), "WebDAV row must display, got '\(webdavLabel)'")
        // Back/Menu once must return to Storage & Media.
        XCUIRemote.shared.press(.menu)
        sleep(3)
        let backOnStorage = app.staticTexts["存储与媒体"].exists || app.buttons["tv.open.networkLibrary"].exists
        print("PROBE mgmt-connections-back: backOnStorage=\(backOnStorage)")
        XCTAssertTrue(backOnStorage, "One Menu press must return to Storage & Media")
    }

    /// Debug probe (2026-11-21, Muse): dump the Manage Display page element
    /// tree so the card measurement can be fixed with real frames instead of
    /// guessing. Prints every element wider than 400pt on the page.
    func testMgmtDebugManageDisplayTree() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        XCTAssertTrue(focusTab("tv.tab.mine", app: app))
        let manageButton = app.buttons["tv.services.manageVisibility"]
        guard manageButton.waitForExistence(timeout: 10) else { print("PROBE mgmt-debug: manage button missing"); return }
        guard focusAndSelect(manageButton, app: app) else { print("PROBE mgmt-debug: could not open Manage Display"); return }
        sleep(3)
        let page = app.descendants(matching: .any)["tv.services.visibility.page"].firstMatch
        guard page.exists else { print("PROBE mgmt-debug: visibility page missing"); return }
        print("PROBE mgmt-debug: page frame=\(page.frame)")
        // Dump every element wider than 400pt, with its identifier/type/frame.
        for el in page.descendants(matching: .any).allElementsBoundByIndex {
            let f = el.frame
            if f.width >= 400 && f.minX >= 0 && f.maxX <= 1920 {
                print("PROBE mgmt-debug-el: w=\(Int(f.width)) h=\(Int(f.height)) x=\(Int(f.minX)) y=\(Int(f.minY)) id='\(el.identifier)' label='\(el.label)' type=\(el.elementType.rawValue)")
            }
        }
        // Specifically: the 收藏 label and the first toggle button.
        let fav = page.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "收藏")).firstMatch
        print("PROBE mgmt-debug: 收藏 exists=\(fav.exists) frame=\(fav.frame)")
        let toggle = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.visibility.")).firstMatch
        print("PROBE mgmt-debug: first toggle exists=\(toggle.exists) id='\(toggle.identifier)' label='\(toggle.label)' frame=\(toggle.frame)")
    }

    /// Focus a root tab: press Up to reach the tab bar, then step Right/Left
    /// until the target tab has focus, then Select.
    private func focusTab(_ identifier: String, app: XCUIApplication) -> Bool {
        let target = app.buttons[identifier]
        // Already there: if the tab is selected and focused, select it.
        if target.hasFocus {
            XCUIRemote.shared.press(.select)
            sleep(3)
            return true
        }
        // Move up to the tab bar (up to 5 ups), then walk sideways.
        for _ in 0..<5 {
            if target.hasFocus { break }
            XCUIRemote.shared.press(.up)
            Thread.sleep(forTimeInterval: 0.5)
            if target.hasFocus { break }
        }
        if target.hasFocus {
            XCUIRemote.shared.press(.select)
            sleep(3)
            return true
        }
        // Walk right across the tab bar (4 tabs max), then left if needed.
        for _ in 0..<4 {
            XCUIRemote.shared.press(.right)
            Thread.sleep(forTimeInterval: 0.5)
            if target.hasFocus {
                XCUIRemote.shared.press(.select)
                sleep(3)
                return true
            }
        }
        for _ in 0..<4 {
            XCUIRemote.shared.press(.left)
            Thread.sleep(forTimeInterval: 0.5)
            if target.hasFocus {
                XCUIRemote.shared.press(.select)
                sleep(3)
                return true
            }
        }
        return target.hasFocus
    }

    private func openDockerServiceDirectory(app: XCUIApplication) -> Bool {
        guard focusTab("tv.tab.devices", app: app) else { return false }
        let directory = app.buttons["tv.device.services"]
        guard directory.waitForExistence(timeout: 8), focusAndSelect(directory, app: app) else { return false }
        return app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.service.item.container:"))
            .firstMatch.waitForExistence(timeout: 12)
    }

    /// Focus a header button on a long page: first press Up to the top of the
    /// page (the button sits above the service cards, so a pure Down walk from
    /// a card never reaches it), then walk Down step by step until the
    /// element has focus, then Select.
    private func focusByDown(_ element: XCUIElement, app: XCUIApplication, maxMoves: Int = 60) -> Bool {
        if element.hasFocus {
            XCUIRemote.shared.press(.select)
            sleep(3)
            return true
        }
        for _ in 0..<10 {
            if element.hasFocus { break }
            XCUIRemote.shared.press(.up)
            Thread.sleep(forTimeInterval: 0.4)
        }
        if element.hasFocus {
            XCUIRemote.shared.press(.select)
            sleep(3)
            return true
        }
        for _ in 0..<maxMoves {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.4)
            if element.hasFocus {
                XCUIRemote.shared.press(.select)
                sleep(3)
                return true
            }
        }
        return false
    }

    /// Focus the iCloud tile on the Mine tab. From the tab bar, Down walks
    /// the rightmost column (player -> help -> storage), so iCloud (row 2,
    /// col 1) is reached by Down, Down, Left, Left.
    private func focusICloudTile(app: XCUIApplication) -> Bool {
        let icloud = app.buttons["tv.settings.icloud"]
        if icloud.hasFocus {
            XCUIRemote.shared.press(.select)
            sleep(3)
            return true
        }
        for move in [XCUIRemote.Button.down, .down, .left, .left] {
            XCUIRemote.shared.press(move)
            Thread.sleep(forTimeInterval: 0.5)
            if icloud.hasFocus {
                XCUIRemote.shared.press(.select)
                sleep(3)
                return true
            }
        }
        return false
    }

    /// Piece 3 acceptance probe (2026-11-22): TV services sync.
    /// Verifies DSM login + service list, Manage Display toggles, cold-start
    /// persistence, and the iCloud page service-sync scope copy.
    /// The toggled service is restored to its original value at the end.
    /// Launchpad Settings is reached through Mine on each launch.
    func testPiece03TVServicesAcceptance() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(8)
        print("PROBE piece03: launched, launchpad tab present")

        // 1) DSM login + service list: the Manage Display entry exists only
        // when DSM discovery returned services.
        XCTAssertTrue(focusTab("tv.tab.mine", app: app))
        XCTAssertTrue(app.buttons["tv.services.manageVisibility"].waitForExistence(timeout: 20), "Manage Display entry must appear (DSM login + discovery)")
        print("PROBE piece03: manage-display entry present, DSM services discovered")

        // 2) Open Manage Display, pick the first enabled toggle, record its value.
        XCTAssertTrue(focusAndSelect(app.buttons["tv.services.manageVisibility"], app: app), "Cannot open Manage Display")
        sleep(3)
        XCTAssertTrue(app.descendants(matching: .any)["tv.services.visibility.page"].waitForExistence(timeout: 15), "Manage Display page must appear")
        let toggleQuery = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.visibility."))
        XCTAssertTrue(toggleQuery.firstMatch.waitForExistence(timeout: 15), "Manage Display must have service toggles")
        var target: XCUIElement?
        var targetId = ""
        var initialValue = ""
        for i in 0..<toggleQuery.count {
            let el = toggleQuery.element(boundBy: i)
            if el.exists && el.isEnabled {
                target = el
                targetId = el.identifier
                initialValue = (el.value as? String) ?? ""
                break
            }
        }
        guard let toggle = target, !targetId.isEmpty, initialValue == "显示" || initialValue == "隐藏" else {
            XCTFail("No enabled service toggle found (id='\(targetId)' value='\(initialValue)')")
            return
        }
        let targetLabel = toggle.label
        let flippedValue = initialValue == "显示" ? "隐藏" : "显示"
        print("PROBE piece03: toggle target id='\(targetId)' label='\(targetLabel)' initial='\(initialValue)'")

        // 3) Toggle it and verify the value flips.
        XCTAssertTrue(focusAndSelect(toggle, app: app), "Cannot focus/select the toggle")
        sleep(2)
        let afterToggle = app.buttons[targetId]
        XCTAssertTrue(afterToggle.waitForExistence(timeout: 10), "Toggle must still exist after tap")
        let afterValue = (afterToggle.value as? String) ?? ""
        XCTAssertEqual(afterValue, flippedValue, "Toggle value must flip from \(initialValue) to \(flippedValue), got \(afterValue)")
        print("PROBE piece03: toggled to '\(afterValue)'")
        let shot1 = XCTAttachment(screenshot: app.screenshot())
        shot1.name = "piece03-after-toggle"
        shot1.lifetime = .keepAlways
        add(shot1)

        // 4) Cold start: terminate + relaunch, verify the toggle persisted.
        app.terminate()
        sleep(2)
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear after cold start")
        sleep(8)
        XCTAssertTrue(focusTab("tv.tab.mine", app: app))
        XCTAssertTrue(app.buttons["tv.services.manageVisibility"].waitForExistence(timeout: 20), "Manage Display entry must appear after cold start")
        XCTAssertTrue(focusAndSelect(app.buttons["tv.services.manageVisibility"], app: app), "Cannot open Manage Display after cold start")
        sleep(3)
        XCTAssertTrue(app.descendants(matching: .any)["tv.services.visibility.page"].waitForExistence(timeout: 15), "Manage Display page must appear after cold start")
        let persisted = app.buttons[targetId]
        XCTAssertTrue(persisted.waitForExistence(timeout: 10), "Toggled service must still exist after cold start")
        let persistedValue = (persisted.value as? String) ?? ""
        XCTAssertEqual(persistedValue, flippedValue, "Toggle must persist after cold start (expected \(flippedValue), got \(persistedValue))")
        print("PROBE piece03: cold start persisted value='\(persistedValue)' for '\(targetLabel)'")

        // 5) Restore the toggle to its original value.
        XCTAssertTrue(focusAndSelect(persisted, app: app), "Cannot focus/select the toggle to restore")
        sleep(2)
        let restored = app.buttons[targetId]
        let restoredValue = (restored.value as? String) ?? ""
        XCTAssertEqual(restoredValue, initialValue, "Toggle must restore to \(initialValue), got \(restoredValue)")
        print("PROBE piece03: restored to '\(restoredValue)'")
        let shot2 = XCTAttachment(screenshot: app.screenshot())
        shot2.name = "piece03-after-restore"
        shot2.lifetime = .keepAlways
        add(shot2)

        // 6) iCloud page: Mine tab -> iCloud, verify service-sync scope copy.
        XCUIRemote.shared.press(.menu)
        sleep(2)
        XCTAssertTrue(focusTab("tv.tab.mine", app: app), "Cannot open Mine tab")
        XCTAssertTrue(app.buttons["tv.settings.icloud"].waitForExistence(timeout: 15), "iCloud settings entry must appear")
        XCTAssertTrue(focusICloudTile(app: app), "Cannot open iCloud page")
        XCTAssertTrue(app.staticTexts["服务显示同步"].waitForExistence(timeout: 15), "iCloud page must show 服务显示同步")
        let scopeText = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "配置 iCloud 后可同步启动台的服务显示开关")).firstMatch
        XCTAssertTrue(scopeText.waitForExistence(timeout: 10), "iCloud page must show the service-sync scope copy")
        let unavailable = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "未开通")).firstMatch
        XCTAssertFalse(unavailable.exists, "iCloud page must not show the old 未开通 notice")
        let syncSection = app.descendants(matching: .any)["settings.sync.services"]
        XCTAssertTrue(syncSection.exists, "iCloud page must have the settings.sync.services section")
        print("PROBE piece03: icloud page shows 服务显示同步 scope copy, no 未开通 notice")
        let shot3 = XCTAttachment(screenshot: app.screenshot())
        shot3.name = "piece03-icloud-page"
        shot3.lifetime = .keepAlways
        add(shot3)
        print("PROBE piece03: PASS target='\(targetLabel)' initial='\(initialValue)' flipped='\(flippedValue)' persisted='\(persistedValue)' restored='\(restoredValue)'")
    }

    /// Diagnostic (2026-11-22): dump focused element after each Down press
    /// on the Mine tab, to find how to reach the iCloud tile.
    func testPiece03MineFocusDiag() {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["tv.tab.launchpad"].waitForExistence(timeout: 15), "Launchpad tab must appear")
        sleep(5)
        XCTAssertTrue(focusTab("tv.tab.mine", app: app), "Cannot open Mine tab")
        sleep(2)
        let icloud = app.buttons["tv.settings.icloud"]
        print("DIAG mine: icloud exists=\(icloud.exists) enabled=\(icloud.isEnabled)")
        for step in 0..<12 {
            let focused = app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true")).firstMatch
            print("DIAG mine: step=\(step) focused id='\(focused.identifier)' label='\(focused.label)' type=\(focused.elementType.rawValue) icloudHasFocus=\(icloud.hasFocus)")
            if icloud.hasFocus { break }
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.6)
        }
        print("DIAG mine: final icloudHasFocus=\(icloud.hasFocus)")
        if icloud.hasFocus {
            XCUIRemote.shared.press(.select)
            sleep(3)
            let syncLabel = app.staticTexts["服务显示同步"]
            print("DIAG mine: after select, sync label exists=\(syncLabel.exists)")
        }
    }

    func testOfflineTasksFocusSwitchingAndHeaderButtons() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "tasks-root", "--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "dark"]
        app.launchEnvironment = [:]
        app.launch(); defer { app.terminate() }

        let checkNow = app.buttons["tv.tasks.checkNow"]
        let watching = app.buttons["tv.tasks.watching"]
        let pending = app.buttons["tv.tasks.pending"]
        let history = app.buttons["tv.tasks.history"]

        XCTAssertTrue(checkNow.waitForExistence(timeout: 12), app.debugDescription)
        XCTAssertFalse(app.buttons["tv.tasks.add"].exists, "TV tasks view must omit remote text-input task creation")
        XCTAssertTrue(watching.exists)
        XCTAssertTrue(pending.exists)
        XCTAssertTrue(history.exists)

        // Header action capsule must keep the canonical 56pt height (not tiny stock system buttons).
        XCTAssertGreaterThanOrEqual(checkNow.frame.height, 52)

        let certificateMonitor = app.descendants(matching: .any)["tv.tasks.monitor.certificate"].firstMatch
        XCTAssertTrue(certificateMonitor.waitForExistence(timeout: 5))

        // Navigate down from top tab bar / header into the segment bar until any segment has focus.
        for _ in 0..<6 where !(watching.hasFocus || pending.hasFocus || history.hasFocus) {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.35)
        }
        if pending.hasFocus {
            XCUIRemote.shared.press(.left)
        } else if history.hasFocus {
            XCUIRemote.shared.press(.left)
            Thread.sleep(forTimeInterval: 0.25)
            XCUIRemote.shared.press(.left)
        }

        let watchFocus = XCTNSPredicateExpectation(predicate: NSPredicate { obj, _ in (obj as? XCUIElement)?.hasFocus == true }, object: watching)
        XCTAssertEqual(XCTWaiter.wait(for: [watchFocus], timeout: 4), .completed, app.debugDescription)
        XCTAssertTrue(certificateMonitor.waitForExistence(timeout: 4))

        // Move right WITHOUT pressing Select -> must auto-switch to 待办 (shows seeded pending tasks).
        XCUIRemote.shared.press(.right)
        let pendingFocus = XCTNSPredicateExpectation(predicate: NSPredicate { obj, _ in (obj as? XCUIElement)?.hasFocus == true }, object: pending)
        XCTAssertEqual(XCTWaiter.wait(for: [pendingFocus], timeout: 4), .completed, app.debugDescription)
        XCTAssertTrue(app.staticTexts["证书到期检查（示例）"].waitForExistence(timeout: 4), "Moving focus to 待办 must switch without pressing Select")
        XCTAssertFalse(certificateMonitor.exists, "Watching monitor rows must disappear after auto-switching to 待办")
        captureLaunchpad("p1-tv-tasks-pending", app)

        // Moving Down into a pending task row and back Up must preserve 待办 focus & selection.
        XCUIRemote.shared.press(.down)
        Thread.sleep(forTimeInterval: 0.4)
        let taskRow = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.tasks.item."))
            .matching(NSPredicate(format: "hasFocus == true")).firstMatch
        XCTAssertTrue(taskRow.exists)
        let originalTaskID = taskRow.identifier
        let originalY = taskRow.frame.minY
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["事项详情"].waitForExistence(timeout: 5))
        captureLaunchpad("p1-tv-tasks-detail", app)
        offlineStep(.menu, originalTaskID, app)
        XCTAssertEqual(app.buttons[originalTaskID].frame.minY, originalY, accuracy: 1)
        print("P1_TV_TASK_RETURN id=\(originalTaskID) y=\(originalY)->\(app.buttons[originalTaskID].frame.minY)")
        captureLaunchpad("p1-tv-tasks-return", app)
        XCUIRemote.shared.press(.up)
        let pendingReFocus = XCTNSPredicateExpectation(predicate: NSPredicate { obj, _ in (obj as? XCUIElement)?.hasFocus == true }, object: pending)
        XCTAssertEqual(XCTWaiter.wait(for: [pendingReFocus], timeout: 4), .completed, app.debugDescription)
        XCTAssertTrue(app.staticTexts["证书到期检查（示例）"].exists)

        // Move right WITHOUT pressing Select -> must auto-switch to 历史 (shows seeded completed task).
        XCUIRemote.shared.press(.right)
        let historyFocus = XCTNSPredicateExpectation(predicate: NSPredicate { obj, _ in (obj as? XCUIElement)?.hasFocus == true }, object: history)
        XCTAssertEqual(XCTWaiter.wait(for: [historyFocus], timeout: 4), .completed, app.debugDescription)
        XCTAssertTrue(app.staticTexts["服务运行检查（示例）"].waitForExistence(timeout: 4), "Moving focus to 历史 must switch without pressing Select")
        XCTAssertTrue(app.staticTexts["历史记录"].exists, "Legacy history must not invent a completion date")
        captureLaunchpad("p1-tv-tasks-history", app)
    }

    func testOfflineStackedSeriesPathSwitchesSeasonAndRestoresOriginalPosterFocus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "--offline-ui", "stacked-series-path",
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-stacked-series-long-season",
            "--offline-stacked-series-bounded-proposal",
            "--stacked-episode-layout-trace",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
        ]
        app.launch()
        defer { app.terminate() }

        let seriesAPoster = app.buttons.matching(identifier: "network.series.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 A")).firstMatch
        let seriesPoster = app.buttons.matching(identifier: "network.series.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 B")).firstMatch
        XCTAssertTrue(seriesAPoster.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 5), app.debugDescription)
        assertOfflineFocus(seriesAPoster, in: app)

        XCUIRemote.shared.press(.right)
        assertOfflineFocus(seriesPoster, in: app)
        XCUIRemote.shared.press(.select)

        let season1 = app.buttons.matching(identifier: "network.season.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "第 1 季")).firstMatch
        let season2 = app.buttons.matching(identifier: "network.season.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "第 2 季")).firstMatch
        XCTAssertTrue(season1.waitForExistence(timeout: 6), app.debugDescription)
        assertOfflineFocus(season1, in: app)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S1E1")).firstMatch.waitForExistence(timeout: 5))

        XCUIRemote.shared.press(.down)
        assertOfflineFocus(season2, in: app)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S1E1")).firstMatch.exists)
        let seasonHeader = app.descendants(matching: .any)["network.series.stacked.trailing"].firstMatch
        XCTAssertTrue(seasonHeader.label.contains("36 集"), seasonHeader.debugDescription)

        let firstEpisode = app.buttons.matching(identifier: "network.episode.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch
        let secondEpisode = app.buttons.matching(identifier: "network.episode.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "S2E2")).firstMatch
        let thirdEpisode = app.buttons.matching(identifier: "network.episode.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "S2E3")).firstMatch
        let fifthEpisode = app.buttons.matching(identifier: "network.episode.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "S2E5")).firstMatch
        XCTAssertTrue(firstEpisode.waitForExistence(timeout: 5))
        XCTAssertTrue(secondEpisode.waitForExistence(timeout: 5))
        XCTAssertTrue(thirdEpisode.waitForExistence(timeout: 5))
        XCTAssertTrue(fifthEpisode.waitForExistence(timeout: 5))

        func assertRowContainsLabel(_ episode: XCUIElement, title: String) {
            let row = episode.frame
            let text = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
            XCTAssertTrue(text.exists, app.debugDescription)
            XCTAssertGreaterThanOrEqual(row.height, 149.5, "The accessibility frame must include artwork and inner insets: \(row)")
            XCTAssertTrue(row.insetBy(dx: -0.5, dy: -0.5).contains(text.frame), "Title \(text.frame) must be inside its row \(row)")
        }
        assertRowContainsLabel(secondEpisode, title: "S2E2")
        assertRowContainsLabel(thirdEpisode, title: "S2E3")
        XCTAssertGreaterThanOrEqual(thirdEpisode.frame.minY - secondEpisode.frame.minY, 211.5,
                                    "Adjacent entries need room for 126 pt artwork, both padding layers and 14 pt spacing")
        XCTAssertGreaterThanOrEqual(fifthEpisode.frame.height, 149.5)

        XCUIRemote.shared.press(.right)
        if !secondEpisode.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertOfflineFocus(secondEpisode, in: app)
        XCTAssertTrue(secondEpisode.isHittable)
        assertRowContainsLabel(secondEpisode, title: "S2E2")
        let before = XCTAttachment(screenshot: app.screenshot())
        before.name = "series-tv-episode-before-open"
        before.lifetime = .keepAlways
        add(before)

        XCUIRemote.shared.press(.down)
        assertOfflineFocus(thirdEpisode, in: app)
        XCTAssertTrue(thirdEpisode.isHittable)
        assertRowContainsLabel(thirdEpisode, title: "S2E3")
        let third = XCTAttachment(screenshot: app.screenshot())
        third.name = "series-tv-episode-third-focused"
        third.lifetime = .keepAlways
        add(third)
        XCUIRemote.shared.press(.up)
        assertOfflineFocus(secondEpisode, in: app)

        XCUIRemote.shared.press(.select)

        let fileInfo = app.buttons["network.file.information"]
        XCTAssertTrue(fileInfo.waitForExistence(timeout: 6), app.debugDescription)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(fileInfo.waitForNonExistence(timeout: 5))
        assertOfflineFocus(secondEpisode, in: app)
        assertRowContainsLabel(secondEpisode, title: "S2E2")
        assertRowContainsLabel(thirdEpisode, title: "S2E3")
        let after = XCTAttachment(screenshot: app.screenshot())
        after.name = "series-tv-episode-after-return"
        after.lifetime = .keepAlways
        add(after)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 6), app.debugDescription)
        assertOfflineFocus(seriesPoster, in: app)
    }

    func testStreamlinedTVDevicesPrioritizesMediaAndRestoresFocus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "devices-root", "--offline-ui-theme", "cleanGrid"]
        app.launch()
        defer { app.terminate() }

        let files = app.buttons["tv.device.files"]
        let network = app.buttons["tv.device.network"]
        let overview = app.buttons["tv.device.overview"]
        let containers = app.buttons["tv.device.containers"]
        XCTAssertTrue(files.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(network.exists)
        XCTAssertTrue(overview.exists)
        XCTAssertTrue(containers.exists)

        XCTAssertFalse(app.descendants(matching: .any)["tv.device.rediscover"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["tv.device.agent"].exists)
        XCTAssertLessThan(files.frame.maxY, containers.frame.minY, "Media & network row must sit above service & ops row")

        for _ in 0..<8 where !containers.hasFocus {
            if files.hasFocus || app.buttons["tv.device.services"].hasFocus {
                XCUIRemote.shared.press(.down)
                Thread.sleep(forTimeInterval: 0.25)
                if app.buttons["tv.device.services"].hasFocus {
                    XCUIRemote.shared.press(.right)
                    Thread.sleep(forTimeInterval: 0.25)
                }
            } else {
                XCUIRemote.shared.press(.down)
                Thread.sleep(forTimeInterval: 0.25)
            }
        }
        assertOfflineFocus(containers, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(files.waitForNonExistence(timeout: 6), app.debugDescription)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(containers.waitForExistence(timeout: 6), app.debugDescription)
        assertOfflineFocus(containers, in: app)
    }

    func testStreamlinedTVPlayerSettingsOmitsExternalPlaceholder() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "launchpad-root", "--offline-ui-theme", "cleanGrid"]
        app.launch()
        defer { app.terminate() }

        XCTAssertTrue(focusTab("tv.tab.mine", app: app), "Cannot switch to Mine tab: \(app.debugDescription)")
        let playerSettings = app.buttons["tv.settings.player"]
        XCTAssertTrue(playerSettings.waitForExistence(timeout: 10), app.debugDescription)

        if !playerSettings.hasFocus { offlineStep(.down, "tv.settings.player", app) }
        XCUIRemote.shared.press(.select)

        XCTAssertTrue(app.staticTexts["HDR 与动态范围输出"].waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertFalse(app.staticTexts["服务集成"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["player.integration.jellyfin"].exists)
        let shortcut = app.buttons["tv.player.settings.connections"]
        XCTAssertTrue(shortcut.exists)
        for _ in 0..<16 where !shortcut.hasFocus { XCUIRemote.shared.press(.down) }
        assertOfflineFocus(shortcut, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.connections.add"].waitForExistence(timeout: 6))
        offlineStep(.menu, "tv.player.settings.connections", app)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(playerSettings.waitForExistence(timeout: 6), app.debugDescription)
        assertOfflineFocus(playerSettings, in: app)
    }

    func testDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus() {
        verifyDevicesTabRoundTrip(theme: "cleanGrid", stacked: false, extraArguments: [])
    }

    func testStackedDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus() {
        verifyDevicesTabRoundTrip(theme: "commandCenter", stacked: true, extraArguments: ["--offline-stacked-first-batch"])
    }

    private func verifyDevicesTabRoundTrip(theme: String, stacked: Bool, extraArguments: [String]) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "launchpad-root", "--offline-ui-theme", theme,
                               "--offline-ui-appearance", "dark", "--offline-connected-devices-tab"] + extraArguments
        app.launchEnvironment = [:]
        app.launch()
        defer { app.terminate() }

        let devicesTab = app.buttons["tv.tab.devices"]
        XCTAssertTrue(devicesTab.waitForExistence(timeout: 10), app.debugDescription)
        let tabIDs = ["tv.tab.launchpad", "tv.tab.devices", "tv.tab.tasks", "tv.tab.mine"]
        let tabs = tabIDs.map { app.buttons[$0] }
        let destination = try! XCTUnwrap(tabIDs.firstIndex(of: "tv.tab.devices"))
        for _ in 0..<5 where !tabs.contains(where: \.hasFocus) {
            XCUIRemote.shared.press(.up)
        }
        for _ in tabs.indices where !devicesTab.hasFocus {
            guard let current = tabs.firstIndex(where: \.hasFocus), current != destination else { break }
            let direction: XCUIRemote.Button = current < destination ? .right : .left
            XCUIRemote.shared.press(direction)
            assertOfflineFocus(tabs[current + (direction == .right ? 1 : -1)], in: app)
        }
        assertOfflineFocus(devicesTab, in: app)

        let files = app.buttons["tv.device.files"]
        let network = app.buttons["tv.device.network"]
        let overview = app.buttons["tv.device.overview"]
        let packages = app.buttons["tv.device.packages"]
        let containers = app.buttons["tv.device.containers"]
        XCTAssertTrue(files.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(network.exists)
        XCTAssertTrue(overview.exists)
        XCTAssertTrue(packages.exists)
        XCTAssertTrue(containers.exists)
        XCTAssertFalse(app.buttons["tv.nas.connect"].exists, "Connected devices tab must not show disconnected NAS banner")

        // First Down from the top tab bar ("设备") must land directly on 文件 (not middle 网络).
        XCUIRemote.shared.press(.down)
        assertOfflineFocus(files, in: app)
        let firstDownShot = XCTAttachment(screenshot: app.screenshot())
        firstDownShot.name = "devices-\(theme)-first-down-files"
        firstDownShot.lifetime = .keepAlways
        add(firstDownShot)

        func verifyRoundTrip(tile: XCUIElement, headingTitle: String, stepName: String) {
            assertOfflineFocus(tile, in: app)
            XCUIRemote.shared.press(.select)
            XCTAssertTrue(files.waitForNonExistence(timeout: 6), "\(stepName) did not push destination")
            XCTAssertTrue(app.staticTexts[headingTitle].waitForExistence(timeout: 6), "Missing heading \(headingTitle) for \(stepName)")
            XCUIRemote.shared.press(.menu)
            XCTAssertTrue(tile.waitForExistence(timeout: 6), "\(stepName) did not return to device grid")
            assertOfflineFocus(tile, in: app)
        }

        verifyRoundTrip(tile: files, headingTitle: "设备文件", stepName: "files")

        XCUIRemote.shared.press(stacked ? .down : .right)
        verifyRoundTrip(tile: network, headingTitle: "网络信息", stepName: "network")

        XCUIRemote.shared.press(stacked ? .down : .right)
        verifyRoundTrip(tile: overview, headingTitle: "资源概览", stepName: "overview")

        if stacked {
            // In stacked single-column mode, overview -> Down lands on services; next Down reaches containers, then packages.
            XCUIRemote.shared.press(.down)
            XCUIRemote.shared.press(.down)
            verifyRoundTrip(tile: containers, headingTitle: "Docker 容器", stepName: "containers")

            XCUIRemote.shared.press(.down)
            verifyRoundTrip(tile: packages, headingTitle: "套件服务", stepName: "packages")
        } else {
            XCUIRemote.shared.press(.down)
            verifyRoundTrip(tile: packages, headingTitle: "套件服务", stepName: "packages")

            XCUIRemote.shared.press(.left)
            verifyRoundTrip(tile: containers, headingTitle: "Docker 容器", stepName: "containers")
        }

        let returnShot = XCTAttachment(screenshot: app.screenshot())
        returnShot.name = stacked ? "devices-\(theme)-return-packages" : "devices-\(theme)-return-containers"
        returnShot.lifetime = .keepAlways
        add(returnShot)
    }

    func testFreeTVUserCanUseStackedThemeWhileGlassDeckNeedsPlus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "--offline-ui", "launchpad-root",
            "--offline-ui-theme", "cleanGrid",
            "--offline-ui-appearance", "dark",
            "--offline-connected-tv-launchpad",
            "--offline-tv-no-plus",
            "--offline-ui-tab", "mine"
        ]
        app.launchEnvironment = [:]
        app.launch()
        defer { app.terminate() }

        let appearance = app.buttons["tv.settings.appearance"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 8), app.debugDescription)
        for _ in 0..<3 where !appearance.hasFocus {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.25)
            for _ in 0..<3 where !appearance.hasFocus {
                XCUIRemote.shared.press(.right)
                Thread.sleep(forTimeInterval: 0.25)
            }
        }
        assertOfflineFocus(appearance, in: app)
        XCUIRemote.shared.press(.select)

        let railTheme = app.buttons["tv.theme.commandCenter"]
        XCTAssertTrue(railTheme.waitForExistence(timeout: 6), app.debugDescription)
        for _ in 0..<5 where !railTheme.hasFocus {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.25)
        }
        for _ in 0..<3 where !railTheme.hasFocus {
            XCUIRemote.shared.press(.right)
            Thread.sleep(forTimeInterval: 0.25)
        }
        assertOfflineFocus(railTheme, in: app)
        XCUIRemote.shared.press(.select)

        XCTAssertFalse(app.alerts["需要 Nastart Plus"].exists, "Command Center must unlock for Free users without Plus prompt")
        XCTAssertTrue(app.buttons["tv.theme.commandCenter"].isSelected, "Stacked theme must become selected in Free state")

        let glassTheme = app.buttons["tv.theme.glassDeck"]
        XCTAssertTrue(glassTheme.waitForExistence(timeout: 5), app.debugDescription)
        for _ in 0..<2 where !glassTheme.hasFocus {
            XCUIRemote.shared.press(.right)
            Thread.sleep(forTimeInterval: 0.25)
        }
        for _ in 0..<4 where !glassTheme.hasFocus {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.25)
        }
        assertOfflineFocus(glassTheme, in: app)
        XCUIRemote.shared.press(.select)

        XCTAssertTrue(app.alerts["需要 Nastart Plus"].waitForExistence(timeout: 5), "Glass Deck must remain gated by Plus")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons["tv.theme.commandCenter"].isSelected, "Cancelling Glass Deck prompt must preserve Command Center selection")
    }

    func testBatch2TVDevicesAndMineRoundTrip() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "--offline-ui", "launchpad-root",
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-connected-devices-tab"
        ]
        app.launch()
        defer { app.terminate() }

        XCTAssertTrue(focusTab("tv.tab.devices", app: app), app.debugDescription)
        let files = app.buttons["tv.device.files"]
        XCTAssertTrue(files.waitForExistence(timeout: 8), app.debugDescription)
        offlineStep(.down, "tv.device.files", app)
        captureLaunchpad("b2-tv-devices-root", app)

        let network = app.buttons["tv.device.network"]
        if !network.hasFocus { offlineStep(.down, "tv.device.network", app) }
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.descendants(matching: .any)["tv.network.info"].waitForExistence(timeout: 6), app.debugDescription)
        captureLaunchpad("b2-tv-devices-network", app)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(network.waitForExistence(timeout: 6), app.debugDescription)
        captureLaunchpad("b2-tv-devices-return", app)

        for _ in 0..<5 where !app.buttons["tv.tab.devices"].hasFocus {
            XCUIRemote.shared.press(.up)
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTAssertTrue(focusTab("tv.tab.mine", app: app), app.debugDescription)
        let privacy = app.buttons["tv.settings.privacy"]
        XCTAssertTrue(privacy.waitForExistence(timeout: 8), app.debugDescription)
        for _ in 0..<12 where !privacy.hasFocus {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.25)
        }
        if !privacy.hasFocus {
            for _ in 0..<4 where !privacy.hasFocus {
                XCUIRemote.shared.press(.right)
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        assertOfflineFocus(privacy, in: app)
        captureLaunchpad("b2-tv-mine-root", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["隐私与安全"].waitForExistence(timeout: 6), app.debugDescription)
        captureLaunchpad("b2-tv-mine-privacy", app)
        let privacyConn = app.buttons["tv.privacy.connections"]
        XCTAssertTrue(privacyConn.waitForExistence(timeout: 5))
        assertOfflineFocus(privacyConn, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["tv.connections.add"].waitForExistence(timeout: 6))
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(privacyConn.waitForExistence(timeout: 5))
        assertOfflineFocus(privacyConn, in: app)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(privacy.waitForExistence(timeout: 6))
        assertOfflineFocus(privacy, in: app)

        let help = app.buttons["tv.settings.help"]
        for _ in 0..<4 where !help.hasFocus {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.2)
        }
        if !help.hasFocus {
            for _ in 0..<4 where !help.hasFocus {
                XCUIRemote.shared.press(.right)
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        assertOfflineFocus(help, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["帮助与关于"].waitForExistence(timeout: 6), app.debugDescription)
        captureLaunchpad("b2-tv-mine-help", app)
        let topics = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tv.help."))
        XCTAssertGreaterThan(topics.count, 1)
        let secondTopic = topics.element(boundBy: 1)
        for _ in 0..<6 where !secondTopic.hasFocus {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.2)
            if !secondTopic.hasFocus {
                XCUIRemote.shared.press(.right)
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        assertOfflineFocus(secondTopic, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(secondTopic.waitForNonExistence(timeout: 5))
        captureLaunchpad("b2-tv-mine-help-topic", app)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.staticTexts["帮助与关于"].waitForExistence(timeout: 6))
        assertOfflineFocus(secondTopic, in: app)
        captureLaunchpad("b2-tv-mine-help-return", app)
    }

    func testBatch3TVMediaConsistency() {
        continueAfterFailure = false
        // 1. TV 视频服务 (Emby/Plex) + Back 回原卡
        let video = XCUIApplication()
        video.launchArguments = [
            "--offline-ui", "launchpad-root",
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-tv-media-services"
        ]
        video.launch()
        let embyBtn = video.buttons["fixture.tv.emby"]
        XCTAssertTrue(embyBtn.waitForExistence(timeout: 10), video.debugDescription)
        captureLaunchpad("b3-tv-video-services", video)
        assertOfflineFocus(embyBtn, in: video)
        XCUIRemote.shared.press(.select)
        let embySample = video.buttons["tv.emby.resume.sample"]
        XCTAssertTrue(embySample.waitForExistence(timeout: 6), video.debugDescription)
        XCTAssertTrue(focusByDown(embySample, app: video, maxMoves: 4))
        captureLaunchpad("b3-tv-emby-catalog", video)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(video.buttons["tv.emby.play"].waitForExistence(timeout: 6))
        captureLaunchpad("b3-tv-emby-detail", video)
        offlineStep(.menu, "tv.emby.resume.sample", video)
        offlineStep(.menu, "fixture.tv.emby", video)
        captureLaunchpad("b3-tv-video-return", video)
        video.terminate()

        // 2. TV Navidrome 歌单详情 -> 返回
        let audio = XCUIApplication()
        audio.launchArguments = [
            "--offline-ui", "tv-audio-station-focus",
            "--offline-navidrome-collections",
            "-appearance.launchpadTheme", "commandCenter",
            "-debug.nastart.plusOverride", "YES"
        ]
        audio.launch()
        defer { audio.terminate() }
        let playlistsCat = audio.buttons["tv.navidrome.cat.playlists"]
        XCTAssertTrue(playlistsCat.waitForExistence(timeout: 10), audio.debugDescription)
        for _ in 0..<5 where !playlistsCat.hasFocus { XCUIRemote.shared.press(.right) }
        XCTAssertTrue(playlistsCat.hasFocus)
        XCUIRemote.shared.press(.select)
        let playlistCard = audio.buttons["tv.navidrome.playlist.pl-1"]
        XCTAssertTrue(playlistCard.waitForExistence(timeout: 6))
        offlineStep(.down, "tv.navidrome.playlist.pl-1", audio)
        captureLaunchpad("b3-tv-navidrome-playlists", audio)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(audio.buttons["tv.navidrome.playlist.playAll"].waitForExistence(timeout: 6))
        captureLaunchpad("b3-tv-navidrome-playlist-detail", audio)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(playlistCard.waitForExistence(timeout: 6))
        captureLaunchpad("b3-tv-navidrome-return", audio)
    }

    func testP2TVFocusAndReadabilityGuardrails() {
        continueAfterFailure = false
        let video = XCUIApplication()
        video.launchArguments = [
            "--offline-ui", "launchpad-root",
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-tv-media-services"
        ]
        video.launch()
        defer { video.terminate() }

        let embyBtn = video.buttons["fixture.tv.emby"]
        let plexBtn = video.buttons["fixture.tv.plex"]
        XCTAssertTrue(embyBtn.waitForExistence(timeout: 10), video.debugDescription)
        XCTAssertTrue(plexBtn.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(plexBtn.frame.minY, embyBtn.frame.maxY - 1, "Video service rows must stack cleanly without vertical overlap")
        assertOfflineFocus(embyBtn, in: video)

        XCUIRemote.shared.press(.down)
        assertOfflineFocus(plexBtn, in: video)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(video.buttons.firstMatch.waitForExistence(timeout: 6))
        offlineStep(.menu, "fixture.tv.plex", video)
    }
}
