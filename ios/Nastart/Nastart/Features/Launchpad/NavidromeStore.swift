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
    @Published private(set) var artists: [SubsonicArtist] = []
    @Published private(set) var playlists: [SubsonicPlaylist] = []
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
    private let defaults: UserDefaults
    private var knownSongs: [String: SubsonicSong] = [:]
    private var coverArtCache: [String: UIImage] = [:]

    private static let transcodeModeDefaultsKey = "navidrome.playback.transcodeMode"

    init(
        title: String,
        endpoint: URL,
        allowsSelfSignedCertificates: Bool = false,
        dsmSession: DSMSession? = nil,
        keychain: KeychainStore = .shared,
        resumeStore: LocalPlaybackResumeStore = .shared,
        defaults: UserDefaults = .standard
    ) {
        self.title = title
        self.endpoint = endpoint
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.dsmSession = dsmSession
        self.keychain = keychain
        self.resumeStore = resumeStore
        self.defaults = defaults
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
        try SubsonicClient(endpoint: endpoint, certificate: pinnedCertificateData)
    }

    func restore() async {
        guard session == nil else { return }
        if let saved = try? keychain.loadSubsonicSession(endpoint: endpoint) {
            session = saved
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
            try keychain.saveSubsonicSession(authenticated)
            session = authenticated
            restorableSnapshot = SubsonicMusicQueueStore.load(
                endpoint: endpoint,
                username: authenticated.username,
                from: defaults
            )
            registerKnownSongs(restorableSnapshot?.songs ?? [])
            await loadOverview()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() {
        try? keychain.clearSubsonicSession(endpoint: endpoint)
        session = nil
        albums = []
        hasMoreAlbums = false
        artists = []
        playlists = []
        searchResult = nil
        restorableSnapshot = nil
        knownSongs.removeAll()
        coverArtCache.removeAll()
        errorMessage = nil
    }

    func loadOverview() async {
        guard let session else { return }
        isLoadingLibrary = true
        errorMessage = nil
        defer { isLoadingLibrary = false }

        do {
            let pageSize = 100
            let client = try makeClient()
            async let albumsTask = client.albums(session, type: albumSort, size: pageSize, offset: 0)
            async let artistsTask = client.artists(session)
            async let playlistsTask = client.playlists(session)
            let (fetchedAlbums, fetchedArtists, fetchedPlaylists) = try await (albumsTask, artistsTask, playlistsTask)
            albums = fetchedAlbums
            hasMoreAlbums = fetchedAlbums.count >= pageSize
            artists = fetchedArtists
            playlists = fetchedPlaylists
        } catch let subsonic as SubsonicError {
            if case .unauthorized = subsonic {
                errorMessage = subsonic.localizedDescription
            } else {
                errorMessage = subsonic.localizedDescription
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadAlbums(type: SubsonicAlbumListType) async {
        albumSort = type
        guard let session else { return }
        isLoadingLibrary = true
        errorMessage = nil
        defer { isLoadingLibrary = false }

        do {
            let pageSize = 100
            let client = try makeClient()
            let fetched = try await client.albums(session, type: type, size: pageSize, offset: 0)
            albums = fetched
            hasMoreAlbums = fetched.count >= pageSize
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreAlbums() async {
        guard let session, hasMoreAlbums, !isLoadingMoreAlbums else { return }
        isLoadingMoreAlbums = true
        defer { isLoadingMoreAlbums = false }
        let pageSize = 100
        do {
            let client = try makeClient()
            let next = try await client.albums(session, type: albumSort, size: pageSize, offset: albums.count)
            var seen = Set(albums.map(\.id))
            let added = next.filter { seen.insert($0.id).inserted }
            albums.append(contentsOf: added)
            hasMoreAlbums = next.count >= pageSize && !added.isEmpty
        } catch {
            errorMessage = error.localizedDescription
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
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let session else {
            searchResult = nil
            return
        }
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }

        do {
            let client = try makeClient()
            let result = try await client.search(session, query: trimmed)
            registerKnownSongs(result.songs)
            searchResult = result
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func coverArtwork(for coverArtID: String?) async -> UIImage? {
        guard let cleanID = coverArtID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !cleanID.isEmpty,
              let session,
              let client = try? makeClient() else {
            return nil
        }
        if let cached = coverArtCache[cleanID] {
            return cached
        }
        guard let data = try? await client.fetchCoverArt(session, coverArtID: cleanID, size: 600),
              let image = UIImage(data: data) else {
            return nil
        }
        if coverArtCache.count > 120 {
            coverArtCache.removeAll()
        }
        coverArtCache[cleanID] = image
        return image
    }

    func savedResumeSeconds(for song: SubsonicSong) -> Double? {
        guard let session else { return nil }
        let key = resumeKey(for: song, session: session)
        guard let entry = resumeStore.entry(for: key), entry.positionSeconds >= 3 else {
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
        playFromBeginning: Bool
    ) -> (queue: MediaPlaybackQueue, initial: PreparedFolderPlayback)? {
        guard let session, let client = try? makeClient() else { return nil }
        registerKnownSongs(songs)
        let selectedIndex = songs.firstIndex(where: { $0.id == selected.id }) ?? 0
        let requests = buildRequests(from: songs, client: client, session: session, selectedID: selected.id, playFromBeginning: playFromBeginning)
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

    func attachPersistence(to playbackSession: FolderPlaybackSession) {
        saveSnapshot(from: playbackSession.queue)
        playbackSession.onQueueChange = { [weak self] updatedQueue in
            Task { @MainActor [weak self] in
                self?.saveSnapshot(from: updatedQueue)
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
        }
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

        return songs.compactMap { song in
            guard let streamURL = try? client.streamURL(session, songID: song.id, mode: mode) else { return nil }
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
            let timeline = song.id == selectedID
                ? resumeStore.initialTimeline(for: key, playsFromBeginning: playFromBeginning)
                : (initialPosition: Double?(nil), durationSeconds: songDuration)
            let artworkURL = song.coverArt.flatMap { try? client.coverArtURL(session, coverArtID: $0, size: 800) }
            let baseTitle = AudioDisplayText.simplified(song.title)
            let artistPrefix = song.artist.map { AudioDisplayText.simplified($0) + " - " } ?? ""
            return MediaPlaybackRequest(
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
                localResumeKey: key,
                sourceTrackID: song.id
            )
        }
    }
}
