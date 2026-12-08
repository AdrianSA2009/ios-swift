import Foundation
import Observation
import UIKit

/// Cache jawaban API (JSON apa adanya) beserta waktu simpan, untuk tampilan tanpa internet dan umur data.
/// Hanya berisi data tampilan; token ada di Keychain.
struct CacheStore {
    private let defaults = UserDefaults.standard
    private let prefix = "cache."

    func read(_ key: String) -> (data: JSON, at: Date)? {
        guard let raw = defaults.data(forKey: prefix + key),
              let wrapper = (try? JSONSerialization.jsonObject(with: raw)) as? JSON,
              let at = wrapper["at"] as? NSNumber,
              let data = wrapper.obj("data") else { return nil }
        return (data, Date(timeIntervalSince1970: at.doubleValue))
    }

    func write(_ key: String, _ data: JSON, at: Date) {
        let wrapper: JSON = ["at": at.timeIntervalSince1970, "data": data]
        guard let raw = try? JSONSerialization.data(withJSONObject: wrapper) else { return }
        defaults.set(raw, forKey: prefix + key)
    }

    /// Dihapus saat keluar atau data dihapus: cache memuat data pribadi.
    func clear() {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
}

enum ThemeMode: String, CaseIterable {
    case system, light, dark

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Pilihan pengguna di perangkat ini.
@Observable
final class SettingsStore {
    @ObservationIgnored private let defaults = UserDefaults.standard

    /// Dinaikkan setiap ada perubahan supaya layar yang membaca pengaturan digambar ulang.
    private var revision = 0

    var themeMode: ThemeMode {
        didSet { defaults.set(themeMode.rawValue, forKey: "theme") }
    }

    init() {
        themeMode = ThemeMode(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .system
    }

    private func string(_ key: String) -> String? {
        _ = revision
        return defaults.string(forKey: key)
    }

    private func set(_ value: String, _ key: String) {
        defaults.set(value, forKey: key)
        revision += 1
    }

    /// Versi terbaru yang pemberitahuan pembaruannya sudah dilihat ("Nanti saja").
    var updateSeen: String? { string("update.seen") }
    func setUpdateSeen(_ version: String) { set(version, "update.seen") }

    var consentGiven: Bool { string("consent") == "1" }
    func giveConsent() { set("1", "consent") }

    /// Waktu pengingat bawaan (menit sebelum acara); sama dengan bawaan di server dan bot.
    static let defaultOffsets: [String: [Int]] = [
        "kuliah": [120, 60, 30],
        "ujian": [1440, 120, 30],
        "tugas": [4320, 1440, 180],
    ]

    func offsets(_ kind: String) -> [Int] {
        let list = (string("notif.offsets.\(kind)") ?? "").split(separator: ",").compactMap { Int($0) }
        return list.isEmpty ? (Self.defaultOffsets[kind] ?? []) : list
    }

    func setOffsets(_ kind: String, _ minutes: [Int]) {
        set(minutes.map { String($0) }.joined(separator: ","), "notif.offsets.\(kind)")
    }

    /// Bawaan mati.
    func notif(_ kind: String) -> Bool { string("notif.\(kind)") == "1" }
    func setNotif(_ kind: String, _ on: Bool) { set(on ? "1" : "0", "notif.\(kind)") }
}
