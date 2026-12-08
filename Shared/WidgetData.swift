import Foundation

/// Data yang ditulis aplikasi dan dibaca widget lewat App Group. Seluruh pekan disimpan; widget memilih
/// sendiri sesi berikutnya saat digambar.
struct WidgetData: Codable, Equatable {
    struct Sesi: Codable, Equatable {
        var start: String
        var end: String
        var title: String
        var detail: String
    }

    struct Ujian: Codable, Equatable {
        var date: String
        var time: String
        var title: String
        var room: String
        var kind: String
    }

    struct Tugas: Codable, Equatable {
        var name: String
        var course: String
        var due: Date
    }

    struct Masa: Codable, Equatable {
        var type: String
        var start: String
        var end: String
    }

    /// "system", "light", atau "dark".
    var theme: String
    var week: [String: [Sesi]]
    var exams: [Ujian]
    var tasks: [Tugas]
    var masaUjian: [Masa]
}

enum WidgetStore {
    /// Harus sama dengan App Group di kedua berkas .entitlements.
    static let appGroup = "group.id.my.nadikota.kampusku"
    private static let key = "widget"

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func load() -> WidgetData? {
        guard let raw = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetData.self, from: raw)
    }

    /// Nil menghapus data (setelah keluar).
    static func save(_ data: WidgetData?) {
        if let data, let raw = try? JSONEncoder().encode(data) {
            defaults?.set(raw, forKey: key)
        } else {
            defaults?.removeObject(forKey: key)
        }
    }
}
