import XCTest
import UIKit

final class OfflineMediaUITests: XCTestCase {
    func testAirPlayAudioComparisonUsesOneFixtureAndRunsEnginesSeparately() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--debug-airplay-audio-compare"]
        app.launch()
        defer { app.terminate() }

        let fixture = app.staticTexts["audio.airplay.comparison.fixture"]
        XCTAssertTrue(fixture.waitForExistence(timeout: 15), app.debugDescription)
        let fingerprint = fixture.label
        XCTAssertTrue(fingerprint.hasPrefix("SHA-256 "))
        let vlc = app.buttons["audio.airplay.comparison.vlc"]
        let avPlayer = app.buttons["audio.airplay.comparison.avplayer"]
        let run = app.staticTexts["audio.airplay.comparison.run"]
        let clock = app.staticTexts["audio.airplay.comparison.clock"]
        let stop = app.buttons["audio.airplay.comparison.stop"]
        let pause = app.buttons["audio.airplay.comparison.pause"]
        let route = app.descendants(matching: .any)["audio.airplay.comparison.route"].firstMatch
        XCTAssertTrue(route.exists)

        for (entry, label) in [(vlc, "VLC"), (avPlayer, "AVPlayer")] {
            XCTAssertTrue(entry.isEnabled)
            entry.tap()
            XCTAssertTrue(run.waitForExistence(timeout: 5))
            XCTAssertTrue(run.label.hasPrefix(label), run.label)
            XCTAssertFalse(vlc.isEnabled)
            XCTAssertFalse(avPlayer.isEnabled)
            let advancement = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", "00:00"), object: clock)
            XCTAssertEqual(XCTWaiter.wait(for: [advancement], timeout: 12), .completed)
            pause.tap()
            let paused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "继续"), object: pause)
            XCTAssertEqual(XCTWaiter.wait(for: [paused], timeout: 5), .completed)
            stop.tap()
            XCTAssertTrue(run.waitForNonExistence(timeout: 5))
            XCTAssertEqual(fixture.label, fingerprint)
        }
    }

    private func launch(_ scene: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", scene] + extra
        app.launch()
        return app
    }

    private let stackedLanguage = ["--offline-ui-theme", "commandCenter", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

    private func stackedNavigationBack(in app: XCUIApplication) -> XCUIElement {
        let nativeBack = app.navigationBars.buttons["BackButton"].firstMatch
        if nativeBack.exists { return nativeBack }
        return app.navigationBars.firstMatch.buttons.firstMatch
    }

    func testP1SampleLight() { captureP1Samples("light") }
    func testP1SampleDark() { captureP1Samples("dark") }
    func testP1SampleDarkNarrowAccessibility() {
        captureP1Samples("dark-narrow-ax10", extra: [
            "--offline-ui-p1-narrow", "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityXL"
        ])
    }

    func testP1TasksAndSyncLight() {
        captureP1TasksAndSync("light", variants: ["off", "pending", "history", "on", "syncing", "failed"])
    }

    func testP1TasksAndSyncDarkNarrowAccessibility() {
        captureP1TasksAndSync("dark-narrow-ax10", variants: ["pending", "failed"], extra: [
            "--offline-ui-p1-narrow", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ])
    }

    func testP1ConnectedLaunchpadWithoutServices() {
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        for mode in ["light", "dark"] {
            let app = launch("launchpad-root", extra: stackedLanguage + [
                "--offline-ui-p1-layout", "--offline-ui-p1-empty", "--offline-ui-appearance", mode
            ])
            defer { app.terminate() }
            XCTAssertTrue(app.buttons["launchpad.stack.resources"].waitForExistence(timeout: 8))
            XCTAssertTrue(app.buttons["launchpad.open.networkLibrary"].exists)
            XCTAssertFalse(app.buttons["launchpad.stack.attention"].exists)
            capture("p1-\(mode)-home-empty-inventory")
        }
    }

    func testP1InlineDetailLayout() {
        continueAfterFailure = false
        let profiles: [(String, [String])] = [
            ("light", []), ("dark", []),
            ("dark-narrow-ax10", ["--offline-ui-p1-narrow", "-UIPreferredContentSizeCategoryName",
                                  "UICTContentSizeCategoryAccessibilityXL"])
        ]
        for (profile, extra) in profiles {
            let mode = profile == "light" ? "light" : "dark"
            let options = stackedLanguage + ["--offline-ui-appearance", mode] + extra
            XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
            let home = launch("launchpad-root", extra: options + ["--offline-ui-p1-layout"])
            let overview = home.buttons["launchpad.stack.resources"]
            XCTAssertTrue(overview.waitForExistence(timeout: 8))
            overview.tap()
            XCTAssertTrue(home.navigationBars["Nastart Lab"].waitForExistence(timeout: 5))
            XCTAssertTrue(home.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@", "11%")).firstMatch.exists)
            capture("p1-\(profile)-02-overview")
            home.terminate()

            guard profile != "dark" else { continue }
            if !extra.isEmpty { XCUIDevice.shared.orientation = .portrait }
            let tasks = launch("tasks-root", extra: options + ["--offline-ui-p1-tasks"])
            defer { tasks.terminate() }
            for filter in ["pending", "history"] {
                let segment = tasks.buttons["tasks.segment." + filter]
                XCTAssertTrue(segment.waitForExistence(timeout: 6))
                segment.tap()
                let row = tasks.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tasks.\(filter).item"))
                    .matching(NSPredicate(format: "label CONTAINS %@", "Home Assistant")).firstMatch
                XCTAssertTrue(row.isHittable)
                let before = row.frame.minY
                row.tap()
                XCTAssertTrue(tasks.staticTexts["最近健康检测未响应，请检查容器运行或网络映射"].waitForExistence(timeout: 6))
                capture("p1-\(profile)-tasks-\(filter)-detail")
                stackedNavigationBack(in: tasks).tap()
                XCTAssertTrue(row.isHittable)
                XCTAssertEqual(row.frame.minY, before, accuracy: 1)
            }
        }
    }

    private func captureP1TasksAndSync(_ profile: String, variants: [String], extra: [String] = []) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = extra.isEmpty && UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let options = stackedLanguage + ["--offline-ui-appearance", extra.isEmpty ? "light" : "dark"] + extra
        let taskApp = launch("tasks-root", extra: options + ["--offline-ui-p1-tasks"])
        let segments = taskApp.descendants(matching: .any)["tasks.segments"].firstMatch
        XCTAssertTrue(segments.waitForExistence(timeout: 8))
        for filter in ["watching", "pending", "history"] {
            taskApp.buttons["tasks.segment." + filter].tap()
            let bar = taskApp.navigationBars.firstMatch
            print("P1_TOP \(profile) tasks-\(filter) navBottom=\(bar.frame.maxY) firstY=\(segments.frame.minY)")
            XCTAssertEqual(segments.frame.minY - bar.frame.maxY, 16, accuracy: 1)
            capture("p1-\(profile)-tasks-\(filter)")
            guard filter != "watching" else { continue }
            let row = taskApp.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tasks.\(filter).item"))
                .matching(NSPredicate(format: "label CONTAINS %@", "Home Assistant")).firstMatch
            let taskList = taskApp.collectionViews.firstMatch
            for _ in 0..<6 where !row.isHittable { taskList.swipeUp(velocity: .slow) }
            XCTAssertTrue(row.isHittable)
            XCTAssertFalse(row.label.contains("请检查"))
            XCTAssertTrue([row.label, row.value as? String ?? ""].joined(separator: " ").contains("服务不可达"))
            let before = row.frame.minY
            capture("p1-\(profile)-tasks-\(filter)-before-open")
            row.tap()
            XCTAssertTrue(taskApp.staticTexts["最近健康检测未响应，请检查容器运行或网络映射"].waitForExistence(timeout: 6))
            capture("p1-\(profile)-tasks-\(filter)-detail")
            stackedNavigationBack(in: taskApp).tap()
            XCTAssertTrue(row.isHittable)
            XCTAssertEqual(row.frame.minY, before, accuracy: 1)
            print("P1_TASK_RETURN \(profile) \(filter) y=\(before)->\(row.frame.minY) id=\(row.identifier)")
            capture("p1-\(profile)-tasks-\(filter)-returned")
        }
        taskApp.terminate()

        let empty = launch("tasks-root", extra: options + ["--offline-ui-p1-tasks", "--offline-ui-p1-empty"])
        let pending = empty.buttons["tasks.segment.pending"]
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        pending.tap()
        capture("p1-\(profile)-tasks-empty")
        empty.terminate()

        for state in variants {
            let app = launch("launchpad-root", extra: options + ["--offline-ui-mine-root", "--offline-ui-p1-sync", state])
            defer { app.terminate() }
            let entry = app.buttons["mine.settings.icloud"]
            XCTAssertTrue(entry.waitForExistence(timeout: 8))
            entry.tap()
            let toggle = app.switches["mine.sync.enable"]
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            let bar = app.navigationBars["iCloud 同步"]
            let header = app.staticTexts["iCloud"].firstMatch
            print("P1_TOP \(profile) sync-\(state) navBottom=\(bar.frame.maxY) toggleY=\(toggle.frame.minY) "
                + (header.exists ? "sectionY=\(header.frame.minY)" : ""))
            capture("p1-\(profile)-sync-\(state)")
            XCTAssertFalse(app.staticTexts["等待首次同步"].exists)
            let status = app.descendants(matching: .any)["mine.sync.current_status"].firstMatch
            let history = app.descendants(matching: .any)["mine.sync.last_success"].firstMatch
            let pendingChanges = app.descendants(matching: .any)["mine.sync.pending_changes"].firstMatch
            XCTAssertEqual(status.exists, ["on", "syncing", "failed"].contains(state))
            XCTAssertEqual(pendingChanges.exists, ["pending", "syncing", "failed"].contains(state))
            let form = app.collectionViews.firstMatch
            if ["history", "on", "syncing", "failed"].contains(state) {
                for _ in 0..<4 where !history.exists { form.swipeUp(velocity: .slow) }
                XCTAssertTrue(history.exists)
            } else {
                XCTAssertFalse(history.exists)
            }
            if state == "pending" || state == "failed" {
                for _ in 0..<6 { form.swipeUp(velocity: .fast) }
                capture("p1-\(profile)-sync-\(state)-tail")
            }
            if state == "pending" {
                let scope = app.buttons["mine.sync.scope.open"]
                XCTAssertTrue(scope.isHittable)
                scope.tap()
                XCTAssertTrue(app.navigationBars["同步范围与本机数据"].waitForExistence(timeout: 5))
                capture("p1-\(profile)-sync-scope-detail")
                stackedNavigationBack(in: app).tap()
                XCTAssertTrue(scope.isHittable)
                capture("p1-\(profile)-sync-scope-return")
            }
        }
    }

    func testP1LongImageDigestAtAccessibilityXL() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let app = launch("devices-root", extra: stackedLanguage + [
            "--offline-ui-p1-layout", "--offline-ui-p1-image-digest", "--offline-ui-p1-narrow",
            "--offline-ui-appearance", "dark", "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityXL"
        ])
        defer { app.terminate() }
        let containers = app.buttons["devices.containers.open"]
        XCTAssertTrue(containers.waitForExistence(timeout: 8))
        containers.tap()
        let list = app.collectionViews.firstMatch
        let row = app.descendants(matching: .any)["devices.containers.item.fixture-container-16-observability-gateway-replica"].firstMatch
        for _ in 0..<15 where !row.isHittable { list.swipeUp(velocity: .slow) }
        XCTAssertTrue(row.isHittable)
        row.tap()
        let digest = "sha256:" + String(repeating: "0123456789abcdef", count: 4)
        let value = app.staticTexts[digest]
        for _ in 0..<8 where !value.isHittable { list.swipeUp(velocity: .slow) }
        XCTAssertTrue(value.isHittable)
        XCTAssertGreaterThan(value.frame.height, 44)
        XCTAssertTrue(list.frame.contains(value.frame))
        XCTAssertFalse(app.buttons[digest].exists)
        capture("p1-extra-dark-narrow-ax10-image-digest")
    }

    private func captureP1Samples(_ name: String, extra: [String] = []) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let arguments = stackedLanguage + ["--offline-ui-p1-layout",
            "--offline-ui-appearance", name.hasPrefix("dark") ? "dark" : "light"] + extra
        let home = launch("launchpad-root", extra: arguments)
        let overview = home.buttons["launchpad.stack.resources"]
        XCTAssertTrue(overview.waitForExistence(timeout: 8))
        XCTAssertFalse(home.descendants(matching: .any)["launchpad.nas.uptime"].exists)
        XCTAssertTrue(home.buttons["launchpad.open.networkLibrary"].exists)
        let homeBefore = overview.frame
        let homeHadFocus = overview.hasFocus
        let homeBar = home.navigationBars.firstMatch
        let nasSummary = home.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
        print("P1_TOP \(name) launchpad navBottom=\(homeBar.frame.maxY) firstY=\(nasSummary.frame.minY)")
        capture("p1-\(name)-01-home")
        overview.tap()
        let overviewBar = home.navigationBars["Nastart Lab"]
        XCTAssertTrue(overviewBar.waitForExistence(timeout: 5))
        capture("p1-\(name)-02-overview")
        stackedNavigationBack(in: home).tap()
        XCTAssertTrue(overview.waitForExistence(timeout: 5))
        XCTAssertEqual(overview.frame.minY, homeBefore.minY, accuracy: 1)
        if homeHadFocus { XCTAssertTrue(overview.hasFocus) }
        print("P1_HOME_RETURN \(name) overviewY=\(homeBefore.minY)->\(overview.frame.minY) "
            + "focus=\(homeHadFocus)->\(overview.hasFocus) open=1 return=1")
        capture("p1-\(name)-03-home-return")
        let menu = home.buttons["launchpad.more.menu"]
        menu.tap()
        let manage = home.buttons["管理启动页服务"]
        XCTAssertTrue(manage.waitForExistence(timeout: 5))
        capture("p1-\(name)-04-actions-menu")
        manage.tap()
        let managementPage = home.navigationBars["管理启动页服务"]
        XCTAssertTrue(managementPage.waitForExistence(timeout: 5))
        managementPage.buttons["完成"].tap()
        let tools = home.buttons["launchpad.secondary_tools.open"]
        for _ in 0..<8 where !tools.isHittable { home.scrollViews.firstMatch.swipeUp(velocity: .slow) }
        XCTAssertTrue(tools.isHittable)
        let toolsBefore = tools.frame
        capture("p1-\(name)-home-tail")
        tools.tap()
        let toolsPage = home.navigationBars["工具与已发现容器"]
        XCTAssertTrue(toolsPage.waitForExistence(timeout: 5))
        capture("p1-\(name)-09-tools-sheet")
        toolsPage.buttons["launchpad.secondary_tools.close"].tap()
        XCTAssertTrue(tools.isHittable)
        XCTAssertEqual(tools.frame.minY, toolsBefore.minY, accuracy: 1)
        capture("p1-\(name)-10-tools-return")
        home.terminate()

        let devices = launch("devices-root", extra: arguments)
        defer { devices.terminate() }
        let containers = devices.buttons["devices.containers.open"]
        XCTAssertTrue(containers.waitForExistence(timeout: 8))
        capture("p1-\(name)-05-devices")
        containers.tap()
        let list = devices.collectionViews.firstMatch
        let target = devices.descendants(matching: .any)["devices.containers.item.jellyfin"].firstMatch
        var scrollSteps = 0
        for _ in 0..<14 where !target.isHittable {
            list.swipeUp(velocity: .slow)
            scrollSteps += 1
        }
        XCTAssertTrue(target.isHittable)
        let before = target.frame
        let beforeOffset = before.minY - list.frame.minY
        let beforeFocus = target.hasFocus
        capture("p1-\(name)-06-list-before-open")
        target.tap()
        let close = devices.buttons["devices.containers.detail.close"]
        let memory = devices.descendants(matching: .any)["devices.container.runtime_memory"].firstMatch
        XCTAssertTrue(memory.waitForExistence(timeout: 5))
        XCTAssertTrue(memory.label.contains("504 MB"))
        let embedded = close.exists
        if embedded {
            XCTAssertTrue(target.isSelected)
            XCTAssertEqual(target.frame.width, before.width, accuracy: 1)
            XCTAssertEqual(target.frame.minY - list.frame.minY, beforeOffset, accuracy: 1)
        }
        capture("p1-\(name)-07-container-detail")
        let image = devices.staticTexts["jellyfin/jellyfin:latest"]
        let detailList = embedded ? devices.collectionViews.element(boundBy: 1) : list
        for _ in 0..<5 where !image.isHittable { detailList.swipeUp(velocity: .slow) }
        XCTAssertTrue(image.isHittable)
        XCTAssertFalse(devices.buttons["jellyfin/jellyfin:latest"].exists)
        capture("p1-\(name)-11-image-reference")
        if embedded { close.tap() }
        else { stackedNavigationBack(in: devices).tap() }
        XCTAssertTrue(target.isHittable)
        let after = target.frame
        let afterOffset = after.minY - list.frame.minY
        XCTAssertEqual(afterOffset, beforeOffset, accuracy: 1)
        XCTAssertEqual(after.minX, before.minX, accuracy: 1)
        if beforeFocus { XCTAssertTrue(target.hasFocus) }
        print("P1_RETURN \(name) item=jellyfin original=\(before) returned=\(after) "
            + "relativeY=\(beforeOffset)->\(afterOffset) focus=\(beforeFocus)->\(target.hasFocus) "
            + "scrolls=\(scrollSteps) open=1 return=1 inline=\(embedded)")
        capture("p1-\(name)-08-list-after-return")
    }

    func testStackedContainerDirectoryReturnsToOriginalRow() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("devices-root", extra: stackedLanguage)
        defer { app.terminate() }
        let entry = app.buttons["devices.containers.open"]
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        entry.tap()
        let row = app.descendants(matching: .any)["devices.containers.item.jellyfin"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), app.debugDescription)
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["devices.container.runtime_memory"].firstMatch
            .waitForExistence(timeout: 5), app.debugDescription)
        let close = app.buttons["devices.containers.detail.close"]
        if wide {
            XCTAssertTrue(close.exists)
            XCTAssertTrue(row.isSelected)
            capture("stacked-containers-wide")
            close.tap()
        } else {
            XCTAssertFalse(close.exists)
            capture("stacked-containers-narrow")
            stackedNavigationBack(in: app).tap()
        }
        XCTAssertTrue(row.isHittable)
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(entry.isHittable)
    }

    func testStackedContainerDetailSurvivesIPadWidthChanges() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("Requires iPad layout") }
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch("devices-root", extra: stackedLanguage + ["--offline-ui-p1-layout", "--offline-ui-appearance", "light"])
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }

        let entry = app.buttons["devices.containers.open"]
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        entry.tap()
        let list = app.collectionViews.firstMatch
        let row = app.buttons["devices.containers.item.jellyfin"]
        for _ in 0..<8 where !row.isHittable { list.swipeUp(velocity: .slow) }
        XCTAssertTrue(row.isHittable)
        let originalOffset = row.frame.minY - list.frame.minY
        row.tap()
        let close = app.buttons["devices.containers.detail.close"]
        let memory = app.descendants(matching: .any)["devices.container.runtime_memory"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(row.isSelected)
        XCTAssertTrue(memory.label.contains("504 MB"))
        capture("p2-container-width-original-detail")

        XCUIDevice.shared.orientation = .portrait
        let compactDetail = app.navigationBars["jellyfin"]
        XCTAssertTrue(compactDetail.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertFalse(close.exists)
        XCTAssertTrue(memory.label.contains("504 MB"))
        capture("p2-container-width-compact-detail")

        XCUIDevice.shared.orientation = .landscapeLeft
        let expanded = close.waitForExistence(timeout: 6)
        capture("p2-container-width-after-expanding")
        XCTAssertTrue(expanded, "Widening the live detail should restore it beside the original row. \(app.debugDescription)")
        XCTAssertFalse(compactDetail.exists)
        XCTAssertTrue(memory.label.contains("504 MB"))
        XCTAssertTrue(row.isSelected)
        XCTAssertTrue(row.isHittable)
        let selectedOffset = row.frame.minY - list.frame.minY
        XCTAssertEqual(selectedOffset, originalOffset, accuracy: 1)

        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 4))
        XCTAssertFalse(row.isSelected)
        XCTAssertTrue(row.isHittable)
        let returnedOffset = row.frame.minY - list.frame.minY
        XCTAssertEqual(returnedOffset, originalOffset, accuracy: 1)
        print("P2_CONTAINER_WIDTH relativeY=\(originalOffset)→\(selectedOffset)→\(returnedOffset) viewport=\(app.frame)")
        capture("p2-container-width-returned-list")
    }

    func testStackedFileRouteReturnsToTheSelectedDirectory() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("devices-root", extra: stackedLanguage)
        defer { app.terminate() }
        let files = app.buttons["devices.files.open"]
        XCTAssertTrue(files.waitForExistence(timeout: 8))
        files.tap()
        let backup = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 5), app.debugDescription)
        backup.tap()
        let notes = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "server-notes.txt")).firstMatch
        XCTAssertTrue(notes.waitForExistence(timeout: 5), app.debugDescription)
        notes.tap()
        let close = app.buttons["devices.files.stacked.close"]
        if wide {
            XCTAssertTrue(close.waitForExistence(timeout: 5))
            XCTAssertTrue(notes.exists)
            capture("stacked-files-wide")
            close.tap()
        } else {
            XCTAssertTrue(app.staticTexts["server-notes.txt"].waitForExistence(timeout: 5))
            XCTAssertFalse(close.exists)
            capture("stacked-files-narrow")
            stackedNavigationBack(in: app).tap()
        }
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        XCTAssertTrue(notes.isHittable)
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        XCTAssertTrue(backup.isHittable)
    }

    func testStackedMineReachesThemePreviewAndReturns() {
        continueAfterFailure = false
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = pad ? .landscapeLeft : .portrait
        let app = launch("launchpad-root", extra: stackedLanguage + ["--offline-ui-mine-root"])
        defer { app.terminate() }
        if pad { XCUIDevice.shared.orientation = .landscapeLeft }
        let appearance = app.buttons["mine.settings.appearance"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 8))
        appearance.tap()
        let route = app.buttons["mine.appearance.theme.route"]
        XCTAssertTrue(route.waitForExistence(timeout: 5), app.debugDescription)
        route.tap()
        let wide = app.buttons["mine.stacked.appearance.back"].exists
        let theme = app.buttons[wide ? "mine.stacked.theme.commandCenter" : "mine.theme.card.commandCenter"]
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        theme.tap()
        let back = wide ? app.buttons["mine.stacked.appearance.back"] : stackedNavigationBack(in: app)
        XCTAssertTrue(app.staticTexts["栈列"].waitForExistence(timeout: 5))
        XCTAssertEqual(appearance.isHittable, wide)
        capture(wide ? "stacked-mine-wide" : "stacked-mine-narrow")
        back.tap()
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(route.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(appearance.isHittable)
    }

    func testFreeGlassPreviewReturnsToOriginalThemeWithoutApplying() {
        continueAfterFailure = false
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = pad ? .landscapeLeft : .portrait
        let app = launch("launchpad-root", extra: stackedLanguage + [
            "--offline-ui-mine-root", "--offline-ios-free-entitlement", "--offline-ui-appearance", "dark"
        ])
        defer { app.terminate() }
        if pad { XCUIDevice.shared.orientation = .landscapeLeft }

        let appearance = app.buttons["mine.settings.appearance"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 8))
        appearance.tap()
        let route = app.buttons["mine.appearance.theme.route"]
        XCTAssertTrue(route.waitForExistence(timeout: 5))
        route.tap()

        let wide = app.buttons["mine.stacked.appearance.back"].exists
        let glass = app.buttons[wide ? "mine.stacked.theme.glassDeck" : "mine.theme.card.glassDeck"]
        if !glass.isHittable { app.swipeUp() }
        XCTAssertTrue(glass.waitForExistence(timeout: 5))
        XCTAssertTrue(glass.isHittable)
        let originalFrame = glass.frame
        glass.tap()

        let title = app.descendants(matching: .any)["appearance.theme.preview.title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(title.isHittable)
        XCTAssertFalse(glass.isHittable)
        XCTAssertFalse(app.buttons["应用主题"].exists)
        capture(wide ? "appearance-free-glass-wide" : "appearance-free-glass-narrow")
        let back = wide ? app.buttons["mine.stacked.appearance.back"] : stackedNavigationBack(in: app)
        back.tap()

        XCTAssertTrue(glass.waitForExistence(timeout: 5))
        XCTAssertTrue(glass.isHittable)
        XCTAssertEqual(glass.frame.minY, originalFrame.minY, accuracy: 2)
        back.tap()
        XCTAssertTrue(route.waitForExistence(timeout: 5))
        XCTAssertTrue(route.isHittable)
    }

    func testAcknowledgementListNoticeAndDetailAtAccessibilitySize() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("launchpad-root", extra: stackedLanguage + [
            "--offline-ui-mine-root", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ])
        defer { app.terminate() }

        let licenses = app.buttons["mine.settings.licenses"]
        for _ in 0..<4 where !licenses.isHittable { app.swipeUp() }
        XCTAssertTrue(licenses.waitForExistence(timeout: 5))
        licenses.tap()
        let notice = app.descendants(matching: .any).matching(NSPredicate(format:
            "identifier == %@ OR label CONTAINS %@", "mine.licenses.local_notice", "nastart://licenses")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(notice.isHittable)
        XCTAssertTrue(app.frame.contains(notice.frame))
        let entry = app.buttons.matching(identifier: "mine.licenses.dependency").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5), app.debugDescription)
        capture("acknowledgements-accessible-list")
        entry.tap()
        XCTAssertTrue(notice.waitForNonExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        XCTAssertTrue(entry.isHittable)
        XCTAssertTrue(notice.exists)
    }

    func testStackedAlbumKeepsCoverActionsAndReturnsToCatalog() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("audio-station-scroll", extra: stackedLanguage + ["--offline-stacked-album-tracks"])
        defer { app.terminate() }
        let albums = app.descendants(matching: .any)["audiostation.home.category.albums"].firstMatch
        XCTAssertTrue(albums.waitForExistence(timeout: 10))
        albums.tap()
        let original = app.descendants(matching: .any)["audiostation.category.album.合成专辑 1"].firstMatch
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        original.tap()
        let cover = app.descendants(matching: .any)["audiostation.album.detail.cover"].firstMatch
        XCTAssertTrue(cover.waitForExistence(timeout: 5))
        let playAll = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "播放全部")).firstMatch
        XCTAssertTrue(playAll.waitForExistence(timeout: 5), app.debugDescription)
        let summary = app.descendants(matching: .any)["audiostation.album.stacked.summary"].firstMatch
        XCTAssertEqual(summary.exists, wide)
        capture(wide ? "stacked-album-wide" : "stacked-album-narrow")
        let back = stackedNavigationBack(in: app)
        XCTAssertTrue(back.exists, app.debugDescription)
        back.tap()
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        XCTAssertTrue(original.isHittable)
    }

    func testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("audio-station-scroll", extra: stackedLanguage + ["--offline-stacked-collection-tracks"])
        defer { app.terminate() }

        let playlistsCat = app.descendants(matching: .any)["audiostation.home.category.playlists"].firstMatch
        XCTAssertTrue(playlistsCat.waitForExistence(timeout: 10))
        playlistsCat.tap()

        let playlistRow = app.descendants(matching: .any)["audiostation.category.playlist.合成歌单 1"].firstMatch
        XCTAssertTrue(playlistRow.waitForExistence(timeout: 5))
        playlistRow.tap()

        let playAll = app.buttons["audiostation.collection.play_all"].firstMatch
        XCTAssertTrue(playAll.waitForExistence(timeout: 5), app.debugDescription)
        let splitSummary = app.descendants(matching: .any)["audiostation.collection.stacked.summary"].firstMatch
        XCTAssertEqual(splitSummary.exists, wide)
        if !wide {
            XCTAssertTrue(app.descendants(matching: .any)["audiostation.collection.summary"].firstMatch.exists)
        }

        let back = stackedNavigationBack(in: app)
        XCTAssertTrue(back.exists)
        back.tap()
        XCTAssertTrue(playlistRow.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()

        let artistsCat = app.descendants(matching: .any)["audiostation.home.category.artists"].firstMatch
        XCTAssertTrue(artistsCat.waitForExistence(timeout: 5))
        artistsCat.tap()

        let artistRow = app.descendants(matching: .any)["audiostation.category.artist.合成歌手 1"].firstMatch
        XCTAssertTrue(artistRow.waitForExistence(timeout: 5))
        artistRow.tap()

        XCTAssertTrue(playAll.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(splitSummary.exists, wide)
        if wide {
            // Rotating to portrait narrow on iPad must collapse split leading card cleanly.
            XCUIDevice.shared.orientation = .portrait
            let collapsed = NSPredicate(format: "exists == false")
            let collapseExpectation = XCTNSPredicateExpectation(predicate: collapsed, object: splitSummary)
            XCTAssertEqual(XCTWaiter.wait(for: [collapseExpectation], timeout: 5), .completed)
            XCTAssertTrue(playAll.exists)
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(artistRow.waitForExistence(timeout: 5))
    }

    func testStackedNavidromePlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("audio-station-scroll", extra: stackedLanguage + ["--offline-navidrome-collections"])
        defer { app.terminate() }

        let artistsCat = app.descendants(matching: .any)["navidrome.home.category.artists"].firstMatch
        XCTAssertTrue(artistsCat.waitForExistence(timeout: 10), app.debugDescription)
        artistsCat.tap()

        let artistRow = app.descendants(matching: .any)["navidrome.category.artist.合成歌手 1"].firstMatch
        XCTAssertTrue(artistRow.waitForExistence(timeout: 5))
        artistRow.tap()

        let artistAlbumRow = app.descendants(matching: .any)["navidrome.artist.album.合成专辑 A"].firstMatch
        XCTAssertTrue(artistAlbumRow.waitForExistence(timeout: 5), app.debugDescription)
        let artistSplit = app.descendants(matching: .any)["navidrome.artist.stacked.summary"].firstMatch
        XCTAssertEqual(artistSplit.exists, wide)
        artistAlbumRow.tap()

        XCTAssertEqual(app.descendants(matching: .any)["navidrome.album.stacked.summary"].firstMatch.exists, wide)
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(artistAlbumRow.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(artistRow.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()

        let playlistCard = app.descendants(matching: .any)["navidrome.home.playlist.pl-1"].firstMatch
        XCTAssertTrue(playlistCard.waitForExistence(timeout: 10), app.debugDescription)
        playlistCard.tap()

        let playAll = app.buttons["navidrome.playlist.play_all"].firstMatch
        XCTAssertTrue(playAll.waitForExistence(timeout: 5), app.debugDescription)
        let playlistSplit = app.descendants(matching: .any)["navidrome.playlist.stacked.summary"].firstMatch
        XCTAssertEqual(playlistSplit.exists, wide)
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(playlistCard.waitForExistence(timeout: 5))
    }

    func testCleanGridCompactLaunchpadOpensAttentionOnDemand() {
        continueAfterFailure = false
        let app = launch("launchpad-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-p1-layout",
                                                  "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
        defer { app.terminate() }
        let media = app.buttons["launchpad.open.networkLibrary"]
        XCTAssertTrue(media.waitForExistence(timeout: 8))
        let attention = app.buttons["launchpad.clean.attention"]
        let issues = app.descendants(matching: .any)["launchpad.clean.attention.list"].firstMatch
        XCTAssertTrue(attention.waitForExistence(timeout: 5))
        XCTAssertFalse(issues.exists)
        capture("clean-grid-compact-launchpad")
        attention.tap()
        XCTAssertTrue(issues.waitForExistence(timeout: 5))
        capture("clean-grid-attention-details")
    }

    func testCleanGridTaskHistoryMovesDiagnosticsToDetail() {
        continueAfterFailure = false
        let app = launch("tasks-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-p1-tasks",
                                               "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
        defer { app.terminate() }
        let history = app.buttons["tasks.segment.history"]
        XCTAssertTrue(history.waitForExistence(timeout: 8))
        history.tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tasks.history.item.")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), app.debugDescription)
        let archive = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "归档于")).firstMatch
        XCTAssertFalse(archive.exists)
        capture("clean-grid-task-history")
        row.tap()
        XCTAssertTrue(archive.waitForExistence(timeout: 5), app.debugDescription)
        capture("clean-grid-task-history-detail")
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    func testCleanGridAudioSettingsHelpIsOnDemand() {
        continueAfterFailure = false
        let app = launch("launchpad-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-mine-root",
                                                  "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
        defer { app.terminate() }
        let player = app.buttons["mine.settings.player"]
        XCTAssertTrue(player.waitForExistence(timeout: 8))
        player.tap()
        let help = app.descendants(matching: .any)["mine.players.audio.help"].firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 5), app.debugDescription)
        for _ in 0..<4 where !help.isHittable { app.collectionViews.firstMatch.swipeUp(velocity: .slow) }
        XCTAssertTrue(help.isHittable)
        let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "仅改变曲目")).firstMatch
        XCTAssertFalse(note.exists)
        capture("clean-grid-audio-settings")
        help.tap()
        XCTAssertTrue(note.waitForExistence(timeout: 5), app.debugDescription)
    }

    func testStackedLaunchpadResourcesAndAttentionFilter() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("launchpad-root", extra: ["--offline-ui-theme", "commandCenter",
                                                  "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
        defer { app.terminate() }
        let resourceLink = app.buttons["launchpad.stack.resources"]
        let attention = app.buttons["launchpad.stack.attention"]
        XCTAssertTrue(resourceLink.waitForExistence(timeout: 8))
        XCTAssertTrue(attention.waitForExistence(timeout: 5))
        let initialFilterLabel = attention.label
        capture("stacked-standard")

        resourceLink.tap()
        let resourcePage = app.navigationBars["Nastart Lab"]
        XCTAssertTrue(resourcePage.waitForExistence(timeout: 5))
        resourcePage.buttons.firstMatch.tap()
        XCTAssertTrue(resourceLink.waitForExistence(timeout: 5))

        let favorites = app.buttons[wide ? "launchpad.stack.sidebar.favorites" : "launchpad.stack.group.favorites"]
        let media = app.buttons[wide ? "launchpad.stack.sidebar.media" : "launchpad.stack.group.media"]
        XCTAssertTrue(favorites.exists)
        XCTAssertTrue(media.exists)
        if wide { media.tap() }
        let offlineService = app.buttons["launchpad.stack.service.Navidrome"]
        let onlineService = app.buttons["launchpad.stack.service.Jellyfin"]
        XCTAssertTrue(offlineService.waitForExistence(timeout: 5))

        attention.tap()
        XCTAssertEqual(attention.label, "显示全部服务")
        XCTAssertTrue(favorites.waitForNonExistence(timeout: 5))
        XCTAssertFalse(onlineService.exists)
        XCTAssertTrue(offlineService.exists)
        capture("stacked-attention")

        attention.tap()
        XCTAssertEqual(attention.label, initialFilterLabel)
        XCTAssertTrue(favorites.waitForExistence(timeout: 5))
        if wide { favorites.tap() }
        XCTAssertTrue(onlineService.waitForExistence(timeout: 5))
    }

    func testStackedLaunchpadDarkAccessibilityResources() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("launchpad-root", extra: ["--offline-ui-theme", "commandCenter",
                                                  "--offline-ui-appearance", "dark",
                                                  "--offline-ui-text-size", "large",
                                                  "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
        defer { app.terminate() }
        let resourceLink = app.buttons["launchpad.stack.resources"]
        XCTAssertTrue(resourceLink.waitForExistence(timeout: 8))
        XCTAssertTrue(resourceLink.isHittable)
        XCTAssertTrue(app.buttons["launchpad.stack.group.favorites"].exists)
        XCTAssertFalse(app.buttons["launchpad.stack.sidebar.favorites"].exists)
        capture("stacked-dark-large")
        resourceLink.tap()
        for reading in ["11%", "32%", "78%"] {
            let meter = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@", reading)).firstMatch
            XCTAssertTrue(meter.exists, reading)
        }
    }

    func testThemeTaskPreviewUsesSameSeriesAndKeepsSelectedSeason() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let app = launch("theme-gallery", extra: ["-AppleLanguages", "(zh-Hans)"])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }

        let next = app.buttons["offline.theme.next-card"]
        XCTAssertTrue(next.waitForExistence(timeout: 8))
        for (index, theme) in ["cleanGrid", "commandCenter", "glassDeck"].enumerated() {
            if index > 0 { next.tap() }
            let card = app.buttons["offline.theme.card." + theme]
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertTrue(card.isHittable)
            card.tap()

            let favorites = app.buttons["mine.theme.sample.scope.favorites"]
            let resources = app.buttons["mine.theme.sample.scope.resources"]
            let attention = app.buttons["mine.theme.sample.scope.attention"]
            XCTAssertTrue(favorites.waitForExistence(timeout: 5), app.debugDescription)
            resources.tap()
            XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "剩余 2.9 TB")).firstMatch.exists)
            attention.tap()
            XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "7 天后到期")).firstMatch.exists)
            favorites.tap()
            let series = app.buttons["mine.theme.sample.series"]
            XCTAssertTrue(series.exists)
            if isPad && theme == "commandCenter" {
                XCTAssertGreaterThan(series.frame.minX, favorites.frame.maxX)
            } else {
                XCTAssertGreaterThanOrEqual(series.frame.minY, favorites.frame.maxY)
            }
            series.tap()
            let second = app.buttons["mine.theme.sample.season.2"]
            XCTAssertTrue(second.waitForExistence(timeout: 5))
            if !second.isHittable { app.swipeUp() }
            second.tap()
            XCTAssertTrue(second.isSelected)
            XCTAssertTrue(app.descendants(matching: .any)["mine.theme.sample.episode.2"].firstMatch.exists)
            let returnToSample = app.buttons["mine.theme.sample.back"]
            if !returnToSample.isHittable { app.swipeDown() }
            returnToSample.tap()
            XCTAssertTrue(series.isHittable)
            series.tap()
            XCTAssertTrue(second.isSelected)
            stackedNavigationBack(in: app).tap()
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertTrue(card.isHittable)
        }
    }

    func testAudioAccessoryOptionsKeepLyricsAndSleepSelectionAtLargeText() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let app = launch("audio-now-playing", extra: stackedLanguage + ["--offline-ui-text-size", "large"])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        let more = app.buttons["audio.player.more_menu"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        more.tap()
        let close = app.buttons["audio.player.more.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let list = app.collectionViews.firstMatch
        let lyrics = app.buttons["audio.player.more.lyrics"]
        for _ in 0..<5 where !lyrics.isHittable { list.swipeUp() }
        XCTAssertTrue(lyrics.isHittable)
        let initialLyrics = lyrics.isSelected
        lyrics.tap()
        let selectedLyrics = lyrics.isSelected
        XCTAssertNotEqual(selectedLyrics, initialLyrics)
        let timer = app.buttons["audio.player.timer.after-current"]
        for _ in 0..<7 where !timer.isHittable { list.swipeUp() }
        XCTAssertTrue(timer.isHittable)
        timer.tap()
        XCTAssertTrue(timer.isSelected)
        XCTAssertTrue(close.isHittable)
        close.tap()
        XCTAssertTrue(more.isHittable)
        more.tap()
        for _ in 0..<5 where !lyrics.isHittable { list.swipeUp() }
        XCTAssertEqual(lyrics.isSelected, selectedLyrics)
        for _ in 0..<7 where !timer.isHittable { list.swipeUp() }
        XCTAssertTrue(timer.isSelected)
        app.buttons["audio.player.timer.off"].tap()
        close.tap()
    }

    func testVideoMoreSettingsAt820PointsAndLargestSystemText() throws {
        try verifyVideoMoreSettingsAt820Points(
            categoryName: "UICTContentSizeCategoryAccessibilityXXXL",
            expectedValue: "accessibility5",
            screenshotPrefix: "820pt largest text"
        )
    }

    func testVideoMoreSettingsAt820PointsAndAccessibilitySize10() throws {
        try verifyVideoMoreSettingsAt820Points(
            categoryName: "UICTContentSizeCategoryAccessibilityXL",
            expectedValue: "accessibility3",
            screenshotPrefix: "820pt size10"
        )
    }

    func testExternalPlayerPickerLastRowAndCancelAtAccessibilityXL() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        for appearance in ["light", "dark"] {
            let app = launch("audio-now-playing", extra: stackedLanguage + [
                "--offline-video-panels", "--offline-video-movie-settings", "--offline-video-external-picker",
                "--offline-ui-appearance", appearance,
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
            ])
            defer { app.terminate() }

            let more = app.buttons["playback.settingsMenu"]
            let timeline = app.descendants(matching: .any)["playback.timeline.seek"].firstMatch
            XCTAssertTrue(more.waitForExistence(timeout: 7))
            XCTAssertTrue(timeline.waitForExistence(timeout: 5))
            let originalTime = try XCTUnwrap(timeline.value as? String)
            capture("p2-external-\(appearance)-player")

            more.tap()
            let external = app.buttons["外部打开"]
            let options = app.scrollViews.firstMatch
            let optionsVisible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                options.exists && app.frame.contains(options.frame)
            }, object: options)
            XCTAssertEqual(XCTWaiter.wait(for: [optionsVisible], timeout: 5), .completed)
            for _ in 0..<6 where !external.isHittable { options.swipeUp() }
            XCTAssertTrue(external.isHittable)
            external.tap()

            let picker = app.navigationBars["打开方式"]
            let done = picker.buttons["完成"]
            let last = app.buttons["其他 App"]
            XCTAssertTrue(picker.waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["Infuse"].exists)
            let list = app.collectionViews.firstMatch
            for _ in 0..<6 where !last.isHittable || !list.frame.contains(last.frame) { list.swipeUp(velocity: .slow) }
            XCTAssertTrue(last.isHittable)
            XCTAssertTrue(list.frame.contains(last.frame))
            XCTAssertGreaterThanOrEqual(last.frame.height, 44)
            XCTAssertTrue(done.isHittable)
            XCTAssertLessThan(app.buttons["Safari / 浏览器"].frame.maxY, last.frame.maxY)
            let originalRow = last.frame
            capture("p2-external-\(appearance)-last-row")
            last.tap()

            let confirmation = app.alerts["将播放凭据交给第三方播放器？"]
            XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
            capture("p2-external-\(appearance)-confirmation")
            confirmation.buttons["取消"].tap()
            XCTAssertTrue(confirmation.waitForNonExistence(timeout: 5))
            XCTAssertTrue(last.isHittable, "Cancel must return to the selected row in the same picker")
            XCTAssertEqual(last.frame.minY, originalRow.minY, accuracy: 1)
            print("P2_EXTERNAL_PICKER \(appearance) last=\(originalRow) cancelY=\(last.frame.minY)")
            done.tap()
            XCTAssertTrue(picker.waitForNonExistence(timeout: 5))
            XCTAssertTrue(more.isHittable)
            XCTAssertEqual(timeline.value as? String, originalTime)
            print("P2_EXTERNAL_PICKER \(appearance) viewport=\(app.frame) timeline=\(originalTime)")
            capture("p2-external-\(appearance)-return")
        }
    }

    private func verifyVideoMoreSettingsAt820Points(
        categoryName: String,
        expectedValue: String,
        screenshotPrefix: String
    ) throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("Requires an 820 pt iPad") }
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("audio-now-playing", extra: stackedLanguage + [
            "--offline-video-panels", "--offline-video-movie-settings", "--offline-ios-free-entitlement",
            "-UIPreferredContentSizeCategoryName", categoryName,
        ])
        defer { app.terminate() }
        let more = app.buttons["playback.settingsMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        let viewport = app.frame
        guard abs(viewport.width - 820) <= 1 else { throw XCTSkip("Requires an 820 pt window, got \(viewport)") }
        XCTAssertGreaterThan(viewport.height, viewport.width)
        let canvas = app.descendants(matching: .any)["offline.video.movie.canvas"].firstMatch
        XCTAssertEqual(canvas.value as? String, expectedValue)

        let chrome = ["playback.airplay", "playback.mute", "playback.lock", "playback.settingsMenu"]
            .map { app.buttons[$0] }
        for button in chrome {
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
            XCTAssertTrue(viewport.contains(button.frame))
        }
        let initialScreenshot = XCUIScreen.main.screenshot().image
        for (left, right) in zip(chrome, chrome.dropFirst()) {
            let gap = CGRect(x: left.frame.maxX, y: left.frame.minY,
                             width: right.frame.minX - left.frame.maxX, height: left.frame.height)
            XCTAssertGreaterThanOrEqual(gap.width, 8)
            XCTAssertFalse(try hasLightGlyph(in: gap, screenshot: initialScreenshot, viewport: viewport),
                           "The symbol between \(left.identifier) and \(right.identifier) must fit inside its button")
        }

        // Verify bottom-left utility buttons also keep non-overlapping frames & clear gaps.
        let bottomChrome = ["playback.audioMenu", "playback.subtitleMenu", "playback.qualityMenu", "playback.chapterMenu"]
            .map { app.buttons[$0] }
        for (left, right) in zip(bottomChrome, bottomChrome.dropFirst()) {
            XCTAssertGreaterThanOrEqual(right.frame.minX - left.frame.maxX, 4)
        }

        more.tap()
        let close = app.buttons["playback.accessory.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let settings = app.scrollViews.firstMatch
        let off = app.buttons["playback.sleepTimer.off"]
        let afterCurrent = app.buttons["playback.sleepTimer.afterCurrent"]
        let fifteenMinutes = app.buttons["playback.sleepTimer.15"]
        let thirtyMinutes = app.buttons["playback.sleepTimer.30"]
        let sixtyMinutes = app.buttons["playback.sleepTimer.60"]

        for _ in 0..<6 where !off.isHittable { settings.swipeUp() }
        XCTAssertTrue(off.isHittable)
        XCTAssertEqual(off.label, "关闭")
        XCTAssertGreaterThan(off.frame.width, 200)

        for _ in 0..<6 where !afterCurrent.isHittable { settings.swipeUp() }
        XCTAssertTrue(afterCurrent.isHittable)
        XCTAssertEqual(afterCurrent.label, "播完当前后停止")
        XCTAssertGreaterThan(afterCurrent.frame.width, 200, "The longest choice must have its own readable row")
        afterCurrent.tap()
        XCTAssertTrue(afterCurrent.isSelected)
        XCTAssertTrue(close.isHittable)

        // Confirm top chrome buttons stay clean & non-overlapping even with active sleep timer badge.
        let badgeScreenshot = XCUIScreen.main.screenshot().image
        for button in chrome {
            XCTAssertTrue(button.exists)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
            XCTAssertTrue(viewport.contains(button.frame))
        }
        for (left, right) in zip(chrome, chrome.dropFirst()) {
            let gap = CGRect(x: left.frame.maxX, y: left.frame.minY,
                             width: right.frame.minX - left.frame.maxX, height: left.frame.height)
            XCTAssertGreaterThanOrEqual(gap.width, 8)
            XCTAssertFalse(try hasLightGlyph(in: gap, screenshot: badgeScreenshot, viewport: viewport),
                           "With active badge, symbol between \(left.identifier) and \(right.identifier) must stay separate")
        }
        capture("\(screenshotPrefix) timer selected")

        for (item, expectedLabel) in [(fifteenMinutes, "15 分钟"), (thirtyMinutes, "30 分钟"),
                                      (sixtyMinutes, "60 分钟")] {
            for _ in 0..<6 where !item.isHittable { settings.swipeUp() }
            XCTAssertTrue(item.isHittable)
            XCTAssertEqual(item.label, expectedLabel)
            XCTAssertGreaterThan(item.frame.width, 200)
        }
        XCTAssertGreaterThan(sixtyMinutes.frame.minY, afterCurrent.frame.minY)

        // Scroll all the way to the bottom command ("章节") and verify close stays reachable.
        let bottomChapters = app.buttons["playback.settings.chapters"]
        for _ in 0..<6 where !bottomChapters.isHittable { settings.swipeUp() }
        XCTAssertTrue(bottomChapters.isHittable)
        XCTAssertGreaterThan(bottomChapters.frame.minY, sixtyMinutes.frame.minY)
        XCTAssertTrue(close.isHittable)
        capture("\(screenshotPrefix) tail and bottom")

        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(more.isHittable)
        more.tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        for _ in 0..<6 where !afterCurrent.isHittable { settings.swipeUp() }
        XCTAssertTrue(afterCurrent.isHittable)
        XCTAssertTrue(afterCurrent.isSelected)
        if !off.isHittable { settings.swipeDown(velocity: .slow) }
        XCTAssertTrue(off.isHittable)
        off.tap()
        XCTAssertTrue(off.isSelected)
        close.tap()
        XCTAssertTrue(more.isHittable)
    }

    private func hasLightGlyph(in rect: CGRect, screenshot: UIImage, viewport: CGRect) throws -> Bool {
        let width = Int(rect.width.rounded(.down))
        let height = Int(rect.height.rounded(.down))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let strip = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { _ in
            screenshot.draw(in: CGRect(
                origin: CGPoint(x: viewport.minX - rect.minX, y: viewport.minY - rect.minY),
                size: viewport.size
            ))
        }
        let image = try XCTUnwrap(strip.cgImage)
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        try rgba.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return stride(from: 0, to: rgba.count, by: 4).contains {
            rgba[$0] > 160 && rgba[$0 + 1] > 160 && rgba[$0 + 2] > 160
        }
    }

    func testVideoAccessoryPanelsKeepLargeTextControlsReachable() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let app = launch("audio-now-playing", extra: stackedLanguage + [
            "--offline-video-panels", "--offline-ui-text-size", "large"
        ])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        let more = app.buttons["playback.settingsMenu"]
        let close = app.buttons["playback.accessory.close"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))

        let quality = app.buttons["playback.qualityMenu"]
        XCTAssertTrue(quality.isHittable)
        quality.tap()
        let original = app.buttons["playback.qualityOption.original"]
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        XCTAssertTrue(original.isSelected)
        close.tap()
        XCTAssertTrue(quality.isHittable)

        app.buttons["playback.chapterMenu"].tap()
        let currentChapter = app.buttons["playback.chapter.0"]
        XCTAssertTrue(currentChapter.waitForExistence(timeout: 5))
        XCTAssertTrue(currentChapter.isSelected)
        close.tap()

        let subtitles = app.buttons["playback.subtitleMenu"]
        subtitles.tap()
        let tuningTab = app.buttons["playback.subtitles.tab.tuning"]
        XCTAssertTrue(tuningTab.waitForExistence(timeout: 5))
        tuningTab.tap()
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
            (object as? XCUIElement)?.isSelected == true
        }, object: tuningTab)
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 5), .completed, app.debugDescription)
        // The scroll view's accessibility identifier can be exposed on its
        // wrapper. The fixture has only one scrollable area while tuning is open.
        let tuning = app.scrollViews.firstMatch
        XCTAssertTrue(tuning.waitForExistence(timeout: 5))
        let delay = app.buttons["playback.subtitles.delay.later"]
        for _ in 0..<6 where !delay.isHittable { tuning.swipeUp() }
        XCTAssertTrue(delay.isHittable)
        XCTAssertTrue(close.isHittable)
        close.tap()
        subtitles.tap()
        XCTAssertTrue(tuningTab.isSelected)
        close.tap()

        for panel in ["intro", "credits"] {
            more.tap()
            let editor = app.buttons["playback." + panel + ".editor"]
            let panelScroll = app.scrollViews.firstMatch
            for _ in 0..<8 where !editor.isHittable { panelScroll.swipeUp() }
            XCTAssertTrue(editor.isHittable)
            editor.tap()
            XCTAssertTrue(app.buttons["playback." + panel + ".start.capture"].waitForExistence(timeout: 5))
            XCTAssertTrue(close.isHittable)
            close.tap()
            XCTAssertTrue(more.isHittable)
        }
    }

    func testStackedThemePreview() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("theme-gallery", extra: ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
        defer { app.terminate() }
        let next = app.buttons["offline.theme.next-card"]
        XCTAssertTrue(next.waitForExistence(timeout: 8))
        next.tap()
        let card = app.buttons["offline.theme.card.commandCenter"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.navigationBars["主题预览"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["栈列"].exists)
        capture("stacked-theme-preview")
    }

    func testAudioNowPlayingKeepsControlsAndQueuePosition() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let app = launch("audio-now-playing")
        defer { app.terminate() }
        let play = app.buttons["audio.player.play_pause"]
        let artwork = app.buttons["audio.player.artwork_toggle"]
        let slider = app.sliders["audio.player.progress"]
        let elapsed = app.staticTexts["audio.player.elapsed"]
        XCTAssertTrue(play.waitForExistence(timeout: 8))
        XCTAssertTrue(artwork.isHittable)
        XCTAssertTrue(slider.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        XCTAssertTrue(app.buttons["playback.queue.previous"].isHittable)
        XCTAssertTrue(app.buttons["playback.queue.next"].isHittable)
        XCTAssertFalse(app.staticTexts["audio.player.quality"].exists)
        XCTAssertFalse(app.staticTexts["audio.player.lyrics_provider"].exists)
        capture("audio now playing")

        let playingLabel = play.label
        play.tap()
        let pausedLabel = play.label
        let beforeSeek = elapsed.label
        slider.adjust(toNormalizedSliderPosition: 0.25)
        XCTAssertNotEqual(elapsed.label, beforeSeek)
        XCTAssertTrue(play.wait(for: \.label, toEqual: pausedLabel, timeout: 5))
        let before = play.frame
        artwork.tap()
        let nextLine = app.buttons.matching(NSPredicate(format: "label == %@", "合成第二句")).firstMatch
        XCTAssertTrue(nextLine.waitForExistence(timeout: 5))
        XCTAssertEqual(play.frame.midY, before.midY, accuracy: 2)
        capture("audio lyrics")
        // Tapping a lyric line while paused must seek AND preserve paused intent.
        nextLine.tap()
        let reached = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            ["00:17", "00:18", "00:19"].contains(elapsed.label)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [reached], timeout: 6), .completed)
        XCTAssertTrue(play.wait(for: \.label, toEqual: pausedLabel, timeout: 5))

        // Tapping a lyric line while playing must keep playback running.
        play.tap()
        XCTAssertTrue(play.wait(for: \.label, toEqual: playingLabel, timeout: 5))
        nextLine.tap()
        XCTAssertTrue(play.wait(for: \.label, toEqual: playingLabel, timeout: 5))

        play.tap()
        XCTAssertTrue(play.wait(for: \.label, toEqual: pausedLabel, timeout: 5))
        let heldTime = elapsed.label
        let lyrics = app.scrollViews["audio.player.lyrics_scroll"]
        XCTAssertTrue(lyrics.isHittable, "Tapping a lyric seeks and keeps lyrics open")
        lyrics.swipeDown()
        XCTAssertTrue(lyrics.isHittable)
        XCTAssertEqual(elapsed.label, heldTime)
        lyrics.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: 0.10)).tap()
        XCTAssertTrue(lyrics.waitForNonExistence(timeout: 5))
        XCTAssertEqual(elapsed.label, heldTime)

        var pausedTimeBeforeQueue = heldTime
        if UIDevice.current.userInterfaceIdiom == .pad {
            let quickAirPlay = app.buttons["audio.player.airplay_quick"]
            let moreMenu = app.buttons["audio.player.more_menu"]
            XCTAssertTrue(quickAirPlay.waitForExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertTrue(moreMenu.isHittable)
            let playMidYLandscape = play.frame.midY

            let toggle = app.buttons["audio.player.lyrics_toggle"]
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            toggle.tap()
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertTrue(moreMenu.isHittable)
            XCTAssertEqual(play.frame.midY, playMidYLandscape, accuracy: 2)
            toggle.tap()
            XCTAssertTrue(lyrics.waitForNonExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertTrue(moreMenu.isHittable)
            XCTAssertEqual(play.frame.midY, playMidYLandscape, accuracy: 2)
        } else {
            let coverTab = app.buttons["audio.player.cover_tab"]
            let lyricsTab = app.buttons["audio.player.lyrics_tab"]
            let switcher = app.descendants(matching: .any)["audio.player.stage_switcher"].firstMatch
            let minimize = app.buttons["audio.player.minimize"]
            let quickAirPlay = app.buttons["audio.player.airplay_quick"]
            let moreMenu = app.buttons["audio.player.more_menu"]
            let queueButton = app.buttons["playback.queue.open"]
            XCTAssertTrue(lyricsTab.waitForExistence(timeout: 5))
            XCTAssertLessThan(lyricsTab.frame.midY, app.frame.midY)
            XCTAssertEqual(switcher.frame.midX, app.frame.midX, accuracy: 8)
            XCTAssertGreaterThanOrEqual(switcher.frame.minY, minimize.frame.maxY - 2)
            XCTAssertLessThanOrEqual(switcher.frame.maxY, artwork.frame.minY + 2)
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertLessThan(quickAirPlay.frame.maxY, switcher.frame.minY + 2)
            XCTAssertGreaterThan(quickAirPlay.frame.midX, app.frame.midX)
            XCTAssertLessThanOrEqual(quickAirPlay.frame.maxX, moreMenu.frame.minX + 2)
            XCTAssertLessThan(queueButton.frame.maxY, switcher.frame.minY + 2)
            XCTAssertGreaterThan(queueButton.frame.midX, app.frame.midX)
            XCTAssertLessThanOrEqual(queueButton.frame.maxX, quickAirPlay.frame.minX + 2)
            XCTAssertTrue(queueButton.label.contains("播放队列"))
            let switcherYBefore = coverTab.frame.midY
            let sliderYBefore = slider.frame.midY
            let playYBefore = play.frame.midY
            lyricsTab.tap()
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCTAssertEqual(coverTab.frame.midY, switcherYBefore, accuracy: 2)
            XCTAssertEqual(slider.frame.midY, sliderYBefore, accuracy: 2)
            XCTAssertEqual(play.frame.midY, playYBefore, accuracy: 2)
            coverTab.tap()
            XCTAssertTrue(lyrics.waitForNonExistence(timeout: 5))
            XCTAssertEqual(coverTab.frame.midY, switcherYBefore, accuracy: 2)

            // Short drag on cover rebounds without switching.
            let coverCenter = artwork.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            coverCenter.press(forDuration: 0.03, thenDragTo: coverCenter.withOffset(CGVector(dx: -28, dy: 0)),
                              withVelocity: .slow, thenHoldForDuration: 0)
            XCTAssertTrue(artwork.isHittable)
            XCTAssertFalse(lyrics.exists)

            // System left-edge swipe must not switch stages.
            let appEdge = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 4, dy: artwork.frame.midY))
            appEdge.press(forDuration: 0.03, thenDragTo: appEdge.withOffset(CGVector(dx: 140, dy: 0)),
                          withVelocity: .slow, thenHoldForDuration: 0)
            XCTAssertTrue(artwork.isHittable)
            XCTAssertFalse(lyrics.exists)

            // Clear left swipe on cover switches to lyrics keeping paused state & time.
            artwork.swipeLeft()
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCTAssertEqual(elapsed.label, heldTime)
            XCTAssertTrue(play.wait(for: \.label, toEqual: pausedLabel, timeout: 5))

            // Vertical scroll and short horizontal drag on lyrics must stay in lyrics.
            lyrics.swipeUp()
            lyrics.swipeDown()
            XCTAssertTrue(lyrics.isHittable)
            let lyricsCenter = lyrics.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            lyricsCenter.press(forDuration: 0.03, thenDragTo: lyricsCenter.withOffset(CGVector(dx: 28, dy: 0)),
                               withVelocity: .slow, thenHoldForDuration: 0)
            XCTAssertTrue(lyrics.isHittable)

            // Clear right swipe on lyrics returns to cover keeping paused state & time.
            lyrics.swipeRight()
            XCTAssertTrue(lyrics.waitForNonExistence(timeout: 5))
            XCTAssertTrue(artwork.isHittable)
            XCTAssertEqual(elapsed.label, heldTime)
            XCTAssertTrue(play.wait(for: \.label, toEqual: pausedLabel, timeout: 5))

            // Both swipe directions preserve active playback state too.
            play.tap()
            XCTAssertTrue(play.wait(for: \.label, toEqual: playingLabel, timeout: 5))
            artwork.swipeLeft()
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCTAssertTrue(play.wait(for: \.label, toEqual: playingLabel, timeout: 5))
            lyrics.swipeRight()
            XCTAssertTrue(lyrics.waitForNonExistence(timeout: 5))
            XCTAssertTrue(play.wait(for: \.label, toEqual: playingLabel, timeout: 5))
            play.tap()
            XCTAssertTrue(play.wait(for: \.label, toEqual: pausedLabel, timeout: 5))
            slider.adjust(toNormalizedSliderPosition: 0.35)
            XCTAssertFalse(lyrics.exists)
            XCTAssertTrue(artwork.isHittable)
            pausedTimeBeforeQueue = elapsed.label
        }

        app.buttons["playback.queue.open"].tap()
        let current = app.buttons["playback.queue.current"]
        XCTAssertTrue(current.waitForExistence(timeout: 6))
        XCTAssertTrue(current.isHittable)
        XCTAssertTrue(current.label.contains("长标题"))
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCTAssertTrue(app.buttons["audio.player.airplay_quick"].isHittable)
            XCTAssertTrue(app.buttons["audio.player.more_menu"].isHittable)
        }
        capture("audio queue at current track")
        app.buttons["audio.player.queue.close"].tap()
        XCTAssertTrue(artwork.isHittable)
        XCTAssertEqual(elapsed.label, pausedTimeBeforeQueue)
        if UIDevice.current.userInterfaceIdiom == .pad {
            let quickAirPlay = app.buttons["audio.player.airplay_quick"]
            let moreMenu = app.buttons["audio.player.more_menu"]
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertTrue(moreMenu.isHittable)

            // 1. Paused queue rotation: landscapeRight -> portrait -> landscapeRight must retain queue sidebar, selected toggle, and paused time.
            let playMidYBeforeQueue = play.frame.midY
            app.buttons["playback.queue.open"].tap()
            XCTAssertTrue(current.waitForExistence(timeout: 6))
            XCTAssertTrue(app.buttons["playback.queue.open"].isSelected)
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(current.waitForExistence(timeout: 6))
            XCTAssertEqual(elapsed.label, heldTime)
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertTrue(current.waitForExistence(timeout: 6))
            XCTAssertTrue(app.buttons["playback.queue.open"].isSelected)
            XCTAssertEqual(elapsed.label, heldTime)
            XCTAssertEqual(play.frame.midY, playMidYBeforeQueue, accuracy: 2)
            app.buttons["audio.player.queue.close"].tap()
            XCTAssertTrue(current.waitForNonExistence(timeout: 5))
            XCTAssertFalse(app.buttons["playback.queue.open"].isSelected)

            // 2. Playing queue rotation: resume playback, open queue in landscape -> portrait -> landscapeRight without closing.
            play.tap()
            XCTAssertTrue(play.wait(for: \.label, toEqual: playingLabel, timeout: 5))
            app.buttons["playback.queue.open"].tap()
            XCTAssertTrue(current.waitForExistence(timeout: 6))
            XCTAssertTrue(app.buttons["playback.queue.open"].isSelected)
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(current.waitForExistence(timeout: 6))
            XCUIDevice.shared.orientation = .landscapeRight
            XCTAssertTrue(current.waitForExistence(timeout: 6))
            XCTAssertTrue(app.buttons["playback.queue.open"].isSelected)
            XCTAssertTrue(play.wait(for: \.label, toEqual: playingLabel, timeout: 5))
            XCTAssertEqual(play.frame.midY, playMidYBeforeQueue, accuracy: 2)

            // 3. Explicit user dismissal in portrait clears queue state and keeps it closed on rotation back to landscape.
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(current.waitForExistence(timeout: 6))
            app.buttons["audio.player.queue.close"].tap()
            XCTAssertTrue(current.waitForNonExistence(timeout: 5))
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertTrue(artwork.waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["playback.queue.open"].isSelected)
            play.tap()
            XCTAssertTrue(play.wait(for: \.label, toEqual: pausedLabel, timeout: 5))
            let pausedAfterQueueCheck = elapsed.label

            // 4. More -> Audio Output row must be discoverable/hittable inside the medium sheet without failing to open system output.
            moreMenu.tap()
            let outputRow = app.buttons["audio.player.more.output"]
            XCTAssertTrue(outputRow.waitForExistence(timeout: 5))
            XCTAssertTrue(outputRow.isHittable)
            outputRow.tap()
            let outputPicker = app.buttons["audio.player.airplay"]
            XCTAssertTrue(outputPicker.waitForExistence(timeout: 5))
            XCTAssertTrue(outputPicker.isHittable)
            app.buttons["audio.player.output.close"].tap()
            XCTAssertTrue(play.waitForExistence(timeout: 5))

            // 5. Confirm lyrics state, quick AirPlay, and more menu survive rotation between landscape and portrait.
            app.buttons["audio.player.lyrics_toggle"].tap()
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["audio.player.cover_tab"].waitForExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.waitForExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertTrue(moreMenu.isHittable)
            XCTAssertEqual(elapsed.label, pausedAfterQueueCheck)
            capture("audio now playing iPad portrait")

            XCUIDevice.shared.orientation = .landscapeRight
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.waitForExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertTrue(moreMenu.isHittable)
            XCTAssertEqual(elapsed.label, pausedAfterQueueCheck)
            app.buttons["audio.player.lyrics_toggle"].tap()
            XCTAssertTrue(lyrics.waitForNonExistence(timeout: 5))
            XCTAssertTrue(artwork.waitForExistence(timeout: 5))
            XCTAssertTrue(quickAirPlay.isHittable)
            XCTAssertTrue(moreMenu.isHittable)
        }
        let expectedResumeTime = elapsed.label
        app.buttons["audio.player.minimize"].tap()
        app.buttons["audio.offline.expand"].tap()
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        XCTAssertEqual(elapsed.label, expectedResumeTime)
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        XCTAssertEqual(elapsed.label, expectedResumeTime)
        app.buttons["playback.queue.next"].tap()
        XCTAssertTrue(app.staticTexts["audio.player.track_title"].wait(for: \.label, toEqual: "合成曲目 6", timeout: 8))
    }

    func testAudioNowPlayingSingleTrackWithoutArtworkOrSeek() {
        let app = launch("audio-now-playing", extra: ["--audio-single", "--audio-unseekable"])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["audio.player.play_pause"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["playback.queue.previous"].exists)
        XCTAssertFalse(app.buttons["playback.queue.next"].exists)
        XCTAssertFalse(app.sliders["audio.player.progress"].isEnabled)
        XCTAssertFalse(app.images["audio.player.album_cover"].exists)
        capture("audio single track fallback")
    }

    func testAudioNowPlayingOutputUsesLocalizedLabels() {
        continueAfterFailure = false
        let app = launch("audio-now-playing", extra: ["--audio-single", "-AppleLanguages", "(zh-Hans)"])
        defer { app.terminate() }
        let play = app.buttons["audio.player.play_pause"]
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 8))
        play.tap()
        XCTAssertTrue(play.wait(for: \.label, toEqual: "播放", timeout: 5))
        let menu = app.buttons["audio.player.more_menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 8))
        menu.tap()
        let output = app.buttons["音频输出"].firstMatch
        XCTAssertTrue(output.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["player.airplay"].exists)
        output.tap()
        XCTAssertTrue(app.staticTexts["音频输出"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["player.airplay"].exists)
        capture("localized audio output")
        app.buttons["audio.player.output.close"].tap()
        XCTAssertTrue(app.buttons["audio.player.play_pause"].isHittable)
    }

    func testAudioNowPlayingYequLayoutAndLargeTextSnapshots() throws {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let prefix = isPad ? "ipad" : "iphone"
        let shotDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("yequ_player_shots", isDirectory: true)
        try FileManager.default.createDirectory(at: shotDir, withIntermediateDirectories: true)
        print("YEQU_UI_SHOT_DIR=\(shotDir.path)")

        func saveShot(_ filename: String) {
            let png = XCUIScreen.main.screenshot().pngRepresentation
            try? png.write(to: shotDir.appendingPathComponent(filename))
            capture(filename)
        }

        let app = launch("audio-now-playing", extra: ["--audio-yequ"])
        defer { app.terminate() }

        let play = app.buttons["audio.player.play_pause"]
        let slider = app.sliders["audio.player.progress"]
        let artwork = app.buttons["audio.player.artwork_toggle"]
        let quickAirPlay = app.buttons["audio.player.airplay_quick"]
        let moreMenu = app.buttons["audio.player.more_menu"]
        let queueButton = app.buttons["playback.queue.open"]
        let playlistButton = app.buttons["audio.player.quick_playlist_button"]
        let titleText = app.staticTexts["audio.player.track_title"]
        let favoriteButton = app.buttons["audio.player.favorite_button"]

        XCTAssertTrue(play.waitForExistence(timeout: 8))
        XCTAssertTrue(titleText.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertEqual(titleText.label, "夜曲")
        XCTAssertTrue(quickAirPlay.isHittable)
        XCTAssertTrue(moreMenu.isHittable)
        XCTAssertTrue(queueButton.isHittable)
        XCTAssertTrue(playlistButton.isHittable)
        XCTAssertTrue(queueButton.label.contains("播放队列"))
        XCTAssertTrue(playlistButton.label.contains("加入歌单"))
        XCTAssertFalse(playlistButton.frame.intersects(queueButton.frame))
        XCTAssertLessThanOrEqual(quickAirPlay.frame.maxX, moreMenu.frame.minX + 2)

        if !isPad {
            let coverTab = app.buttons["audio.player.cover_tab"]
            let lyricsTab = app.buttons["audio.player.lyrics_tab"]
            let switcher = app.descendants(matching: .any)["audio.player.stage_switcher"].firstMatch
            XCTAssertTrue(switcher.waitForExistence(timeout: 5))
            XCTAssertEqual(switcher.frame.midX, app.frame.midX, accuracy: 8)
            XCTAssertLessThanOrEqual(switcher.frame.maxY, artwork.frame.minY + 2)
            XCTAssertLessThan(quickAirPlay.frame.maxY, switcher.frame.minY + 2)
            XCTAssertLessThan(queueButton.frame.maxY, switcher.frame.minY + 2)
            XCTAssertGreaterThan(queueButton.frame.midX, app.frame.midX)
            XCTAssertLessThanOrEqual(queueButton.frame.maxX, quickAirPlay.frame.minX + 2)
            XCTAssertGreaterThanOrEqual(artwork.frame.width, 338, "Cover must not shrink to make room")
            saveShot("\(prefix)_yequ_cover.png")

            let switcherY = coverTab.frame.midY
            let sliderY = slider.frame.midY
            let playY = play.frame.midY
            lyricsTab.tap()
            let lyrics = app.scrollViews["audio.player.lyrics_scroll"]
            XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            XCTAssertEqual(coverTab.frame.midY, switcherY, accuracy: 2)
            XCTAssertEqual(slider.frame.midY, sliderY, accuracy: 2)
            XCTAssertEqual(play.frame.midY, playY, accuracy: 2)
            let sampleLine = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "夜曲")).firstMatch
            XCTAssertTrue(sampleLine.waitForExistence(timeout: 5))
            saveShot("\(prefix)_yequ_lyrics.png")

            queueButton.tap()
            XCTAssertTrue(app.buttons["playback.queue.current"].waitForExistence(timeout: 6))
            saveShot("\(prefix)_yequ_queue.png")
            app.buttons["audio.player.queue.close"].tap()
            XCTAssertTrue(artwork.waitForExistence(timeout: 5))
            app.terminate()

            // Verify narrow portrait + accessibility2 large Dynamic Type without overlaps or cover shrinking.
            let largeApp = launch("audio-now-playing", extra: ["--audio-yequ", "--offline-ui-text-size", "large"])
            defer { largeApp.terminate() }
            let lArtwork = largeApp.buttons["audio.player.artwork_toggle"]
            let lPlay = largeApp.buttons["audio.player.play_pause"]
            let lSlider = largeApp.sliders["audio.player.progress"]
            let lAirPlay = largeApp.buttons["audio.player.airplay_quick"]
            let lMore = largeApp.buttons["audio.player.more_menu"]
            let lQueue = largeApp.buttons["playback.queue.open"]
            let lPlaylist = largeApp.buttons["audio.player.quick_playlist_button"]
            let lFav = largeApp.buttons["audio.player.favorite_button"]
            let lTitle = largeApp.staticTexts["audio.player.track_title"]
            let lSwitcher = largeApp.descendants(matching: .any)["audio.player.stage_switcher"].firstMatch
            XCTAssertTrue(lPlay.waitForExistence(timeout: 8))
            Thread.sleep(forTimeInterval: 0.6)
            XCTAssertTrue(lArtwork.isHittable)
            XCTAssertGreaterThanOrEqual(lArtwork.frame.width, 338, "Large text must not shrink cover on 390pt iPhone")
            XCTAssertTrue(lAirPlay.isHittable)
            XCTAssertTrue(lMore.isHittable)
            XCTAssertTrue(lQueue.isHittable)
            XCTAssertTrue(lPlaylist.isHittable)
            XCTAssertFalse(lAirPlay.frame.intersects(lMore.frame))
            XCTAssertFalse(lQueue.frame.intersects(lAirPlay.frame))
            XCTAssertLessThan(lQueue.frame.maxY, lSwitcher.frame.minY + 2)
            XCTAssertFalse(lAirPlay.frame.intersects(lSwitcher.frame))
            XCTAssertFalse(lSwitcher.frame.intersects(lArtwork.frame))
            XCTAssertFalse(lArtwork.frame.intersects(lTitle.frame))
            XCTAssertFalse(lTitle.frame.intersects(lFav.frame))
            XCTAssertFalse(lFav.frame.intersects(lPlaylist.frame))
            XCTAssertFalse(lSlider.frame.intersects(lPlay.frame))
            XCTAssertFalse(lPlay.frame.intersects(lQueue.frame))
            XCTAssertTrue(lPlay.isHittable)
            XCTAssertLessThanOrEqual(lPlay.frame.maxY, largeApp.frame.maxY)
            XCTAssertLessThanOrEqual(abs(lPlay.frame.maxY - lSlider.frame.maxY), 120)
            saveShot("iphone_yequ_large_text.png")
        } else {
            saveShot("\(prefix)_yequ_cover.png")
            app.buttons["audio.player.lyrics_toggle"].tap()
            XCTAssertTrue(app.scrollViews["audio.player.lyrics_scroll"].waitForExistence(timeout: 5))
            saveShot("\(prefix)_yequ_lyrics.png")
            queueButton.tap()
            XCTAssertTrue(app.buttons["playback.queue.current"].waitForExistence(timeout: 6))
            saveShot("\(prefix)_yequ_queue.png")
        }
        _ = favoriteButton
    }

    func testAudioQueueEditKeepsDurationColumnAndCurrentTrack() throws {
        continueAfterFailure = false
        let app = launch("audio-now-playing", extra: ["-AppleLanguages", "(zh-Hans)"])
        defer { app.terminate() }
        let play = app.buttons["audio.player.play_pause"]
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 8))
        play.tap()
        XCTAssertTrue(play.wait(for: \.label, toEqual: "播放", timeout: 5))
        let elapsed = app.staticTexts["audio.player.elapsed"].label
        app.buttons["playback.queue.open"].tap()
        let current = app.buttons["playback.queue.current"]
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        let durationReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            current.value as? String == "01:30"
        }, object: current)
        XCTAssertEqual(XCTWaiter.wait(for: [durationReady], timeout: 5), .completed)
        let title = current.label
        let right = current.frame.maxX
        func durationRightEdge() throws -> Int {
            let screen = XCUIScreen.main.screenshot().image
            let x = right - 126
            let width = 83
            let height = 22
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let strip = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { _ in
                screen.draw(at: CGPoint(x: -x, y: -current.frame.midY + CGFloat(height / 2)))
            }
            let cgImage = try XCTUnwrap(strip.cgImage)
            var rgba = [UInt8](repeating: 0, count: width * height * 4)
            rgba.withUnsafeMutableBytes { buffer in
                CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?
                    .draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            return try XCTUnwrap((0..<width).last { column in
                (0..<height).contains { row in
                    let p = (row * width + column) * 4
                    return rgba[p] > 105 && rgba[p + 1] > 105 && rgba[p + 2] > 105
                }
            }, "The time glyphs must be visible in the assigned column")
        }
        let edit = app.buttons["audio.player.queue.edit"]
        XCTAssertTrue(edit.wait(for: \.label, toEqual: "编辑", timeout: 5))
        let before = try durationRightEdge()
        capture("Audio queue before edit")
        edit.tap()
        XCTAssertTrue(edit.wait(for: \.label, toEqual: "完成", timeout: 5), app.debugDescription)
        XCTAssertEqual(try durationRightEdge(), before, accuracy: 1)
        XCTAssertEqual(current.label, title)
        capture("Audio queue editing")
        edit.tap()
        XCTAssertTrue(edit.wait(for: \.label, toEqual: "编辑", timeout: 5))
        XCTAssertEqual(try durationRightEdge(), before, accuracy: 1)
        app.buttons["audio.player.queue.close"].tap()
        XCTAssertTrue(play.isHittable)
        XCTAssertEqual(app.staticTexts["audio.player.elapsed"].label, elapsed)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testWebDAVDirectoryDiagnosticRequiresExplicitConfirmation() {
        continueAfterFailure = false
        let app = launch("wall-webdav-artwork", extra: ["--offline-artwork-diagnostic", "--offline-ui-appearance", "dark"])
        defer { app.terminate() }
        let movieLibrary = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@", "network.debug.artwork.library", "合成电影库")).firstMatch
        XCTAssertTrue(movieLibrary.waitForExistence(timeout: 6))
        movieLibrary.tap()
        let query = app.textFields["network.debug.artwork.query"]
        XCTAssertTrue(query.waitForExistence(timeout: 6))
        query.tap(); query.typeText("m")
        // The filename includes the MP4 extension, so no system Chinese keyboard is needed.
        let target = app.buttons["network.debug.artwork.target"]
        XCTAssertTrue(target.waitForExistence(timeout: 6))
        target.tap()
        let confirm = app.buttons["network.debug.artwork.confirm"]
        let listing = app.staticTexts["network.debug.artwork.listing"]
        XCTAssertTrue(confirm.isHittable)
        XCTAssertFalse(listing.exists)
        confirm.tap()
        XCTAssertTrue(listing.waitForExistence(timeout: 6))
        XCTAssertTrue(listing.label.contains("2"))
        let poster = app.images["network.debug.artwork.preview.poster"]
        let backdrop = app.images["network.debug.artwork.preview.backdrop"]
        XCTAssertTrue(poster.waitForExistence(timeout: 5))
        if !backdrop.isHittable { app.swipeUp() }
        XCTAssertTrue(backdrop.waitForExistence(timeout: 5))
        capture("read-only WebDAV previews")
    }

    func testAudioStationDiscoveryUsesNativeScrollAndShortDragDoesNotOpen() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("audio-station-scroll", extra: ["--offline-audio-short-portrait"])
        defer { app.terminate() }
        let scroll = app.scrollViews["audiostation.home.scroll"]
        let albumsCat = app.descendants(matching: .any)["audiostation.home.category.albums"].firstMatch
        let foldersCat = app.descendants(matching: .any)["audiostation.home.category.folders"].firstMatch
        let allAlbumsRow = app.buttons["audiostation.home.albums.all"]
        let discoveryHeading = app.staticTexts["发现"]
        let shelf = app.collectionViews["audio.discovery.shelf"]
        let first = app.descendants(matching: .any)["audio.discovery.album.合成歌手|合成发现红|0"].firstMatch
        let next = app.descendants(matching: .any)["audio.discovery.album.合成歌手|合成发现绿|0"].firstMatch
        XCTAssertTrue(allAlbumsRow.waitForExistence(timeout: 8))
        XCTAssertTrue(albumsCat.isHittable)
        XCTAssertTrue(foldersCat.exists)
        XCTAssertFalse(app.buttons["audiostation.home.collection"].exists, "Duplicate collection hub must not exist")
        XCTAssertLessThan(albumsCat.frame.maxY, allAlbumsRow.frame.minY)
        XCTAssertLessThan(allAlbumsRow.frame.minY, discoveryHeading.frame.minY)
        XCTAssertFalse(app.buttons["换一批"].exists)
        capture("Native Audio Station home")

        // Verify "真实专辑 -> 全部" opens full album list directly without detouring through 曲库.
        allAlbumsRow.tap()
        XCTAssertTrue(app.navigationBars["专辑"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.descendants(matching: .any)["audiostation.category.album.JAY"].exists || app.descendants(matching: .any)["audiostation.category.album.合成发现红"].exists)
        capture("Audio Station direct all albums view")
        app.navigationBars["专辑"].buttons.firstMatch.tap()
        XCTAssertTrue(allAlbumsRow.waitForExistence(timeout: 6))

        for _ in 0..<3 where !shelf.isHittable || shelf.frame.isEmpty || shelf.frame.maxY > scroll.frame.maxY {
            let edge = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.72))
            drag(from: edge, to: edge.withOffset(CGVector(dx: 0, dy: -180)))
        }
        XCTAssertTrue(shelf.isHittable)
        if !first.isHittable { shelf.swipeRight(velocity: .fast) }
        for _ in 0..<5 where !first.isHittable { shelf.swipeLeft(velocity: .fast) }
        XCTAssertTrue(first.isHittable)
        XCTAssertFalse(first.isSelected)
        assertDiscoveryColor(first, in: app, expected: 0)

        func pan(_ dx: CGFloat) {
            let start = first.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.35))
            let velocity: XCUIGestureVelocity = abs(dx) == 18 ? .init(rawValue: 48) : .slow
            start.press(forDuration: 0.03, thenDragTo: start.withOffset(CGVector(dx: dx, dy: 0)),
                        withVelocity: velocity, thenHoldForDuration: 0)
        }

        let y = homeOffset(app)
        for distance: CGFloat in [-16, -18, 18, -24] {
            pan(distance)
            XCTAssertFalse(app.navigationBars["合成发现红"].exists)
            XCTAssertFalse(app.navigationBars["合成发现绿"].exists)
        }

        // Fast flick and immediate reverse flick during deceleration must scroll cleanly without opening detail.
        shelf.swipeLeft(velocity: .fast)
        shelf.swipeRight(velocity: .fast)
        XCTAssertTrue(scroll.isHittable)
        XCTAssertEqual(homeOffset(app), y, accuracy: 6)
        XCTAssertFalse(app.navigationBars["合成发现红"].exists)
        XCTAssertFalse(app.navigationBars["合成发现绿"].exists)

        for _ in 0..<6 where !first.isHittable { shelf.swipeRight(velocity: .fast) }
        if !first.isHittable { shelf.swipeLeft(velocity: .fast) }
        XCTAssertTrue(first.isHittable)
        assertDiscoveryColor(first, in: app, expected: 0)
        if next.exists { assertDiscoveryColor(next, in: app, expected: 1) }

        let start = first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48))
        drag(from: start, to: start.withOffset(CGVector(dx: 0, dy: -130)))
        XCTAssertLessThan(homeOffset(app), y - 35)
        XCTAssertFalse(app.navigationBars["合成发现红"].exists)
        _ = returnToTop(app)
        if !first.isHittable { scroll.swipeUp() }
        first.tap()
        XCTAssertTrue(app.navigationBars["合成发现红"].waitForExistence(timeout: 5))
        let artwork = app.descendants(matching: .any)["audiostation.album.detail.cover"].firstMatch
        XCTAssertTrue(artwork.waitForExistence(timeout: 5))
        assertDiscoveryColor(artwork, in: app, expected: 0)
        capture("Native Audio Station album artwork")
    }

    func testAudioStation404AlbumUsesPlayedArtworkOnCardsAndReopensFromDisk() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let album = "合成回填专辑"
        let run = UUID().uuidString
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "audio-station-scroll"]
        app.launchEnvironment["NASTART_OFFLINE_PLAYED_ARTWORK"] = run
        app.launch()
        defer { app.terminate() }

        let card = app.descendants(matching: .any)["audio.discovery.album.|" + album + "|0"].firstMatch
        let detail = app.descendants(matching: .any)["audiostation.album.detail.cover"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        assertDiscoveryColor(card, in: app, expected: 2, present: false)
        card.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 8))
        assertDiscoveryColor(detail, in: app, expected: 2, present: false, requireHittable: false)
        let track = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "合成回填曲目")).firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 8))
        track.tap()
        let artwork = app.buttons["audio.player.artwork_toggle"]
        XCTAssertTrue(artwork.waitForExistence(timeout: 8))
        assertDiscoveryColor(artwork, in: app, expected: 2)
        let elapsed = app.staticTexts["audio.player.elapsed"]
        let advanced = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            elapsed.exists && elapsed.label.split(separator: ":").compactMap { Int($0) }.contains { $0 > 0 }
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advanced], timeout: 8), .completed)
        app.buttons["audio.player.minimize"].tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 8))
        assertDiscoveryColor(detail, in: app, expected: 2, requireHittable: false)
        capture("Audio Station recovered artwork in the album")

        app.navigationBars[album].buttons.firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        let homeScroll = app.scrollViews["audiostation.home.scroll"]
        if card.frame.minY + card.frame.height * 0.30 > app.frame.height - 170 {
            let edge = homeScroll.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.70))
            drag(from: edge, to: edge.withOffset(CGVector(dx: 0, dy: -180)))
        }
        assertDiscoveryColor(card, in: app, expected: 2)
        let allAlbums = app.buttons["audiostation.home.albums.all"]
        if !allAlbums.isHittable {
            _ = returnToTop(app)
        }
        allAlbums.tap()
        let catalog = app.descendants(matching: .any)["audiostation.category.album." + album].firstMatch
        XCTAssertTrue(catalog.waitForExistence(timeout: 8))
        assertDiscoveryColor(catalog, in: app, expected: 2, requireHittable: false)
        capture("Audio Station recovered artwork in the catalog")

        app.terminate()
        app.launch()
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 8))
        assertDiscoveryColor(detail, in: app, expected: 2, requireHittable: false)
        XCTAssertFalse(app.buttons["audio.player.play_pause"].exists)
        capture("Audio Station artwork after restarting the app")
    }

    func testAudioStationSongActionsOnTrackRowAndPlayerMore() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let album = "合成回填专辑"
        let run = UUID().uuidString
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "audio-station-scroll", "--offline-audio-song-actions"]
        app.launchEnvironment["NASTART_OFFLINE_PLAYED_ARTWORK"] = run
        app.launch()
        defer { app.terminate() }

        let card = app.descendants(matching: .any)["audio.discovery.album.|" + album + "|0"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()

        let menuButton = app.buttons["audiostation.song.menu.fixture-member"].firstMatch
        XCTAssertTrue(menuButton.waitForExistence(timeout: 8))
        menuButton.tap()

        let favItem = app.buttons["喜欢（仅本机收藏）"].firstMatch
        let addPlaylistItem = app.buttons["加入歌单…"].firstMatch
        XCTAssertTrue(favItem.waitForExistence(timeout: 5))
        XCTAssertTrue(addPlaylistItem.exists)
        favItem.tap()

        XCTAssertTrue(app.images["已加入本机收藏"].waitForExistence(timeout: 5))

        menuButton.tap()
        XCTAssertTrue(app.buttons["取消喜欢（本机收藏）"].waitForExistence(timeout: 5))
        app.buttons["加入歌单…"].firstMatch.tap()

        let editableTarget = app.buttons["audiostation.playlist.picker.target.personal-1"]
        XCTAssertTrue(editableTarget.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["audiostation.playlist.picker.target.readonly-1"].exists)
        XCTAssertFalse(app.buttons["audiostation.playlist.picker.target.shared"].exists)

        editableTarget.tap()
        let status = app.staticTexts["audiostation.playlist.picker.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 6))
        XCTAssertTrue(status.label.contains("当前 2 首"), status.label)
        capture("iOS track row playlist picker")

        editableTarget.tap()
        let dupExpectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            status.exists && status.label.contains("未重复写入")
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [dupExpectation], timeout: 6), .completed)

        app.buttons["audiostation.playlist.picker.done"].tap()

        let track = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "合成回填曲目")).firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 6))
        track.tap()

        let moreButton = app.buttons["audio.player.more_menu"]
        XCTAssertTrue(moreButton.waitForExistence(timeout: 8))
        moreButton.tap()

        let playerFav = app.buttons["audio.player.more.favorite"]
        XCTAssertTrue(playerFav.waitForExistence(timeout: 6))
        XCTAssertTrue(playerFav.label.contains("取消喜欢"), playerFav.label)
        playerFav.tap()
        let unlikedExpectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            playerFav.exists && playerFav.label.contains("仅本机收藏")
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [unlikedExpectation], timeout: 5), .completed)

        app.buttons["audio.player.more.add_to_playlist"].tap()
        let playerEditableTarget = app.buttons["audio.player.playlist.target.personal-1"]
        XCTAssertTrue(playerEditableTarget.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["audio.player.playlist.target.readonly-1"].exists)
        playerEditableTarget.tap()
        let playerStatus = app.staticTexts["audio.player.playlist.status"]
        XCTAssertTrue(playerStatus.waitForExistence(timeout: 6))
        XCTAssertTrue(playerStatus.label.contains("未重复写入"), playerStatus.label)
        capture("iOS player more song actions")

        app.terminate()

        // Verify read-only account cleanly disables playlist editing instead of failing silently.
        app.launchArguments = [
            "--offline-ui", "audio-station-scroll",
            "--offline-audio-song-actions",
            "--offline-audio-readonly-playlist",
        ]
        app.launch()
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()
        XCTAssertTrue(menuButton.waitForExistence(timeout: 8))
        menuButton.tap()
        app.buttons["加入歌单…"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["audiostation.playlist.picker.readonly"].waitForExistence(timeout: 6))
    }

    func testAudioMainStageQuickControlsAndFavoriteAction() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let album = "合成回填专辑"
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "audio-station-scroll", "--offline-audio-song-actions"]
        app.launchEnvironment["NASTART_OFFLINE_PLAYED_ARTWORK"] = UUID().uuidString
        app.launch()
        defer { app.terminate() }

        let card = app.descendants(matching: .any)["audio.discovery.album.|" + album + "|0"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()

        let track = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "合成回填曲目")).firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 6))
        track.tap()

        let favButton = app.buttons["audio.player.favorite_button"]
        let playlistButton = app.buttons["audio.player.quick_playlist_button"]
        let repeatButton = app.buttons["playback.queue.repeat"]
        let shuffleButton = app.buttons["audio.player.shuffle"]
        XCTAssertTrue(favButton.waitForExistence(timeout: 8))
        XCTAssertTrue(favButton.isHittable)
        XCTAssertTrue(playlistButton.exists)
        XCTAssertTrue(repeatButton.exists)
        XCTAssertTrue(shuffleButton.exists)

        favButton.tap()
        let notice = app.staticTexts["audio.player.action_notice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        XCTAssertTrue(notice.label.contains("本机收藏"), notice.label)
        XCTAssertTrue(favButton.isSelected)

        repeatButton.tap()
        XCTAssertTrue(repeatButton.isHittable)

        playlistButton.tap()
        let directTarget = app.buttons["audio.player.playlist.target.personal-1"]
        XCTAssertTrue(directTarget.waitForExistence(timeout: 6))
        app.terminate()

        let multiApp = launch("audio-now-playing", extra: ["-AppleLanguages", "(zh-Hans)"])
        defer { multiApp.terminate() }
        let shuffle = multiApp.buttons["audio.player.shuffle"]
        XCTAssertTrue(shuffle.waitForExistence(timeout: 8))
        XCTAssertTrue(shuffle.isEnabled)
        shuffle.tap()
        XCTAssertTrue(shuffle.isSelected)
        let rep = multiApp.buttons["playback.queue.repeat"]
        XCTAssertTrue(rep.isEnabled)
        rep.tap()
        XCTAssertEqual(rep.value as? String, "全部循环")
    }

    private func assertDiscoveryColor(_ element: XCUIElement, in app: XCUIApplication, expected: Int,
                                      present: Bool = true, requireHittable: Bool = true) {
        let matches = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard element.exists, !requireHittable || element.isHittable else { return false }
            let target = element.frame
            let screenFrame = app.frame
            let sample = CGPoint(x: target.midX, y: target.minY + target.height * 0.30)
            guard !target.isEmpty, !screenFrame.isEmpty, screenFrame.contains(sample) else { return false }
            // A reused UICollectionView cell can be hittable yet refuse an element screenshot.
            let image = XCUIScreen.main.screenshot().image
            let x = (sample.x - screenFrame.minX) * image.size.width / screenFrame.width
            let y = (sample.y - screenFrame.minY) * image.size.height / screenFrame.height
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let center = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1), format: format).image { _ in
                image.draw(at: CGPoint(x: -x, y: -y))
            }
            guard let pixel = center.cgImage else { return false }
            var rgba = [UInt8](repeating: 0, count: 4)
            rgba.withUnsafeMutableBytes { buffer in
                CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?
                    .draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            }
            let hasColor = (0..<3).filter { $0 != expected }.allSatisfy { Int(rgba[expected]) > Int(rgba[$0]) + 60 }
            return hasColor == present
        }, object: element)
        let result = XCTWaiter.wait(for: [matches], timeout: 6)
        if result != .completed { capture("Artwork pixel mismatch") }
        XCTAssertEqual(result, .completed, "Artwork must follow the named album (target \(element.frame), application frame \(app.frame))")
    }

    func testAudioStationLargeTypeKeepsLibraryOrderAndClearEntry() {
        continueAfterFailure = false
        let app = launch("audio-station-scroll", extra: ["--offline-ui-text-size", "large"])
        defer { app.terminate() }
        let search = app.buttons["audiostation.home.search.button"]
        let albums = app.buttons["audiostation.home.albums.all"]
        let discover = app.staticTexts["发现"]
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        XCTAssertTrue(albums.waitForExistence(timeout: 8))
        XCTAssertEqual(search.label, "搜索歌曲、歌手或专辑")
        // Search takes the full row on accessibility sizes instead of sharing with "专辑漫游".
        XCTAssertGreaterThanOrEqual(search.frame.width, app.frame.width - 48)

        let albumsCat = app.descendants(matching: .any)["audiostation.home.category.albums"].firstMatch
        let songsCat = app.descendants(matching: .any)["audiostation.home.category.songs"].firstMatch
        let foldersCat = app.descendants(matching: .any)["audiostation.home.category.folders"].firstMatch
        XCTAssertTrue(albumsCat.isHittable)
        XCTAssertTrue(songsCat.isHittable)
        XCTAssertTrue(foldersCat.exists)
        XCTAssertGreaterThan(albumsCat.frame.height, 40)
        // Strict reading order: Search -> Categories -> Folders -> Real Albums -> Discovery.
        XCTAssertLessThan(search.frame.maxY, albumsCat.frame.minY)
        XCTAssertLessThan(albumsCat.frame.maxY, foldersCat.frame.minY)
        XCTAssertLessThan(foldersCat.frame.maxY, albums.frame.minY)
        XCTAssertLessThan(albums.frame.minY, discover.frame.minY)
        XCTAssertTrue(app.descendants(matching: .any)["audiostation.home.album.合成歌手|合成专辑 1|0"].firstMatch.isHittable
            || app.descendants(matching: .any)["audio.discovery.album.合成歌手|合成专辑 1|0"].firstMatch.isHittable)

        if UIDevice.current.userInterfaceIdiom == .phone {
            let tabBar = app.tabBars.firstMatch
            XCTAssertTrue(tabBar.exists)
            XCTAssertGreaterThanOrEqual(tabBar.frame.height, 44)
            XCTAssertLessThanOrEqual(tabBar.frame.maxY, app.frame.maxY + 2)
        }
        capture("Native Audio Station large text")

        // Inline search field also opens cleanly without squeezing the prompt or Cancel button.
        let scroll = app.scrollViews["audiostation.home.scroll"]
        let roam = app.buttons["audiostation.home.roam"]
        // Moved "专辑漫游" lives in the "发现" shelf header below Real Albums, never beside Search.
        XCTAssertTrue(roam.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(roam.frame.minY, albums.frame.maxY)
        for _ in 0..<3 where !roam.isHittable || roam.frame.maxY > app.frame.maxY - 90 {
            dragHomeBody(scroll)
        }
        XCTAssertTrue(roam.isHittable)
        capture("Native Audio Station large text discovery roam")
    }

    func testAudioStationStandardTextKeepsCompactInlineSearchAndRoam() {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return }
        continueAfterFailure = false
        let app = launch("audio-station-scroll")
        defer { app.terminate() }
        let search = app.buttons["audiostation.home.search.button"]
        let roam = app.buttons["audiostation.home.roam"]
        let albums = app.buttons["audiostation.home.albums.all"]
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        XCTAssertTrue(roam.waitForExistence(timeout: 8))
        XCTAssertTrue(albums.waitForExistence(timeout: 8))
        XCTAssertEqual(search.label, "搜索歌曲、歌手或专辑")
        XCTAssertEqual(search.frame.midY, roam.frame.midY, accuracy: 6)
        XCTAssertLessThan(search.frame.maxX, roam.frame.minX)
        capture("Native Audio Station standard text")
    }

    func testAudioStationHomeDragsFromBodyAndDiscovery() {
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        let app = launch("audio-station-scroll", extra: ["--offline-audio-short-portrait"])
        defer { app.terminate() }
        checkHomeDrags(app)
    }

    func testAudioStationTabletOrientationAndSidebar() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("iPad layout") }
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch("audio-station-scroll", extra: ["--offline-audio-short-portrait"])
        defer { app.terminate() }
        XCUIDevice.shared.orientation = .landscapeLeft
        let landscape = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.width > app.frame.height }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [landscape], timeout: 6), .completed)
        let sidebar = app.buttons.matching(NSPredicate(format: "identifier ==[c] %@", "ToggleSidebar")).firstMatch
        XCTAssertTrue(sidebar.waitForExistence(timeout: 8))
        let header = app.buttons["audiostation.home.albums.all"]
        XCTAssertTrue(header.waitForExistence(timeout: 8))
        let albumCards = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@",
            "audiostation.home.album."))
        XCTAssertGreaterThanOrEqual(albumCards.allElementsBoundByIndex.filter(\.isHittable).count, 3)
        capture("Native Audio Station iPad landscape")
        let initial = (sidebar.identifier, header.frame.minX)
        sidebar.tap()
        checkHomeDrags(app)
        let toggled = (sidebar.identifier, header.frame.minX)
        XCTAssertTrue(initial.0 != toggled.0 || abs(initial.1 - toggled.1) > 80,
            "Sidebar states: \(initial) → \(toggled)")
        sidebar.tap()
        checkHomeDrags(app)
    }

    func testAudioStationTabletPortraitWithOverflow() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("iPad layout") }
        XCUIDevice.shared.orientation = .portrait
        let app = launch("audio-station-scroll", extra: ["--offline-audio-short-portrait"])
        defer { app.terminate() }
        let portrait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.height > app.frame.width }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [portrait], timeout: 6), .completed)
        checkHomeDrags(app)
    }

    func testAudioStationFiveCollectionRoutesReturnHome() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("audio-station-scroll")
        defer { app.terminate() }
        let home = app.scrollViews["audiostation.home.scroll"]
        let routes = [
            ("albums", "专辑"), ("songs", "歌曲"), ("artists", "艺术家"), ("playlists", "播放列表"), ("folders", "文件夹")
        ]

        for (route, title) in routes {
            XCTAssertTrue(home.waitForExistence(timeout: 8))
            let row = app.descendants(matching: .any)["audiostation.home.category." + route].firstMatch
            XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 6))
            let started = ProcessInfo.processInfo.systemUptime
            row.tap()
            let category = app.navigationBars[title]
            let list = app.descendants(matching: .any)["audiostation.category.list"].firstMatch
            XCTAssertTrue(category.waitForExistence(timeout: 5))
            XCTAssertTrue(list.waitForExistence(timeout: 5))
            XCTAssertEqual(app.state, .runningForeground)
            let elapsed = Int((ProcessInfo.processInfo.systemUptime - started) * 1_000)
            print("AudioStationCategory route=\(route) page_ready_ms=\(elapsed)")
            if route == "albums" { capture("Audio Station full albums category") }

            category.buttons.firstMatch.tap()
            XCTAssertTrue(home.waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["audiostation.home.albums.all"].waitForExistence(timeout: 5))
        }
        capture("Audio Station returned home from five categories")
    }

    func testAudioStationCollectionHubReachesFullCatalog() {
        continueAfterFailure = false
        let app = launch("audio-station-scroll")
        defer { app.terminate() }
        let albums = app.descendants(matching: .any)["audiostation.home.category.albums"].firstMatch
        XCTAssertTrue(albums.waitForExistence(timeout: 8))
        for category in ["songs", "artists", "playlists", "folders"] {
            XCTAssertTrue(app.descendants(matching: .any)["audiostation.home.category." + category].exists)
        }
        albums.tap()
        let list = app.descendants(matching: .any)["audiostation.category.list"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let last = app.descendants(matching: .any)["audiostation.category.album.JAY"].firstMatch
        let first = app.descendants(matching: .any)["audiostation.category.album.合成专辑 1"].firstMatch
        for _ in 0..<14 where !last.isHittable { list.swipeUp(velocity: .fast) }
        XCTAssertTrue(last.isHittable)
        for _ in 0..<14 where !first.isHittable { list.swipeDown(velocity: .fast) }
        XCTAssertTrue(first.isHittable)
    }

    func testWebDAVPasswordVisibilityWithTouchAndKeyboard() {
        let app = launch("connection-http", extra: ["--offline-password-initial", "empty"])
        defer { app.terminate() }
        let hidden = app.secureTextFields["offline.connection.password"]
        let eye = app.buttons["offline.connection.togglePassword"]
        let shown = app.textFields["offline.connection.password"]
        let path = app.textFields["offline.connection.path"]
        XCTAssertTrue(hidden.waitForExistence(timeout: 5))
        hidden.tap()
        hidden.typeText("fixture-pass")
        eye.tap()
        XCTAssertTrue(shown.waitForExistence(timeout: 5))
        XCTAssertTrue(shown.value as? String == "fixture-pass", "Showing the isolated entry must preserve it")
        shown.typeText("-next")
        eye.tap()
        XCTAssertTrue(hidden.waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        eye.tap()
        XCTAssertTrue(shown.waitForExistence(timeout: 5))
        XCTAssertTrue(shown.value as? String == "fixture-pass-next", "Hiding the isolated entry must preserve it")
        shown.typeText("\n")
        app.typeText("-path")
        XCTAssertTrue((path.value as? String)?.contains("-path") == true, "Keyboard Next must reach the path")
    }

    func testWebDAVMovieArtworkRendersOnWallAndInDetails() {
        let app = launch("wall-webdav-artwork", extra: ["--offline-ui-appearance", "dark", "-appearance.livePosterPreview", "NO"])
        defer { app.terminate() }
        continueAfterFailure = false
        let movies = app.buttons["offline.artwork.movies"]
        XCTAssertTrue(movies.waitForExistence(timeout: 5))
        movies.tap()
        let movie = app.buttons["network.file.open"].firstMatch
        XCTAssertTrue(movie.waitForExistence(timeout: 5))
        assertArtwork(app, "电影海报") { r, g, b in r > 160 && g < 110 && b < 110 }
        movie.tap()
        assertForeground(app, checkpoint: "电影详情")
        assertArtwork(app, "电影横幅") { r, g, b in b > 105 && b > r + 45 && b > g + 38 }
    }

    func testWebDAVSeriesArtworkTransitionsWithBackdropMotion() {
        assertSeriesArtwork(motion: true)
    }

    func testWebDAVSeriesArtworkTransitionsWithoutBackdropMotion() {
        assertSeriesArtwork(motion: false)
    }

    private func assertSeriesArtwork(motion: Bool) {
        continueAfterFailure = false
        let app = launch("wall-webdav-artwork", extra: [
            "--offline-ui-appearance", "dark", "-appearance.livePosterPreview", motion ? "YES" : "NO"
        ])
        defer { app.terminate() }
        assertForeground(app, checkpoint: "剧集库入口，动态背景 \(motion)")
        let series = app.buttons["offline.artwork.series"]
        XCTAssertTrue(series.waitForExistence(timeout: 5))
        series.tap()
        let show = app.buttons["network.series.open"].firstMatch
        XCTAssertTrue(show.waitForExistence(timeout: 5))
        XCTAssertTrue(show.isHittable)
        assertArtwork(app, "剧集海报") { r, g, b in r > 105 && g < 100 && b > 125 }
        let season = app.buttons["network.season.open"].firstMatch
        XCTAssertFalse(season.exists, "Season controls belong to the detail page")
        let started = ProcessInfo.processInfo.systemUptime
        show.tap()
        assertForeground(app, checkpoint: "剧集卡片点击后，动态背景 \(motion)")
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            season.exists && season.isHittable && !season.frame.isEmpty
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [visible], timeout: 8), .completed, "Series detail must show a season control")
        print("WebDAVSeriesTransition motion=\(motion) detailVisibleMs=\(Int((ProcessInfo.processInfo.systemUptime - started) * 1000))")
        assertArtwork(app, "剧集横幅") { r, g, b in g > 95 && g > r + 50 && g > b + 35 }
    }

    private func assertForeground(_ app: XCUIApplication, checkpoint: String) {
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5), checkpoint)
        let bounds = app.frame
        print("WebDAVArtworkScene checkpoint=\(checkpoint) state=\(app.state.rawValue) frame=\(bounds)")
    }

    private func assertArtwork(_ app: XCUIApplication, _ name: String, pixel: @escaping (Int, Int, Int) -> Bool) {
        var evidence: XCUIScreenshot?
        let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard app.state == .runningForeground else { return false }
            let screen = XCUIScreen.main.screenshot()
            guard let image = screen.image.cgImage else { return false }
            let size = 60
            var bytes = [UInt8](repeating: 0, count: size * size * 4)
            let found = bytes.withUnsafeMutableBytes { buffer in
                guard let context = CGContext(data: buffer.baseAddress, width: size, height: size, bitsPerComponent: 8,
                    bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
                else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
                let colors = buffer.bindMemory(to: UInt8.self)
                return stride(from: 0, to: colors.count, by: 4).filter {
                    pixel(Int(colors[$0]), Int(colors[$0 + 1]), Int(colors[$0 + 2]))
                }.count > 30
            }
            if found { evidence = screen }
            return found
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [check], timeout: 8), .completed, name)
        guard let evidence else { return }
        print("WebDAVArtworkScreen role=\(name) result=pixel-confirmed")
        let screenshot = XCTAttachment(screenshot: evidence)
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    private func checkHomeDrags(_ app: XCUIApplication) {
        let scroll = app.scrollViews["audiostation.home.scroll"]
        let discovery = app.collectionViews["audio.discovery.shelf"]
        XCTAssertTrue(discovery.waitForExistence(timeout: 8))
        let topY = returnToTop(app)
        XCTAssertEqual(topY, 0, accuracy: 6)
        dragHomeBody(scroll)
        let bodyDelta = topY - homeOffset(app)
        print("AudioStationScroll bodyDelta=\(bodyDelta)")
        XCTAssertGreaterThan(bodyDelta, 50)
        XCTAssertEqual(returnToTop(app), topY, accuracy: 6)
        XCTAssertTrue(app.buttons["audiostation.home.albums.all"].isHittable)
        let bodyX = UIDevice.current.userInterfaceIdiom == .pad ? 0.89 : 0.96
        for _ in 0..<4 where !discovery.isHittable || discovery.frame.isEmpty || discovery.frame.minY > scroll.frame.maxY - 90 {
            let edge = scroll.coordinate(withNormalizedOffset: CGVector(dx: bodyX, dy: 0.72))
            drag(from: edge, to: edge.withOffset(CGVector(dx: 0, dy: -200)))
        }
        XCTAssertTrue(discovery.isHittable)
        let point = discovery.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18))
        let restingY = homeOffset(app)
        drag(from: point, to: point.withOffset(CGVector(dx: 0, dy: -130)))
        let coverDelta = restingY - homeOffset(app)
        print("AudioStationScroll coverDelta=\(coverDelta)")
        XCTAssertGreaterThan(coverDelta, 38)
        XCTAssertEqual(returnToTop(app), topY, accuracy: 6)
    }

    private func homeOffset(_ app: XCUIApplication) -> Int {
        let offset = app.descendants(matching: .any)["audiostation.offline.offset"].firstMatch
        guard offset.exists || offset.waitForExistence(timeout: 5), let value = Int(offset.label) else {
            XCTFail("Missing Audio Station scroll offset")
            return 0
        }
        return value
    }

    @discardableResult
    private func returnToTop(_ app: XCUIApplication) -> Int {
        let scroll = app.scrollViews["audiostation.home.scroll"]
        for _ in 0..<4 {
            let current = homeOffset(app)
            if current >= -5 { return current }
            scroll.swipeDown(velocity: .fast)
        }
        return homeOffset(app)
    }

    private func dragHomeBody(_ scroll: XCUIElement) {
        let bodyX = UIDevice.current.userInterfaceIdiom == .pad ? 0.89 : 0.96
        drag(from: scroll.coordinate(withNormalizedOffset: CGVector(dx: bodyX, dy: 0.74)),
             to: scroll.coordinate(withNormalizedOffset: CGVector(dx: bodyX, dy: 0.32)))
    }

    private func drag(from: XCUICoordinate, to: XCUICoordinate) {
        from.press(forDuration: 0.03, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0)
    }

    func testAudioStationFavoritesRecentsAndCreatePlaylistUI() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let run = UUID().uuidString
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui", "audio-station-scroll", "--offline-audio-song-actions"]
        app.launchEnvironment["NASTART_OFFLINE_PLAYED_ARTWORK"] = run
        app.launch()
        defer { app.terminate() }

        // 1. Open top-level "我喜欢" and verify explicit empty state before any favorite exists.
        let favoritesEntry = app.buttons["audiostation.home.category.favorites"].firstMatch
        XCTAssertTrue(favoritesEntry.waitForExistence(timeout: 8))
        favoritesEntry.tap()
        let emptyFavorites = app.descendants(matching: .any)["audiostation.favorites.empty"].firstMatch
        XCTAssertTrue(emptyFavorites.waitForExistence(timeout: 6))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // 2. Open fixture album, play track (populates recent history) & favorite it.
        let card = app.descendants(matching: .any)["audio.discovery.album.|合成回填专辑|0"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()

        let menuButton = app.buttons["audiostation.song.menu.fixture-member"].firstMatch
        XCTAssertTrue(menuButton.waitForExistence(timeout: 8))
        menuButton.tap()
        let favItem = app.buttons["喜欢（仅本机收藏）"].firstMatch
        XCTAssertTrue(favItem.waitForExistence(timeout: 5))
        favItem.tap()
        XCTAssertTrue(app.images["已加入本机收藏"].waitForExistence(timeout: 5))

        // 3. Use "＋ 新建歌单并加入" from track menu playlist picker.
        menuButton.tap()
        app.buttons["加入歌单…"].firstMatch.tap()
        let nameField = app.textFields["audiostation.playlist.picker.create_name"].firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 6))
        nameField.tap()
        nameField.typeText("夜间车载")
        let createSubmit = app.buttons["audiostation.playlist.picker.create_submit"].firstMatch
        XCTAssertTrue(createSubmit.waitForExistence(timeout: 5))
        createSubmit.tap()
        let status = app.staticTexts["audiostation.playlist.picker.status"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 6))
        XCTAssertTrue(status.label.contains("夜间车载") && status.label.contains("当前 1 首"), status.label)
        app.buttons["audiostation.playlist.picker.done"].tap()

        // 4. Play track and verify top-level "我喜欢" + "最近播放" show it and clean back navigation works.
        let track = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "合成回填曲目")).firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 6))
        track.tap()
        XCTAssertTrue(app.buttons["audio.player.play_pause"].waitForExistence(timeout: 8))
        app.buttons["audio.player.minimize"].firstMatch.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        XCTAssertTrue(favoritesEntry.waitForExistence(timeout: 6))
        favoritesEntry.tap()
        XCTAssertTrue(app.buttons["audiostation.favorites.play_all"].waitForExistence(timeout: 6))
        capture("Audio Station top-level favorites populated")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let recentEntry = app.buttons["audiostation.home.category.recent"].firstMatch
        XCTAssertTrue(recentEntry.waitForExistence(timeout: 6))
        recentEntry.tap()
        XCTAssertTrue(app.buttons["audiostation.recent.play_all"].waitForExistence(timeout: 6))
        capture("Audio Station lightweight recents populated")
    }

    func testWideSeriesThemeComparisonUsesTheSameLibraryAndPoster() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        var originalPoster: CGRect?
        for theme in ["cleanGrid", "glassDeck", "commandCenter"] {
            let app = launch("stacked-series-path", extra: ["--offline-ui-theme", theme,
                "--offline-ui-appearance", "dark", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
            defer { app.terminate() }
            let poster = app.buttons.matching(identifier: "network.series.open")
                .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 B")).firstMatch
            XCTAssertTrue(poster.waitForExistence(timeout: 8), app.debugDescription)
            if let originalPoster {
                XCTAssertEqual(poster.frame.minX, originalPoster.minX, accuracy: 1)
                XCTAssertEqual(poster.frame.width, originalPoster.width, accuracy: 1)
            } else { originalPoster = poster.frame }
            poster.tap()
            let season = app.buttons.matching(identifier: "network.season.open")
                .matching(NSPredicate(format: "label CONTAINS %@", "第 2 季")).firstMatch
            XCTAssertTrue(season.waitForExistence(timeout: 6), app.debugDescription)
            let split = app.descendants(matching: .any)["network.series.stacked.trailing"].firstMatch
            XCTAssertEqual(split.exists, theme == "commandCenter")
            capture("series-theme-" + theme)
        }
    }

    func testStackedSeriesPathFromLibraryToSeasonAndBack() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("stacked-series-path", extra: stackedLanguage)
        defer {
            app.terminate()
            if wide { XCUIDevice.shared.orientation = .portrait }
        }

        let seriesA = app.buttons.matching(identifier: "network.series.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 A")).firstMatch
        let seriesPoster = app.buttons.matching(identifier: "network.series.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 B")).firstMatch
        XCTAssertTrue(seriesA.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(seriesPoster.isHittable)

        seriesPoster.tap()

        let season1 = app.buttons.matching(identifier: "network.season.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "第 1 季")).firstMatch
        let season2 = app.buttons.matching(identifier: "network.season.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "第 2 季")).firstMatch
        XCTAssertTrue(season1.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertTrue(season2.waitForExistence(timeout: 5), app.debugDescription)

        if wide {
            let leading = app.descendants(matching: .any)["network.series.stacked.leading"].firstMatch
            let trailing = app.descendants(matching: .any)["network.series.stacked.trailing"].firstMatch
            XCTAssertTrue(leading.waitForExistence(timeout: 5))
            XCTAssertTrue(trailing.waitForExistence(timeout: 5))
            XCTAssertGreaterThan(trailing.frame.minX, leading.frame.maxX - 2, "Wide iPad must keep season list and episodes in two columns")
            XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S1E1")).firstMatch.waitForExistence(timeout: 5))
            season2.tap()
            XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))
            XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S1E1")).firstMatch.exists)
        } else {
            XCTAssertFalse(app.descendants(matching: .any)["network.series.stacked.trailing"].exists, "Phone narrow must collapse into a single column")
            season2.tap()
            XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))
            XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S1E1")).firstMatch.exists)
            stackedNavigationBack(in: app).tap()
            XCTAssertTrue(season2.waitForExistence(timeout: 5))
        }

        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertTrue(seriesPoster.isHittable)
    }

    func testStackedSeriesPathCollapsesToSingleColumnAtLargeText() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("stacked-series-path", extra: stackedLanguage + [
            "--offline-ui-text-size", "large",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL",
        ])
        defer {
            app.terminate()
            if wide { XCUIDevice.shared.orientation = .portrait }
        }

        let seriesPoster = app.buttons.matching(identifier: "network.series.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 B")).firstMatch
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 8), app.debugDescription)
        seriesPoster.tap()

        let season2 = app.buttons.matching(identifier: "network.season.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "第 2 季")).firstMatch
        XCTAssertTrue(season2.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertFalse(app.descendants(matching: .any)["network.series.stacked.trailing"].exists, "Accessibility large text must stack into one column")

        season2.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(season2.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 6))
    }

    func testStackedSeriesPathCollapsesOnNarrowPortraitWindow() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("stacked-series-path", extra: stackedLanguage)
        defer { app.terminate() }
        let narrowWindow = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in app.frame.width < 900 && app.frame.height > app.frame.width },
            object: nil
        )
        XCTAssertEqual(XCTWaiter.wait(for: [narrowWindow], timeout: 8), .completed, "Expected portrait narrow window <900pt, got \(app.frame)")

        let seriesPoster = app.buttons.matching(identifier: "network.series.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 B")).firstMatch
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 8), app.debugDescription)
        seriesPoster.tap()

        let season2 = app.buttons.matching(identifier: "network.season.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "第 2 季")).firstMatch
        XCTAssertTrue(season2.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertFalse(app.descendants(matching: .any)["network.series.stacked.trailing"].exists, "Narrow portrait width (<900pt) must stack into one column")

        season2.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(season2.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 6))
    }

    func testStackedSeriesPathLiveFontSizeToggleWhileSeriesDetailIsOpen() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("iPad layout") }
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch("stacked-series-path", extra: stackedLanguage + ["--offline-ui-live-text-toggle"])
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }

        let seriesPoster = app.buttons.matching(identifier: "network.series.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "合成剧集 B")).firstMatch
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 8), app.debugDescription)
        seriesPoster.tap()

        let season2 = app.buttons.matching(identifier: "network.season.open")
            .matching(NSPredicate(format: "label CONTAINS %@", "第 2 季")).firstMatch
        XCTAssertTrue(season2.waitForExistence(timeout: 6), app.debugDescription)
        season2.tap()

        let leading = app.descendants(matching: .any)["network.series.stacked.leading"].firstMatch
        let trailing = app.descendants(matching: .any)["network.series.stacked.trailing"].firstMatch
        XCTAssertTrue(leading.waitForExistence(timeout: 5))
        XCTAssertTrue(trailing.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(trailing.frame.minX, leading.frame.maxX - 2)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))

        // Switch Dynamic Type from standard (3) -> accessibility large (10) WHILE Series Detail stays open.
        let toggle = app.buttons["offline.series.toggleTextSize"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        toggle.tap()

        let collapsedPredicate = NSPredicate(format: "exists == NO")
        let collapsedExpectation = XCTNSPredicateExpectation(predicate: collapsedPredicate, object: trailing)
        XCTAssertEqual(XCTWaiter.wait(for: [collapsedExpectation], timeout: 4), .completed, "Series detail must collapse immediately without re-entering")
        XCTAssertTrue(season2.waitForExistence(timeout: 4))
        XCTAssertTrue(season2.isSelected, "Selected Season 2 must stay preserved after live single-column collapse")
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.exists)

        // Restore standard font size (10 -> 3) while STILL inside Series Detail -> 2 columns + Season 2 episodes restore.
        toggle.tap()
        XCTAssertTrue(trailing.waitForExistence(timeout: 4))
        XCTAssertTrue(leading.waitForExistence(timeout: 4))
        XCTAssertGreaterThan(trailing.frame.minX, leading.frame.maxX - 2)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "S2E1")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(season2.isSelected)

        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(seriesPoster.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertTrue(seriesPoster.isHittable, "Returning after live font size restore must keep original poster anchor visible and hittable")
    }

    func testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("launchpad-root", extra: [
            "--offline-ui-theme", "cleanGrid",
            "--offline-ui-appearance", "dark",
            "--offline-ui-mine-root",
            "--offline-ios-free-entitlement",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ])
        defer { app.terminate() }

        let plusRow = app.buttons["mine.settings.plus"]
        XCTAssertTrue(plusRow.waitForExistence(timeout: 8), app.debugDescription)
        plusRow.tap()
        XCTAssertTrue(app.staticTexts["流光高级外观"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["自动 iCloud 云同步"].exists)
        XCTAssertFalse(app.staticTexts["更多启动台卡片"].exists)
        XCTAssertFalse(app.staticTexts["更多提醒与监测项"].exists)
        capture("batch1-ios-free-plus-overview")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let icloudRow = app.buttons["mine.settings.icloud"]
        XCTAssertTrue(icloudRow.waitForExistence(timeout: 5))
        icloudRow.tap()
        let syncToggle = app.switches.firstMatch
        XCTAssertTrue(syncToggle.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(syncToggle.isEnabled, "Free user must not enable iCloud automatic sync")
        let icloudLock = app.buttons["iCloud 需要 Plus"]
        if !icloudLock.exists { app.swipeUp() }
        XCTAssertTrue(icloudLock.waitForExistence(timeout: 5), app.debugDescription)
        capture("batch1-ios-free-icloud-locked")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let appearanceRow = app.buttons["mine.settings.appearance"]
        XCTAssertTrue(appearanceRow.waitForExistence(timeout: 5))
        appearanceRow.tap()
        let themeRoute = app.buttons["mine.appearance.theme.route"]
        XCTAssertTrue(themeRoute.waitForExistence(timeout: 5))
        themeRoute.tap()

        let railCard = app.buttons["mine.theme.card.commandCenter"]
        XCTAssertTrue(railCard.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(railCard.label.contains("Plus"), "Command Center must not display a Plus badge")
        railCard.tap()

        let applyButton = app.buttons["应用主题"]
        XCTAssertTrue(applyButton.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.buttons["appearance.theme.debug_unlock_and_apply"].exists)
        applyButton.tap()

        XCTAssertTrue(railCard.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(railCard.label.contains("正在使用"), "Command Center must become active after tapping Apply")
        capture("batch1-ios-free-themes-gallery")

        let glassCard = app.buttons["mine.theme.card.glassDeck"]
        if !glassCard.isHittable { app.swipeUp() }
        XCTAssertTrue(glassCard.waitForExistence(timeout: 5))
        XCTAssertTrue(glassCard.label.contains("Plus"), "Glass Deck must keep Plus badge in Free state")
        glassCard.tap()
        XCTAssertFalse(app.buttons["应用主题"].exists, "Free user must not apply Glass Deck directly")

        // Also confirm Launchpad root renders in 栈列 directly under Free entitlement.
        let launchpadApp = launch("launchpad-root", extra: [
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-ios-free-entitlement",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ])
        defer { launchpadApp.terminate() }
        XCTAssertTrue(launchpadApp.buttons["launchpad.stack.group.favorites"].waitForExistence(timeout: 8), launchpadApp.debugDescription)
        capture("batch1-ios-free-stacked-launchpad")
    }

    func testStackedDevicesAndTasksSubpagesUnderFreeEntitlement() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let devicesApp = launch("devices-root", extra: [
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-ios-free-entitlement",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ])
        defer { devicesApp.terminate() }

        let routes: [(rowPrefix: String, expectedText: String)] = [
            ("资源概览", "状态"),
            ("服务资源", "容器服务"),
            ("套件", "运行中"),
            ("网络", "当前连接"),
            ("证书与安全", "HTTPS 证书"),
            ("Nastart Agent", "模式")
        ]

        for route in routes {
            let row = devicesApp.buttons.matching(NSPredicate(format: "label CONTAINS %@", route.rowPrefix)).firstMatch
            if !row.exists || !row.isHittable { devicesApp.swipeUp() }
            XCTAssertTrue(row.waitForExistence(timeout: 5), devicesApp.debugDescription)
            row.tap()
            if route.rowPrefix == "套件" {
                let hasItemOrEmpty = devicesApp.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "运行中", "已安装")).firstMatch
                XCTAssertTrue(hasItemOrEmpty.waitForExistence(timeout: 5), devicesApp.debugDescription)
            } else {
                XCTAssertTrue(devicesApp.staticTexts[route.expectedText].waitForExistence(timeout: 5), devicesApp.debugDescription)
            }
            devicesApp.navigationBars.buttons.element(boundBy: 0).tap()
        }

        let tasksApp = launch("tasks-root", extra: [
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-ios-free-entitlement",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ])
        defer { tasksApp.terminate() }

        let pendingTab = tasksApp.buttons["tasks.segment.pending"]
        XCTAssertTrue(pendingTab.waitForExistence(timeout: 8), tasksApp.debugDescription)
        pendingTab.tap()

        let pendingItem = tasksApp.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tasks.pending.item.'")).firstMatch
        XCTAssertTrue(pendingItem.waitForExistence(timeout: 5), tasksApp.debugDescription)
        pendingItem.tap()
        XCTAssertTrue(tasksApp.buttons["tasks.detail.snooze"].waitForExistence(timeout: 5), tasksApp.debugDescription)
        capture("batch2-stacked-task-detail")
        tasksApp.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(pendingTab.waitForExistence(timeout: 5), tasksApp.debugDescription)
    }

    func testStackedMineSplitKeepsAppearancePaneWhenDebugPlusTogglesOffOnPad() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let app = launch("launchpad-root", extra: [
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-ui-mine-root",
            "--offline-ios-free-entitlement",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ])
        defer { app.terminate() }

        let appearanceRow = app.buttons["mine.settings.appearance"]
        XCTAssertTrue(appearanceRow.waitForExistence(timeout: 8), app.debugDescription)
        appearanceRow.tap()

        if isPad {
            let backPane = app.buttons["mine.stacked.appearance.back"]
            XCTAssertTrue(backPane.waitForExistence(timeout: 5), app.debugDescription)
            let plusSwitch = app.switches["mine.plus.debug_toggle"]
            XCTAssertTrue(plusSwitch.waitForExistence(timeout: 5), app.debugDescription)
            XCTAssertEqual(plusSwitch.value as? String, "0")
            let thumbTarget = plusSwitch.switches.firstMatch.exists
                ? plusSwitch.switches.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                : plusSwitch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5))
            thumbTarget.tap()
            XCTAssertEqual(plusSwitch.value as? String, "1")
            XCTAssertTrue(backPane.waitForExistence(timeout: 3))
            thumbTarget.tap()
            XCTAssertEqual(plusSwitch.value as? String, "0")
            XCTAssertTrue(backPane.waitForExistence(timeout: 3), "Toggling Plus off must NOT collapse free 栈列 appearance split pane")
            capture("batch4-ipad-stacked-mine-split-free")
        } else {
            XCTAssertTrue(app.buttons["mine.appearance.theme.route"].waitForExistence(timeout: 5), app.debugDescription)
        }
    }

    func testStackedLaunchpadServiceSheetsAndSearchSubpages() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("launchpad-root", extra: [
            "--offline-ui-theme", "commandCenter",
            "--offline-ui-appearance", "dark",
            "--offline-ios-free-entitlement",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ])
        defer { app.terminate() }

        let searchButton = app.navigationBars.buttons["搜索"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 8), app.debugDescription)
        searchButton.tap()
        XCTAssertTrue(app.navigationBars["搜索"].waitForExistence(timeout: 5), app.debugDescription)
        let serviceLink = app.cells.buttons.firstMatch
        XCTAssertTrue(serviceLink.waitForExistence(timeout: 5), app.debugDescription)
        serviceLink.tap()
        XCTAssertTrue(app.staticTexts["访问地址"].waitForExistence(timeout: 5) || app.staticTexts["状态"].waitForExistence(timeout: 5), app.debugDescription)
        capture("batch2-stacked-service-detail")
        let detailBack = app.navigationBars.buttons["BackButton"].firstMatch
        XCTAssertTrue(detailBack.waitForExistence(timeout: 5), app.debugDescription)
        detailBack.tap()
        XCTAssertTrue(app.navigationBars["搜索"].waitForExistence(timeout: 5), app.debugDescription)
        let cancelSearch = app.navigationBars["搜索"].buttons["取消"]
        XCTAssertTrue(cancelSearch.exists, app.debugDescription)
        cancelSearch.tap()

        let moreMenu = app.buttons["launchpad.more.menu"]
        XCTAssertTrue(moreMenu.waitForExistence(timeout: 5), app.debugDescription)
        moreMenu.tap()
        let manageButton = app.buttons["管理启动页服务"]
        XCTAssertTrue(manageButton.waitForExistence(timeout: 5), app.debugDescription)
        manageButton.tap()
        XCTAssertTrue(app.navigationBars["管理启动页服务"].waitForExistence(timeout: 5), app.debugDescription)
        let doneManage = app.navigationBars["管理启动页服务"].buttons["完成"]
        XCTAssertTrue(doneManage.exists, app.debugDescription)
        doneManage.tap()

        XCTAssertTrue(moreMenu.waitForExistence(timeout: 5), app.debugDescription)
        moreMenu.tap()
        let addManualButton = app.buttons["手动添加服务"]
        XCTAssertTrue(addManualButton.waitForExistence(timeout: 5), app.debugDescription)
        addManualButton.tap()
        XCTAssertTrue(app.navigationBars["手动添加服务"].waitForExistence(timeout: 5), app.debugDescription)
        let cancelManual = app.navigationBars["手动添加服务"].buttons["取消"]
        XCTAssertTrue(cancelManual.exists, app.debugDescription)
        cancelManual.tap()
    }

    func testOfflineDSMFormsStartWithoutSavedCredentials() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait

        // Exercise both entry points without submitting credentials or contacting DSM.
        let entries = [
            ("--offline-ui-unconnected", "connect.welcome.addNAS", "连接 NAS"),
            ("--offline-ui-recovery-failed", "nas.connection.settings", "修复连接")
        ]
        for (flag, entryID, title) in entries {
            let app = launch("launchpad-root", extra: stackedLanguage + [flag, "--offline-ui-connection-fail"])
            defer { app.terminate() }
            let entry = app.buttons[entryID]
            XCTAssertTrue(entry.waitForExistence(timeout: 8))
            entry.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))

            let form = app.collectionViews.firstMatch
            let fields = [
                app.textFields["connect.field.host"],
                app.textFields["connect.field.account"],
                app.secureTextFields["connect.field.password"]
            ]
            for field in fields {
                for _ in 0..<5 where !field.isHittable { form.swipeUp(velocity: .slow) }
                XCTAssertTrue(field.isHittable)
                let content = field.value as? String ?? ""
                XCTAssertTrue(content.isEmpty || content == field.placeholderValue,
                              "Offline form unexpectedly prefilled \(field.identifier)")
            }
            XCTAssertFalse(app.buttons["connect.form.submit"].isEnabled)
        }
    }

    func testP0NASConnectionAndRecoveryFlow() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait

        // 1. Unconnected welcome -> Add/Connect NAS -> Discovery -> Back -> Keyboard + Error -> Retry -> Cancel
        let connectApp = launch("launchpad-root", extra: stackedLanguage + [
            "--offline-ui-unconnected",
            "--offline-ui-connection-fail",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ])
        let addBtn = connectApp.buttons["connect.welcome.addNAS"]
        XCTAssertTrue(addBtn.waitForExistence(timeout: 8), connectApp.debugDescription)
        capture("p0-after-connect-welcome")
        addBtn.tap()

        XCTAssertTrue(connectApp.navigationBars["连接 NAS"].waitForExistence(timeout: 5), connectApp.debugDescription)
        // Agent pairing must NOT be presented inside quick import of DSM login.
        XCTAssertFalse(connectApp.buttons["扫描 Agent 配对二维码"].exists)
        let discovery = connectApp.buttons["connect.lan.discovery"]
        XCTAssertTrue(discovery.waitForExistence(timeout: 5))
        capture("p0-after-connect-form-top")

        // Branch to LAN Discovery and return cleanly without losing form context.
        discovery.tap()
        XCTAssertTrue(connectApp.navigationBars["局域网发现"].waitForExistence(timeout: 5))
        stackedNavigationBack(in: connectApp).tap()
        XCTAssertTrue(connectApp.navigationBars["连接 NAS"].waitForExistence(timeout: 5))

        // Verify separated Agent entry lives clearly under Advanced Options (not DSM quick import).
        let advanced = connectApp.buttons["connect.section.advanced.toggle"]
        let submitForScroll = connectApp.buttons["connect.form.submit"]
        let filesList = connectApp.collectionViews.firstMatch
        for _ in 0..<6 {
            let obstructedByBottomBar = submitForScroll.exists && advanced.exists && advanced.frame.maxY >= submitForScroll.frame.minY - 8
            if advanced.isHittable && !obstructedByBottomBar { break }
            filesList.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(advanced.waitForExistence(timeout: 5), connectApp.debugDescription)
        let separateAgent = connectApp.buttons["connect.agent.separate_entry"]
        for _ in 0..<3 where !separateAgent.exists {
            advanced.tap()
            _ = separateAgent.waitForExistence(timeout: 2)
        }
        for _ in 0..<5 where !separateAgent.isHittable {
            filesList.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(separateAgent.waitForExistence(timeout: 5), connectApp.debugDescription)
        for _ in 0..<8 where !discovery.isHittable {
            filesList.swipeDown(velocity: .fast)
        }

        // Fill fields with keyboard active at Accessibility Size 10 and confirm primary CTA stays reachable.
        let hostField = connectApp.textFields["connect.field.host"]
        let fallbackHost = connectApp.textFields.element(boundBy: 0)
        let targetHost = hostField.exists ? hostField : fallbackHost
        XCTAssertTrue(targetHost.waitForExistence(timeout: 5))
        targetHost.tap()
        targetHost.typeText("nas.example.com")
        capture("p0-after-connect-keyboard")
        let submit = connectApp.buttons["connect.form.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertTrue(connectApp.frame.contains(submit.frame), "Primary connect button must not be covered by keyboard")
        targetHost.typeText("\n")

        let accountField = connectApp.textFields["connect.field.account"]
        for _ in 0..<6 where !accountField.isHittable { filesList.swipeUp(velocity: .slow) }
        XCTAssertTrue(accountField.waitForExistence(timeout: 5))
        accountField.tap()
        accountField.typeText("admin\n")

        let passwordField = connectApp.secureTextFields["connect.field.password"]
        let anyPassword = passwordField.exists ? passwordField : connectApp.secureTextFields.firstMatch
        for _ in 0..<6 where !anyPassword.isHittable { filesList.swipeUp(velocity: .slow) }
        XCTAssertTrue(anyPassword.waitForExistence(timeout: 5))
        anyPassword.tap()
        anyPassword.typeText("test-pass")

        XCTAssertTrue(submit.isEnabled, connectApp.debugDescription)
        XCTAssertTrue(connectApp.frame.contains(submit.frame), "Primary connect button must remain above keyboard")
        submit.tap()

        // Failure keeps inputs AND exposes inline error + in-place retry without modal wipe.
        let inlineError = connectApp.descendants(matching: .any)["connect.inline.error"].firstMatch
        XCTAssertTrue(inlineError.waitForExistence(timeout: 5), connectApp.debugDescription)
        capture("p0-after-connect-inline-error")
        for _ in 0..<10 where !targetHost.exists { filesList.swipeDown(velocity: .fast) }
        XCTAssertEqual(targetHost.value as? String, "nas.example.com")
        for _ in 0..<8 where !accountField.exists { filesList.swipeUp(velocity: .slow) }
        XCTAssertEqual(accountField.value as? String, "admin")

        let inlineRetry = connectApp.buttons["connect.inline.retry"]
        if inlineRetry.exists && inlineRetry.isHittable {
            inlineRetry.tap()
            XCTAssertTrue(inlineError.waitForExistence(timeout: 5))
        }

        // Cancel returns cleanly without writing connection.
        let cancel = connectApp.buttons["connect.form.cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        XCTAssertTrue(addBtn.waitForExistence(timeout: 5))
        connectApp.terminate()

        // 2. Recovery failed banner -> Check connection settings opens "修复连接" -> Cancel back to Launchpad
        let recoveryApp = launch("launchpad-root", extra: stackedLanguage + [
            "--offline-ui-recovery-failed",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ])
        defer { recoveryApp.terminate() }
        let recoveryBanner = recoveryApp.descendants(matching: .any)["nas.connection.recovery"].firstMatch
        XCTAssertTrue(recoveryBanner.waitForExistence(timeout: 8), recoveryApp.debugDescription)
        XCTAssertTrue(recoveryApp.buttons["nas.connection.retry"].exists)
        let settingsBtn = recoveryApp.buttons["nas.connection.settings"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        capture("p0-after-connect-recovery")
        settingsBtn.tap()
        XCTAssertTrue(recoveryApp.navigationBars["修复连接"].waitForExistence(timeout: 5), recoveryApp.debugDescription)
        recoveryApp.buttons["connect.form.cancel"].tap()
        XCTAssertTrue(recoveryBanner.waitForExistence(timeout: 5))
    }

    func testP0DeviceFilesDetailAndReturnPath() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait

        // 1. Long folder scroll -> open detail -> return to exact row + search clear + vanish adjacent fallback
        let filesApp = launch("devices-root", extra: stackedLanguage + [
            "--offline-ui-long-files",
            "--offline-ui-vanish-target",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ])
        let filesOpen = filesApp.buttons["devices.files.open"]
        XCTAssertTrue(filesOpen.waitForExistence(timeout: 8), filesApp.debugDescription)
        filesOpen.tap()
        let backup = filesApp.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 5), filesApp.debugDescription)
        backup.tap()

        let longTarget = filesApp.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Long Filename Media Archive 18")).firstMatch
        for _ in 0..<10 where !longTarget.isHittable { filesApp.swipeUp() }
        XCTAssertTrue(longTarget.waitForExistence(timeout: 5), filesApp.debugDescription)
        capture("p0-after-files-longlist-size10")

        let target19 = filesApp.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Target File 19 Focus Anchor.txt")).firstMatch
        for _ in 0..<4 where !target19.isHittable { filesApp.swipeUp() }
        XCTAssertTrue(target19.waitForExistence(timeout: 5), filesApp.debugDescription)
        target19.tap()

        let close = filesApp.buttons["devices.files.stacked.close"]
        if wide && close.waitForExistence(timeout: 3) {
            XCTAssertTrue(close.isHittable)
            close.tap()
        } else {
            XCTAssertTrue(filesApp.staticTexts["Target File 19 Focus Anchor.txt"].waitForExistence(timeout: 5))
            stackedNavigationBack(in: filesApp).tap()
        }
        // Return preserves original target visibility & hittability without losing place.
        XCTAssertTrue(target19.waitForExistence(timeout: 5))
        XCTAssertTrue(target19.isHittable, filesApp.debugDescription)
        capture("p0-after-files-return")

        // Search empty state exposes one-tap "清除搜索" recovery back to original list.
        let searchField = filesApp.searchFields.firstMatch
        if !searchField.isHittable { filesApp.swipeDown(velocity: .fast) }
        if searchField.waitForExistence(timeout: 5) {
            searchField.tap()
            searchField.typeText("NoSuchP0File")
            let clearSearch = filesApp.buttons["devices.files.search.clear"]
            XCTAssertTrue(clearSearch.waitForExistence(timeout: 5), filesApp.debugDescription)
            clearSearch.tap()
            let cancelSearch = filesApp.buttons["取消"]
            if cancelSearch.exists && cancelSearch.isHittable { cancelSearch.tap() }
        }

        // Open Target 19, return, then refresh via folder options while Target 19 vanishes -> adjacent fallback + notice.
        for _ in 0..<10 where !target19.isHittable { filesApp.swipeUp() }
        target19.tap()
        if wide && close.exists { close.tap() } else { stackedNavigationBack(in: filesApp).tap() }
        triggerFolderRefresh(in: filesApp)
        let notice = filesApp.descendants(matching: .any)["devices.files.return_notice"].firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 6), filesApp.debugDescription)
        let adjacent20 = filesApp.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Target File 20 Adjacent Fallback.txt")).firstMatch
        XCTAssertTrue(adjacent20.waitForExistence(timeout: 5))
        XCTAssertTrue(adjacent20.isHittable)
        filesApp.terminate()

        // 2. Partial refresh error keeps existing readable files visible + inline retry.
        let partialErrApp = launch("devices-root", extra: stackedLanguage + [
            "--offline-ui-long-files",
            "--offline-ui-files-error-on-refresh",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ])
        defer { partialErrApp.terminate() }
        let filesOpen2 = partialErrApp.buttons["devices.files.open"]
        XCTAssertTrue(filesOpen2.waitForExistence(timeout: 8))
        filesOpen2.tap()
        let backup2 = partialErrApp.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup2.waitForExistence(timeout: 5))
        backup2.tap()
        XCTAssertTrue(partialErrApp.staticTexts["Document 01.txt"].waitForExistence(timeout: 5))
        triggerFolderRefresh(in: partialErrApp)
        let partialBanner = partialErrApp.descendants(matching: .any)["devices.files.partial_error"].firstMatch
        XCTAssertTrue(partialBanner.waitForExistence(timeout: 6), partialErrApp.debugDescription)
        XCTAssertTrue(partialErrApp.buttons["devices.files.partial_retry"].exists)
        XCTAssertTrue(partialErrApp.staticTexts["Document 01.txt"].exists, "Partial refresh error must not wipe readable list")
    }

    func testP2PartialFileFailureKeepsFirstCachedFileVisibleAtAccessibilityXL() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        for appearance in ["light", "dark"] {
            let app = launch("devices-root", extra: stackedLanguage + [
                "--offline-ui-long-files", "--offline-ui-files-error-on-refresh",
                "--offline-ui-appearance", appearance,
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
            ])
            defer { app.terminate() }
            let files = app.buttons["devices.files.open"]
            XCTAssertTrue(files.waitForExistence(timeout: 8))
            files.tap()
            let backup = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
            XCTAssertTrue(backup.waitForExistence(timeout: 5))
            backup.tap()
            let firstFile = app.staticTexts["Document 01.txt"]
            XCTAssertTrue(firstFile.waitForExistence(timeout: 5))
            triggerFolderRefresh(in: app)

            let banner = app.descendants(matching: .any)["devices.files.partial_error"].firstMatch
            let message = banner.staticTexts["刷新失败，当前显示最近读取结果。"]
            let explanation = banner.staticTexts["无法读取此文件夹，请检查 DSM 会话与 File Station 权限后重试。"]
            let retry = banner.buttons["devices.files.partial_retry"]
            XCTAssertTrue(banner.waitForExistence(timeout: 6))
            XCTAssertTrue(message.isHittable)
            XCTAssertTrue(retry.isHittable)
            XCTAssertTrue(firstFile.isHittable, "The first cached file must remain visible without scrolling")
            XCTAssertLessThan(banner.frame.maxY, firstFile.frame.minY)
            XCTAssertLessThan(firstFile.frame.maxY, app.windows.firstMatch.frame.maxY)
            if wide {
                XCTAssertLessThan(retry.frame.minY, message.frame.maxY)
            } else {
                XCTAssertTrue(explanation.isHittable)
                XCTAssertEqual(explanation.frame.minX, banner.frame.minX, accuracy: 1)
                XCTAssertGreaterThanOrEqual(retry.frame.minY, explanation.frame.maxY)
            }
            print("P2_FILE_BANNER \(appearance) banner=\(banner.frame) retry=\(retry.frame) firstFile=\(firstFile.frame)")
            capture("p2-followup-files-\(appearance)")
            retry.tap()
            XCTAssertTrue(banner.waitForExistence(timeout: 6))
            XCTAssertTrue(firstFile.isHittable)
        }
    }

    func testP2SharedVideoEmptyStateDetailAtAccessibilityXL() {
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        for appearance in ["light", "dark"] {
            let app = launch("media-empty-library", extra: stackedLanguage + [
                "--offline-ui-appearance", appearance,
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
            ])
            defer { app.terminate() }
            let detail = app.staticTexts["已整理的作品会显示在这里。"]
            XCTAssertTrue(detail.waitForExistence(timeout: 6))
            XCTAssertTrue(detail.isHittable)
            print("P2_VIDEO_EMPTY \(appearance) detail=\(detail.frame)")
            capture("p2-followup-video-empty-\(appearance)")
        }
    }

    func testBatch2DevicesAndMineRoundTrip() {
        continueAfterFailure = false
        let profiles: [(String, [String])] = [
            ("light", []),
            ("dark-narrow-ax10", [
                "--offline-ui-p1-narrow",
                "-UIPreferredContentSizeCategoryName",
                "UICTContentSizeCategoryAccessibilityXL"
            ])
        ]
        for (profile, extra) in profiles {
            let mode = profile == "light" ? "light" : "dark"
            let options = stackedLanguage + ["--offline-ui-appearance", mode, "--offline-ui-p1-layout"] + extra
            XCUIDevice.shared.orientation = extra.isEmpty && UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait

            // 1. 设备 → 网络 / 套件 / 证书与安全 → 返回
            let devices = launch("devices-root", extra: options)
            let overview = devices.buttons["资源概览"].firstMatch
            XCTAssertTrue(overview.waitForExistence(timeout: 8), devices.debugDescription)
            let devicesNav = devices.navigationBars.firstMatch
            let devicesList = devices.collectionViews.firstMatch
            print("B2_DEVICES_ROOT \(profile) navBottom=\(devicesNav.frame.maxY) overviewY=\(overview.frame.minY) x=\(devicesList.frame.minX) w=\(devicesList.frame.width)")
            capture("b2-\(profile)-devices-root")

            let network = devices.buttons["网络"].firstMatch
            for _ in 0..<5 where !network.isHittable { devicesList.swipeUp(velocity: .slow) }
            XCTAssertTrue(network.isHittable)
            let networkBeforeY = network.frame.minY
            network.tap()
            let networkNav = devices.navigationBars["网络"]
            XCTAssertTrue(networkNav.waitForExistence(timeout: 6), devices.debugDescription)
            capture("b2-\(profile)-devices-network")
            stackedNavigationBack(in: devices).tap()
            XCTAssertTrue(network.waitForExistence(timeout: 5))
            XCTAssertEqual(network.frame.minY, networkBeforeY, accuracy: 2)
            capture("b2-\(profile)-devices-return")
            devices.terminate()

            // 2. 我的 → 播放器 / 隐私（钥匙串） / 帮助（文章+诊断）→ 返回
            let mine = launch("launchpad-root", extra: options + ["--offline-ui-mine-root"])
            defer { mine.terminate() }
            let privacyRow = mine.buttons["mine.settings.privacy"]
            XCTAssertTrue(privacyRow.waitForExistence(timeout: 8), mine.debugDescription)
            let mineNav = mine.navigationBars.firstMatch
            let plusRow = mine.buttons["mine.settings.plus"]
            print("B2_MINE_ROOT \(profile) navBottom=\(mineNav.frame.maxY) plusY=\(plusRow.frame.minY)")
            capture("b2-\(profile)-mine-root")

            let playerRow = mine.buttons["mine.settings.player"]
            let mineList = mine.collectionViews.firstMatch
            for _ in 0..<4 where !playerRow.isHittable { mineList.swipeUp(velocity: .slow) }
            XCTAssertTrue(playerRow.isHittable)
            playerRow.tap()
            XCTAssertTrue(mine.navigationBars["播放器"].waitForExistence(timeout: 5))
            capture("b2-\(profile)-mine-player")
            stackedNavigationBack(in: mine).tap()
            XCTAssertTrue(playerRow.waitForExistence(timeout: 5))

            for _ in 0..<4 where !privacyRow.isHittable { mineList.swipeUp(velocity: .slow) }
            let privacyBeforeY = privacyRow.frame.minY
            privacyRow.tap()
            XCTAssertTrue(mine.navigationBars["隐私与安全"].waitForExistence(timeout: 5))
            capture("b2-\(profile)-mine-privacy")
            let keychain = mine.buttons["钥匙串"].firstMatch
            for _ in 0..<4 where !keychain.isHittable { mineList.swipeUp(velocity: .slow) }
            keychain.tap()
            XCTAssertTrue(mine.navigationBars["钥匙串"].waitForExistence(timeout: 5))
            capture("b2-\(profile)-mine-keychain")
            stackedNavigationBack(in: mine).tap()
            XCTAssertTrue(mine.navigationBars["隐私与安全"].waitForExistence(timeout: 5))
            let exportBtn = mine.buttons["导出数据"].firstMatch
            for _ in 0..<4 where !exportBtn.isHittable { mineList.swipeUp(velocity: .slow) }
            exportBtn.tap()
            XCTAssertTrue(mine.navigationBars["导出数据"].waitForExistence(timeout: 5))
            stackedNavigationBack(in: mine).tap()
            XCTAssertTrue(mine.navigationBars["隐私与安全"].waitForExistence(timeout: 5))
            stackedNavigationBack(in: mine).tap()
            XCTAssertTrue(privacyRow.waitForExistence(timeout: 5))
            XCTAssertEqual(privacyRow.frame.minY, privacyBeforeY, accuracy: 2)
            capture("b2-\(profile)-mine-privacy-return")

            let helpRow = mine.buttons["mine.settings.help"]
            for _ in 0..<4 where !helpRow.isHittable { mineList.swipeUp(velocity: .slow) }
            helpRow.tap()
            XCTAssertTrue(mine.navigationBars["帮助与关于"].waitForExistence(timeout: 5))
            capture("b2-\(profile)-mine-help")
            let firstTopic = mine.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "help.topic.")).firstMatch
            XCTAssertTrue(firstTopic.waitForExistence(timeout: 5))
            firstTopic.tap()
            let article = mine.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "help.article.")).firstMatch
            XCTAssertTrue(article.waitForExistence(timeout: 5))
            capture("b2-\(profile)-mine-help-topic")
            stackedNavigationBack(in: mine).tap()
            XCTAssertTrue(mine.navigationBars["帮助与关于"].waitForExistence(timeout: 5))
            let diagRow = mine.buttons["开发诊断"].firstMatch
            for _ in 0..<6 where !diagRow.isHittable { mine.collectionViews.firstMatch.swipeUp(velocity: .slow) }
            XCTAssertTrue(diagRow.isHittable)
            diagRow.tap()
            XCTAssertTrue(mine.descendants(matching: .any)["diagnostics.action.export"].firstMatch.waitForExistence(timeout: 6))
            capture("b2-\(profile)-mine-diagnostics")
            stackedNavigationBack(in: mine).tap()
            XCTAssertTrue(mine.navigationBars["帮助与关于"].waitForExistence(timeout: 5))
            stackedNavigationBack(in: mine).tap()
            XCTAssertTrue(helpRow.waitForExistence(timeout: 5))
        }
    }

    private func triggerFolderRefresh(in app: XCUIApplication) {
        let options = app.buttons["devices.files.options"]
        XCTAssertTrue(options.waitForExistence(timeout: 5), app.debugDescription)
        options.tap()
        let refresh = app.buttons["刷新"].exists ? app.buttons["刷新"] : app.buttons["Refresh"]
        XCTAssertTrue(refresh.waitForExistence(timeout: 5), app.debugDescription)
        refresh.tap()
    }

    func testBatch3MediaAndServiceConsistency() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let darkOpts = stackedLanguage + [
            "--offline-ui-appearance", "dark",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ]

        // 1. 启动台搜索 -> 服务详情 -> 返回; 更多 -> 管理启动页服务
        let launchpad = launch("launchpad-root", extra: stackedLanguage + ["--offline-ui-appearance", "light"])
        let searchBtn = launchpad.navigationBars.buttons["搜索"]
        XCTAssertTrue(searchBtn.waitForExistence(timeout: 8), launchpad.debugDescription)
        searchBtn.tap()
        XCTAssertTrue(launchpad.navigationBars["搜索"].waitForExistence(timeout: 5))
        let firstService = launchpad.cells.buttons.firstMatch
        XCTAssertTrue(firstService.waitForExistence(timeout: 5))
        firstService.tap()
        XCTAssertTrue(launchpad.staticTexts["访问地址"].waitForExistence(timeout: 5) || launchpad.staticTexts["状态"].waitForExistence(timeout: 5))
        capture("b3-light-service-detail")
        stackedNavigationBack(in: launchpad).tap()
        XCTAssertTrue(launchpad.navigationBars["搜索"].waitForExistence(timeout: 5))
        launchpad.navigationBars["搜索"].buttons["取消"].tap()

        let moreMenu = launchpad.buttons["launchpad.more.menu"]
        XCTAssertTrue(moreMenu.waitForExistence(timeout: 5))
        moreMenu.tap()
        let manage = launchpad.buttons["管理启动页服务"]
        XCTAssertTrue(manage.waitForExistence(timeout: 5))
        manage.tap()
        XCTAssertTrue(launchpad.navigationBars["管理启动页服务"].waitForExistence(timeout: 5))
        capture("b3-light-manage-services")
        launchpad.navigationBars["管理启动页服务"].buttons["完成"].tap()
        launchpad.terminate()

        // 2. Navidrome (浅色 & 深色 AccessibilityXL): 分类 -> 歌手 -> 专辑 -> 返回
        for (tag, extra) in [("light", stackedLanguage + ["--offline-ui-appearance", "light"]),
                             ("dark-ax10", darkOpts)] {
            let navApp = launch("audio-station-scroll", extra: extra + ["--offline-navidrome-collections"])
            defer { navApp.terminate() }
            let artistsCat = navApp.descendants(matching: .any)["navidrome.home.category.artists"].firstMatch
            XCTAssertTrue(artistsCat.waitForExistence(timeout: 10), navApp.debugDescription)
            artistsCat.tap()
            let artistRow = navApp.descendants(matching: .any)["navidrome.category.artist.合成歌手 1"].firstMatch
            XCTAssertTrue(artistRow.waitForExistence(timeout: 5))
            if tag == "dark-ax10" {
                let categoryNav = navApp.navigationBars.firstMatch
                let songsSegment = navApp.buttons["歌曲"].firstMatch
                XCTAssertTrue(categoryNav.exists && songsSegment.exists)
                XCTAssertLessThanOrEqual(categoryNav.frame.maxY, songsSegment.frame.minY + 1,
                                         "Inline category navigation bar must not overlap segmented tab bar under AccessibilityXL")
            }
            capture("b3-\(tag)-navidrome-category")
            artistRow.tap()
            let albumRow = navApp.descendants(matching: .any)["navidrome.artist.album.合成专辑 A"].firstMatch
            XCTAssertTrue(albumRow.waitForExistence(timeout: 5))
            capture("b3-\(tag)-navidrome-artist")
            albumRow.tap()
            let navBar = navApp.navigationBars.firstMatch
            XCTAssertTrue(navBar.waitForExistence(timeout: 5))
            capture("b3-\(tag)-navidrome-album")
            stackedNavigationBack(in: navApp).tap()
            XCTAssertTrue(albumRow.waitForExistence(timeout: 5))
            capture("b3-\(tag)-navidrome-artist-return")
        }
    }

    func testP2AccessibilityXLAndReturnGuardrailsAcrossAudioAndLaunchpad() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let axDark = stackedLanguage + [
            "--offline-ui-appearance", "dark",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ]

        // 1. Audio Station at AccessibilityXL: Albums -> Album Detail -> Back preserves original row & hittability.
        let audio = launch("audio-station-scroll", extra: axDark + ["--offline-stacked-album-tracks"])
        let albumsCat = audio.descendants(matching: .any)["audiostation.home.category.albums"].firstMatch
        XCTAssertTrue(albumsCat.waitForExistence(timeout: 10), audio.debugDescription)
        albumsCat.tap()
        let album = audio.descendants(matching: .any)["audiostation.category.album.合成专辑 1"].firstMatch
        XCTAssertTrue(album.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(album.frame.height, 44)
        album.tap()
        let playAll = audio.buttons.matching(NSPredicate(format: "label CONTAINS %@", "播放全部")).firstMatch
        XCTAssertTrue(playAll.waitForExistence(timeout: 5), audio.debugDescription)
        XCTAssertTrue(playAll.isHittable)
        capture("p2-dark-ax10-audio-album")
        stackedNavigationBack(in: audio).tap()
        XCTAssertTrue(album.waitForExistence(timeout: 5))
        XCTAssertTrue(album.isHittable)
        audio.terminate()

        // 2. Tasks pending -> detail -> back at AccessibilityXL keeps snooze reachable and returns cleanly.
        let tasks = launch("tasks-root", extra: axDark + ["--offline-ios-free-entitlement"])
        defer { tasks.terminate() }
        let pendingTab = tasks.buttons["tasks.segment.pending"]
        XCTAssertTrue(pendingTab.waitForExistence(timeout: 8), tasks.debugDescription)
        pendingTab.tap()
        let pendingItem = tasks.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tasks.pending.item.'")).firstMatch
        XCTAssertTrue(pendingItem.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(pendingItem.frame.height, 44)
        pendingItem.tap()
        let snooze = tasks.buttons["tasks.detail.snooze"]
        XCTAssertTrue(snooze.waitForExistence(timeout: 5))
        XCTAssertTrue(snooze.isHittable)
        stackedNavigationBack(in: tasks).tap()
        XCTAssertTrue(pendingTab.waitForExistence(timeout: 5))
    }

    func testSixScreensPolishBaselineCapture() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let prefix = isPad ? "r6-ipad" : "r6-iphone"
        let cleanZh = ["--offline-ui-theme", "cleanGrid", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

        // 图六参考页：设备页
        let devices = launch("devices-root", extra: cleanZh + ["--offline-ui-p1-layout"])
        XCTAssertTrue(devices.navigationBars.firstMatch.waitForExistence(timeout: 8))
        capture("\(prefix)-00-devices-template")
        devices.terminate()

        // 图一 & 图三：清流启动台（标准 & 暗色 AX10）
        for (tag, extra) in [
            ("light", ["--offline-ui-appearance", "light", "--offline-ui-p1-layout"]),
            ("dark-ax10", ["--offline-ui-appearance", "dark", "--offline-ui-p1-layout",
                           "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        ] {
            let launchpad = launch("launchpad-root", extra: cleanZh + extra)
            XCTAssertTrue(launchpad.buttons["launchpad.open.networkLibrary"].waitForExistence(timeout: 8))
            capture("\(prefix)-01-launchpad-\(tag)")
            if tag == "light" {
                let attention = launchpad.buttons["launchpad.clean.attention"]
                if attention.waitForExistence(timeout: 3) {
                    attention.tap()
                    XCTAssertTrue(launchpad.descendants(matching: .any)["launchpad.clean.attention.list"].waitForExistence(timeout: 5))
                    capture("\(prefix)-03-attention-sheet")
                    let close = launchpad.navigationBars.buttons.firstMatch
                    if close.exists { close.tap() }
                }
            }
            launchpad.terminate()
        }

        // 图二 & 图四：事项（监测项、详情与历史）
        let tasks = launch("tasks-root", extra: cleanZh + ["--offline-ui-p1-tasks"])
        XCTAssertTrue(tasks.buttons["tasks.segment.watching"].waitForExistence(timeout: 8))
        XCTAssertFalse(tasks.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "自动巡检证书到期")).firstMatch.exists)
        capture("\(prefix)-02-tasks-watching")
        let certWatch = tasks.buttons.matching(NSPredicate(format: "label CONTAINS %@", "证书")).firstMatch
        XCTAssertTrue(certWatch.exists)
        certWatch.tap()
        XCTAssertTrue(tasks.descendants(matching: .any)["tasks.watch.detail"].waitForExistence(timeout: 5))
        XCTAssertFalse(tasks.buttons.matching(NSPredicate(format: "label == %@", "保存提醒")).firstMatch.exists)
        XCTAssertTrue(tasks.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "剩余 19 天")).firstMatch.exists)
        capture("\(prefix)-02b-tasks-watch-detail")
        stackedNavigationBack(in: tasks).tap()
        let autoHelp = tasks.descendants(matching: .any)["tasks.watch.auto_help"].firstMatch
        XCTAssertTrue(autoHelp.waitForExistence(timeout: 5))
        autoHelp.tap()
        XCTAssertTrue(tasks.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "自动巡检证书到期")).firstMatch.waitForExistence(timeout: 5))

        let historySeg = tasks.buttons["tasks.segment.history"]
        XCTAssertTrue(historySeg.waitForExistence(timeout: 5))
        historySeg.tap()
        let historyRow = tasks.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tasks.history.item.'")).firstMatch
        XCTAssertTrue(historyRow.waitForExistence(timeout: 5))
        XCTAssertFalse(tasks.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "归档于")).firstMatch.exists)
        capture("\(prefix)-04-tasks-history")
        historyRow.tap()
        XCTAssertTrue(tasks.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "归档于")).firstMatch.waitForExistence(timeout: 5))
        capture("\(prefix)-04b-tasks-history-detail")
        stackedNavigationBack(in: tasks).tap()
        XCTAssertTrue(historyRow.waitForExistence(timeout: 5))
        tasks.terminate()

        // 图五：播放器设置音频区（标准 & AX10）
        for (tag, extra) in [
            ("std", ["--offline-ui-mine-root", "--offline-ui-appearance", "light"]),
            ("ax10", ["--offline-ui-mine-root", "--offline-ui-appearance", "dark",
                      "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        ] {
            let mine = launch("launchpad-root", extra: cleanZh + extra)
            let playerBtn = mine.buttons["mine.settings.player"]
            XCTAssertTrue(playerBtn.waitForExistence(timeout: 8))
            playerBtn.tap()
            let help = mine.descendants(matching: .any)["mine.players.audio.help"].firstMatch
            let audioPicker = mine.descendants(matching: .any)["mine.players.audio.text_display"].firstMatch
            let queuePicker = mine.descendants(matching: .any)["mine.players.audio.queue_scope"].firstMatch
            let deliveryPicker = mine.descendants(matching: .any)["mine.players.audio.delivery_mode"].firstMatch
            XCTAssertTrue(mine.navigationBars.firstMatch.waitForExistence(timeout: 5))
            if tag == "ax10" {
                for _ in 0..<5 where !deliveryPicker.exists || !deliveryPicker.isHittable {
                    mine.collectionViews.firstMatch.swipeUp(velocity: .slow)
                }
                XCTAssertTrue(deliveryPicker.waitForExistence(timeout: 5))
                if !audioPicker.exists {
                    mine.collectionViews.firstMatch.swipeDown(velocity: .slow)
                }
                for (picker, expected) in [(audioPicker, "随系统"), (queuePicker, "按整个曲库"), (deliveryPicker, "音频直通")] {
                    for _ in 0..<3 where !picker.exists || !picker.isHittable {
                        mine.collectionViews.firstMatch.swipeUp(velocity: .slow)
                    }
                    XCTAssertTrue(mine.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", expected)).firstMatch.exists,
                                  "Expected readable audio value containing '\(expected)' in ax10")
                }
                capture("\(prefix)-05-player-audio-\(tag)")
                for _ in 0..<4 where !help.exists || !help.isHittable {
                    mine.collectionViews.firstMatch.swipeUp(velocity: .slow)
                }
                XCTAssertTrue(help.waitForExistence(timeout: 5))
                XCTAssertFalse(mine.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "仅改变曲目")).firstMatch.exists)
            } else {
                for _ in 0..<8 where !help.exists || !help.isHittable {
                    mine.collectionViews.firstMatch.swipeUp(velocity: .slow)
                }
                XCTAssertTrue(help.waitForExistence(timeout: 5))
                XCTAssertFalse(mine.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "仅改变曲目")).firstMatch.exists)
                for valuePrefix in ["随系统", "按整个曲库", "音频直通"] {
                    XCTAssertTrue(mine.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", valuePrefix)).firstMatch.exists,
                                  "Expected readable audio value containing '\(valuePrefix)' in \(tag)")
                }
                capture("\(prefix)-05-player-audio-\(tag)")
                if help.isHittable {
                    help.tap()
                    XCTAssertTrue(mine.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "仅改变曲目")).firstMatch.waitForExistence(timeout: 5))
                    capture("\(prefix)-05b-player-audio-help-open")
                }
            }
            mine.terminate()
        }
    }

    func testSixScreensPolishConsistencyEdgeStates() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .portrait : .portrait
        let prefix = isPad ? "r6-ipad-edge" : "r6-iphone-edge"
        let cleanZh = ["--offline-ui-theme", "cleanGrid", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

        // 1. 0 告警时不展示叹号，服务分组标题保持
        let noAlerts = launch("launchpad-root", extra: cleanZh + ["--offline-ui-p1-layout", "--offline-ui-healthy-services"])
        XCTAssertTrue(noAlerts.buttons["launchpad.open.networkLibrary"].waitForExistence(timeout: 8))
        XCTAssertTrue(noAlerts.staticTexts.matching(NSPredicate(format: "label == %@", "服务分组")).firstMatch.exists)
        XCTAssertFalse(noAlerts.buttons["launchpad.clean.attention"].exists)
        capture("\(prefix)-01-no-alerts")
        noAlerts.terminate()

        // 2. 有告警打开需关注详情，进服务详情后关闭回到原启动台且展开状态保持
        let alerts = launch("launchpad-root", extra: cleanZh + ["--offline-ui-p1-layout"])
        let favHeader = alerts.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "收藏")).firstMatch
        XCTAssertTrue(favHeader.waitForExistence(timeout: 8))
        favHeader.tap()
        let collapsedHint = alerts.staticTexts["点击展开"].firstMatch
        XCTAssertTrue(collapsedHint.waitForExistence(timeout: 5))
        let attention = alerts.buttons["launchpad.clean.attention"]
        XCTAssertTrue(attention.waitForExistence(timeout: 5))
        XCTAssertTrue(attention.label.contains("需关注"))
        attention.tap()
        let list = alerts.descendants(matching: .any)["launchpad.clean.attention.list"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let navRow = list.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Navidrome")).firstMatch
        XCTAssertTrue(navRow.waitForExistence(timeout: 5))
        navRow.tap()
        XCTAssertTrue(alerts.navigationBars["Navidrome"].waitForExistence(timeout: 5))
        stackedNavigationBack(in: alerts).tap()
        let doneBtn = alerts.buttons["action.done"].firstMatch
        let sheetClose = doneBtn.exists ? doneBtn : alerts.navigationBars.buttons.firstMatch
        XCTAssertTrue(sheetClose.waitForExistence(timeout: 5))
        sheetClose.tap()
        XCTAssertTrue(alerts.buttons["launchpad.open.networkLibrary"].waitForExistence(timeout: 5))
        XCTAssertTrue(collapsedHint.waitForExistence(timeout: 3))
        alerts.terminate()

        // 3. 异常 / 离线恢复失败态 Launchpad 仍用紧凑卡片且 NAS 摘要不显示“在线”
        let disconnected = launch("launchpad-root", extra: cleanZh + ["--offline-ui-recovery-failed"])
        XCTAssertTrue(disconnected.buttons["launchpad.open.networkLibrary"].waitForExistence(timeout: 8))
        let nasStatus = disconnected.descendants(matching: .any)["launchpad.nas.status"].firstMatch
        XCTAssertTrue(nasStatus.waitForExistence(timeout: 5))
        XCTAssertFalse(nasStatus.label.contains("在线"))
        XCTAssertFalse(disconnected.staticTexts.matching(NSPredicate(format: "label == %@", "浏览文件 · 整理媒体库")).firstMatch.exists)
        capture("\(prefix)-02-offline-launchpad")
        disconnected.terminate()
    }

    func testClaudeDesignSpecBeforeCapture() {
        continueAfterFailure = false
        let deviceTag = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        let cleanZh = ["--offline-ui-theme", "cleanGrid", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

        // 1. P0-1 设备 -> 文件 -> 筛选 + 搜索空态 + 清除搜索保留筛选 + 打开详情返回
        let files = launch("devices-root", extra: cleanZh + ["--offline-ui-long-files"])
        XCTAssertTrue(files.buttons["devices.files.open"].waitForExistence(timeout: 8))
        files.buttons["devices.files.open"].tap()
        let backup = files.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        backup.tap()
        XCTAssertTrue(files.staticTexts["Document 01.txt"].waitForExistence(timeout: 5))

        // Open toolbar menu -> Filter to Videos only -> Document 01 disappears, .mkv remains
        let optionsBtn = files.buttons["devices.files.options"]
        XCTAssertTrue(optionsBtn.waitForExistence(timeout: 5))
        optionsBtn.tap()
        let filterMenu = files.buttons["devices.files.options.filter"].exists
            ? files.buttons["devices.files.options.filter"]
            : files.buttons.matching(NSPredicate(format: "label CONTAINS %@", "类型筛选")).firstMatch
        if filterMenu.waitForExistence(timeout: 3) {
            filterMenu.tap()
            let videoByID = files.buttons["devices.files.filter.videos"]
            let videoOption = videoByID.waitForExistence(timeout: 2)
                ? videoByID
                : files.buttons.matching(NSPredicate(format: "label == %@", "仅视频")).firstMatch
            if videoOption.waitForExistence(timeout: 3) { videoOption.tap() }
        }
        let mkv = files.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Long Filename Media Archive 18")).firstMatch
        XCTAssertTrue(mkv.waitForExistence(timeout: 5))
        XCTAssertFalse(files.staticTexts["Document 01.txt"].exists)

        // Search missing query -> two-line title + subtitle empty state + one CTA; clearing search preserves Video filter!
        let searchField = files.searchFields.firstMatch
        if !searchField.isHittable { files.swipeDown(velocity: .fast) }
        if searchField.waitForExistence(timeout: 5) {
            searchField.tap()
            searchField.typeText("NoSuchFile")
            let clearSearch = files.buttons["devices.files.search.clear"]
            XCTAssertTrue(clearSearch.waitForExistence(timeout: 5))
            XCTAssertTrue(files.staticTexts["无匹配结果"].exists)
            capture("spec-\(deviceTag)-01-files-search-empty")
            clearSearch.tap()
            XCTAssertTrue(mkv.waitForExistence(timeout: 5))
            XCTAssertFalse(files.staticTexts["Document 01.txt"].exists, "Clearing search must preserve active media filter")
            let cancelSearch = files.buttons["取消"]
            if cancelSearch.exists && cancelSearch.isHittable { cancelSearch.tap() }
        }
        files.terminate()

        // 2. P0-2 连接 NAS -> 就近字段校验 + 安全提示折叠可见 + 键盘 + 失败保留输入与就地重试 + 取消
        let connect = launch("launchpad-root", extra: cleanZh + ["--offline-ui-unconnected", "--offline-ui-connection-fail"])
        XCTAssertTrue(connect.buttons["connect.welcome.addNAS"].waitForExistence(timeout: 8))
        connect.buttons["connect.welcome.addNAS"].tap()
        let host = connect.textFields["connect.field.host"]
        XCTAssertTrue(host.waitForExistence(timeout: 5))
        host.tap()
        host.typeText("nas.local")
        XCTAssertTrue(connect.descendants(matching: .any)["connect.validation.host"].waitForExistence(timeout: 5))
        capture("spec-\(deviceTag)-02a-connect-host-invalid")

        // Fix host to valid domain, fill invalid port, verify inline port validation
        host.tap()
        if let clearText = host.buttons["Clear text"].firstMatch as XCUIElement?, clearText.exists { clearText.tap() }
        else { host.doubleTap(); host.typeText("\u{8}"); host.typeText(String(repeating: "\u{8}", count: 12)) }
        host.typeText("nas.example.com")
        let connectList = connect.collectionViews.firstMatch
        let account = connect.textFields["connect.field.account"]
        for _ in 0..<4 where !account.isHittable { connectList.swipeUp(velocity: .slow) }
        account.tap()
        account.typeText("admin\n")
        let pwd = connect.secureTextFields["connect.field.password"]
        for _ in 0..<4 where !pwd.isHittable { connectList.swipeUp(velocity: .slow) }
        pwd.tap()
        pwd.typeText("pass123")
        let submit = connect.buttons["connect.form.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertTrue(connect.frame.contains(submit.frame))
        submit.tap()
        let bottomErr = connect.descendants(matching: .any)["connect.inline.error"].firstMatch
        XCTAssertTrue(bottomErr.waitForExistence(timeout: 5))
        XCTAssertTrue(connect.buttons["connect.inline.retry"].exists)
        capture("spec-\(deviceTag)-02b-connect-inline-error")
        connect.buttons["connect.form.cancel"].tap()
        XCTAssertTrue(connect.buttons["connect.welcome.addNAS"].waitForExistence(timeout: 5))
        connect.terminate()

        // 3. P1 外观 -> 主题画廊（暗色 + 英文 + 辅助字号对比/非纯色标记）
        let mine = launch("launchpad-root", extra: [
            "--offline-ui-theme", "cleanGrid",
            "--offline-ui-appearance", "dark",
            "--offline-ui-mine-root",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ])
        XCTAssertTrue(mine.buttons["mine.settings.appearance"].waitForExistence(timeout: 8))
        mine.buttons["mine.settings.appearance"].tap()
        let themeRoute = mine.descendants(matching: .any)["mine.appearance.theme.route"].firstMatch
        XCTAssertTrue(themeRoute.waitForExistence(timeout: 5))
        themeRoute.tap()
        XCTAssertTrue(mine.descendants(matching: .any)["mine.theme.card.cleanGrid"].waitForExistence(timeout: 5))
        capture("spec-\(deviceTag)-03-appearance-gallery")
        mine.terminate()
    }
}
