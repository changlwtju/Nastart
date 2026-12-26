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
        .nastartPageTheme(continuousCanvas: true)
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
                Text(LocalizedStringKey(key)).foregroundStyle(DeviceInformationStyle.note)
            }
        }.nastartPageList().nastartStackedRoot()
    }
}

private struct EmbyCatalogView: View {
    @ObservedObject var store: EmbyLibraryStore
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var didSubmitSearch = false

    var body: some View {
        let libraryColumns = Array(repeating: GridItem(.flexible(), spacing: 14), count: widthClass == .regular ? 3 : 2)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                    TextField("搜索影片或剧集", text: $store.searchQuery)
                        .submitLabel(.search)
                        .onSubmit {
                            didSubmitSearch = true
                            Task { await store.runSearch() }
                        }
                    if !store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("搜索") {
                            didSubmitSearch = true
                            Task { await store.runSearch() }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(AppTheme.accent, in: Capsule())
                        .disabled(store.isSearching)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .nastartSurface()
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                if didSubmitSearch {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("搜索结果（\(store.searchResults.count)）")
                            .font(.headline.weight(.semibold))
                        if store.isSearching {
                            ProgressView()
                        } else if store.searchResults.isEmpty {
                            Text("emby.empty").foregroundStyle(DeviceInformationStyle.note)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(alignment: .top, spacing: 12) {
                                    ForEach(store.searchResults) { item in
                                        EmbyItemLink(store: store, item: item).frame(width: 112)
                                    }
                                }
                            }
                        }
                    }
                }

                NavigationLink {
                    EmbyCollectionView(store: store, parent: nil)
                } label: {
                    Label("category.favorites", systemImage: "heart")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .nastartSurface()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("emby.favorites")

                VStack(alignment: .leading, spacing: 12) {
                    Text("emby.libraries")
                        .font(.title3.weight(.bold))
                    if store.libraries.isEmpty {
                        Text("emby.empty").foregroundStyle(DeviceInformationStyle.note)
                    } else {
                        LazyVGrid(columns: libraryColumns, spacing: 14) {
                            ForEach(store.libraries) { item in
                                NavigationLink {
                                    EmbyCollectionView(store: store, parent: item)
                                } label: {
                                    ZStack(alignment: .bottomLeading) {
                                        EmbyArtwork(store: store, item: item, maxWidth: 640)
                                        LinearGradient(
                                            colors: [.clear, .black.opacity(0.32), .black.opacity(0.84)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.Name)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(.white)
                                                    .lineLimit(1)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.white.opacity(0.8))
                                        }
                                        .padding(12)
                                    }
                                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(.white.opacity(0.14), lineWidth: 0.75)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !store.resumeItems.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("emby.continue")
                            .font(.title3.weight(.bold))
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
                                ForEach(store.resumeItems) { item in
                                    EmbyItemLink(store: store, item: item).frame(width: 112)
                                }
                            }
                        }
                    }
                }

                if let key = store.errorKey {
                    Text(LocalizedStringKey(key)).foregroundStyle(DeviceInformationStyle.note)
                }
            }
            .frame(maxWidth: 820, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await store.refresh() }
    }
}

private struct EmbyCollectionView: View {
    @ObservedObject var store: EmbyLibraryStore
    let parent: EmbyMediaEntry?
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var items: [EmbyMediaEntry] = []
    @State private var nextOffset = 0
    @State private var hasMore = true
    @State private var requestID: UUID?
    @State private var loadedRevision: Int?
    @State private var errorKey: String?
    @State private var seriesDetail: EmbyMediaEntry?

    private var favorites: Bool { parent == nil }
    private var revision: Int { favorites ? store.favoritesRevision : 0 }
    private var visibleItems: [EmbyMediaEntry] {
        favorites ? items.filter { store.presentedItem($0).UserData?.IsFavorite != false } : items
    }

    var body: some View {
        GeometryReader { geometry in
            let layout = MediaPosterGridLayout.mobile(viewportWidth: geometry.size.width,
                compact: widthClass == .compact, accessibility: typeSize.isAccessibilitySize)
            ScrollView {
                VStack(spacing: 18) {
                    MediaPosterGrid(layout: layout) {
                        ForEach(visibleItems) { EmbyItemLink(store: store, item: $0) }
                    }
                    if requestID != nil {
                        ProgressView()
                    } else if let errorKey {
                        Text(LocalizedStringKey(errorKey)).foregroundStyle(DeviceInformationStyle.note)
                        Button("action.refresh") { Task { await loadPage() } }
                    } else if hasMore {
                        Button("emby.load_more") { Task { await loadPage() } }
                            .accessibilityIdentifier("emby.collection.loadMore")
                    } else if visibleItems.isEmpty {
                        Text("emby.empty").foregroundStyle(DeviceInformationStyle.note)
                    }
                }
                .frame(width: layout.contentWidth)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
            }
        }
        .nastartPageTheme(continuousCanvas: true)
        .refreshable { await reloadPages() }
        .navigationTitle(parent.map { Text($0.Name) } ?? Text("category.favorites"))
        .toolbar {
            if let seriesDetail {
                ToolbarItem(placement: .navigationBarTrailing) {
                    EmbyItemActions(store: store, item: seriesDetail, includesWatched: false)
                }
            }
        }
        .task(id: revision) {
            if loadedRevision != revision || (nextOffset == 0 && hasMore && errorKey == nil) { await reloadPages() }
        }
        .task(id: parent?.id) {
            if let parent, parent.Type == .series { seriesDetail = try? await store.detail(parent) }
        }
    }

    private func reloadPages() async {
        requestID = nil
        loadedRevision = revision
        nextOffset = 0
        items = []
        hasMore = true
        await loadPage()
    }

    private func loadPage() async {
        guard requestID == nil, hasMore else { return }
        let id = UUID()
        let requestedRevision = revision
        requestID = id
        errorKey = nil
        defer { if requestID == id { requestID = nil } }
        do {
            let page = try await store.items(in: parent?.id, start: nextOffset)
            try Task.checkCancellation()
            guard requestID == id, requestedRevision == revision else { return }
            var seen = Set(items.map(\.id))
            items += page.Items.filter { ($0.isFolder || $0.isVideo) && seen.insert($0.id).inserted }
            nextOffset += page.Items.count
            hasMore = !page.Items.isEmpty && (page.TotalRecordCount.map { nextOffset < $0 } ?? (page.Items.count >= 48))
        } catch {
            if requestID == id, !Task.isCancelled, !(error is CancellationError) {
                errorKey = EmbyLibraryStore.message(for: error)
            }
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
    var maxWidth: Int = 720
    var onImageLoaded: ((UIImage) -> Void)? = nil
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(Color(uiColor: .tertiarySystemFill))
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { Image(systemName: item.isFolder ? "folder" : "play.rectangle").foregroundStyle(.secondary) }
        }
        .clipped()
        .accessibilityHidden(true)
        .task(id: "\(item.id)-\(item.ImageTags?["Primary"] ?? "")-\(maxWidth)") {
            image = try? await store.artwork(item, maxWidth: maxWidth)
            if let image { onImageLoaded?(image) }
        }
    }
}

private struct EmbyItemActions: View {
    @ObservedObject var store: EmbyLibraryStore
    let item: EmbyMediaEntry
    let includesWatched: Bool
    @State private var showsError = false
    @State private var errorMessage: String?

    var body: some View {
        let data = store.presentedItem(item).UserData
        let favorite = data?.IsFavorite == true
        let played = data?.Played == true
        Menu {
            Button {
                update(.favorite(!favorite))
            } label: {
                Label(favorite ? "emby.remove_favorite" : "emby.add_favorite",
                      systemImage: favorite ? "heart.slash" : "heart")
                    .accessibilityIdentifier("emby.item.favorite")
            }
            if includesWatched {
                Button {
                    update(.played(!played))
                } label: {
                    Label(played ? "emby.mark_unplayed" : "emby.mark_played",
                          systemImage: played ? "minus.circle" : "checkmark.circle")
                        .accessibilityIdentifier("emby.item.played")
                }
            }
        } label: {
            Image(systemName: favorite ? "heart.fill" : "ellipsis.circle")
                .font(.title3)
        }
        .disabled(store.pendingItemActions.contains(item.id))
        .accessibilityLabel(Text("emby.item_actions"))
        .accessibilityIdentifier("emby.item.actions")
        .alert("emby.item_update_failed", isPresented: $showsError) {
            Button("action.done", role: .cancel) {}
        } message: {
            if let errorMessage { Text(LocalizedStringKey(errorMessage)) }
        }
    }

    private func update(_ action: EmbyClient.ItemAction) {
        Task {
            do { try await store.updateItem(item, action: action) }
            catch is CancellationError {}
            catch {
                errorMessage = EmbyLibraryStore.message(for: error)
                showsError = true
            }
        }
    }
}

private struct EmbyDetailView: View {
    @ObservedObject var store: EmbyLibraryStore
    @ObservedObject private var resume = LocalPlaybackResumeStore.shared
    let item: EmbyMediaEntry
    @State private var detail: EmbyMediaEntry?
    @State private var previewSource: MediaLivePreviewSource?
    @State private var logoImage: UIImage?
    @State private var ambientPalette: MediaAmbientPalette = .fallback
    @ObservedObject private var mediaAppearance = MediaAppearancePreferences.shared
    private var livePosterPreview: Bool { mediaAppearance.livePosterPreview }
    private var liveClipPreviewOnWiFi: Bool { mediaAppearance.liveClipPreviewOnWiFi }
    @ObservedObject private var networkPolicy = MediaLiveNetworkPolicy.shared
    @State private var player: GreenfieldPlaybackLaunchRequest?
    @State private var errorKey: String?
    @StateObject private var preparation = PlaybackPreparation()

    private var current: EmbyMediaEntry { store.presentedItem(detail ?? item) }

    private var specPills: [String] {
        var pills: [String] = []
        if let duration = current.duration, duration > 60 { pills.append("\(Int(duration / 60)) 分钟") }
        pills.append("Emby")
        return pills
    }

    var body: some View {
        let hasResume = store.resumeTicks(current) > 0
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MediaCinemaDetailHero(
                    ambientColor: ambientPalette.primaryColor,
                    preview: previewSource,
                    previewPaused: player != nil
                ) {
                    EmbyArtwork(store: store, item: current, maxWidth: 1200) { image in
                        Task.detached(priority: .utility) {
                            let palette = MediaAmbientPalette.extract(from: image)
                            await MainActor.run {
                                withAnimation(.easeInOut(duration: 0.45)) {
                                    ambientPalette = palette
                                }
                            }
                        }
                    }
                } logo: {
                    MediaEditorialImageTitle(title: current.Name, image: logoImage.map { Image(uiImage: $0) })
                } content: {
                    MediaEditorialSpecStrip(
                        yearOrDate: current.ProductionYear.map(String.init),
                        duration: current.duration.flatMap { $0 > 60 ? "\(Int($0 / 60)) 分钟" : nil },
                        pills: specPills,
                        centered: true
                    )
                }
                .task(id: "\(current.id)-\(livePosterPreview)-\(liveClipPreviewOnWiFi)-\(networkPolicy.allowsClipPreview)-\(current.RunTimeTicks ?? 0)") {
                    previewSource = nil
                    guard livePosterPreview else { return }
                    let allowClip = liveClipPreviewOnWiFi && networkPolicy.allowsClipPreview
                    previewSource = await store.livePreviewSource(current, allowClip: allowClip)
                }
                .task(id: "\(current.id)-\(current.ImageTags?["Logo"] ?? "")") {
                    logoImage = nil
                    let image = await store.logo(current)
                    if !Task.isCancelled { logoImage = image }
                }

                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        Button { play(fromBeginning: false) } label: {
                            MediaCinemaPlayLabel(Text(LocalizedStringKey(hasResume ? "emby.continue" : "emby.play")),
                                isPreparing: preparation.isPreparing)
                        }
                        .buttonStyle(MediaCinemaPrimaryButtonStyle(accent: AppTheme.accent))
                        .accessibilityIdentifier("emby.detail.play")

                        if hasResume {
                            Button { play(fromBeginning: true) } label: {
                                VStack(spacing: 2) {
                                    Image(systemName: PlaybackControlDesign.restartSymbol)
                                        .font(.system(size: 14, weight: .semibold))
                                    Text("从头")
                                        .font(.caption2.weight(.medium))
                                }
                            }
                            .buttonStyle(MediaCinemaAuxButtonStyle())
                        }
                        if let detail {
                            EmbyItemActions(store: store, item: detail, includesWatched: true)
                                .buttonStyle(.bordered)
                        }
                    }
                    .disabled(preparation.isPreparing || store.pendingItemActions.contains(item.id))

                    if preparation.isPreparing { ProgressView().tint(.white) }
                    if let errorKey { Text(LocalizedStringKey(errorKey)).foregroundStyle(DeviceInformationStyle.note) }
                    MediaEditorialOverview(current.Overview)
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
