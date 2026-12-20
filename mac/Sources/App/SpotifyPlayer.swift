import Foundation
import AppKit
import Observation

/// Le titre en cours, lu directement dans l'app Spotify du Mac.
struct TrackInfo: Equatable {
    var id: String          // spotify:track:xxxx
    var name: String
    var artist: String
    var album: String
    var artworkURL: URL?
    var duration: Double    // secondes

    var primaryArtist: String {
        artist.components(separatedBy: ",").first?
            .trimmingCharacters(in: .whitespaces) ?? artist
    }
}

/// Pilote l'app Spotify via AppleScript (aucun compte développeur nécessaire).
@MainActor
@Observable
final class SpotifyPlayer {
    enum Status: Equatable {
        case unknown, notRunning, stopped, ok, notAuthorized
        case error(String)
    }

    private(set) var status: Status = .unknown
    private(set) var track: TrackInfo?
    private(set) var isPlaying = false
    private(set) var position: Double = 0
    private(set) var volume: Double = 50
    private(set) var shuffling = false
    private(set) var repeating = false

    @ObservationIgnored var onTrackChanged: ((TrackInfo) -> Void)?
    @ObservationIgnored private var positionDate = Date()
    @ObservationIgnored private var pollScript: NSAppleScript?
    @ObservationIgnored private var volumeLockUntil = Date.distantPast
    @ObservationIgnored private var lastSentVolume = -1

    /// Position estimée à un instant donné (fluide entre deux lectures).
    func currentPosition(at date: Date) -> Double {
        guard isPlaying else { return position }
        let p = position + date.timeIntervalSince(positionDate)
        if let d = track?.duration, d > 0 { return min(p, d) }
        return p
    }

    // MARK: - Lecture de l'état

    /// Spotify prévient tout seul quand le morceau ou l'état change :
    /// on n'a presque plus besoin d'interroger l'app.
    func startListening() {
        _ = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    private static let separator = "|~|"

    private static let pollSource = """
    if application "Spotify" is running then
        tell application "Spotify"
            set mxState to (player state as string)
            if mxState is "stopped" then return "STOPPED"
            set mxTrack to current track
            set mxArt to ""
            try
                set mxArt to (artwork url of mxTrack)
            end try
            set mxSep to "|~|"
            return mxState & mxSep & (id of mxTrack) & mxSep & (name of mxTrack) & mxSep & (artist of mxTrack) & mxSep & (album of mxTrack) & mxSep & mxArt & mxSep & ((duration of mxTrack) as string) & mxSep & ((player position) as string) & mxSep & ((sound volume) as string) & mxSep & ((shuffling) as string) & mxSep & ((repeating) as string)
        end tell
    else
        return "NOTRUNNING"
    end if
    """

    func poll() {
        if pollScript == nil {
            let script = NSAppleScript(source: Self.pollSource)
            var compileError: NSDictionary?
            script?.compileAndReturnError(&compileError)
            if let compileError {
                let message = compileError[NSAppleScript.errorMessage] as? String ?? "Spotify introuvable"
                status = .error(message)
                pollScript = nil
                return
            }
            pollScript = script
        }

        var err: NSDictionary?
        guard let result = pollScript?.executeAndReturnError(&err) else {
            let code = err?[NSAppleScript.errorNumber] as? Int ?? 0
            switch code {
            case -1743: status = .notAuthorized
            case -600: status = .notRunning
            default:
                status = .error(err?[NSAppleScript.errorMessage] as? String ?? "Erreur AppleScript \(code)")
            }
            isPlaying = false
            return
        }

        let text = result.stringValue ?? ""
        if text == "NOTRUNNING" {
            status = .notRunning
            isPlaying = false
            return
        }
        if text == "STOPPED" {
            status = .stopped
            isPlaying = false
            return
        }

        let f = text.components(separatedBy: Self.separator)
        guard f.count >= 11 else { return }
        status = .ok

        let newTrack = TrackInfo(
            id: f[1],
            name: f[2],
            artist: f[3],
            album: f[4],
            artworkURL: URL(string: f[5]),
            duration: Self.number(f[6]) / 1000
        )
        let changed = newTrack.id != track?.id
        if track != newTrack { track = newTrack }

        let playing = f[0] == "playing"
        let newPosition = Self.number(f[7])
        let predicted = currentPosition(at: Date())
        if playing != isPlaying || abs(predicted - newPosition) > 0.35 || changed {
            position = newPosition
            positionDate = Date()
        }
        isPlaying = playing

        if Date() > volumeLockUntil { volume = Self.number(f[8]) }
        let sh = f[9] == "true"
        let rep = f[10] == "true"
        if sh != shuffling { shuffling = sh }
        if rep != repeating { repeating = rep }

        if changed { onTrackChanged?(newTrack) }
    }

    /// Les nombres AppleScript utilisent parfois une virgule (réglages belges).
    private static func number(_ s: String) -> Double {
        Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
    }

    // MARK: - Commandes

    private func tell(_ body: String) {
        let source = "tell application \"Spotify\"\n\(body)\nend tell"
        var err: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&err)
        if let code = err?[NSAppleScript.errorNumber] as? Int, code == -1743 {
            status = .notAuthorized
        }
    }

    private func pollSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.poll()
        }
    }

    func playPause() {
        position = currentPosition(at: Date())
        positionDate = Date()
        isPlaying.toggle()
        tell("playpause")
        pollSoon()
    }

    func next() { tell("next track"); pollSoon() }

    /// Avance de plusieurs titres d'un coup : sert à sauter à un titre de la file
    /// sans quitter la playlist ou l'album en cours.
    func skip(count: Int) {
        guard count > 0 else { return }
        tell("repeat \(min(count, 60)) times\nnext track\nend repeat")
        pollSoon()
    }
    func previous() { tell("previous track"); pollSoon() }

    func seek(to seconds: Double) {
        let s = max(0, seconds)
        position = s
        positionDate = Date()
        tell("set player position to \(String(format: "%.2f", s))")
        pollSoon()
    }

    func setVolume(_ value: Double) {
        let v = Int(min(100, max(0, value)).rounded())
        volume = Double(v)
        volumeLockUntil = Date().addingTimeInterval(1.5)
        guard v != lastSentVolume else { return }
        lastSentVolume = v
        tell("set sound volume to \(v)")
    }

    func toggleShuffle() {
        shuffling.toggle()
        tell("set shuffling to \(shuffling ? "true" : "false")")
    }

    func toggleRepeat() {
        repeating.toggle()
        tell("set repeating to \(repeating ? "true" : "false")")
    }

    /// Joue un titre, éventuellement dans son album pour que la suite continue.
    func play(uri: String, inContext context: String? = nil) {
        guard Self.isSafeURI(uri) else { return }
        if let context, Self.isSafeURI(context) {
            tell("play track \"\(uri)\" in context \"\(context)\"")
        } else {
            tell("play track \"\(uri)\"")
        }
        pollSoon()
    }

    /// Joue un artiste ou un album entier, avec ou sans aléatoire.
    func playContext(_ uri: String, shuffle: Bool) {
        guard Self.isSafeURI(uri) else { return }
        shuffling = shuffle
        tell("set shuffling to \(shuffle ? "true" : "false")\nplay track \"\(uri)\"")
        pollSoon()
    }

    private static func isSafeURI(_ uri: String) -> Bool {
        uri.hasPrefix("spotify:") && !uri.contains("\"") && !uri.contains("\\")
    }

    static func openSpotify() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        } else if let web = URL(string: "https://www.spotify.com/download/mac/") {
            NSWorkspace.shared.open(web)
        }
    }
}
