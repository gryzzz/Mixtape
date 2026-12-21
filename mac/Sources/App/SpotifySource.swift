import Foundation
import AppKit

/// Pilote l'app Spotify via AppleScript (aucun compte développeur nécessaire).
@MainActor
final class SpotifySource: PlaybackSource {
    let kind: SourceKind = .spotify
    let capabilities: SourceCapabilities = .all

    /// Sert à lancer la lecture sans faire apparaître la fenêtre de Spotify.
    weak var api: SpotifyAPI?
    private var pollScript: NSAppleScript?

    private static let spotifyID = "com.spotify.client"

    var isRunning: Bool { AppleScriptRunner.isRunning(Self.spotifyID) }

    // MARK: - Lecture de l'état

    /// Spotify prévient tout seul quand le morceau ou l'état change :
    /// on n'a presque plus besoin d'interroger l'app.
    func startListening(_ onChange: @escaping () -> Void) {
        _ = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { onChange() }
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

    func poll() -> SourceSnapshot {
        if pollScript == nil {
            let script = NSAppleScript(source: AppleScriptRunner.timed(Self.pollSource))
            var compileError: NSDictionary?
            script?.compileAndReturnError(&compileError)
            if let compileError {
                let message = compileError[NSAppleScript.errorMessage] as? String ?? "Spotify introuvable"
                return SourceSnapshot(status: .error(message))
            }
            pollScript = script
        }

        // La position renvoyée correspond au milieu de l'appel AppleScript : on note
        // l'heure avant et après pour la dater précisément (paroles mieux synchronisées).
        let started = Date()
        let (output, code, message) = AppleScriptRunner.run(pollScript)
        let measuredAt = started.addingTimeInterval(Date().timeIntervalSince(started) / 2)
        guard let result = output else {
            switch code {
            case -1743: return SourceSnapshot(status: .notAuthorized)
            case -600: return SourceSnapshot(status: .notRunning)
            default: return SourceSnapshot(status: .error(message.isEmpty ? "Erreur AppleScript \(code)" : message))
            }
        }

        let text = result.stringValue ?? ""
        if text == "NOTRUNNING" { return SourceSnapshot(status: .notRunning) }
        if text == "STOPPED" { return SourceSnapshot(status: .stopped) }

        let f = text.components(separatedBy: Self.separator)
        guard f.count >= 11 else { return SourceSnapshot(status: .stopped) }

        let track = TrackInfo(
            id: f[1],
            name: f[2],
            artist: f[3],
            album: f[4],
            artworkURL: URL(string: f[5]),
            duration: AppleScriptRunner.number(f[6]) / 1000
        )
        return SourceSnapshot(
            status: .ok, track: track, playing: f[0] == "playing",
            position: AppleScriptRunner.number(f[7]), measuredAt: measuredAt,
            volume: AppleScriptRunner.number(f[8]),
            shuffling: f[9] == "true", repeating: f[10] == "true")
    }

    // MARK: - Commandes

    private func tell(_ body: String) {
        let source = "tell application \"Spotify\"\n\(body)\nend tell"
        var err: NSDictionary?
        NSAppleScript(source: AppleScriptRunner.timed(source))?.executeAndReturnError(&err)
    }

    func playPause() { tell("playpause") }
    func next() { tell("next track") }
    func previous() { tell("previous track") }

    /// Avance de plusieurs titres d'un coup : sert à sauter à un titre de la file
    /// sans quitter la playlist ou l'album en cours.
    func skip(count: Int) {
        guard count > 0 else { return }
        tell("repeat \(min(count, 60)) times\nnext track\nend repeat")
    }

    func seek(to seconds: Double) {
        tell("set player position to \(String(format: "%.2f", max(0, seconds)))")
    }

    func setVolume(_ value: Int) { tell("set sound volume to \(value)") }
    func setShuffle(_ on: Bool) { tell("set shuffling to \(on ? "true" : "false")") }
    func setRepeat(_ on: Bool) { tell("set repeating to \(on ? "true" : "false")") }

    func open() { Self.openSpotify() }

    /// Joue un titre, éventuellement dans son album pour que la suite continue.
    func play(uri: String, inContext context: String?, done: @escaping () -> Void) {
        guard Self.isSafeURI(uri) else { return }
        let ctx = context.flatMap { Self.isSafeURI($0) ? $0 : nil }
        start(uri: uri, context: ctx, done: done) { [weak self] in
            if let ctx {
                self?.tell("play track \"\(uri)\" in context \"\(ctx)\"")
            } else {
                self?.tell("play track \"\(uri)\"")
            }
        }
    }

    /// Joue un artiste, un album ou une playlist entière, avec ou sans aléatoire.
    func playContext(_ uri: String, shuffle: Bool, done: @escaping () -> Void) {
        guard Self.isSafeURI(uri) else { return }
        // Changer l'aléatoire ne fait pas apparaître Spotify.
        tell("set shuffling to \(shuffle ? "true" : "false")")
        start(uri: uri, context: nil, done: done) { [weak self] in
            self?.tell("play track \"\(uri)\"")
        }
    }

    /// Essaie d'abord l'API Spotify (Spotify reste en arrière-plan). Sinon,
    /// AppleScript « play track », qui met Spotify au premier plan : on le
    /// renvoie alors aussitôt derrière.
    private func start(uri: String, context: String?, done: @escaping () -> Void,
                       fallback: @escaping () -> Void) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let api = self.api, await api.playInBackground(uri: uri, context: context) {
                done()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { done() }
                return
            }
            self.keepSpotifyBehind(fallback)
            done()
        }
    }

    private func keepSpotifyBehind(_ action: () -> Void) {
        let previous = NSWorkspace.shared.frontmostApplication
        if previous?.bundleIdentifier == Self.spotifyID {
            action()     // Spotify était déjà devant : on ne touche à rien.
            return
        }
        let before = NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyID).first
        let wasHidden = before == nil || before!.isHidden || !before!.isFinishedLaunching
        action()
        // Spotify se met devant juste après « play track » (ou en démarrant) :
        // on vérifie plusieurs fois pendant quelques secondes.
        for delay in [0.1, 0.35, 0.8, 1.6, 3.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard let spotify = NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyID).first
                else { return }
                if wasHidden {
                    if !spotify.isHidden { spotify.hide() }
                } else if spotify.isActive {
                    if let previous, !previous.isTerminated {
                        previous.activate(options: [])
                    } else {
                        spotify.hide()
                    }
                }
            }
        }
    }

    private static func isSafeURI(_ uri: String) -> Bool {
        uri.hasPrefix("spotify:") && !uri.contains("\"") && !uri.contains("\\")
    }

    static func openSpotify() {
        AppleScriptRunner.open(bundleID: spotifyID, fallback: "https://www.spotify.com/download/mac/")
    }
}
