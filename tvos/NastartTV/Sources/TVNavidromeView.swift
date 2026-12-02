import NetworkMedia
import SwiftUI
import UIKit

enum TVNavidromeTab: String, CaseIterable, Identifiable {
    case albums
    case artists
    case playlists
    case search

    var id: String { rawValue }

    var title: String {
        switch self {
        case .albums: return "专辑"
        case .artists: return "艺术家"
        case .playlists: return "播放列表"
        case .search: return "搜索"
        }
    }
}

private struct TVNavidromePlaybackSheet: Identifiable {
    let id = UUID()
    let requests: [TVAudioTrackRequest]
    let startingIndex: Int
    let repeatMode: RepeatMode
    let shuffleEnabled: Bool
}

@MainActor
private final class TVNavidromeStore: ObservableObject {
    @Published private(set) var session: SubsonicSession?
    @Published private(set) var isAuthorizing = false
    @Published private(set) var isLoading = false
    @Published private(set) var isSearching = false
    @Published private(set) var errorMessage: String?
    @Published var tab: TVNavidromeTab = .albums
    @Published var albumSort: SubsonicAlbumListType = .newest
    @Published var searchQuery = ""
    @Published private(set) var albums: [SubsonicAlbum] = []
    @Published private(set) var artists: [SubsonicArtist] = []
    @Published private(set) var playlists: [SubsonicPlaylist] = []
    @Published private(set) var searchResult: SubsonicSearchResult?
    @Published private(set) var restorableSnapshot: SubsonicMusicQueueSnapshot?
    @Published var transcodeMode: SubsonicTranscodeMode {
        didSet {
            UserDefaults.standard.set(transcodeMode.rawValue, forKey: Self.transcodeDefaultsKey)
        }
    }

    let initialServer: URL?
    private var knownSongs: [String: SubsonicSong] = [:]
    private var coverCache: [String: UIImage] = [:]

    private static let transcodeDefaultsKey = "navidrome.playback.transcodeMode"

    init(initialServer: URL? = nil) {
        self.initialServer = initialServer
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
        guard session == nil, let endpoint = initialServer else { return }
        if let saved = TVAccountVault.loadSubsonicSession(endpoint: endpoint) {
            session = saved
            restorableSnapshot = SubsonicMusicQueueStore.load(endpoint: saved.endpoint, username: saved.username)
            registerSongs(restorableSnapshot?.songs ?? [])
            await loadOverview()
        }
    }

    func signIn(server: String, username: String, password: String) async {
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
            let client = try SubsonicClient(endpoint: url)
            let authenticated = try await client.ping(username: username, password: password)
            try TVAccountVault.saveSubsonicSession(authenticated)
            session = authenticated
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
        session = nil
        albums = []
        artists = []
        playlists = []
        searchResult = nil
        restorableSnapshot = nil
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
            let client = try SubsonicClient(endpoint: session.endpoint)
            async let albumsTask = client.albums(session, type: albumSort, size: 60, offset: 0)
            async let artistsTask = client.artists(session)
            async let playlistsTask = client.playlists(session)
            let (fetchedAlbums, fetchedArtists, fetchedPlaylists) = try await (albumsTask, artistsTask, playlistsTask)
            albums = fetchedAlbums
            artists = fetchedArtists
            playlists = fetchedPlaylists
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadAlbums(sort: SubsonicAlbumListType) async {
        albumSort = sort
        guard let session else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            albums = try await SubsonicClient(endpoint: session.endpoint).albums(session, type: sort, size: 60, offset: 0)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func albumDetail(id: String) async throws -> (album: SubsonicAlbum, songs: [SubsonicSong]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        let detail = try await SubsonicClient(endpoint: session.endpoint).album(session, id: id)
        registerSongs(detail.songs)
        return detail
    }

    func artistDetail(id: String) async throws -> (artist: SubsonicArtist, albums: [SubsonicAlbum]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        return try await SubsonicClient(endpoint: session.endpoint).artist(session, id: id)
    }

    func playlistDetail(id: String) async throws -> (playlist: SubsonicPlaylist, songs: [SubsonicSong]) {
        guard let session else { throw SubsonicError.invalidCredentials }
        let detail = try await SubsonicClient(endpoint: session.endpoint).playlist(session, id: id)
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
            let result = try await SubsonicClient(endpoint: session.endpoint).search(session, query: trimmed)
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
        guard let client = try? SubsonicClient(endpoint: session.endpoint),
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
        ) else {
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
        fromBeginning: Bool
    ) -> TVNavidromePlaybackSheet? {
        guard let session, let client = try? SubsonicClient(endpoint: session.endpoint) else { return nil }
        registerSongs(list)
        let startingIndex = list.firstIndex(where: { $0.id == selected.id }) ?? 0
        let requests = buildTrackRequests(
            from: list,
            client: client,
            session: session,
            selectedID: selected.id,
            fromBeginning: fromBeginning
        )
        guard !requests.isEmpty, requests.indices.contains(startingIndex) else { return nil }
        let sheet = TVNavidromePlaybackSheet(
            requests: requests,
            startingIndex: startingIndex,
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
            let timeline = song.id == selectedID
                ? TVAudioFolderQueueBuilder.savedResumeTimeline(
                    for: key,
                    playsFromBeginning: fromBeginning,
                    resumeStore: .shared
                )
                : nil
            let artworkURL = song.coverArt.flatMap { try? client.coverArtURL(session, coverArtID: $0, size: 800) }
            let baseTitle = AudioDisplayText.simplified(song.title)
            let artistPrefix = song.artist.map { AudioDisplayText.simplified($0) + " - " } ?? ""
            return TVAudioTrackRequest(
                title: artistPrefix + baseTitle + "." + ext,
                url: streamURL,
                fileExtension: ext,
                path: song.path ?? song.id,
                resumeKey: key,
                subtitleLyricsURL: nil,
                artworkURL: artworkURL,
                durationSeconds: timeline?.duration ?? songDuration,
                byteLength: song.size,
                allowsSelfSignedCertificates: true,
                initialPosition: timeline?.position ?? 0,
                sourceSongID: song.id
            )
        }
    }
}

struct TVNavidromeEntry: View {
    @EnvironmentObject private var state: TVAppState
    @StateObject private var store: TVNavidromeStore
    @State private var serverInput = ""
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var playback: TVNavidromePlaybackSheet?
    @State private var resumePrompt: PendingSongResume?

    private struct PendingSongResume: Identifiable {
        let id = UUID()
        let song: SubsonicSong
        let list: [SubsonicSong]
        let seconds: Double
    }

    init(initialServer: URL? = nil) {
        _store = StateObject(wrappedValue: TVNavidromeStore(initialServer: initialServer))
    }

    private var dsmClient: TVDSMClient? {
        state.nasAccount.map { TVDSMClient(account: $0) }
    }

    var body: some View {
        Group {
            if let session = store.session {
                libraryPage(session: session)
            } else {
                connectPage
            }
        }
        .tvPageTheme()
        .task {
            if serverInput.isEmpty {
                if let initial = store.initialServer {
                    serverInput = initial.absoluteString
                } else if let host = state.nasAccount?.server.host {
                    serverInput = "http://\(host):4533"
                }
            }
            await store.restoreIfAvailable()
        }
        .fullScreenCover(item: $playback) { target in
            TVAudioPlayerView(
                requests: target.requests,
                startingIndex: target.startingIndex,
                client: dsmClient,
                initialRepeatMode: target.repeatMode,
                initialShuffleEnabled: target.shuffleEnabled,
                onQueueChange: { updated in
                    store.handleQueueChanged(updated)
                }
            )
        }
        .confirmationDialog(
            resumePrompt.map { "继续播放《\(AudioDisplayText.simplified($0.song.title))》？" } ?? "",
            isPresented: Binding(
                get: { resumePrompt != nil },
                set: { if !$0 { resumePrompt = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pending = resumePrompt {
                Button("从 \(clockText(pending.seconds)) 继续") {
                    playback = store.buildPlayback(from: pending.list, selected: pending.song, fromBeginning: false)
                }
                Button("从头播放") {
                    playback = store.buildPlayback(from: pending.list, selected: pending.song, fromBeginning: true)
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private var connectPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                TVPageHeading(
                    title: "Navidrome / Subsonic",
                    subtitle: "接入你的音乐库，使用加盐令牌登录并支持大屏无损直连与断点队列续播"
                )

                VStack(alignment: .leading, spacing: 18) {
                    Text("连接配置").font(TVType.section)
                    TextField("服务地址（如 http://nas.local:4533）", text: $serverInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("用户名", text: $usernameInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("密码", text: $passwordInput)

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
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(alignment: .bottom, spacing: 24) {
                    TVPageHeading(
                        title: session.displayServerType,
                        subtitle: [
                            session.username,
                            session.serverVersion.map { "v\($0)" },
                            store.transcodeMode.title,
                        ].compactMap { $0 }.joined(separator: " · ")
                    )
                    Spacer()
                    Button {
                        store.cycleTranscodeMode()
                    } label: {
                        Label(store.transcodeMode.badgeText, systemImage: store.transcodeMode == .raw ? "hifispeaker.fill" : "waveform")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(store.transcodeMode == .raw ? .green : TVTheme.accent)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVTileStyle())

                    Button {
                        Task { await store.loadOverview() }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                            .font(.system(size: 22, weight: .medium))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVTileStyle())

                    Button(role: .destructive) {
                        store.signOut()
                    } label: {
                        Label("退出", systemImage: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 22, weight: .medium))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVTileStyle())
                }

                if let snapshot = store.restorableSnapshot, !snapshot.songs.isEmpty {
                    let currentTitle = snapshot.songs.indices.contains(snapshot.currentIndex)
                        ? snapshot.songs[snapshot.currentIndex].title
                        : snapshot.songs[0].title
                    HStack(spacing: 20) {
                        Button {
                            playback = store.restoreSavedPlayback()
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

                HStack(spacing: 16) {
                    ForEach(TVNavidromeTab.allCases) { item in
                        Button {
                            store.tab = item
                        } label: {
                            Text(item.title)
                                .font(store.tab == item ? TVType.body.weight(.bold) : TVType.body.weight(.medium))
                                .foregroundStyle(store.tab == item ? TVTheme.accent : .primary)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
                .focusSection()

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
                case .artists:
                    artistsContent
                case .playlists:
                    playlistsContent
                case .search:
                    searchContent
                }
            }
            .tvPageInsets()
        }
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

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 270, maximum: 340), spacing: 24)], spacing: 24) {
                ForEach(store.albums) { album in
                    NavigationLink {
                        TVNavidromeAlbumView(store: store, album: album) { song, songs in
                            handleSongSelect(song, in: songs)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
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
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(TVTileStyle())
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
            }
        }
    }

    private var playlistsContent: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320, maximum: 440), spacing: 20)], spacing: 20) {
            ForEach(store.playlists) { playlist in
                NavigationLink {
                    TVNavidromePlaylistView(store: store, playlist: playlist) { song, songs in
                        handleSongSelect(song, in: songs)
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
            }
        }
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

    private func handleSongSelect(_ song: SubsonicSong, in list: [SubsonicSong]) {
        if let seconds = store.savedResumeSeconds(for: song) {
            resumePrompt = PendingSongResume(song: song, list: list, seconds: seconds)
        } else {
            playback = store.buildPlayback(from: list, selected: song, fromBeginning: false)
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

private struct TVNavidromeAlbumView: View {
    @ObservedObject var store: TVNavidromeStore
    let album: SubsonicAlbum
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    @State private var songs: [SubsonicSong] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 24) {
                    TVSubsonicCoverImage(store: store, coverArtID: album.coverArt, size: 150)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(AudioDisplayText.simplified(album.name)).font(TVType.title)
                        if let artist = album.artist {
                            Text(AudioDisplayText.simplified(artist)).font(TVType.body).foregroundStyle(.secondary)
                        }
                        if let first = songs.first {
                            Button {
                                onSelect(first, songs)
                            } label: {
                                Label("播放全部（\(songs.count) 首）", systemImage: "play.fill")
                                    .font(TVType.body.weight(.semibold))
                                    .padding(.horizontal, 26)
                                    .padding(.vertical, 14)
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }
                }
                if isLoading {
                    ProgressView("正在加载曲目…")
                } else if let errorMessage {
                    Text(errorMessage).foregroundStyle(.orange)
                } else {
                    TVNavidromeSongList(store: store, songs: songs, onSelect: onSelect)
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme()
        .task(id: album.id) {
            isLoading = true
            errorMessage = nil
            do {
                songs = try await store.albumDetail(id: album.id).songs
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}

private struct TVNavidromeArtistView: View {
    @ObservedObject var store: TVNavidromeStore
    let artist: SubsonicArtist
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    @State private var albums: [SubsonicAlbum] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TVPageHeading(title: AudioDisplayText.simplified(artist.name), subtitle: "专辑列表")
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
                                        Text(String(year)).font(TVType.caption).foregroundStyle(.secondary)
                                    }
                                }
                                .padding(18)
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme()
        .task(id: artist.id) {
            isLoading = true
            errorMessage = nil
            do {
                albums = try await store.artistDetail(id: artist.id).albums
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}

private struct TVNavidromePlaylistView: View {
    @ObservedObject var store: TVNavidromeStore
    let playlist: SubsonicPlaylist
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    @State private var songs: [SubsonicSong] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    TVPageHeading(title: AudioDisplayText.simplified(playlist.name), subtitle: "\(songs.count) 首曲目")
                    Spacer()
                    if let first = songs.first {
                        Button {
                            onSelect(first, songs)
                        } label: {
                            Label("播放全部", systemImage: "play.fill")
                                .font(TVType.body.weight(.semibold))
                                .padding(.horizontal, 26)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
                if isLoading {
                    ProgressView("正在加载歌单…")
                } else if let errorMessage {
                    Text(errorMessage).foregroundStyle(.orange)
                } else {
                    TVNavidromeSongList(store: store, songs: songs, onSelect: onSelect)
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme()
        .task(id: playlist.id) {
            isLoading = true
            errorMessage = nil
            do {
                songs = try await store.playlistDetail(id: playlist.id).songs
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}

private struct TVNavidromeSongList: View {
    @ObservedObject var store: TVNavidromeStore
    let songs: [SubsonicSong]
    let onSelect: (SubsonicSong, [SubsonicSong]) -> Void

    var body: some View {
        LazyVStack(spacing: 12) {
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
            }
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
