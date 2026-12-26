import XCTest
import CloudKit
import Get
import Security
import SwiftUI
import UIKit
@testable import NetworkMedia
@testable import Nastart

final class NetworkLibraryScanFailureTests: XCTestCase {
    @MainActor func testAnotherLibrariesFailureKeepsTheOriginalWebDAVRecoveryAction() throws {
        let scope = try WebDAVScope(address: "http://127.0.0.1:1/")
        let movies = NetworkStorageConnection(name: "Movies", scope: scope)
        let series = NetworkStorageConnection(name: "Series", scope: scope)
        let movieLibrary = NetworkLibrary(name: "Movies", scope: scope, root: try DAVPath("Movies"), connectionID: movies.id)
        let seriesLibrary = NetworkLibrary(name: "Series", scope: scope, root: try DAVPath("Series"), connectionID: series.id)
        let model = NetworkLibrariesModel(offlineLibraries: [movieLibrary, seriesLibrary], connections: [movies, series])

        model.recordScanFailure(NetworkMediaError.http(401), for: movieLibrary)
        model.recordScanFailure(NetworkMediaError.http(403), for: seriesLibrary)

        XCTAssertEqual(model.webDAVCredentialRecovery(for: movieLibrary)?.id, movies.id)
        XCTAssertNil(model.webDAVCredentialRecovery(for: seriesLibrary))

        model.recordScanFailure(NetworkMediaError.http(401), for: seriesLibrary)
        XCTAssertEqual(model.webDAVCredentialRecovery(for: movieLibrary)?.id, movies.id)
        XCTAssertEqual(model.webDAVCredentialRecovery(for: seriesLibrary)?.id, series.id)
    }

    @MainActor func testCancelledRefreshKeepsItsFailureAndSuccessfulRefreshClearsOnlyItsOwn() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = NetworkLibraryStore(directory: directory)
        let scope = try WebDAVScope(address: "http://127.0.0.1:1/")
        let connection = NetworkStorageConnection(name: "Movies", scope: scope)
        let movies = NetworkLibrary(name: "Movies", scope: scope, root: try DAVPath("Movies"), connectionID: connection.id)
        var series = NetworkLibrary(name: "Series", scope: scope, root: try DAVPath("Series"), fileStationAccount: "fixture")
        let original = RemoteMediaEntry(path: try series.root.appendingLiteralName("Original.mkv"), isDirectory: false, size: 10)
        let replacement = RemoteMediaEntry(path: try series.root.appendingLiteralName("Replacement.mkv"), isDirectory: false, size: 20)
        series.files = [original]
        try await store.addConnection(connection, library: movies)
        try await store.add(series)

        let source = ScanSource(entry: replacement)
        let model = NetworkLibrariesModel(tmdbDefaults: nil, store: store)
        model.nas = NetworkNASContext(name: "Fixture", address: series.address, account: "fixture") { source }
        await model.refresh()
        model.recordScanFailure(NetworkMediaError.http(401), for: movies)
        model.recordScanFailure(NetworkMediaError.http(403), for: series)
        let originalFailure = try XCTUnwrap(model.scanFailure(for: series.id)?.message)

        model.scan(series)
        defer { model.cancel() }
        try await waitForScanState { await source.started }
        XCTAssertEqual(model.latestScanFailure?.libraryID, movies.id)
        model.cancel()
        try await waitForScanState { !model.canCancelScan }

        XCTAssertEqual(model.scanFailure(for: series.id)?.message, originalFailure)
        XCTAssertEqual(model.libraries.first { $0.id == series.id }?.files, [original])
        XCTAssertEqual(model.webDAVCredentialRecovery(for: movies)?.id, connection.id)

        await source.allowListing()
        model.scan(series)
        try await waitForScanState { !model.canCancelScan }

        XCTAssertNil(model.scanFailure(for: series.id))
        XCTAssertEqual(model.libraries.first { $0.id == series.id }?.files.map(\.path), [replacement.path])
        XCTAssertEqual(model.webDAVCredentialRecovery(for: movies)?.id, connection.id)
    }

    @MainActor private func waitForScanState(_ ready: @MainActor () async -> Bool) async throws {
        for _ in 0..<300 {
            if await ready() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        throw ScanWaitFailure.timeout
    }

    private enum ScanWaitFailure: Error { case timeout }

    private actor ScanSource: ReadOnlyDirectorySource {
        let entry: RemoteMediaEntry
        private(set) var started = false
        private var ready = false

        init(entry: RemoteMediaEntry) { self.entry = entry }

        func allowListing() { ready = true }

        func list(_ directory: DAVPath) async throws -> [RemoteMediaEntry] {
            started = true
            if !ready { try await Task.sleep(nanoseconds: 60_000_000_000) }
            return [entry]
        }
    }
}

final class HostedTMDBCredentialVaultTests: XCTestCase {
    func testLiveKeychainSaveReplaceAndRemove() throws {
        let store = TMDBCredentialVault.Store(service: "tests.tmdb.host.\(UUID().uuidString)")
        let initial = try XCTUnwrap(TMDBCredential(String(repeating: "a1", count: 16)))
        let replacement = try XCTUnwrap(TMDBCredential(String(repeating: "b2", count: 16)))
        defer { store.remove() }

        XCTAssertNil(store.load())
        try store.save(initial)
        XCTAssertEqual(store.load()?.value, initial.value)
        try store.save(replacement)
        XCTAssertEqual(store.load()?.value, replacement.value)
        store.remove()
        XCTAssertNil(store.load())
    }
}

final class CertificatePinStoreTests: XCTestCase {
    @MainActor
    func testLaunchCertificateEvidencePreservesDistinctOriginsAndCountsRepeatedRejectionsAfterRotation() async throws {
        let name = "tests.certificate-evidence.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        let diagnostics = DiagnosticLogStore(defaults: defaults)
        let store = CertificatePinStore(servicePrefix: name, diagnostics: diagnostics)
        defer { store.clearAll(); defaults.removePersistentDomain(forName: name) }
        let host = "pin-counter.example.test"
        let original = Data([1])
        let changed = Data([2])
        XCTAssertTrue(store.acceptPresentedCertificate(original, host: host, port: 443, systemTrusted: true))
        XCTAssertTrue(store.acceptPresentedCertificate(original, host: host, port: 5443, systemTrusted: true))
        let background = TLSPinDiagnosticsContext(stage: "serviceHealth", requestID: "first-fixture")
        for _ in 0..<2 {
            XCTAssertFalse(store.acceptPresentedCertificate(changed, host: host, port: 443,
                                                            systemTrusted: true, context: background))
        }
        XCTAssertFalse(store.acceptPresentedCertificate(changed, host: host.uppercased(), port: 443,
            systemTrusted: true, context: TLSPinDiagnosticsContext(stage: "authenticatedMediaProxy")))
        XCTAssertFalse(store.acceptPresentedCertificate(changed, host: host, port: 5443,
                                                        systemTrusted: true, context: background))
        XCTAssertFalse(store.acceptPresentedCertificate(Data([3]), host: host, port: 443,
                                                        systemTrusted: false, context: background))
        for index in 0...1_000 {
            diagnostics.record(.info, categoryKey: "test", messageKey: "flood-\(index)")
        }
        for _ in 0..<200 where diagnostics.entries.last?.messageKey != "flood-1000" {
            try await Task.sleep(for: .milliseconds(10))
        }
        let report = diagnostics.exportText(currentLaunchOnly: true)
        XCTAssertEqual(diagnostics.entries.last?.messageKey, "flood-1000")
        XCTAssertFalse(diagnostics.entries.contains { $0.messageKey == "diagnostics.certificate.pin_mismatch" })
        XCTAssertTrue(report.contains("launchCertificateWarnings=3"))
        XCTAssertTrue(report.contains("launchCertificateWarningEvents=5"))
        XCTAssertTrue(report.contains("launchCertificateWarningLogEntries=4"))
        XCTAssertTrue(report.contains("occurrences=3, logEntries=2"))
        XCTAssertTrue(report.contains("certificateWarningGroupStatus=observed"))
        XCTAssertTrue(report.contains("diagnosticExportComplete=yes"))
        XCTAssertTrue(report.contains("first-fixture"))
        XCTAssertTrue(report.contains("authenticatedMediaProxy:1"))
        XCTAssertTrue(report.contains("serviceHealth:2"))
        XCTAssertFalse(report.contains(host))
        XCTAssertFalse(report.contains("port=5443"))
        XCTAssertTrue(store.hasUntrustedCertificate(host: host, port: 443))

        let oldWarning = DiagnosticLogEntry(date: .distantPast, level: .warning,
            categoryKey: "diagnostics.category.connection", messageKey: "diagnostics.certificate.pin_mismatch", detail: "")
        defaults.set(try JSONEncoder().encode([oldWarning]), forKey: "restart")
        let restarted = DiagnosticLogStore(defaults: defaults, persistenceKey: "restart")
        XCTAssertEqual(restarted.entries.count, 1)
        XCTAssertTrue(restarted.exportText(currentLaunchOnly: true).contains("launchCertificateWarnings=0"))
        XCTAssertTrue(restarted.exportText().contains("launchCertificateWarningEvents=0"))
        diagnostics.clear()
        XCTAssertTrue(diagnostics.exportText().contains("launchCertificateWarnings=0"))
        XCTAssertTrue(diagnostics.exportText().contains("launchCertificateWarningEvents=0"))
        XCTAssertFalse(diagnostics.exportText().contains("first-fixture"))
    }

    @MainActor
    func testRepeatedBackgroundMismatchRemainsRejectedAndReportsOncePerOriginAndCertificate() async throws {
        let name = "tests.certificates.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        let diagnostics = DiagnosticLogStore(defaults: defaults)
        let store = CertificatePinStore(servicePrefix: name, diagnostics: diagnostics)
        defer { store.clearAll(); defaults.removePersistentDomain(forName: name) }
        let original = Data([1, 2, 3])
        let changed = Data([4, 5, 6])
        let host = "pin-fixture.example.test"
        let start = Date(timeIntervalSince1970: 1_000)
        let context = TLSPinDiagnosticsContext(stage: "serviceHealth")
        XCTAssertTrue(store.acceptPresentedCertificate(original, host: host, port: 443, systemTrusted: true))
        XCTAssertTrue(store.acceptPresentedCertificate(original, host: host, port: 5443, systemTrusted: true))
        for index in 0..<46 {
            XCTAssertFalse(store.acceptPresentedCertificate(changed, host: host,
                port: index.isMultiple(of: 2) ? 443 : 5443, systemTrusted: true,
                context: context, now: start.addingTimeInterval(Double(index) * 15)))
        }
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(diagnostics.entries.map(\.messageKey), Array(repeating: "diagnostics.certificate.pin_mismatch", count: 2))
        XCTAssertFalse(diagnostics.exportText().contains(host))
        XCTAssertTrue(store.hasUntrustedCertificate(host: host, port: 443))

        XCTAssertFalse(store.acceptPresentedCertificate(changed, host: host, port: 443, systemTrusted: true,
            context: context, now: start.addingTimeInterval(901)))
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(diagnostics.entries.count, 3)
        XCTAssertTrue(store.acceptPresentedCertificate(original, host: host, port: 443, systemTrusted: true))
        XCTAssertFalse(store.hasUntrustedCertificate(host: host, port: 443))
    }

    func testChangedCertificatePreservesTheOriginalPinUntilExplicitReset() {
        let store = CertificatePinStore(servicePrefix: "tests.certificates.\(UUID().uuidString)")
        defer { store.clearAll() }
        let first = Data("fixture-certificate".utf8)
        let changed = Data("fixture-renewed-certificate".utf8)
        let host = "certificate.example.test"

        XCTAssertTrue(store.acceptPresentedCertificate(first, host: host, port: 5443, systemTrusted: false))
        XCTAssertTrue(store.acceptPresentedCertificate(first, host: host.uppercased(), port: 5443, systemTrusted: false))
        XCTAssertFalse(store.acceptPresentedCertificate(changed, host: host, port: 5443, systemTrusted: false))
        XCTAssertFalse(store.acceptPresentedCertificate(changed, host: host, port: 5443, systemTrusted: true))
        XCTAssertEqual(store.trustedCertificateData(host: host, port: 5443), first)
        XCTAssertNil(store.trustedCertificateData(host: host, port: 443))

        store.clearAll()
        XCTAssertTrue(store.acceptPresentedCertificate(changed, host: host, port: 5443, systemTrusted: false))
        XCTAssertEqual(store.trustedCertificateData(host: host, port: 5443), changed)
    }

    func testUnreadableFingerprintRecordDoesNotEnrollAnAnchor() {
        let prefix = "tests.certificates.\(UUID().uuidString)"
        let store = CertificatePinStore(servicePrefix: prefix)
        defer { store.clearAll() }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: prefix + ".certificate-pins",
            kSecAttrAccount as String: "trusted-hosts"
        ]
        let corrupted = Data("corrupted-fixture".utf8)
        var item = query
        item[kSecValueData as String] = corrupted
        XCTAssertEqual(SecItemAdd(item as CFDictionary, nil), errSecSuccess)

        let host = "certificate.example.test"
        XCTAssertFalse(store.acceptPresentedCertificate(Data([1, 2, 3]), host: host, port: 443,
                                                        systemTrusted: false))
        XCTAssertNil(store.trustedCertificateData(host: host, port: 443))
        var read = query
        read[kSecReturnData as String] = true
        var data: CFTypeRef?
        XCTAssertEqual(SecItemCopyMatching(read as CFDictionary, &data), errSecSuccess)
        XCTAssertEqual(data as? Data, corrupted)
    }

    func testConcurrentAnchorReadsAndCertificateChallengesKeepTheOriginalPin() {
        let store = CertificatePinStore(servicePrefix: "tests.certificates.\(UUID().uuidString)")
        defer { store.clearAll() }
        let host = "certificate.example.test"
        let original = Data([1, 2, 3])
        XCTAssertTrue(store.acceptPresentedCertificate(original, host: host, port: 5443, systemTrusted: false))

        DispatchQueue.concurrentPerform(iterations: 12) { _ in
            XCTAssertFalse(store.acceptPresentedCertificate(Data([4, 5, 6]), host: host, port: 5443,
                                                            systemTrusted: false))
            XCTAssertTrue(store.acceptPresentedCertificate(original, host: host, port: 5443,
                                                           systemTrusted: false))
            XCTAssertEqual(store.trustedCertificateData(host: host, port: 5443), original)
        }
    }
}

final class LaunchpadAgentHealthTests: XCTestCase {
    func testFreshSnapshotUsesConnectedCopy() {
        let health = Self.healthySnapshot(seenAt: Date())
        let text = LaunchpadAgentHealthText(state: health.state, failureReasonKey: health.failureReasonKey)
        XCTAssertEqual(health.state, .connected)
        XCTAssertEqual(text.titleKey, "agent.health.connected")
        XCTAssertNil(text.detailKey)
    }

    func testSnapshotOutsideFifteenMinuteWindowUsesStaleCopy() {
        let seenAt = Date().addingTimeInterval(-15 * 60 - 1)
        let health = Self.healthySnapshot(seenAt: seenAt)
        let text = LaunchpadAgentHealthText(state: health.state, failureReasonKey: health.failureReasonKey)
        XCTAssertEqual(health.state(at: seenAt.addingTimeInterval(899)), .connected)
        XCTAssertEqual(health.state(at: seenAt.addingTimeInterval(900)), .stale)
        XCTAssertEqual(health.state, .stale)
        XCTAssertEqual(text.titleKey, "devices.agent.state.stale")
        XCTAssertEqual(text.detailKey, "devices.agent.state.stale_detail")
    }

    func testFailedSnapshotUsesFailedCopy() {
        let health = Self.failedSnapshot(.unsupportedAPIVersion)
        let text = LaunchpadAgentHealthText(state: health.state, failureReasonKey: health.failureReasonKey)
        XCTAssertEqual(health.state, .failed)
        XCTAssertEqual(text.titleKey, "devices.agent.state.failed")
        XCTAssertEqual(text.detailKey, "agent.health.unsupported")
    }

    func testUnauthorizedHasDedicatedRepairCopy() {
        let health = Self.failedSnapshot(.unauthorized)
        let text = LaunchpadAgentHealthText(state: health.state, failureReasonKey: health.failureReasonKey)
        XCTAssertEqual(text.detailKey, "agent.health.identity_changed")
        XCTAssertNotEqual(text.detailKey, AgentClientError.pairingRejected.healthReasonKey)
        XCTAssertNotEqual(text.detailKey, AgentClientError.invalidResponse.healthReasonKey)
    }

    func testUnreachableAgentUsesNetworkFailureCopy() {
        let health = Self.failedSnapshot(.invalidResponse)
        let text = LaunchpadAgentHealthText(state: health.state, failureReasonKey: health.failureReasonKey)
        XCTAssertEqual(text.titleKey, "devices.agent.state.failed")
        XCTAssertEqual(text.detailKey, "agent.health.unreachable")
    }

    func testUnknownFailureUsesLocalizedFallback() {
        let text = LaunchpadAgentHealthText(state: .failed, failureReasonKey: "fixture.diagnostic.401")
        XCTAssertEqual(text.detailKey, "agent.health.unknown")
    }

    @MainActor
    func testOnlyStaleAndFailedSnapshotsRenderRows() {
        let empty = UIHostingController(rootView: LaunchpadAgentHealthRow(health: nil, repair: {}))
        let connected = UIHostingController(rootView: LaunchpadAgentHealthRow(
            health: Self.healthySnapshot(seenAt: Date()), repair: {}
        ))
        let stale = UIHostingController(rootView: LaunchpadAgentHealthRow(
            health: Self.healthySnapshot(seenAt: Date().addingTimeInterval(-AgentHealthSnapshot.staleInterval - 1)),
            repair: {}
        ))
        let failed = UIHostingController(rootView: LaunchpadAgentHealthRow(
            health: Self.failedSnapshot(.unauthorized), repair: {}
        ))
        let proposedSize = CGSize(width: 360, height: 640)
        XCTAssertEqual(empty.sizeThatFits(in: proposedSize).height, 0)
        XCTAssertEqual(connected.sizeThatFits(in: proposedSize).height, 0)
        XCTAssertGreaterThan(stale.sizeThatFits(in: proposedSize).height, 0)
        XCTAssertGreaterThan(failed.sizeThatFits(in: proposedSize).height, 0)
    }

    func testCandidateURLsAddVerifiedPrivateLANFallbackForHTTPOnly() {
        let httpMDNS = StoredAgentConnection(
            baseURLString: "http://ds918.local:8787",
            agentID: "agent-1",
            token: "fixture-token",
            hostIdentity: "ds918",
            providerHint: "synology",
            capabilities: [],
            allowsSelfSignedCertificates: false,
            pairedAt: Date()
        )
        let endpoints = DSMConnectionEndpoints(
            primaryDomain: URL(string: "https://nas.example.com:5001")!,
            lanAddress: URL(string: "http://192.168.10.25:5000")!
        )
        XCTAssertEqual(
            AgentClient.candidateURLs(for: httpMDNS, sessionEndpoints: endpoints).map(\.absoluteString),
            ["http://ds918.local:8787", "http://192.168.10.25:8787"]
        )

        let httpsDomain = StoredAgentConnection(
            baseURLString: "https://nas.example.com:8787",
            agentID: "agent-1",
            token: "fixture-token",
            hostIdentity: "ds918",
            providerHint: "synology",
            capabilities: [],
            allowsSelfSignedCertificates: false,
            pairedAt: Date()
        )
        XCTAssertEqual(
            AgentClient.candidateURLs(for: httpsDomain, sessionEndpoints: endpoints).map(\.absoluteString),
            ["https://nas.example.com:8787"]
        )
    }

    private static func healthySnapshot(seenAt: Date) -> AgentHealthSnapshot {
        let handshake = AgentHandshake(agentId: "test-agent", apiVersion: 1, agentVersion: "fixture",
                                       hostIdentity: "test-host", providerHint: "fixture",
                                       permissionLevel: "read", capabilities: [], containerCount: 0, timestamp: 0)
        return AgentHealthSnapshot(handshake: handshake, seenAt: seenAt)
    }

    private static func failedSnapshot(_ error: AgentClientError) -> AgentHealthSnapshot {
        let connection = StoredAgentConnection(baseURLString: "https://agent.example.test", agentID: "test-agent",
                                               token: "fixture-token", hostIdentity: "test-host", providerHint: "fixture",
                                               capabilities: [], allowsSelfSignedCertificates: false, pairedAt: Date())
        return AgentHealthSnapshot(connection: connection, failure: error)
    }
}

final class DSMRememberedLoginTests: XCTestCase {
    private enum KeychainFailure: Error { case unavailable }

    private let credential = StoredNASCredential(
        baseURLString: "https://fixture.example.test:5443/dsm",
        account: "fixture-account", password: "fixture-password", useAgent: false,
        usesOnlyConfiguredAddress: true
    )

    func testDiscardingDraftKeepsSavedChoicesAndLegacyCanRememberOnlyAddress() {
        let saved = DSMRememberedLoginDraft()
        var draft = saved
        draft.rememberPassword = false
        XCTAssertTrue(draft.rememberFilledDetails)
        draft.rememberFilledDetails = false
        draft.rememberPassword = true
        XCTAssertFalse(draft.rememberPassword)
        draft.rememberFilledDetails = true
        XCTAssertFalse(draft.rememberPassword)
        XCTAssertTrue(saved.rememberFilledDetails)
        XCTAssertTrue(saved.rememberPassword)

        let legacy = DSMRememberedLoginDraft(rememberNAS: true, rememberAccount: false, rememberPassword: true)
        XCTAssertTrue(legacy.rememberNAS)
        XCTAssertFalse(legacy.rememberAccount)
        XCTAssertFalse(legacy.rememberPassword)
    }

    func testSuccessfulConnectCommitsKeychainBeforePreferences() throws {
        var events: [String] = []
        var draft = DSMRememberedLoginDraft()
        try draft.commit(credential: credential, saveCredential: { value in
            XCTAssertEqual(value.baseURLString, credential.baseURLString)
            XCTAssertTrue(value.usesOnlyConfiguredAddress)
            events.append("save")
        }, removeCredential: {
            XCTFail("Saving the password must not delete the previous item")
        }, savePreferences: {
            events.append("preferences")
        })
        XCTAssertEqual(events, ["save", "preferences"])

        for rememberFilled in [true, false] {
            events.removeAll()
            draft.rememberFilledDetails = rememberFilled
            draft.rememberPassword = false
            try draft.commit(credential: credential, saveCredential: { _ in
                XCTFail("Opting out must not save the password")
            }, removeCredential: {
                events.append("remove")
            }, savePreferences: {
                events.append("preferences")
            })
            XCTAssertEqual(events, ["remove", "preferences"])
        }
    }

    func testFailedKeychainSaveOrRemovalDoesNotCommitPreferences() {
        for shouldRememberPassword in [true, false] {
            let draft = DSMRememberedLoginDraft(rememberPassword: shouldRememberPassword)
            var operations: [String] = []
            XCTAssertThrowsError(try draft.commit(credential: credential, saveCredential: { _ in
                operations.append("save")
                throw KeychainFailure.unavailable
            }, removeCredential: {
                operations.append("remove")
                throw KeychainFailure.unavailable
            }, savePreferences: {
                XCTFail("A failed Keychain operation cannot change login preferences")
            }))
            XCTAssertEqual(operations, [shouldRememberPassword ? "save" : "remove"])
        }
    }

    #if targetEnvironment(simulator)
    func testSuccessfulOptOutRemovesCredentialFromLiveKeychainBeforeCommittingChoices() throws {
        let store = KeychainStore.shared
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.nastart.app.nas"
        ]
        try XCTSkipUnless(SecItemCopyMatching(query as CFDictionary, nil) == errSecItemNotFound,
                          "Run the live DSM opt-out test with an empty simulator Keychain")
        defer { try? store.removeNASCredentials() }

        for keepFilledDetails in [true, false] {
            try store.saveNASCredential(credential)
            XCTAssertEqual(store.loadNASCredential()?.baseURLString, credential.baseURLString)

            var draft = DSMRememberedLoginDraft()
            if keepFilledDetails {
                draft.rememberPassword = false
            } else {
                draft.rememberFilledDetails = false
            }
            var committed = false
            try draft.commit(credential: credential, saveCredential: store.saveNASCredential,
                             removeCredential: store.removeNASCredentials) {
                XCTAssertNil(store.loadNASCredential())
                XCTAssertEqual(draft.rememberNAS, keepFilledDetails)
                XCTAssertEqual(draft.rememberAccount, keepFilledDetails)
                XCTAssertFalse(draft.rememberPassword)
                committed = true
            }
            XCTAssertTrue(committed)
            XCTAssertEqual(SecItemCopyMatching(query as CFDictionary, nil), errSecItemNotFound)
        }
    }
    #endif

    func testCancelledConnectDoesNotTouchKeychainOrPreferences() async {
        let credential = credential
        let outcome = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            do {
                try DSMRememberedLoginDraft(rememberPassword: false).commit(
                    credential: credential,
                    saveCredential: { _ in XCTFail("Cancelled connection wrote credentials") },
                    removeCredential: { XCTFail("Cancelled connection removed credentials") },
                    savePreferences: { XCTFail("Cancelled connection changed preferences") }
                )
                return false
            } catch {
                return error is CancellationError
            }
        }.value
        XCTAssertTrue(outcome)
    }
}

final class NonPlaybackPolicyTests: XCTestCase {
    @MainActor
    func testRestoreChecksServiceHealthAfterPublishingSnapshotWithoutWaitingForMonitorTick() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<Void>()
        var operations = fixture.operations()
        var checks = 0
        operations.refreshServiceHealth = { store in
            checks += 1
            XCTAssertTrue(store.folderSnapshotMatchesSource)
            XCTAssertTrue(fixture.connection.isConnected)
            XCTAssertEqual(fixture.savedCredentials.count, 1)
            _ = try! await gate.load()
        }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        XCTAssertEqual(checks, 1)
        gate.finish(.success(()))
        await task.value
        XCTAssertEqual(checks, 1)
        XCTAssertFalse(fixture.store.isRefreshing)
    }

    @MainActor
    func testServiceHealthPublishesFastEndpointBeforeUnrelatedSlowEndpoint() async {
        let slow = RestoreStageGate<ServiceHealthSnapshot>()
        let fastID = UUID(), slowID = UUID()
        let ready = expectation(description: "fast service published while slow service is pending")
        var published: [UUID] = []
        let task = Task {
            await ServiceHealthProbe.check([
                ServiceHealthTarget(id: fastID, url: URL(string: "https://fast.example.test")!),
                ServiceHealthTarget(id: slowID, url: URL(string: "https://slow.example.test")!)
            ], perform: { target in
                if target.id == slowID { return try! await slow.load() }
                return ServiceHealthSnapshot(status: .online, latencyMilliseconds: 1, checkedAt: Date())
            }, onResult: { id, _ in
                published.append(id)
                if id == fastID { ready.fulfill() }
            })
        }
        await fulfillment(of: [ready, slow.entered], timeout: 2)
        XCTAssertEqual(published, [fastID])
        slow.finish(.success(ServiceHealthSnapshot(status: .offline, latencyMilliseconds: 3500, checkedAt: Date())))
        let result = await task.value
        XCTAssertEqual(Set(published), [fastID, slowID])
        XCTAssertEqual(result[fastID]?.status, .online)
        XCTAssertEqual(result[slowID]?.status, .offline)
    }

    @MainActor
    func testCancelledServiceHealthDoesNotPublishLateResult() async {
        let gate = RestoreStageGate<ServiceHealthSnapshot>()
        var published = 0
        let task = Task {
            await ServiceHealthProbe.check([
                ServiceHealthTarget(id: UUID(), url: URL(string: "https://late.example.test")!)
            ], perform: { _ in try! await gate.load() }, onResult: { _, _ in published += 1 })
        }
        await fulfillment(of: [gate.entered], timeout: 2)
        task.cancel()
        gate.finish(.success(ServiceHealthSnapshot(status: .online, latencyMilliseconds: 1, checkedAt: Date())))
        let result = await task.value
        XCTAssertEqual(published, 0)
        XCTAssertTrue(result.isEmpty)
    }

    func testFixedDSMAddressCredentialRoundTripAndLegacyDefault() throws {
        let domain = URL(string: "https://configured.example.test:5443/dsm")!
        let endpoints = DSMConnectionEndpoints(primaryDomain: domain,
            lanAddress: URL(string: "http://192.168.42.10:5000")!)
        let fixed = StoredNASCredential(baseURLString: domain.absoluteString,
            account: "fixture-account", password: "fixture-password", useAgent: false,
            endpoints: endpoints, lastKnownRoute: .lan, usesOnlyConfiguredAddress: true)
        let data = try JSONEncoder().encode(fixed)
        let restored = try JSONDecoder().decode(StoredNASCredential.self, from: data)
        XCTAssertTrue(restored.usesOnlyConfiguredAddress)
        XCTAssertEqual(restored.baseURLString, domain.absoluteString)
        XCTAssertEqual(restored.endpoints, endpoints)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacy.removeValue(forKey: "usesOnlyConfiguredAddress")
        let old = try JSONDecoder().decode(StoredNASCredential.self,
            from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertFalse(old.usesOnlyConfiguredAddress,
                       "Existing devices must retain automatic routing until the user enables the option")
        XCTAssertEqual(old.baseURLString, domain.absoluteString)
        XCTAssertEqual(old.endpoints, endpoints)
    }

    @MainActor
    func testFixedDSMAddressRestoresOnlyDomainAndPersistsAcrossDiscoveredLANAndRestart() async throws {
        let transport = EndpointPreparationFixture()
        let f = RestoreOwnershipFixture()
        var saved = StoredNASCredential(baseURLString: transport.external.absoluteString,
            account: "fixture-account", password: "fixture-password", useAgent: false,
            endpoints: transport.endpoints, lastKnownRoute: .lan, usesOnlyConfiguredAddress: true)
        var operations = f.operations()
        operations.loadCredential = { saved }
        operations.login = { credential, endpoints in
            f.loginCalls += 1
            return try await DSMClient.login(endpoints: endpoints,
                account: credential.account, password: credential.password,
                preferredRoute: credential.lastKnownRoute, prepareConfiguredEndpoints: true,
                urlSession: transport.session)
        }
        operations.discoverLAN = { _ in transport.lan }
        for _ in 0..<2 {
            await f.store.restoreDSMConnection(using: f.connection, operations: operations)
            XCTAssertEqual(f.connection.dsmSession?.baseURL, transport.external)
            XCTAssertEqual(f.connection.dsmSession?.actualRoute, .external)
            let persisted = try XCTUnwrap(f.savedCredentials.last)
            XCTAssertTrue(persisted.usesOnlyConfiguredAddress)
            XCTAssertEqual(persisted.baseURLString, transport.external.absoluteString)
            XCTAssertEqual(persisted.endpoints.lanAddress, transport.lan,
                           "Optional media discovery must not change DSM authentication policy")
            saved = try JSONDecoder().decode(StoredNASCredential.self,
                from: JSONEncoder().encode(persisted))
        }
        XCTAssertEqual(f.loginCalls, 2)
        XCTAssertEqual(f.fallbackCalls, 0)
        XCTAssertEqual(transport.getHosts, [transport.external.host!, transport.external.host!])
        XCTAssertEqual(transport.postHosts, [transport.external.host!, transport.external.host!])
        XCTAssertTrue(transport.credentialFreeMetadata)
        XCTAssertTrue(transport.credentialsOnlyInPOSTBody)
    }

    @MainActor
    func testFixedDSMAddressFailureDoesNotDiscoverOrAuthenticateAnotherAddress() async {
        let f = RestoreOwnershipFixture()
        let domain = URL(string: "https://configured.example.test:5443/dsm")!
        let lan = URL(string: "http://192.168.42.10:5000")!
        let credential = StoredNASCredential(baseURLString: domain.absoluteString,
            account: "fixture-account", password: "fixture-password", useAgent: false,
            endpoints: .init(primaryDomain: domain, lanAddress: lan),
            lastKnownRoute: .lan, usesOnlyConfiguredAddress: true)
        var operations = f.operations()
        operations.loadCredential = { credential }
        operations.login = { _, endpoints in
            f.loginCalls += 1
            XCTAssertEqual(endpoints.candidates.map(\.url), [domain])
            throw URLError(.cannotConnectToHost)
        }
        operations.discoverFallback = { f.fallbackCalls += 1; return [lan] }
        await f.store.restoreDSMConnection(using: f.connection, operations: operations)
        XCTAssertEqual(f.loginCalls, 1)
        XCTAssertEqual(f.fallbackCalls, 0)
        XCTAssertEqual(f.fileLoginCalls, 0)
        XCTAssertEqual(f.store.connectionRecoveryState, .failed)
        XCTAssertNil(f.connection.dsmSession)
        XCTAssertTrue(f.savedCredentials.isEmpty)
    }

    func testAutomaticRestoreSelectsResponsiveConfiguredLANBeforeCredentials() async throws {
        let f = EndpointPreparationFixture(holdMetadata: true)
        f.metadataStopped.expectedFulfillmentCount = 1
        let task = Task { try await f.login() }
        await fulfillment(of: [f.metadataStarted], timeout: 2)
        f.finishMetadata(host: f.lan.host!)
        let result = try await task.value
        await fulfillment(of: [f.metadataStopped], timeout: 2)
        XCTAssertEqual(result.session.baseURL, f.lan)
        XCTAssertEqual(result.session.actualRoute, .lan)
        XCTAssertEqual(result.session.endpoints, f.endpoints)
        XCTAssertEqual(f.getHosts.sorted(), [f.external.host!, f.lan.host!].sorted())
        XCTAssertEqual(f.postHosts, [f.lan.host!])
        XCTAssertEqual(f.cancelledHosts, [f.external.host!])
        XCTAssertTrue(f.credentialFreeMetadata)
        XCTAssertTrue(f.credentialsOnlyInPOSTBody)
    }

    func testCancellingAutomaticRestoreCancelsAllProbesWithoutCredentialPOST() async throws {
        let f = EndpointPreparationFixture(holdMetadata: true)
        let task = Task { try await f.login() }
        await fulfillment(of: [f.metadataStarted], timeout: 2)
        task.cancel()
        do { _ = try await task.value; XCTFail("Cancelled restore must not authenticate") }
        catch { XCTAssertTrue(error is CancellationError || (error as? URLError)?.code == .cancelled) }
        await fulfillment(of: [f.metadataStopped], timeout: 2)
        XCTAssertEqual(f.cancelledHosts.sorted(), [f.external.host!, f.lan.host!].sorted())
        XCTAssertTrue(f.postHosts.isEmpty)
    }

    func testSelectedEndpointAmbiguousPOSTNeverReplaysOnOtherConfiguredAddress() async throws {
        for outcome in [EndpointPreparationFixture.PostOutcome.timeout, .httpError, .missingSID, .rejected] {
            let f = EndpointPreparationFixture(holdMetadata: true, postOutcome: outcome)
            let task = Task { try await f.login() }
            await fulfillment(of: [f.metadataStarted], timeout: 2)
            f.finishMetadata(host: f.lan.host!)
            do { _ = try await task.value; XCTFail("Expected the controlled authentication failure") }
            catch { XCTAssertFalse(DSMClient.shouldRetryLogin(on: error)) }
            XCTAssertEqual(f.postHosts, [f.lan.host!])
            XCTAssertEqual(f.getHosts.count, 2)
        }
    }

    func testPreparedEndpointStillAllowsExplicitVersionCompatibilityOnSameHost() async throws {
        let f = EndpointPreparationFixture(holdMetadata: true, postOutcome: .unsupportedThenSuccess)
        let task = Task { try await f.login() }
        await fulfillment(of: [f.metadataStarted], timeout: 2)
        f.finishMetadata(host: f.lan.host!)
        let result = try await task.value
        XCTAssertEqual(result.session.sid, "prepared-session")
        XCTAssertEqual(f.postHosts, [f.lan.host!, f.lan.host!])
        XCTAssertEqual(f.postVersions, [6, 5])
        XCTAssertEqual(f.getHosts.count, 2)
    }

    func testUnavailableMetadataKeepsOriginalRouteAndDoesNotQueryAgain() async throws {
        let f = EndpointPreparationFixture(metadataBody: #"{"success":false,"error":{"code":102}}"#)
        let result = try await f.login()
        XCTAssertEqual(result.session.baseURL, f.external)
        XCTAssertEqual(f.getHosts.sorted(), [f.external.host!, f.lan.host!].sorted())
        XCTAssertEqual(f.postHosts, [f.external.host!])
        XCTAssertEqual(f.postVersions, [7])
    }

    func testUnusableOrCrossOriginMetadataCannotWinEndpointSelection() async throws {
        for body in [#"{"success":true,"data":{}}"#,
                     #"{"success":true,"data":{"SYNO.API.Auth":{"path":"auth.cgi","maxVersion":1e100}}}"#,
                     EndpointPreparationFixture.validMetadata] {
            let f = EndpointPreparationFixture(holdMetadata: true)
            let task = Task { try await f.login() }
            await fulfillment(of: [f.metadataStarted], timeout: 2)
            f.finishMetadata(host: f.external.host!, body: body,
                             responseURL: body == EndpointPreparationFixture.validMetadata
                                ? URL(string: "https://unconfigured.example.test/webapi/query.cgi")! : nil)
            f.finishMetadata(host: f.lan.host!)
            let result = try await task.value
            XCTAssertEqual(result.session.baseURL, f.lan)
            XCTAssertEqual(f.postHosts, [f.lan.host!])
            XCTAssertFalse(f.getHosts.contains("unconfigured.example.test"))
        }
    }

    func testManualLoginAndSingleEndpointRestoreKeepTheirOriginalQueryOrder() async throws {
        let manual = EndpointPreparationFixture()
        let first = try await manual.login(prepare: false)
        XCTAssertEqual(first.session.baseURL, manual.external)
        XCTAssertEqual(manual.getHosts, [manual.external.host!])
        XCTAssertEqual(manual.postHosts, [manual.external.host!])
        let single = EndpointPreparationFixture()
        let second = try await single.login(endpoints: DSMConnectionEndpoints(lanAddress: single.lan))
        XCTAssertEqual(second.session.baseURL, single.lan)
        XCTAssertEqual(single.getHosts, [single.lan.host!])
        XCTAssertEqual(single.postHosts, [single.lan.host!])
    }

    func testEndpointPreparationFiltersInvalidAndDuplicateAddressesBeforeRequests() async throws {
        let duplicate = EndpointPreparationFixture()
        _ = try await duplicate.login(endpoints: DSMConnectionEndpoints(
            primaryDomain: duplicate.external, lanAddress: duplicate.lan, publicAddress: duplicate.external))
        XCTAssertEqual(Set(duplicate.getHosts).count, duplicate.getHosts.count)
        for invalid in ["http://unsafe.example.test:5000", "https://user:password@unsafe.example.test",
                        "https://unsafe.example.test/?sid=secret", "ftp://unsafe.example.test"] {
            let f = EndpointPreparationFixture()
            _ = try await f.login(endpoints: DSMConnectionEndpoints(primaryDomain: URL(string: invalid), lanAddress: f.lan))
            XCTAssertEqual(f.getHosts, [f.lan.host!])
            XCTAssertEqual(f.postHosts, [f.lan.host!])
        }
    }

    @MainActor
    func testResumeCheckpointTracksImmediateASSBackToPGSAndIsolatesOtherKeys() throws {
        let suite = "ResumeCheckpoint." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = LocalPlaybackResumeStore(defaults: defaults)
        store.save(key: "other-account", position: 900, duration: 7200, audioTrackID: 2,
                   subtitleTrackID: 9, subtitlesDisabled: false)
        let other = store.entry(for: "other-account")
        let sidecar = URL(string: "https://private.example/subtitle/5.srt?token=private-token")!
        let request = MediaPlaybackRequest(url: URL(string: "https://private.example/video?sid=private-sid")!,
            title: "private-title", source: .jellyfin, externalSubtitleURL: sidecar,
            sourceSubtitleTracks: [.init(id: 5, name: "ASS", externalURL: sidecar), .init(id: 7, name: "PGS")],
            selectedSourceSubtitleTrackID: 5, localResumeKey: "private-resume-key")
        let controls = GreenfieldPlaybackControls()
        controls.beginSession()
        controls.isReady = true
        controls.durationSeconds = 7200
        controls.updateClock(61)
        controls.originalStreamIndexesKnown = true
        controls.selectedAudioTrackID = 1
        controls.externalSubtitleAction = { _ in }
        controls.subtitleAction = { controls.pipExternalSubtitle.setURL(nil); controls.selectedSubtitleTrackID = $0 }
        controls.selectSourceSubtitle(5, externalURL: sidecar)
        let ass = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, store: store, observeMemory: true)
        XCTAssertEqual(ass.fields["subtitleTrackID"], "5")
        XCTAssertEqual(ass.fields["memoryReadback"], "match")
        controls.selectSourceSubtitle(7, externalURL: nil)
        // Same source selection update used by the direct-play callback.
        controls.sourceRuntimeStreamIndexes = (1, 7)
        controls.sourceRuntimeTracks = (nil, 1, false)
        let pgs = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, store: store, observeMemory: true)
        XCTAssertTrue(pgs.enteredStore)
        XCTAssertEqual(pgs.fields["subtitleTrackID"], "7")
        XCTAssertEqual(pgs.fields["externalSubtitleActive"], "false")
        XCTAssertEqual(pgs.fields["memoryReadback"], "match")
        XCTAssertEqual(pgs.fields["durabilityEvidence"], "sameProcessOnly")
        XCTAssertEqual(store.entry(for: "private-resume-key")?.subtitleTrackID, 7)
        XCTAssertEqual(store.entry(for: "other-account"), other)
        for secret in ["private.example", "private-token", "private-sid", "private-title", "private-resume-key", "http"] {
            XCTAssertFalse(ass.fields.description.contains(secret), secret)
            XCTAssertFalse(pgs.fields.description.contains(secret), secret)
        }
    }

    @MainActor
    func testResumeCheckpointDoesNotOverwriteDuringStartupOrPendingSeek() throws {
        let suite = "ResumeCheckpointGuard." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = LocalPlaybackResumeStore(defaults: defaults)
        store.save(key: "fixture", position: 6200, duration: 14000, audioTrackID: 3, subtitleTrackID: 8, subtitlesDisabled: false)
        let prior = store.entry(for: "fixture")
        let request = MediaPlaybackRequest(url: URL(string: "https://fixture.example/video")!, title: "fixture",
                                          source: .dsmFile, localResumeKey: "fixture")
        let controls = GreenfieldPlaybackControls()
        controls.beginSession(initialPosition: 6200)
        controls.isReady = true
        controls.isSeekable = true
        controls.durationSeconds = 14000
        controls.seekPlayback = { _ in }
        let startup = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, store: store, observeMemory: true)
        XCTAssertFalse(startup.enteredStore)
        XCTAssertEqual(startup.fields["resumeTimelineConfirmed"], "false")
        XCTAssertEqual(store.entry(for: "fixture"), prior)
        controls.updateClock(6200)
        controls.seekSeconds(1000)
        let pending = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, store: store, observeMemory: true)
        XCTAssertEqual(pending.fields["pendingSeek"], "true")
        XCTAssertFalse(pending.enteredStore)
        XCTAssertEqual(store.entry(for: "fixture"), prior)
        controls.seekDidComplete(true)
        controls.updateClock(1000)
        let complete = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, store: store, observeMemory: true)
        XCTAssertTrue(complete.enteredStore)
        XCTAssertEqual(complete.fields["memoryReadback"], "match")
        XCTAssertEqual(store.entry(for: "fixture")?.positionSeconds, 1000)
    }

    @MainActor
    func testResumeCheckpointCompletedSeekStillWaitsForPausedPreview() throws {
        let controls = GreenfieldPlaybackControls()
        controls.beginSession()
        controls.isReady = true
        controls.isSeekable = true
        controls.isPlaying = false
        controls.expectsPausedSeekPreview = true
        controls.durationSeconds = 1000
        controls.seekPlayback = { _ in }
        controls.seekSeconds(200)
        controls.seekDidComplete(true)
        XCTAssertEqual(controls.resumePersistenceDiagnostics["pendingSeekPosition"], "false")
        XCTAssertEqual(controls.resumePersistenceDiagnostics["waitingForPausedPreview"], "true")
        XCTAssertFalse(controls.canPersistResumeProgress)
        controls.acceptPausedSeekPreview(200)
        XCTAssertTrue(controls.canPersistResumeProgress)
    }

    @MainActor
    func testResumeCheckpointInvalidTimelineIsNotReportedAsSubmitted() throws {
        let suite = "ResumeCheckpointInvalid." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = LocalPlaybackResumeStore(defaults: defaults)
        store.save(key: "fixture", position: 20, duration: 1000, audioTrackID: 1, subtitleTrackID: 7, subtitlesDisabled: false)
        let prior = store.entry(for: "fixture")
        let request = MediaPlaybackRequest(url: URL(string: "https://fixture.example/video")!, title: "fixture",
                                          source: .jellyfin, localResumeKey: "fixture")
        let controls = GreenfieldPlaybackControls()
        controls.beginSession(); controls.isReady = true
        for duration in [0, -1, Double.nan, Double.infinity] {
            controls.durationSeconds = duration
            let result = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, store: store, observeMemory: true)
            XCTAssertTrue(result.enteredStore, "Retain the player's existing guard/cadence behavior")
            XCTAssertEqual(result.fields["saveOutcome"], "invalidTimeline")
            XCTAssertEqual(result.fields["memoryReadback"], "notObserved")
            XCTAssertEqual(store.entry(for: "fixture"), prior)
        }
    }

    @MainActor
    func testResumeCheckpointUnknownSidecarDoesNotBorrowStaleSourceID() throws {
        let suite = "ResumeCheckpointSidecar." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = LocalPlaybackResumeStore(defaults: defaults)
        let sidecar = URL(string: "https://fixture.example/sidecar.srt")!
        let request = MediaPlaybackRequest(url: URL(string: "https://fixture.example/video")!, title: "fixture",
            source: .jellyfin, sourceSubtitleTracks: [.init(id: 5, name: "one", externalURL: sidecar), .init(id: 6, name: "two", externalURL: sidecar)],
            selectedSourceSubtitleTrackID: 7, localResumeKey: "fixture")
        let controls = GreenfieldPlaybackControls()
        controls.beginSession(initialExternalSubtitleURL: sidecar)
        controls.isReady = true; controls.durationSeconds = 1000
        controls.sourceRuntimeStreamIndexes = (1, 7)
        let result = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, store: store, observeMemory: true)
        XCTAssertEqual(result.fields["subtitleTrackID"], "none")
        XCTAssertNil(store.entry(for: "fixture")?.subtitleTrackID)
        XCTAssertEqual(result.fields["memoryReadback"], "match")
    }

    func testResumeStoreReadbackCanDistinguishRejectedMemoryWriteWithoutDiskClaim() throws {
        let suite = "ResumeCheckpointDropped." + UUID().uuidString
        let defaults = try XCTUnwrap(DroppingResumeDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = LocalPlaybackResumeStore(defaults: defaults)
        let result = store.save(key: "fixture", position: 20, duration: 1000,
                               audioTrackID: 1, subtitleTrackID: 7, subtitlesDisabled: false, observeMemory: true)
        XCTAssertEqual(result.status, .submitted, "UserDefaults.set has no write acknowledgement")
        XCTAssertEqual(result.memoryReadbackMatches, false)
        XCTAssertNil(store.entry(for: "fixture"))
        let unobserved = store.save(key: "fixture", position: 20, duration: 1000,
                                   audioTrackID: 1, subtitleTrackID: 7, subtitlesDisabled: false)
        XCTAssertNil(unobserved.memoryReadbackMatches)
    }

    @MainActor
    func testResumeCheckpointMissingIdentityAndDirectURLNeverSubmit() throws {
        let controls = GreenfieldPlaybackControls()
        controls.beginSession(); controls.isReady = true; controls.durationSeconds = 1000
        for (source, key, reason) in [(MediaPlaybackSource.directURL, Optional("private-key"), "directURL"),
                                     (.jellyfin, nil, "missingResumeKey")] {
            let request = MediaPlaybackRequest(url: URL(string: "https://fixture.example/video")!, title: "fixture",
                                              source: source, localResumeKey: key)
            let result = PlaybackLocalResumeCheckpoint.save(controls: controls, request: request, observeMemory: true)
            XCTAssertFalse(result.enteredStore)
            XCTAssertEqual(result.fields["skipReason"], reason)
            XCTAssertEqual(result.fields["memoryReadback"], "notObserved")
        }
    }

    func testAVNSErrorMissingChainDoesNotInventUnderlyingFailure() {
        var calls = 0
        let fields = PlaybackAVFailureDiagnostics.errorChainFields(nil) { _ in calls += 1; return [:] }
        XCTAssertEqual(fields["candidateNSErrorCount"], "0")
        XCTAssertEqual(fields["candidateNSErrorEnd"], "missing")
        XCTAssertEqual(calls, 0)
    }

    func testAVNSErrorUnderlyingFailingURLBindsWithoutExportingUserInfo() {
        let registry = PlaybackProxyRequestDiagnostics()
        let local = URL(string: "http://127.0.0.1:1234/media/fixture/child/0.m3u8")!
        let upstream = URL(string: "https://private.example/media.m3u8?api_key=fixture-secret")!
        let transfer = UUID()
        registry.record(localURL: local, upstreamURL: upstream, transferID: transfer, childID: "0.m3u8")
        let underlying = NSError(domain: NSURLErrorDomain, code: -1008, userInfo: [
            NSURLErrorFailingURLErrorKey: upstream,
            NSLocalizedDescriptionKey: "private-description", "password": "private-password"
        ])
        let root = NSError(domain: "private-domain", code: -1, userInfo: [NSUnderlyingErrorKey: underlying])
        let fields = PlaybackAVFailureDiagnostics.errorChainFields(root, resource: registry.fields)
        XCTAssertEqual(fields["candidateNSErrorCount"], "2")
        XCTAssertEqual(fields["candidateNSError0_domain"], "other")
        XCTAssertEqual(fields["candidateNSError0_binding"], "missingURI")
        XCTAssertEqual(fields["candidateNSError1_code"], "-1008")
        XCTAssertEqual(fields["candidateNSError1_hlsRole"], "mediaPlaylist")
        XCTAssertEqual(fields["candidateNSError1_transferID"], transfer.uuidString)
        for secret in ["private.example", "fixture-secret", "private-description", "private-password", "private-domain", "http"] {
            XCTAssertFalse(fields.description.contains(secret), secret)
        }
        let stringError = NSError(domain: NSURLErrorDomain, code: -1008,
            userInfo: [NSURLErrorFailingURLStringErrorKey: local.absoluteString])
        XCTAssertEqual(PlaybackAVFailureDiagnostics.errorChainFields(stringError,
            resource: registry.fields)["candidateNSError0_transferID"], transfer.uuidString)
    }

    func testAVNSErrorChainIsBoundedEvenWithMoreUnderlyingErrors() {
        var error = NSError(domain: NSURLErrorDomain, code: -8)
        for n in 1...7 { error = NSError(domain: NSURLErrorDomain, code: n, userInfo: [NSUnderlyingErrorKey: error]) }
        let fields = PlaybackAVFailureDiagnostics.errorChainFields(error) { _ in ["binding": "missingURI"] }
        XCTAssertEqual(fields["candidateNSErrorCount"], "4")
        XCTAssertEqual(fields["candidateNSErrorEnd"], "limit")
        XCTAssertNil(fields["candidateNSError4_code"])
    }

    func testProxyDiagnosticTraceAcceptsOnlyUUIDOrExistingShortHexTrace() {
        let uuid = UUID().uuidString
        XCTAssertEqual(PlaybackProxyRequestDiagnostics.safeTrace(uuid.lowercased()), uuid)
        XCTAssertEqual(PlaybackProxyRequestDiagnostics.safeTrace("17468426"), "17468426")
        XCTAssertEqual(PlaybackProxyRequestDiagnostics.safeTrace("cbB40e06"), "CBB40E06")
        for value in [nil, "", "private-user", "token=secret", "ABCDEFGH", "123456789"] {
            XCTAssertEqual(PlaybackProxyRequestDiagnostics.safeTrace(value), "unknown")
        }
    }

    func testAVFailureEmptyLogIsExplicitWithoutInventingAResource() {
        var lookups = 0
        let fields = PlaybackAVFailureDiagnostics.fields(events: [], candidateCurrent: false) { _ in
            lookups += 1; return [:]
        }
        XCTAssertEqual(fields["candidateErrorLogEvents"], "0")
        XCTAssertEqual(fields["candidateErrorLogRecorded"], "0")
        XCTAssertEqual(fields["candidateCurrentAtFailure"], "false")
        XCTAssertEqual(lookups, 0)
    }

    func testAVFailureOnlyExportsFourTypedEventsAndNoCredentialURI() {
        let registry = PlaybackProxyRequestDiagnostics()
        let local = URL(string: "http://127.0.0.1:1234/media/fixture/child/1.m3u8")!
        let upstream = URL(string: "https://fixture-user:fixture-password@private.example/private-name.m3u8?api_key=fixture-secret")!
        let transfer = UUID()
        registry.record(localURL: local, upstreamURL: upstream, transferID: transfer, childID: "1.m3u8")
        let events = (0..<6).map { index in
            PlaybackAVFailureDiagnostics.ErrorEvent(domain: index == 5 ? "private-domain-secret" : NSURLErrorDomain,
                status: -1000 - index, date: Date(timeIntervalSince1970: Double(index)),
                uri: index == 5 ? upstream.absoluteString : local.absoluteString)
        }
        let fields = PlaybackAVFailureDiagnostics.fields(events: events, candidateCurrent: true,
            resource: registry.fields)
        XCTAssertEqual(fields["candidateErrorLogEvents"], "6")
        XCTAssertEqual(fields["candidateErrorLogRecorded"], "4")
        XCTAssertEqual(fields["candidateError0_status"], "-1002")
        XCTAssertEqual(fields["candidateError3_domain"], "other")
        XCTAssertEqual(fields["candidateError3_transferID"], transfer.uuidString)
        XCTAssertEqual(fields["candidateError3_hlsRole"], "mediaPlaylist")
        let text = fields.description
        for secret in ["fixture-user", "fixture-password", "fixture-secret", "private.example", "private-name", "private-domain-secret", "/media/"] {
            XCTAssertFalse(text.contains(secret), secret)
        }
    }

    func testProxyDiagnosticBindingNeverFallsAcrossRoutesOrChoosesLatestRetry() {
        let old = PlaybackProxyRequestDiagnostics(), next = PlaybackProxyRequestDiagnostics()
        let first = URL(string: "http://127.0.0.1:1234/media/old/master.m3u8")!
        let second = URL(string: "http://127.0.0.1:1234/media/new/master.m3u8")!
        let upstream = URL(string: "https://example.test/master.m3u8?token=fixture")!
        old.record(localURL: first, upstreamURL: upstream, transferID: UUID(), childID: nil)
        next.record(localURL: second, upstreamURL: upstream, transferID: UUID(), childID: nil)
        XCTAssertEqual(next.fields(uri: first.absoluteString)["binding"], "unmatchedURI")
        XCTAssertNotEqual(old.routeID, next.routeID)
        old.record(localURL: first, upstreamURL: upstream, transferID: UUID(), childID: nil)
        let retry = old.fields(uri: first.absoluteString)
        XCTAssertEqual(retry["matchingTransfers"], "2")
        XCTAssertEqual(retry["binding"], "ambiguousOrTruncated")
        XCTAssertEqual(retry["transferID"], "unknown")
    }

    func testProxyDiagnosticHistoryIsBoundedAndDoesNotClaimFalseUniqueness() {
        let registry = PlaybackProxyRequestDiagnostics()
        for i in 0..<65 {
            let url = URL(string: "https://example.test/\(i).ts")!
            registry.record(localURL: url, upstreamURL: url, transferID: UUID(), childID: "\(i).ts")
        }
        let fields = registry.fields(uri: "https://example.test/64.ts")
        XCTAssertEqual(fields["historyTruncated"], "true")
        XCTAssertEqual(fields["binding"], "ambiguousOrTruncated")
        XCTAssertEqual(fields["transferID"], "unknown")
        XCTAssertEqual(registry.fields(uri: "https://example.test/0.ts")["matchingTransfers"], "0")
    }

    func testProxyDiagnosticMissingOrUnmatchedURIAndUnsafeChildStayUnknown() {
        let registry = PlaybackProxyRequestDiagnostics()
        XCTAssertEqual(registry.fields(uri: nil)["binding"], "missingURI")
        XCTAssertEqual(registry.fields(uri: "relative.m3u8")["binding"], "missingURI")
        let url = URL(string: "https://example.test/master.m3u8")!
        registry.record(localURL: url, upstreamURL: url, transferID: UUID(), childID: "private/path?api_key=secret")
        XCTAssertEqual(registry.fields(uri: url.absoluteString)["playlistChildID"], "unknown")
        XCTAssertEqual(registry.fields(uri: "https://other.example/master.m3u8")["binding"], "unmatchedURI")
    }

    func testRevokedOrWrongPortProxyDiagnosticCannotAttachToActiveRoute() async throws {
        let proxy = AuthenticatedMediaStreamProxy.shared
        let root = try await proxy.register(upstreamURL: URL(string: "https://example.test/master.m3u8")!,
            filename: "master.m3u8", allowsSelfSignedCertificates: false)
        defer { proxy.unregister(root) }
        XCTAssertEqual(proxy.diagnosticResource(nil, for: root)["binding"], "missingURI")
        var wrong = URLComponents(url: root, resolvingAgainstBaseURL: false)!
        wrong.port = (wrong.port ?? 0) + 1
        XCTAssertEqual(proxy.diagnosticResource(root.absoluteString, for: wrong.url!)["binding"], "routeInactive")
        proxy.unregister(root)
        // The serial lookup follows revocation; no global history fallback.
        XCTAssertEqual(proxy.diagnosticResource(root.absoluteString, for: root)["binding"], "routeInactive")
    }

    func testPartialPlaylistDoesNotBecomeClientDeliveredBytes() {
        var evidence = PlaybackPlaylistDeliveryDiagnostics()
        let partial = evidence.fields(upstreamReceived: 170_692)
        XCTAssertEqual(partial["playlistUpstreamBodyReceivedBytes"], "170692")
        XCTAssertEqual(partial["playlistClientHeaderSendCompleted"], "false")
        XCTAssertEqual(partial["playlistClientBodySendCompletedBytes"], "0")
        evidence.headerCompleted()
        XCTAssertEqual(evidence.fields(upstreamReceived: 1_527_158)["playlistClientBodySendCompletedBytes"], "0")
        // Rewritten bytes need not equal upstream bytes. Only a successful
        // body completion advances the downstream observation.
        evidence.bodyCompleted(bytes: 1_600_000)
        XCTAssertEqual(evidence.fields(upstreamReceived: 1_527_158)["playlistClientBodySendCompletedBytes"], "1600000")
    }

    func testCredentialPOSTDeadlineCancelsUnderlyingTaskWithoutReplay() async throws {
        let entered = expectation(description: "credential POST entered")
        let stopped = expectation(description: "underlying POST cancelled")
        let lock = NSLock()
        var requests = 0
        StalledCredentialProtocol.onStart = { lock.lock(); requests += 1; lock.unlock(); entered.fulfill() }
        StalledCredentialProtocol.onStop = { stopped.fulfill() }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StalledCredentialProtocol.self]
        let session = URLSession(configuration: configuration)
        defer {
            session.invalidateAndCancel()
            StalledCredentialProtocol.onStart = nil
            StalledCredentialProtocol.onStop = nil
        }
        let client = DSMClient(baseURL: URL(string: "https://deadline.example.test")!, urlSession: session)
        var request = URLRequest(url: URL(string: "https://deadline.example.test/webapi/entry.cgi")!)
        request.httpMethod = "POST"
        request.httpBody = Data("fixture=credential".utf8)
        request.timeoutInterval = 60
        let start = Date()
        do {
            _ = try await client.dataWithAbsoluteTimeout(for: request, timeout: 0.15)
            XCTFail("An indefinitely stalled POST must end at the wall deadline")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .timedOut)
        }
        await fulfillment(of: [entered, stopped], timeout: 2)
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
        lock.lock(); let count = requests; lock.unlock()
        XCTAssertEqual(count, 1, "Credential POST must not be silently replayed")
    }

    func testRefusedLoginCodesBecomeSpecificErrorsWithoutRetry() {
        for code in [400, 401, 402, 407, 408, 409, 410, 411] {
            guard case DSMClientError.loginRejected(code) = DSMClientError.rejectedLoginError(from: DSMClientError.apiFailed(code: code)) else {
                return XCTFail("Code \(code) must be a refused login")
            }
            XCTAssertFalse(DSMClient.shouldRetryLogin(on: DSMClientError.loginRejected(code: code)))
            XCTAssertEqual(NetworkErrorKind.classify(DSMClientError.loginRejected(code: code)), .authentication)
        }
        // 2FA prompts and session errors keep their existing handling.
        for code in [403, 404, 406, 119] {
            guard case DSMClientError.apiFailed(code) = DSMClientError.rejectedLoginError(from: DSMClientError.apiFailed(code: code)) else {
                return XCTFail("Code \(code) must stay an API failure")
            }
        }
        XCTAssertTrue(DSMClientError.loginRejected(code: 407).allowsRetryWithSameCredential)
        XCTAssertFalse(DSMClientError.loginRejected(code: 400).allowsRetryWithSameCredential)
    }

    func testAutomaticLANTrustDoesNotBecomeTheSavedSSLChoice() {
        XCTAssertFalse(DSMCertificateTrustPolicy.initialToggle(savedTrust: true, savedAddress: "https://192.168.1.64:5001"))
        XCTAssertTrue(DSMCertificateTrustPolicy.initialToggle(savedTrust: true, savedAddress: "https://nas.example.com:5001"))
        XCTAssertFalse(DSMCertificateTrustPolicy.initialToggle(savedTrust: false, savedAddress: "https://nas.example.com:5001"))
        XCTAssertFalse(DSMCertificateTrustPolicy.initialToggle(savedTrust: true, savedAddress: ""))
    }

    func testFileBrowserTreatsOnlyBookkeepingNamesAsSystemItems() {
        for name in [".fseventsd", ".Spotlight-V100", "#recycle", "@eaDir"] {
            XCTAssertTrue(FileBrowserSystemItems.isSystemItem(named: name))
        }
        for name in ["video", "碟中谍3", "a.b", "movie#1.mkv"] {
            XCTAssertFalse(FileBrowserSystemItems.isSystemItem(named: name))
        }
    }

    func testAmbiguousAuthenticationOutcomeCannotTryAnotherEndpoint() {
        for code: URLError.Code in [.timedOut, .networkConnectionLost, .cancelled] {
            XCTAssertFalse(DSMClient.shouldRetryLogin(on: URLError(code)))
        }
        XCTAssertFalse(DSMClient.shouldRetryLogin(on: DSMClientError.apiFailed(code: 400)))
        XCTAssertFalse(DSMClient.shouldRetryLogin(on: DSMClientError.invalidResponse))
        XCTAssertFalse(DSMClient.shouldRetryLogin(on: DSMClientError.missingSession))
        XCTAssertTrue(DSMClient.shouldRetryLogin(on: URLError(.cannotConnectToHost)))
        XCTAssertTrue(DSMClient.shouldRetryLogin(on: URLError(.cannotFindHost)))
    }

    func testSuccessfulAuthenticationWithoutUsableSIDDoesNotReplayCredentials() async throws {
        for body in [#"{"success":true,"data":{}}"#,
                     #"{"success":true,"data":{"sid":""}}"#,
                     #"{"success":true,"data":{"sid":"  \n "}}"#] {
            let fixture = AuthenticationAPIFixture(loginResponses: [body])
            let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
            do {
                _ = try await client.login(account: "fixture-account", password: "fixture-password")
                XCTFail("A successful envelope must contain a usable SID")
            } catch DSMClientError.missingSession {
                // Preserve the uncertain server outcome rather than trying another version.
            }
            XCTAssertEqual(fixture.loginAttempts, 1)
        }
    }

    func testExplicitUnsupportedAuthenticationVersionCanStillUseCompatibleVersion() async throws {
        let fixture = AuthenticationAPIFixture(loginResponses: [
            #"{"success":false,"error":{"code":104}}"#,
            #"{"success":true,"data":{"sid":"compatible-session"}}"#
        ])
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        let session = try await client.login(account: "fixture-account", password: "fixture-password")
        XCTAssertEqual(session.sid, "compatible-session")
        XCTAssertEqual(fixture.loginAttempts, 2)
    }

    func testReleasedDSMClientLeavesInjectedSessionUsable() async throws {
        let fixture = AuthenticationAPIFixture()
        var first: DSMClient? = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        weak var released = first
        first = nil
        XCTAssertNil(released)

        let second = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        _ = try await second.login(account: "fixture-account", password: "fixture-password")
        XCTAssertEqual(fixture.loginAttempts, 1)
    }

    @MainActor
    func testRefusedLoginIsExplainedAndNotRepeatedOnForeground() async {
        let fixture = AuthenticationAPIFixture(loginResponses: [#"{"success":false,"error":{"code":407}}"#], uniqueOrigin: true)
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session, loginCooldown: DSMLoginCooldown(defaults: nil))
        let f = RestoreOwnershipFixture()
        var operations = f.operations()
        operations.login = { _, _ in
            f.loginCalls += 1
            let session = try await client.login(account: "fixture-account", password: "fixture-password")
            return DSMLoginResult(client: client, session: session)
        }
        await f.store.restoreDSMConnection(using: f.connection, operations: operations)
        guard case .loginCoolingDown? = f.store.connectionRecoveryRejection else {
            return XCTFail("DSM's refusal must reach the recovery card")
        }
        XCTAssertEqual(f.store.connectionRecoveryState, .failed)
        XCTAssertEqual(f.fallbackCalls, 0)
        await f.store.refreshForForeground(using: f.connection, operations: operations)
        XCTAssertEqual(f.loginCalls, 1, "Returning to the foreground must not send another refused login")
    }

    @MainActor
    func testHTTPErrorAfterCredentialPOSTDoesNotCauseRestoreFallback() async {
        let fixture = AuthenticationAPIFixture(loginHTTPStatus: 502)
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        let f = RestoreOwnershipFixture()
        var operations = f.operations()
        operations.login = { _, _ in
            f.loginCalls += 1
            let session = try await client.login(account: "fixture-account", password: "fixture-password")
            return DSMLoginResult(client: client, session: session)
        }
        await f.store.restoreDSMConnection(using: f.connection, operations: operations)
        XCTAssertEqual(fixture.loginAttempts, 1)
        XCTAssertEqual(f.loginCalls, 1)
        XCTAssertEqual(f.fallbackCalls, 0)
        XCTAssertEqual(f.store.connectionRecoveryState, .failed)
        XCTAssertNil(f.connection.dsmSession)
    }

    @MainActor
    func testAmbiguousResponseRestoreDoesNotScanLANOrReauthenticate() async {
        for error in [DSMClientError.invalidResponse, .missingSession] {
            let f = RestoreOwnershipFixture()
            var operations = f.operations()
            operations.login = { _, _ in f.loginCalls += 1; throw error }
            await f.store.restoreDSMConnection(using: f.connection, operations: operations)
            XCTAssertEqual(f.loginCalls, 1)
            XCTAssertEqual(f.fallbackCalls, 0)
            XCTAssertEqual(f.store.connectionRecoveryState, .failed)
            XCTAssertNil(f.connection.dsmSession)
            XCTAssertTrue(f.savedCredentials.isEmpty)
        }
    }

    @MainActor
    func testTimedOutRestoreShowsRecoveryFailureWithoutLANScanOrReauthentication() async {
        let f = RestoreOwnershipFixture()
        var operations = f.operations()
        operations.login = { _, _ in f.loginCalls += 1; throw URLError(.timedOut) }
        await f.store.restoreDSMConnection(using: f.connection, operations: operations)
        XCTAssertEqual(f.loginCalls, 1)
        XCTAssertEqual(f.fallbackCalls, 0)
        XCTAssertEqual(f.store.connectionRecoveryState, .failed)
        XCTAssertFalse(f.store.isRestoringConnection)
        XCTAssertFalse(f.store.isRefreshing)
        XCTAssertNil(f.connection.dsmSession)
        XCTAssertTrue(f.savedCredentials.isEmpty)
    }

    @MainActor
    func testRetryOfFailedRestorePublishesRestoringThenConnectedState() async {
        let f = RestoreOwnershipFixture()
        var failed = f.operations()
        failed.login = { _, _ in throw URLError(.timedOut) }
        await f.store.restoreDSMConnection(using: f.connection, operations: failed)
        let gate = RestoreStageGate<DSMLoginResult>()
        var retry = f.operations()
        retry.login = { _, _ in try await gate.load() }
        let task = Task { await f.store.restoreDSMConnection(using: f.connection, operations: retry) }
        await fulfillment(of: [gate.entered], timeout: 2)
        XCTAssertEqual(f.store.connectionRecoveryState, .restoring)
        XCTAssertTrue(f.store.isRestoringConnection)
        gate.finish(.success(f.result()))
        await task.value
        XCTAssertEqual(f.store.connectionRecoveryState, .idle)
        XCTAssertTrue(f.connection.isConnected)
        XCTAssertFalse(f.store.isRestoringConnection)
    }

    @MainActor
    func testForegroundAlreadyCancelledDoesNotConsumeCooldownOrStartIO() async {
        let f = ForegroundOwnershipFixture()
        f.connect()
        let sourceID = f.store.folderSourceID
        let task = Task { await f.store.refreshForForeground(using: f.connection, operations: f.operations()) }
        task.cancel()
        await task.value
        XCTAssertEqual(f.reachabilityCalls, 0)
        XCTAssertEqual(f.snapshotCalls, 0)
        XCTAssertEqual(f.store.folderSourceID, sourceID)
        XCTAssertFalse(f.store.isForegroundRefreshing)
        await f.store.refreshForForeground(using: f.connection, operations: f.operations())
        XCTAssertEqual(f.snapshotCalls, 1, "cancelled entry must not consume foreground cooldown")
        XCTAssertEqual(f.store.files.first?.name, "current.mkv")
    }

    @MainActor
    func testForegroundDirectRefreshAlreadyCancelledCannotClaimSource() async {
        let f = ForegroundOwnershipFixture(), sourceID = f.store.folderSourceID
        let task = Task { await f.store.refreshDSM(session: f.session(), useAgent: false, operations: f.operations()) }
        task.cancel()
        let result = await task.value
        XCTAssertFalse(result)
        XCTAssertEqual(f.reachabilityCalls, 0)
        XCTAssertEqual(f.snapshotCalls, 0)
        XCTAssertEqual(f.store.folderSourceID, sourceID)
        XCTAssertEqual(f.store.sourceKind, .mock)
        XCTAssertFalse(f.store.isRefreshing)
    }

    @MainActor
    func testForegroundOldReachabilityCleanupKeepsNewForegroundFlags() async {
        let f = ForegroundOwnershipFixture(), oldGate = RestoreStageGate<Bool>(), newGate = RestoreStageGate<AppDataProviding>()
        f.connect()
        var old = f.operations(); old.isReachable = { _ in try! await oldGate.load() }
        let oldTask = Task { await f.store.refreshForForeground(using: f.connection, operations: old) }
        await fulfillment(of: [oldGate.entered], timeout: 2)
        f.store.clearConnectionData(); f.connect(); f.now = f.now.addingTimeInterval(3600)
        let newSourceID = f.store.folderSourceID
        var current = f.operations(); current.loadRefreshSnapshot = { _ in try! await newGate.load() }
        let newTask = Task { await f.store.refreshForForeground(using: f.connection, operations: current) }
        await fulfillment(of: [newGate.entered], timeout: 2)
        oldGate.finish(.success(false)); await oldTask.value
        XCTAssertTrue(f.store.isForegroundRefreshing)
        XCTAssertTrue(f.store.isRefreshing)
        XCTAssertTrue(f.store.isDSMReachable)
        XCTAssertEqual(f.store.folderSourceID, newSourceID)
        newGate.finish(.success(f.snapshot("new.mkv"))); await newTask.value
        XCTAssertEqual(f.store.files.first?.name, "new.mkv")
        XCTAssertFalse(f.store.isForegroundRefreshing)
        XCTAssertFalse(f.store.isRefreshing)
    }

    @MainActor
    func testForegroundOldSnapshotWithReusedSIDCannotPublishNewLoginInventory() async {
        let f = ForegroundOwnershipFixture(), gate = RestoreStageGate<AppDataProviding>()
        let oldSession = f.connect()
        var old = f.operations(); old.loadRefreshSnapshot = { _ in try! await gate.load() }
        let task = Task { await f.store.refreshForForeground(using: f.connection, operations: old) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let current = f.connect()
        XCTAssertEqual(oldSession.sid, current.sid)
        XCTAssertNotEqual(oldSession.authenticationGeneration, current.authenticationGeneration)
        let sourceID = f.store.folderSourceID
        gate.finish(.success(f.snapshot("old.mkv"))); await task.value
        XCTAssertEqual(f.store.folderSourceID, sourceID)
        XCTAssertNotEqual(f.store.files.first?.name, "old.mkv")
        XCTAssertFalse(f.store.folderSnapshotMatchesSource)
        XCTAssertEqual(f.connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        XCTAssertFalse(f.store.isForegroundRefreshing)
    }

    @MainActor
    func testForegroundCancelledReachabilityFailureCannotMarkCurrentOffline() async {
        let f = ForegroundOwnershipFixture(), gate = RestoreStageGate<Bool>()
        f.connect()
        var operations = f.operations(); operations.isReachable = { _ in try! await gate.load() }
        let task = Task { await f.store.refreshForForeground(using: f.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        task.cancel(); gate.finish(.success(false)); await task.value
        XCTAssertTrue(f.store.isDSMReachable)
        XCTAssertEqual(f.snapshotCalls, 0)
        XCTAssertFalse(f.store.isRefreshing)
        XCTAssertFalse(f.store.isForegroundRefreshing)
    }

    @MainActor
    func testForegroundCancelledSnapshotCannotPublishOrMarkSnapshotCurrent() async {
        let f = ForegroundOwnershipFixture(), gate = RestoreStageGate<AppDataProviding>()
        f.connect()
        var operations = f.operations(); operations.loadRefreshSnapshot = { _ in try! await gate.load() }
        let task = Task { await f.store.refreshForForeground(using: f.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        task.cancel(); gate.finish(.success(f.snapshot("cancelled.mkv"))); await task.value
        XCTAssertNotEqual(f.store.files.first?.name, "cancelled.mkv")
        XCTAssertFalse(f.store.folderSnapshotMatchesSource)
        XCTAssertFalse(f.store.isRefreshing)
        XCTAssertFalse(f.store.isForegroundRefreshing)
    }

    @MainActor
    func testForegroundAcceptedSnapshotHonorsCooldownAndReleasesFlags() async {
        let f = ForegroundOwnershipFixture(); f.connect()
        await f.store.refreshForForeground(using: f.connection, operations: f.operations())
        XCTAssertEqual(f.store.files.first?.name, "current.mkv")
        XCTAssertTrue(f.store.folderSnapshotMatchesSource)
        XCTAssertFalse(f.store.isForegroundRefreshing)
        XCTAssertFalse(f.store.isRefreshing)
        f.now = f.now.addingTimeInterval(1)
        await f.store.refreshForForeground(using: f.connection, operations: f.operations())
        XCTAssertEqual(f.reachabilityCalls, 1)
        XCTAssertEqual(f.snapshotCalls, 1)
    }

    @MainActor
    func testForegroundRestoreOldCleanupKeepsNewConnectedForegroundWork() async {
        let f = ForegroundOwnershipFixture(), oldGate = RestoreStageGate<DSMLoginResult>(), newGate = RestoreStageGate<AppDataProviding>()
        var old = f.operations(); old.login = { _, _ in try await oldGate.load() }
        let task = Task { await f.store.refreshForForeground(using: f.connection, operations: old) }
        await fulfillment(of: [oldGate.entered], timeout: 2)
        f.store.clearConnectionData(); let current = f.connect(); f.now = f.now.addingTimeInterval(3600)
        var latest = f.operations(); latest.loadRefreshSnapshot = { _ in try! await newGate.load() }
        let newTask = Task { await f.store.refreshForForeground(using: f.connection, operations: latest) }
        await fulfillment(of: [newGate.entered], timeout: 2)
        let obsolete = f.session(sid: "obsolete-main")
        oldGate.finish(.success(DSMLoginResult(client: DSMClient(baseURL: obsolete.baseURL), session: obsolete)))
        await task.value
        XCTAssertTrue(f.store.isRefreshing)
        XCTAssertTrue(f.store.isForegroundRefreshing)
        XCTAssertFalse(f.store.isRestoringConnection)
        XCTAssertEqual(f.connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        XCTAssertEqual(f.savedCredentials.count, 0)
        XCTAssertEqual(f.logoutSessions.count, 1)
        newGate.finish(.success(f.snapshot("new.mkv"))); await newTask.value
        XCTAssertEqual(f.store.files.first?.name, "new.mkv")
        XCTAssertFalse(f.store.isForegroundRefreshing)
    }

    @MainActor
    func testSignOutSuspendedMainLogoutProtectsReusedNewFileSID() async {
        await checkSignOutDuringNewLogin(reusedSIDRole: "file", expectFileLogout: false)
    }

    @MainActor
    func testSignOutSuspendedMainLogoutProtectsFileSIDReusedAsNewMain() async {
        await checkSignOutDuringNewLogin(reusedSIDRole: "main", expectFileLogout: false)
    }

    @MainActor
    func testSignOutFailedMainLogoutStillProtectsReusedNewFileSID() async {
        await checkSignOutDuringNewLogin(reusedSIDRole: "file", expectFileLogout: false, mainFails: true)
    }

    @MainActor
    func testSignOutCanReleaseUnusedOldFileSIDWithoutClearingNewConnection() async {
        await checkSignOutDuringNewLogin(reusedSIDRole: nil, expectFileLogout: true)
    }

    @MainActor
    func testSignOutSameSIDOnSeparateAuthorityDoesNotSuppressOldCleanup() async {
        await checkSignOutDuringNewLogin(reusedSIDRole: "file", expectFileLogout: true, differentAuthority: true)
    }

    @MainActor
    private func checkSignOutDuringNewLogin(reusedSIDRole: String?, expectFileLogout: Bool,
                                           mainFails: Bool = false, differentAuthority: Bool = false) async {
        let http = DeferredLogoutFixture(mainFails: mainFails)
        let connection = NASConnectionStore(), device = MockAppDataProvider().device
        let old = DSMSession(baseURL: http.baseURL, sid: "old-main", fileStationSID: "old-file",
            account: "fixture-account", allowsSelfSignedCertificates: false, deviceID: nil)
        connection.connect(device: device, session: old)
        // Only fake HTTP and the test simulator's empty credential store are involved.
        let task = Task { await connection.signOut(client: http.client) }
        await fulfillment(of: [http.mainEntered], timeout: 2)
        XCTAssertNil(connection.dsmSession)
        XCTAssertFalse(connection.isConnected)
        let baseURL = differentAuthority ? URL(string: "https://separate.example.test")! : http.baseURL
        let current = DSMSession(baseURL: baseURL,
            sid: reusedSIDRole == "main" ? "old-file" : "new-main",
            fileStationSID: reusedSIDRole == "file" ? "old-file" : "new-file",
            account: "fixture-new-account", allowsSelfSignedCertificates: false, deviceID: nil)
        let operationID = connection.beginDSMConnectionAttempt()
        connection.connect(device: device, session: current)
        http.releaseMain()
        await task.value
        XCTAssertEqual(http.logoutTargets["Nastart"], "old-main")
        XCTAssertEqual(http.logoutTargets["FileStation"], expectFileLogout ? "old-file" : nil)
        XCTAssertEqual(connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        XCTAssertEqual(connection.dsmSession?.fileStationSID, current.fileStationSID)
        XCTAssertTrue(connection.isConnected)
        XCTAssertTrue(connection.ownsDSMConnectionAttempt(operationID))
    }

    @MainActor
    func testRestoreSnapshotInvalidatedByCacheClearCannotSaveOrRepublish() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<AppDataProviding>()
        var operations = fixture.operations()
        operations.loadSnapshot = { _, _ in try! await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        fixture.store.clearCachedSnapshot()
        let sourceID = fixture.store.folderSourceID
        gate.finish(.success(MockAppDataProvider()))
        await task.value
        XCTAssertEqual(fixture.store.folderSourceID, sourceID)
        XCTAssertFalse(fixture.store.folderSnapshotMatchesSource)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
        XCTAssertEqual(fixture.store.lastRefreshSummaryKey, "data.refresh.cache_cleared")
    }

    @MainActor
    func testManualLoginIntentPreemptsRestoreBeforeItsLoginReturns() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<DSMLoginResult>()
        var operations = fixture.operations()
        operations.login = { _, _ in try await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let manualID = fixture.store.beginDSMConnectionAttempt(using: fixture.connection)
        XCTAssertFalse(fixture.store.isRestoringConnection)
        gate.finish(.success(fixture.result()))
        await task.value
        XCTAssertTrue(fixture.connection.ownsDSMConnectionAttempt(manualID))
        XCTAssertNil(fixture.connection.dsmSession)
        XCTAssertEqual(fixture.fileLoginCalls, 0)
        XCTAssertEqual(fixture.logoutSessions.count, 1)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
    }

    @MainActor
    func testRestoreCancelledFileLoginCannotPublishSourceOrStartSnapshot() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<DSMSession>()
        var operations = fixture.operations()
        var snapshotCalls = 0
        operations.attachFileStation = { _, _, _ in try! await gate.load() }
        operations.loadSnapshot = { _, _ in snapshotCalls += 1; return MockAppDataProvider() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let main = fixture.connection.dsmSession!, sourceID = fixture.store.folderSourceID
        task.cancel()
        gate.finish(.success(main.attachingFileStationSession(fixture.session(sid: "late-file"))))
        await task.value
        XCTAssertEqual(fixture.store.folderSourceID, sourceID)
        XCTAssertNil(fixture.connection.dsmSession?.fileStationSID)
        XCTAssertEqual(snapshotCalls, 0)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
        XCTAssertEqual(fixture.logoutSessions.last?.fileStationSID, "late-file")
        XCTAssertNotEqual(fixture.store.lastRefreshSummaryKey, "data.refresh.restore_failed")
    }

    @MainActor
    func testRestorePublishesFileSessionWhileLANDiscoveryIsStillPending() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<URL?>()
        let result = fixture.result()
        let full = result.session.attachingFileStationSession(fixture.session(sid: "ready-file"))
        var operations = fixture.operations()
        var snapshotCalls = 0
        operations.login = { _, _ in result }
        operations.discoverLAN = { _ in try! await gate.load() }
        operations.attachFileStation = { _, _, _ in full }
        operations.loadSnapshot = { _, _ in snapshotCalls += 1; return MockAppDataProvider() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        XCTAssertEqual(fixture.connection.dsmSession?.fileStationGeneration, full.fileStationGeneration)
        XCTAssertFalse(fixture.store.folderSnapshotMatchesSource)
        XCTAssertEqual(snapshotCalls, 0)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
        let fileSourceID = fixture.store.folderSourceID
        gate.finish(.success(nil))
        await task.value
        XCTAssertEqual(fixture.store.folderSourceID, fileSourceID)
        XCTAssertTrue(fixture.store.folderSnapshotMatchesSource)
        XCTAssertEqual(snapshotCalls, 1)
        XCTAssertEqual(fixture.savedCredentials.count, 1)
    }

    @MainActor
    func testManualTailLateLANDiscoveryCannotPublishToNewLogin() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<URL?>()
        let id = fixture.store.beginDSMConnectionAttempt(using: fixture.connection), result = fixture.result()
        fixture.store.activateDSMSession(session: result.session, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: result.session)
        var operations = fixture.operations()
        operations.discoverLAN = { _ in try! await gate.load() }
        let task = Task { try? await fixture.store.finishDSMConnection(result, credential: fixture.credential,
            operationID: id, using: fixture.connection, useAgent: false, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let current = fixture.session()
        fixture.store.activateDSMSession(session: current, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: current)
        let sourceID = fixture.store.folderSourceID
        gate.finish(.success(URL(string: "https://192.0.2.5")))
        await task.value
        XCTAssertEqual(fixture.connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        XCTAssertEqual(fixture.store.folderSourceID, sourceID)
        XCTAssertNil(fixture.connection.dsmSession?.endpoints.lanAddress)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
    }

    @MainActor
    func testManualTailSnapshotCannotOverwriteNewLoginWithSameSID() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<AppDataProviding>()
        let id = fixture.store.beginDSMConnectionAttempt(using: fixture.connection), result = fixture.result()
        fixture.store.activateDSMSession(session: result.session, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: result.session)
        var operations = fixture.operations()
        operations.loadSnapshot = { _, _ in try! await gate.load() }
        let task = Task { try? await fixture.store.finishDSMConnection(result, credential: fixture.credential,
            operationID: id, using: fixture.connection, useAgent: false, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let current = fixture.session()
        _ = fixture.store.beginDSMConnectionAttempt(using: fixture.connection)
        fixture.store.activateDSMSession(session: current, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: current)
        let sourceID = fixture.store.folderSourceID
        gate.finish(.success(MockAppDataProvider()))
        await task.value
        XCTAssertEqual(fixture.connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        XCTAssertEqual(fixture.store.folderSourceID, sourceID)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
    }

    @MainActor
    func testManualTailPublishesFileSourceBeforeSnapshotWithoutSavingPassword() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<AppDataProviding>()
        let id = fixture.store.beginDSMConnectionAttempt(using: fixture.connection), result = fixture.result()
        fixture.store.activateDSMSession(session: result.session, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: result.session)
        var operations = fixture.operations()
        let full = result.session.attachingFileStationSession(fixture.session(sid: "ready-file"))
        operations.attachFileStation = { _, _, code in XCTAssertEqual(code, "fixture-otp"); return full }
        operations.loadSnapshot = { _, _ in try! await gate.load() }
        let task = Task { try? await fixture.store.finishDSMConnection(result, credential: fixture.credential,
            operationID: id, using: fixture.connection, useAgent: false, saveCredential: false,
            oneTimeCode: "fixture-otp", operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        XCTAssertEqual(fixture.connection.dsmSession?.fileStationGeneration, full.fileStationGeneration)
        XCTAssertFalse(fixture.store.folderSnapshotMatchesSource)
        gate.finish(.success(MockAppDataProvider()))
        await task.value
        XCTAssertTrue(fixture.store.folderSnapshotMatchesSource)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
    }

    @MainActor
    func testManualTailAlreadyCancelledCannotBeginOptionalWork() async {
        let fixture = RestoreOwnershipFixture(), result = fixture.result()
        let id = fixture.store.beginDSMConnectionAttempt(using: fixture.connection)
        fixture.store.activateDSMSession(session: result.session, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: result.session)
        let task = Task { try? await fixture.store.finishDSMConnection(result, credential: fixture.credential,
            operationID: id, using: fixture.connection, useAgent: false, operations: fixture.operations()) }
        task.cancel()
        await task.value
        XCTAssertEqual(fixture.fileLoginCalls, 0)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
    }

    @MainActor
    func testRestoreCurrentCredentialWriteFailureRemainsVisibleAndDoesNotPublishSnapshot() async {
        let fixture = RestoreOwnershipFixture()
        var operations = fixture.operations()
        operations.saveCredential = { _ in throw URLError(.cannotWriteToFile) }
        await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations)
        XCTAssertEqual(fixture.store.lastRefreshSummaryKey, "data.refresh.restore_failed")
        XCTAssertFalse(fixture.store.isDSMReachable)
        XCTAssertFalse(fixture.store.folderSnapshotMatchesSource)
        XCTAssertFalse(fixture.store.isRefreshing)
        XCTAssertFalse(fixture.store.isRestoringConnection)
    }

    @MainActor
    func testLogoutProtectsReusedCurrentMainSIDButReleasesUnpublishedFileSID() async throws {
        let fixture = AuthenticationAPIFixture(), client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        let main = try await client.login(account: "fixture-account", password: "fixture-password")
        let full = await client.addingFileStationSession(to: main, account: "fixture-account", password: "fixture-password")
        let current = try await client.login(account: "fixture-account", password: "fixture-password")
        XCTAssertNotEqual(main.authenticationGeneration, current.authenticationGeneration)
        XCTAssertEqual(main.sid, current.sid)
        await client.logout(session: full, protectingCurrentSession: { current })
        XCTAssertEqual(fixture.logoutTargets, ["FileStation": "fixture-file"])
    }

    @MainActor
    func testLogoutRechecksCurrentIdentityBeforeSecondRole() async throws {
        let fixture = AuthenticationAPIFixture(), client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        let main = try await client.login(account: "fixture-account", password: "fixture-password")
        let full = await client.addingFileStationSession(to: main, account: "fixture-account", password: "fixture-password")
        var reads = 0
        await client.logout(session: full, protectingCurrentSession: {
            reads += 1
            return reads == 1 ? nil : full
        })
        XCTAssertEqual(reads, 2)
        XCTAssertEqual(fixture.logoutTargets, ["Nastart": "fixture-main"])
    }

    @MainActor
    func testLogoutIdentityPolicySeparatesAuthoritiesAndProtectsEitherCurrentRole() {
        let fixture = RestoreOwnershipFixture(), old = fixture.session()
        XCTAssertFalse(DSMClient.mayLogout(sid: old.sid, session: old, current: fixture.session()))
        XCTAssertTrue(DSMClient.mayLogout(sid: "unused", session: old, current: fixture.session()))
        let other = DSMSession(baseURL: URL(string: "https://other.example.test")!, sid: old.sid,
            fileStationSID: nil, account: "other", allowsSelfSignedCertificates: false, deviceID: nil)
        XCTAssertTrue(DSMClient.mayLogout(sid: old.sid, session: old, current: other))
        let current = fixture.session(sid: "new-main").attachingFileStationSession(old)
        XCTAssertFalse(DSMClient.mayLogout(sid: old.sid, session: old, current: current))
    }

    @MainActor
    func testOldConnectionCancellationCannotInvalidateNewAttempt() {
        let connection = NASConnectionStore(), old = connection.beginDSMConnectionAttempt()
        let current = connection.beginDSMConnectionAttempt()
        connection.cancelDSMConnectionAttempt(ownedBy: old)
        XCTAssertTrue(connection.ownsDSMConnectionAttempt(current))
        XCTAssertFalse(connection.ownsDSMConnectionAttempt(old))
        connection.cancelDSMConnectionAttempt(ownedBy: current)
        XCTAssertFalse(connection.ownsDSMConnectionAttempt(current))
    }

    @MainActor
    func testSignOutIntentInvalidatesPendingRestoreBeforeLateLoginReturns() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<DSMLoginResult>()
        var operations = fixture.operations()
        operations.login = { _, _ in try await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        fixture.store.clearConnectionData()
        // This simulator-only fixture has no stored credential or admitted server session.
        await fixture.connection.signOut()
        gate.finish(.success(fixture.result()))
        await task.value
        XCTAssertNil(fixture.connection.dsmSession)
        XCTAssertFalse(fixture.connection.isConnected)
        XCTAssertFalse(fixture.store.isDSMReachable)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
        XCTAssertEqual(fixture.fileLoginCalls, 0)
    }

    @MainActor
    func testRestoreCancelledBeforeStartDoesNotAuthenticate() async {
        let fixture = RestoreOwnershipFixture()
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: fixture.operations()) }
        task.cancel()
        await task.value
        XCTAssertEqual(fixture.loginCalls, 0)
        XCTAssertNil(fixture.connection.dsmSession)
    }

    @MainActor
    func testRestoreCancelledLoginCannotActivateOrStartFileLogin() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<DSMLoginResult>()
        var operations = fixture.operations()
        operations.login = { _, _ in try await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        task.cancel()
        gate.finish(.success(fixture.result()))
        await task.value
        XCTAssertNil(fixture.connection.dsmSession)
        XCTAssertFalse(fixture.store.isDSMReachable)
        XCTAssertEqual(fixture.fileLoginCalls, 0)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
        XCTAssertNotEqual(fixture.store.lastRefreshSummaryKey, "data.refresh.restore_failed")
    }

    @MainActor
    func testRestoreLateLoginCannotReplaceManualSession() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<DSMLoginResult>()
        var operations = fixture.operations()
        operations.login = { _, _ in try await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let current = fixture.session()
        fixture.store.activateDSMSession(session: current, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: current)
        gate.finish(.success(fixture.result()))
        await task.value
        XCTAssertEqual(fixture.connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        XCTAssertTrue(fixture.store.isDSMReachable)
        XCTAssertEqual(fixture.fileLoginCalls, 0)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
    }

    @MainActor
    func testRestoreLateSnapshotWithReusedSIDCannotSaveOrPublishOldLogin() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<AppDataProviding>()
        var operations = fixture.operations()
        operations.loadSnapshot = { _, _ in try! await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let old = fixture.connection.dsmSession!, current = fixture.session()
        XCTAssertEqual(old.sid, current.sid)
        XCTAssertNotEqual(old.authenticationGeneration, current.authenticationGeneration)
        fixture.store.activateDSMSession(session: current, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: current)
        let sourceID = fixture.store.folderSourceID
        gate.finish(.success(MockAppDataProvider()))
        await task.value
        XCTAssertEqual(fixture.connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        XCTAssertEqual(fixture.store.folderSourceID, sourceID)
        XCTAssertFalse(fixture.store.folderSnapshotMatchesSource)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
    }

    @MainActor
    func testRestoreCancelledSnapshotCannotSaveOrPublishInventory() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<AppDataProviding>()
        var operations = fixture.operations()
        operations.loadSnapshot = { _, _ in try! await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let sourceID = fixture.store.folderSourceID
        task.cancel()
        gate.finish(.success(MockAppDataProvider()))
        await task.value
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
        XCTAssertEqual(fixture.store.folderSourceID, sourceID)
        XCTAssertFalse(fixture.store.folderSnapshotMatchesSource)
        XCTAssertNotEqual(fixture.store.lastRefreshSummaryKey, "data.refresh.restore_failed")
    }

    @MainActor
    func testRestoreOldFailureCannotMarkCurrentManualLoginFailed() async {
        let fixture = RestoreOwnershipFixture(), gate = RestoreStageGate<DSMLoginResult>()
        var operations = fixture.operations()
        operations.login = { _, _ in try await gate.load() }
        let task = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: operations) }
        await fulfillment(of: [gate.entered], timeout: 2)
        let current = fixture.session()
        fixture.store.activateDSMSession(session: current, useAgent: false)
        fixture.connection.connect(device: fixture.store.device, session: current)
        let summary = fixture.store.lastRefreshSummaryKey
        gate.finish(.failure(URLError(.networkConnectionLost)))
        await task.value
        XCTAssertTrue(fixture.store.isDSMReachable)
        XCTAssertEqual(fixture.store.lastRefreshSummaryKey, summary)
        XCTAssertEqual(fixture.fallbackCalls, 0)
    }

    @MainActor
    func testRestoreOldCleanupCannotClearNewRestoreFlags() async {
        let fixture = RestoreOwnershipFixture(), oldGate = RestoreStageGate<AppDataProviding>(), newGate = RestoreStageGate<AppDataProviding>()
        var oldOperations = fixture.operations()
        oldOperations.loadSnapshot = { _, _ in try! await oldGate.load() }
        let oldTask = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: oldOperations) }
        await fulfillment(of: [oldGate.entered], timeout: 2)
        fixture.store.clearConnectionData()
        var newOperations = fixture.operations()
        newOperations.login = { _, _ in fixture.result(sid: "new-main") }
        newOperations.loadSnapshot = { _, _ in try! await newGate.load() }
        let newTask = Task { await fixture.store.restoreDSMConnection(using: fixture.connection, operations: newOperations) }
        await fulfillment(of: [newGate.entered], timeout: 2)
        oldGate.finish(.success(MockAppDataProvider()))
        await oldTask.value
        XCTAssertTrue(fixture.store.isRefreshing)
        XCTAssertTrue(fixture.store.isRestoringConnection)
        XCTAssertTrue(fixture.savedCredentials.isEmpty)
        newGate.finish(.success(MockAppDataProvider()))
        await newTask.value
        XCTAssertFalse(fixture.store.isRefreshing)
        XCTAssertFalse(fixture.store.isRestoringConnection)
        XCTAssertEqual(fixture.savedCredentials.count, 1)
        XCTAssertEqual(fixture.connection.dsmSession?.sid, "new-main")
    }

    @MainActor
    func testFolderViewAlreadyCancelledTaskCannotClaimCurrentRequest() async {
        let loader = FolderBrowserLoader(), gate = FolderLoadGate(), sourceID = UUID()
        let current = Task { await loader.load(sourceID: sourceID, isConnected: { true }) { try await gate.load() } }
        await fulfillment(of: [gate.entered], timeout: 2)
        var called = false
        let cancelled = Task {
            await loader.load(sourceID: sourceID, forceRefresh: true, isConnected: { true }) {
                called = true
                return [self.file("cancelled.mkv")]
            }
        }
        cancelled.cancel()
        await cancelled.value
        XCTAssertFalse(called)
        XCTAssertTrue(loader.isLoading)
        gate.finish(.success([file("current.mkv")]))
        await current.value
        XCTAssertEqual(loader.items.first?.name, "current.mkv")
        XCTAssertNil(loader.errorKey)
    }

    @MainActor
    func testFolderViewOldSuccessCannotOverwriteNewSource() async {
        let loader = FolderBrowserLoader(), old = FolderLoadGate()
        let first = Task { await loader.load(sourceID: UUID(), isConnected: { true }) { try await old.load() } }
        await fulfillment(of: [old.entered], timeout: 2)
        await loader.load(sourceID: UUID(), isConnected: { true }) { [self.file("current.mkv")] }
        old.finish(.success([file("old.mkv")]))
        await first.value
        XCTAssertEqual(loader.items.first?.name, "current.mkv")
        XCTAssertNil(loader.errorKey)
        XCTAssertFalse(loader.isLoading)
    }

    @MainActor
    func testFolderViewOld119CannotStopNewSourceLoading() async {
        let loader = FolderBrowserLoader(), old = FolderLoadGate(), current = FolderLoadGate()
        let first = Task { await loader.load(sourceID: UUID(), isConnected: { true }) { try await old.load() } }
        await fulfillment(of: [old.entered], timeout: 2)
        let second = Task { await loader.load(sourceID: UUID(), isConnected: { true }) { try await current.load() } }
        await fulfillment(of: [current.entered], timeout: 2)
        old.finish(.failure(DSMClientError.apiFailed(code: 119)))
        await first.value
        XCTAssertTrue(loader.isLoading)
        XCTAssertNil(loader.errorKey)
        XCTAssertTrue(loader.items.isEmpty)
        current.finish(.success([file("current.mkv")]))
        await second.value
        XCTAssertTrue(loader.didLoad)
        XCTAssertFalse(loader.isLoading)
    }

    @MainActor
    func testFolderViewTaskCancellationRejectsLateSuccessWithoutError() async {
        let loader = FolderBrowserLoader(), gate = FolderLoadGate(), sourceID = UUID()
        let task = Task { await loader.load(sourceID: sourceID, isConnected: { true }) { try await gate.load() } }
        await fulfillment(of: [gate.entered], timeout: 2)
        task.cancel()
        gate.finish(.success([file("cancelled.mkv")]))
        await task.value
        XCTAssertFalse(loader.didLoad)
        XCTAssertFalse(loader.isLoading)
        XCTAssertTrue(loader.items.isEmpty)
        XCTAssertNil(loader.errorKey)
        XCTAssertTrue(loader.needsRetry)
        await loader.load(sourceID: sourceID, isConnected: { true }) { [self.file("retry.mkv")] }
        XCTAssertEqual(loader.items.first?.name, "retry.mkv")
        XCTAssertFalse(loader.needsRetry)
    }

    @MainActor
    func testFolderViewLeavingAndReopeningRejectsOldFailure() async {
        let loader = FolderBrowserLoader(), gate = FolderLoadGate(), sourceID = UUID()
        let task = Task { await loader.load(sourceID: sourceID, isConnected: { true }) { try await gate.load() } }
        await fulfillment(of: [gate.entered], timeout: 2)
        loader.invalidate()
        await loader.load(sourceID: sourceID, isConnected: { true }) { [self.file("reopened.mkv")] }
        gate.finish(.failure(URLError(.networkConnectionLost)))
        await task.value
        XCTAssertEqual(loader.items.first?.name, "reopened.mkv")
        XCTAssertNil(loader.errorKey)
        XCTAssertFalse(loader.isLoading)
    }

    @MainActor
    func testFolderViewSameSourceOverlappingRefreshKeepsNewestRequest() async {
        let loader = FolderBrowserLoader(), gate = FolderLoadGate(), sourceID = UUID()
        let first = Task { await loader.load(sourceID: sourceID, isConnected: { true }) { try await gate.load() } }
        await fulfillment(of: [gate.entered], timeout: 2)
        await loader.load(sourceID: sourceID, forceRefresh: true, isConnected: { true }) { [self.file("refreshed.mkv")] }
        gate.finish(.success([file("old.mkv")]))
        await first.value
        XCTAssertEqual(loader.items.first?.name, "refreshed.mkv")
        XCTAssertNil(loader.errorKey)
    }

    @MainActor
    func testFolderViewCurrent119ClearsItemsAndRequiresExplicitRetry() async {
        let loader = FolderBrowserLoader(), sourceID = UUID()
        await loader.load(sourceID: sourceID, isConnected: { true }) { [self.file("cached.mkv")] }
        var calls = 0
        await loader.load(sourceID: sourceID, forceRefresh: true, isConnected: { true }) {
            calls += 1
            throw DSMClientError.apiFailed(code: 119)
        }
        XCTAssertEqual(calls, 1)
        XCTAssertTrue(loader.items.isEmpty)
        XCTAssertFalse(loader.didLoad)
        XCTAssertEqual(loader.errorKey, "devices.files.folder_load_failed")
        XCTAssertFalse(loader.isLoading)
        await loader.load(sourceID: sourceID, forceRefresh: true, isConnected: { true }) { [self.file("retry.mkv")] }
        XCTAssertEqual(loader.items.first?.name, "retry.mkv")
        XCTAssertNil(loader.errorKey)
    }

    @MainActor
    func testFolderViewEmptyDisconnectedAndCancellationHaveDifferentStates() async {
        let loader = FolderBrowserLoader()
        await loader.load(sourceID: UUID(), isConnected: { false }) { [] }
        XCTAssertEqual(loader.errorKey, "devices.files.dsm_disconnected")
        await loader.load(sourceID: UUID(), isConnected: { true }) { throw CancellationError() }
        XCTAssertNil(loader.errorKey)
        XCTAssertTrue(loader.needsRetry)
        XCTAssertFalse(loader.didLoad)
    }

    @MainActor
    func testFolderSourcePublishesFileSessionBeforeInventorySnapshot() {
        let store = AppDataStore(provider: MockAppDataProvider()), connection = NASConnectionStore()
        let main = folderSession(fileStationSID: nil)
        store.activateDSMSession(session: main, useAgent: false)
        connection.connect(device: store.device, session: main)
        let mainSource = store.folderSourceID
        let full = main.attachingFileStationSession(folderSession(sid: "new-file"))
        XCTAssertTrue(store.publishFolderSession(full, useAgent: false, using: connection))
        XCTAssertNotEqual(store.folderSourceID, mainSource)
        XCTAssertEqual(connection.dsmSession?.fileStationGeneration, full.fileStationGeneration)
        XCTAssertFalse(store.folderSnapshotMatchesSource, "Persisted/previous inventory is not a snapshot from this login")
        let fullSource = store.folderSourceID
        XCTAssertTrue(store.publishFolderSession(full, useAgent: false, using: connection))
        XCTAssertEqual(store.folderSourceID, fullSource, "Same session must not restart directory loading")
    }

    @MainActor
    func testFolderSourceRejectsOldLoginEvenWhenServerSIDIsReused() {
        let store = AppDataStore(provider: MockAppDataProvider()), connection = NASConnectionStore()
        let old = folderSession(fileStationSID: nil), current = folderSession(fileStationSID: nil)
        XCTAssertEqual(old.sid, current.sid)
        store.activateDSMSession(session: current, useAgent: false)
        connection.connect(device: store.device, session: current)
        let sourceID = store.folderSourceID
        XCTAssertFalse(store.publishFolderSession(old.attachingFileStationSession(folderSession()), useAgent: false, using: connection))
        XCTAssertEqual(store.folderSourceID, sourceID)
        XCTAssertEqual(connection.dsmSession?.authenticationGeneration, current.authenticationGeneration)
        // Independently reject a stale data source even if the connection matches.
        connection.connect(device: store.device, session: old)
        XCTAssertFalse(store.publishFolderSession(old, useAgent: false, using: connection))
        XCTAssertEqual(store.folderSourceID, sourceID)
    }


    func testSuccessfulLoginsGetDistinctLocalIdentitiesEvenIfServerReusesSID() async throws {
        let fixture = AuthenticationAPIFixture()
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        let first = try await client.login(account: "fixture-account", password: "fixture-password")
        let second = try await client.login(account: "fixture-account", password: "fixture-password")
        XCTAssertEqual(first.sid, second.sid)
        XCTAssertNotEqual(first.authenticationGeneration, second.authenticationGeneration)
        XCTAssertNil(first.fileStationGeneration)
        XCTAssertNil(second.fileStationGeneration)
    }

    func testFileStationAttachmentAndLogoutRetainTheirActualLoginIdentities() async throws {
        let fixture = AuthenticationAPIFixture()
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        let main = try await client.login(account: "fixture-account", password: "fixture-password")
        let file = try await client.login(account: "fixture-account", password: "fixture-password", sessionName: "FileStation")
        let combined = main.attachingFileStationSession(file)
        XCTAssertEqual(combined.authenticationGeneration, main.authenticationGeneration)
        XCTAssertEqual(combined.fileStationGeneration, file.authenticationGeneration)
        XCTAssertEqual(combined.sid, main.sid)
        XCTAssertEqual(combined.fileStationSID, file.sid)
        let fields = DSMFolderDiagnosticContext(origin: .browserFolder, session: combined).fields(attempt: 1)
        XCTAssertEqual(fields["requestAuthenticationGeneration"], file.authenticationGeneration.uuidString)
        XCTAssertEqual(fields["authenticationGeneration"], main.authenticationGeneration.uuidString)
        await client.logout(session: combined)
        XCTAssertEqual(fixture.logoutTargets, ["Nastart": main.sid, "FileStation": file.sid])
    }

    func testFailedOptionalFileStationLoginDoesNotInventAnAuthenticationIdentity() async throws {
        let fixture = AuthenticationAPIFixture(failFileStation: true)
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session, loginCooldown: DSMLoginCooldown(defaults: nil))
        let main = try await client.login(account: "fixture-account", password: "fixture-password")
        let combined = await client.addingFileStationSession(to: main, account: "fixture-account", password: "fixture-password")
        XCTAssertEqual(combined.authenticationGeneration, main.authenticationGeneration)
        XCTAssertNil(combined.fileStationSID)
        XCTAssertNil(combined.fileStationGeneration)
        let fields = DSMFolderDiagnosticContext(origin: .browserRoot, session: combined).fields(attempt: 1)
        XCTAssertEqual(fields["sessionRole"], "dsmFallback")
        XCTAssertEqual(fields["requestAuthenticationGeneration"], main.authenticationGeneration.uuidString)
    }

    func testEndpointCopiesAndOldRequestContextsKeepTheOriginalLoginIdentity() throws {
        let original = folderSession()
        let oldRequest = DSMFolderDiagnosticContext(origin: .snapshot, session: original)
        let copy = original.replacingConnection(endpoints: original.endpoints)
        XCTAssertEqual(copy.authenticationGeneration, original.authenticationGeneration)
        XCTAssertEqual(copy.fileStationGeneration, original.fileStationGeneration)
        XCTAssertEqual(copy.fileStationOpenURLs(path: "/video/example.mkv"), original.fileStationOpenURLs(path: "/video/example.mkv"))
        let replacement = folderSession(sid: "main", fileStationSID: "file")
        XCTAssertNotEqual(replacement.authenticationGeneration, original.authenticationGeneration)
        XCTAssertNotEqual(replacement.fileStationGeneration, original.fileStationGeneration)
        let oldFields = oldRequest.fields(attempt: 2)
        XCTAssertEqual(oldFields["requestAuthenticationGeneration"], original.fileStationGeneration?.uuidString)
        XCTAssertNotEqual(oldFields["requestAuthenticationGeneration"], replacement.fileStationGeneration?.uuidString)
        XCTAssertEqual(Set(copy.authenticationDiagnosticFields.keys), ["authenticationGeneration", "fileStationGeneration"])
        for value in copy.authenticationDiagnosticFields.values { XCTAssertNotNil(UUID(uuidString: value)) }
    }

    @MainActor
    func testDSM407StopsColdRestoreForegroundAndFolderRecovery() async throws {
        let fixture = AuthenticationAPIFixture(loginResponses: [#"{"success":false,"error":{"code":407}}"#],
                                               uniqueOrigin: true)
        let endpoints = DSMConnectionEndpoints(legacyBaseURL: fixture.baseURL)
        let credential = StoredNASCredential(baseURLString: fixture.baseURL.absoluteString,
            account: "fixture-account", password: "fixture-password", useAgent: false,
            allowsSelfSignedCertificates: false, endpoints: endpoints)
        var operations = DSMConnectionOperations()
        let gate = DSMLoginCooldown(defaults: nil)
        operations.loginCooldown = gate
        operations.loadCredential = { credential }
        operations.usesAgent = { false }
        operations.login = { _, endpoints in
            try await DSMClient.login(endpoints: endpoints, account: credential.account,
                                      password: credential.password, authenticationPath: .restore,
                                      urlSession: fixture.session, loginCooldown: gate)
        }
        let connection = NASConnectionStore()
        let first = AppDataStore()
        await first.restoreDSMConnection(using: connection, operations: operations)
        XCTAssertEqual(fixture.loginAttempts, 1)
        await first.refreshForForeground(using: connection, operations: operations)
        let reopened = AppDataStore()
        await reopened.restoreDSMConnection(using: connection, operations: operations)
        do {
            _ = try await reopened.loadFolderListing(path: "/video/[fixture]", using: connection,
                                                     operations: operations)
            XCTFail("Cooldown must appear as an error, rather than an empty folder")
        } catch {}
        XCTAssertEqual(fixture.loginAttempts, 1)
    }

    func testDSM407CooldownSurvivesNewGateAndBlocksHealthCheckAndManualRetry() async throws {
        let suite = "DSM407Fixture-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let fixture = AuthenticationAPIFixture(loginResponses: [#"{"success":false,"error":{"code":407}}"#])
        let time = Date()
        let gate = DSMLoginCooldown(defaults: defaults, now: { time })
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session, loginCooldown: gate)
        do {
            _ = try await client.login(account: "fixture", password: "fixture")
            XCTFail("Expected 407 cooldown")
        } catch DSMClientError.loginCoolingDown(_, .sourceBlocked) {}
        let restarted = DSMLoginCooldown(defaults: defaults, now: { time.addingTimeInterval(60) })
        let reopened = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session, loginCooldown: restarted)
        do {
            _ = try await reopened.login(account: "fixture", password: "fixture", manualRetry: true)
            XCTFail("Manual retry bypassed the cooldown")
        } catch DSMClientError.loginCoolingDown(_, .sourceBlocked) {}
        let target = ServiceHealthTarget(id: UUID(), url: fixture.baseURL, checksAuthenticationService: true)
        let health = await ServiceHealthProbe.probe(target, budget: restarted.budget) { _ in
            XCTFail("Health check must send zero requests during cooldown")
            throw URLError(.notConnectedToInternet)
        }
        XCTAssertEqual(health.status, .warning)
        XCTAssertEqual(restarted.budget.events.last?.path, .healthCheck)
        XCTAssertEqual(fixture.loginAttempts, 1)
        let afterExpiry = DSMLoginCooldown(defaults: defaults, now: { time.addingTimeInterval(301) })
        let eligible = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session, loginCooldown: afterExpiry)
        do {
            _ = try await eligible.login(account: "fixture", password: "fixture")
            XCTFail("Second rejection should increase the cooldown")
        } catch DSMClientError.loginCoolingDown(let deadline, .sourceBlocked) {
            XCTAssertEqual(deadline.timeIntervalSince(time), 901, accuracy: 0.01)
        }
        XCTAssertEqual(fixture.loginAttempts, 2)
    }

    @MainActor
    func testWebDAV401FromTwoPathsStopsColdDSMRestoreAfterRestart() async throws {
        let suite = "SharedAuthenticationFixture-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let time = Date()
        let budget = AuthenticationRequestBudget(defaults: defaults, now: { time })
        let scan = try await budget.acquire(.scan)
        let preload = try await budget.acquire(.preload)
        budget.complete(scan, rejection: .webDAVUnauthorized)
        budget.complete(preload, rejection: .webDAVUnauthorized)
        XCTAssertEqual(budget.cooldown?.failures, 2)
        XCTAssertEqual(budget.cooldown?.until, time.addingTimeInterval(300))
        let reopened = DSMLoginCooldown(defaults: defaults, now: { time.addingTimeInterval(1) })
        let fixture = AuthenticationAPIFixture(uniqueOrigin: true)
        let endpoints = DSMConnectionEndpoints(legacyBaseURL: fixture.baseURL)
        let credential = StoredNASCredential(baseURLString: fixture.baseURL.absoluteString,
            account: "fixture", password: "fixture", useAgent: false, allowsSelfSignedCertificates: false,
            endpoints: endpoints)
        var operations = DSMConnectionOperations()
        operations.loginCooldown = reopened
        operations.loadCredential = { credential }
        operations.usesAgent = { false }
        operations.login = { _, endpoints in
            try await DSMClient.login(endpoints: endpoints, account: credential.account, password: credential.password,
                authenticationPath: .restore, urlSession: fixture.session, loginCooldown: reopened)
        }
        let store = AppDataStore()
        await store.restoreDSMConnection(using: NASConnectionStore(), operations: operations)
        guard case .loginCoolingDown(_, .webDAVUnauthorized)? = store.connectionRecoveryRejection else {
            return XCTFail("Cold restore must surface the saved WebDAV cooldown")
        }
        XCTAssertEqual(fixture.loginAttempts, 0)
        XCTAssertEqual(reopened.budget.events.map(\.path), [.scan, .preload])
    }

    func testAuthenticationMessagesDistinguishSourceAccountSessionAndCredential() throws {
        let future = Date().addingTimeInterval(300)
        let reasons: [AuthenticationRequestBudget.Rejection] = [.sourceBlocked, .accountProtection, .sessionExpired, .credentials]
        let descriptions = try reasons.map {
            try XCTUnwrap(DSMClientError.loginCoolingDown(until: future, reason: $0).errorDescription)
        }
        XCTAssertEqual(Set(descriptions).count, reasons.count)
        XCTAssertTrue(descriptions[0].contains(NSLocalizedString("connect.error.login.blocked_ip", comment: "")))
        XCTAssertTrue(descriptions[1].contains(NSLocalizedString("connect.error.login.locked", comment: "")))
        XCTAssertTrue(descriptions[2].contains(NSLocalizedString("connect.error.login.session_expired", comment: "")))
        XCTAssertTrue(descriptions[3].contains(NSLocalizedString("connect.error.login.credentials", comment: "")))
    }

    func testBracketDirectoryCompatibilityProbesUseAtMostSixteenRequests() async throws {
        let fixture = FolderAPIFixture(codes: [nil], maximumVersion: 99)
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        let listing = try await client.listFolderListing(session: session, folderPath: "/video/[fixture]")
        XCTAssertTrue(listing.items.isEmpty)
        XCTAssertEqual(fixture.listAttempts, 16)
    }

    func testBracketDirectoryWireBudgetIncludesAtMostOneRetryPerGET() async throws {
        let fixture = FolderAPIFixture(codes: [nil], maximumVersion: 99, retriesEachGET: true)
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        let listing = try await client.listFolderListing(session: session, folderPath: "/video/[fixture]")
        XCTAssertTrue(listing.items.isEmpty)
        XCTAssertEqual(fixture.listAttempts, 24)
    }

    func testDirectoryPermissionFailureStopsBracketFallbacks() async throws {
        let fixture = FolderAPIFixture(codes: [407])
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        do {
            _ = try await client.listFolder(session: session, folderPath: "/video/[fixture]")
            XCTFail("Expected the permission error")
        } catch DSMClientError.apiFailed(let code) {
            XCTAssertEqual(code, 407)
        }
        XCTAssertEqual(fixture.listAttempts, 1)
    }

    func testDirectory119PreservesTheErrorAndStopsSameSIDFallbacks() async throws {
        for path in ["/", "/video"] {
            let fixture = FolderAPIFixture(codes: [119])
            let session = folderSession()
            let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
            do {
                _ = try await client.listFolder(session: session, folderPath: path)
                XCTFail("An invalid directory session must be surfaced")
            } catch DSMClientError.apiFailed(let code) {
                XCTAssertEqual(code, 119)
            }
            XCTAssertEqual(fixture.listAttempts, 1)
        }
    }

    func testDirectoryInconsistentEmptyResponsesSurfaceAnError() async throws {
        for payload in [#"{"files":[],"total":2}"#, #"{"files":[{}],"total":1}"#] {
            let fixture = FolderAPIFixture(codes: [nil], listingPayloads: [payload])
            let session = folderSession()
            let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
            do {
                _ = try await client.listFolder(session: session, folderPath: "/fixture/ordinary")
                XCTFail("An unusable response must reach the browser's retry state")
            } catch DSMClientError.invalidResponse {
                XCTAssertLessThanOrEqual(fixture.listAttempts, 4)
            }
        }
    }

    @MainActor
    func testDirectoryKeepsMixedEntriesAcrossShortPagesWhenTotalRemains() async throws {
        let fixture = FolderAPIFixture(codes: [nil], listingPayloads: [
            #"{"files":[{"name":"Nested","isdir":true},{"name":"Movie.mkv","isdir":false}],"total":3}"#,
            #"{"files":[{"name":"Fixture.Feature-2006.mp4","isdir":false}],"total":3}"#
        ])
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        let listing = try await client.listFolderListing(session: session, folderPath: "/fixture/ordinary")
        let operationID = try XCTUnwrap(listing.operationID)
        let items = listing.items
        XCTAssertEqual(items.filter { $0.kind == .folder }.map(\.name), ["Nested"])
        XCTAssertEqual(Set(items.filter { $0.kind != .folder }.map(\.name)), ["Fixture.Feature-2006.mp4", "Movie.mkv"])
        XCTAssertEqual(items.filter { FileBrowserTitleSearch.matches("fixture feature", title: $0.name) }.count, 1)
        XCTAssertTrue(FileBrowserTitleSearch.matches("测试标题", title: "测试标题 [原盘]"))
        XCTAssertFalse(FileBrowserTitleSearch.matches("unknown title", title: "Fixture.Feature-2006.mp4"))
        XCTAssertEqual(fixture.listAttempts, 2)
        XCTAssertTrue(fixture.lastListQuery?.contains("offset=2") == true)
        let store = DiagnosticLogStore.shared
        let deadline = ProcessInfo.processInfo.systemUptime + 2
        var summary: DiagnosticLogEntry?
        repeat {
            summary = store.entries.last {
                $0.messageKey == "diagnostics.files.folder_operation"
                    && $0.detail.contains("folderOperationID=" + operationID)
            }
            if summary == nil { try await Task.sleep(for: .milliseconds(20)) }
        } while summary == nil && ProcessInfo.processInfo.systemUptime < deadline
        let detail = try XCTUnwrap(summary?.detail)
        for field in ["listingGETRequests=2", "listingPOSTRequests=0", "pageOffsets=0/2",
                      "loadedEntries=3", "reportedTotal=3", "finalOffset=3", "result=complete"] {
            XCTAssertTrue(detail.contains(field), field)
        }
        XCTAssertFalse(detail.contains("/fixture/ordinary"))
    }

    func testDirectoryVersionFallbackStillSucceedsForCompatibilityErrors() async throws {
        let fixture = FolderAPIFixture(codes: [102, nil])
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        let items = try await client.listFolder(session: session, folderPath: "/video")
        XCTAssertEqual(items.count, 0)
        XCTAssertEqual(fixture.listAttempts, 2)
    }

    func testDirectoryQueryEscapesLiteralPlusInFolderPath() async throws {
        let path = "/video/downloads/第一弹+第二弹/literal%2B"
        let fixture = FolderAPIFixture(codes: [nil])
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        _ = try await client.listFolder(session: session, folderPath: path)

        let query = try XCTUnwrap(fixture.lastListQuery)
        XCTAssertTrue(query.contains("%2B"), "Expected %2B in the File Station GET query")
        XCTAssertFalse(query.contains("+"), "File Station treats a literal + as a space")
        let decoded = URLComponents(string: "https://fixture.test/?" + query.replacingOccurrences(of: "+", with: "%20"))?
            .queryItems?.first(where: { $0.name == "folder_path" })?.value
        XCTAssertEqual(decoded, path)
    }

    func testDirectoryQueryPreservesFolderPathWithoutPlus() async throws {
        let fixture = FolderAPIFixture(codes: [nil])
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        _ = try await client.listFolder(session: session, folderPath: "/video/ordinary folder")

        let query = try XCTUnwrap(fixture.lastListQuery)
        XCTAssertTrue(query.split(separator: "&").contains("folder_path=/video/ordinary%20folder"))
        XCTAssertFalse(query.contains("%2B"))
    }

    func testAuthenticationFormEscapesLiteralPlusInAllFields() async throws {
        let fixture = AuthenticationAPIFixture()
        let client = DSMClient(baseURL: fixture.baseURL, urlSession: fixture.session)
        _ = try await client.login(account: "fixture+account", password: "fixture+ password%2B")

        let fields = try XCTUnwrap(fixture.lastCredentialForm).split(separator: "&")
        XCTAssertTrue(fields.contains("account=fixture%2Baccount"), "Expected %2B in the account field")
        XCTAssertTrue(fields.contains("passwd=fixture%2B%20password%252B"), "Expected %2B and a singly encoded percent sign")
        XCTAssertFalse(fields.contains(where: { $0.contains("+") }), "Form encoding must escape every literal +")
    }

    func testDirectoryTransportFailureStopsCompatibilityFallbackAndRetainsItsError() async throws {
        for code in [URLError.Code.timedOut, .cannotFindHost, .cannotConnectToHost,
                     .dnsLookupFailed, .networkConnectionLost, .notConnectedToInternet,
                     .secureConnectionFailed, .cancelled] {
            for path in ["/", "/video"] {
                // A second request would succeed: retrying it would hide the
                // transport failure and silently add another wait/attempt.
                let retryable: Set<URLError.Code> = [.timedOut, .cannotConnectToHost,
                    .networkConnectionLost, .notConnectedToInternet, .dnsLookupFailed]
                let transportAttempts = retryable.contains(code) ? 2 : 1
                let fixture = FolderAPIFixture(codes: [nil], firstTransportError: code,
                                              transportErrorAttempts: transportAttempts)
                let session = folderSession()
                let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
                do {
                    _ = try await client.listFolder(session: session, folderPath: path)
                    XCTFail("Transport failure must not negotiate another API variant")
                } catch let error as URLError {
                    XCTAssertEqual(error.code, code)
                }
                XCTAssertEqual(fixture.listAttempts, transportAttempts, "Retain the existing same-request retry, then stop compatibility fallback")
            }
        }
    }

    func testDirectoryTransportFailureDoesNotPreventAnExplicitLaterRetry() async throws {
        let fixture = FolderAPIFixture(codes: [nil], firstTransportError: .timedOut, transportErrorAttempts: 2)
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        do {
            _ = try await client.listFolder(session: session, folderPath: "/video")
            XCTFail("The first load must retain its timeout")
        } catch let error as URLError { XCTAssertEqual(error.code, .timedOut) }
        let items = try await client.listFolder(session: session, folderPath: "/video")
        XCTAssertTrue(items.isEmpty)
        XCTAssertEqual(fixture.listAttempts, 3, "No cross-request circuit breaker or negative cache")
    }

    func testDirectoryRetainsItsSameRequestTransientRetry() async throws {
        let fixture = FolderAPIFixture(codes: [nil], firstTransportError: .timedOut)
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        let items = try await client.listFolder(session: session, folderPath: "/video")
        XCTAssertTrue(items.isEmpty)
        XCTAssertEqual(fixture.listAttempts, 2)
    }

    func testDirectoryMalformedJSONStillAllowsCompatibilityFallback() async throws {
        let fixture = FolderAPIFixture(codes: [nil], malformedFirstResponse: true)
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        let items = try await client.listFolder(session: session, folderPath: "/video")
        XCTAssertTrue(items.isEmpty)
        XCTAssertEqual(fixture.listAttempts, 2)
    }

    func testDirectoryExhaustedFallbackRetainsTheLastAPIError() async throws {
        let fixture = FolderAPIFixture(codes: [103])
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        do {
            _ = try await client.listFolder(session: session, folderPath: "/video")
            XCTFail("Failure must remain typed")
        } catch DSMClientError.apiFailed(let code) {
            XCTAssertEqual(code, 103)
        }
        XCTAssertEqual(fixture.listAttempts, 4)
    }

    func testDirectoryCancelledCallerDoesNotTryListFallbacks() async throws {
        let fixture = FolderAPIFixture(codes: [nil])
        let session = folderSession()
        let client = DSMClient(baseURL: session.baseURL, urlSession: fixture.session)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await client.listFolder(session: session, folderPath: "/video")
        }
        do { _ = try await task.value; XCTFail("Cancelled operation must not return a directory") }
        catch is CancellationError {}
        XCTAssertEqual(fixture.listAttempts, 0)
    }

    @MainActor
    func testDirectoryCacheInvalidatesForMainAndFileStationSessionChanges() async throws {
        let cache = DSMFolderCache()
        for session in [folderSession(), folderSession(sid: "new-main"),
                        folderSession(sid: "new-main", fileStationSID: "new-file"),
                        folderSession(sid: "new-main", fileStationSID: nil)] {
            cache.prepare(for: session)
            XCTAssertNil(cache.freshItems(for: "/video"))
            _ = try await cache.load(path: "/video") { [self.file("fresh.mkv")] }
            XCTAssertEqual(cache.freshItems(for: "/video")?.first?.name, "fresh.mkv")
            cache.prepare(for: session)
            XCTAssertNotNil(cache.freshItems(for: "/video"), "Unchanged session must retain its cache")
        }
    }

    @MainActor
    func testDirectoryOldSuccessCannotReachAnyWaiterOrOverwriteNewCache() async throws {
        let cache = DSMFolderCache()
        cache.prepare(for: folderSession())
        let old = FolderLoadGate()
        let first = Task { try await cache.load(path: "/video") { try await old.load() } }
        await fulfillment(of: [old.entered], timeout: 2)
        let sharedEntered = expectation(description: "old waiter entered")
        let shared = Task {
            sharedEntered.fulfill()
            return try await cache.load(path: "/video") { XCTFail("Must share old task"); return [] }
        }
        await fulfillment(of: [sharedEntered], timeout: 2)
        cache.prepare(for: folderSession(sid: "new-main"))
        _ = try await cache.load(path: "/video") { [self.file("new.mkv")] }
        old.finish(.success([file("old.mkv")]))
        for task in [first, shared] {
            do { _ = try await task.value; XCTFail("Old success must be rejected") }
            catch is CancellationError {}
        }
        XCTAssertEqual(cache.freshItems(for: "/video")?.first?.name, "new.mkv")
    }

    @MainActor
    func testDirectoryOldFailureCannotRemoveNewPendingTask() async throws {
        let cache = DSMFolderCache()
        cache.prepare(for: folderSession())
        let old = FolderLoadGate()
        let first = Task { try await cache.load(path: "/video") { try await old.load() } }
        await fulfillment(of: [old.entered], timeout: 2)
        cache.prepare(for: folderSession(fileStationSID: "new-file"))
        let current = FolderLoadGate()
        let second = Task { try await cache.load(path: "/video") { try await current.load() } }
        await fulfillment(of: [current.entered], timeout: 2)
        old.finish(.failure(DSMClientError.apiFailed(code: 119)))
        do { _ = try await first.value; XCTFail("Old failure must be cancellation") }
        catch is CancellationError {}
        let sharedEntered = expectation(description: "new waiter entered")
        let shared = Task {
            sharedEntered.fulfill()
            return try await cache.load(path: "/video") { XCTFail("Old cleanup removed the new task"); return [] }
        }
        await fulfillment(of: [sharedEntered], timeout: 2)
        current.finish(.success([file("new.mkv")]))
        let secondItems = try await second.value
        let sharedItems = try await shared.value
        XCTAssertEqual(secondItems.first?.name, "new.mkv")
        XCTAssertEqual(sharedItems.first?.name, "new.mkv")
    }

    @MainActor
    func testDirectoryExplicitClearRejectsLateResponseFromUnchangedSession() async throws {
        let cache = DSMFolderCache()
        cache.prepare(for: folderSession())
        let gate = FolderLoadGate()
        let task = Task { try await cache.load(path: "/video") { try await gate.load() } }
        await fulfillment(of: [gate.entered], timeout: 2)
        cache.clear()
        cache.prepare(for: folderSession())
        gate.finish(.success([file("old.mkv")]))
        do { _ = try await task.value; XCTFail("Clear must invalidate in-flight work") }
        catch is CancellationError {}
        XCTAssertNil(cache.freshItems(for: "/video"))
    }

    @MainActor
    func testDirectory119DoesNotReturnOrRetainAnOldCacheEntry() async throws {
        let cache = DSMFolderCache()
        cache.prepare(for: folderSession())
        _ = try await cache.load(path: "/video") { [self.file("old.mkv")] }
        do {
            _ = try await cache.load(path: "/video") { throw DSMClientError.apiFailed(code: 119) }
            XCTFail("An invalid session cannot use an old directory as a successful refresh")
        } catch DSMClientError.apiFailed(let code) { XCTAssertEqual(code, 119) }
        XCTAssertNil(cache.freshItems(for: "/video"))
    }

    @MainActor
    func testDirectory119InvalidatesOtherPathsAndPendingWaiters() async throws {
        let cache = DSMFolderCache()
        cache.prepare(for: folderSession())
        _ = try await cache.load(path: "/") { [self.file("video", folder: true)] }
        let gate = FolderLoadGate()
        let pending = Task { try await cache.load(path: "/music") { try await gate.load() } }
        await fulfillment(of: [gate.entered], timeout: 2)
        do {
            _ = try await cache.load(path: "/video") { throw DSMClientError.apiFailed(code: 119) }
            XCTFail("Invalid session must be surfaced")
        } catch DSMClientError.apiFailed(let code) { XCTAssertEqual(code, 119) }
        XCTAssertNil(cache.freshItems(for: "/"))
        gate.finish(.success([file("late.m4a")]))
        do { _ = try await pending.value; XCTFail("Other pending directories share the invalid SID") }
        catch is CancellationError {}
        XCTAssertNil(cache.freshItems(for: "/music"))
    }

    @MainActor
    func testDirectoryTemporaryNetworkFailureKeepsSameSessionCacheFallback() async throws {
        let cache = DSMFolderCache()
        cache.prepare(for: folderSession())
        _ = try await cache.load(path: "/video") { [self.file("cached.mkv")] }
        let items = try await cache.load(path: "/video") { throw URLError(.networkConnectionLost) }
        XCTAssertEqual(items.first?.name, "cached.mkv")
    }

    private func folderSession(sid: String = "main", fileStationSID: String? = "file") -> DSMSession {
        DSMSession(baseURL: URL(string: "https://folder.example.test")!, sid: sid,
                   fileStationSID: fileStationSID, account: "fixture",
                   allowsSelfSignedCertificates: false, deviceID: nil)
    }
    func testFileResponseHTTPFailureIsClassifiedWithoutExportingPrivateContent() throws {
        let url = try XCTUnwrap(URL(string: "https://private.test/folder?sid=secret"))
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 502,
            httpVersion: nil, headerFields: ["Content-Type": "text/html", "Set-Cookie": "secret"]))
        var fields: [String: String] = [:]
        XCTAssertThrowsError(try DSMAPIResponseDecoder.decode(Data("secret".utf8), response: response) { fields = $0 }) {
            guard case DSMClientError.invalidResponse = $0 else { return XCTFail("HTTP failure must retain its error") }
        }
        XCTAssertEqual(fields, ["bodyBytes": "6", "contentType": "html", "httpStatus": "502", "responseKind": "httpFailure"])
        XCTAssertFalse(String(describing: fields).contains("secret"))
        XCTAssertFalse(String(describing: fields).contains("private.test"))
    }

    func testFileResponseSeparatesMalformedEnvelopeFromAPIFailure() throws {
        let response = try XCTUnwrap(HTTPURLResponse(url: URL(string: "https://example.test")!,
            statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"]))
        var fields: [String: String] = [:]
        for text in ["<html>secret</html>", "{\"data\":{}}", "{\"success\":\"true\"}"] {
            XCTAssertThrowsError(try DSMAPIResponseDecoder.decode(Data(text.utf8), response: response) { fields = $0 }) {
                XCTAssertTrue($0 is DecodingError)
            }
            XCTAssertEqual(fields["responseKind"], "malformedEnvelope")
        }
        XCTAssertThrowsError(try DSMAPIResponseDecoder.decode(Data("{\"success\":false,\"error\":{\"code\":119}}".utf8), response: response) { fields = $0 }) {
            guard case DSMClientError.apiFailed(let code) = $0 else { return XCTFail("API failure must retain its code") }
            XCTAssertEqual(code, 119)
        }
        XCTAssertEqual(fields["responseKind"], "apiFailure")
        XCTAssertEqual(fields["apiErrorCode"], "119")
    }

    func testFileResponseRetainsDataAndMissingDataSuccessSemantics() throws {
        let response = try XCTUnwrap(HTTPURLResponse(url: URL(string: "https://example.test")!,
            statusCode: 200, httpVersion: nil, headerFields: nil))
        var fields: [String: String] = [:]
        let data = try DSMAPIResponseDecoder.decode(Data("{\"success\":true,\"data\":{\"total\":2}}".utf8), response: response) { fields = $0 }
        XCTAssertEqual(data["total"]?.doubleValue, 2)
        XCTAssertEqual(fields["hasData"], "true")
        let empty = try DSMAPIResponseDecoder.decode(Data("{\"success\":true}".utf8), response: response) { fields = $0 }
        XCTAssertEqual(empty.objectValue?.count, 0)
        XCTAssertEqual(fields["hasData"], "false")
        XCTAssertEqual(fields["responseKind"], "success")
    }

    func testFileResponseRejectsNonHTTPWithoutChangingTheError() throws {
        let response = URLResponse(url: URL(string: "https://example.test")!, mimeType: nil,
            expectedContentLength: 0, textEncodingName: nil)
        var fields: [String: String] = [:]
        XCTAssertThrowsError(try DSMAPIResponseDecoder.decode(Data(), response: response) { fields = $0 }) {
            guard case DSMClientError.invalidResponse = $0 else { return XCTFail("Non-HTTP must retain its error") }
        }
        XCTAssertEqual(fields["responseKind"], "nonHTTP")
        XCTAssertNil(fields["httpStatus"])
    }

    func testDockerServiceDiscoveryMatchesActiveNASConnectionMode() throws {
        let qb = DockerContainer(id: UUID(), name: "qbittorrent", image: "linuxserver/qbittorrent",
                                 status: .online, cpu: nil, memoryText: "-", memoryBytes: nil, memoryPercent: nil, ports: ["8080->8080/tcp"])
        let domain = try XCTUnwrap(URL(string: "https://nas.example.test:5001"))
        let domainCandidates = DSMClient.endpointCandidates(for: qb, baseURL: domain, lanHosts: ["192.168.1.20"])
        XCTAssertEqual(domainCandidates.first?.host, "nas.example.test")
        XCTAssertEqual(domainCandidates.first?.scheme, "https")
        XCTAssertEqual(domainCandidates.first?.port, 8080)
        XCTAssertFalse(domainCandidates.contains(where: { $0.host == "192.168.1.20" }),
                       "Domain NAS login must not leak LAN IP candidates for services like qBittorrent")
        XCTAssertEqual(DSMClient.unverifiedFallbackEndpoint(for: qb, candidates: domainCandidates)?.host, "nas.example.test")

        let lanBase = try XCTUnwrap(URL(string: "http://192.168.1.20:5000"))
        let lanCandidates = DSMClient.endpointCandidates(for: qb, baseURL: lanBase, lanHosts: ["192.168.1.20"])
        XCTAssertEqual(lanCandidates.first?.host, "192.168.1.20")
        XCTAssertEqual(DSMClient.unverifiedFallbackEndpoint(for: qb, candidates: lanCandidates)?.host, "192.168.1.20")
    }

    func testReverseProxyEndpointMatchesHostModeAndEmptyPortsServices() throws {
        let domain = try XCTUnwrap(URL(string: "https://nas.example.test:5001"))

        let qbEmptyPorts = DockerContainer(
            id: UUID(),
            name: "qbittorrent",
            image: "linuxserver/qbittorrent",
            status: .online,
            cpu: nil,
            memoryText: "-",
            memoryBytes: nil,
            memoryPercent: nil,
            ports: []
        )
        let qbRuleHTTP = DSMClient.DSMReverseProxyRule(
            name: "qBittorrent LAN",
            sourceHost: "other.example.test",
            sourcePort: 8082,
            sourceScheme: "http",
            sourcePath: nil,
            destinationPort: 8080
        )
        let qbRuleHTTPS = DSMClient.DSMReverseProxyRule(
            name: "qBittorrent",
            sourceHost: "*",
            sourcePort: 8081,
            sourceScheme: "https",
            sourcePath: nil,
            destinationPort: 8080
        )
        let resolvedQB = DSMClient.reverseProxyEndpoint(
            for: qbEmptyPorts,
            rules: [qbRuleHTTP, qbRuleHTTPS],
            baseURL: domain
        )
        XCTAssertEqual(resolvedQB?.absoluteString, "https://nas.example.test:8081")

        let jellyfinEmptyPorts = DockerContainer(
            id: UUID(),
            name: "jellyfin",
            image: "jellyfin/jellyfin",
            status: .online,
            cpu: nil,
            memoryText: "-",
            memoryBytes: nil,
            memoryPercent: nil,
            ports: []
        )
        let jellyfinRule = DSMClient.DSMReverseProxyRule(
            name: "Jellyfin Media",
            sourceHost: nil,
            sourcePort: 18096,
            sourceScheme: "https",
            sourcePath: nil,
            destinationPort: 8096
        )
        let haEmptyPorts = DockerContainer(
            id: UUID(),
            name: "homeassistant",
            image: "ghcr.io/home-assistant/home-assistant",
            status: .online,
            cpu: nil,
            memoryText: "-",
            memoryBytes: nil,
            memoryPercent: nil,
            ports: []
        )
        let haRule = DSMClient.DSMReverseProxyRule(
            name: "Home Assistant",
            sourceHost: "*",
            sourcePort: 18123,
            sourceScheme: "https",
            sourcePath: nil,
            destinationPort: 8123
        )
        XCTAssertEqual(
            DSMClient.reverseProxyEndpoint(for: jellyfinEmptyPorts, rules: [jellyfinRule, haRule], baseURL: domain)?.absoluteString,
            "https://nas.example.test:18096"
        )
        XCTAssertEqual(
            DSMClient.reverseProxyEndpoint(for: haEmptyPorts, rules: [jellyfinRule, haRule], baseURL: domain)?.absoluteString,
            "https://nas.example.test:18123"
        )
    }

    func testInformationPageWidthUsesAvailableViewportAndCapsWideWindows() {
        XCTAssertEqual(MediaInformationPageLayout.margin(for: 390), 16)
        XCTAssertEqual(MediaInformationPageLayout.contentWidth(for: 390), 358)
        XCTAssertEqual(MediaInformationPageLayout.margin(for: 550), 16)
        XCTAssertEqual(MediaInformationPageLayout.contentWidth(for: 820), 788)
        XCTAssertEqual(MediaInformationPageLayout.margin(for: 1180), 50)
        XCTAssertEqual(MediaInformationPageLayout.contentWidth(for: 1366), 1080)
    }

    func testJellyfinContainerDefaultsToMediaGroupAndHiddenSortSurfacesManuallyHiddenFirst() throws {
        let endpoint = try XCTUnwrap(URL(string: "http://192.168.1.20:8096"))
        let jellyfin = DSMClient.mapContainerService(
            DockerContainer(id: UUID(), name: "jellyfin", image: "nyanmisaka/jellyfin:latest",
                            status: .online, cpu: nil, memoryText: "-", memoryBytes: nil, memoryPercent: nil, ports: ["8096->8096/tcp"]),
            endpoint: endpoint
        )
        let backend = DSMClient.mapContainerService(
            DockerContainer(id: UUID(), name: "ddns-go", image: "jeessy/ddns-go:latest",
                            status: .online, cpu: nil, memoryText: "-", memoryBytes: nil, memoryPercent: nil, ports: []),
            endpoint: nil
        )
        XCTAssertEqual(jellyfin.category, .media)
        XCTAssertTrue(jellyfin.isLaunchpadVisible)
        XCTAssertEqual(LaunchpadDefaultVisibilityPolicy.reason(for: jellyfin), .recognizedWebUI)

        let overrides = [jellyfin.launchpadVisibilityKey: false]
        XCTAssertTrue(LaunchpadDefaultVisibilityPolicy.isManuallyHidden(jellyfin, overrides: overrides))
        let sorted = LaunchpadDefaultVisibilityPolicy.sortedHiddenServices([backend, jellyfin], overrides: overrides)
        XCTAssertEqual(sorted.map(\.name), ["Jellyfin", "ddns-go"])
    }

    func testLANOnlyServiceRemainsLANOnlyWithDomainLoginAndManualURLsRemainExplicit() throws {
        let lan = try XCTUnwrap(URL(string: "http://192.168.1.20:8123"))
        let domain = try XCTUnwrap(URL(string: "https://nas.example.test:5001"))
        let service = LaunchpadService(id: UUID(), name: "Home Assistant", iconText: "HA", category: .tools,
                                      status: .online, subtitle: "", detail: "", isMedia: false,
                                      cpu: nil, memoryText: nil, endpoint: lan, source: .container)
        XCTAssertEqual(service.preferredEndpoint(for: domain), lan)
        XCTAssertTrue(service.usesLANOnlyEndpoint(for: domain))
        XCTAssertEqual(service.preferredEndpoint(for: URL(string: "http://192.168.1.20:5000")), lan)
        let manual = LaunchpadService(id: UUID(), name: "Custom", iconText: "C", category: .tools,
                                     status: .online, subtitle: "", detail: "", isMedia: false,
                                     cpu: nil, memoryText: nil, endpoint: domain, source: .manual)
        XCTAssertEqual(manual.preferredEndpoint(for: lan), domain)
    }

    func testRemoteDomainHomeAssistantWithoutReverseProxyDoesNotGenerateDomainFallback() async throws {
        let ha = DockerContainer(
            id: UUID(),
            name: "homeassistant",
            image: "ghcr.io/home-assistant/home-assistant",
            status: .online,
            cpu: nil,
            memoryText: "-",
            memoryBytes: nil,
            memoryPercent: nil,
            ports: ["8123->8123/tcp"]
        )
        let domain = try XCTUnwrap(URL(string: "https://nas.example.test:5001"))
        let domainCandidates = DSMClient.endpointCandidates(for: ha, baseURL: domain, lanHosts: ["192.168.1.20"])
        XCTAssertNil(DSMClient.unverifiedFallbackEndpoint(for: ha, candidates: domainCandidates, baseURL: domain))

        let resolvedRemote = await DSMClient.resolveContainerEndpoint(
            for: ha,
            reverseProxyRules: [],
            lanHosts: ["192.168.1.20"],
            baseURL: domain,
            sniffWebUIs: { _, _ in nil },
            sniffProxyURL: { _, _ in nil },
            findReachable: { _, _ in nil }
        )
        XCTAssertNotNil(resolvedRemote)
        XCTAssertNil(resolvedRemote?.url, "Remote domain must not fabricate an unverified <domain>:8123 fallback")
        XCTAssertEqual(resolvedRemote?.alternateURL?.absoluteString, "http://192.168.1.20:8123")

        let remoteService = DSMClient.mapContainerService(
            ha,
            endpoint: resolvedRemote?.url,
            alternateEndpoint: resolvedRemote?.alternateURL,
            source: resolvedRemote?.source ?? .container,
            verifiedWebUI: resolvedRemote?.verifiedWebUI ?? false
        )
        XCTAssertNil(remoteService.endpoint)
        XCTAssertEqual(remoteService.alternateEndpoint?.absoluteString, "http://192.168.1.20:8123")
        XCTAssertTrue(remoteService.usesLANOnlyEndpoint(for: domain))
        XCTAssertFalse(remoteService.isLaunchpadVisible)

        let lanBase = try XCTUnwrap(URL(string: "http://192.168.1.20:5000"))
        let resolvedLAN = await DSMClient.resolveContainerEndpoint(
            for: ha,
            reverseProxyRules: [],
            lanHosts: ["192.168.1.20"],
            baseURL: lanBase,
            sniffWebUIs: { _, _ in nil },
            sniffProxyURL: { _, _ in nil },
            findReachable: { _, _ in nil }
        )
        XCTAssertEqual(resolvedLAN?.url?.absoluteString, "http://192.168.1.20:8123")

        let lanService = DSMClient.mapContainerService(
            ha,
            endpoint: resolvedLAN?.url,
            alternateEndpoint: resolvedLAN?.alternateURL,
            source: resolvedLAN?.source ?? .container,
            verifiedWebUI: resolvedLAN?.verifiedWebUI ?? false
        )
        XCTAssertEqual(lanService.endpoint?.absoluteString, "http://192.168.1.20:8123")
        XCTAssertTrue(lanService.isLaunchpadVisible)
    }

    func testJellyfinFileLookupRestoresAnAccountStoredUnderALibrarySubpath() throws {
        let raw = try XCTUnwrap(URL(string: "https://media.example.test:8097/"))
        for path in ["/jellyfin", "/emby"] {
            let account = try XCTUnwrap(URL(string: "https://media.example.test:8097" + path))
            let storedAccounts = [account.absoluteString: "existing-session"]
            // Counterexample: the former file lookup misses a session the library restores.
            XCTAssertNil([raw].compactMap { storedAccounts[$0.absoluteString] }.first)
            XCTAssertEqual(JellyfinSessionEndpointPolicy.candidates(from: [raw])
                .compactMap { storedAccounts[$0.absoluteString] }.first, "existing-session")
        }
    }

    func testJellyfinSessionCandidatesNormalizeTheEndpointScopedRootAccount() throws {
        let raw = try XCTUnwrap(URL(string: "https://media.example.test:8097/?ignored=yes#tab"))
        let result = JellyfinSessionEndpointPolicy.candidates(from: [raw])
        XCTAssertEqual(result.first?.absoluteString, "https://media.example.test:8097")
        XCTAssertTrue(result.allSatisfy { $0.query == nil && $0.fragment == nil })
    }

    func testJellyfinSessionCandidatesKeepAnEffectiveCustomPathAheadOfFallbacks() throws {
        let effective = try XCTUnwrap(URL(string: "https://proxy.example.test:443/media/library"))
        let fallback = try XCTUnwrap(URL(string: "http://192.168.1.20:8096"))
        let result = JellyfinSessionEndpointPolicy.candidates(from: [effective, fallback, effective])
        XCTAssertEqual(result.first, effective)
        XCTAssertEqual(result.count, Set(result.map(\.absoluteString)).count)
        XCTAssertEqual(result.firstIndex(of: fallback), 3)
        XCTAssertTrue(result.contains { $0.path == "/emby" && $0.host == effective.host })
    }

    func testJellyfinSessionCandidatesDoNotInventCredentialsOriginsOrPorts() throws {
        let input = try XCTUnwrap(URL(string: "https://media.example.test:5443/custom"))
        let result = JellyfinSessionEndpointPolicy.candidates(from: [input])
        XCTAssertFalse(result.isEmpty)
        XCTAssertTrue(result.allSatisfy {
            $0.scheme == input.scheme && $0.host == input.host && $0.port == input.port
                && $0.user == nil && $0.password == nil
        })
        XCTAssertTrue(JellyfinSessionEndpointPolicy.candidates(from: []).isEmpty)
    }

    /// Opt-in device route check; ordinary test runs never contact a NAS.
    func testDeviceEnvironmentPublicEndpoints() async throws {
        guard let configuration = ProcessInfo.processInfo.environment["NASTART_TEST_CONNECTION_PROBE_JSON"] else {
            throw XCTSkip("Device endpoints must be explicitly configured")
        }
        let endpoints = try JSONDecoder().decode([String: URL].self, from: Data(configuration.utf8))
        let metrics = DeviceProbeMetrics()
        let session = URLSession(configuration: .ephemeral, delegate: metrics, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        for (label, url) in endpoints.sorted(by: { $0.key < $1.key }) {
            guard url.user == nil, url.password == nil else {
                XCTFail("Probe endpoints must be unauthenticated"); continue
            }
            var request = URLRequest(url: url)
            request.timeoutInterval = 12
            request.cachePolicy = .reloadIgnoringLocalCacheData
            do {
                let (data, response) = try await session.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                let success = json?["success"] as? Bool ?? true
                let summary = "\(label): HTTP \(status), json=\(json != nil), success=\(success), \(metrics.summary(for: url))"
                let evidence = XCTAttachment(string: summary)
                evidence.lifetime = .keepAlways
                add(evidence)
                XCTAssertTrue((200..<300).contains(status), "\(label) HTTP \(status)")
                XCTAssertNotNil(json, "\(label) must return API JSON")
                XCTAssertNotEqual(json?["success"] as? Bool, false, "\(label) API failed")
            } catch {
                let error = error as NSError
                let evidence = XCTAttachment(string: "\(label): \(error.domain) \(error.code), \(metrics.summary(for: url))")
                evidence.lifetime = .keepAlways
                add(evidence)
                XCTFail("\(label): \(error.domain) \(error.code)")
            }
        }
        XCTAssertFalse(endpoints.isEmpty)
    }

    func testPlaybackPreparationSeparatesTransportFailuresFromMissingStream() {
        let cases: [(Error, String)] = [
            (URLError(.timedOut), "jellyfin.player.prepare_timeout"),
            (URLError(.networkConnectionLost), "jellyfin.player.prepare_connection_failed"),
            (URLError(.notConnectedToInternet), "jellyfin.player.prepare_connection_failed"),
            (URLError(.cannotConnectToHost), "jellyfin.player.prepare_connection_failed"),
            (URLError(.serverCertificateUntrusted), "jellyfin.player.prepare_secure_connection_failed"),
            (JellyfinLibraryError.missingPlaybackURL, "jellyfin.player.prepare_failed_detail"),
            (JellyfinLibraryError.missingSession, "jellyfin.player.prepare_access_denied"),
            (NSError(domain: "fixture", code: NSURLErrorTimedOut), "jellyfin.player.prepare_unknown_failure")
        ]
        for (error, key) in cases {
            XCTAssertEqual(JellyfinPlaybackPreparationErrorPolicy.messageKey(for: error), key)
        }
    }

    func testPlaybackPreparationDoesNotPresentCancelledRequestsAsFailure() {
        let wrapped = NSError(domain: "fixture.wrapper", code: 1,
            userInfo: [NSUnderlyingErrorKey: URLError(.cancelled)])
        for error: Error in [CancellationError(), URLError(.cancelled), wrapped] {
            XCTAssertNil(JellyfinPlaybackPreparationErrorPolicy.messageKey(for: error))
        }
    }

    func testOnlyAServer401SendsTheJellyfinLibraryBackToSignIn() {
        XCTAssertTrue(JellyfinSessionRejectionPolicy.requiresSignIn(after: APIError.unacceptableStatusCode(401)))
        for status in [403, 404, 500, 502, 503] {
            XCTAssertFalse(JellyfinSessionRejectionPolicy.requiresSignIn(after: APIError.unacceptableStatusCode(status)),
                "HTTP \(status) is server or permission state, not an expired sign-in")
        }
        for error: Error in [URLError(.timedOut), URLError(.notConnectedToInternet), CancellationError(),
                             JellyfinLibraryError.missingSession] {
            XCTAssertFalse(JellyfinSessionRejectionPolicy.requiresSignIn(after: error))
        }
    }

    func testPlaybackPreparationUsesRealHTTPStatusAndWrappedNetworkError() {
        for status in [401, 403] {
            XCTAssertEqual(JellyfinPlaybackPreparationErrorPolicy.messageKey(for: APIError.unacceptableStatusCode(status)),
                "jellyfin.player.prepare_access_denied")
        }
        for status in [429, 500, 503, 599] {
            XCTAssertEqual(JellyfinPlaybackPreparationErrorPolicy.messageKey(for: APIError.unacceptableStatusCode(status)),
                "jellyfin.player.prepare_server_unavailable")
        }
        let wrapped = NSError(domain: "fixture.wrapper", code: 1,
            userInfo: [NSUnderlyingErrorKey: URLError(.timedOut),
                       NSLocalizedDescriptionKey: "https://user:secret@example.invalid/video?api_key=private"])
        XCTAssertEqual(JellyfinPlaybackPreparationErrorPolicy.messageKey(for: wrapped),
            "jellyfin.player.prepare_timeout", "The presentation returns a localization key, never raw server or credential text")
        XCTAssertEqual(JellyfinPlaybackPreparationErrorPolicy.messageKey(for: APIError.unacceptableStatusCode(404)),
            "jellyfin.player.prepare_unknown_failure", "A failed endpoint is not proof that negotiation returned no stream")
    }

    func testJellyfinHTTPStatusUsesActualResponseFailure() {
        for status in [401, 403, 429, 503] {
            XCTAssertEqual(JellyfinHTTPStatus.code(for: APIError.unacceptableStatusCode(status)), status)
        }
        XCTAssertNil(JellyfinHTTPStatus.code(for: APIError.unacceptableStatusCode(999)))
    }

    func testJellyfinHTTPStatusDoesNotInferNumbersFromTransportErrors() {
        let error = NSError(domain: NSURLErrorDomain, code: -1017, userInfo: [
            NSLocalizedDescriptionKey: "Cannot parse response for task 281 at /items/401"
        ])
        XCTAssertNil(JellyfinHTTPStatus.code(for: error))
        XCTAssertNil(JellyfinHTTPStatus.code(for: URLError(.timedOut)))
    }

    func testJellyfinLANProbeRetriesTransientFailuresWithABoundedBudget() {
        var policy = JellyfinLANPlaybackProbePolicy()
        XCTAssertEqual(policy.evaluate(publicID: nil, lanID: nil), .retryAfter(2_000_000_000))
        XCTAssertEqual(policy.evaluate(publicID: "server-a", lanID: nil), .retryAfter(6_000_000_000))
        XCTAssertEqual(policy.evaluate(publicID: nil, lanID: nil), .retriesExhausted)
        XCTAssertEqual(policy.retryCount, 2)
        XCTAssertEqual(policy.evaluate(publicID: "server-a", lanID: "server-a"), .verified)
        XCTAssertEqual(policy.retryCount, 2)
    }

    func testJellyfinLANProbeRequiresTheSameNonemptyServerID() {
        var policy = JellyfinLANPlaybackProbePolicy()
        XCTAssertEqual(policy.evaluate(publicID: "server-a", lanID: "server-b"), .differentServer)
        XCTAssertEqual(policy.retryCount, 0)
        XCTAssertEqual(policy.evaluate(publicID: "server-a", lanID: "server-a"), .verified)
        XCTAssertEqual(policy.retryCount, 0)
        XCTAssertEqual(policy.evaluate(publicID: "", lanID: ""), .retryAfter(2_000_000_000))
    }

    func testFileSortingUsesNaturalNamesExtensionsAndBothDirections() {
        let items = [file("Episode10.mkv"), file("Episode2.mp4"), file("Episode1.mkv"), file("Folder", folder: true)]
        XCTAssertEqual(FileBrowserSort.name.sorted(items, ascending: true).map(\.name),
                       ["Folder", "Episode1.mkv", "Episode2.mp4", "Episode10.mkv"])
        XCTAssertEqual(FileBrowserSort.name.sorted(items, ascending: false).map(\.name),
                       ["Folder", "Episode10.mkv", "Episode2.mp4", "Episode1.mkv"])
        XCTAssertEqual(FileBrowserSort.kind.sorted(items, ascending: true).map(\.name),
                       ["Folder", "Episode1.mkv", "Episode10.mkv", "Episode2.mp4"])
    }

    func testFileSortingUsesNumericMetadataAndKeepsUnknownValuesLast() {
        let items = [file("Large", size: 128_800_000_000, modified: 200),
                     file("Unknown"), file("Small", size: 900_000_000, modified: 100),
                     file("Zero", size: 0, modified: 50), file("Folder", folder: true)]
        for sort in [FileBrowserSort.size, .modified] {
            XCTAssertEqual(sort.sorted(items, ascending: true).map(\.name),
                           ["Folder", "Zero", "Small", "Large", "Unknown"])
            XCTAssertEqual(sort.sorted(items, ascending: false).map(\.name),
                           ["Folder", "Large", "Small", "Zero", "Unknown"])
        }
    }

    func testFileMetadataMappingUsesDSMTimeAndDoesNotTreatDirectorySizeAsContents() throws {
        let json = #"{"files":[{"name":"Film.mkv","isdir":false,"additional":{"size":128800000000,"time":{"mtime":1700000000}}},{"name":"Folder","isdir":true,"additional":{"size":4096,"time":{"mtime":1700000100}}},{"name":"Missing.mkv","isdir":false}]}"#
        let data = try JSONDecoder().decode(DSMJSONValue.self, from: Data(json.utf8))
        let items = DSMClient.mapFileItems(data, parentPath: "/video")
        let movie = try XCTUnwrap(items.first { $0.name == "Film.mkv" })
        XCTAssertEqual(movie.sizeBytes, 128_800_000_000)
        XCTAssertEqual(movie.modifiedAt, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertNil(items.first { $0.isFolder }?.sizeBytes)
        XCTAssertEqual(items.first { $0.isFolder }?.modifiedAt, Date(timeIntervalSince1970: 1_700_000_100))
        XCTAssertNil(items.first { $0.name == "Missing.mkv" }?.modifiedAt)
    }

    func testLegacyFileSnapshotDecodesWithoutNewMetadata() throws {
        let json = #"{"id":"148B71EC-9C60-449C-9196-4D3E9F4016DC","name":"Film.mkv","subtitle":"/video/Film.mkv","path":"/video/Film.mkv","kind":"video","sizeText":"128 GB","children":[]}"#
        let item = try JSONDecoder().decode(FileItem.self, from: Data(json.utf8))
        XCTAssertNil(item.sizeBytes)
        XCTAssertNil(item.modifiedAt)
        let roundTrip = try JSONDecoder().decode(FileItem.self, from: JSONEncoder().encode(item))
        XCTAssertEqual(roundTrip.path, item.path)
    }

    private func file(_ name: String, folder: Bool = false, size: Int64? = nil, modified: TimeInterval? = nil) -> FileItem {
        FileItem(id: UUID(), name: name, subtitle: "/\(name)", kind: folder ? .folder : .video,
                 sizeText: nil, children: [], sizeBytes: size,
                 modifiedAt: modified.map { Date(timeIntervalSince1970: $0) })
    }

    func testMediaRangePolicyKeepsOpenResponsesFiniteUpstreamAndDetectsContinuation() {
        XCTAssertEqual(
            MediaRangePolicy.boundedRange("bytes=0-"),
            "bytes=0-33554431"
        )
        XCTAssertEqual(
            MediaRangePolicy.boundedRange("bytes=90000000-"),
            "bytes=90000000-123554431"
        )
        XCTAssertTrue(MediaRangePolicy.isOpenEnded("bytes=0-"))
        XCTAssertFalse(MediaRangePolicy.isOpenEnded("bytes=0-4095"))
        XCTAssertFalse(MediaRangePolicy.isOpenEnded("bytes=abc-"))
    }

    func testMediaRangePolicyDoesNotTurnMalformedRangesIntoAnOpenResponse() {
        XCTAssertNil(MediaRangePolicy.boundedRange("invalid"))
        XCTAssertNil(MediaRangePolicy.boundedRange("bytes=-500"))
        XCTAssertEqual(
            MediaRangePolicy.boundedRange("bytes=-500", totalLength: 1_000),
            "bytes=500-999"
        )
        XCTAssertEqual(
            MediaRangePolicy.boundedRange("bytes=12-999", maximumLength: 128),
            "bytes=12-139"
        )
    }

    func testMediaRangePolicyParsesStrictContentRangeMetadata() {
        XCTAssertEqual(
            MediaRangePolicy.contentRange(from: "bytes 100-199/1000"),
            MediaRangePolicy.ContentRange(start: 100, end: 199, totalLength: 1_000)
        )
        XCTAssertEqual(MediaRangePolicy.requestedRangeStart(from: "bytes=100-"), 100)
        XCTAssertEqual(MediaRangePolicy.requestedRangeStart(from: "bytes 100-199"), 100)
        XCTAssertNil(MediaRangePolicy.contentRange(from: "bytes */1000"))
        XCTAssertNil(MediaRangePolicy.contentRange(from: "bytes 200-199/1000"))
        XCTAssertNil(MediaRangePolicy.contentRange(from: "bytes 100-1000/1000"))
        XCTAssertNil(MediaRangePolicy.contentRange(from: "bytes 100-199/*"))
    }

    func testMediaRangePolicyRejectsUnexpectedUpstreamPartialResponses() {
        XCTAssertEqual(
            MediaRangePolicy.validatedPartialResponse(
                statusCode: 206,
                contentRange: "bytes 33554432-67108863/2684354560",
                expectedStart: 33_554_432
            ),
            MediaRangePolicy.ContentRange(
                start: 33_554_432,
                end: 67_108_863,
                totalLength: 2_684_354_560
            )
        )
        XCTAssertNil(MediaRangePolicy.validatedPartialResponse(
            statusCode: 200,
            contentRange: nil,
            expectedStart: 0
        ))
        XCTAssertNil(MediaRangePolicy.validatedPartialResponse(
            statusCode: 206,
            contentRange: "bytes 0-33554431/2684354560",
            expectedStart: 33_554_432
        ))
        XCTAssertNil(MediaRangePolicy.validatedPartialResponse(
            statusCode: 206,
            contentRange: "bytes 33554432-67108863/*",
            expectedStart: 33_554_432
        ))
    }

    func testPrivateNetworkClassification() {
        XCTAssertTrue(NetworkHostClassifier.isPrivate("192.168.1.20"))
        XCTAssertTrue(NetworkHostClassifier.isPrivate("nas.local"))
        XCTAssertTrue(NetworkHostClassifier.isPrivate("fd12:3456::1"))
        XCTAssertFalse(NetworkHostClassifier.isPrivate("203.0.113.10"))
    }

    func testManualServiceURLPolicyRejectsCredentialsAndPublicHTTP() {
        XCTAssertNil(UserConfiguredServiceURLPolicy.normalizedURL(from: "http://203.0.113.10:8080"))
        XCTAssertNil(UserConfiguredServiceURLPolicy.normalizedURL(from: "https://user:password@nas.local"))
        XCTAssertNotNil(UserConfiguredServiceURLPolicy.normalizedURL(from: "http://192.168.1.20:8080"))
        XCTAssertNotNil(UserConfiguredServiceURLPolicy.normalizedURL(from: "https://example.com"))
    }

    func testDSMBaseURLNormalizationRemovesQueryAndAddsDefaultPort() throws {
        let url = try DSMClient.normalizedBaseURL(from: "nas.local/path?secret=ignored", defaultScheme: "https")
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "nas.local")
        XCTAssertEqual(url.port, 5001)
        XCTAssertNil(url.query)
        XCTAssertNil(url.fragment)
    }

    func testDSMBaseURLAcceptsRemoteHTTPSDomainWithExplicitPort() throws {
        let bareDomain = try DSMClient.normalizedBaseURL(from: "nas.example.com:5443", defaultScheme: "https")
        XCTAssertEqual(bareDomain.scheme, "https")
        XCTAssertEqual(bareDomain.host, "nas.example.com")
        XCTAssertEqual(bareDomain.port, 5443)

        let fullURL = try DSMClient.normalizedBaseURL(from: "https://nas.example.com:5001")
        XCTAssertEqual(fullURL.scheme, "https")
        XCTAssertEqual(fullURL.host, "nas.example.com")
        XCTAssertEqual(fullURL.port, 5001)
    }

    func testDSMBaseURLRejectsPublicHTTP() {
        XCTAssertThrowsError(try DSMClient.normalizedBaseURL(from: "http://203.0.113.10:5000")) { error in
            guard case DSMClientError.insecureHTTP = error else {
                return XCTFail("Expected insecureHTTP, got \(error)")
            }
        }
    }

    func testDSMURLBuilderPreservesBasePathAndDropsQuery() {
        let baseURL = URL(string: "https://nas.local/nastart?sid=redacted")!
        let requestURL = DSMURLBuilder.url(baseURL: baseURL, appending: "/webapi/entry.cgi")
        XCTAssertEqual(requestURL?.path, "/nastart/webapi/entry.cgi")
        XCTAssertNil(requestURL?.query)
        XCTAssertNil(requestURL?.fragment)
    }

    func testServiceStatusReplacementPreservesEndpointIdentity() {
        let endpoint = URL(string: "http://192.168.1.20:8080")!
        let service = LaunchpadService(
            id: UUID(),
            name: "Test",
            iconText: "T",
            category: .tools,
            status: .unknown,
            subtitle: "service.subtitle.manual",
            detail: "service.detail.manual",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            endpoint: endpoint,
            source: .manual
        )

        let updated = service.replacing(status: .online)
        XCTAssertEqual(updated.id, service.id)
        XCTAssertEqual(updated.endpoint, endpoint)
        XCTAssertEqual(updated.status, .online)
        XCTAssertEqual(updated.source, .manual)
    }

    func testJellyfinServiceDetectionUsesNameAndKnownPorts() {
        let namedService = LaunchpadService(
            id: UUID(),
            name: "Jellyfin",
            iconText: "J",
            category: .media,
            status: .online,
            subtitle: "jellyfin/jellyfin",
            detail: "Agent · 18444",
            isMedia: true,
            cpu: nil,
            memoryText: nil,
            endpoint: URL(string: "https://media.example.com:18444")!,
            source: .container
        )
        XCTAssertTrue(namedService.isJellyfin)
        XCTAssertEqual(namedService.webProfileName, "jellyfin")
        XCTAssertTrue(namedService.forcesMobileWebMode)
        XCTAssertTrue(namedService.usesSystemInAppBrowser)

        let portMappedService = LaunchpadService(
            id: UUID(),
            name: "Media Server",
            iconText: "MS",
            category: .media,
            status: .online,
            subtitle: "container.image",
            detail: "Agent · 18444",
            isMedia: true,
            cpu: nil,
            memoryText: nil,
            ports: ["0.0.0.0:18444->8096/tcp"],
            endpoint: URL(string: "https://media.example.com:18444")!,
            source: .container
        )
        XCTAssertTrue(portMappedService.isJellyfin)
        XCTAssertEqual(portMappedService.webProfileName, "jellyfin")
        XCTAssertTrue(portMappedService.forcesMobileWebMode)
        XCTAssertTrue(portMappedService.usesSystemInAppBrowser)

        let apiPortService = LaunchpadService(
            id: UUID(),
            name: "Media API",
            iconText: "MA",
            category: .media,
            status: .online,
            subtitle: "container.image",
            detail: "Agent · 8097",
            isMedia: true,
            cpu: nil,
            memoryText: nil,
            endpoint: URL(string: "https://media.example.com:8097")!,
            source: .container
        )
        XCTAssertTrue(apiPortService.isJellyfin)
        XCTAssertEqual(apiPortService.webProfileName, "jellyfin")
        XCTAssertTrue(apiPortService.usesSystemInAppBrowser)
    }

    func testDeveloperConsoleOnJellyfinPortKeepsDeveloperWebProfile() {
        let service = LaunchpadService(
            id: UUID(),
            name: "code-server",
            iconText: "CS",
            category: .tools,
            status: .online,
            subtitle: "",
            detail: "",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            ports: ["18444"],
            endpoint: URL(string: "https://console.example.invalid:18444")!,
            source: .reverseProxy
        )

        XCTAssertTrue(service.isDeveloperConsole)
        XCTAssertFalse(service.isJellyfin)
        XCTAssertEqual(service.webProfileName, "developer")
        XCTAssertFalse(service.forcesMobileWebMode)
        XCTAssertFalse(service.usesSystemInAppBrowser)
        XCTAssertTrue(service.prefersEnhancedWebMode)
    }

    func testArrSuiteServicesUseDistinctLaunchpadIconIdentities() {
        let services = [
            LaunchpadService(
                id: UUID(),
                name: "Prowlarr",
                iconText: "PR",
                category: .downloads,
                status: .online,
                subtitle: "linuxserver/prowlarr",
                detail: "Agent · 9696",
                isMedia: false,
                cpu: nil,
                memoryText: nil,
                source: .container
            ),
            LaunchpadService(
                id: UUID(),
                name: "Radarr",
                iconText: "RD",
                category: .media,
                status: .online,
                subtitle: "linuxserver/radarr",
                detail: "Agent · 7878",
                isMedia: false,
                cpu: nil,
                memoryText: nil,
                source: .container
            ),
            LaunchpadService(
                id: UUID(),
                name: "Sonarr",
                iconText: "SN",
                category: .media,
                status: .online,
                subtitle: "linuxserver/sonarr",
                detail: "Agent · 8989",
                isMedia: false,
                cpu: nil,
                memoryText: nil,
                source: .container
            )
        ]

        XCTAssertEqual(Set(services.map(\.symbolName)).count, services.count)
        XCTAssertEqual(services.compactMap(\.iconBadgeText), ["PR", "RD", "SN"])
    }

    func testServiceIconRegistryCoversCommonHomeLabFixtures() {
        let fixtures: [(name: String, symbol: String, badge: String?, category: ServiceCategory)] = [
            ("Jellyfin", "play.rectangle", "JF", .media),
            ("Plex", "play.circle", "PX", .media),
            ("Navidrome", "music.note.list", "NV", .media),
            ("Audiobookshelf", "books.vertical", "AB", .media),
            ("Immich", "photo.on.rectangle", "IM", .media),
            ("PhotoPrism", "camera.aperture", "PP", .media),
            ("qBittorrent", "arrow.down.circle", "QB", .downloads),
            ("Transmission", "arrow.down.circle", "TR", .downloads),
            ("Prowlarr", "magnifyingglass.circle", "PR", .downloads),
            ("Radarr", "film", "RD", .media),
            ("Sonarr", "tv", "SN", .media),
            ("Lidarr", "music.mic", "LD", .media),
            ("Readarr", "book", "RA", .media),
            ("Bazarr", "captions.bubble", "BZ", .media),
            ("Overseerr", "person.badge.plus", "OS", .downloads),
            ("Home Assistant", "house", "HA", .tools),
            ("Portainer", "square.stack.3d.up", "PT", .tools),
            ("Grafana", "chart.xyaxis.line", "GF", .tools),
            ("Paperless-ngx", "doc.text", "PN", .tools),
            ("Vaultwarden", "key", "VW", .tools),
            ("Nextcloud", "cloud", "NC", .tools),
            ("Calibre-Web", "books.vertical", "CW", .media),
            ("Mealie", "fork.knife", "ML", .tools),
            ("AdGuard", "shield", "AG", .network),
            ("Uptime Kuma", "waveform.path.ecg", nil, .tools)
        ]

        for fixture in fixtures {
            let identity = ServiceIconRegistry.identity(
                name: fixture.name,
                subtitle: "linuxserver/\(fixture.name.lowercased())"
            )
            XCTAssertEqual(identity.symbolName, fixture.symbol, fixture.name)
            XCTAssertEqual(identity.badgeText, fixture.badge, fixture.name)
            XCTAssertEqual(identity.category, fixture.category, fixture.name)
        }
    }

    func testServiceIconRegistryDoesNotTreatGenericDSMPackageTextAsDSM() {
        let identity = ServiceIconRegistry.identity(
            name: "Package Center",
            subtitle: "DSM package",
            detail: "package metadata"
        )

        XCTAssertNotEqual(identity.symbolName, "server.rack")
        XCTAssertNotEqual(identity.displayName, "DSM")
    }

    func testUnknownLaunchpadServiceFallsBackToCategorySymbolWithBadge() {
        let service = LaunchpadService(
            id: UUID(),
            name: "Custom Backup",
            iconText: "CB",
            category: .tools,
            status: .online,
            subtitle: "custom/image",
            detail: "Agent · 8181",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            source: .container
        )

        XCTAssertEqual(service.symbolName, ServiceCategory.tools.symbolName)
        XCTAssertEqual(service.iconBadgeText, "CB")
    }

    func testDownloaderServiceKeepsDefaultWebProfile() {
        let service = LaunchpadService(
            id: UUID(),
            name: "qBittorrent",
            iconText: "QB",
            category: .downloads,
            status: .online,
            subtitle: "linuxserver/qbittorrent",
            detail: "Agent · 8081",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            endpoint: URL(string: "https://downloads.example.com:8081")!,
            source: .container
        )
        XCTAssertFalse(service.isJellyfin)
        XCTAssertEqual(service.webProfileName, "default")
        XCTAssertFalse(service.forcesMobileWebMode)
        XCTAssertFalse(service.usesSystemInAppBrowser)
    }

    func testLaunchpadDefaultVisibilityUsesActionableServicePolicy() {
        XCTAssertTrue(
            LaunchpadDefaultVisibilityPolicy.shouldShowPackage(
                name: "Download Station",
                hasEndpoint: true
            )
        )
        XCTAssertTrue(
            LaunchpadDefaultVisibilityPolicy.shouldShowPackage(
                name: "Plex Media Server",
                hasEndpoint: true
            )
        )
        XCTAssertFalse(
            LaunchpadDefaultVisibilityPolicy.shouldShowPackage(
                name: "Container Manager",
                hasEndpoint: true
            )
        )
        XCTAssertFalse(
            LaunchpadDefaultVisibilityPolicy.shouldShowPackage(
                name: "File Station",
                hasEndpoint: true
            )
        )
        XCTAssertEqual(
            LaunchpadDefaultVisibilityPolicy.reason(for: LaunchpadService(
                id: UUID(),
                name: "File Station",
                iconText: "FS",
                category: .tools,
                status: .installed,
                subtitle: "DSM package",
                detail: "File Station",
                isMedia: false,
                cpu: nil,
                memoryText: nil,
                endpoint: URL(string: "https://nas.example.com/file"),
                source: .package,
                isLaunchpadVisible: false
            )),
            .systemOrUnknown
        )
        XCTAssertFalse(
            LaunchpadDefaultVisibilityPolicy.shouldShowPackage(
                name: "Unknown System Package",
                hasEndpoint: true
            )
        )
        XCTAssertFalse(
            LaunchpadDefaultVisibilityPolicy.shouldShowPackage(
                name: "Download Station",
                hasEndpoint: false
            )
        )
        XCTAssertTrue(
            LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                name: "jellyfin",
                image: "jellyfin/jellyfin:latest",
                hasEndpoint: true
            )
        )
        XCTAssertTrue(
            LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                name: "homeassistant",
                image: "ghcr.io/home-assistant/home-assistant:stable",
                hasEndpoint: true
            )
        )
        XCTAssertTrue(
            LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                name: "paperless",
                image: "ghcr.io/paperless-ngx/paperless-ngx:latest",
                hasEndpoint: true
            )
        )
        XCTAssertEqual(
            LaunchpadDefaultVisibilityPolicy.packageReason(
                name: "Synology Photos",
                hasEndpoint: true
            ),
            .synologyApp
        )
        XCTAssertFalse(
            LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                name: "postgres",
                image: "postgres:16",
                hasEndpoint: true
            )
        )
        XCTAssertFalse(
            LaunchpadDefaultVisibilityPolicy.shouldShowContainer(
                name: "random-worker",
                image: "acme/worker:latest",
                hasEndpoint: true
            )
        )
    }

    func testAgentSnapshotMergerUsesSharedServiceRegistryForVisibility() throws {
        let agent = AgentSnapshot(
            agentId: "agent-1",
            apiVersion: 1,
            agentVersion: "0.1.0",
            timestamp: 1_800_000_000,
            host: AgentSnapshot.Host(
                hostname: "nas",
                platform: "linux",
                platformRelease: "7.2",
                architecture: "x86_64",
                loadAverage: [0.1, 0.2, 0.3],
                memory: AgentSnapshot.Host.Memory(totalBytes: 8_000, usedBytes: 4_000),
                storage: AgentSnapshot.Host.Storage(totalBytes: 16_000, usedBytes: 8_000, freeBytes: 8_000)
            ),
            containers: [
                AgentSnapshot.Container(
                    id: "paperless-container",
                    name: "paperless",
                    image: "ghcr.io/paperless-ngx/paperless-ngx:latest",
                    state: "running",
                    status: "Up",
                    ports: ["8000:8000/tcp"],
                    endpoints: [AgentSnapshot.Container.Endpoint(scheme: "http", port: 8000)]
                ),
                AgentSnapshot.Container(
                    id: "postgres-container",
                    name: "postgres",
                    image: "postgres:16",
                    state: "running",
                    status: "Up",
                    ports: ["5432:5432/tcp"],
                    endpoints: [AgentSnapshot.Container.Endpoint(scheme: "http", port: 5432)]
                )
            ],
            inventory: AgentSnapshot.Inventory(dockerAvailable: true, dockerError: nil)
        )

        let merged = AgentSnapshotMerger.merge(
            dsm: Self.emptyDSMSnapshot(),
            agent: agent,
            agentBaseURL: URL(string: "http://192.168.1.20:8787")!,
            health: AgentHealthSnapshot(handshake: AgentHandshake(
                agentId: "agent-1",
                apiVersion: 1,
                agentVersion: "0.1.0",
                hostIdentity: "nas",
                providerHint: "generic-linux",
                permissionLevel: "read",
                capabilities: ["docker.containers.read", "services.detect"],
                containerCount: 2,
                timestamp: 1_800_000_000
            ))
        )

        let paperless = try XCTUnwrap(merged.services.first { $0.name == "Paperless-ngx" })
        XCTAssertEqual(paperless.iconText, "PN")
        XCTAssertEqual(paperless.category, .tools)
        XCTAssertTrue(paperless.isLaunchpadVisible)

        let postgres = try XCTUnwrap(merged.services.first { $0.name == "postgres" })
        XCTAssertEqual(postgres.category, .tools)
        XCTAssertFalse(postgres.isLaunchpadVisible)
        let publicAgentServices = AgentSnapshotMerger.merge(
            dsm: Self.emptyDSMSnapshot(), agent: agent,
            agentBaseURL: URL(string: "https://agent.example.test:8787")!,
            health: AgentHealthSnapshot(connection: StoredAgentConnection(
                baseURLString: "https://agent.example.test:8787", agentID: "agent-1", token: "fixture-token",
                hostIdentity: "nas", providerHint: "generic-linux", capabilities: [],
                allowsSelfSignedCertificates: false, pairedAt: Date()), failure: .invalidResponse)
        ).services
        XCTAssertTrue(publicAgentServices.allSatisfy { $0.endpoint == nil },
                      "Agent discovery must not invent externally exposed Docker ports")

        // When DSM already resolved primary volume storage (e.g. 6%), container disk_usage("/") (4%) must not overwrite it.
        let dsmWithStorage = DSMDataSnapshot(
            device: NASDevice(
                id: UUID(), name: "DS918+", subtitle: "DSM", model: "DS918+", dsmVersion: "DSM 7.2",
                mode: .dsmOnly, cpu: 0.15, memory: 0.21, memoryUsedText: "3.4 GB", memoryTotalText: "16 GB",
                storageUsed: 0.058, storageUsedText: "446 GB", storageTotalText: "7.7 TB", storageFreeText: "7.25 TB",
                uptimeMinutes: 100, temperatureText: nil, certificate: nil, sshStatus: .disabled
            ),
            services: [], containers: [], files: [], tasks: [],
            videoLibraryItems: [], audioLibraryItems: [], discoveredDevices: [],
            containerInventoryAvailable: true, packageInventoryAvailable: true, reverseProxyInventoryAvailable: true,
            agentHealth: nil
        )
        let mergedOverDSM = AgentSnapshotMerger.merge(
            dsm: dsmWithStorage,
            agent: agent,
            agentBaseURL: URL(string: "http://192.168.1.20:8787")!,
            health: AgentHealthSnapshot(handshake: AgentHandshake(
                agentId: "agent-1", apiVersion: 1, agentVersion: "0.5.0",
                hostIdentity: "nas", providerHint: "synology", permissionLevel: "read",
                capabilities: ["docker.containers.read"], containerCount: 0, timestamp: 1_800_000_000
            ))
        )
        XCTAssertEqual(mergedOverDSM.device.storageUsed ?? -1, 0.058, accuracy: 0.0001)
        XCTAssertEqual(mergedOverDSM.device.storageTotalText, "7.7 TB")
        XCTAssertEqual(mergedOverDSM.device.storageUsedText, "446 GB")
    }

    func testAutoSniffedWebUIAndDockerLabelsPromoteUnknownContainersSafely() async throws {
        let agent = AgentSnapshot(
            agentId: "agent-1",
            apiVersion: 1,
            agentVersion: "0.2.0",
            timestamp: 1_800_000_000,
            host: AgentSnapshot.Host(
                hostname: "nas",
                platform: "linux",
                platformRelease: "7.2",
                architecture: "x86_64",
                loadAverage: [0.1, 0.2, 0.3],
                memory: nil,
                storage: AgentSnapshot.Host.Storage(totalBytes: 16_000, usedBytes: 8_000, freeBytes: 8_000)
            ),
            containers: [
                AgentSnapshot.Container(
                    id: "custom-wiki",
                    name: "team-wiki-1",
                    image: "ghcr.io/custom/my-wiki:latest",
                    state: "running",
                    status: "Up",
                    ports: ["3080:3000/tcp"],
                    endpoints: [AgentSnapshot.Container.Endpoint(scheme: "http", port: 3080)]
                ),
                AgentSnapshot.Container(
                    id: "labeled-portal",
                    name: "portal-app",
                    image: "acme/internal-portal:1.0",
                    state: "running",
                    status: "Up",
                    ports: ["9090:9090/tcp"],
                    endpoints: [AgentSnapshot.Container.Endpoint(scheme: "http", port: 9090)],
                    labels: [
                        "nastart.name": "Media Request Hub",
                        "nastart.category": "media",
                        "nastart.visible": "true",
                    ]
                ),
                AgentSnapshot.Container(
                    id: "redis-cache",
                    name: "redis",
                    image: "redis:7-alpine",
                    state: "running",
                    status: "Up",
                    ports: ["6379:6379/tcp"],
                    endpoints: [AgentSnapshot.Container.Endpoint(scheme: "http", port: 6379)]
                ),
            ],
            inventory: AgentSnapshot.Inventory(dockerAvailable: true, dockerError: nil)
        )

        let merged = AgentSnapshotMerger.merge(
            dsm: Self.emptyDSMSnapshot(),
            agent: agent,
            agentBaseURL: URL(string: "http://192.168.1.20:8787")!,
            health: AgentHealthSnapshot(handshake: AgentHandshake(
                agentId: "agent-1",
                apiVersion: 1,
                agentVersion: "0.2.0",
                hostIdentity: "nas",
                providerHint: "generic-linux",
                permissionLevel: "read",
                capabilities: ["docker.containers.read", "services.detect"],
                containerCount: 3,
                timestamp: 1_800_000_000
            ))
        )

        let labeled = try XCTUnwrap(merged.services.first { $0.name == "Media Request Hub" })
        XCTAssertEqual(labeled.category, .media)
        XCTAssertTrue(labeled.isLaunchpadVisible)
        XCTAssertEqual(LaunchpadDefaultVisibilityPolicy.reason(for: labeled), .sniffedWebUI)

        let sniffedSnapshot = await AgentSnapshotMerger.sniffUnknownServices(in: merged) { request in
            if request.url?.port == 3080 {
                return ServiceWebUIProber.HTTPResponseSnapshot(
                    statusCode: 200,
                    contentType: "text/html; charset=utf-8",
                    finalURL: request.url,
                    bodyPrefix: Data("<html><head><title>Team Cinema Portal</title></head></html>".utf8)
                )
            }
            throw URLError(.cannotConnectToHost)
        }

        let wiki = try XCTUnwrap(sniffedSnapshot.services.first { $0.name == "team-wiki-1" })
        XCTAssertTrue(wiki.isWebUISniffed)
        XCTAssertEqual(wiki.sniffedWebTitle, "Team Cinema Portal")
        XCTAssertTrue(wiki.isLaunchpadVisible)
        XCTAssertEqual(wiki.category, .media)
        XCTAssertEqual(LaunchpadDefaultVisibilityPolicy.reason(for: wiki), .sniffedWebUI)

        let redis = try XCTUnwrap(sniffedSnapshot.services.first { $0.name == "redis" })
        XCTAssertFalse(redis.isLaunchpadVisible)
        XCTAssertFalse(redis.isWebUISniffed)
    }

    func testServiceCategoryOrderingRestoresMissingCategories() {
        let ordered = ServiceCategory.ordered(from: "tools,tools,media")
        XCTAssertEqual(ordered, [.tools, .media, .favorites, .downloads, .network])
    }

    func testExportPayloadSelectionCombinationsReadOnlySelectedSnapshots() throws {
        for mask in 0..<8 {
            let selection = DataExportPayload.Selection(launchpad: mask & 1 != 0,
                reminders: mask & 2 != 0, settings: mask & 4 != 0)
            var reads = [0, 0, 0, 0]
            let text = DataExportPayload.text(selection: selection, exportedAt: Date(timeIntervalSince1970: 0),
                launchpad: { reads[0] += 1; return [] }, pending: { reads[1] += 1; return [] },
                history: { reads[2] += 1; return [] }, settings: { reads[3] += 1; return .init() })
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
            var keys: Set<String> = ["formatVersion", "exportedAt"]
            if mask & 1 != 0 { keys.insert("launchpad") }
            if mask & 2 != 0 { keys.insert("reminders") }
            if mask & 4 != 0 { keys.insert("settings") }
            XCTAssertEqual(Set(object.keys), keys)
            XCTAssertEqual(reads, [mask & 1 == 0 ? 0 : 1, mask & 2 == 0 ? 0 : 1,
                                   mask & 2 == 0 ? 0 : 1, mask & 4 == 0 ? 0 : 1])
            XCTAssertEqual(selection.hasSelection, mask != 0)
            XCTAssertEqual(object["formatVersion"] as? Int, 1)
            XCTAssertEqual(object["exportedAt"] as? String, "1970-01-01T00:00:00Z")
        }
    }

    func testExportPayloadKnownPreferencesPreserveEnumCombinationsAndFalse() throws {
        for theme in LaunchpadTheme.allCases {
            for language in AppLanguage.allCases {
                for mode in AppThemeMode.allCases {
                    let object = try exportPayloadObject(settings: .init(theme: theme.rawValue,
                        language: language.rawValue, displayMode: mode.rawValue,
                        compactMetrics: false, showServiceStatus: false))
                    let values = try XCTUnwrap(object["settings"] as? [String: Any])
                    XCTAssertEqual(Set(values.keys), ["launchpadTheme", "language", "displayMode", "compactMetrics", "showServiceStatus"])
                    XCTAssertEqual(values["launchpadTheme"] as? String, theme.rawValue)
                    XCTAssertEqual(values["language"] as? String, language.rawValue)
                    XCTAssertEqual(values["displayMode"] as? String, mode.rawValue)
                    XCTAssertEqual(values["compactMetrics"] as? Bool, false)
                    XCTAssertEqual(values["showServiceStatus"] as? Bool, false)
                }
            }
        }
    }

    func testExportPayloadInvalidPreferenceTextFallsBackWithoutBeingExported() throws {
        for raw in ["AccessToken=fixture-preference-secret", "https://fixture.invalid/private", "", " en ", "SYSTEM"] {
            let object = try exportPayloadObject(settings: .init(theme: raw, language: raw, displayMode: raw))
            let settings = try XCTUnwrap(object["settings"] as? [String: Any])
            XCTAssertEqual(settings["launchpadTheme"] as? String, "cleanGrid")
            XCTAssertEqual(settings["language"] as? String, "system")
            XCTAssertEqual(settings["displayMode"] as? String, "system")
            let text = String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)
            XCTAssertFalse(text.contains("fixture-preference-secret"))
            XCTAssertFalse(text.contains("fixture.invalid"))
        }
    }

    func testExportPayloadMissingPreferencesUseExistingDefaults() throws {
        let object = try exportPayloadObject()
        let values = try XCTUnwrap(object["settings"] as? [String: Any])
        XCTAssertEqual(values["launchpadTheme"] as? String, "cleanGrid")
        XCTAssertEqual(values["language"] as? String, "system")
        XCTAssertEqual(values["displayMode"] as? String, "system")
        XCTAssertEqual(values["compactMetrics"] as? Bool, true)
        XCTAssertEqual(values["showServiceStatus"] as? Bool, true)
    }

    func testExportPayloadKnownReminderKindsKeepIDsDatesAndFields() throws {
        for kind in ReminderKind.allCases {
            let task = exportPayloadTask(kind: kind.rawValue)
            let object = try exportPayloadObject(pending: [task])
            let reminders = try XCTUnwrap(object["reminders"] as? [String: [[String: Any]]])
            let row = try XCTUnwrap(reminders["pending"]?.first)
            XCTAssertEqual(Set(row.keys), ["id", "title", "target", "createdAt", "daysBefore", "muted", "kind"])
            XCTAssertEqual(row["kind"] as? String, kind.rawValue)
            XCTAssertEqual(row["id"] as? String, task.id.uuidString)
            XCTAssertEqual(row["createdAt"] as? String, "1970-01-01T00:01:40Z")
            XCTAssertEqual(row["daysBefore"] as? Int, 14)
            XCTAssertEqual(row["muted"] as? Bool, true)
        }
    }

    func testExportPayloadUnknownReminderKindsAreOmittedWithoutMutatingTask() throws {
        for raw in [nil, "", "future-kind", "AccessToken=fixture-kind-secret"] as [String?] {
            let task = exportPayloadTask(kind: raw)
            let object = try exportPayloadObject(pending: [task])
            let reminders = try XCTUnwrap(object["reminders"] as? [String: [[String: Any]]])
            let row = try XCTUnwrap(reminders["pending"]?.first)
            XCTAssertNil(row["kind"])
            XCTAssertEqual(row["id"] as? String, task.id.uuidString)
            XCTAssertEqual(task.kindRawValue, raw)
            XCTAssertFalse(String(describing: object).contains("fixture-kind-secret"))
        }
    }

    func testExportPayloadOptionalTaskFieldsAndPendingHistoryOrder() throws {
        let first = exportPayloadTask(title: "first")
        let second = exportPayloadTask(title: "second", targetDate: Date(timeIntervalSince1970: 200))
        let completed = exportPayloadTask(title: "completed", completedAt: Date(timeIntervalSince1970: 300))
        let object = try exportPayloadObject(pending: [first, second], history: [completed])
        let reminders = try XCTUnwrap(object["reminders"] as? [String: [[String: Any]]])
        let pending = try XCTUnwrap(reminders["pending"])
        XCTAssertEqual(pending.compactMap { $0["title"] as? String }, ["first", "second"])
        XCTAssertNil(pending[0]["targetDate"])
        XCTAssertNil(pending[0]["completedAt"])
        XCTAssertEqual(pending[1]["targetDate"] as? String, "1970-01-01T00:03:20Z")
        let history = try XCTUnwrap(reminders["history"])
        XCTAssertEqual(history.first?["title"] as? String, "completed")
        XCTAssertEqual(history.first?["completedAt"] as? String, "1970-01-01T00:05:00Z")
        XCTAssertFalse(String(describing: object).contains("fixture-symbol-secret"))
    }

    func testExportPayloadServicesProjectAllowedFieldsAndMaskSecrets() throws {
        let object = try exportPayloadObject(services: [.init(name: "Jellyfin AccessToken=fixture-service-secret", category: .media, visible: false)])
        let rows = try XCTUnwrap(object["launchpad"] as? [[String: Any]])
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(Set(row.keys), ["name", "category", "visible"])
        XCTAssertEqual(row["category"] as? String, "media")
        XCTAssertEqual(row["visible"] as? Bool, false)
        XCTAssertFalse(String(describing: object).contains("fixture-service-secret"))
    }

    func testExportPayloadFixedSnapshotsRetainCorrelationFields() {
        let task = exportPayloadTask(title: "合成人物甲")
        func text() -> String {
            DataExportPayload.text(selection: .init(launchpad: false, reminders: true, settings: false),
                exportedAt: Date(timeIntervalSince1970: 0), launchpad: { [] }, pending: { [task] },
                history: { [] }, settings: { .init() })
        }
        let first = text()
        XCTAssertEqual(text(), first)
        XCTAssertTrue(first.contains(task.id.uuidString))
        XCTAssertTrue(first.contains("合成人物甲"))
        XCTAssertTrue(first.contains("1970-01-01T00:01:40Z"), "This export is not strictly anonymous")
    }

    func testExportPayloadCompleteSchemaDecodesWithTypedFields() throws {
        struct Service: Decodable { let name: String; let category: String; let visible: Bool }
        struct Reminder: Decodable {
            let id: UUID; let title: String; let target: String; let createdAt: Date
            let daysBefore: Int; let muted: Bool; let kind: String?
            let targetDate: Date?; let completedAt: Date?
        }
        struct Reminders: Decodable { let pending: [Reminder]; let history: [Reminder] }
        struct Settings: Decodable {
            let launchpadTheme: String; let language: String; let displayMode: String
            let compactMetrics: Bool; let showServiceStatus: Bool
        }
        struct Envelope: Decodable {
            let formatVersion: Int; let exportedAt: Date; let launchpad: [Service]
            let reminders: Reminders; let settings: Settings
        }
        let object = try exportPayloadObject(services: [.init(name: "媒体", category: .media, visible: true)],
                                             pending: [exportPayloadTask(kind: "service")])
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let result = try decoder.decode(Envelope.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(result.formatVersion, 1)
        XCTAssertEqual(result.exportedAt, Date(timeIntervalSince1970: 0))
        XCTAssertEqual(result.launchpad.count, 1)
        XCTAssertEqual(result.reminders.pending.first?.kind, "service")
        XCTAssertTrue(result.reminders.history.isEmpty)
        XCTAssertTrue(result.settings.compactMetrics)
        let golden = """
        {"formatVersion":1,"exportedAt":"1970-01-01T00:00:00Z",
         "launchpad":[{"name":"媒体","category":"media","visible":true}],
         "reminders":{"pending":[{"id":"00000000-0000-0000-0000-000000000001",
           "title":"合成提醒","target":"合成目标","createdAt":"1970-01-01T00:01:40Z",
           "daysBefore":14,"muted":true,"kind":"service"}],"history":[]},
         "settings":{"launchpadTheme":"cleanGrid","language":"system","displayMode":"system",
           "compactMetrics":true,"showServiceStatus":true}}
        """
        let expected = try JSONSerialization.jsonObject(with: Data(golden.utf8))
        XCTAssertTrue((object as NSDictionary).isEqual(expected), "Known values must retain the version-one export schema")
    }

    private func exportPayloadObject(services: [DataExportPayload.Service] = [], pending: [TaskItem] = [],
                                     history: [TaskItem] = [], settings: DataExportPayload.Preferences = .init()) throws -> [String: Any] {
        let text = DataExportPayload.text(selection: .init(launchpad: true, reminders: true, settings: true),
            exportedAt: Date(timeIntervalSince1970: 0), launchpad: { services }, pending: { pending },
            history: { history }, settings: { settings })
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    private func exportPayloadTask(kind: String? = nil, title: String = "合成提醒", subtitle: String = "合成目标", targetDate: Date? = nil,
                                   completedAt: Date? = nil) -> TaskItem {
        TaskItem(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, title: title,
                 subtitle: subtitle, symbol: "fixture-symbol-secret", isUrgent: true, isMuted: true,
                 createdAt: Date(timeIntervalSince1970: 100), daysBefore: 14,
                 targetDate: targetDate, kindRawValue: kind, completedAt: completedAt)
    }

    func testExportPayloadPreferencesReadRequestedSuiteWithActualStorageKeys() throws {
        let a = "nastart-export-fixture-\(UUID())"
        let b = "nastart-export-fixture-\(UUID())"
        let first = try XCTUnwrap(UserDefaults(suiteName: a))
        let second = try XCTUnwrap(UserDefaults(suiteName: b))
        defer { first.removePersistentDomain(forName: a); second.removePersistentDomain(forName: b) }
        first.setPersistentDomain([
            LaunchpadTheme.storageKey: "glassDeck", AppLanguage.storageKey: "en",
            AppThemeMode.storageKey: "dark", AppearancePreferenceKeys.compactMetrics: false,
            AppearancePreferenceKeys.showServiceStatus: true
        ], forName: a)
        second.setPersistentDomain([
            LaunchpadTheme.storageKey: "commandCenter", AppLanguage.storageKey: "zhHans",
            AppThemeMode.storageKey: "light", AppearancePreferenceKeys.compactMetrics: true,
            AppearancePreferenceKeys.showServiceStatus: false
        ], forName: b)
        let x = DataExportPayload.Preferences.read(from: first)
        let y = DataExportPayload.Preferences.read(from: second)
        XCTAssertEqual(x.theme, .glassDeck); XCTAssertEqual(x.language, .en); XCTAssertEqual(x.displayMode, .dark)
        XCTAssertFalse(x.compactMetrics); XCTAssertTrue(x.showServiceStatus)
        XCTAssertEqual(y.theme, .commandCenter); XCTAssertEqual(y.language, .zhHans); XCTAssertEqual(y.displayMode, .light)
        XCTAssertTrue(y.compactMetrics); XCTAssertFalse(y.showServiceStatus)
    }

    func testExportPayloadPreferenceFallbackDoesNotRepairOrDeleteStoredValues() throws {
        let name = "nastart-export-fixture-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let original: [String: Any] = [LaunchpadTheme.storageKey: "fixture-invalid-theme",
            AppLanguage.storageKey: "fixture-invalid-language", AppThemeMode.storageKey: "fixture-invalid-mode",
            AppearancePreferenceKeys.compactMetrics: "fixture-not-a-bool", "future.key": "fixture-retained"]
        defaults.setPersistentDomain(original, forName: name)
        let value = DataExportPayload.Preferences.read(from: defaults)
        XCTAssertEqual(value.theme, .cleanGrid); XCTAssertEqual(value.language, .system)
        XCTAssertEqual(value.displayMode, .system); XCTAssertTrue(value.compactMetrics)
        XCTAssertTrue(value.showServiceStatus)
        let after = try XCTUnwrap(defaults.persistentDomain(forName: name))
        XCTAssertTrue((after as NSDictionary).isEqual(original))
    }

    func testExportPayloadOnlyReadsPreferenceSuiteWhenSettingsAreSelected() throws {
        let name = "nastart-export-fixture-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("en", forKey: AppLanguage.storageKey)
        var reads = 0
        let preferences = {
            reads += 1
            return DataExportPayload.Preferences.read(from: defaults)
        }
        for selected in [false, true] {
            let text = DataExportPayload.text(selection: .init(launchpad: false, reminders: false, settings: selected),
                exportedAt: Date(timeIntervalSince1970: 0), launchpad: { [] }, pending: { [] }, history: { [] },
                settings: preferences)
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
            XCTAssertEqual(reads, selected ? 1 : 0)
            if selected { XCTAssertEqual((object["settings"] as? [String: Any])?["language"] as? String, "en") }
            else { XCTAssertNil(object["settings"]) }
        }
        XCTAssertEqual(defaults.string(forKey: AppLanguage.storageKey), "en")
    }

    func testDataExportMasksStructuredAddressesWithoutScheme() {
        for input in ["nas.example.test:5443/private?custom=fixture-query#fixture-fragment",
                      "fixture-user:fixture-pass@nas.example.test/private",
                      "192.0.2.45:5000/private?custom=fixture-query", "192.0.2.45",
                      "[2001:db8::1]:5443/private?custom=fixture-query", "[2001:db8::1]",
                      "//nas.example.test/private", "nas.local", "localhost:8000/private"] {
            XCTAssertEqual(DiagnosticLogStore.redactedExportText(input), "<redacted-address>", input)
        }
    }

    func testDataExportMasksEmbeddedBareAddressesAndPreservesSurroundingText() {
        let input = "🎬前 nas.example.test:5443/private?custom=fixture-query 中 [2001:db8::1]/private 后"
        let result = DiagnosticLogStore.redactedExportText(input)
        XCTAssertEqual(result, "🎬前 <redacted-address> 中 <redacted-address> 后")
        for (input, expected) in [
            ("server=nas.example.test:5443/private?custom=fixture-query", "server=<redacted-address>"),
            ("目标:[2001:db8::1]/private", "目标:<redacted-address>"),
            ("url=//nas.example.test/private", "url=<redacted-address>")
        ] {
            XCTAssertEqual(DiagnosticLogStore.redactedExportText(input), expected)
        }
        let url = "https://nas.example.test/private?custom=fixture-query"
        XCTAssertEqual(DiagnosticLogStore.redactedExportText("url=" + url),
                       "url=" + DiagnosticLogStore.redactedURL(URL(string: url)!))
    }

    func testDataExportPreservesDottedNamesAndVersionsWithoutAddressStructure() {
        for input in ["Movie.2026.1080p.mkv", "v1.2.3", "字幕.srt", "archive.tar.gz",
                      "1.2.3", "第1.2章", "状态.ready", "version=1.2.3", "nas.example.test"] {
            XCTAssertEqual(DiagnosticLogStore.redactedExportText(input), input)
        }
        // A bare DNS-looking label can also be a filename; no anonymity claim.
    }

    func testDataExportBareAddressProtectionIsIdempotentAndExportOnly() {
        let input = "nas.example.test:5443/private?custom=fixture-query"
        let once = DiagnosticLogStore.redactedExportText(input)
        XCTAssertEqual(once, "<redacted-address>")
        XCTAssertEqual(DiagnosticLogStore.redactedExportText(once), once)
        XCTAssertEqual(DiagnosticLogStore.redactedDetail(input), input,
                       "Export-only address rules must not alter telemetry text")
        let mixed = "https://nas.example.test/private?custom=fixture-query " + input
        let result = DiagnosticLogStore.redactedExportText(mixed)
        XCTAssertFalse(result.contains("private"))
        XCTAssertFalse(result.contains("fixture-query"))
        XCTAssertTrue(result.hasSuffix(" <redacted-address>"))
    }

    func testDataExportPayloadProtectsBareAddressesWithoutMutatingInputOrAddingFields() throws {
        let address = "nas.example.test:5443/private?custom=fixture-query"
        let task = exportPayloadTask(kind: "future-fixture-kind-secret", title: address,
                                     subtitle: "Movie.2026.1080p.mkv")
        let object = try exportPayloadObject(services: [.init(name: address, category: .media, visible: true)],
                                             pending: [task])
        let services = try XCTUnwrap(object["launchpad"] as? [[String: Any]])
        let reminders = try XCTUnwrap(object["reminders"] as? [String: [[String: Any]]])
        let item = try XCTUnwrap(reminders["pending"]?.first)
        XCTAssertEqual(services.first?["name"] as? String, "<redacted-address>")
        XCTAssertEqual(item["title"] as? String, "<redacted-address>")
        XCTAssertEqual(item["target"] as? String, "Movie.2026.1080p.mkv")
        XCTAssertEqual(Set(item.keys), ["id", "title", "target", "createdAt", "daysBefore", "muted"])
        XCTAssertEqual(item["id"] as? String, task.id.uuidString)
        XCTAssertEqual(task.title, address)
        XCTAssertEqual(task.kindRawValue, "future-fixture-kind-secret")
    }

    func testDataExportRedactsEntireQuotedSecretsIncludingEscapesAndLineBreaks() {
        let input = #"{"password":"alpha beta, gamma; delta", "token":"escaped \" phrase", "cookie":"one\ntwo"}"#
        let result = DiagnosticLogStore.redactedExportText(input)
        for secret in ["alpha", "beta", "gamma", "delta", "escaped", "phrase", "one", "two"] {
            XCTAssertFalse(result.contains(secret), result)
        }
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: Data(result.utf8)))
    }

    func testDataExportRedactsSingleQuotedAndUnquotedSecretsBeforeHostHeuristic() {
        for input in ["password='single quoted secret'", "password=synthetic.secret.with.dots",
                      "Authorization: Basic Zml4dHVyZTpvbmx5", "token=unquoted value with spaces",
                      "AccessToken=fixture-access", "refreshToken=fixture-refresh",
                      "clientSecret=fixture-client", "Set-Cookie=fixture-cookie"] {
            let result = DiagnosticLogStore.redactedExportText(input)
            for secret in ["single", "quoted", "secret", "synthetic", "dots", "Zml4dHVyZTpvbmx5", "unquoted", "spaces",
                           "fixture-access", "fixture-refresh", "fixture-client", "fixture-cookie"] {
                XCTAssertFalse(result.contains(secret), result)
            }
            XCTAssertTrue(result.contains("<redacted>"), result)
        }
    }

    func testDataExportRedactsEmbeddedURLsWithoutDiscardingSurroundingText() {
        let input = "before https://fixture-user:fixture-pass@nas.example.test:5443/private-folder?custom=fixture-query#fixture-fragment after"
        let result = DiagnosticLogStore.redactedExportText(input)
        for secret in ["fixture-user", "fixture-pass", "private-folder", "fixture-query", "fixture-fragment"] {
            XCTAssertFalse(result.contains(secret), result)
        }
        XCTAssertTrue(result.hasPrefix("before https://"))
        XCTAssertTrue(result.hasSuffix(" after"))
        XCTAssertTrue(result.contains(":5443"))
    }

    func testDataExportPreservesSafeTextAndDoesNotTreatLongerKeysAsCredentials() {
        let input = "整理电影提醒；notpassword=public-label，tokenization=enabled"
        XCTAssertEqual(DiagnosticLogStore.redactedExportText(input), input)
        XCTAssertEqual(DiagnosticLogStore.redactedExportText("普通提醒"), "普通提醒")
    }

    func testDataExportKeepsURLAndPairingProtectionAndIsIdempotent() {
        let url = "https://fixture-user:fixture-pass@nas.example.test/private?token=fixture-token#fixture-fragment"
        XCTAssertEqual(DiagnosticLogStore.redactedExportText(url),
                       DiagnosticLogStore.redactedURL(URL(string: url)!))
        let once = DiagnosticLogStore.redactedExportText("token=fixture-token, pairingCode=123456")
        XCTAssertFalse(once.contains("fixture-token"))
        XCTAssertFalse(once.contains("123456"))
        XCTAssertEqual(DiagnosticLogStore.redactedExportText(once), once)
    }

    func testDataExportFreeTextIsNotGuaranteedAnonymous() {
        let input = "联系合成人物甲，保存到个人目录甲"
        XCTAssertEqual(DiagnosticLogStore.redactedExportText(input), input,
                       "Recognized secret redaction must not be described as strict anonymization")
    }

    func testDataExportRedactsUnterminatedQuotedSecretsAndActualLineBreaks() {
        for input in ["password=\"first-secret\nsecond-secret", "cookie='unfinished-secret",
                      "password=\"dangling-secret\\", "cookie='dangling-secret\\"] {
            let result = DiagnosticLogStore.redactedExportText(input)
            for secret in ["first-secret", "second-secret", "unfinished-secret", "dangling-secret"] {
                XCTAssertFalse(result.contains(secret), result)
            }
            XCTAssertTrue(result.contains("<redacted>"), result)
        }
    }

    func testDataExportRedactsMultipleUnicodeURLsAndPreservesSafeFields() {
        let input = "🎬前 https://first.example.test/私有甲?key=secret-one 中 ftp://fixture:secret-two@second.example.test/私有乙 后"
        let result = DiagnosticLogStore.redactedExportText(input)
        for secret in ["私有甲", "私有乙", "secret-one", "secret-two", "fixture:"] {
            XCTAssertFalse(result.contains(secret), result)
        }
        XCTAssertTrue(result.hasPrefix("🎬前 https://"))
        XCTAssertTrue(result.contains(" 中 ftp://"))
        XCTAssertTrue(result.hasSuffix(" 后"))
        XCTAssertEqual(DiagnosticLogStore.redactedExportText("visible=true, count=2"), "visible=true, count=2")
        XCTAssertEqual(DiagnosticLogStore.redactedExportText(""), "")
    }

    @MainActor
    func testDiagnosticPrivacySensitiveFieldsAreMaskedBeforeMemoryAndPersistence() async throws {
        let suite = "nastart-diagnostic-privacy-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let store = DiagnosticLogStore(defaults: defaults, persistenceKey: "entries")
        defer { store.clear(); defaults.removePersistentDomain(forName: suite) }
        store.record(.error, categoryKey: "fixture", messageKey: "fixture", details: [
            "password": "fixture secret, with separators", "Authorization": "Basic fixture-authorization",
            "AccessToken": "fixture-access", "refreshToken": "fixture-refresh",
            "clientSecret": "fixture-client", "Set-Cookie": "fixture-cookie",
            "path": "/private/fixture-name", "durationMs": "125.5", "playbackTraceID": "1234abcd"
        ])
        let deadline = ProcessInfo.processInfo.systemUptime + 2
        var saved: [DiagnosticLogEntry] = []
        while ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(nanoseconds: 20_000_000)
            if let data = defaults.data(forKey: "entries"),
               let entries = try? JSONDecoder().decode([DiagnosticLogEntry].self, from: data), !entries.isEmpty {
                saved = entries; break
            }
        }
        let memory = try XCTUnwrap(store.entries.first)
        let persisted = try XCTUnwrap(saved.first)
        for value in [memory.detail, persisted.detail, memory.exportLine] {
            for secret in ["fixture secret", "separators", "fixture-authorization", "fixture-name",
                           "fixture-access", "fixture-refresh", "fixture-client", "fixture-cookie"] {
                XCTAssertFalse(value.contains(secret), value)
            }
            XCTAssertTrue(value.contains("durationMs=125.5"), value)
            XCTAssertTrue(value.contains("playbackTraceID=1234abcd"), value)
        }
    }

    func testDiagnosticPrivacyQuotedSecretsAndEmbeddedURLsAreMasked() {
        let input = #"error={"password":"alpha beta, gamma", "token":"escaped \" phrase"}; url=https://fixture:secret@nas.example.test/private?custom=hidden#fragment"#
        let result = DiagnosticLogStore.redactedDetail(input)
        for secret in ["alpha", "beta", "gamma", "escaped", "phrase", "fixture:", "secret", "private", "hidden", "fragment"] {
            XCTAssertFalse(result.contains(secret), result)
        }
        for input in ["password=\"dangling-secret\\", "cookie='unfinished-secret\nnext-secret"] {
            let value = DiagnosticLogStore.redactedDetail(input)
            for secret in ["dangling-secret", "unfinished-secret", "next-secret"] {
                XCTAssertFalse(value.contains(secret), value)
            }
        }
    }

    func testDiagnosticPrivacyTelemetryValuesAndSortingRemainStable() {
        let input = ["playbackTraceID": "1234abcd", "durationMs": "125.5", "status": "206",
                     "planID": "89abcdef", "pathDepth": "3", "tokenCount": "2", "empty": ""]
        XCTAssertEqual(DiagnosticLogStore.redactedDetails(input),
                       "durationMs=125.5, pathDepth=3, planID=89abcdef, playbackTraceID=1234abcd, status=206, tokenCount=2")
        for input in ["0.0417", "durationMs=125.5", "notpassword=public tokenization=enabled"] {
            XCTAssertEqual(DiagnosticLogStore.redactedDetail(input), input)
        }
        XCTAssertEqual(DiagnosticLogStore.redactedDetails([" PASSWORD ": "fixture-secret"]),
                       " PASSWORD =<redacted>")
    }

    func testDiagnosticPrivacyLegacyDisplayIsSanitizedWithoutMutatingEvidence() {
        let raw = #"{"password":"legacy first second","durationMs":125.5}"#
        let entry = DiagnosticLogEntry(date: Date(timeIntervalSince1970: 0), level: .error,
                                       categoryKey: "fixture", messageKey: "fixture", detail: raw)
        XCTAssertEqual(entry.detail, raw)
        for text in [entry.exportLine, DiagnosticLogStore.redactedDetail(entry.detail)] {
            XCTAssertFalse(text.contains("first"), text)
            XCTAssertFalse(text.contains("second"), text)
            XCTAssertTrue(text.contains("125.5"), text)
        }
    }

    func testDiagnosticPrivacyQuotedJSONRemainsValidAndRedactionIsIdempotent() throws {
        let input = #"{"password":"quoted secret, with separators","status":206}"#
        let once = DiagnosticLogStore.redactedDetail(input)
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: Data(once.utf8)))
        XCTAssertFalse(once.contains("secret"), once)
        XCTAssertFalse(once.contains("separators"), once)
        XCTAssertEqual(DiagnosticLogStore.redactedDetail(once), once)
    }

    func testDiagnosticPrivacyOrdinaryNamesAreNotGuaranteedAnonymous() {
        let value = "NAS 合成人物甲；自填事项甲"
        XCTAssertEqual(DiagnosticLogStore.redactedDetail(value), value)
    }

    func testDiagnosticRedactionMasksCredentialsAndPairingCodes() {
        let detail = DiagnosticLogStore.redactedDetail(
            "token=abc123, pairingCode=123456, Authorization=Bearer secret-token, url=https://user:password@example.com"
        )
        XCTAssertFalse(detail.contains("abc123"))
        XCTAssertFalse(detail.contains("123456"))
        XCTAssertFalse(detail.contains("secret-token"))
        XCTAssertFalse(detail.contains("user:password"))
        XCTAssertTrue(detail.contains("<redacted>"))
    }

    @MainActor
    func testDirectoryEvidenceSurvivesPlaybackDiagnosticFlood() async throws {
        let name = "diagnostic-folder-rotation-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = DiagnosticLogStore(defaults: defaults, persistenceKey: "entries")
        store.record(.info, categoryKey: "diagnostics.category.dsm_api",
                     messageKey: "diagnostics.files.folder_operation",
                     details: ["folderOperationID": "A1234567", "listingRequests": "2", "finalOffset": "3"],
                     retainForPlayback: true)
        store.record(.info, categoryKey: "diagnostics.category.dsm_api",
                     messageKey: "diagnostics.files.folder_search",
                     details: ["folderOperationID": "A1234567", "matchedEntries": "1"],
                     retainForPlayback: true)
        for index in 0...1_000 {
            store.record(.info, categoryKey: "test", messageKey: "playback_flood",
                         details: ["index": String(index)], retainForPlayback: true)
        }
        let deadline = ProcessInfo.processInfo.systemUptime + 5
        while store.entries.last?.detail != "index=1000", ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertFalse(store.entries.contains { $0.detail.contains("A1234567") })
        let export = store.exportText(currentLaunchOnly: true)
        XCTAssertTrue(export.contains("folderOperationID=A1234567"))
        XCTAssertTrue(export.contains("finalOffset=3"))
        XCTAssertTrue(export.contains("matchedEntries=1"))
    }

    @MainActor
    func testPlaybackEvidenceSurvivesDiagnosticRotationAndReload() async throws {
        let name = "diagnostic-retention-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let initial = DiagnosticLogEntry(date: Date(), level: .info, categoryKey: "test", messageKey: "startup_ring_only", detail: "")
        defaults.set(try JSONEncoder().encode(Array(repeating: initial, count: 1_000)), forKey: "entries")
        let store = DiagnosticLogStore(defaults: defaults, persistenceKey: "entries")
        store.record(.info, categoryKey: "test", messageKey: "retained_playback_window",
                     details: ["playbackTraceID": "fixture", "physicalFootprintBytes": "1234"], retainForPlayback: true)
        let deadline = ProcessInfo.processInfo.systemUptime + 3
        while defaults.data(forKey: "entries.playback") == nil && ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(for: .milliseconds(30))
        }
        XCTAssertNotNil(defaults.data(forKey: "entries.playback"))
        // Simulate rotation of the general log without generating a thousand console messages.
        defaults.set(try JSONEncoder().encode([initial]), forKey: "entries")
        let restored = DiagnosticLogStore(defaults: defaults, persistenceKey: "entries")
        XCTAssertFalse(restored.entries.contains { $0.messageKey == "retained_playback_window" })
        XCTAssertTrue(restored.exportText().contains("retained_playback_window"))
        XCTAssertTrue(restored.exportText().contains("physicalFootprintBytes=1234"))
    }

    @MainActor
    func testContinuousDiagnosticsPersistBeforeLoggingStops() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "diagnostic-stream-\(UUID())"))
        let store = DiagnosticLogStore(defaults: defaults, persistenceKey: "entries")
        defer { store.clear() }
        let deadline = ProcessInfo.processInfo.systemUptime + 2
        var persistedWhileProducing = false
        while ProcessInfo.processInfo.systemUptime < deadline {
            store.record(.info, categoryKey: "test", messageKey: "continuous")
            try await Task.sleep(nanoseconds: 30_000_000)
            if let data = defaults.data(forKey: "entries"),
               let entries = try? JSONDecoder().decode([DiagnosticLogEntry].self, from: data),
               !entries.isEmpty {
                persistedWhileProducing = true
                break
            }
        }
        XCTAssertTrue(persistedWhileProducing,
                      "Continuous events must be saved without waiting for a quiet period")
    }

    func testPlaybackStageTimingDoesNotTurnMissingOrInvalidStagesIntoFastResults() {
        XCTAssertEqual(PlaybackStageTiming.milliseconds(start: 0, end: 1), "unknown")
        XCTAssertEqual(PlaybackStageTiming.milliseconds(start: 5, end: 0), "unknown")
        XCTAssertEqual(PlaybackStageTiming.milliseconds(start: 5, end: 4), "unknown")
        XCTAssertEqual(PlaybackStageTiming.milliseconds(start: .nan, end: 6), "unknown")
        XCTAssertEqual(PlaybackStageTiming.milliseconds(start: 5, end: .infinity), "unknown")
        XCTAssertEqual(PlaybackStageTiming.milliseconds(start: 5, end: 5.125), "125.0")
    }

    @MainActor
    func testDiagnosticErrorFlushesPendingBatchAndClearDoesNotResurrectIt() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "diagnostic-error-\(UUID())"))
        let store = DiagnosticLogStore(defaults: defaults, persistenceKey: "entries")
        defer { store.clear() }
        store.record(.info, categoryKey: "test", messageKey: "pending")
        try await Task.sleep(nanoseconds: 30_000_000)
        store.record(.error, categoryKey: "test", messageKey: "failure")
        let deadline = ProcessInfo.processInfo.systemUptime + 0.5
        var errorSaved = false
        while ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(nanoseconds: 20_000_000)
            if let data = defaults.data(forKey: "entries"),
               let entries = try? JSONDecoder().decode([DiagnosticLogEntry].self, from: data),
               entries.last?.level == .error {
                errorSaved = true
                break
            }
        }
        XCTAssertTrue(errorSaved, "Errors must save before the normal 750ms batch deadline")
        store.record(.info, categoryKey: "test", messageKey: "pending-clear")
        try await Task.sleep(nanoseconds: 30_000_000)
        store.clear()
        try await Task.sleep(nanoseconds: 900_000_000)
        XCTAssertNil(defaults.data(forKey: "entries"))
        XCTAssertTrue(store.entries.isEmpty)
    }

    func testNetworkErrorClassificationUsesStableCategories() {
        XCTAssertEqual(NetworkErrorKind.classify(URLError(.timedOut)), .timeout)
        XCTAssertEqual(NetworkErrorKind.classify(URLError(.notConnectedToInternet)), .unreachable)
        XCTAssertEqual(NetworkErrorKind.classify(URLError(.badURL)), .invalidAddress)
        XCTAssertEqual(NetworkErrorKind.classify(URLError(.userAuthenticationRequired)), .authentication)
        XCTAssertEqual(NetworkErrorKind.classify(DSMClientError.insecureHTTP), .insecureTransport)
        XCTAssertEqual(NetworkErrorKind.classify(AgentClientError.unauthorized), .authentication)
        XCTAssertEqual(NetworkErrorKind.classify(KeychainStoreError.encodingFailed), .storage)
        XCTAssertEqual(NetworkErrorKind.diagnosticMessage(for: DSMClientError.apiFailed(code: 403)), "apiFailure:403")
    }

    func testDiagnosticURLRedactionDropsPathQueryAndCredentials() {
        let url = URL(string: "https://user:password@example.com/private?token=secret")!
        let redacted = DiagnosticLogStore.redactedURL(url)
        XCTAssertFalse(redacted.contains("user"))
        XCTAssertFalse(redacted.contains("password"))
        XCTAssertFalse(redacted.contains("private"))
        XCTAssertFalse(redacted.contains("token"))
        XCTAssertFalse(redacted.contains("secret"))
        XCTAssertTrue(redacted.hasPrefix("https://"))
    }

    func testAgentURLPolicyRejectsQueryAndFragment() {
        XCTAssertThrowsError(
            try AgentClient(
                baseURL: URL(string: "https://example.com?token=secret")!,
                allowsSelfSignedCertificates: false
            )
        ) { error in
            guard case AgentClientError.invalidAddress = error else {
                return XCTFail("Expected invalidAddress, got \(error)")
            }
        }
    }

    func testLocalTaskStateDeduplicatesAndBoundsHistory() {
        let pendingID = UUID()
        let pending = TaskItem(
            id: pendingID,
            title: "Pending",
            subtitle: "",
            symbol: "checkmark",
            isUrgent: false
        )
        let completedTasks = (0...LocalTaskStore.maxHistoryCount).map { index -> TaskItem in
            var task = TaskItem(
                id: UUID(),
                title: "Completed \(index)",
                subtitle: "",
                symbol: "checkmark",
                isUrgent: false
            )
            task.completedAt = Date()
            return task
        }

        let state = LocalTaskStore.normalizedState(
            pending: [pending, pending],
            history: completedTasks
        )
        XCTAssertEqual(state.pending.map(\.id), [pendingID])
        XCTAssertEqual(state.history.count, LocalTaskStore.maxHistoryCount)
        XCTAssertEqual(state.history.map(\.id), completedTasks.prefix(LocalTaskStore.maxHistoryCount).map(\.id))
    }

    func testCloudSyncMergePolicyProtectsNewerLocalChanges() {
        let localDate = Date(timeIntervalSince1970: 2_000)
        XCTAssertEqual(
            CloudSyncMergePolicy.decision(
                remoteUpdatedAt: Date(timeIntervalSince1970: 1_999),
                localChangedAt: localDate
            ),
            .uploadLocal
        )
        XCTAssertEqual(
            CloudSyncMergePolicy.decision(
                remoteUpdatedAt: Date(timeIntervalSince1970: 2_001),
                localChangedAt: localDate
            ),
            .applyRemote
        )
        XCTAssertEqual(
            CloudSyncMergePolicy.decision(remoteUpdatedAt: nil, localChangedAt: localDate),
            .uploadLocal
        )
    }

    @MainActor
    func testFailedInventorySurvivesSnapshotRoundTripAndAnotherRefresh() throws {
        let media = Self.inventoryService(source: .container)
        let package = Self.inventoryService(source: .package)
        let container = DockerContainer(id: UUID(), name: "fixture", image: "fixture:latest",
            status: .online, cpu: nil, memoryText: "-", memoryBytes: nil, memoryPercent: nil, ports: [])
        let store = AppDataStore(provider: Self.inventorySnapshot(services: [media, package], containers: [container]))
        let failed = Self.inventorySnapshot(containerAvailable: false, packageAvailable: false)
        store.reload(from: failed, persistSnapshot: false)

        let retained = try XCTUnwrap(store.dsmSnapshotForPersistence())
        let decoded = try JSONDecoder().decode(DSMDataSnapshot.self, from: JSONEncoder().encode(retained))
        XCTAssertEqual(Set(decoded.services.map(\.id)), Set([media.id, package.id]))
        XCTAssertEqual(decoded.containers.map(\.id), [container.id])
        XCTAssertFalse(decoded.containerInventoryAvailable, "retained inventory is not a successful live response")
        XCTAssertFalse(decoded.packageInventoryAvailable)
        let relaunched = AppDataStore(provider: decoded)
        relaunched.reload(from: failed, persistSnapshot: false)
        XCTAssertTrue(relaunched.services.contains { $0.id == media.id && $0.endpoint == media.endpoint })
        XCTAssertTrue(relaunched.services.contains { $0.id == package.id })
        XCTAssertEqual(relaunched.containers.map(\.id), [container.id])
    }

    @MainActor
    func testSuccessfulEmptyInventoryStillRemovesServicesAcrossColdReload() throws {
        let media = Self.inventoryService(source: .container)
        let package = Self.inventoryService(source: .package)
        let store = AppDataStore(provider: Self.inventorySnapshot(services: [media, package]))
        store.reload(from: Self.inventorySnapshot(packageAvailable: false), persistSnapshot: false)
        let partial = try XCTUnwrap(store.dsmSnapshotForPersistence())
        XCTAssertFalse(partial.services.contains { $0.id == media.id }, "successful empty container inventory is authoritative")
        XCTAssertTrue(partial.services.contains { $0.id == package.id }, "independent failed package inventory must survive")
        store.reload(from: Self.inventorySnapshot(), persistSnapshot: false)
        let decoded = try JSONDecoder().decode(DSMDataSnapshot.self,
            from: JSONEncoder().encode(XCTUnwrap(store.dsmSnapshotForPersistence())))
        let relaunched = AppDataStore(provider: decoded)
        XCTAssertFalse(relaunched.services.contains { $0.id == media.id || $0.id == package.id })
        XCTAssertTrue(decoded.containers.isEmpty)
    }

    @MainActor
    func testCachedInventoryKeepsRetainedProxyEndpointAndExcludesManualServices() throws {
        let id = UUID()
        let proxy = Self.inventoryService(id: id, source: .reverseProxy, endpoint: "https://media.example.test")
        let raw = Self.inventoryService(id: id, source: .container, endpoint: "http://container.example.test:8096")
        let manual = Self.inventoryService(source: .manual)
        let store = AppDataStore(provider: Self.inventorySnapshot(services: [proxy]))
        store.reload(from: Self.inventorySnapshot(services: [raw, manual], proxyAvailable: false), persistSnapshot: false)
        XCTAssertTrue(store.services.contains { $0.id == manual.id })
        let decoded = try JSONDecoder().decode(DSMDataSnapshot.self,
            from: JSONEncoder().encode(XCTUnwrap(store.dsmSnapshotForPersistence())))
        XCTAssertEqual(decoded.services.first { $0.id == id }?.endpoint, proxy.endpoint)
        XCTAssertEqual(decoded.services.first { $0.id == id }?.source, .reverseProxy)
        XCTAssertFalse(decoded.reverseProxyInventoryAvailable)
        XCTAssertFalse(decoded.services.contains { $0.source == .manual }, "manual services use their own store")
    }

    func testP2NoteColorMeetsWCAGAAAcrossLightAndDarkCanvas() {
        func luminance(_ c: UIColor) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            XCTAssertTrue(c.getRed(&r, green: &g, blue: &b, alpha: &a))
            func lin(_ v: CGFloat) -> Double {
                let d = Double(v)
                return d <= 0.03928 ? d / 12.92 : pow((d + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        }
        func contrast(_ a: UIColor, _ b: UIColor) -> Double {
            let l1 = luminance(a), l2 = luminance(b)
            return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
        }

        let note = UIColor(DeviceInformationStyle.note)
        let lightNote = note.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let lightCanvas = UIColor(red: 0.976, green: 0.976, blue: 0.969, alpha: 1)
        let lightSurface = UIColor.white
        XCTAssertGreaterThanOrEqual(contrast(lightNote, lightCanvas), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(lightNote, lightSurface), 4.5)

        let darkNote = note.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        let darkCanvas = UIColor(red: 0.071, green: 0.071, blue: 0.078, alpha: 1)
        let darkSurface = UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1)
        XCTAssertGreaterThanOrEqual(contrast(darkNote, darkCanvas), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(darkNote, darkSurface), 4.5)

        for semanticColor in [AppTheme.secondaryInk, AppTheme.accentDeep] {
            let resolvedLight = UIColor(semanticColor).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            let resolvedDark = UIColor(semanticColor).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
            XCTAssertGreaterThanOrEqual(contrast(resolvedLight, lightCanvas), 4.5)
            XCTAssertGreaterThanOrEqual(contrast(resolvedLight, lightSurface), 4.5)
            XCTAssertGreaterThanOrEqual(contrast(resolvedDark, darkCanvas), 4.5)
            XCTAssertGreaterThanOrEqual(contrast(resolvedDark, darkSurface), 4.5)
        }

        // Verify the resolved colors with the same glass stops used by the app.
        for (style, isDark, overlay) in [(UIUserInterfaceStyle.light, false, 0.18), (.dark, true, 0.07)] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            for (ink, fill) in [(AppTheme.secondaryInk, AppTheme.pillFill),
                                (AppTheme.accentText, AppTheme.softAccent),
                                (AppTheme.invertedForeground, AppTheme.invertedBackground)] {
                XCTAssertGreaterThanOrEqual(contrast(UIColor(ink).resolvedColor(with: traits),
                                                       UIColor(fill).resolvedColor(with: traits)), 4.5)
            }
            for stop in AppTheme.glassColors(dark: isDark) {
                let canvas = UIColor(stop)
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                XCTAssertTrue(canvas.getRed(&r, green: &g, blue: &b, alpha: &a))
                let fill = CGFloat(overlay)
                let card = UIColor(red: fill + (1 - fill) * r, green: fill + (1 - fill) * g,
                                   blue: fill + (1 - fill) * b, alpha: 1)
                for ink in [DeviceInformationStyle.note, AppTheme.accentText, MediaReadableInk.direct] {
                    let text = UIColor(ink).resolvedColor(with: traits)
                    XCTAssertGreaterThanOrEqual(contrast(text, canvas), 4.5)
                    XCTAssertGreaterThanOrEqual(contrast(text, card), 4.5)
                }
            }
        }
    }

    func testP2MediaInformationPageLayoutThresholds() {
        for narrow in [CGFloat(390), 440, 820, 899] {
            XCTAssertFalse(MediaInformationPageLayout.usesStackedColumns(width: narrow, accessibilitySize: false),
                           "width \(narrow) must stay single column")
        }
        for wide in [CGFloat(900), 1024, 1180, 1366] {
            XCTAssertTrue(MediaInformationPageLayout.usesStackedColumns(width: wide, accessibilitySize: false),
                          "width \(wide) at standard text must split into 2 columns")
            XCTAssertFalse(MediaInformationPageLayout.usesStackedColumns(width: wide, accessibilitySize: true),
                           "width \(wide) at accessibility text must collapse to single column")
            let leading = MediaInformationPageLayout.stackedLeadingWidth(for: wide)
            XCTAssertGreaterThanOrEqual(leading, 248)
            XCTAssertLessThanOrEqual(leading, 320)
        }
    }

    func testP2MigratedViewsKeepContinuousCanvasAndInlineTitleContract() throws {
        let appRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Nastart")

        let migratedBatch2And3Files = [
            "Features/Devices/DevicesView.swift",
            "Features/Devices/DeviceStatusViews.swift",
            "Features/Launchpad/AudioAirPlayDiagnostics.swift",
            "Features/Launchpad/AudioStationLibraryView.swift",
            "Features/Launchpad/EmbyLibraryView.swift",
            "Features/Launchpad/LaunchpadConnectionViews.swift",
            "Features/Launchpad/LaunchpadDirectMediaSetupView.swift",
            "Features/Launchpad/LaunchpadLayoutViews.swift",
            "Features/Launchpad/LaunchpadMediaLibraryViews.swift",
            "Features/Launchpad/LaunchpadServiceDetailViews.swift",
            "Features/Launchpad/NavidromeLibraryView.swift",
            "Features/Launchpad/PlexLibraryView.swift",
            "Features/Mine/MineView.swift",
            "Features/Mine/ThirdPartyAcknowledgementsView.swift",
            "Features/Tasks/TasksView.swift",
        ]
        for rel in migratedBatch2And3Files {
            let source = try String(contentsOf: appRoot.appendingPathComponent(rel), encoding: .utf8)
            XCTAssertFalse(source.contains(".nastartPageTheme()"),
                           "\(rel) regressed to non-continuous .nastartPageTheme()")
            XCTAssertFalse(source.contains(".nastartStackedPageList()"),
                           "\(rel) regressed to non-continuous .nastartStackedPageList()")
        }

        let launchpadSource = try String(
            contentsOf: appRoot.appendingPathComponent("Features/Launchpad/LaunchpadView.swift"),
            encoding: .utf8
        )
        let nonContinuousCalls = launchpadSource.components(separatedBy: ".nastartPageTheme()").count - 1
        XCTAssertEqual(nonContinuousCalls, 1,
                       "Only the black-toolbar video player sheet in LaunchpadView.swift may use plain .nastartPageTheme()")

        let tvRoot = appRoot.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("tvos/NastartTV/Sources")
        let tvEnumerator = try XCTUnwrap(FileManager.default.enumerator(at: tvRoot, includingPropertiesForKeys: nil))
        for case let fileURL as URL in tvEnumerator where fileURL.pathExtension == "swift" {
            let source = try String(contentsOf: fileURL, encoding: .utf8)
            if fileURL.lastPathComponent == "TVViews.swift" {
                let tvBareCount = source.components(separatedBy: ".tvPageTheme()").count - 1
                XCTAssertEqual(tvBareCount, 1,
                               "Expected only TVMediaDetailOfflineScene in TVViews.swift to keep bare .tvPageTheme()")
            } else {
                XCTAssertFalse(source.contains(".tvPageTheme()"),
                               "tvOS \(fileURL.lastPathComponent) regressed to non-continuous .tvPageTheme()")
            }
        }

        // Strict functional-text files must not silently drop back to dimmed .secondary outside system icons.
        for rel in [
            "Features/Devices/DeviceStatusViews.swift",
            "Features/Launchpad/LaunchpadDirectMediaSetupView.swift",
            "Features/Launchpad/LaunchpadMediaLibraryViews.swift",
            "Features/Mine/ThirdPartyAcknowledgementsView.swift",
        ] {
            let source = try String(contentsOf: appRoot.appendingPathComponent(rel), encoding: .utf8)
            XCTAssertFalse(source.contains(".foregroundStyle(.secondary)"),
                           "\(rel) should use DeviceInformationStyle.note instead of .secondary for functional copy")
        }

        // Every inline stacked list with a direct .navigationTitle must enforce .inline to prevent AX10 large-title overlap.
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(at: appRoot, includingPropertiesForKeys: nil))
        for case let fileURL as URL in enumerator where fileURL.pathExtension == "swift" {
            let lines = try String(contentsOf: fileURL, encoding: .utf8).components(separatedBy: .newlines)
            for (idx, line) in lines.enumerated() where line.contains(".nastartInlineStackedPageList()") {
                let window = lines[max(0, idx - 3)...min(lines.count - 1, idx + 8)].joined(separator: "\n")
                if window.contains(".navigationTitle(") {
                    let hasInline = window.contains(".navigationBarTitleDisplayMode(.inline)")
                        || window.contains(".nastartPaneNavigationTitle(")
                        || window.contains(".nastartRootNavigationTitle(")
                    XCTAssertTrue(hasInline,
                                  "\(fileURL.lastPathComponent):\(idx + 1) uses .nastartInlineStackedPageList() + .navigationTitle without .inline display mode")
                }
            }
        }
    }

    private static func inventoryService(id: UUID = UUID(), source: LaunchpadServiceSource,
                                         endpoint: String = "https://inventory.example.test") -> LaunchpadService {
        LaunchpadService(id: id, name: "Fixture", iconText: "F", category: .media, status: .online,
            subtitle: "", detail: "fixture", isMedia: true, cpu: nil, memoryText: nil,
            endpoint: URL(string: endpoint), source: source)
    }

    private static func inventorySnapshot(services: [LaunchpadService] = [], containers: [DockerContainer] = [],
                                          containerAvailable: Bool = true, packageAvailable: Bool = true,
                                          proxyAvailable: Bool = true) -> DSMDataSnapshot {
        let base = emptyDSMSnapshot()
        return DSMDataSnapshot(device: base.device, services: services, containers: containers,
            files: base.files, tasks: base.tasks, videoLibraryItems: base.videoLibraryItems,
            audioLibraryItems: base.audioLibraryItems, discoveredDevices: base.discoveredDevices,
            containerInventoryAvailable: containerAvailable, packageInventoryAvailable: packageAvailable,
            reverseProxyInventoryAvailable: proxyAvailable, agentHealth: base.agentHealth)
    }

    private static func emptyDSMSnapshot() -> DSMDataSnapshot {
        DSMDataSnapshot(
            device: NASDevice(
                id: UUID(),
                name: "DS920+",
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
            ),
            services: [],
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
}

/// Records transport facts only; no headers, credentials, or response bodies.
private final class DeviceProbeMetrics: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [URL: String] = [:]

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    didFinishCollecting metrics: URLSessionTaskMetrics) {
        guard let url = task.originalRequest?.url else { return }
        let transactions = metrics.transactionMetrics
        let summary = transactions.isEmpty ? "metrics=unavailable" : transactions.map {
            "proxy=\($0.isProxyConnection), protocol=\($0.networkProtocolName ?? "unknown"), reused=\($0.isReusedConnection)"
        }.joined(separator: "; ")
        lock.lock(); defer { lock.unlock() }
        values[url] = summary
    }

    func summary(for url: URL) -> String {
        lock.lock(); defer { lock.unlock() }
        return values[url] ?? "metrics=unavailable"
    }
}

/// Deliberately ignores cancellation to model a late external response.
@MainActor
private final class FolderLoadGate {
    let entered = XCTestExpectation(description: "directory operation entered")
    private var continuation: CheckedContinuation<[FileItem], Error>?
    func load() async throws -> [FileItem] {
        try await withCheckedThrowingContinuation {
            continuation = $0
            entered.fulfill()
        }
    }
    func finish(_ result: Result<[FileItem], Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }
}

/// Holds an actual URLSession logout response until a newer login has been published.
private final class DeferredLogoutFixture {
    let baseURL = URL(string: "https://logout.example.test")!
    let mainEntered = XCTestExpectation(description: "old DSM logout response held")
    let session: URLSession
    lazy var client = DSMClient(baseURL: baseURL, urlSession: session)
    private let id = UUID().uuidString
    private let lock = NSLock()
    private var targets: [String: String] = [:]
    private var pendingMain: DeferredLogoutProtocol?
    private let mainFails: Bool
    var logoutTargets: [String: String] { lock.lock(); defer { lock.unlock() }; return targets }

    init(mainFails: Bool) {
        self.mainFails = mainFails
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [DeferredLogoutProtocol.self]
        configuration.httpAdditionalHeaders = ["X-Logout-Fixture": id]
        session = URLSession(configuration: configuration)
        DeferredLogoutProtocol.install(id: id) { [weak self] proto in self?.respond(to: proto) }
    }
    deinit { session.invalidateAndCancel(); DeferredLogoutProtocol.remove(id: id) }

    private func respond(to proto: DeferredLogoutProtocol) {
        let query = URLComponents(url: proto.request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if query.first(where: { $0.name == "api" })?.value == "SYNO.API.Info" {
            proto.finish(Data(#"{"success":true,"data":{"SYNO.API.Auth":{"path":"auth.cgi","minVersion":6,"maxVersion":6}}}"#.utf8))
            return
        }
        XCTAssertEqual(query.first(where: { $0.name == "method" })?.value, "logout")
        let role = query.first(where: { $0.name == "session" })!.value!
        let sid = query.first(where: { $0.name == "_sid" })!.value!
        lock.lock()
        targets[role] = sid
        if role == "Nastart" { pendingMain = proto }
        lock.unlock()
        if role == "Nastart" { mainEntered.fulfill() }
        else { proto.finish(Data(#"{"success":true,"data":{}}"#.utf8)) }
    }

    func releaseMain() {
        lock.lock(); let proto = pendingMain; pendingMain = nil; lock.unlock()
        proto?.finish(Data((mainFails ? #"{"success":false,"error":{"code":119}}"# : #"{"success":true,"data":{}}"#).utf8))
    }
}

private final class DeferredLogoutProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var handlers: [String: (DeferredLogoutProtocol) -> Void] = [:]
    static func install(id: String, handler: @escaping (DeferredLogoutProtocol) -> Void) {
        lock.lock(); defer { lock.unlock() }; handlers[id] = handler
    }
    static func remove(id: String) { lock.lock(); defer { lock.unlock() }; handlers[id] = nil }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.lock(); let handler = Self.handlers[request.value(forHTTPHeaderField: "X-Logout-Fixture") ?? ""]; Self.lock.unlock()
        guard let handler else { client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse)); return }
        handler(self)
    }
    func finish(_ data: Data) {
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                       headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

/// Held metadata uses no sleeps: tests release a response only after both
/// configured GETs are active, so winner/cancellation order is deterministic.
private final class EndpointPreparationFixture {
    enum PostOutcome { case success, timeout, httpError, missingSID, rejected, unsupportedThenSuccess }
    static let validMetadata = #"{"success":true,"data":{"SYNO.API.Auth":{"path":"auth.cgi","maxVersion":6}}}"#
    let external = URL(string: "https://external.example.test:5001/dsm")!
    let lan = URL(string: "http://192.168.42.10:5000/dsm")!
    var endpoints: DSMConnectionEndpoints { .init(primaryDomain: external, lanAddress: lan) }
    let metadataStarted = XCTestExpectation(description: "both configured metadata requests started")
    let metadataStopped = XCTestExpectation(description: "cancelled metadata transport stopped")
    let session: URLSession
    private let id = UUID().uuidString
    private let lock = NSLock()
    private var held: [String: EndpointPreparationProtocol] = [:]
    private var gets: [String] = [], posts: [String] = [], stopped: [String] = [], versions: [Int] = []
    private var metadataClean = true, postClean = true
    private let holdMetadata: Bool
    private let metadataBody: String
    private let postOutcome: PostOutcome
    var getHosts: [String] { lock.lock(); defer { lock.unlock() }; return gets }
    var postHosts: [String] { lock.lock(); defer { lock.unlock() }; return posts }
    var cancelledHosts: [String] { lock.lock(); defer { lock.unlock() }; return stopped }
    var postVersions: [Int] { lock.lock(); defer { lock.unlock() }; return versions }
    var credentialFreeMetadata: Bool { lock.lock(); defer { lock.unlock() }; return metadataClean }
    var credentialsOnlyInPOSTBody: Bool { lock.lock(); defer { lock.unlock() }; return postClean }

    init(holdMetadata: Bool = false, metadataBody: String = validMetadata, postOutcome: PostOutcome = .success) {
        self.holdMetadata = holdMetadata; self.metadataBody = metadataBody; self.postOutcome = postOutcome
        metadataStarted.expectedFulfillmentCount = 2
        metadataStopped.expectedFulfillmentCount = 2
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [EndpointPreparationProtocol.self]
        configuration.httpAdditionalHeaders = ["X-Endpoint-Fixture": id]
        session = URLSession(configuration: configuration)
        EndpointPreparationProtocol.install(id: id, start: { [weak self] in self?.start($0) },
                                            stop: { [weak self] in self?.stop($0) })
    }
    deinit { session.invalidateAndCancel(); EndpointPreparationProtocol.remove(id: id) }

    func login(prepare: Bool = true, endpoints: DSMConnectionEndpoints? = nil) async throws -> DSMLoginResult {
        try await DSMClient.login(endpoints: endpoints ?? self.endpoints,
            account: "fixture-account", password: "fixture-password", preferredRoute: .external,
            prepareConfiguredEndpoints: prepare, urlSession: session, loginCooldown: DSMLoginCooldown(defaults: nil))
    }

    func finishMetadata(host: String, body: String? = nil, responseURL: URL? = nil) {
        lock.lock(); let pending = held.removeValue(forKey: host); lock.unlock()
        pending?.finish(body ?? metadataBody, responseURL: responseURL)
    }

    private func start(_ pending: EndpointPreparationProtocol) {
        let request = pending.request
        let host = request.url!.host!
        let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let secretNames = ["account", "passwd", "otp_code", "_sid"]
        if request.httpMethod != "POST" {
            lock.lock()
            gets.append(host)
            metadataClean = metadataClean && request.httpBody == nil && request.httpBodyStream == nil
                && !query.contains { secretNames.contains($0.name) }
                && query.first(where: { $0.name == "api" })?.value == "SYNO.API.Info"
            if holdMetadata { held[host] = pending }
            lock.unlock()
            metadataStarted.fulfill()
            if !holdMetadata { pending.finish(metadataBody) }
            return
        }
        var body = request.httpBody ?? Data()
        if body.isEmpty, let stream = request.httpBodyStream {
            stream.open(); defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 1024)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                body.append(contentsOf: buffer.prefix(count))
            }
        }
        let form = URLComponents(string: "https://fixture.test/?" + String(decoding: body, as: UTF8.self))?.queryItems ?? []
        lock.lock()
        posts.append(host)
        versions.append(Int(form.first(where: { $0.name == "version" })?.value ?? "") ?? -1)
        let count = posts.count
        postClean = postClean && !query.contains { secretNames.contains($0.name) }
            && form.first(where: { $0.name == "account" })?.value == "fixture-account"
            && form.first(where: { $0.name == "passwd" })?.value == "fixture-password"
        lock.unlock()
        switch postOutcome {
        case .timeout: pending.fail(URLError(.timedOut))
        case .httpError: pending.finish("bad gateway", status: 502)
        case .missingSID: pending.finish(#"{"success":true,"data":{}}"#)
        case .rejected: pending.finish(#"{"success":false,"error":{"code":400}}"#)
        case .unsupportedThenSuccess where count == 1:
            pending.finish(#"{"success":false,"error":{"code":104}}"#)
        default: pending.finish(#"{"success":true,"data":{"sid":"prepared-session"}}"#)
        }
    }
    private func stop(_ pending: EndpointPreparationProtocol) {
        lock.lock(); defer { lock.unlock() }
        stopped.append(pending.request.url!.host!)
        held[pending.request.url!.host!] = nil
        metadataStopped.fulfill()
    }
}

private final class EndpointPreparationProtocol: URLProtocol {
    private static let registryLock = NSLock()
    private static var handlers: [String: (start: (EndpointPreparationProtocol) -> Void,
                                          stop: (EndpointPreparationProtocol) -> Void)] = [:]
    private let stateLock = NSRecursiveLock()
    private var completed = false
    static func install(id: String, start: @escaping (EndpointPreparationProtocol) -> Void,
                        stop: @escaping (EndpointPreparationProtocol) -> Void) {
        registryLock.lock(); defer { registryLock.unlock() }; handlers[id] = (start, stop)
    }
    static func remove(id: String) { registryLock.lock(); defer { registryLock.unlock() }; handlers[id] = nil }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.registryLock.lock()
        let handler = Self.handlers[request.value(forHTTPHeaderField: "X-Endpoint-Fixture") ?? ""]?.start
        Self.registryLock.unlock()
        guard let handler else { fail(URLError(.badServerResponse)); return }
        handler(self)
    }
    override func stopLoading() {
        stateLock.lock(); defer { stateLock.unlock() }
        guard !completed else { return }; completed = true
        Self.registryLock.lock()
        let handler = Self.handlers[request.value(forHTTPHeaderField: "X-Endpoint-Fixture") ?? ""]?.stop
        Self.registryLock.unlock()
        handler?(self)
    }
    func finish(_ body: String, status: Int = 200, responseURL: URL? = nil) {
        stateLock.lock(); defer { stateLock.unlock() }
        guard !completed else { return }; completed = true
        let response = HTTPURLResponse(url: responseURL ?? request.url!, statusCode: status, httpVersion: nil,
                                       headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    func fail(_ error: Error) {
        stateLock.lock(); defer { stateLock.unlock() }
        guard !completed else { return }; completed = true
        client?.urlProtocol(self, didFailWithError: error)
    }
}

private final class AuthenticationAPIFixture {
    let baseURL: URL
    let session: URLSession
    private let id = UUID().uuidString
    private let lock = NSLock()
    private var targets: [String: String] = [:]
    private var credentialPosts = 0
    private var credentialForm: String?
    var logoutTargets: [String: String] { lock.lock(); defer { lock.unlock() }; return targets }
    var loginAttempts: Int { lock.lock(); defer { lock.unlock() }; return credentialPosts }
    var lastCredentialForm: String? { lock.lock(); defer { lock.unlock() }; return credentialForm }

    init(failFileStation: Bool = false, loginResponses: [String]? = nil, loginHTTPStatus: Int = 200,
         uniqueOrigin: Bool = false) {
        baseURL = uniqueOrigin ? URL(string: "https://\(id.lowercased()).example.test")!
            : URL(string: "https://authentication.example.test")!
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FolderAPIProtocol.self]
        configuration.httpAdditionalHeaders = ["X-Folder-Fixture": id,
                                                "X-Login-Fixture-Status": String(loginHTTPStatus)]
        session = URLSession(configuration: configuration)
        FolderAPIProtocol.install(id: id) { [weak self] request in
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if query.first(where: { $0.name == "api" })?.value == "SYNO.API.Info" {
                return Data(#"{"success":true,"data":{"SYNO.API.Auth":{"path":"auth.cgi","minVersion":6,"maxVersion":6}}}"#.utf8)
            }
            if query.first(where: { $0.name == "method" })?.value == "logout" {
                let role = query.first(where: { $0.name == "session" })!.value!
                let sid = query.first(where: { $0.name == "_sid" })!.value!
                self?.lock.lock(); self?.targets[role] = sid; self?.lock.unlock()
                return Data(#"{"success":true,"data":{}}"#.utf8)
            }
            XCTAssertEqual(request.httpMethod, "POST")
            self?.lock.lock()
            self?.credentialPosts += 1
            let attempt = self?.credentialPosts ?? 1
            self?.lock.unlock()
            XCTAssertFalse(query.contains { ["account", "passwd", "otp_code"].contains($0.name) })
            var body = request.httpBody ?? Data()
            if body.isEmpty, let stream = request.httpBodyStream {
                stream.open(); defer { stream.close() }
                var buffer = [UInt8](repeating: 0, count: 1024)
                while stream.hasBytesAvailable {
                    let count = stream.read(&buffer, maxLength: buffer.count)
                    if count <= 0 { break }
                    body.append(contentsOf: buffer.prefix(count))
                }
            }
            let encodedForm = String(decoding: body, as: UTF8.self)
            self?.lock.lock(); self?.credentialForm = encodedForm; self?.lock.unlock()
            let form = URLComponents(string: "https://fixture.test/?" + encodedForm)?.queryItems ?? []
            XCTAssertEqual(form.first(where: { $0.name == "format" })?.value, "sid")
            if let loginResponses, !loginResponses.isEmpty {
                return Data(loginResponses[min(attempt - 1, loginResponses.count - 1)].utf8)
            }
            let isFileStation = form.first(where: { $0.name == "session" })?.value == "FileStation"
            if failFileStation && isFileStation { return Data(#"{"success":false,"error":{"code":400}}"#.utf8) }
            let sid = isFileStation ? "fixture-file" : "fixture-main"
            return Data("{\"success\":true,\"data\":{\"sid\":\"\(sid)\"}}".utf8)
        }
    }
    deinit { session.invalidateAndCancel(); FolderAPIProtocol.remove(id: id) }
}

private final class FolderAPIFixture {
    let session: URLSession
    private let id = UUID().uuidString
    private let lock = NSLock()
    private let codes: [Int?]
    private let maximumVersion: Int
    private let retriesEachGET: Bool
    private let firstTransportError: URLError.Code?
    private let malformedFirstResponse: Bool
    private let listingPayloads: [String]
    private let transportErrorAttempts: Int
    private var attempts = 0
    private var listQuery: String?
    var listAttempts: Int { lock.lock(); defer { lock.unlock() }; return attempts }
    var lastListQuery: String? { lock.lock(); defer { lock.unlock() }; return listQuery }

    init(codes: [Int?], firstTransportError: URLError.Code? = nil,
         transportErrorAttempts: Int = 1, malformedFirstResponse: Bool = false, maximumVersion: Int = 2,
         retriesEachGET: Bool = false, listingPayloads: [String] = [#"{"files":[],"total":0}"#]) {
        self.codes = codes
        self.listingPayloads = listingPayloads
        self.maximumVersion = maximumVersion
        self.retriesEachGET = retriesEachGET
        self.firstTransportError = firstTransportError
        self.transportErrorAttempts = transportErrorAttempts
        self.malformedFirstResponse = malformedFirstResponse
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FolderAPIProtocol.self]
        configuration.httpAdditionalHeaders = ["X-Folder-Fixture": id]
        session = URLSession(configuration: configuration)
        FolderAPIProtocol.install(id: id) { [weak self] request in
            try self?.response(for: request) ?? Data()
        }
    }
    deinit {
        session.invalidateAndCancel()
        FolderAPIProtocol.remove(id: id)
    }
    private func response(for request: URLRequest) throws -> Data {
        let components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)
        let query = components?.queryItems ?? []
        if query.first(where: { $0.name == "api" })?.value == "SYNO.API.Info" {
            return Data(#"{"success":true,"data":{"SYNO.FileStation.List":{"path":"entry.cgi","minVersion":1,"maxVersion":\#(maximumVersion)}}}"#.utf8)
        }
        lock.lock()
        let code = codes[min(attempts, codes.count - 1)]
        attempts += 1
        listQuery = components?.percentEncodedQuery
        let attempt = attempts
        lock.unlock()
        if request.httpMethod != "POST" {
            XCTAssertEqual(query.first(where: { $0.name == "_sid" })?.value, "file")
        }
        if retriesEachGET, request.httpMethod != "POST", attempt % 2 == 1 { throw URLError(.networkConnectionLost) }
        if attempt <= transportErrorAttempts, let firstTransportError { throw URLError(firstTransportError) }
        if attempt == 1, malformedFirstResponse { return Data("not-json".utf8) }
        if let code { return Data("{\"success\":false,\"error\":{\"code\":\(code)}}".utf8) }
        let payload = listingPayloads[min(attempt - 1, listingPayloads.count - 1)]
        return Data(#"{"success":true,"data":\#(payload)}"#.utf8)
    }
}

@MainActor
final class DSMFileChangeTests: XCTestCase {
    func testCreateFolderEncodesNameAndDisallowsCreatingParents() async throws {
        let fixture = FileChangeFixture()
        try await fixture.change(.createFolder(name: "新目录 &+"), at: "/video/Archive")
        let write = try XCTUnwrap(fixture.writes.first)
        XCTAssertEqual(fixture.writes.count, 1)
        XCTAssertEqual(write["api"], "SYNO.FileStation.CreateFolder")
        XCTAssertEqual(write["method"], "create")
        XCTAssertEqual(write["_sid"], "synthetic-file-session")
        XCTAssertEqual(write["force_parent"], "false")
        XCTAssertEqual(fixture.array(write["folder_path"]), ["/video/Archive"])
        XCTAssertEqual(fixture.array(write["name"]), ["新目录 &+"])
    }

    func testRenameChecksTheCurrentItemAndSendsOneMutation() async throws {
        let fixture = FileChangeFixture()
        let item = fixture.file()
        try await fixture.change(.rename(item: item, name: "新名称.txt"))
        let write = try XCTUnwrap(fixture.writes.first)
        XCTAssertEqual(fixture.readMethods, ["query", "getinfo"])
        XCTAssertEqual(write["api"], "SYNO.FileStation.Rename")
        XCTAssertEqual(fixture.array(write["path"]), [item.path])
        XCTAssertEqual(fixture.array(write["name"]), ["新名称.txt"])
        XCTAssertNil(write["overwrite"])
    }

    func testDeleteIsNonrecursiveAndRefusesAReplacedFile() async throws {
        let fixture = FileChangeFixture()
        try await fixture.change(.deleteFile(item: fixture.file()))
        let write = try XCTUnwrap(fixture.writes.first)
        XCTAssertEqual(write["api"], "SYNO.FileStation.Delete")
        XCTAssertEqual(write["recursive"], "false")

        let changed = FileChangeFixture(isDirectory: true)
        do {
            try await changed.change(.deleteFile(item: changed.file()))
            XCTFail("A file replaced by a directory must be reviewed before writing")
        } catch DSMFileChangeError.itemChanged {}
        XCTAssertTrue(changed.writes.isEmpty)
    }

    func testRefusesParentAndRootTargetsBeforeNetworkAccess() async throws {
        let fixture = FileChangeFixture()
        for (folder, change) in [
            ("/", DSMFileChange.createFolder(name: "new")),
            ("/video/..", .createFolder(name: "new")),
            ("/video", .createFolder(name: "new/another")),
            ("/video/Archive", .deleteFile(item: fixture.file())),
            ("/video", .deleteFile(item: fixture.file(isDirectory: true)))
        ] {
            do {
                try await fixture.change(change, at: folder)
                XCTFail("Expected target validation")
            } catch DSMFileChangeError.invalidTarget {}
        }
        XCTAssertTrue(fixture.readMethods.isEmpty)
        XCTAssertTrue(fixture.writes.isEmpty)
    }

    func testConnectionChangeAfterDiscoveryPreventsWrite() async throws {
        let fixture = FileChangeFixture()
        var checks = 0
        do {
            try await fixture.change(.createFolder(name: "draft")) {
                checks += 1
                return checks == 1
            }
            XCTFail("The old session must not mutate the folder")
        } catch DSMFileChangeError.sourceChanged {}
        XCTAssertEqual(fixture.readMethods, ["query"])
        XCTAssertTrue(fixture.writes.isEmpty)
    }

    func testAmbiguousWriteResultDoesNotRetry() async throws {
        let fixture = FileChangeFixture(writeDropsConnection: true)
        do {
            try await fixture.change(.createFolder(name: "draft"))
            XCTFail("A lost write response cannot be reported as success")
        } catch DSMFileChangeError.unconfirmed {}
        XCTAssertEqual(fixture.writes.count, 1)
    }

    func testUploadUsesOneMultipartPostAndReportsAnExistingFile() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try Data("synthetic contents".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        let fixture = FileChangeFixture()
        try await fixture.change(.upload(file: file), at: "/video/Archive")
        XCTAssertEqual(fixture.readMethods, ["query", "write"])
        XCTAssertEqual(fixture.writes.count, 1)
        let upload = try XCTUnwrap(fixture.writes.first)
        XCTAssertTrue(upload["content-type"]?.hasPrefix("multipart/form-data; boundary=") == true)
        XCTAssertEqual(upload["cookie"], "id=synthetic-file-session")
        XCTAssertGreaterThan(Int(upload["content-length"] ?? "") ?? 0, 18)

        let occupied = FileChangeFixture(uploadCollision: true)
        do {
            try await occupied.change(.upload(file: file))
            XCTFail("An existing file must block the upload")
        } catch DSMFileChangeError.fileExists {}
        XCTAssertEqual(occupied.writes.count, 1)

        let readOnly = FileChangeFixture(denyTextWrite: true)
        do {
            try await readOnly.change(.upload(file: file))
            XCTFail("A read-only destination cannot accept uploaded bytes")
        } catch DSMFileChangeError.permissionDenied {}
        XCTAssertTrue(readOnly.writes.isEmpty)
    }

    func testUploadBodyKeepsBinaryFileLastAndDoesNotStoreAuthentication() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("样本+\".txt")
        let bytes = Data((0..<270_000).map { UInt8(truncatingIfNeeded: $0) })
        try bytes.write(to: file)
        let body = try DSMFileUploadBody.prepare(file: file, fields: [
            URLQueryItem(name: "api", value: "SYNO.FileStation.Upload"),
            URLQueryItem(name: "path", value: "/video/Archive"),
            URLQueryItem(name: "create_parents", value: "false")
        ])
        defer { try? FileManager.default.removeItem(at: body.url) }
        let data = try Data(contentsOf: body.url)
        let binary = try XCTUnwrap(data.range(of: bytes))
        let metadata = String(decoding: data[..<binary.lowerBound], as: UTF8.self)
        let boundary = try XCTUnwrap(body.contentType.components(separatedBy: "boundary=").last)
        XCTAssertEqual(body.byteCount, UInt64(data.count))
        XCTAssertTrue(metadata.contains("name=\"path\"\r\n\r\n/video/Archive\r\n"))
        XCTAssertTrue(metadata.contains("name=\"create_parents\"\r\n\r\nfalse\r\n"))
        XCTAssertTrue(metadata.hasSuffix("filename=\"样本+\\\".txt\"\r\nContent-Type: application/octet-stream\r\n\r\n"))
        XCTAssertFalse(metadata.contains("name=\"overwrite\""))
        XCTAssertFalse(metadata.contains("name=\"_sid\""))
        XCTAssertEqual(data[binary.upperBound...], Data("\r\n--\(boundary)--\r\n".utf8))
    }

    func testTextCreationRequiresTheSignedInAccountToHaveWritePermission() async throws {
        let readOnly = FileChangeFixture(denyTextWrite: true)
        do {
            try await readOnly.change(.createText(name: "notes.md", text: "# draft"))
            XCTFail("An account without write permission cannot create text")
        } catch DSMFileChangeError.permissionDenied {}
        XCTAssertEqual(readOnly.readMethods, ["query", "write"])
        XCTAssertTrue(readOnly.writes.isEmpty)

        let writable = FileChangeFixture()
        try await writable.change(.createText(name: "项目.md", text: "# 记录"))
        XCTAssertEqual(writable.permissionFields["create_only"], "true")
        XCTAssertEqual(writable.permissionFields["filename"], #""项目.md""#)
        XCTAssertNil(writable.permissionFields["overwrite"])
        XCTAssertEqual(writable.writes.count, 1)
    }

    func testTextEditorRefusesReadOnlyFilesAndUnsupportedText() async throws {
        let readOnly = FileChangeFixture(denyTextWrite: true)
        do {
            _ = try await readOnly.editableText()
            XCTFail("Read-only files must never enter edit mode")
        } catch DSMFileChangeError.permissionDenied {}
        XCTAssertEqual(readOnly.readMethods, ["query", "write"])
        XCTAssertEqual(readOnly.permissionFields["create_only"], "false")
        XCTAssertTrue(readOnly.writes.isEmpty)

        XCTAssertThrowsError(try DSMTextFormat.decode(Data([0xff, 0xfe, 0x00])))
        XCTAssertThrowsError(try DSMTextFormat.decode(Data(repeating: 65, count: DSMTextFormat.maximumBytes + 1)))
        let bom = Data([0xef, 0xbb, 0xbf])
        XCTAssertEqual(try DSMTextFormat.encode("新", preservingBOMFrom: bom), bom + Data("新".utf8))
    }

    func testTextEditChecksCurrentBytesBeforeOverwriting() async throws {
        let changed = FileChangeFixture()
        do {
            try await changed.change(.editText(item: changed.file(), original: Data("old draft".utf8), text: "new draft"))
            XCTFail("Another writer's changes must be reviewed before saving")
        } catch DSMFileChangeError.itemChanged {}
        XCTAssertEqual(changed.readMethods, ["query", "write", "download"])
        XCTAssertTrue(changed.writes.isEmpty)

        let current = FileChangeFixture()
        let snapshot = try await current.editableText()
        XCTAssertEqual(snapshot, Data("remote text".utf8))
        try await current.change(.editText(item: current.file(), original: snapshot, text: "new draft"))
        XCTAssertEqual(current.permissionFields["overwrite"], "true")
        XCTAssertEqual(current.writes.count, 1)
    }

    func testJSONEditorDistinguishesFileStationErrorsFromAttachedFileContents() async throws {
        let payload = Data(#"{"success":false,"error":{"code":119}}"#.utf8)
        let failed = FileChangeFixture(remoteContent: payload, responseMIME: "application/json")
        do {
            _ = try await failed.editableText(name: "config.json")
            XCTFail("An API error must never become the edit baseline")
        } catch DSMClientError.apiFailed(let code) {
            XCTAssertEqual(code, 119)
        }
        XCTAssertTrue(failed.writes.isEmpty)

        let attached = FileChangeFixture(remoteContent: payload,
            disposition: #"attachment; filename="config.json""#)
        let contents = try await attached.editableText(name: "config.json")
        XCTAssertEqual(contents, payload)
        XCTAssertEqual(attached.downloadMode, #""download""#)
    }

    func testTextChangedToNonTextOpensConflictRecoveryWithoutUploading() async throws {
        let fixture = FileChangeFixture(remoteContent: Data([65, 0, 66]))
        do {
            try await fixture.change(.editText(item: fixture.file(), original: Data("original".utf8), text: "draft"))
            XCTFail("The new remote bytes must be treated as a conflict")
        } catch DSMFileChangeError.itemChanged {}
        XCTAssertTrue(fixture.writes.isEmpty)
    }

    func testTextEditUsesExistingFileStationSessionWhenDomainProxyDropsCookies() async throws {
        for dropsCookies in [false, true] {
            let fixture = FileChangeFixture(proxyDropsCookies: dropsCookies)
            let snapshot = try await fixture.editableText()
            XCTAssertEqual(snapshot, Data("remote text".utf8))
            try await fixture.change(.editText(item: fixture.file(), original: snapshot, text: "edited"))
            XCTAssertEqual(fixture.readMethods, ["query", "write", "download", "query", "write", "download"])
            XCTAssertEqual(fixture.writes.count, 1)
        }
    }

    func testDomainTextUploadWithLostResponseIsNotResubmitted() async throws {
        let fixture = FileChangeFixture(writeDropsConnection: true, proxyDropsCookies: true)
        let original = try await fixture.editableText()
        do {
            try await fixture.change(.editText(item: fixture.file(), original: original, text: "edit"))
            XCTFail("A lost response must leave the edit result unconfirmed")
        } catch DSMFileChangeError.unconfirmed {}
        XCTAssertEqual(fixture.writes.count, 1)
    }

    func testExpandedTextFormatSupportAndMIMEValidation() {
        for name in [
            "docker-compose.yaml", "config.yml", "app.ini", "nginx.conf", "settings.cfg",
            "Cargo.toml", "data.json", "pom.xml", ".env", ".env.local", "deploy.sh",
            "script.py", "App.swift", "movie.srt", "subs.ass", "song.lrc", "server.log",
            "Dockerfile", "Makefile", ".gitignore"
        ] {
            XCTAssertTrue(DSMTextFormat.supports(name), "Expected supported format: \(name)")
        }
        for name in ["movie.mkv", "photo.jpg", "archive.zip", "disc.iso", "track.mp3"] {
            XCTAssertFalse(DSMTextFormat.supports(name), "Expected unsupported binary format: \(name)")
        }
        XCTAssertEqual(DSMTextFormat.normalizedCreateName("config.yaml", format: .txt), "config.yaml")
        XCTAssertEqual(DSMTextFormat.normalizedCreateName(".env", format: .txt), ".env")
        XCTAssertEqual(DSMTextFormat.normalizedCreateName("Dockerfile", format: .txt), "Dockerfile")
        XCTAssertEqual(DSMTextFormat.normalizedCreateName("notes", format: .ini), "notes.ini")

        XCTAssertEqual(DSMTextFormat.previewableText(data: Data("key: value\n".utf8)), "key: value\n")
        XCTAssertNil(DSMTextFormat.previewableText(data: Data([0x41, 0x00, 0x42])))
        XCTAssertNil(DSMTextFormat.previewableText(data: Data(repeating: 65, count: DSMTextFormat.maximumBytes + 1)))

        XCTAssertTrue(DSMTextFormat.allowsDownloadedMIME("text/html", for: "index.html"))
        XCTAssertFalse(DSMTextFormat.allowsDownloadedMIME("text/html", for: "config.yaml"))
        XCTAssertTrue(DSMTextFormat.allowsDownloadedMIME("application/json", for: "data.json"))
        XCTAssertEqual(DSMTextFormat.downloadError(Data("{\"success\":false,\"error\":{\"code\":408}}".utf8))?.code, 408)
        XCTAssertNil(DSMTextFormat.downloadError(Data("{\"success\":true}".utf8)))
    }

    func testTextEditDualClientRaceDocumentsNonAtomicOverwriteWindow() async throws {
        // Case 1: Writer B commits BEFORE Writer A's pre-save re-read -> A detects itemChanged, 0 uploads.
        let caughtBeforeReread = FileChangeFixture(remoteContent: Data("writer B v2".utf8))
        do {
            try await caughtBeforeReread.change(.editText(item: caughtBeforeReread.file(),
                                                          original: Data("shared v1".utf8),
                                                          text: "writer A draft"))
            XCTFail("Conflict committed before re-read must abort without overwriting")
        } catch DSMFileChangeError.itemChanged {}
        XCTAssertEqual(caughtBeforeReread.readMethods, ["query", "write", "download"])
        XCTAssertTrue(caughtBeforeReread.writes.isEmpty)

        // Case 2: Writer B commits BETWEEN Writer A's re-read and upload (TOCTOU window).
        // SYNO.FileStation.Upload v2 has no ETag / If-Match precondition, so A still sends 1 upload.
        let toctou = FileChangeFixture(remoteContent: Data("shared v1".utf8),
                                       mutateAfterDownload: Data("writer B v2".utf8))
        let snapshot = try await toctou.editableText()
        XCTAssertEqual(snapshot, Data("shared v1".utf8))
        try await toctou.change(.editText(item: toctou.file(), original: snapshot, text: "writer A draft"))
        XCTAssertEqual(toctou.permissionFields["overwrite"], "true")
        XCTAssertEqual(toctou.writes.count, 1)
        XCTAssertEqual(toctou.currentRemoteContent, Data("writer B v2".utf8),
                       "Protocol fixture explicitly marks the non-atomic race window between re-read and upload")
    }

    func testTextEditOneMiBBoundaryBOMAndTimeoutNoBlindRetry() async throws {
        let bom = Data([0xef, 0xbb, 0xbf])
        for ext in ["txt", "md", "csv"] {
            XCTAssertTrue(DSMTextFormat.supports("note.\(ext)"))
            let encoded = try DSMTextFormat.encode("内容", preservingBOMFrom: bom)
            XCTAssertEqual(encoded, bom + Data("内容".utf8))
            XCTAssertEqual(try DSMTextFormat.decode(encoded), "内容")
        }
        let exactLimit = Data(repeating: 65, count: DSMTextFormat.maximumBytes)
        XCTAssertEqual(try DSMTextFormat.decode(exactLimit).utf8.count, DSMTextFormat.maximumBytes)
        XCTAssertThrowsError(try DSMTextFormat.decode(exactLimit + Data([66])))
        let exactText = String(repeating: "A", count: DSMTextFormat.maximumBytes - bom.count)
        XCTAssertTrue(DSMTextFormat.fits(exactText, preservingBOMFrom: bom))
        XCTAssertFalse(DSMTextFormat.fits(exactText + "A", preservingBOMFrom: bom))

        let dropped = FileChangeFixture(writeDropsConnection: true)
        do {
            try await dropped.change(.editText(item: dropped.file(), original: Data("remote text".utf8), text: "draft"))
            XCTFail("Dropped upload must surface unconfirmed instead of silently succeeding or retrying")
        } catch DSMFileChangeError.unconfirmed {}
        XCTAssertEqual(dropped.writes.count, 1, "Timeout/drop must never blindly retry an upload")
    }

    func testConflictCopyNamingAndCreateTextEscapeHatchDoesNotOverwriteOriginal() async throws {
        let fixedDate = Date(timeIntervalSince1970: 1_766_193_723) // 2025-12-20 01:22:03 UTC
        let txtCopy = DSMTextFormat.conflictCopyName(for: "clip.txt", now: fixedDate)
        XCTAssertEqual(txtCopy, "clip-copy-20251220-012203.txt")
        XCTAssertTrue(DSMFileChange.validName(txtCopy))

        let dotCopy = DSMTextFormat.conflictCopyName(for: ".env", now: fixedDate)
        XCTAssertEqual(dotCopy, ".env.copy-20251220-012203")
        XCTAssertTrue(DSMFileChange.validName(dotCopy))
        XCTAssertTrue(DSMTextFormat.supports(dotCopy))

        let noExtCopy = DSMTextFormat.conflictCopyName(for: "Dockerfile", now: fixedDate)
        XCTAssertEqual(noExtCopy, "Dockerfile-copy-20251220-012203.txt")
        XCTAssertTrue(DSMFileChange.validName(noExtCopy))
        XCTAssertTrue(DSMTextFormat.supports(noExtCopy))
        let longName = String(repeating: "字", count: 83) + ".json"
        let longCopy = DSMTextFormat.conflictCopyName(for: longName, now: fixedDate)
        XCTAssertTrue(DSMFileChange.validName(longCopy))
        XCTAssertTrue(longCopy.hasSuffix(".json"))

        let fixture = FileChangeFixture(remoteContent: Data("newer remote".utf8))
        do {
            try await fixture.change(.editText(item: fixture.file(), original: Data("stale original".utf8), text: "my draft"))
            XCTFail("Stale edit must fail with itemChanged")
        } catch DSMFileChangeError.itemChanged {}
        XCTAssertTrue(fixture.writes.isEmpty)

        // Saving draft via conflict-copy escape hatch uses createText (create_only=true, no overwrite of original).
        try await fixture.change(.createText(name: txtCopy, text: "my draft"))
        XCTAssertEqual(fixture.writes.count, 1)
        XCTAssertEqual(fixture.permissionFields["create_only"], "true")
        XCTAssertEqual(fixture.permissionFields["filename"], "\"\(txtCopy)\"")
        XCTAssertNil(fixture.permissionFields["overwrite"])
        XCTAssertTrue(fixture.writes.first?["content-type"]?.hasPrefix("multipart/form-data;") == true)
    }
}

private final class FileChangeFixture {
    private let id = UUID().uuidString
    private let lock = NSLock()
    private let url: URL
    private let proxyDropsCookies: Bool?
    private let transport: URLSession
    private let isDirectory: Bool
    private let writeDropsConnection: Bool
    private let uploadCollision: Bool
    private let denyTextWrite: Bool
    private let mutateAfterDownload: Data?
    private var remoteData: Data
    private var didMutateAfterDownload = false
    private var readLog: [String] = []
    private var writeLog: [[String: String]] = []
    private var permissionLog: [String: String] = [:]
    private var downloadModeLog: String?

    init(isDirectory: Bool = false, writeDropsConnection: Bool = false, uploadCollision: Bool = false,
         denyTextWrite: Bool = false, remoteContent: Data = Data("remote text".utf8),
         mutateAfterDownload: Data? = nil, responseMIME: String = "application/octet-stream",
         disposition: String? = nil, proxyDropsCookies: Bool? = nil) {
        self.proxyDropsCookies = proxyDropsCookies
        url = URL(string: proxyDropsCookies == true ? "https://file-changes.example.test:5443/nas"
            : proxyDropsCookies == false ? "https://127.0.0.1:5443" : "https://file-changes.example.test:5443")!
        self.isDirectory = isDirectory
        self.writeDropsConnection = writeDropsConnection
        self.uploadCollision = uploadCollision
        self.denyTextWrite = denyTextWrite
        self.remoteData = remoteContent
        self.mutateAfterDownload = mutateAfterDownload
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FolderAPIProtocol.self]
        var headers = ["X-Folder-Fixture": id, "X-Fixture-Content-Type": responseMIME]
        headers["X-Fixture-Download-Disposition"] = disposition
        configuration.httpAdditionalHeaders = headers
        transport = URLSession(configuration: configuration)
        FolderAPIProtocol.install(id: id) { [weak self] request in
            guard let self else { throw URLError(.cancelled) }
            return try self.reply(to: request)
        }
    }

    deinit {
        transport.invalidateAndCancel()
        FolderAPIProtocol.remove(id: id)
    }

    var readMethods: [String] { lock.withLock { readLog } }
    var writes: [[String: String]] { lock.withLock { writeLog } }
    var permissionFields: [String: String] { lock.withLock { permissionLog } }
    var currentRemoteContent: Data { lock.withLock { remoteData } }
    var downloadMode: String? { lock.withLock { downloadModeLog } }

    func file(isDirectory: Bool = false, name: String = "clip.txt") -> FileItem {
        FileItem(id: UUID(), name: name, subtitle: "/video/\(name)", path: "/video/\(name)",
                 kind: isDirectory ? .folder : .text, sizeText: nil, children: [])
    }

    @MainActor
    func change(_ action: DSMFileChange, at folder: String = "/video", current: () -> Bool = { true }) async throws {
        try await DSMClient(baseURL: url, urlSession: transport).changeFile(
            session: session, folderPath: folder, change: action, targetIsCurrent: current)
    }

    @MainActor
    func editableText(name: String = "clip.txt") async throws -> Data {
        try await DSMClient(baseURL: url, urlSession: transport).editableText(session: session, folder: "/video", item: file(name: name)) { true }
    }

    private var session: DSMSession {
        let session = DSMSession(baseURL: url, sid: "synthetic-dsm-session", fileStationSID: "synthetic-file-session",
                                 account: "fixture", allowsSelfSignedCertificates: false, deviceID: nil)
        return session
    }

    func array(_ value: String?) -> [String]? {
        guard let value else { return nil }
        return try? JSONDecoder().decode([String].self, from: Data(value.utf8))
    }

    private func reply(to request: URLRequest) throws -> Data {
        XCTAssertEqual(request.url?.host, url.host)
        XCTAssertEqual(request.url?.port, url.port)
        var requestFields = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)
        XCTAssertFalse(requestFields?.queryItems?.contains { $0.name == "_sid" } == true && proxyDropsCookies != nil)
        if request.httpMethod == "POST" {
            XCTAssertNil(request.url?.query)
            if request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data;") == true {
                XCTAssertEqual(request.url?.path, url.path + "/webapi/entry.cgi")
                let headers = ["Content-Type", "Content-Length", "Cookie"].map {
                    ($0.lowercased(), request.value(forHTTPHeaderField: $0) ?? "")
                }
                lock.withLock { writeLog.append(Dictionary(uniqueKeysWithValues: headers)) }
                if proxyDropsCookies == true {
                    let data = try requestBody(request)
                    let document = String(decoding: data, as: UTF8.self)
                    let token = document.range(of: "name=\"_sid\"\r\n\r\nsynthetic-file-session\r\n")
                    let filePart = document.range(of: "name=\"file\";")
                    guard let token, let filePart, token.lowerBound < filePart.lowerBound else {
                        return Data(#"{"success":false,"error":{"code":119}}"#.utf8)
                    }
                }
                if writeDropsConnection { throw URLError(.networkConnectionLost) }
                return uploadCollision ? Data(#"{"success":false,"error":{"code":1805}}"#.utf8)
                    : Data(#"{"success":true}"#.utf8)
            }
            requestFields?.percentEncodedQuery = String(data: try requestBody(request), encoding: .utf8)
        }
        let items = requestFields?.queryItems ?? []
        let method = items.first(where: { $0.name == "method" })?.value ?? ""
        if request.httpMethod == "POST" {
            let path = method == "download" && proxyDropsCookies == true ? "/webapi/FileStation/download.cgi" : "/webapi/entry.cgi"
            XCTAssertEqual(request.url?.path, url.path + path)
        }
        if request.httpMethod == "POST", !["write", "download"].contains(method) {
            lock.withLock { writeLog.append(Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, new in new })) }
            if writeDropsConnection { throw URLError(.networkConnectionLost) }
            return Data(#"{"success":true}"#.utf8)
        }
        lock.withLock { readLog.append(method) }
        if ["write", "download"].contains(method), proxyDropsCookies == true,
           !items.contains(where: { $0.name == "_sid" && $0.value == "synthetic-file-session" }) {
            return Data(#"{"success":false,"error":{"code":119}}"#.utf8)
        }
        if method == "query" {
            let endpoints = ["CreateFolder", "Rename", "Delete", "List", "Upload", "CheckPermission", "Download"].map {
                let path = $0 == "Download" && proxyDropsCookies == true ? "FileStation/download.cgi" : "entry.cgi"
                return ("SYNO.FileStation." + $0, ["path": path, "minVersion": 1,
                                           "maxVersion": $0 == "CheckPermission" ? 3 : 2] as [String: Any])
            }
            return try JSONSerialization.data(withJSONObject: ["success": true, "data": Dictionary(uniqueKeysWithValues: endpoints)])
        }
        if method == "write" {
            XCTAssertEqual(request.value(forHTTPHeaderField: "Cookie"), "id=synthetic-file-session")
            lock.withLock { permissionLog = Dictionary(items.filter { $0.name != "_sid" }
                .map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, b in b }) }
            return denyTextWrite ? Data(#"{"success":false,"error":{"code":407}}"#.utf8) : Data(#"{"success":true}"#.utf8)
        }
        if method == "download" {
            return lock.withLock {
                downloadModeLog = items.first(where: { $0.name == "mode" })?.value
                let snapshot = remoteData
                if let mutated = mutateAfterDownload, !didMutateAfterDownload {
                    didMutateAfterDownload = true
                    // Simulate Writer B committing right after Writer A's re-read check.
                    if readLog.filter({ $0 == "download" }).count >= 2 {
                        remoteData = mutated
                    } else {
                        didMutateAfterDownload = false
                    }
                }
                return snapshot
            }
        }
        return try JSONSerialization.data(withJSONObject: [
            "success": true, "data": ["files": [["path": "/video/clip.txt", "isdir": isDirectory]]]
        ])
    }

    private func requestBody(_ request: URLRequest) throws -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { throw URLError(.badServerResponse) }
        stream.open()
        defer { stream.close() }
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count < 0 { throw stream.streamError ?? URLError(.badServerResponse) }
            if count == 0 { return result }
            result.append(contentsOf: buffer.prefix(count))
        }
    }
}

private final class FolderAPIProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var handlers: [String: (URLRequest) throws -> Data] = [:]
    static func install(id: String, handler: @escaping (URLRequest) throws -> Data) {
        lock.lock(); defer { lock.unlock() }; handlers[id] = handler
    }
    static func remove(id: String) {
        lock.lock(); defer { lock.unlock() }; handlers[id] = nil
    }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.lock()
        let handler = Self.handlers[request.value(forHTTPHeaderField: "X-Folder-Fixture") ?? ""]
        Self.lock.unlock()
        guard let handler else { client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse)); return }
        let data: Data
        do { data = try handler(request) }
        catch { client?.urlProtocol(self, didFailWithError: error); return }
        let defaultStatus = request.httpMethod == "POST"
            ? Int(request.value(forHTTPHeaderField: "X-Login-Fixture-Status") ?? "200") ?? 200
            : 200
        let status = request.value(forHTTPHeaderField: "X-Fixture-Response-Status").flatMap(Int.init) ?? defaultStatus
        let contentType = request.value(forHTTPHeaderField: "X-Fixture-Content-Type") ?? "application/json"
        var headers = ["Content-Type": contentType]
        headers["Content-Disposition"] = request.value(forHTTPHeaderField: "X-Fixture-Download-Disposition")
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil,
                                       headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class FileStationPlaybackURLTests: XCTestCase {
    func testDownloadURLsPreserveLiteralPlusAfterDSMFormDecoding() throws {
        try assertDownloadURLs(path: "/video/第一弹+第二弹/片段 100%2B.MP4", sid: "fixture+sid")
    }

    func testDownloadURLsPreserveOrdinaryPaths() throws {
        try assertDownloadURLs(path: "/photo/Private/video/普通文件 01.MP4", sid: "fixture-sid")
    }

    private func assertDownloadURLs(path: String, sid: String) throws {
        let baseURL = try XCTUnwrap(URL(string: "https://dsm.example.test/prefix"))
        let lanURL = try XCTUnwrap(URL(string: "https://192.168.1.8:5001"))
        let endpoints = DSMConnectionEndpoints(primaryDomain: baseURL, lanAddress: lanURL, publicAddress: baseURL)
        let session = DSMSession(baseURL: baseURL, sid: "main", fileStationSID: sid, account: "fixture",
                                 allowsSelfSignedCertificates: false, deviceID: nil, endpoints: endpoints)
        let direct = try XCTUnwrap(session.fileStationOpenURL(path: path))
        XCTAssertEqual(direct.path, "/prefix/webapi/entry.cgi")
        let candidates = session.fileStationOpenURLs(path: path)
        XCTAssertTrue(candidates.contains(direct))
        XCTAssertTrue(candidates.contains { $0.host == lanURL.host })
        for url in Set(candidates + [direct]) {
            var components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            let rawQuery = try XCTUnwrap(components.percentEncodedQuery)
            // DSM normalizes plus signs as HTML form spaces before percent decoding.
            components.percentEncodedQuery = rawQuery.replacingOccurrences(of: "+", with: "%20")
            let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            let rawPaths = try XCTUnwrap(items["path"])
            XCTAssertEqual(try JSONDecoder().decode([String].self, from: Data(rawPaths.utf8)), [path])
            XCTAssertEqual(items["_sid"], sid)
            XCTAssertEqual(items["api"], "SYNO.FileStation.Download")
            XCTAssertEqual(items["version"], "2")
            XCTAssertEqual(items["method"], "download")
            XCTAssertEqual(items["mode"], #""open""#)
        }
    }
}

final class FileThumbnailTests: XCTestCase {
    private static let jpegOrPNG = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAIAAAASFvFNAAAAEElEQVR4nGP4byAAQQxwFgBQcgd7NmAizwAAAABJRU5ErkJggg==")!
    private let endpoint = URL(string: "https://thumbnail.example.test/prefix")!
    private let sessionID = UUID()

    func testThumbRequestUsesFileStationSessionAndEncodesPlus() async throws {
        let path = "/photo/第一弹+第二弹 %2B.png"
        let data = try await thumbnailResponse(path: path, status: 200, mime: "image/png", body: Self.jpegOrPNG) { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/prefix/webapi/entry.cgi")
            let url = try XCTUnwrap(request.url)
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            let rawQuery = try XCTUnwrap(components.percentEncodedQuery)
            XCTAssertTrue(rawQuery.contains("%2B"))
            XCTAssertFalse(rawQuery.contains("+"))
            let fields = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            XCTAssertEqual(fields["api"], "SYNO.FileStation.Thumb")
            XCTAssertEqual(fields["version"], "2")
            XCTAssertEqual(fields["method"], "get")
            XCTAssertEqual(fields["size"], "small")
            XCTAssertEqual(fields["_sid"], "file+sid")
            let encodedPath = try XCTUnwrap(fields["path"])
            XCTAssertEqual(try JSONDecoder().decode(String.self, from: Data(encodedPath.utf8)), path)
        }
        XCTAssertEqual(data, Self.jpegOrPNG)
    }

    func testThumbRequestTreatsServerErrorsAndEmptyResponsesAsUnavailable() async throws {
        for (status, mime, body) in [(404, "image/png", Self.jpegOrPNG),
                                    (200, "application/json", Data(#"{"success":false,"error":{"code":119}}"#.utf8)),
                                    (200, "image/png", Data())] {
            let result = try await thumbnailResponse(path: "/photo/movie.mp4", status: status, mime: mime, body: body)
            XCTAssertNil(result)
        }
    }

#if DEBUG
    func testVideoThumbnailDiagnosticsSummarizeResponsesWithoutRecordingPayload() throws {
        let url = try XCTUnwrap(URL(string: "https://thumbnail.example.test/webapi/entry.cgi?_sid=fixture-secret"))
        let inputs: [(Int, String, Data, String, String?)] = [
            (404, "text/html", Data("fixture-private-body".utf8), "other", nil),
            (200, "application/json", Data(#"{"success":false,"error":{"code":119,"sid":"fixture-secret"}}"#.utf8),
             "jsonObject", "119"),
            (200, "application/octet-stream", Self.jpegOrPNG, "png", nil),
            (204, "image/jpeg", Data(), "empty", nil)
        ]
        for (status, mime, body, format, code) in inputs {
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status,
                httpVersion: nil, headerFields: ["Content-Type": mime]))
            let fields = DSMClient.thumbnailDiagnosticFields(data: body, response: response)
            XCTAssertEqual(fields["httpStatus"], String(status))
            XCTAssertEqual(fields["mime"], mime)
            XCTAssertEqual(fields["bodyBytes"], String(body.count))
            XCTAssertEqual(fields["bodyFormat"], format)
            XCTAssertEqual(fields["apiCode"], code)
            XCTAssertFalse(fields.values.contains { $0.contains("fixture") })
        }
    }
#endif

    func testMemoryAndDiskCacheReuseTheDecodedThumbnail() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = FileThumbnailCache(directory: directory)
        let probe = FetchProbe(data: Self.jpegOrPNG)
        let key = cacheKey()
        let initial = await cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
        let memory = await cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
        let disk = await FileThumbnailCache(directory: directory)
            .image(for: key, sessionID: UUID(), fetch: { throw URLError(.notConnectedToInternet) })
        XCTAssertNotNil(initial)
        XCTAssertNotNil(memory)
        XCTAssertNotNil(disk)
        let count = await probe.count
        XCTAssertEqual(count, 1)
        try await cache.clear()
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testConcurrentRowsShareOneFetch() async {
        let cache = FileThumbnailCache(directory: nil)
        let probe = FetchProbe(data: Self.jpegOrPNG, delayed: true)
        let key = cacheKey()
        async let first = cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
        async let second = cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
        let images = await (first, second)
        XCTAssertNotNil(images.0)
        XCTAssertNotNil(images.1)
        let count = await probe.count
        XCTAssertEqual(count, 1)
    }

    func testLeavingTheLastThumbnailSubscriberCancelsFetchWithoutCooldown() async {
        let cache = FileThumbnailCache(directory: nil)
        let key = cacheKey()
        let started = expectation(description: "thumbnail fetch started")
        let cancelled = expectation(description: "offscreen fetch cancelled")
        let row = Task {
            await cache.image(for: key, sessionID: sessionID) {
                started.fulfill()
                do { try await Task.sleep(for: .seconds(10)) }
                catch {
                    cancelled.fulfill()
                    throw error
                }
                return nil
            }
        }
        await fulfillment(of: [started], timeout: 2)
        row.cancel()
        await fulfillment(of: [cancelled], timeout: 2)
        let abandoned = await row.value
        XCTAssertNil(abandoned)
        let visible = await cache.image(for: key, sessionID: sessionID) { Self.jpegOrPNG }
        XCTAssertNotNil(visible)
    }

    func testMissingVideoThumbSharesFrameGenerationAndPersistsTheResult() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = FileThumbnailCache(directory: directory)
        let key = cacheKey(path: "/photo/movie.mp4")
        let probe = VideoFrameProbe(succeeds: true)
        let generate: @Sendable () async -> CGImage? = { await probe.next() }
        let dsmData = try await thumbnailResponse(path: key.path, status: 404, mime: "text/html", body: Data())
        async let first = cache.image(for: key, sessionID: sessionID, generate: generate) { dsmData }
        async let second = cache.image(for: key, sessionID: sessionID, generate: generate) { dsmData }
        let rows = await (first, second)
        XCTAssertEqual(rows.0?.width, 7)
        XCTAssertEqual(rows.1?.width, 7)

        let memory = await cache.image(for: key, sessionID: sessionID, generate: generate) {
            XCTFail("Memory hit must skip DSM")
            return nil
        }
        let disk = await FileThumbnailCache(directory: directory).image(for: key, sessionID: UUID(), generate: generate) {
            XCTFail("Disk hit must skip DSM")
            return nil
        }
        XCTAssertEqual(memory?.width, 7)
        XCTAssertEqual(disk?.width, 7)
        let count = await probe.count
        XCTAssertEqual(count, 1)
    }

    func testFailedVideoFrameUsesExistingRetryCooldown() async {
        let cache = FileThumbnailCache(directory: nil)
        let key = cacheKey(path: "/photo/movie.mp4")
        let dsm = FetchProbe(data: nil)
        let probe = VideoFrameProbe(succeeds: false)
        for _ in 0..<2 {
            let result = await cache.image(for: key, sessionID: sessionID, generate: { await probe.next() }) {
                try await dsm.next()
            }
            XCTAssertNil(result)
        }
        let dsmCount = await dsm.count
        let frameCount = await probe.count
        XCTAssertEqual(dsmCount, 1)
        XCTAssertEqual(frameCount, 1)
    }

    func testDSMVideoThumbnailTakesPriorityOverLocalFrame() async {
        let cache = FileThumbnailCache(directory: nil)
        let result = await cache.image(for: cacheKey(path: "/photo/movie.mp4"), sessionID: sessionID, generate: {
            XCTFail("DSM thumbnail should suppress local generation")
            return nil
        }) { Self.jpegOrPNG }
        XCTAssertNotNil(result)
    }

    func testVideoThumbnailDeadlineCancelsStreamPreparation() async {
        let cancelled = expectation(description: "stream preparation cancelled")
        let clock = ContinuousClock()
        let start = clock.now
        let result = await FileVideoThumbnail.image(timeout: .milliseconds(50), openStream: {
            do {
                try await Task.sleep(for: .seconds(5))
                throw URLError(.timedOut)
            } catch is CancellationError {
                cancelled.fulfill()
                throw CancellationError()
            }
        }, closeStream: { _ in XCTFail("Stream did not open") })
        XCTAssertNil(result)
        XCTAssertLessThan(start.duration(to: clock.now), .seconds(2))
        await fulfillment(of: [cancelled], timeout: 1)
    }

    func testUnavailableAndInvalidThumbnailsStayOnFallbackDuringScrolling() async {
        for data in [nil, Data("not an image".utf8)] {
            let cache = FileThumbnailCache(directory: nil)
            let probe = FetchProbe(data: data)
            let key = cacheKey()
            let first = await cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
            let second = await cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
            XCTAssertNil(first)
            XCTAssertNil(second)
            let count = await probe.count
            XCTAssertEqual(count, 1)
        }
    }

    func testNetworkFailureKeepsFallbackAndDoesNotPoisonANewSession() async {
        let cache = FileThumbnailCache(directory: nil)
        let probe = FetchProbe(data: nil, networkFailure: true)
        let key = cacheKey()
        let failed = await cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
        let suppressed = await cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
        let restored = await cache.image(for: key, sessionID: UUID(), fetch: { Self.jpegOrPNG })
        XCTAssertNil(failed)
        XCTAssertNil(suppressed)
        XCTAssertNotNil(restored)
        let count = await probe.count
        XCTAssertEqual(count, 1)
    }

    func testCacheIsolatesAccountsAndFileVersions() async {
        let cache = FileThumbnailCache(directory: nil)
        let probe = FetchProbe(data: Self.jpegOrPNG)
        for key in [cacheKey(), cacheKey(account: "another-fixture"), cacheKey(size: 11)] {
            let result = await cache.image(for: key, sessionID: sessionID, fetch: { try await probe.next() })
            XCTAssertNotNil(result)
        }
        let count = await probe.count
        XCTAssertEqual(count, 3)
    }

    private func cacheKey(account: String = "fixture", size: Int64 = 10, path: String = "/photo/test+file.png") -> FileThumbnailKey {
        FileThumbnailKey(endpoint: endpoint, account: account, path: path, modifiedAt: nil, sizeBytes: size)
    }

    private func thumbnailResponse(path: String, status: Int, mime: String, body: Data,
                                   inspect: @escaping (URLRequest) throws -> Void = { _ in }) async throws -> Data? {
        let id = UUID().uuidString
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FolderAPIProtocol.self]
        configuration.httpAdditionalHeaders = ["X-Folder-Fixture": id, "X-Fixture-Response-Status": String(status),
                                               "X-Fixture-Content-Type": mime]
        let transport = URLSession(configuration: configuration)
        FolderAPIProtocol.install(id: id) { request in
            try inspect(request)
            return body
        }
        defer { transport.invalidateAndCancel(); FolderAPIProtocol.remove(id: id) }
        let session = DSMSession(baseURL: endpoint, sid: "fixture-main", fileStationSID: "file+sid", account: "fixture",
                                 allowsSelfSignedCertificates: false, deviceID: nil)
        return try await DSMClient(baseURL: endpoint, urlSession: transport).fileThumbnail(session: session, path: path)
    }

    private actor FetchProbe {
        let data: Data?
        let delayed: Bool
        let networkFailure: Bool
        private(set) var count = 0

        init(data: Data?, delayed: Bool = false, networkFailure: Bool = false) {
            self.data = data
            self.delayed = delayed
            self.networkFailure = networkFailure
        }

        func next() async throws -> Data? {
            count += 1
            if delayed { try await Task.sleep(nanoseconds: 30_000_000) }
            if networkFailure { throw URLError(.notConnectedToInternet) }
            return data
        }
    }

    private actor VideoFrameProbe {
        let succeeds: Bool
        private(set) var count = 0

        init(succeeds: Bool) { self.succeeds = succeeds }

        func next() async -> CGImage? {
            count += 1
            try? await Task.sleep(for: .milliseconds(30))
            guard succeeds else { return nil }
            return CGContext(data: nil, width: 7, height: 5, bitsPerComponent: 8, bytesPerRow: 0,
                             space: CGColorSpaceCreateDeviceRGB(),
                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage()
        }
    }
}

@MainActor
private final class RestoreStageGate<Value> {
    let entered = XCTestExpectation(description: "controlled restore I/O entered")
    private var continuation: CheckedContinuation<Value, Error>?
    func load() async throws -> Value {
        try await withCheckedThrowingContinuation { continuation = $0; entered.fulfill() }
    }
    func finish(_ result: Result<Value, Error>) { continuation?.resume(with: result); continuation = nil }
}

@MainActor
private final class RestoreOwnershipFixture {
    let store = AppDataStore(provider: MockAppDataProvider())
    let connection = NASConnectionStore()
    var savedCredentials: [StoredNASCredential] = []
    var loginCalls = 0, fileLoginCalls = 0, fallbackCalls = 0
    var logoutSessions: [DSMSession] = []
    let credential = StoredNASCredential(baseURLString: "https://restore.example.test", account: "fixture-account", password: "fixture-password", useAgent: false)
    func session(sid: String = "main") -> DSMSession {
        DSMSession(baseURL: URL(string: credential.baseURLString)!, sid: sid, fileStationSID: nil,
                   account: credential.account, allowsSelfSignedCertificates: false, deviceID: nil)
    }
    func result(sid: String = "main") -> DSMLoginResult {
        let session = session(sid: sid)
        return DSMLoginResult(client: DSMClient(baseURL: session.baseURL), session: session)
    }
    func operations() -> DSMConnectionOperations {
        var operations = DSMConnectionOperations()
        operations.refreshServiceHealth = { _ in }
        operations.loadCredential = { self.credential }
        operations.usesAgent = { false }
        operations.login = { _, _ in self.loginCalls += 1; return self.result() }
        operations.discoverFallback = { self.fallbackCalls += 1; return [] }
        operations.discoverLAN = { _ in nil }
        operations.attachFileStation = { result, _, _ in self.fileLoginCalls += 1; return result.session }
        operations.loadSnapshot = { _, _ in MockAppDataProvider() }
        operations.saveCredential = { self.savedCredentials.append($0) }
        operations.logout = { session, _ in self.logoutSessions.append(session) }
        return operations
    }
}

@MainActor
private final class ForegroundOwnershipFixture {
    let store = AppDataStore(provider: MockAppDataProvider())
    let connection = NASConnectionStore()
    var now = Date().addingTimeInterval(3600)
    var reachabilityCalls = 0, snapshotCalls = 0
    var savedCredentials: [StoredNASCredential] = []
    var logoutSessions: [DSMSession] = []
    let credential = StoredNASCredential(baseURLString: "https://foreground.example.test",
        account: "fixture-account", password: "fixture-password", useAgent: false)
    func session(sid: String = "same-main") -> DSMSession {
        DSMSession(baseURL: URL(string: credential.baseURLString)!, sid: sid, fileStationSID: "same-file",
            account: credential.account, allowsSelfSignedCertificates: false, deviceID: nil)
    }
    @discardableResult func connect() -> DSMSession {
        let current = session()
        connection.connect(device: store.device, session: current)
        store.activateDSMSession(session: current, useAgent: false)
        return current
    }
    func snapshot(_ name: String) -> AppDataProviding { ForegroundTaggedSnapshot(name: name) }
    func operations() -> DSMConnectionOperations {
        var operations = DSMConnectionOperations()
        operations.currentTime = { self.now }
        operations.refreshServiceHealth = { _ in }
        operations.isReachable = { _ in self.reachabilityCalls += 1; return true }
        operations.loadRefreshSnapshot = { _ in self.snapshotCalls += 1; return self.snapshot("current.mkv") }
        operations.loadSnapshot = { _, _ in self.snapshot("current.mkv") }
        operations.loadCredential = { self.credential }
        operations.usesAgent = { false }
        operations.login = { _, _ in
            let session = self.session()
            return DSMLoginResult(client: DSMClient(baseURL: session.baseURL), session: session)
        }
        operations.discoverLAN = { _ in nil }
        operations.discoverFallback = { [] }
        operations.attachFileStation = { result, _, _ in result.session }
        operations.saveCredential = { self.savedCredentials.append($0) }
        operations.logout = { session, _ in self.logoutSessions.append(session) }
        return operations
    }
}

private struct ForegroundTaggedSnapshot: AppDataProviding {
    let device = MockAppDataProvider().device
    let services: [LaunchpadService] = []
    let containers: [DockerContainer] = []
    let files: [FileItem]
    let tasks: [TaskItem] = []
    let videoLibraryItems: [MediaItem] = []
    let audioLibraryItems: [MediaItem] = []
    let discoveredDevices: [DiscoveredNASDevice] = []
    let agentHealth: AgentHealthSnapshot? = nil
    init(name: String) {
        files = [FileItem(id: UUID(), name: name, subtitle: "/" + name, kind: .video, sizeText: "1 MB", children: [])]
    }
}

private final class StalledCredentialProtocol: URLProtocol {
    static var onStart: (() -> Void)?
    static var onStop: (() -> Void)?
    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "deadline.example.test"
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { Self.onStart?() }
    override func stopLoading() { Self.onStop?() }
}

private final class DroppingResumeDefaults: UserDefaults {
    override func set(_ value: Any?, forKey defaultName: String) {
        // A controlled same-process readback failure, not simulated disk durability.
    }
}

// MARK: - 第八批：可注入偏好域与缓存清理步骤

final class LaunchpadThemePreviewLayoutTests: XCTestCase {
    func testOnlyStackedPreviewSplitsWhenActualWidthAllowsIt() {
        XCTAssertFalse(LaunchpadThemePreviewLayout.usesSplit(theme: .commandCenter, width: 559, accessibility: false))
        XCTAssertTrue(LaunchpadThemePreviewLayout.usesSplit(theme: .commandCenter, width: 560, accessibility: false))
        XCTAssertFalse(LaunchpadThemePreviewLayout.usesSplit(theme: .commandCenter, width: 1000, accessibility: true))
        XCTAssertFalse(LaunchpadThemePreviewLayout.usesSplit(theme: .cleanGrid, width: 1000, accessibility: false))
        XCTAssertFalse(LaunchpadThemePreviewLayout.usesSplit(theme: .glassDeck, width: 1000, accessibility: false))
    }
}

final class AppearanceStoreInjectionTests: XCTestCase {
    private func makeSuite() -> UserDefaults {
        let name = "nastart.tests.appearance.\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: name)!
        addTeardownBlock { suite.removePersistentDomain(forName: name) }
        return suite
    }

    func testEmptySuiteUsesProductDefaults() {
        let store = AppearanceStore(defaults: makeSuite(), noteChange: {})
        XCTAssertEqual(store.launchpadTheme, .cleanGrid)
        XCTAssertTrue(store.compactMetrics)
        XCTAssertTrue(store.showServiceStatus)
    }

    func testChangesWriteOnlyInjectedSuiteAndNotifyOncePerChange() {
        let suite = makeSuite()
        let standardBefore = UserDefaults.standard.object(forKey: AppearancePreferenceKeys.compactMetrics) as? Bool
        var notifications = 0
        let store = AppearanceStore(defaults: suite, noteChange: { notifications += 1 })
        let otherTheme = LaunchpadTheme.allCases.first { $0 != .cleanGrid }!

        store.compactMetrics = false
        store.showServiceStatus = false
        store.launchpadTheme = otherTheme

        XCTAssertEqual(suite.object(forKey: AppearancePreferenceKeys.compactMetrics) as? Bool, false)
        XCTAssertEqual(suite.object(forKey: AppearancePreferenceKeys.showServiceStatus) as? Bool, false)
        XCTAssertEqual(suite.string(forKey: LaunchpadTheme.storageKey), otherTheme.rawValue)
        XCTAssertEqual(notifications, 3)
        XCTAssertEqual(UserDefaults.standard.object(forKey: AppearancePreferenceKeys.compactMetrics) as? Bool,
                       standardBefore)
    }

    func testStoreRestoresSavedValuesFromInjectedSuite() {
        let suite = makeSuite()
        let otherTheme = LaunchpadTheme.allCases.first { $0 != .cleanGrid }!
        suite.set(otherTheme.rawValue, forKey: LaunchpadTheme.storageKey)
        suite.set(false, forKey: AppearancePreferenceKeys.compactMetrics)
        suite.set(false, forKey: AppearancePreferenceKeys.showServiceStatus)

        let store = AppearanceStore(defaults: suite, noteChange: {})

        XCTAssertEqual(store.launchpadTheme, otherTheme)
        XCTAssertFalse(store.compactMetrics)
        XCTAssertFalse(store.showServiceStatus)
    }

    func testUnknownThemeValueFallsBackToDefault() {
        let suite = makeSuite()
        suite.set("not-a-theme", forKey: LaunchpadTheme.storageKey)
        XCTAssertEqual(AppearanceStore(defaults: suite, noteChange: {}).launchpadTheme, .cleanGrid)
    }

    @MainActor
    func testReloadReadsInjectedSuite() {
        let suite = makeSuite()
        let store = AppearanceStore(defaults: suite, noteChange: {})
        suite.set(false, forKey: AppearancePreferenceKeys.compactMetrics)
        store.reloadFromDefaults()
        XCTAssertFalse(store.compactMetrics)
    }

    @MainActor
    func testDebugPlusOverrideTogglesHasPlusInIsolatedDefaultsOnly() {
        let suite = makeSuite()
        let standardBefore = UserDefaults.standard.object(forKey: EntitlementStore.debugPlusOverrideKey)
        let store = EntitlementStore(offlineFixtureStatus: .free, debugPlusDefaults: suite)

        XCTAssertFalse(store.isDebugPlusActive)
        XCTAssertFalse(store.hasPlus)
        XCTAssertFalse(store.canUse(.advancedThemes))

        store.isDebugPlusOverrideEnabled = true

        XCTAssertTrue(store.isDebugPlusActive)
        XCTAssertTrue(store.hasPlus)
        XCTAssertTrue(store.canUse(.advancedThemes))
        XCTAssertEqual(suite.object(forKey: EntitlementStore.debugPlusOverrideKey) as? Bool, true)
        XCTAssertEqual(
            UserDefaults.standard.object(forKey: EntitlementStore.debugPlusOverrideKey) as? Bool,
            standardBefore as? Bool
        )

        store.isDebugPlusOverrideEnabled = false

        XCTAssertFalse(store.isDebugPlusActive)
        XCTAssertFalse(store.hasPlus)
        XCTAssertFalse(store.canUse(.advancedThemes))
    }

    @MainActor
    func testBatch1CommandCenterIsFreeWhileGlassDeckAndCloudSyncPauseNonDestructivelyOnExpiry() {
        XCTAssertFalse(LaunchpadTheme.cleanGrid.isPremium)
        XCTAssertFalse(LaunchpadTheme.commandCenter.isPremium)
        XCTAssertTrue(LaunchpadTheme.glassDeck.isPremium)

        let suite = makeSuite()
        let appearance = AppearanceStore(defaults: suite, noteChange: {})
        appearance.launchpadTheme = .commandCenter

        let freeStore = EntitlementStore(offlineFixtureStatus: .free, debugPlusDefaults: suite)
        XCTAssertEqual(freeStore.effectiveLaunchpadTheme(appearance.launchpadTheme), .commandCenter)
        XCTAssertFalse(freeStore.canUse(.iCloudSync))
        XCTAssertFalse(freeStore.canUse(.advancedThemes))

        let expiredStore = EntitlementStore(offlineFixtureStatus: .expired, debugPlusDefaults: suite)
        XCTAssertEqual(expiredStore.effectiveLaunchpadTheme(appearance.launchpadTheme), .commandCenter)
        XCTAssertFalse(expiredStore.canUse(.iCloudSync))

        // Saved Glass Deck preset falls back cleanly on expiry and restores when Plus becomes active again.
        appearance.launchpadTheme = .glassDeck
        XCTAssertEqual(expiredStore.effectiveLaunchpadTheme(appearance.launchpadTheme), .cleanGrid)
        XCTAssertEqual(suite.string(forKey: LaunchpadTheme.storageKey), LaunchpadTheme.glassDeck.rawValue)
        XCTAssertEqual(appearance.launchpadTheme, .glassDeck)

        expiredStore.isDebugPlusOverrideEnabled = true
        XCTAssertEqual(expiredStore.effectiveLaunchpadTheme(appearance.launchpadTheme), .glassDeck)
        expiredStore.isDebugPlusOverrideEnabled = false
        XCTAssertEqual(expiredStore.effectiveLaunchpadTheme(appearance.launchpadTheme), .cleanGrid)
        XCTAssertEqual(suite.string(forKey: LaunchpadTheme.storageKey), LaunchpadTheme.glassDeck.rawValue)

        // CloudSync pause on expiry keeps local tasks, history, and user's enabled preference intact.
        suite.set(true, forKey: "sync.icloud.enabled.v1")
        let syncStore = CloudSyncStore(defaults: suite, database: MockCloudSyncDatabase())
        syncStore.pauseForEntitlementExpiration()
        XCTAssertTrue(syncStore.isEnabled)
        XCTAssertEqual(syncStore.status, .disabled)
    }
}

final class PrivacyCacheCleanerTests: XCTestCase {
    private final class Recorder { var names: [String] = [] }
    private struct StepFailure: Error {}

    @MainActor
    func testStepsRunOnceInOrderAndReportCleared() async {
        let recorder = Recorder()
        let cleaner = PrivacyCacheCleaner(steps: ["a", "b", "c"].map { name in
            PrivacyCacheCleaner.Step(name: name) { recorder.names.append(name) }
        })
        let outcome = await cleaner.clear()
        XCTAssertEqual(outcome, .cleared)
        XCTAssertEqual(recorder.names, ["a", "b", "c"])
    }

    @MainActor
    func testFailedStepDoesNotSkipLaterStepsAndIsReported() async {
        let recorder = Recorder()
        let cleaner = PrivacyCacheCleaner(steps: [
            .init(name: "a") { recorder.names.append("a") },
            .init(name: "b") { recorder.names.append("b"); throw StepFailure() },
            .init(name: "c") { recorder.names.append("c") }
        ])
        let outcome = await cleaner.clear()
        XCTAssertEqual(outcome, .partial(failedSteps: ["b"]))
        XCTAssertEqual(recorder.names, ["a", "b", "c"])
    }

    func testRemovingTemporaryDirectoriesIgnoresMissingAndRemovesExisting() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("nastart-cache-tests-\(UUID().uuidString)", isDirectory: true)
        let present = base.appendingPathComponent("Present", isDirectory: true)
        try FileManager.default.createDirectory(at: present, withIntermediateDirectories: true)
        try Data([1]).write(to: present.appendingPathComponent("file"))
        addTeardownBlock { try? FileManager.default.removeItem(at: base) }

        XCTAssertNoThrow(try PrivacyCacheCleaner.removeTemporaryDirectories(named: ["Missing", "Present"], in: base))
        XCTAssertFalse(FileManager.default.fileExists(atPath: present.path))
    }

    func testRemovingTemporaryDirectoriesAttemptsAllBeforeThrowing() throws {
        final class FailingFirst: FileManager {
            override func removeItem(at url: URL) throws {
                if url.lastPathComponent == "A" { throw CocoaError(.fileWriteNoPermission) }
                try super.removeItem(at: url)
            }
        }
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("nastart-cache-tests-\(UUID().uuidString)", isDirectory: true)
        let a = base.appendingPathComponent("A", isDirectory: true)
        let b = base.appendingPathComponent("B", isDirectory: true)
        try FileManager.default.createDirectory(at: a, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: b, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: base) }

        XCTAssertThrowsError(try PrivacyCacheCleaner.removeTemporaryDirectories(
            named: ["A", "B"], in: base, fileManager: FailingFirst()))
        XCTAssertTrue(FileManager.default.fileExists(atPath: a.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: b.path))
    }
}

final class NastartShareOutcomeTests: XCTestCase {
    private struct ShareFailure: Error {}

    func testCompletedWithoutErrorIsCompleted() {
        XCTAssertEqual(NastartShareOutcome(completed: true, error: nil), .completed)
    }

    func testNotCompletedWithoutErrorIsCancelled() {
        XCTAssertEqual(NastartShareOutcome(completed: false, error: nil), .cancelled)
    }

    func testAnyErrorIsFailedRegardlessOfCompletedFlag() {
        XCTAssertEqual(NastartShareOutcome(completed: false, error: ShareFailure()), .failed)
        XCTAssertEqual(NastartShareOutcome(completed: true, error: ShareFailure()), .failed)
    }

    func testProductionProbeSimulatesNothing() {
        XCTAssertNil(NastartShareProbe.production.simulated)
    }

}

final class OfflineRootFixtureTests: XCTestCase {
    @MainActor
    func testOfflineRootFixtureWritesOnlyItsEphemeralDomainAndStaysOffline() async throws {
        let suiteName = "nastart.tests.offline-roots"
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
        let suite = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let keys = ["tasks.localState.v1", "nastart.launchpadServiceVisibility.v1", "dsm.cachedSnapshot.v1"]
        let before = keys.map { UserDefaults.standard.data(forKey: $0) }

        let store = AppDataStore.offlineFixture(defaults: suite)
        XCTAssertFalse(store.tasks.isEmpty)
        XCTAssertFalse(store.services.isEmpty)
        store.completeTask(store.tasks[0])
        store.setService(store.services[0], visibleOnLaunchpad: !store.services[0].isLaunchpadVisible)
        await store.refreshServiceHealth()
        _ = try await store.loadFolder(path: "/")

        XCTAssertEqual(keys.map { UserDefaults.standard.data(forKey: $0) }, before)
        XCTAssertNotNil(suite.data(forKey: "tasks.localState.v1"))
        XCTAssertNotNil(suite.data(forKey: "nastart.launchpadServiceVisibility.v1"))
        XCTAssertTrue(store.serviceHealth.isEmpty)
        XCTAssertFalse(store.isRefreshing)

        let connection = NASConnectionStore(offlineFixture: store.device)
        XCTAssertTrue(connection.isConnected)
        XCTAssertNil(connection.agentConnection)
        XCTAssertNil(connection.dsmSession)
    }
}

@MainActor
final class CloudSyncRecordSplitTests: XCTestCase {
    func testChangingTasksLeavesServicesAndPreferencesUntouched() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        let endpoint = URL(string: "https://media.example.test/path?token=local")!
        let serviceName = "Cloud sync fixture service"
        fixture.dataStore.addManualService(name: serviceName, endpoint: endpoint, category: .media, iconText: "M")
        let service = try XCTUnwrap(fixture.dataStore.services.first { $0.name == serviceName && $0.source == .manual })
        XCTAssertEqual(service.endpoint, endpoint)
        await fixture.sync()
        let original = try fixture.record(.services)
        let services: CloudSyncServices = try fixture.payload(.services)
        XCTAssertEqual(services.manualServices.first { $0.id == service.id }?.endpointString,
                       "https://media.example.test/path")
        fixture.database.writes.removeAll()

        let task = Self.task("New task")
        fixture.dataStore.addTask(task)
        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertEqual(fixture.database.writes, ["tasks-workspace"])
        XCTAssertEqual(try fixture.record(.services)["updatedAt"] as? Date, original["updatedAt"] as? Date)
        XCTAssertEqual(try fixture.record(.services)["payload"] as? Data, original["payload"] as? Data)
        XCTAssertEqual(fixture.dataStore.services.first { $0.id == service.id }?.endpoint, endpoint)
        let tasks: CloudSyncTasks = try fixture.payload(.tasks)
        XCTAssertTrue(tasks.pendingTasks.contains { $0.id == task.id })
    }

    func testChangingVisibilityLeavesTasksAndPreferencesUntouched() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        await fixture.sync()
        let original = try fixture.record(.tasks)
        fixture.database.writes.removeAll()

        let service = try XCTUnwrap(fixture.dataStore.services.first)
        fixture.dataStore.setService(service, visibleOnLaunchpad: !service.isLaunchpadVisible)
        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertEqual(fixture.database.writes, ["services-workspace"])
        XCTAssertEqual(try fixture.record(.tasks)["updatedAt"] as? Date, original["updatedAt"] as? Date)
        XCTAssertEqual(try fixture.record(.tasks)["payload"] as? Data, original["payload"] as? Data)
        let services: CloudSyncServices = try fixture.payload(.services)
        XCTAssertEqual(services.serviceVisibilityOverrides[service.launchpadVisibilityKey], !service.isLaunchpadVisible)
    }

    func testMigratesAllSixFieldsAndStopsReadingLegacyRecord() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        let legacy = LegacyCloudSyncFixture.sample()
        try fixture.installLegacy(legacy)

        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        try Self.assertPayload(fixture.payload(.services), matches: legacy.services)
        try Self.assertPayload(fixture.payload(.tasks), matches: legacy.tasks)
        try Self.assertPayload(fixture.payload(.preferences), matches: legacy.preferences)
        for domain in CloudSyncDomain.allCases {
            XCTAssertEqual(try fixture.record(domain)["schemaVersion"] as? Int, 2)
            XCTAssertEqual(try fixture.record(domain)["updatedAt"] as? Date, legacy.updatedAt)
            XCTAssertNotNil(fixture.store.lastSuccessfulSyncAt(for: domain))
        }
        XCTAssertEqual(try fixture.record(.services).recordType, "NastartServices")
        XCTAssertEqual(try fixture.record(.tasks).recordType, "NastartTasks")
        XCTAssertEqual(try fixture.record(.preferences).recordType, "NastartPreferences")
        XCTAssertEqual(fixture.database.records["primary-workspace"]?["migratedToSchemaVersion"] as? Int, 2)
        XCTAssertEqual(fixture.dataStore.tasks.map(\.id), legacy.tasks.pendingTasks.map(\.id))
        XCTAssertEqual(fixture.dataStore.completedTasks.map(\.id), legacy.tasks.completedTasks.map(\.id))
        XCTAssertEqual(fixture.dataStore.serviceVisibilityOverrides, legacy.services.serviceVisibilityOverrides)

        fixture.database.reads.removeAll()
        fixture.database.writes.removeAll()
        let restarted = CloudSyncStore(defaults: fixture.defaults, database: fixture.database)
        await restarted.syncNow(dataStore: fixture.dataStore, appearanceStore: fixture.appearanceStore)

        XCTAssertFalse(fixture.database.reads.contains("primary-workspace"))
        XCTAssertTrue(fixture.database.writes.isEmpty)
    }

    func testEachDomainChoosesItsOwnClock() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        await fixture.sync()
        let initialTaskDate = try XCTUnwrap(try fixture.record(.tasks)["updatedAt"] as? Date)
        let initialServiceDate = try XCTUnwrap(try fixture.record(.services)["updatedAt"] as? Date)
        let initialPreferenceDate = try XCTUnwrap(try fixture.record(.preferences)["updatedAt"] as? Date)

        let localService = try XCTUnwrap(fixture.dataStore.services.first)
        fixture.dataStore.setService(localService, visibleOnLaunchpad: !localService.isLaunchpadVisible)
        fixture.dataStore.addTask(Self.task("Local task"))
        fixture.defaults.set(AppThemeMode.dark.rawValue, forKey: AppThemeMode.storageKey)
        fixture.store.observePreferencesChange()

        let remoteTask = Self.task("Newer remote task")
        try fixture.install(CloudSyncTasks(pendingTasks: [remoteTask], completedTasks: []),
                            in: .tasks, at: initialTaskDate.addingTimeInterval(120))
        try fixture.install(CloudSyncServices(manualServices: [], serviceVisibilityOverrides: ["remote-only": true]),
                            in: .services, at: initialServiceDate.addingTimeInterval(-120))
        try fixture.install(CloudSyncPreferences(stringPreferences: [AppThemeMode.storageKey: AppThemeMode.light.rawValue],
                                                 booleanPreferences: [:]),
                            in: .preferences, at: initialPreferenceDate.addingTimeInterval(-120))
        fixture.database.writes.removeAll()

        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertEqual(Set(fixture.database.writes), ["services-workspace", "preferences-workspace"])
        XCTAssertEqual(fixture.dataStore.tasks.map(\.id), [remoteTask.id])
        let services: CloudSyncServices = try fixture.payload(.services)
        XCTAssertEqual(services.serviceVisibilityOverrides,
                       [localService.launchpadVisibilityKey: !localService.isLaunchpadVisible])
        let preferences: CloudSyncPreferences = try fixture.payload(.preferences)
        XCTAssertEqual(preferences.stringPreferences[AppThemeMode.storageKey], AppThemeMode.dark.rawValue)
    }

    func testPartialMigrationRetriesOnlyMissingDomainBeforeMarkingLegacy() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        let legacy = LegacyCloudSyncFixture.sample()
        try fixture.installLegacy(legacy)
        let existing = CloudSyncServices(manualServices: [], serviceVisibilityOverrides: ["already-on-v2": true])
        try fixture.install(existing, in: .services, at: legacy.updatedAt.addingTimeInterval(1))
        fixture.database.failingWrites = ["tasks-workspace"]

        await fixture.sync()

        XCTAssertTrue(fixture.database.writes.contains("preferences-workspace"))
        XCTAssertNotNil(fixture.store.lastSuccessfulSyncAt(for: .preferences))
        XCTAssertNotNil(fixture.store.lastSuccessfulSyncAt(for: .services))
        XCTAssertNil(fixture.store.lastSuccessfulSyncAt(for: .tasks))
        XCTAssertNil(fixture.database.records["primary-workspace"]?["migratedToSchemaVersion"])
        try Self.assertPayload(fixture.payload(.services), matches: existing)

        fixture.database.failingWrites.removeAll()
        fixture.database.writes.removeAll()
        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertEqual(fixture.database.writes, ["tasks-workspace", "primary-workspace"])
        XCTAssertNotNil(fixture.store.lastSuccessfulSyncAt(for: .tasks))
        try Self.assertPayload(fixture.payload(.tasks), matches: legacy.tasks)
        try Self.assertPayload(fixture.payload(.services), matches: existing)
    }

    func testTaskEditDuringSaveIsRetriedWithoutRewritingOtherDomains() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        await fixture.sync()
        fixture.database.writes.removeAll()
        let first = Self.task("First edit")
        let second = Self.task("Edit during save")
        fixture.dataStore.addTask(first)
        fixture.database.afterStore = { name in
            if name == "tasks-workspace" {
                fixture.database.afterStore = nil
                fixture.dataStore.addTask(second)
            }
        }

        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertEqual(fixture.database.writes, ["tasks-workspace", "tasks-workspace"])
        let tasks: CloudSyncTasks = try fixture.payload(.tasks)
        XCTAssertTrue(tasks.pendingTasks.contains { $0.id == first.id })
        XCTAssertTrue(tasks.pendingTasks.contains { $0.id == second.id })
    }

    func testConflictingSaveRefetchesOnlyTheAffectedDomain() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        await fixture.sync()
        let remoteDate = try XCTUnwrap(try fixture.record(.tasks)["updatedAt"] as? Date).addingTimeInterval(120)
        let remoteTask = Self.task("Newer concurrent task")
        fixture.dataStore.addTask(Self.task("Overtaken edit"))
        fixture.database.writes.removeAll()
        fixture.database.reads.removeAll()
        fixture.database.beforeStore = { name in
            guard name == "tasks-workspace" else { return }
            fixture.database.beforeStore = nil
            try fixture.install(CloudSyncTasks(pendingTasks: [remoteTask], completedTasks: []),
                                in: .tasks, at: remoteDate)
            throw CKError(.serverRecordChanged)
        }

        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertTrue(fixture.database.writes.isEmpty)
        XCTAssertEqual(fixture.database.reads.filter { $0 == "tasks-workspace" }.count, 2)
        XCTAssertEqual(fixture.database.reads.filter { $0 == "services-workspace" }.count, 1)
        XCTAssertEqual(fixture.database.reads.filter { $0 == "preferences-workspace" }.count, 1)
        XCTAssertEqual(fixture.dataStore.tasks.map(\.id), [remoteTask.id])
    }

    private static func task(_ title: String) -> TaskItem {
        TaskItem(id: UUID(), title: title, subtitle: "", symbol: "bell", isUrgent: false,
                 createdAt: Date(timeIntervalSince1970: 100))
    }

    private static func assertPayload<Payload: Encodable>(
        _ payload: Payload, matches expected: Payload, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        XCTAssertEqual(try encoder.encode(payload), try encoder.encode(expected), file: file, line: line)
    }
}

@MainActor
final class CloudSyncTwoDeviceTests: XCTestCase {
    func testTaskEditReachesBWithoutChangingServicesOrPreferences() async throws {
        let devices = CloudSyncTwoDeviceHarness()
        defer { devices.cleanUp() }
        let (a, b) = (devices.a, devices.b)
        a.dataStore.addManualService(name: "Local fixture service", endpoint: URL(string: "https://media.example.test")!,
                                     category: .media, iconText: "M")
        a.defaults.set(AppThemeMode.dark.rawValue, forKey: AppThemeMode.storageKey)
        a.store.observePreferencesChange()
        await devices.syncBoth()
        XCTAssertTrue(b.dataStore.services.contains { $0.name == "Local fixture service" && $0.source == .manual })
        XCTAssertEqual(b.defaults.string(forKey: AppThemeMode.storageKey), AppThemeMode.dark.rawValue)
        let beforeB = try devices.localContents(of: b)
        let beforeCloud = try devices.cloudContents()
        devices.database.writes.removeAll()

        let task = Self.task("Created on A")
        a.dataStore.addTask(task)
        try devices.assertContents(of: b, matches: beforeB)
        await devices.syncA()
        XCTAssertEqual(devices.database.writes, ["tasks-workspace"])
        try devices.assertContents(of: b, matches: beforeB)
        await devices.syncB()

        let expected = try CloudSyncTwoDeviceHarness.Contents(
            services: beforeB.services, tasks: devices.localContents(of: a).tasks, preferences: beforeB.preferences
        )
        try devices.assertContents(of: b, matches: expected)
        XCTAssertTrue(b.dataStore.tasks.contains { $0.id == task.id })
        XCTAssertEqual(devices.database.writes, ["tasks-workspace"])
        let afterCloud = try devices.cloudContents()
        XCTAssertEqual(afterCloud.services, beforeCloud.services)
        XCTAssertEqual(afterCloud.preferences, beforeCloud.preferences)
        devices.assertState(of: b)
    }

    func testVisibilityEditReachesBWithoutChangingTasksOrPreferences() async throws {
        let devices = CloudSyncTwoDeviceHarness()
        defer { devices.cleanUp() }
        let (a, b) = (devices.a, devices.b)
        let task = Self.task("Keep this task")
        a.dataStore.addTask(task)
        a.defaults.set(AppThemeMode.dark.rawValue, forKey: AppThemeMode.storageKey)
        a.store.observePreferencesChange()
        await devices.syncBoth()
        XCTAssertTrue(b.dataStore.tasks.contains { $0.id == task.id })
        XCTAssertEqual(b.defaults.string(forKey: AppThemeMode.storageKey), AppThemeMode.dark.rawValue)
        let beforeB = try devices.localContents(of: b)
        let beforeCloud = try devices.cloudContents()
        devices.database.writes.removeAll()

        let service = try XCTUnwrap(a.dataStore.services.first)
        let visible = !service.isLaunchpadVisible
        a.dataStore.setService(service, visibleOnLaunchpad: visible)
        await devices.syncA()
        XCTAssertEqual(devices.database.writes, ["services-workspace"])
        try devices.assertContents(of: b, matches: beforeB)
        await devices.syncB()

        let expected = try CloudSyncTwoDeviceHarness.Contents(
            services: devices.localContents(of: a).services, tasks: beforeB.tasks, preferences: beforeB.preferences
        )
        try devices.assertContents(of: b, matches: expected)
        XCTAssertEqual(b.dataStore.serviceVisibilityOverrides[service.launchpadVisibilityKey], visible)
        XCTAssertEqual(devices.database.writes, ["services-workspace"])
        let afterCloud = try devices.cloudContents()
        XCTAssertEqual(afterCloud.tasks, beforeCloud.tasks)
        XCTAssertEqual(afterCloud.preferences, beforeCloud.preferences)
        devices.assertState(of: b)
    }

    func testASeedsV2FromLegacyAndBReadsAllThreeRecordsWithoutRewriting() async throws {
        let devices = CloudSyncTwoDeviceHarness()
        defer { devices.cleanUp() }
        let (a, b) = (devices.a, devices.b)
        let legacy = LegacyCloudSyncFixture.sample()
        try a.installLegacy(legacy)
        let beforeB = try devices.localContents(of: b)
        XCTAssertNotEqual(a.suiteName, b.suiteName)
        let expected = try CloudSyncTwoDeviceHarness.Contents(
            services: CloudSyncRecord.encode(legacy.services), tasks: CloudSyncRecord.encode(legacy.tasks),
            preferences: CloudSyncRecord.encode(legacy.preferences)
        )

        await devices.syncA()
        devices.assertState(of: a)
        XCTAssertEqual(try devices.cloudContents(), expected)
        XCTAssertEqual(Set(devices.database.writes),
                       ["services-workspace", "tasks-workspace", "preferences-workspace", "primary-workspace"])
        XCTAssertEqual(devices.database.records["primary-workspace"]?["migratedToSchemaVersion"] as? Int, 2)
        let migratedA = try devices.localContents(of: a)
        try devices.assertContents(of: b, matches: beforeB)
        devices.database.writes.removeAll()
        devices.database.reads.removeAll()

        await devices.syncB()
        devices.assertState(of: b)
        XCTAssertEqual(try devices.cloudContents(), expected)
        XCTAssertTrue(devices.database.writes.isEmpty)
        XCTAssertEqual(devices.database.reads.sorted(),
                       ["preferences-workspace", "primary-workspace", "services-workspace", "tasks-workspace"])
        for domain in CloudSyncDomain.allCases {
            XCTAssertEqual(try b.record(domain)["schemaVersion"] as? Int, 2)
            XCTAssertEqual(try b.record(domain)["updatedAt"] as? Date, legacy.updatedAt)
            XCTAssertNotNil(b.store.lastSuccessfulSyncAt(for: domain))
        }
        try devices.assertContents(of: b, matches: migratedA)
    }

    func testPendingAndFailureStayLocalUntilTheSuccessfulRetryReachesB() async throws {
        let devices = CloudSyncTwoDeviceHarness()
        defer { devices.cleanUp() }
        let (a, b) = (devices.a, devices.b)
        await devices.syncBoth()
        let beforeB = try devices.localContents(of: b)
        devices.database.writes.removeAll()
        let task = Self.task("Retry on A")
        a.dataStore.addTask(task)
        devices.assertState(of: a, pending: true)
        devices.assertState(of: b)
        XCTAssertTrue(devices.database.writes.isEmpty)

        devices.database.beforeStore = { name in
            if name == "tasks-workspace" { throw CloudSyncError.payloadTooLarge }
        }
        await devices.syncA()
        let diagnostic = CloudSyncError.payloadTooLarge.diagnosticCode
        devices.assertState(of: a, status: .failed(diagnostic), pending: true)
        let key = try XCTUnwrap(devices.presentation(for: a).syncErrorDetailKey)
        XCTAssertEqual(key, "mine.sync.error.payload_too_large")
        let message = Bundle(for: AppDataStore.self).localizedString(forKey: key, value: nil, table: nil)
        XCTAssertNotEqual(message, key)
        XCTAssertFalse(message.contains(diagnostic))
        await devices.syncB()
        devices.assertState(of: b)
        try devices.assertContents(of: b, matches: beforeB)
        XCTAssertTrue(devices.database.writes.isEmpty)

        devices.database.beforeStore = nil
        await devices.syncA()
        devices.assertState(of: a)
        XCTAssertEqual(devices.database.writes, ["tasks-workspace"])
        XCTAssertNil(devices.presentation(for: a).syncErrorDetailKey)
        XCTAssertFalse(b.dataStore.tasks.contains { $0.id == task.id })
        await devices.syncB()
        devices.assertState(of: b)
        XCTAssertEqual(devices.presentation(for: b).statusTitleKey, "mine.sync.status.available")
        XCTAssertTrue(b.dataStore.tasks.contains { $0.id == task.id })
        XCTAssertEqual(devices.database.writes, ["tasks-workspace"])
    }

    func testADeletesAndBWritesNewerStaleSnapshot() async throws {
        let devices = CloudSyncTwoDeviceHarness(observesDataStoreChanges: false)
        defer { devices.cleanUp() }
        let (a, b) = (devices.a, devices.b)
        let task = Self.task("Deleted on A")
        a.dataStore.addTask(task)
        await devices.syncBoth()
        XCTAssertTrue(b.dataStore.tasks.contains { $0.id == task.id })

        a.dataStore.deleteTask(task)
        await devices.syncA()
        b.dataStore.setTask(task, muted: true)
        let otherTask = Self.task("Keep B's newer task")
        b.dataStore.addTask(otherTask)
        b.defaults.set(Date().addingTimeInterval(120), forKey: CloudSyncDomain.tasks.changeKey)
        b.database.writes.removeAll()
        await devices.syncB()

        XCTAssertEqual(b.store.status, .available)
        XCTAssertEqual(b.database.writes, ["tasks-workspace"])
        XCTAssertFalse(b.dataStore.tasks.contains { $0.id == task.id })
        XCTAssertTrue(b.dataStore.tasks.contains { $0.id == otherTask.id })
        let cloud: CloudSyncTasks = try b.payload(.tasks)
        XCTAssertFalse(cloud.pendingTasks.contains { $0.id == task.id })
        XCTAssertEqual(cloud.deletedTasks.map(\.id), [task.id])
        await devices.syncA()
        XCTAssertFalse(a.dataStore.tasks.contains { $0.id == task.id })
        XCTAssertTrue(a.dataStore.tasks.contains { $0.id == otherTask.id })
    }

    func testBDeletesAndARepairsNewerVersionTwoSnapshotWithoutDeletedTasksField() async throws {
        struct OriginalTasksPayload: Encodable {
            let pendingTasks: [TaskItem]
            let completedTasks: [TaskItem]
        }
        let devices = CloudSyncTwoDeviceHarness(observesDataStoreChanges: false)
        defer { devices.cleanUp() }
        let (a, b) = (devices.a, devices.b)
        let task = Self.task("Deleted on B")
        a.dataStore.addTask(task)
        await devices.syncBoth()
        XCTAssertTrue(a.dataStore.tasks.contains { $0.id == task.id })
        XCTAssertTrue(b.dataStore.tasks.contains { $0.id == task.id })

        b.dataStore.deleteTask(task)
        await devices.syncB()
        await devices.syncA()
        XCTAssertFalse(a.dataStore.tasks.contains { $0.id == task.id })
        XCTAssertEqual(a.dataStore.makeCloudSyncTasks().deletedTasks.map(\.id), [task.id])

        let otherTask = Self.task("Keep the newer remote task")
        try a.install(OriginalTasksPayload(pendingTasks: [task, otherTask], completedTasks: []),
                      in: .tasks, at: Date().addingTimeInterval(120))
        a.database.writes.removeAll()
        await devices.syncA()

        XCTAssertEqual(a.store.status, .available)
        XCTAssertEqual(a.database.writes, ["tasks-workspace"])
        XCTAssertEqual(a.dataStore.tasks.map(\.id), [otherTask.id])
        let cloud: CloudSyncTasks = try a.payload(.tasks)
        XCTAssertEqual(cloud.pendingTasks.map(\.id), [otherTask.id])
        XCTAssertEqual(cloud.deletedTasks.map(\.id), [task.id])
    }

    func testHistoryDeletionWinsOverStalePendingAndCompletedCopies() async throws {
        let devices = CloudSyncTwoDeviceHarness(observesDataStoreChanges: false)
        defer { devices.cleanUp() }
        let (a, b) = (devices.a, devices.b)
        let task = Self.task("Completed")
        a.dataStore.addTask(task)
        a.dataStore.completeTask(task)
        let completed = try XCTUnwrap(a.dataStore.completedTasks.first { $0.id == task.id })
        XCTAssertTrue(a.dataStore.makeCloudSyncTasks().deletedTasks.isEmpty)
        await devices.syncBoth()
        XCTAssertTrue(b.dataStore.completedTasks.contains { $0.id == task.id })

        a.dataStore.deleteTask(completed)
        await devices.syncA()
        let cloud: CloudSyncTasks = try a.payload(.tasks)
        XCTAssertTrue(cloud.completedTasks.isEmpty)
        XCTAssertEqual(cloud.deletedTasks.map(\.id), [task.id])

        try a.install(CloudSyncTasks(pendingTasks: [task], completedTasks: [completed],
                                    deletedTasks: cloud.deletedTasks),
                      in: .tasks, at: Date().addingTimeInterval(120))
        await devices.syncB()

        XCTAssertEqual(b.store.status, .available)
        XCTAssertTrue(b.dataStore.tasks.isEmpty)
        XCTAssertTrue(b.dataStore.completedTasks.isEmpty)
        let repaired: CloudSyncTasks = try b.payload(.tasks)
        XCTAssertTrue(repaired.pendingTasks.isEmpty)
        XCTAssertTrue(repaired.completedTasks.isEmpty)
        XCTAssertEqual(repaired.deletedTasks, cloud.deletedTasks)
    }

    private static func task(_ title: String) -> TaskItem {
        TaskItem(id: UUID(), title: title, subtitle: "", symbol: "bell", isUrgent: false)
    }
}

@MainActor
final class CloudSyncTaskTombstoneTests: XCTestCase {
    func testSavingAndApplyingPrunesExpiredDeletions() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        let now = Date()
        let yesterday = now.addingTimeInterval(-86_400)
        let expired = DeletedTask(id: UUID(), deletedAt: now.addingTimeInterval(-31 * 86_400))
        let retained = DeletedTask(id: UUID(), deletedAt: yesterday)
        let boundary = DeletedTask(id: UUID(), deletedAt: now.addingTimeInterval(-30 * 86_400))
        XCTAssertEqual(CloudSyncStore.retainedTaskDeletions([boundary], now: now), [boundary])
        let local = LocalTaskStore(defaults: fixture.defaults)
        _ = local.save(pending: [], history: [], deletedTasks: [expired, retained])
        let persisted = try XCTUnwrap(fixture.defaults.data(forKey: "tasks.deleted.v1"))
        XCTAssertEqual(try JSONDecoder().decode([DeletedTask].self, from: persisted), [retained])
        XCTAssertEqual(local.load()?.deletedTasks, [retained])

        await fixture.sync()
        try fixture.install(CloudSyncTasks(pendingTasks: [], completedTasks: [], deletedTasks: [expired, retained]),
                            in: .tasks, at: now.addingTimeInterval(120))
        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        let cloud: CloudSyncTasks = try fixture.payload(.tasks)
        XCTAssertEqual(cloud.deletedTasks, [retained])
        XCTAssertEqual(local.load()?.deletedTasks, [retained])
    }

    func testDeleteTaskCancelsReminderAndPersistsRemovalFromBothLists() async throws {
        var cancellations: [UUID] = []
        let fixture = CloudSyncFixture(cancelReminder: { cancellations.append($0.id) })
        defer { fixture.cleanUp() }
        let pending = Self.task("Remove both copies")
        let otherTask = Self.task("Keep this task")
        var completed = pending
        completed.completedAt = Date()
        fixture.dataStore.applyCloudSyncTasks(
            CloudSyncTasks(pendingTasks: [pending, otherTask], completedTasks: [completed])
        )
        let local = LocalTaskStore(defaults: fixture.defaults)
        let listsBeforeDelete = try XCTUnwrap(fixture.defaults.data(forKey: "tasks.localState.v1"))
        fixture.defaults.removeObject(forKey: "tasks.deleted.v1")
        XCTAssertEqual(local.load()?.pending.map(\.id), [pending.id, otherTask.id])
        XCTAssertEqual(local.load()?.deletedTasks, [])
        cancellations.removeAll()

        let before = Date()
        fixture.dataStore.deleteTask(pending)

        XCTAssertEqual(cancellations, [pending.id])
        XCTAssertEqual(fixture.dataStore.tasks.map(\.id), [otherTask.id])
        XCTAssertTrue(fixture.dataStore.completedTasks.isEmpty)
        let saved = try XCTUnwrap(local.load())
        XCTAssertEqual(saved.pending.map(\.id), [otherTask.id])
        XCTAssertTrue(saved.history.isEmpty)
        XCTAssertEqual(saved.deletedTasks.map(\.id), [pending.id])
        let mark = try XCTUnwrap(saved.deletedTasks.first)
        XCTAssertGreaterThanOrEqual(mark.deletedAt, before)
        XCTAssertLessThanOrEqual(mark.deletedAt, Date())

        // Restore the older lists while keeping the deletion, as if restoration
        // occurred between the two defaults writes.
        fixture.defaults.set(listsBeforeDelete, forKey: "tasks.localState.v1")
        XCTAssertEqual(local.load()?.pending.map(\.id), [otherTask.id])
        XCTAssertEqual(local.load()?.history.map(\.id), [])

        fixture.dataStore.deleteTask(pending)
        fixture.dataStore.addTask(pending)
        XCTAssertEqual(local.load()?.deletedTasks, [mark])
        XCTAssertEqual(fixture.dataStore.tasks.map(\.id), [otherTask.id])
    }

    func testDeleteOnlyWritesTasksRecord() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        let task = Self.task("Delete without changing other records")
        fixture.dataStore.addTask(task)
        await fixture.sync()
        let otherDomains: [CloudSyncDomain] = [.services, .preferences]
        let originals = try otherDomains.map { try fixture.record($0) }
        fixture.database.writes.removeAll()

        fixture.dataStore.deleteTask(task)
        await fixture.sync()

        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertEqual(fixture.database.writes, ["tasks-workspace"])
        for (domain, original) in zip(otherDomains, originals) {
            let record = try fixture.record(domain)
            XCTAssertEqual(record["updatedAt"] as? Date, original["updatedAt"] as? Date)
            XCTAssertEqual(record["payload"] as? Data, original["payload"] as? Data)
        }
    }

    func testUnionKeepsEarliestDeletionAndSurvivesFailedWrite() async throws {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        let common = Self.task("Deleted on both devices")
        let localOnly = Self.task("Deleted locally")
        let remoteOnly = Self.task("Deleted remotely")
        fixture.dataStore.addTask(remoteOnly)
        fixture.dataStore.deleteTask(common)
        fixture.dataStore.deleteTask(localOnly)
        let localDeletions = fixture.dataStore.makeCloudSyncTasks().deletedTasks
        let localMark = try XCTUnwrap(localDeletions.first { $0.id == common.id })
        let earlier = DeletedTask(id: common.id, deletedAt: localMark.deletedAt.addingTimeInterval(-60))
        let remoteMark = DeletedTask(id: remoteOnly.id, deletedAt: Date())
        try fixture.install(CloudSyncTasks(pendingTasks: [localOnly], completedTasks: [],
                                          deletedTasks: [remoteMark, earlier]),
                            in: .tasks, at: Date().addingTimeInterval(120))
        fixture.database.failingWrites = ["tasks-workspace"]
        await fixture.sync()

        let expected = [earlier, remoteMark, try XCTUnwrap(localDeletions.first { $0.id == localOnly.id })]
            .sorted { $0.id.uuidString < $1.id.uuidString }
        XCTAssertEqual(LocalTaskStore(defaults: fixture.defaults).load()?.deletedTasks, expected)
        XCTAssertTrue(fixture.dataStore.tasks.isEmpty)
        XCTAssertNotEqual(fixture.store.status, .available)

        fixture.database.failingWrites = []
        await fixture.sync()
        let cloud: CloudSyncTasks = try fixture.payload(.tasks)
        XCTAssertTrue(cloud.pendingTasks.isEmpty)
        XCTAssertEqual(cloud.deletedTasks, expected)
        XCTAssertEqual(fixture.store.status, .available)
        fixture.database.writes.removeAll()
        await fixture.sync()
        XCTAssertTrue(fixture.database.writes.isEmpty)
    }

    private static func task(_ title: String) -> TaskItem {
        TaskItem(id: UUID(), title: title, subtitle: "", symbol: "bell", isUrgent: false)
    }
}

@MainActor
final class CloudSyncStatusTests: XCTestCase {
    func testEachDomainBecomesPendingOnLocalEditAndClearsAfterSync() async throws {
        let fixture = CloudSyncFixture(observesDataStoreChanges: true)
        defer { fixture.cleanUp() }
        XCTAssertFalse(fixture.store.hasPendingChanges)
        XCTAssertNil(fixture.store.lastSuccessfulSyncAt)
        await fixture.sync()
        XCTAssertFalse(fixture.store.hasPendingChanges)

        let service = try XCTUnwrap(fixture.dataStore.services.first)
        fixture.database.writes.removeAll()
        fixture.dataStore.setService(service, visibleOnLaunchpad: !service.isLaunchpadVisible)
        XCTAssertTrue(fixture.store.hasPendingChanges)
        XCTAssertTrue(fixture.database.writes.isEmpty)
        await fixture.sync()
        XCTAssertFalse(fixture.store.hasPendingChanges)
        XCTAssertEqual(fixture.database.writes, ["services-workspace"])

        fixture.database.writes.removeAll()
        fixture.dataStore.addTask(Self.task("Task added offline"))
        XCTAssertTrue(fixture.store.hasPendingChanges)
        XCTAssertTrue(fixture.database.writes.isEmpty)
        await fixture.sync()
        XCTAssertFalse(fixture.store.hasPendingChanges)
        XCTAssertEqual(fixture.database.writes, ["tasks-workspace"])

        fixture.database.writes.removeAll()
        fixture.defaults.set(AppThemeMode.dark.rawValue, forKey: AppThemeMode.storageKey)
        fixture.store.observePreferencesChange()
        XCTAssertTrue(fixture.store.hasPendingChanges)
        XCTAssertTrue(fixture.database.writes.isEmpty)
        await fixture.sync()
        XCTAssertFalse(fixture.store.hasPendingChanges)
        XCTAssertEqual(fixture.database.writes, ["preferences-workspace"])
        XCTAssertNotNil(fixture.store.lastSuccessfulSyncAt)
    }

    func testFailedDomainStaysPendingAfterRestartAndOnlyItRetries() async throws {
        let fixture = CloudSyncFixture(observesDataStoreChanges: true)
        defer { fixture.cleanUp() }
        await fixture.sync()
        let taskSuccess = fixture.store.lastSuccessfulSyncAt(for: .tasks)
        let service = try XCTUnwrap(fixture.dataStore.services.first)
        fixture.dataStore.setService(service, visibleOnLaunchpad: !service.isLaunchpadVisible)
        fixture.dataStore.addTask(Self.task("Upload fails"))
        fixture.database.writes.removeAll()
        fixture.database.beforeStore = { recordName in
            if recordName == "tasks-workspace" { throw CloudSyncError.payloadTooLarge }
        }

        await fixture.sync()
        XCTAssertEqual(fixture.store.status, .failed(CloudSyncError.payloadTooLarge.diagnosticCode))
        XCTAssertEqual(Self.presentation(status: fixture.store.status).syncErrorDetailKey, "mine.sync.error.payload_too_large")
        XCTAssertEqual(fixture.database.writes, ["services-workspace"])
        XCTAssertEqual(fixture.store.lastSuccessfulSyncAt(for: .tasks), taskSuccess)
        XCTAssertTrue(fixture.store.hasPendingChanges)

        let restarted = CloudSyncStore(defaults: fixture.defaults, database: fixture.database)
        XCTAssertTrue(restarted.hasPendingChanges)
        fixture.database.beforeStore = nil
        fixture.database.writes.removeAll()
        await restarted.syncNow(dataStore: fixture.dataStore, appearanceStore: fixture.appearanceStore)
        XCTAssertEqual(restarted.status, .available)
        XCTAssertEqual(fixture.database.writes, ["tasks-workspace"])
        XCTAssertFalse(restarted.hasPendingChanges)
    }

    func testLocalEditsDuringEveryUploadRemainPendingAfterRetryLimit() async throws {
        let fixture = CloudSyncFixture(observesDataStoreChanges: true)
        defer { fixture.cleanUp() }
        await fixture.sync()
        fixture.dataStore.addTask(Self.task("Initial task"))
        fixture.database.afterStore = { name in
            guard name == "tasks-workspace" else { return }
            fixture.dataStore.addTask(Self.task("Edited during upload"))
            XCTAssertTrue(fixture.store.hasPendingChanges)
        }

        await fixture.sync()
        fixture.database.afterStore = nil
        XCTAssertEqual(fixture.store.status, .failed(CloudSyncError.localChangesDuringSync.diagnosticCode))
        XCTAssertTrue(fixture.store.hasPendingChanges)
        await fixture.sync()
        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertFalse(fixture.store.hasPendingChanges)
    }

    func testAcknowledgedRemoteNormalizationDoesNotShowPending() async throws {
        let fixture = CloudSyncFixture(observesDataStoreChanges: true)
        defer { fixture.cleanUp() }
        await fixture.sync()
        let invalid = StoredManualLaunchpadService(
            id: UUID(), name: "", endpointString: "https://service.example.test",
            categoryRawValue: ServiceCategory.tools.rawValue, iconText: "T", createdAt: Date()
        )
        try fixture.install(CloudSyncServices(manualServices: [invalid], serviceVisibilityOverrides: [:]),
                            in: .services, at: Date() + 120)
        fixture.database.writes.removeAll()
        await fixture.sync()
        XCTAssertEqual(fixture.store.status, .available)
        XCTAssertTrue(fixture.dataStore.makeCloudSyncServices().manualServices.isEmpty)
        XCTAssertFalse(fixture.store.hasPendingChanges)
        XCTAssertTrue(fixture.database.writes.isEmpty)
    }

    func testKnownAndUnknownFailuresResolveOnlyToLocalizedMessages() async throws {
        let known = [
            (CloudSyncError.payloadTooLarge.diagnosticCode, "mine.sync.error.payload_too_large"),
            (CloudSyncError.conflictRetryLimit.diagnosticCode, "mine.sync.error.conflict_retry_limit"),
            (CloudSyncError.incompatibleRemoteSnapshot.diagnosticCode, "mine.sync.error.incompatible_remote_snapshot"),
            (CloudSyncError.localChangesDuringSync.diagnosticCode, "mine.sync.error.local_changes_during_sync"),
            ("missing-icloud-entitlement", "mine.sync.error.missing_entitlement")
        ]
        let generic = "mine.sync.error.generic"
        let unknown = ["unknown", "cloudkit:3", "unreachable", "account-status-unavailable",
                       "account-status-unknown", "Untrusted text https://example.invalid/private"]
        let appBundle = Bundle(for: AppDataStore.self)
        for (diagnostic, key) in known + unknown.map({ ($0, generic) }) {
            XCTAssertEqual(Self.presentation(status: .failed(diagnostic)).syncErrorDetailKey, key)
            for language in ["en", "zh-Hans"] {
                let url = try XCTUnwrap(appBundle.url(forResource: language, withExtension: "lproj"))
                let bundle = try XCTUnwrap(Bundle(url: url))
                let message = bundle.localizedString(forKey: key, value: nil, table: nil)
                XCTAssertNotEqual(message, key)
                XCTAssertFalse(message.contains(diagnostic))
            }
        }
        XCTAssertNil(Self.presentation(status: .available).syncErrorDetailKey)
    }

    func testFirstSyncPendingTitleAndControlsRespectExistingGates() async throws {
        let locked = Self.presentation(canUseSync: false, isEnabled: false, status: .disabled)
        XCTAssertTrue(locked.isToggleDisabled)
        XCTAssertTrue(locked.showsPlusLink)
        XCTAssertEqual(locked.syncNow, .hidden)
        XCTAssertEqual(locked.lastSuccess, .waiting)
        let appBundle = Bundle(for: AppDataStore.self)
        let zhURL = try XCTUnwrap(appBundle.url(forResource: "zh-Hans", withExtension: "lproj"))
        let zh = try XCTUnwrap(Bundle(url: zhURL))
        XCTAssertEqual(zh.localizedString(forKey: "mine.sync.waiting", value: nil, table: nil), "等待首次同步")
        XCTAssertEqual(zh.localizedString(forKey: "mine.sync.pending", value: nil, table: nil), "待同步")

        let date = Date()
        let ready = Self.presentation(lastSuccess: date, pending: true)
        XCTAssertFalse(ready.isToggleDisabled)
        XCTAssertFalse(ready.showsPlusLink)
        XCTAssertEqual(ready.syncNow, .ready)
        XCTAssertEqual(ready.lastSuccess, .time(date))
        XCTAssertEqual(ready.statusTitleKey, "mine.sync.status.ready")
        XCTAssertEqual(Self.presentation().statusTitleKey, "mine.sync.status.available")
        XCTAssertEqual(Self.presentation(status: .syncing).syncNow, .syncing)
    }

    func testPartialSyncFailureDoesNotAdvanceLastSuccessfulSyncAt() async {
        let fixture = CloudSyncFixture()
        defer { fixture.cleanUp() }
        fixture.database.failingWrites = [CloudSyncDomain.tasks.recordID.recordName]

        await fixture.sync()

        XCTAssertNil(fixture.store.lastSuccessfulSyncAt)
        XCTAssertNotNil(fixture.store.lastSuccessfulSyncAt(for: .services))
        XCTAssertNil(fixture.store.lastSuccessfulSyncAt(for: .tasks))
        guard case .failed = fixture.store.status else {
            return XCTFail("Expected .failed status, got \(fixture.store.status)")
        }
    }

    func testBindSchedulesSyncOnChangesAndBlocksWhenPlusExpires() async throws {
        let fixture = CloudSyncFixture(observesDataStoreChanges: true)
        defer { fixture.cleanUp() }

        var plusEntitled = true
        fixture.store.bind(
            dataStore: fixture.dataStore,
            appearanceStore: fixture.appearanceStore,
            isSyncEntitled: { plusEntitled }
        )

        fixture.defaults.set("noise", forKey: "unrelated.debug.key")
        XCTAssertFalse(fixture.store.observePreferencesChange())

        fixture.defaults.set(AppThemeMode.dark.rawValue, forKey: AppThemeMode.storageKey)
        XCTAssertTrue(fixture.store.observePreferencesChange())
        try await Task.sleep(nanoseconds: 1_150_000_000)
        XCTAssertFalse(fixture.database.writes.isEmpty)

        let writesBeforeExpiry = fixture.database.writes.count
        plusEntitled = false
        fixture.store.pauseForEntitlementExpiration()
        XCTAssertTrue(fixture.store.isEnabled)
        XCTAssertEqual(fixture.store.status, .disabled)

        fixture.defaults.set(AppThemeMode.light.rawValue, forKey: AppThemeMode.storageKey)
        XCTAssertTrue(fixture.store.observePreferencesChange())
        await fixture.store.syncNow(dataStore: fixture.dataStore, appearanceStore: fixture.appearanceStore)
        try await Task.sleep(nanoseconds: 1_100_000_000)
        XCTAssertEqual(fixture.database.writes.count, writesBeforeExpiry)
        XCTAssertEqual(fixture.store.status, .disabled)
    }

    func testSyncNowQueuesFollowUpSyncForEditDuringInFlightWrite() async throws {
        let fixture = CloudSyncFixture(observesDataStoreChanges: true)
        defer { fixture.cleanUp() }

        fixture.store.bind(
            dataStore: fixture.dataStore,
            appearanceStore: fixture.appearanceStore,
            isSyncEntitled: { true }
        )
        var injectedDuringFirstWrite = false
        fixture.database.beforeStore = { _ in
            guard !injectedDuringFirstWrite else { return }
            injectedDuringFirstWrite = true
            Task { @MainActor in
                await fixture.store.syncNow(
                    dataStore: fixture.dataStore,
                    appearanceStore: fixture.appearanceStore
                )
            }
        }
        fixture.dataStore.addManualService(
            name: "Initial",
            endpoint: URL(string: "https://initial.example.test")!,
            category: .media,
            iconText: "I"
        )
        await fixture.sync()
        XCTAssertTrue(injectedDuringFirstWrite)
        try await Task.sleep(nanoseconds: 1_150_000_000)
        XCTAssertGreaterThan(fixture.database.reads.count, 3)
    }

    private static func task(_ title: String) -> TaskItem {
        TaskItem(id: UUID(), title: title, subtitle: "", symbol: "bell", isUrgent: false)
    }

    private static func presentation(
        canUseSync: Bool = true, isEnabled: Bool = true, status: CloudSyncAvailability = .available,
        lastSuccess: Date? = nil, pending: Bool = false
    ) -> SyncSettingsPresentation {
        SyncSettingsPresentation(canUseSync: canUseSync, isEnabled: isEnabled, status: status,
                                 lastSuccessfulSyncAt: lastSuccess, hasPendingChanges: pending)
    }
}

private struct LegacyCloudSyncFixture {
    let updatedAt: Date
    let services: CloudSyncServices
    let tasks: CloudSyncTasks
    let preferences: CloudSyncPreferences

    static func sample() -> Self {
        func task(_ title: String) -> TaskItem {
            TaskItem(id: UUID(), title: title, subtitle: "", symbol: "bell", isUrgent: false,
                     createdAt: Date(timeIntervalSince1970: 100))
        }

        let service = StoredManualLaunchpadService(
            id: UUID(), name: "Legacy", endpointString: "https://legacy.example.test/media",
            categoryRawValue: ServiceCategory.media.rawValue, iconText: "L", createdAt: Date(timeIntervalSince1970: 100)
        )
        var completed = task("History")
        completed.completedAt = Date(timeIntervalSince1970: 200)
        return LegacyCloudSyncFixture(
            updatedAt: Date(timeIntervalSince1970: 1_000),
            services: CloudSyncServices(manualServices: [service], serviceVisibilityOverrides: ["legacy": false]),
            tasks: CloudSyncTasks(pendingTasks: [task("Pending")], completedTasks: [completed]),
            preferences: CloudSyncPreferences(stringPreferences: [AppThemeMode.storageKey: AppThemeMode.dark.rawValue],
                                              booleanPreferences: [AppearancePreferenceKeys.showCardSubtitle: true])
        )
    }
}

@MainActor
private final class CloudSyncFixture {
    let suiteName = "CloudSyncRecordSplitTests.\(UUID())"
    let defaults: UserDefaults
    let database: MockCloudSyncDatabase
    let dataStore: AppDataStore
    let appearanceStore: AppearanceStore
    let store: CloudSyncStore

    init(
        database: MockCloudSyncDatabase? = nil, cancelReminder: @escaping @MainActor (TaskItem) -> Void = { _ in },
        observesDataStoreChanges: Bool = false
    ) {
        self.database = database ?? MockCloudSyncDatabase()
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.set(true, forKey: "sync.icloud.enabled.v1")
        store = CloudSyncStore(defaults: defaults, database: self.database)
        dataStore = AppDataStore.offlineFixture(defaults: defaults, cancelReminder: cancelReminder,
                                              cloudSyncStore: observesDataStoreChanges ? store : nil)
        appearanceStore = AppearanceStore(defaults: defaults, noteChange: {})
    }

    func cleanUp() { defaults.removePersistentDomain(forName: suiteName) }

    func sync() async { await store.syncNow(dataStore: dataStore, appearanceStore: appearanceStore) }

    func record(_ domain: CloudSyncDomain) throws -> CKRecord {
        try XCTUnwrap(database.records[domain.recordID.recordName])
    }

    func payload<Payload: Decodable>(_ domain: CloudSyncDomain) throws -> Payload {
        let data = try XCTUnwrap(try record(domain)["payload"] as? Data)
        return try JSONDecoder().decode(Payload.self, from: data)
    }

    func install<Payload: Encodable>(_ payload: Payload, in domain: CloudSyncDomain, at date: Date) throws {
        let record = CKRecord(recordType: domain.recordType, recordID: domain.recordID)
        record["payload"] = try JSONEncoder().encode(payload) as CKRecordValue
        record["schemaVersion"] = 2 as CKRecordValue
        record["updatedAt"] = date as CKRecordValue
        database.records[domain.recordID.recordName] = record
    }

    func installLegacy(_ legacy: LegacyCloudSyncFixture) throws {
        let encoder = JSONEncoder()
        var fields: [String: Any] = [
            "schemaVersion": 1,
            "updatedAt": legacy.updatedAt.timeIntervalSinceReferenceDate
        ]
        for payload in [try encoder.encode(legacy.services), try encoder.encode(legacy.tasks),
                        try encoder.encode(legacy.preferences)] {
            let group = try XCTUnwrap(try JSONSerialization.jsonObject(with: payload) as? [String: Any])
            fields.merge(group) { _, value in value }
        }
        let record = CKRecord(recordType: "NastartSnapshot", recordID: CKRecord.ID(recordName: "primary-workspace"))
        record["payload"] = try JSONSerialization.data(withJSONObject: fields) as CKRecordValue
        record["updatedAt"] = legacy.updatedAt as CKRecordValue
        database.records[record.recordID.recordName] = record
    }
}

@MainActor
private final class CloudSyncTwoDeviceHarness {
    struct Contents: Equatable {
        let services: Data
        let tasks: Data
        let preferences: Data
    }

    let database: MockCloudSyncDatabase
    let a: CloudSyncFixture
    let b: CloudSyncFixture

    init(observesDataStoreChanges: Bool = true) {
        let database = MockCloudSyncDatabase()
        self.database = database
        a = CloudSyncFixture(database: database, observesDataStoreChanges: observesDataStoreChanges)
        b = CloudSyncFixture(database: database, observesDataStoreChanges: observesDataStoreChanges)
    }

    func cleanUp() {
        a.cleanUp()
        b.cleanUp()
    }

    func syncA() async { await a.sync() }
    func syncB() async { await b.sync() }
    func syncBoth() async {
        await syncA()
        await syncB()
    }

    func localContents(of device: CloudSyncFixture) throws -> Contents {
        try Contents(
            services: CloudSyncRecord.encode(device.dataStore.makeCloudSyncServices()),
            tasks: CloudSyncRecord.encode(device.dataStore.makeCloudSyncTasks()),
            preferences: CloudSyncRecord.encode(CloudSyncPreferences.read(from: device.defaults))
        )
    }

    func cloudContents() throws -> Contents {
        func payload(_ domain: CloudSyncDomain) throws -> Data {
            try XCTUnwrap(a.record(domain)[CloudSyncRecord.payloadField] as? Data)
        }
        return try Contents(services: payload(.services), tasks: payload(.tasks), preferences: payload(.preferences))
    }

    func assertContents(of device: CloudSyncFixture, matches expected: Contents,
                        file: StaticString = #filePath, line: UInt = #line) throws {
        let actual = try localContents(of: device)
        XCTAssertEqual(actual.services, expected.services, "Services", file: file, line: line)
        XCTAssertEqual(actual.tasks, expected.tasks, "Tasks", file: file, line: line)
        XCTAssertEqual(actual.preferences, expected.preferences, "Preferences", file: file, line: line)
    }

    func assertState(of device: CloudSyncFixture, status: CloudSyncAvailability = .available, pending: Bool = false,
                     file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(device.store.status, status, file: file, line: line)
        XCTAssertEqual(device.store.hasPendingChanges, pending, file: file, line: line)
    }

    func presentation(for device: CloudSyncFixture) -> SyncSettingsPresentation {
        SyncSettingsPresentation(
            canUseSync: true, isEnabled: device.store.isEnabled, status: device.store.status,
            lastSuccessfulSyncAt: device.store.lastSuccessfulSyncAt, hasPendingChanges: device.store.hasPendingChanges
        )
    }
}

@MainActor
private final class MockCloudSyncDatabase: CloudSyncDatabase {
    var records: [String: CKRecord] = [:]
    var reads: [String] = []
    var writes: [String] = []
    var failingWrites: Set<String> = []
    var beforeStore: ((String) throws -> Void)?
    var afterStore: ((String) -> Void)?

    func fetch(_ id: CKRecord.ID) async throws -> CKRecord? {
        reads.append(id.recordName)
        return records[id.recordName]?.copy() as? CKRecord
    }

    func store(_ record: CKRecord) async throws {
        let name = record.recordID.recordName
        guard !failingWrites.contains(name) else { throw URLError(.notConnectedToInternet) }
        try beforeStore?(name)
        records[name] = record.copy() as? CKRecord
        writes.append(name)
        afterStore?(name)
    }
}

@MainActor
final class DSONEAudioAndPhotoTests: XCTestCase {
    func testNavidromeEstimatedHomeSongCountText() {
        XCTAssertEqual(NavidromeLibraryView.estimatedHomeSongCountText(albums: [], hasMoreAlbums: false), "搜索")

        let a1 = SubsonicAlbum(id: "a1", name: "Album 1", songCount: 10)
        let a2 = SubsonicAlbum(id: "a2", name: "Album 2", songCount: 14)
        let a3 = SubsonicAlbum(id: "a3", name: "Album 3", songCount: nil)
        XCTAssertEqual(NavidromeLibraryView.estimatedHomeSongCountText(albums: [a1, a2, a3], hasMoreAlbums: false), "24")
        XCTAssertEqual(NavidromeLibraryView.estimatedHomeSongCountText(albums: [a1, a2, a3], hasMoreAlbums: true), "24+")
    }

    func testAudioStationStoreHasMoreDefaultsAndDisconnectReset() {
        let store = AudioStationStore()
        for tab in AudioStationTab.allCases {
            XCTAssertFalse(store.hasMore(for: tab))
        }
        store.disconnect()
        XCTAssertTrue(store.albums.isEmpty)
        XCTAssertTrue(store.songs.isEmpty)
        XCTAssertTrue(store.artists.isEmpty)
        XCTAssertTrue(store.playlists.isEmpty)
        XCTAssertTrue(store.folderEntries.isEmpty)
    }

    func testVinylShelfRendersOpaqueCoverOverRecord() throws {
        let view = AudioVinylAlbumShelfCard(title: "Album", subtitle: nil) { Color.clear }
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)
        let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        let center = (66 * image.width + 75) * 4
        XCTAssertGreaterThan(pixels[center], 190, "A transparent cover must show its light backing")
        XCTAssertEqual(pixels[center + 3], 255)
    }

    func testMultiTrackSpecsWrapByPillAtCompactWidth() {
        let tracks = "Mandarin AC3 5.1 / Cantonese AC3 5.1"
        let single = UIHostingController(rootView: MediaEditorialSpecStrip(pills: [tracks]))
        let all = UIHostingController(rootView: MediaEditorialSpecStrip(
            pills: ["1080p HEVC", tracks, "MKV", "5.63 GB", "我的媒体库"]))
        let proposal = CGSize(width: 350, height: 1000)
        let singleHeight = single.sizeThatFits(in: proposal).height
        let allSize = all.sizeThatFits(in: proposal)
        XCTAssertLessThanOrEqual(allSize.width, proposal.width)
        XCTAssertLessThan(singleHeight, 54, "The long track pill should use at most two compact lines")
        XCTAssertGreaterThan(allSize.height, singleHeight, "Wrap whole pills to a new row")
        XCTAssertLessThan(allSize.height, 100, "The specification strip should remain compact")
    }

    func testFileBrowserViewModeToggleAndMediaFilter() {
        XCTAssertEqual(FileBrowserViewMode.list.toggled, .grid)
        XCTAssertEqual(FileBrowserViewMode.grid.toggled, .list)
        XCTAssertEqual(FileBrowserViewMode.list.symbolName, "list.bullet")
        XCTAssertEqual(FileBrowserViewMode.grid.symbolName, "square.grid.2x2")

        let folder = FileItem(id: UUID(), name: "旅行照片", subtitle: "/photos", kind: .folder, sizeText: nil, children: [])
        let image = FileItem(id: UUID(), name: "IMG_001.JPG", subtitle: "2.4 MB", path: "/photos/IMG_001.JPG", kind: .image, sizeText: "2.4 MB", children: [])
        let video = FileItem(id: UUID(), name: "CLIP_002.MOV", subtitle: "42 MB", path: "/photos/CLIP_002.MOV", kind: .video, sizeText: "42 MB", children: [])
        let audio = FileItem(id: UUID(), name: "BGM.FLAC", subtitle: "30 MB", path: "/photos/BGM.FLAC", kind: .audio, sizeText: "30 MB", children: [])
        let doc = FileItem(id: UUID(), name: "notes.txt", subtitle: "4 KB", path: "/photos/notes.txt", kind: .text, sizeText: "4 KB", children: [])

        let items = [folder, image, video, audio, doc]
        XCTAssertEqual(FileBrowserMediaFilter.filtered(items, filter: .all).map(\.name),
                       ["旅行照片", "IMG_001.JPG", "CLIP_002.MOV", "BGM.FLAC", "notes.txt"])
        XCTAssertEqual(FileBrowserMediaFilter.filtered(items, filter: .media).map(\.name),
                       ["IMG_001.JPG", "CLIP_002.MOV"])
        XCTAssertEqual(FileBrowserMediaFilter.filtered(items, filter: .images).map(\.name),
                       ["IMG_001.JPG"])
        XCTAssertEqual(FileBrowserMediaFilter.filtered(items, filter: .videos).map(\.name),
                       ["CLIP_002.MOV"])
    }

    func testFileBrowserReturnResolverPreservesExactAndAdjacentTargets() {
        let folderA = FileItem(id: UUID(), name: "A", subtitle: "/A", path: "/A", kind: .folder, sizeText: nil, children: [])
        let folderB = FileItem(id: UUID(), name: "B", subtitle: "/B", path: "/B", kind: .folder, sizeText: nil, children: [])
        let file1 = FileItem(id: UUID(), name: "1.txt", subtitle: "Text", path: "/1.txt", kind: .text, sizeText: "1 KB", children: [])
        let file2 = FileItem(id: UUID(), name: "2.txt", subtitle: "Text", path: "/2.txt", kind: .text, sizeText: "2 KB", children: [])
        let file3 = FileItem(id: UUID(), name: "3.txt", subtitle: "Text", path: "/3.txt", kind: .text, sizeText: "3 KB", children: [])
        let initial = [folderA, folderB, file1, file2, file3]

        // 1. Refresh changes UUIDs but keeps matching path -> exact item preserved.
        let file2Refreshed = FileItem(id: UUID(), name: "2.txt", subtitle: "Text", path: "/2.txt", kind: .text, sizeText: "4 KB", children: [])
        if case .exact(let matched) = FileBrowserReturnResolver.resolve(
            targetPath: "/2.txt", wasFolder: false, previousItems: initial,
            updatedItems: [folderA, folderB, file1, file2Refreshed, file3]
        ) {
            XCTAssertEqual(matched.id, file2Refreshed.id)
            XCTAssertEqual(matched.sizeText, "4 KB")
        } else {
            XCTFail("Expected exact match when path still exists")
        }

        // 2. Removing middle file falls back to next file in the same group (not folders).
        if case .adjacent(let nextSibling) = FileBrowserReturnResolver.resolve(
            targetPath: "/2.txt", wasFolder: false, previousItems: initial,
            updatedItems: [folderA, folderB, file1, file3]
        ) {
            XCTAssertEqual(nextSibling.path, "/3.txt")
        } else {
            XCTFail("Expected next adjacent file")
        }

        // 3. Removing last file falls back to previous file in the same group.
        if case .adjacent(let prevSibling) = FileBrowserReturnResolver.resolve(
            targetPath: "/3.txt", wasFolder: false, previousItems: initial,
            updatedItems: [folderA, folderB, file1, file2]
        ) {
            XCTAssertEqual(prevSibling.path, "/2.txt")
        } else {
            XCTFail("Expected previous adjacent file")
        }

        // 4. Removing last remaining file falls back to groupRoot even while folders remain.
        if case .groupRoot = FileBrowserReturnResolver.resolve(
            targetPath: "/1.txt", wasFolder: false, previousItems: [folderA, file1],
            updatedItems: [folderA]
        ) {
            // Expected.
        } else {
            XCTFail("Expected groupRoot fallback when no items remain in the file group")
        }

        // 5. Removing target folder falls back to adjacent folder, not files.
        if case .adjacent(let folderFallback) = FileBrowserReturnResolver.resolve(
            targetPath: "/A", wasFolder: true, previousItems: initial,
            updatedItems: [folderB, file1, file2]
        ) {
            XCTAssertEqual(folderFallback.path, "/B")
        } else {
            XCTFail("Expected adjacent folder fallback")
        }
    }

    @MainActor func testLegacyListTopInsetAdjustmentTargets16PointsWithoutOverAdjusting() {
        XCTAssertEqual(
            NastartLegacyListInsetPolicy.contentTopInsetAdjustment(
                nativeFirstRowMinY: 35,
                hasVisibleSectionZeroHeader: false,
                targetSpacing: AppTheme.inlineContentSpacing
            ),
            -19
        )
        XCTAssertEqual(
            NastartLegacyListInsetPolicy.contentTopInsetAdjustment(
                nativeFirstRowMinY: 68,
                nativeFirstHeaderMinY: 0,
                hasVisibleSectionZeroHeader: true,
                targetSpacing: AppTheme.inlineContentSpacing
            ),
            16
        )
        XCTAssertNil(
            NastartLegacyListInsetPolicy.contentTopInsetAdjustment(
                nativeFirstRowMinY: 44,
                nativeFirstHeaderMinY: 16,
                hasVisibleSectionZeroHeader: true,
                targetSpacing: AppTheme.inlineContentSpacing
            )
        )
        XCTAssertNil(
            NastartLegacyListInsetPolicy.contentTopInsetAdjustment(
                nativeFirstRowMinY: 16,
                hasVisibleSectionZeroHeader: false,
                targetSpacing: AppTheme.inlineContentSpacing
            )
        )
    }

    @MainActor func testFirstSectionHeaderMatchesCardFirstTopOriginWithoutInflatedHeight() {
        let appearance = AppearanceStore()
        let entitlement = EntitlementStore()
        func firstSectionLayout(width: CGFloat, @ViewBuilder content: () -> some View) -> (safeTop: CGFloat, headerFrame: CGRect?, firstCellFrame: CGRect?) {
            let root = NavigationStack { content().navigationTitle("Title").navigationBarTitleDisplayMode(.inline) }
                .environmentObject(appearance)
                .environmentObject(entitlement)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 844))
            let vc = UIHostingController(rootView: root)
            window.rootViewController = vc
            window.makeKeyAndVisible()
            for _ in 0..<4 {
                vc.view.setNeedsLayout()
                vc.view.layoutIfNeeded()
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))
            }
            func findCV(in view: UIView) -> UICollectionView? {
                if let cv = view as? UICollectionView { return cv }
                for sub in view.subviews {
                    if let match = findCV(in: sub) { return match }
                }
                return nil
            }
            guard let cv = findCV(in: vc.view) else { return (0, nil, nil) }
            let header = cv.layoutAttributesForSupplementaryElement(
                ofKind: UICollectionView.elementKindSectionHeader,
                at: IndexPath(item: 0, section: 0)
            )?.frame
            let cell = cv.layoutAttributesForItem(at: IndexPath(item: 0, section: 0))?.frame
            return (cv.safeAreaInsets.top, header, cell)
        }

        for width in [CGFloat(390), CGFloat(1180)] {
            let headerFirst = firstSectionLayout(width: width) {
                List {
                    Section {
                        NastartIconRowLabel("资源概览", symbol: "chart.line.uptrend.xyaxis")
                    } header: {
                        NastartSectionHeader40(title: "资源", isFirstSection: true)
                    }.nastartListSection()
                }.nastartInlineStackedPageList()
            }
            let cardFirst = firstSectionLayout(width: width) {
                Form {
                    Section {
                        NastartIconRowLabel("外观", symbol: "paintpalette")
                    }.nastartListSection()
                }.nastartInlineStackedPageList()
            }
            let headerFrame = try? XCTUnwrap(headerFirst.headerFrame)
            let cellFrame = try? XCTUnwrap(cardFirst.firstCellFrame)
            XCTAssertNotNil(headerFrame)
            XCTAssertNotNil(cellFrame)
            if let headerFrame, let cellFrame {
                XCTAssertEqual(headerFrame.minY, AppTheme.inlineContentSpacing, accuracy: 2.0)
                XCTAssertEqual(headerFrame.minY, cellFrame.minY, accuracy: 2.0)
                XCTAssertLessThanOrEqual(headerFrame.height, 34.0)
            }
        }

        XCTAssertEqual(NastartSectionHeader40.glyphTopOffset(isFirstSection: true, accessibilitySize: false), -2.5)
        XCTAssertEqual(NastartSectionHeader40.glyphTopOffset(isFirstSection: true, accessibilitySize: true), 0)
        XCTAssertEqual(NastartSectionHeader40.glyphTopOffset(isFirstSection: false, accessibilitySize: false), 0)

        let ax5 = firstSectionLayout(width: 390) {
            List {
                Section {
                    NastartIconRowLabel("资源概览", symbol: "chart.line.uptrend.xyaxis")
                } header: {
                    NastartSectionHeader40(title: "资源", isFirstSection: true)
                }.nastartListSection()
            }
            .nastartInlineStackedPageList()
            .environment(\.dynamicTypeSize, .accessibility5)
        }
        if let ax5Header = ax5.headerFrame {
            XCTAssertGreaterThan(ax5Header.height, 40.0, "AX5 first section header must grow with Dynamic Type")
        } else {
            XCTFail("Expected AX5 header frame")
        }
    }
}

final class VisualConsistencyGuardTests: XCTestCase {
    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // NastartTests
            .deletingLastPathComponent() // Nastart
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
    }

    private static var sourceDirectories: [URL] {
        [
            repoRoot.appendingPathComponent("ios/Nastart/Nastart"),
            repoRoot.appendingPathComponent("ios/Nastart/Packages/NetworkMedia/Sources"),
            repoRoot.appendingPathComponent("tvos/NastartTV/Sources"),
        ]
    }

    private func allSwiftSourceFiles() -> [URL] {
        let fm = FileManager.default
        var files: [URL] = []
        for dir in Self.sourceDirectories {
            guard let enumerator = fm.enumerator(at: dir, includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in enumerator where url.pathExtension == "swift" {
                files.append(url)
            }
        }
        return files.sorted { $0.path < $1.path }
    }

    func testStandaloneSystemImagesDoNotUseTextOnlyAccentInk() throws {
        let files = allSwiftSourceFiles()
        XCTAssertFalse(files.isEmpty, "Expected Swift source files under repo root")
        var violations: [String] = []
        for file in files {
            let content = try String(contentsOf: file, encoding: .utf8)
            let lines = content.components(separatedBy: .newlines)
            for (index, line) in lines.enumerated() {
                guard line.contains("AppTheme.accentText") || line.contains("MediaReadableInk.accent") else { continue }
                let start = max(0, index - 4)
                let window = lines[start...index].joined(separator: "\n")
                let nearStart = max(0, index - 2)
                let nearWindow = lines[nearStart...index].joined(separator: "\n")
                if window.contains("Image(systemName:") && !nearWindow.contains("Text(") && !nearWindow.contains("Label(") {
                    let rel = file.path.replacingOccurrences(of: Self.repoRoot.path + "/", with: "")
                    violations.append("\(rel):\(index + 1): \(line.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
        XCTAssertTrue(
            violations.isEmpty,
            "Standalone Image(systemName:) must use accent color instead of text-only accentText/MediaReadableInk.accent:\n"
                + violations.joined(separator: "\n")
        )
    }

    func testMenusDoNotMixIconfulAndIconlessButtonsInSameMenu() throws {
        let files = allSwiftSourceFiles()
        XCTAssertFalse(files.isEmpty, "Expected Swift source files under repo root")
        let menuRegex = try NSRegularExpression(pattern: #"\b(?:Menu|MediaLibraryMenu)\s*\{"#)
        let iconRegex = try NSRegularExpression(pattern: #"Label\s*\([^)]*systemImage:|Button\s*\([^)]*systemImage:|Image\s*\(\s*systemName:"#)
        let plainButtonRegex = try NSRegularExpression(pattern: #"Button\s*\(\s*(?:LocalizedStringKey\()?"[^"]+"[^)]*\)\s*\{"#)
        let textLabelButtonRegex = try NSRegularExpression(pattern: #"Button\s*(?:\([^)]*\))?\s*\{[^{}]*\}\s*label:\s*\{\s*Text\("#)

        var violations: [String] = []
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let nsText = text as NSString
            let matches = menuRegex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
            for match in matches {
                let openBrace = match.range.location + match.range.length - 1
                var depth = 0
                var closeBrace = openBrace
                for idx in openBrace..<nsText.length {
                    let ch = nsText.character(at: idx)
                    if ch == 123 { depth += 1 } // '{'
                    else if ch == 125 { // '}'
                        depth -= 1
                        if depth == 0 {
                            closeBrace = idx
                            break
                        }
                    }
                }
                guard closeBrace > openBrace else { continue }
                let blockRange = NSRange(location: openBrace, length: closeBrace - openBrace + 1)
                let block = nsText.substring(with: blockRange)
                let blockNS = block as NSString
                let fullBlock = NSRange(location: 0, length: blockNS.length)
                guard iconRegex.firstMatch(in: block, range: fullBlock) != nil else { continue }

                var iconless: [String] = []
                for bm in plainButtonRegex.matches(in: block, range: fullBlock) {
                    let snippet = blockNS.substring(with: bm.range)
                    if !snippet.contains("systemImage:") {
                        iconless.append(snippet.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                }
                for bm in textLabelButtonRegex.matches(in: block, range: fullBlock) {
                    iconless.append(blockNS.substring(with: bm.range).trimmingCharacters(in: .whitespacesAndNewlines))
                }
                if !iconless.isEmpty {
                    let prefix = nsText.substring(to: match.range.location)
                    let lineNo = prefix.components(separatedBy: .newlines).count
                    let rel = file.path.replacingOccurrences(of: Self.repoRoot.path + "/", with: "")
                    violations.append("\(rel):\(lineNo) mixes iconful & iconless items: \(iconless.prefix(3).joined(separator: "; "))")
                }
            }
        }
        XCTAssertTrue(
            violations.isEmpty,
            "Menus must not mix iconful and iconless action/sort buttons:\n" + violations.joined(separator: "\n")
        )
    }
}

#if os(iOS)
@MainActor
final class MediaCinemaDetailAppearanceBridgeTests: XCTestCase {
    private final class StubTransitionContext: NSObject, UIViewControllerTransitionCoordinatorContext {
        let isAnimated = true
        let presentationStyle: UIModalPresentationStyle = .none
        let initiallyInteractive: Bool
        let isInterruptible = true
        var isInteractive: Bool
        var isCancelled: Bool
        let transitionDuration: TimeInterval = 0.25
        let percentComplete: CGFloat = 0.5
        let completionVelocity: CGFloat = 1
        let completionCurve: UIView.AnimationCurve = .easeInOut
        let containerView = UIView()
        let targetTransform: CGAffineTransform = .identity

        init(isInteractive: Bool, isCancelled: Bool = false) {
            self.initiallyInteractive = isInteractive
            self.isInteractive = isInteractive
            self.isCancelled = isCancelled
        }

        func viewController(forKey key: UITransitionContextViewControllerKey) -> UIViewController? { nil }
        func view(forKey key: UITransitionContextViewKey) -> UIView? { nil }
    }

    private final class StubTransitionCoordinator: NSObject, UIViewControllerTransitionCoordinator {
        private let context: StubTransitionContext
        private var completions: [(UIViewControllerTransitionCoordinatorContext) -> Void] = []

        init(isInteractive: Bool) {
            self.context = StubTransitionContext(isInteractive: isInteractive)
        }

        var isAnimated: Bool { context.isAnimated }
        var presentationStyle: UIModalPresentationStyle { context.presentationStyle }
        var initiallyInteractive: Bool { context.initiallyInteractive }
        var isInterruptible: Bool { context.isInterruptible }
        var isInteractive: Bool { context.isInteractive }
        var isCancelled: Bool { context.isCancelled }
        var transitionDuration: TimeInterval { context.transitionDuration }
        var percentComplete: CGFloat { context.percentComplete }
        var completionVelocity: CGFloat { context.completionVelocity }
        var completionCurve: UIView.AnimationCurve { context.completionCurve }
        var containerView: UIView { context.containerView }
        var targetTransform: CGAffineTransform { context.targetTransform }
        func viewController(forKey key: UITransitionContextViewControllerKey) -> UIViewController? { nil }
        func view(forKey key: UITransitionContextViewKey) -> UIView? { nil }

        func animate(
            alongsideTransition animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
            completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?
        ) -> Bool {
            if let completion { completions.append(completion) }
            return true
        }

        func animateAlongsideTransition(
            in view: UIView?,
            animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
            completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?
        ) -> Bool {
            if let completion { completions.append(completion) }
            return true
        }

        func notifyWhenInteractionEnds(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
        func notifyWhenInteractionChanges(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}

        func finish(cancelled: Bool) {
            context.isCancelled = cancelled
            context.isInteractive = false
            let pending = completions
            completions.removeAll()
            for block in pending {
                block(context)
            }
        }
    }

    private final class StubDetailHostController: UIViewController {
        var stubMovingFromParent = false
        var stubTransitionCoordinator: UIViewControllerTransitionCoordinator?

        override var isMovingFromParent: Bool { stubMovingFromParent }
        override var transitionCoordinator: UIViewControllerTransitionCoordinator? { stubTransitionCoordinator }
    }

    private func makeMountedNavigationStack() -> (
        window: UIWindow,
        nav: UINavigationController,
        host: StubDetailHostController,
        helper: MediaCinemaDetailAppearanceBridge.HelperController,
        coordinator: MediaCinemaDetailAppearanceBridge.Coordinator
    ) {
        let root = UIViewController()
        let nav = UINavigationController(rootViewController: root)
        nav.view.tintColor = .systemBrown
        nav.navigationBar.tintColor = .systemBrown

        let host = StubDetailHostController()
        nav.pushViewController(host, animated: false)

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = nav
        window.makeKeyAndVisible()
        nav.view.layoutIfNeeded()
        host.loadViewIfNeeded()

        let coordinator = MediaCinemaDetailAppearanceBridge.Coordinator()
        let helper = MediaCinemaDetailAppearanceBridge.HelperController()
        helper.coordinator = coordinator
        host.addChild(helper)
        host.view.addSubview(helper.view)
        helper.didMove(toParent: host)
        helper.viewWillAppear(false)
        helper.viewDidAppear(false)
        return (window, nav, host, helper, coordinator)
    }

    private func backButtonForegroundColor(of item: UINavigationItem) -> UIColor? {
        item.standardAppearance?.backButtonAppearance.normal.titleTextAttributes[.foregroundColor] as? UIColor
    }

    private func tearDownStack(
        window: UIWindow,
        helper: MediaCinemaDetailAppearanceBridge.HelperController
    ) {
        helper.willMove(toParent: nil)
        helper.view.removeFromSuperview()
        helper.removeFromParent()
        window.rootViewController = nil
        window.isHidden = true
    }

    func testForegroundAndTintResetRecoverPureWhiteBackButton() {
        let (window, nav, host, helper, coordinator) = makeMountedNavigationStack()
        defer {
            withExtendedLifetime(coordinator) {
                tearDownStack(window: window, helper: helper)
            }
        }

        XCTAssertEqual(nav.view.tintColor, .white)
        XCTAssertEqual(nav.navigationBar.tintColor, .white)
        XCTAssertEqual(host.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(backButtonForegroundColor(of: host.navigationItem), .white)
        XCTAssertFalse(nav.navigationBar.isHidden)

        // 1. Simulate foreground resume resetting navigation tint to warm accent.
        nav.view.tintColor = .systemBrown
        nav.navigationBar.tintColor = .systemBrown
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))

        XCTAssertEqual(nav.view.tintColor, .white)
        XCTAssertEqual(nav.navigationBar.tintColor, .white)
        XCTAssertEqual(backButtonForegroundColor(of: host.navigationItem), .white)
        XCTAssertFalse(nav.navigationBar.isHidden)

        // 2. Simulate fullScreenCover player dismissal triggering viewDidAppear after tint reset.
        nav.view.tintColor = .systemBrown
        nav.navigationBar.tintColor = .systemBrown
        helper.viewDidAppear(false)

        XCTAssertEqual(nav.view.tintColor, .white)
        XCTAssertEqual(nav.navigationBar.tintColor, .white)
        XCTAssertEqual(backButtonForegroundColor(of: host.navigationItem), .white)
        XCTAssertFalse(nav.navigationBar.isHidden)
    }

    func testInteractiveEdgePopCancelledPreservesWhiteChromeAndNeverHidesBar() {
        let (window, nav, host, helper, coordinator) = makeMountedNavigationStack()
        defer {
            withExtendedLifetime(coordinator) {
                tearDownStack(window: window, helper: helper)
            }
        }

        let tc = StubTransitionCoordinator(isInteractive: true)
        host.stubMovingFromParent = true
        host.stubTransitionCoordinator = tc

        // Mid-interactive pop: must NOT synchronously restore brown tint or drop dark appearance.
        helper.viewWillDisappear(true)
        XCTAssertEqual(nav.navigationBar.tintColor, .white)
        XCTAssertEqual(backButtonForegroundColor(of: host.navigationItem), .white)
        XCTAssertFalse(nav.navigationBar.isHidden)

        // Calling applyDarkChrome while a transition is in flight must skip mutation safely.
        let appearanceBefore = host.navigationItem.standardAppearance
        coordinator.applyDarkChrome(from: helper)
        XCTAssertTrue(host.navigationItem.standardAppearance === appearanceBefore)

        // User cancels the edge-swipe pop.
        host.stubMovingFromParent = false
        host.stubTransitionCoordinator = nil
        tc.finish(cancelled: true)

        XCTAssertEqual(nav.view.tintColor, .white)
        XCTAssertEqual(nav.navigationBar.tintColor, .white)
        XCTAssertEqual(host.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(backButtonForegroundColor(of: host.navigationItem), .white)
        XCTAssertFalse(nav.navigationBar.isHidden)
    }

    func testInteractiveEdgePopCompletedRestoresOriginalChrome() {
        let (window, nav, host, helper, coordinator) = makeMountedNavigationStack()
        defer {
            withExtendedLifetime(coordinator) {
                tearDownStack(window: window, helper: helper)
            }
        }

        let tc = StubTransitionCoordinator(isInteractive: true)
        host.stubMovingFromParent = true
        host.stubTransitionCoordinator = tc

        helper.viewWillDisappear(true)
        XCTAssertEqual(nav.navigationBar.tintColor, .white, "Restoration must wait until interactive pop completes")

        host.stubTransitionCoordinator = nil
        tc.finish(cancelled: false)

        XCTAssertEqual(nav.view.tintColor, .systemBrown)
        XCTAssertEqual(nav.navigationBar.tintColor, .systemBrown)
        XCTAssertNil(host.navigationItem.standardAppearance)
        XCTAssertNil(host.navigationItem.scrollEdgeAppearance)
        XCTAssertNil(host.navigationItem.compactAppearance)
    }

    func testNonInteractivePopAndViewDidDisappearFallbackAreIdempotent() {
        let (window, nav, host, helper, coordinator) = makeMountedNavigationStack()
        defer {
            withExtendedLifetime(coordinator) {
                tearDownStack(window: window, helper: helper)
            }
        }

        host.stubMovingFromParent = true
        host.stubTransitionCoordinator = nil

        helper.viewWillDisappear(true)
        XCTAssertEqual(nav.view.tintColor, .systemBrown)
        XCTAssertEqual(nav.navigationBar.tintColor, .systemBrown)
        XCTAssertNil(host.navigationItem.standardAppearance)

        // viewDidDisappear fallback must remain safely idempotent after restore.
        helper.viewDidDisappear(true)
        XCTAssertEqual(nav.view.tintColor, .systemBrown)
        XCTAssertEqual(nav.navigationBar.tintColor, .systemBrown)
    }
}
#endif
