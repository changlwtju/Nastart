import Foundation

/// App-hosted certificate anchor lookup for FTPS (`ftpes://`, `ftps://`) and HTTPS storage endpoints.
public enum NetworkMediaTLSAnchorRegistry {
    public typealias AnchorResolver = @Sendable (URL) -> Data?

    private final class State: @unchecked Sendable {
        let lock = NSLock()
        var resolver: AnchorResolver?
    }

    private static let state = State()

    public static func register(resolver: @escaping AnchorResolver) {
        state.lock.lock()
        state.resolver = resolver
        state.lock.unlock()
    }

    public static func reset() {
        state.lock.lock()
        state.resolver = nil
        state.lock.unlock()
    }

    public static func anchor(for url: URL) -> Data? {
        state.lock.lock()
        let resolver = state.resolver
        state.lock.unlock()
        guard let resolver else { return nil }
        return resolver(url)
    }
}
