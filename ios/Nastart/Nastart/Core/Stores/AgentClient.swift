import CryptoKit
import Foundation
import NetworkMedia

struct StoredAgentConnection: Codable, Equatable {
    let baseURLString: String
    let agentID: String
    let token: String
    let hostIdentity: String
    let providerHint: String
    let capabilities: [String]
    let allowsSelfSignedCertificates: Bool
    let pairedAt: Date

    var baseURL: URL? {
        URL(string: baseURLString)
    }
}

enum AgentHealthState: String, Codable, Equatable {
    case connected
    case stale
    case failed
}

struct AgentHealthSnapshot: Codable, Equatable {
    static let staleInterval: TimeInterval = 15 * 60

    let agentID: String
    let hostIdentity: String
    let providerHint: String
    let agentVersion: String?
    let apiVersion: Int?
    let capabilities: [String]
    let lastSeenAt: Date?
    let failureReasonKey: String?

    var state: AgentHealthState {
        state(at: Date())
    }

    func state(at date: Date) -> AgentHealthState {
        if failureReasonKey != nil { return .failed }
        guard let lastSeenAt else { return .stale }
        return date.timeIntervalSince(lastSeenAt) >= Self.staleInterval ? .stale : .connected
    }

    var isExpired: Bool {
        state == .stale
    }

    init(handshake: AgentHandshake, seenAt: Date = Date()) {
        agentID = handshake.agentId
        hostIdentity = handshake.hostIdentity
        providerHint = handshake.providerHint
        agentVersion = handshake.agentVersion
        apiVersion = handshake.apiVersion
        capabilities = handshake.capabilities
        lastSeenAt = seenAt
        failureReasonKey = nil
    }

    init(connection: StoredAgentConnection, failure: AgentClientError, seenAt: Date? = nil) {
        agentID = connection.agentID
        hostIdentity = connection.hostIdentity
        providerHint = connection.providerHint
        agentVersion = nil
        apiVersion = nil
        capabilities = connection.capabilities
        lastSeenAt = seenAt
        failureReasonKey = failure.healthReasonKey
    }

    var isTransientConnectivityFailure: Bool {
        failureReasonKey == AgentClientError.invalidResponse.healthReasonKey
    }

    func preservingLastSeen(_ seenAt: Date?) -> AgentHealthSnapshot {
        AgentHealthSnapshot(
            agentID: agentID,
            hostIdentity: hostIdentity,
            providerHint: providerHint,
            agentVersion: agentVersion,
            apiVersion: apiVersion,
            capabilities: capabilities,
            lastSeenAt: lastSeenAt ?? seenAt,
            failureReasonKey: failureReasonKey
        )
    }

    private init(
        agentID: String,
        hostIdentity: String,
        providerHint: String,
        agentVersion: String?,
        apiVersion: Int?,
        capabilities: [String],
        lastSeenAt: Date?,
        failureReasonKey: String?
    ) {
        self.agentID = agentID
        self.hostIdentity = hostIdentity
        self.providerHint = providerHint
        self.agentVersion = agentVersion
        self.apiVersion = apiVersion
        self.capabilities = capabilities
        self.lastSeenAt = lastSeenAt
        self.failureReasonKey = failureReasonKey
    }
}

struct AgentHandshake: Decodable {
    let agentId: String
    let apiVersion: Int
    let agentVersion: String
    let hostIdentity: String
    let providerHint: String
    let permissionLevel: String
    let capabilities: [String]
    let containerCount: Int
    let timestamp: Int
}

private struct AgentPairResponse: Decodable {
    let token: String
    let agentId: String
    let apiVersion: Int?
    let hostIdentity: String
    let providerHint: String
    let capabilities: [String]
}

struct AgentSnapshot: Decodable {
    struct Host: Decodable {
        struct Memory: Decodable {
            let totalBytes: Double
            let usedBytes: Double
        }

        struct Storage: Decodable {
            let totalBytes: Double
            let usedBytes: Double
            let freeBytes: Double
        }

        let hostname: String
        let platform: String
        let platformRelease: String
        let architecture: String
        let loadAverage: [Double]
        let memory: Memory?
        let storage: Storage
    }

    struct Container: Decodable {
        struct Endpoint: Decodable {
            let scheme: String
            let port: Int
        }

        let id: String
        let name: String
        let image: String
        let state: String
        let status: String
        let ports: [String]
        let endpoints: [Endpoint]
        let labels: [String: String]?

        init(
            id: String,
            name: String,
            image: String,
            state: String,
            status: String,
            ports: [String],
            endpoints: [Endpoint],
            labels: [String: String]? = nil
        ) {
            self.id = id
            self.name = name
            self.image = image
            self.state = state
            self.status = status
            self.ports = ports
            self.endpoints = endpoints
            self.labels = labels
        }
    }

    struct Inventory: Decodable {
        let dockerAvailable: Bool
        let dockerError: String?
    }

    let agentId: String
    let apiVersion: Int
    let agentVersion: String
    let timestamp: Int
    let host: Host
    let containers: [Container]
    let inventory: Inventory
}

enum AgentClientError: LocalizedError {
    case invalidAddress
    case insecureAddress
    case invalidResponse
    case pairingRejected
    case unauthorized
    case unsupportedAPIVersion

    var healthReasonKey: String {
        switch self {
        case .unauthorized:
            return "agent.health.identity_changed"
        case .pairingRejected:
            return "agent.health.auth_failed"
        case .unsupportedAPIVersion:
            return "agent.health.unsupported"
        case .invalidAddress, .insecureAddress:
            return "agent.health.invalid_address"
        case .invalidResponse:
            return "agent.health.unreachable"
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidAddress: return NSLocalizedString("agent.error.invalid_address", comment: "")
        case .insecureAddress: return NSLocalizedString("agent.error.insecure_address", comment: "")
        case .invalidResponse: return NSLocalizedString("agent.error.invalid_response", comment: "")
        case .pairingRejected: return NSLocalizedString("agent.error.pairing_rejected", comment: "")
        case .unauthorized: return NSLocalizedString(healthReasonKey, comment: "")
        case .unsupportedAPIVersion: return NSLocalizedString("agent.error.unsupported_version", comment: "")
        }
    }
}

final class AgentClient {
    private let baseURL: URL
    private let session: URLSession

    init(
        baseURL: URL,
        allowsSelfSignedCertificates: Bool,
        sessionConfiguration: URLSessionConfiguration = .ephemeral
    ) throws {
        guard
            let scheme = baseURL.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            let host = baseURL.host,
            !host.isEmpty,
            baseURL.user == nil,
            baseURL.password == nil,
            baseURL.query == nil,
            baseURL.fragment == nil,
            baseURL.port.map { (1...65_535).contains($0) } ?? true
        else {
            throw AgentClientError.invalidAddress
        }
        guard scheme == "https" || NetworkHostClassifier.isPrivate(host) else {
            throw AgentClientError.insecureAddress
        }
        self.baseURL = baseURL
        let configuration = (sessionConfiguration.copy() as? URLSessionConfiguration) ?? .ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 25
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        if scheme == "https", allowsSelfSignedCertificates {
            session = URLSession(
                configuration: configuration,
                delegate: AgentCertificateTrustDelegate(expectedHost: host),
                delegateQueue: nil
            )
        } else {
            session = URLSession(configuration: configuration)
        }
    }

    deinit {
        session.finishTasksAndInvalidate()
    }

    /// Ordered Agent endpoints to try: primary paired address first, plus verified private LAN fallback
    /// for plaintext HTTP or private/mDNS self-signed HTTPS pairings when an mDNS hostname stalls.
    static func candidateURLs(
        for connection: StoredAgentConnection,
        sessionEndpoints: DSMConnectionEndpoints?
    ) -> [URL] {
        guard let primary = connection.baseURL else { return [] }
        var candidates = [primary]
        let scheme = primary.scheme?.lowercased()
        let canFallbackToPrivateLAN = scheme == "http"
            || (scheme == "https" && connection.allowsSelfSignedCertificates && NetworkHostClassifier.isPrivate(primary.host))
        guard
            canFallbackToPrivateLAN,
            let lanAddress = sessionEndpoints?.lanAddress,
            let lanHost = lanAddress.host,
            !lanHost.isEmpty,
            NetworkHostClassifier.isPrivate(lanHost),
            lanHost.caseInsensitiveCompare(primary.host ?? "") != .orderedSame,
            var components = URLComponents(url: primary, resolvingAgainstBaseURL: false)
        else {
            return candidates
        }
        components.host = lanHost
        if let fallback = components.url, UserConfiguredServiceURLPolicy.allows(fallback) {
            candidates.append(fallback)
        }
        return candidates
    }

    private static func errorPriority(_ error: Error) -> Int {
        guard let clientError = error as? AgentClientError else { return 0 }
        switch clientError {
        case .unsupportedAPIVersion: return 4
        case .unauthorized: return 3
        case .pairingRejected: return 2
        case .invalidAddress, .insecureAddress: return 1
        case .invalidResponse: return 0
        }
    }

    static func performWithCandidates<T>(
        connection: StoredAgentConnection,
        sessionEndpoints: DSMConnectionEndpoints?,
        sessionConfiguration: URLSessionConfiguration = .ephemeral,
        operation: (AgentClient, URL) async throws -> T
    ) async throws -> (value: T, baseURL: URL) {
        let candidates = candidateURLs(for: connection, sessionEndpoints: sessionEndpoints)
        guard !candidates.isEmpty else { throw AgentClientError.invalidAddress }
        var bestError: Error?
        for baseURL in candidates {
            do {
                let client = try AgentClient(
                    baseURL: baseURL,
                    allowsSelfSignedCertificates: connection.allowsSelfSignedCertificates,
                    sessionConfiguration: sessionConfiguration
                )
                return (try await operation(client, baseURL), baseURL)
            } catch let error as CancellationError {
                throw error
            } catch {
                if let current = bestError {
                    if errorPriority(error) > errorPriority(current) {
                        bestError = error
                    }
                } else {
                    bestError = error
                }
            }
        }
        throw bestError ?? AgentClientError.invalidResponse
    }

    static func pairInstalledAgent(
        host: String,
        port: Int = 8_787,
        code: String,
        sessionConfiguration: URLSessionConfiguration = .ephemeral
    ) async throws -> (connection: StoredAgentConnection, handshake: AgentHandshake) {
        let normalizedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let isPrivateHost = NetworkHostClassifier.isPrivate(normalizedHost)
        let attempts: [(scheme: String, allowsSelfSigned: Bool)] = [
            ("https", isPrivateHost),
            ("http", false)
        ]
        var lastError: Error = AgentClientError.invalidResponse
        for (index, attempt) in attempts.enumerated() {
            var components = URLComponents()
            components.scheme = attempt.scheme
            components.host = normalizedHost
            components.port = port
            guard let baseURL = components.url else { throw AgentClientError.invalidAddress }
            do {
                let client = try AgentClient(
                    baseURL: baseURL,
                    allowsSelfSignedCertificates: attempt.allowsSelfSigned,
                    sessionConfiguration: sessionConfiguration
                )
                let connection = try await client.pair(
                    code: code,
                    allowsSelfSignedCertificates: attempt.allowsSelfSigned
                )
                let handshake = try await client.handshake(connection: connection)
                return (connection, handshake)
            } catch let error as CancellationError {
                throw error
            } catch let error as AgentClientError
                where error == .pairingRejected || error == .unsupportedAPIVersion || error == .insecureAddress || error == .invalidAddress {
                throw error
            } catch {
                lastError = error
                if index + 1 < attempts.count { continue }
            }
        }
        throw lastError
    }

    func pair(code: String, allowsSelfSignedCertificates: Bool) async throws -> StoredAgentConnection {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalizedCode.count == 6, normalizedCode.allSatisfy(\.isNumber) else {
            throw AgentClientError.pairingRejected
        }
        var request = URLRequest(url: try endpoint("/v1/pair"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["code": normalizedCode])
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AgentClientError.invalidResponse
        }
        guard http.statusCode == 200 else {
            throw http.statusCode == 401 ? AgentClientError.pairingRejected : AgentClientError.invalidResponse
        }
        let payload = try JSONDecoder().decode(AgentPairResponse.self, from: data)
        if let apiVersion = payload.apiVersion, apiVersion != 1 {
            throw AgentClientError.unsupportedAPIVersion
        }
        guard !payload.token.isEmpty, !payload.agentId.isEmpty else {
            throw AgentClientError.invalidResponse
        }
        return StoredAgentConnection(
            baseURLString: baseURL.absoluteString,
            agentID: payload.agentId,
            token: payload.token,
            hostIdentity: payload.hostIdentity,
            providerHint: payload.providerHint,
            capabilities: payload.capabilities,
            allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            pairedAt: Date()
        )
    }

    func handshake(connection: StoredAgentConnection) async throws -> AgentHandshake {
        let data = try await authenticatedData(path: "/v1/handshake", connection: connection)
        let handshake = try JSONDecoder().decode(AgentHandshake.self, from: data)
        guard handshake.apiVersion == 1 else {
            throw AgentClientError.unsupportedAPIVersion
        }
        guard handshake.agentId == connection.agentID else {
            throw AgentClientError.unauthorized
        }
        return handshake
    }

    func snapshot(connection: StoredAgentConnection) async throws -> AgentSnapshot {
        let data = try await authenticatedData(path: "/v1/snapshot", connection: connection)
        let snapshot = try JSONDecoder().decode(AgentSnapshot.self, from: data)
        guard snapshot.apiVersion == 1 else {
            throw AgentClientError.unsupportedAPIVersion
        }
        guard snapshot.agentId == connection.agentID else {
            throw AgentClientError.unauthorized
        }
        return snapshot
    }

    private func authenticatedData(path: String, connection: StoredAgentConnection) async throws -> Data {
        let url = try endpoint(path)
        let maxAttempts = 2
        for attempt in 0..<maxAttempts {
            var request = URLRequest(url: url)
            request.setValue("Bearer \(connection.token)", forHTTPHeaderField: "Authorization")
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw AgentClientError.invalidResponse
                }
                if http.statusCode == 200 {
                    return data
                }
                if http.statusCode == 401 {
                    throw AgentClientError.unauthorized
                }
                let isRetryableStatus = (502...504).contains(http.statusCode)
                if !isRetryableStatus || attempt + 1 >= maxAttempts {
                    throw AgentClientError.invalidResponse
                }
            } catch let error as CancellationError {
                throw error
            } catch let error as AgentClientError {
                throw error
            } catch let error as URLError where error.code == .cancelled {
                throw CancellationError()
            } catch {
                if attempt + 1 >= maxAttempts {
                    throw error
                }
            }
            try await Task.sleep(nanoseconds: 300_000_000)
        }
        throw AgentClientError.invalidResponse
    }

    private func endpoint(_ path: String) throws -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw AgentClientError.invalidAddress
        }
        let baseSegments = components.path.split(separator: "/", omittingEmptySubsequences: true)
        let childSegments = path.split(separator: "/", omittingEmptySubsequences: true)
        components.path = "/" + (baseSegments + childSegments).joined(separator: "/")
        components.query = nil
        components.fragment = nil
        guard let url = components.url else { throw AgentClientError.invalidAddress }
        return url
    }
}

private final class AgentCertificateTrustDelegate: NSObject, URLSessionTaskDelegate {
    private let expectedHost: String

    init(expectedHost: String) {
        self.expectedHost = expectedHost
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard let credential = CertificatePinStore.shared.credential(
            for: challenge,
            expectedHost: expectedHost,
            context: TLSPinDiagnosticsContext(
                stage: "agentClient",
                targetURL: task.currentRequest?.url ?? task.originalRequest?.url
            )
        ) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        completionHandler(.useCredential, credential)
    }
}

enum AgentSnapshotMerger {
    static func merge(
        dsm: DSMDataSnapshot,
        agent: AgentSnapshot,
        agentBaseURL: URL,
        health: AgentHealthSnapshot
    ) -> DSMDataSnapshot {
        let agentContainers = agent.containers.map(container(from:))
        let serviceHostBaseURL = dsm.services.first(where: { $0.source == .dsm })?.endpoint ?? agentBaseURL
        let agentServices = services(from: agent, baseURL: serviceHostBaseURL)
        var mergedServices = dsm.services
        for agentService in agentServices {
            guard let index = mergedServices.firstIndex(where: { matches($0, agentService) }) else {
                mergedServices.append(agentService)
                continue
            }
            mergedServices[index] = enrichedService(mergedServices[index], with: agentService)
        }
        let memory = agent.host.memory.map { memory in
            memory.totalBytes > 0 ? memory.usedBytes / memory.totalBytes : 0
        }
        let fallbackStorage = agent.host.storage.totalBytes > 0
            ? agent.host.storage.usedBytes / agent.host.storage.totalBytes
            : nil
        // Keep DSM primary-volume storage when available; Agent inside Docker measures its
        // container root mount rather than the NAS primary storage volume (e.g. /volume1).
        let storageUsed = dsm.device.storageUsed ?? fallbackStorage
        let storageUsedText = dsm.device.storageUsed != nil
            ? dsm.device.storageUsedText
            : (agent.host.storage.totalBytes > 0 ? byteText(agent.host.storage.usedBytes) : nil)
        let storageTotalText = dsm.device.storageUsed != nil
            ? dsm.device.storageTotalText
            : (agent.host.storage.totalBytes > 0 ? byteText(agent.host.storage.totalBytes) : nil)
        let storageFreeText = dsm.device.storageUsed != nil
            ? dsm.device.storageFreeText
            : (agent.host.storage.totalBytes > 0 ? byteText(agent.host.storage.freeBytes) : "-")
        let device = NASDevice(
            id: dsm.device.id,
            name: dsm.device.name,
            subtitle: dsm.device.subtitle,
            model: dsm.device.model,
            dsmVersion: dsm.device.dsmVersion,
            mode: .dsmWithAgent,
            cpu: dsm.device.cpu,
            memory: memory ?? dsm.device.memory,
            memoryUsedText: agent.host.memory.map { byteText($0.usedBytes) } ?? dsm.device.memoryUsedText,
            memoryTotalText: agent.host.memory.map { byteText($0.totalBytes) } ?? dsm.device.memoryTotalText,
            storageUsed: storageUsed,
            storageUsedText: storageUsedText,
            storageTotalText: storageTotalText,
            storageFreeText: storageFreeText,
            uptimeMinutes: dsm.device.uptimeMinutes,
            temperatureText: dsm.device.temperatureText,
            certificate: dsm.device.certificate,
            sshStatus: dsm.device.sshStatus
        )
        return DSMDataSnapshot(
            device: device,
            services: mergedServices,
            containers: agent.inventory.dockerAvailable ? agentContainers : dsm.containers,
            files: dsm.files,
            tasks: dsm.tasks,
            videoLibraryItems: dsm.videoLibraryItems,
            audioLibraryItems: dsm.audioLibraryItems,
            discoveredDevices: dsm.discoveredDevices,
            containerInventoryAvailable: agent.inventory.dockerAvailable || dsm.containerInventoryAvailable,
            packageInventoryAvailable: dsm.packageInventoryAvailable,
            reverseProxyInventoryAvailable: dsm.reverseProxyInventoryAvailable,
            agentHealth: health
        )
    }

    private static func container(from source: AgentSnapshot.Container) -> DockerContainer {
        DockerContainer(
            id: stableUUID("agent-container|\(source.id)"),
            name: source.name,
            image: source.image,
            status: source.state.lowercased() == "running" ? .online : .offline,
            cpu: nil,
            memoryText: "-",
            memoryBytes: nil,
            memoryPercent: nil,
            ports: source.ports
        )
    }

    private static func services(from snapshot: AgentSnapshot, baseURL: URL) -> [LaunchpadService] {
        snapshot.containers.compactMap { container in
            let sanitizedLabels = ServiceWebUIProber.sanitizeDockerLabels(container.labels ?? [:])
            let labelHints = ServiceWebUIProber.parseDockerLabels(sanitizedLabels)

            let primaryEndpoint = container.endpoints.first
            var derivedURL: URL?
            if let endpoint = primaryEndpoint,
               var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) {
                components.scheme = endpoint.scheme
                components.port = endpoint.port
                components.path = ""
                components.query = nil
                components.fragment = nil
                if let candidateURL = components.url,
                   UserConfiguredServiceURLPolicy.allows(candidateURL) {
                    let resolved = ServiceWebUIProber.resolveCandidateEndpoint(
                        baseEndpoint: candidateURL,
                        fallbackHostURL: nil,
                        labelHints: labelHints
                    )
                    if let resolved, UserConfiguredServiceURLPolicy.allows(resolved) {
                        derivedURL = resolved
                    } else {
                        derivedURL = candidateURL
                    }
                }
            }

            let identity = ServiceIconRegistry.identity(
                name: container.name,
                subtitle: container.image,
                detail: container.ports.joined(separator: " ")
            )
            let inferredCategory = identity.category
                ?? labelHints.category.flatMap { ServiceCategory(rawValue: $0.rawValue) }
                ?? ServiceCategory(
                    rawValue: ServiceWebUIProber.inferCategory(
                        name: container.name,
                        image: container.image,
                        title: labelHints.displayTitle,
                        labels: labelHints
                    ).rawValue
                )
                ?? .tools
            let name = identity.displayName ?? labelHints.displayTitle ?? container.name
            let iconText = identity.badgeText
                ?? ServiceIconRegistry.fallbackBadgeText(
                    iconText: String(name.prefix(3)).uppercased(),
                    name: name
                )
            let detailPort = primaryEndpoint.map { "Agent · \($0.port)" } ?? container.image
            let isRunning = container.state.lowercased() == "running"
            let visible = isRunning && LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                name: container.name,
                image: container.image,
                hasEndpoint: derivedURL != nil,
                verifiedWebUI: false,
                dockerLabels: sanitizedLabels
            )
            return LaunchpadService(
                id: stableUUID("agent-service|\(container.id)|\(primaryEndpoint?.port ?? 0)"),
                name: name,
                iconText: iconText,
                category: inferredCategory,
                status: isRunning ? .online : .offline,
                subtitle: labelHints.description ?? container.image,
                detail: detailPort,
                isMedia: inferredCategory == .media,
                cpu: nil,
                memoryText: nil,
                ports: container.ports,
                endpoint: derivedURL,
                source: .container,
                isLaunchpadVisible: visible,
                sniffedWebTitle: nil,
                isWebUISniffed: false,
                dockerLabels: sanitizedLabels
            )
        }
    }

    private static func matches(_ lhs: LaunchpadService, _ rhs: LaunchpadService) -> Bool {
        if lhs.name.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(rhs.name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame {
            return true
        }
        guard
            let lhsEndpoint = lhs.endpoint,
            let rhsEndpoint = rhs.endpoint,
            lhsEndpoint.host?.lowercased() == rhsEndpoint.host?.lowercased(),
            lhsEndpoint.port == rhsEndpoint.port
        else {
            return false
        }
        return true
    }

    private static func enrichedService(
        _ existing: LaunchpadService,
        with agent: LaunchpadService
    ) -> LaunchpadService {
        let mergedLabels = existing.dockerLabels.merging(agent.dockerLabels) { _, rhs in rhs }
        let hints = ServiceWebUIProber.parseDockerLabels(mergedLabels)
        let resolvedEndpoint = existing.endpoint ?? agent.endpoint
        let promotedVisibility = existing.isLaunchpadVisible
            || agent.isLaunchpadVisible
            || (agent.status == .online && LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                name: existing.name,
                image: existing.detail,
                hasEndpoint: resolvedEndpoint != nil,
                verifiedWebUI: existing.isWebUISniffed || agent.isWebUISniffed,
                dockerLabels: mergedLabels
            ))
        return LaunchpadService(
            id: existing.id,
            name: (hints.displayTitle != nil && ServiceIconRegistry.identity(name: existing.name, subtitle: existing.subtitle, detail: existing.detail).displayName == nil)
                ? (hints.displayTitle ?? existing.name)
                : existing.name,
            iconText: existing.iconText,
            category: hints.category.flatMap { ServiceCategory(rawValue: $0.rawValue) } ?? existing.category,
            status: agent.status,
            subtitle: existing.subtitle.isEmpty ? agent.subtitle : existing.subtitle,
            detail: existing.detail.isEmpty ? agent.detail : existing.detail,
            isMedia: existing.isMedia || agent.isMedia,
            cpu: agent.cpu ?? existing.cpu,
            memoryText: agent.memoryText ?? existing.memoryText,
            memory: agent.memory ?? existing.memory,
            ports: Array(Set(existing.ports + agent.ports)).sorted(),
            iconURL: existing.iconURL ?? agent.iconURL,
            endpoint: resolvedEndpoint,
            alternateEndpoint: existing.alternateEndpoint ?? agent.alternateEndpoint,
            source: existing.source,
            isLaunchpadVisible: promotedVisibility,
            sniffedWebTitle: existing.sniffedWebTitle ?? agent.sniffedWebTitle,
            isWebUISniffed: existing.isWebUISniffed || agent.isWebUISniffed,
            dockerLabels: mergedLabels
        )
    }

    /// Sniffs unknown running containers whose private-LAN endpoints may host an undocumented Web UI.
    static func sniffUnknownServices(
        in snapshot: DSMDataSnapshot,
        transport: ServiceWebUIProber.ProbeTransport? = nil
    ) async -> DSMDataSnapshot {
        let candidates: [(index: Int, service: LaunchpadService, url: URL)] = snapshot.services.enumerated().compactMap { index, service in
            guard service.source == .container || service.source == .reverseProxy,
                  service.status == .online,
                  !service.isLaunchpadVisible,
                  !LaunchpadDefaultVisibilityPolicy.isInfrastructureContainer(image: service.detail),
                  let endpoint = service.endpoint,
                  NetworkHostClassifier.isPrivate(endpoint.host) || service.source == .reverseProxy else {
                return nil
            }
            let hints = ServiceWebUIProber.parseDockerLabels(service.dockerLabels)
            if hints.explicitVisibility == false {
                return nil
            }
            return (index, service, endpoint)
        }
        guard !candidates.isEmpty else { return snapshot }

        var updatedServices = snapshot.services
        await withTaskGroup(of: (Int, WebUIProbeResult?).self) { group in
            for candidate in candidates.prefix(12) {
                group.addTask {
                    let hints = ServiceWebUIProber.parseDockerLabels(candidate.service.dockerLabels)
                    let probe = await ServiceWebUIProber.probeWebUI(
                        url: candidate.url,
                        serviceName: candidate.service.name,
                        image: candidate.service.detail,
                        labels: hints,
                        timeout: 1.5,
                        transport: transport
                    )
                    return (candidate.index, probe)
                }
            }

            for await (index, probe) in group {
                guard let probe, probe.isWebUI else { continue }
                let existing = updatedServices[index]
                let hints = ServiceWebUIProber.parseDockerLabels(existing.dockerLabels)
                let knownIdentity = ServiceIconRegistry.identity(
                    name: existing.name,
                    subtitle: existing.subtitle,
                    detail: existing.detail
                )
                let resolvedCategory = knownIdentity.category
                    ?? hints.category.flatMap { ServiceCategory(rawValue: $0.rawValue) }
                    ?? probe.inferredCategory.flatMap { ServiceCategory(rawValue: $0.rawValue) }
                    ?? existing.category
                let visible = LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                    name: existing.name,
                    image: existing.detail,
                    hasEndpoint: true,
                    verifiedWebUI: true,
                    dockerLabels: existing.dockerLabels
                )
                updatedServices[index] = LaunchpadService(
                    id: existing.id,
                    name: existing.name,
                    iconText: existing.iconText,
                    category: resolvedCategory,
                    status: existing.status,
                    subtitle: existing.subtitle,
                    detail: existing.detail,
                    isMedia: existing.isMedia || resolvedCategory == .media,
                    cpu: existing.cpu,
                    memoryText: existing.memoryText,
                    memory: existing.memory,
                    ports: existing.ports,
                    iconURL: existing.iconURL,
                    endpoint: probe.finalURL,
                    alternateEndpoint: existing.alternateEndpoint ?? (probe.finalURL != existing.endpoint ? existing.endpoint : nil),
                    source: existing.source,
                    isLaunchpadVisible: visible,
                    sniffedWebTitle: probe.pageTitle,
                    isWebUISniffed: true,
                    dockerLabels: existing.dockerLabels
                )
            }
        }

        return DSMDataSnapshot(
            device: snapshot.device,
            services: updatedServices,
            containers: snapshot.containers,
            files: snapshot.files,
            tasks: snapshot.tasks,
            videoLibraryItems: snapshot.videoLibraryItems,
            audioLibraryItems: snapshot.audioLibraryItems,
            discoveredDevices: snapshot.discoveredDevices,
            containerInventoryAvailable: snapshot.containerInventoryAvailable,
            packageInventoryAvailable: snapshot.packageInventoryAvailable,
            reverseProxyInventoryAvailable: snapshot.reverseProxyInventoryAvailable,
            agentHealth: snapshot.agentHealth
        )
    }

    private static func stableUUID(_ value: String) -> UUID {
        let hex = SHA256.hash(data: Data(value.utf8))
            .prefix(16)
            .map { String(format: "%02x", $0) }
            .joined()
        let uuidString = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-\(hex.dropFirst(12).prefix(4))-\(hex.dropFirst(16).prefix(4))-\(hex.dropFirst(20).prefix(12))"
        return UUID(uuidString: uuidString) ?? UUID()
    }

    private static func byteText(_ value: Double) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(max(value, 0)), countStyle: .file)
    }

    static func agentOnlySnapshot(
        from agent: AgentSnapshot,
        agentBaseURL: URL,
        health: AgentHealthSnapshot
    ) -> DSMDataSnapshot {
        let agentContainers = agent.containers.map(container(from:))
        let agentServices = services(from: agent, baseURL: agentBaseURL)
        let memory = agent.host.memory.map { memory in
            memory.totalBytes > 0 ? memory.usedBytes / memory.totalBytes : 0
        }
        let storageUsed = agent.host.storage.totalBytes > 0
            ? agent.host.storage.usedBytes / agent.host.storage.totalBytes
            : nil
        let storageUsedText = agent.host.storage.totalBytes > 0 ? byteText(agent.host.storage.usedBytes) : nil
        let storageTotalText = agent.host.storage.totalBytes > 0 ? byteText(agent.host.storage.totalBytes) : nil
        let storageFreeText = agent.host.storage.totalBytes > 0 ? byteText(agent.host.storage.freeBytes) : "-"
        let subtitle = agent.host.platformRelease.isEmpty
            ? agent.host.platform
            : "\(agent.host.platform) \(agent.host.platformRelease)"
        let name = health.hostIdentity.isEmpty ? agent.host.hostname : health.hostIdentity
        let device = NASDevice(
            id: stableUUID("agent-device|\(agent.agentId)"),
            name: name.isEmpty ? "NAS Agent" : name,
            subtitle: subtitle,
            model: agent.host.architecture,
            dsmVersion: "Agent \(agent.agentVersion)",
            mode: .agentOnly,
            cpu: nil,
            memory: memory,
            memoryUsedText: agent.host.memory.map { byteText($0.usedBytes) },
            memoryTotalText: agent.host.memory.map { byteText($0.totalBytes) },
            storageUsed: storageUsed,
            storageUsedText: storageUsedText,
            storageTotalText: storageTotalText,
            storageFreeText: storageFreeText,
            uptimeMinutes: nil,
            temperatureText: nil,
            certificate: nil,
            sshStatus: .unavailable
        )
        return DSMDataSnapshot(
            device: device,
            services: agentServices,
            containers: agent.inventory.dockerAvailable ? agentContainers : [],
            files: [],
            tasks: [],
            videoLibraryItems: [],
            audioLibraryItems: [],
            discoveredDevices: [],
            containerInventoryAvailable: agent.inventory.dockerAvailable,
            packageInventoryAvailable: false,
            reverseProxyInventoryAvailable: false,
            agentHealth: health
        )
    }

    static func withoutAgent(from dsm: DSMDataSnapshot) -> DSMDataSnapshot {
        let strippedDevice = NASDevice(
            id: dsm.device.id,
            name: dsm.device.name,
            subtitle: dsm.device.subtitle,
            model: dsm.device.model,
            dsmVersion: dsm.device.dsmVersion,
            mode: dsm.device.mode == .dsmWithAgent ? .dsmOnly : dsm.device.mode,
            cpu: dsm.device.cpu,
            memory: dsm.device.memory,
            memoryUsedText: dsm.device.memoryUsedText,
            memoryTotalText: dsm.device.memoryTotalText,
            storageUsed: dsm.device.storageUsed,
            storageUsedText: dsm.device.storageUsedText,
            storageTotalText: dsm.device.storageTotalText,
            storageFreeText: dsm.device.storageFreeText,
            uptimeMinutes: dsm.device.uptimeMinutes,
            temperatureText: dsm.device.temperatureText,
            certificate: dsm.device.certificate,
            sshStatus: dsm.device.sshStatus
        )
        let strippedServices = dsm.services.filter { service in
            !(service.source == .container && service.detail.hasPrefix("Agent · "))
        }
        return DSMDataSnapshot(
            device: strippedDevice,
            services: strippedServices,
            containers: dsm.containers,
            files: dsm.files,
            tasks: dsm.tasks,
            videoLibraryItems: dsm.videoLibraryItems,
            audioLibraryItems: dsm.audioLibraryItems,
            discoveredDevices: dsm.discoveredDevices,
            containerInventoryAvailable: dsm.containerInventoryAvailable,
            packageInventoryAvailable: dsm.packageInventoryAvailable,
            reverseProxyInventoryAvailable: dsm.reverseProxyInventoryAvailable,
            agentHealth: nil
        )
    }
}

extension DSMDataSnapshot {
    func withAgentHealth(_ health: AgentHealthSnapshot) -> DSMDataSnapshot {
        DSMDataSnapshot(
            device: device,
            services: services,
            containers: containers,
            files: files,
            tasks: tasks,
            videoLibraryItems: videoLibraryItems,
            audioLibraryItems: audioLibraryItems,
            discoveredDevices: discoveredDevices,
            containerInventoryAvailable: containerInventoryAvailable,
            packageInventoryAvailable: packageInventoryAvailable,
            reverseProxyInventoryAvailable: reverseProxyInventoryAvailable,
            agentHealth: health
        )
    }
}
