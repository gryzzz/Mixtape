import Foundation

/// Tempo (BPM) d'un morceau, pris dans le catalogue public de Deezer (gratuit, sans compte).
/// Sert à faire battre le halo et la pochette 3D en rythme, sans écouter le son du Mac.
enum TempoService {
    private struct Search: Decodable {
        struct Item: Decodable { let id: Int; let duration: Int? }
        let data: [Item]?
    }

    private struct Track: Decodable { let bpm: Double? }

    private static var cache: [String: Double] = [:]
    private static let lock = NSLock()

    static func bpm(artist: String, title: String, duration: Double) async -> Double? {
        let key = "\(artist)|\(title)".lowercased()
        lock.lock()
        let cached = cache[key]
        lock.unlock()
        if let cached { return cached > 0 ? cached : nil }

        let cleanTitle = clean(title)
        let queries = [
            "artist:\"\(artist)\" track:\"\(cleanTitle)\"",
            "\(artist) \(cleanTitle)",
        ]
        for q in queries {
            guard let id = await searchID(q, duration: duration) else { continue }
            if let bpm = await trackBPM(id), bpm > 40, bpm < 260 {
                store(key, bpm)
                return bpm
            }
        }
        store(key, 0)
        return nil
    }

    private static func store(_ key: String, _ value: Double) {
        lock.lock()
        cache[key] = value
        lock.unlock()
    }

    private static func searchID(_ q: String, duration: Double) async -> Int? {
        var comps = URLComponents(string: "https://api.deezer.com/search")!
        comps.queryItems = [URLQueryItem(name: "q", value: q), URLQueryItem(name: "limit", value: "10")]
        guard let url = comps.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let res = try? JSONDecoder().decode(Search.self, from: data),
              let items = res.data, !items.isEmpty else { return nil }
        let best = items.min { abs(Double($0.duration ?? 0) - duration) < abs(Double($1.duration ?? 0) - duration) }
        guard let best else { return nil }
        if duration > 0, let d = best.duration, abs(Double(d) - duration) > 8 { return nil }
        return best.id
    }

    private static func trackBPM(_ id: Int) async -> Double? {
        guard let url = URL(string: "https://api.deezer.com/track/\(id)"),
              let (data, _) = try? await URLSession.shared.data(from: url),
              let track = try? JSONDecoder().decode(Track.self, from: data) else { return nil }
        return track.bpm
    }

    private static func clean(_ title: String) -> String {
        var t = title.replacingOccurrences(of: #"\s*[\(\[](feat|ft|with|prod)[^\)\]]*[\)\]]"#,
                                           with: "", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: #"\s+-\s+.*$"#, with: "", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }
}

/// Calcule l'intensité du « battement » (0 → 1) à une position donnée du morceau.
enum Beat {
    /// Intensité moyenne : rapide en montée, retombée en douceur, temps forts toutes les 4 mesures.
    static func level(position: Double, bpm: Double, offset: Double) -> Double {
        guard bpm > 0 else { return 0 }
        let period = 60.0 / bpm
        let t = position - offset + 0.03
        var beats = t / period
        if beats < 0 { beats += (floor(-beats) + 1) * 4 }
        let phase = beats - floor(beats)
        let index = Int(floor(beats))
        let strong = index % 4 == 0 ? 1.0 : 0.72
        return exp(-phase * 5.5) * strong
    }
}
