import AVFoundation
import Foundation
#if os(iOS)
import CryptoKit
import NetworkMedia
import OSLog

enum AudioStationPlaybackDiagnostics {
    #if DEBUG
    private static let logger = Logger(subsystem: "com.nastart.audio", category: "AudioStationPlayback")
    private static let salt = UUID().uuidString
    #endif

    static func isSameOrigin(_ first: URL, _ second: URL) -> Bool {
        guard let scheme = first.scheme?.lowercased(), ["https", "http"].contains(scheme),
              scheme == second.scheme?.lowercased(), let host = first.host?.lowercased(),
              host == second.host?.lowercased(), first.user == nil, first.password == nil else { return false }
        let defaultPort = scheme == "https" ? 443 : 80
        return (first.port ?? defaultPort) == (second.port ?? defaultPort)
    }

    static func record(_ stage: String, endpoint: URL, result: String, track: UUID? = nil) {
        #if DEBUG
        let scheme = endpoint.scheme?.lowercased() ?? "unknown"
        let port = endpoint.port ?? (scheme == "https" ? 443 : 80)
        let bytes = Data("\(salt)|\(scheme)|\(endpoint.host?.lowercased() ?? "")|\(port)".utf8)
        let origin = SHA256.hash(data: bytes).prefix(8).map { String(format: "%02x", $0) }.joined()
        logger.notice("stage=\(stage, privacy: .public) transport=\(scheme, privacy: .public) origin=\(origin, privacy: .public) track=\(track?.uuidString ?? "—", privacy: .public) result=\(result, privacy: .public)")
        #endif
    }

    static func recordBookmark(endpoint: URL, key: String?, result: String, track: UUID? = nil) {
        #if DEBUG
        let tag = key.map {
            SHA256.hash(data: Data((salt + $0).utf8)).prefix(6).map { String(format: "%02x", $0) }.joined()
        } ?? "none"
        record("audio-station-bookmark", endpoint: endpoint, result: "bookmark=\(tag) \(result)", track: track)
        #endif
    }

    static func confirmsBookmark(clock: Double, target: Double) -> Bool {
        clock > 0 && target > 0 && abs(clock - target) <= min(3, target / 4)
    }

    static func permitsStoredCertificate(endpoint: URL, explicit: Bool, dsmSession: DSMSession?) -> Bool {
        explicit || ServiceCertificatePolicy.allowsBypass(for: endpoint, session: dsmSession)
    }

    static func recordContext(_ stage: String, endpoint: URL, explicit: Bool, applied: DSMSession?,
                              reference: DSMSession?) {
        #if DEBUG
        let appliedPolicy = permitsStoredCertificate(endpoint: endpoint, explicit: explicit, dsmSession: applied)
        let referencePolicy = permitsStoredCertificate(endpoint: endpoint, explicit: explicit, dsmSession: reference)
        record(stage, endpoint: endpoint,
            result: "dsm-context=\(applied != nil) explicit=\(explicit) pin-policy=\(appliedPolicy) reference-context=\(reference != nil) reference-pin-policy=\(referencePolicy)")
        if let reference {
            record(stage + "-dsm-reference", endpoint: reference.baseURL,
                result: "same-origin=\(isSameOrigin(endpoint, reference.baseURL))")
        }
        #endif
    }

    static func lyricsContentType(_ mime: String?) -> String {
        switch mime?.lowercased() {
        case "application/json": return "application/json"
        case "text/plain": return "text/plain"
        case "text/html": return "text/html"
        case "application/octet-stream": return "application/octet-stream"
        case nil: return "none"
        default: return "other"
        }
    }

    static func result(for error: Error) -> String {
        guard let urlError = error as? URLError else { return error is CancellationError ? "cancelled" : "request-failed" }
        switch urlError.code {
        case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
             .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid, .clientCertificateRejected,
             .clientCertificateRequired: return "tls-\(urlError.code.rawValue)"
        case .cancelled: return "cancelled"
        default: return "url-\(urlError.code.rawValue)"
        }
    }
}

enum AudioStationRouteStatus: String, Sendable {
    case kept
    case reselected
    case failed
}

enum AudioStationRouteReason: String, Sendable {
    case alreadyExternal = "already-external"
    case localWiFiKept = "local-wifi-kept"
    case cellularExternalFallback = "cellular-external-fallback"
    case externalSessionFallback = "external-session-fallback"
    case noExternalEndpointOnCellular = "no-external-endpoint-on-cellular"
    case noCandidate = "no-candidate"
    case offlineFixture = "offline-fixture"
}

struct AudioStationRouteResolution: Equatable, Sendable {
    let targetURL: URL?
    let status: AudioStationRouteStatus
    let reason: AudioStationRouteReason
    let fromPrivate: Bool
    let toPrivate: Bool
}

enum AudioStationEndpointResolver {
    /// Evaluates the runtime Audio Station endpoint without mutating stored endpoints
    /// or relaxing TLS verification, distinguishing kept, reselected, and failed outcomes.
    static func evaluate(
        preferredEndpoint: URL?,
        activeSessionURL: URL? = nil,
        dsmSession: DSMSession?,
        networkKind: PlaybackConnectionKind
    ) -> AudioStationRouteResolution {
        let externalCandidates: [URL] = [
            dsmSession?.endpoints.primaryDomain,
            dsmSession?.endpoints.publicAddress,
            dsmSession?.baseURL
        ]
        .compactMap { $0 }
        .filter { !NetworkHostClassifier.isPrivate($0.host) }

        let candidate = preferredEndpoint ?? activeSessionURL ?? dsmSession?.baseURL
        let offLocalLANOnExternalDSM = dsmSession.map {
            !NetworkHostClassifier.isPrivate($0.baseURL.host) && $0.endpoints.lanAddress == nil
        } ?? false

        guard let candidate else {
            if networkKind == .cellular, let external = externalCandidates.first {
                return AudioStationRouteResolution(
                    targetURL: external,
                    status: .reselected,
                    reason: .cellularExternalFallback,
                    fromPrivate: false,
                    toPrivate: false
                )
            }
            if let fallback = dsmSession?.baseURL ?? externalCandidates.first {
                let isPrivate = NetworkHostClassifier.isPrivate(fallback.host)
                return AudioStationRouteResolution(
                    targetURL: fallback,
                    status: networkKind == .cellular && isPrivate ? .failed : .kept,
                    reason: networkKind == .cellular && isPrivate ? .noExternalEndpointOnCellular : .localWiFiKept,
                    fromPrivate: isPrivate,
                    toPrivate: isPrivate
                )
            }
            return AudioStationRouteResolution(
                targetURL: nil,
                status: .failed,
                reason: .noCandidate,
                fromPrivate: false,
                toPrivate: false
            )
        }

        let candidatePrivate = NetworkHostClassifier.isPrivate(candidate.host)
        if !candidatePrivate {
            return AudioStationRouteResolution(
                targetURL: candidate,
                status: .kept,
                reason: .alreadyExternal,
                fromPrivate: false,
                toPrivate: false
            )
        }

        if networkKind == .cellular || offLocalLANOnExternalDSM {
            if let external = externalCandidates.first {
                return AudioStationRouteResolution(
                    targetURL: external,
                    status: .reselected,
                    reason: networkKind == .cellular ? .cellularExternalFallback : .externalSessionFallback,
                    fromPrivate: true,
                    toPrivate: false
                )
            }
            if networkKind == .cellular {
                return AudioStationRouteResolution(
                    targetURL: nil,
                    status: .failed,
                    reason: .noExternalEndpointOnCellular,
                    fromPrivate: true,
                    toPrivate: true
                )
            }
        }

        return AudioStationRouteResolution(
            targetURL: candidate,
            status: .kept,
            reason: .localWiFiKept,
            fromPrivate: true,
            toPrivate: true
        )
    }

    /// Resolves the runtime Audio Station endpoint without mutating stored endpoints
    /// or relaxing TLS verification. On cellular (or once DSM has pruned its LAN route
    /// off Wi-Fi), private LAN endpoints cannot route and must reselect the saved external domain.
    static func resolveTarget(
        preferredEndpoint: URL?,
        activeSessionURL: URL? = nil,
        dsmSession: DSMSession?,
        networkKind: PlaybackConnectionKind
    ) -> URL? {
        evaluate(
            preferredEndpoint: preferredEndpoint,
            activeSessionURL: activeSessionURL,
            dsmSession: dsmSession,
            networkKind: networkKind
        ).targetURL
    }
}

enum AudioStreamSpecTelemetry {
    static func networkLabel(for kind: PlaybackConnectionKind) -> String {
        switch kind {
        case .unknown: return "unknown"
        case .offline: return "offline"
        case .wifi: return "wifi"
        case .cellular: return "cellular"
        case .wired: return "wired"
        case .other: return "other"
        }
    }

    static func requestedDetails(
        for request: MediaPlaybackRequest,
        networkKind: PlaybackConnectionKind,
        cacheMs: Int? = nil
    ) -> [String: String] {
        let delivery = request.audioStationMetadata?.delivery
        let deliveryName: String = switch delivery {
        case .directPassthrough: "directPassthrough"
        case .transcodeMP3: "transcodeMP3"
        case .transcodeWAV: "transcodeWAV"
        case nil: "direct"
        }
        let policyBitrateKbps = delivery == .transcodeMP3 ? "320" : "-"
        var details: [String: String] = [
            "requestedExtension": request.fileExtensionHint.isEmpty ? "-" : request.fileExtensionHint,
            "requestedDelivery": deliveryName,
            "requestedPolicyBitrateKbps": policyBitrateKbps,
            "network": networkLabel(for: networkKind),
            "routePrivate": request.isPrivateNetworkRoute.map { $0 ? "yes" : "no" } ?? "unknown",
            "target": DiagnosticLogStore.redactedURL(request.networkOriginURL)
        ]
        if let cacheMs {
            details["cacheMs"] = "\(cacheMs)"
        }
        return details
    }

    static func decodedDetails(from snapshot: AudioDecodedTrackSnapshot?) -> [String: String] {
        let sampleRateText = snapshot?.sampleRateHz.flatMap { $0 > 0 ? "\($0)" : nil } ?? "unknown"
        let channelsText = snapshot?.channels.flatMap { $0 > 0 ? "\($0)" : nil } ?? "unknown"
        let bitrateValue = snapshot?.bitrateBps.flatMap { $0 > 0 ? $0 : nil }
        return [
            "decodedCodec": snapshot?.formattedCodec ?? "unknown",
            "decodedSampleRateHz": sampleRateText,
            "decodedChannels": channelsText,
            "decodedBitrateBps": bitrateValue.map(String.init) ?? "unknown",
            "bitrateSource": bitrateValue == nil ? "unavailableInDecoder" : "decoderTrack"
        ]
    }
}

/// The same observer records the catalog's existing redirect behavior and the player's scoped side requests.
final class AudioStationSideRequestDelegate: NSObject, URLSessionTaskDelegate {
    let origin: URL
    let trust: FilePreviewTrustDelegate
    let stage: String
    let track: UUID?
    let sessionID = UUID()
    private let restrictRedirects: Bool

    init(origin: URL, allowsSelfSignedCertificates: Bool, stage: String, track: UUID? = nil,
         restrictRedirects: Bool = true) {
        self.origin = origin
        self.stage = stage
        self.track = track
        self.restrictRedirects = restrictRedirects
        let reqID = track.map { String($0.uuidString.prefix(8)) }
        trust = FilePreviewTrustDelegate(
            trustedHost: origin.host,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            stage: "audioSide:\(stage)",
            requestID: reqID,
            targetURL: origin
        )
    }

    func permitsRedirect(to url: URL?) -> Bool {
        guard restrictRedirects else { return true }
        return url.map { AudioStationPlaybackDiagnostics.isSameOrigin($0, origin) } ?? false
    }

    func record(_ result: String, endpoint: URL? = nil) {
        AudioStationPlaybackDiagnostics.record(stage, endpoint: endpoint ?? origin,
            result: "session=\(sessionID.uuidString) \(result)", track: track)
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        trust.urlSession(session, didReceive: challenge) { disposition, credential in
            if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
                let decision: String
                switch disposition {
                case .useCredential: decision = "stored-certificate"
                case .performDefaultHandling: decision = "system"
                case .cancelAuthenticationChallenge: decision = "rejected"
                default: decision = "other"
                }
                var authority = URLComponents()
                authority.scheme = "https"
                authority.host = challenge.protectionSpace.host
                authority.port = challenge.protectionSpace.port > 0 ? challenge.protectionSpace.port : nil
                self.record("event=tls-decision result=\(decision)", endpoint: authority.url)
            }
            completionHandler(disposition, credential)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        let allowed = permitsRedirect(to: request.url)
        record("event=redirect-source task=\(task.taskIdentifier) http=\(response.statusCode)",
               endpoint: response.url)
        record("event=redirect-target task=\(task.taskIdentifier) allowed=\(allowed)", endpoint: request.url)
        completionHandler(allowed ? request : nil)
    }

    #if DEBUG
    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        AudioStationArtwork.recordTransportMetrics(task: task, metrics: metrics)
    }
    #endif

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let status = (task.response as? HTTPURLResponse)?.statusCode
        let events = [status.map { "http-\($0)" }, error.map(AudioStationPlaybackDiagnostics.result)].compactMap { $0 }
        let endpoint = (error as? URLError)?.failingURL ?? task.response?.url ?? task.currentRequest?.url
        record("event=complete task=\(task.taskIdentifier) " + (events.isEmpty ? "no-http-response" : events.joined(separator: " ")),
               endpoint: endpoint)
    }
}
#endif

struct AudioTrackMetadata {
    var title: String?
    var artist: String?
    var album: String?
    var lyricist: String?
    var composer: String?
    var arranger: String?
    var sampleRate: Double?
    var duration: Double?
    var artwork: Data?
    var lyrics: [AudioLyricLine] = []

    private static let tagLimit = 4 * 1_024 * 1_024
    private static let prefixSize = 64 * 1_024

    static func read(url: URL, fileExtension: String, session: URLSession) async -> Self {
        await withTaskGroup(of: Self.self, returning: Self.self) { group in
            group.addTask { await readTags(url, ext: fileExtension.lowercased(), session: session) }
            group.addTask {
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                return Self()
            }
            let result = await group.next() ?? Self()
            group.cancelAll()
            return result
        }
    }

    private static func readTags(_ url: URL, ext: String, session: URLSession) async -> Self {
        if url.isFileURL {
            var metadata = await readAsset(url)
            if let prefix = try? await tagPrefix(url, session: session),
               let fallback = fallbackTags(prefix, fileExtension: ext) {
                metadata.fillMissing(from: fallback)
            }
            return metadata
        }
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return Self() }
        // Read tags using the existing URLSession trust policy. DSM download
        // endpoints can be extensionless and return application/octet-stream.
        switch ext {
        case "mp3", "flac":
            guard let prefix = try? await tagPrefix(url, session: session), !Task.isCancelled else { return Self() }
            var metadata = await readSnapshot(prefix, ext: ext)
            // A prefix is not a complete MP3. Use TLEN or the playback clock's
            // actual duration instead of AVFoundation's estimate of the slice.
            if ext == "mp3" { metadata.duration = nil }
            if let fallback = fallbackTags(prefix, fileExtension: ext) {
                if let duration = fallback.duration { metadata.duration = duration }
                metadata.fillMissing(from: fallback)
            }
            return metadata
        case "m4a", "m4b", "mp4", "alac", "mov", "m4v":
            guard let movie = try? await movieMetadata(url, session: session) else { return Self() }
            var metadata = await readSnapshot(movie.snapshot, ext: ext == "alac" ? "m4a" : ext)
            metadata.duration = metadata.duration ?? movie.duration
            return metadata
        default:
            return Self()
        }
    }

    private mutating func fillMissing(from fallback: Self) {
        title = title ?? fallback.title
        artist = artist ?? fallback.artist
        album = album ?? fallback.album
        lyricist = lyricist ?? fallback.lyricist
        composer = composer ?? fallback.composer
        arranger = arranger ?? fallback.arranger
        sampleRate = sampleRate ?? fallback.sampleRate
        artwork = artwork ?? fallback.artwork
        duration = duration ?? fallback.duration
        if lyrics.isEmpty || (!lyrics.contains { $0.seconds != nil } && fallback.lyrics.contains { $0.seconds != nil }) {
            lyrics = fallback.lyrics
        }
    }

    private static func readAsset(_ url: URL) async -> Self {
        let asset = AVURLAsset(url: url)
        return await withTaskCancellationHandler {
            var result = Self()
            for item in (try? await asset.load(.commonMetadata)) ?? [] {
                switch item.commonKey {
                case .commonKeyTitle:
                    if result.title == nil { result.title = (try? await item.load(.stringValue))?.audioTagText }
                case .commonKeyArtist:
                    if result.artist == nil { result.artist = (try? await item.load(.stringValue))?.audioTagText }
                case .commonKeyAlbumName:
                    if result.album == nil { result.album = (try? await item.load(.stringValue))?.audioTagText }
                case .commonKeyArtwork:
                    if result.artwork == nil, let data = try? await item.load(.dataValue), data.count <= tagLimit {
                        result.artwork = data
                    }
                default: break
                }
            }
            if let text = try? await asset.load(.lyrics) {
                result.lyrics = AudioLyricsParser.parse(text)
            }
            for item in (try? await asset.load(.metadata)) ?? [] {
                switch item.identifier {
                case .iTunesMetadataLyrics, .id3MetadataUnsynchronizedLyric:
                    if result.lyrics.isEmpty, let text = try? await item.load(.stringValue) {
                        result.lyrics = AudioLyricsParser.parse(text)
                    }
                case .id3MetadataLyricist:
                    if result.lyricist == nil { result.lyricist = (try? await item.load(.stringValue))?.audioTagText }
                case .iTunesMetadataComposer, .id3MetadataComposer:
                    if result.composer == nil { result.composer = (try? await item.load(.stringValue))?.audioTagText }
                default: break
                }
            }
            if let track = try? await asset.loadTracks(withMediaType: .audio).first,
               let description = try? await track.load(.formatDescriptions).first,
               let rate = CMAudioFormatDescriptionGetStreamBasicDescription(description)?.pointee.mSampleRate,
               rate.isFinite, rate > 0 {
                result.sampleRate = rate
            }
            if let seconds = (try? await asset.load(.duration))?.seconds, seconds.isFinite, seconds > 0 {
                result.duration = seconds
            }
            return result
        } onCancel: {
            asset.cancelLoading()
        }
    }

    private static func readSnapshot(_ bytes: Data, ext: String) async -> Self {
        guard !bytes.isEmpty, !Task.isCancelled else { return Self() }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext)
        defer { try? FileManager.default.removeItem(at: file) }
        do { try bytes.write(to: file, options: .completeFileProtectionUntilFirstUserAuthentication) }
        catch { return Self() }
        return await readAsset(file)
    }

    private static func tagPrefix(_ url: URL, session: URLSession) async throws -> Data {
        var bytes = try await readRange(url, offset: 0, length: prefixSize, session: session)
        if let end = id3End(bytes), end < tagLimit,
           end > bytes.count || (bytes.count == prefixSize && end + 8_192 > bytes.count) {
            let length = min(tagLimit, end + 8_192) - bytes.count
            if let more = try? await readRange(url, offset: bytes.count, length: length, session: session) {
                bytes.append(more)
            }
        }
        let flacStart = id3End(bytes) ?? 0
        guard bytes.ascii(flacStart, 4) == "fLaC" else { return bytes }
        var offset = flacStart + 4
        while offset + 4 <= bytes.count, !Task.isCancelled {
            let end = offset + 4 + (bytes.integer(offset + 1, 3) ?? 0)
            guard end <= tagLimit else { break }
            let isLast = bytes[offset] & 0x80 != 0
            let needed = end + (isLast ? 0 : 4)
            if needed > bytes.count {
                let length = min(tagLimit, max(needed, bytes.count + prefixSize)) - bytes.count
                guard length > 0, let more = try? await readRange(url, offset: bytes.count,
                      length: length, session: session), !more.isEmpty else { break }
                bytes.append(more)
                if needed > bytes.count { break }
            }
            if isLast { break }
            offset = end
        }
        return bytes
    }

    private static func movieMetadata(_ url: URL, session: URLSession) async throws
        -> (snapshot: Data, duration: Double?) {
        var offset = 0
        var fileType = Data()
        // The moov atom can occur after mdat. Seek by atom length so media
        // samples aren't downloaded merely to read the MP4 tags.
        for _ in 0..<16 {
            let header = try await readRange(url, offset: offset, length: 16, session: session)
            guard let shortSize = header.integer(0, 4), let type = header.ascii(4, 4) else { break }
            let length = shortSize == 1 ? header.integer(8, 8) : shortSize
            guard let length, length >= (shortSize == 1 ? 16 : 8), offset <= Int.max - length else { break }
            if type == "moov", length <= tagLimit {
                let atom = try await readRange(url, offset: offset, length: length, session: session)
                guard atom.count == length else { break }
                return (fileType + atom, movieDuration(atom, headerLength: shortSize == 1 ? 16 : 8))
            }
            if type == "ftyp", length <= 1_024 {
                fileType = try await readRange(url, offset: offset, length: length, session: session)
            }
            offset += length
        }
        throw URLError(.cannotDecodeContentData)
    }

    private static func movieDuration(_ movie: Data, headerLength: Int) -> Double? {
        var offset = headerLength
        while let length = movie.integer(offset, 4), length >= 8, length <= movie.count - offset {
            if movie.ascii(offset + 4, 4) == "mvhd" {
                let body = offset + 8
                guard length >= 28 else { return nil }
                let version = movie[body]
                guard version == 0 || (version == 1 && length >= 40) else { return nil }
                let scaleOffset = body + (version == 0 ? 12 : 20)
                guard let timescale = movie.integer(scaleOffset, 4), timescale > 0,
                      let units = movie.integer(scaleOffset + 4, version == 0 ? 4 : 8),
                      units > 0, (version != 0 || units != 0xFFFFFFFF) else { return nil }
                return Double(units) / Double(timescale)
            }
            offset += length
        }
        return nil
    }

    private static func readRange(_ url: URL, offset: Int, length: Int, session: URLSession) async throws -> Data {
        try Task.checkCancellation()
        if url.isFileURL {
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            try file.seek(toOffset: UInt64(offset))
            return try file.read(upToCount: length) ?? Data()
        }
        guard offset <= Int.max - length else { throw URLError(.badServerResponse) }
        var request = URLRequest(url: url)
        request.setValue("bytes=\(offset)-\(offset + length - 1)", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        let (bytes, response) = try await session.bytes(for: request)
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        switch http.statusCode {
        case 206:
            guard http.value(forHTTPHeaderField: "Content-Range")?.lowercased().hasPrefix("bytes \(offset)-") == true
            else { throw URLError(.badServerResponse) }
        case 200 where offset == 0:
            break
        default:
            throw URLError(.badServerResponse)
        }
        var data = Data()
        data.reserveCapacity(length)
        for try await byte in bytes {
            data.append(byte)
            if data.count == length { break }
        }
        return data
    }
}

extension AudioTrackMetadata {
    static func fallbackTags(_ data: Data, fileExtension: String) -> Self? {
        switch fileExtension {
        case "mp3": return id3Tags(data)
        case "flac": return flacTags(data)
        default: return nil
        }
    }

    private static func id3End(_ bytes: Data) -> Int? {
        guard bytes.ascii(0, 3) == "ID3", bytes.count >= 10, let size = bytes.integer(6, 4, bits: 7)
        else { return nil }
        return 10 + size
    }

    private static func id3Tags(_ bytes: Data) -> Self? {
        guard let end = id3End(bytes), (2...4).contains(bytes[3]) else { return nil }
        let version = bytes[3]
        let flags = bytes[5]
        if version == 2, flags & 0x40 != 0 { return nil } // Compressed v2.2 tag.
        let tag = bytes.subdata(in: 10..<min(end, bytes.count))
        let frames = version < 4 && flags & 0x80 != 0 ? tag.withoutID3Unsync : tag
        let idSize = version == 2 ? 3 : 4
        let headerLength = version == 2 ? 6 : 10
        var cursor = 0
        if version >= 3, flags & 0x40 != 0 {
            guard let size = frames.integer(0, 4, bits: version == 4 ? 7 : 8), size >= 4 else { return nil }
            cursor = size + (version == 3 ? 4 : 0)
        }
        var tags = Self()
        var synced: [AudioLyricLine] = []
        var frontCover: Data?
        while cursor + headerLength <= frames.count {
            guard let id = frames.ascii(cursor, idSize), frames[cursor] != 0,
                  let size = frames.integer(cursor + idSize, version == 2 ? 3 : 4, bits: version == 4 ? 7 : 8),
                  size > 0, size <= frames.count - cursor - headerLength else { break }
            let start = cursor + headerLength
            let format = version == 2 ? 0 : frames[start - 1]
            cursor = start + size
            if version == 3, format & 0xC0 != 0 { continue } // Compression/encryption.
            if version == 4, format & 0x0C != 0 { continue }
            let raw = frames.subdata(in: start..<cursor)
            let frame = version == 4 && (flags & 0x80 != 0 || format & 0x02 != 0) ? raw.withoutID3Unsync : raw
            let skip = (version == 3 && format & 0x20 != 0 || version == 4 && format & 0x40 != 0 ? 1 : 0)
                + (version == 4 && format & 0x01 != 0 ? 4 : 0)
            guard skip < frame.count, let text = ID3Text(frame.subdata(in: skip..<frame.count)) else { continue }
            switch id {
            case "TIT2", "TT2": tags.title = tags.title ?? text.remainder(from: 1)?.audioTagText
            case "TPE1", "TP1": tags.artist = tags.artist ?? text.remainder(from: 1)?.audioTagText
            case "TALB", "TAL": tags.album = tags.album ?? text.remainder(from: 1)?.audioTagText
            case "TEXT", "TXT": tags.lyricist = tags.lyricist ?? text.remainder(from: 1)?.audioTagText
            case "TCOM", "TCM": tags.composer = tags.composer ?? text.remainder(from: 1)?.audioTagText
            case "TXXX", "TXX":
                if let (name, start) = text.terminated(from: 1), name.uppercased() == "ARRANGER" {
                    tags.arranger = tags.arranger ?? text.remainder(from: start)?.audioTagText
                }
            case "TLEN", "TLE": tags.duration = text.remainder(from: 1)?.audioTagText.flatMap(Double.init).map { $0 / 1_000 }
            case "USLT", "ULT":
                if tags.lyrics.isEmpty, let (_, start) = text.terminated(from: 4),
                   let lyrics = text.remainder(from: start) {
                    tags.lyrics = AudioLyricsParser.parse(lyrics)
                }
            case "SYLT", "SLT":
                if synced.isEmpty {
                    let audioStart = end + (version == 4 && flags & 0x10 != 0 ? 10 : 0)
                    synced = text.syncedLyrics(mpegFrameDuration: mpegFrameDuration(bytes, from: audioStart))
                }
            case "APIC", "PIC":
                if let (type, picture) = text.picture(legacy: id == "PIC") {
                    if type == 3 { frontCover = frontCover ?? picture }
                    tags.artwork = tags.artwork ?? picture
                }
            default: break
            }
        }
        if !synced.isEmpty { tags.lyrics = synced }
        if let frontCover { tags.artwork = frontCover }
        return tags
    }

    private static func mpegFrameDuration(_ data: Data, from start: Int) -> Double? {
        guard start <= data.count - 4 else { return nil }
        for offset in start...min(start + 8_192, data.count - 4) {
            let a = data[offset + 1], b = data[offset + 2]
            guard data[offset] == 0xFF, a & 0xE0 == 0xE0 else { continue }
            let version = (a >> 3) & 3, layer = (a >> 1) & 3, rate = Int((b >> 2) & 3)
            guard version != 1, layer != 0, rate < 3, (b >> 4) != 15 else { continue }
            let divisor = version == 3 ? 1 : (version == 2 ? 2 : 4)
            let samples = layer == 3 ? 384 : (layer == 1 && version != 3 ? 576 : 1_152)
            return Double(samples * divisor) / [44_100, 48_000, 32_000][rate]
        }
        return nil
    }

    private struct ID3Text {
        let data: Data
        let encoding: String.Encoding
        let width: Int

        init?(_ data: Data) {
            guard let marker = data.first, marker < 4 else { return nil }
            self.data = data
            encoding = [.isoLatin1, .utf16, .utf16BigEndian, .utf8][Int(marker)]
            width = marker == 1 || marker == 2 ? 2 : 1
        }

        func remainder(from start: Int) -> String? {
            guard start <= data.count else { return nil }
            return decoded(start..<data.count)
        }

        private func decoded(_ range: Range<Int>) -> String? {
            if range.isEmpty { return "" }
            if encoding == .utf16 {
                let field = data.subdata(in: range)
                if field.starts(with: [0xFF, 0xFE]) || field.starts(with: [0xFE, 0xFF]) {
                    return String(data: field, encoding: .utf16)
                }
                // ID3v2.4 uses the byte order of the first terminated field
                // when later fields omit their BOM.
                let littleEndian = data.count > 7 && data[6] == 0xFF && data[7] == 0xFE
                return String(data: field, encoding: littleEndian ? .utf16LittleEndian : .utf16BigEndian)
            }
            return String(data: data.subdata(in: range), encoding: encoding)
        }

        func terminated(from start: Int) -> (String, Int)? {
            var cursor = start
            while cursor + width <= data.count {
                if data[cursor] == 0 && (width == 1 || data[cursor + 1] == 0) {
                    return decoded(start..<cursor).map { ($0, cursor + width) }
                }
                cursor += width
            }
            return nil
        }

        func syncedLyrics(mpegFrameDuration: Double?) -> [AudioLyricLine] {
            guard data.count >= 6, data[5] <= 2, let (_, start) = terminated(from: 6) else { return [] }
            let unit = data[4] == 2 ? 0.001 : (data[4] == 1 ? mpegFrameDuration : nil)
            guard let unit else { return [] }
            var cursor = start
            var fragments: [(Double, String)] = []
            while let (text, end) = terminated(from: cursor), let time = data.integer(end, 4) {
                fragments.append((Double(time) * unit, text))
                cursor = end + 4
            }
            // SYLT can timestamp each syllable, marking the start of a line
            // with a newline. Keep the timestamp of the first syllable.
            var lines: [(Double, String)] = []
            if fragments.contains(where: { $0.1.contains(where: \.isNewline) }) {
                for (time, text) in fragments {
                    if lines.isEmpty || text.first?.isNewline == true {
                        lines.append((time, text.trimmingCharacters(in: .newlines)))
                    } else {
                        lines[lines.count - 1].1 += text
                    }
                }
            } else { lines = fragments }
            return AudioLyricsParser.timed(lines.compactMap { time, text in
                text.audioTagText.map { (time, $0) }
            })
        }

        func picture(legacy: Bool) -> (UInt8, Data)? {
            let type: Int
            if legacy {
                type = 4
            } else {
                guard let mimeEnd = data.dropFirst().firstIndex(of: 0),
                      data.ascii(1, mimeEnd - 1) != "-->" else { return nil }
                type = mimeEnd + 1
            }
            guard type < data.count, let (_, start) = terminated(from: type + 1),
                  start < data.count else { return nil }
            return (data[type], data.subdata(in: start..<data.count))
        }
    }

    private static func flacTags(_ bytes: Data) -> Self? {
        let start = id3End(bytes) ?? 0
        guard bytes.ascii(start, 4) == "fLaC" else { return nil }
        var tags = Self()
        var offset = start + 4
        var frontCover: Data?
        while offset + 4 <= bytes.count {
            let type = bytes[offset]
            let body = offset + 4
            let length = bytes.integer(offset + 1, 3) ?? 0
            guard length <= bytes.count - body else { break }
            let end = body + length
            switch type & 0x7F {
            case 0 where length >= 34:
                if let rateAndChannels = bytes.integer(body + 10, 3),
                   let samplesLow = bytes.integer(body + 14, 4) {
                    let rate = rateAndChannels >> 4
                    let samples = Int(bytes[body + 13] & 0x0F) << 32 | samplesLow
                    if rate > 0 {
                        tags.sampleRate = Double(rate)
                        if samples > 0 { tags.duration = Double(samples) / Double(rate) }
                    }
                }
            case 4:
                let comments = bytes.subdata(in: body..<end)
                readVorbisComments(comments, into: &tags, frontCover: &frontCover)
            case 6:
                if let (type, picture) = flacPicture(bytes.subdata(in: body..<end)) {
                    if type == 3 { frontCover = frontCover ?? picture }
                    tags.artwork = tags.artwork ?? picture
                }
            default: break
            }
            if type & 0x80 != 0 { break }
            offset = end
        }
        if let frontCover { tags.artwork = frontCover }
        return tags
    }

    private static func readVorbisComments(_ data: Data, into tags: inout Self, frontCover: inout Data?) {
        guard let vendorSize = data.integer(0, 4, littleEndian: true), vendorSize <= data.count - 8,
              let count = data.integer(4 + vendorSize, 4, littleEndian: true) else { return }
        var offset = 8 + vendorSize
        for _ in 0..<count {
            guard let size = data.integer(offset, 4, littleEndian: true), size <= data.count - offset - 4 else { break }
            let start = offset + 4
            offset = start + size
            guard let entry = String(data: data.subdata(in: start..<offset), encoding: .utf8),
                  let separator = entry.firstIndex(of: "="),
                  let value = String(entry[entry.index(after: separator)...]).audioTagText else { continue }
            switch entry[..<separator].uppercased() {
            case "TITLE": tags.title = tags.title ?? value
            case "ARTIST": tags.artist = tags.artist ?? value
            case "ALBUM": tags.album = tags.album ?? value
            case "LYRICIST": tags.lyricist = tags.lyricist ?? value
            case "COMPOSER": tags.composer = tags.composer ?? value
            case "ARRANGER": tags.arranger = tags.arranger ?? value
            case "LYRICS", "UNSYNCEDLYRICS":
                let lines = AudioLyricsParser.parse(value)
                if tags.lyrics.isEmpty || (!tags.lyrics.contains { $0.seconds != nil } && lines.contains { $0.seconds != nil }) {
                    tags.lyrics = lines
                }
            case "COVERART":
                tags.artwork = tags.artwork ?? Data(base64Encoded: value)
            case "METADATA_BLOCK_PICTURE":
                if let data = Data(base64Encoded: value), let (type, picture) = flacPicture(data) {
                    if type == 3 { frontCover = frontCover ?? picture }
                    tags.artwork = tags.artwork ?? picture
                }
            default: break
            }
        }
    }

    private static func flacPicture(_ data: Data) -> (Int, Data)? {
        guard let type = data.integer(0, 4), let mimeSize = data.integer(4, 4),
              mimeSize <= data.count - 8, data.ascii(8, mimeSize) != "-->",
              let descriptionSize = data.integer(8 + mimeSize, 4) else { return nil }
        let lengthOffset = 12 + mimeSize + descriptionSize + 16
        guard let size = data.integer(lengthOffset, 4), size > 0, size <= data.count - lengthOffset - 4 else { return nil }
        return (type, data.subdata(in: (lengthOffset + 4)..<(lengthOffset + 4 + size)))
    }
}

private extension Data {
    func ascii(_ offset: Int, _ length: Int) -> String? {
        guard offset >= 0, length >= 0, offset <= count - length else { return nil }
        return String(data: subdata(in: offset..<(offset + length)), encoding: .ascii)
    }

    func integer(_ offset: Int, _ length: Int, bits: Int = 8, littleEndian: Bool = false) -> Int? {
        guard offset >= 0, length > 0, offset <= count - length else { return nil }
        var number = 0
        for index in 0..<length {
            let byte = Int(self[offset + (littleEndian ? length - 1 - index : index)])
            guard byte < (1 << bits), number <= (Int.max >> bits) else { return nil }
            number = (number << bits) | byte
        }
        return number
    }

    var withoutID3Unsync: Data {
        var decoded = Data()
        var cursor = 0
        while cursor < count {
            let byte = self[cursor]
            decoded.append(byte)
            cursor += 1
            if byte == 0xFF, cursor < count, self[cursor] == 0 { cursor += 1 }
        }
        return decoded
    }
}
