#if os(macOS)
import XCTest
@testable import NetworkMedia

final class FTPLibrarySourceTests: XCTestCase {
    private var directory: URL!
    private var process: Process?
    private var port = 0
    private let video = (0..<3_000_000).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ ($0 >> 8)) }

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("Nastart-FTPMedia-" + UUID().uuidString)
        let folder = directory.appendingPathComponent("root/电影 100%/盗梦空间")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(video).write(to: folder.appendingPathComponent("Inception.mkv"))
        try Data("<movie><title>盗梦空间</title></movie>".utf8).write(to: folder.appendingPathComponent("Inception.nfo"))
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        let script = try XCTUnwrap(Bundle.module.url(forResource: "ftp_media_fixture", withExtension: "py", subdirectory: "Fixtures"))
        p.arguments = ["-I", "-u", script.path, directory.path]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        process = p
        for _ in 0..<200 {
            if let raw = try? String(contentsOf: directory.appendingPathComponent("port")), let value = Int(raw) { port = value; return }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("Fixture did not start")
    }
    override func tearDown() async throws {
        NetworkMediaTLSAnchorRegistry.reset()
        try Data().write(to: directory.appendingPathComponent("stop"))
        for _ in 0..<100 where process?.isRunning == true { try await Task.sleep(for: .milliseconds(20)) }
        if process?.isRunning == true { process?.terminate() }
        try? FileManager.default.removeItem(at: directory)
    }
    private var scope: WebDAVScope { get throws { try WebDAVScope(storageAddress: "ftp://127.0.0.1:\(port)/") } }
    private let credential = WebDAVCredential(username: "fixture", password: "local-only")
    private func commands() throws -> [String] {
        try JSONDecoder().decode([String].self, from: Data(contentsOf: directory.appendingPathComponent("commands.json")))
    }
    private func indexed() async throws -> (library: NetworkLibrary, file: RemoteMediaEntry) {
        var library = NetworkLibrary(name: "FTP", scope: try scope, root: try DAVPath())
        let source = try networkStorageSource(scope: try scope, credential: credential)
        library.files = try await ReadOnlyLibraryScanner.scan(source: source, root: library.root)
        return (library, try XCTUnwrap(library.files.first { $0.path.name == "Inception.mkv" }))
    }

    func testOnlyStorageAddressesMayNameFTP() throws {
        XCTAssertThrowsError(try WebDAVScope(address: "ftp://nas.example/"))
        XCTAssertThrowsError(try WebDAVScope(address: "ftpes://nas.example/"))
        XCTAssertEqual(try WebDAVScope(storageAddress: "ftp://nas.example/").ftpSecurity, .plainFTP)
        XCTAssertEqual(try WebDAVScope(storageAddress: "ftpes://nas.example/").ftpSecurity, .explicitTLS)
        XCTAssertEqual(try WebDAVScope(storageAddress: "ftps://nas.example/").ftpSecurity, .implicitTLS)
        XCTAssertNil(try WebDAVScope(storageAddress: "https://nas.example/").ftpSecurity)
        XCTAssertThrowsError(try WebDAVScope(storageAddress: "afp://nas.example/"))
        XCTAssertTrue(try WebDAVScope(storageAddress: "ftpes://nas.example/").sameOrigin(URL(string: "ftpes://nas.example:21/x")!))
        XCTAssertFalse(try WebDAVScope(storageAddress: "ftpes://nas.example/").sameOrigin(URL(string: "ftp://nas.example:21/x")!))
    }
    func testFieldsKeepTheChosenFTPMode() throws {
        let fields = WebDAVConnectionFields(scheme: .ftpes, host: "nas.example", port: "", path: "/电影")
        let scope = try fields.scope()
        XCTAssertEqual(scope.ftpSecurity, .explicitTLS)
        XCTAssertEqual(scope.basePathDisplay, "电影")
        XCTAssertEqual(try WebDAVConnectionFields(scope: scope).scheme, .ftpes)
    }
    func testScanFindsVideosWhenTheAddressNamesASubfolder() async throws {
        let scope = try WebDAVConnectionFields(scheme: .ftp, host: "127.0.0.1", port: String(port), path: "/电影 100%").scope()
        let source = try networkStorageSource(scope: scope, credential: credential)
        let files = try await ReadOnlyLibraryScanner.scan(source: source, root: try DAVPath())
        XCTAssertEqual(files.map(\.path.displayPath), ["盗梦空间/Inception.mkv"])
    }
    func testScanWorksOnAServerThatRefusesFactSelection() async throws {
        try Data().write(to: directory.appendingPathComponent("synology"))
        let bracketed = directory.appendingPathComponent("root/电影 100%/[碟].Disc [1080p]")
        try FileManager.default.createDirectory(at: bracketed, withIntermediateDirectories: true)
        try Data(video).write(to: bracketed.appendingPathComponent("[片].Bracket.mkv"))
        try Data("<movie><title>括号片</title></movie>".utf8).write(to: bracketed.appendingPathComponent("[片].Bracket.nfo"))
        let (library, file) = try await indexed()
        let bracket = try XCTUnwrap(library.files.first { $0.path.name == "[片].Bracket.mkv" })
        XCTAssertEqual(bracket.metadata?.title, "括号片")
        XCTAssertEqual(file.size, Int64(video.count))
        // Chinese names only arrive as UTF-8 after asking; MLST facts are refused and never selected.
        XCTAssertEqual(try commands().filter { $0 == "OPTS" }.count, 1)
        XCTAssertEqual(file.metadata?.title, "盗梦空间")
    }
    func testScanReadsANamedFolderWithOneLoginAndSkipsLinks() async throws {
        let (library, file) = try await indexed()
        XCTAssertEqual(file.path.displayPath, "电影 100%/盗梦空间/Inception.mkv")
        XCTAssertEqual(file.size, Int64(video.count))
        XCTAssertEqual(library.files.count, 1)
        XCTAssertEqual(file.metadata?.title, "盗梦空间")
        XCTAssertEqual(try commands().filter { $0 == "PASS" }.count, 1)
        XCTAssertFalse(try commands().contains("STOR"))
    }
    func testInterruptedPassiveTransferRebuildsTheExistingSessionOnce() async throws {
        let source = try networkStorageSource(scope: scope, credential: credential)
        let root = try DAVPath()
        _ = try await source.list(root)
        try Data().write(to: directory.appendingPathComponent("abort-next-listing"))
        let entries = try await source.list(root)
        XCTAssertEqual(entries.map(\.path.name), ["电影 100%"])
        XCTAssertEqual(try commands().filter { $0 == "PASS" }.count, 2)
        _ = try await source.list(root)
        XCTAssertEqual(try commands().filter { $0 == "PASS" }.count, 2)
    }

    func testCancellingQueuedListingDoesNotWaitForActiveTransferOrReplaceSession() async throws {
        let source = try networkStorageSource(scope: scope, credential: credential)
        let root = try DAVPath()
        let hold = directory.appendingPathComponent("hold-listing")
        let held = directory.appendingPathComponent("listing-held")
        try Data().write(to: hold)
        defer { try? FileManager.default.removeItem(at: hold) }
        let active = Task { try await source.list(root) }
        defer { active.cancel() }
        for _ in 0..<100 where !FileManager.default.fileExists(atPath: held.path) {
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: held.path))

        let cancelled = expectation(description: "cancelled without waiting for FTP")
        let pending = Task {
            do { _ = try await source.list(root); XCTFail("Queued read should be cancelled") }
            catch { XCTAssertTrue(error is CancellationError) }
            cancelled.fulfill()
        }
        // Give the second operation time to enter the serialized queue.
        try await Task.sleep(for: .milliseconds(100))
        pending.cancel()
        await fulfillment(of: [cancelled], timeout: 2)
        try FileManager.default.removeItem(at: hold)
        _ = try await active.value
        _ = try await source.list(root)
        XCTAssertEqual(try commands().filter { $0 == "PASS" }.count, 1)
        XCTAssertEqual(try commands().filter { $0 == "MLSD" }.count, 2)
    }

    func testWrongPasswordIsNotRetried() async throws {
        let source = try networkStorageSource(scope: try scope, credential: WebDAVCredential(username: "fixture", password: "wrong"))
        let root = try DAVPath()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<3 {
                group.addTask {
                    do { _ = try await source.list(root); XCTFail("Expected refusal") }
                    catch { XCTAssertEqual(error as? FTPReadError, .unexpected(530)) }
                }
            }
        }
        XCTAssertEqual(try commands().filter { $0 == "PASS" }.count, 1)
    }
    func testRangeDeliversExactBytesFromOffset() async throws {
        let (library, file) = try await indexed()
        let reader = try networkMediaReader(library: library, file: file, credential: credential)
        var received = Data()
        try await reader.stream(offset: 1_000_000, count: 500_000) { received.append($0) }
        XCTAssertEqual(received, Data(video[1_000_000..<1_500_000]))
        var tail = Data()
        try await reader.stream(offset: Int64(video.count) - 100, count: 100) { tail.append($0) }
        XCTAssertEqual(tail, Data(video.suffix(100)))
    }
    func testUniqueRotationWithSameSizeAndTimestampRevalidatesOncePerPlayback() async throws {
        let (library, file) = try await indexed()
        let marker = directory.appendingPathComponent("rotate-unique")
        try Data().write(to: marker)
        let resource = try FTPMediaResource(library: library, file: file, credential: credential)
        let scanListings = try commands().filter { $0 == "MLSD" }.count
        try await resource.prepareForPlayback()
        XCTAssertEqual(try commands().filter { $0 == "MLSD" }.count, scanListings + 1)
        var received = Data()
        try await resource.stream(offset: 32, count: 12) { received.append($0) }
        XCTAssertEqual(received, Data(video[32..<44]))
        XCTAssertEqual(try commands().filter { $0 == "MLSD" }.count, scanListings + 1)

        try FileManager.default.removeItem(at: marker)
        do {
            try await resource.stream(offset: 64, count: 12) { _ in XCTFail("A second version must never deliver bytes") }
            XCTFail("Expected stale file")
        } catch {
            XCTAssertEqual(error as? NetworkMediaPlaybackError, .staleFile)
            XCTAssertEqual(resource.playbackFailure, .staleFile)
        }
        let message = try XCTUnwrap(resource.playbackFailure?.errorDescription)
        XCTAssertTrue(message.contains("刷新") || message.contains("Refresh"))
    }

    func testUniqueRevalidationRejectsDisagreeingListingsBeforeRETR() async throws {
        let (library, file) = try await indexed()
        try Data().write(to: directory.appendingPathComponent("rotate-unique"))
        try Data().write(to: directory.appendingPathComponent("conflicting-unique"))
        let resource = try FTPMediaResource(library: library, file: file, credential: credential)
        do { try await resource.prepareForPlayback(); XCTFail("Conflicting versions must fail") }
        catch { XCTAssertEqual(error as? NetworkMediaPlaybackError, .staleFile) }
        // The scan reads an NFO. Playback must never reach REST or the video transfer.
        XCTAssertFalse(try commands().contains("REST"))
    }

    func testRefreshRecoversFromUnsupportedFactSelectionAndReportsBlockedPassivePort() async throws {
        let source = try networkStorageSource(scope: scope, credential: credential)
        try Data().write(to: directory.appendingPathComponent("refuse-fact-selection"))
        let files = try await ReadOnlyLibraryScanner.scan(source: source, root: DAVPath())
        XCTAssertEqual(files.first?.metadata?.title, "盗梦空间")
        XCTAssertTrue(try commands().filter { $0 == "OPTS" }.count >= 2)
        try Data().write(to: directory.appendingPathComponent("blocked-passive-port"))
        do { _ = try await source.list(DAVPath()); XCTFail("Expected the passive channel to fail") }
        catch { XCTAssertEqual(error as? FTPReadError, .dataConnectionUnavailable) }
    }

    func testChangedFileStopsPlayback() async throws {
        let (library, file) = try await indexed()
        let path = directory.appendingPathComponent("root/电影 100%/盗梦空间/Inception.mkv")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000_000)], ofItemAtPath: path.path)
        let reader = try networkMediaReader(library: library, file: file, credential: credential)
        do { try await reader.stream(offset: 0, count: 10) { _ in }; XCTFail("Expected stale file") }
        catch { XCTAssertEqual(error as? NetworkMediaPlaybackError, .staleFile) }
    }
    func testLocalBridgeServesFTPRanges() async throws {
        let (library, file) = try await indexed()
        let bridge = WebDAVPlaybackSession(reader: try networkMediaReader(library: library, file: file, credential: credential))
        let url = try await bridge.start()
        defer { bridge.stop() }
        XCTAssertNoThrow(try NetworkMediaPlaybackSource(library: library, file: file, playbackURL: url, title: "x"))
        var request = URLRequest(url: url)
        request.setValue("bytes=2000000-2000999", forHTTPHeaderField: "Range")
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 206)
        XCTAssertEqual(data, Data(video[2_000_000..<2_001_000]))
    }

    func testExplicitFTPSAnchorRegistrationAnd206Range() async throws {
        let fixture = try await startTLSFixture(mode: "explicit")
        defer { stopTLSFixture(fixture) }
        NetworkMediaTLSAnchorRegistry.register { url in
            url.port == fixture.port ? fixture.anchor : nil
        }

        let tlsScope = try WebDAVScope(storageAddress: "ftpes://localhost:\(fixture.port)/")
        var library = NetworkLibrary(name: "FTPES", scope: tlsScope, root: try DAVPath())
        let source = try networkStorageSource(scope: tlsScope, credential: credential)
        library.files = try await ReadOnlyLibraryScanner.scan(source: source, root: library.root)
        let file = try XCTUnwrap(library.files.first { $0.path.name == "Inception.mkv" })
        let parentEntries = try await source.list(try XCTUnwrap(file.path.parent))
        let nfo = try XCTUnwrap(parentEntries.first { $0.path.name == "Inception.nfo" })
        if let metadataSource = source as? ReadOnlyMetadataSource {
            let nfoData = try await metadataSource.readNFO(nfo.path, root: library.root)
            XCTAssertTrue(String(decoding: nfoData, as: UTF8.self).contains("盗梦空间"))
        } else {
            XCTFail("Expected FTPLibrarySource to conform to ReadOnlyMetadataSource")
        }

        let reader = try networkMediaReader(library: library, file: file, credential: credential)
        let bridge = WebDAVPlaybackSession(reader: reader)
        let url = try await bridge.start()
        defer { bridge.stop() }
        var request = URLRequest(url: url)
        request.setValue("bytes=1500000-1500999", forHTTPHeaderField: "Range")
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 206)
        XCTAssertEqual(data, Data(video[1_500_000..<1_501_000]))

        let cmds = try JSONDecoder().decode([String].self, from: Data(contentsOf: fixture.dir.appendingPathComponent("commands.json")))
        XCTAssertTrue(cmds.contains("AUTH"))
        XCTAssertTrue(cmds.contains("PROT"))
    }

    func testImplicitFTPSAnchorRegistrationAnd206Range() async throws {
        let fixture = try await startTLSFixture(mode: "implicit")
        defer { stopTLSFixture(fixture) }
        NetworkMediaTLSAnchorRegistry.register { url in
            url.port == fixture.port ? fixture.anchor : nil
        }

        let tlsScope = try WebDAVScope(storageAddress: "ftps://localhost:\(fixture.port)/")
        var library = NetworkLibrary(name: "FTPS", scope: tlsScope, root: try DAVPath())
        let source = try networkStorageSource(scope: tlsScope, credential: credential)
        library.files = try await ReadOnlyLibraryScanner.scan(source: source, root: library.root)
        let file = try XCTUnwrap(library.files.first { $0.path.name == "Inception.mkv" })

        let reader = try networkMediaReader(library: library, file: file, credential: credential)
        let bridge = WebDAVPlaybackSession(reader: reader)
        let url = try await bridge.start()
        defer { bridge.stop() }
        var request = URLRequest(url: url)
        request.setValue("bytes=500000-500499", forHTTPHeaderField: "Range")
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 206)
        XCTAssertEqual(data, Data(video[500_000..<500_500]))
    }

    func testUntrustedFTPSStopsBeforeSendingCredentials() async throws {
        let fixture = try await startTLSFixture(mode: "implicit")
        defer { stopTLSFixture(fixture) }
        NetworkMediaTLSAnchorRegistry.reset()

        let tlsScope = try WebDAVScope(storageAddress: "ftps://localhost:\(fixture.port)/")
        let source = try networkStorageSource(scope: tlsScope, credential: credential)
        do {
            _ = try await source.list(try DAVPath())
            XCTFail("Expected tlsUnverified")
        } catch {
            XCTAssertEqual(error as? FTPReadError, .tlsUnverified)
        }
        let commandsURL = fixture.dir.appendingPathComponent("commands.json")
        if let raw = try? Data(contentsOf: commandsURL),
           let cmds = try? JSONDecoder().decode([String].self, from: raw) {
            XCTAssertFalse(cmds.contains("USER"))
            XCTAssertFalse(cmds.contains("PASS"))
        }
    }

    private func startTLSFixture(mode: String) async throws -> (dir: URL, process: Process, port: Int, anchor: Data) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Nastart-FTPSMedia-" + UUID().uuidString)
        let folder = dir.appendingPathComponent("root/电影 100%/盗梦空间")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(video).write(to: folder.appendingPathComponent("Inception.mkv"))
        try Data("<movie><title>盗梦空间</title></movie>".utf8).write(to: folder.appendingPathComponent("Inception.nfo"))

        let cfg = dir.appendingPathComponent("cert.cnf")
        try Data("[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=localhost\n[ext]\nbasicConstraints=critical,CA:TRUE\nkeyUsage=critical,digitalSignature,keyEncipherment,keyCertSign\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:localhost,IP:127.0.0.1\n".utf8).write(to: cfg)
        let pem = dir.appendingPathComponent("cert.pem").path
        let key = dir.appendingPathComponent("cert.key").path
        let der = dir.appendingPathComponent("ca.der")
        try runOpenSSL(["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-sha256", "-days", "2", "-config", cfg.path, "-keyout", key, "-out", pem])
        try runOpenSSL(["x509", "-in", pem, "-outform", "DER", "-out", der.path])
        let anchor = try Data(contentsOf: der)
        try JSONSerialization.data(withJSONObject: ["mode": mode, "cert": pem, "key": key]).write(to: dir.appendingPathComponent("tls.json"))

        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        let script = try XCTUnwrap(Bundle.module.url(forResource: "ftp_media_fixture", withExtension: "py", subdirectory: "Fixtures"))
        p.arguments = ["-I", "-u", script.path, dir.path]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        for _ in 0..<200 {
            if let raw = try? String(contentsOf: dir.appendingPathComponent("port")), let tlsPort = Int(raw) {
                return (dir, p, tlsPort, anchor)
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        p.terminate()
        throw FTPReadError.deadline
    }

    private func stopTLSFixture(_ fixture: (dir: URL, process: Process, port: Int, anchor: Data)) {
        try? Data().write(to: fixture.dir.appendingPathComponent("stop"))
        for _ in 0..<50 where fixture.process.isRunning { Thread.sleep(forTimeInterval: 0.02) }
        if fixture.process.isRunning { fixture.process.terminate() }
        try? FileManager.default.removeItem(at: fixture.dir)
    }

    private func runOpenSSL(_ arguments: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
        p.arguments = arguments
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        if p.terminationStatus != 0 { throw FTPReadError.closed }
    }
}
#endif
