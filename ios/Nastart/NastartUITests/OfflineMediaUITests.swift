import XCTest
import UIKit
import Network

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

        let multibandTab = app.buttons["FLAC 多频段"]
        XCTAssertTrue(multibandTab.waitForExistence(timeout: 5))
        multibandTab.tap()
        let flacReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", fingerprint), object: fixture)
        XCTAssertEqual(XCTWaiter.wait(for: [flacReady], timeout: 15), .completed)
        let flacFingerprint = fixture.label
        XCTAssertTrue(flacFingerprint.hasPrefix("SHA-256 "))

        for (entry, label) in [(vlc, "VLC"), (avPlayer, "AVPlayer")] {
            XCTAssertTrue(entry.isEnabled)
            entry.tap()
            XCTAssertTrue(run.waitForExistence(timeout: 5))
            XCTAssertTrue(run.label.hasPrefix(label), run.label)
            let advancement = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", "00:00"), object: clock)
            XCTAssertEqual(XCTWaiter.wait(for: [advancement], timeout: 12), .completed)
            let output = app.staticTexts["audio.airplay.comparison.output"]
            XCTAssertTrue(output.waitForExistence(timeout: 5), app.debugDescription)
            XCTAssertTrue(output.label.contains("Hz"), output.label)
            stop.tap()
            XCTAssertTrue(run.waitForNonExistence(timeout: 5))
            XCTAssertEqual(fixture.label, flacFingerprint)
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

    private func setIPadSidebar(in app: XCUIApplication, expanded: Bool) {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        let current = app.buttons[expanded ? "ipad.sidebar.toggle" : "ipad.sidebar.collapse"].firstMatch
        let destination = app.buttons[expanded ? "ipad.sidebar.collapse" : "ipad.sidebar.toggle"].firstMatch
        if !destination.exists {
            XCTAssertTrue(current.waitForExistence(timeout: 8))
            current.tap()
        }
        XCTAssertTrue(destination.waitForExistence(timeout: 5))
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
        let app = launch("devices-root", extra: stackedLanguage + [
            "--offline-ui-p1-layout", "--offline-ui-appearance", "light", "--offline-ui-live-width-toggle"
        ])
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

        let widthToggle = app.buttons["offline.roots.toggleWidth"]
        XCTAssertTrue(widthToggle.isHittable)
        widthToggle.tap()
        XCTAssertEqual(widthToggle.value as? String, "820")
        let compactDetail = app.navigationBars["jellyfin"]
        XCTAssertTrue(compactDetail.waitForExistence(timeout: 6), app.debugDescription)
        XCTAssertFalse(close.exists)
        XCTAssertTrue(memory.label.contains("504 MB"))
        capture("p2-container-width-compact-detail")

        widthToggle.tap()
        XCTAssertEqual(widthToggle.value as? String, "full")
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

    func testOfflineDeviceFileActionsShowScopeAndConfirmBeforeWriting() {
        continueAfterFailure = false
        let app = launch("devices-root", extra: stackedLanguage + ["--offline-ui-files-actions", "--offline-ui-long-files"])
        defer { app.terminate() }
        let files = app.buttons["devices.files.open"]
        XCTAssertTrue(files.waitForExistence(timeout: 8))
        files.tap()
        let create = app.buttons["devices.files.change.create"]
        XCTAssertFalse(create.exists)
        let backup = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        backup.tap()
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        create.tap()
        let name = app.textFields["devices.files.change.name"]
        let confirm = app.buttons["devices.files.change.confirm"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled)
        XCTAssertTrue(app.staticTexts["/volume1/Backup"].exists)
        app.buttons["取消"].tap()
        let notes = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Document 01.txt")).firstMatch
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
        notes.press(forDuration: 1)
        let rename = app.buttons["devices.files.change.rename"].firstMatch
        XCTAssertTrue(rename.waitForExistence(timeout: 5))
        rename.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Document 01.txt")
        XCTAssertFalse(confirm.isEnabled)
        app.buttons["取消"].tap()
        notes.press(forDuration: 1)
        let delete = app.buttons["devices.files.change.delete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["此操作会从 NAS 删除文件。能否恢复取决于共享文件夹的设置。"].exists)
        app.buttons["取消"].tap()
        XCTAssertTrue(notes.waitForExistence(timeout: 5))
    }

    func testOfflineDeviceFileUploadOpensTheSystemPickerOnlyInsideADirectory() {
        continueAfterFailure = false
        let app = launch("devices-root", extra: stackedLanguage + ["--offline-ui-files-actions"])
        defer { app.terminate() }
        let files = app.buttons["devices.files.open"]
        XCTAssertTrue(files.waitForExistence(timeout: 8))
        files.tap()
        let options = app.buttons["devices.files.options"]
        let upload = app.buttons["devices.files.upload.picker"]
        XCTAssertTrue(options.waitForExistence(timeout: 5))
        options.tap()
        XCTAssertFalse(upload.exists)
        let backup = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.55)).tap()
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        backup.tap()
        XCTAssertTrue(options.waitForExistence(timeout: 5))
        options.tap()
        XCTAssertTrue(upload.waitForExistence(timeout: 5))
        upload.tap()
        let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "取消"])).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 8))
        cancel.tap()
        XCTAssertTrue(options.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["devices.files.change.confirm"].exists)
    }

    func testOfflineDeviceTextDraftRequiresANameAndKeepsTheTargetVisible() {
        continueAfterFailure = false
        let app = launch("devices-root", extra: stackedLanguage + ["--offline-ui-files-actions"])
        defer { app.terminate() }
        app.buttons["devices.files.open"].tap()
        let backup = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 8))
        backup.tap()
        app.buttons["devices.files.options"].tap()
        let createText = app.buttons["devices.files.edit.create"]
        XCTAssertTrue(createText.waitForExistence(timeout: 5))
        createText.tap()
        let confirm = app.buttons["devices.files.change.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled)
        XCTAssertTrue(app.textViews["devices.files.edit.content"].exists)
        XCTAssertTrue(app.staticTexts["/volume1/Backup"].exists)
        let name = app.textFields["devices.files.change.name"]
        name.tap()
        name.typeText("draft")
        XCTAssertTrue(confirm.isEnabled)
        app.buttons["取消"].tap()
        let discard = app.buttons["放弃更改"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()
        XCTAssertTrue(app.buttons["devices.files.options"].waitForExistence(timeout: 5))
    }

    func testOfflineDeviceTextEditorRetriesWithoutClosingAndProtectsEdits() {
        continueAfterFailure = false
        let app = launch("devices-root", extra: stackedLanguage + [
            "--offline-ui-files-actions", "--offline-ui-long-files", "--offline-ui-retry-text-load"
        ])
        defer { app.terminate() }
        let files = app.buttons["devices.files.open"]
        XCTAssertTrue(files.waitForExistence(timeout: 8))
        files.tap()
        let backup = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        backup.tap()
        let file = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Document 01.txt")).firstMatch
        XCTAssertTrue(file.waitForExistence(timeout: 5))
        file.press(forDuration: 1)
        let edit = app.buttons["devices.files.edit.open"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        edit.tap()

        let retry = app.buttons["devices.files.edit.retryLoad"]
        let confirm = app.buttons["devices.files.change.confirm"]
        let editor = app.textViews["devices.files.edit.content"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled)
        retry.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Existing fixture text")
        XCTAssertFalse(confirm.isEnabled)
        editor.tap()
        editor.typeText(" xyz")
        XCTAssertTrue(confirm.isEnabled)
        app.buttons["取消"].tap()
        let discard = app.buttons["放弃更改"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()
        XCTAssertTrue(file.waitForExistence(timeout: 5))
    }

    func testReminderCreateKeepsNativeBackAndValidatesBothFields() {
        continueAfterFailure = false
        let ax = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        let app = launch("tasks-root", extra: stackedLanguage + (UIDevice.current.userInterfaceIdiom == .pad ? ax : []))
        defer { app.terminate() }
        let open = app.buttons["reminder.create.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        let save = app.buttons["reminder.create.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        let name = app.descendants(matching: .any)["reminder.create.name"].firstMatch
        let target = app.descendants(matching: .any)["reminder.create.target"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        capture("reminder-create")
        let initialName = (name.value as? String) ?? ""
        name.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.65)).tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: initialName.count))
        XCTAssertFalse(save.isEnabled)
        name.typeText("Example")
        let initialTarget = (target.value as? String) ?? ""
        target.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.65)).tap()
        target.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: initialTarget.count))
        XCTAssertFalse(save.isEnabled)
        target.typeText("example.test")
        XCTAssertTrue(save.isEnabled)
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(open.waitForExistence(timeout: 5))
    }

    func testPlusLandingShowsBenefitsAndAutoRenewalWithoutBuying() {
        continueAfterFailure = false
        let ax = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        let app = launch("launchpad-root", extra: stackedLanguage + ["--offline-ui-mine-root", "--offline-ios-free-entitlement"]
            + (UIDevice.current.userInterfaceIdiom == .pad ? ax : []))
        defer { app.terminate() }
        let plus = app.buttons["mine.settings.plus"]
        XCTAssertTrue(plus.waitForExistence(timeout: 8))
        plus.tap()
        XCTAssertTrue(app.staticTexts["Plus 专属权益"].waitForExistence(timeout: 5))
        capture("plus-membership")
        let terms = app.staticTexts["plus.subscription.renewal"]
        for _ in 0..<4 where !terms.isHittable { app.swipeUp() }
        XCTAssertTrue(terms.exists)
        XCTAssertTrue(app.buttons["plus.purchase.restore"].exists)
        capture("plus-billing")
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

    func testHelpArticleReturnsThroughBothPushLevels() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("launchpad-root", extra: stackedLanguage + ["--offline-ui-mine-root"])
        defer { app.terminate() }

        let help = app.buttons["mine.settings.help"]
        for _ in 0..<4 where !help.isHittable { app.swipeUp() }
        XCTAssertTrue(help.isHittable)
        help.tap()
        let topic = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "help.topic.")).firstMatch
        XCTAssertTrue(topic.waitForExistence(timeout: 5))
        topic.tap()
        let article = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "help.article.")).firstMatch
        XCTAssertTrue(article.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(topic.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(help.isHittable)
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

    func testApplyGlassThemeAndReturnThroughOtherTabs() {
        assertGlassThemeRoundTrip(extra: [], evidence: "a3-glass-gallery-restored")
    }

    func testApplyGlassThemeAndReturnThroughOtherTabsAtAccessibilityXL() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        assertGlassThemeRoundTrip(extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"],
                                  evidence: "a3-glass-gallery-restored-axl")
    }

    private func assertGlassThemeRoundTrip(extra: [String], evidence: String) {
        continueAfterFailure = false
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = pad ? .landscapeLeft : .portrait
        let app = launch("launchpad-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-tabs",
            "--offline-ios-plus-entitlement", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + extra)
        defer { app.terminate() }

        func select(_ id: String, _ title: String) {
            let tab = pad ? app.buttons["ipad.sidebar.item." + id] : app.tabBars.buttons[title]
            if pad && !tab.exists { app.buttons["ipad.sidebar.toggle"].firstMatch.tap() }
            XCTAssertTrue(tab.waitForExistence(timeout: 5))
            tab.tap()
        }
        select("mine", "我的")
        let appearance = app.buttons["mine.settings.appearance"]
        let route = app.buttons["mine.appearance.theme.route"]
        appearance.tap()
        for _ in 0..<4 where !route.isHittable { app.swipeUp() }
        route.tap()
        let glass = app.buttons["mine.theme.card.glassDeck"]
        for _ in 0..<5 where !glass.isHittable { app.swipeUp() }
        XCTAssertTrue(glass.waitForExistence(timeout: 5))
        glass.tap()
        let apply = app.buttons["appearance.theme.apply"]
        for _ in 0..<6 where !apply.isHittable { app.swipeUp() }
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        apply.tap()
        XCTAssertTrue(app.buttons["launchpad.open.networkLibrary"].waitForExistence(timeout: 8))
        select("devices", "设备")
        XCTAssertTrue(app.buttons["devices.files.open"].waitForExistence(timeout: 5))
        select("tasks", "事项")
        XCTAssertTrue(app.buttons["tasks.segment.watching"].waitForExistence(timeout: 5))
        select("mine", "我的")
        XCTAssertTrue(glass.waitForExistence(timeout: 5))
        glass.tap()
        XCTAssertTrue(app.descendants(matching: .any)["appearance.theme.preview.active"].firstMatch.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        select("launchpad", "启动台")
        select("mine", "我的")
        XCTAssertTrue(glass.waitForExistence(timeout: 5))
        capture(evidence)
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(route.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))
    }

    func testLicenseBackAndLongNoticeAccessibility() {
        continueAfterFailure = false
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = pad ? .landscapeLeft : .portrait
        let app = launch("launchpad-root", extra: stackedLanguage + ["--offline-ui-tabs",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"])
        defer { app.terminate() }
        let mine = pad ? app.buttons["ipad.sidebar.item.mine"] : app.tabBars.buttons["我的"]
        if pad && !mine.exists { app.buttons["ipad.sidebar.toggle"].firstMatch.tap() }
        XCTAssertTrue(mine.waitForExistence(timeout: 8))
        mine.tap()
        let entry = app.buttons["mine.settings.licenses"]
        for _ in 0..<4 where !entry.isHittable { app.swipeUp() }
        XCTAssertTrue(entry.isHittable)
        entry.tap()
        let back = app.navigationBars.buttons["BackButton"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), app.debugDescription)
        if pad {
            XCTAssertGreaterThan(app.windows.firstMatch.frame.width, app.windows.firstMatch.frame.height)
            if app.buttons["ipad.sidebar.collapse"].exists { app.buttons["ipad.sidebar.collapse"].tap() }
            let sidebar = app.buttons["ipad.sidebar.toggle"].firstMatch
            XCTAssertTrue(sidebar.waitForExistence(timeout: 5))
            XCTAssertFalse(back.frame.intersects(sidebar.frame))
        }
        capture("a5-license-list-back")
        back.tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()

        let ffmpeg = app.buttons.matching(identifier: "mine.licenses.dependency")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "FFmpegKit")).firstMatch
        XCTAssertTrue(ffmpeg.waitForExistence(timeout: 5))
        ffmpeg.tap()
        let notice = app.scrollViews["mine.licenses.detail"].firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 8))
        let start = Date()
        let paragraphs = notice.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "mine.licenses.notice.paragraph."))
        let first = paragraphs.firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertTrue(first.label.contains("GNU GENERAL PUBLIC LICENSE"), first.label)
        let renderedNodes = Array(paragraphs.allElementsBoundByIndex.prefix(4))
        XCTAssertGreaterThan(renderedNodes.count, 1)
        XCTAssertEqual(Set(renderedNodes.map(\.identifier)).count, renderedNodes.count)
        XCTAssertTrue(renderedNodes.allSatisfy { $0.label.count <= 768 })
        let querySeconds = Date().timeIntervalSince(start)
        print("FFmpegKit AX first paragraph query \(querySeconds)s")
        XCTAssertLessThan(querySeconds, 20)
        XCTAssertTrue(app.buttons["mine.licenses.copy_notice"].exists)
        capture("a4-ffmpeg-gpl-start")
        let last = paragraphs.matching(NSPredicate(format: "label CONTAINS %@", "why-not-lgpl.html")).firstMatch
        for _ in 0..<70 where !last.isHittable { notice.swipeUp(velocity: .fast) }
        XCTAssertTrue(last.isHittable, "Notice must scroll to the last paragraph")
        capture("a4-ffmpeg-gpl-end")
        back.tap()
        XCTAssertTrue(ffmpeg.waitForExistence(timeout: 5))
    }

    func testStorageFirstEntryFrameSurvivesLocalReadCompletion() {
        continueAfterFailure = false
        defer { XCUIDevice.shared.orientation = .portrait }
        for (orientation, type) in [(UIDeviceOrientation.portrait, "UICTContentSizeCategoryL"),
                                    (.landscapeLeft, "UICTContentSizeCategoryAccessibilityXL")] {
            XCUIDevice.shared.orientation = orientation
            let app = launch("home-read-ready", extra: stackedLanguage + [
                "--offline-media-overview", "--offline-storage-read-layout", "-UIPreferredContentSizeCategoryName", type
            ])
            defer { app.terminate() }
            let browse = app.buttons["network.browse.files"]
            let finish = app.buttons["offline.storage.finishRead"]
            XCTAssertTrue(finish.waitForExistence(timeout: 5))
            XCTAssertTrue(browse.isHittable)
            let mediaRecovery = app.buttons["network.browse.mediaRecovery"]
            XCTAssertTrue(mediaRecovery.exists)
            let before = browse.frame
            finish.tap()
            XCTAssertTrue(app.descendants(matching: .any)["network.library.home.read.loading"].firstMatch
                .waitForNonExistence(timeout: 5))
            XCTAssertEqual(browse.frame, before)
            XCTAssertTrue(mediaRecovery.exists)
        }
    }

    func testGlassMediaOverviewAndJellyfinPresentation() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        for mode in ["light", "dark"] {
            let profile = ["--offline-ui-theme", "glassDeck", "--offline-ui-appearance", mode,
                           "--offline-ios-plus-entitlement", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
            let overview = launch("home-read-ready", extra: profile + ["--offline-media-overview"])
            let header = overview.descendants(matching: .any)["network.library.section"].firstMatch
            XCTAssertTrue(header.waitForExistence(timeout: 5), overview.debugDescription)
            XCTAssertGreaterThanOrEqual(header.frame.height, 40)
            for key in ["network.browse.audioStation", "network.library.source"] {
                XCTAssertTrue(overview.buttons[key].firstMatch.isHittable, overview.debugDescription)
            }
            capture("a1-glass-overview-\(mode)")
            overview.terminate()

            let media = launch("launchpad-root", extra: profile + ["--offline-ui-jellyfin-presentation", "--offline-ui-tabs"])
            let search = media.buttons["offline.jellyfin.search"]
            XCTAssertTrue(search.waitForExistence(timeout: 8))
            search.tap()
            XCTAssertTrue(media.searchFields.firstMatch.waitForExistence(timeout: 5))
            let back = media.navigationBars.buttons["BackButton"].firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5), media.debugDescription)
            capture("a6-jellyfin-search-\(mode)")
            back.tap()
            XCTAssertTrue(search.waitForExistence(timeout: 5))
            media.buttons["offline.jellyfin.grid"].tap()
            XCTAssertTrue(media.staticTexts["2026"].waitForExistence(timeout: 5))
            capture("a2-jellyfin-year-\(mode)")
            back.tap()
            media.buttons["offline.jellyfin.favorites"].tap()
            XCTAssertTrue(media.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "在这里快速找到")).firstMatch.waitForExistence(timeout: 5))
            capture("a7-jellyfin-favorites-\(mode)")
            back.tap()
            media.buttons["offline.media.fallback"].tap()
            for section in ["media.item.info", "media.item.actions"] {
                XCTAssertTrue(media.descendants(matching: .any)[section].firstMatch.waitForExistence(timeout: 5))
            }
            capture("a6-fallback-detail-\(mode)")
            media.terminate()
        }
    }

    func testGlassAudioStationAndNavidromeText() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        for mode in ["light", "dark"] {
            let profile = ["--offline-ui-theme", "glassDeck", "--offline-ui-appearance", mode,
                           "--offline-ios-plus-entitlement", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
            let audio = launch("audio-station-scroll", extra: profile + ["--offline-stacked-album-tracks"])
            let albums = audio.descendants(matching: .any)["audiostation.home.category.albums"].firstMatch
            XCTAssertTrue(albums.waitForExistence(timeout: 8))
            albums.tap()
            let album = audio.descendants(matching: .any)["audiostation.category.album.合成专辑 1"].firstMatch
            XCTAssertTrue(album.waitForExistence(timeout: 5))
            album.tap()
            let playAll = audio.buttons["audiostation.collection.play_all"]
            XCTAssertTrue(playAll.waitForExistence(timeout: 5))
            XCTAssertTrue(audio.staticTexts["FLAC"].firstMatch.waitForExistence(timeout: 5))
            capture("a2-audiostation-album-\(mode)")
            audio.terminate()

            let navidrome = launch("audio-station-scroll", extra: profile + ["--offline-navidrome-collections", "--offline-stacked-collection-tracks"])
            let artists = navidrome.descendants(matching: .any)["navidrome.home.category.artists"].firstMatch
            XCTAssertTrue(artists.waitForExistence(timeout: 8))
            capture("a2-navidrome-count-\(mode)")
            artists.tap()
            let artist = navidrome.descendants(matching: .any)["navidrome.category.artist.合成歌手 1"].firstMatch
            XCTAssertTrue(artist.waitForExistence(timeout: 5))
            artist.tap()
            let detail = navidrome.descendants(matching: .any)["navidrome.artist.album.合成专辑 A"].firstMatch
            XCTAssertTrue(detail.waitForExistence(timeout: 5))
            detail.tap()
            let heading = navidrome.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "曲目（")).firstMatch
            XCTAssertTrue(heading.waitForExistence(timeout: 5))
            capture("a2-navidrome-album-\(mode)")
            navidrome.terminate()
        }
    }

    func testStackedAlbumKeepsCoverActionsAndReturnsToCatalog() {
        continueAfterFailure = false
        let wide = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
        let app = launch("audio-station-scroll", extra: stackedLanguage + ["--offline-stacked-album-tracks"])
        defer { app.terminate() }
        setIPadSidebar(in: app, expanded: false)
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
        setIPadSidebar(in: app, expanded: false)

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
            // The sidebar reduces this landscape window's content below 900 pt.
            setIPadSidebar(in: app, expanded: true)
            let collapsed = NSPredicate(format: "exists == false")
            let collapseExpectation = XCTNSPredicateExpectation(predicate: collapsed, object: splitSummary)
            XCTAssertEqual(XCTWaiter.wait(for: [collapseExpectation], timeout: 5), .completed)
            XCTAssertTrue(playAll.exists)
            setIPadSidebar(in: app, expanded: false)
            XCTAssertTrue(splitSummary.waitForExistence(timeout: 5))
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
        setIPadSidebar(in: app, expanded: false)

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
        let attention = app.buttons["launchpad.clean.attention"]
        XCTAssertTrue(resourceLink.waitForExistence(timeout: 8))
        XCTAssertTrue(attention.waitForExistence(timeout: 5))
        capture("stacked-standard")

        resourceLink.tap()
        let resourcePage = app.navigationBars["Nastart Lab"]
        XCTAssertTrue(resourcePage.waitForExistence(timeout: 5))
        resourcePage.buttons.firstMatch.tap()
        XCTAssertTrue(resourceLink.waitForExistence(timeout: 5))

        let favorites = app.buttons["launchpad.stack.group.favorites"]
        let media = app.buttons["launchpad.stack.group.media"]
        XCTAssertTrue(favorites.exists)
        XCTAssertTrue(media.exists)
        let offlineService = app.buttons["launchpad.service.Navidrome"]
        let onlineService = app.buttons["launchpad.service.Jellyfin"]
        XCTAssertTrue(offlineService.waitForExistence(timeout: 5))
        XCTAssertTrue(onlineService.exists)

        attention.tap()
        let list = app.descendants(matching: .any)["launchpad.clean.attention.list"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let navInSheet = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Navidrome")).firstMatch
        XCTAssertTrue(navInSheet.waitForExistence(timeout: 5))
        capture("stacked-attention")
        let doneBtn = app.buttons["action.done"].firstMatch
        let close = doneBtn.exists ? doneBtn : app.navigationBars.buttons.firstMatch
        close.tap()
        XCTAssertTrue(favorites.waitForExistence(timeout: 5))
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
            XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "港湾灯火")).firstMatch.exists)
            XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "剧集 · 2 季")).firstMatch.exists)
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

    func testFolderVideoQueueShowsBothSeekStepsAlongsideQueueTransport() {
        continueAfterFailure = false
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            let orientationArguments = orientation.isLandscape ? ["--offline-video-landscape"] : []
            let app = launch("audio-now-playing", extra: stackedLanguage + [
                "--offline-video-panels", "--offline-video-folder-queue"
            ] + orientationArguments)
            defer { app.terminate() }

            let previous = app.buttons["playback.queue.previous"]
            let next = app.buttons["playback.queue.next"]
            let backward = app.buttons["playback.seek.backward15"]
            let forward = app.buttons["playback.seek.forward15"]
            let timeline = app.descendants(matching: .any)["playback.timeline.seek"].firstMatch
            XCTAssertTrue(previous.waitForExistence(timeout: 5))
            assertPlayerViewport(app, landscape: orientation.isLandscape)
            for button in [previous, next, backward, forward] { XCTAssertTrue(button.isHittable, button.identifier) }
            let frames = [previous, next, backward, forward].map(\.frame)
            for index in frames.indices {
                for other in frames.prefix(index) { XCTAssertFalse(frames[index].intersects(other)) }
            }
            XCTAssertEqual(timeline.value as? String, "00:12")
            forward.tap()
            XCTAssertEqual(timeline.value as? String, "00:27")
            backward.tap()
            XCTAssertEqual(timeline.value as? String, "00:12")
        }
    }

    func testTimelineTapAndDragCommitToTheSamePercentage() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("audio-now-playing", extra: stackedLanguage + [
            "--offline-video-panels", "--offline-video-folder-queue"
        ])
        defer { app.terminate() }
        let timeline = app.descendants(matching: .any)["playback.timeline.seek"].firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 5))
        let duration = app.staticTexts["playback.timeline.duration"].firstMatch
        XCTAssertTrue(duration.exists)
        XCTAssertEqual(duration.label, "02:00")
        func assertClock(near seconds: Int) {
            let result = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
                guard let value = (object as? XCUIElement)?.value as? String else { return false }
                let pieces = value.split(separator: ":").compactMap { Int($0) }
                guard pieces.count == 2 else { return false }
                return abs(pieces[0] * 60 + pieces[1] - seconds) <= 1
            }, object: timeline)
            XCTAssertEqual(XCTWaiter.wait(for: [result], timeout: 5), .completed)
        }
        let half = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let deep = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        deep.tap()
        assertClock(near: 102)
        half.tap()
        assertClock(near: 60)
        half.press(forDuration: 0.1, thenDragTo: deep)
        assertClock(near: 102)
        deep.press(forDuration: 0.1, thenDragTo: half)
        assertClock(near: 60)
    }

    func testVisibleUnknownTimelineExposesPlaceholderAndRejectsSeek() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("audio-now-playing", extra: stackedLanguage + [
            "--offline-video-panels", "--offline-video-folder-queue", "--offline-video-unknown-timeline"
        ])
        defer { app.terminate() }
        let duration = app.staticTexts["playback.timeline.duration"]
        XCTAssertTrue(duration.waitForExistence(timeout: 5))
        XCTAssertEqual(duration.label, "—")
        let timeline = app.descendants(matching: .any)["playback.timeline.seek"].firstMatch
        XCTAssertFalse(timeline.isEnabled)
        XCTAssertEqual(timeline.value as? String, "00:12")
        timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertEqual(timeline.value as? String, "00:12")
    }

    func testDragOnHiddenTimelineDoesNotSeekOnVideoSurface() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("audio-now-playing", extra: stackedLanguage + [
            "--offline-video-panels", "--offline-video-folder-queue"
        ])
        defer { app.terminate() }
        let timeline = app.descendants(matching: .any)["playback.timeline.seek"].firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 5))
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).screenPoint
        let end = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).screenPoint
        let toggle = app.buttons["playback.controls.toggle"]
        let original = timeline.value as? String
        toggle.tap()
        XCTAssertTrue(timeline.waitForNonExistence(timeout: 5))

        let origin = app.coordinate(withNormalizedOffset: .zero)
        let startOffset = CGVector(dx: start.x - origin.screenPoint.x, dy: start.y - origin.screenPoint.y)
        let endOffset = CGVector(dx: end.x - origin.screenPoint.x, dy: end.y - origin.screenPoint.y)
        origin.withOffset(startOffset).press(forDuration: 0.1, thenDragTo: origin.withOffset(endOffset))
        XCTAssertTrue(timeline.waitForExistence(timeout: 5))
        XCTAssertEqual(timeline.value as? String, original)
    }

    func testPreparingTranscodeKeepsModeAndAccessibleValue() {
        continueAfterFailure = false
        let app = launch("audio-now-playing", extra: stackedLanguage + [
            "--offline-video-panels", "--offline-video-preparing-transcode"
        ])
        defer { app.terminate() }
        let status = app.descendants(matching: .any)["playback.buffering.downloadSpeed"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 6))
        let preparing = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            status.value as? String == "转码 10 Mbps · 正在准备转码流…"
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [preparing], timeout: 5), .completed, status.debugDescription)
    }

    func testVideoSubtitleLastRowClearsTimelineAndCanBeSelected() {
        continueAfterFailure = false
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            for type in ["UICTContentSizeCategoryL", "UICTContentSizeCategoryAccessibilityXL"] {
                XCUIDevice.shared.orientation = orientation
                let orientationArguments = orientation.isLandscape ? ["--offline-video-landscape"] : []
                let app = launch("audio-now-playing", extra: stackedLanguage + [
                    "--offline-video-panels", "--offline-video-subtitle-layout",
                    "-UIPreferredContentSizeCategoryName", type
                ] + orientationArguments)
                defer { app.terminate() }
                let menu = app.buttons["playback.subtitleMenu"]
                XCTAssertTrue(menu.waitForExistence(timeout: 5))
                assertPlayerViewport(app, landscape: orientation.isLandscape)
                menu.tap()
                let last = app.buttons["playback.subtitles.track.10"]
                let scroll = app.scrollViews["playback.subtitles.trackList"]
                XCTAssertTrue(scroll.waitForExistence(timeout: 5))
                let compactLandscape = orientation.isLandscape && app.windows.firstMatch.frame.height <= 440
                if compactLandscape {
                    XCTAssertGreaterThanOrEqual(scroll.frame.height, 90)
                    XCTAssertTrue(app.buttons["playback.subtitles.track.1"].isHittable)
                }
                let timeline = app.descendants(matching: .any)["playback.timeline.seek"].firstMatch
                let beforeScroll = timeline.value as? String
                func visibleTrackFrame() -> CGRect {
                    last.frame.intersection(scroll.frame).intersection(app.windows.firstMatch.frame)
                }
                for _ in 0..<8 {
                    if last.isHittable, visibleTrackFrame().height >= 22, last.frame.maxY < timeline.frame.minY { break }
                    scroll.swipeUp()
                }
                XCTAssertTrue(last.isHittable)
                let trackFrame = last.frame
                let visible = visibleTrackFrame()
                XCTAssertGreaterThanOrEqual(visible.height, 22)
                XCTAssertLessThan(trackFrame.maxY, timeline.frame.minY)
                XCTAssertEqual(timeline.value as? String, beforeScroll)
                // The AX row may extend past the ScrollView's clipping edge.
                // Tap the visible row, preserving the same track-selection assertion.
                let rowTarget = CGVector(dx: (visible.midX - trackFrame.minX) / trackFrame.width,
                                         dy: (visible.midY - trackFrame.minY) / trackFrame.height)
                last.coordinate(withNormalizedOffset: rowTarget).tap()
                XCTAssertTrue(app.buttons["playback.accessory.close"].waitForNonExistence(timeout: 5),
                              "Subtitle row selection failed in \(orientation), \(type), visible area \(visible)")
                menu.tap()
                for _ in 0..<8 where !last.isHittable { scroll.swipeUp() }
                XCTAssertTrue(last.isSelected)
            }
        }
    }

    private func assertPlayerViewport(_ app: XCUIApplication, landscape: Bool) {
        let window = app.windows.firstMatch
        let orientation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let viewport = window.frame
            return !viewport.isEmpty && (viewport.width > viewport.height) == landscape
        }, object: window)
        XCTAssertEqual(XCTWaiter.wait(for: [orientation], timeout: 5), .completed)
    }

    func testVideoSubtitleSelectionAutoDismissesPanelAndReopensCleanly() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let app = launch("audio-now-playing", extra: stackedLanguage + [
            "--offline-video-panels"
        ])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }

        let subtitles = app.buttons["playback.subtitleMenu"]
        let close = app.buttons["playback.accessory.close"]
        XCTAssertTrue(subtitles.waitForExistence(timeout: 10))
        subtitles.tap()

        let track1 = app.buttons["playback.subtitles.track.1"]
        let off = app.buttons["playback.subtitles.off"]
        XCTAssertTrue(track1.waitForExistence(timeout: 5))
        XCTAssertTrue(track1.isSelected)
        XCTAssertTrue(off.waitForExistence(timeout: 5))

        // Selecting "关闭字幕" must auto-dismiss the subtitle panel so controls are not obstructed.
        off.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(subtitles.isHittable)

        // Reopen and verify "off" is selected, then switch to another subtitle language and verify auto-dismiss.
        subtitles.tap()
        XCTAssertTrue(off.waitForExistence(timeout: 5))
        XCTAssertTrue(off.isSelected)
        let track2 = app.buttons["playback.subtitles.track.2"]
        XCTAssertTrue(track2.waitForExistence(timeout: 5))
        track2.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(subtitles.isHittable)

        subtitles.tap()
        XCTAssertTrue(track2.waitForExistence(timeout: 5))
        XCTAssertTrue(track2.isSelected)
        close.tap()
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
        try verifyAudioQueueEditing(orientation: UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait)
    }

    func testAudioQueueEditingInIPadPortrait() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        try verifyAudioQueueEditing(orientation: .portrait)
    }

    private func verifyAudioQueueEditing(orientation: UIDeviceOrientation) throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = orientation
        let app = launch("audio-now-playing", extra: ["-AppleLanguages", "(zh-Hans)"])
        defer { app.terminate() }
        let play = app.buttons["audio.player.play_pause"]
        XCTAssertTrue(play.wait(for: \.label, toEqual: "暂停", timeout: 8))
        play.tap()
        XCTAssertTrue(play.wait(for: \.label, toEqual: "播放", timeout: 5))
        let elapsed = app.staticTexts["audio.player.elapsed"].label
        let window = app.windows.firstMatch.frame
        XCTAssertEqual(window.width > window.height, orientation == .landscapeLeft, "\(window)")
        app.buttons["playback.queue.open"].tap()
        let current = app.buttons["playback.queue.current"]
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        let title = current.label
        let queueList = app.collectionViews["audio.player.queue"].firstMatch
        XCTAssertTrue(queueList.waitForExistence(timeout: 5))
        let currentCell = queueList.cells.containing(.button, identifier: "playback.queue.current").firstMatch
        let currentDuration = currentCell.staticTexts["playback.queue.duration"]
        XCTAssertTrue(currentDuration.wait(for: \.label, toEqual: "01:30", timeout: 5))
        let removeButtons = app.buttons.matching(identifier: "playback.queue.remove")
        func removeButton(for track: String) -> XCUIElement {
            removeButtons.matching(NSPredicate(format: "label == %@", "删除 \(track)")).firstMatch
        }
        func track(_ title: String) -> XCUIElement {
            app.buttons.matching(identifier: "playback.queue.item")
                .matching(NSPredicate(format: "label == %@", title)).firstMatch
        }
        let removedTitle = "合成曲目 6"
        let followingTitle = "合成曲目 7"
        let removed = track(removedTitle)
        let following = track(followingTitle)
        XCTAssertTrue(removed.exists)
        XCTAssertTrue(following.exists)
        XCTAssertLessThan(current.frame.midY, removed.frame.midY)
        XCTAssertLessThan(removed.frame.midY, following.frame.midY)
        let columnOrigin = queueList.frame.maxX - 126
        func durationRightEdge() throws -> Int {
            let screen = XCUIScreen.main.screenshot().image
            let viewport = app.frame
            let scaleX = screen.size.width / viewport.width
            let scaleY = screen.size.height / viewport.height
            let width = 83
            let height = 22
            let x = columnOrigin - viewport.minX
            let y = current.frame.midY - viewport.minY - CGFloat(height) / 2
            print("Queue duration probe viewport=\(viewport) image=\(screen.size) queue=\(queueList.frame) row=\(current.frame) origin=\(x),\(y)")
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let strip = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
                context.cgContext.translateBy(x: -x, y: -y)
                context.cgContext.scaleBy(x: 1 / scaleX, y: 1 / scaleY)
                screen.draw(at: .zero)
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
        let close = app.buttons["audio.player.queue.close"]
        XCTAssertEqual(close.label, "关闭")
        XCTAssertFalse(removeButtons.firstMatch.exists)
        capture("Audio queue before edit")
        let before = try durationRightEdge()
        let durationFrameBefore = currentDuration.frame
        XCTAssertTrue(currentDuration.isHittable)
        edit.tap()
        XCTAssertTrue(edit.wait(for: \.label, toEqual: "完成", timeout: 5), app.debugDescription)
        XCTAssertEqual(close.label, "关闭")
        XCTAssertFalse(close.frame.intersects(edit.frame))
        let editing = try durationRightEdge()
        XCTAssertEqual(editing, before, accuracy: 1)
        XCTAssertEqual(current.label, title)
        print("Queue AX duration before=\(durationFrameBefore) editing=\(currentDuration.frame)")
        XCTAssertEqual(currentDuration.frame.maxX, durationFrameBefore.maxX, accuracy: 1)
        let queueViewport = queueList.frame.insetBy(dx: -1, dy: -1)
        var validatedRows = 0
        for row in queueList.cells.allElementsBoundByIndex {
            guard queueViewport.contains(row.frame) else { continue }
            let duration = row.staticTexts["playback.queue.duration"]
            guard duration.exists else { continue }
            let currentButton = row.buttons["playback.queue.current"]
            let trackButton = currentButton.exists ? currentButton : row.buttons["playback.queue.item"]
            let remove = row.buttons["playback.queue.remove"]
            XCTAssertTrue(remove.isHittable, trackButton.label)
            XCTAssertTrue(duration.isHittable, trackButton.label)
            let handle = try XCTUnwrap(row.buttons.allElementsBoundByIndex.last { $0.frame.minX > duration.frame.maxX })
            XCTAssertTrue(handle.isHittable)
            print("Queue AX cell=\(row.frame) select=\(trackButton.frame) duration=\(duration.frame) remove=\(remove.frame) handle=\(handle.frame)")
            XCTAssertLessThanOrEqual(remove.frame.maxX, trackButton.frame.minX + 1)
            XCTAssertLessThanOrEqual(trackButton.frame.maxX, duration.frame.minX + 1)
            XCTAssertLessThan(duration.frame.maxX, handle.frame.minX)
            XCTAssertEqual(trackButton.frame.midY, row.frame.midY, accuracy: 1)
            XCTAssertGreaterThanOrEqual(trackButton.frame.height, remove.frame.height - 1)
            XCTAssertEqual(duration.frame.midY, remove.frame.midY, accuracy: 1)
            validatedRows += 1
        }
        XCTAssertGreaterThanOrEqual(validatedRows, 2)
        capture("Audio queue editing")
        Thread.sleep(forTimeInterval: 10)
        edit.tap()
        XCTAssertTrue(edit.wait(for: \.label, toEqual: "编辑", timeout: 5))
        XCTAssertFalse(removeButtons.firstMatch.exists)
        XCTAssertEqual(current.label, title)
        XCTAssertLessThan(current.frame.midY, removed.frame.midY)
        XCTAssertLessThan(removed.frame.midY, following.frame.midY)
        XCTAssertEqual(try durationRightEdge(), before, accuracy: 1)
        XCTAssertEqual(currentDuration.frame.maxX, durationFrameBefore.maxX, accuracy: 1)
        capture("Audio queue after edit")

        edit.tap()
        let remove = removeButton(for: removedTitle)
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        XCTAssertTrue(remove.isHittable)
        remove.tap()
        XCTAssertTrue(removed.waitForNonExistence(timeout: 5))
        XCTAssertEqual(current.label, title)
        XCTAssertTrue(following.exists)
        XCTAssertLessThan(current.frame.midY, following.frame.midY)
        edit.tap()
        XCTAssertTrue(edit.wait(for: \.label, toEqual: "编辑", timeout: 5))
        XCTAssertEqual(try durationRightEdge(), before, accuracy: 1)
        capture("Audio queue after removing inactive track")
        close.tap()
        XCTAssertTrue(play.isHittable)
        XCTAssertEqual(play.label, "播放")
        XCTAssertEqual(app.staticTexts["audio.player.elapsed"].label, elapsed)
    }

    func testAudioQueueEditingCanRemoveItsOnlyTrack() {
        continueAfterFailure = false
        let app = launch("audio-now-playing", extra: ["--audio-single", "-AppleLanguages", "(zh-Hans)"])
        defer { app.terminate() }
        let open = app.buttons["playback.queue.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        let edit = app.buttons["audio.player.queue.edit"]
        XCTAssertTrue(edit.wait(for: \.label, toEqual: "编辑", timeout: 5))
        edit.tap()
        let remove = app.buttons["playback.queue.remove"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        XCTAssertTrue(app.buttons["playback.queue.current"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["audio.player.play_pause"].waitForNonExistence(timeout: 5))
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

        let visibleCover = first.frame.intersection(scroll.frame)
        XCTAssertGreaterThan(visibleCover.height, 20)
        let point = CGVector(dx: visibleCover.midX - app.frame.minX, dy: visibleCover.midY - app.frame.minY)
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(point)
        // Discovery is the last section. Drag back toward the top of the page so
        // the assertion has room even when the list is already at its bottom.
        let beforeDrag = homeOffset(app)
        XCTAssertLessThan(beforeDrag, -35)
        drag(from: start, to: start.withOffset(CGVector(dx: 0, dy: 130)))
        XCTAssertGreaterThan(homeOffset(app), beforeDrag + 35)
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
        let content = app.scrollViews["audiostation.home.scroll"].firstMatch
        XCTAssertTrue(content.exists)
        XCTAssertGreaterThanOrEqual(search.frame.width, content.frame.width - 48)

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
        let sidebar = app.buttons["ipad.sidebar.collapse"].firstMatch
        XCTAssertTrue(sidebar.waitForExistence(timeout: 8))
        let header = app.buttons["audiostation.home.albums.all"]
        XCTAssertTrue(header.waitForExistence(timeout: 8))
        let albumCards = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@",
            "audiostation.home.album."))
        XCTAssertGreaterThanOrEqual(albumCards.allElementsBoundByIndex.filter(\.isHittable).count, 3)
        capture("Native Audio Station iPad landscape")
        let content = app.scrollViews["audiostation.home.scroll"].firstMatch
        let expandedX = content.frame.minX
        let expandedWidth = content.frame.width
        setIPadSidebar(in: app, expanded: false)
        XCTAssertGreaterThan(expandedX - content.frame.minX, 80)
        XCTAssertGreaterThan(content.frame.width - expandedWidth, 80)
        checkHomeDrags(app)
        setIPadSidebar(in: app, expanded: true)
        XCTAssertEqual(content.frame.minX, expandedX, accuracy: 2)
        XCTAssertEqual(content.frame.width, expandedWidth, accuracy: 2)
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
                let colors: UnsafeMutableBufferPointer<UInt8> = buffer.bindMemory(to: UInt8.self)
                var matchCount = 0
                for index in stride(from: 0, to: colors.count, by: 4) {
                    let red = Int(colors[index])
                    let green = Int(colors[index + 1])
                    let blue = Int(colors[index + 2])
                    if pixel(red, green, blue) {
                        matchCount += 1
                        if matchCount > 30 {
                            return true
                        }
                    }
                }
                return false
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
        let app = launch("stacked-series-path", extra: stackedLanguage + ["--offline-ui-p1-narrow"])
        defer { app.terminate() }
        let navigationBar = app.navigationBars.firstMatch
        XCTAssertTrue(navigationBar.waitForExistence(timeout: 8))
        XCTAssertLessThan(navigationBar.frame.width, 900, "The fixture must propose a narrow content width")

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

        // Also confirm Launchpad root renders in 栈列 directly under Free entitlement using unified structure.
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
        XCTAssertFalse(app.buttons["launchpad.search.cancel"].isHittable)
        detailBack.tap()
        XCTAssertTrue(app.navigationBars["搜索"].waitForExistence(timeout: 5), app.debugDescription)
        let cancelSearch = app.navigationBars["搜索"].buttons["launchpad.search.cancel"]
        XCTAssertEqual(cancelSearch.label, "取消")
        cancelSearch.tap()
        XCTAssertTrue(cancelSearch.waitForNonExistence(timeout: 5))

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

    func testMediaCoverCloseReturnsToServiceDetail() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = launch("launchpad-root", extra: stackedLanguage + ["--offline-ui-tabs"])
        defer { app.terminate() }

        let jellyfin = app.buttons["launchpad.service.Jellyfin"].firstMatch
        for _ in 0..<4 where !jellyfin.isHittable { app.swipeUp() }
        XCTAssertTrue(jellyfin.isHittable, app.debugDescription)
        jellyfin.tap()
        let library = app.buttons["媒体资源库"].firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: 5), app.debugDescription)
        library.tap()
        let close = app.buttons["media.library.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(close.label, "关闭")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(library.isHittable)
        XCTAssertTrue(stackedNavigationBack(in: app).isHittable)
    }

    func testWebCloseAndStreamCancelAreSeparate() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let website = try NavigationWebsite()
        defer { website.stop() }
        let tablet = UIDevice.current.userInterfaceIdiom == .pad
        let app = launch("launchpad-root", extra: stackedLanguage + (tablet ? ["--offline-ui-unconnected"] : []))
        defer { app.terminate() }

        let more = app.buttons["launchpad.more.menu"]
        XCTAssertTrue(more.waitForExistence(timeout: 8))
        more.tap()
        let addService = app.buttons["手动添加服务"]
        XCTAssertTrue(addService.waitForExistence(timeout: 5))
        addService.tap()
        let name = app.textFields["服务名称"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Navigation Web")
        let address = app.textFields["例如：http://192.168.1.10:8123"]
        address.tap()
        address.typeText(website.address)
        app.navigationBars["手动添加服务"].buttons["保存"].tap()
        XCTAssertTrue(more.waitForExistence(timeout: 5))

        app.navigationBars.buttons["搜索"].tap()
        let query = app.textFields["搜索服务"]
        XCTAssertTrue(query.waitForExistence(timeout: 5))
        query.tap()
        query.typeText("Navigation Web")
        let service = app.cells.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Navigation Web")).firstMatch
        XCTAssertTrue(service.waitForExistence(timeout: 5))
        service.tap()
        let openWeb = app.buttons["App 内打开"].firstMatch
        XCTAssertTrue(openWeb.waitForExistence(timeout: 5))
        openWeb.tap()
        let webClose = app.buttons["service.web.close"]
        XCTAssertTrue(webClose.waitForExistence(timeout: 5))
        XCTAssertEqual(webClose.label, "关闭")

        let websiteUI = app.webViews.firstMatch
        let startPage = websiteUI.staticTexts["Navigation first page"]
        let nextPage = websiteUI.staticTexts["Navigation second page"]
        let browserMenu = app.buttons["更多浏览器操作"]
        XCTAssertTrue(startPage.waitForExistence(timeout: 8), app.debugDescription)
        websiteUI.links["Next test page"].tap()
        XCTAssertTrue(nextPage.waitForExistence(timeout: 5))
        browserMenu.tap()
        app.buttons["后退"].tap()
        XCTAssertTrue(startPage.waitForExistence(timeout: 5))
        XCTAssertTrue(webClose.isHittable)
        browserMenu.tap()
        app.buttons["前进"].tap()
        XCTAssertTrue(nextPage.waitForExistence(timeout: 5))

        let cancel = app.buttons["service.web.stream.cancel"]
        func openStream() {
            browserMenu.tap()
            app.buttons["打开媒体串流"].tap()
            XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        }
        func dragSheetDown() {
            let navigationBar = app.navigationBars["打开媒体串流"]
            let origin = navigationBar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
            let destination = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            origin.press(forDuration: 0.05, thenDragTo: destination, withVelocity: .fast, thenHoldForDuration: 0)
        }
        openStream()
        dragSheetDown()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        XCTAssertTrue(nextPage.isHittable)

        openStream()
        let stream = app.textFields["https://nas.example/media/stream.m3u8"]
        let draft = "http://127.0.0.1/video.mp4"
        stream.tap()
        stream.typeText(draft)
        XCTAssertEqual(stream.value as? String, draft)
        dragSheetDown()
        XCTAssertTrue(cancel.isHittable)
        XCTAssertEqual(stream.value as? String, draft)
        XCTAssertEqual(cancel.label, "取消")
        capture("web-stream-draft-retained")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        XCTAssertTrue(nextPage.isHittable)
        XCTAssertTrue(webClose.isHittable)
        webClose.tap()
        XCTAssertTrue(webClose.waitForNonExistence(timeout: 5))
        XCTAssertTrue(openWeb.isHittable)

        if !tablet {
            let nativeBack = app.navigationBars["Navigation Web"].buttons["BackButton"]
            XCTAssertTrue(nativeBack.wait(for: \.isHittable, toEqual: true, timeout: 5))
            let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.48))
                .withOffset(CGVector(dx: 8, dy: 0))
            let inside = app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.48))
            edge.press(forDuration: 0.04, thenDragTo: inside, withVelocity: .fast, thenHoldForDuration: 0)
            XCTAssertTrue(query.waitForExistence(timeout: 5))
            XCTAssertTrue(service.isHittable)
        }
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
        XCTAssertTrue(discovery.waitForExistence(timeout: 5), connectApp.debugDescription)

        // Verify separated Agent entry lives clearly under Advanced Options (not DSM quick import).
        let advanced = connectApp.buttons["connect.section.advanced.toggle"]
        let submitForScroll = connectApp.buttons["connect.form.submit"]
        func resolveFormContainer() -> XCUIElement {
            let collection = connectApp.collectionViews.firstMatch
            if collection.exists { return collection }
            let table = connectApp.tables.firstMatch
            if table.exists { return table }
            return connectApp.scrollViews.firstMatch
        }
        func swipeFormSafely(up: Bool) {
            let filesList = resolveFormContainer()
            guard filesList.waitForExistence(timeout: 2) else {
                if up { connectApp.swipeUp() } else { connectApp.swipeDown() }
                return
            }
            let listFrame = filesList.frame
            guard listFrame.height > 120 else {
                if up { filesList.swipeUp(velocity: .slow) } else { filesList.swipeDown(velocity: .fast) }
                return
            }
            // Start drags strictly above the bottom CTA/error inset and below the nav header.
            let inlineErrorTop = connectApp.descendants(matching: .any)["connect.inline.error"].firstMatch
            let safeBottomCandidate: CGFloat
            if inlineErrorTop.exists && !inlineErrorTop.frame.isEmpty {
                safeBottomCandidate = inlineErrorTop.frame.minY - 24
            } else if submitForScroll.exists && !submitForScroll.frame.isEmpty {
                safeBottomCandidate = submitForScroll.frame.minY - 24
            } else {
                safeBottomCandidate = listFrame.maxY - 24
            }
            let navMaxY = connectApp.navigationBars["连接 NAS"].exists
                ? connectApp.navigationBars["连接 NAS"].frame.maxY
                : listFrame.minY
            let topY = max(listFrame.minY + 72, navMaxY + 28)
            let bottomY = max(topY + 80, min(listFrame.maxY - 24, safeBottomCandidate))
            let midX = listFrame.midX
            let downStartY = min(bottomY - 60, topY + (bottomY - topY) * 0.28)
            let start = connectApp.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: midX, dy: up ? bottomY - 16 : downStartY))
            let end = connectApp.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: midX, dy: up ? topY + 12 : bottomY - 16))
            start.press(forDuration: 0.03, thenDragTo: end, withVelocity: up ? .slow : .fast, thenHoldForDuration: 0)
        }
        for _ in 0..<6 {
            let obstructedByBottomBar = submitForScroll.exists && advanced.exists && advanced.frame.maxY >= submitForScroll.frame.minY - 8
            if advanced.isHittable && !obstructedByBottomBar { break }
            swipeFormSafely(up: true)
        }
        XCTAssertTrue(advanced.waitForExistence(timeout: 5), connectApp.debugDescription)
        let separateAgent = connectApp.buttons["connect.agent.separate_entry"]
        for _ in 0..<3 where !separateAgent.exists {
            advanced.tap()
            _ = separateAgent.waitForExistence(timeout: 2)
        }
        for _ in 0..<5 where !separateAgent.isHittable {
            swipeFormSafely(up: true)
        }
        XCTAssertTrue(separateAgent.waitForExistence(timeout: 5), connectApp.debugDescription)
        for _ in 0..<8 where !discovery.isHittable {
            swipeFormSafely(up: false)
        }

        // Fill fields with keyboard active at Accessibility Size 10 and confirm primary CTA stays reachable.
        let hostField = connectApp.textFields["connect.field.host"]
        let fallbackHost = connectApp.textFields.element(boundBy: 0)
        let targetHost = hostField.exists ? hostField : fallbackHost
        for _ in 0..<6 {
            let obstructed = submitForScroll.exists && targetHost.exists && targetHost.frame.maxY >= submitForScroll.frame.minY - 8
            if targetHost.isHittable && !obstructed { break }
            swipeFormSafely(up: true)
        }
        XCTAssertTrue(targetHost.waitForExistence(timeout: 5))
        targetHost.tap()
        targetHost.typeText("nas.example.com")
        capture("p0-after-connect-keyboard")
        let submit = connectApp.buttons["connect.form.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertTrue(connectApp.frame.contains(submit.frame), "Primary connect button must not be covered by keyboard")
        targetHost.typeText("\n")

        let accountField = connectApp.textFields["connect.field.account"]
        for _ in 0..<6 {
            let obstructed = submitForScroll.exists && accountField.exists && accountField.frame.maxY >= submitForScroll.frame.minY - 8
            if accountField.isHittable && !obstructed { break }
            swipeFormSafely(up: true)
        }
        XCTAssertTrue(accountField.waitForExistence(timeout: 5))
        accountField.tap()
        accountField.typeText("admin\n")

        let passwordField = connectApp.secureTextFields["connect.field.password"]
        let anyPassword = passwordField.exists ? passwordField : connectApp.secureTextFields.firstMatch
        for _ in 0..<6 {
            let obstructed = submitForScroll.exists && anyPassword.exists && anyPassword.frame.maxY >= submitForScroll.frame.minY - 8
            if anyPassword.isHittable && !obstructed { break }
            swipeFormSafely(up: true)
        }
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
        for _ in 0..<10 where !targetHost.exists { swipeFormSafely(up: false) }
        XCTAssertEqual(targetHost.value as? String, "nas.example.com")
        for _ in 0..<8 where !accountField.exists { swipeFormSafely(up: true) }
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
            if profile == "light" {
                let netHeader = devices.staticTexts["当前连接"].firstMatch
                if netHeader.waitForExistence(timeout: 4) {
                    XCTAssertEqual(netHeader.frame.minY - networkNav.frame.maxY, 16.0, accuracy: 2.0, "Network section 0 header must start ~16pt below nav bar")
                    XCTAssertLessThanOrEqual(netHeader.frame.height, 34.0, "Network section 0 header height must stay compact")
                }
            }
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
            if profile == "light" {
                let diagBar = mine.navigationBars.firstMatch
                let diagHeader = mine.staticTexts["快捷操作"].firstMatch
                if diagHeader.waitForExistence(timeout: 4) && diagBar.exists {
                    XCTAssertEqual(diagHeader.frame.minY - diagBar.frame.maxY, 16.0, accuracy: 2.0, "Diagnostics section 0 header must start ~16pt below nav bar")
                    XCTAssertLessThanOrEqual(diagHeader.frame.height, 34.0, "Diagnostics section 0 header height must stay compact")
                }
            }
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

    func testMainPageSpacingMeasurements() throws {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let settings = ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light",
                        "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        let launchpad = launch("launchpad-root", extra: settings)
        let media = launchpad.buttons["launchpad.open.networkLibrary"]
        XCTAssertTrue(media.waitForExistence(timeout: 8))
        let summary = launchpad.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
        measurePageRhythm("launchpad", app: launchpad, title: "启动台", first: summary, firstCard: media)
        capture("rhythm-launchpad")
        media.tap()
        let storageHeader = launchpad.descendants(matching: .any)["network.library.section"].firstMatch
        XCTAssertTrue(storageHeader.waitForExistence(timeout: 6))
        print("PAGE_RHYTHM media navBottom=\(launchpad.navigationBars.firstMatch.frame.maxY) section=\(storageHeader.frame)")
        capture("rhythm-storage")
        launchpad.terminate()

        let devices = launch("devices-root", extra: settings)
        let resources = devices.staticTexts["资源"].firstMatch
        let files = devices.buttons["devices.files.open"]
        XCTAssertTrue(files.waitForExistence(timeout: 8))
        let firstResource = try XCTUnwrap(devices.cells.allElementsBoundByIndex.first { cell in
            cell.frame.minY >= resources.frame.maxY - 1 && cell.frame.height >= 56
        })
        measurePageRhythm("devices", app: devices, title: "设备", first: resources, firstCard: firstResource)
        capture("rhythm-devices")
        devices.terminate()

        let tasks = launch("tasks-root", extra: settings + ["--offline-ui-p1-tasks"])
        let watching = tasks.buttons["tasks.segment.watching"]
        XCTAssertTrue(watching.waitForExistence(timeout: 8))
        measurePageRhythm("tasks", app: tasks, title: "事项", first: watching, firstCard: tasks.cells.firstMatch)
        capture("rhythm-tasks")
        tasks.terminate()

        for accessibility in [false, true] {
            let dynamicType = accessibility ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"] : []
            let app = launch("launchpad-root", extra: settings + ["--offline-ui-mine-root"] + dynamicType)
            let plus = app.buttons["mine.settings.plus"]
            XCTAssertTrue(plus.waitForExistence(timeout: 8))
            let account = app.descendants(matching: .any)["mine.section.account"].firstMatch
            let secondHeader = app.descendants(matching: .any)["mine.section.preferences"].firstMatch
            let preceding = app.cells.containing(.button, identifier: "mine.settings.icloud").firstMatch
            let following = app.cells.containing(.button, identifier: "mine.settings.appearance").firstMatch
            let tag = accessibility ? "axl" : "default"
            measurePageRhythm("mine-\(tag)", app: app, title: "我的", first: account,
                              firstCard: app.cells.containing(.button, identifier: "mine.settings.plus").firstMatch)
            if preceding.exists && secondHeader.exists && following.exists {
                print("PAGE_RHYTHM mine-\(tag) nextHeading=\(secondHeader.frame) betweenCards=\(following.frame.minY - preceding.frame.maxY) headerToNextCard=\(following.frame.minY - secondHeader.frame.maxY)")
            }
            capture("rhythm-mine-\(tag)")
            app.terminate()
        }
    }

    private func measurePageRhythm(_ name: String, app: XCUIApplication, title: String, first: XCUIElement, firstCard: XCUIElement) {
        XCTAssertTrue(first.exists, name)
        let bar = app.navigationBars.firstMatch
        XCTAssertTrue(bar.exists, name)
        let titleFrame = bar.staticTexts[title].firstMatch
        let titleBox = titleFrame.exists ? String(describing: titleFrame.frame) : "not exposed"
        let cardBox = firstCard.exists ? String(describing: firstCard.frame) : "not exposed"
        XCTAssertEqual(first.frame.minY - bar.frame.maxY, 16, accuracy: 2, name)
        print("PAGE_RHYTHM \(name) window=\(app.windows.firstMatch.frame) bar=\(bar.frame) title=\(titleBox) first=\(first.frame) firstCard=\(cardBox) navToFirst=\(first.frame.minY - bar.frame.maxY)")
    }

    func testMinePreferencesGroupsAndDisconnectConfirmation() {
        continueAfterFailure = false
        let orientations: [UIDeviceOrientation] = UIDevice.current.userInterfaceIdiom == .pad
            ? [.portrait, .landscapeLeft] : [.portrait]
        let groups: [(String, [String])] = [
            ("mine.section.account", ["mine.settings.plus", "mine.plus.debug_toggle", "mine.settings.icloud"]),
            ("mine.section.preferences", ["mine.settings.appearance", "mine.settings.player", "mine.settings.privacy"]),
            ("mine.section.support", ["mine.settings.help", "mine.settings.licenses"]),
            ("mine.section.nas_connection", ["mine.sign_out.action"])
        ]
        for orientation in orientations {
            XCUIDevice.shared.orientation = orientation
            for accessibility in [false, true] {
                let language = ["--offline-ui-mine-root", "--offline-ui-theme", "cleanGrid",
                                "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
                let type = accessibility ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"] : []
                let app = launch("launchpad-root", extra: language + type)
                defer { app.terminate() }
                XCTAssertTrue(app.buttons["mine.settings.plus"].waitForExistence(timeout: 8))
                let list = app.collectionViews.firstMatch
                let barBottom = app.navigationBars.firstMatch.frame.maxY
                for (headerID, rowIDs) in groups {
                    let header = app.descendants(matching: .any)[headerID].firstMatch
                    for _ in 0..<6 where !header.exists || header.frame.minY > list.frame.maxY {
                        list.swipeUp(velocity: .slow)
                    }
                    XCTAssertTrue(header.exists, headerID)
                    var lastY = header.frame.minY - list.frame.minY
                    for identifier in rowIDs {
                        let row = app.descendants(matching: .any)[identifier].firstMatch
                        let layoutBeforeScroll = row.exists && row.isHittable
                        if layoutBeforeScroll {
                            XCTAssertGreaterThan(row.frame.minY - list.frame.minY, lastY, identifier)
                        }
                        for _ in 0..<6 where !row.isHittable {
                            list.swipeUp(velocity: .slow)
                        }
                        XCTAssertTrue(row.isHittable, identifier)
                        XCTAssertGreaterThanOrEqual(row.frame.maxY, barBottom, identifier)
                        lastY = row.frame.minY - list.frame.minY
                    }
                }

                let disconnect = app.buttons["mine.sign_out.action"]
                XCTAssertTrue(disconnect.isEnabled)
                let tag = "\(orientation.rawValue)-\(accessibility ? "axl" : "default")"
                capture("rhythm-mine-nas-\(tag)")
                disconnect.tap()
                let prompt = app.staticTexts["断开 NAS？"].firstMatch
                XCTAssertTrue(prompt.waitForExistence(timeout: 5))
                let action = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "断开 NAS", "mine.sign_out.action")).firstMatch
                XCTAssertTrue(action.isHittable)
                capture("rhythm-mine-disconnect-\(tag)")
                let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["取消", "Cancel"])).firstMatch
                if cancel.isHittable {
                    cancel.tap()
                } else {
                    // The popover can cover the navigation bar. Tap the outer margin below it.
                    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.55)).tap()
                }
                XCTAssertTrue(prompt.waitForNonExistence(timeout: 5))
                XCTAssertTrue(disconnect.isEnabled)
            }
        }
    }

    func testSettingsTypographyRemainsReachableAcrossWidths() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let orientations: [UIDeviceOrientation] = isPad ? [.portrait, .landscapeLeft] : [.portrait]
        for orientation in orientations {
            XCUIDevice.shared.orientation = orientation
            for accessibility in [false, true] {
                var arguments = ["--offline-ui-mine-root", "--offline-ui-theme", "cleanGrid",
                                 "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
                if accessibility {
                    arguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
                }
                let app = launch("launchpad-root", extra: arguments)
                let viewport = app.windows.firstMatch.frame
                XCTAssertEqual(viewport.width > viewport.height, orientation == .landscapeLeft, "\(viewport)")
                for identifier in ["mine.settings.plus", "mine.settings.appearance"] {
                    let row = app.descendants(matching: .any)[identifier].firstMatch
                    XCTAssertTrue(row.waitForExistence(timeout: 8), identifier)
                    for _ in 0..<4 where !row.isHittable { app.swipeUp(velocity: .slow) }
                    XCTAssertTrue(row.isHittable, identifier)
                    XCTAssertGreaterThanOrEqual(row.frame.height, 44, identifier)
                    XCTAssertLessThanOrEqual(row.frame.maxX, viewport.maxX + 1, identifier)
                    print("SETTINGS_TYPE orientation=\(orientation.rawValue) accessibility=\(accessibility) id=\(identifier) frame=\(row.frame)")
                }
                capture("Responsive settings \(orientation.rawValue) \(accessibility ? "AXL" : "standard")")
                app.terminate()
            }
        }
    }

    func testUnifiedTypographyAndCardAlignmentAudit() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let deviceTag = isPad ? "ipad" : "iphone"
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let baseZh = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

        // 1. "设备" benchmark card edges at Standard Dynamic Type
        let devices = launch("devices-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light"] + baseZh)
        let filesRow = devices.buttons["devices.files.open"].firstMatch
        XCTAssertTrue(filesRow.waitForExistence(timeout: 8))
        let benchMinX = filesRow.frame.minX
        let benchMaxX = filesRow.frame.maxX
        capture("unified-\(deviceTag)-00-devices-benchmark")
        devices.terminate()

        // 2. Clean Flow Light: NAS summary + Storage & Media share exact outer edges (<= 1.0 pt) with Devices benchmark
        let cleanLight = launch("launchpad-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light", "--offline-ui-p1-layout"] + baseZh)
        let nasSummary = cleanLight.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
        let storageRow = cleanLight.buttons["launchpad.open.networkLibrary"].firstMatch
        XCTAssertTrue(nasSummary.waitForExistence(timeout: 8))
        XCTAssertTrue(storageRow.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(abs(nasSummary.frame.minX - storageRow.frame.minX), 1.0, "NAS minX=\(nasSummary.frame.minX), storage minX=\(storageRow.frame.minX)")
        XCTAssertLessThanOrEqual(abs(nasSummary.frame.maxX - storageRow.frame.maxX), 1.0, "NAS maxX=\(nasSummary.frame.maxX), storage maxX=\(storageRow.frame.maxX)")
        XCTAssertLessThanOrEqual(abs(nasSummary.frame.minX - benchMinX), 1.0, "Launchpad minX=\(nasSummary.frame.minX) vs Devices bench minX=\(benchMinX)")
        XCTAssertLessThanOrEqual(abs(nasSummary.frame.maxX - benchMaxX), 1.0, "Launchpad maxX=\(nasSummary.frame.maxX) vs Devices bench maxX=\(benchMaxX)")
        capture("unified-\(deviceTag)-01-launchpad-clean-light")

        // Service detail subpage (no duplicate oversized title + aligned icon rows) -> Back
        let dsmBtn = cleanLight.buttons.matching(NSPredicate(format: "label CONTAINS %@", "DSM")).firstMatch
        if dsmBtn.waitForExistence(timeout: 5) {
            dsmBtn.tap()
            XCTAssertTrue(cleanLight.navigationBars["DSM"].waitForExistence(timeout: 5))
            capture("unified-\(deviceTag)-02-service-detail")
            stackedNavigationBack(in: cleanLight).tap()
            XCTAssertTrue(storageRow.waitForExistence(timeout: 5))
        }

        // Secondary tools sheet -> close reachable
        let toolsBtn = cleanLight.buttons["launchpad.secondary_tools.open"].firstMatch
        for _ in 0..<4 where !toolsBtn.isHittable { cleanLight.swipeUp(velocity: .slow) }
        if toolsBtn.waitForExistence(timeout: 4) && toolsBtn.isHittable {
            toolsBtn.tap()
            let toolsClose = cleanLight.buttons["launchpad.secondary_tools.close"].firstMatch
            XCTAssertTrue(toolsClose.waitForExistence(timeout: 5))
            capture("unified-\(deviceTag)-03-tools-sheet")
            toolsClose.tap()
            XCTAssertTrue(storageRow.waitForExistence(timeout: 5))
        }
        cleanLight.terminate()

        // 3. Clean Flow Dark (standard) & Stacked (commandCenter)
        let cleanDark = launch("launchpad-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "dark", "--offline-ui-p1-layout"] + baseZh)
        let darkNas = cleanDark.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
        let darkStorage = cleanDark.buttons["launchpad.open.networkLibrary"].firstMatch
        XCTAssertTrue(darkNas.waitForExistence(timeout: 8))
        XCTAssertTrue(darkStorage.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(abs(darkNas.frame.minX - darkStorage.frame.minX), 1.0)
        XCTAssertLessThanOrEqual(abs(darkNas.frame.maxX - darkStorage.frame.maxX), 1.0)
        capture("unified-\(deviceTag)-04-launchpad-clean-dark")
        cleanDark.terminate()

        let stacked = launch("launchpad-root", extra: ["--offline-ui-theme", "commandCenter", "--offline-ui-appearance", "light", "--offline-ui-p1-layout"] + baseZh)
        XCTAssertTrue(stacked.descendants(matching: .any)["launchpad.nas.summary"].firstMatch.waitForExistence(timeout: 8))
        capture("unified-\(deviceTag)-05-launchpad-stacked")
        stacked.terminate()

        // 4. AccessibilityXL (long wrapping, natural card growth, bottom row & close reachability)
        if isPad { XCUIDevice.shared.orientation = .portrait }
        let cleanAX = launch("launchpad-root", extra: [
            "--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light", "--offline-ui-p1-layout",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ] + baseZh)
        let axNas = cleanAX.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
        let axStorage = cleanAX.buttons["launchpad.open.networkLibrary"].firstMatch
        XCTAssertTrue(axNas.waitForExistence(timeout: 8))
        XCTAssertTrue(axStorage.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(axNas.frame.height, 44)
        XCTAssertGreaterThan(axStorage.frame.height, 44)
        capture("unified-\(deviceTag)-06-launchpad-ax10")
        cleanAX.terminate()

        let tasksAX = launch("tasks-root", extra: [
            "--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ] + baseZh)
        XCTAssertTrue(tasksAX.buttons["tasks.segment.watching"].waitForExistence(timeout: 8))
        capture("unified-\(deviceTag)-07-tasks-ax10")
        tasksAX.terminate()

        let mineAX = launch("launchpad-root", extra: [
            "--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light",
            "--offline-ui-mine-root",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"
        ] + baseZh)
        let playerBtn = mineAX.buttons["mine.settings.player"].firstMatch
        XCTAssertTrue(playerBtn.waitForExistence(timeout: 8))
        playerBtn.tap()
        let audioHelp = mineAX.descendants(matching: .any)["mine.players.audio.help"].firstMatch
        for _ in 0..<5 where !audioHelp.isHittable { mineAX.swipeUp(velocity: .slow) }
        XCTAssertTrue(audioHelp.waitForExistence(timeout: 5))
        capture("unified-\(deviceTag)-08-player-ax10")
        mineAX.terminate()
    }

    func testIPadSidebarMigrationAndStatePreservation() {
        continueAfterFailure = false
        let baseZh = ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

        guard UIDevice.current.userInterfaceIdiom == .pad else {
            // Confirm iPhone bottom TabView stays completely untouched.
            XCUIDevice.shared.orientation = .portrait
            let phoneApp = launch("launchpad-root", extra: baseZh + ["--offline-ui-tabs", "--offline-ui-p1-layout"])
            defer { phoneApp.terminate() }
            XCTAssertTrue(phoneApp.tabBars.firstMatch.waitForExistence(timeout: 8))
            XCTAssertFalse(phoneApp.descendants(matching: .any)["ipad.sidebar.panel"].exists)
            capture("unified-iphone-sidebar-untouched")
            return
        }

        // 1. iPad Landscape (1180x820): sidebar expanded by default, no top 4 tabs, collapse fills full width.
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch("launchpad-root", extra: baseZh + ["--offline-ui-tabs", "--offline-ui-long-files", "--offline-ui-p1-layout"])
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 8))
        if app.windows.firstMatch.frame.width < 900 {
            XCUIDevice.shared.orientation = .landscapeRight
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.4))
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        let landscapeReady = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in
                let f = app.windows.firstMatch.frame
                return f.width >= 900 && f.width > f.height
            },
            object: nil
        )
        XCTAssertEqual(XCTWaiter.wait(for: [landscapeReady], timeout: 10), .completed)
        XCTAssertEqual(app.tabBars.count, 0, "iPad must not display duplicate top/bottom tabs")
        let sidebarPanel = app.buttons["ipad.sidebar.item.launchpad"].firstMatch
        XCTAssertTrue(sidebarPanel.waitForExistence(timeout: 8))
        for section in ["launchpad", "devices", "tasks", "mine"] {
            XCTAssertTrue(app.buttons["ipad.sidebar.item.\(section)"].waitForExistence(timeout: 4))
        }
        let nasSummary = app.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
        XCTAssertTrue(nasSummary.waitForExistence(timeout: 5))
        let expandedMinX = nasSummary.frame.minX
        let expandedWidth = nasSummary.frame.width
        let windowFrame = app.windows.firstMatch.frame
        XCTAssertGreaterThan(expandedMinX - windowFrame.minX, 220, "Expanded sidebar occupies left column")
        capture("ipad-sidebar-01a-launchpad-wide-expanded")

        let collapseBtn = app.buttons["ipad.sidebar.collapse"].firstMatch
        XCTAssertTrue(collapseBtn.waitForExistence(timeout: 4))
        collapseBtn.tap()
        let topSidebarToggle = app.buttons["ipad.sidebar.toggle"].firstMatch
        XCTAssertTrue(topSidebarToggle.waitForExistence(timeout: 5))
        XCTAssertFalse(sidebarPanel.exists)
        XCTAssertLessThan(nasSummary.frame.minX - windowFrame.minX, 80, "Collapsing sidebar gives body full width")
        XCTAssertGreaterThan(nasSummary.frame.width, expandedWidth + 180, "Collapsing sidebar expands body width")
        capture("ipad-sidebar-01b-launchpad-wide-collapsed")

        // Re-expand sidebar -> navigate to Devices -> Files -> Backup -> scroll mid-list
        topSidebarToggle.tap()
        XCTAssertTrue(sidebarPanel.waitForExistence(timeout: 5))
        app.buttons["ipad.sidebar.item.devices"].tap()
        let filesOpen = app.buttons["devices.files.open"].firstMatch
        XCTAssertTrue(filesOpen.waitForExistence(timeout: 5))
        filesOpen.tap()
        let backup = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        backup.tap()
        let list = app.collectionViews.firstMatch
        let anchorItem = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Target File 19 Focus Anchor")).firstMatch
        for _ in 0..<8 where !anchorItem.isHittable { list.swipeUp(velocity: .slow) }
        XCTAssertTrue(anchorItem.waitForExistence(timeout: 5))
        capture("ipad-sidebar-02a-files-wide-expanded")

        // Collapse on subpage: BOTH Back and Sidebar toggle must exist separately without ambiguity
        app.buttons["ipad.sidebar.collapse"].tap()
        XCTAssertTrue(topSidebarToggle.waitForExistence(timeout: 5))
        let filesBack = stackedNavigationBack(in: app)
        XCTAssertTrue(filesBack.exists)
        XCTAssertNotEqual(topSidebarToggle.identifier, filesBack.identifier)
        XCTAssertFalse(topSidebarToggle.frame.intersects(filesBack.frame))
        capture("ipad-sidebar-02b-files-wide-collapsed")

        // Expand sidebar, switch to Mine -> Appearance -> capture wide expanded & collapsed
        topSidebarToggle.tap()
        XCTAssertTrue(sidebarPanel.waitForExistence(timeout: 5))
        app.buttons["ipad.sidebar.item.mine"].tap()
        let appearanceOpen = app.buttons["mine.settings.appearance"].firstMatch
        XCTAssertTrue(appearanceOpen.waitForExistence(timeout: 5))
        appearanceOpen.tap()
        XCTAssertTrue(app.descendants(matching: .any)["mine.appearance.theme.route"].waitForExistence(timeout: 5))
        capture("ipad-sidebar-03a-appearance-wide-expanded")

        app.buttons["ipad.sidebar.collapse"].tap()
        XCTAssertTrue(topSidebarToggle.waitForExistence(timeout: 5))
        XCTAssertTrue(stackedNavigationBack(in: app).exists)
        capture("ipad-sidebar-03b-appearance-wide-collapsed")

        // Switch back to Devices -> File directory & scrolled anchor MUST still be preserved!
        topSidebarToggle.tap()
        XCTAssertTrue(sidebarPanel.waitForExistence(timeout: 5))
        app.buttons["ipad.sidebar.item.devices"].tap()
        XCTAssertTrue(anchorItem.waitForExistence(timeout: 5))
        XCTAssertTrue(anchorItem.isHittable)

        // Collapse sidebar -> rotate Portrait -> rotate back Landscape -> Back pops Backup -> Files -> Devices
        app.buttons["ipad.sidebar.collapse"].tap()
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(anchorItem.waitForExistence(timeout: 5))
        XCTAssertFalse(sidebarPanel.exists)
        XCTAssertTrue(topSidebarToggle.waitForExistence(timeout: 5))
        XCTAssertTrue(stackedNavigationBack(in: app).exists)

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(anchorItem.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        stackedNavigationBack(in: app).tap()
        XCTAssertTrue(filesOpen.waitForExistence(timeout: 5))
        app.terminate()

        // 2. Real Narrow / Split View (--offline-ui-p1-narrow): sidebar defaults collapsed, floating overlay auto-closes on selection.
        XCUIDevice.shared.orientation = .portrait
        let narrow = launch("launchpad-root", extra: baseZh + ["--offline-ui-tabs", "--offline-ui-long-files", "--offline-ui-p1-layout", "--offline-ui-p1-narrow"])
        defer { narrow.terminate() }
        XCTAssertEqual(narrow.tabBars.count, 0)
        XCTAssertFalse(narrow.buttons["ipad.sidebar.collapse"].exists)
        XCTAssertFalse(narrow.buttons["ipad.sidebar.close"].exists)
        let narrowToggle = narrow.buttons["ipad.sidebar.toggle"].firstMatch
        XCTAssertTrue(narrowToggle.waitForExistence(timeout: 8))
        let narrowNas = narrow.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
        XCTAssertTrue(narrowNas.waitForExistence(timeout: 5))
        let narrowContentWidth = narrowNas.frame.width
        XCTAssertGreaterThan(narrowContentWidth, 320, "Collapsed narrow Split View sidebar gives body full narrow column width")
        XCTAssertLessThanOrEqual(narrowContentWidth, 440)
        capture("ipad-sidebar-04a-narrow-launchpad")

        narrowToggle.tap()
        let overlayClose = narrow.buttons["ipad.sidebar.close"].firstMatch
        XCTAssertTrue(overlayClose.waitForExistence(timeout: 5))
        XCTAssertTrue(narrow.buttons["ipad.sidebar.item.devices"].waitForExistence(timeout: 4))
        capture("ipad-sidebar-04b-narrow-overlay-open")

        // Selecting Devices auto-closes overlay; open Files -> Back & sidebar toggle stay separate
        narrow.buttons["ipad.sidebar.item.devices"].tap()
        XCTAssertFalse(overlayClose.waitForExistence(timeout: 1.5))
        let narrowFiles = narrow.buttons["devices.files.open"].firstMatch
        XCTAssertTrue(narrowFiles.waitForExistence(timeout: 5))
        narrowFiles.tap()
        let narrowBackup = narrow.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Backup")).firstMatch
        XCTAssertTrue(narrowBackup.waitForExistence(timeout: 5))
        narrowBackup.tap()
        XCTAssertTrue(narrow.staticTexts["Document 01.txt"].waitForExistence(timeout: 5))
        XCTAssertTrue(narrowToggle.waitForExistence(timeout: 5))
        XCTAssertTrue(stackedNavigationBack(in: narrow).exists)
        capture("ipad-sidebar-05-narrow-files")

        // Open overlay -> switch to Mine -> Appearance -> Back & toggle separate
        narrowToggle.tap()
        XCTAssertTrue(overlayClose.waitForExistence(timeout: 5))
        narrow.buttons["ipad.sidebar.item.mine"].tap()
        XCTAssertFalse(overlayClose.waitForExistence(timeout: 1.5))
        let narrowApp = narrow.buttons["mine.settings.appearance"].firstMatch
        XCTAssertTrue(narrowApp.waitForExistence(timeout: 5))
        narrowApp.tap()
        XCTAssertTrue(narrow.descendants(matching: .any)["mine.appearance.theme.route"].waitForExistence(timeout: 5))
        XCTAssertTrue(narrowToggle.waitForExistence(timeout: 5))
        XCTAssertTrue(stackedNavigationBack(in: narrow).exists)
        capture("ipad-sidebar-06-narrow-appearance")
    }

    func testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let baseZh = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

        // 1. 3-theme Launchpad isomorphism & frame parity (cleanGrid / commandCenter / glassDeck)
        var dsmHeights: [CGFloat] = []
        for theme in ["cleanGrid", "commandCenter", "glassDeck"] {
            let plusArg = theme == "glassDeck" ? ["--offline-ios-plus-entitlement"] : []
            let app = launch("launchpad-root", extra: ["--offline-ui-theme", theme, "--offline-ui-appearance", "light", "--offline-ui-p1-layout"] + plusArg + baseZh)
            let nasSummary = app.descendants(matching: .any)["launchpad.nas.summary"].firstMatch
            let storage = app.buttons["launchpad.open.networkLibrary"].firstMatch
            let dsmRow = app.buttons["launchpad.service.DSM"].firstMatch
            XCTAssertTrue(nasSummary.waitForExistence(timeout: 8), "Theme \(theme) missing NAS summary")
            XCTAssertTrue(storage.waitForExistence(timeout: 5), "Theme \(theme) missing storage shortcut")
            XCTAssertTrue(dsmRow.waitForExistence(timeout: 5), "Theme \(theme) missing unified DSM row")
            XCTAssertFalse(app.buttons["launchpad.stack.sidebar.favorites"].exists, "Theme \(theme) must not use divergent sidebar group layout")
            XCTAssertFalse(app.buttons["launchpad.stack.attention"].exists, "Theme \(theme) must not use divergent inline attention toggle")
            XCTAssertLessThanOrEqual(abs(storage.frame.height - dsmRow.frame.height), 1.0, "Theme \(theme): storage \(storage.frame.height) vs dsmRow \(dsmRow.frame.height)")
            XCTAssertGreaterThanOrEqual(dsmRow.frame.height, 56.0, "Theme \(theme) standard row height must be >= 56pt")
            dsmHeights.append(dsmRow.frame.height)
            capture("iso-01-launchpad-\(theme)")
            app.terminate()
        }
        XCTAssertLessThanOrEqual((dsmHeights.max() ?? 0) - (dsmHeights.min() ?? 0), 1.0)

        // 2. Mine & all 4 tabs top bar continuity under Glass Deck
        let glassTabs = launch("launchpad-root", extra: [
            "--offline-ui-theme", "glassDeck", "--offline-ui-appearance", "light",
            "--offline-ios-plus-entitlement", "--offline-ui-tabs", "--offline-ui-p1-layout"
        ] + baseZh)
        if isPad {
            XCTAssertTrue(glassTabs.windows.firstMatch.waitForExistence(timeout: 8))
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        XCTAssertTrue(glassTabs.buttons["launchpad.open.networkLibrary"].waitForExistence(timeout: 8))
        capture("iso-02a-glass-tab-launchpad")
        func selectRootTab(_ id: String, _ title: String) {
            let sidebarItem = glassTabs.buttons["ipad.sidebar.item.\(id)"].firstMatch
            if isPad {
                if !sidebarItem.exists {
                    let toggle = glassTabs.buttons["ipad.sidebar.toggle"].firstMatch
                    if toggle.waitForExistence(timeout: 3) { toggle.tap() }
                }
                XCTAssertTrue(sidebarItem.waitForExistence(timeout: 5))
                sidebarItem.tap()
            } else {
                glassTabs.tabBars.buttons[title].firstMatch.tap()
            }
        }
        selectRootTab("devices", "设备")
        XCTAssertTrue(glassTabs.buttons["devices.files.open"].waitForExistence(timeout: 5))
        capture("iso-02b-glass-tab-devices")
        selectRootTab("tasks", "事项")
        XCTAssertTrue(glassTabs.buttons["tasks.segment.watching"].waitForExistence(timeout: 5))
        capture("iso-02c-glass-tab-tasks")
        selectRootTab("mine", "我的")
        XCTAssertTrue(glassTabs.buttons["mine.settings.appearance"].waitForExistence(timeout: 5))
        capture("iso-02d-glass-tab-mine")
        glassTabs.buttons["mine.settings.appearance"].tap()
        let glassThemeRoute = glassTabs.descendants(matching: .any)["mine.appearance.theme.route"].firstMatch
        XCTAssertTrue(glassThemeRoute.waitForExistence(timeout: 5))
        capture("iso-03a-glass-appearance")
        glassThemeRoute.tap()
        XCTAssertTrue(glassTabs.descendants(matching: .any)["mine.theme.card.glassDeck"].waitForExistence(timeout: 5))
        capture("iso-03b-glass-theme-gallery")
        glassTabs.terminate()

        // 3. Cross-screen Row Height Parity (<= 1pt tolerance) at Default & AccessibilityXL
        for (sizeTag, extraSize) in [("std", []), ("ax10", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])] {
            let lp = launch("launchpad-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light", "--offline-ui-p1-layout"] + baseZh + extraSize)
            let dsmRow = lp.buttons["launchpad.service.DSM"].firstMatch
            XCTAssertTrue(dsmRow.waitForExistence(timeout: 8))
            let lpHeight = dsmRow.frame.height
            dsmRow.tap()
            let detailActionRow = lp.buttons["设备控制"].firstMatch
            XCTAssertTrue(detailActionRow.waitForExistence(timeout: 5))
            let serviceDetailHeight = detailActionRow.frame.height
            if sizeTag == "std" {
                let sdBar = lp.navigationBars.firstMatch
                let sdFirstCell = lp.cells.firstMatch
                if sdBar.exists && sdFirstCell.exists {
                    let sdGap = sdFirstCell.frame.minY - sdBar.frame.maxY
                    print("TOP_GAP \(isPad ? "iPad" : "iPhone13") serviceDetail=\(sdGap)")
                    XCTAssertEqual(sdGap, 16, accuracy: 2.0, "ServiceDetail top card must start ~16pt below nav bar")
                }
            }
            lp.terminate()

            let dev = launch("devices-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light"] + baseZh + extraSize)
            let filesBtn = dev.buttons["devices.files.open"].firstMatch
            XCTAssertTrue(filesBtn.waitForExistence(timeout: 8))
            let devHeight = filesBtn.frame.height
            if sizeTag == "std" {
                let devBar = dev.navigationBars.firstMatch
                let devHeader = dev.staticTexts["资源"].firstMatch
                if devBar.exists && devHeader.exists {
                    let devGap = devHeader.frame.minY - devBar.frame.maxY
                    print("TOP_GAP \(isPad ? "iPad" : "iPhone13") devicesHeader=\(devGap) h=\(devHeader.frame.height)")
                    XCTAssertEqual(devGap, 16.0, accuracy: 2.0, "Devices section 0 header must start ~16pt below nav bar")
                    XCTAssertLessThanOrEqual(devHeader.frame.height, 34.0, "Devices section 0 header height must stay compact (was 49–68pt)")
                }
            }
            dev.terminate()

            let tasks = launch("tasks-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light", "--offline-ui-p1-tasks"] + baseZh + extraSize)
            let certBtn = tasks.buttons.matching(NSPredicate(format: "label CONTAINS %@", "证书")).firstMatch
            XCTAssertTrue(certBtn.waitForExistence(timeout: 8))
            let watchHeight = certBtn.frame.height
            let pendingSeg = tasks.buttons["tasks.segment.pending"]
            pendingSeg.tap()
            let pendingRow = tasks.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tasks.pending.item.")).firstMatch
            XCTAssertTrue(pendingRow.waitForExistence(timeout: 5))
            let twoLineTaskHeight = pendingRow.frame.height
            tasks.terminate()

            let mine = launch("launchpad-root", extra: ["--offline-ui-theme", "cleanGrid", "--offline-ui-appearance", "light", "--offline-ui-mine-root"] + baseZh + extraSize)
            let appBtn = mine.buttons["mine.settings.appearance"].firstMatch
            XCTAssertTrue(appBtn.waitForExistence(timeout: 8))
            let mineHeight = appBtn.frame.height
            if sizeTag == "std" {
                let mineBar = mine.navigationBars.firstMatch
                let mineHeader = mine.descendants(matching: .any)["mine.section.account"].firstMatch
                if mineBar.exists && mineHeader.exists {
                    let mineGap = mineHeader.frame.minY - mineBar.frame.maxY
                    print("TOP_GAP \(isPad ? "iPad" : "iPhone13") mineHeader=\(mineGap) h=\(mineHeader.frame.height)")
                    XCTAssertEqual(mineGap, 16.0, accuracy: 2.0, "Mine section 0 header must start ~16pt below nav bar")
                    XCTAssertLessThanOrEqual(mineHeader.frame.height, 34.0, "Mine section 0 header height must stay compact (was 49–68pt)")
                }
            }
            appBtn.tap()
            let langRow = mine.descendants(matching: .any)["mine.appearance.language"].firstMatch
            XCTAssertTrue(langRow.waitForExistence(timeout: 5))
            let appearanceLangHeight = langRow.frame.height
            let subpageRow = mine.descendants(matching: .any)["mine.appearance.theme.route"].firstMatch
            XCTAssertTrue(subpageRow.waitForExistence(timeout: 5))
            let subpageHeight = subpageRow.frame.height
            if sizeTag == "std" {
                let appBar = mine.navigationBars.firstMatch
                let appFirstCell = mine.cells.firstMatch
                if appBar.exists && appFirstCell.exists {
                    let appGap = appFirstCell.frame.minY - appBar.frame.maxY
                    print("TOP_GAP \(isPad ? "iPad" : "iPhone13") appearance=\(appGap)")
                    XCTAssertEqual(appGap, 16, accuracy: 2.0, "Appearance top card must start ~16pt below nav bar")
                }
                capture("iso-04a-appearance-menu-rows")
            }
            stackedNavigationBack(in: mine).tap()
            let playerBtn = mine.buttons["mine.settings.player"].firstMatch
            XCTAssertTrue(playerBtn.waitForExistence(timeout: 5))
            playerBtn.tap()
            if sizeTag == "std" {
                let playerBar = mine.navigationBars.firstMatch
                let playerHeader = mine.staticTexts["视频播放"].firstMatch
                if playerHeader.waitForExistence(timeout: 4) && playerBar.exists {
                    let playerGap = playerHeader.frame.minY - playerBar.frame.maxY
                    print("TOP_GAP \(isPad ? "iPad" : "iPhone13") playerHeader=\(playerGap) h=\(playerHeader.frame.height)")
                    XCTAssertEqual(playerGap, 16.0, accuracy: 2.0, "Player section 0 header must start ~16pt below nav bar")
                    XCTAssertLessThanOrEqual(playerHeader.frame.height, 34.0, "Player section 0 header height must stay compact (was 49–68pt)")
                }
            }
            let audioRow = mine.descendants(matching: .any)["mine.players.audio.text_display"].firstMatch
            for _ in 0..<4 where !audioRow.isHittable { mine.swipeUp(velocity: .slow) }
            XCTAssertTrue(audioRow.waitForExistence(timeout: 5))
            let playerMenuHeight = audioRow.frame.height
            mine.terminate()

            let standardHeights = [lpHeight, serviceDetailHeight, devHeight, watchHeight, mineHeight, appearanceLangHeight, subpageHeight, playerMenuHeight]
            if sizeTag == "std" {
                for h in standardHeights {
                    XCTAssertGreaterThanOrEqual(h, 55.5, "Standard row height \(h) must be >= 56pt floor")
                }
                XCTAssertLessThanOrEqual((standardHeights.max() ?? 0) - (standardHeights.min() ?? 0), 1.0,
                                         "Standard row heights must match within 1pt: \(standardHeights)")
                XCTAssertGreaterThanOrEqual(twoLineTaskHeight, 67.5, "Two-line task row height \(twoLineTaskHeight) must be >= 68pt floor")
            } else {
                for h in standardHeights {
                    XCTAssertGreaterThan(h, 56.0, "AX10 row must grow above 56pt floor: \(h)")
                }
                XCTAssertGreaterThan(twoLineTaskHeight, 68.0, "AX10 two-line row must grow above 68pt floor: \(twoLineTaskHeight)")
            }
        }
    }
}

private final class NavigationWebsite {
    let address: String
    private let listener: NWListener

    init() throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        self.listener = listener
        let queue = DispatchQueue(label: "nastart.tests.navigation.website")
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready, .failed: ready.signal()
            default: break
            }
        }
        listener.newConnectionHandler = { connection in
            connection.start(queue: queue)
            Self.serve(connection)
        }
        listener.start(queue: queue)
        guard ready.wait(timeout: .now() + 3) == .success, let port = listener.port else {
            listener.cancel()
            throw URLError(.cannotConnectToHost)
        }
        address = "http://127.0.0.1:\(port.rawValue)/"
    }

    func stop() { listener.cancel() }

    private static func serve(_ connection: NWConnection, request: Data = Data()) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { bytes, _, done, error in
            let request = request + (bytes ?? Data())
            guard error == nil, request.count <= 8192 else { connection.cancel(); return }
            guard request.range(of: Data("\r\n\r\n".utf8)) != nil else {
                if done { connection.cancel() } else { serve(connection, request: request) }
                return
            }
            let path = String(decoding: request, as: UTF8.self).split(separator: " ").dropFirst().first
            let page = path == "/next" ? "<h1>Navigation second page</h1>"
                : "<h1>Navigation first page</h1><a href='/next'>Next test page</a>"
            let body = Data("<!doctype html><meta name='viewport' content='width=device-width'><body>\(page)</body>".utf8)
            let head = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
            connection.send(content: Data(head.utf8) + body, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}
