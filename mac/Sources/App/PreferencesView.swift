import SwiftUI
import AppKit

/// La fenêtre « Réglages » : onglets + aperçu en direct de la scène.
struct PreferencesView: View {
    @Environment(AppModel.self) var model
    @State var tab: Int
    @State var copied = false

    init(tab: Int = 0) {
        _tab = State(initialValue: tab)
    }

    private var tabs: [(String, String)] {
        [(T("Apparence"), "paintbrush.fill"),
         (T("Musique"), "music.note"),
         (T("Économiseur"), "moon.fill"),
         (T("Général"), "gearshape.fill")]
    }

    var body: some View {
        HStack(spacing: 0) {
            // Barre latérale
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 28, height: 28)
                    Text("Mixtape").font(.system(size: 17, weight: .black))
                }
                .padding(.bottom, 14)
                ForEach(tabs.indices, id: \.self) { i in
                    Button { tab = i } label: {
                        Label(tabs[i].0, systemImage: tabs[i].1)
                            .font(.system(size: 13, weight: .semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8)
                                .fill(tab == i ? model.palette[0].opacity(0.35) : Color.clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Text("Version \(Updater.current)").font(.system(size: 10)).foregroundStyle(.tertiary)
            }
            .padding(16)
            .frame(width: 190)
            .background(Color(white: 0.09))

            // Contenu
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch tab {
                    case 0: appearance
                    case 1: spotify
                    case 2: screensaver
                    default: general
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 780, height: 640)
        .background(Color(white: 0.06))
        .environment(\.colorScheme, .dark)
    }

    // MARK: Éléments

    private func title(_ text: String) -> some View {
        Text(text).font(.system(size: 24, weight: .black))
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func toggle(_ label: String, _ icon: String, _ get: @escaping () -> Bool,
                        _ set: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: get, set: set)) {
            Label(label, systemImage: icon).font(.system(size: 13, weight: .medium))
        }
        .toggleStyle(.switch)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.05)))
    }

    // MARK: Apparence

    @ViewBuilder
    private var appearance: some View {
        title(T("Apparence"))
        PreviewScene()
            .frame(width: 528, height: 330)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.12)))
            .overlay(alignment: .topLeading) {
                Text(T("Aperçu en direct")).font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(.black.opacity(0.5)))
                    .padding(10)
            }

        card {
            toggle(T("Fond d'écran Mixtape"), "rectangle.on.rectangle",
                   { model.wallpaperVisible }, { _ in model.actions.toggleWallpaper() })
            toggle(T("Horloge derrière l'artiste"), "person.crop.rectangle.stack",
                   { model.depthEnabled }, { model.setDepth($0) })
            if model.depthEnabled && model.art.sharp != nil && !model.depthReady {
                Text(T("Pas d'artiste détouré sur cette pochette : affichage classique."))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 28)
            }
            toggle(T("Pochette 3D"), "cube.transparent",
                   { model.coverEnabled }, { model.setCover($0) })
            toggle(T("Halo au rythme des paroles"), "waveform",
                   { model.beatEnabled }, { model.setBeat($0) })
            toggle(T("Emojis avec les paroles"), "face.smiling",
                   { model.emojisEnabled }, { model.setEmojis($0) })
            toggle(T("Halo sur les bords"), "rectangle.dashed",
                   { model.edgeGlow }, { model.setEdgeGlow($0) })
            toggle(T("Fond animé"), "wind",
                   { model.animatedBackground }, { model.setAnimatedBackground($0) })
            note(T("Le fond bouge doucement aux couleurs de la pochette quand il n'y a pas de clip."))
            toggle(T("Clip en fond"), "film",
                   { model.clips.enabled }, { model.clips.setEnabled($0) })
            note(T("Extrait officiel de 30 s du clip (catalogue Apple Music), muet. Il remplace la pochette et l'artiste derrière l'horloge. Coupé sous 30 % de batterie avec le mode économie. Pas de clip ? Clic droit sur le bureau › Choisir une vidéo pour ce titre."))
            PillButton(title: T("Ouvrir mon dossier de clips"), icon: "folder") { ClipFolder.open() }
            note(T("Mets-y tes vidéos nommées « Artiste - Titre » (mp4, m4v ou mov) : elles passent toutes seules sur la bonne chanson."))
        }

        card {
            Text(T("Thème de couleur")).font(.system(size: 13, weight: .semibold))
            HStack(spacing: 10) {
                ForEach(ColorTheme.allCases, id: \.self) { theme in
                    ThemeChip(theme: theme, colors: theme.colors(art: model.artColors, custom: model.customColor),
                              selected: model.colorTheme == theme) { model.setColorTheme(theme) }
                }
            }
            if model.colorTheme == .custom {
                ColorPicker(T("Ma couleur"), selection: Binding(
                    get: { Color(nsColor: model.customColor) },
                    set: { model.setCustomColor(NSColor($0)) }), supportsOpacity: false)
                    .font(.system(size: 13))
            }
        }

        card {
            Text(T("Style des paroles")).font(.system(size: 13, weight: .semibold))
            Picker("", selection: Binding(get: { model.lyricsStyle }, set: { model.setLyricsStyle($0) })) {
                ForEach(LyricsStyle.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)   // 6 styles : trop serré en segments
            .labelsHidden()

            if NSScreen.screens.count > 1 {
                Text(T("Écran")).font(.system(size: 13, weight: .semibold)).padding(.top, 4)
                Picker("", selection: Binding(get: { min(model.screenIndex, NSScreen.screens.count - 1) },
                                              set: { model.setScreen($0) })) {
                    ForEach(NSScreen.screens.indices, id: \.self) { i in
                        Text(NSScreen.screens[i].localizedName).tag(i)
                    }
                }
                .labelsHidden()
            }
        }

        lyricsSyncCard

        card {
            toggle(T("Mode économie"), "leaf.fill", { model.economyEnabled }, { model.setEconomy($0) })
            note(T("Les animations se mettent en pause quand le bureau est caché par des fenêtres, quand une app est en plein écran, ou quand la musique est en pause depuis 5 minutes."))
            if model.economy {
                Label(T("En pause en ce moment"), systemImage: "pause.circle.fill")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(.green)
            }
        }
    }

    // MARK: Synchronisation des paroles

    private var lyricsSyncCard: some View {
        let sync = model.sync
        return card {
            HStack {
                Text(T("Synchronisation des paroles")).font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(verbatim: LyricsSync.format(sync.offset))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                Text(T("Plus tard")).font(.system(size: 11)).foregroundStyle(.secondary)
                Slider(value: Binding(get: { sync.offset }, set: { sync.setOffset($0) }),
                       in: LyricsSync.range, step: 0.1)
                Text(T("Plus tôt")).font(.system(size: 11)).foregroundStyle(.secondary)
                Button(T("Réinitialiser")) { sync.setOffset(0) }
                    .disabled(sync.offset == 0)
            }
            note(T("Pendant la lecture, ⌃⌥⌘ → avance les paroles du titre en cours de 0,1 s et ⌃⌥⌘ ← les recule. Mixtape s'en souvient pour ce titre."))
            if sync.trackOffset != 0 {
                HStack {
                    Text(T("Ce titre") + " : " + LyricsSync.format(sync.trackOffset))
                        .font(.system(size: 12, weight: .medium))
                    Button(T("Réinitialiser")) { sync.resetTrack() }
                }
            }
            toggle(T("Compenser le retard de la sortie audio"), "airpodspro",
                   { sync.autoLatency }, { sync.setAutoLatency($0) })
            if let out = sync.output {
                note(T("Sortie") + " : " + (out.name.isEmpty ? "—" : out.name) + " · "
                     + LyricsSync.format(-out.latency).replacingOccurrences(of: "−", with: "") )
            }
        }
    }

    // MARK: Spotify

    private var spotify: some View {
        @Bindable var api = model.api
        return VStack(alignment: .leading, spacing: 18) {
        title(T("Musique"))
        card {
            Text(T("Source de la musique")).font(.system(size: 13, weight: .semibold))
            Picker("", selection: Binding(get: { model.player.choice }, set: { model.player.setChoice($0) })) {
                ForEach(SourceChoice.all, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            note(T("« Automatique » suit l'app qui joue (Spotify d'abord si rien ne joue). Lecteurs web pris en charge : YouTube Music, Deezer, SoundCloud, Tidal, Amazon Music… dans Safari, Chrome, Edge ou Brave."))
            note(T("Pour un lecteur web, active une fois « Autoriser JavaScript depuis les Apple Events » : Safari › menu Développement › Réglages développeur ; Chrome, Edge, Brave › Afficher › Options pour les développeurs."))
            note(T("Les apps de bureau Deezer, Tidal et Amazon Music ne peuvent pas être lues sur Mac : utilise leur lecteur web."))
        }
        card {
            toggle(T("Mode démo"), "play.rectangle", { model.player.demo }, { model.setDemo($0) })
            note(T("Une chanson inventée tourne en boucle, sans le son : pour voir l'effet sans musique, ou filmer Mixtape sans pochette ni paroles d'un vrai artiste."))
        }
        Text("Spotify").font(.system(size: 17, weight: .bold))
        note(T("Pour chercher des sons, voir tes playlists et ajouter à la file d'attente, Mixtape doit se connecter à ton compte Spotify Premium. Spotify demande pour ça un « Client ID » gratuit, à créer une seule fois :"))
        card {
            VStack(alignment: .leading, spacing: 6) {
                Text("1.  " + T("Ouvre developer.spotify.com/dashboard et connecte-toi."))
                Text("2.  " + T("« Create app » : nom Mixtape, coche « Web API »."))
                Text("3.  " + T("Dans « Redirect URIs », ajoute : ") + SpotifyAPI.redirectURI)
                Text("4.  " + T("Enregistre, puis copie le « Client ID » ci-dessous."))
            }
            .font(.system(size: 13))
            HStack(spacing: 8) {
                PillButton(title: T("Ouvrir le site Spotify"), icon: "safari") {
                    if let url = URL(string: "https://developer.spotify.com/dashboard") { NSWorkspace.shared.open(url) }
                }
                PillButton(title: copied ? "✓" : T("Copier l'adresse"), icon: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(SpotifyAPI.redirectURI, forType: .string)
                    copied = true
                }
            }
            TextField("Client ID", text: $api.clientID)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13, design: .monospaced))
            HStack(spacing: 8) {
                Circle().fill(api.isConnected ? Color.green : Color.orange).frame(width: 8, height: 8)
                Text(api.status ?? (api.isConnected ? T("Connecté à Spotify ✓") : T("Pas encore connecté")))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                PillButton(title: api.isConnected ? T("Reconnecter") : T("Connecter"), icon: "link", filled: true) {
                    api.connect()
                }
                if api.isConnected {
                    PillButton(title: T("Déconnecter"), icon: nil) { api.disconnect() }
                }
            }
        }
        if model.player.status == .notAuthorized {
            card {
                Label(T("Autorisation nécessaire"), systemImage: "lock.fill").foregroundStyle(.orange)
                note(T("Réglages Système › Confidentialité et sécurité › Automatisation › Mixtape Mac : active ") + "« \(model.player.sourceTitle) ».")
            }
        }
    }
    }

    // MARK: Économiseur

    @ViewBuilder
    private var screensaver: some View {
        title(T("Économiseur d'écran"))
        note(T("Quand ton Mac est inactif ou verrouillé, Mixtape peut s'afficher en grand. Dans les réglages qui vont s'ouvrir, choisis « Mixtape », puis dans « Écran verrouillé », règle « Lancer l'économiseur d'écran si inactif »."))
        card {
            PillButton(title: T("Ouvrir les réglages de l'économiseur"), icon: "moon.fill", filled: true) {
                model.actions.openSaverSettings()
            }
            note(T("Astuce : Réglages Système › Bureau et Dock › Coins actifs, pour lancer l'économiseur d'un geste."))
        }
    }

    // MARK: Général

    @ViewBuilder
    private var general: some View {
        title(T("Général"))
        card {
            HStack {
                Label(T("Langue"), systemImage: "globe").font(.system(size: 13, weight: .medium))
                Spacer()
                Picker("", selection: Binding(get: { model.language }, set: { model.setLanguage($0) })) {
                    ForEach(["auto", "fr", "en", "nl"], id: \.self) { Text(L10n.name($0)).tag($0) }
                }
                .labelsHidden()
                .frame(width: 180)
            }
            toggle(T("Ouvrir au démarrage du Mac"), "power",
                   { model.launchAtLogin }, { _ in model.actions.toggleLogin() })
        }

        card {
            Text(T("Mises à jour")).font(.system(size: 13, weight: .semibold))
            UpdateBox()
            if model.availableUpdate == nil {
                PillButton(title: T("Vérifier maintenant"), icon: "arrow.clockwise") { model.checkForUpdate() }
            }
            toggle(T("Notification à chaque nouvelle version"), "bell",
                   { model.updateNotifications }, { model.setUpdateNotifications($0) })
        }

        card {
            Text(T("Un souci ?")).font(.system(size: 13, weight: .semibold))
            Text(T("Ouvre un ticket GitHub déjà rempli (version, système, titre en cours…). Tu le relis dans ton navigateur avant de l'envoyer."))
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                PillButton(title: T("Signaler un bug"), icon: "ladybug") { model.reportBug(.bug) }
                if model.player.track != nil, model.lyrics.state.isSynced {
                    PillButton(title: T("Paroles décalées sur ce titre"), icon: "text.badge.xmark") { model.reportBug(.lyricsOffset) }
                }
            }
        }

        card {
            HStack(spacing: 10) {
                PillButton(title: T("Revoir l'accueil"), icon: "sparkles") { model.actions.openWelcome() }
                PillButton(title: "GitHub", icon: "link") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/\(Updater.repo)")!)
                }
                Spacer()
                PillButton(title: T("Désinstaller"), icon: "trash") { model.actions.uninstall() }
            }
        }
    }
}

/// Encadré « nouvelle version » avec le bouton Installer (réglages et mini-lecteur).
/// Pastille cliquable qui montre les deux couleurs d'un thème.
struct ThemeChip: View {
    let theme: ColorTheme
    let colors: [NSColor]
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Circle()
                    .fill(LinearGradient(colors: colors.map { Color(nsColor: $0) },
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 34, height: 34)
                    .overlay(Circle().strokeBorder(.white.opacity(selected ? 0.95 : 0.15), lineWidth: selected ? 2.5 : 1))
                    .shadow(color: Color(nsColor: colors.first ?? .white).opacity(selected ? 0.6 : 0), radius: 8)
                Text(theme.title)
                    .font(.system(size: 11, weight: selected ? .bold : .medium))
                    .foregroundStyle(.white.opacity(selected ? 1 : 0.7))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct UpdateBox: View {
    @Environment(AppModel.self) var model

    var body: some View {
        if let version = model.availableUpdate {
            VStack(alignment: .leading, spacing: 8) {
                Text(T("Nouvelle version disponible : ") + version)
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(.green)
                switch model.updateState {
                case .downloading:
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text(T("Téléchargement…")).font(.system(size: 12)) }
                case .installing:
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text(T("Installation, Mixtape va redémarrer…")).font(.system(size: 12)) }
                case .failed(let message):
                    Text(message).font(.system(size: 12)).foregroundStyle(.orange)
                    PillButton(title: T("Réessayer"), icon: "arrow.clockwise", filled: true) { model.installUpdate() }
                case .idle:
                    PillButton(title: T("Installer"), icon: "arrow.down.circle.fill", filled: true) { model.installUpdate() }
                }
            }
        } else {
            Text(T("Mixtape est à jour.") + " (\(Updater.current))")
                .font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }
}
