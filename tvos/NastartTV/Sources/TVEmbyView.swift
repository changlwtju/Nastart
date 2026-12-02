import NetworkMedia
import SwiftUI
import UIKit

private struct TVEmbyPlaybackSheet: Identifiable {
    let id = UUID()
    let adapter: TVPlaybackSourceAdapter
}

@MainActor
private final class TVEmbyStore: ObservableObject {
    @Published private(set) var session: EmbySession?
    @Published private(set) var libraries: [EmbyMediaEntry] = []
    @Published private(set) var resumeItems: [EmbyMediaEntry] = []
    @Published private(set) var apiKeyUsers: [EmbyClient.User] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    let initialServer: URL?
    private(set) var endpoint: URL?
    private var activeClient: EmbyClient?
    private var artworkCache: [String: UIImage] = [:]

    init(initialServer: URL? = nil) {
        self.initialServer = initialServer
        self.endpoint = initialServer
    }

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
        let currentSession = session
        let currentClient = activeClient
        if let target = currentSession?.endpoint ?? endpoint ?? initialServer {
            try? TVAccountVault.clearEmbySession(endpoint: target)
        }
        session = nil
        activeClient = nil
        libraries = []
        resumeItems = []
        apiKeyUsers = []
        artworkCache.removeAll()
        errorMessage = nil
        if let currentSession, let currentClient {
            try? await currentClient.logout(currentSession)
        }
    }

    func refresh() async {
        guard let session, let activeClient else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let views = try await activeClient.restore(session)
            libraries = Self.filterVideoLibraries(views)
            await loadResume(client: activeClient, session: session)
        } catch {
            errorMessage = describe(error)
        }
    }

    func items(parentID: String, start: Int = 0) async throws -> EmbyClient.Page {
        guard let session, let activeClient else { throw EmbyClient.Failure.invalidCredentials }
        return try await activeClient.items(session, parentID: parentID, start: start)
    }

    func detail(itemID: String) async throws -> EmbyMediaEntry {
        guard let session, let activeClient else { throw EmbyClient.Failure.invalidCredentials }
        return try await activeClient.detail(session, itemID: itemID)
    }

    func artwork(for item: EmbyMediaEntry) async -> UIImage? {
        guard let session, let activeClient, item.ImageTags?["Primary"] != nil else { return nil }
        if let cached = artworkCache[item.id] { return cached }
        guard let data = try? await activeClient.artwork(session, item: item),
              let image = UIImage(data: data) else {
            return nil
        }
        artworkCache[item.id] = image
        return image
    }

    func resumeEntry(for item: EmbyMediaEntry) -> LocalPlaybackResumeStore.Entry? {
        guard let session else { return nil }
        let key = TVPlaybackSourceAdapter.embyResumeKey(session: session, itemID: item.id)
        return LocalPlaybackResumeStore.shared.entry(for: key)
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

    private func activate(_ signedIn: EmbySession, client: EmbyClient, views: [EmbyMediaEntry]) {
        session = signedIn
        activeClient = client
        libraries = Self.filterVideoLibraries(views)
        apiKeyUsers = []
    }

    private func loadResume(client: EmbyClient, session: EmbySession) async {
        do {
            resumeItems = try await client.items(session, parentID: nil, start: 0, limit: 12, resuming: true).Items
        } catch {
            resumeItems = []
        }
    }

    private static func filterVideoLibraries(_ views: [EmbyMediaEntry]) -> [EmbyMediaEntry] {
        views.filter { view in
            guard let type = view.CollectionType?.lowercased() else { return true }
            return !["music", "audiobooks", "books", "photos", "playlists"].contains(type)
        }
    }

    private func describe(_ error: Error) -> String {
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

    init(initialServer: URL? = nil) {
        self.initialServer = initialServer
        _store = StateObject(wrappedValue: TVEmbyStore(initialServer: initialServer))
    }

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
        .tvPageTheme()
        .tvNavigationBack()
        .task {
            if serverInput.isEmpty, let initialServer {
                serverInput = initialServer.absoluteString
            }
            await store.restoreIfAvailable()
        }
        .fullScreenCover(item: $playbackSheet) { sheet in
            TVUnifiedPlaybackView(source: sheet.adapter) {
                playbackSheet = nil
            }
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
                    Button {
                        useAPIKey = true
                    } label: {
                        Label("API Key 登录", systemImage: useAPIKey ? "checkmark.circle.fill" : "circle")
                    }
                    .buttonStyle(TVTileStyle())
                }
            }
            .padding(28)
            .tvCardSurface(radius: TVLayout.radius)
            .focusSection()

            if useAPIKey {
                VStack(alignment: .leading, spacing: 18) {
                    SecureField("输入 Emby API Key", text: $apiKeyInput)
                    Button(store.isLoading ? "正在读取用户…" : "读取服务器用户") {
                        Task { await store.fetchUsers(serverAddress: serverInput, apiKey: apiKeyInput) }
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(store.isLoading || serverInput.isEmpty || apiKeyInput.isEmpty)

                    if !store.apiKeyUsers.isEmpty {
                        Text("选择要以 API Key 访问的账号").font(TVType.caption).foregroundStyle(.secondary)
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
                .padding(28)
                .tvCardSurface(radius: TVLayout.radius)
                .focusSection()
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
                .padding(28)
                .tvCardSurface(radius: TVLayout.radius)
                .focusSection()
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
                Button("刷新", systemImage: "arrow.clockwise") {
                    Task { await store.refresh() }
                }
                .buttonStyle(TVTileStyle())
                .disabled(store.isLoading)
                Button("断开", systemImage: "rectangle.portrait.and.arrow.right") {
                    confirmingDisconnect = true
                }
                .buttonStyle(TVTileStyle())
            }
            .focusSection()

            if let error = store.errorMessage {
                TVInformationCard(rows: [("提示", error)])
            }
            if store.isLoading && store.libraries.isEmpty {
                ProgressView("正在加载 Emby 媒体库…")
            }

            if !store.resumeItems.isEmpty {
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
                        }
                    }
                    .padding(.vertical, 8)
                }
                .focusSection()
            }

            Text("媒体分区").font(TVType.section)
            if store.libraries.isEmpty && !store.isLoading {
                TVInformationCard(rows: [("媒体分区", "当前 Emby 账号没有可见的影视分区")])
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 26)], spacing: 26) {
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
                        .buttonStyle(TVTileStyle())
                    }
                }
                .focusSection()
            }
        }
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
                .foregroundStyle(.secondary)
        }
        .frame(width: 240, alignment: .leading)
        .task(id: item.id) {
            if image == nil { image = await store.artwork(for: item) }
        }
    }
}

private struct TVEmbyFolderView: View {
    @ObservedObject var store: TVEmbyStore
    let parentID: String
    let title: String
    @State private var items: [EmbyMediaEntry] = []
    @State private var loading = true
    @State private var loadingMore = false
    @State private var totalCount: Int?
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                TVPageHeading(
                    title: title,
                    subtitle: totalCount.map { "共 \($0) 项 · 已加载 \(items.count) 项" } ?? "Emby 目录"
                )
                if let errorMessage {
                    TVInformationCard(rows: [("错误", errorMessage)])
                }
                if loading && items.isEmpty {
                    ProgressView("正在加载内容…")
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 26)], spacing: 28) {
                    ForEach(items) { item in
                        NavigationLink {
                            if item.isFolder {
                                TVEmbyFolderView(store: store, parentID: item.id, title: item.Name)
                            } else {
                                TVEmbyDetailView(store: store, initialItem: item)
                            }
                        } label: {
                            TVEmbyItemCard(store: store, item: item)
                        }
                        .buttonStyle(TVPosterStyle())
                    }
                }
                if let total = totalCount, items.count < total {
                    Button(loadingMore ? "正在加载…" : "加载更多") {
                        Task { await loadMore() }
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(loadingMore)
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme()
        .tvNavigationBack()
        .task {
            await loadInitial()
        }
    }

    private func loadInitial() async {
        loading = true
        errorMessage = nil
        defer { loading = false }
        do {
            let page = try await store.items(parentID: parentID, start: 0)
            items = page.Items
            totalCount = page.TotalRecordCount
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard !loadingMore else { return }
        loadingMore = true
        defer { loadingMore = false }
        do {
            let page = try await store.items(parentID: parentID, start: items.count)
            items.append(contentsOf: page.Items)
            totalCount = page.TotalRecordCount ?? totalCount
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct TVEmbyDetailView: View {
    @ObservedObject var store: TVEmbyStore
    let initialItem: EmbyMediaEntry
    @ObservedObject private var resumeStore = LocalPlaybackResumeStore.shared
    @State private var detail: EmbyMediaEntry?
    @State private var poster: UIImage?
    @State private var previewSource: MediaLivePreviewSource?
    @AppStorage("appearance.livePosterPreview") private var livePosterPreview = true
    @AppStorage("appearance.liveClipPreviewOnWiFi") private var liveClipPreviewOnWiFi = true
    @ObservedObject private var networkPolicy = MediaLiveNetworkPolicy.shared
    @State private var playbackSheet: TVEmbyPlaybackSheet?

    private var item: EmbyMediaEntry { detail ?? initialItem }
    private var hasResume: Bool {
        let saved = store.resumeEntry(for: item)
        return Double(EmbyResumePosition.ticks(
            for: item,
            localPosition: saved?.positionSeconds,
            localUpdatedAt: saved?.updatedAt
        )) > 10_000_000
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                MediaDetailHero(
                    showsPoster: poster != nil,
                    preview: previewSource,
                    previewPaused: playbackSheet != nil
                ) {
                    if let poster {
                        Image(uiImage: poster).resizable().scaledToFill().blur(radius: 14)
                    } else {
                        Color(white: 0.12)
                    }
                } poster: {
                    if let poster {
                        Image(uiImage: poster).resizable().scaledToFill()
                    } else {
                        Color.white.opacity(0.08)
                    }
                } content: {
                    VStack(alignment: .leading, spacing: 18) {
                        MediaDetailHeading(title: item.Name)
                        HStack(spacing: 16) {
                            if let year = item.ProductionYear { Text(String(year)) }
                            if let duration = item.duration, duration > 60 {
                                Text("\(Int(duration / 60)) 分钟")
                            }
                        }
                        .font(TVType.caption)
                        .foregroundStyle(.white.opacity(0.84))
                        if let overview = item.Overview, !overview.isEmpty {
                            MediaDetailSummary(overview, lines: 5)
                        }
                        MediaDetailActionRow {
                            Button {
                                if let adapter = store.adapter(for: item, resume: hasResume) {
                                    playbackSheet = TVEmbyPlaybackSheet(adapter: adapter)
                                }
                            } label: {
                                Label(hasResume ? "继续播放" : "播放", systemImage: "play.fill")
                            }
                            .buttonStyle(NastartMediaActionButtonStyle())

                            if hasResume {
                                Button {
                                    if let adapter = store.adapter(for: item, resume: false) {
                                        playbackSheet = TVEmbyPlaybackSheet(adapter: adapter)
                                    }
                                } label: {
                                    Label("从头播放", systemImage: PlaybackControlDesign.restartSymbol)
                                }
                                .buttonStyle(TVHeroSecondaryButtonStyle())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .focusSection()
            }
            .tvPageInsets()
        }
        .tvPageTheme()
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
        .fullScreenCover(item: $playbackSheet) { sheet in
            TVUnifiedPlaybackView(source: sheet.adapter) {
                playbackSheet = nil
            }
        }
    }
}
