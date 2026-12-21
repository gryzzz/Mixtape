import Foundation
import Observation

enum LyricsState: Equatable {
    case idle, loading, synced([LyricLine]), plainOnly, instrumental, notFound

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

    func load(for track: TrackInfo) {
        currentID = track.id
        if let cached = cache[track.id] {
            state = cached
            return
        }
        state = .loading
        Task {
            let result = await LRCLib.fetch(title: track.name, artist: track.primaryArtist,
                                            album: track.album, duration: track.duration)
            cache[track.id] = result
            if currentID == track.id { state = result }
        }
    }

    /// Charge à l'avance les paroles du prochain titre : elles s'affichent dès sa première seconde.
    func prefetch(id: String, name: String, artist: String, album: String, duration: Double) {
        guard cache[id] == nil, !prefetching.contains(id) else { return }
        prefetching.insert(id)
        Task {
            let result = await LRCLib.fetch(title: name, artist: artist, album: album, duration: duration)
            cache[id] = result
            prefetching.remove(id)
            if currentID == id, case .loading = state { state = result }
        }
    }
    @ObservationIgnored private var prefetching: Set<String> = []
}

/// Paroles synchronisées gratuites depuis lrclib.net
enum LRCLib {
    private struct Item: Decodable {
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
        let duration: Double?
    }

    static func fetch(title: String, artist: String, album: String, duration: Double) async -> LyricsState {
        // 1. Correspondance exacte
        let exact: Item? = await get("/api/get", [
            "track_name": title,
            "artist_name": artist,
            "album_name": album,
            "duration": String(Int(duration.rounded())),
        ])
        if let exact {
            let s = state(from: exact)
            if case .synced = s { return s }
            if s == .instrumental { return s }
        }

        // 2. Recherche plus large avec un titre nettoyé
        let items: [Item]? = await get("/api/search", [
            "track_name": cleanTitle(title),
            "artist_name": artist,
        ])
        if let items, !items.isEmpty {
            let sorted = items.sorted {
                abs(($0.duration ?? 0) - duration) < abs(($1.duration ?? 0) - duration)
            }
            let synced = sorted.filter { !($0.syncedLyrics ?? "").isEmpty }
            if let best = synced.first(where: { abs(($0.duration ?? duration) - duration) < 6 }) ?? synced.first {
                return state(from: best)
            }
            if sorted.contains(where: { $0.instrumental == true }) { return .instrumental }
            if sorted.contains(where: { !($0.plainLyrics ?? "").isEmpty }) { return .plainOnly }
        }
        if let exact { return state(from: exact) }
        return .notFound
    }

    private static func state(from item: Item) -> LyricsState {
        if item.instrumental == true { return .instrumental }
        if let s = item.syncedLyrics, !s.isEmpty {
            let lines = parse(s)
            if !lines.isEmpty { return .synced(lines) }
        }
        if let p = item.plainLyrics, !p.isEmpty { return .plainOnly }
        return .notFound
    }

    private static func get<T: Decodable>(_ path: String, _ query: [String: String]) async -> T? {
        var comps = URLComponents(string: "https://lrclib.net" + path)!
        comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = comps.url else { return nil }
        var req = URLRequest(url: url)
        req.setValue("MixtapeMac/1.0 (app perso macOS)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 12
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func cleanTitle(_ title: String) -> String {
        var t = title
        t = t.replacingOccurrences(of: #"\s*[\(\[](feat|ft|with|prod)[^\)\]]*[\)\]]"#,
                                   with: "", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: #"\s+-\s+.*$"#, with: "", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }

    /// Lit le format LRC : « [01:23.45] paroles »
    static func parse(_ lrc: String) -> [LyricLine] {
        var raw: [(Double, String, [Double]?)] = []
        for full in lrc.components(separatedBy: .newlines) {
            var line = Substring(full)
            var times: [Double] = []
            while line.hasPrefix("["), let close = line.firstIndex(of: "]") {
                let tag = line[line.index(after: line.startIndex)..<close]
                let parts = tag.split(separator: ":", maxSplits: 1)
                guard parts.count == 2,
                      let m = Double(parts[0]),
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
            .map { LyricLine(id: $0.offset, time: $0.element.0, text: $0.element.1, wordTimes: $0.element.2) }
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
