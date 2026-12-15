import Foundation
import NetworkMedia
import SwiftUI

@MainActor
final class PlexStore: ObservableObject {
    @Published private(set) var session: PlexServerSession?
    @Published private(set) var accountSession: PlexAccountSession?
    @Published private(set) var pinChallenge: PlexPINChallenge?
    @Published private(set) var discoveredServers: [PlexServerResource] = []
    @Published private(set) var sections: [PlexLibrarySection] = []
    @Published private(set) var continueWatching: [PlexMediaItem] = []
    @Published var searchQuery = ""
    @Published private(set) var searchResults: [PlexMediaItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isPollingPIN = false
    @Published var errorMessage: String?

    let title: String
    private(set) var endpoint: URL
    let allowsSelfSignedCertificates: Bool

    private let dsmSession: DSMSession?
    private let keychain: KeychainStore
    private let resumeStore: LocalPlaybackResumeStore
    private var sessionGeneration = UUID()
    private var pinPollingTask: Task<Void, Never>?
    private var activeClient: PlexClient?
    private let playbackActivity = PlaybackActivityScope()
    private var artworkCache: [String: UIImage] = [:]

    init(
        title: String,
        endpoint: URL,
        allowsSelfSignedCertificates: Bool = false,
        dsmSession: DSMSession? = nil,
        keychain: KeychainStore = .shared,
        resumeStore: LocalPlaybackResumeStore = .shared
    ) {
        self.title = title
        self.endpoint = endpoint
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.dsmSession = dsmSession
        self.keychain = keychain
        self.resumeStore = resumeStore
    }

    deinit {
        pinPollingTask?.cancel()
    }

    var shouldTrustSelfSigned: Bool {
        allowsSelfSignedCertificates || ServiceCertificatePolicy.allowsBypass(for: endpoint, session: dsmSession)
    }

    var pinnedCertificateData: Data? {
        guard shouldTrustSelfSigned else { return nil }
        return CertificatePinStore.shared.trustedCertificateData(host: endpoint.host, port: endpoint.port)
    }

    private func makeClient(for url: URL? = nil) throws -> PlexClient {
        let target = url ?? endpoint
        let cert = shouldTrustSelfSigned
            ? CertificatePinStore.shared.trustedCertificateData(host: target.host, port: target.port)
            : nil
        return try PlexClient(endpoint: target, certificate: cert)
    }

    func restore() async {
        guard session == nil else { return }
        accountSession = try? keychain.loadPlexAccountSession()
        if let saved = try? keychain.loadPlexServerSession(endpoint: endpoint) {
            isLoading = true
            defer { isLoading = false }
            do {
                let client = try makeClient(for: saved.endpoint)
                let verified = try await client.verifyServer(
                    token: saved.token,
                    clientIdentifier: saved.clientIdentifier,
                    expectedServerID: saved.serverID,
                    username: saved.username
                )
                try await activate(session: verified, client: client)
                return
            } catch PlexClientError.unauthorized {
                try? keychain.clearPlexServerSession(endpoint: saved.endpoint)
            } catch PlexClientError.wrongServer {
                try? keychain.clearPlexServerSession(endpoint: saved.endpoint)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        if let account = accountSession {
            await loadServers(account: account)
        }
    }

    func startPINLogin() async {
        cancelPINLogin()
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            let clientID = try keychain.plexClientIdentifier()
            let challenge = try await PlexClient.requestPIN(clientIdentifier: clientID)
            pinChallenge = challenge
            beginPINPolling(challenge: challenge)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cancelPINLogin() {
        pinPollingTask?.cancel()
        pinPollingTask = nil
        isPollingPIN = false
        pinChallenge = nil
    }

    private func beginPINPolling(challenge: PlexPINChallenge) {
        isPollingPIN = true
        pinPollingTask = Task { [weak self] in
            defer { Task { @MainActor [weak self] in self?.isPollingPIN = false } }
            for _ in 0..<120 {
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                do {
                    if let account = try await PlexClient.checkPIN(challenge) {
                        guard let self, !Task.isCancelled else { return }
                        try? self.keychain.savePlexAccountSession(account)
                        self.accountSession = account
                        self.pinChallenge = nil
                        await self.loadServers(account: account)
                        return
                    }
                } catch PlexClientError.unauthorized {
                    await MainActor.run {
                        self?.errorMessage = "PIN 授权已失效，请重新获取"
                        self?.pinChallenge = nil
                    }
                    return
                } catch {
                    // Transient poll failure: keep waiting within budget.
                }
            }
        }
    }

    func loadServers(account: PlexAccountSession) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let servers = try await PlexClient.discoverServers(account: account)
            discoveredServers = servers
            if let matched = servers.first(where: { resource in
                resource.connections.contains { MediaServiceEndpoint.matches($0.uri, endpoint) }
            }) {
                await connect(server: matched, preferredEndpoint: endpoint)
            } else if servers.count == 1, let only = servers.first {
                await connect(server: only)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func connect(server: PlexServerResource, preferredEndpoint: URL? = nil) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        let prefersLocal = NetworkHostClassifier.isPrivate(dsmSession?.baseURL.host ?? endpoint.host)
        var urls = server.orderedConnections(prefersLocal: prefersLocal).map(\.uri)
        if let preferredEndpoint, let exactIdx = urls.firstIndex(where: { MediaServiceEndpoint.matches($0, preferredEndpoint) }) {
            let target = urls.remove(at: exactIdx)
            urls.insert(target, at: 0)
        }
        var lastError: Error?
        for candidateURL in urls {
            do {
                let client = try makeClient(for: candidateURL)
                let verified = try await client.verifyServer(
                    token: server.accessToken,
                    clientIdentifier: accountSession?.clientIdentifier ?? (try keychain.plexClientIdentifier()),
                    expectedServerID: server.id,
                    username: accountSession?.username
                )
                endpoint = candidateURL
                try keychain.savePlexServerSession(verified)
                try await activate(session: verified, client: client)
                return
            } catch {
                lastError = error
            }
        }
        errorMessage = lastError?.localizedDescription ?? PlexClientError.invalidAddress.localizedDescription
    }

    func connectDirect(serverAddress: String? = nil, token: String) async {
        let targetURL: URL
        if let serverAddress, !serverAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let trimmed = serverAddress.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalized: String
            if trimmed.contains("://") {
                normalized = trimmed
            } else {
                let hostCandidate = URL(string: "https://\(trimmed)")?.host
                let scheme = NetworkHostClassifier.isPrivate(hostCandidate) ? "http" : "https"
                normalized = "\(scheme)://\(trimmed)"
            }
            guard let url = URL(string: normalized), url.host != nil else {
                errorMessage = PlexClientError.invalidAddress.localizedDescription
                return
            }
            targetURL = url
        } else {
            targetURL = endpoint
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let clientID = try keychain.plexClientIdentifier()
            let client = try makeClient(for: targetURL)
            let verified = try await client.verifyServer(token: token, clientIdentifier: clientID)
            endpoint = targetURL
            try keychain.savePlexServerSession(verified)
            try await activate(session: verified, client: client)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func disconnect(clearAccount: Bool = false) async {
        cancelPINLogin()
        playbackActivity.invalidate()
        sessionGeneration = UUID()
        if let session {
            try? keychain.clearPlexServerSession(endpoint: session.endpoint)
        }
        try? keychain.clearPlexServerSession(endpoint: endpoint)
        if clearAccount {
            try? keychain.clearPlexAccountSession()
            accountSession = nil
            discoveredServers = []
        }
        session = nil
        activeClient = nil
        sections = []
        continueWatching = []
        searchResults = []
        artworkCache.removeAll()
        errorMessage = nil
    }

    func refresh() async {
        guard let session, let activeClient else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            try await loadCatalog(session: session, client: activeClient)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func items(sectionKey: String, start: Int = 0) async throws -> (items: [PlexMediaItem], totalSize: Int) {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        return try await activeClient.items(session, sectionKey: sectionKey, start: start, size: 60)
    }

    func children(ratingKey: String) async throws -> [PlexMediaItem] {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        return try await activeClient.children(session, ratingKey: ratingKey)
    }

    func childrenPage(ratingKey: String, start: Int = 0) async throws -> (items: [PlexMediaItem], totalSize: Int) {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        return try await activeClient.childrenPage(session, ratingKey: ratingKey, start: start, size: 60)
    }

    func detail(ratingKey: String) async throws -> PlexMediaItem {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        return try await activeClient.metadata(session, ratingKey: ratingKey)
    }

    func runSearch() async {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let session, let activeClient else {
            searchResults = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            searchResults = try await activeClient.search(session, query: trimmed)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func artwork(path: String?) async -> UIImage? {
        guard let path, !path.isEmpty, let session, let activeClient else { return nil }
        if let cached = artworkCache[path] { return cached }
        guard let data = try? await activeClient.fetchPhoto(session, path: path, width: 480),
              let image = UIImage(data: data) else {
            return nil
        }
        if artworkCache.count > 120 { artworkCache.removeAll() }
        artworkCache[path] = image
        return image
    }

    func resumeSeconds(for item: PlexMediaItem) -> Double? {
        guard let session else { return item.resumeSeconds }
        let key = resumeKey(item: item, session: session)
        let local = resumeStore.entry(for: key)
        return PlexResumePosition.seconds(
            for: item,
            localPosition: local?.positionSeconds,
            localUpdatedAt: local?.updatedAt
        )
    }

    func playback(item: PlexMediaItem, fromBeginning: Bool, transcodeOnly: Bool = false) async throws -> MediaPlaybackRequest {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        let fullItem = try await activeClient.metadata(session, ratingKey: item.ratingKey)
        let route = try activeClient.playback(session, item: fullItem, transcodeOnly: transcodeOnly)
        let startSeconds = fromBeginning ? 0 : (resumeSeconds(for: fullItem) ?? 0)
        return try await makePlaybackRequest(
            client: activeClient,
            session: session,
            item: fullItem,
            route: route,
            startSeconds: startSeconds
        )
    }

    private func makePlaybackRequest(
        client: PlexClient,
        session: PlexServerSession,
        item: PlexMediaItem,
        route: PlexPlaybackRoute,
        startSeconds: Double
    ) async throws -> MediaPlaybackRequest {
        let trace = String(UUID().uuidString.prefix(8))
        let generation = sessionGeneration
        let proxyURL = try await AuthenticatedMediaStreamProxy.shared.register(
            upstreamURL: route.url,
            filename: "plex-video." + route.fileExtension,
            allowsSelfSignedCertificates: pinnedCertificateData != nil || shouldTrustSelfSigned,
            playbackTraceID: trace,
            confinesUpstreamOrigin: true
        )
        guard sessionGeneration == generation, !Task.isCancelled else {
            AuthenticatedMediaStreamProxy.shared.unregister(proxyURL)
            throw CancellationError()
        }

        let ticket = playbackActivity.prepare()
        let duration = item.durationSeconds
        let durationMs = item.durationMs ?? Int((duration ?? 0) * 1000)
        let reportQueue = MediaPlaybackReportQueue { [weak self] event in
            guard let self, self.sessionGeneration == generation else { return }
            let timelineState: PlexTimelineState
            let timeSeconds: Double
            switch event {
            case .started(let seconds):
                timelineState = .playing
                timeSeconds = seconds
            case .progressed(let seconds, let paused):
                timelineState = paused ? .paused : .playing
                timeSeconds = seconds
            case .stopped(let seconds, _):
                timelineState = .stopped
                timeSeconds = seconds
            }
            try? await client.reportTimeline(
                session,
                ratingKey: item.ratingKey,
                state: timelineState,
                timeMs: Int(max(0, timeSeconds) * 1000),
                durationMs: durationMs
            )
            if case .stopped = event, self.playbackActivity.isCurrent(ticket) {
                await self.refresh()
            }
        }
        let activity = playbackActivity
        let tracker = MediaPlaybackTracker(releaseResources: {
            AuthenticatedMediaStreamProxy.shared.unregister(proxyURL)
            if route.method == .hlsTranscode {
                Task { await client.stopTranscode(session, playSessionID: route.playSessionID) }
            }
        }) { event in
            if case .started = event { activity.activate(ticket) }
            reportQueue.enqueue(event)
        }

        let fallbackLoader: ((MediaPlaybackRuntimeState?) async -> MediaPlaybackRequest?)? = route.method == .directPlay
            ? { [weak self] state in
                guard let self, self.sessionGeneration == generation else { return nil }
                do {
                    let hlsRoute = try client.playback(session, item: item, transcodeOnly: true)
                    guard self.sessionGeneration == generation, !Task.isCancelled else { return nil }
                    return try await self.makePlaybackRequest(
                        client: client,
                        session: session,
                        item: item,
                        route: hlsRoute,
                        startSeconds: state?.positionSeconds ?? startSeconds
                    )
                } catch {
                    return nil
                }
            } : nil

        let audioTracks = route.audioStreams.enumerated().map { idx, stream in
            MediaPlaybackSourceTrack(id: stream.index ?? (idx + 1), name: stream.displayTitle ?? stream.language ?? stream.codec ?? "音轨 \(idx + 1)")
        }
        let subtitleTracks = route.subtitleStreams.enumerated().map { idx, stream in
            MediaPlaybackSourceTrack(id: stream.index ?? (idx + 1), name: stream.displayTitle ?? stream.language ?? stream.codec ?? "字幕 \(idx + 1)")
        }
        let episodeNavigationLoader: (() async -> MediaPlaybackEpisodeNavigation?)? =
            (item.type.lowercased() == "episode" ? item.grandparentRatingKey : nil).map { showKey in
                { [weak self] in
                    guard let self, self.sessionGeneration == generation,
                          let rawEpisodes = try? await client.showEpisodes(session, showRatingKey: showKey),
                          self.sessionGeneration == generation, !Task.isCancelled else {
                        return nil
                    }
                let sorted = rawEpisodes.sorted { lhs, rhs in
                    let left = (lhs.parentIndex ?? Int.max, lhs.index ?? Int.max, lhs.title)
                    let right = (rhs.parentIndex ?? Int.max, rhs.index ?? Int.max, rhs.title)
                    if left.0 != right.0 { return left.0 < right.0 }
                    if left.1 != right.1 { return left.1 < right.1 }
                    return left.2.localizedStandardCompare(right.2) == .orderedAscending
                }
                let currentIndex = sorted.firstIndex(where: { $0.ratingKey == item.ratingKey })
                func stepLoader(at index: Int) -> (() async -> MediaPlaybackRequest?)? {
                    guard sorted.indices.contains(index) else { return nil }
                    let target = sorted[index]
                    return { [weak self] in
                        try? await self?.playback(item: target, fromBeginning: true)
                    }
                }
                let episodeItems = sorted.map { candidate in
                    let progress: Double? = {
                        guard let dur = candidate.durationMs, dur > 0,
                              let viewOffset = candidate.viewOffsetMs, viewOffset > 0 else { return nil }
                        return min(max(Double(viewOffset) / Double(dur), 0), 1)
                    }()
                    let option = PlaybackEpisodeOption(
                        id: candidate.ratingKey,
                        seasonNumber: candidate.parentIndex,
                        episodeNumber: candidate.index,
                        title: candidate.title,
                        durationSeconds: candidate.durationSeconds,
                        progress: progress,
                        isPlayed: (candidate.viewCount ?? 0) > 0 && progress == nil,
                        isCurrent: candidate.ratingKey == item.ratingKey
                    )
                    return MediaPlaybackEpisodeItem(option: option) { [weak self] preferences in
                        guard let self,
                              let built = try? await self.playback(item: candidate, fromBeginning: false) else {
                            return nil
                        }
                        return built.applyingEpisodePreferences(preferences)
                    }
                }
                return MediaPlaybackEpisodeNavigation(
                    seriesTitle: item.grandparentTitle,
                    currentEpisodeID: item.ratingKey,
                    introContext: session.username.flatMap { username in
                        PlaybackIntroContext(source: .plex, endpoint: session.endpoint,
                            account: username, serverID: session.serverID, seriesID: showKey,
                            episodeID: item.ratingKey, season: item.parentIndex)
                    },
                    previous: currentIndex.flatMap { stepLoader(at: $0 - 1) },
                    next: currentIndex.flatMap { stepLoader(at: $0 + 1) },
                    episodes: episodeItems
                )
            }
        }
        return MediaPlaybackRequest(
            url: proxyURL,
            title: item.title,
            allowsSelfSignedCertificates: pinnedCertificateData != nil || shouldTrustSelfSigned,
            source: .plex,
            contentKind: .video,
            fileExtensionOverride: route.fileExtension,
            initialPosition: duration.flatMap { $0 > 0 ? min(1, max(0, startSeconds / $0)) : nil },
            totalDurationSeconds: duration,
            isPrivateNetworkRoute: NetworkHostClassifier.isPrivate(client.endpoint.host),
            playbackTracker: tracker,
            compatibilityFallbackRequestLoader: fallbackLoader,
            sourceAudioTracks: audioTracks,
            sourceSubtitleTracks: subtitleTracks,
            playbackTraceID: trace,
            episodeNavigationLoader: episodeNavigationLoader,
            chapters: item.playbackChapters,
            localResumeKey: resumeKey(item: item, session: session)
        )
    }

    private func activate(session: PlexServerSession, client: PlexClient) async throws {
        sessionGeneration = UUID()
        self.session = session
        self.activeClient = client
        try await loadCatalog(session: session, client: client)
    }

    private func loadCatalog(session: PlexServerSession, client: PlexClient) async throws {
        async let sectionsTask = client.sections(session)
        async let continueTask = client.continueWatching(session, count: 20)
        let fetchedSections = try await sectionsTask
        let fetchedContinue = (try? await continueTask) ?? []
        sections = fetchedSections.filter(\.isVideoLibrary)
        continueWatching = fetchedContinue.filter(\.isPlayableVideo)
    }

    private func resumeKey(item: PlexMediaItem, session: PlexServerSession) -> String {
        "plex:" + LocalPlaybackResumeStore.key(
            server: session.endpoint,
            account: session.username ?? session.clientIdentifier,
            path: session.serverID + "/" + item.ratingKey,
            byteLength: nil,
            modifiedAt: nil
        )
    }
}
