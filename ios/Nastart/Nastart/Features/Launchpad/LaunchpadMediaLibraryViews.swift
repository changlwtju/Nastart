import SwiftUI
import UIKit
import NetworkMedia

enum SubsonicLibraryEndpointPolicy {
    /// DSM's primary and alternate URLs belong to the same service record.
    /// A different record can refer to a separate library on the same host.
    static func endpoints(for service: LaunchpadService, dsmBaseURL: URL?, override: URL?) -> [URL] {
        var seen = Set<URL>()
        return [override, service.preferredEndpoint(for: dsmBaseURL), service.endpoint, service.alternateEndpoint]
            .compactMap { $0 }
            .filter { seen.insert($0).inserted }
    }

    static func serviceDetailEndpoint(
        for service: LaunchpadService,
        dsmBaseURL: URL?,
        override: URL?,
        hasSavedLogin: (URL) -> Bool
    ) -> URL? {
        let discovered = endpoints(for: service, dsmBaseURL: dsmBaseURL, override: nil)
        if let override, !discovered.contains(where: { MediaServiceEndpoint.matches($0, override) }) {
            return override
        }
        let routes = endpoints(for: service, dsmBaseURL: dsmBaseURL, override: override)
        // Open the URL that owns the saved login so restoration and all
        // requests keep the original authentication and certificate scope.
        return routes.first(where: hasSavedLogin) ?? routes.first
    }

    static func serviceDetailEndpoint(
        for service: LaunchpadService, session: DSMSession?, agentConnection: StoredAgentConnection?
    ) -> URL? {
        serviceDetailEndpoint(
            for: service,
            dsmBaseURL: session?.baseURL,
            override: ServiceEndpointOverrides.load(
                service: service, session: session, agentConnection: agentConnection, migrateLegacy: false
            ),
            hasSavedLogin: KeychainStore.shared.hasSubsonicSession(endpoint:)
        )
    }
}

struct MediaLibraryView: View {
    let service: LaunchpadService
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @State private var networkGeneration = 0

    var body: some View {
        Group {
            if service.isAudioStation {
                let targetEndpoint = audioStationEndpoint
                AudioStationLibraryView(
                    initialServer: targetEndpoint,
                    allowsSelfSignedCertificates: targetEndpoint.map {
                        ServiceCertificatePolicy.allowsBypass(for: $0, session: connectionStore.dsmSession)
                    } ?? (connectionStore.dsmSession?.allowsSelfSignedCertificates ?? false)
                )
            } else if service.isEmby {
                if let endpoint = effectiveEndpoint {
                    EmbyLibraryView(title: service.name, endpoint: endpoint,
                        acceptsPinnedCertificate: ServiceCertificatePolicy.allowsBypass(
                            for: endpoint, session: connectionStore.dsmSession))
                        .id(endpoint)
                } else {
                    Text("service.detail.endpoint_unavailable").foregroundStyle(DeviceInformationStyle.note)
                }
            } else if service.isSubsonic {
                if let endpoint = SubsonicLibraryEndpointPolicy.serviceDetailEndpoint(
                    for: service, session: connectionStore.dsmSession, agentConnection: connectionStore.agentConnection
                ) {
                    NavidromeLibraryView(
                        title: service.name,
                        endpoint: endpoint,
                        allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(
                            for: endpoint, session: connectionStore.dsmSession
                        ),
                        dsmSession: connectionStore.dsmSession
                    )
                    .id(endpoint)
                } else {
                    Text("service.detail.endpoint_unavailable").foregroundStyle(DeviceInformationStyle.note)
                }
            } else if service.isPlex {
                if let endpoint = effectiveEndpoint {
                    PlexLibraryView(
                        title: service.name,
                        endpoint: endpoint,
                        allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(
                            for: endpoint, session: connectionStore.dsmSession
                        ),
                        dsmSession: connectionStore.dsmSession
                    )
                    .id(endpoint)
                } else {
                    Text("service.detail.endpoint_unavailable").foregroundStyle(DeviceInformationStyle.note)
                }
            } else if service.isJellyfin,
               let endpoint = effectiveEndpoint {
                JellyfinLibraryView(
                    service: service,
                    endpoint: endpoint,
                    allowsSelfSignedCertificates: jellyfinEndpointCandidates.contains { candidate in
                        ServiceCertificatePolicy.allowsBypass(
                            for: candidate,
                            session: connectionStore.dsmSession
                        )
                    },
                    dsmSession: connectionStore.dsmSession,
                    dsmSharedFolderPaths: dsmSharedFolderRootPaths,
                    fallbackEndpoints: jellyfinEndpointCandidates,
                    connectionStore: connectionStore
                )
            } else {
                fallbackLibrary
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(service.name)
        .onReceive(NotificationCenter.default.publisher(for: .playbackNetworkDidChange)) { _ in
            networkGeneration &+= 1
        }
        .onAppear {
            guard !service.isEmby && !service.isAudioStation && !service.isSubsonic && !service.isPlex else { return }
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.jellyfin.library_entry_presented",
                details: [
                    "target": effectiveEndpoint.map(DiagnosticLogStore.redactedURL) ?? "-",
                    "service": service.name,
                    "profile": service.webProfileName,
                    "isJellyfin": service.isJellyfin ? "yes" : "no",
                    "candidateCount": "\(jellyfinEndpointCandidates.count)"
                ]
            )
        }
    }

    private var effectiveEndpoint: URL? {
        ServiceEndpointOverrides.load(
            service: service,
            session: connectionStore.dsmSession,
            agentConnection: connectionStore.agentConnection
        ) ?? service.preferredEndpoint(for: connectionStore.dsmSession?.baseURL)
    }

    private var audioStationEndpoint: URL? {
        _ = networkGeneration
        return AudioStationEndpointResolver.resolveTarget(
            preferredEndpoint: effectiveEndpoint,
            dsmSession: connectionStore.dsmSession,
            networkKind: PlaybackNetworkObserver.shared.connectionKind()
        )
    }

    private var jellyfinEndpointCandidates: [URL] {
        JellyfinSessionEndpointPolicy.configuredEndpoints(
            for: service,
            dsmBaseURL: connectionStore.dsmSession?.baseURL,
            session: connectionStore.dsmSession
        )
    }

    private var dsmSharedFolderRootPaths: [String] {
        let roots = Set(dataStore.files.lazy.compactMap { item -> String? in
            guard item.kind == .folder else { return nil }
            return dsmSharedFolderRootPath(for: item.path)
        })
        return Array(roots).sorted().prefix(80).map { $0 }
    }

    private func dsmSharedFolderRootPath(for path: String) -> String? {
        let normalized = path
            .replacingOccurrences(of: "\\", with: "/")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.hasPrefix("/") else { return nil }
        let components = normalized.split(separator: "/", omittingEmptySubsequences: true)
        guard let first = components.first else { return nil }
        let lowercasedFirst = first.lowercased()
        if lowercasedFirst.hasPrefix("volume"),
           !lowercasedFirst.dropFirst("volume".count).isEmpty,
           lowercasedFirst.dropFirst("volume".count).allSatisfy(\.isNumber),
           components.count > 1 {
            return "/" + [first, components[1]].joined(separator: "/")
        }
        return "/" + first
    }

    private var fallbackLibrary: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(LocalizedStringKey(service.name == "Navidrome" ? "media.audio.title" : "media.video.title"))
                        .font(.title2.weight(.bold))
                    Text("media.library.description")
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                .padding(.vertical, 8)
            }.nastartListSection()

            if libraryItems.isEmpty {
                Section {
                    if let endpoint = service.preferredEndpoint(for: connectionStore.dsmSession?.baseURL) {
                        NavigationLink {
                            ServiceWebUIView(
                                service: service,
                                endpoint: endpoint,
                                allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(
                                    for: endpoint,
                                    session: connectionStore.dsmSession
                                ),
                                dsmSession: nil
                            )
                        } label: {
                            MediaActionRow(
                                titleKey: "media.service.open_web",
                                detail: NetworkConnectionAddress.displayText(for: endpoint) ?? "—",
                                systemImage: "safari"
                            )
                        }
                    }

                } header: {
                    NastartSectionHeader40(title: "media.service.entry")
                }.nastartListSection()
            }

            Section {
                NavigationLink {
                    MediaShelfView(service: service, shelf: .continueWatching)
                } label: {
                    Label("media.continue.title", systemImage: "play.rectangle")
                }
                NavigationLink {
                    MediaShelfView(service: service, shelf: service.name == "Navidrome" ? .albums : .movies)
                } label: {
                    Label(LocalizedStringKey(service.name == "Navidrome" ? "media.albums.title" : "media.movies.title"), systemImage: service.name == "Navidrome" ? "music.note" : "film")
                }
                NavigationLink {
                    MediaShelfView(service: service, shelf: .search)
                } label: {
                    Label("media.search.title", systemImage: "magnifyingglass")
                }
            } header: {
                NastartSectionHeader40(title: "media.library.sections")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .nastartFeatureSectionSpacing()
        .navigationBarTitleDisplayMode(.inline)
    }

    private var libraryItems: [MediaItem] {
        service.name == "Navidrome" ? dataStore.audioLibraryItems : dataStore.videoLibraryItems
    }
}

private enum MediaShelf: String, Equatable {
    case continueWatching
    case movies
    case albums
    case search

    var titleKey: LocalizedStringKey {
        switch self {
        case .continueWatching: return "media.continue.title"
        case .movies: return "media.movies.title"
        case .albums: return "media.albums.title"
        case .search: return "media.search.title"
        }
    }
}

private struct MediaShelfView: View {
    let service: LaunchpadService
    let shelf: MediaShelf
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var query = ""

    private var items: [MediaItem] {
        let source = service.name == "Navidrome" ? dataStore.audioLibraryItems : dataStore.videoLibraryItems
        guard shelf == .search, !query.isEmpty else { return source }
        return source.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.subtitle.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List {
            if shelf == .search {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(DeviceInformationStyle.note)
                        TextField("media.search.placeholder", text: $query)
                            .textInputAutocapitalization(.never)
                    }
                }.nastartListSection()
            }

            Section {
                if items.isEmpty {
                    ForEach(emptyRows) { row in
                        MediaPlaceholderRow(row: row)
                    }
                } else {
                    ForEach(items) { item in
                        NavigationLink {
                            MediaItemDetailView(service: service, item: item)
                        } label: {
                            MediaItemRow(item: item)
                        }
                    }
                }
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle(shelf.titleKey)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var emptyRows: [MediaPlaceholderEntry] {
        [
            MediaPlaceholderEntry(
                titleKey: service.name == "Navidrome" ? "media.albums.title" : "media.movies.title",
                detailKey: "media.service.open_web",
                systemImage: service.name == "Navidrome" ? "music.note" : "film"
            ),
            MediaPlaceholderEntry(
                titleKey: "media.search.title",
                detailKey: "media.library.requires_integration",
                systemImage: "magnifyingglass"
            )
        ]
    }
}

private struct MediaActionRow: View {
    let titleKey: LocalizedStringKey
    let detail: String?
    let detailKey: LocalizedStringKey?
    let systemImage: String

    init(titleKey: LocalizedStringKey, detail: String, systemImage: String) {
        self.titleKey = titleKey
        self.detail = detail
        self.detailKey = nil
        self.systemImage = systemImage
    }

    init(titleKey: LocalizedStringKey, detailKey: LocalizedStringKey, systemImage: String) {
        self.titleKey = titleKey
        self.detail = nil
        self.detailKey = detailKey
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 34, height: 34)
                .background(AppTheme.accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(titleKey)
                    .font(.body.weight(.medium))
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else if let detailKey {
                    Text(detailKey)
                        .font(.caption)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 3)
    }
}

private struct MediaPlaceholderEntry: Identifiable {
    let id = UUID()
    let titleKey: LocalizedStringKey
    let detailKey: LocalizedStringKey
    let systemImage: String
}

private struct MediaPlaceholderRow: View {
    let row: MediaPlaceholderEntry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: row.systemImage)
                .font(.headline)
                .foregroundStyle(DeviceInformationStyle.note)
                .frame(width: 38, height: 38)
                .nastartSurface()
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(row.titleKey)
                    .font(.body.weight(.medium))
                Text(row.detailKey)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
            }

            Spacer()
        }
        .padding(.vertical, 3)
    }
}

private struct MediaItemRow: View {
    let item: MediaItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.symbolName)
                .font(.headline)
                .frame(width: 38, height: 38)
                .nastartSurface()
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            Spacer()
            Text(item.meta)
                .font(.caption)
                .foregroundStyle(DeviceInformationStyle.note)
        }
        .padding(.vertical, 3)
    }
}

private struct MediaItemDetailView: View {
    let service: LaunchpadService
    let item: MediaItem
    @State private var showPlayerPicker = false
    @State private var messageKey = "external.open_failed"
    @State private var showHint = false
    @State private var sharePayload: MediaSharePayload?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: item.symbolName)
                        .font(.system(size: 46, weight: .regular))
                    Text(item.title)
                        .font(.title2.weight(.regular))
                    Text(item.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                .padding(.vertical, 8)
            }.nastartListSection()

            Section {
                LabeledContent("media.item.source", value: service.name)
                LabeledContent("media.item.location", value: item.path)
                LabeledContent("media.item.meta", value: item.meta)
            } header: {
                NastartSectionHeader40(title: "media.item.info")
                    .accessibilityIdentifier("media.item.info")
            }.nastartListSection()

            Section {
                NavigationLink {
                    DirectMediaPlayerSetupView(suggestedURL: suggestedStreamURL)
                } label: {
                    Label("player.play_in_app", systemImage: "play.fill")
                }
                Button {
                    showPlayerPicker = true
                } label: {
                    Label("service.action.open_external", systemImage: "arrow.up.forward.app")
                }
            } header: {
                NastartSectionHeader40(title: "media.item.actions")
                    .accessibilityIdentifier("media.item.actions")
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .nastartFeatureSectionSpacing()
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("service.external.title", isPresented: $showPlayerPicker) {
            if item.kind == .video {
                Button("Infuse") { openExternal(.infuse) }
                Button("VidHub") { openExternal(.vidhub) }
                Button("VLC") { openExternal(.vlc) }
            } else {
                Button("VLC") { openExternal(.vlc) }
            }
            Button("external.other_apps") { presentShareSheet() }
            Button("action.cancel", role: .cancel) {}
        }
        .alert(LocalizedStringKey(messageKey), isPresented: $showHint) {
            Button("action.ok", role: .cancel) {}
        }
        .sheet(item: $sharePayload) { payload in
            SystemShareView(items: [payload.url], includesVideoPlayers: item.kind == .video)
        }
    }

    private func openExternal(_ target: ExternalOpenTarget) {
        guard let targetURL = target.url(endpoint: suggestedStreamURL, filename: item.title) else {
            showFailure("external.unsupported_hint")
            return
        }
        showPlayerPicker = false
        UIApplication.shared.open(targetURL, options: [:]) { accepted in
            guard !accepted else { return }
            DispatchQueue.main.async {
                showFailure(target.failureMessageKey)
            }
        }
    }

    private func presentShareSheet() {
        guard let suggestedStreamURL else {
            showFailure("external.unsupported_hint")
            return
        }
        showPlayerPicker = false
        sharePayload = MediaSharePayload(url: suggestedStreamURL)
    }

    private func showFailure(_ key: String) {
        messageKey = key
        showHint = true
    }

    private var suggestedStreamURL: URL? {
        guard let url = URL(string: item.path), DirectMediaURLPolicy.canAttemptPlayback(url) else {
            return nil
        }
        return url
    }
}

#if DEBUG
struct NastartOfflineFallbackMediaDetail: View {
    var body: some View {
        MediaItemDetailView(
            service: LaunchpadService(id: UUID(), name: "离线媒体服务", iconText: "M",
                                     category: .media, status: .online, subtitle: "", detail: "",
                                     isMedia: true, cpu: nil, memoryText: nil),
            item: MediaItem(id: UUID(), title: "合成回退条目", subtitle: "合成示例", meta: "MKV",
                            path: "/Fixture/Movie.mkv", kind: .video))
    }
}
#endif

private struct MediaSharePayload: Identifiable {
    let id = UUID()
    let url: URL
}
