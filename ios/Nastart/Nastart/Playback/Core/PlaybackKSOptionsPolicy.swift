import Foundation
#if canImport(KSPlayer)
import KSPlayer

/// A cold resume reserves enough media to reach the first playback milestone.
/// Expand only after playback has advanced and the stream has built reserve.
struct PlaybackResumeBufferRamp {
    static let earlyRefillGate: TimeInterval = 0.5
    static let startupWatermarks = KSReadAheadConfiguration.Watermarks(high: 3.5, low: 2.25)

    func canRestoreSteady(advanced: TimeInterval, ahead: TimeInterval, steadyTarget: TimeInterval) -> Bool {
        advanced >= 2 && ahead >= steadyTarget
    }
}

/// Capacity is observed at decoder input. Low-reserve samples avoid
/// mistaking the player's own paused/paced read-ahead for a slow link.
struct PlaybackNetworkReserve {
    enum Level: Int { case normal, tight, severe }
    private(set) var level = Level.normal
    private var constrainedSince: TimeInterval?
    private var healthySince: TimeInterval?

    mutating func sample(now: TimeInterval, ahead: Double, supply: Double?, demand: Double?,
                         rttMilliseconds: Double? = nil) {
        guard now.isFinite, ahead.isFinite, let demand, demand.isFinite, demand > 0 else {
            constrainedSince = nil
            healthySince = nil
            return
        }
        let lowSupply = supply.map { $0.isFinite && $0 < demand * 1.2 } ?? false
        let highLatency = rttMilliseconds.map { $0.isFinite && $0 > 250 } ?? false
        if ahead < 4 && (lowSupply || highLatency) {
            healthySince = nil
            if constrainedSince == nil { constrainedSince = now }
            let elapsed = now - (constrainedSince ?? now)
            if elapsed >= 10 { level = .severe }
            else if elapsed >= 3 && level == .normal { level = .tight }
        } else {
            constrainedSince = nil
            if ahead >= 8 && !(rttMilliseconds.map { $0 > 100 } ?? false) {
                if healthySince == nil { healthySince = now }
                if now - (healthySince ?? now) >= 25 {
                    level = Level(rawValue: max(0, level.rawValue - 1)) ?? .normal
                    healthySince = now
                }
            } else {
                healthySince = nil
            }
        }
    }

    func watermarks(base: TimeInterval) -> KSReadAheadConfiguration.Watermarks {
        switch level {
        case .normal: return .init(high: base, low: base / 2)
        case .tight: return .init(high: max(base, 30), low: max(base / 2, 24))
        case .severe: return .init(high: max(base, 60), low: max(base / 2, 48))
        }
    }

    static func readAheadRate(demand: Double?, ahead: Double) -> Double? {
        guard let demand, demand.isFinite, demand > 0, ahead.isFinite, ahead >= 4 else { return nil }
        return demand * (ahead < 10 ? 2 : 1.35) / 8
    }
}

/// Observe low reserve across brief recoveries. Evaluate before increasing the
/// read budget so a starved stream cannot keep escalating its own demand.
struct PlaybackTVWeakLink {
    enum Trigger: Int { case repeatedBuffering = 1, sustainedBuffering = 2 }
    private var previous: (time: TimeInterval, buffering: Bool)?
    private var lowSince: TimeInterval?
    private var healthySince: TimeInterval?
    private var evidenceSeconds: TimeInterval = 0
    private(set) var bufferingSeconds: TimeInterval = 0
    private(set) var transitions = 0
    private(set) var lowSeconds: TimeInterval = 0

    mutating func sample(now: TimeInterval, ahead: Double, buffering: Bool,
                         supply: Double?, demand: Double) -> Trigger? {
        guard now.isFinite, ahead.isFinite, demand.isFinite, demand > 0 else {
            self = Self()
            return nil
        }
        let elapsed = previous.map { now - $0.time } ?? 0
        if elapsed < 0 || elapsed > 2 { self = Self() }
        defer { previous = (now, buffering) }
        if ahead >= 3 {
            if healthySince == nil { healthySince = now }
            if now - (healthySince ?? now) >= 3 { self = Self() }
            return nil
        }
        healthySince = nil
        if ahead <= 1.25, lowSince == nil { lowSince = now }
        guard let lowSince else { return nil }
        lowSeconds = now - lowSince
        guard let previous else { return nil }
        if previous.buffering != buffering { transitions += 1 }
        if previous.buffering && buffering { bufferingSeconds += elapsed }
        if ahead <= 1.25, let supply, supply.isFinite, supply < demand {
            evidenceSeconds += elapsed
        }
        guard ahead <= 1.25, lowSeconds >= 3, evidenceSeconds >= 1.5 else { return nil }
        if bufferingSeconds >= 7.5 { return .sustainedBuffering }
        if transitions >= 2 && bufferingSeconds >= 2.5 { return .repeatedBuffering }
        return nil
    }
}

/// Shared by the UI-side sampler and the demux queues. The demuxer always
/// bypasses saved pacing decisions while starting or executing a seek.
final class KSReadAheadConfiguration: @unchecked Sendable {
    struct Watermarks: Equatable {
        let high: TimeInterval
        let low: TimeInterval
    }

    private let lock = NSLock()
    private var marks: Watermarks?
    private var rate: Double?

    func update(watermarks: Watermarks?, bytesPerSecond: Double?) {
        lock.lock()
        marks = watermarks
        rate = bytesPerSecond
        lock.unlock()
    }

    func watermarks() -> (high: TimeInterval, low: TimeInterval)? {
        lock.lock()
        defer { lock.unlock() }
        return marks.map { ($0.high, $0.low) }
    }

    func bytesPerSecond() -> Double? {
        lock.lock()
        defer { lock.unlock() }
        return rate
    }
}

/// Opening, timeline recovery and steady playback have separate buffering costs.
@MainActor enum PlaybackKSOptionsPolicy {
    enum Phase { case fromBeginning, resume, seek, audioTrack }

    static func usesFastRecovery(_ plan: PlaybackPlan) -> Bool {
        let container = (plan.primaryRoute.containerHint ?? plan.primaryRoute.url.pathExtension).lowercased()
        return plan.intent.sourceKind == .jellyfin && plan.intent.contentKind != .discImage
            && plan.intent.contentKind != .audio && ["mkv", "mp4", "m4v", "mov"].contains(container)
    }

    static func usesResumeBufferRamp(_ plan: PlaybackPlan) -> Bool {
        plan.timeline.startTime > 0 && usesFastRecovery(plan)
            && plan.isPublicWiFiJellyfinOriginal
    }

    static func usesLANResumeGate(_ plan: PlaybackPlan) -> Bool {
        let container = (plan.primaryRoute.containerHint ?? plan.primaryRoute.url.pathExtension).lowercased()
        return plan.timeline.startTime > 0 && usesFastRecovery(plan)
            && plan.intent.connectionContext.addressKind == .privateIP
            && plan.intent.networkContext.networkClass == .wifi
            && plan.primaryRoute.playMethod == .directPlay
            && plan.primaryRoute.routeKind == .localRangeProxy
            && container == "mkv"
    }

    static func usesEarlyResumeRefill(_ plan: PlaybackPlan) -> Bool {
        usesResumeBufferRamp(plan) || usesLANResumeGate(plan)
    }

    static func bufferGate(_ plan: PlaybackPlan, phase: Phase) -> TimeInterval {
        let startup = max(plan.startupPolicy.minimumPlayableBufferSeconds, 0.25)
        guard usesFastRecovery(plan) else { return startup }
        switch phase {
        case .fromBeginning: return startup
        case .resume, .seek: return min(startup, 0.5)
        case .audioTrack: return min(startup, 0.65)
        }
    }

    static func apply(_ plan: PlaybackPlan, to options: KSOptions) {
        configureDefaultEngine()
        let phase: Phase = plan.timeline.startTime > 0 ? .resume : .fromBeginning
        options.preferredForwardBufferDuration = bufferGate(plan, phase: phase)
#if os(iOS)
        options.initialForwardBufferDuration = usesEarlyResumeRefill(plan) ? 0.25 : nil
#else
        options.initialForwardBufferDuration = usesLANResumeGate(plan) ? 0.25 : nil
#endif
        // VOD keeps a 16 s buffer floor (aligned with the steady-state
        // reserve) so cellular jitter cannot starve the decoder; the
        // fast-start threshold above stays untouched.
        options.maxBufferDuration = max(plan.startupPolicy.minimumPlayableBufferSeconds * 4, 16)
        options.startPlayTime = plan.timeline.startTime
        options.startPlayRate = plan.intent.playbackRate
        options.isAccurateSeek = true
        options.isSecondOpen = false
        // All planned content is VOD. AVFMT_FLAG_NOBUFFER permanently
        // shrinks FFmpeg's probe/buffer behaviour and loses throughput
        // under cellular jitter, so it stays off even on expensive or
        // constrained networks.
        options.nobuffer = false
        let fastResumeProbe = phase == .resume && usesFastRecovery(plan)
        options.probesize = (fastResumeProbe ? 2 : 5) * 1024 * 1024
        options.maxAnalyzeDuration = fastResumeProbe ? 1_000_000 : 2_000_000
        let container = (plan.primaryRoute.containerHint ?? plan.primaryRoute.url.pathExtension)
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let isDisc = plan.intent.contentKind == .discImage
        let isSeekableFile = plan.primaryRoute.routeKind == .localRangeProxy || isDisc
        options.forcedInputFormatName = ffmpegInputFormatName(for: container)
        options.prefersTimestampSeeking = isDisc
        options.formatContextOptions.removeValue(forKey: "short_seek_size")
        if usesLANResumeGate(plan) {
            // The private loopback Range route can consume short forward skips
            // in its current reply. Keep large seeks and the normal seek gate.
            options.formatContextOptions["short_seek_size"] = 256 * 1024
            options.probesize = 1 * 1024 * 1024
        }
#if os(iOS)
        if usesEarlyResumeRefill(plan), container == "mkv" {
            options.forcedInputFormatName = "matroska"
            if !usesLANResumeGate(plan) {
                options.formatContextOptions["short_seek_size"] = 128 * 1024
            }
        }
#endif
        options.formatContextOptions.removeValue(forKey: "seekable")
        options.formatContextOptions.removeValue(forKey: "skip_estimate_duration_from_pts")
        if ["ts", "m2ts", "mts"].contains(container) || (container == "vob" && isSeekableFile) {
            options.isSeekImageSubtitle = false
            options.probesize = isSeekableFile ? 5 * 1024 * 1024 : 1 * 1024 * 1024
            options.maxAnalyzeDuration = isSeekableFile ? 3_000_000 : 1_000_000
            options.formatContextOptions["seekable"] = isSeekableFile ? 1 : 0
            options.formatContextOptions["skip_estimate_duration_from_pts"] = isSeekableFile ? 0 : 1
            if ["ts", "m2ts", "mts"].contains(container) {
                options.maxBufferDuration = max(options.maxBufferDuration, 10)
            }
        } else if isSeekableFile {
            options.formatContextOptions["seekable"] = 1
        }
        if isDisc { options.isSeekImageSubtitle = false }
        // The decoder must reach our local Range/playlist bridge directly.
        // An environment HTTP proxy may still apply to a real upstream URL.
        if PlaybackConnectionContext.make(url: plan.primaryRoute.url).addressKind == .loopback {
            options.formatContextOptions["http_proxy"] = ""
        } else {
            options.formatContextOptions.removeValue(forKey: "http_proxy")
        }
        if plan.primaryRoute.certificatePolicy == .allowPinnedSelfSigned {
            options.formatContextOptions["tls_verify"] = "0"
        }
        if !plan.primaryRoute.headers.isEmpty {
            options.appendHeader(plan.primaryRoute.headers)
        }

        if let userAgent = plan.primaryRoute.headers["User-Agent"] {
            options.userAgent = userAgent
        }
        if let referer = plan.primaryRoute.headers["Referer"] {
            options.referer = referer
        }

    }
    private static func ffmpegInputFormatName(for container: String) -> String? {
        switch container {
        case "ts", "m2ts", "mts":
            return "mpegts"
        case "vob":
            return "mpeg"
        case "mp4", "m4v", "mov":
            return "mov,mp4,m4a,3gp,3g2,mj2"
        case "avi":
            return "avi"
        case "flv":
            return "flv"
        case "wmv", "asf":
            return "asf"
        case "rm", "rmvb":
            return "rm"
        case "m3u8":
            return "hls"
        default:
            return nil
        }
    }

    nonisolated static func preservesHardwareDecodeForTransportStream(
        container: String,
        fieldOrder: FFmpegFieldOrder
    ) -> Bool {
        guard ["ts", "m2ts", "mts"].contains(container.lowercased()) else { return false }
        return [.bb, .bt, .tt, .tb].contains(fieldOrder)
    }

    static func configureDefaultEngine() {
        KSOptions.firstPlayerType = KSMEPlayer.self
        KSOptions.secondPlayerType = KSMEPlayer.self
        KSOptions.logLevel = .info
    }

}
#endif
