import Foundation
import Security

/// This device only, never synchronised, never in the media index or a log.
enum TMDBCredentialVault {
    struct KeychainBackend {
        var copyMatching: ([String: Any]) -> (status: OSStatus, result: Data?)
        var update: ([String: Any], [String: Any]) -> OSStatus
        var add: ([String: Any]) -> OSStatus
        var delete: ([String: Any]) -> OSStatus

        static let live = KeychainBackend(
            copyMatching: { query in
                var result: CFTypeRef?
                let status = SecItemCopyMatching(query as CFDictionary, &result)
                return (status, result as? Data)
            },
            update: { query, attributes in
                SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            },
            add: { attributes in
                SecItemAdd(attributes as CFDictionary, nil)
            },
            delete: { query in
                SecItemDelete(query as CFDictionary)
            }
        )
    }

    final class Store: @unchecked Sendable {
        private let lock = NSLock()
        private let service: String
        private let account: String
        private let backend: KeychainBackend

        init(
            service: String = (Bundle.main.bundleIdentifier ?? "Nastart") + ".tmdb",
            account: String = "api-credential",
            backend: KeychainBackend = .live
        ) {
            self.service = service
            self.account = account
            self.backend = backend
        }

        private var query: [String: Any] {
            [kSecClass as String: kSecClassGenericPassword,
             kSecAttrService as String: service,
             kSecAttrAccount as String: account,
             kSecAttrSynchronizable as String: false]
        }

        func load() -> TMDBCredential? {
            lock.withLock {
                var attributes = query
                attributes[kSecReturnData as String] = true
                attributes[kSecMatchLimit as String] = kSecMatchLimitOne
                let (status, data) = backend.copyMatching(attributes)
                guard status == errSecSuccess,
                      let data, let text = String(data: data, encoding: .utf8) else { return nil }
                return TMDBCredential(text)
            }
        }

        func save(_ credential: TMDBCredential) throws {
            try lock.withLock {
                let data = Data(credential.value.utf8)
                let updateAttributes: [String: Any] = [
                    kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                    kSecValueData as String: data
                ]
                let updateStatus = backend.update(query, updateAttributes)
                if updateStatus == errSecSuccess { return }
                guard updateStatus == errSecItemNotFound else { throw NetworkMediaError.localStore }

                var attributes = query
                attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
                attributes[kSecValueData as String] = data
                let addStatus = backend.add(attributes)
                if addStatus == errSecDuplicateItem {
                    guard backend.update(query, updateAttributes) == errSecSuccess else {
                        throw NetworkMediaError.localStore
                    }
                    return
                }
                guard addStatus == errSecSuccess else { throw NetworkMediaError.localStore }
            }
        }

        func remove() {
            lock.withLock {
                _ = backend.delete(query)
            }
        }
    }

    private static let shared = Store()

    static func load() -> TMDBCredential? { shared.load() }
    static func save(_ credential: TMDBCredential) throws { try shared.save(credential) }
    static func remove() { shared.remove() }
}

#if os(iOS) || os(tvOS)
import SwiftUI

extension TMDBService {
    static let shared = TMDBService(
        directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Nastart", isDirectory: true)
            .appendingPathComponent("NetworkMediaTMDB", isDirectory: true),
        credential: { TMDBCredentialVault.load() })
}

enum TMDBPreference {
    static let enabledKey = "network.tmdb.enabled"
}

@MainActor struct NetworkTMDBSettingsView: View {
    @ObservedObject var model: NetworkLibrariesModel
    @Environment(\.dismiss) private var dismiss
    @State private var credentialText = ""
    @State private var saved = TMDBCredentialVault.load() != nil
    @State private var verifying = false
    @State private var message: String?
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("补全缺失的海报和资料", isOn: Binding(get: { model.tmdbEnabled && saved }, set: { model.tmdbEnabled = $0 }))
                        .disabled(!saved).accessibilityIdentifier("network.tmdb.enabled")
                } footer: {
                    Text("开启后，缺少海报或资料的作品会把片名和年份发送给 TMDB。NAS 上已有的 NFO 和海报优先，也不会修改 NAS 上的文件。无法确定是哪部作品时不会填充。")
                }
                Section("TMDB 凭据") {
                    if saved {
                        Label("已保存在本机钥匙串", systemImage: "checkmark.circle")
                        Button("删除凭据和本机缓存", role: .destructive) { removeCredential() }
                            .accessibilityIdentifier("network.tmdb.remove")
                    } else {
                        SecureField("API 读访问令牌", text: $credentialText)
                            .autocorrectionDisabled().textInputAutocapitalization(.never).privacySensitive()
                            .accessibilityIdentifier("network.tmdb.credential")
                        Button(verifying ? "正在验证…" : "验证并保存") { verifyAndSave() }
                            .disabled(verifying || credentialText.isEmpty)
                            .accessibilityIdentifier("network.tmdb.save")
                    }
                    if let message { Text(networkText(message)).font(NetworkType.caption).foregroundStyle(.secondary) }
                }
                Section {
                    // TMDB requires this notice as worded.
                    Text(verbatim: "This product uses the TMDB API but is not endorsed or certified by TMDB.")
                        .font(NetworkType.caption).foregroundStyle(.secondary)
                } header: { Text("资料来源") }
            }
            .navigationTitle("TMDB 资料补全")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                MediaNavigationActionButton(Text("完成")) { dismiss() }.accessibilityIdentifier("network.tmdb.done")
            } }
            #endif
        }
    }
    private func verifyAndSave() {
        guard let credential = TMDBCredential(credentialText) else { message = "凭据格式不正确，请重新复制完整内容。"; return }
        verifying = true; message = nil
        Task {
            defer { verifying = false }
            do {
                try await TMDBService.shared.verify(credential)
                try TMDBCredentialVault.save(credential)
                credentialText = ""; saved = true; message = "验证成功，打开上方开关即可使用。"
            } catch TMDBError.invalidCredential { message = "TMDB 拒绝了这个凭据，请检查是否复制完整。"
            } catch TMDBError.rateLimited { message = "请求过于频繁，请稍后再试。"
            } catch NetworkMediaError.localStore { message = "无法保存到钥匙串，请重试。"
            } catch { message = "暂时连不上 TMDB，请检查当前网络能否访问 themoviedb.org。" }
        }
    }
    private func removeCredential() {
        TMDBCredentialVault.remove()
        model.tmdbEnabled = false; saved = false; message = nil
        DecodedArtworkCache.shared.removeAll()
        Task { await TMDBService.shared.clear() }
    }
}
#endif
