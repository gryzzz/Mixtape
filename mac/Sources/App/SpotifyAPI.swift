import Foundation
import AppKit
import CryptoKit
import Network
import Observation

// MARK: - Modèles Web API

struct SImage: Decodable, Hashable {
    let url: String
    let width: Int?
    let height: Int?
}

/// Décode un élément sans faire échouer toute la liste (épisodes de podcast, etc.).
struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

struct SArtistLite: Decodable, Hashable {
    let id: String?
    let name: String
    let uri: String?
}

struct SArtist: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let uri: String
    let images: [SImage]?
    let genres: [String]?

    var largeImageURL: URL? { images?.first.flatMap { URL(string: $0.url) } }
    var smallImageURL: URL? { SImage.pick(images ?? [], minWidth: 160) }
}

struct SAlbum: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let uri: String
    let images: [SImage]?
    let release_date: String?
    let album_type: String?
    let artists: [SArtistLite]?

    var smallImageURL: URL? { SImage.pick(images ?? [], minWidth: 120) }
    var mediumImageURL: URL? { SImage.pick(images ?? [], minWidth: 280) }
    var year: String { String((release_date ?? "").prefix(4)) }
}

struct STrack: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let uri: String
    let duration_ms: Int
    let artists: [SArtistLite]
    let album: SAlbum?

    var artistNames: String { artists.map(\.name).joined(separator: ", ") }
    var durationText: String { formatTime(Double(duration_ms) / 1000) }
}

struct SearchResponse: Decodable {
    struct Page<T: Decodable>: Decodable { let items: [Lenient<T>] }
    let tracks: Page<STrack>?
    let artists: Page<SArtist>?
    let albums: Page<SAlbum>?

    var trackList: [STrack] { tracks?.items.compactMap(\.value) ?? [] }
    var artistList: [SArtist] { artists?.items.compactMap(\.value) ?? [] }
    var albumList: [SAlbum] { albums?.items.compactMap(\.value) ?? [] }
}

struct QueueResponse: Decodable {
    let queue: [Lenient<STrack>]
}

private struct AlbumsPage: Decodable { let items: [Lenient<SAlbum>] }

private struct TokenResponse: Decodable {
    let access_token: String
    let expires_in: Int
    let refresh_token: String?
    let scope: String?
}

struct SOwner: Decodable, Hashable { let display_name: String? }

struct SPlaylist: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let uri: String
    let images: [SImage]?
    let owner: SOwner?

    var imageURL: URL? { SImage.pick(images ?? [], minWidth: 120) }
}

private struct PlaylistsPage: Decodable { let items: [Lenient<SPlaylist>] }

struct SAlbumTrack: Decodable, Hashable {
    let id: String
    let name: String
    let uri: String
    let duration_ms: Int
    let artists: [SArtistLite]
    let track_number: Int?
}

struct SAlbumFull: Decodable, Identifiable {
    struct Tracks: Decodable { let items: [Lenient<SAlbumTrack>] }
    let id: String
    let name: String
    let uri: String
    let images: [SImage]?
    let release_date: String?
    let album_type: String?
    let artists: [SArtistLite]?
    let tracks: Tracks?

    var asAlbum: SAlbum {
        SAlbum(id: id, name: name, uri: uri, images: images, release_date: release_date,
               album_type: album_type, artists: artists)
    }

    /// Titres de l'album, sous la même forme que les résultats de recherche.
    var trackList: [STrack] {
        let album = asAlbum
        return (tracks?.items.compactMap(\.value) ?? []).map {
            STrack(id: $0.id, name: $0.name, uri: $0.uri, duration_ms: $0.duration_ms,
                   artists: $0.artists, album: album)
        }
    }
}

extension SImage {
    static func pick(_ images: [SImage], minWidth: Int) -> URL? {
        let sorted = images.sorted { ($0.width ?? 0) < ($1.width ?? 0) }
        let chosen = sorted.first(where: { ($0.width ?? 0) >= minWidth }) ?? sorted.last
        return chosen.flatMap { URL(string: $0.url) }
    }
}

enum APIError: LocalizedError {
    case notConnected
    case http(Int, String)
    /// Spotify demande d'attendre (secondes restantes)
    case tooMany(Int)

    var errorDescription: String? {
        switch self {
        case .notConnected: return T("Spotify n'est pas connecté.")
        case .tooMany(let seconds): return T("Spotify limite les demandes, réessaie dans ") + RateLimit.label(seconds)
        case .http(let code, let body):
            if code == 403 { return T("Spotify refuse l'accès (403). Ton compte doit être Premium et autorisé.") }
            return "Erreur Spotify \(code) \(body.prefix(120))"
        }
    }
}

// MARK: - Limite de Spotify

/// Réponse 429 : Spotify indique combien de temps attendre (en-tête Retry-After, en secondes).
enum RateLimit {
    static func seconds(_ header: String?) -> Int {
        guard let header, let n = Int(header.trimmingCharacters(in: .whitespaces)) else { return 30 }
        return min(max(n, 1), 24 * 3600)
    }

    static func label(_ seconds: Int) -> String {
        if seconds < 60 { return "\(max(1, seconds)) s" }
        if seconds < 3600 { return "\((seconds + 59) / 60) min" }
        return "\((seconds + 3599) / 3600) h"
    }
}

// MARK: - Client Web API (connexion PKCE, sans secret)

@MainActor
@Observable
final class SpotifyAPI {
    static let port: UInt16 = 8898
    /// Identifiant du compte (pour lancer ses titres likés)
    @ObservationIgnored private var userID: String?
    static let redirectURI = "http://127.0.0.1:8898/callback"
    static let scopes = "user-read-playback-state user-read-currently-playing user-modify-playback-state playlist-read-private playlist-read-collaborative user-library-read user-library-modify"

    private static let clientKey = "spotifyClientID"
    private static let refreshKey = "spotifyRefreshToken"
    private static let scopeKey = "spotifyGrantedScopes"

    var clientID: String = UserDefaults.standard.string(forKey: "spotifyClientID") ?? ""
    private(set) var isConnected: Bool = UserDefaults.standard.string(forKey: "spotifyRefreshToken") != nil
    private(set) var isConnecting = false
    var status: String?
    private(set) var grantedScopes: String = UserDefaults.standard.string(forKey: "spotifyGrantedScopes") ?? ""

    /// Faux si la connexion date d'avant « Ajouter à la file » et les playlists.
    var hasAllPermissions: Bool {
        let granted = Set(grantedScopes.split(separator: " ").map(String.init))
        return Set(Self.scopes.split(separator: " ").map(String.init)).isSubset(of: granted)
    }

    @ObservationIgnored private var accessToken: String?
    @ObservationIgnored private var expiry = Date.distantPast
    @ObservationIgnored private var server: AuthServer?
    @ObservationIgnored private var verifier = ""
    @ObservationIgnored private var expectedState = ""
    @ObservationIgnored private var refreshTask: Task<String, Error>?

    /// Spotify a dit stop : plus aucune demande avant cette heure (gardée si l'app redémarre).
    @ObservationIgnored private var pausedUntil = Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "spotifyPausedUntil"))

    /// Secondes à attendre avant la prochaine demande (0 = la voie est libre).
    var waitSeconds: Int { max(0, Int(pausedUntil.timeIntervalSinceNow.rounded(.up))) }

    private func checkLimit() throws {
        if waitSeconds > 0 { throw APIError.tooMany(waitSeconds) }
    }

    private func limited(_ resp: URLResponse) -> APIError {
        let n = RateLimit.seconds((resp as? HTTPURLResponse)?.value(forHTTPHeaderField: "Retry-After"))
        pausedUntil = Date().addingTimeInterval(Double(n))
        UserDefaults.standard.set(pausedUntil.timeIntervalSince1970, forKey: "spotifyPausedUntil")
        return .tooMany(n)
    }

    private var refreshToken: String? {
        get { UserDefaults.standard.string(forKey: Self.refreshKey) }
        set {
            if let newValue { UserDefaults.standard.set(newValue, forKey: Self.refreshKey) }
            else { UserDefaults.standard.removeObject(forKey: Self.refreshKey) }
            isConnected = newValue != nil
        }
    }

    // MARK: Connexion

    func connect() {
        userID = nil
        let id = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else {
            status = T("Colle d'abord ton Client ID.")
            return
        }
        clientID = id
        UserDefaults.standard.set(id, forKey: Self.clientKey)

        verifier = Self.randomString(64)
        expectedState = Self.randomString(16)
        let challenge = Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))

        server?.stop()
        let srv = AuthServer(port: Self.port) { [weak self] code, state, error in
            Task { @MainActor in
                await self?.handleCallback(code: code, state: state, error: error)
            }
        }
        do {
            try srv.start()
        } catch {
            status = T("Impossible d'ouvrir le port 8898 : ") + error.localizedDescription
            return
        }
        server = srv

        var comps = URLComponents(string: "https://accounts.spotify.com/authorize")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: id),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "scope", value: Self.scopes),
            URLQueryItem(name: "state", value: expectedState),
        ]
        isConnecting = true
        status = T("Valide la connexion dans ton navigateur…")
        if let url = comps.url { NSWorkspace.shared.open(url) }
    }

    func disconnect() {
        refreshToken = nil
        accessToken = nil
        expiry = .distantPast
        grantedScopes = ""
        UserDefaults.standard.removeObject(forKey: Self.scopeKey)
        status = T("Déconnecté.")
    }

    private func handleCallback(code: String?, state: String?, error: String?) async {
        server?.stop()
        server = nil
        defer { isConnecting = false }

        if let error {
            status = error == "access_denied" ? T("Connexion refusée.") : "Spotify : \(error)"
            return
        }
        guard let code, state == expectedState else {
            status = T("Réponse de connexion invalide, réessaie.")
            return
        }
        do {
            try await tokenRequest([
                "grant_type": "authorization_code",
                "code": code,
                "redirect_uri": Self.redirectURI,
                "client_id": clientID,
                "code_verifier": verifier,
            ])
            status = T("Connecté à Spotify ✓")
            NSApp.activate(ignoringOtherApps: true)
        } catch {
            status = T("Échec de la connexion : ") + error.localizedDescription
        }
    }

    // MARK: Jetons

    @discardableResult
    private func tokenRequest(_ params: [String: String]) async throws -> String {
        var req = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = Self.formEncode(params).data(using: .utf8)
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw APIError.http(code, String(data: data, encoding: .utf8) ?? "")
        }
        let token = try JSONDecoder().decode(TokenResponse.self, from: data)
        accessToken = token.access_token
        expiry = Date().addingTimeInterval(Double(token.expires_in) - 60)
        if let r = token.refresh_token { refreshToken = r }
        if let scope = token.scope, !scope.isEmpty {
            grantedScopes = scope
            UserDefaults.standard.set(scope, forKey: Self.scopeKey)
        }
        return token.access_token
    }

    private func validToken() async throws -> String {
        if let accessToken, expiry > Date() { return accessToken }
        guard let refreshToken, !clientID.isEmpty else { throw APIError.notConnected }
        if let refreshTask { return try await refreshTask.value }

        let task = Task { () throws -> String in
            try await self.tokenRequest([
                "grant_type": "refresh_token",
                "refresh_token": refreshToken,
                "client_id": self.clientID,
            ])
        }
        refreshTask = task
        defer { refreshTask = nil }
        do {
            return try await task.value
        } catch APIError.http(let code, _) where code == 400 || code == 401 {
            // Jeton révoqué : il faut se reconnecter
            self.refreshToken = nil
            status = T("Session Spotify expirée, reconnecte-toi.")
            throw APIError.notConnected
        }
    }

    // MARK: Requêtes

    /// Requête sans réponse utile (POST / PUT), ex. ajouter à la file.
    private func send(_ method: String, _ path: String, _ query: [String: String] = [:]) async throws {
        var comps = URLComponents(string: "https://api.spotify.com/v1" + path)!
        if !query.isEmpty {
            comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps.url else { return }
        for attempt in 0..<2 {
            try checkLimit()
            let token = try await validToken()
            var req = URLRequest(url: url)
            req.httpMethod = method
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("0", forHTTPHeaderField: "Content-Length")
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401 && attempt == 0 {
                accessToken = nil
                continue
            }
            if code == 429 { throw limited(resp) }
            guard (200..<300).contains(code) else {
                throw APIError.http(code, String(data: data, encoding: .utf8) ?? "")
            }
            return
        }
    }

    private func get<T: Decodable>(_ path: String, _ query: [String: String] = [:]) async throws -> T? {
        var comps = URLComponents(string: "https://api.spotify.com/v1" + path)!
        if !query.isEmpty {
            comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps.url else { return nil }

        for attempt in 0..<2 {
            try checkLimit()
            let token = try await validToken()
            var req = URLRequest(url: url)
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401 && attempt == 0 {
                accessToken = nil
                continue
            }
            if code == 429 { throw limited(resp) }
            if code == 204 || data.isEmpty { return nil }
            guard (200..<300).contains(code) else {
                throw APIError.http(code, String(data: data, encoding: .utf8) ?? "")
            }
            return try JSONDecoder().decode(T.self, from: data)
        }
        return nil
    }

    func search(_ text: String) async throws -> SearchResponse? {
        try await get("/search", ["q": text, "type": "artist,track,album", "limit": "8"])
    }

    func artist(id: String) async throws -> SArtist? {
        try await get("/artists/\(id)")
    }

    /// Spotify a retiré « top titres » en 2026 : on cherche les titres de l'artiste.
    func artistTracks(name: String, id: String) async throws -> [STrack] {
        let safeName = name.replacingOccurrences(of: "\"", with: "")
        let res: SearchResponse? = try await get("/search", ["q": "artist:\"\(safeName)\"", "type": "track", "limit": "10"])
        let tracks = res?.trackList ?? []
        let mine = tracks.filter { $0.artists.contains(where: { $0.id == id }) }
        return mine.isEmpty ? tracks : mine
    }

    func artistAlbums(id: String) async throws -> [SAlbum] {
        let page: AlbumsPage? = try await get("/artists/\(id)/albums", ["include_groups": "album,single", "limit": "10"])
        return page?.items.compactMap(\.value) ?? []
    }

    // MARK: Lecture en arrière-plan

    private struct DevicesResponse: Decodable {
        struct Device: Decodable {
            let id: String?
            let name: String
            let type: String
            let is_active: Bool
        }
        let devices: [Device]
    }

    /// Lance la lecture sur le Spotify de CE Mac via l'API, sans mettre sa
    /// fenêtre au premier plan. Renvoie false si ce n'est pas possible
    /// (pas connecté, Spotify fermé…) : on passe alors par AppleScript.
    func playInBackground(uri: String, context: String?) async -> Bool {
        guard isConnected else { return false }
        do {
            let res: DevicesResponse? = try await get("/me/player/devices")
            let computers = (res?.devices ?? []).filter { $0.type.lowercased() == "computer" && $0.id != nil }
            let macName = (Host.current().localizedName ?? "").lowercased()
            guard let device = computers.first(where: { $0.name.lowercased() == macName })
                ?? computers.first(where: \.is_active)
                ?? (computers.count == 1 ? computers.first : nil),
                  let deviceID = device.id else { return false }

            var body: [String: Any] = [:]
            if uri.hasPrefix("spotify:track:") {
                if let context {
                    body["context_uri"] = context
                    body["offset"] = ["uri": uri]
                } else {
                    body["uris"] = [uri]
                }
            } else {
                body["context_uri"] = uri
            }
            try await sendJSON("PUT", "/me/player/play", ["device_id": deviceID], body: body)
            return true
        } catch {
            return false
        }
    }

    private func sendJSON(_ method: String, _ path: String, _ query: [String: String], body: [String: Any]) async throws {
        var comps = URLComponents(string: "https://api.spotify.com/v1" + path)!
        comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = comps.url else { return }
        let payload = try JSONSerialization.data(withJSONObject: body)
        for attempt in 0..<2 {
            try checkLimit()
            let token = try await validToken()
            var req = URLRequest(url: url)
            req.httpMethod = method
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = payload
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401 && attempt == 0 {
                accessToken = nil
                continue
            }
            if code == 429 { throw limited(resp) }
            guard (200..<300).contains(code) else {
                throw APIError.http(code, String(data: data, encoding: .utf8) ?? "")
            }
            return
        }
    }

    // MARK: Titres likés (endpoint « bibliothèque » de 2026)

    private struct LikedResponse: Decodable {
        struct Item: Decodable { let track: STrack? }
        let items: [Lenient<Item>]
        let next: String?
    }
    private struct Me: Decodable { let id: String }

    /// Titres likés, du plus récent au plus ancien, par 50.
    func likedTracks(offset: Int) async throws -> (tracks: [STrack], more: Bool) {
        let page: LikedResponse? = try await get("/me/tracks", ["limit": "50", "offset": "\(offset)"])
        return (page?.items.compactMap { $0.value?.track } ?? [], page?.next != nil)
    }

    /// Adresse Spotify de la playlist « Titres likés » du compte connecté.
    func likedContext() async throws -> String {
        if let userID { return "spotify:user:\(userID):collection" }
        let me: Me? = try await get("/me")
        guard let id = me?.id else { throw APIError.notConnected }
        userID = id
        return "spotify:user:\(id):collection"
    }

    func isSaved(uri: String) async throws -> Bool {
        let res: [Bool]? = try await get("/me/library/contains", ["uris": uri])
        return res?.first ?? false
    }

    func setSaved(uri: String, saved: Bool) async throws {
        try await send(saved ? "PUT" : "DELETE", "/me/library", ["uris": uri])
    }

    func addToQueue(uri: String) async throws {
        try await send("POST", "/me/player/queue", ["uri": uri])
    }

    func myPlaylists() async throws -> [SPlaylist] {
        let page: PlaylistsPage? = try await get("/me/playlists", ["limit": "20"])
        return page?.items.compactMap(\.value) ?? []
    }

    func album(id: String) async throws -> SAlbumFull? {
        try await get("/albums/\(id)")
    }

    func queue() async throws -> [STrack] {
        let res: QueueResponse? = try await get("/me/player/queue")
        return res?.queue.compactMap(\.value) ?? []
    }

    // MARK: Utilitaires

    private static func randomString(_ length: Int) -> String {
        let chars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        var rng = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in chars[Int(rng.next() % UInt64(chars.count))] })
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func formEncode(_ params: [String: String]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return params.map { key, value in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(k)=\(v)"
        }.joined(separator: "&")
    }
}

// MARK: - Petit serveur local qui reçoit le retour de connexion Spotify

final class AuthServer {
    private var listener: NWListener?
    private let port: UInt16
    private let onCallback: (String?, String?, String?) -> Void
    private var handled = false

    init(port: UInt16, onCallback: @escaping (String?, String?, String?) -> Void) {
        self.port = port
        self.onCallback = onCallback
    }

    func start() throws {
        let params = NWParameters.tcp
        params.requiredInterfaceType = .loopback
        params.allowLocalEndpointReuse = true
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return }
        let l = try NWListener(using: params, on: nwPort)
        l.newConnectionHandler = { [weak self] conn in self?.handle(conn) }
        l.start(queue: .main)
        listener = l
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handle(_ conn: NWConnection) {
        conn.start(queue: .main)
        conn.receive(minimumIncompleteLength: 1, maximumLength: 32_768) { [weak self] data, _, _, _ in
            guard let self else { conn.cancel(); return }
            let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let firstLine = request.components(separatedBy: "\r\n").first ?? ""
            let parts = firstLine.split(separator: " ")
            let path = parts.count >= 2 ? String(parts[1]) : "/"
            let isCallback = path.hasPrefix("/callback")

            var code: String?, state: String?, error: String?
            if isCallback, let comps = URLComponents(string: "http://127.0.0.1" + path) {
                for item in comps.queryItems ?? [] {
                    switch item.name {
                    case "code": code = item.value
                    case "state": state = item.value
                    case "error": error = item.value
                    default: break
                    }
                }
            }

            let ok = isCallback && code != nil
            let body = """
            <!doctype html><html><head><meta charset="utf-8"><title>Mixtape Mac</title></head>
            <body style="background:#0b0b0f;color:#fff;font-family:-apple-system,sans-serif;display:flex;align-items:center;justify-content:center;height:100vh;margin:0">
            <div style="text-align:center"><div style="font-size:64px">\(ok ? "🎧" : "⚠️")</div>
            <h1>\(ok ? T("Connecté !") : T("Connexion non terminée"))</h1>
            <p style="opacity:.7">\(ok ? T("Tu peux fermer cet onglet et retourner dans Mixtape.") : T("Retourne dans Mixtape et réessaie."))</p></div></body></html>
            """
            let status = isCallback ? "200 OK" : "404 Not Found"
            let response = "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
            conn.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in conn.cancel() })

            if isCallback && !self.handled {
                self.handled = true
                self.onCallback(code, state, error)
            }
        }
    }
}

// MARK: - Bio d'artiste via Wikipédia

enum Wikipedia {
    private struct Response: Decodable {
        struct Query: Decodable { let pages: [String: Page]? }
        struct Page: Decodable { let title: String?; let extract: String? }
        let query: Query?
    }

    static func bio(for name: String) async -> String? {
        if let fr = await extract(name: name, lang: "fr", hint: "musique") { return fr }
        return await extract(name: name, lang: "en", hint: "music")
    }

    private static func extract(name: String, lang: String, hint: String) async -> String? {
        var comps = URLComponents(string: "https://\(lang).wikipedia.org/w/api.php")!
        comps.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "generator", value: "search"),
            URLQueryItem(name: "gsrsearch", value: "\(name) \(hint)"),
            URLQueryItem(name: "gsrlimit", value: "1"),
            URLQueryItem(name: "prop", value: "extracts"),
            URLQueryItem(name: "exintro", value: "1"),
            URLQueryItem(name: "explaintext", value: "1"),
            URLQueryItem(name: "exsentences", value: "3"),
            URLQueryItem(name: "format", value: "json"),
        ]
        guard let url = comps.url else { return nil }
        var req = URLRequest(url: url)
        req.setValue("MixtapeMac/1.0 (app perso)", forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let res = try? JSONDecoder().decode(Response.self, from: data),
              let page = res.query?.pages?.values.first,
              let title = page.title, let text = page.extract, !text.isEmpty
        else { return nil }

        // Vérifie que l'article parle bien de cet artiste
        let firstWord = name.split(separator: " ").first.map { String($0).lowercased() } ?? name.lowercased()
        guard title.lowercased().contains(firstWord) else { return nil }
        return text
    }
}
