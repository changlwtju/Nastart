import Foundation
import NetworkMedia
import UIKit

@MainActor
final class EmbyLibraryStore: ObservableObject {
    @Published private(set) var session: EmbySession?
    @Published private(set) var libraries: [EmbyMediaEntry] = []
    @Published private(set) var resumeItems: [EmbyMediaEntry] = []
    @Published var searchQuery = ""
    @Published private(set) var searchResults: [EmbyMediaEntry] = []
    @Published private(set) var isSearching = false
    @Published private(set) var isLoading = false
    @Published private(set) var errorKey: String?
    @Published private(set) var pendingItemActions: Set<String> = []
    @Published private(set) var favoritesRevision = 0
    @Published private var itemUserData: [String: EmbyMediaEntry.PlaybackUserData] = [:]
    private var userDataRevision = 0
    private let endpoint: URL
    private let certificate: Data?
    private var activeClient: EmbyClient?
    private var refreshTask: Task<Void, Never>?
    private var sessionGeneration = UUID()
    private let playbackActivity = PlaybackActivityScope()

    init(endpoint: URL, acceptsPinnedCertificate: Bool) {
        self.endpoint = endpoint
        certificate = acceptsPinnedCertificate
            ? CertificatePinStore.shared.trustedCertificateData(host: endpoint.host, port: endpoint.port) : nil
    }

    func restore() async {
        guard session == nil else { return }
        await runConnection {
            for target in EmbyClient.endpoints(startingAt: endpoint) {
                guard let saved = try KeychainStore.shared.loadEmbySession(endpoint: target) else { continue }
                let client = try makeClient(target)
                do {
                    let views = try await client.restore(saved)
                    try Task.checkCancellation()
                    activate(saved, client: client, views: views)
                    await refreshResume()
                    return
                } catch EmbyClient.Failure.http(401) {
                    try Task.checkCancellation()
                    try KeychainStore.shared.clearEmbySession(endpoint: target)
                    throw EmbyClient.Failure.http(401)
                }
            }
        }
    }

    func signIn(username: String, password: String) async {
        await runConnection {
            let client = try await verifiedClient()
            let connected = try await client.signIn(username: username, password: password)
            try await save(connected, client: client)
        }
    }

    func users(apiKey: String) async -> [EmbyClient.User] {
        var users: [EmbyClient.User] = []
        await runConnection {
            let client = try await verifiedClient()
            users = try await client.users(apiKey: apiKey)
            if users.isEmpty { throw EmbyClient.Failure.invalidCredentials }
        }
        return users
    }

    func signIn(apiKey: String, userID: String) async {
        await runConnection {
            let client = try await verifiedClient()
            let connected = try await client.signIn(apiKey: apiKey, userID: userID)
            try await save(connected, client: client)
        }
    }

    func disconnect() async {
        let currentSession = session
        let currentClient = activeClient
        isLoading = false
        errorKey = nil
        clearActiveSession()
        if let currentSession {
            try? KeychainStore.shared.clearEmbySession(endpoint: currentSession.endpoint)
            try? await currentClient?.logout(currentSession)
        }
    }

    func refresh() async {
        if let refreshTask {
            await refreshTask.value
            return
        }
        guard session != nil, !isLoading, !Task.isCancelled else { return }

        // SwiftUI can cancel the pull-to-refresh waiter while replacing its
        // scroll content. Both entry points wait on the same session-owned work.
        let generation = sessionGeneration
        let task = Task { [weak self] in
            guard let self, self.sessionGeneration == generation, !Task.isCancelled else { return }
            self.errorKey = nil
            defer {
                if self.sessionGeneration == generation { self.refreshTask = nil }
            }
            do {
                self.libraries = try await self.withSession { client, session in
                    let views = try await client.restore(session)
                    return Self.videoLibraries(views)
                }
                await self.refreshResume()
            } catch {
                if self.sessionGeneration == generation, !Task.isCancelled {
                    self.errorKey = Self.message(for: error)
                }
            }
        }
        refreshTask = task
        await task.value
    }

    func items(in parentID: String?, start: Int) async throws -> EmbyClient.Page {
        let revision = userDataRevision
        let page = try await withSession {
            try await $0.items($1, parentID: parentID, start: start, favoritesOnly: parentID == nil)
        }
        refreshCachedUserData(from: page.Items, revision: revision)
        return page
    }

    func runSearch() async {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchResults = []
            return
        }
        isSearching = true
        errorKey = nil
        defer { isSearching = false }
        let revision = userDataRevision
        do {
            let page = try await withSession { try await $0.items($1, limit: 60, searchTerm: trimmed) }
            refreshCachedUserData(from: page.Items, revision: revision)
            searchResults = page.Items.filter { $0.isFolder || $0.isVideo }
        } catch let failure as EmbyClient.Failure {
            if !Task.isCancelled { errorKey = Self.message(for: failure) }
        } catch {
            if !Task.isCancelled { errorKey = Self.message(for: error) }
        }
    }

    func detail(_ item: EmbyMediaEntry) async throws -> EmbyMediaEntry {
        let revision = userDataRevision
        let detail = try await withSession { try await $0.detail($1, itemID: item.id) }
        refreshCachedUserData(from: [detail], revision: revision)
        return presentedItem(detail)
    }

    private func refreshCachedUserData(from items: [EmbyMediaEntry], revision: Int) {
        guard revision == userDataRevision, !itemUserData.isEmpty else { return }
        for item in items {
            if !pendingItemActions.contains(item.id), let current = itemUserData[item.id],
               let fresh = item.UserData, fresh != current {
                itemUserData[item.id] = fresh
            }
        }
    }

    func presentedItem(_ item: EmbyMediaEntry) -> EmbyMediaEntry {
        itemUserData[item.id].map { item.applyingUserData($0) } ?? item
    }

    func updateItem(_ item: EmbyMediaEntry, action: EmbyClient.ItemAction) async throws {
        guard let session, pendingItemActions.insert(item.id).inserted else { return }
        let generation = sessionGeneration
        userDataRevision += 1
        defer {
            if sessionGeneration == generation { pendingItemActions.remove(item.id) }
        }

        let data = try await withSession { try await $0.updateItem($1, itemID: item.id, action: action) }
        userDataRevision += 1
        itemUserData[item.id] = presentedItem(item).UserData?.applying(data, action: action) ?? data

        switch action {
        case .favorite:
            favoritesRevision += 1
        case .played:
            let key = resumeKey(item, session: session)
            let resume = LocalPlaybackResumeStore.shared
            if let old = resume.entry(for: key) {
                // Keep track preferences while retiring a pre-mutation bookmark.
                let seconds = Double(max(0, data.PlaybackPositionTicks ?? 0)) / 10_000_000
                resume.save(key: key, position: seconds, duration: old.durationSeconds,
                            audioTrackID: old.audioTrackID, subtitleTrackID: old.subtitleTrackID,
                            subtitlesDisabled: old.subtitlesDisabled)
            }
            if resumeTicks(item) == 0 { resumeItems.removeAll { $0.id == item.id } }
            await refreshResume()
        }
    }

    func artwork(_ item: EmbyMediaEntry, maxWidth: Int = 720) async throws -> UIImage? {
        let data = try await withSession { try await $0.artwork($1, item: item, maxWidth: maxWidth) }
        return data.flatMap(UIImage.init(data:))
    }

    func logo(_ item: EmbyMediaEntry) async -> UIImage? {
        guard let data = try? await withSession({ try await $0.logo($1, item: item) }) else { return nil }
        return UIImage(data: data)
    }

    func livePreviewSource(_ item: EmbyMediaEntry, allowClip: Bool) async -> MediaLivePreviewSource? {
        guard certificate == nil, let (client, session) = try? connected() else { return nil }
        return await client.livePreviewSource(session, item: item, allowClip: allowClip)
    }

    func resumeTicks(_ item: EmbyMediaEntry) -> Int {
        let local = session.flatMap { LocalPlaybackResumeStore.shared.entry(for: resumeKey(item, session: $0)) }
        return EmbyResumePosition.ticks(for: presentedItem(item), localPosition: local?.positionSeconds, localUpdatedAt: local?.updatedAt)
    }

    func playback(_ item: EmbyMediaEntry, fromBeginning: Bool) async throws -> MediaPlaybackRequest {
        let generation = sessionGeneration
        let current = try await detail(item)
        guard sessionGeneration == generation, !Task.isCancelled else { throw CancellationError() }
        let ticks = fromBeginning ? 0 : resumeTicks(current)
        return try await withSession { client, session in
            let playback = try await client.playback(session, itemID: current.id)
            guard sessionGeneration == generation, !Task.isCancelled else { throw CancellationError() }
            return try await playbackRequest(client: client, session: session, item: current,
                                             playback: playback, position: Double(ticks) / 10_000_000)
        }
    }

    private func playbackRequest(client: EmbyClient, session: EmbySession, item: EmbyMediaEntry,
                                 playback: EmbyClient.Playback, position: Double) async throws -> MediaPlaybackRequest {
        // The shared proxy keeps the token away from the renderer and attaches
        // authentication to same-origin HLS child requests.
        let trace = String(UUID().uuidString.prefix(8))
        let generation = sessionGeneration
        let url = try await AuthenticatedMediaStreamProxy.shared.register(
            upstreamURL: playback.url, filename: "emby-video" + (playback.fileExtension.isEmpty ? "" : "." + playback.fileExtension),
            allowsSelfSignedCertificates: certificate != nil, playbackTraceID: trace, confinesUpstreamOrigin: true)
        guard sessionGeneration == generation, !Task.isCancelled else {
            AuthenticatedMediaStreamProxy.shared.unregister(url)
            throw CancellationError()
        }
        let ticket = playbackActivity.prepare()
        let key = resumeKey(item, session: session)
        let duration = item.duration
        let queue = MediaPlaybackReportQueue { [weak self] event in
            guard let self, self.sessionGeneration == generation else { return }
            let report: EmbyClient.PlaybackEvent
            switch event {
            case .started(let seconds):
                report = .start(positionTicks: PlaybackPositionPolicy.ticks(for: seconds))
            case .progressed(let seconds, let paused):
                report = .progress(positionTicks: PlaybackPositionPolicy.ticks(for: seconds), paused: paused)
            case .stopped(let seconds, let failed):
                report = .stop(positionTicks: PlaybackPositionPolicy.ticks(for: seconds), failed: failed)
            }
            do {
                try await client.report(report, session: session, itemID: item.id, playback: playback)
                if case .stopped = event, self.playbackActivity.isCurrent(ticket) { await self.refreshResume() }
            } catch {
                let status: String
                if case EmbyClient.Failure.http(let code) = error { status = String(code) } else { status = "unavailable" }
                DiagnosticLogStore.shared.record(.warning, categoryKey: "diagnostics.category.media",
                    messageKey: "emby.playback.report_failed", details: ["status": status])
            }
        }
        let activity = playbackActivity
        let tracker = MediaPlaybackTracker(releaseResources: {
            AuthenticatedMediaStreamProxy.shared.unregister(url)
            if playback.method == .transcode {
                Task { try? await client.stopTranscoding(playback, session: session) }
            }
        }) { event in
            if case .started = event { activity.activate(ticket) }
            queue.enqueue(event)
        }

        let fallback: ((MediaPlaybackRuntimeState?) async -> MediaPlaybackRequest?)? = playback.method == .direct
            ? { [weak self] state in
                guard let self, self.sessionGeneration == generation else { return nil }
                do {
                    let negotiated = try await client.playback(session, itemID: item.id, transcodeOnly: true,
                                                               mediaSourceID: playback.mediaSourceID)
                    guard self.sessionGeneration == generation, !Task.isCancelled else { return nil }
                    return try await self.playbackRequest(client: client, session: session, item: item,
                        playback: negotiated, position: state?.positionSeconds ?? position)
                } catch { return nil }
            } : nil

        let audio = playback.tracks.filter { $0.`Type` == "Audio" }.compactMap(Self.sourceTrack)
        let subtitles = playback.tracks.filter { $0.`Type` == "Subtitle" && $0.IsExternal != true }.compactMap(Self.sourceTrack)
        let episodeNavigationLoader: (() async -> MediaPlaybackEpisodeNavigation?)? =
            (item.`Type` == .episode ? item.SeriesId : nil).map { seriesID in
                { [weak self] in
                    guard let self, self.sessionGeneration == generation,
                          let rawEpisodes = try? await client.episodes(session, seriesID: seriesID),
                          self.sessionGeneration == generation, !Task.isCancelled else {
                        return nil
                    }
                let sorted = rawEpisodes.sorted { lhs, rhs in
                    let left = (lhs.ParentIndexNumber ?? Int.max, lhs.IndexNumber ?? Int.max, lhs.Name)
                    let right = (rhs.ParentIndexNumber ?? Int.max, rhs.IndexNumber ?? Int.max, rhs.Name)
                    if left.0 != right.0 { return left.0 < right.0 }
                    if left.1 != right.1 { return left.1 < right.1 }
                    return left.2.localizedStandardCompare(right.2) == .orderedAscending
                }
                let currentIndex = sorted.firstIndex(where: { $0.id == item.id })
                func stepLoader(at index: Int) -> (() async -> MediaPlaybackRequest?)? {
                    guard sorted.indices.contains(index) else { return nil }
                    let target = sorted[index]
                    return { @MainActor [weak self] in
                        guard let self, self.sessionGeneration == generation, !Task.isCancelled else { return nil }
                        return try? await self.playback(target, fromBeginning: true)
                    }
                }
                let episodeItems = sorted.map { candidate in
                    let ticks = candidate.UserData?.PlaybackPositionTicks ?? 0
                    let progress: Double? = {
                        if let pct = candidate.UserData?.PlayedPercentage, pct.isFinite {
                            return min(max(pct / 100, 0), 1)
                        }
                        if let run = candidate.RunTimeTicks, run > 0, ticks > 0 {
                            return min(max(Double(ticks) / Double(run), 0), 1)
                        }
                        return nil
                    }()
                    let option = PlaybackEpisodeOption(
                        id: candidate.id,
                        seasonNumber: candidate.ParentIndexNumber,
                        episodeNumber: candidate.IndexNumber,
                        title: candidate.Name,
                        durationSeconds: candidate.duration,
                        progress: progress,
                        isPlayed: candidate.UserData?.Played == true,
                        isCurrent: candidate.id == item.id
                    )
                    return MediaPlaybackEpisodeItem(option: option) { [weak self] preferences in
                        guard let self, self.sessionGeneration == generation, !Task.isCancelled,
                              let built = try? await self.playback(candidate, fromBeginning: false) else {
                            return nil
                        }
                        return built.applyingEpisodePreferences(preferences)
                    }
                }
                return MediaPlaybackEpisodeNavigation(
                    currentEpisodeID: item.id,
                    introContext: PlaybackIntroContext(source: .emby, endpoint: session.endpoint,
                        account: session.userID, serverID: session.serverID, seriesID: seriesID,
                        episodeID: item.id, mediaVersion: playback.mediaSourceID, season: item.ParentIndexNumber),
                    previous: currentIndex.flatMap { stepLoader(at: $0 - 1) },
                    next: currentIndex.flatMap { stepLoader(at: $0 + 1) },
                    episodes: episodeItems
                )
            }
        }
        return MediaPlaybackRequest(url: url, title: item.Name, source: .emby, contentKind: .video,
            fileExtensionOverride: playback.fileExtension,
            initialPosition: duration.map { position / $0 }, totalDurationSeconds: duration,
            isPrivateNetworkRoute: NetworkHostClassifier.isPrivate(client.endpoint.host),
            playbackTracker: tracker, compatibilityFallbackRequestLoader: fallback,
            sourceAudioTracks: audio, sourceSubtitleTracks: subtitles, playbackTraceID: trace,
            episodeNavigationLoader: episodeNavigationLoader,
            chapters: item.playbackChapters,
            localResumeKey: key)
    }

    private static func sourceTrack(_ track: EmbyMediaTrack) -> MediaPlaybackSourceTrack? {
        guard let index = track.Index, index >= 0 else { return nil }
        return .init(id: index, name: track.DisplayTitle ?? track.Title ?? track.Language ?? track.Codec ?? String(index))
    }

    private func resumeKey(_ item: EmbyMediaEntry, session: EmbySession) -> String {
        "emby:" + LocalPlaybackResumeStore.key(server: session.endpoint, account: session.userID,
            path: session.serverID + "/" + item.id, byteLength: nil, modifiedAt: nil)
    }

    private func refreshResume() async {
        guard let (client, session) = try? connected() else { return }
        let generation = sessionGeneration
        let revision = userDataRevision
        if let page = try? await client.items(session, limit: 16, resuming: true),
           sessionGeneration == generation, userDataRevision == revision, !Task.isCancelled {
            refreshCachedUserData(from: page.Items, revision: revision)
            resumeItems = page.Items.filter { $0.isVideo && resumeTicks($0) > 0 }
        }
    }

    private func save(_ session: EmbySession, client: EmbyClient) async throws {
        let views = try await client.views(session)
        try Task.checkCancellation()
        try KeychainStore.shared.saveEmbySession(session)
        activate(session, client: client, views: views)
        await refreshResume()
    }

    private func activate(_ session: EmbySession, client: EmbyClient, views: [EmbyMediaEntry]) {
        sessionGeneration = UUID()
        itemUserData.removeAll()
        pendingItemActions.removeAll()
        self.session = session
        activeClient = client
        libraries = Self.videoLibraries(views)
    }

    private static func videoLibraries(_ views: [EmbyMediaEntry]) -> [EmbyMediaEntry] {
        views.filter { $0.isFolder && !["music", "audiobooks", "books", "photos"].contains($0.CollectionType ?? "") }
    }

    private func clearActiveSession() {
        refreshTask?.cancel()
        refreshTask = nil
        playbackActivity.invalidate()
        sessionGeneration = UUID()
        session = nil
        activeClient = nil
        itemUserData.removeAll()
        pendingItemActions.removeAll()
        libraries = []
        resumeItems = []
        searchResults = []
        searchQuery = ""
    }

    private func connected() throws -> (EmbyClient, EmbySession) {
        guard let activeClient, let session else { throw EmbyClient.Failure.invalidCredentials }
        return (activeClient, session)
    }

    private func withSession<T>(_ work: (EmbyClient, EmbySession) async throws -> T) async throws -> T {
        let (client, session) = try connected()
        let generation = sessionGeneration
        do {
            let result = try await work(client, session)
            guard sessionGeneration == generation, !Task.isCancelled else { throw CancellationError() }
            return result
        } catch let failure as EmbyClient.Failure {
            if sessionGeneration == generation, !Task.isCancelled,
               failure == .http(401) || failure == .wrongServer {
                if failure == .http(401) { try KeychainStore.shared.clearEmbySession(endpoint: session.endpoint) }
                clearActiveSession()
                errorKey = Self.message(for: failure)
            }
            throw failure
        }
    }

    private func verifiedClient() async throws -> EmbyClient {
        var lastError: Error = EmbyClient.Failure.wrongServer
        for target in EmbyClient.endpoints(startingAt: endpoint) {
            try Task.checkCancellation()
            let client = try makeClient(target)
            do {
                _ = try await client.serverIdentity()
                return client
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private func makeClient(_ target: URL) throws -> EmbyClient {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1"
        return try EmbyClient(endpoint: target, deviceID: KeychainStore.shared.embyDeviceID(),
                              version: version, trustedCertificate: certificate)
    }

    private func runConnection(_ work: () async throws -> Void) async {
        guard !isLoading else { return }
        isLoading = true
        errorKey = nil
        defer { isLoading = false }
        do { try await work() }
        catch { if !Task.isCancelled { errorKey = Self.message(for: error) } }
    }

    static func message(for error: Error) -> String {
        switch error {
        case EmbyClient.Failure.wrongServer: return "emby.error.wrong_server"
        case EmbyClient.Failure.http(401), EmbyClient.Failure.http(403), EmbyClient.Failure.invalidCredentials:
            return "emby.error.authorization"
        case EmbyClient.Failure.noPlayableStream: return "emby.error.playback"
        case is KeychainStoreError: return "keychain.save_failed"
        default: return "emby.error.connection"
        }
    }
}
