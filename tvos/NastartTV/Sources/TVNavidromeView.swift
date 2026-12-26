import NetworkMedia
import SwiftUI
import UIKit

enum TVNavidromeTab: String, CaseIterable, Identifiable {
    case albums
    case songs
    case artists
    case playlists
    case search
    case favorites
    case recent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .albums: return "专辑"
        case .songs: return "歌曲"
        case .artists: return "艺术家"
        case .playlists: return "播放列表"
        case .search: return "搜索"
        case .favorites: return "我喜欢"
        case .recent: return "最近播放"
        }
    }
}

struct TVNavidromePlaybackSheet: Identifiable {
    let id = UUID()
    let requests: [TVAudioTrackRequest]
    let startingIndex: Int
    let repeatMode: RepeatMode
    let shuffleEnabled: Bool
}

@MainActor
final class TVNavidromeStore: ObservableObject {
    @Published private(set) var session: SubsonicSession?
    @Published private(set) var isAuthorizing = false
    @Published private(set) var isLoading = false
    @Published private(set) var isSearching = false
    @Published private(set) var errorMessage: String?
    @Published var tab: TVNavidromeTab = .albums
    @Published var albumSort: SubsonicAlbumListType = .newest
    @Published var searchQuery = ""
    @Published private(set) var albums: [SubsonicAlbum] = []
    @Published private(set) var librarySongs: [SubsonicSong] = []
    @Published private(set) var hasMoreSongs = false
    @Published private(set) var isLoadingMoreSongs = false
    @Published private(set) var artists: [SubsonicArtist] = []
    @Published private(set) var playlists: [SubsonicPlaylist] = []
    @Published private(set) var starredSongs: [SubsonicSong] = []
    @Published private(set) var recentRecords: [AudioRecentSongRecord] = []
    @Published private(set) var searchResult: SubsonicSearchResult?
    @Published private(set) var restorableSnapshot: SubsonicMusicQueueSnapshot?
    @Published private(set) var starredSongIDs: Set<String> = []
    @Published var transcodeMode: SubsonicTranscodeMode {
        didSet {
            UserDefaults.standard.set(transcodeMode.rawValue, forKey: Self.transcodeDefaultsKey)
        }
    }

    let initialServer: URL?
    let makeClient: (URL) throws -> SubsonicClient
    let loadSavedSession: (URL) -> SubsonicSession?
    private(set) var authGeneration = UUID()
    private var knownSongs: [String: SubsonicSong] = [:]
    private var coverCache: [String: UIImage] = [:]
    private let recentStore = AudioRecentPlaybackStore.shared

    private static let transcodeDefaultsKey = "navidrome.playback.transcodeMode"

    init(initialServer: URL? = nil, makeClient: @escaping (URL) throws -> SubsonicClient = { try SubsonicClient(endpoint: $0) },
         loadSavedSession: @escaping (URL) -> SubsonicSession? = TVAccountVault.loadSubsonicSession(endpoint:)) {
        self.initialServer = initialServer
        self.makeClient = makeClient
        self.loadSavedSession = loadSavedSession
        self.transcodeMode = UserDefaults.standard.string(forKey: Self.transcodeDefaultsKey)
            .flatMap(SubsonicTranscodeMode.init(rawValue:)) ?? .raw
    }

    func cycleTranscodeMode() {
        let all = SubsonicTranscodeMode.allCases
        if let index = all.firstIndex(of: transcodeMode) {
            transcodeMode = all[(index + 1) % all.count]
        } else {
            transcodeMode = .raw
        }
    }

    func restoreIfAvailable() async {
        guard session == nil, !isAuthorizing, let endpoint = initialServer,
              let saved = loadSavedSession(endpoint), MediaServiceEndpoint.matches(saved.endpoint, endpoint) else { return }
        isAuthorizing = true
        errorMessage = nil
        defer { isAuthorizing = false }
        do {
            let verified = try await makeClient(endpoint).ping(username: saved.username, password: saved.password)
            try Task.checkCancellation()
            authGeneration = UUID()
            starredSongIDs.removeAll()
            session = verified
            restorableSnapshot = SubsonicMusicQueueStore.load(endpoint: verified.endpoint, username: verified.username)
            registerSongs(restorableSnapshot?.songs ?? [])
            await loadOverview()
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = "已保存的授权验证失败：\(error.localizedDescription)"
        }
    }

    func signIn(server: String, username: String, password: String) async {
        guard !isAuthorizing else { return }
        let trimmed = server.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = trimmed.contains("://") ? trimmed : "http://\(trimmed)"
        guard let url = URL(string: normalized), url.host != nil else {
            errorMessage = SubsonicError.invalidAddress.localizedDescription
            return
        }
        isAuthorizing = true
        errorMessage = nil
        defer { isAuthorizing = false }
        do {
            let client = try makeClient(url)
            let authenticated = try await client.ping(username: username, password: password)
            try TVAccountVault.saveSubsonicSession(authenticated)
            authGeneration = UUID()
            starredSongIDs.removeAll()
            starredSongs = []
            session = authenticated
            syncRecents()
            restorableSnapshot = SubsonicMusicQueueStore.load(endpoint: authenticated.endpoint, username: authenticated.username)
            registerSongs(restorableSnapshot?.songs ?? [])
            await loadOverview()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() {
        if let endpoint = session?.endpoint ?? initialServer {
            try? TVAccountVault.clearSubsonicSession(endpoint: endpoint)
        }
        authGeneration = UUID()
        session = nil
        albums = []
        librarySongs = []
        hasMoreSongs = false
        isLoadingMoreSongs = false
        artists = []
        playlists = []
        searchResult = nil
        restorableSnapshot = nil
        starredSongIDs.removeAll()
        starredSongs = []
        recentRecords = []
        knownSongs.removeAll()
        coverCache.removeAll()
        errorMessage = nil
    }

    func loadOverview() async {
        guard let session else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let client = try makeClient(session.endpoint)
            async let albumsTask = client.albums(session, type: albumSort, size: 60, offset: 0)
            async let songsTask: [SubsonicSong]? = try? client.librarySongs(session, offset: 0, count: 120)
            async let artistsTask = client.artists(session)
            async let playlistsTask = client.playlists(session)
            async let starredTask: [SubsonicSong]? = try? client.starredSongs(session)
            let (fetchedAlbums, fetchedSongs, fetchedArtists, fetchedPlaylists, fetchedStarred) = try await (
                albumsTask, songsTask, artistsTask, playlistsTask, starredTask
            )
            albums = fetchedAlbums
            if let fetchedSongs {
                librarySongs = fetchedSongs
                hasMoreSongs = fetchedSongs.count >= 120
                registerSongs(fetchedSongs)
            } else {
                librarySongs = []
                hasMoreSongs = false
            }
            if let fetchedStarred {
                registerSongs(fetchedStarred)
                starredSongs = fetchedStarred
                for s in fetchedStarred {
                    starredSongIDs.insert(s.id)
                }
            }
            artists = fetchedArtists
            playlists = fetchedPlaylists
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreLibrarySongs() async {
        guard let session, hasMoreSongs, !isLoadingMoreSongs else { return }
        isLoadingMoreSongs = true
        defer { isLoadingMoreSongs = false }
        do {
            let client = try makeClient(session.endpoint)
            let fetched = try await client.librarySongs(session, offset: librarySongs.count, count: 120)
            let seen = Set(librarySongs.map(\.id))
            let added = fetched.filter { !seen.contains($0.id) }
            librarySongs.append(contentsOf: added)
            registerSongs(added)
            hasMoreSongs = fetched.count >= 120 && !added.isEmpty
        } catch {
            hasMoreSongs = false
        }
    }

    func loadAlbums(sort: SubsonicAlbumListType) async {
        albumSort = sort
        guard let session else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            albums = try await makeClient(session.endpoint).albums(session, type: sort, size: 60, offset: 0)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func albumDetail(id: String) async throws -> (album: SubsonicAlbum, songs: [SubsonicSong]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        let detail = try await makeClient(session.endpoint).album(session, id: id)
        registerSongs(detail.songs)
        return detail
    }

    func artistDetail(id: String) async throws -> (artist: SubsonicArtist, albums: [SubsonicAlbum]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        return try await makeClient(session.endpoint).artist(session, id: id)
    }

    func playlistDetail(id: String) async throws -> (playlist: SubsonicPlaylist, songs: [SubsonicSong]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        let detail = try await makeClient(session.endpoint).playlist(session, id: id)
        registerSongs(detail.songs)
        return detail
    }

    func runSearch() async {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let session else {
            searchResult = nil
            return
        }
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }
        do {
            let result = try await makeClient(session.endpoint).search(session, query: trimmed)
            registerSongs(result.songs)
            searchResult = result
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func coverArtwork(coverArtID: String?) async -> UIImage? {
        guard let cleanID = coverArtID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !cleanID.isEmpty,
              let session else {
            return nil
        }
        if let cached = coverCache[cleanID] {
            return cached
        }
        guard let client = try? makeClient(session.endpoint),
              let data = try? await client.fetchCoverArt(session, coverArtID: cleanID, size: 600),
              let image = UIImage(data: data) else {
            return nil
        }
        if coverCache.count > 100 {
            coverCache.removeAll()
        }
        coverCache[cleanID] = image
        return image
    }

    func savedResumeSeconds(for song: SubsonicSong) -> Double? {
        guard let session else { return nil }
        let key = resumeKey(for: song, session: session)
        guard let timeline = TVAudioFolderQueueBuilder.savedResumeTimeline(
            for: key,
            playsFromBeginning: false,
            resumeStore: .shared
        ), song.allowsListResume else {
            return nil
        }
        if let duration = song.duration, duration > 0, timeline.position >= Double(duration) - 3 {
            return nil
        }
        return timeline.position >= 3 ? timeline.position : nil
    }

    func buildPlayback(
        from list: [SubsonicSong],
        selected: SubsonicSong,
        fromBeginning: Bool,
        keepCollectionScoped: Bool = false
    ) -> TVNavidromePlaybackSheet? {
        guard let session, let client = try? SubsonicClient(endpoint: session.endpoint) else { return nil }
        let merged = AudioLibraryQueueBuilder.build(
            selected: selected,
            contextItems: list,
            libraryItems: librarySongs,
            scope: AudioQueueSwitchingPreferences.scope(),
            keepCollectionScoped: keepCollectionScoped,
            key: { $0.id },
            title: { AudioDisplayText.display($0.title) }
        )
        registerSongs(merged.items)
        let requests = buildTrackRequests(
            from: merged.items,
            client: client,
            session: session,
            selectedID: selected.id,
            fromBeginning: fromBeginning
        )
        guard !requests.isEmpty, requests.indices.contains(merged.startingIndex) else { return nil }
        recordRecentSong(selected)
        let sheet = TVNavidromePlaybackSheet(
            requests: requests,
            startingIndex: merged.startingIndex,
            repeatMode: .off,
            shuffleEnabled: false
        )
        persistQueueSnapshot(requests: requests, currentSongID: selected.id, repeatMode: .off, shuffleEnabled: false)
        return sheet
    }

    func restoreSavedPlayback() -> TVNavidromePlaybackSheet? {
        guard let session,
              let snapshot = SubsonicMusicQueueStore.load(endpoint: session.endpoint, username: session.username),
              let client = try? SubsonicClient(endpoint: session.endpoint) else {
            return nil
        }
        registerSongs(snapshot.songs)
        let targetID = snapshot.songs.indices.contains(snapshot.currentIndex) ? snapshot.songs[snapshot.currentIndex].id : nil
        let requests = buildTrackRequests(
            from: snapshot.songs,
            client: client,
            session: session,
            selectedID: targetID,
            fromBeginning: false
        )
        guard !requests.isEmpty else { return nil }
        let startingIndex = requests.firstIndex(where: { $0.sourceSongID == targetID }) ?? 0
        let repeatMode: RepeatMode
        switch snapshot.repeatModeRaw {
        case "all": repeatMode = .all
        case "one": repeatMode = .one
        default: repeatMode = .off
        }
        return TVNavidromePlaybackSheet(
            requests: requests,
            startingIndex: startingIndex,
            repeatMode: repeatMode,
            shuffleEnabled: snapshot.shuffleEnabled
        )
    }

    func handleQueueChanged(_ queue: OrderedPlaybackQueue<TVAudioTrackRequest>) {
        let ordered = queue.playbackOrder
        let repeatMode = queue.repeatMode
        let shuffleEnabled = queue.shuffleEnabled
        let currentSongID = queue.current?.sourceSongID
        persistQueueSnapshot(
            requests: ordered,
            currentSongID: currentSongID,
            repeatMode: repeatMode,
            shuffleEnabled: shuffleEnabled
        )
    }

    func clearSavedSnapshot() {
        guard let endpoint = session?.endpoint ?? initialServer else { return }
        SubsonicMusicQueueStore.clear(endpoint: endpoint)
        restorableSnapshot = nil
    }

    private func persistQueueSnapshot(
        requests: [TVAudioTrackRequest],
        currentSongID: String?,
        repeatMode: RepeatMode,
        shuffleEnabled: Bool
    ) {
        guard let session else { return }
        let orderedSongs = requests.compactMap { req -> SubsonicSong? in
            guard let id = req.sourceSongID else { return nil }
            return knownSongs[id]
        }
        guard !orderedSongs.isEmpty else {
            SubsonicMusicQueueStore.clear(endpoint: session.endpoint)
            restorableSnapshot = nil
            return
        }
        let repeatRaw: String
        switch repeatMode {
        case .off: repeatRaw = "off"
        case .all: repeatRaw = "all"
        case .one: repeatRaw = "one"
        }
        let snapshot = SubsonicMusicQueueSnapshot(
            endpointURLString: session.endpoint.absoluteString,
            username: session.username,
            songs: orderedSongs,
            currentSongID: currentSongID,
            repeatModeRaw: repeatRaw,
            shuffleEnabled: shuffleEnabled,
            transcodeModeRaw: transcodeMode.rawValue
        )
        SubsonicMusicQueueStore.save(snapshot, endpoint: session.endpoint)
        restorableSnapshot = snapshot
    }

    private func registerSongs(_ songs: [SubsonicSong]) {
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
        let extra = starredSongIDs.filter { !existing.contains($0) }.compactMap { knownSongs[$0] }
        result.append(contentsOf: extra)
        return result
    }

    var recentSongs: [SubsonicSong] {
        recentRecords.map { knownSongs[$0.songID] ?? $0.asSubsonicSong }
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

    func isFavorite(_ songID: String, generation: UUID? = nil) -> Bool {
        if let generation, generation != authGeneration { return false }
        return starredSongIDs.contains(songID)
    }

    func toggleFavorite(for song: SubsonicSong, generation: UUID? = nil) async -> (liked: Bool, error: String?) {
        if let generation, generation != authGeneration {
            return (false, "Navidrome 账号登录态已切换")
        }
        guard let session, let client = try? makeClient(session.endpoint) else {
            return (isFavorite(song.id), "未连接到 Navidrome（未写入服务端）")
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
        guard let session, let client = try? makeClient(session.endpoint) else { return [] }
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
    ) async -> TVAudioPlaylistWriteFeedback {
        if let generation, generation != authGeneration { return .accountChanged }
        guard let session, let client = try? makeClient(session.endpoint) else { return .accountChanged }
        guard playlist.isEditable(by: session.username) else { return .readOnly }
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
                registerSongs(updated.songs)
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
    ) async -> TVAudioCreateAndAddOutcome {
        if let generation, generation != authGeneration { return .accountChanged }
        guard let session, let client = try? makeClient(session.endpoint) else { return .accountChanged }
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failed("请输入歌单名称") }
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
                createdPlaylist = created
            } catch SubsonicError.unauthorized {
                return .readOnly
            } catch {
                return .failed(error.localizedDescription)
            }
        }
        let option = TVAudioEditablePlaylistOption(id: createdPlaylist.id, name: createdPlaylist.name)
        switch await addSong(song, to: createdPlaylist, generation: captureGeneration) {
        case .added(let name, let count):
            return .added(playlist: TVAudioEditablePlaylistOption(id: createdPlaylist.id, name: name), trackCount: count)
        case .alreadyExists(let name):
            return .added(playlist: TVAudioEditablePlaylistOption(id: createdPlaylist.id, name: name), trackCount: createdPlaylist.songCount ?? 1)
        case .readOnly:
            return .readOnly
        case .accountChanged:
            return .accountChanged
        case .failed(let reason):
            return .createdNeedsAddRetry(playlist: option, reason: reason)
        }
    }

    func songActions(for song: SubsonicSong) -> TVAudioSongActions {
        let captureGeneration = authGeneration
        return TVAudioSongActions(
            sourceLabel: session?.displayServerType ?? "Navidrome",
            trackTitle: AudioDisplayText.simplified(song.title),
            trackSubtitle: [song.artist, song.album].compactMap { $0.map(AudioDisplayText.simplified) }.joined(separator: " · "),
            favoritesSyncToServer: true,
            scopeBadgeText: "服务端同步",
            favoriteTitle: { liked in liked ? "取消喜欢（已同步服务端）" : "喜欢（同步服务端）" },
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
                    TVAudioEditablePlaylistOption(id: $0.id, name: $0.name)
                }
            },
            addToPlaylist: { [weak self] option in
                guard let self else { return .accountChanged }
                let target = self.playlists.first(where: { $0.id == option.id })
                    ?? SubsonicPlaylist(id: option.id, name: option.name, owner: self.session?.username, songCount: nil, duration: nil, isPublic: false)
                return await self.addSong(song, to: target, generation: captureGeneration)
            },
            createAndAddToPlaylist: { [weak self] name, existing in
                guard let self else { return .accountChanged }
                let existingPlaylist = existing.map {
                    SubsonicPlaylist(id: $0.id, name: $0.name, owner: self.session?.username, songCount: nil, duration: nil, isPublic: false)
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

    private func buildTrackRequests(
        from songs: [SubsonicSong],
        client: SubsonicClient,
        session: SubsonicSession,
        selectedID: String?,
        fromBeginning: Bool
    ) -> [TVAudioTrackRequest] {
        let mode = transcodeMode
        return songs.compactMap { song -> TVAudioTrackRequest? in
            guard let streamURL = try? client.streamURL(session, songID: song.id, mode: mode) else { return nil }
            let ext: String
            switch mode {
            case .raw: ext = song.suffix?.isEmpty == false ? song.suffix! : "flac"
            case .mp3_320, .mp3_192: ext = "mp3"
            case .aac_256: ext = "aac"
            }
            let key = resumeKey(for: song, session: session)
            let songDuration = song.duration.map(Double.init)
            let shouldResume = song.allowsListResume
            let timeline = song.id == selectedID
                ? TVAudioFolderQueueBuilder.savedResumeTimeline(
                    for: key,
                    playsFromBeginning: fromBeginning || !shouldResume,
                    resumeStore: .shared
                )
                : nil
            let artworkURL = song.coverArt.flatMap { try? client.coverArtURL(session, coverArtID: $0, size: 800) }
            let baseTitle = AudioDisplayText.display(song.title)
            let artistPrefix = song.artist.map { AudioDisplayText.display($0) + " - " } ?? ""
            let songID = song.id
            let transcodeSeekURL: (@Sendable (Int) -> URL?)?
            if mode == .raw {
                transcodeSeekURL = nil
            } else {
                transcodeSeekURL = { offset in
                    try? client.streamURL(session, songID: songID, mode: mode, timeOffset: offset)
                }
            }
            return TVAudioTrackRequest(
                title: artistPrefix + baseTitle + "." + ext,
                url: streamURL,
                fileExtension: ext,
                path: song.path ?? song.id,
                resumeKey: shouldResume ? key : nil,
                subtitleLyricsURL: nil,
                artworkURL: artworkURL,
                sourceArtist: song.artist,
                sourceAlbum: song.album,
                durationSeconds: timeline?.duration ?? songDuration,
                byteLength: song.size,
                allowsSelfSignedCertificates: true,
                initialPosition: timeline?.position ?? 0,
                sourceSongID: song.id,
                songActions: songActions(for: song),
                transcodeSeekURL: transcodeSeekURL
            )
        }
    }
}

struct TVNavidromeEntry: View {
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    @StateObject private var store: TVNavidromeStore
    @State private var serverInput = ""
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var playback: TVNavidromePlaybackSheet?
    @State private var resumePrompt: PendingSongResume?
    @State private var showingMoreDialog = false
    @State private var savedEndpoints: [URL] = []
    @FocusState private var focusedHomeID: String?
    @State private var rememberedHomeID: String?

    private struct PendingSongResume: Identifiable {
        let id = UUID()
        let song: SubsonicSong
        let list: [SubsonicSong]
        let seconds: Double
        let keepCollectionScoped: Bool
    }

    init(initialServer: URL? = nil, makeClient: @escaping (URL) throws -> SubsonicClient = { try SubsonicClient(endpoint: $0) },
         loadSavedSession: @escaping (URL) -> SubsonicSession? = TVAccountVault.loadSubsonicSession(endpoint:)) {
        _store = StateObject(wrappedValue: TVNavidromeStore(initialServer: initialServer, makeClient: makeClient,
            loadSavedSession: loadSavedSession))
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
        .task {
            if serverInput.isEmpty, let initial = store.initialServer { serverInput = initial.absoluteString }
            await store.restoreIfAvailable()
        }
        .onAppear {
            if store.initialServer == nil { savedEndpoints = TVAccountVault.savedSubsonicEndpoints() }
        }
        .fullScreenCover(item: $playback) { target in
            TVAudioPlayerView(
                requests: target.requests,
                startingIndex: target.startingIndex,
                client: nil,
                initialRepeatMode: target.repeatMode,
                initialShuffleEnabled: target.shuffleEnabled,
                onQueueChange: { updated in
                    store.handleQueueChanged(updated)
                }
            )
        }
        .confirmationDialog(
            resumePrompt.map { "继续播放《\(AudioDisplayText.display($0.song.title))》？" } ?? "",
            isPresented: Binding(
                get: { resumePrompt != nil },
                set: { if !$0 { resumePrompt = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pending = resumePrompt {
                Button("从 \(clockText(pending.seconds)) 继续") {
                    launchPlayback(store.buildPlayback(from: pending.list, selected: pending.song, fromBeginning: false, keepCollectionScoped: pending.keepCollectionScoped))
                }
                Button("从头播放") {
                    launchPlayback(store.buildPlayback(from: pending.list, selected: pending.song, fromBeginning: true, keepCollectionScoped: pending.keepCollectionScoped))
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private var connectPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(
                    title: "Navidrome / Subsonic",
                    subtitle: "接入你的音乐库，使用加盐令牌登录并支持大屏无损直连与断点队列续播"
                )

                if !savedEndpoints.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("已保存的音乐服务").font(TVType.section)
                        ForEach(Array(savedEndpoints.enumerated()), id: \.element) { index, endpoint in
                            NavigationLink {
                                TVNavidromeEntry(initialServer: endpoint, makeClient: store.makeClient, loadSavedSession: store.loadSavedSession)
                            } label: {
                                TVFeatureTile(title: NetworkConnectionAddress.displayText(for: endpoint) ?? "音乐服务",
                                    subtitle: "已保存授权 · 进入时验证", symbol: "music.note.list")
                            }
                            .buttonStyle(TVTileStyle())
                            .accessibilityIdentifier("tv.navidrome.saved.\(index)")
                        }
                    }
                    .focusSection()
                }

                VStack(alignment: .leading, spacing: 18) {
                    Text(store.isAuthorizing ? "正在验证授权" : "未登录此音乐服务")
                        .font(TVType.section)
                        .accessibilityIdentifier("tv.navidrome.login-status")
                    TextField("服务地址（如 http://nas.local:4533）", text: $serverInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .accessibilityIdentifier("tv.navidrome.endpoint")
                    TextField("用户名", text: $usernameInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("tv.navidrome.username")
                    SecureField("密码", text: $passwordInput)
                        .accessibilityIdentifier("tv.navidrome.password")

                    Button {
                        Task {
                            await store.signIn(
                                server: serverInput,
                                username: usernameInput,
                                password: passwordInput
                            )
                        }
                    } label: {
                        Label(store.isAuthorizing ? "正在连接…" : "验证并登录", systemImage: "music.note.house.fill")
                            .font(TVType.body.weight(.semibold))
                            .padding(.horizontal, 28)
                            .padding(.vertical, 16)
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(store.isAuthorizing || serverInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || usernameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || passwordInput.isEmpty)
                    .accessibilityIdentifier("tv.navidrome.signin")
                }
                .padding(30)
                .tvCardSurface(radius: TVLayout.radius)

                if let errorMessage = store.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(TVType.body)
                        .foregroundStyle(.orange)
                }
            }
            .tvPageInsets()
        }
    }

    private func libraryPage(session: SubsonicSession) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                    HStack(alignment: .center, spacing: TVLayout.gap) {
                        TVPageHeading(title: session.displayServerType, subtitle: "")
                        Spacer()
                        if let audioHost {
                            TVAudioNowPlayingHeaderButton(host: audioHost)
                        }
                        TVHeaderActionButton(title: "更多", systemImage: "ellipsis.circle") {
                            showingMoreDialog = true
                        }
                        .focused($focusedHomeID, equals: "tv.navidrome.more")
                        .id("tv.navidrome.more")
                        .confirmationDialog(
                            [session.username, session.serverVersion.map { "v\($0)" }, store.transcodeMode.title]
                                .compactMap { $0 }
                                .joined(separator: " · "),
                            isPresented: $showingMoreDialog,
                            titleVisibility: .visible
                        ) {
                            ForEach(SubsonicTranscodeMode.allCases, id: \.self) { mode in
                                Button(store.transcodeMode == mode ? "✓ \(mode.title)" : mode.title) {
                                    store.transcodeMode = mode
                                }
                            }
                            Button("刷新媒体库") {
                                Task { await store.loadOverview() }
                            }
                            Button("退出登录", role: .destructive) {
                                store.signOut()
                            }
                            Button("取消", role: .cancel) {}
                        }
                    }
                    .focusSection()

                    tvNavidromeStatTilesSection

                    if let snapshot = store.restorableSnapshot, !snapshot.songs.isEmpty {
                        let currentTitle = snapshot.songs.indices.contains(snapshot.currentIndex)
                            ? snapshot.songs[snapshot.currentIndex].title
                            : snapshot.songs[0].title
                        HStack(spacing: 20) {
                            Button {
                                launchPlayback(store.restoreSavedPlayback())
                            } label: {
                                TVFeatureTile(
                                    title: "继续上次队列（\(snapshot.songs.count) 首）",
                                    subtitle: AudioDisplayText.simplified(currentTitle),
                                    symbol: "play.circle.fill"
                                )
                            }
                            .buttonStyle(TVTileStyle())

                            Button(role: .destructive) {
                                store.clearSavedSnapshot()
                            } label: {
                                Label("清除队列记录", systemImage: "trash")
                                    .font(.system(size: 21))
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 16)
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }

                    if let errorMessage = store.errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(TVType.body)
                            .foregroundStyle(.orange)
                    }

                    if store.isLoading && store.albums.isEmpty {
                        ProgressView("正在同步音乐库…")
                    }

                    switch store.tab {
                    case .albums:
                        albumsContent
                    case .songs:
                        songsContent
                    case .artists:
                        artistsContent
                    case .playlists:
                        playlistsContent
                    case .search:
                        searchContent
                    case .favorites:
                        favoritesContent
                    case .recent:
                        recentContent
                    }
                }
                .tvPageInsets()
            }
            .onChange(of: focusedHomeID) { newValue in
                if let newValue { rememberedHomeID = newValue }
            }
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

    private var songsContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let first = store.librarySongs.first {
                HStack {
                    Text("全部歌曲（\(store.librarySongs.count)\(store.hasMoreSongs ? "+" : "")）")
                        .font(TVType.section)
                    Spacer()
                    Button {
                        launchPlayback(store.buildPlayback(from: store.librarySongs, selected: first, fromBeginning: true))
                    } label: {
                        Label("全部播放", systemImage: "play.fill")
                            .font(TVType.body.weight(.semibold))
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(TVTileStyle())
                }
            }
            if store.librarySongs.isEmpty {
                Text("暂无歌曲，可先在「专辑」或「搜索」浏览").font(TVType.body).foregroundStyle(TVTheme.note)
            } else {
                TVNavidromeSongList(store: store, songs: store.librarySongs) { song, songs in
                    handleSongSelect(song, in: songs)
                }
            }
            if store.hasMoreSongs {
                Button {
                    Task { await store.loadMoreLibrarySongs() }
                } label: {
                    Text(store.isLoadingMoreSongs ? "正在加载…" : "加载更多歌曲")
                        .font(TVType.body.weight(.medium))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                }
                .buttonStyle(TVTileStyle())
                .disabled(store.isLoadingMoreSongs)
            }
        }
    }

    private var tvNavidromeStatTilesSection: some View {
        let totalSongs = max(store.librarySongs.count, store.albums.compactMap(\.songCount).reduce(0, +))
        let songText = totalSongs > 0 ? "\(totalSongs)\(store.hasMoreSongs ? "+" : "")" : "全部"
        let items: [(title: String, count: String?, symbol: String, accent: Color, tab: TVNavidromeTab)] = [
            ("专辑", Optional("\(store.albums.count)"), "square.stack.fill", TVTheme.accent, .albums),
            ("曲目", Optional(songText), "music.note", .pink, .songs),
            ("歌手", Optional("\(store.artists.count)"), "mic.fill", .orange, .artists),
            ("歌单", Optional("\(store.playlists.count)"), "music.note.list", .teal, .playlists),
            ("搜索", Optional<String>.none, "magnifyingglass", .white, .search),
            ("我喜欢", Optional("\(store.favoriteSongs.count)"), "heart.fill", .pink, .favorites),
            ("最近", Optional("\(store.recentSongs.count)"), "clock.arrow.circlepath", .indigo, .recent),
        ]
        return HStack(spacing: 14) {
            ForEach(items, id: \.tab) { item in
                let selected = store.tab == item.tab
                let itemID = "tv.navidrome.cat.\(item.tab.rawValue)"
                Button {
                    store.tab = item.tab
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(selected ? .white : item.accent)
                        Text(item.title)
                            .font(TVType.caption.weight(selected ? .bold : .semibold))
                            .foregroundStyle(selected ? .white : .primary)
                        if let count = item.count {
                            Text(count)
                                .font(.system(size: 18, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(selected ? .white.opacity(0.86) : .secondary)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(
                        selected ? TVTheme.accent.opacity(0.75) : Color.clear,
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

    private var albumsContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                ForEach(SubsonicAlbumListType.allCases, id: \.self) { sortType in
                    Button {
                        Task { await store.loadAlbums(sort: sortType) }
                    } label: {
                        Text(sortType.title)
                            .font(store.albumSort == sortType ? TVType.caption.weight(.bold) : TVType.caption.weight(.medium))
                            .foregroundStyle(store.albumSort == sortType ? TVTheme.accent : .secondary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(TVTileStyle())
                }
            }
            .focusSection()

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 280), spacing: 22)], spacing: 24) {
                ForEach(store.albums) { album in
                    let albumID = "tv.navidrome.album.\(album.id)"
                    NavigationLink {
                        TVNavidromeAlbumView(store: store, album: album) { song, songs in
                            handleSongSelect(song, in: songs)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            TVSubsonicCoverImage(store: store, coverArtID: album.coverArt, size: 220)
                            Text(AudioDisplayText.simplified(album.name))
                                .font(TVType.body.weight(.semibold))
                                .lineLimit(1)
                            Text([album.artist.map(AudioDisplayText.simplified), album.year.map(String.init)]
                                .compactMap { $0 }
                                .joined(separator: " · "))
                                .font(TVType.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(TVTileStyle())
                    .focused($focusedHomeID, equals: albumID)
                    .id(albumID)
                }
            }
        }
    }

    private var artistsContent: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280, maximum: 380), spacing: 20)], spacing: 20) {
            ForEach(store.artists) { artist in
                NavigationLink {
                    TVNavidromeArtistView(store: store, artist: artist) { song, songs in
                        handleSongSelect(song, in: songs)
                    }
                } label: {
                    HStack(spacing: 16) {
                        TVSubsonicCoverImage(store: store, coverArtID: artist.coverArt, size: 78, symbol: "person.wave.2")
                        VStack(alignment: .leading, spacing: 6) {
                            Text(AudioDisplayText.simplified(artist.name))
                                .font(TVType.body.weight(.semibold))
                                .lineLimit(1)
                            if let count = artist.albumCount {
                                Text("\(count) 张专辑")
                                    .font(TVType.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(18)
                }
                .buttonStyle(TVTileStyle())
                .accessibilityIdentifier("tv.navidrome.artist." + artist.id)
            }
        }
        .focusSection()
    }

    @ViewBuilder
    private var favoritesContent: some View {
        let favs = store.favoriteSongs
        VStack(alignment: .leading, spacing: 20) {
            Text("喜欢状态同步至当前 Navidrome 账号服务端。")
                .font(TVType.caption)
                .foregroundStyle(TVTheme.note)
            if favs.isEmpty {
                Text("当前账号暂无已标星歌曲")
                    .font(TVType.body)
                    .foregroundStyle(TVTheme.note)
            } else {
                if let first = favs.first {
                    HStack {
                        Text("我喜欢（\(favs.count) 首）").font(TVType.section)
                        Spacer()
                        Button {
                            launchPlayback(store.buildPlayback(from: favs, selected: first, fromBeginning: true))
                        } label: {
                            Label("全部播放", systemImage: "play.fill")
                                .font(TVType.body.weight(.semibold))
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
                LazyVStack(spacing: 12) {
                    ForEach(favs) { song in
                        Button {
                            launchPlayback(store.buildPlayback(from: favs, selected: song, fromBeginning: !song.allowsListResume))
                        } label: {
                            HStack {
                                Text(AudioDisplayText.simplified(song.title))
                                    .font(TVType.body.weight(.semibold))
                                Spacer()
                                Text(AudioDisplayText.simplified(song.displayArtist))
                                    .font(TVType.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(16)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var recentContent: some View {
        let recents = store.recentSongs
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("轻量记录近期播放的曲目；普通歌曲默认从 00:00 起播，不强制断点续播。")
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
                if let first = recents.first {
                    Button {
                        launchPlayback(store.buildPlayback(from: recents, selected: first, fromBeginning: !first.allowsListResume))
                    } label: {
                        Label("全部从头播放（\(recents.count) 首）", systemImage: "play.fill")
                            .font(TVType.body.weight(.semibold))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(TVTileStyle())
                }
                LazyVStack(spacing: 12) {
                    ForEach(recents) { song in
                        Button {
                            launchPlayback(store.buildPlayback(from: recents, selected: song, fromBeginning: !song.allowsListResume))
                        } label: {
                            HStack {
                                Text(AudioDisplayText.simplified(song.title))
                                    .font(TVType.body.weight(.semibold))
                                Spacer()
                                Text(AudioDisplayText.simplified(song.displayArtist))
                                    .font(TVType.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(16)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
            }
        }
    }

    private var playlistsContent: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320, maximum: 440), spacing: 20)], spacing: 20) {
            ForEach(store.playlists) { playlist in
                NavigationLink {
                    TVNavidromePlaylistView(store: store, playlist: playlist) { song, songs in
                        handleSongSelect(song, in: songs, keepCollectionScoped: true)
                    }
                } label: {
                    HStack(spacing: 16) {
                        TVSubsonicCoverImage(store: store, coverArtID: playlist.coverArt, size: 84, symbol: "music.note.list")
                        VStack(alignment: .leading, spacing: 6) {
                            Text(AudioDisplayText.simplified(playlist.name))
                                .font(TVType.body.weight(.semibold))
                                .lineLimit(1)
                            Text([
                                playlist.songCount.map { "\($0) 首" },
                                playlist.duration.map { clockText(Double($0)) }
                            ].compactMap { $0 }.joined(separator: " · "))
                                .font(TVType.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(18)
                }
                .buttonStyle(TVTileStyle())
                .accessibilityIdentifier("tv.navidrome.playlist." + playlist.id)
            }
        }
        .focusSection()
    }

    private var searchContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 16) {
                TextField("搜索曲目、专辑或艺术家", text: $store.searchQuery)
                    .submitLabel(.search)
                    .onSubmit { Task { await store.runSearch() } }
                Button {
                    Task { await store.runSearch() }
                } label: {
                    Label(store.isSearching ? "搜索中…" : "搜索", systemImage: "magnifyingglass")
                        .font(TVType.body.weight(.semibold))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                }
                .buttonStyle(TVTileStyle())
            }

            if let result = store.searchResult {
                if !result.songs.isEmpty {
                    Text("单曲（\(result.songs.count)）").font(TVType.section)
                    ForEach(result.songs) { song in
                        Button {
                            handleSongSelect(song, in: result.songs)
                        } label: {
                            HStack(spacing: 18) {
                                TVSubsonicCoverImage(store: store, coverArtID: song.coverArt, size: 64)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(AudioDisplayText.simplified(song.title))
                                        .font(TVType.body.weight(.medium))
                                        .lineLimit(1)
                                    Text([AudioDisplayText.simplified(song.displayArtist), song.formatBadgeText]
                                        .compactMap { $0 }
                                        .joined(separator: " · "))
                                        .font(TVType.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if let duration = song.duration, duration > 0 {
                                    Text(clockText(Double(duration)))
                                        .font(TVType.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(18)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
                if !result.albums.isEmpty {
                    Text("专辑（\(result.albums.count)）").font(TVType.section)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 270, maximum: 340), spacing: 20)], spacing: 20) {
                        ForEach(result.albums) { album in
                            NavigationLink {
                                TVNavidromeAlbumView(store: store, album: album) { song, songs in
                                    handleSongSelect(song, in: songs)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 10) {
                                    TVSubsonicCoverImage(store: store, coverArtID: album.coverArt, size: 180)
                                    Text(AudioDisplayText.simplified(album.name)).font(TVType.body.weight(.semibold)).lineLimit(1)
                                    if let artist = album.artist {
                                        Text(AudioDisplayText.simplified(artist)).font(TVType.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }
                                .padding(16)
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }
                }
            }
        }
    }

    private func handleSongSelect(_ song: SubsonicSong, in list: [SubsonicSong], keepCollectionScoped: Bool = false) {
        if let seconds = store.savedResumeSeconds(for: song) {
            resumePrompt = PendingSongResume(song: song, list: list, seconds: seconds, keepCollectionScoped: keepCollectionScoped)
        } else {
            launchPlayback(store.buildPlayback(from: list, selected: song, fromBeginning: false, keepCollectionScoped: keepCollectionScoped))
        }
    }

    private func launchPlayback(_ target: TVNavidromePlaybackSheet?) {
        let tapNs = DispatchTime.now().uptimeNanoseconds
        guard let target else { return }
        if let audioHost {
            audioHost.open(
                requests: target.requests,
                startingIndex: target.startingIndex,
                initialRepeatMode: target.repeatMode,
                initialShuffleEnabled: target.shuffleEnabled,
                sourceTitle: store.session?.displayServerType ?? "Navidrome",
                launchOrigin: "navidrome",
                tapUptimeNs: tapNs,
                onQueueChange: { updated in
                    store.handleQueueChanged(updated)
                }
            )
        } else {
            playback = target
        }
    }

    private func clockText(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}

private func tvNavidromeDurationText(_ duration: Int?) -> String {
    guard let duration, duration > 0 else { return "—" }
    let h = duration / 3600
    let m = (duration % 3600) / 60
    let s = duration % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
}

private struct TVNavidromeAlbumView: View {
    @ObservedObject var store: TVNavidromeStore
    let album: SubsonicAlbum
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    private enum Focus: Hashable { case playAll, track(Int) }
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    @FocusState private var focused: Focus?
    @State private var selectedFocus: Focus?
    @State private var focusRestoreTask: Task<Void, Never>?
    @State private var activeSourceSongID: String?
    @State private var songs: [SubsonicSong] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        TVAlbumDetailSplitContainer(
            title: AudioDisplayText.display(album.name),
            titleIdentifier: "tv.navidrome.album.title",
            metadataItems: [
                album.artist.map(AudioDisplayText.display),
                album.year.map(String.init),
                songs.isEmpty ? nil : "\(songs.count) 首曲目"
            ].compactMap { $0 },
            tracksHeader: songs.isEmpty ? "曲目列表（按原序）" : "曲目列表（\(songs.count) 首 · 按原序）",
            isLoading: isLoading,
            errorMessage: errorMessage,
            emptyText: "没有曲目",
            isEmpty: songs.isEmpty,
            cover: {
                TVSubsonicCoverImage(store: store, coverArtID: album.coverArt, size: 380)
            },
            playAll: {
                if let first = songs.first {
                    Button {
                        selectedFocus = .playAll
                        onSelect(first, songs)
                    } label: {
                        Label("全部播放", systemImage: "play.fill")
                    }
                    .buttonStyle(TVSpotlightPrimaryButtonStyle())
                    .focused($focused, equals: .playAll)
                    .onMoveCommand { direction in
                        if direction == .right, !songs.isEmpty {
                            focused = .track(0)
                        }
                    }
                    .accessibilityIdentifier("tv.navidrome.album.playAll")
                }
            },
            trackRows: {
                ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                    let hasFocus = focused == .track(index)
                    let isPlayingThisTrack = activeSourceSongID == song.id
                    Button {
                        selectedFocus = .track(index)
                        onSelect(song, songs)
                    } label: {
                        TVAlbumTrackRowContent(
                            trackNumber: song.track ?? (index + 1),
                            title: AudioDisplayText.display(song.title),
                            subtitle: [AudioDisplayText.display(song.displayArtist), song.formatBadgeText]
                                .compactMap { $0 }
                                .joined(separator: " · "),
                            durationText: tvNavidromeDurationText(song.duration),
                            isCurrentlyPlaying: isPlayingThisTrack,
                            isFavorite: song.starred != nil
                        )
                    }
                    .buttonStyle(TVAlbumTrackRowStyle(focused: hasFocus, isCurrentlyPlaying: isPlayingThisTrack))
                    .focused($focused, equals: .track(index))
                    .onMoveCommand { direction in
                        if direction == .left {
                            focused = .playAll
                        }
                    }
                    .accessibilityIdentifier("tv.navidrome.track.\(index)")
                }
            }
        )
        .background {
            TVAudioHostObserver(
                onActiveSongChange: { activeSourceSongID = $0 },
                onDismiss: restoreSelectedFocus
            )
        }
        .tvPageTheme(continuousCanvas: true)
        .defaultFocus($focused, selectedFocus ?? .playAll)
        .task(id: album.id) {
            isLoading = true
            errorMessage = nil
            do {
                songs = try await store.albumDetail(id: album.id).songs
                if focused == nil, selectedFocus == nil, !songs.isEmpty {
                    await Task.yield()
                    focused = .playAll
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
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

private struct TVNavidromeArtistView: View {
    @ObservedObject var store: TVNavidromeStore
    let artist: SubsonicArtist
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    private var stacked = TVActiveStackedTheme()
    @FocusState private var focusedAlbumID: String?
    @State private var rememberedAlbumID: String?
    @State private var albums: [SubsonicAlbum] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if stacked.isActive {
                    HStack(alignment: .top, spacing: TVLayout.gap) {
                        VStack(alignment: .leading, spacing: 20) {
                            TVSubsonicCoverImage(
                                store: store,
                                coverArtID: artist.coverArt ?? albums.first?.coverArt,
                                size: 360,
                                symbol: "person.wave.2"
                            )
                            Text(AudioDisplayText.simplified(artist.name))
                                .font(.system(size: 44, weight: .regular))
                                .lineLimit(2)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("tv.navidrome.artist.title")
                            Text(isLoading ? "正在加载专辑…" : "共 \(albums.count) 张专辑")
                                .font(TVType.caption)
                                .foregroundStyle(TVTheme.note)
                                .accessibilityIdentifier("tv.navidrome.artist.count")
                        }
                        .frame(width: 420, alignment: .topLeading)
                        .accessibilityIdentifier("tv.navidrome.artist.stacked.summary")

                        VStack(alignment: .leading, spacing: 14) {
                            Text(isLoading ? "专辑列表" : "专辑列表（\(albums.count)）")
                                .font(TVType.caption.weight(.semibold))
                                .foregroundStyle(TVTheme.note)
                                .accessibilityAddTraits(.isHeader)
                            if isLoading {
                                ProgressView("正在加载专辑…")
                            } else if let errorMessage {
                                Text(errorMessage).foregroundStyle(.orange)
                            } else if albums.isEmpty {
                                Text("暂无专辑").foregroundStyle(TVTheme.note)
                            } else {
                                VStack(spacing: 2) {
                                    ForEach(albums) { album in
                                        NavigationLink {
                                            TVNavidromeAlbumView(store: store, album: album, onSelect: onSelect)
                                        } label: {
                                            HStack(spacing: 18) {
                                                TVSubsonicCoverImage(store: store, coverArtID: album.coverArt, size: 74)
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(AudioDisplayText.simplified(album.name))
                                                        .font(TVType.body.weight(.medium))
                                                        .lineLimit(1)
                                                    if let sub = albumMetadata(album) {
                                                        Text(sub)
                                                            .font(TVType.caption)
                                                            .foregroundStyle(TVTheme.note)
                                                            .lineLimit(1)
                                                    }
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right").foregroundStyle(TVTheme.note)
                                            }
                                            .padding(.horizontal, 20)
                                            .padding(.vertical, 14)
                                        }
                                        .buttonStyle(TVStackedRowStyle())
                                        .focused($focusedAlbumID, equals: album.id)
                                        .simultaneousGesture(TapGesture().onEnded { rememberedAlbumID = album.id })
                                        .accessibilityIdentifier("tv.navidrome.artist.album." + album.id)
                                    }
                                }
                                .tvStackedGroupSurface()
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .focusSection()
                    }
                } else {
                    TVPageHeading(title: AudioDisplayText.simplified(artist.name), subtitle: "专辑列表")
                        .accessibilityIdentifier("tv.navidrome.artist.title")
                    if isLoading {
                        ProgressView("正在加载专辑…")
                    } else if let errorMessage {
                        Text(errorMessage).foregroundStyle(.orange)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 270, maximum: 340), spacing: 24)], spacing: 24) {
                            ForEach(albums) { album in
                                NavigationLink {
                                    TVNavidromeAlbumView(store: store, album: album, onSelect: onSelect)
                                } label: {
                                    VStack(alignment: .leading, spacing: 12) {
                                        TVSubsonicCoverImage(store: store, coverArtID: album.coverArt, size: 220)
                                        Text(AudioDisplayText.simplified(album.name)).font(TVType.body.weight(.semibold)).lineLimit(1)
                                        if let year = album.year {
                                            Text(String(year)).font(TVType.caption).foregroundStyle(TVTheme.note)
                                        }
                                    }
                                    .padding(18)
                                }
                                .buttonStyle(TVTileStyle())
                                .focused($focusedAlbumID, equals: album.id)
                                .simultaneousGesture(TapGesture().onEnded { rememberedAlbumID = album.id })
                                .accessibilityIdentifier("tv.navidrome.artist.album." + album.id)
                            }
                        }
                    }
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .onChange(of: focusedAlbumID) { id in
            if let id { rememberedAlbumID = id }
        }
        .onAppear {
            if let rememberedAlbumID, albums.contains(where: { $0.id == rememberedAlbumID }) {
                focusedAlbumID = rememberedAlbumID
            }
        }
        .task(id: artist.id) {
            isLoading = true
            errorMessage = nil
            do {
                albums = try await store.artistDetail(id: artist.id).albums
                if focusedAlbumID == nil, let first = albums.first {
                    await Task.yield()
                    focusedAlbumID = rememberedAlbumID ?? first.id
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    private func albumMetadata(_ album: SubsonicAlbum) -> String? {
        let text = [album.year.map(String.init), album.songCount.map { "\($0) 首" }]
            .compactMap { $0 }
            .joined(separator: " · ")
        return text.isEmpty ? nil : text
    }
}

private struct TVNavidromePlaylistView: View {
    @ObservedObject var store: TVNavidromeStore
    let playlist: SubsonicPlaylist
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    private enum Focus: Hashable { case playAll, track(Int) }
    @Environment(\.tvAudioPlaybackHost) private var audioHost
    @FocusState private var focused: Focus?
    @State private var selectedFocus: Focus?
    @State private var focusRestoreTask: Task<Void, Never>?
    @State private var activeSourceSongID: String?
    @State private var detailPlaylist: SubsonicPlaylist?
    @State private var songs: [SubsonicSong] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        let resolvedPlaylist = detailPlaylist ?? playlist
        let totalDuration = songs.compactMap(\.duration).reduce(0, +)
        let coverArtID = resolvedPlaylist.coverArt ?? songs.compactMap(\.coverArt).first
        let metadata = [
            songs.isEmpty ? resolvedPlaylist.songCount.map { "\($0) 首曲目" } : "\(songs.count) 首曲目",
            totalDuration > 0 ? tvNavidromeDurationText(totalDuration) : resolvedPlaylist.duration.map { tvNavidromeDurationText($0) }
        ].compactMap { $0 }

        TVAlbumDetailSplitContainer(
            title: AudioDisplayText.simplified(resolvedPlaylist.name),
            titleIdentifier: "tv.navidrome.playlist.title",
            metadataItems: metadata,
            tracksHeader: songs.isEmpty ? "曲目列表（按原序）" : "曲目列表（\(songs.count) 首 · 按原序）",
            isLoading: isLoading,
            errorMessage: errorMessage,
            emptyText: "歌单暂无曲目",
            isEmpty: songs.isEmpty,
            cover: {
                TVSubsonicCoverImage(store: store, coverArtID: coverArtID, size: 380, symbol: "music.note.list")
            },
            playAll: {
                if let first = songs.first {
                    Button {
                        selectedFocus = .playAll
                        onSelect(first, songs)
                    } label: {
                        Label("全部播放", systemImage: "play.fill")
                    }
                    .buttonStyle(TVSpotlightPrimaryButtonStyle())
                    .focused($focused, equals: .playAll)
                    .onMoveCommand { direction in
                        if direction == .right, !songs.isEmpty {
                            focused = .track(0)
                        }
                    }
                    .accessibilityIdentifier("tv.navidrome.playlist.playAll")
                }
            },
            trackRows: {
                ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                    let hasFocus = focused == .track(index)
                    let isPlayingThisTrack = activeSourceSongID == song.id
                    Button {
                        selectedFocus = .track(index)
                        onSelect(song, songs)
                    } label: {
                        TVAlbumTrackRowContent(
                            trackNumber: index + 1,
                            title: AudioDisplayText.display(song.title),
                            subtitle: [AudioDisplayText.display(song.displayArtist), song.formatBadgeText]
                                .compactMap { $0 }
                                .joined(separator: " · "),
                            durationText: tvNavidromeDurationText(song.duration),
                            isCurrentlyPlaying: isPlayingThisTrack,
                            isFavorite: song.starred != nil
                        )
                    }
                    .buttonStyle(TVAlbumTrackRowStyle(focused: hasFocus, isCurrentlyPlaying: isPlayingThisTrack))
                    .focused($focused, equals: .track(index))
                    .onMoveCommand { direction in
                        if direction == .left {
                            focused = .playAll
                        }
                    }
                    .accessibilityIdentifier("tv.navidrome.track.\(index)")
                }
            }
        )
        .background {
            TVAudioHostObserver(
                onActiveSongChange: { activeSourceSongID = $0 },
                onDismiss: restoreSelectedFocus
            )
        }
        .tvPageTheme(continuousCanvas: true)
        .defaultFocus($focused, selectedFocus ?? .playAll)
        .task(id: playlist.id) {
            isLoading = true
            errorMessage = nil
            do {
                let result = try await store.playlistDetail(id: playlist.id)
                detailPlaylist = result.playlist
                songs = result.songs
                if focused == nil, selectedFocus == nil, !songs.isEmpty {
                    await Task.yield()
                    focused = .playAll
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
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

private struct TVNavidromeSongList: View {
    @ObservedObject var store: TVNavidromeStore
    let songs: [SubsonicSong]
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    var body: some View {
        LazyVStack(spacing: 12) { trackButtons }
    }

    private var trackButtons: some View {
        ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
            Button {
                onSelect(song, songs)
            } label: {
                HStack(spacing: 18) {
                    Text(String(format: "%02d", index + 1))
                        .font(.system(size: 22, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                    TVSubsonicCoverImage(store: store, coverArtID: song.coverArt, size: 58)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(AudioDisplayText.display(song.title))
                            .font(TVType.body.weight(.medium))
                            .lineLimit(1)
                        Text([AudioDisplayText.display(song.displayArtist), song.formatBadgeText]
                            .compactMap { $0 }
                            .joined(separator: " · "))
                            .font(TVType.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let duration = song.duration, duration > 0 {
                        let h = duration / 3600
                        let m = (duration % 3600) / 60
                        let s = duration % 60
                        Text(h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s))
                            .font(TVType.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 14)
            }
            .buttonStyle(TVTileStyle())
            .accessibilityIdentifier("tv.navidrome.track.\(index)")
        }
    }
}

private struct TVSubsonicCoverImage: View {
    @ObservedObject var store: TVNavidromeStore
    let coverArtID: String?
    let size: CGFloat
    var symbol: String = "music.note"

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    TVTheme.surface
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.34, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.16, style: .continuous))
        .task(id: coverArtID) {
            image = await store.coverArtwork(coverArtID: coverArtID)
        }
    }
}


#if DEBUG
struct TVOfflineNavidromeAlbumScene: View {
    @StateObject private var store = TVNavidromeStore(initialServer: nil)
    private enum Focus: Hashable { case playAll, track(Int) }
    @FocusState private var focused: Focus?
    @State private var selection: String?
    @State private var activeSongID: String?
    private let songs: [SubsonicSong] = {
        let count = ProcessInfo.processInfo.arguments.contains("--offline-long-album") ? 14 : 5
        return (1...count).map { (index: Int) in
            let title = (count > 5 && index == 12)
                ? "合成超长标题曲目验证单行截断与右侧时长及在播徽标绝不重叠第十二首"
                : "合成曲目 \(index)"
            return SubsonicSong(id: "fixture-\(index)", title: title, artist: "合成歌手",
                                track: index, suffix: "flac", duration: 188, bitRate: 900)
        }
    }()

    var body: some View {
        TVAlbumDetailSplitContainer(
            title: "合成 Navidrome 专辑",
            titleIdentifier: "tv.navidrome.album.title",
            metadataItems: ["合成歌手", "\(songs.count) 首曲目"],
            tracksHeader: "曲目列表（\(songs.count) 首 · 按原序）",
            isLoading: false,
            errorMessage: nil,
            emptyText: "没有曲目",
            isEmpty: songs.isEmpty,
            cover: {
                TVSubsonicCoverImage(store: store, coverArtID: nil, size: 380)
            },
            playAll: {
                if let first = songs.first {
                    Button {
                        activeSongID = first.id
                        selection = "\(first.title) · \(songs.count) 首"
                    } label: {
                        Label("全部播放", systemImage: "play.fill")
                    }
                    .buttonStyle(TVSpotlightPrimaryButtonStyle())
                    .focused($focused, equals: .playAll)
                    .onMoveCommand { direction in
                        if direction == .right, !songs.isEmpty {
                            focused = .track(0)
                        }
                    }
                    .accessibilityIdentifier("tv.navidrome.album.playAll")
                }
            },
            trackRows: {
                ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                    let hasFocus = focused == .track(index)
                    let isPlayingThisTrack = activeSongID == song.id
                    Button {
                        activeSongID = song.id
                        selection = "\(song.title) · \(songs.count) 首"
                    } label: {
                        TVAlbumTrackRowContent(
                            trackNumber: song.track ?? (index + 1),
                            title: AudioDisplayText.display(song.title),
                            subtitle: [AudioDisplayText.display(song.displayArtist), song.formatBadgeText]
                                .compactMap { $0 }
                                .joined(separator: " · "),
                            durationText: "03:08",
                            isCurrentlyPlaying: isPlayingThisTrack,
                            isFavorite: false
                        )
                    }
                    .buttonStyle(TVAlbumTrackRowStyle(focused: hasFocus, isCurrentlyPlaying: isPlayingThisTrack))
                    .focused($focused, equals: .track(index))
                    .accessibilityIdentifier("tv.navidrome.track.\(index)")
                }
            }
        )
        .overlay(alignment: .topTrailing) {
            if let selection {
                Text(selection)
                    .font(TVType.caption)
                    .padding(.top, 24)
                    .padding(.trailing, 48)
                    .accessibilityIdentifier("tv.navidrome.offline.selection")
            }
        }
        .tvPageTheme(continuousCanvas: true)
        .defaultFocus($focused, .playAll)
    }
}

struct TVOfflineNavidromeCollectionsScene: View {
    private static let server = URL(string: "http://127.0.0.1:1/navidrome")!

    var body: some View {
        NavigationStack {
            TVNavidromeEntry(
                initialServer: Self.server,
                makeClient: { url in
                    try SubsonicClient(endpoint: url, transport: Self.offlineTransport, saltProvider: { "s1" })
                },
                loadSavedSession: { url in
                    SubsonicSession(endpoint: url, username: "alice", password: "pw", serverType: "navidrome")
                }
            )
        }
        .preferredColorScheme(.dark)
    }

    @Sendable
    private static func offlineTransport(_ request: URLRequest, _: Int) async throws -> PublicMediaServiceResponse {
        let path = request.url?.path ?? ""
        let body: String
        if path.hasSuffix("rest/ping.view") {
            body = #"{"subsonic-response":{"status":"ok","type":"navidrome","serverVersion":"0.52.0","openSubsonic":true}}"#
        } else if path.hasSuffix("rest/getAlbumList2.view") {
            body = #"{"subsonic-response":{"status":"ok","albumList2":{"album":[{"id":"al-1","name":"合成专辑 A","artist":"合成歌手 1","songCount":2,"year":2024}]}}}"#
        } else if path.hasSuffix("rest/getArtists.view") {
            body = #"{"subsonic-response":{"status":"ok","artists":{"index":[{"name":"H","artist":[{"id":"ar-1","name":"合成歌手 1","albumCount":2}]}]}}}"#
        } else if path.hasSuffix("rest/getArtist.view") {
            body = #"{"subsonic-response":{"status":"ok","artist":{"id":"ar-1","name":"合成歌手 1","albumCount":2,"album":[{"id":"al-1","name":"合成专辑 A","artist":"合成歌手 1","songCount":2,"year":2024},{"id":"al-2","name":"合成专辑 B","artist":"合成歌手 1","songCount":1,"year":2025}]}}}"#
        } else if path.hasSuffix("rest/getAlbum.view") {
            body = #"{"subsonic-response":{"status":"ok","album":{"id":"al-2","name":"合成专辑 B","artist":"合成歌手 1","songCount":1,"song":[{"id":"s-b1","title":"专辑 B 第一首","artist":"合成歌手 1","album":"合成专辑 B","track":1,"duration":185,"suffix":"flac"}]}}}"#
        } else if path.hasSuffix("rest/getPlaylists.view") {
            body = #"{"subsonic-response":{"status":"ok","playlists":{"playlist":[{"id":"pl-1","name":"合成歌单 A","owner":"alice","songCount":2,"duration":375}]}}}"#
        } else if path.hasSuffix("rest/getPlaylist.view") {
            body = #"{"subsonic-response":{"status":"ok","playlist":{"id":"pl-1","name":"合成歌单 A","owner":"alice","songCount":2,"duration":375,"entry":[{"id":"s-1","title":"歌单第一首","artist":"合成歌手 1","album":"合成专辑 A","track":1,"duration":180,"suffix":"flac"},{"id":"s-2","title":"歌单第二首","artist":"合成歌手 1","album":"合成专辑 A","track":2,"duration":195,"suffix":"flac"}]}}}"#
        } else if path.hasSuffix("rest/getSong.view") {
            body = #"{"subsonic-response":{"status":"ok","song":{"id":"s-1","title":"歌单第一首","artist":"合成歌手 1","album":"合成专辑 A","track":1,"duration":180,"suffix":"flac"}}}"#
        } else if path.hasSuffix("rest/getRandomSongs.view") {
            body = #"{"subsonic-response":{"status":"ok","randomSongs":{"song":[]}}}"#
        } else if path.hasSuffix("rest/getStarred2.view") {
            body = #"{"subsonic-response":{"status":"ok","starred2":{"song":[]}}}"#
        } else {
            body = #"{"subsonic-response":{"status":"ok"}}"#
        }
        return PublicMediaServiceResponse(statusCode: 200, data: Data(body.utf8))
    }
}
#endif
