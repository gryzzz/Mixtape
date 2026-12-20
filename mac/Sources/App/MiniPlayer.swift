import SwiftUI
import AppKit

/// Le mini-lecteur qui s'ouvre quand on clique sur l'icône ♪ de la barre des menus.
struct MiniPlayerView: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let player = model.player
        let accent = model.palette[0]

        VStack(alignment: .leading, spacing: 14) {
            // Pochette + titre
            HStack(spacing: 14) {
                Group {
                    if let image = model.thumbnail {
                        Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Rectangle().fill(.white.opacity(0.08))
                            .overlay(Image(systemName: "music.note").opacity(0.4))
                    }
                }
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(color: accent.opacity(0.5), radius: 14, y: 4)

                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: player.track?.name ?? T("Rien en lecture"))
                        .font(.system(size: 15, weight: .bold)).lineLimit(2)
                    Text(verbatim: player.track?.artist ?? T("Spotify"))
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                SeekBar(position: player.currentPosition(at: context.date),
                        duration: player.track?.duration ?? 0,
                        tint: accent) { player.seek(to: $0) }
            }

            HStack {
                GlassButton("shuffle", active: player.shuffling, size: 13) { player.toggleShuffle() }
                Spacer()
                GlassButton("backward.fill", size: 16) { player.previous() }
                Button { player.playPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(.white))
                }
                .buttonStyle(.plain)
                GlassButton("forward.fill", size: 16) { player.next() }
                Spacer()
                GlassButton("repeat", active: player.repeating, size: 13) { player.toggleRepeat() }
            }

            HStack(spacing: 8) {
                Image(systemName: "speaker.fill").font(.system(size: 10)).opacity(0.6)
                Slider(value: Binding(get: { player.volume }, set: { player.setVolume($0) }), in: 0...100)
                    .controlSize(.small)
                    .tint(.white)
                Image(systemName: "speaker.wave.3.fill").font(.system(size: 10)).opacity(0.6)
            }

            Button { model.actions.openSearch() } label: {
                HStack {
                    Image(systemName: "magnifyingglass")
                    Text(T("Rechercher un son"))
                    Spacer()
                    Text(T("⌥ Espace")).font(.system(size: 11, weight: .semibold)).opacity(0.5)
                }
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.09)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let update = model.availableUpdate {
                VStack(alignment: .leading, spacing: 6) {
                    Text(T("Nouvelle version disponible : ") + update)
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(.green)
                    PillButton(title: T("Télécharger"), icon: "arrow.down.circle.fill", filled: true) {
                        NSWorkspace.shared.open(Updater.releasesPage)
                    }
                }
            }

            Divider().opacity(0.4)

            VStack(alignment: .leading, spacing: 8) {
                toggle(T("Fond d'écran Mixtape"), "rectangle.on.rectangle",
                       get: { model.wallpaperVisible }, set: { _ in model.actions.toggleWallpaper() })
                toggle(T("Horloge derrière l'artiste"), "person.crop.rectangle.stack",
                       get: { model.depthEnabled }, set: { model.setDepth($0) })
                toggle(T("Pochette 3D"), "cube.transparent",
                       get: { model.coverEnabled }, set: { model.setCover($0) })
                toggle(T("Halo au rythme du son"), "waveform",
                       get: { model.audioPulseEnabled }, set: { model.setAudioPulse($0) })
                if let error = model.audioPulseError, model.audioPulseEnabled {
                    Text(error).font(.system(size: 10)).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                toggle(T("Ouvrir au démarrage du Mac"), "power",
                       get: { model.launchAtLogin }, set: { _ in model.actions.toggleLogin() })
                if NSScreen.screens.count > 1 {
                    cycleRow(T("Écran"), "display",
                             value: "\(min(model.screenIndex, NSScreen.screens.count - 1) + 1) / \(NSScreen.screens.count)") {
                        model.setScreen((model.screenIndex + 1) % NSScreen.screens.count)
                    }
                }
                cycleRow(T("Langue"), "globe", value: L10n.name(model.language)) {
                    model.cycleLanguage()
                }
            }

            Divider().opacity(0.4)

            HStack(spacing: 12) {
                Button(T("Réglages")) { model.actions.openWelcome() }
                Button(T("Économiseur")) { model.actions.openSaverSettings() }
                Button(T("Désinstaller")) { model.actions.uninstall() }
                Spacer()
                Button(T("Quitter")) { model.actions.quit() }
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(width: 340)
        .environment(\.colorScheme, .dark)
    }

    private func cycleRow(_ title: String, _ icon: String, value: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: icon).font(.system(size: 12, weight: .medium))
                Spacer()
                Text(value + "  ›").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ title: String, _ icon: String,
                        get: @escaping () -> Bool, set: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: get, set: set)) {
            Label(title, systemImage: icon).font(.system(size: 12, weight: .medium))
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
    }
}
