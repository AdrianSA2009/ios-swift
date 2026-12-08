import SwiftUI

struct JadwalTab: View {
    @Environment(AppModel.self) var model
    @State var mode = 0 // 0 = Hari, 1 = Seminggu
    @State var picked: Int? // 1...7; nil = hari ini

    var body: some View {
        let res = model.jadwal
        if let ujian = model.masaUjian, let r = ujian.rentang {
            sedangUjian(ujian.type.uppercased(), r.start, r.end)
        } else {
            let today = Fmt.todayWib(Date())
            let monday = Fmt.addDays(today, 1 - Fmt.weekday(today))
            let selected = picked ?? Fmt.weekday(today)
            VStack(alignment: .leading, spacing: 0) {
                TabTitle(title: "Jadwal") {
                    Button {
                        model.path.append(.cariJadwal)
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(AppColor.teks)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Cari mata kuliah")
                }
                // Deretan hari disembunyikan saat memilih Seminggu.
                if mode == 0 {
                    HStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { i in
                            hariChip(Fmt.addDays(monday, i), selected)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                HStack {
                    Text(mode == 0 ? Fmt.tanggalPenuh(Fmt.addDays(monday, selected - 1)) : pekanLabel(monday))
                        .gaya(AppFont.judulBagian)
                    Spacer()
                    Segmented(options: ["Hari", "Seminggu"], selected: mode, expanded: false, compact: true) { i in
                        withAnimation(.easeInOut(duration: 0.28)) { mode = i }
                    }
                }
                .padding(EdgeInsets(top: 18, leading: 20, bottom: 4, trailing: 20))
                AgeLine(savedAt: res.savedAt, loading: res.loading && res.hasData, offline: res.offline)
                    .padding(EdgeInsets(top: 4, leading: 20, bottom: 6, trailing: 20))
                ResourceView(resource: res) { data in
                    if mode == 0 {
                        harian(data, selected, isToday: selected == Fmt.weekday(today))
                    } else {
                        mingguan(data)
                    }
                }
            }
            .layar()
        }
    }

    private func pekanLabel(_ monday: Date) -> String {
        let sunday = Fmt.addDays(monday, 6)
        let m1 = Fmt.month(monday)
        let m2 = Fmt.month(sunday)
        if m1 == m2 {
            return "Pekan \(Fmt.day(monday))–\(Fmt.day(sunday)) \(Fmt.bulanPenuh(m2))"
        }
        return "Pekan \(Fmt.day(monday)) \(Fmt.bulanSingkat(m1))–\(Fmt.day(sunday)) \(Fmt.bulanSingkat(m2))"
    }

    private func hariChip(_ date: Date, _ selected: Int) -> some View {
        let weekday = Fmt.weekday(date)
        let on = weekday == selected
        return Button {
            picked = weekday
        } label: {
            VStack(spacing: 2) {
                Text(Fmt.hariSingkat(weekday)).gaya(AppFont.keterangan, on ? AppColor.onUtama : AppColor.teksRedup)
                Text("\(Fmt.day(date))").gaya(AppFont.isiTebal, on ? AppColor.onUtama : AppColor.teks)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(on ? AppColor.utama : AppColor.permukaan, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(on ? AppColor.utama : AppColor.tepi, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Fmt.hariPenuh(weekday)) \(Fmt.day(date))")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private func harian(_ data: JadwalData, _ selected: Int, isToday: Bool) -> some View {
        let sesi = data.sesiHari(Fmt.hariPenuh(selected))
        if sesi.isEmpty {
            EmptyState(
                icon: "calendar.badge.checkmark",
                title: "Tidak ada kuliah",
                message: "\(Fmt.hariPenuh(selected)) tidak ada kuliah. Selamat beristirahat."
            )
            .padding(.top, 40)
        } else {
            ForEach(Array(sesi.enumerated()), id: \.offset) { _, s in
                AppCard { SesiRow(sesi: s, big: true, ongoing: isToday && s.berlangsung(Date())) }
            }
        }
    }

    @ViewBuilder private func mingguan(_ data: JadwalData) -> some View {
        if data.days.allSatisfy({ $0.sessions.isEmpty }) {
            EmptyState(
                icon: "calendar.badge.checkmark",
                title: "Belum ada jadwal",
                message: "Jadwal kuliah untuk kelas Anda belum tersedia."
            )
        } else {
            ForEach(Array(data.days.enumerated()), id: \.offset) { _, h in
                if !h.sessions.isEmpty {
                    Overline(text: h.day).padding(EdgeInsets(top: 10, leading: 4, bottom: 0, trailing: 4))
                    ForEach(Array(h.sessions.enumerated()), id: \.offset) { _, s in
                        AppCard { SesiRow(sesi: s, big: true) }
                    }
                }
            }
        }
    }

    /// Selama masa ujian kuliah ditiadakan.
    private func sedangUjian(_ type: String, _ start: Date, _ end: Date) -> some View {
        let a = "\(Fmt.day(start)) \(Fmt.bulanSingkat(Fmt.month(start)))"
        let b = "\(Fmt.day(end)) \(Fmt.bulanSingkat(Fmt.month(end)))"
        return VStack(alignment: .leading, spacing: 0) {
            TabTitle(title: "Jadwal")
            EmptyState(
                icon: "square.and.pencil",
                title: "Sedang masa ujian \(type)",
                message: "Kuliah ditiadakan selama ujian (\(a) sampai \(b)). Jadwal kuliah muncul lagi setelah ujian selesai.",
                actionLabel: "Lihat jadwal ujian",
                action: { model.tab = 2 }
            )
            .frame(maxHeight: .infinity)
        }
        .layar()
    }
}

/// Pencarian nama mata kuliah di seluruh pekan; hanya memakai data jadwal yang sudah dimuat.
struct CariJadwalScreen: View {
    @Environment(AppModel.self) var model
    @State var query = ""

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let results = model.jadwal.data?.cari(query) ?? []
        ScrollView {
            VStack(spacing: 10) {
                AppTextField(text: $query, hint: "Cari mata kuliah", autofocus: true)
                if trimmed.isEmpty {
                    EmptyState(icon: "magnifyingglass", title: "Cari mata kuliah", message: "Ketik nama mata kuliah untuk melihat hari dan jamnya.")
                } else if results.isEmpty {
                    EmptyState(icon: "magnifyingglass", title: "Tidak ditemukan", message: "Tidak ada mata kuliah yang cocok dengan \"\(trimmed)\".")
                } else {
                    ForEach(Array(results.enumerated()), id: \.offset) { _, hit in
                        AppCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Overline(text: hit.day)
                                SesiRow(sesi: hit.sesi, big: true)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .layar()
        .navigationTitle("Cari")
        .navigationBarTitleDisplayMode(.inline)
    }
}
