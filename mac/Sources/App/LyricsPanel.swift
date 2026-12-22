import SwiftUI
import AppKit
import Observation

/// Quelle ligne montrer dans la fenêtre « Toutes les paroles ».
/// Même logique que LyricsFollow côté Windows : garder les deux identiques.
enum LyricsFollow {
    /// Une pause plus courte que ça (secondes) ne mérite pas une ligne vide.
    static let shortBreak = 5.0

    /// Lignes à afficher : sans les vides du début et de la fin, ni les pauses courtes.
    /// Une vraie pause musicale reste, avec un texte vide (dessinée « ♪ »).
    static func rows(_ lines: [LyricLine]) -> [LyricLine] {
        func empty(_ line: LyricLine) -> Bool { line.text.trimmingCharacters(in: .whitespaces).isEmpty }
        guard let last = lines.lastIndex(where: { !empty($0) }) else { return [] }
        var out: [LyricLine] = []
        for i in 0...last {
            guard empty(lines[i]) else { out.append(lines[i]); continue }
            guard let before = out.last, !empty(before) else { continue }
            // la pause dure jusqu'à la prochaine ligne chantée
            let next = lines[i...last].first(where: { !empty($0) })?.time ?? lines[i].time
            if next - lines[i].time >= shortBreak { out.append(lines[i]) }
        }
        return out
    }

    /// Numéro de la ligne chantée maintenant ; nil avant la première.
    static func current(_ rows: [LyricLine], position: Double) -> Int? {
        var low = 0, high = rows.count
        while low < high {
            let mid = (low + high) / 2
            if rows[mid].time <= position { low = mid + 1 } else { high = mid }
        }
        return low == 0 ? nil : low - 1
    }

    /// Où avancer la chanson pour que cette ligne s'allume tout de suite.
    static func seek(to line: LyricLine, shift: Double) -> Double {
        // 2 centièmes de plus : sinon un arrondi laisserait la ligne d'avant allumée
        max(0, line.time - LyricsClock.lead - shift + 0.02)
    }

    /// Taille du texte selon la largeur de la fenêtre : on l'agrandit, les paroles grandissent.
    static func fontSize(width: Double) -> Double { min(40, max(17, width / 16)) }
}

// MARK: - Fenêtre

/// État de la fenêtre : suivre la chanson, ou laisser lire celui qui fait défiler.
@MainActor
@Observable
final class LyricsPanelState {
    var following = true
    var pinned: Bool = UserDefaults.standard.object(forKey: "lyricsPinned") as? Bool ?? true {
        didSet { UserDefaults.standard.set(pinned, forKey: "lyricsPinned"); onPin?(pinned) }
    }
    @ObservationIgnored var onPin: ((Bool) -> Void)?
}

/// Petite fenêtre redimensionnable, par-dessus les autres si on veut. Ne vole pas le clavier à l'app en cours.
final class LyricsPanelWindow: NSPanel {
    let state = LyricsPanelState()

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 360, height: 520),
                   styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        title = T("Paroles")
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = .black
        contentMinSize = NSSize(width: 280, height: 260)
        state.onPin = { [weak self] in self?.apply(pinned: $0) }
        apply(pinned: state.pinned)
        // la dernière place choisie ; sinon en haut à droite
        if !setFrameUsingName("MixtapeParoles"), let area = NSScreen.main?.visibleFrame {
            setFrameOrigin(NSPoint(x: area.maxX - frame.width - 24, y: area.maxY - frame.height - 24))
        }
        setFrameAutosaveName("MixtapeParoles")
    }

    private func apply(pinned: Bool) {
        level = pinned ? .floating : .normal
        // épinglée : sur tous les bureaux, et par-dessus une app en plein écran
        collectionBehavior = pinned ? [.canJoinAllSpaces, .fullScreenAuxiliary] : []
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) non utilisé")
    }

    override func sendEvent(_ event: NSEvent) {
        // on fait défiler soi-même : la fenêtre arrête de suivre la chanson
        // (l'élan du trackpad ne compte pas : il annulerait un clic sur « Revenir à la chanson »)
        if event.type == .scrollWheel, event.scrollingDeltaY != 0, event.momentumPhase == [], state.following {
            state.following = false
        }
        super.sendEvent(event)
    }
}

// MARK: - Contenu

struct LyricsPanelView: View {
    @Environment(AppModel.self) var model
    let state: LyricsPanelState

    @State var rows: [LyricLine] = []
    @State var current: Int?
    @State var hovered: Int?
    /// Une petite correction de position ne fait pas revenir à la ligne d'avant
    @State var clock = LyricsClock()

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                header
                content(font: LyricsFollow.fontSize(width: geo.size.width))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(minWidth: 280, maxWidth: .infinity, minHeight: 230, maxHeight: .infinity)
        .background { background.ignoresSafeArea() }
        .environment(\.colorScheme, .dark)
        .onAppear { refreshRows() }
        .onChange(of: model.lyrics.state) { refreshRows() }
        .task {
            // la ligne chantée, dix fois par seconde (moins en pause ; la boucle s'arrête avec la fenêtre)
            while !Task.isCancelled {
                let position = clock.position(model.lyricsPosition(at: Date()) + LyricsClock.lead, key: LyricsClock.key(rows))
                let now = LyricsFollow.current(rows, position: position)
                if now != current { withAnimation(.easeOut(duration: 0.25)) { current = now } }
                try? await Task.sleep(for: .milliseconds(model.player.isPlaying ? 100 : 400))
            }
        }
    }

    private func refreshRows() {
        if case .synced(let lines) = model.lyrics.state { rows = LyricsFollow.rows(lines) } else { rows = [] }
        current = nil
        state.following = true
    }

    private var background: some View {
        ZStack {
            Color(white: 0.06)
            if let image = model.shownArt.blurred {
                GeometryReader { geo in
                    Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
                .transition(.opacity)
            }
            Color.black.opacity(0.5)
        }
        .animation(.easeInOut(duration: 0.6), value: model.player.track?.id)
    }

    private var header: some View {
        HStack(spacing: 10) {
            if let image = model.thumbnail {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: model.player.track?.name ?? T("Rien en lecture"))
                    .font(.system(size: 13, weight: .bold)).lineLimit(1)
                Text(verbatim: model.player.track?.subtitle ?? model.player.sourceTitle)
                    .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if model.player.track != nil {
                GlassButton(model.player.isPlaying ? "pause.fill" : "play.fill", size: 13) { model.player.playPause() }
                    .help(model.player.isPlaying ? T("Pause") : T("Lecture"))
            }
            GlassButton(state.pinned ? "pin.fill" : "pin", active: state.pinned, size: 12) { state.pinned.toggle() }
                .help(T("Garder par-dessus les autres fenêtres"))
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func content(font: Double) -> some View {
        switch model.lyrics.state {
        case .synced where !rows.isEmpty: synced(font: font)
        case .plainOnly(let text): plain(text, font: font)
        case .loading: message(T("Recherche des paroles…"))
        case .instrumental: message(T("♪ Instrumental"))
        case .notFound, .synced: message(T("Pas de paroles pour ce titre"))
        case .idle: message(T("Lance un morceau dans ton app de musique"))
        }
    }

    private func message(_ text: String) -> some View {
        Text(text).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
            .multilineTextAlignment(.center).padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Paroles synchronisées

    private func synced(font: Double) -> some View {
        let canSeek = model.player.capabilities.contains(.seek)
        return ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: font * 0.55) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, line in
                        row(line, index: i, font: font, canSeek: canSeek).id(i)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 180)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .mask(fade)
            .overlay(alignment: .bottom) {
                if !state.following, current != nil {
                    PillButton(title: T("Revenir à la chanson"), icon: "arrow.uturn.backward", filled: true) {
                        state.following = true
                    }
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: state.following)
            .onChange(of: current) { if state.following { scroll(proxy) } }
            .onChange(of: state.following) { if state.following { scroll(proxy) } }
            // fenêtre ouverte en pleine chanson : on arrive directement sur la bonne ligne
            .onAppear { Task { @MainActor in if state.following, current != nil { scroll(proxy) } } }
            .onChange(of: rows) { proxy.scrollTo(0, anchor: .top) }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy) {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.9)) {
            proxy.scrollTo(current ?? 0, anchor: UnitPoint(x: 0.5, y: 0.35))
        }
    }

    private func row(_ line: LyricLine, index: Int, font: Double, canSeek: Bool) -> some View {
        let on = index == current
        let opacity = on ? 1 : (hovered == index && canSeek ? 0.8 : (index < (current ?? 0) ? 0.35 : 0.5))
        return Button {
            model.player.seek(to: LyricsFollow.seek(to: line, shift: model.sync.shift))
            current = index
            state.following = true
        } label: {
            Text(verbatim: line.text.isEmpty ? "♪" : line.text)
                .font(.system(size: font, weight: .bold))
                .foregroundStyle(.white.opacity(opacity))
                .shadow(color: on ? model.palette[0].opacity(0.8) : .clear, radius: 12)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(canSeek)
        .onHover { inside in
            if inside { hovered = index } else if hovered == index { hovered = nil }
        }
        .help(canSeek ? formatTime(line.time) : "")
    }

    /// Les lignes s'effacent en haut et en bas au lieu d'être coupées net.
    private var fade: some View {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.05),
                               .init(color: .black, location: 0.85), .init(color: .clear, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }

    // MARK: Paroles sans les heures

    private func plain(_ text: String, font: Double) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(T("Paroles sans synchronisation : fais défiler toi-même."))
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.5))
                Text(verbatim: text)
                    .font(.system(size: font * 0.8, weight: .semibold))
                    .lineSpacing(font * 0.3)
                    .foregroundStyle(.white.opacity(0.9))
                    .textSelection(.enabled)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // un autre titre repart du haut
        .id(text)
    }
}
