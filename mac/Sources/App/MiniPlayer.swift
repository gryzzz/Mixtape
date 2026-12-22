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
                    Text(verbatim: player.track?.artist ?? player.sourceTitle)
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if player.isSpotify { HeartButton(size: 17) }
            }

            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                SeekBar(position: player.currentPosition(at: context.date),
                        duration: player.track?.duration ?? 0,
                        tint: accent) { player.seek(to: $0) }
            }

            HStack {
                if player.capabilities.contains(.shuffle) {
                    GlassButton("shuffle", active: player.shuffling, size: 13) { player.toggleShuffle() }
                }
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
                if player.capabilities.contains(.repeatMode) {
                    GlassButton("repeat", active: player.repeating, size: 13) { player.toggleRepeat() }
                }
            }

            if player.capabilities.contains(.volume) {
            HStack(spacing: 8) {
                Image(systemName: "speaker.fill").font(.system(size: 10)).opacity(0.6)
                Slider(value: Binding(get: { player.volume }, set: { player.setVolume($0) }), in: 0...100)
                    .controlSize(.small)
                    .tint(.white)
                Image(systemName: "speaker.wave.3.fill").font(.system(size: 10)).opacity(0.6)
            }
            }

            if !player.demo {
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
            }

            Button { model.actions.toggleLyrics() } label: {
                HStack {
                    Image(systemName: "text.alignleft")
                    Text(T("Toutes les paroles"))
                    Spacer()
                    Text(verbatim: "⌃⌥⌘ L").font(.system(size: 11, weight: .semibold)).opacity(0.5)
                }
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.09)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if model.availableUpdate != nil {
                UpdateBox()
            }

            // Style des paroles directement ici : c'est le réglage qu'on change le plus
            HStack(spacing: 6) {
                Image(systemName: "text.quote").font(.system(size: 11)).opacity(0.6)
                Picker("", selection: Binding(get: { model.lyricsStyle }, set: { model.setLyricsStyle($0) })) {
                    ForEach(LyricsStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)   // 6 styles : trop serré en segments
                .labelsHidden()
            }

            Divider().opacity(0.4)

            HStack(spacing: 14) {
                Button { model.actions.openPreferences() } label: {
                    Label(T("Réglages"), systemImage: "gearshape.fill")
                }
                if player.track != nil {
                    Button { model.shareMoment() } label: {
                        Label(T("Partager ce moment"), systemImage: "square.and.arrow.up")
                    }
                }
                Button { model.actions.openRetro() } label: { Image(systemName: "chart.bar.fill") }
                    .help(T("Ta rétro"))
                    .accessibilityLabel(T("Ta rétro"))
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
