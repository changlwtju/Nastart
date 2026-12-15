import CloudKit
import Combine
import Foundation
import NetworkMedia

@MainActor
final class TVCloudSyncStore: ObservableObject {
    static let containerIdentifier = "iCloud.com.changliwen.nastart"
    static let visibilityKey = "tv.service.visibility.v1"
    static let tasksKey = "tv.tasks.synced.v1"
    static let legacyTasksKey = "tv.tasks.local.v1"
    private static let migrationKey = "tv.service.visibility.iosKeysMigrated.v1"
    private static let pendingKey = "tv.service.visibility.pending.v1"
    private static let tasksPendingKey = "tv.tasks.synced.pending.v1"
    private static let legacyTasksMigratedKey = "tv.tasks.legacyMigrated.v1"

    private struct PendingVisibility: Codable, Equatable {
        var edits: [String: Bool]
        var updatedAt: Date
    }

    private struct PendingTasksEdit: Codable, Equatable {
        var payload: SyncedTaskWorkspacePayload
        var updatedAt: Date
    }

    private struct LegacyTVTaskRecord: Codable {
        var id: UUID
        let title: String
        let due: Date
        var completed: Bool
        var kind: String?
        var target: String?
        var createdAt: Date?
    }

    @Published private(set) var overrides: [String: Bool]
    @Published private(set) var taskWorkspace: SyncedTaskWorkspacePayload
    @Published private(set) var lastTaskAutoDetectionAt: Date?
    private let defaults: UserDefaults
    private let database: (any CloudSyncDatabase)?
    private let syncTasksOnActivation: Bool
    private let now: () -> Date
    private var pending: PendingVisibility?
    private var pendingTasks: PendingTasksEdit?
    private var serviceSynchronization: Task<Void, Never>?
    private var tasksSynchronization: Task<Void, Never>?

    var hasCloudDatabase: Bool { database != nil }
    var hasPendingChanges: Bool { pending != nil || pendingTasks != nil }

    init(
        defaults: UserDefaults = .standard,
        database: (any CloudSyncDatabase)? = nil,
        syncTasksOnActivation: Bool = false,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.database = database
        self.syncTasksOnActivation = syncTasksOnActivation
        self.now = now
        let decoder = JSONDecoder()
        let saved = defaults.data(forKey: Self.visibilityKey)
            .flatMap { try? decoder.decode([String: Bool].self, from: $0) } ?? [:]
        let edits = defaults.data(forKey: Self.pendingKey)
            .flatMap { try? decoder.decode(PendingVisibility.self, from: $0) }
        pending = edits
        overrides = saved.merging(edits?.edits ?? [:]) { _, edited in edited }

        let savedTasks = defaults.data(forKey: Self.tasksKey)
            .flatMap { try? decoder.decode(SyncedTaskWorkspacePayload.self, from: $0) }
            ?? SyncedTaskWorkspacePayload(pendingTasks: [], completedTasks: [], deletedTasks: [])
        let taskEdit = defaults.data(forKey: Self.tasksPendingKey)
            .flatMap { try? decoder.decode(PendingTasksEdit.self, from: $0) }
        pendingTasks = taskEdit
        var initialTasks = taskEdit.map { savedTasks.merged(with: $0.payload, prefersRemoteTasks: false, now: now()) } ?? savedTasks
        if !defaults.bool(forKey: Self.legacyTasksMigratedKey),
           let legacyData = defaults.data(forKey: Self.legacyTasksKey),
           let legacy = try? decoder.decode([LegacyTVTaskRecord].self, from: legacyData),
           !legacy.isEmpty {
            let migrated = Self.migratedLegacyPayload(legacy)
            initialTasks = initialTasks.merged(with: migrated, prefersRemoteTasks: false, now: now())
            defaults.set(true, forKey: Self.legacyTasksMigratedKey)
            if let encoded = try? JSONEncoder().encode(initialTasks) {
                defaults.set(encoded, forKey: Self.tasksKey)
            }
        }
        taskWorkspace = initialTasks
    }

    static func forCurrentInstallation() -> TVCloudSyncStore {
        #if NASTART_TV_ICLOUD
        return TVCloudSyncStore(
            database: CKContainer(identifier: Self.containerIdentifier).privateCloudDatabase,
            syncTasksOnActivation: true
        )
        #else
        return TVCloudSyncStore(syncTasksOnActivation: true)
        #endif
    }

    func isVisible(_ service: TVDiscoveredService) -> Bool {
        service.launchpadVisibilityKey.flatMap { overrides[$0] } ?? service.defaultLaunchpadVisible
    }

    func visibleContainers(in services: [TVDiscoveredService]) -> [TVDiscoveredService] {
        services.filter { $0.kind == "容器" && isVisible($0) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func migrateLegacyVisibility(using discovery: TVServiceDiscovery) {
        guard !defaults.bool(forKey: Self.migrationKey) else { return }
        var migrated = overrides
        var unresolved = false
        for oldKey in overrides.keys.sorted() where Self.isLegacyKey(oldKey) {
            let inventoryAvailable = oldKey.hasPrefix("container:")
                ? discovery.containerInventoryAvailable : discovery.packageInventoryAvailable
            guard inventoryAvailable else {
                unresolved = true
                continue
            }
            guard let value = migrated.removeValue(forKey: oldKey),
                  let service = discovery.services.first(where: { $0.id == oldKey }),
                  let key = service.launchpadVisibilityKey,
                  migrated[key] == nil else { continue }
            migrated[key] = value
        }
        saveVisibility(migrated)
        if !unresolved { defaults.set(true, forKey: Self.migrationKey) }
    }

    func applicationBecameActive() async {
        await synchronizeServices()
        if syncTasksOnActivation || pendingTasks != nil {
            await synchronizeTasks()
        }
    }

    func syncTasksNow() async {
        await synchronizeTasks()
    }

    func toggle(_ service: TVDiscoveredService) async {
        guard let key = service.launchpadVisibilityKey else { return }
        let value = !isVisible(service)
        var changes = pending?.edits ?? [:]
        changes[key] = value
        let edit = PendingVisibility(edits: changes, updatedAt: now())
        pending = edit
        defaults.set(try? JSONEncoder().encode(edit), forKey: Self.pendingKey)
        var updated = overrides
        // The two platforms have different defaults. Send the explicit choice.
        updated[key] = value
        saveVisibility(updated)
        await synchronizeServices()
    }

    func addTask(_ record: TaskAutoSnapshotRecord) async {
        var nextPending = taskWorkspace.pendingTasks.filter { $0.id != record.id }
        nextPending.insert(record, at: 0)
        commitTaskChange(
            SyncedTaskWorkspacePayload(
                pendingTasks: nextPending,
                completedTasks: taskWorkspace.completedTasks,
                deletedTasks: taskWorkspace.deletedTasks
            )
        )
        await synchronizeTasks()
    }

    func setTaskMuted(_ id: UUID, muted: Bool) async {
        var nextPending = taskWorkspace.pendingTasks
        guard let idx = nextPending.firstIndex(where: { $0.id == id }) else { return }
        nextPending[idx].isMuted = muted
        commitTaskChange(
            SyncedTaskWorkspacePayload(
                pendingTasks: nextPending,
                completedTasks: taskWorkspace.completedTasks,
                deletedTasks: taskWorkspace.deletedTasks
            )
        )
        await synchronizeTasks()
    }

    func toggleTaskCompleted(_ id: UUID) async {
        let timestamp = now()
        var nextPending = taskWorkspace.pendingTasks
        var nextCompleted = taskWorkspace.completedTasks
        if let idx = nextPending.firstIndex(where: { $0.id == id }) {
            var item = nextPending.remove(at: idx)
            item.completedAt = timestamp
            nextCompleted.insert(item, at: 0)
        } else if let idx = nextCompleted.firstIndex(where: { $0.id == id }) {
            var item = nextCompleted.remove(at: idx)
            item.completedAt = nil
            nextPending.insert(item, at: 0)
        } else {
            return
        }
        commitTaskChange(
            SyncedTaskWorkspacePayload(
                pendingTasks: nextPending,
                completedTasks: nextCompleted,
                deletedTasks: taskWorkspace.deletedTasks
            )
        )
        await synchronizeTasks()
    }

    func deleteTask(_ id: UUID) async {
        let timestamp = now()
        let nextPending = taskWorkspace.pendingTasks.filter { $0.id != id }
        let nextCompleted = taskWorkspace.completedTasks.filter { $0.id != id }
        var deletions = taskWorkspace.deletedTasks
        deletions.append(SyncedTaskTombstone(id: id, deletedAt: timestamp))
        let deduped = SyncedTaskWorkspacePayload(
            pendingTasks: nextPending,
            completedTasks: nextCompleted,
            deletedTasks: deletions
        ).merged(
            with: SyncedTaskWorkspacePayload(pendingTasks: [], completedTasks: [], deletedTasks: []),
            prefersRemoteTasks: false,
            now: timestamp
        )
        commitTaskChange(deduped)
        await synchronizeTasks()
    }

    func applyAutoDetection(input: TaskAutoInput) async {
        let timestamp = now()
        let deletedIDs = Set(taskWorkspace.deletedTasks.map(\.id))
        let result = TaskAutoDetectionEngine.reconcile(
            input: input,
            existingPending: taskWorkspace.pendingTasks,
            existingCompleted: taskWorkspace.completedTasks,
            deletedIDs: deletedIDs,
            now: timestamp
        )
        lastTaskAutoDetectionAt = timestamp
        guard result.changed else { return }
        commitTaskChange(
            SyncedTaskWorkspacePayload(
                pendingTasks: result.pending,
                completedTasks: result.completed,
                deletedTasks: taskWorkspace.deletedTasks
            )
        )
        await synchronizeTasks()
    }

    private func commitTaskChange(_ payload: SyncedTaskWorkspacePayload) {
        let edit = PendingTasksEdit(payload: payload, updatedAt: now())
        pendingTasks = edit
        defaults.set(try? JSONEncoder().encode(edit), forKey: Self.tasksPendingKey)
        saveTasks(payload)
    }

    private func synchronizeServices() async {
        guard let database else { return }
        if let serviceSynchronization {
            await serviceSynchronization.value
            return
        }
        let task = Task { [weak self] in
            guard let self else { return }
            defer { self.serviceSynchronization = nil }
            await self.syncRecord(in: database)
        }
        serviceSynchronization = task
        await task.value
    }

    private func synchronizeTasks() async {
        guard let database else { return }
        if let tasksSynchronization {
            await tasksSynchronization.value
            return
        }
        let task = Task { [weak self] in
            guard let self else { return }
            defer { self.tasksSynchronization = nil }
            await self.syncTasksRecord(in: database)
        }
        tasksSynchronization = task
        await task.value
    }

    private func syncRecord(in database: any CloudSyncDatabase) async {
        let workspace = CloudSyncRecord.services
        for _ in 0..<3 {
            do {
                // iOS owns record creation so its v1 service payload can seed v2.
                guard let record = try await database.fetch(workspace.recordID) else { return }
                let (remote, remoteDate): (CloudSyncServices, Date) = try workspace.decode(record)
                var visibility = remote.serviceVisibilityOverrides
                if let edit = pending,
                   CloudSyncMergePolicy.decision(remoteUpdatedAt: remoteDate, localChangedAt: edit.updatedAt) == .uploadLocal {
                    visibility.merge(edit.edits) { _, edited in edited }
                    if visibility != remote.serviceVisibilityOverrides {
                        let data = try CloudSyncServices.updatingVisibility(visibility, in: record)
                        try await workspace.write(data, at: edit.updatedAt, replacing: record, database: database)
                        if pending != edit { continue }
                    }
                }
                let legacy = overrides.filter { Self.isLegacyKey($0.key) }
                saveVisibility(visibility.merging(legacy) { current, _ in current })
                pending = nil
                defaults.removeObject(forKey: Self.pendingKey)
                return
            } catch let error as CKError where error.code == .serverRecordChanged {
                continue
            } catch {
                // A later activation or toggle retries using a fresh record.
                return
            }
        }
    }

    private func syncTasksRecord(in database: any CloudSyncDatabase) async {
        let workspace = CloudSyncRecord.tasks
        for _ in 0..<3 {
            do {
                let record = try await database.fetch(workspace.recordID)
                let timestamp = now()
                if let record {
                    let (remote, remoteDate): (SyncedTaskWorkspacePayload, Date) = try workspace.decode(record)
                    if let edit = pendingTasks {
                        let decision = CloudSyncMergePolicy.decision(remoteUpdatedAt: remoteDate, localChangedAt: edit.updatedAt)
                        let merged = edit.payload.merged(
                            with: remote,
                            prefersRemoteTasks: decision == .applyRemote,
                            now: timestamp
                        )
                        if merged != remote {
                            let data = try CloudSyncRecord.encode(merged)
                            try await workspace.write(data, at: max(edit.updatedAt, remoteDate), replacing: record, database: database)
                            if pendingTasks != edit { continue }
                        }
                        saveTasks(merged)
                        pendingTasks = nil
                        defaults.removeObject(forKey: Self.tasksPendingKey)
                    } else {
                        let merged = taskWorkspace.merged(with: remote, prefersRemoteTasks: true, now: timestamp)
                        saveTasks(merged)
                    }
                } else if let edit = pendingTasks {
                    let data = try CloudSyncRecord.encode(edit.payload)
                    try await workspace.write(data, at: edit.updatedAt, replacing: nil, database: database)
                    saveTasks(edit.payload)
                    pendingTasks = nil
                    defaults.removeObject(forKey: Self.tasksPendingKey)
                }
                return
            } catch let error as CKError where error.code == .serverRecordChanged {
                continue
            } catch {
                return
            }
        }
    }

    private static func isLegacyKey(_ key: String) -> Bool {
        key.hasPrefix("container:") || key.hasPrefix("package:")
    }

    private func saveVisibility(_ visibility: [String: Bool]) {
        defaults.set(try? JSONEncoder().encode(visibility), forKey: Self.visibilityKey)
        if visibility != overrides { overrides = visibility }
    }

    private func saveTasks(_ payload: SyncedTaskWorkspacePayload) {
        if let encoded = try? JSONEncoder().encode(payload) {
            defaults.set(encoded, forKey: Self.tasksKey)
        }
        if payload != taskWorkspace { taskWorkspace = payload }
    }

    private static func migratedLegacyPayload(_ legacy: [LegacyTVTaskRecord]) -> SyncedTaskWorkspacePayload {
        var pendingList: [TaskAutoSnapshotRecord] = []
        var completedList: [TaskAutoSnapshotRecord] = []
        for item in legacy {
            let symbol: String
            switch item.kind {
            case "domain": symbol = "globe"
            case "service": symbol = "server.rack"
            case "subscription": symbol = "creditcard"
            default: symbol = "lock.shield"
            }
            let converted = TaskAutoSnapshotRecord(
                id: item.id,
                title: item.title,
                subtitle: item.target ?? "",
                symbol: symbol,
                isUrgent: !item.completed && item.due <= Date().addingTimeInterval(7 * 86_400),
                isMuted: false,
                createdAt: item.createdAt ?? Date(),
                daysBefore: 1,
                targetDate: item.due,
                kindRawValue: item.kind,
                completedAt: item.completed ? (item.createdAt ?? Date()) : nil
            )
            if item.completed {
                completedList.append(converted)
            } else {
                pendingList.append(converted)
            }
        }
        return SyncedTaskWorkspacePayload(pendingTasks: pendingList, completedTasks: completedList, deletedTasks: [])
    }
}
