import Foundation
#if canImport(Security)
import Security
#endif

/// Bearer-токен аккаунта. Хранится в Keychain, а не в UserDefaults.
enum AuthTokenStore {
    private static let service = "com.yummyani.client.auth"
    private static let account = "bearer-token"
    private static let issuedAtKey = "yummyani.auth.tokenIssuedAt"

    static var token: String? {
        #if canImport(Security)
        readFromKeychain()
        #else
        UserDefaults.standard.string(forKey: issuedAtKey + ".fallback")
        #endif
    }

    static var issuedAt: Date? {
        UserDefaults.standard.object(forKey: issuedAtKey) as? Date
    }

    /// API recommends refreshing the two-week token every 2–3 days.
    static var needsRefresh: Bool {
        guard let issuedAt else { return false }
        return Date().timeIntervalSince(issuedAt) > 5 * 24 * 60 * 60
    }

    @discardableResult
    static func save(_ token: String) -> Bool {
        UserDefaults.standard.set(Date(), forKey: issuedAtKey)

        #if canImport(Security)
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        SecItemDelete(query as CFDictionary)

        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
        #else
        UserDefaults.standard.set(token, forKey: issuedAtKey + ".fallback")
        return true
        #endif
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: issuedAtKey)

        #if canImport(Security)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        #else
        UserDefaults.standard.removeObject(forKey: issuedAtKey + ".fallback")
        #endif
    }

    #if canImport(Security)
    private static func readFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let token = String(data: data, encoding: .utf8),
              !token.isEmpty else {
            return nil
        }
        return token
    }
    #endif
}
