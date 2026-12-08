import Foundation

/// Satu pengingat. `at` adalah titik waktu absolut.
struct Reminder: Equatable {
    let at: Date
    let title: String
    let body: String
}

/// Menyusun data untuk widget dan daftar pengingat dari data aplikasi.
enum PlatformData {
    /// iOS hanya menyimpan 64 notifikasi terjadwal per aplikasi.
    static let maxReminders = 64

    /// Titik waktu dari tanggal (00.00 UTC) dan menit sejak tengah malam WIB.
    private static func instant(_ date: Date, _ minutes: Int) -> Date {
        date.addingTimeInterval(TimeInterval(minutes * 60) - Fmt.wibOffset)
    }

    /// "2 jam lagi", "30 menit lagi", "1 hari lagi".
    private static func sisa(_ minutes: Int) -> String {
        if minutes >= 1440 { return "\(minutes / 1440) hari lagi" }
        if minutes >= 60 { return "\(minutes / 60) jam lagi" }
        return "\(minutes) menit lagi"
    }

    /// Pengingat 7 hari kuliah ke depan, semua tugas dan ujian, urut waktu.
    static func reminders(
        now: Date,
        kuliah: Bool,
        tugas: Bool,
        ujian: Bool,
        jadwal: JadwalData?,
        daftarUjian: [UjianData],
        dataTugas: TugasData?,
        selangKuliah: [Int],
        selangUjian: [Int],
        selangTugas: [Int]
    ) -> [Reminder] {
        var raw: [Reminder] = []
        let today = Fmt.todayWib(now)
        let masa = daftarUjian.compactMap { $0.rentang }

        if kuliah, let jadwal {
            for i in 0..<7 {
                let d = Fmt.addDays(today, i)
                // Masa ujian: kuliah ditiadakan.
                if masa.contains(where: { d >= $0.start && d <= $0.end }) { continue }
                for s in jadwal.sesiHari(Fmt.hariPenuh(Fmt.weekday(d))) {
                    guard let m = Fmt.menitDari(s.start) else { continue }
                    var parts = [s.subject]
                    if let room = s.room, !room.isEmpty { parts.append(room) }
                    parts.append(Fmt.jamTitik(s.start))
                    let body = parts.joined(separator: " · ")
                    for sel in selangKuliah {
                        raw.append(Reminder(at: instant(d, m - sel), title: "Kuliah \(sisa(sel))", body: body))
                    }
                }
            }
        }

        if tugas, let dataTugas {
            for t in dataTugas.tasks {
                for sel in selangTugas {
                    raw.append(Reminder(
                        at: t.dueAt.addingTimeInterval(TimeInterval(-sel * 60)),
                        title: "Tenggat tugas \(sisa(sel))",
                        body: "\(t.name) · \(t.course)"
                    ))
                }
            }
        }

        if ujian {
            for u in daftarUjian {
                for e in u.sessions {
                    guard let d = e.tanggal else { continue }
                    var parts = [e.subject]
                    if let time = e.time { parts.append(Fmt.rentangJam(time)) }
                    if let room = e.room, !room.isEmpty { parts.append(room) }
                    let detail = parts.joined(separator: " · ")
                    let label = u.type.uppercased()
                    if let start = Fmt.menitDari((e.time ?? "").components(separatedBy: "-").first) {
                        for sel in selangUjian {
                            raw.append(Reminder(at: instant(d, start - sel), title: "Ujian \(label) \(sisa(sel))", body: detail))
                        }
                    } else {
                        raw.append(Reminder(at: instant(Fmt.addDays(d, -1), 19 * 60), title: "Besok ujian \(label)", body: detail))
                        raw.append(Reminder(at: instant(d, 6 * 60 + 30), title: "Hari ini ujian \(label)", body: detail))
                    }
                }
            }
        }

        let future = raw.filter { $0.at > now }.sorted { $0.at < $1.at }
        return Array(future.prefix(maxReminders))
    }

    static func widget(
        now: Date,
        theme: String,
        jadwal: JadwalData?,
        ujian: [UjianData],
        tugas: TugasData?
    ) -> WidgetData {
        let today = Fmt.todayWib(now)

        var week: [String: [WidgetData.Sesi]] = [:]
        for h in jadwal?.days ?? [] {
            week[h.day, default: []] += h.sessions.map {
                WidgetData.Sesi(start: $0.start, end: $0.end, title: $0.subject, detail: $0.detail)
            }
        }

        var exams: [WidgetData.Ujian] = []
        for u in ujian {
            for e in u.sessions {
                guard let d = e.tanggal, d >= today else { continue }
                exams.append(WidgetData.Ujian(
                    date: e.date, time: e.time ?? "", title: e.subject, room: e.room ?? "", kind: u.type.uppercased()
                ))
            }
        }
        exams.sort { "\($0.date) \($0.time)" < "\($1.date) \($1.time)" }

        let tasks = (tugas?.tasks ?? [])
            .filter { $0.dueAt > now }
            .sorted { $0.dueAt < $1.dueAt }
            .map { WidgetData.Tugas(name: $0.name, course: $0.course, due: $0.dueAt) }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Fmt.utc
        formatter.timeZone = Fmt.utc.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        let masa: [WidgetData.Masa] = ujian.compactMap { u in
            guard let r = u.rentang else { return nil }
            return WidgetData.Masa(type: u.type.uppercased(), start: formatter.string(from: r.start), end: formatter.string(from: r.end))
        }

        return WidgetData(
            theme: theme,
            week: week,
            exams: Array(exams.prefix(10)),
            tasks: Array(tasks.prefix(10)),
            masaUjian: masa
        )
    }
}
