import AVKit
import Foundation

// Own PiP presentation separately from the media session. The retained hosting
// controller survives dismissal, so closing the full-screen UI does not tear
// down the sample-buffer renderer or AVPlayer used by the system PiP window.
struct GreenfieldPiPExit {
    enum Outcome: Equatable { case restored, closed }
    private enum Restoration { case none, pending, finished(Bool) }
    private var restoration = Restoration.none
    private var stopped = false
    private var finished = false

    mutating func requestRestore() -> Bool {
        guard !stopped, case .none = restoration else { return false }
        restoration = .pending
        return true
    }

    mutating func didRestore(_ success: Bool) -> Outcome? {
        guard case .pending = restoration else { return nil }
        restoration = .finished(success)
        return resolve()
    }

    mutating func didStop() -> Outcome? {
        stopped = true
        return resolve()
    }

    private mutating func resolve() -> Outcome? {
        guard stopped, !finished else { return nil }
        switch restoration {
        case .pending: return nil
        case .none, .finished(false): finished = true; return .closed
        case .finished(true): finished = true; return .restored
        }
    }
}

enum GreenfieldPiPControllerOwnership {
    static func matches(callbackController: ObjectIdentifier, boundController: ObjectIdentifier?,
                        boundPlan: UUID?, activePlan: UUID?) -> Bool {
        callbackController == boundController && boundPlan != nil && boundPlan == activePlan
    }
}

@MainActor
final class GreenfieldPiPDelegate: NSObject, @preconcurrency AVPictureInPictureControllerDelegate {
    private weak var controls: GreenfieldPlaybackControls?
    private weak var controller: AVPictureInPictureController?
    private var planID: UUID?
    private var sessionID: UUID?
    private var exit = GreenfieldPiPExit()
    private var restoreCompletion: ((Bool) -> Void)?

    @discardableResult
    func bind(_ controller: AVPictureInPictureController, to controls: GreenfieldPlaybackControls) -> Bool {
        if sessionID != nil {
            return self.controller === controller && owner(of: controller) === controls
        }
        if self.controller !== controller { self.controller?.delegate = nil }
        self.controls = controls
        self.controller = controller
        planID = controls.renderingPlanID
        if controller.delegate !== self { controller.delegate = self }
        return true
    }

    func invalidate() {
        let oldController = controller
        oldController?.delegate = nil
        controller = nil
        planID = nil
        sessionID = nil
        let completion = restoreCompletion
        restoreCompletion = nil
        completion?(false)
        if oldController?.isPictureInPictureActive == true { oldController?.stopPictureInPicture() }
    }

    private func owner(of controller: AVPictureInPictureController) -> GreenfieldPlaybackControls? {
        guard GreenfieldPiPControllerOwnership.matches(
            callbackController: ObjectIdentifier(controller),
            boundController: self.controller.map(ObjectIdentifier.init),
            boundPlan: planID,
            activePlan: controls?.renderingPlanID
        ) else { return nil }
        return controls
    }

    private func playbackMetrics(_ controls: GreenfieldPlaybackControls) -> [String: String] {
        (controls.readRuntimeTelemetry?() ?? [:]).merging([
            "currentSeconds": String(controls.preciseCurrentSeconds),
            "ownerPlanID": controls.renderingPlanID?.uuidString ?? "-",
            "pipGeneration": String(controls.pictureInPictureSessionGeneration),
            "wantsPlayback": String(controls.wantsPlayback),
            "runtimeSnapshotUptime": String(ProcessInfo.processInfo.systemUptime)
        ]) { _, new in new }
    }

    func pictureInPictureControllerWillStartPictureInPicture(_ controller: AVPictureInPictureController) {
        guard let controls = owner(of: controller), sessionID == nil else { return }
        sessionID = UUID()
        exit = GreenfieldPiPExit()
        controls.pictureInPictureWillStart()
        controls.pipWillStart?()
        controls.event("pip_will_start", metrics: playbackMetrics(controls))
    }

    func pictureInPictureControllerDidStartPictureInPicture(_ controller: AVPictureInPictureController) {
        guard let controls = owner(of: controller), sessionID != nil, !controls.isPictureInPictureActive else { return }
        controls.pictureInPictureStartCompleted()
        controls.isPictureInPictureActive = true
        controls.retainRendererForPictureInPicture?(true)
        controls.event("pip_started", metrics: playbackMetrics(controls))
        controls.pipDidStart?()
    }

    func pictureInPictureControllerWillStopPictureInPicture(_ controller: AVPictureInPictureController) {
        guard let controls = owner(of: controller), sessionID != nil else { return }
        controls.event("pip_will_stop", metrics: playbackMetrics(controls))
    }

    func pictureInPictureController(_ controller: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        guard let controls = owner(of: controller), let sessionID,
              let restore = controls.pipRestore, exit.requestRestore() else {
            completionHandler(false)
            return
        }
        restoreCompletion = completionHandler
        controls.event("pip_restore_requested", metrics: playbackMetrics(controls))
        restore { [weak self, weak controller] success in
            guard let self, let controller, self.sessionID == sessionID,
                  let controls = self.owner(of: controller), let completion = self.restoreCompletion else { return }
            self.restoreCompletion = nil
            let outcome = self.exit.didRestore(success)
            controls.event("pip_restore_completed", metrics: self.playbackMetrics(controls).merging(
                ["success": String(success)]) { _, new in new })
            completion(success)
            self.finish(outcome, controls: controls)
        }
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        guard let controls = owner(of: controller), sessionID != nil else { return }
        finish(exit.didStop(), controls: controls)
    }

    private func finish(_ outcome: GreenfieldPiPExit.Outcome?, controls: GreenfieldPlaybackControls) {
        guard let outcome, sessionID != nil else { return }
        sessionID = nil
        controls.pictureInPictureStartCompleted()
        controls.isPictureInPictureActive = false
        let releaseRenderer = controls.retainRendererForPictureInPicture
        controls.event("pip_stopped", metrics: playbackMetrics(controls).merging(
            ["restoring": String(outcome == .restored)]) { _, new in new })
        if outcome == .closed { controls.pipDidClose?() }
        releaseRenderer?(false)
    }

    func pictureInPictureController(_ controller: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
        guard let controls = owner(of: controller), !controls.isPictureInPictureActive else { return }
        sessionID = nil
        controls.pictureInPictureStartCompleted()
        controls.pictureInPictureUnavailable = true
        controls.event("pip_start_failed", metrics: ["error": error.localizedDescription])
    }
}
