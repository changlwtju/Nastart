import CryptoKit
import Foundation
@testable import Nastart
@testable import NetworkMedia
import NIOCore
import NIOPosix
import NIOSSH
import XCTest

final class SFTPTransportTests: XCTestCase {
    func testHostKeyStoreSaveLoadAndClear() throws {
        let store = SFTPHostKeyStore(service: "com.nastart.test.sftp." + UUID().uuidString)
        let endpoint = SFTPEndpoint(host: "NAS.Example.Local", port: 2222)
        defer { store.clear(for: endpoint) }

        XCTAssertNil(store.trustedHostKey(for: endpoint))
        try store.saveTrustedHostKey("ssh-ed25519 AAAAKey1", for: endpoint)
        XCTAssertEqual(store.trustedHostKey(for: SFTPEndpoint(host: "nas.example.local", port: 2222)), "ssh-ed25519 AAAAKey1")
        try store.saveTrustedHostKey("ssh-ed25519 AAAAKey2", for: endpoint)
        XCTAssertEqual(store.trustedHostKey(for: endpoint), "ssh-ed25519 AAAAKey2")
        store.clear(for: endpoint)
        XCTAssertNil(store.trustedHostKey(for: endpoint))
    }

    func testFingerprintMatchesSHA256OfRawKeyBlob() {
        let raw = Data("ssh-ed25519-key-material".utf8)
        let encoded = "ssh-ed25519 " + raw.base64EncodedString()
        let expected = "SHA256:" + Data(SHA256.hash(data: raw)).base64EncodedString().trimmingCharacters(in: CharacterSet(charactersIn: "="))
        XCTAssertEqual(NIOSSHSFTPTransport.fingerprint(for: encoded), expected)
    }

    func testAppConfigurationRegistersSFTPAndTLSAnchorDefaults() {
        NastartApp.configureNetworkMediaTransports()
        XCTAssertTrue(SFTPTransportRegistry.isConfigured)
        XCTAssertNil(NetworkMediaTLSAnchorRegistry.anchor(for: URL(string: "ftpes://never-pinned.example/")!))
    }

    func testLiveNIOSSHTCPHandshakeEnforcesTOFUAndOpensSFTPSubsystem() async throws {
        let hostKey = NIOSSHPrivateKey(ed25519Key: Curve25519.Signing.PrivateKey())
        let expectedOpenSSHKey = String(openSSHPublicKey: hostKey.publicKey)
        let expectedFP = NIOSSHSFTPTransport.fingerprint(for: expectedOpenSSHKey)
        let authRecorder = AuthRecorder()

        let group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
        let serverChannel = try await ServerBootstrap(group: group)
            .serverChannelOption(ChannelOptions.backlog, value: 8)
            .childChannelInitializer { channel in
                channel.eventLoop.makeCompletedFuture {
                    let sync = channel.pipeline.syncOperations
                    try sync.addHandler(
                        NIOSSHHandler(
                            role: .server(
                                SSHServerConfiguration(
                                    hostKeys: [hostKey],
                                    userAuthDelegate: TestPasswordAuthDelegate(recorder: authRecorder)
                                )
                            ),
                            allocator: channel.allocator,
                            inboundChildChannelInitializer: { childChannel, channelType in
                                guard channelType == .session else {
                                    return childChannel.eventLoop.makeFailedFuture(SFTPError.unsupportedProtocol)
                                }
                                return childChannel.eventLoop.makeCompletedFuture {
                                    try childChannel.pipeline.syncOperations.addHandler(LoopbackSFTPServerHandler())
                                }
                            }
                        )
                    )
                }
            }
            .bind(host: "127.0.0.1", port: 0)
            .get()
        defer {
            try? serverChannel.close().wait()
            try? group.syncShutdownGracefully()
        }

        let port = try XCTUnwrap(serverChannel.localAddress?.port)
        let endpoint = SFTPEndpoint(host: "127.0.0.1", port: port)

        // 1. Untrusted server rejects BEFORE sending credentials.
        do {
            _ = try await NIOSSHSFTPTransport.openSubsystem(endpoint: endpoint, username: "tester", password: "ok-password", trustedOpenSSHKey: nil)
            XCTFail("Expected hostKeyUntrusted")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .hostKeyUntrusted(fingerprint: expectedFP, openSSHKey: expectedOpenSSHKey))
        }
        XCTAssertEqual(authRecorder.attempts(), 0)

        // 2. Changed host key aborts before sending credentials.
        do {
            _ = try await NIOSSHSFTPTransport.openSubsystem(
                endpoint: endpoint,
                username: "tester",
                password: "ok-password",
                trustedOpenSSHKey: "ssh-ed25519 AAAAOtherKey"
            )
            XCTFail("Expected hostKeyChanged")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .hostKeyChanged(fingerprint: expectedFP))
        }
        XCTAssertEqual(authRecorder.attempts(), 0)

        // 3. Wrong password is rejected cleanly and not retried.
        do {
            _ = try await NIOSSHSFTPTransport.openSubsystem(
                endpoint: endpoint,
                username: "tester",
                password: "bad",
                trustedOpenSSHKey: expectedOpenSSHKey
            )
            XCTFail("Expected authenticationFailed")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .authenticationFailed)
        }
        XCTAssertEqual(authRecorder.attempts(), 1)

        // 4. Trusted host key + valid password opens SFTP subsystem & exchanges SSH_FXP_INIT / VERSION over live encrypted SSH!
        let stream = try await NIOSSHSFTPTransport.openSubsystem(
            endpoint: endpoint,
            username: "tester",
            password: "ok-password",
            trustedOpenSSHKey: expectedOpenSSHKey
        )
        let sftpSession = SFTPV3Session(stream: stream)
        try await sftpSession.open()
        await sftpSession.closeSession()
    }
}

private final class AuthRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func record() {
        lock.lock()
        count += 1
        lock.unlock()
    }

    func attempts() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }
}

private final class TestPasswordAuthDelegate: NIOSSHServerUserAuthenticationDelegate, @unchecked Sendable {
    let supportedAuthenticationMethods: NIOSSHAvailableUserAuthenticationMethods = [.password]
    private let recorder: AuthRecorder

    init(recorder: AuthRecorder) {
        self.recorder = recorder
    }

    func requestReceived(
        request: NIOSSHUserAuthenticationRequest,
        responsePromise: EventLoopPromise<NIOSSHUserAuthenticationOutcome>
    ) {
        recorder.record()
        guard request.username == "tester",
              case .password(let pw) = request.request,
              pw.password == "ok-password" else {
            responsePromise.succeed(.failure)
            return
        }
        responsePromise.succeed(.success)
    }
}

private final class LoopbackSFTPServerHandler: ChannelInboundHandler, @unchecked Sendable {
    typealias InboundIn = SSHChannelData
    typealias OutboundOut = SSHChannelData

    func userInboundEventTriggered(context: ChannelHandlerContext, event: Any) {
        if let subsystem = event as? SSHChannelRequestEvent.SubsystemRequest, subsystem.subsystem == "sftp" {
            context.triggerUserOutboundEvent(ChannelSuccessEvent(), promise: nil)
        } else {
            context.fireUserInboundEventTriggered(event)
        }
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let frame = unwrapInboundIn(data)
        guard frame.type == .channel,
              case .byteBuffer(var buffer) = frame.data,
              let bytes = buffer.readBytes(length: buffer.readableBytes),
              bytes.count >= 5,
              bytes[4] == 1 else {
            return
        }
        // Reply with SFTPv3 SSH_FXP_VERSION (len=5, type=2, version=3).
        let reply: [UInt8] = [0, 0, 0, 5, 2, 0, 0, 0, 3]
        var out = context.channel.allocator.buffer(capacity: reply.count)
        out.writeBytes(reply)
        context.writeAndFlush(wrapOutboundOut(SSHChannelData(type: .channel, data: .byteBuffer(out))), promise: nil)
    }
}
