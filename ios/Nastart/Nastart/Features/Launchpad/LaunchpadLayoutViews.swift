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
                        .nastartTextRole(.sectionTitle)
                    if let cachedAt, state == .cached || state == .stale {
                        Text(LaunchpadCachedTime.text(cachedAt))
                            .nastartTextRole(.helperStatus)
                            .foregroundStyle(AppTheme.secondaryInk)
                    } else {
                        Text(LocalizedStringKey(sourceKey))
                            .nastartTextRole(.helperStatus)
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                    if !dsmConnected {
                        Text("data.refresh.services_independent")
                            .nastartTextRole(.helperStatus)
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: dsmConnected ? "arrow.clockwise" : "link")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
            }
            .padding(.horizontal, AppTheme.cardHorizontalInset)
            .padding(.vertical, AppTheme.cardVerticalInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartSurface()
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous)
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
                        .nastartTextRole(.sectionTitle)
                    if let detailKey = text.detailKey {
                        Text(LocalizedStringKey(detailKey))
                            .nastartTextRole(.helperStatus)
                            .foregroundStyle(AppTheme.secondaryInk)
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
        .padding(.horizontal, AppTheme.cardHorizontalInset)
        .padding(.vertical, AppTheme.cardVerticalInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nastartSurface()
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 0.75)
        }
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

enum LaunchpadReminderPolicy {
    static let certificateWarningDays = 14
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

    var body: some View {
        LazyVStack(alignment: .leading, spacing: NastartPageRhythm.groupGap) {
            VStack(alignment: .leading, spacing: NastartPageRhythm.cardGap) {
                DeviceSummaryPanel(device: device, compact: options.compactMetrics, isConnected: isConnected, status: nasStatus)
                LaunchpadCertificateReminder(device: device)
                LaunchpadMediaShortcuts()
            }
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
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text("launchpad.stack.service_groups")
                    .nastartTextRole(.sectionTitle)
                    .foregroundStyle(AppTheme.secondaryInk)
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
                        .nastartTextRole(.helperStatus, weight: .medium)
                        .foregroundStyle(AppTheme.accentDeep)
                        .frame(minWidth: 44, minHeight: 40, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("launchpad.stack.needs_attention \(issues.count)"))
                    .accessibilityIdentifier("launchpad.clean.attention")
                }
            }
            .frame(minHeight: AppTheme.sectionHeaderHeight, alignment: .bottom)
            .sheet(isPresented: $showingIssues) {
                NavigationStack {
                    List {
                        Section {
                            ForEach(issues) { service in
                                NavigationLink {
                                    ServiceDetailView(service: service)
                                } label: {
                                    HStack(spacing: AppTheme.informationRowGap) {
                                        ServiceIconView(service: service, size: AppTheme.rowIconSize)
                                        Text(service.name)
                                            .nastartTextRole(.rowTitle)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 8)
                                        ServiceStatusBadge(status: dataStore.displayedStatus(for: service))
                                    }
                                    .frame(minHeight: AppTheme.standardRowContentMinHeight, alignment: .leading)
                                }
                            }
                        }.nastartListSection()
                    }
                    .accessibilityIdentifier("launchpad.clean.attention.list")
                    .nastartInlineStackedPageList()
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

private struct LaunchpadSecondaryTools: View {
    let services: [LaunchpadService]
    let hiddenServices: [LaunchpadService]
    let categories: [ServiceCategory]
    let options: LaunchpadDisplayOptions
    @State private var isPresented = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if !hiddenServices.isEmpty || services.contains(where: { !$0.category.isLaunchpadPrimary }) {
            Button {
                isPresented = true
            } label: {
                NastartNavigationRowCard(density: .standard) {
                    HStack(spacing: AppTheme.informationRowGap) {
                        NastartIconRowLabel("launchpad.secondary_tools.title", symbol: "square.grid.2x2")
                        Spacer(minLength: 8)
                        NastartRowChevron()
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("launchpad.secondary_tools.open")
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
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(LocalizedStringKey(category.titleKey))
                        .nastartTextRole(.sectionTitle)
                        .foregroundStyle(AppTheme.secondaryInk)
                    Text("\(services.count)")
                        .nastartTextRole(.helperStatus)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .monospacedDigit()
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
                .frame(minHeight: AppTheme.sectionHeaderHeight, alignment: .bottom)
                .padding(.bottom, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("launchpad.stack.group." + category.rawValue)

            if isExpanded {
                NastartGroupedCard {
                    ForEach(Array(services.enumerated()), id: \.element.id) { index, service in
                        ServiceListRow(service: service, options: options)
                        if index < services.count - 1 {
                            NastartCardDivider()
                        }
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
        NastartNavigationRowCard(density: .standard) {
            HStack(spacing: AppTheme.informationRowGap) {
                CollapsedCategoryIcon(category: category, size: AppTheme.rowIconSize)
                CollapsedServiceNames(services: services)
                Spacer()
                Text("launchpad.group.collapsed_hint")
                    .nastartTextRole(.helperStatus)
                    .foregroundStyle(AppTheme.secondaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}

private struct CollapsedCategoryIcon: View {
    let category: ServiceCategory
    let size: CGFloat

    var body: some View {
        Image(systemName: category.symbolName)
            .font(.system(size: size * 0.44, weight: .medium))
            .foregroundStyle(AppTheme.accent)
            .frame(width: size, height: size)
            .background(AppTheme.accent.opacity(0.11))
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.rowIconCornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct CollapsedServiceNames: View {
    let services: [LaunchpadService]

    var body: some View {
        Text(summary)
            .nastartTextRole(.helperStatus)
            .foregroundStyle(AppTheme.secondaryInk)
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
    @Environment(\.dynamicTypeSize) private var typeSize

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
            rowContent
                .padding(.horizontal, AppTheme.cardHorizontalInset)
                .padding(.vertical, AppTheme.cardVerticalInset)
                .frame(minHeight: options.showSubtitle ? AppTheme.twoLineRowMinHeight : AppTheme.standardRowMinHeight, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("launchpad.service." + service.name)
        .contextMenu {
            Button(role: .destructive) {
                dataStore.setService(service, visibleOnLaunchpad: false)
            } label: {
                Label("launchpad.service.hide", systemImage: "eye.slash")
            }
        }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: AppTheme.informationRowGap) {
            ServiceIconView(service: service, size: AppTheme.rowIconSize)

            VStack(alignment: .leading, spacing: 3) {
                Text(service.name)
                    .nastartTextRole(.rowTitle)
                    .fixedSize(horizontal: false, vertical: true)
                if options.showSubtitle {
                    Text(LocalizedStringKey(service.detail))
                        .nastartTextRole(.helperStatus)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if typeSize.isAccessibilitySize, options.showServiceStatus {
                    serviceStatus
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            if !typeSize.isAccessibilitySize, options.showServiceStatus {
                serviceStatus
            }

            NastartRowChevron()
        }
    }

    private var serviceStatus: some View {
        ServiceStatusBadge(status: displayedStatus, titleKey: needsDSMLogin ? "service.dsm.login_required" : nil)
    }
}

private struct ServiceStatusBadge: View {
    let status: ServiceStatus
    var titleKey: String? = nil

    private var color: Color {
        switch status {
        case .online, .installed: return AppTheme.statusHealthy
        case .warning: return AppTheme.statusWarning
        case .offline: return AppTheme.statusDanger
        case .unknown: return AppTheme.secondaryInk
        }
    }

    var body: some View {
        NastartStatusLabel(titleKey: LocalizedStringKey(titleKey ?? status.titleKey), color: color)
    }
}

/// Uses the same live File Station root and media router as the Device/service pages.
struct LaunchpadMediaShortcuts: View {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connection: NASConnectionStore
    @EnvironmentObject private var router: MediaLibraryRouter
    private var libraries: [LaunchpadService] {
        dataStore.uniqueLaunchpadServices(dataStore.services.filter { $0.isJellyfin && !$0.isDeveloperConsole })
    }
    var body: some View {
        VStack(spacing: NastartPageRhythm.cardGap) {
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
                    .nastartPageTheme(continuousCanvas: true)
                    .id(connection.dsmSession?.authenticationGeneration)
                    .task {
                        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
                            messageKey: "diagnostics.network_media.credits_context", details: networkCreditsEvidence)
                    }
            } label: {
                NastartNavigationRowCard(density: .standard) {
                    HStack(spacing: AppTheme.informationRowGap) {
                        NastartIconRowLabel("存储与媒体", symbol: "externaldrive.badge.wifi")
                        Spacer(minLength: 8)
                        NastartRowChevron()
                    }
                }
            }.buttonStyle(.plain).accessibilityIdentifier("launchpad.open.networkLibrary")

            NavigationLink {
                PhotoAlbumView()
            } label: {
                NastartNavigationRowCard(density: .standard) {
                    HStack(spacing: AppTheme.informationRowGap) {
                        NastartIconRowLabel("相册", symbol: "photo.on.rectangle.angled")
                        Spacer(minLength: 8)
                        NastartRowChevron()
                    }
                }
            }.buttonStyle(.plain).accessibilityIdentifier("launchpad.open.photos")
        }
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
            } else if [.navidrome, .subsonic].contains(product) {
                endpoints = SubsonicLibraryEndpointPolicy.endpoints(
                    for: service, dsmBaseURL: session?.baseURL,
                    override: ServiceEndpointOverrides.load(
                        service: service, session: session, agentConnection: connection.agentConnection,
                        migrateLegacy: false
                    )
                )
            } else if product == .plex {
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
            let current = self.networkServicesContext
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
                let savedResumeSeconds = source.startsFromBeginning
                    ? nil
                    : LocalPlaybackResumeStore.shared.entry(for: "network-file:" + source.stableID)?.positionSeconds
                let plannedStartSeconds = savedResumeSeconds.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 0
                PlaybackColdStartTracer.shared.recordPlayTap(
                    traceID: traceID,
                    entrySource: source.startsFromBeginning ? "network.file.restart" : "network.file.play",
                    isResume: plannedStartSeconds > 0,
                    plannedStartSeconds: plannedStartSeconds,
                    container: source.fileExtension,
                    bitrate: nil,
                    networkType: PlaybackNetworkObserver.shared.snapshot().cacheKey
                )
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
                            allowsSelfSignedCertificates: false,
                            playbackTraceID: traceID,
                            cacheKey: ISOIndexCacheKey(
                                sourceIdentity: "network|\(source.stableID)",
                                fileSize: source.byteCount,
                                modifiedAt: nil
                            )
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
                PlaybackColdStartTracer.shared.recordMediaURLReady(
                    traceID: traceID,
                    playbackInfoMs: nil,
                    route: .direct,
                    viaLocalProxy: PlaybackColdStartTracer.isLoopbackProxy(finalLease.url)
                )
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
                    .font(.caption2).foregroundStyle(DeviceInformationStyle.note)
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
                    Button { newLibraryName = "Jellyfin"; addLibrary = true } label: {
                        Label("Jellyfin", systemImage: "play.rectangle")
                    }
                    Button { newLibraryName = "Emby"; addLibrary = true } label: {
                        Label("Emby", systemImage: "play.rectangle")
                    }
                    Button { newLibraryName = "Plex"; addLibrary = true } label: {
                        Label("Plex", systemImage: "play.rectangle")
                    }
                    Button { newLibraryName = "Navidrome"; addLibrary = true } label: {
                        Label("Navidrome", systemImage: "music.note")
                    }
                    Button { newLibraryName = "Subsonic"; addLibrary = true } label: {
                        Label("Subsonic", systemImage: "music.note")
                    }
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
                NastartNavigationRowCard(density: .twoLine) {
                    HStack(spacing: AppTheme.informationRowGap) {
                        NastartRowIcon(symbol: "tray.full", color: AppTheme.secondaryInk)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("launchpad.other_services.title")
                                    .nastartTextRole(.rowTitle)
                                    .foregroundStyle(.primary)
                                Text("(\(hiddenServices.count))")
                                    .nastartTextRole(.helperStatus)
                                    .foregroundStyle(AppTheme.secondaryInk)
                                    .monospacedDigit()
                            }
                            Text(drawerSubtitle)
                                .nastartTextRole(.helperStatus)
                                .foregroundStyle(AppTheme.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                }
            }
            .buttonStyle(.plain)

            if expanded {
                NastartGroupedCard {
                    ForEach(Array(sortedServices.enumerated()), id: \.element.id) { index, service in
                        HStack(spacing: AppTheme.informationRowGap) {
                            NavigationLink {
                                ServiceDetailView(service: service)
                            } label: {
                                HStack(spacing: AppTheme.informationRowGap) {
                                    ServiceIconView(service: service, size: AppTheme.rowIconSize)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(service.name)
                                            .nastartTextRole(.rowTitle)
                                            .foregroundStyle(.primary)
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
                                        .nastartTextRole(.helperStatus)
                                        .foregroundStyle(AppTheme.secondaryInk)
                                    }
                                    Spacer(minLength: 8)
                                    ServiceStatusBadge(status: dataStore.displayedStatus(for: service))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                dataStore.setService(service, visibleOnLaunchpad: true)
                            } label: {
                                Text("launchpad.other_services.pin")
                                    .nastartCapsule(.action, foreground: AppTheme.accentText, fill: AppTheme.softAccent)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, AppTheme.cardHorizontalInset)
                        .padding(.vertical, AppTheme.cardVerticalInset)
                        .frame(minHeight: AppTheme.twoLineRowMinHeight, alignment: .leading)
                        if index < sortedServices.count - 1 {
                            NastartCardDivider()
                        }
                    }
                }
            }
        }
    }
}
