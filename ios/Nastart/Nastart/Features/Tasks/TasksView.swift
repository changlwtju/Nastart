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
            VStack(spacing: 0) {
                taskSegments
                    .nastartPageContent()
                    .padding(.top, AppTheme.inlineContentSpacing)
                    .padding(.bottom, 6)

                taskList
            }
            .nastartPageTheme(continuousCanvas: true)
            .nastartRootNavigationTitle("tab.tasks")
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

    private var taskSegments: some View {
        HStack(spacing: 4) {
            ForEach(TaskSegment.allCases) { item in
                let selected = segment == item
                Button {
                    segment = item
                } label: {
                    Text(item.titleKey)
                        .font(.subheadline.weight(.regular))
                        .foregroundStyle(selected ? AppTheme.primaryInk : DeviceInformationStyle.note)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .fixedSize(horizontal: false, vertical: true)
                        .overlay(alignment: .bottom) {
                            if selected {
                                Capsule()
                                    .fill(AppTheme.primaryInk)
                                    .frame(width: 18, height: 2)
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tasks.segment." + item.rawValue)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tasks.segments")
    }

    private var taskList: some View {
        let subjects = monitoredSubjects
        return List {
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
                                TaskRow(task: task, subject: subjects[task.id], authorization: dataStore.notificationAuthorization, isHistory: false)
                            }
                            .accessibilityIdentifier("tasks.pending.item." + task.id.uuidString)
                        }
                        .onDelete { offsets in
                            offsets.map { pending[$0] }.forEach { dataStore.deleteTask($0) }
                        }
                    }
                case .watching:
                    NavigationLink {
                        TaskWatchDetailView(subject: .certificate(
                            titleKey: "reminder.kind.certificate",
                            symbolName: "lock.shield",
                            statusKey: certificateStatusKey,
                            detail: certificateWatchDetail,
                            ruleSummary: "剩余 30 天内提示「即将到期」，7 天内或校验未通过标记为紧急待办。",
                            defaultKind: .certificate
                        ))
                    } label: {
                        ReminderWatchRow(
                            kind: .certificate,
                            statusKey: certificateStatusKey
                        )
                    }
                    NavigationLink {
                        TaskWatchDetailView(subject: .domain(
                            titleKey: "reminder.kind.domain",
                            symbolName: "globe",
                            statusKey: domainStatusKey,
                            detail: domainWatchDetail,
                            ruleSummary: "自动探测主域名连通性，访问异常时进入「待处理」并合并受影响的远端服务告警。",
                            defaultKind: .domain
                        ))
                    } label: {
                        ReminderWatchRow(
                            kind: .domain,
                            statusKey: domainStatusKey
                        )
                    }
                    NavigationLink {
                        TaskWatchDetailView(subject: .agent(
                            titleKey: "tasks.watch.title.agent",
                            symbolName: connectionStore.usesAgent ? "antenna.radiowaves.left.and.right" : "link.badge.plus",
                            statusKey: agentStatusKey,
                            detail: agentWatchDetail,
                            ruleSummary: "Agent 心跳超过有效期或连接中断时生成状态异常；每台 NAS 需单独完成配对。",
                            showsAgentGuideLink: !connectionStore.usesAgent
                        ))
                    } label: {
                        ReminderWatchRow(
                            kind: .service,
                            titleKey: "tasks.watch.title.agent",
                            symbolName: connectionStore.usesAgent ? "antenna.radiowaves.left.and.right" : "link.badge.plus",
                            statusKey: agentStatusKey
                        )
                    }
                    if let ratio = dataStore.device.storageUsed {
                        let percent = Int((ratio * 100).rounded())
                        let storageStatus: LocalizedStringKey = ratio >= 0.85 ? "tasks.watch.status.expiring" : "tasks.watch.status.healthy"
                        NavigationLink {
                            TaskWatchDetailView(subject: .storage(
                                titleKey: "tasks.watch.title.storage",
                                symbolName: "internaldrive",
                                statusKey: storageStatus,
                                detail: "\(dataStore.device.name) 当前存储空间占用 \(percent)%",
                                ruleSummary: "存储空间达到 85% 进入预警，达到 95% 升为紧急待办。",
                                defaultKind: .subscription
                            ))
                        } label: {
                            ReminderWatchRow(
                                kind: .service,
                                titleKey: "tasks.watch.title.storage",
                                symbolName: "internaldrive",
                                statusKey: storageStatus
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
                                TaskDetailView(task: task, isHistory: true, subject: subjects[task.id])
                            } label: {
                                TaskRow(task: task, subject: subjects[task.id], authorization: dataStore.notificationAuthorization, isHistory: true)
                            }
                            .accessibilityIdentifier("tasks.history.item." + task.id.uuidString)
                        }
                        .onDelete { offsets in
                            offsets.map { history[$0] }.forEach { dataStore.deleteTask($0) }
                        }
                    }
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
                            NastartIconBadge(symbol: "arrow.clockwise", side: AppTheme.informationIconWidth)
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
                            NastartIconBadge(symbol: "bell.badge", side: AppTheme.informationIconWidth)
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
                    DisclosureGroup {
                        Text("tasks.watch.auto_help.body")
                            .font(.subheadline)
                            .foregroundStyle(DeviceInformationStyle.note)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 4)
                    } label: {
                        NastartIconRowLabel("tasks.watch.auto_help", symbol: "info.circle")
                    }
                    .accessibilityIdentifier("tasks.watch.auto_help")
                }.nastartListSection()
            }
        }
        .nastartCompactListSpacing()
        .nastartListTopMargin(0)
        .nastartPageList()
        .nastartStackedRoot()
        .scrollContentBackground(.hidden)
    }

    private var monitoredSubjects: [UUID: TaskListSubject] {
        // The auto-detection engine stamps these IDs from the original objects.
        // User-entered titles and advice are never parsed to recover a target.
        var subjects: [UUID: TaskListSubject] = [:]
        func add(_ name: String?, prefix: String, event: TaskListSubject.Event) {
            guard let name, !name.isEmpty else { return }
            subjects[TaskAutoDetectionEngine.stableID(forAutoKey: prefix + name)] = .init(name: name, event: event)
        }
        for service in dataStore.services {
            let id = TaskAutoDetectionEngine.stableID(forAutoKey: "service:" + service.launchpadVisibilityKey)
            subjects[id] = .init(name: service.name, event: .service)
        }
        let domain = connectionStore.connectionEndpoints?.primaryDomain?.host
        add(domain, prefix: "domain:", event: .domain)
        add(connectionStore.agentConnection?.hostIdentity ?? dataStore.agentHealth?.hostIdentity,
            prefix: "agent:", event: .agent)
        add(dataStore.device.name, prefix: "storage:", event: .storage)
        let certificateHost = dataStore.device.certificate?.subject
            ?? (dataStore.device.name.isEmpty ? nil : dataStore.device.name)
            ?? domain ?? connectionStore.dsmSession?.baseURL.host
        add(certificateHost, prefix: "cert:", event: .certificate)
        return subjects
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
                                .font(.subheadline.weight(.regular))
                            Text("前往系统设置开启通知，以免错过证书到期与异常提醒。")
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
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
                                .font(.subheadline.weight(.regular))
                            Text("允许 Nastart 在证书到期和监测异常时推送本机提醒。")
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                        }
                        Spacer()
                        Text("开启")
                            .font(.caption.weight(.regular))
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

    var body: some View {
        HStack(spacing: 12) {
            NastartIconBadge(symbol: symbolName ?? kind.symbolName, side: AppTheme.informationIconWidth)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title.fixedSize()
                    Spacer(minLength: 0)
                    status.fixedSize()
                }
                VStack(alignment: .leading, spacing: 4) {
                    title
                    status
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .padding(.vertical, 3)
    }

    private var title: some View {
        Text(titleKey ?? kind.titleKey)
            .font(.body)
            .foregroundStyle(AppTheme.primaryInk)
    }

    private var status: some View {
        Text(statusKey)
            .font(.caption)
            .foregroundStyle(DeviceInformationStyle.note)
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

private struct TaskListSubject {
    enum Event { case service, domain, agent, storage, certificate }

    let name: String
    let event: Event

    func description(for task: TaskItem) -> Text {
        switch event {
        case .service: return Text("tasks.list.event.service")
        case .domain: return Text("tasks.list.event.domain")
        case .agent: return Text("tasks.list.event.agent")
        case .storage:
            return Text(task.isUrgent ? "tasks.list.event.storage_urgent" : "tasks.list.event.storage")
        case .certificate:
            if task.symbol == "lock.trianglebadge.exclamationmark" {
                return Text("tasks.list.event.certificate_trust")
            }
            // Older cert records store the outcome in the original title.
            return Text(LocalizedStringKey(task.title))
        }
    }
}

private struct TaskRow: View {
    let task: TaskItem
    let subject: TaskListSubject?
    let authorization: TaskAuthorizationState
    let isHistory: Bool
    @ScaledMetric(relativeTo: .body) private var dotTop: CGFloat = 7

    private var lifecycleStatus: TaskReminderLifecycleStatus {
        TaskReminderPolicy.status(for: task.notificationCandidate, authorization: authorization)
    }

    private var dotColor: Color {
        Self.dotColor(for: task, lifecycle: lifecycleStatus)
    }

    static func dotColor(for task: TaskItem, lifecycle: TaskReminderLifecycleStatus) -> Color {
        switch TaskStatusDotTone.resolve(isUrgent: task.isUrgent, lifecycle: lifecycle) {
        case .danger: return AppTheme.statusDanger
        case .warning: return AppTheme.statusWarning
        case .neutral: return .secondary
        }
    }

    private var stateKey: LocalizedStringKey? {
        guard !isHistory else { return nil }
        switch lifecycleStatus {
        case .expired: return "tasks.watch.status.expired"
        case .leadWindowActive: return "tasks.watch.status.expiring"
        case .muted: return "tasks.list.muted"
        case .authorizationDenied: return "tasks.list.notification_denied"
        default: return task.isUrgent ? "tasks.list.priority" : nil
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle().fill(dotColor)
                .frame(width: 8, height: 8)
                .padding(.top, dotTop)
                .accessibilityHidden(true)

            if let stateKey {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        summary.fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 4)
                        status(stateKey).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        summary
                        status(stateKey)
                    }
                }
            } else {
                summary
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
        .accessibilityValue(historyAccessibilityValue)
    }

    private var historyAccessibilityValue: Text {
        guard isHistory else { return Text(verbatim: "") }
        if let subject {
            return subject.description(for: task)
        }
        if !task.subtitle.isEmpty {
            return Text(LocalizedStringKey(task.subtitle))
        }
        return Text("tasks.segment.history")
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let subject {
                Text(verbatim: subject.name)
                    .font(.body)
                if !isHistory {
                    subject.description(for: task)
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
            } else {
                Text(LocalizedStringKey(task.title))
                    .font(.body)
                if !isHistory && !task.subtitle.isEmpty {
                    Text(LocalizedStringKey(task.subtitle))
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func status(_ key: LocalizedStringKey) -> some View {
        Text(key).font(.footnote).foregroundStyle(DeviceInformationStyle.note)
    }
}

private struct TaskDetailView: View {
    let task: TaskItem
    let isHistory: Bool
    var subject: TaskListSubject? = nil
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
                        .font(.title2.weight(.regular))
                    if isHistory, let subject {
                        subject.description(for: displayTask)
                            .font(.subheadline)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    Text(LocalizedStringKey(displayTask.subtitle))
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                .padding(.vertical, 8)
                if isHistory, let archivedAt = displayTask.completedAt {
                    let timestamp = archivedAt.formatted(date: .abbreviated, time: .shortened)
                    Text("tasks.list.archived \(timestamp)")
                        .foregroundStyle(DeviceInformationStyle.note)
                }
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
                NastartIconValueRow("通知状态", symbol: "bell") {
                    Text(lifecycleLabel)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                NastartIconValueRow("tasks.detail.created", symbol: "calendar") {
                    Text(displayTask.createdAt, style: .date)
                }
                if let completedAt = displayTask.completedAt {
                    NastartIconValueRow("tasks.detail.completed", symbol: "checkmark.circle") {
                        Text(completedAt.formatted(date: .abbreviated, time: .shortened))
                    }
                } else {
                    if let targetDate = displayTask.targetDate {
                        NastartIconValueRow("tasks.detail.target", symbol: "calendar.badge.exclamationmark") {
                            Text(targetDate, style: .date)
                        }
                    }
                    if let nextReminderAt = displayTask.nextReminderAt {
                        NastartIconValueRow("tasks.detail.next", symbol: "clock") {
                            Text(ReminderDateSelectionHelper.formattedReminderTimestamp(nextReminderAt))
                        }
                    }
                }
            } header: {
                Text("tasks.detail.timeline")
            }.nastartListSection()
        }
        .nastartListTopMargin()
        .nastartPageList()
        .nastartStackedRoot()
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle("tasks.detail.title")
        .navigationBarTitleDisplayMode(.inline)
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

    private let monitoringDetail: String?

    init(defaultKind: ReminderKind, monitoringDetail: String? = nil) {
        _kind = State(initialValue: defaultKind)
        self.monitoringDetail = monitoringDetail
    }

    var body: some View {
        List {
            if let monitoringDetail {
                Section {
                    Text(verbatim: monitoringDetail)
                        .foregroundStyle(DeviceInformationStyle.note)
                }.nastartListSection()
            }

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
        .nastartInlineStackedPageList()
        .navigationTitle("reminder.create.title")
        .navigationBarTitleDisplayMode(.inline)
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

enum TaskStatusDotTone: Equatable {
    case danger, warning, neutral

    static func resolve(isUrgent: Bool, lifecycle: TaskReminderLifecycleStatus) -> TaskStatusDotTone {
        if isUrgent { return .danger }
        switch lifecycle {
        case .expired: return .danger
        case .muted, .authorizationDenied: return .neutral
        default: return .warning
        }
    }
}

private enum TaskWatchDetailSubject {
    case certificate(titleKey: LocalizedStringKey, symbolName: String, statusKey: LocalizedStringKey, detail: String, ruleSummary: String, defaultKind: ReminderKind)
    case domain(titleKey: LocalizedStringKey, symbolName: String, statusKey: LocalizedStringKey, detail: String, ruleSummary: String, defaultKind: ReminderKind)
    case agent(titleKey: LocalizedStringKey, symbolName: String, statusKey: LocalizedStringKey, detail: String, ruleSummary: String, showsAgentGuideLink: Bool)
    case storage(titleKey: LocalizedStringKey, symbolName: String, statusKey: LocalizedStringKey, detail: String, ruleSummary: String, defaultKind: ReminderKind)

    var titleKey: LocalizedStringKey {
        switch self {
        case .certificate(let k, _, _, _, _, _),
             .domain(let k, _, _, _, _, _),
             .agent(let k, _, _, _, _, _),
             .storage(let k, _, _, _, _, _):
            return k
        }
    }

    var symbolName: String {
        switch self {
        case .certificate(_, let s, _, _, _, _),
             .domain(_, let s, _, _, _, _),
             .agent(_, let s, _, _, _, _),
             .storage(_, let s, _, _, _, _):
            return s
        }
    }

    var statusKey: LocalizedStringKey {
        switch self {
        case .certificate(_, _, let s, _, _, _),
             .domain(_, _, let s, _, _, _),
             .agent(_, _, let s, _, _, _),
             .storage(_, _, let s, _, _, _):
            return s
        }
    }

    var detail: String {
        switch self {
        case .certificate(_, _, _, let d, _, _),
             .domain(_, _, _, let d, _, _),
             .agent(_, _, _, let d, _, _),
             .storage(_, _, _, let d, _, _):
            return d
        }
    }

    var ruleSummary: String {
        switch self {
        case .certificate(_, _, _, _, let r, _),
             .domain(_, _, _, _, let r, _),
             .agent(_, _, _, _, let r, _),
             .storage(_, _, _, _, let r, _):
            return r
        }
    }

    var reminderKind: ReminderKind {
        switch self {
        case .certificate(_, _, _, _, _, let kind),
             .domain(_, _, _, _, _, let kind),
             .storage(_, _, _, _, _, let kind):
            return kind
        case .agent:
            return .service
        }
    }

    var showsAgentGuideLink: Bool {
        if case .agent(_, _, _, _, _, let shows) = self { return shows }
        return false
    }
}

private struct TaskWatchDetailView: View {
    let subject: TaskWatchDetailSubject

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    NastartIconBadge(symbol: subject.symbolName, side: 38, iconSize: 18)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(subject.titleKey)
                            .font(.headline)
                        Text(subject.statusKey)
                            .font(.subheadline)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 6) {
                    Text("当前读取")
                        .font(.caption)
                        .foregroundStyle(DeviceInformationStyle.note)
                    Text(subject.detail)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 6) {
                    Text("监测规则")
                        .font(.caption)
                        .foregroundStyle(DeviceInformationStyle.note)
                    Text(subject.ruleSummary)
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }.nastartListSection()

            Section {
                if subject.showsAgentGuideLink {
                    NavigationLink {
                        AgentSetupGuideView()
                    } label: {
                        NastartIconRowLabel("前往配对 Agent", symbol: "link.badge.plus")
                    }
                    .accessibilityIdentifier("tasks.watch.openAgentGuide")
                }
                NavigationLink {
                    ReminderCreateView(defaultKind: subject.reminderKind, monitoringDetail: subject.detail)
                } label: {
                    NastartIconRowLabel("创建自定义提醒", symbol: "bell.badge")
                }
                .accessibilityIdentifier("tasks.watch.createReminder")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle(subject.titleKey)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("tasks.watch.detail")
    }
}
