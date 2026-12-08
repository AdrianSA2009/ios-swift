import SwiftUI

struct TimeUnit: Hashable {
    let name: String
    let minutes: Int
}

/// Pilihan waktu pengingat satu jenis.
struct ReminderKind: Identifiable {
    let key: String
    let title: String
    let presets: [Int]
    let maxMinutes: Int
    let units: [TimeUnit]

    var id: String { key }

    private static let menit = TimeUnit(name: "menit", minutes: 1)
    private static let jam = TimeUnit(name: "jam", minutes: 60)
    private static let hari = TimeUnit(name: "hari", minutes: 1440)

    static let kuliah = ReminderKind(
        key: "kuliah", title: "Pengingat kuliah",
        presets: [180, 120, 60, 30, 15, 10], maxMinutes: 12 * 60, units: [menit, jam]
    )
    static let ujian = ReminderKind(
        key: "ujian", title: "Pengingat ujian",
        presets: [4320, 1440, 720, 180, 120, 60, 30], maxMinutes: 14 * 24 * 60, units: [menit, jam, hari]
    )
    static let tugas = ReminderKind(
        key: "tugas", title: "Pengingat tugas",
        presets: [10080, 4320, 1440, 720, 360, 180, 60], maxMinutes: 14 * 24 * 60, units: [menit, jam, hari]
    )
}

private let minMinutes = 5
private let maxCount = 6

/// Lembar bawah untuk memilih kapan pengingat dikirim. Tetap terbuka bila gagal disimpan.
struct ReminderTimesSheet: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    let kind: ReminderKind
    let linkedToBot: Bool

    @State var selected: Set<Int>
    @State var extra: [Int]
    @State var number = ""
    @State var unitIndex = 0
    @State var error: String?
    @State var busy = false

    init(kind: ReminderKind, current: [Int], linkedToBot: Bool) {
        self.kind = kind
        self.linkedToBot = linkedToBot
        _selected = State(initialValue: Set(current))
        _extra = State(initialValue: current.filter { !kind.presets.contains($0) })
    }

    private var options: [Int] {
        Set(kind.presets + extra).sorted(by: >)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(kind.title).gaya(AppFont.judulBesar).frame(maxWidth: .infinity)
                Text(linkedToBot
                     ? "Pilih kapan pengingat dikirim. Berlaku di aplikasi dan di bot WhatsApp Anda."
                     : "Pilih kapan pengingat dikirim sebelum acara dimulai.")
                    .gaya(AppFont.isi, AppColor.teksRedup)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                    ForEach(options, id: \.self) { m in chip(m) }
                }
                .padding(.top, 18)
                Text("Waktu sendiri").gaya(AppFont.isiKecilTebal).padding(.top, 18)
                HStack(spacing: 10) {
                    AppTextField(text: $number, hint: "45", keyboard: .numberPad)
                        .frame(width: 96)
                    Segmented(options: kind.units.map { $0.name }, selected: unitIndex) { unitIndex = $0 }
                }
                .padding(.top, 8)
                AppButton(label: "Tambah waktu", kind: .outline, height: 46) { add() }
                    .padding(.top, 10)
                if let error {
                    Text(error)
                        .gaya(AppFont.isiKecil, AppColor.galat)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                }
                AppButton(label: "Simpan", loading: busy, loadingLabel: "Menyimpan...", enabled: !selected.isEmpty) {
                    Task { await save() }
                }
                .padding(.top, 16)
            }
            .padding(EdgeInsets(top: 28, leading: 24, bottom: 20, trailing: 24))
        }
        .background(AppColor.permukaan.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func chip(_ m: Int) -> some View {
        let on = selected.contains(m)
        return Button {
            toggle(m)
        } label: {
            HStack(spacing: 6) {
                if on { Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)) }
                Text("\(Fmt.durasiSingkat(m)) sebelum").font(AppFont.isiKecilTebal).lineLimit(2)
            }
            .foregroundStyle(on ? AppColor.utama : AppColor.teks)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(on ? AppColor.aksen : AppColor.permukaan, in: Capsule())
            .overlay(Capsule().strokeBorder(on ? AppColor.utama : AppColor.tepi, lineWidth: on ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func toggle(_ m: Int) {
        error = nil
        if selected.contains(m) {
            selected.remove(m)
        } else if selected.count >= maxCount {
            error = "Paling banyak \(maxCount) waktu pengingat."
        } else {
            selected.insert(m)
        }
    }

    private func add() {
        guard let n = Int(number.trimmingCharacters(in: .whitespaces)), n > 0, n <= 100_000 else {
            error = "Isi angka yang valid."
            return
        }
        let minutes = n * kind.units[unitIndex].minutes
        if minutes < minMinutes {
            error = "Paling cepat \(minMinutes) menit sebelum."
        } else if minutes > kind.maxMinutes {
            error = "Paling lama \(Fmt.durasiSingkat(kind.maxMinutes)) sebelum."
        } else if !selected.contains(minutes) && selected.count >= maxCount {
            error = "Paling banyak \(maxCount) waktu pengingat."
        } else {
            error = nil
            if !kind.presets.contains(minutes) && !extra.contains(minutes) { extra.append(minutes) }
            selected.insert(minutes)
            number = ""
        }
    }

    private func save() async {
        busy = true
        error = nil
        do {
            try await model.setOffsets(kind.key, selected.sorted(by: >))
            dismiss()
        } catch {
            busy = false
            self.error = messageOf(error)
        }
    }
}
