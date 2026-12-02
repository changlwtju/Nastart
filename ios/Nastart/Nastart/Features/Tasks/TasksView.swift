import SwiftUI
import UIKit
import NetworkMedia

enum TaskSegment: String, CaseIterable, Identifiable {
    case watching
    case pending
    case history

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .pending: return "tasks.segment.pending"
        case .watching: return "tasks.segment.watching"
        case .history: return "tasks.segment.history"
        }
    }
}

struct TasksView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @State private var segment: TaskSegment = .watching
    @State private var isRunningAutoCheck = false
    #if DEBUG
    @State private var debugNotificationScheduledAt: Date?
    #endif

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("tasks.segment.title", selection: $segment) {
                        ForEach(TaskSegment.allCases) { segment in
                            Text(segment.titleKey).tag(segment)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))

                notificationPermissionSection

                Section {
                    switch segment {
                    case .pending:
                        if dataStore.tasks.isEmpty {
                            TaskEmptyView(
                                symbol: "checkmark.circle",
                                titleKey: "tasks.empty.pending",
                                descriptionKey: "tasks.empty.pending.description"
                            )
                        } else {
                            let pending = sortedPendingTasks
                            ForEach(pending) { task in
                                NavigationLink {
                                    TaskDetailView(task: task, isHistory: false)
                                } label: {
                                    TaskRow(task: task, authorization: dataStore.notificationAuthorization, isHistory: false)
                                }
                            }
                            .onDelete { offsets in
                                offsets.map { pending[$0] }.forEach { dataStore.deleteTask($0) }
                            }
                        }
                    case .watching:
                        NavigationLink {
                            ReminderCreateView(defaultKind: .certificate)
                        } label: {
                            ReminderWatchRow(
                                kind: .certificate,
                                statusKey: certificateStatusKey,
                                detail: certificateWatchDetail
                            )
                        }
                        NavigationLink {
                            ReminderCreateView(defaultKind: .domain)
                        } label: {
                            ReminderWatchRow(
                                kind: .domain,
                                statusKey: domainStatusKey,
                                detail: domainWatchDetail
                            )
                        }
                        if connectionStore.usesAgent {
                            NavigationLink {
                                ReminderCreateView(defaultKind: .service)
                            } label: {
                                ReminderWatchRow(
                                    kind: .service,
                                    titleKey: "tasks.watch.title.agent",
                                    symbolName: "antenna.radiowaves.left.and.right",
                                    statusKey: agentStatusKey,
                                    detail: agentWatchDetail
                                )
                            }
                        } else {
                            NavigationLink {
                                AgentSetupGuideView()
                            } label: {
                                ReminderWatchRow(
                                    kind: .service,
                                    titleKey: "tasks.watch.title.agent",
                                    symbolName: "link.badge.plus",
                                    statusKey: agentStatusKey,
                                    detail: agentWatchDetail
                                )
                            }
                        }
                        if let ratio = dataStore.device.storageUsed {
                            NavigationLink {
                                ReminderCreateView(defaultKind: .subscription)
                            } label: {
                                ReminderWatchRow(
                                    kind: .service,
                                    titleKey: "tasks.watch.title.storage",
                                    symbolName: "internaldrive",
                                    statusKey: ratio >= 0.85 ? "tasks.watch.status.expiring" : "tasks.watch.status.healthy",
                                    detail: "\(dataStore.device.name) 存储空间占用 \(Int((ratio * 100).rounded()))%"
                                )
                            }
                        }
                    case .history:
                        if dataStore.completedTasks.isEmpty {
                            TaskEmptyView(
                                symbol: "archivebox",
                                titleKey: "tasks.empty.history",
                                descriptionKey: "tasks.empty.history.description"
                            )
                        } else {
                            let history = sortedHistoryTasks
                            ForEach(history) { task in
                                NavigationLink {
                                    TaskDetailView(task: task, isHistory: true)
                                } label: {
                                    TaskRow(task: task, authorization: dataStore.notificationAuthorization, isHistory: true)
                                }
                            }
                            .onDelete { offsets in
                                offsets.map { history[$0] }.forEach { dataStore.deleteTask($0) }
                            }
                        }
                    }
                } footer: {
                    if segment == .watching {
                        Text("自动监测证书到期、域名可达性、Agent 与存储阈值，同时支持手动创建与跨端同步。")
                    }
                }.nastartListSection()

                if segment == .watching {
                    Section {
                        Button {
                            guard !isRunningAutoCheck else { return }
                            isRunningAutoCheck = true
                            Task {
                                defer { isRunningAutoCheck = false }
                                await dataStore.runLiveAutoDetection(using: connectionStore)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                NastartIconBadge(symbol: "arrow.clockwise")
                                Text("立即运行自动检测")
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(AppTheme.primaryInk)
                                Spacer()
                                if isRunningAutoCheck {
                                    ProgressView()
                                } else if let lastCheck = dataStore.lastAutoDetectionAt {
                                    Text(lastCheck, style: .time)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(AppTheme.secondaryInk)
                                }
                            }
                        }
                        .disabled(isRunningAutoCheck)
                        .accessibilityIdentifier("tasks.watch.runAutoCheck")
                        #if DEBUG
                        Button {
                            debugNotificationScheduledAt = dataStore.scheduleQuickDebugNotification(delaySeconds: 15)
                                .nextReminderAt
                        } label: {
                            HStack(spacing: 12) {
                                NastartIconBadge(symbol: "bell.badge")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: "Debug · 测试本地通知")
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(AppTheme.primaryInk)
                                    Text(verbatim: "15 秒后送达")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.secondaryInk)
                                }
                                Spacer()
                                if let scheduledAt = debugNotificationScheduledAt {
                                    Text(scheduledAt, style: .time)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(AppTheme.secondaryInk)
                                }
                            }
                        }
                        .accessibilityIdentifier("tasks.debug.scheduleQuickNotification")
                        #endif
                    }.nastartListSection()
                }
            }
            .listStyle(.insetGrouped)
            .nastartCompactListSpacing()
            .nastartReadableWidth()
            .nastartPageTheme()
            .navigationTitle("tab.tasks")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await dataStore.refreshNotificationAuthorization()
                await dataStore.runLiveAutoDetection(using: connectionStore)
                await dataStore.reconcileReminders(requestsAuthorization: false)
            }
            .task {
                if NastartAppDelegate.consumePendingOpenTasksPendingSegment() {
                    segment = .pending
                }
                await dataStore.refreshNotificationAuthorization()
                await dataStore.reconcileReminders(requestsAuthorization: false)
            }
            .onReceive(NotificationCenter.default.publisher(for: .nastartOpenTasksTab)) { _ in
                _ = NastartAppDelegate.consumePendingOpenTasksPendingSegment()
                segment = .pending
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink {
                        ReminderCreateView(defaultKind: .certificate)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(Text("reminder.create.title"))
                }
            }
        }
    }

    @ViewBuilder
    private var notificationPermissionSection: some View {
        if dataStore.notificationAuthorization == .denied {
            Section {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "bell.slash.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("系统通知权限已关闭")
                                .font(.subheadline.weight(.semibold))
                            Text("前往系统设置开启通知，以免错过证书到期与异常提醒。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.forward.app")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("tasks.notifications.openSettings")
            }.nastartListSection()
        } else if dataStore.notificationAuthorization == .notDetermined && !dataStore.tasks.isEmpty {
            Section {
                Button {
                    Task { await dataStore.requestNotificationAuthorization() }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "bell.badge.fill")
                            .foregroundStyle(AppTheme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("开启系统提醒通知")
                                .font(.subheadline.weight(.semibold))
                            Text("允许 Nastart 在证书到期和监测异常时推送本机提醒。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("开启")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                    }
                }
                .accessibilityIdentifier("tasks.notifications.authorize")
            }.nastartListSection()
        }
    }

    private var certificateStatusKey: LocalizedStringKey {
        guard let days = dataStore.device.certificate?.daysRemaining else { return "tasks.watch.status.unknown" }
        if days < 0 { return "tasks.watch.status.expired" }
        if days <= 30 { return "tasks.watch.status.expiring" }
        return "tasks.watch.status.healthy"
    }

    private var certificateWatchDetail: String {
        guard let days = dataStore.device.certificate?.daysRemaining else {
            return NSLocalizedString("tasks.watch.certificate.detail_unknown", comment: "")
        }
        return String.localizedStringWithFormat(
            NSLocalizedString("tasks.watch.certificate.days", comment: ""),
            max(days, 0)
        )
    }

    private var domainStatusKey: LocalizedStringKey {
        connectionStore.connectionEndpoints?.primaryDomain != nil
            ? "tasks.watch.status.configured"
            : "tasks.watch.status.not_configured"
    }

    private var domainWatchDetail: String {
        connectionStore.connectionEndpoints?.primaryDomain?.host
            ?? NSLocalizedString("tasks.watch.domain.detail_unknown", comment: "")
    }

    private var agentStatusKey: LocalizedStringKey {
        LocalizedStringKey(
            AgentMonitoringPresentation.statusKey(
                isPaired: connectionStore.usesAgent,
                health: pairedAgentHealth
            )
        )
    }

    private var agentWatchDetail: String {
        AgentMonitoringPresentation.watchDetail(
            connection: connectionStore.agentConnection,
            health: pairedAgentHealth
        )
    }

    private var pairedAgentHealth: AgentHealthSnapshot? {
        guard let connection = connectionStore.agentConnection,
              let health = dataStore.agentHealth,
              health.agentID == connection.agentID else {
            return nil
        }
        return health
    }

    private var sortedPendingTasks: [TaskItem] {
        dataStore.tasks.sorted { lhs, rhs in
            if lhs.requiresAttention != rhs.requiresAttention {
                return lhs.requiresAttention && !rhs.requiresAttention
            }
            return (lhs.nextReminderAt ?? .distantFuture) < (rhs.nextReminderAt ?? .distantFuture)
        }
    }

    private var sortedHistoryTasks: [TaskItem] {
        dataStore.completedTasks.sorted { lhs, rhs in
            (lhs.completedAt ?? .distantPast) > (rhs.completedAt ?? .distantPast)
        }
    }

}

private struct ReminderWatchRow: View {
    let kind: ReminderKind
    var titleKey: LocalizedStringKey? = nil
    var symbolName: String? = nil
    let statusKey: LocalizedStringKey
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            NastartIconBadge(symbol: symbolName ?? kind.symbolName)

            VStack(alignment: .leading, spacing: 3) {
                Text(titleKey ?? kind.titleKey)
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppTheme.primaryInk)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Text(statusKey)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .multilineTextAlignment(.trailing)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .padding(.vertical, 3)
    }
}

private struct TaskEmptyView: View {
    let symbol: String
    let titleKey: LocalizedStringKey
    let descriptionKey: LocalizedStringKey

    var body: some View {
        NastartEmptyStateCard(
            symbol: symbol,
            title: titleKey,
            message: descriptionKey
        )
    }
}

enum ReminderKind: String, CaseIterable, Identifiable {
    case certificate
    case domain
    case service
    case subscription

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .certificate: return "reminder.kind.certificate"
        case .domain: return "reminder.kind.domain"
        case .service: return "reminder.kind.service"
        case .subscription: return "reminder.kind.subscription"
        }
    }
}

private struct TaskRow: View {
    let task: TaskItem
    let authorization: TaskAuthorizationState
    var isHistory: Bool = false

    private var lifecycleStatus: TaskReminderLifecycleStatus {
        TaskReminderPolicy.status(for: task.notificationCandidate, authorization: authorization)
    }

    private var iconForeground: Color {
        if isHistory { return AppTheme.secondaryInk }
        switch lifecycleStatus {
        case .expired: return AppTheme.statusDanger
        case .leadWindowActive, .authorizationDenied: return AppTheme.statusWarning
        default: return AppTheme.accent
        }
    }

    private var iconBackground: Color {
        if isHistory { return Color.primary.opacity(0.06) }
        return iconForeground.opacity(0.11)
    }

    var body: some View {
        HStack(spacing: 12) {
            NastartIconBadge(symbol: task.symbol, foreground: iconForeground, background: iconBackground)

            VStack(alignment: .leading, spacing: 3) {
                Text(LocalizedStringKey(task.title))
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppTheme.primaryInk)
                Text(LocalizedStringKey(task.subtitle))
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 8)

            switch lifecycleStatus {
            case .expired:
                Text("tasks.watch.status.expired")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.statusDanger)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AppTheme.statusDanger.opacity(0.11), in: Capsule())
            case .leadWindowActive:
                Text("tasks.watch.status.expiring")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.statusWarning)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AppTheme.statusWarning.opacity(0.11), in: Capsule())
            case .muted:
                Image(systemName: "bell.slash")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
                    .accessibilityLabel(Text("tasks.detail.mute"))
            case .authorizationDenied:
                Image(systemName: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(AppTheme.statusWarning)
            default:
                EmptyView()
            }

        }
        .padding(.vertical, 3)
    }
}

private struct TaskDetailView: View {
    let task: TaskItem
    let isHistory: Bool
    @EnvironmentObject private var dataStore: AppDataStore
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirmation = false

    private var currentTask: TaskItem {
        if isHistory {
            return dataStore.completedTasks.first(where: { $0.id == task.id }) ?? task
        }
        return dataStore.tasks.first(where: { $0.id == task.id }) ?? task
    }

    private var muteBinding: Binding<Bool> {
        Binding(
            get: { currentTask.isMuted },
            set: { dataStore.setTask(currentTask, muted: $0) }
        )
    }

    private var lifecycleLabel: String {
        switch TaskReminderPolicy.status(for: currentTask.notificationCandidate, authorization: dataStore.notificationAuthorization) {
        case .completed: return "已完成"
        case .muted: return "已静默"
        case .authorizationDenied: return "需开启系统通知权限"
        case .expired: return "已过期 · 请尽快处理或延后"
        case .leadWindowActive: return "已进入提醒窗口"
        case .scheduled: return "已排定通知"
        case .unscheduled: return "未排定"
        }
    }

    var body: some View {
        let displayTask = currentTask
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: displayTask.symbol)
                        .font(.system(size: 42, weight: .regular))
                        .foregroundStyle(displayTask.requiresAttention ? .orange : .primary)
                    Text(LocalizedStringKey(displayTask.title))
                        .font(.title2.weight(.bold))
                    Text(LocalizedStringKey(displayTask.subtitle))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }.nastartListSection()

            if !isHistory {
                Section {
                    Toggle("tasks.detail.mute", isOn: muteBinding)
                    Button("延后 1 天再次提醒") {
                        dataStore.snoozeTask(displayTask, days: 1)
                        dismiss()
                    }
                    .accessibilityIdentifier("tasks.detail.snooze")
                    Button("tasks.detail.done") {
                        dataStore.completeTask(displayTask)
                        dismiss()
                    }
                    Button("删除事项", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                    .accessibilityIdentifier("tasks.detail.delete")
                    .confirmationDialog("tasks.detail.delete_confirm", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                        Button("删除事项", role: .destructive) {
                            dataStore.deleteTask(displayTask)
                            dismiss()
                        }
                        Button("action.cancel", role: .cancel) {}
                    }
                } header: {
                    Text("tasks.detail.actions")
                }.nastartListSection()
            }

            Section {
                LabeledContent("通知状态") {
                    Text(lifecycleLabel)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("tasks.detail.created") {
                    Text(displayTask.createdAt, style: .date)
                }
                if let completedAt = displayTask.completedAt {
                    LabeledContent("tasks.detail.completed") {
                        Text(completedAt, style: .date)
                    }
                } else {
                    if let targetDate = displayTask.targetDate {
                        LabeledContent("tasks.detail.target") {
                            Text(targetDate, style: .date)
                        }
                    }
                    if let nextReminderAt = displayTask.nextReminderAt {
                        LabeledContent("tasks.detail.next") {
                            Text(ReminderDateSelectionHelper.formattedReminderTimestamp(nextReminderAt))
                        }
                    }
                }
            } header: {
                Text("tasks.detail.timeline")
            }.nastartListSection()
        }
        .listStyle(.insetGrouped)
        .nastartReadableWidth().nastartPageTheme()
        .navigationTitle("tasks.detail.title")
    }
}

struct ReminderCreateView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @Environment(\.dismiss) private var dismiss
    @State private var kind: ReminderKind
    @State private var title = ""
    @State private var target = ""
    @State private var daysBefore = 14
    @State private var targetDate = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    @State private var hasAppliedContextDefaults = false
    @State private var isDatePickerPresented = false

    init(defaultKind: ReminderKind) {
        _kind = State(initialValue: defaultKind)
    }

    var body: some View {
        List {
            Section {
                Picker("reminder.kind.title", selection: $kind) {
                    ForEach(ReminderKind.allCases) { kind in
                        Text(kind.titleKey).tag(kind)
                    }
                }
            }.nastartListSection()

            Section {
                TextField("reminder.title.placeholder", text: $title)
                TextField("reminder.target.placeholder", text: $target)
            } header: {
                Text("reminder.section.basic")
            }.nastartListSection()

            Section {
                Button {
                    isDatePickerPresented = true
                } label: {
                    LabeledContent("reminder.target_date") {
                        Text(targetDate, style: .date)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Color(.tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reminder.targetDateButton")
                .popover(isPresented: $isDatePickerPresented, arrowEdge: .bottom) {
                    ReminderDatePickerPopoverContent(
                        targetDate: $targetDate,
                        isPresented: $isDatePickerPresented
                    )
                }
                Stepper(value: $daysBefore, in: 0...60) {
                    LabeledContent(
                        "reminder.days_before",
                        value: daysBefore == 0
                            ? NSLocalizedString("reminder.days_same_day", comment: "")
                            : String.localizedStringWithFormat(
                                NSLocalizedString("reminder.days_value %lld", comment: ""),
                                daysBefore
                            )
                    )
                }
            } header: {
                Text("reminder.section.notify")
            } footer: {
                if !hasFutureReminder {
                    Text("reminder.date_invalid")
                        .foregroundStyle(.red)
                }
            }.nastartListSection()

            Section {
                Button {
                    let now = Date()
                    let resolvedTarget: Date
                    let overrideReminderAt: Date?
                    if daysBefore == 0, Calendar.current.isDate(targetDate, inSameDayAs: now) {
                        let endOfDay = Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: targetDate)
                            ?? now.addingTimeInterval(3600)
                        resolvedTarget = max(endOfDay, now.addingTimeInterval(3600))
                        overrideReminderAt = now.addingTimeInterval(60)
                    } else {
                        resolvedTarget = targetDate
                        overrideReminderAt = nil
                    }
                    dataStore.addTask(
                        TaskItem(
                            id: UUID(),
                            title: normalizedTitle,
                            subtitle: normalizedTarget,
                            symbol: kind.symbolName,
                            isUrgent: false,
                            daysBefore: daysBefore,
                            targetDate: resolvedTarget,
                            nextReminderOverrideAt: overrideReminderAt,
                            kindRawValue: kind.rawValue
                        )
                    )
                    dismiss()
                } label: {
                    Text("reminder.save")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(!canSave)
            }.nastartListSection()
        }
        .listStyle(.insetGrouped)
        .nastartReadableWidth().nastartPageTheme()
        .navigationTitle("reminder.create.title")
        .onAppear {
            applyContextDefaultsIfNeeded()
        }
    }

    private var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var normalizedTarget: String {
        target.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !normalizedTitle.isEmpty && !normalizedTarget.isEmpty && hasFutureReminder
    }

    private var hasFutureReminder: Bool {
        ReminderDateSelectionHelper.hasFutureReminder(
            targetDate: targetDate,
            daysBefore: daysBefore
        )
    }

    private func applyContextDefaultsIfNeeded() {
        guard !hasAppliedContextDefaults else { return }
        hasAppliedContextDefaults = true

        switch kind {
        case .certificate:
            title = NSLocalizedString("reminder.default.certificate.title", comment: "")
            target = dataStore.device.name
            if let validUntil = dataStore.device.certificate?.validUntil,
               validUntil > Date() {
                let schedule = ReminderDateSelectionHelper.defaultCertificateSchedule(
                    validUntil: validUntil,
                    defaultDaysBefore: daysBefore
                )
                targetDate = schedule.targetDate
                daysBefore = schedule.daysBefore
            }
        case .domain:
            title = NSLocalizedString("reminder.default.domain.title", comment: "")
            target = connectionStore.connectionEndpoints?.primaryDomain?.host
                ?? NSLocalizedString("reminder.default.domain.target", comment: "")
        case .service:
            title = NSLocalizedString("reminder.default.agent.title", comment: "")
            target = connectionStore.agentConnection?.hostIdentity
                ?? dataStore.device.name
            targetDate = Calendar.current.date(byAdding: .month, value: 1, to: Date()) ?? targetDate
        case .subscription:
            break
        }
    }
}

private extension ReminderKind {
    var symbolName: String {
        switch self {
        case .certificate: return "lock.shield"
        case .domain: return "globe"
        case .service: return "antenna.radiowaves.left.and.right"
        case .subscription: return "creditcard"
        }
    }
}

enum AgentMonitoringPresentation {
    static func statusKey(
        isPaired: Bool,
        health: AgentHealthSnapshot?,
        at now: Date = Date()
    ) -> String {
        guard isPaired else { return "tasks.watch.status.not_paired" }
        guard let health else { return "tasks.watch.status.stale" }
        switch health.state(at: now) {
        case .connected:
            return "tasks.watch.status.connected"
        case .stale:
            return "tasks.watch.status.stale"
        case .failed:
            return "tasks.watch.status.not_connected"
        }
    }

    static func watchDetail(
        connection: StoredAgentConnection?,
        health: AgentHealthSnapshot?,
        at now: Date = Date()
    ) -> String {
        guard let connection else {
            return NSLocalizedString("tasks.watch.agent.detail_unpaired", comment: "")
        }
        if let health, health.agentID == connection.agentID, health.state(at: now) == .failed {
            return String(
                format: NSLocalizedString("tasks.watch.agent.detail_disconnected", comment: ""),
                connection.hostIdentity
            )
        }
        return connection.hostIdentity
    }
}

enum ReminderDateSelectionHelper {
    /// Returns start of day so today remains selectable in calendar popovers.
    static func minimumSelectableDay(now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: now)
    }

    static func defaultCertificateSchedule(
        validUntil: Date,
        defaultDaysBefore: Int = 14,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> (targetDate: Date, daysBefore: Int) {
        let remaining = validUntil.timeIntervalSince(now)
        guard remaining > 0 else {
            return (validUntil, 0)
        }
        if remaining < 48 * 3600 {
            return (validUntil, 0)
        }
        let daysRemaining = calendar.dateComponents([.day], from: now, to: validUntil).day ?? defaultDaysBefore
        var candidateDays = min(max(defaultDaysBefore, 0), max(1, daysRemaining / 2))
        while candidateDays > 0 {
            if let reminderDate = calendar.date(byAdding: .day, value: -candidateDays, to: validUntil),
               reminderDate > now {
                break
            }
            candidateDays -= 1
        }
        return (validUntil, max(candidateDays, 0))
    }

    static func hasFutureReminder(
        targetDate: Date,
        daysBefore: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        if daysBefore == 0 {
            return calendar.isDate(targetDate, inSameDayAs: now) || targetDate > now
        }
        guard let reminderDate = calendar.date(
            byAdding: .day,
            value: -daysBefore,
            to: targetDate
        ) else {
            return false
        }
        return reminderDate > now
    }

    static func formattedReminderTimestamp(
        _ date: Date,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateStyle = .medium
        let calendar = Calendar.current
        let hasNonZeroSeconds = calendar.component(.second, from: date) != 0
        formatter.timeStyle = hasNonZeroSeconds ? .medium : .short
        return formatter.string(from: date)
    }

    static func dayComponents(for date: Date, calendar: Calendar = .current) -> DateComponents {
        calendar.dateComponents([.calendar, .year, .month, .day], from: date)
    }

    static func canSelect(
        _ dateComponents: DateComponents?,
        minimumDate: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard let dateComponents else {
            // Allow tapping the already-selected day so the calendar popover can confirm and collapse.
            return true
        }
        var normalized = dateComponents
        normalized.calendar = calendar
        guard let day = calendar.date(from: normalized) else { return false }
        return day >= minimumSelectableDay(now: minimumDate, calendar: calendar)
    }

    /// Combines the tapped calendar day with the existing time-of-day, returning nil when the same day was re-tapped.
    static func applySelection(
        _ dateComponents: DateComponents?,
        currentDate: Date,
        minimumDate: Date,
        calendar: Calendar = .current
    ) -> Date? {
        guard let dateComponents else { return nil }
        let timeComponents = calendar.dateComponents([.hour, .minute, .second], from: currentDate)
        var merged = DateComponents()
        merged.calendar = calendar
        merged.year = dateComponents.year
        merged.month = dateComponents.month
        merged.day = dateComponents.day
        merged.hour = timeComponents.hour
        merged.minute = timeComponents.minute
        merged.second = timeComponents.second
        guard let candidate = calendar.date(from: merged) else { return nil }
        if calendar.isDate(candidate, inSameDayAs: minimumDate), candidate < minimumDate {
            return minimumDate
        }
        return candidate
    }
}

private struct ReminderDatePickerPopoverContent: View {
    @Binding var targetDate: Date
    @Binding var isPresented: Bool
    @State private var minimumDate = Date()

    var body: some View {
        let picker = ReminderCalendarPopoverPicker(
            targetDate: $targetDate,
            minimumDate: minimumDate
        ) {
            isPresented = false
        }
        .accessibilityIdentifier("reminder.targetDatePicker")
        .frame(minWidth: 356, idealWidth: 376, maxWidth: 420, minHeight: 336, idealHeight: 380)
        .padding(8)

        if #available(iOS 16.4, *) {
            picker.presentationCompactAdaptation(.popover)
        } else {
            picker.presentationDetents([.height(420), .medium])
        }
    }
}

private struct ReminderCalendarPopoverPicker: UIViewRepresentable {
    @Binding var targetDate: Date
    let minimumDate: Date
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UICalendarView {
        let calendar = Calendar.current
        let view = UICalendarView()
        view.calendar = calendar
        view.locale = .current
        view.wantsDateDecorations = false
        view.availableDateRange = DateInterval(
            start: ReminderDateSelectionHelper.minimumSelectableDay(now: minimumDate, calendar: calendar),
            end: .distantFuture
        )
        view.setContentHuggingPriority(.required, for: .vertical)
        view.setContentCompressionResistancePriority(.required, for: .vertical)

        let selection = UICalendarSelectionSingleDate(delegate: context.coordinator)
        selection.selectedDate = ReminderDateSelectionHelper.dayComponents(for: targetDate, calendar: calendar)
        view.selectionBehavior = selection
        view.visibleDateComponents = ReminderDateSelectionHelper.dayComponents(
            for: max(targetDate, minimumDate),
            calendar: calendar
        )
        return view
    }

    func updateUIView(_ uiView: UICalendarView, context: Context) {
        context.coordinator.parent = self
        guard let selection = uiView.selectionBehavior as? UICalendarSelectionSingleDate else { return }
        let calendar = uiView.calendar
        let expected = ReminderDateSelectionHelper.dayComponents(for: targetDate, calendar: calendar)
        if selection.selectedDate?.year != expected.year
            || selection.selectedDate?.month != expected.month
            || selection.selectedDate?.day != expected.day {
            selection.selectedDate = expected
        }
    }

    @available(iOS 16.0, *)
    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: UICalendarView,
        context: Context
    ) -> CGSize? {
        let width = max(proposal.width ?? 360, 356)
        let measured = uiView.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        return CGSize(width: max(width, measured.width), height: max(336, measured.height))
    }

    final class Coordinator: NSObject, UICalendarSelectionSingleDateDelegate {
        var parent: ReminderCalendarPopoverPicker
        private let calendar = Calendar.current

        init(parent: ReminderCalendarPopoverPicker) {
            self.parent = parent
        }

        func dateSelection(
            _ selection: UICalendarSelectionSingleDate,
            canSelectDate dateComponents: DateComponents?
        ) -> Bool {
            ReminderDateSelectionHelper.canSelect(
                dateComponents,
                minimumDate: parent.minimumDate,
                calendar: calendar
            )
        }

        func dateSelection(
            _ selection: UICalendarSelectionSingleDate,
            didSelectDate dateComponents: DateComponents?
        ) {
            if let updated = ReminderDateSelectionHelper.applySelection(
                dateComponents,
                currentDate: parent.targetDate,
                minimumDate: parent.minimumDate,
                calendar: calendar
            ) {
                parent.targetDate = updated
            } else {
                selection.selectedDate = ReminderDateSelectionHelper.dayComponents(
                    for: parent.targetDate,
                    calendar: calendar
                )
            }
            DispatchQueue.main.async {
                self.parent.onDismiss()
            }
        }
    }
}
