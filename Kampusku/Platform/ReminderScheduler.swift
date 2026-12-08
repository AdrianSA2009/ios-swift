import Foundation
import UserNotifications
import WidgetKit

/// Notifikasi lokal untuk pengingat kuliah, ujian, dan tugas.
final class ReminderScheduler: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private var last: [Reminder]?

    override init() {
        super.init()
        center.delegate = self
    }

    /// Meminta izin bila belum pernah ditanya. True bila diizinkan.
    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Mengganti semua pengingat terjadwal (daftar kosong membatalkan semuanya).
    @MainActor
    func replace(with items: [Reminder]) async {
        if items == last { return }
        last = items
        center.removeAllPendingNotificationRequests()
        for (index, item) in items.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            var parts = Fmt.utc.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.at)
            parts.timeZone = Fmt.utc.timeZone
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: "reminder-\(index)", content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// Pengingat tetap tampil saat aplikasi sedang dibuka.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

/// Menyimpan data widget dan menyegarkannya hanya bila berubah.
enum WidgetRefresher {
    static func save(_ data: WidgetData?) {
        if WidgetStore.load() == data { return }
        WidgetStore.save(data)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
