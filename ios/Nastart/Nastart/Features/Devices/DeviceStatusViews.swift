import NetworkMedia
import SwiftUI
import UIKit

enum DeviceInformationStyle {
    static let note = MediaReadableInk.secondary
}

struct DeviceStatusView: View {
    let device: NASDevice
    var showsUtilization = false
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore

    private var reachabilityValueKey: LocalizedStringKey {
        if dataStore.isRestoringConnection {
            return "devices.diagnosis.checking"
        }
        let reachable = dataStore.isDSMReachable
            || (device.mode == .agentOnly && dataStore.agentHealth?.state == .connected)
        return reachable ? "devices.diagnosis.good" : "devices.diagnosis.unreachable"
    }

    private var reachabilitySymbol: String {
        if dataStore.isRestoringConnection {
            return "arrow.triangle.2.circlepath.circle"
        }
        let reachable = dataStore.isDSMReachable
            || (device.mode == .agentOnly && dataStore.agentHealth?.state == .connected)
        return reachable ? "checkmark.circle" : "exclamationmark.triangle"
    }

    private var certificateValueKey: LocalizedStringKey {
        guard let days = device.certificateDaysRemaining else {
            return device.certificate == nil ? "status.unknown" : "devices.diagnosis.good"
        }
        return days <= 30 ? "devices.diagnosis.watch" : "devices.diagnosis.good"
    }

    private var agentValueKey: LocalizedStringKey {
        guard connectionStore.usesAgent || device.mode == .dsmWithAgent || device.mode == .agentOnly else {
            return "state.not_connected"
        }
        switch dataStore.agentHealth?.state {
        case .connected: return "devices.diagnosis.good"
        case .stale: return "devices.agent.state.stale"
        case .failed: return "devices.agent.state.failed"
        case nil: return "devices.diagnosis.watch"
        }
    }

    private var reachabilityColor: Color {
        if dataStore.isRestoringConnection { return AppTheme.secondaryInk }
        let reachable = dataStore.isDSMReachable
            || (device.mode == .agentOnly && dataStore.agentHealth?.state == .connected)
        return reachable ? AppTheme.statusHealthy : AppTheme.statusDanger
    }

    private var certificateColor: Color {
        guard let days = device.certificateDaysRemaining else {
            return device.certificate == nil ? AppTheme.secondaryInk : AppTheme.statusHealthy
        }
        if days < 0 { return AppTheme.statusDanger }
        return days <= 30 ? AppTheme.statusWarning : AppTheme.statusHealthy
    }

    private var agentColor: Color {
        guard connectionStore.usesAgent || device.mode == .dsmWithAgent || device.mode == .agentOnly else {
            return AppTheme.secondaryInk
        }
        switch dataStore.agentHealth?.state {
        case .connected: return AppTheme.statusHealthy
        case .stale: return AppTheme.statusWarning
        case .failed: return AppTheme.statusDanger
        case nil: return AppTheme.statusWarning
        }
    }

    var body: some View {
        List {
            if showsUtilization {
                Section {
                    DeviceDetailValue("metric.cpu", symbol: "cpu", value: devicePercentText(device.cpu))
                    DeviceDetailValue("metric.memory_ram", symbol: "memorychip", value: devicePercentText(device.memory))
                    DeviceDetailValue("metric.storage_disk", symbol: "internaldrive", value: devicePercentText(device.storageUsed))
                }.nastartListSection()
            }
            Section {
                NastartIconValueRow("devices.detail.name", symbol: "desktopcomputer", value: device.name)
                if let model = device.model {
                    NastartIconValueRow("devices.detail.model", symbol: "cpu", value: model)
                }
                if let dsmVersion = device.dsmVersion {
                    NastartIconValueRow("devices.detail.dsm_version", symbol: "gearshape.2", value: dsmVersion)
                }
                NastartIconValueRow("metric.uptime", symbol: "clock", value: device.uptimeText)
                NastartIconValueRow("devices.detail.mode", symbol: "link", value: deviceConnectionText(device.mode))
                NastartIconValueRow("devices.detail.certificate", symbol: "checkmark.seal", value: certificateDaysText(device.certificateDaysRemaining))
                if let temperature = device.temperatureText {
                    NastartIconValueRow("devices.status.temperature", symbol: "thermometer.medium", value: temperature)
                }
                NastartIconValueRow("devices.security.ssh", symbol: "terminal", value: sshStatusText(device.sshStatus))
            } header: {
                NastartSectionHeader40(title: "devices.detail.status", isFirstSection: !showsUtilization)
            }.nastartListSection()

            Section {
                NastartIconValueRow("metric.memory_ram", symbol: "memorychip", value: device.memoryDisplayText)
                NastartIconValueRow("metric.storage_disk", symbol: "internaldrive", value: device.storageDisplayText)
                NastartIconValueRow("devices.status.storage_free", symbol: "externaldrive", value: device.storageFreeText)
            } header: {
                NastartSectionHeader40(title: "devices.status.capacity")
            }.nastartListSection()

            Section {
                DiagnosisRow(
                    titleKey: "devices.diagnosis.reachable",
                    valueKey: reachabilityValueKey,
                    symbol: reachabilitySymbol,
                    statusColor: reachabilityColor
                )
                DiagnosisRow(
                    titleKey: "devices.diagnosis.certificate",
                    valueKey: certificateValueKey,
                    symbol: "lock.shield",
                    statusColor: certificateColor
                )
                DiagnosisRow(
                    titleKey: "devices.diagnosis.agent",
                    valueKey: agentValueKey,
                    symbol: "antenna.radiowaves.left.and.right",
                    statusColor: agentColor
                )
            } header: {
                NastartSectionHeader40(title: "devices.status.diagnosis")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle(device.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private func devicePercentText(_ value: Double?) -> String {
    guard let value else { return "-" }
    return "\(Int((value * 100).rounded()))%"
}

private func containerPercentText(_ value: Double?) -> String {
    guard let value else { return "-" }
    let percentage = value * 100
    if percentage > 0, percentage < 10 {
        return String(format: "%.1f%%", percentage)
    }
    return "\(Int(percentage.rounded()))%"
}

func certificateDaysText(_ days: Int?) -> String {
    guard let days else { return "-" }
    return String(format: NSLocalizedString("devices.cert.days_remaining %lld", comment: ""), days)
}

private func deviceConnectionText(_ mode: ConnectionMode) -> String {
    switch mode {
    case .dsmOnly: return "DSM"
    case .dsmWithAgent: return "DSM + Agent"
    case .agentOnly: return "Agent"
    case .manualOnly: return "-"
    }
}

func sshStatusText(_ status: NASSSHStatus) -> String {
    switch status {
    case .enabled: return NSLocalizedString("state.on", comment: "")
    case .disabled: return NSLocalizedString("state.off", comment: "")
    case .unavailable: return NSLocalizedString("status.unknown", comment: "")
    }
}

private struct DiagnosisRow: View {
    let titleKey: LocalizedStringKey
    let valueKey: LocalizedStringKey
    let symbol: String
    var statusColor: Color = AppTheme.secondaryInk

    var body: some View {
        NastartIconValueRow(titleKey, symbol: symbol) {
            NastartStatusLabel(titleKey: valueKey, color: statusColor)
        }
    }
}

struct DockerContainersView: View {
    let containers: [DockerContainer]
    @State private var selectedID: UUID?
    @State private var selectedIndex: Int?
    @State private var showingCompactDetail = false
    @State private var returnFocusID: UUID?
    @State private var openedWithKeyboardFocus = false
    @State private var listIsVisible = false
    @FocusState private var keyboardContainer: UUID?
    @AccessibilityFocusState(for: .voiceOver) private var focusedContainer: UUID?

    private var selected: DockerContainer? { containers.first { $0.id == selectedID } }

    private var compactDetailPresentation: Binding<Bool> {
        Binding(
            get: { showingCompactDetail },
            set: { presented in
                guard showingCompactDetail != presented else { return }
                showingCompactDetail = presented
                if !presented { clearSelection() }
            }
        )
    }

    var body: some View {
        NastartStackedPage { leadingWidth in
            HStack(alignment: .top, spacing: MediaInformationPageLayout.stackedColumnSpacing) {
                // Keep the same list and column width when a detail opens or closes.
                containerList(inline: leadingWidth != nil)
                    .frame(width: leadingWidth.map { max(360, $0) })
                    .onAppear { listIsVisible = true }
                    .onDisappear { listIsVisible = false }
                if leadingWidth != nil {
                    if let selected, !showingCompactDetail {
                        DockerContainerDetailView(container: selected, onClose: clearSelection)
                            .id(selected.id)
                            .frame(maxWidth: 620)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if !containers.isEmpty {
                        Text("devices.container.select")
                            .font(.subheadline)
                            .foregroundStyle(DeviceInformationStyle.note)
                            .padding(20)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .onChange(of: leadingWidth != nil) { hasColumns in
                if selected != nil { showingCompactDetail = !hasColumns }
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationDestination(isPresented: compactDetailPresentation) {
            if let selected {
                NastartStackedPage { leadingWidth in
                    DockerContainerDetailView(container: selected)
                        .onChange(of: leadingWidth != nil) { hasColumns in
                            // The list behind this destination may not receive a layout pass.
                            if hasColumns { showingCompactDetail = false }
                        }
                }
            }
        }
        .onChange(of: containers.map(\.id)) { ids in
            guard let selectedID else { return }
            if let index = ids.firstIndex(of: selectedID) {
                selectedIndex = index
            } else {
                let adjacentID = ids.isEmpty ? nil : ids[min(selectedIndex ?? 0, ids.count - 1)]
                clearSelection()
                returnFocusID = adjacentID
                showingCompactDetail = false
            }
        }
        .task(id: listIsVisible ? returnFocusID : nil) {
            guard listIsVisible, let returnFocusID else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            focusedContainer = returnFocusID
            if openedWithKeyboardFocus { keyboardContainer = returnFocusID }
            self.returnFocusID = nil
        }
        .navigationTitle("devices.resource.containers")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func containerList(inline: Bool) -> some View {
        List {
            Section {
                if containers.isEmpty {
                    NastartEmptyStateCard(
                        symbol: "shippingbox",
                        title: "devices.containers.empty",
                        message: "devices.containers.empty_hint"
                    )
                } else {
                    ForEach(containers) { container in
                        Button {
                            returnFocusID = nil
                            openedWithKeyboardFocus = keyboardContainer == container.id
                            selectedID = container.id
                            selectedIndex = containers.firstIndex { $0.id == container.id }
                            showingCompactDetail = !inline
                        } label: {
                            HStack(spacing: 8) {
                                DockerContainerRow(container: container, showsMemory: true)
                                Image(systemName: selectedID == container.id ? "checkmark" : "chevron.forward")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DeviceInformationStyle.note)
                                    .frame(width: 20)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .focused($keyboardContainer, equals: container.id)
                        .accessibilityFocused($focusedContainer, equals: container.id)
                        .accessibilityAddTraits(selectedID == container.id ? .isSelected : [])
                        .accessibilityIdentifier("devices.containers.item." + container.name)
                    }
                }
            }.nastartListSection()
        }
        .nastartListTopMargin()
        .nastartPageList()
        .nastartStackedRoot()
    }

    private func clearSelection() {
        let source = selected?.id
        selectedID = nil
        selectedIndex = nil
        if let source { returnFocusID = source }
    }
}

private enum ServiceResourceSort: String, CaseIterable, Identifiable {
    case cpu
    case memory

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .cpu: return "metric.cpu"
        case .memory: return "metric.memory"
        }
    }
}

struct ServiceResourcesView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @State private var sort: ServiceResourceSort = .memory

    var body: some View {
        List {
            Section {
                MetricPillRow(metrics: [
                    MetricPillSpec(
                        "metric.cpu",
                        value: devicePercentText(dataStore.device.cpu),
                        progress: dataStore.device.cpu
                    ),
                    MetricPillSpec(
                        "metric.memory",
                        value: devicePercentText(dataStore.device.memory),
                        progress: dataStore.device.memory
                    )
                ])

                LabeledContent(
                    "devices.resources.running",
                    value: "\(runningContainers.count)"
                )
            } header: {
                NastartSectionHeader40(title: "devices.resources.system", isFirstSection: true)
            }.nastartListSection()

            Section {
                Picker("devices.resources.sort", selection: $sort) {
                    ForEach(ServiceResourceSort.allCases) { option in
                        Text(option.titleKey).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }.nastartListSection()

            Section {
                if sortedContainers.isEmpty {
                    NastartEmptyStateCard(
                        symbol: "chart.bar.xaxis",
                        title: "devices.resources.empty",
                        message: "devices.resources.footer"
                    )
                } else {
                    ForEach(sortedContainers) { container in
                        ServiceResourceRow(container: container, sort: sort)
                    }
                }
            } header: {
                NastartSectionHeader40(title: "devices.resources.services")
            } footer: {
                if !sortedContainers.isEmpty {
                    Text("devices.resources.footer")
                }
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("devices.resource.services")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            guard let session = connectionStore.dsmSession else { return }
            await dataStore.refreshDSM(
                session: session,
                useAgent: connectionStore.usesAgent
            )
        }
    }

    private var runningContainers: [DockerContainer] {
        dataStore.containers.filter { $0.status == .online }
    }

    private var sortedContainers: [DockerContainer] {
        runningContainers.sorted { lhs, rhs in
            switch sort {
            case .cpu:
                if lhs.cpu != rhs.cpu {
                    return (lhs.cpu ?? -1) > (rhs.cpu ?? -1)
                }
            case .memory:
                if lhs.memoryPercent != rhs.memoryPercent {
                    return (lhs.memoryPercent ?? -1) > (rhs.memoryPercent ?? -1)
                }
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
}

private struct ServiceResourceRow: View {
    let container: DockerContainer
    let sort: ServiceResourceSort

    var body: some View {
        HStack(spacing: 12) {
            ContainerServiceIcon(name: container.name, size: 36)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(container.name)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    StatusDot(status: container.status)
                }
                Text(secondaryMetricText)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(primaryMetricText)
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                Text(primaryMetricLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(DeviceInformationStyle.note)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
        }
        .padding(.vertical, 3)
    }

    private var primaryMetricText: String {
        switch sort {
        case .cpu:
            return containerPercentText(container.cpu)
        case .memory:
            return containerPercentText(container.memoryPercent)
        }
    }

    private var primaryMetricLabel: String {
        switch sort {
        case .cpu:
            return NSLocalizedString("metric.cpu", comment: "")
        case .memory:
            return NSLocalizedString("devices.container.memory_percent", comment: "")
        }
    }

    private var secondaryMetricText: String {
        guard container.memoryText != "-" else {
            return NSLocalizedString("devices.container.runtime_memory_unavailable", comment: "")
        }
        return String.localizedStringWithFormat(
            NSLocalizedString("devices.container.runtime_memory_value", comment: ""),
            container.memoryText
        )
    }

}

private struct ContainerServiceIcon: View {
    let name: String
    let size: CGFloat

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: symbolName)
                .font(.system(size: size * 0.44, weight: .medium))
                .foregroundStyle(AppTheme.accent)
                .frame(width: size, height: size)
                .background(AppTheme.accent.opacity(0.11))
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.iconBadgeCornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: AppTheme.iconBadgeCornerRadius, style: .continuous)
                        .stroke(AppTheme.hairline, lineWidth: 1)
                }

            if let badgeText {
                Text(badgeText)
                    .font(.system(size: max(size * 0.21, 8), weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .frame(width: size * 0.42, height: size * 0.32)
                    .background(AppTheme.accentDeep)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                            .stroke(Color(.systemBackground), lineWidth: 1)
                    }
                    .offset(x: size * 0.08, y: size * 0.08)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var symbolName: String {
        iconIdentity.symbolName ?? "shippingbox"
    }

    private var badgeText: String? {
        return iconIdentity.badgeText
    }

    private var iconIdentity: ServiceIconIdentity {
        ServiceIconRegistry.identity(name: name)
    }
}

struct PackageServicesView: View {
    let services: [LaunchpadService]

    private func packageStatusKey(_ status: ServiceStatus) -> LocalizedStringKey {
        switch status {
        case .online: return "devices.packages.running"
        case .offline: return "devices.packages.stopped"
        default: return status.devicesTitleKey
        }
    }

    var body: some View {
        List {
            Section {
                if services.isEmpty {
                    NastartEmptyStateCard(
                        symbol: "square.stack.3d.up",
                        title: "devices.packages.empty",
                        message: "devices.packages.footer"
                    )
                } else {
                    ForEach(services) { service in
                        HStack(spacing: 12) {
                            ServiceIconView(service: service, size: 36)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(service.name)
                                    .font(.body.weight(.medium))
                                Text(packageStatusKey(service.status))
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                            Spacer()
                            StatusDot(status: service.status)
                        }
                        .padding(.vertical, 3)
                    }
                }
            } footer: {
                if !services.isEmpty {
                    Text("devices.packages.footer")
                        .foregroundStyle(DeviceInformationStyle.note)
                }
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("devices.resource.packages")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct DockerContainerRow: View {
    let container: DockerContainer
    var showsMemory = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .top, spacing: AppTheme.informationRowGap) {
            NastartRowIcon(symbol: "shippingbox")
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(container.name)
                        .font(showsMemory ? .body : .headline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                    if showsMemory && !typeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                        memory
                    }
                }
                if showsMemory && typeSize.isAccessibilitySize {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            status.fixedSize(horizontal: true, vertical: false)
                            Spacer(minLength: 0)
                            memory
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            status
                            memory
                        }
                    }
                } else {
                    status
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in AppTheme.informationTitleOffset }
        .accessibilityElement(children: .combine)
    }

    private var status: some View {
        HStack(spacing: 6) {
            StatusDot(status: container.status).accessibilityHidden(true)
            Text(container.status.devicesTitleKey)
                .font(.subheadline)
                .foregroundStyle(DeviceInformationStyle.note)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var memory: some View {
        Text(containerPercentText(container.memoryPercent))
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(DeviceInformationStyle.note)
            .fixedSize()
            .accessibilityLabel(Text("devices.container.memory_percent") + Text(" ") + Text(containerPercentText(container.memoryPercent)))
    }
}

private extension ServiceStatus {
    var devicesTitleKey: LocalizedStringKey {
        switch self {
        case .online: return "status.online"
        case .installed: return "status.installed"
        case .warning: return "status.warning"
        case .offline: return "status.offline"
        case .unknown: return "status.unknown"
        }
    }
}

private struct DockerContainerDetailView: View {
    let container: DockerContainer
    var onClose: (() -> Void)? = nil

    var body: some View {
        if onClose != nil {
            details
        } else {
            details
                .nastartPageTheme(continuousCanvas: true)
                .navigationTitle(container.name)
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var details: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 8) {
                    DockerContainerRow(container: container)
                    if let onClose {
                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .font(.body.weight(.medium))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("关闭"))
                        .accessibilityIdentifier("devices.containers.detail.close")
                    }
                }
            }.nastartListSection()

            Section {
                DeviceDetailValue("metric.cpu", symbol: "cpu", value: containerPercentText(container.cpu))
                DeviceDetailValue(
                    "devices.container.memory_percent",
                    symbol: "memorychip",
                    value: containerPercentText(container.memoryPercent)
                )
                DeviceDetailValue("devices.container.runtime_memory", symbol: "gauge.medium", value: container.memoryText)
                    .accessibilityIdentifier("devices.container.runtime_memory")
            } header: {
                sectionTitle("devices.container.metrics")
            }.nastartListSection()

            if !container.image.isEmpty {
                Section {
                    let image = container.image.split(separator: "@", maxSplits: 1)
                    if let reference = image.first {
                        readOnlyField("devices.container.image", symbol: "shippingbox", value: String(reference))
                    }
                    if image.count == 2 {
                        readOnlyField("devices.container.image_digest", symbol: "number", value: String(image[1]))
                    }
                }.nastartListSection()
            }

            Section {
                if container.ports.isEmpty {
                    NastartIconRowLabel("devices.container.ports.empty", symbol: "network", color: DeviceInformationStyle.note)
                } else {
                    ForEach(container.ports, id: \.self) { port in
                        HStack(alignment: .top, spacing: AppTheme.informationRowGap) {
                            NastartRowIcon(symbol: "network")
                            Text(port).font(.subheadline.monospacedDigit()).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } header: {
                sectionTitle("devices.container.ports")
            }.nastartListSection()

            Section {
                HStack(alignment: .top, spacing: AppTheme.informationRowGap) {
                    NastartRowIcon(symbol: "info.circle")
                    Text("devices.container.agent_required")
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                sectionTitle("devices.container.read_only")
            }.nastartListSection()
        }
        .nastartListTopMargin()
        .nastartPageList()
        .nastartStackedRoot()
        .scrollContentBackground(.hidden)
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.footnote.weight(.medium)).foregroundStyle(DeviceInformationStyle.note)
    }

    private func readOnlyField(_ title: LocalizedStringKey, symbol: String, value: String) -> some View {
        HStack(alignment: .top, spacing: AppTheme.informationRowGap) {
            NastartRowIcon(symbol: symbol)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body)
                Text(value)
                    .font(.subheadline.monospaced())
                    .foregroundStyle(DeviceInformationStyle.note)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in AppTheme.informationTitleOffset }
    }
}

private struct DeviceDetailValue: View {
    let title: LocalizedStringKey
    let symbol: String
    let value: String

    init(_ title: LocalizedStringKey, symbol: String, value: String) {
        self.title = title
        self.symbol = symbol
        self.value = value
    }

    var body: some View {
        HStack(alignment: .top, spacing: AppTheme.informationRowGap) {
            NastartRowIcon(symbol: symbol)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title).fixedSize()
                    Spacer(minLength: 0)
                    reading.fixedSize()
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                    reading
                }
            }
        }
        .font(.body)
        .alignmentGuide(.listRowSeparatorLeading) { _ in AppTheme.informationTitleOffset }
        .accessibilityElement(children: .combine)
    }

    private var reading: some View {
        Text(value).font(.subheadline.monospacedDigit()).foregroundStyle(DeviceInformationStyle.note)
    }
}
