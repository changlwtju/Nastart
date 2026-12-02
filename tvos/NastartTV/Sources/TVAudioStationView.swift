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

    var id: String { rawValue }

    var title: String {
        switch self {
        case .albums: return "专辑"
        case .folders: return "文件夹"
        case .songs: return "全部歌曲"
        case .artists: return "艺术家"
        case .playlists: return "播放列表"
        }
    }
}

private struct TVAudioStationPlaybackSheet: Identifiable {
    let id = UUID()
    let requests: [TVAudioTrackRequest]
    let startingIndex: Int
}

@MainActor
private final class TVAudioStationStore: ObservableObject {
    @Published private(set) var session: AudioStationSession?
    @Published private(set) var isAuthorizing = false
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published var passthrough: AudioStationPassthroughPreferences {
        didSet { passthrough.save() }
    }
    @Published var tab: TVAudioStationTab = .albums
    @Published var keyword = ""
    @Published private(set) var albums: [AudioStationAlbum] = []
    @Published private(set) var songs: [AudioStationSong] = []
    @Published private(set) var artists: [AudioStationArtist] = []
    @Published private(set) var playlists: [AudioStationPlaylist] = []
    @Published private(set) var folderBreadcrumbs: [AudioStationFolderEntry] = []
    @Published private(set) var folderEntries: [AudioStationFolderEntry] = []

    let initialServer: URL?
    private var transportSession: URLSession

    init(initialServer: URL? = nil, transportSession: URLSession = .shared) {
        self.initialServer = initialServer
        self.transportSession = transportSession
        self.passthrough = AudioStationPassthroughPreferences.load()
    }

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
        isAuthorizing = true
        errorMessage = nil
        defer { isAuthorizing = false }
        do {
            let verified = try await AudioStationClient(session: transportSession).verifySession(
                baseURL: targetURL,
                sid: account.sid,
                username: account.user
            )
            session = verified
            await loadActiveTab()
        } catch {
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
        isAuthorizing = true
        errorMessage = nil
        defer { isAuthorizing = false }
        do {
            let verified = try await AudioStationClient(session: transportSession).signIn(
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
        session = nil
        albums = []
        songs = []
        artists = []
        playlists = []
        folderBreadcrumbs = []
        folderEntries = []
        errorMessage = nil
    }

    func loadActiveTab() async {
        guard let session else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        let client = AudioStationClient(session: transportSession)
        let search = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            switch tab {
            case .albums:
                albums = try await client.albums(session, keyword: search.isEmpty ? nil : search)
            case .songs:
                songs = try await client.songs(session, keyword: search.isEmpty ? nil : search)
            case .artists:
                artists = try await client.artists(session, keyword: search.isEmpty ? nil : search)
            case .folders:
                folderEntries = try await client.folders(session, id: folderBreadcrumbs.last?.id)
            case .playlists:
                playlists = try await client.playlists(session)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openFolder(_ entry: AudioStationFolderEntry) async {
        guard entry.isFolder else { return }
        folderBreadcrumbs.append(entry)
        await loadActiveTab()
    }

    func navigateFolder(to index: Int?) async {
        if let index, folderBreadcrumbs.indices.contains(index) {
            folderBreadcrumbs = Array(folderBreadcrumbs.prefix(index + 1))
        } else {
            folderBreadcrumbs = []
        }
        await loadActiveTab()
    }

    func songsForAlbum(_ album: AudioStationAlbum) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        return try await AudioStationClient(session: transportSession)
            .songs(session, album: album.name, albumArtist: album.albumArtist)
    }

    func songsForArtist(_ artist: AudioStationArtist) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        return try await AudioStationClient(session: transportSession)
            .songs(session, artist: artist.name)
    }

    func songsForPlaylist(_ playlist: AudioStationPlaylist) async throws -> [AudioStationSong] {
        guard let session else { return [] }
        return try await AudioStationClient(session: transportSession)
            .playlistSongs(session, playlistID: playlist.id)
    }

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
        guard let entry = LocalPlaybackResumeStore.shared.entry(for: key), entry.positionSeconds > 0 else {
            return nil
        }
        return entry.positionSeconds
    }

    func buildPlayback(
        from list: [AudioStationSong],
        selected: AudioStationSong,
        fromBeginning: Bool
    ) -> TVAudioStationPlaybackSheet? {
        guard let session else { return nil }
        let client = AudioStationClient(session: transportSession)
        let mode = passthrough.deliveryMode
        var requests: [TVAudioTrackRequest] = []
        var startingIndex = 0
        for song in list {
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
            let timeline = isSelected
                ? TVAudioFolderQueueBuilder.savedResumeTimeline(
                    for: key,
                    playsFromBeginning: fromBeginning,
                    resumeStore: .shared
                )
                : nil
            if isSelected {
                startingIndex = requests.count
            }
            requests.append(TVAudioTrackRequest(
                title: song.title + (ext.isEmpty ? "" : ".\(ext)"),
                url: url,
                fileExtension: ext,
                path: song.path,
                resumeKey: key,
                subtitleLyricsURL: client.lyricsURL(session, songID: song.id),
                artworkURL: client.coverURL(session, songID: song.id),
                durationSeconds: timeline?.duration ?? song.durationSeconds,
                byteLength: song.filesize,
                allowsSelfSignedCertificates: true,
                initialPosition: timeline?.position ?? 0
            ))
        }
        guard !requests.isEmpty else { return nil }
        return TVAudioStationPlaybackSheet(requests: requests, startingIndex: startingIndex)
    }
}

/// Apple TV Audio Station entry point inside "存储与媒体".
struct TVAudioStationEntry: View {
    @EnvironmentObject private var state: TVAppState
    @StateObject private var store: TVAudioStationStore
    @State private var serverInput = ""
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var otpInput = ""
    @State private var playback: TVAudioStationPlaybackSheet?
    @State private var resumePrompt: (song: AudioStationSong, list: [AudioStationSong], seconds: Double)?

    init(initialServer: URL? = nil) {
        _store = StateObject(wrappedValue: TVAudioStationStore(initialServer: initialServer))
    }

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
        .tvPageTheme()
        .task(id: state.nasAccount?.sid) {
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
        .fullScreenCover(item: $playback) { target in
            TVAudioPlayerView(
                requests: target.requests,
                startingIndex: target.startingIndex,
                client: dsmClient
            )
        }
        .confirmationDialog(
            resumePrompt.map { "继续播放《\($0.song.title)》？" } ?? "",
            isPresented: Binding(
                get: { resumePrompt != nil },
                set: { if !$0 { resumePrompt = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pending = resumePrompt {
                Button("继续播放（\(clockText(pending.seconds))）") {
                    playback = store.buildPlayback(from: pending.list, selected: pending.song, fromBeginning: false)
                }
                Button("从头播放") {
                    playback = store.buildPlayback(from: pending.list, selected: pending.song, fromBeginning: true)
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    // MARK: - Verification & Login View

    private var connectPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                TVPageHeading(
                    title: "Audio Station",
                    subtitle: "验证 Audio Station 套件与权限，开启大屏原声直通播放"
                )

                if let account = state.nasAccount {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("使用已连接 NAS 校验权限").font(TVType.section)
                        Text("当前地址：\(NetworkConnectionAddress.displayText(for: account.server) ?? account.server.absoluteString) · 账号：\(account.user)")
                            .font(TVType.caption)
                            .foregroundStyle(.secondary)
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
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(alignment: .bottom, spacing: 24) {
                    TVPageHeading(
                        title: "Audio Station",
                        subtitle: [
                            session.version.map { "版本 \($0)" },
                            store.passthrough.deliveryMode.title,
                        ].compactMap { $0 }.joined(separator: " · ")
                    )
                    Spacer()
                    Button {
                        store.cycleDeliveryMode()
                    } label: {
                        Label(store.passthrough.deliveryMode.badgeText,
                              systemImage: store.passthrough.deliveryMode == .directPassthrough ? "hifispeaker.fill" : "waveform")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(store.passthrough.deliveryMode == .directPassthrough ? .green : TVTheme.accent)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVTileStyle())
                    .accessibilityIdentifier("tv.audiostation.passthrough")

                    Button {
                        Task { await store.loadActiveTab() }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                            .font(.system(size: 22, weight: .medium))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVTileStyle())
                }
                .focusSection()

                HStack(spacing: 16) {
                    ForEach(TVAudioStationTab.allCases) { tab in
                        Button {
                            store.tab = tab
                            Task { await store.loadActiveTab() }
                        } label: {
                            Text(tab.title)
                                .font(store.tab == tab ? TVType.body.weight(.bold) : TVType.body.weight(.medium))
                                .foregroundStyle(store.tab == tab ? TVTheme.accent : .primary)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
                .focusSection()

                if store.tab == .songs || store.tab == .albums || store.tab == .artists {
                    HStack(spacing: 16) {
                        TextField("搜索歌曲、歌手或专辑", text: $store.keyword)
                            .onSubmit { Task { await store.loadActiveTab() } }
                        if !store.keyword.isEmpty {
                            Button("清除") {
                                store.keyword = ""
                                Task { await store.loadActiveTab() }
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }
                }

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
                    albumsGrid(session: session)
                case .folders:
                    foldersList
                case .songs:
                    songsList(store.songs, header: "全部歌曲（\(store.songs.count)）")
                case .artists:
                    artistsGrid
                case .playlists:
                    playlistsList
                }
            }
            .tvPageInsets()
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
                .foregroundStyle(.secondary)
        }
        .padding(28)
        .tvCardSurface(radius: TVLayout.radius)
    }

    private func albumsGrid(session: AudioStationSession) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 26), count: 4), spacing: 28) {
            ForEach(store.albums) { album in
                NavigationLink {
                    TVAudioStationCollectionPage(
                        title: AudioDisplayText.simplified(album.name),
                        subtitle: album.displayArtist.map(AudioDisplayText.simplified),
                        store: store,
                        loader: { try await store.songsForAlbum(album) },
                        onSelectSong: { song, list in handleSongTap(song, in: list) }
                    )
                } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        TVAudioStationCoverImage(
                            url: store.albumCoverURL(for: album),
                            urlSession: transportSession
                        )
                        .frame(height: 280)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        Text(AudioDisplayText.simplified(album.name))
                            .font(TVType.body.weight(.semibold))
                            .lineLimit(1)
                        Text(album.displayArtist.map(AudioDisplayText.simplified) ?? "未知艺术家")
                            .font(TVType.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(16)
                }
                .buttonStyle(TVTileStyle())
            }
        }
        .focusSection()
    }

    private var foldersList: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !store.folderBreadcrumbs.isEmpty {
                HStack(spacing: 14) {
                    Button("全部目录") {
                        Task { await store.navigateFolder(to: nil) }
                    }
                    .buttonStyle(TVTileStyle())
                    ForEach(Array(store.folderBreadcrumbs.enumerated()), id: \.element.id) { idx, crumb in
                        Text("/").foregroundStyle(.secondary)
                        Button(crumb.name) {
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
                            Text(entry.name).font(TVType.body.weight(.medium))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .padding(22)
                    }
                    .buttonStyle(TVTileStyle())
                } else if let song = entry.song {
                    songButton(song, in: folderSongs)
                }
            }
        }
    }

    private func songsList(_ list: [AudioStationSong], header: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(header).font(TVType.section)
                Spacer()
                if let first = list.first {
                    Button {
                        playback = store.buildPlayback(from: list, selected: first, fromBeginning: true)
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
                NavigationLink {
                    TVAudioStationCollectionPage(
                        title: AudioDisplayText.simplified(artist.name),
                        subtitle: "全部歌曲",
                        store: store,
                        loader: { try await store.songsForArtist(artist) },
                        onSelectSong: { song, list in handleSongTap(song, in: list) }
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
            }
        }
    }

    private var playlistsList: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(store.playlists) { playlist in
                NavigationLink {
                    TVAudioStationCollectionPage(
                        title: playlist.name,
                        subtitle: nil,
                        store: store,
                        loader: { try await store.songsForPlaylist(playlist) },
                        onSelectSong: { song, list in handleSongTap(song, in: list) }
                    )
                } label: {
                    HStack(spacing: 16) {
                        Image(systemName: "music.note.list").foregroundStyle(TVTheme.accent)
                        Text(playlist.name).font(TVType.body.weight(.medium))
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(24)
                }
                .buttonStyle(TVTileStyle())
            }
        }
    }

    private func songButton(_ song: AudioStationSong, in list: [AudioStationSong]) -> some View {
        Button {
            handleSongTap(song, in: list)
        } label: {
            HStack(spacing: 18) {
                Image(systemName: "music.note")
                    .font(.system(size: 24))
                    .foregroundStyle(TVTheme.accent)
                    .frame(width: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(AudioDisplayText.simplified(song.title))
                        .font(TVType.body.weight(.medium))
                        .lineLimit(1)
                    if !song.displaySubtitle.isEmpty {
                        Text(AudioDisplayText.simplified(song.displaySubtitle))
                            .font(TVType.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Text(song.qualityBadge)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(store.passthrough.deliveryMode == .directPassthrough ? .green : TVTheme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.08), in: Capsule())
                if let duration = song.durationSeconds {
                    Text(clockText(duration))
                        .font(TVType.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .buttonStyle(TVTileStyle())
    }

    private func handleSongTap(_ song: AudioStationSong, in list: [AudioStationSong]) {
        if let saved = store.savedResumePosition(for: song) {
            resumePrompt = (song, list, saved)
        } else {
            playback = store.buildPlayback(from: list, selected: song, fromBeginning: false)
        }
    }

    private func clockText(_ seconds: Double) -> String {
        let value = Int(seconds.isFinite ? max(0, seconds) : 0)
        return value >= 3600
            ? String(format: "%d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60)
            : String(format: "%02d:%02d", (value / 60) % 60, value % 60)
    }
}

private struct TVAudioStationCollectionPage: View {
    let title: String
    let subtitle: String?
    @ObservedObject var store: TVAudioStationStore
    let loader: () async throws -> [AudioStationSong]
    let onSelectSong: (AudioStationSong, [AudioStationSong]) -> Void

    @State private var songs: [AudioStationSong] = []
    @State private var loading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .bottom) {
                    TVPageHeading(title: title, subtitle: subtitle ?? "Audio Station")
                    Spacer()
                    if let first = songs.first {
                        Button {
                            onSelectSong(first, songs)
                        } label: {
                            Label("全部播放 · \(store.passthrough.deliveryMode.badgeText)", systemImage: "play.fill")
                                .font(TVType.body.weight(.semibold))
                                .padding(.horizontal, 24)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
                if loading {
                    ProgressView("正在加载曲目…")
                } else if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(TVType.body)
                        .foregroundStyle(.orange)
                } else {
                    ForEach(songs) { song in
                        Button {
                            onSelectSong(song, songs)
                        } label: {
                            HStack(spacing: 18) {
                                Text(song.trackNumber.map { String(format: "%02d", $0) } ?? "—")
                                    .font(TVType.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 44, alignment: .trailing)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(AudioDisplayText.simplified(song.title))
                                        .font(TVType.body.weight(.medium))
                                        .lineLimit(1)
                                    if let artist = song.artist {
                                        Text(AudioDisplayText.simplified(artist))
                                            .font(TVType.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Text(song.qualityBadge)
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundStyle(store.passthrough.deliveryMode == .directPassthrough ? .green : TVTheme.accent)
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 16)
                        }
                        .buttonStyle(TVTileStyle())
                    }
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme()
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
    }
}

private struct TVAudioStationCoverImage: View {
    let url: URL?
    let urlSession: URLSession
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(.white.opacity(0.08))
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 54))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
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
