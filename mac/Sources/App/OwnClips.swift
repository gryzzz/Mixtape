import AppKit
import AVFoundation
import UniformTypeIdentifiers

/// Vidéos choisies par l'utilisateur pour un titre précis (quand Apple n'a pas le clip, ou à la place).
///
/// La vidéo est copiée dans ~/Library/Application Support/Mixtape/Clips : l'original peut être déplacé
/// ou supprimé. Pas d'index : le nom du fichier vient de la clé du titre (`MusicVideoMatch.cacheKey`).
@MainActor
enum OwnClips {
    nonisolated private static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Mixtape/Clips", isDirectory: true)
    }

    /// La vidéo gardée pour ce titre, ou nil (jamais choisie, ou fichier disparu).
    static func file(for key: String) -> URL? {
        existing(MusicVideoMatch.hash(key)).first
    }

    /// Oublie la vidéo de ce titre (la copie seulement, jamais le fichier d'origine).
    static func remove(for key: String) {
        for url in existing(MusicVideoMatch.hash(key)) { try? FileManager.default.removeItem(at: url) }
    }

    /// Demande une vidéo et la garde pour ce titre. `done(false)` : annulé, illisible ou copie impossible.
    static func choose(for key: String, title: String, done: @escaping (Bool) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = title.isEmpty ? T("Choisir une vidéo pour ce titre")
                                      : T("Choisir une vidéo pour ce titre") + " : " + title
        panel.prompt = T("Choisir")

        // l'app n'a pas d'icône dans le Dock : sans ça, la fenêtre s'ouvre derrière les autres
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { response in
            Task { @MainActor in
                guard response == .OK, let source = panel.url else { done(false); return }
                let name = MusicVideoMatch.hash(key)
                let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
                    guard await isVideo(source) else { return false }
                    return store(source, name: name)
                }.value
                done(ok)
            }
        }
    }

    // MARK: Fichiers (utilisables hors du fil principal)

    /// Les fichiers gardés sous ce nom, quelle que soit l'extension.
    nonisolated private static func existing(_ name: String) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return items.filter { $0.deletingPathExtension().lastPathComponent == name }
    }

    /// Vrai si macOS sait lire le fichier et qu'il contient une image (pas seulement du son).
    nonisolated private static func isVideo(_ url: URL) async -> Bool {
        let asset = AVURLAsset(url: url)
        guard let playable = try? await asset.load(.isPlayable), playable,
              let tracks = try? await asset.loadTracks(withMediaType: .video) else { return false }
        return !tracks.isEmpty
    }

    /// Copie d'abord sous un nom provisoire : si la copie échoue, l'ancienne vidéo reste en place.
    nonisolated private static func store(_ source: URL, name: String) -> Bool {
        let fm = FileManager.default
        let dir = folder
        let temp = dir.appendingPathComponent("copie-" + UUID().uuidString)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: temp)
            for old in existing(name) { try fm.removeItem(at: old) }
            let ext = source.pathExtension.isEmpty ? "mov" : source.pathExtension.lowercased()
            try fm.moveItem(at: temp, to: dir.appendingPathComponent(name + "." + ext))
            return true
        } catch {
            try? fm.removeItem(at: temp)
            return false
        }
    }
}
