import Foundation
import Combine
import CryptoKit
import NetworkMedia
import Security
import UserNotifications
import Darwin
import StoreKit
import UIKit

enum DSMURLBuilder {
    static func url(baseURL: URL, appending path: String) -> URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        let baseSegments = components.path.split(separator: "/", omittingEmptySubsequences: true)
        let pathSegments = path.split(separator: "/", omittingEmptySubsequences: true)
        components.path = "/" + (baseSegments + pathSegments).joined(separator: "/")
        components.query = nil
        components.fragment = nil
        return components.url
    }

    static func formEncodedQuery(_ items: [URLQueryItem]) -> String? {
        var components = URLComponents()
        components.queryItems = items
        // DSM uses form decoding for both GET queries and POST bodies.
        return components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    }
}

struct TLSPinDiagnosticsContext: Sendable {
    let stage: String
    let requestID: String?
    let targetURL: URL?

    init(stage: String, requestID: String? = nil, targetURL: URL? = nil) {
        self.stage = stage
        self.requestID = requestID
        self.targetURL = targetURL
    }
}

final class CertificatePinStore: @unchecked Sendable {
    static let shared = CertificatePinStore()

    private let service: String
    private let certificateService: String
    private let account = "trusted-hosts"
    private let diagnostics: DiagnosticLogStore
    private let lock = NSLock()
    private var untrustedTargets: Set<String> = []
    private struct ServiceHealthMismatch: Hashable {
        let origin: String
        let stored: String
        let presented: String
    }
    private var serviceHealthMismatchReports: [ServiceHealthMismatch: Date] = [:]

    init(servicePrefix: String = "com.nastart.app", diagnostics: DiagnosticLogStore = .shared) {
        service = servicePrefix + ".certificate-pins"
        certificateService = servicePrefix + ".trusted-certificates"
        self.diagnostics = diagnostics
    }

    func credential(
        for challenge: URLAuthenticationChallenge,
        expectedHost: String?,
        context: TLSPinDiagnosticsContext? = nil
    ) -> URLCredential? {
        guard
            challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
            challenge.protectionSpace.host.caseInsensitiveCompare(expectedHost ?? "") == .orderedSame,
            let trust = challenge.protectionSpace.serverTrust,
            let certificates = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
            let leafCertificate = certificates.first
        else {
            return nil
        }

        let certificateData = SecCertificateCopyData(leafCertificate) as Data
        let systemTrusted = SecTrustEvaluateWithError(trust, nil)
        guard acceptPresentedCertificate(certificateData, host: challenge.protectionSpace.host,
                                         port: challenge.protectionSpace.port, systemTrusted: systemTrusted,
                                         context: context)
        else { return nil }
        return URLCredential(trust: trust)
    }

    func acceptPresentedCertificate(_ data: Data, host: String, port: Int, systemTrusted: Bool,
                                    context: TLSPinDiagnosticsContext? = nil, now: Date = Date()) -> Bool {
        let fingerprint = Self.fingerprint(data)
        let key = "\(host.lowercased()):\(port)"
        lock.lock()
        defer { lock.unlock() }
        guard var pins = loadPins() else { return false }
        if let storedFingerprint = pins[key], storedFingerprint != fingerprint {
            untrustedTargets.insert(key)
            var logWarning = true
            if context?.stage == "serviceHealth" {
                let mismatch = ServiceHealthMismatch(origin: key, stored: storedFingerprint, presented: fingerprint)
                let cutoff = now.addingTimeInterval(-15 * 60)
                serviceHealthMismatchReports = serviceHealthMismatchReports.filter { $0.value > cutoff }
                logWarning = serviceHealthMismatchReports[mismatch] == nil
                if logWarning {
                    if serviceHealthMismatchReports.count >= 64,
                       let oldest = serviceHealthMismatchReports.min(by: { $0.value < $1.value })?.key {
                        serviceHealthMismatchReports.removeValue(forKey: oldest)
                    }
                    serviceHealthMismatchReports[mismatch] = now
                }
            }
            let details: [String: String] = [
                "connectionForm": host.contains(":") || host.split(separator: ".").allSatisfy({ Int($0) != nil })
                    ? "IP+端口" : "域名+端口",
                "stage": context?.stage ?? "unspecified",
                "requestID": context?.requestID ?? "-",
                "systemTrusted": systemTrusted ? "yes" : "no",
                "storedPinPrefix": String(storedFingerprint.prefix(8)),
                "presentedPinPrefix": String(fingerprint.prefix(8))
            ]
            diagnostics.recordCertificateMismatch(origin: key, storedFingerprint: storedFingerprint,
                presentedFingerprint: fingerprint, details: details, logWarning: logWarning)
            return false
        }
        // Publish the fingerprint only once its self-signed anchor can be read.
        // A certificate left by a failed fingerprint write is ignored by readers.
        if !systemTrusted,
           trustedCertificateData(key: key, fingerprint: fingerprint) == nil,
           !saveCertificate(data, key: key) {
            return false
        }
        if pins[key] == nil {
            pins[key] = fingerprint
            guard savePins(pins) else { return false }
        }
        if systemTrusted { deleteCertificate(key: key) }
        untrustedTargets.remove(key)
        return true
    }

    func noteUntrustedCertificate(host: String?, port: Int?) {
        guard let host, !host.isEmpty else { return }
        let key = "\(host.lowercased()):\(port ?? 443)"
        lock.lock()
        untrustedTargets.insert(key)
        lock.unlock()
    }

    func clearUntrustedCertificate(host: String?, port: Int?) {
        guard let host, !host.isEmpty else { return }
        let key = "\(host.lowercased()):\(port ?? 443)"
        lock.lock()
        untrustedTargets.remove(key)
        lock.unlock()
    }

    func hasUntrustedCertificate(host: String?, port: Int?) -> Bool {
        guard let host, !host.isEmpty else { return false }
        let key = "\(host.lowercased()):\(port ?? 443)"
        lock.lock()
        defer { lock.unlock() }
        return untrustedTargets.contains(key)
    }

    func trustedCertificateData(host: String?, port: Int?) -> Data? {
        guard let host, !host.isEmpty else { return nil }
        let key = "\(host.lowercased()):\(port ?? 443)"
        lock.lock()
        defer { lock.unlock() }
        guard let fingerprint = loadPins()?[key] else { return nil }
        return trustedCertificateData(key: key, fingerprint: fingerprint)
    }

    private func trustedCertificateData(key: String, fingerprint: String) -> Data? {
        var query = certificateQuery(key: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else {
            return nil
        }
        guard let data = result as? Data, Self.fingerprint(data) == fingerprint else { return nil }
        return data
    }

    func clearAll() {
        lock.lock()
        defer { lock.unlock() }
        untrustedTargets.removeAll()
        serviceHealthMismatchReports.removeAll()
        SecItemDelete(baseQuery() as CFDictionary)
        let certificatesQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: certificateService
        ]
        SecItemDelete(certificatesQuery as CFDictionary)
    }

    private static func fingerprint(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func loadPins() -> [String: String]? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [:] }
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: data)
    }

    private func savePins(_ pins: [String: String]) -> Bool {
        guard let data = try? JSONEncoder().encode(pins) else { return false }
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let query = baseQuery()
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        guard updateStatus == errSecItemNotFound else { return false }

        var item = query
        attributes.forEach { item[$0.key] = $0.value }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    private func saveCertificate(_ data: Data, key: String) -> Bool {
        let query = certificateQuery(key: key)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        guard updateStatus == errSecItemNotFound else { return false }
        var item = query
        attributes.forEach { item[$0.key] = $0.value }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    private func deleteCertificate(key: String) {
        SecItemDelete(certificateQuery(key: key) as CFDictionary)
    }

    private func certificateQuery(key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: certificateService,
            kSecAttrAccount as String: key
        ]
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

protocol AppDataProviding {
    var device: NASDevice { get }
    var services: [LaunchpadService] { get }
    var containers: [DockerContainer] { get }
    var files: [FileItem] { get }
    var tasks: [TaskItem] { get }
    var videoLibraryItems: [MediaItem] { get }
    var audioLibraryItems: [MediaItem] { get }
    var discoveredDevices: [DiscoveredNASDevice] { get }
    var agentHealth: AgentHealthSnapshot? { get }
}

enum NASDataSourceKind: Equatable {
    case mock
    case dsm
    case agent
}

enum AppDataRefreshState: Equatable {
    case localPreview
    case refreshing
    case current
    case cached
    case stale
    case unavailable
}

protocol NASDataSource {
    var kind: NASDataSourceKind { get }
    func loadSnapshot() async -> AppDataProviding
}

struct MockNASDataSource: NASDataSource {
    let kind: NASDataSourceKind = .mock

    func loadSnapshot() async -> AppDataProviding {
        MockAppDataProvider()
    }
}

struct DisconnectedNASDataSource: NASDataSource {
    let kind: NASDataSourceKind = .mock

    func loadSnapshot() async -> AppDataProviding {
        DisconnectedAppDataProvider()
    }
}

struct DSMNASDataSource: NASDataSource {
    let session: DSMSession
    let client: DSMClient
    let useAgent: Bool

    var kind: NASDataSourceKind {
        .dsm
    }

    init(session: DSMSession, useAgent: Bool) {
        self.session = session
        self.useAgent = useAgent
        self.client = DSMClient(
            baseURL: session.baseURL,
            allowsSelfSignedCertificates: session.allowsSelfSignedCertificates
        )
    }

    func loadSnapshot() async -> AppDataProviding {
        let dsmSnapshot = await client.loadSnapshot(session: session, useAgent: false)
        guard
            useAgent,
            let connection = KeychainStore.shared.loadAgentConnection()
        else {
            return dsmSnapshot
        }
        let candidates = AgentClient.candidateURLs(for: connection, sessionEndpoints: session.endpoints)
        guard !candidates.isEmpty else {
            return dsmSnapshot.withAgentHealth(AgentHealthSnapshot(connection: connection, failure: .invalidAddress))
        }

        do {
            let (result, baseURL) = try await AgentClient.performWithCandidates(
                connection: connection,
                sessionEndpoints: session.endpoints
            ) { agentClient, _ in
                let handshake = try await agentClient.handshake(connection: connection)
                let agentSnapshot = try await agentClient.snapshot(connection: connection)
                return (handshake, agentSnapshot)
            }
            let (handshake, agentSnapshot) = result
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.agent",
                messageKey: "diagnostics.agent.refresh_succeeded",
                details: [
                    "containers": "\(agentSnapshot.containers.count)",
                    "host": DiagnosticLogStore.redactedHost(baseURL.host)
                ]
            )
            let merged = AgentSnapshotMerger.merge(
                dsm: dsmSnapshot,
                agent: agentSnapshot,
                agentBaseURL: baseURL,
                health: AgentHealthSnapshot(handshake: handshake)
            )
            return await AgentSnapshotMerger.sniffUnknownServices(in: merged)
        } catch is CancellationError {
            return dsmSnapshot
        } catch let error as AgentClientError {
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.agent",
                messageKey: "diagnostics.agent.refresh_failed",
                details: ["error": String(describing: error)]
            )
            return dsmSnapshot.withAgentHealth(
                AgentHealthSnapshot(connection: connection, failure: error)
            )
        } catch {
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.agent",
                messageKey: "diagnostics.agent.refresh_failed",
                details: ["error": String(describing: error)]
            )
            return dsmSnapshot.withAgentHealth(
                AgentHealthSnapshot(connection: connection, failure: .invalidResponse)
            )
        }
    }

    func isReachable() async -> Bool {
        await client.isDSMEndpoint()
    }

    func probeReachability() async -> DSMReachabilityProbeResult {
        await client.probeDSMEndpoint()
    }

    func loadFolder(path: String) async throws -> [FileItem] {
        try await client.listFolder(session: session, folderPath: path)
    }

    func loadFolderListing(path: String) async throws -> DSMFolderListing {
        try await client.listFolderListing(session: session, folderPath: path)
    }
}

struct AgentOnlyNASDataSource: NASDataSource {
    let connection: StoredAgentConnection
    let sessionEndpoints: DSMConnectionEndpoints?

    var kind: NASDataSourceKind { .agent }

    func loadSnapshot() async -> AppDataProviding {
        do {
            let (result, baseURL) = try await AgentClient.performWithCandidates(
                connection: connection,
                sessionEndpoints: sessionEndpoints
            ) { agentClient, _ in
                let handshake = try await agentClient.handshake(connection: connection)
                let snapshot = try await agentClient.snapshot(connection: connection)
                return (handshake, snapshot)
            }
            let (handshake, agentSnapshot) = result
            DiagnosticLogStore.shared.record(
                .info,
                categoryKey: "diagnostics.category.agent",
                messageKey: "diagnostics.agent.refresh_succeeded",
                details: [
                    "containers": "\(agentSnapshot.containers.count)",
                    "host": DiagnosticLogStore.redactedHost(baseURL.host)
                ]
            )
            let base = AgentSnapshotMerger.agentOnlySnapshot(
                from: agentSnapshot,
                agentBaseURL: baseURL,
                health: AgentHealthSnapshot(handshake: handshake)
            )
            return await AgentSnapshotMerger.sniffUnknownServices(in: base)
        } catch is CancellationError {
            return DisconnectedAppDataProvider()
        } catch let error as AgentClientError {
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.agent",
                messageKey: "diagnostics.agent.refresh_failed",
                details: ["error": String(describing: error)]
            )
            return DisconnectedAppDataProvider()
        } catch {
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.agent",
                messageKey: "diagnostics.agent.refresh_failed",
                details: ["error": String(describing: error)]
            )
            return DisconnectedAppDataProvider()
        }
    }
}

protocol NASDeviceProviding {
    func loadDevice() -> NASDevice
    func discoverDevices() -> [DiscoveredNASDevice]
}

protocol LaunchpadServiceProviding {
    func loadServices() -> [LaunchpadService]
}

protocol DockerProviding {
    func loadContainers() -> [DockerContainer]
}

protocol FileSystemProviding {
    func loadFiles() -> [FileItem]
}

protocol MediaLibraryProviding {
    func loadVideoLibraryItems() -> [MediaItem]
    func loadAudioLibraryItems() -> [MediaItem]
}

protocol ReminderProviding {
    func loadTasks() -> [TaskItem]
}

struct MockAppDataProvider: AppDataProviding, NASDeviceProviding, LaunchpadServiceProviding, DockerProviding, FileSystemProviding, MediaLibraryProviding, ReminderProviding {
    let device = SampleData.device
    let services = SampleData.services
    let containers = SampleData.containers
    let files = SampleData.files
    let tasks = SampleData.tasks
    let videoLibraryItems = SampleData.videoLibraryItems
    let audioLibraryItems = SampleData.audioLibraryItems
    let discoveredDevices: [DiscoveredNASDevice] = []
    let agentHealth: AgentHealthSnapshot? = nil

    func loadDevice() -> NASDevice { device }
    func discoverDevices() -> [DiscoveredNASDevice] { discoveredDevices }
    func loadServices() -> [LaunchpadService] { services }
    func loadContainers() -> [DockerContainer] { containers }
    func loadFiles() -> [FileItem] { files }
    func loadVideoLibraryItems() -> [MediaItem] { videoLibraryItems }
    func loadAudioLibraryItems() -> [MediaItem] { audioLibraryItems }
    func loadTasks() -> [TaskItem] { tasks }
}

struct DisconnectedAppDataProvider: AppDataProviding {
    let device = NASDevice(
        id: UUID(),
        name: "Nastart",
        subtitle: NSLocalizedString("mine.profile.not_connected", comment: ""),
        model: nil,
        dsmVersion: nil,
        mode: .manualOnly,
        cpu: nil,
        memory: nil,
        memoryUsedText: nil,
        memoryTotalText: nil,
        storageUsed: nil,
        storageUsedText: nil,
        storageTotalText: nil,
        storageFreeText: "-",
        uptimeMinutes: nil,
        temperatureText: nil,
        certificate: nil,
        sshStatus: .unavailable
    )
    let services: [LaunchpadService] = []
    let containers: [DockerContainer] = []
    let files: [FileItem] = []
    let tasks: [TaskItem] = []
    let videoLibraryItems: [MediaItem] = []
    let audioLibraryItems: [MediaItem] = []
    let discoveredDevices: [DiscoveredNASDevice] = []
    let agentHealth: AgentHealthSnapshot? = nil
}

enum DSMAuthenticationStage: String {
    case fileStationAttached, fileStationUnavailable, connectionPublished, sourcePrepared
    case logoutStarted, logoutSucceeded, logoutFailed
}

struct DSMSession {
    let baseURL: URL
    let sid: String
    let fileStationSID: String?
    let account: String
    let allowsSelfSignedCertificates: Bool
    let deviceID: String?
    let endpoints: DSMConnectionEndpoints
    let actualRoute: DSMConnectionRoute
    // Local login identities only. Never derive these from authentication data
    // or send them to DSM. Endpoint-only copies retain the original identities.
    let authenticationGeneration: UUID
    let fileStationGeneration: UUID?

    init(
        baseURL: URL,
        sid: String,
        fileStationSID: String?,
        account: String,
        allowsSelfSignedCertificates: Bool,
        deviceID: String?,
        endpoints: DSMConnectionEndpoints? = nil,
        actualRoute: DSMConnectionRoute? = nil,
        authenticationGeneration: UUID = UUID(),
        fileStationGeneration: UUID? = nil
    ) {
        let resolvedEndpoints = endpoints ?? DSMConnectionEndpoints(legacyBaseURL: baseURL)
        self.baseURL = baseURL
        self.sid = sid
        self.fileStationSID = fileStationSID
        self.account = account
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.deviceID = deviceID
        self.authenticationGeneration = authenticationGeneration
        self.fileStationGeneration = fileStationSID == nil ? nil : fileStationGeneration ?? UUID()
        self.endpoints = resolvedEndpoints
        self.actualRoute = actualRoute ?? DSMConnectionRouteResolver.route(
            for: baseURL,
            endpoints: resolvedEndpoints
        )
    }

    var authenticationDiagnosticFields: [String: String] {
        var fields = ["authenticationGeneration": authenticationGeneration.uuidString]
        if let fileStationGeneration { fields["fileStationGeneration"] = fileStationGeneration.uuidString }
        return fields
    }

    var authenticationObservationFields: [String: String] {
        authenticationDiagnosticFields.merging([
            "authenticationObservedMonoMs": String(Int64(ProcessInfo.processInfo.systemUptime * 1_000))]) { _, new in new }
    }

    func recordAuthenticationStage(_ stage: DSMAuthenticationStage) {
        DiagnosticLogStore.shared.record(.info,
            categoryKey: "diagnostics.category.connection",
            messageKey: "diagnostics.connection.session_lifecycle",
            details: authenticationObservationFields.merging(["authenticationStage": stage.rawValue]) { _, new in new })
    }

    func replacingConnection(baseURL: URL? = nil,
                             endpoints: DSMConnectionEndpoints,
                             actualRoute: DSMConnectionRoute? = nil) -> DSMSession {
        DSMSession(baseURL: baseURL ?? self.baseURL, sid: sid, fileStationSID: fileStationSID,
            account: account, allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            deviceID: deviceID, endpoints: endpoints, actualRoute: actualRoute ?? self.actualRoute,
            authenticationGeneration: authenticationGeneration, fileStationGeneration: fileStationGeneration)
    }

    func attachingFileStationSession(_ fileStationSession: DSMSession?) -> DSMSession {
        DSMSession(baseURL: baseURL, sid: sid, fileStationSID: fileStationSession?.sid,
            account: account, allowsSelfSignedCertificates: allowsSelfSignedCertificates,
            deviceID: fileStationSession?.deviceID ?? deviceID, endpoints: endpoints, actualRoute: actualRoute,
            authenticationGeneration: authenticationGeneration,
            fileStationGeneration: fileStationSession?.authenticationGeneration)
    }

    func fileStationOpenURL(path: String) -> URL? {
        // Single-URL callers do not probe or fail over. Keep their endpoint
        // tied to the authenticated DSM session.
        fileStationOpenURL(path: path, baseURL: baseURL)
    }

    func fileStationOpenURLs(path: String) -> [URL] {
        var baseURLs: [URL] = []
        var seenBaseURLs = Set<String>()

        func append(_ url: URL?) {
            guard let url, seenBaseURLs.insert(url.absoluteString).inserted else { return }
            baseURLs.append(url)
        }

        func appendPlaybackVariants(for url: URL?) {
            guard let url else { return }
            if NetworkHostClassifier.isPrivate(url.host) {
                append(LANDiscoveryService.localHTTPVariant(for: url))
            }
            append(url)
        }

        // Playback callers probe each candidate with the File Station SID.
        // A discovered LAN endpoint must be offered even when DSM login used
        // the public domain; otherwise large files hairpin through that route.
        appendPlaybackVariants(for: endpoints.lanAddress)
        appendPlaybackVariants(for: baseURL)
        append(publicAddressCandidate)

        var seen = Set<String>()
        return baseURLs.compactMap { fileStationOpenURL(path: path, baseURL: $0) }
            .filter { seen.insert($0.absoluteString).inserted }
    }

    private var publicAddressCandidate: URL? {
        endpoints.primaryDomain ?? endpoints.publicAddress
    }

    private func fileStationOpenURL(path: String, baseURL: URL) -> URL? {
        guard
            let encodedPaths = try? JSONEncoder().encode([path]),
            let pathParameter = String(data: encodedPaths, encoding: .utf8),
            let encodedMode = try? JSONEncoder().encode("open"),
            let modeParameter = String(data: encodedMode, encoding: .utf8),
            let requestURL = DSMURLBuilder.url(baseURL: baseURL, appending: "/webapi/entry.cgi"),
            var components = URLComponents(url: requestURL, resolvingAgainstBaseURL: false)
        else {
            return nil
        }
        components.percentEncodedQuery = DSMURLBuilder.formEncodedQuery([
            URLQueryItem(name: "api", value: "SYNO.FileStation.Download"),
            URLQueryItem(name: "version", value: "2"),
            URLQueryItem(name: "method", value: "download"),
            URLQueryItem(name: "path", value: pathParameter),
            URLQueryItem(name: "mode", value: modeParameter),
            URLQueryItem(name: "_sid", value: fileStationSID ?? sid)
        ])
        return components.url
    }
}

struct StoredNASCredential: Codable {
    let baseURLString: String
    let account: String
    let password: String
    let useAgent: Bool
    let allowsSelfSignedCertificates: Bool
    let deviceID: String?
    let endpoints: DSMConnectionEndpoints
    let lastKnownRoute: DSMConnectionRoute
    let usesOnlyConfiguredAddress: Bool

    init(
        baseURLString: String,
        account: String,
        password: String,
        useAgent: Bool,
        allowsSelfSignedCertificates: Bool = false,
        deviceID: String? = nil,
        endpoints: DSMConnectionEndpoints? = nil,
        lastKnownRoute: DSMConnectionRoute? = nil,
        usesOnlyConfiguredAddress: Bool = false
    ) {
        self.baseURLString = baseURLString
        self.account = account
        self.password = password
        self.useAgent = useAgent
        self.allowsSelfSignedCertificates = allowsSelfSignedCertificates
        self.deviceID = deviceID
        self.usesOnlyConfiguredAddress = usesOnlyConfiguredAddress
        let legacyURL = URL(string: baseURLString)
        let resolvedEndpoints = endpoints
            ?? legacyURL.map(DSMConnectionEndpoints.init(legacyBaseURL:))
            ?? DSMConnectionEndpoints()
        self.endpoints = resolvedEndpoints
        self.lastKnownRoute = lastKnownRoute
            ?? legacyURL.map {
                DSMConnectionRouteResolver.route(for: $0, endpoints: resolvedEndpoints)
            }
            ?? .external
    }

    enum CodingKeys: String, CodingKey {
        case baseURLString
        case account
        case password
        case useAgent
        case allowsSelfSignedCertificates
        case deviceID
        case endpoints
        case lastKnownRoute
        case usesOnlyConfiguredAddress
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        baseURLString = try container.decode(String.self, forKey: .baseURLString)
        account = try container.decode(String.self, forKey: .account)
        password = try container.decode(String.self, forKey: .password)
        useAgent = try container.decode(Bool.self, forKey: .useAgent)
        allowsSelfSignedCertificates = try container.decodeIfPresent(Bool.self, forKey: .allowsSelfSignedCertificates) ?? false
        deviceID = try container.decodeIfPresent(String.self, forKey: .deviceID)
        usesOnlyConfiguredAddress = try container.decodeIfPresent(Bool.self, forKey: .usesOnlyConfiguredAddress) ?? false
        let legacyURL = URL(string: baseURLString)
        let decodedEndpoints = try container.decodeIfPresent(DSMConnectionEndpoints.self, forKey: .endpoints)
            ?? legacyURL.map(DSMConnectionEndpoints.init(legacyBaseURL:))
            ?? DSMConnectionEndpoints()
        endpoints = decodedEndpoints
        lastKnownRoute = try container.decodeIfPresent(DSMConnectionRoute.self, forKey: .lastKnownRoute)
            ?? legacyURL.map {
                DSMConnectionRouteResolver.route(for: $0, endpoints: decodedEndpoints)
            }
            ?? .external
    }
}

struct StoredJellyfinSession: Codable {
    let endpointString: String
    let userID: String
    var username: String
    let accessToken: String
    /// Server identity returned by an authenticated `/Users/Me` on this
    /// session's own endpoint. Older saved sessions lack it until backfilled.
    var serverID: String? = nil
}

struct DSMDataSnapshot: AppDataProviding, Codable {
    let device: NASDevice
    let services: [LaunchpadService]
    let containers: [DockerContainer]
    let files: [FileItem]
    let tasks: [TaskItem]
    let videoLibraryItems: [MediaItem]
    let audioLibraryItems: [MediaItem]
    let discoveredDevices: [DiscoveredNASDevice]
    let containerInventoryAvailable: Bool
    let packageInventoryAvailable: Bool
    let reverseProxyInventoryAvailable: Bool
    let agentHealth: AgentHealthSnapshot?
}

struct DSMFolderListing: Sendable {
    let items: [FileItem]
    let isTruncated: Bool
    let operationID: String?

    init(items: [FileItem], isTruncated: Bool = false, operationID: String? = nil) {
        self.items = items
        self.isTruncated = isTruncated
        self.operationID = operationID
    }
}

/// A session-scoped directory cache. Credentials stay private and are never logged.
/// The random generation also changes on explicit clearing of the same session.
final class DSMFolderCache {
    private struct Identity: Equatable {
        let baseURL: URL
        let account: String
        let sid: String
        let fileStationSID: String?
        let allowsSelfSignedCertificates: Bool

        init(_ session: DSMSession) {
            baseURL = session.baseURL
            account = session.account
            sid = session.sid
            fileStationSID = session.fileStationSID
            allowsSelfSignedCertificates = session.allowsSelfSignedCertificates
        }
    }
    private struct Entry {
        let listing: DSMFolderListing
        let loadedAt: Date
    }
    private struct Pending {
        let id: UUID
        let task: Task<DSMFolderListing, Error>
    }
    private var identity: Identity?
    private static let folderCacheLifetime: TimeInterval = 5 * 60
    private var generation = UUID()
    private var entries: [String: Entry] = [:]
    private var pending: [String: Pending] = [:]

    @MainActor
    @discardableResult
    func prepare(for session: DSMSession?) -> Bool {
        let next = session.map(Identity.init)
        guard next != identity else { return false }
        clear()
        identity = next
        return true
    }

    @MainActor
    func clear() {
        identity = nil
        invalidateListings()
    }

    @MainActor
    func invalidateListings() {
        generation = UUID()
        pending.values.forEach { $0.task.cancel() }
        pending.removeAll()
        entries.removeAll()
    }

    @MainActor
    func freshItems(for path: String) -> [FileItem]? {
        freshListing(for: path)?.items
    }

    @MainActor
    func freshListing(for path: String) -> DSMFolderListing? {
        guard let entry = entries[path], Date().timeIntervalSince(entry.loadedAt) < Self.folderCacheLifetime else { return nil }
        return entry.listing
    }

    @MainActor
    func load(path: String, operation: @escaping () async throws -> [FileItem]) async throws -> [FileItem] {
        try await loadListing(path: path) {
            DSMFolderListing(items: try await operation(), isTruncated: false)
        }.items
    }

    @MainActor
    func loadListing(path: String, operation: @escaping () async throws -> DSMFolderListing) async throws -> DSMFolderListing {
        let requestGeneration = generation
        if let existing = pending[path] {
            do {
                let listing = try await existing.task.value
                try Task.checkCancellation()
                guard requestGeneration == generation else { throw CancellationError() }
                return listing
            } catch {
                guard requestGeneration == generation else { throw CancellationError() }
                throw error
            }
        }
        let staleEntry = entries[path]
        let id = UUID()
        let task = Task { try await operation() }
        pending[path] = Pending(id: id, task: task)
        do {
            let listing = try await task.value
            try Task.checkCancellation()
            guard requestGeneration == generation else { throw CancellationError() }
            if pending[path]?.id == id { pending[path] = nil }
            entries[path] = Entry(listing: listing, loadedAt: Date())
            return listing
        } catch {
            // Check the generation BEFORE cleanup: a newer task can use this path.
            guard requestGeneration == generation else { throw CancellationError() }
            if pending[path]?.id == id { pending[path] = nil }
            if error is CancellationError || Task.isCancelled { throw CancellationError() }
            if case DSMClientError.apiFailed(code: 119) = error {
                // A known invalid SID affects every directory in this scope.
                clear()
                throw error
            }
            if let staleEntry { return staleEntry.listing }
            throw error
        }
    }
}

/// Owns only the visible directory request; transport/cache work has its own scope.
@MainActor
final class FolderBrowserLoader: ObservableObject {
    @Published private(set) var items: [FileItem] = []
    @Published private(set) var isTruncated = false
    @Published private(set) var didLoad = false
    @Published private(set) var isLoading = false
    @Published private(set) var errorKey: String?
    @Published private(set) var needsRetry = false
    private(set) var sourceID: UUID?
    private(set) var listingOperationID: String?
    private var requestID: UUID?

    func invalidate() {
        let hadInFlightOrInterruptedLoad = requestID != nil || isLoading
        requestID = nil
        isLoading = false
        if hadInFlightOrInterruptedLoad && !didLoad {
            needsRetry = true
        } else if didLoad {
            needsRetry = false
        }
    }

    func load(sourceID: UUID, forceRefresh: Bool = false,
              isConnected: () -> Bool,
              operation: () async throws -> [FileItem]) async {
        await loadListing(sourceID: sourceID, forceRefresh: forceRefresh, isConnected: isConnected) {
            DSMFolderListing(items: try await operation(), isTruncated: false)
        }
    }

    func loadListing(sourceID: UUID, forceRefresh: Bool = false,
                     isConnected: () -> Bool,
                     operation: () async throws -> DSMFolderListing) async {
        guard !Task.isCancelled else { return }
        if self.sourceID != sourceID {
            requestID = nil
            isLoading = false
            self.sourceID = sourceID
            items = []
            listingOperationID = nil
            isTruncated = false
            didLoad = false
            errorKey = nil
            needsRetry = false
        }
        guard forceRefresh || !didLoad else { return }
        let id = UUID()
        requestID = id
        isLoading = true
        errorKey = nil
        needsRetry = false
        do {
            let listing = try await operation()
            try Task.checkCancellation()
            guard requestID == id, self.sourceID == sourceID else { return }
            listingOperationID = listing.operationID
            items = listing.items
            isTruncated = listing.isTruncated
            didLoad = true
            if listing.items.isEmpty && !isConnected() { errorKey = "devices.files.dsm_disconnected" }
        } catch {
            guard requestID == id, self.sourceID == sourceID else { return }
            if error is CancellationError || Task.isCancelled {
                needsRetry = !didLoad
            } else {
                if case DSMClientError.apiFailed(code: 119) = error {
                    items = []
                    listingOperationID = nil
                    isTruncated = false
                    didLoad = false
                }
                errorKey = "devices.files.folder_load_failed"
            }
        }
        guard requestID == id else { return }
        requestID = nil
        isLoading = false
    }
}

/// Injectable I/O for deterministic connection lifecycle tests; live calls retain existing routes.
struct DSMConnectionOperations {
    var currentTime: @MainActor () -> Date = { Date() }
    var isOnLocalWiFi: @MainActor () -> Bool = { PlaybackNetworkObserver.shared.connectionKind() == .wifi }
    var networkConnectionKind: @MainActor () -> PlaybackConnectionKind = { PlaybackNetworkObserver.shared.connectionKind() }
    var isReachable: @MainActor (DSMNASDataSource) async -> Bool = { await $0.isReachable() }
    var probeReachability: (@MainActor (DSMNASDataSource) async -> DSMReachabilityProbeResult)? = nil
    var probeEndpoint: @MainActor (URL, Bool) async -> DSMReachabilityProbeResult = { url, allowsSelfSigned in
        await DSMClient(baseURL: url, allowsSelfSignedCertificates: allowsSelfSigned).probeDSMEndpoint()
    }
    var loadRefreshSnapshot: @MainActor (DSMNASDataSource) async -> AppDataProviding = { await $0.loadSnapshot() }
    var refreshServiceHealth: @MainActor (AppDataStore) async -> Void = { await $0.refreshServiceHealth() }
    var loadCredential: @MainActor () -> StoredNASCredential? = { KeychainStore.shared.loadNASCredential() }
    var usesAgent: @MainActor () -> Bool = { KeychainStore.shared.loadAgentConnection() != nil }
    var login: @MainActor (StoredNASCredential, DSMConnectionEndpoints) async throws -> DSMLoginResult = { credential, endpoints in
        try await DSMClient.login(endpoints: endpoints,
            allowsSelfSignedCertificates: credential.allowsSelfSignedCertificates,
            account: credential.account, password: credential.password, deviceID: credential.deviceID,
            preferredRoute: credential.lastKnownRoute, prepareConfiguredEndpoints: true, authenticationPath: .restore)
    }
    var manualLogin: @MainActor (StoredNASCredential, DSMConnectionEndpoints) async throws -> DSMLoginResult = { credential, endpoints in
        try await DSMClient.login(endpoints: endpoints,
            allowsSelfSignedCertificates: credential.allowsSelfSignedCertificates,
            account: credential.account, password: credential.password, deviceID: credential.deviceID,
            preferredRoute: credential.lastKnownRoute, prepareConfiguredEndpoints: true, manualRetry: true, authenticationPath: .restore)
    }
    var loginCooldown: DSMLoginCooldown = .shared
    var discoverFallback: @MainActor () async -> [URL] = { await LANDiscoveryService.discoverDSMEndpoints() }
    var discoverLAN: @MainActor (URL) async -> URL? = { await AppDataStore.discoverSmartLANAddress(for: $0) }
    var attachFileStation: @MainActor (DSMLoginResult, StoredNASCredential, String) async -> DSMSession = { result, credential, code in
        await result.client.addingFileStationSession(to: result.session, account: credential.account,
            password: credential.password, oneTimeCode: code)
    }
    var loadSnapshot: @MainActor (DSMSession, Bool) async -> AppDataProviding = { session, useAgent in
        await DSMNASDataSource(session: session, useAgent: useAgent).loadSnapshot()
    }
    var saveCredential: @MainActor (StoredNASCredential) throws -> Void = { try KeychainStore.shared.saveNASCredential($0) }
    var logout: @MainActor (DSMSession, NASConnectionStore) async -> Void = { session, connection in
        await DSMClient(baseURL: session.baseURL, allowsSelfSignedCertificates: session.allowsSelfSignedCertificates)
            .logout(session: session, protectingCurrentSession: { connection.dsmSession })
    }
}

enum NASConnectionRecoveryState: Equatable {
    case idle, restoring, failed
}

final class AppDataStore: ObservableObject {
    private static let persistedDSMSnapshotKey = "dsm.cachedSnapshot.v1"
    private static let persistedDSMSnapshotFormatVersion = 2
    private static let cachedSnapshotStaleInterval: TimeInterval = 24 * 60 * 60
    @Published private(set) var device: NASDevice
    @Published private(set) var services: [LaunchpadService]
    @Published private(set) var containers: [DockerContainer]
    @Published private(set) var files: [FileItem]
    @Published private(set) var tasks: [TaskItem]
    @Published private(set) var completedTasks: [TaskItem]
    private var deletedTasks: [DeletedTask]
    private var notifiedTaskCycles: Set<String>
    @Published private(set) var notificationAuthorization: TaskAuthorizationState = .unknown
    @Published private(set) var lastAutoDetectionAt: Date?
    @Published private(set) var videoLibraryItems: [MediaItem]
    @Published private(set) var audioLibraryItems: [MediaItem]
    @Published private(set) var discoveredDevices: [DiscoveredNASDevice]
    @Published private(set) var isRefreshing = false
    @Published private(set) var connectionRecoveryState: NASConnectionRecoveryState = .idle
    /// Set when DSM refused the saved login, as opposed to being unreachable.
    @Published private(set) var connectionRecoveryRejection: DSMClientError?
    private var connectionRecoveryRejectionAt: Date?
    static let connectionRecoveryRejectionCooldown: TimeInterval = 15 * 60
    var isRestoringConnection: Bool { connectionRecoveryState == .restoring }
    @Published private(set) var isForegroundRefreshing = false
    @Published private(set) var isDSMReachable = false
    @Published private(set) var hasUntrustedCertificate = false
    private var untrustedActiveDSMCertificate = false
    private var untrustedDomainCertificate = false
    private var probedDomainHost: String?
    private var probedDomainReachable: Bool?
    @Published private(set) var serviceHealth: [UUID: ServiceHealthSnapshot] = [:]
    @Published private(set) var cachedDSMSnapshotSavedAt: Date?
    @Published private(set) var agentHealth: AgentHealthSnapshot?
    @Published private(set) var lastRefreshEventAt: Date? = nil
    @Published private(set) var lastRefreshSummaryKey = "data.refresh.ready" {
        didSet {
            lastRefreshEventAt = Date()
        }
    }
    @Published private(set) var sourceKind: NASDataSourceKind
    @Published private(set) var folderSourceID = UUID()
    private var fileChangeInFlight = false
    @Published private(set) var serviceVisibilityOverrides: [String: Bool]
    @Published private(set) var launchpadServiceOrder: [String: [String]]

    /// A previously successful snapshot is safe to render while the session is
    /// being restored. Network refresh still replaces it once available.
    var hasCachedDSMSnapshot: Bool {
        guard let snapshot = provider as? DSMDataSnapshot else { return false }
        return !Self.isProvisionalDSMSnapshot(snapshot)
    }

    var isShowingProvisionalDSMSnapshot: Bool {
        guard let snapshot = provider as? DSMDataSnapshot else { return false }
        return Self.isProvisionalDSMSnapshot(snapshot)
    }

    var isCachedDSMSnapshotStale: Bool {
        guard hasCachedDSMSnapshot, let savedAt = cachedDSMSnapshotSavedAt else {
            return false
        }
        return Date().timeIntervalSince(savedAt) >= Self.cachedSnapshotStaleInterval
    }

    /// The launchpad can render a persisted NAS snapshot before the current
    /// session has finished restoring. This is deliberately a display-only
    /// state: file operations still require `NASConnectionStore.dsmSession`.
    var isDSMAvailableForDisplay: Bool {
        isDSMReachable
    }

    /// A single availability state used by pages that render the same NAS
    /// snapshot. It deliberately separates cached data from live data so an
    /// offline screen never presents old values as current.
    var dataRefreshState: AppDataRefreshState {
        if isShowingProvisionalDSMSnapshot { return .refreshing }
        if isRefreshing { return .refreshing }
        if sourceKind == .mock {
            return provider is DisconnectedAppDataProvider ? .unavailable : .localPreview
        }
        if isDSMReachable { return .current }
        if sourceKind == .agent, agentHealth?.state == .connected { return .current }
        if hasCachedDSMSnapshot {
            return isCachedDSMSnapshotStale ? .stale : .cached
        }
        return .unavailable
    }

    var dataSourceLabelKey: String {
        if sourceKind == .dsm, agentHealth != nil {
            return "data.refresh.source.dsm_agent"
        }
        switch sourceKind {
        case .mock:
            return provider is DisconnectedAppDataProvider
                ? "data.refresh.source.none"
                : "data.refresh.source.preview"
        case .dsm:
            return "data.refresh.source.dsm"
        case .agent:
            return "data.refresh.source.agent"
        }
    }

    var shouldShowDataStatus: Bool {
        if isShowingProvisionalDSMSnapshot { return true }
        switch dataRefreshState {
        case .localPreview, .current, .refreshing:
            return false
        case .cached, .stale, .unavailable:
            return true
        }
    }

    var cachedSnapshotStatusKey: String {
        guard hasCachedDSMSnapshot, hasPersistedCachedSnapshot else {
            return "mine.privacy.cache.none"
        }
        return isCachedDSMSnapshotStale
            ? "mine.privacy.cache.stale"
            : "mine.privacy.cache.available"
    }

    var hasPersistedCachedSnapshot: Bool {
        Self.persistedDSMSnapshotData() != nil
    }

    private var provider: AppDataProviding
    private var activeDataSource: NASDataSource
    private var manualServiceStore: ManualLaunchpadServiceStore
    private let launchpadVisibilityStore: LaunchpadVisibilityStore
    private let launchpadOrderStore: LaunchpadOrderStore
    private let localTaskStore: LocalTaskStore
    private let cloudSyncStore: CloudSyncStore?
    private let cancelTaskReminder: @MainActor (TaskItem) -> Void
    /// DEBUG offline UI only: synthetic data and an ephemeral preference domain. Never
    /// touches the network, notifications, sync markers or the persisted NAS snapshot.
    private let isOfflineFixture: Bool
    private var preservedContainerInventoryOnLastMerge = false
    private var consecutiveDSMReachabilityFailures = 0
    private var consecutiveAgentFailures = 0
    private static let agentFailureThreshold = 2
    private var lastSuccessfulDSMContactAt: Date?
    private var lastForegroundRefreshAt: Date?
    private var serviceHealthRefreshID: UUID?
    private var serviceHealthCooldownUntil: [String: Date] = [:]
    static let serviceHealthFailureCooldown: TimeInterval = 300
    private var connectionGeneration = UUID()
    private var activeRefreshID: UUID?
    private var foregroundRefreshID: UUID?
    private let folderCache = DSMFolderCache()
    private var folderAuthenticationGeneration: UUID?
    private var folderFileStationGeneration: UUID?
    private var folderSnapshotAuthenticationGeneration: UUID?

    func serviceInventoryMatches(_ session: DSMSession?) -> Bool {
        guard let session, let source = activeDataSource as? DSMNASDataSource else { return false }
        return source.session.authenticationGeneration == session.authenticationGeneration
            && folderSnapshotAuthenticationGeneration == session.authenticationGeneration
            && !isShowingProvisionalDSMSnapshot
    }
    var serviceInventoryIsComplete: Bool {
        guard let snapshot = provider as? DSMDataSnapshot else { return false }
        return snapshot.containerInventoryAvailable && snapshot.packageInventoryAvailable && snapshot.reverseProxyInventoryAvailable
    }

    var folderSnapshotMatchesSource: Bool {
        folderAuthenticationGeneration != nil
            && folderAuthenticationGeneration == folderSnapshotAuthenticationGeneration
    }

    private static let foregroundRefreshCooldown: TimeInterval = 90
    private static let foregroundFreshnessInterval: TimeInterval = 5 * 60

    @MainActor
    convenience init(provider: AppDataProviding? = nil) {
        self.init(provider: provider, defaults: .standard, isOfflineFixture: false,
                  cancelTaskReminder: ReminderNotificationScheduler.cancel, cloudSyncStore: .shared)
    }

    #if DEBUG
    var suppliesOfflineFolderListings: Bool { isOfflineFixture }

    @MainActor
    static func offlineFixture(
        defaults: UserDefaults,
        provider: AppDataProviding = MockAppDataProvider(),
        cancelReminder: @escaping @MainActor (TaskItem) -> Void = { _ in },
        cloudSyncStore: CloudSyncStore? = nil
    ) -> AppDataStore {
        AppDataStore(provider: provider, defaults: defaults, isOfflineFixture: true,
                     cancelTaskReminder: cancelReminder, cloudSyncStore: cloudSyncStore)
    }

    @MainActor
    func setTestingConnectionRecoveryFailed() {
        connectionRecoveryState = .failed
        cachedDSMSnapshotSavedAt = Date()
    }

    @MainActor
    func setTestingP1Layout(includesImageDigest: Bool, emptyServices: Bool) {
        guard isOfflineFixture else { return }
        isDSMReachable = true
        if emptyServices { services = [] }
        // Place the same known container in the middle of a scrollable list.
        func sample(_ index: Int) -> DockerContainer {
            let showsDigest = includesImageDigest && index == 16
            let name = showsDigest ? "fixture-container-16-observability-gateway-replica" : "fixture-container-\(index)"
            let digest = showsDigest ? "@sha256:" + String(repeating: "0123456789abcdef", count: 4) : ""
            return DockerContainer(id: UUID(), name: name,
                image: "example.invalid/layout/worker:stable" + digest, status: .online,
                cpu: 0.03, memoryText: "138 MB", memoryBytes: 144_703_488,
                memoryPercent: 0.017, ports: [])
        }
        containers = (1...16).map(sample) + containers + (17...34).map(sample)
    }

    @MainActor
    func setTestingP1Tasks(empty: Bool) {
        guard isOfflineFixture else { return }
        guard !empty else {
            tasks = []
            completedTasks = []
            return
        }
        let names = ["Home Assistant", "Node-RED", "Immich", "Jellyseerr"]
        let fixtures = names.map { name in
            LaunchpadService(id: UUID(), name: name, iconText: "S", category: .tools,
                status: .offline, subtitle: "", detail: "", isMedia: false, cpu: nil, memoryText: nil)
        }
        services += fixtures
        let observed = Date().addingTimeInterval(-48 * 3600)
        let issues = fixtures.map {
            TaskAutoInput.ServiceHealthIssue(key: $0.launchpadVisibilityKey, name: $0.name, isOffline: true)
        }
        let records = TaskAutoDetectionEngine.reconcile(
            input: TaskAutoInput(serviceIssues: issues),
            existingPending: [], existingCompleted: [], deletedIDs: [], now: observed
        ).pending
        tasks = records.map(TaskItem.init(autoSnapshot:)) + [
            TaskItem(id: UUID(), title: "自建事项：核对备份", subtitle: "保留我的备注",
                symbol: "archivebox", isUrgent: false)
        ]
        completedTasks = records.map { record in
            var archived = record
            archived.completedAt = observed.addingTimeInterval(3600)
            return TaskItem(autoSnapshot: archived)
        }
    }

    @MainActor
    func setTestingHealthyServices() {
        guard isOfflineFixture else { return }
        services = services.map { $0.replacing(status: .online) }
    }

    @MainActor
    static func isolatedTestingStore(
        provider: AppDataProviding = DisconnectedAppDataProvider(),
        defaults: UserDefaults
    ) -> AppDataStore {
        AppDataStore(
            provider: provider,
            defaults: defaults,
            isOfflineFixture: false,
            cancelTaskReminder: { _ in },
            cloudSyncStore: nil
        )
    }
    #endif

    @MainActor
    private init(
        provider: AppDataProviding?, defaults: UserDefaults, isOfflineFixture: Bool,
        cancelTaskReminder: @escaping @MainActor (TaskItem) -> Void, cloudSyncStore: CloudSyncStore?
    ) {
        let taskStore = LocalTaskStore(defaults: defaults)
        let visibilityStore = LaunchpadVisibilityStore(defaults: defaults)
        let orderStore = LaunchpadOrderStore(defaults: defaults)
        let manualStore = ManualLaunchpadServiceStore(defaults: defaults)
        let persistedTasks = isOfflineFixture ? nil : taskStore.load()
        let persistedSnapshot = isOfflineFixture ? nil : Self.loadPersistedDSMSnapshot()
        let initialProvider = provider
            ?? persistedSnapshot?.snapshot
            ?? DisconnectedAppDataProvider()
        self.provider = initialProvider
        self.isOfflineFixture = isOfflineFixture
        self.cancelTaskReminder = cancelTaskReminder
        self.cloudSyncStore = cloudSyncStore
        localTaskStore = taskStore
        launchpadVisibilityStore = visibilityStore
        launchpadOrderStore = orderStore
        manualServiceStore = manualStore
        serviceVisibilityOverrides = visibilityStore.load()
        launchpadServiceOrder = orderStore.load()
        sourceKind = initialProvider is DSMDataSnapshot ? .dsm : .mock
        cachedDSMSnapshotSavedAt = provider == nil ? persistedSnapshot?.savedAt : nil
        activeDataSource = DisconnectedNASDataSource()
        device = initialProvider.device
        agentHealth = initialProvider.agentHealth
        services = (initialProvider.services + manualStore.load()).map {
            provider == nil ? $0.replacing(status: .unknown) : $0
        }
        containers = initialProvider.containers
        files = initialProvider.files
        tasks = persistedTasks?.pending ?? initialProvider.tasks
        completedTasks = persistedTasks?.history ?? []
        deletedTasks = persistedTasks?.deletedTasks ?? []
        notifiedTaskCycles = persistedTasks?.notifiedCycles ?? []
        videoLibraryItems = initialProvider.videoLibraryItems
        audioLibraryItems = initialProvider.audioLibraryItems
        discoveredDevices = initialProvider.discoveredDevices
        tasks.forEach {
            scheduleReminder($0, requestsAuthorization: false)
        }
    }

    @MainActor
    func reload(from provider: AppDataProviding, persistSnapshot: Bool = true) {
        serviceHealthRefreshID = nil
        let previousServices = services
        let previousContainers = containers
        self.provider = provider
        if let dsmSnapshot = provider as? DSMDataSnapshot {
            sourceKind = dsmSnapshot.device.mode == .agentOnly ? .agent : .dsm
        } else {
            sourceKind = .mock
        }
        agentHealth = resolvedAgentHealth(
            for: provider.agentHealth,
            isDSMSnapshot: provider is DSMDataSnapshot,
            now: Date()
        )
        device = provider is DSMDataSnapshot
            ? Self.mergedDevice(fresh: provider.device, fallback: device)
            : provider.device
        if let snapshot = provider as? DSMDataSnapshot {
            services = mergedServices(
                fresh: snapshot.services,
                previous: previousServices,
                snapshot: snapshot
            ) + manualServiceStore.load()
        } else {
            services = provider.services + manualServiceStore.load()
            preservedContainerInventoryOnLastMerge = false
        }
        if provider is DSMDataSnapshot {
            let baseURL = (activeDataSource as? DSMNASDataSource)?.session.baseURL
            let previousByID = Dictionary(previousServices.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            services = services.map { service in
                if let previous = previousByID[service.id],
                   previous.preferredEndpoint(for: baseURL) == service.preferredEndpoint(for: baseURL),
                   let health = serviceHealth[service.id],
                   Date().timeIntervalSince(health.checkedAt) < 45 {
                    return service.replacing(status: health.status)
                }
                // A package nobody can open is never probed, so its inventory state
                // is the only state it will ever have.
                if service.source == .package, !service.isLaunchpadVisible || service.endpoint == nil {
                    return service
                }
                // Inventory says a process exists/runs, not that its web service
                // is accessible from this device. Await an actual probe.
                return service.replacing(status: .unknown)
            }
            serviceHealth = serviceHealth.filter { id, health in
                services.contains { $0.id == id && $0.status == health.status }
                    && Date().timeIntervalSince(health.checkedAt) < 45
            }
        }
        containers = preservedContainerInventoryOnLastMerge
            ? previousContainers
            : provider.containers
        files = provider.files
        if tasks.isEmpty, completedTasks.isEmpty, !provider.tasks.isEmpty {
            let deletedIDs = Set(CloudSyncStore.retainedTaskDeletions(deletedTasks).map(\.id))
            tasks = provider.tasks.filter { !deletedIDs.contains($0.id) }
            if !tasks.isEmpty { persistTasks() }
        }
        videoLibraryItems = provider.videoLibraryItems
        audioLibraryItems = provider.audioLibraryItems
        discoveredDevices = provider.discoveredDevices
        lastRefreshSummaryKey = provider is DSMDataSnapshot ? "data.refresh.dsm_done" : "data.refresh.mock_done"
        if !isOfflineFixture,
           let snapshot = dsmSnapshotForPersistence(),
           snapshot.device.mode != .agentOnly,
           persistSnapshot,
           !Self.isProvisionalDSMSnapshot(snapshot) {
            cachedDSMSnapshotSavedAt = Date()
            Self.persistDSMSnapshot(snapshot, savedAt: cachedDSMSnapshotSavedAt ?? Date())
        } else if !(provider is DSMDataSnapshot) {
            cachedDSMSnapshotSavedAt = nil
        }
    }

    /// Persist the inventory actually applied to the UI. A failed partial
    /// refresh can retain services in memory; saving the raw response instead
    /// would silently discard those services on the next cold launch.
    func dsmSnapshotForPersistence() -> DSMDataSnapshot? {
        guard let snapshot = provider as? DSMDataSnapshot else { return nil }
        return DSMDataSnapshot(
            device: device,
            services: services.filter { $0.source != .manual },
            containers: containers,
            files: snapshot.files,
            tasks: snapshot.tasks,
            videoLibraryItems: snapshot.videoLibraryItems,
            audioLibraryItems: snapshot.audioLibraryItems,
            discoveredDevices: snapshot.discoveredDevices,
            containerInventoryAvailable: snapshot.containerInventoryAvailable,
            packageInventoryAvailable: snapshot.packageInventoryAvailable,
            reverseProxyInventoryAvailable: snapshot.reverseProxyInventoryAvailable,
            agentHealth: agentHealth ?? snapshot.agentHealth
        )
    }

    /// Requires two consecutive transient failures before flipping a recently connected Agent
    /// to `.failed`, avoiding Launchpad/Task flapping on a single wake-up hiccup.
    @MainActor
    private func resolvedAgentHealth(
        for fresh: AgentHealthSnapshot?,
        isDSMSnapshot: Bool,
        now: Date
    ) -> AgentHealthSnapshot? {
        guard isDSMSnapshot else {
            consecutiveAgentFailures = 0
            return fresh
        }
        guard let fresh else {
            consecutiveAgentFailures = 0
            return nil
        }
        if fresh.failureReasonKey == nil {
            consecutiveAgentFailures = 0
            return fresh
        }

        consecutiveAgentFailures += 1
        let matchingPrevious = agentHealth?.agentID == fresh.agentID ? agentHealth : nil
        let previousSeenAt = matchingPrevious?.lastSeenAt

        guard fresh.isTransientConnectivityFailure else {
            return fresh.preservingLastSeen(previousSeenAt)
        }

        if consecutiveAgentFailures < Self.agentFailureThreshold,
           let matchingPrevious,
           matchingPrevious.failureReasonKey == nil,
           let seenAt = matchingPrevious.lastSeenAt,
           now.timeIntervalSince(seenAt) < AgentHealthSnapshot.staleInterval {
            return matchingPrevious
        }

        return fresh.preservingLastSeen(previousSeenAt)
    }

    private struct PersistedDSMSnapshot: Codable {
        let version: Int?
        let snapshot: DSMDataSnapshot
        let savedAt: Date
    }

    private static func loadPersistedDSMSnapshot() -> (snapshot: DSMDataSnapshot, savedAt: Date)? {
        guard let data = persistedDSMSnapshotData() else {
            return nil
        }
        if let persisted = try? JSONDecoder().decode(PersistedDSMSnapshot.self, from: data),
           (persisted.version ?? 1) <= Self.persistedDSMSnapshotFormatVersion {
            if isProvisionalDSMSnapshot(persisted.snapshot) {
                removePersistedDSMSnapshot()
                return nil
            }
            return (persisted.snapshot, persisted.savedAt)
        }
        // Migrate snapshots written before the timestamp envelope existed. The
        // contents remain useful, but their age is unknown and is therefore
        // intentionally treated as stale until a fresh snapshot is saved.
        guard let snapshot = try? JSONDecoder().decode(DSMDataSnapshot.self, from: data) else {
            return nil
        }
        if isProvisionalDSMSnapshot(snapshot) {
            removePersistedDSMSnapshot()
            return nil
        }
        return (snapshot, .distantPast)
    }

    private static func isProvisionalDSMSnapshot(_ snapshot: DSMDataSnapshot) -> Bool {
        snapshot.services.count <= 1
            && snapshot.containers.isEmpty
            && snapshot.files.isEmpty
            && snapshot.videoLibraryItems.isEmpty
            && snapshot.audioLibraryItems.isEmpty
            && snapshot.device.model == nil
            && snapshot.device.dsmVersion == nil
            && snapshot.device.cpu == nil
            && snapshot.device.memory == nil
            && snapshot.device.storageUsed == nil
            && !snapshot.containerInventoryAvailable
            && !snapshot.packageInventoryAvailable
            && !snapshot.reverseProxyInventoryAvailable
    }

    private static func persistDSMSnapshot(_ snapshot: DSMDataSnapshot, savedAt: Date) {
        let persisted = PersistedDSMSnapshot(
            version: Self.persistedDSMSnapshotFormatVersion,
            snapshot: snapshot,
            savedAt: savedAt
        )
        guard let data = try? JSONEncoder().encode(persisted) else { return }
        guard let url = persistedDSMSnapshotURL() else {
            UserDefaults.standard.set(data, forKey: persistedDSMSnapshotKey)
            return
        }
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: url, options: .atomic)
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: url.path
            )
            UserDefaults.standard.removeObject(forKey: persistedDSMSnapshotKey)
        } catch {
            // Keep the existing fallback so a storage-protected device still
            // retains offline continuity rather than silently losing its cache.
            UserDefaults.standard.set(data, forKey: persistedDSMSnapshotKey)
        }
    }

    private static func persistedDSMSnapshotURL() -> URL? {
        guard let directory = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) else {
            return nil
        }
        return directory
            .appendingPathComponent("Nastart", isDirectory: true)
            .appendingPathComponent("dsm.cachedSnapshot.v1", isDirectory: false)
    }

    private static func persistedDSMSnapshotData() -> Data? {
        if let url = persistedDSMSnapshotURL(),
           let data = try? Data(contentsOf: url) {
            return data
        }
        guard let legacyData = UserDefaults.standard.data(forKey: persistedDSMSnapshotKey) else {
            return nil
        }
        // Migrate older builds that kept this display-only snapshot in defaults.
        if let url = persistedDSMSnapshotURL() {
            do {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try legacyData.write(to: url, options: .atomic)
                try FileManager.default.setAttributes(
                    [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                    ofItemAtPath: url.path
                )
                UserDefaults.standard.removeObject(forKey: persistedDSMSnapshotKey)
            } catch {
                // Legacy data is still readable when migration is unavailable.
            }
        }
        return legacyData
    }

    private static func removePersistedDSMSnapshot() {
        if let url = persistedDSMSnapshotURL() {
            try? FileManager.default.removeItem(at: url)
        }
        UserDefaults.standard.removeObject(forKey: persistedDSMSnapshotKey)
    }

    private func mergedServices(
        fresh: [LaunchpadService],
        previous: [LaunchpadService],
        snapshot: DSMDataSnapshot
    ) -> [LaunchpadService] {
        let previousContainers = previous.filter {
            $0.source == .container || $0.source == .reverseProxy
        }
        let freshContainers = fresh.filter {
            $0.source == .container || $0.source == .reverseProxy
        }
        let previousPackages = previous.filter { $0.source == .package }
        let freshPackages = fresh.filter { $0.source == .package }

        // Preserve the last known inventory only when the corresponding request
        // failed. A successful empty response means the user removed all items.
        let preserveContainers = !snapshot.containerInventoryAvailable
            && freshContainers.isEmpty
            && !previousContainers.isEmpty
        let preservePackages = !snapshot.packageInventoryAvailable
            && freshPackages.isEmpty
            && !previousPackages.isEmpty
        preservedContainerInventoryOnLastMerge = preserveContainers

        var merged = fresh
        if !snapshot.reverseProxyInventoryAvailable {
            let previousByID = Dictionary(
                uniqueKeysWithValues: previousContainers.map { ($0.id, $0) }
            )
            merged = merged.map { service in
                guard
                    service.source == .container || service.source == .reverseProxy,
                    let previousService = previousByID[service.id],
                    previousService.source == .reverseProxy
                else {
                    return service
                }
                return Self.service(
                    service,
                    preservingEndpointFrom: previousService
                )
            }
        }
        if preserveContainers {
            merged.removeAll { $0.source == .container || $0.source == .reverseProxy }
            merged.append(contentsOf: previousContainers)
        }
        if preservePackages {
            merged.removeAll { $0.source == .package }
            merged.append(contentsOf: previousPackages)
        }

        let preservedKinds = [
            preserveContainers ? "containers" : nil,
            preservePackages ? "packages" : nil
        ].compactMap { $0 }.joined(separator: "|")
        DiagnosticLogStore.shared.record(
            preserveContainers || preservePackages ? .warning : .info,
            categoryKey: "diagnostics.category.refresh",
            messageKey: preserveContainers || preservePackages
                ? "diagnostics.refresh.inventory_preserved"
                : "diagnostics.refresh.applied",
            details: [
                "before": "\(previous.filter { $0.source != .manual }.count)",
                "received": "\(fresh.count)",
                "applied": "\(merged.count)",
                "containersBefore": "\(previousContainers.count)",
                "containersReceived": "\(freshContainers.count)",
                "containerInventory": snapshot.containerInventoryAvailable ? "available" : "failed",
                "reverseProxyInventory": snapshot.reverseProxyInventoryAvailable ? "available" : "failed",
                "packagesBefore": "\(previousPackages.count)",
                "packagesReceived": "\(freshPackages.count)",
                "packageInventory": snapshot.packageInventoryAvailable ? "available" : "failed",
                "preserved": preservedKinds
            ]
        )
        return merged
    }

    private static func service(
        _ fresh: LaunchpadService,
        preservingEndpointFrom previous: LaunchpadService
    ) -> LaunchpadService {
        LaunchpadService(
            id: fresh.id,
            name: fresh.name,
            iconText: fresh.iconText,
            category: fresh.category,
            status: fresh.status,
            subtitle: fresh.subtitle,
            detail: fresh.detail,
            isMedia: fresh.isMedia,
            cpu: fresh.cpu,
            memoryText: fresh.memoryText,
            memory: fresh.memory,
            ports: fresh.ports,
            iconURL: fresh.iconURL,
            endpoint: previous.endpoint,
            alternateEndpoint: previous.alternateEndpoint,
            source: previous.source,
            isLaunchpadVisible: fresh.isLaunchpadVisible
        )
    }

    private static func mergedDevice(fresh: NASDevice, fallback: NASDevice) -> NASDevice {
        guard fresh.mode != .agentOnly, fallback.mode != .agentOnly else {
            return fresh
        }
        return NASDevice(
            id: fresh.id,
            name: fresh.name,
            subtitle: fresh.subtitle,
            model: fresh.model ?? fallback.model,
            dsmVersion: fresh.dsmVersion ?? fallback.dsmVersion,
            mode: fresh.mode,
            cpu: fresh.cpu ?? fallback.cpu,
            memory: fresh.memory ?? fallback.memory,
            memoryUsedText: fresh.memoryUsedText ?? fallback.memoryUsedText,
            memoryTotalText: fresh.memoryTotalText ?? fallback.memoryTotalText,
            storageUsed: fresh.storageUsed ?? fallback.storageUsed,
            storageUsedText: fresh.storageUsedText ?? fallback.storageUsedText,
            storageTotalText: fresh.storageTotalText ?? fallback.storageTotalText,
            storageFreeText: fresh.storageFreeText == "-" ? fallback.storageFreeText : fresh.storageFreeText,
            uptimeMinutes: fresh.uptimeMinutes ?? fallback.uptimeMinutes,
            temperatureText: fresh.temperatureText ?? fallback.temperatureText,
            certificate: fresh.certificate ?? fallback.certificate,
            sshStatus: fresh.sshStatus == .unavailable ? fallback.sshStatus : fresh.sshStatus
        )
    }

    @MainActor
    func refreshAll() {
        guard !isRefreshing else { return }
        isRefreshing = true
        reload(from: provider)
        isRefreshing = false
    }

    @MainActor
    func displayedStatus(for service: LaunchpadService) -> ServiceStatus {
        if service.source == .dsm,
           service.name == "DSM",
           !isDSMReachable,
           !isRestoringConnection {
            return .warning
        }
        return service.status
    }

    @MainActor
    func displayedStatusTitleKey(for service: LaunchpadService) -> String {
        if service.source == .dsm,
           service.name == "DSM",
           !isDSMReachable,
           !isRestoringConnection {
            return "service.dsm.login_required"
        }
        return displayedStatus(for: service).titleKey
    }

    @MainActor
    func refreshServiceHealth(
        defaults: UserDefaults = .standard,
        agentConnection: StoredAgentConnection? = nil,
        respectFailureCooldown: Bool = false,
        now: Date = Date(),
        performProbe: (@Sendable (ServiceHealthTarget) async -> ServiceHealthSnapshot)? = nil
    ) async {
        guard !isOfflineFixture else { return }
        guard serviceHealthRefreshID == nil else { return }
        let session = (activeDataSource as? DSMNASDataSource)?.session
        let overrideScope = ServiceEndpointOverrides.scope(session: session, agentConnection: agentConnection)
            ?? agentHealth.map { "agent:\($0.agentID.lowercased())" }
        let legacyHosts = ServiceEndpointOverrides.legacyHosts(session: session)
        let candidates = services.compactMap { service -> ServiceHealthTarget? in
            let overridden = ServiceEndpointOverrides.load(
                service: service,
                deviceScope: overrideScope,
                legacyHosts: legacyHosts,
                defaults: defaults
            )
            guard
                let endpoint = overridden ?? service.preferredEndpoint(for: session?.baseURL),
                UserConfiguredServiceURLPolicy.allows(endpoint)
            else {
                return nil
            }
            return ServiceHealthTarget(
                id: service.id,
                url: endpoint,
                allowsSelfSignedCertificates: ServiceCertificatePolicy.allowsBypass(for: endpoint, session: session),
                checksAuthenticationService: service.name.caseInsensitiveCompare("DSM") == .orderedSame
                    || service.name.localizedCaseInsensitiveContains("webdav")
            )
        }
        guard !candidates.isEmpty else {
            serviceHealth.removeAll()
            serviceHealthCooldownUntil.removeAll()
            return
        }

        let refreshID = UUID()
        serviceHealthRefreshID = refreshID
        defer { if serviceHealthRefreshID == refreshID { serviceHealthRefreshID = nil } }

        let candidateIDs = Set(candidates.map(\.id))
        serviceHealth = serviceHealth.filter { candidateIDs.contains($0.key) }
        let grouped = Dictionary(grouping: candidates, by: { $0.url.absoluteString })
        let activeKeys = Set(grouped.keys)
        serviceHealthCooldownUntil = serviceHealthCooldownUntil.filter { activeKeys.contains($0.key) }
        let representatives = grouped.compactMap { key, targets -> ServiceHealthTarget? in
            guard let first = targets.first(where: \.checksAuthenticationService) ?? targets.first else { return nil }
            if respectFailureCooldown,
               let cooldownUntil = serviceHealthCooldownUntil[key],
               cooldownUntil > now,
               serviceHealth[first.id] != nil {
                return nil
            }
            return first
        }
        guard !representatives.isEmpty else { return }
        let onResult: @MainActor @Sendable (UUID, ServiceHealthSnapshot) -> Void = { [weak self] id, health in
            guard let self, !Task.isCancelled, self.serviceHealthRefreshID == refreshID else { return }
            let matchingEntry = grouped.first(where: { $0.value.contains { $0.id == id } })
            let matchingIDs = Set(matchingEntry?.value.map(\.id) ?? [])
            if let urlKey = matchingEntry?.key {
                if Self.shouldCooldownServiceProbe(for: health) {
                    self.serviceHealthCooldownUntil[urlKey] = now.addingTimeInterval(Self.serviceHealthFailureCooldown)
                } else {
                    self.serviceHealthCooldownUntil.removeValue(forKey: urlKey)
                }
            }
            for targetID in matchingIDs { self.serviceHealth[targetID] = health }
            // Publish each completed endpoint; an unrelated timeout must not
            // hold all successful service cards in the unknown state.
            self.services = self.services.map { service in
                matchingIDs.contains(service.id) ? service.replacing(status: health.status) : service
            }
        }
        let probed: [UUID: ServiceHealthSnapshot]
        if let performProbe {
            probed = await ServiceHealthProbe.check(representatives, perform: performProbe, onResult: onResult)
        } else {
            probed = await ServiceHealthProbe.check(representatives, onResult: onResult)
        }
        var snapshots: [UUID: ServiceHealthSnapshot] = [:]
        for targets in grouped.values {
            guard let health = targets.lazy.compactMap({ probed[$0.id] }).first else { continue }
            for target in targets { snapshots[target.id] = health }
        }
        guard !Task.isCancelled, serviceHealthRefreshID == refreshID, !snapshots.isEmpty else { return }

        serviceHealth.merge(snapshots) { _, latest in latest }
        services = services.map { service in
            guard let snapshot = serviceHealth[service.id] else { return service }
            return service.replacing(status: snapshot.status)
        }
    }

    private static func shouldCooldownServiceProbe(for snapshot: ServiceHealthSnapshot) -> Bool {
        guard let code = snapshot.httpStatusCode else { return false }
        return code == 401 || code == 403 || code == 502 || code == 503
    }

    func healthSnapshot(for service: LaunchpadService) -> ServiceHealthSnapshot? {
        serviceHealth[service.id]
    }

    @MainActor
    func refreshActiveDataSource() async {
        await load(from: activeDataSource)
    }

    @MainActor
    func load(from dataSource: NASDataSource) async {
        guard !isOfflineFixture else { return }
        guard !isRefreshing else { return }
        isRefreshing = true
        let refreshID = UUID()
        activeRefreshID = refreshID
        defer {
            if activeRefreshID == refreshID {
                activeRefreshID = nil
                isRefreshing = false
            }
        }

        prepareFolderCache(for: dataSource)
        activeDataSource = dataSource
        let snapshot = await dataSource.loadSnapshot()
        guard !Task.isCancelled, activeRefreshID == refreshID else { return }
        folderSnapshotAuthenticationGeneration = (dataSource as? DSMNASDataSource)?.session.authenticationGeneration
        reload(from: snapshot)
        sourceKind = dataSource.kind
    }

    @MainActor
    func resetToMockData() {
        invalidateActiveRefresh()
        let dataSource = MockNASDataSource()
        prepareFolderCache(for: dataSource)
        activeDataSource = dataSource
        reload(from: MockAppDataProvider())
        sourceKind = .mock
        isDSMReachable = false
        untrustedActiveDSMCertificate = false
        untrustedDomainCertificate = false
        hasUntrustedCertificate = false
        probedDomainHost = nil
        probedDomainReachable = nil
        resetDSMReachabilityHistory()
    }

    @MainActor
    func clearConnectionData() {
        invalidateActiveRefresh()
        if !isOfflineFixture { Self.removePersistedDSMSnapshot() }
        let dataSource = DisconnectedNASDataSource()
        prepareFolderCache(for: dataSource)
        activeDataSource = dataSource
        reload(from: DisconnectedAppDataProvider())
        sourceKind = .mock
        isDSMReachable = false
        untrustedActiveDSMCertificate = false
        untrustedDomainCertificate = false
        hasUntrustedCertificate = false
        probedDomainHost = nil
        probedDomainReachable = nil
        cachedDSMSnapshotSavedAt = nil
        serviceHealth.removeAll()
        resetDSMReachabilityHistory()
        lastRefreshSummaryKey = "data.refresh.disconnected"
    }

    @MainActor
    func clearCachedSnapshot() {
        invalidateActiveRefresh()
        if !isOfflineFixture { Self.removePersistedDSMSnapshot() }
        folderCache.clear()
        folderSourceID = UUID()
        cachedDSMSnapshotSavedAt = nil
        serviceHealth.removeAll()

        if !isDSMReachable {
            reload(from: DisconnectedAppDataProvider())
            sourceKind = .mock
            untrustedActiveDSMCertificate = false
            untrustedDomainCertificate = false
            hasUntrustedCertificate = false
            probedDomainHost = nil
            probedDomainReachable = nil
            resetDSMReachabilityHistory()
        }
        lastRefreshSummaryKey = "data.refresh.cache_cleared"
    }

    @MainActor
    func reconnectDSM(using connectionStore: NASConnectionStore) async {
        guard !isOfflineFixture else { return }
        if let session = connectionStore.dsmSession {
            _ = await refreshDSM(session: session, useAgent: connectionStore.usesAgent, force: true)
        } else {
            await restoreDSMConnection(using: connectionStore, manualRetry: true)
        }
    }

    @MainActor
    @discardableResult
    func pruneStaleLANAddressIfNeeded(
        using connectionStore: NASConnectionStore,
        isOnLocalWiFi: Bool
    ) -> DSMSession? {
        guard !isOnLocalWiFi else { return connectionStore.dsmSession }
        guard let currentSession = connectionStore.dsmSession ?? (activeDataSource as? DSMNASDataSource)?.session else {
            return nil
        }
        let pruned = Self.sessionByClearingStaleLANIfNeeded(currentSession)
        guard pruned.baseURL != currentSession.baseURL
                || pruned.endpoints != currentSession.endpoints
                || pruned.actualRoute != currentSession.actualRoute else { return currentSession }
        connectionStore.updateDSMSession(pruned)
        if let currentSource = activeDataSource as? DSMNASDataSource,
           currentSource.session.authenticationGeneration == pruned.authenticationGeneration {
            activeDataSource = DSMNASDataSource(session: pruned, useAgent: currentSource.useAgent)
        }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.connection",
            messageKey: "diagnostics.route.lan_pruned_off_wifi"
        )
        return pruned
    }

    /// Lightweight foreground monitoring, separate from the expensive inventory refresh.
    @MainActor
    func monitorConnectivity(
        using connectionStore: NASConnectionStore,
        operations: DSMConnectionOperations = DSMConnectionOperations()
    ) async {
        guard !isOfflineFixture else { return }
        let generation = connectionGeneration
        _ = pruneStaleLANAddressIfNeeded(using: connectionStore, isOnLocalWiFi: operations.isOnLocalWiFi())
        if let session = connectionStore.dsmSession {
            let probeResult = await DSMClient(baseURL: session.baseURL,
                allowsSelfSignedCertificates: session.allowsSelfSignedCertificates).probeDSMEndpoint()
            guard !Task.isCancelled, generation == connectionGeneration,
                  connectionStore.dsmSession?.sid == session.sid else { return }
            switch probeResult {
            case .reachable:
                untrustedActiveDSMCertificate = false
                markDSMReachableFromHeartbeat()
            case .certificateUntrusted:
                untrustedActiveDSMCertificate = true
                handleDSMReachabilityFailure(target: session.baseURL)
            case .unreachable:
                untrustedActiveDSMCertificate = false
                handleDSMReachabilityFailure(target: session.baseURL)
            }
            updateHasUntrustedCertificate()
        }
        let previousAgentState = agentHealth?.state
        if connectionStore.dsmSession == nil, connectionStore.usesAgent, sourceKind != .agent {
            await refreshAgentOnlySnapshot(using: connectionStore, force: true)
        } else {
            await refreshAgentHealthIfNeeded(using: connectionStore, force: false)
        }
        await refreshServiceHealth(respectFailureCooldown: true)
        if agentHealth?.state != previousAgentState {
            runTaskAutoDetection(connectionStore: connectionStore)
        }
    }

    @MainActor
    func runLiveAutoDetection(
        using connectionStore: NASConnectionStore,
        operations: DSMConnectionOperations = DSMConnectionOperations(),
        now: Date = Date()
    ) async {
        guard !isOfflineFixture else { return }
        guard connectionStore.isConnected,
              connectionStore.dsmSession != nil || connectionStore.usesAgent else {
            return
        }
        guard operations.networkConnectionKind() != .offline else { return }

        probedDomainHost = nil
        probedDomainReachable = nil

        if let session = connectionStore.dsmSession {
            let dsmRefreshed = await refreshDSM(
                session: session,
                useAgent: connectionStore.usesAgent,
                force: true,
                operations: operations
            )
            await refreshAgentStatusOrSnapshot(using: connectionStore, force: true)

            let effectiveDomainURL = connectionStore.connectionEndpoints?.primaryDomain
                ?? (activeDataSource as? DSMNASDataSource)?.session.endpoints.primaryDomain
            let activeBaseURL = (activeDataSource as? DSMNASDataSource)?.session.baseURL ?? session.baseURL

            if dsmRefreshed {
                if let domainURL = effectiveDomainURL,
                   let domainHost = domainURL.host {
                    let activeHost = activeBaseURL.host ?? ""
                    if domainHost.caseInsensitiveCompare(activeHost) != .orderedSame {
                        probedDomainHost = domainHost
                        let domainProbe = await operations.probeEndpoint(domainURL, session.allowsSelfSignedCertificates)
                        switch domainProbe {
                        case .reachable:
                            probedDomainReachable = true
                            untrustedDomainCertificate = false
                        case .certificateUntrusted:
                            probedDomainReachable = nil
                            untrustedDomainCertificate = true
                        case .unreachable:
                            probedDomainReachable = false
                            untrustedDomainCertificate = false
                        }
                        updateHasUntrustedCertificate()
                    } else {
                        probedDomainHost = domainHost
                        probedDomainReachable = true
                        untrustedDomainCertificate = false
                        updateHasUntrustedCertificate()
                    }
                }
                runTaskAutoDetection(connectionStore: connectionStore, now: now)
                await reconcileReminders(requestsAuthorization: false, now: now)
                return
            }

            if hasUntrustedCertificate {
                runTaskAutoDetection(connectionStore: connectionStore, now: now)
                await reconcileReminders(requestsAuthorization: false, now: now)
                return
            }

            if let domainHost = effectiveDomainURL?.host,
               let activeHost = activeBaseURL.host,
               domainHost.caseInsensitiveCompare(activeHost) == .orderedSame {
                probedDomainHost = domainHost
                probedDomainReachable = false
                runTaskAutoDetection(connectionStore: connectionStore, now: now)
                await reconcileReminders(requestsAuthorization: false, now: now)
                return
            }

            if connectionStore.usesAgent, sourceKind == .agent {
                runTaskAutoDetection(connectionStore: connectionStore, now: now)
                await reconcileReminders(requestsAuthorization: false, now: now)
            }
            return
        }

        await refreshAgentStatusOrSnapshot(using: connectionStore, force: true)
        guard sourceKind == .agent || agentHealth != nil else { return }
        runTaskAutoDetection(connectionStore: connectionStore, now: now)
        await reconcileReminders(requestsAuthorization: false, now: now)
    }

    @MainActor
    func refreshAgentStatusOrSnapshot(
        using connectionStore: NASConnectionStore,
        force: Bool
    ) async {
        guard !isOfflineFixture else { return }
        if connectionStore.dsmSession == nil, connectionStore.usesAgent {
            await refreshAgentOnlySnapshot(using: connectionStore, force: force)
        } else {
            await refreshAgentHealthIfNeeded(using: connectionStore, force: force)
        }
    }

    @MainActor
    func refreshAgentOnlySnapshot(
        using connectionStore: NASConnectionStore,
        force: Bool,
        now: Date = Date(),
        fetcher: (@Sendable (StoredAgentConnection, DSMConnectionEndpoints?) async throws -> (AgentHandshake, AgentSnapshot, URL))? = nil
    ) async {
        guard !isOfflineFixture else { return }
        guard let connection = connectionStore.agentConnection else {
            consecutiveAgentFailures = 0
            if agentHealth != nil { agentHealth = nil }
            if sourceKind == .agent { clearConnectionData() }
            return
        }
        let endpoints = connectionStore.connectionEndpoints ?? (activeDataSource as? DSMNASDataSource)?.session.endpoints
        let currentHealth = agentHealth?.agentID == connection.agentID ? agentHealth : nil
        let needsRefresh: Bool = {
            if force || sourceKind != .agent { return true }
            guard let currentHealth else { return true }
            if currentHealth.state(at: now) != .connected { return true }
            guard let lastSeenAt = currentHealth.lastSeenAt else { return true }
            return now.timeIntervalSince(lastSeenAt) >= Self.foregroundFreshnessInterval
        }()
        guard needsRefresh else { return }

        do {
            let handshake: AgentHandshake
            let agentSnapshot: AgentSnapshot
            let baseURL: URL
            if let fetcher {
                (handshake, agentSnapshot, baseURL) = try await fetcher(connection, endpoints)
            } else {
                let (result, resolvedURL) = try await AgentClient.performWithCandidates(
                    connection: connection,
                    sessionEndpoints: endpoints
                ) { agentClient, _ in
                    let hs = try await agentClient.handshake(connection: connection)
                    let snap = try await agentClient.snapshot(connection: connection)
                    return (hs, snap)
                }
                (handshake, agentSnapshot) = result
                baseURL = resolvedURL
            }
            guard !Task.isCancelled, connectionStore.agentConnection?.agentID == connection.agentID else { return }
            let health = AgentHealthSnapshot(handshake: handshake, seenAt: now)
            let rawSnapshot = AgentSnapshotMerger.agentOnlySnapshot(
                from: agentSnapshot,
                agentBaseURL: baseURL,
                health: health
            )
            let finalSnapshot = fetcher == nil
                ? await AgentSnapshotMerger.sniffUnknownServices(in: rawSnapshot)
                : rawSnapshot
            guard !Task.isCancelled, connectionStore.agentConnection?.agentID == connection.agentID else { return }
            consecutiveAgentFailures = 0
            reload(from: finalSnapshot, persistSnapshot: false)
            await refreshServiceHealth()
        } catch is CancellationError {
            return
        } catch let error as AgentClientError {
            guard !Task.isCancelled, connectionStore.agentConnection?.agentID == connection.agentID else { return }
            let measured = AgentHealthSnapshot(connection: connection, failure: error)
            agentHealth = resolvedAgentHealth(for: measured, isDSMSnapshot: true, now: now)
        } catch {
            guard !Task.isCancelled, connectionStore.agentConnection?.agentID == connection.agentID else { return }
            let measured = AgentHealthSnapshot(connection: connection, failure: .invalidResponse)
            agentHealth = resolvedAgentHealth(for: measured, isDSMSnapshot: true, now: now)
        }
    }

    @MainActor
    func applyPairedAgentConnection(
        _ connection: StoredAgentConnection,
        handshake: AgentHandshake,
        using connectionStore: NASConnectionStore,
        operations: DSMConnectionOperations = DSMConnectionOperations(),
        agentOnlyFetcher: (@Sendable (StoredAgentConnection, DSMConnectionEndpoints?) async throws -> (AgentHandshake, AgentSnapshot, URL))? = nil
    ) async {
        guard !isOfflineFixture else { return }
        consecutiveAgentFailures = 0
        agentHealth = AgentHealthSnapshot(handshake: handshake)
        if let session = connectionStore.dsmSession {
            _ = await refreshDSM(session: session, useAgent: true, force: true, operations: operations)
        } else {
            await refreshAgentOnlySnapshot(
                using: connectionStore,
                force: true,
                fetcher: agentOnlyFetcher
            )
            runTaskAutoDetection(connectionStore: connectionStore)
        }
    }

    @MainActor
    func handleAgentDisconnected(
        using connectionStore: NASConnectionStore,
        operations: DSMConnectionOperations = DSMConnectionOperations()
    ) async {
        guard !isOfflineFixture else { return }
        consecutiveAgentFailures = 0
        agentHealth = nil
        if let session = connectionStore.dsmSession {
            if let dsmSnapshot = provider as? DSMDataSnapshot {
                reload(from: AgentSnapshotMerger.withoutAgent(from: dsmSnapshot), persistSnapshot: true)
            }
            _ = await refreshDSM(session: session, useAgent: false, force: true, operations: operations)
        } else if sourceKind == .agent {
            clearConnectionData()
            runTaskAutoDetection(connectionStore: connectionStore)
        }
    }

    @MainActor
    func refreshAgentHealthIfNeeded(
        using connectionStore: NASConnectionStore,
        force: Bool,
        now: Date = Date(),
        probe: (@Sendable (StoredAgentConnection, DSMConnectionEndpoints?) async throws -> AgentHandshake)? = nil
    ) async {
        guard !isOfflineFixture else { return }
        guard let connection = connectionStore.agentConnection else {
            consecutiveAgentFailures = 0
            if agentHealth != nil { agentHealth = nil }
            return
        }
        let endpoints = connectionStore.connectionEndpoints ?? (activeDataSource as? DSMNASDataSource)?.session.endpoints
        let currentHealth = agentHealth?.agentID == connection.agentID ? agentHealth : nil
        let needsRefresh: Bool = {
            if force { return true }
            guard let currentHealth else { return true }
            if currentHealth.state(at: now) != .connected { return true }
            guard let lastSeenAt = currentHealth.lastSeenAt else { return true }
            return now.timeIntervalSince(lastSeenAt) >= Self.foregroundFreshnessInterval
        }()
        guard needsRefresh else { return }

        let measured: AgentHealthSnapshot
        do {
            let handshake: AgentHandshake
            if let probe {
                handshake = try await probe(connection, endpoints)
            } else {
                handshake = try await Self.fetchAgentHandshake(connection: connection, sessionEndpoints: endpoints)
            }
            measured = AgentHealthSnapshot(handshake: handshake, seenAt: now)
        } catch is CancellationError {
            return
        } catch let error as AgentClientError {
            measured = AgentHealthSnapshot(connection: connection, failure: error)
        } catch {
            measured = AgentHealthSnapshot(connection: connection, failure: .invalidResponse)
        }

        guard !Task.isCancelled, connectionStore.agentConnection?.agentID == connection.agentID else { return }
        agentHealth = resolvedAgentHealth(for: measured, isDSMSnapshot: true, now: now)
    }

    private static func fetchAgentHandshake(
        connection: StoredAgentConnection,
        sessionEndpoints: DSMConnectionEndpoints?
    ) async throws -> AgentHandshake {
        let (handshake, _) = try await AgentClient.performWithCandidates(
            connection: connection,
            sessionEndpoints: sessionEndpoints
        ) { client, _ in
            try await client.handshake(connection: connection)
        }
        return handshake
    }

    @MainActor
    func refreshForForeground(using connectionStore: NASConnectionStore,
                              operations: DSMConnectionOperations = DSMConnectionOperations()) async {
        guard !isOfflineFixture else { return }
        guard !Task.isCancelled, !isRefreshing else { return }
        let now = operations.currentTime()
        if let lastForegroundRefreshAt,
           now.timeIntervalSince(lastForegroundRefreshAt) < Self.foregroundRefreshCooldown {
            return
        }
        lastForegroundRefreshAt = now

        if let session = connectionStore.dsmSession {
            let activeSession = pruneStaleLANAddressIfNeeded(
                using: connectionStore,
                isOnLocalWiFi: operations.isOnLocalWiFi()
            ) ?? session
            let secondsSinceContact = lastSuccessfulDSMContactAt.map {
                now.timeIntervalSince($0)
            } ?? .infinity
            guard dataRefreshState != .current
                || secondsSinceContact >= Self.foregroundFreshnessInterval else {
                return
            }
            let foregroundID = UUID()
            foregroundRefreshID = foregroundID
            isForegroundRefreshing = true
            defer {
                if foregroundRefreshID == foregroundID { foregroundRefreshID = nil; isForegroundRefreshing = false }
            }
            _ = await refreshDSM(session: activeSession, useAgent: connectionStore.usesAgent, operations: operations)
            return
        }

        guard operations.loadCredential() != nil else {
            if connectionStore.usesAgent {
                await refreshAgentOnlySnapshot(using: connectionStore, force: false)
            }
            return
        }
        if case .loginCoolingDown(let deadline, _) = connectionRecoveryRejection, deadline > now { return }
        // DSM counts each refused login toward auto block. Suppress foreground
        // retries during the cooldown window, then allow recovery after it expires.
        if let rejectionAt = connectionRecoveryRejectionAt,
           case .loginRejected = connectionRecoveryRejection,
           now.timeIntervalSince(rejectionAt) < Self.connectionRecoveryRejectionCooldown {
            return
        }
        let foregroundID = UUID()
        foregroundRefreshID = foregroundID
        isForegroundRefreshing = true
        defer {
            if foregroundRefreshID == foregroundID { foregroundRefreshID = nil; isForegroundRefreshing = false }
        }
        await restoreDSMConnection(using: connectionStore, operations: operations)
    }

    @MainActor
    @discardableResult
    func refreshDSM(session: DSMSession, useAgent: Bool,
                    force: Bool = false,
                    operations: DSMConnectionOperations = DSMConnectionOperations()) async -> Bool {
        guard !isOfflineFixture else { return false }
        guard !Task.isCancelled else { return false }
        if isRefreshing {
            guard force else { return isDSMReachable }
            activeRefreshID = nil
            isRefreshing = false
        }
        isRefreshing = true
        let refreshID = UUID()
        activeRefreshID = refreshID
        defer {
            if activeRefreshID == refreshID {
                activeRefreshID = nil
                isRefreshing = false
            }
        }

        let effectiveSession = operations.isOnLocalWiFi()
            ? session
            : Self.sessionByClearingStaleLANIfNeeded(session)
        let dataSource = DSMNASDataSource(session: effectiveSession, useAgent: useAgent)
        prepareFolderCache(for: dataSource)
        activeDataSource = dataSource
        let probeResult: DSMReachabilityProbeResult
        if let probeReachability = operations.probeReachability {
            probeResult = await probeReachability(dataSource)
        } else if await operations.isReachable(dataSource) {
            probeResult = .reachable
        } else {
            let port = effectiveSession.baseURL.port
                ?? (effectiveSession.baseURL.scheme?.lowercased() == "https" ? 443 : nil)
            if CertificatePinStore.shared.hasUntrustedCertificate(
                host: effectiveSession.baseURL.host,
                port: port
            ) {
                probeResult = .certificateUntrusted
            } else {
                probeResult = .unreachable
            }
        }
        guard !Task.isCancelled, activeRefreshID == refreshID else { return false }
        guard probeResult == .reachable else {
            untrustedActiveDSMCertificate = (probeResult == .certificateUntrusted)
            updateHasUntrustedCertificate()
            handleDSMReachabilityFailure(target: session.baseURL)
            return false
        }

        untrustedActiveDSMCertificate = false
        updateHasUntrustedCertificate()
        recordSuccessfulDSMContact()
        let snapshot = await operations.loadRefreshSnapshot(dataSource)
        guard !Task.isCancelled, activeRefreshID == refreshID else { return false }
        folderSnapshotAuthenticationGeneration = (dataSource as? DSMNASDataSource)?.session.authenticationGeneration
        reload(from: snapshot)
        sourceKind = dataSource.kind
        recordSuccessfulDSMContact()
        await operations.refreshServiceHealth(self)
        return !Task.isCancelled && activeRefreshID == refreshID
    }

    @MainActor
    private func invalidateActiveRefresh() {
        activeRefreshID = nil
        isRefreshing = false
        connectionRecoveryState = .idle
        connectionRecoveryRejection = nil
        connectionRecoveryRejectionAt = nil
        foregroundRefreshID = nil
        isForegroundRefreshing = false
    }

    @MainActor
    func activateDSM(
        snapshot: DSMDataSnapshot,
        session: DSMSession,
        useAgent: Bool,
        persistSnapshot: Bool = true
    ) {
        guard !isOfflineFixture else { return }
        let dataSource = DSMNASDataSource(session: session, useAgent: useAgent)
        prepareFolderCache(for: dataSource)
        activeDataSource = dataSource
        folderSnapshotAuthenticationGeneration = session.authenticationGeneration
        reload(from: snapshot, persistSnapshot: persistSnapshot)
        sourceKind = .dsm
        Task { await refreshServiceHealth() }
    }

    @MainActor
    func activateDSMSession(session: DSMSession, useAgent: Bool) {
        guard !isOfflineFixture else { return }
        activateDSMSession(session: session, useAgent: useAgent, preservingRestoreID: nil)
    }

    @MainActor
    private func activateDSMSession(session: DSMSession, useAgent: Bool, preservingRestoreID: UUID?) {
        if activeRefreshID != nil && activeRefreshID != preservingRestoreID { invalidateActiveRefresh() }
        connectionGeneration = UUID()
        serviceHealthRefreshID = nil
        serviceHealth.removeAll()
        untrustedActiveDSMCertificate = false
        untrustedDomainCertificate = false
        hasUntrustedCertificate = false
        probedDomainHost = nil
        probedDomainReachable = nil
        services = services.map { $0.replacing(status: .unknown) }
        let dataSource = DSMNASDataSource(session: session, useAgent: useAgent)
        prepareFolderCache(for: dataSource)
        activeDataSource = dataSource
        if !hasCachedDSMSnapshot, services.filter({ $0.source != .manual }).isEmpty {
            reload(from: Self.provisionalDSMSnapshot(session: session), persistSnapshot: false)
        }
        sourceKind = .dsm
        recordSuccessfulDSMContact()
    }

    private static func sessionByClearingStaleLANIfNeeded(_ session: DSMSession) -> DSMSession {
        let clearedEndpoints = session.endpoints.removingLANAddress()
        if !NetworkHostClassifier.isPrivate(session.baseURL.host) {
            guard session.endpoints.lanAddress != nil else { return session }
            return session.replacingConnection(endpoints: clearedEndpoints)
        }
        guard let externalURL = [session.endpoints.primaryDomain, session.endpoints.publicAddress]
            .compactMap({ $0 })
            .first(where: { !NetworkHostClassifier.isPrivate($0.host) })
        else {
            return session
        }
        return session.replacingConnection(
            baseURL: externalURL,
            endpoints: clearedEndpoints,
            actualRoute: DSMConnectionRouteResolver.route(for: externalURL, endpoints: clearedEndpoints)
        )
    }

    private static func session(
        _ session: DSMSession,
        addingVerifiedLANAddress lanAddress: URL?
    ) -> DSMSession {
        let endpoints = session.endpoints.addingVerifiedLANAddress(lanAddress)
        guard endpoints != session.endpoints else { return session }
        let target = lanAddress.map(DiagnosticLogStore.redactedURL) ?? "-"
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.connection",
            messageKey: "diagnostics.route.smart_lan_ready",
            details: ["target": target]
        )
        return session.replacingConnection(endpoints: endpoints)
    }

    @MainActor
    fileprivate static func discoverSmartLANAddress(for baseURL: URL) async -> URL? {
        guard !NetworkHostClassifier.isPrivate(baseURL.host) else { return nil }
        let lanAddress = await LANDiscoveryService.discoverDSMPlaybackLANEndpoint(
            timeout: 3,
            requiresSingleHost: true
        )
        guard let lanAddress else { return nil }
        DiagnosticLogStore.shared.record(
            .info,
            categoryKey: "diagnostics.category.connection",
            messageKey: "diagnostics.route.smart_lan_found",
            details: ["target": DiagnosticLogStore.redactedURL(lanAddress)]
        )
        return lanAddress
    }

    private static func provisionalDSMSnapshot(session: DSMSession) -> DSMDataSnapshot {
        let trimmedHost = session.baseURL.host?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let displayName = trimmedHost.isEmpty ? "DSM" : trimmedHost
        let device = NASDevice(
            id: UUID(),
            name: displayName,
            subtitle: "DSM",
            model: nil,
            dsmVersion: nil,
            mode: .dsmOnly,
            cpu: nil,
            memory: nil,
            memoryUsedText: nil,
            memoryTotalText: nil,
            storageUsed: nil,
            storageUsedText: nil,
            storageTotalText: nil,
            storageFreeText: "-",
            uptimeMinutes: nil,
            temperatureText: nil,
            certificate: nil,
            sshStatus: .unavailable
        )
        let dsmService = LaunchpadService(
            id: UUID(uuidString: "A1F38D26-9B9F-43B3-965F-001A21D22401") ?? UUID(),
            name: "DSM",
            iconText: "DSM",
            category: .favorites,
            status: .online,
            subtitle: trimmedHost.isEmpty ? "DSM" : trimmedHost,
            detail: "service.dsm.detail",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            endpoint: session.baseURL,
            source: .dsm
        )
        return DSMDataSnapshot(
            device: device,
            services: [dsmService],
            containers: [],
            files: [],
            tasks: [],
            videoLibraryItems: [],
            audioLibraryItems: [],
            discoveredDevices: [],
            containerInventoryAvailable: false,
            packageInventoryAvailable: false,
            reverseProxyInventoryAvailable: false,
            agentHealth: nil
        )
    }

    @MainActor
    func loadFileThumbnail(_ item: FileItem, sourceID: UUID) async -> CGImage? {
        guard !isOfflineFixture, sourceID == folderSourceID,
              item.kind == .image || item.kind == .video,
              let dataSource = activeDataSource as? DSMNASDataSource else { return nil }
        let session = dataSource.session
        let key = FileThumbnailKey(endpoint: session.baseURL, account: session.account, path: item.path,
                                   modifiedAt: item.modifiedAt, sizeBytes: item.sizeBytes)
        let generate: (@Sendable () async -> CGImage?)?
        if item.kind == .video {
            generate = {
                guard let upstreamURL = session.fileStationOpenURL(path: item.path) else { return nil }
                let proxy = AuthenticatedMediaStreamProxy.shared
                return await FileVideoThumbnail.image(openStream: {
                    try await proxy.registerOriginalStream(upstreamURL: upstreamURL, filename: item.name,
                        allowsSelfSignedCertificates: session.allowsSelfSignedCertificates)
                }, closeStream: { proxy.unregister($0) })
            }
        } else {
            generate = nil
        }
        let image = await FileThumbnailCache.shared.image(for: key, sessionID: sourceID, generate: generate) {
            try await dataSource.client.fileThumbnail(session: session, path: item.path,
                videoBytesForDiagnostics: item.kind == .video ? item.sizeBytes ?? 0 : nil)
        }
        return !Task.isCancelled && sourceID == folderSourceID ? image : nil
    }

    @MainActor
    func changeDSMFile(
        folderPath: String, change: DSMFileChange, sourceID: UUID, using connectionStore: NASConnectionStore
    ) async throws {
        guard !isOfflineFixture, let source = activeDataSource as? DSMNASDataSource else {
            throw DSMFileChangeError.unavailable
        }
        func targetIsCurrent() -> Bool { matchesFileMutationSession(source.session, sourceID: sourceID, using: connectionStore) }
        guard targetIsCurrent() else { throw DSMFileChangeError.sourceChanged }
        guard !fileChangeInFlight else { throw DSMFileChangeError.busy }
        fileChangeInFlight = true
        defer {
            fileChangeInFlight = false
            if targetIsCurrent() { folderCache.invalidateListings() }
        }
        try await source.client.changeFile(session: source.session, folderPath: folderPath,
                                           change: change, targetIsCurrent: targetIsCurrent)
    }

    @MainActor
    func loadEditableDSMText(folderPath: String, item: FileItem, sourceID: UUID,
                             using connectionStore: NASConnectionStore) async throws -> Data {
        #if DEBUG
        if isOfflineFixture, ProcessInfo.processInfo.arguments.contains("--offline-ui-retry-text-load"),
           sourceID == folderSourceID, DSMFileChange.isDirectChild(item, of: folderPath) {
            if !offlineTextReadTimedOut {
                offlineTextReadTimedOut = true
                throw URLError(.timedOut)
            }
            return Data("Existing fixture text".utf8)
        }
        #endif
        guard !isOfflineFixture, let source = activeDataSource as? DSMNASDataSource else { throw DSMFileChangeError.unavailable }
        return try await source.client.editableText(session: source.session, folder: folderPath, item: item) {
            matchesFileMutationSession(source.session, sourceID: sourceID, using: connectionStore)
        }
    }

    #if DEBUG
    private var offlineTextReadTimedOut = false
    #endif

    @MainActor
    private func matchesFileMutationSession(_ session: DSMSession, sourceID: UUID, using connectionStore: NASConnectionStore) -> Bool {
        guard folderSourceID == sourceID, let current = connectionStore.dsmSession else { return false }
        return current.authenticationGeneration == session.authenticationGeneration
            && current.fileStationGeneration == session.fileStationGeneration
            && current.baseURL == session.baseURL
    }

    @MainActor
    func loadFolder(
        path: String,
        forceRefresh: Bool = false,
        using connectionStore: NASConnectionStore? = nil,
        operations: DSMConnectionOperations = DSMConnectionOperations()
    ) async throws -> [FileItem] {
        try await loadFolderListing(
            path: path,
            forceRefresh: forceRefresh,
            using: connectionStore,
            operations: operations
        ).items
    }

    @MainActor
    func loadFolderListing(
        path: String,
        forceRefresh: Bool = false,
        using connectionStore: NASConnectionStore? = nil,
        operations: DSMConnectionOperations = DSMConnectionOperations()
    ) async throws -> DSMFolderListing {
        let normalizedPath = path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "/"
            : path
        if isOfflineFixture {
            if ProcessInfo.processInfo.arguments.contains("--offline-ui-files-error")
                || (forceRefresh && ProcessInfo.processInfo.arguments.contains("--offline-ui-files-error-on-refresh")) {
                throw DSMClientError.apiFailed(code: 407)
            }
            var items = normalizedPath == "/" ? files : localChildren(for: normalizedPath, in: files)
            if ProcessInfo.processInfo.arguments.contains("--offline-ui-long-files"),
               normalizedPath == "/volume1/Backup" || normalizedPath.hasSuffix("/Backup") {
                let extraFiles: [FileItem] = (1...22).map { index in
                    let label = index == 18
                        ? "Long Filename Media Archive 18 Very Long Title For Accessibility Wrapping Verification.mkv"
                        : (index == 19 ? "Target File 19 Focus Anchor.txt"
                           : (index == 20 ? "Target File 20 Adjacent Fallback.txt" : String(format: "Document %02d.txt", index)))
                    let path = "\(normalizedPath)/\(label)"
                    return FileItem(
                        id: UUID(),
                        name: label,
                        subtitle: index == 18 ? "Video · 4K" : "Text",
                        path: path,
                        kind: index == 18 ? .video : .text,
                        sizeText: index == 18 ? "18.4 GB" : "\(index * 12) KB",
                        children: []
                    )
                }
                let dropTarget = forceRefresh && ProcessInfo.processInfo.arguments.contains("--offline-ui-vanish-target")
                items = items + extraFiles.filter { !dropTarget || $0.name != "Target File 19 Focus Anchor.txt" }
            }
            return DSMFolderListing(items: items, isTruncated: false)
        }
        if activeDataSource is DSMNASDataSource, let rejection = operations.loginCooldown.sourceRejection {
            throw rejection
        }
        if !forceRefresh, let cachedListing = folderCache.freshListing(for: normalizedPath) {
            DiagnosticLogStore.shared.record(
                .info, categoryKey: "diagnostics.category.dsm_api",
                messageKey: "diagnostics.files.folder_loaded",
                details: ["pathDepth": "\(normalizedPath.split(separator: "/").count)",
                          "items": "\(cachedListing.items.count)",
                          "truncated": cachedListing.isTruncated ? "true" : "false",
                          "source": "memoryCache", "durationMs": "0"])
            return cachedListing
        }
        if let dataSource = activeDataSource as? DSMNASDataSource {
            do {
                return try await folderCache.loadListing(path: normalizedPath) {
                    try await dataSource.loadFolderListing(path: normalizedPath)
                }
            } catch {
                if error is CancellationError || Task.isCancelled { throw CancellationError() }
                DiagnosticLogStore.shared.record(
                    .warning,
                    categoryKey: "diagnostics.category.dsm_api",
                    messageKey: "diagnostics.files.folder_failed",
                    details: [
                        "pathDepth": "\(normalizedPath.split(separator: "/").count)",
                        "error": "\(error)"
                    ]
                )
                if case DSMClientError.apiFailed(code: 119) = error {
                    isDSMReachable = false
                    if let connectionStore {
                        let failedAuthGeneration = dataSource.session.authenticationGeneration
                        await restoreDSMConnection(using: connectionStore, operations: operations)
                        if let recoveredSource = activeDataSource as? DSMNASDataSource,
                           recoveredSource.session.authenticationGeneration != failedAuthGeneration {
                            return try await folderCache.loadListing(path: normalizedPath) {
                                try await recoveredSource.loadFolderListing(path: normalizedPath)
                            }
                        }
                        if let rejection = operations.loginCooldown.rejection {
                            throw rejection
                        }
                    }
                    throw error
                }
                if let dsmError = error as? DSMClientError {
                    switch dsmError {
                    case .loginCoolingDown, .apiFailed(code: 407), .apiFailed(code: 408):
                        throw error
                    default: break
                    }
                }
                let localItems = localChildren(for: normalizedPath, in: files)
                if !localItems.isEmpty { return DSMFolderListing(items: localItems, isTruncated: false) }
                throw error
            }
        }
        if operations.loadCredential() != nil, let rejection = operations.loginCooldown.rejection {
            throw rejection
        }
        return DSMFolderListing(items: localChildren(for: normalizedPath, in: files), isTruncated: false)
    }

    @MainActor
    private func prepareFolderCache(for dataSource: NASDataSource) {
        let session = (dataSource as? DSMNASDataSource)?.session
        let cacheChanged = folderCache.prepare(for: session)
        if cacheChanged || session == nil
            || folderAuthenticationGeneration != session?.authenticationGeneration
            || folderFileStationGeneration != session?.fileStationGeneration {
            folderSourceID = UUID()
        }
        folderAuthenticationGeneration = session?.authenticationGeneration
        folderFileStationGeneration = session?.fileStationGeneration
        session?.recordAuthenticationStage(.sourcePrepared)
    }

    /// Both readers become ready in one MainActor turn, before inventory I/O.
    @MainActor
    @discardableResult
    func publishFolderSession(_ session: DSMSession, useAgent: Bool,
                              using connectionStore: NASConnectionStore) -> Bool {
        guard !isOfflineFixture else { return false }
        guard !Task.isCancelled,
              connectionStore.dsmSession?.authenticationGeneration == session.authenticationGeneration,
              (activeDataSource as? DSMNASDataSource)?.session.authenticationGeneration == session.authenticationGeneration
        else { return false }
        let dataSource = DSMNASDataSource(session: session, useAgent: useAgent)
        prepareFolderCache(for: dataSource)
        activeDataSource = dataSource
        connectionStore.connect(device: device, session: session)
        return true
    }

    private func localChildren(for path: String, in items: [FileItem]) -> [FileItem] {
        for item in items {
            if item.path == path { return item.children }
            let nested = localChildren(for: path, in: item.children)
            if !nested.isEmpty { return nested }
        }
        return []
    }

    @MainActor
    func beginDSMConnectionAttempt(using connectionStore: NASConnectionStore) -> UUID {
        invalidateActiveRefresh()
        connectionGeneration = UUID()
        return connectionStore.beginDSMConnectionAttempt()
    }

    @MainActor
    private func ownsDSMConnectionWork(_ id: UUID, session: DSMSession, using connectionStore: NASConnectionStore) -> Bool {
        !Task.isCancelled && connectionStore.ownsDSMConnectionAttempt(id)
            && connectionStore.dsmSession?.authenticationGeneration == session.authenticationGeneration
            && (activeDataSource as? DSMNASDataSource)?.session.authenticationGeneration == session.authenticationGeneration
    }

    /// Shared tail for restoration and manual login. Recheck after each suspended I/O.
    @MainActor
    func finishDSMConnection(_ result: DSMLoginResult, credential: StoredNASCredential,
                             operationID: UUID, using connectionStore: NASConnectionStore,
                             useAgent: Bool, saveCredential: Bool = true, oneTimeCode: String = "",
                             operations: DSMConnectionOperations = DSMConnectionOperations(),
                             restoreRefreshID: UUID? = nil) async throws {
        guard !isOfflineFixture else { throw CancellationError() }
        var session = result.session
        func checkOwnership() throws {
            guard ownsDSMConnectionWork(operationID, session: session, using: connectionStore),
                  restoreRefreshID == nil || activeRefreshID == restoreRefreshID else { throw CancellationError() }
        }
        do {
            try checkOwnership()
            let discoveryBaseURL = session.baseURL
            async let discoveredLAN = operations.discoverLAN(discoveryBaseURL)
            session = await operations.attachFileStation(result, credential, oneTimeCode)
            try checkOwnership()
            // The authenticated origin already works. Optional LAN discovery
            // must not delay both file readers adopting the File Station SID.
            guard publishFolderSession(session, useAgent: useAgent, using: connectionStore) else { throw CancellationError() }
            let lan = await discoveredLAN
            try checkOwnership()
            session = Self.session(session, addingVerifiedLANAddress: lan)
            guard publishFolderSession(session, useAgent: useAgent, using: connectionStore) else { throw CancellationError() }
            let snapshot = await operations.loadSnapshot(session, useAgent)
            try checkOwnership()
            // No suspension between the final identity check, credential write and publication.
            if saveCredential {
                try operations.saveCredential(StoredNASCredential(
                    baseURLString: credential.baseURLString, account: credential.account,
                    password: credential.password, useAgent: useAgent,
                    allowsSelfSignedCertificates: credential.allowsSelfSignedCertificates,
                    deviceID: session.deviceID ?? credential.deviceID, endpoints: session.endpoints,
                    lastKnownRoute: session.actualRoute,
                    usesOnlyConfiguredAddress: credential.usesOnlyConfiguredAddress))
            }
            let effectiveSession = operations.isOnLocalWiFi()
            ? session
            : Self.sessionByClearingStaleLANIfNeeded(session)
        let dataSource = DSMNASDataSource(session: effectiveSession, useAgent: useAgent)
            prepareFolderCache(for: dataSource)
            activeDataSource = dataSource
            recordSuccessfulDSMContact()
            folderSnapshotAuthenticationGeneration = session.authenticationGeneration
            reload(from: snapshot)
            sourceKind = dataSource.kind
            connectionStore.connect(device: snapshot.device, session: session)
            // Start checking the published inventory immediately, rather than
            // waiting for the next 15-second foreground monitoring tick.
            await operations.refreshServiceHealth(self)
        } catch {
            await operations.logout(session, connectionStore)
            throw error
        }
    }

    @MainActor
    func restoreDSMConnection(using connectionStore: NASConnectionStore,
                              manualRetry: Bool = false,
                              operations: DSMConnectionOperations = DSMConnectionOperations()) async {
        guard !isOfflineFixture else { return }
        guard !Task.isCancelled, !isRefreshing else { return }
        guard let credential = operations.loadCredential() else {
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.connection",
                messageKey: "diagnostics.restore.missing_credentials"
            )
            return
        }
        let restoreID = connectionStore.beginDSMConnectionAttempt()
        activeRefreshID = restoreID
        isRefreshing = true
        connectionRecoveryState = .restoring
        defer {
            if activeRefreshID == restoreID {
                activeRefreshID = nil
                isRefreshing = false
                if connectionRecoveryState == .restoring { connectionRecoveryState = .idle }
            }
        }
        func checkRestoreOwnership() throws {
            guard !Task.isCancelled, activeRefreshID == restoreID,
                  connectionStore.ownsDSMConnectionAttempt(restoreID) else { throw CancellationError() }
        }
        var sessionToLogout: DSMSession?

        do {
            let baseURL = try DSMClient.normalizedBaseURL(from: credential.baseURLString)
            var endpoints = credential.endpoints.candidates.isEmpty
                ? DSMConnectionEndpoints(legacyBaseURL: baseURL)
                : credential.endpoints
            // A discovered LAN address is useful for optional media routing,
            // but it must not replace a user-pinned DSM authentication origin.
            if credential.usesOnlyConfiguredAddress {
                endpoints = DSMConnectionEndpoints(legacyBaseURL: baseURL)
            }
            let usesStoredAgent = operations.usesAgent()
            let login = manualRetry ? operations.manualLogin : operations.login
            let loginResult: DSMLoginResult
            do {
                loginResult = try await login(credential, endpoints)
            } catch {
                try checkRestoreOwnership()
                // A timed-out credential POST may already have reached DSM.
                // Do not silently issue another login or scan the LAN for it.
                guard !credential.usesOnlyConfiguredAddress,
                      DSMClient.shouldRetryLogin(on: error) else { throw error }
                // Older credentials may contain only a stale address. Discover
                // a verified private DSM endpoint before retrying credentials.
                DiagnosticLogStore.shared.record(
                    .warning,
                    categoryKey: "diagnostics.category.connection",
                    messageKey: "diagnostics.restore.fallback_started",
                    details: [
                        "error": Self.restoreDiagnosticMessage(for: error),
                        "configuredEndpoints": "\(endpoints.candidates.count)"
                    ]
                )
                let discoveredEndpoints = await operations.discoverFallback()
                try checkRestoreOwnership()
                let knownURLs = Set(endpoints.candidates.map { $0.url.absoluteString })
                guard let discoveredLAN = discoveredEndpoints.first(where: {
                    NetworkHostClassifier.isPrivate($0.host)
                        && !knownURLs.contains($0.absoluteString)
                }) else {
                    throw error
                }
                endpoints = DSMConnectionEndpoints(
                    primaryDomain: endpoints.primaryDomain,
                    lanAddress: discoveredLAN,
                    publicAddress: endpoints.publicAddress
                )
                DiagnosticLogStore.shared.record(
                    .info,
                    categoryKey: "diagnostics.category.connection",
                    messageKey: "diagnostics.restore.fallback_found",
                    details: ["target": DiagnosticLogStore.redactedURL(discoveredLAN)]
                )
                loginResult = try await login(credential, endpoints)
            }
            let mainSession = Self.sessionByClearingStaleLANIfNeeded(loginResult.session)
            sessionToLogout = mainSession
            try checkRestoreOwnership()
            // Admission, source preparation and connection publication share a MainActor turn.
            activateDSMSession(session: mainSession, useAgent: usesStoredAgent, preservingRestoreID: restoreID)
            connectionStore.connect(device: device, session: mainSession)
            sessionToLogout = nil
            try await finishDSMConnection(
                DSMLoginResult(client: loginResult.client, session: mainSession), credential: credential,
                operationID: restoreID, using: connectionStore, useAgent: usesStoredAgent,
                operations: operations, restoreRefreshID: restoreID)
        } catch {
            let ownsFailure = activeRefreshID == restoreID && connectionStore.ownsDSMConnectionAttempt(restoreID)
                && !Task.isCancelled && !(error is CancellationError)
            if ownsFailure {
                connectionRecoveryState = .failed
                if let dsmError = error as? DSMClientError {
                    switch dsmError {
                    case .loginRejected:
                        connectionRecoveryRejection = dsmError
                        connectionRecoveryRejectionAt = operations.currentTime()
                    case .loginCoolingDown:
                        connectionRecoveryRejection = dsmError
                        connectionRecoveryRejectionAt = nil
                    default: break
                    }
                }
                isDSMReachable = false
                lastRefreshSummaryKey = "data.refresh.restore_failed"
                DiagnosticLogStore.shared.record(
                    .error, categoryKey: "diagnostics.category.connection",
                    messageKey: "diagnostics.restore.failed",
                    details: ["error": Self.restoreDiagnosticMessage(for: error)])
            }
            if let session = sessionToLogout {
                await operations.logout(session, connectionStore)
            }
        }
    }

    private static func restoreDiagnosticMessage(for error: Error) -> String {
        if let urlError = error as? URLError {
            return "urlError:\(urlError.code.rawValue)"
        }
        if let dsmError = error as? DSMClientError {
            switch dsmError {
            case .invalidAddress: return "invalidAddress"
            case .insecureHTTP: return "insecureHTTP"
            case .invalidResponse: return "invalidResponse"
            case .apiFailed(let code): return "apiFailed:\(code.map(String.init) ?? "-")"
            case .loginRejected(let code): return "loginRejected:\(code)"
            case .loginCoolingDown(_, let reason): return "loginCooldown:\(reason.rawValue)"
            case .loginInProgress: return "loginInProgress"
            case .missingSession: return "missingSession"
            }
        }
        return String(describing: type(of: error))
    }

    @MainActor
    private func recordSuccessfulDSMContact() {
        consecutiveDSMReachabilityFailures = 0
        lastSuccessfulDSMContactAt = Date()
        isDSMReachable = true
        connectionRecoveryRejection = nil
        connectionRecoveryRejectionAt = nil
        untrustedActiveDSMCertificate = false
        updateHasUntrustedCertificate()
    }

    @MainActor
    private func updateHasUntrustedCertificate() {
        hasUntrustedCertificate = untrustedActiveDSMCertificate || untrustedDomainCertificate
    }

    @MainActor
    private func markDSMReachableFromHeartbeat() {
        consecutiveDSMReachabilityFailures = 0
        isDSMReachable = true
    }

    @MainActor
    private func resetDSMReachabilityHistory() {
        consecutiveDSMReachabilityFailures = 0
        lastSuccessfulDSMContactAt = nil
    }

    @MainActor
    private func handleDSMReachabilityFailure(target: URL) {
        consecutiveDSMReachabilityFailures += 1
        markDSMUnavailable(target: target)
    }

    @MainActor
    private func markDSMUnavailable(target: URL) {
        isDSMReachable = false
        lastRefreshSummaryKey = "data.refresh.unreachable"
        services = services.map { service in
            let shouldMarkOffline = service.status == .online
                && (service.source != .manual || Self.isPrivateNetworkHost(service.endpoint?.host))
            guard shouldMarkOffline else { return service }
            return LaunchpadService(
                id: service.id,
                name: service.name,
                iconText: service.iconText,
                category: service.category,
                status: .offline,
                subtitle: service.subtitle,
                detail: service.detail,
                isMedia: service.isMedia,
                cpu: service.cpu,
                memoryText: service.memoryText,
                memory: service.memory,
                ports: service.ports,
                iconURL: service.iconURL,
                endpoint: service.endpoint,
                alternateEndpoint: service.alternateEndpoint,
                source: service.source,
                isLaunchpadVisible: service.isLaunchpadVisible
            )
        }
        containers = containers.map { container in
            DockerContainer(
                id: container.id,
                name: container.name,
                image: container.image,
                status: container.status == .online ? .offline : container.status,
                cpu: container.cpu,
                memoryText: container.memoryText,
                memoryBytes: container.memoryBytes,
                memoryPercent: container.memoryPercent,
                ports: container.ports
            )
        }
        DiagnosticLogStore.shared.record(
            .warning,
            categoryKey: "diagnostics.category.refresh",
            messageKey: "diagnostics.refresh.unreachable",
            details: [
                "target": DiagnosticLogStore.redactedURL(target),
                "consecutiveFailures": "\(consecutiveDSMReachabilityFailures)"
            ]
        )
    }

    private static func isPrivateNetworkHost(_ host: String?) -> Bool {
        NetworkHostClassifier.isPrivate(host)
    }

    func services(in category: ServiceCategory) -> [LaunchpadService] {
        services.filter { $0.category == category }
    }

    func isServiceVisibleOnLaunchpad(_ service: LaunchpadService) -> Bool {
        if let override = serviceVisibilityOverrides[service.launchpadVisibilityKey] { return override }
        if service.source == .container || service.source == .reverseProxy,
           LaunchpadDefaultVisibilityPolicy.isInfrastructureContainer(image: service.detail) { return false }
        if service.source == .container || service.source == .reverseProxy {
            let imageIdentity = ServiceIconRegistry.identity(name: service.detail)
            if imageIdentity.displayName != nil, imageIdentity.defaultVisibilityReason != .recognizedWebUI { return false }
        }
        return service.isLaunchpadVisible
    }

    /// Presentation identity is the real web endpoint, not a friendly product name.
    /// Keep independent instances on different ports/paths and all monitoring records.
    func uniqueLaunchpadServices(_ candidates: [LaunchpadService]) -> [LaunchpadService] {
        var seen = Set<String>()
        return candidates.filter { service in
            guard let endpoint = service.endpoint,
                  var url = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else { return true }
            url.scheme = url.scheme?.lowercased()
            url.host = url.host?.lowercased()
            if (url.scheme == "http" && url.port == 80) || (url.scheme == "https" && url.port == 443) { url.port = nil }
            url.fragment = nil
            if url.path == "/" { url.path = "" }
            guard let key = url.string else { return true }
            return seen.insert(key).inserted
        }
    }

    func orderedLaunchpadServices(_ services: [LaunchpadService]) -> [LaunchpadService] {
        ServiceCategory.allCases.flatMap { category in
            let categoryServices = services.filter { $0.category == category }
            let savedKeys = launchpadServiceOrder[category.rawValue] ?? []
            let servicesByKey = categoryServices.reduce(into: [String: LaunchpadService]()) { result, service in
                result[service.launchpadOrderingKey] = service
            }
            let savedServices = savedKeys.compactMap { servicesByKey[$0] }
            let savedKeySet = Set(savedKeys)
            let newServices = categoryServices.filter { !savedKeySet.contains($0.launchpadOrderingKey) }
            return savedServices + newServices
        }
    }

    @MainActor
    func moveLaunchpadServices(
        in category: ServiceCategory,
        services: [LaunchpadService],
        from source: IndexSet,
        to destination: Int
    ) {
        guard services.allSatisfy({ $0.category == category }) else { return }
        var orderedKeys = services.map(\.launchpadOrderingKey)
        orderedKeys.move(fromOffsets: source, toOffset: destination)
        launchpadServiceOrder[category.rawValue] = orderedKeys
        launchpadOrderStore.save(launchpadServiceOrder)
    }

    @MainActor
    func setService(_ service: LaunchpadService, visibleOnLaunchpad isVisible: Bool) {
        if isVisible == service.isLaunchpadVisible {
            serviceVisibilityOverrides.removeValue(forKey: service.launchpadVisibilityKey)
        } else {
            serviceVisibilityOverrides[service.launchpadVisibilityKey] = isVisible
        }
        launchpadVisibilityStore.save(serviceVisibilityOverrides)
        noteLocalChange(in: .services)
        lastRefreshSummaryKey = isVisible ? "launchpad.service.shown" : "launchpad.service.hidden"
    }

    @MainActor
    func resetLaunchpadServiceVisibility() {
        serviceVisibilityOverrides.removeAll()
        launchpadVisibilityStore.save(serviceVisibilityOverrides)
        noteLocalChange(in: .services)
        lastRefreshSummaryKey = "launchpad.services.reset_done"
    }

    @MainActor
    func addManualService(name: String, endpoint: URL, category: ServiceCategory, iconText: String) {
        let normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !normalizedName.isEmpty,
            normalizedName.count <= 80,
            UserConfiguredServiceURLPolicy.allows(endpoint)
        else {
            DiagnosticLogStore.shared.record(
                .warning,
                categoryKey: "diagnostics.category.launchpad",
                messageKey: "diagnostics.manual_service.rejected"
            )
            return
        }
        let service = manualServiceStore.add(
            name: normalizedName,
            endpoint: endpoint,
            category: category,
            iconText: iconText
        )
        services.append(service)
        noteLocalChange(in: .services)
        lastRefreshSummaryKey = "manual.service.added"
    }

    @MainActor
    func deleteManualService(id: UUID) {
        manualServiceStore.delete(id: id)
        services.removeAll { $0.id == id && $0.source == .manual }
        noteLocalChange(in: .services)
        lastRefreshSummaryKey = "manual.service.deleted"
    }

    func mediaItems(for service: LaunchpadService) -> [MediaItem] {
        service.name == "Navidrome" ? audioLibraryItems : videoLibraryItems
    }

    @MainActor
    func addTask(_ task: TaskItem) {
        guard !CloudSyncStore.retainedTaskDeletions(deletedTasks).contains(where: { $0.id == task.id }) else { return }
        tasks.insert(task, at: 0)
        persistTasks()
        scheduleReminder(task, requestsAuthorization: true)
    }

    #if DEBUG
    @MainActor
    @discardableResult
    func scheduleQuickDebugNotification(delaySeconds: TimeInterval = 15, now: Date = Date()) -> TaskItem {
        let clampedDelay = max(5, min(delaySeconds, 120))
        let task = TaskItem(
            id: UUID(),
            title: "测试本地通知送达",
            subtitle: "预计 \(Int(clampedDelay.rounded())) 秒后弹出 · 点击横幅应跳转「待处理」",
            symbol: "bell.badge",
            isUrgent: true,
            createdAt: now,
            daysBefore: 0,
            targetDate: now.addingTimeInterval(max(clampedDelay + 3600, 3600)),
            nextReminderOverrideAt: now.addingTimeInterval(clampedDelay),
            kindRawValue: "service"
        )
        addTask(task)
        return task
    }
    #endif

    @MainActor
    func setTask(_ task: TaskItem, muted isMuted: Bool) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isMuted = isMuted
        persistTasks()
        scheduleReminder(tasks[index], requestsAuthorization: false)
    }

    @MainActor
    func completeTask(_ task: TaskItem) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        var completedTask = tasks.remove(at: index)
        completedTask.completedAt = Date()
        completedTasks.insert(completedTask, at: 0)
        persistTasks()
        cancelReminder(completedTask)
    }

    @MainActor
    func deleteTask(_ task: TaskItem) {
        tasks.removeAll { $0.id == task.id }
        completedTasks.removeAll { $0.id == task.id }
        cancelReminder(task)
        let now = Date()
        deletedTasks = CloudSyncStore.retainedTaskDeletions(deletedTasks, now: now)
        deletedTasks.append(DeletedTask(id: task.id, deletedAt: now))
        persistTasks()
    }

    @MainActor
    func snoozeTask(_ task: TaskItem, days: Int = 1, now: Date = Date()) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        let clampedDays = max(1, days)
        let calendar = Calendar.current
        let current = tasks[index]
        let anchor: Date = {
            if let nextReminder = current.nextReminderAt, nextReminder > now {
                return nextReminder
            }
            return now
        }()
        var snoozedNext = calendar.date(byAdding: .day, value: clampedDays, to: anchor)
            ?? anchor.addingTimeInterval(TimeInterval(clampedDays) * 86_400)
        let nextTarget: Date?
        if let existingTarget = current.targetDate {
            if existingTarget <= now || calendar.isDate(existingTarget, inSameDayAs: now) {
                nextTarget = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: snoozedNext)
                    ?? snoozedNext
            } else {
                nextTarget = existingTarget
                if snoozedNext > existingTarget {
                    snoozedNext = existingTarget
                }
            }
        } else {
            nextTarget = nil
        }

        let updated = TaskItem(
            id: current.id,
            title: current.title,
            subtitle: current.subtitle,
            symbol: current.symbol,
            isUrgent: current.isUrgent,
            isMuted: false,
            createdAt: current.createdAt,
            daysBefore: current.daysBefore,
            targetDate: nextTarget,
            nextReminderOverrideAt: snoozedNext,
            kindRawValue: current.kindRawValue,
            completedAt: nil
        )
        tasks[index] = updated
        persistTasks()
        scheduleReminder(updated, requestsAuthorization: true)
    }

    @MainActor
    func runTaskAutoDetection(
        connectionStore: NASConnectionStore? = nil,
        defaults: UserDefaults = .standard,
        now: Date = Date()
    ) {
        let activeSession = (activeDataSource as? DSMNASDataSource)?.session
        let domainURL = connectionStore?.connectionEndpoints?.primaryDomain
            ?? activeSession?.endpoints.primaryDomain
        let domainHost = domainURL?.host
        let activeBaseHost = activeSession?.baseURL.host
        let domainPort = domainURL?.port ?? (domainURL?.scheme?.lowercased() == "https" ? 443 : nil)
        let activePort = activeSession?.baseURL.port
            ?? (activeSession?.baseURL.scheme?.lowercased() == "https" ? 443 : nil)
        let certHost = device.certificate?.subject
            ?? (device.name.isEmpty ? nil : device.name)
            ?? domainHost
            ?? activeBaseHost
        let certificateUntrusted = hasUntrustedCertificate
            || CertificatePinStore.shared.hasUntrustedCertificate(host: certHost, port: domainPort ?? activePort)
            || CertificatePinStore.shared.hasUntrustedCertificate(host: activeBaseHost, port: activePort)
            || CertificatePinStore.shared.hasUntrustedCertificate(host: domainHost, port: domainPort)
        let domainReachable: Bool? = {
            guard let domainHost else { return nil }
            if let probedDomainHost,
               domainHost.caseInsensitiveCompare(probedDomainHost) == .orderedSame {
                return probedDomainReachable
            }
            guard let activeBaseHost,
                  domainHost.caseInsensitiveCompare(activeBaseHost) == .orderedSame else {
                return nil
            }
            return certificateUntrusted ? nil : isDSMReachable
        }()
        let agentConfigured = connectionStore?.agentConnection != nil
        let agentHost = connectionStore?.agentConnection?.hostIdentity ?? agentHealth?.hostIdentity
        let agentReachable: Bool? = {
            guard agentConfigured, let agentHealth else { return nil }
            switch agentHealth.state(at: now) {
            case .connected:
                return true
            case .failed:
                return false
            case .stale:
                // Cached metrics older than 15 minutes have not failed verification; avoid
                // generating false disconnect alerts before a live Agent check runs.
                return nil
            }
        }()
        let eligibleServices = services.filter { $0.source != .package }
        let infrastructureServices = eligibleServices.filter { Self.isSuppressedInfrastructureService($0) }
        let overrideScope = ServiceEndpointOverrides.scope(
            session: activeSession,
            agentConnection: connectionStore?.agentConnection
        ) ?? agentHealth.map { "agent:\($0.agentID.lowercased())" }
        let legacyHosts = ServiceEndpointOverrides.legacyHosts(session: activeSession)
        let offlineServices = eligibleServices
            .filter { !Self.isSuppressedInfrastructureService($0) && $0.status == .offline }
            .map { service -> TaskAutoInput.ServiceHealthIssue in
                let endpoint = ServiceEndpointOverrides.load(
                    service: service,
                    deviceScope: overrideScope,
                    legacyHosts: legacyHosts,
                    defaults: defaults
                ) ?? service.preferredEndpoint(for: activeSession?.baseURL)
                let sharesDomainOutage = domainHost.map { host in
                    guard let endpointHost = endpoint?.host else { return true }
                    return endpointHost.caseInsensitiveCompare(host) == .orderedSame || !isDSMReachable
                } ?? true
                return TaskAutoInput.ServiceHealthIssue(
                    key: service.launchpadVisibilityKey,
                    name: service.name,
                    isOffline: true,
                    sharesDomainOutage: sharesDomainOutage
                )
            }
        // Feed suppressed infrastructure containers as healthy so any pre-fix
        // pending "服务不可达" alert keyed by visibilityKey resolves automatically.
        let healthyServices = (
            eligibleServices.filter { !Self.isSuppressedInfrastructureService($0) && $0.status == .online }
                + infrastructureServices
        )
        .map { TaskAutoInput.ServiceHealthIssue(key: $0.launchpadVisibilityKey, name: $0.name, isOffline: false) }

        let input = TaskAutoInput(
            certificateHost: certHost,
            certificateValidUntil: device.certificate?.validUntil,
            certificateUntrusted: certificateUntrusted,
            domainHost: domainHost,
            domainReachable: domainReachable,
            agentHost: agentHost,
            agentConfigured: agentConfigured,
            agentReachable: agentReachable,
            storageTarget: device.name.isEmpty ? nil : device.name,
            storageUsedRatio: device.storageUsed,
            serviceIssues: offlineServices + healthyServices
        )

        let deletedIDs = Set(CloudSyncStore.retainedTaskDeletions(deletedTasks, now: now).map(\.id))
        let result = TaskAutoDetectionEngine.reconcile(
            input: input,
            existingPending: tasks.map(\.autoSnapshotRecord),
            existingCompleted: completedTasks.map(\.autoSnapshotRecord),
            deletedIDs: deletedIDs,
            now: now
        )
        var nextPending: [TaskAutoSnapshotRecord] = []
        var nextCompleted = result.completed
        var resolvedLegacyInfrastructure = false
        for record in result.pending {
            if Self.isLegacyInfrastructureServiceAlert(record, infrastructureServices: infrastructureServices) {
                var resolved = record
                resolved.completedAt = now
                nextCompleted.insert(resolved, at: 0)
                resolvedLegacyInfrastructure = true
            } else {
                nextPending.append(record)
            }
        }
        lastAutoDetectionAt = now
        guard result.changed || resolvedLegacyInfrastructure else { return }
        tasks = nextPending.map(TaskItem.init(autoSnapshot:))
        completedTasks = Array(nextCompleted.map(TaskItem.init(autoSnapshot:)).prefix(LocalTaskStore.maxHistoryCount))
        persistTasks()
        Task { await reconcileReminders(requestsAuthorization: false, now: now) }
    }

    private static func isSuppressedInfrastructureService(_ service: LaunchpadService) -> Bool {
        LaunchpadDefaultVisibilityPolicy.isInfrastructureContainer(image: service.detail)
            || isInfrastructureServiceName(service.name)
    }

    private static func isInfrastructureServiceName(_ rawName: String) -> Bool {
        let lower = rawName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return ["docker-socket-proxy", "nastart-agent", "nastart-agent-proxy", "nastart-agent-discovery"].contains(lower)
            || lower.hasPrefix("nastart-agent")
    }

    private static func isLegacyInfrastructureServiceAlert(
        _ task: TaskAutoSnapshotRecord,
        infrastructureServices: [LaunchpadService]
    ) -> Bool {
        guard task.kindRawValue == TaskAutoKind.service.rawValue else { return false }
        let prefix = "服务不可达："
        guard task.title.hasPrefix(prefix) else { return false }
        let targetName = String(task.title.dropFirst(prefix.count))
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        if isInfrastructureServiceName(targetName)
            || LaunchpadDefaultVisibilityPolicy.isInfrastructureContainer(image: targetName) {
            return true
        }
        return infrastructureServices.contains {
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == targetName
        }
    }

    @MainActor
    func refreshNotificationAuthorization() async {
        guard !isOfflineFixture else { return }
        notificationAuthorization = await ReminderNotificationScheduler.currentAuthorizationStatus()
    }

    @MainActor
    @discardableResult
    func requestNotificationAuthorization() async -> TaskAuthorizationState {
        guard !isOfflineFixture else { return .unknown }
        let status = await ReminderNotificationScheduler.requestAuthorization()
        notificationAuthorization = status
        await reconcileReminders(requestsAuthorization: false)
        return status
    }

    @MainActor
    func reconcileReminders(requestsAuthorization: Bool = false, now: Date = Date()) async {
        guard !isOfflineFixture else { return }
        var cycles = notifiedTaskCycles
        let status = await ReminderNotificationScheduler.reconcile(
            pending: tasks,
            completed: completedTasks,
            notifiedCycles: &cycles,
            requestsAuthorization: requestsAuthorization,
            now: now
        )
        guard !Task.isCancelled else { return }
        notificationAuthorization = status
        let activeCycles = Set(tasks.map { TaskReminderPolicy.cycleKey(for: $0.notificationCandidate) })
        let mergedCycles = notifiedTaskCycles.union(cycles).intersection(activeCycles)
        if mergedCycles != notifiedTaskCycles {
            notifiedTaskCycles = mergedCycles
            _ = localTaskStore.save(
                pending: tasks,
                history: completedTasks,
                deletedTasks: deletedTasks,
                notifiedCycles: notifiedTaskCycles
            )
        }
    }

    @MainActor
    private func scheduleReminder(_ task: TaskItem, requestsAuthorization: Bool) {
        guard !isOfflineFixture else { return }
        ReminderNotificationScheduler.schedule(task, requestsAuthorization: requestsAuthorization)
        Task { @MainActor in
            await reconcileReminders(requestsAuthorization: requestsAuthorization)
        }
    }

    @MainActor
    private func cancelReminder(_ task: TaskItem) {
        cancelTaskReminder(task)
    }

    @MainActor
    private func noteLocalChange(in domain: CloudSyncDomain) {
        cloudSyncStore?.observeDataStoreChange(in: domain)
    }

    @MainActor
    private func persistTasks() {
        let saved = localTaskStore.save(
            pending: tasks,
            history: completedTasks,
            deletedTasks: deletedTasks,
            notifiedCycles: notifiedTaskCycles
        )
        deletedTasks = saved.deletedTasks
        notifiedTaskCycles = saved.notifiedCycles
        noteLocalChange(in: .tasks)
    }

    @MainActor
    func makeCloudSyncServices() -> CloudSyncServices {
        CloudSyncServices(
            manualServices: manualServiceStore.exportForSync(),
            serviceVisibilityOverrides: serviceVisibilityOverrides
        )
    }

    @MainActor
    func makeCloudSyncTasks() -> CloudSyncTasks {
        let state = LocalTaskStore.normalizedState(pending: tasks, history: completedTasks, deletedTasks: deletedTasks)
        return CloudSyncTasks(pendingTasks: state.pending, completedTasks: state.history, deletedTasks: state.deletedTasks)
    }

    @MainActor
    func applyCloudSyncServices(_ payload: CloudSyncServices) {
        manualServiceStore.replaceFromSync(payload.manualServices)
        serviceVisibilityOverrides = payload.serviceVisibilityOverrides
        launchpadVisibilityStore.save(serviceVisibilityOverrides)
        let nonManualServices = services.filter { $0.source != .manual }
        services = nonManualServices + manualServiceStore.load()
        lastRefreshSummaryKey = "mine.sync.applied"
    }

    @MainActor
    func applyCloudSyncTasks(_ payload: CloudSyncTasks) {
        let state = localTaskStore.save(
            pending: payload.pendingTasks,
            history: payload.completedTasks,
            deletedTasks: payload.deletedTasks,
            notifiedCycles: notifiedTaskCycles
        )
        tasks.forEach(cancelReminder)
        tasks = state.pending
        completedTasks = state.history
        deletedTasks = state.deletedTasks
        notifiedTaskCycles = state.notifiedCycles
        Task { await reconcileReminders(requestsAuthorization: false) }
        lastRefreshSummaryKey = "mine.sync.applied"
    }

    func selectDiscoveredDevice(_ discoveredDevice: DiscoveredNASDevice) -> NASDevice {
        NASDevice(
            id: device.id,
            name: discoveredDevice.name,
            subtitle: device.subtitle,
            model: device.model,
            dsmVersion: device.dsmVersion,
            mode: device.mode,
            cpu: device.cpu,
            memory: device.memory,
            memoryUsedText: device.memoryUsedText,
            memoryTotalText: device.memoryTotalText,
            storageUsed: device.storageUsed,
            storageUsedText: device.storageUsedText,
            storageTotalText: device.storageTotalText,
            storageFreeText: device.storageFreeText,
            uptimeMinutes: device.uptimeMinutes,
            temperatureText: device.temperatureText,
            certificate: device.certificate,
            sshStatus: device.sshStatus
        )
    }
}

enum PlusStatus {
    case free
    case active
    case expired
    case unavailable

    var titleKey: String {
        switch self {
        case .free: return "plus.status.free"
        case .active: return "plus.status.active"
        case .expired: return "plus.status.expired"
        case .unavailable: return "plus.status.unavailable"
        }
    }
}

enum PlusFeature: String {
    case iCloudSync
    case advancedThemes
    case photoIntelligence
}

enum LaunchpadTheme: String, CaseIterable, Identifiable, Hashable {
    case cleanGrid
    case commandCenter
    case glassDeck

    static let storageKey = "appearance.launchpadTheme"

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .cleanGrid: return "mine.appearance.theme.clean_grid"
        case .commandCenter: return "mine.appearance.theme.command_center"
        case .glassDeck: return "mine.appearance.theme.glass_deck"
        }
    }

    var descriptionKey: String {
        switch self {
        case .cleanGrid: return "mine.appearance.theme.clean_grid.description"
        case .commandCenter: return "mine.appearance.theme.command_center.description"
        case .glassDeck: return "mine.appearance.theme.glass_deck.description"
        }
    }

    var symbolName: String {
        switch self {
        case .cleanGrid: return "rectangle.grid.1x2"
        case .commandCenter: return "sidebar.left"
        case .glassDeck: return "sparkles"
        }
    }

    var isPremium: Bool {
        self == .glassDeck
    }

    func resolved(canUsePremiumThemes: Bool) -> LaunchpadTheme {
        if isPremium && !canUsePremiumThemes { return .cleanGrid }
        return self
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case zhHans
    case en

    static let storageKey = "appearance.appLanguage"

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .system: return "mine.appearance.language.system"
        case .zhHans: return "mine.appearance.language.zh_hans"
        case .en: return "mine.appearance.language.en"
        }
    }

    /// Text views follow `locale` right away. Strings built outside a view use the bundle's
    /// language, which the system fixes when the app launches, so this takes effect on relaunch.
    func applyToBundleLanguageOnNextLaunch(_ defaults: UserDefaults = .standard) {
        switch self {
        case .system: defaults.removeObject(forKey: "AppleLanguages")
        case .zhHans: defaults.set(["zh-Hans"], forKey: "AppleLanguages")
        case .en: defaults.set(["en"], forKey: "AppleLanguages")
        }
    }

    var locale: Locale {
        switch self {
        case .system: return .autoupdatingCurrent
        case .zhHans: return Locale(identifier: "zh-Hans")
        case .en: return Locale(identifier: "en")
        }
    }
}

enum AppThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "appearance.themeMode"

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .system: return "mine.appearance.display.system"
        case .light: return "mine.appearance.display.light"
        case .dark: return "mine.appearance.display.dark"
        }
    }
}

enum AppearancePreferenceKeys {
    static let compactMetrics = "appearance.compactMetrics"
    static let showServiceStatus = "appearance.showServiceStatus"
    static let showCardSubtitle = "appearance.card.showSubtitle"
    static let groupFavoritesExpanded = "appearance.group.favoritesExpanded"
    static let groupMediaExpanded = "appearance.group.mediaExpanded"
    static let groupDownloadsExpanded = "appearance.group.downloadsExpanded"
    static let groupNetworkExpanded = "appearance.group.networkExpanded"
    static let groupToolsExpanded = "appearance.group.toolsExpanded"
    static let groupOrder = "appearance.group.order"
    static let groupDefaultVersion = "appearance.group.defaultVersion"
    static let livePosterPreview = "appearance.livePosterPreview"
    static let liveClipPreviewOnWiFi = "appearance.liveClipPreviewOnWiFi"
}

final class AppearanceStore: ObservableObject {
    /// 偏好域与“本地改动”通知均可注入；默认值与以往完全一致（标准偏好域 + iCloud 本地改动标记）。
    /// 隔离宿主（离线界面测试）传入临时偏好域与空通知，避免触碰用户数据或同步。
    private let defaults: UserDefaults
    private let noteChange: () -> Void
    private var isReloadingFromDefaults = false

    @Published var launchpadTheme: LaunchpadTheme {
        didSet {
            guard !isReloadingFromDefaults, launchpadTheme != oldValue else { return }
            defaults.set(launchpadTheme.rawValue, forKey: LaunchpadTheme.storageKey)
            noteChange()
        }
    }

    @Published var appLanguageRaw: String {
        didSet {
            guard !isReloadingFromDefaults, appLanguageRaw != oldValue else { return }
            defaults.set(appLanguageRaw, forKey: AppLanguage.storageKey)
            noteChange()
        }
    }

    @Published var appThemeModeRaw: String {
        didSet {
            guard !isReloadingFromDefaults, appThemeModeRaw != oldValue else { return }
            defaults.set(appThemeModeRaw, forKey: AppThemeMode.storageKey)
            noteChange()
        }
    }

    @Published var compactMetrics: Bool {
        didSet {
            guard !isReloadingFromDefaults, compactMetrics != oldValue else { return }
            defaults.set(compactMetrics, forKey: AppearancePreferenceKeys.compactMetrics)
            noteChange()
        }
    }

    @Published var showServiceStatus: Bool {
        didSet {
            guard !isReloadingFromDefaults, showServiceStatus != oldValue else { return }
            defaults.set(showServiceStatus, forKey: AppearancePreferenceKeys.showServiceStatus)
            noteChange()
        }
    }

    @Published var showCardSubtitle: Bool {
        didSet {
            guard !isReloadingFromDefaults, showCardSubtitle != oldValue else { return }
            defaults.set(showCardSubtitle, forKey: AppearancePreferenceKeys.showCardSubtitle)
            noteChange()
        }
    }

    init(defaults: UserDefaults = .standard,
         noteChange: @escaping () -> Void = { CloudSyncStore.noteLocalChange(in: .preferences) }) {
        self.defaults = defaults
        self.noteChange = noteChange
        let savedTheme = defaults.string(forKey: LaunchpadTheme.storageKey)
        launchpadTheme = savedTheme.flatMap(LaunchpadTheme.init(rawValue:)) ?? .cleanGrid
        appLanguageRaw = defaults.string(forKey: AppLanguage.storageKey) ?? AppLanguage.system.rawValue
        appThemeModeRaw = defaults.string(forKey: AppThemeMode.storageKey) ?? AppThemeMode.system.rawValue
        compactMetrics = defaults.object(forKey: AppearancePreferenceKeys.compactMetrics) as? Bool ?? true
        showServiceStatus = defaults.object(forKey: AppearancePreferenceKeys.showServiceStatus) as? Bool ?? true
        showCardSubtitle = defaults.object(forKey: AppearancePreferenceKeys.showCardSubtitle) as? Bool ?? false
    }

    @MainActor
    func reloadFromDefaults() {
        isReloadingFromDefaults = true
        defer { isReloadingFromDefaults = false }
        let nextTheme = defaults.string(forKey: LaunchpadTheme.storageKey)
            .flatMap(LaunchpadTheme.init(rawValue:)) ?? .cleanGrid
        if launchpadTheme != nextTheme { launchpadTheme = nextTheme }
        let nextLanguage = defaults.string(forKey: AppLanguage.storageKey) ?? AppLanguage.system.rawValue
        if appLanguageRaw != nextLanguage { appLanguageRaw = nextLanguage }
        let nextThemeMode = defaults.string(forKey: AppThemeMode.storageKey) ?? AppThemeMode.system.rawValue
        if appThemeModeRaw != nextThemeMode { appThemeModeRaw = nextThemeMode }
        let nextCompact = defaults.object(forKey: AppearancePreferenceKeys.compactMetrics) as? Bool ?? true
        if compactMetrics != nextCompact { compactMetrics = nextCompact }
        let nextStatus = defaults.object(forKey: AppearancePreferenceKeys.showServiceStatus) as? Bool ?? true
        if showServiceStatus != nextStatus { showServiceStatus = nextStatus }
        let nextSubtitle = defaults.object(forKey: AppearancePreferenceKeys.showCardSubtitle) as? Bool ?? false
        if showCardSubtitle != nextSubtitle { showCardSubtitle = nextSubtitle }
        if defaults === UserDefaults.standard {
            MediaAppearancePreferences.shared.reloadFromDefaults()
        }
    }
}

/// “清理缓存与网页数据”的步骤序列。只负责按顺序执行并汇总结果，不含界面；
/// 确认/取消由界面层决定（取消时根本不会创建或调用它）。
/// 某一步失败不会跳过后面的步骤；失败的步骤名只用于判断是否“部分未清除”，不含路径或内容。
struct PrivacyCacheCleaner {
    struct Step {
        let name: String
        let run: @MainActor () async throws -> Void
    }

    enum Outcome: Equatable {
        case cleared
        case partial(failedSteps: [String])
    }

    let steps: [Step]

    @MainActor
    func clear() async -> Outcome {
        var failed: [String] = []
        for step in steps {
            do {
                try await step.run()
            } catch {
                failed.append(step.name)
            }
        }
        return failed.isEmpty ? .cleared : .partial(failedSteps: failed)
    }

    /// 删除 `base` 下指定名称的目录。目录不存在视为成功；
    /// 其余错误在全部目录都尝试后再抛出第一个，避免一处失败导致另一处不再清理。
    static func removeTemporaryDirectories(named names: [String], in base: URL,
                                           fileManager: FileManager = .default) throws {
        var firstError: Error?
        for name in names {
            let url = base.appendingPathComponent(name, isDirectory: true)
            guard fileManager.fileExists(atPath: url.path) else { continue }
            do {
                try fileManager.removeItem(at: url)
            } catch {
                firstError = firstError ?? error
            }
        }
        if let firstError { throw firstError }
    }
}

@MainActor
final class EntitlementStore: ObservableObject {
    enum Catalog {
        case loading
        case available([PlusStore.Plan: Product])
        case unavailable
    }

    enum Feedback: String {
        case pending = "plus.purchase.pending"
        case restored = "plus.restore.success"
        case nothingToRestore = "plus.restore.empty"
        case verificationFailed = "plus.error.verification"
        case purchaseFailed = "plus.error.purchase"
        case purchaseRestricted = "plus.error.restricted"
        case restoreFailed = "plus.error.restore"
        case networkError = "plus.error.network"
        case productUnavailable = "plus.purchase.unavailable"
    }

    @Published private(set) var plusStatus: PlusStatus = .unavailable
    @Published private(set) var catalog: Catalog = .loading
    @Published private(set) var isOperating = false
    @Published private(set) var feedback: Feedback?

    private var transactionTask: Task<Void, Never>?
    private var statusTask: Task<Void, Never>?
    private var foregroundTask: Task<Void, Never>?
    private var catalogTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    private var expiryTask: Task<Void, Never>?

#if DEBUG
    static let debugPlusOverrideKey = "debug.nastart.plusOverride"

    private let debugPlusDefaults: UserDefaults?
    private let hasLaunchDebugPlusArgument: Bool
    @Published var isDebugPlusOverrideEnabled: Bool {
        didSet {
            debugPlusDefaults?.set(isDebugPlusOverrideEnabled, forKey: Self.debugPlusOverrideKey)
        }
    }

    var isDebugPlusActive: Bool {
        hasLaunchDebugPlusArgument || isDebugPlusOverrideEnabled
    }

    init(offlineFixtureStatus: PlusStatus, debugPlusDefaults: UserDefaults? = nil) {
        self.debugPlusDefaults = debugPlusDefaults
        self.hasLaunchDebugPlusArgument = false
        self.isDebugPlusOverrideEnabled = debugPlusDefaults?.bool(forKey: Self.debugPlusOverrideKey) ?? false
        plusStatus = offlineFixtureStatus
    }
#else
    var isDebugPlusActive: Bool { false }
#endif

    init(defaults: UserDefaults = .standard) {
#if DEBUG
        self.debugPlusDefaults = defaults
        self.hasLaunchDebugPlusArgument = ProcessInfo.processInfo.arguments.contains("-NastartDebugPlusActive")
        self.isDebugPlusOverrideEnabled = defaults.bool(forKey: Self.debugPlusOverrideKey)
#endif
        transactionTask = Task { [weak self] in
            for await result in PlusStore.transactionUpdates {
                guard PlusStore.isPlusTransaction(result.unsafePayloadValue) else { continue }
                await self?.refreshEntitlements()
                if let transaction = PlusStore.verifiedTransaction(result) {
                    await transaction.finish()
                }
            }
        }
        statusTask = Task { [weak self] in
            for await status in Product.SubscriptionInfo.Status.updates {
                guard PlusStore.isPlusTransaction(status.transaction.unsafePayloadValue) else { continue }
                await self?.refreshEntitlements()
            }
        }
        foregroundTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification) {
                await self?.refreshEntitlements()
            }
        }
        Task { [weak self] in await self?.refreshEntitlements() }
        Task { [weak self] in await self?.loadProducts() }
    }

    deinit {
        transactionTask?.cancel()
        statusTask?.cancel()
        foregroundTask?.cancel()
        catalogTask?.cancel()
        refreshTask?.cancel()
        expiryTask?.cancel()
    }

    var hasPlus: Bool { isDebugPlusActive || plusStatus == .active }

    func loadProducts() async {
        if let catalogTask {
            await catalogTask.value
            return
        }
        if case .unavailable = catalog { catalog = .loading }
        let task = Task { [weak self] in
            let products = try? await PlusStore.products()
            if let products, !products.isEmpty {
                self?.catalog = .available(products)
            } else {
                self?.catalog = .unavailable
            }
            self?.catalogTask = nil
        }
        catalogTask = task
        await task.value
    }

    func purchase(_ plan: PlusStore.Plan) async {
        guard !isOperating, plusStatus != .active,
              case .available(let products) = catalog, let product = products[plan] else { return }
        guard AppStore.canMakePayments else {
            feedback = .purchaseRestricted
            return
        }
        isOperating = true
        feedback = nil
        defer { isOperating = false }

        do {
            switch try await PlusStore.purchase(product) {
            case .purchased(let transaction):
                await refreshEntitlements()
                await transaction.finish()
            case .pending:
                feedback = .pending
            case .cancelled:
                break
            }
        } catch {
            feedback = Self.message(for: error, fallback: .purchaseFailed)
        }
    }

    func restorePurchases() async {
        guard !isOperating else { return }
        isOperating = true
        feedback = nil
        defer { isOperating = false }

        do {
            try await PlusStore.restore()
            await refreshEntitlements()
            switch plusStatus {
            case .active: feedback = .restored
            case .free, .expired: feedback = .nothingToRestore
            case .unavailable: feedback = .verificationFailed
            }
        } catch {
            feedback = Self.message(for: error, fallback: .restoreFailed)
        }
    }

    func refreshEntitlements() async {
        // Serialize queries so an older snapshot cannot overwrite a purchase, restore or revocation.
        let previous = refreshTask
        let task = Task { [weak self] in
            await previous?.value
            guard !Task.isCancelled else { return }
            let entitlement = await PlusStore.entitlement()
            self?.apply(entitlement)
        }
        refreshTask = task
        await task.value
    }

    private func apply(_ entitlement: PlusStore.Entitlement) {
        if plusStatus != entitlement.status {
            plusStatus = entitlement.status
        }
        if plusStatus == .active && feedback == .pending { feedback = nil }
        expiryTask?.cancel()
        expiryTask = nil
        if let nextCheck = entitlement.nextCheck {
            expiryTask = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(max(0, nextCheck.timeIntervalSinceNow) + 1))
                } catch { return }
                await self?.refreshEntitlements()
            }
        }
    }

    private static func message(for error: Error, fallback: Feedback) -> Feedback? {
        switch error {
        case StoreKitError.userCancelled, is CancellationError: return nil
        case StoreKitError.networkError: return .networkError
        case Product.PurchaseError.purchaseNotAllowed: return .purchaseRestricted
        case Product.PurchaseError.productUnavailable, StoreKitError.notAvailableInStorefront: return .productUnavailable
        case PlusStore.ValidationError.unverified: return .verificationFailed
        default: return fallback
        }
    }

    func effectiveLaunchpadTheme(_ stored: LaunchpadTheme) -> LaunchpadTheme {
        stored.resolved(canUsePremiumThemes: canUse(.advancedThemes))
    }

    func canUse(_ feature: PlusFeature) -> Bool {
        switch feature {
        case .iCloudSync, .advancedThemes, .photoIntelligence:
            return hasPlus
        }
    }
}
