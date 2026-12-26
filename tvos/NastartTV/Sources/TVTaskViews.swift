import NetworkMedia
import SwiftUI

struct TVTaskRecord: Codable, Identifiable {
    var id = UUID()
    let title: String
    let due: Date
    var completed = false
    var kind: String? = nil
    var target: String? = nil
    var createdAt: Date? = nil
}
struct TVTaskDraft: Identifiable {
    let id = UUID()
    let initialTitle: String
}
struct TVTasksView: View {
    @EnvironmentObject private var state: TVAppState
    @EnvironmentObject private var syncStore: TVCloudSyncStore
    @Environment(\.colorScheme) private var scheme
    var services: [TVDiscoveredService] = []
    private var stacked = TVActiveStackedTheme()
    @FocusState private var focusedTaskID: UUID?
    @State private var rememberedTaskID: UUID?
    @State private var returnTaskOrder: [UUID] = []
    @State private var returnSegment: String?
    @State private var segment = "watching"
    @State private var selected: TaskAutoSnapshotRecord?
    @State private var certStatusSummary = "等待 NAS 检测"
    @State private var storageStatusSummary = "未读取容量"
    @State private var checkingAutoRules = false

    private var activeTasks: [TaskAutoSnapshotRecord] {
        syncStore.taskWorkspace.pendingTasks
    }

    private var completedTasks: [TaskAutoSnapshotRecord] {
        syncStore.taskWorkspace.completedTasks
    }

    private var visibleTasks: [TaskAutoSnapshotRecord] {
        guard segment != "watching" else { return [] }
        return (segment == "history" ? completedTasks : activeTasks)
            .sorted { ($0.targetDate ?? .distantFuture) < ($1.targetDate ?? .distantFuture) }
    }

    private var serviceNames: [UUID: String] {
        Dictionary(services.compactMap { service -> (UUID, String)? in
            guard let key = service.launchpadVisibilityKey else { return nil }
            return (TaskAutoDetectionEngine.stableID(forAutoKey: "service:" + key), service.name)
        }, uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        let visible = visibleTasks
        let subjects = serviceNames
        let order = visible.map(\.id)
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                HStack(alignment: .bottom, spacing: 18) {
                    Text("tasks.title", tableName: "P1").tvPageTitle()
                    Spacer()
                    TVHeaderActionButton(title: "立即检测", systemImage: "arrow.clockwise") {
                        Task { await runLiveDetection() }
                    }
                    .disabled(checkingAutoRules || state.nasAccount == nil)
                    .accessibilityIdentifier("tv.tasks.checkNow")
                }.focusSection()
                TVFocusSegmentedBar(
                    items: [
                        TVFocusSegmentItem(value: "watching", title: "关注", identifier: "tv.tasks.watching"),
                        TVFocusSegmentItem(value: "pending", title: "待办", identifier: "tv.tasks.pending"),
                        TVFocusSegmentItem(value: "history", title: "历史", identifier: "tv.tasks.history")
                    ],
                    selection: $segment
                )
                if segment == "watching" {
                    let monitors: [(id: String, title: String, status: String, symbol: String)] = [
                        ("certificate", "证书到期检查", certStatusSummary, "lock.shield"),
                        ("domain", "域名与连接状态", state.nasAccount != nil ? "已接入 NAS 连接" : "等待连接 NAS", "globe"),
                        ("service", "存储空间阈值检查", storageStatusSummary, "externaldrive")
                    ]
                    if stacked.isActive {
                        VStack(spacing: 2) {
                            ForEach(monitors, id: \.id) { entry in
                                HStack(spacing: 20) {
                                    Image(systemName: entry.symbol)
                                        .font(.system(size: 24, weight: .medium))
                                        .foregroundStyle(TVTheme.accent)
                                        .frame(width: 34)
                                    Text(entry.title).font(TVType.rowTitle)
                                    Spacer()
                                    Text(entry.status).font(TVType.caption).foregroundStyle(TVTheme.note)
                                }
                                .padding(.horizontal, TVLayout.rowInset)
                                .padding(.vertical, TVLayout.cardVerticalInset)
                                .frame(minHeight: TVLayout.stackedRowHeight)
                                .contentShape(Rectangle())
                                .accessibilityElement(children: .combine)
                                .focusable()
                                .accessibilityIdentifier("tv.tasks.monitor." + entry.id)
                            }
                        }
                        .tvStackedGroupSurface()
                        .focusSection()
                    } else {
                        TVRootFeatureGroup {
                            ForEach(monitors, id: \.id) { entry in
                                TVFeatureTile(title: entry.title, subtitle: entry.status, symbol: entry.symbol)
                                    .tvCardSurface(radius: TVLayout.radius)
                                    .accessibilityElement(children: .combine)
                                    .focusable()
                                    .accessibilityIdentifier("tv.tasks.monitor." + entry.id)
                            }
                        }
                        .focusSection()
                    }
                    Text("tasks.notifications_note", tableName: "P1")
                        .font(TVType.caption).foregroundStyle(TVTheme.note)
                }
                if segment != "watching" && visible.isEmpty {
                    VStack(spacing: 18) {
                        Image(systemName: segment == "history" ? "archivebox" : "checkmark.circle").font(.system(size: 45)).foregroundStyle(TVTheme.accent)
                        Text(segment == "history" ? "还没有完成记录" : "当前没有待办事项").font(TVType.section)
                        Text("tasks.notifications_note", tableName: "P1")
                            .font(TVType.caption).foregroundStyle(TVTheme.note)
                    }.padding(60).frame(maxWidth: .infinity).tvCardSurface(radius: 20, neutralBorder: true)
                }
                if stacked.isActive && !visible.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(spacing: 0) {
                            ForEach(visible) { item in
                                taskRow(item, subject: subjects[item.id], order: order)
                                    .buttonStyle(TVStackedRowStyle())
                                if item.id != visible.last?.id { Divider().padding(.horizontal, 24) }
                            }
                        }.tvCardSurface(neutralBorder: true).focusSection()
                    }
                } else if !visible.isEmpty {
                    LazyVStack(spacing: TVLayout.gap) {
                        ForEach(visible) { item in
                            taskRow(item, subject: subjects[item.id], order: order)
                                .buttonStyle(TVTileStyle())
                        }
                    }
                    .focusSection()
                }
            }.tvPageInsets()
        }.font(TVType.body).tvContinuousInformationPage()
        .task(id: state.nasAccount?.sid) {
            await syncStore.syncTasksNow()
            await runLiveDetection()
        }
        .onChange(of: visible.map(\.id)) { ids in
            if selected == nil, returnSegment == segment, let id = rememberedTaskID, !ids.contains(id) {
                restoreTaskFocus()
            }
        }
        .fullScreenCover(item: $selected, onDismiss: restoreTaskFocus) { item in
            TVTaskDetail(
                item: item,
                onToggleCompleted: {
                    selected = nil
                    Task { await syncStore.toggleTaskCompleted(item.id) }
                },
                onToggleMuted: {
                    Task { await syncStore.setTaskMuted(item.id, muted: !item.isMuted) }
                    selected = nil
                },
                onDelete: {
                    selected = nil
                    Task { await syncStore.deleteTask(item.id) }
                }
            )
        }
    }

    private func taskRow(_ item: TaskAutoSnapshotRecord, subject: String?, order: [UUID]) -> some View {
        let notes = stacked.isActive && focusedTaskID == item.id
            ? (scheme == .dark ? Color.black : Color.white) : TVTheme.note
        let historical = segment == "history"
        let recognizedService = item.kindRawValue == TaskAutoKind.service.rawValue && item.symbol == "server.rack"
        return Button {
            rememberedTaskID = item.id
            returnTaskOrder = order
            returnSegment = segment
            selected = item
        } label: {
            HStack(alignment: .top, spacing: 18) {
                Circle().fill(historical ? notes : item.isUrgent ? AppTheme.statusDanger : AppTheme.statusWarning)
                    .frame(width: 10, height: 10)
                    .padding(.top, 12)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    if let subject, recognizedService {
                        Text(verbatim: subject).font(TVType.body)
                        Text("tasks.service_unreachable", tableName: "P1")
                            .font(TVType.caption).foregroundStyle(notes)
                    } else {
                        Text(item.title).font(TVType.body)
                    }
                    ViewThatFits(in: .horizontal) {
                        taskRowMetadata(item, historical: historical, vertical: false)
                        taskRowMetadata(item, historical: historical, vertical: true)
                    }
                    .font(TVType.caption).foregroundStyle(notes)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward").font(TVType.caption)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, stacked.isActive ? 14 : 22)
            .frame(minHeight: 76)
            .contentShape(Rectangle())
        }
        .focused($focusedTaskID, equals: item.id)
        .accessibilityIdentifier("tv.tasks.item." + item.id.uuidString)
    }

    private func taskRowMetadata(_ item: TaskAutoSnapshotRecord, historical: Bool, vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            if historical {
                // Migrated tasks can use their creation time as the completion marker.
                if let completedAt = item.completedAt, completedAt.timeIntervalSince(item.createdAt) >= 1 {
                    Text("tasks.archived", tableName: "P1") + Text(" ") + Text(completedAt, style: .date)
                } else {
                    Text("tasks.history", tableName: "P1")
                }
            } else {
                if let date = item.targetDate {
                    Text(date, style: .date)
                    if date <= Date() { Text("tasks.expired", tableName: "P1") }
                }
                if item.isMuted { Text("tasks.muted", tableName: "P1") }
                if item.isUrgent { Text("tasks.priority", tableName: "P1") }
            }
        }
        .fixedSize(horizontal: !vertical, vertical: true)
    }

    private func restoreTaskFocus() {
        guard let target = rememberedTaskID, returnSegment == segment else { return }
        let available = Set(visibleTasks.map(\.id))
        let restored: UUID?
        if available.contains(target) {
            restored = target
        } else if let index = returnTaskOrder.firstIndex(of: target) {
            let neighbors = returnTaskOrder.dropFirst(index + 1) + returnTaskOrder.prefix(index).reversed()
            restored = neighbors.first(where: available.contains) ?? visibleTasks.first?.id
        } else {
            restored = visibleTasks.first?.id
        }
        rememberedTaskID = restored
        Task { @MainActor in
            await Task.yield()
            if returnSegment == segment {
                focusedTaskID = restored
            }
        }
    }

    private func runLiveDetection() async {
        guard let account = state.nasAccount else {
            certStatusSummary = "连接 NAS 后自动检查证书"
            storageStatusSummary = "连接 NAS 后检查存储容量"
            return
        }
        checkingAutoRules = true
        defer { checkingAutoRules = false }
        let client = TVDSMClient(account: account)
        async let certResult = try? client.readDiscovered("SYNO.Core.Certificate.CRT", method: "list")
        async let statusResult = try? client.statusSnapshot()
        let certData = await certResult
        let statusSnapshot = await statusResult

        var earliestValidUntil: Date?
        var certSubject: String? = account.server.host
        if let certData {
            let rows = (certData["certificates"] ?? certData["items"]) as? [[String: Any]] ?? []
            for row in rows {
                let ts = (row["valid_till"] as? NSNumber)?.doubleValue
                    ?? (row["valid_until"] as? NSNumber)?.doubleValue
                    ?? (row["not_after"] as? NSNumber)?.doubleValue
                if let ts, ts > 0 {
                    let date = Date(timeIntervalSince1970: ts)
                    if earliestValidUntil == nil || date < earliestValidUntil! {
                        earliestValidUntil = date
                        if let name = (row["desc"] as? String) ?? (row["common_name"] as? String), !name.isEmpty {
                            certSubject = name
                        }
                    }
                }
            }
        }

        if let earliestValidUntil {
            let days = Int(floor(earliestValidUntil.timeIntervalSinceNow / 86_400))
            if days < 0 { certStatusSummary = "证书已过期（请在待办中跟进）" }
            else if days <= 30 { certStatusSummary = "证书剩余约 \(days) 天到期" }
            else { certStatusSummary = "证书正常 · 剩余 \(days) 天" }
        } else {
            certStatusSummary = "未读取到到期日期"
        }

        if let ratio = statusSnapshot?.storageUsedRatio {
            storageStatusSummary = "存储已用 \(Int((ratio * 100).rounded()))%"
        } else {
            storageStatusSummary = "未读取存储百分比"
        }

        let input = TaskAutoInput(
            certificateHost: certSubject,
            certificateValidUntil: earliestValidUntil,
            storageTarget: statusSnapshot?.name ?? account.server.host,
            storageUsedRatio: statusSnapshot?.storageUsedRatio
        )
        await syncStore.applyAutoDetection(input: input)
    }
}

struct TVTaskEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var target = ""
    @State private var kind: String
    @State private var days = 1
    @State private var advanced = false
    let onSave: (TVTaskRecord) -> Void
    private let kinds = [("certificate", "证书", "lock.shield"), ("domain", "域名", "globe"), ("service", "服务", "server.rack"), ("subscription", "订阅", "calendar")]
    init(initialTitle: String, onSave: @escaping (TVTaskRecord) -> Void) {
        _title = State(initialValue: initialTitle)
        _kind = State(initialValue: initialTitle.contains("域名") ? "domain" : initialTitle.contains("服务") ? "service" : "certificate")
        self.onSave = onSave
    }
    private var due: Date { Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date() }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                HStack { TVPageHeading(title: "添加事项", subtitle: "确认名称和日期，即可保存到待办"); Spacer()
                    MediaNavigationActionButton(Text("取消"), accent: TVTheme.accent) { dismiss() }
                        .accessibilityIdentifier("tv.task.cancel")
                }.focusSection()
                TextField("事项名称", text: $title).accessibilityIdentifier("tv.task.title")
                Text("计划日期").font(TVType.section)
                HStack(spacing: TVLayout.gap) {
                    ForEach([(0, "今天"), (1, "明天"), (7, "一周后"), (30, "一个月后")], id: \.0) { value, label in
                        Button { days = value } label: {
                            Text(label)
                                .font(TVType.body.weight(days == value ? .semibold : .regular))
                                .foregroundStyle(days == value ? TVTheme.accent : .primary)
                                .frame(maxWidth: .infinity)
                                .padding(18)
                        }.buttonStyle(TVTileStyle()).accessibilityIdentifier("tv.task.date." + String(value))
                    }
                }
                Text(due, style: .date).font(TVType.body).foregroundStyle(TVTheme.note)
                TVFormActionButton(title: advanced ? "收起更多设置" : "更多设置（选填）", systemImage: advanced ? "chevron.up" : "chevron.down") {
                    advanced.toggle()
                }.accessibilityIdentifier("tv.task.advanced")
                if advanced {
                    TextField("关联域名、证书或服务（选填）", text: $target).accessibilityIdentifier("tv.task.target")
                    HStack(spacing: TVLayout.gap) {
                        ForEach(kinds, id: \.0) { value, label, symbol in
                            Button { kind = value } label: {
                                Label(label, systemImage: kind == value ? "checkmark.circle.fill" : symbol)
                                    .font(TVType.body.weight(kind == value ? .semibold : .regular))
                                    .frame(maxWidth: .infinity)
                                    .padding(16)
                            }
                                .buttonStyle(TVTileStyle()).accessibilityIdentifier("tv.task.kind." + value)
                        }
                    }
                    HStack(spacing: TVLayout.gap) {
                        TVHeaderActionButton(title: "前一天", systemImage: "minus") { days = max(0, days - 1) }.disabled(days == 0)
                        Spacer(); Text(due, style: .date).font(TVType.body.weight(.semibold)); Spacer()
                        TVHeaderActionButton(title: "后一天", systemImage: "plus") { days = min(3650, days + 1) }.disabled(days >= 3650)
                    }
                }
                Text("保存后可在待办中手动跟进，不会自动检查或发送通知。").font(TVType.caption).foregroundStyle(TVTheme.note)
                TVFormActionButton(title: "保存事项", systemImage: "checkmark") {
                    var item = TVTaskRecord(title: title.trimmingCharacters(in: .whitespacesAndNewlines), due: due)
                    item.kind = kind; item.target = target.trimmingCharacters(in: .whitespacesAndNewlines); item.createdAt = Date(); onSave(item)
                }.disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("tv.task.save")
                    .frame(maxWidth: .infinity, alignment: .leading).focusSection()
            }.tvPageInsets()
        }.font(TVType.body).tvContinuousInformationPage().onExitCommand { dismiss() }
    }
}

struct TVTaskDetail: View {
    @Environment(\.dismiss) private var dismiss
    let item: TaskAutoSnapshotRecord
    let onToggleCompleted: () -> Void
    let onToggleMuted: () -> Void
    let onDelete: () -> Void
    private var isCompleted: Bool { item.completedAt != nil }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                HStack(alignment: .top) {
                    TVPageHeading(title: "事项详情", subtitle: isCompleted ? "历史记录" : "待办事项")
                    Spacer()
                    MediaNavigationActionButton(Text("关闭"), accent: TVTheme.accent) { dismiss() }
                }.focusSection()
                HStack(spacing: 24) { TVIconBadge(symbol: isCompleted ? "checkmark.circle" : "calendar"); Text(item.title).font(TVType.title) }
                TVInformationCard(rows: [
                    (String(localized: "tasks.event_note", table: "P1"), item.subtitle.isEmpty ? "—" : item.subtitle),
                    ("计划日期", item.targetDate?.formatted(date: .abbreviated, time: .omitted) ?? "未设置"),
                    ("创建日期", item.createdAt.formatted(date: .abbreviated, time: .omitted)),
                    ("状态", isCompleted ? "已完成" : (item.isMuted ? "已静默 · 跨端不弹通知" : "待办"))
                ])
                Text("操作").font(TVType.section)
                TVFormActionButton(title: isCompleted ? "恢复待办" : "标记完成", systemImage: isCompleted ? "arrow.uturn.backward" : "checkmark.circle", fullWidth: true, action: onToggleCompleted)
                    .accessibilityIdentifier("tv.task.complete")
                if !isCompleted {
                    TVFormActionButton(title: item.isMuted ? "恢复通知" : "静默提醒", systemImage: item.isMuted ? "bell" : "bell.slash", fullWidth: true, action: onToggleMuted)
                        .accessibilityIdentifier("tv.task.mute")
                }
                TVFormActionButton(title: "删除事项", systemImage: "trash", role: .destructive, fullWidth: true, action: onDelete)
                    .accessibilityIdentifier("tv.task.delete")
            }.tvPageInsets()
        }.font(TVType.body).tvContinuousInformationPage().onExitCommand { dismiss() }
    }
}
