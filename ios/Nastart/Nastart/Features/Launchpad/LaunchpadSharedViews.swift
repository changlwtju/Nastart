import SwiftUI
#if os(iOS)
import NetworkMedia
#endif

extension ServiceStatus {
    var titleKey: String {
        switch self {
        case .online: return "status.online"
        case .installed: return "status.installed"
        case .warning: return "status.warning"
        case .offline: return "status.offline"
        case .unknown: return "status.unknown"
        }
    }
}

struct CertificateReminderStrip: View {
    let days: Int

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.shield")
                .font(.subheadline.weight(.medium))
            Text("launchpad.reminder.cert \(days)")
                .font(.subheadline)
            Spacer()
            Text("action.view")
                .font(.subheadline.weight(.medium))
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .nastartSurface()
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 1)
        }
    }
}

struct LiveUptimeText: View {
    let baseMinutes: Int
    @State private var startedAt = Date()

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 60)) { context in
            Text(displayText(at: context.date))
        }
    }

    private func displayText(at date: Date) -> String {
        let elapsedMinutes = max(0, Int(date.timeIntervalSince(startedAt)) / 60)
        return NASUptimeFormatter.string(totalMinutes: baseMinutes + elapsedMinutes)
    }
}

enum LaunchpadNASStatus {
    case online
    case warning(LaunchpadResourceWarning)
    case restoring
    case refreshing
    case cached
    case stale
    case offline

    init(connected: Bool, recovery: NASConnectionRecoveryState, data: AppDataRefreshState, device: NASDevice) {
        if recovery == .restoring, !connected {
            self = .restoring
        } else if data == .stale {
            self = .stale
        } else if data == .cached {
            self = .cached
        } else if data == .refreshing {
            self = .refreshing
        } else if data == .unavailable {
            self = .offline
        } else if connected {
            self = LaunchpadResourceWarning.primary(for: device).map(Self.warning) ?? .online
        } else {
            self = .offline
        }
    }

    var titleKey: LocalizedStringKey {
        switch self {
        case .online: return "status.online"
        case .warning(let warning): return LocalizedStringKey(warning.titleKey)
        case .restoring: return "launchpad.status.restoring"
        case .refreshing: return "launchpad.status.refreshing"
        case .cached: return "launchpad.status.cached"
        case .stale: return "launchpad.status.stale"
        case .offline: return "status.offline"
        }
    }

    var color: Color {
        switch self {
        case .online: return .green
        case .warning, .cached, .stale: return .orange
        case .offline, .restoring, .refreshing: return .secondary
        }
    }
}

struct DeviceSummaryPanel: View {
    let device: NASDevice
    let compact: Bool
    let isConnected: Bool
    let status: LaunchpadNASStatus
    var theme: LaunchpadTheme = .cleanGrid
    @EnvironmentObject private var connection: NASConnectionStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var commandMeterWidth: CGFloat = 148

    private var inset: CGFloat { compact ? 14 : 18 }

    private var cleanGridHorizontalInset: CGFloat {
        guard theme == .cleanGrid else { return inset }
        #if os(iOS)
        return MediaInformationPageLayout.rowInset
        #else
        return 16
        #endif
    }

    var body: some View {
        Group {
            if theme == .cleanGrid {
                connectedSummary
                    .nastartSurface()
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
            } else if connection.isConnected {
                if theme == .commandCenter {
                    connectedSummary.nastartStackedGroup(highlightBorder: false)
                } else {
                    connectedSummary.nastartCard(cornerRadius: AppTheme.cardCornerRadius)
                }
            } else if theme == .commandCenter {
                VStack(alignment: .leading, spacing: 0) {
                    title
                        .padding(inset)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.accent.opacity(0.06))
                    Divider()
                    commandResources
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .nastartStackedGroup()
            } else {
                stackedSummary
                    .padding(inset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nastartCard(cornerRadius: AppTheme.cardCornerRadius)
            }
        }
    }

    private var connectedSummary: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                connectedIdentity.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                connectionDetails.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 2) {
                connectedIdentity
                connectionDetails
            }
        }
        .padding(.horizontal, cleanGridHorizontalInset)
        .padding(.vertical, theme == .cleanGrid ? 4 : 10)
        .frame(minHeight: theme == .cleanGrid ? 48 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("launchpad.nas.summary")
    }

    private var connectedIdentity: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                connectedName.fixedSize(horizontal: true, vertical: false)
                statusLabel.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 4) {
                connectedName
                statusLabel
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("launchpad.nas.status")
    }

    private var connectedName: some View {
        Text(device.name)
            .font(theme == .cleanGrid ? .body.weight(.medium) : .title2.weight(.semibold))
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var connectionDetails: some View {
        NavigationLink {
            DeviceStatusView(device: device, showsUtilization: true)
        } label: {
            HStack(spacing: 7) {
                Text("launchpad.connection.details")
                    .font(theme == .cleanGrid ? .subheadline : .subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.primary)
            .padding(.trailing, 4)
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("launchpad.stack.resources")
    }

    private var stackedSummary: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            title
            Divider()
            metricValues
        }
    }

    private var title: some View {
        HStack(alignment: .top, spacing: 11) {
            NastartIconBadge(
                symbol: "server.rack",
                side: compact ? 36 : 42,
                iconSize: compact ? 17 : 19,
                cornerRadius: AppTheme.iconBadgeCornerRadius
            )
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        deviceName.fixedSize(horizontal: true, vertical: false)
                        statusLabel.fixedSize(horizontal: true, vertical: false)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        deviceName
                        statusLabel
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("launchpad.nas.status")

                if isConnected, let minutes = device.uptimeMinutes {
                    HStack(spacing: 5) {
                        Text("metric.uptime")
                        LiveUptimeText(baseMinutes: minutes)
                            .id(device.id)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("launchpad.nas.uptime")
                }
            }
        }
    }

    private var deviceName: some View {
        Text(device.name).font(.headline)
    }

    private var commandResources: some View {
        VStack(spacing: 0) {
            NavigationLink {
                DeviceStatusView(device: device)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chart.bar.xaxis")
                        .foregroundStyle(AppTheme.accentDeep)
                        .accessibilityHidden(true)
                    Text("devices.resource.overview")
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, inset)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("launchpad.stack.resources")

            ViewThatFits(in: .horizontal) {
                if !typeSize.isAccessibilitySize {
                    HStack(alignment: .top, spacing: 14) {
                        commandMetrics(minimumWidth: commandMeterWidth, horizontalRow: false)
                    }
                }
                VStack(spacing: 10) {
                    commandMetrics(minimumWidth: 0, horizontalRow: !typeSize.isAccessibilitySize)
                }
            }
            .padding(.horizontal, inset)
            .padding(.bottom, inset)
        }
        .background(AppTheme.pillFillSubtle.opacity(0.32))
    }

    private func commandMetrics(minimumWidth: CGFloat, horizontalRow: Bool) -> some View {
        Group {
            CommandResourceMeter(label: "metric.cpu", value: device.cpu, horizontalRow: horizontalRow)
            CommandResourceMeter(label: "metric.memory", value: device.memory, horizontalRow: horizontalRow)
            CommandResourceMeter(label: "metric.storage_disk", value: device.storageUsed, horizontalRow: horizontalRow)
        }
        .frame(minWidth: minimumWidth)
    }

    private var statusLabel: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(status.color)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(status.titleKey)
                .font(.subheadline)
                .foregroundStyle(connection.isConnected ? DeviceInformationStyle.note : .secondary)
        }
    }

    @ViewBuilder private var metricValues: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) { metrics }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: compact ? 14 : 20) { metrics }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 6) { metrics }
            }
        }
    }

    @ViewBuilder private var metrics: some View {
        metric("metric.cpu", value: device.cpu, symbol: "cpu")
        metric("metric.memory_ram", value: device.memory, symbol: "memorychip")
        metric("metric.storage_disk", value: device.storageUsed, symbol: "internaldrive")
    }

    private func metric(_ label: LocalizedStringKey, value: Double?, symbol: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).accessibilityHidden(true)
            Text(label)
            Text(launchpadPercentText(value))
                .foregroundStyle(.primary)
                .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

private struct CommandResourceMeter: View {
    let label: LocalizedStringKey
    let value: Double?
    var horizontalRow = false

    private var reading: Double? { value.flatMap { (0...1).contains($0) ? $0 : nil } }

    var body: some View {
        Group {
            if horizontalRow {
                HStack(spacing: 10) {
                    name
                        .frame(minWidth: 64, alignment: .leading)
                    if let reading {
                        MetricProgressBar(value: reading)
                            .accessibilityHidden(true)
                    } else {
                        Spacer(minLength: 0)
                    }
                    percentage
                        .frame(minWidth: 42, alignment: .trailing)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) {
                            name.fixedSize()
                            Spacer(minLength: 0)
                            percentage.fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            name
                            percentage
                        }
                    }
                    if let reading {
                        MetricProgressBar(value: reading)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(reading.map { Text(launchpadPercentText($0)) } ?? Text("status.unknown"))
    }

    private var name: some View {
        Text(label)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private var percentage: some View {
        Text(launchpadPercentText(reading))
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(.primary)
    }
}

func launchpadPercentText(_ value: Double?) -> String {
    guard let value else { return "-" }
    return "\(Int((value * 100).rounded()))%"
}

func launchpadServicePercentText(_ value: Double?) -> String {
    guard let value else { return "-" }
    let percentage = value * 100
    if percentage > 0, percentage < 10 {
        return String(format: "%.1f%%", percentage)
    }
    return "\(Int(percentage.rounded()))%"
}
