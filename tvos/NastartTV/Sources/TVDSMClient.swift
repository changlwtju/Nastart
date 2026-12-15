import Combine
import CoreFoundation
import Foundation
import NetworkMedia
import OSLog

enum TVDSMBatchKind: String, Codable, Sendable {
    case fullRefresh = "全刷"
    case optionalRetry = "可选项重试"
    case discoveryRetry = "服务发现重试"
}

struct TVDSMRequestTimings: Equatable, Sendable {
    let connectMs: Int?
    let ttfbMs: Int?
    let totalMs: Int

    static func empty(totalMs: Int) -> Self {
        TVDSMRequestTimings(connectMs: nil, ttfbMs: nil, totalMs: max(0, totalMs))
    }
}

enum TVDSMDiagnosticStage: String, CaseIterable, Codable, Sendable {
    case sessionRestore = "session_restore"
    case systemInfo = "system_info"
    case utilization = "utilization"
    case storageCatalog = "storage_catalog"
    case storageInfo = "storage_info"
    case directoryShares = "directory_shares"
    case serviceDiscovery = "service_discovery"

    var title: String {
        switch self {
        case .sessionRestore: return "本地会话"
        case .systemInfo: return "系统信息"
        case .utilization: return "资源利用率"
        case .storageCatalog: return "存储接口查找"
        case .storageInfo: return "存储容量"
        case .directoryShares: return "共享目录"
        case .serviceDiscovery: return "服务发现"
        }
    }
}

enum TVDSMPhaseOutcome: String, Codable, Sendable {
    case ok
    case localOnly = "local"
    case timeout
    case failed
    case skipped
    case pending

    var title: String {
        switch self {
        case .ok: return "成功"
        case .localOnly: return "仅载入本地凭据"
        case .timeout: return "超时"
        case .failed: return "失败"
        case .skipped: return "已跳过"
        case .pending: return "等待结果"
        }
    }
}

enum TVDSMFailureKind: String, Codable, Sendable {
    case timeout, authentication, sessionExpired, connection, request

    var stageDescription: String {
        switch self {
        case .timeout: return "读取超时"
        case .authentication: return "鉴权失败"
        case .sessionExpired: return "会话已过期"
        case .connection: return "连接失败"
        case .request: return "读取失败"
        }
    }
}

struct TVDSMPhaseDiagnostic: Identifiable, Equatable, Sendable {
    var id: TVDSMDiagnosticStage { stage }
    let stage: TVDSMDiagnosticStage
    let outcome: TVDSMPhaseOutcome
    let batchID: String
    let batchKind: TVDSMBatchKind
    let connectMs: Int?
    let ttfbMs: Int?
    let durationMs: Int
    let attempt: Int
    let errorCode: String?
    let message: String?

    var totalMs: Int { durationMs }

    init(
        stage: TVDSMDiagnosticStage,
        outcome: TVDSMPhaseOutcome,
        batchID: String = "",
        batchKind: TVDSMBatchKind = .fullRefresh,
        connectMs: Int? = nil,
        ttfbMs: Int? = nil,
        durationMs: Int,
        attempt: Int,
        errorCode: String? = nil,
        message: String? = nil
    ) {
        self.stage = stage
        self.outcome = outcome
        self.batchID = batchID
        self.batchKind = batchKind
        self.connectMs = connectMs
        self.ttfbMs = ttfbMs
        self.durationMs = max(0, durationMs)
        self.attempt = attempt
        self.errorCode = errorCode
        self.message = message
    }

    var isFailure: Bool {
        outcome == .timeout || outcome == .failed
    }

    var failureKind: TVDSMFailureKind? {
        guard isFailure else { return nil }
        switch errorCode {
        case "DSM-106", "DSM-107", "DSM-119": return .sessionExpired
        case "DSM-105", "HTTP-401", "HTTP-403", "URLError--1013": return .authentication
        case "URLError--1001": return .timeout
        default: break
        }
        if outcome == .timeout { return .timeout }
        if let errorCode, errorCode.hasPrefix("URLError-"),
           let code = Int(errorCode.dropFirst("URLError-".count)) {
            switch code {
            case NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorNetworkConnectionLost,
                 NSURLErrorDNSLookupFailed, NSURLErrorNotConnectedToInternet,
                 NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate,
                 NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasUnknownRoot,
                 NSURLErrorServerCertificateNotYetValid, NSURLErrorClientCertificateRejected,
                 NSURLErrorClientCertificateRequired:
                return .connection
            default: break
            }
        }
        return .request
    }

    static func makeBatchID(prefix: String = "B", sequence: Int? = nil) -> String {
        let suffix = String(UUID().uuidString.prefix(4)).uppercased()
        if let sequence {
            return String(format: "%@%02d-%@", prefix, sequence, suffix)
        }
        return "\(prefix)-\(suffix)"
    }
}

struct TVDSMStageError: Error {
    let underlying: Error
    let diagnostic: TVDSMPhaseDiagnostic
}

enum TVDSMDiagnosticsLogger {
    private static let log = Logger(subsystem: "com.nastart.tv", category: "DSMDiagnostics")

    static func record(_ diagnostic: TVDSMPhaseDiagnostic) {
        log.info(
            "batch=\(diagnostic.batchID, privacy: .public) kind=\(diagnostic.batchKind.rawValue, privacy: .public) stage=\(diagnostic.stage.rawValue, privacy: .public) outcome=\(diagnostic.outcome.rawValue, privacy: .public) connectMs=\(diagnostic.connectMs.map(String.init) ?? "-", privacy: .public) ttfbMs=\(diagnostic.ttfbMs.map(String.init) ?? "-", privacy: .public) durationMs=\(diagnostic.durationMs, privacy: .public) attempt=\(diagnostic.attempt, privacy: .public) errorCode=\(diagnostic.errorCode ?? "-", privacy: .public)"
        )
    }
}

struct TVDSMAPI: Codable, Equatable {
    let path: String
    let minVersion: Int
    let maxVersion: Int
}
struct TVNASAccount: Codable, Equatable {
    let server: URL
    let user: String
    let sid: String
    let apis: [String: TVDSMAPI]
}
struct TVNASFile: Decodable, Identifiable, Hashable {
    let name: String
    let path: String
    let isdir: Bool
    let additional: Additional?
    struct Additional: Decodable, Hashable {
        let size: Int64?
        let time: Times?
        struct Times: Decodable, Hashable { let mtime: Double? }
    }
    var id: String { path }
    var isMedia: Bool {
        !isdir && ["mp4", "m4v", "mov", "mkv", "ts", "m2ts", "avi", "mp3", "m4a", "m4b", "flac", "aac", "wav", "ogg", "opus", "ape", "aif", "aiff", "mka", "wma"].contains(URL(fileURLWithPath: path).pathExtension.lowercased())
    }
    var isAudio: Bool { ["mp3", "m4a", "m4b", "flac", "aac", "wav", "ogg", "opus", "ape", "aif", "aiff", "mka", "wma"].contains(URL(fileURLWithPath: path).pathExtension.lowercased()) }
    var formattedSize: String {
        guard !isdir, let size = additional?.size, size >= 0 else { return "未提供" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
    var modifiedAt: Date? {
        guard let time = additional?.time?.mtime, time.isFinite, time > 0 else { return nil }
        return Date(timeIntervalSince1970: time)
    }
    var kindDescription: String {
        if isdir { return "文件夹" }
        let ext = URL(fileURLWithPath: path).pathExtension.uppercased()
        return ext.isEmpty ? "文件" : ext + (isAudio ? " 音频" : (isMedia ? " 视频" : " 文件"))
    }
}
enum TVNASFileSort: String, CaseIterable, Identifiable {
    case name, kind, modified, size
    var id: String { rawValue }
    var title: String {
        switch self { case .name: return "名称"; case .kind: return "类型"; case .modified: return "修改时间"; case .size: return "大小" }
    }
    var apiValue: String {
        switch self { case .kind: return "type"; case .modified: return "mtime"; default: return rawValue }
    }
}
struct TVNASFilePage: Decodable {
    let files: [TVNASFile]?
    let shares: [TVNASFile]?
    let total: Int?
    var items: [TVNASFile] { files ?? shares ?? [] }
}
enum TVDSMError: LocalizedError {
    case api(Int), invalidResponse, unavailableAPI, unsafePath
    var errorDescription: String? {
        switch self {
        case .api(let code):
            switch code {
            case 400: return "账号或密码错误。"
            case 401, 402: return "账号已停用或没有访问权限。"
            case 403: return "此账号需要两步验证，请输入验证码。"
            case 404: return "验证码错误，请重新输入。"
            case 106, 107, 119: return "DSM 登录已过期，请在“我的”中重新连接。"
            default: return "DSM 请求失败（\(code)），请重试。"
            }
        case .invalidResponse: return "DSM 返回了无法识别的数据。"
        case .unavailableAPI: return "服务器未提供此功能，或当前账号没有权限。"
        case .unsafePath: return "服务器返回了无效的接口路径。"
        }
    }
}

/// Keep the configured origin for authentication, metadata and file requests.
/// Discover API paths/versions, and send login values and SIDs in POST bodies.
struct TVDSMClient {
    let server: URL
    let account: TVNASAccount?
    let session: URLSession
    var transportSession: URLSession { session }
    static var sharedTransportSession: URLSession { TVDSMTransport.session }
    init(server: URL, session: URLSession = TVDSMTransport.session) {
        self.server = server; self.session = session; account = nil
    }
    init(account: TVNASAccount, session: URLSession = TVDSMTransport.session) {
        server = account.server; self.account = account; self.session = session
    }
    static func serverURL(_ text: String) throws -> URL {
        let url = try TVJellyfinClient.serverURL(text)
        guard url.path.isEmpty || url.path == "/" else { throw TVClientError.invalidServer }
        return url
    }
    static func apiURL(server: URL, path: String) throws -> URL {
        let segments = path.split(separator: "/", omittingEmptySubsequences: false)
        guard !path.isEmpty, !path.hasPrefix("/"),
              segments.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }),
              !path.contains(":"), !path.contains("?"), !path.contains("#"), !path.contains("%"), !path.contains("\\") else { throw TVDSMError.unsafePath }
        return segments.reduce(server.appendingPathComponent("webapi")) { $0.appendingPathComponent(String($1)) }
    }
    func request(path: String, values: [URLQueryItem], timeoutInterval: TimeInterval = 20) throws -> URLRequest {
        var request = URLRequest(url: try Self.apiURL(server: server, path: path))
        request.httpMethod = "POST"; request.timeoutInterval = timeoutInterval
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        var form = URLComponents(); form.queryItems = values
        request.httpBody = form.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)
        return request
    }
    private func send(_ request: URLRequest) async throws -> Data {
        do {
            return try await sendWithMetrics(request).data
        } catch let timed as TVDSMTimedError {
            throw timed.underlying
        }
    }

    private func sendWithMetrics(_ request: URLRequest) async throws -> (data: Data, timings: TVDSMRequestTimings) {
        let startedAtNs = DispatchTime.now().uptimeNanoseconds
        let delegate = TVDSMTaskMetricsDelegate()
        do {
            let (data, response) = try await session.data(for: request, delegate: delegate)
            let timings = delegate.snapshot(fallbackTotalMs: Self.elapsedMilliseconds(since: startedAtNs))
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse else {
                throw TVDSMTimedError(underlying: TVDSMError.invalidResponse, timings: timings)
            }
            guard (200..<300).contains(http.statusCode) else {
                throw TVDSMTimedError(underlying: TVClientError.http(http.statusCode), timings: timings)
            }
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard object?["success"] as? Bool == true else {
                let code = (object?["error"] as? [String: Any])?["code"] as? Int ?? -1
                throw TVDSMTimedError(underlying: TVDSMError.api(code), timings: timings)
            }
            guard let value = object?["data"] else {
                throw TVDSMTimedError(underlying: TVDSMError.invalidResponse, timings: timings)
            }
            let serialized = try JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed)
            return (serialized, timings)
        } catch let timed as TVDSMTimedError {
            throw timed
        } catch {
            let timings = delegate.snapshot(fallbackTotalMs: Self.elapsedMilliseconds(since: startedAtNs))
            throw TVDSMTimedError(underlying: error, timings: timings)
        }
    }
    static let supportedAPIs = ["SYNO.API.Auth", "SYNO.Core.System", "SYNO.Core.System.Utilization", "SYNO.FileStation.List", "SYNO.FileStation.Download"]
    func login(user: String, password: String, otp: String) async throws -> TVNASAccount {
        let info = try await send(request(path: "query.cgi", values: [
            .init(name: "api", value: "SYNO.API.Info"), .init(name: "version", value: "1"),
            .init(name: "method", value: "query"), .init(name: "query", value: Self.supportedAPIs.joined(separator: ","))]))
        let apis = try JSONDecoder().decode([String: TVDSMAPI].self, from: info)
        guard let auth = apis["SYNO.API.Auth"], auth.minVersion <= 7, auth.maxVersion >= 3 else { throw TVDSMError.unavailableAPI }
        var values: [URLQueryItem] = [.init(name: "api", value: "SYNO.API.Auth"),
            .init(name: "version", value: String(min(7, auth.maxVersion))), .init(name: "method", value: "login"),
            .init(name: "account", value: user), .init(name: "passwd", value: password),
            .init(name: "session", value: "NastartTV"), .init(name: "format", value: "sid")]
        if !otp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { values.append(.init(name: "otp_code", value: otp.trimmingCharacters(in: .whitespacesAndNewlines))) }
        let data = try await send(request(path: auth.path, values: values))
        struct Login: Decodable { let sid: String }
        let sid = try JSONDecoder().decode(Login.self, from: data).sid
        guard !sid.isEmpty else { throw TVDSMError.invalidResponse }
        return TVNASAccount(server: server, user: user, sid: sid, apis: apis)
    }
    func apiRequest(_ api: String, method: String, version: Int, extras: [URLQueryItem] = [], timeoutInterval: TimeInterval = 20) throws -> URLRequest {
        guard let account, let entry = account.apis[api], entry.minVersion <= version else { throw TVDSMError.unavailableAPI }
        return try request(path: entry.path, values: [
            .init(name: "api", value: api), .init(name: "version", value: String(min(version, entry.maxVersion))),
            .init(name: "method", value: method), .init(name: "_sid", value: account.sid)] + extras,
            timeoutInterval: timeoutInterval)
    }
    func files(path: String, offset: Int = 0, sort: TVNASFileSort = .name, ascending: Bool = true) async throws -> TVNASFilePage {
        do {
            return try await filesWithTimings(path: path, offset: offset, sort: sort, ascending: ascending).page
        } catch let timed as TVDSMTimedError {
            throw timed.underlying
        }
    }

    func filesWithTimings(
        path: String,
        offset: Int = 0,
        sort: TVNASFileSort = .name,
        ascending: Bool = true
    ) async throws -> (page: TVNASFilePage, timings: TVDSMRequestTimings) {
        // Shared folders do not support size/type sorting. Never send unsupported
        // fields or re-sort just one page while presenting it as a directory sort.
        let effectiveSort = path == "/" && (sort == .size || sort == .kind) ? TVNASFileSort.name : sort
        var extras: [URLQueryItem] = [.init(name: "offset", value: String(max(0, offset))), .init(name: "limit", value: "100"),
            .init(name: "sort_by", value: effectiveSort.apiValue), .init(name: "sort_direction", value: ascending ? "asc" : "desc"),
            .init(name: "additional", value: path == "/" ? "[\"time\"]" : "[\"size\",\"type\",\"time\"]")]
        if path != "/" { extras.append(.init(name: "folder_path", value: path)) }
        let (data, timings) = try await sendWithMetrics(apiRequest("SYNO.FileStation.List", method: path == "/" ? "list_share" : "list", version: 2, extras: extras))
        do {
            let page = try JSONDecoder().decode(TVNASFilePage.self, from: data)
            return (page, timings)
        } catch {
            throw TVDSMTimedError(underlying: error, timings: timings)
        }
    }

    func filesWithDiagnostic(
        path: String = "/",
        batchID: String = TVDSMPhaseDiagnostic.makeBatchID(),
        batchKind: TVDSMBatchKind = .fullRefresh,
        attempt: Int = 1
    ) async -> (page: TVNASFilePage?, diagnostic: TVDSMPhaseDiagnostic, error: Error?) {
        let startedAt = DispatchTime.now().uptimeNanoseconds
        do {
            let (page, timings) = try await filesWithTimings(path: path)
            let diag = TVDSMPhaseDiagnostic(
                stage: .directoryShares,
                outcome: .ok,
                batchID: batchID,
                batchKind: batchKind,
                connectMs: timings.connectMs,
                ttfbMs: timings.ttfbMs,
                durationMs: timings.totalMs,
                attempt: attempt,
                errorCode: nil,
                message: nil
            )
            TVDSMDiagnosticsLogger.record(diag)
            return (page, diag, nil)
        } catch {
            let unwrapped = Self.unwrapError(error)
            let timings = Self.extractTimings(from: error, fallbackTotalMs: Self.elapsedMilliseconds(since: startedAt))
            let diag = TVDSMPhaseDiagnostic(
                stage: .directoryShares,
                outcome: Self.classifyOutcome(unwrapped),
                batchID: batchID,
                batchKind: batchKind,
                connectMs: timings.connectMs,
                ttfbMs: timings.ttfbMs,
                durationMs: timings.totalMs,
                attempt: attempt,
                errorCode: Self.sanitizedErrorCode(for: unwrapped),
                message: nil
            )
            TVDSMDiagnosticsLogger.record(diag)
            return (nil, diag, unwrapped)
        }
    }

    func systemInfo(utilization: Bool = false, timeoutInterval: TimeInterval? = nil) async throws -> [String: Any] {
        do {
            return try await systemInfoWithTimings(utilization: utilization, timeoutInterval: timeoutInterval).object
        } catch let timed as TVDSMTimedError {
            throw timed.underlying
        }
    }

    private func systemInfoWithTimings(
        utilization: Bool = false,
        timeoutInterval: TimeInterval? = nil
    ) async throws -> (object: [String: Any], timings: TVDSMRequestTimings) {
        let timeout = timeoutInterval ?? (utilization ? 6 : 10)
        let (data, timings) = try await sendWithMetrics(apiRequest(
            utilization ? "SYNO.Core.System.Utilization" : "SYNO.Core.System",
            method: utilization ? "get" : "info",
            version: 1,
            timeoutInterval: timeout
        ))
        guard let value = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TVDSMTimedError(underlying: TVDSMError.invalidResponse, timings: timings)
        }
        return (value, timings)
    }
    func mediaURL(path: String) throws -> URL {
        guard let account, let entry = account.apis["SYNO.FileStation.Download"], entry.minVersion <= 2,
              entry.maxVersion >= 2, path.hasPrefix("/"), !path.contains("\0") else { throw TVDSMError.unavailableAPI }
        let encoded = String(data: try JSONEncoder().encode([path]), encoding: .utf8)!
        var parts = URLComponents(url: try Self.apiURL(server: server, path: entry.path), resolvingAgainstBaseURL: false)!
        parts.queryItems = [.init(name: "api", value: "SYNO.FileStation.Download"), .init(name: "version", value: "2"),
            .init(name: "method", value: "download"), .init(name: "mode", value: "\"open\""), .init(name: "path", value: encoded), .init(name: "_sid", value: account.sid)]
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }
    func logout() async {
        guard let request = try? apiRequest("SYNO.API.Auth", method: "logout", version: 3, extras: [.init(name: "session", value: "NastartTV")]) else { return }
        // DSM may return success without data for logout.
        _ = try? await session.data(for: request)
    }
}

private final class TVDSMTransport: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    static let delegate = TVDSMTransport()
    static let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
    /// Dedicated ephemeral session for non-DSM service/WebUI port probing so
    /// probe traffic never contends for core DSM API sockets or connection limits.
    static let probeSession = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
    static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        a.scheme?.lowercased() == b.scheme?.lowercased() && a.host?.lowercased() == b.host?.lowercased()
            && (a.port ?? (a.scheme == "https" ? 443 : 80)) == (b.port ?? (b.scheme == "https" ? 443 : 80))
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard let from = task.originalRequest?.url, let to = request.url, Self.sameOrigin(from, to) else { completionHandler(nil); return }
        completionHandler(request)
    }
}

private struct TVDSMTimedError: Error {
    let underlying: Error
    let timings: TVDSMRequestTimings
}

private final class TVDSMTaskMetricsDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var capturedConnectMs: Int?
    private var capturedTTFBMs: Int?
    private var capturedTotalMs: Int?

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let from = task.originalRequest?.url,
              let to = request.url,
              TVDSMTransport.sameOrigin(from, to) else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        let tx = metrics.transactionMetrics.last { $0.resourceFetchType == .networkLoad }
            ?? metrics.transactionMetrics.last
        let connectMs: Int? = {
            guard let tx else { return nil }
            guard let start = tx.domainLookupStartDate ?? tx.connectStartDate,
                  let end = tx.secureConnectionEndDate ?? tx.connectEndDate ?? tx.domainLookupEndDate,
                  end >= start else {
                return nil
            }
            return max(0, Int((end.timeIntervalSince(start) * 1000).rounded()))
        }()
        let ttfbMs: Int? = {
            guard let tx else { return nil }
            let start = tx.requestEndDate ?? tx.requestStartDate
                ?? tx.secureConnectionEndDate ?? tx.connectEndDate ?? tx.fetchStartDate
            guard let start, let respStart = tx.responseStartDate, respStart >= start else {
                return nil
            }
            return max(0, Int((respStart.timeIntervalSince(start) * 1000).rounded()))
        }()
        let rawTotalMs = Int((metrics.taskInterval.duration * 1000).rounded())
        lock.withLock {
            if let connectMs { capturedConnectMs = connectMs }
            if let ttfbMs { capturedTTFBMs = ttfbMs }
            if rawTotalMs > 0 { capturedTotalMs = rawTotalMs }
        }
    }

    func snapshot(fallbackTotalMs: Int) -> TVDSMRequestTimings {
        lock.withLock {
            TVDSMRequestTimings(
                connectMs: capturedConnectMs,
                ttfbMs: capturedTTFBMs,
                totalMs: max(0, capturedTotalMs ?? fallbackTotalMs)
            )
        }
    }
}

struct TVDiscoveredService: Identifiable {
    let id: String
    let name: String
    let detail: String
    let kind: String
    let running: Bool?
    let ports: [Int]
    var endpoints: [URL] = []
    var verifiedJellyfin: URL?
    var launchpadVisibilityKey: String?
    var sniffedWebTitle: String? = nil
    var isWebUISniffed: Bool = false
    var inferredCategory: NASServiceCategory? = nil
    var dockerLabels: [String: String] = [:]
    var managementEndpoints: [URL] {
        endpoints.filter { url in
            guard ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil,
                  url.user == nil, url.password == nil else { return false }
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            return !query.contains { ["sid", "_sid", "api_key", "token", "password", "passwd", "authorization"].contains($0.name.lowercased()) }
        }
    }
    var isJellyfin: Bool { (name + " " + detail).localizedCaseInsensitiveContains("jellyfin") }
    func matches(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty || [name, detail, kind].contains { $0.localizedCaseInsensitiveContains(query) }
    }
}
struct TVServiceDiscovery {
    var services: [TVDiscoveredService] = []
    var warnings: [String] = []
    var containerInventoryAvailable = false
    var packageInventoryAvailable = false
    var reverseProxyInventoryAvailable = false
    var complete: Bool { containerInventoryAvailable && packageInventoryAvailable && reverseProxyInventoryAvailable }
}

extension TVDSMClient {
    static let discoveryAPIs = ["SYNO.ContainerManager.Container", "SYNO.Docker.Container", "SYNO.Core.Package", "SYNO.Core.AppPortal.ReverseProxy"]

    /// Refresh the API catalog without replacing the user's existing DSM session.
    func discoverServices(
        publicTransport: any PublicMediaServiceTransport = PublicMediaServiceHTTP(),
        probeTransport: ServiceWebUIProber.ProbeTransport? = nil
    ) async throws -> TVServiceDiscovery {
        guard let account else { throw TVDSMError.unavailableAPI }
        let catalog = try await send(request(path: "query.cgi", values: [
            .init(name: "api", value: "SYNO.API.Info"), .init(name: "version", value: "1"),
            .init(name: "method", value: "query"), .init(name: "query", value: Self.discoveryAPIs.joined(separator: ","))]))
        let apis = try JSONDecoder().decode([String: TVDSMAPI].self, from: catalog)
        let refreshed = TVDSMClient(account: TVNASAccount(server: account.server, user: account.user, sid: account.sid,
                                                         apis: account.apis.merging(apis) { _, new in new }), session: session)
        var result = TVServiceDiscovery()
        var containerRead = false
        for api in ["SYNO.ContainerManager.Container", "SYNO.Docker.Container"] where apis[api] != nil {
            do {
                let data = try await refreshed.send(refreshed.apiRequest(api, method: "list", version: apis[api]!.maxVersion,
                    extras: [.init(name: "type", value: "all"), .init(name: "offset", value: "0"), .init(name: "limit", value: "1000")]))
                let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
                guard let rows = Self.serviceRows(object, keys: ["containers", "container", "items", "list"]) else { throw TVDSMError.invalidResponse }
                result.services += Self.containerServices(rows)
                containerRead = true; result.containerInventoryAvailable = true; break
            } catch {
                try Task.checkCancellation()
                result.warnings.append("容器查询未完成：" + discoveryError(error))
            }
        }
        if !containerRead && !Self.discoveryAPIs.prefix(2).contains(where: { apis[$0] != nil }) {
            result.warnings.append("此 DSM 未提供容器查询接口，或当前账号没有权限。")
        }
        if apis["SYNO.Core.Package"] != nil {
            do {
                let data = try await refreshed.send(refreshed.apiRequest("SYNO.Core.Package", method: "list", version: 2))
                let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
                guard let rows = Self.serviceRows(object, keys: ["packages", "items", "list"]) else { throw TVDSMError.invalidResponse }
                result.packageInventoryAvailable = true
                result.services += Self.packageServices(rows)
            } catch { try Task.checkCancellation(); result.warnings.append("套件查询未完成：" + discoveryError(error)) }
        } else { result.warnings.append("此 DSM 未提供套件查询接口，或当前账号没有权限。") }
        if apis["SYNO.Core.AppPortal.ReverseProxy"] != nil {
            do {
                let data = try await refreshed.send(refreshed.apiRequest("SYNO.Core.AppPortal.ReverseProxy", method: "list", version: 1))
                let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
                guard let rows = Self.serviceRows(object, keys: ["entries", "rules", "items", "list"]) else { throw TVDSMError.invalidResponse }
                result.reverseProxyInventoryAvailable = true
                for index in result.services.indices {
                    result.services[index].endpoints = Self.reverseProxyEndpoints(rows, ports: result.services[index].ports, fallbackHost: server.host)
                }
            } catch { try Task.checkCancellation(); result.warnings.append("反向代理查询未完成：" + discoveryError(error)) }
        }
        for index in result.services.indices where result.services[index].isJellyfin && result.services[index].running != false {
            var candidates = result.services[index].endpoints
            // Published ports are candidates, never a claim of public reachability.
            for port in result.services[index].ports.prefix(8) {
                var parts = URLComponents(url: server, resolvingAgainstBaseURL: false)!
                parts.port = port; parts.path = ""; parts.query = nil; parts.fragment = nil
                if let url = parts.url, !candidates.contains(url) { candidates.append(url) }
            }
            for endpoint in candidates.prefix(8) {
                if await refreshed.isJellyfin(endpoint, transport: publicTransport) { result.services[index].verifiedJellyfin = endpoint; break }
                try Task.checkCancellation()
            }
        }
        let customCandidateIndices = result.services.indices.filter { index in
            let service = result.services[index]
            guard service.kind == "容器", service.running != false, !service.isJellyfin else { return false }
            if NASServiceCategory.defaultVisibleContainer(name: service.name, image: service.detail, hasAddress: true) {
                return false
            }
            if ServiceWebUIProber.isInfrastructureImage(service.detail) {
                return false
            }
            return true
        }
        if !customCandidateIndices.isEmpty {
            let transport = probeTransport ?? refreshed.webUIProbeTransport()
            let allowLANPortCandidates = Self.isPrivateLANHost(server.host)
            await withTaskGroup(of: (Int, WebUIProbeResult?).self) { group in
                for index in customCandidateIndices.prefix(10) {
                    let service = result.services[index]
                    let labels = ServiceWebUIProber.parseDockerLabels(service.dockerLabels)
                    var candidates = service.endpoints
                    if allowLANPortCandidates {
                        for port in service.ports.prefix(4) {
                            var parts = URLComponents(url: server, resolvingAgainstBaseURL: false)!
                            parts.port = port
                            parts.path = ""
                            parts.query = nil
                            parts.fragment = nil
                            if let url = parts.url, !candidates.contains(url) {
                                candidates.append(url)
                            }
                        }
                    }
                    guard !candidates.isEmpty else { continue }
                    group.addTask {
                        for candidate in candidates.prefix(4) {
                            let resolvedCandidate = ServiceWebUIProber.resolveCandidateEndpoint(
                                baseEndpoint: candidate,
                                fallbackHostURL: nil,
                                labelHints: labels
                            ) ?? candidate
                            if let probe = await ServiceWebUIProber.probeWebUI(
                                url: resolvedCandidate,
                                serviceName: service.name,
                                image: service.detail,
                                labels: labels,
                                timeout: 1.5,
                                transport: transport
                            ), probe.isWebUI {
                                return (index, probe)
                            }
                        }
                        return (index, nil)
                    }
                }
                for await (index, probe) in group {
                    guard let probe else { continue }
                    result.services[index].isWebUISniffed = true
                    result.services[index].sniffedWebTitle = probe.pageTitle
                    result.services[index].inferredCategory = probe.inferredCategory
                    if !result.services[index].endpoints.contains(probe.finalURL) {
                        result.services[index].endpoints.insert(probe.finalURL, at: 0)
                    }
                }
            }
        }
        return result
    }
    private func webUIProbeTransport() -> ServiceWebUIProber.ProbeTransport {
        let session = self.session === TVDSMTransport.session ? TVDSMTransport.probeSession : self.session
        return { request in
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            return ServiceWebUIProber.HTTPResponseSnapshot(
                statusCode: http.statusCode,
                contentType: http.value(forHTTPHeaderField: "Content-Type"),
                finalURL: http.url ?? response.url,
                bodyPrefix: Data(data.prefix(ServiceWebUIProber.maxSniffBodyBytes))
            )
        }
    }
    private static func isPrivateLANHost(_ host: String?) -> Bool {
        guard let host = host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !host.isEmpty else {
            return false
        }
        if host == "localhost" || host.hasSuffix(".local") { return true }
        let octets = host.split(separator: ".").compactMap { Int($0) }
        guard octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) else { return false }
        if octets[0] == 10 || octets[0] == 127 { return true }
        if octets[0] == 192 && octets[1] == 168 { return true }
        if octets[0] == 172 && (16...31).contains(octets[1]) { return true }
        return false
    }
    private func isJellyfin(_ base: URL, transport: any PublicMediaServiceTransport) async -> Bool {
        let candidate = MediaServiceCandidate(id: "identity", name: "Jellyfin", hint: .jellyfin, running: nil, endpoints: [base])
        guard let result = try? await MediaServiceProbe(transport: transport).inspect(candidate) else { return false }
        return result.identity?.product == .jellyfin
    }
    static func serviceRows(_ object: [String: Any], keys: [String]) -> [[String: Any]]? {
        for key in keys { if let rows = object[key] as? [[String: Any]] { return rows } }
        if let data = object["data"] as? [String: Any] { return serviceRows(data, keys: keys) }
        return nil
    }
    static func string(_ object: [String: Any], _ keys: [String]) -> String? {
        for key in keys {
            if let text = object[key] as? String, !text.isEmpty { return text.trimmingCharacters(in: CharacterSet(charactersIn: "/")) }
            if let number = object[key] as? NSNumber { return number.stringValue }
        }
        return nil
    }
    static func running(_ object: [String: Any]) -> Bool? {
        if let running = object["running"] as? Bool { return running }
        guard let value = string(object, ["status", "state", "Status", "State"])?.lowercased() else { return nil }
        if value == "running" || value.hasPrefix("up ") || value == "start" { return true }
        if ["stopped", "exited", "stop", "disabled", "error"].contains(value) || value.hasPrefix("exited ") { return false }
        return nil
    }
    static func publishedPorts(_ value: Any) -> [Int] {
        if let rows = value as? [Any] { return Array(Set(rows.flatMap(publishedPorts))).sorted() }
        guard let object = value as? [String: Any] else { return [] }
        var values: [Int] = []
        for key in ["host_port", "hostPort", "HostPort", "local_port", "localPort", "public_port", "PublicPort", "external_port"] {
            if let port = string(object, [key]).flatMap(Int.init), (1...65535).contains(port) { values.append(port) }
        }
        for (key, value) in object where key.contains("/") || ["ports", "Ports", "port_bindings", "PortBindings", "portBindings", "port_mappings"].contains(key) {
            values += publishedPorts(value)
        }
        return Array(Set(values)).sorted()
    }
    static func containerServices(_ rows: [[String: Any]]) -> [TVDiscoveredService] {
        rows.enumerated().map { index, row in
            let name = string(row, ["name", "Name", "container_name", "containerName", "title", "id"]) ?? "容器 \(index + 1)"
            let image = discoveryText(row, keys: DSMServiceIdentity.containerImageKeys) ?? DSMServiceIdentity.missingImage
            let visibilityKey = discoveryText(row, keys: DSMServiceIdentity.containerNameKeys).map {
                LaunchpadVisibilityKey.container(name: DSMServiceIdentity.containerDisplayName(name: $0, image: image), detail: image)
            }
            let rawLabels = (row["labels"] as? [String: String])
                ?? (row["Labels"] as? [String: String])
                ?? ((row["config"] as? [String: Any])?["Labels"] as? [String: String])
                ?? [:]
            let sanitizedLabels = ServiceWebUIProber.sanitizeDockerLabels(rawLabels)
            let hints = ServiceWebUIProber.parseDockerLabels(sanitizedLabels)
            return TVDiscoveredService(
                id: "container:" + (string(row, ["id", "Id", "container_id"]) ?? name),
                name: hints.displayTitle ?? name,
                detail: string(row, ["image", "Image", "image_name"]) ?? "",
                kind: "容器",
                running: running(row),
                ports: publishedPorts(row),
                launchpadVisibilityKey: visibilityKey,
                inferredCategory: hints.category,
                dockerLabels: sanitizedLabels
            )
        }
    }
    static func packageServices(_ rows: [[String: Any]]) -> [TVDiscoveredService] {
        rows.compactMap { row in
            guard let id = string(row, ["id", "name", "package"]) else { return nil }
            let visibilityKey = discoveryText(row, keys: DSMServiceIdentity.packageNameKeys).map {
                LaunchpadVisibilityKey.package(detail: $0)
            }
            return TVDiscoveredService(id: "package:" + id, name: string(row, ["dname", "display_name", "name"]) ?? id,
                detail: string(row, ["version", "description"]) ?? "", kind: "套件", running: running(row), ports: [],
                launchpadVisibilityKey: visibilityKey)
        }
    }

    private static func discoveryText(_ row: [String: Any], keys: [String]) -> String? {
        func text(_ value: Any) -> String? {
            if let value = value as? String { return value }
            guard let number = value as? NSNumber else { return nil }
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue ? "true" : "false" }
            let value = number.doubleValue
            if let integer = Int(exactly: value) { return String(integer) }
            return String(format: "%.1f", value)
        }
        guard let value = keys.lazy.compactMap({ row[$0] }).first else { return nil }
        let rawText = text(value) ?? (value as? [Any])?.lazy.compactMap(text).first
        return DSMServiceIdentity.discoveryText(rawText)
    }
    static func reverseProxyEndpoints(_ rows: [[String: Any]], ports: [Int], fallbackHost: String?) -> [URL] {
        rows.compactMap { row in
            let source = (row["source"] ?? row["frontend"] ?? row["incoming"]) as? [String: Any] ?? row
            let target = (row["destination"] ?? row["backend"] ?? row["target"]) as? [String: Any] ?? row
            guard let targetPort = string(target, ["port", "destination_port", "dest_port", "target_port", "backend_port"]).flatMap(Int.init),
                  ports.contains(targetPort) else { return nil }
            var parts = URLComponents()
            let scheme = string(source, ["protocol", "scheme", "source_protocol", "frontend_protocol"])?.lowercased()
            parts.scheme = scheme == "https" || scheme == "1" || source["https"] as? Bool == true ? "https" : "http"
            let host = string(source, ["fqdn", "hostname", "host", "source_host", "frontend_host"])
            parts.host = host == nil || host == "*" ? fallbackHost : host
            parts.port = string(source, ["port", "source_port", "listen_port", "frontend_port"]).flatMap(Int.init)
            let path = string(source, ["path", "source_path", "frontend_path"]) ?? ""
            parts.path = path.isEmpty ? "" : "/" + path
            guard let url = parts.url, url.user == nil, url.password == nil, let port = parts.port, (1...65535).contains(port) else { return nil }
            return url
        }
    }
}
private func discoveryError(_ error: Error) -> String {
    (error as? TVDSMError)?.localizedDescription ?? (error as? TVClientError)?.localizedDescription ?? "网络请求失败，请重试。"
}


/// A single measured snapshot feeds both Launchpad and resource details.
/// Missing or unauthorized metrics stay unknown, never a healthy zero.
struct TVNASStatusSnapshot {
    var name = "Synology DSM"
    var model = "—"
    var version = "—"
    var cpu: Double?
    var memory: Double?
    var storage: Double?
    var storageTotal: Double?
    var storageUsed: Double?
    var storageUsedRatio: Double? {
        DSMStorageMetrics.ratioFromPercentage(storage)
    }
    var uptimeMinutes: Int?
    var temperature: Double?
    var reachable = false
    var warnings: [String] = []
    var diagnostics: [TVDSMPhaseDiagnostic] = []
    var uptimeText: String {
        guard let minutes = uptimeMinutes else { return "未提供" }
        return minutes >= 1440 ? "\(minutes / 1440) 天 \(minutes % 1440 / 60) 小时" : "\(minutes / 60) 小时 \(minutes % 60) 分钟"
    }
    var capacityText: String {
        guard let storageUsed, let storageTotal else { return "容量未提供" }
        return Self.bytes(storageUsed) + " / " + Self.bytes(storageTotal)
    }
    static func bytes(_ value: Double) -> String {
        guard value.isFinite, value >= 0, value < Double(Int64.max) else { return "—" }
        return ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .file)
    }
    static func number(_ object: [String: Any], _ keys: [String]) -> Double? {
        for key in keys {
            let value = (object[key] as? NSNumber)?.doubleValue ?? (object[key] as? String).flatMap(Double.init)
            if let value, value.isFinite, value >= 0 { return value }
        }
        return nil
    }
    static func uptime(_ value: Any?) -> Int? {
        if let n = value as? NSNumber, n.doubleValue.isFinite, n.doubleValue >= 0, n.doubleValue < Double(Int.max) { return n.intValue / 60 }
        guard let text = value as? String else { return nil }
        if let n = Double(text), n.isFinite, n >= 0, n < Double(Int.max) { return Int(n) / 60 }
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard parts.allSatisfy({ $0 >= 0 && $0 < 10_000_000 }) else { return nil }
        if parts.count == 3 { return parts[0] * 60 + parts[1] }
        if parts.count == 4 { return parts[0] * 1440 + parts[1] * 60 + parts[2] }
        return nil
    }
    mutating func apply(system: [String: Any], utilization: [String: Any]) {
        name = (system["server_name"] ?? system["hostname"]) as? String ?? name
        model = system["model"] as? String ?? model
        version = (system["firmware_ver"] ?? system["version"]) as? String ?? version
        uptimeMinutes = Self.uptime(system["uptime"] ?? system["up_time"])
        temperature = Self.number(system, ["temperature", "temperature_value", "temp"])
        let c = utilization["cpu"] as? [String: Any] ?? [:]
        let loads = ["user_load", "system_load", "other_load"].compactMap { Self.number(c, [$0]) }
        cpu = Self.number(c, ["total_load", "load", "usage"]) ?? (loads.isEmpty ? nil : loads.reduce(0, +))
        memory = Self.number(utilization["memory"] as? [String: Any] ?? [:], ["real_usage", "usage", "memory_usage"])
    }
    mutating func apply(storage object: [String: Any]) {
        let rows = ["volumes", "volume", "volume_list", "volumeList"].compactMap { object[$0] as? [[String: Any]] }.first ?? []
        let samples = rows.compactMap { row -> DSMStorageVolumeSample? in
            let size = row["size"] as? [String: Any] ?? row
            guard let total = Self.number(size, ["total", "size_total", "total_size", "total_bytes", "capacity"]), total > 0 else { return nil }
            let used = Self.number(size, ["used", "size_used", "used_size", "used_bytes"])
                ?? Self.number(size, ["free", "size_free", "available"]).map { total - $0 }
            guard let used, used >= 0, used <= total else { return nil }
            let id = (row["id"] ?? row["volume_id"] ?? row["volumeId"] ?? row["device"]) as? String
            let name = (row["display_name"] ?? row["displayName"] ?? row["volume_path"] ?? row["volumePath"] ?? row["mount_path"] ?? row["path"]) as? String
            let status = (row["status"] ?? row["state"]) as? String
            return DSMStorageVolumeSample(id: id, name: name, status: status, totalBytes: total, usedBytes: used)
        }
        guard let summary = DSMStorageMetrics.selectPrimarySummary(from: samples) else { return }
        storageTotal = summary.totalBytes
        storageUsed = summary.usedBytes
        storage = summary.usedPercentage
    }
}

extension TVDSMClient {
    static let defaultSystemInfoTimeout: TimeInterval = 10
    static let defaultOptionalMetricTimeout: TimeInterval = 6

    private static func elapsedMilliseconds(since startedAtNs: UInt64) -> Int {
        Int((DispatchTime.now().uptimeNanoseconds - startedAtNs) / 1_000_000)
    }

    static func unwrapError(_ error: Error) -> Error {
        if let timed = error as? TVDSMTimedError {
            return unwrapError(timed.underlying)
        }
        if let staged = error as? TVDSMStageError {
            return unwrapError(staged.underlying)
        }
        return error
    }

    private static func extractTimings(from error: Error, fallbackTotalMs: Int) -> TVDSMRequestTimings {
        if let timed = error as? TVDSMTimedError {
            return timed.timings
        }
        return .empty(totalMs: fallbackTotalMs)
    }

    static func sanitizedErrorCode(for error: Error) -> String {
        let resolved = unwrapError(error)
        if let dsm = resolved as? TVDSMError {
            switch dsm {
            case .api(let code): return "DSM-\(code)"
            case .invalidResponse: return "InvalidResponse"
            case .unavailableAPI: return "UnavailableAPI"
            case .unsafePath: return "UnsafePath"
            }
        }
        if let tv = resolved as? TVClientError {
            switch tv {
            case .http(let code): return "HTTP-\(code)"
            case .invalidServer: return "InvalidServer"
            case .invalidResponse: return "InvalidResponse"
            case .noPlayableSource: return "NoPlayableSource"
            case .unsafeMediaURL: return "UnsafeMediaURL"
            case .keychain(let status): return "Keychain-\(status)"
            }
        }
        if let urlError = resolved as? URLError {
            return "URLError-\(urlError.errorCode)"
        }
        let nsError = resolved as NSError
        if nsError.domain == NSURLErrorDomain {
            return "URLError-\(nsError.code)"
        }
        return "Err-\(nsError.code)"
    }

    private static func classifyOutcome(_ error: Error) -> TVDSMPhaseOutcome {
        let resolved = unwrapError(error)
        if let urlError = resolved as? URLError, urlError.code == .timedOut {
            return .timeout
        }
        let nsError = resolved as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorTimedOut {
            return .timeout
        }
        return .failed
    }

    /// Also works with pre-existing accounts whose saved API catalog is older.
    func readDiscovered(_ api: String, method: String, timeoutInterval: TimeInterval = TVDSMClient.defaultOptionalMetricTimeout) async throws -> [String: Any] {
        guard let account else { throw TVDSMError.unavailableAPI }
        let data = try await send(request(path: "query.cgi", values: [.init(name: "api", value: "SYNO.API.Info"),
            .init(name: "version", value: "1"), .init(name: "method", value: "query"), .init(name: "query", value: api)],
            timeoutInterval: timeoutInterval))
        let entries = try JSONDecoder().decode([String: TVDSMAPI].self, from: data)
        guard let entry = entries[api], entry.minVersion <= 1 else { throw TVDSMError.unavailableAPI }
        let refreshed = TVDSMClient(account: TVNASAccount(server: server, user: account.user, sid: account.sid,
            apis: account.apis.merging(entries) { _, new in new }), session: session)
        let reply = try await refreshed.send(refreshed.apiRequest(api, method: method, version: 1, timeoutInterval: timeoutInterval))
        guard let object = try JSONSerialization.jsonObject(with: reply) as? [String: Any] else { throw TVDSMError.invalidResponse }
        return object
    }

    func loadCoreSystemSnapshot(
        batchID: String = TVDSMPhaseDiagnostic.makeBatchID(),
        batchKind: TVDSMBatchKind = .fullRefresh,
        attempt: Int = 1,
        timeoutInterval: TimeInterval = TVDSMClient.defaultSystemInfoTimeout
    ) async throws -> (snapshot: TVNASStatusSnapshot, diagnostic: TVDSMPhaseDiagnostic) {
        let startedAt = DispatchTime.now().uptimeNanoseconds
        do {
            let (system, timings) = try await systemInfoWithTimings(utilization: false, timeoutInterval: timeoutInterval)
            try Task.checkCancellation()
            var result = TVNASStatusSnapshot()
            result.reachable = true
            result.apply(system: system, utilization: [:])
            let diagnostic = TVDSMPhaseDiagnostic(
                stage: .systemInfo,
                outcome: .ok,
                batchID: batchID,
                batchKind: batchKind,
                connectMs: timings.connectMs,
                ttfbMs: timings.ttfbMs,
                durationMs: timings.totalMs,
                attempt: attempt,
                errorCode: nil,
                message: nil
            )
            result.diagnostics = [diagnostic]
            TVDSMDiagnosticsLogger.record(diagnostic)
            return (result, diagnostic)
        } catch {
            try Task.checkCancellation()
            let unwrapped = Self.unwrapError(error)
            let timings = Self.extractTimings(from: error, fallbackTotalMs: Self.elapsedMilliseconds(since: startedAt))
            let outcome = Self.classifyOutcome(unwrapped)
            let code = Self.sanitizedErrorCode(for: unwrapped)
            let diagnostic = TVDSMPhaseDiagnostic(
                stage: .systemInfo,
                outcome: outcome,
                batchID: batchID,
                batchKind: batchKind,
                connectMs: timings.connectMs,
                ttfbMs: timings.ttfbMs,
                durationMs: timings.totalMs,
                attempt: attempt,
                errorCode: code,
                message: code
            )
            TVDSMDiagnosticsLogger.record(diagnostic)
            throw TVDSMStageError(underlying: unwrapped, diagnostic: diagnostic)
        }
    }

    func loadUtilizationWithDiagnostic(
        batchID: String = TVDSMPhaseDiagnostic.makeBatchID(),
        batchKind: TVDSMBatchKind = .fullRefresh,
        attempt: Int = 1,
        timeoutInterval: TimeInterval = TVDSMClient.defaultOptionalMetricTimeout
    ) async throws -> (utilization: [String: Any]?, diagnostic: TVDSMPhaseDiagnostic) {
        let startedAt = DispatchTime.now().uptimeNanoseconds
        do {
            let (value, timings) = try await systemInfoWithTimings(utilization: true, timeoutInterval: timeoutInterval)
            try Task.checkCancellation()
            let diagnostic = TVDSMPhaseDiagnostic(
                stage: .utilization,
                outcome: .ok,
                batchID: batchID,
                batchKind: batchKind,
                connectMs: timings.connectMs,
                ttfbMs: timings.ttfbMs,
                durationMs: timings.totalMs,
                attempt: attempt,
                errorCode: nil,
                message: nil
            )
            TVDSMDiagnosticsLogger.record(diagnostic)
            return (value, diagnostic)
        } catch {
            try Task.checkCancellation()
            let unwrapped = Self.unwrapError(error)
            let timings = Self.extractTimings(from: error, fallbackTotalMs: Self.elapsedMilliseconds(since: startedAt))
            let outcome = Self.classifyOutcome(unwrapped)
            let code = Self.sanitizedErrorCode(for: unwrapped)
            let diagnostic = TVDSMPhaseDiagnostic(
                stage: .utilization,
                outcome: outcome,
                batchID: batchID,
                batchKind: batchKind,
                connectMs: timings.connectMs,
                ttfbMs: timings.ttfbMs,
                durationMs: timings.totalMs,
                attempt: attempt,
                errorCode: code,
                message: code
            )
            TVDSMDiagnosticsLogger.record(diagnostic)
            return (nil, diagnostic)
        }
    }

    func loadStorageWithDiagnostics(
        batchID: String = TVDSMPhaseDiagnostic.makeBatchID(),
        batchKind: TVDSMBatchKind = .fullRefresh,
        attempt: Int = 1,
        timeoutInterval: TimeInterval = TVDSMClient.defaultOptionalMetricTimeout
    ) async throws -> (storage: [String: Any]?, diagnostics: [TVDSMPhaseDiagnostic]) {
        guard let account else {
            let code = Self.sanitizedErrorCode(for: TVDSMError.unavailableAPI)
            let skipped = TVDSMPhaseDiagnostic(
                stage: .storageInfo,
                outcome: .skipped,
                batchID: batchID,
                batchKind: batchKind,
                durationMs: 0,
                attempt: attempt,
                errorCode: code,
                message: code
            )
            return (nil, [skipped])
        }
        var recorded: [TVDSMPhaseDiagnostic] = []
        let catalogStartedAt = DispatchTime.now().uptimeNanoseconds
        let storageEntry: TVDSMAPI
        let refreshedAPIs: [String: TVDSMAPI]
        if let cached = account.apis["SYNO.Storage.CGI.Storage"], cached.minVersion <= 1 {
            storageEntry = cached
            refreshedAPIs = account.apis
            let diag = TVDSMPhaseDiagnostic(
                stage: .storageCatalog,
                outcome: .skipped,
                batchID: batchID,
                batchKind: batchKind,
                durationMs: 0,
                attempt: attempt,
                errorCode: "CachedCatalog",
                message: "cached-catalog"
            )
            recorded.append(diag)
        } else {
            do {
                let (data, catalogTimings) = try await sendWithMetrics(request(path: "query.cgi", values: [
                    .init(name: "api", value: "SYNO.API.Info"),
                    .init(name: "version", value: "1"),
                    .init(name: "method", value: "query"),
                    .init(name: "query", value: "SYNO.Storage.CGI.Storage")
                ], timeoutInterval: timeoutInterval))
                let entries = try JSONDecoder().decode([String: TVDSMAPI].self, from: data)
                guard let entry = entries["SYNO.Storage.CGI.Storage"], entry.minVersion <= 1 else {
                    throw TVDSMTimedError(underlying: TVDSMError.unavailableAPI, timings: catalogTimings)
                }
                storageEntry = entry
                refreshedAPIs = account.apis.merging(entries) { _, new in new }
                let diag = TVDSMPhaseDiagnostic(
                    stage: .storageCatalog,
                    outcome: .ok,
                    batchID: batchID,
                    batchKind: batchKind,
                    connectMs: catalogTimings.connectMs,
                    ttfbMs: catalogTimings.ttfbMs,
                    durationMs: catalogTimings.totalMs,
                    attempt: attempt,
                    errorCode: nil,
                    message: nil
                )
                TVDSMDiagnosticsLogger.record(diag)
                recorded.append(diag)
            } catch {
                try Task.checkCancellation()
                let unwrapped = Self.unwrapError(error)
                let timings = Self.extractTimings(from: error, fallbackTotalMs: Self.elapsedMilliseconds(since: catalogStartedAt))
                let code = Self.sanitizedErrorCode(for: unwrapped)
                let diag = TVDSMPhaseDiagnostic(
                    stage: .storageCatalog,
                    outcome: Self.classifyOutcome(unwrapped),
                    batchID: batchID,
                    batchKind: batchKind,
                    connectMs: timings.connectMs,
                    ttfbMs: timings.ttfbMs,
                    durationMs: timings.totalMs,
                    attempt: attempt,
                    errorCode: code,
                    message: code
                )
                TVDSMDiagnosticsLogger.record(diag)
                recorded.append(diag)
                // Always emit a same-batch skipped entry for storage_info so an older batch's
                // storage_info success cannot linger alongside this batch's catalog failure.
                let skippedInfo = TVDSMPhaseDiagnostic(
                    stage: .storageInfo,
                    outcome: .skipped,
                    batchID: batchID,
                    batchKind: batchKind,
                    durationMs: 0,
                    attempt: attempt,
                    errorCode: "CatalogFailed",
                    message: "storage_catalog失败"
                )
                TVDSMDiagnosticsLogger.record(skippedInfo)
                recorded.append(skippedInfo)
                return (nil, recorded)
            }
        }

        let infoStartedAt = DispatchTime.now().uptimeNanoseconds
        do {
            let refreshed = TVDSMClient(account: TVNASAccount(server: server, user: account.user, sid: account.sid,
                apis: refreshedAPIs), session: session)
            let req = try refreshed.request(path: storageEntry.path, values: [
                .init(name: "api", value: "SYNO.Storage.CGI.Storage"),
                .init(name: "version", value: String(min(1, storageEntry.maxVersion))),
                .init(name: "method", value: "load_info"),
                .init(name: "_sid", value: account.sid)
            ], timeoutInterval: timeoutInterval)
            let (reply, infoTimings) = try await refreshed.sendWithMetrics(req)
            guard let object = try JSONSerialization.jsonObject(with: reply) as? [String: Any] else {
                throw TVDSMTimedError(underlying: TVDSMError.invalidResponse, timings: infoTimings)
            }
            let diag = TVDSMPhaseDiagnostic(
                stage: .storageInfo,
                outcome: .ok,
                batchID: batchID,
                batchKind: batchKind,
                connectMs: infoTimings.connectMs,
                ttfbMs: infoTimings.ttfbMs,
                durationMs: infoTimings.totalMs,
                attempt: attempt,
                errorCode: nil,
                message: nil
            )
            TVDSMDiagnosticsLogger.record(diag)
            recorded.append(diag)
            return (object, recorded)
        } catch {
            try Task.checkCancellation()
            let unwrapped = Self.unwrapError(error)
            let timings = Self.extractTimings(from: error, fallbackTotalMs: Self.elapsedMilliseconds(since: infoStartedAt))
            let code = Self.sanitizedErrorCode(for: unwrapped)
            let diag = TVDSMPhaseDiagnostic(
                stage: .storageInfo,
                outcome: Self.classifyOutcome(unwrapped),
                batchID: batchID,
                batchKind: batchKind,
                connectMs: timings.connectMs,
                ttfbMs: timings.ttfbMs,
                durationMs: timings.totalMs,
                attempt: attempt,
                errorCode: code,
                message: code
            )
            TVDSMDiagnosticsLogger.record(diag)
            recorded.append(diag)
            return (nil, recorded)
        }
    }

    func statusSnapshot() async throws -> TVNASStatusSnapshot {
        let batchID = TVDSMPhaseDiagnostic.makeBatchID(prefix: "S")
        let (core, coreDiag) = try await loadCoreSystemSnapshot(batchID: batchID)
        var result = core
        async let utilTask = loadUtilizationWithDiagnostic(batchID: batchID)
        async let storageTask = loadStorageWithDiagnostics(batchID: batchID)
        let (utilData, utilDiag) = try await utilTask
        let (storageData, storageDiags) = try await storageTask
        if let utilData {
            result.apply(system: [:], utilization: utilData)
            if utilData.isEmpty == false {
                // Keep core systemInfo fields already applied while attaching utilization metrics.
                result.name = core.name
                result.model = core.model
                result.version = core.version
                result.uptimeMinutes = core.uptimeMinutes
                result.temperature = core.temperature
            }
        } else if let warning = utilDiag.errorCode ?? utilDiag.message {
            result.warnings.append("资源利用率：" + warning)
        }
        if let storageData {
            result.apply(storage: storageData)
        } else if let warning = storageDiags.last?.errorCode ?? storageDiags.last?.message {
            result.warnings.append("存储容量：" + warning)
        }
        result.diagnostics = [coreDiag, utilDiag] + storageDiags
        return result
    }
}

enum TVDSMConnectionStatus: Equatable, Codable {
    case checking, online, partial(stage: TVDSMDiagnosticStage, failure: TVDSMFailureKind)
    case sessionExpired, authenticationFailed, connectionFailed, timedOut, unconfirmed

    var reachable: Bool {
        switch self {
        case .online, .partial: return true
        case .checking, .sessionExpired, .authenticationFailed, .connectionFailed, .timedOut, .unconfirmed: return false
        }
    }

    var title: String {
        switch self {
        case .checking: return "读取中"
        case .online: return "在线"
        case let .partial(stage, failure): return "NAS 可达，" + stage.title + failure.stageDescription
        case .sessionExpired: return "DSM 会话已过期"
        case .authenticationFailed: return "NAS 鉴权失败"
        case .connectionFailed: return "NAS 连接失败"
        case .timedOut: return "NAS 请求超时"
        case .unconfirmed: return "未能确认 NAS 可达"
        }
    }

    init(systemInfo: TVDSMPhaseDiagnostic, shares: TVDSMPhaseDiagnostic) {
        let failures = [systemInfo.failureKind, shares.failureKind].compactMap { $0 }
        if failures.contains(.sessionExpired) { self = .sessionExpired }
        else if systemInfo.outcome == .ok {
            self = shares.failureKind.map { .partial(stage: .directoryShares, failure: $0) } ?? .online
        } else if shares.outcome == .ok {
            self = systemInfo.failureKind.map { .partial(stage: .systemInfo, failure: $0) } ?? .online
        } else if systemInfo.outcome == .pending || shares.outcome == .pending { self = .checking }
        else if failures.contains(.authentication) { self = .authenticationFailed }
        else if failures.contains(.connection) { self = .connectionFailed }
        else if failures.count == 2 && failures.allSatisfy({ $0 == .timeout }) { self = .timedOut }
        else { self = .unconfirmed }
    }
}

/// Only typed or allowlisted values from the dashboard are copied into the report.
/// Diagnostic messages and request/session objects are never part of the export.
struct TVDSMDiagnosticReport: Encodable {
    static let filename = "Nastart-DSM-Diagnostics.json"
    let version = 1
    let exportedAt: Date
    let latestBatchID: String?
    let latestBatchKind: TVDSMBatchKind
    let connectionStatus: TVDSMConnectionStatus
    let phases: [Phase]

    struct Phase: Encodable, Identifiable {
        var id: TVDSMDiagnosticStage { stage }
        let stage: TVDSMDiagnosticStage
        let outcome: TVDSMPhaseOutcome
        let batchID: String?
        let batchKind: TVDSMBatchKind
        let attempt: Int
        let connectMs: Int?
        let ttfbMs: Int?
        let totalMs: Int?
        let errorCode: String?
        let failure: TVDSMFailureKind?
        let valueBatchID: String?
        let valueIsStale: Bool

        init(_ diagnostic: TVDSMPhaseDiagnostic, valueBatchID: String?, valueIsStale: Bool) {
            stage = diagnostic.stage
            outcome = diagnostic.outcome
            batchID = TVDSMDiagnosticReport.safeBatchID(diagnostic.batchID)
            batchKind = diagnostic.batchKind
            attempt = diagnostic.attempt
            let measured = diagnostic.outcome == .ok || diagnostic.isFailure
            connectMs = measured ? diagnostic.connectMs : nil
            ttfbMs = measured ? diagnostic.ttfbMs : nil
            totalMs = measured ? diagnostic.totalMs : nil
            errorCode = Self.safeErrorCode(diagnostic.errorCode)
            failure = diagnostic.failureKind
            self.valueBatchID = TVDSMDiagnosticReport.safeBatchID(valueBatchID)
            self.valueIsStale = valueIsStale
        }

        private static func safeErrorCode(_ code: String?) -> String? {
            guard let code else { return nil }
            switch code {
            case "InvalidResponse", "UnavailableAPI", "UnsafePath", "InvalidServer", "NoPlayableSource",
                 "UnsafeMediaURL", "CachedCatalog", "CatalogFailed", "NoAccount", "SystemInfoFailed",
                 "PartialWarning": return code
            default:
                return code.range(of: #"\A(?:DSM|HTTP|URLError|Err|Keychain)--?[0-9]{1,20}\z"#,
                                  options: .regularExpression) == nil ? "Unclassified" : code
            }
        }
    }

    static func safeBatchID(_ batchID: String?) -> String? {
        guard let batchID,
              batchID.range(of: #"\A[BFRD][0-9]{0,12}-[0-9A-F]{4}\z"#, options: .regularExpression) != nil else { return nil }
        return batchID
    }

    @discardableResult
    func write(to directory: URL = .cachesDirectory) throws -> URL {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(Self.filename, isDirectory: false)
        try encoder.encode(self).write(to: url, options: .atomic)
        return url
    }
}

/// Coordinates batch-scoped DSM dashboard refreshes & independent optional/discovery retries
/// so late completions or previous-round metrics never silently merge into current results.
@MainActor
final class TVDSMDashboardCoordinator: ObservableObject {
    @Published private(set) var currentBatchID = ""
    @Published private(set) var currentBatchKind: TVDSMBatchKind = .fullRefresh
    @Published private(set) var status = TVNASStatusSnapshot()
    @Published private(set) var sharedFolderCount: Int?
    @Published private(set) var discovery = TVServiceDiscovery()
    @Published private(set) var discoveryAccount: TVNASAccount?
    @Published private(set) var discoveryRefreshFailed = false
    @Published private(set) var discovering = true
    @Published private(set) var optionalMetricsLoading = false
    @Published private(set) var diagnosticsByStage: [TVDSMDiagnosticStage: TVDSMPhaseDiagnostic] = [:]

    @Published private(set) var utilizationBatchID: String?
    @Published private(set) var utilizationFailureCode: String?
    @Published private(set) var storageBatchID: String?
    @Published private(set) var storageFailureCode: String?
    @Published private(set) var sharesBatchID: String?
    @Published private(set) var sharesFailureCode: String?

    private var activeBatchByStage: [TVDSMDiagnosticStage: String] = [:]
    private var coreError: String?
    private var batchSequence = 0
    private var optionalAttempt = 0
    private var discoveryAttempt = 0

    private var fullRefreshTask: Task<Void, Never>?
    private var optionalRetryTask: Task<Void, Never>?
    private var discoveryTask: Task<Void, Never>?

    deinit {
        fullRefreshTask?.cancel()
        optionalRetryTask?.cancel()
        discoveryTask?.cancel()
    }

    var utilizationIsStale: Bool {
        guard let utilizationBatchID else { return false }
        if utilizationFailureCode != nil { return true }
        return activeBatchByStage[.utilization].map { $0 != utilizationBatchID } ?? false
    }

    var storageIsStale: Bool {
        guard let storageBatchID else { return false }
        if storageFailureCode != nil { return true }
        return activeBatchByStage[.storageInfo].map { $0 != storageBatchID } ?? false
    }

    var sharesIsStale: Bool {
        guard let sharesBatchID else { return false }
        if sharesFailureCode != nil { return true }
        return activeBatchByStage[.directoryShares].map { $0 != sharesBatchID } ?? false
    }

    var orderedDiagnostics: [TVDSMPhaseDiagnostic] {
        TVDSMDiagnosticStage.allCases.compactMap { diagnosticsByStage[$0] }
    }

    var connectionStatus: TVDSMConnectionStatus {
        guard let core = diagnosticsByStage[.systemInfo], let shares = diagnosticsByStage[.directoryShares],
              core.batchID == activeBatchByStage[.systemInfo], shares.batchID == activeBatchByStage[.directoryShares],
              core.batchID == shares.batchID else { return .checking }
        return TVDSMConnectionStatus(systemInfo: core, shares: shares)
    }

    var error: String? {
        switch connectionStatus {
        case .sessionExpired: return "请在「我的」中重新连接 DSM。"
        case .unconfirmed: return coreError
        default: return nil
        }
    }

    var hasCurrentBatchOptionalFailure: Bool {
        guard let activeOptBatch = activeBatchByStage[.utilization] ?? activeBatchByStage[.storageCatalog] else {
            return false
        }
        let utilFailed = diagnosticsByStage[.utilization].map {
            $0.batchID == activeOptBatch && $0.isFailure
        } ?? false
        let catalogFailed = diagnosticsByStage[.storageCatalog].map {
            $0.batchID == activeOptBatch && $0.isFailure
        } ?? false
        let infoFailed = diagnosticsByStage[.storageInfo].map {
            $0.batchID == activeOptBatch && $0.isFailure
        } ?? false
        return utilFailed || catalogFailed || infoFailed
    }

    func isDiagnosticFromEarlierBatch(_ diagnostic: TVDSMPhaseDiagnostic) -> Bool {
        !currentBatchID.isEmpty && diagnostic.batchID != currentBatchID
    }

    func diagnosticReport(at date: Date = .now) -> TVDSMDiagnosticReport {
        let phases = orderedDiagnostics.map { diagnostic in
            let valueBatch: (String?, Bool)
            switch diagnostic.stage {
            case .utilization: valueBatch = (utilizationBatchID, utilizationIsStale)
            case .storageInfo: valueBatch = (storageBatchID, storageIsStale)
            case .directoryShares: valueBatch = (sharesBatchID, sharesIsStale)
            default: valueBatch = (nil, false)
            }
            return TVDSMDiagnosticReport.Phase(diagnostic, valueBatchID: valueBatch.0, valueIsStale: valueBatch.1)
        }
        return TVDSMDiagnosticReport(exportedAt: date, latestBatchID: TVDSMDiagnosticReport.safeBatchID(currentBatchID),
            latestBatchKind: currentBatchKind, connectionStatus: connectionStatus, phases: phases)
    }

    @discardableResult
    func beginBatch(kind: TVDSMBatchKind) -> String {
        batchSequence += 1
        let prefix: String
        switch kind {
        case .fullRefresh: prefix = "F"
        case .optionalRetry: prefix = "R"
        case .discoveryRetry: prefix = "D"
        }
        let batchID = TVDSMPhaseDiagnostic.makeBatchID(prefix: prefix, sequence: batchSequence)
        currentBatchID = batchID
        currentBatchKind = kind

        let stages: [TVDSMDiagnosticStage]
        switch kind {
        case .fullRefresh:
            stages = TVDSMDiagnosticStage.allCases
            status.reachable = false
            coreError = nil
            optionalAttempt = 1
            discoveryAttempt = 1
            optionalMetricsLoading = false
            discovering = true
            discoveryRefreshFailed = false
            utilizationFailureCode = nil
            storageFailureCode = nil
            sharesFailureCode = nil
        case .optionalRetry:
            stages = [.utilization, .storageCatalog, .storageInfo]
            optionalAttempt += 1
            optionalMetricsLoading = true
            utilizationFailureCode = nil
            storageFailureCode = nil
        case .discoveryRetry:
            stages = [.serviceDiscovery]
            discoveryAttempt += 1
            discovering = true
            discoveryRefreshFailed = false
        }

        let attempt = kind == .optionalRetry ? optionalAttempt : (kind == .discoveryRetry ? discoveryAttempt : 1)
        for stage in stages {
            activeBatchByStage[stage] = batchID
            diagnosticsByStage[stage] = TVDSMPhaseDiagnostic(
                stage: stage,
                outcome: .pending,
                batchID: batchID,
                batchKind: kind,
                durationMs: 0,
                attempt: attempt
            )
        }
        return batchID
    }

    @discardableResult
    func recordDiagnostic(_ diag: TVDSMPhaseDiagnostic) -> Bool {
        guard activeBatchByStage[diag.stage] == diag.batchID else {
            return false
        }
        diagnosticsByStage[diag.stage] = diag
        TVDSMDiagnosticsLogger.record(diag)
        return true
    }

    @discardableResult
    func applyCoreResult(
        batchID: String,
        core: TVNASStatusSnapshot?,
        diagnostic: TVDSMPhaseDiagnostic,
        errorMessage: String?
    ) -> Bool {
        guard activeBatchByStage[.systemInfo] == batchID, diagnostic.batchID == batchID,
              diagnostic.stage == .systemInfo, recordDiagnostic(diagnostic) else { return false }
        if let core {
            // Retain previously fetched optional numbers only alongside their own original
            // utilizationBatchID / storageBatchID so UI marks them as stale until refreshed.
            var merged = core
            merged.cpu = status.cpu
            merged.memory = status.memory
            merged.storage = status.storage
            merged.storageTotal = status.storageTotal
            merged.storageUsed = status.storageUsed
            merged.warnings = []
            status = merged
        }
        coreError = errorMessage
        status.reachable = connectionStatus.reachable
        return true
    }

    @discardableResult
    func applyUtilizationResult(
        batchID: String,
        utilization: [String: Any]?,
        diagnostic: TVDSMPhaseDiagnostic
    ) -> Bool {
        guard activeBatchByStage[.utilization] == batchID else { return false }
        _ = recordDiagnostic(diagnostic)
        if let utilization {
            var merged = status
            merged.apply(system: [:], utilization: utilization)
            status.cpu = merged.cpu
            status.memory = merged.memory
            utilizationBatchID = batchID
            utilizationFailureCode = nil
            status.warnings.removeAll { $0.hasPrefix("资源利用率：") }
        } else {
            let code = diagnostic.errorCode ?? diagnostic.outcome.rawValue
            utilizationFailureCode = code
            status.warnings.removeAll { $0.hasPrefix("资源利用率：") }
            status.warnings.append("资源利用率：[\(batchID)] \(code)")
        }
        return true
    }

    @discardableResult
    func applyStorageResult(
        batchID: String,
        storage: [String: Any]?,
        diagnostics: [TVDSMPhaseDiagnostic]
    ) -> Bool {
        guard activeBatchByStage[.storageCatalog] == batchID || activeBatchByStage[.storageInfo] == batchID else {
            return false
        }
        for diag in diagnostics {
            _ = recordDiagnostic(diag)
        }
        if !diagnostics.contains(where: { $0.stage == .storageInfo }),
           let catalogDiag = diagnostics.first(where: { $0.stage == .storageCatalog && $0.isFailure }) {
            let skippedInfo = TVDSMPhaseDiagnostic(
                stage: .storageInfo,
                outcome: .skipped,
                batchID: batchID,
                batchKind: catalogDiag.batchKind,
                durationMs: 0,
                attempt: catalogDiag.attempt,
                errorCode: "CatalogFailed",
                message: "storage_catalog失败"
            )
            _ = recordDiagnostic(skippedInfo)
        }
        if let storage {
            var merged = status
            merged.apply(storage: storage)
            status.storage = merged.storage
            status.storageTotal = merged.storageTotal
            status.storageUsed = merged.storageUsed
            storageBatchID = batchID
            storageFailureCode = nil
            status.warnings.removeAll { $0.hasPrefix("存储容量：") }
        } else {
            let failedDiag = diagnostics.first(where: { $0.isFailure }) ?? diagnostics.last
            let code = failedDiag?.errorCode ?? failedDiag?.outcome.rawValue ?? "failed"
            storageFailureCode = code
            status.warnings.removeAll { $0.hasPrefix("存储容量：") }
            status.warnings.append("存储容量：[\(batchID)] \(code)")
        }
        return true
    }

    @discardableResult
    func applySharesResult(
        batchID: String,
        count: Int?,
        diagnostic: TVDSMPhaseDiagnostic
    ) -> Bool {
        guard activeBatchByStage[.directoryShares] == batchID, diagnostic.batchID == batchID,
              diagnostic.stage == .directoryShares, recordDiagnostic(diagnostic) else { return false }
        if diagnostic.outcome == .ok {
            sharedFolderCount = count
            sharesBatchID = batchID
            sharesFailureCode = nil
        } else {
            sharesFailureCode = diagnostic.errorCode ?? diagnostic.outcome.rawValue
        }
        status.reachable = connectionStatus.reachable
        return true
    }

    @discardableResult
    func applyDiscoveryResult(
        batchID: String,
        account: TVNASAccount?,
        result: TVServiceDiscovery?,
        diagnostic: TVDSMPhaseDiagnostic,
        onMigrate: ((TVServiceDiscovery) -> Void)? = nil
    ) -> Bool {
        guard activeBatchByStage[.serviceDiscovery] == batchID else { return false }
        _ = recordDiagnostic(diagnostic)
        discovering = false
        if let result {
            onMigrate?(result)
            discovery = result
            discoveryAccount = account
            discoveryRefreshFailed = false
        } else {
            discoveryRefreshFailed = true
            let code = diagnostic.errorCode ?? diagnostic.outcome.rawValue
            let warnings = ["服务发现未完成（\(batchID) · \(code)）"]
            if let account, discoveryAccount == account {
                discovery.warnings = warnings
            } else {
                discovery = TVServiceDiscovery(warnings: warnings)
                discoveryAccount = nil
            }
        }
        return true
    }

    func cancelAll() {
        fullRefreshTask?.cancel()
        fullRefreshTask = nil
        optionalRetryTask?.cancel()
        optionalRetryTask = nil
        discoveryTask?.cancel()
        discoveryTask = nil
    }

    func startFullRefresh(
        client: TVDSMClient,
        expectedAccount: TVNASAccount?,
        errorMapper: @escaping (Error) -> String,
        onMigrateDiscovery: @escaping (TVServiceDiscovery) -> Void
    ) {
        cancelAll()
        let batchID = beginBatch(kind: .fullRefresh)
        let hasAccount = client.account != nil
        _ = recordDiagnostic(TVDSMPhaseDiagnostic(
            stage: .sessionRestore,
            outcome: hasAccount ? .localOnly : .skipped,
            batchID: batchID,
            batchKind: .fullRefresh,
            durationMs: 0,
            attempt: 1,
            errorCode: hasAccount ? nil : "NoAccount",
            message: hasAccount ? "已找到本地会话，等待服务器验证" : "未登录 DSM 凭据"
        ))

        fullRefreshTask = Task(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            async let sharesRefresh: Void = self.refreshShares(client: client, batchID: batchID)

            let coreSucceeded: Bool
            do {
                let (coreSnapshot, coreDiag) = try await client.loadCoreSystemSnapshot(
                    batchID: batchID,
                    batchKind: .fullRefresh,
                    attempt: 1
                )
                guard !Task.isCancelled else { return }
                _ = self.applyCoreResult(
                    batchID: batchID,
                    core: coreSnapshot,
                    diagnostic: coreDiag,
                    errorMessage: nil
                )
                coreSucceeded = true
            } catch {
                guard !Task.isCancelled else { return }
                let diag = (error as? TVDSMStageError)?.diagnostic ?? TVDSMPhaseDiagnostic(
                    stage: .systemInfo,
                    outcome: .failed,
                    batchID: batchID,
                    batchKind: .fullRefresh,
                    durationMs: 0,
                    attempt: 1,
                    errorCode: TVDSMClient.sanitizedErrorCode(for: error),
                    message: TVDSMClient.sanitizedErrorCode(for: error)
                )
                _ = self.applyCoreResult(
                    batchID: batchID,
                    core: nil,
                    diagnostic: diag,
                    errorMessage: errorMapper(error)
                )
                coreSucceeded = false
            }

            // Defer optional metrics and heavy container/WebUI service probing until after
            // core system_info settles so DSM workers and socket slots prioritize core readiness.
            if coreSucceeded {
                self.runOptionalMetrics(client: client, batchID: batchID, batchKind: .fullRefresh, attempt: 1)
            } else {
                self.optionalMetricsLoading = false
                for stage in [TVDSMDiagnosticStage.utilization, .storageCatalog, .storageInfo] {
                    _ = self.recordDiagnostic(TVDSMPhaseDiagnostic(stage: stage, outcome: .skipped,
                        batchID: batchID, durationMs: 0, attempt: 1, errorCode: "SystemInfoFailed"))
                }
            }
            self.runDiscovery(
                client: client,
                batchID: batchID,
                batchKind: .fullRefresh,
                attempt: 1,
                expectedAccount: expectedAccount,
                onMigrate: onMigrateDiscovery
            )

            await sharesRefresh
        }
    }

    private func refreshShares(client: TVDSMClient, batchID: String) async {
        let result = await client.filesWithDiagnostic(path: "/", batchID: batchID, batchKind: .fullRefresh, attempt: 1)
        guard !Task.isCancelled else { return }
        let count = result.page.flatMap { page in
            page.total.flatMap { $0 >= 0 ? $0 : nil }
                ?? (page.items.count < 100 ? page.items.filter(\.isdir).count : nil)
        }
        _ = applySharesResult(batchID: batchID, count: count, diagnostic: result.diagnostic)
    }

    func retryOptionalMetrics(client: TVDSMClient) {
        guard status.reachable else { return }
        optionalRetryTask?.cancel()
        let batchID = beginBatch(kind: .optionalRetry)
        let attempt = optionalAttempt
        runOptionalMetrics(client: client, batchID: batchID, batchKind: .optionalRetry, attempt: attempt)
    }

    func retryDiscovery(
        client: TVDSMClient,
        expectedAccount: TVNASAccount?,
        onMigrate: @escaping (TVServiceDiscovery) -> Void
    ) {
        discoveryTask?.cancel()
        let batchID = beginBatch(kind: .discoveryRetry)
        let attempt = discoveryAttempt
        runDiscovery(
            client: client,
            batchID: batchID,
            batchKind: .discoveryRetry,
            attempt: attempt,
            expectedAccount: expectedAccount,
            onMigrate: onMigrate
        )
    }

    private func runOptionalMetrics(
        client: TVDSMClient,
        batchID: String,
        batchKind: TVDSMBatchKind,
        attempt: Int
    ) {
        optionalRetryTask?.cancel()
        optionalMetricsLoading = true
        optionalRetryTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if self.activeBatchByStage[.utilization] == batchID
                    || self.activeBatchByStage[.storageCatalog] == batchID {
                    self.optionalMetricsLoading = false
                }
            }
            async let utilTask = client.loadUtilizationWithDiagnostic(
                batchID: batchID,
                batchKind: batchKind,
                attempt: attempt
            )
            async let storageTask = client.loadStorageWithDiagnostics(
                batchID: batchID,
                batchKind: batchKind,
                attempt: attempt
            )
            if let (utilData, utilDiag) = try? await utilTask, !Task.isCancelled {
                _ = self.applyUtilizationResult(batchID: batchID, utilization: utilData, diagnostic: utilDiag)
            }
            if let (storageData, storageDiags) = try? await storageTask, !Task.isCancelled {
                _ = self.applyStorageResult(batchID: batchID, storage: storageData, diagnostics: storageDiags)
            }
        }
    }

    private func runDiscovery(
        client: TVDSMClient,
        batchID: String,
        batchKind: TVDSMBatchKind,
        attempt: Int,
        expectedAccount: TVNASAccount?,
        onMigrate: @escaping (TVServiceDiscovery) -> Void
    ) {
        discoveryTask?.cancel()
        discovering = true
        discoveryTask = Task(priority: .utility) { [weak self] in
            guard let self else { return }
            let startedAt = DispatchTime.now().uptimeNanoseconds
            do {
                let result = try await client.discoverServices()
                guard !Task.isCancelled else { return }
                let hasWarnings = !result.warnings.isEmpty
                let diag = TVDSMPhaseDiagnostic(
                    stage: .serviceDiscovery,
                    outcome: hasWarnings ? .failed : .ok,
                    batchID: batchID,
                    batchKind: batchKind,
                    durationMs: Int((DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000),
                    attempt: attempt,
                    errorCode: hasWarnings ? "PartialWarning" : nil,
                    message: result.warnings.first
                )
                _ = self.applyDiscoveryResult(
                    batchID: batchID,
                    account: expectedAccount,
                    result: result,
                    diagnostic: diag,
                    onMigrate: onMigrate
                )
            } catch {
                guard !Task.isCancelled else { return }
                let code = TVDSMClient.sanitizedErrorCode(for: error)
                let diag = TVDSMPhaseDiagnostic(
                    stage: .serviceDiscovery,
                    outcome: .failed,
                    batchID: batchID,
                    batchKind: batchKind,
                    durationMs: Int((DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000),
                    attempt: attempt,
                    errorCode: code,
                    message: code
                )
                _ = self.applyDiscoveryResult(
                    batchID: batchID,
                    account: expectedAccount,
                    result: nil,
                    diagnostic: diag
                )
            }
        }
    }
}
