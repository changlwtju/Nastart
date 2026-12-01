import Foundation
import NetworkMedia
import UserNotifications

struct PersistedTaskState {
    let pending: [TaskItem]
    let history: [TaskItem]
    let deletedTasks: [DeletedTask]
    let notifiedCycles: Set<String>
}

protocol TaskNotificationCenterClient: Sendable {
    func authorizationStatus() async -> TaskAuthorizationState
    func requestAuthorization() async -> TaskAuthorizationState
    func pendingIdentifiers() async -> Set<String>
    func schedule(identifier: String, title: String, body: String, fireDate: Date) async
    func removePending(identifiers: [String])
    func removeDelivered(identifiers: [String])
}

private struct SystemTaskNotificationCenterClient: TaskNotificationCenterClient {
    func authorizationStatus() async -> TaskAuthorizationState {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return Self.mapStatus(settings.authorizationStatus)
    }

    func requestAuthorization() async -> TaskAuthorizationState {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        let current = Self.mapStatus(settings.authorizationStatus)
        if settings.authorizationStatus == .notDetermined {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true
            return granted ? .authorized : .denied
        }
        return current
    }

    func pendingIdentifiers() async -> Set<String> {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return Set(requests.map(\.identifier))
    }

    func schedule(identifier: String, title: String, body: String, fireDate: Date) async {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["taskIdentifier": identifier]

        let delay = fireDate.timeIntervalSinceNow
        let trigger: UNNotificationTrigger
        if delay <= 120 {
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, delay), repeats: false)
        } else {
            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: fireDate
            )
            trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        }
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }

    func removePending(identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func removeDelivered(identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    private static func mapStatus(_ status: UNAuthorizationStatus) -> TaskAuthorizationState {
        switch status {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .authorized: return .authorized
        case .provisional: return .provisional
        case .ephemeral: return .ephemeral
        @unknown default: return .unknown
        }
    }
}

@MainActor
enum ReminderNotificationScheduler {
    private static var schedulingTasks: [String: (token: UUID, task: Task<Void, Never>)] = [:]
    private static var reconcileTask: Task<TaskAuthorizationState, Never>?
    private static var reconcileGeneration: UInt64 = 0
    private static var taskGenerations: [String: UInt64] = [:]
    private static var authorizationTask: (token: UUID, promptsUser: Bool, task: Task<TaskAuthorizationState, Never>)?
    private static var customClient: (any TaskNotificationCenterClient)?

    static var hasActiveReconcileTask: Bool {
        reconcileTask != nil
    }

    private static var activeClient: (any TaskNotificationCenterClient)? {
        if let customClient { return customClient }
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return nil
        }
        return SystemTaskNotificationCenterClient()
    }

    static func setTestingClient(_ client: (any TaskNotificationCenterClient)?) {
        for entry in schedulingTasks.values {
            entry.task.cancel()
        }
        schedulingTasks.removeAll()
        reconcileTask?.cancel()
        reconcileTask = nil
        authorizationTask?.task.cancel()
        authorizationTask = nil
        taskGenerations.removeAll()
        reconcileGeneration &+= 1
        customClient = client
    }

    private static func identifier(for task: TaskItem) -> String {
        TaskReminderPolicy.notificationIdentifier(for: task.id)
    }

    private static func nextTaskGeneration(for identifier: String) -> UInt64 {
        let next = (taskGenerations[identifier] ?? 0) &+ 1
        taskGenerations[identifier] = next
        return next
    }

    private static func makeOrReuseAuthorizationTask(
        using client: any TaskNotificationCenterClient,
        requestsAuthorization: Bool
    ) -> (token: UUID, promptsUser: Bool, task: Task<TaskAuthorizationState, Never>) {
        if let current = authorizationTask, !requestsAuthorization || current.promptsUser {
            return current
        }
        let previousTask = authorizationTask?.task
        let token = UUID()
        let task = Task<TaskAuthorizationState, Never> {
            defer {
                if authorizationTask?.token == token {
                    authorizationTask = nil
                }
            }
            if let previousTask {
                let preliminary = await previousTask.value
                if preliminary != .notDetermined || Task.isCancelled {
                    return preliminary
                }
            }
            var status = await client.authorizationStatus()
            guard !Task.isCancelled else { return status }
            if status == .notDetermined, requestsAuthorization {
                status = await client.requestAuthorization()
            }
            return status
        }
        let entry = (token: token, promptsUser: requestsAuthorization, task: task)
        authorizationTask = entry
        return entry
    }

    private static func resolvedAuthorizationStatus(
        using client: any TaskNotificationCenterClient,
        requestsAuthorization: Bool
    ) async -> TaskAuthorizationState {
        await makeOrReuseAuthorizationTask(
            using: client,
            requestsAuthorization: requestsAuthorization
        ).task.value
    }

    static func currentAuthorizationStatus() async -> TaskAuthorizationState {
        guard let client = activeClient else { return .unknown }
        return await resolvedAuthorizationStatus(using: client, requestsAuthorization: false)
    }

    static func requestAuthorization() async -> TaskAuthorizationState {
        guard let client = activeClient else { return .unknown }
        return await resolvedAuthorizationStatus(using: client, requestsAuthorization: true)
    }

    static func schedule(_ task: TaskItem, requestsAuthorization: Bool) {
        guard let client = activeClient else { return }
        let id = identifier(for: task)
        cancel(task)
        guard task.completedAt == nil, !task.isMuted, let reminderDate = task.nextReminderAt else {
            return
        }
        let now = Date()
        if let targetDate = task.targetDate, targetDate <= now {
            return
        }
        let fireDate = reminderDate > now ? reminderDate : now.addingTimeInterval(5)
        let generation = nextTaskGeneration(for: id)
        let token = UUID()
        let authEntry = makeOrReuseAuthorizationTask(
            using: client,
            requestsAuthorization: requestsAuthorization
        )

        let worker = Task<Void, Never> {
            defer {
                if schedulingTasks[id]?.token == token {
                    schedulingTasks.removeValue(forKey: id)
                }
            }
            let status = await authEntry.task.value
            guard status.canDeliverNotifications,
                  !Task.isCancelled,
                  (taskGenerations[id] ?? 0) == generation else {
                return
            }
            await client.schedule(
                identifier: id,
                title: task.localizedDisplayTitle,
                body: task.localizedDisplaySubtitle,
                fireDate: fireDate
            )
            if Task.isCancelled || (taskGenerations[id] ?? 0) != generation {
                client.removePending(identifiers: [id])
                client.removeDelivered(identifiers: [id])
            }
        }
        schedulingTasks[id] = (token: token, task: worker)
    }

    @discardableResult
    static func reconcile(
        pending: [TaskItem],
        completed: [TaskItem],
        notifiedCycles: inout Set<String>,
        requestsAuthorization: Bool,
        now: Date = Date()
    ) async -> TaskAuthorizationState {
        guard let client = activeClient else { return .unknown }
        reconcileGeneration &+= 1
        let generation = reconcileGeneration
        let previousReconcile = reconcileTask
        previousReconcile?.cancel()
        let activeScheduleTasks = Array(schedulingTasks.values.map(\.task))

        var workingCycles = notifiedCycles
        var capturedGenerations: [String: UInt64] = [:]
        for item in pending + completed {
            let id = identifier(for: item)
            if capturedGenerations[id] == nil {
                capturedGenerations[id] = taskGenerations[id] ?? 0
            }
        }

        let worker = Task<TaskAuthorizationState, Never> {
            defer {
                if reconcileGeneration == generation {
                    reconcileTask = nil
                }
            }
            _ = await previousReconcile?.value
            for scheduleTask in activeScheduleTasks {
                await scheduleTask.value
            }
            let status = await resolvedAuthorizationStatus(
                using: client,
                requestsAuthorization: requestsAuthorization
            )
            guard !Task.isCancelled, generation == reconcileGeneration else {
                return status
            }
            let existingPending = await client.pendingIdentifiers()
            guard !Task.isCancelled, generation == reconcileGeneration else {
                return status
            }

            let validCandidates: [TaskNotificationCandidate] = (pending + completed).compactMap { item in
                let id = identifier(for: item)
                guard (taskGenerations[id] ?? 0) == (capturedGenerations[id] ?? 0) else {
                    return nil
                }
                return item.notificationCandidate
            }
            let filteredExistingPending = Set(existingPending.filter { id in
                if let captured = capturedGenerations[id] {
                    return (taskGenerations[id] ?? 0) == captured
                }
                return (taskGenerations[id] ?? 0) == 0
            })

            let plan = TaskReminderPolicy.reconcile(
                candidates: validCandidates,
                existingPendingIdentifiers: filteredExistingPending,
                authorization: status,
                notifiedCycles: workingCycles,
                now: now
            )

            let safeCancelIdentifiers = plan.toCancelIdentifiers.filter { id in
                let current = taskGenerations[id] ?? 0
                let captured = capturedGenerations[id] ?? 0
                return current == captured
            }
            if !safeCancelIdentifiers.isEmpty {
                client.removePending(identifiers: safeCancelIdentifiers)
                client.removeDelivered(identifiers: safeCancelIdentifiers)
            }
            for entry in plan.toSchedule {
                guard !Task.isCancelled, generation == reconcileGeneration else { break }
                let expectedGeneration = capturedGenerations[entry.identifier] ?? 0
                guard (taskGenerations[entry.identifier] ?? 0) == expectedGeneration else {
                    continue
                }
                await client.schedule(
                    identifier: entry.identifier,
                    title: entry.title,
                    body: entry.body,
                    fireDate: entry.fireDate
                )
                if Task.isCancelled
                    || generation != reconcileGeneration
                    || (taskGenerations[entry.identifier] ?? 0) != expectedGeneration {
                    client.removePending(identifiers: [entry.identifier])
                    client.removeDelivered(identifiers: [entry.identifier])
                    continue
                }
                if entry.isImmediateLeadWindow {
                    workingCycles.insert(entry.cycleKey)
                }
            }
            if !Task.isCancelled, generation == reconcileGeneration {
                let activeCycles = Set(pending.map { TaskReminderPolicy.cycleKey(for: $0.notificationCandidate) })
                workingCycles = workingCycles.intersection(activeCycles)
            }
            return status
        }
        reconcileTask = worker
        let finalStatus = await worker.value
        if !Task.isCancelled, generation == reconcileGeneration {
            notifiedCycles = workingCycles
        }
        return finalStatus
    }

    static func cancel(_ task: TaskItem) {
        let id = identifier(for: task)
        _ = nextTaskGeneration(for: id)
        schedulingTasks.removeValue(forKey: id)?.task.cancel()
        guard let client = activeClient else { return }
        client.removePending(identifiers: [id])
        client.removeDelivered(identifiers: [id])
    }
}

final class LocalTaskStore {
    static let maxHistoryCount = 500
    private static let maxNotifiedCycles = 500

    private struct StoredTaskLists: Codable {
        let pending: [TaskItem]
        let history: [TaskItem]
        let notifiedCycles: [String]?
    }

    private let storageKey = "tasks.localState.v1"
    private let deletedTasksKey = "tasks.deleted.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() -> PersistedTaskState? {
        let decoder = JSONDecoder()
        let lists = defaults.data(forKey: storageKey)
            .flatMap { try? decoder.decode(StoredTaskLists.self, from: $0) }
        let deletedTasks = defaults.data(forKey: deletedTasksKey)
            .flatMap { try? decoder.decode([DeletedTask].self, from: $0) } ?? []
        guard lists != nil || !deletedTasks.isEmpty else { return nil }
        return Self.normalizedState(
            pending: lists?.pending ?? [],
            history: lists?.history ?? [],
            deletedTasks: deletedTasks,
            notifiedCycles: Set(lists?.notifiedCycles ?? [])
        )
    }

    func save(
        pending: [TaskItem],
        history: [TaskItem],
        deletedTasks: [DeletedTask],
        notifiedCycles: Set<String> = []
    ) -> PersistedTaskState {
        let state = Self.normalizedState(
            pending: pending,
            history: history,
            deletedTasks: deletedTasks,
            notifiedCycles: notifiedCycles
        )
        let encoder = JSONEncoder()
        let savedCycles = state.notifiedCycles.isEmpty ? nil : Array(state.notifiedCycles.sorted().prefix(Self.maxNotifiedCycles))
        if let lists = try? encoder.encode(
            StoredTaskLists(pending: state.pending, history: state.history, notifiedCycles: savedCycles)
        ),
           let deletions = try? encoder.encode(state.deletedTasks) {
            defaults.set(deletions, forKey: deletedTasksKey)
            defaults.set(lists, forKey: storageKey)
        }
        return state
    }

    static func normalizedState(
        pending: [TaskItem],
        history: [TaskItem],
        deletedTasks: [DeletedTask] = [],
        notifiedCycles: Set<String> = []
    ) -> PersistedTaskState {
        let retainedDeletions = CloudSyncStore.retainedTaskDeletions(deletedTasks)
        let deletedIDs = Set(retainedDeletions.map(\.id))
        let normalizedPending = uniqueTasks(pending).filter { $0.completedAt == nil && !deletedIDs.contains($0.id) }
        let normalizedHistory = Array(
            uniqueTasks(history)
                .filter { $0.completedAt != nil && !deletedIDs.contains($0.id) }
                .prefix(maxHistoryCount)
        )
        return PersistedTaskState(
            pending: normalizedPending,
            history: normalizedHistory,
            deletedTasks: retainedDeletions,
            notifiedCycles: notifiedCycles
        )
    }

    private static func uniqueTasks(_ tasks: [TaskItem]) -> [TaskItem] {
        var seen = Set<UUID>()
        return tasks.filter { seen.insert($0.id).inserted }
    }
}

extension TaskItem {
    var localizedDisplayTitle: String {
        NSLocalizedString(title, comment: "")
    }

    var localizedDisplaySubtitle: String {
        NSLocalizedString(subtitle, comment: "")
    }

    var notificationCandidate: TaskNotificationCandidate {
        TaskNotificationCandidate(
            id: id,
            title: localizedDisplayTitle,
            subtitle: localizedDisplaySubtitle,
            reminderDate: nextReminderAt,
            targetDate: targetDate,
            isMuted: isMuted,
            isCompleted: completedAt != nil
        )
    }

    var autoSnapshotRecord: TaskAutoSnapshotRecord {
        TaskAutoSnapshotRecord(
            id: id,
            title: title,
            subtitle: subtitle,
            symbol: symbol,
            isUrgent: isUrgent,
            isMuted: isMuted,
            createdAt: createdAt,
            daysBefore: daysBefore,
            targetDate: targetDate,
            nextReminderOverrideAt: nextReminderOverrideAt,
            kindRawValue: kindRawValue,
            completedAt: completedAt
        )
    }

    init(autoSnapshot: TaskAutoSnapshotRecord) {
        self.init(
            id: autoSnapshot.id,
            title: autoSnapshot.title,
            subtitle: autoSnapshot.subtitle,
            symbol: autoSnapshot.symbol,
            isUrgent: autoSnapshot.isUrgent,
            isMuted: autoSnapshot.isMuted,
            createdAt: autoSnapshot.createdAt,
            daysBefore: autoSnapshot.daysBefore,
            targetDate: autoSnapshot.targetDate,
            nextReminderOverrideAt: autoSnapshot.nextReminderOverrideAt,
            kindRawValue: autoSnapshot.kindRawValue,
            completedAt: autoSnapshot.completedAt
        )
    }
}
