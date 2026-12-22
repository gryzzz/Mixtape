import Foundation
import Observation

enum LyricsState: Equatable {
    case idle, loading, synced([LyricLine]), plainOnly(String), instrumental, notFound

    var isSynced: Bool {
        if case .synced(let l) = self { return !l.isEmpty }
        return false
    }
}

@MainActor
@Observable
final class LyricsStore {
    private(set) var state: LyricsState = .idle
    @ObservationIgnored private var currentID = ""
    @ObservationIgnored private var cache: [String: LyricsState] = [:]
    @ObservationIgnored private var prefetching: Set<String> = []

    func load(for track: TrackInfo) {
        currentID = track.id
        if track.id == DemoSong.id { state = .synced(DemoSong.lines); return }
        if track.isSpoken { state = .notFound; return }
        if let cached = cache[track.id] {
            state = cached
            return
        }
        if let stored = LyricsDisk.load(track.id) {
            remember(stored.state, id: track.id)
            state = stored.state
            if !stored.fresh { Task { await refresh(track) } }
            return
        }
        state = .loading
        Task { await fetch(track, attempt: 0) }
    }

    /// En mémoire : seulement les derniers titres (l'app reste ouverte des semaines), le disque garde les autres.
    private func remember(_ result: LyricsState, id: String) {
        if cache.count >= 80 { cache = cache.filter { $0.key == currentID } }
        cache[id] = result
    }

    /// Garde un résultat en mémoire et sur le disque.
    /// Durée inconnue (lecteur web qui démarre) : le bon titre n'est pas certain, donc pas sur le disque.
    private func keep(_ result: LyricsState, id: String, duration: Double) {
        remember(result, id: id)
        guard duration > 0 else { return }
        Task.detached(priority: .utility) {
            LyricsDisk.save(result, id: id)
            LyricsDisk.clean()
        }
    }

    /// Paroles du disque déjà à l'écran, mais anciennes : on regarde s'il existe mieux.
    private func refresh(_ track: TrackInfo) async {
        let (result, sure) = await LRCLib.fetch(title: track.name, artist: track.artist,
                                                album: track.album, duration: track.duration)
        let known = cache[track.id]?.isSynced ?? false
        // jamais moins bien que ce qu'on a : une version synchronisée ne disparaît pas
        guard result.isSynced || (sure && !known && result != .notFound) else { return }
        keep(result, id: track.id, duration: track.duration)
        if currentID == track.id, state != result { state = result }
    }

    /// Plus aucun titre : rien à afficher.
    func clear() {
        currentID = ""
        state = .idle
    }

    /// Cherche les paroles. Si le réseau a flanché, on réessaie un peu plus tard
    /// (sans garder « introuvable » en mémoire pour ce titre).
    private func fetch(_ track: TrackInfo, attempt: Int) async {
        let (result, sure) = await LRCLib.fetch(title: track.name, artist: track.artist,
                                                album: track.album, duration: track.duration)
        if sure || result.isSynced { keep(result, id: track.id, duration: track.duration) }
        guard currentID == track.id else { return }
        if case .loading = state { state = result } else if result.isSynced || sure { state = result }
        if !sure && !result.isSynced && attempt < 2 {
            try? await Task.sleep(for: .seconds(attempt == 0 ? 15 : 45))
            if currentID == track.id, cache[track.id] == nil { await fetch(track, attempt: attempt + 1) }
        }
    }

    /// Charge à l'avance les paroles du prochain titre : elles s'affichent dès sa première seconde.
    func prefetch(id: String, name: String, artist: String, album: String, duration: Double) {
        guard cache[id] == nil, !prefetching.contains(id) else { return }
        if let stored = LyricsDisk.load(id), stored.fresh { remember(stored.state, id: id); return }
        prefetching.insert(id)
        Task {
            let (result, sure) = await LRCLib.fetch(title: name, artist: artist, album: album, duration: duration)
            if sure || result.isSynced { keep(result, id: id, duration: duration) }
            prefetching.remove(id)
            if currentID == id, case .loading = state { state = result }
        }
    }
}

/// Paroles synchronisées gratuites depuis lrclib.net (base libre, sans clé, faite pour ça).
/// Même logique que LyricsService côté Windows : garder les deux identiques.
enum LRCLib {
    private struct Item: Decodable {
        let trackName: String?
        let artistName: String?
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
        let duration: Double?

        var isSynced: Bool { !(syncedLyrics ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        var plainText: String { (plainLyrics ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        var hasPlain: Bool { !plainText.isEmpty }
    }

    private enum Reply<T> { case ok(T), notFound, failed }

    /// Renvoie les paroles et « sûr » = la réponse est définitive (aucune erreur réseau en chemin).
    static func fetch(title: String, artist: String, album: String, duration: Double) async -> (LyricsState, Bool) {
        let artists = LyricsMatch.artists(artist)
        let primary = artists.first ?? artist
        let titles = LyricsMatch.titleVariants(title)
        let clean = titles.count > 1 ? titles[1] : titles[0]
        let bare = titles.last ?? clean
        var sure = true
        var pool: [Item] = []

        // Le meilleur résultat trouvé jusqu'ici : synchronisé, bon titre, bon artiste, durée à ±3 s.
        func good() -> Item? {
            pool.compactMap { item -> (Item, Double)? in
                guard item.isSynced, let sc = score(item, titles: titles, artists: artists, duration: duration),
                      sc <= 3 else { return nil }
                return (item, sc)
            }.min { $0.1 < $1.1 }?.0
        }

        // 1. Correspondance exacte (LRCLIB tolère ±2 s sur la durée)
        if duration > 0, !album.isEmpty {
            switch await get(Item.self, "/api/get", [
                "track_name": title, "artist_name": primary, "album_name": album,
                "duration": String(Int(duration.rounded())),
            ]) {
            case .ok(let item):
                if item.instrumental == true { return (.instrumental, true) }
                if item.isSynced, case .synced(let l) = state(from: item) { return (.synced(l), true) }
                pool.append(item)
            case .notFound: break
            case .failed: sure = false
            }
        }

        // 2. Recherches de plus en plus larges, on s'arrête dès qu'un bon résultat apparaît
        var queries: [[String: String]] = [["track_name": clean, "artist_name": primary]]
        queries.append(["q": "\(bare) \(primary)"])
        if bare != clean { queries.append(["track_name": bare, "artist_name": primary]) }
        queries.append(["track_name": bare])
        for q in queries {
            if let g = good() { return (state(from: g), true) }
            switch await get([Item].self, "/api/search", q) {
            case .ok(let items): pool.append(contentsOf: items)
            case .notFound: break
            case .failed: sure = false
            }
        }

        // 3. Le plus proche parmi ce qui reste acceptable
        let ranked = pool.compactMap { item in
            score(item, titles: titles, artists: artists, duration: duration).map { (item, $0) }
        }.sorted { $0.1 < $1.1 }
        if let best = ranked.first(where: { $0.0.isSynced }) { return (state(from: best.0), true) }
        if let first = ranked.first, first.0.instrumental == true { return (.instrumental, sure) }
        if let plain = ranked.first(where: { $0.0.hasPlain }) { return (.plainOnly(plain.0.plainText), sure) }
        return (.notFound, sure)
    }

    /// Plus c'est bas, mieux c'est. nil = ce n'est pas ce titre.
    private static func score(_ item: Item, titles: [String], artists: [String], duration: Double) -> Double? {
        LyricsMatch.score(title: item.trackName ?? "", artist: item.artistName ?? "", length: item.duration ?? 0,
                          titles: titles, artists: artists, duration: duration)
    }

    private static func state(from item: Item) -> LyricsState {
        if item.instrumental == true { return .instrumental }
        if let s = item.syncedLyrics, !s.isEmpty {
            let lines = parse(s)
            if !lines.isEmpty { return .synced(lines) }
        }
        if item.hasPlain { return .plainOnly(item.plainText) }
        return .notFound
    }

    private static func get<T: Decodable>(_ type: T.Type, _ path: String, _ query: [String: String]) async -> Reply<T> {
        var comps = URLComponents(string: "https://lrclib.net" + path)!
        comps.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = comps.url else { return .failed }
        var req = URLRequest(url: url)
        req.setValue("Mixtape (https://github.com/gryzzz/mixtape)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 10
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let code = (resp as? HTTPURLResponse)?.statusCode
        else { return .failed }
        if code == 404 { return .notFound }
        guard code == 200, let value = try? JSONDecoder().decode(T.self, from: data) else { return .failed }
        return .ok(value)
    }

    /// Lit le format LRC : « [01:23.45] paroles », avec [offset:±ms] et les mots datés <mm:ss.xx>.
    static func parse(_ lrc: String) -> [LyricLine] {
        var raw: [(Double, String, [Double]?)] = []
        var shift = 0.0
        for full in lrc.components(separatedBy: .newlines) {
            var line = Substring(full.trimmingCharacters(in: .whitespaces))
            var times: [Double] = []
            while line.hasPrefix("["), let close = line.firstIndex(of: "]") {
                let tag = line[line.index(after: line.startIndex)..<close]
                let parts = tag.split(separator: ":", maxSplits: 1)
                guard parts.count == 2 else { break }
                if parts[0].lowercased() == "offset" {
                    // décalage global du fichier, en millisecondes (positif = paroles plus tôt)
                    shift = (Double(parts[1].trimmingCharacters(in: .whitespaces)) ?? 0) / 1000
                    line = line[line.index(after: close)...]
                    continue
                }
                guard let m = Double(parts[0]),
                      let s = Double(parts[1].replacingOccurrences(of: ",", with: "."))
                else { break }
                times.append(m * 60 + s)
                line = line[line.index(after: close)...]
            }
            let (text, wordTimes) = Self.wordTags(String(line))
            for t in times { raw.append((t, text, wordTimes)) }
        }
        return raw.sorted { $0.0 < $1.0 }
            .enumerated()
            .map {
                LyricLine(id: $0.offset, time: max(0, $0.element.0 - shift), text: $0.element.1,
                          wordTimes: $0.element.2?.map { max(0, $0 - shift) })
            }
    }

    /// Paroles « enrichies » : <mm:ss.xx> avant chaque mot. Renvoie le texte propre et l'heure de chaque mot.
    static func wordTags(_ raw: String) -> (String, [Double]?) {
        guard raw.contains("<") else { return (raw.trimmingCharacters(in: .whitespaces), nil) }
        var words: [String] = []
        var times: [Double] = []
        var current: Double?
        var rest = Substring(raw)
        while !rest.isEmpty {
            if rest.hasPrefix("<"), let close = rest.firstIndex(of: ">") {
                let tag = rest[rest.index(after: rest.startIndex)..<close]
                let parts = tag.split(separator: ":", maxSplits: 1)
                if parts.count == 2, let m = Double(parts[0]),
                   let sec = Double(parts[1].replacingOccurrences(of: ",", with: ".")) {
                    current = m * 60 + sec
                }
                rest = rest[rest.index(after: close)...]
                continue
            }
            // « < » sans « > » (ex. « I <3 you ») : gardé comme du texte, sinon la boucle ne finit jamais
            let from = rest.hasPrefix("<") ? rest.index(after: rest.startIndex) : rest.startIndex
            let end = rest[from...].firstIndex(where: { $0 == "<" }) ?? rest.endIndex
            for w in rest[..<end].split(separator: " ") where !w.isEmpty {
                words.append(String(w))
                times.append(current ?? (times.last ?? 0))
            }
            rest = rest[end...]
        }
        let text = words.joined(separator: " ")
        let ok = !words.isEmpty && times.allSatisfy { $0 > 0 }
        return (text, ok ? times : nil)
    }
}

/// Nettoyage des titres et comparaison souple (accents, apostrophes, « feat. », « Remastered »…).
enum LyricsMatch {
    /// Mots qui signalent une mention de version à enlever : « (Remastered 2011) », « - Live at… »
    private static let versionWords = #"remaster|live|version|edit|mix|mono|stereo|deluxe|bonus|acoustic|acoustique|explicit|clean|sped|slowed|reverb|from|bande originale|soundtrack|anniversary|demo|session"#

    /// Variantes du titre, de la plus fidèle à la plus courte (sans doublons).
    static func titleVariants(_ title: String) -> [String] {
        var t = title
        for (a, b) in [("’", "'"), ("‘", "'"), ("“", "\""), ("”", "\""), ("–", "-"), ("—", "-"), ("\u{00A0}", " ")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        t = squash(t)
        // 1. sans les invités : (feat. X), [with Y], « feat. Z » sans parenthèses
        var noFeat = t.replacingOccurrences(of: #"\s*[\(\[](feat\.?|ft\.?|featuring|with|avec|prod\.?)\s[^\)\]]*[\)\]]"#,
                                            with: "", options: [.regularExpression, .caseInsensitive])
        noFeat = noFeat.replacingOccurrences(of: #"\s+(feat\.?|ft\.?|featuring)\s.*$"#,
                                             with: "", options: [.regularExpression, .caseInsensitive])
        // 2. sans les mentions de version, entre parenthèses ou après un tiret
        var noVersion = noFeat.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*\b(\#(versionWords))[^\)\]]*[\)\]]"#,
                                                    with: "", options: [.regularExpression, .caseInsensitive])
        noVersion = noVersion.replacingOccurrences(of: #"\s+-\s+[^-]*\b(\#(versionWords)).*$"#,
                                                   with: "", options: [.regularExpression, .caseInsensitive])
        // 3. le titre nu : plus aucune parenthèse ni tiret
        var bare = noVersion.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
        bare = bare.replacingOccurrences(of: #"\s+-\s+.*$"#, with: "", options: .regularExpression)
        var out: [String] = []
        for v in [t, noFeat, noVersion, bare].map(squash) where !v.isEmpty && !out.contains(v) { out.append(v) }
        return out.isEmpty ? [title] : out
    }

    /// Titres des vidéos web : « Sade - Pearls (Official Video) » de la chaîne « SadeVEVO » → Sade, Pearls.
    /// `video` : la page est YouTube (pas YouTube Music), où « Artiste - Titre » est la règle.
    static func web(title: String, artist: String, video: Bool) -> (title: String, artist: String) {
        var channel = artist.trimmingCharacters(in: .whitespaces)
        var bare = squash(title)
        // chaîne « Artiste - Topic » : le titre est déjà propre
        if channel.hasSuffix(" - Topic") { return (bare, String(channel.dropLast(8))) }
        if channel.hasSuffix("VEVO"), channel.count > 4 { channel = String(channel.dropLast(4)).trimmingCharacters(in: .whitespaces) }

        let noise = #"\s*[\(\[][^\)\]]*\b(official|officiel|officielle|video|vidéo|clip|audio|lyrics?|paroles|visuali[sz]er|hd|hq|4k)\b[^\)\]]*[\)\]]"#
        let cleaned = squash(bare.replacingOccurrences(of: noise, with: "", options: [.regularExpression, .caseInsensitive]))
        let noisy = cleaned != bare && !cleaned.isEmpty
        if noisy { bare = cleaned }

        let normal = bare.replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
        guard let dash = normal.range(of: " - ") else { return (bare, channel) }
        let left = normal[..<dash.lowerBound].trimmingCharacters(in: .whitespaces)
        let right = normal[dash.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !left.isEmpty, !right.isEmpty else { return (bare, channel) }
        if sameArtist(left, [channel]) { return (right, left) }
        if sameArtist(right, [channel]) { return (left, right) }
        return video || noisy ? (right, left) : (bare, channel)
    }

    /// Les artistes séparés (« A, B & C feat. D » → [A, B, C, D]).
    static func artists(_ artist: String) -> [String] {
        let parts = artist.replacingOccurrences(of: #"\s+(feat\.?|ft\.?|featuring|&|x|et|and|with)\s+"#, with: ",",
                                                options: [.regularExpression, .caseInsensitive])
            .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        // l'artiste tel quel d'abord (certains noms contiennent « & »), puis chacun
        let first = artist.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces) ?? artist
        var out = [first]
        for p in parts where !out.contains(p) { out.append(p) }
        return out.filter { !$0.isEmpty }
    }

    /// Note d'un résultat : plus c'est bas, mieux c'est. nil = ce n'est pas ce titre.
    ///
    /// L'artiste doit toujours correspondre : « Today » existe chez des dizaines d'artistes, et
    /// mieux vaut aucune parole que celles d'une autre chanson (issue #2).
    static func score(title: String, artist: String, length: Double,
                      titles: [String], artists: [String], duration: Double) -> Double? {
        guard sameTitle(title, titles), sameArtist(artist, artists) else { return nil }
        let gap = duration > 0 && length > 0 ? abs(length - duration) : 0
        // une durée trop différente = autre version (live, remix…) : paroles décalées
        guard gap <= 10 else { return nil }
        if exactTitle(title, titles) { return gap }
        // titre seulement proche (« Love » / « Love You ») : la durée doit vraiment coller
        return gap <= 2 ? gap + 4 : nil
    }

    /// Le même titre, sans tolérer un début commun.
    static func exactTitle(_ found: String, _ variants: [String]) -> Bool {
        let names = [key(found), key(titleVariants(found).last ?? found)].filter { !$0.isEmpty }
        return variants.contains { names.contains(key($0)) }
    }

    static func sameTitle(_ found: String, _ variants: [String]) -> Bool {
        let f = key(titleVariants(found).last ?? found)
        let full = key(found)
        guard !f.isEmpty else { return false }
        for v in variants {
            let k = key(v)
            if k.isEmpty { continue }
            if k == f || k == full { return true }
            if min(k.count, f.count) >= 4 && (k.hasPrefix(f) || f.hasPrefix(k)) { return true }
        }
        return false
    }

    static func sameArtist(_ found: String, _ artists: [String]) -> Bool {
        let f = key(found)
        guard !f.isEmpty else { return false }
        return artists.contains { a in
            let k = key(a)
            return !k.isEmpty && (f == k || (k.count >= 3 && f.contains(k)) || (f.count >= 3 && k.contains(f)))
        }
    }

    /// Lettres et chiffres seulement, en minuscules et sans accents (« Beyoncé » = « beyonce »).
    static func key(_ s: String) -> String {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "&", with: "and")
        return String(folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(Character.init))
    }

    private static func squash(_ s: String) -> String {
        s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}
