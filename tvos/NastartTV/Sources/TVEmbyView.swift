import NetworkMedia
import SwiftUI
import UIKit

private struct TVEmbyPlaybackSheet: Identifiable {
    let id = UUID()
    let items: [TVVideoPlaybackQueueItem]
    let startingIndex: Int

    @MainActor
    init(adapter: TVPlaybackSourceAdapter) {
        self.items = [TVVideoPlaybackQueueItem(stableID: adapter.title, title: adapter.title, subtitle: adapter.subtitle, adapter: adapter)]
        self.startingIndex = 0
    }

    init(items: [TVVideoPlaybackQueueItem], startingIndex: Int) {
        self.items = items
        self.startingIndex = startingIndex
    }
}

@MainActor
final class TVEmbyStore: ObservableObject {
    @Published private(set) var session: EmbySession?
    @Published private(set) var libraries: [EmbyMediaEntry] = []
    @Published private(set) var resumeItems: [EmbyMediaEntry] = []
    @Published private(set) var favoritesRevision = 0
    @Published private(set) var pendingItemActions: Set<String> = []
    @Published private(set) var apiKeyUsers: [EmbyClient.User] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    let initialServer: URL?
    private(set) var endpoint: URL?
    private var activeClient: EmbyClient?
    private var artworkCache: [String: UIImage] = [:]
    private let resumeStore: LocalPlaybackResumeStore
    private var sessionGeneration = UUID()
    private var userDataRevision = 0
    @Published private var itemUserData: [String: EmbyMediaEntry.PlaybackUserData] = [:]
    static let pageSize = 48

    init(initialServer: URL? = nil, resumeStore: LocalPlaybackResumeStore = .shared) {
        self.initialServer = initialServer
        self.endpoint = initialServer
        self.resumeStore = resumeStore
    }

    #if DEBUG
    private var isOfflineMediaFixture = false

    convenience init(offlineMediaFixture: Void) {
        self.init()
        isOfflineMediaFixture = true
        session = try! JSONDecoder().decode(EmbySession.self, from: Data("""
            {"endpoint":"https://emby.invalid","serverID":"fixture","userID":"fixture",
             "username":"示例账号","token":"","authorization":"password"}
            """.utf8))
        resumeItems = try! JSONDecoder().decode([EmbyMediaEntry].self, from: Data("""
            [{"Id":"sample","Name":"示例影片","Type":"Movie","Overview":"离线合成影片",
              "UserData":{"IsFavorite":true,"Played":true}}]
            """.utf8))
    }
    #endif

    func restoreIfAvailable() async {
        guard session == nil else { return }
        guard let targetBase = endpoint ?? initialServer else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        for candidate in EmbyClient.endpoints(startingAt: targetBase) {
            guard let saved = TVAccountVault.loadEmbySession(endpoint: candidate) else { continue }
            do {
                let client = try makeClient(candidate)
                let views = try await client.restore(saved)
                activate(saved, client: client, views: views)
                await loadResume(client: client, session: saved)
                return
            } catch EmbyClient.Failure.http(401) {
                try? TVAccountVault.clearEmbySession(endpoint: candidate)
                errorMessage = "Emby 登录凭证已失效，请重新登录。"
                return
            } catch {
                errorMessage = describe(error)
            }
        }
    }

    func signIn(serverAddress: String, username: String, password: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let client = try await resolveVerifiedClient(from: serverAddress)
            let signedIn = try await client.signIn(username: username, password: password)
            try TVAccountVault.saveEmbySession(signedIn)
            endpoint = signedIn.endpoint
            let views = try await client.views(signedIn)
            activate(signedIn, client: client, views: views)
            await loadResume(client: client, session: signedIn)
        } catch {
            errorMessage = describe(error)
        }
    }

    func fetchUsers(serverAddress: String, apiKey: String) async {
        isLoading = true
        errorMessage = nil
        apiKeyUsers = []
        defer { isLoading = false }
        do {
            let client = try await resolveVerifiedClient(from: serverAddress)
            let users = try await client.users(apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines))
            guard !users.isEmpty else {
                errorMessage = "此 API Key 下没有可用用户。"
                return
            }
            apiKeyUsers = users
            endpoint = client.endpoint
        } catch {
            errorMessage = describe(error)
        }
    }

    func signInWithAPIKey(serverAddress: String, apiKey: String, userID: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let client = try await resolveVerifiedClient(from: serverAddress)
            let signedIn = try await client.signIn(
                apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
                userID: userID
            )
            try TVAccountVault.saveEmbySession(signedIn)
            endpoint = signedIn.endpoint
            let views = try await client.views(signedIn)
            activate(signedIn, client: client, views: views)
            await loadResume(client: client, session: signedIn)
        } catch {
            errorMessage = describe(error)
        }
    }

    func disconnect() async {
        #if DEBUG
        guard !isOfflineMediaFixture else { return }
        #endif
        let currentSession = session
        let currentClient = activeClient
        if let target = currentSession?.endpoint ?? endpoint ?? initialServer {
            try? TVAccountVault.clearEmbySession(endpoint: target)
        }
        session = nil
        activeClient = nil
        libraries = []
        apiKeyUsers = []
        resetCatalogState()
        errorMessage = nil
        if let currentSession, let currentClient {
            try? await currentClient.logout(currentSession)
        }
    }

    func refresh() async {
        guard let session, let activeClient else { return }
        let generation = sessionGeneration
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let views = try await activeClient.restore(session)
            try checkCurrent(generation)
            libraries = Self.filterVideoLibraries(views)
            await loadResume(client: activeClient, session: session)
        } catch is CancellationError {
        } catch {
            guard sessionGeneration == generation else { return }
            errorMessage = describe(error)
        }
    }

    func items(parentID: String?, start: Int = 0) async throws -> EmbyClient.Page {
        guard let session, let activeClient else { throw EmbyClient.Failure.invalidCredentials }
        let generation = sessionGeneration
        let revision = userDataRevision
        let page = try await activeClient.items(session, parentID: parentID, start: start,
                                                limit: Self.pageSize, favoritesOnly: parentID == nil)
        try checkCurrent(generation)
        refreshCachedUserData(from: page.Items, revision: revision)
        return page
    }

    func detail(itemID: String) async throws -> EmbyMediaEntry {
        guard let session, let activeClient else { throw EmbyClient.Failure.invalidCredentials }
        let generation = sessionGeneration
        let revision = userDataRevision
        let item = try await activeClient.detail(session, itemID: itemID)
        try checkCurrent(generation)
        refreshCachedUserData(from: [item], revision: revision)
        return presentedItem(item)
    }

    func presentedItem(_ item: EmbyMediaEntry) -> EmbyMediaEntry {
        itemUserData[item.id].map { item.applyingUserData($0) } ?? item
    }

    func updateItem(_ item: EmbyMediaEntry, action: EmbyClient.ItemAction) async throws {
        guard let session, let activeClient else { throw EmbyClient.Failure.invalidCredentials }
        guard pendingItemActions.insert(item.id).inserted else { return }
        let generation = sessionGeneration
        userDataRevision += 1
        defer {
            if sessionGeneration == generation { pendingItemActions.remove(item.id) }
        }

        let confirmed = try await activeClient.updateItem(session, itemID: item.id, action: action)
        try checkCurrent(generation)
        userDataRevision += 1
        itemUserData[item.id] = presentedItem(item).UserData?.applying(confirmed, action: action) ?? confirmed

        switch action {
        case .favorite:
            favoritesRevision += 1
        case .played:
            let key = TVPlaybackSourceAdapter.embyResumeKey(session: session, itemID: item.id)
            if let saved = resumeStore.entry(for: key) {
                let seconds = Double(max(0, confirmed.PlaybackPositionTicks ?? 0)) / 10_000_000
                resumeStore.save(key: key, position: seconds, duration: saved.durationSeconds,
                    audioTrackID: saved.audioTrackID, subtitleTrackID: saved.subtitleTrackID,
                    subtitlesDisabled: saved.subtitlesDisabled)
            }
            if resumeTicks(for: item) == 0 { resumeItems.removeAll { $0.id == item.id } }
            await loadResume(client: activeClient, session: session)
        }
    }

    private func refreshCachedUserData(from items: [EmbyMediaEntry], revision: Int) {
        guard revision == userDataRevision, !itemUserData.isEmpty else { return }
        for item in items {
            if !pendingItemActions.contains(item.id), let cached = itemUserData[item.id],
               let fresh = item.UserData, fresh != cached {
                itemUserData[item.id] = fresh
            }
        }
    }

    private func checkCurrent(_ generation: UUID) throws {
        try Task.checkCancellation()
        guard sessionGeneration == generation else { throw CancellationError() }
    }

    func artwork(for item: EmbyMediaEntry) async -> UIImage? {
        guard let session, let activeClient, item.ImageTags?["Primary"] != nil else { return nil }
        if let cached = artworkCache[item.id] { return cached }
        let generation = sessionGeneration
        guard let data = try? await activeClient.artwork(session, item: item),
              generation == sessionGeneration, !Task.isCancelled,
              let image = UIImage(data: data) else {
            return nil
        }
        artworkCache[item.id] = image
        return image
    }

    func resumeEntry(for item: EmbyMediaEntry) -> LocalPlaybackResumeStore.Entry? {
        guard let session else { return nil }
        let key = TVPlaybackSourceAdapter.embyResumeKey(session: session, itemID: item.id)
        return resumeStore.entry(for: key)
    }

    func resumeTicks(for item: EmbyMediaEntry) -> Int {
        let saved = resumeEntry(for: item)
        return EmbyResumePosition.ticks(for: presentedItem(item), localPosition: saved?.positionSeconds,
                                        localUpdatedAt: saved?.updatedAt)
    }

    func adapter(for item: EmbyMediaEntry, resume: Bool, transcodeOnly: Bool = false) -> TVPlaybackSourceAdapter? {
        guard let session, let activeClient else { return nil }
        return .emby(
            client: activeClient,
            session: session,
            item: item,
            resume: resume,
            transcodeOnly: transcodeOnly
        )
    }

    fileprivate func makePlaybackSheet(
        item: EmbyMediaEntry,
        siblings: [EmbyMediaEntry],
        resume: Bool,
        transcodeOnly: Bool = false
    ) -> TVEmbyPlaybackSheet? {
        let videos = siblings.filter(\.isVideo)
        guard videos.count > 1, let startIndex = videos.firstIndex(where: { $0.id == item.id }) else {
            guard let adapter = adapter(for: item, resume: resume, transcodeOnly: transcodeOnly) else { return nil }
            return TVEmbyPlaybackSheet(adapter: adapter)
        }
        let queue = videos.compactMap { entry -> TVVideoPlaybackQueueItem? in
            let shouldResume = entry.id == item.id ? resume : true
            guard let adapter = adapter(for: entry, resume: shouldResume, transcodeOnly: transcodeOnly) else { return nil }
            let code = [entry.ParentIndexNumber.map { "S\($0)" }, entry.IndexNumber.map { "E\($0)" }]
                .compactMap { $0 }.joined()
            return TVVideoPlaybackQueueItem(
                stableID: entry.id,
                title: entry.Name,
                subtitle: code.isEmpty ? nil : code,
                seasonNumber: entry.ParentIndexNumber,
                episodeNumber: entry.IndexNumber,
                adapter: adapter
            )
        }
        guard !queue.isEmpty else { return nil }
        return TVEmbyPlaybackSheet(items: queue, startingIndex: min(startIndex, queue.count - 1))
    }

    func livePreviewSource(for item: EmbyMediaEntry, allowClip: Bool) async -> MediaLivePreviewSource? {
        guard let session, let activeClient else { return nil }
        return await activeClient.livePreviewSource(session, item: item, allowClip: allowClip)
    }

    private func makeClient(_ url: URL) throws -> EmbyClient {
        try EmbyClient(endpoint: url, deviceID: TVAccountVault.embyDeviceIdentifier(), version: "0.1.0")
    }

    private func resolveVerifiedClient(from rawAddress: String) async throws -> EmbyClient {
        let baseURL = try TVDSMClient.serverURL(rawAddress)
        var lastError: Error?
        for candidate in EmbyClient.endpoints(startingAt: baseURL) {
            do {
                let client = try makeClient(candidate)
                _ = try await client.serverIdentity()
                return client
            } catch {
                lastError = error
            }
        }
        throw lastError ?? NetworkMediaError.invalidAddress
    }

    func activate(_ signedIn: EmbySession, client: EmbyClient, views: [EmbyMediaEntry]) {
        resetCatalogState()
        session = signedIn
        activeClient = client
        libraries = Self.filterVideoLibraries(views)
        apiKeyUsers = []
    }

    private func resetCatalogState() {
        sessionGeneration = UUID()
        userDataRevision += 1
        favoritesRevision += 1
        itemUserData.removeAll()
        pendingItemActions.removeAll()
        resumeItems = []
        artworkCache.removeAll()
    }

    private func loadResume(client: EmbyClient, session: EmbySession) async {
        let generation = sessionGeneration
        let revision = userDataRevision
        if let page = try? await client.items(session, start: 0, limit: 12, resuming: true),
           sessionGeneration == generation, userDataRevision == revision, !Task.isCancelled {
            refreshCachedUserData(from: page.Items, revision: revision)
            resumeItems = page.Items.filter { $0.isVideo && resumeTicks(for: $0) > 0 }
        }
    }

    private static func filterVideoLibraries(_ views: [EmbyMediaEntry]) -> [EmbyMediaEntry] {
        views.filter { view in
            guard let type = view.CollectionType?.lowercased() else { return true }
            return !["music", "audiobooks", "books", "photos", "playlists"].contains(type)
        }
    }

    fileprivate func describe(_ error: Error) -> String {
        switch error {
        case EmbyClient.Failure.wrongServer:
            return "该地址不是有效的 Emby 服务器，或服务器标识不一致。"
        case EmbyClient.Failure.invalidCredentials, EmbyClient.Failure.http(401), EmbyClient.Failure.http(403):
            return "Emby 账号、密码或 API Key 无效。"
        case EmbyClient.Failure.noPlayableStream:
            return "当前影片暂无可用的 Emby 播放流。"
        case EmbyClient.Failure.http(let status):
            return "Emby 请求失败（HTTP \(status)）。"
        default:
            return (error as? LocalizedError)?.errorDescription ?? "无法连接 Emby 服务器，请检查地址和网络。"
        }
    }
}

struct TVEmbyEntry: View {
    let initialServer: URL?
    @StateObject private var store: TVEmbyStore
    @State private var serverInput = ""
    @State private var usernameInput = ""
    @State private var passwordInput = ""
    @State private var apiKeyInput = ""
    @State private var useAPIKey = false
    @State private var playbackSheet: TVEmbyPlaybackSheet?
    @State private var confirmingDisconnect = false
    @FocusState private var catalogFocus: String?

    init(initialServer: URL? = nil) {
        self.initialServer = initialServer
        _store = StateObject(wrappedValue: TVEmbyStore(initialServer: initialServer))
    }

    #if DEBUG
    init(offlineMediaFixture: Void) {
        initialServer = nil
        _store = StateObject(wrappedValue: TVEmbyStore(offlineMediaFixture: ()))
    }
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if let session = store.session {
                    catalogView(session: session)
                } else {
                    loginView
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .task {
            if serverInput.isEmpty, let initialServer {
                serverInput = initialServer.absoluteString
            }
            await store.restoreIfAvailable()
        }
        .fullScreenCover(item: $playbackSheet) { sheet in
            TVUnifiedPlaybackView(items: sheet.items, startingIndex: sheet.startingIndex) {
                playbackSheet = nil
            }
        }
        .onChange(of: confirmingDisconnect) { showing in
            if !showing, store.session != nil { catalogFocus = "disconnect" }
        }
        .confirmationDialog("断开 Emby 连接", isPresented: $confirmingDisconnect, titleVisibility: .visible) {
            Button("断开并清除本机 Emby 登录", role: .destructive) {
                Task { await store.disconnect() }
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var loginView: some View {
        VStack(alignment: .leading, spacing: 26) {
            TVPageHeading(title: "Emby 媒体库", subtitle: "原生直连与 HLS 兼容回落，账号保存在此 Apple TV 钥匙串")
            if let error = store.errorMessage {
                TVInformationCard(rows: [("提示", error)])
            }

            VStack(alignment: .leading, spacing: 18) {
                Text("服务器地址").font(TVType.section)
                TextField("http(s)://host:8096", text: $serverInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack(spacing: 18) {
                    Button {
                        useAPIKey = false
                    } label: {
                        Label("账号密码登录", systemImage: useAPIKey ? "circle" : "checkmark.circle.fill")
                    }
                    .buttonStyle(TVTileStyle())
                    .accessibilityAddTraits(useAPIKey ? [] : .isSelected)
                    .accessibilityIdentifier("tv.emby.login.password")
                    Button {
                        useAPIKey = true
                    } label: {
                        Label("API Key 登录", systemImage: useAPIKey ? "checkmark.circle.fill" : "circle")
                    }
                    .buttonStyle(TVTileStyle())
                    .accessibilityAddTraits(useAPIKey ? .isSelected : [])
                    .accessibilityIdentifier("tv.emby.login.api-key")
                }
            }
            .tvMediaGroup(card: true, inset: 28)

            if useAPIKey {
                VStack(alignment: .leading, spacing: 18) {
                    SecureField("输入 Emby API Key", text: $apiKeyInput)
                    Button(store.isLoading ? "正在读取用户…" : "读取服务器用户") {
                        Task { await store.fetchUsers(serverAddress: serverInput, apiKey: apiKeyInput) }
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(store.isLoading || serverInput.isEmpty || apiKeyInput.isEmpty)

                    if !store.apiKeyUsers.isEmpty {
                        Text("选择要以 API Key 访问的账号").font(TVType.caption).foregroundStyle(TVTheme.note)
                        ForEach(store.apiKeyUsers) { user in
                            Button {
                                Task {
                                    await store.signInWithAPIKey(
                                        serverAddress: serverInput,
                                        apiKey: apiKeyInput,
                                        userID: user.id
                                    )
                                }
                            } label: {
                                TVFeatureTile(title: user.Name, subtitle: "以当前账号进入 Emby 媒体库", symbol: "person.fill")
                            }
                            .buttonStyle(TVTileStyle())
                        }
                    }
                }
                .tvMediaGroup(card: true, inset: 28)
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    TextField("用户名", text: $usernameInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("密码", text: $passwordInput)
                    Button(store.isLoading ? "正在连接 Emby…" : "登录 Emby") {
                        Task {
                            await store.signIn(
                                serverAddress: serverInput,
                                username: usernameInput,
                                password: passwordInput
                            )
                        }
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(store.isLoading || serverInput.isEmpty || usernameInput.isEmpty)
                }
                .tvMediaGroup(card: true, inset: 28)
            }
        }
    }

    private func catalogView(session: EmbySession) -> some View {
        VStack(alignment: .leading, spacing: 32) {
            HStack(alignment: .bottom) {
                TVPageHeading(
                    title: "Emby",
                    subtitle: [session.username, NetworkConnectionAddress.displayText(for: session.endpoint) ?? ""]
                        .filter { !$0.isEmpty }
                        .joined(separator: " · ")
                )
                Spacer()
                NavigationLink {
                    TVEmbyFolderView(store: store, parentID: nil, title: "收藏")
                } label: {
                    Label("收藏", systemImage: "heart")
                        .font(TVType.body.weight(.medium))
                        .padding(.horizontal, 24)
                        .frame(height: 56)
                }
                .buttonStyle(TVCapsuleButtonStyle())
                .accessibilityIdentifier("tv.emby.favorites")
                .focused($catalogFocus, equals: "favorites")
                TVHeaderActionButton(title: "刷新", systemImage: "arrow.clockwise") {
                    Task { await store.refresh() }
                }
                .disabled(store.isLoading)
                .focused($catalogFocus, equals: "refresh")
                TVHeaderActionButton(title: "断开", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    confirmingDisconnect = true
                }
                .focused($catalogFocus, equals: "disconnect")
                .accessibilityIdentifier("tv.emby.disconnect")
            }
            .focusSection()

            if let error = store.errorMessage {
                TVInformationCard(rows: [("提示", error)])
            }
            if store.isLoading && store.libraries.isEmpty {
                ProgressView("正在加载 Emby 媒体库…")
            }

            if !store.resumeItems.isEmpty {
                VStack(alignment: .leading, spacing: 18) {
                    Text("继续观看").font(TVType.section)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 24) {
                            ForEach(store.resumeItems) { item in
                                NavigationLink {
                                    TVEmbyDetailView(store: store, initialItem: item)
                                } label: {
                                    TVEmbyItemCard(store: store, item: item)
                                }
                                .buttonStyle(TVPosterStyle())
                                .focused($catalogFocus, equals: "resume." + item.id)
                                .accessibilityIdentifier("tv.emby.resume." + item.id)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                .tvMediaGroup()
            }

            VStack(alignment: .leading, spacing: 18) {
                Text("媒体分区").font(TVType.section)
                if store.libraries.isEmpty && !store.isLoading {
                    TVInformationCard(rows: [("媒体分区", "当前 Emby 账号没有可见的影视分区")])
                } else {
                    TVRootFeatureGroup(columns: 4) {
                        ForEach(store.libraries) { section in
                            NavigationLink {
                                TVEmbyFolderView(store: store, parentID: section.id, title: section.Name)
                            } label: {
                                TVFeatureTile(
                                    title: section.Name,
                                    subtitle: section.CollectionType ?? "媒体分区",
                                    symbol: "film.stack"
                                )
                            }
                            .focused($catalogFocus, equals: "library." + section.id)
                        }
                    }
                    .tvInformationLayout()
                }
            }
        }
        .tvReturnFocus($catalogFocus)
    }
}

private struct TVEmbyItemCard: View {
    @ObservedObject var store: TVEmbyStore
    let item: EmbyMediaEntry
    @State private var image: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Color.white.opacity(0.08)
                    Image(systemName: item.isFolder ? "folder.fill" : "film")
                        .font(.system(size: 38))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 240, height: 340)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 16))
            Text(item.Name)
                .font(TVType.body)
                .lineLimit(2)
            Text(item.ProductionYear.map(String.init) ?? (item.isFolder ? "剧集 / 目录" : "影片"))
                .font(TVType.caption)
                .foregroundStyle(TVTheme.note)
        }
        .frame(width: 240, alignment: .leading)
        .task(id: item.id) {
            if image == nil { image = await store.artwork(for: item) }
        }
    }
}

private struct TVEmbyFolderView: View {
    @ObservedObject var store: TVEmbyStore
    let parentID: String?
    let title: String
    var parentItem: EmbyMediaEntry?
    @State private var items: [EmbyMediaEntry] = []
    @State private var loading = true
    @State private var loadingMore = false
    @State private var totalCount: Int?
    @State private var nextOffset: Int?
    @State private var requestGeneration = UUID()
    @State private var errorMessage: String?
    @FocusState private var focusedItem: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .bottom) {
                    TVPageHeading(
                        title: title,
                        subtitle: totalCount.map { "共 \($0) 项 · 已加载 \(items.count) 项" } ?? "Emby 目录"
                    )
                    if let parentItem, parentItem.Type == .series {
                        Spacer()
                        TVEmbyItemActions(store: store, item: parentItem)
                    }
                }
                if let errorMessage {
                    TVInformationCard(rows: [("错误", errorMessage)])
                }
                if loading && items.isEmpty {
                    ProgressView("正在加载内容…")
                } else if parentID == nil, items.isEmpty, errorMessage == nil {
                    Text("当前 Emby 账号暂无收藏").foregroundStyle(TVTheme.note)
                }
                let siblingVideos = parentID == nil ? [] : items.filter(\.isVideo)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 26)], spacing: 28) {
                    ForEach(items) { item in
                        NavigationLink {
                            if item.isFolder {
                                TVEmbyFolderView(store: store, parentID: item.id, title: item.Name, parentItem: item)
                            } else {
                                TVEmbyDetailView(store: store, initialItem: item, siblingItems: siblingVideos)
                            }
                        } label: {
                            TVEmbyItemCard(store: store, item: item)
                        }
                        .buttonStyle(TVPosterStyle())
                        .focused($focusedItem, equals: item.id)
                        .accessibilityIdentifier("tv.emby.item." + item.id)
                    }
                }
                .tvMediaGroup()
                if nextOffset != nil {
                    Button(loadingMore ? "正在加载…" : "加载更多") {
                        Task { await loadMore() }
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(loadingMore)
                    .accessibilityIdentifier("tv.emby.load-more")
                } else if items.isEmpty && errorMessage != nil {
                    Button("重试") { Task { await loadInitial() } }
                        .buttonStyle(TVTileStyle())
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .tvReturnFocus($focusedItem)
        .task(id: parentID == nil ? store.favoritesRevision : 0) {
            await loadInitial()
        }
    }

    private func loadInitial() async {
        let generation = UUID()
        requestGeneration = generation
        loading = true
        loadingMore = false
        nextOffset = nil
        errorMessage = nil
        defer {
            if requestGeneration == generation { loading = false }
        }
        do {
            let page = try await store.items(parentID: parentID, start: 0)
            guard requestGeneration == generation, !Task.isCancelled else { return }
            items = page.Items
            totalCount = page.TotalRecordCount
            nextOffset = offset(after: page.Items.count, received: page.Items.count)
        } catch is CancellationError {
        } catch {
            guard requestGeneration == generation, !Task.isCancelled else { return }
            items = []
            totalCount = nil
            errorMessage = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let start = nextOffset, !loading, !loadingMore else { return }
        let generation = requestGeneration
        loadingMore = true
        errorMessage = nil
        defer {
            if requestGeneration == generation { loadingMore = false }
        }
        do {
            let page = try await store.items(parentID: parentID, start: start)
            guard requestGeneration == generation, !Task.isCancelled else { return }
            var seen = Set(items.map(\.id))
            let added = page.Items.filter { seen.insert($0.id).inserted }
            items.append(contentsOf: added)
            totalCount = page.TotalRecordCount ?? totalCount
            nextOffset = added.isEmpty ? nil : offset(after: start + page.Items.count, received: page.Items.count)
        } catch is CancellationError {
        } catch {
            guard requestGeneration == generation, !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func offset(after next: Int, received: Int) -> Int? {
        guard received > 0 else { return nil }
        let hasMore = totalCount.map { next < $0 } ?? (received >= TVEmbyStore.pageSize)
        return hasMore ? next : nil
    }
}

private struct TVEmbyItemActions: View {
    @ObservedObject var store: TVEmbyStore
    let item: EmbyMediaEntry
    @State private var actionError: String?

    var body: some View {
        let data = store.presentedItem(item).UserData
        let favorite = data?.IsFavorite == true
        let watched = data?.Played == true
        HStack(spacing: 16) {
            TVHeaderActionButton(title: favorite ? "取消收藏" : "收藏",
                                 systemImage: favorite ? "heart.fill" : "heart") {
                update(.favorite(!favorite))
            }
            .accessibilityAddTraits(favorite ? .isSelected : [])
            .accessibilityValue(favorite ? "已收藏" : "未收藏")
            .accessibilityIdentifier("tv.emby.item.favorite")

            if item.isVideo {
                TVHeaderActionButton(title: watched ? "标为未看" : "标为已看",
                                     systemImage: watched ? "checkmark.circle.fill" : "checkmark.circle") {
                    update(.played(!watched))
                }
                .accessibilityAddTraits(watched ? .isSelected : [])
                .accessibilityValue(watched ? "已看" : "未看")
                .accessibilityIdentifier("tv.emby.item.played")
            }
        }
        .disabled(store.pendingItemActions.contains(item.id))
        .alert("无法更新 Emby 条目", isPresented: Binding(
            get: { actionError != nil }, set: { if !$0 { actionError = nil } }
        )) {
            Button("好", role: .cancel) { actionError = nil }
        } message: {
            if let actionError { Text(actionError) }
        }
    }

    private func update(_ action: EmbyClient.ItemAction) {
        Task {
            do { try await store.updateItem(item, action: action) }
            catch is CancellationError {}
            catch { actionError = store.describe(error) }
        }
    }
}

private struct TVEmbyDetailView: View {
    @ObservedObject var store: TVEmbyStore
    let initialItem: EmbyMediaEntry
    var siblingItems: [EmbyMediaEntry] = []
    @ObservedObject private var resumeStore = LocalPlaybackResumeStore.shared
    @State private var detail: EmbyMediaEntry?
    @State private var poster: UIImage?
    @State private var previewSource: MediaLivePreviewSource?
    @AppStorage("appearance.livePosterPreview") private var livePosterPreview = true
    @AppStorage("appearance.liveClipPreviewOnWiFi") private var liveClipPreviewOnWiFi = true
    @ObservedObject private var networkPolicy = MediaLiveNetworkPolicy.shared
    @State private var playbackSheet: TVEmbyPlaybackSheet?

    @FocusState private var focusedPlayback: String?
    @State private var playbackOrigin = "tv.emby.play"
    private var item: EmbyMediaEntry { store.presentedItem(detail ?? initialItem) }
    private var hasResume: Bool { store.resumeTicks(for: item) > 10_000_000 }

    var body: some View {
        ScrollView {
            MediaCinemaDetailHero(
                ambientColor: Color(red: 0.04, green: 0.05, blue: 0.07),
                preview: previewSource,
                previewPaused: playbackSheet != nil
            ) {
                if let poster {
                    Image(uiImage: poster).resizable().scaledToFill()
                } else {
                    Color(white: 0.10)
                }
            } logo: {
                MediaEditorialTitleBlock(title: item.Name, centered: false)
            } content: {
                VStack(alignment: .leading, spacing: 18) {
                    MediaEditorialSpecStrip(
                        yearOrDate: item.ProductionYear.map(String.init),
                        duration: item.duration.flatMap { $0 > 60 ? "\(Int($0 / 60)) 分钟" : nil },
                        pills: ["Emby"],
                        centered: false
                    )
                    MediaEditorialOverview(item.Overview, lines: 5)

                    HStack(spacing: 16) {
                        Button {
                            playbackOrigin = "tv.emby.play"
                            playbackSheet = store.makePlaybackSheet(item: item, siblings: siblingItems, resume: hasResume)
                        } label: {
                            MediaCinemaPlayLabel(Text(hasResume ? "继续播放" : "立即播放"))
                        }
                        .buttonStyle(MediaCinemaPrimaryButtonStyle(accent: TVTheme.accent))
                        .focused($focusedPlayback, equals: "tv.emby.play")
                        .accessibilityIdentifier("tv.emby.play")

                        if hasResume {
                            Button {
                                playbackOrigin = "tv.emby.restart"
                                playbackSheet = store.makePlaybackSheet(item: item, siblings: siblingItems, resume: false)
                            } label: {
                                Image(systemName: PlaybackControlDesign.restartSymbol)
                            }
                            .buttonStyle(MediaCinemaCircleIconStyle())
                            .accessibilityLabel(Text("从头播放"))
                            .focused($focusedPlayback, equals: "tv.emby.restart")
                        }

                        TVEmbyItemActions(store: store, item: item)
                    }
                    .tvMediaGroup()
                }
            }
            .focusSection()
        }
        .background { Color(red: 0.04, green: 0.05, blue: 0.07).ignoresSafeArea() }
        .ignoresSafeArea(.container, edges: [.top, .horizontal])
        .tvNavigationBack()
        .task(id: initialItem.id) {
            async let fullItem = try? store.detail(itemID: initialItem.id)
            async let image = store.artwork(for: initialItem)
            detail = await fullItem
            poster = await image
        }
        .task(id: "\(initialItem.id)-\(livePosterPreview)-\(liveClipPreviewOnWiFi)-\(networkPolicy.allowsClipPreview)-\(detail?.RunTimeTicks ?? 0)") {
            previewSource = nil
            guard livePosterPreview else { return }
            let allowClip = liveClipPreviewOnWiFi && networkPolicy.allowsClipPreview
            previewSource = await store.livePreviewSource(for: item, allowClip: allowClip)
        }
        .fullScreenCover(item: $playbackSheet, onDismiss: {
            focusedPlayback = playbackOrigin == "tv.emby.restart" && !hasResume ? "tv.emby.play" : playbackOrigin
        }) { sheet in
            TVUnifiedPlaybackView(items: sheet.items, startingIndex: sheet.startingIndex) {
                playbackSheet = nil
            }
        }
    }
}
