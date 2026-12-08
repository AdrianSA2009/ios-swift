import SwiftUI

/// Layar masuk tidak boleh tampil di pratinjau pengalih aplikasi: ditutup saat aplikasi tidak aktif.
/// iOS tidak menyediakan cara resmi untuk melarang screenshot.
private struct PrivacyCover: ViewModifier {
    @Environment(\.scenePhase) var scenePhase

    func body(content: Content) -> some View {
        content.overlay {
            if scenePhase != .active {
                BotLogo(size: 96).layar().frame(maxHeight: .infinity)
                    .background(AppColor.latar.ignoresSafeArea())
            }
        }
    }
}

extension View {
    func privasi() -> some View { modifier(PrivacyCover()) }
}

/// Kerangka layar masuk: judul, kalimat pengantar, isi yang bisa digulir, dan tombol utama di bawah.
struct AuthShell<Content: View, Bottom: View>: View {
    let title: String
    let lead: String
    @ViewBuilder var content: () -> Content
    @ViewBuilder var bottom: () -> Bottom

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).gaya(AppFont.judulLayar)
                    Text(lead).gaya(AppFont.isi, AppColor.teksRedup).padding(.top, 8)
                    VStack(alignment: .leading, spacing: 16, content: content).padding(.top, 24)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(EdgeInsets(top: 8, leading: 24, bottom: 16, trailing: 24))
            }
            .scrollDismissesKeyboard(.interactively)
            bottom().padding(EdgeInsets(top: 0, leading: 24, bottom: 16, trailing: 24))
        }
        .layar()
        .privasi()
    }
}

/// Kotak galat merah di atas isian.
struct ErrorBox: View {
    let message: String

    var body: some View {
        Text(message)
            .gaya(AppFont.isiKecil, AppColor.galat)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(AppColor.galatLatar, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AppColor.galatTepi, lineWidth: 1))
    }
}

struct ChooseLoginScreen: View {
    @Environment(AppModel.self) var model

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                BotLogo(size: 88).padding(.top, 72)
                Text("Masuk untuk melihat jadwal, ujian, dan tugas")
                    .gaya(AppFont.judulLayar)
                    .multilineTextAlignment(.center)
                    .padding(.top, 24)
                Text("Pilih cara masuk yang Anda pakai.")
                    .gaya(AppFont.isi, AppColor.teksRedup)
                    .padding(.top, 8)
                if let ended = model.endedMessage {
                    ErrorBox(message: ended).padding(.top, 16)
                }
                AppButton(label: "Masuk dengan WhatsApp") { model.path.append(.waNumber(.login)) }
                    .padding(.top, 32)
                AppButton(label: "Masuk dengan NIM", kind: .outline) { model.path.append(.nimLogin) }
                    .padding(.top, 12)
                Text("Masuk dengan WhatsApp hanya untuk nomor yang diizinkan pemilik bot.")
                    .gaya(AppFont.keterangan, AppColor.teksRedup)
                    .multilineTextAlignment(.center)
                    .padding(.top, 28)
            }
            .padding(.horizontal, 24)
        }
        .layar()
        .privasi()
    }
}

struct WaNumberScreen: View {
    @Environment(AppModel.self) var model
    let mode: WaMode

    @State var number = ""
    @State var busy = false
    @State var error: String?

    var body: some View {
        let link = mode == .link
        AuthShell(
            title: link ? "Hubungkan WhatsApp" : "Masuk dengan WhatsApp",
            lead: link
                ? "Agar bisa masuk lewat WhatsApp. Nomor harus sudah diizinkan pemilik bot. Kami kirim kode ke nomor ini."
                : "Masukkan nomor WhatsApp Anda. Kami kirim kode 6 digit ke nomor itu."
        ) {
            AppTextField(
                label: "Nomor WhatsApp",
                text: $number,
                hint: "812 3456 7890",
                errorText: error,
                helperText: "Hanya nomor yang diizinkan pemilik bot yang bisa memakai kode WhatsApp.",
                keyboard: .phonePad,
                contentType: .telephoneNumber,
                prefix: "+62",
                autofocus: true
            )
            .disabled(busy)
            .onChange(of: number) { _, _ in error = nil }
        } bottom: {
            AppButton(
                label: "Kirim kode",
                loading: busy,
                loadingLabel: "Mengirim...",
                enabled: !number.trimmingCharacters(in: .whitespaces).isEmpty
            ) {
                Task { await send() }
            }
        }
    }

    private func send() async {
        let full = Fmt.nomorLengkap(number)
        guard (10...15).contains(full.count) else {
            error = "Nomor WhatsApp tidak valid."
            return
        }
        busy = true
        error = nil
        defer { busy = false }
        do {
            let info = try await model.api.requestCode(full, mode: mode)
            model.path.append(.otp(number: full, info: info, mode: mode))
        } catch {
            self.error = messageOf(error)
        }
    }
}

struct OtpScreen: View {
    @Environment(AppModel.self) var model
    let number: String
    let info: OtpInfo
    let mode: WaMode

    @State var code = ""
    @State var left: Int
    @State var busy = false
    @State var error: String?

    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(number: String, info: OtpInfo, mode: WaMode) {
        self.number = number
        self.info = info
        self.mode = mode
        _left = State(initialValue: info.resendAfterSec)
    }

    var body: some View {
        let minutes = Int((Double(info.expiresInSec) / 60).rounded())
        AuthShell(
            title: "Masukkan kode",
            lead: "Kami mengirim kode 6 digit ke WhatsApp \(Fmt.nomorTampil(number)). Berlaku \(minutes) menit."
        ) {
            OtpBoxes(code: $code, hasError: error != nil, enabled: !busy) { _ in
                Task { await verify() }
            }
            if let error { Text(error).gaya(AppFont.keterangan, AppColor.galat) }
            if left > 0 {
                Text("Kirim ulang dalam \(left) dtk").gaya(AppFont.keterangan, AppColor.teksRedup)
            } else {
                LinkButton(label: "Kirim ulang kode") { Task { await resend() } }
            }
        } bottom: {
            AppButton(label: mode == .login ? "Verifikasi" : "Hubungkan", loading: busy, enabled: code.count == 6) {
                Task { await verify() }
            }
        }
        .onReceive(tick) { _ in if left > 0 { left -= 1 } }
    }

    private func resend() async {
        error = nil
        do {
            let fresh = try await model.api.requestCode(number, mode: mode)
            left = fresh.resendAfterSec
        } catch let e as ApiError {
            error = e.message
            if let wait = e.retryAfterSec { left = wait }
        } catch {
            self.error = messageOf(error)
        }
    }

    private func verify() async {
        guard code.count == 6, !busy else { return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            if mode == .login {
                let result = try await model.api.otpVerify(number, code)
                model.onAuthenticated(result)
            } else {
                try await model.api.waLinkVerify(number, code)
                model.path = []
                model.toast = Toast(text: "WhatsApp terhubung", success: true)
                await model.me.refresh()
            }
        } catch {
            self.error = messageOf(error)
            code = ""
        }
    }
}

/// Isian NIM dan password, dipakai layar masuk dan layar tautkan akun.
private struct NimForm: View {
    @Binding var nim: String
    @Binding var password: String
    let busy: Bool
    let submit: () -> Void

    var body: some View {
        AppTextField(label: "NIM", text: $nim, hint: "3312501001", keyboard: .asciiCapable, contentType: .username)
            .disabled(busy)
        AppTextField(
            label: "Password",
            text: $password,
            hint: "Masukkan password",
            secure: true,
            contentType: .password,
            onSubmit: submit
        )
        .disabled(busy)
    }
}

struct NimLoginScreen: View {
    @Environment(AppModel.self) var model
    @State var nim = ""
    @State var password = ""
    @State var busy = false
    @State var error: String?

    private var ready: Bool { !nim.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty }

    var body: some View {
        AuthShell(title: "Masuk dengan NIM", lead: "Pakai NIM dan password akun kampus Anda (Moodle, SIAP-PBL, SIM).") {
            if let error { ErrorBox(message: error) }
            NimForm(nim: $nim, password: $password, busy: busy) { Task { await login() } }
        } bottom: {
            AppButton(label: "Masuk", loading: busy, enabled: ready) { Task { await login() } }
        }
    }

    private func login() async {
        guard ready, !busy else { return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            let result = try await model.api.loginNim(nim.trimmingCharacters(in: .whitespaces), password)
            model.onAuthenticated(result)
        } catch {
            self.error = messageOf(error)
        }
    }
}

/// Setelah OTP benar untuk nomor yang belum tertaut: NIM dan password sekali saja.
struct LinkNimScreen: View {
    @Environment(AppModel.self) var model
    @State var nim = ""
    @State var password = ""
    @State var busy = false
    @State var error: String?

    private var ready: Bool { !nim.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty }

    var body: some View {
        AuthShell(title: "Hubungkan akun kampus", lead: "Sekali saja. Setelah ini Anda langsung masuk dengan WhatsApp.") {
            if let error { ErrorBox(message: error) }
            NimForm(nim: $nim, password: $password, busy: busy) { Task { await link() } }
            VStack(alignment: .leading, spacing: 4) {
                Text("Password Anda aman").gaya(AppFont.keteranganTebal, AppColor.utama)
                Text("Dikirim lewat koneksi terenkripsi, disimpan terenkripsi di server, dan tidak disimpan di HP ini.")
                    .gaya(AppFont.keterangan)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(AppColor.aksen, in: RoundedRectangle(cornerRadius: 14))
            LinkButton(label: "Batal dan keluar") { Task { await model.signOut() } }
                .disabled(busy)
        } bottom: {
            AppButton(label: "Hubungkan", loading: busy, enabled: ready) { Task { await link() } }
        }
    }

    private func link() async {
        guard ready, !busy else { return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            let result = try await model.api.link(nim.trimmingCharacters(in: .whitespaces), password)
            model.onAuthenticated(result)
        } catch {
            self.error = messageOf(error)
        }
    }
}

/// Password kampus berubah: minta password terbaru supaya data bisa diambil lagi.
struct CredentialsChangedScreen: View {
    @Environment(AppModel.self) var model
    @State var password = ""
    @State var busy = false
    @State var error: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Image(systemName: "lock")
                    .font(.system(size: 38))
                    .foregroundStyle(AppColor.peringatanTeks)
                    .frame(width: 88, height: 88)
                    .background(AppColor.peringatanLatar, in: Circle())
                    .padding(.top, 96)
                    .accessibilityHidden(true)
                Text("Password kampus berubah").gaya(AppFont.judulBesar).padding(.top, 20)
                Text("Password akun kampus Anda sudah tidak cocok. Masukkan password terbaru agar jadwal dan tugas tetap diperbarui.")
                    .gaya(AppFont.isi, AppColor.teksRedup)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
                AppTextField(
                    text: $password,
                    hint: "Password terbaru",
                    errorText: error,
                    secure: true,
                    contentType: .password,
                    onSubmit: { Task { await renew() } }
                )
                .disabled(busy)
                .padding(.top, 20)
                AppButton(label: "Perbarui", loading: busy, enabled: !password.isEmpty) { Task { await renew() } }
                    .padding(.top, 12)
                LinkButton(label: "Keluar dari aplikasi") { Task { await model.signOut() } }
                    .disabled(busy)
            }
            .padding(.horizontal, 24)
        }
        .layar()
        .privasi()
    }

    private func renew() async {
        guard !password.isEmpty, !busy else { return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            try await model.renewCredentials(password)
        } catch {
            self.error = messageOf(error)
        }
    }
}
