import Foundation
import AppKit
import SwiftUI
import Observation
import IOKit.ps
import AVFoundation

// Clip en fond : l'extrait officiel de 30 s du clip, trouvé dans le catalogue public d'Apple
// (iTunes Search API, documentée, gratuite, sans compte ni clé). Aucune API privée.
// Même logique que Core/MusicVideo.cs côté Windows : garder les deux identiques.

/// Un extrait de clip trouvé pour un morceau.
struct MusicVideoClip: Codable, Equatable {
    /// Vidéo .m4v d'environ 30 s
    var previewURL: String
    /// Page du clip dans Apple Music
    var pageURL: String?
    var trackName: String
    var artistName: String
}

/// Choix du bon résultat : fonction pure, testée (mac/Tests/Tests.swift).
enum MusicVideoMatch {
    /// Mots qui signalent une autre vidéo que le clip officiel (gardée seulement si le titre joué les contient aussi).
    static let otherVideoWords = [
        "live", "lyric", "lyrics", "paroles", "audio", "visualizer", "visualiser", "teaser", "trailer",
        "behind the scenes", "making of", "karaoke", "acoustic", "acoustique", "remix", "performance",
        "session", "sessions", "interview", "concert", "unplugged", "en direct", "sped up", "slowed",
        "dance practice", "reaction", "commentary", "documentary", "snippet", "vertical",
    ]

    /// Jamais en fond, même faute de mieux : texte à l'écran, bande-annonce, vidéo parlée…
    static let neverWords = [
        "lyric", "lyrics", "paroles", "audio", "karaoke", "teaser", "trailer", "behind the scenes", "making of",
        "interview", "reaction", "commentary", "documentary", "snippet", "dance practice", "sped up", "slowed",
    ]

    /// Le clip officiel, sinon une autre vidéo du même titre (live, session, visualizer…).
    static func pick(_ data: Data, title: String, artist: String) -> MusicVideoClip? {
        pick(data, title: title, artist: artist, refusing: otherVideoWords)
            ?? pick(data, title: title, artist: artist, refusing: neverWords)
    }

    /// La vidéo qui correspond au morceau joué (même artiste ET même titre), ou nil en cas de doute.
    static func pick(_ data: Data, title: String, artist: String, refusing refused: [String]) -> MusicVideoClip? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else { return nil }
        let titles = LyricsMatch.titleVariants(title)
        let wantedBare = LyricsMatch.key(titles.last ?? title)
        let wantedKeys = Set(titles.map(LyricsMatch.key).filter { !$0.isEmpty })
        let wantedArtists = Set(LyricsMatch.artists(artist).map(LyricsMatch.key).filter { !$0.isEmpty })
        guard !wantedBare.isEmpty, !wantedArtists.isEmpty else { return nil }

        for r in results {
            if let kind = r["kind"] as? String, kind != "music-video" { continue }
            guard let preview = r["previewUrl"] as? String, preview.hasPrefix("https://"),
                  let name = r["trackName"] as? String, let by = r["artistName"] as? String else { continue }
            // artiste : un des noms doit être exactement le même (« Drake » ≠ « Drake Bell »)
            let foundArtists = LyricsMatch.artists(by).map(LyricsMatch.key)
            guard foundArtists.contains(where: { wantedArtists.contains($0) }) else { continue }
            // titre : même titre nu (« Love » ≠ « Love Story »)
            guard LyricsMatch.sameTitle(name, titles) else { continue }
            let foundBare = LyricsMatch.key(LyricsMatch.titleVariants(name).last ?? name)
            guard foundBare == wantedBare || wantedKeys.contains(LyricsMatch.key(name)) else { continue }
            if isOtherVideo(name, wanted: title, refusing: refused) { continue }
            let page = (r["trackViewUrl"] as? String).flatMap { $0.hasPrefix("https://") ? $0 : nil }
            return MusicVideoClip(previewURL: preview, pageURL: page, trackName: name, artistName: by)
        }
        return nil
    }

    static func isOtherVideo(_ name: String, wanted: String, refusing refused: [String] = otherVideoWords) -> Bool {
        let n = " " + words(name) + " "
        let w = " " + words(wanted) + " "
        return refused.contains { n.contains(" \($0) ") && !w.contains(" \($0) ") }
    }

    /// Minuscules sans accents, tout ce qui n'est ni lettre ni chiffre devient un espace.
    static func words(_ s: String) -> String {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
        let mapped = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(mapped).split(separator: " ").joined(separator: " ")
    }

    /// Clé du cache : artiste principal + titre nu.
    static func cacheKey(artist: String, title: String) -> String {
        let a = LyricsMatch.key(LyricsMatch.artists(artist).first ?? artist)
        let t = LyricsMatch.key(LyricsMatch.titleVariants(title).last ?? title)
        return a + "|" + t
    }

    /// Texte cherché : « artiste titre », sans feat. ni mention de version.
    static func searchTerm(artist: String, title: String) -> String {
        let a = LyricsMatch.artists(artist).first ?? artist
        let t = LyricsMatch.titleVariants(title).last ?? title
        return "\(a) \(t)"
    }

    /// Les recherches à faire, dans l'ordre : région, puis les grands catalogues (un clip absent en
    /// Belgique est souvent en France), puis le deuxième artiste d'un duo.
    static func searches(artist: String, title: String, region: String) -> [(term: String, country: String)] {
        var countries: [String] = []
        for c in [region.lowercased(), "fr", "us", "gb", "be", "ca"] where c.count == 2 && !countries.contains(c) {
            countries.append(c)
        }
        let term = searchTerm(artist: artist, title: title)
        var out = countries.map { (term: term, country: $0) }
        let names = LyricsMatch.artists(artist)
        if names.count > 1, let first = countries.first {
            out.append((term: searchTerm(artist: names[1], title: title), country: first))
        }
        return out
    }

    /// Fichiers à supprimer pour repasser sous la limite : les plus anciens d'abord.
    static func evict(_ files: [(name: String, size: Int64, date: Date)], limit: Int64) -> [String] {
        var total = files.reduce(Int64(0)) { $0 + $1.size }
        var out: [String] = []
        for f in files.sorted(by: { $0.date < $1.date }) where total > limit {
            out.append(f.name)
            total -= f.size
        }
        return out
    }

    /// Nom de fichier stable pour une adresse (FNV-1a 64 bits).
    static func hash(_ s: String) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return String(format: "%016llx", h)
    }
}

/// Au plus `max` requêtes par fenêtre glissante (Apple : environ 20 par minute).
struct RateWindow {
    let max: Int
    let seconds: TimeInterval
    private(set) var stamps: [Date] = []

    init(max: Int, seconds: TimeInterval) {
        self.max = max
        self.seconds = seconds
    }

    mutating func allow(_ now: Date = Date()) -> Bool {
        stamps.removeAll { now.timeIntervalSince($0) >= seconds }
        guard stamps.count < max else { return false }
        stamps.append(now)
        return true
    }
}

/// Recherche, cache (mémoire + disque) et téléchargement des extraits.
@MainActor
@Observable
final class MusicVideoStore {
    /// Réglage « Clip en fond » (activé par défaut)
    private(set) var enabled: Bool = UserDefaults.standard.object(forKey: "clipEnabled") as? Bool ?? true
    /// Extrait du morceau en cours, quand la vidéo est prête sur le disque
    private(set) var clip: MusicVideoClip?
    private(set) var fileURL: URL?
    /// Couleurs du clip affiché (vide tant qu'elles ne sont pas calculées)
    private(set) var colors: [NSColor] = []
    /// Sur batterie (avec le mode économie) ou en mode économie d'énergie de macOS : pas de clip
    private(set) var powerSaving = false

    /// La vidéo affichée a été choisie à la main pour ce titre (sinon : dossier « Mes clips » ou Apple)
    private var chosenByHand = false
    @ObservationIgnored private var folderStamp: Date?
    /// Essais restants quand un fichier du dossier est encore en train d'être copié
    @ObservationIgnored private var folderRetries = 0
    @ObservationIgnored private var checkingFolder = false

    @ObservationIgnored var economyEnabled: @MainActor () -> Bool = { true }
    @ObservationIgnored private var key = ""
    @ObservationIgnored private var lastTrack: (artist: String, title: String)?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var powerTimer: Timer?
    @ObservationIgnored private var limiter = RateWindow(max: 18, seconds: 60)
    @ObservationIgnored private var index: [String: Entry] = [:]

    struct Entry: Codable {
        var clip: MusicVideoClip?
        var date: Date
    }

    private static let maxBytes: Int64 = 300 * 1024 * 1024
    private static let keepDays: Double = 30
    /// « Pas de clip » : on recherche à nouveau au bout d'une semaine (les catalogues s'enrichissent)
    private static let keepMissDays: Double = 7

    static var folder: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Mixtape/Clips", isDirectory: true)
    }

    func start() {
        guard powerTimer == nil else { return }
        index = Self.loadIndex()
        refreshPower()
        let t = Timer(timeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshPower()
                self?.checkFolder()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        powerTimer = t
    }

    func setEnabled(_ on: Bool) {
        enabled = on
        UserDefaults.standard.set(on, forKey: "clipEnabled")
        if on, let t = lastTrack {
            key = ""
            load(artist: t.artist, title: t.title, immediately: true)
        } else if !on {
            task?.cancel()
            clip = nil
            fileURL = nil
            key = ""
        }
    }

    func refreshPower() {
        // sur batterie, le clip reste tant qu'il y a de la réserve (muet, 30 s en boucle, lu par la puce vidéo)
        let value = ProcessInfo.processInfo.isLowPowerModeEnabled || (economyEnabled() && Self.batteryLow)
        if value != powerSaving { powerSaving = value }
    }

    /// Débranché avec 30 % de batterie ou moins
    private static var batteryLow: Bool {
        guard let snap = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(snap)?.takeUnretainedValue(),
              (type as String) == "Battery Power",
              let sources = IOPSCopyPowerSourcesList(snap)?.takeRetainedValue() as? [CFTypeRef] else { return false }
        for s in sources {
            guard let info = IOPSGetPowerSourceDescription(snap, s)?.takeUnretainedValue() as? [String: Any],
                  let now = info[kIOPSCurrentCapacityKey] as? Int,
                  let full = info[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            return now * 100 / full <= 30
        }
        return false
    }

    func load(_ track: TrackInfo) {
        load(artist: track.artist, title: track.name, immediately: false)
    }

    /// Aucun clip à montrer (mode démo, plus de musique).
    func clear() {
        task?.cancel()
        lastTrack = nil
        key = ""
        clip = nil
        fileURL = nil
    }

    private func load(artist: String, title: String, immediately: Bool) {
        lastTrack = (artist, title)
        let k = MusicVideoMatch.cacheKey(artist: artist, title: title)
        guard k != key else { return }
        key = k
        task?.cancel()
        clip = nil
        fileURL = nil
        guard enabled, !artist.isEmpty, !title.isEmpty else { return }
        task = Task { [weak self] in await self?.find(key: k, artist: artist, title: title, immediately: immediately) }
    }

    private func find(key k: String, artist: String, title: String, immediately: Bool) async {
        // la vidéo choisie par l'utilisateur passe avant tout
        if let own = OwnClips.file(for: k) {
            await showPersonal(own, key: k, artist: artist, title: title, byHand: true)
            return
        }
        // puis son dossier « Mes clips »
        let mine = await ClipFolder.find(artist: artist, title: title)
        if Task.isCancelled || key != k { return }
        folderRetries = mine.unreadable ? 30 : 0
        if let file = mine.file {
            await showPersonal(file, key: k, artist: artist, title: title, byHand: false)
            return
        }
        var found: MusicVideoClip?
        if let e = index[k], Self.fresh(e) {
            found = e.clip
            if found == nil { return }   // déjà cherché : pas de clip pour ce titre
        } else {
            // l'utilisateur zappe vite : on attend qu'il reste sur le titre avant de chercher
            if !immediately {
                try? await Task.sleep(for: .seconds(2.5))
                if Task.isCancelled { return }
            }
            guard let (result, sure) = await search(artist: artist, title: title) else { return }
            if Task.isCancelled || key != k { return }
            if sure || result != nil {
                index[k] = Entry(clip: result, date: Date())
                saveIndex()
            }
            found = result
        }
        guard let clip = found, let file = await download(clip) else { return }
        let palette = await Self.palette(of: file)
        guard !Task.isCancelled, key == k else { return }
        withAnimation(.easeInOut(duration: 0.8)) {
            self.clip = clip
            self.fileURL = file
            self.colors = palette
            self.chosenByHand = false
        }
    }

    /// Affiche une vidéo de l'utilisateur. Adresse vide : pas de mention Apple, et rien n'est envoyé à l'économiseur.
    private func showPersonal(_ file: URL, key k: String, artist: String, title: String, byHand: Bool) async {
        let palette = await Self.palette(of: file)
        if Task.isCancelled || key != k { return }
        withAnimation(.easeInOut(duration: 0.8)) {
            clip = MusicVideoClip(previewURL: "", pageURL: nil, trackName: title, artistName: artist)
            fileURL = file
            colors = palette
            chosenByHand = byHand
        }
    }

    /// Une vidéo vient d'être ajoutée au dossier (ou retirée) : prise en compte sans changer de titre.
    private func checkFolder() {
        guard enabled, !checkingFolder, !hasOwnClip, let t = lastTrack, !t.artist.isEmpty, !t.title.isEmpty else { return }
        checkingFolder = true
        let k = key
        Task { [weak self] in
            let stamp = await ClipFolder.stamp()
            guard let self else { return }
            defer { self.checkingFolder = false }
            let changed = stamp != self.folderStamp
            guard changed || self.folderRetries > 0 else { return }
            let found = await ClipFolder.find(artist: t.artist, title: t.title)
            guard self.enabled, self.key == k, !self.hasOwnClip else { return }
            self.folderStamp = stamp
            if changed { self.folderRetries = found.unreadable ? 30 : 0 } else { self.folderRetries -= 1 }
            if let file = found.file {
                self.folderRetries = 0
                guard file.path != self.fileURL?.path else { return }
                self.task?.cancel()
                await self.showPersonal(file, key: k, artist: t.artist, title: t.title, byHand: false)
            } else if self.isPersonal {
                self.reload()   // la vidéo du dossier a été retirée
            }
        }
    }

    /// Voir `MusicVideoMatch.searches`. nil = recherche annulée.
    /// « sûr » = toutes les réponses sont arrivées (on peut retenir « pas de clip »).
    private func search(artist: String, title: String) async -> (MusicVideoClip?, Bool)? {
        let region = Locale.current.region?.identifier ?? "US"
        var sure = true
        // une vidéo live trouvée en premier attend : le clip officiel est peut-être dans un autre catalogue
        var second: MusicVideoClip?
        for (term, country) in MusicVideoMatch.searches(artist: artist, title: title, region: region) {
            // limite d'Apple : on patiente plutôt que d'insister
            while !limiter.allow() {
                try? await Task.sleep(for: .seconds(4))
                if Task.isCancelled { return nil }
            }
            var comps = URLComponents(string: "https://itunes.apple.com/search")!
            comps.queryItems = [
                URLQueryItem(name: "term", value: term),
                URLQueryItem(name: "media", value: "musicVideo"),
                URLQueryItem(name: "entity", value: "musicVideo"),
                URLQueryItem(name: "limit", value: "50"),
                URLQueryItem(name: "country", value: country),
            ]
            guard let url = comps.url else { continue }
            var req = URLRequest(url: url)
            req.timeoutInterval = 10
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  (resp as? HTTPURLResponse)?.statusCode == 200 else { sure = false; continue }
            if let clip = MusicVideoMatch.pick(data, title: title, artist: artist, refusing: MusicVideoMatch.otherVideoWords) {
                return (clip, true)
            }
            if second == nil { second = MusicVideoMatch.pick(data, title: title, artist: artist) }
        }
        return (second, sure)
    }

    /// Vidéo gardée dans ~/Library/Caches/Mixtape/Clips (300 Mo au plus, les plus anciennes partent).
    private func download(_ clip: MusicVideoClip) async -> URL? {
        guard let remote = URL(string: clip.previewURL) else { return nil }
        let fm = FileManager.default
        let dir = Self.folder
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent(MusicVideoMatch.hash(clip.previewURL) + ".m4v")
        if fm.fileExists(atPath: file.path) {
            try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
            return file
        }
        guard let (tmp, resp) = try? await URLSession.shared.download(from: remote),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        try? fm.removeItem(at: file)
        guard (try? fm.moveItem(at: tmp, to: file)) != nil else { return nil }
        trimCache(keep: file)
        return file
    }

    private func trimCache(keep: URL) {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        guard let items = try? fm.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: keys) else { return }
        let files = items.filter { $0.pathExtension == "m4v" }.compactMap { url -> (name: String, size: Int64, date: Date)? in
            guard let v = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            return (url.lastPathComponent, Int64(v.fileSize ?? 0), v.contentModificationDate ?? .distantPast)
        }
        for name in MusicVideoMatch.evict(files, limit: Self.maxBytes) where name != keep.lastPathComponent {
            try? fm.removeItem(at: Self.folder.appendingPathComponent(name))
        }
    }

    private static var indexFile: URL { folder.appendingPathComponent("index2.json") }

    private static func loadIndex() -> [String: Entry] {
        guard let data = try? Data(contentsOf: indexFile),
              let all = try? JSONDecoder().decode([String: Entry].self, from: data) else { return [:] }
        return all.filter { fresh($0.value) }
    }

    private static func fresh(_ e: Entry) -> Bool {
        Date().timeIntervalSince(e.date) < (e.clip == nil ? keepMissDays : keepDays) * 86400
    }

    /// Couleurs de la vidéo : 5 images réparties dans l'extrait, mélangées.
    nonisolated private static func palette(of file: URL) async -> [NSColor] {
        let asset = AVURLAsset(url: file)
        guard let duration = try? await asset.load(.duration).seconds, duration.isFinite, duration > 0 else { return [] }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.maximumSize = CGSize(width: 160, height: 160)
        generator.appliesPreferredTrackTransform = true
        var pixels: [UInt8] = []
        // une longue vidéo choisie à la main : les 2 premières minutes suffisent
        let length = min(duration, 120)
        for part in [0.1, 0.3, 0.5, 0.7, 0.9] {
            let time = CMTime(seconds: length * part, preferredTimescale: 600)
            if let frame = try? await generator.image(at: time).image, let p = Palette.pixels(frame) { pixels += p }
        }
        return pixels.isEmpty ? [] : Palette.colors(rgba: pixels)
    }

    // MARK: Vidéo choisie par l'utilisateur

    /// Le titre en cours a-t-il une vidéo choisie à la main ?
    var hasOwnClip: Bool { isPersonal && chosenByHand }

    /// Une vidéo de l'utilisateur est affichée (choisie à la main, ou venue de son dossier) : pas un extrait d'Apple.
    var isPersonal: Bool { fileURL != nil && clip?.previewURL.isEmpty == true }

    func chooseOwnClip() {
        guard let t = lastTrack else { return }
        let k = MusicVideoMatch.cacheKey(artist: t.artist, title: t.title)
        OwnClips.choose(for: k, title: t.title) { [weak self] ok in
            guard ok, let self else { return }
            if !self.enabled { self.enabled = true; UserDefaults.standard.set(true, forKey: "clipEnabled") }
            self.reload()
        }
    }

    func removeOwnClip() {
        guard let t = lastTrack else { return }
        OwnClips.remove(for: MusicVideoMatch.cacheKey(artist: t.artist, title: t.title))
        reload()
    }

    private func reload() {
        guard let t = lastTrack else { return }
        key = ""
        load(artist: t.artist, title: t.title, immediately: true)
    }

    private func saveIndex() {
        // au plus 2000 titres retenus : les plus anciens sont oubliés
        if index.count > 2000 {
            for (k, _) in index.sorted(by: { $0.value.date < $1.value.date }).prefix(index.count - 2000) {
                index.removeValue(forKey: k)
            }
        }
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(index) { try? data.write(to: Self.indexFile, options: .atomic) }
    }
}

// MARK: - Branché sur le fond d'écran

extension AppModel {
    /// Clip affiché : réglage activé et pas en économie d'énergie.
    /// Il passe avant tout : l'artiste derrière l'horloge et la pochette 3D s'effacent (voir `depthActive`).
    var clipShown: MusicVideoClip? {
        guard clips.enabled, !clips.powerSaving, clips.fileURL != nil else { return nil }
        return clips.clip
    }

    /// La vidéo tourne seulement quand la musique joue et que le fond d'écran est visible
    var clipPlaying: Bool { player.isPlaying && !economy && !desktopHidden && wallpaperVisible }

    func openClipPage() {
        // seulement une page d'Apple (music.apple.com, itunes.apple.com)
        guard let page = clipShown?.pageURL, let url = URL(string: page), url.scheme == "https",
              let host = url.host?.lowercased(), host == "apple.com" || host.hasSuffix(".apple.com") else { return }
        NSWorkspace.shared.open(url)
    }
}

/// Le clip en fond du bureau (entre la pochette floue et le reste), avec sa mention.
struct WallpaperClip: View {
    @Environment(AppModel.self) var model

    var body: some View {
        ZStack {
            if model.clipShown != nil, let file = model.clips.fileURL {
                ClipVideo(url: file, playing: model.clipPlaying, mono: model.colorTheme == .mono)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.8), value: model.clips.fileURL)
        .animation(.easeInOut(duration: 0.8), value: model.clipShown == nil)
    }
}

/// « Extrait du clip · Apple Music », discret dans le coin en haut à droite.
struct WallpaperClipCredit: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let insets = model.insets
        ClipCredit(visible: model.clipShown != nil && !model.clips.isPersonal)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(.top, insets.top + 10)
            .padding(.trailing, insets.trailing + 16)
            .allowsHitTesting(false)
    }
}
