import Foundation

public struct SFTPEndpoint: Hashable, Sendable {
    public let host: String
    public let port: Int

    public init(host: String, port: Int = 22) {
        self.host = host
        self.port = port
    }
}

public protocol SFTPSubsystemStream: Sendable {
    func write(_ data: Data) async throws
    func readChunk() async throws -> Data?
    func close() async
}

public enum SFTPError: Error, LocalizedError, Equatable {
    case invalidAddress
    case authenticationFailed
    case hostKeyUntrusted(fingerprint: String, openSSHKey: String)
    case hostKeyChanged(fingerprint: String)
    case hostKeyProbeFailed
    case unreachable
    case unsupportedProtocol
    case permissionDenied
    case notFound
    case outsideRoot
    case staleFile
    case limitExceeded
    case timeout
    case transportUnavailable

    public var errorDescription: String? {
        switch self {
        case .invalidAddress:
            return networkL("SFTP 地址或路径格式无效。")
        case .authenticationFailed:
            return networkL("SFTP 账号或密码验证失败，请核对后重试。")
        case .hostKeyUntrusted:
            return networkL("首次连接此 SFTP 服务器需要确认主机指纹。")
        case .hostKeyChanged(let fingerprint):
            return networkL("SFTP 服务器主机密钥与已保存指纹不一致（\(fingerprint)），已阻止连接。")
        case .hostKeyProbeFailed:
            return networkL("无法读取 SFTP 服务器主机密钥。")
        case .unreachable:
            return networkL("无法连接 SFTP 服务器，请核对地址、端口和当前网络。")
        case .unsupportedProtocol:
            return networkL("服务器未启用兼容的 SFTP v3 子系统。")
        case .permissionDenied:
            return networkL("没有读取此 SFTP 目录或文件的权限。")
        case .notFound:
            return networkL("找不到请求的 SFTP 目录或文件。")
        case .outsideRoot:
            return networkL("请求路径超出了已选定的 SFTP 根目录。")
        case .staleFile:
            return networkL("SFTP 文件在读取期间发生变化。")
        case .limitExceeded:
            return networkL("SFTP 目录或元数据大小超出安全上限。")
        case .timeout:
            return networkL("SFTP 连接或读取超时，请稍后重试。")
        case .transportUnavailable:
            return networkL("当前客户端环境未启用 SFTP 传输能力。")
        }
    }
}

public enum SFTPTransportRegistry {
    public typealias Connector = @Sendable (
        _ endpoint: SFTPEndpoint,
        _ username: String?,
        _ password: String?,
        _ trustedOpenSSHKey: String?
    ) async throws -> any SFTPSubsystemStream

    public typealias HostKeyLookup = @Sendable (_ endpoint: SFTPEndpoint) -> String?
    public typealias HostKeySaver = @Sendable (_ openSSHKey: String, _ endpoint: SFTPEndpoint) throws -> Void

    private final class State: @unchecked Sendable {
        let lock = NSLock()
        var connector: Connector?
        var lookup: HostKeyLookup?
        var saver: HostKeySaver?

        func snapshot() -> (connector: Connector?, lookup: HostKeyLookup?, saver: HostKeySaver?) {
            lock.lock()
            defer { lock.unlock() }
            return (connector, lookup, saver)
        }
    }

    private static let state = State()

    public static func register(
        connector: @escaping Connector,
        loadTrustedHostKey: @escaping HostKeyLookup,
        saveTrustedHostKey: @escaping HostKeySaver
    ) {
        state.lock.lock()
        state.connector = connector
        state.lookup = loadTrustedHostKey
        state.saver = saveTrustedHostKey
        state.lock.unlock()
    }

    public static func reset() {
        state.lock.lock()
        state.connector = nil
        state.lookup = nil
        state.saver = nil
        state.lock.unlock()
    }

    public static var isConfigured: Bool {
        state.snapshot().connector != nil
    }

    public static func trustedHostKey(for endpoint: SFTPEndpoint) -> String? {
        state.snapshot().lookup?(endpoint)
    }

    public static func trustHostKey(_ openSSHKey: String, for endpoint: SFTPEndpoint) throws {
        guard let saver = state.snapshot().saver else { throw SFTPError.transportUnavailable }
        try saver(openSSHKey, endpoint)
    }

    static func openStream(
        endpoint: SFTPEndpoint,
        credential: WebDAVCredential?
    ) async throws -> any SFTPSubsystemStream {
        let current = state.snapshot()
        guard let connector = current.connector else { throw SFTPError.transportUnavailable }
        let trusted = current.lookup?(endpoint)
        return try await connector(endpoint, credential?.username, credential?.password, trusted)
    }
}

enum SFTPPacketType {
    static let initiate: UInt8 = 1
    static let version: UInt8 = 2
    static let open: UInt8 = 3
    static let close: UInt8 = 4
    static let read: UInt8 = 5
    static let lstat: UInt8 = 7
    static let fstat: UInt8 = 8
    static let openDir: UInt8 = 11
    static let readDir: UInt8 = 12
    static let stat: UInt8 = 17
    static let status: UInt8 = 101
    static let handle: UInt8 = 102
    static let data: UInt8 = 103
    static let name: UInt8 = 104
    static let attrs: UInt8 = 105
}

enum SFTPStatusCode {
    static let ok: UInt32 = 0
    static let eof: UInt32 = 1
    static let noSuchFile: UInt32 = 2
    static let permissionDenied: UInt32 = 3
    static let opUnsupported: UInt32 = 8
}

enum SFTPOpenFlags {
    static let read: UInt32 = 0x0000_0001
}

struct SFTPFileAttributes: Equatable, Sendable {
    static let attrSize: UInt32 = 0x0000_0001
    static let attrUIDGID: UInt32 = 0x0000_0002
    static let attrPermissions: UInt32 = 0x0000_0004
    static let attrACModTime: UInt32 = 0x0000_0008
    static let attrExtended: UInt32 = 0x8000_0000

    static let fileTypeMask: UInt32 = 0o170000
    static let directoryType: UInt32 = 0o040000
    static let regularFileType: UInt32 = 0o100000
    static let symlinkType: UInt32 = 0o120000

    let size: Int64?
    let permissions: UInt32?
    let modifiedTime: UInt32?

    var isDirectory: Bool {
        guard let permissions else { return false }
        return (permissions & Self.fileTypeMask) == Self.directoryType
    }

    var isSymlink: Bool {
        guard let permissions else { return false }
        return (permissions & Self.fileTypeMask) == Self.symlinkType
    }

    var isRegularFile: Bool {
        guard let permissions else { return false }
        return (permissions & Self.fileTypeMask) == Self.regularFileType
    }

    var versionToken: String? {
        modifiedTime.map { String($0) }
    }
}

struct SFTPDirectoryEntry: Sendable {
    let filename: String
    let longname: String
    let attributes: SFTPFileAttributes

    var isSymlink: Bool {
        attributes.isSymlink || longname.first == "l"
    }

    var isDirectory: Bool {
        if attributes.permissions != nil { return attributes.isDirectory }
        return longname.first == "d"
    }

    var isRegularFile: Bool {
        if attributes.permissions != nil { return attributes.isRegularFile }
        return longname.first == "-"
    }
}

struct SFTPPacketWriter {
    private(set) var bytes = Data()

    mutating func writeUInt8(_ value: UInt8) {
        bytes.append(value)
    }

    mutating func writeUInt32(_ value: UInt32) {
        var big = value.bigEndian
        Swift.withUnsafeBytes(of: &big) { bytes.append(contentsOf: $0) }
    }

    mutating func writeUInt64(_ value: UInt64) {
        var big = value.bigEndian
        Swift.withUnsafeBytes(of: &big) { bytes.append(contentsOf: $0) }
    }

    mutating func writeData(_ value: Data) {
        writeUInt32(UInt32(value.count))
        bytes.append(value)
    }

    mutating func writeString(_ value: String) {
        writeData(Data(value.utf8))
    }

    static func encode(type: UInt8, build: (inout SFTPPacketWriter) -> Void) -> Data {
        var body = SFTPPacketWriter()
        body.writeUInt8(type)
        build(&body)
        var frame = SFTPPacketWriter()
        frame.writeUInt32(UInt32(body.bytes.count))
        frame.bytes.append(body.bytes)
        return frame.bytes
    }
}

struct SFTPPacketReader {
    private let data: Data
    private(set) var offset = 0

    init(_ data: Data) {
        self.data = data
    }

    var remainingBytes: Int { data.count - offset }

    mutating func readUInt8() throws -> UInt8 {
        guard offset + 1 <= data.count else { throw SFTPError.unsupportedProtocol }
        let value = data[data.startIndex + offset]
        offset += 1
        return value
    }

    mutating func readUInt32() throws -> UInt32 {
        guard offset + 4 <= data.count else { throw SFTPError.unsupportedProtocol }
        let value = Self.decodeUInt32(from: data, offset: offset)
        offset += 4
        return value
    }

    static func decodeUInt32(from data: Data, offset: Int) -> UInt32 {
        let base = data.startIndex + offset
        let b0 = UInt32(data[base]) << 24
        let b1 = UInt32(data[base + 1]) << 16
        let b2 = UInt32(data[base + 2]) << 8
        let b3 = UInt32(data[base + 3])
        return b0 | b1 | b2 | b3
    }

    mutating func readUInt64() throws -> UInt64 {
        guard offset + 8 <= data.count else { throw SFTPError.unsupportedProtocol }
        let base = data.startIndex + offset
        var value: UInt64 = 0
        for index in 0..<8 {
            value = (value << 8) | UInt64(data[base + index])
        }
        offset += 8
        return value
    }

    mutating func readData() throws -> Data {
        let count = Int(try readUInt32())
        guard count >= 0, offset + count <= data.count else { throw SFTPError.unsupportedProtocol }
        let start = data.startIndex + offset
        let slice = data.subdata(in: start..<(start + count))
        offset += count
        return slice
    }

    mutating func readString() throws -> String {
        let bytes = try readData()
        guard let text = String(data: bytes, encoding: .utf8) else {
            throw SFTPError.unsupportedProtocol
        }
        return text
    }

    mutating func readAttributes() throws -> SFTPFileAttributes {
        let flags = try readUInt32()
        var size: Int64?
        var permissions: UInt32?
        var modifiedTime: UInt32?
        if flags & SFTPFileAttributes.attrSize != 0 {
            let rawSize = try readUInt64()
            size = rawSize <= UInt64(Int64.max) ? Int64(rawSize) : nil
        }
        if flags & SFTPFileAttributes.attrUIDGID != 0 {
            _ = try readUInt32()
            _ = try readUInt32()
        }
        if flags & SFTPFileAttributes.attrPermissions != 0 {
            permissions = try readUInt32()
        }
        if flags & SFTPFileAttributes.attrACModTime != 0 {
            _ = try readUInt32()
            modifiedTime = try readUInt32()
        }
        if flags & SFTPFileAttributes.attrExtended != 0 {
            let count = try readUInt32()
            guard count <= 256 else { throw SFTPError.limitExceeded }
            for _ in 0..<count {
                _ = try readData()
                _ = try readData()
            }
        }
        return SFTPFileAttributes(size: size, permissions: permissions, modifiedTime: modifiedTime)
    }
}

enum SFTPPathResolver {
    static func basePOSIXPath(for scope: WebDAVScope) -> String {
        let display = scope.basePathDisplay
        return display.isEmpty ? "/" : "/" + display
    }

    static func intermediatePOSIXPaths(for relativePath: DAVPath, basePath: String) throws -> [String] {
        let decodedBaseSegments = basePath
            .split(separator: "/", omittingEmptySubsequences: true)
            .map(String.init)
        let decodedRelative = try relativePath.encodedSegments.map { raw -> String in
            guard let decoded = raw.removingPercentEncoding,
                  !decoded.isEmpty,
                  decoded != ".",
                  decoded != "..",
                  !decoded.contains("/"),
                  !decoded.contains("\\"),
                  !decoded.contains("\0") else {
                throw SFTPError.invalidAddress
            }
            return decoded
        }
        guard !decodedRelative.isEmpty else { return [] }
        var prefixes: [String] = []
        var running = decodedBaseSegments
        // Exclude the leaf itself; callers check all intermediate folders under root.
        for segment in decodedRelative.dropLast() {
            running.append(segment)
            prefixes.append("/" + running.joined(separator: "/"))
        }
        return prefixes
    }

    static func remotePOSIXPath(for relativePath: DAVPath, root: DAVPath = try! DAVPath(), basePath: String) throws -> String {
        guard relativePath.isWithin(root) else { throw SFTPError.outsideRoot }
        let decodedBaseSegments = basePath
            .split(separator: "/", omittingEmptySubsequences: true)
            .map(String.init)
        let decodedRelative = try relativePath.encodedSegments.map { raw -> String in
            guard let decoded = raw.removingPercentEncoding,
                  !decoded.isEmpty,
                  decoded != ".",
                  decoded != "..",
                  !decoded.contains("/"),
                  !decoded.contains("\\"),
                  !decoded.contains("\0") else {
                throw SFTPError.invalidAddress
            }
            return decoded
        }
        let combined = decodedBaseSegments + decodedRelative
        return combined.isEmpty ? "/" : "/" + combined.joined(separator: "/")
    }
}

actor SFTPV3Session {
    private static let maximumPacketBytes = 4 * 1024 * 1024
    private static let maximumDirectoryEntries = 100_000
    static let maximumChunkBytes = 128 * 1024

    private let stream: any SFTPSubsystemStream
    private var buffer = Data()
    private var nextRequestID: UInt32 = 1
    private var closed = false
    private var operationTail: Task<Void, Never>?

    init(stream: any SFTPSubsystemStream) {
        self.stream = stream
    }

    private func enqueue<T: Sendable>(_ operation: @escaping @Sendable () async throws -> T) async throws -> T {
        try Task.checkCancellation()
        let previous = operationTail
        let current = Task<Result<T, Error>, Never> {
            await previous?.value
            if Task.isCancelled { return .failure(CancellationError()) }
            do {
                return .success(try await operation())
            } catch {
                return .failure(error)
            }
        }
        operationTail = Task { _ = await current.value }
        return try await withTaskCancellationHandler {
            try await current.value.get()
        } onCancel: {
            current.cancel()
        }
    }

    func verifyNoSymlinkComponents(_ ancestorPaths: [String]) async throws {
        for ancestor in ancestorPaths {
            try Task.checkCancellation()
            let attrs = try await lstat(ancestor)
            guard !attrs.isSymlink else { throw SFTPError.outsideRoot }
            if attrs.permissions != nil {
                guard attrs.isDirectory else { throw SFTPError.notFound }
            }
        }
    }

    func open() async throws {
        let initPacket = SFTPPacketWriter.encode(type: SFTPPacketType.initiate) {
            $0.writeUInt32(3)
        }
        try await stream.write(initPacket)
        let (type, body) = try await receivePacket()
        guard type == SFTPPacketType.version else {
            throw SFTPError.unsupportedProtocol
        }
        var reader = SFTPPacketReader(body)
        let version = try reader.readUInt32()
        guard version >= 3 else {
            throw SFTPError.unsupportedProtocol
        }
    }

    func closeSession() async {
        guard !closed else { return }
        closed = true
        await stream.close()
    }

    func lstat(_ path: String) async throws -> SFTPFileAttributes {
        let requestID = allocateID()
        let packet = SFTPPacketWriter.encode(type: SFTPPacketType.lstat) {
            $0.writeUInt32(requestID)
            $0.writeString(path)
        }
        let (type, body) = try await performRequest(id: requestID, packet: packet)
        switch type {
        case SFTPPacketType.attrs:
            var reader = SFTPPacketReader(body)
            return try reader.readAttributes()
        case SFTPPacketType.status:
            throw try decodeStatusError(body)
        default:
            throw SFTPError.unsupportedProtocol
        }
    }

    func fstat(_ handle: Data) async throws -> SFTPFileAttributes {
        let requestID = allocateID()
        let packet = SFTPPacketWriter.encode(type: SFTPPacketType.fstat) {
            $0.writeUInt32(requestID)
            $0.writeData(handle)
        }
        let (type, body) = try await performRequest(id: requestID, packet: packet)
        switch type {
        case SFTPPacketType.attrs:
            var reader = SFTPPacketReader(body)
            return try reader.readAttributes()
        case SFTPPacketType.status:
            throw try decodeStatusError(body)
        default:
            throw SFTPError.unsupportedProtocol
        }
    }

    func listDirectory(_ path: String) async throws -> [SFTPDirectoryEntry] {
        let attrs = try await lstat(path)
        guard !attrs.isSymlink else { throw SFTPError.outsideRoot }
        if attrs.permissions != nil {
            guard attrs.isDirectory else { throw SFTPError.notFound }
        }
        let handle = try await openDirectory(path)
        var results: [SFTPDirectoryEntry] = []
        do {
            while let batch = try await readDirectoryBatch(handle) {
                for entry in batch {
                    if entry.filename == "." || entry.filename == ".." { continue }
                    if entry.filename.contains("/") || entry.filename.contains("\0") { continue }
                    if entry.isSymlink { continue }
                    guard results.count < Self.maximumDirectoryEntries else {
                        throw SFTPError.limitExceeded
                    }
                    results.append(entry)
                }
            }
            try? await closeHandle(handle)
            return results
        } catch {
            try? await closeHandle(handle)
            throw error
        }
    }

    func openReadOnly(_ path: String) async throws -> Data {
        let requestID = allocateID()
        let packet = SFTPPacketWriter.encode(type: SFTPPacketType.open) {
            $0.writeUInt32(requestID)
            $0.writeString(path)
            $0.writeUInt32(SFTPOpenFlags.read)
            $0.writeUInt32(0) // empty ATTRS
        }
        let (type, body) = try await performRequest(id: requestID, packet: packet)
        switch type {
        case SFTPPacketType.handle:
            var reader = SFTPPacketReader(body)
            return try reader.readData()
        case SFTPPacketType.status:
            throw try decodeStatusError(body)
        default:
            throw SFTPError.unsupportedProtocol
        }
    }

    func readChunk(handle: Data, offset: Int64, length: Int) async throws -> Data? {
        guard offset >= 0, length > 0 else { return Data() }
        let requestID = allocateID()
        let clampedLength = UInt32(min(length, Self.maximumChunkBytes))
        let packet = SFTPPacketWriter.encode(type: SFTPPacketType.read) {
            $0.writeUInt32(requestID)
            $0.writeData(handle)
            $0.writeUInt64(UInt64(offset))
            $0.writeUInt32(clampedLength)
        }
        let (type, body) = try await performRequest(id: requestID, packet: packet)
        switch type {
        case SFTPPacketType.data:
            var reader = SFTPPacketReader(body)
            return try reader.readData()
        case SFTPPacketType.status:
            var reader = SFTPPacketReader(body)
            let code = try reader.readUInt32()
            if code == SFTPStatusCode.eof { return nil }
            throw mapStatusCode(code)
        default:
            throw SFTPError.unsupportedProtocol
        }
    }

    func closeHandle(_ handle: Data) async throws {
        guard !closed else { return }
        let requestID = allocateID()
        let packet = SFTPPacketWriter.encode(type: SFTPPacketType.close) {
            $0.writeUInt32(requestID)
            $0.writeData(handle)
        }
        let (type, body) = try await performRequest(id: requestID, packet: packet)
        guard type == SFTPPacketType.status else {
            throw SFTPError.unsupportedProtocol
        }
        var reader = SFTPPacketReader(body)
        let code = try reader.readUInt32()
        if code != SFTPStatusCode.ok && code != SFTPStatusCode.eof {
            throw mapStatusCode(code)
        }
    }

    func readWholeSmallFile(_ path: String, expectedVersion: (size: Int64?, modified: String?)?, maximumBytes: Int) async throws -> Data {
        let initialAttrs = try await lstat(path)
        guard !initialAttrs.isSymlink, !initialAttrs.isDirectory else { throw SFTPError.notFound }
        if let expectedVersion {
            if let expectedSize = expectedVersion.size, let actualSize = initialAttrs.size, expectedSize != actualSize {
                throw SFTPError.staleFile
            }
            if let expectedMod = expectedVersion.modified, let actualMod = initialAttrs.versionToken, expectedMod != actualMod {
                throw SFTPError.staleFile
            }
        }
        if let size = initialAttrs.size, size > maximumBytes {
            throw SFTPError.limitExceeded
        }

        let handle = try await openReadOnly(path)
        do {
            let openedAttrs = try await fstat(handle)
            guard initialAttrs.size == nil || openedAttrs.size == initialAttrs.size,
                  initialAttrs.versionToken == nil || openedAttrs.versionToken == initialAttrs.versionToken else {
                throw SFTPError.staleFile
            }
            var data = Data()
            var offset: Int64 = 0
            while true {
                let remainingAllowance = (maximumBytes + 1) - data.count
                let requestLength = min(Self.maximumChunkBytes, max(1, remainingAllowance))
                guard let chunk = try await readChunk(handle: handle, offset: offset, length: requestLength) else {
                    break
                }
                if chunk.isEmpty { break }
                guard data.count + chunk.count <= maximumBytes else {
                    throw SFTPError.limitExceeded
                }
                data.append(chunk)
                offset += Int64(chunk.count)
            }
            let finalAttrs = try await fstat(handle)
            guard openedAttrs.size == finalAttrs.size,
                  openedAttrs.versionToken == finalAttrs.versionToken,
                  finalAttrs.size == nil || Int64(data.count) == finalAttrs.size else {
                throw SFTPError.staleFile
            }
            try? await closeHandle(handle)
            return data
        } catch {
            try? await closeHandle(handle)
            throw error
        }
    }

    private func openDirectory(_ path: String) async throws -> Data {
        let requestID = allocateID()
        let packet = SFTPPacketWriter.encode(type: SFTPPacketType.openDir) {
            $0.writeUInt32(requestID)
            $0.writeString(path)
        }
        let (type, body) = try await performRequest(id: requestID, packet: packet)
        switch type {
        case SFTPPacketType.handle:
            var reader = SFTPPacketReader(body)
            return try reader.readData()
        case SFTPPacketType.status:
            throw try decodeStatusError(body)
        default:
            throw SFTPError.unsupportedProtocol
        }
    }

    private func readDirectoryBatch(_ handle: Data) async throws -> [SFTPDirectoryEntry]? {
        let requestID = allocateID()
        let packet = SFTPPacketWriter.encode(type: SFTPPacketType.readDir) {
            $0.writeUInt32(requestID)
            $0.writeData(handle)
        }
        let (type, body) = try await performRequest(id: requestID, packet: packet)
        switch type {
        case SFTPPacketType.name:
            var reader = SFTPPacketReader(body)
            let count = Int(try reader.readUInt32())
            guard count <= 10_000 else { throw SFTPError.limitExceeded }
            var entries: [SFTPDirectoryEntry] = []
            entries.reserveCapacity(count)
            for _ in 0..<count {
                let filename = try reader.readString()
                let longname = try reader.readString()
                let attrs = try reader.readAttributes()
                entries.append(SFTPDirectoryEntry(filename: filename, longname: longname, attributes: attrs))
            }
            return entries
        case SFTPPacketType.status:
            var reader = SFTPPacketReader(body)
            let code = try reader.readUInt32()
            if code == SFTPStatusCode.eof { return nil }
            throw mapStatusCode(code)
        default:
            throw SFTPError.unsupportedProtocol
        }
    }

    private func allocateID() -> UInt32 {
        defer { nextRequestID &+= 1 }
        return nextRequestID
    }

    private func decodeStatusError(_ data: Data) throws -> SFTPError {
        var reader = SFTPPacketReader(data)
        let code = try reader.readUInt32()
        return mapStatusCode(code)
    }

    private func mapStatusCode(_ code: UInt32) -> SFTPError {
        switch code {
        case SFTPStatusCode.noSuchFile:
            return .notFound
        case SFTPStatusCode.permissionDenied:
            return .permissionDenied
        case SFTPStatusCode.opUnsupported:
            return .unsupportedProtocol
        default:
            return .unreachable
        }
    }

    private func performRequest(id: UInt32, packet: Data) async throws -> (UInt8, Data) {
        try await enqueue {
            try await self.performRequestSerialized(id: id, packet: packet)
        }
    }

    private func performRequestSerialized(id: UInt32, packet: Data) async throws -> (UInt8, Data) {
        try Task.checkCancellation()
        try await stream.write(packet)
        let (type, body) = try await receivePacket()
        var reader = SFTPPacketReader(body)
        let responseID = try reader.readUInt32()
        guard responseID == id else {
            throw SFTPError.unsupportedProtocol
        }
        let remainder = Data(body.dropFirst(4))
        return (type, remainder)
    }

    private func receivePacket() async throws -> (UInt8, Data) {
        while buffer.count < 4 {
            try Task.checkCancellation()
            guard let chunk = try await stream.readChunk(), !chunk.isEmpty else {
                throw SFTPError.unreachable
            }
            buffer.append(chunk)
        }
        let length = Int(SFTPPacketReader.decodeUInt32(from: buffer, offset: 0))
        guard length >= 1, length <= Self.maximumPacketBytes else {
            throw SFTPError.limitExceeded
        }
        let total = 4 + length
        while buffer.count < total {
            try Task.checkCancellation()
            guard let chunk = try await stream.readChunk(), !chunk.isEmpty else {
                throw SFTPError.unreachable
            }
            buffer.append(chunk)
        }
        let type = buffer[buffer.startIndex + 4]
        let payloadStart = buffer.startIndex + 5
        let payloadEnd = buffer.startIndex + total
        let payload = buffer.subdata(in: payloadStart..<payloadEnd)
        buffer.removeSubrange(buffer.startIndex..<payloadEnd)
        return (type, payload)
    }
}

/// Strictly read-only SFTP directory, NFO, and artwork source bounded to a user-selected root.
public final class SFTPLibrarySource: @unchecked Sendable, ReadOnlyDirectorySource, ReadOnlyMetadataSource, ReadOnlyArtworkSource {
    private static let maximumNFOBytes = 256 * 1024

    private actor ClientActor {
        let endpoint: SFTPEndpoint
        let credential: WebDAVCredential?
        let basePath: String
        private var session: SFTPV3Session?

        init(endpoint: SFTPEndpoint, credential: WebDAVCredential?, basePath: String) {
            self.endpoint = endpoint
            self.credential = credential
            self.basePath = basePath
        }

        deinit {
            let active = session
            session = nil
            if let active {
                Task { await active.closeSession() }
            }
        }

        func list(_ directory: DAVPath) async throws -> [RemoteMediaEntry] {
            let ancestors = try SFTPPathResolver.intermediatePOSIXPaths(for: directory, basePath: basePath)
            let posixPath = try SFTPPathResolver.remotePOSIXPath(for: directory, basePath: basePath)
            let rawEntries = try await withSession { session in
                try await session.verifyNoSymlinkComponents(ancestors)
                return try await session.listDirectory(posixPath)
            }
            var mapped: [RemoteMediaEntry] = []
            mapped.reserveCapacity(rawEntries.count)
            for item in rawEntries {
                let rawDisplay = directory.displayPath.isEmpty ? item.filename : directory.displayPath + "/" + item.filename
                guard let child = try? DAVPath(rawDisplay), child.parent == directory else { continue }
                mapped.append(
                    RemoteMediaEntry(
                        path: child,
                        isDirectory: item.isDirectory,
                        size: item.isDirectory ? nil : item.attributes.size,
                        modified: item.isDirectory ? nil : item.attributes.versionToken,
                        etag: nil
                    )
                )
            }
            return mapped
        }

        func readNFO(_ path: DAVPath, root: DAVPath) async throws -> Data {
            guard path.isWithin(root),
                  path != root,
                  (path.name as NSString).pathExtension.lowercased() == "nfo" else {
                throw SFTPError.outsideRoot
            }
            let ancestors = try SFTPPathResolver.intermediatePOSIXPaths(for: path, basePath: basePath)
            let posixPath = try SFTPPathResolver.remotePOSIXPath(for: path, root: root, basePath: basePath)
            return try await withSession { session in
                try await session.verifyNoSymlinkComponents(ancestors)
                return try await session.readWholeSmallFile(posixPath, expectedVersion: nil, maximumBytes: maximumNFOBytes)
            }
        }

        func readArtwork(_ reference: LocalArtworkReference, root: DAVPath) async throws -> Data {
            guard reference.isValid(root: root) else {
                throw SFTPError.outsideRoot
            }
            let ancestors = try SFTPPathResolver.intermediatePOSIXPaths(for: reference.path, basePath: basePath)
            let posixPath = try SFTPPathResolver.remotePOSIXPath(for: reference.path, root: root, basePath: basePath)
            return try await withSession { session in
                try await session.verifyNoSymlinkComponents(ancestors)
                return try await session.readWholeSmallFile(
                    posixPath,
                    expectedVersion: (reference.size, reference.modified),
                    maximumBytes: LocalArtworkReference.maximumBytes
                )
            }
        }

        private func withSession<T>(_ operation: (SFTPV3Session) async throws -> T) async throws -> T {
            do {
                let active = try await ensureSession()
                return try await operation(active)
            } catch let error as SFTPError where Self.shouldNeverRetry(error) {
                await resetSession()
                throw error
            } catch is CancellationError {
                await resetSession()
                throw CancellationError()
            } catch SFTPError.unreachable {
                // Reconnect at most once when an idle pooled SFTP session dropped.
                await resetSession()
                let fresh = try await ensureSession()
                return try await operation(fresh)
            } catch {
                await resetSession()
                throw error
            }
        }

        private static func shouldNeverRetry(_ error: SFTPError) -> Bool {
            switch error {
            case .authenticationFailed, .hostKeyUntrusted, .hostKeyChanged, .hostKeyProbeFailed,
                 .invalidAddress, .outsideRoot, .permissionDenied, .notFound, .staleFile, .limitExceeded, .transportUnavailable:
                return true
            case .unreachable, .unsupportedProtocol, .timeout:
                return false
            }
        }

        private func ensureSession() async throws -> SFTPV3Session {
            if let session { return session }
            let stream = try await SFTPTransportRegistry.openStream(endpoint: endpoint, credential: credential)
            let created = SFTPV3Session(stream: stream)
            do {
                try await created.open()
                session = created
                return created
            } catch {
                await created.closeSession()
                throw error
            }
        }

        private func resetSession() async {
            let old = session
            session = nil
            await old?.closeSession()
        }
    }

    private let actor: ClientActor

    public init(scope: WebDAVScope, credential: WebDAVCredential?) throws {
        guard scope.isSFTP,
              let host = scope.baseURL.host,
              !host.isEmpty else {
            throw SFTPError.invalidAddress
        }
        let port = scope.baseURL.port ?? 22
        let basePath = SFTPPathResolver.basePOSIXPath(for: scope)
        actor = ClientActor(
            endpoint: SFTPEndpoint(host: host, port: port),
            credential: credential,
            basePath: basePath
        )
    }

    public func list(_ directory: DAVPath) async throws -> [RemoteMediaEntry] {
        try await actor.list(directory)
    }

    public func readNFO(_ path: DAVPath, root: DAVPath) async throws -> Data {
        try await actor.readNFO(path, root: root)
    }

    public func readArtwork(_ reference: LocalArtworkReference, root: DAVPath) async throws -> Data {
        try await actor.readArtwork(reference, root: root)
    }
}

/// One indexed video/audio file on an SFTP v3 server streamed strictly read-only via byte ranges.
public final class SFTPMediaResource: @unchecked Sendable, NetworkMediaByteReader {
    public let byteCount: Int64
    public let fileName: String

    private actor StreamWorker {
        let endpoint: SFTPEndpoint
        let credential: WebDAVCredential?
        let ancestorPaths: [String]
        let posixPath: String
        let expectedSize: Int64
        let expectedModified: String?

        private var session: SFTPV3Session?
        private var handle: Data?
        private var tail: Task<Void, Never>?

        init(
            endpoint: SFTPEndpoint,
            credential: WebDAVCredential?,
            ancestorPaths: [String],
            posixPath: String,
            expectedSize: Int64,
            expectedModified: String?
        ) {
            self.endpoint = endpoint
            self.credential = credential
            self.ancestorPaths = ancestorPaths
            self.posixPath = posixPath
            self.expectedSize = expectedSize
            self.expectedModified = expectedModified
        }

        deinit {
            let activeSession = session
            let activeHandle = handle
            session = nil
            handle = nil
            if let activeSession {
                Task {
                    if let activeHandle { try? await activeSession.closeHandle(activeHandle) }
                    await activeSession.closeSession()
                }
            }
        }

        func read(
            offset: Int64,
            count: Int,
            timing: NetworkMediaReadTimingRecorder?
        ) async throws -> Data {
            try Task.checkCancellation()
            let previous = tail
            let work = Task<Result<Data, Error>, Never> {
                await previous?.value
                if Task.isCancelled { return .failure(CancellationError()) }
                do {
                    return .success(try await self.performSerializedRead(offset: offset, count: count, timing: timing))
                } catch {
                    return .failure(error)
                }
            }
            tail = Task { _ = await work.value }
            return try await withTaskCancellationHandler {
                try await work.value.get()
            } onCancel: {
                work.cancel()
            }
        }

        private func performSerializedRead(
            offset: Int64,
            count: Int,
            timing: NetworkMediaReadTimingRecorder?
        ) async throws -> Data {
            let queueStart = Date()
            try Task.checkCancellation()
            do {
                let (activeSession, activeHandle) = try await ensureOpenVerifiedHandle()
                let readStart = Date()
                let queueWait = max(0, readStart.timeIntervalSince(queueStart))

                var collected = Data()
                collected.reserveCapacity(count)
                var currentOffset = offset
                while collected.count < count {
                    try Task.checkCancellation()
                    let wanted = count - collected.count
                    guard let chunk = try await activeSession.readChunk(
                        handle: activeHandle,
                        offset: currentOffset,
                        length: wanted
                    ), !chunk.isEmpty else {
                        throw NetworkMediaPlaybackError.staleFile
                    }
                    let usable = chunk.count > wanted ? chunk.prefix(wanted) : chunk[...]
                    collected.append(usable)
                    currentOffset += Int64(usable.count)
                }
                timing?.record(queueWait: queueWait, readTime: max(0, Date().timeIntervalSince(readStart)))
                return collected
            } catch {
                await teardown()
                throw error
            }
        }

        private func ensureOpenVerifiedHandle() async throws -> (SFTPV3Session, Data) {
            if let activeSession = session, let activeHandle = handle {
                do {
                    let attrs = try await activeSession.fstat(activeHandle)
                    try verifyFresh(attrs)
                    return (activeSession, activeHandle)
                } catch let stale as NetworkMediaPlaybackError {
                    await teardown()
                    throw stale
                } catch {
                    await teardown()
                }
            }

            let stream = try await SFTPTransportRegistry.openStream(endpoint: endpoint, credential: credential)
            let created = SFTPV3Session(stream: stream)
            do {
                try await created.open()
                do {
                    try await created.verifyNoSymlinkComponents(ancestorPaths)
                } catch SFTPError.outsideRoot {
                    throw NetworkMediaPlaybackError.staleFile
                }
                let preAttrs = try await created.lstat(posixPath)
                guard !preAttrs.isSymlink, !preAttrs.isDirectory else {
                    throw NetworkMediaPlaybackError.staleFile
                }
                try verifyFresh(preAttrs)
                let openedHandle = try await created.openReadOnly(posixPath)
                do {
                    let postAttrs = try await created.fstat(openedHandle)
                    try verifyFresh(postAttrs)
                    session = created
                    handle = openedHandle
                    return (created, openedHandle)
                } catch {
                    await Task { try? await created.closeHandle(openedHandle) }.value
                    throw error
                }
            } catch {
                await Task { await created.closeSession() }.value
                throw error
            }
        }

        private func verifyFresh(_ attrs: SFTPFileAttributes) throws {
            guard attrs.size == expectedSize else {
                throw NetworkMediaPlaybackError.staleFile
            }
            if let expectedModified, let actualModified = attrs.versionToken, actualModified != expectedModified {
                throw NetworkMediaPlaybackError.staleFile
            }
        }

        private func teardown() async {
            let activeSession = session
            let activeHandle = handle
            session = nil
            handle = nil
            if let activeSession {
                await Task {
                    if let activeHandle { try? await activeSession.closeHandle(activeHandle) }
                    await activeSession.closeSession()
                }.value
            }
        }
    }

    private let worker: StreamWorker

    public init(library: NetworkLibrary, file: RemoteMediaEntry, credential: WebDAVCredential?) throws {
        guard file.isVideo,
              file.path != library.root,
              file.path.isWithin(library.root),
              library.files.contains(file),
              let bytes = file.size,
              bytes > 0 else {
            throw NetworkMediaPlaybackError.staleFile
        }
        let scope = try WebDAVScope(storageAddress: library.address)
        guard scope.isSFTP, let host = scope.baseURL.host, !host.isEmpty else {
            throw NetworkMediaPlaybackError.unsupportedSource
        }
        let basePath = SFTPPathResolver.basePOSIXPath(for: scope)
        let ancestorPaths = try SFTPPathResolver.intermediatePOSIXPaths(for: file.path, basePath: basePath)
        let posixPath = try SFTPPathResolver.remotePOSIXPath(
            for: file.path,
            root: library.root,
            basePath: basePath
        )
        byteCount = bytes
        fileName = file.path.name
        worker = StreamWorker(
            endpoint: SFTPEndpoint(host: host, port: scope.baseURL.port ?? 22),
            credential: credential,
            ancestorPaths: ancestorPaths,
            posixPath: posixPath,
            expectedSize: bytes,
            expectedModified: file.modified
        )
    }

    public func stream(offset: Int64, count: Int64, deliver: (Data) async throws -> Void) async throws {
        try await stream(offset: offset, count: count, timing: nil, deliver: deliver)
    }

    public func stream(
        offset: Int64,
        count: Int64,
        timing: NetworkMediaReadTimingRecorder?,
        deliver: (Data) async throws -> Void
    ) async throws {
        guard offset >= 0, count > 0, offset < byteCount, count <= byteCount - offset else {
            throw NetworkMediaPlaybackError.invalidRange
        }
        var position = offset
        let end = offset + count
        while position < end {
            try Task.checkCancellation()
            let wanted = Int(min(end - position, Int64(SFTPV3Session.maximumChunkBytes)))
            let data = try await worker.read(offset: position, count: wanted, timing: timing)
            try await deliver(data)
            position += Int64(data.count)
        }
    }
}
