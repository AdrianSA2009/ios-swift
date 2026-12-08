import SwiftUI

/// Gerbang aplikasi: memilih layar menurut fase.
struct RootView: View {
    @Environment(AppModel.self) var model

    var body: some View {
        @Bindable var model = model
        gate(path: $model.path)
            .tint(AppColor.utama)
            .overlay(alignment: .bottom) {
                if let toast = model.toast {
                    ToastView(toast: toast) { model.toast = nil }
                        .padding(.bottom, 84)
                }
            }
    }

    @ViewBuilder private func gate(path: Binding<[Route]>) -> some View {
        if model.phase != .booting && model.phase != .blocked && model.showUpdatePrompt {
            UpdateScreen()
        } else {
            switch model.phase {
            case .booting:
                SplashScreen()
            case .blocked:
                BlockedScreen()
            case .loggedOut:
                stack(path) {
                    if model.settings.consentGiven {
                        ChooseLoginScreen()
                    } else {
                        ConsentScreen()
                    }
                }
            case .linkPending:
                stack(path) { LinkNimScreen() }
            case .loggedIn:
                if model.credentialsChanged {
                    CredentialsChangedScreen()
                } else {
                    stack(path) { HomeShell() }
                }
            }
        }
    }

    private func stack<Content: View>(_ path: Binding<[Route]>, @ViewBuilder root: () -> Content) -> some View {
        NavigationStack(path: path) {
            root()
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { destination($0) }
        }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .waNumber(let mode):
            WaNumberScreen(mode: mode)
        case .otp(let number, let info, let mode):
            OtpScreen(number: number, info: info, mode: mode)
        case .nimLogin:
            NimLoginScreen()
        case .kebijakan:
            KebijakanScreen()
        case .consent:
            ConsentScreen(readOnly: true)
        case .update:
            UpdateScreen(fromSettings: true)
        case .cariJadwal:
            CariJadwalScreen()
        case .profil:
            ProfilScreen()
        case .kelolaUjian:
            KelolaUjianScreen()
        }
    }
}

/// Lima menu utama. Semua tab tetap hidup supaya posisi gulir dan pilihannya tidak hilang.
struct HomeShell: View {
    @Environment(AppModel.self) var model

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                page(0) { BerandaTab() }
                page(1) { JadwalTab() }
                page(2) { UjianTab() }
                page(3) { TugasTab() }
                page(4) { PengaturanTab() }
            }
            BottomBar(index: model.tab) { model.tab = $0 }
        }
        .background(AppColor.latar.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
    }

    private func page<Content: View>(_ index: Int, @ViewBuilder content: () -> Content) -> some View {
        content()
            .opacity(model.tab == index ? 1 : 0)
            .allowsHitTesting(model.tab == index)
            .accessibilityHidden(model.tab != index)
    }
}

/// Bottom bar lima item: pil hijau lembut di belakang ikon aktif.
private struct BottomBar: View {
    let index: Int
    let onTap: (Int) -> Void

    private let items: [(label: String, icon: String, active: String)] = [
        ("Beranda", "house", "house.fill"),
        ("Jadwal", "calendar", "calendar"),
        ("Ujian", "doc.text", "doc.text.fill"),
        ("Tugas", "checkmark.square", "checkmark.square.fill"),
        ("Pengaturan", "slider.horizontal.3", "slider.horizontal.3"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                let on = i == index
                Button {
                    onTap(i)
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: on ? item.active : item.icon)
                            .font(.system(size: 20))
                            .frame(width: 56, height: 30)
                            .background(on ? AppColor.aksen : .clear, in: Capsule())
                        Text(item.label)
                            .font(on ? AppFont.keteranganTebal : AppFont.labelKecil)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? AppColor.utama : AppColor.teksRedup)
                    .frame(maxWidth: .infinity)
                    .frame(height: 64)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(AppColor.permukaan.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(AppColor.tepi).frame(height: 1) }
    }
}
