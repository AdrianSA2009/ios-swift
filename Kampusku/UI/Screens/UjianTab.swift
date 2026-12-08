import SwiftUI

struct UjianTab: View {
    @Environment(AppModel.self) var model
    @State var typeIndex = 0 // 0 = ATS, 1 = AAS
    @State var showPast = false

    var body: some View {
        let type = typeIndex == 0 ? "ats" : "aas"
        let res = model.ujian(of: type)
        VStack(alignment: .leading, spacing: 0) {
            TabTitle(title: "Ujian")
            Segmented(options: ["ATS", "AAS"], selected: typeIndex) { typeIndex = $0 }
                .padding(.horizontal, 16)
            AgeLine(savedAt: res.savedAt, loading: res.loading && res.hasData, offline: res.offline)
                .padding(EdgeInsets(top: 12, leading: 20, bottom: 6, trailing: 20))
            ResourceView(resource: res) { data in
                list(data, type)
            }
        }
        .layar()
    }

    @ViewBuilder private func list(_ data: UjianData, _ type: String) -> some View {
        if !data.sourceSet {
            EmptyState(
                icon: "doc.text",
                title: "Jadwal \(type.uppercased()) belum tersedia",
                message: "Jadwal ujian akan muncul di sini setelah dipublikasikan."
            )
            .padding(.top, 60)
        } else {
            let now = Date()
            let upcoming = data.sessions.filter { isUpcoming($0, now) }
            let past = data.sessions.filter { !isUpcoming($0, now) }
            if let semester = data.semester {
                Text("Semester \(semester)" + (data.kelas.map { " · \($0)" } ?? ""))
                    .gaya(AppFont.keterangan, AppColor.teksRedup)
                    .padding(.horizontal, 4)
            }
            if upcoming.isEmpty {
                EmptyState(
                    icon: "calendar.badge.checkmark",
                    title: "Tidak ada ujian mendatang",
                    message: "Semua ujian sudah lewat atau belum dijadwalkan untuk kelas Anda."
                )
                .padding(.vertical, 24)
            } else {
                ForEach(Array(upcoming.enumerated()), id: \.offset) { _, item in
                    UjianCard(item: item)
                }
            }
            if !past.isEmpty {
                LinkButton(label: showPast ? "Sembunyikan ujian yang sudah lewat" : "Tampilkan ujian yang sudah lewat") {
                    showPast.toggle()
                }
                .frame(maxWidth: .infinity)
                if showPast {
                    ForEach(Array(past.enumerated()), id: \.offset) { _, item in
                        UjianCard(item: item)
                    }
                }
            }
        }
    }

    private func isUpcoming(_ item: UjianItem, _ now: Date) -> Bool {
        guard let t = item.tanggal else { return false }
        return Fmt.selisihHari(t, now) >= 0
    }
}

private struct UjianCard: View {
    let item: UjianItem

    var body: some View {
        let now = Date()
        let t = item.tanggal
        let past = t.map { Fmt.selisihHari($0, now) < 0 } ?? false
        let countdown = t.flatMap { Fmt.hitungMundurHari($0, now) }
        let soon = t.map { Fmt.selisihHari($0, now) <= 1 } ?? false
        let tint = past ? AppColor.teksRedup : AppColor.utama
        AppCard(faded: past) {
            HStack(spacing: 14) {
                VStack(spacing: 0) {
                    if let t {
                        Text("\(Fmt.day(t))").gaya(AppFont.judulBagian, tint)
                        Text(Fmt.bulanSingkat(Fmt.month(t)).uppercased()).gaya(AppFont.keteranganTebal, tint)
                    } else {
                        Image(systemName: "calendar").foregroundStyle(tint)
                    }
                }
                .frame(width: 52, height: 56)
                .background(past ? AppColor.pemisah : AppColor.aksen, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.subject).gaya(AppFont.isiTebal)
                    if !subtitle.isEmpty {
                        Text(subtitle).gaya(AppFont.isiKecil, AppColor.teksRedup)
                    }
                    if past {
                        AppBadge(text: "Selesai", tone: .abu).padding(.top, 4)
                    } else if let countdown {
                        AppBadge(text: countdown, tone: soon ? .kuning : .hijau).padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        var parts: [String] = []
        if let t = item.tanggal { parts.append(Fmt.hariPenuh(Fmt.weekday(t))) }
        if let time = item.time { parts.append(Fmt.rentangJam(time)) }
        if let room = item.room, !room.isEmpty { parts.append(room) }
        return parts.joined(separator: " · ")
    }
}
