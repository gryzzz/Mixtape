import SwiftUI
import AppKit

// « Partager ce moment » (image story 1080 × 1920) et « Signaler un bug » (ticket GitHub pré-rempli).

// MARK: - Ticket GitHub pré-rempli (logique pure, testée)

/// Ce qu'on met dans un ticket. Rien n'est envoyé tout seul : le ticket s'ouvre dans le navigateur,
/// l'utilisateur le relit et choisit de le publier (ou pas).
struct BugReport {
    enum Kind { case bug, lyricsOffset }

    var kind: Kind = .bug
    var version: String
    var system: String
    var source: String
    var title: String?
    var artist: String?
    /// Décalage réglé pour ce titre, déjà mis en forme (« +0,3 s »)
    var trackOffset: String
    /// Décalage général + retard de la sortie audio, déjà mis en forme
    var globalOffset: String = ""
    var latency: String = ""
    var lyricsStyle: String
    var lyricsState: String = ""
    /// Identifiant public du titre (Spotify) : aide à retrouver les paroles
    var trackID: String?
    /// Une note en plus dans les informations (ex. où trouver le journal)
    var extra: String?

    static let base = "https://github.com/gryzzz/mixtape/issues/new"
    /// GitHub et les navigateurs refusent les adresses trop longues (~8 000 caractères) : on reste loin dessous
    static let maxLength = 4000
    /// Longueur max d'un champ (titre, artiste…) avant de le couper
    static let maxField = 120

    var label: String { kind == .lyricsOffset ? "lyrics" : "bug" }

    /// « Artiste – Titre »
    var song: String? {
        let t = Self.clip(title ?? "")
        let a = Self.clip(artist ?? "")
        if t.isEmpty && a.isEmpty { return nil }
        if a.isEmpty { return t }
        if t.isEmpty { return a }
        return a + " – " + t
    }

    var issueTitle: String {
        switch kind {
        case .bug: return T("Bug : ")
        case .lyricsOffset: return T("Paroles décalées : ") + (song ?? "?")
        }
    }

    func body() -> String {
        var out = "### " + T("Que s'est-il passé ?") + "\n\n"
        if kind == .lyricsOffset {
            out += T("Les paroles arrivent : trop tôt / trop tard (garde la bonne réponse), d'environ … s") + "\n"
            out += T("À quel moment du titre ? (ex. 1:20)") + "\n\n"
        } else {
            out += T("Décris ce que tu faisais, ce que tu attendais et ce qui s'est passé. Une capture d'écran aide beaucoup.") + "\n\n"
        }
        out += "\n### " + T("Informations") + "\n\n"
        var info: [(String, String)] = [
            (T("Version de Mixtape"), version),
            (T("Système"), system),
            (T("Source de la musique"), Self.clip(source)),
            (T("Titre en cours"), song ?? T("rien en lecture")),
        ]
        if let id = trackID, !id.isEmpty { info.append((T("Identifiant du titre"), Self.clip(id))) }
        info.append((T("Décalage des paroles pour ce titre"), trackOffset))
        if !globalOffset.isEmpty { info.append((T("Décalage général"), globalOffset)) }
        if !latency.isEmpty { info.append((T("Retard de la sortie audio"), latency)) }
        info.append((T("Style des paroles"), lyricsStyle))
        if !lyricsState.isEmpty { info.append((T("Paroles"), lyricsState)) }
        for (k, v) in info { out += "- **\(k)** : \(v)\n" }
        if let extra, !extra.isEmpty { out += "\n" + extra + "\n" }
        return out
    }

    /// Adresse du ticket : titre, corps et étiquette encodés, jamais plus de `maxLength` caractères.
    func url() -> URL {
        var text = body()
        var link = Self.link(title: issueTitle, body: text, label: label)
        // Trop long (titres à rallonge, emojis…) : on raccourcit le corps, sans couper un caractère en deux
        while link.count > Self.maxLength && !text.isEmpty {
            text = String(text.prefix(max(0, text.count - 80)))
            link = Self.link(title: issueTitle, body: text + "\n…", label: label)
        }
        return URL(string: link) ?? URL(string: Self.base)!
    }

    static func link(title: String, body: String, label: String) -> String {
        base + "?title=" + encode(title) + "&labels=" + encode(label) + "&body=" + encode(body)
    }

    /// Encodage strict : seuls lettres et chiffres ASCII et « -._~ » restent tels quels.
    static func encode(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    private static let unreserved = CharacterSet(charactersIn:
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    static func clip(_ s: String) -> String {
        let clean = s.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        return clean.count > maxField ? String(clean.prefix(maxField - 1)) + "…" : clean
    }

    /// « macOS 15.2 (Apple Silicon) »
    static var systemDescription: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        #if arch(arm64)
        let chip = "Apple Silicon"
        #else
        let chip = "Intel"
        #endif
        return "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion) (\(chip))"
    }
}

// MARK: - Nom du fichier de l'image partagée (logique pure, testée)

enum ShareFile {
    /// « Mixtape – Artiste – Titre – 2026-12-21 21.30.05.png », sans caractères interdits.
    static func name(title: String?, artist: String?, date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        var parts = ["Mixtape"]
        for p in [artist, title] {
            let s = clean(p ?? "")
            if !s.isEmpty { parts.append(s) }
        }
        parts.append(f.string(from: date))
        return parts.joined(separator: " – ") + ".png"
    }

    static func clean(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")
        let kept = s.unicodeScalars.map { bad.contains($0) ? " " : String($0) }.joined()
        let squeezed = kept.split(separator: " ").joined(separator: " ")
        let trimmed = squeezed.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return String(trimmed.prefix(60))
    }
}

// MARK: - L'image « story »

/// Ce que l'image montre : une photo de l'instant.
struct ShareMoment {
    var title: String
    var artist: String
    var line: String?
    var litWords: Int
    var accent: Color
    var blurred: CGImage?
    var sharp: CGImage?
}

/// Image verticale 1080 × 1920 (story Instagram / TikTok).
struct ShareCard: View {
    let moment: ShareMoment
    static let size = CGSize(width: 1080, height: 1920)

    var body: some View {
        ZStack {
            background
            LinearGradient(colors: [.black.opacity(0.25), .black.opacity(0.15), .black.opacity(0.65)],
                           startPoint: .top, endPoint: .bottom)

            VStack(spacing: 0) {
                Spacer(minLength: 150)
                cover
                    .frame(width: 700, height: 700)
                    .clipShape(RoundedRectangle(cornerRadius: 44, style: .continuous))
                    .shadow(color: moment.accent.opacity(0.55), radius: 60, y: 10)
                    .shadow(color: .black.opacity(0.5), radius: 30, y: 20)

                Spacer(minLength: 70)

                if let line = moment.line {
                    litText(line, lit: moment.litWords, on: moment.accent, off: .white)
                        .font(.system(size: 92, weight: .black).width(.condensed))
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.45)
                        .shadow(color: .black.opacity(0.5), radius: 14, y: 4)
                        .frame(maxWidth: 940)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 60)
                }

                VStack(spacing: 10) {
                    Text(verbatim: moment.title)
                        .font(.system(size: 50, weight: .bold))
                        .foregroundStyle(.white)
                    Text(verbatim: moment.artist)
                        .font(.system(size: 36, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: 900)

                Spacer(minLength: 80)

                HStack(spacing: 10) {
                    Image(systemName: "music.note")
                    Text(verbatim: "Mixtape")
                }
                .font(.system(size: 30, weight: .heavy))
                .foregroundStyle(.white.opacity(0.45))
                .padding(.bottom, 90)
            }
            .padding(.horizontal, 70)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var background: some View {
        if let img = moment.blurred ?? moment.sharp {
            Image(decorative: img, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: Self.size.width, height: Self.size.height)
                .blur(radius: moment.blurred == nil ? 90 : 40)
                .scaleEffect(1.15)
                .clipped()
        } else {
            LinearGradient(colors: [moment.accent.opacity(0.8), .black], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    @ViewBuilder private var cover: some View {
        if let img = moment.sharp {
            Image(decorative: img, scale: 1).resizable().aspectRatio(contentMode: .fill)
        } else {
            Rectangle().fill(.white.opacity(0.1))
                .overlay(Image(systemName: "music.note").font(.system(size: 200)).foregroundStyle(.white.opacity(0.4)))
        }
    }
}

// MARK: - Actions

extension AppModel {
    /// Photo de l'instant : enregistrée dans Images › Mixtape, copiée, puis menu de partage.
    func shareMoment() {
        guard let track = player.track else {
            showToast(T("Lance un morceau pour partager ce moment"))
            return
        }
        var line: String?
        var lit = 0
        if case .synced(let lines) = lyrics.state, !lines.isEmpty {
            let frame = LyricsFrame.make(lines: lines, position: lyricsPosition(at: Date()) + LyricsClock.lead)
            if frame.index >= 0, frame.current != "♪" {
                line = frame.current
                lit = frame.litWords
            }
        }
        let thumb = thumbnail.flatMap { $0.cgImage(forProposedRect: nil, context: nil, hints: nil) }
        let moment = ShareMoment(title: track.name, artist: track.artist, line: line, litWords: lit,
                                 accent: palette.first ?? .white,
                                 blurred: shownArt.blurred, sharp: shownArt.sharp ?? thumb)

        publish(ShareCard(moment: moment), name: ShareFile.name(title: track.name, artist: track.primaryArtist))
    }

    /// Fabrique l'image d'une carte 1080 × 1920 : enregistrée, copiée, puis menu de partage.
    func publish(_ card: some View, name: String) {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(ShareCard.size)
        guard let cg = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            showToast(T("Impossible de créer l'image"))
            return
        }
        let image = NSImage(cgImage: cg, size: ShareCard.size)

        // Presse-papiers : à coller directement dans une story ou un message
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([image])
        pb.setData(png, forType: .png)

        let fm = FileManager.default
        let folders: [URL?] = [fm.urls(for: .picturesDirectory, in: .userDomainMask).first?.appendingPathComponent("Mixtape"),
                       fm.urls(for: .desktopDirectory, in: .userDomainMask).first,
                       fm.temporaryDirectory]
        var saved: URL?
        for case let folder? in folders {
            do {
                try fm.createDirectory(at: folder, withIntermediateDirectories: true)
                let file = folder.appendingPathComponent(name)
                try png.write(to: file)
                saved = file
                break
            } catch { continue }
        }

        showToast(saved == nil ? T("Image copiée") : T("Image copiée et enregistrée dans Images › Mixtape"))
        // Le menu de partage (AirDrop, Messages…) juste après la fermeture du clic droit
        let items: [Any] = saved.map { [$0] } ?? [image]
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            Self.showSharePicker(items)
        }
    }

    private static func showSharePicker(_ items: [Any]) {
        let mouse = NSEvent.mouseLocation
        let window = (NSApp.keyWindow?.isVisible == true ? NSApp.keyWindow : nil)
            ?? NSApp.windows.filter { $0.isVisible && $0.frame.contains(mouse) }.max { $0.level.rawValue < $1.level.rawValue }
            ?? NSApp.windows.first { $0.isVisible }
        guard let window, let view = window.contentView else { return }
        var point = window.convertPoint(fromScreen: mouse)
        point = view.convert(point, from: nil)
        if !view.bounds.contains(point) { point = NSPoint(x: view.bounds.midX, y: view.bounds.midY) }
        let picker = NSSharingServicePicker(items: items)
        picker.show(relativeTo: NSRect(x: point.x, y: point.y, width: 1, height: 1), of: view, preferredEdge: .minY)
    }

    /// Ticket GitHub pré-rempli, ouvert dans le navigateur (rien n'est envoyé sans l'utilisateur).
    func reportBug(_ kind: BugReport.Kind = .bug) {
        NSWorkspace.shared.open(bugReport(kind).url())
    }

    func bugReport(_ kind: BugReport.Kind) -> BugReport {
        let track = player.track
        let choice = player.choice == .auto ? " (" + T("Automatique") + ")" : ""
        var latency = ""
        if sync.autoLatency, let out = sync.output {
            // pas le nom de l'appareil (souvent « AirPods de Prénom ») : seulement le type et le retard
            latency = LyricsSync.format(out.latency).replacingOccurrences(of: "+", with: "")
                + (out.wireless ? " (" + T("sans fil") + ")" : "")
        }
        let state: String
        switch lyrics.state {
        case .synced: state = T("synchronisées")
        case .plainOnly: state = T("non synchronisées")
        case .instrumental: state = T("instrumental")
        case .loading: state = T("en recherche")
        case .notFound: state = T("introuvables")
        case .idle: state = ""
        }
        let id = track?.id ?? ""
        return BugReport(kind: kind,
                         version: Updater.current,
                         system: BugReport.systemDescription,
                         source: player.sourceTitle + choice,
                         title: track?.name,
                         artist: track?.artist,
                         trackOffset: LyricsSync.format(sync.trackOffset),
                         globalOffset: LyricsSync.format(sync.offset),
                         latency: latency,
                         lyricsStyle: lyricsStyle.title + " (\(lyricsStyle.rawValue))",
                         lyricsState: state,
                         trackID: id.hasPrefix("spotify:track:") ? id : nil)
    }
}
