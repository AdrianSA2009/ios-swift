import Foundation

/// Jawaban data disimpan di cache apa adanya sebagai JSON mentah, lalu diurai oleh model.
typealias JSON = [String: Any]

extension Dictionary where Key == String, Value == Any {
    func str(_ key: String) -> String? {
        switch self[key] {
        case let s as String: return s
        case let n as NSNumber: return n.stringValue
        default: return nil
        }
    }

    func int(_ key: String) -> Int? {
        if let n = self[key] as? NSNumber { return n.intValue }
        if let s = self[key] as? String { return Int(s) }
        return nil
    }

    func bool(_ key: String) -> Bool { (self[key] as? Bool) ?? false }
    func obj(_ key: String) -> JSON? { self[key] as? JSON }
    func list(_ key: String) -> [JSON] { (self[key] as? [Any])?.compactMap { $0 as? JSON } ?? [] }
    func ints(_ key: String) -> [Int] { (self[key] as? [Any])?.compactMap { ($0 as? NSNumber)?.intValue } ?? [] }

    /// Nil bila kunci tidak ada atau bernilai null.
    func optionalList(_ key: String) -> [JSON]? {
        guard let v = self[key], !(v is NSNull) else { return nil }
        return list(key)
    }
}

/// Konfigurasi aplikasi dari server (GET /v1/app/config).
struct AppConfig {
    let minVersion: String
    let latestVersion: String
    let downloadUrl: String?
    let message: String?

    init(_ j: JSON) {
        minVersion = j.str("minVersion") ?? "0.0.0"
        latestVersion = j.str("latestVersion") ?? "0.0.0"
        downloadUrl = j.str("downloadUrl")
        message = j.str("message")
    }
}

/// Jawaban masuk: pasangan token dan status tautan akun.
struct AuthResult {
    let accessToken: String
    let accessExpiresInSec: Int
    let refreshToken: String?
    let linked: Bool
    let isOwner: Bool?

    init(_ j: JSON) {
        accessToken = j.str("accessToken") ?? ""
        accessExpiresInSec = j.int("accessExpiresInSec") ?? 3600
        refreshToken = j.str("refreshToken")
        linked = j.bool("linked")
        isOwner = j.obj("user").map { $0.bool("isOwner") }
    }
}

struct OtpInfo: Hashable {
    let expiresInSec: Int
    let resendAfterSec: Int

    init(_ j: JSON) {
        expiresInSec = j.int("expiresInSec") ?? 300
        resendAfterSec = j.int("resendAfterSec") ?? 60
    }
}

/// GET /v1/me
struct Me {
    let nim: String
    let name: String?
    let kelas: String?
    let semester: Int?
    let semesterLabel: String?
    let loginMethod: String
    let waLinked: Bool
    let waNumber: String?
    let isOwner: Bool

    init(_ j: JSON) {
        let wa = j.obj("whatsapp") ?? [:]
        nim = j.str("nim") ?? ""
        name = j.str("name")
        kelas = j.str("class")
        semester = j.int("semester")
        semesterLabel = j.str("semesterLabel")
        loginMethod = j.str("loginMethod") ?? "nim"
        waLinked = wa.bool("linked")
        waNumber = wa.str("number")
        isOwner = (j.obj("roles") ?? [:]).bool("owner")
    }

    var initials: String {
        let parts = (name ?? "").split(whereSeparator: { $0.isWhitespace })
        guard let first = parts.first else { return nim.isEmpty ? "?" : String(nim.prefix(1)) }
        let second = parts.count > 1 ? String(parts[1].prefix(1)) : ""
        return (String(first.prefix(1)) + second).uppercased()
    }
}

struct Sesi {
    let start: String
    let end: String
    let subject: String
    let room: String?
    let lecturer: String?

    init(_ j: JSON) {
        start = j.str("start") ?? ""
        end = j.str("end") ?? ""
        subject = j.str("subject") ?? ""
        room = j.str("room")
        lecturer = j.str("lecturer")
    }

    /// "GU 701 · YR" (bagian yang kosong dilewati).
    var detail: String {
        [room, lecturer].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Sedang berlangsung pada `now` bila jam di antara mulai dan selesai (harinya diperiksa pemanggil).
    func berlangsung(_ now: Date) -> Bool {
        let w = Fmt.toWib(now)
        let m = Fmt.utc.component(.hour, from: w) * 60 + Fmt.utc.component(.minute, from: w)
        guard let a = Fmt.menitDari(start), let b = Fmt.menitDari(end) else { return false }
        return m >= a && m < b
    }
}

struct HariJadwal {
    let day: String
    let sessions: [Sesi]
}

/// GET /v1/jadwal?scope=week
struct JadwalData {
    let days: [HariJadwal]

    init(_ j: JSON) {
        days = j.list("days").map { HariJadwal(day: $0.str("day") ?? "", sessions: $0.list("sessions").map { Sesi($0) }) }
    }

    func sesiHari(_ namaHari: String) -> [Sesi] {
        days.filter { $0.day == namaHari }.flatMap { $0.sessions }
    }

    /// Pencarian nama mata kuliah di seluruh pekan.
    func cari(_ q: String) -> [(day: String, sesi: Sesi)] {
        let k = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if k.isEmpty { return [] }
        return days.flatMap { d in
            d.sessions.filter { $0.subject.lowercased().contains(k) }.map { (day: d.day, sesi: $0) }
        }
    }
}

struct UjianItem {
    let date: String
    let time: String?
    let subject: String
    let room: String?

    init(_ j: JSON) {
        date = j.str("date") ?? ""
        time = j.str("time")
        subject = j.str("subject") ?? ""
        room = j.str("room")
    }

    var tanggal: Date? { Fmt.parseTanggal(date) }
}

/// GET /v1/ujian?type=...&include=all
struct UjianData {
    let type: String
    let sourceSet: Bool
    let semester: String?
    let kelas: String?
    let sessions: [UjianItem]

    init(_ j: JSON) {
        type = j.str("type") ?? "ats"
        sourceSet = j.str("source") == "set"
        semester = j.str("semester")
        kelas = j.str("class")
        sessions = j.list("sessions").map { UjianItem($0) }
    }

    /// Tanggal ujian pertama dan terakhir; nil bila tidak ada ujian bertanggal.
    var rentang: (start: Date, end: Date)? {
        let d = sessions.compactMap { $0.tanggal }.sorted()
        guard let a = d.first, let b = d.last else { return nil }
        return (a, b)
    }

    /// Masa ujian: hari ini (WIB) di antara ujian pertama dan terakhir. Selama masa ini kuliah ditiadakan.
    func sedangMasaUjian(_ now: Date) -> Bool {
        guard sourceSet, let r = rentang else { return false }
        let today = Fmt.todayWib(now)
        return today >= r.start && today <= r.end
    }
}

struct TugasItem {
    let id: Int
    let name: String
    let course: String
    let dueAt: Date
    let moodleUrl: String?

    init(_ j: JSON) {
        id = j.int("id") ?? 0
        name = j.str("name") ?? ""
        course = j.str("course") ?? ""
        dueAt = Fmt.parseIso(j.str("dueAt")) ?? Date(timeIntervalSince1970: 0)
        moodleUrl = j.str("moodleUrl")
    }
}

struct TugasData {
    let tasks: [TugasItem]

    init(_ j: JSON) {
        tasks = j.list("tasks").map { TugasItem($0) }
    }
}

struct UjianBeranda {
    let type: String
    let item: UjianItem
}

/// GET /v1/home. Bagian yang gagal di server tidak ada di jawaban.
struct HomeData {
    let classes: [Sesi]?
    let tasks: [TugasItem]?
    let exams: [UjianBeranda]?
    let partial: Bool

    init(_ j: JSON) {
        classes = j.optionalList("classes")?.map { Sesi($0) }
        tasks = j.optionalList("tasks")?.map { TugasItem($0) }
        exams = j.optionalList("exams")?.map { UjianBeranda(type: $0.str("type") ?? "ats", item: UjianItem($0)) }
        partial = j.bool("partial")
    }
}

/// Satu entri sumber ujian milik pemilik (GET /v1/owner/ujian/sumber).
struct SumberUjian {
    let isSet: Bool
    let semester: String?
    let totalSessions: Int?
    let savedAt: Date?
    let link: String?

    init(_ j: JSON) {
        isSet = j.bool("set")
        semester = j.str("semester")
        totalSessions = j.int("totalSessions")
        savedAt = Fmt.parseIso(j.str("savedAt"))
        link = j.str("link")
    }
}

struct RiwayatUjian: Identifiable {
    let id: String
    let type: String
    let action: String
    let oldLink: String?
    let at: Date
    let by: String?

    init(_ j: JSON) {
        id = j.str("id") ?? ""
        type = j.str("type") ?? "ats"
        action = j.str("action") ?? "set"
        oldLink = j.str("oldLink")
        at = Fmt.parseIso(j.str("at")) ?? Date(timeIntervalSince1970: 0)
        by = j.str("by")
    }
}

struct PreviewUjian {
    let kindInFile: String?
    let semester: String?
    let totalSessions: Int?

    init(_ j: JSON) {
        kindInFile = j.str("kindInFile")
        semester = j.str("semester")
        totalSessions = j.int("totalSessions")
    }
}
