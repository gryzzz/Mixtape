import Foundation
import CryptoKit

/// Paroles déjà vues, gardées sur le disque : elles s'affichent tout de suite, même sans Internet.
/// Même logique que LyricsDisk côté Windows : garder les deux identiques.
enum LyricsDisk {
    /// À augmenter quand la recherche des paroles change : les anciens fichiers ne comptent plus.
    static let version = 1
    /// Nombre de chansons gardées ; au-delà, les moins écoutées récemment partent.
    static let limit = 600

    private struct Entry: Codable {
        var version: Int
        var saved: Date
        var kind: String
        var lines: [LyricLine]?
        var plain: String?
    }

    static var folder: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Mixtape Mac/Paroles", isDirectory: true)
    }

    /// Combien de temps on s'y fie sans revérifier : une version synchronisée change rarement,
    /// une version sans les heures peut être remplacée par une meilleure n'importe quand.
    static func maxAge(synced: Bool) -> TimeInterval { (synced ? 60 : 3) * 86_400 }

    static func fileName(_ id: String) -> String {
        SHA256.hash(data: Data(id.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined() + ".json"
    }

    /// Paroles gardées, et « fresh » = inutile de redemander à lrclib.net.
    static func load(_ id: String, in folder: URL = LyricsDisk.folder, now: Date = Date()) -> (state: LyricsState, fresh: Bool)? {
        let url = folder.appendingPathComponent(fileName(id))
        guard let data = try? Data(contentsOf: url),
              let entry = try? JSONDecoder().decode(Entry.self, from: data), entry.version == version else { return nil }
        let state: LyricsState
        switch entry.kind {
        case "synced":
            guard let lines = entry.lines, !lines.isEmpty else { return nil }
            state = .synced(lines)
        case "plain":
            guard let text = entry.plain, !text.isEmpty else { return nil }
            state = .plainOnly(text)
        case "instrumental": state = .instrumental
        default: return nil
        }
        // date du fichier = dernière écoute (sert au ménage)
        try? FileManager.default.setAttributes([.modificationDate: now], ofItemAtPath: url.path)
        return (state, now.timeIntervalSince(entry.saved) < maxAge(synced: state.isSynced))
    }

    static func save(_ state: LyricsState, id: String, in folder: URL = LyricsDisk.folder, now: Date = Date()) {
        var entry = Entry(version: version, saved: now, kind: "")
        switch state {
        case .synced(let lines) where !lines.isEmpty: entry.kind = "synced"; entry.lines = lines
        case .plainOnly(let text) where !text.isEmpty: entry.kind = "plain"; entry.plain = text
        case .instrumental: entry.kind = "instrumental"
        default: return   // « introuvable » n'est jamais gardé : les paroles arriveront peut-être demain
        }
        guard let data = try? JSONEncoder().encode(entry) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: folder.appendingPathComponent(fileName(id)), options: .atomic)
    }

    /// Enlève les chansons écoutées il y a le plus longtemps. Ne touche qu'aux fichiers de ce dossier de cache.
    static func clean(in folder: URL = LyricsDisk.folder, keeping limit: Int = LyricsDisk.limit) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey]))?
            .filter { $0.pathExtension == "json" } ?? []
        guard files.count > limit else { return }
        func used(_ url: URL) -> Date {
            (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        }
        for (url, _) in files.map({ ($0, used($0)) }).sorted(by: { $0.1 > $1.1 }).dropFirst(limit) {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
