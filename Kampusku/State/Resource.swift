import Foundation
import Observation

/// Satu sumber data layar (mis. jadwal): menampilkan cache lebih dulu, lalu memperbarui dari server. Bila
/// server gagal, data lama tetap dipakai dan `offline` menyala. Galat tanpa data lama muncul di `error`.
@MainActor
@Observable
final class Resource<T> {
    private(set) var data: T?
    private(set) var savedAt: Date?
    private(set) var loading = false
    private(set) var offline = false
    private(set) var error: Error?

    @ObservationIgnored private let key: String
    @ObservationIgnored private let fetch: () async throws -> JSON
    @ObservationIgnored private let parse: (JSON) -> T
    @ObservationIgnored private let cache = CacheStore()
    @ObservationIgnored private var started = false
    /// Naik saat `reset`, supaya jawaban dari sesi lama diabaikan.
    @ObservationIgnored private var generation = 0

    /// Dipanggil untuk galat API (bukan jaringan), mis. `credentials_changed`.
    @ObservationIgnored var onError: ((ApiError) -> Void)?
    /// Dipanggil setiap data berubah (widget dan pengingat perlu diperbarui).
    @ObservationIgnored var onChange: (() -> Void)?

    init(_ key: String, fetch: @escaping () async throws -> JSON, parse: @escaping (JSON) -> T) {
        self.key = key
        self.fetch = fetch
        self.parse = parse
    }

    var hasData: Bool { data != nil }

    /// Memuat dari cache (sekali), lalu memperbarui dari server.
    func start() async {
        if !started {
            started = true
            if let hit = cache.read(key) {
                data = parse(hit.data)
                savedAt = hit.at
                onChange?()
            }
        }
        await refresh()
    }

    func refresh() async {
        if loading { return }
        let mine = generation
        loading = true
        error = nil
        do {
            let json = try await fetch()
            guard mine == generation else { return }
            let now = Date()
            data = parse(json)
            savedAt = now
            offline = false
            cache.write(key, json, at: now)
        } catch let e as NetworkError {
            guard mine == generation else { return }
            offline = true
            if data == nil { error = e }
        } catch let e as ApiError {
            guard mine == generation else { return }
            if e.status >= 500 || e.code == "service_unavailable" {
                offline = true
                if data == nil { error = e }
            } else {
                error = e
                onError?(e)
            }
        } catch {
            guard mine == generation else { return }
            self.error = error
        }
        loading = false
        onChange?()
    }

    /// Mengganti data dengan jawaban yang diterima dari tempat lain (mis. hasil "Segarkan profil").
    func setJSON(_ json: JSON) {
        let now = Date()
        data = parse(json)
        savedAt = now
        offline = false
        error = nil
        cache.write(key, json, at: now)
        onChange?()
    }

    /// Dipakai saat keluar: buang data dari memori.
    func reset() {
        generation += 1
        data = nil
        savedAt = nil
        loading = false
        error = nil
        offline = false
        started = false
    }
}
