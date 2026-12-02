import NetworkMedia
import SwiftUI

struct PlexLibraryView: View {
    let title: String
    @StateObject private var store: PlexStore

    init(
        title: String = "Plex",
        endpoint: URL,
        allowsSelfSignedCertificates: Bool = false,
        dsmSession: DSMSession? = nil
    ) {
        self.title = title
        _store = StateObject(
            wrappedValue: PlexStore(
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
                PlexCatalogView(store: store)
                    .id(session.serverID)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Menu {
                                Text(session.serverName + (session.username.map { " · \($0)" } ?? ""))
                                Button {
                                    Task { await store.refresh() }
                                } label: {
                                    Label("action.refresh", systemImage: "arrow.clockwise")
                                }
                                Button(role: .destructive) {
                                    Task { await store.disconnect(clearAccount: false) }
                                } label: {
                                    Label("断开当前服务器", systemImage: "rectangle.portrait.and.arrow.right")
                                }
                                if store.accountSession != nil {
                                    Button(role: .destructive) {
                                        Task { await store.disconnect(clearAccount: true) }
                                    } label: {
                                        Label("退出 plex.tv 账号", systemImage: "person.crop.circle.badge.xmark")
                                    }
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                        }
                    }
            } else {
                PlexLoginView(store: store)
            }
        }
        .nastartPageTheme()
        .navigationTitle(title)
        .task {
            await store.restore()
        }
    }
}

private struct PlexLoginView: View {
    @ObservedObject var store: PlexStore
    @Environment(\.openURL) private var openURL
    @State private var authMode = 0
    @State private var serverAddress = ""
    @State private var tokenInput = ""

    var body: some View {
        Form {
            Section("连接方式") {
                Picker("连接方式", selection: $authMode) {
                    Text("plex.tv 扫码/网页授权").tag(0)
                    Text("直接服务器令牌").tag(1)
                }
                .pickerStyle(.segmented)
            }
            .nastartListSection()

            if authMode == 0 {
                Section("plex.tv PIN 授权与服务器发现") {
                    if let challenge = store.pinChallenge {
                        HStack {
                            Text("授权码")
                            Spacer()
                            Text(challenge.code)
                                .font(.title2.monospaced().bold())
                                .textSelection(.enabled)
                        }
                        Button {
                            openURL(challenge.authURL)
                        } label: {
                            Label("在浏览器中授权登录 Plex", systemImage: "safari")
                        }
                        HStack {
                            ProgressView()
                            Text("正在等待网页授权完成…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Button("取消等待", role: .cancel) {
                            store.cancelPINLogin()
                        }
                    } else if !store.discoveredServers.isEmpty {
                        ForEach(store.discoveredServers) { server in
                            Button {
                                Task { await store.connect(server: server) }
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(server.name).font(.headline)
                                    Text("\(server.connections.count) 条可用路线")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        Button("重新发现服务器") {
                            if let account = store.accountSession {
                                Task { await store.loadServers(account: account) }
                            }
                        }
                    } else {
                        Button {
                            Task { await store.startPINLogin() }
                        } label: {
                            Label("获取 Plex PIN 授权码", systemImage: "person.badge.key")
                        }
                        .disabled(store.isLoading)
                    }
                }
                .nastartListSection()
            } else {
                Section("直接接入 Plex Media Server") {
                    TextField("服务器地址（留空则使用默认地址）", text: $serverAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    SecureField("X-Plex-Token", text: $tokenInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        Task {
                            await store.connectDirect(serverAddress: serverAddress, token: tokenInput)
                        }
                    } label: {
                        Label("验证并连接", systemImage: "arrow.right.circle")
                    }
                    .disabled(store.isLoading || tokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .nastartListSection()
            }

            if store.isLoading {
                Section { ProgressView("正在连接 Plex…") }.nastartListSection()
            }
            if let error = store.errorMessage, !error.isEmpty {
                Section {
                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                }
                .nastartListSection()
            }
        }
        .scrollContentBackground(.hidden)
        .nastartReadableWidth()
    }
}

private struct PlexCatalogView: View {
    @ObservedObject var store: PlexStore
    @State private var showSearch = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    TextField("搜索影片或剧集", text: $store.searchQuery)
                        .submitLabel(.search)
                        .onSubmit {
                            showSearch = true
                            Task { await store.runSearch() }
                        }
                    Button("搜索") {
                        showSearch = true
                        Task { await store.runSearch() }
                    }
                    .disabled(store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .nastartListSection()

            if showSearch, !store.searchResults.isEmpty {
                Section("搜索结果（\(store.searchResults.count)）") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(store.searchResults) { item in
                                PlexItemLink(store: store, item: item).frame(width: 112)
                            }
                        }
                    }
                }
                .nastartListSection()
            }

            Section("媒体库") {
                if store.sections.isEmpty {
                    Text("暂无视频媒体库").foregroundStyle(.secondary)
                } else {
                    ForEach(store.sections) { section in
                        NavigationLink {
                            PlexSectionCollectionView(store: store, section: section)
                        } label: {
                            Label(section.title, systemImage: section.type == "show" ? "tv" : "film")
                        }
                    }
                }
            }
            .nastartListSection()

            if !store.continueWatching.isEmpty {
                Section("继续观看") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(store.continueWatching) { item in
                                PlexItemLink(store: store, item: item).frame(width: 112)
                            }
                        }
                    }
                }
                .nastartListSection()
            }

            if let error = store.errorMessage, !error.isEmpty {
                Section {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
                .nastartListSection()
            }
        }
        .nastartReadableWidth()
        .refreshable {
            await store.refresh()
        }
    }
}

private struct PlexSectionCollectionView: View {
    @ObservedObject var store: PlexStore
    let section: PlexLibrarySection
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var items: [PlexMediaItem] = []
    @State private var nextOffset = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorText: String?

    var body: some View {
        GeometryReader { geometry in
            let layout = MediaPosterGridLayout.mobile(
                viewportWidth: geometry.size.width,
                compact: widthClass == .compact,
                accessibility: typeSize.isAccessibilitySize
            )
            ScrollView {
                VStack(spacing: 18) {
                    MediaPosterGrid(layout: layout) {
                        ForEach(items) { item in
                            PlexItemLink(store: store, item: item)
                        }
                    }
                    if isLoading {
                        ProgressView()
                    } else if let errorText {
                        Text(errorText).foregroundStyle(.secondary)
                        Button("action.refresh") { Task { await loadPage() } }
                    } else if hasMore {
                        Button("加载更多") { Task { await loadPage() } }
                    } else if items.isEmpty {
                        Text("暂无条目").foregroundStyle(.secondary)
                    }
                }
                .frame(width: layout.contentWidth)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
            }
        }
        .nastartPageTheme()
        .navigationTitle(section.title)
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
            try Task.checkCancellation()
            var seen = Set(items.map(\.id))
            items += page.items.filter { seen.insert($0.id).inserted }
            nextOffset += page.items.count
            hasMore = !page.items.isEmpty && nextOffset < page.totalSize
        } catch {
            if !Task.isCancelled {
                errorText = error.localizedDescription
            }
        }
    }
}

private struct PlexChildrenView: View {
    @ObservedObject var store: PlexStore
    let parent: PlexMediaItem
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var children: [PlexMediaItem] = []
    @State private var nextOffset = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorText: String?

    var body: some View {
        GeometryReader { geometry in
            let layout = MediaPosterGridLayout.mobile(
                viewportWidth: geometry.size.width,
                compact: widthClass == .compact,
                accessibility: typeSize.isAccessibilitySize
            )
            ScrollView {
                VStack(spacing: 18) {
                    MediaPosterGrid(layout: layout) {
                        ForEach(children) { child in
                            PlexItemLink(store: store, item: child)
                        }
                    }
                    if isLoading {
                        ProgressView()
                    } else if let errorText {
                        Text(errorText).foregroundStyle(.secondary)
                        Button("action.refresh") { Task { await loadPage() } }
                    } else if hasMore {
                        Button("加载更多") { Task { await loadPage() } }
                    } else if children.isEmpty {
                        Text("暂无剧集").foregroundStyle(.secondary)
                    }
                }
                .frame(width: layout.contentWidth)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
            }
        }
        .nastartPageTheme()
        .navigationTitle(parent.title)
        .task(id: parent.ratingKey) {
            children = []
            nextOffset = 0
            hasMore = true
            await loadPage()
        }
    }

    private func loadPage() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let page = try await store.childrenPage(ratingKey: parent.ratingKey, start: nextOffset)
            try Task.checkCancellation()
            var seen = Set(children.map(\.id))
            children += page.items.filter { seen.insert($0.id).inserted }
            nextOffset += page.items.count
            hasMore = !page.items.isEmpty && nextOffset < page.totalSize
        } catch {
            if !Task.isCancelled {
                errorText = error.localizedDescription
            }
        }
    }
}

private struct PlexItemLink: View {
    @ObservedObject var store: PlexStore
    @ObservedObject private var resume = LocalPlaybackResumeStore.shared
    let item: PlexMediaItem

    var body: some View {
        NavigationLink {
            if item.isContainer {
                PlexChildrenView(store: store, parent: item)
            } else {
                PlexDetailView(store: store, item: item)
            }
        } label: {
            let progress: Double? = {
                guard let dur = item.durationSeconds, dur > 0, let resume = store.resumeSeconds(for: item) else {
                    return nil
                }
                return min(1, max(0, resume / dur))
            }()
            MediaPosterCard(
                title: item.title,
                subtitle: item.displaySubtitle ?? "",
                progress: progress,
                accent: AppTheme.accent
            ) {
                PlexArtwork(store: store, path: item.thumb, isContainer: item.isContainer)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct PlexArtwork: View {
    let store: PlexStore
    let path: String?
    let isContainer: Bool
    var onImageLoaded: ((UIImage) -> Void)? = nil
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(Color(uiColor: .tertiarySystemFill))
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: isContainer ? "folder" : "play.circle")
                    .foregroundStyle(.secondary)
            }
        }
        .clipped()
        .accessibilityHidden(true)
        .task(id: path) {
            image = await store.artwork(path: path)
            if let image { onImageLoaded?(image) }
        }
    }
}

private struct PlexDetailView: View {
    @ObservedObject var store: PlexStore
    @ObservedObject private var resume = LocalPlaybackResumeStore.shared
    let item: PlexMediaItem
    @State private var detail: PlexMediaItem?
    @State private var ambientPalette: MediaAmbientPalette = .fallback
    @State private var player: GreenfieldPlaybackLaunchRequest?
    @State private var errorText: String?
    @StateObject private var preparation = PlaybackPreparation()

    private var current: PlexMediaItem { detail ?? item }

    var body: some View {
        let hasResume = (store.resumeSeconds(for: current) ?? 0) > 0
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MediaCinemaDetailHero(ambientColor: ambientPalette.primaryColor) {
                    PlexArtwork(store: store, path: current.thumb ?? current.art, isContainer: false) { image in
                        Task.detached(priority: .utility) {
                            let palette = MediaAmbientPalette.extract(from: image)
                            await MainActor.run {
                                withAnimation(.easeInOut(duration: 0.45)) { ambientPalette = palette }
                            }
                        }
                    }
                } logo: {
                    MediaEditorialTitleBlock(title: current.title, centered: true, hasLogo: false) {
                        EmptyView()
                    }
                } content: {
                    MediaEditorialSpecStrip(
                        yearOrDate: current.displaySubtitle,
                        pills: ["Plex"],
                        centered: true
                    )
                }

                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        Button { play(fromBeginning: false, transcodeOnly: false) } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().fill(Color.white).frame(width: 34, height: 34)
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(.black)
                                }
                                Text(hasResume ? "继续播放" : "播放")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(MediaCinemaPrimaryButtonStyle(accent: AppTheme.accent))

                        if hasResume {
                            Button { play(fromBeginning: true, transcodeOnly: false) } label: {
                                VStack(spacing: 2) {
                                    Image(systemName: PlaybackControlDesign.restartSymbol)
                                        .font(.system(size: 14, weight: .semibold))
                                    Text("从头")
                                        .font(.caption2.weight(.medium))
                                }
                            }
                            .buttonStyle(MediaCinemaAuxButtonStyle())
                        }

                        Button { play(fromBeginning: false, transcodeOnly: true) } label: {
                            VStack(spacing: 2) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 14, weight: .semibold))
                                Text("HLS")
                                    .font(.caption2.weight(.medium))
                            }
                        }
                        .buttonStyle(MediaCinemaAuxButtonStyle())
                    }
                    .disabled(preparation.isPreparing)

                    if preparation.isPreparing { ProgressView("正在准备流媒体…").tint(.white) }
                    if let errorText { Text(errorText).foregroundStyle(.red) }
                    if let summary = MediaDetailSummary.normalized(current.summary) {
                        MediaDetailSection(title: Text("影片简介")) {
                            MediaDetailSummary(summary)
                        }
                    }
                }
                .frame(maxWidth: 820, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 36)
                .frame(maxWidth: .infinity)
            }
        }
        .mediaDetailScrollContainer()
        .ignoresSafeArea(.container, edges: .top)
        .background { MediaAmbientBackdropCanvas(palette: ambientPalette) }
        .environment(\.colorScheme, .dark)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        .onDisappear { preparation.cancel() }
        .greenfieldPlaybackCover(item: $player)
        .onChange(of: player?.id) { id in
            if id == nil {
                Task { await reload() }
            }
        }
    }

    private func reload() async {
        if let value = try? await store.detail(ratingKey: item.ratingKey), !Task.isCancelled {
            detail = value
        }
    }

    private func play(fromBeginning: Bool, transcodeOnly: Bool) {
        errorText = nil
        preparation.start { id in
            do {
                let request = try await store.playback(
                    item: current,
                    fromBeginning: fromBeginning,
                    transcodeOnly: transcodeOnly
                )
                guard preparation.isCurrent(id) else {
                    request.playbackTracker?.releasePreparedResources()
                    return
                }
                PlayerOrientationController.prepareForPresentation(request.initialOrientationMode)
                player = request.greenfieldPlaybackLaunchRequest()
            } catch {
                guard preparation.isCurrent(id), !(error is CancellationError) else { return }
                errorText = error.localizedDescription
            }
        }
    }
}
