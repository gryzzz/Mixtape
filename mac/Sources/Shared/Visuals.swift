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
        view.showsCard = image != nil
        driver?.cover = view
        return view
    }

    func updateNSView(_ view: FloatingCoverView, context: Context) {
        view.set(image: image)
        view.showsCard = image != nil
        driver?.cover = view
    }
}

final class FloatingCoverView: NSView {
    private let bounce = CALayer()
    private let tilt = CALayer()
    private let card = CALayer()
    private var currentImage: CGImage?
    private var lastSize: CGSize = .zero

    /// Sans pochette, rien : ni cadre ni ombre (sinon un cadre vide se posait sur l'artiste).
    var showsCard = true {
        didSet { if showsCard != oldValue { bounce.isHidden = !showsCard } }
    }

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
        guard showsCard || beat == 0 else { return }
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
        top.anchorPoint = CGPoint(x: 0.5, y: 1)
        bottom.anchorPoint = CGPoint(x: 0.5, y: 0)
        left.anchorPoint = CGPoint(x: 0, y: 0.5)
        right.anchorPoint = CGPoint(x: 1, y: 0.5)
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
        applyScale()
        CATransaction.commit()
    }

    /// Épaisseur au rythme : la carte graphique étire les bandes, rien n'est redessiné.
    private func applyScale() {
        let across = CATransform3DMakeScale(1, currentScale, 1)
        let along = CATransform3DMakeScale(currentScale, 1, 1)
        top.transform = across
        bottom.transform = across
        left.transform = along
        right.transform = along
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
        let w = bounds.width, h = bounds.height, t = thickness
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        container.frame = bounds
        // bounds + position (jamais frame) : les bandes ont une transformation, accrochée à leur bord
        let flat = CGRect(x: 0, y: 0, width: w, height: t), tall = CGRect(x: 0, y: 0, width: t, height: h)
        top.bounds = flat; top.position = CGPoint(x: w / 2, y: h)
        bottom.bounds = flat; bottom.position = CGPoint(x: w / 2, y: 0)
        left.bounds = tall; left.position = CGPoint(x: 0, y: h / 2)
        right.bounds = tall; right.position = CGPoint(x: w, y: h / 2)
        applyScale()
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

extension View {
    /// Dessine la vue une seule fois, ombres et flous compris, dans une image. Sinon la carte graphique
    /// recalcule le flou à chaque image, car le fond bouge en permanence derrière.
    /// `margin` : place laissée autour pour ce qui dépasse (environ 3 fois le flou).
    func flattened(margin: CGFloat) -> some View {
        padding(margin).drawingGroup().padding(-margin)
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
            .flattened(margin: 56)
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
            let lit = data.index < 0 ? 1 : data.litWords
            ZStack {
                // L'ombre de chaque mot est dessinée une seule fois, sous tous les mots.
                // (Une ombre sur tout le bloc était recalculée à chaque image des ressorts.)
                WordStack(text: data.current, litWords: lit, fontSize: fontSize, accent: accent, shadowOnly: true)
                WordStack(text: data.current, litWords: lit, fontSize: fontSize, accent: accent,
                          emojis: emojis && data.index >= 0 ? EmojiWords.picks(data.current) : [])
            }
            .id(data.index)
            .transition(.asymmetric(
                insertion: .opacity,
                removal: .opacity.animation(.easeOut(duration: 0.08))
            ))

            Text(verbatim: data.next.isEmpty ? " " : data.next)
                .font(.system(size: fontSize * 0.24, weight: .bold).width(.condensed))
                .foregroundStyle(.white.opacity(0.38))
                .lineLimit(1)
                .shadow(color: .black.opacity(0.45), radius: 14, y: 4)
                .flattened(margin: 46)
                .id("next-\(data.index)")
                .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(.easeOut(duration: 0.08))))
        }
        .multilineTextAlignment(.center)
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
    /// Dessine seulement l'ombre des mots (couche posée sous les vrais mots)
    var shadowOnly = false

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
                // La rangée complète, invisible, garde la hauteur et la largeur : le bloc ne saute pas.
                // Par-dessus, seuls les mots déjà chantés, centrés : pas de trou à droite des mots
                // qui n'ont pas encore été chantés.
                ZStack {
                    HStack(spacing: fontSize * 0.2) {
                        ForEach(rows[r], id: \.index) { item in word(item.word) }
                    }
                    .hidden()
                    HStack(spacing: fontSize * 0.2) {
                        ForEach(rows[r].filter { $0.index < litWords }, id: \.index) { item in
                            litWord(item)
                                .transition(.asymmetric(
                                    insertion: .scale(scale: 0.55, anchor: .bottom).combined(with: .opacity),
                                    removal: .opacity))
                        }
                    }
                    .animation(.spring(response: 0.22, dampingFraction: 0.62), value: litWords)
                }
            }
        }
    }

    @ViewBuilder
    private func litWord(_ item: WordItem) -> some View {
        if shadowOnly {
            word(item.word)
                .foregroundStyle(Color.black.opacity(0.45))
                .blur(radius: 14)
                .offset(y: 4)
                .flattened(margin: 46)
        } else {
            let active = item.index == litWords - 1
            word(item.word)
                .foregroundStyle(active ? accent : Color.white)
                .animation(.easeOut(duration: 0.25), value: active)
                .overlay(alignment: .topTrailing) {
                    if let emoji = emojis.first(where: { $0.index == item.index }) {
                        EmojiBurst(emoji: emoji.emoji, size: fontSize * 0.8, active: true)
                            .offset(x: fontSize * 0.46, y: -fontSize * 0.36)
                    }
                }
        }
    }

    private func word(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: fontSize, weight: .black).width(.condensed))
            .lineLimit(1)
            .minimumScaleFactor(0.4)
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
    // Valeurs enregistrées dans les réglages : ne pas renommer les anciennes
    case giant, karaoke, minimal, wave, typewriter, rap

    var title: String {
        switch self {
        case .giant: return T("Mots géants")
        case .karaoke: return T("Karaoké")
        case .minimal: return T("Discret")
        case .wave: return T("Vague")
        case .typewriter: return T("Machine à écrire")
        case .rap: return T("Clip de rap")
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
        default:
            TimelineView(.periodic(from: .now, by: paused ? 3600 : 0.05)) { context in
                let now = sung(context.date)
                let frame = LyricsFrame.make(lines: lines, position: now)
                switch style {
                case .karaoke:
                    KaraokeLyricsView(lines: lines, index: frame.index, litWords: frame.litWords,
                                      scale: scale, accent: accent, emojis: emojis)
                        .equatable()
                case .wave:
                    WaveLyricsView(text: frame.current, index: frame.index, litWords: frame.litWords,
                                   scale: scale, accent: accent, emojis: emojis, paused: paused)
                        .equatable()
                case .typewriter:
                    let line = frame.index >= 0 && frame.index < lines.count ? lines[frame.index] : nil
                    let next = frame.index + 1 < lines.count ? lines[frame.index + 1].time : nil
                    TypewriterLyricsView(
                        text: line.map(Typewriter.text) ?? frame.current, index: frame.index,
                        typed: line.map { Typewriter.characters($0, next: next, position: now) } ?? Int.max,
                        litWords: frame.litWords,
                        // le curseur clignote deux fois par seconde (fixe en mode économie)
                        cursorOn: paused || Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0,
                        scale: scale, accent: accent, emojis: emojis)
                        .equatable()
                case .rap:
                    RapLyricsView(text: frame.current, index: frame.index, litWords: frame.litWords,
                                  scale: scale, accent: accent, emojis: emojis)
                        .equatable()
                default:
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
            // compare les lignes elles-mêmes (rapide : même tableau d'un tic à l'autre) : deux morceaux
            // avec autant de lignes ne doivent pas garder l'ancien texte affiché
            && a.lines == b.lines && a.emojis == b.emojis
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
        // l'ancienne ligne part tout de suite : les deux ne se mélangent pas
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10 * scale)), removal: .opacity.animation(.easeOut(duration: 0.08))))
        .animation(.easeOut(duration: 0.3), value: index)
        .shadow(color: .black.opacity(0.4), radius: 10, y: 3)
    }
}

// MARK: - Vague : les mots ondulent doucement

/// Toute la ligne est affichée ; chaque mot monte et descend avec un léger décalage,
/// le mot chanté passe en couleur d'accent. Le mouvement est une animation en boucle
/// (Core Animation) : pas de redessin à chaque image.
struct WaveLyricsView: View, Equatable {
    let text: String
    let index: Int
    let litWords: Int
    let scale: CGFloat
    let accent: Color
    var emojis = true
    var paused = false

    /// Rangées d'environ 24 lettres (5 mots au plus).
    private var rows: [[WordItem]] {
        var rows: [[WordItem]] = []
        var current: [WordItem] = []
        var length = 0
        for (i, word) in text.split(separator: " ").map(String.init).enumerated() {
            if !current.isEmpty && (length + word.count > 24 || current.count >= 5) {
                rows.append(current); current = []; length = 0
            }
            current.append(WordItem(index: i, word: word))
            length += word.count + 1
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }

    var body: some View {
        let rows = self.rows
        let size = 66 * scale
        let picks = emojis && index >= 0 ? EmojiWords.picks(text) : []
        VStack(spacing: 6 * scale) {
            ForEach(0..<rows.count, id: \.self) { r in
                HStack(spacing: size * 0.24) {
                    ForEach(rows[r], id: \.index) { item in
                        let sung = index < 0 || item.index < litWords
                        let active = index >= 0 && item.index == litWords - 1
                        WaveWord(word: item.word, delay: Double(item.index) * 0.16,
                                 amplitude: size * 0.11, still: paused)
                            .font(.system(size: size, weight: .black).width(.condensed))
                            .foregroundStyle(active ? accent : Color.white.opacity(sung ? 1 : 0.42))
                            .scaleEffect(active ? 1.12 : 1, anchor: .bottom)
                            .animation(.easeOut(duration: 0.25), value: active)
                            .overlay(alignment: .topTrailing) {
                                if let pick = picks.first(where: { $0.index == item.index }) {
                                    EmojiBurst(emoji: pick.emoji, size: size * 0.7, active: litWords > pick.index)
                                        .offset(x: size * 0.42, y: -size * 0.42)
                                }
                            }
                    }
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .multilineTextAlignment(.center)
        .compositingGroup()
        .shadow(color: .black.opacity(0.45), radius: 12, y: 3)
        .id(index)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 24 * scale)),
                                removal: .opacity.combined(with: .offset(y: -24 * scale))))
        .animation(.easeInOut(duration: 0.35), value: index)
    }
}

/// Un mot qui ondule (monte puis descend, en boucle).
private struct WaveWord: View {
    let word: String
    let delay: Double
    let amplitude: CGFloat
    var still = false
    @State private var up = false

    var body: some View {
        Text(verbatim: word)
            .offset(y: up ? -amplitude : amplitude * 0.6)
            .onAppear {
                guard !still else { return }
                withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: true).delay(delay)) { up = true }
            }
    }
}

// MARK: - Machine à écrire : la ligne s'écrit lettre par lettre

/// Les lettres arrivent au rythme du chant (voir `Typewriter.characters`), un curseur clignote
/// au bout. Le reste de la ligne est déjà là, transparent : le bloc ne bouge pas pendant la frappe.
struct TypewriterLyricsView: View, Equatable {
    let text: String
    let index: Int
    let typed: Int
    let litWords: Int
    let cursorOn: Bool
    let scale: CGFloat
    let accent: Color
    var emojis = true

    /// La ligne en 4 morceaux : mots finis (blanc), mot en cours (accent), curseur, reste invisible.
    private var typedText: Text {
        let chars = Array(text)
        let n = max(0, min(typed, chars.count))
        let shown = String(chars[..<n])
        let rest = String(chars[n...])
        let cut: String.Index = shown.lastIndex(of: " ").map { shown.index(after: $0) } ?? shown.startIndex
        let done = Text(verbatim: String(shown[..<cut])).foregroundColor(.white)
        let typingColor: Color = n >= chars.count ? .white : accent
        let typing = Text(verbatim: String(shown[cut...])).foregroundColor(typingColor)
        let cursor = Text(verbatim: "▏").foregroundColor(cursorOn ? accent : .clear)
        let hidden = Text(verbatim: rest).foregroundColor(.clear)
        let head: Text = done + typing
        let tail: Text = cursor + hidden
        return head + tail
    }

    var body: some View {
        let picks: [EmojiPick] = emojis && index >= 0 ? EmojiWords.picks(text) : []

        typedText
            .font(.system(size: 56 * scale, weight: .bold, design: .monospaced))
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.45)
            .overlay(alignment: .topTrailing) {
                if !picks.isEmpty {
                    HStack(spacing: 6 * scale) {
                        ForEach(picks, id: \.self) { pick in
                            EmojiBurst(emoji: pick.emoji, size: 46 * scale, active: litWords > pick.index)
                        }
                    }
                    .offset(x: (CGFloat(picks.count) * 52 + 6) * scale, y: -30 * scale)
                }
            }
            .padding(.horizontal, 28 * scale)
            .padding(.vertical, 16 * scale)
            .background(RoundedRectangle(cornerRadius: 14 * scale).fill(Color.black.opacity(0.28)))
            .shadow(color: .black.opacity(0.4), radius: 10, y: 3)
            .id(index)
            .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(.easeOut(duration: 0.08))))
            .animation(.easeOut(duration: 0.25), value: index)
    }
}

// MARK: - Clip de rap : gros mots en capitales, un par un, avec un impact

/// Façon sous-titres de clip / TikTok : 3 mots au plus à l'écran (voir `RapChunk`), en capitales,
/// inclinés, blanc et couleur d'accent en alternance ; chaque mot arrive avec un petit choc.
struct RapLyricsView: View, Equatable {
    let text: String
    let index: Int
    let litWords: Int
    let scale: CGFloat
    let accent: Color
    var emojis = true

    var body: some View {
        let words = text.split(separator: " ").map(String.init)
        let chunk = index < 0 ? 0..<words.count : RapChunk.range(words: words, lit: litWords)
        let key = "\(index)-\(chunk.lowerBound)"
        // inclinaison qui change d'un paquet à l'autre
        let tilt: Double = (max(index, 0) + chunk.lowerBound) % 2 == 0 ? -6 : 4
        let picks = emojis && index >= 0 ? EmojiWords.picks(text) : []
        let size = 118 * scale

        VStack(spacing: -size * 0.16) {
            ForEach(Array(chunk), id: \.self) { i in
                RapWord(word: words[i].uppercased(with: L10n.locale),
                        color: i % 2 == 0 ? .white : accent, size: size)
                    .overlay(alignment: .topTrailing) {
                        if let pick = picks.first(where: { $0.index == i }) {
                            EmojiBurst(emoji: pick.emoji, size: size * 0.6, active: true)
                                .offset(x: size * 0.4, y: -size * 0.2)
                        }
                    }
            }
        }
        .rotationEffect(.degrees(tilt))
        .compositingGroup()
        // ombre dure décalée + ombre douce, comme un sous-titre de clip
        .shadow(color: .black.opacity(0.75), radius: 0, x: 4 * scale, y: 6 * scale)
        .shadow(color: .black.opacity(0.35), radius: 16, y: 4)
        .id(key)
        .transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.08))))
        .animation(.easeOut(duration: 0.12), value: key)
    }
}

/// Un mot qui arrive avec un impact : grossi puis remis à sa taille, avec une petite secousse.
private struct RapWord: View {
    let word: String
    let color: Color
    let size: CGFloat
    @State private var hit: CGFloat = 0

    var body: some View {
        Text(verbatim: word)
            .font(.system(size: size, weight: .black).width(.condensed))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.35)
            .modifier(ImpactEffect(progress: hit, shake: size * 0.05))
            .onAppear { withAnimation(.easeOut(duration: 0.3)) { hit = 1 } }
    }
}

/// Échelle 1,45 → 1 et secousse horizontale qui s'amortit, sur une seule valeur animée.
private struct ImpactEffect: GeometryEffect {
    var progress: CGFloat
    var shake: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let rest = 1 - min(1, max(0, progress))
        let s = 1 + 0.45 * rest
        let dx = sin(progress * .pi * 6) * shake * rest
        let t = CGAffineTransform(translationX: size.width / 2 + dx, y: size.height / 2)
            .scaledBy(x: s, y: s)
            .translatedBy(x: -size.width / 2, y: -size.height / 2)
        return ProjectionTransform(t)
    }
}

// MARK: - Scène « horloge derrière l'artiste »

/// Façon écran verrouillé de l'iPhone : l'artiste net devant la grande horloge,
/// la pochette floue autour (profondeur de champ), et sa tête cache seulement le bas des chiffres.
///
/// Couches, du fond vers l'avant :
/// 1. la pochette floue, au même endroit que la nette, bords largement fondus
///    (aucun rectangle visible, le texte et les aplats deviennent des taches de couleur)
/// 2. la pochette nette, seulement dans le halo autour de l'artiste (`DepthAnalysis.halo`)
/// 3. un voile sombre derrière l'horloge si la pochette est claire à cet endroit
/// 4. l'horloge
/// 5. l'artiste détouré et nettoyé, avec une ombre, qui passe devant l'horloge
/// 6. côté paroles et bas de l'écran assombris (plus fort sur une pochette claire)
struct DepthStage: View {
    enum Side { case left, right }

    let sharp: CGImage
    let blurred: CGImage?
    let depth: DepthAnalysis
    /// Côté de l'artiste (les paroles vont de l'autre côté)
    var side: Side = .right
    var accent: Color = .white

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height
            let l = Self.layout(W: W, H: H, depth: depth, side: side)
            let place = CGRect(x: l.x, y: l.y, width: l.size, height: l.size)
            // l'artiste « respire » doucement, ancré sous lui : sa tête bouge un peu devant l'horloge
            let anchorX = (l.x + l.focusX * l.size) / max(1, W)
            // images cuites à la taille affichée (Retina), jamais plus grandes que la pochette
            let pixels = min(sharp.width, Int((l.size * 2).rounded(.up)))

            ZStack(alignment: .topLeading) {
                // 1. pochette floue alignée ; 2. pochette nette, seulement autour de l'artiste
                StageLayers(content: Self.back(sharp: sharp, blurred: blurred, depth: depth, layout: l,
                                               pixels: pixels, frame: place, anchorX: anchorX))
                    .frame(width: W, height: H)

                // 3. voile derrière l'horloge
                if l.veil > 0 {
                    Ellipse()
                        .fill(Color.black.opacity(l.veil))
                        .frame(width: l.clockWidth * 1.5, height: l.clock * 1.4)
                        .blur(radius: l.clock * 0.3)
                        .flattened(margin: l.clock)
                        .position(x: l.clockX, y: l.clockTop + l.clock * 0.6)
                }

                // 4. la grande horloge
                ClockView(size: l.clock)
                    .fixedSize()
                    .position(x: l.clockX, y: l.clockTop + l.clock * 0.62)

                // 5. l'artiste, à la même place, passe devant l'horloge
                StageLayers(content: Self.front(depth: depth, layout: l, pixels: pixels,
                                                frame: place, anchorX: anchorX))
                    .frame(width: W, height: H)

                // 6. côté paroles et bas assombris
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(l.shade), location: 1),
                ], startPoint: side == .left ? UnitPoint(x: 0.42, y: 0.5) : UnitPoint(x: 0.58, y: 0.5),
                   endPoint: side == .left ? .trailing : .leading)
                LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: UnitPoint(x: 0.5, y: 0.7), endPoint: .bottom)
            }
            .frame(width: W, height: H)
            .clipped()
        }
        .allowsHitTesting(false)
    }

    /// Derrière l'horloge : la pochette floue, puis la nette autour de l'artiste
    private static func back(sharp: CGImage, blurred: CGImage?, depth: DepthAnalysis, layout l: Layout,
                             pixels: Int, frame: CGRect, anchorX: CGFloat) -> StageContent {
        var parts: [StagePart] = []
        var opacities: [Float] = []
        if let blurred {
            parts.append(StagePart(image: blurred, edges: l.softEdges, dim: l.dim, pixels: min(pixels, 960)))
            opacities.append(0.95)
        }
        parts.append(StagePart(image: sharp, halo: depth.halo, edges: l.cutEdges, pixels: pixels))
        opacities.append(1)
        return StageContent(parts: parts, opacities: opacities, frame: frame, anchorX: anchorX)
    }

    /// Devant l'horloge : l'artiste et son ombre
    private static func front(depth: DepthAnalysis, layout l: Layout, pixels: Int,
                              frame: CGRect, anchorX: CGFloat) -> StageContent {
        let part = StagePart(image: depth.cutout, edges: l.cutEdges,
                             shadow: max(8, l.clock * 0.12) / max(1, l.size),
                             shadowY: l.clock * 0.04 / max(1, l.size),
                             pixels: pixels)
        return StageContent(parts: [part], opacities: [1], frame: frame, anchorX: anchorX)
    }

    /// Fondus sur les bords de la pochette (en fraction de sa taille, 0 = bord net)
    struct Edges: Equatable {
        var top: CGFloat = 0, left: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0
    }

    struct Layout {
        /// Côté et position de la pochette à l'écran
        var size: CGFloat, x: CGFloat, y: CGFloat
        /// Taille de l'horloge (taille de police), son centre horizontal, le haut de la vue, sa largeur estimée
        var clock: CGFloat, clockX: CGFloat, clockTop: CGFloat, clockWidth: CGFloat
        /// Centre de la tête dans la pochette (0…1), pour l'ancrage de la respiration
        var focusX: CGFloat
        /// Fondus de l'artiste et de la pochette nette (coupes de la pochette visibles à l'écran)
        var cutEdges: Edges
        /// Fondus larges de la pochette floue
        var softEdges: Edges
        /// Voile derrière l'horloge, assombrissement de la pochette floue, ombre côté paroles
        var veil: CGFloat, dim: CGFloat, shade: CGFloat
    }

    /// Placement de la scène — fonction pure, aussi reprise par la version Windows.
    ///
    /// Tout est calculé comme si l'artiste allait à DROITE ; pour la gauche, on retourne la géométrie
    /// de la pochette (u → 1 − u), on calcule, puis on retourne le résultat (seules les positions,
    /// jamais l'image). Unités : W, H = taille de la scène ; mesures de pochette en 0…1.
    ///
    /// 1. Horloge : taille c = min(0,24 H ; 0,28 W), largeur ≈ 2,2 c. Dans sa vue, les chiffres
    ///    vont de 0,30 c à 1,00 c sous le haut (hauteur 0,70 c). Haut par défaut : 0,045 H.
    /// 2. Ligne visée T : le haut de la tête doit cacher le bas des chiffres (≈ 38 %) :
    ///    T = haut + 0,30 c + 0,62 × 0,70 c.
    /// 3. Tête coupée par le haut de la pochette : fondu du haut de 13 % de la pochette, et la coupe
    ///    est descendue de 0,35 × ce fondu (lift) pour que les cheveux se fondent sur le bas des chiffres.
    /// 4. Taille « selon la pochette » : le bas de la pochette touche le bas de l'écran
    ///    → S = (H − T) / (1 − headTop + lift). Bornes : S ≥ 0,6 H ; S ≤ 1,8 H ; visage ≤ 0,40 H ;
    ///    si l'artiste ne touche aucun côté, largeur de l'artiste ≤ 0,56 W.
    /// 5. Vertical : y = T − (headTop − lift) × S. Si l'artiste touche le bas de la pochette et qu'il
    ///    resterait un vide dessous, la pochette redescend (y = H − S). S'il ne le touche pas
    ///    (plan en pied), ses pieds restent au-dessus de H − 0,02 H.
    ///    Si la tête a dû descendre, l'horloge la suit (haut ≤ 0,16 H).
    /// 6. Horizontal : centre de la tête vers 0,70 W ; l'artiste ne déborde pas sur les paroles
    ///    (bord gauche ≥ 0,46 W, sauf s'il est coupé à gauche) ; coupé à droite : la coupe sort de
    ///    l'écran si possible ; visage entièrement visible ; centre entre 0,55 W et 0,80 W.
    ///    L'horloge est centrée sur la tête, sans sortir de la moitié droite.
    /// 7. Sécurité : si l'artiste (bras levés, chapeau…) cache plus de 30 % des chiffres,
    ///    l'horloge remonte (jusqu'à 0,03 H), puis la pochette descend, par pas de 0,02 H.
    /// 8. Fondus : un bord où la pochette coupe l'artiste est fondu (haut 13 %, côtés 16 %,
    ///    bas 12 %) seulement si la coupe se voit à l'écran. La pochette floue a des fondus de 22 %.
    /// 9. Lisibilité : voile derrière l'horloge = (luminosité sous les chiffres − 0,35) × 1,1, max 0,5 ;
    ///    pochette floue assombrie de (luminosité moyenne − 0,5) × 0,7, max 0,3 ;
    ///    ombre côté paroles de 0,45 à 0,75 selon la luminosité moyenne.
    static func layout(W: CGFloat, H: CGFloat, depth d: DepthAnalysis, side: Side) -> Layout {
        let mirror = side == .left
        // géométrie de la pochette vue « artiste à droite »
        let sx0 = mirror ? 1 - d.subject.maxX : d.subject.minX
        let sx1 = mirror ? 1 - d.subject.minX : d.subject.maxX
        let sy1 = d.subject.maxY
        let fx = mirror ? 1 - d.focusX : d.focusX
        let tL = mirror ? d.touchesRight : d.touchesLeft
        let tR = mirror ? d.touchesLeft : d.touchesRight
        func covers(_ u: CGFloat, _ v: CGFloat) -> Bool { d.covers(u: mirror ? 1 - u : u, v: v) }
        func lum(_ u: CGFloat, _ v: CGFloat) -> CGFloat? { d.luminance(u: mirror ? 1 - u : u, v: v) }
        func clamp(_ v: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { max(a, min(b, v)) }

        // 1-2. horloge et ligne visée
        let c = min(0.24 * H, 0.28 * W)
        let clockW = 2.2 * c
        let top0 = 0.045 * H
        let T = top0 + 0.30 * c + 0.62 * 0.70 * c

        // 3. tête coupée
        let fadeTop: CGFloat = d.touchesTop ? 0.13 : 0
        let lift: CGFloat = d.headCut ? 0.35 * fadeTop : 0
        let ht = d.headTop

        // 4. taille
        var hi = 1.8 * H
        if d.faceHeight > 0 { hi = min(hi, 0.40 * H / d.faceHeight) }
        if !(tL || tR) { hi = min(hi, 0.56 * W / max(0.05, sx1 - sx0)) }
        let S = clamp((H - T) / max(0.2, 1 - ht + lift), 0.6 * H, max(0.6 * H, hi))

        // 5. vertical
        var y = T - (ht - lift) * S
        if d.touchesBottom && y + S < H { y = H - S }
        if !d.touchesBottom && y + sy1 * S > H - 0.02 * H { y = H - 0.02 * H - sy1 * S }
        let headScreen = y + (ht - lift) * S
        var top = clamp(top0 + headScreen - T, top0, 0.16 * H)

        // 6. horizontal
        let lo = tL ? 0 : 0.46 * W + (fx - sx0) * S
        var want = 0.70 * W
        if tR { want = max(want, W - (sx1 - fx) * S) }
        var faceX = max(want, lo)
        faceX = min(faceX, W - 0.5 * d.headWidth * S - 0.03 * W, 0.80 * W)
        faceX = max(faceX, 0.55 * W)
        let x = faceX - fx * S
        let clockX = clamp(faceX, 0.5 * W + 0.5 * clockW, W - 0.5 * clockW - 0.03 * W)

        // 7. l'horloge ne doit pas être trop cachée
        func hidden() -> CGFloat {
            var hid = 0, total = 0
            for i in 0..<8 {
                for j in 0..<4 {
                    let px = clockX - clockW * 0.45 + clockW * 0.9 * (CGFloat(i) + 0.5) / 8
                    let py = top + 0.30 * c + 0.70 * c * (CGFloat(j) + 0.5) / 4
                    total += 1
                    if covers((px - x) / S, (py - y) / S) { hid += 1 }
                }
            }
            return CGFloat(hid) / CGFloat(total)
        }
        for _ in 0..<12 where hidden() > 0.3 {
            if top > 0.03 * H { top -= 0.02 * H } else { y += 0.02 * H }
        }

        // 8. fondus
        var cut = Edges()
        cut.top = d.touchesTop && y > -0.02 * H ? fadeTop : 0
        cut.left = tL && x > -0.02 * W ? 0.16 : 0
        cut.right = tR && x + S < W + 0.02 * W ? 0.16 : 0
        cut.bottom = d.touchesBottom && y + S >= H - 2 ? 0 : 0.12
        var soft = Edges(top: 0.22, left: 0.22, right: 0.22, bottom: y + S >= H - 2 ? 0 : 0.22)

        // 9. lisibilité
        var sum: CGFloat = 0
        for i in 0..<6 {
            for j in 0..<3 {
                let px = clockX - clockW / 2 + clockW * (CGFloat(i) + 0.5) / 6
                let py = top + 0.30 * c + 0.70 * c * (CGFloat(j) + 0.5) / 3
                sum += lum((px - x) / S, (py - y) / S) ?? d.meanLum * 0.7
            }
        }
        let veil = clamp((sum / 18 - 0.35) * 1.1, 0, 0.5)
        let dim = clamp((d.meanLum - 0.5) * 0.7, 0, 0.3)
        let shade = 0.45 + clamp((d.meanLum - 0.45) / 0.4, 0, 1) * 0.3

        // retour à gauche si besoin
        var finalX = x, finalClockX = clockX
        if mirror {
            finalX = W - x - S
            finalClockX = W - clockX
            (cut.left, cut.right) = (cut.right, cut.left)
            (soft.left, soft.right) = (soft.right, soft.left)
        }
        return Layout(size: S, x: finalX, y: y, clock: c, clockX: finalClockX, clockTop: top, clockWidth: clockW,
                      focusX: d.focusX, cutEdges: cut, softEdges: soft, veil: veil, dim: dim, shade: shade)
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
