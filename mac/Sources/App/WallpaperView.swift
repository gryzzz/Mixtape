import SwiftUI
import AppKit

/// Ce qui s'affiche en fond d'écran, derrière tes fenêtres.
///
/// Ordre des couches (du fond vers l'avant) :
/// pochette → halo → horloge → artiste détouré → pochette 3D → paroles → commandes
struct WallpaperView: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let insets = model.insets
        let depth = model.depthActive
        let cover = model.coverActive
        let queueShown = model.showQueue && model.controlsVisible

        ZStack {
            // Pochette nette en mode « profondeur », floutée sinon
            AmbientBackground(image: depth ? model.shownArt.sharp : model.shownArt.blurred, colors: model.colors)
            EdgeGlow(colors: model.colors, driver: model.glowDriver)

            ClockView(size: depth ? 210 : 170)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, insets.top + (depth ? 30 : 18))
                .allowsHitTesting(false)

            // L'artiste passe DEVANT l'horloge
            AmbientBackground(image: depth ? model.shownArt.cutout : nil, colors: [], foreground: true)
            // Assombrit un peu la photo nette pour que les paroles restent lisibles
            DepthShade().opacity(depth ? 1 : 0).allowsHitTesting(false)

            if let intro = model.intro {
                TrackIntro(title: intro.name, artist: intro.artist, accent: model.palette[0])
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 120)
                    .padding(.top, insets.top + 220)
                    .padding(.bottom, insets.bottom + 140)
                    .allowsHitTesting(false)
                    .transition(.asymmetric(insertion: .scale(scale: 0.85).combined(with: .opacity),
                                            removal: .scale(scale: 1.08).combined(with: .opacity)))
                    .zIndex(5)
            }

            if model.showLyrics && model.lyricsStyle == .minimal, case .synced(let lines) = model.lyrics.state {
                StyledLyrics(lines: lines, position: { model.player.currentPosition(at: $0) },
                             style: .minimal, accent: model.palette[0], paused: model.economy,
                             emojis: model.emojisEnabled)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.horizontal, 160)
                    .padding(.bottom, insets.bottom + (model.controlsVisible ? 110 : 50))
                    .allowsHitTesting(false)
                    .opacity(model.intro == nil ? 1 : 0)
            }

            if model.showLyrics && !(model.lyricsStyle == .minimal && model.lyrics.state.isSynced) {
                centerContent
                    .opacity(model.intro == nil ? 1 : 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.leading, insets.leading + (queueShown ? 380 : 100))
                    .padding(.trailing, insets.trailing + (cover ? 470 : 100))
                    .padding(.top, insets.top + 240)
                    .padding(.bottom, insets.bottom + 120)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            FloatingCover(image: cover ? model.shownArt.sharp : nil, driver: model.glowDriver)
                .frame(width: 380, height: 380)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, insets.trailing + 70)
                .padding(.top, insets.top + 120)
                .allowsHitTesting(false)

            HStack(alignment: .top, spacing: 0) {
                if queueShown {
                    QueuePanel()
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, insets.leading + 28)
            .padding(.top, insets.top + 40)
            .padding(.bottom, insets.bottom + 110)

            ControlBar()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, insets.bottom + 22)
                .padding(.horizontal, 28)
                .opacity(model.controlsVisible ? 1 : 0)
                .allowsHitTesting(model.controlsVisible)

            StatusOverlay()
                .padding(.bottom, insets.bottom + 110)

            ToastView()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, insets.bottom + 100)
        }
        .ignoresSafeArea()
        .animation(.spring(response: 0.45, dampingFraction: 0.9), value: model.showQueue)
        .animation(.easeInOut(duration: 0.4), value: model.showLyrics)
        .animation(.easeInOut(duration: 0.5), value: model.controlsVisible)
        .animation(.easeInOut(duration: 0.6), value: depth)
        .animation(.easeInOut(duration: 0.5), value: model.intro?.id)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var centerContent: some View {
        let title = model.player.track?.name ?? T("Mixtape Mac")
        let artist = model.player.track?.artist ?? T("Lance un morceau dans Spotify")
        switch model.lyrics.state {
        case .synced(let lines):
            StyledLyrics(lines: lines,
                         position: { model.player.currentPosition(at: $0) },
                         style: model.lyricsStyle,
                         accent: model.palette[0],
                         paused: model.economy,
                         emojis: model.emojisEnabled)
        case .loading:
            NowPlayingTitle(title: title, artist: artist, subtitle: T("Recherche des paroles…"))
        case .instrumental:
            NowPlayingTitle(title: title, artist: artist, subtitle: T("♪ Instrumental"))
        case .plainOnly:
            NowPlayingTitle(title: title, artist: artist, subtitle: T("Paroles non synchronisées pour ce titre"))
        default:
            NowPlayingTitle(title: title, artist: artist)
        }
    }
}

// MARK: - Aperçu en direct (fenêtre de réglages)

/// Mini version de la scène, à l'échelle, qui suit les réglages en temps réel.
struct PreviewScene: View {
    @Environment(AppModel.self) var model

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 1512
            let depth = model.depthActive
            let cover = model.coverActive
            ZStack {
                AmbientBackground(image: depth ? model.shownArt.sharp : model.shownArt.blurred, colors: model.colors)
                EdgeGlow(colors: model.colors, thickness: 120 * s)
                ClockView(size: (depth ? 210 : 170) * s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, 40 * s)
                AmbientBackground(image: depth ? model.shownArt.cutout : nil, colors: [], foreground: true)
                DepthShade().opacity(depth ? 1 : 0)
                FloatingCover(image: cover ? model.shownArt.sharp : nil)
                    .frame(width: 380 * s, height: 380 * s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .padding(.trailing, 70 * s)
                    .padding(.top, 120 * s)
                Group {
                    if case .synced(let lines) = model.lyrics.state {
                        StyledLyrics(lines: lines, position: { model.player.currentPosition(at: $0) },
                                     style: model.lyricsStyle, scale: s, accent: model.palette[0],
                                     emojis: model.emojisEnabled)
                    } else {
                        NowPlayingTitle(title: model.player.track?.name ?? "Mixtape",
                                        artist: model.player.track?.artist ?? "Spotify", fontSize: 80 * s)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: model.lyricsStyle == .minimal && model.lyrics.state.isSynced ? .bottom : .center)
                .padding(.leading, 100 * s)
                .padding(.trailing, (cover ? 470 : 100) * s)
                .padding(.top, model.lyricsStyle == .minimal ? 0 : 240 * s)
                .padding(.bottom, (model.lyricsStyle == .minimal ? 50 : 120) * s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .allowsHitTesting(false)
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Messages (Spotify fermé, autorisation…)

struct StatusOverlay: View {
    @Environment(AppModel.self) var model

    var body: some View {
        Group {
            switch model.player.status {
            case .notRunning:
                card(icon: "music.note", title: T("Spotify n'est pas ouvert"),
                     text: T("Ouvre Spotify et lance un morceau."),
                     button: T("Ouvrir Spotify")) { SpotifyPlayer.openSpotify() }
            case .notAuthorized:
                card(icon: "lock.shield", title: T("Autorisation nécessaire"),
                     text: T("Réglages Système › Confidentialité et sécurité › Automatisation › Mixtape Mac : active « Spotify »."),
                     button: T("Ouvrir les Réglages")) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                        NSWorkspace.shared.open(url)
                    }
                }
            case .error(let message):
                card(icon: "exclamationmark.triangle", title: T("Impossible de lire Spotify"),
                     text: message,
                     button: T("Ouvrir Spotify")) { SpotifyPlayer.openSpotify() }
            default:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func card(icon: String, title: String, text: String,
                      button: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 28, weight: .semibold))
            Text(title).font(.system(size: 19, weight: .bold))
            Text(text).font(.system(size: 13)).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).frame(maxWidth: 380)
            PillButton(title: button, icon: nil, filled: true, action: action)
                .padding(.top, 4)
        }
        .padding(22)
        .glassPanel(corner: 22)
    }
}
