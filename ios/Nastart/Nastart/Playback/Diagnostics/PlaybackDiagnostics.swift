import AVFoundation
import CryptoKit
import Darwin
import Foundation

/// Route-owned, bounded evidence. URI digests are comparison keys only and are
/// never exported. No global fallback can attach an old request to a new route.
final class PlaybackProxyRequestDiagnostics: @unchecked Sendable {
    private struct Record {
        let localKey: SHA256.Digest
        let upstreamKey: SHA256.Digest
        let transferID: UUID
        let role: String
        let childID: String
    }
    let routeID = UUID()
    private let lock = NSLock()
    private var records: [Record] = []
    private var historyTruncated = false
    private static let limit = 64

    static func safeTrace(_ value: String?) -> String {
        guard let value else { return "unknown" }
        if let uuid = UUID(uuidString: value) { return uuid.uuidString }
        if value.count == 8, value.utf8.allSatisfy({
            (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
        }) { return value.uppercased() }
        return "unknown"
    }

    static func role(for url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        if ext == "m3u8" { return url.path.lowercased().contains("master") ? "masterPlaylist" : "mediaPlaylist" }
        if ["m4s", "ts", "mp4", "aac", "mp3", "ac3", "vtt"].contains(ext) { return "segment" }
        if ["key", "bin"].contains(ext) { return "key" }
        return "unknown"
    }

    func record(localURL: URL, upstreamURL: URL, transferID: UUID, childID: String?) {
        let safeChild = childID.flatMap { value -> String? in
            guard value.count <= 80, !value.isEmpty,
                  value.utf8.allSatisfy({ (97...122).contains($0) || (48...57).contains($0) || $0 == 46 }) else { return nil }
            return value
        }
        let record = Record(localKey: SHA256.hash(data: Data(localURL.absoluteString.utf8)),
            upstreamKey: SHA256.hash(data: Data(upstreamURL.absoluteString.utf8)),
            transferID: transferID, role: Self.role(for: upstreamURL),
            childID: childID == nil ? "root" : (safeChild ?? "unknown"))
        lock.lock(); defer { lock.unlock() }
        if records.count == Self.limit { records.removeFirst(); historyTruncated = true }
        records.append(record)
    }

    func fields(uri: String?) -> [String: String] {
        lock.lock(); defer { lock.unlock() }
        var fields = ["proxyDiagnosticRouteID": routeID.uuidString,
                      "binding": "missingURI", "hlsRole": "unknown",
                      "playlistChildID": "unknown", "transferID": "unknown",
                      "matchingTransfers": "0", "historyTruncated": String(historyTruncated)]
        guard let uri, let url = URL(string: uri),
              ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return fields }
        let key = SHA256.hash(data: Data(url.absoluteString.utf8))
        let matches = records.filter { $0.localKey == key || $0.upstreamKey == key }
        fields["matchingTransfers"] = String(matches.count)
        guard let first = matches.first else { fields["binding"] = "unmatchedURI"; return fields }
        let unique = matches.count == 1 && !historyTruncated
        fields["binding"] = unique ? "exactSingleTransfer" : "ambiguousOrTruncated"
        fields["transferID"] = unique ? first.transferID.uuidString : "unknown"
        if matches.allSatisfy({ $0.role == first.role && $0.childID == first.childID }) {
            fields["hlsRole"] = first.role; fields["playlistChildID"] = first.childID
        }
        return fields
    }
}

enum PlaybackAVFailureDiagnostics {
    private static func safeDomain(_ domain: String) -> String {
        [NSURLErrorDomain, AVFoundationErrorDomain, NSOSStatusErrorDomain,
         NSPOSIXErrorDomain, "CoreMediaErrorDomain", "kCFErrorDomainCFNetwork"].contains(domain) ? domain : "other"
    }

    struct ErrorEvent {
        let domain: String
        let status: Int
        let date: Date?
        let uri: String?
    }

    /// Only typed fields and exact request bindings cross the diagnostic boundary.
    /// Raw URI, server address and error comment are deliberately absent.
    static func fields(events: [ErrorEvent], eventCount: Int? = nil, candidateCurrent: Bool,
                       resource: (String?) -> [String: String]) -> [String: String] {
        var fields = ["candidateCurrentAtFailure": String(candidateCurrent),
                      "candidateErrorLogEvents": String(eventCount ?? events.count),
                      "candidateErrorLogRecorded": String(min(events.count, 4))]
        for (index, event) in events.suffix(4).enumerated() {
            let prefix = "candidateError\(index)_"
            fields[prefix + "domain"] = safeDomain(event.domain)
            fields[prefix + "status"] = String(event.status)
            fields[prefix + "epochSeconds"] = event.date.flatMap {
                $0.timeIntervalSince1970.isFinite ? String($0.timeIntervalSince1970) : nil
            } ?? "unknown"
            for (key, value) in resource(event.uri) { fields[prefix + key] = value }
        }
        return fields
    }

    /// AV errorLog can be empty even when item.error is populated. Inspect only
    /// typed failing-URL keys and one bounded underlying chain; never descriptions
    /// or arbitrary userInfo, which may contain credentials or private paths.
    static func errorChainFields(_ error: NSError?, resource: (String?) -> [String: String]) -> [String: String] {
        var current = error
        var visited = Set<ObjectIdentifier>()
        var fields = ["candidateNSErrorEnd": error == nil ? "missing" : "leaf"]
        var count = 0
        while let error = current, count < 4 {
            guard visited.insert(ObjectIdentifier(error)).inserted else {
                fields["candidateNSErrorEnd"] = "cycle"; break
            }
            let prefix = "candidateNSError\(count)_"
            fields[prefix + "domain"] = safeDomain(error.domain)
            fields[prefix + "code"] = String(error.code)
            let uri = (error.userInfo[NSURLErrorFailingURLErrorKey] as? URL)?.absoluteString
                ?? (error.userInfo[NSURLErrorFailingURLStringErrorKey] as? String)
            for (key, value) in resource(uri) { fields[prefix + key] = value }
            count += 1
            current = error.userInfo[NSUnderlyingErrorKey] as? NSError
            if count == 4, current != nil { fields["candidateNSErrorEnd"] = "limit" }
        }
        fields["candidateNSErrorCount"] = String(count)
        return fields
    }
}

/// Call under the transfer's buffer lock. Upstream received bytes are supplied
/// separately; a partial playlist has sent zero response bytes to AVPlayer.
struct PlaybackPlaylistDeliveryDiagnostics {
    private(set) var headerSendCompleted = false
    private(set) var bodySendCompletedBytes = 0
    mutating func headerCompleted() { headerSendCompleted = true }
    mutating func bodyCompleted(bytes: Int) { bodySendCompletedBytes += max(bytes, 0) }
    func fields(upstreamReceived: Int) -> [String: String] {
        ["playlistUpstreamBodyReceivedBytes": String(upstreamReceived),
         "playlistClientHeaderSendCompleted": String(headerSendCompleted),
         "playlistClientBodySendCompletedBytes": String(bodySendCompletedBytes),
         "deliveredBytesMeaning": "legacyUpstreamPlaylistBodyReceived"]
    }
}

/// A correlation candidate for Jellyfin 10.11.11, never an authentication token
/// or proof that a server job exists. Keep paths and request headers out of logs.
enum PlaybackJellyfinOutputDiagnostics {
    static func mediaPath(path: String?, encoderPath: String?, hasEncoderProtocol: Bool) -> String? {
        if hasEncoderProtocol, let encoderPath, !encoderPath.isEmpty { return encoderPath }
        return path?.isEmpty == false ? path : nil
    }

    static func fields(mediaPath: String?, request: URLRequest, redirectCount: Int) -> [String: String] {
        guard let mediaPath, !mediaPath.isEmpty else { return [:] }
        func unavailable(_ reason: String) -> [String: String] {
            ["jellyfinOutputKeyCandidate": "unknown", "jellyfinOutputKeyBasis": reason]
        }
        guard redirectCount == 0 else { return unavailable("redirectedRequest") }
        guard let agent = request.value(forHTTPHeaderField: "User-Agent"), !agent.isEmpty
        else { return unavailable("missingRequestUserAgent") }
        guard let url = request.url,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        else { return unavailable("missingRequestQuery") }
        let packed = items.filter { $0.name.lowercased() == "params" }
        guard packed.count <= 1 else { return unavailable("repeatedParams") }
        let positional = (packed.first?.value ?? "").components(separatedBy: ";")
        func unique(_ name: String, position: Int) -> String? {
            let values = items.filter { $0.name.lowercased() == name }
            guard values.count <= 1 else { return nil }
            // StreamingHelpers.ParseParams overrides explicit query values
            // only for non-whitespace slots. Keep the slot's original bytes.
            if position < positional.count,
               !positional[position].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return positional[position]
            }
            guard let value = values.first?.value, !value.isEmpty else { return nil }
            return value
        }
        guard let device = unique("deviceid", position: 1) else { return unavailable("missingOrRepeatedDeviceId") }
        guard let session = unique("playsessionid", position: 20) else { return unavailable("missingOrRepeatedPlaySessionId") }
        guard let data = "\(mediaPath)-\(agent)-\(device)-\(session)".data(using: .utf16LittleEndian)
        else { return unavailable("unencodableInput") }
        // .NET constructs Guid from the digest, reversing its first 4/2/2
        // byte groups before ToString("N"). This is not a plain MD5 hex string.
        let digest = Array(Insecure.MD5.hash(data: data))
        let order = [3, 2, 1, 0, 5, 4, 7, 6, 8, 9, 10, 11, 12, 13, 14, 15]
        return ["jellyfinOutputKeyCandidate": order.map { String(format: "%02x", digest[$0]) }.joined(),
                "jellyfinOutputKeyBasis": "10.11.11FormulaActualMetricsRequest"]
    }
}

enum PlaybackStageTiming {
    /// Zero denotes a stage that has not been observed, not a zero-cost stage.
    static func milliseconds(start: Double, end: Double) -> String {
        guard start.isFinite, end.isFinite, start > 0, end >= start else { return "unknown" }
        return String((end - start) * 1000)
    }
}

/// Purely observational 4-point cold-start timing tracer unified by `traceID`.
/// Emits sanitized timing milestones without affecting any playback decision or timeout.
final class PlaybackColdStartTracer: @unchecked Sendable {
    enum Route: String, Sendable {
        case direct
        case transcode
    }

    enum ResponseKind: Equatable, Hashable, Sendable {
        case directRange206
        case directHTTP(Int)
        case hlsMaster
        case hlsPlaylist
        case hlsSegment

        var rawValue: String {
            switch self {
            case .directRange206: return "direct_range_206"
            case .directHTTP(let code): return "direct_http_\(code)"
            case .hlsMaster: return "hls_master"
            case .hlsPlaylist: return "hls_playlist"
            case .hlsSegment: return "hls_segment"
            }
        }

        var isMediaPayload: Bool {
            switch self {
            case .directRange206, .directHTTP, .hlsSegment:
                return true
            case .hlsMaster, .hlsPlaylist:
                return false
            }
        }
    }

    private struct PendingFirstByte {
        let responseKind: ResponseKind
        let httpStatus: Int?
        let uptime: TimeInterval
    }

    private struct TraceState {
        var lastUpdated: TimeInterval
        var t0Uptime: TimeInterval?
        var t1Uptime: TimeInterval?
        var firstByteAny: (uptime: TimeInterval, kind: ResponseKind)?
        var firstByteMedia: (uptime: TimeInterval, kind: ResponseKind)?
        var recordedResponseKinds: Set<ResponseKind> = []
        var pendingPreT1FirstBytes: [PendingFirstByte] = []
        var firstFrameUptime: TimeInterval?
        var didRecordResumeProgress = false
    }

    static let shared = PlaybackColdStartTracer()

    private let lock = NSLock()
    private var traces: [String: TraceState] = [:]
    private let maxTraces = 64
    private let emit: @Sendable (String, [String: String]) -> Void

    init(emit: (@Sendable (String, [String: String]) -> Void)? = nil) {
        self.emit = emit ?? { stage, details in
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.playback.cold_start.\(stage)",
                details: details,
                retainForPlayback: stage == "t3_first_frame" || stage == "t4_resume_plus_two"
            )
        }
    }

    static func makeTraceID() -> String {
        String(UUID().uuidString.prefix(8))
    }

    static func isLoopbackProxy(_ url: URL) -> Bool {
        let host = url.host?.lowercased()
        return host == "127.0.0.1" || host == "localhost"
    }

    func recordPlayTap(
        traceID: String?,
        entrySource: String,
        isResume: Bool,
        plannedStartSeconds: Double,
        container: String?,
        bitrate: Int?,
        networkType: String?,
        now: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) {
        guard let normalizedTraceID = normalizedTrace(traceID), now.isFinite else { return }
        let shouldEmit: Bool = {
            lock.lock()
            defer { lock.unlock() }
            if traces[normalizedTraceID]?.t0Uptime != nil {
                return false
            }
            var state = traces[normalizedTraceID] ?? TraceState(lastUpdated: now)
            state.t0Uptime = now
            state.lastUpdated = now
            traces[normalizedTraceID] = state
            pruneLockedIfNeeded()
            return true
        }()
        guard shouldEmit else { return }
        let safeStart = plannedStartSeconds.isFinite && plannedStartSeconds >= 0 ? plannedStartSeconds : 0
        let safeContainer = Self.sanitizedToken(container?.lowercased()) ?? "unknown"
        let safeNetwork = Self.sanitizedToken(networkType?.lowercased()) ?? "unknown"
        let safeEntry = Self.sanitizedToken(entrySource) ?? "unknown"
        emit("t0_play_tap", [
            "traceID": normalizedTraceID,
            "playbackTraceID": normalizedTraceID,
            "stage": "t0_play_tap",
            "entrySource": safeEntry,
            "isResume": isResume ? "yes" : "no",
            "plannedStartSeconds": String(format: "%.3f", safeStart),
            "container": safeContainer,
            "bitrate": bitrate.flatMap { $0 > 0 ? String($0) : nil } ?? "unknown",
            "networkType": safeNetwork
        ])
    }

    func recordMediaURLReady(
        traceID: String?,
        playbackInfoMs: Int?,
        route: Route,
        viaLocalProxy: Bool,
        now: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) {
        guard let normalizedTraceID = normalizedTrace(traceID), now.isFinite else { return }
        let t0: TimeInterval?
        let flushedPending: [PendingFirstByte]
        let shouldEmit: Bool
        lock.lock()
        if traces[normalizedTraceID]?.t1Uptime != nil {
            t0 = nil
            flushedPending = []
            shouldEmit = false
        } else {
            var state = traces[normalizedTraceID] ?? TraceState(lastUpdated: now)
            state.t1Uptime = now
            state.lastUpdated = now
            t0 = state.t0Uptime
            flushedPending = state.pendingPreT1FirstBytes
            state.pendingPreT1FirstBytes.removeAll()
            traces[normalizedTraceID] = state
            pruneLockedIfNeeded()
            shouldEmit = true
        }
        lock.unlock()
        guard shouldEmit else { return }
        emit("t1_media_url_ready", [
            "traceID": normalizedTraceID,
            "playbackTraceID": normalizedTraceID,
            "stage": "t1_media_url_ready",
            "playbackInfoMs": playbackInfoMs.map { String(max($0, 0)) } ?? "-",
            "route": route.rawValue,
            "viaLocalProxy": viaLocalProxy ? "yes" : "no",
            "t1MinusT0Ms": Self.deltaMilliseconds(from: t0, to: now)
        ])
        for pending in flushedPending {
            emitFirstByte(
                traceID: normalizedTraceID,
                responseKind: pending.responseKind,
                httpStatus: pending.httpStatus,
                t1: now,
                t0: t0,
                observedAt: pending.uptime,
                prewarmedBeforeT1: true
            )
        }
    }

    func recordFirstByte(
        traceID: String?,
        responseKind: ResponseKind,
        httpStatus: Int?,
        now: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) {
        guard let normalizedTraceID = normalizedTrace(traceID), now.isFinite else { return }
        let t1: TimeInterval?
        let t0: TimeInterval?
        let shouldEmit: Bool
        lock.lock()
        var state = traces[normalizedTraceID] ?? TraceState(lastUpdated: now)
        if state.recordedResponseKinds.contains(responseKind) {
            t1 = nil
            t0 = nil
            shouldEmit = false
        } else {
            state.recordedResponseKinds.insert(responseKind)
            if state.firstByteAny == nil {
                state.firstByteAny = (now, responseKind)
            }
            if responseKind.isMediaPayload && state.firstByteMedia == nil {
                state.firstByteMedia = (now, responseKind)
            }
            state.lastUpdated = now
            t1 = state.t1Uptime
            t0 = state.t0Uptime
            if t1 == nil && !responseKind.isMediaPayload {
                // Cellular VOD prewarm can fetch hls_master/hls_playlist before t1_media_url_ready.
                // Hold until t1 arrives so t2MinusT1Ms is computed instead of permanently emitting "-".
                state.pendingPreT1FirstBytes.append(
                    PendingFirstByte(responseKind: responseKind, httpStatus: httpStatus, uptime: now)
                )
                shouldEmit = false
            } else {
                shouldEmit = true
            }
            traces[normalizedTraceID] = state
            pruneLockedIfNeeded()
        }
        lock.unlock()
        guard shouldEmit else { return }
        emitFirstByte(
            traceID: normalizedTraceID,
            responseKind: responseKind,
            httpStatus: httpStatus,
            t1: t1,
            t0: t0,
            observedAt: now,
            prewarmedBeforeT1: false
        )
    }

    func recordFirstFrame(
        traceID: String?,
        engine: String,
        positionSeconds: Double,
        resumed: Bool = false,
        rendererTraceID: String? = nil,
        now: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) {
        guard let normalizedTraceID = normalizedTrace(traceID), now.isFinite else { return }
        let t0: TimeInterval?
        let t1: TimeInterval?
        let t2Ref: (uptime: TimeInterval, kind: ResponseKind)?
        let flushedPending: [PendingFirstByte]
        let shouldEmit: Bool
        lock.lock()
        var state = traces[normalizedTraceID] ?? TraceState(lastUpdated: now)
        if state.firstFrameUptime != nil {
            t0 = nil
            t1 = nil
            t2Ref = nil
            flushedPending = []
            shouldEmit = false
        } else {
            state.firstFrameUptime = now
            state.lastUpdated = now
            t0 = state.t0Uptime
            t1 = state.t1Uptime
            t2Ref = state.firstByteMedia ?? state.firstByteAny
            flushedPending = state.pendingPreT1FirstBytes
            state.pendingPreT1FirstBytes.removeAll()
            traces[normalizedTraceID] = state
            pruneLockedIfNeeded()
            shouldEmit = true
        }
        lock.unlock()
        guard shouldEmit else { return }
        for pending in flushedPending {
            emitFirstByte(
                traceID: normalizedTraceID,
                responseKind: pending.responseKind,
                httpStatus: pending.httpStatus,
                t1: t1 ?? t0,
                t0: t0,
                observedAt: pending.uptime,
                prewarmedBeforeT1: true
            )
        }
        let safePosition = positionSeconds.isFinite && positionSeconds >= 0 ? positionSeconds : 0
        var fields = [
            "traceID": normalizedTraceID,
            "playbackTraceID": normalizedTraceID,
            "stage": "t3_first_frame",
            "engine": Self.sanitizedToken(engine) ?? "unknown",
            "t3MinusT0Ms": Self.deltaMilliseconds(from: t0, to: now),
            "t3MinusT2Ms": Self.deltaMilliseconds(from: t2Ref?.uptime, to: now),
            "t2ReferenceKind": t2Ref?.kind.rawValue ?? "none",
            "positionSeconds": String(format: "%.3f", safePosition),
            "launchKind": resumed ? "resume" : "fromBeginning"
        ]
        if resumed { fields["resumeFirstFrameMs"] = fields["t3MinusT0Ms"] }
        if let rendererTraceID = normalizedTrace(rendererTraceID) { fields["rendererTraceID"] = rendererTraceID }
        emit("t3_first_frame", fields)
    }

    func recordResumeProgress(
        traceID: String?, initialSeconds: Double, positionSeconds: Double,
        isPlaying: Bool, hasUserSeek: Bool, rendererTraceID: String? = nil,
        previousClock: (seconds: Double, uptime: TimeInterval)? = nil,
        now: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) {
        guard isPlaying, !hasUserSeek, initialSeconds.isFinite, initialSeconds > 0,
              positionSeconds.isFinite, positionSeconds - initialSeconds >= 2, now.isFinite,
              let traceID = normalizedTrace(traceID) else { return }
        let times: (tap: TimeInterval, firstFrame: TimeInterval)? = lock.withLock {
            guard var state = traces[traceID], !state.didRecordResumeProgress,
                  let tap = state.t0Uptime, let firstFrame = state.firstFrameUptime,
                  tap <= firstFrame, firstFrame <= now else { return nil }
            state.lastUpdated = now
            state.didRecordResumeProgress = true
            traces[traceID] = state
            return (tap, firstFrame)
        }
        guard let times else { return }
        var fields = [
            "traceID": traceID, "playbackTraceID": traceID, "stage": "t4_resume_plus_two",
            "initialSeconds": String(format: "%.3f", initialSeconds),
            "positionSeconds": String(format: "%.3f", positionSeconds),
            "t4MinusT0Ms": Self.deltaMilliseconds(from: times.tap, to: now),
            "t4MinusT3Ms": Self.deltaMilliseconds(from: times.firstFrame, to: now),
            "evidence": "advancingEngineClockNotSeededPositionOrPresentation"
        ]
        if let rendererTraceID = normalizedTrace(rendererTraceID) { fields["rendererTraceID"] = rendererTraceID }
        fields["thresholdOvershootMediaSeconds"] = String(format: "%.3f", positionSeconds - initialSeconds - 2)
        if let previousClock, previousClock.seconds.isFinite,
           now > previousClock.uptime, now - previousClock.uptime <= 2.5 {
            fields["clockSampleIntervalMs"] = Self.deltaMilliseconds(from: previousClock.uptime, to: now)
            fields["clockSampleAdvanceSeconds"] = String(format: "%.3f", positionSeconds - previousClock.seconds)
        }
        emit("t4_resume_plus_two", fields)
    }

    private func emitFirstByte(
        traceID: String,
        responseKind: ResponseKind,
        httpStatus: Int?,
        t1: TimeInterval?,
        t0: TimeInterval?,
        observedAt: TimeInterval,
        prewarmedBeforeT1: Bool
    ) {
        var details: [String: String] = [
            "traceID": traceID,
            "playbackTraceID": traceID,
            "stage": "t2_first_byte",
            "responseKind": responseKind.rawValue,
            "httpStatus": httpStatus.map(String.init) ?? "-",
            "t2MinusT1Ms": Self.deltaMilliseconds(from: t1, to: observedAt)
        ]
        if prewarmedBeforeT1 {
            details["prewarmedBeforeT1"] = "yes"
            details["t2MinusT0Ms"] = Self.deltaMilliseconds(from: t0, to: observedAt)
        }
        emit("t2_first_byte", details)
    }

    private func normalizedTrace(_ traceID: String?) -> String? {
        guard let raw = traceID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty, raw != "-" else { return nil }
        return raw
    }

    private func pruneLockedIfNeeded() {
        while traces.count > maxTraces {
            guard let oldest = traces.min(by: { $0.value.lastUpdated < $1.value.lastUpdated })?.key else { break }
            traces.removeValue(forKey: oldest)
        }
    }

    private static func deltaMilliseconds(from start: TimeInterval?, to end: TimeInterval) -> String {
        guard let start, start.isFinite, end.isFinite else { return "-" }
        return String(Int(((end - start) * 1000).rounded()))
    }

    private static func sanitizedToken(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let filtered = raw.unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0) || $0 == "." || $0 == "_" || $0 == "-"
        }
        guard !filtered.isEmpty else { return nil }
        return String(String.UnicodeScalarView(filtered))
    }
}

enum PlaybackDiagnosticsEventName: String, Codable, CaseIterable, Sendable {
    case intentCreated = "intent_created"
    case sourceResolveStarted = "source_resolve_started"
    case playbackInfoLoaded = "playback_info_loaded"
    case routeProbeStarted = "route_probe_started"
    case routeProbeSucceeded = "route_probe_succeeded"
    case routeProbeFailed = "route_probe_failed"
    case routeSelected = "route_selected"
    case ioOpenStarted = "io_open_started"
    case ioOpened = "io_opened"
    case rangeRequested = "range_requested"
    case rangeReceived = "range_received"
    case cacheHit = "cache_hit"
    case cacheMiss = "cache_miss"
    case preloadStarted = "preload_started"
    case preloadCompleted = "preload_completed"
    case preloadCancelled = "preload_cancelled"
    case preloadSkipped = "preload_skipped"
    case preloadFailed = "preload_failed"
    case enginePrepareStarted = "engine_prepare_started"
    case engineReady = "engine_ready"
    case firstFrame = "first_frame"
    case bufferUpdated = "buffer_updated"
    case telemetrySample = "telemetry_sample"
    case continuousPlaybackCheckpoint = "continuous_playback_checkpoint"
    case paused = "paused"
    case resumed = "resumed"
    case seekStarted = "seek_started"
    case seekRecovered = "seek_recovered"
    case audioTrackChanged = "audio_track_changed"
    case subtitleChanged = "subtitle_changed"
    case qualityChanged = "quality_changed"
    case backgroundEntered = "background_entered"
    case backgroundRecovered = "background_recovered"
    case pipStarted = "pip_started"
    case pipStopped = "pip_stopped"
    case playbackEnded = "playback_ended"
    case nextItemStarted = "next_item_started"
    case networkConditionChanged = "network_condition_changed"
    case streamInterrupted = "stream_interrupted"
    case fallbackSelected = "fallback_selected"
    case playbackFailed = "playback_failed"
    case playbackStopped = "playback_stopped"
}

struct PlaybackDiagnosticsEvent: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var date: Date
    var name: PlaybackDiagnosticsEventName
    var planID: UUID?
    var routeID: UUID?
    var engineName: String?
    var metrics: [String: String]

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        name: PlaybackDiagnosticsEventName,
        planID: UUID? = nil,
        routeID: UUID? = nil,
        engineName: String? = nil,
        metrics: [String: String] = [:]
    ) {
        self.id = id
        self.date = date
        self.name = name
        self.planID = planID
        self.routeID = routeID
        self.engineName = engineName
        self.metrics = metrics
    }
}

actor PlaybackDiagnosticsRecorder {
    private(set) var events: [PlaybackDiagnosticsEvent] = []
    private let playbackTraceID: String?

    init(playbackTraceID: String? = nil) {
        self.playbackTraceID = playbackTraceID?.isEmpty == false ? playbackTraceID : nil
    }

    func record(_ event: PlaybackDiagnosticsEvent) {
        events.append(event)
        mirrorToAppDiagnostics(event)
    }

    func record(
        _ name: PlaybackDiagnosticsEventName,
        plan: PlaybackPlan? = nil,
        route: PlaybackRoute? = nil,
        engineName: String? = nil,
        metrics: [String: String] = [:]
    ) {
        let event = PlaybackDiagnosticsEvent(
            name: name,
            planID: plan?.id,
            routeID: route?.id ?? plan?.primaryRoute.id,
            engineName: engineName,
            metrics: metrics
        )
        events.append(event)
        mirrorToAppDiagnostics(event)
    }

    func events(for planID: UUID) -> [PlaybackDiagnosticsEvent] {
        events.filter { $0.planID == planID }
    }

    func reset() {
        events.removeAll()
    }

    private func mirrorToAppDiagnostics(_ event: PlaybackDiagnosticsEvent) {
        var details = event.metrics
        details["playbackTraceID"] = playbackTraceID ?? "-"
        if let planID = event.planID {
            details["planID"] = planID.uuidString.prefix(8).description
        }
        if let routeID = event.routeID {
            details["routeID"] = routeID.uuidString.prefix(8).description
        }
        if let engineName = event.engineName {
            details["engine"] = engineName
        }
        let retainedKSSample = details["retainedKSSample"] == "yes"
        if retainedKSSample, let playbackTraceID,
           let estimate = PlaybackRecentThroughputStore.shared.estimateSample(traceID: playbackTraceID,
               now: ProcessInfo.processInfo.systemUptime) {
            details["upstreamEstimatedBitrate"] = String(estimate.bitrate)
            details["upstreamEstimateSource"] = estimate.source.rawValue
            if let latest = estimate.latestEvidenceUptime {
                details["upstreamEvidenceUptimeSeconds"] = String(latest)
            }
        }
        let retainForPlayback = [.playbackFailed, .routeSelected, .firstFrame].contains(event.name) || retainedKSSample
        DiagnosticLogStore.shared.record(
            diagnosticLevel(for: event.name),
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.playback.next.\(event.name.rawValue)",
            details: details,
            retainForPlayback: retainForPlayback
        )
    }

    private func diagnosticLevel(for name: PlaybackDiagnosticsEventName) -> DiagnosticLogLevel {
        switch name {
        case .playbackFailed:
            return .error
        case .routeProbeFailed,
             .preloadFailed,
             .streamInterrupted,
             .fallbackSelected:
            return .warning
        default:
            return .info
        }
    }
}

@MainActor
final class PlaybackTelemetrySampler {
    private static let progressTimeout: TimeInterval = 1.5

    private let recorder: PlaybackDiagnosticsRecorder
    private let plan: PlaybackPlan
    private let engineName: String
    private let sampleInterval: TimeInterval
    private let startedAt = Date()

    private var sampleIndex = 0
    private var lastEmissionAt = Date.distantPast
    private var lastPlaybackSeconds: TimeInterval?
    private var lastProgressAt = Date()
    private var stallStartedAt: Date?
    private var stallCount = 0
    private var lastKSPlayerState: String?
    private var lastRetainedKSSampleAt = Date.distantPast
    private var lastKSByteSample: (uptime: TimeInterval, bytes: Int64)?
    private var lastAVTimeControlStatus: AVPlayer.TimeControlStatus?
    private var hasObservedAVPlayback = false
    private var avBufferedResumeWaitStartedAt: Date?

    init(
        recorder: PlaybackDiagnosticsRecorder,
        plan: PlaybackPlan,
        engineName: String,
        sampleInterval: TimeInterval = 1.0
    ) {
        self.recorder = recorder
        self.plan = plan
        self.engineName = engineName
        self.sampleInterval = max(sampleInterval, 0.25)
    }

    func sampleAVPlayer(
        _ player: AVPlayer,
        item: AVPlayerItem?,
        reason: String,
        force: Bool = false
    ) {
        let now = Date()
        guard force || now.timeIntervalSince(lastEmissionAt) >= sampleInterval else { return }
        lastEmissionAt = now

        let currentSeconds = player.currentTime().seconds
        let playbackSeconds = currentSeconds.isFinite ? currentSeconds : nil
        let status = player.timeControlStatus
        let waitingReason = Self.describe(player.reasonForWaitingToPlay)
        let itemStatus = item.map { Self.describe($0.status) } ?? "-"
        let bufferAhead = item.flatMap { Self.bufferAheadSeconds(for: $0, playbackSeconds: playbackSeconds) }
        let accessLog = item?.accessLog()?.events.last
        let observedBitrate = accessLog?.observedBitrate
        let indicatedBitrate = accessLog?.indicatedBitrate
        let transferDuration = accessLog?.transferDuration
        let bytesTransferred = accessLog?.numberOfBytesTransferred
        let accessLogThroughput = Self.throughputMbps(
            bytes: bytesTransferred,
            duration: transferDuration
        )
        let isBufferEmpty = item?.isPlaybackBufferEmpty == true
        let isLikelyToKeepUp = item?.isPlaybackLikelyToKeepUp == true
        let wasWaiting = lastAVTimeControlStatus == .waitingToPlayAtSpecifiedRate
        let isWaiting = status == .waitingToPlayAtSpecifiedRate
        let observation = updateAVPlaybackState(
            status: status,
            playbackSeconds: playbackSeconds,
            bufferAheadSeconds: bufferAhead,
            isBufferEmpty: isBufferEmpty,
            now: now
        )

        var metrics = baseMetrics(reason: reason, now: now)
        metrics["timeControlStatus"] = Self.describe(status)
        metrics["reasonForWaiting"] = waitingReason
        metrics["itemStatus"] = itemStatus
        metrics["rate"] = Self.format(Double(player.rate))
        metrics["currentSeconds"] = Self.format(playbackSeconds)
        metrics["deltaSeconds"] = Self.format(observation.deltaSeconds)
        metrics["bufferAheadSeconds"] = Self.format(bufferAhead)
        metrics["bufferEmpty"] = isBufferEmpty ? "yes" : "no"
        metrics["likelyToKeepUp"] = isLikelyToKeepUp ? "yes" : "no"
        metrics["loadedRangeCount"] = item.map { String($0.loadedTimeRanges.count) } ?? "-"
        metrics["observedBitrate"] = Self.formatBitrate(observedBitrate)
        metrics["indicatedBitrate"] = Self.formatBitrate(indicatedBitrate)
        metrics["accessLogStalls"] = accessLog.map { String($0.numberOfStalls) } ?? "-"
        metrics["accessLogBytes"] = bytesTransferred.map { String($0) } ?? "-"
        metrics["accessLogTransferMs"] = transferDuration.map { String(Int(($0 * 1000).rounded())) } ?? "-"
        metrics["accessLogThroughputMbps"] = Self.format(accessLogThroughput)
        metrics["videoWidth"] = item.map { Self.format(Double($0.presentationSize.width)) } ?? "-"
        metrics["videoHeight"] = item.map { Self.format(Double($0.presentationSize.height)) } ?? "-"
        metrics["forwardBufferTargetSeconds"] = item.map { Self.format($0.preferredForwardBufferDuration) } ?? "-"
        if wasWaiting != isWaiting { metrics["bufferTransition"] = isWaiting ? "began" : "ended" }
        metrics.merge(observation.stall) { _, new in new }
        emit(metrics)
    }

    func updateAVPlaybackState(
        status: AVPlayer.TimeControlStatus,
        playbackSeconds: TimeInterval?,
        bufferAheadSeconds: TimeInterval?,
        isBufferEmpty: Bool,
        now: Date
    ) -> (deltaSeconds: TimeInterval?, stall: [String: String]) {
        let isWaiting = status == .waitingToPlayAtSpecifiedRate
        let isPlaying = status == .playing
        let hasBufferedReserve = !isBufferEmpty && (bufferAheadSeconds ?? 0) > 0
        if isWaiting, lastAVTimeControlStatus == .paused, hasObservedAVPlayback, hasBufferedReserve {
            avBufferedResumeWaitStartedAt = now
        }
        if let startedAt = avBufferedResumeWaitStartedAt {
            // Preserve the waiting sample. Count it only if reserve is lost
            // or it reaches the existing no-progress window, even if the
            // next sample arrives as playback resumes.
            if (isWaiting && !hasBufferedReserve) || now.timeIntervalSince(startedAt) >= Self.progressTimeout {
                startStall(at: startedAt)
                avBufferedResumeWaitStartedAt = nil
            } else if !isWaiting {
                avBufferedResumeWaitStartedAt = nil
            }
        }
        // Give resumed playback a fresh progress baseline after the pause.
        if status == .paused || (isPlaying && lastAVTimeControlStatus != .playing) {
            lastProgressAt = now
        }
        hasObservedAVPlayback = hasObservedAVPlayback || isPlaying
        lastAVTimeControlStatus = status
        let deltaSeconds = updatePlaybackProgress(playbackSeconds, now: now)
        let stall = updateStallState(
            isWaitingOrEmpty: (isWaiting && avBufferedResumeWaitStartedAt == nil) || (isPlaying && isBufferEmpty),
            isPlaying: isPlaying,
            now: now
        )
        return (deltaSeconds, stall)
    }

    func sampleKSPlayer(
        state: String? = nil,
        currentTime: TimeInterval? = nil,
        totalTime: TimeInterval? = nil,
        bufferedCount: Int? = nil,
        consumeTime: TimeInterval? = nil,
        runtimeMetrics: [String: String] = [:],
        reason: String,
        force: Bool = false
    ) {
        let now = Date()
        let wasBuffering = lastKSPlayerState == "buffering"
        if let state {
            if lastKSPlayerState == "paused", state == "bufferFinished" || state == "playing" {
                lastProgressAt = now
                lastPlaybackSeconds = nil
            }
            lastKSPlayerState = state
        }
        let isBuffering = lastKSPlayerState == "buffering"
        let bufferTransition = wasBuffering != isBuffering
        guard force || bufferTransition || now.timeIntervalSince(lastEmissionAt) >= sampleInterval else { return }
        lastEmissionAt = now

        let playbackSeconds = Self.sanitizedKSPlayerSeconds(currentTime)
        let durationSeconds = Self.sanitizedKSPlayerSeconds(totalTime)
        let deltaSeconds = updatePlaybackProgress(playbackSeconds, now: now)
        let isPlaying = lastKSPlayerState == "playing" || lastKSPlayerState == "bufferFinished"
            || (lastKSPlayerState != "paused" && (deltaSeconds ?? 0) > 0.05)
        let stallState = updateStallState(
            isWaitingOrEmpty: isBuffering,
            isPlaying: isPlaying,
            now: now
        )

        var metrics = baseMetrics(reason: reason, now: now)
        metrics["ksPlayerState"] = state ?? "-"
        metrics["currentSeconds"] = Self.format(playbackSeconds)
        metrics["deltaSeconds"] = Self.format(deltaSeconds)
        metrics["durationSeconds"] = Self.format(durationSeconds)
        metrics["bufferedCount"] = bufferedCount.map(String.init) ?? "-"
        metrics["consumeMs"] = consumeTime.map { String(Int(($0 * 1000).rounded())) } ?? "-"
        metrics.merge(runtimeMetrics) { _, latest in latest }
        metrics.merge(stallState) { _, new in new }
        let uptime = ProcessInfo.processInfo.systemUptime
        if let bytes = runtimeMetrics["bytesRead"].flatMap(Int64.init), bytes >= 0 {
            if let previous = lastKSByteSample, uptime - previous.uptime >= 0.25, bytes >= previous.bytes {
                metrics["engineReadBytesPerSecond"] = Self.format(Double(bytes - previous.bytes) / (uptime - previous.uptime))
            }
            lastKSByteSample = (uptime, bytes)
        }
        if bufferTransition || now.timeIntervalSince(lastRetainedKSSampleAt) >= 5 {
            lastRetainedKSSampleAt = now
            metrics["retainedKSSample"] = "yes"
            metrics["processID"] = String(ProcessInfo.processInfo.processIdentifier)
            metrics["physicalFootprintBytes"] = Self.physicalFootprintBytes().map(String.init) ?? "unknown"
            if bufferTransition { metrics["bufferTransition"] = isBuffering ? "began" : "ended" }
        }
        emit(metrics)
    }

    private static func physicalFootprintBytes() -> UInt64? {
        var info = task_vm_info_data_t()
        let capacity = MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(capacity)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS && info.phys_footprint > 0 ? info.phys_footprint : nil
    }

    func stop(reason: String) {
        var metrics = baseMetrics(reason: reason, now: Date())
        metrics["stallActive"] = stallStartedAt == nil ? "no" : "yes"
        metrics["stallCount"] = String(stallCount)
        emit(metrics)
    }

    private func baseMetrics(reason: String, now: Date) -> [String: String] {
        sampleIndex += 1
        return [
            "sampleReason": reason,
            "sampleIndex": String(sampleIndex),
            "elapsedMs": String(Int((now.timeIntervalSince(startedAt) * 1000).rounded())),
            // Same monotonic clock as local Reader delivery windows.
            "uptimeMs": String(Int((ProcessInfo.processInfo.systemUptime * 1000).rounded())),
            "engine": engineName,
            "routeKind": plan.primaryRoute.routeKind.rawValue,
            "playMethod": plan.primaryRoute.playMethod.rawValue,
            "networkClass": plan.intent.networkContext.networkClass.rawValue,
            "addressKind": plan.intent.connectionContext.addressKind.rawValue
        ]
    }

    private func emit(_ metrics: [String: String]) {
        Task {
            await recorder.record(
                .telemetrySample,
                plan: plan,
                engineName: engineName,
                metrics: metrics
            )
        }
    }

    private func updatePlaybackProgress(
        _ playbackSeconds: TimeInterval?,
        now: Date
    ) -> TimeInterval? {
        guard let playbackSeconds else { return nil }
        defer { lastPlaybackSeconds = playbackSeconds }
        guard let lastPlaybackSeconds else {
            lastProgressAt = now
            return nil
        }
        let delta = playbackSeconds - lastPlaybackSeconds
        if delta > 0.05 {
            lastProgressAt = now
        }
        return delta
    }

    private func updateStallState(
        isWaitingOrEmpty: Bool,
        isPlaying: Bool,
        now: Date
    ) -> [String: String] {
        var metrics: [String: String] = [:]
        let progressRecentlyAdvanced = now.timeIntervalSince(lastProgressAt) < Self.progressTimeout
        let isStalled = isWaitingOrEmpty || (isPlaying && !progressRecentlyAdvanced)
        if isStalled {
            startStall(at: now)
            metrics["stallActive"] = "yes"
            metrics["stallCount"] = String(stallCount)
            if let stallStartedAt {
                metrics["stallDurationMs"] = String(
                    Int((now.timeIntervalSince(stallStartedAt) * 1000).rounded())
                )
            }
        } else {
            if let stallStartedAt {
                metrics["lastStallDurationMs"] = String(
                    Int((now.timeIntervalSince(stallStartedAt) * 1000).rounded())
                )
            }
            stallStartedAt = nil
            metrics["stallActive"] = "no"
            metrics["stallCount"] = String(stallCount)
        }
        return metrics
    }

    private func startStall(at time: Date) {
        guard stallStartedAt == nil else { return }
        stallStartedAt = time
        stallCount += 1
    }

    private static func bufferAheadSeconds(
        for item: AVPlayerItem,
        playbackSeconds: TimeInterval?
    ) -> TimeInterval? {
        PlaybackBufferedReservePolicy.seconds(
            at: playbackSeconds ?? item.currentTime().seconds,
            ranges: item.loadedTimeRanges.map {
                let range = $0.timeRangeValue
                return (start: range.start.seconds, end: range.end.seconds)
            })
    }

    private static func throughputMbps(
        bytes: Int64?,
        duration: TimeInterval?
    ) -> Double? {
        guard let bytes, let duration, duration > 0 else { return nil }
        return Double(bytes) * 8 / duration / 1_000_000
    }

    private static func sanitizedKSPlayerSeconds(_ value: TimeInterval?) -> TimeInterval? {
        let maximumPlausibleMediaDuration: TimeInterval = 24 * 60 * 60
        guard let value,
              value.isFinite,
              value >= 0,
              value <= maximumPlausibleMediaDuration
        else {
            return nil
        }
        return value
    }

    private static func describe(_ status: AVPlayer.TimeControlStatus) -> String {
        switch status {
        case .paused: return "paused"
        case .waitingToPlayAtSpecifiedRate: return "waitingToPlayAtSpecifiedRate"
        case .playing: return "playing"
        @unknown default: return "unknown"
        }
    }

    private static func describe(_ status: AVPlayerItem.Status) -> String {
        switch status {
        case .unknown: return "unknown"
        case .readyToPlay: return "readyToPlay"
        case .failed: return "failed"
        @unknown default: return "unknown"
        }
    }

    private static func describe(_ reason: AVPlayer.WaitingReason?) -> String {
        guard let reason else { return "-" }
        if reason == .evaluatingBufferingRate { return "evaluatingBufferingRate" }
        if reason == .toMinimizeStalls { return "toMinimizeStalls" }
        if reason == .noItemToPlay { return "noItemToPlay" }
        return reason.rawValue
    }

    private static func format(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "-" }
        return String(format: "%.3f", value)
    }

    private static func formatBitrate(_ value: Double?) -> String {
        guard let value, value.isFinite, value > 0 else { return "-" }
        return String(Int(value.rounded()))
    }
}

struct PlaybackMetricKeys {
    static let tapToResolveMs = "tapToResolveMs"
    static let resolveToRouteMs = "resolveToRouteMs"
    static let routeToOpenMs = "routeToOpenMs"
    static let openToReadyMs = "openToReadyMs"
    static let tapToFirstFrameMs = "tapToFirstFrameMs"
    static let firstFramePositionSeconds = "firstFramePositionSeconds"
    static let firstFrameSignal = "firstFrameSignal"
    static let continuousPlaybackSeconds = "continuousPlaybackSeconds"
    static let pauseDurationMs = "pauseDurationMs"
    static let resumeRecoveryMs = "resumeRecoveryMs"
    static let seekTargetSeconds = "seekTargetSeconds"
    static let seekDeltaSeconds = "seekDeltaSeconds"
    static let seekRecoveryMs = "seekRecoveryMs"
    static let bufferAheadSeconds = "bufferAheadSeconds"
    static let rangeRequestCount = "rangeRequestCount"
    static let rangeBytesRead = "rangeBytesRead"
    static let cacheHitBytes = "cacheHitBytes"
    static let cacheMissBytes = "cacheMissBytes"
    static let preloadedBytes = "preloadedBytes"
    static let decodeEngine = "decodeEngine"
    static let renderEngine = "renderEngine"
    static let videoCodec = "videoCodec"
    static let audioCodec = "audioCodec"
    static let subtitleCodec = "subtitleCodec"
    static let routeKind = "routeKind"
    static let playMethod = "playMethod"
    static let networkClass = "networkClass"
    static let connectionAddressKind = "connectionAddressKind"
    static let connectionScheme = "connectionScheme"
    static let connectionPort = "connectionPort"
    static let firstFrameTargetMs = "firstFrameTargetMs"
    static let startupPreloadBytes = "startupPreloadBytes"
    static let blocksFirstFrameUntilStartupPreload = "blocksFirstFrameUntilStartupPreload"
    static let trackSwitchTargetRecoveryMs = "trackSwitchTargetRecoveryMs"
    static let pipRequiresSystemRenderer = "pipRequiresSystemRenderer"
    static let ksPlayerLinked = "ksPlayerLinked"

    private init() {}
}
