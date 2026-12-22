import SwiftUI
import AppKit

struct ControlBar: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let player = model.player

        HStack(spacing: 16) {
            // Titre en cours
            HStack(spacing: 12) {
                Group {
                    if let image = model.thumbnail {
                        Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Rectangle().fill(.white.opacity(0.1))
                            .overlay(Image(systemName: "music.note").opacity(0.5))
                    }
                }
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 9))

                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: player.track?.name ?? T("Rien en lecture"))
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Text(verbatim: player.track?.subtitle ?? player.sourceTitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(width: 165, alignment: .leading)

                // « J'aime » passe par l'API Spotify
                if player.isSpotify { HeartButton(size: 15) }
            }

            // Lecture
            HStack(spacing: 8) {
                if player.capabilities.contains(.shuffle) {
                    GlassButton("shuffle", active: player.shuffling, size: 13) { player.toggleShuffle() }
                }
                GlassButton("backward.fill", size: 15) { player.previous() }
                Button { player.playPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.white))
                        .shadow(color: model.palette[0].opacity(0.6), radius: 12)
                }
                .buttonStyle(.plain)
                GlassButton("forward.fill", size: 15) { player.next() }
                if player.capabilities.contains(.repeatMode) {
                    GlassButton("repeat", active: player.repeating, size: 13) { player.toggleRepeat() }
                }
            }

            // Progression
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                SeekBar(position: player.currentPosition(at: context.date),
                        duration: player.track?.duration ?? 0,
                        tint: model.palette[0]) { player.seek(to: $0) }
            }
            .frame(minWidth: 160, maxWidth: 300)

            // Volume (pas pour les lecteurs web)
            if player.capabilities.contains(.volume) {
            HStack(spacing: 6) {
                Image(systemName: player.volume < 1 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 11))
                    .opacity(0.7)
                    .frame(width: 16)
                Slider(value: Binding(get: { player.volume },
                                      set: { player.setVolume($0) }),
                       in: 0...100)
                    .controlSize(.mini)
                    .tint(.white)
                    .frame(width: 80)
            }
            }

            Rectangle().fill(.white.opacity(0.15)).frame(width: 1, height: 26)

            HStack(spacing: 4) {
                GlassButton("quote.bubble.fill", active: model.showLyrics, size: 13) { model.showLyrics.toggle() }
                GlassButton("text.alignleft", size: 13) { model.actions.toggleLyrics() }
                    .help(T("Toutes les paroles"))
                // File d'attente : API Spotify
                if player.isSpotify {
                    GlassButton("list.bullet", active: model.showQueue, size: 13) { model.showQueue.toggle() }
                }
                if !player.demo {
                    GlassButton("magnifyingglass", size: 13) { model.actions.openSearch() }
                }
                if player.track != nil {
                    GlassButton("square.and.arrow.up", size: 13) { model.shareMoment() }
                        .help(T("Partager ce moment"))
                }
                GlassButton("gearshape.fill", size: 13) { model.actions.openSettings() }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 14)
        .padding(.vertical, 9)
        .background(Capsule().fill(Color(white: 0.07).opacity(0.78)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
        .environment(\.colorScheme, .dark)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct SeekBar: View {
    let position: Double
    let duration: Double
    let tint: Color
    let onSeek: (Double) -> Void
    @State var dragValue: Double?
    @State var hovering = false

    var body: some View {
        let shown = dragValue ?? position
        HStack(spacing: 8) {
            Text(formatTime(shown))
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .opacity(0.65)
                .fixedSize()
                .frame(minWidth: 34, alignment: .trailing)

            GeometryReader { geo in
                let fraction = duration > 0 ? min(max(shown / duration, 0), 1) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.18))
                    Capsule()
                        .fill(LinearGradient(colors: [tint, .white], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(4, geo.size.width * fraction))
                    if hovering || dragValue != nil {
                        Circle().fill(.white)
                            .frame(width: 11, height: 11)
                            .offset(x: max(0, geo.size.width * fraction - 5.5))
                    }
                }
                .frame(height: hovering || dragValue != nil ? 6 : 4)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard duration > 0, geo.size.width > 0 else { return }
                            dragValue = min(max(value.location.x / geo.size.width, 0), 1) * duration
                        }
                        .onEnded { _ in
                            if let d = dragValue { onSeek(d) }
                            dragValue = nil
                        }
                )
            }
            .frame(height: 18)

            Text(formatTime(duration))
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .opacity(0.65)
                .fixedSize()
                .frame(minWidth: 34, alignment: .leading)
        }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

// MARK: - Petits composants réutilisables

struct GlassButton: View {
    let symbol: String
    var active: Bool = false
    var size: CGFloat = 14
    let action: () -> Void
    @State var hovering = false

    init(_ symbol: String, active: Bool = false, size: CGFloat = 14, action: @escaping () -> Void) {
        self.symbol = symbol
        self.active = active
        self.size = size
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(active ? Color.white : Color.white.opacity(0.62))
                .frame(width: 32, height: 32)
                .background(Circle().fill(.white.opacity(active ? 0.18 : (hovering ? 0.1 : 0))))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct PillButton: View {
    let title: String
    let icon: String?
    var filled: Bool = false
    let action: () -> Void
    @State var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .bold)) }
                Text(title).font(.system(size: 13, weight: .bold))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .foregroundStyle(filled ? Color.black : Color.white)
            .background(Capsule().fill(filled ? Color.white : Color.white.opacity(hovering ? 0.25 : 0.16)))
            .scaleEffect(hovering ? 1.04 : 1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

struct RemoteImage: View {
    let url: URL?
    var corner: CGFloat = 8
    var circle: Bool = false

    var body: some View {
        AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.25))) { phase in
            if let image = phase.image {
                image.resizable().aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(.white.opacity(0.08))
                    .overlay(Image(systemName: "music.note").foregroundStyle(.white.opacity(0.3)))
            }
        }
        .clipShape(circle ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: corner)))
    }
}

struct GlassPanel: ViewModifier {
    var corner: CGFloat = 22
    func body(content: Content) -> some View {
        content
            // Fond sombre translucide : pas de flou en direct, beaucoup plus léger
            .background(RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(Color(white: 0.07).opacity(0.78)))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 1))
            .shadow(color: .black.opacity(0.3), radius: 14, y: 5)
            .environment(\.colorScheme, .dark)
    }
}

extension View {
    func glassPanel(corner: CGFloat = 22) -> some View {
        modifier(GlassPanel(corner: corner))
    }
}


/// Cœur « J'aime » : ajoute ou retire le titre en cours de « Titres likés ».
struct HeartButton: View {
    @Environment(AppModel.self) var model
    var size: CGFloat = 15

    @State private var bump = false

    var body: some View {
        let on = model.liked == true
        Button {
            model.toggleLike()
            bump = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { bump = false }
        } label: {
            Image(systemName: on ? "heart.fill" : "heart")
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(on ? model.palette[0] : Color.white.opacity(0.75))
                .scaleEffect(bump ? 1.35 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.45), value: bump)
                .frame(width: size * 2, height: size * 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.player.track == nil)
        .help(on ? T("Retirer de tes Titres likés") : T("Ajouter à tes Titres likés"))
    }
}
