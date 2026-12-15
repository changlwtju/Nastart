import XCTest
@testable import NetworkMedia

final class TaskAutomationTests: XCTestCase {
    func testReminderPolicyReconcilesSchedulingCancellationAndExpiry() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let activeID = UUID()
        let leadID = UUID()
        let expiredID = UUID()
        let mutedID = UUID()
        let completedID = UUID()
        let orphanID = UUID()

        let candidates = [
            TaskNotificationCandidate(
                id: activeID,
                title: "Cert Future",
                subtitle: "In 10 days",
                reminderDate: now.addingTimeInterval(3600),
                targetDate: now.addingTimeInterval(86_400),
                isMuted: false,
                isCompleted: false
            ),
            TaskNotificationCandidate(
                id: leadID,
                title: "Cert Lead Window",
                subtitle: "Within reminder window",
                reminderDate: now.addingTimeInterval(-600),
                targetDate: now.addingTimeInterval(86_400),
                isMuted: false,
                isCompleted: false
            ),
            TaskNotificationCandidate(
                id: expiredID,
                title: "Cert Expired",
                subtitle: "Past due",
                reminderDate: now.addingTimeInterval(-7200),
                targetDate: now.addingTimeInterval(-60),
                isMuted: false,
                isCompleted: false
            ),
            TaskNotificationCandidate(
                id: mutedID,
                title: "Muted",
                subtitle: "Silent",
                reminderDate: now.addingTimeInterval(3600),
                targetDate: now.addingTimeInterval(86_400),
                isMuted: true,
                isCompleted: false
            ),
            TaskNotificationCandidate(
                id: completedID,
                title: "Done",
                subtitle: "Finished",
                reminderDate: now.addingTimeInterval(3600),
                targetDate: now.addingTimeInterval(86_400),
                isMuted: false,
                isCompleted: true
            ),
        ]

        let plan = TaskReminderPolicy.reconcile(
            candidates: candidates,
            existingPendingIdentifiers: [
                TaskReminderPolicy.notificationIdentifier(for: expiredID),
                TaskReminderPolicy.notificationIdentifier(for: mutedID),
                TaskReminderPolicy.notificationIdentifier(for: orphanID),
            ],
            authorization: .authorized,
            notifiedCycles: [],
            now: now
        )

        XCTAssertEqual(Set(plan.toSchedule.map(\.taskID)), [activeID, leadID])
        let leadScheduled = try? XCTUnwrap(plan.toSchedule.first(where: { $0.taskID == leadID }))
        XCTAssertEqual(leadScheduled?.isImmediateLeadWindow, true)
        XCTAssertEqual(
            Set(plan.toCancelIdentifiers),
            Set([
                TaskReminderPolicy.notificationIdentifier(for: expiredID),
                TaskReminderPolicy.notificationIdentifier(for: mutedID),
                TaskReminderPolicy.notificationIdentifier(for: completedID),
                TaskReminderPolicy.notificationIdentifier(for: orphanID),
            ])
        )

        // Lead-window task already notified in this cycle cancels instead of nagging endlessly.
        let secondPlan = TaskReminderPolicy.reconcile(
            candidates: [candidates[1]],
            existingPendingIdentifiers: [],
            authorization: .authorized,
            notifiedCycles: [TaskReminderPolicy.cycleKey(for: candidates[1])],
            now: now
        )
        XCTAssertTrue(secondPlan.toSchedule.isEmpty)
        XCTAssertTrue(secondPlan.toCancelIdentifiers.contains(TaskReminderPolicy.notificationIdentifier(for: leadID)))

        // Denied permission reports clear status and schedules nothing.
        XCTAssertEqual(
            TaskReminderPolicy.status(for: candidates[0], authorization: .denied, now: now),
            .authorizationDenied
        )
        XCTAssertEqual(
            TaskReminderPolicy.status(for: candidates[2], authorization: .authorized, now: now),
            .expired(now.addingTimeInterval(-60))
        )
    }

    func testAutoDetectionRespectsTombstonesMuteAndResolution() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let certID = TaskAutoDetectionEngine.stableID(forAutoKey: "cert:nas.home")
        let domainID = TaskAutoDetectionEngine.stableID(forAutoKey: "domain:nas.example.com")
        let storageID = TaskAutoDetectionEngine.stableID(forAutoKey: "storage:volume1")

        let initial = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.home",
                certificateValidUntil: now.addingTimeInterval(5 * 86_400),
                domainHost: "nas.example.com",
                domainReachable: false,
                storageTarget: "volume1",
                storageUsedRatio: 0.92
            ),
            existingPending: [],
            existingCompleted: [],
            deletedIDs: [domainID],
            now: now
        )
        XCTAssertTrue(initial.changed)
        XCTAssertEqual(Set(initial.pending.map(\.id)), [certID, storageID])

        // Muting persists across refreshes.
        var mutedPending = initial.pending
        if let idx = mutedPending.firstIndex(where: { $0.id == certID }) {
            mutedPending[idx].isMuted = true
        }
        let afterMute = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.home",
                certificateValidUntil: now.addingTimeInterval(4 * 86_400),
                storageTarget: "volume1",
                storageUsedRatio: 0.92
            ),
            existingPending: mutedPending,
            existingCompleted: [],
            deletedIDs: [domainID],
            now: now.addingTimeInterval(60)
        )
        XCTAssertTrue(afterMute.pending.first(where: { $0.id == certID })?.isMuted == true)

        // When certificate is renewed (>30d) and storage drops below 85%, both auto-resolve into completed history.
        let recovered = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.home",
                certificateValidUntil: now.addingTimeInterval(90 * 86_400),
                storageTarget: "volume1",
                storageUsedRatio: 0.60
            ),
            existingPending: afterMute.pending,
            existingCompleted: [],
            deletedIDs: [domainID],
            now: now.addingTimeInterval(120)
        )
        XCTAssertTrue(recovered.changed)
        XCTAssertTrue(recovered.pending.isEmpty)
        XCTAssertEqual(Set(recovered.completed.map(\.id)), [certID, storageID])
    }

    func testCrossDeviceTaskPayloadMergeEnforcesTombstonesAndCompletion() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let deletedID = UUID()
        let completedOnPhoneID = UUID()
        let tvCreatedID = UUID()

        let local = SyncedTaskWorkspacePayload(
            pendingTasks: [
                TaskAutoSnapshotRecord(id: deletedID, title: "Deleted", subtitle: "", symbol: "bell", isUrgent: false, createdAt: now),
                TaskAutoSnapshotRecord(id: tvCreatedID, title: "TV Check", subtitle: "LAN", symbol: "server.rack", isUrgent: false, createdAt: now),
            ],
            completedTasks: [],
            deletedTasks: []
        )
        let remote = SyncedTaskWorkspacePayload(
            pendingTasks: [],
            completedTasks: [
                TaskAutoSnapshotRecord(
                    id: completedOnPhoneID,
                    title: "Phone Completed",
                    subtitle: "",
                    symbol: "checkmark",
                    isUrgent: false,
                    createdAt: now.addingTimeInterval(-100),
                    completedAt: now
                ),
            ],
            deletedTasks: [SyncedTaskTombstone(id: deletedID, deletedAt: now)]
        )

        let merged = local.merged(with: remote, prefersRemoteTasks: true, now: now)
        XCTAssertEqual(merged.pendingTasks.map(\.id), [tvCreatedID])
        XCTAssertEqual(merged.completedTasks.map(\.id), [completedOnPhoneID])
        XCTAssertEqual(merged.deletedTasks.map(\.id), [deletedID])
    }

    func testPrimaryVolumeStorageSelectorMatchesAcrossMultiVolumeAndCacheEntries() {
        let samples = [
            DSMStorageVolumeSample(id: "ssd_cache_1", name: "SSD Cache", totalBytes: 500_000_000_000, usedBytes: 450_000_000_000),
            DSMStorageVolumeSample(id: "volume_2", name: "Volume 2", totalBytes: 20_000_000_000_000, usedBytes: 4_200_000_000_000),
            DSMStorageVolumeSample(id: "volume_1", name: "Volume 1", totalBytes: 7_700_000_000_000, usedBytes: 420_000_000_000),
        ]
        let summary = DSMStorageMetrics.selectPrimarySummary(from: samples)
        XCTAssertEqual(summary?.totalBytes, 7_700_000_000_000)
        XCTAssertEqual(summary?.usedBytes, 420_000_000_000)
        XCTAssertEqual(summary?.usedRatio ?? -1, 420_000_000_000 / 7_700_000_000_000, accuracy: 0.0001)
        XCTAssertEqual(DSMStorageMetrics.ratioFromPercentage(summary?.usedPercentage) ?? -1, 420_000_000_000 / 7_700_000_000_000, accuracy: 0.0001)
    }

    func testUnknownInputsLeaveExistingTasksUnchanged() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let certID = TaskAutoDetectionEngine.stableID(forAutoKey: "cert:nas.example.com")
        let domainID = TaskAutoDetectionEngine.stableID(forAutoKey: "domain:nas.example.com")
        let serviceID = TaskAutoDetectionEngine.stableID(forAutoKey: "service:jellyfin")

        let pending = [
            TaskAutoSnapshotRecord(
                id: certID,
                title: "NAS 证书即将到期",
                subtitle: "nas.example.com 证书剩余约 5 天到期",
                symbol: "lock.shield",
                isUrgent: true,
                createdAt: now,
                daysBefore: 2,
                targetDate: now.addingTimeInterval(5 * 86_400),
                kindRawValue: TaskAutoKind.certificate.rawValue
            ),
            TaskAutoSnapshotRecord(
                id: domainID,
                title: "NAS 域名访问异常",
                subtitle: "当前无法访问域名 nas.example.com",
                symbol: "globe.badge.chevron.backward",
                isUrgent: true,
                createdAt: now,
                daysBefore: 1,
                targetDate: now.addingTimeInterval(86_400),
                kindRawValue: TaskAutoKind.domain.rawValue
            ),
            TaskAutoSnapshotRecord(
                id: serviceID,
                title: "服务不可达：Jellyfin",
                subtitle: "最近健康检测未响应",
                symbol: "server.rack",
                isUrgent: false,
                createdAt: now,
                daysBefore: 1,
                targetDate: now.addingTimeInterval(86_400),
                kindRawValue: TaskAutoKind.service.rawValue
            ),
        ]

        let result = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.example.com",
                certificateValidUntil: nil,
                certificateUntrusted: false,
                domainHost: "nas.example.com",
                domainReachable: nil,
                agentHost: "nas-agent",
                agentConfigured: true,
                agentReachable: nil,
                storageTarget: "DS918",
                storageUsedRatio: nil,
                serviceIssues: []
            ),
            existingPending: pending,
            existingCompleted: [],
            deletedIDs: [],
            now: now.addingTimeInterval(120)
        )

        XCTAssertFalse(result.changed)
        XCTAssertEqual(result.pending, pending)
        XCTAssertTrue(result.completed.isEmpty)
    }

    func testRemoteDomainOutageCoalescesSharedServiceFailuresIntoSingleAlert() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let domainID = TaskAutoDetectionEngine.stableID(forAutoKey: "domain:nas.example.com")
        let localServiceID = TaskAutoDetectionEngine.stableID(forAutoKey: "service:local-only")
        let staleServiceID = TaskAutoDetectionEngine.stableID(forAutoKey: "service:jellyfin")

        let stalePending = [
            TaskAutoSnapshotRecord(
                id: staleServiceID,
                title: "服务不可达：Jellyfin",
                subtitle: "stale",
                symbol: "server.rack",
                isUrgent: false,
                createdAt: now.addingTimeInterval(-300),
                daysBefore: 1,
                targetDate: now.addingTimeInterval(86_100),
                kindRawValue: TaskAutoKind.service.rawValue
            )
        ]

        let result = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                domainHost: "nas.example.com",
                domainReachable: false,
                serviceIssues: [
                    .init(key: "jellyfin", name: "Jellyfin", isOffline: true),
                    .init(key: "radarr", name: "Radarr", isOffline: true),
                    .init(key: "sonarr", name: "Sonarr", isOffline: true),
                    .init(key: "local-only", name: "LocalOnly", isOffline: true, sharesDomainOutage: false),
                ]
            ),
            existingPending: stalePending,
            existingCompleted: [],
            deletedIDs: [],
            now: now
        )

        XCTAssertTrue(result.changed)
        XCTAssertEqual(Set(result.pending.map(\.id)), [domainID, localServiceID])
        XCTAssertTrue(result.completed.isEmpty)
    }

    func testAutoDetectionPreservesSnoozeWithinCycleAndClearsOnNewCycle() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let certID = TaskAutoDetectionEngine.stableID(forAutoKey: "cert:nas.example.com")
        let domainID = TaskAutoDetectionEngine.stableID(forAutoKey: "domain:nas.example.com")
        let validUntil = now.addingTimeInterval(7 * 86_400)
        let snoozedUntil = now.addingTimeInterval(86_400)

        let existing = [
            TaskAutoSnapshotRecord(
                id: certID,
                title: "NAS 证书即将到期",
                subtitle: "nas.example.com 证书剩余约 8 天到期",
                symbol: "lock.shield",
                isUrgent: false,
                createdAt: now.addingTimeInterval(-3600),
                daysBefore: 4,
                targetDate: validUntil,
                nextReminderOverrideAt: snoozedUntil,
                kindRawValue: TaskAutoKind.certificate.rawValue
            ),
            TaskAutoSnapshotRecord(
                id: domainID,
                title: "旧标题",
                subtitle: "旧描述",
                symbol: "globe.badge.chevron.backward",
                isUrgent: false,
                createdAt: now.addingTimeInterval(-3600),
                daysBefore: 1,
                targetDate: now.addingTimeInterval(20 * 3600),
                nextReminderOverrideAt: snoozedUntil,
                kindRawValue: TaskAutoKind.domain.rawValue
            ),
        ]

        // Within same cert expiry cycle & ongoing outage, updating title/subtitle/urgency must keep Snooze.
        let sameCycle = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.example.com",
                certificateValidUntil: validUntil,
                domainHost: "nas.example.com",
                domainReachable: false
            ),
            existingPending: existing,
            existingCompleted: [],
            deletedIDs: [],
            now: now
        )
        XCTAssertTrue(sameCycle.changed)
        let updatedCert = try? XCTUnwrap(sameCycle.pending.first(where: { $0.id == certID }))
        let updatedDomain = try? XCTUnwrap(sameCycle.pending.first(where: { $0.id == domainID }))
        XCTAssertEqual(updatedCert?.nextReminderOverrideAt, snoozedUntil)
        XCTAssertEqual(updatedDomain?.nextReminderOverrideAt, snoozedUntil)
        XCTAssertTrue(updatedCert?.isUrgent ?? false)

        // Genuinely new certificate cycle (>=1h target shift) clears old Snooze.
        let newCycleTarget = validUntil.addingTimeInterval(15 * 86_400)
        let newCycle = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.example.com",
                certificateValidUntil: newCycleTarget
            ),
            existingPending: sameCycle.pending,
            existingCompleted: [],
            deletedIDs: [],
            now: now
        )
        let shiftedCert = try? XCTUnwrap(newCycle.pending.first(where: { $0.id == certID }))
        XCTAssertEqual(shiftedCert?.targetDate, newCycleTarget)
        XCTAssertNil(shiftedCert?.nextReminderOverrideAt)
    }

    func testShortLivedCertificateUnder48HoursTriggersAndCoalescesUntrustedCert() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let certID = TaskAutoDetectionEngine.stableID(forAutoKey: "cert:nas.example.com")

        let shortLived = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.example.com",
                certificateValidUntil: now.addingTimeInterval(18 * 3600)
            ),
            existingPending: [],
            existingCompleted: [],
            deletedIDs: [],
            now: now
        )
        XCTAssertEqual(shortLived.pending.count, 1)
        XCTAssertEqual(shortLived.pending.first?.daysBefore, 0)

        let untrusted = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(
                certificateHost: "nas.example.com",
                certificateUntrusted: true,
                serviceIssues: [
                    .init(key: "dsm", name: "DSM", isOffline: true),
                    .init(key: "jellyfin", name: "Jellyfin", isOffline: true),
                ]
            ),
            existingPending: [],
            existingCompleted: [],
            deletedIDs: [],
            now: now
        )
        XCTAssertEqual(untrusted.pending.map(\.id), [certID])
        XCTAssertEqual(untrusted.pending.first?.title, "NAS 证书校验异常")
    }
}
