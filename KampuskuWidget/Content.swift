import Foundation

/// Isi widget dihitung dari data tersimpan untuk satu titik waktu.
struct WidgetRow: Identifiable {
    let id: Int
    let lead: String
    let name: String
    var sub = ""
    var trailing = ""
    var urgent = false
    var highlighted = false
}

struct WidgetEmpty {
    let icon: String
    let title: String
    var sub = ""
    var amber = false
}

/// Isi widget kecil: satu kuliah atau ujian berikutnya.
struct NextItem {
    let label: String
    let big: String
    let title: String
    let detail: String
    var ongoing = false
}

enum SmallContent {
    case next(NextItem, tab: Int)
    case empty(WidgetEmpty, tab: Int)
}

struct PageContent {
    let page: Int
    let header: String
    let rows: [WidgetRow]
    let empty: WidgetEmpty
}

struct WidgetClock {
    let now: Date

    var today: Date { Fmt.todayWib(now) }
    var minutes: Int {
        let w = Fmt.toWib(now)
        return Fmt.utc.component(.hour, from: w) * 60 + Fmt.utc.component(.minute, from: w)
    }

    func iso(_ date: Date) -> String {
        let c = Fmt.utc.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(Fmt.two(c.month ?? 0))-\(Fmt.two(c.day ?? 0))"
    }

    func shortDate(_ iso: String) -> String {
        guard let d = Fmt.parseTanggal(iso) else { return iso }
        return "\(Fmt.day(d)) \(Fmt.bulanSingkat(Fmt.month(d)))"
    }

    /// Jenis ujian (ATS/AAS) bila hari ini dalam masa ujian.
    func masaUjian(_ data: WidgetData?) -> String? {
        let t = iso(today)
        return data?.masaUjian.first { t >= $0.start && t <= $0.end }?.type
    }

    /// Sesi pada hari ke-`offset` dari hari ini; untuk hari ini hanya yang belum selesai.
    func sesi(_ data: WidgetData, _ offset: Int) -> [(sesi: WidgetData.Sesi, ongoing: Bool)] {
        let name = Fmt.hariPenuh(Fmt.weekday(Fmt.addDays(today, offset)))
        return (data.week[name] ?? []).compactMap { s in
            let start = Fmt.menitDari(s.start) ?? 0
            let end = Fmt.menitDari(s.end) ?? 0
            if offset == 0 && end <= minutes { return nil }
            return (sesi: s, ongoing: offset == 0 && minutes >= start)
        }
    }

    func small(_ data: WidgetData?) -> SmallContent {
        guard let data else {
            return .empty(WidgetEmpty(icon: "person.crop.circle", title: "Masuk dulu", sub: "Ketuk untuk membuka aplikasi"), tab: 0)
        }
        if let masa = masaUjian(data) { return smallExam(data, masa) }
        for offset in 0..<7 {
            guard let found = sesi(data, offset).first else { continue }
            let day = Fmt.hariPenuh(Fmt.weekday(Fmt.addDays(today, offset)))
            let label = found.ongoing ? "BERLANGSUNG" : offset == 0 ? "BERIKUTNYA" : offset == 1 ? "BESOK" : day.uppercased()
            let tail = "sampai \(Fmt.jamTitik(found.sesi.end))"
            let parts = found.ongoing ? [tail, found.sesi.detail] : [found.sesi.detail, tail]
            return .next(NextItem(
                label: label,
                big: Fmt.jamTitik(found.sesi.start),
                title: found.sesi.title,
                detail: parts.filter { !$0.isEmpty }.joined(separator: " · "),
                ongoing: found.ongoing
            ), tab: 1)
        }
        return .empty(WidgetEmpty(icon: "checkmark.circle", title: "Tidak ada kuliah lagi hari ini"), tab: 1)
    }

    private func smallExam(_ data: WidgetData, _ masa: String) -> SmallContent {
        let t = iso(today)
        let next = data.exams.first { e in
            let end = Fmt.menitDari(e.time.components(separatedBy: "-").last) ?? 0
            return e.date > t || (e.date == t && end > minutes)
        }
        guard let next else {
            return .empty(WidgetEmpty(icon: "calendar", title: "Sedang masa ujian \(masa)", sub: "Tidak ada ujian lagi", amber: true), tab: 2)
        }
        let date = shortDate(next.date)
        let start = next.time.components(separatedBy: "-").first ?? ""
        return .next(NextItem(
            label: "UJIAN \(masa) · " + (next.date == t ? "HARI INI" : date.uppercased()),
            big: start.isEmpty ? date : Fmt.jamTitik(start),
            title: Fmt.namaTanpaKode(next.title),
            detail: [date, next.room].filter { !$0.isEmpty }.joined(separator: " · ")
        ), tab: 2)
    }

    /// Halaman widget lebar: 0 Jadwal, 1 Ujian, 2 Tugas.
    func page(_ data: WidgetData?, _ page: Int) -> PageContent {
        guard let data else {
            return PageContent(page: page, header: "Kampusku", rows: [],
                               empty: WidgetEmpty(icon: "person.crop.circle", title: "Masuk dulu", sub: "Ketuk untuk membuka aplikasi"))
        }
        switch page {
        case 0: return schedulePage(data)
        case 1: return examPage(data)
        default: return taskPage(data)
        }
    }

    private func schedulePage(_ data: WidgetData) -> PageContent {
        let header = "Jadwal · \(Fmt.tanggalSingkat(today))"
        if let masa = masaUjian(data) {
            return PageContent(page: 0, header: header, rows: [],
                               empty: WidgetEmpty(icon: "calendar", title: "Sedang masa ujian \(masa)", sub: "Kuliah ditiadakan selama ujian", amber: true))
        }
        let rows = sesi(data, 0).enumerated().map { i, x in
            WidgetRow(id: i, lead: Fmt.jamTitik(x.sesi.start), name: x.sesi.title, trailing: x.sesi.detail, highlighted: x.ongoing)
        }
        return PageContent(page: 0, header: header, rows: rows,
                           empty: WidgetEmpty(icon: "checkmark.circle", title: "Tidak ada kuliah lagi hari ini", sub: "Ketuk panah untuk halaman lain"))
    }

    private func examPage(_ data: WidgetData) -> PageContent {
        let t = iso(today)
        let tomorrow = iso(Fmt.addDays(today, 1))
        let upcoming = data.exams.filter { $0.date >= t }
        let rows = upcoming.enumerated().map { i, e in
            let near = e.date == t ? "hari ini" : e.date == tomorrow ? "besok" : ""
            let name = Fmt.namaTanpaKode(e.title) + (near.isEmpty ? "" : " · \(near)")
            return WidgetRow(id: i, lead: shortDate(e.date), name: name, sub: Fmt.rentangJam(e.time), trailing: e.room, urgent: !near.isEmpty)
        }
        return PageContent(page: 1, header: "Ujian · \(upcoming.first?.kind ?? "ATS")", rows: rows,
                           empty: WidgetEmpty(icon: "calendar", title: "Jadwal ujian belum tersedia", sub: "Tidak ada ujian mendatang", amber: true))
    }

    private func taskPage(_ data: WidgetData) -> PageContent {
        let pending = data.tasks.filter { $0.due > now }
        let rows = pending.enumerated().map { i, task in
            let left = Int(task.due.timeIntervalSince(now))
            let hours = left / 3600
            let remain = hours < 1 ? "\(max(1, left / 60)) mnt" : hours < 24 ? "\(hours) jam" : "\(left / 86400) hari"
            let w = Fmt.toWib(task.due)
            let due = "\(Fmt.day(w)) \(Fmt.bulanSingkat(Fmt.month(w))) · \(Fmt.jamWib(task.due))"
            return WidgetRow(id: i, lead: remain, name: task.name, trailing: due, urgent: hours < 24)
        }
        return PageContent(page: 2, header: "Tugas belum dikumpulkan", rows: rows,
                           empty: WidgetEmpty(icon: "checkmark.circle", title: "Tidak ada tugas", sub: "Semua tugas sudah dikumpulkan"))
    }
}

/// Halaman yang dipilih dengan panah. Pilihan hanya berlaku sampai hari berganti.
enum PageStore {
    private static let pageKey = "widget.page"
    private static let dayKey = "widget.page.day"

    static func current(_ clock: WidgetClock, _ data: WidgetData?) -> Int {
        let d = WidgetStore.defaults
        if d?.string(forKey: dayKey) == clock.iso(clock.today) {
            return min(max(d?.integer(forKey: pageKey) ?? 0, 0), 2)
        }
        return clock.masaUjian(data) != nil ? 1 : 0
    }

    static func turn(_ delta: Int) {
        let clock = WidgetClock(now: Date())
        let next = (current(clock, WidgetStore.load()) + delta + 3) % 3
        WidgetStore.defaults?.set(next, forKey: pageKey)
        WidgetStore.defaults?.set(clock.iso(clock.today), forKey: dayKey)
    }
}
