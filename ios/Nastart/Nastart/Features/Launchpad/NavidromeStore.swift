import CryptoKit
import Foundation
import NetworkMedia
import SwiftUI

@MainActor
final class NavidromeStore: ObservableObject {
    @Published private(set) var session: SubsonicSession?
    @Published private(set) var isSigningIn = false
    @Published var errorMessage: String?
    @Published var albumSort: SubsonicAlbumListType = .newest
    @Published private(set) var albums: [SubsonicAlbum] = []
    @Published private(set) var hasMoreAlbums = false
    @Published private(set) var isLoadingMoreAlbums = false
    @Published private(set) var librarySongs: [SubsonicSong] = []
    @Published private(set) var hasMoreSongs = false
    @Published private(set) var isLoadingMoreSongs = false
    @Published private(set) var artists: [SubsonicArtist] = []
    @Published private(set) var playlists: [SubsonicPlaylist] = []
    @Published private(set) var starredSongs: [SubsonicSong] = []
    @Published private(set) var recentRecords: [AudioRecentSongRecord] = []
    @Published private(set) var cachedPlaylistSongs: [String: [SubsonicSong]] = [:]
    @Published var searchQuery = ""
    @Published private(set) var searchResult: SubsonicSearchResult?
    @Published private(set) var isLoadingLibrary = false
    @Published private(set) var isSearching = false
    @Published var transcodeMode: SubsonicTranscodeMode {
        didSet {
            defaults.set(transcodeMode.rawValue, forKey: Self.transcodeModeDefaultsKey)
        }
    }
    @Published private(set) var restorableSnapshot: SubsonicMusicQueueSnapshot?

    let title: String
    let endpoint: URL
    let allowsSelfSignedCertificates: Bool

    private let dsmSession: DSMSession?
    private let keychain: KeychainStore
    private let resumeStore: LocalPlaybackResumeStore
    private let recentStore: AudioRecentPlaybackStore
    private let defaults: UserDefaults
    private var knownSongs: [String: SubsonicSong] = [:]
    private let coverArtCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 80
        cache.totalCostLimit = 24 * 1_024 * 1_024
        return cache
    }()
    private var overviewGeneration = UUID()
    private var albumGeneration = UUID()
    private var searchGeneration = UUID()
    private var authGeneration = UUID()
    private let clientFactory: (URL, Data?) throws -> SubsonicClient
    @Published private(set) var starredSongIDs: Set<String> = []

    private static let transcodeModeDefaultsKey = "navidrome.playback.transcodeMode"

    init(
        title: String,
        endpoint: URL,
        allowsSelfSignedCertificates: Bool = false,
        dsmSession: DSMSession? = nil,
        keychain: KeychainStore = .shared,
        resumeStore: LocalPlaybackResumeStore = .shared,
        defaults: UserDefaults = .standard,
        clientFactory: @escaping (URL, Data?) throws -> SubsonicClient = {
            try SubsonicClient(endpoint: $0, certificate: $1)
        }
    ) {
        self.title = title
        self.endpoint = endpoint
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.dsmSession = dsmSession
        self.keychain = keychain
        self.resumeStore = resumeStore
        self.recentStore = AudioRecentPlaybackStore(defaults: defaults)
        self.defaults = defaults
        self.clientFactory = clientFactory
        let savedMode = defaults.string(forKey: Self.transcodeModeDefaultsKey)
            .flatMap(SubsonicTranscodeMode.init(rawValue:)) ?? .raw
        self.transcodeMode = savedMode
    }

    var shouldTrustSelfSigned: Bool {
        allowsSelfSignedCertificates || ServiceCertificatePolicy.allowsBypass(for: endpoint, session: dsmSession)
    }

    var pinnedCertificateData: Data? {
        guard shouldTrustSelfSigned else { return nil }
        return CertificatePinStore.shared.trustedCertificateData(host: endpoint.host, port: endpoint.port)
    }

    private func makeClient() throws -> SubsonicClient {
        try clientFactory(endpoint, pinnedCertificateData)
    }

    func restore() async {
        guard session == nil else { return }
        if let saved = try? keychain.loadSubsonicSession(endpoint: endpoint) {
            authGeneration = UUID()
            session = saved
            syncRecents()
            restorableSnapshot = SubsonicMusicQueueStore.load(endpoint: endpoint, username: saved.username, from: defaults)
            registerKnownSongs(restorableSnapshot?.songs ?? [])
            await loadOverview()
        }
    }

    func signIn(username: String, password: String) async {
        guard !isSigningIn else { return }
        isSigningIn = true
        errorMessage = nil
        defer { isSigningIn = false }

        do {
            let client = try makeClient()
            let authenticated = try await client.ping(username: username, password: password)
            try Task.checkCancellation()
            try keychain.saveSubsonicSession(authenticated)
            authGeneration = UUID()
            starredSongIDs = []
            starredSongs = []
            session = authenticated
            syncRecents()
            restorableSnapshot = SubsonicMusicQueueStore.load(
                endpoint: endpoint,
                username: authenticated.username,
                from: defaults
            )
            registerKnownSongs(restorableSnapshot?.songs ?? [])
            await loadOverview()
        } catch {
            if Self.shouldReport(error) { errorMessage = error.localizedDescription }
        }
    }

    #if DEBUG
    func installAuthenticatedSessionForTesting(_ session: SubsonicSession) {
        authGeneration = UUID()
        starredSongIDs = []
        starredSongs = []
        self.session = session
        syncRecents()
    }
    #endif

    func signOut() {
        try? keychain.clearSubsonicSession(endpoint: endpoint)
        authGeneration = UUID()
        session = nil
        albums = []
        hasMoreAlbums = false
        librarySongs = []
        hasMoreSongs = false
        artists = []
        playlists = []
        starredSongIDs = []
        starredSongs = []
        recentRecords = []
        cachedPlaylistSongs = [:]
        searchResult = nil
        restorableSnapshot = nil
        knownSongs.removeAll()
        coverArtCache.removeAllObjects()
        overviewGeneration = UUID()
        albumGeneration = UUID()
        searchGeneration = UUID()
        isLoadingLibrary = false
        isLoadingMoreAlbums = false
        isSearching = false
        errorMessage = nil
    }

    private static func shouldReport(_ error: Error) -> Bool {
        !Task.isCancelled && !(error is CancellationError) && (error as? URLError)?.code != .cancelled
    }

    private func beginAlbumLoad() -> UUID {
        let request = UUID()
        albumGeneration = request
        isLoadingMoreAlbums = false
        isLoadingLibrary = true
        errorMessage = nil
        return request
    }

    func loadOverview() async {
        guard let session else { return }
        let request = beginAlbumLoad()
        overviewGeneration = request
        defer { if albumGeneration == request { isLoadingLibrary = false } }
        do {
            let pageSize = 100
            let client = try makeClient()
            async let albumsTask = client.albums(session, type: albumSort, size: pageSize, offset: 0)
            async let artistsTask = client.artists(session)
            async let playlistsTask = client.playlists(session)
            async let songsTask: [SubsonicSong]? = try? client.librarySongs(session, offset: 0, count: pageSize)
            async let starredTask: [SubsonicSong]? = try? client.starredSongs(session)
            let (fetchedAlbums, fetchedArtists, fetchedPlaylists, fetchedSongs, fetchedStarred) = try await (
                albumsTask, artistsTask, playlistsTask, songsTask, starredTask
            )
            guard overviewGeneration == request, !Task.isCancelled else { return }
            if albumGeneration == request {
                albums = fetchedAlbums
                hasMoreAlbums = fetchedAlbums.count >= pageSize
            }
            if let fetchedSongs {
                registerKnownSongs(fetchedSongs)
                librarySongs = fetchedSongs
                hasMoreSongs = fetchedSongs.count >= pageSize
            }
            if let fetchedStarred {
                registerKnownSongs(fetchedStarred)
                starredSongs = fetchedStarred
                for song in fetchedStarred {
                    starredSongIDs.insert(song.id)
                }
            }
            artists = fetchedArtists
            playlists = fetchedPlaylists
            Task { [weak self] in
                await self?.prefetchPlaylistCollagesIfNeeded(limit: 8)
            }
        } catch {
            if albumGeneration == request, Self.shouldReport(error) { errorMessage = error.localizedDescription }
        }
    }

    func loadAlbums(type: SubsonicAlbumListType) async {
        albumSort = type
        guard let session else { return }
        let request = beginAlbumLoad()
        defer { if albumGeneration == request { isLoadingLibrary = false } }
        do {
            let pageSize = 100
            let client = try makeClient()
            let fetched = try await client.albums(session, type: type, size: pageSize, offset: 0)
            guard albumGeneration == request, !Task.isCancelled else { return }
            albums = fetched
            hasMoreAlbums = fetched.count >= pageSize
        } catch {
            if albumGeneration == request, Self.shouldReport(error) { errorMessage = error.localizedDescription }
        }
    }

    func loadMoreAlbums() async {
        guard let session, hasMoreAlbums, !isLoadingMoreAlbums, !isLoadingLibrary else { return }
        let request = albumGeneration
        isLoadingMoreAlbums = true
        defer { if albumGeneration == request { isLoadingMoreAlbums = false } }
        let pageSize = 100
        do {
            let client = try makeClient()
            let next = try await client.albums(session, type: albumSort, size: pageSize, offset: albums.count)
            guard albumGeneration == request, !Task.isCancelled else { return }
            var seen = Set(albums.map(\.id))
            let added = next.filter { seen.insert($0.id).inserted }
            albums.append(contentsOf: added)
            hasMoreAlbums = next.count >= pageSize && !added.isEmpty
        } catch {
            if albumGeneration == request, Self.shouldReport(error) { errorMessage = error.localizedDescription }
        }
    }

    @discardableResult
    func loadMoreSongs() async -> [SubsonicSong] {
        guard let session, hasMoreSongs, !isLoadingMoreSongs else { return [] }
        let request = overviewGeneration
        let expectedAuth = authGeneration
        isLoadingMoreSongs = true
        defer { if overviewGeneration == request { isLoadingMoreSongs = false } }
        let pageSize = 100
        do {
            let client = try makeClient()
            let next = try await client.librarySongs(session, offset: librarySongs.count, count: pageSize)
            guard overviewGeneration == request, expectedAuth == authGeneration, !Task.isCancelled else { return [] }
            let seen = Set(librarySongs.map(\.id))
            let added = next.filter { !seen.contains($0.id) }
            registerKnownSongs(added)
            librarySongs.append(contentsOf: added)
            hasMoreSongs = next.count >= pageSize && !added.isEmpty
            return added
        } catch {
            if overviewGeneration == request, Self.shouldReport(error) { errorMessage = error.localizedDescription }
            return []
        }
    }

    func loadAlbumDetail(id: String) async throws -> (album: SubsonicAlbum, songs: [SubsonicSong]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        let client = try makeClient()
        let detail = try await client.album(session, id: id)
        registerKnownSongs(detail.songs)
        return detail
    }

    func loadArtistDetail(id: String) async throws -> (artist: SubsonicArtist, albums: [SubsonicAlbum]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        let client = try makeClient()
        return try await client.artist(session, id: id)
    }

    func loadPlaylistDetail(id: String) async throws -> (playlist: SubsonicPlaylist, songs: [SubsonicSong]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        let client = try makeClient()
        let detail = try await client.playlist(session, id: id)
        registerKnownSongs(detail.songs)
        return detail
    }

    func runSearch() async {
        let request = UUID()
        searchGeneration = request
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let session else {
            searchResult = nil
            isSearching = false
            return
        }
        isSearching = true
        errorMessage = nil
        defer { if searchGeneration == request { isSearching = false } }

        do {
            let client = try makeClient()
            let result = try await client.search(session, query: trimmed)
            guard searchGeneration == request, !Task.isCancelled else { return }
            registerKnownSongs(result.songs)
            searchResult = result
        } catch {
            if searchGeneration == request, Self.shouldReport(error) { errorMessage = error.localizedDescription }
        }
    }

    func coverArtwork(for coverArtID: String?) async -> UIImage? {
        guard let cleanID = coverArtID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !cleanID.isEmpty,
              let session,
              let client = try? makeClient() else {
            return nil
        }
        let cacheKey = cleanID as NSString
        if let cached = coverArtCache.object(forKey: cacheKey) {
            return cached
        }
        guard let data = try? await client.fetchCoverArt(session, coverArtID: cleanID, size: 600),
              self.session == session, !Task.isCancelled,
              let image = UIImage(data: data), let cgImage = image.cgImage else {
            return nil
        }
        coverArtCache.setObject(image, forKey: cacheKey, cost: cgImage.bytesPerRow * cgImage.height)
        return image
    }

    func savedResumeSeconds(for song: SubsonicSong) -> Double? {
        guard let session else { return nil }
        let key = resumeKey(for: song, session: session)
        guard let entry = resumeStore.entry(for: key), entry.positionSeconds >= 3,
              song.allowsListResume else {
            return nil
        }
        if let duration = song.duration, duration > 0, entry.positionSeconds >= Double(duration) - 3 {
            return nil
        }
        return entry.positionSeconds
    }

    func playbackQueue(
        from songs: [SubsonicSong],
        selected: SubsonicSong,
        playFromBeginning: Bool,
        keepCollectionScoped: Bool = false
    ) -> (queue: MediaPlaybackQueue, initial: PreparedFolderPlayback)? {
        guard let session, let client = try? makeClient() else { return nil }
        registerKnownSongs(songs)
        let builtList = AudioLibraryQueueBuilder.build(
            selected: selected,
            contextItems: songs,
            libraryItems: librarySongs,
            scope: AudioQueueSwitchingPreferences.scope(from: defaults),
            keepCollectionScoped: keepCollectionScoped,
            key: { $0.id },
            title: { AudioDisplayText.preferred($0.title) }
        )
        let selectedIndex = builtList.startingIndex
        let requests = buildRequests(
            from: builtList.items,
            client: client,
            session: session,
            selectedID: selected.id,
            playFromBeginning: playFromBeginning
        )
        guard !requests.isEmpty, requests.indices.contains(selectedIndex) else { return nil }
        let queue = MediaPlaybackQueue(requests: requests, startingIndex: selectedIndex)
        return (queue, PreparedFolderPlayback(requests[selectedIndex]))
    }

    func playbackRequests(for songs: [SubsonicSong], playFromBeginning: Bool = true) -> [MediaPlaybackRequest] {
        guard let session, let client = try? makeClient() else { return [] }
        registerKnownSongs(songs)
        return buildRequests(from: songs, client: client, session: session, selectedID: nil, playFromBeginning: playFromBeginning)
    }

    func restoreSnapshotQueue(
        playFromBeginning: Bool = false
    ) -> (queue: MediaPlaybackQueue, initial: PreparedFolderPlayback)? {
        guard let session,
              let snapshot = SubsonicMusicQueueStore.load(endpoint: endpoint, username: session.username, from: defaults),
              let client = try? makeClient() else {
            return nil
        }
        registerKnownSongs(snapshot.songs)
        let targetID = snapshot.songs.indices.contains(snapshot.currentIndex) ? snapshot.songs[snapshot.currentIndex].id : nil
        let requests = buildRequests(from: snapshot.songs, client: client, session: session, selectedID: targetID, playFromBeginning: playFromBeginning)
        guard !requests.isEmpty else { return nil }
        let startingIndex = requests.firstIndex(where: { $0.sourceTrackID == targetID }) ?? 0
        var queue = MediaPlaybackQueue(requests: requests, startingIndex: startingIndex)
        switch snapshot.repeatModeRaw {
        case "all": queue.repeatMode = .all
        case "one": queue.repeatMode = .one
        default: queue.repeatMode = .off
        }
        if snapshot.shuffleEnabled {
            queue.setShuffleEnabled(true)
        }
        guard let initialRequest = queue.current ?? requests.first else { return nil }
        return (queue, PreparedFolderPlayback(initialRequest))
    }

    func attachPersistence(to playbackSession: FolderPlaybackSession, enableLibraryContinuation: Bool = true) {
        saveSnapshot(from: playbackSession.queue)
        playbackSession.onQueueChange = { [weak self, weak playbackSession] updatedQueue in
            Task { @MainActor [weak self, weak playbackSession] in
                guard let self else { return }
                self.saveSnapshot(from: updatedQueue)
                if let activeID = updatedQueue.current?.sourceTrackID,
                   let activeSong = self.knownSongs[activeID] {
                    self.recordRecentSong(activeSong)
                }
                guard enableLibraryContinuation,
                      AudioQueueSwitchingPreferences.scope(from: self.defaults) == .library,
                      let playbackSession,
                      let currentIndex = updatedQueue.currentIndex,
                      updatedQueue.playbackOrder.count - 1 - currentIndex <= 5,
                      self.hasMoreSongs,
                      !self.isLoadingMoreSongs else { return }
                let added = await self.loadMoreSongs()
                let existingIDs = Set(playbackSession.queue.requests.compactMap(\.sourceTrackID))
                let fresh = added.filter { !existingIDs.contains($0.id) }
                guard !fresh.isEmpty else { return }
                let appended = self.playbackRequests(for: fresh, playFromBeginning: true)
                if !appended.isEmpty {
                    playbackSession.append(appended)
                }
            }
        }
    }

    func clearSavedQueueSnapshot() {
        SubsonicMusicQueueStore.clear(endpoint: endpoint, from: defaults)
        restorableSnapshot = nil
    }

    private func saveSnapshot(from queue: MediaPlaybackQueue) {
        guard let session else { return }
        let orderedSongs = queue.playbackOrder.compactMap { request -> SubsonicSong? in
            guard let id = request.sourceTrackID else { return nil }
            return knownSongs[id]
        }
        guard !orderedSongs.isEmpty else {
            SubsonicMusicQueueStore.clear(endpoint: endpoint, from: defaults)
            restorableSnapshot = nil
            return
        }
        let repeatRaw: String
        switch queue.repeatMode {
        case .off: repeatRaw = "off"
        case .all: repeatRaw = "all"
        case .one: repeatRaw = "one"
        }
        let snapshot = SubsonicMusicQueueSnapshot(
            endpointURLString: session.endpoint.absoluteString,
            username: session.username,
            songs: orderedSongs,
            currentSongID: queue.current?.sourceTrackID,
            repeatModeRaw: repeatRaw,
            shuffleEnabled: queue.shuffleEnabled,
            transcodeModeRaw: transcodeMode.rawValue
        )
        SubsonicMusicQueueStore.save(snapshot, endpoint: endpoint, to: defaults)
        restorableSnapshot = snapshot
    }

    private func registerKnownSongs(_ songs: [SubsonicSong]) {
        for song in songs {
            knownSongs[song.id] = song
            if song.isStarred {
                starredSongIDs.insert(song.id)
            }
        }
    }

    private func syncRecents() {
        if let session {
            recentRecords = recentStore.records(forScopeKey: AudioRecentPlaybackStore.subsonicScopeKey(for: session))
        } else {
            recentRecords = []
        }
    }

    var favoriteSongs: [SubsonicSong] {
        var result = starredSongs.filter { starredSongIDs.contains($0.id) }
        let existing = Set(result.map(\.id))
        let extra = starredSongIDs
            .filter { !existing.contains($0) }
            .compactMap { knownSongs[$0] }
        result.append(contentsOf: extra)
        return result
    }

    var recentSongs: [SubsonicSong] {
        recentRecords.map { record in
            knownSongs[record.songID] ?? record.asSubsonicSong
        }
    }

    func recordRecentSong(_ song: SubsonicSong) {
        guard let session else { return }
        knownSongs[song.id] = song
        let scope = AudioRecentPlaybackStore.subsonicScopeKey(for: session)
        recentStore.record(AudioRecentSongRecord(subsonicSong: song), inScope: scope)
        recentRecords = recentStore.records(forScopeKey: scope)
    }

    func clearRecentSongs() {
        guard let session else { return }
        let scope = AudioRecentPlaybackStore.subsonicScopeKey(for: session)
        recentStore.clear(inScope: scope)
        recentRecords = []
    }

    func playlistCollageCoverIDs(for playlist: SubsonicPlaylist) -> [String] {
        if let explicit = playlist.coverArt?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            return [explicit]
        }
        guard let loaded = cachedPlaylistSongs[playlist.id], !loaded.isEmpty else { return [] }
        var seen: Set<String> = []
        var ids: [String] = []
        for song in loaded {
            guard let cover = song.coverArt?.trimmingCharacters(in: .whitespacesAndNewlines), !cover.isEmpty else { continue }
            if seen.insert(cover).inserted {
                ids.append(cover)
                if ids.count >= 4 { break }
            }
        }
        return ids
    }

    private func prefetchPlaylistCollagesIfNeeded(limit: Int = 8) async {
        guard let session, let client = try? makeClient() else { return }
        let auth = authGeneration
        for playlist in playlists.prefix(limit) {
            if let explicit = playlist.coverArt, !explicit.isEmpty { continue }
            guard cachedPlaylistSongs[playlist.id] == nil else { continue }
            guard authGeneration == auth, !Task.isCancelled else { return }
            if let detail = try? await client.playlist(session, id: playlist.id), authGeneration == auth {
                registerKnownSongs(detail.songs)
                cachedPlaylistSongs[playlist.id] = detail.songs
            }
        }
    }

    func isFavorite(_ songID: String, generation: UUID? = nil) -> Bool {
        if let generation, generation != authGeneration { return false }
        return starredSongIDs.contains(songID)
    }

    func toggleFavorite(for song: SubsonicSong, generation: UUID? = nil) async -> (liked: Bool, error: String?) {
        if let generation, generation != authGeneration {
            return (false, "Navidrome 账号登录态已切换")
        }
        guard let session, let client = try? makeClient() else {
            return (isFavorite(song.id), "未连接到 Navidrome")
        }
        let currentlyStarred = starredSongIDs.contains(song.id)
        let nextStarred = !currentlyStarred
        do {
            if nextStarred {
                try await client.star(session, songID: song.id)
                guard generation == nil || generation == authGeneration else { return (false, "Navidrome 账号登录态已切换") }
                starredSongIDs.insert(song.id)
                if !starredSongs.contains(where: { $0.id == song.id }) {
                    starredSongs.insert(song, at: 0)
                }
            } else {
                try await client.unstar(session, songID: song.id)
                guard generation == nil || generation == authGeneration else { return (false, "Navidrome 账号登录态已切换") }
                starredSongIDs.remove(song.id)
                starredSongs.removeAll(where: { $0.id == song.id })
            }
            return (nextStarred, nil)
        } catch {
            return (currentlyStarred, error.localizedDescription)
        }
    }

    func editablePlaylists(generation: UUID? = nil) async -> [SubsonicPlaylist] {
        if let generation, generation != authGeneration { return [] }
        guard let session, let client = try? makeClient() else { return [] }
        if playlists.isEmpty, let fetched = try? await client.playlists(session),
           generation == nil || generation == authGeneration {
            playlists = fetched
        }
        return playlists.filter { $0.isEditable(by: session.username) }
    }

    func addSong(
        _ song: SubsonicSong,
        to playlist: SubsonicPlaylist,
        generation: UUID? = nil
    ) async -> SubsonicPlaylistActionResult {
        if let generation, generation != authGeneration {
            return .accountChanged
        }
        guard let session, let client = try? makeClient() else {
            return .accountChanged
        }
        guard playlist.isEditable(by: session.username) else {
            return .readOnly
        }
        do {
            let detail = try await client.playlist(session, id: playlist.id)
            guard generation == nil || generation == authGeneration else { return .accountChanged }
            if detail.songs.contains(where: { $0.id == song.id }) {
                return .alreadyExists(playlistName: playlist.name)
            }
            try await client.addSongs([song.id], toPlaylist: playlist.id, session: session)
            let updated = try? await client.playlist(session, id: playlist.id)
            guard generation == nil || generation == authGeneration else { return .accountChanged }
            if let updated {
                registerKnownSongs(updated.songs)
                cachedPlaylistSongs[playlist.id] = updated.songs
                if let idx = playlists.firstIndex(where: { $0.id == playlist.id }) {
                    playlists[idx] = updated.playlist
                }
                return .added(playlistName: updated.playlist.name, trackCount: updated.songs.count)
            }
            return .added(playlistName: playlist.name, trackCount: nil)
        } catch SubsonicError.unauthorized {
            return .readOnly
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    func createPlaylistAndAddSong(
        _ song: SubsonicSong,
        named rawName: String,
        existingCreatedPlaylist: SubsonicPlaylist? = nil,
        generation: UUID? = nil
    ) async -> AudioPlaylistCreateAndAddFeedback {
        if let generation, generation != authGeneration {
            return .accountChanged
        }
        guard let session, let client = try? makeClient() else {
            return .accountChanged
        }
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failed("请输入歌单名称")
        }
        let captureGeneration = generation ?? authGeneration
        let createdPlaylist: SubsonicPlaylist
        if let existingCreatedPlaylist {
            createdPlaylist = existingCreatedPlaylist
        } else {
            do {
                let created = try await client.createPlaylist(session, name: trimmed)
                guard captureGeneration == authGeneration else { return .accountChanged }
                if !playlists.contains(where: { $0.id == created.id }) {
                    playlists.insert(created, at: 0)
                }
                cachedPlaylistSongs[created.id] = []
                createdPlaylist = created
            } catch SubsonicError.unauthorized {
                return .readOnly
            } catch {
                return .failed(error.localizedDescription)
            }
        }
        let option = AudioEditablePlaylistOption(
            id: createdPlaylist.id,
            name: createdPlaylist.name,
            songCount: createdPlaylist.songCount
        )
        switch await addSong(song, to: createdPlaylist, generation: captureGeneration) {
        case .added(_, let count):
            let updatedOption = AudioEditablePlaylistOption(id: createdPlaylist.id, name: createdPlaylist.name, songCount: count)
            return .added(playlist: updatedOption, trackCount: count)
        case .alreadyExists:
            return .added(playlist: option, trackCount: createdPlaylist.songCount ?? 1)
        case .readOnly:
            return .readOnly
        case .accountChanged:
            return .accountChanged
        case .failed(let reason):
            return .createdNeedsAddRetry(playlist: option, reason: reason)
        }
    }

    func songActions(for song: SubsonicSong) -> AudioPlaybackSongActions {
        let captureGeneration = authGeneration
        return AudioPlaybackSongActions(
            sourceLabel: session?.displayServerType ?? "Navidrome",
            favoritesSyncToServer: true,
            favoriteTitle: { liked in liked ? "取消喜欢（已同步服务）" : "喜欢（同步至服务）" },
            favoriteDisclosure: "喜欢状态会实时同步至当前 Navidrome / Subsonic 账号；他人只读歌单禁止写入。",
            supportsPlaylists: true,
            isFavorite: { [weak self] in
                self?.isFavorite(song.id, generation: captureGeneration) ?? false
            },
            toggleFavorite: { [weak self] in
                guard let self else { return (false, nil) }
                return await self.toggleFavorite(for: song, generation: captureGeneration)
            },
            canEditPlaylists: { [weak self] in
                guard let self else { return false }
                return self.session != nil && self.authGeneration == captureGeneration
            },
            loadEditablePlaylists: { [weak self] in
                guard let self else { return [] }
                return await self.editablePlaylists(generation: captureGeneration).map {
                    AudioEditablePlaylistOption(id: $0.id, name: $0.name, songCount: $0.songCount)
                }
            },
            addToPlaylist: { [weak self] option in
                guard let self else { return .accountChanged }
                let target = self.playlists.first(where: { $0.id == option.id })
                    ?? SubsonicPlaylist(id: option.id, name: option.name, owner: self.session?.username, songCount: option.songCount)
                switch await self.addSong(song, to: target, generation: captureGeneration) {
                case .added(let name, let count): return .added(playlistName: name, trackCount: count)
                case .alreadyExists(let name): return .alreadyExists(playlistName: name)
                case .readOnly: return .readOnly
                case .accountChanged: return .accountChanged
                case .failed(let reason): return .failed(reason)
                }
            },
            createAndAddToPlaylist: { [weak self] name, existing in
                guard let self else { return .accountChanged }
                let existingPlaylist = existing.map {
                    SubsonicPlaylist(id: $0.id, name: $0.name, owner: self.session?.username, songCount: $0.songCount)
                }
                return await self.createPlaylistAndAddSong(
                    song,
                    named: name,
                    existingCreatedPlaylist: existingPlaylist,
                    generation: captureGeneration
                )
            }
        )
    }

    private func resumeKey(for song: SubsonicSong, session: SubsonicSession) -> String {
        LocalPlaybackResumeStore.key(
            server: session.endpoint,
            account: session.username,
            path: "subsonic://" + song.id,
            byteLength: song.size,
            modifiedAt: nil
        )
    }

    private func buildRequests(
        from songs: [SubsonicSong],
        client: SubsonicClient,
        session: SubsonicSession,
        selectedID: String?,
        playFromBeginning: Bool
    ) -> [MediaPlaybackRequest] {
        let isPrivate = NetworkHostClassifier.isPrivate(session.endpoint.host)
        let trustSelfSigned = shouldTrustSelfSigned && session.endpoint.scheme?.lowercased() == "https"
        let mode = transcodeMode

        var requests: [MediaPlaybackRequest] = []
        requests.reserveCapacity(songs.count)
        for song in songs {
            guard let streamURL = try? client.streamURL(session, songID: song.id, mode: mode) else { continue }
            let ext: String
            switch mode {
            case .raw:
                ext = (song.suffix?.isEmpty == false ? song.suffix! : "flac")
            case .mp3_320, .mp3_192:
                ext = "mp3"
            case .aac_256:
                ext = "aac"
            }
            let key = resumeKey(for: song, session: session)
            let songDuration = song.duration.map(Double.init)
            let shouldResume = song.allowsListResume
            let timeline = song.id == selectedID
                ? resumeStore.initialTimeline(for: key, playsFromBeginning: playFromBeginning || !shouldResume)
                : (initialPosition: Double?(nil), durationSeconds: songDuration)
            let artworkURL = song.coverArt.flatMap { try? client.coverArtURL(session, coverArtID: $0, size: 800) }
            let baseTitle = song.title
            let artistPrefix = song.artist.map { "\($0) - " } ?? ""
            let songID = song.id
            let songArtist = song.artist
            let songTitle = song.title
            let lyricsLoader: @Sendable () async -> [AudioLyricLine] = {
                guard let result = try? await client.lyrics(session, songID: songID, artist: songArtist, title: songTitle) else {
                    return []
                }
                return result.lines.enumerated().map { index, row in
                    AudioLyricLine(id: index, seconds: row.startSeconds, text: row.text)
                }
            }
            let transcodeSeekURL: (@Sendable (Int) -> URL?)?
            if mode == .raw {
                transcodeSeekURL = nil
            } else {
                transcodeSeekURL = { offset in
                    try? client.streamURL(session, songID: songID, mode: mode, timeOffset: offset)
                }
            }
            requests.append(MediaPlaybackRequest(
                url: streamURL,
                title: artistPrefix + baseTitle + "." + ext,
                allowsSelfSignedCertificates: trustSelfSigned,
                source: .directURL,
                contentKind: .audio,
                fileExtensionOverride: ext,
                initialPosition: timeline.initialPosition,
                totalDurationSeconds: timeline.durationSeconds ?? songDuration,
                byteLength: song.size,
                isPrivateNetworkRoute: isPrivate,
                audioArtworkURL: artworkURL,
                audioLyricsLoader: lyricsLoader,
                audioSongActions: songActions(for: song),
                audioTranscodeSeekURL: transcodeSeekURL,
                localResumeKey: shouldResume ? key : nil,
                sourceTrackID: song.id
            ))
        }
        return requests
    }
}
