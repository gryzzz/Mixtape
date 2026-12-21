import Foundation
import AppKit

/// Lecteurs web (YouTube Music, Deezer, SoundCloud, Tidal, Amazon Music…) dans Safari,
/// Chrome, Edge ou Brave.
///
/// Lecture : le standard web « Media Session » (titre, artiste, album, pochette) que ces
/// sites remplissent pour les touches multimédia, lu par AppleScript (« do JavaScript » /
/// « execute javascript »). Il faut activer une fois « Autoriser JavaScript depuis les
/// Apple Events » dans le navigateur (réglage officiel, désactivé par défaut).
/// Commandes : boutons du site (au mieux, peut casser si le site change), sinon
/// l'élément audio/vidéo de la page.
///
/// Pas d'API privée MediaRemote : depuis macOS 15.4 elle est réservée aux apps d'Apple.
@MainActor
final class BrowserSource: PlaybackSource {
    let kind: SourceKind = .browser
    let capabilities: SourceCapabilities = [.seek]

    private enum Dialect { case safari, chrome }
    private struct Browser {
        let name: String
        let bundleID: String
        let dialect: Dialect
    }

    private static let browsers: [Browser] = [
        Browser(name: "Safari", bundleID: "com.apple.Safari", dialect: .safari),
        Browser(name: "Google Chrome", bundleID: "com.google.Chrome", dialect: .chrome),
        Browser(name: "Microsoft Edge", bundleID: "com.microsoft.edgemac", dialect: .chrome),
        Browser(name: "Brave Browser", bundleID: "com.brave.Browser", dialect: .chrome),
    ]

    /// Sites de musique reconnus (morceau de l'adresse).
    private static let sites = [
        "music.youtube.com", "youtube.com/watch", "deezer.com", "soundcloud.com", "tidal.com",
        "music.amazon.", "open.spotify.com", "music.apple.com", "qobuz.com",
    ]

    /// Onglet suivi : navigateur + adresse (pour lui envoyer les commandes).
    private var current: (browser: Browser, url: String)?
    private var scripts: [String: NSAppleScript] = [:]
    private var lastID = ""
    private var lastDuration: Double = 0

    var isRunning: Bool { Self.browsers.contains { AppleScriptRunner.isRunning($0.bundleID) } }

    func startListening(_ onChange: @escaping () -> Void) {}

    // MARK: Lecture

    /// Lit navigator.mediaSession et l'élément audio/vidéo de la page.
    /// Renvoie « 1 » (en lecture) ou « 0 » suivi d'un JSON, ou rien.
    private static let readJS = """
    (function(){try{var s=navigator.mediaSession,m=s&&s.metadata;if(!m||!m.title)return '';\
    var es=Array.prototype.slice.call(document.querySelectorAll('video,audio')),e=null;\
    for(var i=0;i<es.length;i++){if(!es[i].paused){e=es[i];break;}}if(!e&&es.length)e=es[0];\
    var art='',best=0;var aw=m.artwork||[];for(var j=0;j<aw.length;j++){var z=parseInt(aw[j].sizes||'0')||1;if(z>=best){best=z;art=aw[j].src;}}\
    var pl=e?!e.paused:(s.playbackState!='paused');\
    var o={t:m.title,a:m.artist||'',al:m.album||'',art:art,p:e?e.currentTime:-1,d:(e&&isFinite(e.duration))?e.duration:0};\
    return (pl?'1':'0')+JSON.stringify(o);}catch(x){return '';}})()
    """

    private static var siteCondition: String {
        sites.map { "u contains \"\($0)\"" }.joined(separator: " or ")
    }

    private static func readScript(_ b: Browser) -> String {
        let exec = b.dialect == .safari
            ? "do JavaScript \"\(readJS)\" in tab i of w"
            : "execute (tab i of w) javascript \"\(readJS)\""
        return """
        set mxSep to "|~|"
        set mxBest to ""
        tell application "\(b.name)"
            repeat with w in windows
                set us to {}
                try
                    set us to URL of every tab of w
                end try
                repeat with i from 1 to count of us
                    set u to item i of us
                    if u is not missing value then
                        set u to u as text
                        if \(siteCondition) then
                            set r to \(exec)
                            if r is not missing value and r is not "" then
                                if r starts with "1" then return u & mxSep & r
                                if mxBest is "" then set mxBest to u & mxSep & r
                            end if
                        end if
                    end if
                end repeat
            end repeat
        end tell
        return mxBest
        """
    }

    private struct Info: Decodable {
        let t: String
        let a: String
        let al: String
        let art: String
        let p: Double
        let d: Double
    }

    func poll() -> SourceSnapshot {
        var paused: SourceSnapshot?
        var problem: PlaybackStatus?
        for b in Self.browsers where AppleScriptRunner.isRunning(b.bundleID) {
            if scripts[b.name] == nil { scripts[b.name] = AppleScriptRunner.compile(Self.readScript(b)) }
            let started = Date()
            let (output, code, message) = AppleScriptRunner.run(scripts[b.name])
            let measuredAt = started.addingTimeInterval(Date().timeIntervalSince(started) / 2)
            guard let output else {
                if code == -1743 {
                    problem = problem ?? .notAuthorized
                } else if message.localizedCaseInsensitiveContains("javascript") {
                    problem = .needsSetup(b.name)
                }
                continue
            }
            guard let snap = parse(output.stringValue ?? "", browser: b, at: measuredAt) else { continue }
            if snap.playing { return snap }
            if paused == nil { paused = snap }
        }
        if let paused { return paused }
        if let problem { return SourceSnapshot(status: problem) }
        return SourceSnapshot(status: isRunning ? .stopped : .notRunning)
    }

    private func parse(_ text: String, browser: Browser, at date: Date) -> SourceSnapshot? {
        guard let sep = text.range(of: "|~|") else { return nil }
        let url = String(text[..<sep.lowerBound])
        let payload = text[sep.upperBound...]
        guard let flag = payload.first, let json = String(payload.dropFirst()).data(using: .utf8),
              let info = try? JSONDecoder().decode(Info.self, from: json) else { return nil }
        current = (browser, url)

        let host = URL(string: url)?.host ?? "web"
        var artist = info.a
        // YouTube : chaînes « Artiste - Topic » / « ArtisteVEVO »
        if artist.hasSuffix(" - Topic") { artist = String(artist.dropLast(8)) }
        if artist.hasSuffix("VEVO"), artist.count > 4 { artist = String(artist.dropLast(4)) }
        let id = "web:\(host)|\(artist)|\(info.t)"
        if id != lastID { lastID = id; lastDuration = 0 }
        if info.d > 0 { lastDuration = info.d }

        let track = TrackInfo(id: id, name: info.t, artist: artist, album: info.al,
                              artworkURL: URL(string: info.art).flatMap { $0.scheme?.hasPrefix("http") == true ? $0 : nil },
                              duration: lastDuration)
        return SourceSnapshot(status: .ok, track: track, playing: flag == "1",
                              position: info.p >= 0 ? info.p : nil, measuredAt: date)
    }

    // MARK: Commandes

    /// Boutons connus des grands sites, puis l'élément audio/vidéo, puis le libellé des boutons.
    private static func commandJS(_ cmd: String) -> String {
        """
        (function(c){var es=Array.prototype.slice.call(document.querySelectorAll('video,audio')),e=null;\
        for(var i=0;i<es.length;i++){if(!es[i].paused){e=es[i];break;}}if(!e&&es.length)e=es[0];\
        function k(l){for(var i=0;i<l.length;i++){var b=document.querySelector(l[i]);if(b){b.click();return true;}}return false;}\
        function lab(re){var bs=document.querySelectorAll('button,[role=button]');for(var i=0;i<bs.length;i++){var t=bs[i].getAttribute('aria-label')||bs[i].getAttribute('title')||'';if(re.test(t)){bs[i].click();return true;}}return false;}\
        if(c=='toggle'){if(k(['#play-pause-button','[data-testid=control-button-playpause]','.playControl','[data-test=play]','[data-test=pause]','.ytp-play-button']))return 'ok';\
        if(e){if(e.paused)e.play();else e.pause();return 'ok';}return lab(/^(play|pause|lecture|afspelen|pauzeren)/i)?'ok':'';}\
        if(c=='next'){return (k(['.next-button','[data-testid=control-button-skip-forward]','.skipControl__next','[data-test=next]','.ytp-next-button'])||lab(/^(next|suivant|volgende)/i))?'ok':'';}\
        if(c=='prev'){return (k(['.previous-button','[data-testid=control-button-skip-back]','.skipControl__previous','[data-test=previous]'])||lab(/^(previous|précédent|vorige)/i))?'ok':'';}\
        if(c.indexOf('seek:')==0&&e){e.currentTime=parseFloat(c.slice(5));return 'ok';}return '';})('\(cmd)')
        """
    }

    private func send(_ cmd: String) {
        guard let current else { return }
        let js = Self.commandJS(cmd)
        let url = current.url.replacingOccurrences(of: "\\", with: "%5C").replacingOccurrences(of: "\"", with: "%22")
        let exec = current.browser.dialect == .safari
            ? "do JavaScript \"\(js)\" in tab i of w"
            : "execute (tab i of w) javascript \"\(js)\""
        let source = """
        tell application "\(current.browser.name)"
            repeat with w in windows
                set us to {}
                try
                    set us to URL of every tab of w
                end try
                repeat with i from 1 to count of us
                    if (item i of us) is "\(url)" then
                        \(exec)
                        return
                    end if
                end repeat
            end repeat
        end tell
        """
        var err: NSDictionary?
        NSAppleScript(source: AppleScriptRunner.timed(source))?.executeAndReturnError(&err)
    }

    func playPause() { send("toggle") }
    func next() { send("next") }
    func previous() { send("prev") }
    func seek(to seconds: Double) { send("seek:" + String(format: "%.2f", max(0, seconds))) }
    func setVolume(_ value: Int) {}
    func setShuffle(_ on: Bool) {}
    func setRepeat(_ on: Bool) {}

    func open() {
        if let url = URL(string: "https://music.youtube.com") { NSWorkspace.shared.open(url) }
    }
}
