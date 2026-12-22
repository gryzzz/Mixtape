import SwiftUI
import AppKit
import QuartzCore

// Les images de la scène « horloge derrière l'artiste ».
//
// Avant, SwiftUI appliquait les masques et l'ombre à trois images de 2000 px à CHAQUE image affichée
// (elles « respirent » sans arrêt) : c'est ce qui faisait ramer. Maintenant tout est cuit une seule fois,
// en arrière-plan, et Core Animation ne fait plus que déplacer des images finies.

/// Une image à cuire : pochette + masque + fondus + ombre. Longueurs en fraction du côté de la pochette.
struct StagePart: @unchecked Sendable, Equatable {
    let image: CGImage
    /// Masque (transparence) appliqué à l'image
    var halo: CGImage? = nil
    var edges = DepthStage.Edges()
    /// Voile noir posé sur l'image (0…1)
    var dim: CGFloat = 0
    /// Ombre noire à 35 % : flou et décalage vers le bas (0 = pas d'ombre)
    var shadow: CGFloat = 0
    var shadowY: CGFloat = 0
    /// Côté de l'image cuite, en pixels
    let pixels: Int

    static func == (a: StagePart, b: StagePart) -> Bool {
        a.image === b.image && a.halo === b.halo && a.edges == b.edges && a.dim == b.dim
            && a.shadow == b.shadow && a.shadowY == b.shadowY && a.pixels == b.pixels
    }
}

struct BakedPart: @unchecked Sendable {
    let image: CGImage
    /// Marge ajoutée de chaque côté pour l'ombre (fraction du côté de la pochette)
    let pad: CGFloat
}

enum StageBaker {
    private final class Cache: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [(StagePart, BakedPart)] = []

        func find(_ part: StagePart) -> BakedPart? {
            lock.lock(); defer { lock.unlock() }
            return items.last { $0.0 == part }?.1
        }

        func store(_ part: StagePart, _ baked: BakedPart) {
            lock.lock(); defer { lock.unlock() }
            items.append((part, baked))
            // la scène (3 images) et son aperçu dans les réglages (3 de plus)
            if items.count > 6 { items.removeFirst(items.count - 6) }
        }
    }

    private static let cache = Cache()

    /// Les images déjà cuites, ou nil s'il en manque une.
    static func cached(_ parts: [StagePart]) -> [BakedPart]? {
        var out: [BakedPart] = []
        for p in parts {
            guard let b = cache.find(p) else { return nil }
            out.append(b)
        }
        return out
    }

    /// Lent (une centaine de millisecondes) : jamais sur le fil principal.
    static func bake(_ parts: [StagePart]) -> [BakedPart] {
        parts.map { part in
            if let hit = cache.find(part) { return hit }
            let baked = autoreleasepool { render(part) } ?? BakedPart(image: part.image, pad: 0)
            cache.store(part, baked)
            return baked
        }
    }

    private static func canvas(_ side: Int, like image: CGImage) -> CGContext? {
        func make(_ space: CGColorSpace) -> CGContext? {
            CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }
        // mêmes couleurs que la pochette (P3 compris) quand c'est possible
        if let own = image.colorSpace, own.model == .rgb, let ctx = make(own) { return ctx }
        return make(CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB())
    }

    private static func render(_ part: StagePart) -> BakedPart? {
        let side = max(64, part.pixels)
        let rect = CGRect(x: 0, y: 0, width: side, height: side)
        guard let ctx = canvas(side, like: part.image) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(part.image, in: rect)
        if part.dim > 0 {
            ctx.setFillColor(red: 0, green: 0, blue: 0, alpha: part.dim)
            ctx.fill(rect)
        }
        // « destinationIn » : multiplie la transparence déjà là par celle qu'on dessine
        ctx.setBlendMode(.destinationIn)
        if let halo = part.halo { ctx.draw(halo, in: rect) }
        let e = part.edges
        let n = CGFloat(side)
        fade(ctx, e.left, e.right, from: .zero, to: CGPoint(x: n, y: 0))
        // Core Graphics : le haut de l'image est à y = n
        fade(ctx, e.top, e.bottom, from: CGPoint(x: 0, y: n), to: .zero)
        guard let flat = ctx.makeImage() else { return nil }
        guard part.shadow > 0 else { return BakedPart(image: flat, pad: 0) }

        let pad = Int(((part.shadow * 3 + abs(part.shadowY)) * n).rounded(.up))
        guard let out = canvas(side + 2 * pad, like: part.image) else { return BakedPart(image: flat, pad: 0) }
        let black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.35)
        // le flou de Core Graphics vaut deux fois le rayon de SwiftUI
        out.setShadow(offset: CGSize(width: 0, height: -part.shadowY * n), blur: part.shadow * n * 2, color: black)
        out.draw(flat, in: CGRect(x: pad, y: pad, width: side, height: side))
        guard let image = out.makeImage() else { return BakedPart(image: flat, pad: 0) }
        return BakedPart(image: image, pad: CGFloat(pad) / n)
    }

    /// Fondu de `a` au début et de `b` à la fin (fractions de la longueur).
    private static func fade(_ ctx: CGContext, _ a: CGFloat, _ b: CGFloat, from: CGPoint, to: CGPoint) {
        guard a > 0 || b > 0 else { return }
        func white(_ alpha: CGFloat) -> CGColor { CGColor(srgbRed: 1, green: 1, blue: 1, alpha: alpha) }
        let colors: [CGColor] = [white(a > 0 ? 0 : 1), white(1), white(1), white(b > 0 ? 0 : 1)]
        let stops: [CGFloat] = [0, max(0.0001, a), min(0.9999, 1 - b), 1]
        guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                        colors: colors as CFArray, locations: stops) else { return }
        ctx.drawLinearGradient(gradient, start: from, end: to,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

/// Ce qu'affiche une `StageLayersView`.
struct StageContent: Equatable {
    var parts: [StagePart]
    var opacities: [Float]
    /// Place de la pochette dans la vue (origine en haut à gauche)
    var frame: CGRect
    /// Point fixe de la respiration : horizontalement (0…1), toujours sur le bas de la vue
    var anchorX: CGFloat
}

/// Des images finies, à la même place, qui « respirent » (1 → 1,02) sans rien coûter au processeur.
struct StageLayers: NSViewRepresentable {
    let content: StageContent

    func makeNSView(context: Context) -> StageLayersView {
        let view = StageLayersView(frame: .zero)
        view.set(content)
        return view
    }

    func updateNSView(_ view: StageLayersView, context: Context) {
        view.set(content)
    }
}

final class StageLayersView: NSView {
    private let breath = CALayer()
    private var images: [CALayer] = []
    private var wanted: StageContent?
    /// Ce qui est vraiment à l'écran : l'image et sa place changent toujours ensemble
    private var shown: (content: StageContent, baked: [BakedPart])?
    private var job: Task<Void, Never>?

    /// Même instant de départ pour toutes les vues : la pochette et l'artiste bougent ensemble.
    private static let epoch: CFTimeInterval = 1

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
        root.masksToBounds = true
        layer = root
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        root.addSublayer(breath)

        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 1.0
        scale.toValue = 1.02
        scale.duration = 9
        scale.autoreverses = true
        scale.repeatCount = .infinity
        scale.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scale.beginTime = Self.epoch
        scale.isRemovedOnCompletion = false
        breath.add(scale, forKey: "breathe")
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        place()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        place()
    }

    func set(_ content: StageContent) {
        guard content != wanted else { return }
        wanted = content
        job?.cancel()
        if let ready = StageBaker.cached(content.parts) {
            show(content, ready)
            return
        }
        // pendant la cuisson, l'ancienne image reste affichée
        let parts = content.parts
        job = Task { @MainActor [weak self] in
            let baked = await Task.detached(priority: .userInitiated) { StageBaker.bake(parts) }.value
            guard let self, !Task.isCancelled, self.wanted == content else { return }
            self.show(content, baked)
        }
    }

    private func show(_ content: StageContent, _ baked: [BakedPart]) {
        shown = (content, baked)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        while images.count < baked.count {
            let l = CALayer()
            l.contentsGravity = .resize
            l.minificationFilter = .linear
            l.magnificationFilter = .linear
            breath.addSublayer(l)
            images.append(l)
        }
        while images.count > baked.count { images.removeLast().removeFromSuperlayer() }
        for (i, b) in baked.enumerated() {
            images[i].contents = b.image
            images[i].opacity = i < content.opacities.count ? content.opacities[i] : 1
        }
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 0.3
        breath.add(fade, forKey: "fade")
        CATransaction.commit()
        place()
    }

    private func place() {
        guard let shown, bounds.width > 0, bounds.height > 0 else { return }
        let w = bounds.width, h = bounds.height
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Core Animation : origine en bas à gauche
        breath.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        breath.anchorPoint = CGPoint(x: shown.content.anchorX, y: 0)
        breath.position = CGPoint(x: shown.content.anchorX * w, y: 0)
        let f = shown.content.frame
        for (i, b) in shown.baked.enumerated() where i < images.count {
            let pad = b.pad * f.width
            images[i].frame = CGRect(x: f.minX, y: h - f.maxY, width: f.width, height: f.height)
                .insetBy(dx: -pad, dy: -pad)
        }
        CATransaction.commit()
    }
}
