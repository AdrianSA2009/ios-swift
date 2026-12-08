import SwiftUI

struct PengaturanTab: View {
    @Environment(AppModel.self) var model
    @Environment(\.openURL) var openURL
    @State var busy = false
    @State var editing: ReminderKind?
    @State var confirmSignOut = false
    @State var confirmDelete = false
    @State var password = ""

    var body: some View {
        let me = model.me.data
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TabTitle(title: "Pengaturan").padding(.horizontal, -16)

                label("Akun")
                RowGroup {
                    InfoRow(title: "Profil", onTap: { model.path.append(.profil) }) { Chevron() }
                    RowDivider()
                    if me?.waLinked == true {
                        InfoRow(title: "WhatsApp terhubung") {
                            Pill(text: me?.waNumber.map { Fmt.nomorSamar($0) } ?? "Terhubung")
                        }
                    } else {
                        InfoRow(title: "Hubungkan WhatsApp", onTap: me == nil ? nil : { model.path.append(.waNumber(.link)) }) {
                            Pill(text: "Belum terhubung", warning: true)
                        }
                    }
                }

                label("Tampilan")
                Segmented(
                    options: ["Sistem", "Terang", "Gelap"],
                    selected: ThemeMode.allCases.firstIndex(of: model.settings.themeMode) ?? 0
                ) { i in
                    model.setTheme(ThemeMode.allCases[i])
                }

                label("Notifikasi")
                RowGroup {
                    reminderRow(.kuliah)
                    RowDivider()
                    reminderRow(.ujian)
                    RowDivider()
                    reminderRow(.tugas)
                }

                if model.isOwner {
                    label("Pemilik")
                    RowGroup {
                        InfoRow(title: "Kelola tautan jadwal ujian", onTap: { model.path.append(.kelolaUjian) }) { Chevron() }
                    }
                }

                label("Lainnya")
                RowGroup {
                    InfoRow(title: "Persetujuan awal", onTap: { model.path.append(.consent) }) { Chevron() }
                    RowDivider()
                    InfoRow(title: "Kebijakan privasi", onTap: { model.path.append(.kebijakan) }) { Chevron() }
                    RowDivider()
                    InfoRow(title: "Versi aplikasi", onTap: model.updateAvailable ? { model.path.append(.update) } : nil) {
                        if model.updateAvailable {
                            Pill(text: "Perbarui")
                        } else {
                            Text(model.appVersion).gaya(AppFont.isi, AppColor.teksRedup)
                        }
                    }
                }

                RowGroup {
                    InfoRow(title: "Keluar", onTap: { confirmSignOut = true })
                    RowDivider()
                    InfoRow(title: "Hapus data saya", danger: true, onTap: {
                        password = ""
                        confirmDelete = true
                    })
                }
                .padding(.top, 20)
            }
            .padding(EdgeInsets(top: 0, leading: 16, bottom: 24, trailing: 16))
        }
        .layar()
        .disabled(busy)
        .overlay {
            if busy {
                Color.black.opacity(0.26).ignoresSafeArea()
                ProgressView().tint(AppColor.utama)
            }
        }
        .sheet(item: $editing) { kind in
            ReminderTimesSheet(
                kind: kind,
                current: model.settings.offsets(kind.key),
                linkedToBot: model.me.data?.waLinked ?? false
            )
        }
        .alert("Keluar?", isPresented: $confirmSignOut) {
            Button("Batal", role: .cancel) {}
            Button("Keluar") {
                Task {
                    busy = true
                    await model.signOut()
                    busy = false
                }
            }
        } message: {
            Text("Anda perlu masuk lagi untuk melihat jadwal, ujian, dan tugas. Data tersimpan di perangkat ini akan dihapus.")
        }
        .alert("Hapus data saya?", isPresented: $confirmDelete) {
            SecureField("Password kampus", text: $password)
            Button("Batal", role: .cancel) { password = "" }
            Button("Hapus data", role: .destructive) { Task { await delete() } }
        } message: {
            Text("Akun Anda, kredensial tersimpan, dan semua sesi akan dihapus dari server. Tindakan ini tidak bisa dibatalkan. Masukkan password kampus untuk konfirmasi.")
        }
    }

    private func label(_ text: String) -> some View {
        Overline(text: text).padding(EdgeInsets(top: 22, leading: 4, bottom: 8, trailing: 4))
    }

    private func reminderRow(_ kind: ReminderKind) -> some View {
        InfoRow(
            title: kind.title,
            subtitle: Fmt.ringkasOffsets(model.settings.offsets(kind.key)),
            onTap: { editing = kind }
        ) {
            Toggle(kind.title, isOn: Binding(
                get: { model.settings.notif(kind.key) },
                set: { on in Task { await toggle(kind, on) } }
            ))
            .labelsHidden()
            .tint(AppColor.utama)
        }
    }

    private func toggle(_ kind: ReminderKind, _ on: Bool) async {
        let ok = await model.setNotif(kind.key, on)
        if !ok {
            model.toast = Toast(
                text: "Izin notifikasi belum diberikan. Aktifkan di Pengaturan iPhone agar pengingat bisa tampil.",
                actionLabel: "Buka pengaturan",
                action: {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            )
        }
    }

    private func delete() async {
        let pw = password
        password = ""
        if pw.isEmpty {
            model.toast = Toast(text: "Password wajib diisi untuk menghapus data.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            try await model.deleteAccount(pw)
        } catch {
            model.toast = Toast(text: messageOf(error))
        }
    }
}
