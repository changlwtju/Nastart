#if DEBUG && (os(iOS) || os(tvOS))
import SwiftUI
import os

/// A dedicated Debug root bypassing the normal media-library boot and migration path.
@MainActor public struct WebDAVDebugDiagnosticRoot: View {
    @State private var libraries: [NetworkLibrary]
    @State private var connections: [NetworkStorageConnection] = []
    @State private var didRead = false
    @State private var failed = false
    private let fixtureSource: WebDAVClient?

    public init() {
        _libraries = State(initialValue: [])
        fixtureSource = nil
    }

    init(libraries: [NetworkLibrary], source: WebDAVClient) {
        _libraries = State(initialValue: libraries)
        fixtureSource = source
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("从现有索引选择 WebDAV 库") {
                    ForEach(libraries) { library in
                        NavigationLink {
                            WebDAVDirectoryDiagnosticView(library: library,
                                tmdbAuthorizedByPreference: fixtureSource == nil && UserDefaults.standard.bool(forKey: TMDBPreference.enabledKey),
                                makeSource: { try source(for: library) })
                        } label: { Text(library.name) }
                        .accessibilityIdentifier("network.debug.artwork.library")
                    }
                    if failed { Text("无法读取本地媒体库索引") }
                    else if didRead && libraries.isEmpty { Text("没有已建立索引的 WebDAV 库") }
                }
            }
            .navigationTitle("只读图片诊断 · Debug")
        }
        .task {
            guard !didRead, fixtureSource == nil else { return }
            do {
                // The actor's snapshot read does not invoke the library model or its legacy adoption.
                let saved = try await NetworkLibraryStore.shared.libraries()
                connections = try await NetworkLibraryStore.shared.connections()
                libraries = saved.filter { $0.fileStationAccount == nil && (try? WebDAVScope(address: $0.address)) != nil }
            } catch { failed = true }
            didRead = true
        }
    }

    private func source(for library: NetworkLibrary) throws -> WebDAVClient {
        if let fixtureSource { return fixtureSource }
        let scope = try WebDAVScope(address: library.address)
        let credential: WebDAVCredential
        if let id = library.connectionID {
            guard let connection = connections.first(where: { $0.id == id }),
                  scope.sameOrigin(try WebDAVScope(address: connection.address).baseURL) else { throw NetworkMediaError.outsideRoot }
            credential = try NetworkCredentialVault.load(connection)
        } else {
            credential = try NetworkCredentialVault.load(library)
        }
        return WebDAVClient(scope: scope, credential: credential)
    }
}

@MainActor struct WebDAVDirectoryDiagnosticView: View {
    let library: NetworkLibrary
    let tmdbAuthorizedByPreference: Bool
    let makeSource: () throws -> WebDAVClient
    @State private var query = ""
    @State private var selected: RemoteMediaEntry?
    @State private var request: UUID?
    @State private var report: WebDAVDirectoryDiagnostic.Report?
    @State private var failure: String?
    @State private var includeTMDB = false
    @State private var comparison = ""
    @State private var tmdbEvents: [String] = []

    private var videos: [RemoteMediaEntry] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return Array(library.files.lazy.filter { file in
            !file.isDirectory && (file.path.name as NSString).pathExtension.lowercased() == "mp4" &&
                (file.path.name.localizedStandardContains(query) || file.metadata?.title.localizedStandardContains(query) == true)
        }.prefix(50))
    }

    var body: some View {
        List {
            if let selected {
                Section("确认目标") {
                    Text(selected.path.displayPath)
                    Text("只读取这部 MP4 的父目录及命中的图片。预览仅保存在内存。")
                    if tmdbAuthorizedByPreference && report == nil && request == nil {
                        Toggle("同时诊断已授权的 TMDB", isOn: $includeTMDB)
                        if includeTMDB {
                            TextField("独立对照编号（可选）", text: $comparison)
                        }
                    }
                    if request != nil {
                        ProgressView("正在读取")
                        Button("停止诊断") { request = nil }
                    } else if report == nil {
                        Button("确认发起只读诊断") { failure = nil; request = UUID() }
                            .accessibilityIdentifier("network.debug.artwork.confirm")
                    }
                    if request == nil {
                        Button("选择其他影片") {
                            self.selected = nil; report = nil; failure = nil; tmdbEvents = []
                            includeTMDB = false; comparison = ""
                        }
                    }
                }
            } else {
                Section("从当前库选择目标 MP4") {
                    TextField("输入文件名或片名", text: $query)
                        .accessibilityIdentifier("network.debug.artwork.query")
                    ForEach(videos) { file in
                        Button { selected = file } label: {
                            Text(file.path.displayPath).lineLimit(2)
                        }.accessibilityIdentifier("network.debug.artwork.target")
                    }
                }
            }
            if let failure { Text(failure) }
            if let report {
                Section("目录清单") {
                    Text("id \(report.directory) · HTTP \(status(report.listStatus)) · \(report.listingOutcome)")
                    Text("视频 \(report.videoCount) · 支持的图片 \(report.supportedImageCount)")
                        .accessibilityIdentifier("network.debug.artwork.listing")
                }
                ForEach(report.results, id: \.role) { result in
                    Section(result.role == .poster ? "海报" : "横幅") {
                        Text(result.outcome + " · HTTP " + status(result.httpStatus))
                        Text("命名候选 \(result.candidateCount)")
                        Text("缓存：绕过生产缓存 · \(result.asset ?? "—")")
                        if let image = result.preview {
                            Image(image, scale: 1, label: Text(result.role == .poster ? "海报预览" : "横幅预览"))
                                .resizable().scaledToFit().frame(maxHeight: 220)
                                .accessibilityIdentifier("network.debug.artwork.preview." + result.role.rawValue)
                        }
                    }
                }
            }
            if !tmdbEvents.isEmpty {
                Section("TMDB 诊断") {
                    ForEach(tmdbEvents.indices, id: \.self) { Text(tmdbEvents[$0]).font(.caption.monospaced()) }
                }
            }
        }
        .navigationTitle("只读图片诊断 · Debug")
        .task(id: request) {
            guard let token = request, let selected else { return }
            do {
                let result = try await WebDAVDirectoryDiagnostic.run(source: makeSource(), library: library, target: selected)
                try Task.checkCancellation()
                guard request == token else { return }
                report = result
                if includeTMDB, tmdbAuthorizedByPreference, result.listingOutcome == "ok" {
                    let events = await inspectTMDB(for: selected)
                    if request == token && !Task.isCancelled { tmdbEvents = events }
                }
            } catch is CancellationError { }
            catch { if request == token { failure = LocalArtworkTrace.outcome(error) } }
            if request == token { request = nil }
        }
    }

    private func status(_ value: Int?) -> String { value.map(String.init) ?? "—" }

    private func inspectTMDB(for file: RemoteMediaEntry) async -> [String] {
        guard let credential = TMDBCredentialVault.load() else { return ["没有已授权的 TMDB 凭据"] }
        let events = OSAllocatedUnfairLock(initialState: [String]())
        let phase = OSAllocatedUnfairLock(initialState: "search")
        let service = TMDBService(directory: FileManager.default.temporaryDirectory, trace: { _, role, stage, result in
            let label = phase.withLock { $0 }
            events.withLock { $0.append("\(label) · \(role) · \(stage) · \(result)") }
        }, credential: { credential })
        let metadata = file.metadata ?? MediaFilenameParser.identify(file.path)
        let lookup = TMDBLookup(kind: .movie, title: metadata.title, year: metadata.year)
        do {
            if let id = try await service.inspectUncachedLookup(lookup) {
                try await service.inspectImageList(for: lookup, providerID: id, includeNeutral: false)
                try await service.inspectImageList(for: lookup, providerID: id, includeNeutral: true)
            }
        } catch { events.withLock { $0.append("search · \(tmdbOutcome(error))") } }
        if !Task.isCancelled, let id = Int(comparison.trimmingCharacters(in: .whitespacesAndNewlines)), id > 0 {
            phase.withLock { $0 = "comparison" }
            do {
                try await service.inspectComparisonDetail(lookup, providerID: id)
                try await service.inspectImageList(for: lookup, providerID: id, includeNeutral: false)
                try await service.inspectImageList(for: lookup, providerID: id, includeNeutral: true)
            } catch { events.withLock { $0.append("comparison · \(tmdbOutcome(error))") } }
        }
        return events.withLock { $0 }
    }

    private nonisolated func tmdbOutcome(_ error: Error) -> String {
        switch error {
        case is CancellationError: "cancelled"
        case TMDBError.invalidCredential: "invalid-credential"
        case TMDBError.rateLimited: "rate-limited"
        default: "unavailable"
        }
    }
}
#endif
