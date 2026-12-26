import CryptoKit
import Foundation
import Network
import UDFRead

struct ISOPlaybackPreparation {
    let playbackURL: URL
    let fileExtension: String
    let selectedPath: String
    let titleCount: Int
    var byteCount: Int64? = nil

#if os(iOS)
    /// Keep the extracted title alive for playback/PiP, then release it on
    /// normal stop or abandonment without losing the upstream watch reports.
    func makePlaybackTracker(reportingTo tracker: MediaPlaybackTracker? = nil) -> MediaPlaybackTracker {
        MediaPlaybackTracker(releaseResources: {
            ISOPlaybackAdapter.release(playbackURL)
            tracker?.releasePreparedResources()
        }) { event in
            switch event {
            case .started(let position):
                tracker?.started(positionSeconds: position)
            case .progressed(let position, let isPaused):
                tracker?.progressed(positionSeconds: position, isPaused: isPaused, force: true)
            case .stopped(let position, let failed):
                tracker?.stopped(failed: failed, positionSeconds: position)
            }
        }
    }
#endif
}

enum ISOPlaybackError: Error, Equatable {
    case invalidImage
    case rangeUnsupported
    case noPlayableTitle
    case proxyUnavailable
    case invalidResponse
}

struct ISOIndexCacheKey: Equatable, Hashable, Sendable {
    let sourceIdentity: String
    let fileSize: Int64?
    let modifiedAt: String?

    var isValid: Bool {
        let trimmed = sourceIdentity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if let fileSize, fileSize <= 0 { return false }
        return true
    }

    var fingerprint: String {
        let components = [
            sourceIdentity.trimmingCharacters(in: .whitespacesAndNewlines),
            fileSize.map(String.init) ?? "",
            modifiedAt?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        ]
        let payload = (try? JSONEncoder().encode(components)) ?? Data(components.joined(separator: "|").utf8)
        return SHA256.hash(data: payload).map { String(format: "%02x", $0) }.joined()
    }
}

/// Bounded client-side read-only cache for ISO/UDF main-title index layouts.
/// Keyed by source identity + file size + modification time; never writes to remote storage.
final class ISOIndexCache: @unchecked Sendable {
    struct Entry: Codable, Equatable {
        let fingerprint: String
        let indexFormat: String
        let selections: [ISOPlaybackSelection]
        var lastAccessedAt: TimeInterval
    }

    static let shared = ISOIndexCache()
    static let defaultMaxEntries = 64
    static let defaultTTLSeconds: TimeInterval = 30 * 24 * 60 * 60
    private static let maxStoredSegmentsPerEntry = 512

    private let lock = NSLock()
    private let storageURL: URL?
    private let maxEntries: Int
    private let ttlSeconds: TimeInterval
    private var loadedFromDisk = false
    private var entries: [String: Entry] = [:]

    init(
        storageURL: URL? = ISOIndexCache.defaultStorageURL(),
        maxEntries: Int = ISOIndexCache.defaultMaxEntries,
        ttlSeconds: TimeInterval = ISOIndexCache.defaultTTLSeconds
    ) {
        self.storageURL = storageURL
        self.maxEntries = max(maxEntries, 1)
        self.ttlSeconds = max(ttlSeconds, 60)
    }

    func load(for key: ISOIndexCacheKey?, now: Date = Date()) -> (selections: [ISOPlaybackSelection], indexFormat: String)? {
        guard let key, key.isValid else { return nil }
        let fingerprint = key.fingerprint
        let nowTimestamp = now.timeIntervalSince1970
        lock.lock()
        defer { lock.unlock() }
        loadFromDiskLockedIfNeeded(nowTimestamp: nowTimestamp)
        guard var entry = entries[fingerprint] else { return nil }
        if nowTimestamp - entry.lastAccessedAt > ttlSeconds {
            entries.removeValue(forKey: fingerprint)
            persistLocked()
            return nil
        }
        guard Self.isValidSelections(entry.selections) else {
            entries.removeValue(forKey: fingerprint)
            persistLocked()
            return nil
        }
        entry.lastAccessedAt = nowTimestamp
        entries[fingerprint] = entry
        return (entry.selections, entry.indexFormat)
    }

    func store(
        selections: [ISOPlaybackSelection],
        indexFormat: String,
        for key: ISOIndexCacheKey?,
        now: Date = Date()
    ) {
        guard let key, key.isValid, Self.isValidSelections(selections) else { return }
        let totalSegments = selections.reduce(0) { $0 + $1.segments.count }
        guard totalSegments <= Self.maxStoredSegmentsPerEntry else { return }
        let fingerprint = key.fingerprint
        let nowTimestamp = now.timeIntervalSince1970
        lock.lock()
        defer { lock.unlock() }
        loadFromDiskLockedIfNeeded(nowTimestamp: nowTimestamp)
        entries[fingerprint] = Entry(
            fingerprint: fingerprint,
            indexFormat: indexFormat,
            selections: selections,
            lastAccessedAt: nowTimestamp
        )
        pruneLocked(nowTimestamp: nowTimestamp)
        persistLocked()
    }

    private func loadFromDiskLockedIfNeeded(nowTimestamp: TimeInterval) {
        guard !loadedFromDisk else { return }
        loadedFromDisk = true
        guard let storageURL, let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([Entry].self, from: data) else { return }
        for entry in decoded where nowTimestamp - entry.lastAccessedAt <= ttlSeconds && Self.isValidSelections(entry.selections) {
            entries[entry.fingerprint] = entry
        }
        pruneLocked(nowTimestamp: nowTimestamp)
    }

    private func pruneLocked(nowTimestamp: TimeInterval) {
        entries = entries.filter { nowTimestamp - $0.value.lastAccessedAt <= ttlSeconds }
        while entries.count > maxEntries {
            guard let oldest = entries.min(by: { $0.value.lastAccessedAt < $1.value.lastAccessedAt })?.key else { break }
            entries.removeValue(forKey: oldest)
        }
    }

    private func persistLocked() {
        guard let storageURL else { return }
        let directory = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let snapshot = Array(entries.values).sorted { $0.lastAccessedAt > $1.lastAccessedAt }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: storageURL, options: .atomic)
    }

    private static func isValidSelections(_ selections: [ISOPlaybackSelection]) -> Bool {
        guard !selections.isEmpty else { return false }
        return selections.allSatisfy { selection in
            !selection.segments.isEmpty && !selection.fileExtension.isEmpty && selection.segments.allSatisfy { segment in
                segment.sourceOffset >= 0 && segment.length > 0 && segment.sourceOffset <= Int64.max - segment.length
            }
        }
    }

    private static func defaultStorageURL() -> URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ISOIndexCache", isDirectory: true)
            .appendingPathComponent("index-v1.json")
    }
}

enum ISOPlaybackAdapter {
    static func release(_ url: URL) {
        ISOPlaybackProxy.shared.unregister(url)
    }

    static func prepare(
        sourceURL: URL,
        allowsSelfSignedCertificates: Bool,
        playbackTraceID: String? = nil,
        cacheKey: ISOIndexCacheKey? = nil,
        indexCache: ISOIndexCache = .shared
    ) async throws -> ISOPlaybackPreparation {
        let started = ProcessInfo.processInfo.systemUptime
        let selections: [ISOPlaybackSelection]
        let indexFormat: String
        var indexCacheHit: Bool?
        var prepared = false
        defer {
            if !prepared {
                let cancelled = Task.isCancelled
                DiagnosticLogStore.shared.record(cancelled ? .info : .warning,
                    categoryKey: "diagnostics.category.media",
                    messageKey: "diagnostics.media.iso_prepare_incomplete", details: [
                        "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(playbackTraceID),
                        "indexCacheHit": indexCacheHit.map { $0 ? "yes" : "no" } ?? "unknown",
                        "isoIndexStatus": indexCacheHit == nil ? "indexIncomplete" : "indexReady",
                        "result": cancelled ? "cancelled" : "failed"
                    ], retainForPlayback: true)
            }
        }
        if let cached = indexCache.load(for: cacheKey) {
            selections = cached.selections
            indexFormat = cached.indexFormat
            indexCacheHit = true
        } else {
            let reader = ISOHTTPRangeReader(
                url: sourceURL,
                allowsSelfSignedCertificates: allowsSelfSignedCertificates
            )
            do {
                selections = try await ISO9660Index.load(using: reader).selections
                indexFormat = "iso9660"
            } catch ISOPlaybackError.invalidImage {
                selections = try await UDFRemoteIndex(url: sourceURL,
                    allowsSelfSignedCertificates: allowsSelfSignedCertificates).load()
                indexFormat = "udf"
            }
            indexCacheHit = false
            indexCache.store(selections: selections, indexFormat: indexFormat, for: cacheKey)
        }
        let indexFinished = ProcessInfo.processInfo.systemUptime
        try Task.checkCancellation()
        guard let selection = selections.first else {
            throw ISOPlaybackError.noPlayableTitle
        }
        let playbackURL = try await ISOPlaybackProxy.shared.register(
            sourceURL: sourceURL,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            segments: selection.segments,
            fileExtension: selection.fileExtension,
            playbackTraceID: playbackTraceID
        )
        if Task.isCancelled {
            release(playbackURL)
            throw CancellationError()
        }
        let byteCount = selection.segments.reduce(Int64(0)) { $0 + $1.length }
        let preparedAt = ProcessInfo.processInfo.systemUptime
        prepared = true
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.iso_prepared",
            details: [
                "segmentCount": String(selection.segments.count),
                "titleCount": String(selections.count),
                "virtualBytes": String(byteCount),
                "format": selection.fileExtension,
                "indexFormat": indexFormat,
                "playbackTraceID": PlaybackProxyRequestDiagnostics.safeTrace(playbackTraceID),
                "indexCacheHit": indexCacheHit == true ? "yes" : "no",
                "isoIndexStatus": cacheKey == nil ? "noCacheIdentity" : "indexed",
                "indexElapsedMs": String(Int((indexFinished - started) * 1000)),
                "proxyElapsedMs": String(Int((preparedAt - indexFinished) * 1000)),
                "preparationElapsedMs": String(Int((preparedAt - started) * 1000))
            ], retainForPlayback: true
        )
        return ISOPlaybackPreparation(
            playbackURL: playbackURL,
            fileExtension: selection.fileExtension,
            selectedPath: selection.displayPath,
            titleCount: selections.count,
            byteCount: byteCount
        )
    }
}

private class ISOTrustDelegate: NSObject, URLSessionDelegate, @unchecked Sendable {
    let trustedHost: String?
    let allowsSelfSignedCertificates: Bool

    init(trustedHost: String?, allowsSelfSignedCertificates: Bool) {
        self.trustedHost = trustedHost
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod
                == NSURLAuthenticationMethodServerTrust,
              challenge.protectionSpace.host.caseInsensitiveCompare(trustedHost ?? "") == .orderedSame,
              allowsSelfSignedCertificates else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        #if os(iOS)
        guard let credential = CertificatePinStore.shared.credential(
            for: challenge,
            expectedHost: trustedHost,
            context: TLSPinDiagnosticsContext(stage: "isoPlayback")
        ) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        completionHandler(.useCredential, credential)
        #else
        completionHandler(.performDefaultHandling, nil)
        #endif
    }
}

final class ISOHTTPRangeReader {
    let url: URL
    private let session: URLSession
    private let delegate: ISOHTTPRangeDelegate

    init(url: URL, allowsSelfSignedCertificates: Bool) {
        self.url = url
        delegate = ISOHTTPRangeDelegate(
            trustedHost: url.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates
        )
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.allowsCellularAccess = true
        configuration.allowsExpensiveNetworkAccess = true
        configuration.waitsForConnectivity = true
        session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
    }

    deinit { close() }

    func close() { session.invalidateAndCancel() }

    func read(offset: Int64, length: Int) async throws -> Data {
        try Task.checkCancellation()
        guard offset >= 0, length > 0 else { return Data() }
        let (end, overflow) = offset.addingReportingOverflow(Int64(length - 1))
        guard !overflow, length <= 64 * 1_024 * 1_024 else { throw ISOPlaybackError.invalidResponse }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("bytes=\(offset)-\(end)", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")

        let task = session.dataTask(with: request)
        let body = AsyncThrowingStream<Data, Error> { continuation in
            continuation.onTermination = { _ in task.cancel() }
            delegate.register(task, offset: offset, end: end, length: length, continuation: continuation)
        }
        task.resume()
        let data = try await body.first { _ in true }
        try Task.checkCancellation()
        guard let data else { throw ISOPlaybackError.invalidResponse }
        return data
    }
}

/// Collect URLSession's network chunks and cap the body before an upstream can
/// send a full ISO in response to a finite Range request.
private final class ISOHTTPRangeDelegate: ISOTrustDelegate, URLSessionDataDelegate, @unchecked Sendable {
    private struct Transfer {
        let offset: Int64
        let end: Int64
        let length: Int
        let continuation: AsyncThrowingStream<Data, Error>.Continuation
        var data = Data()
    }

    private let lock = NSLock()
    private var pending: [Int: Transfer] = [:]

    func register(_ task: URLSessionDataTask, offset: Int64, end: Int64, length: Int,
                  continuation: AsyncThrowingStream<Data, Error>.Continuation) {
        lock.withLock {
            pending[task.taskIdentifier] = Transfer(offset: offset, end: end, length: length, continuation: continuation)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
        let id = dataTask.taskIdentifier
        guard let transfer = lock.withLock({ pending[id] }) else { completionHandler(.cancel); return }
        let http = response as? HTTPURLResponse
        let range = http?.value(forHTTPHeaderField: "Content-Range")?.split(separator: "/", omittingEmptySubsequences: false)
        if let http, http.statusCode == 206, let range, range.count == 2,
           range[0].lowercased() == "bytes \(transfer.offset)-\(transfer.end)",
           range[1] == "*" || (Int64(range[1]).map { $0 > transfer.end } ?? false),
           http.expectedContentLength == -1 || http.expectedContentLength == Int64(transfer.length),
           http.value(forHTTPHeaderField: "Content-Encoding").map({ $0.lowercased() == "identity" }) ?? true {
            completionHandler(.allow)
        } else {
            let error: ISOPlaybackError = http?.statusCode == 200 ? .rangeUnsupported : .invalidResponse
            finish(id, error: error)
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let id = dataTask.taskIdentifier
        let overflow = lock.withLock {
            guard let count = pending[id]?.data.count, let length = pending[id]?.length else { return false }
            guard data.count <= length - count else { return true }
            pending[id]?.data.append(data)
            return false
        }
        if overflow {
            finish(id, error: ISOPlaybackError.invalidResponse)
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        finish(task.taskIdentifier, error: error)
    }

    private func finish(_ id: Int, error: Error?) {
        guard let transfer = lock.withLock({ pending.removeValue(forKey: id) }) else { return }
        if let error { transfer.continuation.finish(throwing: error) }
        else if transfer.data.count != transfer.length { transfer.continuation.finish(throwing: ISOPlaybackError.invalidResponse) }
        else {
            transfer.continuation.yield(transfer.data)
            transfer.continuation.finish()
        }
    }
}

private final class UDFRemoteIndex: @unchecked Sendable {
    let sourceURL: URL
    let session: URLSession
    let delegate: ISOTrustDelegate
    private let lock = NSLock()
    private var cancelled = false
    private var activeRequest: URLSessionDataTask?
    private var cache: [UInt32: Data] = [:]
    private var cachedBytes = 0
    private var readBytes = 0
    private var selections: [String: [ISOSegment]] = [:]
    private let deadline = Date().addingTimeInterval(30)

    init(url: URL, allowsSelfSignedCertificates: Bool) {
        sourceURL = url
        delegate = ISOTrustDelegate(trustedHost: url.host, allowsSelfSignedCertificates: allowsSelfSignedCertificates)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 8
        config.timeoutIntervalForRequest = 5
        config.waitsForConnectivity = false
        session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }

    func cancel() {
        lock.lock()
        cancelled = true
        activeRequest?.cancel()
        lock.unlock()
    }

    private var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    private var shouldStop: Bool { isCancelled || Date() >= deadline }

    private func read(lba: UInt32, buffer: UnsafeMutableRawPointer, count: UInt32) -> Int32 {
        guard !shouldStop, count > 0, count <= 8192 else { return 0 }
        let length = Int(count) * 2048
        if let data = cache[lba], data.count == length {
            data.copyBytes(to: buffer.assumingMemoryBound(to: UInt8.self), count: length)
            return Int32(count)
        }
        guard readBytes + length <= 128 * 1024 * 1024 else { return 0 }
        readBytes += length
        let offset = Int64(lba) * 2048
        var request = URLRequest(url: sourceURL)
        request.setValue("bytes=\(offset)-\(offset + Int64(length) - 1)", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let done = DispatchSemaphore(value: 0)
        let result = UDFReadResult()
        let task = session.dataTask(with: request) { data, response, _ in
            if let response = response as? HTTPURLResponse,
               response.statusCode == 206,
               response.value(forHTTPHeaderField: "Content-Range")?.hasPrefix("bytes \(offset)-\(offset + Int64(length) - 1)/") == true,
               let data, data.count == length { result.data = data }
            done.signal()
        }
        lock.lock()
        activeRequest = task
        if cancelled { task.cancel() } else { task.resume() }
        lock.unlock()
        defer {
            lock.lock()
            activeRequest = nil
            lock.unlock()
        }
        guard done.wait(timeout: .now() + 9) == .success, let data = result.data else {
            task.cancel()
            return 0
        }
        if cache[lba] == nil, cachedBytes + data.count <= 32 * 1024 * 1024 {
            cache[lba] = data
            cachedBytes += data.count
        }
        data.copyBytes(to: buffer.assumingMemoryBound(to: UInt8.self), count: length)
        return Int32(count)
    }

    func load() async throws -> [ISOPlaybackSelection] {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    defer { self.session.invalidateAndCancel() }
                    let context = Unmanaged.passUnretained(self).toOpaque()
                    let count = nastart_udf_scan(context, { context, lba, buffer, count in
                        guard let context, let buffer else { return 0 }
                        return Unmanaged<UDFRemoteIndex>.fromOpaque(context).takeUnretainedValue()
                            .read(lba: lba, buffer: buffer, count: count)
                    }, { context in
                        guard let context else { return 1 }
                        let owner = Unmanaged<UDFRemoteIndex>.fromOpaque(context).takeUnretainedValue()
                        return owner.shouldStop ? 1 : 0
                    }, { context, path, offset, length in
                        guard let context, let path else { return }
                        let owner = Unmanaged<UDFRemoteIndex>.fromOpaque(context).takeUnretainedValue()
                        owner.selections[String(cString: path), default: []].append(
                            ISOSegment(sourceOffset: offset, length: length))
                    })
                    if self.isCancelled {
                        continuation.resume(throwing: CancellationError())
                        return
                    }
                    guard count > 0 else {
                        continuation.resume(throwing: ISOPlaybackError.noPlayableTitle)
                        return
                    }
                    let selections = self.selections.map { path, segments in
                        ISOPlaybackSelection(segments: segments, fileExtension: "m2ts", displayPath: path)
                    }.sorted { lhs, rhs in
                        lhs.segments.reduce(Int64(0)) { $0 + $1.length }
                            > rhs.segments.reduce(Int64(0)) { $0 + $1.length }
                    }
                    continuation.resume(returning: selections)
                }
            }
        } onCancel: { self.cancel() }
    }
}

private final class UDFReadResult: @unchecked Sendable {
    var data: Data?
}

struct ISOSegment: Codable, Equatable, Sendable {
    let sourceOffset: Int64
    let length: Int64
}

struct ISOPlaybackSelection: Codable, Equatable, Sendable {
    let segments: [ISOSegment]
    let fileExtension: String
    let displayPath: String
}

private struct ISOFileEntry {
    let path: String
    let name: String
    let extent: UInt32
    let size: UInt32
    let isDirectory: Bool
}

private struct ISO9660Index {
    static let sectorSize = 2_048
    let files: [ISOFileEntry]
    let selections: [ISOPlaybackSelection]

    var preferredPlaybackSelection: ISOPlaybackSelection? { selections.first }
    var playableSelectionCount: Int { selections.count }

    static func load(using reader: ISOHTTPRangeReader) async throws -> ISO9660Index {
        let descriptor = try await reader.read(offset: Int64(16 * sectorSize), length: sectorSize)
        guard descriptor.count == sectorSize,
              descriptor[0] == 1,
              String(data: descriptor.subdata(in: 1..<6), encoding: .ascii) == "CD001" else {
            throw ISOPlaybackError.invalidImage
        }
        guard let root = directoryRecord(in: descriptor, at: 156, parentPath: "") else {
            throw ISOPlaybackError.invalidImage
        }
        var files: [ISOFileEntry] = []
        var visited = Set<UInt32>()
        try await enumerate(
            directory: root,
            reader: reader,
            depth: 0,
            visited: &visited,
            files: &files
        )
        let selections = makeSelections(from: files)
        return ISO9660Index(files: files, selections: selections)
    }

    private static func enumerate(
        directory: ISOFileEntry,
        reader: ISOHTTPRangeReader,
        depth: Int,
        visited: inout Set<UInt32>,
        files: inout [ISOFileEntry]
    ) async throws {
        guard depth <= 8,
              files.count < 5_000,
              visited.insert(directory.extent).inserted else { return }
        let byteCount = Int(directory.size)
        guard byteCount > 0, byteCount <= 64 * 1_024 * 1_024 else {
            throw ISOPlaybackError.invalidImage
        }
        let data = try await reader.read(
            offset: Int64(directory.extent) * Int64(sectorSize),
            length: byteCount
        )
        var offset = 0
        var childDirectories: [ISOFileEntry] = []
        while offset < data.count {
            let recordLength = Int(data[offset])
            if recordLength == 0 {
                offset = min(((offset / sectorSize) + 1) * sectorSize, data.count)
                continue
            }
            guard offset + recordLength <= data.count else { break }
            if let entry = directoryRecord(
                in: data,
                at: offset,
                parentPath: directory.path
            ), entry.name != ".", entry.name != ".." {
                if entry.isDirectory {
                    childDirectories.append(entry)
                } else {
                    files.append(entry)
                }
            }
            offset += recordLength
        }
        for child in childDirectories {
            try await enumerate(
                directory: child,
                reader: reader,
                depth: depth + 1,
                visited: &visited,
                files: &files
            )
        }
    }

    private static func directoryRecord(
        in data: Data,
        at offset: Int,
        parentPath: String
    ) -> ISOFileEntry? {
        guard offset >= 0, offset + 34 <= data.count else { return nil }
        let recordLength = Int(data[offset])
        guard recordLength >= 34, offset + recordLength <= data.count else { return nil }
        let nameLength = Int(data[offset + 32])
        guard nameLength > 0, offset + 33 + nameLength <= data.count else { return nil }
        let rawName = data.subdata(in: (offset + 33)..<(offset + 33 + nameLength))
        let name: String
        if nameLength == 1, rawName[0] == 0 {
            name = "."
        } else if nameLength == 1, rawName[0] == 1 {
            name = ".."
        } else {
            name = (String(data: rawName, encoding: .ascii) ?? "")
                .replacingOccurrences(of: ";1", with: "", options: [.caseInsensitive])
        }
        guard !name.isEmpty else { return nil }
        let path = parentPath.isEmpty ? "/\(name)" : "\(parentPath)/\(name)"
        return ISOFileEntry(
            path: path,
            name: name,
            extent: littleEndianUInt32(data, offset + 2),
            size: littleEndianUInt32(data, offset + 10),
            isDirectory: data[offset + 25] & 0x02 != 0
        )
    }

    private static func littleEndianUInt32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
            | UInt32(data[offset + 1]) << 8
            | UInt32(data[offset + 2]) << 16
            | UInt32(data[offset + 3]) << 24
    }

    private static func makeSelections(from files: [ISOFileEntry]) -> [ISOPlaybackSelection] {
        var results: [ISOPlaybackSelection] = []
        let dvdPattern = try? NSRegularExpression(pattern: #"^VTS_(\d{2})_(\d)\.VOB$"#)
        var dvdGroups: [String: [(part: Int, file: ISOFileEntry)]] = [:]
        for file in files where file.path.uppercased().contains("/VIDEO_TS/") {
            let name = file.name.uppercased()
            let range = NSRange(name.startIndex..<name.endIndex, in: name)
            guard let match = dvdPattern?.firstMatch(in: name, range: range),
                  match.numberOfRanges == 3,
                  let titleRange = Range(match.range(at: 1), in: name),
                  let partRange = Range(match.range(at: 2), in: name),
                  let part = Int(name[partRange]), part > 0 else { continue }
            dvdGroups[String(name[titleRange]), default: []].append((part, file))
        }
        let dvdSelections = dvdGroups.values.compactMap { group -> ISOPlaybackSelection? in
            let sorted = group.sorted { $0.part < $1.part }
            guard let first = sorted.first else { return nil }
            return ISOPlaybackSelection(
                segments: sorted.map {
                    ISOSegment(sourceOffset: Int64($0.file.extent) * Int64(sectorSize), length: Int64($0.file.size))
                },
                fileExtension: "vob",
                displayPath: first.file.path
            )
        }
        results.append(contentsOf: dvdSelections.sorted { totalBytes($0) > totalBytes($1) })

        let playableExtensions: Set<String> = [
            "mp4", "m4v", "mov", "mkv", "avi", "webm", "ts", "m2ts", "mts",
            "mpeg", "mpg", "vob", "flv", "wmv", "rmvb", "ogv", "mxf"
        ]
        let alreadySelected = Set(results.flatMap { $0.segments.map(\.sourceOffset) })
        let dataSelections = files.compactMap { file -> ISOPlaybackSelection? in
            let ext = (file.name as NSString).pathExtension.lowercased()
            let sourceOffset = Int64(file.extent) * Int64(sectorSize)
            guard playableExtensions.contains(ext), !alreadySelected.contains(sourceOffset) else { return nil }
            return ISOPlaybackSelection(
                segments: [ISOSegment(sourceOffset: sourceOffset, length: Int64(file.size))],
                fileExtension: ext,
                displayPath: file.path
            )
        }
        results.append(contentsOf: dataSelections.sorted { totalBytes($0) > totalBytes($1) })
        return results
    }

    private static func totalBytes(_ selection: ISOPlaybackSelection) -> Int64 {
        selection.segments.reduce(0) { $0 + $1.length }
    }
}

private struct ISOProxyResource {
    let reader: ISOHTTPRangeReader
    let segments: [ISOSegment]
    let fileExtension: String
    let totalLength: Int64
    let localPort: NWEndpoint.Port
    let playbackTraceID: String?
}

final class ISOPlaybackProxy: @unchecked Sendable {
    static let shared = ISOPlaybackProxy()

    private let queue = DispatchQueue(label: "com.changliwen.nastart.iso-proxy")
    private let coldStartTracer: PlaybackColdStartTracer

    init(coldStartTracer: PlaybackColdStartTracer = .shared) {
        self.coldStartTracer = coldStartTracer
    }
    private var listener: NWListener?
    private var port: NWEndpoint.Port?
    private var resources: [String: ISOProxyResource] = [:]
    private struct Connection {
        let socket: NWConnection
        var token: String?
        var transfer: Task<Void, Never>?

        func close() {
            transfer?.cancel()
            socket.cancel()
        }
    }

    private var connections: [ObjectIdentifier: Connection] = [:]
    private var listenerWaiters: [(Result<NWEndpoint.Port, Error>) -> Void] = []
    private var pendingRegistrations = 0
    private var idleStop: UUID?
    #if DEBUG
    // Accessed on the proxy queue. A transfer retains its starting phase even
    // when the next seek starts before the upstream response or cancellation.
    final class SeekRangeTrace {
        let id: String
        let generation: String
        let phase: String
        let log: (String, [String: String]) -> Void
        private let started = ProcessInfo.processInfo.systemUptime
        private var requested = 0
        private var completed = 0
        private var outcomes: [String: Int] = [:]
        private var requestSeconds: TimeInterval = 0
        private var end: (reason: String, time: TimeInterval)?

        init(id: String, generation: String, phase: String, log: @escaping (String, [String: String]) -> Void) {
            self.id = id
            self.generation = generation
            self.phase = phase
            self.log = log
        }

        private var identity: [String: String] { ["id": id, "generation": generation, "phase": phase] }

        func begin(virtual: Int64, source: Int64, count: Int) -> (time: TimeInterval, sample: [String: String]?) {
            requested += 1
            let time = ProcessInfo.processInfo.systemUptime
            guard requested <= 6 else { return (time, nil) }
            let fields = identity.merging(["request": String(requested), "virtualOffset": String(virtual),
                "sourceOffset": String(source), "count": String(count)]) { _, new in new }
            log("rangeStarted", fields)
            return (time, fields)
        }

        func complete(_ ticket: (time: TimeInterval, sample: [String: String]?), error: Error?) {
            let elapsed = ProcessInfo.processInfo.systemUptime - ticket.time
            let reason = Self.reason(for: error)
            completed += 1
            requestSeconds += elapsed
            outcomes[reason, default: 0] += 1
            if var fields = ticket.sample {
                fields["reason"] = reason
                fields["requestMs"] = String(elapsed * 1000)
                log(error == nil ? "rangeReturned" : "rangeFailed", fields)
            }
            if let end, completed == requested { report(end, final: true) }
        }

        func seal(reason: String) {
            let end = (reason, ProcessInfo.processInfo.systemUptime)
            self.end = end
            report(end, final: completed == requested)
        }

        private func report(_ end: (reason: String, time: TimeInterval), final: Bool) {
            let result = identity.merging(["reason": end.reason, "final": String(final),
                "phaseMs": String((end.time - started) * 1000), "sumRequestMs": String(requestSeconds * 1000),
                "requested": String(requested), "completed": String(completed),
                "pending": String(requested - completed), "returned": String(outcomes["returned", default: 0]),
                "cancelled": String(outcomes["cancelledTask", default: 0] + outcomes["cancelledURLSession", default: 0]),
                "timedOut": String(outcomes["urlSessionTimedOut", default: 0]),
                "outcomes": outcomes.keys.sorted().map { "\($0)=\(outcomes[$0, default: 0])" }.joined(separator: ",")
            ]) { _, new in new }
            log("rangePhaseSummary", result)
        }

        private static func reason(for error: Error?) -> String {
            guard let error else { return "returned" }
            if error is CancellationError { return "cancelledTask" }
            if let error = error as? ISOPlaybackError { return String(describing: error) }
            let code = error as NSError
            if code.domain == NSURLErrorDomain {
                switch code.code {
                case NSURLErrorCancelled: return "cancelledURLSession"
                case NSURLErrorTimedOut: return "urlSessionTimedOut"
                default: return "urlSession_\(code.code)"
                }
            }
            return "other_\(code.code)"
        }
    }
    private var seekRangeTraces: [String: SeekRangeTrace] = [:]

    func traceSeekRange(for url: URL, event: String, fields: [String: String], log: @escaping (String, [String: String]) -> Void) {
        guard event == "nativeSeekStarted" || event == "demuxSeek" || event == "firstPCMDequeued",
              url.host == "127.0.0.1", url.path.hasPrefix("/iso/"),
              let id = fields["id"], let generation = fields["generation"] else { return }
        let token = url.deletingPathExtension().lastPathComponent
        queue.sync {
            guard resources[token] != nil else { return }
            switch event {
            case "nativeSeekStarted":
                seekRangeTraces[token]?.seal(reason: "superseded")
                seekRangeTraces[token] = SeekRangeTrace(id: id, generation: generation, phase: "demux", log: log)
            case "demuxSeek" where seekRangeTraces[token]?.id == id:
                let succeeded = fields["result"].flatMap(Int.init).map { $0 >= 0 } == true
                seekRangeTraces[token]?.seal(reason: succeeded ? "demuxComplete" : "demuxFailed")
                seekRangeTraces[token] = succeeded ? SeekRangeTrace(id: id, generation: generation, phase: "supply", log: log) : nil
            case "firstPCMDequeued" where seekRangeTraces[token]?.id == id:
                seekRangeTraces.removeValue(forKey: token)?.seal(reason: "firstPCM")
            default: break
            }
        }
    }
    #endif

    deinit {
        listener?.cancel()
        for connection in connections.values { connection.close() }
    }

    func unregister(_ url: URL) {
        guard url.host == "127.0.0.1", url.path.hasPrefix("/iso/") else { return }
        let token = url.deletingPathExtension().lastPathComponent
        queue.async {
            guard let resource = self.resources[token], url.port == Int(resource.localPort.rawValue) else { return }
            self.resources[token] = nil
            #if DEBUG
            self.seekRangeTraces.removeValue(forKey: token)?.seal(reason: "resourceClosed")
            #endif
            resource.reader.close()
            for (id, connection) in self.connections where connection.token == token {
                self.connections.removeValue(forKey: id)
                connection.close()
            }
            self.recordResources("diagnostics.media.iso_resource_released")
            self.scheduleIdleStop()
        }
    }

    func register(
        sourceURL: URL,
        allowsSelfSignedCertificates: Bool,
        segments: [ISOSegment],
        fileExtension: String,
        playbackTraceID: String? = nil
    ) async throws -> URL {
        try Task.checkCancellation()
        var totalLength: Int64 = 0
        for segment in segments {
            guard segment.sourceOffset >= 0, segment.length > 0,
                  segment.sourceOffset <= Int64.max - segment.length,
                  totalLength <= Int64.max - segment.length else { throw ISOPlaybackError.invalidImage }
            totalLength += segment.length
        }
        guard totalLength > 0 else { throw ISOPlaybackError.invalidImage }
        queue.sync {
            pendingRegistrations += 1
            idleStop = nil
        }
        defer {
            queue.sync {
                pendingRegistrations -= 1
                scheduleIdleStop()
            }
        }

        let activePort = try await healthyListenerPort()
        let token = UUID().uuidString.lowercased()
        guard let url = URL(string: "http://127.0.0.1:\(activePort.rawValue)/iso/\(token).\(fileExtension)") else {
            throw ISOPlaybackError.proxyUnavailable
        }
        try Task.checkCancellation()
        let resource = ISOProxyResource(
            reader: ISOHTTPRangeReader(url: sourceURL, allowsSelfSignedCertificates: allowsSelfSignedCertificates),
            segments: segments,
            fileExtension: fileExtension,
            totalLength: totalLength,
            localPort: activePort,
            playbackTraceID: playbackTraceID
        )
        try queue.sync {
            guard port == activePort else { throw ISOPlaybackError.proxyUnavailable }
            resources[token] = resource
            recordResources("diagnostics.media.iso_resource_registered")
        }
        if Task.isCancelled {
            unregister(url)
            throw CancellationError()
        }
        return url
    }

    private func scheduleIdleStop() {
        guard listener != nil, resources.isEmpty, pendingRegistrations == 0 else { return }
        let generation = UUID()
        idleStop = generation
        // Let clients finishing a close receive 404 before giving back the port.
        queue.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.idleStop == generation else { return }
            self.failListener(ISOPlaybackError.proxyUnavailable)
        }
    }

    private func recordResources(_ messageKey: String) {
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: messageKey, details: ["registeredCount": String(resources.count)])
    }

    private func ensureStarted() async throws -> NWEndpoint.Port {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                if let port = self.port {
                    continuation.resume(returning: port)
                    return
                }
                self.listenerWaiters.append { continuation.resume(with: $0) }
                guard self.listener == nil else { return }
                self.startListener()
            }
        }
    }

    /// ISO has its own loopback server. Network/background transitions can leave
    /// a cached port that no longer accepts connections, just as for ordinary media.
    private func healthyListenerPort() async throws -> NWEndpoint.Port {
        let firstPort = try await ensureStarted()
        if try await respondsOnLoopback(firstPort) { return firstPort }
        recordListener("diagnostics.media.proxy_listener_restarting", port: firstPort)
        await invalidateListener(ifUsing: firstPort)
        let replacementPort = try await ensureStarted()
        guard try await respondsOnLoopback(replacementPort) else {
            await invalidateListener(ifUsing: replacementPort)
            throw ISOPlaybackError.proxyUnavailable
        }
        return replacementPort
    }

    private func respondsOnLoopback(_ port: NWEndpoint.Port) async throws -> Bool {
        try Task.checkCancellation()
        guard let url = URL(string: "http://127.0.0.1:\(port.rawValue)/iso-health") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 1.5
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let response = response as? HTTPURLResponse else { return false }
            return response.statusCode == 204
                && response.value(forHTTPHeaderField: "X-Nastart-Proxy") == "iso"
        } catch {
            try Task.checkCancellation()
            return false
        }
    }

    private func invalidateListener(ifUsing stalePort: NWEndpoint.Port) async {
        await withCheckedContinuation { continuation in
            queue.async {
                if self.port == stalePort { self.failListener(ISOPlaybackError.proxyUnavailable) }
                continuation.resume()
            }
        }
    }

    private func startListener() {
        do {
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
            let listener = try NWListener(using: parameters)
            self.listener = listener
            listener.stateUpdateHandler = { [weak self, weak listener] state in
                guard let self, self.listener === listener else { return }
                switch state {
                case .ready:
                    guard let port = listener?.port else {
                        self.failListener(ISOPlaybackError.proxyUnavailable)
                        return
                    }
                    self.port = port
                    self.recordListener("diagnostics.media.proxy_listener_ready", port: port)
                    let waiters = self.listenerWaiters
                    self.listenerWaiters.removeAll()
                    waiters.forEach { $0(.success(port)) }
                case .failed(let error), .waiting(let error):
                    self.recordListener("diagnostics.media.proxy_listener_failed", port: self.port,
                        state: String(describing: state))
                    self.failListener(error)
                case .cancelled:
                    self.failListener(ISOPlaybackError.proxyUnavailable)
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in self?.handle(connection) }
            listener.start(queue: queue)
        } catch { failListener(error) }
    }

    private func failListener(_ error: Error) {
        let oldListener = listener
        listener = nil
        port = nil
        idleStop = nil
        oldListener?.cancel()
        for connection in connections.values { connection.close() }
        connections.removeAll()
        for resource in resources.values { resource.reader.close() }
        resources.removeAll()
        #if DEBUG
        seekRangeTraces.values.forEach { $0.seal(reason: "listenerFailed") }
        seekRangeTraces.removeAll()
        #endif
        let waiters = listenerWaiters
        listenerWaiters.removeAll()
        waiters.forEach { $0(.failure(error)) }
    }

    private func recordListener(_ message: String, port: NWEndpoint.Port?, state: String = "") {
        DiagnosticLogStore.shared.record(.info, categoryKey: "diagnostics.category.media",
            messageKey: message, details: ["proxyKind": "iso",
                "port": port.map { String($0.rawValue) } ?? "-", "state": state])
    }

#if DEBUG
    /// Reproduce a dead socket with a retained port without changing device networks.
    func stopListenerForTesting(preservingCachedPort: Bool) async {
        await withCheckedContinuation { continuation in
            queue.async {
                guard let listener = self.listener else { continuation.resume(); return }
                let originalHandler = listener.stateUpdateHandler
                listener.stateUpdateHandler = { state in
                    if !preservingCachedPort { originalHandler?(state) }
                    if case .cancelled = state { continuation.resume() }
                }
                listener.cancel()
            }
        }
    }
#endif

    private func handle(_ connection: NWConnection) {
        let id = ObjectIdentifier(connection)
        connections[id] = Connection(socket: connection)
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            switch state {
            case .cancelled, .failed:
                self?.connections.removeValue(forKey: id)?.close()
                connection?.stateUpdateHandler = nil
            default: break
            }
        }
        connection.start(queue: queue)
        receiveRequest(on: connection, accumulated: Data())
    }

    private func receiveRequest(on connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 32 * 1_024) {
            [weak self] data, _, isComplete, error in
            guard let self else { connection.cancel(); return }
            var requestData = accumulated
            if let data { requestData.append(data) }
            if requestData.range(of: Data("\r\n\r\n".utf8)) != nil {
                self.serve(requestData, on: connection)
            } else if error != nil || isComplete || requestData.count > 64 * 1_024 {
                connection.cancel()
            } else {
                self.receiveRequest(on: connection, accumulated: requestData)
            }
        }
    }

    private func serve(_ requestData: Data, on connection: NWConnection) {
        guard let requestText = String(data: requestData, encoding: .utf8),
              let firstLine = requestText.components(separatedBy: "\r\n").first else {
            connection.cancel()
            return
        }
        let requestParts = firstLine.split(separator: " ")
        guard requestParts.count >= 2 else { connection.cancel(); return }
        let method = requestParts[0].uppercased()
        let path = String(requestParts[1])
        if method == "HEAD", path == "/iso-health" {
            let response = "HTTP/1.1 204 No Content\r\nX-Nastart-Proxy: iso\r\nConnection: close\r\n\r\n"
            connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })
            return
        }
        guard method == "GET" || method == "HEAD", path.hasPrefix("/iso/"),
              let tokenWithExtension = path.split(separator: "/").last,
              let token = tokenWithExtension.split(separator: ".").first.map(String.init),
              let resource = resources[token] else {
            sendError(404, on: connection)
            return
        }
        let rangeHeader = requestText.components(separatedBy: "\r\n").first { $0.lowercased().hasPrefix("range:") }
        let range: ClosedRange<Int64>
        if let rangeHeader {
            guard let parsed = byteRange(from: rangeHeader, totalLength: resource.totalLength) else {
                sendError(416, on: connection)
                return
            }
            range = parsed
        } else {
            range = 0...(resource.totalLength - 1)
        }
        let id = ObjectIdentifier(connection)
        connections[id]?.token = token
        let bodyLength = range.upperBound - range.lowerBound + 1
        let httpStatus = rangeHeader == nil ? 200 : 206
        let status = httpStatus == 206 ? "206 Partial Content" : "200 OK"
        var headers = "HTTP/1.1 \(status)\r\n"
        headers += "Content-Type: \(mimeType(for: resource.fileExtension))\r\n"
        headers += "Accept-Ranges: bytes\r\n"
        headers += "Content-Length: \(bodyLength)\r\n"
        if rangeHeader != nil {
            headers += "Content-Range: bytes \(range.lowerBound)-\(range.upperBound)/\(resource.totalLength)\r\n"
        }
        headers += "Connection: close\r\n\r\n"
        connection.send(content: Data(headers.utf8), completion: .contentProcessed { [weak self] error in
            guard let self, error == nil, method == "GET",
                  connections[id]?.token == token, let resource = resources[token] else {
                connection.cancel()
                return
            }
            connections[id]?.transfer = Task {
                defer { connection.cancel() }
                try? await self.stream(
                    range: range,
                    resource: resource,
                    token: token,
                    httpStatus: httpStatus,
                    to: connection
                )
            }
        })
    }

    private func stream(
        range: ClosedRange<Int64>,
        resource: ISOProxyResource,
        token: String,
        httpStatus: Int,
        to connection: NWConnection
    ) async throws {
        var cursor = range.lowerBound
        var segmentEnd: Int64 = 0
        var didRecordFirstByte = false
        for segment in resource.segments {
            let segmentStart = segmentEnd
            segmentEnd += segment.length
            while cursor < segmentEnd, cursor <= range.upperBound {
                try Task.checkCancellation()
                let available = min(segmentEnd - cursor, range.upperBound - cursor + 1)
                let length = Int(min(available, 512 * 1_024))
                let sourceOffset = segment.sourceOffset + (cursor - segmentStart)
                #if DEBUG
                let traceRequest = queue.sync {
                    seekRangeTraces[token].map { trace in
                        (trace, trace.begin(virtual: cursor, source: sourceOffset, count: length))
                    }
                }
                #endif
                let data: Data
                do {
                    data = try await resource.reader.read(offset: sourceOffset, length: length)
                } catch {
                    #if DEBUG
                    if let (trace, ticket) = traceRequest { queue.sync { trace.complete(ticket, error: error) } }
                    #endif
                    throw error
                }
                #if DEBUG
                if let (trace, ticket) = traceRequest { queue.sync { trace.complete(ticket, error: nil) } }
                #endif
                try Task.checkCancellation()
                try await Self.send(data, on: connection)
                if !didRecordFirstByte, !data.isEmpty {
                    didRecordFirstByte = true
                    coldStartTracer.recordFirstByte(
                        traceID: resource.playbackTraceID,
                        responseKind: httpStatus == 206 ? .directRange206 : .directHTTP(httpStatus),
                        httpStatus: httpStatus
                    )
                }
                cursor += Int64(data.count)
            }
            if cursor > range.upperBound { return }
        }
    }

    private static func send(_ data: Data, on connection: NWConnection) async throws {
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: ()) }
            })
        }
    }

    private func byteRange(from request: String, totalLength: Int64) -> ClosedRange<Int64>? {
        guard let marker = request.range(of: "bytes=", options: [.caseInsensitive]) else { return nil }
        let value = request[marker.upperBound...].trimmingCharacters(in: .whitespaces)
        let parts = value.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        if parts[0].isEmpty, let suffix = Int64(parts[1]), suffix > 0 {
            return max(totalLength - suffix, 0)...(totalLength - 1)
        }
        guard let start = Int64(parts[0]), start >= 0, start < totalLength,
              let end = parts[1].isEmpty ? totalLength - 1 : Int64(parts[1]), end >= start else { return nil }
        return start...min(end, totalLength - 1)
    }

    private func mimeType(for fileExtension: String) -> String {
        switch fileExtension {
        case "mp4", "m4v": return "video/mp4"
        case "mkv": return "video/x-matroska"
        case "ts", "m2ts", "mts": return "video/mp2t"
        case "vob", "mpg", "mpeg": return "video/mpeg"
        default: return "application/octet-stream"
        }
    }

    private func sendError(_ status: Int, on connection: NWConnection) {
        let reason = status == 404 ? "Not Found" : "Range Not Satisfiable"
        let response = "HTTP/1.1 \(status) \(reason)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
