import Foundation
import Network
import OSLog

/// The library's view of one FTP endpoint. Paths stay relative to the address's
/// folder, as with WebDAV. One login serves a whole scan, so a large library does
/// not reconnect per directory.
public struct FTPLibrarySource: ReadOnlyMetadataSource, ReadOnlyArtworkSource, Sendable {
  private let holder: FTPSessionHolder
  private let base: FTPPath

  init(scope: WebDAVScope, credential: WebDAVCredential?, anchor: Data? = nil) throws {
    guard let security = scope.ftpSecurity, let host = scope.baseURL.host else {
      throw NetworkMediaError.invalidAddress
    }
    holder = FTPSessionHolder(
      server: try FTPServer(host: host, port: scope.baseURL.port, security: security),
      credential: try FTPCredential(networkCredential: credential), anchor: anchor)
    base = try FTPPath("/" + scope.basePathDisplay)
  }

  public func list(_ directory: DAVPath) async throws -> [RemoteMediaEntry] {
    let remote = try base.appending(directory)
    let listing = try await holder.run("list") { try await $0.listing(remote) }
    return listing.entries.compactMap { entry in
      // A name no library path can represent is left out, not a failed scan.
      guard let path = try? directory.appendingLiteralName(entry.name)
      else { return nil }
      return RemoteMediaEntry(
        path: path, isDirectory: entry.kind == .directory, size: entry.size, modified: entry.modify,
        etag: entry.unique)
    }
  }

  public func readNFO(_ path: DAVPath, root: DAVPath) async throws -> Data {
    guard path.isWithin(root), path != root,
      (path.name as NSString).pathExtension.lowercased() == "nfo"
    else { throw NetworkMediaError.outsideRoot }
    let remote = try base.appending(path)
    do {
      return try await holder.run("nfo") { try await $0.readFile(remote, maximum: NFOReader.maxBytes) }
    } catch FTPReadError.limit {
      throw NetworkMediaError.responseTooLarge
    } catch FTPReadError.metadataUnavailable, FTPReadError.fileMissing, FTPReadError.sourceChanged {
      throw NetworkMediaError.invalidMetadata
    }
  }

  public func readArtwork(_ reference: LocalArtworkReference, root: DAVPath) async throws -> Data {
    guard reference.isValid(root: root) else { throw NetworkMediaError.outsideRoot }
    let remote = try base.appending(reference.path)
    return try await holder.run("artwork") {
      try await $0.readFile(remote, maximum: LocalArtworkReference.maximumBytes)
    }
  }
}

extension FTPCredential {
  /// FTP's convention for a connection saved without an account.
  init(networkCredential credential: WebDAVCredential?) throws {
    guard let credential, !credential.username.isEmpty else {
      try self.init(username: "anonymous", password: "")
      return
    }
    try self.init(username: credential.username, password: credential.password)
  }
}

/// Serializes operations on the one session and replaces it after a failure. A
/// refused login is not retried here, so it cannot count against an account twice.
private actor FTPSessionHolder {
  private let server: FTPServer
  private let credential: FTPCredential
  private let anchor: Data?
  private var session: FTPControlSession?
  private var busy = false
  private var loginRefusedUntil: ContinuousClock.Instant?
  private var waiters: [(UUID, CheckedContinuation<Void, Error>)] = []

  init(server: FTPServer, credential: FTPCredential, anchor: Data?) {
    self.server = server
    self.credential = credential
    self.anchor = anchor
  }
  deinit { session?.owned.stop(3) }

  func run<T: Sendable>(_ name: String, _ operation: @escaping @Sendable (FTPControlSession) async throws -> T)
    async throws -> T
  {
    let id = UUID()
    try Task.checkCancellation()
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        if busy { waiters.append((id, continuation)) }
        else {
          busy = true
          continuation.resume()
        }
      }
    } onCancel: {
      Task { await self.cancelWaiter(id) }
    }
    defer {
      if waiters.isEmpty { busy = false }
      else { waiters.removeFirst().1.resume() }
    }
    let reusingSession = session != nil
    do {
      return try await perform(name, operation)
    } catch where reusingSession && Self.isDisconnected(error) {
      // A stale authenticated connection can be replaced once for a read-only operation.
      return try await perform(name, operation)
    }
  }

  private func cancelWaiter(_ id: UUID) {
    guard let index = waiters.firstIndex(where: { $0.0 == id }) else { return }
    waiters.remove(at: index).1.resume(throwing: CancellationError())
  }

  private static func isDisconnected(_ error: Error) -> Bool {
    switch error {
    case FTPReadError.closed, FTPReadError.dataConnectionUnavailable, FTPReadError.unexpected(421),
         FTPReadError.unexpected(425), FTPReadError.unexpected(426),
         NWError.posix(.ECONNRESET), NWError.posix(.EPIPE), NWError.posix(.ECONNABORTED),
         NWError.posix(.ENOTCONN), NWError.posix(.ETIMEDOUT), NWError.posix(.ECONNREFUSED):
      return true
    default:
      return false
    }
  }

  private func perform<T: Sendable>(
    _ name: String, _ operation: @Sendable (FTPControlSession) async throws -> T
  ) async throws -> T {
    try Task.checkCancellation()
    if let loginRefusedUntil, ContinuousClock.now < loginRefusedUntil {
      throw FTPReadError.unexpected(530)
    }
    let current: FTPControlSession
    let owned: FTPOwnedConnections
    if let session {
      current = session
      owned = session.owned
    } else {
      owned = FTPOwnedConnections()
      current = FTPControlSession(
        server: server, credential: credential, anchor: anchor, limits: .library, owned: owned)
    }
    let timer = Task {
      try? await Task.sleep(for: .seconds(30))
      if !Task.isCancelled { owned.stop(2) }
    }
    defer { timer.cancel() }
    do {
      let result = try await withTaskCancellationHandler {
        if session == nil {
          try await current.open()
          session = current
        }
        return try await operation(current)
      } onCancel: {
        owned.stop(1)
      }
      try owned.check()
      try Task.checkCancellation()
      return result
    } catch {
      if session == nil, (error as? FTPReadError) == .unexpected(530) {
        // Visible artwork may already be queued for the same rejected account.
        loginRefusedUntil = ContinuousClock.now.advanced(by: .seconds(10))
      }
      session = nil
      let stopped = FTPOwnedConnections.stoppedError(owned)
      owned.stop(3)
      throw current.diagnosed(stopped ?? error, operation: name)
    }
  }
}

extension FTPOwnedConnections {
  /// Why the connections were stopped, ahead of the socket error that caused.
  fileprivate static func stoppedError(_ owned: FTPOwnedConnections) -> Error? {
    do {
      try owned.check()
      return nil
    } catch { return error }
  }
}

/// One indexed video on an FTP server. Each read is its own login and transfer,
/// which keeps a seek from depending on the state of an abandoned one.
public struct FTPMediaResource: NetworkMediaByteReader {
  public let byteCount: Int64
  public let fileName: String
  private let server: FTPServer
  private let credential: FTPCredential
  private let remote: FTPPath
  private let modified: String?
  private let unique: String?
  private let anchor: Data?
  private let version = PlaybackVersion()
  private static let log = Logger(subsystem: "com.changliwen.nastart", category: "FTP")

  private final class PlaybackVersion: @unchecked Sendable {
    private let lock = NSLock()
    private var accepted: FTPListingEntry?
    private var stale = false

    var failure: NetworkMediaPlaybackError? {
      lock.withLock { stale ? .staleFile : nil }
    }

    var needsConfirmation: Bool {
      lock.withLock { accepted == nil }
    }

    func accept(_ live: FTPListingEntry) -> Bool {
      lock.withLock {
        guard !stale else { return false }
        if let accepted {
          if FTPMetadataReply.sameVersion(accepted, live) { return true }
          stale = true
          return false
        }
        accepted = live
        return true
      }
    }

    func invalidate() { lock.withLock { stale = true } }
  }

  var playbackFailure: NetworkMediaPlaybackError? { version.failure }

  init(library: NetworkLibrary, file: RemoteMediaEntry, credential: WebDAVCredential?, anchor: Data? = nil) throws {
    guard file.isVideo, file.path != library.root, file.path.isWithin(library.root),
      library.files.contains(file), let bytes = file.size, bytes > 0
    else { throw NetworkMediaPlaybackError.staleFile }
    guard file.modified != nil else { throw NetworkMediaPlaybackError.versionUnavailable }
    let scope = try WebDAVScope(storageAddress: library.address)
    guard let security = scope.ftpSecurity, let host = scope.baseURL.host else {
      throw NetworkMediaPlaybackError.unsupportedSource
    }
    server = try FTPServer(host: host, port: scope.baseURL.port, security: security)
    self.credential = try FTPCredential(networkCredential: credential)
    remote = try FTPPath("/" + scope.basePathDisplay).appending(file.path)
    byteCount = bytes
    fileName = file.path.name
    modified = file.modified
    unique = file.etag
    self.anchor = anchor
  }

  func prepareForPlayback() async throws {
    try await withSession("playbackPreflight") { session, _ in
      try await verifyVersion(session)
    }
  }

  private func verifyVersion(_ session: FTPControlSession) async throws {
    if let failure = version.failure { throw failure }
    let live: FTPListingEntry
    do { live = try await session.metadata(remote) }
    catch FTPReadError.fileMissing, FTPReadError.sourceChanged { throw invalidate("fileIdentity") }
    catch FTPReadError.metadataUnavailable { throw NetworkMediaPlaybackError.versionUnavailable }

    guard live.size == byteCount else { throw invalidate("size") }
    guard live.modify == modified else { throw invalidate("modify") }
    let confirmUnique = version.needsConfirmation && unique != nil && live.unique != unique
    if confirmUnique {
      // UNIQUE can change across server instances. Corroborate the exact file
      // against its parent before pinning the new version for this playback.
      let listed: FTPListingEntry
      do { listed = try await session.listedMetadata(remote) }
      catch FTPReadError.fileMissing { throw invalidate("fileMissing") }
      catch FTPReadError.metadataUnavailable { throw NetworkMediaPlaybackError.versionUnavailable }
      guard FTPMetadataReply.sameVersion(live, listed) else { throw invalidate("liveFactsDisagree") }
    }
    try Task.checkCancellation()
    guard version.accept(live) else { throw invalidate("liveUnique") }
    if confirmUnique { Self.log.info("stage=versionCheck result=uniqueRevalidated") }
  }

  private func invalidate(_ reason: String) -> NetworkMediaPlaybackError {
    version.invalidate()
    Self.log.error("stage=versionCheck result=staleFile reason=\(reason, privacy: .public)")
    return .staleFile
  }

  public func stream(offset: Int64, count: Int64, deliver: (Data) async throws -> Void) async throws {
    guard offset >= 0, count > 0, offset < byteCount, count <= byteCount - offset else {
      throw NetworkMediaPlaybackError.invalidRange
    }
    try await withSession("playbackRange") { session, activity in
      try await verifyVersion(session)
      try await session.stream(remote, offset: offset, count: count, activity: activity, deliver: deliver)
    }
  }

  private func withSession(_ operation: String,
                           _ body: (FTPControlSession, FTPReadActivity) async throws -> Void) async throws {
    if let failure = version.failure { throw failure }
    let owned = FTPOwnedConnections()
    let activity = FTPReadActivity(timeout: 20)
    let watchdog = Task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1))
        if activity.expired {
          owned.stop(2)
          return
        }
      }
    }
    let session = FTPControlSession(server: server, credential: credential, anchor: anchor, owned: owned)
    defer {
      watchdog.cancel()
      owned.stop(3)
    }
    do {
      try await withTaskCancellationHandler {
        try await session.open()
        try await body(session, activity)
      } onCancel: {
        owned.stop(1)
      }
    } catch {
      let failure = FTPOwnedConnections.stoppedError(owned) ?? error
      throw session.diagnosed(failure, operation: operation)
    }
  }
}
