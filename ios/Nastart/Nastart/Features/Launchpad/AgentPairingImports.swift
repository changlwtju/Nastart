import Foundation

struct AgentPairingQR: Decodable {
    let v: Int
    let address: String
    let code: String

    static func parse(_ text: String) -> AgentPairingQR? {
        guard text.utf8.count <= 1024,
              let value = try? JSONDecoder().decode(Self.self, from: Data(text.utf8)),
              value.v == 1,
              value.code.utf8.count == 6,
              value.code.utf8.allSatisfy({ (48...57).contains($0) }),
              let url = URLComponents(string: value.address),
              url.scheme == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.path.isEmpty || url.path == "/",
              url.port.map({ (1...65_535).contains($0) }) ?? true,
              url.url != nil,
              value.address.utf8.allSatisfy({ (33...126).contains($0) && $0 != 37 && $0 != 92 })
        else { return nil }
        return value
    }
}

#if os(iOS)
import AVFoundation
import Combine
import Darwin
import SwiftUI
import VisionKit

struct DiscoveredAgent: Identifiable, Equatable {
    let name: String
    let address: String
    let version: String?

    var id: String { address }
}

final class AgentLANDiscovery: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    @Published private(set) var agents: [DiscoveredAgent] = []
    @Published private(set) var isSearching = false
    @Published private(set) var messageKey: String?

    private var browser: NetServiceBrowser?
    private var pending: [ObjectIdentifier: NetService] = [:]
    private var resolved: [String: DiscoveredAgent] = [:]
    private var searchTimeout: Task<Void, Never>?

    func start() {
        stop()
        agents = []
        resolved = [:]
        messageKey = nil
        isSearching = true
        let browser = NetServiceBrowser()
        browser.delegate = self
        self.browser = browser
        browser.searchForServices(ofType: "_nastart-agent._tcp.", inDomain: "local.")
        searchTimeout = Task { @MainActor [weak self, weak browser] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard let self, let browser, !Task.isCancelled, self.browser === browser else { return }
            self.isSearching = false
            self.updateResults()
        }
    }

    func stop() {
        searchTimeout?.cancel()
        searchTimeout = nil
        browser?.delegate = nil
        browser?.stop()
        browser = nil
        let services = pending.values
        pending.removeAll()
        for service in services {
            service.delegate = nil
            service.stop()
        }
        isSearching = false
    }

    private func updateResults() {
        let sorted = resolved.values.sorted {
            $0.name == $1.name ? $0.address < $1.address : $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        var seen = Set<String>()
        agents = sorted.filter { seen.insert($0.address).inserted }
        messageKey = agents.isEmpty && !isSearching ? "agent.discovery.empty" : nil
    }

    private func identity(_ service: NetService) -> String { service.name.lowercased() }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        guard self.browser === browser else { return }
        pending[ObjectIdentifier(service)] = service
        service.delegate = self
        service.resolve(withTimeout: 5)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        guard self.browser === browser else { return }
        let key = identity(service)
        let removed = pending.filter { identity($0.value) == key }
        for (identifier, candidate) in removed {
            pending.removeValue(forKey: identifier)
            candidate.delegate = nil
            candidate.stop()
        }
        resolved.removeValue(forKey: key)
        updateResults()
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        guard self.browser === browser else { return }
        stop()
        messageKey = "agent.discovery.unavailable"
    }

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard pending.removeValue(forKey: ObjectIdentifier(sender)) != nil else { return }
        defer {
            sender.delegate = nil
            sender.stop()
        }
        guard (1...65_535).contains(sender.port),
              let address = sender.addresses?.lazy.compactMap(Self.lanIPv4).first
        else { return }
        let fields = sender.txtRecordData().map(NetService.dictionary(fromTXTRecord:)) ?? [:]
        let version = fields["version"].flatMap { String(data: $0, encoding: .utf8) }
        resolved[identity(sender)] = DiscoveredAgent(name: sender.name,
                                                     address: "https://\(address):\(sender.port)", version: version)
        updateResults()
    }

    private static func lanIPv4(_ data: Data) -> String? {
        var socketAddress = sockaddr_in()
        let size = MemoryLayout<sockaddr_in>.size
        guard data.count >= size else { return nil }
        _ = withUnsafeMutableBytes(of: &socketAddress) { data.copyBytes(to: $0, count: size) }
        guard socketAddress.sin_family == sa_family_t(AF_INET) else { return nil }
        var bytes = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        guard inet_ntop(AF_INET, &socketAddress.sin_addr, &bytes, socklen_t(INET_ADDRSTRLEN)) != nil else { return nil }
        let address = String(cString: bytes)
        return !address.hasPrefix("127.") && NetworkHostClassifier.isPrivate(address) ? address : nil
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        pending.removeValue(forKey: ObjectIdentifier(sender))
        sender.delegate = nil
        sender.stop()
    }
}

struct AgentQRScanner: UIViewControllerRepresentable {
    let onResult: (String?) -> Void

    @MainActor
    static func availabilityError() async -> String? {
        guard DataScannerViewController.isSupported else { return "agent.scan.unavailable" }
        let authorized: Bool
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: authorized = true
        case .notDetermined: authorized = await AVCaptureDevice.requestAccess(for: .video)
        default: authorized = false
        }
        guard authorized else { return "agent.scan.permission" }
        return DataScannerViewController.isAvailable ? nil : "agent.scan.unavailable"
    }

    func makeCoordinator() -> Coordinator { Coordinator(onResult: onResult) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])])
        controller.delegate = context.coordinator
        let coordinator = context.coordinator
        DispatchQueue.main.async { [weak controller, weak coordinator] in
            guard let controller, let coordinator, !coordinator.finished else { return }
            do {
                try controller.startScanning()
            } catch {
                coordinator.finish(controller, value: nil)
            }
        }
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        coordinator.finished = true
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onResult: (String?) -> Void
        var finished = false

        init(onResult: @escaping (String?) -> Void) { self.onResult = onResult }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for case .barcode(let barcode) in addedItems {
                finish(dataScanner, value: barcode.payloadStringValue)
                return
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            finish(dataScanner, value: nil)
        }

        func finish(_ controller: DataScannerViewController, value: String?) {
            guard !finished else { return }
            finished = true
            controller.stopScanning()
            onResult(value)
        }
    }
}
#endif
