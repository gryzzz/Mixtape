import Foundation

/// Spotify ne donne que des pochettes 640 × 640 : trop petit pour un écran entier.
/// On cherche la même pochette en 3000 × 3000 dans le catalogue public d'Apple
/// (iTunes Search API : gratuite, sans compte). Même logique que `ArtworkService` sur Windows.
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

    /// Réponses déjà connues ; nil = cherché, rien trouvé (pas de nouvelle demande à chaque écoute).
    private static var cache: [String: URL?] = [:]
    private static let lock = NSLock()

    /// Plusieurs catalogues : une pochette absente en Belgique existe souvent ailleurs.
    static let countries = ["BE", "FR", "US", "GB"]

    /// La pochette HD du morceau : par l'album d'abord, puis par le titre.
    /// - `matches` : (titre trouvé, artiste trouvé) est-il le bon morceau ?
    /// - `check` : reçoit l'adresse d'un petit aperçu (200 px) et dit si c'est bien la même image ;
    ///   nil quand on n'a rien à comparer.
    static func find(artist: String, album: String, title: String,
                     matches: (String, String) -> Bool,
                     check: ((URL) async -> Bool)?) async -> URL? {
        guard !artist.isEmpty else { return nil }
        let key = "\(artist)|\(album)|\(title)".lowercased()
        let known: URL?? = lock.withLock { cache[key] }
        if let known { return known }

        var steps: [(entity: String, term: String, country: String)] = []
        if !album.isEmpty {
            let short = clean(album)
            let term = "\(artist) \(short.isEmpty ? album : short)"
            for country in countries { steps.append((entity: "album", term: term, country: country)) }
        }
        if !title.isEmpty {
            for country in ["BE", "US"] { steps.append((entity: "song", term: "\(artist) \(title)", country: country)) }
        }

        var tried = Set<String>()
        var complete = true
        for step in steps {
            guard let results = await items(term: step.term, entity: step.entity, country: step.country) else {
                complete = false   // réseau : on réessaiera la prochaine fois
                continue
            }
            // les meilleurs noms d'abord, puis l'ordre d'Apple
            var ranked: [[String]] = [[], [], []]
            for item in results {
                guard let address = item.artworkUrl100 else { continue }
                if step.entity == "album" {
                    guard sameArtist(item.artistName ?? "", artist),
                          let rank = albumRank(item.collectionName ?? "", album) else { continue }
                    ranked[rank].append(address)
                } else if matches(item.trackName ?? "", item.artistName ?? "") {
                    ranked[0].append(address)
                }
            }
            let small = ranked.flatMap { $0 }
            for address in small.prefix(4) where tried.count < 8 && tried.insert(address).inserted {
                guard let hd = sized(address, 3000), let preview = sized(address, 200) else { continue }
                if let check, !(await check(preview)) { continue }
                lock.withLock { cache[key] = .some(hd) }
                return hd
            }
        }
        if complete { lock.withLock { cache[key] = .some(nil) } }
        return nil
    }

    /// nil : pas de réponse (réseau coupé, limite d'Apple atteinte).
    private static func items(term: String, entity: String, country: String) async -> [Response.Item]? {
        var comps = URLComponents(string: "https://itunes.apple.com/search")!
        comps.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: entity),
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "country", value: country),
        ]
        guard let url = comps.url else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let res = try? JSONDecoder().decode(Response.self, from: data) else { return nil }
        return res.results
    }

    // MARK: Choix du bon résultat (fonctions pures, testées)

    /// L'adresse donnée par Apple, à une autre taille.
    static func sized(_ address: String, _ side: Int) -> URL? {
        guard address.contains("100x100bb") else { return nil }
        return URL(string: address.replacingOccurrences(of: "100x100bb", with: "\(side)x\(side)bb"))
    }

    /// 0 : même nom exact, 1 : même album sans « (Deluxe) » ni « - Single », 2 : même début, nil : un autre album.
    static func albumRank(_ found: String, _ wanted: String) -> Int? {
        let exactFound = normalize(found), exactWanted = normalize(wanted)
        guard !exactFound.isEmpty, !exactWanted.isEmpty else { return nil }
        if exactFound == exactWanted { return 0 }
        let f = normalize(clean(found)), w = normalize(clean(wanted))
        guard !f.isEmpty, !w.isEmpty else { return nil }
        if f == w { return 1 }
        // noms courts (« Love », « 30 ») : trop d'albums commencent pareil
        if min(f.count, w.count) >= 5, f.hasPrefix(w) || w.hasPrefix(f) { return 2 }
        return nil
    }

    static func sameArtist(_ found: String, _ wanted: String) -> Bool {
        let f = normalize(found), w = normalize(wanted)
        guard !f.isEmpty, !w.isEmpty else { return false }
        return f == w || (min(f.count, w.count) >= 3 && (f.contains(w) || w.contains(f)))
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
