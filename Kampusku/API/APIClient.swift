import Foundation

/// Galat dari server (kode HTTP + `code` yang stabil + pesan yang aman ditampilkan).
struct ApiError: Error {
    let status: Int
    let code: String
    let message: String
    var retryAfterSec: Int? = nil
    var minVersion: String? = nil
}

/// Tidak ada koneksi, waktu habis, atau server tidak terjangkau.
struct NetworkError: Error {
    var message = "Server sedang tidak tersedia. Menampilkan data terakhir."
}

/// Pesan galat yang aman ditampilkan dari galat apa pun.
func messageOf(_ error: Error) -> String {
    if let e = error as? ApiError { return e.message }
    if let e = error as? NetworkError { return e.message }
    return "Terjadi kesalahan. Coba lagi sebentar lagi."
}

/// Klien HTTP untuk API v1. Menyegarkan access token otomatis (satu penyegaran bersama untuk semua
/// permintaan yang berjalan), mengulang sekali bila server menjawab `unauthorized`, dan melapor ke aplikasi
/// saat sesi berakhir atau versi aplikasi terlalu lama. Token tidak pernah dicatat.
@MainActor
final class APIClient {
    private let baseURL: String
    private let tokens: TokenStore
    private let appVersion: String
    private let session: URLSession
    private var refreshing: Task<Void, Error>?

    /// Dipanggil saat sesi dicabut atau tidak bisa disegarkan; token sudah dihapus.
    var onSessionEnded: (() -> Void)?
    /// Dipanggil saat server menjawab 426 (versi di bawah minimum).
    var onOutdated: ((String?) -> Void)?

    /// Memuat dan memeriksa berkas Excel di tautan ujian bisa memakan waktu puluhan detik.
    private static let longTimeout: TimeInterval = 120

    init(baseURL: String, tokens: TokenStore, appVersion: String) {
        self.baseURL = baseURL
        self.tokens = tokens
        self.appVersion = appVersion
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        session = URLSession(configuration: config)
    }

    func hasSession() -> Bool { tokens.read() != nil }

    // MARK: - Inti

    private func raw(_ method: String, _ path: String, body: JSON?, headers: [String: String], timeout: TimeInterval) async throws -> (Int, Data) {
        guard let url = URL(string: baseURL + path) else { throw NetworkError() }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        if method != "GET" {
            request.httpBody = try JSONSerialization.data(withJSONObject: body ?? [:])
        }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw NetworkError() }
            return (http.statusCode, data)
        } catch let e as URLError where e.code == .timedOut {
            throw NetworkError(message: "Server tidak menjawab. Menampilkan data terakhir.")
        } catch is URLError {
            throw NetworkError()
        }
    }

    private func decode(_ data: Data) -> JSON {
        (try? JSONSerialization.jsonObject(with: data)) as? JSON ?? [:]
    }

    private func apiError(_ status: Int, _ body: JSON) -> ApiError {
        if let e = body.obj("error") {
            return ApiError(
                status: status,
                code: e.str("code") ?? "error",
                message: e.str("message") ?? "Terjadi kesalahan.",
                retryAfterSec: e.int("retryAfterSec"),
                minVersion: e.str("minVersion")
            )
        }
        // Bukan JSON dari API (mis. halaman galat Cloudflare saat server mati).
        return ApiError(
            status: status,
            code: status >= 500 ? "service_unavailable" : "error",
            message: "Server sedang tidak tersedia. Coba lagi sebentar lagi."
        )
    }

    private func refresh() async throws {
        if let running = refreshing {
            try await running.value
            return
        }
        let task = Task { @MainActor in try await self.doRefresh() }
        refreshing = task
        defer { refreshing = nil }
        try await task.value
    }

    private func doRefresh() async throws {
        guard let current = tokens.read(), let refreshToken = current.refresh else {
            endSession()
            throw ApiError(status: 401, code: "unauthorized", message: "Silakan masuk dulu.")
        }
        do {
            let r = try await call("POST", "/v1/auth/refresh", body: ["refreshToken": refreshToken], auth: false, retry: false)
            tokens.write(Tokens(
                access: r.str("accessToken") ?? "",
                accessExpiresAt: Date().addingTimeInterval(TimeInterval(r.int("accessExpiresInSec") ?? 3600)),
                refresh: r.str("refreshToken") ?? refreshToken
            ))
        } catch let e as ApiError {
            if e.code == "session_revoked" || e.code == "unauthorized" { endSession() }
            throw e
        }
    }

    private func endSession() {
        tokens.clear()
        onSessionEnded?()
    }

    @discardableResult
    private func call(
        _ method: String,
        _ path: String,
        body: JSON? = nil,
        auth: Bool = true,
        retry: Bool = true,
        headers: [String: String] = [:],
        timeout: TimeInterval = 20
    ) async throws -> JSON {
        var h = headers
        h["X-App-Version"] = appVersion
        h["X-Device-Id"] = tokens.deviceId()
        var used: Tokens?
        if auth {
            guard var t = tokens.read() else {
                throw ApiError(status: 401, code: "unauthorized", message: "Silakan masuk dulu.")
            }
            if t.refresh != nil && t.expires(within: 30) {
                try await refresh()
                guard let fresh = tokens.read() else {
                    throw ApiError(status: 401, code: "session_revoked", message: "Sesi Anda sudah berakhir. Silakan masuk lagi.")
                }
                t = fresh
            }
            used = t
            h["Authorization"] = "Bearer \(t.access)"
        }
        let (status, data) = try await raw(method, path, body: body, headers: h, timeout: timeout)
        let json = decode(data)
        if status < 400 { return json }
        let error = apiError(status, json)
        if error.status == 426 { onOutdated?(error.minVersion) }
        if auth && error.code == "unauthorized" && retry && used?.refresh != nil {
            try await refresh()
            return try await call(method, path, body: body, auth: auth, retry: false, headers: headers, timeout: timeout)
        }
        if auth && error.code == "session_revoked" { endSession() }
        throw error
    }

    private func save(_ a: AuthResult) -> AuthResult {
        tokens.write(Tokens(
            access: a.accessToken,
            accessExpiresAt: Date().addingTimeInterval(TimeInterval(a.accessExpiresInSec)),
            refresh: a.refreshToken
        ))
        return a
    }

    private func signIn(_ path: String, _ body: JSON) async throws -> AuthResult {
        var payload = body
        payload["device"] = ["id": tokens.deviceId(), "name": "iPhone"]
        let r = try await call("POST", path, body: payload, auth: false)
        return save(AuthResult(r))
    }

    // MARK: - Publik

    func config() async throws -> AppConfig {
        AppConfig(try await call("GET", "/v1/app/config", auth: false, timeout: 6))
    }

    func otpRequest(_ number: String) async throws -> OtpInfo {
        OtpInfo(try await call("POST", "/v1/auth/otp/request", body: ["number": number], auth: false))
    }

    func otpVerify(_ number: String, _ code: String) async throws -> AuthResult {
        try await signIn("/v1/auth/otp/verify", ["number": number, "code": code])
    }

    func loginNim(_ nim: String, _ password: String) async throws -> AuthResult {
        try await signIn("/v1/auth/login", ["nim": nim, "password": password])
    }

    func link(_ nim: String, _ password: String) async throws -> AuthResult {
        let r = try await call("POST", "/v1/auth/link", body: ["nim": nim, "password": password])
        return save(AuthResult(r))
    }

    func waLinkRequest(_ number: String) async throws -> OtpInfo {
        OtpInfo(try await call("POST", "/v1/auth/whatsapp/link/request", body: ["number": number]))
    }

    /// Mengirim kode untuk masuk atau untuk menghubungkan WhatsApp.
    func requestCode(_ number: String, mode: WaMode) async throws -> OtpInfo {
        switch mode {
        case .login: return try await otpRequest(number)
        case .link: return try await waLinkRequest(number)
        }
    }

    func waLinkVerify(_ number: String, _ code: String) async throws {
        try await call("POST", "/v1/auth/whatsapp/link/verify", body: ["number": number, "code": code])
    }

    func logout() async {
        // Keluar tetap berhasil di perangkat ini walau server tidak terjangkau.
        _ = try? await call("POST", "/v1/auth/logout", retry: false)
        tokens.clear()
    }

    // MARK: - Data

    func me() async throws -> JSON { try await call("GET", "/v1/me") }
    func refreshProfile() async throws -> JSON { try await call("POST", "/v1/me/profile/refresh") }

    func deleteMe(_ password: String) async throws {
        try await call("DELETE", "/v1/me", body: ["password": password])
        tokens.clear()
    }

    func home() async throws -> JSON { try await call("GET", "/v1/home") }
    func jadwalWeek() async throws -> JSON { try await call("GET", "/v1/jadwal?scope=week") }
    func ujian(_ type: String) async throws -> JSON { try await call("GET", "/v1/ujian?type=\(type)&include=all") }
    func tugas() async throws -> JSON { try await call("GET", "/v1/tugas") }

    // MARK: - Pemilik

    func stepUpRequest() async throws {
        try await call("POST", "/v1/owner/stepup/request")
    }

    func stepUpVerify(_ code: String) async throws -> String {
        let r = try await call("POST", "/v1/owner/stepup/verify", body: ["code": code])
        return r.str("stepUpToken") ?? ""
    }

    func ownerSumber() async throws -> JSON { try await call("GET", "/v1/owner/ujian/sumber") }

    func ownerPreview(_ type: String, _ link: String) async throws -> JSON {
        try await call("POST", "/v1/owner/ujian/sumber/preview", body: ["type": type, "link": link], timeout: Self.longTimeout)
    }

    func ownerPut(_ type: String, _ link: String, stepUp: String) async throws {
        try await call("PUT", "/v1/owner/ujian/sumber/\(type)", body: ["link": link], headers: ["X-Step-Up": stepUp], timeout: Self.longTimeout)
    }

    func ownerDelete(_ type: String, stepUp: String) async throws {
        try await call("DELETE", "/v1/owner/ujian/sumber/\(type)", headers: ["X-Step-Up": stepUp])
    }

    func ownerRiwayat() async throws -> JSON { try await call("GET", "/v1/owner/ujian/riwayat") }

    func ownerRestore(_ id: String, stepUp: String) async throws {
        try await call("POST", "/v1/owner/ujian/riwayat/\(id)/restore", headers: ["X-Step-Up": stepUp], timeout: Self.longTimeout)
    }

    // MARK: - Pengingat

    func reminders() async throws -> JSON { try await call("GET", "/v1/me/reminders") }

    func putReminders(_ kind: String, _ offsets: [Int]) async throws -> JSON {
        try await call("PUT", "/v1/me/reminders/\(kind)", body: ["offsets": offsets])
    }
}
