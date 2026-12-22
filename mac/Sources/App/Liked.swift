import SwiftUI
import AppKit

// Titres likés + recherche dans Apple Music. Interfaces officielles seulement :
// API web de Spotify, AppleScript de l'app Musique, pages publiques des lecteurs web.

enum LikedSongs {
    /// La recherche vise-t-elle les titres likés ? (« titres likés », « favoris », « coups de cœur »…)
    static func matches(_ query: String) -> Bool {
        let q = query.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "œ", with: "oe").trimmingCharacters(in: .whitespaces)
        guard q.count >= 4 else { return false }
        if ["like", "liked", "likes", "favoris", "favorites", "favourites", "favorieten"].contains(q) { return true }
        return ["titres lik", "titre lik", "mes lik", "musiques lik", "liked s", "my lik", "gelikete", "coup de c", "coups de c",
                "mes favoris", "titres favoris", "favorite s", "favourite s"].contains { q.hasPrefix($0) }
    }

    /// Page des titres likés du lecteur web en cours (nil : pas de page connue).
    static func webPage(host: String) -> URL? {
        if host.contains("youtube.com") { return URL(string: "https://music.youtube.com/playlist?list=LM") }
        if host.contains("soundcloud.com") { return URL(string: "https://soundcloud.com/you/likes") }
        if host.contains("tidal.com") { return URL(string: "https://listen.tidal.com/my-collection/tracks") }
        if host.contains("open.spotify.com") { return URL(string: "https://open.spotify.com/collection/tracks") }
        return nil
    }
}

/// Bibliothèque de l'app Musique (Apple Music).
enum MusicLibrary {
    struct Song: Identifiable, Hashable {
        let id: String
        let name: String
        let artist: String
        let album: String
        let duration: Double
    }

    /// Nom de la playlist des favoris selon la langue du Mac.
    private static let favorites = ["Favorite Songs", "Favourite Songs", "Morceaux favoris", "Titres favoris", "Chansons favorites",
                                    "Favoriete nummers", "Lieblingstitel", "Canciones favoritas", "Brani preferiti"]

    static func quoted(_ s: String) -> String {
        let clean = s.components(separatedBy: .newlines).joined(separator: " ")
        return "\"" + clean.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// Lance la playlist des favoris. false : elle n'existe pas dans Musique.
    static func playFavorites(shuffle: Bool) async -> Bool {
        let names = favorites.map(quoted).joined(separator: ", ")
        let out = await AppleScriptRunner.run("""
        tell application "Music"
            repeat with mxName in {\(names)}
                set mxText to mxName as text
                if exists playlist mxText then
                    set shuffle enabled to \(shuffle)
                    play playlist mxText
                    return "OK"
                end if
            end repeat
            return "NONE"
        end tell
        """)
        return out.ok && out.text == "OK"
    }

    /// Cherche dans la bibliothèque (25 premiers titres). nil : Musique n'a pas répondu.
    static func search(_ text: String) async -> [Song]? {
        let out = await AppleScriptRunner.run("""
        tell application "Music"
            set mxOut to ""
            set mxCount to 0
            repeat with mxTrack in (search library playlist 1 for \(quoted(text)))
                set mxCount to mxCount + 1
                if mxCount > 25 then exit repeat
                try
                    set mxOut to mxOut & (persistent ID of mxTrack) & "|~|" & (name of mxTrack) & "|~|" & (artist of mxTrack) & "|~|" & (album of mxTrack) & "|~|" & ((duration of mxTrack) as text) & linefeed
                end try
            end repeat
            return mxOut
        end tell
        """, keep: false)
        return out.ok ? parse(out.text) : nil
    }

    static func parse(_ text: String) -> [Song] {
        text.components(separatedBy: .newlines).compactMap { line in
            let f = line.components(separatedBy: "|~|")
            guard f.count == 5, !f[0].isEmpty else { return nil }
            return Song(id: f[0], name: AppleScriptRunner.text(f[1]), artist: AppleScriptRunner.text(f[2]),
                        album: AppleScriptRunner.text(f[3]), duration: AppleScriptRunner.number(f[4]))
        }
    }

    static func play(_ song: Song) {
        // l'identifiant est en hexadécimal : rien d'autre ne passe dans le script
        guard song.id.allSatisfy(\.isHexDigit) else { return }
        AppleScriptRunner.send("tell application \"Music\" to play (first track of library playlist 1 whose persistent ID is \"\(song.id)\")")
    }
}

extension AppModel {
    /// La recherche porte sur Apple Music quand c'est lui qui joue.
    var searchesAppleMusic: Bool { player.activeKind == .music }

    /// Lance les titres likés du service en cours.
    func playLiked(shuffle: Bool) {
        Task {
            if searchesAppleMusic {
                if await MusicLibrary.playFavorites(shuffle: shuffle) { player.stopDemo(); return }
                showToast(T("Playlist des favoris introuvable dans Musique : mets une étoile à un titre, puis réessaie."), warning: true)
                return
            }
            if player.activeKind == .browser, let host = player.track?.id.dropFirst(4).split(separator: "|").first,
               let page = LikedSongs.webPage(host: String(host)) {
                NSWorkspace.shared.open(page)
                actions.closeSearch()
                return
            }
            guard api.isConnected else {
                showToast(T("Connecte Spotify dans les réglages pour lancer tes titres likés."), warning: true)
                return
            }
            do {
                let context = try await api.likedContext()
                player.playContext(context, shuffle: shuffle)
            } catch {
                showToast(error.localizedDescription, warning: true)
            }
        }
    }
}

// MARK: - Affichage

struct LikedCard: View {
    @Environment(AppModel.self) var model
    /// Ouvre la liste (nil : le service ne la donne pas)
    var open: (() -> Void)?

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "heart.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [.pink, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)))
            VStack(alignment: .leading, spacing: 7) {
                Text(T("Titres likés")).font(.system(size: 18, weight: .heavy))
                HStack(spacing: 8) {
                    PillButton(title: T("Lecture"), icon: "play.fill", filled: true) { model.playLiked(shuffle: false) }
                    PillButton(title: T("Aléatoire"), icon: "shuffle") { model.playLiked(shuffle: true) }
                }
            }
            Spacer(minLength: 0)
            if open != nil { Image(systemName: "chevron.right").opacity(0.5) }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.08)))
        .contentShape(Rectangle())
        .onTapGesture { open?() }
    }
}

/// Tous les titres likés de Spotify, chargés au fur et à mesure.
struct LikedPage: View {
    @Environment(AppModel.self) var model
    @State var tracks: [STrack] = []
    @State var next: Int? = 0
    @State var loading = false
    @State var errorText: String?

    var body: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 2) {
                LikedCard(open: nil).padding(.bottom, 12)
                ForEach(Array(tracks.enumerated()), id: \.offset) { i, track in
                    TrackRow(track: track, number: i + 1) { play(track) }
                        .onAppear { if i == tracks.count - 5 { load() } }
                }
                if loading { ProgressView().controlSize(.small).frame(maxWidth: .infinity).padding(8) }
                if let errorText { Text(verbatim: errorText).font(.system(size: 12)).foregroundStyle(.secondary) }
            }
            .padding(.bottom, 12)
        }
        .onAppear { if tracks.isEmpty { load() } }
    }

    @MainActor private func play(_ track: STrack) {
        Task {
            let context = try? await model.api.likedContext()
            model.player.play(uri: track.uri, inContext: context)
        }
    }

    @MainActor private func load() {
        guard !loading, let offset = next else { return }
        loading = true
        Task {
            defer { loading = false }
            do {
                let page = try await model.api.likedTracks(offset: offset)
                tracks += page.tracks
                next = page.more ? offset + 50 : nil
                errorText = nil
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}

struct MusicSongRow: View {
    let song: MusicLibrary.Song
    let action: () -> Void
    @State var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: hovering ? "play.fill" : "music.note").font(.system(size: 13)).frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.08)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: song.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Text(verbatim: song.artist).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 6)
                Text(verbatim: formatTime(song.duration)).font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
            }
            .padding(.vertical, 5).padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(.white.opacity(hovering ? 0.08 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
