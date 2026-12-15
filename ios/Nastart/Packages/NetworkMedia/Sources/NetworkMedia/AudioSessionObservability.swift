import Foundation
#if os(iOS) || os(tvOS)
import AVFAudio
#endif

public enum AudioRouteChangeAction: String, Equatable, Sendable {
    case pauseOnDeviceDisconnect
    case routeUpdated
}

public enum AudioInterruptionAction: String, Equatable, Sendable {
    case pausedOnBegan
    case keptPausedOnBegan
    case resumedOnEnded
    case keptPausedOnEnded
}

/// Shared audio route-change and interruption policy across iOS, iPadOS, and tvOS.
/// Ensures headphone/Bluetooth/AirPlay disconnects pause playback rather than blasting
/// speakers, and interruptions never hijack paused, stopped, or sleep-timer states.
public enum AudioSessionRoutingPolicy {
    /// Matches `AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue` (2).
    public static let oldDeviceUnavailableReasonRaw: UInt = 2

    public static func reasonLabel(for raw: UInt) -> String {
        switch raw {
        case 1: return "newDeviceAvailable"
        case 2: return "oldDeviceUnavailable"
        case 3: return "categoryChange"
        case 4: return "override"
        case 6: return "wakeFromSleep"
        case 7: return "noSuitableRouteForCategory"
        case 8: return "routeConfigurationChange"
        default: return "unknown(\(raw))"
        }
    }

    public static func routeChangeDecision(
        reasonRaw: UInt,
        wantsPlayback: Bool,
        isStopped: Bool
    ) -> AudioRouteChangeAction {
        guard !isStopped, wantsPlayback, reasonRaw == oldDeviceUnavailableReasonRaw else {
            return .routeUpdated
        }
        return .pauseOnDeviceDisconnect
    }

    public static func shouldResumeAfterInterruption(
        wasPlayingBeforeInterruption: Bool,
        isStopped: Bool,
        pausedBySleepTimer: Bool,
        isPausedByUser: Bool,
        shouldResumeOption: Bool
    ) -> Bool {
        wasPlayingBeforeInterruption
            && !isStopped
            && !pausedBySleepTimer
            && !isPausedByUser
            && shouldResumeOption
    }

    #if os(iOS) || os(tvOS)
    /// Redacts device owner names; keeps hardware port types (e.g. AirPlay, BluetoothA2DPOutput, Speaker).
    public static func portTypes(from route: AVAudioSessionRouteDescription?) -> String {
        let outputs = route?.outputs.map(\.portType.rawValue) ?? []
        return outputs.isEmpty ? "none" : outputs.joined(separator: ",")
    }
    #endif
}

public struct AudioRouteTransitionSnapshot: Equatable, Sendable {
    public let notificationPreviousRoutes: String
    public let lastObservedRoutes: String
    public let currentRoutes: String

    public init(
        notificationPreviousRoutes: String,
        lastObservedRoutes: String,
        currentRoutes: String
    ) {
        self.notificationPreviousRoutes = notificationPreviousRoutes
        self.lastObservedRoutes = lastObservedRoutes
        self.currentRoutes = currentRoutes
    }
}

/// Tracks the app's last observed steady-state output route separately from
/// `AVAudioSessionRouteChangePreviousRouteKey`, because CoreAudio can emit
/// intermediate category/override teardown steps whose previous route differs
/// from the app's earlier steady-state route (without changing playback policy).
public struct AudioRouteObservationTracker: Equatable, Sendable {
    public private(set) var lastObservedRoutes: String?

    public init(lastObservedRoutes: String? = nil) {
        self.lastObservedRoutes = lastObservedRoutes
    }

    public mutating func seedIfUnobserved(_ currentRoutes: String) {
        guard lastObservedRoutes == nil, !currentRoutes.isEmpty else { return }
        lastObservedRoutes = currentRoutes
    }

    public mutating func recordTransition(
        notificationPreviousRoutes: String,
        currentRoutes: String
    ) -> AudioRouteTransitionSnapshot {
        let priorObserved = lastObservedRoutes ?? "unobserved"
        lastObservedRoutes = currentRoutes
        return AudioRouteTransitionSnapshot(
            notificationPreviousRoutes: notificationPreviousRoutes,
            lastObservedRoutes: priorObserved,
            currentRoutes: currentRoutes
        )
    }
}
