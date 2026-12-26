import Foundation
import os
import Combine
import UIKit
import NetworkMedia

enum DiagnosticLogLevel: String, Codable {
    case info
    case warning
    case error

    var titleKey: String {
        switch self {
        case .info: return "diagnostics.level.info"
        case .warning: return "diagnostics.level.warning"
        case .error: return "diagnostics.level.error"
        }
    }
}
struct DiagnosticLogEntry: Identifiable, Codable {
    let id: UUID
    let date: Date
    let level: DiagnosticLogLevel
    let categoryKey: String
    let messageKey: String
    let detail: String

    init(
        id: UUID = UUID(),
        date: Date,
        level: DiagnosticLogLevel,
        categoryKey: String,
        messageKey: String,
        detail: String
    ) {
        self.id = id
        self.date = date
        self.level = level
        self.categoryKey = categoryKey
        self.messageKey = messageKey
        self.detail = detail
    }

    var exportLine: String {
        let timestamp = Self.timestampFormatter.string(from: date)
        let localizedCategory = NSLocalizedString(categoryKey, comment: "")
        let localizedMessage = NSLocalizedString(messageKey, comment: "")
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedDetail.isEmpty {
            return "[\(timestamp)] \(level.rawValue.uppercased()) \(localizedCategory) - \(localizedMessage)"
        }
        return "[\(timestamp)] \(level.rawValue.uppercased()) \(localizedCategory) - \(localizedMessage) | \(DiagnosticLogStore.redactedDiagnosticText(trimmedDetail))"
    }

    var displayTime: String {
        Self.displayFormatter.string(from: date)
    }

    static func timestampString(from date: Date) -> String {
        timestampFormatter.string(from: date)
    }

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    private static let displayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()
}

struct DiagnosticExportContext {
    let appVersion: String
    let build: String
    let deviceName: String
    let dsmVersion: String?
    let connectionMode: String
    let activeRoute: String
    let cachedSnapshotSavedAt: Date?

    var exportLines: [String] {
        var lines = [
            "App: \(appVersion) (\(build))",
            "iOS: \(UIDevice.current.systemVersion)",
            "Device: \(UIDevice.current.model)",
            "NAS: <redacted>",
            "Connection: \(connectionMode)",
            "Route: \(activeRoute)"
        ]
        if let dsmVersion {
            lines.append("DSM: \(DiagnosticLogStore.redactedDetail(dsmVersion))")
        }
        if let cachedSnapshotSavedAt {
            lines.append("Cached snapshot: \(DiagnosticLogEntry.timestampString(from: cachedSnapshotSavedAt))")
        }
        return lines
    }
}

final class DiagnosticLogStore: ObservableObject {
    static let shared = DiagnosticLogStore(authenticationBudget: .shared)

    @Published private(set) var entries: [DiagnosticLogEntry] = []

    #if DEBUG
    private static let debugConsole = Logger(subsystem: "com.changliwen.nastart", category: "diagnostics")
    #endif
    let launchStartedAt = Date()
    private let launchID = String(UUID().uuidString.prefix(8))
    private struct LaunchAnchor: Codable {
        let id: String
        let date: Date
        let pid: Int32
        let uptimeMs: Int64
        var lastPhase: String
        var lastPhaseDate: Date

        var exportLine: String {
            "processLaunchID=\(id), pid=\(pid), startedAt=\(DiagnosticLogEntry.timestampString(from: date)), "
                + "startUptimeMs=\(uptimeMs), lastScenePhase=\(lastPhase), "
                + "lastScenePhaseAt=\(DiagnosticLogEntry.timestampString(from: lastPhaseDate))"
        }
    }
    private var launchAnchors: [LaunchAnchor] = []
    private var windowStartedAt: Date?
    private(set) var launchWarningCount = 0
    private(set) var launchErrorCount = 0
    private var launchCertificateWarningEvents = 0
    private var launchCertificateWarningLogEntries = 0
    private var unclassifiedCertificateWarningEvents = 0
    private let maxCertificateWarningGroups = 64
    private struct CertificateWarningKey: Hashable {
        let origin: String
        let storedFingerprint: String
        let presentedFingerprint: String
    }
    private struct CertificateWarningGroup {
        let number: Int
        var first: DiagnosticLogEntry
        var lastSeen: Date
        var occurrences = 0
        var logEntries = 0
        var stages: [String: Int] = [:]

        var exportLine: String {
            let firstSeen = DiagnosticLogEntry.timestampString(from: first.date)
            let lastSeen = DiagnosticLogEntry.timestampString(from: self.lastSeen)
            let stageCounts = stages.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: "/")
            return "certificateWarningGroup=C\(number), warningType=pinMismatch, occurrences=\(occurrences), "
                + "logEntries=\(logEntries), firstSeen=\(firstSeen), lastSeen=\(lastSeen), stages=\(stageCounts)"
        }
    }
    private var certificateWarningGroups: [CertificateWarningKey: CertificateWarningGroup] = [:]
    private var launchCertificateWarningCount: Int {
        certificateWarningGroups.count + unclassifiedCertificateWarningEvents
    }
    private let authenticationBudget: AuthenticationRequestBudget?
    private let maxEntries = 1000
    private let maxRetainedPlaybackEntries = 120
    private var retainedPlaybackEntries: [DiagnosticLogEntry] = []
    // Directory queries and their search results must survive a long playback
    // sample in the same launch, independently of the playback log volume.
    private let maxDirectoryEvidenceEntries = 128
    private var directoryEvidence: [DiagnosticLogEntry] = []
    private var playbackPersistenceDirty = false
    private var lastAuthenticationEntries: [String: DiagnosticLogEntry] = [:]
    private struct ResumeRangeEvidence {
        private struct TaskID: Hashable {
            let transfer: String
            let index: Int
        }

        private var tasks: Set<TaskID> = []
        private var lifecycle: [DiagnosticLogEntry] = []
        private var bodyWindows: [DiagnosticLogEntry] = []
        private(set) var omitted = 0
        var stopReason: String?

        var rows: [DiagnosticLogEntry] { lifecycle + bodyWindows }
        var count: Int { lifecycle.count + bodyWindows.count }

        mutating func observe(_ entry: DiagnosticLogEntry, details: [String: String]) {
            guard let stage = DiagnosticLogStore.resumeRangeStage(details),
                  let transfer = details["transferID"], !transfer.isEmpty,
                  let index = details["upstreamTaskIndex"].flatMap(Int.init), index > 0 else { return }
            let task = TaskID(transfer: transfer, index: index)
            let terminal = stage == "upstreamTaskCompleted" || stage == "urlSessionTaskMetrics"
            // URLSession can report terminal evidence after the t4 boundary.
            guard stopReason == nil || (terminal && tasks.contains(task)) else { return }
            if stage == "upstreamBodyProgress" {
                if bodyWindows.count < 64 { bodyWindows.append(entry) } else { omitted += 1 }
            } else if lifecycle.count < 96 {
                lifecycle.append(entry)
                tasks.insert(task)
            } else {
                omitted += 1
            }
        }
    }

    private struct TraceTotals {
        var date: Date
        var windows = 0
        var w0 = 0
        var cancelledEmptyReaderWindows = 0
        var exceptionalReaderWindows: [DiagnosticLogEntry] = []
        var recentBufferTransitions: [DiagnosticLogEntry] = []
        var omittedBufferTransitions = 0
        var entries = 0
        var warnings = 0
        var errors = 0
        var anchors: [String: DiagnosticLogEntry] = [:]
        var recentControls: [DiagnosticLogEntry] = []
        var resumeRanges: ResumeRangeEvidence?
    }
    private var traceTotals: [String: TraceTotals] = [:]
    private var retiredResumeTraceCount = 0
    private var authenticationKey: String { persistenceKey + ".auth" }
    private var playbackKey: String { persistenceKey + ".playback" }
    private let persistenceKey: String
    private var launchAnchorKey: String { persistenceKey + ".launchAnchors" }
    private let defaults: UserDefaults
    private let persistenceQueue = DispatchQueue(
        label: "com.changliwen.nastart.diagnostics-persistence",
        qos: .utility
    )
    private var pendingPersistenceTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, persistenceKey: String = "diagnostics.entries.v1",
         authenticationBudget: AuthenticationRequestBudget? = nil) {
        self.authenticationBudget = authenticationBudget
        self.defaults = defaults
        self.persistenceKey = persistenceKey
        if let data = defaults.data(forKey: launchAnchorKey),
           let saved = try? JSONDecoder().decode([LaunchAnchor].self, from: data) {
            launchAnchors = Array(saved.suffix(8))
        }
        if let saved = defaults.data(forKey: authenticationKey),
           let decoded = try? JSONDecoder().decode([String: DiagnosticLogEntry].self, from: saved) {
            lastAuthenticationEntries = decoded
        }
        if let saved = defaults.data(forKey: playbackKey),
           let decoded = try? JSONDecoder().decode([DiagnosticLogEntry].self, from: saved) {
            retainedPlaybackEntries = Array(decoded.suffix(maxRetainedPlaybackEntries))
        }
        guard
            let data = defaults.data(forKey: persistenceKey),
            let savedEntries = try? JSONDecoder().decode([DiagnosticLogEntry].self, from: data)
        else {
            return
        }
        entries = Array(savedEntries.suffix(maxEntries))
    }

    @MainActor
    func recordProcessPhase(_ phase: String) {
        guard ["launched", "active", "inactive", "background"].contains(phase) else { return }
        let now = Date()
        if let index = launchAnchors.lastIndex(where: { $0.id == launchID }) {
            guard launchAnchors[index].lastPhase != phase else { return }
            launchAnchors[index].lastPhase = phase
            launchAnchors[index].lastPhaseDate = now
        } else {
            launchAnchors.append(LaunchAnchor(id: launchID, date: launchStartedAt,
                pid: ProcessInfo.processInfo.processIdentifier,
                uptimeMs: Int64(ProcessInfo.processInfo.systemUptime * 1_000),
                lastPhase: phase, lastPhaseDate: now))
            launchAnchors = Array(launchAnchors.suffix(8))
        }
        defaults.set(try? JSONEncoder().encode(launchAnchors), forKey: launchAnchorKey)
    }

    func record(
        _ level: DiagnosticLogLevel,
        categoryKey: String,
        messageKey: String,
        details: [String: String] = [:],
        retainForPlayback: Bool = false
    ) {
        let traceID = PlaybackProxyRequestDiagnostics.safeTrace(details["playbackTraceID"])
        let isResumeRangeEvent = messageKey.hasPrefix("diagnostics.media.proxy_transfer_")
            && Self.resumeRangeStage(details) != nil
        var exportDetails = details
        if traceID != "unknown", isResumeRangeEvent {
            exportDetails["rangeObservedUptimeMs"] = String(Int64(ProcessInfo.processInfo.systemUptime * 1_000))
        } else if traceID != "unknown",
                  messageKey.hasPrefix("diagnostics.playback.cold_start.")
                    || messageKey == "diagnostics.playback.next.engine_startup_timing"
                    || messageKey == "diagnostics.playback.next.telemetry_sample" && details["bufferTransition"] != nil
                    || messageKey.hasPrefix("diagnostics.playback.next.replacement_")
                    || messageKey.hasPrefix("diagnostics.playback.next.automatic_downshift_") {
            let uptimeMilliseconds = String(Int64(ProcessInfo.processInfo.systemUptime * 1_000))
            exportDetails["observedUptimeMs"] = uptimeMilliseconds
        }
        let detail = Self.redactedDetails(exportDetails)
        let isReaderWindow = messageKey == "diagnostics.media.proxy_transfer_progress"
            && details["stage"] == "readerTimingWindow" && details["windowBytes"].flatMap(Int64.init) != nil
        Task { @MainActor in
            let entry = DiagnosticLogEntry(date: Date(), level: level, categoryKey: categoryKey,
                                           messageKey: messageKey, detail: detail)
            if traceID != "unknown" {
                self.updateTrace(traceID) { totals in
                    totals.entries += 1
                    if level == .warning { totals.warnings += 1 }
                    if level == .error { totals.errors += 1 }
                    switch messageKey {
                    case "diagnostics.playback.cold_start.t0_play_tap":
                        if details["entrySource"] == "jellyfin.detail.continue",
                           details["isResume"] == "yes", details["networkType"] == "wifi" {
                            totals.resumeRanges = ResumeRangeEvidence()
                        }
                    case "diagnostics.playback.cold_start.t1_media_url_ready":
                        if details["route"] != "direct" || details["viaLocalProxy"] != "yes" {
                            totals.resumeRanges = nil
                        }
                    case "diagnostics.playback.cold_start.t4_resume_plus_two",
                         "diagnostics.playback.next.seek_started",
                         "diagnostics.playback.next.playback_failed", "diagnostics.playback.next.playback_ended":
                        if totals.resumeRanges?.stopReason == nil {
                            totals.resumeRanges?.stopReason = messageKey.split(separator: ".").last.map(String.init)
                        }
                    default:
                        if isResumeRangeEvent { totals.resumeRanges?.observe(entry, details: details) }
                    }
                    if isReaderWindow {
                        totals.windows += 1
                        let isCancelledEmpty = details["readerZeroWindowKind"] == "cancelled"
                        let isZeroRead = details["w0"] == "1" && !isCancelledEmpty
                        if isCancelledEmpty { totals.cancelledEmptyReaderWindows += 1 }
                        if isZeroRead { totals.w0 += 1 }
                        if (isCancelledEmpty || isZeroRead), totals.exceptionalReaderWindows.count < 16 {
                            totals.exceptionalReaderWindows.append(entry)
                        }
                        if totals.anchors["firstReaderWindow"] == nil {
                            totals.anchors["firstReaderWindow"] = entry
                        }
                        totals.anchors["lastReaderWindow"] = entry
                    } else if messageKey == "diagnostics.playback.next.telemetry_sample",
                              details["bufferTransition"] != nil {
                        totals.recentBufferTransitions.append(entry)
                        if totals.recentBufferTransitions.count > 32 {
                            totals.recentBufferTransitions.removeFirst()
                            totals.omittedBufferTransitions += 1
                        }
                    } else if messageKey == "diagnostics.media.proxy_transfer_finished",
                              details["hlsFirstSegmentWaitMs"] != nil {
                        totals.anchors["firstHLSSegment"] = entry
                    } else if Self.traceAnchorKeys.contains(messageKey) {
                        totals.anchors[messageKey] = entry
                    } else if retainForPlayback,
                              messageKey.hasPrefix("diagnostics.playback.next.seek_")
                                || messageKey == "diagnostics.media.seek_input_boundary"
                                || messageKey == "diagnostics.media.seek_control_available" {
                        totals.recentControls.append(entry)
                        if totals.recentControls.count > 120 {
                            totals.recentControls.removeFirst()
                        }
                    }
                }
            }
            self.append(entry, retainForPlayback: retainForPlayback)
        }
    }

    private static func resumeRangeStage(_ details: [String: String]) -> String? {
        guard details["proxyKind"] == "mediaRange", details["startupPrimer"] == "false" else { return nil }
        switch details["stage"] {
        case "upstreamRequestIssued", "upstreamResponseHeaders", "continuationResponse",
             "upstreamBodyProgress", "urlSessionTaskMetrics", "upstreamTaskCompleted",
             "upstreamCancellationRequested", "clientReadEnded":
            return details["stage"]
        default:
            return nil
        }
    }

    func recordCertificateMismatch(origin: String, storedFingerprint: String, presentedFingerprint: String,
                                   details: [String: String], logWarning: Bool) {
        let timestamp = Date()
        // The trust origin and full fingerprints belong to the in-memory key only.
        let key = CertificateWarningKey(origin: origin, storedFingerprint: storedFingerprint,
                                        presentedFingerprint: presentedFingerprint)
        let detail = Self.redactedDetails(details)
        let stage = Self.redactedDiagnosticText(details["stage"] ?? "unspecified")
        Task { @MainActor in
            guard timestamp >= (windowStartedAt ?? launchStartedAt) else { return }
            launchCertificateWarningEvents += 1
            let existing = certificateWarningGroups[key]
            let number = existing?.number
                ?? (certificateWarningGroups.count < maxCertificateWarningGroups ? certificateWarningGroups.count + 1 : nil)
            let group = number.map { "C\($0)" } ?? "unclassified"
            let entry = DiagnosticLogEntry(date: timestamp, level: logWarning ? .warning : .info,
                categoryKey: "diagnostics.category.connection", messageKey: "diagnostics.certificate.pin_mismatch",
                detail: "certificateWarningGroup=\(group), \(detail)")
            if let number {
                var summary = existing ?? CertificateWarningGroup(number: number, first: entry, lastSeen: timestamp)
                if entry.date < summary.first.date { summary.first = entry }
                summary.lastSeen = max(timestamp, summary.lastSeen)
                summary.occurrences += 1
                if logWarning { summary.logEntries += 1 }
                summary.stages[stage, default: 0] += 1
                certificateWarningGroups[key] = summary
            } else {
                unclassifiedCertificateWarningEvents += 1
            }
            if logWarning {
                append(entry, retainForPlayback: false, certificateAlreadyCounted: true)
            }
        }
    }

    private static let traceAnchorKeys: Set<String> = [
        "diagnostics.network_media.playback_proxy",
        "diagnostics.playback.cold_start.t0_play_tap",
        "diagnostics.playback.cold_start.t1_media_url_ready",
        "diagnostics.playback.cold_start.t2_first_byte",
        "diagnostics.playback.cold_start.t3_first_frame",
        "diagnostics.playback.cold_start.t4_resume_plus_two",
        "diagnostics.playback.next.route_selected",
        "diagnostics.playback.next.engine_startup_timing",
        "diagnostics.playback.next.engine_startup_incomplete",
        "diagnostics.playback.next.public_wifi_supply_stall",
        "diagnostics.playback.next.automatic_downshift_requested",
        "diagnostics.playback.next.automatic_downshift_finished",
        "diagnostics.playback.next.original_exploration_finished",
        "diagnostics.playback.next.replacement_speculative_started",
        "diagnostics.playback.next.replacement_speculative_manifest",
        "diagnostics.playback.next.replacement_speculative_manifest_failed",
        "diagnostics.playback.next.replacement_speculative_negotiated",
        "diagnostics.playback.next.replacement_speculative_cancelled",
        "diagnostics.playback.next.shadow_capacity_eligibility",
        "diagnostics.playback.next.shadow_capacity_started",
        "diagnostics.playback.next.shadow_capacity_finished",
        "diagnostics.jellyfin.shadow_capacity_route",
        "diagnostics.playback.next.automatic_upshift_requested",
        "diagnostics.playback.next.replacement_candidate_manifest_prepared",
        "diagnostics.playback.next.replacement_candidate_decoded",
        "diagnostics.playback.next.replacement_candidate_aligned",
        "diagnostics.playback.next.replacement_warmup_failed",
        "diagnostics.playback.next.replacement_committed",
        "diagnostics.playback.next.preload_started",
        "diagnostics.playback.next.preload_completed",
        "diagnostics.playback.next.preload_skipped",
        "diagnostics.playback.next.first_frame",
        "diagnostics.playback.next.resume_buffer_ramp",
        "diagnostics.playback.next.steady_state_buffer",
        "diagnostics.playback.next.playback_failed",
        "diagnostics.media.proxy_transfer_cancelled",
        "diagnostics.media.proxy_transfer_finished",
        "diagnostics.media.hls_warmup_root",
        "diagnostics.media.hls_warmup_media",
        "diagnostics.playback.next.shadow_capacity_recovery_rejected",
        "diagnostics.media.iso_prepared",
        "diagnostics.media.iso_prepare_incomplete"
    ]

    @MainActor
    private func updateTrace(_ traceID: String, change: (inout TraceTotals) -> Void) {
        let date = Date()
        var totals = traceTotals[traceID] ?? TraceTotals(date: date)
        totals.date = date
        change(&totals)
        traceTotals[traceID] = totals
        // Protect formal original-resume traces from the ordinary rotating
        // reader/seek/replacement trace budget, while bounding both pools.
        let isResume = totals.resumeRanges != nil
        let peers = traceTotals.filter { ($0.value.resumeRanges != nil) == isResume }
        if peers.count > (isResume ? 24 : 16),
           let oldest = peers.min(by: { $0.value.date < $1.value.date })?.key {
            traceTotals.removeValue(forKey: oldest)
            if isResume { retiredResumeTraceCount += 1 }
        }
    }

    @MainActor
    func clear() {
        entries.removeAll()
        retainedPlaybackEntries.removeAll()
        directoryEvidence.removeAll()
        playbackPersistenceDirty = false
        lastAuthenticationEntries.removeAll()
        launchAnchors.removeAll()
        defaults.removeObject(forKey: launchAnchorKey)
        traceTotals.removeAll()
        retiredResumeTraceCount = 0
        windowStartedAt = Date()
        launchWarningCount = 0
        launchErrorCount = 0
        launchCertificateWarningEvents = 0
        launchCertificateWarningLogEntries = 0
        unclassifiedCertificateWarningEvents = 0
        certificateWarningGroups.removeAll()
        defaults.removeObject(forKey: authenticationKey)
        pendingPersistenceTask?.cancel()
        pendingPersistenceTask = nil
        let persistenceKey = self.persistenceKey
        let playbackKey = self.playbackKey
        let defaults = self.defaults
        persistenceQueue.async {
            defaults.removeObject(forKey: persistenceKey)
            defaults.removeObject(forKey: playbackKey)
        }
    }

    @MainActor
    func exportText(context: DiagnosticExportContext? = nil, currentLaunchOnly: Bool = false) -> String {
        let cutoff = currentLaunchOnly ? windowStartedAt ?? launchStartedAt : .distantPast
        let selected = entries.filter { $0.date >= cutoff }
        let authentication = authenticationSummary(since: max(cutoff, windowStartedAt ?? .distantPast))
        let traces = traceTotals.sorted { $0.value.date > $1.value.date }
        let windowSummaries = traces.map { trace, totals in
            let omitted = totals.w0 + totals.cancelledEmptyReaderWindows - totals.exceptionalReaderWindows.count
            let reader = totals.windows > 0
                ? "windows=\(totals.windows), w0=\(totals.w0), cancelledEmptyReaderWindows=\(totals.cancelledEmptyReaderWindows), readerWindowStatus=observed, readerZeroWindowEvidenceOmitted=\(omitted)"
                : "readerWindowStatus=notObserved, reason=noInstrumentedReaderWindowForTrace"
            return "Reader playbackTraceID=\(trace), \(reader), "
                + "events=\(totals.entries), warnings=\(totals.warnings), errors=\(totals.errors)"
        }
        let bufferCoverage = traces.compactMap { trace, totals in
            totals.omittedBufferTransitions > 0
                ? "playbackTraceID=\(trace), bufferTransitionEvidenceOmitted=\(totals.omittedBufferTransitions)" : nil
        }
        let resumeRangeCoverage = traces.compactMap { trace, totals -> String? in
            guard let ranges = totals.resumeRanges else { return nil }
            let status = ranges.count > 0 ? "observed" : "notObserved"
            return "playbackTraceID=\(trace), resumeRangeEvidenceStatus=\(status), "
                + "resumeRangeEvidenceRows=\(ranges.count), resumeRangeEvidenceOmitted=\(ranges.omitted)"
                + ", resumeRangeStop=\(ranges.stopReason ?? "windowOpen")"
        }
        let header = String.localizedStringWithFormat(
            NSLocalizedString("diagnostics.export.header", comment: ""),
            selected.count,
            selected.filter { $0.level == .warning }.count,
            selected.filter { $0.level == .error }.count
        )
        let launch = "launchStartedAt=\(DiagnosticLogEntry.timestampString(from: launchStartedAt)), launchID=\(launchID), "
            + "launchWarnings=\(launchWarningCount), launchErrors=\(launchErrorCount), "
            + "launchCertificateWarnings=\(launchCertificateWarningCount), "
            + "launchCertificateWarningEvents=\(launchCertificateWarningEvents), "
            + "launchCertificateWarningLogEntries=\(launchCertificateWarningLogEntries), "
            + "launchCertificateWarningUnclassified=\(unclassifiedCertificateWarningEvents)"
        let contextLines = context.map {
            ["", NSLocalizedString("diagnostics.export.context", comment: "")]
                + $0.exportLines
                + [""]
        } ?? []
        var includedIDs = Set(selected.map(\.id))
        let traceEvidence = traces.flatMap { _, totals in
            var evidence = Array(totals.anchors.values)
            evidence.append(contentsOf: totals.recentControls)
            evidence.append(contentsOf: totals.exceptionalReaderWindows)
            evidence.append(contentsOf: totals.recentBufferTransitions)
            if let ranges = totals.resumeRanges { evidence.append(contentsOf: ranges.rows) }
            return evidence
        }
        let certificateGroups = certificateWarningGroups.values.sorted { $0.number < $1.number }
        var retainedEntries = directoryEvidence + retainedPlaybackEntries
        retainedEntries.append(contentsOf: traceEvidence)
        retainedEntries.append(contentsOf: certificateGroups.map(\.first))
        let archived = retainedEntries
            .filter { $0.date >= cutoff && includedIDs.insert($0.id).inserted }
            .sorted { $0.date < $1.date }
        let exportedEntries = selected + archived
        var availability: [String] = []
        if traces.isEmpty && !exportedEntries.contains(where: { $0.messageKey == "diagnostics.playback.next.route_selected" }) {
            availability.append("playbackStatus=notObserved, reason=noPlaybackTraceInExportScope")
        }
        if !traces.contains(where: { $0.value.windows > 0 })
            && !exportedEntries.contains(where: { $0.messageKey == "diagnostics.media.proxy_transfer_progress"
                && $0.detail.contains("windowBytes=") }) {
            availability.append("readerWindowStatus=notObserved, reason=noInstrumentedReaderWindowInExportScope")
        }
        if !exportedEntries.contains(where: { ["diagnostics.media.iso_prepared",
                                                "diagnostics.media.iso_prepare_incomplete"].contains($0.messageKey) }) {
            availability.append("isoIndexStatus=notObserved, reason=noISOIndexEventInExportScope")
        }
        availability.append("certificateWarningGroupStatus="
            + (unclassifiedCertificateWarningEvents > 0 ? "partial" : (certificateGroups.isEmpty ? "notObserved" : "observed"))
            + ", classifiedGroups=\(certificateGroups.count), unclassifiedEvents=\(unclassifiedCertificateWarningEvents)")
        availability.append("resumeRangeCoverageStatus="
            + (retiredResumeTraceCount > 0 ? "partial" : (resumeRangeCoverage.isEmpty ? "notObserved" : "observed"))
            + ", retiredResumeTraces=\(retiredResumeTraceCount)")
        var section = availability + authentication
        section.append(contentsOf: certificateGroups.map(\.exportLine))
        section.append(contentsOf: windowSummaries)
        section.append(contentsOf: bufferCoverage)
        section.append(contentsOf: resumeRangeCoverage)
        section.append(contentsOf: archived.map(\.exportLine))
        let retained = section.isEmpty ? [] :
            ["", NSLocalizedString("diagnostics.export.recent_playback_evidence", comment: "")] + section + [""]
        let processAnchors = launchAnchors.filter {
            (!currentLaunchOnly || $0.id == launchID) && $0.lastPhaseDate >= cutoff
        }.map(\.exportLine)
        return ([header, launch, "diagnosticExportSchema=2"] + processAnchors + contextLines + retained
            + selected.map(\.exportLine) + ["diagnosticExportComplete=yes, launchID=\(launchID)"]).joined(separator: "\n")
    }

    @MainActor
    private func authenticationSummary(since cutoff: Date) -> [String] {
        var recent = lastAuthenticationEntries.values.filter { $0.date >= cutoff }
        for observation in authenticationBudget?.events ?? [] where observation.date >= cutoff {
            let status: String
            let reason = observation.rejection ?? observation.cooldown.reason
            switch reason {
            case .webDAVUnauthorized, .httpUnauthorized: status = "HTTP401"
            case .sourceBlocked: status = "DSM407"
            case .credentials: status = "DSM400"
            case .accountProtection, .sessionExpired: status = reason.rawValue
            }
            recent.append(DiagnosticLogEntry(date: observation.date, level: .warning,
                categoryKey: "diagnostics.category.connection",
                messageKey: "diagnostics.login.budget",
                detail: Self.redactedDetails([
                    "authenticationPath": observation.path.rawValue,
                    "reason": reason.rawValue,
                    "status": status,
                    "failuresInEpisode": String(observation.cooldown.failures),
                    "failureLimitPerFiveMinutes": "2",
                    "event": observation.blockedLocally ? "localCooldown" : "rejected",
                    "until": DiagnosticLogEntry.timestampString(from: observation.cooldown.until)
                ])))
        }
        return recent.sorted { $0.date > $1.date }.map(\.exportLine)
    }

    /// Format before storing, so a sensitive field does not need to repeat its
    /// key inside its value to be protected. Existing numeric telemetry stays intact.
    static func redactedDetails(_ details: [String: String]) -> String {
        details.filter { !$0.value.isEmpty }.sorted { $0.key < $1.key }.map { field in
            let normalizedKey = field.key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let sensitive = sensitiveFieldExpression?.firstMatch(in: normalizedKey,
                range: NSRange(normalizedKey.startIndex..., in: normalizedKey)) != nil
            let text = field.value
            let address = normalizedKey == "host" || normalizedKey == "address" || normalizedKey == "endpoint"
            let value = sensitive || address ? "<redacted>" : redactedDiagnosticText(text)
            return "\(redactedDetail(field.key))=\(value)"
        }.joined(separator: ", ")
    }

    /// Best-effort protection for exported free text, not an anonymity guarantee.
    /// Only data exports mask structurally recognizable scheme-less addresses.
    /// Dotted names without address structure remain ambiguous, not anonymous.
    static func redactedExportText(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.contains(where: \.isWhitespace),
           let url = URL(string: trimmed), url.scheme != nil, url.host != nil {
            return redactedURL(url)
        }

        var result = value
        if let tokens = exportAddressTokens {
            for match in tokens.matches(in: value, range: NSRange(value.startIndex..., in: value)).reversed() {
                guard let range = Range(match.range, in: result),
                      let replacement = redactedBareExportToken(String(result[range])) else { continue }
                result.replaceSubrange(range, with: replacement)
            }
        }
        return redactedSensitiveText(result)
    }

    private static let exportAddressTokens = try? NSRegularExpression(pattern: #"[^\s<>\"']+"#)
    private static let bareExportAddress = try? NSRegularExpression(pattern:
        #"(?i)^(?://)?(?:[^/\s@]+@)?(?:localhost|\[[0-9a-f:.%]+\]|(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z](?:[a-z0-9-]*[a-z0-9])?|(?:[0-9]{1,3}\.){3}[0-9]{1,3})(?::[^/\s?#]+)?(?:[/?#][^\s]*)?$"#)

    private static func redactedBareExportToken(_ token: String) -> String? {
        if isBareExportAddress(token) { return "<redacted-address>" }
        guard let separator = token.firstIndex(where: { $0 == "=" || $0 == ":" }) else { return nil }
        let label = token[..<separator]
        let address = String(token[token.index(after: separator)...])
        guard let first = label.first, first.isLetter || first == "_",
              label.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }),
              // Keep explicit URL schemes on the established URL-redaction path.
              !(token[separator] == ":" && address.hasPrefix("//")),
              isBareExportAddress(address) else { return nil }
        return String(token[...separator]) + "<redacted-address>"
    }

    private static func isBareExportAddress(_ token: String) -> Bool {
        guard bareExportAddress?.firstMatch(in: token,
            range: NSRange(token.startIndex..., in: token)) != nil else { return false }
        let authority = token.prefix { !"/?#".contains($0) }.lowercased()
        let octets = authority.split(separator: ".", omittingEmptySubsequences: false)
        let ipv4 = octets.count == 4 && octets.allSatisfy { part in
            guard let value = Int(part) else { return false }
            return (0...255).contains(value)
        }
        return token.contains(where: { "/?#@:".contains($0) }) || ipv4
            || authority.hasPrefix("[") || authority == "localhost" || authority.hasSuffix(".local")
    }

    static func redactedHost(_ host: String?) -> String {
        guard let host, !host.isEmpty else { return "-" }
        let parts = host.split(separator: ".").map(String.init)
        if parts.count == 4, parts.allSatisfy({ Int($0) != nil }) {
            return "\(parts[0]).\(parts[1]).*.*"
        }
        guard host.count > 8 else { return host }
        return "\(host.prefix(3))...\(host.suffix(5))"
    }

    static func redactedURL(_ url: URL) -> String {
        let host = redactedHost(url.host)
        if let port = url.port {
            return "\(url.scheme ?? "https")://\(host):\(port)"
        }
        return "\(url.scheme ?? "https")://\(host)"
    }

    static func redactedDetail(_ value: String) -> String {
        redactedSensitiveText(value)
    }

    static func redactedDiagnosticText(_ value: String) -> String {
        let withoutURLs = embeddedURLExpression?.stringByReplacingMatches(in: value,
            range: NSRange(value.startIndex..., in: value), withTemplate: "<redacted-url>") ?? value
        let redacted = redactedExportText(withoutURLs)
        return standaloneAddress?.stringByReplacingMatches(in: redacted,
            range: NSRange(redacted.startIndex..., in: redacted), withTemplate: "<redacted-address>") ?? redacted
    }

    private static let standaloneAddress = try? NSRegularExpression(pattern:
        #"(?i)(?<![\w:])(?:\[[0-9a-f:.]+:[0-9a-f:.]+\](?::[0-9]+)?|(?:[0-9]{1,3}\.){3}[0-9]{1,3}(?::[0-9]+)?|(?:[0-9a-f]{1,4}:){3,}[0-9a-f:]{0,39}|[0-9a-f:]*::[0-9a-f:]*)(?![\w:])"#)


    private static let sensitiveFieldNames = #"_sid|sid|api[_-]?key|apikey|token|access[_-]?token|refresh[_-]?token|authorization|password|passwd|(?:set[_-]?)?cookie|client[_-]?secret|path|filepath|folderpath|selectedpath|requestpath|sourcepath|destinationpath|filename|file_name"#

    private static let sensitiveFieldExpression = try? NSRegularExpression(pattern: "^(?:\(sensitiveFieldNames))$")
    private static let embeddedURLExpression = try? NSRegularExpression(pattern: #"(?i)\b[a-z][a-z0-9+.-]*://[^\s<>\"']+"#)
    private static let sensitiveTextReplacements: [(NSRegularExpression, String)] = {
        let key = #"(?i)((?<![\p{L}\p{N}_])["']?(?:"# + sensitiveFieldNames + #")["']?\s*[=:]\s*)"#
        let patterns: [(String, String)] = [
            (key + #"\"(?:\\.|[^\"\\])*\""#, "$1\"<redacted>\""),
            (key + #"'(?:\\.|[^'\\])*'"#, "$1'<redacted>'"),
            (key + #"\"(?:\\.|[^\"\\])*(?:\\)?$"#, "$1\"<redacted>\""),
            (key + #"'(?:\\.|[^'\\])*(?:\\)?$"#, "$1'<redacted>'"),
            // An unquoted value may contain spaces. Mask conservatively through
            // the next field delimiter instead of exposing the remaining words.
            (key + #"[^\s\"',;&}\]\r\n][^\"',;&}\]\r\n]*"#, "$1<redacted>"),
            (#"(?i)\b(bearer|basic)\s+[a-z0-9._~+/=-]+"#, "$1 <redacted>"),
            (#"(?i)((?:pairing[_ -]?code|pairing)\s*[=:]\s*)[0-9]{6}\b"#, "$1<redacted>")
        ]
        return patterns.compactMap { pattern, replacement in
            guard let expression = try? NSRegularExpression(pattern: pattern) else { return nil }
            return (expression, replacement)
        }
    }()

    private static func redactedSensitiveText(_ value: String) -> String {
        var result = value
        if let urls = embeddedURLExpression {
            for match in urls.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed() {
                guard let range = Range(match.range, in: result) else { continue }
                let address = String(result[range])
                let replacement: String
                if let url = URL(string: address), url.host != nil { replacement = redactedURL(url) }
                else { replacement = "<redacted-url>" }
                result.replaceSubrange(range, with: replacement)
            }
        }

        for (expression, replacement) in sensitiveTextReplacements {
            result = expression.stringByReplacingMatches(in: result,
                range: NSRange(result.startIndex..., in: result), withTemplate: replacement)
        }
        return result
    }

    @MainActor
    private func append(_ entry: DiagnosticLogEntry, retainForPlayback: Bool, certificateAlreadyCounted: Bool = false) {
        if entry.level == .warning {
            launchWarningCount += 1
            if entry.messageKey == "diagnostics.certificate.pin_mismatch" {
                launchCertificateWarningLogEntries += 1
                if !certificateAlreadyCounted {
                    launchCertificateWarningEvents += 1
                    unclassifiedCertificateWarningEvents += 1
                }
            }
        }
        if entry.level == .error { launchErrorCount += 1 }
        entries.append(entry)
        if ["diagnostics.files.folder_operation", "diagnostics.files.folder_search"].contains(entry.messageKey) {
            directoryEvidence.append(entry)
            if directoryEvidence.count > maxDirectoryEvidenceEntries {
                directoryEvidence.removeFirst()
            }
        } else if retainForPlayback {
            playbackPersistenceDirty = true
            retainedPlaybackEntries.append(entry)
            if retainedPlaybackEntries.count > maxRetainedPlaybackEntries {
                retainedPlaybackEntries.removeFirst()
            }
        }
        if ["diagnostics.login.source_blocked", "diagnostics.login.local_cooldown"].contains(entry.messageKey) {
            lastAuthenticationEntries[entry.messageKey] = entry
            defaults.set(try? JSONEncoder().encode(lastAuthenticationEntries), forKey: authenticationKey)
        }
        #if DEBUG
        // iOS 17+ redacts NSLog arguments in the device console, which hides playback
        // timing during real-device runs. The line has already been sanitized.
        Self.debugConsole.log("\(entry.exportLine, privacy: .public)")
        #else
        NSLog("%@", entry.exportLine)
        #endif
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        schedulePersistence(immediately: entry.level == .error)
    }

    @MainActor
    private func schedulePersistence(immediately: Bool) {
        // Keep a fixed batch deadline while events continue arriving. A
        // trailing debounce can postpone all on-disk diagnostics indefinitely
        // during playback. Errors still preempt the pending batch.
        if pendingPersistenceTask != nil, !immediately { return }
        pendingPersistenceTask?.cancel()
        pendingPersistenceTask = Task { @MainActor [weak self] in
            if !immediately {
                try? await Task.sleep(nanoseconds: 750_000_000)
            }
            guard !Task.isCancelled, let self else { return }
            self.pendingPersistenceTask = nil
            let snapshot = self.entries
            let playback = self.playbackPersistenceDirty ? self.retainedPlaybackEntries : nil
            self.playbackPersistenceDirty = false
            let persistenceKey = self.persistenceKey
            let playbackKey = self.playbackKey
            let defaults = self.defaults
            self.persistenceQueue.async {
                guard let data = try? JSONEncoder().encode(snapshot) else { return }
                defaults.set(data, forKey: persistenceKey)
                if let playback, let data = try? JSONEncoder().encode(playback) {
                    defaults.set(data, forKey: playbackKey)
                }
            }
        }
    }
}
