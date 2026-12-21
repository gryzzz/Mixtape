import SwiftUI
import AppKit
import QuartzCore

// Tout ce qui bouge en continu passe par Core Animation :
// la carte graphique s'en occupe, le processeur ne fait presque rien.

// MARK: - Fond : image qui dérive lentement

/// `foreground == true` : couche transparente avec seulement l'image (le sujet détouré),
/// animée exactement comme le fond pour rester parfaitement alignée.
struct AmbientBackground: NSViewRepresentable {
    let image: CGImage?
    let colors: [NSColor]
    var foreground: Bool = false

    func makeNSView(context: Context) -> AmbientBackgroundView {
        let view = AmbientBackgroundView(foreground: foreground)
        view.set(image: image)
        view.set(colors: colors)
        return view
    }

    func updateNSView(_ view: AmbientBackgroundView, context: Context) {
        view.set(image: image)
        view.set(colors: colors)
    }
}

final class AmbientBackgroundView: NSView {
    private let isForeground: Bool
    private let drift = CALayer()
    private let imageLayer = CALayer()
    private let blobA = CAGradientLayer()
    private let blobB = CAGradientLayer()
    private let shade = CAGradientLayer()
    private var currentImage: CGImage?
    private var currentColors: [NSColor] = []
    private var lastSize: CGSize = .zero

    /// Toutes les animations démarrent au même instant « absolu » :
    /// le fond et le sujet détouré bougent donc ensemble.
    private static let epoch: CFTimeInterval = 1

    init(foreground: Bool) {
        isForeground = foreground
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) {
        isForeground = false
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        let root = CALayer()
        root.backgroundColor = isForeground ? nil : NSColor.black.cgColor
        root.masksToBounds = true
        layer = root
        wantsLayer = true
        layerContentsRedrawPolicy = .never

        imageLayer.contentsGravity = .resizeAspectFill
        imageLayer.minificationFilter = .linear
        imageLayer.magnificationFilter = .linear
        drift.addSublayer(imageLayer)
        root.addSublayer(drift)

        guard !isForeground else { return }

        for blob in [blobA, blobB] {
            blob.type = .radial
            blob.startPoint = CGPoint(x: 0.5, y: 0.5)
            blob.endPoint = CGPoint(x: 1, y: 1)
            root.addSublayer(blob)
        }

        shade.colors = [
            NSColor.black.withAlphaComponent(0.5).cgColor,
            NSColor.black.withAlphaComponent(0.12).cgColor,
            NSColor.black.withAlphaComponent(0.22).cgColor,
            NSColor.black.withAlphaComponent(0.78).cgColor,
        ]
        shade.locations = [0, 0.35, 0.65, 1]
        shade.startPoint = CGPoint(x: 0.5, y: 1)
        shade.endPoint = CGPoint(x: 0.5, y: 0)
        root.addSublayer(shade)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        relayout()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        relayout()
    }

    private func relayout() {
        guard bounds.size != lastSize, bounds.width > 0 else { return }
        lastSize = bounds.size
        let w = bounds.width, h = bounds.height

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        drift.bounds = CGRect(x: 0, y: 0, width: w * 1.15, height: h * 1.15)
        drift.position = CGPoint(x: w / 2, y: h / 2)
        imageLayer.frame = drift.bounds
        if !isForeground {
            let d = max(w, h) * 0.95
            blobA.bounds = CGRect(x: 0, y: 0, width: d, height: d)
            blobA.position = CGPoint(x: w * 0.28, y: h * 0.62)
            blobB.bounds = CGRect(x: 0, y: 0, width: d * 0.85, height: d * 0.85)
            blobB.position = CGPoint(x: w * 0.75, y: h * 0.35)
            shade.frame = bounds
        }
        CATransaction.commit()

        startAnimations(w: w, h: h)
    }

    private func forever(_ animation: CAAnimation, duration: CFTimeInterval) {
        animation.duration = duration
        animation.repeatCount = .infinity
        animation.beginTime = Self.epoch
        animation.isRemovedOnCompletion = false
    }

    private func startAnimations(w: CGFloat, h: CGFloat) {
        drift.removeAllAnimations()

        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 1.0
        scale.toValue = 1.1
        scale.autoreverses = true
        scale.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        forever(scale, duration: 17)
        drift.add(scale, forKey: "scale")

        let center = CGPoint(x: w / 2, y: h / 2)
        let move = CAKeyframeAnimation(keyPath: "position")
        move.values = [
            center,
            CGPoint(x: center.x + w * 0.025, y: center.y - h * 0.018),
            CGPoint(x: center.x - w * 0.02, y: center.y + h * 0.02),
            center,
        ].map { NSValue(point: $0) }
        move.calculationMode = .cubic
        forever(move, duration: 31)
        drift.add(move, forKey: "move")

        guard !isForeground else { return }
        blobA.removeAllAnimations()
        blobB.removeAllAnimations()

        let moveA = CAKeyframeAnimation(keyPath: "position")
        moveA.values = [
            CGPoint(x: w * 0.28, y: h * 0.62), CGPoint(x: w * 0.45, y: h * 0.75),
            CGPoint(x: w * 0.2, y: h * 0.4), CGPoint(x: w * 0.28, y: h * 0.62),
        ].map { NSValue(point: $0) }
        moveA.calculationMode = .cubic
        forever(moveA, duration: 23)
        blobA.add(moveA, forKey: "move")

        let moveB = CAKeyframeAnimation(keyPath: "position")
        moveB.values = [
            CGPoint(x: w * 0.75, y: h * 0.35), CGPoint(x: w * 0.6, y: h * 0.2),
            CGPoint(x: w * 0.82, y: h * 0.6), CGPoint(x: w * 0.75, y: h * 0.35),
        ].map { NSValue(point: $0) }
        moveB.calculationMode = .cubic
        forever(moveB, duration: 29)
        blobB.add(moveB, forKey: "move")
    }

    func set(image: CGImage?) {
        guard image !== currentImage else { return }
        currentImage = image
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 1.0
        imageLayer.add(fade, forKey: "fade")
        imageLayer.contents = image

        // Transition entre morceaux : le nouveau fond arrive avec un léger zoom
        if image != nil {
            let punch = CABasicAnimation(keyPath: "transform.scale")
            punch.fromValue = 1.12
            punch.toValue = 1.0
            punch.duration = 1.6
            punch.timingFunction = CAMediaTimingFunction(name: .easeOut)
            imageLayer.add(punch, forKey: "punch")
        }
    }

    func set(colors: [NSColor]) {
        guard !isForeground, !colors.isEmpty, colors != currentColors else { return }
        currentColors = colors
        let a = colors[0]
        let b = colors.count > 1 ? colors[1] : colors[0]
        CATransaction.begin()
        CATransaction.setAnimationDuration(1.2)
        blobA.colors = [a.withAlphaComponent(0.4).cgColor, a.withAlphaComponent(0).cgColor]
        blobB.colors = [b.withAlphaComponent(0.3).cgColor, b.withAlphaComponent(0).cgColor]
        CATransaction.commit()
    }
}

// MARK: - Pochette nette qui flotte en 3D

struct FloatingCover: NSViewRepresentable {
    let image: CGImage?
    var driver: GlowDriver? = nil

    func makeNSView(context: Context) -> FloatingCoverView {
        let view = FloatingCoverView(frame: .zero)
        view.set(image: image)
        driver?.cover = view
        return view
    }

    func updateNSView(_ view: FloatingCoverView, context: Context) {
        view.set(image: image)
        driver?.cover = view
    }
}

final class FloatingCoverView: NSView {
    private let bounce = CALayer()
    private let tilt = CALayer()
    private let card = CALayer()
    private var currentImage: CGImage?
    private var lastSize: CGSize = .zero

    override init(frame: NSRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        let root = CALayer()
        var perspective = CATransform3DIdentity
        perspective.m34 = -1.0 / 900.0
        bounce.sublayerTransform = perspective
        layer = root
        wantsLayer = true
        layerContentsRedrawPolicy = .never

        tilt.shadowColor = NSColor.black.cgColor
        tilt.shadowOpacity = 0.55
        tilt.shadowRadius = 28
        tilt.shadowOffset = CGSize(width: 0, height: -16)
        card.contentsGravity = .resizeAspectFill
        card.cornerRadius = 18
        card.masksToBounds = true
        card.borderWidth = 1
        card.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        tilt.addSublayer(card)
        bounce.addSublayer(tilt)
        root.addSublayer(bounce)
    }

    /// Petit rebond au rythme (0 = repos, 1 = temps fort).
    func set(beat: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let s = 1 + 0.04 * beat
        bounce.transform = CATransform3DMakeScale(s, s, 1)
        CATransaction.commit()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        relayout()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        relayout()
    }

    private func relayout() {
        guard bounds.size != lastSize, bounds.width > 0 else { return }
        lastSize = bounds.size
        let side = min(bounds.width, bounds.height) * 0.82
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bounce.frame = bounds
        tilt.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        tilt.position = CGPoint(x: bounds.midX, y: bounds.midY)
        card.frame = tilt.bounds
        tilt.shadowPath = CGPath(roundedRect: tilt.bounds, cornerWidth: 18, cornerHeight: 18, transform: nil)
        CATransaction.commit()
        animate()
    }

    private func rotation(y: CGFloat, x: CGFloat) -> NSValue {
        var t = CATransform3DMakeRotation(y * .pi / 180, 0, 1, 0)
        t = CATransform3DRotate(t, x * .pi / 180, 1, 0, 0)
        return NSValue(caTransform3D: t)
    }

    private func animate() {
        tilt.removeAllAnimations()
        let sway = CAKeyframeAnimation(keyPath: "transform")
        sway.values = [rotation(y: 12, x: -5), rotation(y: -9, x: 6), rotation(y: 7, x: -7), rotation(y: 12, x: -5)]
        sway.calculationMode = .cubic
        sway.duration = 14
        sway.repeatCount = .infinity
        tilt.add(sway, forKey: "sway")

        let float = CABasicAnimation(keyPath: "position.y")
        float.fromValue = bounds.midY - 8
        float.toValue = bounds.midY + 8
        float.autoreverses = true
        float.duration = 4.5
        float.repeatCount = .infinity
        float.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        tilt.add(float, forKey: "float")
    }

    func set(image: CGImage?) {
        guard image !== currentImage else { return }
        currentImage = image
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 0.8
        card.add(fade, forKey: "fade")
        card.contents = image
        tilt.opacity = image == nil ? 0 : 1
    }
}

// MARK: - Halo lumineux sur les bords

/// Fait battre le halo et la pochette 3D au rythme, 30 fois par seconde, sans redessiner SwiftUI.
final class GlowDriver {
    weak var view: EdgeGlowView?
    weak var cover: FloatingCoverView?
    func apply(level: CGFloat) {
        view?.set(level: level)
        cover?.set(beat: level)
    }
    func reset() {
        view?.resetBreathing()
        cover?.set(beat: 0)
    }
}

struct EdgeGlow: NSViewRepresentable {
    let colors: [NSColor]
    var thickness: CGFloat = 120
    var driver: GlowDriver? = nil

    func makeNSView(context: Context) -> EdgeGlowView {
        let view = EdgeGlowView(frame: .zero)
        view.thickness = thickness
        view.set(colors: colors)
        driver?.view = view
        return view
    }

    func updateNSView(_ view: EdgeGlowView, context: Context) {
        if view.thickness != thickness {
            view.thickness = thickness
            view.relayout()
        }
        view.set(colors: colors)
        driver?.view = view
    }
}

final class EdgeGlowView: NSView {
    var thickness: CGFloat = 120
    private let container = CALayer()
    private let top = CAGradientLayer()
    private let bottom = CAGradientLayer()
    private let left = CAGradientLayer()
    private let right = CAGradientLayer()
    private var currentColors: [NSColor] = []
    private var currentScale: CGFloat = 1
    private var breathing = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        let root = CALayer()
        layer = root
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        root.addSublayer(container)
        for strip in [top, bottom, left, right] {
            strip.locations = [0, 0.18, 1]
            container.addSublayer(strip)
        }
        top.startPoint = CGPoint(x: 0.5, y: 1); top.endPoint = CGPoint(x: 0.5, y: 0)
        bottom.startPoint = CGPoint(x: 0.5, y: 0); bottom.endPoint = CGPoint(x: 0.5, y: 1)
        left.startPoint = CGPoint(x: 0, y: 0.5); left.endPoint = CGPoint(x: 1, y: 0.5)
        right.startPoint = CGPoint(x: 1, y: 0.5); right.endPoint = CGPoint(x: 0, y: 0.5)
        resetBreathing()
    }

    /// Le halo « respire » tout seul quand il n'y a pas d'audio.
    func resetBreathing() {
        guard !breathing else { return }
        breathing = true
        currentScale = 1
        relayout()
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0.55
        pulse.toValue = 1.0
        pulse.duration = 2.8
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        container.add(pulse, forKey: "pulse")
    }

    /// Niveau du son entre 0 et 1.
    func set(level: CGFloat) {
        if breathing {
            breathing = false
            container.removeAnimation(forKey: "pulse")
        }
        let v = min(1, max(0, level))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        container.opacity = Float(0.45 + 0.55 * v)
        currentScale = 0.85 + 0.4 * v
        relayout()
        CATransaction.commit()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        relayout()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        relayout()
    }

    func relayout() {
        let w = bounds.width, h = bounds.height, t = thickness * currentScale
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        container.frame = bounds
        top.frame = CGRect(x: 0, y: h - t, width: w, height: t)
        bottom.frame = CGRect(x: 0, y: 0, width: w, height: t)
        left.frame = CGRect(x: 0, y: 0, width: t, height: h)
        right.frame = CGRect(x: w - t, y: 0, width: t, height: h)
        CATransaction.commit()
    }

    func set(colors: [NSColor]) {
        guard !colors.isEmpty, colors != currentColors else { return }
        currentColors = colors
        let a = colors[0]
        let b = colors.count > 1 ? colors[1] : colors[0]
        func stops(_ c: NSColor) -> [CGColor] {
            [c.withAlphaComponent(0.85).cgColor, c.withAlphaComponent(0.35).cgColor, c.withAlphaComponent(0).cgColor]
        }
        CATransaction.begin()
        CATransaction.setAnimationDuration(1.2)
        top.colors = stops(a)
        bottom.colors = stops(a)
        left.colors = stops(b)
        right.colors = stops(b)
        CATransaction.commit()
    }
}

// MARK: - Grosse horloge (redessinée une fois par minute)

struct ClockView: View {
    var size: CGFloat = 170

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "H:mm"
        return f
    }()

    private static var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.locale = L10n.locale
        f.dateFormat = "EEEE d MMMM"
        return f
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: -size * 0.06) {
                Text(Self.dateFormatter.string(from: context.date).uppercased(with: L10n.locale))
                    .font(.system(size: max(9, size * 0.09), weight: .semibold))
                    .tracking(size * 0.025)
                    .opacity(0.8)
                Text(Self.timeFormatter.string(from: context.date))
                    .font(.system(size: size, weight: .semibold).width(.compressed))
                    .monospacedDigit()
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.3), radius: 16, y: 4)
        }
    }
}

// MARK: - Paroles façon vidéo : mots géants qui apparaissent un par un

struct LyricsDisplay: View {
    let lines: [LyricLine]
    let position: (Date) -> Double
    var fontSize: CGFloat = 104
    var accent: Color = .white
    var paused = false
    var emojis = true

    var body: some View {
        TimelineView(.periodic(from: .now, by: paused ? 3600 : 0.05)) { context in
            // position déjà avancée et lissée par StyledLyrics (LyricsClock)
            let frame = LyricsFrame.make(lines: lines, position: position(context.date))
            StackedLyricsView(data: frame, fontSize: fontSize, accent: accent, emojis: emojis)
                .equatable()
        }
    }
}

/// Redessinée seulement quand la ligne ou un mot change.
struct StackedLyricsView: View, Equatable {
    let data: LyricsFrame
    let fontSize: CGFloat
    let accent: Color
    var emojis = true

    var body: some View {
        VStack(spacing: fontSize * 0.25) {
            WordStack(text: data.current, litWords: data.index < 0 ? 1 : data.litWords,
                      fontSize: fontSize, accent: accent,
                      emojis: emojis && data.index >= 0 ? EmojiWords.picks(data.current) : [])
                .id(data.index)
                .transition(.asymmetric(
                    insertion: .opacity,
                    removal: .opacity.combined(with: .scale(scale: 1.06)).combined(with: .offset(y: -fontSize * 0.3))
                ))

            Text(verbatim: data.next.isEmpty ? " " : data.next)
                .font(.system(size: fontSize * 0.24, weight: .bold).width(.condensed))
                .foregroundStyle(.white.opacity(0.38))
                .lineLimit(1)
                .id("next-\(data.index)")
                .transition(.opacity)
        }
        .multilineTextAlignment(.center)
        .compositingGroup()
        .shadow(color: .black.opacity(0.45), radius: 14, y: 4)
        .animation(.easeInOut(duration: 0.35), value: data.index)
    }
}

struct WordItem: Hashable {
    let index: Int
    let word: String
}

struct WordStack: View {
    let text: String
    let litWords: Int
    let fontSize: CGFloat
    let accent: Color
    var emojis: [EmojiPick] = []

    /// Range les mots en lignes de ~14 caractères (3 mots maximum).
    private var rows: [[WordItem]] {
        let words = text.split(separator: " ").map(String.init)
        var rows: [[WordItem]] = []
        var current: [WordItem] = []
        var length = 0
        for (i, word) in words.enumerated() {
            if !current.isEmpty && (length + word.count > 14 || current.count >= 3) {
                rows.append(current)
                current = []
                length = 0
            }
            current.append(WordItem(index: i, word: word))
            length += word.count + 1
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }

    var body: some View {
        let rows = self.rows
        VStack(spacing: -fontSize * 0.14) {
            ForEach(0..<rows.count, id: \.self) { r in
                HStack(spacing: fontSize * 0.2) {
                    ForEach(rows[r], id: \.index) { item in
                        let lit = item.index < litWords
                        let active = item.index == litWords - 1
                        Text(verbatim: item.word)
                            .font(.system(size: fontSize, weight: .black).width(.condensed))
                            .foregroundStyle(active ? accent : Color.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .opacity(lit ? 1 : 0)
                            .scaleEffect(lit ? 1 : 0.55, anchor: .bottom)
                            .blur(radius: lit ? 0 : 6)
                            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: lit)
                            .animation(.easeOut(duration: 0.25), value: active)
                            .overlay(alignment: .topTrailing) {
                                if let emoji = emojis.first(where: { $0.index == item.index }) {
                                    EmojiBurst(emoji: emoji.emoji, size: fontSize * 0.8, active: lit)
                                        .offset(x: fontSize * 0.46, y: -fontSize * 0.36)
                                }
                            }
                    }
                }
            }
        }
    }
}

/// Titre en grand quand il n'y a pas de paroles synchronisées.
struct NowPlayingTitle: View {
    let title: String
    let artist: String
    var subtitle: String? = nil
    var fontSize: CGFloat = 80

    var body: some View {
        VStack(spacing: fontSize * 0.12) {
            Text(verbatim: title)
                .font(.system(size: fontSize, weight: .black).width(.condensed))
                .lineLimit(2)
                .minimumScaleFactor(0.5)
            Text(verbatim: artist)
                .font(.system(size: fontSize * 0.32, weight: .semibold))
                .opacity(0.75)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: max(10, fontSize * 0.17), weight: .medium))
                    .opacity(0.45)
                    .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.45), radius: 14, y: 4)
    }
}

// MARK: - Styles de paroles

enum LyricsStyle: String, CaseIterable, Codable {
    case giant, karaoke, minimal

    var title: String {
        switch self {
        case .giant: return T("Mots géants")
        case .karaoke: return T("Karaoké")
        case .minimal: return T("Discret")
        }
    }

    var next: LyricsStyle {
        let all = LyricsStyle.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    static var saved: LyricsStyle {
        LyricsStyle(rawValue: UserDefaults.standard.string(forKey: "lyricsStyle") ?? "") ?? .giant
    }
}

/// Paroles dans le style choisi. Se redessine seulement quand la ligne ou un mot change.
struct StyledLyrics: View {
    let lines: [LyricLine]
    let position: (Date) -> Double
    let style: LyricsStyle
    var scale: CGFloat = 1
    var accent: Color = .white
    /// Mode économie : plus de mise à jour tant que personne ne regarde
    var paused = false
    /// Emojis qui jaillissent à côté de certains mots
    var emojis = true
    /// Ne recule jamais pour une petite correction de position (voir LyricsClock)
    @State private var clock = LyricsClock()

    /// Position utilisée pour allumer les mots : avance fixe + lissage.
    private func sung(_ date: Date) -> Double {
        clock.position(position(date) + LyricsClock.lead, key: LyricsClock.key(lines))
    }

    var body: some View {
        switch style {
        case .giant:
            LyricsDisplay(lines: lines, position: { sung($0) }, fontSize: 104 * scale, accent: accent,
                          paused: paused, emojis: emojis)
        case .karaoke, .minimal:
            TimelineView(.periodic(from: .now, by: paused ? 3600 : 0.05)) { context in
                let frame = LyricsFrame.make(lines: lines, position: sung(context.date))
                if style == .karaoke {
                    KaraokeLyricsView(lines: lines, index: frame.index, litWords: frame.litWords,
                                      scale: scale, accent: accent, emojis: emojis)
                        .equatable()
                } else {
                    MinimalLyricsView(text: frame.current, index: frame.index, litWords: frame.litWords,
                                      scale: scale, accent: accent, emojis: emojis)
                        .equatable()
                }
            }
        }
    }
}

/// Karaoké : 5 lignes qui défilent, la ligne en cours se remplit mot par mot.
struct KaraokeLyricsView: View, Equatable {
    let lines: [LyricLine]
    let index: Int
    let litWords: Int
    let scale: CGFloat
    let accent: Color
    var emojis = true

    static func == (a: Self, b: Self) -> Bool {
        a.index == b.index && a.litWords == b.litWords && a.scale == b.scale && a.accent == b.accent
            && a.lines.count == b.lines.count && a.emojis == b.emojis
    }

    var body: some View {
        let lo = max(0, index - 2)
        let hi = min(lines.count - 1, max(index, 0) + 2)
        VStack(spacing: 22 * scale) {
            if lines.isEmpty || hi < lo {
                EmptyView()
            } else {
                ForEach(lo...hi, id: \.self) { i in
                    line(i)
                        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                removal: .move(edge: .top).combined(with: .opacity)))
                }
            }
        }
        .multilineTextAlignment(.center)
        .compositingGroup()
        .shadow(color: .black.opacity(0.45), radius: 12, y: 3)
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: index)
    }

    @ViewBuilder
    private func line(_ i: Int) -> some View {
        let text = lines[i].text.isEmpty ? "♪" : lines[i].text
        if i == index {
            litText(text, lit: litWords, on: accent, off: .white)
            .font(.system(size: 58 * scale, weight: .black).width(.condensed))
            .lineLimit(2)
            .minimumScaleFactor(0.5)
            .overlay(alignment: .trailing) {
                let picks = emojis ? EmojiWords.picks(text) : []
                if !picks.isEmpty {
                    HStack(spacing: 6 * scale) {
                        ForEach(picks, id: \.self) { pick in
                            EmojiBurst(emoji: pick.emoji, size: 50 * scale, active: litWords > pick.index)
                        }
                    }
                    .offset(x: (CGFloat(picks.count) * 56 + 10) * scale, y: -14 * scale)
                }
            }
        } else {
            Text(verbatim: text)
                .font(.system(size: 36 * scale, weight: .bold).width(.condensed))
                .foregroundStyle(.white.opacity(i < index ? 0.28 : 0.45))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}

/// Construit une ligne dont les premiers mots sont « allumés ».
func litText(_ text: String, lit: Int, on: Color, off: Color) -> Text {
    let words: [String] = text.split(separator: " ").map(String.init)
    var result = Text(verbatim: "")
    for (i, word) in words.enumerated() {
        let piece: String = i < words.count - 1 ? word + " " : word
        let color: Color = i < lit ? on : off
        result = result + Text(verbatim: piece).foregroundColor(color)
    }
    return result
}

/// Discret : une seule ligne, en bas de l'écran.
struct MinimalLyricsView: View, Equatable {
    let text: String
    let index: Int
    let litWords: Int
    let scale: CGFloat
    let accent: Color
    var emojis = true

    var body: some View {
        litText(text, lit: index < 0 ? Int.max : litWords, on: .white, off: Color.white.opacity(0.4))
        .font(.system(size: 34 * scale, weight: .bold).width(.condensed))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(.horizontal, 26 * scale)
        .padding(.vertical, 12 * scale)
        .background(Capsule().fill(Color.black.opacity(0.35)))
        .overlay(Capsule().strokeBorder(accent.opacity(0.5), lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            let picks = emojis && index >= 0 ? EmojiWords.picks(text) : []
            if !picks.isEmpty {
                HStack(spacing: 4 * scale) {
                    ForEach(picks, id: \.self) { pick in
                        EmojiBurst(emoji: pick.emoji, size: 34 * scale, active: litWords > pick.index)
                    }
                }
                .offset(x: (CGFloat(picks.count - 1) * 38 + 14) * scale, y: -22 * scale)
            }
        }
        .id(index)
        .transition(.opacity.combined(with: .offset(y: 10 * scale)))
        .animation(.easeOut(duration: 0.3), value: index)
        .shadow(color: .black.opacity(0.4), radius: 10, y: 3)
    }
}

// MARK: - Scène « horloge derrière l'artiste »

/// Façon écran verrouillé de l'iPhone : la pochette nette se fond dans sa version floutée,
/// l'artiste est placé sur un tiers de l'écran, et sa tête passe devant le bas de la grande horloge.
struct DepthStage: View {
    enum Side { case left, right }

    let sharp: CGImage
    let cutout: CGImage
    /// Cadre de l'artiste dans la pochette (0…1, origine en haut à gauche)
    let subject: CGRect
    var side: Side = .right
    var accent: Color = .white

    @State private var breathe = false

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height
            let l = Self.layout(W: W, H: H, subject: subject, side: side)

            ZStack(alignment: .topLeading) {
                // 1. la pochette nette, qui se fond dans le fond flou (comme une profondeur de champ)
                // Seulement autour de l'artiste : le texte, les cadres et les aplats d'une pochette
                // stylisée s'effacent dans le flou au lieu de faire un rectangle collé.
                Image(decorative: sharp, scale: 1)
                    .resizable()
                    .frame(width: l.size, height: l.size)
                    .mask(Self.feather)
                    .mask(RadialGradient(stops: [
                        .init(color: .white, location: 0), .init(color: .white, location: 0.45),
                        .init(color: .clear, location: 1),
                    ], center: UnitPoint(x: subject.midX, y: subject.midY),
                       startRadius: 0, endRadius: l.size * max(subject.width, subject.height) * 0.62))
                    .position(x: l.x + l.size / 2, y: l.y + l.size / 2)
                    .scaleEffect(breathe ? 1.025 : 1, anchor: UnitPoint(x: l.anchorX, y: 0.9))

                // 2. un léger voile pour que l'horloge blanche se lise sur une pochette claire
                LinearGradient(colors: [.black.opacity(0.28), .clear], startPoint: .top, endPoint: .center)

                // 3. la grande horloge
                ClockView(size: l.clock)
                    .fixedSize()
                    .position(x: l.clockX, y: l.clockY)

                // 4. l'artiste, à la même place, passe devant l'horloge
                Image(decorative: cutout, scale: 1)
                    .resizable()
                    .frame(width: l.size, height: l.size)
                    .mask(Self.cutoutFeather(subject))
                    .shadow(color: .black.opacity(0.35), radius: 24, y: 8)
                    .position(x: l.x + l.size / 2, y: l.y + l.size / 2)
                    .scaleEffect(breathe ? 1.025 : 1, anchor: UnitPoint(x: l.anchorX, y: 0.9))

                // 5. côté paroles : on assombrit pour qu'elles restent lisibles
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.45), location: 1),
                ], startPoint: side == .left ? UnitPoint(x: 0.42, y: 0.5) : UnitPoint(x: 0.58, y: 0.5),
                   endPoint: side == .left ? .trailing : .leading)
                LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: UnitPoint(x: 0.5, y: 0.7), endPoint: .bottom)
            }
            .frame(width: W, height: H)
            .clipped()
            .onAppear {
                withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { breathe = true }
            }
        }
        .allowsHitTesting(false)
    }

    /// Bords adoucis : la pochette nette disparaît dans le flou
    private static var feather: some View {
        LinearGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .white, location: 0.2),
            .init(color: .white, location: 0.8), .init(color: .clear, location: 1),
        ], startPoint: .leading, endPoint: .trailing)
        .mask(LinearGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .white, location: 0.14),
            .init(color: .white, location: 0.86), .init(color: .clear, location: 1),
        ], startPoint: .top, endPoint: .bottom))
    }

    /// Là où la pochette coupe l'artiste (cheveux tranchés en haut, épaule coupée sur le côté),
    /// la coupe se fond doucement au lieu de faire une ligne droite.
    private static func cutoutFeather(_ s: CGRect) -> some View {
        let left: CGFloat = s.minX < 0.03 ? 0.16 : 0.02
        let right: CGFloat = s.maxX > 0.97 ? 0.16 : 0.02
        let top: CGFloat = s.minY < 0.03 ? 0.12 : 0.0
        return LinearGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .white, location: left),
            .init(color: .white, location: 1 - right), .init(color: .clear, location: 1),
        ], startPoint: .leading, endPoint: .trailing)
        .mask(LinearGradient(stops: [
            .init(color: top > 0 ? .clear : .white, location: 0), .init(color: .white, location: max(0.001, top)),
            .init(color: .white, location: 0.86), .init(color: .clear, location: 1),
        ], startPoint: .top, endPoint: .bottom))
    }

    struct Layout {
        var size: CGFloat, x: CGFloat, y: CGFloat
        var clock: CGFloat, clockX: CGFloat, clockY: CGFloat
        var anchorX: CGFloat
    }

    /// Place l'artiste sur un tiers de l'écran et sa tête juste sous le haut de l'horloge.
    static func layout(W: CGFloat, H: CGFloat, subject s: CGRect, side: Side) -> Layout {
        let clock = min(0.24 * H, 0.28 * W)
        // taille selon le cadrage de la pochette : l'artiste occupe ~80 % de la hauteur
        // (un gros plan est réduit, un plan large est agrandi), sans prendre plus de la moitié de la largeur
        var size = 0.8 * H / max(0.25, s.height)
        size = min(size, 0.5 * W / max(0.2, s.width))
        size = min(max(size, 0.75 * H), 1.7 * H)
        let anchor: CGFloat = side == .left ? 0.3 : 0.7
        let x = anchor * W - s.midX * size
        // l'horloge en haut, la tête passe devant son tiers bas
        let clockY = 0.05 * H + clock * 0.55
        let headTarget = clockY + clock * 0.12
        var y = headTarget - s.minY * size
        // jamais de vide sous l'artiste : la pochette touche le bas de l'écran
        y = max(y, H - size)
        y = min(y, H * 0.35)
        let headTop = y + s.minY * size
        let finalClockY = min(clockY, headTop - clock * 0.05 + clock * 0.4)
        return Layout(size: size, x: x, y: y, clock: clock,
                      clockX: anchor * W, clockY: max(0.05 * H + clock * 0.5, finalClockY),
                      anchorX: s.midX)
    }
}

// MARK: - Voile du mode « horloge derrière l'artiste »

/// La pochette nette est souvent claire : un voile sombre garde les paroles et l'horloge lisibles.
struct DepthShade: View {
    var body: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: .black.opacity(0.30), location: 0),
                .init(color: .black.opacity(0.18), location: 0.35),
                .init(color: .black.opacity(0.30), location: 0.65),
                .init(color: .black.opacity(0.62), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [.clear, .black.opacity(0.35)], center: .center,
                           startRadius: 200, endRadius: 1100)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Emojis qui jaillissent avec les paroles

/// Un emoji qui surgit quand son mot est chanté, puis s'envole et disparaît.
struct EmojiBurst: View {
    let emoji: String
    let size: CGFloat
    let active: Bool

    /// 0 caché, 1 sorti, 2 envolé
    @State private var phase = 0

    var body: some View {
        Text(verbatim: emoji)
            .font(.system(size: size))
            .fixedSize()
            .scaleEffect(phase == 0 ? 0.2 : (phase == 1 ? 1.0 : 0.8))
            .rotationEffect(.degrees(phase == 0 ? -30 : (phase == 1 ? 10 : 22)))
            .offset(y: phase == 2 ? -size * 1.3 : 0)
            .opacity(phase == 1 ? 1 : 0)
            .shadow(color: .black.opacity(0.35), radius: size * 0.12, y: size * 0.05)
            .allowsHitTesting(false)
            .onAppear { if active { fire() } }
            .onChange(of: active) { _, on in if on { fire() } }
    }

    private func fire() {
        guard phase == 0 else { return }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.45)) { phase = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            withAnimation(.easeIn(duration: 0.9)) { phase = 2 }
        }
    }
}

// MARK: - Transition entre morceaux

/// Le nouveau titre s'affiche en grand quelques secondes quand le morceau change.
struct TrackIntro: View {
    let title: String
    let artist: String
    var scale: CGFloat = 1
    var accent: Color = .white

    var body: some View {
        VStack(spacing: 10 * scale) {
            Text(T("EN COURS"))
                .font(.system(size: 13 * scale, weight: .bold))
                .tracking(4 * scale)
                .foregroundStyle(accent)
            Text(verbatim: title)
                .font(.system(size: 96 * scale, weight: .black).width(.condensed))
                .lineLimit(2)
                .minimumScaleFactor(0.5)
            Text(verbatim: artist)
                .font(.system(size: 30 * scale, weight: .semibold))
                .opacity(0.8)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.5), radius: 16, y: 4)
    }
}
