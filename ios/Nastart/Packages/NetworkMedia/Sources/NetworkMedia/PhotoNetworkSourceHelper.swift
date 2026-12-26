import Foundation

public enum NetworkPhotoProtocol: String, Codable, Hashable, Sendable {
    case smb
    case webdav
}

public struct NetworkPhotoConnectionSummary: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let address: String
    public let protocolKind: NetworkPhotoProtocol

    public init(id: UUID, name: String, address: String, protocolKind: NetworkPhotoProtocol) {
        self.id = id
        self.name = name
        self.address = address
        self.protocolKind = protocolKind
    }
}

public enum NetworkPhotoBridge {
    private struct ResolvedEndpoint {
        let scope: WebDAVScope
        let credential: WebDAVCredential?
    }

    public static func savedConnections() async -> [NetworkPhotoConnectionSummary] {
        let connections = (try? await NetworkLibraryStore.shared.connections()) ?? []
        var summaries: [NetworkPhotoConnectionSummary] = []
        var seenIDs = Set<UUID>()

        for connection in connections {
            guard let scope = try? WebDAVScope(storageAddress: connection.address) else { continue }
            seenIDs.insert(connection.id)
            summaries.append(
                NetworkPhotoConnectionSummary(
                    id: connection.id,
                    name: connection.name,
                    address: connection.address,
                    protocolKind: scope.isSMB ? .smb : .webdav
                )
            )
        }

        // Also surface legacy standalone SMB/WebDAV libraries that were not migrated to a connection record.
        let libraries = (try? await NetworkLibraryStore.shared.libraries()) ?? []
        for library in libraries where library.fileStationAccount == nil && library.connectionID == nil {
            guard seenIDs.insert(library.id).inserted,
                  let scope = try? WebDAVScope(storageAddress: library.address) else { continue }
            summaries.append(
                NetworkPhotoConnectionSummary(
                    id: library.id,
                    name: library.name,
                    address: library.address,
                    protocolKind: scope.isSMB ? .smb : .webdav
                )
            )
        }

        return summaries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public static func listDirectory(connectionID: UUID, path: String) async throws -> [RemoteMediaEntry] {
        let resolved = try await resolveEndpoint(connectionID: connectionID)
        let davPath = try makeDAVPath(path)
        if resolved.scope.isSMB {
            let source = try SMBLibrarySource(scope: resolved.scope, credential: resolved.credential)
            return try await source.list(davPath)
        } else {
            let client = WebDAVClient(scope: resolved.scope, credential: resolved.credential)
            return try await client.list(davPath)
        }
    }

    public static func readImageData(
        connectionID: UUID,
        path: String,
        maxBytes: Int = 24 * 1024 * 1024
    ) async throws -> Data {
        try Task.checkCancellation()
        let resolved = try await resolveEndpoint(connectionID: connectionID)
        let davPath = try makeDAVPath(path)

        if resolved.scope.isSMB {
            let source = try SMBLibrarySource(scope: resolved.scope, credential: resolved.credential)
            return try await source.readImage(davPath, maximum: maxBytes)
        } else {
            let url = resolved.scope.fileURL(davPath)
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 30
            request.setValue("image/*, */*;q=0.5", forHTTPHeaderField: "Accept")
            let anchor = DAVCertificateAnchor(url)
            let operation = DAVRequestOperation(
                request: request,
                credential: resolved.credential,
                limit: maxBytes,
                status: 200,
                certificateAnchor: anchor, authenticationPath: .scan
            )
            return try await withTaskCancellationHandler(
                operation: { try await operation.run() },
                onCancel: { operation.cancel() }
            )
        }
    }

    private static func resolveEndpoint(connectionID: UUID) async throws -> ResolvedEndpoint {
        let connections = (try? await NetworkLibraryStore.shared.connections()) ?? []
        if let connection = connections.first(where: { $0.id == connectionID }) {
            let scope = try WebDAVScope(storageAddress: connection.address)
            #if os(iOS) || os(tvOS)
            let credential = try? NetworkCredentialVault.load(connection)
            #else
            let credential: WebDAVCredential? = nil
            #endif
            return ResolvedEndpoint(scope: scope, credential: credential)
        }

        let libraries = (try? await NetworkLibraryStore.shared.libraries()) ?? []
        if let library = libraries.first(where: { $0.id == connectionID && $0.fileStationAccount == nil }) {
            let scope = try WebDAVScope(storageAddress: library.address)
            #if os(iOS) || os(tvOS)
            let credential = try? NetworkCredentialVault.load(library)
            #else
            let credential: WebDAVCredential? = nil
            #endif
            return ResolvedEndpoint(scope: scope, credential: credential)
        }

        throw NetworkMediaError.localStore
    }

    private static func makeDAVPath(_ rawPath: String) throws -> DAVPath {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "/" {
            return try DAVPath()
        }
        return try DAVPath(trimmed)
    }
}
