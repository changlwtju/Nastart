import Foundation
import NetworkMedia
import Security
import CryptoKit

/// The TV has its own login. No credentials are copied from another device.
enum TVAccountVault {
    private static let service = "com.changliwen.nastart.tv.account"
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service, kSecAttrAccount as String: "current"]
    }
    static func load<T: Decodable>(_ type: T.Type = TVAccount.self, nas: Bool = false) -> T? {
        load(type, slot: nas ? "nas" : "current")
    }
    private static func load<T: Decodable>(_ type: T.Type, slot: String) -> T? {
        var request = query
        request[kSecAttrAccount as String] = slot
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    static func save<T: Encodable>(_ account: T, nas: Bool = false) throws {
        try save(account, slot: nas ? "nas" : "current")
    }
    private static func save<T: Encodable>(_ account: T, slot: String) throws {
        var query = query
        query[kSecAttrAccount as String] = slot
        let data = try JSONEncoder().encode(account)
        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var request = query
            request[kSecValueData as String] = data
            request[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let added = SecItemAdd(request as CFDictionary, nil)
            guard added == errSecSuccess else { throw TVClientError.keychain(added) }
        } else if status != errSecSuccess { throw TVClientError.keychain(status) }
    }
    static func clear(nas: Bool = false) throws {
        try clear(slot: nas ? "nas" : "current")
    }
    private static func clear(slot: String) throws {
        var query = query
        query[kSecAttrAccount as String] = slot
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw TVClientError.keychain(status) }
    }

    private static func passwordSlot(for account: TVAccount) -> String {
        let identity = Data((account.server.absoluteString + "\n" + account.userID).utf8)
        return "jellyfin.password." + SHA256.hash(data: identity).map { String(format: "%02x", $0) }.joined()
    }

    static func savePassword(_ password: String, for account: TVAccount) throws {
        try save(password, slot: passwordSlot(for: account))
    }
    static func password(for account: TVAccount) -> String? {
        load(String.self, slot: passwordSlot(for: account))
    }
    static func clearPassword(for account: TVAccount) throws {
        try clear(slot: passwordSlot(for: account))
    }

    private static let subsonicPrefix = "subsonic.session."

    private static func subsonicSlot(for endpoint: URL) -> String {
        let canonical = ((try? MediaServiceEndpoint(endpoint))?.url ?? endpoint).absoluteString
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
        return subsonicPrefix + SHA256.hash(data: Data(canonical.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func saveSubsonicSession(_ session: SubsonicSession) throws {
        try save(session, slot: subsonicSlot(for: session.endpoint))
    }

    static func loadSubsonicSession(endpoint: URL) -> SubsonicSession? {
        guard let session = load(SubsonicSession.self, slot: subsonicSlot(for: endpoint)),
              !session.username.isEmpty, !session.password.isEmpty,
              MediaServiceEndpoint.matches(session.endpoint, endpoint) else {
            return nil
        }
        return session
    }

    static func hasSubsonicSession(endpoint: URL) -> Bool {
        loadSubsonicSession(endpoint: endpoint) != nil
    }

    static func savedSubsonicEndpoints() -> [URL] {
        savedEndpoints(prefix: subsonicPrefix) { slot in
            guard let saved = load(SubsonicSession.self, slot: slot), slot == subsonicSlot(for: saved.endpoint),
                  !saved.username.isEmpty, !saved.password.isEmpty else { return nil }
            return saved.endpoint
        }
    }

    private static func savedEndpoints(prefix: String, endpointForSlot: (String) -> URL?) -> [URL] {
        var request = query
        request.removeValue(forKey: kSecAttrAccount as String)
        request[kSecReturnAttributes as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitAll
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let attributes = result as? [[String: Any]] else { return [] }
        let endpoints = attributes.compactMap { item -> MediaServiceEndpoint? in
            guard let slot = item[kSecAttrAccount as String] as? String, slot.hasPrefix(prefix),
                  let endpoint = endpointForSlot(slot) else { return nil }
            return try? MediaServiceEndpoint(endpoint)
        }
        return Set(endpoints).map(\.url).sorted { $0.absoluteString < $1.absoluteString }
    }

    static func clearSubsonicSession(endpoint: URL) throws {
        try clear(slot: subsonicSlot(for: endpoint))
    }

    @MainActor
    static func plexClientIdentifier() -> String {
        if let existing = load(String.self, slot: "plex.client-id"), !existing.isEmpty {
            return existing
        }
        let generated = "nastart-tvos-" + UUID().uuidString.lowercased()
        try? save(generated, slot: "plex.client-id")
        return generated
    }

    static func savePlexAccountSession(_ session: PlexAccountSession) throws {
        try save(session, slot: "plex.tv.account")
    }

    static func loadPlexAccountSession() -> PlexAccountSession? {
        load(PlexAccountSession.self, slot: "plex.tv.account")
    }

    static func clearPlexAccountSession() throws {
        try clear(slot: "plex.tv.account")
    }

    private static let plexServerPrefix = "plex.server."

    private static func plexServerSlot(for endpoint: URL) -> String {
        let canonical = ((try? MediaServiceEndpoint(endpoint))?.url ?? endpoint).absoluteString
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
        return plexServerPrefix + SHA256.hash(data: Data(canonical.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func savePlexServerSession(_ session: PlexServerSession) throws {
        try save(session, slot: plexServerSlot(for: session.endpoint))
    }

    static func loadPlexServerSession(endpoint: URL) -> PlexServerSession? {
        guard let session = load(PlexServerSession.self, slot: plexServerSlot(for: endpoint)),
              MediaServiceEndpoint.matches(session.endpoint, endpoint) else {
            return nil
        }
        return session
    }

    static func hasPlexServerSession(endpoint: URL) -> Bool {
        loadPlexServerSession(endpoint: endpoint) != nil
    }

    static func savedPlexEndpoints() -> [URL] {
        savedEndpoints(prefix: plexServerPrefix) { slot in
            guard let session = load(PlexServerSession.self, slot: slot),
                  slot == plexServerSlot(for: session.endpoint), !session.token.isEmpty else { return nil }
            return session.endpoint
        }
    }

    static func clearPlexServerSession(endpoint: URL) throws {
        try clear(slot: plexServerSlot(for: endpoint))
    }

    @MainActor
    static func embyDeviceIdentifier() -> String {
        if let existing = load(String.self, slot: "emby.device-id"), !existing.isEmpty {
            return existing
        }
        let generated = "nastart-tvos-emby-" + UUID().uuidString.lowercased()
        try? save(generated, slot: "emby.device-id")
        return generated
    }

    private static let embyPrefix = "emby.session."

    static func embySlot(for endpoint: URL) -> String {
        let canonical = ((try? MediaServiceEndpoint(endpoint))?.url ?? endpoint).absoluteString
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
        return embyPrefix + SHA256.hash(data: Data(canonical.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func saveEmbySession(_ session: EmbySession) throws {
        try save(session, slot: embySlot(for: session.endpoint))
    }

    static func loadEmbySession(endpoint: URL) -> EmbySession? {
        guard let session = load(EmbySession.self, slot: embySlot(for: endpoint)),
              MediaServiceEndpoint.matches(session.endpoint, endpoint) else {
            return nil
        }
        return session
    }

    static func hasEmbySession(endpoint: URL) -> Bool {
        loadEmbySession(endpoint: endpoint) != nil
    }

    static func savedEmbyEndpoints() -> [URL] {
        savedEndpoints(prefix: embyPrefix) { slot in
            guard let session = load(EmbySession.self, slot: slot),
                  slot == embySlot(for: session.endpoint), !session.token.isEmpty else { return nil }
            return session.endpoint
        }
    }

    static func clearEmbySession(endpoint: URL) throws {
        try clear(slot: embySlot(for: endpoint))
    }
}
