import Foundation

public enum TVSubtitleSizePreset: String, Codable, CaseIterable, Sendable, Identifiable {
    case small
    case standard
    case large
    case extraLarge

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .small: return "偏小"
        case .standard: return "标准"
        case .large: return "放大"
        case .extraLarge: return "特大"
        }
    }

    public var tvFontSize: Double {
        switch self {
        case .small: return 48
        case .standard: return 58
        case .large: return 68
        case .extraLarge: return 78
        }
    }
}

public enum TVSubtitleVerticalPosition: String, Codable, CaseIterable, Sendable, Identifiable {
    case low
    case standard
    case raised

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .low: return "偏下"
        case .standard: return "标准"
        case .raised: return "偏上"
        }
    }

    public var verticalMargin: Double {
        switch self {
        case .low: return 20
        case .standard: return 52
        case .raised: return 96
        }
    }
}

public struct TVSubtitlePreferences: Codable, Equatable, Sendable {
    public static let storageKey = "tv.subtitle.preferences.v1"
    public static let delayRange: ClosedRange<Double> = -10.0...10.0

    public var sizePreset: TVSubtitleSizePreset
    public var verticalPosition: TVSubtitleVerticalPosition
    public var delaySeconds: Double

    public init(
        sizePreset: TVSubtitleSizePreset = .standard,
        verticalPosition: TVSubtitleVerticalPosition = .standard,
        delaySeconds: Double = 0
    ) {
        self.sizePreset = sizePreset
        self.verticalPosition = verticalPosition
        self.delaySeconds = Self.clampedDelay(delaySeconds)
    }

    public static func clampedDelay(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        let clamped = min(max(value, delayRange.lowerBound), delayRange.upperBound)
        return (clamped * 2).rounded() / 2
    }

    public mutating func stepDelay(by delta: Double) {
        delaySeconds = Self.clampedDelay(delaySeconds + delta)
    }

    public mutating func resetDelay() {
        delaySeconds = 0
    }

    public var formattedDelay: String {
        if abs(delaySeconds) < 0.01 { return "0.0 秒" }
        return String(format: "%+.1f 秒", delaySeconds)
    }

    public static func load(from defaults: UserDefaults = .standard) -> TVSubtitlePreferences {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(TVSubtitlePreferences.self, from: data) else {
            return TVSubtitlePreferences()
        }
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

public enum TVDynamicRangeMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case auto
    case hdrPreferred
    case sdrOnly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .auto: return "自动匹配片源（推荐）"
        case .hdrPreferred: return "优先 HDR10 / 杜比视界"
        case .sdrOnly: return "锁定 SDR 输出"
        }
    }

    public var summary: String {
        switch self {
        case .auto: return "根据当前片源色域与显示设备能力自动切换动态范围"
        case .hdrPreferred: return "显示支持 HDR 时尽量以高动态范围输出"
        case .sdrOnly: return "强制输出标准动态范围（适合未开启 HDR 映射的显示设备）"
        }
    }
}

public enum TVResolvedHDRMode: String, Codable, Equatable, Sendable {
    case sdr
    case hdr10
    case hlg
    case dolbyVision

    public var badgeText: String {
        switch self {
        case .sdr: return "SDR"
        case .hdr10: return "HDR10"
        case .hlg: return "HLG"
        case .dolbyVision: return "杜比视界"
        }
    }

    public var isHDR: Bool { self != .sdr }
}

public struct TVHDRPreferences: Codable, Equatable, Sendable {
    public static let storageKey = "tv.hdr.preferences.v1"

    public var dynamicRangeMode: TVDynamicRangeMode
    public var matchFrameRate: Bool

    public init(dynamicRangeMode: TVDynamicRangeMode = .auto, matchFrameRate: Bool = true) {
        self.dynamicRangeMode = dynamicRangeMode
        self.matchFrameRate = matchFrameRate
    }

    public static func detectedSourceRange(from rangeType: String?) -> TVResolvedHDRMode {
        let normalized = rangeType?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        if normalized.contains("dovi") || normalized.contains("dolby") {
            return .dolbyVision
        }
        if normalized.contains("hlg") {
            return .hlg
        }
        if normalized.contains("hdr") || normalized.contains("pq") {
            return .hdr10
        }
        return .sdr
    }

    public func resolvedOutputMode(contentRangeType: String?, deviceSupportsHDR: Bool) -> TVResolvedHDRMode {
        let content = Self.detectedSourceRange(from: contentRangeType)
        guard deviceSupportsHDR else { return .sdr }
        switch dynamicRangeMode {
        case .sdrOnly:
            return .sdr
        case .auto:
            return content
        case .hdrPreferred:
            return content.isHDR ? content : .hdr10
        }
    }

    public static func load(from defaults: UserDefaults = .standard) -> TVHDRPreferences {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(TVHDRPreferences.self, from: data) else {
            return TVHDRPreferences()
        }
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

public enum SidecarSubtitleMatcher: Sendable {
    public static let supportedExtensions: Set<String> = ["srt", "ass", "ssa", "vtt"]

    public static func matchingPaths<S: Sequence>(
        videoPath: String,
        candidates: S
    ) -> [String] where S.Element == String {
        let videoURL = URL(fileURLWithPath: videoPath)
        let videoParent = videoURL.deletingLastPathComponent().path
        let videoStem = videoURL.deletingPathExtension().lastPathComponent.lowercased()
        guard !videoStem.isEmpty else { return [] }

        let matches = candidates.filter { candidate in
            let candidateURL = URL(fileURLWithPath: candidate)
            let ext = candidateURL.pathExtension.lowercased()
            guard supportedExtensions.contains(ext) else { return false }
            guard candidateURL.deletingLastPathComponent().path == videoParent else { return false }
            let candidateStem = candidateURL.deletingPathExtension().lastPathComponent.lowercased()
            return candidateStem == videoStem || candidateStem.hasPrefix(videoStem + ".")
        }

        return matches.sorted { lhs, rhs in
            let lScore = priorityScore(lhs, videoStem: videoStem)
            let rScore = priorityScore(rhs, videoStem: videoStem)
            if lScore != rScore { return lScore < rScore }
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
    }

    private static func priorityScore(_ path: String, videoStem: String) -> Int {
        let lower = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent.lowercased()
        if lower == videoStem { return 0 }
        let chineseMarkers = [".zh", ".chs", ".cht", ".sc", ".tc", ".chi", ".chinese", ".简", ".繁"]
        if chineseMarkers.contains(where: { lower.contains($0) }) { return 1 }
        return 2
    }
}
