import SwiftUI

enum ButtonKind {
    case primary, outline, danger, dangerOutline, text
}

/// Tombol dari desain: tinggi 52, sudut 14. `loading` menampilkan spinner dan menolak ketukan.
struct AppButton: View {
    let label: String
    var kind: ButtonKind = .primary
    var loading = false
    var loadingLabel = "Memverifikasi..."
    var height: CGFloat = 52
    var enabled = true
    let action: () -> Void

    private var background: Color {
        switch kind {
        case .primary: return AppColor.utama
        case .danger: return AppColor.galat
        case .outline, .dangerOutline: return AppColor.permukaan
        case .text: return .clear
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary, .danger: return AppColor.onUtama
        case .outline, .text: return AppColor.utama
        case .dangerOutline: return AppColor.galat
        }
    }

    private var border: Color {
        switch kind {
        case .outline: return AppColor.utama
        case .dangerOutline: return AppColor.galatTepi
        default: return .clear
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if loading { ProgressView().tint(foreground) }
                Text(loading ? loadingLabel : label)
                    .font(kind == .text ? AppFont.isiTebalKecil : AppFont.isiTebal)
                    .lineLimit(1)
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: kind == .text ? 48 : height)
            .background(background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(border, lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(!enabled || loading)
        .opacity(!enabled && !loading ? 0.4 : 1)
    }
}

/// Tombol teks hijau.
struct LinkButton: View {
    let label: String
    var underline = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .underline(underline)
                .gaya(AppFont.isiTebalKecil, AppColor.utama)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

/// Isian dari desain: label di atas, kotak 52 dengan sudut 14; garis hijau saat fokus, merah bila galat.
struct AppTextField: View {
    var label: String? = nil
    @Binding var text: String
    var hint = ""
    var errorText: String? = nil
    var helperText: String? = nil
    var secure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil
    var prefix: String? = nil
    var multiline = false
    var autofocus = false
    var onSubmit: () -> Void = {}

    @State var revealed = false
    @FocusState var focused: Bool

    private var borderColor: Color {
        if errorText != nil { return AppColor.galat }
        return focused ? AppColor.fokus : AppColor.tepi
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label { Text(label).gaya(AppFont.isiKecilTebal) }
            HStack(spacing: 12) {
                if let prefix { Text(prefix).gaya(AppFont.isiTebal) }
                field
                    .font(AppFont.isian)
                    .foregroundStyle(AppColor.teks)
                    .tint(AppColor.fokus)
                    .keyboardType(keyboard)
                    .textContentType(contentType)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .onSubmit(onSubmit)
                    .accessibilityLabel(label ?? hint)
                if secure {
                    Button {
                        revealed.toggle()
                    } label: {
                        Image(systemName: revealed ? "eye.slash" : "eye")
                            .foregroundStyle(AppColor.teksRedup)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(revealed ? "Sembunyikan password" : "Tampilkan password")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, secure ? 4 : 16)
            .padding(.vertical, multiline ? 14 : 0)
            .frame(minHeight: 52)
            .background(AppColor.permukaan, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(borderColor, lineWidth: (errorText != nil || focused) ? 2 : 1)
            )
            .onTapGesture { focused = true }
            if let errorText {
                Text(errorText).gaya(AppFont.keterangan, AppColor.galat)
            } else if let helperText {
                Text(helperText).gaya(AppFont.keterangan, AppColor.teksRedup)
            }
        }
        .onAppear { if autofocus { focused = true } }
    }

    @ViewBuilder private var field: some View {
        let prompt = Text(hint).foregroundStyle(AppColor.teksRedup)
        if secure && !revealed {
            SecureField("", text: $text, prompt: prompt)
        } else if multiline {
            TextField("", text: $text, prompt: prompt, axis: .vertical).lineLimit(1...4)
        } else {
            TextField("", text: $text, prompt: prompt)
        }
    }
}

/// Enam kotak digit untuk kode OTP. Satu isian transparan di atasnya menampung ketikan, tempel, dan isi otomatis.
struct OtpBoxes: View {
    @Binding var code: String
    var hasError = false
    var enabled = true
    var fill: Color = AppColor.permukaan
    var onCompleted: (String) -> Void = { _ in }

    @FocusState var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { i in box(i) }
        }
        .accessibilityHidden(true)
        .overlay {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .foregroundStyle(.clear)
                .tint(.clear)
                .focused($focused)
                .disabled(!enabled)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { focused = true }
                .accessibilityLabel("Kode 6 digit, terisi \(code.count)")
        }
        .onAppear { focused = true }
        .onChange(of: code) { _, value in
            let clean = String(value.filter { $0.isASCII && $0.isNumber }.prefix(6))
            if clean != value {
                code = clean
            } else if clean.count == 6 {
                onCompleted(clean)
            }
        }
    }

    private func box(_ i: Int) -> some View {
        let digits = Array(code)
        let active = focused && i == min(digits.count, 5)
        let color = hasError ? AppColor.galat : (active ? AppColor.fokus : AppColor.tepi)
        return Text(i < digits.count ? String(digits[i]) : "")
            .gaya(AppFont.judulBesar)
            .frame(maxWidth: 46)
            .frame(height: 58)
            .background(fill, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(color, lineWidth: hasError || active ? 2 : 1))
    }
}

/// Saklar segmen (Hari | Seminggu, ATS | AAS).
struct Segmented: View {
    let options: [String]
    let selected: Int
    var expanded = true
    var compact = false
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                Button {
                    onChange(index)
                } label: {
                    Text(option)
                        .gaya(compact ? AppFont.keteranganTebal : AppFont.isiKecilTebal,
                              index == selected ? AppColor.utama : AppColor.teksRedup)
                        .padding(.horizontal, compact ? 12 : 14)
                        .frame(maxWidth: expanded ? .infinity : nil)
                        .frame(minWidth: 48, minHeight: compact ? 32 : 44)
                        .background(index == selected ? AppColor.permukaan : .clear,
                                    in: RoundedRectangle(cornerRadius: compact ? 8 : 12))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(index == selected ? .isSelected : [])
            }
        }
        .padding(compact ? 3 : 4)
        .background(AppColor.aksen, in: RoundedRectangle(cornerRadius: compact ? 11 : 16))
    }
}
