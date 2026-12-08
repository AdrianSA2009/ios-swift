import Foundation

/// Pemformat tanggal dan waktu bahasa Indonesia. Semua waktu dari server memakai WIB (UTC+7).
/// "Tanggal saja" (tanggal ujian, hari ini) disimpan sebagai pukul 00.00 UTC dan dibaca dengan `Fmt.utc`.
enum Fmt {
    static let hari = ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"]
    static let hariPendek = ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"]
    static let bulan = ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober", "November", "Desember"]
    static let bulanPendek = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"]

    static let wibOffset: TimeInterval = 7 * 3600

    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }()

    static func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

    /// Titik waktu yang digeser +7 jam supaya komponen UTC-nya sama dengan jam WIB.
    static func toWib(_ t: Date) -> Date { t.addingTimeInterval(wibOffset) }

    /// Hari ini dalam WIB, jam dibuang.
    static func todayWib(_ now: Date) -> Date { utc.startOfDay(for: toWib(now)) }

    /// 1 = Senin ... 7 = Minggu.
    static func weekday(_ d: Date) -> Int { (utc.component(.weekday, from: d) + 5) % 7 + 1 }
    static func day(_ d: Date) -> Int { utc.component(.day, from: d) }
    static func month(_ d: Date) -> Int { utc.component(.month, from: d) }
    static func addDays(_ d: Date, _ n: Int) -> Date { d.addingTimeInterval(TimeInterval(n) * 86400) }

    static func hariPenuh(_ weekday: Int) -> String { hari[weekday - 1] }
    static func hariSingkat(_ weekday: Int) -> String { hariPendek[weekday - 1] }
    static func bulanPenuh(_ month: Int) -> String { bulan[month - 1] }
    static func bulanSingkat(_ month: Int) -> String { bulanPendek[month - 1] }

    /// Bagian-bagian teks yang cocok dengan pola (kelompok tangkapan saja); nil bila tidak cocok.
    private static func groups(_ pattern: String, _ text: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<m.numberOfRanges).map { i in
            Range(m.range(at: i), in: text).map { String(text[$0]) } ?? ""
        }
    }

    /// "2026-11-07" -> 7 November 2026 00.00 UTC. Nil bila tidak valid.
    static func parseTanggal(_ iso: String?) -> Date? {
        guard let g = groups("^(\\d{4})-(\\d{2})-(\\d{2})$", iso ?? ""),
              let y = Int(g[0]), let m = Int(g[1]), let d = Int(g[2]) else { return nil }
        return utc.date(from: DateComponents(year: y, month: m, day: d))
    }

    /// Waktu ISO 8601 dari server, dengan atau tanpa pecahan detik.
    static func parseIso(_ text: String?) -> Date? {
        guard let text, !text.isEmpty else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        if let d = f.date(from: text) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: text)
    }

    /// "Jumat, 6 Nov"
    static func tanggalSingkat(_ d: Date) -> String { "\(hariPenuh(weekday(d))), \(day(d)) \(bulanSingkat(month(d)))" }

    /// "Jumat, 6 November"
    static func tanggalPenuh(_ d: Date) -> String { "\(hariPenuh(weekday(d))), \(day(d)) \(bulanPenuh(month(d)))" }

    /// "23.59" dalam WIB.
    static func jamWib(_ t: Date) -> String {
        let w = toWib(t)
        return "\(two(utc.component(.hour, from: w))).\(two(utc.component(.minute, from: w)))"
    }

    /// "Sabtu, 7 Nov · 23.59" dari waktu server.
    static func tenggatLabel(_ due: Date) -> String { "\(tanggalSingkat(toWib(due))) · \(jamWib(due))" }

    /// Selisih hari kalender (WIB) dari hari ini ke tanggal ujian.
    static func selisihHari(_ tanggal: Date, _ now: Date) -> Int {
        Int(tanggal.timeIntervalSince(todayWib(now)) / 86400)
    }

    /// "Hari ini", "Besok", "3 hari lagi"; nil bila sudah lewat.
    static func hitungMundurHari(_ tanggal: Date, _ now: Date) -> String? {
        let d = selisihHari(tanggal, now)
        if d < 0 { return nil }
        if d == 0 { return "Hari ini" }
        if d == 1 { return "Besok" }
        return "\(d) hari lagi"
    }

    /// Sisa waktu ke tenggat: "45 menit lagi", "16 jam lagi", "3 hari lagi", atau "Lewat".
    static func sisaWaktu(_ due: Date, _ now: Date) -> String {
        let s = due.timeIntervalSince(now)
        if s < 0 { return "Lewat" }
        let menit = Int(s / 60)
        if menit < 60 { return "\(max(menit, 1)) menit lagi" }
        if menit < 1440 { return "\(menit / 60) jam lagi" }
        return "\(menit / 1440) hari lagi"
    }

    /// Tenggat kurang dari 24 jam (dan belum lewat).
    static func segera(_ due: Date, _ now: Date) -> Bool {
        let s = due.timeIntervalSince(now)
        return s >= 0 && s < 86400
    }

    /// "25 menit lalu" (tanpa awalan "Diperbarui").
    static func umurData(_ saved: Date, _ now: Date) -> String {
        let s = Int(now.timeIntervalSince(saved))
        if s < 60 { return "baru saja" }
        if s < 3600 { return "\(s / 60) menit lalu" }
        if s < 86400 { return "\(s / 3600) jam lalu" }
        return "\(s / 86400) hari lalu"
    }

    static func sapaan(_ now: Date) -> String {
        let h = utc.component(.hour, from: toWib(now))
        if h < 11 { return "Selamat pagi" }
        if h < 15 { return "Selamat siang" }
        if h < 18 { return "Selamat sore" }
        return "Selamat malam"
    }

    /// "07.50" dari "07:50".
    static func jamTitik(_ hhmm: String?) -> String { (hhmm ?? "").replacingOccurrences(of: ":", with: ".") }

    /// "09.30–11.10" dari "09:30-11:10".
    static func rentangJam(_ range: String?) -> String { jamTitik(range).replacingOccurrences(of: "-", with: "–") }

    /// Menit sejak tengah malam dari "07:50"; nil bila tidak valid.
    static func menitDari(_ hhmm: String?) -> Int? {
        guard let g = groups("^(\\d{1,2})[:.](\\d{2})$", hhmm ?? ""), let h = Int(g[0]), let m = Int(g[1]) else { return nil }
        return h * 60 + m
    }

    private static func digitsOnly(_ s: String) -> String { String(s.filter { $0.isASCII && $0.isNumber }) }

    /// Isian nomor setelah "+62" (atau lengkap) -> nomor internasional tanpa tanda.
    static func nomorLengkap(_ input: String) -> String {
        let d = digitsOnly(input)
        if d.isEmpty { return "" }
        if d.hasPrefix("0") { return "62" + d.dropFirst() }
        if d.hasPrefix("62") { return d }
        return "62" + d
    }

    /// "628123456789" -> "+62 812 3456 789".
    static func nomorTampil(_ number: String) -> String {
        guard number.hasPrefix("62"), number.count >= 6 else { return "+\(number)" }
        var out = "+62 "
        for (i, ch) in number.dropFirst(2).enumerated() {
            if i == 3 || i == 7 { out.append(" ") }
            out.append(ch)
        }
        return out
    }

    /// "62812****7890": lima digit pertama dan empat terakhir.
    static func nomorSamar(_ number: String) -> String {
        let d = digitsOnly(number)
        if d.count < 10 { return number }
        return "\(d.prefix(5))****\(d.suffix(4))"
    }

    /// "IF318-Statistika" -> "Statistika".
    static func namaTanpaKode(_ subject: String) -> String {
        subject.replacingOccurrences(of: "^[A-Za-z]{2,4}\\d{2,4}\\s*-\\s*", with: "", options: .regularExpression)
    }

    /// 120 -> "2 jam", 1440 -> "1 hari", 90 -> "1 jam 30 menit".
    static func durasiSingkat(_ minutes: Int) -> String {
        if minutes >= 1440 && minutes % 1440 == 0 { return "\(minutes / 1440) hari" }
        if minutes >= 60 && minutes % 60 == 0 { return "\(minutes / 60) jam" }
        if minutes > 60 { return "\(minutes / 60) jam \(minutes % 60) menit" }
        return "\(minutes) menit"
    }

    /// "2 jam, 1 jam, 30 menit sebelum".
    static func ringkasOffsets(_ minutes: [Int]) -> String {
        minutes.sorted(by: >).map(durasiSingkat).joined(separator: ", ") + " sebelum"
    }

    /// Versi "1.2.3" dibandingkan angka demi angka.
    static func bandingkanVersi(_ a: String, _ b: String) -> Int {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x - y }
        }
        return 0
    }
}
