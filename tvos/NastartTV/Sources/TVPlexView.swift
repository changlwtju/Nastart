import CoreImage.CIFilterBuiltins
import NetworkMedia
import SwiftUI
import UIKit

private struct TVPlexPlaybackSheet: Identifiable {
    let id = UUID()
    let items: [TVVideoPlaybackQueueItem]
    let startingIndex: Int
}

@MainActor
private final class TVPlexStore: ObservableObject {
    @Published private(set) var session: PlexServerSession?
    @Published private(set) var accountSession: PlexAccountSession?
    @Published private(set) var pinChallenge: PlexPINChallenge?
    @Published private(set) var discoveredServers: [PlexServerResource] = []
    @Published private(set) var sections: [PlexLibrarySection] = []
    @Published private(set) var continueWatching: [PlexMediaItem] = []
    @Published var searchQuery = ""
    @Published private(set) var searchResults: [PlexMediaItem] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    let initialServer: URL?
    private(set) var endpoint: URL?
    private var activeClient: PlexClient?
    private var pinTask: Task<Void, Never>?
    private var artworkCache: [String: UIImage] = [:]

    init(initialServer: URL? = nil) {
        self.initialServer = initialServer
        self.endpoint = initialServer
    }

    #if DEBUG
    private var isOfflineMediaFixture = false

    convenience init(offlineMediaFixture: Void) {
        self.init()
        isOfflineMediaFixture = true
        session = PlexServerSession(endpoint: URL(string: "https://plex.invalid")!, serverID: "fixture",
                                   serverName: "示例 Plex", token: "", clientIdentifier: "fixture")
        continueWatching = [PlexMediaItem(ratingKey: "sample", key: "/library/metadata/sample",
                                          type: "movie", title: "示例影片", summary: "离线合成影片")]
    }
    #endif

    deinit {
        pinTask?.cancel()
    }

    func restoreIfAvailable() async {
        guard session == nil else { return }
        accountSession = TVAccountVault.loadPlexAccountSession()
        if let endpoint = endpoint ?? initialServer,
           let saved = TVAccountVault.loadPlexServerSession(endpoint: endpoint) {
            isLoading = true
            defer { isLoading = false }
            do {
                let client = try PlexClient(endpoint: saved.endpoint)
                let verified = try await client.verifyServer(
                    token: saved.token,
                    clientIdentifier: saved.clientIdentifier,
                    expectedServerID: saved.serverID,
                    username: saved.username
                )
                try await activate(session: verified, client: client)
                return
            } catch PlexClientError.unauthorized {
                try? TVAccountVault.clearPlexServerSession(endpoint: saved.endpoint)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        if let accountSession {
            await loadServers(account: accountSession)
        }
    }

    func startPINFlow() async {
        cancelPINFlow()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let clientID = TVAccountVault.plexClientIdentifier()
            let challenge = try await PlexClient.requestPIN(clientIdentifier: clientID)
            pinChallenge = challenge
            beginPINPolling(challenge: challenge)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cancelPINFlow() {
        pinTask?.cancel()
        pinTask = nil
        pinChallenge = nil
    }

    private func beginPINPolling(challenge: PlexPINChallenge) {
        pinTask = Task { [weak self] in
            for _ in 0..<120 {
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                do {
                    if let account = try await PlexClient.checkPIN(challenge) {
                        guard let self, !Task.isCancelled else { return }
                        try? TVAccountVault.savePlexAccountSession(account)
                        self.accountSession = account
                        self.pinChallenge = nil
                        await self.loadServers(account: account)
                        return
                    }
                } catch PlexClientError.unauthorized {
                    await MainActor.run {
                        self?.errorMessage = "PIN 授权码已过期，请重新生成"
                        self?.pinChallenge = nil
                    }
                    return
                } catch {
                    // Transient poll failure: keep waiting.
                }
            }
        }
    }

    func loadServers(account: PlexAccountSession) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let servers = try await PlexClient.discoverServers(account: account)
            discoveredServers = servers
            if let initialServer,
               let matched = servers.first(where: { res in res.connections.contains { MediaServiceEndpoint.matches($0.uri, initialServer) } }) {
                await connect(server: matched, preferred: initialServer)
            } else if servers.count == 1, let only = servers.first {
                await connect(server: only)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func connect(server: PlexServerResource, preferred: URL? = nil) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        var urls = server.orderedConnections(prefersLocal: true).map(\.uri)
        if let preferred, let idx = urls.firstIndex(where: { MediaServiceEndpoint.matches($0, preferred) }) {
            let match = urls.remove(at: idx)
            urls.insert(match, at: 0)
        }
        var lastError: Error?
        for url in urls {
            do {
                let client = try PlexClient(endpoint: url)
                let verified = try await client.verifyServer(
                    token: server.accessToken,
                    clientIdentifier: accountSession?.clientIdentifier ?? TVAccountVault.plexClientIdentifier(),
                    expectedServerID: server.id,
                    username: accountSession?.username
                )
                try TVAccountVault.savePlexServerSession(verified)
                try await activate(session: verified, client: client)
                return
            } catch {
                lastError = error
            }
        }
        errorMessage = lastError?.localizedDescription ?? PlexClientError.invalidAddress.localizedDescription
    }

    func connectDirect(serverText: String, token: String) async {
        let trimmed = serverText.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = trimmed.contains("://") ? trimmed : "http://\(trimmed)"
        guard let url = URL(string: normalized), url.host != nil else {
            errorMessage = PlexClientError.invalidAddress.localizedDescription
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let client = try PlexClient(endpoint: url)
            let verified = try await client.verifyServer(
                token: token,
                clientIdentifier: TVAccountVault.plexClientIdentifier()
            )
            try TVAccountVault.savePlexServerSession(verified)
            try await activate(session: verified, client: client)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func disconnect(clearAccount: Bool) {
        #if DEBUG
        guard !isOfflineMediaFixture else { return }
        #endif
        cancelPINFlow()
        if let ep = session?.endpoint ?? initialServer {
            try? TVAccountVault.clearPlexServerSession(endpoint: ep)
        }
        if clearAccount {
            try? TVAccountVault.clearPlexAccountSession()
            accountSession = nil
            discoveredServers = []
        }
        session = nil
        activeClient = nil
        sections = []
        continueWatching = []
        searchResults = []
        artworkCache.removeAll()
        errorMessage = nil
    }

    func refresh() async {
        guard let session, let activeClient else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            try await loadCatalog(session: session, client: activeClient)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func items(sectionKey: String, start: Int = 0) async throws -> (items: [PlexMediaItem], totalSize: Int) {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        return try await activeClient.items(session, sectionKey: sectionKey, start: start, size: 60)
    }

    func children(ratingKey: String) async throws -> [PlexMediaItem] {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        return try await activeClient.children(session, ratingKey: ratingKey)
    }

    func detail(ratingKey: String) async throws -> PlexMediaItem {
        guard let session, let activeClient else { throw PlexClientError.unauthorized }
        return try await activeClient.metadata(session, ratingKey: ratingKey)
    }

    func runSearch() async {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let session, let activeClient else {
            searchResults = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            searchResults = try await activeClient.search(session, query: trimmed)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func artwork(path: String?) async -> UIImage? {
        guard let path, !path.isEmpty, let session, let activeClient else { return nil }
        if let cached = artworkCache[path] { return cached }
        guard let data = try? await activeClient.fetchPhoto(session, path: path, width: 480),
              let image = UIImage(data: data) else {
            return nil
        }
        if artworkCache.count > 100 { artworkCache.removeAll() }
        artworkCache[path] = image
        return image
    }

    func resumeSeconds(for item: PlexMediaItem) -> Double? {
        guard let session else { return item.resumeSeconds }
        let key = "plex:" + LocalPlaybackResumeStore.key(
            server: session.endpoint,
            account: session.username ?? session.clientIdentifier,
            path: session.serverID + "/" + item.ratingKey,
            byteLength: nil,
            modifiedAt: nil
        )
        if let local = LocalPlaybackResumeStore.shared.entry(for: key)?.positionSeconds, local >= 3 {
            if let dur = item.durationSeconds, local >= dur - 5 { return nil }
            return local
        }
        return item.resumeSeconds
    }

    func makePlayback(
        item: PlexMediaItem,
        siblingItems: [PlexMediaItem] = [],
        fromBeginning: Bool,
        transcodeOnly: Bool
    ) -> TVPlexPlaybackSheet? {
        guard let session, let activeClient else { return nil }
        let playable = siblingItems.filter(\.isPlayableVideo)
        if playable.count > 1, let startIndex = playable.firstIndex(where: { $0.ratingKey == item.ratingKey }) {
            let queue = playable.map { entry in
                let adapter = TVPlaybackSourceAdapter.plex(
                    client: activeClient,
                    session: session,
                    item: entry,
                    resume: entry.ratingKey == item.ratingKey ? !fromBeginning : true,
                    transcodeOnly: transcodeOnly
                )
                return TVVideoPlaybackQueueItem(
                    stableID: entry.ratingKey,
                    title: entry.title,
                    subtitle: entry.displaySubtitle,
                    seasonNumber: entry.parentIndex,
                    episodeNumber: entry.index,
                    adapter: adapter
                )
            }
            return TVPlexPlaybackSheet(items: queue, startingIndex: startIndex)
        }
        let adapter = TVPlaybackSourceAdapter.plex(
            client: activeClient,
            session: session,
            item: item,
            resume: !fromBeginning,
            transcodeOnly: transcodeOnly
        )
        let queueItem = TVVideoPlaybackQueueItem(
            stableID: item.ratingKey,
            title: item.title,
            subtitle: item.displaySubtitle,
            adapter: adapter
        )
        return TVPlexPlaybackSheet(items: [queueItem], startingIndex: 0)
    }

    private func activate(session: PlexServerSession, client: PlexClient) async throws {
        self.session = session
        self.endpoint = session.endpoint
        self.activeClient = client
        try await loadCatalog(session: session, client: client)
    }

    private func loadCatalog(session: PlexServerSession, client: PlexClient) async throws {
        async let sectionsTask = client.sections(session)
        async let continueTask = client.continueWatching(session, count: 20)
        let fetchedSections = try await sectionsTask
        let fetchedContinue = (try? await continueTask) ?? []
        sections = fetchedSections.filter(\.isVideoLibrary)
        continueWatching = fetchedContinue.filter(\.isPlayableVideo)
    }
}

struct TVPlexEntry: View {
    @EnvironmentObject private var state: TVAppState
    @StateObject private var store: TVPlexStore
    @State private var serverInput = ""
    @State private var tokenInput = ""
    @FocusState private var catalogFocus: String?

    init(initialServer: URL? = nil) {
        _store = StateObject(wrappedValue: TVPlexStore(initialServer: initialServer))
    }

    #if DEBUG
    init(offlineMediaFixture: Void) {
        _store = StateObject(wrappedValue: TVPlexStore(offlineMediaFixture: ()))
    }
    #endif

    var body: some View {
        Group {
            if let session = store.session {
                catalogPage(session: session)
            } else {
                connectPage
            }
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .task {
            if serverInput.isEmpty {
                if let initial = store.initialServer {
                    serverInput = initial.absoluteString
                } else if let host = state.nasAccount?.server.host {
                    serverInput = "http://\(host):32400"
                }
            }
            await store.restoreIfAvailable()
        }
    }

    private var connectPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(
                    title: "Plex",
                    subtitle: "使用 plex.tv 扫码/四位 PIN 码登录自动发现服务器，或直接输入局域网地址与 X-Plex-Token"
                )

                VStack(alignment: .leading, spacing: 20) {
                    Text("plex.tv 电视授权与服务器发现").font(TVType.section)
                    if let challenge = store.pinChallenge {
                        HStack(spacing: 36) {
                            if let qr = qrImage(for: challenge.authURL) {
                                Image(uiImage: qr)
                                    .interpolation(.none)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 240, height: 240)
                                    .padding(18)
                                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                            }
                            VStack(alignment: .leading, spacing: 14) {
                                Text("手机扫码或在浏览器访问 plex.tv/link 输入：")
                                    .font(TVType.body)
                                Text(challenge.code)
                                    .font(.system(size: 56, weight: .bold, design: .monospaced))
                                    .foregroundStyle(TVTheme.accent)
                                HStack(spacing: 12) {
                                    ProgressView()
                                    Text("等待授权确认中…")
                                        .font(TVType.caption)
                                        .foregroundStyle(TVTheme.note)
                                }
                                Button("取消等待", role: .cancel) {
                                    store.cancelPINFlow()
                                }
                                .buttonStyle(TVTileStyle())
                            }
                        }
                    } else if !store.discoveredServers.isEmpty {
                        ForEach(store.discoveredServers) { server in
                            Button {
                                Task { await store.connect(server: server) }
                            } label: {
                                TVFeatureTile(
                                    title: server.name,
                                    subtitle: "\(server.connections.count) 条服务器地址可用",
                                    symbol: "play.circle.fill"
                                )
                            }
                            .buttonStyle(TVTileStyle())
                        }
                        Button("重新获取服务器列表") {
                            if let account = store.accountSession {
                                Task { await store.loadServers(account: account) }
                            }
                        }
                        .buttonStyle(TVTileStyle())
                    } else {
                        Button {
                            Task { await store.startPINFlow() }
                        } label: {
                            Label(store.isLoading ? "正在请求授权码…" : "生成 Plex PIN 授权码", systemImage: "qrcode")
                                .font(TVType.body.weight(.semibold))
                                .padding(.horizontal, 28)
                                .padding(.vertical, 16)
                        }
                        .buttonStyle(TVTileStyle())
                        .disabled(store.isLoading)
                        .accessibilityIdentifier("tv.plex.pin")
                    }
                }
                .tvMediaGroup(card: true, inset: 30)

                VStack(alignment: .leading, spacing: 18) {
                    Text("直接服务器令牌登录").font(TVType.section)
                    TextField("服务器地址（如 http://nas.local:32400）", text: $serverInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    SecureField("X-Plex-Token", text: $tokenInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        Task { await store.connectDirect(serverText: serverInput, token: tokenInput) }
                    } label: {
                        Label("验证并连接", systemImage: "arrow.right.circle.fill")
                            .font(TVType.body.weight(.semibold))
                            .padding(.horizontal, 28)
                            .padding(.vertical, 16)
                    }
                    .buttonStyle(TVTileStyle())
                    .disabled(store.isLoading || serverInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || tokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .tvMediaGroup(card: true, inset: 30)

                if let errorMessage = store.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(TVType.body)
                        .foregroundStyle(.orange)
                }
            }
            .tvPageInsets()
        }
    }

    private func catalogPage(session: PlexServerSession) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                HStack(alignment: .bottom, spacing: 24) {
                    TVPageHeading(
                        title: session.serverName,
                        subtitle: [session.username, NetworkConnectionAddress.displayText(for: session.endpoint)]
                            .compactMap { $0 }
                            .joined(separator: " · ")
                    )
                    Spacer()
                    TVHeaderActionButton(title: "刷新", systemImage: "arrow.clockwise") {
                        Task { await store.refresh() }
                    }
                    .focused($catalogFocus, equals: "refresh")

                    TVHeaderActionButton(title: "退出", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                        store.disconnect(clearAccount: true)
                    }
                    .focused($catalogFocus, equals: "disconnect")
                }
                .focusSection()

                HStack(spacing: 16) {
                    TextField("搜索影片或剧集", text: $store.searchQuery)
                        .focused($catalogFocus, equals: "search-field")
                        .submitLabel(.search)
                        .onSubmit { Task { await store.runSearch() } }
                    Button {
                        Task { await store.runSearch() }
                    } label: {
                        Label("搜索", systemImage: "magnifyingglass")
                            .font(TVType.body.weight(.semibold))
                            .padding(.horizontal, 24)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVTileStyle())
                    .focused($catalogFocus, equals: "search")
                }
                .tvMediaGroup()

                if !store.searchResults.isEmpty {
                    TVPlexPosterRow(title: "搜索结果（\(store.searchResults.count)）", store: store,
                                   items: store.searchResults, focus: $catalogFocus, prefix: "search-result.")
                }

                TVFeatureSection(title: "媒体库") {
                    if store.sections.isEmpty {
                        Text("暂无视频媒体库").font(TVType.body).foregroundStyle(TVTheme.note)
                    } else {
                        TVRootFeatureGroup {
                            ForEach(store.sections) { section in
                                NavigationLink {
                                    TVPlexSectionView(store: store, section: section)
                                } label: {
                                    TVFeatureTile(
                                        title: section.title,
                                        subtitle: section.type == "show" ? "剧集" : "电影",
                                        symbol: section.type == "show" ? "tv" : "film"
                                    )
                                }
                                .focused($catalogFocus, equals: "library." + section.id)
                            }
                        }
                        .tvInformationLayout()
                    }
                }

                if !store.continueWatching.isEmpty {
                    TVPlexPosterRow(title: "继续观看", store: store, items: store.continueWatching,
                                   focus: $catalogFocus, prefix: "resume.")
                }

                if let errorMessage = store.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(TVType.body)
                        .foregroundStyle(.orange)
                }
            }
            .tvPageInsets()
        }
        .tvReturnFocus($catalogFocus)
    }

    private func qrImage(for url: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(output, from: output.extent) else {
            return nil
        }
        return UIImage(cgImage: cg)
    }
}

private struct TVPlexSectionView: View {
    @ObservedObject var store: TVPlexStore
    let section: PlexLibrarySection
    @State private var items: [PlexMediaItem] = []
    @State private var nextOffset = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorText: String?
    @FocusState private var focusedItem: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: section.title, subtitle: "\(items.count) 项")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250, maximum: 320), spacing: 24)], spacing: 24) {
                    ForEach(items) { item in
                        TVPlexItemLink(store: store, item: item)
                            .focused($focusedItem, equals: item.id)
                    }
                }
                .tvMediaGroup()
                if isLoading {
                    ProgressView("正在加载…")
                } else if let errorText {
                    Text(errorText).foregroundStyle(.orange)
                } else if hasMore {
                    Button("加载更多") { Task { await loadPage() } }
                        .buttonStyle(TVTileStyle())
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .tvReturnFocus($focusedItem)
        .task {
            if nextOffset == 0, hasMore {
                await loadPage()
            }
        }
    }

    private func loadPage() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let page = try await store.items(sectionKey: section.id, start: nextOffset)
            var seen = Set(items.map(\.id))
            items += page.items.filter { seen.insert($0.id).inserted }
            nextOffset += page.items.count
            hasMore = !page.items.isEmpty && nextOffset < page.totalSize
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct TVPlexChildrenView: View {
    @ObservedObject var store: TVPlexStore
    let parent: PlexMediaItem
    @State private var children: [PlexMediaItem] = []
    @State private var isLoading = true
    @State private var errorText: String?
    @FocusState private var focusedItem: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVLayout.sectionGap) {
                TVPageHeading(title: parent.title, subtitle: parent.displaySubtitle ?? "")
                if isLoading {
                    ProgressView("正在加载…")
                } else if let errorText {
                    Text(errorText).foregroundStyle(.orange)
                } else {
                    let playableChildren = children.filter(\.isPlayableVideo)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260, maximum: 340), spacing: 24)], spacing: 24) {
                        ForEach(children) { child in
                            TVPlexItemLink(store: store, item: child, siblingItems: playableChildren)
                                .focused($focusedItem, equals: child.id)
                        }
                    }
                    .tvMediaGroup()
                }
            }
            .tvPageInsets()
        }
        .tvPageTheme(continuousCanvas: true)
        .tvNavigationBack()
        .tvReturnFocus($focusedItem)
        .task(id: parent.ratingKey) {
            isLoading = true
            errorText = nil
            do {
                children = try await store.children(ratingKey: parent.ratingKey)
            } catch {
                errorText = error.localizedDescription
            }
            isLoading = false
        }
    }
}

private struct TVPlexPosterRow: View {
    let title: String
    @ObservedObject var store: TVPlexStore
    let items: [PlexMediaItem]
    let focus: FocusState<String?>.Binding
    let prefix: String

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title).font(TVType.section)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 22) {
                    ForEach(items) { item in
                        TVPlexItemLink(store: store, item: item)
                            .focused(focus, equals: prefix + item.id)
                            .accessibilityIdentifier("tv.plex." + prefix + item.id)
                            .frame(width: 260)
                    }
                }
                .padding(.vertical, 6)
            }
        }
        .tvMediaGroup()
    }
}

private struct TVPlexItemLink: View {
    @ObservedObject var store: TVPlexStore
    let item: PlexMediaItem
    var siblingItems: [PlexMediaItem] = []

    var body: some View {
        NavigationLink {
            if item.isContainer {
                TVPlexChildrenView(store: store, parent: item)
            } else {
                TVPlexDetailView(store: store, item: item, siblingItems: siblingItems)
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                TVPlexArtwork(store: store, path: item.thumb, isContainer: item.isContainer)
                    .frame(height: 300)
                Text(item.title)
                    .font(TVType.body.weight(.semibold))
                    .lineLimit(1)
                if let sub = item.displaySubtitle {
                    Text(sub)
                        .font(TVType.caption)
                        .foregroundStyle(TVTheme.note)
                        .lineLimit(1)
                }
            }
            .padding(14)
        }
        .buttonStyle(TVTileStyle())
    }
}

private struct TVPlexArtwork: View {
    @ObservedObject var store: TVPlexStore
    let path: String?
    let isContainer: Bool
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            TVTheme.surface
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: isContainer ? "folder" : "play.circle")
                    .font(.system(size: 44))
                    .foregroundStyle(.secondary)
            }
        }
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .task(id: path) {
            image = await store.artwork(path: path)
        }
    }
}

private struct TVPlexDetailView: View {
    @ObservedObject var store: TVPlexStore
    let item: PlexMediaItem
    var siblingItems: [PlexMediaItem] = []
    @State private var detail: PlexMediaItem?
    @State private var playback: TVPlexPlaybackSheet?

    @FocusState private var focusedPlayback: String?
    @State private var playbackOrigin = "tv.plex.play"

    private var current: PlexMediaItem { detail ?? item }

    var body: some View {
        let hasResume = (store.resumeSeconds(for: current) ?? 0) > 0
        ScrollView {
            MediaCinemaDetailHero(
                ambientColor: Color(red: 0.04, green: 0.05, blue: 0.07)
            ) {
                TVPlexArtwork(store: store, path: current.art ?? current.thumb, isContainer: false)
            } logo: {
                MediaEditorialTitleBlock(title: current.title, centered: false)
            } content: {
                VStack(alignment: .leading, spacing: 18) {
                    MediaEditorialSpecStrip(
                        yearOrDate: current.displaySubtitle,
                        pills: ["Plex"],
                        centered: false
                    )
                    MediaEditorialOverview(current.summary, lines: 5)
                    if let media = current.media.first {
                        MediaEditorialTechnicalDetails(video: media.videoCodec?.uppercased(),
                            audio: media.audioCodec?.uppercased(),
                            container: media.parts.first?.container ?? media.container,
                            size: media.parts.first?.size)
                    }

                    HStack(spacing: 16) {
                        Button {
                            playbackOrigin = "tv.plex.play"
                            playback = store.makePlayback(item: current, siblingItems: siblingItems, fromBeginning: false, transcodeOnly: false)
                        } label: {
                            MediaCinemaPlayLabel(Text(hasResume ? "继续播放" : "立即播放"))
                        }
                        .buttonStyle(MediaCinemaPrimaryButtonStyle(accent: TVTheme.accent))
                        .focused($focusedPlayback, equals: "tv.plex.play")
                        .accessibilityIdentifier("tv.plex.play")

                        if hasResume {
                            Button {
                                playbackOrigin = "tv.plex.restart"
                                playback = store.makePlayback(item: current, siblingItems: siblingItems, fromBeginning: true, transcodeOnly: false)
                            } label: {
                                Image(systemName: PlaybackControlDesign.restartSymbol)
                            }
                            .buttonStyle(MediaCinemaCircleIconStyle())
                            .accessibilityLabel(Text("从头播放"))
                            .focused($focusedPlayback, equals: "tv.plex.restart")
                        }

                        Button {
                            playbackOrigin = "tv.plex.transcode"
                            playback = store.makePlayback(item: current, siblingItems: siblingItems, fromBeginning: false, transcodeOnly: true)
                        } label: {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        .buttonStyle(MediaCinemaCircleIconStyle())
                        .accessibilityLabel(Text("HLS 转码"))
                        .focused($focusedPlayback, equals: "tv.plex.transcode")
                    }
                    .tvMediaGroup()
                }
            }
            .focusSection()
        }
        .background { Color(red: 0.04, green: 0.05, blue: 0.07).ignoresSafeArea() }
        .ignoresSafeArea(.container, edges: [.top, .horizontal])
        .tvNavigationBack()
        .task(id: item.ratingKey) {
            if let full = try? await store.detail(ratingKey: item.ratingKey) {
                detail = full
            }
        }
        .fullScreenCover(item: $playback, onDismiss: {
            focusedPlayback = playbackOrigin == "tv.plex.restart" && (store.resumeSeconds(for: current) ?? 0) <= 0
                ? "tv.plex.play" : playbackOrigin
        }) { sheet in
            TVUnifiedPlaybackView(items: sheet.items, startingIndex: sheet.startingIndex) {
                playback = nil
                Task {
                    if let full = try? await store.detail(ratingKey: item.ratingKey) {
                        detail = full
                    }
                }
            }
        }
    }
}
