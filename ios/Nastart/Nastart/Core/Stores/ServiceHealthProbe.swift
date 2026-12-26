import Foundation
import NetworkMedia

struct ServiceHealthSnapshot: Equatable, Sendable {
    let status: ServiceStatus
    let latencyMilliseconds: Int?
    let checkedAt: Date
    let httpStatusCode: Int?
    let certificateUntrusted: Bool

    init(
        status: ServiceStatus,
        latencyMilliseconds: Int?,
        checkedAt: Date,
        httpStatusCode: Int? = nil,
        certificateUntrusted: Bool = false
    ) {
        self.status = status
        self.latencyMilliseconds = latencyMilliseconds
        self.checkedAt = checkedAt
        self.httpStatusCode = httpStatusCode
        self.certificateUntrusted = certificateUntrusted
    }
}

struct ServiceHealthTarget: Sendable {
    let id: UUID
    let url: URL
    var allowsSelfSignedCertificates = false
    var checksAuthenticationService = false
}

enum ServiceHealthProbe {
    private struct Result: Sendable {
        let id: UUID
        let snapshot: ServiceHealthSnapshot
    }

    private static let maximumConcurrentProbes = 6
    private static let timeout: TimeInterval = 3.5

    static func check(_ targets: [ServiceHealthTarget],
                      onResult: (@MainActor @Sendable (UUID, ServiceHealthSnapshot) -> Void)? = nil) async -> [UUID: ServiceHealthSnapshot] {
        await check(targets, perform: { await probe($0) }, onResult: onResult)
    }

    static func check(_ targets: [ServiceHealthTarget],
                      perform: @escaping @Sendable (ServiceHealthTarget) async -> ServiceHealthSnapshot,
                      onResult: (@MainActor @Sendable (UUID, ServiceHealthSnapshot) -> Void)? = nil) async -> [UUID: ServiceHealthSnapshot] {
        guard !targets.isEmpty, !Task.isCancelled else { return [:] }

        return await withTaskGroup(of: Result.self, returning: [UUID: ServiceHealthSnapshot].self) { group in
            var pending = targets.makeIterator()
            var snapshots: [UUID: ServiceHealthSnapshot] = [:]

            for _ in 0..<min(Self.maximumConcurrentProbes, targets.count) {
                guard let target = pending.next() else { break }
                group.addTask { Result(id: target.id, snapshot: await perform(target)) }
            }

            while let result = await group.next() {
                if Task.isCancelled { return [:] }
                snapshots[result.id] = result.snapshot
                await onResult?(result.id, result.snapshot)
                if let target = pending.next() {
                    group.addTask { Result(id: target.id, snapshot: await perform(target)) }
                }
            }
            return snapshots
        }
    }

    static func probe(
        _ target: ServiceHealthTarget,
        budget: AuthenticationRequestBudget = .current,
        response: (@Sendable (URLRequest) async throws -> URLResponse)? = nil
    ) async -> ServiceHealthSnapshot {
        let startedAt = Date()
        var request = URLRequest(url: target.url)
        request.httpMethod = "HEAD"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = Self.timeout
        request.setValue(DSMCertificateTrustDelegate.serviceHealthUserAgent, forHTTPHeaderField: "User-Agent")

        let status: ServiceStatus
        var httpStatusCode: Int?
        var certificateUntrusted = false
        do {
            let ticket = target.checksAuthenticationService ? try await budget.acquire(.healthCheck) : nil
            var rejection: AuthenticationRequestBudget.Rejection?
            defer { if let ticket { budget.complete(ticket, rejection: rejection) } }
            let liveResponse: URLResponse
            if let response {
                liveResponse = try await response(request)
            } else {
                liveResponse = try await DSMClient(
                    baseURL: target.url,
                    allowsSelfSignedCertificates: target.allowsSelfSignedCertificates
                ).endpointProbeResponse(for: request)
            }
            if let httpResponse = liveResponse as? HTTPURLResponse {
                // An unauthenticated HEAD can discover a Basic/Digest challenge
                // without attempting a login. A bare 401 is a terminal rejection.
                if httpResponse.statusCode == 401,
                   httpResponse.value(forHTTPHeaderField: "WWW-Authenticate") == nil {
                    rejection = .httpUnauthorized
                }
                httpStatusCode = httpResponse.statusCode
                status = (200..<400).contains(httpResponse.statusCode) ? .online : .warning
            } else {
                status = .warning
            }
        } catch is AuthenticationRequestBudget.Cooldown {
            status = .warning
        } catch let error as URLError where error.code == .serverCertificateUntrusted
            || (error.code == .cancelled && !Task.isCancelled && target.url.scheme == "https"
                && CertificatePinStore.shared.hasUntrustedCertificate(host: target.url.host, port: target.url.port)) {
            certificateUntrusted = true
            status = .warning
        } catch {
            status = .offline
        }

        let latency = max(0, Int((Date().timeIntervalSince(startedAt) * 1_000).rounded()))
        return ServiceHealthSnapshot(
            status: status,
            latencyMilliseconds: latency,
            checkedAt: Date(),
            httpStatusCode: httpStatusCode,
            certificateUntrusted: certificateUntrusted
        )
    }
}

extension LaunchpadService {
    func replacing(status: ServiceStatus) -> LaunchpadService {
        LaunchpadService(
            id: id,
            name: name,
            iconText: iconText,
            category: category,
            status: status,
            subtitle: subtitle,
            detail: detail,
            isMedia: isMedia,
            cpu: cpu,
            memoryText: memoryText,
            memory: memory,
            ports: ports,
            iconURL: iconURL,
            endpoint: endpoint,
            alternateEndpoint: alternateEndpoint,
            source: source,
            isLaunchpadVisible: isLaunchpadVisible,
            sniffedWebTitle: sniffedWebTitle,
            isWebUISniffed: isWebUISniffed,
            dockerLabels: dockerLabels
        )
    }
}
