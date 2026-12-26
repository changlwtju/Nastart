import AVFoundation
import Combine
import CoreGraphics
import Foundation
import KSPlayer
import UIKit

/// Display scaling options shared across video playback engines and subtitle viewports.
enum VideoPictureMode: String, CaseIterable, Identifiable, Sendable {
    case fit
    case fill
    case stretch

    var id: String { rawValue }

    var localizationKey: String {
        switch self {
        case .fit: return "player.picture_fit"
        case .fill: return "player.picture_fill"
        case .stretch: return "player.picture_stretch"
        }
    }

    var hintLocalizationKey: String {
        switch self {
        case .fit: return "player.picture_fit_hint"
        case .fill: return "player.picture_fill_hint"
        case .stretch: return "player.picture_stretch_hint"
        }
    }

    var systemImage: String {
        switch self {
        case .fit: return "aspectratio"
        case .fill: return "rectangle.arrowtriangle.2.outward"
        case .stretch: return "arrow.left.and.right"
        }
    }

    var subtitlePictureMode: SubtitlePictureMode {
        switch self {
        case .fit: return .fit
        case .fill: return .fill
        case .stretch: return .stretch
        }
    }

    var ksContentMode: UIViewContentMode {
        switch self {
        case .fit: return .scaleAspectFit
        case .fill: return .scaleAspectFill
        case .stretch: return .scaleToFill
        }
    }

    var avVideoGravity: AVLayerVideoGravity {
        switch self {
        case .fit: return .resizeAspect
        case .fill: return .resizeAspectFill
        case .stretch: return .resize
        }
    }

    func next() -> VideoPictureMode {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self) else { return .fit }
        return all[(index + 1) % all.count]
    }
}

enum VideoPanMode: Equatable, Sendable {
    case seeking
    case brightness
    case volume
}

enum VideoDoubleTapZone: Equatable, Sendable {
    case rewind
    case forward

    static let stepSeconds = 10

    var deltaSeconds: Int {
        switch self {
        case .rewind: return -Self.stepSeconds
        case .forward: return Self.stepSeconds
        }
    }
}

enum VideoDoubleTapAction: Equatable, Sendable {
    case togglePlayPause
    case seek(VideoDoubleTapZone)
}

/// Pure hit-zone and drag classification policy for built-in video gestures.
enum VideoPlayerGesturePolicy {
    static let edgeSystemInset: CGFloat = 24

    static func timelineFraction(at x: CGFloat, width: CGFloat, rightToLeft: Bool) -> Double? {
        guard x.isFinite, width.isFinite, width > 0 else { return nil }
        let fraction = x / width
        let physical = min(1, max(0, Double(fraction)))
        return rightToLeft ? 1 - physical : physical
    }

    static func doubleTapAction(
        at locationX: CGFloat,
        playerWidth: CGFloat,
        seekOnDoubleTap: Bool = false
    ) -> VideoDoubleTapAction? {
        guard let zone = doubleTapZone(at: locationX, playerWidth: playerWidth) else {
            return nil
        }
        return seekOnDoubleTap ? .seek(zone) : .togglePlayPause
    }

    static func doubleTapZone(at locationX: CGFloat, playerWidth: CGFloat) -> VideoDoubleTapZone? {
        guard playerWidth.isFinite, playerWidth > 0,
              locationX.isFinite, locationX >= 0, locationX <= playerWidth else {
            return nil
        }
        return locationX < playerWidth * 0.5 ? .rewind : .forward
    }

    /// Prevent video gestures from starting over system edge swipe zones or visible control bars.
    static func allowsDragStart(
        location: CGPoint,
        playerSize: CGSize,
        controlsVisible: Bool,
        topBarExclusion: CGFloat,
        bottomBarExclusion: CGFloat,
        edgeInset: CGFloat = edgeSystemInset,
        panelOpen: Bool = false
    ) -> Bool {
        guard !panelOpen, playerSize.width.isFinite, playerSize.height.isFinite,
              playerSize.width > 0, playerSize.height > 0,
              location.x.isFinite, location.y.isFinite,
              location.x >= 0, location.x <= playerSize.width,
              location.y >= 0, location.y <= playerSize.height else {
            return false
        }
        let safeEdge = edgeInset.isFinite ? max(0, edgeInset) : 0
        let topLimit = controlsVisible && topBarExclusion.isFinite
            ? max(safeEdge, topBarExclusion)
            : safeEdge
        let bottomLimit = controlsVisible && bottomBarExclusion.isFinite
            ? max(safeEdge, bottomBarExclusion)
            : safeEdge
        guard topLimit + bottomLimit < playerSize.height else { return false }
        return location.y >= topLimit && location.y <= playerSize.height - bottomLimit
    }

    static func panMode(startX: CGFloat, translation: CGSize, playerWidth: CGFloat) -> VideoPanMode? {
        guard playerWidth.isFinite, playerWidth > 0,
              startX.isFinite, translation.width.isFinite, translation.height.isFinite else {
            return nil
        }
        let horizontalDistance = abs(translation.width)
        let verticalDistance = abs(translation.height)
        if horizontalDistance > verticalDistance * 1.2 {
            return .seeking
        }
        if verticalDistance > horizontalDistance * 1.2 {
            return startX < playerWidth * 0.5 ? .brightness : .volume
        }
        return nil
    }

    /// Map a vertical drag translation onto a normalized [0, 1] brightness or volume level.
    static func clampedLevel(startValue: Double, translationHeight: CGFloat, playerHeight: CGFloat) -> Double {
        guard playerHeight.isFinite, playerHeight > 0,
              startValue.isFinite, translationHeight.isFinite else {
            return min(max(startValue.isFinite ? startValue : 0, 0), 1)
        }
        let dragRange = Double(max(playerHeight * 0.7, 180))
        let normalized = min(max(startValue, 0), 1)
        return min(max(normalized - Double(translationHeight) / dragRange, 0), 1)
    }

    static func allowsVolumeDrag(at location: CGPoint, playerSize: CGSize) -> Bool {
        location.x >= playerSize.width * 2 / 3 && location.x <= playerSize.width - edgeSystemInset
            && location.y >= playerSize.height * 0.2 && location.y <= playerSize.height * 0.65
    }

    static func volumeLevel(startValue: Double, translationHeight: CGFloat, playerHeight: CGFloat) -> Double {
        let start = min(max(startValue.isFinite ? startValue : 0, 0), 1)
        let requested = clampedLevel(startValue: start, translationHeight: translationHeight, playerHeight: playerHeight)
        return min(max(requested, start - 0.1), start + 0.1)
    }

    static func accumulatedDoubleTapDelta(
        previousDelta: Int?,
        zone: VideoDoubleTapZone,
        lastTapAt: TimeInterval?,
        now: TimeInterval,
        windowSeconds: TimeInterval = 0.9
    ) -> Int {
        guard let previousDelta,
              let lastTapAt,
              now.isFinite, lastTapAt.isFinite,
              now - lastTapAt <= windowSeconds,
              (previousDelta < 0 && zone == .rewind) || (previousDelta > 0 && zone == .forward) else {
            return zone.deltaSeconds
        }
        return previousDelta + zone.deltaSeconds
    }
}

/// Subtitle font scale presets shared between fullscreen text rendering and PiP compositing.
enum PlaybackSubtitleScalePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case small
    case standard
    case large
    case extraLarge

    var id: String { rawValue }

    var localizationKey: String {
        switch self {
        case .small: return "player.subtitles.size.small"
        case .standard: return "player.subtitles.size.standard"
        case .large: return "player.subtitles.size.large"
        case .extraLarge: return "player.subtitles.size.extra_large"
        }
    }

    var multiplier: CGFloat {
        switch self {
        case .small: return 0.82
        case .standard: return 1.0
        case .large: return 1.25
        case .extraLarge: return 1.5
        }
    }
}

struct PlaybackSubtitleAppearance: Codable, Equatable, Sendable {
    static let storageKey = "playback.subtitle.appearance.v1"
    static let verticalOffsetRange: ClosedRange<Double> = -0.02...0.16
    static let verticalOffsetStep: Double = 0.02

    var scalePreset: PlaybackSubtitleScalePreset
    var verticalOffsetFraction: Double

    init(
        scalePreset: PlaybackSubtitleScalePreset = .standard,
        verticalOffsetFraction: Double = 0
    ) {
        self.scalePreset = scalePreset
        self.verticalOffsetFraction = Self.clampedVerticalOffset(verticalOffsetFraction)
    }

    static func clampedVerticalOffset(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        let clamped = min(max(value, verticalOffsetRange.lowerBound), verticalOffsetRange.upperBound)
        return (clamped * 50).rounded() / 50
    }

    mutating func stepVerticalOffset(by delta: Double) {
        verticalOffsetFraction = Self.clampedVerticalOffset(verticalOffsetFraction + delta)
    }

    mutating func resetVerticalOffset() {
        verticalOffsetFraction = 0
    }

    var isDefaultAppearance: Bool {
        scalePreset == .standard && abs(verticalOffsetFraction) < 0.001
    }

    static func load(from defaults: UserDefaults = .standard) -> PlaybackSubtitleAppearance {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(PlaybackSubtitleAppearance.self, from: data) else {
            return PlaybackSubtitleAppearance()
        }
        return PlaybackSubtitleAppearance(
            scalePreset: decoded.scalePreset,
            verticalOffsetFraction: decoded.verticalOffsetFraction
        )
    }

    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

/// Computes bounded fullscreen and PiP caption font size and vertical offset without clipping bilingual text.
enum PlaybackSubtitleLayoutPolicy {
    static func scaledPointSize(baseSize: CGFloat, preset: PlaybackSubtitleScalePreset) -> CGFloat {
        let safeBase = baseSize.isFinite && baseSize > 0 ? baseSize : 16
        return min(34, max(10, safeBase * preset.multiplier))
    }

    static func resolvedBottomInset(
        baseInset: CGFloat,
        videoRect: CGRect,
        verticalOffsetFraction: Double
    ) -> CGFloat {
        let safeBase = baseInset.isFinite ? max(0, baseInset) : 12
        guard videoRect.height.isFinite, videoRect.height > 0 else { return max(6, safeBase) }
        let clampedFraction = PlaybackSubtitleAppearance.clampedVerticalOffset(verticalOffsetFraction)
        let candidate = safeBase + videoRect.height * CGFloat(clampedFraction)
        let upperBound = max(safeBase, videoRect.height * 0.45)
        return min(upperBound, max(6, candidate))
    }

    static func pipFontSize(canvasHeight: CGFloat, preset: PlaybackSubtitleScalePreset) -> CGFloat {
        let safeHeight = canvasHeight.isFinite && canvasHeight > 0 ? canvasHeight : 360
        let base = max(18, safeHeight * 0.05)
        return min(68, max(14, base * preset.multiplier))
    }

    static func pipTextOriginY(
        canvasHeight: CGFloat,
        textHeight: CGFloat,
        verticalOffsetFraction: Double
    ) -> CGFloat {
        let safeHeight = canvasHeight.isFinite && canvasHeight > 0 ? canvasHeight : 360
        let safeTextHeight = textHeight.isFinite && textHeight > 0 ? textHeight : 0
        let clampedFraction = PlaybackSubtitleAppearance.clampedVerticalOffset(verticalOffsetFraction)
        let baselineRatio = 0.91 - CGFloat(clampedFraction)
        let candidate = safeHeight * baselineRatio - safeTextHeight
        let minTop = safeHeight * 0.12
        let maxTop = max(minTop, safeHeight * 0.95 - safeTextHeight)
        return min(maxTop, max(minTop, candidate))
    }
}

private enum PlaybackSubtitleAppearanceSnapshotCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cached = PlaybackSubtitleAppearance.load()

    static func read() -> PlaybackSubtitleAppearanceStore.Snapshot {
        lock.lock()
        defer { lock.unlock() }
        return PlaybackSubtitleAppearanceStore.Snapshot(
            scalePreset: cached.scalePreset,
            verticalOffsetFraction: cached.verticalOffsetFraction
        )
    }

    static func write(_ appearance: PlaybackSubtitleAppearance) {
        lock.lock()
        cached = appearance
        lock.unlock()
    }
}

@MainActor
final class PlaybackSubtitleAppearanceStore: ObservableObject {
    struct Snapshot: Equatable, Sendable {
        let scalePreset: PlaybackSubtitleScalePreset
        let verticalOffsetFraction: Double
    }

    static let shared = PlaybackSubtitleAppearanceStore()

    nonisolated static var currentSnapshot: Snapshot {
        PlaybackSubtitleAppearanceSnapshotCache.read()
    }

    @Published private(set) var appearance: PlaybackSubtitleAppearance
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let loaded = PlaybackSubtitleAppearance.load(from: defaults)
        self.appearance = loaded
        Self.publishSnapshot(loaded)
    }

    func setScalePreset(_ preset: PlaybackSubtitleScalePreset) {
        guard appearance.scalePreset != preset else { return }
        appearance.scalePreset = preset
        persistAndPublish()
    }

    func stepVerticalOffset(by delta: Double) {
        let before = appearance.verticalOffsetFraction
        appearance.stepVerticalOffset(by: delta)
        guard abs(appearance.verticalOffsetFraction - before) > 0.0001 else { return }
        persistAndPublish()
    }

    func resetVerticalOffset() {
        guard abs(appearance.verticalOffsetFraction) > 0.0001 else { return }
        appearance.resetVerticalOffset()
        persistAndPublish()
    }

    func resetAll() {
        appearance = PlaybackSubtitleAppearance()
        persistAndPublish()
    }

    private func persistAndPublish() {
        appearance.save(to: defaults)
        Self.publishSnapshot(appearance)
    }

    private static func publishSnapshot(_ appearance: PlaybackSubtitleAppearance) {
        PlaybackSubtitleAppearanceSnapshotCache.write(appearance)
    }
}

/// Persists per-video subtitle timing offsets (`-10.0...10.0s` in `0.5s` steps).
@MainActor
final class PlaybackSubtitleDelayStore: ObservableObject {
    static let shared = PlaybackSubtitleDelayStore()
    static let storageKey = "playback.subtitle.delays.v1"
    static let delayRange: ClosedRange<Double> = -10.0...10.0
    static let stepSeconds: Double = 0.5
    static let maxStoredVideos = 200

    private struct Record: Codable, Equatable {
        let delaySeconds: Double
        let updatedAt: Date
    }

    @Published private var records: [String: Record]
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([String: Record].self, from: data) {
            self.records = decoded
        } else {
            self.records = [:]
        }
    }

    nonisolated static func clampedDelay(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        let clamped = min(max(value, delayRange.lowerBound), delayRange.upperBound)
        let snapped = (clamped * 2).rounded() / 2
        return abs(snapped) < 0.01 ? 0 : snapped
    }

    nonisolated static func videoKey(localResumeKey: String?, sourceRawValue: String, title: String) -> String {
        if let localResumeKey = localResumeKey?.trimmingCharacters(in: .whitespacesAndNewlines),
           !localResumeKey.isEmpty {
            return localResumeKey
        }
        return "\(sourceRawValue):\(title)"
    }

    func delay(forVideoKey key: String) -> Double {
        guard let record = records[key] else { return 0 }
        return Self.clampedDelay(record.delaySeconds)
    }

    @discardableResult
    func stepDelay(forVideoKey key: String, by delta: Double, now: Date = Date()) -> Double {
        let updated = Self.clampedDelay(delay(forVideoKey: key) + delta)
        setDelay(updated, forVideoKey: key, now: now)
        return updated
    }

    func setDelay(_ delaySeconds: Double, forVideoKey key: String, now: Date = Date()) {
        let normalized = Self.clampedDelay(delaySeconds)
        if abs(normalized) < 0.01 {
            records.removeValue(forKey: key)
        } else {
            records[key] = Record(delaySeconds: normalized, updatedAt: now)
            if records.count > Self.maxStoredVideos {
                let ordered = records.sorted { $0.value.updatedAt > $1.value.updatedAt }
                records = Dictionary(uniqueKeysWithValues: ordered.prefix(Self.maxStoredVideos).map { ($0.key, $0.value) })
            }
        }
        if let data = try? JSONEncoder().encode(records) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    static func formattedDelay(_ delaySeconds: Double) -> String {
        let normalized = clampedDelay(delaySeconds)
        if abs(normalized) < 0.01 {
            return NSLocalizedString("player.subtitles.delay.sync", comment: "")
        }
        if normalized > 0 {
            return String.localizedStringWithFormat(
                NSLocalizedString("player.subtitles.delay.later %0.1f", comment: ""),
                normalized
            )
        }
        return String.localizedStringWithFormat(
            NSLocalizedString("player.subtitles.delay.earlier %0.1f", comment: ""),
            abs(normalized)
        )
    }
}
