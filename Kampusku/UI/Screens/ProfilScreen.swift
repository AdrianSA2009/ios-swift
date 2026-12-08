import SwiftUI

struct ProfilScreen: View {
    @Environment(AppModel.self) var model
    @State var loading = false

    var body: some View {
        Group {
            if let me = model.me.data {
                content(me)
            } else {
                EmptyState(icon: "person", title: "Profil belum dimuat", message: "Sambungkan ke internet lalu coba lagi.")
                    .frame(maxHeight: .infinity)
            }
        }
        .layar()
        .navigationTitle("Profil")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ me: Me) -> some View {
        let semester = me.semesterLabel ?? me.semester.map { "\($0)" } ?? "-"
        let updated = model.me.savedAt.map { Fmt.umurData($0, Date()) } ?? "-"
        return ScrollView {
            VStack(spacing: 0) {
                Text(me.initials)
                    .gaya(AppFont.angkaBesar, AppColor.utama)
                    .frame(width: 84, height: 84)
                    .background(AppColor.aksen, in: Circle())
                    .accessibilityHidden(true)
                Text(me.name ?? me.nim)
                    .gaya(AppFont.judulBesar)
                    .multilineTextAlignment(.center)
                    .padding(.top, 16)
                Text("NIM \(me.nim)").gaya(AppFont.isi, AppColor.teksRedup).padding(.top, 4)
                RowGroup {
                    row("Kelas", me.kelas ?? "-")
                    RowDivider()
                    row("Semester", semester)
                    RowDivider()
                    row("Masuk dengan", me.loginMethod == "whatsapp" ? "WhatsApp" : "NIM")
                    RowDivider()
                    row("Profil diperbarui", updated)
                }
                .padding(.top, 24)
                AppButton(label: "Segarkan profil dari SIM", kind: .outline, loading: loading, loadingLabel: "Memperbarui...") {
                    Task { await refresh() }
                }
                .padding(.top, 16)
                Text("Kelas dan semester disimpan 7 hari. Segarkan bila ada perubahan di SILAM.")
                    .gaya(AppFont.isiKecil, AppColor.teksRedup)
                    .multilineTextAlignment(.center)
                    .padding(EdgeInsets(top: 14, leading: 12, bottom: 0, trailing: 12))
            }
            .padding(EdgeInsets(top: 8, leading: 16, bottom: 24, trailing: 16))
        }
    }

    private func row(_ key: String, _ value: String) -> some View {
        KeyValueRow(key: key, value: value)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 55)
    }

    private func refresh() async {
        loading = true
        defer { loading = false }
        do {
            try await model.refreshProfile()
            model.toast = Toast(text: "Profil diperbarui", success: true)
        } catch {
            model.toast = Toast(text: messageOf(error), actionLabel: "Coba lagi", action: { Task { await refresh() } })
        }
    }
}
