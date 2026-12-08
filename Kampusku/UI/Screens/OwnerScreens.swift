import SwiftUI

/// "1 Nov, 09.00" dari waktu server.
private func waktu(_ t: Date) -> String {
    let w = Fmt.toWib(t)
    return "\(Fmt.day(w)) \(Fmt.bulanSingkat(Fmt.month(w))), \(Fmt.jamWib(t))"
}

/// Perubahan yang menunggu kode step-up.
private struct PendingChange: Identifiable {
    let id = UUID()
    let actionLabel: String
    let successText: String
    let type: String
    let run: (String) async throws -> Void
}

private struct EditTarget: Identifiable {
    let type: String
    let current: String?
    var id: String { type }
}

private struct Question: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let confirmLabel: String
    var destructive = false
    let change: PendingChange
}

/// Menu pemilik: sumber jadwal ujian ATS/AAS. Setiap perubahan butuh kode step-up lewat WhatsApp.
struct KelolaUjianScreen: View {
    @Environment(AppModel.self) private var model

    @State private var sumber: [String: SumberUjian] = [:]
    @State private var riwayat: [RiwayatUjian] = []
    @State private var loading = true
    @State private var loadError: String?
    @State private var editing: EditTarget?
    /// Tautan baru yang menunggu lembar isian tertutup sebelum lembar kode dibuka.
    @State private var queued: PendingChange?
    @State private var pending: PendingChange?
    @State private var question: Question?

    init() {}

    var body: some View {
        Group {
            if loading {
                ProgressView().tint(AppColor.utama).frame(maxHeight: .infinity)
            } else if let loadError {
                EmptyState(
                    icon: "exclamationmark.circle",
                    title: "Tidak bisa dimuat",
                    message: loadError,
                    warning: true,
                    actionLabel: "Coba lagi",
                    action: { Task { await load() } }
                )
                .frame(maxHeight: .infinity)
            } else {
                list
            }
        }
        .layar()
        .navigationTitle("Tautan jadwal ujian")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .sheet(item: $editing, onDismiss: {
            pending = queued
            queued = nil
        }) { target in
            UbahTautanSheet(type: target.type, current: target.current) { link in
                let api = model.api
                let type = target.type
                queued = PendingChange(
                    actionLabel: "Simpan tautan",
                    successText: "Tautan \(type.uppercased()) disimpan",
                    type: type
                ) { token in try await api.ownerPut(type, link, stepUp: token) }
                editing = nil
            }
        }
        .sheet(item: $pending) { change in
            StepUpSheet(actionLabel: change.actionLabel) { token in
                pending = nil
                Task { await apply(change, token) }
            }
        }
        .alert(question?.title ?? "", isPresented: Binding(
            get: { question != nil },
            set: { if !$0 { question = nil } }
        ), presenting: question) { q in
            Button("Batal", role: .cancel) {}
            Button(q.confirmLabel, role: q.destructive ? .destructive : nil) { pending = q.change }
        } message: { q in
            Text(q.message)
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                sumberCard("ats")
                sumberCard("aas")
                Overline(text: "Riwayat perubahan").padding(EdgeInsets(top: 8, leading: 4, bottom: 0, trailing: 4))
                if riwayat.isEmpty {
                    Text("Belum ada perubahan.").gaya(AppFont.isiKecil, AppColor.teksRedup).padding(8)
                } else {
                    RowGroup {
                        ForEach(riwayat) { h in
                            riwayatRow(h)
                            RowDivider()
                        }
                    }
                }
            }
            .padding(EdgeInsets(top: 8, leading: 16, bottom: 24, trailing: 16))
        }
        .refreshable { await Task { await load() }.value }
    }

    private func riwayatRow(_ h: RiwayatUjian) -> some View {
        let subtitle = [waktu(h.at), h.by.map { Fmt.nomorSamar($0) }].compactMap { $0 }.joined(separator: " · ")
        return InfoRow(title: "\(h.type.uppercased()) · \(actionText(h))", subtitle: subtitle) {
            if h.oldLink != nil {
                LinkButton(label: "Kembalikan") { restore(h) }
            }
        }
    }

    private func actionText(_ h: RiwayatUjian) -> String {
        switch h.action {
        case "set": return h.oldLink == nil ? "tautan pertama disimpan" : "tautan diubah"
        case "delete": return "tautan dihapus"
        case "restore": return "tautan dikembalikan"
        default: return h.action
        }
    }

    private func sumberCard(_ type: String) -> some View {
        let s = sumber[type] ?? SumberUjian([:])
        let name = type.uppercased()
        return AppCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(name).gaya(AppFont.judulBesar)
                    Spacer()
                    Pill(text: s.isSet ? "Tersimpan" : "Belum disimpan", warning: !s.isSet)
                }
                if s.isSet {
                    Text("\(s.semester ?? "-") · \(s.totalSessions ?? 0) sesi").gaya(AppFont.judulKartu)
                    if let link = s.link {
                        Text(link.replacingOccurrences(of: "^https?://", with: "", options: .regularExpression))
                            .gaya(AppFont.isi, AppColor.teksRedup)
                            .lineLimit(1)
                    }
                    if let saved = s.savedAt {
                        Text("Disimpan \(waktu(saved))").gaya(AppFont.isiKecil, AppColor.teksRedup)
                    }
                    HStack(spacing: 10) {
                        AppButton(label: "Ubah", height: 46) { editing = EditTarget(type: type, current: s.link) }
                        AppButton(label: "Hapus", kind: .dangerOutline, height: 46) { remove(type) }
                    }
                    .padding(.top, 6)
                } else {
                    Text("Pengguna melihat \"Jadwal \(name) belum tersedia\" sampai tautan disimpan.")
                        .gaya(AppFont.isi, AppColor.teksRedup)
                    AppButton(label: "Tambah tautan", height: 46) { editing = EditTarget(type: type, current: nil) }
                        .padding(.top, 6)
                }
            }
        }
    }

    private func remove(_ type: String) {
        let api = model.api
        let name = type.uppercased()
        question = Question(
            title: "Hapus tautan \(name)?",
            message: "Jadwal \(name) tidak akan tampil di aplikasi sampai tautan baru disimpan. Bisa dikembalikan dari riwayat.",
            confirmLabel: "Hapus",
            destructive: true,
            change: PendingChange(actionLabel: "Hapus tautan", successText: "Tautan dihapus", type: type) { token in
                try await api.ownerDelete(type, stepUp: token)
            }
        )
    }

    private func restore(_ h: RiwayatUjian) {
        let api = model.api
        let id = h.id
        question = Question(
            title: "Kembalikan tautan lama?",
            message: "Tautan \(h.type.uppercased()) akan diganti dengan tautan sebelum perubahan ini.",
            confirmLabel: "Kembalikan",
            change: PendingChange(actionLabel: "Kembalikan tautan", successText: "Tautan dikembalikan", type: h.type) { token in
                try await api.ownerRestore(id, stepUp: token)
            }
        )
    }

    private func apply(_ change: PendingChange, _ token: String) async {
        do {
            try await change.run(token)
            model.toast = Toast(text: change.successText, success: true)
            await load()
            await model.ujian(of: change.type).refresh()
        } catch {
            model.toast = Toast(text: messageOf(error))
        }
    }

    private func load() async {
        loadError = nil
        do {
            let s = try await model.api.ownerSumber()
            let r = try await model.api.ownerRiwayat()
            sumber = [
                "ats": SumberUjian(s.obj("ats") ?? [:]),
                "aas": SumberUjian(s.obj("aas") ?? [:]),
            ]
            riwayat = r.list("entries").map { RiwayatUjian($0) }
        } catch {
            loadError = messageOf(error)
        }
        loading = false
    }
}

/// Isian tautan baru dengan pratinjau.
private struct UbahTautanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let type: String
    let current: String?
    let onSave: (String) -> Void

    @State private var link: String
    @State private var preview: PreviewUjian?
    @State private var error: String?
    @State private var busy = false

    init(type: String, current: String?, onSave: @escaping (String) -> Void) {
        self.type = type
        self.current = current
        self.onSave = onSave
        _link = State(initialValue: current ?? "")
    }

    private var trimmed: String { link.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var matches: Bool {
        guard let kind = preview?.kindInFile else { return true }
        return kind.lowercased() == type
    }

    var body: some View {
        let name = type.uppercased()
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 16) {
                        AppTextField(
                            label: "Tautan jadwal",
                            text: $link,
                            errorText: error,
                            helperText: "Hanya tautan https dari polibatam.id atau sharepoint.com.",
                            keyboard: .URL,
                            multiline: true
                        )
                        .onChange(of: link) { _, _ in
                            preview = nil
                            error = nil
                        }
                        AppButton(label: "Pratinjau", kind: .outline, loading: busy, loadingLabel: "Memeriksa...", height: 48, enabled: !trimmed.isEmpty) {
                            Task { await check() }
                        }
                        if let preview { result(preview, name) }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                AppButton(label: "Simpan", enabled: preview != nil && matches) { onSave(trimmed) }
                    .padding(16)
            }
            .layar()
            .navigationTitle(current == nil ? "Tambah tautan \(name)" : "Ubah tautan \(name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
            }
        }
    }

    private func result(_ p: PreviewUjian, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hasil pratinjau").gaya(AppFont.isiTebalKecil, AppColor.utama)
            KeyValueRow(key: "Jenis berkas", value: (p.kindInFile ?? name).uppercased())
            KeyValueRow(key: "Semester", value: p.semester ?? "-")
            KeyValueRow(key: "Jumlah sesi", value: "\(p.totalSessions ?? 0) sesi")
            Text(matches
                 ? "Tautan valid dan cocok dengan \(name)."
                 : "Berkas ini berjenis \((p.kindInFile ?? "").uppercased()), bukan \(name).")
                .gaya(AppFont.isiTebalKecil, matches ? AppColor.utama : AppColor.galat)
        }
        .padding(16)
        .background(AppColor.aksen, in: RoundedRectangle(cornerRadius: 20))
    }

    private func check() async {
        busy = true
        error = nil
        preview = nil
        defer { busy = false }
        let asked = trimmed
        do {
            let j = try await model.api.ownerPreview(type, asked)
            if asked == trimmed { preview = PreviewUjian(j) }
        } catch {
            self.error = messageOf(error)
        }
    }
}

/// Mengirim kode ke WhatsApp pemilik, lalu menukarnya dengan token step-up.
private struct StepUpSheet: View {
    @Environment(AppModel.self) private var model
    let actionLabel: String
    let onToken: (String) -> Void

    @State private var code = ""
    @State private var sent = false
    @State private var busy = false
    @State private var error: String?
    @State private var wait = 0

    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        let number = model.me.data?.waNumber.map { Fmt.nomorSamar($0) } ?? "Anda"
        ScrollView {
            VStack(spacing: 14) {
                Text("Konfirmasi dengan kode").gaya(AppFont.judulBesar)
                Text(sent
                     ? "Mengubah tautan berlaku untuk semua pengguna. Kami kirim kode ke WhatsApp \(number)."
                     : "Mengirim kode ke WhatsApp \(number)...")
                    .gaya(AppFont.isi, AppColor.teksRedup)
                    .multilineTextAlignment(.center)
                OtpBoxes(code: $code, hasError: error != nil, enabled: sent && !busy, fill: AppColor.latar)
                if let error {
                    Text(error).gaya(AppFont.isiKecil, AppColor.galat).multilineTextAlignment(.center)
                }
                if (sent && wait == 0) || (!sent && error != nil) {
                    LinkButton(label: "Kirim ulang kode") { Task { await send() } }
                        .disabled(busy)
                } else if sent {
                    Text("Kirim ulang dalam \(wait) dtk").gaya(AppFont.isi, AppColor.teksRedup)
                }
                AppButton(label: actionLabel, loading: busy && sent, enabled: code.count == 6) {
                    Task { await verify() }
                }
            }
            .padding(EdgeInsets(top: 28, leading: 24, bottom: 24, trailing: 24))
        }
        .background(AppColor.permukaan.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task { await send() }
        .onReceive(tick) { _ in if wait > 0 { wait -= 1 } }
    }

    private func send() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            try await model.api.stepUpRequest()
            sent = true
            wait = 60
        } catch {
            self.error = messageOf(error)
        }
    }

    private func verify() async {
        guard !busy else { return }
        busy = true
        error = nil
        do {
            let token = try await model.api.stepUpVerify(code)
            onToken(token)
        } catch {
            self.error = messageOf(error)
            busy = false
            code = ""
        }
    }
}
