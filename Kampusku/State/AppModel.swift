import Foundation
import Observation

enum AppPhase {
    case booting, blocked, loggedOut, linkPending, loggedIn
}

enum WaMode: Hashable {
    case login, link
}

/// Layar yang didorong di atas layar utama.
enum Route: Hashable {
    case waNumber(WaMode)
    case otp(number: String, info: OtpInfo, mode: WaMode)
    case nimLogin
    case kebijakan
    case consent
    case update
    case cariJadwal
    case profil
    case kelolaUjian
}

/// Pesan singkat di bawah layar, dengan satu aksi opsional.
struct Toast: Identifiable {
    let id = UUID()
    let text: String
    var success = false
    var actionLabel: String? = nil
    var action: (() -> Void)? = nil
}

/// Pusat keadaan aplikasi: fase masuk/keluar, konfigurasi server, dan semua sumber data layar.
@MainActor
@Observable
final class AppModel {
    @ObservationIgnored let api: APIClient
    @ObservationIgnored private let cache = CacheStore()
    @ObservationIgnored let reminderScheduler = ReminderScheduler()
    let settings = SettingsStore()
    let appVersion: String

    let me: Resource<Me>
    let home: Resource<HomeData>
    let jadwal: Resource<JadwalData>
    let ujianAts: Resource<UjianData>
    let ujianAas: Resource<UjianData>
    let tugas: Resource<TugasData>

    var phase: AppPhase = .booting {
        didSet {
            // Saat fase berganti, layar yang didorong di atasnya ditutup.
            if phase != oldValue {
                path = []
                schedulePlatformSync()
            }
        }
    }

    var path: [Route] = []
    /// Menu bawah yang tampil (0 Beranda ... 4 Pengaturan).
    var tab = 0
    var toast: Toast?
    var config: AppConfig?
    var blockedMessage: String?
    /// Pesan di layar masuk setelah sesi berakhir.
    var endedMessage: String?
    /// Kata sandi kampus tidak lagi diterima (galat `credentials_changed`).
    var credentialsChanged = false

    private var ownerHint = false
    @ObservationIgnored private var syncTask: Task<Void, Never>?

    init() {
        let version = AppInfo.version
        let client = APIClient(baseURL: AppInfo.apiBase, tokens: TokenStore(), appVersion: version)
        api = client
        appVersion = version
        me = Resource("me", fetch: { try await client.me() }, parse: { Me($0) })
        home = Resource("home", fetch: { try await client.home() }, parse: { HomeData($0) })
        jadwal = Resource("jadwal", fetch: { try await client.jadwalWeek() }, parse: { JadwalData($0) })
        ujianAts = Resource("ujian.ats", fetch: { try await client.ujian("ats") }, parse: { UjianData($0) })
        ujianAas = Resource("ujian.aas", fetch: { try await client.ujian("aas") }, parse: { UjianData($0) })
        tugas = Resource("tugas", fetch: { try await client.tugas() }, parse: { TugasData($0) })

        client.onSessionEnded = { [weak self] in self?.handleSessionEnded() }
        client.onOutdated = { [weak self] min in self?.handleOutdated(min) }
        wire(me)
        wire(home)
        wire(jadwal)
        wire(ujianAts)
        wire(ujianAas)
        wire(tugas)
    }

    private func wire<T>(_ resource: Resource<T>) {
        resource.onError = { [weak self] error in
            if error.code == "credentials_changed" { self?.credentialsChanged = true }
        }
        resource.onChange = { [weak self] in self?.schedulePlatformSync() }
    }

    var isOwner: Bool { me.data?.isOwner ?? ownerHint }

    /// Ujian (ATS atau AAS) yang masa ujiannya sedang berjalan. Kuliah ditiadakan selama masa itu.
    var masaUjian: UjianData? {
        let now = Date()
        return [ujianAts.data, ujianAas.data].compactMap { $0 }.first { $0.sedangMasaUjian(now) }
    }

    func ujian(of type: String) -> Resource<UjianData> { type == "aas" ? ujianAas : ujianAts }

    // MARK: - Awal dan versi

    /// Di awal peluncuran: cek versi minimum, lalu ke Beranda bila ada sesi tersimpan.
    func boot() async {
        phase = .booting
        let started = Date()
        let fetched = try? await api.config()
        if let fetched { config = fetched }
        let remaining = 0.9 - Date().timeIntervalSince(started)
        if remaining > 0 { try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
        if let fetched, Fmt.bandingkanVersi(appVersion, fetched.minVersion) < 0 {
            blockedMessage = fetched.message
            phase = .blocked
            return
        }
        if api.hasSession() {
            phase = .loggedIn
            startAll(fresh: false)
        } else {
            phase = .loggedOut
        }
    }

    /// Versi di server mengikuti rilis Android, jadi ajakan memperbarui hanya muncul bila tautan iOS diisi.
    var updateAvailable: Bool {
        guard AppInfo.updateURL != nil, let config else { return false }
        return Fmt.bandingkanVersi(appVersion, config.latestVersion) < 0
    }

    var showUpdatePrompt: Bool { updateAvailable && settings.updateSeen != config?.latestVersion }

    func dismissUpdate() {
        if let v = config?.latestVersion { settings.setUpdateSeen(v) }
    }

    /// Dipanggil saat aplikasi dibuka kembali dari latar.
    func resume() async {
        guard phase != .booting else { return }
        if let c = try? await api.config() {
            config = c
            if phase != .blocked && Fmt.bandingkanVersi(appVersion, c.minVersion) < 0 {
                blockedMessage = c.message
                phase = .blocked
            }
        }
        schedulePlatformSync()
    }

    // MARK: - Masuk dan keluar

    /// Dipanggil layar masuk setelah OTP, login NIM, atau tautan berhasil.
    func onAuthenticated(_ r: AuthResult) {
        endedMessage = nil
        if !r.linked {
            phase = .linkPending
            return
        }
        ownerHint = r.isOwner ?? false
        credentialsChanged = false
        tab = 0
        phase = .loggedIn
        startAll(fresh: true)
    }

    private func startAll(fresh: Bool) {
        if fresh { resetResources() }
        Task { await me.start() }
        Task { await home.start() }
        Task { await jadwal.start() }
        Task { await ujianAts.start() }
        Task { await ujianAas.start() }
        Task { await tugas.start() }
        Task { await loadReminderPrefs() }
    }

    private func resetResources() {
        me.reset()
        home.reset()
        jadwal.reset()
        ujianAts.reset()
        ujianAas.reset()
        tugas.reset()
    }

    /// Menyegarkan semua data (tarik untuk segarkan di tab mana pun).
    func refreshAll() async {
        // Task tersendiri: permintaan tidak ikut batal bila gerakan tarik dihentikan oleh gambar ulang.
        await Task {
            async let a: Void = me.refresh()
            async let b: Void = home.refresh()
            async let c: Void = jadwal.refresh()
            async let d: Void = ujianAts.refresh()
            async let e: Void = ujianAas.refresh()
            async let f: Void = tugas.refresh()
            _ = await (a, b, c, d, e, f)
        }.value
    }

    func signOut() async {
        await api.logout()
        wipe()
        phase = .loggedOut
    }

    func deleteAccount(_ password: String) async throws {
        try await api.deleteMe(password)
        wipe()
        phase = .loggedOut
    }

    private func wipe() {
        cache.clear()
        resetResources()
        ownerHint = false
        credentialsChanged = false
    }

    /// Server mencabut sesi.
    private func handleSessionEnded() {
        if phase == .loggedOut { return }
        wipe()
        endedMessage = "Sesi Anda berakhir. Silakan masuk lagi."
        phase = .loggedOut
    }

    private func handleOutdated(_ minVersion: String?) {
        blockedMessage = minVersion.map { "Versi minimum sekarang \($0)." }
        phase = .blocked
    }

    /// Password kampus baru setelah berubah: masuk ulang dengan NIM yang sama lalu muat ulang data.
    func renewCredentials(_ password: String) async throws {
        guard let nim = me.data?.nim else {
            throw ApiError(status: 400, code: "bad_request", message: "NIM tidak diketahui.")
        }
        let r = try await api.loginNim(nim, password)
        ownerHint = r.isOwner ?? ownerHint
        credentialsChanged = false
        startAll(fresh: true)
    }

    func refreshProfile() async throws {
        me.setJSON(try await api.refreshProfile())
    }

    // MARK: - Pengingat dan widget

    /// Waktu pengingat tersimpan di server (dipakai juga bot WhatsApp); salinannya dipakai di perangkat ini.
    private func loadReminderPrefs() async {
        guard let j = try? await api.reminders() else { return }
        for kind in ["kuliah", "ujian", "tugas"] {
            guard let e = j.obj(kind), e.bool("custom") else { continue }
            let list = e.ints("offsets")
            if !list.isEmpty { settings.setOffsets(kind, list) }
        }
        schedulePlatformSync()
    }

    /// Disimpan ke server lebih dulu; bila gagal, tidak ada yang berubah.
    func setOffsets(_ kind: String, _ minutes: [Int]) async throws {
        let j = try await api.putReminders(kind, minutes)
        let saved = j.obj(kind)?.ints("offsets") ?? []
        settings.setOffsets(kind, saved.isEmpty ? minutes : saved)
        schedulePlatformSync()
    }

    /// Menyalakan meminta izin notifikasi lebih dulu; false (dan tetap mati) bila ditolak.
    func setNotif(_ kind: String, _ on: Bool) async -> Bool {
        if on {
            let allowed = await reminderScheduler.requestPermission()
            if !allowed { return false }
        }
        settings.setNotif(kind, on)
        schedulePlatformSync()
        return true
    }

    func setTheme(_ mode: ThemeMode) {
        settings.themeMode = mode
        schedulePlatformSync()
    }

    /// Menunggu sebentar supaya beberapa perubahan beruntun digabung menjadi satu pembaruan.
    func schedulePlatformSync() {
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if Task.isCancelled { return }
            await self?.pushPlatform()
        }
    }

    /// Mendorong data widget dan jadwal pengingat. Setelah keluar, keduanya dikosongkan.
    private func pushPlatform() async {
        // Saat masih memeriksa sesi, data lama dibiarkan.
        if phase == .booting { return }
        let now = Date()
        let ujian = [ujianAts.data, ujianAas.data].compactMap { $0 }.filter { $0.sourceSet }
        let loggedIn = phase == .loggedIn

        let widget = loggedIn
            ? PlatformData.widget(now: now, theme: settings.themeMode.rawValue, jadwal: jadwal.data, ujian: ujian, tugas: tugas.data)
            : nil
        WidgetRefresher.save(widget)

        var items: [Reminder] = []
        let kuliah = settings.notif("kuliah")
        let tugasOn = settings.notif("tugas")
        let ujianOn = settings.notif("ujian")
        if loggedIn && (kuliah || tugasOn || ujianOn) {
            items = PlatformData.reminders(
                now: now,
                kuliah: kuliah,
                tugas: tugasOn,
                ujian: ujianOn,
                jadwal: jadwal.data,
                daftarUjian: ujian,
                dataTugas: tugas.data,
                selangKuliah: settings.offsets("kuliah"),
                selangUjian: settings.offsets("ujian"),
                selangTugas: settings.offsets("tugas")
            )
        }
        await reminderScheduler.replace(with: items)
    }
}
