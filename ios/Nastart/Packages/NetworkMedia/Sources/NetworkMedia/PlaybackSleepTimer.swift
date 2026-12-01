import Foundation
import Combine
#if canImport(MediaPlayer)
import MediaPlayer
#endif

/// Sleep timer policy shared across iPhone, iPad, and Apple TV audio and video players.
public enum SleepTimerMode: Equatable, Hashable, Sendable {
    case off
    case afterCurrentItem
    case minutes(Int)

    public static let presetMinutes: [Int] = [15, 30, 60]

    public var isTimedCountdown: Bool {
        if case .minutes(let value) = self { return value > 0 }
        return false
    }
}

/// Manages countdown or end-of-item sleep timer state, pausing active playback
/// and clearing lock-screen / Control Center Now Playing state when triggered.
@MainActor
public final class PlaybackSleepTimer: ObservableObject {
    public static let shared = PlaybackSleepTimer()

    @Published public private(set) var mode: SleepTimerMode = .off
    @Published public private(set) var remainingSeconds: Int?
    @Published public private(set) var deadline: Date?

    private let now: @MainActor () -> Date
    private let tickNanoseconds: UInt64
    private let clearNowPlaying: @MainActor () -> Void

    private var pauseOwner: UUID?
    private var pauseHandler: (@MainActor () -> Void)?
    private var tickTask: Task<Void, Never>?

    public init(
        now: @escaping @MainActor () -> Date = { Date() },
        tickNanoseconds: UInt64 = 1_000_000_000,
        clearNowPlaying: (@MainActor () -> Void)? = nil
    ) {
        self.now = now
        self.tickNanoseconds = max(tickNanoseconds, 5_000_000)
        self.clearNowPlaying = clearNowPlaying ?? {
            #if canImport(MediaPlayer)
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            #endif
        }
    }

    public var isActive: Bool {
        mode != .off
    }

    public var compactBadgeText: String? {
        switch mode {
        case .off:
            return nil
        case .afterCurrentItem:
            return "播完停止"
        case .minutes:
            return Self.formatCountdown(remainingSeconds ?? 0)
        }
    }

    public var statusDescription: String {
        switch mode {
        case .off:
            return "关闭"
        case .afterCurrentItem:
            return "播完当前后停止"
        case .minutes:
            return "剩余 \(Self.formatCountdown(remainingSeconds ?? 0))"
        }
    }

    public func registerPauseHandler(owner: UUID, handler: @escaping @MainActor () -> Void) {
        pauseOwner = owner
        pauseHandler = handler
    }

    public func clearPauseHandler(owner: UUID) {
        guard pauseOwner == owner else { return }
        pauseOwner = nil
        pauseHandler = nil
    }

    public func select(_ nextMode: SleepTimerMode) {
        tickTask?.cancel()
        tickTask = nil

        switch nextMode {
        case .off:
            mode = .off
            deadline = nil
            remainingSeconds = nil
        case .afterCurrentItem:
            mode = .afterCurrentItem
            deadline = nil
            remainingSeconds = nil
        case .minutes(let minutes):
            guard minutes > 0 else {
                cancel()
                return
            }
            let targetDate = now().addingTimeInterval(TimeInterval(minutes * 60))
            startCountdown(mode: .minutes(minutes), deadline: targetDate)
        }
    }

    /// Starts an exact duration in seconds (primarily for deterministic verification).
    public func startCountdown(seconds: TimeInterval) {
        guard seconds.isFinite, seconds > 0 else {
            expireNow()
            return
        }
        let roundedMinutes = max(1, Int(ceil(seconds / 60)))
        startCountdown(mode: .minutes(roundedMinutes), deadline: now().addingTimeInterval(seconds))
    }

    public func cancel() {
        select(.off)
    }

    /// Evaluates the current countdown; pauses and clears Now Playing if expired.
    @discardableResult
    public func evaluateCountdown() -> Bool {
        guard mode.isTimedCountdown, let deadline else { return false }
        let remaining = Int(ceil(deadline.timeIntervalSince(now())))
        if remaining <= 0 {
            expireNow()
            return true
        }
        if remainingSeconds != remaining {
            remainingSeconds = remaining
        }
        return false
    }

    /// Called by players right as the active audio/video track finishes naturally.
    /// Returns true if sleep timer intercepted playback so the queue should NOT advance.
    @discardableResult
    public func handleCurrentItemCompleted() -> Bool {
        guard mode == .afterCurrentItem else {
            return false
        }
        expireNow()
        return true
    }

    public static func formatCountdown(_ totalSeconds: Int) -> String {
        let clamped = max(0, totalSeconds)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let seconds = clamped % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func startCountdown(mode: SleepTimerMode, deadline: Date) {
        tickTask?.cancel()
        self.mode = mode
        self.deadline = deadline
        self.remainingSeconds = max(1, Int(ceil(deadline.timeIntervalSince(now()))))
        let interval = tickNanoseconds
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: interval)
                guard !Task.isCancelled, let self else { return }
                if self.evaluateCountdown() {
                    return
                }
            }
        }
    }

    private func expireNow() {
        tickTask?.cancel()
        tickTask = nil
        mode = .off
        deadline = nil
        remainingSeconds = nil
        pauseHandler?()
        clearNowPlaying()
    }
}
