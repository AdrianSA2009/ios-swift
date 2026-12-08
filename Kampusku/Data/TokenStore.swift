import Foundation
import Security

/// Pasangan token sesi. `refresh` kosong untuk sesi `link_pending` (belum menautkan NIM).
struct Tokens {
    let access: String
    let accessExpiresAt: Date
    let refresh: String?

    func expires(within seconds: TimeInterval) -> Bool {
        accessExpiresAt.timeIntervalSinceNow <= seconds
    }
}

/// Token disimpan di Keychain, hanya di perangkat ini (tidak ikut cadangan iCloud).
final class TokenStore {
    private let service = "id.my.nadikota.kampusku.tokens"

    init() {
        // Isi Keychain bertahan setelah aplikasi dihapus. Pada pemasangan baru, token lama dibuang.
        let installedKey = "installed"
        if !UserDefaults.standard.bool(forKey: installedKey) {
            clear()
            UserDefaults.standard.set(true, forKey: installedKey)
        }
    }

    func read() -> Tokens? {
        guard let access = get("access") else { return nil }
        let exp = Double(get("access_exp") ?? "") ?? 0
        return Tokens(access: access, accessExpiresAt: Date(timeIntervalSince1970: exp), refresh: get("refresh"))
    }

    func write(_ t: Tokens) {
        set("access", t.access)
        set("access_exp", String(t.accessExpiresAt.timeIntervalSince1970))
        if let refresh = t.refresh {
            set("refresh", refresh)
        } else {
            delete("refresh")
        }
    }

    func clear() {
        delete("access")
        delete("access_exp")
        delete("refresh")
    }

    /// Id perangkat acak, dibuat sekali dan dipertahankan (juga setelah keluar).
    func deviceId() -> String {
        if let id = get("device_id"), id.count >= 8 { return id }
        var rng = SystemRandomNumberGenerator()
        let id = (0..<24).map { _ in String(Int.random(in: 0..<16, using: &rng), radix: 16) }.joined()
        set("device_id", id)
        return id
    }

    private func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }

    private func get(_ key: String) -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func set(_ key: String, _ value: String) {
        let attributes: [String: Any] = [
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(query(key) as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = query(key).merging(attributes) { _, new in new }
            SecItemAdd(item as CFDictionary, nil)
        }
    }

    private func delete(_ key: String) {
        SecItemDelete(query(key) as CFDictionary)
    }
}
