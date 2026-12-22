import SwiftUI
import AppKit

// MARK: - File d'attente (à gauche du fond d'écran)

struct QueuePanel: View {
    @Environment(AppModel.self) var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(T("À suivre")).font(.system(size: 20, weight: .heavy))
                Spacer()
                if model.api.isConnected {
                    GlassButton("arrow.clockwise", size: 12) { model.refreshQueue() }
                }
            }

            if let track = model.player.track {
                HStack(spacing: 10) {
                    Group {
                        if let image = model.thumbnail {
                            Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                        } else {
                            Rectangle().fill(.white.opacity(0.08))
                        }
                    }
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(T("EN COURS")).font(.system(size: 9, weight: .bold)).tracking(1.5)
                            .foregroundStyle(model.palette[0])
                        Text(verbatim: track.name).font(.system(size: 13, weight: .bold)).lineLimit(1)
                        Text(verbatim: track.subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if model.player.isPlaying { EqualizerBars(color: model.palette[0]) }
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.08)))
            }

            if !model.api.isConnected {
                ConnectPrompt(text: T("Connecte ton compte Spotify pour voir ta file d'attente."))
            } else if let error = model.queueError, model.queue.isEmpty {
                Text(error).font(.system(size: 12)).foregroundStyle(.secondary)
            } else if model.queue.isEmpty {
                Text(T("La file d'attente est vide."))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .padding(.top, 4)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(model.queue.prefix(40).enumerated()), id: \.offset) { i, track in
                            TrackRow(track: track, showQueueButton: false) {
                                // On avance jusqu'à ce titre : la playlist continue normalement
                                model.player.skip(count: i + 1)
                                model.refreshQueueSoon()
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(width: 310)
        .frame(maxHeight: 620, alignment: .top)
        .glassPanel()
    }
}

struct EqualizerBars: View {
    let color: Color
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(color)
                        .frame(width: 3, height: 5 + 11 * abs(sin(t * (3.1 + Double(i) * 1.3) + Double(i))))
                }
            }
            .frame(height: 16, alignment: .bottom)
        }
    }
}

/// Une ligne de titre : clic = lecture, « + » = ajouter à la file.
struct TrackRow: View {
    @Environment(AppModel.self) var model
    let track: STrack
    var number: Int? = nil
    var showArtwork: Bool = true
    var showQueueButton: Bool = true
    let action: () -> Void
    @State var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            Button(action: action) {
                HStack(spacing: 10) {
                    if let number {
                        Text("\(number)")
                            .font(.system(size: 12, weight: .bold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 20)
                    }
                    if showArtwork {
                        RemoteImage(url: track.album?.smallImageURL, corner: 6)
                            .frame(width: 40, height: 40)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: track.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        Text(verbatim: track.artistNames).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if hovering {
                        Image(systemName: "play.fill").font(.system(size: 11))
                    } else {
                        Text(track.durationText)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showQueueButton {
                Button { model.addToQueue(track) } label: {
                    Image(systemName: "text.badge.plus")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(.white.opacity(hovering ? 0.14 : 0.06)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(T("Ajouter à la file d'attente"))
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 9).fill(.white.opacity(hovering ? 0.1 : 0)))
        .onHover { hovering = $0 }
        .contextMenu {
            Button(T("Lire")) { action() }
            Button(T("Ajouter à la file d'attente")) { model.addToQueue(track) }
        }
    }
}

struct ConnectPrompt: View {
    @Environment(AppModel.self) var model
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text).font(.system(size: 12)).foregroundStyle(.secondary)
            PillButton(title: T("Connecter Spotify"), icon: "link", filled: true) {
                model.actions.openSettings()
            }
        }
        .padding(.top, 4)
    }
}

struct SectionTitle: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title).font(.system(size: 15, weight: .heavy))
    }
}
