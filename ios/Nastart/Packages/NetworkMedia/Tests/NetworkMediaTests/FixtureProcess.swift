#if os(macOS)
import Foundation

private struct FixtureExitTimeout: Error {
    let processIdentifier: Int32
}

extension Process {
    /// Keep XCTest's async teardown off the worker's synchronous run loop.
    func waitForFixtureExit() async throws {
        for _ in 0..<100 {
            guard isRunning else { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        guard !isRunning else { throw FixtureExitTimeout(processIdentifier: processIdentifier) }
    }

    func terminateFixture() async throws {
        if isRunning { terminate() }
        try await waitForFixtureExit()
    }
}
#endif
