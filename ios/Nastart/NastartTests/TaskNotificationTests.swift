import CoreGraphics
import Foundation
import ImageIO
import Network
import SwiftUI
import UIKit
@testable import Nastart
@testable import NetworkMedia
import XCTest

private final class MockTaskNotificationClient: TaskNotificationCenterClient, @unchecked Sendable {
    private let lock = NSLock()
    var status: TaskAuthorizationState = .notDetermined
    var nextRequestedStatus: TaskAuthorizationState = .authorized
    var requestAuthCount = 0
    var scheduled: [String: (title: String, body: String, fireDate: Date)] = [:]
    var removedPending: [[String]] = []
    var removedDelivered: [[String]] = []
    var statusGate: AsyncStream<Void>.Continuation?
    var blockNextPendingIdentifiers = false
    private var pendingContinuation: CheckedContinuation<Void, Never>?
    var pendingEnteredHandler: (@Sendable () -> Void)?
    var scheduleEnteredHandler: (@Sendable () -> Void)?
    private var scheduleContinuation: CheckedContinuation<Void, Never>?
    var blockNextSchedule = false

    private func synced<T>(_ block: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return block()
    }

    func authorizationStatus() async -> TaskAuthorizationState {
        synced { status }
    }

    func requestAuthorization() async -> TaskAuthorizationState {
        synced {
            requestAuthCount += 1
            if status == .notDetermined {
                status = nextRequestedStatus
            }
            return status
        }
    }

    func pendingIdentifiers() async -> Set<String> {
        let shouldBlock: Bool = synced { blockNextPendingIdentifiers }
        if shouldBlock {
            await withCheckedContinuation { continuation in
                let entered: (@Sendable () -> Void)? = synced {
                    blockNextPendingIdentifiers = false
                    pendingContinuation = continuation
                    return pendingEnteredHandler
                }
                entered?()
            }
        }
        return synced { Set(scheduled.keys) }
    }

    func resumePendingIdentifiers() {
        let continuation: CheckedContinuation<Void, Never>? = synced {
            defer { pendingContinuation = nil }
            return pendingContinuation
        }
        continuation?.resume()
    }

    func resumeSchedule() {
        let continuation: CheckedContinuation<Void, Never>? = synced {
            defer { scheduleContinuation = nil }
            return scheduleContinuation
        }
        continuation?.resume()
    }

    func schedule(identifier: String, title: String, body: String, fireDate: Date) async {
        let shouldBlock: Bool = synced { blockNextSchedule }
        if shouldBlock {
            await withCheckedContinuation { continuation in
                let entered: (@Sendable () -> Void)? = synced {
                    blockNextSchedule = false
                    scheduleContinuation = continuation
                    return scheduleEnteredHandler
                }
                entered?()
            }
        }
        synced {
            scheduled[identifier] = (title, body, fireDate)
        }
    }

    func removePending(identifiers: [String]) {
        synced {
            removedPending.append(identifiers)
            for id in identifiers { scheduled.removeValue(forKey: id) }
        }
    }

    func removeDelivered(identifiers: [String]) {
        synced {
            removedDelivered.append(identifiers)
        }
    }
}

final class TaskNotificationTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        try await super.setUp()
        suiteName = "com.nastart.test.tasks." + UUID().uuidString
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() async throws {
        await MainActor.run {
            ReminderNotificationScheduler.setTestingClient(nil)
        }
        defaults.removePersistentDomain(forName: suiteName)
        try await super.tearDown()
    }

    @MainActor
    func testAuthorizationScheduleMuteSnoozeCompleteDeleteAndExpiryLifecycle() async throws {
        let mock = MockTaskNotificationClient()
        mock.status = .notDetermined
        mock.nextRequestedStatus = .authorized
        ReminderNotificationScheduler.setTestingClient(mock)

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let store = AppDataStore.offlineFixture(defaults: defaults)
        // offlineFixture skips system notifications; exercise ReminderNotificationScheduler directly too.
        var cycles = Set<String>()

        let active = TaskItem(
            id: UUID(),
            title: "SSL Cert",
            subtitle: "nas.local",
            symbol: "lock.shield",
            isUrgent: false,
            createdAt: now,
            daysBefore: 7,
            targetDate: now.addingTimeInterval(30 * 86_400),
            kindRawValue: "certificate"
        )
        let expired = TaskItem(
            id: UUID(),
            title: "Expired Domain",
            subtitle: "old.example",
            symbol: "globe",
            isUrgent: true,
            createdAt: now.addingTimeInterval(-20 * 86_400),
            daysBefore: 7,
            targetDate: now.addingTimeInterval(-3600),
            kindRawValue: "domain"
        )
        let staleID = TaskReminderPolicy.notificationIdentifier(for: expired.id)
        await mock.schedule(identifier: staleID, title: "Old", body: "", fireDate: now)

        let auth = await ReminderNotificationScheduler.reconcile(
            pending: [active, expired],
            completed: [],
            notifiedCycles: &cycles,
            requestsAuthorization: true,
            now: now
        )
        XCTAssertEqual(auth, .authorized)
        XCTAssertEqual(mock.requestAuthCount, 1)
        XCTAssertNotNil(mock.scheduled[TaskReminderPolicy.notificationIdentifier(for: active.id)])
        XCTAssertNil(mock.scheduled[staleID])

        // Muting active task cancels scheduled and delivered notifications.
        var muted = active
        muted.isMuted = true
        _ = await ReminderNotificationScheduler.reconcile(
            pending: [muted],
            completed: [expired],
            notifiedCycles: &cycles,
            requestsAuthorization: false,
            now: now
        )
        XCTAssertTrue(mock.scheduled.isEmpty)

        // Denied permission never schedules anything.
        mock.status = .denied
        let deniedAuth = await ReminderNotificationScheduler.reconcile(
            pending: [active],
            completed: [],
            notifiedCycles: &cycles,
            requestsAuthorization: false,
            now: now
        )
        XCTAssertEqual(deniedAuth, .denied)
        XCTAssertTrue(mock.scheduled.isEmpty)

        // Store snooze keeps targetDate unchanged and shifts nextReminderAt forward by +5 days.
        store.addTask(active)
        let originalNext = try XCTUnwrap(active.nextReminderAt)
        store.snoozeTask(active, days: 5, now: now)
        let snoozed = store.tasks.first(where: { $0.id == active.id })
        XCTAssertFalse(snoozed?.isMuted ?? true)
        XCTAssertEqual(snoozed?.targetDate?.timeIntervalSince1970 ?? 0, active.targetDate?.timeIntervalSince1970 ?? -1, accuracy: 2)
        XCTAssertEqual(snoozed?.nextReminderAt?.timeIntervalSince1970 ?? 0, originalNext.addingTimeInterval(5 * 86_400).timeIntervalSince1970, accuracy: 2)
    }

    @MainActor
    func testSnoozeOneDayKeepsTargetDateAndAdvancesNextReminderByOneDay() async throws {
        let mock = MockTaskNotificationClient()
        mock.status = .authorized
        ReminderNotificationScheduler.setTestingClient(mock)

        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 10, minute: 30))!
        let targetDate = calendar.date(from: DateComponents(year: 2027, month: 2, day: 3, hour: 10, minute: 30))!
        let expectedInitialNext = calendar.date(from: DateComponents(year: 2027, month: 1, day: 20, hour: 10, minute: 30))!
        let expectedSnoozedNext = calendar.date(from: DateComponents(year: 2027, month: 1, day: 21, hour: 10, minute: 30))!

        let certTask = TaskItem(
            id: UUID(),
            title: "检查 NAS 证书",
            subtitle: "DS918+",
            symbol: "lock.shield",
            isUrgent: false,
            createdAt: now,
            daysBefore: 14,
            targetDate: targetDate,
            kindRawValue: "certificate"
        )
        XCTAssertEqual(certTask.nextReminderAt, expectedInitialNext)

        let store = AppDataStore.offlineFixture(defaults: defaults)
        store.addTask(certTask)
        store.snoozeTask(certTask, days: 1, now: now)

        let updated = try XCTUnwrap(store.tasks.first(where: { $0.id == certTask.id }))
        XCTAssertEqual(updated.targetDate, targetDate)
        XCTAssertEqual(updated.nextReminderAt, expectedSnoozedNext)
        XCTAssertEqual(
            TaskReminderPolicy.status(for: updated.notificationCandidate, authorization: .authorized, now: now),
            .scheduled(expectedSnoozedNext)
        )

        var cycles = Set<String>()
        _ = await ReminderNotificationScheduler.reconcile(
            pending: store.tasks,
            completed: store.completedTasks,
            notifiedCycles: &cycles,
            requestsAuthorization: false,
            now: now
        )
        let scheduled = try XCTUnwrap(mock.scheduled[TaskReminderPolicy.notificationIdentifier(for: certTask.id)])
        XCTAssertEqual(scheduled.fireDate, expectedSnoozedNext)
    }

    @MainActor
    func testAppDataStoreAutoDetectionCreatesUpdatesMutesAndResolvesTasks() async {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let device = NASDevice(
            id: UUID(),
            name: "DS918",
            subtitle: "DSM",
            model: "DS918+",
            dsmVersion: "7.2",
            mode: .dsmOnly,
            cpu: 0.2,
            memory: 0.4,
            memoryUsedText: "4 GB",
            memoryTotalText: "8 GB",
            storageUsed: 0.91,
            storageUsedText: "9.1 TB",
            storageTotalText: "10 TB",
            storageFreeText: "0.9 TB",
            uptimeMinutes: 120,
            temperatureText: "36C",
            certificate: NASCertificateInfo(
                subject: "nas.example.com",
                issuer: "R3",
                validFrom: now.addingTimeInterval(-60 * 86_400),
                validUntil: now.addingTimeInterval(5 * 86_400),
                usesCustomTrust: false
            ),
            sshStatus: .enabled
        )

        struct FixtureProvider: AppDataProviding {
            let device: NASDevice
            let services: [LaunchpadService] = []
            let containers: [DockerContainer] = []
            let files: [FileItem] = []
            let tasks: [TaskItem] = []
            let videoLibraryItems: [MediaItem] = []
            let audioLibraryItems: [MediaItem] = []
            let discoveredDevices: [DiscoveredNASDevice] = []
            let agentHealth: AgentHealthSnapshot? = nil
        }

        let store = AppDataStore.offlineFixture(defaults: defaults)
        store.reload(from: FixtureProvider(device: device), persistSnapshot: false)
        store.runTaskAutoDetection(now: now)

        let certID = TaskAutoDetectionEngine.stableID(forAutoKey: "cert:nas.example.com")
        let storageID = TaskAutoDetectionEngine.stableID(forAutoKey: "storage:DS918")
        XCTAssertTrue(store.tasks.contains { $0.id == certID && $0.isUrgent })
        XCTAssertTrue(store.tasks.contains { $0.id == storageID })

        // Mute cert alert and delete storage alert; re-running keeps mute & tombstone suppression.
        if let certTask = store.tasks.first(where: { $0.id == certID }) {
            store.setTask(certTask, muted: true)
        }
        if let storageTask = store.tasks.first(where: { $0.id == storageID }) {
            store.deleteTask(storageTask)
        }
        store.runTaskAutoDetection(now: now.addingTimeInterval(30))
        XCTAssertTrue(store.tasks.first(where: { $0.id == certID })?.isMuted == true)
        XCTAssertFalse(store.tasks.contains { $0.id == storageID })

        // Renew cert (>30d); auto-detection auto-resolves cert task to history.
        let healthyDevice = NASDevice(
            id: device.id,
            name: device.name,
            subtitle: device.subtitle,
            model: device.model,
            dsmVersion: device.dsmVersion,
            mode: device.mode,
            cpu: device.cpu,
            memory: device.memory,
            memoryUsedText: device.memoryUsedText,
            memoryTotalText: device.memoryTotalText,
            storageUsed: 0.50,
            storageUsedText: "5 TB",
            storageTotalText: "10 TB",
            storageFreeText: "5 TB",
            uptimeMinutes: 120,
            temperatureText: "35C",
            certificate: NASCertificateInfo(
                subject: "nas.example.com",
                issuer: "R3",
                validFrom: now,
                validUntil: now.addingTimeInterval(90 * 86_400),
                usesCustomTrust: false
            ),
            sshStatus: .enabled
        )
        store.reload(from: FixtureProvider(device: healthyDevice), persistSnapshot: false)
        store.runTaskAutoDetection(now: now.addingTimeInterval(60))
        XCTAssertFalse(store.tasks.contains { $0.id == certID })
        XCTAssertTrue(store.completedTasks.contains { $0.id == certID })
    }

    @MainActor
    func testAgentTransientFailureDebounceAndStaleDoNotFlipOrEmitOfflineTask() async throws {
        let suiteName = "nastart.tests.agent.stability.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let now = Date()
        let connectionStore = NASConnectionStore(offlineFixture: MockAppDataProvider().device)
        let store = AppDataStore.offlineFixture(defaults: defaults)

        // 1. Unpaired device must report not_paired instead of not_connected.
        XCTAssertEqual(
            AgentMonitoringPresentation.statusKey(isPaired: false, health: nil, at: now),
            "tasks.watch.status.not_paired"
        )
        XCTAssertNotEqual(
            AgentMonitoringPresentation.statusKey(isPaired: false, health: nil, at: now),
            "tasks.watch.status.not_connected"
        )
        XCTAssertEqual(
            AgentMonitoringPresentation.watchDetail(connection: nil, health: nil, at: now),
            NSLocalizedString("tasks.watch.agent.detail_unpaired", comment: "")
        )

        let connection = StoredAgentConnection(
            baseURLString: "http://ds918.local:8787",
            agentID: "agent-ds918",
            token: "fixture-token",
            hostIdentity: "63b7d538e462",
            providerHint: "synology",
            capabilities: ["docker.containers.read"],
            allowsSelfSignedCertificates: false,
            pairedAt: now
        )
        let handshake = AgentHandshake(
            agentId: connection.agentID,
            apiVersion: 1,
            agentVersion: "0.5.0",
            hostIdentity: connection.hostIdentity,
            providerHint: connection.providerHint,
            permissionLevel: "read",
            capabilities: connection.capabilities,
            containerCount: 4,
            timestamp: Int(now.timeIntervalSince1970)
        )

        func makeDSMSnapshot(health: AgentHealthSnapshot?) -> DSMDataSnapshot {
            DSMDataSnapshot(
                device: MockAppDataProvider().device,
                services: [],
                containers: [],
                files: [],
                tasks: [],
                videoLibraryItems: [],
                audioLibraryItems: [],
                discoveredDevices: [],
                containerInventoryAvailable: true,
                packageInventoryAvailable: true,
                reverseProxyInventoryAvailable: true,
                agentHealth: health
            )
        }

        // Seed connected snapshot on isolated ephemeral store (does not touch UserDefaults.standard).
        store.reload(from: makeDSMSnapshot(health: AgentHealthSnapshot(handshake: handshake, seenAt: now)), persistSnapshot: false)
        XCTAssertEqual(store.agentHealth?.state(at: now), .connected)

        // 2. Single transient failure keeps recently-connected state and preserves lastSeenAt.
        let singleGlitch = AgentHealthSnapshot(connection: connection, failure: .invalidResponse)
        store.reload(from: makeDSMSnapshot(health: singleGlitch), persistSnapshot: false)
        XCTAssertEqual(store.agentHealth?.state(at: now), .connected)
        XCTAssertEqual(store.agentHealth?.lastSeenAt, now)

        // 3. Stale (>15 min) snapshot does NOT emit "NAS Agent 连接中断" into pending/history tasks.
        let staleNow = now.addingTimeInterval(AgentHealthSnapshot.staleInterval + 60)
        XCTAssertEqual(store.agentHealth?.state(at: staleNow), .stale)
        XCTAssertEqual(
            AgentMonitoringPresentation.statusKey(isPaired: true, health: store.agentHealth, at: staleNow),
            "tasks.watch.status.stale"
        )
        let staleInput = TaskAutoInput(
            agentHost: connection.hostIdentity,
            agentConfigured: true,
            agentReachable: nil
        )
        let staleReconcile = TaskAutoDetectionEngine.reconcile(
            input: staleInput,
            existingPending: [],
            existingCompleted: [],
            deletedIDs: [],
            now: staleNow
        )
        XCTAssertTrue(staleReconcile.pending.isEmpty)

        // 4. Second consecutive transient failure flips to .failed while preserving lastSeenAt.
        store.reload(from: makeDSMSnapshot(health: singleGlitch), persistSnapshot: false)
        XCTAssertEqual(store.agentHealth?.state(at: now), .failed)
        XCTAssertEqual(store.agentHealth?.lastSeenAt, now)
        XCTAssertEqual(
            AgentMonitoringPresentation.statusKey(isPaired: true, health: store.agentHealth, at: now),
            "tasks.watch.status.not_connected"
        )

        // 5. Auth failure (.unauthorized) flips immediately without waiting for a second failure.
        store.reload(from: makeDSMSnapshot(health: AgentHealthSnapshot(handshake: handshake, seenAt: now)), persistSnapshot: false)
        XCTAssertEqual(store.agentHealth?.state(at: now), .connected)
        store.reload(from: makeDSMSnapshot(health: AgentHealthSnapshot(connection: connection, failure: .unauthorized)), persistSnapshot: false)
        XCTAssertEqual(store.agentHealth?.state(at: now), .failed)
        XCTAssertEqual(store.agentHealth?.failureReasonKey, "agent.health.identity_changed")

        _ = connectionStore
    }

    @MainActor
    func testQuickDebugNotificationSchedulesWithinIntervalTriggerAndOpensTasksTab() {
        let suiteName = "nastart.tests.quicknotification.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let store = AppDataStore.offlineFixture(defaults: defaults)
        let task = store.scheduleQuickDebugNotification(delaySeconds: 15, now: now)

        XCTAssertEqual(task.daysBefore, 0)
        XCTAssertEqual(task.nextReminderAt?.timeIntervalSince(now) ?? -1, 15, accuracy: 0.001)
        XCTAssertTrue((task.targetDate ?? .distantPast) > now.addingTimeInterval(3500))
        XCTAssertEqual(
            TaskReminderPolicy.status(for: task.notificationCandidate, authorization: .authorized, now: now),
            .scheduled(now.addingTimeInterval(15))
        )

        let plan = TaskReminderPolicy.reconcile(
            candidates: [task.notificationCandidate],
            existingPendingIdentifiers: [],
            authorization: .authorized,
            now: now
        )
        XCTAssertEqual(plan.toSchedule.count, 1)
        XCTAssertEqual(plan.toSchedule.first?.fireDate.timeIntervalSince(now) ?? -1, 15, accuracy: 0.001)
        XCTAssertEqual(plan.toSchedule.first?.isImmediateLeadWindow, false)
    }

    func testReminderDateSelectionHelperAllowsTodayAndReTapDismiss() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 18, minute: 40))!
        let defaultTarget = calendar.date(from: DateComponents(year: 2027, month: 11, day: 30, hour: 10, minute: 0))!

        let yesterday = DateComponents(year: 2026, month: 11, day: 29)
        let today = DateComponents(year: 2026, month: 11, day: 30)
        let futureDay = DateComponents(year: 2026, month: 12, day: 5)

        XCTAssertFalse(ReminderDateSelectionHelper.canSelect(yesterday, minimumDate: now, calendar: calendar))
        XCTAssertTrue(ReminderDateSelectionHelper.canSelect(today, minimumDate: now, calendar: calendar))
        XCTAssertTrue(ReminderDateSelectionHelper.canSelect(nil, minimumDate: now, calendar: calendar))

        let selectedToday = ReminderDateSelectionHelper.applySelection(
            today,
            currentDate: defaultTarget,
            minimumDate: now,
            calendar: calendar
        )
        XCTAssertEqual(selectedToday, now)

        let selectedFuture = ReminderDateSelectionHelper.applySelection(
            futureDay,
            currentDate: defaultTarget,
            minimumDate: now,
            calendar: calendar
        )
        XCTAssertEqual(
            selectedFuture,
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 10, minute: 0))
        )

        XCTAssertNil(
            ReminderDateSelectionHelper.applySelection(
                nil,
                currentDate: defaultTarget,
                minimumDate: now,
                calendar: calendar
            )
        )
    }

    func testShortLivedCertificateUnder48HoursProducesFutureReminderAndFormatsTime() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 16, minute: 0, second: 0))!

        for hoursRemaining in [6, 18, 23, 30, 47] {
            let validUntil = now.addingTimeInterval(TimeInterval(hoursRemaining) * 3600)
            let schedule = ReminderDateSelectionHelper.defaultCertificateSchedule(
                validUntil: validUntil,
                defaultDaysBefore: 14,
                now: now,
                calendar: calendar
            )
            XCTAssertEqual(schedule.daysBefore, 0, "Expected daysBefore == 0 for \(hoursRemaining)h cert")
            XCTAssertTrue(
                ReminderDateSelectionHelper.hasFutureReminder(
                    targetDate: schedule.targetDate,
                    daysBefore: schedule.daysBefore,
                    now: now,
                    calendar: calendar
                ),
                "Reminder date must stay valid/future for \(hoursRemaining)h cert"
            )
        }

        let sixtySeconds = now.addingTimeInterval(60)
        let fifteenSeconds = now.addingTimeInterval(15)
        let sixtyText = ReminderDateSelectionHelper.formattedReminderTimestamp(
            sixtySeconds,
            locale: Locale(identifier: "zh_CN"),
            timeZone: calendar.timeZone
        )
        let fifteenText = ReminderDateSelectionHelper.formattedReminderTimestamp(
            fifteenSeconds,
            locale: Locale(identifier: "zh_CN"),
            timeZone: calendar.timeZone
        )
        XCTAssertTrue(sixtyText.contains("16:01"), "Expected intra-day time in '\(sixtyText)'")
        XCTAssertTrue(fifteenText.contains("16:00:15"), "Expected second-precision intra-day time in '\(fifteenText)'")

        // Sundays in Dec 2026 (6/13/20/27) and Feb 2027 (7) must remain selectable.
        let sundayDec6 = DateComponents(year: 2026, month: 12, day: 6)
        let sundayDec27 = DateComponents(year: 2026, month: 12, day: 27)
        let sundayFeb7 = DateComponents(year: 2027, month: 2, day: 7)
        XCTAssertTrue(ReminderDateSelectionHelper.canSelect(sundayDec6, minimumDate: now, calendar: calendar))
        XCTAssertTrue(ReminderDateSelectionHelper.canSelect(sundayDec27, minimumDate: now, calendar: calendar))
        XCTAssertTrue(ReminderDateSelectionHelper.canSelect(sundayFeb7, minimumDate: now, calendar: calendar))
        XCTAssertNotNil(
            ReminderDateSelectionHelper.applySelection(
                sundayDec6,
                currentDate: now,
                minimumDate: now,
                calendar: calendar
            )
        )
    }

    @MainActor
    func testSameDayTargetSnoozeOneDayAdvancesToTomorrowSameTimeAndUnmutes() throws {
        let calendar = Calendar.current
        let now = calendar.date(bySettingHour: 16, minute: 56, second: 27, of: Date()) ?? Date()
        let endOfToday = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: now)!
        let reminderAt = now.addingTimeInterval(60)
        let expectedSnoozedNext = calendar.date(byAdding: .day, value: 1, to: reminderAt)!

        let sameDayTask = TaskItem(
            id: UUID(),
            title: "检查 NAS 证书",
            subtitle: "DS918+",
            symbol: "lock.shield",
            isUrgent: false,
            isMuted: true,
            createdAt: now,
            daysBefore: 0,
            targetDate: endOfToday,
            nextReminderOverrideAt: reminderAt,
            kindRawValue: "certificate"
        )

        let store = AppDataStore.offlineFixture(defaults: defaults)
        store.addTask(sameDayTask)
        store.snoozeTask(sameDayTask, days: 1, now: now)

        let updated = try XCTUnwrap(store.tasks.first(where: { $0.id == sameDayTask.id }))
        XCTAssertFalse(updated.isMuted)
        XCTAssertEqual(updated.nextReminderAt?.timeIntervalSince1970 ?? 0, expectedSnoozedNext.timeIntervalSince1970, accuracy: 2)
        XCTAssertTrue((updated.targetDate ?? .distantPast) >= expectedSnoozedNext)
    }

    @MainActor
    func testReloadWithUnknownServicesAndDisconnectedLiveDetectionDoNotMutateTasks() async {
        let suite = "nastart.tests.t06.unknown.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let store = AppDataStore.isolatedTestingStore(defaults: defaults)
        let seedTask = TaskItem(
            id: TaskAutoDetectionEngine.stableID(forAutoKey: "service:jellyfin"),
            title: "服务不可达：Jellyfin",
            subtitle: "seed",
            symbol: "server.rack",
            isUrgent: false,
            createdAt: now,
            daysBefore: 1,
            targetDate: now.addingTimeInterval(86_400),
            kindRawValue: TaskAutoKind.service.rawValue
        )
        store.addTask(seedTask)
        XCTAssertEqual(store.tasks.map(\.id), [seedTask.id])

        // 1. reload(from: DSMDataSnapshot) resets service status to .unknown and must not run auto-detection prematurely.
        let service = LaunchpadService(
            id: UUID(),
            name: "Jellyfin",
            iconText: "J",
            category: .media,
            status: .online,
            subtitle: "Container",
            detail: "jellyfin/jellyfin:latest",
            isMedia: true,
            cpu: 1.0,
            memoryText: "200 MB",
            memory: 0.1,
            ports: ["8096"],
            iconURL: nil,
            endpoint: URL(string: "https://nas.example.com:8096"),
            alternateEndpoint: nil,
            source: .container,
            isLaunchpadVisible: true
        )
        let healthyDevice = NASDevice(
            id: UUID(),
            name: "DS918",
            subtitle: "DSM",
            model: "DS918+",
            dsmVersion: "7.2",
            mode: .dsmOnly,
            cpu: 0.1,
            memory: 0.2,
            memoryUsedText: "3 GB",
            memoryTotalText: "16 GB",
            storageUsed: 0.4,
            storageUsedText: "4 TB",
            storageTotalText: "10 TB",
            storageFreeText: "6 TB",
            uptimeMinutes: 600,
            temperatureText: "35C",
            certificate: NASCertificateInfo(
                subject: "nas.example.com",
                issuer: "R3",
                validFrom: now.addingTimeInterval(-30 * 86_400),
                validUntil: now.addingTimeInterval(60 * 86_400),
                usesCustomTrust: false
            ),
            sshStatus: .enabled
        )
        let snapshot = DSMDataSnapshot(
            device: healthyDevice,
            services: [service],
            containers: [],
            files: [],
            tasks: [],
            videoLibraryItems: [],
            audioLibraryItems: [],
            discoveredDevices: [],
            containerInventoryAvailable: true,
            packageInventoryAvailable: true,
            reverseProxyInventoryAvailable: true,
            agentHealth: nil
        )
        store.reload(from: snapshot, persistSnapshot: false)
        XCTAssertEqual(store.services.first?.status, ServiceStatus.unknown)
        XCTAssertEqual(store.tasks.map(\.id), [seedTask.id], "Reload leaving .unknown service state must not mutate existing tasks")

        // 2. Disconnected runLiveAutoDetection must be a no-op.
        let disconnectedStore = NASConnectionStore(device: nil)
        await store.runLiveAutoDetection(using: disconnectedStore, now: now)
        XCTAssertEqual(store.tasks.map(\.id), [seedTask.id])

        // 3. Connected on LAN when DSM is unreachable (no domain/cert failure) must not mutate tasks.
        let endpoints = DSMConnectionEndpoints(
            primaryDomain: nil,
            lanAddress: URL(string: "http://192.168.1.64:5000")!
        )
        let lanSession = DSMSession(
            baseURL: URL(string: "http://192.168.1.64:5000")!,
            sid: "sid-lan",
            fileStationSID: nil,
            account: "tester",
            allowsSelfSignedCertificates: false,
            deviceID: nil,
            endpoints: endpoints,
            actualRoute: .lan
        )
        disconnectedStore.connect(device: healthyDevice, session: lanSession)
        var ops = DSMConnectionOperations()
        ops.isOnLocalWiFi = { true }
        ops.networkConnectionKind = { .wifi }
        ops.isReachable = { _ in false }
        await store.runLiveAutoDetection(using: disconnectedStore, operations: ops, now: now)
        XCTAssertEqual(store.tasks.map(\.id), [seedTask.id])
    }

    @MainActor
    func testLiveAutoDetectionClosesLANDomainBlindSpotAndTriggersCertUntrusted() async {
        let suite = "nastart.tests.t06.live.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let store = AppDataStore.isolatedTestingStore(defaults: defaults)
        let connection = NASConnectionStore(device: nil)
        let now = Date(timeIntervalSince1970: 1_760_000_000)

        let lanURL = URL(string: "http://192.168.1.64:5000")!
        let domainURL = URL(string: "https://nas.example.com:5001")!
        let endpoints = DSMConnectionEndpoints(
            primaryDomain: domainURL,
            lanAddress: lanURL
        )
        let session = DSMSession(
            baseURL: lanURL,
            sid: "sid-1",
            fileStationSID: nil,
            account: "tester",
            allowsSelfSignedCertificates: false,
            deviceID: nil,
            endpoints: endpoints,
            actualRoute: .lan
        )
        let device = NASDevice(
            id: UUID(),
            name: "DS918",
            subtitle: "DSM",
            model: "DS918+",
            dsmVersion: "7.2",
            mode: .dsmOnly,
            cpu: 0.1,
            memory: 0.2,
            memoryUsedText: "3 GB",
            memoryTotalText: "16 GB",
            storageUsed: 0.4,
            storageUsedText: "4 TB",
            storageTotalText: "10 TB",
            storageFreeText: "6 TB",
            uptimeMinutes: 600,
            temperatureText: "35C",
            certificate: NASCertificateInfo(
                subject: "nas.example.com",
                issuer: "R3",
                validFrom: now.addingTimeInterval(-30 * 86_400),
                validUntil: now.addingTimeInterval(60 * 86_400),
                usesCustomTrust: false
            ),
            sshStatus: .enabled
        )
        let remoteService = LaunchpadService(
            id: UUID(),
            name: "Emby",
            iconText: "E",
            category: .media,
            status: .online,
            subtitle: "Web",
            detail: "emby",
            isMedia: true,
            cpu: 1.0,
            memoryText: "100 MB",
            memory: 0.1,
            ports: ["8096"],
            iconURL: nil,
            endpoint: URL(string: "https://nas.example.com:8920"),
            alternateEndpoint: nil,
            source: .reverseProxy,
            isLaunchpadVisible: true
        )
        let snapshot = DSMDataSnapshot(
            device: device,
            services: [remoteService],
            containers: [],
            files: [],
            tasks: [],
            videoLibraryItems: [],
            audioLibraryItems: [],
            discoveredDevices: [],
            containerInventoryAvailable: true,
            packageInventoryAvailable: true,
            reverseProxyInventoryAvailable: true,
            agentHealth: nil
        )
        connection.connect(device: device, session: session)

        var ops = DSMConnectionOperations()
        ops.isOnLocalWiFi = { true }
        ops.networkConnectionKind = { .wifi }
        ops.probeReachability = { _ in .reachable }
        ops.loadRefreshSnapshot = { _ in snapshot }
        ops.refreshServiceHealth = { _ in }
        ops.probeEndpoint = { url, _ in
            url == domainURL ? .unreachable : .reachable
        }

        await store.runLiveAutoDetection(using: connection, operations: ops, now: now)
        let domainAlertID = TaskAutoDetectionEngine.stableID(forAutoKey: "domain:nas.example.com")
        XCTAssertEqual(store.tasks.map(\.id), [domainAlertID], "LAN session must detect remote primaryDomain outage")

        // Now simulate untrusted TLS certificate when probing remote domain.
        ops.probeEndpoint = { url, _ in
            url == domainURL ? .certificateUntrusted : .reachable
        }
        await store.runLiveAutoDetection(using: connection, operations: ops, now: now.addingTimeInterval(30))
        let certAlertID = TaskAutoDetectionEngine.stableID(forAutoKey: "cert:nas.example.com")
        XCTAssertTrue(store.hasUntrustedCertificate)
        XCTAssertTrue(store.tasks.contains(where: { $0.id == certAlertID && $0.title == "NAS 证书校验异常" }))
    }

    @MainActor
    func testSchedulerTracksReconcileTaskCoalescesAuthAndPreventsLateCancelNotification() async {
        let mock = MockTaskNotificationClient()
        mock.status = .notDetermined
        mock.nextRequestedStatus = .authorized
        ReminderNotificationScheduler.setTestingClient(mock)

        let now = Date()
        let task = TaskItem(
            id: UUID(),
            title: "SSL Cert",
            subtitle: "nas.example.com",
            symbol: "lock.shield",
            isUrgent: false,
            createdAt: now,
            daysBefore: 7,
            targetDate: now.addingTimeInterval(30 * 86_400),
            kindRawValue: "certificate"
        )
        let id = TaskReminderPolicy.notificationIdentifier(for: task.id)

        // 1. Concurrent schedule(requestsAuthorization: true) and reconcile(requestsAuthorization: false) coalesce auth requests.
        ReminderNotificationScheduler.schedule(task, requestsAuthorization: true)
        var cycles = Set<String>()
        let auth = await ReminderNotificationScheduler.reconcile(
            pending: [task],
            completed: [],
            notifiedCycles: &cycles,
            requestsAuthorization: false,
            now: now
        )
        XCTAssertEqual(auth, .authorized)
        XCTAssertEqual(mock.requestAuthCount, 1)
        XCTAssertNotNil(mock.scheduled[id])
        XCTAssertFalse(ReminderNotificationScheduler.hasActiveReconcileTask)

        // 2. Cancelling while reconcile is suspended at pendingIdentifiers prevents any late schedule.
        mock.scheduled.removeAll()
        let pendingEntered = expectation(description: "reconcile entered pendingIdentifiers")
        mock.blockNextPendingIdentifiers = true
        mock.pendingEnteredHandler = {
            pendingEntered.fulfill()
        }

        let reconcileHandle = Task<TaskAuthorizationState, Never> { @MainActor in
            var innerCycles = Set<String>()
            return await ReminderNotificationScheduler.reconcile(
                pending: [task],
                completed: [],
                notifiedCycles: &innerCycles,
                requestsAuthorization: false,
                now: now
            )
        }
        await fulfillment(of: [pendingEntered], timeout: 2)
        XCTAssertTrue(ReminderNotificationScheduler.hasActiveReconcileTask)

        ReminderNotificationScheduler.cancel(task)
        mock.resumePendingIdentifiers()
        _ = await reconcileHandle.value

        XCTAssertNil(mock.scheduled[id], "Cancelled task must never receive a late scheduled notification")
        XCTAssertFalse(ReminderNotificationScheduler.hasActiveReconcileTask)

        // 3. Switching authorization from .authorized -> .denied clears pending schedules.
        var resetCycles = Set<String>()
        _ = await ReminderNotificationScheduler.reconcile(
            pending: [task],
            completed: [],
            notifiedCycles: &resetCycles,
            requestsAuthorization: false,
            now: now
        )
        XCTAssertNotNil(mock.scheduled[id])
        mock.status = .denied
        let deniedState = await ReminderNotificationScheduler.reconcile(
            pending: [task],
            completed: [],
            notifiedCycles: &resetCycles,
            requestsAuthorization: false,
            now: now
        )
        XCTAssertEqual(deniedState, .denied)
        XCTAssertTrue(mock.scheduled.isEmpty)
    }

    func testTaskStatusDotToneUsesSeverityAndLifecycleNotServiceKind() {
        XCTAssertEqual(TaskStatusDotTone.resolve(isUrgent: true, lifecycle: .completed), .danger)
        XCTAssertEqual(TaskStatusDotTone.resolve(isUrgent: false, lifecycle: .expired(Date())), .danger)
        XCTAssertEqual(TaskStatusDotTone.resolve(isUrgent: false, lifecycle: .muted), .neutral)
        XCTAssertEqual(TaskStatusDotTone.resolve(isUrgent: false, lifecycle: .authorizationDenied), .neutral)
        XCTAssertEqual(TaskStatusDotTone.resolve(isUrgent: false, lifecycle: .completed), .warning)
        XCTAssertEqual(TaskStatusDotTone.resolve(isUrgent: false, lifecycle: .scheduled(Date())), .warning)
    }

    func testLaunchpadNASStatusNeverShowsOnlineWhenDisconnectedOrUnavailable() {
        let healthyDevice = MockAppDataProvider().device
        if case .online = LaunchpadNASStatus(connected: false, recovery: .idle, data: .current, device: healthyDevice) {
            XCTFail("Disconnected NAS must not display online")
        }
        if case .online = LaunchpadNASStatus(connected: true, recovery: .idle, data: .unavailable, device: healthyDevice) {
            XCTFail("Unavailable refresh state must not display online")
        }
        if case .online = LaunchpadNASStatus(connected: false, recovery: .restoring, data: .cached, device: healthyDevice) {
            XCTFail("Restoring state must not display online")
        }
        if case .online = LaunchpadNASStatus(connected: true, recovery: .idle, data: .cached, device: healthyDevice) {
            XCTFail("Cached state must not display online")
        }
    }
}

private final class AgentMockURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    static func install(_ handler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)) {
        lock.withLock { self.handler = handler }
    }

    static func reset() {
        lock.withLock { self.handler = nil }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let handler = Self.lock.withLock { Self.handler }
        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class AgentContractAndLifecycleTests: XCTestCase {
    private func mockSessionConfiguration() -> URLSessionConfiguration {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [AgentMockURLProtocol.self]
        return config
    }

    private func jsonResponse(url: URL, status: Int, body: [String: Any]) throws -> (HTTPURLResponse, Data) {
        let data = try JSONSerialization.data(withJSONObject: body)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (response, data)
    }

    override func tearDown() {
        AgentMockURLProtocol.reset()
        super.tearDown()
    }

    func testPairAndHandshakeEnforceAPIVersion1AndLegacyOrRevokedTokenRejection() async throws {
        let config = mockSessionConfiguration()
        let baseURL = URL(string: "http://192.168.10.20:8787")!

        AgentMockURLProtocol.install { request in
            let url = try XCTUnwrap(request.url)
            switch url.path {
            case "/v1/pair":
                return try self.jsonResponse(url: url, status: 200, body: [
                    "agentId": "agent-v2",
                    "apiVersion": 2,
                    "token": "tok-v2",
                    "hostIdentity": "ds918",
                    "providerHint": "synology",
                    "capabilities": ["heartbeat"]
                ])
            default:
                return try self.jsonResponse(url: url, status: 404, body: ["error": "not-found"])
            }
        }

        do {
            let client = try AgentClient(baseURL: baseURL, allowsSelfSignedCertificates: false, sessionConfiguration: config)
            _ = try await client.pair(code: "123456", allowsSelfSignedCertificates: false)
            XCTFail("Expected unsupportedAPIVersion for apiVersion=2")
        } catch AgentClientError.unsupportedAPIVersion {
            // Expected.
        }

        AgentMockURLProtocol.install { request in
            let url = try XCTUnwrap(request.url)
            let auth = request.value(forHTTPHeaderField: "Authorization")
            switch url.path {
            case "/v1/pair":
                return try self.jsonResponse(url: url, status: 200, body: [
                    "agentId": "agent-1",
                    "apiVersion": 1,
                    "token": "active-token",
                    "hostIdentity": "ds918",
                    "providerHint": "synology",
                    "capabilities": ["heartbeat", "docker.containers.read"]
                ])
            case "/v1/handshake":
                if auth == "Bearer active-token" {
                    return try self.jsonResponse(url: url, status: 200, body: [
                        "agentId": "agent-1",
                        "apiVersion": 1,
                        "agentVersion": "0.5.1",
                        "hostIdentity": "ds918",
                        "providerHint": "synology",
                        "permissionLevel": "read",
                        "capabilities": ["heartbeat", "docker.containers.read"],
                        "containerCount": 3,
                        "timestamp": 1_800_000_000
                    ])
                }
                return try self.jsonResponse(url: url, status: 401, body: ["error": "unauthorized"])
            default:
                return try self.jsonResponse(url: url, status: 404, body: ["error": "not-found"])
            }
        }

        weak var weakClient: AgentClient?
        let connection: StoredAgentConnection
        do {
            let client = try AgentClient(baseURL: baseURL, allowsSelfSignedCertificates: false, sessionConfiguration: config)
            weakClient = client
            connection = try await client.pair(code: "123456", allowsSelfSignedCertificates: false)
            let handshake = try await client.handshake(connection: connection)
            XCTAssertEqual(handshake.agentId, "agent-1")
            XCTAssertEqual(handshake.apiVersion, 1)
        }
        XCTAssertNil(weakClient, "AgentClient must deallocate and invalidate its URLSession")

        let staleConnection = StoredAgentConnection(
            baseURLString: connection.baseURLString,
            agentID: connection.agentID,
            token: "revoked-legacy-token",
            hostIdentity: connection.hostIdentity,
            providerHint: connection.providerHint,
            capabilities: connection.capabilities,
            allowsSelfSignedCertificates: false,
            pairedAt: connection.pairedAt
        )
        do {
            let client = try AgentClient(baseURL: baseURL, allowsSelfSignedCertificates: false, sessionConfiguration: config)
            _ = try await client.handshake(connection: staleConnection)
            XCTFail("Expected unauthorized for revoked legacy token")
        } catch AgentClientError.unauthorized {
            // Expected.
        }
    }

    func testCandidateIdentitySkipsWrongHostUnauthorizedAndFallsBackForSelfSignedHTTPS() async throws {
        let selfSignedMDNS = StoredAgentConnection(
            baseURLString: "https://ds918.local:8787",
            agentID: "expected-agent",
            token: "good-token",
            hostIdentity: "ds918",
            providerHint: "synology",
            capabilities: ["heartbeat"],
            allowsSelfSignedCertificates: true,
            pairedAt: Date()
        )
        let endpoints = DSMConnectionEndpoints(
            primaryDomain: URL(string: "https://nas.example.com:5001")!,
            lanAddress: URL(string: "http://192.168.10.25:5000")!
        )
        XCTAssertEqual(
            AgentClient.candidateURLs(for: selfSignedMDNS, sessionEndpoints: endpoints).map(\.absoluteString),
            ["https://ds918.local:8787", "https://192.168.10.25:8787"]
        )

        let httpConnection = StoredAgentConnection(
            baseURLString: "http://ds918.local:8787",
            agentID: "expected-agent",
            token: "good-token",
            hostIdentity: "ds918",
            providerHint: "synology",
            capabilities: ["heartbeat"],
            allowsSelfSignedCertificates: false,
            pairedAt: Date()
        )
        let config = mockSessionConfiguration()
        AgentMockURLProtocol.install { request in
            let url = try XCTUnwrap(request.url)
            if url.host == "ds918.local" {
                // Wrong host at stale primary responds with mismatched agentId (or 401).
                return try self.jsonResponse(url: url, status: 200, body: [
                    "agentId": "other-agent",
                    "apiVersion": 1,
                    "agentVersion": "0.5.1",
                    "hostIdentity": "wrong-nas",
                    "providerHint": "synology",
                    "permissionLevel": "read",
                    "capabilities": ["heartbeat"],
                    "containerCount": 0,
                    "timestamp": 1_800_000_000
                ])
            }
            return try self.jsonResponse(url: url, status: 200, body: [
                "agentId": "expected-agent",
                "apiVersion": 1,
                "agentVersion": "0.5.1",
                "hostIdentity": "ds918",
                "providerHint": "synology",
                "permissionLevel": "read",
                "capabilities": ["heartbeat"],
                "containerCount": 2,
                "timestamp": 1_800_000_000
            ])
        }

        let (handshake, resolvedURL) = try await AgentClient.performWithCandidates(
            connection: httpConnection,
            sessionEndpoints: endpoints,
            sessionConfiguration: config
        ) { client, _ in
            try await client.handshake(connection: httpConnection)
        }
        XCTAssertEqual(handshake.agentId, "expected-agent")
        XCTAssertEqual(resolvedURL.host, "192.168.10.25")
    }

    func testSSHPostInstallPairsHTTPFallbackWhenHTTPSUnavailable() async throws {
        let config = mockSessionConfiguration()
        var schemesTried: [String] = []
        AgentMockURLProtocol.install { request in
            let url = try XCTUnwrap(request.url)
            schemesTried.append(url.scheme ?? "")
            if url.scheme == "https" {
                throw URLError(.cannotConnectToHost)
            }
            switch url.path {
            case "/v1/pair":
                return try self.jsonResponse(url: url, status: 200, body: [
                    "agentId": "ssh-agent",
                    "apiVersion": 1,
                    "token": "ssh-token",
                    "hostIdentity": "nas-ssh",
                    "providerHint": "synology",
                    "capabilities": ["heartbeat"]
                ])
            case "/v1/handshake":
                return try self.jsonResponse(url: url, status: 200, body: [
                    "agentId": "ssh-agent",
                    "apiVersion": 1,
                    "agentVersion": "0.5.1",
                    "hostIdentity": "nas-ssh",
                    "providerHint": "synology",
                    "permissionLevel": "read",
                    "capabilities": ["heartbeat"],
                    "containerCount": 1,
                    "timestamp": 1_800_000_000
                ])
            default:
                return try self.jsonResponse(url: url, status: 404, body: ["error": "not-found"])
            }
        }

        let result = try await AgentClient.pairInstalledAgent(
            host: "192.168.10.30",
            port: 8_787,
            code: "654321",
            sessionConfiguration: config
        )
        XCTAssertEqual(schemesTried.first, "https")
        XCTAssertEqual(result.connection.baseURLString, "http://192.168.10.30:8787")
        XCTAssertFalse(result.connection.allowsSelfSignedCertificates)
        XCTAssertEqual(result.handshake.agentId, "ssh-agent")
    }

    @MainActor
    func testAgentOnlyPairingSnapshotRecoveryRePairingDisconnectAndInfraAlertFilter() async throws {
        let suiteName = "nastart.tests.agentonly.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // Clear any existing DSM session by switching to isolated empty store without Keychain calls.
        let isolatedConnStore = NASConnectionStore(offlineFixture: MockAppDataProvider().device)
        let store = AppDataStore.isolatedTestingStore(provider: DisconnectedAppDataProvider(), defaults: defaults)

        let firstConn = StoredAgentConnection(
            baseURLString: "http://192.168.10.40:8787",
            agentID: "agent-alpha",
            token: "token-alpha",
            hostIdentity: "linux-box",
            providerHint: "generic-linux",
            capabilities: ["heartbeat", "docker.containers.read"],
            allowsSelfSignedCertificates: false,
            pairedAt: now
        )
        let firstHandshake = AgentHandshake(
            agentId: "agent-alpha",
            apiVersion: 1,
            agentVersion: "0.5.1",
            hostIdentity: "linux-box",
            providerHint: "generic-linux",
            permissionLevel: "read",
            capabilities: ["heartbeat", "docker.containers.read"],
            containerCount: 2,
            timestamp: Int(now.timeIntervalSince1970)
        )
        let firstSnapshot = AgentSnapshot(
            agentId: "agent-alpha",
            apiVersion: 1,
            agentVersion: "0.5.1",
            timestamp: Int(now.timeIntervalSince1970),
            host: AgentSnapshot.Host(
                hostname: "linux-box",
                platform: "linux",
                platformRelease: "6.8",
                architecture: "x86_64",
                loadAverage: [0.2, 0.2, 0.2],
                memory: AgentSnapshot.Host.Memory(totalBytes: 16_000, usedBytes: 8_000),
                storage: AgentSnapshot.Host.Storage(totalBytes: 100_000, usedBytes: 25_000, freeBytes: 75_000)
            ),
            containers: [
                AgentSnapshot.Container(
                    id: "c-jellyfin",
                    name: "jellyfin",
                    image: "jellyfin/jellyfin:latest",
                    state: "running",
                    status: "Up",
                    ports: ["8096:8096/tcp"],
                    endpoints: [AgentSnapshot.Container.Endpoint(scheme: "http", port: 8096)]
                ),
                AgentSnapshot.Container(
                    id: "c-agent",
                    name: "nastart-agent-spk-agent-1",
                    image: "changlwtju/nastart-agent:0.5.1",
                    state: "exited",
                    status: "Exited",
                    ports: ["8787:8787/tcp"],
                    endpoints: [AgentSnapshot.Container.Endpoint(scheme: "http", port: 8787)]
                )
            ],
            inventory: AgentSnapshot.Inventory(dockerAvailable: true, dockerError: nil)
        )

        // Agent-only infra filter checks.
        XCTAssertTrue(DSMServiceIdentity.isInfrastructureContainer(image: "changlwtju/nastart-agent:0.5.1"))
        XCTAssertTrue(DSMServiceIdentity.isInfrastructureContainer(image: "changlwtju/nastart-agent-proxy:0.5.1"))
        XCTAssertFalse(DSMServiceIdentity.isInfrastructureContainer(image: "jellyfin/jellyfin:latest"))

        let connURL = URL(string: "http://192.168.10.40:8787")!
        store.reload(
            from: AgentSnapshotMerger.agentOnlySnapshot(
                from: firstSnapshot,
                agentBaseURL: connURL,
                health: firstHandshakeSnapshot(handshake: firstHandshake, now: now)
            ),
            persistSnapshot: false
        )
        XCTAssertEqual(store.sourceKind, .agent)
        XCTAssertEqual(store.device.mode, .agentOnly)
        XCTAssertEqual(store.dataRefreshState, .current)
        XCTAssertEqual(store.containers.count, 2)
        // Offline nastart-agent-spk-agent-1 must NOT produce a "服务不可达" task alert.
        store.runTaskAutoDetection(connectionStore: isolatedConnStore, now: now)
        XCTAssertFalse(store.tasks.contains { $0.title.contains("nastart-agent-spk-agent-1") })

        // Re-pair to a second Agent ID replaces previous agentHealth cleanly.
        let secondHandshake = AgentHandshake(
            agentId: "agent-beta",
            apiVersion: 1,
            agentVersion: "0.5.1",
            hostIdentity: "linux-box-2",
            providerHint: "generic-linux",
            permissionLevel: "read",
            capabilities: ["heartbeat"],
            containerCount: 0,
            timestamp: Int(now.timeIntervalSince1970)
        )
        let secondConn = StoredAgentConnection(
            baseURLString: "http://192.168.10.41:8787",
            agentID: "agent-beta",
            token: "token-beta",
            hostIdentity: "linux-box-2",
            providerHint: "generic-linux",
            capabilities: ["heartbeat"],
            allowsSelfSignedCertificates: false,
            pairedAt: now
        )
        isolatedConnStore.setTestingAgentConnection(secondConn)
        let secondSnapshot = AgentSnapshot(
            agentId: "agent-beta",
            apiVersion: 1,
            agentVersion: "0.5.1",
            timestamp: Int(now.timeIntervalSince1970),
            host: firstSnapshot.host,
            containers: [],
            inventory: AgentSnapshot.Inventory(dockerAvailable: true, dockerError: nil)
        )
        let secondConnURL = URL(string: "http://192.168.10.41:8787")!
        await store.applyPairedAgentConnection(
            secondConn,
            handshake: secondHandshake,
            using: isolatedConnStore,
            agentOnlyFetcher: { _, _ in (secondHandshake, secondSnapshot, secondConnURL) }
        )
        XCTAssertEqual(store.agentHealth?.agentID, "agent-beta")
        XCTAssertEqual(store.sourceKind, .agent)
        XCTAssertEqual(store.device.mode, .agentOnly)

        // Merged DSM + Agent cleanly strips Agent-synthesized services and downgrades mode on disconnect.
        let dsmBase = DSMDataSnapshot(
            device: MockAppDataProvider().device,
            services: [
                LaunchpadService(
                    id: UUID(),
                    name: "File Station",
                    iconText: "FS",
                    category: .favorites,
                    status: .online,
                    subtitle: "DSM",
                    detail: "File Station",
                    isMedia: false,
                    cpu: nil,
                    memoryText: nil,
                    ports: ["5001"],
                    endpoint: URL(string: "https://192.168.10.40:5001"),
                    source: .dsm,
                    isLaunchpadVisible: true
                )
            ],
            containers: [],
            files: [],
            tasks: [],
            videoLibraryItems: [],
            audioLibraryItems: [],
            discoveredDevices: [],
            containerInventoryAvailable: true,
            packageInventoryAvailable: true,
            reverseProxyInventoryAvailable: false,
            agentHealth: nil
        )
        let merged = AgentSnapshotMerger.merge(
            dsm: dsmBase,
            agent: firstSnapshot,
            agentBaseURL: connURL,
            health: firstHandshakeSnapshot(handshake: firstHandshake, now: now)
        )
        XCTAssertEqual(merged.device.mode, .dsmWithAgent)
        XCTAssertTrue(merged.services.contains { $0.detail.hasPrefix("Agent · ") })

        let stripped = AgentSnapshotMerger.withoutAgent(from: merged)
        XCTAssertEqual(stripped.device.mode, .dsmOnly)
        XCTAssertNil(stripped.agentHealth)
        XCTAssertFalse(stripped.services.contains { $0.detail.hasPrefix("Agent · ") })
        XCTAssertTrue(stripped.services.contains { $0.name == "File Station" })

        // Disconnect clears Agent-only data back to unavailable.
        store.reload(
            from: AgentSnapshotMerger.agentOnlySnapshot(
                from: firstSnapshot,
                agentBaseURL: connURL,
                health: firstHandshakeSnapshot(handshake: firstHandshake, now: now)
            ),
            persistSnapshot: false
        )
        isolatedConnStore.setTestingAgentConnection(nil)
        await store.handleAgentDisconnected(using: isolatedConnStore)
        XCTAssertEqual(store.sourceKind, .mock)
        XCTAssertEqual(store.dataRefreshState, .unavailable)
        XCTAssertNil(store.agentHealth)
    }

    @MainActor
    func testRunTaskAutoDetectionResolvesPreExistingInfrastructureServiceAlerts() {
        let suiteName = "nastart.tests.legacyinfra.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let oldDate = Date(timeIntervalSince1970: 1_790_000_000)
        let rerunDate = Date(timeIntervalSince1970: 1_800_000_000)

        let infraService = LaunchpadService(
            id: UUID(),
            name: "nastart-agent-spk-agent-1",
            iconText: "NA",
            category: .tools,
            status: .offline,
            subtitle: "Docker",
            detail: "changlwtju/nastart-agent:0.5.1",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            ports: ["8787"],
            endpoint: nil,
            source: .container,
            isLaunchpadVisible: false
        )
        let realOfflineService = LaunchpadService(
            id: UUID(),
            name: "jellyfin",
            iconText: "JF",
            category: .media,
            status: .offline,
            subtitle: "Docker",
            detail: "jellyfin/jellyfin:latest",
            isMedia: true,
            cpu: nil,
            memoryText: nil,
            ports: ["8096"],
            endpoint: nil,
            source: .container,
            isLaunchpadVisible: true
        )

        let keyedAlertID = TaskAutoDetectionEngine.stableID(forAutoKey: "service:" + infraService.launchpadVisibilityKey.lowercased())
        let orphanAlertID = UUID()
        let legacyKeyedTask = TaskItem(
            id: keyedAlertID,
            title: "服务不可达：nastart-agent-spk-agent-1",
            subtitle: "最近健康检测未响应，请检查容器运行或网络映射",
            symbol: "server.rack",
            isUrgent: false,
            createdAt: oldDate,
            daysBefore: 1,
            targetDate: oldDate.addingTimeInterval(86_400),
            kindRawValue: TaskAutoKind.service.rawValue
        )
        let orphanProxyTask = TaskItem(
            id: orphanAlertID,
            title: "服务不可达：nastart-agent-proxy",
            subtitle: "最近健康检测未响应，请检查容器运行或网络映射",
            symbol: "server.rack",
            isUrgent: false,
            createdAt: oldDate,
            daysBefore: 1,
            targetDate: oldDate.addingTimeInterval(86_400),
            kindRawValue: TaskAutoKind.service.rawValue
        )

        _ = LocalTaskStore(defaults: defaults).save(
            pending: [legacyKeyedTask, orphanProxyTask],
            history: [],
            deletedTasks: []
        )

        struct ServiceFixtureProvider: AppDataProviding {
            let device: NASDevice
            let services: [LaunchpadService]
            let containers: [DockerContainer] = []
            let files: [FileItem] = []
            let tasks: [TaskItem] = []
            let videoLibraryItems: [MediaItem] = []
            let audioLibraryItems: [MediaItem] = []
            let discoveredDevices: [DiscoveredNASDevice] = []
            let agentHealth: AgentHealthSnapshot? = nil
        }

        let isolatedConnStore = NASConnectionStore(offlineFixture: MockAppDataProvider().device)
        let store = AppDataStore.isolatedTestingStore(provider: DisconnectedAppDataProvider(), defaults: defaults)
        XCTAssertEqual(store.tasks.count, 2)

        store.reload(
            from: ServiceFixtureProvider(
                device: MockAppDataProvider().device,
                services: [infraService, realOfflineService]
            ),
            persistSnapshot: false
        )
        store.runTaskAutoDetection(connectionStore: isolatedConnStore, now: rerunDate)

        XCTAssertFalse(store.tasks.contains { $0.id == keyedAlertID })
        XCTAssertFalse(store.tasks.contains { $0.id == orphanAlertID })
        XCTAssertFalse(store.tasks.contains { $0.title.contains("nastart-agent") })
        XCTAssertTrue(store.completedTasks.contains { $0.id == keyedAlertID && $0.completedAt == rerunDate })
        XCTAssertTrue(store.completedTasks.contains { $0.id == orphanAlertID && $0.completedAt == rerunDate })
        XCTAssertTrue(store.tasks.contains { $0.title == "服务不可达：jellyfin" })
    }

    private func firstHandshakeSnapshot(handshake: AgentHandshake, now: Date) -> AgentHealthSnapshot {
        AgentHealthSnapshot(handshake: handshake, seenAt: now)
    }
}

private final class T05MockURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class T05EndpointAndBrowserTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        try await super.setUp()
        suiteName = "nastart.tests.t05.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() async throws {
        T05MockURLProtocol.handler = nil
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        try await super.tearDown()
    }

    private func makeMockSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [T05MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    func testSubsonicReusesLoginForDSMBoundAlternatePortAndProtocol() throws {
        let lan = try XCTUnwrap(URL(string: "http://192.168.42.10:4533/app/"))
        // Different protocol/port on the same host, then a DSM-bound reverse-proxy hostname.
        for address in ["https://192.168.42.10:4534", "https://music.example.test:4534"] {
            let saved = try XCTUnwrap(URL(string: address))
            let service = subsonicService(endpoint: lan, alternate: saved)
            let routes = SubsonicLibraryEndpointPolicy.endpoints(for: service, dsmBaseURL: lan, override: nil)
            XCTAssertEqual(routes, [lan, saved])
            XCTAssertEqual(SubsonicLibraryEndpointPolicy.serviceDetailEndpoint(
                for: service, dsmBaseURL: lan, override: nil, hasSavedLogin: { $0 == saved }), saved)
            let sameRoute = try XCTUnwrap(URL(string: "http://192.168.42.10:4533/app"))
            XCTAssertEqual(SubsonicLibraryEndpointPolicy.serviceDetailEndpoint(
                for: service, dsmBaseURL: lan, override: sameRoute, hasSavedLogin: { $0 == saved }), saved)
            XCTAssertEqual(SubsonicLibraryEndpointPolicy.serviceDetailEndpoint(
                for: service, dsmBaseURL: lan, override: nil, hasSavedLogin: { _ in false }), lan)
        }
    }

    func testSubsonicKeepsIndependentInstancesAndExplicitOverridesScoped() throws {
        let lan = try XCTUnwrap(URL(string: "http://192.0.2.10:4533/app/"))
        let first = subsonicService(endpoint: lan)
        for address in ["https://192.0.2.10:4534", "https://other.example.test:4534"] {
            let other = try XCTUnwrap(URL(string: address))
            let second = subsonicService(endpoint: other)
            XCTAssertNotEqual(first.id, second.id)
            XCTAssertEqual(SubsonicLibraryEndpointPolicy.serviceDetailEndpoint(
                for: first, dsmBaseURL: lan, override: nil, hasSavedLogin: { $0 == second.endpoint }), lan)
            XCTAssertEqual(SubsonicLibraryEndpointPolicy.serviceDetailEndpoint(
                for: first, dsmBaseURL: lan, override: other, hasSavedLogin: { $0 == lan }), other)
        }
    }

    func testSubsonicOverrideLookupLeavesLegacyConfigurationInPlace() throws {
        let lan = try XCTUnwrap(URL(string: "http://192.0.2.10:4533/app/"))
        let configured = try XCTUnwrap(URL(string: "https://music.example.test:4534"))
        let service = subsonicService(endpoint: lan)
        let key = "nastart.service.endpoint.192.0.2.10.\(service.id.uuidString.lowercased())"
        let migratedKey = "nastart.service.endpoint.v2.dsm:fixture.\(service.id.uuidString.lowercased())"
        defaults.set(configured.absoluteString, forKey: key)
        let session = DSMSession(baseURL: lan, sid: "fixture", fileStationSID: nil, account: "fixture",
                                 allowsSelfSignedCertificates: false, deviceID: "fixture")
        XCTAssertEqual(ServiceEndpointOverrides.load(
            service: service, session: session, migrateLegacy: false, defaults: defaults), configured)
        XCTAssertEqual(defaults.string(forKey: key), configured.absoluteString)
        XCTAssertNil(defaults.string(forKey: migratedKey))
    }

    private func subsonicService(endpoint: URL, alternate: URL? = nil) -> LaunchpadService {
        LaunchpadService(id: UUID(), name: "Navidrome", iconText: "NV", category: .media,
                         status: .online, subtitle: "", detail: "navidrome", isMedia: true,
                         cpu: nil, memoryText: nil, endpoint: endpoint, alternateEndpoint: alternate,
                         source: .container)
    }

    func testServiceEndpointOverridesIsolateDevicesAndMigrateLegacyHostKeys() {
        let sharedServiceID = UUID(uuidString: "A1F38D26-9B9F-43B3-965F-001A21D22401")!
        let service = LaunchpadService(
            id: sharedServiceID,
            name: "Jellyfin",
            iconText: "JF",
            category: .media,
            status: .online,
            subtitle: "Media",
            detail: "jellyfin/jellyfin:latest",
            isMedia: true,
            cpu: nil,
            memoryText: nil,
            endpoint: URL(string: "http://192.168.1.10:8096"),
            source: .container
        )

        // Missing scope never shares a global "nas" bucket.
        XCTAssertNil(ServiceEndpointOverrides.load(service: service, session: nil, agentConnection: nil, defaults: defaults))

        let sessionAlphaDomain = DSMSession(
            baseURL: URL(string: "https://alpha.example.com:5001")!,
            sid: "sid-alpha",
            fileStationSID: "fs-alpha",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-alpha",
            endpoints: DSMConnectionEndpoints(
                primaryDomain: URL(string: "https://alpha.example.com:5001"),
                lanAddress: URL(string: "http://192.168.10.20:5000"),
                publicAddress: nil
            )
        )
        let sessionBeta = DSMSession(
            baseURL: URL(string: "https://beta.example.com:5001")!,
            sid: "sid-beta",
            fileStationSID: "fs-beta",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-beta",
            endpoints: DSMConnectionEndpoints(legacyBaseURL: URL(string: "https://beta.example.com:5001")!)
        )

        // Seed legacy host-keyed override for alpha.example.com; reading with sessionAlphaDomain migrates it.
        let legacyKey = "nastart.service.endpoint.alpha.example.com.\(sharedServiceID.uuidString.lowercased())"
        defaults.set("https://media-alpha.example.com:8920", forKey: legacyKey)

        let loadedAlpha = ServiceEndpointOverrides.load(service: service, session: sessionAlphaDomain, defaults: defaults)
        XCTAssertEqual(loadedAlpha, URL(string: "https://media-alpha.example.com:8920"))
        XCTAssertNil(defaults.string(forKey: legacyKey))

        // Switching route to LAN IP on the same NAS (device-alpha) still resolves the migrated override.
        let sessionAlphaLAN = DSMSession(
            baseURL: URL(string: "http://192.168.10.20:5000")!,
            sid: "sid-alpha-2",
            fileStationSID: "fs-alpha-2",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-alpha",
            endpoints: sessionAlphaDomain.endpoints
        )
        XCTAssertEqual(
            ServiceEndpointOverrides.load(service: service, session: sessionAlphaLAN, defaults: defaults),
            URL(string: "https://media-alpha.example.com:8920")
        )

        // Second NAS (device-beta) never sees alpha's override and stores its own independently.
        XCTAssertNil(ServiceEndpointOverrides.load(service: service, session: sessionBeta, defaults: defaults))
        ServiceEndpointOverrides.save(URL(string: "http://100.64.1.8:8096"), service: service, session: sessionBeta, defaults: defaults)
        XCTAssertEqual(
            ServiceEndpointOverrides.load(service: service, session: sessionBeta, defaults: defaults),
            URL(string: "http://100.64.1.8:8096")
        )
        XCTAssertEqual(
            ServiceEndpointOverrides.load(service: service, session: sessionAlphaLAN, defaults: defaults),
            URL(string: "https://media-alpha.example.com:8920")
        )
    }

    @MainActor
    func testPrivateNetworkClassificationTailscaleSingleLabelAndDisplayedStatusConsistency() throws {
        XCTAssertTrue(NetworkHostClassifier.isPrivate("100.64.0.1"))
        XCTAssertTrue(NetworkHostClassifier.isPrivate("100.127.255.254"))
        XCTAssertTrue(NetworkHostClassifier.isPrivate("nas"))
        XCTAssertTrue(NetworkHostClassifier.isPrivate("diskstation.internal"))
        XCTAssertFalse(NetworkHostClassifier.isPrivate("100.128.0.1"))
        XCTAssertFalse(NetworkHostClassifier.isPrivate("nas.example.com"))

        let tailscaleHTTP = try DSMClient.normalizedBaseURL(from: "100.64.0.9:5000", defaultScheme: "http")
        XCTAssertEqual(tailscaleHTTP, URL(string: "http://100.64.0.9:5000"))
        let singleLabelHTTP = try DSMClient.normalizedBaseURL(from: "nas:5000", defaultScheme: "http")
        XCTAssertEqual(singleLabelHTTP, URL(string: "http://nas:5000"))

        let store = AppDataStore.isolatedTestingStore(provider: DisconnectedAppDataProvider(), defaults: defaults)
        let dsmService = LaunchpadService(
            id: UUID(),
            name: "DSM",
            iconText: "DSM",
            category: .favorites,
            status: .online,
            subtitle: "DSM",
            detail: "service.dsm.detail",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            endpoint: URL(string: "https://nas.example.com:5001"),
            source: .dsm
        )
        XCTAssertEqual(store.displayedStatus(for: dsmService), .warning)
        XCTAssertEqual(store.displayedStatusTitleKey(for: dsmService), "service.dsm.login_required")
    }

    @MainActor
    func testCellularSwitchPrunesStaleLANAndManualRefreshPreemptsForegroundAnd119Recovers() async throws {
        let connStore = NASConnectionStore(offlineFixture: MockAppDataProvider().device)
        let remoteURL = URL(string: "https://nas.example.com:5001")!
        let lanURL = URL(string: "http://192.168.10.20:5000")!
        let initialSession = DSMSession(
            baseURL: remoteURL,
            sid: "sid-old",
            fileStationSID: "fs-old",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-one",
            endpoints: DSMConnectionEndpoints(primaryDomain: remoteURL, lanAddress: lanURL, publicAddress: nil)
        )
        connStore.connect(device: MockAppDataProvider().device, session: initialSession)

        let store = AppDataStore.isolatedTestingStore(provider: MockAppDataProvider(), defaults: defaults)
        store.activateDSMSession(session: initialSession, useAgent: false)

        // Switching off Wi-Fi prunes the stale LAN route from both connectionStore and data source.
        _ = store.pruneStaleLANAddressIfNeeded(using: connStore, isOnLocalWiFi: false)
        XCTAssertNil(connStore.dsmSession?.endpoints.lanAddress)
        XCTAssertEqual(connStore.dsmSession?.authenticationGeneration, initialSession.authenticationGeneration)

        // Foreground refresh in flight must be preempted by manual force: true refresh, rejecting the older snapshot.
        let gateEntered = expectation(description: "foreground refresh entered")
        let releaseForeground = LockedBox<CheckedContinuation<AppDataProviding, Never>?>(nil)
        var foregroundOps = DSMConnectionOperations()
        foregroundOps.isOnLocalWiFi = { false }
        foregroundOps.isReachable = { _ in true }
        foregroundOps.refreshServiceHealth = { _ in }
        foregroundOps.loadRefreshSnapshot = { _ in
            gateEntered.fulfill()
            return await withCheckedContinuation { cont in
                releaseForeground.value = cont
            }
        }
        let staleProvider = MockAppDataProvider()
        let foregroundTask = Task {
            await store.refreshDSM(session: initialSession, useAgent: false, force: false, operations: foregroundOps)
        }
        await fulfillment(of: [gateEntered], timeout: 2)

        var manualOps = DSMConnectionOperations()
        manualOps.isOnLocalWiFi = { false }
        manualOps.isReachable = { _ in true }
        manualOps.refreshServiceHealth = { _ in }
        manualOps.loadRefreshSnapshot = { _ in
            DSMDataSnapshot(
                device: NASDevice(
                    id: UUID(), name: "Fresh-NAS", subtitle: "DSM", model: "DS918+", dsmVersion: "7.2",
                    mode: .dsmOnly, cpu: 0.1, memory: 0.2, memoryUsedText: "2 GB", memoryTotalText: "8 GB",
                    storageUsed: 0.3, storageUsedText: "3 TB", storageTotalText: "10 TB", storageFreeText: "7 TB",
                    uptimeMinutes: 10, temperatureText: "35C", certificate: nil, sshStatus: .enabled
                ),
                services: [], containers: [], files: [], tasks: [],
                videoLibraryItems: [], audioLibraryItems: [], discoveredDevices: [],
                containerInventoryAvailable: true, packageInventoryAvailable: true, reverseProxyInventoryAvailable: true,
                agentHealth: nil
            )
        }
        let manualSuccess = await store.refreshDSM(session: initialSession, useAgent: false, force: true, operations: manualOps)
        XCTAssertTrue(manualSuccess)
        XCTAssertEqual(store.device.name, "Fresh-NAS")

        releaseForeground.value?.resume(returning: staleProvider)
        _ = await foregroundTask.value
        XCTAssertEqual(store.device.name, "Fresh-NAS")

        // Verify 119 recovery boundary: expired session marks DSM unreachable until restored.
        T05MockURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.path == "/webapi/query.cgi" {
                let json = #"{"success":true,"data":{"SYNO.FileStation.List":{"path":"/webapi/entry.cgi","minVersion":1,"maxVersion":2}}}"#
                return (response, Data(json.utf8))
            }
            let json = #"{"success":false,"error":{"code":119}}"#
            return (response, Data(json.utf8))
        }
        let failingClient = DSMClient(baseURL: remoteURL, urlSession: makeMockSession())
        do {
            _ = try await failingClient.listFolderListing(session: initialSession, folderPath: "/Movies")
            XCTFail("Expected 119 error")
        } catch let error as DSMClientError {
            guard case .apiFailed(code: 119) = error else {
                return XCTFail("Unexpected DSMClientError: \(error)")
            }
        }
    }

    @MainActor
    func testFolderListingTruncationFlagAndInvalidatePreservesNeedsRetry() async throws {
        // 1. FolderBrowserLoader truncation, failure, and interrupted load recovery states.
        let loader = FolderBrowserLoader()
        let sourceID = UUID()
        await loader.loadListing(sourceID: sourceID, isConnected: { true }) {
            DSMFolderListing(
                items: [FileItem(id: UUID(), name: "movie.mkv", subtitle: "/media/movie.mkv", path: "/media/movie.mkv", kind: .video, sizeText: "1 GB", children: [])],
                isTruncated: true
            )
        }
        XCTAssertTrue(loader.didLoad)
        XCTAssertTrue(loader.isTruncated)
        XCTAssertNil(loader.errorKey)

        // Interrupted initial load keeps needsRetry = true across .onDisappear invalidate().
        let loader2 = FolderBrowserLoader()
        let source2 = UUID()
        let entered = expectation(description: "load entered")
        let gate = LockedBox<CheckedContinuation<Void, Never>?>(nil)
        let task = Task {
            await loader2.loadListing(sourceID: source2, isConnected: { true }) {
                entered.fulfill()
                await withCheckedContinuation { cont in
                    gate.value = cont
                }
                return DSMFolderListing(items: [], isTruncated: false)
            }
        }
        await fulfillment(of: [entered], timeout: 2)
        loader2.invalidate()
        XCTAssertTrue(loader2.needsRetry)
        XCTAssertFalse(loader2.didLoad)
        gate.value?.resume()
        await task.value

        // 2. DSMClient 25,000 cap explicitly reports isTruncated = true instead of silently dropping tail items.
        T05MockURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.path == "/webapi/query.cgi" {
                let json = #"{"success":true,"data":{"SYNO.FileStation.List":{"path":"/webapi/entry.cgi","minVersion":1,"maxVersion":2}}}"#
                return (response, Data(json.utf8))
            }
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let offset = Int(components?.queryItems?.first(where: { $0.name == "offset" })?.value ?? "0") ?? 0
            let filesJSON = (0..<500).map { index -> String in
                let number = offset + index
                return #"{"name":"file-\#(number).mkv","path":"/big/file-\#(number).mkv","isdir":false,"additional":{"size":1024}}"#
            }.joined(separator: ",")
            let payload = #"{"success":true,"data":{"total":26000,"files":[\#(filesJSON)]}}"#
            return (response, Data(payload.utf8))
        }
        let client = DSMClient(baseURL: URL(string: "https://nas.example.com:5001")!, urlSession: makeMockSession())
        let session = DSMSession(
            baseURL: URL(string: "https://nas.example.com:5001")!,
            sid: "sid",
            fileStationSID: "fs-sid",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-big"
        )
        let listing = try await client.listFolderListing(session: session, folderPath: "/big")
        XCTAssertEqual(listing.items.count, 25_000)
        XCTAssertTrue(listing.isTruncated)
    }

    @MainActor
    func testOverriddenEndpointHealthProbeAnd119SessionRecoveryFlow() async throws {
        let server = try LocalT05HTTPServer { requestPath in
            if requestPath.hasPrefix("/override-health") {
                return (200, Data())
            }
            if requestPath.contains("/webapi/query.cgi") {
                let json = #"{"success":true,"data":{"SYNO.FileStation.List":{"path":"/webapi/entry.cgi","minVersion":1,"maxVersion":2}}}"#
                return (200, Data(json.utf8))
            }
            if requestPath.contains("_sid=sid-old") {
                let json = #"{"success":false,"error":{"code":119}}"#
                return (200, Data(json.utf8))
            }
            if requestPath.contains("_sid=sid-fresh") {
                let json = #"{"success":true,"data":{"total":1,"files":[{"name":"recovered.mkv","path":"/Movies/recovered.mkv","isdir":false,"additional":{"size":1024}}]}}"#
                return (200, Data(json.utf8))
            }
            return (404, Data())
        }
        defer { server.stop() }
        let baseURL = try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)"))

        // 1. Overridden service endpoint is actually health-probed instead of unreachable auto endpoint.
        let deadService = LaunchpadService(
            id: UUID(),
            name: "Jellyfin",
            iconText: "JF",
            category: .media,
            status: .unknown,
            subtitle: "Docker",
            detail: "jellyfin/jellyfin:latest",
            isMedia: true,
            cpu: nil,
            memoryText: nil,
            endpoint: URL(string: "http://127.0.0.1:1/unreachable"),
            source: .container
        )
        let expiredSession = DSMSession(
            baseURL: baseURL,
            sid: "sid-old",
            fileStationSID: "sid-old",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-loopback"
        )
        let overrideURL = baseURL.appendingPathComponent("override-health")
        ServiceEndpointOverrides.save(overrideURL, service: deadService, session: expiredSession, defaults: defaults)

        let connStore = NASConnectionStore(offlineFixture: MockAppDataProvider().device)
        connStore.connect(device: MockAppDataProvider().device, session: expiredSession)

        let store = AppDataStore.isolatedTestingStore(provider: DisconnectedAppDataProvider(), defaults: defaults)
        let initialSnapshot = DSMDataSnapshot(
            device: MockAppDataProvider().device,
            services: [deadService],
            containers: [],
            files: [],
            tasks: [],
            videoLibraryItems: [],
            audioLibraryItems: [],
            discoveredDevices: [],
            containerInventoryAvailable: true,
            packageInventoryAvailable: false,
            reverseProxyInventoryAvailable: false,
            agentHealth: nil
        )
        store.activateDSM(snapshot: initialSnapshot, session: expiredSession, useAgent: false, persistSnapshot: false)
        await store.refreshServiceHealth(defaults: defaults)
        XCTAssertEqual(store.services.first(where: { $0.id == deadService.id })?.status, .online)
        XCTAssertEqual(store.serviceHealth[deadService.id]?.status, .online)

        // 2. Folder listing receiving DSM 119 triggers single-flight recovery and retries once with fresh SID.
        var recoveryOps = DSMConnectionOperations()
        recoveryOps.isOnLocalWiFi = { true }
        recoveryOps.refreshServiceHealth = { _ in }
        recoveryOps.saveCredential = { _ in }
        recoveryOps.logout = { _, _ in }
        recoveryOps.discoverLAN = { _ in nil }
        recoveryOps.loadSnapshot = { _, _ in initialSnapshot }
        recoveryOps.loadCredential = {
            StoredNASCredential(
                baseURLString: baseURL.absoluteString,
                account: "admin",
                password: "secret",
                useAgent: false,
                allowsSelfSignedCertificates: false,
                deviceID: "device-loopback"
            )
        }
        let freshSession = DSMSession(
            baseURL: baseURL,
            sid: "sid-fresh",
            fileStationSID: "sid-fresh",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-loopback"
        )
        recoveryOps.login = { _, _ in
            DSMLoginResult(client: DSMClient(baseURL: baseURL), session: freshSession)
        }
        recoveryOps.attachFileStation = { result, _, _ in result.session }

        let recoveredListing = try await store.loadFolderListing(
            path: "/Movies",
            forceRefresh: true,
            using: connStore,
            operations: recoveryOps
        )
        XCTAssertEqual(recoveredListing.items.map(\.name), ["recovered.mkv"])
        XCTAssertEqual(connStore.dsmSession?.sid, "sid-fresh")
    }

    func testDSMFolderListingFallsBackToPostFormForSpecialCharactersAndRejectsMissingFilesArray() async throws {
        let baseURL = URL(string: "https://nas.example.com:5001")!
        let session = DSMSession(
            baseURL: baseURL,
            sid: "sid-special",
            fileStationSID: "fs-sid-special",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-special"
        )
        let mi3Folder = "/video/media/movie/碟中谍3 4K原盘REMUX [杜比视界] [国英双语] [内封简英双字]"
        let herStoryFolder = "/video/media/movie/好东西.Her.Story.2024.2160p.WEB-DL.H265.HQ.DTS5.1-HHWEB"

        var methodsSeen: [String] = []
        T05MockURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.path == "/webapi/query.cgi" {
                let json = #"{"success":true,"data":{"SYNO.FileStation.List":{"path":"/webapi/entry.cgi","minVersion":1,"maxVersion":2}}}"#
                return (response, Data(json.utf8))
            }
            let method = request.httpMethod ?? "GET"
            methodsSeen.append(method)
            let rawQuery: String
            if method == "POST" {
                let bodyData: Data?
                if let body = request.httpBody {
                    bodyData = body
                } else if let stream = request.httpBodyStream {
                    stream.open()
                    defer { stream.close() }
                    var collected = Data()
                    var buffer = [UInt8](repeating: 0, count: 4096)
                    while stream.hasBytesAvailable {
                        let read = stream.read(&buffer, maxLength: buffer.count)
                        if read > 0 {
                            collected.append(buffer, count: read)
                        } else {
                            break
                        }
                    }
                    bodyData = collected
                } else {
                    bodyData = nil
                }
                rawQuery = bodyData.flatMap { String(data: $0, encoding: .utf8) } ?? (url.query ?? "")
            } else {
                rawQuery = url.query ?? ""
            }
            var comps = URLComponents()
            comps.percentEncodedQuery = rawQuery
            let folderPath = comps.queryItems?.first(where: { $0.name == "folder_path" })?.value ?? ""

            if folderPath == mi3Folder {
                if method == "GET" {
                    let empty = #"{"success":true,"data":{"total":0,"files":[]}}"#
                    return (response, Data(empty.utf8))
                }
                let populated = #"{"success":true,"data":{"total":1,"files":[{"name":"MI3.mkv","path":"/video/media/movie/碟中谍3 4K原盘REMUX [杜比视界] [国英双语] [内封简英双字]/MI3.mkv","isdir":false,"additional":{"size":50000000000}}]}}"#
                return (response, Data(populated.utf8))
            }
            if folderPath == herStoryFolder {
                if method == "GET" {
                    let failed = #"{"success":false,"error":{"code":408}}"#
                    return (response, Data(failed.utf8))
                }
                let populated = #"{"success":true,"data":{"total":1,"files":[{"name":"Her.Story.2024.mkv","path":"/video/media/movie/好东西.Her.Story.2024.2160p.WEB-DL.H265.HQ.DTS5.1-HHWEB/Her.Story.2024.mkv","isdir":false,"additional":{"size":18000000000}}]}}"#
                return (response, Data(populated.utf8))
            }
            let malformed = #"{"success":true,"data":{}}"#
            return (response, Data(malformed.utf8))
        }

        let client = DSMClient(baseURL: baseURL, urlSession: makeMockSession())

        let mi3Listing = try await client.listFolderListing(session: session, folderPath: mi3Folder)
        XCTAssertEqual(mi3Listing.items.map(\.name), ["MI3.mkv"])
        XCTAssertTrue(methodsSeen.contains("POST"))

        let herStoryListing = try await client.listFolderListing(session: session, folderPath: herStoryFolder)
        XCTAssertEqual(herStoryListing.items.map(\.name), ["Her.Story.2024.mkv"])

        do {
            _ = try await client.listFolderListing(session: session, folderPath: "/video/media/movie/broken")
            XCTFail("Expected invalidResponse when files array is absent")
        } catch let error as DSMClientError {
            guard case .invalidResponse = error else {
                return XCTFail("Unexpected DSMClientError: \(error)")
            }
        }
    }

    func testDSMFolderListingUsesJSONQuotedFolderPathForBracketsAndPreservesErrors() async throws {
        let baseURL = URL(string: "https://nas.example.com:5001")!
        let session = DSMSession(
            baseURL: baseURL,
            sid: "sid-brackets",
            fileStationSID: "fs-sid-brackets",
            account: "admin",
            allowsSelfSignedCertificates: false,
            deviceID: "device-brackets"
        )
        let mi3Folder = "/video/media/movie/碟中谍3 4K原盘REMUX [杜比视界] [国英双语] [内封简英双字]"
        let jsonQuotedMI3 = "\"\(mi3Folder)\""

        // 1. Verify formEncodedQuery percent-encodes spaces, brackets, Chinese UTF-8, and JSON quotes.
        let encodedQuery = try XCTUnwrap(DSMURLBuilder.formEncodedQuery([
            URLQueryItem(name: "folder_path", value: jsonQuotedMI3)
        ]))
        XCTAssertTrue(encodedQuery.contains("%5B"), "Expected [ to be percent-encoded: \(encodedQuery)")
        XCTAssertTrue(encodedQuery.contains("%5D"), "Expected ] to be percent-encoded: \(encodedQuery)")
        XCTAssertTrue(encodedQuery.contains("%20"), "Expected spaces to be percent-encoded: \(encodedQuery)")
        XCTAssertTrue(encodedQuery.contains("%22"), "Expected JSON quotes to be percent-encoded: \(encodedQuery)")

        func extractFolderPath(from request: URLRequest) -> String {
            let method = request.httpMethod ?? "GET"
            let rawQuery: String
            if method == "POST" {
                let bodyData: Data?
                if let body = request.httpBody {
                    bodyData = body
                } else if let stream = request.httpBodyStream {
                    stream.open()
                    defer { stream.close() }
                    var collected = Data()
                    var buffer = [UInt8](repeating: 0, count: 4096)
                    while stream.hasBytesAvailable {
                        let read = stream.read(&buffer, maxLength: buffer.count)
                        if read > 0 { collected.append(buffer, count: read) } else { break }
                    }
                    bodyData = collected
                } else {
                    bodyData = nil
                }
                rawQuery = bodyData.flatMap { String(data: $0, encoding: .utf8) } ?? (request.url?.query ?? "")
            } else {
                rawQuery = request.url?.query ?? ""
            }
            var comps = URLComponents()
            comps.percentEncodedQuery = rawQuery
            return comps.queryItems?.first(where: { $0.name == "folder_path" })?.value ?? ""
        }

        // 2. When unquoted folder_path with brackets returns empty files: [], JSON-quoted variant recovers.
        var seenPaths: [String] = []
        T05MockURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.path == "/webapi/query.cgi" {
                let json = #"{"success":true,"data":{"SYNO.FileStation.List":{"path":"/webapi/entry.cgi","minVersion":1,"maxVersion":2}}}"#
                return (response, Data(json.utf8))
            }
            let folderPath = extractFolderPath(from: request)
            seenPaths.append(folderPath)
            if folderPath == jsonQuotedMI3 {
                let populated = #"{"success":true,"data":{"total":1,"files":[{"name":"Mission.Impossible.III.2006.2160p.REMUX.mkv","path":"/video/media/movie/碟中谍3 4K原盘REMUX [杜比视界] [国英双语] [内封简英双字]/Mission.Impossible.III.2006.2160p.REMUX.mkv","isdir":false,"additional":{"size":58400000000}}]}}"#
                return (response, Data(populated.utf8))
            }
            let empty = #"{"success":true,"data":{"total":0,"files":[]}}"#
            return (response, Data(empty.utf8))
        }

        let client = DSMClient(baseURL: baseURL, urlSession: makeMockSession())
        let listing = try await client.listFolderListing(session: session, folderPath: mi3Folder)
        XCTAssertEqual(listing.items.map(\.name), ["Mission.Impossible.III.2006.2160p.REMUX.mkv"])
        XCTAssertTrue(seenPaths.contains(mi3Folder))
        XCTAssertTrue(seenPaths.contains(jsonQuotedMI3))

        // 3. Session expiry (119) during POST fallback after empty GET must propagate instead of returning empty.
        T05MockURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.path == "/webapi/query.cgi" {
                let json = #"{"success":true,"data":{"SYNO.FileStation.List":{"path":"/webapi/entry.cgi","minVersion":1,"maxVersion":2}}}"#
                return (response, Data(json.utf8))
            }
            if (request.httpMethod ?? "GET") == "POST" {
                let expired = #"{"success":false,"error":{"code":119}}"#
                return (response, Data(expired.utf8))
            }
            let empty = #"{"success":true,"data":{"total":0,"files":[]}}"#
            return (response, Data(empty.utf8))
        }
        do {
            _ = try await client.listFolderListing(session: session, folderPath: mi3Folder)
            XCTFail("Expected 119 error to propagate instead of silently returning empty array")
        } catch let error as DSMClientError {
            guard case .apiFailed(code: 119) = error else {
                return XCTFail("Unexpected DSMClientError: \(error)")
            }
        }

        // 4. API error (408) across all variants must throw instead of silently returning empty array.
        T05MockURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.path == "/webapi/query.cgi" {
                let json = #"{"success":true,"data":{"SYNO.FileStation.List":{"path":"/webapi/entry.cgi","minVersion":1,"maxVersion":2}}}"#
                return (response, Data(json.utf8))
            }
            let failed = #"{"success":false,"error":{"code":408}}"#
            return (response, Data(failed.utf8))
        }
        do {
            _ = try await client.listFolderListing(session: session, folderPath: mi3Folder)
            XCTFail("Expected 408 error to throw instead of silently returning empty array")
        } catch let error as DSMClientError {
            guard case .apiFailed(code: 408) = error else {
                return XCTFail("Unexpected DSMClientError: \(error)")
            }
        }
    }

    func testKSOptionsPolicyPreservesHardwareDecodeForInterlacedM2TSWithoutAffectingMKV() {
        for container in ["m2ts", "ts", "mts", "M2TS"] {
            XCTAssertTrue(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: container, fieldOrder: .tt))
            XCTAssertTrue(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: container, fieldOrder: .tb))
            XCTAssertTrue(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: container, fieldOrder: .bb))
            XCTAssertTrue(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: container, fieldOrder: .bt))
            XCTAssertFalse(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: container, fieldOrder: .progressive))
            XCTAssertFalse(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: container, fieldOrder: .unknown))
        }
        XCTAssertFalse(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: "mkv", fieldOrder: .tt))
        XCTAssertFalse(PlaybackKSOptionsPolicy.preservesHardwareDecodeForTransportStream(container: "mp4", fieldOrder: .tb))
    }
}

final class NetworkLibraryCredentialRecoveryTests: XCTestCase {
    @MainActor func testSavedCredentialRetryIdentifiesDeniedRootAndCommitsOnlyWhenBothRootsPass() async throws {
        let requests = LockedBox<[String]>([])
        let seriesDenied = LockedBox(true)
        let moviePath = "/saved/Movies/"
        let seriesPath = "/saved/Series/"
        let server = try LocalT05HTTPServer(contentType: "application/xml") { path in
            requests.value.append(path)
            guard path == moviePath || (path == seriesPath && !seriesDenied.value) else { return (403, Data()) }
            let listing = """
            <d:multistatus xmlns:d="DAV:"><d:response><d:href>\(path)</d:href>
            <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>
            <d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response></d:multistatus>
            """
            return (207, Data(listing.utf8))
        }
        defer { server.stop() }

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = NetworkLibraryStore(directory: directory)
        let scope = try WebDAVScope(address: "http://127.0.0.1:\(server.port)/saved/")
        let credential = WebDAVCredential(username: "fixture-reader", password: "fixture-password")
        let connection = NetworkStorageConnection(name: "Saved connection", scope: scope)
        let unrelated = NetworkStorageConnection(name: "Another connection", scope: scope)

        func library(named name: String, on connection: NetworkStorageConnection) throws -> NetworkLibrary {
            let root = try DAVPath(name)
            var library = NetworkLibrary(name: name, scope: scope, root: root, connectionID: connection.id)
            library.files = [RemoteMediaEntry(path: try root.appendingLiteralName("Indexed.mkv"), isDirectory: false, size: 10)]
            return library
        }

        let movies = try library(named: "Movies", on: connection)
        let series = try library(named: "Series", on: connection)
        let other = try library(named: "Other", on: unrelated)
        defer {
            for id in [connection.id, movies.id, series.id] { NetworkCredentialVault.remove(id) }
        }
        try NetworkCredentialVault.save(credential, connection: connection)
        try NetworkCredentialVault.save(credential, library: movies)
        try NetworkCredentialVault.save(credential, library: series)
        try await store.addConnection(connection, library: movies)
        try await store.add(series)
        try await store.addConnection(unrelated, library: other)
        let originalIndex = try await store.libraries()

        let model = NetworkLibrariesModel(tmdbDefaults: nil, store: store)
        await model.refresh()
        for library in originalIndex { model.recordScanFailure(NetworkMediaError.http(401), for: library) }

        do {
            try await model.editConnection(connection, name: "Verified", scope: scope, credential: credential)
            XCTFail("The second directory denied this credential")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("HTTP 403"), error.localizedDescription)
            XCTAssertTrue(error.localizedDescription.contains(series.folderPath), error.localizedDescription)
        }
        XCTAssertEqual(requests.value, [moviePath, seriesPath])
        XCTAssertEqual(model.connections, [connection, unrelated])
        XCTAssertEqual(model.libraries, originalIndex)
        for library in [movies, series] { XCTAssertEqual(model.webDAVCredentialRecovery(for: library)?.id, connection.id) }

        seriesDenied.value = false
        requests.value = []
        try await model.editConnection(connection, name: "Verified", scope: scope, credential: credential)

        XCTAssertEqual(requests.value, [moviePath, seriesPath])
        XCTAssertEqual(model.connections.map(\.id), [connection.id, unrelated.id])
        XCTAssertEqual(model.connections.first?.name, "Verified")
        XCTAssertEqual(model.libraries, originalIndex)
        XCTAssertNil(model.scanFailure(for: movies.id))
        XCTAssertNil(model.scanFailure(for: series.id))
        XCTAssertEqual(model.webDAVCredentialRecovery(for: other)?.id, unrelated.id)
    }

    @MainActor func testSavedCredentialRetryPreservesRecognizablePosterImagesAcross401Partial403AndRecovery() async throws {
        func makeSolidPNG(width: Int, height: Int, red: UInt8, green: UInt8, blue: UInt8) throws -> Data {
            var pixels = Data(capacity: width * height * 4)
            for _ in 0..<(width * height) {
                pixels.append(contentsOf: [red, green, blue, 255])
            }
            let bitmap = try XCTUnwrap(CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: try XCTUnwrap(CGDataProvider(data: pixels as CFData)),
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            ))
            let output = NSMutableData()
            let encoder = try XCTUnwrap(CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil))
            CGImageDestinationAddImage(encoder, bitmap, nil)
            XCTAssertTrue(CGImageDestinationFinalize(encoder))
            return output as Data
        }

        func centerRGBAComponents(of cgImage: CGImage) throws -> (r: UInt8, g: UInt8, b: UInt8) {
            var rgba = [UInt8](repeating: 0, count: 4)
            let context = try XCTUnwrap(CGContext(
                data: &rgba,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return (rgba[0], rgba[1], rgba[2])
        }

        let moviesPosterPNG = try makeSolidPNG(width: 12, height: 18, red: 220, green: 40, blue: 40)
        let seriesPosterPNG = try makeSolidPNG(width: 16, height: 24, red: 30, green: 90, blue: 230)
        XCTAssertNotEqual(moviesPosterPNG, seriesPosterPNG)

        let dirRequests = LockedBox<[String]>([])
        let posterRequests = LockedBox<[String]>([])
        let blockPosters = LockedBox(false)
        let moviesDenied = LockedBox(false)
        let seriesDenied = LockedBox(false)
        let moviePath = "/saved/Movies/"
        let seriesPath = "/saved/Series/"
        let moviePosterPath = "/saved/Movies/Movie-poster.png"
        let seriesPosterPath = "/saved/Series/Show-poster.png"

        let server = try LocalT05HTTPServer(contentType: "application/xml") { path in
            if path == moviePosterPath || path == seriesPosterPath {
                posterRequests.value.append(path)
                if blockPosters.value { return (401, Data()) }
                return (200, path == moviePosterPath ? moviesPosterPNG : seriesPosterPNG)
            }
            dirRequests.value.append(path)
            if path == moviePath {
                if moviesDenied.value { return (401, Data()) }
            } else if path == seriesPath {
                if seriesDenied.value { return (403, Data()) }
            } else {
                return (403, Data())
            }
            let listing = """
            <d:multistatus xmlns:d="DAV:"><d:response><d:href>\(path)</d:href>
            <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>
            <d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response></d:multistatus>
            """
            return (207, Data(listing.utf8))
        }
        defer { server.stop() }

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = NetworkLibraryStore(directory: directory)
        let scope = try WebDAVScope(address: "http://127.0.0.1:\(server.port)/saved/")
        let credential = WebDAVCredential(username: "fixture-reader", password: "fixture-password")
        let connection = NetworkStorageConnection(name: "Saved connection", scope: scope)

        func makeLibrary(named name: String, videoName: String, posterName: String, etag: String, size: Int64) throws -> NetworkLibrary {
            let root = try DAVPath(name)
            var lib = NetworkLibrary(name: name, scope: scope, root: root, connectionID: connection.id)
            let posterEntry = RemoteMediaEntry(path: try root.appendingLiteralName(posterName), isDirectory: false, size: size, etag: etag)
            var video = RemoteMediaEntry(path: try root.appendingLiteralName(videoName), isDirectory: false, size: 1024)
            video.metadata = LocalMediaMetadata(title: name, artwork: LocalArtworkReference(posterEntry))
            lib.files = [video]
            lib.lastCompletedScan = Date(timeIntervalSince1970: 1)
            lib.artworkScanVersion = 5
            return lib
        }

        let movies = try makeLibrary(named: "Movies", videoName: "Movie.mkv", posterName: "Movie-poster.png",
            etag: "\"movies-v1\"", size: Int64(moviesPosterPNG.count))
        let series = try makeLibrary(named: "Series", videoName: "Show.mkv", posterName: "Show-poster.png",
            etag: "\"series-v1\"", size: Int64(seriesPosterPNG.count))
        defer {
            Task { @MainActor in
                await LocalArtworkCache.shared.remove(movies.id)
                await LocalArtworkCache.shared.remove(series.id)
            }
            for id in [connection.id, movies.id, series.id] { NetworkCredentialVault.remove(id) }
        }
        try NetworkCredentialVault.save(credential, connection: connection)
        try NetworkCredentialVault.save(credential, library: movies)
        try NetworkCredentialVault.save(credential, library: series)
        try await store.addConnection(connection, library: movies)
        try await store.add(series)
        let originalIndex = try await store.libraries()

        let model = NetworkLibrariesModel(tmdbDefaults: nil, store: store)
        await model.refresh()

        // Pre-seed recognizable cached poster images from the authorized fixture before 401 occurs.
        let seededMovies = try await model.artwork(library: movies, file: movies.files[0])
        let seededSeries = try await model.artwork(library: series, file: series.files[0])
        XCTAssertEqual(seededMovies, moviesPosterPNG)
        XCTAssertEqual(seededSeries, seriesPosterPNG)
        XCTAssertEqual(Set(posterRequests.value), [moviePosterPath, seriesPosterPath])

        // Block all subsequent remote poster requests so any loss or placeholder fallback fails loudly.
        blockPosters.value = true
        posterRequests.value = []

        @MainActor func assertRenderedPoster(
            for library: NetworkLibrary,
            expectedData: Data,
            expectedSize: (width: Int, height: Int),
            isCrimson: Bool,
            stage: String
        ) async throws {
            let cachedBytes = try await model.artwork(library: library, file: library.files[0])
            XCTAssertEqual(cachedBytes, expectedData, "[\(stage)] Cached poster bytes altered for \(library.name)")

            DecodedArtworkCache.shared.removeAll()
            var rendered: CGImage?
            let host = UIHostingController(rootView: NetworkLocalPoster(
                library: library,
                file: library.files[0],
                model: model,
                onImage: { image in rendered = image }
            ).frame(width: 120, height: 180))

            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 240))
            window.rootViewController = host
            window.makeKeyAndVisible()
            defer { window.isHidden = true; window.rootViewController = nil }

            for _ in 0..<40 where rendered == nil {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            let image = try XCTUnwrap(rendered, "[\(stage)] Expected rendered poster image for \(library.name), not placeholder")
            XCTAssertEqual(image.width, expectedSize.width, "[\(stage)] Poster width mismatch")
            XCTAssertEqual(image.height, expectedSize.height, "[\(stage)] Poster height mismatch")
            let pixel = try centerRGBAComponents(of: image)
            if isCrimson {
                XCTAssertGreaterThan(pixel.r, 180, "[\(stage)] Expected crimson poster R channel, got \(pixel)")
                XCTAssertLessThan(pixel.b, 80, "[\(stage)] Expected crimson poster B channel, got \(pixel)")
            } else {
                XCTAssertGreaterThan(pixel.b, 180, "[\(stage)] Expected cobalt poster B channel, got \(pixel)")
                XCTAssertLessThan(pixel.r, 80, "[\(stage)] Expected cobalt poster R channel, got \(pixel)")
            }
            XCTAssertTrue(posterRequests.value.isEmpty, "[\(stage)] Must preserve cached poster instead of fetching from 401/403 server")
        }

        // Stage 1: Both libraries report HTTP 401 while keeping recognizable cached posters.
        moviesDenied.value = true
        seriesDenied.value = true
        for library in originalIndex {
            model.recordScanFailure(NetworkMediaError.http(401), for: library)
        }
        XCTAssertEqual(model.webDAVCredentialRecovery(for: movies)?.id, connection.id)
        XCTAssertEqual(model.webDAVCredentialRecovery(for: series)?.id, connection.id)
        try await assertRenderedPoster(for: movies, expectedData: moviesPosterPNG, expectedSize: (12, 18), isCrimson: true, stage: "Stage1-401")
        try await assertRenderedPoster(for: series, expectedData: seriesPosterPNG, expectedSize: (16, 24), isCrimson: false, stage: "Stage1-401")

        // Stage 2: First submit returns 207 on /saved/Movies and 403 on /saved/Series; both keep posters & recovery prompts.
        moviesDenied.value = false
        seriesDenied.value = true
        dirRequests.value = []
        do {
            try await model.editConnection(connection, name: "Verified", scope: scope, credential: credential)
            XCTFail("Expected partial 403 on /saved/Series")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("HTTP 403"), error.localizedDescription)
            XCTAssertTrue(error.localizedDescription.contains(series.folderPath), error.localizedDescription)
        }
        XCTAssertEqual(dirRequests.value, [moviePath, seriesPath])
        XCTAssertEqual(model.libraries, originalIndex)
        XCTAssertEqual(model.webDAVCredentialRecovery(for: movies)?.id, connection.id)
        XCTAssertEqual(model.webDAVCredentialRecovery(for: series)?.id, connection.id)
        try await assertRenderedPoster(for: movies, expectedData: moviesPosterPNG, expectedSize: (12, 18), isCrimson: true, stage: "Stage2-403")
        try await assertRenderedPoster(for: series, expectedData: seriesPosterPNG, expectedSize: (16, 24), isCrimson: false, stage: "Stage2-403")

        // Stage 3: Restore /saved/Series permission -> both return 207, both recovery prompts disappear, old posters remain.
        seriesDenied.value = false
        dirRequests.value = []
        try await model.editConnection(connection, name: "Verified", scope: scope, credential: credential)
        XCTAssertEqual(dirRequests.value, [moviePath, seriesPath])
        XCTAssertEqual(model.libraries, originalIndex)
        XCTAssertNil(model.scanFailure(for: movies.id))
        XCTAssertNil(model.scanFailure(for: series.id))
        XCTAssertNil(model.webDAVCredentialRecovery(for: movies))
        XCTAssertNil(model.webDAVCredentialRecovery(for: series))
        try await assertRenderedPoster(for: movies, expectedData: moviesPosterPNG, expectedSize: (12, 18), isCrimson: true, stage: "Stage3-Recovered")
        try await assertRenderedPoster(for: series, expectedData: seriesPosterPNG, expectedSize: (16, 24), isCrimson: false, stage: "Stage3-Recovered")
    }
}

private final class LocalT05HTTPServer {
    let port: UInt16
    private let listener: NWListener
    private let queue = DispatchQueue(label: "nastart.tests.t05.http")

    init(contentType: String = "application/json", handler: @escaping @Sendable (String) -> (Int, Data)) throws {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let queue = self.queue
        let listener = try NWListener(using: params, on: .any)
        self.listener = listener
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { state in
            if case .ready = state {
                ready.signal()
            } else if case .failed = state {
                ready.signal()
            }
        }
        listener.newConnectionHandler = { connection in
            connection.start(queue: queue)
            connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { data, _, _, _ in
                let raw = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                let firstLine = raw.split(separator: "\r\n", maxSplits: 1).first ?? ""
                let parts = firstLine.split(separator: " ")
                let path = parts.count >= 2 ? String(parts[1]) : "/"
                let (status, body) = handler(path)
                let head = "HTTP/1.1 \(status) OK\r\nContent-Type: \(contentType)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
                var responseData = Data(head.utf8)
                if parts.first != "HEAD" {
                    responseData.append(body)
                }
                connection.send(content: responseData, completion: .contentProcessed { _ in
                    connection.cancel()
                })
            }
        }
        listener.start(queue: queue)
        _ = ready.wait(timeout: .now() + 5)
        guard let boundPort = listener.port?.rawValue else {
            listener.cancel()
            throw URLError(.cannotOpenFile)
        }
        port = boundPort
    }

    func stop() {
        listener.cancel()
    }
}

private final class LockedBox<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: Value
    init(_ value: Value) { storage = value }
    var value: Value {
        get { lock.lock(); defer { lock.unlock() }; return storage }
        set { lock.lock(); storage = newValue; lock.unlock() }
    }
}
