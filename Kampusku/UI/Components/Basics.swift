import SwiftUI

/// Kartu: permukaan, garis tepi 1, sudut 16.
struct AppCard<Content: View>: View {
    var padding: CGFloat = 16
    var faded = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.permukaan, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(AppColor.tepi, lineWidth: 1))
            .opacity(faded ? 0.65 : 1)
    }
}

enum BadgeTone {
    case hijau, kuning, abu
}

/// Lencana kecil (sisa waktu, "Berlangsung", "Selesai").
struct AppBadge: View {
    let text: String
    var tone: BadgeTone = .hijau

    private var colors: (Color, Color) {
        switch tone {
        case .hijau: return (AppColor.aksen, AppColor.utama)
        case .kuning: return (AppColor.peringatanLatar, AppColor.peringatanTeks)
        case .abu: return (AppColor.pemisah, AppColor.teksRedup)
        }
    }

    var body: some View {
        Text(text)
            .gaya(AppFont.keteranganTebal, colors.1)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(colors.0, in: RoundedRectangle(cornerRadius: 10))
            .fixedSize()
    }
}

/// Pil status yang lebih besar (Pengaturan dan menu pemilik).
struct Pill: View {
    let text: String
    var warning = false

    var body: some View {
        Text(text)
            .gaya(AppFont.isiKecilTebal, warning ? AppColor.peringatanTeks : AppColor.utama)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(warning ? AppColor.peringatanLatar : AppColor.aksen, in: Capsule())
    }
}

/// Label bagian huruf besar kecil.
struct Overline: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .tracking(0.88)
            .gaya(AppFont.overline, AppColor.teksRedup)
            .accessibilityAddTraits(.isHeader)
    }
}

/// "• Diperbarui 25 menit lalu"; titik kuning bila memakai data tersimpan.
struct AgeLine: View {
    let savedAt: Date?
    let loading: Bool
    let offline: Bool

    var body: some View {
        let text = loading ? "Memperbarui…" : savedAt.map { "Diperbarui \(Fmt.umurData($0, Date()))" } ?? ""
        if !text.isEmpty {
            HStack(spacing: 6) {
                Circle()
                    .fill(offline ? AppColor.peringatanTeks : AppColor.fokus)
                    .frame(width: 6, height: 6)
                Text(text).gaya(AppFont.keterangan, AppColor.teksRedup)
            }
        }
    }
}

/// Keadaan kosong atau galat: ikon bulat, judul, penjelasan, dan tombol opsional.
struct EmptyState: View {
    let icon: String
    let title: String
    let message: String
    var warning = false
    var actionLabel: String? = nil
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: icon)
                .font(.system(size: 28))
                .foregroundStyle(warning ? AppColor.peringatanTeks : AppColor.utama)
                .frame(width: 64, height: 64)
                .background(warning ? AppColor.peringatanLatar : AppColor.aksen, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .gaya(AppFont.judulBagian)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
            Text(message)
                .gaya(AppFont.isiKecil, AppColor.teksRedup)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            if let actionLabel {
                AppButton(label: actionLabel, action: action)
                    .frame(width: 220)
                    .padding(.top, 20)
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }
}

/// Baris Pengaturan: judul di kiri, nilai atau panah di kanan.
struct InfoRow<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var danger = false
    var onTap: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            if let onTap {
                Button(action: onTap) { labels }.buttonStyle(.plain)
            } else {
                labels
            }
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 55)
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).gaya(AppFont.judulKartu, danger ? AppColor.galat : AppColor.teks)
            if let subtitle { Text(subtitle).gaya(AppFont.keterangan, AppColor.teksRedup) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

extension InfoRow where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, danger: Bool = false, onTap: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, danger: danger, onTap: onTap) { EmptyView() }
    }
}

struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .foregroundStyle(AppColor.teksRedup)
            .accessibilityHidden(true)
    }
}

/// Kelompok baris dalam satu kartu.
struct RowGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0, content: content)
            .background(AppColor.permukaan, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(AppColor.tepi, lineWidth: 1))
    }
}

struct RowDivider: View {
    var body: some View {
        Rectangle().fill(AppColor.pemisah).frame(height: 1)
    }
}

/// Label redup di kiri, nilai tebal rata kanan.
struct KeyValueRow: View {
    let key: String
    let value: String

    var body: some View {
        HStack(spacing: 16) {
            Text(key).gaya(AppFont.isian, AppColor.teksRedup)
            Spacer(minLength: 0)
            Text(value).gaya(AppFont.judulKartu).multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Satu sesi kuliah: jam di kiri, garis hijau, lalu nama dan rincian.
struct SesiRow: View {
    let sesi: Sesi
    var big = false
    var ongoing = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(Fmt.jamTitik(sesi.start)).gaya(AppFont.isiKecilTebal)
                Text(Fmt.jamTitik(sesi.end)).gaya(AppFont.keterangan, AppColor.teksRedup)
            }
            .frame(minWidth: 46, alignment: .leading)
            RoundedRectangle(cornerRadius: 2)
                .fill(AppColor.utama)
                .frame(width: 3, height: 36)
                .padding(.trailing, 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(sesi.subject).gaya(big ? AppFont.isiTebal : AppFont.isiTebalKecil)
                if !sesi.detail.isEmpty {
                    Text(sesi.detail).gaya(AppFont.keterangan, AppColor.teksRedup)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if ongoing {
                AppBadge(text: "Berlangsung").padding(.leading, 8)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Judul layar tab.
struct TabTitle<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack {
            Text(title).gaya(AppFont.judulLayar).accessibilityAddTraits(.isHeader)
            Spacer()
            trailing()
        }
        .frame(minHeight: 44)
        .padding(EdgeInsets(top: 12, leading: 20, bottom: 8, trailing: 8))
    }
}

extension TabTitle where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

/// Menampilkan satu `Resource`: skeleton saat belum ada data, layar galat bila gagal tanpa data lama, dan isi
/// yang bisa ditarik untuk disegarkan (dengan pita offline) bila ada data.
struct ResourceView<T, Content: View>: View {
    @Environment(AppModel.self) var model
    let resource: Resource<T>
    @ViewBuilder let content: (T) -> Content

    var body: some View {
        if let data = resource.data {
            VStack(spacing: 0) {
                if resource.offline {
                    Text("Tidak ada koneksi. Menampilkan data tersimpan.")
                        .gaya(AppFont.labelKecil, AppColor.peringatanTeks)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(AppColor.peringatanLatar)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) { content(data) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(EdgeInsets(top: 6, leading: 16, bottom: 24, trailing: 16))
                }
                .refreshable { await model.refreshAll() }
            }
        } else if let error = resource.error {
            let down = error is NetworkError || ((error as? ApiError)?.status ?? 0) >= 500
            EmptyState(
                icon: down ? "icloud.slash" : "exclamationmark.circle",
                title: down ? "Server sedang tidak tersedia" : "Data belum bisa dimuat",
                message: down ? "Kami tidak bisa terhubung ke server. Coba lagi sebentar lagi." : messageOf(error),
                warning: true,
                actionLabel: "Coba lagi",
                action: { Task { await resource.refresh() } }
            )
            .frame(maxHeight: .infinity)
        } else {
            SkeletonList()
        }
    }
}

/// Kotak abu-abu berdenyut pelan untuk keadaan memuat.
struct SkeletonList: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var dim = false

    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<3, id: \.self) { _ in
                AppCard {
                    VStack(alignment: .leading, spacing: 10) {
                        bar(180, 14)
                        bar(120, 11)
                        bar(160, 11)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Memuat")
    }

    private func bar(_ width: CGFloat, _ height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 6).fill(AppColor.skeleton).frame(width: width, height: height)
    }
}

/// Logo Kampusku: maskot Toga (sama dengan ikon aplikasi).
struct BotLogo: View {
    var size: CGFloat = 96

    var body: some View {
        Canvas { context, canvas in
            let k = canvas.width / 96
            context.scaleBy(x: k, y: k)
            context.translateBy(x: 50, y: 55)
            context.rotate(by: .degrees(8))

            let biru = Color(hex: 0x2F46F0), kuning = Color(hex: 0xFFD23F), tinta = Color(hex: 0x171C45)
            context.fill(Path(roundedRect: CGRect(x: -36, y: -30, width: 72, height: 66), cornerRadius: 24), with: .color(biru))

            var topi = Path()
            topi.addLines([CGPoint(x: -28, y: -36), CGPoint(x: 0, y: -50), CGPoint(x: 28, y: -36), CGPoint(x: 0, y: -22)])
            topi.closeSubpath()
            topi.move(to: CGPoint(x: 28, y: -36))
            topi.addLine(to: CGPoint(x: 28, y: -16))
            context.stroke(topi, with: .color(kuning), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))

            var senyum = Path()
            senyum.move(to: CGPoint(x: -11, y: 16))
            senyum.addQuadCurve(to: CGPoint(x: 11, y: 16), control: CGPoint(x: 0, y: 26))
            context.stroke(senyum, with: .color(.white), style: StrokeStyle(lineWidth: 5, lineCap: .round))

            for x in [CGFloat(-13), 13] {
                context.fill(Path(ellipseIn: CGRect(x: x - 8, y: -8, width: 16, height: 16)), with: .color(.white))
                context.fill(Path(ellipseIn: CGRect(x: x - 3, y: -3, width: 8, height: 8)), with: .color(tinta))
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Logo Kampusku")
    }
}

struct ToastView: View {
    let toast: Toast
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if toast.success {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(hex: 0x7FE0A8))
            }
            Text(toast.text).gaya(AppFont.isiKecil, .white)
            if let label = toast.actionLabel {
                Button {
                    toast.action?()
                    dismiss()
                } label: {
                    Text(label).gaya(AppFont.isiKecilTebal, Color(hex: 0x7FE0A8)).frame(minHeight: 32)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(hex: 0x0F1D17), in: RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal, 16)
        .task(id: toast.id) {
            try? await Task.sleep(nanoseconds: toast.actionLabel == nil ? 3_000_000_000 : 5_000_000_000)
            if !Task.isCancelled { dismiss() }
        }
    }
}
