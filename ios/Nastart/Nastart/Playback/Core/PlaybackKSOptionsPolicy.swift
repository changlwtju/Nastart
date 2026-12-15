import Foundation
#if canImport(KSPlayer)
import KSPlayer

/// Existing renderer defaults shared by all terminals and sources. Values are
/// extracted unchanged; platform callbacks and presentation remain in adapters.
@MainActor enum PlaybackKSOptionsPolicy {
    static func apply(_ plan: PlaybackPlan, to options: KSOptions) {
        configureDefaultEngine()
        options.preferredForwardBufferDuration = max(plan.startupPolicy.minimumPlayableBufferSeconds, 0.25)
        options.maxBufferDuration = max(plan.startupPolicy.minimumPlayableBufferSeconds * 4, 6)
        options.startPlayTime = plan.timeline.startTime
        options.startPlayRate = plan.intent.playbackRate
        options.isAccurateSeek = true
        options.isSecondOpen = false
        options.nobuffer = plan.intent.networkContext.isExpensive || plan.intent.networkContext.isConstrained
        options.probesize = 5 * 1024 * 1024
        options.maxAnalyzeDuration = 2_000_000
        let container = (plan.primaryRoute.containerHint ?? plan.primaryRoute.url.pathExtension)
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let isDisc = plan.intent.contentKind == .discImage
        let isSeekableFile = plan.primaryRoute.routeKind == .localRangeProxy || isDisc
        options.forcedInputFormatName = ffmpegInputFormatName(for: container)
        options.prefersTimestampSeeking = isDisc
        options.formatContextOptions.removeValue(forKey: "seekable")
        options.formatContextOptions.removeValue(forKey: "skip_estimate_duration_from_pts")
        if ["ts", "m2ts", "mts"].contains(container) || (container == "vob" && isSeekableFile) {
            options.isSeekImageSubtitle = false
            options.probesize = isSeekableFile ? 5 * 1024 * 1024 : 1 * 1024 * 1024
            options.maxAnalyzeDuration = isSeekableFile ? 3_000_000 : 1_000_000
            options.formatContextOptions["seekable"] = isSeekableFile ? 1 : 0
            options.formatContextOptions["skip_estimate_duration_from_pts"] = isSeekableFile ? 0 : 1
        } else if isSeekableFile {
            options.formatContextOptions["seekable"] = 1
        }
        if isDisc { options.isSeekImageSubtitle = false }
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

    static func configureDefaultEngine() {
        KSOptions.firstPlayerType = KSMEPlayer.self
        KSOptions.secondPlayerType = KSMEPlayer.self
        KSOptions.logLevel = .info
    }

}
#endif
