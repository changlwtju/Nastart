import SwiftUI
import JellyfinAPI
import NetworkMedia

struct LaunchpadDisplayOptions {
    let compactMetrics: Bool
    let showServiceStatus: Bool
    let showSubtitle: Bool
}

struct LaunchpadDataStatusBanner: View {
    let state: AppDataRefreshState
    let sourceKey: String
    let dsmConnected: Bool
    var cachedAt: Date? = nil
    let retry: () -> Void

    var body: some View {
        Button(action: retry) {
            HStack(spacing: 10) {
                Image(systemName: symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 30, height: 30)
                    .background(color.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(titleKey)
                        .font(.subheadline.weight(.semibold))
                    if let cachedAt, state == .cached || state == .stale {
                        Text(LaunchpadCachedTime.text(cachedAt))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(LocalizedStringKey(sourceKey))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !dsmConnected {
                        Text("data.refresh.services_independent")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: dsmConnected ? "arrow.clockwise" : "link")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartSurface()
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(color.opacity(0.35), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(dsmConnected ? "action.refresh" : "connect.repair.nav"))
    }

    private var titleKey: LocalizedStringKey {
        switch state {
        case .cached: return "data.refresh.cached"
        case .stale: return "data.refresh.stale"
        case .unavailable: return "data.refresh.unavailable"
        case .refreshing: return "data.refresh.scanning_services"
        case .localPreview, .current: return "data.refresh.ready"
        }
    }

    private var symbolName: String {
        switch state {
        case .cached: return "clock"
        case .stale: return "exclamationmark.triangle"
        case .unavailable: return "wifi.slash"
        case .localPreview, .current, .refreshing: return "info.circle"
        }
    }

    private var color: Color {
        switch state {
        case .cached: return .orange
        case .stale, .unavailable: return .red
        case .localPreview, .current, .refreshing: return .secondary
        }
    }
}

struct LaunchpadAgentHealthText {
    let titleKey: String
    let detailKey: String?

    init(state: AgentHealthState, failureReasonKey: String?) {
        switch state {
        case .connected:
            titleKey = "agent.health.connected"
            detailKey = nil
        case .stale:
            titleKey = "devices.agent.state.stale"
            detailKey = "devices.agent.state.stale_detail"
        case .failed:
            titleKey = "devices.agent.state.failed"
            switch failureReasonKey {
            case "agent.health.identity_changed", "agent.health.auth_failed", "agent.health.unsupported",
                 "agent.health.invalid_address", "agent.health.unreachable":
                detailKey = failureReasonKey
            default:
                detailKey = "agent.health.unknown"
            }
        }
    }
}

struct LaunchpadAgentHealthRow: View {
    let health: AgentHealthSnapshot?
    let repair: () -> Void
    @State private var refreshedAtExpiry: Date?

    var body: some View {
        if let health {
            let expiry = health.lastSeenAt?.addingTimeInterval(AgentHealthSnapshot.staleInterval)
            VStack(spacing: 0) {
                if health.state != .connected {
                    statusContent(state: health.state, failureReasonKey: health.failureReasonKey)
                }
            }
                .id(refreshedAtExpiry)
                .task(id: expiry) {
                    guard let expiry, expiry > Date() else { return }
                    do {
                        try await Task.sleep(for: .seconds(expiry.timeIntervalSinceNow))
                        refreshedAtExpiry = expiry
                    } catch {
                        // The snapshot changed or the row left the screen.
                    }
                }
        }
    }

    private func statusContent(state: AgentHealthState, failureReasonKey: String?) -> some View {
        let text = LaunchpadAgentHealthText(state: state, failureReasonKey: failureReasonKey)
        let symbol: String
        let color: Color
        switch state {
        case .connected:
            symbol = "checkmark.circle.fill"
            color = .green
        case .stale:
            symbol = "clock"
            color = .orange
        case .failed:
            symbol = "exclamationmark.circle.fill"
            color = .red
        }
        return VStack(alignment: .leading, spacing: 8) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(text.titleKey))
                        .font(.subheadline.weight(.semibold))
                    if let detailKey = text.detailKey {
                        Text(LocalizedStringKey(detailKey))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } icon: {
                Image(systemName: symbol)
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("launchpad.agent.health")

            if state == .failed {
                Button("agent.action.repair", action: repair)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("launchpad.agent.repair")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nastartSurface()
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

enum LaunchpadReminderPolicy {
    static let certificateWarningDays = 14
}

struct CommandCenterLaunchpad: View {
    let device: NASDevice
    let services: [LaunchpadService]
    var hiddenServices: [LaunchpadService] = []
    let categories: [ServiceCategory]
    let options: LaunchpadDisplayOptions
    let isConnected: Bool
    let nasStatus: LaunchpadNASStatus
    let groupDefaultExpanded: (ServiceCategory) -> Bool
    let contentWidth: CGFloat
    let scrollToGroup: (ServiceCategory) -> Void

    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore
    @State private var selectedCategory: ServiceCategory?
    @State private var expansionOverrides: [ServiceCategory: Bool] = [:]
    @State private var filterAttention = false
    @AccessibilityFocusState(for: .voiceOver) private var voiceOverFocus: CommandFocus?
    @State private var focusToRestore: CommandFocus?

    private var groups: [CommandServiceGroup] {
        let visible = showingAttention ? services.filter(needsAttention)
            : services.filter { !connection.isConnected || $0.category.isLaunchpadPrimary }
        let byCategory = Dictionary(grouping: visible, by: \.category)
        return categories.compactMap { category in
            let rows = byCategory[category, default: []]
            return rows.isEmpty ? nil : CommandServiceGroup(category: category, services: rows)
        }
    }

    private var attentionCount: Int {
        options.showServiceStatus ? services.filter(needsAttention).count : 0
    }

    private var showingAttention: Bool { filterAttention && attentionCount > 0 }

    private var usesColumns: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && widthClass == .regular &&
            MediaInformationPageLayout.usesStackedColumns(
                width: contentWidth + 2 * MediaInformationPageLayout.edge, accessibilitySize: typeSize.isAccessibilitySize)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DeviceSummaryPanel(device: device, compact: options.compactMetrics, isConnected: isConnected,
                               status: nasStatus, theme: .commandCenter)
            if connection.isConnected { LaunchpadCertificateReminder(device: device) }
            LaunchpadMediaShortcuts()

            let groups = groups
            if !groups.isEmpty || attentionCount > 0 {
                inventoryHeader
            }
            if let first = groups.first {
                let selection = groups.first { $0.category == selectedCategory } ?? first
                if usesColumns {
                    HStack(alignment: .top, spacing: MediaInformationPageLayout.stackedColumnSpacing) {
                        VStack(spacing: 0) {
                            ForEach(groups) { group in
                                Button { selectedCategory = group.category } label: {
                                    groupLabel(group, selected: group.category == selection.category)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("launchpad.stack.sidebar." + group.id)
                                .accessibilityFocused($voiceOverFocus, equals: .category(group.category))
                                .accessibilityAddTraits(group.category == selection.category ? .isSelected : [])
                                if group.id != groups.last?.id { Divider().padding(.horizontal, 12) }
                            }
                        }
                        .frame(width: MediaInformationPageLayout.stackedLeadingWidth(for: contentWidth + 2 * MediaInformationPageLayout.edge))
                        .nastartStackedGroup(highlightBorder: !connection.isConnected)

                        VStack(spacing: 0) {
                            groupLabel(selection, rackHeader: true)
                                .accessibilityAddTraits(.isHeader)
                            Divider().padding(.horizontal, 12)
                            serviceRows(selection)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .nastartStackedGroup(highlightBorder: !connection.isConnected)
                        .id(selection.category)
                    }
                } else {
                    ForEach(groups) { group in
                        let expanded = isExpanded(group.category)
                        VStack(spacing: 0) {
                            if showingAttention {
                                groupLabel(group, rackHeader: true)
                                    .accessibilityAddTraits(.isHeader)
                                    .accessibilityFocused($voiceOverFocus, equals: .category(group.category))
                            } else {
                                Button {
                                    selectedCategory = group.category
                                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                        expansionOverrides[group.category] = !expanded
                                    }
                                } label: {
                                    groupLabel(group, expanded: expanded, rackHeader: true)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("launchpad.stack.group." + group.id)
                                .accessibilityFocused($voiceOverFocus, equals: .category(group.category))
                                .accessibilityValue(Text(expanded ? "launchpad.stack.expanded" : "launchpad.stack.collapsed"))
                            }

                            if expanded {
                                Divider().padding(.horizontal, 12)
                                serviceRows(group)
                            }
                        }
                        .nastartStackedGroup(highlightBorder: !connection.isConnected)
                        .id(group.category)
                    }
                }
            }

            if !showingAttention {
                if connection.isConnected {
                    LaunchpadSecondaryTools(services: services, hiddenServices: hiddenServices,
                                            categories: categories, options: options)
                } else if !hiddenServices.isEmpty {
                    OtherDiscoveredServicesDrawer(hiddenServices: hiddenServices)
                }
            }
            if !connection.isConnected { LaunchpadCertificateReminder(device: device) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: attentionCount) { count in
            if count == 0 { filterAttention = false }
        }
        .onChange(of: usesColumns) { wide in
            if let focus = voiceOverFocus {
                selectedCategory = focus.category
                focusToRestore = wide || isExpanded(focus.category)
                    ? focus : .category(focus.category)
            }
            if let selectedCategory { scrollToGroup(selectedCategory) }
        }
        .task(id: focusToRestore) {
            guard let focusToRestore else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            voiceOverFocus = focusToRestore
            self.focusToRestore = nil
        }
    }

    private var inventoryHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                inventoryTitle
                Spacer(minLength: 8)
                attentionButton
            }
            VStack(alignment: .leading, spacing: 4) {
                inventoryTitle
                attentionButton
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var inventoryTitle: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("launchpad.stack.service_groups")
                .font(.title3.weight(.medium))
                .accessibilityAddTraits(.isHeader)
            if !connection.isConnected && !groups.isEmpty {
                Text("\(groups.count) 组 · \(services.count) 项")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AppTheme.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
    }

    @ViewBuilder private var attentionButton: some View {
        if attentionCount > 0 {
            Button {
                filterAttention.toggle()
            } label: {
                HStack(spacing: 6) {
                    if showingAttention {
                        Text("launchpad.stack.show_all")
                    } else {
                        Text("launchpad.stack.needs_attention \(attentionCount)")
                            .monospacedDigit()
                    }
                    Image(systemName: showingAttention ? "line.3.horizontal.decrease" : "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("launchpad.stack.attention")
        }
    }

    private func isExpanded(_ category: ServiceCategory) -> Bool {
        showingAttention || (expansionOverrides[category] ?? groupDefaultExpanded(category))
    }

    private func needsAttention(_ service: LaunchpadService) -> Bool {
        let status = displayedStatus(service)
        return status == .warning || status == .offline
    }

    private func groupLabel(_ group: CommandServiceGroup, selected: Bool = false, expanded: Bool? = nil,
                            rackHeader: Bool = false) -> some View {
        HStack(spacing: 10) {
            Image(systemName: group.category.symbolName)
                .font(.caption.weight(.medium))
                .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : AppTheme.accent)
                .frame(width: 26, height: 26)
                .background {
                    if !connection.isConnected {
                        RoundedRectangle(cornerRadius: 6).fill(AppTheme.accent.opacity(0.11))
                    }
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(group.category.titleKey))
                    .font(.subheadline.weight(selected || rackHeader ? .semibold : .regular))
                if options.showServiceStatus, !showingAttention {
                    let issues = group.services.filter(needsAttention).count
                    if issues > 0 {
                        Label("launchpad.stack.issues \(issues)", systemImage: "exclamationmark.circle")
                            .font(.caption)
                            .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : .secondary)
                    }
                }
            }
            Spacer(minLength: 4)
            Text(group.services.count.formatted())
                .font(.caption.monospacedDigit())
                .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : .secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background {
                    if !connection.isConnected {
                        RoundedRectangle(cornerRadius: 6).fill(AppTheme.pillFillSubtle)
                    }
                }
                .accessibilityLabel(Text("launchpad.stack.services \(group.services.count)"))
            if let expanded {
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            } else if selected {
                Image(systemName: "checkmark").font(.caption.weight(.medium)).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(minHeight: 48)
        .background {
            if !connection.isConnected {
                selected ? AppTheme.softAccent : rackHeader ? AppTheme.accent.opacity(0.065) : Color.clear
            }
        }
        .contentShape(Rectangle())
    }

    private func serviceRows(_ group: CommandServiceGroup) -> some View {
        VStack(spacing: 0) {
            ForEach(group.services) { service in
                CommandServiceRailRow(service: service, options: options, displayedStatus: displayedStatus(service))
                    .accessibilityFocused($voiceOverFocus, equals: .service(group.category, service.id))
                if service.id != group.services.last?.id {
                    Divider()
                        .padding(.leading, MediaInformationPageLayout.rowInset + AppTheme.informationTitleOffset)
                        .padding(.trailing, MediaInformationPageLayout.rowInset)
                }
            }
        }
    }

    private func displayedStatus(_ service: LaunchpadService) -> ServiceStatus {
        service.source == .dsm && service.name == "DSM"
            && !dataStore.isDSMReachable && !dataStore.isRestoringConnection
            ? .warning : service.status
    }
}

private enum CommandFocus: Hashable {
    case category(ServiceCategory)
    case service(ServiceCategory, UUID)

    var category: ServiceCategory {
        switch self {
        case .category(let category), .service(let category, _): return category
        }
    }
}

private struct CommandServiceGroup: Identifiable {
    let category: ServiceCategory
    let services: [LaunchpadService]
    var id: String { category.rawValue }
}

/// iPad 等宽屏上服务卡片排成两列（分组多为 1～3 个服务，三列会留出大片空白）；iPhone 和无障碍字号仍是单列。
/// 分组标题和折叠行仍占整行，排序、隐藏和折叠逻辑不变。
private struct LaunchpadServiceColumns<Content: View>: View {
    let spacing: CGFloat
    /// 窄屏时沿用各主题原来的容器：默认主题是 `LazyVStack`，另两个是 `VStack`。
    var lazy = false
    @ViewBuilder let content: Content
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if widthClass == .regular && !typeSize.isAccessibilitySize {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: 2),
                      alignment: .leading, spacing: spacing) { content }
        } else if lazy {
            LazyVStack(spacing: spacing) { content }
        } else {
            VStack(spacing: spacing) { content }
        }
    }
}

private struct CommandServiceRailRow: View {
    let service: LaunchpadService
    let options: LaunchpadDisplayOptions
    let displayedStatus: ServiceStatus

    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore

    var body: some View {
        NavigationLink {
            ServiceDetailView(service: service)
        } label: {
            HStack(spacing: AppTheme.informationRowGap) {
                ServiceIconView(service: service, size: AppTheme.informationIconWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(service.name).font(connection.isConnected ? .body : .body.weight(.medium))
                    if options.showSubtitle {
                        Text(LocalizedStringKey(service.detail))
                            .font(.caption)
                            .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : .secondary)
                    }
                    if typeSize.isAccessibilitySize, options.showServiceStatus { statusLabel }
                }
                Spacer(minLength: 6)
                if !typeSize.isAccessibilitySize, options.showServiceStatus { statusLabel }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, MediaInformationPageLayout.rowInset)
            .padding(.vertical, 8)
            .frame(minHeight: 48)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("launchpad.stack.service." + service.name)
        .contextMenu {
            Button(role: .destructive) {
                dataStore.setService(service, visibleOnLaunchpad: false)
            } label: {
                Label("launchpad.service.hide", systemImage: "eye.slash")
            }
        }
    }

    @ViewBuilder private var statusLabel: some View {
        if connection.isConnected {
            ServiceStatusBadge(status: displayedStatus)
        } else {
            HStack(spacing: 5) {
                StatusDot(status: displayedStatus).accessibilityHidden(true)
                Text(LocalizedStringKey(displayedStatus.titleKey))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(AppTheme.pillFillSubtle.opacity(0.75), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}

struct GlassDeckLaunchpad: View {
    let device: NASDevice
    let services: [LaunchpadService]
    var hiddenServices: [LaunchpadService] = []
    let categories: [ServiceCategory]
    let options: LaunchpadDisplayOptions
    let isConnected: Bool
    let nasStatus: LaunchpadNASStatus
    let groupDefaultExpanded: (ServiceCategory) -> Bool
    @EnvironmentObject private var connection: NASConnectionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DeviceSummaryPanel(device: device, compact: options.compactMetrics, isConnected: isConnected, status: nasStatus, theme: .glassDeck)
            if connection.isConnected { LaunchpadCertificateReminder(device: device) }
            LaunchpadMediaShortcuts()
            if connection.isConnected {
                LaunchpadServiceAlerts(services: services, enabled: options.showServiceStatus)
            } else {
                LaunchpadCertificateReminder(device: device)
            }

            ForEach(categories.filter { !connection.isConnected || $0.isLaunchpadPrimary }) { category in
                let categoryServices = services.filter { $0.category == category }
                if !categoryServices.isEmpty {
                    GlassGroupSection(category: category, services: categoryServices, options: options, initiallyExpanded: groupDefaultExpanded(category))
                }
            }

            if connection.isConnected {
                LaunchpadSecondaryTools(services: services, hiddenServices: hiddenServices,
                                        categories: categories, options: options)
            } else if !hiddenServices.isEmpty {
                OtherDiscoveredServicesDrawer(hiddenServices: hiddenServices)
            }
        }
    }
}

private struct GlassGroupSection: View {
    let category: ServiceCategory
    let services: [LaunchpadService]
    let options: LaunchpadDisplayOptions
    @State private var isExpanded: Bool

    init(category: ServiceCategory, services: [LaunchpadService], options: LaunchpadDisplayOptions, initiallyExpanded: Bool) {
        self.category = category
        self.services = services
        self.options = options
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(LocalizedStringKey(category.titleKey))
                        .font(.subheadline.weight(.medium))
                    Text("\(services.count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 2)

            if isExpanded {
                LaunchpadServiceColumns(spacing: 11) {
                    ForEach(services) { service in
                        GlassServiceRow(service: service, options: options)
                    }
                }
            } else {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded = true
                    }
                } label: {
                    GlassCollapsedGroupRow(category: category, services: services)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct GlassCollapsedGroupRow: View {
    let category: ServiceCategory
    let services: [LaunchpadService]

    var body: some View {
        HStack(spacing: 12) {
            CollapsedCategoryIcon(category: category, size: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(LocalizedStringKey(category.titleKey))
                    .font(.body.weight(.medium))
                CollapsedServiceNames(services: services)
            }
            Spacer()
            Text("\(services.count)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .nastartSurface()
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
    }
}

enum LaunchpadResourceWarning {
    case storageTight
    case memoryPressure
    case cpuPressure
    case certificateExpiring

    var titleKey: String {
        switch self {
        case .storageTight: return "launchpad.warning.storage_tight"
        case .memoryPressure: return "launchpad.warning.memory_pressure"
        case .cpuPressure: return "launchpad.warning.cpu_pressure"
        case .certificateExpiring: return "launchpad.warning.certificate_expiring"
        }
    }

    var symbolName: String {
        switch self {
        case .storageTight: return "internaldrive"
        case .memoryPressure: return "memorychip"
        case .cpuPressure: return "cpu"
        case .certificateExpiring: return "lock.shield"
        }
    }

    static func primary(for device: NASDevice) -> LaunchpadResourceWarning? {
        if device.storageUsed.map({ $0 >= 0.9 }) == true {
            return .storageTight
        }
        if device.memory.map({ $0 >= 0.9 }) == true {
            return .memoryPressure
        }
        if device.cpu.map({ $0 >= 0.9 }) == true {
            return .cpuPressure
        }
        if device.certificateDaysRemaining.map({ $0 <= LaunchpadReminderPolicy.certificateWarningDays }) == true {
            return .certificateExpiring
        }
        return nil
    }
}

private struct GlassServiceRow: View {
    let service: LaunchpadService
    let options: LaunchpadDisplayOptions
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore

    private var displayedStatus: ServiceStatus {
        service.source == .dsm && service.name == "DSM"
            && !dataStore.isDSMReachable && !dataStore.isRestoringConnection
            ? .warning : service.status
    }

    var body: some View {
        NavigationLink {
            ServiceDetailView(service: service)
        } label: {
            HStack(spacing: 14) {
                ServiceIconView(service: service, size: 42)
                VStack(alignment: .leading, spacing: 5) {
                    Text(service.name)
                        .font(connection.isConnected ? .body : .body.weight(.medium))
                        .lineLimit(connection.isConnected ? nil : 1)
                    if options.showSubtitle {
                        Text(LocalizedStringKey(service.detail))
                            .font(.caption)
                            .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : .secondary)
                            .lineLimit(connection.isConnected ? nil : 1)
                    }
                    if connection.isConnected && options.showServiceStatus {
                        ServiceStatusBadge(status: displayedStatus)
                    }
                }
                Spacer()
                if !connection.isConnected && options.showServiceStatus {
                    StatusDot(status: displayedStatus)
                }
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartSurface()
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .stroke(AppTheme.hairline, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.045), radius: 12, y: 6)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                dataStore.setService(service, visibleOnLaunchpad: false)
            } label: {
                Label("launchpad.service.hide", systemImage: "eye.slash")
            }
        }
    }
}

struct ProductLaunchpad: View {
    let device: NASDevice
    let services: [LaunchpadService]
    var hiddenServices: [LaunchpadService] = []
    let categories: [ServiceCategory]
    let options: LaunchpadDisplayOptions
    let isConnected: Bool
    let nasStatus: LaunchpadNASStatus
    let groupDefaultExpanded: (ServiceCategory) -> Bool
    @EnvironmentObject private var connection: NASConnectionStore

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 18) {
            DeviceSummaryPanel(device: device, compact: options.compactMetrics, isConnected: isConnected, status: nasStatus)
            LaunchpadCertificateReminder(device: device)
            LaunchpadMediaShortcuts(compactEntrance: true)
            CleanLaunchpadAttentionHeader(services: services, enabled: options.showServiceStatus)

            ForEach(categories.filter(\.isLaunchpadPrimary)) { category in
                let categoryServices = services.filter { $0.category == category }
                if !categoryServices.isEmpty {
                    ServiceGroupSection(category: category, services: categoryServices, options: options, initiallyExpanded: groupDefaultExpanded(category))
                }
            }

            LaunchpadSecondaryTools(services: services, hiddenServices: hiddenServices,
                                    categories: categories, options: options)
        }
    }
}

private extension ServiceCategory {
    var isLaunchpadPrimary: Bool { self == .favorites || self == .media }
}

private struct LaunchpadCertificateReminder: View {
    let device: NASDevice

    var body: some View {
        if let days = device.certificateDaysRemaining, days <= LaunchpadReminderPolicy.certificateWarningDays {
            NavigationLink {
                DeviceStatusView(device: device)
            } label: {
                CertificateReminderStrip(days: days)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct CleanLaunchpadAttentionHeader: View {
    let services: [LaunchpadService]
    let enabled: Bool
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var showingIssues = false

    private var issues: [LaunchpadService] {
        guard enabled else { return [] }
        return services.filter {
            let status = dataStore.displayedStatus(for: $0)
            return status == .warning || status == .offline
        }
    }

    var body: some View {
        let issues = issues
        if !services.isEmpty {
            HStack(spacing: 8) {
                Text("launchpad.stack.service_groups")
                    .font(.subheadline.weight(.medium))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if !issues.isEmpty {
                    Button {
                        showingIssues = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.circle")
                            Text(issues.count.formatted())
                                .monospacedDigit()
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.accentDeep)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("launchpad.stack.needs_attention \(issues.count)"))
                    .accessibilityIdentifier("launchpad.clean.attention")
                }
            }
            .padding(.horizontal, 2)
            .sheet(isPresented: $showingIssues) {
                NavigationStack {
                    List(issues) { service in
                        NavigationLink {
                            ServiceDetailView(service: service)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(service.name)
                                    .fixedSize(horizontal: false, vertical: true)
                                ServiceStatusBadge(status: dataStore.displayedStatus(for: service))
                            }
                        }
                    }
                    .nastartInlineStackedPageList()
                    .accessibilityIdentifier("launchpad.clean.attention.list")
                    .navigationTitle(Text("launchpad.stack.needs_attention \(issues.count)"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("action.done") { showingIssues = false }
                        }
                    }
                }
            }
        }
    }
}

private struct LaunchpadServiceAlerts: View {
    let services: [LaunchpadService]
    let enabled: Bool
    @EnvironmentObject private var dataStore: AppDataStore

    var body: some View {
        if enabled {
            let issues = services.filter {
                let status = dataStore.displayedStatus(for: $0)
                return status == .warning || status == .offline
            }
            if !issues.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("launchpad.stack.needs_attention \(issues.count)", systemImage: "exclamationmark.circle")
                        .font(.subheadline.weight(.semibold))
                    Text(issues.map(\.name).joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .nastartCard(cornerRadius: AppTheme.cardCornerRadius)
            }
        }
    }
}

private struct LaunchpadSecondaryTools: View {
    let services: [LaunchpadService]
    let hiddenServices: [LaunchpadService]
    let categories: [ServiceCategory]
    let options: LaunchpadDisplayOptions
    @State private var isPresented = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if !hiddenServices.isEmpty || services.contains(where: { !$0.category.isLaunchpadPrimary }) {
            VStack(alignment: .leading) {
                Button {
                    isPresented = true
                } label: {
                    Label("launchpad.secondary_tools.title", systemImage: "square.grid.2x2")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("launchpad.secondary_tools.open")
            }
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            ForEach(categories.filter { !$0.isLaunchpadPrimary }) { category in
                                let categoryServices = services.filter { $0.category == category }
                                if !categoryServices.isEmpty {
                                    ServiceGroupSection(
                                        category: category,
                                        services: categoryServices,
                                        options: options,
                                        initiallyExpanded: true
                                    )
                                }
                            }
                            if !hiddenServices.isEmpty {
                                OtherDiscoveredServicesDrawer(hiddenServices: hiddenServices)
                            }
                        }
                        .nastartArticleContent()
                        .padding(.bottom, 24)
                    }
                    .nastartPageTheme(continuousCanvas: true)
                    .navigationTitle("launchpad.secondary_tools.title")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("关闭") { isPresented = false }
                                .accessibilityIdentifier("launchpad.secondary_tools.close")
                        }
                    }
                }
                .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
            }
        }
    }
}

private struct ServiceGroupSection: View {
    let category: ServiceCategory
    let services: [LaunchpadService]
    let options: LaunchpadDisplayOptions
    @State private var isExpanded: Bool

    init(category: ServiceCategory, services: [LaunchpadService], options: LaunchpadDisplayOptions, initiallyExpanded: Bool) {
        self.category = category
        self.services = services
        self.options = options
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(LocalizedStringKey(category.titleKey))
                        .font(.subheadline.weight(.medium))
                    Text("\(services.count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 2)

            if isExpanded {
                LaunchpadServiceColumns(spacing: 10, lazy: true) {
                    ForEach(services) { service in
                        ServiceListRow(service: service, options: options)
                    }
                }
            } else {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded = true
                    }
                } label: {
                    CollapsedServicePreview(category: category, services: services)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct CollapsedServicePreview: View {
    let category: ServiceCategory
    let services: [LaunchpadService]

    var body: some View {
        HStack(spacing: 10) {
            CollapsedCategoryIcon(category: category, size: 30)
            CollapsedServiceNames(services: services)
            Spacer()
            Text("launchpad.group.collapsed_hint")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(11)
        .nastartCard(cornerRadius: 16)
    }
}

private struct CollapsedCategoryIcon: View {
    let category: ServiceCategory
    let size: CGFloat

    var body: some View {
        Image(systemName: category.symbolName)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(AppTheme.accent)
            .frame(width: size, height: size)
            .background(AppTheme.accent.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct CollapsedServiceNames: View {
    let services: [LaunchpadService]

    var body: some View {
        Text(summary)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
    }

    private var summary: String {
        let visibleNames = services.prefix(2).map(\.name).joined(separator: " · ")
        let remaining = services.count - min(services.count, 2)
        return remaining > 0 ? "\(visibleNames) · +\(remaining)" : visibleNames
    }
}

private struct ServiceListRow: View {
    let service: LaunchpadService
    let options: LaunchpadDisplayOptions
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore

    private var needsDSMLogin: Bool {
        service.source == .dsm && service.name == "DSM"
            && !dataStore.isDSMReachable && !dataStore.isRestoringConnection
    }

    private var displayedStatus: ServiceStatus {
        needsDSMLogin ? .warning : service.status
    }

    var body: some View {
        NavigationLink {
            ServiceDetailView(service: service)
        } label: {
            HStack(alignment: .center, spacing: 13) {
                ServiceIconView(service: service, size: 38)

                VStack(alignment: .leading, spacing: 7) {
                    if connection.isConnected {
                        Text(service.name).font(.body).fixedSize(horizontal: false, vertical: true)
                        if options.showServiceStatus { serviceStatus }
                    } else {
                        HStack(spacing: 8) {
                            Text(service.name)
                                .font(.body.weight(.medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                            if options.showServiceStatus { serviceStatus }
                        }
                    }
                    if options.showSubtitle {
                        Text(LocalizedStringKey(service.detail))
                            .font(.caption)
                            .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : .secondary)
                            .lineLimit(connection.isConnected ? nil : 1)
                    }

                }
                .layoutPriority(1)

                Spacer(minLength: 10)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.tertiary)
                    .padding(.leading, 2)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartCard(cornerRadius: AppTheme.cardCornerRadius)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                dataStore.setService(service, visibleOnLaunchpad: false)
            } label: {
                Label("launchpad.service.hide", systemImage: "eye.slash")
            }
        }
    }

    private var serviceStatus: some View {
        ServiceStatusBadge(status: displayedStatus, titleKey: needsDSMLogin ? "service.dsm.login_required" : nil)
    }
}

private struct ServiceStatusBadge: View {
    let status: ServiceStatus
    var titleKey: String? = nil
    @EnvironmentObject private var connection: NASConnectionStore

    var body: some View {
        if connection.isConnected {
            label
                .font(.subheadline)
                .foregroundStyle(DeviceInformationStyle.note)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            label
                .font(.caption2.weight(.medium))
                .lineLimit(1)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .nastartSurface()
                .clipShape(Capsule())
        }
    }

    private var label: some View {
        HStack(spacing: 4) {
            StatusDot(status: status).accessibilityHidden(true)
            Text(LocalizedStringKey(titleKey ?? status.titleKey))
        }
    }
}

/// Uses the same live File Station root and media router as the Device/service pages.
struct LaunchpadMediaShortcuts: View {
    var compactEntrance = false
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore
    @EnvironmentObject private var router: MediaLibraryRouter
    private var libraries: [LaunchpadService] {
        dataStore.uniqueLaunchpadServices(dataStore.services.filter { $0.isJellyfin && !$0.isDeveloperConsole })
    }
    var body: some View {
        NavigationLink {
            networkMediaLibraryView(nas: networkNASContext, appearance: networkAppearance, services: networkServicesContext,
                destinations: NetworkMediaDestinations(files: AnyView(fileDestination),
                    media: AnyView(LaunchpadMediaDestinations(libraries: libraries + dataStore.uniqueLaunchpadServices(
                        dataStore.services.filter { $0.isEmby || $0.isSubsonic || $0.isPlex }))),
                    audioStation: AnyView(AudioStationLibraryView()),
                    audioStationSubtitle: AudioStationPassthroughPreferences.load().deliveryMode.title + " · 音乐库",
                    playback: { source, close in
                        AnyView(NetworkLibraryPlayerPresentation(source: source, close: close))
                    }, credits: networkCreditsContext, resumeSeconds: { id in
                        LocalPlaybackResumeStore.shared.entry(for: "network-file:" + id)?.positionSeconds
                    }))
                .id(connection.dsmSession?.authenticationGeneration)
                .task {
                    DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                        messageKey: "diagnostics.network_media.credits_context", details: networkCreditsEvidence)
                }
        } label: {
            if compactEntrance {
                HStack(spacing: AppTheme.informationRowGap) {
                    NastartIconRowLabel("存储与媒体", symbol: "externaldrive.badge.wifi")
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.forward")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, MediaInformationPageLayout.rowInset)
                .padding(.vertical, 10)
                .frame(minHeight: 48)
                .nastartSurface()
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
                .contentShape(Rectangle())
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "externaldrive.badge.wifi")
                        .font(.system(size: 20, weight: .semibold)).foregroundStyle(AppTheme.accent)
                        .frame(width: 42, height: 42)
                        .background(AppTheme.accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("存储与媒体").font(.headline)
                        Text("浏览文件 · 整理媒体库").font(connection.isConnected ? .subheadline : .caption)
                            .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : .secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16)
                    .nastartCard(cornerRadius: AppTheme.cardCornerRadius)
            }
        }.buttonStyle(.plain).accessibilityIdentifier("launchpad.open.networkLibrary")
    }
    @ViewBuilder private var fileDestination: some View {
        if connection.dsmSession != nil {
            FileBrowserView(titleKey: "devices.resource.files", items: dataStore.files, folderPath: "/")
        } else { DSMConnectionFlowView(isRecovery: true, showsCancelButton: false, onConnected: {}) }
    }
    private var networkCreditsEvidence: [String: String] {
        let endpoints = libraries.flatMap { JellyfinSessionEndpointPolicy.configuredEndpoints(for: $0, dsmBaseURL: connection.dsmSession?.baseURL) }
        let saved = endpoints.compactMap { KeychainStore.shared.loadJellyfinSession(endpoint: $0) }
        let consistent = saved.first.map { first in saved.allSatisfy { $0.userID == first.userID && $0.accessToken == first.accessToken } } ?? false
        return ["serviceCount": String(libraries.count), "endpointCount": String(endpoints.count),
                "savedLoginCount": String(saved.count), "consistentLogin": String(consistent),
                "adapterAvailable": String(networkCreditsContext != nil)]
    }
    private var networkCreditsContext: NetworkMediaCreditsContext? {
        let generation = connection.dsmSession?.authenticationGeneration
        // Use the same ordered, endpoint-scoped restoration as the Jellyfin
        // entry. Separate logins legitimately have different tokens. Never
        // copy the selected token to an alternate route or guess across services.
        guard libraries.count == 1, let service = libraries.first else { return nil }
        let endpoints = JellyfinSessionEndpointPolicy.candidates(from:
            JellyfinSessionEndpointPolicy.configuredEndpoints(for: service, dsmBaseURL: connection.dsmSession?.baseURL))
        let candidates = endpoints.compactMap { endpoint -> (URL, StoredJellyfinSession)? in
            guard let saved = KeychainStore.shared.loadJellyfinSession(endpoint: endpoint),
                  !saved.accessToken.isEmpty, !saved.userID.isEmpty else { return nil }
            return (endpoint, saved)
        }
        guard let (endpoint, saved) = candidates.first else { return nil }
        let certificate = ServiceCertificatePolicy.allowsBypass(for: endpoint, session: connection.dsmSession)
            ? CertificatePinStore.shared.trustedCertificateData(host: endpoint.host, port: endpoint.port) : nil
        guard let source = try? JellyfinCreditsSource(endpoint: endpoint, userID: saved.userID, token: saved.accessToken, trustedCertificate: certificate) else { return nil }
        return NetworkMediaCreditsContext(source: source) {
            guard connection.dsmSession?.authenticationGeneration == generation,
                  let current = KeychainStore.shared.loadJellyfinSession(endpoint: endpoint) else { return false }
            return current.userID == saved.userID && current.accessToken == saved.accessToken
        }
    }
    private var networkServicesContext: NetworkMediaServicesContext {
        let session = connection.dsmSession
        let matches = dataStore.serviceInventoryMatches(session)
        let inventory: MediaServiceInventory = !matches ? .unavailable : (!dataStore.isDSMReachable ? .cached : (dataStore.serviceInventoryIsComplete ? .available : .partial))
        let services = matches ? dataStore.services : dataStore.services.filter { $0.source == .manual }
        let candidates = services.compactMap { service -> MediaServiceCandidate? in
            guard let product = MediaServiceProduct.hint(name: service.name, detail: service.detail) else { return nil }
            let endpoints: [URL]
            if product == .jellyfin {
                endpoints = JellyfinSessionEndpointPolicy.candidates(from:
                    JellyfinSessionEndpointPolicy.configuredEndpoints(for: service, dsmBaseURL: session?.baseURL, session: session))
            } else if product == .emby {
                endpoints = [ServiceEndpointOverrides.load(service: service, session: session, agentConnection: connection.agentConnection),
                    service.preferredEndpoint(for: session?.baseURL), service.endpoint, service.alternateEndpoint]
                    .compactMap { $0 }.flatMap { EmbyClient.endpoints(startingAt: $0) }
            } else if [.navidrome, .subsonic, .plex].contains(product) {
                endpoints = [ServiceEndpointOverrides.load(service: service, session: session, agentConnection: connection.agentConnection),
                    service.preferredEndpoint(for: session?.baseURL), service.endpoint, service.alternateEndpoint]
                    .compactMap { $0 }
            } else {
                endpoints = [service.endpoint, service.alternateEndpoint].compactMap { $0 }
            }
            let saved: [URL]
            if product == .jellyfin {
                saved = endpoints.filter { endpoint in
                    guard (try? MediaServiceEndpoint(endpoint)) != nil, let value = KeychainStore.shared.loadJellyfinSession(endpoint: endpoint) else { return false }
                    return !value.accessToken.isEmpty && !value.userID.isEmpty
                }
            } else if product == .emby {
                saved = endpoints.filter { (try? KeychainStore.shared.loadEmbySession(endpoint: $0)) != nil }
            } else if [.navidrome, .subsonic].contains(product) {
                saved = endpoints.filter { KeychainStore.shared.hasSubsonicSession(endpoint: $0) }
            } else if product == .plex {
                saved = endpoints.filter { KeychainStore.shared.hasPlexServerSession(endpoint: $0) }
            } else {
                saved = []
            }
            // A web-health result does not establish whether a container is running.
            return MediaServiceCandidate(id: service.id.uuidString, name: service.name, hint: product,
                running: nil, endpoints: saved + endpoints, savedLoginEndpoints: saved)
        }
        var trusted: [URL: Data] = [:]
        for endpoint in candidates.flatMap(\.endpoints).map(\.url) where ServiceCertificatePolicy.allowsBypass(for: endpoint, session: session) {
            if let data = CertificatePinStore.shared.trustedCertificateData(host: endpoint.host, port: endpoint.port) { trusted[endpoint] = data }
        }
        return NetworkMediaServicesContext(candidates: candidates, inventory: inventory, transport: PublicMediaServiceHTTP(trustedCertificates: trusted), savedLoginAvailable: { id, endpoint in
            guard connection.dsmSession?.authenticationGeneration == session?.authenticationGeneration,
                  let candidate = candidates.first(where: { $0.id == id }) else { return false }
            if candidate.hint == .emby {
                return candidate.endpoints.contains { MediaServiceEndpoint.matches($0.url, endpoint) }
                    && (try? KeychainStore.shared.loadEmbySession(endpoint: endpoint)) != nil
            }
            if [.navidrome, .subsonic].contains(candidate.hint) {
                return candidate.endpoints.contains { MediaServiceEndpoint.matches($0.url, endpoint) }
                    && KeychainStore.shared.hasSubsonicSession(endpoint: endpoint)
            }
            if candidate.hint == .plex {
                return candidate.endpoints.contains { MediaServiceEndpoint.matches($0.url, endpoint) }
                    && KeychainStore.shared.hasPlexServerSession(endpoint: endpoint)
            }
            guard candidate.hint == .jellyfin else { return false }
            return candidates.filter { $0.hint == .jellyfin }.flatMap(\.endpoints).map(\.url).contains { configured in
                guard MediaServiceEndpoint.matches(configured, endpoint), let saved = KeychainStore.shared.loadJellyfinSession(endpoint: configured) else { return false }
                return !saved.accessToken.isEmpty && !saved.userID.isEmpty
            }
        }, reloadInventory: {
            guard let session, connection.dsmSession?.authenticationGeneration == session.authenticationGeneration else { return nil }
            let completed = await dataStore.refreshDSM(session: session, useAgent: connection.usesAgent)
            guard !Task.isCancelled, connection.dsmSession?.authenticationGeneration == session.authenticationGeneration else { return nil }
            let current = networkServicesContext
            return completed ? current : current.withInventory(.cached)
        }) { id, requestedEndpoint in
            guard connection.dsmSession?.authenticationGeneration == session?.authenticationGeneration,
                  let service = services.first(where: { $0.id.uuidString == id }),
                  let candidate = candidates.first(where: { $0.id == id }),
                  let key = try? MediaServiceEndpoint(requestedEndpoint), candidate.endpoints.contains(key) else { return nil }
            if candidate.hint == .audioStation {
                return AnyView(AudioStationLibraryView(
                    initialServer: requestedEndpoint,
                    allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(for: requestedEndpoint, session: session)
                ))
            }
            if candidate.hint == .emby {
                return AnyView(EmbyLibraryView(title: service.name, endpoint: requestedEndpoint,
                    acceptsPinnedCertificate: ServiceCertificatePolicy.allowsBypass(for: requestedEndpoint, session: session))
                    .id(requestedEndpoint))
            }
            if [.navidrome, .subsonic].contains(candidate.hint) {
                return AnyView(NavidromeLibraryView(
                    title: service.name,
                    endpoint: requestedEndpoint,
                    allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(for: requestedEndpoint, session: session),
                    dsmSession: session
                ).id(requestedEndpoint))
            }
            if candidate.hint == .plex {
                return AnyView(PlexLibraryView(
                    title: service.name,
                    endpoint: requestedEndpoint,
                    allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(for: requestedEndpoint, session: session),
                    dsmSession: session
                ).id(requestedEndpoint))
            }
            guard MediaServiceProduct.hint(name: service.name, detail: service.detail) == .jellyfin else { return nil }
            let exact = candidates.filter { $0.hint == .jellyfin }.flatMap(\.endpoints).map(\.url)
                .filter { MediaServiceEndpoint.matches($0, requestedEndpoint) }
            let endpoint = exact.first(where: { KeychainStore.shared.loadJellyfinSession(endpoint: $0) != nil }) ?? requestedEndpoint
            return AnyView(JellyfinLibraryView(service: service, endpoint: endpoint,
                allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(for: endpoint, session: session),
                dsmSession: session, dsmSharedFolderPaths: dataStore.files.filter { $0.isFolder }.map(\.path),
                fallbackEndpoints: candidate.endpoints.map(\.url), connectionStore: connection))
        }
    }
    private var networkAppearance: NetworkMediaAppearance {
        NetworkMediaAppearance(accent: AppTheme.accent, background: AnyView(NastartThemeBackground()),
            surface: AnyView(NastartSurfaceBackground()),
            commandStyle: entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .commandCenter)
    }
    private var networkNASContext: NetworkNASContext? {
        guard let session = connection.dsmSession else { return nil }
        return NetworkNASContext(name: connection.connectedDevice?.name ?? String(localized: "当前 NAS"), address: session.baseURL.absoluteString,
                                 account: session.account) {
            guard connection.dsmSession?.authenticationGeneration == session.authenticationGeneration else { throw NetworkMediaError.fileStationUnavailable }
            return try FileStationSource(address: session.baseURL.absoluteString, sid: session.fileStationSID ?? session.sid,
                                         allowsSelfSignedCertificates: session.allowsSelfSignedCertificates) {
                try await MainActor.run {
                    guard let current = connection.dsmSession,
                          current.authenticationGeneration == session.authenticationGeneration,
                          current.fileStationGeneration == session.fileStationGeneration,
                          current.baseURL == session.baseURL else { throw NetworkMediaError.fileStationUnavailable }
                }
            }
        }
    }
}

/// Network-library originals use the same retained UIKit presentation as
/// device files and Jellyfin, including dismissal, orientation and PiP.
private struct NetworkLibraryPlayerPresentation: View {
    let source: NetworkMediaPlaybackSource
    let close: () -> Void
    @State private var request: GreenfieldPlaybackLaunchRequest?
    @State private var didPresent = false
    @State private var preparationFailed = false
    var body: some View {
        Color.black.ignoresSafeArea()
            .overlay {
                if !didPresent {
                    VStack(spacing: 16) {
                        if preparationFailed {
                            Text(source.playbackFailureMessage ?? String(localized: "无法准备此文件，请检查连接或重新整理媒体库。"))
                                .multilineTextAlignment(.center)
                        } else {
                            ProgressView("正在准备播放")
                        }
                        Button(action: close) {
                            Text(preparationFailed ? LocalizedStringKey("返回") : LocalizedStringKey("取消"))
                        }
                        .accessibilityIdentifier("network.player.close")
                    }
                    .padding().foregroundStyle(.white)
                }
            }
            .greenfieldPlaybackCover(item: $request)
            .task {
                guard !didPresent else { return }
                let requestedAt = Date()
                let traceID = String(UUID().uuidString.prefix(8))
                let lease: PlaybackProxyRouteLease
                let transport: String
                do {
                    try Task.checkCancellation()
                    switch source.transport {
                    case .reader(let reader):
                        do {
                            let url = try await AuthenticatedMediaStreamProxy.shared.registerNetworkReader(
                                reader, originURL: source.originURL, playbackTraceID: traceID)
                            lease = PlaybackProxyRouteLease(url: url)
                            transport = "sharedReader"
                        } catch {
                            try Task.checkCancellation()
                            if error is CancellationError || (error as? URLError)?.code == .cancelled { return }
                            // Start the old local listener only if registration
                            // failed, before any decoder read could have started.
                            let bridge = WebDAVPlaybackSession(reader: reader)
                            let url = try await bridge.start()
                            lease = PlaybackProxyRouteLease(url: url) { bridge.stop() }
                            transport = "bridgeFallback"
                        }
                    case .bridge(let url):
                        lease = PlaybackProxyRouteLease(url: url) { }
                        transport = "bridge"
                    }
                } catch {
                    guard !Task.isCancelled, !(error is CancellationError),
                          (error as? URLError)?.code != .cancelled else { return }
                    preparationFailed = true
                    return
                }
                let isDiscImage = source.fileExtension.caseInsensitiveCompare("iso") == .orderedSame
                let finalLease: PlaybackProxyRouteLease
                let finalExtension: String
                let byteLength: Int64?
                if isDiscImage {
                    do {
                        let iso = try await ISOPlaybackAdapter.prepare(
                            sourceURL: lease.url,
                            allowsSelfSignedCertificates: false
                        )
                        finalLease = PlaybackProxyRouteLease(url: iso.playbackURL) {
                            ISOPlaybackAdapter.release(iso.playbackURL)
                            withExtendedLifetime(lease) {}
                        }
                        finalExtension = iso.fileExtension
                        byteLength = iso.byteCount
                    } catch {
                        guard !Task.isCancelled, !(error is CancellationError),
                              (error as? URLError)?.code != .cancelled else { return }
                        preparationFailed = true
                        return
                    }
                } else {
                    finalLease = lease
                    finalExtension = source.fileExtension
                    byteLength = source.byteCount
                }
                // A late registration is released here if the view was closed
                // or another task already delivered the request.
                guard !Task.isCancelled, !didPresent else { return }
                didPresent = true
                DiagnosticLogStore.shared.record(transport == "bridgeFallback" ? .warning : .info,
                    categoryKey: "diagnostics.category.media", messageKey: "diagnostics.network_media.playback_proxy",
                    details: ["playbackTraceID": traceID, "route": transport,
                              "sourceScheme": source.originURL.scheme ?? "unknown",
                              "pathExtension": finalExtension])
                PlayerOrientationController.prepareForPresentation(.landscape)
                request = MediaPlaybackRequest(requestedAt: requestedAt, url: finalLease.url,
                    title: source.title, networkSource: source, contentKind: isDiscImage ? .discImage : .video,
                    fileExtensionOverride: finalExtension,
                    initialPosition: source.startsFromBeginning ? 0 : nil,
                    byteLength: byteLength, playbackTraceID: traceID)
                    .greenfieldPlaybackLaunchRequest(proxyRouteLease: finalLease)
            }
            .onChange(of: request?.id) { value in
                if didPresent && value == nil { close() }
            }
    }
}

private struct LaunchpadMediaShortcutLabel: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let symbol: String
    var statistic: String? = nil
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(.primary)
                Text(statistic ?? NSLocalizedString("launchpad.media.count.unavailable", comment: ""))
                    .font(.caption2).foregroundStyle(.secondary)
            }.lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 100, maxWidth: .infinity, minHeight: 40, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .nastartCard(cornerRadius: 10)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(subtitle))
    }
}

private struct LaunchpadMediaDestinations: View {
    let libraries: [LaunchpadService]
    @EnvironmentObject private var router: MediaLibraryRouter
    @State private var newLibraryName = "Jellyfin"
    @State private var addLibrary = false
    var body: some View {
        List {
            Section {
                ForEach(libraries) { service in
                    Button { router.open(service) } label: {
                        Label(service.name, systemImage: "play.rectangle")
                    }
                }
                if libraries.isEmpty {
                    Text("launchpad.media.library.empty").foregroundStyle(DeviceInformationStyle.note)
                }
                Menu {
                    Button("Jellyfin") { newLibraryName = "Jellyfin"; addLibrary = true }
                    Button("Emby") { newLibraryName = "Emby"; addLibrary = true }
                    Button("Plex") { newLibraryName = "Plex"; addLibrary = true }
                    Button("Navidrome") { newLibraryName = "Navidrome"; addLibrary = true }
                    Button("Subsonic") { newLibraryName = "Subsonic"; addLibrary = true }
                } label: {
                    Label("launchpad.media.library.add", systemImage: "plus.circle")
                }
            }.nastartListSection()
        }.nastartInlineStackedPageList()
            .navigationTitle("launchpad.media.library").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $addLibrary) {
                NavigationStack { ManualServiceEditorView(initialName: newLibraryName, initialCategory: .media) }
            }
    }
}

/// Anti-omission collapsible drawer exposing backend, stopped, or unrecognized
/// containers and packages directly below the Launchpad so no service vanishes silently.
private struct OtherDiscoveredServicesDrawer: View {
    let hiddenServices: [LaunchpadService]
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var expanded = false

    private var sortedServices: [LaunchpadService] {
        LaunchpadDefaultVisibilityPolicy.sortedHiddenServices(
            hiddenServices,
            overrides: dataStore.serviceVisibilityOverrides
        )
    }

    private var manuallyHiddenCount: Int {
        hiddenServices.filter {
            LaunchpadDefaultVisibilityPolicy.isManuallyHidden($0, overrides: dataStore.serviceVisibilityOverrides)
        }.count
    }

    private var drawerSubtitle: String {
        if manuallyHiddenCount > 0 {
            return String.localizedStringWithFormat(
                NSLocalizedString("launchpad.other_services.subtitle_with_manual", comment: ""),
                manuallyHiddenCount,
                max(0, hiddenServices.count - manuallyHiddenCount)
            )
        }
        return String.localizedStringWithFormat(
            NSLocalizedString("launchpad.other_services.subtitle", comment: ""),
            hiddenServices.count
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "tray.full")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("launchpad.other_services.title")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("(\(hiddenServices.count))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Text(drawerSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .nastartCard(cornerRadius: AppTheme.cardCornerRadius)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(spacing: 8) {
                    ForEach(sortedServices) { service in
                        HStack(spacing: 12) {
                            NavigationLink {
                                ServiceDetailView(service: service)
                            } label: {
                                HStack(spacing: 12) {
                                    ServiceIconView(service: service, size: 34)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(service.name)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            StatusDot(status: dataStore.displayedStatus(for: service))
                                        }
                                        HStack(spacing: 6) {
                                            Text(LocalizedStringKey(service.sourceTitleKey))
                                            Text("·")
                                            Text(LocalizedStringKey(
                                                LaunchpadDefaultVisibilityPolicy.reason(for: service).titleKey
                                            ))
                                            if LaunchpadDefaultVisibilityPolicy.isManuallyHidden(service, overrides: dataStore.serviceVisibilityOverrides) {
                                                Text("·")
                                                Text("launchpad.visibility.manually_hidden_badge")
                                                    .foregroundStyle(AppTheme.accent)
                                            }
                                        }
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                dataStore.setService(service, visibleOnLaunchpad: true)
                            } label: {
                                Text("launchpad.other_services.pin")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(AppTheme.accent.opacity(0.12), in: Capsule())
                                    .foregroundStyle(AppTheme.accent)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .nastartCard(cornerRadius: 14)
                    }
                }
            }
        }
    }
}
