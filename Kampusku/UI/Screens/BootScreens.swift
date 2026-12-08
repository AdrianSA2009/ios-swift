import SwiftUI

/// Tampil saat memeriksa versi dan sesi tersimpan.
struct SplashScreen: View {
    var body: some View {
        VStack(spacing: 0) {
            BotLogo(size: 96)
            Text("Kampusku").gaya(AppFont.judulLayar).padding(.top, 20)
            Text("Jadwal, ujian, dan tugas kampus")
                .gaya(AppFont.isiKecil, AppColor.teksRedup)
                .padding(.top, 4)
            ProgressView().tint(AppColor.utama).padding(.top, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.latar.ignoresSafeArea())
    }
}

private struct UpdateLayout<Actions: View>: View {
    let message: String
    let note: String?
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 40))
                .foregroundStyle(AppColor.utama)
                .frame(width: 88, height: 88)
                .background(AppColor.aksen, in: RoundedRectangle(cornerRadius: 28))
                .accessibilityHidden(true)
            Text("Perbarui aplikasi").gaya(AppFont.judulLayar).padding(.top, 24)
            Text(message)
                .gaya(AppFont.isi, AppColor.teksRedup)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            if let note, !note.isEmpty {
                Text(note)
                    .gaya(AppFont.keterangan, AppColor.teksRedup)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }
            VStack(spacing: 8, content: actions).padding(.top, 28)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.latar.ignoresSafeArea())
    }
}

/// Ada versi baru yang boleh ditunda.
struct UpdateScreen: View {
    @Environment(AppModel.self) var model
    @Environment(\.openURL) var openURL
    var fromSettings = false

    var body: some View {
        let latest = model.config?.latestVersion ?? ""
        UpdateLayout(
            message: "Versi \(latest) sudah tersedia. Anda memakai versi \(model.appVersion). Unduh pembaruan untuk mendapat perbaikan dan fitur terbaru.",
            note: model.config?.message
        ) {
            AppButton(label: "Unduh pembaruan", enabled: AppInfo.updateURL != nil) {
                if let url = AppInfo.updateURL { openURL(url) }
            }
            LinkButton(label: "Nanti saja") {
                if fromSettings {
                    model.path = []
                } else {
                    model.dismissUpdate()
                }
            }
        }
    }
}

/// Versi aplikasi di bawah minimum: tidak bisa dilewati.
struct BlockedScreen: View {
    @Environment(AppModel.self) var model
    @Environment(\.openURL) var openURL

    var body: some View {
        UpdateLayout(
            message: "Versi aplikasi ini sudah terlalu lama dan tidak bisa dipakai lagi. Pasang versi terbaru untuk melanjutkan.",
            note: model.blockedMessage
        ) {
            if let url = AppInfo.updateURL {
                AppButton(label: "Unduh pembaruan") { openURL(url) }
            }
            LinkButton(label: "Periksa lagi") { Task { await model.boot() } }
        }
    }
}

/// Persetujuan awal: apa yang disimpan, untuk apa, dan cara menghapusnya.
struct ConsentScreen: View {
    @Environment(AppModel.self) var model
    /// Dibuka dari Pengaturan: hanya untuk dibaca.
    var readOnly = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    BotLogo(size: 64)
                    Text("Sebelum mulai").gaya(AppFont.judulLayar).padding(.top, 12)
                    Text("Aplikasi ini memakai akun kampus Anda. Ini yang kami simpan dan alasannya.")
                        .gaya(AppFont.isi, AppColor.teksRedup)
                        .padding(.bottom, 12)
                    point("Yang disimpan", "NIM, nama, kelas, nomor WhatsApp (bila dihubungkan), dan kredensial kampus yang terenkripsi di server.")
                    point("Untuk apa", "Menampilkan jadwal, ujian, dan tugas, serta mengirim kode masuk lewat WhatsApp.")
                    point("Menghapus data", "Kapan saja lewat Pengaturan > Hapus data saya. Tanpa analitik perilaku dan tanpa iklan.")
                }
                .padding(EdgeInsets(top: 36, leading: 24, bottom: 16, trailing: 24))
            }
            VStack(spacing: 4) {
                LinkButton(label: "Baca kebijakan privasi", underline: true) { model.path.append(.kebijakan) }
                AppButton(label: readOnly ? "Tutup" : "Setuju dan lanjut") {
                    if readOnly {
                        model.path = []
                    } else {
                        model.settings.giveConsent()
                    }
                }
            }
            .padding(EdgeInsets(top: 0, leading: 24, bottom: 16, trailing: 24))
        }
        .layar()
    }

    private func point(_ title: String, _ body: String) -> some View {
        AppCard(padding: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).gaya(AppFont.isiTebalKecil)
                Text(body).gaya(AppFont.isiKecil, AppColor.teksRedup)
            }
        }
    }
}

struct KebijakanScreen: View {
    private static let bagian: [(judul: String, isi: String)] = [
        ("Siapa kami", "Aplikasi ini dikelola oleh pemilik bot kampus untuk membantu mahasiswa melihat jadwal kuliah, jadwal ujian, dan tugas. Ini bukan layanan resmi kampus. Kontak: pemilik bot lewat WhatsApp."),
        ("Data yang kami simpan", "NIM, nama, kelas, dan semester di server kami. NIM dan password kampus Anda disimpan terenkripsi di server untuk masuk ke Moodle, SIAP-PBL, dan SIM atas nama Anda. Nomor WhatsApp hanya bila Anda menghubungkannya. Informasi sesi (nama perangkat, waktu terakhir dipakai). Di HP Anda: jadwal, ujian, tugas yang terakhir diambil, dan token masuk."),
        ("Password Anda", "Password hanya dikirim ke server lewat koneksi terenkripsi (HTTPS) saat Anda masuk atau menghubungkan akun. Password tidak disimpan di HP dan tidak ditulis ke catatan sistem. Di server, password disimpan terenkripsi dan hanya dipakai untuk masuk ke layanan kampus atas nama Anda."),
        ("Kode lewat WhatsApp", "Bila Anda masuk dengan WhatsApp, kami mengirim kode ke nomor Anda lewat nomor bot. Hanya nomor yang diizinkan pemilik bot yang dikirimi kode. Kode berlaku 5 menit."),
        ("Berapa lama data disimpan", "Data akun dan kredensial: sampai Anda keluar dari bot (.logout), memakai Hapus data saya di Pengaturan, atau meminta penghapusan. Sesi: sampai Anda keluar atau sesi dicabut. Data di HP: sampai Anda keluar atau menghapus aplikasi."),
        ("Hak Anda", "Anda dapat mengetahui, memperbaiki, atau menghapus data Anda. Cara tercepat menghapus: Pengaturan > Hapus data saya, atau ketik .logout di bot WhatsApp. Untuk permintaan lain, hubungi pemilik bot."),
        ("Keamanan", "Kami memakai koneksi terenkripsi, menyimpan kredensial terenkripsi, membatasi percobaan masuk, dan menyimpan token Anda di penyimpanan aman perangkat. Bila Anda curiga akun dipakai orang lain, keluar dari aplikasi dan ganti password kampus Anda."),
        ("Tanpa iklan dan analitik", "Kami tidak memakai analitik perilaku, tidak menampilkan iklan, dan tidak menjual atau membagikan data Anda kepada pihak lain."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(Self.bagian, id: \.judul) { b in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(b.judul).gaya(AppFont.isiTebal).accessibilityAddTraits(.isHeader)
                        Text(b.isi).gaya(AppFont.isi, AppColor.teksRedup)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 8, leading: 24, bottom: 32, trailing: 24))
        }
        .layar()
        .navigationTitle("Kebijakan privasi")
        .navigationBarTitleDisplayMode(.inline)
    }
}
