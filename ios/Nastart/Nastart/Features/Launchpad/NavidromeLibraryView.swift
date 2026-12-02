import NetworkMedia
import SwiftUI

struct NavidromeLibraryView: View {
    private enum LibraryTab: String, CaseIterable, Identifiable {
        case albums = "专辑"
        case artists = "艺术家"
        case playlists = "歌单"
        case search = "搜索"

        var id: String { rawValue }
    }

    @StateObject private var store: NavidromeStore
    @EnvironmentObject private var connection: NASConnectionStore
    @Environment(\.appPlaybackHost) private var playbackHost

    @State private var selectedTab: LibraryTab = .albums
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var pendingResumePrompt: NavidromePendingSongResume?
    @State private var queueToastMessage: String?

    init(
        title: String = "Navidrome",
        endpoint: URL,
        allowsSelfSignedCertificates: Bool = false,
        dsmSession: DSMSession? = nil
    ) {
        _store = StateObject(
            wrappedValue: NavidromeStore(
                title: title,
                endpoint: endpoint,
                allowsSelfSignedCertificates: allowsSelfSignedCertificates,
                dsmSession: dsmSession
            )
        )
    }

    var body: some View {
        Group {
            if let session = store.session {
                authenticatedBody(session: session)
            } else {
                loginView
            }
        }
        .nastartPageTheme()
        .navigationTitle(store.title)
        .task {
            await store.restore()
        }
        .navidromeResumeConfirmation(
            selection: $pendingResumePrompt,
            launch: { song, queue, fromBeginning in
                playNow(song: song, in: queue, playFromBeginning: fromBeginning)
            }
        )
        .overlay(alignment: .bottom) {
            if let queueToastMessage {
                Text(queueToastMessage)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.78), in: Capsule())
                    .padding(.bottom, 20)
                    .transition(.opacity)
            }
        }
    }

    private var loginView: some View {
        Form {
            Section("连接音乐服务") {
                HStack {
                    Text("服务地址")
                    Spacer()
                    Text(NetworkConnectionAddress.displayText(for: store.endpoint) ?? store.endpoint.host ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                TextField("用户名", text: $usernameInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("密码", text: $passwordInput)
            }
            .nastartListSection()

            if let error = store.errorMessage, !error.isEmpty {
                Section {
                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                }
                .nastartListSection()
            }

            Section {
                Button {
                    Task { await store.signIn(username: usernameInput, password: passwordInput) }
                } label: {
                    HStack {
                        Spacer()
                        if store.isSigningIn {
                            ProgressView()
                        } else {
                            Text("连接并登录")
                                .fontWeight(.semibold)
                        }
                        Spacer()
                    }
                }
                .disabled(store.isSigningIn || usernameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || passwordInput.isEmpty)
            }
            .nastartListSection()

            Section {
                Text("将使用 Subsonic / OpenSubsonic 协议的加盐令牌认证，仅写入本端钥匙串并保持音源目录只读。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .nastartListSection()
        }
        .scrollContentBackground(.hidden)
        .nastartReadableWidth()
    }

    @ViewBuilder
    private func authenticatedBody(session: SubsonicSession) -> some View {
        List {
            if let snapshot = store.restorableSnapshot, !snapshot.songs.isEmpty {
                let currentTitle = snapshot.songs.indices.contains(snapshot.currentIndex)
                    ? snapshot.songs[snapshot.currentIndex].title
                    : snapshot.songs[0].title
                Section {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("上次播放队列")
                                .font(.headline)
                            Text("共 \(snapshot.songs.count) 首 · \(currentTitle)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button("继续听") {
                            restoreSavedQueue()
                        }
                        .buttonStyle(.borderedProminent)
                        Button(role: .destructive) {
                            store.clearSavedQueueSnapshot()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                .nastartListSection()
            }

            Section {
                Picker("视图", selection: $selectedTab) {
                    ForEach(LibraryTab.allCases) { tab in
                        Text(LocalizedStringKey(tab.rawValue)).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
            .nastartListSection()

            if let error = store.errorMessage, !error.isEmpty {
                Section {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                .nastartListSection()
            }

            switch selectedTab {
            case .albums:
                albumsSection
            case .artists:
                artistsSection
            case .playlists:
                playlistsSection
            case .search:
                searchSection
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .nastartReadableWidth()
        .refreshable {
            await store.loadOverview()
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Section("音质与传输策略") {
                        ForEach(SubsonicTranscodeMode.allCases, id: \.self) { mode in
                            Button {
                                store.transcodeMode = mode
                            } label: {
                                if store.transcodeMode == mode {
                                    Label(mode.title, systemImage: "checkmark")
                                } else {
                                    Text(mode.title)
                                }
                            }
                        }
                    }
                    Section(session.displayServerType + " · " + session.username) {
                        if store.albumSort != .newest {
                            Button("按最新专辑排序") {
                                Task { await store.loadAlbums(type: .newest) }
                            }
                        }
                        Button("刷新媒体库") {
                            Task { await store.loadOverview() }
                        }
                        Button("退出登录", role: .destructive) {
                            store.signOut()
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
    }

    @ViewBuilder
    private var albumsSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SubsonicAlbumListType.allCases, id: \.self) { sortType in
                        Button {
                            Task { await store.loadAlbums(type: sortType) }
                        } label: {
                            Text(sortType.title)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    store.albumSort == sortType ? AppTheme.accent : Color.secondary.opacity(0.14),
                                    in: Capsule()
                                )
                                .foregroundStyle(store.albumSort == sortType ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .nastartListSection()

        Section("专辑（\(store.albums.count)）") {
            if store.isLoadingLibrary && store.albums.isEmpty {
                ProgressView("正在加载专辑...")
            } else if store.albums.isEmpty {
                Text("暂无专辑")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.albums) { album in
                    NavigationLink {
                        NavidromeAlbumDetailView(
                            store: store,
                            album: album,
                            onLaunchPlayback: { song, songs, fromBeginning in
                                playNow(song: song, in: songs, playFromBeginning: fromBeginning)
                            },
                            onInsertNext: { songs in queueInsertNext(songs) },
                            onAppend: { songs in queueAppend(songs) }
                        )
                    } label: {
                        HStack(spacing: 12) {
                            SubsonicArtworkThumb(store: store, coverArtID: album.coverArt, size: 54)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(AudioDisplayText.simplified(album.name))
                                    .font(.headline)
                                    .lineLimit(1)
                                Text(
                                    [
                                        album.artist.map(AudioDisplayText.simplified),
                                        album.year.map(String.init),
                                        album.songCount.map { "\($0) 首" }
                                    ]
                                    .compactMap { $0 }
                                    .joined(separator: " · ")
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                if store.hasMoreAlbums {
                    Button {
                        Task { await store.loadMoreAlbums() }
                    } label: {
                        HStack {
                            Spacer()
                            if store.isLoadingMoreAlbums {
                                ProgressView()
                            } else {
                                Text("加载更多专辑")
                            }
                            Spacer()
                        }
                    }
                    .disabled(store.isLoadingMoreAlbums)
                }
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var artistsSection: some View {
        Section("艺术家（\(store.artists.count)）") {
            if store.isLoadingLibrary && store.artists.isEmpty {
                ProgressView("正在加载艺术家...")
            } else if store.artists.isEmpty {
                Text("暂无艺术家")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.artists) { artist in
                    NavigationLink {
                        NavidromeArtistDetailView(
                            store: store,
                            artist: artist,
                            onLaunchPlayback: { song, songs, fromBeginning in
                                playNow(song: song, in: songs, playFromBeginning: fromBeginning)
                            },
                            onInsertNext: { songs in queueInsertNext(songs) },
                            onAppend: { songs in queueAppend(songs) }
                        )
                    } label: {
                        HStack(spacing: 12) {
                            SubsonicArtworkThumb(store: store, coverArtID: artist.coverArt, size: 44, fallbackSymbol: "person.wave.2")
                            VStack(alignment: .leading, spacing: 3) {
                                Text(AudioDisplayText.simplified(artist.name))
                                    .font(.headline)
                                    .lineLimit(1)
                                if let count = artist.albumCount {
                                    Text("\(count) 张专辑")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var playlistsSection: some View {
        Section("歌单（\(store.playlists.count)）") {
            if store.isLoadingLibrary && store.playlists.isEmpty {
                ProgressView("正在加载歌单...")
            } else if store.playlists.isEmpty {
                Text("暂无歌单")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.playlists) { playlist in
                    NavigationLink {
                        NavidromePlaylistDetailView(
                            store: store,
                            playlist: playlist,
                            onLaunchPlayback: { song, songs, fromBeginning in
                                playNow(song: song, in: songs, playFromBeginning: fromBeginning)
                            },
                            onInsertNext: { songs in queueInsertNext(songs) },
                            onAppend: { songs in queueAppend(songs) }
                        )
                    } label: {
                        HStack(spacing: 12) {
                            SubsonicArtworkThumb(store: store, coverArtID: playlist.coverArt, size: 48, fallbackSymbol: "music.note.list")
                            VStack(alignment: .leading, spacing: 3) {
                                Text(AudioDisplayText.simplified(playlist.name))
                                    .font(.headline)
                                    .lineLimit(1)
                                Text(
                                    [
                                        playlist.songCount.map { "\($0) 首" },
                                        playlist.duration.map { Self.clockText(Double($0)) }
                                    ]
                                    .compactMap { $0 }
                                    .joined(separator: " · ")
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var searchSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField("搜索曲目、专辑或艺术家", text: $store.searchQuery)
                    .submitLabel(.search)
                    .onSubmit {
                        Task { await store.runSearch() }
                    }
                if store.isSearching {
                    ProgressView()
                } else {
                    Button("搜索") {
                        Task { await store.runSearch() }
                    }
                    .disabled(store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .nastartListSection()

        if let result = store.searchResult {
            if result.isEmpty {
                Section {
                    Text("没有匹配的内容")
                        .foregroundStyle(.secondary)
                }
                .nastartListSection()
            }
            if !result.songs.isEmpty {
                Section("单曲（\(result.songs.count)）") {
                    ForEach(result.songs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { handleSongTap(song, in: result.songs) },
                            onInsertNext: { queueInsertNext([song]) },
                            onAppend: { queueAppend([song]) }
                        )
                    }
                }
                .nastartListSection()
            }
            if !result.albums.isEmpty {
                Section("专辑（\(result.albums.count)）") {
                    ForEach(result.albums) { album in
                        NavigationLink {
                            NavidromeAlbumDetailView(
                                store: store,
                                album: album,
                                onLaunchPlayback: { song, songs, fromBeginning in
                                    playNow(song: song, in: songs, playFromBeginning: fromBeginning)
                                },
                                onInsertNext: { songs in queueInsertNext(songs) },
                                onAppend: { songs in queueAppend(songs) }
                            )
                        } label: {
                            HStack(spacing: 12) {
                                SubsonicArtworkThumb(store: store, coverArtID: album.coverArt, size: 46)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(AudioDisplayText.simplified(album.name)).font(.headline)
                                    if let artist = album.artist {
                                        Text(AudioDisplayText.simplified(artist)).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .nastartListSection()
            }
            if !result.artists.isEmpty {
                Section("艺术家（\(result.artists.count)）") {
                    ForEach(result.artists) { artist in
                        NavigationLink {
                            NavidromeArtistDetailView(
                                store: store,
                                artist: artist,
                                onLaunchPlayback: { song, songs, fromBeginning in
                                    playNow(song: song, in: songs, playFromBeginning: fromBeginning)
                                },
                                onInsertNext: { songs in queueInsertNext(songs) },
                                onAppend: { songs in queueAppend(songs) }
                            )
                        } label: {
                            Label(AudioDisplayText.simplified(artist.name), systemImage: "person.wave.2")
                        }
                    }
                }
                .nastartListSection()
            }
        }
    }

    private func handleSongTap(_ song: SubsonicSong, in list: [SubsonicSong]) {
        if let saved = store.savedResumeSeconds(for: song) {
            pendingResumePrompt = NavidromePendingSongResume(song: song, queue: list, resumeSeconds: saved)
        } else {
            playNow(song: song, in: list, playFromBeginning: false)
        }
    }

    private func playNow(song: SubsonicSong, in list: [SubsonicSong], playFromBeginning: Bool) {
        guard let built = store.playbackQueue(from: list, selected: song, playFromBeginning: playFromBeginning) else {
            return
        }
        let session = FolderPlaybackSession(
            queue: built.queue,
            initial: built.initial,
            prepare: { request, _ in PreparedFolderPlayback(request) }
        )
        store.attachPersistence(to: session)
        playbackHost?.open(session)
    }

    private func restoreSavedQueue() {
        guard let built = store.restoreSnapshotQueue(playFromBeginning: false) else { return }
        let session = FolderPlaybackSession(
            queue: built.queue,
            initial: built.initial,
            prepare: { request, _ in PreparedFolderPlayback(request) }
        )
        store.attachPersistence(to: session)
        playbackHost?.open(session)
    }

    private func queueInsertNext(_ songs: [SubsonicSong]) {
        guard !songs.isEmpty else { return }
        if let active = playbackHost?.folder, active.audioTrack != nil, active.canEditQueue {
            let requests = store.playbackRequests(for: songs)
            guard !requests.isEmpty else { return }
            active.insertNext(requests)
            showToast("已设为下一首播放（\(requests.count) 首）")
        } else if let first = songs.first {
            playNow(song: first, in: songs, playFromBeginning: true)
        }
    }

    private func queueAppend(_ songs: [SubsonicSong]) {
        guard !songs.isEmpty else { return }
        if let active = playbackHost?.folder, active.audioTrack != nil, active.canEditQueue {
            let requests = store.playbackRequests(for: songs)
            guard !requests.isEmpty else { return }
            active.append(requests)
            showToast("已加入播放队列（\(requests.count) 首）")
        } else if let first = songs.first {
            playNow(song: first, in: songs, playFromBeginning: true)
        }
    }

    private func showToast(_ message: String) {
        withAnimation { queueToastMessage = message }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            withAnimation {
                if queueToastMessage == message {
                    queueToastMessage = nil
                }
            }
        }
    }

    fileprivate static func clockText(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}

fileprivate struct NavidromePendingSongResume: Identifiable {
    let id = UUID()
    let song: SubsonicSong
    let queue: [SubsonicSong]
    let resumeSeconds: Double
}

private extension View {
    func navidromeResumeConfirmation(
        selection: Binding<NavidromePendingSongResume?>,
        launch: @escaping (SubsonicSong, [SubsonicSong], Bool) -> Void
    ) -> some View {
        self
            .confirmationDialog(
                "检测到上次收听进度",
                isPresented: Binding(
                    get: { selection.wrappedValue != nil },
                    set: { if !$0 { selection.wrappedValue = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let pending = selection.wrappedValue {
                    Button("从 \(NavidromeLibraryView.clockText(pending.resumeSeconds)) 继续") {
                        selection.wrappedValue = nil
                        launch(pending.song, pending.queue, false)
                    }
                    Button("从头播放") {
                        selection.wrappedValue = nil
                        launch(pending.song, pending.queue, true)
                    }
                }
                Button("取消", role: .cancel) {
                    selection.wrappedValue = nil
                }
            }
            .onDisappear {
                selection.wrappedValue = nil
            }
    }
}

private struct NavidromeAlbumDetailView: View {
    @ObservedObject var store: NavidromeStore
    let album: SubsonicAlbum
    let onLaunchPlayback: (SubsonicSong, [SubsonicSong], Bool) -> Void
    let onInsertNext: ([SubsonicSong]) -> Void
    let onAppend: ([SubsonicSong]) -> Void

    @State private var detailAlbum: SubsonicAlbum?
    @State private var songs: [SubsonicSong] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var pendingResumePrompt: NavidromePendingSongResume?

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    SubsonicArtworkThumb(store: store, coverArtID: (detailAlbum ?? album).coverArt, size: 96)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(AudioDisplayText.simplified((detailAlbum ?? album).name))
                            .font(.title3.weight(.bold))
                        if let artist = (detailAlbum ?? album).artist {
                            Text(AudioDisplayText.simplified(artist))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        if !songs.isEmpty {
                            HStack(spacing: AppTheme.controlSpacing) {
                                Button("播放全部") {
                                    if let first = songs.first {
                                        onLaunchPlayback(first, songs, true)
                                    }
                                }
                                .buttonStyle(NastartPillButtonStyle(size: .small, tone: .inverted))
                                Button("加入队列") {
                                    onAppend(songs)
                                }
                                .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
                            }
                            .padding(.top, 4)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .nastartListSection()

            if isLoading {
                Section {
                    NastartSkeletonRows(rowCount: 3)
                }
                .nastartListSection()
            } else if let errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(.red)
                }
                .nastartListSection()
            } else {
                Section("曲目（\(songs.count)）") {
                    ForEach(songs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { handleSongTap(song) },
                            onInsertNext: { onInsertNext([song]) },
                            onAppend: { onAppend([song]) }
                        )
                    }
                }
                .nastartListSection()
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .nastartPageTheme()
        .nastartReadableWidth()
        .navigationTitle(AudioDisplayText.simplified(album.name))
        .task(id: album.id) {
            isLoading = true
            errorMessage = nil
            do {
                let result = try await store.loadAlbumDetail(id: album.id)
                detailAlbum = result.album
                songs = result.songs
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
        .navidromeResumeConfirmation(
            selection: $pendingResumePrompt,
            launch: onLaunchPlayback
        )
    }

    private func handleSongTap(_ song: SubsonicSong) {
        if let saved = store.savedResumeSeconds(for: song) {
            pendingResumePrompt = NavidromePendingSongResume(song: song, queue: songs, resumeSeconds: saved)
        } else {
            onLaunchPlayback(song, songs, false)
        }
    }
}

private struct NavidromeArtistDetailView: View {
    @ObservedObject var store: NavidromeStore
    let artist: SubsonicArtist
    let onLaunchPlayback: (SubsonicSong, [SubsonicSong], Bool) -> Void
    let onInsertNext: ([SubsonicSong]) -> Void
    let onAppend: ([SubsonicSong]) -> Void

    @State private var albums: [SubsonicAlbum] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        List {
            if isLoading {
                ProgressView("正在加载专辑...")
            } else if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            } else {
                Section("专辑（\(albums.count)）") {
                    ForEach(albums) { album in
                        NavigationLink {
                            NavidromeAlbumDetailView(
                                store: store,
                                album: album,
                                onLaunchPlayback: onLaunchPlayback,
                                onInsertNext: onInsertNext,
                                onAppend: onAppend
                            )
                        } label: {
                            HStack(spacing: 12) {
                                SubsonicArtworkThumb(store: store, coverArtID: album.coverArt, size: 50)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(AudioDisplayText.simplified(album.name)).font(.headline)
                                    Text(
                                        [
                                            album.year.map(String.init),
                                            album.songCount.map { "\($0) 首" }
                                        ]
                                        .compactMap { $0 }
                                        .joined(separator: " · ")
                                    )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .nastartListSection()
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .nastartPageTheme()
        .nastartReadableWidth()
        .navigationTitle(AudioDisplayText.simplified(artist.name))
        .task(id: artist.id) {
            isLoading = true
            errorMessage = nil
            do {
                let result = try await store.loadArtistDetail(id: artist.id)
                albums = result.albums
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}

private struct NavidromePlaylistDetailView: View {
    @ObservedObject var store: NavidromeStore
    let playlist: SubsonicPlaylist
    let onLaunchPlayback: (SubsonicSong, [SubsonicSong], Bool) -> Void
    let onInsertNext: ([SubsonicSong]) -> Void
    let onAppend: ([SubsonicSong]) -> Void

    @State private var songs: [SubsonicSong] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var pendingResumePrompt: NavidromePendingSongResume?

    var body: some View {
        List {
            if !songs.isEmpty {
                Section {
                    HStack(spacing: 12) {
                        Button("播放全部") {
                            if let first = songs.first {
                                onLaunchPlayback(first, songs, true)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        Button("全部加入队列") {
                            onAppend(songs)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .nastartListSection()
            }
            if isLoading {
                ProgressView("正在加载歌单...")
            } else if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            } else {
                Section("曲目（\(songs.count)）") {
                    ForEach(songs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { handleSongTap(song) },
                            onInsertNext: { onInsertNext([song]) },
                            onAppend: { onAppend([song]) }
                        )
                    }
                }
                .nastartListSection()
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .nastartPageTheme()
        .nastartReadableWidth()
        .navigationTitle(AudioDisplayText.simplified(playlist.name))
        .task(id: playlist.id) {
            isLoading = true
            errorMessage = nil
            do {
                let result = try await store.loadPlaylistDetail(id: playlist.id)
                songs = result.songs
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
        .navidromeResumeConfirmation(
            selection: $pendingResumePrompt,
            launch: onLaunchPlayback
        )
    }

    private func handleSongTap(_ song: SubsonicSong) {
        if let saved = store.savedResumeSeconds(for: song) {
            pendingResumePrompt = NavidromePendingSongResume(song: song, queue: songs, resumeSeconds: saved)
        } else {
            onLaunchPlayback(song, songs, false)
        }
    }
}

private struct NavidromeSongRow: View {
    @ObservedObject var store: NavidromeStore
    let song: SubsonicSong
    let onPlay: () -> Void
    let onInsertNext: () -> Void
    let onAppend: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onPlay) {
                HStack(spacing: 12) {
                    SubsonicArtworkThumb(store: store, coverArtID: song.coverArt, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(AudioDisplayText.simplified(song.title))
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            Text(AudioDisplayText.simplified(song.displayArtist))
                            if let badge = song.formatBadgeText {
                                Text("·")
                                Text(badge)
                            }
                            if let resume = store.savedResumeSeconds(for: song) {
                                Text("· 续播 \(NavidromeLibraryView.clockText(resume))")
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                    Spacer()
                    if let duration = song.duration, duration > 0 {
                        Text(NavidromeLibraryView.clockText(Double(duration)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button("立即播放", systemImage: "play.fill", action: onPlay)
                Button("下一首播放", systemImage: "text.insert", action: onInsertNext)
                Button("加入队列末尾", systemImage: "text.append", action: onAppend)
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }
        }
        .contextMenu {
            Button("立即播放", systemImage: "play.fill", action: onPlay)
            Button("下一首播放", systemImage: "text.insert", action: onInsertNext)
            Button("加入队列末尾", systemImage: "text.append", action: onAppend)
        }
    }
}

private struct SubsonicArtworkThumb: View {
    @ObservedObject var store: NavidromeStore
    let coverArtID: String?
    let size: CGFloat
    var fallbackSymbol: String = "music.note"

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.secondary.opacity(0.14)
                    Image(systemName: fallbackSymbol)
                        .font(.system(size: size * 0.36, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))
        .task(id: coverArtID) {
            image = await store.coverArtwork(for: coverArtID)
        }
    }
}
