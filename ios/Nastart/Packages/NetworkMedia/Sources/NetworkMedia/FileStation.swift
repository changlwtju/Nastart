import Foundation
#if canImport(Security)
import Security
#endif

/// An existing DSM session, used only for read operations. No password or SID is persisted here.
public struct FileStationSource: ReadOnlyMetadataSource, ReadOnlyArtworkSource {
    private let scope: WebDAVScope
    private let sid: String
    private let validate: @Sendable () async throws -> Void
    private let transport: @Sendable (URLRequest, Int) async throws -> Data
    private let allowsSelfSignedCertificates: Bool
    public init(address: String, sid: String, allowsSelfSignedCertificates: Bool = false,
                validate: @escaping @Sendable () async throws -> Void) throws {
        self.scope = try WebDAVScope(address: address); self.sid = sid
        self.validate = validate
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.transport = { request, limit in
            let operation = DAVRequestOperation(request: request, credential: nil, limit: limit, status: 200,
                                                allowsSelfSignedCertificates: allowsSelfSignedCertificates)
            return try await withTaskCancellationHandler(operation: { try await operation.run() }, onCancel: { operation.cancel() })
        }
    }
    init(address: String, sid: String, validate: @escaping @Sendable () async throws -> Void = {},
         transport: @escaping @Sendable (URLRequest, Int) async throws -> Data) throws {
        scope = try WebDAVScope(address: address); self.sid = sid
        self.validate = validate; self.transport = transport
        allowsSelfSignedCertificates = false
    }
    private struct API: Decodable { let path: String; let minVersion: Int; let maxVersion: Int }
    private struct Reply<T: Decodable>: Decodable { let success: Bool; let data: T? }
    private struct Page: Decodable {
        let files: [Entry]?
        let shares: [Entry]?
        let total: Int?
        let offset: Int?
    }
    private struct Entry: Decodable {
        let path: String; let isdir: Bool; let additional: Additional?
        struct Additional: Decodable {
            let size: Int64?; let is_symlink: Bool?; let real_path: String?; let time: Times?
            struct Times: Decodable { let mtime: Double? }
        }
    }
    private func apiURL(path: String) throws -> URL {
        guard !path.isEmpty, !path.contains("%"), !path.contains(":"), !path.contains("?"), !path.contains("#"), !path.contains("\\"),
              path.split(separator: "/", omittingEmptySubsequences: false).allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else { throw NetworkMediaError.outsideRoot }
        return scope.baseURL.appendingPathComponent("webapi").appendingPathComponent(path)
    }
    private func form(_ values: [URLQueryItem]) -> String? {
        var components = URLComponents()
        components.queryItems = values
        return components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    }
    private func request(path: String, values: [URLQueryItem]) throws -> URLRequest {
        var request = URLRequest(url: try apiURL(path: path), cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpMethod = "POST"; request.timeoutInterval = 20
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = form(values)?.data(using: .utf8)
        return request
    }
    private func send(_ request: URLRequest, limit: Int) async throws -> Data {
        try Task.checkCancellation(); try await validate()
        let data = try await transport(request, limit)
        try Task.checkCancellation(); try await validate()
        guard data.count <= limit else { throw NetworkMediaError.responseTooLarge }
        return data
    }
    private func api(_ name: String) async throws -> API {
        let data = try await send(request(path: "query.cgi", values: [.init(name: "api", value: "SYNO.API.Info"), .init(name: "version", value: "1"), .init(name: "method", value: "query"), .init(name: "query", value: name)]), limit: 128 * 1024)
        let reply = try JSONDecoder().decode(Reply<[String: API]>.self, from: data)
        guard reply.success, let api = reply.data?[name], api.minVersion <= 2, api.maxVersion >= 2 else { throw NetworkMediaError.fileStationUnavailable }
        return api
    }
    private func realPath(_ entry: Entry) throws -> DAVPath {
        guard let raw = entry.additional?.real_path, raw.hasPrefix("/") else { throw NetworkMediaError.incompleteListing }
        return try DAVPath(raw)
    }
    private func info(_ path: DAVPath, api: API) async throws -> Entry {
        let encoded = String(data: try JSONEncoder().encode(["/" + path.displayPath]), encoding: .utf8)!
        let data = try await send(request(path: api.path, values: values("SYNO.FileStation.List", method: "getinfo") + [
            .init(name: "path", value: encoded), .init(name: "additional", value: "[\"real_path\"]")]), limit: 128 * 1024)
        let reply = try JSONDecoder().decode(Reply<Page>.self, from: data)
        guard reply.success, let files = reply.data?.files, files.count == 1, try DAVPath(files[0].path) == path else { throw NetworkMediaError.incompleteListing }
        return files[0]
    }
    private func values(_ name: String, method: String) -> [URLQueryItem] {
        [.init(name: "api", value: name), .init(name: "version", value: "2"), .init(name: "method", value: method), .init(name: "_sid", value: sid)]
    }
    private func pathParameter(_ paths: [DAVPath]) throws -> String {
        String(decoding: try JSONEncoder().encode(paths.map { "/" + $0.displayPath }), as: UTF8.self)
    }

    static func supportsPlayback(_ file: RemoteMediaEntry) -> Bool {
        file.isVideo && (file.path.name as NSString).pathExtension.lowercased() != "iso"
    }

    // Called only after NetworkNASContext has matched the indexed library to
    // the live host account and endpoint. This reader stays inside the proxy.
    func playbackReader(library: NetworkLibrary, file: RemoteMediaEntry) async throws -> any NetworkMediaByteReader {
        guard library.fileStationAccount != nil, scope.baseURL.absoluteString == library.address,
              Self.supportsPlayback(file) else { throw NetworkMediaPlaybackError.unsupportedSource }
        let root = library.root
        guard !root.encodedSegments.isEmpty, file.path != root, file.path.isWithin(root),
              library.files.contains(file) else { throw NetworkMediaPlaybackError.staleFile }
        guard let bytes = file.size, bytes > 0, let modified = file.modified.flatMap(Double.init),
              modified.isFinite, modified >= 0 else { throw NetworkMediaPlaybackError.versionUnavailable }

        let listName = "SYNO.FileStation.List", downloadName = "SYNO.FileStation.Download"
        async let listAPI = api(listName)
        async let downloadAPI = api(downloadName)
        let infoRequest = try await request(path: listAPI.path, values: values(listName, method: "getinfo") + [
            .init(name: "path", value: try pathParameter([root, file.path])),
            .init(name: "additional", value: "[\"real_path\",\"size\",\"time\"]")
        ])
        var download = try await URLComponents(url: apiURL(path: downloadAPI.path), resolvingAgainstBaseURL: false)
        download?.percentEncodedQuery = form(values(downloadName, method: "download") + [
            .init(name: "path", value: try pathParameter([file.path])),
            .init(name: "mode", value: "\"open\"")
        ])
        guard let url = download?.url, download?.percentEncodedQuery != nil else { throw NetworkMediaError.fileStationUnavailable }
        let pool = allowsSelfSignedCertificates ? nil : DAVPlaybackTransport()
        let version = PlaybackVersion(root: root, path: file.path, bytes: bytes, modified: modified)
        let physicalRoot = try await check(version, request: infoRequest, pool: pool)
        let reader = PlaybackReader(source: self, version: version, physicalRoot: physicalRoot,
                                    infoRequest: infoRequest, downloadURL: url, pool: pool)
        // Verify actual Range support before presenting the decoder.
        _ = try await reader.read(offset: 0, count: Int(min(2, bytes)), checkBefore: false)
        return reader
    }

    private struct PlaybackVersion: Sendable {
        let root: DAVPath
        let path: DAVPath
        let bytes: Int64
        let modified: Double
    }

    private func check(_ version: PlaybackVersion, request: URLRequest, pool: DAVPlaybackTransport?) async throws -> DAVPath {
        let operation = DAVRequestOperation(request: request, credential: nil, limit: 128 * 1024,
            status: 200, allowsSelfSignedCertificates: allowsSelfSignedCertificates, transport: pool)
        let data = try await playbackData(operation)
        let reply = try JSONDecoder().decode(Reply<Page>.self, from: data)
        guard reply.success, let files = reply.data?.files, files.count == 2 else { throw NetworkMediaError.fileStationUnavailable }
        let paths = try files.map { try DAVPath($0.path) }
        guard let root = paths.firstIndex(of: version.root), let file = paths.firstIndex(of: version.path) else {
            throw NetworkMediaPlaybackError.staleFile
        }
        let rootInfo = files[root], fileInfo = files[file]
        let physicalRoot = try realPath(rootInfo), physicalFile = try realPath(fileInfo)
        let suffix = version.path.encodedSegments.dropFirst(version.root.encodedSegments.count)
        guard rootInfo.isdir, !fileInfo.isdir, rootInfo.additional?.is_symlink != true, fileInfo.additional?.is_symlink != true,
              !physicalRoot.encodedSegments.isEmpty, physicalFile.encodedSegments == physicalRoot.encodedSegments + suffix else {
            throw NetworkMediaError.outsideRoot
        }
        guard fileInfo.additional?.size == version.bytes, fileInfo.additional?.time?.mtime == version.modified else {
            throw NetworkMediaPlaybackError.staleFile
        }
        return physicalRoot
    }

    private func playbackData(_ operation: DAVRequestOperation) async throws -> Data {
        try Task.checkCancellation()
        try await validate()
        let data: Data
        do {
            data = try await withTaskCancellationHandler(operation: { try await operation.run() }, onCancel: { operation.cancel() })
        } catch let error as URLError {
            // A Foundation error can carry the upstream URL, which contains a session credential.
            throw URLError(error.code)
        }
        try Task.checkCancellation()
        try await validate()
        return data
    }

    private struct PlaybackReader: NetworkMediaByteReader {
        let source: FileStationSource
        let version: PlaybackVersion
        let physicalRoot: DAVPath
        let infoRequest: URLRequest
        let downloadURL: URL
        let pool: DAVPlaybackTransport?
        var byteCount: Int64 { version.bytes }
        var fileName: String { version.path.name }

        private func checkVersion() async throws {
            guard try await source.check(version, request: infoRequest, pool: pool) == physicalRoot else {
                throw NetworkMediaPlaybackError.staleFile
            }
        }

        func read(offset: Int64, count: Int, checkBefore: Bool = true) async throws -> Data {
            if checkBefore { try await checkVersion() }
            var request = URLRequest(url: downloadURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("bytes=\(offset)-\(offset + Int64(count) - 1)", forHTTPHeaderField: "Range")
            request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
            let operation = DAVRequestOperation(request: request, credential: nil, limit: count,
                status: 206, allowsSelfSignedCertificates: source.allowsSelfSignedCertificates,
                exactBodyLength: count, transport: pool, validateResponse: { response in
                    try WebDAVMediaResource.validateByteRange(response, url: downloadURL, offset: offset, count: count, total: byteCount)
                })
            let data: Data
            do {
                data = try await source.playbackData(operation)
            } catch NetworkMediaError.http(401) {
                throw NetworkMediaError.fileStationUnavailable
            } catch NetworkMediaError.http(403) {
                throw NetworkMediaError.fileStationUnavailable
            } catch NetworkMediaError.http(200) {
                throw NetworkMediaPlaybackError.invalidRangeResponse
            }
            // DSM need not send an HTTP version validator on Download. Recheck
            // the indexed path and version before publishing any of this window.
            try await checkVersion()
            try Task.checkCancellation()
            return data
        }

        func stream(offset: Int64, count: Int64, deliver: (Data) async throws -> Void) async throws {
            guard offset >= 0, count > 0, offset < byteCount, count <= byteCount - offset else {
                throw NetworkMediaPlaybackError.invalidRange
            }
            var position = offset
            let end = offset + count
            var window = WebDAVMediaResource.firstReadBytes
            while position < end {
                let length = Int(min(Int64(window), end - position))
                try await deliver(try await read(offset: position, count: length))
                position += Int64(length)
                window = WebDAVMediaResource.nextReadBytes(after: window)
            }
        }
    }

    public func list(_ directory: DAVPath) async throws -> [RemoteMediaEntry] {
        let name = "SYNO.FileStation.List", api = try await api(name)
        let root = directory.encodedSegments.isEmpty
        let physicalParent: DAVPath?
        if root { physicalParent = nil }
        else {
            let parent = try await info(directory, api: api)
            guard parent.isdir else { throw NetworkMediaError.incompleteListing }
            physicalParent = try realPath(parent)
        }
        var result: [RemoteMediaEntry] = [], seen = Set<DAVPath>(), expected: Int?
        let pageSize = 500
        while true {
            var items = values(name, method: root ? "list_share" : "list")
            items += [.init(name: "offset", value: String(result.count)), .init(name: "limit", value: String(pageSize)),
                      .init(name: "sort_by", value: "name"), .init(name: "sort_direction", value: "asc"),
                      .init(name: "additional", value: "[\"size\",\"time\",\"real_path\"]")]
            if !root { items.append(.init(name: "folder_path", value: "/" + directory.displayPath)) }
            let data = try await send(request(path: api.path, values: items), limit: 4 * 1024 * 1024)
            let reply = try JSONDecoder().decode(Reply<Page>.self, from: data)
            guard reply.success, let page = reply.data, let entries = root ? page.shares : page.files else { throw NetworkMediaError.fileStationUnavailable }
            guard entries.count <= pageSize, page.offset.map({ $0 == result.count }) ?? true else { throw NetworkMediaError.incompleteListing }
            if let total = page.total {
                guard total >= 0, total <= 100_000, expected.map({ $0 == total }) ?? true else { throw NetworkMediaError.incompleteListing }
                expected = total
            } else if !root { throw NetworkMediaError.incompleteListing }
            for entry in entries {
                guard entry.path.hasPrefix("/"), entry.additional?.is_symlink != true else { throw NetworkMediaError.outsideRoot }
                let path = try DAVPath(entry.path)
                guard path.parent == directory, seen.insert(path).inserted,
                      entry.additional?.size.map({ $0 >= 0 }) ?? true else { throw NetworkMediaError.incompleteListing }
                if let physicalParent {
                    let physical = try realPath(entry)
                    guard physical.parent == physicalParent, physical.name == path.name else { throw NetworkMediaError.outsideRoot }
                }
                let modified = entry.additional?.time?.mtime.flatMap { $0.isFinite && $0 >= 0 ? String($0) : nil }
                result.append(RemoteMediaEntry(path: path, isDirectory: entry.isdir, size: entry.additional?.size, modified: modified))
            }
            guard result.count <= 100_000 else { throw NetworkMediaError.limitExceeded }
            if let expected {
                guard result.count <= expected else { throw NetworkMediaError.incompleteListing }
                if result.count == expected { return result }
                guard !entries.isEmpty else { throw NetworkMediaError.incompleteListing }
            } else {
                // Older share enumeration has no total. A full page is ambiguous, never publish it.
                guard entries.count < pageSize else { throw NetworkMediaError.incompleteListing }
                return result
            }
        }
    }
    public func readNFO(_ path: DAVPath, root: DAVPath) async throws -> Data {
        guard path.isWithin(root), path != root, (path.name as NSString).pathExtension.lowercased() == "nfo" else { throw NetworkMediaError.outsideRoot }
        return try await readSidecar(path, root: root, limit: NFOReader.maxBytes)
    }
    public func readArtwork(_ reference: LocalArtworkReference, root: DAVPath) async throws -> Data {
        guard reference.isValid(root: root) else { throw NetworkMediaError.outsideRoot }
        let data = try await readSidecar(reference.path, root: root, limit: LocalArtworkReference.maximumBytes)
        guard reference.size.map({ $0 == Int64(data.count) }) ?? true else { throw NetworkMediaError.invalidArtwork }
        return data
    }
    private func readSidecar(_ path: DAVPath, root: DAVPath, limit: Int) async throws -> Data {
        let listAPI = try await api("SYNO.FileStation.List")
        let rootInfo = try await info(root, api: listAPI), fileInfo = try await info(path, api: listAPI)
        let physicalRoot = try realPath(rootInfo), physicalFile = try realPath(fileInfo)
        let suffix = path.encodedSegments.dropFirst(root.encodedSegments.count)
        guard rootInfo.isdir, !fileInfo.isdir, fileInfo.additional?.is_symlink != true,
              physicalFile.encodedSegments == physicalRoot.encodedSegments + suffix else { throw NetworkMediaError.outsideRoot }
        let name = "SYNO.FileStation.Download", api = try await api(name)
        let encoded = String(data: try JSONEncoder().encode(["/" + path.displayPath]), encoding: .utf8)!
        let data = try await send(request(path: api.path, values: values(name, method: "download") + [.init(name: "mode", value: "\"open\""), .init(name: "path", value: encoded)]), limit: limit)
        // DSM API errors often use HTTP 200. Do not silently replace good NFO metadata with a filename.
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any], object["success"] != nil { throw NetworkMediaError.fileStationUnavailable }
        return data
    }
}
