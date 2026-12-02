import Foundation
import Security

enum AppSettings {
    private static let defaults = UserDefaults.standard
    private static let serviceURLKey = "serviceURL"
    private static let pollIntervalKey = "pollIntervalMs"
    private static let keychainService = "com.berwickgeek.hookgeek.key"
    private static let keychainAccount = "apiToken"
    private static let accountEmailKey = "accountEmail"

    static var serviceURL: String {
        get { defaults.string(forKey: serviceURLKey) ?? "http://localhost:3100" }
        set { defaults.set(newValue, forKey: serviceURLKey) }
    }

    static var pollIntervalMs: Int {
        get {
            let v = defaults.integer(forKey: pollIntervalKey)
            return v > 0 ? v : 4000
        }
        set { defaults.set(newValue, forKey: pollIntervalKey) }
    }

    static var apiToken: String {
        get { keychainRead() ?? "" }
        set { keychainWrite(newValue) }
    }

    /// True once a server URL + API key pair has been saved.
    static var signedIn: Bool { !apiToken.isEmpty }

    /// Cosmetic: the email of the account the current key resolved to, set after
    /// a successful connection check. Not authoritative — the server is.
    static var accountEmail: String? {
        get { defaults.string(forKey: accountEmailKey) }
        set { defaults.set(newValue, forKey: accountEmailKey) }
    }

    /// Clears the stored key and cached account email.
    static func clearSession() {
        apiToken = ""
        accountEmail = nil
    }

    private static func keychainRead() -> String? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let s = String(data: data, encoding: .utf8)
        else { return nil }
        return s
    }

    /// Returns true if the value was persisted (verified by read-back).
    @discardableResult
    private static func keychainWrite(_ value: String) -> Bool {
        let data = Data(value.utf8)
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
        // Clear any accessible matching item, then add fresh. If a duplicate still
        // lingers (e.g. different access group), fall back to update.
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        var status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(base as CFDictionary,
                                   [kSecValueData as String: data] as CFDictionary)
        }
        if status != errSecSuccess {
            NSLog("keychainWrite failed: OSStatus \(status)")
        }
        return keychainRead() == value
    }
}
