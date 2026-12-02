import SwiftUI
import NetworkMedia

struct EmbyLibraryView: View {
    let title: String
    @StateObject private var store: EmbyLibraryStore

    init(title: String, endpoint: URL, acceptsPinnedCertificate: Bool) {
        self.title = title
        _store = StateObject(wrappedValue: EmbyLibraryStore(endpoint: endpoint,
            acceptsPinnedCertificate: acceptsPinnedCertificate))
    }

    var body: some View {
        Group {
            if let session = store.session {
                EmbyCatalogView(store: store)
                    .id(session.userID)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            MediaLibraryMenu {
                                Text(session.username)
                                Button { Task { await store.refresh() } } label: {
                                    Label("action.refresh", systemImage: "arrow.clockwise")
                                }
                                Button(role: .destructive) { Task { await store.disconnect() } } label: {
                                    Label("emby.disconnect", systemImage: "rectangle.portrait.and.arrow.right")
                                }
                            }
                        }
                    }
            } else {
                EmbyLoginView(store: store)
            }
        }
        .nastartPageTheme()
        .navigationTitle(title)
        .task { await store.restore() }
    }
}

private struct EmbyLoginView: View {
    @ObservedObject var store: EmbyLibraryStore
    @State private var usesAPIKey = false
    @State private var username = ""
    @State private var password = ""
    @State private var apiKey = ""
    @State private var users: [EmbyClient.User] = []
    @State private var userID = ""

    var body: some View {
        Form {
            Section("emby.authorization") {
                Picker("emby.authorization", selection: $usesAPIKey) {
                    Text("emby.password").tag(false)
                    Text("emby.api_key").tag(true)
                }.pickerStyle(.segmented)
                if usesAPIKey {
                    SecureField("emby.api_key", text: $apiKey)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("emby.login.apiKey")
                        .onChange(of: apiKey) { _ in
                            users = []
                            userID = ""
                        }
                    if users.isEmpty {
                        Button("emby.load_users") {
                            let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                            Task {
                                let result = await store.users(apiKey: key)
                                guard apiKey.trimmingCharacters(in: .whitespacesAndNewlines) == key else { return }
                                users = result
                                userID = result.count == 1 ? result[0].id : ""
                            }
                        }.disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    } else {
                        Picker("emby.user", selection: $userID) {
                            Text("emby.select_user").tag("")
                            ForEach(users) { Text($0.Name).tag($0.id) }
                        }
                        Button("emby.connect") {
                            let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                            let id = userID
                            Task { await store.signIn(apiKey: key, userID: id) }
                        }.disabled(userID.isEmpty)
                    }
                } else {
                    TextField("emby.user", text: $username).textContentType(.username)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("emby.login.username")
                    SecureField("emby.password", text: $password).textContentType(.password)
                        .accessibilityIdentifier("emby.login.password")
                    Button("emby.connect") {
                        let name = username.trimmingCharacters(in: .whitespacesAndNewlines)
                        let secret = password
                        Task { await store.signIn(username: name, password: secret) }
                    }.disabled(username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("emby.login.connect")
                }
            }.disabled(store.isLoading).nastartListSection()
            if store.isLoading { ProgressView() }
            if let key = store.errorKey {
                Text(LocalizedStringKey(key)).foregroundStyle(.secondary)
            }
        }.nastartReadableWidth()
    }
}

private struct EmbyCatalogView: View {
    @ObservedObject var store: EmbyLibraryStore
    @State private var didSubmitSearch = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    TextField("搜索影片或剧集", text: $store.searchQuery)
                        .submitLabel(.search)
                        .onSubmit {
                            didSubmitSearch = true
                            Task { await store.runSearch() }
                        }
                    Button("搜索") {
                        didSubmitSearch = true
                        Task { await store.runSearch() }
                    }
                    .disabled(store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isSearching)
                }
            }.nastartListSection()

            if didSubmitSearch {
                Section("搜索结果（\(store.searchResults.count)）") {
                    if store.isSearching {
                        ProgressView()
                    } else if store.searchResults.isEmpty {
                        Text("emby.empty").foregroundStyle(.secondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
                                ForEach(store.searchResults) { item in
                                    EmbyItemLink(store: store, item: item).frame(width: 108)
                                }
                            }
                        }
                    }
                }.nastartListSection()
            }

            Section("emby.libraries") {
                if store.libraries.isEmpty {
                    Text("emby.empty").foregroundStyle(.secondary)
                }
                ForEach(store.libraries) { item in
                    NavigationLink {
                        EmbyCollectionView(store: store, parent: item)
                    } label: {
                        Label(item.Name, systemImage: "play.rectangle")
                    }
                }
            }.nastartListSection()
            if !store.resumeItems.isEmpty {
                Section("emby.continue") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(store.resumeItems) { item in
                                EmbyItemLink(store: store, item: item).frame(width: 108)
                            }
                        }
                    }
                }.nastartListSection()
            }
            if let key = store.errorKey { Text(LocalizedStringKey(key)).foregroundStyle(.secondary) }
        }
        .nastartReadableWidth()
        .refreshable { await store.refresh() }
    }
}

private struct EmbyCollectionView: View {
    @ObservedObject var store: EmbyLibraryStore
    let parent: EmbyMediaEntry
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var items: [EmbyMediaEntry] = []
    @State private var nextOffset = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorKey: String?

    var body: some View {
        GeometryReader { geometry in
            let layout = MediaPosterGridLayout.mobile(viewportWidth: geometry.size.width,
                compact: widthClass == .compact, accessibility: typeSize.isAccessibilitySize)
            ScrollView {
                VStack(spacing: 18) {
                    MediaPosterGrid(layout: layout) {
                        ForEach(items) { EmbyItemLink(store: store, item: $0) }
                    }
                    if isLoading {
                        ProgressView()
                    } else if let errorKey {
                        Text(LocalizedStringKey(errorKey)).foregroundStyle(.secondary)
                        Button("action.refresh") { Task { await loadPage() } }
                    } else if hasMore {
                        Button("emby.load_more") { Task { await loadPage() } }
                            .accessibilityIdentifier("emby.collection.loadMore")
                    } else if items.isEmpty {
                        Text("emby.empty").foregroundStyle(.secondary)
                    }
                }
                .frame(width: layout.contentWidth)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
            }
        }
        .nastartPageTheme()
        .navigationTitle(parent.Name)
        .task { if nextOffset == 0, hasMore { await loadPage() } }
    }

    private func loadPage() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        errorKey = nil
        defer { isLoading = false }
        do {
            let page = try await store.items(in: parent.id, start: nextOffset)
            try Task.checkCancellation()
            var seen = Set(items.map(\.id))
            items += page.Items.filter { ($0.isFolder || $0.isVideo) && seen.insert($0.id).inserted }
            nextOffset += page.Items.count
            hasMore = !page.Items.isEmpty && (page.TotalRecordCount.map { nextOffset < $0 } ?? (page.Items.count >= 48))
        } catch {
            if !Task.isCancelled { errorKey = EmbyLibraryStore.message(for: error) }
        }
    }
}

private struct EmbyItemLink: View {
    @ObservedObject var store: EmbyLibraryStore
    @ObservedObject private var resume = LocalPlaybackResumeStore.shared
    let item: EmbyMediaEntry

    var body: some View {
        NavigationLink {
            if item.isFolder { EmbyCollectionView(store: store, parent: item) }
            else { EmbyDetailView(store: store, item: item) }
        } label: {
            MediaPosterCard(title: item.Name, subtitle: item.ProductionYear.map(String.init) ?? "",
                progress: item.RunTimeTicks.flatMap { $0 > 0 ? Double(store.resumeTicks(item)) / Double($0) : nil },
                accent: AppTheme.accent) {
                EmbyArtwork(store: store, item: item)
            }
        }.buttonStyle(.plain)
    }
}

private struct EmbyArtwork: View {
    let store: EmbyLibraryStore
    let item: EmbyMediaEntry
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(Color(uiColor: .tertiarySystemFill))
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { Image(systemName: item.isFolder ? "folder" : "play.rectangle").foregroundStyle(.secondary) }
        }
        .clipped()
        .accessibilityHidden(true)
        .task(id: item.ImageTags?["Primary"]) { image = try? await store.artwork(item) }
    }
}

private struct EmbyDetailView: View {
    @ObservedObject var store: EmbyLibraryStore
    @ObservedObject private var resume = LocalPlaybackResumeStore.shared
    let item: EmbyMediaEntry
    @State private var detail: EmbyMediaEntry?
    @State private var previewSource: MediaLivePreviewSource?
    @AppStorage(AppearancePreferenceKeys.livePosterPreview) private var livePosterPreview = true
    @AppStorage(AppearancePreferenceKeys.liveClipPreviewOnWiFi) private var liveClipPreviewOnWiFi = true
    @ObservedObject private var networkPolicy = MediaLiveNetworkPolicy.shared
    @State private var player: GreenfieldPlaybackLaunchRequest?
    @State private var errorKey: String?
    @StateObject private var preparation = PlaybackPreparation()

    private var current: EmbyMediaEntry { detail ?? item }

    var body: some View {
        ScrollView {
            MediaDetailHero(
                showsPoster: current.ImageTags?["Primary"] != nil,
                preview: previewSource,
                previewPaused: player != nil
            ) {
                EmbyArtwork(store: store, item: current)
            } poster: {
                EmbyArtwork(store: store, item: current)
            } content: {
                MediaDetailHeading(title: current.Name, subtitle: current.ProductionYear.map(String.init) ?? "")
            }
            .task(id: "\(current.id)-\(livePosterPreview)-\(liveClipPreviewOnWiFi)-\(networkPolicy.allowsClipPreview)-\(current.RunTimeTicks ?? 0)") {
                previewSource = nil
                guard livePosterPreview else { return }
                let allowClip = liveClipPreviewOnWiFi && networkPolicy.allowsClipPreview
                previewSource = await store.livePreviewSource(current, allowClip: allowClip)
            }
            VStack(alignment: .leading, spacing: 18) {
                MediaDetailActionRow {
                    Button { play(fromBeginning: false) } label: {
                        Label(LocalizedStringKey(store.resumeTicks(current) > 0 ? "emby.continue" : "emby.play"), systemImage: "play.fill")
                    }.buttonStyle(.borderedProminent).tint(AppTheme.accentDeep).accessibilityIdentifier("emby.detail.play")
                    if store.resumeTicks(current) > 0 {
                        Button("emby.from_beginning") { play(fromBeginning: true) }.buttonStyle(.bordered).tint(AppTheme.accent)
                    }
                }.disabled(preparation.isPreparing)
                if preparation.isPreparing { ProgressView() }
                if let errorKey { Text(LocalizedStringKey(errorKey)).foregroundStyle(.secondary) }
                if let overview = MediaDetailSummary.normalized(current.Overview) {
                    MediaDetailSummary(overview)
                }
            }
            .frame(maxWidth: 820, alignment: .leading)
            .padding(18)
        }
        .mediaDetailScrollContainer()
        .nastartPageTheme()
        .navigationTitle(current.Name)
        .task { await reload() }
        .onDisappear { preparation.cancel() }
        .greenfieldPlaybackCover(item: $player)
        .onChange(of: player?.id) { id in if id == nil { Task { await reload() } } }
    }

    private func reload() async {
        if let value = try? await store.detail(item), !Task.isCancelled { detail = value }
    }

    private func play(fromBeginning: Bool) {
        errorKey = nil
        preparation.start { id in
            do {
                let request = try await store.playback(current, fromBeginning: fromBeginning)
                guard preparation.isCurrent(id) else {
                    request.playbackTracker?.releasePreparedResources()
                    return
                }
                PlayerOrientationController.prepareForPresentation(request.initialOrientationMode)
                player = request.greenfieldPlaybackLaunchRequest()
            } catch {
                guard preparation.isCurrent(id), !(error is CancellationError) else { return }
                errorKey = EmbyLibraryStore.message(for: error)
            }
        }
    }
}
