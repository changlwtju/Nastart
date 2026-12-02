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

/// Manages explicit Audio Station authorization, pass-through settings, and catalog loading.
@MainActor
final class AudioStationStore: ObservableObject {
    @Published private(set) var session: AudioStationSession?
    @Published private(set) var isAuthorizing = false
    @Published private(set) var isLoadingContent = false
    @Published private(set) var errorMessage: String?
    @Published var passthrough: AudioStationPassthroughPreferences {
        didSet { passthrough.save() }
    }
    @Published var selectedTab: AudioStationTab = .albums
    @Published var searchText = ""
    @Published private(set) var albums: [AudioStationAlbum] = []
    @Published private(set) var songs: [AudioStationSong] = []
    @Published private(set) var artists: [AudioStationArtist] = []
    @Published private(set) var playlists: [AudioStationPlaylist] = []
    @Published private(set) var folderBreadcrumbs: [AudioStationFolderEntry] = []
    @Published private(set) var folderEntries: [AudioStationFolderEntry] = []
    @Published private(set) var hasMoreActiveTab = false
    @Published private(set) var isLoadingMore = false

    private static let pageSize = 200
    private static let maxCollectionPages = 20

    let initialServer: URL?
    let allowsSelfSignedCertificates: Bool
    private var authorizationTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private nonisolated(unsafe) var cachedURLSession: URLSession?
    private var cachedURLSessionKey: String?

    init(initialServer: URL? = nil, allowsSelfSignedCertificates: Bool = false) {
        self.initialServer = initialServer
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.passthrough = AudioStationPassthroughPreferences.load()
    }

    deinit {
        cachedURLSession?.finishTasksAndInvalidate()
    }

    var effectiveDeliveryMode: AudioStationDeliveryMode {
        let isCellular = PlaybackNetworkObserver.shared.snapshot().playbackContext?.networkClass == .cellular
        return passthrough.effectiveMode(isCellularNetwork: isCellular)
    }

    func verifyUsingNAS(_ dsmSession: DSMSession?) async {
        guard let dsmSession else {
            errorMessage = nil
            return
        }
        let targetURL = initialServer ?? dsmSession.baseURL
        isAuthorizing = true
        errorMessage = nil
        defer { isAuthorizing = false }
        do {
            let client = makeClient(for: targetURL, dsmSession: dsmSession)
            let verified = try await client.verifySession(
                baseURL: targetURL,
                sid: dsmSession.sid,
                username: dsmSession.account
            )
            session = verified
            await loadActiveTab()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signInStandalone(serverText: String, username: String, password: String, otp: String, dsmSession: DSMSession?) async {
        guard let url = normalizeURL(serverText) else {
            errorMessage = AudioStationError.invalidAddress.localizedDescription
            return
        }
        isAuthorizing = true
        errorMessage = nil
        defer { isAuthorizing = false }
        do {
            let client = makeClient(for: url, dsmSession: dsmSession)
            let verified = try await client.signIn(
                baseURL: url,
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                otpCode: otp
            )
            session = verified
            await loadActiveTab()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func disconnect() {
        authorizationTask?.cancel()
        loadTask?.cancel()
        invalidateCachedSession()
        session = nil
        albums = []
        songs = []
        artists = []
        playlists = []
        folderEntries = []
        folderBreadcrumbs = []
        hasMoreActiveTab = false
        isLoadingMore = false
        errorMessage = nil
    }

    private func invalidateCachedSession() {
        cachedURLSession?.finishTasksAndInvalidate()
        cachedURLSession = nil
        cachedURLSessionKey = nil
    }

    func loadActiveTab() async {
        guard let session else { return }
        isLoadingContent = true
        errorMessage = nil
        hasMoreActiveTab = false
        defer { isLoadingContent = false }
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let pageSize = Self.pageSize
        do {
            switch selectedTab {
            case .albums:
                let page = try await client.albums(session, offset: 0, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                albums = page
                hasMoreActiveTab = page.count >= pageSize
            case .songs:
                let page = try await client.songs(session, offset: 0, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                songs = page
                hasMoreActiveTab = page.count >= pageSize
            case .artists:
                let page = try await client.artists(session, offset: 0, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                artists = page
                hasMoreActiveTab = page.count >= pageSize
            case .folders:
                let page = try await client.folders(session, id: folderBreadcrumbs.last?.id, offset: 0, limit: pageSize)
                folderEntries = page
                hasMoreActiveTab = page.count >= pageSize
            case .playlists:
                let page = try await client.playlists(session, offset: 0, limit: pageSize)
                playlists = page
                hasMoreActiveTab = page.count >= pageSize
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreActiveTab() async {
        guard let session, hasMoreActiveTab, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let pageSize = Self.pageSize
        do {
            switch selectedTab {
            case .albums:
                let page = try await client.albums(session, offset: albums.count, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                let seen = Set(albums.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                albums.append(contentsOf: added)
                hasMoreActiveTab = page.count >= pageSize && !added.isEmpty
            case .songs:
                let page = try await client.songs(session, offset: songs.count, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                let seen = Set(songs.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                songs.append(contentsOf: added)
                hasMoreActiveTab = page.count >= pageSize && !added.isEmpty
            case .artists:
                let page = try await client.artists(session, offset: artists.count, limit: pageSize, keyword: keyword.isEmpty ? nil : keyword)
                let seen = Set(artists.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                artists.append(contentsOf: added)
                hasMoreActiveTab = page.count >= pageSize && !added.isEmpty
            case .folders:
                let page = try await client.folders(session, id: folderBreadcrumbs.last?.id, offset: folderEntries.count, limit: pageSize)
                let seen = Set(folderEntries.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                folderEntries.append(contentsOf: added)
                hasMoreActiveTab = page.count >= pageSize && !added.isEmpty
            case .playlists:
                let page = try await client.playlists(session, offset: playlists.count, limit: pageSize)
                let seen = Set(playlists.map(\.id))
                let added = page.filter { !seen.contains($0.id) }
                playlists.append(contentsOf: added)
                hasMoreActiveTab = page.count >= pageSize && !added.isEmpty
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openFolder(_ folder: AudioStationFolderEntry) async {
        guard folder.isFolder else { return }
        folderBreadcrumbs.append(folder)
        await loadActiveTab()
    }

    func navigateFolderBreadcrumb(to index: Int?) async {
        if let index, folderBreadcrumbs.indices.contains(index) {
            folderBreadcrumbs = Array(folderBreadcrumbs.prefix(index + 1))
        } else {
            folderBreadcrumbs = []
        }
        await loadActiveTab()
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

    func loadAlbumSongs(_ album: AudioStationAlbum) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        return try await loadAllSongs { offset, limit in
            try await client.songs(session, offset: offset, limit: limit, album: album.name, albumArtist: album.albumArtist)
        }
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
        let client = makeClient(for: session.baseURL, dsmSession: nil)
        return try await client.playlistSongs(session, playlistID: playlist.id)
    }

    func coverURL(for songID: String) -> URL? {
        guard let session else { return nil }
        return AudioStationClient(session: .shared).coverURL(session, songID: songID)
    }

    func albumCoverURL(for album: AudioStationAlbum) -> URL? {
        guard let session else { return nil }
        return AudioStationClient(session: .shared).albumCoverURL(session, album: album)
    }

    func makeSession(for baseURL: URL, dsmSession: DSMSession?) -> URLSession {
        let trust = allowsSelfSignedCertificates || ServiceCertificatePolicy.allowsBypass(for: baseURL, session: dsmSession)
        let key = "\(baseURL.scheme ?? "")://\(baseURL.host ?? ""):\(baseURL.port ?? -1)|\(trust)"
        if let existing = cachedURLSession, cachedURLSessionKey == key {
            return existing
        }
        invalidateCachedSession()
        let delegate = FilePreviewTrustDelegate(trustedHost: baseURL.host, allowsSelfSignedCertificates: trust)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        let created = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        cachedURLSession = created
        cachedURLSessionKey = key
        return created
    }

    private func makeClient(for baseURL: URL, dsmSession: DSMSession?) -> AudioStationClient {
        let urlSession = makeSession(for: baseURL, dsmSession: dsmSession)
        return AudioStationClient { request in
            let (data, response) = try await urlSession.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw AudioStationError.invalidResponse
            }
            return (data, http)
        }
    }

    func playbackQueue(
        from list: [AudioStationSong],
        selected: AudioStationSong,
        playFromBeginning: Bool,
        dsmSession: DSMSession?
    ) -> (queue: MediaPlaybackQueue, initial: PreparedFolderPlayback)? {
        guard let session else { return nil }
        let client = AudioStationClient(session: .shared)
        let mode = effectiveDeliveryMode
        let trustSelfSigned = allowsSelfSignedCertificates
            || ServiceCertificatePolicy.allowsBypass(for: session.baseURL, session: dsmSession)
        let isPrivate = NetworkHostClassifier.isPrivate(session.baseURL.host)
        var requests: [MediaPlaybackRequest] = []
        var startingIndex = 0

        for song in list {
            guard let streamURL = client.streamURL(session, songID: song.id, mode: mode) else { continue }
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
            let timeline = isSelected
                ? LocalPlaybackResumeStore.shared.initialTimeline(for: resumeKey, playsFromBeginning: playFromBeginning)
                : (initialPosition: Double?(nil), durationSeconds: song.durationSeconds)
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
                audioArtworkURL: client.coverURL(session, songID: song.id),
                localResumeKey: resumeKey
            ))
        }
        guard !requests.isEmpty, requests.indices.contains(startingIndex) else { return nil }
        let queue = MediaPlaybackQueue(requests: requests, startingIndex: startingIndex)
        return (queue, PreparedFolderPlayback(requests[startingIndex]))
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
        guard let entry = LocalPlaybackResumeStore.shared.entry(for: key), entry.positionSeconds > 0 else {
            return nil
        }
        return entry.positionSeconds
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
    @StateObject private var store: AudioStationStore

    @State private var serverInput = ""
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var otpInput = ""
    @State private var pendingPlayContext: AudioStationPendingSongSelection?
    @State private var showMoreMenu = false

    init(initialServer: URL? = nil, allowsSelfSignedCertificates: Bool = false) {
        _store = StateObject(wrappedValue: AudioStationStore(
            initialServer: initialServer,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
        ))
    }

    var body: some View {
        Group {
            if let session = store.session {
                libraryContent(session: session)
            } else {
                connectView
            }
        }
        .nastartPageTheme()
        .navigationTitle("Audio Station")
        .task(id: connection.dsmSession?.authenticationGeneration) {
            if serverInput.isEmpty, let base = store.initialServer ?? connection.dsmSession?.baseURL {
                serverInput = NetworkConnectionAddress.displayText(for: base) ?? base.absoluteString
            }
            if usernameInput.isEmpty, let account = connection.dsmSession?.account {
                usernameInput = account
            }
            if store.session == nil, let dsm = connection.dsmSession {
                await store.verifyUsingNAS(dsm)
            }
        }
        .audioStationResumeConfirmation(
            selection: $pendingPlayContext,
            launch: { song, queueList, fromBeginning in
                launchPlayback(song: song, in: queueList, fromBeginning: fromBeginning)
            }
        )
    }

    // MARK: - Authorization Gate

    private var connectView: some View {
        Form {
            Section("Audio Station 权限验证") {
                Text("将向 NAS 确认 Audio Station 套件可用性及当前账号的应用权限（SYNO.AudioStation.Info），不把 DSM 登录直接当作音乐授权。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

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
        .nastartReadableWidth()
    }

    // MARK: - Library Content

    private func libraryContent(session: AudioStationSession) -> some View {
        List {
            passthroughSettingsSection

            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AudioStationTab.allCases) { tab in
                            let selected = store.selectedTab == tab
                            Button {
                                guard store.selectedTab != tab else { return }
                                store.selectedTab = tab
                            } label: {
                                Text(LocalizedStringKey(tab.title))
                                    .font(AppTheme.capsuleFont)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .foregroundStyle(selected ? .white : AppTheme.primaryInk)
                                    .background(selected ? AppTheme.accentDeep : AppTheme.pillFill, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 2)
                }
                .onChange(of: store.selectedTab) { _ in
                    Task { await store.loadActiveTab() }
                }
            }
            .nastartListSection()

            if let errorMessage = store.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .font(.callout)
                }
                .nastartListSection()
            }

            if store.isLoadingContent {
                Section {
                    NastartSkeletonRows(rowCount: 3)
                }
                .nastartListSection()
            } else {
                switch store.selectedTab {
                case .albums:
                    albumsSection(session: session)
                case .folders:
                    foldersSection(session: session)
                case .songs:
                    songsSection(store.songs, title: "全部歌曲", session: session)
                case .artists:
                    artistsSection(session: session)
                case .playlists:
                    playlistsSection(session: session)
                }
                if store.hasMoreActiveTab {
                    Section {
                        Button {
                            Task { await store.loadMoreActiveTab() }
                        } label: {
                            HStack {
                                Spacer()
                                if store.isLoadingMore {
                                    ProgressView()
                                } else {
                                    Text("加载更多")
                                }
                                Spacer()
                            }
                        }
                        .disabled(store.isLoadingMore)
                    }
                    .nastartListSection()
                }
            }
        }
        .nastartReadableWidth()
        .searchable(text: $store.searchText, prompt: "搜索歌曲、歌手或专辑")
        .onSubmit {
            Task { await store.loadActiveTab() }
        }
        .refreshable {
            await store.loadActiveTab()
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    withAnimation(.easeOut(duration: 0.16)) { showMoreMenu.toggle() }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
            }
        }
        .overlay {
            NastartFloatingMenuOverlay(isPresented: $showMoreMenu, topOffset: 10) {
                if let version = session.version {
                    Text(verbatim: "Audio Station \(version)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                NastartFloatingMenuRow(title: "action.refresh", symbol: "arrow.clockwise") {
                    showMoreMenu = false
                    Task { await store.loadActiveTab() }
                }
                NastartFloatingMenuRow(title: "退出 Audio Station", symbol: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    showMoreMenu = false
                    store.disconnect()
                }
            }
        }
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
                    .foregroundStyle(store.effectiveDeliveryMode == .directPassthrough ? .green : AppTheme.accent)
                Text(store.effectiveDeliveryMode.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
                            title: AudioDisplayText.simplified(album.name),
                            subtitle: album.displayArtist.map(AudioDisplayText.simplified),
                            store: store,
                            dsmSession: connection.dsmSession,
                            loader: { try await store.loadAlbumSongs(album) },
                            onLaunchPlayback: { song, list, fromBeginning in
                                launchPlayback(song: song, in: list, fromBeginning: fromBeginning)
                            }
                        )
                    } label: {
                        HStack(spacing: 12) {
                            AudioStationCoverThumb(
                                url: store.albumCoverURL(for: album),
                                urlSession: store.makeSession(for: session.baseURL, dsmSession: connection.dsmSession)
                            )
                            VStack(alignment: .leading, spacing: 4) {
                                Text(AudioDisplayText.simplified(album.name))
                                    .font(.body.weight(.medium))
                                    .lineLimit(1)
                                if let subtitle = albumSubtitle(album) {
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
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
            entry.name.localizedCaseInsensitiveContains(query)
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
                            Button(crumb.name) {
                                Task { await store.navigateFolderBreadcrumb(to: index) }
                            }
                            .font(.caption.weight(.semibold))
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            if filteredFolderEntries.isEmpty && !store.isLoadingContent {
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
                            Label(entry.name, systemImage: "folder.fill")
                                .foregroundStyle(.primary)
                        }
                    } else if let song = entry.song {
                        songRow(song, in: folderSongs, session: session)
                    }
                }
            }
        } header: {
            Text(store.folderBreadcrumbs.last?.name ?? "音乐文件夹")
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
                        .foregroundStyle(AppTheme.accent)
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
                        title: AudioDisplayText.simplified(artist.name),
                        subtitle: "全部曲目",
                        store: store,
                        dsmSession: connection.dsmSession,
                        loader: { try await store.loadArtistSongs(artist) },
                        onLaunchPlayback: { song, list, fromBeginning in
                            launchPlayback(song: song, in: list, fromBeginning: fromBeginning)
                        }
                    )
                } label: {
                    Label(AudioDisplayText.simplified(artist.name), systemImage: "person.wave.2")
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
                            title: playlist.name,
                            subtitle: nil,
                            store: store,
                            dsmSession: connection.dsmSession,
                            loader: { try await store.loadPlaylistSongs(playlist) },
                            onLaunchPlayback: { song, list, fromBeginning in
                                launchPlayback(song: song, in: list, fromBeginning: fromBeginning)
                            }
                        )
                    } label: {
                        Label(playlist.name, systemImage: "music.note.list")
                    }
                }
            }
        }
        .nastartListSection()
    }

    private func songRow(_ song: AudioStationSong, in list: [AudioStationSong], session: AudioStationSession) -> some View {
        Button {
            handleSongTap(song, in: list)
        } label: {
            HStack(spacing: 12) {
                AudioStationCoverThumb(
                    url: store.coverURL(for: song.id),
                    urlSession: store.makeSession(for: session.baseURL, dsmSession: connection.dsmSession)
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text(AudioDisplayText.simplified(song.title))
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !song.displaySubtitle.isEmpty {
                        Text(AudioDisplayText.simplified(song.displaySubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(song.qualityBadge)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.effectiveDeliveryMode == .directPassthrough ? .green : AppTheme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.secondary.opacity(0.14), in: Capsule())
                    if let duration = song.durationSeconds {
                        Text(formatClock(duration))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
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

    private func launchPlayback(song: AudioStationSong, in list: [AudioStationSong], fromBeginning: Bool) {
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
            dsmSession: connection.dsmSession
        ) else { return }
        let deliveryMode = store.effectiveDeliveryMode
        let dsm = connection.dsmSession
        playbackHost.open(FolderPlaybackSession(
            queue: built.queue,
            initial: built.initial,
            prepare: { request, _ in
                PreparedFolderPlayback(request)
            }
        ))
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
            album.displayArtist.map(AudioDisplayText.simplified),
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
    @ObservedObject var store: AudioStationStore
    let dsmSession: DSMSession?
    let loader: () async throws -> [AudioStationSong]
    let onLaunchPlayback: (AudioStationSong, [AudioStationSong], Bool) -> Void

    @State private var songs: [AudioStationSong] = []
    @State private var searchQuery = ""
    @State private var loading = true
    @State private var errorMessage: String?
    @State private var pendingPlayContext: AudioStationPendingSongSelection?

    private var visibleSongs: [AudioStationSong] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return songs }
        return songs.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || ($0.artist?.localizedCaseInsensitiveContains(trimmed) == true)
                || ($0.album?.localizedCaseInsensitiveContains(trimmed) == true)
        }
    }

    var body: some View {
        List {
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
                if let first = visibleSongs.first {
                    Section {
                        Button {
                            onLaunchPlayback(first, visibleSongs, true)
                        } label: {
                            Label("播放全部（\(visibleSongs.count) 首） · \(store.effectiveDeliveryMode.badgeText)", systemImage: "play.fill")
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    .nastartListSection()
                }
                Section {
                    ForEach(visibleSongs) { song in
                        Button {
                            handleTrackTap(song)
                        } label: {
                            HStack(spacing: 12) {
                                Text(song.trackNumber.map { String(format: "%02d", $0) } ?? "—")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 24, alignment: .trailing)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(AudioDisplayText.simplified(song.title))
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    if let artist = song.artist {
                                        Text(AudioDisplayText.simplified(artist))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Text(song.qualityBadge)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(store.effectiveDeliveryMode == .directPassthrough ? .green : AppTheme.accent)
                            }
                        }
                    }
                }
                .nastartListSection()
            }
        }
        .nastartReadableWidth()
        .nastartPageTheme()
        .navigationTitle(title)
        .searchable(text: $searchQuery, prompt: "搜索曲目或艺术家")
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
    }

    private func handleTrackTap(_ song: AudioStationSong) {
        if let saved = store.savedResumeSeconds(for: song) {
            pendingPlayContext = AudioStationPendingSongSelection(song: song, queueList: songs, resumeSeconds: saved)
        } else {
            onLaunchPlayback(song, songs, false)
        }
    }
}

private struct AudioStationCoverThumb: View {
    let url: URL?
    let urlSession: URLSession
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.secondary.opacity(0.14))
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                Image(systemName: "music.note")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 44, height: 44)
        .task(id: url) {
            guard let url, image == nil else { return }
            guard let (data, response) = try? await urlSession.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  data.count <= 4 * 1_024 * 1_024,
                  let ui = UIImage(data: data) else { return }
            image = ui
        }
    }
}
