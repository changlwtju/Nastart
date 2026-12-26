import AVFoundation
import NetworkMedia
import SwiftUI
import UIKit

/// Browsing mode inside the Apple TV Audio Station library.
enum TVAudioStationTab: String, CaseIterable, Identifiable {
    case albums
    case folders
    case songs
    case artists
    case playlists
    case favorites
    case recent

    var id: String { rawValue }

    fileprivate func catalogFocusID(_ itemID: String) -> String {
        let kind: String
        switch self {
        case .albums: kind = "album"
        case .songs: kind = "song"
        case .artists: kind = "artist"
        case .playlists: kind = "playlist"
        default: kind = rawValue
        }
        return "tv.audiostation.\(kind).\(itemID)"
    }

    var title: String {
        switch self {
        case .albums: return "专辑"
        case .folders: return "文件夹"
        case .songs: return "全部歌曲"
        case .artists: return "艺术家"
        case .playlists: return "播放列表"
        case .favorites: return "我喜欢"
        case .recent: return "最近播放"
        }
    }
}

struct TVAudioStationPlaybackSheet {
    let requests: [TVAudioTrackRequest]
    let startingIndex: Int
    var launchOrigin: String = "audioStation"
    var tapUptimeNs: UInt64 = DispatchTime.now().uptimeNanoseconds
}

@MainActor
final class TVAudioStationStore: ObservableObject {
    @Published private(set) var session: AudioStationSession? {
        didSet {
            if oldValue != session {
                catalogPositions.removeAll()
                cachedPlaylistSongs.removeAll()
                syncFavoritesForCurrentSession()
            }
        }
    }
    @Published private(set) var isAuthorizing = false
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var errorMessage: String?
    @Published var passthrough: AudioStationPassthroughPreferences {
        didSet { if let preferences { passthrough.save(to: preferences) } }
    }
    @Published var tab: TVAudioStationTab = .albums
    @Published var keyword = ""
    @Published private(set) var albums: [AudioStationAlbum] = []
    @Published private(set) var songs: [AudioStationSong] = []
    @Published private(set) var artists: [AudioStationArtist] = []
    @Published private(set) var playlists: [AudioStationPlaylist] = []
    @Published private(set) var folderBreadcrumbs: [AudioStationFolderEntry] = []
    @Published private(set) var folderEntries: [AudioStationFolderEntry] = []
    @Published private(set) var favoriteSongIDs: Set<String> = []
    @Published private(set) var recentRecords: [AudioRecentSongRecord] = []
    @Published private(set) var cachedPlaylistSongs: [String: [AudioStationSong]] = [:]

    let initialServer: URL?
    private var transportSession: URLSession
    private let preferences: UserDefaults?
    private let resumeStore: LocalPlaybackResumeStore
    private let favoritesStore: AudioStationLocalFavoritesStore
    private let recentStore: AudioRecentPlaybackStore
    #if DEBUG
    private let fixtureClient: AudioStationClient?
    private let fixturePlaybackURL: URL?
    var isOfflineFixture: Bool { fixtureClient != nil }
    #endif

    private var client: AudioStationClient {
        #if DEBUG
        if let fixtureClient { return fixtureClient }
        #endif
        return AudioStationClient(session: transportSession)
    }
    private var authorizationGeneration = UUID()
    private var loadGeneration = UUID()
    private struct CatalogPosition {
        let keyword: String?
        let nextOffset: Int?
    }
    @Published private var catalogPositions: [TVAudioStationTab: CatalogPosition] = [:]
    private static let catalogPageSize = 100
    private var folderNavigation = AudioStationFolderNavigationState()
    @Published private(set) var isLoadingFolders = false

    init(initialServer: URL? = nil, transportSession: URLSession = .shared) {
        self.initialServer = initialServer
        self.transportSession = transportSession
        preferences = .standard
        resumeStore = .shared
        favoritesStore = .shared
        recentStore = .shared
        passthrough = .load()
        #if DEBUG
        fixtureClient = nil
        fixturePlaybackURL = nil
        #endif
        syncFavoritesForCurrentSession()
    }

    #if DEBUG
    init(
        offlineClient: AudioStationClient,
        playbackURL: URL,
        savedResume: Bool = false,
        favoritesStore: AudioStationLocalFavoritesStore? = nil,
        canEditPlaylists: Bool = !ProcessInfo.processInfo.arguments.contains("--offline-audio-readonly-playlist")
    ) {
        initialServer = nil
        transportSession = AudioStationArtworkFixtureProtocol.session()
        preferences = nil
        passthrough = .init()
        fixtureClient = offlineClient
        fixturePlaybackURL = playbackURL
        let suite = "tv.audiostation.offline.resume"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        resumeStore = LocalPlaybackResumeStore(defaults: defaults)
        if let favoritesStore {
            self.favoritesStore = favoritesStore
        } else {
            let favSuite = "tv.audiostation.offline.favorites.\(UUID().uuidString)"
            let favDefaults = UserDefaults(suiteName: favSuite)!
            favDefaults.removePersistentDomain(forName: favSuite)
            self.favoritesStore = AudioStationLocalFavoritesStore(defaults: favDefaults)
        }
        let recSuite = "tv.audiostation.offline.recents.\(UUID().uuidString)"
        let recDefaults = UserDefaults(suiteName: recSuite)!
        recDefaults.removePersistentDomain(forName: recSuite)
        self.recentStore = AudioRecentPlaybackStore(defaults: recDefaults)
        let fixture = AudioStationSession(baseURL: URL(string: "http://127.0.0.1:1/")!,
            sid: "offline", username: "offline", version: "Offline", canEditPlaylists: canEditPlaylists)
        session = fixture
        if savedResume {
            let key = LocalPlaybackResumeStore.key(server: fixture.baseURL, account: fixture.username,
                path: "audiostation://album-1", byteLength: nil, modifiedAt: nil)
            resumeStore.save(key: key, position: 23, duration: 60, audioTrackID: nil,
                subtitleTrackID: nil, subtitlesDisabled: false)
        }
        syncFavoritesForCurrentSession()
    }
    #endif

    func updateTransport(_ urlSession: URLSession) {
        transportSession = urlSession
    }

    func cycleDeliveryMode() {
        let all = AudioStationDeliveryMode.allCases
        if let idx = all.firstIndex(of: passthrough.deliveryMode) {
            passthrough.deliveryMode = all[(idx + 1) % all.count]
        } else {
            passthrough.deliveryMode = .directPassthrough
        }
    }

    func verifyUsingAccount(_ account: TVNASAccount?) async {
        guard let account else { return }
        let targetURL = initialServer ?? account.server
        guard !isAuthorizing else { return }
        let authorization = UUID()
        authorizationGeneration = authorization
        isAuthorizing = true
        errorMessage = nil
        defer { if authorizationGeneration == authorization { isAuthorizing = false } }
        do {
            let verified = try await client.verifySession(
                baseURL: targetURL,
                sid: account.sid,
                username: account.user
            )
            guard authorizationGeneration == authorization, !Task.isCancelled else { return }
            session = verified
            await loadOverview()
        } catch {
            guard authorizationGeneration == authorization, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func signInStandalone(server: String, username: String, password: String, otp: String) async {
        let trimmed = server.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: candidate), url.host != nil else {
            errorMessage = AudioStationError.invalidAddress.localizedDescription
            return
        }
        guard !isAuthorizing else { return }
        let authorization = UUID()
        authorizationGeneration = authorization
        isAuthorizing = true
        errorMessage = nil
        defer { if authorizationGeneration == authorization { isAuthorizing = false } }
        do {
            let verified = try await client.signIn(
                baseURL: url,
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                otpCode: otp
            )
            guard authorizationGeneration == authorization, !Task.isCancelled else { return }
            session = verified
            await loadOverview()
        } catch {
            guard authorizationGeneration == authorization, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func disconnect() {
        authorizationGeneration = UUID()
        loadGeneration = UUID()
        isAuthorizing = false
        isLoading = false
        isLoadingMore = false
        catalogPositions = [:]
        session = nil
        albums = []
        songs = []
        artists = []
        playlists = []
        folderBreadcrumbs = []
        folderEntries = []
        folderNavigation.reset()
        isLoadingFolders = false
        cachedPlaylistSongs.removeAll()
        syncFavoritesForCurrentSession()
        errorMessage = nil
    }

    private func catalogKeyword(for tab: TVAudioStationTab) -> String? {
        guard tab == .albums || tab == .songs || tab == .artists else { return nil }
        let text = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    var canLoadMoreActiveTab: Bool {
        guard let catalog = catalogPositions[tab], catalog.keyword == catalogKeyword(for: tab) else { return false }
        return catalog.nextOffset != nil
    }

    func loadActiveTab(reuseCatalog: Bool = false) async {
        guard let session else { return }
        let selected = tab
        let request = UUID()
        loadGeneration = request
        isLoadingMore = false
        let query = catalogKeyword(for: selected)
        if reuseCatalog, let catalog = catalogPositions[selected], catalog.keyword == query {
            isLoading = false
            errorMessage = nil
            return
        }
        isLoading = true
        errorMessage = nil
        defer { if loadGeneration == request { isLoading = false } }
        let client = self.client
        do {
            switch selected {
            case .albums, .songs, .artists, .playlists:
                _ = try await loadCatalog(selected, session: session, keyword: query, offset: 0, request: request)
            case .folders:
                let folderNav = folderNavigation.beginReloadCurrent()
                isLoadingFolders = true
                defer { if folderNavigation.activeGeneration == folderNav.generation { isLoadingFolders = false } }
                let page = try await client.folders(session, id: folderNav.parentID)
                guard loadGeneration == request, !Task.isCancelled else {
                    _ = folderNavigation.fail(for: folderNav)
                    return
                }
                if folderNavigation.commit(page: page, for: folderNav) != nil {
                    syncFolderState()
                }
            case .favorites, .recent:
                syncFavoritesForCurrentSession()
            }
        } catch {
            guard loadGeneration == request, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreActiveTab() async -> String? {
        let selected = tab
        guard let session, !isLoading, !isLoadingMore, canLoadMoreActiveTab,
              let position = catalogPositions[selected], let offset = position.nextOffset else { return nil }
        let request = loadGeneration
        isLoadingMore = true
        errorMessage = nil
        defer { if loadGeneration == request { isLoadingMore = false } }
        do {
            return try await loadCatalog(selected, session: session, keyword: position.keyword, offset: offset, request: request)
        } catch {
            if loadGeneration == request, tab == selected, catalogKeyword(for: selected) == position.keyword,
               !Task.isCancelled, !(error is CancellationError), (error as? URLError)?.code != .cancelled {
                errorMessage = error.localizedDescription
            }
            return nil
        }
    }

    private func loadCatalog(_ selected: TVAudioStationTab, session: AudioStationSession, keyword: String?,
                             offset: Int, request: UUID) async throws -> String? {
        let client = self.client
        func isCurrent() -> Bool {
            loadGeneration == request && self.session == session && tab == selected
                && catalogKeyword(for: selected) == keyword && !Task.isCancelled
        }
        let pageSize = Self.catalogPageSize
        switch selected {
        case .albums:
            let page = try await client.albumPage(session, offset: offset, limit: pageSize, keyword: keyword)
            guard isCurrent() else { return nil }
            let result = try mergeCatalog(page, into: albums, tab: selected, keyword: keyword, offset: offset)
            albums = result.items
            return result.firstAddedID
        case .songs:
            let page = try await client.songPage(session, offset: offset, limit: pageSize, keyword: keyword)
            guard isCurrent() else { return nil }
            let result = try mergeCatalog(page, into: songs, tab: selected, keyword: keyword, offset: offset)
            songs = result.items
            return result.firstAddedID
        case .artists:
            let page = try await client.artistPage(session, offset: offset, limit: pageSize, keyword: keyword)
            guard isCurrent() else { return nil }
            let result = try mergeCatalog(page, into: artists, tab: selected, keyword: keyword, offset: offset)
            artists = result.items
            return result.firstAddedID
        case .playlists:
            let page = try await client.playlistPage(session, offset: offset, limit: pageSize)
            guard isCurrent() else { return nil }
            let result = try mergeCatalog(page, into: playlists, tab: selected, keyword: nil, offset: offset)
            playlists = result.items
            return result.firstAddedID
        case .folders, .favorites, .recent:
            return nil
        }
    }

    private func mergeCatalog<Item: Identifiable & Sendable>(
        _ page: AudioStationCatalogPage<Item>, into items: [Item], tab: TVAudioStationTab, keyword: String?, offset: Int
    ) throws -> (items: [Item], firstAddedID: Item.ID?) {
        let previous = offset == 0 ? [] : items
        var seen = Set(previous.map(\.id))
        let added = page.items.filter { seen.insert($0.id).inserted }
        let rawCount = page.rawCount ?? 0
        let total = page.total.flatMap { $0 >= 0 ? $0 : nil }
        let (next, overflow) = offset.addingReportingOverflow(rawCount)
        guard !overflow else { throw AudioStationError.invalidResponse }
        let hasMore = total.map { next < $0 } ?? (rawCount > 0)
        let repeated = added.isEmpty && !page.items.isEmpty
        if offset > 0, page.rawCount == nil || (hasMore && total != nil && (rawCount == 0 || repeated)) {
            throw AudioStationError.invalidResponse
        }
        // Advance by the server window before local deduplication and row filtering.
        catalogPositions[tab] = CatalogPosition(keyword: keyword,
            nextOffset: rawCount > 0 && hasMore && !repeated ? next : nil)
        return (previous + added, added.first?.id)
    }

    func loadOverview() async {
        guard let session else { return }
        let request = UUID()
        loadGeneration = request
        isLoadingMore = false
        isLoading = true
        errorMessage = nil
        defer { if loadGeneration == request { isLoading = false } }
        let client = self.client
        let search = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let filter = search.isEmpty ? nil : search
        let pageSize = Self.catalogPageSize
        async let fetchedAlbums = client.albumPage(session, limit: pageSize, keyword: filter)
        async let fetchedSongs = client.songPage(session, limit: pageSize, keyword: filter)
        async let fetchedArtists = client.artistPage(session, limit: pageSize, keyword: filter)
        async let fetchedPlaylists = client.playlistPage(session, limit: pageSize)
        let folderNav = folderNavigation.beginReloadCurrent()
        let auth = authorizationGeneration
        async let fetchedFolders = client.folders(session, id: folderNav.parentID)
        do {
            let (a, s, ar, pl, folders) = try await (fetchedAlbums, fetchedSongs, fetchedArtists, fetchedPlaylists, fetchedFolders)
            guard loadGeneration == request, authorizationGeneration == auth, !Task.isCancelled else {
                _ = folderNavigation.fail(for: folderNav)
                return
            }
            albums = try mergeCatalog(a, into: albums, tab: .albums, keyword: filter, offset: 0).items
            songs = try mergeCatalog(s, into: songs, tab: .songs, keyword: filter, offset: 0).items
            artists = try mergeCatalog(ar, into: artists, tab: .artists, keyword: filter, offset: 0).items
            playlists = try mergeCatalog(pl, into: playlists, tab: .playlists, keyword: nil, offset: 0).items
            if folderNavigation.commit(page: folders, for: folderNav) != nil {
                syncFolderState()
            }
        } catch {
            _ = folderNavigation.fail(for: folderNav)
            guard loadGeneration == request, authorizationGeneration == auth, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func syncFolderState() {
        folderBreadcrumbs = folderNavigation.breadcrumbs
        folderEntries = folderNavigation.entries
    }

    func openFolder(_ entry: AudioStationFolderEntry) async {
        guard let nav = folderNavigation.beginOpen(entry) else { return }
        await fetchFolderNavigation(nav)
    }

    func navigateFolder(to index: Int?) async {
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
        errorMessage = nil
        defer { if folderNavigation.activeGeneration == nav.generation { isLoadingFolders = false } }
        let client = self.client
        do {
            let page = try await client.folders(session, id: nav.parentID)
            guard authorizationGeneration == auth, !Task.isCancelled else {
                _ = folderNavigation.fail(for: nav)
                return
            }
            if folderNavigation.commit(page: page, for: nav) != nil {
                syncFolderState()
            }
        } catch {
            let stillActive = folderNavigation.fail(for: nav)
            guard stillActive, authorizationGeneration == auth, !Task.isCancelled,
                  !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func songsForAlbum(_ album: AudioStationAlbum) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        return try await client
            .songs(session, album: album.name, albumArtist: album.albumArtist)
    }

    func songsForArtist(_ artist: AudioStationArtist) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        return try await client
            .songs(session, artist: artist.name)
    }

    func songsForPlaylist(_ playlist: AudioStationPlaylist) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        let auth = authorizationGeneration
        let fetched = try await client.playlistSongs(session, playlistID: playlist.id)
        if authorizationGeneration == auth {
            cachedPlaylistSongs[playlist.id] = fetched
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
        return favoritesStore.records(in: session).map { index[$0.songID] ?? $0.asAudioStationSong }
    }

    var recentSongs: [AudioStationSong] {
        let index = knownSongIndex()
        return recentRecords.map { index[$0.songID] ?? $0.asAudioStationSong }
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
            let refreshed = try await client.playlists(session, offset: 0, limit: 200)
            guard authorizationGeneration == auth,
                  let current = self.session,
                  current.baseURL.absoluteString.lowercased() == scope.0,
                  current.username.lowercased() == scope.1 else {
                return []
            }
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

        switch await addSong(song, to: createdPlaylist, expectedAuthorization: auth) {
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

    var coverSession: URLSession { transportSession }

    func albumCoverURL(for album: AudioStationAlbum) -> URL? {
        guard let session else { return nil }
        return AudioStationClient(session: transportSession).albumCoverURL(session, album: album)
    }

    func coverURL(for songID: String) -> URL? {
        guard let session else { return nil }
        return AudioStationClient(session: transportSession).coverURL(session, songID: songID)
    }

    func resumeKey(for song: AudioStationSong, in session: AudioStationSession) -> String {
        LocalPlaybackResumeStore.key(
            server: session.baseURL,
            account: session.username,
            path: "audiostation://" + song.id,
            byteLength: song.filesize,
            modifiedAt: nil
        )
    }

    func savedResumePosition(for song: AudioStationSong) -> Double? {
        guard let session else { return nil }
        let key = resumeKey(for: song, in: session)
        guard let entry = resumeStore.entry(for: key), entry.positionSeconds > 0,
              song.allowsListResume else {
            return nil
        }
        return entry.positionSeconds
    }

    func buildPlayback(
        from list: [AudioStationSong],
        selected: AudioStationSong,
        fromBeginning: Bool,
        keepCollectionScoped: Bool = false
    ) -> TVAudioStationPlaybackSheet? {
        let tapNs = DispatchTime.now().uptimeNanoseconds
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
        recordRecentSong(selected)
        #if DEBUG
        if isOfflineFixture {
            guard let url = fixturePlaybackURL,
                  queueSongs.indices.contains(merged.startingIndex) else { return nil }
            let requests = queueSongs.map { song in
                let initialPosition = song.id == selected.id && !fromBeginning ? savedResumePosition(for: song) ?? 0 : 0
                return TVAudioTrackRequest(title: song.title + ".wav", url: url, fileExtension: "wav",
                    path: song.path, resumeKey: nil, artworkURL: coverURL(for: song.id),
                    albumArtworkURL: song.coverAlbum.flatMap(albumCoverURL(for:)),
                    audioStationArtworkID: song.id, albumArtworkID: song.coverAlbum?.id,
                    audioStationAlbum: song.coverAlbum, audioStationAuthorization: session,
                    sourceArtist: song.artist, sourceAlbum: song.album, durationSeconds: 60,
                    allowsSelfSignedCertificates: false, initialPosition: initialPosition, sourceSongID: song.id,
                    trackActions: makeTrackActionBridge(for: song))
            }
            return TVAudioStationPlaybackSheet(requests: requests, startingIndex: merged.startingIndex,
                                               launchOrigin: keepCollectionScoped ? "audioStationCollection" : "audioStation",
                                               tapUptimeNs: tapNs)
        }
        #endif
        guard let session else { return nil }
        let client = self.client
        let mode = passthrough.deliveryMode
        var requests: [TVAudioTrackRequest] = []
        var startingIndex = 0
        for song in queueSongs {
            guard let url = client.streamURL(session, songID: song.id, mode: mode) else { continue }
            let ext: String = switch mode {
            case .directPassthrough:
                song.codec.isEmpty ? "flac" : song.codec
            case .transcodeMP3:
                "mp3"
            case .transcodeWAV:
                "wav"
            }
            let key = resumeKey(for: song, in: session)
            let isSelected = song.id == selected.id
            let shouldResume = song.allowsListResume
            let timeline = isSelected
                ? TVAudioFolderQueueBuilder.savedResumeTimeline(
                    for: key,
                    playsFromBeginning: fromBeginning || !shouldResume,
                    resumeStore: resumeStore
                )
                : nil
            if isSelected {
                startingIndex = requests.count
            }
            let songArtwork = client.coverURL(session, songID: song.id)
            let coverAlbum = song.coverAlbum
            let albumArtwork = coverAlbum.flatMap(albumCoverURL(for:))
            if isSelected {
                AudioStationArtwork.recordQueueArtworkIdentity(song: song, selected: true, songURL: songArtwork, albumURL: albumArtwork)
            }
            requests.append(TVAudioTrackRequest(
                title: song.title + (ext.isEmpty ? "" : ".\(ext)"),
                url: url,
                fileExtension: ext,
                path: song.path,
                resumeKey: shouldResume ? key : nil,
                subtitleLyricsURL: client.lyricsURL(session, songID: song.id),
                artworkURL: songArtwork,
                albumArtworkURL: albumArtwork,
                audioStationArtworkID: song.id, albumArtworkID: coverAlbum?.id,
                audioStationAlbum: coverAlbum, audioStationAuthorization: session,
                sourceArtist: song.artist, sourceAlbum: song.album,
                durationSeconds: timeline?.duration ?? song.durationSeconds,
                byteLength: song.filesize,
                allowsSelfSignedCertificates: true,
                initialPosition: timeline?.position ?? 0,
                sourceSongID: song.id,
                trackActions: makeTrackActionBridge(for: song)
            ))
        }
        guard !requests.isEmpty else { return nil }
        return TVAudioStationPlaybackSheet(
            requests: requests,
            startingIndex: startingIndex,
            launchOrigin: keepCollectionScoped ? "audioStationCollection" : "audioStation",
            tapUptimeNs: tapNs
        )
    }
}

private enum TVAudioStationPlaybackSelection {
    struct Resume {
        let song: AudioStationSong
        let list: [AudioStationSong]
        let seconds: Double
        let keepCollectionScoped: Bool
    }

    case idle
    case playback(TVAudioStationPlaybackSheet)
    case resume(Resume)

    var isPresented: Bool {
        if case .idle = self { return false }
        return true
    }

    @MainActor mutating func select(
        _ song: AudioStationSong,
        in list: [AudioStationSong],
        store: TVAudioStationStore,
        keepCollectionScoped: Bool = false
    ) {
        if let seconds = store.savedResumePosition(for: song) {
            self = .resume(Resume(song: song, list: list, seconds: seconds, keepCollectionScoped: keepCollectionScoped))
        } else if let target = store.buildPlayback(from: list, selected: song, fromBeginning: false, keepCollectionScoped: keepCollectionScoped) {
            self = .playback(target)
        }
    }
}

private struct TVAudioStationPlaybackPresentation: ViewModifier {
    let store: TVAudioStationStore
    let client: TVDSMClient?
    @Binding var selection: TVAudioStationPlaybackSelection
    var onDismiss: (() -> Void)?
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    @State private var pendingHostTarget: TVAudioStationPlaybackSheet?

    func body(content: Content) -> some View {
        content
            .onChange(of: selectionIsDirectPlayback) { direct in
                guard direct, let audioHost, case .playback(let target) = selection else { return }
                selection = .idle
                launchInHost(target, using: audioHost)
            }
            .fullScreenCover(isPresented: Binding(
                get: { selectionIsCoverPresented },
                set: { if !$0 { selection = .idle } }
            ), onDismiss: {
                if let target = pendingHostTarget, let audioHost {
                    pendingHostTarget = nil
                    launchInHost(target, using: audioHost)
                } else {
                    onDismiss?()
                }
            }) {
                TVAudioStationPlaybackCover(
                    store: store,
                    client: client,
                    selection: $selection,
                    onConfirmHostedPlayback: audioHost == nil ? nil : { target in
                        pendingHostTarget = target
                        selection = .idle
                    }
                )
            }
    }

    private var selectionIsDirectPlayback: Bool {
        if case .playback = selection { return true }
        return false
    }

    private var selectionIsCoverPresented: Bool {
        switch selection {
        case .idle: return false
        case .resume: return true
        case .playback: return audioHost == nil
        }
    }

    private func launchInHost(_ target: TVAudioStationPlaybackSheet, using host: TVAudioPlaybackHost) {
        host.open(
            requests: target.requests,
            startingIndex: target.startingIndex,
            client: client,
            metadataSession: store.coverSession,
            sourceTitle: "Audio Station",
            launchOrigin: target.launchOrigin,
            tapUptimeNs: target.tapUptimeNs
        )
    }
}

private struct TVAudioStationPlaybackCover: View {
    let store: TVAudioStationStore
    let client: TVDSMClient?
    @Binding var selection: TVAudioStationPlaybackSelection
    var onConfirmHostedPlayback: ((TVAudioStationPlaybackSheet) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Choice?
    private enum Choice: Hashable { case resume, restart, cancel }

    var body: some View {
        switch selection {
        case .idle:
            EmptyView()
        case .playback(let target):
            TVAudioPlayerView(requests: target.requests, startingIndex: target.startingIndex, client: client,
                              metadataSession: store.coverSession)
        case .resume(let pending):
            VStack(alignment: .leading, spacing: 18) {
                Text("继续播放《\(AudioDisplayText.simplified(pending.song.title))》？")
                    .font(TVType.section)
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                choice("继续播放（\(audioStationClock(pending.seconds))）", .resume, id: "continue") {
                    play(pending, fromBeginning: false)
                }
                choice("从头播放", .restart, id: "restart") { play(pending, fromBeginning: true) }
                choice("取消", .cancel, id: "cancel") { dismiss() }
            }
            .padding(34)
            .frame(width: 660)
            .tvCardSurface()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .tvPageTheme(continuousCanvas: true)
            .defaultFocus($focused, .resume)
            .onExitCommand { dismiss() }
        }
    }

    private func choice(_ title: String, _ choice: Choice, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(TVType.body)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        }
        .buttonStyle(TVTileStyle())
        .focused($focused, equals: choice)
        .accessibilityIdentifier("tv.audiostation.resume.\(id)")
    }

    private func play(_ pending: TVAudioStationPlaybackSelection.Resume, fromBeginning: Bool) {
        guard let target = store.buildPlayback(
            from: pending.list,
            selected: pending.song,
            fromBeginning: fromBeginning,
            keepCollectionScoped: pending.keepCollectionScoped
        ) else { return }
        if let onConfirmHostedPlayback {
            onConfirmHostedPlayback(target)
        } else {
            // Move from the prompt to the player inside the same presentation.
            selection = .playback(target)
        }
    }
}

private func audioStationClock(_ seconds: Double) -> String {
    let value = Int(seconds.isFinite ? max(0, seconds) : 0)
    return value >= 3600
        ? String(format: "%d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60)
        : String(format: "%02d:%02d", (value / 60) % 60, value % 60)
}

/// Apple TV Audio Station entry point inside "存储与媒体".
struct TVAudioStationEntry: View {
    @EnvironmentObject private var state: TVAppState
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    @StateObject private var store: TVAudioStationStore
    @State private var serverInput = ""
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var otpInput = ""
    @State private var playbackSelection = TVAudioStationPlaybackSelection.idle
    @State private var showingMoreDialog = false
    @State private var trackActionTarget: TVAudioPlaylistPickerTarget?
    @FocusState private var focusedHomeID: String?
    @State private var rememberedHomeID: String?
    #if DEBUG
    @State private var didLoadOfflineCatalog = false
    #endif

    init(initialServer: URL? = nil) {
        _store = StateObject(wrappedValue: TVAudioStationStore(initialServer: initialServer))
    }

    #if DEBUG
    init(offlineClient: AudioStationClient, playbackURL: URL, savedResume: Bool) {
        _store = StateObject(wrappedValue: TVAudioStationStore(offlineClient: offlineClient,
            playbackURL: playbackURL, savedResume: savedResume))
    }
    #endif

    private var dsmClient: TVDSMClient? {
        state.nasAccount.map { TVDSMClient(account: $0) }
    }

    private var transportSession: URLSession {
        dsmClient?.transportSession ?? .shared
    }

    var body: some View {
        Group {
            if let session = store.session {
                libraryPage(session: session)
            } else {
                connectPage
            }
        }
        .tvPageTheme(continuousCanvas: true)
        .task(id: state.nasAccount?.sid) {
            #if DEBUG
            if store.isOfflineFixture {
                if !didLoadOfflineCatalog {
                    didLoadOfflineCatalog = true
                    await store.loadOverview()
                }
                return
            }
            #endif
            store.updateTransport(transportSession)
            if serverInput.isEmpty, let base = store.initialServer ?? state.nasAccount?.server {
                serverInput = NetworkConnectionAddress.displayText(for: base) ?? base.absoluteString
            }
            if usernameInput.isEmpty, let user = state.nasAccount?.user {
                usernameInput = user
            }
            if store.session == nil, let account = state.nasAccount {
                await store.verifyUsingAccount(account)
            }
        }
        .modifier(TVAudioStationPlaybackPresentation(store: store, client: dsmClient, selection: $playbackSelection))
        .fullScreenCover(item: $trackActionTarget) { target in
            TVAudioTrackActionOverlay(bridge: target.bridge)
        }
    }

    // MARK: - Verification & Login View

    private var connectPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(
                    title: "Audio Station",
                    subtitle: "验证 Audio Station 套件与权限，开启大屏原声直通播放"
                )

                if let account = state.nasAccount {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("使用已连接 NAS 校验权限").font(TVType.section)
                        Text("当前地址：\(NetworkConnectionAddress.displayText(for: account.server) ?? account.server.absoluteString) · 账号：\(account.user)")
                            .font(TVType.caption)
                            .foregroundStyle(TVTheme.note)
                        Button {
                            Task { await store.verifyUsingAccount(account) }
                        } label: {
                            Label(store.isAuthorizing ? "正在校验权限…" : "验证权限并进入 Audio Station",
                                  systemImage: "hifispeaker.fill")
                                .font(TVType.body.weight(.semibold))
                                .padding(.horizontal, 28)
                                .padding(.vertical, 18)
                        }
                        .buttonStyle(TVTileStyle())
                        .disabled(store.isAuthorizing)
                        .accessibilityIdentifier("tv.audiostation.verify")
                    }
                    .padding(30)
                    .tvCardSurface(radius: TVLayout.radius)
                }

                VStack(alignment: .leading, spacing: 18) {
                    Text("独立账号登录").font(TVType.section)
                    TextField("NAS 地址（如 https://nas.local:5001）", text: $serverInput)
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
                                server: serverInput,
                                username: usernameInput,
                                password: passwordInput,
                                otp: otpInput
                            )
                        }
                    } label: {
                        Label(store.isAuthorizing ? "正在连接…" : "验证并登录", systemImage: "arrow.right.circle.fill")
                            .font(TVType.body.weight(.semibold))
                            .padding(.horizontal, 28)
                            .padding(.vertical, 16)
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(store.isAuthorizing)
                }
                .padding(30)
                .tvCardSurface(radius: TVLayout.radius)

                passthroughCard

                if let errorMessage = store.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(TVType.body)
                        .foregroundStyle(.orange)
                }
            }
            .tvPageInsets()
        }
    }

    // MARK: - Library Content

    private func libraryPage(session: AudioStationSession) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                    HStack(alignment: .center, spacing: 20) {
                        TVPageHeading(title: "Audio Station", subtitle: "")
                        Spacer()

                        if let audioHost {
                            TVAudioNowPlayingHeaderButton(host: audioHost)
                        }

                        TVHeaderActionButton(title: "更多", systemImage: "ellipsis.circle") {
                            showingMoreDialog = true
                        }
                        .focused($focusedHomeID, equals: "tv.audiostation.more")
                        .id("tv.audiostation.more")
                        .onMoveCommand { direction in
                            if direction == .down {
                                focusedHomeID = "tv.audiostation.search"
                            }
                        }
                        .accessibilityIdentifier("tv.audiostation.more")
                        .confirmationDialog(
                            [session.version.map { "Audio Station \($0)" }, store.passthrough.deliveryMode.title]
                                .compactMap { $0 }
                                .joined(separator: " · "),
                            isPresented: $showingMoreDialog,
                            titleVisibility: .visible
                        ) {
                            ForEach(AudioStationDeliveryMode.allCases, id: \.self) { mode in
                                Button(store.passthrough.deliveryMode == mode ? "✓ \(mode.title)" : mode.title) {
                                    store.passthrough.deliveryMode = mode
                                }
                                .accessibilityIdentifier("tv.audiostation.passthrough")
                            }
                            Button("刷新媒体库") {
                                Task { await store.loadOverview() }
                            }
                            Button("断开连接", role: .destructive) {
                                store.disconnect()
                            }
                            Button("取消", role: .cancel) {}
                        }
                    }
                    .focusSection()

                    HStack(spacing: 14) {
                        TextField("搜索歌曲、歌手或专辑", text: $store.keyword)
                            .onSubmit { Task { await store.loadActiveTab() } }
                            .focused($focusedHomeID, equals: "tv.audiostation.search")
                            .id("tv.audiostation.search")
                            .onMoveCommand { direction in
                                if direction == .down {
                                    focusedHomeID = "tv.audiostation.stat.\(store.tab.rawValue)"
                                }
                            }
                            .accessibilityIdentifier("tv.audiostation.search")
                        if !store.keyword.isEmpty {
                            Button("清除") {
                                store.keyword = ""
                                Task { await store.loadActiveTab() }
                            }
                            .buttonStyle(TVTileStyle())
                            .focused($focusedHomeID, equals: "tv.audiostation.search.clear")
                        }
                    }
                    .focusSection()

                    compactCategoryStrip

                    if store.isLoading {
                        ProgressView("正在读取 Audio Station 音乐库…")
                    }

                    if let errorMessage = store.errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(TVType.body)
                            .foregroundStyle(.orange)
                    }

                    switch store.tab {
                    case .albums:
                        albumsHomeSection(session: session, scroll: proxy)
                    case .folders:
                        foldersList
                    case .songs:
                        songsList(store.songs, header: "全部歌曲（\(store.songs.count)）")
                    case .artists:
                        artistsGrid
                    case .playlists:
                        playlistsList
                    case .favorites:
                        favoritesList
                    case .recent:
                        recentList
                    }
                    if store.tab != .albums {
                        catalogMoreButton(scroll: proxy)
                    }
                }
                .tvPageInsets()
            }
            .onChange(of: focusedHomeID) { newValue in
                if let newValue {
                    rememberedHomeID = newValue
                }
            }
            .defaultFocus($focusedHomeID, rememberedHomeID ?? "tv.audiostation.stat.albums", priority: .userInitiated)
            .onAppear {
                guard let target = rememberedHomeID else { return }
                proxy.scrollTo(target, anchor: .center)
                DispatchQueue.main.async {
                    if self.focusedHomeID != target {
                        self.focusedHomeID = target
                    }
                }
            }
        }
    }

    private var compactCategoryStrip: some View {
        let items: [(title: String, count: String, symbol: String, accent: Color, tab: TVAudioStationTab)] = [
            ("专辑", "\(store.albums.count)", "square.stack.fill", TVTheme.accent, .albums),
            ("歌曲", "\(store.songs.count)", "music.note", .pink, .songs),
            ("歌手", "\(store.artists.count)", "mic.fill", .orange, .artists),
            ("歌单", "\(store.playlists.count)", "music.note.list", .teal, .playlists),
            ("文件夹", store.folderEntries.isEmpty ? "目录" : "\(store.folderEntries.count)", "folder.fill", Color(red: 0.90, green: 0.56, blue: 0.16), .folders),
            ("我喜欢", "\(store.favoriteSongs.count)", "heart.fill", .pink, .favorites),
            ("最近", "\(store.recentSongs.count)", "clock.arrow.circlepath", .indigo, .recent),
        ]
        return HStack(spacing: 14) {
            ForEach(items, id: \.tab) { item in
                let selected = store.tab == item.tab
                let itemID = "tv.audiostation.stat.\(item.tab.rawValue)"
                Button {
                    store.tab = item.tab
                    Task { await store.loadActiveTab(reuseCatalog: true) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(selected ? .white : item.accent)
                        Text(item.title)
                            .font(TVType.caption.weight(selected ? .bold : .semibold))
                            .foregroundStyle(selected ? .white : .primary)
                        Text(item.count)
                            .font(.system(size: 18, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(selected ? .white.opacity(0.86) : .secondary)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(
                        selected ? item.accent.opacity(0.75) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                }
                .buttonStyle(TVTileStyle())
                .focused($focusedHomeID, equals: itemID)
                .id(itemID)
                .accessibilityIdentifier(itemID)
            }
        }
        .focusSection()
    }

    @ViewBuilder
    private func albumsHomeSection(session: AudioStationSession, scroll: ScrollViewProxy) -> some View {
        AudioShelfHeader("真实专辑") {
            Text("\(store.albums.count)")
                .font(TVType.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        albumsGrid(session: session)
        catalogMoreButton(scroll: scroll)

        if !store.albums.isEmpty {
            tvDiscoveryShelfSection(session: session)
        }
        if !store.playlists.isEmpty {
            tvPlaylistShelfSection
        }
    }

    @ViewBuilder
    private func catalogMoreButton(scroll: ScrollViewProxy) -> some View {
        if store.canLoadMoreActiveTab, !store.isLoading {
            let buttonID = "tv.audiostation.loadMore"
            Button {
                let tab = store.tab
                Task {
                    guard let item = await store.loadMoreActiveTab(), store.tab == tab,
                          focusedHomeID == buttonID else { return }
                    let target = tab.catalogFocusID(item)
                    DispatchQueue.main.async {
                        guard store.tab == tab else { return }
                        scroll.scrollTo(target, anchor: .center)
                        focusedHomeID = target
                    }
                }
            } label: {
                Label(store.isLoadingMore ? "正在加载…" : "加载更多", systemImage: "arrow.down")
                    .font(TVType.caption.weight(.semibold))
                    .padding(.horizontal, 22).padding(.vertical, 12)
            }
            .buttonStyle(TVTileStyle())
            .focused($focusedHomeID, equals: buttonID)
            .id(buttonID)
            .accessibilityIdentifier(buttonID)
        }
    }

    private var passthroughCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("音频直通设置").font(TVType.section)
            HStack(spacing: 20) {
                ForEach(AudioStationDeliveryMode.allCases, id: \.self) { mode in
                    Button {
                        store.passthrough.deliveryMode = mode
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: store.passthrough.deliveryMode == mode ? "checkmark.circle.fill" : "circle")
                            Text(mode.title)
                        }
                        .font(TVType.caption.weight(.semibold))
                        .foregroundStyle(store.passthrough.deliveryMode == mode ? TVTheme.accent : .primary)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(TVTileStyle())
                }
            }
            Text(store.passthrough.deliveryMode.subtitle)
                .font(TVType.caption)
                .foregroundStyle(TVTheme.note)
        }
        .padding(28)
        .tvCardSurface(radius: TVLayout.radius)
    }

    private func albumsGrid(session: AudioStationSession) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 280), spacing: 22)], spacing: 24) {
            ForEach(store.albums) { album in
                let albumID = "tv.audiostation.album.\(album.id)"
                NavigationLink {
                    TVAudioStationCollectionPage(
                        title: AudioDisplayText.simplified(album.name),
                        subtitle: album.displayArtist.map(AudioDisplayText.simplified),
                        store: store,
                        albumArtwork: .init(album: album, authorization: session, session: store.coverSession),
                        loader: { try await store.songsForAlbum(album) },
                        client: dsmClient
                    )
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        TVAudioStationCoverImage(
                            album: album, authorization: session, urlSession: store.coverSession
                        )
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        Text(AudioDisplayText.simplified(album.name))
                            .font(TVType.body.weight(.semibold))
                            .lineLimit(1)
                        Text(album.displayArtist.map(AudioDisplayText.simplified) ?? "未知艺术家")
                            .font(TVType.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(14)
                }
                .buttonStyle(TVTileStyle())
                .focused($focusedHomeID, equals: albumID)
                .id(albumID)
                .accessibilityIdentifier(albumID)
            }
        }
        .focusSection()
    }

    private var foldersList: some View {
        LazyVStack(alignment: .leading, spacing: 18) {
            if !store.folderBreadcrumbs.isEmpty {
                HStack(spacing: 14) {
                    Button("全部目录") {
                        Task { await store.navigateFolder(to: nil) }
                    }
                    .buttonStyle(TVTileStyle())
                    ForEach(Array(store.folderBreadcrumbs.enumerated()), id: \.element.id) { idx, crumb in
                        Text("/").foregroundStyle(.secondary)
                        Button(crumb.displayName) {
                            Task { await store.navigateFolder(to: idx) }
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
            }
            let folderSongs = store.folderEntries.compactMap(\.song)
            ForEach(store.folderEntries) { entry in
                if entry.isFolder {
                    Button {
                        Task { await store.openFolder(entry) }
                    } label: {
                        HStack(spacing: 18) {
                            Image(systemName: "folder.fill").foregroundStyle(TVTheme.accent)
                            Text(entry.displayName).font(TVType.body.weight(.medium))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .padding(22)
                    }
                    .buttonStyle(TVTileStyle())
                } else if let song = entry.song {
                    songButton(song, in: folderSongs, keepCollectionScoped: true)
                }
            }
        }
    }

    private func songsList(_ list: [AudioStationSong], header: String) -> some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(header).font(TVType.section)
                Spacer()
                if let first = list.first {
                    Button {
                        if let target = store.buildPlayback(from: list, selected: first, fromBeginning: true) {
                            playbackSelection = .playback(target)
                        }
                    } label: {
                        Label("全部播放", systemImage: "play.fill")
                            .font(TVType.caption.weight(.semibold))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(TVTileStyle())
                }
            }
            ForEach(list) { song in
                songButton(song, in: list)
            }
        }
    }

    private var artistsGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24), count: 3), spacing: 22) {
            ForEach(store.artists) { artist in
                let artistID = TVAudioStationTab.artists.catalogFocusID(artist.id)
                NavigationLink {
                    TVAudioStationCollectionPage(
                        title: AudioDisplayText.simplified(artist.name),
                        subtitle: "全部歌曲",
                        store: store,
                        fallbackSymbol: "person.wave.2.fill",
                        loader: { try await store.songsForArtist(artist) },
                        client: dsmClient
                    )
                } label: {
                    HStack(spacing: 16) {
                        Image(systemName: "person.wave.2.fill").foregroundStyle(TVTheme.accent)
                        Text(AudioDisplayText.simplified(artist.name))
                            .font(TVType.body.weight(.medium))
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(24)
                }
                .buttonStyle(TVTileStyle())
                .focused($focusedHomeID, equals: artistID)
                .id(artistID)
                .accessibilityIdentifier(artistID)
            }
        }
    }

    private func tvDiscoveryShelfSection(session: AudioStationSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            AudioShelfHeader("发现")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(Array(store.albums.prefix(12))) { album in
                        let discoveryID = "tv.audiostation.discovery.\(album.id)"
                        NavigationLink {
                            TVAudioStationCollectionPage(
                                title: AudioDisplayText.simplified(album.name),
                                subtitle: album.displayArtist.map(AudioDisplayText.simplified),
                                store: store,
                                albumArtwork: .init(album: album, authorization: session, session: store.coverSession),
                                loader: { try await store.songsForAlbum(album) },
                                client: dsmClient
                            )
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                TVAudioStationCoverImage(
                                    album: album, authorization: session, urlSession: store.coverSession
                                )
                                .frame(width: 210, height: 210)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                Text(AudioDisplayText.simplified(album.name))
                                    .font(TVType.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .frame(width: 210, alignment: .leading)
                                if let artist = album.displayArtist {
                                    Text(AudioDisplayText.simplified(artist))
                                        .font(.system(size: 17))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .frame(width: 210, alignment: .leading)
                                }
                            }
                            .padding(14)
                        }
                        .buttonStyle(TVTileStyle())
                        .focused($focusedHomeID, equals: discoveryID)
                        .id(discoveryID)
                        .accessibilityIdentifier(discoveryID)
                    }
                }
                .padding(.vertical, 6)
            }
            .focusSection()
        }
    }

    private var tvPlaylistShelfSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            AudioShelfHeader("我的歌单") {
                Button {
                    store.tab = .playlists
                    Task { await store.loadActiveTab(reuseCatalog: true) }
                } label: {
                    Text("全部 \(store.playlists.count)")
                        .font(TVType.caption.weight(.semibold))
                        .foregroundStyle(TVTheme.accent)
                }
                .buttonStyle(.plain)
                .focused($focusedHomeID, equals: "tv.audiostation.playlists.all")
                .id("tv.audiostation.playlists.all")
                .accessibilityIdentifier("tv.audiostation.playlists.all")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(Array(store.playlists.prefix(12))) { playlist in
                        let playlistID = "tv.audiostation.playlist.\(playlist.id)"
                        NavigationLink {
                            TVAudioStationCollectionPage(
                                title: AudioDisplayText.simplified(playlist.displayName),
                                subtitle: nil,
                                store: store,
                                keepCollectionScoped: true,
                                loader: { try await store.songsForPlaylist(playlist) },
                                client: dsmClient
                            )
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(TVTheme.accent.opacity(0.14))
                                    Image(systemName: "music.note.list")
                                        .font(.system(size: 40, weight: .semibold))
                                        .foregroundStyle(TVTheme.accent)
                                }
                                .frame(width: 220, height: 150)

                                Text(AudioDisplayText.simplified(playlist.displayName))
                                    .font(TVType.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .frame(width: 220, alignment: .leading)
                            }
                            .padding(14)
                        }
                        .buttonStyle(TVTileStyle())
                        .focused($focusedHomeID, equals: playlistID)
                        .id(playlistID)
                        .accessibilityIdentifier(playlistID)
                    }
                }
                .padding(.vertical, 6)
            }
            // The viewport spans the gap below "全部" even when the cards don't.
            .focusSection()
        }
    }

    @ViewBuilder
    private var favoritesList: some View {
        let favs = store.favoriteSongs
        VStack(alignment: .leading, spacing: 18) {
            Text(AudioStationSongFavoriteCapability.localDisclosure)
                .font(TVType.caption)
                .foregroundStyle(TVTheme.note)
            if favs.isEmpty {
                Text("还没有本机喜欢的歌曲")
                    .font(TVType.body)
                    .foregroundStyle(TVTheme.note)
            } else {
                songsList(favs, header: "我喜欢（\(favs.count) 首 · 本机收藏）")
            }
        }
    }

    @ViewBuilder
    private var recentList: some View {
        let recents = store.recentSongs
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("轻量记录近期播放的曲目；普通歌曲每次从 00:00 起播，不强制保存断点。")
                    .font(TVType.caption)
                    .foregroundStyle(TVTheme.note)
                Spacer()
                if !recents.isEmpty {
                    Button("清空记录") {
                        store.clearRecentSongs()
                    }
                    .buttonStyle(TVTileStyle())
                }
            }
            if recents.isEmpty {
                Text("暂无最近播放记录")
                    .font(TVType.body)
                    .foregroundStyle(TVTheme.note)
            } else {
                songsList(recents, header: "最近播放（\(recents.count) 首）")
            }
        }
    }

    private var playlistsList: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(store.playlists) { playlist in
                let playlistID = TVAudioStationTab.playlists.catalogFocusID(playlist.id)
                NavigationLink {
                    TVAudioStationCollectionPage(
                        title: playlist.displayName,
                        subtitle: nil,
                        store: store,
                        keepCollectionScoped: true,
                        loader: { try await store.songsForPlaylist(playlist) },
                        client: dsmClient
                    )
                } label: {
                    HStack(spacing: 16) {
                        Image(systemName: "music.note.list").foregroundStyle(TVTheme.accent)
                        Text(playlist.displayName).font(TVType.body.weight(.medium))
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(24)
                }
                .buttonStyle(TVTileStyle())
                .focused($focusedHomeID, equals: playlistID)
                .id(playlistID)
                .accessibilityIdentifier(playlistID)
            }
        }
    }

    private func songButton(
        _ song: AudioStationSong,
        in list: [AudioStationSong],
        keepCollectionScoped: Bool = false
    ) -> some View {
        let songID = TVAudioStationTab.songs.catalogFocusID(song.id)
        return Button {
            playbackSelection.select(song, in: list, store: store, keepCollectionScoped: keepCollectionScoped)
        } label: {
            HStack(spacing: 18) {
                Image(systemName: "music.note")
                    .font(.system(size: 24))
                    .foregroundStyle(TVTheme.accent)
                    .frame(width: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(AudioDisplayText.display(song.title))
                        .font(TVType.body.weight(.medium))
                        .lineLimit(1)
                    if !song.displaySubtitle.isEmpty {
                        Text(AudioDisplayText.display(song.displaySubtitle))
                            .font(TVType.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if store.isFavorite(song) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(TVTheme.accent)
                        .accessibilityLabel("已加入本机收藏")
                }
                Text(song.qualityBadge)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(store.passthrough.deliveryMode == .directPassthrough ? .green : TVTheme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.08), in: Capsule())
                if let duration = song.durationSeconds {
                    Text(audioStationClock(duration))
                        .font(TVType.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .buttonStyle(TVTileStyle())
        .focused($focusedHomeID, equals: songID)
        .id(songID)
        .accessibilityIdentifier(songID)
        .contextMenu {
            let liked = store.isFavorite(song)
            Button {
                _ = store.toggleFavorite(song)
            } label: {
                Label(liked ? "取消喜欢（本机收藏）" : "喜欢（仅本机收藏）", systemImage: liked ? "heart.fill" : "heart")
            }
            Button {
                trackActionTarget = TVAudioPlaylistPickerTarget(
                    song: song,
                    bridge: store.makeTrackActionBridge(for: song)
                )
            } label: {
                Label("加入歌单…", systemImage: "text.badge.plus")
            }
        }
    }
}

private struct TVAudioPlaylistPickerTarget: Identifiable {
    let id = UUID()
    let song: AudioStationSong
    let bridge: AudioStationTrackActionBridge
}

private struct TVAudioStationCollectionPage: View {
    struct AlbumArtwork {
        let album: AudioStationAlbum
        let authorization: AudioStationSession
        let session: URLSession
    }

    let title: String
    let subtitle: String?
    @ObservedObject var store: TVAudioStationStore
    var albumArtwork: AlbumArtwork?
    var fallbackSymbol: String = "music.note.list"
    var keepCollectionScoped: Bool = false
    let loader: () async throws -> [AudioStationSong]
    let client: TVDSMClient?

    private enum Focus: Hashable { case playAll, track(Int) }
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    @FocusState private var focused: Focus?
    @State private var selectedFocus: Focus?
    @State private var focusRestoreTask: Task<Void, Never>?
    @State private var activeSourceSongID: String?
    @State private var playbackSelection = TVAudioStationPlaybackSelection.idle
    @State private var trackActionTarget: TVAudioPlaylistPickerTarget?
    @State private var songs: [AudioStationSong] = []
    @State private var loading = true
    @State private var errorMessage: String?

    var body: some View {
        TVAlbumDetailSplitContainer(
            title: title,
            titleIdentifier: "tv.audiostation.collection.title",
            metadataItems: collectionMetadataItems,
            tracksHeader: songs.isEmpty ? "曲目列表（按原序）" : "曲目列表（\(songs.count) 首 · 按原序）",
            isLoading: loading,
            errorMessage: errorMessage,
            emptyText: "没有曲目",
            isEmpty: songs.isEmpty,
            cover: {
                if let albumArtwork {
                    TVAudioStationCoverImage(
                        album: albumArtwork.album,
                        authorization: albumArtwork.authorization,
                        urlSession: albumArtwork.session,
                        surface: .albumDetail
                    )
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [TVTheme.accent.opacity(0.24), .white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: fallbackSymbol)
                            .font(.system(size: 112, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.76))
                    }
                }
            },
            playAll: {
                if let first = songs.first {
                    Button { select(first, focus: .playAll) } label: {
                        Label("全部播放", systemImage: "play.fill")
                    }
                    .buttonStyle(TVSpotlightPrimaryButtonStyle())
                    .focused($focused, equals: .playAll)
                    .onMoveCommand { direction in
                        if direction == .right, !songs.isEmpty {
                            focused = .track(0)
                        }
                    }
                    .accessibilityIdentifier("tv.audiostation.collection.playAll")
                }
            },
            trackRows: { trackButtons }
        )
        .background {
            TVAudioHostObserver(
                onActiveSongChange: { activeSourceSongID = $0 },
                onDismiss: restoreSelectedFocus
            )
        }
        .background {
            LinearGradient(colors: [Color(red: 0.20, green: 0.14, blue: 0.12), Color(white: 0.065), Color(white: 0.055)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .modifier(TVAudioStationPlaybackPresentation(store: store, client: client, selection: $playbackSelection) {
            restoreSelectedFocus()
        })
        .defaultFocus($focused, selectedFocus ?? .playAll)
        .fullScreenCover(item: $trackActionTarget) { target in
            TVAudioTrackActionOverlay(bridge: target.bridge)
        }
        .task {
            loading = true
            errorMessage = nil
            defer { loading = false }
            do {
                songs = try await loader()
                if focused == nil, selectedFocus == nil, !songs.isEmpty {
                    await Task.yield()
                    focused = .playAll
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private var collectionMetadataItems: [String] {
        let artists = Set(songs.compactMap(\.artist))
        let credit = subtitle ?? (albumArtwork != nil && artists.count == 1 ? artists.first : nil)
        return [
            credit.map(AudioDisplayText.simplified),
            albumArtwork?.album.year.map(String.init),
            songs.isEmpty ? nil : "\(songs.count) 首曲目",
            store.passthrough.deliveryMode.badgeText
        ].compactMap { $0 }
    }

    private var trackButtons: some View {
        ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
            let hasFocus = focused == .track(index)
            let isPlayingThisTrack = activeSourceSongID == song.id
            Button { select(song, focus: .track(index)) } label: {
                TVAlbumTrackRowContent(
                    trackNumber: albumArtwork == nil ? index + 1 : (song.trackNumber ?? index + 1),
                    title: AudioDisplayText.simplified(song.title),
                    subtitle: trackDetails(song),
                    durationText: durationLabel(song.durationSeconds),
                    isCurrentlyPlaying: isPlayingThisTrack,
                    isFavorite: store.isFavorite(song)
                )
            }
            .buttonStyle(TVAlbumTrackRowStyle(focused: hasFocus, isCurrentlyPlaying: isPlayingThisTrack))
            .focused($focused, equals: .track(index))
            .onMoveCommand { direction in
                if direction == .left {
                    focused = .playAll
                }
            }
            .accessibilityIdentifier("tv.audiostation.collection.track.\(index)")
            .contextMenu {
                let liked = store.isFavorite(song)
                Button {
                    _ = store.toggleFavorite(song)
                } label: {
                    Label(liked ? "取消喜欢（本机收藏）" : "喜欢（仅本机收藏）", systemImage: liked ? "heart.fill" : "heart")
                }
                Button {
                    trackActionTarget = TVAudioPlaylistPickerTarget(
                        song: song,
                        bridge: store.makeTrackActionBridge(for: song)
                    )
                } label: {
                    Label("加入歌单…", systemImage: "text.badge.plus")
                }
            }
        }
    }

    private func trackDetails(_ song: AudioStationSong) -> String {
        let album = albumArtwork == nil ? song.album : nil
        return [song.artist, album, song.codec.isEmpty ? nil : song.qualityBadge]
            .compactMap { $0.map(AudioDisplayText.simplified) }
            .joined(separator: " · ")
    }

    private func durationLabel(_ duration: Double?) -> String {
        guard let duration, duration.isFinite, duration >= 0, let seconds = Int(exactly: duration.rounded(.down)) else {
            return "—"
        }
        let hours = seconds / 3600
        let minutes = seconds / 60 % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, seconds % 60)
            : String(format: "%d:%02d", minutes, seconds % 60)
    }

    private func select(_ song: AudioStationSong, focus: Focus) {
        selectedFocus = focus
        playbackSelection.select(song, in: songs, store: store, keepCollectionScoped: keepCollectionScoped)
    }

    private func restoreSelectedFocus() {
        guard let selectedFocus else { return }
        focusRestoreTask?.cancel()
        focusRestoreTask = Task { @MainActor in
            for delayNs in [50_000_000 as UInt64, 120_000_000 as UInt64] {
                try? await Task.sleep(nanoseconds: delayNs)
                guard !Task.isCancelled, !(audioHost?.isPresented ?? false) else { return }
                if focused != selectedFocus {
                    focused = selectedFocus
                }
            }
        }
    }
}

private struct TVAudioStationCoverImage: View {
    let album: AudioStationAlbum
    let authorization: AudioStationSession
    let urlSession: URLSession
    var surface: AudioStationArtwork.AlbumSurface = .library
    @State private var artwork = AudioStationArtworkSlot()

    var body: some View {
        let url = AudioStationClient(session: urlSession).albumCoverURL(authorization, album: album)
        let request = AudioStationArtworkRequest(kind: .album, identity: album.id, url: url)
        ZStack {
            Rectangle().fill(.white.opacity(0.08))
            if let image = artwork.image(for: request) {
                Image(uiImage: UIImage(cgImage: image))
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 54))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
        .task(id: request) {
            let result = await AudioStationArtwork.loadAlbum(request, album: album,
                authorization: authorization, using: urlSession, maxPixelSize: 800, surface: surface)
            guard !Task.isCancelled else { return }
            artwork.set(result?.decoded, for: request)
            AudioStationArtwork.recordAlbumArtworkDisplay(request, surface: surface, image: result?.decoded)
        }
    }
}

#if DEBUG
struct TVOfflineAudioStationScene: View {
    @StateObject private var state = TVAppState(offlineFixture: ())
    @State private var bridge: WebDAVPlaybackSession?
    @State private var fixtureURL: URL?
    @State private var showingStage = false

    struct AudioFixture: NetworkMediaByteReader {
        let bytes: Data
        let fileName = "fixture.wav"
        var byteCount: Int64 { Int64(bytes.count) }

        func stream(offset: Int64, count: Int64, deliver: (Data) async throws -> Void) async throws {
            let end = offset + count
            for start in stride(from: offset, to: end, by: 32 * 1024) {
                try Task.checkCancellation()
                try await deliver(bytes.subdata(in: Int(start)..<Int(min(end, start + 32 * 1024))))
            }
        }
    }

    static func makeAudioFixture(duration: UInt32 = 60) throws -> AudioFixture {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: path) }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: duration * 16_000),
              let samples = buffer.floatChannelData?[0] else { throw CocoaError(.fileWriteUnknown) }
        buffer.frameLength = buffer.frameCapacity
        samples.update(repeating: 0, count: Int(buffer.frameLength))
        do {
            let file = try AVAudioFile(forWriting: path, settings: format.settings)
            try file.write(from: buffer)
        }
        return AudioFixture(bytes: try Data(contentsOf: path))
    }

    private actor OfflinePlaylistState {
        var createdPlaylists: [[String: Any]] = []
        var songsByPlaylist: [String: [[String: Any]]] = [
            "local": [["id": "local-song", "title": "合成歌单曲目", "path": "Fixture.flac"]],
        ]

        func createPlaylist(named name: String) -> [String: Any] {
            let id = "local-created-\(createdPlaylists.count + 1)"
            let row: [String: Any] = ["id": id, "name": name, "library": "personal", "is_readonly": false]
            createdPlaylists.append(row)
            songsByPlaylist[id] = []
            return row
        }

        func allPlaylists() -> [[String: Any]] {
            [
                ["id": "shared", "name": "__SYNO_AUDIO_SHARED_SONGS__", "library": "shared"],
                ["id": "readonly-list", "name": "只读歌单", "is_readonly": true],
                ["id": "local", "name": "合成歌单", "library": "personal"],
            ] + createdPlaylists
        }

        func append(_ songID: String, to playlistID: String) {
            var list = songsByPlaylist[playlistID] ?? []
            if !list.contains(where: { ($0["id"] as? String) == songID }) {
                list.append(["id": songID, "title": "合成加入曲目", "path": "/Fixture/\(songID).wav"])
                songsByPlaylist[playlistID] = list
            }
        }

        func songsJSON(for playlistID: String) throws -> Data {
            let songs = songsByPlaylist[playlistID] ?? []
            return try JSONSerialization.data(withJSONObject: [
                "success": true,
                "data": ["playlists": [["id": playlistID, "additional": ["songs": songs]]]],
            ])
        }
    }

    private static let offlinePlaylistState = OfflinePlaylistState()

    private static let client = AudioStationClient { request in
        guard let url = request.url, url.host == "127.0.0.1" else { throw URLError(.unsupportedURL) }
        var params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if let httpBody = request.httpBody, let form = String(data: httpBody, encoding: .utf8) {
            let bodyItems = URLComponents(string: "http://127.0.0.1/?" + form)?.queryItems ?? []
            params.append(contentsOf: bodyItems)
        }
        func param(_ name: String) -> String? { params.first(where: { $0.name == name })?.value }
        let body: String
        switch param("api") {
        case "SYNO.AudioStation.Album":
            if ProcessInfo.processInfo.arguments.contains("--offline-audio-catalog-pages") {
                if param("offset") == "0" {
                    body = #"{"success":true,"data":{"total":3,"albums":[{"name":"合成专辑","album_artist":"合成歌手"},{"name":"合成专辑无图","album_artist":"合成歌手"}]}}"#
                } else if param("offset") == "2" {
                    body = #"{"success":true,"data":{"total":3,"albums":[{"name":"分页测试专辑","album_artist":"合成歌手"}]}}"#
                } else { throw URLError(.badServerResponse) }
            } else {
                body = #"{"success":true,"data":{"total":2,"albums":[{"name":"合成专辑","album_artist":"合成歌手"},{"name":"合成专辑无图","album_artist":"合成歌手"}]}}"#
            }
        case "SYNO.AudioStation.Song" where param("album") == "合成专辑" || param("album") == "分页测试专辑":
            let titles = ["合成第一首", "合成第二首", "合成第三首", "合成第四首", "合成第五首",
                          "合成第六首", "合成第七首", "合成第八首", "合成第九首", "合成第十首"]
            let songs: [[String: Any]] = titles.enumerated().map { index, title in
                ["id": "album-\(index)", "title": title, "path": index == 1 && ProcessInfo.processInfo.arguments.contains("--offline-spoken-track")
                    ? "/Podcasts/\(index).wav" : "/Fixture/\(index).wav",
                 "additional": ["song_tag": ["track": index + 1, "artist": "合成歌手"],
                                "song_audio": ["codec": "wav", "duration": 60, "frequency": 16000]]]
            }
            guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
                throw URLError(.badServerResponse)
            }
            return (try JSONSerialization.data(withJSONObject: ["success": true, "data": ["songs": songs]]), response)
        case "SYNO.AudioStation.Playlist":
            guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
                throw URLError(.badServerResponse)
            }
            if param("method") == "getinfo" {
                let id = param("id") ?? ""
                guard id == "local" || id.hasPrefix("local-created-") else { throw URLError(.badServerResponse) }
                return (try await offlinePlaylistState.songsJSON(for: id), response)
            } else if param("method") == "create" {
                let name = param("name")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "TV 新建歌单"
                let created = await offlinePlaylistState.createPlaylist(named: name.isEmpty ? "TV 新建歌单" : name)
                let data = try JSONSerialization.data(withJSONObject: [
                    "success": true,
                    "data": ["id": created["id"] as? String ?? "local-created-1", "playlist": created],
                ])
                return (data, response)
            } else if param("method") == "updatesongs" {
                if let id = param("id"), let songID = param("songs") {
                    await offlinePlaylistState.append(songID, to: id)
                }
                body = #"{"success":true,"data":{}}"#
            } else {
                let rows = await offlinePlaylistState.allPlaylists()
                let data = try JSONSerialization.data(withJSONObject: [
                    "success": true,
                    "data": ["playlists": rows, "total": rows.count],
                ])
                return (data, response)
            }
        default:
            body = #"{"success":true,"data":{}}"#
        }
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badServerResponse)
        }
        return (Data(body.utf8), response)
    }

    private var stageFixture: String? {
        ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("--offline-audio-stage-") })
    }

    private func stageRequests(url: URL, fixture: String) -> [TVAudioTrackRequest] {
        if fixture.hasSuffix("nocturne") {
            let titles = ["以父之名", "夜曲", "七里香"]
            return titles.enumerated().map { index, title in
                TVAudioTrackRequest(
                    title: title + ".flac",
                    url: url,
                    fileExtension: "flac",
                    path: "/Offline/Nocturne/\(index).flac",
                    resumeKey: nil,
                    subtitleLyricsURL: URL(string: "http://audio-stage-fixture.test/lyrics"),
                    artworkURL: URL(string: "http://audio-stage-fixture.test/high-square"),
                    sourceArtist: "周杰伦",
                    sourceAlbum: "十一月的肖邦",
                    durationSeconds: 60,
                    allowsSelfSignedCertificates: false
                )
            }
        }
        let art: [String?] = [nil, "low-square", "high-square", "high-wide"]
        let titles = ["合成无图", "合成低清方图", "合成高清方图", "合成高清横图"]
        return art.enumerated().map { index, resource in
            let title = fixture.hasSuffix("lyrics") && index == 0
                ? "合成长标题——验证电视底部播放控制与短时长显示的字距和空间" : titles[index]
            return TVAudioTrackRequest(title: title + ".wav", url: url, fileExtension: "wav",
                path: "/Offline/\(index).wav", resumeKey: nil,
                subtitleLyricsURL: URL(string: "http://audio-stage-fixture.test/lyrics"),
                artworkURL: resource.flatMap { URL(string: "http://audio-stage-fixture.test/\($0)") },
                sourceArtist: "合成歌手", durationSeconds: fixture.hasSuffix("lyrics") ? 45 : 60,
                allowsSelfSignedCertificates: false)
        }
    }

    var body: some View {
        Group {
            if let fixtureURL, let stageFixture {
                Button("打开合成播放器") { showingStage = true }
                    .accessibilityIdentifier("tv.fixture.audio-stage.open")
                    .fullScreenCover(isPresented: $showingStage) {
                        TVAudioPlayerView(requests: stageRequests(url: fixtureURL, fixture: stageFixture),
                            startingIndex: 0, client: nil, metadataSession: TVOfflineAudioStageProtocol.session)
                    }
            } else if let fixtureURL {
                NavigationStack {
                    TVAudioStationEntry(offlineClient: Self.client, playbackURL: fixtureURL,
                        savedResume: ProcessInfo.processInfo.arguments.contains("--offline-audio-resume"))
                }
            } else {
                ProgressView()
            }
        }
        .environmentObject(state)
        .preferredColorScheme(.dark)
        .task {
            guard bridge == nil,
                  let fixture = try? Self.makeAudioFixture(duration: stageFixture?.hasSuffix("lyrics") == true ? 45 : 60)
            else { return }
            let bridge = WebDAVPlaybackSession(reader: fixture)
            self.bridge = bridge
            fixtureURL = try? await bridge.start()
        }
        .onDisappear { bridge?.stop() }
    }
}

final class TVOfflineAudioStageProtocol: URLProtocol, @unchecked Sendable {
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [TVOfflineAudioStageProtocol.self]
        return URLSession(configuration: configuration)
    }()

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "audio-stage-fixture.test" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let resource = url.lastPathComponent
        let body: Data
        let type: String
        if resource == "lyrics" {
            body = Data("""
            [00:00.00]第一行
            [00:06.00]第二行
            [00:12.00]第三行
            [00:20.00]第四行
            [00:29.00]第五行
            [00:36.00]第六行
            """.utf8)
            type = "text/plain"
        } else {
            let size: CGSize
            switch resource {
            case "low-square": size = CGSize(width: 240, height: 240)
            case "high-square": size = CGSize(width: 1536, height: 1536)
            case "high-wide": size = CGSize(width: 2560, height: 1440)
            default:
                client?.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
                return
            }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            body = UIGraphicsImageRenderer(size: size, format: format).pngData { context in
                UIColor(red: 0.88, green: 0.08, blue: 0.09, alpha: 1).setFill()
                context.fill(CGRect(origin: .zero, size: size))
                UIColor(red: 0.03, green: 0.87, blue: 0.14, alpha: 1).setFill()
                context.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.15))
                UIColor(red: 0.08, green: 0.18, blue: 0.92, alpha: 1).setFill()
                context.fill(CGRect(x: 0, y: size.height * 0.85, width: size.width, height: size.height * 0.15))
            }
            type = "image/png"
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": type])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

#endif
