import Foundation

/// Spotify ne donne que des pochettes 640 × 640 : trop petit pour un écran entier.
/// On cherche la même pochette en 3000 × 3000 dans le catalogue Apple (gratuit, sans compte).
enum HighResArtwork {
    private struct Response: Decodable {
        struct Item: Decodable {
            let artistName: String?
            let collectionName: String?
            let trackName: String?
            let artworkUrl100: String?
        }
        let results: [Item]
    }

    private static var cache: [String: URL] = [:]
    private static let lock = NSLock()

    static func url(artist: String, album: String) async -> URL? {
        let key = "\(artist)|\(album)".lowercased()
        lock.lock()
        let cached = cache[key]
        lock.unlock()
        if let cached { return cached }

        for country in ["BE", "FR", "US"] {
            if let found = await search(artist: artist, album: album, country: country) {
                lock.lock()
                cache[key] = found
                lock.unlock()
                return found
            }
        }
        return nil
    }

    /// La pochette d'un titre dont on ne connaît pas l'album. `matches` : (titre trouvé, artiste trouvé).
    static func url(artist: String, title: String, matches: (String, String) -> Bool) async -> URL? {
        let key = "\(artist)|titre|\(title)".lowercased()
        if let known = lock.withLock({ cache[key] }) { return known }
        for country in ["BE", "US"] {
            let found = await items(term: "\(artist) \(title)", entity: "song", country: country)
            guard let small = found.first(where: { matches($0.trackName ?? "", $0.artistName ?? "") })?.artworkUrl100,
                  let url = URL(string: small.replacingOccurrences(of: "100x100bb", with: "3000x3000bb")) else { continue }
            lock.withLock { cache[key] = url }
            return url
        }
        return nil
    }

    private static func items(term: String, entity: String, country: String) async -> [Response.Item] {
        var comps = URLComponents(string: "https://itunes.apple.com/search")!
        comps.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: entity),
            URLQueryItem(name: "limit", value: "15"),
            URLQueryItem(name: "country", value: country),
        ]
        guard let url = comps.url else { return [] }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let res = try? JSONDecoder().decode(Response.self, from: data) else { return [] }
        return res.results
    }

    private static func search(artist: String, album: String, country: String) async -> URL? {
        let results = await items(term: "\(artist) \(clean(album))", entity: "album", country: country)
        let wantedAlbum = normalize(clean(album))
        let wantedArtist = normalize(artist)
        let match = results.first { item in
            let a = normalize(clean(item.collectionName ?? ""))
            let ar = normalize(item.artistName ?? "")
            let albumOK = !a.isEmpty && (a == wantedAlbum || a.contains(wantedAlbum) || wantedAlbum.contains(a))
            let artistOK = ar.contains(wantedArtist) || wantedArtist.contains(ar)
            return albumOK && artistOK
        }
        guard let small = match?.artworkUrl100 else { return nil }
        return URL(string: small.replacingOccurrences(of: "100x100bb", with: "3000x3000bb"))
    }

    /// Enlève « (Deluxe) », « - Single », etc.
    private static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\s+-\s+.*$"#, with: "", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }

    private static func normalize(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber }
    }
}
