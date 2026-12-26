import NetworkMedia
import SwiftUI

enum NavidromeCategoryTab: String, CaseIterable, Identifiable {
    case songs = "歌曲"
    case albums = "专辑"
    case artists = "艺术家"
    case playlists = "歌单"
    case search = "搜索"

    var id: String { rawValue }
}

struct NavidromeLibraryView: View {
    @StateObject private var store: NavidromeStore
    @EnvironmentObject private var connection: NASConnectionStore
    @Environment(\.appPlaybackHost) private var playbackHost
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var didRestoreLogin = false
    @State private var pendingResumePrompt: NavidromePendingSongResume?
    @State private var queueToastMessage: String?
    @State private var isShowingSearchBar = false
    @State private var selectedAlbum: SubsonicAlbum?
    @FocusState private var searchFieldFocused: Bool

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

    #if DEBUG
    init(offlineStore: NavidromeStore) {
        _store = StateObject(wrappedValue: offlineStore)
    }
    #endif

    var body: some View {
        Group {
            if let session = store.session {
                authenticatedBody(session: session)
            } else if didRestoreLogin {
                loginView
            } else {
                ProgressView()
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(store.title)
        .task {
            await store.restore()
            didRestoreLogin = true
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
                        .foregroundStyle(DeviceInformationStyle.note)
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
                    .foregroundStyle(DeviceInformationStyle.note)
            }
            .nastartListSection()
        }
        .scrollContentBackground(.hidden)
        .nastartPageList()
        .nastartStackedRoot()
    }

    static func estimatedHomeSongCountText(albums: [SubsonicAlbum], hasMoreAlbums: Bool) -> String {
        let total = albums.compactMap(\.songCount).reduce(0, +)
        guard total > 0 else { return "搜索" }
        return "\(total)\(hasMoreAlbums ? "+" : "")"
    }

    @ViewBuilder
    private func authenticatedBody(session: SubsonicSession) -> some View {
        GeometryReader { viewport in
            let contentWidth = max(0, min(1260, viewport.size.width - 32))
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if isShowingSearchBar {
                        inlineSearchBar
                    } else {
                        AudioHomeSearchRow(
                            prompt: "搜索曲目、专辑或艺术家",
                            containerWidth: contentWidth,
                            searchAccessibilityID: "navidrome.home.search.button",
                            roamAccessibilityID: "navidrome.home.roam",
                            onTapSearch: {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    isShowingSearchBar = true
                                }
                                searchFieldFocused = true
                            },
                            onTapRoam: store.albums.isEmpty ? nil : {
                                selectedAlbum = store.albums.randomElement()
                            }
                        )
                    }

                    if let snapshot = store.restorableSnapshot, !snapshot.songs.isEmpty, !isShowingSearchBar {
                        let currentTitle = snapshot.songs.indices.contains(snapshot.currentIndex)
                            ? AudioDisplayText.preferred(snapshot.songs[snapshot.currentIndex].title)
                            : AudioDisplayText.preferred(snapshot.songs[0].title)
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("上次播放队列")
                                    .font(.headline)
                                Text("共 \(snapshot.songs.count) 首 · \(currentTitle)")
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button("继续听") {
                                restoreSavedQueue()
                            }
                            .buttonStyle(NastartPillButtonStyle(size: .small, tone: .inverted))
                            Button {
                                store.clearSavedQueueSnapshot()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(14)
                        .nastartSurface()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let error = store.errorMessage, !error.isEmpty {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .nastartSurface()
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if isShowingSearchBar {
                        inlineSearchResultsSection
                    } else {
                        homeShowcaseContent(width: contentWidth)
                    }
                }
                .frame(width: contentWidth)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
        }
        .refreshable {
            await store.loadOverview()
        }
        .navigationDestination(isPresented: Binding(
            get: { selectedAlbum != nil },
            set: { if !$0 { selectedAlbum = nil } }
        )) {
            if let selectedAlbum {
                albumDetailView(for: selectedAlbum)
            }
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
                        if !store.albums.isEmpty {
                            Button {
                                selectedAlbum = store.albums.randomElement()
                            } label: {
                                Label("专辑漫游", systemImage: "shuffle")
                            }
                            .accessibilityIdentifier("navidrome.menu.roam")
                        }
                        if store.albumSort != .newest {
                            Button {
                                Task { await store.loadAlbums(type: .newest) }
                            } label: {
                                Label("按最新专辑排序", systemImage: "clock")
                            }
                        }
                        Button {
                            Task { await store.loadOverview() }
                        } label: {
                            Label("刷新媒体库", systemImage: "arrow.clockwise")
                        }
                        Button(role: .destructive) {
                            store.signOut()
                        } label: {
                            Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
    }

    private var inlineSearchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜索曲目、专辑或艺术家", text: $store.searchQuery)
                    .focused($searchFieldFocused)
                    .submitLabel(.search)
                    .onSubmit {
                        Task { await store.runSearch() }
                    }
                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                        Task { await store.runSearch() }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .nastartSurface()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            if store.isSearching {
                ProgressView()
            } else {
                Button("搜索") {
                    Task { await store.runSearch() }
                }
                .font(.subheadline.weight(.semibold))
                .disabled(store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            Button("取消") {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isShowingSearchBar = false
                }
                searchFieldFocused = false
            }
            .font(.subheadline)
            .foregroundStyle(DeviceInformationStyle.note)
        }
    }

    @ViewBuilder
    private var inlineSearchResultsSection: some View {
        if let result = store.searchResult {
            if result.isEmpty {
                Text("没有匹配的内容")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 28)
            } else {
                if !result.songs.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        AudioShelfHeader("单曲（\(result.songs.count)）")
                        VStack(spacing: 8) {
                            ForEach(result.songs) { song in
                                NavidromeSongRow(
                                    store: store,
                                    song: song,
                                    onPlay: { handleSongTap(song, in: result.songs) },
                                    onInsertNext: { queueInsertNext([song]) },
                                    onAppend: { queueAppend([song]) }
                                )
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .nastartSurface()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                if !result.albums.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        AudioShelfHeader("专辑（\(result.albums.count)）")
                        VStack(spacing: 8) {
                            ForEach(result.albums) { album in
                                NavigationLink {
                                    albumDetailView(for: album)
                                } label: {
                                    HStack(spacing: 12) {
                                        SubsonicArtworkThumb(store: store, coverArtID: album.coverArt, size: 48)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(AudioDisplayText.simplified(album.name))
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            if let artist = album.artist {
                                                Text(AudioDisplayText.simplified(artist))
                                                    .font(.caption)
                                                    .foregroundStyle(DeviceInformationStyle.note)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(10)
                                    .nastartSurface()
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                if !result.artists.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        AudioShelfHeader("艺术家（\(result.artists.count)）")
                        VStack(spacing: 8) {
                            ForEach(result.artists) { artist in
                                NavigationLink {
                                    artistDetailView(for: artist)
                                } label: {
                                    HStack(spacing: 12) {
                                        SubsonicArtworkThumb(store: store, coverArtID: artist.coverArt, size: 42, fallbackSymbol: "person.wave.2")
                                        Text(AudioDisplayText.simplified(artist.name))
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(10)
                                    .nastartSurface()
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        } else {
            VStack(spacing: 8) {
                Text("输入关键词搜索曲目、专辑或艺术家")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                NavigationLink {
                    categoryBrowser(.albums)
                } label: {
                    Text("或浏览完整媒体库分类")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accentText)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        }
    }

    @ViewBuilder
    private func homeShowcaseContent(width: CGFloat) -> some View {
        let categories: [AudioHomeCategoryTileItem] = [
            AudioHomeCategoryTileItem(
                id: "albums",
                title: "专辑",
                countText: "\(store.albums.count)\(store.hasMoreAlbums ? "+" : "")",
                symbol: "square.stack.fill",
                accent: AppTheme.accent,
                accessibilityID: "navidrome.home.category.albums",
                destination: AnyView(categoryBrowser(.albums))
            ),
            AudioHomeCategoryTileItem(
                id: "songs",
                title: "曲目",
                countText: store.librarySongs.isEmpty
                    ? Self.estimatedHomeSongCountText(albums: store.albums, hasMoreAlbums: store.hasMoreAlbums)
                    : "\(store.librarySongs.count)\(store.hasMoreSongs ? "+" : "")",
                symbol: "music.note",
                accent: .pink,
                accessibilityID: "navidrome.home.category.songs",
                destination: AnyView(categoryBrowser(.songs))
            ),
            AudioHomeCategoryTileItem(
                id: "artists",
                title: "歌手",
                countText: "\(store.artists.count)",
                symbol: "mic.fill",
                accent: .orange,
                accessibilityID: "navidrome.home.category.artists",
                destination: AnyView(categoryBrowser(.artists))
            ),
            AudioHomeCategoryTileItem(
                id: "playlists",
                title: "歌单",
                countText: "\(store.playlists.count)",
                symbol: "music.note.list",
                accent: .teal,
                accessibilityID: "navidrome.home.category.playlists",
                destination: AnyView(categoryBrowser(.playlists))
            )
        ]

        let quickAccessCategories: [AudioHomeCategoryTileItem] = [
            AudioHomeCategoryTileItem(
                id: "favorites",
                title: "我喜欢",
                countText: "\(store.favoriteSongs.count) 首 · 服务端",
                symbol: "heart.fill",
                accent: .pink,
                accessibilityID: "navidrome.home.category.favorites",
                destination: AnyView(
                    NavidromeFavoritesCollectionView(
                        store: store,
                        onLaunchPlayback: { song, songs, fromBeginning in
                            playNow(song: song, in: songs, playFromBeginning: fromBeginning)
                        },
                        onInsertNext: { songs in queueInsertNext(songs) },
                        onAppend: { songs in queueAppend(songs) }
                    )
                )
            ),
            AudioHomeCategoryTileItem(
                id: "recent",
                title: "最近播放",
                countText: store.recentSongs.isEmpty ? "轻量记录" : "\(store.recentSongs.count) 首",
                symbol: "clock.arrow.circlepath",
                accent: .indigo,
                accessibilityID: "navidrome.home.category.recent",
                destination: AnyView(
                    NavidromeRecentCollectionView(
                        store: store,
                        onLaunchPlayback: { song, songs in
                            playNow(song: song, in: songs, playFromBeginning: !song.allowsListResume)
                        },
                        onInsertNext: { songs in queueInsertNext(songs) },
                        onAppend: { songs in queueAppend(songs) }
                    )
                )
            )
        ]

        AudioHomeCompactCategorySection(
            items: categories,
            quickAccessItems: quickAccessCategories,
            dedicatedFolderItem: nil,
            containerWidth: width
        )

        AudioRealAlbumsShowcase(
            albums: store.albums,
            isLoading: store.isLoadingLibrary,
            containerWidth: width,
            allAlbumsAccessibilityID: "navidrome.home.albums.all",
            albumAccessibilityID: { "navidrome.home.album.\($0.id)" },
            title: { AudioDisplayText.preferred($0.name) },
            subtitle: { $0.artist.map { AudioDisplayText.preferred($0) } },
            allDestination: { categoryBrowser(.albums) },
            cardDestination: { albumDetailView(for: $0) },
            artwork: { SubsonicArtworkThumb(store: store, coverArtID: $0.coverArt, size: nil, cornerRadius: 12) },
            sortAccessory: {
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
                                        store.albumSort == sortType ? AppTheme.softAccent : AppTheme.pillFill,
                                        in: Capsule()
                                    )
                                    .foregroundStyle(store.albumSort == sortType ? AppTheme.accentText : AppTheme.primaryInk)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        )

        if dynamicTypeSize.isAccessibilitySize {
            AudioHomeQuickAccessGrid(items: quickAccessCategories)
        }

        let discoveryAlbums = Array(store.albums.prefix(12))
        if !discoveryAlbums.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                let roamMovedToDiscovery = !AudioHomeSearchRow.showsInlineRoam(
                    hasRoamAction: !store.albums.isEmpty,
                    containerWidth: width,
                    dynamicTypeSize: dynamicTypeSize
                )
                AudioShelfHeader("发现") {
                    if roamMovedToDiscovery {
                        AudioHomeRoamButton(accessibilityID: "navidrome.home.roam") {
                            selectedAlbum = store.albums.randomElement()
                        }
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(discoveryAlbums) { album in
                            Button {
                                selectedAlbum = album
                            } label: {
                                AudioVinylAlbumShelfCard(
                                    title: AudioDisplayText.preferred(album.name),
                                    subtitle: albumSubtitle(album)
                                ) {
                                    SubsonicArtworkThumb(store: store, coverArtID: album.coverArt, size: nil, cornerRadius: 12)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }

        AudioHomePlaylistsShowcase(
            playlists: store.playlists,
            isLoading: store.isLoadingLibrary,
            allPlaylistsAccessibilityID: "navidrome.home.playlists.all",
            playlistAccessibilityID: { "navidrome.home.playlist.\($0.id)" },
            title: { AudioDisplayText.preferred($0.name) },
            subtitle: { playlistSubtitle($0) },
            allDestination: { categoryBrowser(.playlists) },
            cardDestination: { playlistDetailView(for: $0) },
            artwork: { playlist in
                SubsonicPlaylistCollageThumb(store: store, playlist: playlist, size: nil, cornerRadius: 16)
            }
        )
    }

    private func albumSubtitle(_ album: SubsonicAlbum) -> String? {
        let joined = [
            album.artist.map(AudioDisplayText.simplified),
            album.year.map(String.init),
            album.songCount.map { "\($0) 首" },
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
        return joined.isEmpty ? nil : joined
    }

    private func playlistSubtitle(_ playlist: SubsonicPlaylist) -> String? {
        let joined = [
            playlist.songCount.map { "\($0) 首" },
            playlist.duration.map { Self.clockText(Double($0)) },
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
        return joined.isEmpty ? nil : joined
    }

    private func albumDetailView(for album: SubsonicAlbum) -> NavidromeAlbumDetailView {
        NavidromeAlbumDetailView(
            store: store,
            album: album,
            onLaunchPlayback: { song, songs, fromBeginning in
                playNow(song: song, in: songs, playFromBeginning: fromBeginning)
            },
            onInsertNext: { songs in queueInsertNext(songs) },
            onAppend: { songs in queueAppend(songs) }
        )
    }

    private func artistDetailView(for artist: SubsonicArtist) -> NavidromeArtistDetailView {
        NavidromeArtistDetailView(
            store: store,
            artist: artist,
            onLaunchPlayback: { song, songs, fromBeginning in
                playNow(song: song, in: songs, playFromBeginning: fromBeginning)
            },
            onInsertNext: { songs in queueInsertNext(songs) },
            onAppend: { songs in queueAppend(songs) }
        )
    }

    private func playlistDetailView(for playlist: SubsonicPlaylist) -> NavidromePlaylistDetailView {
        NavidromePlaylistDetailView(
            store: store,
            playlist: playlist,
            onLaunchPlayback: { song, songs, fromBeginning in
                playNow(song: song, in: songs, playFromBeginning: fromBeginning, keepCollectionScoped: true)
            },
            onInsertNext: { songs in queueInsertNext(songs) },
            onAppend: { songs in queueAppend(songs) }
        )
    }

    private func categoryBrowser(_ initialTab: NavidromeCategoryTab) -> NavidromeCategoryBrowserView {
        NavidromeCategoryBrowserView(
            store: store,
            initialTab: initialTab,
            onPlaySong: { song, songs in handleSongTap(song, in: songs) },
            onLaunchPlayback: { song, songs, fromBeginning in
                playNow(song: song, in: songs, playFromBeginning: fromBeginning)
            },
            onLaunchPlaylistPlayback: { song, songs, fromBeginning in
                playNow(song: song, in: songs, playFromBeginning: fromBeginning, keepCollectionScoped: true)
            },
            onInsertNext: { songs in queueInsertNext(songs) },
            onAppend: { songs in queueAppend(songs) }
        )
    }

    private func handleSongTap(_ song: SubsonicSong, in list: [SubsonicSong]) {
        if let saved = store.savedResumeSeconds(for: song) {
            pendingResumePrompt = NavidromePendingSongResume(song: song, queue: list, resumeSeconds: saved)
        } else {
            playNow(song: song, in: list, playFromBeginning: false)
        }
    }

    private func playNow(
        song: SubsonicSong,
        in list: [SubsonicSong],
        playFromBeginning: Bool,
        keepCollectionScoped: Bool = false
    ) {
        guard let built = store.playbackQueue(
            from: list,
            selected: song,
            playFromBeginning: playFromBeginning,
            keepCollectionScoped: keepCollectionScoped
        ) else {
            return
        }
        store.recordRecentSong(song)
        let session = FolderPlaybackSession(
            queue: built.queue,
            initial: built.initial,
            prepare: { request, _ in PreparedFolderPlayback(request) }
        )
        store.attachPersistence(to: session, enableLibraryContinuation: !keepCollectionScoped)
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

private struct NavidromeCategoryBrowserView: View {
    @ObservedObject var store: NavidromeStore
    @State private var selectedTab: NavidromeCategoryTab
    let onPlaySong: (SubsonicSong, [SubsonicSong]) -> Void
    let onLaunchPlayback: (SubsonicSong, [SubsonicSong], Bool) -> Void
    let onLaunchPlaylistPlayback: (SubsonicSong, [SubsonicSong], Bool) -> Void
    let onInsertNext: ([SubsonicSong]) -> Void
    let onAppend: ([SubsonicSong]) -> Void

    init(
        store: NavidromeStore,
        initialTab: NavidromeCategoryTab,
        onPlaySong: @escaping (SubsonicSong, [SubsonicSong]) -> Void,
        onLaunchPlayback: @escaping (SubsonicSong, [SubsonicSong], Bool) -> Void,
        onLaunchPlaylistPlayback: @escaping (SubsonicSong, [SubsonicSong], Bool) -> Void,
        onInsertNext: @escaping ([SubsonicSong]) -> Void,
        onAppend: @escaping ([SubsonicSong]) -> Void
    ) {
        self.store = store
        _selectedTab = State(initialValue: initialTab)
        self.onPlaySong = onPlaySong
        self.onLaunchPlayback = onLaunchPlayback
        self.onLaunchPlaylistPlayback = onLaunchPlaylistPlayback
        self.onInsertNext = onInsertNext
        self.onAppend = onAppend
    }

    var body: some View {
        List {
            Section {
                Picker("视图", selection: $selectedTab) {
                    ForEach(NavidromeCategoryTab.allCases) { tab in
                        Text(LocalizedStringKey(tab.rawValue)).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
            .nastartListSection()

            switch selectedTab {
            case .songs:
                songsSection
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
        .nastartInlineStackedPageList()
        .navigationTitle(selectedTab.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await store.loadOverview()
        }
    }

    @ViewBuilder
    private var songsSection: some View {
        Section {
            if store.isLoadingLibrary && store.librarySongs.isEmpty {
                ProgressView("正在加载曲目...")
            } else if store.librarySongs.isEmpty {
                Text("暂无曲目，可下拉刷新或在搜索页按名称查找")
                    .foregroundStyle(DeviceInformationStyle.note)
            } else {
                if let first = store.librarySongs.first {
                    Button {
                        onLaunchPlayback(first, store.librarySongs, true)
                    } label: {
                        Label("播放全部（\(store.librarySongs.count) 首）", systemImage: "play.fill")
                            .foregroundStyle(AppTheme.accentText)
                    }
                }
                ForEach(store.librarySongs) { song in
                    NavidromeSongRow(
                        store: store,
                        song: song,
                        onPlay: { onPlaySong(song, store.librarySongs) },
                        onInsertNext: { onInsertNext([song]) },
                        onAppend: { onAppend([song]) }
                    )
                }
                if store.hasMoreSongs {
                    Button {
                        Task { await store.loadMoreSongs() }
                    } label: {
                        HStack {
                            Spacer()
                            if store.isLoadingMoreSongs { ProgressView() } else { Text("加载更多歌曲") }
                            Spacer()
                        }
                    }
                    .disabled(store.isLoadingMoreSongs)
                }
            }
        } header: {
            NastartSectionHeader40(title: "全部歌曲（\(store.librarySongs.count)\(store.hasMoreSongs ? "+" : "")）")
        }
        .nastartListSection()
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
                                    store.albumSort == sortType ? AppTheme.softAccent : AppTheme.pillFill,
                                    in: Capsule()
                                )
                                .foregroundStyle(store.albumSort == sortType ? AppTheme.accentText : AppTheme.primaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .nastartListSection()

        Section {
            if store.isLoadingLibrary && store.albums.isEmpty {
                ProgressView("正在加载专辑...")
            } else if store.albums.isEmpty {
                Text("暂无专辑")
                    .foregroundStyle(DeviceInformationStyle.note)
            } else {
                ForEach(store.albums) { album in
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
                                .foregroundStyle(DeviceInformationStyle.note)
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
        } header: {
            NastartSectionHeader40(title: "专辑（\(store.albums.count)）")
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var artistsSection: some View {
        Section {
            if store.isLoadingLibrary && store.artists.isEmpty {
                ProgressView("正在加载艺术家...")
            } else if store.artists.isEmpty {
                Text("暂无艺术家")
                    .foregroundStyle(DeviceInformationStyle.note)
            } else {
                ForEach(store.artists) { artist in
                    NavigationLink {
                        NavidromeArtistDetailView(
                            store: store,
                            artist: artist,
                            onLaunchPlayback: onLaunchPlayback,
                            onInsertNext: onInsertNext,
                            onAppend: onAppend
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
                                        .foregroundStyle(DeviceInformationStyle.note)
                                }
                            }
                        }
                    }
                    .accessibilityIdentifier("navidrome.category.artist." + artist.name)
                }
            }
        } header: {
            NastartSectionHeader40(title: "艺术家（\(store.artists.count)）")
        }
        .nastartListSection()
    }

    @ViewBuilder
    private var playlistsSection: some View {
        Section {
            if store.isLoadingLibrary && store.playlists.isEmpty {
                ProgressView("正在加载歌单...")
            } else if store.playlists.isEmpty {
                Text("暂无歌单")
                    .foregroundStyle(DeviceInformationStyle.note)
            } else {
                ForEach(store.playlists) { playlist in
                    NavigationLink {
                        NavidromePlaylistDetailView(
                            store: store,
                            playlist: playlist,
                            onLaunchPlayback: onLaunchPlaylistPlayback,
                            onInsertNext: onInsertNext,
                            onAppend: onAppend
                        )
                    } label: {
                        HStack(spacing: 12) {
                            SubsonicPlaylistCollageThumb(store: store, playlist: playlist, size: 48, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(AudioDisplayText.simplified(playlist.name))
                                    .font(.headline)
                                    .lineLimit(1)
                                Text(
                                    [
                                        playlist.songCount.map { "\($0) 首" },
                                        playlist.duration.map { NavidromeLibraryView.clockText(Double($0)) }
                                    ]
                                    .compactMap { $0 }
                                    .joined(separator: " · ")
                                )
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                            }
                        }
                    }
                    .accessibilityIdentifier("navidrome.category.playlist." + playlist.name)
                }
            }
        } header: {
            NastartSectionHeader40(title: "歌单（\(store.playlists.count)）")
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
                        .foregroundStyle(DeviceInformationStyle.note)
                }
                .nastartListSection()
            }
            if !result.songs.isEmpty {
                Section {
                    ForEach(result.songs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { onPlaySong(song, result.songs) },
                            onInsertNext: { onInsertNext([song]) },
                            onAppend: { onAppend([song]) }
                        )
                    }
                } header: {
                    NastartSectionHeader40(title: "单曲（\(result.songs.count)）")
                }
                .nastartListSection()
            }
            if !result.albums.isEmpty {
                Section {
                    ForEach(result.albums) { album in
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
                                SubsonicArtworkThumb(store: store, coverArtID: album.coverArt, size: 46)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(AudioDisplayText.simplified(album.name)).font(.headline)
                                    if let artist = album.artist {
                                        Text(AudioDisplayText.simplified(artist)).font(.caption).foregroundStyle(DeviceInformationStyle.note)
                                    }
                                }
                            }
                        }
                    }
                } header: {
                    NastartSectionHeader40(title: "专辑（\(result.albums.count)）")
                }
                .nastartListSection()
            }
            if !result.artists.isEmpty {
                Section {
                    ForEach(result.artists) { artist in
                        NavigationLink {
                            NavidromeArtistDetailView(
                                store: store,
                                artist: artist,
                                onLaunchPlayback: onLaunchPlayback,
                                onInsertNext: onInsertNext,
                                onAppend: onAppend
                            )
                        } label: {
                            Label(AudioDisplayText.simplified(artist.name), systemImage: "person.wave.2")
                        }
                    }
                } header: {
                    NastartSectionHeader40(title: "艺术家（\(result.artists.count)）")
                }
                .nastartListSection()
            }
        }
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
    @State private var searchText = ""
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var pendingResumePrompt: NavidromePendingSongResume?

    var body: some View {
        let query = AudioCollectionQuery(searchText)
        let visibleSongs = songs.filter { query.matches($0.title, $0.artist, $0.album) }
        NastartStackedPage { leadingWidth in
            HStack(alignment: .top, spacing: 0) {
                if let leadingWidth {
                    ScrollView {
                        albumSummary(vertical: true)
                            .padding(MediaInformationPageLayout.edge)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .nastartStackedGroup()
                            .padding(MediaInformationPageLayout.edge)
                    }
                    .frame(width: leadingWidth)
                    .accessibilityIdentifier("navidrome.album.stacked.summary")
                }
                trackList(query: query, visibleSongs: visibleSongs, includesSummary: leadingWidth == nil)
            }
        }
        .scrollContentBackground(.hidden)
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(AudioDisplayText.simplified(album.name))
        .searchable(text: $searchText, prompt: Text("audio.collection.search.tracks"))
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

    private func trackList(query: AudioCollectionQuery, visibleSongs: [SubsonicSong], includesSummary: Bool) -> some View {
        List {
            if includesSummary {
                Section { albumSummary(vertical: false) }.nastartListSection()
            }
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
                Section {
                    if query.isActive, visibleSongs.isEmpty {
                        Text("audio.collection.search.no_matches").foregroundStyle(DeviceInformationStyle.note)
                    }
                    ForEach(visibleSongs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { handleSongTap(song) },
                            onInsertNext: { onInsertNext([song]) },
                            onAppend: { onAppend([song]) }
                        )
                    }
                } header: {
                    NastartSectionHeader40(title: "曲目（\(visibleSongs.count)）")
                }
                .nastartListSection()
            }
        }
        .nastartListTopMargin()
        .nastartPageList()
        .nastartStackedRoot()
    }

    private func albumSummary(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                              : AnyLayout(HStackLayout(spacing: 16))
        let currentAlbum = detailAlbum ?? album
        return layout {
            SubsonicArtworkThumb(store: store, coverArtID: currentAlbum.coverArt, size: vertical ? 144 : 96)
            VStack(alignment: .leading, spacing: 6) {
                Text(AudioDisplayText.simplified(currentAlbum.name))
                    .font(.title3.weight(vertical ? .regular : .bold))
                    .accessibilityAddTraits(.isHeader)
                if let artist = currentAlbum.artist {
                    Text(AudioDisplayText.simplified(artist)).font(.subheadline).foregroundStyle(DeviceInformationStyle.note)
                }
                if let first = songs.first {
                    let actions = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                           : AnyLayout(HStackLayout(spacing: AppTheme.controlSpacing))
                    actions {
                        Button("播放全部") { onLaunchPlayback(first, songs, true) }
                            .buttonStyle(NastartPillButtonStyle(size: .small, tone: .inverted))
                        Button("加入队列") { onAppend(songs) }
                            .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
                    }
                    .padding(.top, 4)
                }
            }
        }
        .padding(.vertical, 6)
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

    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @State private var albums: [SubsonicAlbum] = []
    @State private var searchText = ""
    @State private var isLoading = true
    @State private var errorMessage: String?

    private var isStacked: Bool {
        entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .commandCenter
    }

    var body: some View {
        let query = AudioCollectionQuery(searchText)
        let visibleAlbums = albums.filter { query.matches($0.name, $0.artist, $0.year.map(String.init)) }
        NastartStackedPage { leadingWidth in
            HStack(alignment: .top, spacing: 0) {
                if let leadingWidth {
                    ScrollView {
                        artistSummary(albumCount: visibleAlbums.count, vertical: true)
                            .padding(MediaInformationPageLayout.edge)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .nastartStackedGroup()
                            .padding(MediaInformationPageLayout.edge)
                    }
                    .frame(width: leadingWidth)
                    .accessibilityIdentifier("navidrome.artist.stacked.summary")
                }
                albumsList(query: query, visibleAlbums: visibleAlbums, includesSummary: isStacked && leadingWidth == nil)
            }
        }
        .scrollContentBackground(.hidden)
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(AudioDisplayText.simplified(artist.name))
        .searchable(text: $searchText, prompt: Text("audio.collection.search.albums"))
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

    private func albumsList(query: AudioCollectionQuery, visibleAlbums: [SubsonicAlbum], includesSummary: Bool) -> some View {
        List {
            if includesSummary {
                Section {
                    artistSummary(albumCount: visibleAlbums.count, vertical: false)
                }
                .nastartListSection()
            }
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
                Section {
                    if query.isActive, visibleAlbums.isEmpty {
                        Text("audio.collection.search.no_matches").foregroundStyle(DeviceInformationStyle.note)
                    }
                    ForEach(visibleAlbums) { album in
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
                                    .foregroundStyle(DeviceInformationStyle.note)
                                }
                            }
                        }
                        .accessibilityIdentifier("navidrome.artist.album." + album.name)
                    }
                } header: {
                    NastartSectionHeader40(title: "专辑（\(visibleAlbums.count)）")
                }
                .nastartListSection()
            }
        }
        .nastartPageList()
        .nastartStackedRoot()
    }

    private func artistSummary(albumCount: Int, vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                              : AnyLayout(HStackLayout(spacing: 16))
        let resolvedCount = isLoading ? (artist.albumCount ?? albumCount) : albumCount
        return layout {
            SubsonicArtworkThumb(
                store: store,
                coverArtID: artist.coverArt ?? albums.first?.coverArt,
                size: vertical ? 144 : 84,
                fallbackSymbol: "person.wave.2"
            )
            VStack(alignment: .leading, spacing: 6) {
                Text(AudioDisplayText.simplified(artist.name))
                    .font(.title3.weight(vertical ? .regular : .bold))
                    .accessibilityAddTraits(.isHeader)
                Text("艺术家 · \(resolvedCount) 张专辑")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
            }
        }
        .padding(.vertical, 6)
    }
}

private struct NavidromePlaylistDetailView: View {
    @ObservedObject var store: NavidromeStore
    let playlist: SubsonicPlaylist
    let onLaunchPlayback: (SubsonicSong, [SubsonicSong], Bool) -> Void
    let onInsertNext: ([SubsonicSong]) -> Void
    let onAppend: ([SubsonicSong]) -> Void

    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var entitlement: EntitlementStore
    @State private var songs: [SubsonicSong] = []
    @State private var searchText = ""
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var pendingResumePrompt: NavidromePendingSongResume?

    private var isStacked: Bool {
        entitlement.effectiveLaunchpadTheme(appearance.launchpadTheme) == .commandCenter
    }

    var body: some View {
        let query = AudioCollectionQuery(searchText)
        let visibleSongs = songs.filter { query.matches($0.title, $0.artist, $0.album) }
        NastartStackedPage { leadingWidth in
            HStack(alignment: .top, spacing: 0) {
                if let leadingWidth {
                    ScrollView {
                        playlistSummary(vertical: true)
                            .padding(MediaInformationPageLayout.edge)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .nastartStackedGroup()
                            .padding(MediaInformationPageLayout.edge)
                    }
                    .frame(width: leadingWidth)
                    .accessibilityIdentifier("navidrome.playlist.stacked.summary")
                }
                trackList(query: query, visibleSongs: visibleSongs, includesSummary: leadingWidth == nil)
            }
        }
        .scrollContentBackground(.hidden)
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(AudioDisplayText.simplified(playlist.name))
        .searchable(text: $searchText, prompt: Text("audio.collection.search.tracks"))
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

    private func trackList(query: AudioCollectionQuery, visibleSongs: [SubsonicSong], includesSummary: Bool) -> some View {
        List {
            if includesSummary {
                if isStacked {
                    Section {
                        playlistSummary(vertical: false)
                    }
                    .nastartListSection()
                } else if !songs.isEmpty {
                    Section {
                        HStack(spacing: 12) {
                            Button("播放全部") {
                                if let first = songs.first {
                                    onLaunchPlayback(first, songs, true)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("navidrome.playlist.play_all")
                            Button("全部加入队列") {
                                onAppend(songs)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .nastartListSection()
                }
            }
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
                Section {
                    if query.isActive, visibleSongs.isEmpty {
                        Text("audio.collection.search.no_matches").foregroundStyle(DeviceInformationStyle.note)
                    }
                    ForEach(visibleSongs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { handleSongTap(song) },
                            onInsertNext: { onInsertNext([song]) },
                            onAppend: { onAppend([song]) }
                        )
                    }
                } header: {
                    NastartSectionHeader40(title: "曲目（\(visibleSongs.count)）")
                }
                .nastartListSection()
            }
        }
        .nastartPageList()
        .nastartStackedRoot()
    }

    private func playlistSummary(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                              : AnyLayout(HStackLayout(spacing: 16))
        let count = isLoading ? (playlist.songCount ?? songs.count) : songs.count
        let totalDuration = songs.compactMap(\.duration).reduce(0, +)
        let resolvedDuration = totalDuration > 0 ? totalDuration : (playlist.duration ?? 0)
        let metadata = [
            "\(count) 首曲目",
            resolvedDuration > 0 ? NavidromeLibraryView.clockText(Double(resolvedDuration)) : nil
        ]
        .compactMap { $0 }
        .joined(separator: " · ")

        return layout {
            SubsonicPlaylistCollageThumb(store: store, playlist: playlist, size: vertical ? 144 : 88, cornerRadius: 12)
            VStack(alignment: .leading, spacing: 6) {
                Text(AudioDisplayText.simplified(playlist.name))
                    .font(.title3.weight(vertical ? .regular : .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(metadata)
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                if let first = songs.first {
                    let actions = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                           : AnyLayout(HStackLayout(spacing: AppTheme.controlSpacing))
                    actions {
                        Button("播放全部") { onLaunchPlayback(first, songs, true) }
                            .buttonStyle(NastartPillButtonStyle(size: .small, tone: .inverted))
                            .accessibilityIdentifier("navidrome.playlist.play_all")
                        Button("加入队列") { onAppend(songs) }
                            .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
                    }
                    .padding(.top, 4)
                }
            }
        }
        .padding(.vertical, 6)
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
    @State private var showingPlaylistSheet = false

    private var isStarred: Bool { store.isFavorite(song.id) }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onPlay) {
                HStack(spacing: 12) {
                    SubsonicArtworkThumb(store: store, coverArtID: song.coverArt, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(AudioDisplayText.preferred(song.title))
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            Text(AudioDisplayText.preferred(song.displayArtist))
                            if let badge = song.formatBadgeText {
                                Text("·")
                                Text(badge)
                            }
                            if let resume = store.savedResumeSeconds(for: song) {
                                Text("· 续播 \(NavidromeLibraryView.clockText(resume))")
                                    .foregroundStyle(AppTheme.accentText)
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .lineLimit(1)
                    }
                    Spacer()
                    if let duration = song.duration, duration > 0 {
                        Text(NavidromeLibraryView.clockText(Double(duration)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button("立即播放", systemImage: "play.fill", action: onPlay)
                Button("下一首播放", systemImage: "text.insert", action: onInsertNext)
                Button("加入队列末尾", systemImage: "text.append", action: onAppend)
                Divider()
                Button(
                    isStarred ? "取消喜欢（同步至服务）" : "喜欢（同步至服务）",
                    systemImage: isStarred ? "heart.fill" : "heart"
                ) {
                    Task { _ = await store.toggleFavorite(for: song) }
                }
                Button("加入歌单…", systemImage: "text.badge.plus") {
                    showingPlaylistSheet = true
                }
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
            Divider()
            Button(
                isStarred ? "取消喜欢（同步至服务）" : "喜欢（同步至服务）",
                systemImage: isStarred ? "heart.fill" : "heart"
            ) {
                Task { _ = await store.toggleFavorite(for: song) }
            }
            Button("加入歌单…", systemImage: "text.badge.plus") {
                showingPlaylistSheet = true
            }
        }
        .sheet(isPresented: $showingPlaylistSheet) {
            NavidromePlaylistPickerSheet(store: store, song: song)
        }
    }
}

private struct NavidromePlaylistPickerSheet: View {
    @ObservedObject var store: NavidromeStore
    let song: SubsonicSong
    @Environment(\.dismiss) private var dismiss
    @State private var playlists: [SubsonicPlaylist] = []
    @State private var loading = true
    @State private var writingID: String?
    @State private var statusMessage: String?
    @State private var newPlaylistName = ""
    @State private var isCreating = false
    @State private var pendingCreatedOption: AudioEditablePlaylistOption?

    var body: some View {
        NavigationStack {
            List {
                if let statusMessage {
                    Section {
                        Text(statusMessage)
                            .font(.subheadline)
                            .accessibilityIdentifier("navidrome.playlist.picker.status")
                    }
                }
                Section("＋ 新建 Navidrome 歌单并加入") {
                    HStack(spacing: 10) {
                        TextField("输入新歌单名称", text: $newPlaylistName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("navidrome.playlist.picker.create_name")
                        Button {
                            Task {
                                isCreating = true
                                let targetName = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                                let outcome = await store.createPlaylistAndAddSong(
                                    song,
                                    named: targetName,
                                    existingCreatedPlaylist: pendingCreatedOption.map {
                                        SubsonicPlaylist(id: $0.id, name: $0.name, owner: store.session?.username, songCount: $0.songCount)
                                    }
                                )
                                isCreating = false
                                switch outcome {
                                case .added(let opt, let count):
                                    pendingCreatedOption = nil
                                    newPlaylistName = ""
                                    playlists = await store.editablePlaylists()
                                    statusMessage = AudioPlaylistWriteFeedback.added(playlistName: opt.name, trackCount: count).message
                                case .createdNeedsAddRetry(let opt, let reason):
                                    pendingCreatedOption = opt
                                    playlists = await store.editablePlaylists()
                                    statusMessage = "已创建歌单「\(opt.name)」，但加入当前曲目失败：\(reason)"
                                case .readOnly:
                                    pendingCreatedOption = nil
                                    statusMessage = AudioPlaylistWriteFeedback.readOnly.message
                                case .accountChanged:
                                    pendingCreatedOption = nil
                                    statusMessage = AudioPlaylistWriteFeedback.accountChanged.message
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
                        .disabled(isCreating || writingID != nil
                            || newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("navidrome.playlist.picker.create_submit")
                    }
                    if let pendingCreatedOption {
                        Button {
                            Task {
                                isCreating = true
                                let outcome = await store.createPlaylistAndAddSong(
                                    song,
                                    named: pendingCreatedOption.name,
                                    existingCreatedPlaylist: SubsonicPlaylist(
                                        id: pendingCreatedOption.id,
                                        name: pendingCreatedOption.name,
                                        owner: store.session?.username,
                                        songCount: pendingCreatedOption.songCount
                                    )
                                )
                                isCreating = false
                                switch outcome {
                                case .added(let opt, let count):
                                    self.pendingCreatedOption = nil
                                    playlists = await store.editablePlaylists()
                                    statusMessage = AudioPlaylistWriteFeedback.added(playlistName: opt.name, trackCount: count).message
                                case .createdNeedsAddRetry(_, let reason):
                                    statusMessage = "仅重试加入「\(pendingCreatedOption.name)」仍失败：\(reason)"
                                case .readOnly:
                                    self.pendingCreatedOption = nil
                                    statusMessage = AudioPlaylistWriteFeedback.readOnly.message
                                case .accountChanged:
                                    self.pendingCreatedOption = nil
                                    statusMessage = AudioPlaylistWriteFeedback.accountChanged.message
                                case .failed(let reason):
                                    statusMessage = reason
                                }
                            }
                        } label: {
                            Label("仅重试加入「\(pendingCreatedOption.name)」（不重复建表）", systemImage: "arrow.clockwise")
                                .foregroundStyle(.orange)
                        }
                        .disabled(isCreating || writingID != nil)
                        .accessibilityIdentifier("navidrome.playlist.picker.retry_add")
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
                        Text("暂无归属当前账号的可写歌单（可在上方新建）")
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                } else {
                    Section("选择 Navidrome 歌单") {
                        ForEach(playlists) { playlist in
                            Button {
                                Task {
                                    writingID = playlist.id
                                    let result = await store.addSong(song, to: playlist)
                                    writingID = nil
                                    statusMessage = result.message
                                }
                            } label: {
                                HStack {
                                    Label(AudioDisplayText.preferred(playlist.name), systemImage: "music.note.list")
                                    Spacer()
                                    if writingID == playlist.id { ProgressView() }
                                }
                            }
                            .disabled(writingID != nil || isCreating)
                        }
                    }
                }
            }
            .navigationTitle("加入歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .task {
            loading = true
            playlists = await store.editablePlaylists()
            loading = false
        }
    }
}

private struct SubsonicArtworkThumb: View {
    @ObservedObject var store: NavidromeStore
    let coverArtID: String?
    var size: CGFloat? = 44
    var cornerRadius: CGFloat? = nil
    var fallbackSymbol: String = "music.note"

    @State private var image: UIImage?

    private var resolvedRadius: CGFloat {
        if let cornerRadius { return cornerRadius }
        return (size ?? 72) * 0.18
    }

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
                        .font(.system(size: (size ?? 68) * 0.36, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: resolvedRadius, style: .continuous))
        .task(id: coverArtID) {
            image = await store.coverArtwork(for: coverArtID)
        }
    }
}

private struct SubsonicPlaylistCollageThumb: View {
    @ObservedObject var store: NavidromeStore
    let playlist: SubsonicPlaylist
    var size: CGFloat? = nil
    var cornerRadius: CGFloat = 14

    var body: some View {
        let coverIDs = store.playlistCollageCoverIDs(for: playlist)
        AudioPlaylistCollageArtwork(items: coverIDs) { coverID in
            SubsonicArtworkThumb(store: store, coverArtID: coverID, size: nil, cornerRadius: 0)
        } placeholder: {
            ZStack {
                Color.secondary.opacity(0.14)
                Image(systemName: "music.note.list")
                    .font(.system(size: (size ?? 68) * 0.36, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

private struct NavidromeFavoritesCollectionView: View {
    @ObservedObject var store: NavidromeStore
    let onLaunchPlayback: (SubsonicSong, [SubsonicSong], Bool) -> Void
    let onInsertNext: ([SubsonicSong]) -> Void
    let onAppend: ([SubsonicSong]) -> Void

    var body: some View {
        let songs = store.favoriteSongs
        List {
            Section {
                Text("当前歌单由 Navidrome / Subsonic 账号实时星标同步；取消星标后将在刷新或重进时更新。")
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
            }
            .nastartListSection()

            if songs.isEmpty {
                Section {
                    NastartEmptyStateCard(
                        symbol: "heart",
                        title: "当前账号暂无已标星歌曲",
                        message: "在播放页或曲目操作中点击喜欢，将同步至当前 Navidrome 账号"
                    )
                    .accessibilityIdentifier("navidrome.favorites.empty")
                }
                .nastartListSection()
            } else {
                if let first = songs.first {
                    Section {
                        Button {
                            onLaunchPlayback(first, songs, true)
                        } label: {
                            Label("全部播放（\(songs.count) 首）", systemImage: "play.fill")
                                .foregroundStyle(AppTheme.accentText)
                        }
                        .accessibilityIdentifier("navidrome.favorites.play_all")
                    }
                    .nastartListSection()
                }
                Section {
                    ForEach(songs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { onLaunchPlayback(song, songs, !song.allowsListResume) },
                            onInsertNext: { onInsertNext([song]) },
                            onAppend: { onAppend([song]) }
                        )
                    }
                } header: {
                    NastartSectionHeader40(title: "服务端收藏（\(songs.count)）")
                }
                .nastartListSection()
            }
        }
        .nastartInlineStackedPageList()
        .navigationTitle("我喜欢")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await store.loadOverview()
        }
    }
}

private struct NavidromeRecentCollectionView: View {
    @ObservedObject var store: NavidromeStore
    let onLaunchPlayback: (SubsonicSong, [SubsonicSong]) -> Void
    let onInsertNext: ([SubsonicSong]) -> Void
    let onAppend: ([SubsonicSong]) -> Void

    var body: some View {
        let songs = store.recentSongs
        List {
            Section {
                Text("轻量记录近期播放曲目；普通歌曲默认从头开始播放，不恢复强制断点。")
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
            }
            .nastartListSection()

            if songs.isEmpty {
                Section {
                    NastartEmptyStateCard(
                        symbol: "clock.arrow.circlepath",
                        title: "暂无最近播放记录",
                        message: "从任意专辑、歌单或曲库播放音乐后，将按当前账号留存快捷入口"
                    )
                    .accessibilityIdentifier("navidrome.recent.empty")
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
                        .accessibilityIdentifier("navidrome.recent.play_all")
                    }
                    .nastartListSection()
                }
                Section {
                    ForEach(songs) { song in
                        NavidromeSongRow(
                            store: store,
                            song: song,
                            onPlay: { onLaunchPlayback(song, songs) },
                            onInsertNext: { onInsertNext([song]) },
                            onAppend: { onAppend([song]) }
                        )
                    }
                } header: {
                    NastartSectionHeader40(title: "最近播放（\(songs.count)）")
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
                        .accessibilityIdentifier("navidrome.recent.clear")
                }
            }
        }
    }
}
