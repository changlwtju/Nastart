import Foundation

/// The common MediaBrowser REST transport. The caller owns its product's
/// credentials and selects a flavor independently of the endpoint spelling.
struct MediaBrowserClient: Sendable {
    enum Flavor: Sendable {
        case emby, jellyfin
    }

    typealias Transport = @Sendable (URLRequest, Int) async throws -> PublicMediaServiceResponse

    let endpoint: URL
    let flavor: Flavor
    let transport: Transport

    init(endpoint: URL, flavor: Flavor, transport: @escaping Transport) throws {
        _ = try MediaServiceEndpoint(endpoint)
        self.endpoint = endpoint
        self.flavor = flavor
        self.transport = transport
    }

    static func transport(certificate: Data?, deadline: TimeInterval) -> Transport {
        { request, limit in
            let operation = MediaServiceReadRequest(request, certificate: certificate, limit: limit, deadline: deadline)
            return try await withTaskCancellationHandler {
                try await operation.run()
            } onCancel: {
                operation.cancel()
            }
        }
    }

    static func identifier(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 128 && value.unicodeScalars.allSatisfy {
            $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_")
        }
    }

    func url(_ path: [String], query: [URLQueryItem] = []) -> URL {
        var parts = URLComponents(url: path.reduce(endpoint) { $0.appendingPathComponent($1) }, resolvingAgainstBaseURL: false)!
        parts.queryItems = query.isEmpty ? nil : query
        return parts.url!
    }

    func request(_ path: [String], query: [URLQueryItem] = [], token: String? = nil,
                 deviceID: String? = nil, userID: String? = nil, version: String = "0.1") -> URLRequest {
        var request = URLRequest(url: url(path, query: query))
        request.httpMethod = "GET"
        request.timeoutInterval = 6
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "X-Emby-Token")
        if let deviceID {
            let scheme = flavor == .emby ? "Emby" : "MediaBrowser"
            let identity = userID.map { "UserId=\"\($0)\", " } ?? ""
            request.setValue(scheme + " " + identity
                + "Client=\"Nastart\", Device=\"Apple\", DeviceId=\"\(deviceID)\", Version=\"\(version)\"",
                forHTTPHeaderField: "X-Emby-Authorization")
        }
        return request
    }

    func send(_ request: URLRequest, limit: Int) async throws -> PublicMediaServiceResponse {
        try Task.checkCancellation()
        let response = try await transport(request, limit)
        try Task.checkCancellation()
        guard response.data.count <= limit else { throw NetworkMediaError.responseTooLarge }
        return response
    }
}
