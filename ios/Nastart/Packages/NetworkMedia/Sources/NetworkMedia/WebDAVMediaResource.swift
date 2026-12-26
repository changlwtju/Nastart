import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum NetworkMediaPlaybackError: Error, LocalizedError, Equatable {
    case staleFile, versionUnavailable, invalidRange, invalidRangeResponse, unsupportedSource
    public var errorDescription: String? {
        switch self {
        case .staleFile: return networkL("文件已变更或索引已过期。请返回媒体库，选择「更多」→「刷新」后再播放。")
        case .versionUnavailable: return networkL("服务器未提供可核对的文件版本，请重新整理或使用设备文件入口播放。")
        case .invalidRange: return networkL("播放读取范围无效，请返回后重新播放。")
        case .invalidRangeResponse: return networkL("服务器未返回有效的分段视频，已停止本次读取。")
        case .unsupportedSource: return networkL("此来源暂未接入直接播放。")
        }
    }
}

/// What the local playback bridge needs from any protocol. `deliver` runs in
/// order and only with bytes of the requested range; returning normally means all
/// `count` bytes were delivered.
public protocol NetworkMediaByteReader: Sendable {
    var byteCount: Int64 { get }
    var fileName: String { get }
    func stream(offset: Int64, count: Int64, deliver: (Data) async throws -> Void) async throws
    /// As above. A reader that can tell its own queueing from its time on the
    /// connection reports each read to `timing` before delivering that read's
    /// bytes. The default reports nothing.
    func stream(offset: Int64, count: Int64, timing: NetworkMediaReadTimingRecorder?,
                deliver: (Data) async throws -> Void) async throws
}

public extension NetworkMediaByteReader {
    func stream(offset: Int64, count: Int64, timing: NetworkMediaReadTimingRecorder?,
                deliver: (Data) async throws -> Void) async throws {
        try await stream(offset: offset, count: count, deliver: deliver)
    }
}

/// Where a reader's own time went, read by read. The local playback bridge
/// passes one per transfer and takes the totals as each chunk arrives, so a
/// chunk carries the timing of the read that produced it. Seconds on a
/// monotonic clock; nothing here names a server, path or account.
public final class NetworkMediaReadTimingRecorder: @unchecked Sendable {
    public struct Summary: Equatable, Sendable {
        public var reads = 0
        /// Waiting for the protocol's worker to be free: an earlier read of
        /// this or another request still held its connection.
        public var queueWait: TimeInterval = 0
        /// On the connection: request sent to reply complete, including the
        /// open or reconnect that a read had to do first.
        public var readTime: TimeInterval = 0
        public var maxQueueWait: TimeInterval = 0
        public var maxReadTime: TimeInterval = 0
        public init() {}
    }

    private let lock = NSLock()
    private var summary = Summary()

    public init() {}

    public func record(queueWait: TimeInterval, readTime: TimeInterval) {
        guard queueWait.isFinite, readTime.isFinite, queueWait >= 0, readTime >= 0 else { return }
        lock.lock(); defer { lock.unlock() }
        summary.reads += 1
        summary.queueWait += queueWait
        summary.readTime += readTime
        summary.maxQueueWait = max(summary.maxQueueWait, queueWait)
        summary.maxReadTime = max(summary.maxReadTime, readTime)
    }

    /// The reads recorded since the last call.
    public func take() -> Summary {
        lock.lock(); defer { lock.unlock() }
        let taken = summary
        summary = Summary()
        return taken
    }
}

public enum WebDAVPlaybackFailure: LocalizedError, Equatable, Sendable {
    case coolingDown(seconds: Int)
    case unauthorized
    case unreachable

    public var errorDescription: String? {
        switch self {
        case .coolingDown(let seconds):
            return networkL("本机鉴权请求已暂停，约 \(seconds) 秒后可重试。")
        case .unauthorized:
            return networkL("WebDAV 服务器返回 HTTP 401。请在连接管理核对账号和密码。若同一账号在其他网络可用，请管理员检查当前网络来源是否被封锁。")
        case .unreachable:
            return networkL("当前网络无法连接 WebDAV 服务器。请检查网络与已保存的服务器地址后重试。")
        }
    }
}

/// WebDAV reads stay in bounded windows, each checked against the indexed version.
struct WebDAVMediaByteReader: NetworkMediaByteReader {
    private final class TransportBox: @unchecked Sendable {
        private let lock = NSLock()
        private let originURL: URL
        private var currentTransport: DAVPlaybackTransport
        private var playbackFailure: WebDAVPlaybackFailure?

        init(originURL: URL) {
            self.originURL = originURL
            self.currentTransport = DAVPlaybackTransport(certificateAnchor: DAVCertificateAnchor(originURL))
        }

        func transport() -> DAVPlaybackTransport {
            lock.lock()
            defer { lock.unlock() }
            return currentTransport
        }

        func failure() -> WebDAVPlaybackFailure? {
            lock.lock()
            defer { lock.unlock() }
            return playbackFailure
        }

        func recordFailure(_ failure: WebDAVPlaybackFailure?) {
            lock.lock()
            defer { lock.unlock() }
            playbackFailure = failure
        }

        func reset(replacing failed: DAVPlaybackTransport) {
            lock.lock()
            defer { lock.unlock() }
            if currentTransport === failed {
                currentTransport = DAVPlaybackTransport(certificateAnchor: DAVCertificateAnchor(originURL))
            }
        }
    }

    let resource: WebDAVMediaResource
    let credential: WebDAVCredential?
    private let transportBox: TransportBox
    private let retryDelaysNanoseconds: [UInt64]

    init(resource: WebDAVMediaResource, credential: WebDAVCredential?,
         retryDelaysNanoseconds: [UInt64] = [100_000_000, 250_000_000]) {
        self.resource = resource; self.credential = credential
        self.transportBox = TransportBox(originURL: resource.originURL)
        self.retryDelaysNanoseconds = retryDelaysNanoseconds
    }

    var byteCount: Int64 { resource.byteCount }
    var fileName: String { resource.path.name }
    var playbackFailure: WebDAVPlaybackFailure? { transportBox.failure() }

    func stream(offset: Int64, count: Int64, deliver: (Data) async throws -> Void) async throws {
        var position = offset
        let end = offset + count
        var next = WebDAVMediaResource.firstReadBytes
        while position < end {
            try Task.checkCancellation()
            let window = Int(min(Int64(next), end - position))
            try await streamWindowWithTransientRetry(offset: position, count: window, deliver: deliver)
            position += Int64(window)
            next = WebDAVMediaResource.nextReadBytes(after: next)
        }
    }

    /// Verify the same versioned range used by playback, with the same
    /// connection pool. Only one byte is requested before presenting the player.
    func prepareForPlayback() async throws {
        do {
            try await streamWindowWithTransientRetry(offset: 0, count: 1, preparing: true) { _ in }
        } catch let error as URLError where Self.isTransientReadError(error) {
            throw WebDAVPlaybackFailure.unreachable
        }
    }

    /// Streams one window chunk by chunk so the first network bytes reach
    /// `deliver` (and the proxy's 206 head) without waiting for the whole
    /// window. A transient failure is retried only while nothing of this
    /// window was delivered yet; bytes already handed downstream cannot be
    /// replayed, so a later failure ends the stream instead.
    private func streamWindowWithTransientRetry(offset: Int64, count: Int, preparing: Bool = false, deliver: (Data) async throws -> Void) async throws {
        final class DeliveredCounter: @unchecked Sendable { var value = 0 }
        var attempt = 0
        while true {
            try Task.checkCancellation()
            let activeTransport = transportBox.transport()
            let delivered = DeliveredCounter()
            do {
                _ = try await resource.streamRange(offset: offset, count: count, credential: credential,
                    transport: activeTransport, timeout: preparing ? 8 : 20,
                    authenticationPath: preparing ? .preload : .playback) { chunk in
                    delivered.value += chunk.count
                    try await deliver(chunk)
                }
                if preparing { transportBox.recordFailure(nil) }
                return
            } catch {
                if error is CancellationError || Task.isCancelled { throw CancellationError() }
                if case NetworkMediaError.http(401) = error {
                    transportBox.recordFailure(.unauthorized)
                    throw WebDAVPlaybackFailure.unauthorized
                }
                if let cooldown = error as? AuthenticationRequestBudget.Cooldown {
                    let failure = WebDAVPlaybackFailure.coolingDown(
                        seconds: max(1, Int(ceil(cooldown.until.timeIntervalSinceNow))))
                    transportBox.recordFailure(failure)
                    throw failure
                }
                guard !preparing, delivered.value == 0, attempt < retryDelaysNanoseconds.count,
                      Self.isTransientReadError(error) else {
                    throw error
                }
                transportBox.reset(replacing: activeTransport)
                let delay = retryDelaysNanoseconds[attempt]
                attempt += 1
                if delay > 0 {
                    try await Task.sleep(nanoseconds: delay)
                }
            }
        }
    }

    static func isTransientReadError(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .networkConnectionLost, .timedOut, .cannotConnectToHost,
                 .cannotFindHost, .dnsLookupFailed, .notConnectedToInternet, .badServerResponse:
                return true
            default:
                return false
            }
        }
        if case let NetworkMediaError.http(code) = error {
            return code == 429 || code == 502 || code == 503 || code == 504
        }
        if case NetworkMediaPlaybackError.invalidRangeResponse = error {
            return true
        }
        return false
    }
}

/// An in-memory capability for one indexed WebDAV video, never a persisted URL
/// or a way to borrow credentials from another NAS/protocol/account.
public struct WebDAVMediaResource: Sendable {
    public static let maximumReadBytes = 4 * 1024 * 1024
    /// Windows stream chunk by chunk, and a small first window keeps seeks
    /// and probing quick (a cancelled probe wastes little). A range that
    /// keeps reading is sequential playback, where larger windows cost
    /// fewer round trips: 256 KiB -> 1 MiB -> 2 MiB -> 4 MiB.
    static let firstReadBytes = 256 * 1024
    static func nextReadBytes(after current: Int) -> Int {
        current < 1024 * 1024 ? 1024 * 1024 : min(current * 2, maximumReadBytes)
    }
    public let libraryID: UUID
    public let path: DAVPath
    public let byteCount: Int64
    private let scope: WebDAVScope
    fileprivate var originURL: URL { scope.baseURL }
    private let version: Version

    enum Version: Sendable {
        case etag(String), modified(String)
        var header: (String, String) {
            switch self {
            case .etag(let value): return ("If-Match", value)
            case .modified(let value): return ("If-Unmodified-Since", value)
            }
        }
        func accepts(_ response: HTTPURLResponse) -> Bool {
            switch self {
            case .etag(let value): return response.value(forHTTPHeaderField: "ETag") == value
            case .modified(let value): return response.value(forHTTPHeaderField: "Last-Modified") == value
            }
        }
    }

    public init(library: NetworkLibrary, file: RemoteMediaEntry) throws {
        guard library.fileStationAccount == nil else { throw NetworkMediaPlaybackError.unsupportedSource }
        guard file.isVideo, file.path != library.root, file.path.isWithin(library.root),
              library.files.contains(file), let bytes = file.size, bytes > 0 else { throw NetworkMediaPlaybackError.staleFile }
        scope = try WebDAVScope(address: library.address)
        libraryID = library.id; path = file.path; byteCount = bytes
        if let etag = file.etag, Self.isStrongETag(etag) { version = .etag(etag) }
        else if let modified = file.modified, Self.isHTTPDate(modified) { version = .modified(modified) }
        else { throw NetworkMediaPlaybackError.versionUnavailable }
    }

    /// Every upstream GET is finite. A zero-length or out-of-file read is an
    /// error, and callers must explicitly advance to the next bounded window.
    public func read(offset: Int64, count: Int, credential: WebDAVCredential? = nil) async throws -> Data {
        try await read(offset: offset, count: count, credential: credential, transport: nil)
    }
    func read(offset: Int64, count: Int, credential: WebDAVCredential?, transport: DAVPlaybackTransport?) async throws -> Data {
        try Task.checkCancellation()
        let request = try request(offset: offset, count: count)
        let anchor = transport == nil ? DAVCertificateAnchor(originURL) : transport?.certificateAnchor
        let operation = DAVRequestOperation(request: request, credential: credential,
            limit: count, status: 206, certificateAnchor: anchor,
            exactBodyLength: count, transport: transport, authenticationPath: .playback, validateResponse: { response in
                try validate(response, offset: offset, count: count)
            })
        do {
            let data = try await withTaskCancellationHandler(operation: { try await operation.run() }, onCancel: { operation.cancel() })
            try Task.checkCancellation()
            return data
        } catch NetworkMediaError.http(412) { throw NetworkMediaPlaybackError.staleFile }
    }

    /// Streaming twin of `read`: each network chunk is handed to `onChunk`
    /// as it arrives. The response is validated exactly as in `read`
    /// (206, exact Content-Range, version, exact total length) before
    /// success is reported. Returns the delivered byte count.
    func streamRange(offset: Int64, count: Int, credential: WebDAVCredential?, transport: DAVPlaybackTransport?,
                     timeout: TimeInterval = 20, authenticationPath: AuthenticationRequestBudget.Path = .playback,
                     onChunk: (Data) async throws -> Void) async throws -> Int {
        try Task.checkCancellation()
        var request = try request(offset: offset, count: count)
        request.timeoutInterval = timeout
        let anchor = transport == nil ? DAVCertificateAnchor(originURL) : transport?.certificateAnchor
        let operation = DAVRequestOperation(request: request, credential: credential,
            limit: count, status: 206, certificateAnchor: anchor,
            exactBodyLength: count, transport: transport, authenticationPath: authenticationPath, validateResponse: { response in
                try validate(response, offset: offset, count: count)
            })
        do {
            let delivered = try await withTaskCancellationHandler(
                operation: { try await operation.runStreaming(onChunk: onChunk) },
                onCancel: { operation.cancel() })
            try Task.checkCancellation()
            return delivered
        } catch NetworkMediaError.http(412) { throw NetworkMediaPlaybackError.staleFile }
    }

    func request(offset: Int64, count: Int) throws -> URLRequest {
        guard offset >= 0, count > 0, count <= Self.maximumReadBytes, offset < byteCount,
              Int64(count) <= byteCount - offset else { throw NetworkMediaPlaybackError.invalidRange }
        var request = URLRequest(url: scope.fileURL(path), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("bytes=\(offset)-\(offset + Int64(count) - 1)", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        let (key, value) = version.header
        request.setValue(value, forHTTPHeaderField: key)
        return request
    }

    func validate(_ response: HTTPURLResponse, offset: Int64, count: Int) throws {
        try Self.validateByteRange(response, url: scope.fileURL(path), offset: offset, count: count, total: byteCount)
        guard version.accepts(response) else { throw NetworkMediaPlaybackError.staleFile }
    }

    static func validateByteRange(_ response: HTTPURLResponse, url: URL, offset: Int64, count: Int, total: Int64) throws {
        guard response.url == url, response.statusCode == 206,
              let range = response.value(forHTTPHeaderField: "Content-Range"),
              range == "bytes \(offset)-\(offset + Int64(count) - 1)/\(total)",
              response.value(forHTTPHeaderField: "Content-Encoding").map({ $0.lowercased() == "identity" }) ?? true,
              response.value(forHTTPHeaderField: "Content-Type").map({ value in
                  let type = value.lowercased().split(separator: ";", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces) ?? ""
                  return !type.hasPrefix("multipart/") && !["text/html", "application/json", "application/xml", "text/xml"].contains(type)
              }) ?? true
        else { throw NetworkMediaPlaybackError.invalidRangeResponse }
        // A missing Content-Length is legal for a chunked 206; the completed
        // body must still match exactly. Never accept a conflicting length.
        if let value = response.value(forHTTPHeaderField: "Content-Length") {
            guard !value.isEmpty, value.utf8.allSatisfy({ (48...57).contains($0) }), Int(value) == count else {
                throw NetworkMediaPlaybackError.invalidRangeResponse
            }
        }
    }

    private static func isStrongETag(_ value: String) -> Bool {
        let bytes = Array(value.utf8)
        guard (2...1024).contains(bytes.count), bytes.first == 34, bytes.last == 34 else { return false }
        return bytes.dropFirst().dropLast().allSatisfy { $0 == 33 || (35...126).contains($0) || $0 >= 128 }
    }
    private static func isHTTPDate(_ value: String) -> Bool {
        guard value.utf8.count == 29 else { return false }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"; formatter.isLenient = false
        guard let date = formatter.date(from: value) else { return false }
        return formatter.string(from: date) == value
    }
}
