import Foundation
#if canImport(Security)
import Security
#endif
#if canImport(FoundationXML)
import FoundationXML
#endif

public protocol WebDAVTransport: Sendable {
    func propfind(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data
}
public protocol WebDAVMetadataTransport: WebDAVTransport {
    func readNFO(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data
}
public protocol WebDAVArtworkTransport: WebDAVTransport {
    func readArtwork(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data
}

public struct WebDAVClient: ReadOnlyMetadataSource, ReadOnlyArtworkSource, Sendable {
    let scope: WebDAVScope
    let credential: WebDAVCredential?
    let transport: any WebDAVTransport
    public init(scope: WebDAVScope, credential: WebDAVCredential? = nil, transport: (any WebDAVTransport)? = nil) {
        self.scope = scope; self.credential = credential
        self.transport = transport ?? BoundedWebDAVTransport(pooled: true)
    }
    public func list(_ directory: DAVPath) async throws -> [RemoteMediaEntry] {
        try await list(directory, responseStatus: { _ in })
    }
    func list(_ directory: DAVPath, responseStatus: @Sendable (Int) -> Void) async throws -> [RemoteMediaEntry] {
        try Task.checkCancellation()
        var request = URLRequest(url: scope.directoryURL(directory))
        request.httpMethod = "PROPFIND"
        request.timeoutInterval = 30
        request.setValue("1", forHTTPHeaderField: "Depth")
        request.setValue("application/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("application/xml, text/xml", forHTTPHeaderField: "Accept")
        request.httpBody = Data("""
        <?xml version="1.0" encoding="utf-8"?>
        <d:propfind xmlns:d="DAV:"><d:prop><d:resourcetype/><d:getcontentlength/><d:getlastmodified/><d:getetag/></d:prop></d:propfind>
        """.utf8)
        let data: Data
        do {
            data = try await transport.propfind(request, credential: credential)
            responseStatus(207)
        } catch NetworkMediaError.http(let status) {
            responseStatus(status)
            throw NetworkMediaError.http(status)
        }
        try Task.checkCancellation()
        return try DAVListingParser.parse(data, scope: scope, requested: directory)
    }
    public func readNFO(_ path: DAVPath, root: DAVPath) async throws -> Data {
        try Task.checkCancellation()
        guard path.isWithin(root), path != root, (path.name as NSString).pathExtension.lowercased() == "nfo",
              let metadataTransport = transport as? any WebDAVMetadataTransport else { throw NetworkMediaError.outsideRoot }
        var request = URLRequest(url: scope.fileURL(path))
        request.httpMethod = "GET"; request.timeoutInterval = 25
        request.setValue("application/xml, text/xml, text/plain", forHTTPHeaderField: "Accept")
        let data = try await metadataTransport.readNFO(request, credential: credential)
        try Task.checkCancellation()
        guard data.count <= NFOReader.maxBytes else { throw NetworkMediaError.responseTooLarge }
        return data
    }
    public func readArtwork(_ reference: LocalArtworkReference, root: DAVPath) async throws -> Data {
        try await readArtwork(reference, root: root, responseStatus: { _ in })
    }
    func readArtwork(_ reference: LocalArtworkReference, root: DAVPath,
                     responseStatus: @Sendable (Int) -> Void) async throws -> Data {
        try Task.checkCancellation()
        guard reference.isValid(root: root), let reader = transport as? any WebDAVArtworkTransport else {
            throw NetworkMediaError.outsideRoot
        }
        var request = URLRequest(url: scope.fileURL(reference.path))
        request.httpMethod = "GET"; request.timeoutInterval = 25
        request.setValue("image/jpeg, image/png", forHTTPHeaderField: "Accept")
        if let etag = reference.etag, !etag.isEmpty, !etag.hasPrefix("W/") {
            guard etag.utf8.count <= 1024, !etag.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { throw NetworkMediaError.invalidArtwork }
            request.setValue(etag, forHTTPHeaderField: "If-Match")
        }
        let data: Data
        do {
            data = try await reader.readArtwork(request, credential: credential)
            responseStatus(200)
        } catch NetworkMediaError.http(let status) {
            responseStatus(status)
            throw NetworkMediaError.http(status)
        }
        try Task.checkCancellation()
        guard data.count <= LocalArtworkReference.maximumBytes,
              reference.size.map({ $0 == Int64(data.count) }) ?? true else { throw NetworkMediaError.invalidArtwork }
        return data
    }
}

/// Each call has its own bounded task. When `pooled` is true (default for `WebDAVClient`),
/// connections and verified Basic auth are reused within that client's lifetime without
/// leaking credentials across clients or bypassing TLS anchor updates.
public struct BoundedWebDAVTransport: WebDAVMetadataTransport, WebDAVArtworkTransport {
    private let pool: DAVSessionPool?
    public init() { self.pool = nil }
    init(pooled: Bool) { self.pool = pooled ? DAVSessionPool() : nil }

    public func propfind(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data {
        guard request.httpMethod == "PROPFIND", request.value(forHTTPHeaderField: "Depth") == "1" else { throw NetworkMediaError.invalidResponse }
        return try await runWithTransientRetry(url: request.url, credential: credential) { pooledTransport in
            let anchor = pooledTransport == nil ? DAVCertificateAnchor(request.url) : nil
            return DAVRequestOperation(request: request, credential: credential,
                                       certificateAnchor: anchor, transport: pooledTransport, authenticationPath: .scan)
        }
    }
    public func readNFO(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data {
        guard request.httpMethod == "GET", let url = request.url, ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.pathExtension.lowercased() == "nfo", request.httpBody == nil else { throw NetworkMediaError.outsideRoot }
        return try await runWithTransientRetry(url: url, credential: credential) { pooledTransport in
            let anchor = pooledTransport == nil ? DAVCertificateAnchor(url) : nil
            return DAVRequestOperation(request: request, credential: credential, limit: NFOReader.maxBytes,
                                       status: 200, certificateAnchor: anchor, transport: pooledTransport, authenticationPath: .scan)
        }
    }
    public func readArtwork(_ request: URLRequest, credential: WebDAVCredential?) async throws -> Data {
        guard request.httpMethod == "GET", let url = request.url,
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              LocalArtworkReference.isSupported(url.lastPathComponent), request.httpBody == nil else { throw NetworkMediaError.outsideRoot }
        return try await runWithTransientRetry(url: url, credential: credential) { pooledTransport in
            let anchor = pooledTransport == nil ? DAVCertificateAnchor(url) : nil
            return DAVRequestOperation(request: request, credential: credential,
                                       limit: LocalArtworkReference.maximumBytes, status: 200,
                                       certificateAnchor: anchor, transport: pooledTransport, authenticationPath: .scan)
        }
    }

    private func runWithTransientRetry(
        url: URL?,
        credential: WebDAVCredential?,
        makeOperation: (DAVPlaybackTransport?) -> DAVRequestOperation
    ) async throws -> Data {
        let delays: [UInt64] = [200_000_000, 600_000_000]
        var attempt = 0
        while true {
            try Task.checkCancellation()
            let pooledTransport = pool?.transport(for: url, credential: credential)
            let operation = makeOperation(pooledTransport)
            do {
                let data = try await withTaskCancellationHandler(
                    operation: { try await operation.run() },
                    onCancel: { operation.cancel() }
                )
                try Task.checkCancellation()
                return data
            } catch {
                if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                    throw CancellationError()
                }
                if let pooledTransport, (error as? URLError)?.code == .networkConnectionLost {
                    pool?.invalidate(pooledTransport)
                }
                guard attempt < delays.count, Self.isTransientError(error) else { throw error }
                let delay = delays[attempt]
                attempt += 1
                try await Task.sleep(nanoseconds: delay)
            }
        }
    }

    private static func isTransientError(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            return urlError.code == .timedOut || urlError.code == .networkConnectionLost
        }
        if case let NetworkMediaError.http(code) = error {
            return code == 429 || code == 502 || code == 503 || code == 504
        }
        return false
    }
}

struct DAVCertificateAnchor: Sendable {
    private let host: String
    private let port: Int
    fileprivate let data: Data

    init?(_ url: URL?) {
        guard let url, url.scheme?.lowercased() == "https", let host = url.host,
              let data = NetworkMediaTLSAnchorRegistry.anchor(for: url) else { return nil }
        self.host = host
        port = url.port ?? 443
        self.data = data
    }

    func credential(for space: URLProtectionSpace) -> URLCredential? {
        #if canImport(Security)
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              space.host.caseInsensitiveCompare(host) == .orderedSame, space.port == port,
              let trust = space.serverTrust,
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              let leaf = chain.first, (SecCertificateCopyData(leaf) as Data) == data,
              SecTrustSetPolicies(trust, SecPolicyCreateSSL(true, host as CFString)) == errSecSuccess,
              SecTrustSetAnchorCertificates(trust, [leaf] as CFArray) == errSecSuccess,
              SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess,
              SecTrustEvaluateWithError(trust, nil) else { return nil }
        return URLCredential(trust: trust)
        #else
        return nil
        #endif
    }
}

private final class DAVPlaybackTrustDelegate: NSObject, URLSessionDelegate {
    let anchor: DAVCertificateAnchor

    init(anchor: DAVCertificateAnchor) {
        self.anchor = anchor
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        let credential = anchor.credential(for: challenge.protectionSpace)
        completionHandler(credential == nil ? .cancelAuthenticationChallenge : .useCredential, credential)
    }
}

/// Scoped HTTP/TLS connection pool for one `WebDAVClient`, keyed by endpoint,
/// pinned TLS leaf certificate, and credentials.
final class DAVSessionPool: @unchecked Sendable {
    private struct Key: Equatable {
        let scheme: String
        let host: String
        let port: Int
        let anchorData: Data?
        let username: String?
        let password: String?
    }

    private let lock = NSLock()
    private var entry: (key: Key, transport: DAVPlaybackTransport)?

    func transport(for url: URL?, credential: WebDAVCredential?) -> DAVPlaybackTransport? {
        guard let url, let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased() else {
            return nil
        }
        let port = url.port ?? (scheme == "https" ? 443 : 80)
        let anchor = DAVCertificateAnchor(url)
        let key = Key(
            scheme: scheme,
            host: host,
            port: port,
            anchorData: anchor?.data,
            username: credential?.username,
            password: credential?.password
        )
        lock.lock()
        defer { lock.unlock() }
        if let entry, entry.key == key {
            return entry.transport
        }
        let created = DAVPlaybackTransport(certificateAnchor: anchor, timeoutIntervalForResource: 45, timeoutIntervalForRequest: 30)
        entry = (key, created)
        return created
    }

    func invalidate(_ transport: DAVPlaybackTransport) {
        lock.lock()
        defer { lock.unlock() }
        if entry?.transport === transport { entry = nil }
    }
}

/// One playback or scan's connection pool. Reusing it avoids a TCP handshake and an authentication
/// round trip per window/directory, which dominated reads over a slow route. It dies with its owner.
final class DAVPlaybackTransport: @unchecked Sendable {
    let session: URLSession
    let certificateAnchor: DAVCertificateAnchor?
    private let lock = NSLock()
    private var basicDirectories = Set<String>()
    private var authGeneration = UUID()
    init(certificateAnchor: DAVCertificateAnchor? = nil, timeoutIntervalForResource: TimeInterval = 25, timeoutIntervalForRequest: TimeInterval? = nil) {
        self.certificateAnchor = certificateAnchor
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = timeoutIntervalForResource
        if let timeoutIntervalForRequest {
            config.timeoutIntervalForRequest = timeoutIntervalForRequest
        }
        config.httpMaximumConnectionsPerHost = 6
        config.httpCookieStorage = nil; config.urlCredentialStorage = nil; config.urlCache = nil
        session = URLSession(configuration: config,
                             delegate: certificateAnchor.map(DAVPlaybackTrustDelegate.init), delegateQueue: nil)
    }
    deinit { session.invalidateAndCancel() }
    /// A successful challenge authorizes Basic reuse in this directory. A later
    /// rejection invalidates in-flight observations from the previous generation.
    func basicAuthorization(for directory: String) -> (sendUpFront: Bool, generation: UUID) {
        lock.lock()
        defer { lock.unlock() }
        return (basicDirectories.contains(directory), authGeneration)
    }

    func confirmBasic(for directory: String, generation: UUID) {
        lock.lock()
        defer { lock.unlock() }
        guard generation == authGeneration else { return }
        if basicDirectories.count >= 512 { basicDirectories.removeAll(keepingCapacity: true) }
        basicDirectories.insert(directory)
    }

    func rejectBasic(for directory: String) {
        lock.lock()
        defer { lock.unlock() }
        basicDirectories.remove(directory)
        authGeneration = UUID()
    }
}

final class DAVRequestOperation: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    let request: URLRequest
    let credential: WebDAVCredential?
    private let transport: DAVPlaybackTransport?
    private let authenticationPath: AuthenticationRequestBudget.Path?
    private let authenticationBudget = AuthenticationRequestBudget.current
    private var authenticationTicket: AuthenticationRequestBudget.Ticket?
    let limit: Int
    let status: Int
    let allowsSelfSignedCertificates: Bool
    let certificateAnchor: DAVCertificateAnchor?
    let validateResponse: (@Sendable (HTTPURLResponse) throws -> Void)?
    let exactBodyLength: Int?
    private let lock = NSLock()
    private var cancelled = false
    private var suppliedCredential = false
    private var usedBasicChallenge = false
    private var sentUpFrontAuth = false
    private var authGeneration: UUID?
    private var authDirectory: String {
        let path = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.percentEncodedPath } ?? ""
        guard let slash = path.lastIndex(of: "/") else { return "/" }
        return String(path[...slash])
    }

    private func rejectBasic() {
        transport?.rejectBasic(for: authDirectory)
    }
    private var continuation: CheckedContinuation<Data, Error>?
    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var buffer = Data()
    private var failure: Error?
    private var chunkContinuation: AsyncStream<Data>.Continuation?
    private var streamReceivedBytes = 0
    private var streamDeliveredBytes = 0
    private var streamSuspended = false
    private var terminalError: Error?
    init(request: URLRequest, credential: WebDAVCredential?, limit: Int = 4 * 1024 * 1024, status: Int = 207, allowsSelfSignedCertificates: Bool = false,
         certificateAnchor: DAVCertificateAnchor? = nil,
         exactBodyLength: Int? = nil, transport: DAVPlaybackTransport? = nil,
         authenticationPath: AuthenticationRequestBudget.Path? = nil, validateResponse: (@Sendable (HTTPURLResponse) throws -> Void)? = nil) {
        self.transport = transport
        self.authenticationPath = authenticationPath
        self.certificateAnchor = certificateAnchor ?? transport?.certificateAnchor
        self.request = request; self.credential = credential; self.limit = limit; self.status = status; self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.exactBodyLength = exactBodyLength; self.validateResponse = validateResponse
    }
    /// Builds the data task for the pooled or standalone session. Call with
    /// `lock` held; resume the returned task after unlocking.
    private func makeTaskLocked() -> URLSessionDataTask {
        if let transport {
            var shared = request
            let authorization = transport.basicAuthorization(for: authDirectory)
            authGeneration = authorization.generation
            if authorization.sendUpFront, let credential {
                sentUpFrontAuth = true
                shared.setValue("Basic " + Data((credential.username + ":" + credential.password).utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
            }
            let task = transport.session.dataTask(with: shared); task.delegate = self; self.task = task
            return task
        }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 25
        config.httpCookieStorage = nil; config.urlCredentialStorage = nil; config.urlCache = nil
        let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        self.session = session
        let task = session.dataTask(with: request); self.task = task
        return task
    }
    private func acquireAuthenticationTicket() async throws -> AuthenticationRequestBudget.Ticket? {
        guard let authenticationPath else { return nil }
        return try await authenticationBudget.acquire(authenticationPath)
    }

    // URLSession calls response and completion on a serial delegate queue.
    // Release on headers so overlapping media bodies keep flowing.
    private func finishAuthentication(_ rejection: AuthenticationRequestBudget.Rejection? = nil) {
        guard let ticket = authenticationTicket else { return }
        authenticationTicket = nil
        authenticationBudget.complete(ticket, rejection: rejection)
    }

    func run() async throws -> Data {
        let ticket = try await acquireAuthenticationTicket()
        return try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            if cancelled || Task.isCancelled {
                lock.unlock()
                if let ticket { authenticationBudget.complete(ticket) }
                continuation.resume(throwing: CancellationError())
                return
            }
            authenticationTicket = ticket
            self.continuation = continuation
            let task = makeTaskLocked()
            lock.unlock(); task.resume()
        }
    }
    /// Streams each received chunk to `onChunk` as it arrives instead of
    /// buffering the whole bounded body until completion, so a downstream
    /// proxy can emit its response head and first bytes immediately. The
    /// same status, redirect, auth, limit and exact-length validation as
    /// `run()` applies before success is reported. Returns the delivered
    /// byte count. A throwing `onChunk` cancels the data task at once.
    func runStreaming(onChunk: (Data) async throws -> Void) async throws -> Int {
        let ticket = try await acquireAuthenticationTicket()
        let stream = AsyncStream<Data> { continuation in
            lock.lock()
            if cancelled || Task.isCancelled {
                cancelled = true
                lock.unlock()
                if let ticket { authenticationBudget.complete(ticket) }
                continuation.finish()
                return
            }
            authenticationTicket = ticket
            chunkContinuation = continuation
            let task = makeTaskLocked()
            lock.unlock()
            task.resume()
        }
        var delivered = 0
        do {
            for await chunk in stream {
                try await onChunk(chunk)
                delivered += chunk.count
                noteStreamDelivered(chunk.count)
            }
        } catch {
            cancel()
            throw error
        }
        let (wasCancelled, terminal, received) = streamTerminalState()
        if wasCancelled { throw CancellationError() }
        if let terminal {
            if certificateAnchor != nil, (terminal as? URLError)?.code == .cancelled {
                throw URLError(.serverCertificateUntrusted)
            }
            throw terminal
        }
        if let exactBodyLength, received != exactBodyLength {
            throw NetworkMediaPlaybackError.invalidRangeResponse
        }
        if usedBasicChallenge, let authGeneration {
            transport?.confirmBasic(for: authDirectory, generation: authGeneration)
        }
        return delivered
    }
    private func streamTerminalState() -> (cancelled: Bool, terminal: Error?, received: Int) {
        lock.lock(); defer { lock.unlock() }
        return (cancelled, terminalError, streamReceivedBytes)
    }
    private func noteStreamDelivered(_ count: Int) {
        lock.lock()
        streamDeliveredBytes += count
        let shouldResume = streamSuspended && streamReceivedBytes - streamDeliveredBytes < 256 * 1024
        if shouldResume { streamSuspended = false }
        let task = task
        lock.unlock()
        if shouldResume { task?.resume() }
    }
    func cancel() { lock.lock(); cancelled = true; let task = task; lock.unlock(); task?.cancel() }
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let response = response as? HTTPURLResponse else { failure = NetworkMediaError.invalidResponse; completionHandler(.cancel); return }
        guard response.statusCode == status else {
            if response.statusCode == 401 {
                rejectBasic()
                let challengeOnly = credential == nil && response.value(forHTTPHeaderField: "WWW-Authenticate") != nil
                finishAuthentication(challengeOnly ? nil : .webDAVUnauthorized)
            } else {
                finishAuthentication()
            }
            if failure == nil { failure = (300..<400).contains(response.statusCode) ? NetworkMediaError.redirect : NetworkMediaError.http(response.statusCode) }
            completionHandler(.cancel); return
        }
        finishAuthentication()
        do { try validateResponse?(response) }
        catch { failure = error; completionHandler(.cancel); return }
        guard response.expectedContentLength <= Int64(limit) else { failure = NetworkMediaError.responseTooLarge; completionHandler(.cancel); return }
        completionHandler(.allow)
    }
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        if let chunkContinuation {
            streamReceivedBytes += data.count
            if streamReceivedBytes > limit {
                if failure == nil { failure = NetworkMediaError.responseTooLarge }
                lock.unlock()
                dataTask.cancel()
                return
            }
            // Bound in-flight bytes while the consumer is busy downstream;
            // the window itself is already capped by `limit`.
            let shouldSuspend = streamReceivedBytes - streamDeliveredBytes > 1024 * 1024 && !streamSuspended
            if shouldSuspend { streamSuspended = true }
            lock.unlock()
            chunkContinuation.yield(data)
            if shouldSuspend { dataTask.suspend() }
            return
        }
        lock.unlock()
        guard buffer.count + data.count <= limit else { failure = NetworkMediaError.responseTooLarge; dataTask.cancel(); return }
        buffer.append(data)
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        failure = NetworkMediaError.redirect; completionHandler(nil)
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        guard let url = request.url else { completionHandler(.cancelAuthenticationChallenge, nil); return }
        if [NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest].contains(space.authenticationMethod) {
            if sentUpFrontAuth { rejectBasic() }
            guard challenge.previousFailureCount == 0,
                  !sentUpFrontAuth, !suppliedCredential,
                  space.host.lowercased() == url.host?.lowercased(),
                  space.port == (url.port ?? (url.scheme?.lowercased() == "https" ? 443 : 80)), let credential else {
                // Foundation reports a cancelled challenge as a URL error on some
                // OS versions. Preserve the server's authentication failure instead.
                if failure == nil { failure = NetworkMediaError.http(401) }
                finishAuthentication(sentUpFrontAuth || suppliedCredential ? .webDAVUnauthorized : nil)
                completionHandler(.cancelAuthenticationChallenge, nil); return
            }
            if let cooldown = authenticationBudget.cooldown, authenticationTicket != nil {
                failure = cooldown
                finishAuthentication()
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            suppliedCredential = true
            if space.authenticationMethod == NSURLAuthenticationMethodHTTPBasic { usedBasicChallenge = true }
            completionHandler(.useCredential, URLCredential(user: credential.username, password: credential.password, persistence: .none))
        } else {
            handleTrustChallenge(challenge, completionHandler: completionHandler)
        }
    }
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        handleTrustChallenge(challenge, completionHandler: completionHandler)
    }
    private func handleTrustChallenge(_ challenge: URLAuthenticationChallenge,
                                      completionHandler: (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        if space.authenticationMethod == NSURLAuthenticationMethodServerTrust {
            if let certificateAnchor {
                let credential = certificateAnchor.credential(for: space)
                completionHandler(credential == nil ? .cancelAuthenticationChallenge : .useCredential, credential)
                return
            }
            #if canImport(Security)
            if allowsSelfSignedCertificates, let url = request.url,
               space.host.lowercased() == url.host?.lowercased(), space.port == (url.port ?? 443), let trust = space.serverTrust {
                completionHandler(.useCredential, URLCredential(trust: trust))
                return
            }
            #endif
        }
        completionHandler(.performDefaultHandling, nil)
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        finishAuthentication()
        lock.lock(); let continuation = continuation; self.continuation = nil
        let chunkContinuation = chunkContinuation; self.chunkContinuation = nil
        if chunkContinuation != nil { terminalError = failure ?? error }
        let wasCancelled = cancelled; self.task = nil; self.session = nil; lock.unlock()
        chunkContinuation?.finish()
        if transport == nil { session.invalidateAndCancel() }
        if wasCancelled { continuation?.resume(throwing: CancellationError()) }
        else if let error = failure ?? error {
            // Foundation can report a rejected trust challenge as -999. Only
            // cancelling this operation should turn that pinned failure into user cancellation.
            if certificateAnchor != nil, (error as? URLError)?.code == .cancelled {
                continuation?.resume(throwing: URLError(.serverCertificateUntrusted))
            } else {
                continuation?.resume(throwing: error)
            }
        }
        else if let exactBodyLength, buffer.count != exactBodyLength { continuation?.resume(throwing: NetworkMediaPlaybackError.invalidRangeResponse) }
        else {
            if usedBasicChallenge, let authGeneration {
                transport?.confirmBasic(for: authDirectory, generation: authGeneration)
            }
            continuation?.resume(returning: buffer)
        }
    }
}

enum DAVListingParser {
    static func parse(_ data: Data, scope: WebDAVScope, requested: DAVPath) throws -> [RemoteMediaEntry] {
        guard data.count <= 4 * 1024 * 1024, let text = String(data: data, encoding: .utf8),
              !text.uppercased().contains("<!DOCTYPE"), !text.uppercased().contains("<!ENTITY") else { throw NetworkMediaError.invalidResponse }
        let delegate = ListingDelegate()
        let parser = XMLParser(data: data); parser.shouldProcessNamespaces = true; parser.shouldResolveExternalEntities = false; parser.delegate = delegate
        guard parser.parse(), delegate.validRoot, !delegate.failed else { throw NetworkMediaError.invalidResponse }
        var result: [RemoteMediaEntry] = [], keys = Set<String>(), sawSelf = false
        for response in delegate.responses {
            guard let href = response.href, !response.badStatus, let directory = response.directory else { throw NetworkMediaError.incompleteListing }
            let path = try scope.resolve(href: href, requested: requested)
            guard keys.insert(path.key).inserted else { throw NetworkMediaError.invalidResponse }
            if path == requested { guard directory else { throw NetworkMediaError.incompleteListing }; sawSelf = true; continue }
            result.append(RemoteMediaEntry(path: path, isDirectory: directory, size: response.size, modified: response.modified, etag: response.etag))
        }
        guard sawSelf else { throw NetworkMediaError.incompleteListing }
        return result.sorted { $0.isDirectory != $1.isDirectory ? $0.isDirectory : $0.path.name.localizedStandardCompare($1.path.name) == .orderedAscending }
    }
}

private final class ListingDelegate: NSObject, XMLParserDelegate {
    struct Response { var href: String?; var directory: Bool?; var size: Int64?; var modified: String?; var etag: String?; var badStatus = false }
    var responses: [Response] = []
    var validRoot = false, failed = false
    private var stack: [String] = [], texts: [String] = []
    private var response: Response?
    private var properties: [String: String] = [:]
    private var propertyStatus: Int?, responseStatus: Int?
    private var isCollection = false, hasType = false
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
        let key = namespaceURI == "DAV:" ? name : "foreign"
        if stack.isEmpty { validRoot = key == "multistatus" }
        stack.append(key); texts.append("")
        if stack.count > 64 || responses.count >= 20_000 { failed = true; parser.abortParsing(); return }
        if key == "response", stack.count == 2 { response = Response(); responseStatus = nil }
        if key == "propstat" { properties = [:]; propertyStatus = nil; isCollection = false; hasType = false }
        if key == "resourcetype", stack.suffix(3) == ["propstat", "prop", "resourcetype"] { hasType = true }
        if key == "collection", stack.suffix(2) == ["resourcetype", "collection"] { isCollection = true }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard !texts.isEmpty else { return }
        texts[texts.count - 1] += string
        if texts[texts.count - 1].utf8.count > 65_536 { failed = true; parser.abortParsing() }
    }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard let key = stack.last, let text = texts.last?.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        let parent = stack.dropLast().last
        if key == "href", parent == "response" { response?.href = text }
        if key == "status" {
            let status = text.split(separator: " ").dropFirst().first.flatMap { Int($0) }
            if parent == "propstat" { propertyStatus = status } else if parent == "response" { responseStatus = status }
        }
        if parent == "prop", key != "foreign" { properties[key] = text }
        if key == "propstat", propertyStatus == 200 {
            if hasType { response?.directory = isCollection }
            if let size = properties["getcontentlength"].flatMap(Int64.init), size >= 0 { response?.size = size }
            if let modified = properties["getlastmodified"] { response?.modified = modified }
            if let etag = properties["getetag"] { response?.etag = etag }
        }
        if key == "response", stack.count == 2, var item = response {
            item.badStatus = responseStatus.map { !(200..<300).contains($0) } ?? false
            responses.append(item); response = nil
        }
        stack.removeLast(); texts.removeLast()
    }
}
