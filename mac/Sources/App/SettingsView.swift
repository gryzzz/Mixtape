import SwiftUI
import AppKit

/// Écrans d'accueil : guide pas à pas au premier lancement, et « Réglages » ensuite.
struct SettingsView: View {
    @Environment(AppModel.self) var model
    let startStep: Int
    let onClose: () -> Void
    @State var step = 0
    @State var copied = false

    private let stepCount = 6

    init(startStep: Int = 0, onClose: @escaping () -> Void) {
        self.startStep = startStep
        self.onClose = onClose
        _step = State(initialValue: startStep)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                switch step {
                case 0: welcome
                case 1: spotifyApp
                case 2: spotifyLogin
                case 3: screensaver
                case 4: audio
                default: done
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .id(step)
            .transition(.opacity)

            HStack(spacing: 6) {
                Spacer()
                ForEach(0..<stepCount, id: \.self) { i in
                    Capsule()
                        .fill(i == step ? model.palette[0] : Color.white.opacity(0.2))
                        .frame(width: i == step ? 22 : 8, height: 8)
                }
                Spacer()
            }
            .padding(.top, 10)
        }
        .padding(32)
        .frame(width: 640, height: 580)
        .background(Color(white: 0.06))
        .environment(\.colorScheme, .dark)
        .animation(.easeInOut(duration: 0.25), value: step)
    }

    private func go(_ s: Int) { step = s }

    private func page<Content: View>(_ emoji: String, _ title: String, _ text: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(emoji).font(.system(size: 44))
            Text(title).font(.system(size: 30, weight: .black).width(.condensed))
            Text(text).font(.system(size: 14)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            content()
        }
    }

    // MARK: Pages

    private var welcome: some View {
        page("🎧", T("Bienvenue dans Mixtape"),
             T("Mixtape transforme ton bureau en écran d'ambiance pour Spotify : pochette floutée qui bouge, halo de couleur, grosse horloge et paroles qui s'allument mot par mot. Ça prend 1 minute à régler.")) {
            HStack {
                PillButton(title: T("Commencer"), icon: "arrow.right", filled: true) { go(1) }
            }
            .padding(.top, 14)
        }
    }

    private var spotifyApp: some View {
        page("🎵", T("Lance un son dans Spotify"),
             T("Mixtape lit ce que joue l'app Spotify de ton Mac. Ouvre Spotify et lance n'importe quel morceau. Si macOS demande si Mixtape Mac peut contrôler Spotify, clique sur OK.")) {
            Group {
                switch model.player.status {
                case .ok:
                    Label(T("Trouvé : ") + (model.player.track.map { "\($0.name) — \($0.artist)" } ?? ""),
                          systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                case .notAuthorized:
                    VStack(alignment: .leading, spacing: 6) {
                        Label(T("Autorisation nécessaire"), systemImage: "lock.fill").foregroundStyle(.orange)
                        Button(T("Ouvrir les Réglages")) {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                default:
                    Label(T("En attente de Spotify"), systemImage: "hourglass").foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 14, weight: .semibold))
            .padding(.top, 10)

            HStack(spacing: 10) {
                PillButton(title: T("Ouvrir Spotify"), icon: "play.fill") { SpotifyPlayer.openSpotify() }
                PillButton(title: T("Continuer"), icon: "arrow.right", filled: true) { go(2) }
            }
            .padding(.top, 14)
        }
    }

    private var spotifyLogin: some View {
        @Bindable var api = model.api
        return ScrollView(showsIndicators: false) {
            page("🔎", T("Recherche (facultatif)"),
                 T("Pour chercher des sons, voir tes playlists et ajouter à la file d'attente, Mixtape doit se connecter à ton compte Spotify Premium. Spotify demande pour ça un « Client ID » gratuit, à créer une seule fois :")) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("1.  " + T("Ouvre developer.spotify.com/dashboard et connecte-toi."))
                    Text("2.  " + T("« Create app » : nom Mixtape, coche « Web API »."))
                    Text("3.  " + T("Dans « Redirect URIs », ajoute : ") + SpotifyAPI.redirectURI)
                    Text("4.  " + T("Enregistre, puis copie le « Client ID » ci-dessous."))
                }
                .font(.system(size: 13))
                .padding(.top, 6)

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
                .padding(.top, 4)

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
                    PillButton(title: api.isConnected ? T("Continuer") : T("Passer"), icon: "arrow.right") { go(3) }
                }
                .padding(.top, 6)
            }
        }
    }

    private var screensaver: some View {
        page("🌙", T("Économiseur d'écran"),
             T("Quand ton Mac est inactif ou verrouillé, Mixtape peut s'afficher en grand. Dans les réglages qui vont s'ouvrir, choisis « Mixtape », puis dans « Écran verrouillé », règle « Lancer l'économiseur d'écran si inactif ».")) {
            HStack(spacing: 10) {
                PillButton(title: T("Ouvrir les réglages de l'économiseur"), icon: "moon.fill", filled: true) {
                    model.actions.openSaverSettings()
                    go(4)
                }
                PillButton(title: T("Passer"), icon: "arrow.right") { go(4) }
            }
            .padding(.top, 14)
        }
    }

    private var audio: some View {
        page("〰️", T("Halo au rythme du son"),
             T("Le halo peut battre au rythme de ta musique. macOS va demander l'autorisation « Enregistrement de l'écran » : seul le son de Spotify est utilisé, rien n'est enregistré. Après l'avoir activée, relance Mixtape.")) {
            if let error = model.audioPulseError {
                Text(error).font(.system(size: 12)).foregroundStyle(.orange)
            }
            HStack(spacing: 10) {
                PillButton(title: T("Activer"), icon: "waveform", filled: true) {
                    model.setAudioPulse(true)
                    go(5)
                }
                PillButton(title: T("Passer"), icon: "arrow.right") {
                    model.setAudioPulse(false)
                    go(5)
                }
            }
            .padding(.top, 14)
        }
    }

    private var done: some View {
        page("✨", T("C'est prêt !"),
             T("Le fond d'écran Mixtape est derrière tes fenêtres. Clique sur l'icône ♪ dans la barre des menus pour le mini-lecteur et les réglages. Recherche un son n'importe quand avec ⌥ + Espace.")) {
            Toggle(T("Ouvrir au démarrage du Mac"), isOn: Binding(
                get: { model.launchAtLogin }, set: { _ in model.actions.toggleLogin() }))
                .toggleStyle(.switch)
                .padding(.top, 8)
            HStack {
                PillButton(title: T("Terminer"), icon: "checkmark", filled: true) {
                    UserDefaults.standard.set(true, forKey: "onboardingDone")
                    onClose()
                }
            }
            .padding(.top, 14)
        }
    }
}
