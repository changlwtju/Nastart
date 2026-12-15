import CryptoKit
import Foundation

public enum TaskAuthorizationState: String, Equatable, Sendable {
    case unknown
    case notDetermined
    case denied
    case authorized
    case provisional
    case ephemeral

    public var canDeliverNotifications: Bool {
        switch self {
        case .authorized, .provisional, .ephemeral:
            return true
        case .unknown, .notDetermined, .denied:
            return false
        }
    }
}

public enum TaskReminderLifecycleStatus: Equatable, Sendable {
    case completed
    case muted
    case authorizationDenied
    case scheduled(Date)
    case leadWindowActive(Date)
    case expired(Date)
    case unscheduled
}

public struct TaskNotificationCandidate: Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let subtitle: String
    public let reminderDate: Date?
    public let targetDate: Date?
    public let isMuted: Bool
    public let isCompleted: Bool

    public init(
        id: UUID,
        title: String,
        subtitle: String,
        reminderDate: Date?,
        targetDate: Date?,
        isMuted: Bool,
        isCompleted: Bool
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.reminderDate = reminderDate
        self.targetDate = targetDate
        self.isMuted = isMuted
        self.isCompleted = isCompleted
    }
}

public struct TaskNotificationReconcilePlan: Equatable, Sendable {
    public struct ScheduledEntry: Equatable, Sendable {
        public let identifier: String
        public let taskID: UUID
        public let title: String
        public let body: String
        public let fireDate: Date
        public let cycleKey: String
        public let isImmediateLeadWindow: Bool
    }

    public let toSchedule: [ScheduledEntry]
    public let toCancelIdentifiers: [String]
}

public enum TaskReminderPolicy {
    public static let identifierPrefix = "nastart.reminder."

    public static func notificationIdentifier(for id: UUID) -> String {
        identifierPrefix + id.uuidString.lowercased()
    }

    public static func status(
        for candidate: TaskNotificationCandidate,
        authorization: TaskAuthorizationState,
        now: Date = Date()
    ) -> TaskReminderLifecycleStatus {
        if candidate.isCompleted { return .completed }
        if candidate.isMuted { return .muted }
        if let target = candidate.targetDate, target <= now {
            return .expired(target)
        }
        guard let reminderDate = candidate.reminderDate else {
            return .unscheduled
        }
        if authorization == .denied {
            return .authorizationDenied
        }
        if reminderDate <= now {
            return .leadWindowActive(reminderDate)
        }
        return .scheduled(reminderDate)
    }

    public static func cycleKey(for candidate: TaskNotificationCandidate) -> String {
        let reminderSec = Int64((candidate.reminderDate?.timeIntervalSince1970 ?? 0).rounded())
        let targetSec = Int64((candidate.targetDate?.timeIntervalSince1970 ?? 0).rounded())
        return "\(candidate.id.uuidString.lowercased()):\(reminderSec):\(targetSec)"
    }

    public static func reconcile(
        candidates: [TaskNotificationCandidate],
        existingPendingIdentifiers: Set<String>,
        authorization: TaskAuthorizationState,
        notifiedCycles: Set<String> = [],
        now: Date = Date()
    ) -> TaskNotificationReconcilePlan {
        var toSchedule: [TaskNotificationReconcilePlan.ScheduledEntry] = []
        var cancelSet = Set(existingPendingIdentifiers.filter { $0.hasPrefix(identifierPrefix) })
        var seenTaskIDs = Set<UUID>()

        for candidate in candidates {
            guard seenTaskIDs.insert(candidate.id).inserted else { continue }
            let identifier = notificationIdentifier(for: candidate.id)

            if candidate.isCompleted || candidate.isMuted {
                cancelSet.insert(identifier)
                continue
            }

            if let target = candidate.targetDate, target <= now {
                cancelSet.insert(identifier)
                continue
            }

            guard authorization.canDeliverNotifications, let reminderDate = candidate.reminderDate else {
                continue
            }

            let cycle = cycleKey(for: candidate)
            if reminderDate > now {
                cancelSet.remove(identifier)
                toSchedule.append(
                    .init(
                        identifier: identifier,
                        taskID: candidate.id,
                        title: candidate.title,
                        body: candidate.subtitle,
                        fireDate: reminderDate,
                        cycleKey: cycle,
                        isImmediateLeadWindow: false
                    )
                )
            } else if !notifiedCycles.contains(cycle) {
                cancelSet.remove(identifier)
                toSchedule.append(
                    .init(
                        identifier: identifier,
                        taskID: candidate.id,
                        title: candidate.title,
                        body: candidate.subtitle,
                        fireDate: now.addingTimeInterval(5),
                        cycleKey: cycle,
                        isImmediateLeadWindow: true
                    )
                )
            } else {
                cancelSet.insert(identifier)
            }
        }

        return TaskNotificationReconcilePlan(
            toSchedule: toSchedule,
            toCancelIdentifiers: cancelSet.sorted()
        )
    }
}

public enum TaskAutoKind: String, Codable, Equatable, Sendable {
    case certificate
    case domain
    case service
    case subscription
}

public struct TaskAutoInput: Equatable, Sendable {
    public struct ServiceHealthIssue: Equatable, Sendable {
        public let key: String
        public let name: String
        public let isOffline: Bool
        public let sharesDomainOutage: Bool

        public init(
            key: String,
            name: String,
            isOffline: Bool,
            sharesDomainOutage: Bool = true
        ) {
            self.key = key
            self.name = name
            self.isOffline = isOffline
            self.sharesDomainOutage = sharesDomainOutage
        }
    }

    public let certificateHost: String?
    public let certificateValidUntil: Date?
    public let certificateUntrusted: Bool
    public let domainHost: String?
    public let domainReachable: Bool?
    public let agentHost: String?
    public let agentConfigured: Bool
    public let agentReachable: Bool?
    public let storageTarget: String?
    public let storageUsedRatio: Double?
    public let serviceIssues: [ServiceHealthIssue]

    public init(
        certificateHost: String? = nil,
        certificateValidUntil: Date? = nil,
        certificateUntrusted: Bool = false,
        domainHost: String? = nil,
        domainReachable: Bool? = nil,
        agentHost: String? = nil,
        agentConfigured: Bool = false,
        agentReachable: Bool? = nil,
        storageTarget: String? = nil,
        storageUsedRatio: Double? = nil,
        serviceIssues: [ServiceHealthIssue] = []
    ) {
        self.certificateHost = certificateHost
        self.certificateValidUntil = certificateValidUntil
        self.certificateUntrusted = certificateUntrusted
        self.domainHost = domainHost
        self.domainReachable = domainReachable
        self.agentHost = agentHost
        self.agentConfigured = agentConfigured
        self.agentReachable = agentReachable
        self.storageTarget = storageTarget
        self.storageUsedRatio = storageUsedRatio
        self.serviceIssues = serviceIssues
    }
}

public struct TaskAutoRuleConfig: Equatable, Sendable {
    public let certificateWarningDays: Int
    public let storageWarningRatio: Double
    public let storageUrgentRatio: Double

    public init(
        certificateWarningDays: Int = 30,
        storageWarningRatio: Double = 0.85,
        storageUrgentRatio: Double = 0.95
    ) {
        self.certificateWarningDays = certificateWarningDays
        self.storageWarningRatio = storageWarningRatio
        self.storageUrgentRatio = storageUrgentRatio
    }
}

public struct TaskAutoSnapshotRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var subtitle: String
    public var symbol: String
    public var isUrgent: Bool
    public var isMuted: Bool
    public var createdAt: Date
    public var daysBefore: Int
    public var targetDate: Date?
    public var nextReminderOverrideAt: Date?
    public var kindRawValue: String?
    public var completedAt: Date?

    public init(
        id: UUID,
        title: String,
        subtitle: String,
        symbol: String,
        isUrgent: Bool,
        isMuted: Bool = false,
        createdAt: Date = Date(),
        daysBefore: Int = 14,
        targetDate: Date? = nil,
        nextReminderOverrideAt: Date? = nil,
        kindRawValue: String? = nil,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.isUrgent = isUrgent
        self.isMuted = isMuted
        self.createdAt = createdAt
        self.daysBefore = daysBefore
        self.targetDate = targetDate
        self.nextReminderOverrideAt = nextReminderOverrideAt
        self.kindRawValue = kindRawValue
        self.completedAt = completedAt
    }
}

public struct TaskAutoDetectionResult: Equatable, Sendable {
    public let pending: [TaskAutoSnapshotRecord]
    public let completed: [TaskAutoSnapshotRecord]
    public let changed: Bool
}

public enum TaskAutoDetectionEngine {
    public static func stableID(forAutoKey key: String) -> UUID {
        let digest = Array(SHA256.hash(data: Data(("nastart.auto.task:" + key.lowercased()).utf8)))
        var bytes = [UInt8](digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    public static func reconcile(
        input: TaskAutoInput,
        existingPending: [TaskAutoSnapshotRecord],
        existingCompleted: [TaskAutoSnapshotRecord],
        deletedIDs: Set<UUID>,
        config: TaskAutoRuleConfig = TaskAutoRuleConfig(),
        now: Date = Date()
    ) -> TaskAutoDetectionResult {
        var desiredByID: [UUID: TaskAutoSnapshotRecord] = [:]
        var monitoredHealthyIDs = Set<UUID>()

        if let host = nonEmpty(input.certificateHost) {
            let certID = stableID(forAutoKey: "cert:" + host.lowercased())
            if input.certificateUntrusted {
                desiredByID[certID] = TaskAutoSnapshotRecord(
                    id: certID,
                    title: "NAS 证书校验异常",
                    subtitle: "\(host) 的 TLS 证书未通过信任校验，请检查证书链",
                    symbol: "lock.trianglebadge.exclamationmark",
                    isUrgent: true,
                    createdAt: now,
                    daysBefore: 1,
                    targetDate: now.addingTimeInterval(24 * 3600),
                    kindRawValue: TaskAutoKind.certificate.rawValue
                )
            } else if let validUntil = input.certificateValidUntil {
                let remainingDays = Int(floor(validUntil.timeIntervalSince(now) / 86_400))
                if remainingDays <= config.certificateWarningDays {
                    let urgent = remainingDays <= 7
                    let message = remainingDays < 0
                        ? "\(host) 证书已过期，请尽快续签并重新加载"
                        : "\(host) 证书剩余约 \(max(remainingDays, 0)) 天到期"
                    desiredByID[certID] = TaskAutoSnapshotRecord(
                        id: certID,
                        title: remainingDays < 0 ? "NAS 证书已过期" : "NAS 证书即将到期",
                        subtitle: message,
                        symbol: "lock.shield",
                        isUrgent: urgent,
                        createdAt: now,
                        daysBefore: validUntil.timeIntervalSince(now) < 48 * 3600 ? 0 : min(14, max(1, remainingDays / 2)),
                        targetDate: validUntil,
                        kindRawValue: TaskAutoKind.certificate.rawValue
                    )
                } else {
                    monitoredHealthyIDs.insert(certID)
                }
            }
        }

        if let host = nonEmpty(input.domainHost), let reachable = input.domainReachable {
            let domainID = stableID(forAutoKey: "domain:" + host.lowercased())
            if !reachable {
                desiredByID[domainID] = TaskAutoSnapshotRecord(
                    id: domainID,
                    title: "NAS 域名访问异常",
                    subtitle: "当前无法访问域名 \(host)，请检查 DDNS 或端口转发",
                    symbol: "globe.badge.chevron.backward",
                    isUrgent: true,
                    createdAt: now,
                    daysBefore: 1,
                    targetDate: now.addingTimeInterval(24 * 3600),
                    kindRawValue: TaskAutoKind.domain.rawValue
                )
            } else {
                monitoredHealthyIDs.insert(domainID)
            }
        }

        if input.agentConfigured, let host = nonEmpty(input.agentHost), let reachable = input.agentReachable {
            let agentID = stableID(forAutoKey: "agent:" + host.lowercased())
            if !reachable {
                desiredByID[agentID] = TaskAutoSnapshotRecord(
                    id: agentID,
                    title: "NAS Agent 连接中断",
                    subtitle: "未连接到 \(host) 的 Agent 服务，请检查容器或进程状态",
                    symbol: "antenna.radiowaves.left.and.right.slash",
                    isUrgent: false,
                    createdAt: now,
                    daysBefore: 1,
                    targetDate: now.addingTimeInterval(24 * 3600),
                    kindRawValue: TaskAutoKind.service.rawValue
                )
            } else {
                monitoredHealthyIDs.insert(agentID)
            }
        }

        if let target = nonEmpty(input.storageTarget), let ratio = input.storageUsedRatio {
            let storageID = stableID(forAutoKey: "storage:" + target.lowercased())
            if ratio >= config.storageWarningRatio {
                let percent = Int((min(max(ratio, 0), 1) * 100).rounded())
                let urgent = ratio >= config.storageUrgentRatio
                desiredByID[storageID] = TaskAutoSnapshotRecord(
                    id: storageID,
                    title: urgent ? "NAS 存储空间严重不足" : "NAS 存储空间接近上限",
                    subtitle: "\(target) 已使用 \(percent)%，建议及时清理或扩容",
                    symbol: "internaldrive",
                    isUrgent: urgent,
                    createdAt: now,
                    daysBefore: 1,
                    targetDate: now.addingTimeInterval(24 * 3600),
                    kindRawValue: TaskAutoKind.service.rawValue
                )
            } else {
                monitoredHealthyIDs.insert(storageID)
            }
        }

        let domainAlertID: UUID? = nonEmpty(input.domainHost).map { stableID(forAutoKey: "domain:" + $0.lowercased()) }
        let coalesceRemoteServiceOutages = (input.domainReachable == false) && (domainAlertID != nil)
        var coalescedServiceIDs = Set<UUID>()

        for issue in input.serviceIssues {
            let serviceID = stableID(forAutoKey: "service:" + issue.key.lowercased())
            if issue.isOffline {
                if (coalesceRemoteServiceOutages && issue.sharesDomainOutage)
                    || (input.certificateUntrusted && issue.sharesDomainOutage) {
                    coalescedServiceIDs.insert(serviceID)
                    continue
                }
                desiredByID[serviceID] = TaskAutoSnapshotRecord(
                    id: serviceID,
                    title: "服务不可达：\(issue.name)",
                    subtitle: "最近健康检测未响应，请检查容器运行或网络映射",
                    symbol: "server.rack",
                    isUrgent: false,
                    createdAt: now,
                    daysBefore: 1,
                    targetDate: now.addingTimeInterval(24 * 3600),
                    kindRawValue: TaskAutoKind.service.rawValue
                )
            } else {
                monitoredHealthyIDs.insert(serviceID)
            }
        }

        var nextPending = existingPending
        var nextCompleted = existingCompleted
        var changed = false

        // Resolve previously auto-detected pending tasks whose observed state recovered,
        // and collapse pending per-service alerts subsumed by a shared remote domain/TLS outage.
        var keptPending: [TaskAutoSnapshotRecord] = []
        for task in nextPending {
            if monitoredHealthyIDs.contains(task.id) {
                var resolved = task
                resolved.completedAt = now
                nextCompleted.insert(resolved, at: 0)
                changed = true
            } else if coalescedServiceIDs.contains(task.id) {
                changed = true
            } else {
                keptPending.append(task)
            }
        }
        nextPending = keptPending

        // Upsert triggered alerts unless tombstoned or recently completed for the same target cycle.
        for (id, desired) in desiredByID.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
            guard !deletedIDs.contains(id) else { continue }
            if let existingIndex = nextPending.firstIndex(where: { $0.id == id }) {
                var updated = nextPending[existingIndex]
                if updated.title != desired.title || updated.subtitle != desired.subtitle || updated.isUrgent != desired.isUrgent {
                    let isRollingTarget = (desired.kindRawValue != TaskAutoKind.certificate.rawValue) || input.certificateUntrusted
                    let targetCycleChanged: Bool = {
                        guard !isRollingTarget,
                              let oldTarget = updated.targetDate,
                              let newTarget = desired.targetDate else {
                            return false
                        }
                        return abs(oldTarget.timeIntervalSince(newTarget)) >= 3600
                    }()
                    updated.title = desired.title
                    updated.subtitle = desired.subtitle
                    updated.isUrgent = desired.isUrgent
                    if !isRollingTarget || updated.targetDate == nil || targetCycleChanged {
                        updated.targetDate = desired.targetDate
                    }
                    if targetCycleChanged {
                        updated.nextReminderOverrideAt = nil
                    }
                    nextPending[existingIndex] = updated
                    changed = true
                }
                continue
            }
            if let completed = nextCompleted.first(where: { $0.id == id }),
               let completedAt = completed.completedAt {
                // Suppress re-raising completed health tasks within 24 hours unless a newer cert expiry arrived.
                let sameTargetDate = completed.targetDate == desired.targetDate
                let withinCooldown = now.timeIntervalSince(completedAt) < 24 * 3600
                if sameTargetDate || withinCooldown {
                    continue
                }
            }
            nextPending.insert(desired, at: 0)
            changed = true
        }

        return TaskAutoDetectionResult(pending: nextPending, completed: nextCompleted, changed: changed)
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

public struct SyncedTaskTombstone: Codable, Equatable, Sendable {
    public let id: UUID
    public let deletedAt: Date

    public init(id: UUID, deletedAt: Date) {
        self.id = id
        self.deletedAt = deletedAt
    }
}

public struct SyncedTaskWorkspacePayload: Codable, Equatable, Sendable {
    public let pendingTasks: [TaskAutoSnapshotRecord]
    public let completedTasks: [TaskAutoSnapshotRecord]
    public let deletedTasks: [SyncedTaskTombstone]

    public init(
        pendingTasks: [TaskAutoSnapshotRecord],
        completedTasks: [TaskAutoSnapshotRecord],
        deletedTasks: [SyncedTaskTombstone] = []
    ) {
        self.pendingTasks = pendingTasks
        self.completedTasks = completedTasks
        self.deletedTasks = deletedTasks
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        pendingTasks = try values.decode([TaskAutoSnapshotRecord].self, forKey: .pendingTasks)
        completedTasks = try values.decode([TaskAutoSnapshotRecord].self, forKey: .completedTasks)
        deletedTasks = try values.decodeIfPresent([SyncedTaskTombstone].self, forKey: .deletedTasks) ?? []
    }

    public func merged(
        with other: Self,
        prefersRemoteTasks: Bool,
        retentionDays: Int = 30,
        now: Date = Date()
    ) -> Self {
        let cutoff = now.addingTimeInterval(-TimeInterval(retentionDays * 24 * 3600))
        let mergedDeletions = Dictionary(
            (deletedTasks + other.deletedTasks).map { ($0.id, $0) },
            uniquingKeysWith: { first, second in first.deletedAt <= second.deletedAt ? first : second }
        ).values
            .filter { $0.deletedAt >= cutoff }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        let deletedIDs = Set(mergedDeletions.map(\.id))

        let preferredPending = (prefersRemoteTasks ? other.pendingTasks : pendingTasks).filter { !deletedIDs.contains($0.id) }
        let secondaryPending = (prefersRemoteTasks ? pendingTasks : other.pendingTasks).filter { !deletedIDs.contains($0.id) }
        let preferredCompleted = (prefersRemoteTasks ? other.completedTasks : completedTasks).filter { !deletedIDs.contains($0.id) }
        let secondaryCompleted = (prefersRemoteTasks ? completedTasks : other.completedTasks).filter { !deletedIDs.contains($0.id) }

        let completedByID = Dictionary((preferredCompleted + secondaryCompleted).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let pendingByID = Dictionary((preferredPending + secondaryPending).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            .filter { completedByID[$0.key] == nil }

        let sortedPending = pendingByID.values.sorted { $0.createdAt > $1.createdAt }
        let sortedCompleted = completedByID.values.sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }

        return Self(
            pendingTasks: Array(sortedPending),
            completedTasks: Array(sortedCompleted.prefix(500)),
            deletedTasks: mergedDeletions
        )
    }
}
