import SwiftUI
import AppKit

struct SettingsView: View {
    @Environment(AppModel.self) var model
    let onClose: () -> Void
    @State var copied = false

    var body: some View {
        @Bindable var api = model.api

        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(model.palette[0])
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connexion à Spotify").font(.system(size: 22, weight: .heavy))
                    Text("Pour la recherche, les pages artistes et la file d'attente. Les paroles, l'horloge et les contrôles marchent sans.")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                step(1, "Ouvre le tableau de bord Spotify Developer et connecte-toi avec ton compte Premium.") {
                    Button("Ouvrir developer.spotify.com") {
                        if let url = URL(string: "https://developer.spotify.com/dashboard") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .controlSize(.small)
                }
                step(2, "Clique sur « Create app ». Nom : Mixtape Mac. Description : ce que tu veux. Coche « Web API ».") { EmptyView() }
                step(3, "Dans « Redirect URIs », colle exactement cette adresse puis clique sur « Add » :") {
                    HStack(spacing: 8) {
                        Text(SpotifyAPI.redirectURI)
                            .font(.system(size: 12, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.08)))
                        Button(copied ? "Copié ✓" : "Copier") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(SpotifyAPI.redirectURI, forType: .string)
                            copied = true
                        }
                        .controlSize(.small)
                    }
                }
                step(4, "Enregistre (« Save »), ouvre l'app, copie le « Client ID » et colle-le ici :") {
                    TextField("Client ID (32 caractères)", text: $api.clientID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, design: .monospaced))
                        .frame(maxWidth: 380)
                }
                step(5, "Clique sur « Connecter » et accepte dans ton navigateur.") { EmptyView() }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.05)))

            HStack(spacing: 10) {
                Circle()
                    .fill(api.isConnected ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                Text(api.status ?? (api.isConnected ? "Connecté à Spotify ✓" : "Pas encore connecté"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
                if api.isConnected {
                    Button("Déconnecter") { api.disconnect() }
                }
                Button(api.isConnected ? "Reconnecter" : "Connecter") { api.connect() }
                    .buttonStyle(.borderedProminent)
                    .disabled(api.clientID.trimmingCharacters(in: .whitespaces).isEmpty || api.isConnecting)
                Button("Fermer") { onClose() }
                    .keyboardShortcut(.cancelAction)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Économiseur d'écran").font(.system(size: 13, weight: .bold))
                Text("Dans Réglages Système › Économiseur d'écran, choisis « Mixtape ». Puis dans Écran verrouillé, règle « Lancer l'économiseur d'écran si inactif ». Il s'affichera quand ton Mac est inactif ou verrouillé. Mixtape Mac doit rester ouvert (icône ♪ dans la barre des menus).")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Ouvrir les réglages de l'économiseur") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .controlSize(.small)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Fond d'écran").font(.system(size: 13, weight: .bold))
                Text("Les commandes apparaissent quand tu bouges la souris sur le bureau et disparaissent après 4 secondes. L'icône ♪ dans la barre des menus permet de masquer le fond d'écran, de rechercher un son ou de quitter.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(26)
        .frame(width: 620)
    }

    private func step<Content: View>(_ n: Int, _ text: String,
                                     @ViewBuilder extra: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.system(size: 12, weight: .heavy))
                .frame(width: 22, height: 22)
                .background(Circle().fill(model.palette[0].opacity(0.85)))
            VStack(alignment: .leading, spacing: 8) {
                Text(text).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
                extra()
            }
        }
    }
}
