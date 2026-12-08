import SwiftUI

enum AppInfo {
    static let apiBase = "https://api.botwakus.web.id"

    /// Mengikuti MARKETING_VERSION di Xcode; dibandingkan dengan versi minimum di server.
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    /// Tautan pembaruan untuk iOS (TestFlight atau App Store). Kosongkan bila belum ada.
    private static let updateLink = ""
    static var updateURL: URL? { updateLink.isEmpty ? nil : URL(string: updateLink) }
}

@main
struct KampuskuApp: App {
    @State var model = AppModel()
    @Environment(\.scenePhase) var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task {
                    applyTheme(model.settings.themeMode)
                    await model.boot()
                }
                .onChange(of: model.settings.themeMode) { _, mode in applyTheme(mode) }
                .onChange(of: scenePhase) { old, new in
                    if new == .active && old != .active {
                        Task { await model.resume() }
                    }
                }
                .onOpenURL { url in openTab(url) }
        }
    }

    /// Diterapkan ke jendela supaya lembar dan dialog ikut berganti.
    private func applyTheme(_ mode: ThemeMode) {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = mode.interfaceStyle
            }
        }
    }

    /// Ketukan widget: kampusku://tab/<0...4>.
    private func openTab(_ url: URL) {
        guard url.scheme == "kampusku", url.host == "tab",
              let tab = Int(url.lastPathComponent), (0..<5).contains(tab) else { return }
        model.tab = tab
        model.path = []
    }
}
