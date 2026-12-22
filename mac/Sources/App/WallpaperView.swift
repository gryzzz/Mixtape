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
        // la file d'attente vient de l'API Spotify
        let queueShown = model.showQueue && model.controlsVisible && model.player.isSpotify

        ZStack {
            AmbientBackground(image: model.shownArt.blurred, colors: model.colors,
                              animated: model.animatedBackground,
                              paused: model.economy || model.clipShown != nil)
            WallpaperClip()
            if model.edgeGlow {
                EdgeGlow(colors: model.colors, driver: model.glowDriver)
            }

            if depth, let sharp = model.shownArt.sharp, let analysis = model.shownArt.depth {
                // La pochette en scène : l'artiste sort du cadre, l'horloge derrière sa tête
                DepthStage(sharp: sharp, blurred: model.shownArt.blurred, depth: analysis,
                           side: queueShown ? .left : .right, accent: model.palette[0])
                    .padding(.top, insets.top)
                    .padding(.bottom, insets.bottom)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                ClockView(size: 170)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, insets.top + 18)
                    .allowsHitTesting(false)
            }

            if let intro = model.intro {
                TrackIntro(title: intro.name, artist: intro.subtitle, accent: model.palette[0])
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
                StyledLyrics(lines: lines, position: { model.lyricsPosition(at: $0) },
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
                    .padding(.leading, insets.leading + (queueShown ? (depth ? stageWidth : 380) : 100))
                    .padding(.trailing, insets.trailing + (depth && !queueShown ? stageWidth : (cover ? 600 : 100)))
                    .padding(.top, insets.top + (depth ? 120 : 240))
                    .padding(.bottom, insets.bottom + 120)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            FloatingCover(image: cover ? model.shownArt.sharp : nil, driver: model.glowDriver)
                .frame(width: 430, height: 430)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, insets.trailing + 120)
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

            WallpaperClipCredit()

            ToastView()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, insets.bottom + 100)
        }
        .ignoresSafeArea()
        .contextMenu { DesktopMenu() }
        .animation(.spring(response: 0.45, dampingFraction: 0.9), value: model.showQueue)
        .animation(.easeInOut(duration: 0.4), value: model.showLyrics)
        .animation(.easeInOut(duration: 0.5), value: model.controlsVisible)
        .animation(.easeInOut(duration: 0.6), value: depth)
        .animation(.easeInOut(duration: 0.5), value: model.intro?.id)
        .environment(\.colorScheme, .dark)
    }

    /// Place prise par la scène « horloge derrière l'artiste » (la moitié de l'écran)
    private var stageWidth: CGFloat { (NSScreen.main?.frame.width ?? 1512) * 0.5 }

    @ViewBuilder
    private var centerContent: some View {
        let title = model.player.track?.name ?? T("Mixtape Mac")
        let artist = model.player.track?.subtitle ?? T("Lance un morceau dans ton app de musique")
        switch model.lyrics.state {
        case .synced(let lines):
            StyledLyrics(lines: lines,
                         position: { model.lyricsPosition(at: $0) },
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

// MARK: - Clic droit sur le bureau

/// Tout ce qu'on change souvent, d'un clic droit sur le fond d'écran.
struct DesktopMenu: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let playing = model.player.isPlaying
        Button(playing ? T("Pause") : T("Lecture")) { model.player.playPause() }
        Button(T("Titre suivant")) { model.player.next() }
        Button(T("Titre précédent")) { model.player.previous() }
        if model.player.track != nil, model.player.isSpotify {
            Button(model.liked == true ? T("Retirer de tes Titres likés") : T("Ajouter à tes Titres likés")) {
                model.toggleLike()
            }
        }

        Menu(T("Source de la musique")) {
            ForEach(SourceChoice.all, id: \.self) { choice in
                Button {
                    model.player.setChoice(choice)
                } label: {
                    if model.player.choice == choice { Label(choice.title, systemImage: "checkmark") } else { Text(choice.title) }
                }
            }
        }

        Toggle(T("Mode démo"), isOn: Binding(get: { model.player.demo }, set: { model.setDemo($0) }))

        Divider()

        Menu(T("Style des paroles")) {
            ForEach(LyricsStyle.allCases, id: \.self) { style in
                Button {
                    model.setLyricsStyle(style)
                } label: {
                    if model.lyricsStyle == style { Label(style.title, systemImage: "checkmark") } else { Text(style.title) }
                }
            }
        }
        Menu(T("Thème de couleur")) {
            ForEach(ColorTheme.allCases, id: \.self) { theme in
                Button {
                    model.setColorTheme(theme)
                } label: {
                    if model.colorTheme == theme { Label(theme.title, systemImage: "checkmark") } else { Text(theme.title) }
                }
            }
        }
        Toggle(T("Afficher les paroles"), isOn: Binding(get: { model.showLyrics }, set: { model.showLyrics = $0 }))
        Toggle(T("Emojis avec les paroles"), isOn: Binding(get: { model.emojisEnabled }, set: { model.setEmojis($0) }))
        // Un emoji qui n'a rien à voir ? On le retire pour ce mot, pour toujours
        let wrong = model.currentEmojiWords
        if model.emojisEnabled, !wrong.isEmpty {
            Menu(T("Retirer un emoji")) {
                ForEach(0..<wrong.count, id: \.self) { i in
                    let item = wrong[i]
                    Button("\(item.emoji)  « \(item.word) »") { model.blockEmoji(word: item.word) }
                }
            }
        }
        Toggle(T("Halo sur les bords"), isOn: Binding(get: { model.edgeGlow }, set: { model.setEdgeGlow($0) }))
        Toggle(T("Horloge derrière l'artiste"), isOn: Binding(get: { model.depthEnabled }, set: { model.setDepth($0) }))
        Toggle(T("Pochette 3D"), isOn: Binding(get: { model.coverEnabled }, set: { model.setCover($0) }))
        Toggle(T("Clip en fond"), isOn: Binding(get: { model.clips.enabled }, set: { model.clips.setEnabled($0) }))
        if model.player.track != nil, !model.player.demo {
            Button(T("Choisir une vidéo pour ce titre…")) {
                // en plein écran Mixtape passe par-dessus tout, même la fenêtre de choix
                if model.fullScreen { model.actions.toggleFullScreen() }
                model.clips.chooseOwnClip()
            }
            if model.clips.hasOwnClip {
                Button(T("Retirer ma vidéo")) { model.clips.removeOwnClip() }
            }
        }
        if model.clipShown?.pageURL != nil {
            Button(T("Ouvrir le clip dans Apple Music")) { model.openClipPage() }
        }

        Divider()

        Button(T("Toutes les paroles")) { model.actions.toggleLyrics() }
            .keyboardShortcut("l", modifiers: [.control, .option, .command])
        Button(T("Partager ce moment")) { model.shareMoment() }
            .disabled(model.player.track == nil)
        Button(T("Ta rétro…")) { model.actions.openRetro() }
        Menu(T("Signaler un bug")) {
            Button(T("Signaler un bug…")) { model.reportBug(.bug) }
            if model.player.track != nil, model.lyrics.state.isSynced {
                Button(T("Paroles décalées sur ce titre…")) { model.reportBug(.lyricsOffset) }
            }
        }

        Divider()

        if !model.player.demo {
            Button(T("Rechercher…")) { model.actions.openSearch() }
        }
        Button(model.fullScreen ? T("Quitter le plein écran") : T("Plein écran")) { model.actions.toggleFullScreen() }
            .keyboardShortcut("f", modifiers: [.control, .option, .command])
        Button(T("Réglages…")) { model.actions.openPreferences() }
        Button(T("Masquer le fond d'écran")) { model.actions.toggleWallpaper() }
    }
}

// MARK: - Aperçu en direct (fenêtre de réglages)

/// Mini version de la scène, à l'échelle, qui suit les réglages en temps réel.
struct PreviewScene: View {
    @Environment(AppModel.self) var model

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 1512
            let depth = model.depthReady
            let cover = model.coverReady
            ZStack {
                AmbientBackground(image: model.shownArt.blurred, colors: model.colors,
                                  animated: model.animatedBackground, paused: model.economy)
                if model.edgeGlow {
                    EdgeGlow(colors: model.colors, thickness: 120 * s)
                }
                if depth, let sharp = model.shownArt.sharp, let analysis = model.shownArt.depth {
                    DepthStage(sharp: sharp, blurred: model.shownArt.blurred, depth: analysis,
                               accent: model.palette[0])
                } else {
                    ClockView(size: 170 * s)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 40 * s)
                }
                FloatingCover(image: cover ? model.shownArt.sharp : nil)
                    .frame(width: 430 * s, height: 430 * s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .padding(.trailing, 120 * s)
                    .padding(.top, 120 * s)
                Group {
                    if case .synced(let lines) = model.lyrics.state {
                        StyledLyrics(lines: lines, position: { model.lyricsPosition(at: $0) },
                                     style: model.lyricsStyle, scale: s, accent: model.palette[0],
                                     emojis: model.emojisEnabled)
                    } else {
                        NowPlayingTitle(title: model.player.track?.name ?? "Mixtape",
                                        artist: model.player.track?.subtitle ?? model.player.sourceTitle, fontSize: 80 * s)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: model.lyricsStyle == .minimal && model.lyrics.state.isSynced ? .bottom : .center)
                .padding(.leading, 100 * s)
                .padding(.trailing, (depth ? 756 : (cover ? 600 : 100)) * s)
                .padding(.top, model.lyricsStyle == .minimal ? 0 : (depth ? 120 : 240) * s)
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
            case .notRunning where !model.controlsVisible:
                // rien ne joue pendant qu'on travaille : pas de message planté sur le bureau
                EmptyView()
            case .notRunning:
                if model.player.choice == .auto || model.player.isSpotify {
                    card(icon: "music.note", title: T("Aucune app de musique ouverte"),
                         text: T("Lance un morceau dans Spotify, Apple Music ou un lecteur web."),
                         button: T("Ouvrir Spotify")) { SpotifySource.openSpotify() }
                } else {
                    card(icon: "music.note", title: model.player.sourceTitle,
                         text: T("Lance un morceau dans ton app de musique"),
                         button: T("Ouvrir")) { model.player.openSource() }
                }
            case .needsSetup(let browser):
                card(icon: "globe", title: T("Une étape dans ton navigateur"),
                     text: browser + " : " + T("active « Autoriser JavaScript depuis les Apple Events » (Safari : menu Développement › Réglages développeur ; Chrome, Edge, Brave : Afficher › Options pour les développeurs)."),
                     button: T("Réessayer")) { model.player.poll() }
            case .notAuthorized:
                card(icon: "lock.shield", title: T("Autorisation nécessaire"),
                     text: T("Réglages Système › Confidentialité et sécurité › Automatisation › Mixtape Mac : active ") + "« \(model.player.sourceTitle) ».",
                     button: T("Ouvrir les Réglages")) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                        NSWorkspace.shared.open(url)
                    }
                }
            case .error(let message):
                card(icon: "exclamationmark.triangle", title: T("Impossible de lire ") + model.player.sourceTitle,
                     text: message,
                     button: T("Ouvrir")) { model.player.openSource() }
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
