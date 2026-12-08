# Kampusku untuk iOS (SwiftUI)

Versi iOS asli dari Kampusku: jadwal, ujian, dan tugas kampus. Ditulis dari kode Flutter di folder induk dan memakai API yang sama (`https://api.botwakus.web.id`). Tidak butuh Flutter maupun pustaka pihak ketiga.

**Status: kode ini belum pernah dikompilasi atau dijalankan.** Kode ditulis di Windows, jadi bisa saja ada galat kompilasi pada build pertama.

## Syarat

- Mac dengan Xcode 16 atau lebih baru
- iPhone dengan iOS 17 atau lebih baru
- Akun Apple Developer berbayar untuk dikirim ke iPhone lain lewat TestFlight atau Ad Hoc

## Build di Mac

1. Buka `Kampusku.xcodeproj`.
2. Pilih target **Kampusku**, tab *Signing & Capabilities*, lalu isi **Team**. Ulangi untuk target **KampuskuWidget**.
3. Pastikan App Group `group.id.my.nadikota.kampusku` aktif di kedua target. Bila nama itu tidak bisa didaftarkan, ganti di kedua berkas `Config/*.entitlements` dan di `Shared/WidgetData.swift`.
4. Pilih simulator atau iPhone, lalu tekan Run.
5. Untuk mengirim: pilih *Any iOS Device*, lalu *Product > Archive*, kemudian *Distribute App*.

## Isi folder

| Folder | Isi |
| --- | --- |
| `Kampusku/` | Aplikasi: API, penyimpanan, keadaan, tema, layar, pengingat |
| `KampuskuWidget/` | Widget layar utama (kecil, sedang, besar) |
| `Shared/` | Kode yang dipakai aplikasi dan widget |
| `Config/` | `Info.plist` dan entitlements |

Berkas baru di tiga folder pertama otomatis masuk ke proyek.

## Perbedaan dengan versi Android

- **Pembaruan aplikasi.** Server mengumumkan versi dan tautan APK. Di iOS ajakan memperbarui hanya muncul bila `updateLink` di `Kampusku/KampuskuApp.swift` diisi (tautan TestFlight atau App Store). Batas versi minimum dari server tetap berlaku, jadi naikkan `MARKETING_VERSION` bersama rilis Android.
- **Screenshot.** iOS tidak bisa melarang screenshot. Layar masuk hanya ditutup di pengalih aplikasi.
- **Pengingat.** iOS membatasi 64 notifikasi terjadwal. Yang paling dekat dijadwalkan, dan daftar diperbarui setiap aplikasi dibuka.
- **Widget.** Tidak bisa digulir. Widget sedang menampilkan 3 baris, widget besar 8 baris. Data diperbarui saat aplikasi dibuka.
- **Tes.** Tes Flutter di folder `test/` belum dipindahkan.

## Unggah ke GitHub

Jalankan dari dalam folder `ios-swift`, setelah membuat repositori kosong di GitHub:

```
git init -b main
git add .
git commit -m "Kampusku iOS (SwiftUI)"
git remote add origin https://github.com/NAMA_PENGGUNA/NAMA_REPO.git
git push -u origin main
```
