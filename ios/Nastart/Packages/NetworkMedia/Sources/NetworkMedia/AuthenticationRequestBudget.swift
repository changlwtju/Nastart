import Foundation

/// Shared by login and protected WebDAV traffic across all configured addresses,
/// accounts and request paths. An anonymous HTTP challenge is not a rejected login.
public final class AuthenticationRequestBudget: @unchecked Sendable {
    public static let shared = AuthenticationRequestBudget()
    @TaskLocal public static var current = shared

    public enum Path: String, Codable, Sendable {
        case scan, healthCheck, playback, preload, dsmLogin, restore
    }

    public enum Rejection: String, Codable, Sendable {
        case webDAVUnauthorized, credentials, accountProtection, sourceBlocked, sessionExpired, httpUnauthorized
    }

    public struct Cooldown: LocalizedError, Codable, Sendable {
        public let until: Date
        public let reason: Rejection
        public let failures: Int
        fileprivate let delay: TimeInterval

        public var errorDescription: String? {
            let seconds = max(0, Int(ceil(until.timeIntervalSinceNow)))
            return networkL("本机鉴权请求已暂停，约 \(seconds) 秒后可重试。")
        }
    }

    public struct Event: Codable, Sendable {
        public let date: Date
        public let path: Path
        public let cooldown: Cooldown
        public let blockedLocally: Bool
        public let rejection: Rejection?
    }

    public struct Ticket: Sendable {
        fileprivate let id: UUID
        fileprivate let path: Path
    }

    private struct Waiter {
        let ticket: Ticket
        let continuation: CheckedContinuation<Ticket, Error>
    }

    private static let firstDelay: TimeInterval = 5 * 60
    private static let maximumDelay: TimeInterval = 30 * 60
    private let lock = NSLock()
    private let defaults: UserDefaults?
    private let now: @Sendable () -> Date
    private struct Persisted: Codable {
        let cooldown: Cooldown
        let rejections: [Event]
    }

    private struct LegacyDSMRejection: Decodable {
        let retryAt: Date
        let delay: TimeInterval
    }

    private let storageKey = "network.authenticationBudget.v1"
    private var state: Cooldown?
    private var active = Set<UUID>()
    private var waiting: [Waiter] = []
    private var recent: [Event] = []

    public init(defaults: UserDefaults? = .standard, now: @escaping @Sendable () -> Date = { Date() }) {
        self.defaults = defaults
        self.now = now
        if let data = defaults?.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(Persisted.self, from: data) {
            state = saved.cooldown
            recent = Array(saved.rejections.suffix(24))
        } else if let data = defaults?.data(forKey: "dsm.login407Cooldown.v1"),
                  let legacy = try? JSONDecoder().decode([String: LegacyDSMRejection].self, from: data),
                  let latest = legacy.values.max(by: { $0.retryAt < $1.retryAt }), latest.retryAt > now() {
            state = Cooldown(until: latest.retryAt, reason: .sourceBlocked, failures: 1, delay: latest.delay)
        }
    }

    public var cooldown: Cooldown? {
        lock.withLock { activeCooldown(at: now()) }
    }

    public var events: [Event] {
        lock.withLock { recent }
    }

    public func acquire(_ path: Path) async throws -> Ticket {
        let ticket = Ticket(id: UUID(), path: path)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.withLock {
                    let date = now()
                    if Task.isCancelled {
                        continuation.resume(throwing: CancellationError())
                    } else if let cooldown = activeCooldown(at: date) {
                        record(ticket, cooldown, at: date, blockedLocally: true)
                        continuation.resume(throwing: cooldown)
                    } else if active.count < 2 {
                        active.insert(ticket.id)
                        continuation.resume(returning: ticket)
                    } else {
                        waiting.append(Waiter(ticket: ticket, continuation: continuation))
                    }
                }
            }
        } onCancel: {
            self.lock.withLock {
                guard let index = self.waiting.firstIndex(where: { $0.ticket.id == ticket.id }) else { return }
                self.waiting.remove(at: index).continuation.resume(throwing: CancellationError())
            }
        }
    }

    public func complete(_ ticket: Ticket, rejection: Rejection? = nil) {
        lock.withLock {
            guard active.remove(ticket.id) != nil else { return }
            let date = now()
            if let rejection {
                let previous = state.flatMap { date.timeIntervalSince($0.until) < Self.maximumDelay ? $0 : nil }
                // The second request already in flight belongs to the same
                // episode. Keep its rejection from doubling a single episode.
                let existing = activeCooldown(at: date)
                let delay = existing?.delay ?? min(Self.maximumDelay, max(Self.firstDelay, (previous?.delay ?? 0) * 2))
                let reason = existing?.reason == .sourceBlocked ? .sourceBlocked : rejection
                let cooldown = Cooldown(until: date.addingTimeInterval(delay), reason: reason,
                                        failures: (existing?.failures ?? 0) + 1, delay: delay)
                state = cooldown
                record(ticket, cooldown, at: date, blockedLocally: false, rejection: rejection)
                let persisted = Persisted(cooldown: cooldown, rejections: Array(recent.filter { !$0.blockedLocally }.suffix(24)))
                defaults?.set(try? JSONEncoder().encode(persisted), forKey: storageKey)
            }
            while let first = waiting.first {
                if let cooldown = activeCooldown(at: date) {
                    waiting.removeFirst()
                    record(first.ticket, cooldown, at: date, blockedLocally: true)
                    first.continuation.resume(throwing: cooldown)
                } else {
                    guard active.count < 2 else { break }
                    waiting.removeFirst()
                    active.insert(first.ticket.id)
                    first.continuation.resume(returning: first.ticket)
                }
            }
        }
    }

    private func activeCooldown(at date: Date) -> Cooldown? {
        guard let state, state.until > date else { return nil }
        return state
    }

    private func record(_ ticket: Ticket, _ cooldown: Cooldown, at date: Date, blockedLocally: Bool,
                        rejection: Rejection? = nil) {
        if blockedLocally, let last = recent.last(where: { $0.path == ticket.path && $0.blockedLocally }),
           date.timeIntervalSince(last.date) < 30, last.cooldown.until == cooldown.until { return }
        recent.append(Event(date: date, path: ticket.path, cooldown: cooldown, blockedLocally: blockedLocally, rejection: rejection))
        if recent.count > 96 { recent.removeFirst(recent.count - 96) }
    }
}
