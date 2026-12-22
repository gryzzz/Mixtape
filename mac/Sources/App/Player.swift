import Foundation
import AppKit
import Observation

/// Le titre en cours, quelle que soit l'app qui le joue.
struct TrackInfo: Equatable {
    var id: String          // spotify:track:xxxx, music:xxxx, web:…
    var name: String
    var artist: String
    var album: String
    var artworkURL: URL?
    var duration: Double    // secondes (0 = inconnue)

    var primaryArtist: String {
        artist.components(separatedBy: ",").first?
            .trimmingCharacters(in: .whitespaces) ?? artist
    }

    /// Ligne sous le titre : un podcast n'a pas d'artiste, on montre alors le nom de l'émission.
    var subtitle: String { artist.trimmingCharacters(in: .whitespaces).isEmpty ? album : artist }

    /// Podcast ou pub Spotify : ni paroles, ni tempo à chercher.
    var isSpoken: Bool { id.hasPrefix("spotify:episode") || id.hasPrefix("spotify:ad") }
}

// MARK: - Sources de lecture

/// Les services que Mixtape sait lire sur le Mac.
enum SourceKind: String, CaseIterable, Identifiable {
    case spotify, music, browser

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spotify: return "Spotify"
        case .music: return "Apple Music"
        case .browser: return T("Navigateur web")
        }
    }
}

/// Réglage « Source de la musique » : automatique ou un service précis.
enum SourceChoice: Hashable {
    case auto
    case fixed(SourceKind)

    var key: String {
        switch self {
        case .auto: return "auto"
        case .fixed(let k): return k.rawValue
        }
    }

    init(key: String) {
        self = SourceKind(rawValue: key).map { .fixed($0) } ?? .auto
    }

    var title: String {
        switch self {
        case .auto: return T("Automatique")
        case .fixed(let k): return k.title
        }
    }

    static var all: [SourceChoice] { [.auto] + SourceKind.allCases.map { .fixed($0) } }
}

/// État de la source de lecture.
enum PlaybackStatus: Equatable {
    case unknown, notRunning, stopped, ok, notAuthorized
    /// Il manque un réglage (ex. JavaScript depuis les Apple Events dans le navigateur)
    case needsSetup(String)
    case error(String)
}

/// Ce qu'une source sait faire en plus de lecture / pause / suivant / précédent.
struct SourceCapabilities: OptionSet {
    let rawValue: Int
    static let seek = SourceCapabilities(rawValue: 1 << 0)
    static let volume = SourceCapabilities(rawValue: 1 << 1)
    static let shuffle = SourceCapabilities(rawValue: 1 << 2)
    static let repeatMode = SourceCapabilities(rawValue: 1 << 3)
    static let all: SourceCapabilities = [.seek, .volume, .shuffle, .repeatMode]
}

/// Une lecture de l'état d'une source.
struct SourceSnapshot {
    var status: PlaybackStatus
    var track: TrackInfo? = nil
    var playing = false
    /// nil = position inconnue (Mixtape l'estime lui-même)
    var position: Double? = nil
    var measuredAt = Date()
    var volume: Double? = nil
    var shuffling: Bool? = nil
    var repeating: Bool? = nil
}

/// Une app ou un service de musique que Mixtape peut lire et piloter.
@MainActor
protocol PlaybackSource: AnyObject {
    var kind: SourceKind { get }
    var capabilities: SourceCapabilities { get }
    /// L'app est-elle ouverte ? Vérifié sans Apple Event : aucune demande d'autorisation.
    var isRunning: Bool { get }
    /// Prévient quand le morceau ou l'état change (si l'app sait le faire).
    func startListening(_ onChange: @escaping () -> Void)
    /// Lit l'état sans bloquer l'affichage.
    func poll() async -> SourceSnapshot
    func playPause()
    func next()
    func previous()
    func seek(to seconds: Double)
    func setVolume(_ value: Int)
    func setShuffle(_ on: Bool)
    func setRepeat(_ on: Bool)
    /// Ouvre l'app (ou sa page de téléchargement).
    func open()
}

/// Résultat d'un script (déjà converti : rien d'AppleScript ne sort de sa file).
struct ScriptOutput: Sendable {
    /// Le script a répondu ; sinon voir `code` et `message`
    var ok = false
    var text = ""
    var data: Data?
    var code = 0
    var message = ""
    /// Milieu de l'appel : la position lue date de cet instant (paroles mieux synchronisées)
    var measuredAt = Date()
}

/// Outils AppleScript communs aux sources.
///
/// Tout passe par une seule file en arrière-plan : une app de musique met parfois des dizaines de
/// millisecondes à répondre, et l'affichage se figeait à chaque lecture (une par seconde).
/// AppleScript accepte d'autres fils que le principal depuis macOS 10.6, tant qu'un script
/// n'est utilisé que par un fil à la fois : c'est ce que garantit la file.
enum AppleScriptRunner {
    private static let queue = DispatchQueue(label: "mixtape.applescript", qos: .userInitiated)

    /// Scripts compilés, gardés pour être relancés. Touchés seulement depuis `queue`.
    private final class Compiled: @unchecked Sendable {
        var scripts: [String: NSAppleScript] = [:]
    }
    private static let compiled = Compiled()

    /// Lance un script (compilé une seule fois) et attend sa réponse sans bloquer l'affichage.
    /// `keep` : false pour un script unique (texte cherché…), sinon chaque recherche resterait en mémoire.
    static func run(_ source: String, keep: Bool = true) async -> ScriptOutput {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: autoreleasepool { execute(source, keep: keep) })
            }
        }
    }

    /// Envoie une commande, dans l'ordre, sans attendre.
    static func send(_ source: String) {
        queue.async {
            autoreleasepool {
                var err: NSDictionary?
                NSAppleScript(source: timed(source))?.executeAndReturnError(&err)
            }
        }
    }

    private static func execute(_ source: String, keep: Bool) -> ScriptOutput {
        defer { if !keep { compiled.scripts[source] = nil } }
        var out = ScriptOutput()
        var err: NSDictionary?
        func failed() -> ScriptOutput {
            out.code = err?[NSAppleScript.errorNumber] as? Int ?? 0
            out.message = err?[NSAppleScript.errorMessage] as? String ?? ""
            return out
        }
        if compiled.scripts[source] == nil {
            guard let script = NSAppleScript(source: timed(source)), script.compileAndReturnError(&err)
            else { return failed() }
            compiled.scripts[source] = script
        }
        let started = Date()
        let result = compiled.scripts[source]?.executeAndReturnError(&err)
        out.measuredAt = started.addingTimeInterval(Date().timeIntervalSince(started) / 2)
        guard err == nil, let result else { return failed() }
        out.ok = true
        out.text = result.stringValue ?? ""
        out.data = result.data
        return out
    }

    /// Toute commande vers une app de musique abandonne au bout de 3 s : si l'app est bloquée,
    /// Mixtape ne se fige pas (sans ça, macOS attend jusqu'à 2 minutes).
    static func timed(_ source: String) -> String {
        "with timeout of 3 seconds\n\(source)\nend timeout"
    }

    /// Les nombres AppleScript utilisent parfois une virgule (réglages belges).
    static func number(_ s: String) -> Double {
        Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
    }

    /// Ce que veut dire une erreur AppleScript pour l'utilisateur.
    static func status(code: Int, message: String) -> PlaybackStatus {
        switch code {
        case -1743, -1744: return .notAuthorized      // refusé, ou pas encore demandé
        case -600, -609: return .notRunning           // app fermée, ou en train de se fermer
        case -1728: return .stopped                   // ouverte, mais aucun titre (juste après son lancement)
        default: return .error(message.isEmpty ? "AppleScript \(code)" : message)
        }
    }

    /// « missing value » renvoyé par AppleScript → texte vide.
    static func text(_ s: String) -> String {
        s == "missing value" ? "" : s
    }

    static func isRunning(_ bundleID: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    static func open(bundleID: String, fallback: String?) {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        } else if let fallback, let web = URL(string: fallback) {
            NSWorkspace.shared.open(web)
        }
    }
}

/// Pochettes gardées en mémoire (ex. celles de l'app Musique, qui n'ont pas d'adresse web) :
/// servies à l'économiseur par le petit serveur local.
final class LocalArtwork: @unchecked Sendable {
    static let shared = LocalArtwork()
    private let lock = NSLock()
    private var items: [(String, Data)] = []

    /// Adresse locale d'une pochette (servie par StateServer).
    static func url(for key: String) -> URL? {
        let safe = key.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "art"
        return URL(string: "http://127.0.0.1:8899/artwork/\(safe)")
    }

    func store(_ data: Data, key: String) {
        guard let url = Self.url(for: key) else { return }
        lock.lock(); defer { lock.unlock() }
        items.removeAll { $0.0 == url.path }
        items.append((url.path, data))
        if items.count > 4 { items.removeFirst(items.count - 4) }
    }

    func data(path: String) -> Data? {
        lock.lock(); defer { lock.unlock() }
        return items.last { $0.0 == path }?.1
    }

    func data(for url: URL) -> Data? {
        guard url.host == "127.0.0.1", url.path.hasPrefix("/artwork/") else { return nil }
        return data(path: url.path)
    }
}

// MARK: - Le lecteur (ce que voit le reste de l'app)

/// Lit et pilote la source choisie : Spotify, Apple Music ou un lecteur web.
/// En « Automatique », suit celle qui joue (Spotify d'abord si aucune ne joue).
@MainActor
@Observable
final class Player {
    typealias Status = PlaybackStatus

    let spotify = SpotifySource()
    let music = MusicSource()
    let browser = BrowserSource()

    private(set) var choice: SourceChoice =
        SourceChoice(key: UserDefaults.standard.string(forKey: "playbackSource") ?? "auto")
    private(set) var activeKind: SourceKind = .spotify
    private(set) var status: Status = .unknown
    private(set) var track: TrackInfo?
    private(set) var isPlaying = false
    private(set) var position: Double = 0
    private(set) var volume: Double = 50
    private(set) var shuffling = false
    private(set) var repeating = false

    /// Recherche, file d'attente et « J'aime » passent par l'API Spotify :
    /// seulement quand la source est Spotify.
    var isSpotify: Bool { !demo && activeKind == .spotify }
    var capabilities: SourceCapabilities { demo ? [.seek] : source(activeKind).capabilities }
    var sourceTitle: String { demo ? T("Démo") : activeKind.title }

    /// Mode démo : la chanson inventée tourne en boucle, sans app de musique.
    private(set) var demo = false

    func startDemo() {
        changes += 1
        demo = true
        status = .ok
        track = DemoSong.track
        isPlaying = true
        restartDemo()
        onTrackChanged?(DemoSong.track)
    }

    func stopDemo() {
        guard demo else { return }
        changes += 1
        demo = false
        track = nil
        isPlaying = false
        position = 0
        status = .unknown
        forceChange = true
        lastScan = .distantPast
        poll()
    }

    private func restartDemo() {
        position = 0
        positionDate = Date()
    }

    @ObservationIgnored var onTrackChanged: ((TrackInfo) -> Void)?
    @ObservationIgnored private var positionDate = Date()
    @ObservationIgnored private var volumeLockUntil = Date.distantPast
    @ObservationIgnored private var lastSentVolume = -1
    @ObservationIgnored private var lastScan = Date.distantPast
    @ObservationIgnored private var forceChange = false
    @ObservationIgnored private var polling = false
    /// Erreurs de suite : une seule (app occupée, en train de démarrer) ne mérite pas de message
    @ObservationIgnored private var errors = 0
    @ObservationIgnored private var pollAgain = false
    /// Compte les commandes : une lecture commencée avant l'une d'elles est jetée
    @ObservationIgnored private var changes = 0
    /// Le navigateur n'est surveillé en « Automatique » qu'après avoir été choisi une fois
    /// (sinon macOS demanderait l'autorisation de piloter Safari/Chrome à tout le monde).
    @ObservationIgnored private var browserEnabled = UserDefaults.standard.bool(forKey: "browserSourceEnabled")

    init() {
        if case .fixed(let k) = choice { activeKind = k }
    }

    func source(_ kind: SourceKind) -> PlaybackSource {
        switch kind {
        case .spotify: return spotify
        case .music: return music
        case .browser: return browser
        }
    }

    /// Position estimée à un instant donné (fluide entre deux lectures).
    func currentPosition(at date: Date) -> Double {
        guard isPlaying else { return position }
        let p = position + date.timeIntervalSince(positionDate)
        if let d = track?.duration, d > 0 { return min(p, d) }
        return p
    }

    // MARK: Choix de la source

    func setChoice(_ new: SourceChoice) {
        stopDemo()
        changes += 1
        choice = new
        UserDefaults.standard.set(new.key, forKey: "playbackSource")
        if case .fixed(let k) = new {
            if k == .browser, !browserEnabled {
                browserEnabled = true
                UserDefaults.standard.set(true, forKey: "browserSourceEnabled")
            }
            switchTo(k)
        }
        lastScan = .distantPast
        poll()
    }

    private func switchTo(_ kind: SourceKind) {
        guard kind != activeKind else { return }
        changes += 1
        activeKind = kind
        forceChange = true
        lastSentVolume = -1
    }

    /// Sources surveillées en « Automatique », Spotify d'abord.
    private var autoCandidates: [SourceKind] {
        browserEnabled ? [.spotify, .music, .browser] : [.spotify, .music]
    }

    // MARK: Lecture de l'état

    func startListening() {
        for kind in SourceKind.allCases {
            let kind = kind
            source(kind).startListening { [weak self] in
                guard let self else { return }
                // un autre service qui démarre : on rescanne tout de suite en automatique
                if kind != self.activeKind { self.lastScan = .distantPast }
                self.poll()
            }
        }
    }

    func poll() {
        if demo {
            if currentPosition(at: Date()) >= DemoSong.duration { restartDemo() }
            return
        }
        // une seule lecture à la fois ; une demande arrivée entre-temps relance une lecture après
        guard !polling else { pollAgain = true; return }
        polling = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            let started = self.changes
            let (kind, snapshot) = await self.pick()
            self.polling = false
            // une commande (pause, saut, autre source…) est passée pendant la lecture : elle est périmée
            if started == self.changes, !self.demo {
                if kind != self.activeKind { self.switchTo(kind) }
                self.apply(snapshot)
            }
            if self.pollAgain {
                self.pollAgain = false
                self.poll()
            }
        }
    }

    private func read(_ kind: SourceKind) async -> SourceSnapshot {
        let s = source(kind)
        // une app fermée n'est jamais interrogée (pas d'Apple Event, pas de lancement)
        guard s.isRunning else { return SourceSnapshot(status: .notRunning) }
        return await s.poll()
    }

    private func pick() async -> (SourceKind, SourceSnapshot) {
        if case .fixed(let k) = choice { return (k, await read(k)) }

        let active = activeKind
        let current = await read(active)
        if current.status == .ok, current.playing { return (active, current) }

        // La source actuelle ne joue pas : une autre joue-t-elle ? (vérifié toutes les 1,5 s)
        var others: [(SourceKind, SourceSnapshot)] = []
        if Date().timeIntervalSince(lastScan) > 1.5 {
            lastScan = Date()
            for k in autoCandidates where k != active {
                let snap = await read(k)
                if snap.status == .ok, snap.playing { return (k, snap) }
                others.append((k, snap))
            }
        }
        // Personne ne joue : on garde la source actuelle si elle a un titre…
        if current.status == .ok || current.status == .notAuthorized { return (active, current) }
        // … sinon une source qui a un titre en pause, Spotify d'abord
        for k in autoCandidates {
            if let snap = others.first(where: { $0.0 == k })?.1, snap.status == .ok { return (k, snap) }
        }
        if active != .spotify, current.status == .notRunning || current.status == .stopped {
            if others.isEmpty { return (active, current) }   // pas encore rescanné
            if let known = others.first(where: { $0.0 == .spotify })?.1 { return (.spotify, known) }
            return (.spotify, await read(.spotify))
        }
        return (active, current)
    }

    private func apply(_ snap: SourceSnapshot) {
        if case .error = snap.status {
            errors += 1
            if errors < 3, !forceChange { return }
        } else {
            errors = 0
        }
        let switched = forceChange
        forceChange = false
        if status != snap.status { status = snap.status }

        guard snap.status == .ok, let newTrack = snap.track else {
            if isPlaying { isPlaying = false }
            if switched { track = nil; position = 0 }
            return
        }

        let changed = switched || newTrack.id != track?.id
        if track != newTrack { track = newTrack }

        let playing = snap.playing
        if let p = snap.position {
            let predicted = currentPosition(at: snap.measuredAt)
            if playing != isPlaying || abs(predicted - p) > 0.25 || changed {
                position = p
                positionDate = snap.measuredAt
            }
        } else if changed {
            // position inconnue : on part de 0 au changement de titre
            position = 0
            positionDate = Date()
        } else if playing != isPlaying {
            position = currentPosition(at: Date())
            positionDate = Date()
        }
        if playing != isPlaying { isPlaying = playing }

        if let v = snap.volume, Date() > volumeLockUntil, v != volume { volume = v }
        if let sh = snap.shuffling, sh != shuffling { shuffling = sh }
        if let rep = snap.repeating, rep != repeating { repeating = rep }

        if changed { onTrackChanged?(newTrack) }
    }

    private func pollSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.poll()
        }
    }

    // MARK: Commandes (envoyées à la source active)

    private var active: PlaybackSource { source(activeKind) }

    func playPause() {
        changes += 1
        position = currentPosition(at: Date())
        positionDate = Date()
        isPlaying.toggle()
        if demo { return }
        active.playPause()
        pollSoon()
    }

    func next() { if demo { restartDemo(); return }; changes += 1; active.next(); pollSoon() }
    func previous() { if demo { restartDemo(); return }; changes += 1; active.previous(); pollSoon() }

    func seek(to seconds: Double) {
        guard capabilities.contains(.seek) else { return }
        let s = max(0, seconds)
        changes += 1
        position = s
        positionDate = Date()
        if demo { return }
        active.seek(to: s)
        pollSoon()
    }

    func setVolume(_ value: Double) {
        guard capabilities.contains(.volume) else { return }
        let v = Int(min(100, max(0, value)).rounded())
        volume = Double(v)
        volumeLockUntil = Date().addingTimeInterval(1.5)
        guard v != lastSentVolume else { return }
        lastSentVolume = v
        active.setVolume(v)
    }

    func toggleShuffle() {
        guard capabilities.contains(.shuffle) else { return }
        changes += 1
        shuffling.toggle()
        active.setShuffle(shuffling)
    }

    func toggleRepeat() {
        guard capabilities.contains(.repeatMode) else { return }
        changes += 1
        repeating.toggle()
        active.setRepeat(repeating)
    }

    /// Ouvre l'app de la source choisie (Spotify en automatique).
    func openSource() {
        if case .fixed(let k) = choice { source(k).open() } else { source(activeKind).open() }
    }

    // MARK: Spécifique à Spotify (recherche, file d'attente)

    /// Lancer un titre trouvé dans la recherche passe Mixtape sur Spotify (en automatique).
    private func useSpotify() {
        stopDemo()
        changes += 1
        if choice == .auto { switchTo(.spotify) }
    }

    func play(uri: String, inContext context: String? = nil) {
        useSpotify()
        spotify.play(uri: uri, inContext: context) { [weak self] in self?.pollSoon() }
    }

    func playContext(_ uri: String, shuffle: Bool) {
        useSpotify()
        if isSpotify { shuffling = shuffle }
        spotify.playContext(uri, shuffle: shuffle) { [weak self] in self?.pollSoon() }
    }

    /// Avance de plusieurs titres d'un coup (file d'attente Spotify).
    func skip(count: Int) {
        guard isSpotify else { return }
        changes += 1
        spotify.skip(count: count)
        pollSoon()
    }
}
