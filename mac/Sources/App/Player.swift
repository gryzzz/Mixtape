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
    func poll() -> SourceSnapshot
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

/// Outils AppleScript communs aux sources.
enum AppleScriptRunner {
    /// Exécute un script ; renvoie le résultat, ou le code et le message d'erreur.
    static func run(_ script: NSAppleScript?) -> (NSAppleEventDescriptor?, Int, String) {
        var err: NSDictionary?
        let out = script?.executeAndReturnError(&err)
        let code = err?[NSAppleScript.errorNumber] as? Int ?? 0
        let message = err?[NSAppleScript.errorMessage] as? String ?? ""
        return (out, code, message)
    }

    /// Toute commande vers une app de musique abandonne au bout de 3 s : si l'app est bloquée,
    /// Mixtape ne se fige pas (sans ça, macOS attend jusqu'à 2 minutes).
    static func timed(_ source: String) -> String {
        "with timeout of 3 seconds\n\(source)\nend timeout"
    }

    static func compile(_ source: String) -> NSAppleScript? {
        let script = NSAppleScript(source: timed(source))
        var err: NSDictionary?
        script?.compileAndReturnError(&err)
        return err == nil ? script : nil
    }

    /// Les nombres AppleScript utilisent parfois une virgule (réglages belges).
    static func number(_ s: String) -> Double {
        Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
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
        demo = true
        status = .ok
        track = DemoSong.track
        isPlaying = true
        restartDemo()
        onTrackChanged?(DemoSong.track)
    }

    func stopDemo() {
        guard demo else { return }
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
        let (kind, snapshot) = pick()
        if kind != activeKind { switchTo(kind) }
        apply(snapshot)
    }

    private func read(_ kind: SourceKind) -> SourceSnapshot {
        let s = source(kind)
        // une app fermée n'est jamais interrogée (pas d'Apple Event, pas de lancement)
        return s.isRunning ? s.poll() : SourceSnapshot(status: .notRunning)
    }

    private func pick() -> (SourceKind, SourceSnapshot) {
        if case .fixed(let k) = choice { return (k, read(k)) }

        let current = read(activeKind)
        if current.status == .ok, current.playing { return (activeKind, current) }

        // La source actuelle ne joue pas : une autre joue-t-elle ? (vérifié toutes les 1,5 s)
        var others: [(SourceKind, SourceSnapshot)] = []
        if Date().timeIntervalSince(lastScan) > 1.5 {
            lastScan = Date()
            for k in autoCandidates where k != activeKind {
                let snap = read(k)
                if snap.status == .ok, snap.playing { return (k, snap) }
                others.append((k, snap))
            }
        }
        // Personne ne joue : on garde la source actuelle si elle a un titre…
        if current.status == .ok || current.status == .notAuthorized { return (activeKind, current) }
        // … sinon une source qui a un titre en pause, Spotify d'abord
        for k in autoCandidates {
            if let snap = others.first(where: { $0.0 == k })?.1, snap.status == .ok { return (k, snap) }
        }
        if activeKind != .spotify, current.status == .notRunning || current.status == .stopped {
            if others.isEmpty { return (activeKind, current) }   // pas encore rescanné
            return (.spotify, others.first(where: { $0.0 == .spotify })?.1 ?? read(.spotify))
        }
        return (activeKind, current)
    }

    private func apply(_ snap: SourceSnapshot) {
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
        position = currentPosition(at: Date())
        positionDate = Date()
        isPlaying.toggle()
        if demo { return }
        active.playPause()
        pollSoon()
    }

    func next() { if demo { restartDemo(); return }; active.next(); pollSoon() }
    func previous() { if demo { restartDemo(); return }; active.previous(); pollSoon() }

    func seek(to seconds: Double) {
        guard capabilities.contains(.seek) else { return }
        let s = max(0, seconds)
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
        shuffling.toggle()
        active.setShuffle(shuffling)
    }

    func toggleRepeat() {
        guard capabilities.contains(.repeatMode) else { return }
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
        spotify.skip(count: count)
        pollSoon()
    }
}
