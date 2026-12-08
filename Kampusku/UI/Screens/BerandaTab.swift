import SwiftUI

struct BerandaTab: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let res = model.home
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(Fmt.sapaan(Date())).gaya(AppFont.keterangan, AppColor.teksRedup)
                Text(model.me.data?.name ?? "Mahasiswa").gaya(AppFont.judulBesar)
                AgeLine(savedAt: res.savedAt, loading: res.loading && res.hasData, offline: res.offline)
                    .padding(.top, 6)
            }
            .padding(EdgeInsets(top: 14, leading: 20, bottom: 6, trailing: 20))
            ResourceView(resource: res) { data in
                HariIniCard(data: data, masaUjian: model.masaUjian)
            }
        }
        .layar()
    }
}

private struct HariIniCard: View {
    let data: HomeData
    /// Bila sedang masa ujian, bagian Kuliah diganti pemberitahuan.
    let masaUjian: UjianData?

    var body: some View {
        let now = Date()
        let tasks = Array((data.tasks ?? []).prefix(3))
        let exams = Array((data.exams ?? []).prefix(2))
        AppCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Hari ini").gaya(AppFont.judulBagian)
                    Spacer()
                    AppBadge(text: Fmt.tanggalSingkat(Fmt.todayWib(now)))
                }
                kuliah(now)
                if !tasks.isEmpty {
                    RowDivider()
                    section("Tugas dekat tenggat") {
                        ForEach(Array(tasks.enumerated()), id: \.offset) { _, t in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(t.name).gaya(AppFont.isiTebalKecil)
                                    Text(t.course).gaya(AppFont.keterangan, AppColor.teksRedup)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                AppBadge(text: Fmt.sisaWaktu(t.dueAt, now), tone: Fmt.segera(t.dueAt, now) ? .kuning : .hijau)
                            }
                        }
                    }
                }
                if !exams.isEmpty {
                    RowDivider()
                    section("Ujian terdekat") {
                        ForEach(Array(exams.enumerated()), id: \.offset) { _, e in
                            ujianRow(e, now)
                        }
                    }
                }
                if data.partial {
                    Text("Sebagian data belum bisa dimuat. Tarik ke bawah untuk mencoba lagi.")
                        .gaya(AppFont.keterangan, AppColor.peringatanTeks)
                }
            }
        }
    }

    @ViewBuilder private func kuliah(_ now: Date) -> some View {
        if let masaUjian {
            section("Kuliah") {
                Text("Sedang masa ujian \(masaUjian.type.uppercased()). Kuliah ditiadakan.")
                    .gaya(AppFont.isiKecil, AppColor.teksRedup)
            }
        } else if let classes = data.classes {
            section("Kuliah") {
                if classes.isEmpty {
                    Text("Tidak ada kuliah hari ini.").gaya(AppFont.isiKecil, AppColor.teksRedup)
                } else {
                    ForEach(Array(classes.enumerated()), id: \.offset) { _, s in
                        SesiRow(sesi: s, ongoing: s.berlangsung(now))
                    }
                }
            }
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Overline(text: title)
            content()
        }
    }

    private func ujianRow(_ e: UjianBeranda, _ now: Date) -> some View {
        let t = e.item.tanggal
        var parts: [String] = []
        if let t { parts.append(Fmt.tanggalSingkat(t)) }
        if let time = e.item.time {
            parts.append(Fmt.jamTitik(time.components(separatedBy: "-").first))
        }
        if let room = e.item.room { parts.append(room) }
        let countdown = t.flatMap { Fmt.hitungMundurHari($0, now) }
        let soon = t.map { Fmt.selisihHari($0, now) <= 1 } ?? false
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(e.type.uppercased()) · \(Fmt.namaTanpaKode(e.item.subject))").gaya(AppFont.isiTebalKecil)
                Text(parts.joined(separator: " · ")).gaya(AppFont.keterangan, AppColor.teksRedup)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let countdown {
                AppBadge(text: countdown, tone: soon ? .kuning : .hijau)
            }
        }
    }
}
