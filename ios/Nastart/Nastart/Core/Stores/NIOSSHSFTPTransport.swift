import Foundation
import CryptoKit
import NetworkMedia
import NIOCore
import NIOPosix
import NIOSSH

/// Persistent Trust-On-First-Use (TOFU) pin store for SFTP server SSH host keys.
final class SFTPHostKeyStore: @unchecked Sendable {
    static let shared = SFTPHostKeyStore()

    private let service: String
    private let account: String
    private let lock = NSLock()

    init(
        service: String = (Bundle.main.bundleIdentifier ?? "com.nastart.app") + ".sftp-host-keys",
        account: String = "trusted-sftp-hosts"
    ) {
        self.service = service
        self.account = account
    }

    func trustedHostKey(for endpoint: SFTPEndpoint) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return loadMap()[key(for: endpoint)]
    }

    func saveTrustedHostKey(_ openSSHKey: String, for endpoint: SFTPEndpoint) throws {
        lock.lock()
        defer { lock.unlock() }
        var map = loadMap()
        map[key(for: endpoint)] = openSSHKey
        guard saveMap(map) else {
            throw SFTPError.hostKeyProbeFailed
        }
    }

    func clear(for endpoint: SFTPEndpoint) {
        lock.lock()
        defer { lock.unlock() }
        var map = loadMap()
        map.removeValue(forKey: key(for: endpoint))
        _ = saveMap(map)
    }

    private func key(for endpoint: SFTPEndpoint) -> String {
        "\(endpoint.host.lowercased()):\(endpoint.port)"
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    private func loadMap() -> [String: String] {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func saveMap(_ map: [String: String]) -> Bool {
        guard let data = try? JSONEncoder().encode(map) else { return false }
        let query = baseQuery()
        let status = SecItemCopyMatching(query as CFDictionary, nil)
        if status == errSecSuccess {
            return SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary) == errSecSuccess
        }
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }
}

/// Real `NIOSSH` transport implementing read-only SFTP subsystem channels with strict TOFU host-key pinning.
enum NIOSSHSFTPTransport {
    static func fingerprint(for openSSHKey: String) -> String {
        let parts = openSSHKey.split(separator: " ", omittingEmptySubsequences: true)
        let keyData = parts.count > 1 ? Data(base64Encoded: String(parts[1])) : nil
        let digest = SHA256.hash(data: keyData ?? Data(openSSHKey.utf8))
        return "SHA256:" + Data(digest).base64EncodedString().trimmingCharacters(in: CharacterSet(charactersIn: "="))
    }

    static func openSubsystem(
        endpoint: SFTPEndpoint,
        username: String?,
        password: String?,
        trustedOpenSSHKey: String?
    ) async throws -> any SFTPSubsystemStream {
        // Without a trusted pin, inspect only the server's public host key BEFORE sending any password.
        guard let trustedOpenSSHKey else {
            let identity = try await probeHostKey(endpoint: endpoint)
            throw SFTPError.hostKeyUntrusted(fingerprint: identity.fingerprint, openSSHKey: identity.openSSHKey)
        }
        return try await connectPinnedSubsystem(
            endpoint: endpoint,
            username: username,
            password: password,
            trustedOpenSSHKey: trustedOpenSSHKey
        )
    }

    static func probeHostKey(endpoint: SFTPEndpoint) async throws -> (fingerprint: String, openSSHKey: String) {
        try await Task.detached(priority: .userInitiated) {
            let group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
            defer { try? group.syncShutdownGracefully() }

            let serverDelegate = SFTPProbeHostKeyDelegate()
            let bootstrap = ClientBootstrap(group: group)
                .channelInitializer { channel in
                    channel.eventLoop.makeCompletedFuture {
                        let sync = channel.pipeline.syncOperations
                        try sync.addHandler(
                            NIOSSHHandler(
                                role: .client(
                                    .init(
                                        userAuthDelegate: SFTPRejectAuthDelegate(),
                                        serverAuthDelegate: serverDelegate
                                    )
                                ),
                                allocator: channel.allocator,
                                inboundChildChannelInitializer: nil
                            )
                        )
                        try sync.addHandler(SFTPErrorCloseHandler())
                    }
                }
                .connectTimeout(.seconds(10))
                .channelOption(ChannelOptions.socket(SocketOptionLevel(IPPROTO_TCP), TCP_NODELAY), value: 1)

            let channel: Channel
            do {
                channel = try bootstrap.connect(host: endpoint.host, port: endpoint.port).wait()
            } catch {
                throw SFTPError.unreachable
            }
            let timeout = channel.eventLoop.scheduleTask(in: .seconds(10)) {
                channel.close(promise: nil)
            }
            _ = try? channel.closeFuture.wait()
            timeout.cancel()
            guard let captured = serverDelegate.captured else {
                throw SFTPError.hostKeyProbeFailed
            }
            return captured
        }.value
    }

    private static func connectPinnedSubsystem(
        endpoint: SFTPEndpoint,
        username: String?,
        password: String?,
        trustedOpenSSHKey: String
    ) async throws -> any SFTPSubsystemStream {
        guard let username, !username.isEmpty else {
            throw SFTPError.authenticationFailed
        }
        let password = password ?? ""
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
                let box = SFTPHandlerBox()
                let serverDelegate = SFTPPinnedHostKeyDelegate(expectedOpenSSHKey: trustedOpenSSHKey)
                let userDelegate = SFTPPasswordAuthDelegate(username: username, password: password)
                let authPromise = group.next().makePromise(of: Void.self)

                let bootstrap = ClientBootstrap(group: group)
                    .channelInitializer { channel in
                        channel.eventLoop.makeCompletedFuture {
                            let sync = channel.pipeline.syncOperations
                            let sshHandler = NIOSSHHandler(
                                role: .client(
                                    .init(
                                        userAuthDelegate: userDelegate,
                                        serverAuthDelegate: serverDelegate
                                    )
                                ),
                                allocator: channel.allocator,
                                inboundChildChannelInitializer: nil
                            )
                            box.store(sshHandler)
                            try sync.addHandler(sshHandler)
                            try sync.addHandler(SFTPAuthObserverHandler(
                                authPromise: authPromise,
                                hostKeyFailure: { serverDelegate.mismatchedFingerprint },
                                authRejected: { userDelegate.rejected }
                            ))
                        }
                    }
                    .connectTimeout(.seconds(10))
                    .channelOption(ChannelOptions.socket(SocketOptionLevel(IPPROTO_TCP), TCP_NODELAY), value: 1)

                let parentChannel: Channel
                do {
                    parentChannel = try bootstrap.connect(host: endpoint.host, port: endpoint.port).wait()
                } catch {
                    try? group.syncShutdownGracefully()
                    continuation.resume(throwing: SFTPError.unreachable)
                    return
                }

                let authTimeout = parentChannel.eventLoop.scheduleTask(in: .seconds(15)) {
                    authPromise.fail(SFTPError.timeout)
                    parentChannel.close(promise: nil)
                }

                do {
                    try authPromise.futureResult.wait()
                    authTimeout.cancel()
                } catch {
                    authTimeout.cancel()
                    try? parentChannel.close().wait()
                    try? group.syncShutdownGracefully()
                    if let mismatched = serverDelegate.mismatchedFingerprint {
                        continuation.resume(throwing: SFTPError.hostKeyChanged(fingerprint: mismatched))
                    } else if let sftpError = error as? SFTPError {
                        continuation.resume(throwing: sftpError)
                    } else if userDelegate.rejected {
                        continuation.resume(throwing: SFTPError.authenticationFailed)
                    } else {
                        continuation.resume(throwing: SFTPError.authenticationFailed)
                    }
                    return
                }

                let subsystemReady = parentChannel.eventLoop.makePromise(of: SFTPNIOChannelStream.self)
                let streamBuffer = SFTPNIOChannelStream(group: group, parentChannel: parentChannel)
                parentChannel.eventLoop.execute {
                    guard let sshHandler = box.load() else {
                        subsystemReady.fail(SFTPError.unreachable)
                        return
                    }
                    let childPromise = parentChannel.eventLoop.makePromise(of: Channel.self)
                    sshHandler.createChannel(childPromise) { childChannel, channelType in
                        guard channelType == .session else {
                            return childChannel.eventLoop.makeFailedFuture(SFTPError.unsupportedProtocol)
                        }
                        return childChannel.eventLoop.makeCompletedFuture {
                            let sync = childChannel.pipeline.syncOperations
                            try sync.addHandler(SFTPSubsystemChildHandler(stream: streamBuffer, readyPromise: subsystemReady))
                        }
                    }
                    childPromise.futureResult.whenFailure { err in
                        subsystemReady.fail(err)
                    }
                }

                let subsystemTimeout = parentChannel.eventLoop.scheduleTask(in: .seconds(10)) {
                    subsystemReady.fail(SFTPError.timeout)
                }
                do {
                    let readyStream = try subsystemReady.futureResult.wait()
                    subsystemTimeout.cancel()
                    continuation.resume(returning: readyStream)
                } catch {
                    subsystemTimeout.cancel()
                    Task { await streamBuffer.close() }
                    continuation.resume(throwing: (error as? SFTPError) ?? .unsupportedProtocol)
                }
            }
        }
    }
}

private final class SFTPProbeHostKeyDelegate: NIOSSHClientServerAuthenticationDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var identity: (fingerprint: String, openSSHKey: String)?

    var captured: (fingerprint: String, openSSHKey: String)? {
        lock.lock()
        defer { lock.unlock() }
        return identity
    }

    func validateHostKey(hostKey: NIOSSHPublicKey, validationCompletePromise: EventLoopPromise<Void>) {
        let openSSHKey = String(openSSHPublicKey: hostKey)
        let fp = NIOSSHSFTPTransport.fingerprint(for: openSSHKey)
        lock.lock()
        identity = (fp, openSSHKey)
        lock.unlock()
        validationCompletePromise.fail(SFTPProbeStopError())
    }
}

private struct SFTPProbeStopError: Error {}

private final class SFTPPinnedHostKeyDelegate: NIOSSHClientServerAuthenticationDelegate, @unchecked Sendable {
    private let expectedOpenSSHKey: String
    private let lock = NSLock()
    private var mismatch: String?

    init(expectedOpenSSHKey: String) {
        self.expectedOpenSSHKey = expectedOpenSSHKey
    }

    var mismatchedFingerprint: String? {
        lock.lock()
        defer { lock.unlock() }
        return mismatch
    }

    func validateHostKey(hostKey: NIOSSHPublicKey, validationCompletePromise: EventLoopPromise<Void>) {
        let actual = String(openSSHPublicKey: hostKey)
        guard actual == expectedOpenSSHKey else {
            let fp = NIOSSHSFTPTransport.fingerprint(for: actual)
            lock.lock()
            mismatch = fp
            lock.unlock()
            validationCompletePromise.fail(SFTPError.hostKeyChanged(fingerprint: fp))
            return
        }
        validationCompletePromise.succeed(())
    }
}

private final class SFTPRejectAuthDelegate: NIOSSHClientUserAuthenticationDelegate, @unchecked Sendable {
    func nextAuthenticationType(
        availableMethods: NIOSSHAvailableUserAuthenticationMethods,
        nextChallengePromise: EventLoopPromise<NIOSSHUserAuthenticationOffer?>
    ) {
        nextChallengePromise.fail(SFTPProbeStopError())
    }
}

private final class SFTPPasswordAuthDelegate: NIOSSHClientUserAuthenticationDelegate, @unchecked Sendable {
    private let username: String
    private let password: String
    private let lock = NSLock()
    private var attempted = false
    private var authRejected = false

    init(username: String, password: String) {
        self.username = username
        self.password = password
    }

    var rejected: Bool {
        lock.lock()
        defer { lock.unlock() }
        return authRejected
    }

    func nextAuthenticationType(
        availableMethods: NIOSSHAvailableUserAuthenticationMethods,
        nextChallengePromise: EventLoopPromise<NIOSSHUserAuthenticationOffer?>
    ) {
        lock.lock()
        defer { lock.unlock() }
        guard availableMethods.contains(.password) else {
            authRejected = true
            nextChallengePromise.fail(SFTPError.authenticationFailed)
            return
        }
        guard !attempted else {
            authRejected = true
            nextChallengePromise.fail(SFTPError.authenticationFailed)
            return
        }
        attempted = true
        nextChallengePromise.succeed(
            NIOSSHUserAuthenticationOffer(
                username: username,
                serviceName: "",
                offer: .password(.init(password: password))
            )
        )
    }
}

private final class SFTPHandlerBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: NIOSSHHandler?

    func store(_ handler: NIOSSHHandler) {
        lock.lock()
        value = handler
        lock.unlock()
    }

    func load() -> NIOSSHHandler? {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}

private final class SFTPErrorCloseHandler: ChannelInboundHandler, @unchecked Sendable {
    typealias InboundIn = Any

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        context.close(promise: nil)
    }
}

private final class SFTPAuthObserverHandler: ChannelInboundHandler, @unchecked Sendable {
    typealias InboundIn = Any

    private var authPromise: EventLoopPromise<Void>?
    private let hostKeyFailure: @Sendable () -> String?
    private let authRejected: @Sendable () -> Bool

    init(
        authPromise: EventLoopPromise<Void>,
        hostKeyFailure: @escaping @Sendable () -> String?,
        authRejected: @escaping @Sendable () -> Bool
    ) {
        self.authPromise = authPromise
        self.hostKeyFailure = hostKeyFailure
        self.authRejected = authRejected
    }

    func userInboundEventTriggered(context: ChannelHandlerContext, event: Any) {
        if event is UserAuthSuccessEvent {
            authPromise?.succeed(())
            authPromise = nil
        } else {
            context.fireUserInboundEventTriggered(event)
        }
    }

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        failAuth(error)
        context.close(promise: nil)
    }

    func channelInactive(context: ChannelHandlerContext) {
        failAuth(SFTPError.authenticationFailed)
        context.fireChannelInactive()
    }

    private func failAuth(_ fallback: Error) {
        guard let promise = authPromise else { return }
        authPromise = nil
        if let fp = hostKeyFailure() {
            promise.fail(SFTPError.hostKeyChanged(fingerprint: fp))
        } else if authRejected() {
            promise.fail(SFTPError.authenticationFailed)
        } else if let sftpError = fallback as? SFTPError {
            promise.fail(sftpError)
        } else {
            promise.fail(SFTPError.unreachable)
        }
    }
}

private final class SFTPNIOChannelStream: SFTPSubsystemStream, @unchecked Sendable {
    private let group: MultiThreadedEventLoopGroup
    private let parentChannel: Channel
    private let lock = NSLock()
    private var childChannel: Channel?
    private var chunks: [Data] = []
    private var waiters: [(id: UUID, continuation: CheckedContinuation<Data?, Error>)] = []
    private var terminatedError: Error?
    private var closed = false

    init(group: MultiThreadedEventLoopGroup, parentChannel: Channel) {
        self.group = group
        self.parentChannel = parentChannel
    }

    func attachChild(_ channel: Channel) {
        lock.lock()
        childChannel = channel
        lock.unlock()
    }

    func pushInbound(_ data: Data) {
        guard !data.isEmpty else { return }
        lock.lock()
        if !waiters.isEmpty {
            let waiter = waiters.removeFirst()
            lock.unlock()
            waiter.continuation.resume(returning: data)
        } else {
            chunks.append(data)
            lock.unlock()
        }
    }

    func finishInbound(error: Error? = nil) {
        lock.lock()
        if let error, terminatedError == nil {
            terminatedError = error
        }
        closed = true
        let pending = waiters
        waiters.removeAll()
        lock.unlock()
        for waiter in pending {
            if let error {
                waiter.continuation.resume(throwing: error)
            } else {
                waiter.continuation.resume(returning: nil)
            }
        }
    }

    func write(_ data: Data) async throws {
        lock.lock()
        let channel = childChannel
        let isClosed = closed
        lock.unlock()
        guard let channel, !isClosed else { throw SFTPError.unreachable }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            channel.eventLoop.execute {
                var buffer = channel.allocator.buffer(capacity: data.count)
                buffer.writeBytes(data)
                let frame = SSHChannelData(type: .channel, data: .byteBuffer(buffer))
                channel.writeAndFlush(frame).whenComplete { result in
                    switch result {
                    case .success: continuation.resume()
                    case .failure(let error): continuation.resume(throwing: error)
                    }
                }
            }
        }
    }

    func readChunk() async throws -> Data? {
        try Task.checkCancellation()
        let waiterID = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                if Task.isCancelled {
                    lock.unlock()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                if !chunks.isEmpty {
                    let first = chunks.removeFirst()
                    lock.unlock()
                    continuation.resume(returning: first)
                    return
                }
                if let terminatedError {
                    lock.unlock()
                    continuation.resume(throwing: terminatedError)
                    return
                }
                if closed {
                    lock.unlock()
                    continuation.resume(returning: nil)
                    return
                }
                waiters.append((waiterID, continuation))
                lock.unlock()
            }
        } onCancel: {
            cancelWaiter(id: waiterID)
        }
    }

    private func cancelWaiter(id: UUID) {
        lock.lock()
        let index = waiters.firstIndex { $0.id == id }
        let removed = index.map { waiters.remove(at: $0) }
        lock.unlock()
        removed?.continuation.resume(throwing: CancellationError())
        Task { await self.close() }
    }

    func close() async {
        lock.lock()
        if closed && childChannel == nil {
            lock.unlock()
            return
        }
        closed = true
        let child = childChannel
        childChannel = nil
        let pending = waiters
        waiters.removeAll()
        lock.unlock()
        for waiter in pending {
            waiter.continuation.resume(returning: nil)
        }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            DispatchQueue.global(qos: .utility).async {
                if let child { try? child.close().wait() }
                try? self.parentChannel.close().wait()
                try? self.group.syncShutdownGracefully()
                done.resume()
            }
        }
    }
}

private final class SFTPSubsystemChildHandler: ChannelInboundHandler, @unchecked Sendable {
    typealias InboundIn = SSHChannelData
    typealias OutboundOut = SSHChannelData

    private let stream: SFTPNIOChannelStream
    private var readyPromise: EventLoopPromise<SFTPNIOChannelStream>?

    init(stream: SFTPNIOChannelStream, readyPromise: EventLoopPromise<SFTPNIOChannelStream>) {
        self.stream = stream
        self.readyPromise = readyPromise
    }

    func channelActive(context: ChannelHandlerContext) {
        stream.attachChild(context.channel)
        context.triggerUserOutboundEvent(
            SSHChannelRequestEvent.SubsystemRequest(subsystem: "sftp", wantReply: true),
            promise: nil
        )
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let channelData = unwrapInboundIn(data)
        guard channelData.type == .channel,
              case .byteBuffer(var buffer) = channelData.data,
              let bytes = buffer.readData(length: buffer.readableBytes) else {
            return
        }
        stream.pushInbound(bytes)
    }

    func userInboundEventTriggered(context: ChannelHandlerContext, event: Any) {
        if event is ChannelSuccessEvent {
            readyPromise?.succeed(stream)
            readyPromise = nil
        } else if event is ChannelFailureEvent {
            readyPromise?.fail(SFTPError.unsupportedProtocol)
            readyPromise = nil
            context.close(promise: nil)
        } else if case ChannelEvent.inputClosed = event {
            stream.finishInbound(error: nil)
        } else {
            context.fireUserInboundEventTriggered(event)
        }
    }

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        readyPromise?.fail(SFTPError.unreachable)
        readyPromise = nil
        stream.finishInbound(error: SFTPError.unreachable)
        context.close(promise: nil)
    }

    func channelInactive(context: ChannelHandlerContext) {
        readyPromise?.fail(SFTPError.unreachable)
        readyPromise = nil
        stream.finishInbound(error: nil)
        context.fireChannelInactive()
    }
}
