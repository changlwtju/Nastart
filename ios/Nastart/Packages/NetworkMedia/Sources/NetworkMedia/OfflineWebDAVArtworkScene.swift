#if DEBUG && (os(iOS) || os(tvOS))
import SwiftUI
import UIKit

/// Real wall and detail views with only synthetic PROPFIND replies and distinct PNGs.
struct OfflineWebDAVArtworkScene: View {
    @State private var model: NetworkLibrariesModel?
    @State private var fixtureSource: WebDAVClient?
    @State private var failed = false
    #if os(tvOS)
    @FocusState private var focusedLibrary: DAVPath?
    #endif
    private let movieRoot = try! DAVPath("电影 合集")
    private let showRoot = try! DAVPath("剧集 合集")

    var body: some View {
        Group {
            if let model {
                if ProcessInfo.processInfo.arguments.contains("--offline-artwork-diagnostic"), let fixtureSource {
                    WebDAVDebugDiagnosticRoot(libraries: model.libraries, source: fixtureSource)
                } else {
                    VStack(spacing: 20) {
                        ForEach(model.libraries) { library in
                            NavigationLink(library.name) { NetworkLibraryFilesView(id: library.id, model: model) }
                                .accessibilityIdentifier(library.root == movieRoot ? "offline.artwork.movies" : "offline.artwork.series")
                                #if os(tvOS)
                                .buttonStyle(NetworkTVActionStyle())
                                .focused($focusedLibrary, equals: library.root)
                                #endif
                        }
                    }
                    #if os(tvOS)
                    .frame(width: 500)
                    .defaultFocus($focusedLibrary, movieRoot)
                    .task { focusedLibrary = movieRoot }
                    #endif
                }
            } else if failed {
                Text("合成图像夹具无法载入")
            } else {
                ProgressView()
            }
        }.task {
            guard model == nil else { return }
            do {
                let scope = try WebDAVScope(address: "http://127.0.0.1:1/")
                let credential = WebDAVCredential(username: "fixture", password: "preview-only")
                let source = WebDAVClient(scope: scope, credential: credential, transport: try Self.transport())
                var libraries: [NetworkLibrary] = []
                for (name, root) in [("合成电影库", movieRoot), ("合成剧集库", showRoot)] {
                    var library = NetworkLibrary(name: name, scope: scope, root: root)
                    library.files = try await ReadOnlyLibraryScanner.scan(source: source, root: root, artworkLibraryID: library.id)
                    library.artworkScanVersion = NetworkLibrary.indexedBackdropVersion
                    library.lastCompletedScan = Date(timeIntervalSince1970: 1)
                    libraries.append(library)
                }
                let fixture = NetworkLibrariesModel(offlineLibraries: libraries)
                for library in libraries { fixture.seedOfflineSource(source, for: library.id) }
                fixtureSource = source
                model = fixture
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    private static func transport() throws -> FixtureTransport {
        func png(_ width: Int, _ height: Int, color: UIColor, mark: UIColor) -> Data {
            let size = CGSize(width: width, height: height)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
                color.setFill()
                context.fill(CGRect(origin: .zero, size: size))
                mark.setFill()
                context.cgContext.fillEllipse(in: CGRect(x: width / 4, y: height / 5, width: width / 2, height: height / 2))
            }
        }
        let movie = "电影 合集/新片 双城"
        let show = "剧集 合集/新剧 旅程"
        let files = try Dictionary(uniqueKeysWithValues: [
            (movie + "/新片.双城.mp4", Data()),
            (movie + "/新片 双城-poster.png", png(140, 210, color: .systemRed, mark: .yellow)),
            (movie + "/新片 双城-fanart.png", png(320, 180, color: .systemBlue, mark: .white)),
            (show + "/poster.png", png(140, 210, color: .systemPurple, mark: .cyan)),
            (show + "/banner.png", png(320, 180, color: .systemGreen, mark: .yellow)),
            (show + "/第1季/新剧 旅程 S01E01.mkv", Data()),
        ].map { (try DAVPath($0.0), $0.1) })
        return FixtureTransport(files: files)
    }

    private struct FixtureTransport: WebDAVArtworkTransport {
        let files: [DAVPath: Data]
        private func check(_ request: URLRequest, credential: WebDAVCredential?) throws -> DAVPath {
            guard credential?.username == "fixture", credential?.password == "preview-only" else { throw NetworkMediaError.http(401) }
            guard let url = request.url, url.host == "127.0.0.1",
                  let path = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath
            else { throw NetworkMediaError.invalidAddress }
            return try DAVPath(encodedPath: path)
        }
        func propfind(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data {
            let directory = try check(request, credential: credential)
            guard request.httpMethod == "PROPFIND", request.value(forHTTPHeaderField: "Depth") == "1" else {
                throw NetworkMediaError.invalidResponse
            }
            var folders: Set<DAVPath> = [directory]
            for path in files.keys where path.isWithin(directory) {
                var parent = path.parent
                while let item = parent, item != directory {
                    if item.parent == directory { folders.insert(item) }
                    parent = item.parent
                }
            }
            func response(_ path: DAVPath, suffix: String = "", props: String) -> String {
                "<d:response><d:href>/\(path.key)\(suffix)</d:href><d:propstat><d:prop>\(props)</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
            }
            let directories = folders.map { response($0, suffix: "/", props: "<d:resourcetype><d:collection/></d:resourcetype>") }
            let items = files.filter { $0.key.parent == directory }.map {
                response($0.key, props: "<d:resourcetype/><d:getcontentlength>\($0.value.count)</d:getcontentlength><d:getetag>&quot;fixture-v1&quot;</d:getetag>")
            }
            return Data(("<d:multistatus xmlns:d=\"DAV:\">" + (directories + items).joined() + "</d:multistatus>").utf8)
        }
        func readArtwork(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data {
            let path = try check(request, credential: credential)
            guard request.httpMethod == "GET", request.value(forHTTPHeaderField: "If-Match") == "\"fixture-v1\"" else {
                throw NetworkMediaError.invalidResponse
            }
            guard let data = files[path], !data.isEmpty else { throw NetworkMediaError.http(404) }
            return data
        }
    }
}
#endif
