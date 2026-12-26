import ImageIO
import NetworkMedia
import SwiftUI
import UIKit

/// Browsing mode inside the native Synology Audio Station library view.
enum AudioStationTab: String, CaseIterable, Identifiable {
    case albums
    case folders
    case songs
    case artists
    case playlists

    var id: String { rawValue }

    var title: String {
        switch self {
        case .albums: return "专辑"
        case .folders: return "文件夹"
        case .songs: return "歌曲"
        case .artists: return "艺术家"
        case .playlists: return "播放列表"
        }
    }
}

struct AudioStationPlaylistArtworkTile: Identifiable, Hashable {
    let id: String
    let image: UIImage

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Manages explicit Audio Station authorization, pass-through settings, and catalog loading.
@MainActor
final class AudioStationStore: ObservableObject {
    @Published private(set) var session: AudioStationSession? {
        didSet {
            if oldValue != session {
                if oldValue?.username != session?.username || oldValue?.baseURL != session?.baseURL {
                    authorizationGeneration = UUID()
                }
                invalidatePlayedArtworkProofs()
                cachedPlaylistSongs.removeAll()
                playlistArtworkTiles.removeAll()
                playlistArtworkCache.removeAll()
                playlistArtworkInFlight.values.forEach { $0.cancel() }
                playlistArtworkInFlight.removeAll()
                syncFavoritesForCurrentSession()
            }
        }
    }
    @Published private(set) var isAuthorizing = false
    @Published private(set) var isLoadingContent = false
    @Published private(set) var errorMessage: String?
    @Published var passthrough: AudioStationPassthroughPreferences {
        didSet {
            #if DEBUG
            if offlineClient != nil { return }
            #endif
            passthrough.save()
        }
    }
    @Published var selectedTab: AudioStationTab = .albums
    @Published var searchText = ""
    @Published private(set) var albums: [AudioStationAlbum] = []
    @Published private(set) var songs: [AudioStationSong] = []
    @Published private(set) var artists: [AudioStationArtist] = []
    @Published private(set) var playlists: [AudioStationPlaylist] = []
    @Published private(set) var folderBreadcrumbs: [AudioStationFolderEntry] = []
    @Published private(set) var folderEntries: [AudioStationFolderEntry] = []
    @Published private(set) var favoriteSongIDs: Set<String> = []
    @Published private(set) var recentRecords: [AudioRecentSongRecord] = []
    @Published private(set) var cachedPlaylistSongs: [String: [AudioStationSong]] = [:]
    @Published private(set) var playlistArtworkTiles: [String: [AudioStationPlaylistArtworkTile]] = [:]
    @Published private(set) var hasMoreActiveTab = false
    @Published private(set) var hasMoreAlbums = false
    @Published private(set) var hasMoreSongs = false
    @Published private(set) var hasMoreArtists = false
    @Published private(set) var hasMorePlaylists = false
    @Published private(set) var hasMoreFolders = false
    @Published private(set) var isLoadingMore = false

    private static let pageSize = 200
    private static let maxCollectionPages = 20

    private(set) var initialServer: URL?
    private(set) var allowsSelfSignedCertificates: Bool
    private let resumeStore: LocalPlaybackResumeStore
    private let playedArtworkCache: AudioStationPlayedArtworkCache
    private let favoritesStore: AudioStationLocalFavoritesStore
    private let recentStore: AudioRecentPlaybackStore
    private var artworkProofs: [AudioStationPlayedArtworkProof.Directory: AudioStationPlayedArtworkProof] = [:]
    private var albumProofLoads: [AudioStationPlayedArtworkProof.Directory: UUID] = [:]
    @Published private var playedAlbumArtwork: [AudioStationPlayedArtworkProof.Directory: AudioStationPlayedArtwork] = [:]
    private var playedSongArtwork: [String: (generation: UUID, sessionKey: String, artwork: AudioStationPlayedArtwork)] = [:]
    private var playlistArtworkCache: [String: (auth: UUID, scopeKey: String, songIDs: [String], tiles: [AudioStationPlaylistArtworkTile])] = [:]
    private var playlistArtworkInFlight: [String: Task<Void, Never>] = [:]
    private(set) var authorizationGeneration = UUID()
    private var authorizingEndpoint: URL?
    private var loadGeneration = UUID()
    private var folderNavigation = AudioStationFolderNavigationState()
    @Published private(set) var isLoadingFolders = false
    private nonisolated(unsafe) var cachedURLSessions: [String: URLSession] = [:]
    #if DEBUG
    private var offlineClient: AudioStationClient?
    private var offlinePlaybackURL: URL?
    private var testingClientFactory: ((URL, DSMSession?, String) -> AudioStationClient)?
    private var testingArtworkSession: URLSession?
    private lazy var offlineArtworkSession = AudioStationArtworkFixtureProtocol.session()
    var usesOfflineFixture: Bool { offlineClient != nil }
    #endif

    init(initialServer: URL? = nil, allowsSelfSignedCertificates: Bool = false) {
        self.initialServer = initialServer
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        resumeStore = .shared
        playedArtworkCache = .shared
        favoritesStore = .shared
        recentStore = .shared
        self.passthrough = AudioStationPassthroughPreferences.load()
        syncFavoritesForCurrentSession()
    }
    #if DEBUG
    init(offlineClient: AudioStationClient, resumeStore: LocalPlaybackResumeStore = .shared,
         playedArtworkCache: AudioStationPlayedArtworkCache = .init(directory: nil),
         favoritesStore: AudioStationLocalFavoritesStore? = nil,
         recentStore: AudioRecentPlaybackStore? = nil,
         authorization: AudioStationSession = AudioStationSession(baseURL: URL(string: "http://127.0.0.1:1/")!,
            sid: "fixture", username: "fixture"),
         offlinePlaybackURL: URL? = nil,
         testingArtworkSession: URLSession? = nil) {
        initialServer = nil
        allowsSelfSignedCertificates = false
        self.resumeStore = resumeStore
        self.playedArtworkCache = playedArtworkCache
        self.testingArtworkSession = testingArtworkSession
        if let favoritesStore {
            self.favoritesStore = favoritesStore
        } else {
            let suite = "audiostation.offline.favorites.\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            self.favoritesStore = AudioStationLocalFavoritesStore(defaults: defaults)
        }
        if let recentStore {
            self.recentStore = recentStore
        } else {
            let recentSuite = "audiostation.offline.recents.\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: recentSuite)!
            defaults.removePersistentDomain(forName: recentSuite)
            self.recentStore = AudioRecentPlaybackStore(defaults: defaults)
        }
        passthrough = .init()
        self.offlineClient = offlineClient
        self.offlinePlaybackURL = offlinePlaybackURL
        session = authorization
        syncFavoritesForCurrentSession()
    }

    func seedTestingSession(_ session: AudioStationSession?) {
        self.session = session
    }

    func setTestingClientFactory(_ factory: ((URL, DSMSession?, String) -> AudioStationClient)?) {
        testingClientFactory = factory
    }

    func setTestingArtworkSession(_ session: URLSession?) {
        testingArtworkSession = session
    }
    #endif

    deinit {
        cachedURLSessions.values.forEach { $0.finishTasksAndInvalidate() }
    }

    var effectiveDeliveryMode: AudioStationDeliveryMode {
        let isCellular = PlaybackNetworkObserver.shared.snapshot().playbackContext?.networkClass == .cellular
        return passthrough.effectiveMode(isCellularNetwork: isCellular)
    }

    func effectiveTargetURL(
        for dsmSession: DSMSession?,
        preferredEndpoint: URL? = nil,
        networkKind: PlaybackConnectionKind = PlaybackNetworkObserver.shared.connectionKind()
    ) -> URL? {
        evaluateTargetRoute(
            for: dsmSession,
            preferredEndpoint: preferredEndpoint,
            networkKind: networkKind
        ).targetURL
    }

    func evaluateTargetRoute(
        for dsmSession: DSMSession?,
        preferredEndpoint: URL? = nil,
        networkKind: PlaybackConnectionKind = PlaybackNetworkObserver.shared.connectionKind()
    ) -> AudioStationRouteResolution {
        #if DEBUG
        if offlineClient != nil {
            let current = session?.baseURL ?? initialServer
            let isPrivate = NetworkHostClassifier.isPrivate(current?.host)
            return AudioStationRouteResolution(
                targetURL: current,
                status: .kept,
                reason: .offlineFixture,
                fromPrivate: isPrivate,
                toPrivate: isPrivate
            )
        }
        #endif
        return AudioStationEndpointResolver.evaluate(
            preferredEndpoint: preferredEndpoint ?? initialServer,
            activeSessionURL: session?.baseURL,
            dsmSession: dsmSession,
            networkKind: networkKind
        )
    }

    func refreshEndpointIfNeeded(
        dsmSession: DSMSession?,
        preferredEndpoint: URL? = nil,
        preferredAllowsSelfSigned: Bool? = nil,
        networkKind: PlaybackConnectionKind = PlaybackNetworkObserver.shared.connectionKind()
    ) async {
        #if DEBUG
        if offlineClient != nil { return }
        #endif
        let resolution = evaluateTargetRoute(
            for: dsmSession,
            preferredEndpoint: preferredEndpoint,
            networkKind: networkKind
        )
        let resolvedTarget = resolution.targetURL
        if let resolvedTarget {
            let matchesPreferred = preferredEndpoint.map {
                AudioStationPlaybackDiagnostics.isSameOrigin($0, resolvedTarget)
            } ?? false
            initialServer = resolvedTarget
            if matchesPreferred, let preferredAllowsSelfSigned {
                allowsSelfSignedCertificates = preferredAllowsSelfSigned
            } else {
                allowsSelfSignedCertificates = ServiceCertificatePolicy.allowsBypass(
                    for: resolvedTarget,
                    session: dsmSession
                )
            }
        }
        if resolution.status == .failed {
            if let currentSession = session, NetworkHostClassifier.isPrivate(currentSession.baseURL.host) {
                invalidateCachedSession()
                session = nil
            }
            AudioStationPlaybackDiagnostics.record(
                "route-reselection-failed",
                endpoint: (preferredEndpoint ?? session?.baseURL ?? dsmSession?.baseURL) ?? URL(string: "https://invalid.local")!,
                result: "status=failed reason=\(resolution.reason.rawValue) fromPrivate=\(resolution.fromPrivate) toPrivate=\(resolution.toPrivate) network=\(AudioStreamSpecTelemetry.networkLabel(for: networkKind))"
            )
            errorMessage = AudioStationError.invalidAddress.localizedDescription
            return
        }
        guard let dsmSession else { return }
        guard let currentSession = session else {
            await verifyUsingNAS(dsmSession, networkKind: networkKind)
            return
        }
        guard let resolvedTarget,
              !AudioStationPlaybackDiagnostics.isSameOrigin(currentSession.baseURL, resolvedTarget)
        else {
            if let anchor = resolvedTarget ?? currentSession.baseURL as URL? {
                AudioStationPlaybackDiagnostics.record(
                    "route-kept",
                    endpoint: anchor,
                    result: "status=not-reselected reason=\(resolution.reason.rawValue) fromPrivate=\(resolution.fromPrivate) toPrivate=\(resolution.toPrivate) network=\(AudioStreamSpecTelemetry.networkLabel(for: networkKind))"
                )
            }
            return
        }
        AudioStationPlaybackDiagnostics.record(
            "route-reselection",
            endpoint: resolvedTarget,
            result: "status=reselected reason=\(resolution.reason.rawValue) fromPrivate=\(NetworkHostClassifier.isPrivate(currentSession.baseURL.host)) toPrivate=\(NetworkHostClassifier.isPrivate(resolvedTarget.host)) network=\(AudioStreamSpecTelemetry.networkLabel(for: networkKind))"
        )
        invalidateCachedSession()
        if let authorizingEndpoint,
           !AudioStationPlaybackDiagnostics.isSameOrigin(authorizingEndpoint, resolvedTarget) {
            authorizationGeneration = UUID()
            self.authorizingEndpoint = nil
            isAuthorizing = false
        }
        await verifyUsingNAS(dsmSession, networkKind: networkKind)
    }

    func verifyUsingNAS(
        _ dsmSession: DSMSession?,
        networkKind: PlaybackConnectionKind = PlaybackNetworkObserver.shared.connectionKind()
    ) async {
        guard let dsmSession else {
            errorMessage = nil
            return
        }
        let resolution = evaluateTargetRoute(for: dsmSession, networkKind: networkKind)
        guard resolution.status != .failed, let targetURL = resolution.targetURL ?? dsmSession.baseURL as URL? else {
            invalidateCachedSession()
            session = nil
            AudioStationPlaybackDiagnostics.record(
                "route-reselection-failed",
                endpoint: (session?.baseURL ?? dsmSession.baseURL),
                result: "status=failed reason=\(resolution.reason.rawValue) network=\(AudioStreamSpecTelemetry.networkLabel(for: networkKind))"
            )
            errorMessage = AudioStationError.invalidAddress.localizedDescription
            return
        }
        AudioStationPlaybackDiagnostics.record("dsm-session", endpoint: dsmSession.baseURL, result: "saved-session")
        AudioStationPlaybackDiagnostics.record("audio-station-endpoint", endpoint: targetURL, result: "authorization-target")
        if isAuthorizing,
           let authorizingEndpoint,
           AudioStationPlaybackDiagnostics.isSameOrigin(authorizingEndpoint, targetURL) {
            return
        }
        if let existing = session,
           !AudioStationPlaybackDiagnostics.isSameOrigin(existing.baseURL, targetURL) {
            invalidateCachedSession()
            session = nil
        }
        let authorization = UUID()
        authorizationGeneration = authorization
        authorizingEndpoint = targetURL
        isAuthorizing = true
        errorMessage = nil
        defer {
            if authorizationGeneration == authorization {
                isAuthorizing = false
                authorizingEndpoint = nil
            }
        }
        do {
            let client = makeClient(for: targetURL, dsmSession: dsmSession)
            let verified = try await client.verifySession(
                baseURL: targetURL,
                sid: dsmSession.sid,
                username: dsmSession.account
            )
            guard authorizationGeneration == authorization, !Task.isCancelled else { return }
            session = verified
            AudioStationPlaybackDiagnostics.record("audio-station-endpoint", endpoint: verified.baseURL, result: "verified")
            await loadOverview(dsmSession: dsmSession)
        } catch {
            guard authorizationGeneration == authorization, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            let code = AudioStationPlaybackDiagnostics.result(for: error)
            AudioStationPlaybackDiagnostics.record(
                "route-reselection-failed",
                endpoint: targetURL,
                result: "status=failed reason=\(code) network=\(AudioStreamSpecTelemetry.networkLabel(for: networkKind))"
            )
            errorMessage = error.localizedDescription
        }
    }

    func signInStandalone(serverText: String, username: String, password: String, otp: String, dsmSession: DSMSession?) async {
        guard let url = normalizeURL(serverText) else {
            errorMessage = AudioStationError.invalidAddress.localizedDescription
            return
        }
        AudioStationPlaybackDiagnostics.record("audio-station-endpoint", endpoint: url, result: "standalone-target")
        guard !isAuthorizing else { return }
        let authorization = UUID()
        authorizationGeneration = authorization
        isAuthorizing = true
        errorMessage = nil
        defer { if authorizationGeneration == authorization { isAuthorizing = false } }
        do {
            let client = makeClient(for: url, dsmSession: dsmSession)
            let verified = try await client.signIn(
                baseURL: url,
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                otpCode: otp
            )
            guard authorizationGeneration == authorization, !Task.isCancelled else { return }
            session = verified
            AudioStationPlaybackDiagnostics.record("audio-station-endpoint", endpoint: verified.baseURL, result: "verified")
            await loadOverview(dsmSession: dsmSession)
        } catch {
            guard authorizationGeneration == authorization, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func disconnect() {
        invalidateCachedSession()
        authorizationGeneration = UUID()
        loadGeneration = UUID()
        isAuthorizing = false
        isLoadingContent = false
        session = nil
        albums = []
        songs = []
        artists = []
        playlists = []
        folderEntries = []
        folderBreadcrumbs = []
        hasMoreActiveTab = false
        hasMoreAlbums = false
        hasMoreSongs = false
        hasMoreArtists = false
        hasMorePlaylists = false
        hasMoreFolders = false
        isLoadingMore = false
        isLoadingFolders = false
        folderNavigation.reset()
        cachedPlaylistSongs.removeAll()
        playlistArtworkTiles.removeAll()
        playlistArtworkCache.removeAll()
        playlistArtworkInFlight.values.forEach { $0.cancel() }
        playlistArtworkInFlight.removeAll()
        syncFavoritesForCurrentSession()
        errorMessage = nil
    }

    private func invalidateCachedSession() {
        cachedURLSessions.values.forEach { $0.finishTasksAndInvalidate() }
        cachedURLSessions.removeAll()
    }

    func hasMore(for tab: AudioStationTab) -> Bool {
        switch tab {
        case .albums: return hasMoreAlbums
        case .songs: return hasMoreSongs
        case .artists: return hasMoreArtists
        case .folders: return hasMoreFolders
        case .playlists: return hasMorePlaylists
        }
    }

    /// Concurrently loads initial albums, songs, artists, playlists, and root folders
    /// so the home carousel, 4-tile statistics, and shelves populate together.
    private func invalidatePlayedArtworkProofs() {
        artworkProofs.removeAll()
        playedAlbumArtwork.removeAll()
        playedSongArtwork.removeAll()
        albumProofLoads.removeAll()
    }

    func loadOverview(dsmSession: DSMSession? = nil) async {
        guard let session else { return }
        let request = UUID()
        loadGeneration = request
        isLoadingMore = false
        isLoadingContent = true
        errorMessage = nil
        defer { if loadGeneration == request { isLoadingContent = false } }
        let client = makeClient(for: session.baseURL, dsmSession: dsmSession)
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = keyword.isEmpty ? nil : keyword
        let pageSize = Self.pageSize
        let folderNav = folderNavigation.beginReloadCurrent()
        let auth = authorizationGeneration
        do {
            async let albumsTask = client.albums(session, offset: 0, limit: pageSize, keyword: query)
            async let songsTask = client.songs(session, offset: 0, limit: pageSize, keyword: query)
            async let artistsTask = client.artists(session, offset: 0, limit: pageSize, keyword: query)
            async let playlistsTask = client.playlists(session, offset: 0, limit: pageSize)
            async let foldersTask = client.folders(session, id: folderNav.parentID, offset: 0, limit: pageSize)

            let (fetchedAlbums, fetchedSongs, fetchedArtists, fetchedPlaylists, fetchedFolders) = try await (
                albumsTask, songsTask, artistsTask, playlistsTask, foldersTask
            )
            guard loadGeneration == request, authorizationGeneration == auth, !Task.isCancelled else {
                _ = folderNavigation.fail(for: folderNav)
                return
            }
            invalidatePlayedArtworkProofs()
            albums = fetchedAlbums
            songs = fetchedSongs
            artists = fetchedArtists
            playlists = fetchedPlaylists
            if folderNavigation.commit(page: fetchedFolders, for: folderNav) != nil {
                syncFolderState()
                hasMoreFolders = fetchedFolders.count >= pageSize
            }
            hasMoreAlbums = fetchedAlbums.count >= pageSize
            hasMoreSongs = fetchedSongs.count >= pageSize
            hasMoreArtists = fetchedArtists.count >= pageSize
            hasMorePlaylists = fetchedPlaylists.count >= pageSize
            hasMoreActiveTab = hasMore(for: selectedTab)
            Task { [weak self] in
                await self?.prefetchPlaylistCollagesIfNeeded(limit: 12, dsmSession: dsmSession)
            }
        } catch {
            _ = folderNavigation.fail(for: folderNav)
            guard loadGeneration == request, authorizationGeneration == auth, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func loadActiveTab() async {
        guard let session else { return }
        let request = UUID()
        loadGeneration = request
        isLoadingMore = false
        isLoadingContent = true
        errorMessage = nil
        hasMoreActiveTab = false
        defer { if loadGeneration == request { isLoadingContent = false } }
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let pageSize = Self.pageSize
        do {
            switch selectedTab {
            case .albums:
                let page = try await client.albums(session, offset: 0, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                guard loadGeneration == request, !Task.isCancelled else { return }
                invalidatePlayedArtworkProofs()
                albums = page
                hasMoreAlbums = page.count >= pageSize
                hasMoreActiveTab = hasMoreAlbums
            case .songs:
                let page = try await client.songs(session, offset: 0, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                guard loadGeneration == request, !Task.isCancelled else { return }
                songs = page
                hasMoreSongs = page.count >= pageSize
                hasMoreActiveTab = hasMoreSongs
            case .artists:
                let page = try await client.artists(session, offset: 0, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                guard loadGeneration == request, !Task.isCancelled else { return }
                artists = page
                hasMoreArtists = page.count >= pageSize
                hasMoreActiveTab = hasMoreArtists
            case .folders:
                let folderNav = folderNavigation.beginReloadCurrent()
                isLoadingFolders = true
                defer { if folderNavigation.activeGeneration == folderNav.generation { isLoadingFolders = false } }
                let page = try await client.folders(session, id: folderNav.parentID, offset: 0, limit: pageSize)
                guard loadGeneration == request, !Task.isCancelled else {
                    _ = folderNavigation.fail(for: folderNav)
                    return
                }
                if folderNavigation.commit(page: page, for: folderNav) != nil {
                    syncFolderState()
                    hasMoreFolders = page.count >= pageSize
                    hasMoreActiveTab = hasMoreFolders
                }
            case .playlists:
                let page = try await client.playlists(session, offset: 0, limit: pageSize)
                guard loadGeneration == request, !Task.isCancelled else { return }
                playlists = page
                hasMorePlaylists = page.count >= pageSize
                hasMoreActiveTab = hasMorePlaylists
            }
        } catch {
            guard loadGeneration == request, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreActiveTab() async {
        guard let session, hasMore(for: selectedTab), !isLoadingMore, !isLoadingContent else { return }
        let request = loadGeneration
        isLoadingMore = true
        defer { if loadGeneration == request { isLoadingMore = false } }
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let pageSize = Self.pageSize
        do {
            switch selectedTab {
            case .albums:
                let page = try await client.albums(session, offset: albums.count, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                guard loadGeneration == request, !Task.isCancelled else { return }
                let seen = Set(albums.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                albums.append(contentsOf: added)
                hasMoreAlbums = page.count >= pageSize && !added.isEmpty
                hasMoreActiveTab = hasMoreAlbums
            case .songs:
                let page = try await client.songs(session, offset: songs.count, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                guard loadGeneration == request, !Task.isCancelled else { return }
                let seen = Set(songs.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                songs.append(contentsOf: added)
                hasMoreSongs = page.count >= pageSize && !added.isEmpty
                hasMoreActiveTab = hasMoreSongs
            case .artists:
                let page = try await client.artists(session, offset: artists.count, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                guard loadGeneration == request, !Task.isCancelled else { return }
                let seen = Set(artists.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                artists.append(contentsOf: added)
                hasMoreArtists = page.count >= pageSize && !added.isEmpty
                hasMoreActiveTab = hasMoreArtists
            case .folders:
                let folderNav = folderNavigation.beginReloadCurrent()
                let page = try await client.folders(session, id: folderNav.parentID, offset: folderEntries.count, limit: pageSize)
                guard loadGeneration == request, !Task.isCancelled else {
                    _ = folderNavigation.fail(for: folderNav)
                    return
                }
                let previousCount = folderEntries.count
                if folderNavigation.commit(page: page, for: folderNav, append: true) != nil {
                    syncFolderState()
                    let appendedCount = folderEntries.count - previousCount
                    hasMoreFolders = page.count >= pageSize && appendedCount > 0
                    hasMoreActiveTab = hasMoreFolders
                }
            case .playlists:
                let page = try await client.playlists(session, offset: playlists.count, limit: pageSize)
                guard loadGeneration == request, !Task.isCancelled else { return }
                let seen = Set(playlists.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                playlists.append(contentsOf: added)
                hasMorePlaylists = page.count >= pageSize && !added.isEmpty
                hasMoreActiveTab = hasMorePlaylists
            }
        } catch {
            guard loadGeneration == request, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func syncFolderState() {
        folderBreadcrumbs = folderNavigation.breadcrumbs
        folderEntries = folderNavigation.entries
    }

    func openFolder(_ folder: AudioStationFolderEntry) async {
        guard let nav = folderNavigation.beginOpen(folder) else { return }
        await fetchFolderNavigation(nav)
    }

    func navigateFolderBreadcrumb(to index: Int?) async {
        let nav = folderNavigation.beginBreadcrumb(to: index)
        await fetchFolderNavigation(nav)
    }

    private func fetchFolderNavigation(_ nav: AudioStationFolderNavigationState.PendingNavigation) async {
        guard let session else {
            _ = folderNavigation.fail(for: nav)
            return
        }
        let auth = authorizationGeneration
        isLoadingFolders = true
        isLoadingMore = false
        errorMessage = nil
        defer {
            if folderNavigation.activeGeneration == nav.generation {
                isLoadingFolders = false
            }
        }
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        do {
            let page = try await client.folders(session, id: nav.parentID, offset: 0, limit: Self.pageSize)
            guard authorizationGeneration == auth, !Task.isCancelled else {
                _ = folderNavigation.fail(for: nav)
                return
            }
            if folderNavigation.commit(page: page, for: nav) != nil {
                syncFolderState()
                hasMoreFolders = page.count >= Self.pageSize
                if selectedTab == .folders {
                    hasMoreActiveTab = hasMoreFolders
                }
            }
        } catch {
            let stillActive = folderNavigation.fail(for: nav)
            guard stillActive, authorizationGeneration == auth, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func loadAllSongs(_ fetchPage: (Int, Int) async throws -> [AudioStationSong]) async throws -> [AudioStationSong] {
        var collected: [AudioStationSong] = []
        var seen = Set<String>()
        var offset = 0
        for _ in 0..<Self.maxCollectionPages {
            let page = try await fetchPage(offset, Self.pageSize)
            let added = page.filter { seen.insert($0.id).inserted }
            collected.append(contentsOf: added)
            if page.count < Self.pageSize || added.isEmpty { break }
            offset += page.count
        }
        return collected
    }

    func loadAlbumSongs(_ album: AudioStationAlbum, diagnosticDSMContext: DSMSession? = nil) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        // The catalog uses the Audio Station session. Capture the active DSM policy for comparison only.
        AudioStationPlaybackDiagnostics.recordContext("album-tracks-context", endpoint: session.baseURL,
            explicit: allowsSelfSignedCertificates, applied: nil, reference: diagnosticDSMContext)
        AudioStationPlaybackDiagnostics.record("album-authorization", endpoint: session.baseURL,
            result: "authorization=\(authorizationGeneration.uuidString)")
        let client = makeClient(for: session.baseURL, dsmSession: nil, stage: "album-tracks")
        let directory = AudioStationPlayedArtworkProof.Directory(album)
        let generation = authorizationGeneration
        let load = UUID()
        albumProofLoads[directory] = load
        do {
            var originals: [AudioStationSong] = []
            var complete = false
            var listingRejection: AudioStationPlayedArtworkProof.Rejection?
            var expectedTotal: Int?
            let songs = try await loadAllSongs { offset, limit in
                let page = try await client.albumTracks(session, album: album, offset: offset, limit: limit)
                originals.append(contentsOf: page.originalSongs)
                listingRejection = listingRejection ?? Self.artworkListingRejection(page, previousTotal: expectedTotal)
                expectedTotal = page.total
                complete = page.total.map { $0 == originals.count } ?? (page.rawCount == 0)
                return page.songs
            }
            let identity = AudioStationPlayedArtworkProof.verify(album: album, originals: originals, authorization: session)
            if listingRejection == nil, !complete, expectedTotal == nil, case .success = identity {
                // An omitted total needs a terminal empty page before the exact membership is proven.
                do {
                    let tail = try await client.albumTracks(session, album: album, offset: originals.count, limit: 1)
                    listingRejection = Self.artworkListingRejection(tail, previousTotal: nil)
                    complete = listingRejection == nil && tail.rawCount == 0
                        && (tail.total.map { $0 == originals.count } ?? true)
                } catch {
                    listingRejection = .directoryRequestFailed
                }
            }
            if albumProofLoads[directory] == load, authorizationGeneration == generation, self.session == session,
               !Task.isCancelled {
                let assessment: Result<AudioStationPlayedArtworkProof, AudioStationPlayedArtworkProof.Rejection>
                if let listingRejection {
                    assessment = .failure(listingRejection)
                } else if albums.filter({ AudioStationPlayedArtworkProof.Directory($0) == directory }).count > 1 {
                    assessment = .failure(.ambiguousCatalogAlbum)
                } else if !complete && expectedTotal != nil {
                    assessment = .failure(.incompleteDirectory)
                } else if case .success = identity, !complete {
                    assessment = .failure(.incompleteDirectory)
                } else {
                    assessment = identity
                }

                let candidates = album.identifierCandidates.diagnostic(tracks: originals)
                let artistFields = originals.lazy.filter { $0.albumArtist != nil }.count
                let editionFields = originals.lazy.filter { ($0.year ?? 0) > 0 }.count
                AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id,
                    event: "directory-evidence complete=\(complete) parsed=\(originals.count) total=\(expectedTotal.map(String.init) ?? "unknown") original-album-artist=\(artistFields) original-year=\(editionFields) \(candidates)")
                await updateArtworkProof(assessment, for: album, generation: generation)
            }
            AudioStationPlaybackDiagnostics.record("album-tracks", endpoint: session.baseURL, result: "api=success tracks=\(songs.count)")
            return songs
        } catch {
            if !Task.isCancelled, albumProofLoads[directory] == load, authorizationGeneration == generation {
                artworkProofs[directory] = nil
                playedAlbumArtwork[directory] = nil
                AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id,
                    event: "identity-refused reason=directory-request-failed")
            }
            if let station = error as? AudioStationError {
                let result: String
                switch station {
                case .httpStatus(let code): result = "http=\(code)"
                case .dsmCode(let code): result = "api-error=\(code)"
                case .permissionDenied: result = "api=permission-denied"
                case .sessionExpired: result = "api=session-expired"
                case .invalidResponse: result = "format-mismatch"
                default: result = "api-error"
                }
                AudioStationPlaybackDiagnostics.record("album-tracks", endpoint: session.baseURL, result: result)
            }
            throw error
        }
    }

    private static func artworkListingRejection(_ page: AudioStationClient.AlbumTrackPage,
                                                 previousTotal: Int?) -> AudioStationPlayedArtworkProof.Rejection? {
        guard page.matchesAuthorizedRequest else { return .responseAuthorizationMismatch }
        guard let rawCount = page.rawCount else { return .malformedDirectory }
        guard rawCount == page.originalSongs.count else { return .unparsedMembers }
        guard previousTotal == nil || page.total == previousTotal else { return .inconsistentDirectoryTotal }
        return nil
    }

    func loadArtistSongs(_ artist: AudioStationArtist) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        return try await loadAllSongs { offset, limit in
            try await client.songs(session, offset: offset, limit: limit, artist: artist.name)
        }
    }

    func loadPlaylistSongs(_ playlist: AudioStationPlaylist) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        let auth = authorizationGeneration
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        let fetched = try await client.playlistSongs(session, playlistID: playlist.id)
        if authorizationGeneration == auth {
            cachedPlaylistSongs[playlist.id] = fetched
            Task { [weak self] in
                await self?.ensurePlaylistArtworkResolved(for: playlist, songsOverride: fetched)
            }
        }
        return fetched
    }

    private func syncFavoritesForCurrentSession() {
        favoriteSongIDs = favoritesStore.favoriteIDs(in: session)
        if let session {
            recentRecords = recentStore.records(forScopeKey: AudioRecentPlaybackStore.audioStationScopeKey(for: session))
        } else {
            recentRecords = []
        }
    }

    private func knownSongIndex() -> [String: AudioStationSong] {
        var map: [String: AudioStationSong] = [:]
        for song in songs { map[song.id] = song }
        for group in cachedPlaylistSongs.values {
            for song in group where map[song.id] == nil {
                map[song.id] = song
            }
        }
        return map
    }

    var favoriteSongs: [AudioStationSong] {
        let index = knownSongIndex()
        return favoritesStore.records(in: session).map { record in
            index[record.songID] ?? record.asAudioStationSong
        }
    }

    var recentSongs: [AudioStationSong] {
        let index = knownSongIndex()
        return recentRecords.map { record in
            index[record.songID] ?? record.asAudioStationSong
        }
    }

    func recordRecentSong(_ song: AudioStationSong) {
        guard let session else { return }
        let scope = AudioRecentPlaybackStore.audioStationScopeKey(for: session)
        recentStore.record(AudioRecentSongRecord(audioStationSong: song), inScope: scope)
        recentRecords = recentStore.records(forScopeKey: scope)
    }

    func clearRecentSongs() {
        guard let session else { return }
        let scope = AudioRecentPlaybackStore.audioStationScopeKey(for: session)
        recentStore.clear(inScope: scope)
        recentRecords = []
    }

    func playlistCollageTiles(for playlist: AudioStationPlaylist) -> [AudioStationPlaylistArtworkTile] {
        playlistArtworkTiles[playlist.id] ?? []
    }

    func playlistCollageAlbums(for playlist: AudioStationPlaylist) -> [AudioStationAlbum] {
        guard let loaded = cachedPlaylistSongs[playlist.id], !loaded.isEmpty else { return [] }
        let (candidates, _) = AudioStationPlaylist.extractPlaylistArtworkCandidates(from: loaded)
        return candidates.compactMap { $0.song.coverAlbum }.prefix(4).map { $0 }
    }

    func playlistSubtitle(for playlist: AudioStationPlaylist) -> String? {
        var parts: [String] = []
        if let loaded = cachedPlaylistSongs[playlist.id] {
            parts.append("\(loaded.count) 首")
        }
        if playlist.isReadOnly {
            parts.append("只读")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func prefetchPlaylistCollagesIfNeeded(limit: Int = 12, dsmSession: DSMSession? = nil) async {
        for playlist in playlists.prefix(limit) {
            guard !Task.isCancelled else { return }
            await ensurePlaylistArtworkResolved(for: playlist, dsmSession: dsmSession)
        }
    }

    func ensurePlaylistArtworkResolved(
        for playlist: AudioStationPlaylist,
        dsmSession: DSMSession? = nil,
        songsOverride: [AudioStationSong]? = nil
    ) async {
        guard let session else { return }
        let auth = authorizationGeneration
        let scopeKey = Self.sessionScopeKey(session)
        let inFlightKey = "\(auth.uuidString)|\(scopeKey)|\(playlist.id)"

        let songs: [AudioStationSong]
        if let songsOverride {
            songs = songsOverride
        } else if let cachedSongs = cachedPlaylistSongs[playlist.id] {
            songs = cachedSongs
        } else {
            let client = makeClient(for: session.baseURL, dsmSession: dsmSession, stage: "playlist-collage")
            guard let fetched = try? await client.playlistSongs(session, playlistID: playlist.id) else { return }
            guard authorizationGeneration == auth,
                  let current = self.session,
                  Self.sessionScopeKey(current) == scopeKey,
                  !Task.isCancelled else { return }
            cachedPlaylistSongs[playlist.id] = fetched
            songs = fetched
        }

        let songIDs = songs.map(\.id)
        if let cached = playlistArtworkCache[playlist.id],
           cached.auth == auth,
           cached.scopeKey == scopeKey,
           cached.songIDs == songIDs {
            if playlistArtworkTiles[playlist.id] != cached.tiles {
                playlistArtworkTiles[playlist.id] = cached.tiles
            }
            return
        }
        if let existingTask = playlistArtworkInFlight[inFlightKey] {
            await existingTask.value
            return
        }
        let resolutionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.playlistArtworkInFlight.removeValue(forKey: inFlightKey) }

            if songs.isEmpty {
                guard self.authorizationGeneration == auth,
                      let current = self.session,
                      Self.sessionScopeKey(current) == scopeKey,
                      !Task.isCancelled else { return }
                self.playlistArtworkCache[playlist.id] = (auth: auth, scopeKey: scopeKey, songIDs: [], tiles: [])
                self.playlistArtworkTiles[playlist.id] = []
                AudioStationPlaybackDiagnostics.record(
                    "playlist-collage",
                    endpoint: current.baseURL,
                    result: "playlist=\(playlist.id) songs=0 candidates=0 filteredMissingAlbumArtist=0 validImages=0"
                )
                return
            }

            let (candidates, missingAlbumArtistCount) = AudioStationPlaylist.extractPlaylistArtworkCandidates(from: songs)
            let artworkTransport = self.makeSession(for: session.baseURL, dsmSession: dsmSession, diagnosticStage: "playlist-collage-artwork")
            let apiClient = self.makeClient(for: session.baseURL, dsmSession: dsmSession, stage: "playlist-collage-artwork")
            var resolvedTiles: [AudioStationPlaylistArtworkTile] = []

            for candidate in candidates {
                guard self.authorizationGeneration == auth,
                      let current = self.session,
                      Self.sessionScopeKey(current) == scopeKey,
                      !Task.isCancelled else { return }
                if let cgImage = await self.resolveVerifiedPlaylistTileImage(
                    for: candidate.song,
                    session: current,
                    client: apiClient,
                    transport: artworkTransport
                ) {
                    resolvedTiles.append(AudioStationPlaylistArtworkTile(
                        id: "\(candidate.song.id)|\(candidate.albumKey)",
                        image: UIImage(cgImage: cgImage)
                    ))
                    if resolvedTiles.count >= 4 { break }
                }
            }

            guard self.authorizationGeneration == auth,
                  let current = self.session,
                  Self.sessionScopeKey(current) == scopeKey,
                  !Task.isCancelled else { return }
            self.playlistArtworkCache[playlist.id] = (auth: auth, scopeKey: scopeKey, songIDs: songIDs, tiles: resolvedTiles)
            self.playlistArtworkTiles[playlist.id] = resolvedTiles
            AudioStationPlaybackDiagnostics.record(
                "playlist-collage",
                endpoint: current.baseURL,
                result: "playlist=\(playlist.id) songs=\(songs.count) candidates=\(candidates.count) filteredMissingAlbumArtist=\(missingAlbumArtistCount) validImages=\(resolvedTiles.count)"
            )
        }
        playlistArtworkInFlight[inFlightKey] = resolutionTask
        await resolutionTask.value
    }

    private func resolveVerifiedPlaylistTileImage(
        for song: AudioStationSong,
        session: AudioStationSession,
        client: AudioStationClient,
        transport: URLSession
    ) async -> CGImage? {
        if let coverAlbum = song.coverAlbum {
            if let url = client.albumCoverURL(session, album: coverAlbum) {
                let req = AudioStationArtworkRequest(kind: .album, identity: coverAlbum.id, url: url)
                let albumResult = await AudioStationArtwork.loadAlbumResult(
                    req,
                    album: coverAlbum,
                    authorization: session,
                    using: transport,
                    maxPixelSize: 320,
                    surface: .home
                )
                if let img = albumResult.image?.decoded { return img }
            }
            if let played = playedArtwork(for: coverAlbum, authorization: session)?.image {
                return played
            }
        }

        if let songCoverURL = client.coverURL(session, songID: song.id) {
            let songReq = AudioStationArtworkRequest(kind: .song, identity: song.id, url: songCoverURL)
            if let songImg = await AudioStationArtwork.load(songReq, using: transport, maxPixelSize: 320)?.decoded {
                return songImg
            }
        }
        if let playedSong = playedSongArtwork(for: song.id, authorization: session)?.image {
            return playedSong
        }

        // Only when `song.album` matches a single unambiguous catalog album in `self.albums`
        // (never guessing across multiple albums that happen to share a title).
        if song.coverAlbum == nil,
           let albumName = song.album?.trimmingCharacters(in: .whitespacesAndNewlines),
           !albumName.isEmpty {
            let matches = albums.filter { candidate in
                guard candidate.name.caseInsensitiveCompare(albumName) == .orderedSame else { return false }
                guard let songArtist = song.artist?.trimmingCharacters(in: .whitespacesAndNewlines), !songArtist.isEmpty,
                      let candidateArtist = (candidate.albumArtist ?? candidate.displayArtist)?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !candidateArtist.isEmpty else {
                    return true
                }
                return candidateArtist.caseInsensitiveCompare(songArtist) == .orderedSame
            }
            if matches.count == 1, let uniqueAlbum = matches.first {
                if let url = client.albumCoverURL(session, album: uniqueAlbum) {
                    let req = AudioStationArtworkRequest(kind: .album, identity: uniqueAlbum.id, url: url)
                    if let img = await AudioStationArtwork.load(req, using: transport, maxPixelSize: 320)?.decoded {
                        return img
                    }
                }
                if let played = playedArtwork(for: uniqueAlbum, authorization: session)?.image {
                    return played
                }
            }
        }
        return nil
    }

    func isFavorite(_ song: AudioStationSong) -> Bool {
        favoriteSongIDs.contains(song.id)
    }

    @discardableResult
    func toggleFavorite(_ song: AudioStationSong) -> Bool {
        let nowLiked = favoritesStore.toggle(song, in: session)
        favoriteSongIDs = favoritesStore.favoriteIDs(in: session)
        return nowLiked
    }

    func canEditPlaylists(expectedAuthorization: UUID? = nil) -> Bool {
        if let expectedAuthorization, expectedAuthorization != authorizationGeneration {
            return false
        }
        return session?.canEditPlaylists == true
    }

    func editablePlaylists() -> [AudioStationPlaylist] {
        guard let session else { return [] }
        return AudioStationPlaylist.editablePlaylists(from: playlists, in: session)
    }

    func loadEditablePlaylists(expectedAuthorization: UUID? = nil) async -> [AudioStationPlaylist] {
        guard let session, expectedAuthorization == nil || expectedAuthorization == authorizationGeneration else {
            return []
        }
        let auth = authorizationGeneration
        let scope = (session.baseURL.absoluteString.lowercased(), session.username.lowercased())
        do {
            let client = makeClient(for: session.baseURL, dsmSession: nil, stage: "playlist-refresh")
            let refreshed = try await client.playlists(session, offset: 0, limit: 200)
            guard authorizationGeneration == auth,
                  let current = self.session,
                  current.baseURL.absoluteString.lowercased() == scope.0,
                  current.username.lowercased() == scope.1 else {
                return []
            }
            playlists = refreshed
            return AudioStationPlaylist.editablePlaylists(from: refreshed, in: current)
        } catch {
            guard authorizationGeneration == auth,
                  let current = self.session,
                  current.baseURL.absoluteString.lowercased() == scope.0,
                  current.username.lowercased() == scope.1 else {
                return []
            }
            return AudioStationPlaylist.editablePlaylists(from: playlists, in: current)
        }
    }

    func addSong(
        _ song: AudioStationSong,
        to playlist: AudioStationPlaylist,
        expectedAuthorization: UUID? = nil
    ) async -> AudioStationPlaylistActionResult {
        if let expectedAuthorization, expectedAuthorization != authorizationGeneration {
            return .accountChanged
        }
        guard let session else {
            return .failed("请先登录 Audio Station")
        }
        let auth = authorizationGeneration
        let scope = (session.baseURL.absoluteString.lowercased(), session.username.lowercased())
        guard playlist.isEditable(in: session) else {
            return .readOnly
        }
        do {
            let client = makeClient(for: session.baseURL, dsmSession: nil, stage: "playlist-write")
            let outcome = try await client.addSong(song.id, to: playlist, in: session)
            guard authorizationGeneration == auth,
                  let current = self.session,
                  current.baseURL.absoluteString.lowercased() == scope.0,
                  current.username.lowercased() == scope.1 else {
                return .accountChanged
            }
            switch outcome {
            case let .added(updatedPlaylist, refreshedSongs):
                cachedPlaylistSongs[updatedPlaylist.id] = refreshedSongs
                Task { [weak self] in
                    await self?.ensurePlaylistArtworkResolved(for: updatedPlaylist, songsOverride: refreshedSongs)
                }
                return .added(playlistName: updatedPlaylist.displayName, trackCount: refreshedSongs.count)
            case let .alreadyExists(existingPlaylist):
                return .alreadyExists(playlistName: existingPlaylist.displayName)
            }
        } catch AudioStationPlaylistWriteError.readOnlyPermission, AudioStationError.permissionDenied {
            return .readOnly
        } catch {
            guard authorizationGeneration == auth,
                  let current = self.session,
                  current.baseURL.absoluteString.lowercased() == scope.0,
                  current.username.lowercased() == scope.1 else {
                return .accountChanged
            }
            return .failed(error.localizedDescription)
        }
    }

    func createPlaylistAndAddSong(
        _ song: AudioStationSong,
        named rawName: String,
        existingCreatedPlaylist: AudioStationPlaylist? = nil,
        expectedAuthorization: UUID? = nil
    ) async -> AudioStationCreatePlaylistResult {
        if let expectedAuthorization, expectedAuthorization != authorizationGeneration {
            return .accountChanged
        }
        guard let session else {
            return .failed("请先登录 Audio Station")
        }
        guard session.canEditPlaylists else {
            return .readOnly
        }
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failed("请输入歌单名称")
        }
        let auth = authorizationGeneration
        let scope = (session.baseURL.absoluteString.lowercased(), session.username.lowercased())
        let createdPlaylist: AudioStationPlaylist
        if let existingCreatedPlaylist {
            createdPlaylist = existingCreatedPlaylist
        } else {
            do {
                let client = makeClient(for: session.baseURL, dsmSession: nil, stage: "playlist-create")
                let created = try await client.createPlaylist(session, name: trimmed)
                guard authorizationGeneration == auth,
                      let current = self.session,
                      current.baseURL.absoluteString.lowercased() == scope.0,
                      current.username.lowercased() == scope.1 else {
                    return .accountChanged
                }
                if !playlists.contains(where: { $0.id == created.id }) {
                    playlists.insert(created, at: 0)
                }
                cachedPlaylistSongs[created.id] = []
                createdPlaylist = created
            } catch AudioStationPlaylistWriteError.readOnlyPermission, AudioStationError.permissionDenied {
                return .readOnly
            } catch {
                guard authorizationGeneration == auth,
                      let current = self.session,
                      current.baseURL.absoluteString.lowercased() == scope.0,
                      current.username.lowercased() == scope.1 else {
                    return .accountChanged
                }
                return .failed(error.localizedDescription)
            }
        }

        let addResult = await addSong(song, to: createdPlaylist, expectedAuthorization: auth)
        switch addResult {
        case .added(_, let count):
            return .added(playlist: createdPlaylist, trackCount: count)
        case .alreadyExists:
            return .added(playlist: createdPlaylist, trackCount: cachedPlaylistSongs[createdPlaylist.id]?.count ?? 1)
        case .readOnly:
            return .readOnly
        case .accountChanged:
            return .accountChanged
        case .failed(let reason):
            return .createdNeedsAddRetry(playlist: createdPlaylist, reason: reason)
        }
    }

    func makeTrackActionBridge(for song: AudioStationSong) -> AudioStationTrackActionBridge {
        let expectedAuth = authorizationGeneration
        return AudioStationTrackActionBridge(
            song: song,
            isFavorite: { [weak self] in
                guard let self, self.authorizationGeneration == expectedAuth else { return false }
                return self.isFavorite(song)
            },
            toggleFavorite: { [weak self] in
                guard let self, self.authorizationGeneration == expectedAuth else { return false }
                return self.toggleFavorite(song)
            },
            canEditPlaylists: { [weak self] in
                guard let self else { return false }
                return self.canEditPlaylists(expectedAuthorization: expectedAuth)
            },
            loadEditablePlaylists: { [weak self] in
                guard let self else { return [] }
                return await self.loadEditablePlaylists(expectedAuthorization: expectedAuth)
            },
            addToPlaylist: { [weak self] playlist in
                guard let self else { return .accountChanged }
                return await self.addSong(song, to: playlist, expectedAuthorization: expectedAuth)
            },
            createAndAddToPlaylist: { [weak self] name, existing in
                guard let self else { return .accountChanged }
                return await self.createPlaylistAndAddSong(
                    song,
                    named: name,
                    existingCreatedPlaylist: existing,
                    expectedAuthorization: expectedAuth
                )
            }
        )
    }

    func coverURL(for songID: String) -> URL? {
        guard let session else { return nil }
        return AudioStationClient(session: .shared).coverURL(session, songID: songID)
    }

    func albumCoverURL(for album: AudioStationAlbum) -> URL? {
        guard let session else { return nil }
        return AudioStationClient(session: .shared).albumCoverURL(session, album: album)
    }

    func makeSession(for baseURL: URL, dsmSession: DSMSession?, diagnosticStage: String = "library-artwork-context") -> URLSession {
        #if DEBUG
        if let testingArtworkSession { return testingArtworkSession }
        if offlineClient != nil { return offlineArtworkSession }
        #endif
        let trust = AudioStationPlaybackDiagnostics.permitsStoredCertificate(endpoint: baseURL,
            explicit: allowsSelfSignedCertificates, dsmSession: dsmSession)
        let key = "\(baseURL.scheme ?? "")://\(baseURL.host ?? ""):\(baseURL.port ?? -1)|\(trust)"
        if let existing = cachedURLSessions[key] { return existing }
        AudioStationPlaybackDiagnostics.recordContext(diagnosticStage, endpoint: baseURL,
            explicit: allowsSelfSignedCertificates, applied: dsmSession, reference: dsmSession)
        let delegate = AudioStationSideRequestDelegate(origin: baseURL, allowsSelfSignedCertificates: trust,
            stage: diagnosticStage, restrictRedirects: false)
        delegate.record("event=configured pin-policy=\(trust)")
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        let created = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        cachedURLSessions[key] = created
        return created
    }

    private func makeClient(for baseURL: URL, dsmSession: DSMSession?, stage: String = "catalog") -> AudioStationClient {
        #if DEBUG
        if let offlineClient { return offlineClient }
        if let testingClientFactory { return testingClientFactory(baseURL, dsmSession, stage) }
        #endif
        let urlSession = makeSession(for: baseURL, dsmSession: dsmSession, diagnosticStage: stage + "-client")
        let sessionID = (urlSession.delegate as? AudioStationSideRequestDelegate)?.sessionID.uuidString ?? "unavailable"
        return AudioStationClient { request in
            AudioStationPlaybackDiagnostics.record(stage, endpoint: baseURL, result: "event=request session=\(sessionID)")
            let data: Data, response: URLResponse
            do { (data, response) = try await urlSession.data(for: request) }
            catch {
                AudioStationPlaybackDiagnostics.record(stage, endpoint: baseURL, result: AudioStationPlaybackDiagnostics.result(for: error))
                throw error
            }
            guard let http = response as? HTTPURLResponse else {
                throw AudioStationError.invalidResponse
            }
            let changed = http.url.map { !AudioStationPlaybackDiagnostics.isSameOrigin($0, baseURL) } ?? false
            AudioStationPlaybackDiagnostics.record(stage, endpoint: baseURL, result: "http-\(http.statusCode) origin-changed=\(changed)")
            if changed, let final = http.url {
                AudioStationPlaybackDiagnostics.record(stage + "-final", endpoint: final, result: "http-\(http.statusCode)")
            }
            return (data, http)
        }
    }

    private static func sessionScopeKey(_ session: AudioStationSession) -> String {
        "\(session.baseURL.absoluteString)|\(session.username)"
    }

    func playedArtwork(for album: AudioStationAlbum, authorization: AudioStationSession) -> AudioStationPlayedArtwork? {
        guard session == authorization else { return nil }
        return playedAlbumArtwork[.init(album)]
    }

    func playedSongArtwork(for songID: String, authorization: AudioStationSession) -> AudioStationPlayedArtwork? {
        guard session == authorization,
              let entry = playedSongArtwork[songID],
              entry.generation == authorizationGeneration,
              entry.sessionKey == Self.sessionScopeKey(authorization) else { return nil }
        return entry.artwork
    }

    private func updateArtworkProof(_ assessment: Result<AudioStationPlayedArtworkProof, AudioStationPlayedArtworkProof.Rejection>,
                                    for album: AudioStationAlbum, generation: UUID) async {
        let directory = AudioStationPlayedArtworkProof.Directory(album)
        let proof: AudioStationPlayedArtworkProof
        switch assessment {
        case .failure(let reason):
            artworkProofs[directory] = nil
            playedAlbumArtwork[directory] = nil
            AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id,
                event: "identity-refused reason=\(reason.rawValue)")
            return
        case .success(let verified):
            proof = verified
        }
        if artworkProofs[directory]?.cacheKey != proof.cacheKey {
            playedAlbumArtwork[directory] = nil
        }
        artworkProofs[directory] = proof
        AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id,
            event: "identity-verified source=original-catalog-tags members=\(proof.songIDs.count)")
        guard playedAlbumArtwork[directory] == nil,
              let cached = await playedArtworkCache.load(key: proof.cacheKey),
              !Task.isCancelled, authorizationGeneration == generation, artworkProofs[directory] == proof else { return }
        playedAlbumArtwork[directory] = cached
        AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id, event: "cache-hit \(cached.diagnostic)")
    }

    private func artworkReceiver(for song: AudioStationSong,
                                 album: AudioStationAlbum?, selected: Bool) -> ((AudioStationPlayedArtwork) -> Void)? {
        guard let album, let proof = artworkProofs[.init(album)] else { return nil }
        guard proof.songIDs.contains(song.id) else {
            if selected {
                AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id,
                    event: "identity-refused reason=selected-member-mismatch")
            }
            return nil
        }
        let generation = authorizationGeneration
        return { [weak self] artwork in
            guard let self, self.authorizationGeneration == generation,
                  self.artworkProofs[proof.directory] == proof,
                  self.playedAlbumArtwork[proof.directory] == nil else { return }
            self.playedAlbumArtwork[proof.directory] = artwork
            AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id, event: "accepted \(artwork.diagnostic)")
            Task {
                let stored = await self.playedArtworkCache.save(artwork, key: proof.cacheKey)
                AudioStationArtwork.recordPlayedAlbumArtwork(albumID: album.id,
                    event: stored ? "cache-stored" : "cache-unavailable")
            }
        }
    }

    func playbackQueue(
        from list: [AudioStationSong],
        selected: AudioStationSong,
        playFromBeginning: Bool,
        dsmSession: DSMSession?,
        album: AudioStationAlbum? = nil,
        keepCollectionScoped: Bool = false
    ) -> (queue: MediaPlaybackQueue, initial: PreparedFolderPlayback)? {
        guard var session else { return nil }
        if let resolvedTarget = effectiveTargetURL(for: dsmSession),
           !AudioStationPlaybackDiagnostics.isSameOrigin(session.baseURL, resolvedTarget),
           NetworkHostClassifier.isPrivate(session.baseURL.host),
           !NetworkHostClassifier.isPrivate(resolvedTarget.host) {
            invalidateCachedSession()
            let reselected = AudioStationSession(
                baseURL: resolvedTarget,
                sid: dsmSession?.sid ?? session.sid,
                username: session.username
            )
            self.session = reselected
            session = reselected
            AudioStationPlaybackDiagnostics.record(
                "playback-route-reselection",
                endpoint: resolvedTarget,
                result: "reason=cellular-or-external-dsm"
            )
            if !isAuthorizing, let dsmSession {
                Task { @MainActor [weak self] in
                    await self?.verifyUsingNAS(dsmSession)
                }
            }
        }
        let merged = AudioLibraryQueueBuilder.build(
            selected: selected,
            contextItems: list,
            libraryItems: songs,
            scope: AudioQueueSwitchingPreferences.scope(),
            keepCollectionScoped: keepCollectionScoped,
            key: { $0.id },
            title: { AudioDisplayText.display($0.title) }
        )
        let queueSongs = merged.items
        let client = AudioStationClient(session: .shared)
        let mode = effectiveDeliveryMode
        let explicitTrust = initialServer.map { AudioStationPlaybackDiagnostics.isSameOrigin(session.baseURL, $0) } == true
            ? allowsSelfSignedCertificates
            : false
        let trustSelfSigned = AudioStationPlaybackDiagnostics.permitsStoredCertificate(endpoint: session.baseURL,
            explicit: explicitTrust, dsmSession: dsmSession)
        AudioStationPlaybackDiagnostics.recordContext("playback-context", endpoint: session.baseURL,
            explicit: explicitTrust, applied: dsmSession, reference: dsmSession)
        let isPrivate = NetworkHostClassifier.isPrivate(session.baseURL.host)
        var requests: [MediaPlaybackRequest] = []
        var startingIndex = 0

        for song in queueSongs {
            guard let authorizedStream = client.streamURL(session, songID: song.id, mode: mode) else { continue }
            #if DEBUG
            let streamURL = offlinePlaybackURL ?? authorizedStream
            #else
            let streamURL = authorizedStream
            #endif
            let ext: String = switch mode {
            case .directPassthrough:
                song.codec.isEmpty ? "flac" : song.codec
            case .transcodeMP3:
                "mp3"
            case .transcodeWAV:
                "wav"
            }
            let resumeKey = LocalPlaybackResumeStore.key(
                server: session.baseURL,
                account: session.username,
                path: "audiostation://" + song.id,
                byteLength: song.filesize,
                modifiedAt: nil
            )
            let isSelected = song.id == selected.id
            if isSelected {
                startingIndex = requests.count
            }
            let bookmark = resumeStore.entry(for: resumeKey)
            let shouldResume = song.allowsListResume
            let timeline = isSelected
                ? resumeStore.initialTimeline(for: resumeKey, playsFromBeginning: playFromBeginning || !shouldResume)
                : (initialPosition: Double?(nil), durationSeconds: song.durationSeconds)
            if isSelected {
                AudioStationPlaybackDiagnostics.recordBookmark(endpoint: session.baseURL, key: resumeKey,
                    result: "event=choice eligible=\(shouldResume) beginning=\(playFromBeginning) saved=\(bookmark?.positionSeconds ?? 0) target=\((timeline.initialPosition ?? 0) * (timeline.durationSeconds ?? 0))")
            }
            let songArtwork = client.coverURL(session, songID: song.id)
            let coverAlbum = song.coverAlbum
            let albumArtwork = coverAlbum.flatMap { client.albumCoverURL(session, album: $0) }
            if isSelected {
                AudioStationArtwork.recordQueueArtworkIdentity(song: song, selected: true, songURL: songArtwork, albumURL: albumArtwork)
            }
            let directTagFallback: (url: URL, fileExtension: String)?
            if mode != .directPassthrough,
               !song.codec.isEmpty,
               let directStreamURL = client.streamURL(session, songID: song.id, mode: .directPassthrough) {
                #if DEBUG
                directTagFallback = (url: offlinePlaybackURL ?? directStreamURL, fileExtension: song.codec)
                #else
                directTagFallback = (url: directStreamURL, fileExtension: song.codec)
                #endif
            } else {
                directTagFallback = nil
            }
            let songID = song.id
            let capturedGeneration = authorizationGeneration
            let capturedSession = session
            let capturedSessionKey = Self.sessionScopeKey(session)
            let cachedSongProvider: () -> AudioStationPlayedArtwork? = { [weak self] in
                self?.playedSongArtwork(for: songID, authorization: capturedSession)
            }
            let songArtworkRecorder: (AudioStationPlayedArtwork) -> Void = { [weak self] decoded in
                guard let self,
                      self.authorizationGeneration == capturedGeneration,
                      self.session == capturedSession else { return }
                self.playedSongArtwork[songID] = (
                    generation: capturedGeneration,
                    sessionKey: capturedSessionKey,
                    artwork: decoded
                )
            }
            requests.append(MediaPlaybackRequest(
                url: streamURL,
                title: song.title + (ext.isEmpty ? "" : ".\(ext)"),
                allowsSelfSignedCertificates: trustSelfSigned && session.baseURL.scheme?.lowercased() == "https",
                source: .dsmFile,
                contentKind: .audio,
                fileExtensionOverride: ext,
                initialPosition: timeline.initialPosition,
                totalDurationSeconds: timeline.durationSeconds ?? song.durationSeconds,
                byteLength: song.filesize,
                isPrivateNetworkRoute: isPrivate,
                audioLyricsURL: client.lyricsURL(session, songID: song.id),
                audioArtworkURL: songArtwork,
                audioStationMetadata: AudioStationPlaybackMetadata(title: song.title, artist: song.artist, album: song.album,
                    albumArtworkURL: albumArtwork,
                    albumArtworkID: coverAlbum?.id, sourceQuality: song.qualityBadge, delivery: mode,
                    savePlayedArtwork: artworkReceiver(for: song, album: album, selected: isSelected),
                    trackActions: makeTrackActionBridge(for: song),
                    embeddedTagFallback: directTagFallback,
                    cachedSongArtwork: cachedSongProvider,
                    onSongArtworkDecoded: songArtworkRecorder),
                localResumeKey: shouldResume ? resumeKey : nil,
                sourceTrackID: song.id
            ))
        }
        guard !requests.isEmpty, requests.indices.contains(startingIndex) else { return nil }
        let request = requests[startingIndex]
        AudioStationPlaybackDiagnostics.record("playback-authorization", endpoint: session.baseURL,
            result: "authorization=\(authorizationGeneration.uuidString)", track: request.id)
        let queue = MediaPlaybackQueue(requests: requests, startingIndex: startingIndex)
        return (queue, PreparedFolderPlayback(request))
    }

    @discardableResult
    func loadMoreLibrarySongsForQueue(dsmSession: DSMSession?) async -> [MediaPlaybackRequest] {
        guard let session, hasMoreSongs, !isLoadingMore else { return [] }
        let auth = authorizationGeneration
        let generation = loadGeneration
        isLoadingMore = true
        defer { if loadGeneration == generation { isLoadingMore = false } }
        let client = makeClient(for: session.baseURL, dsmSession: dsmSession)
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let page = try await client.songs(
                session,
                offset: songs.count,
                limit: Self.pageSize,
                keyword: keyword.isEmpty ? nil : keyword
            )
            guard loadGeneration == generation, authorizationGeneration == auth, !Task.isCancelled else {
                return []
            }
            let seen = Set(songs.map(\.id))
            let added = page.filter { !seen.contains($0.id) }
            songs.append(contentsOf: added)
            hasMoreSongs = page.count >= Self.pageSize && !added.isEmpty
            guard !added.isEmpty, let firstAdded = added.first else { return [] }
            return playbackQueue(
                from: added,
                selected: firstAdded,
                playFromBeginning: true,
                dsmSession: dsmSession,
                album: nil,
                keepCollectionScoped: true
            )?.queue.requests ?? []
        } catch {
            return []
        }
    }

    func savedResumeSeconds(for song: AudioStationSong) -> Double? {
        guard let session else { return nil }
        let key = LocalPlaybackResumeStore.key(
            server: session.baseURL,
            account: session.username,
            path: "audiostation://" + song.id,
            byteLength: song.filesize,
            modifiedAt: nil
        )
        let entry = resumeStore.entry(for: key)
        let eligible = song.allowsListResume
        AudioStationPlaybackDiagnostics.recordBookmark(endpoint: session.baseURL, key: key,
            result: "event=read eligible=\(eligible) found=\(entry != nil) seconds=\(entry?.positionSeconds ?? 0) size-present=\(song.filesize != nil)")
        return eligible && (entry?.positionSeconds ?? 0) > 0 ? entry?.positionSeconds : nil
    }

    private func normalizeURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        return URL(string: candidate)
    }
}

/// Native Synology Audio Station library browser & direct-audio pass-through control center (DS audio style).
struct AudioStationLibraryView: View {
    @EnvironmentObject private var connection: NASConnectionStore
    @Environment(\.appPlaybackHost) private var playbackHost
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject private var store: AudioStationStore

    @State private var serverInput = ""
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var otpInput = ""
    @State private var pendingPlayContext: AudioStationPendingSongSelection?
    @State private var playlistTarget: AudioStationPlaylistPickerTarget?
    @State private var selectedAlbum: AudioStationAlbum?
    @FocusState private var isInlineSearchFocused: Bool
    @State private var showingInlineSearch = false
    @ScaledMetric(relativeTo: .caption) private var discoveryTextHeight: CGFloat = 60
    private let initialServer: URL?
    private let allowsSelfSignedCertificates: Bool
    @State private var networkGeneration = 0
    #if DEBUG
    @State private var offlineOffset: CGFloat = 0
    #endif

    private struct RouteTaskKey: Equatable {
        let authGeneration: UUID?
        let sessionBaseURL: URL?
        let externalURL: URL?
        let preferredServer: URL?
        let networkGeneration: Int
    }

    private var routeTaskKey: RouteTaskKey {
        RouteTaskKey(
            authGeneration: connection.dsmSession?.authenticationGeneration,
            sessionBaseURL: connection.dsmSession?.baseURL,
            externalURL: connection.dsmSession?.endpoints.primaryDomain ?? connection.dsmSession?.endpoints.publicAddress,
            preferredServer: initialServer,
            networkGeneration: networkGeneration
        )
    }

    init(initialServer: URL? = nil, allowsSelfSignedCertificates: Bool = false) {
        self.initialServer = initialServer
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        _store = StateObject(wrappedValue: AudioStationStore(
            initialServer: initialServer,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
        ))
    }
    #if DEBUG
    init(offlineStore: AudioStationStore) {
        self.initialServer = nil
        self.allowsSelfSignedCertificates = false
        _store = StateObject(wrappedValue: offlineStore)
    }
    #endif

    var body: some View {
        Group {
            if let session = store.session {
                libraryContent(session: session)
            } else {
                connectView
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle("Audio Station")
        .onReceive(NotificationCenter.default.publisher(for: .playbackNetworkDidChange)) { _ in
            networkGeneration &+= 1
        }
        .task(id: routeTaskKey) {
            if serverInput.isEmpty || store.session == nil,
               let base = store.effectiveTargetURL(for: connection.dsmSession, preferredEndpoint: initialServer) ?? connection.dsmSession?.baseURL {
                serverInput = NetworkConnectionAddress.displayText(for: base) ?? base.absoluteString
            }
            if usernameInput.isEmpty, let account = connection.dsmSession?.account {
                usernameInput = account
            }
            await store.refreshEndpointIfNeeded(
                dsmSession: connection.dsmSession,
                preferredEndpoint: initialServer,
                preferredAllowsSelfSigned: allowsSelfSignedCertificates
            )
        }
        .audioStationResumeConfirmation(
            selection: $pendingPlayContext,
            launch: { song, queueList, fromBeginning in
                launchPlayback(song: song, in: queueList, fromBeginning: fromBeginning)
            }
        )
        .audioStationPlaylistPicker(target: $playlistTarget, store: store)
    }

    // MARK: - Authorization Gate

    private var connectView: some View {
        Form {
            Section("Audio Station 权限验证") {
                Text("将向 NAS 确认 Audio Station 套件可用性及当前账号的应用权限（SYNO.AudioStation.Info），不把 DSM 登录直接当作音乐授权。")
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)

                if let dsm = connection.dsmSession {
                    LabeledContent("NAS 地址", value: NetworkConnectionAddress.displayText(for: dsm.baseURL) ?? dsm.baseURL.host ?? "")
                    LabeledContent("NAS 账号", value: dsm.account)
                    Button {
                        Task { await store.verifyUsingNAS(dsm) }
                    } label: {
                        Label(store.isAuthorizing ? "正在校验权限…" : "使用当前 NAS 会话验证授权", systemImage: "hifispeaker.fill")
                    }
                    .disabled(store.isAuthorizing)
                    .accessibilityIdentifier("audiostation.verify.nas")
                }
            }
            .nastartListSection()

            Section("独立账号登录") {
                TextField("NAS 地址（例如 https://nas.local:5001）", text: $serverInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                TextField("用户名", text: $usernameInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("密码", text: $passwordInput)
                TextField("两步验证码（选填）", text: $otpInput)
                    .keyboardType(.numberPad)
                Button {
                    Task {
                        await store.signInStandalone(
                            serverText: serverInput,
                            username: usernameInput,
                            password: passwordInput,
                            otp: otpInput,
                            dsmSession: connection.dsmSession
                        )
                    }
                } label: {
                    Text(store.isAuthorizing ? "正在连接…" : "验证并登录 Audio Station")
                }
                .disabled(store.isAuthorizing || serverInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || usernameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("audiostation.login.connect")
            }
            .nastartListSection()

            passthroughSettingsSection

            if let errorMessage = store.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .font(.callout)
                }
                .nastartListSection()
            }
        }
        .nastartPageList()
        .nastartStackedRoot()
    }

    // MARK: - Library Content

    private func categoryBrowserLink(_ tab: AudioStationTab, session: AudioStationSession) -> AudioStationCategoryBrowserView {
        AudioStationCategoryBrowserView(
            store: store,
            tab: tab,
            dsmSession: connection.dsmSession,
            session: session,
            onLaunchPlayback: { song, list, fromBeginning, album, keepScoped in
                launchPlayback(song: song, in: list, fromBeginning: fromBeginning, album: album, keepCollectionScoped: keepScoped)
            }
        )
    }

    private func homeCover(_ album: AudioStationAlbum, session: AudioStationSession, using transport: URLSession,
                           surface: AudioStationArtwork.AlbumSurface) -> some View {
        AudioStationAlbumCover(store: store, album: album, authorization: session,
            transport: transport, surface: surface, size: nil, cornerRadius: 10)
    }

    private func playlistHomeArtwork(for playlist: AudioStationPlaylist, session: AudioStationSession, transport: URLSession) -> some View {
        AudioStationPlaylistCollageThumb(
            store: store,
            playlist: playlist,
            dsmSession: connection.dsmSession,
            isShelf: true
        )
    }

    private func favoritesDestination(session: AudioStationSession) -> some View {
        AudioStationFavoritesCollectionView(
            store: store,
            dsmSession: connection.dsmSession,
            onLaunchPlayback: { song, list, fromBeginning in
                launchPlayback(song: song, in: list, fromBeginning: fromBeginning)
            }
        )
    }

    private func recentDestination(session: AudioStationSession) -> some View {
        AudioStationRecentCollectionView(
            store: store,
            dsmSession: connection.dsmSession,
            onLaunchPlayback: { song, list in
                launchPlayback(song: song, in: list, fromBeginning: !song.allowsListResume)
            }
        )
    }

    private func homeSections(width: CGFloat, session: AudioStationSession, transport: URLSession) -> some View {
        let discovered = Array(store.albums.prefix(24))
        let shelfWidth: CGFloat = width >= 760 ? 154 : 123
        let primaryCategories: [AudioHomeCategoryTileItem] = [
            AudioHomeCategoryTileItem(
                id: "albums",
                title: "专辑",
                countText: "\(store.albums.count)\(store.hasMoreAlbums ? "+" : "")",
                symbol: "square.stack.fill",
                accent: AppTheme.accent,
                accessibilityID: "audiostation.home.category.albums",
                destination: AnyView(categoryBrowserLink(.albums, session: session))
            ),
            AudioHomeCategoryTileItem(
                id: "songs",
                title: "歌曲",
                countText: store.songs.isEmpty ? "曲库" : "\(store.songs.count)\(store.hasMoreSongs ? "+" : "")",
                symbol: "music.note",
                accent: .pink,
                accessibilityID: "audiostation.home.category.songs",
                destination: AnyView(categoryBrowserLink(.songs, session: session))
            ),
            AudioHomeCategoryTileItem(
                id: "artists",
                title: "歌手",
                countText: "\(store.artists.count)",
                symbol: "mic.fill",
                accent: .orange,
                accessibilityID: "audiostation.home.category.artists",
                destination: AnyView(categoryBrowserLink(.artists, session: session))
            ),
            AudioHomeCategoryTileItem(
                id: "playlists",
                title: "歌单",
                countText: "\(store.playlists.count)",
                symbol: "music.note.list",
                accent: .teal,
                accessibilityID: "audiostation.home.category.playlists",
                destination: AnyView(categoryBrowserLink(.playlists, session: session))
            )
        ]
        let quickAccessCategories: [AudioHomeCategoryTileItem] = [
            AudioHomeCategoryTileItem(
                id: "favorites",
                title: "我喜欢",
                countText: "\(store.favoriteSongs.count) 首 · 本机",
                symbol: "heart.fill",
                accent: .pink,
                accessibilityID: "audiostation.home.category.favorites",
                destination: AnyView(favoritesDestination(session: session))
            ),
            AudioHomeCategoryTileItem(
                id: "recent",
                title: "最近播放",
                countText: store.recentSongs.isEmpty ? "轻量记录" : "\(store.recentSongs.count) 首",
                symbol: "clock.arrow.circlepath",
                accent: .indigo,
                accessibilityID: "audiostation.home.category.recent",
                destination: AnyView(recentDestination(session: session))
            )
        ]
        let folderCategory = AudioHomeCategoryTileItem(
            id: "folders",
            title: "文件夹",
            countText: store.folderEntries.isEmpty ? "目录" : "\(store.folderEntries.count)",
            symbol: "folder.fill",
            accent: Color(red: 0.90, green: 0.56, blue: 0.16),
            accessibilityID: "audiostation.home.category.folders",
            destination: AnyView(categoryBrowserLink(.folders, session: session))
        )

        return VStack(alignment: .leading, spacing: 22) {
            AudioHomeCompactCategorySection(
                items: primaryCategories,
                quickAccessItems: quickAccessCategories,
                dedicatedFolderItem: folderCategory,
                containerWidth: width
            )

            AudioRealAlbumsShowcase(
                albums: store.albums,
                isLoading: store.isLoadingContent,
                containerWidth: width,
                allAlbumsAccessibilityID: "audiostation.home.albums.all",
                albumAccessibilityID: { "audiostation.home.album.\($0.id)" },
                title: { AudioDisplayText.display($0.name) },
                subtitle: { albumSubtitle($0) },
                allDestination: { categoryBrowserLink(.albums, session: session) },
                cardDestination: { albumCollectionView($0) },
                artwork: { homeCover($0, session: session, using: transport, surface: .home) },
                sortAccessory: { EmptyView() }
            )

            if dynamicTypeSize.isAccessibilitySize {
                AudioHomeQuickAccessGrid(items: quickAccessCategories)
            }

            if !discovered.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    let roamMovedToDiscovery = !AudioHomeSearchRow.showsInlineRoam(
                        hasRoamAction: !store.albums.isEmpty,
                        containerWidth: width,
                        dynamicTypeSize: dynamicTypeSize
                    )
                    AudioShelfHeader("发现") {
                        if roamMovedToDiscovery {
                            AudioHomeRoamButton(accessibilityID: "audiostation.home.roam") {
                                selectedAlbum = store.albums.randomElement()
                            }
                        }
                    }
                    AudioStationDiscoveryShelf(albums: discovered, authorization: store.authorizationGeneration,
                        cardSize: CGSize(width: shelfWidth, height: shelfWidth + discoveryTextHeight),
                        title: { AudioDisplayText.display($0.name) },
                        subtitle: { ($0.displayArtist ?? $0.albumArtist).map(AudioDisplayText.display) },
                        artwork: { homeCover($0, session: session, using: transport, surface: .discovery) },
                        open: { selectedAlbum = $0 })
                        .frame(height: shelfWidth + discoveryTextHeight)
                }
            }

            AudioHomePlaylistsShowcase(
                playlists: store.playlists,
                isLoading: store.isLoadingContent,
                allPlaylistsAccessibilityID: "audiostation.home.playlists.all",
                playlistAccessibilityID: { "audiostation.home.playlist.\($0.id)" },
                title: { AudioDisplayText.display($0.displayName) },
                subtitle: { store.playlistSubtitle(for: $0) },
                allDestination: { categoryBrowserLink(.playlists, session: session) },
                cardDestination: { playlistCollectionView($0) },
                artwork: { playlistHomeArtwork(for: $0, session: session, transport: transport) }
            )
        }
    }

    private func libraryContent(session: AudioStationSession) -> some View {
        let coverSession = store.makeSession(for: session.baseURL, dsmSession: connection.dsmSession)
        let scroll = GeometryReader { viewport in
            let contentWidth = max(0, min(1260, viewport.size.width - 32))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if showingInlineSearch {
                        HStack(spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(AppTheme.accent)
                                TextField("搜索歌曲、歌手或专辑", text: $store.searchText)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .submitLabel(.search)
                                    .focused($isInlineSearchFocused)
                                    .onSubmit { Task { await store.loadOverview(dsmSession: connection.dsmSession) } }
                                if !store.searchText.isEmpty {
                                    Button {
                                        store.searchText = ""
                                        Task { await store.loadOverview(dsmSession: connection.dsmSession) }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .frame(minHeight: 44)
                            .nastartCard(cornerRadius: 14)

                            Button("取消") {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    showingInlineSearch = false
                                    isInlineSearchFocused = false
                                    if !store.searchText.isEmpty {
                                        store.searchText = ""
                                        Task { await store.loadOverview(dsmSession: connection.dsmSession) }
                                    }
                                }
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.accentText)
                        }
                    } else {
                        AudioHomeSearchRow(
                            prompt: "搜索歌曲、歌手或专辑",
                            containerWidth: contentWidth,
                            searchAccessibilityID: "audiostation.home.search.button",
                            roamAccessibilityID: "audiostation.home.roam",
                            onTapSearch: {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    showingInlineSearch = true
                                    isInlineSearchFocused = true
                                }
                            },
                            onTapRoam: store.albums.isEmpty ? nil : {
                                selectedAlbum = store.albums.randomElement()
                            }
                        )
                    }

                    if let errorMessage = store.errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                            .font(.callout)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .nastartCard(cornerRadius: 16)
                    }

                    if store.isLoadingContent && store.albums.isEmpty && store.songs.isEmpty {
                        VStack(spacing: 12) {
                            NastartSkeletonRows(rowCount: 3)
                        }
                        .padding(16)
                        .nastartCard(cornerRadius: 18)
                    } else if !store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        searchMatchesContent(session: session, coverSession: coverSession)
                    } else {
                        homeSections(width: contentWidth, session: session, transport: coverSession)
                    }
                }
                .frame(width: contentWidth)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("audiostation.home.scroll")
        }
        return instrumentHomeScroll(scroll)
        .refreshable {
            await store.loadOverview(dsmSession: connection.dsmSession)
        }
        .navigationDestination(isPresented: Binding(
            get: { selectedAlbum != nil },
            set: { if !$0 { selectedAlbum = nil } }
        )) {
            if let selectedAlbum {
                albumCollectionView(selectedAlbum)
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Section("音频直通与转码") {
                        Picker("音频传输策略", selection: $store.passthrough.deliveryMode) {
                            ForEach(AudioStationDeliveryMode.allCases, id: \.self) { mode in
                                Label(
                                    mode.title,
                                    systemImage: mode == .directPassthrough ? "hifispeaker" : (mode == .transcodeMP3 ? "waveform.badge.minus" : "waveform")
                                ).tag(mode)
                            }
                        }
                        .accessibilityIdentifier("audiostation.passthrough.picker")

                        if store.passthrough.deliveryMode == .directPassthrough {
                            Toggle("蜂窝网络自动转码省流 (MP3)", isOn: $store.passthrough.transcodesOnCellular)
                                .accessibilityIdentifier("audiostation.passthrough.cellular")
                        }

                        Text(store.effectiveDeliveryMode.subtitle)
                    }

                    Section(session.version.map { "Audio Station \($0)" } ?? "Audio Station") {
                        if !store.albums.isEmpty {
                            Button {
                                selectedAlbum = store.albums.randomElement()
                            } label: {
                                Label("专辑漫游", systemImage: "shuffle")
                            }
                            .accessibilityIdentifier("audiostation.menu.roam")
                        }
                        Button {
                            Task { await store.loadOverview(dsmSession: connection.dsmSession) }
                        } label: {
                            Label("刷新曲库", systemImage: "arrow.clockwise")
                        }
                        Button(role: .destructive) {
                            store.disconnect()
                        } label: {
                            Label("退出 Audio Station", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
            }
        }
    }

    @ViewBuilder private func instrumentHomeScroll<Content: View>(_ content: Content) -> some View {
        #if DEBUG
        if #available(iOS 18.0, *), store.usesOfflineFixture {
            content
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    -(geometry.contentOffset.y + geometry.contentInsets.top)
                } action: { _, value in
                    if value.isFinite { offlineOffset = value }
                }
                .overlay(alignment: .bottomLeading) {
                    Text(String(Int(offlineOffset.rounded())))
                        .font(.caption2.monospacedDigit())
                        .accessibilityIdentifier("audiostation.offline.offset")
                        .padding(.horizontal, 16).padding(.bottom, 12)
                        .allowsHitTesting(false)
                }
        } else { content }
        #else
        content
        #endif
    }

    @ViewBuilder
    private func searchMatchesContent(session: AudioStationSession, coverSession: URLSession) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            if !store.songs.isEmpty {
                AudioShelfHeader("歌曲（\(store.songs.count)）")
                VStack(spacing: 8) {
                    ForEach(store.songs.prefix(25)) { song in
                        songRow(song, in: store.songs, session: session)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .nastartCard(cornerRadius: 14)
                    }
                }
            }
            if !store.albums.isEmpty {
                AudioShelfHeader("专辑（\(store.albums.count)）")
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(store.albums.prefix(20)) { album in
                            NavigationLink { albumCollectionView(album) } label: {
                                AudioVinylAlbumShelfCard(
                                    title: AudioDisplayText.display(album.name),
                                    subtitle: album.displayArtist.map(AudioDisplayText.display)
                                ) {
                                    AudioStationAlbumCover(store: store, album: album, authorization: session,
                                        transport: coverSession, size: nil, cornerRadius: 14)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            if !store.artists.isEmpty {
                AudioShelfHeader("艺术家（\(store.artists.count)）")
                VStack(spacing: 8) {
                    ForEach(store.artists.prefix(20)) { artist in
                        NavigationLink { artistCollectionView(artist) } label: {
                            HStack {
                                Image(systemName: "person.wave.2")
                                    .foregroundStyle(AppTheme.accent)
                                    .frame(width: 28)
                                Text(AudioDisplayText.display(artist.name))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .nastartCard(cornerRadius: 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if store.songs.isEmpty && store.albums.isEmpty && store.artists.isEmpty {
                NastartEmptyStateCard(
                    symbol: "magnifyingglass",
                    title: "暂无匹配结果",
                    message: "请尝试其他关键词或点击搜索按钮远程检索"
                )
            }
        }
    }

    private func albumCollectionView(_ album: AudioStationAlbum) -> AudioStationTrackCollectionView {
        AudioStationTrackCollectionView(
            title: AudioDisplayText.display(album.name),
            subtitle: (album.displayArtist ?? album.albumArtist).map(AudioDisplayText.display),
            album: album,
            store: store,
            dsmSession: connection.dsmSession,
            loader: { try await store.loadAlbumSongs(album, diagnosticDSMContext: connection.dsmSession) },
            onLaunchPlayback: { song, list, fromBeginning in
                launchPlayback(song: song, in: list, fromBeginning: fromBeginning, album: album)
            }
        )
    }

    private func artistCollectionView(_ artist: AudioStationArtist) -> AudioStationTrackCollectionView {
        AudioStationTrackCollectionView(
            title: AudioDisplayText.display(artist.name),
            subtitle: "全部曲目",
            collectionSymbol: "person.wave.2",
            store: store,
            dsmSession: connection.dsmSession,
            loader: { try await store.loadArtistSongs(artist) },
            onLaunchPlayback: { song, list, fromBeginning in
                launchPlayback(song: song, in: list, fromBeginning: fromBeginning)
            }
        )
    }

    private func playlistCollectionView(_ playlist: AudioStationPlaylist) -> AudioStationTrackCollectionView {
        AudioStationTrackCollectionView(
            title: AudioDisplayText.display(playlist.displayName),
            subtitle: store.playlistSubtitle(for: playlist),
            playlist: playlist,
            collectionSymbol: "music.note.list",
            store: store,
            dsmSession: connection.dsmSession,
            loader: { try await store.loadPlaylistSongs(playlist) },
            onLaunchPlayback: { song, list, fromBeginning in
                launchPlayback(song: song, in: list, fromBeginning: fromBeginning, keepCollectionScoped: true)
            }
        )
    }

    private var passthroughSettingsSection: some View {
        Section {
            Picker("音频传输策略", selection: $store.passthrough.deliveryMode) {
                ForEach(AudioStationDeliveryMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .accessibilityIdentifier("audiostation.passthrough.picker")

            if store.passthrough.deliveryMode == .directPassthrough {
                Toggle("蜂窝网络自动转码省流 (MP3)", isOn: $store.passthrough.transcodesOnCellular)
                    .accessibilityIdentifier("audiostation.passthrough.cellular")
            }

            HStack(spacing: 8) {
                Image(systemName: store.effectiveDeliveryMode == .directPassthrough ? "hifispeaker.fill" : "waveform")
                    .foregroundStyle(store.effectiveDeliveryMode == .directPassthrough ? MediaReadableInk.direct : AppTheme.accent)
                Text(store.effectiveDeliveryMode.subtitle)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
            }
        } header: {
            Text("音频直通")
        }
        .nastartListSection()
    }

    @ViewBuilder
    private func albumsSection(session: AudioStationSession) -> some View {
        Section("专辑（\(store.albums.count)）") {
            if store.albums.isEmpty && !store.isLoadingContent {
                NastartEmptyStateCard(
                    symbol: "square.stack",
                    title: "暂无匹配专辑",
                    message: "调整搜索关键词或下拉刷新同步曲库专辑"
                )
            } else {
                ForEach(store.albums) { album in
                    NavigationLink {
                        AudioStationTrackCollectionView(
                            title: AudioDisplayText.display(album.name),
                            subtitle: (album.displayArtist ?? album.albumArtist).map(AudioDisplayText.display),
                            album: album,
                            store: store,
                            dsmSession: connection.dsmSession,
                            loader: { try await store.loadAlbumSongs(album, diagnosticDSMContext: connection.dsmSession) },
                            onLaunchPlayback: { song, list, fromBeginning in
                                launchPlayback(song: song, in: list, fromBeginning: fromBeginning, album: album)
                            }
                        )
                    } label: {
                        HStack(spacing: 12) {
                            AudioStationAlbumCover(store: store, album: album, authorization: session,
                                transport: store.makeSession(for: session.baseURL, dsmSession: connection.dsmSession))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(AudioDisplayText.display(album.name))
                                    .font(.body.weight(.medium))
                                    .lineLimit(1)
                                if let subtitle = albumSubtitle(album) {
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundStyle(DeviceInformationStyle.note)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                }
            }
        }
        .nastartListSection()
    }

    private var filteredFolderEntries: [AudioStationFolderEntry] {
        let query = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.folderEntries }
        return store.folderEntries.filter { entry in
            entry.displayName.localizedCaseInsensitiveContains(query)
                || (entry.song?.title.localizedCaseInsensitiveContains(query) == true)
                || (entry.song?.artist?.localizedCaseInsensitiveContains(query) == true)
        }
    }

    private var filteredPlaylists: [AudioStationPlaylist] {
        let query = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.playlists }
        return store.playlists.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    @ViewBuilder
    private func foldersSection(session: AudioStationSession) -> some View {
        Section {
            if !store.folderBreadcrumbs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button("全部目录") {
                            Task { await store.navigateFolderBreadcrumb(to: nil) }
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.bordered)
                        ForEach(Array(store.folderBreadcrumbs.enumerated()), id: \.element.id) { index, crumb in
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Button(crumb.displayName) {
                                Task { await store.navigateFolderBreadcrumb(to: index) }
                            }
                            .font(.caption.weight(.semibold))
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            if filteredFolderEntries.isEmpty && !store.isLoadingContent && !store.isLoadingFolders {
                NastartEmptyStateCard(
                    symbol: "folder",
                    title: store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "目录为空" : "暂无匹配项",
                    message: store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "当前文件夹暂无音频或子目录"
                        : "请调整搜索关键词或清空搜索后重试"
                )
            } else {
                let folderSongs = filteredFolderEntries.compactMap(\.song)
                ForEach(filteredFolderEntries) { entry in
                    if entry.isFolder {
                        Button {
                            Task { await store.openFolder(entry) }
                        } label: {
                            Label(entry.displayName, systemImage: "folder.fill")
                                .foregroundStyle(.primary)
                        }
                    } else if let song = entry.song {
                        songRow(song, in: folderSongs, session: session)
                    }
                }
            }
        } header: {
            Text(store.folderBreadcrumbs.last?.displayName ?? "音乐文件夹")
        }
        .nastartListSection()
    }

    @ViewBuilder
    private func songsSection(_ list: [AudioStationSong], title: String, session: AudioStationSession) -> some View {
        Section("\(title)（\(list.count)）") {
            if !list.isEmpty {
                Button {
                    if let first = list.first {
                        launchPlayback(song: first, in: list, fromBeginning: true)
                    }
                } label: {
                    Label("播放全部 · \(store.effectiveDeliveryMode.badgeText)", systemImage: "play.fill")
                        .foregroundStyle(AppTheme.accentText)
                }
            }
            ForEach(list) { song in
                songRow(song, in: list, session: session)
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private func artistsSection(session: AudioStationSession) -> some View {
        Section("艺术家（\(store.artists.count)）") {
            ForEach(store.artists) { artist in
                NavigationLink {
                    AudioStationTrackCollectionView(
                        title: AudioDisplayText.display(artist.name),
                        subtitle: "全部曲目",
                        collectionSymbol: "person.wave.2",
                        store: store,
                        dsmSession: connection.dsmSession,
                        loader: { try await store.loadArtistSongs(artist) },
                        onLaunchPlayback: { song, list, fromBeginning in
                            launchPlayback(song: song, in: list, fromBeginning: fromBeginning)
                        }
                    )
                } label: {
                    Label(AudioDisplayText.display(artist.name), systemImage: "person.wave.2")
                }
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private func playlistsSection(session: AudioStationSession) -> some View {
        Section("播放列表（\(filteredPlaylists.count)）") {
            if filteredPlaylists.isEmpty && !store.isLoadingContent {
                NastartEmptyStateCard(
                    symbol: "music.note.list",
                    title: store.playlists.isEmpty ? "暂无播放列表" : "暂无匹配播放列表",
                    message: store.playlists.isEmpty ? "在群晖 Audio Station 创建播放列表后将显示在这里" : "请调整搜索关键词或清空搜索"
                )
            } else {
                ForEach(filteredPlaylists) { playlist in
                    NavigationLink {
                        AudioStationTrackCollectionView(
                            title: playlist.displayName,
                            subtitle: store.playlistSubtitle(for: playlist),
                            playlist: playlist,
                            collectionSymbol: "music.note.list",
                            store: store,
                            dsmSession: connection.dsmSession,
                            loader: { try await store.loadPlaylistSongs(playlist) },
                            onLaunchPlayback: { song, list, fromBeginning in
                                launchPlayback(song: song, in: list, fromBeginning: fromBeginning, keepCollectionScoped: true)
                            }
                        )
                    } label: {
                        Label(playlist.displayName, systemImage: "music.note.list")
                    }
                }
            }
        }
        .nastartListSection()
    }

    private func songRow(_ song: AudioStationSong, in list: [AudioStationSong], session: AudioStationSession) -> some View {
        HStack(spacing: 10) {
            Button {
                handleSongTap(song, in: list)
            } label: {
                HStack(spacing: 12) {
                    AudioStationCoverThumb(
                        identity: song.id, kind: .song,
                        url: store.coverURL(for: song.id),
                        urlSession: store.makeSession(for: session.baseURL, dsmSession: connection.dsmSession)
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text(AudioDisplayText.display(song.title))
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if !song.displaySubtitle.isEmpty {
                            Text(AudioDisplayText.display(song.displaySubtitle))
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(song.qualityBadge)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(store.effectiveDeliveryMode == .directPassthrough ? MediaReadableInk.direct : AppTheme.accentText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.secondary.opacity(0.14), in: Capsule())
                        if let duration = song.durationSeconds {
                            Text(formatClock(duration))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(DeviceInformationStyle.note)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            AudioStationTrackTrailingMenu(song: song, store: store) {
                playlistTarget = AudioStationPlaylistPickerTarget(
                    song: song,
                    expectedAuthorization: store.authorizationGeneration
                )
            }
        }
        .contextMenu {
            AudioStationTrackContextMenuItems(song: song, store: store) {
                playlistTarget = AudioStationPlaylistPickerTarget(
                    song: song,
                    expectedAuthorization: store.authorizationGeneration
                )
            }
        }
    }

    private func handleSongTap(_ song: AudioStationSong, in list: [AudioStationSong]) {
        if let saved = store.savedResumeSeconds(for: song) {
            pendingPlayContext = AudioStationPendingSongSelection(song: song, queueList: list, resumeSeconds: saved)
        } else {
            launchPlayback(song: song, in: list, fromBeginning: false)
        }
    }

    private func launchPlayback(song: AudioStationSong, in list: [AudioStationSong], fromBeginning: Bool,
                                album: AudioStationAlbum? = nil, keepCollectionScoped: Bool = false) {
        guard let playbackHost else {
            DiagnosticLogStore.shared.record(
                .error,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.audiostation.missing_playback_host"
            )
            return
        }
        guard let built = store.playbackQueue(
            from: list,
            selected: song,
            playFromBeginning: fromBeginning,
            dsmSession: connection.dsmSession,
            album: album,
            keepCollectionScoped: keepCollectionScoped
        ) else { return }
        store.recordRecentSong(song)
        let deliveryMode = store.effectiveDeliveryMode
        let dsm = connection.dsmSession
        let folderSession = FolderPlaybackSession(
            queue: built.queue,
            initial: built.initial,
            prepare: { request, _ in
                PreparedFolderPlayback(request)
            }
        )
        if !keepCollectionScoped && AudioQueueSwitchingPreferences.scope() == .library {
            let storeRef = store
            let expectedAuth = store.authorizationGeneration
            folderSession.onQueueChange = { [weak storeRef, weak folderSession] updatedQueue in
                Task { @MainActor [weak storeRef, weak folderSession] in
                    guard let storeRef,
                          let folderSession,
                          storeRef.authorizationGeneration == expectedAuth,
                          let currentIndex = updatedQueue.currentIndex,
                          updatedQueue.playbackOrder.count - 1 - currentIndex <= 5,
                          storeRef.hasMoreSongs,
                          !storeRef.isLoadingMore else { return }
                    let moreRequests = await storeRef.loadMoreLibrarySongsForQueue(dsmSession: dsm)
                    let existingIDs = Set(folderSession.queue.requests.compactMap(\.sourceTrackID))
                    let filtered = moreRequests.filter { req in
                        guard let trackID = req.sourceTrackID else { return true }
                        return !existingIDs.contains(trackID)
                    }
                    if !filtered.isEmpty {
                        folderSession.append(filtered)
                    }
                }
            }
        }
        playbackHost.open(folderSession)
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.audiostation.play_started",
            details: [
                "deliveryMode": deliveryMode.rawValue,
                "codec": song.codec,
                "hasDSM": String(dsm != nil),
            ]
        )
    }

    private func albumSubtitle(_ album: AudioStationAlbum) -> String? {
        let parts = [
            album.displayArtist.map(AudioDisplayText.display),
            album.year.flatMap { $0 > 0 ? String($0) : nil },
            album.songCount.flatMap { $0 > 0 ? "\($0) 首" : nil }
        ]
        .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    fileprivate static func formatClockText(_ seconds: Double) -> String {
        let value = Int(seconds.isFinite ? max(0, seconds) : 0)
        return value >= 3600
            ? String(format: "%d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60)
            : String(format: "%02d:%02d", (value / 60) % 60, value % 60)
    }

    private func formatClock(_ seconds: Double) -> String {
        Self.formatClockText(seconds)
    }
}

private struct AudioStationPendingSongSelection: Identifiable {
    let id = UUID()
    let song: AudioStationSong
    let queueList: [AudioStationSong]
    let resumeSeconds: Double
}

private extension View {
    /// Presents Audio Station's resume-or-restart prompt on the currently visible view
    /// rather than a covered NavigationStack ancestor.
    func audioStationResumeConfirmation(
        selection: Binding<AudioStationPendingSongSelection?>,
        launch: @escaping (AudioStationSong, [AudioStationSong], Bool) -> Void
    ) -> some View {
        self
            .confirmationDialog(
                selection.wrappedValue.map { "继续播放《\($0.song.title)》？" } ?? "",
                isPresented: Binding(
                    get: { selection.wrappedValue != nil },
                    set: { if !$0 { selection.wrappedValue = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let pending = selection.wrappedValue {
                    Button("继续播放（\(AudioStationLibraryView.formatClockText(pending.resumeSeconds))）") {
                        selection.wrappedValue = nil
                        launch(pending.song, pending.queueList, false)
                    }
                    Button("从头播放") {
                        selection.wrappedValue = nil
                        launch(pending.song, pending.queueList, true)
                    }
                    Button("取消", role: .cancel) {
                        selection.wrappedValue = nil
                    }
                }
            }
            .onDisappear {
                selection.wrappedValue = nil
            }
    }
}

private struct AudioStationTrackCollectionView: View {
    let title: String
    let subtitle: String?
    var album: AudioStationAlbum? = nil
    var playlist: AudioStationPlaylist? = nil
    var collectionSymbol: String = "music.note.list"
    @ObservedObject var store: AudioStationStore
    let dsmSession: DSMSession?
    let loader: () async throws -> [AudioStationSong]
    let onLaunchPlayback: (AudioStationSong, [AudioStationSong], Bool) -> Void

    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @State private var songs: [AudioStationSong] = []
    @State private var searchQuery = ""
    @State private var loading = true
    @State private var errorMessage: String?
    @State private var pendingPlayContext: AudioStationPendingSongSelection?
    @State private var playlistTarget: AudioStationPlaylistPickerTarget?

    private var isStacked: Bool {
        entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .commandCenter
    }

    var body: some View {
        let query = AudioCollectionQuery(searchQuery)
        let visibleSongs = songs.filter { query.matches($0.title, $0.artist, $0.album) }
        NastartStackedPage { leadingWidth in
            let split = leadingWidth != nil
            HStack(alignment: .top, spacing: 0) {
                if let leadingWidth {
                    if let album, let authorization = store.session {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                albumSummary(album, authorization: authorization, vertical: true)
                                if !loading && errorMessage == nil, let first = visibleSongs.first {
                                    playAll(first, songs: visibleSongs)
                                        .buttonStyle(NastartPillButtonStyle(size: .small, tone: .inverted))
                                }
                            }
                            .padding(MediaInformationPageLayout.edge)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .nastartStackedGroup()
                            .padding(MediaInformationPageLayout.edge)
                        }
                        .frame(width: leadingWidth)
                        .accessibilityIdentifier("audiostation.album.stacked.summary")
                    } else if album == nil {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                collectionSummary(visibleCount: visibleSongs.count, vertical: true)
                                if !loading && errorMessage == nil, let first = visibleSongs.first {
                                    playAll(first, songs: visibleSongs)
                                        .buttonStyle(NastartPillButtonStyle(size: .small, tone: .inverted))
                                }
                            }
                            .padding(MediaInformationPageLayout.edge)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .nastartStackedGroup()
                            .padding(MediaInformationPageLayout.edge)
                        }
                        .frame(width: leadingWidth)
                        .accessibilityIdentifier("audiostation.collection.stacked.summary")
                    }
                }
                trackList(query: query, visibleSongs: visibleSongs, includesSummary: !split)
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(title)
        .searchable(text: $searchQuery, prompt: Text("audio.collection.search.tracks"))
        .task {
            loading = true
            errorMessage = nil
            defer { loading = false }
            do {
                songs = try await loader()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        .audioStationResumeConfirmation(
            selection: $pendingPlayContext,
            launch: onLaunchPlayback
        )
        .audioStationPlaylistPicker(target: $playlistTarget, store: store)
    }

    private func trackList(query: AudioCollectionQuery, visibleSongs: [AudioStationSong], includesSummary: Bool) -> some View {
        List {
            if includesSummary {
                if let album, let authorization = store.session {
                    Section { albumSummary(album, authorization: authorization, vertical: false) }.nastartListSection()
                } else if isStacked {
                    Section {
                        collectionSummary(visibleCount: visibleSongs.count, vertical: false)
                    }
                    .nastartListSection()
                    .accessibilityIdentifier("audiostation.collection.summary")
                }
            }
            if loading {
                Section {
                    NastartSkeletonRows(rowCount: 3)
                }
                .nastartListSection()
            } else if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .nastartListSection()
            } else {
                if includesSummary, let first = visibleSongs.first {
                    Section { playAll(first, songs: visibleSongs) }.nastartListSection()
                }
                Section {
                    if query.isActive, visibleSongs.isEmpty {
                        Text("audio.collection.search.no_matches").foregroundStyle(DeviceInformationStyle.note)
                    }
                    ForEach(visibleSongs) { song in
                        HStack(spacing: 10) {
                            Button {
                                handleTrackTap(song)
                            } label: {
                                HStack(spacing: 12) {
                                    Text(song.trackNumber.map { String(format: "%02d", $0) } ?? "—")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(DeviceInformationStyle.note)
                                        .frame(width: 24, alignment: .trailing)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(AudioDisplayText.display(song.title))
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        if let artist = song.artist {
                                            Text(AudioDisplayText.display(artist))
                                                .font(.caption)
                                                .foregroundStyle(DeviceInformationStyle.note)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    Text(song.qualityBadge)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(store.effectiveDeliveryMode == .directPassthrough ? MediaReadableInk.direct : AppTheme.accentText)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            AudioStationTrackTrailingMenu(song: song, store: store) {
                                playlistTarget = AudioStationPlaylistPickerTarget(
                                    song: song,
                                    expectedAuthorization: store.authorizationGeneration
                                )
                            }
                        }
                        .contextMenu {
                            AudioStationTrackContextMenuItems(song: song, store: store) {
                                playlistTarget = AudioStationPlaylistPickerTarget(
                                    song: song,
                                    expectedAuthorization: store.authorizationGeneration
                                )
                            }
                        }
                    }
                }
                .nastartListSection()
            }
        }
        .nastartPageList()
        .nastartStackedRoot()
    }

    private func albumSummary(_ album: AudioStationAlbum, authorization: AudioStationSession, vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                              : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            AudioStationAlbumCover(store: store, album: album, authorization: authorization,
                transport: store.makeSession(for: authorization.baseURL, dsmSession: dsmSession),
                surface: .albumDetail, size: vertical ? 144 : 86, cornerRadius: 12)
                .accessibilityLabel(Text("专辑封面"))
                .accessibilityIdentifier("audiostation.album.detail.cover")
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(vertical ? .title3 : .headline).accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(DeviceInformationStyle.note)
                }
            }
        }
    }

    private func collectionSummary(visibleCount: Int, vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                              : AnyLayout(HStackLayout(spacing: 16))
        let thumbSize: CGFloat = vertical ? 144 : 76
        return layout {
            if let playlist {
                AudioStationPlaylistCollageThumb(store: store, playlist: playlist, dsmSession: dsmSession, isShelf: false)
                    .frame(width: thumbSize, height: thumbSize)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppTheme.accent.opacity(0.12))
                    Image(systemName: collectionSymbol)
                        .font(.system(size: thumbSize * 0.36, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
                .frame(width: thumbSize, height: thumbSize)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(vertical ? .title3 : .headline).accessibilityAddTraits(.isHeader)
                let summaryText = [
                    subtitle,
                    loading ? nil : "\(visibleCount) 首曲目"
                ].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
                if !summaryText.isEmpty {
                    Text(summaryText).font(.subheadline).foregroundStyle(DeviceInformationStyle.note)
                }
            }
        }
    }

    private func playAll(_ first: AudioStationSong, songs: [AudioStationSong]) -> some View {
        Button {
            onLaunchPlayback(first, songs, true)
        } label: {
            Label("播放全部（\(songs.count) 首） · \(store.effectiveDeliveryMode.badgeText)", systemImage: "play.fill")
        }
        .foregroundStyle(AppTheme.accentText)
        .accessibilityIdentifier("audiostation.collection.play_all")
    }

    private func handleTrackTap(_ song: AudioStationSong) {
        if let saved = store.savedResumeSeconds(for: song) {
            pendingPlayContext = AudioStationPendingSongSelection(song: song, queueList: songs, resumeSeconds: saved)
        } else {
            onLaunchPlayback(song, songs, false)
        }
    }
}

private struct AudioStationPlaylistCollageThumb: View {
    @ObservedObject var store: AudioStationStore
    let playlist: AudioStationPlaylist
    let dsmSession: DSMSession?
    let isShelf: Bool

    var body: some View {
        let tiles = store.playlistCollageTiles(for: playlist)
        let songSignature = store.cachedPlaylistSongs[playlist.id]?.map(\.id).joined(separator: ",") ?? "unloaded"
        let taskKey = "\(store.authorizationGeneration.uuidString)|\(playlist.id)|\(songSignature)"
        AudioPlaylistCollageArtwork(items: tiles) { tile in
            Image(uiImage: tile.image)
                .resizable()
                .scaledToFill()
        } placeholder: {
            if isShelf {
                ZStack {
                    LinearGradient(
                        colors: [AppTheme.accent.opacity(0.24), .teal.opacity(0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "music.note.list")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            } else {
                Image(systemName: "music.note.list")
                    .foregroundStyle(AppTheme.accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AppTheme.accent.opacity(0.12))
            }
        }
        .task(id: taskKey) {
            await store.ensurePlaylistArtworkResolved(for: playlist, dsmSession: dsmSession)
        }
    }
}

/// Own the observation inside the cover so native collection cells update in place.
private struct AudioStationAlbumCover: View {
    @ObservedObject var store: AudioStationStore
    let album: AudioStationAlbum
    let authorization: AudioStationSession
    let transport: URLSession
    var surface: AudioStationArtwork.AlbumSurface = .library
    var size: CGFloat? = 44
    var cornerRadius: CGFloat = 8

    var body: some View {
        AudioStationCoverThumb(identity: album.id, kind: .album, url: store.albumCoverURL(for: album),
            urlSession: transport, albumFallback: (album, authorization),
            playedArtwork: store.playedArtwork(for: album, authorization: authorization),
            albumSurface: surface, size: size, cornerRadius: cornerRadius)
    }
}

private struct AudioStationCoverThumb: View {
    let identity: String
    let kind: AudioStationArtworkRequest.Kind
    let url: URL?
    let urlSession: URLSession
    var albumFallback: (AudioStationAlbum, AudioStationSession)? = nil
    var playedArtwork: AudioStationPlayedArtwork? = nil
    var albumSurface: AudioStationArtwork.AlbumSurface = .library
    var size: CGFloat? = 44
    var cornerRadius: CGFloat = 8
    var fallbackSymbol: String = "music.note"
    @State private var artwork = AudioStationArtworkSlot()
    @State private var missingAlbumRequest: AudioStationArtworkRequest?

    var body: some View {
        let request = AudioStationArtworkRequest(kind: kind, identity: identity, url: url)
        let original = artwork.image(for: request)
        let fallback = AudioStationPlayedArtwork.fallback(playedArtwork, original: original,
            confirmedMissing: missingAlbumRequest == request)
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.secondary.opacity(0.14))
            if let image = original ?? fallback?.image {
                Image(uiImage: UIImage(cgImage: image))
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: fallbackSymbol)
                    .font(size == nil ? .title2 : .caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .background {
            if let fallback {
                GeometryReader { proxy in
                    Color.clear.task(id: proxy.size) {
                        let rendered = proxy.size
                        guard rendered.width > 0, rendered.height > 0 else { return }
                        AudioStationArtwork.recordPlayedAlbumArtwork(albumID: identity,
                            event: "rendered surface=\(albumSurface.rawValue) \(fallback.diagnostic) renderPt=\(Int(rendered.width.rounded()))x\(Int(rendered.height.rounded()))")
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .task(id: request) {
            let result: AudioStationArtwork.Image?
            if let (album, authorization) = albumFallback {
                let albumResult = await AudioStationArtwork.loadAlbumResult(request, album: album,
                    authorization: authorization, using: urlSession, maxPixelSize: 640, surface: albumSurface)
                guard !Task.isCancelled else { return }
                if case .missing = albumResult {
                    missingAlbumRequest = request
                } else {
                    missingAlbumRequest = nil
                }
                result = albumResult.image
            } else {
                result = await AudioStationArtwork.load(request, using: urlSession, maxPixelSize: 640)
            }
            guard !Task.isCancelled else { return }
            artwork.set(result?.decoded, for: request)
            if kind == .album {
                AudioStationArtwork.recordAlbumArtworkDisplay(request, surface: albumSurface, image: result?.decoded)
            }
        }
    }
}

private struct AudioStationCategoryBrowserView: View {
    @ObservedObject var store: AudioStationStore
    let tab: AudioStationTab
    let dsmSession: DSMSession?
    let session: AudioStationSession
    let onLaunchPlayback: (AudioStationSong, [AudioStationSong], Bool, AudioStationAlbum?, Bool) -> Void
    @State private var pendingPlayContext: AudioStationPendingSongSelection?
    @State private var playlistTarget: AudioStationPlaylistPickerTarget?

    var body: some View {
        List {
            if store.isLoadingContent || (tab == .folders && store.isLoadingFolders) {
                Section {
                    NastartSkeletonRows(rowCount: 3)
                }
                .nastartListSection()
            } else {
                switch tab {
                case .albums:
                    albumsList
                case .folders:
                    foldersList
                case .songs:
                    songsList(store.songs, title: "全部歌曲")
                case .artists:
                    artistsList
                case .playlists:
                    playlistsList
                }
                if store.hasMore(for: tab) {
                    Section {
                        Button {
                            store.selectedTab = tab
                            Task { await store.loadMoreActiveTab() }
                        } label: {
                            HStack {
                                Spacer()
                                if store.isLoadingMore { ProgressView() } else { Text("加载更多") }
                                Spacer()
                            }
                        }
                        .disabled(store.isLoadingMore)
                    }
                    .nastartListSection()
                }
            }
        }
        .nastartInlineStackedPageList()
        .navigationTitle(tab.title)
        .accessibilityIdentifier("audiostation.category.list")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $store.searchText, prompt: "搜索歌曲、歌手或专辑")
        .onSubmit {
            store.selectedTab = tab
            Task { await store.loadActiveTab() }
        }
        .refreshable {
            store.selectedTab = tab
            await store.loadActiveTab()
        }
        .onAppear {
            if store.selectedTab != tab { store.selectedTab = tab }
        }
        .audioStationResumeConfirmation(
            selection: $pendingPlayContext,
            launch: launchFromCatalog
        )
        .audioStationPlaylistPicker(target: $playlistTarget, store: store)
    }

    private func launchFromCatalog(_ song: AudioStationSong, _ list: [AudioStationSong], _ fromBeginning: Bool) {
        onLaunchPlayback(song, list, fromBeginning, nil, false)
    }

    private func launchPlaylistFromCatalog(_ song: AudioStationSong, _ list: [AudioStationSong], _ fromBeginning: Bool) {
        onLaunchPlayback(song, list, fromBeginning, nil, true)
    }

    @ViewBuilder
    private var albumsList: some View {
        Section("专辑（\(store.albums.count)）") {
            ForEach(store.albums) { album in
                NavigationLink {
                    AudioStationTrackCollectionView(
                        title: AudioDisplayText.display(album.name),
                        subtitle: (album.displayArtist ?? album.albumArtist).map(AudioDisplayText.display),
                        album: album,
                        store: store,
                        dsmSession: dsmSession,
                        loader: { try await store.loadAlbumSongs(album, diagnosticDSMContext: dsmSession) },
                        onLaunchPlayback: { song, list, fromBeginning in
                            onLaunchPlayback(song, list, fromBeginning, album, false)
                        }
                    )
                } label: {
                    HStack(spacing: 12) {
                        AudioStationAlbumCover(store: store, album: album, authorization: session,
                            transport: store.makeSession(for: session.baseURL, dsmSession: dsmSession))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(AudioDisplayText.display(album.name)).font(.body.weight(.medium)).lineLimit(1)
                            if let artist = album.displayArtist {
                                Text(AudioDisplayText.display(artist)).font(.caption).foregroundStyle(DeviceInformationStyle.note).lineLimit(1)
                            }
                        }
                    }
                    .accessibilityIdentifier("audiostation.category.album." + album.name)
                }
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var artistsList: some View {
        Section("艺术家（\(store.artists.count)）") {
            ForEach(store.artists) { artist in
                NavigationLink {
                    AudioStationTrackCollectionView(
                        title: AudioDisplayText.display(artist.name),
                        subtitle: "全部曲目",
                        collectionSymbol: "person.wave.2",
                        store: store,
                        dsmSession: dsmSession,
                        loader: { try await store.loadArtistSongs(artist) },
                        onLaunchPlayback: launchFromCatalog
                    )
                } label: {
                    Label(AudioDisplayText.display(artist.name), systemImage: "person.wave.2")
                }
                .accessibilityIdentifier("audiostation.category.artist." + artist.name)
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var playlistsList: some View {
        Section("播放列表（\(store.playlists.count)）") {
            if store.playlists.isEmpty {
                NastartEmptyStateCard(
                    symbol: "music.note.list",
                    title: "暂无播放列表",
                    message: "在群晖 Audio Station 创建播放列表后将显示在这里"
                )
            } else {
                ForEach(store.playlists) { playlist in
                    NavigationLink {
                        AudioStationTrackCollectionView(
                            title: AudioDisplayText.display(playlist.displayName),
                            subtitle: store.playlistSubtitle(for: playlist),
                            playlist: playlist,
                            collectionSymbol: "music.note.list",
                            store: store,
                            dsmSession: dsmSession,
                            loader: { try await store.loadPlaylistSongs(playlist) },
                            onLaunchPlayback: launchPlaylistFromCatalog
                        )
                    } label: {
                        HStack(spacing: 12) {
                            AudioStationPlaylistCollageThumb(
                                store: store,
                                playlist: playlist,
                                dsmSession: dsmSession,
                                isShelf: false
                            )
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(AudioDisplayText.display(playlist.displayName))
                                    .font(.body.weight(.medium))
                                    .lineLimit(1)
                                if let sub = store.playlistSubtitle(for: playlist) {
                                    Text(sub)
                                        .font(.caption)
                                        .foregroundStyle(DeviceInformationStyle.note)
                                }
                            }
                        }
                    }
                    .accessibilityIdentifier("audiostation.category.playlist." + playlist.displayName)
                }
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var foldersList: some View {
        Section {
            if !store.folderBreadcrumbs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button("全部目录") {
                            Task { await store.navigateFolderBreadcrumb(to: nil) }
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.bordered)
                        ForEach(Array(store.folderBreadcrumbs.enumerated()), id: \.element.id) { index, crumb in
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                            Button(crumb.displayName) {
                                Task { await store.navigateFolderBreadcrumb(to: index) }
                            }
                            .font(.caption.weight(.semibold))
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            let folderSongs = store.folderEntries.compactMap(\.song)
            ForEach(store.folderEntries) { entry in
                if entry.isFolder {
                    Button {
                        Task { await store.openFolder(entry) }
                    } label: {
                        Label(entry.displayName, systemImage: "folder.fill").foregroundStyle(.primary)
                    }
                } else if let song = entry.song {
                    categorySongRow(song, in: folderSongs)
                }
            }
        } header: {
            Text(store.folderBreadcrumbs.last?.displayName ?? "音乐文件夹")
        }
        .nastartListSection()
    }

    @ViewBuilder
    private func songsList(_ list: [AudioStationSong], title: String) -> some View {
        Section("\(title)（\(list.count)）") {
            if !list.isEmpty {
                Button {
                    if let first = list.first { launchFromCatalog(first, list, true) }
                } label: {
                    Label("播放全部 · \(store.effectiveDeliveryMode.badgeText)", systemImage: "play.fill")
                        .foregroundStyle(AppTheme.accentText)
                }
            }
            ForEach(list) { song in
                categorySongRow(song, in: list)
            }
        }
        .nastartListSection()
    }

    private func categorySongRow(_ song: AudioStationSong, in list: [AudioStationSong]) -> some View {
        HStack(spacing: 10) {
            Button {
                if let saved = store.savedResumeSeconds(for: song) {
                    pendingPlayContext = AudioStationPendingSongSelection(song: song, queueList: list, resumeSeconds: saved)
                } else {
                    launchFromCatalog(song, list, false)
                }
            } label: {
                HStack(spacing: 12) {
                    AudioStationCoverThumb(
                        identity: song.id, kind: .song,
                        url: store.coverURL(for: song.id),
                        urlSession: store.makeSession(for: session.baseURL, dsmSession: dsmSession)
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text(AudioDisplayText.display(song.title)).font(.body.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                        if !song.displaySubtitle.isEmpty {
                            Text(AudioDisplayText.display(song.displaySubtitle)).font(.caption).foregroundStyle(DeviceInformationStyle.note).lineLimit(1)
                        }
                    }
                    Spacer()
                    Text(song.qualityBadge)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.effectiveDeliveryMode == .directPassthrough ? MediaReadableInk.direct : AppTheme.accentText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            AudioStationTrackTrailingMenu(song: song, store: store) {
                playlistTarget = AudioStationPlaylistPickerTarget(
                    song: song,
                    expectedAuthorization: store.authorizationGeneration
                )
            }
        }
        .contextMenu {
            AudioStationTrackContextMenuItems(song: song, store: store) {
                playlistTarget = AudioStationPlaylistPickerTarget(
                    song: song,
                    expectedAuthorization: store.authorizationGeneration
                )
            }
        }
    }
}

private struct AudioStationPlaylistPickerTarget: Identifiable {
    let id = UUID()
    let song: AudioStationSong
    let expectedAuthorization: UUID
}

private struct AudioStationTrackContextMenuItems: View {
    let song: AudioStationSong
    @ObservedObject var store: AudioStationStore
    let onAddToPlaylist: () -> Void

    var body: some View {
        let liked = store.isFavorite(song)
        Button {
            _ = store.toggleFavorite(song)
        } label: {
            Label(
                liked ? "取消喜欢（本机收藏）" : "喜欢（仅本机收藏）",
                systemImage: liked ? "heart.fill" : "heart"
            )
        }
        .accessibilityIdentifier("audiostation.song.favorite.\(song.id)")

        Button {
            onAddToPlaylist()
        } label: {
            Label("加入歌单…", systemImage: "text.badge.plus")
        }
        .accessibilityIdentifier("audiostation.song.add_to_playlist.\(song.id)")
    }
}

private struct AudioStationTrackTrailingMenu: View {
    let song: AudioStationSong
    @ObservedObject var store: AudioStationStore
    let onAddToPlaylist: () -> Void

    var body: some View {
        let liked = store.isFavorite(song)
        HStack(spacing: 6) {
            if liked {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.accent)
                    .accessibilityLabel("已加入本机收藏")
            }
            Menu {
                AudioStationTrackContextMenuItems(song: song, store: store, onAddToPlaylist: onAddToPlaylist)
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("更多歌曲操作")
            .accessibilityIdentifier("audiostation.song.menu.\(song.id)")
        }
    }
}

private extension View {
    func audioStationPlaylistPicker(
        target: Binding<AudioStationPlaylistPickerTarget?>,
        store: AudioStationStore
    ) -> some View {
        sheet(item: target) { item in
            AudioStationPlaylistPickerSheet(
                song: item.song,
                expectedAuthorization: item.expectedAuthorization,
                store: store
            )
        }
    }
}

private struct AudioStationPlaylistPickerSheet: View {
    let song: AudioStationSong
    let expectedAuthorization: UUID
    @ObservedObject var store: AudioStationStore
    @Environment(\.dismiss) private var dismiss

    @State private var loading = true
    @State private var playlists: [AudioStationPlaylist] = []
    @State private var writingPlaylistID: String?
    @State private var statusMessage: String?
    @State private var newPlaylistName = ""
    @State private var isCreating = false
    @State private var pendingCreatedPlaylist: AudioStationPlaylist?

    var body: some View {
        let liked = store.isFavorite(song)
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(AudioDisplayText.display(song.title))
                            .font(.headline)
                        if !song.displaySubtitle.isEmpty {
                            Text(AudioDisplayText.display(song.displaySubtitle))
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                        }
                    }
                    Button {
                        _ = store.toggleFavorite(song)
                    } label: {
                        Label(
                            liked ? "取消喜欢（本机收藏）" : "喜欢（仅本机收藏）",
                            systemImage: liked ? "heart.fill" : "heart"
                        )
                        .foregroundStyle(liked ? AppTheme.accent : .primary)
                    }
                    .accessibilityIdentifier("audiostation.picker.favorite")
                } footer: {
                    Text(AudioStationSongFavoriteCapability.localDisclosure)
                        .font(.caption2)
                }

                if let statusMessage {
                    Section {
                        Text(statusMessage)
                            .font(.subheadline)
                            .accessibilityIdentifier("audiostation.playlist.picker.status")
                    }
                }

                if !store.canEditPlaylists(expectedAuthorization: expectedAuthorization) {
                    Section {
                        Text("当前账号缺少可写歌单权限（只读）或授权已切换，无法写入歌单。")
                            .foregroundStyle(DeviceInformationStyle.note)
                            .accessibilityIdentifier("audiostation.playlist.picker.readonly")
                    }
                } else {
                    Section("＋ 新建歌单并加入") {
                        HStack(spacing: 10) {
                            TextField("输入新歌单名称", text: $newPlaylistName)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("audiostation.playlist.picker.create_name")
                            Button {
                                Task {
                                    isCreating = true
                                    let outcome = await store.createPlaylistAndAddSong(
                                        song,
                                        named: newPlaylistName,
                                        existingCreatedPlaylist: pendingCreatedPlaylist,
                                        expectedAuthorization: expectedAuthorization
                                    )
                                    isCreating = false
                                    switch outcome {
                                    case .added(let created, let count):
                                        pendingCreatedPlaylist = nil
                                        newPlaylistName = ""
                                        if !playlists.contains(where: { $0.id == created.id }) {
                                            playlists.insert(created, at: 0)
                                        }
                                        statusMessage = AudioStationPlaylistActionResult.added(
                                            playlistName: created.displayName,
                                            trackCount: count
                                        ).message
                                    case .createdNeedsAddRetry(let created, let reason):
                                        pendingCreatedPlaylist = created
                                        if !playlists.contains(where: { $0.id == created.id }) {
                                            playlists.insert(created, at: 0)
                                        }
                                        statusMessage = "已创建歌单「\(created.displayName)」，但加歌失败：\(reason)"
                                    case .readOnly:
                                        pendingCreatedPlaylist = nil
                                        statusMessage = AudioStationPlaylistActionResult.readOnly.message
                                    case .accountChanged:
                                        pendingCreatedPlaylist = nil
                                        statusMessage = AudioStationPlaylistActionResult.accountChanged.message
                                    case .failed(let reason):
                                        statusMessage = reason
                                    }
                                }
                            } label: {
                                if isCreating {
                                    ProgressView()
                                } else {
                                    Text("创建并加入")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.accentText)
                                }
                            }
                            .disabled(isCreating || writingPlaylistID != nil
                                || newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .accessibilityIdentifier("audiostation.playlist.picker.create_submit")
                        }
                        if let pendingCreatedPlaylist {
                            Button {
                                Task {
                                    isCreating = true
                                    let outcome = await store.createPlaylistAndAddSong(
                                        song,
                                        named: pendingCreatedPlaylist.name,
                                        existingCreatedPlaylist: pendingCreatedPlaylist,
                                        expectedAuthorization: expectedAuthorization
                                    )
                                    isCreating = false
                                    switch outcome {
                                    case .added(let created, let count):
                                        self.pendingCreatedPlaylist = nil
                                        statusMessage = AudioStationPlaylistActionResult.added(
                                            playlistName: created.displayName,
                                            trackCount: count
                                        ).message
                                    case .createdNeedsAddRetry(_, let reason):
                                        statusMessage = "仅重试加入「\(pendingCreatedPlaylist.displayName)」仍失败：\(reason)"
                                    case .readOnly:
                                        self.pendingCreatedPlaylist = nil
                                        statusMessage = AudioStationPlaylistActionResult.readOnly.message
                                    case .accountChanged:
                                        self.pendingCreatedPlaylist = nil
                                        statusMessage = AudioStationPlaylistActionResult.accountChanged.message
                                    case .failed(let reason):
                                        statusMessage = reason
                                    }
                                }
                            } label: {
                                Label("仅重试加入「\(pendingCreatedPlaylist.displayName)」（不重复建表）", systemImage: "arrow.clockwise")
                                    .foregroundStyle(.orange)
                            }
                            .disabled(isCreating || writingPlaylistID != nil)
                            .accessibilityIdentifier("audiostation.playlist.picker.retry_add")
                        }
                    }

                    if loading {
                        Section {
                            HStack(spacing: 12) {
                                ProgressView()
                                Text("正在读取可编辑歌单…")
                            }
                        }
                    } else if playlists.isEmpty {
                        Section {
                            Text("暂无可编辑的普通歌单（系统预设、共享或智能歌单不可写入，可在上方新建）")
                                .foregroundStyle(DeviceInformationStyle.note)
                                .accessibilityIdentifier("audiostation.playlist.picker.empty")
                        }
                    } else {
                        Section("加入可编辑歌单") {
                            ForEach(playlists) { playlist in
                                Button {
                                    Task {
                                        writingPlaylistID = playlist.id
                                        let result = await store.addSong(
                                            song,
                                            to: playlist,
                                            expectedAuthorization: expectedAuthorization
                                        )
                                        writingPlaylistID = nil
                                        statusMessage = result.message
                                    }
                                } label: {
                                    HStack {
                                        Label(AudioDisplayText.display(playlist.displayName), systemImage: "music.note.list")
                                        Spacer()
                                        if writingPlaylistID == playlist.id {
                                            ProgressView()
                                        }
                                    }
                                }
                                .disabled(writingPlaylistID != nil || isCreating)
                                .accessibilityIdentifier("audiostation.playlist.picker.target." + playlist.id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("歌曲操作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("audiostation.playlist.picker.done")
                }
            }
            .task {
                loading = true
                playlists = await store.loadEditablePlaylists(expectedAuthorization: expectedAuthorization)
                loading = false
            }
        }
    }
}

private struct AudioStationFavoritesCollectionView: View {
    @ObservedObject var store: AudioStationStore
    let dsmSession: DSMSession?
    let onLaunchPlayback: (AudioStationSong, [AudioStationSong], Bool) -> Void

    @State private var pendingPlayContext: AudioStationPendingSongSelection?
    @State private var playlistTarget: AudioStationPlaylistPickerTarget?

    var body: some View {
        let songs = store.favoriteSongs
        List {
            Section {
                Text(AudioStationSongFavoriteCapability.localDisclosure)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
            }
            .nastartListSection()

            if songs.isEmpty {
                Section {
                    NastartEmptyStateCard(
                        symbol: "heart",
                        title: "还没有本机喜欢的歌曲",
                        message: "在播放页或曲目菜单中点击喜欢，将把当前曲目收藏至本机当前账号"
                    )
                    .accessibilityIdentifier("audiostation.favorites.empty")
                }
                .nastartListSection()
            } else {
                if let first = songs.first {
                    Section {
                        Button {
                            onLaunchPlayback(first, songs, true)
                        } label: {
                            Label("全部播放（\(songs.count) 首） · \(store.effectiveDeliveryMode.badgeText)", systemImage: "play.fill")
                                .foregroundStyle(AppTheme.accentText)
                        }
                        .accessibilityIdentifier("audiostation.favorites.play_all")
                    }
                    .nastartListSection()
                }
                Section("本机收藏（\(songs.count)）") {
                    ForEach(songs) { song in
                        HStack(spacing: 10) {
                            Button {
                                if let saved = store.savedResumeSeconds(for: song) {
                                    pendingPlayContext = AudioStationPendingSongSelection(song: song, queueList: songs, resumeSeconds: saved)
                                } else {
                                    onLaunchPlayback(song, songs, !song.allowsListResume)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    if let session = store.session {
                                        AudioStationCoverThumb(
                                            identity: song.id,
                                            kind: .song,
                                            url: store.coverURL(for: song.id),
                                            urlSession: store.makeSession(for: session.baseURL, dsmSession: dsmSession)
                                        )
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(AudioDisplayText.display(song.title))
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        if !song.displaySubtitle.isEmpty {
                                            Text(AudioDisplayText.display(song.displaySubtitle))
                                                .font(.caption)
                                                .foregroundStyle(DeviceInformationStyle.note)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            AudioStationTrackTrailingMenu(song: song, store: store) {
                                playlistTarget = AudioStationPlaylistPickerTarget(
                                    song: song,
                                    expectedAuthorization: store.authorizationGeneration
                                )
                            }
                        }
                    }
                }
                .nastartListSection()
            }
        }
        .nastartInlineStackedPageList()
        .navigationTitle("我喜欢")
        .navigationBarTitleDisplayMode(.inline)
        .audioStationResumeConfirmation(selection: $pendingPlayContext, launch: onLaunchPlayback)
        .audioStationPlaylistPicker(target: $playlistTarget, store: store)
    }
}

private struct AudioStationRecentCollectionView: View {
    @ObservedObject var store: AudioStationStore
    let dsmSession: DSMSession?
    let onLaunchPlayback: (AudioStationSong, [AudioStationSong]) -> Void

    @State private var playlistTarget: AudioStationPlaylistPickerTarget?

    var body: some View {
        let songs = store.recentSongs
        List {
            Section {
                Text("轻量记录近期播放的曲目；普通歌曲每次起播均从 00:00 开始，不强制恢复断点。")
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
            }
            .nastartListSection()

            if songs.isEmpty {
                Section {
                    NastartEmptyStateCard(
                        symbol: "clock.arrow.circlepath",
                        title: "暂无最近播放记录",
                        message: "播放 Audio Station 曲目后，这里会按账号独立保留最近播放入口"
                    )
                    .accessibilityIdentifier("audiostation.recent.empty")
                }
                .nastartListSection()
            } else {
                if let first = songs.first {
                    Section {
                        Button {
                            onLaunchPlayback(first, songs)
                        } label: {
                            Label("全部从头播放（\(songs.count) 首）", systemImage: "play.fill")
                                .foregroundStyle(AppTheme.accentText)
                        }
                        .accessibilityIdentifier("audiostation.recent.play_all")
                    }
                    .nastartListSection()
                }
                Section("最近播放（\(songs.count)）") {
                    ForEach(songs) { song in
                        HStack(spacing: 10) {
                            Button {
                                onLaunchPlayback(song, songs)
                            } label: {
                                HStack(spacing: 12) {
                                    if let session = store.session {
                                        AudioStationCoverThumb(
                                            identity: song.id,
                                            kind: .song,
                                            url: store.coverURL(for: song.id),
                                            urlSession: store.makeSession(for: session.baseURL, dsmSession: dsmSession)
                                        )
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(AudioDisplayText.display(song.title))
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        if !song.displaySubtitle.isEmpty {
                                            Text(AudioDisplayText.display(song.displaySubtitle))
                                                .font(.caption)
                                                .foregroundStyle(DeviceInformationStyle.note)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            AudioStationTrackTrailingMenu(song: song, store: store) {
                                playlistTarget = AudioStationPlaylistPickerTarget(
                                    song: song,
                                    expectedAuthorization: store.authorizationGeneration
                                )
                            }
                        }
                    }
                }
                .nastartListSection()
            }
        }
        .nastartInlineStackedPageList()
        .navigationTitle("最近播放")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !songs.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("清空") { store.clearRecentSongs() }
                        .accessibilityIdentifier("audiostation.recent.clear")
                }
            }
        }
        .audioStationPlaylistPicker(target: $playlistTarget, store: store)
    }
}
