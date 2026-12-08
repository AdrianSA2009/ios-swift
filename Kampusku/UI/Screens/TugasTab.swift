import SwiftUI

struct TugasTab: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let res = model.tugas
        VStack(alignment: .leading, spacing: 0) {
            TabTitle(title: "Tugas")
            AgeLine(savedAt: res.savedAt, loading: res.loading && res.hasData, offline: res.offline)
                .padding(EdgeInsets(top: 0, leading: 20, bottom: 6, trailing: 20))
            ResourceView(resource: res) { data in
                let tasks = data.tasks.sorted { $0.dueAt < $1.dueAt }
                if tasks.isEmpty {
                    EmptyState(icon: "checkmark.circle", title: "Tidak ada tugas", message: "Tidak ada tugas yang menunggu. Kerja bagus.")
                        .padding(.top, 80)
                } else {
                    ForEach(Array(tasks.enumerated()), id: \.offset) { _, task in
                        TugasCard(task: task)
                    }
                    Text("Pengumpulan tugas dilakukan di Moodle.")
                        .gaya(AppFont.keterangan, AppColor.teksRedup)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 6)
                }
            }
        }
        .layar()
    }
}

private struct TugasCard: View {
    @Environment(\.openURL) var openURL
    let task: TugasItem

    var body: some View {
        let now = Date()
        let urgent = Fmt.segera(task.dueAt, now)
        AppCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 8) {
                    Text(task.name).gaya(AppFont.isiTebal).frame(maxWidth: .infinity, alignment: .leading)
                    AppBadge(text: Fmt.sisaWaktu(task.dueAt, now), tone: urgent ? .kuning : .hijau)
                }
                Text(task.course).gaya(AppFont.isiKecil, AppColor.teksRedup).padding(.top, 4)
                Text("Tenggat \(Fmt.tenggatLabel(task.dueAt))")
                    .gaya(AppFont.keterangan, urgent ? AppColor.peringatanTeks : AppColor.teksRedup)
                    .padding(.top, 2)
                if let link = task.moodleUrl, let url = URL(string: link), url.scheme == "https" {
                    AppButton(label: "Buka di Moodle", kind: .outline, height: 44) { openURL(url) }
                        .padding(.top, 12)
                }
            }
        }
    }
}
