import SwiftUI

/// Token warna dari desain, otomatis berganti antara mode terang dan gelap.
enum AppColor {
    static let latar = Color(light: 0xF4F7F5, dark: 0x0E1512)
    static let permukaan = Color(light: 0xFFFFFF, dark: 0x17211C)
    static let aksen = Color(light: 0xE3F4E9, dark: 0x1B3A2A)
    static let tepi = Color(light: 0xDCE5E0, dark: 0x2B3A33)
    static let pemisah = Color(light: 0xEEF2EF, dark: 0x202B25)
    static let teks = Color(light: 0x0F1D17, dark: 0xEAF2ED)
    static let teksRedup = Color(light: 0x5B6B63, dark: 0x92A39A)
    static let utama = Color(light: 0x0B7A3E, dark: 0x22B05F)
    /// Teks di atas tombol hijau.
    static let onUtama = Color(light: 0xFFFFFF, dark: 0x17211C)
    static let fokus = Color(light: 0x1FA855, dark: 0x34C27A)
    static let galat = Color(light: 0xB71C1C, dark: 0xFF6B6B)
    static let galatLatar = Color(light: 0xFDECEC, dark: 0x3A1D1D)
    static let galatTepi = Color(light: 0xF0B3B3, dark: 0x6B2E2E)
    static let peringatanLatar = Color(light: 0xFFF4E0, dark: 0x3A2E14)
    static let peringatanTeks = Color(light: 0x8A5300, dark: 0xF2B35E)
    static let skeleton = Color(light: 0xE3EAE6, dark: 0x26332C)
}

/// Skala huruf dari desain (Inter). Ikut ukuran teks sistem.
enum AppFont {
    private static func inter(_ weight: String, _ size: CGFloat) -> Font {
        .custom("Inter-\(weight)", size: size)
    }

    static let angkaBesar = inter("SemiBold", 30)
    static let judulLayar = inter("SemiBold", 24)
    static let judulBesar = inter("SemiBold", 20)
    static let judulBagian = inter("SemiBold", 17)
    static let judulKartu = inter("SemiBold", 16)
    static let isiTebal = inter("SemiBold", 15)
    static let isian = inter("Regular", 15)
    static let isiTebalKecil = inter("SemiBold", 14)
    static let isi = inter("Regular", 14)
    static let isiKecil = inter("Regular", 13)
    static let isiKecilTebal = inter("SemiBold", 13)
    static let keterangan = inter("Regular", 12)
    static let keteranganTebal = inter("SemiBold", 12)
    static let labelKecil = inter("Medium", 12)
    static let overline = inter("SemiBold", 11)
}

extension View {
    /// Gaya teks sekaligus warnanya.
    func gaya(_ font: Font, _ color: Color = AppColor.teks) -> some View {
        self.font(font).foregroundStyle(color)
    }

    /// Latar layar penuh sesuai desain.
    func layar() -> some View {
        self.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppColor.latar.ignoresSafeArea())
    }
}
