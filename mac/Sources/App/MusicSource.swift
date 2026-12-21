import Foundation
import AppKit

/// Pilote l'app Musique d'Apple (Apple Music et bibliothèque locale) via AppleScript,
/// comme Spotify : interface officielle d'Apple, aucune API privée.
@MainActor
final class MusicSource: PlaybackSource {
    let kind: SourceKind = .music
    let capabilities: SourceCapabilities = .all

    private static let musicID = "com.apple.Music"
    private var pollScript: NSAppleScript?
    private var artworkScript: NSAppleScript?
    private var artworkTrackID = ""
    private var artworkURL: URL?

    var isRunning: Bool { AppleScriptRunner.isRunning(Self.musicID) }

    /// Musique annonce chaque changement de morceau ou d'état.
    func startListening(_ onChange: @escaping () -> Void) {
        _ = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.Music.playerInfo"),
            object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { onChange() }
        }
    }

    private static let separator = "|~|"

    private static let pollSource = """
    if application "Music" is running then
        tell application "Music"
            set mxState to (player state as string)
            if mxState is "stopped" then return "STOPPED"
            try
                set mxTrack to current track
            on error
                return "STOPPED"
            end try
            set mxSep to "|~|"
            set mxName to ""
            set mxArtist to ""
            set mxAlbum to ""
            set mxDuration to "0"
            set mxID to ""
            try
                set mxName to (name of mxTrack) as text
            end try
            try
                set mxArtist to (artist of mxTrack) as text
            end try
            try
                set mxAlbum to (album of mxTrack) as text
            end try
            try
                set mxDuration to (duration of mxTrack) as text
            end try
            try
                set mxID to (persistent ID of mxTrack) as text
            end try
            set mxPos to "0"
            try
                set mxPos to (player position) as text
            end try
            return mxState & mxSep & mxID & mxSep & mxName & mxSep & mxArtist & mxSep & mxAlbum & mxSep & mxDuration & mxSep & mxPos & mxSep & ((sound volume) as text) & mxSep & ((shuffle enabled) as text) & mxSep & ((song repeat) as text)
        end tell
    else
        return "NOTRUNNING"
    end if
    """

    private static let artworkSource = """
    tell application "Music"
        return raw data of artwork 1 of current track
    end tell
    """

    func poll() -> SourceSnapshot {
        if pollScript == nil {
            guard let script = AppleScriptRunner.compile(Self.pollSource) else {
                return SourceSnapshot(status: .error(T("Impossible de lire Apple Music")))
            }
            pollScript = script
        }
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
        guard f.count >= 10 else { return SourceSnapshot(status: .stopped) }
        let name = AppleScriptRunner.text(f[2])
        let artist = AppleScriptRunner.text(f[3])
        let pid = AppleScriptRunner.text(f[1])
        let id = "music:" + (pid.isEmpty ? artist + "|" + name : pid)

        // La pochette n'a pas d'adresse web : on la lit une fois par morceau
        if id != artworkTrackID {
            artworkTrackID = id
            artworkURL = loadArtwork(key: id)
        }

        let track = TrackInfo(
            id: id, name: name, artist: artist, album: AppleScriptRunner.text(f[4]),
            artworkURL: artworkURL, duration: AppleScriptRunner.number(f[5]))
        let state = f[0]
        return SourceSnapshot(
            status: .ok, track: track,
            playing: state == "playing" || state == "fast forwarding" || state == "rewinding",
            position: AppleScriptRunner.number(f[6]), measuredAt: measuredAt,
            volume: AppleScriptRunner.number(f[7]),
            shuffling: f[8] == "true", repeating: f[9] == "all" || f[9] == "one")
    }

    /// Lit l'image de la pochette dans Musique et la garde en mémoire (servie en local).
    private func loadArtwork(key: String) -> URL? {
        if artworkScript == nil { artworkScript = AppleScriptRunner.compile(Self.artworkSource) }
        let (output, _, _) = AppleScriptRunner.run(artworkScript)
        guard let data = output?.data, data.count > 100 else { return nil }
        LocalArtwork.shared.store(data, key: key)
        return LocalArtwork.url(for: key)
    }

    // MARK: Commandes

    private func tell(_ body: String) {
        let source = "tell application \"Music\"\n\(body)\nend tell"
        var err: NSDictionary?
        NSAppleScript(source: AppleScriptRunner.timed(source))?.executeAndReturnError(&err)
    }

    func playPause() { tell("playpause") }
    func next() { tell("next track") }
    func previous() { tell("previous track") }
    func seek(to seconds: Double) { tell("set player position to \(String(format: "%.2f", max(0, seconds)))") }
    func setVolume(_ value: Int) { tell("set sound volume to \(value)") }
    func setShuffle(_ on: Bool) { tell("set shuffle enabled to \(on ? "true" : "false")") }
    func setRepeat(_ on: Bool) { tell("set song repeat to \(on ? "all" : "off")") }

    func open() { AppleScriptRunner.open(bundleID: Self.musicID, fallback: nil) }
}
