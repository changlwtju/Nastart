import XCTest
@testable import NetworkMedia

final class SFTPClientTests: XCTestCase {
    private var directory: URL!
    private let video = Data((0..<1_200_000).map { UInt8(truncatingIfNeeded: $0 &* 29 &+ ($0 >> 7)) })

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("Nastart-SFTP-" + UUID().uuidString)
        let folder = directory.appendingPathComponent("root/电影/盗梦空间")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try video.write(to: folder.appendingPathComponent("Inception.mkv"))
        try Data("<movie><title>盗梦空间</title></movie>".utf8).write(to: folder.appendingPathComponent("Inception.nfo"))
        try Data("fake-poster-bytes".utf8).write(to: folder.appendingPathComponent("poster.jpg"))
        try Data(repeating: 0x41, count: 300 * 1024).write(to: folder.appendingPathComponent("Huge.nfo"))
        let outside = directory.appendingPathComponent("outside.nfo")
        try Data("<movie><title>Outside</title></movie>".utf8).write(to: outside)
        #if os(macOS)
        try FileManager.default.createSymbolicLink(atPath: folder.appendingPathComponent("escape.nfo").path, withDestinationPath: outside.path)
        try FileManager.default.createSymbolicLink(atPath: folder.appendingPathComponent("escape-dir").path, withDestinationPath: directory.path)
        #endif
    }

    override func tearDown() async throws {
        SFTPTransportRegistry.reset()
        try? FileManager.default.removeItem(at: directory)
    }

    func testScopeAndFieldsSupportSFTP() throws {
        let scope = try WebDAVScope(storageAddress: "sftp://nas.example/video/")
        XCTAssertTrue(scope.isSFTP)
        XCTAssertThrowsError(try WebDAVScope(address: "sftp://nas.example/"))
        XCTAssertTrue(scope.sameOrigin(URL(string: "sftp://nas.example:22/other")!))
        XCTAssertFalse(scope.sameOrigin(URL(string: "sftp://nas.example:2222/other")!))

        var fields = try WebDAVConnectionFields(scope: WebDAVScope(storageAddress: "sftp://nas.example:2222/video/"))
        XCTAssertEqual(fields.scheme, .sftp)
        XCTAssertEqual(fields.port, "2222")
        XCTAssertEqual(fields.path, "/video")
        fields.port = ""
        XCTAssertEqual(try fields.scope().baseURL.absoluteString, "sftp://nas.example/video/")
    }

    func testLoopbackSFTPV3ScanMetadataAndRangePlayback() async throws {
        let rootURL = directory.appendingPathComponent("root")
        let trustedKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKeyMaterial"
        let server = LocalSFTPV3Loopback(root: rootURL, maximumReadBytes: 16 * 1024)
        final class Counter: @unchecked Sendable {
            private let lock = NSLock()
            private var value = 0
            func increment() { lock.lock(); value += 1; lock.unlock() }
            func get() -> Int { lock.lock(); defer { lock.unlock() }; return value }
        }
        let connectCounter = Counter()

        SFTPTransportRegistry.register(
            connector: { _, username, password, trusted in
                connectCounter.increment()
                guard trusted == trustedKey else {
                    throw SFTPError.hostKeyUntrusted(fingerprint: "SHA256:testfp", openSSHKey: trustedKey)
                }
                guard username == "nas", password == "secret" else {
                    throw SFTPError.authenticationFailed
                }
                return server.openStream()
            },
            loadTrustedHostKey: { _ in trustedKey },
            saveTrustedHostKey: { _, _ in }
        )

        let scope = try WebDAVScope(storageAddress: "sftp://nas.example:2222/")
        let cred = WebDAVCredential(username: "nas", password: "secret")
        let source = try networkStorageSource(scope: scope, credential: cred)
        var library = NetworkLibrary(name: "SFTP", scope: scope, root: try DAVPath())
        library.files = try await ReadOnlyLibraryScanner.scan(source: source, root: library.root)

        let videoEntry = try XCTUnwrap(library.files.first { $0.path.name == "Inception.mkv" })
        XCTAssertFalse(library.files.contains { $0.path.name.contains("escape") })
        XCTAssertNotNil(videoEntry.modified)

        let metadataSource = try XCTUnwrap(source as? ReadOnlyMetadataSource)
        let nfoPath = try DAVPath(encodedPath: "/%E7%94%B5%E5%BD%B1/%E7%9B%97%E6%A2%A6%E7%A9%BA%E9%97%B4/Inception.nfo")
        let nfoData = try await metadataSource.readNFO(nfoPath, root: library.root)
        XCTAssertTrue(String(decoding: nfoData, as: UTF8.self).contains("盗梦空间"))

        let artworkSource = try XCTUnwrap(source as? ReadOnlyArtworkSource)
        let posterEntries = try await source.list(try XCTUnwrap(videoEntry.path.parent))
        let posterEntry = try XCTUnwrap(posterEntries.first { $0.path.name == "poster.jpg" })
        let posterData = try await artworkSource.readArtwork(LocalArtworkReference(posterEntry), root: library.root)
        XCTAssertEqual(posterData, Data("fake-poster-bytes".utf8))

        // Oversized NFO rejected cleanly.
        let hugeNFO = try DAVPath(encodedPath: "/%E7%94%B5%E5%BD%B1/%E7%9B%97%E6%A2%A6%E7%A9%BA%E9%97%B4/Huge.nfo")
        do {
            _ = try await metadataSource.readNFO(hugeNFO, root: library.root)
            XCTFail("Expected limitExceeded")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .limitExceeded)
        }

        // Symlink read rejected even if constructed explicitly.
        let escapeNFO = try DAVPath(encodedPath: "/%E7%94%B5%E5%BD%B1/%E7%9B%97%E6%A2%A6%E7%A9%BA%E9%97%B4/escape.nfo")
        do {
            _ = try await metadataSource.readNFO(escapeNFO, root: library.root)
            XCTFail("Expected symlink rejection")
        } catch let error as SFTPError {
            XCTAssertTrue([.notFound, .outsideRoot].contains(error))
        }

        // HTTP 206 byte range playback across 16 KiB capped SFTP READ packets.
        let reader = try networkMediaReader(library: library, file: videoEntry, credential: cred)
        let bridge = WebDAVPlaybackSession(reader: reader)
        let bridgeURL = try await bridge.start()
        defer { bridge.stop() }
        XCTAssertNoThrow(try NetworkMediaPlaybackSource(library: library, file: videoEntry, playbackURL: bridgeURL, title: "Inception"))

        var request = URLRequest(url: bridgeURL)
        request.setValue("bytes=400000-499999", forHTTPHeaderField: "Range")
        let (rangeData, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 206)
        XCTAssertEqual(rangeData, video.subdata(in: 400_000..<500_000))

        // File change after indexing stops streaming with .staleFile.
        let videoPath = directory.appendingPathComponent("root/电影/盗梦空间/Inception.mkv")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000_000)], ofItemAtPath: videoPath.path)
        do {
            try await reader.stream(offset: 0, count: 64) { _ in }
            XCTFail("Expected staleFile")
        } catch let error as NetworkMediaPlaybackError {
            XCTAssertEqual(error, .staleFile)
        }

        XCTAssertGreaterThanOrEqual(connectCounter.get(), 2)
    }

    func testWrongPasswordAndUntrustedHostKeyAreNeverRetried() async throws {
        final class TrustState: @unchecked Sendable {
            private let lock = NSLock()
            var authAttempts = 0
            var trustedStored: String?
            func recordAttempt() -> String? {
                lock.lock(); defer { lock.unlock() }
                authAttempts += 1
                return trustedStored
            }
            func save(_ key: String) {
                lock.lock(); trustedStored = key; lock.unlock()
            }
            func load() -> String? {
                lock.lock(); defer { lock.unlock() }
                return trustedStored
            }
            func attempts() -> Int {
                lock.lock(); defer { lock.unlock() }
                return authAttempts
            }
        }
        let state = TrustState()
        SFTPTransportRegistry.register(
            connector: { _, username, password, trusted in
                _ = state.recordAttempt()
                guard let trusted else {
                    throw SFTPError.hostKeyUntrusted(fingerprint: "SHA256:abc", openSSHKey: "ssh-ed25519 AAAA")
                }
                XCTAssertEqual(trusted, "ssh-ed25519 AAAA")
                XCTAssertEqual(username, "u")
                XCTAssertEqual(password, "wrong")
                throw SFTPError.authenticationFailed
            },
            loadTrustedHostKey: { _ in state.load() },
            saveTrustedHostKey: { key, _ in state.save(key) }
        )

        let scope = try WebDAVScope(storageAddress: "sftp://nas.example/")
        let source = try networkStorageSource(scope: scope, credential: WebDAVCredential(username: "u", password: "wrong"))
        do {
            _ = try await source.list(DAVPath())
            XCTFail("Expected hostKeyUntrusted")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .hostKeyUntrusted(fingerprint: "SHA256:abc", openSSHKey: "ssh-ed25519 AAAA"))
        }
        XCTAssertEqual(state.attempts(), 1)

        try SFTPTransportRegistry.trustHostKey("ssh-ed25519 AAAA", for: SFTPEndpoint(host: "nas.example", port: 22))
        do {
            _ = try await source.list(DAVPath())
            XCTFail("Expected authenticationFailed")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .authenticationFailed)
        }
        XCTAssertEqual(state.attempts(), 2)
    }

    func testConcurrentFirstReadsShareOneConnectionAndCleanHandlesOnError() async throws {
        let rootURL = directory.appendingPathComponent("root")
        let trustedKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestConcurrentKey"
        let server = LocalSFTPV3Loopback(root: rootURL, maximumReadBytes: 32 * 1024)
        final class Counter: @unchecked Sendable {
            private let lock = NSLock()
            private var value = 0
            func increment() { lock.lock(); value += 1; lock.unlock() }
            func get() -> Int { lock.lock(); defer { lock.unlock() }; return value }
        }
        let connectCounter = Counter()

        SFTPTransportRegistry.register(
            connector: { _, _, _, _ in
                connectCounter.increment()
                return server.openStream()
            },
            loadTrustedHostKey: { _ in trustedKey },
            saveTrustedHostKey: { _, _ in }
        )

        let scope = try WebDAVScope(storageAddress: "sftp://nas.example:2222/")
        let cred = WebDAVCredential(username: "nas", password: "secret")
        let (library, videoEntry) = try await {
            let source = try networkStorageSource(scope: scope, credential: cred)
            var scanned = NetworkLibrary(name: "SFTP", scope: scope, root: try DAVPath())
            scanned.files = try await ReadOnlyLibraryScanner.scan(source: source, root: scanned.root)
            let entry = try XCTUnwrap(scanned.files.first { $0.path.name == "Inception.mkv" })
            return (scanned, entry)
        }()
        // Give deinit Task on SFTPLibrarySource a brief turn to close scan's stream before asserting reader's lifecycle.
        try await Task.sleep(nanoseconds: 50_000_000)

        let baselineConnects = connectCounter.get()
        let baselineHandles = server.totalOpenedFileHandles()
        let reader = try networkMediaReader(library: library, file: videoEntry, credential: cred)

        let (sliceA, sliceB) = try await withThrowingTaskGroup(of: (Int, Data).self) { group in
            group.addTask {
                var buf = Data()
                try await reader.stream(offset: 0, count: 96_000) { buf.append($0) }
                return (0, buf)
            }
            group.addTask {
                var buf = Data()
                try await reader.stream(offset: 400_000, count: 96_000) { buf.append($0) }
                return (1, buf)
            }
            var out: [Int: Data] = [:]
            for try await (idx, bytes) in group {
                out[idx] = bytes
            }
            return (try XCTUnwrap(out[0]), try XCTUnwrap(out[1]))
        }

        XCTAssertEqual(connectCounter.get() - baselineConnects, 1, "Concurrent first reads must reuse one SSH connection")
        XCTAssertEqual(server.totalOpenedFileHandles() - baselineHandles, 1, "Concurrent first reads must open one handle without leak")
        XCTAssertEqual(sliceA, video.subdata(in: 0..<96_000))
        XCTAssertEqual(sliceB, video.subdata(in: 400_000..<496_000))

        // Trigger stale error so cached handle & stream must close explicitly.
        let videoPath = directory.appendingPathComponent("root/电影/盗梦空间/Inception.mkv")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000_000)], ofItemAtPath: videoPath.path)
        do {
            try await reader.stream(offset: 0, count: 64) { _ in }
            XCTFail("Expected staleFile")
        } catch let error as NetworkMediaPlaybackError {
            XCTAssertEqual(error, .staleFile)
        }
        XCTAssertEqual(server.activeOpenFileHandleCount(), 0)
        XCTAssertEqual(server.activeStreamCount(), 0)
    }

    func testIntermediateSymlinkAncestorUnderRootAndPermissionDeniedRejected() async throws {
        #if os(macOS)
        let rootURL = directory.appendingPathComponent("root")
        let symlinkParent = rootURL.appendingPathComponent("symlink-parent")
        try FileManager.default.createSymbolicLink(atPath: symlinkParent.path, withDestinationPath: directory.path)

        let trustedKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestSymlinkKey"
        let server = LocalSFTPV3Loopback(root: rootURL, maximumReadBytes: 16 * 1024)
        SFTPTransportRegistry.register(
            connector: { _, _, _, _ in server.openStream() },
            loadTrustedHostKey: { _ in trustedKey },
            saveTrustedHostKey: { _, _ in }
        )

        let scope = try WebDAVScope(storageAddress: "sftp://nas.example:2222/")
        let cred = WebDAVCredential(username: "nas", password: "secret")
        let source = try networkStorageSource(scope: scope, credential: cred)
        let metadataSource = try XCTUnwrap(source as? ReadOnlyMetadataSource)

        do {
            _ = try await source.list(try DAVPath("symlink-parent"))
            XCTFail("Expected symlink dir listing to fail")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .outsideRoot)
        }

        do {
            _ = try await metadataSource.readNFO(try DAVPath("symlink-parent/outside.nfo"), root: try DAVPath())
            XCTFail("Expected intermediate symlink traversal to fail")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .outsideRoot)
        }

        // Also test PermissionDenied propagation without retry.
        final class DeniedStream: SFTPSubsystemStream, @unchecked Sendable {
            private let lock = NSLock()
            private var closed = false
            private var inbound = Data()
            private var responses: [Data] = []
            private func sync<T>(_ body: () -> T) -> T {
                lock.lock()
                defer { lock.unlock() }
                return body()
            }
            func write(_ data: Data) async throws {
                sync {
                    inbound.append(data)
                    while inbound.count >= 4 {
                        let len = Int(SFTPPacketReader.decodeUInt32(from: inbound, offset: 0))
                        guard inbound.count >= 4 + len else { break }
                        let pkt = inbound.subdata(in: 4..<(4 + len))
                        inbound.removeSubrange(0..<(4 + len))
                        var r = SFTPPacketReader(pkt)
                        let t = (try? r.readUInt8()) ?? 0
                        if t == SFTPPacketType.initiate {
                            responses.append(SFTPPacketWriter.encode(type: SFTPPacketType.version) { $0.writeUInt32(3) })
                        } else {
                            let id = (try? r.readUInt32()) ?? 0
                            responses.append(SFTPPacketWriter.encode(type: SFTPPacketType.status) {
                                $0.writeUInt32(id)
                                $0.writeUInt32(SFTPStatusCode.permissionDenied)
                                $0.writeString("")
                                $0.writeString("")
                            })
                        }
                    }
                }
            }
            func readChunk() async throws -> Data? {
                sync {
                    if !responses.isEmpty { return responses.removeFirst() }
                    return closed ? nil : Data()
                }
            }
            func close() async { sync { closed = true } }
        }

        final class Box: @unchecked Sendable {
            private let lock = NSLock(); private var count = 0
            func inc() { lock.lock(); count += 1; lock.unlock() }
            func get() -> Int { lock.lock(); defer { lock.unlock() }; return count }
        }
        let attempts = Box()
        SFTPTransportRegistry.register(
            connector: { _, _, _, _ in attempts.inc(); return DeniedStream() },
            loadTrustedHostKey: { _ in trustedKey },
            saveTrustedHostKey: { _, _ in }
        )
        do {
            _ = try await source.list(try DAVPath())
            XCTFail("Expected permissionDenied")
        } catch let error as SFTPError {
            XCTAssertEqual(error, .permissionDenied)
        }
        XCTAssertEqual(attempts.get(), 1)
        #endif
    }
}

private final class LocalSFTPV3Loopback: @unchecked Sendable {
    let root: URL
    let maximumReadBytes: Int
    private let lock = NSLock()
    private var streams: [Stream] = []

    init(root: URL, maximumReadBytes: Int) {
        self.root = root
        self.maximumReadBytes = maximumReadBytes
    }

    func openStream() -> any SFTPSubsystemStream {
        let stream = Stream(root: root, maximumReadBytes: maximumReadBytes)
        lock.lock()
        streams.append(stream)
        lock.unlock()
        return stream
    }

    func totalOpenedFileHandles() -> Int {
        lock.lock(); let copy = streams; lock.unlock()
        return copy.reduce(0) { $0 + $1.openedFileHandleTotal() }
    }

    func activeOpenFileHandleCount() -> Int {
        lock.lock(); let copy = streams; lock.unlock()
        return copy.reduce(0) { $0 + $1.activeFileHandleCount() }
    }

    func activeStreamCount() -> Int {
        lock.lock(); let copy = streams; lock.unlock()
        return copy.filter { !$0.isClosedStream() }.count
    }

    private final class Stream: SFTPSubsystemStream, @unchecked Sendable {
        private let root: URL
        private let maximumReadBytes: Int
        private let lock = NSLock()
        private var inbound = Data()
        private var outbound = Data()
        private var waiters: [CheckedContinuation<Data?, Never>] = []
        private var closed = false
        private var nextHandleID = 1
        private var totalFileHandlesOpened = 0
        private var openDirs: [Data: (listed: Bool, entries: [SFTPDirectoryEntry])] = [:]
        private var openFiles: [Data: URL] = [:]

        func openedFileHandleTotal() -> Int {
            lock.lock(); defer { lock.unlock() }; return totalFileHandlesOpened
        }

        func activeFileHandleCount() -> Int {
            lock.lock(); defer { lock.unlock() }; return openFiles.count
        }

        func isClosedStream() -> Bool {
            lock.lock(); defer { lock.unlock() }; return closed
        }

        init(root: URL, maximumReadBytes: Int) {
            self.root = root
            self.maximumReadBytes = maximumReadBytes
        }

        private func sync<T>(_ body: () -> T) -> T {
            lock.lock()
            defer { lock.unlock() }
            return body()
        }

        func write(_ data: Data) async throws {
            sync {
                inbound.append(data)
                var responses: [Data] = []
                while inbound.count >= 4 {
                    let len = Int(SFTPPacketReader.decodeUInt32(from: inbound, offset: 0))
                    guard inbound.count >= 4 + len else { break }
                    let packet = inbound.subdata(in: (inbound.startIndex + 4)..<(inbound.startIndex + 4 + len))
                    inbound.removeSubrange(inbound.startIndex..<(inbound.startIndex + 4 + len))
                    responses.append(processPacket(packet))
                }
                for frame in responses {
                    enqueueOutboundLocked(frame)
                }
            }
        }

        func readChunk() async throws -> Data? {
            await withCheckedContinuation { continuation in
                sync {
                    if !outbound.isEmpty {
                        let chunk = outbound
                        outbound = Data()
                        continuation.resume(returning: chunk)
                        return
                    }
                    if closed {
                        continuation.resume(returning: nil)
                        return
                    }
                    waiters.append(continuation)
                }
            }
        }

        func close() async {
            let pending: [CheckedContinuation<Data?, Never>] = sync {
                closed = true
                let items = waiters
                waiters.removeAll()
                openFiles.removeAll()
                openDirs.removeAll()
                return items
            }
            for waiter in pending {
                waiter.resume(returning: nil)
            }
        }

        private func enqueueOutboundLocked(_ data: Data) {
            if let waiter = waiters.first {
                waiters.removeFirst()
                waiter.resume(returning: data)
            } else {
                outbound.append(data)
            }
        }

        private func processPacket(_ packet: Data) -> Data {
            var reader = SFTPPacketReader(packet)
            guard let type = try? reader.readUInt8() else { return Data() }
            if type == SFTPPacketType.initiate {
                return SFTPPacketWriter.encode(type: SFTPPacketType.version) {
                    $0.writeUInt32(3)
                }
            }
            guard let id = try? reader.readUInt32() else { return Data() }
            switch type {
            case SFTPPacketType.lstat:
                let path = (try? reader.readString()) ?? "/"
                guard let url = resolve(path), let attrs = fileAttrs(at: url) else {
                    return status(id: id, code: SFTPStatusCode.noSuchFile)
                }
                return SFTPPacketWriter.encode(type: SFTPPacketType.attrs) {
                    $0.writeUInt32(id)
                    writeAttrs(attrs, to: &$0)
                }
            case SFTPPacketType.fstat:
                let handle = (try? reader.readData()) ?? Data()
                guard let url = openFiles[handle], let attrs = fileAttrs(at: url) else {
                    return status(id: id, code: SFTPStatusCode.noSuchFile)
                }
                return SFTPPacketWriter.encode(type: SFTPPacketType.attrs) {
                    $0.writeUInt32(id)
                    writeAttrs(attrs, to: &$0)
                }
            case SFTPPacketType.openDir:
                let path = (try? reader.readString()) ?? "/"
                guard let url = resolve(path),
                      let names = try? FileManager.default.contentsOfDirectory(atPath: url.path) else {
                    return status(id: id, code: SFTPStatusCode.noSuchFile)
                }
                var entries: [SFTPDirectoryEntry] = []
                for name in names.sorted() {
                    let childURL = url.appendingPathComponent(name)
                    guard let attrs = fileAttrs(at: childURL) else { continue }
                    let prefix = attrs.isSymlink ? "l" : (attrs.isDirectory ? "d" : "-")
                    entries.append(SFTPDirectoryEntry(filename: name, longname: "\(prefix)rwxr-xr-x 1 user group 0 Nov 30 00:00 \(name)", attributes: attrs))
                }
                let handle = nextHandle()
                openDirs[handle] = (false, entries)
                return SFTPPacketWriter.encode(type: SFTPPacketType.handle) {
                    $0.writeUInt32(id)
                    $0.writeData(handle)
                }
            case SFTPPacketType.readDir:
                let handle = (try? reader.readData()) ?? Data()
                guard var state = openDirs[handle] else {
                    return status(id: id, code: SFTPStatusCode.noSuchFile)
                }
                if state.listed {
                    return status(id: id, code: SFTPStatusCode.eof)
                }
                state.listed = true
                openDirs[handle] = state
                return SFTPPacketWriter.encode(type: SFTPPacketType.name) { writer in
                    writer.writeUInt32(id)
                    writer.writeUInt32(UInt32(state.entries.count))
                    for item in state.entries {
                        writer.writeString(item.filename)
                        writer.writeString(item.longname)
                        writeAttrs(item.attributes, to: &writer)
                    }
                }
            case SFTPPacketType.open:
                let path = (try? reader.readString()) ?? "/"
                guard let url = resolve(path), FileManager.default.fileExists(atPath: url.path) else {
                    return status(id: id, code: SFTPStatusCode.noSuchFile)
                }
                let handle = nextHandle()
                openFiles[handle] = url
                totalFileHandlesOpened += 1
                return SFTPPacketWriter.encode(type: SFTPPacketType.handle) {
                    $0.writeUInt32(id)
                    $0.writeData(handle)
                }
            case SFTPPacketType.read:
                let handle = (try? reader.readData()) ?? Data()
                let offset = (try? reader.readUInt64()) ?? 0
                let len = Int((try? reader.readUInt32()) ?? 0)
                guard let url = openFiles[handle], let fh = try? FileHandle(forReadingFrom: url) else {
                    return status(id: id, code: SFTPStatusCode.noSuchFile)
                }
                defer { try? fh.close() }
                do {
                    try fh.seek(toOffset: offset)
                    let data = fh.readData(ofLength: min(len, maximumReadBytes))
                    if data.isEmpty { return status(id: id, code: SFTPStatusCode.eof) }
                    return SFTPPacketWriter.encode(type: SFTPPacketType.data) {
                        $0.writeUInt32(id)
                        $0.writeData(data)
                    }
                } catch {
                    return status(id: id, code: SFTPStatusCode.eof)
                }
            case SFTPPacketType.close:
                let handle = (try? reader.readData()) ?? Data()
                openDirs.removeValue(forKey: handle)
                openFiles.removeValue(forKey: handle)
                return status(id: id, code: SFTPStatusCode.ok)
            default:
                return status(id: id, code: SFTPStatusCode.opUnsupported)
            }
        }

        private func nextHandle() -> Data {
            defer { nextHandleID += 1 }
            return Data("h-\(nextHandleID)".utf8)
        }

        private func status(id: UInt32, code: UInt32) -> Data {
            SFTPPacketWriter.encode(type: SFTPPacketType.status) {
                $0.writeUInt32(id)
                $0.writeUInt32(code)
                $0.writeString("")
                $0.writeString("")
            }
        }

        private func resolve(_ posixPath: String) -> URL? {
            let trimmed = posixPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if trimmed.isEmpty { return root }
            let candidate = root.appendingPathComponent(trimmed)
            let standardizedRoot = root.standardizedFileURL.path
            let standardizedCandidate = candidate.standardizedFileURL.path
            guard standardizedCandidate == standardizedRoot || standardizedCandidate.hasPrefix(standardizedRoot + "/") else {
                return nil
            }
            return candidate
        }

        private func fileAttrs(at url: URL) -> SFTPFileAttributes? {
            guard let values = try? FileManager.default.attributesOfItem(atPath: url.path) else {
                return nil
            }
            let type = values[.type] as? FileAttributeType
            let perms: UInt32
            if type == .typeSymbolicLink {
                perms = SFTPFileAttributes.symlinkType | 0o777
            } else if type == .typeDirectory {
                perms = SFTPFileAttributes.directoryType | 0o755
            } else {
                perms = SFTPFileAttributes.regularFileType | 0o644
            }
            let size = (values[.size] as? NSNumber)?.int64Value ?? 0
            let mod = UInt32((values[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
            return SFTPFileAttributes(size: size, permissions: perms, modifiedTime: mod)
        }

        private func writeAttrs(_ attrs: SFTPFileAttributes, to writer: inout SFTPPacketWriter) {
            var flags: UInt32 = 0
            if attrs.size != nil { flags |= SFTPFileAttributes.attrSize }
            if attrs.permissions != nil { flags |= SFTPFileAttributes.attrPermissions }
            if attrs.modifiedTime != nil { flags |= SFTPFileAttributes.attrACModTime }
            writer.writeUInt32(flags)
            if let size = attrs.size { writer.writeUInt64(UInt64(size)) }
            if let perms = attrs.permissions { writer.writeUInt32(perms) }
            if let mtime = attrs.modifiedTime {
                writer.writeUInt32(mtime)
                writer.writeUInt32(mtime)
            }
        }
    }
}
