import Foundation
import AppKit
import CoreImage
import ImageIO
import Vision

// Code commun à l'app (fond d'écran) et à l'économiseur d'écran.

struct LyricLine: Identifiable, Equatable, Codable {
    let id: Int
    let time: Double
    let text: String
    /// Heure de chaque mot, quand les paroles la donnent (format LRC « enrichi » : <mm:ss.xx>)
    var wordTimes: [Double]? = nil
}

/// Durée relative d'un mot chanté : à peu près son nombre de syllabes.
enum SungWord {
    private static let vowels = Set("aeiouyàâäéèêëîïôöùûüœæáíóúãõåøı")

    static func weight(_ word: String) -> Double {
        var groups = 0
        var inVowel = false
        for c in word.lowercased() {
            let v = vowels.contains(c)
            if v && !inVowel { groups += 1 }
            inVowel = v
        }
        return Double(max(1, groups))
    }
}

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds)
    // podcasts et mix : « 1:10:53 » plutôt que « 70:53 »
    if s >= 3600 { return String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) }
    return String(format: "%d:%02d", s / 60, s % 60)
}

struct RGB: Codable, Equatable {
    var r: Double
    var g: Double
    var b: Double

    init(_ color: NSColor) {
        let c = color.usingColorSpace(.sRGB) ?? color
        r = Double(c.redComponent)
        g = Double(c.greenComponent)
        b = Double(c.blueComponent)
    }

    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
}

/// Ce que l'app envoie à l'économiseur (serveur local 127.0.0.1:8899).
struct SharedState: Codable, Equatable {
    var running: Bool
    var playing: Bool
    var title: String
    var artist: String
    var artworkURL: String?
    var position: Double
    var duration: Double
    var trackID: String
    var colors: [RGB]
    var lyrics: [LyricLine]?
    var depth: Bool?
    var cover: Bool?
    var artworkHiResURL: String?
    var lang: String?
    /// Halo au rythme des paroles
    var beat: Bool?
    var lyricsStyle: String?
    /// Thème noir et blanc : fond et pochette en niveaux de gris
    var mono: Bool?
    /// Emojis qui jaillissent avec les paroles
    var emojis: Bool?
    /// Halo coloré sur les bords de l'écran
    var edgeGlow: Bool?
    /// Mots dont l'emoji a été retiré à la main
    var emojiBlocked: [String]?
    /// Décalage des paroles en secondes (réglage manuel + latence de la sortie audio)
    var lyricsShift: Double?
    /// Extrait du clip en fond (adresse de la vidéo chez Apple), nil = pochette floue
    var clipURL: String? = nil
    /// Fond animé aux couleurs de la pochette (nil : ancienne app, activé)
    var animated: Bool? = nil
}

enum Palette {
    static let defaultColors: [NSColor] = [
        NSColor(srgbRed: 1.0, green: 0.12, blue: 0.28, alpha: 1),
        NSColor(srgbRed: 1.0, green: 0.25, blue: 0.62, alpha: 1),
    ]

    /// Image en noir et blanc : blanc et argent, jamais une couleur inventée.
    static let silver: [NSColor] = [
        NSColor(srgbRed: 242 / 255, green: 242 / 255, blue: 247 / 255, alpha: 1),
        NSColor(srgbRed: 168 / 255, green: 171 / 255, blue: 181 / 255, alpha: 1),
    ]

    /// L'image réduite à 48 × 48, en RGBA.
    static func pixels(_ cg: CGImage) -> [UInt8]? {
        let w = 48, h = 48
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return drawn ? pixels : nil
    }

    /// Deux couleurs fidèles à l'image — fonction pure, testée, la même que `ArtworkService.ColorsOf` sur Windows.
    ///
    /// Chaque pixel coloré vote pour sa teinte (12 cases), d'autant plus qu'il est franc. La saturation
    /// reste celle de l'image (à peine relevée pour se voir sur du sombre). La deuxième couleur est une
    /// autre teinte vraiment présente, sinon un ton plus clair de la première. Image grise : `silver`.
    static func colors(rgba pixels: [UInt8]) -> [NSColor] {
        var weight = [Double](repeating: 0, count: 12)
        var sumH = [Double](repeating: 0, count: 12)
        var sumS = [Double](repeating: 0, count: 12)
        var colored = 0
        let total = pixels.count / 4
        guard total > 0 else { return silver }

        for i in 0..<total {
            let r = Double(pixels[i * 4]) / 255, g = Double(pixels[i * 4 + 1]) / 255, b = Double(pixels[i * 4 + 2]) / 255
            let maxC = max(r, g, b), chroma = maxC - min(r, g, b)
            guard chroma > 0.10, chroma / maxC > 0.22 else { continue }
            var hue: Double
            if maxC == r { hue = (g - b) / chroma } else if maxC == g { hue = 2 + (b - r) / chroma } else { hue = 4 + (r - g) / chroma }
            hue /= 6
            if hue < 0 { hue += 1 }
            let bin = min(11, Int(hue * 12))
            let w = pow(chroma, 1.5)
            weight[bin] += w
            sumH[bin] += hue * w
            sumS[bin] += chroma / maxC * w
            colored += 1
        }
        let sum = weight.reduce(0, +)
        guard Double(colored) >= Double(total) * 0.04, sum >= Double(total) * 0.004 else { return silver }

        func color(_ bin: Int, lighter: Double = 1) -> NSColor {
            let sat = min(1, max(0.4, sumS[bin] / weight[bin] * 1.1)) * lighter
            // `hue:` de NSColor serait dans un autre espace de couleurs : on reste en sRGB
            let h = sumH[bin] / weight[bin] * 6
            func channel(_ n: Double) -> CGFloat {
                let k = (n + h).truncatingRemainder(dividingBy: 6)
                return CGFloat(1 - sat * max(0, min(k, 4 - k, 1)))
            }
            return NSColor(srgbRed: channel(5), green: channel(3), blue: channel(1), alpha: 1)
        }
        let ranked = weight.indices.sorted { weight[$0] > weight[$1] }
        let first = ranked[0]
        let second = ranked.dropFirst().first { bin in
            let d = abs(bin - first)
            return min(d, 12 - d) >= 2 && weight[bin] > weight[first] * 0.2
        }
        return [color(first), second.map { color($0) } ?? color(first, lighter: 0.55)]
    }
}

struct ProcessedArtwork: @unchecked Sendable {
    let blurred: CGImage?
    let sharp: CGImage?
    /// Analyse pour la scène « horloge derrière l'artiste » (nil : la scène ne vaut pas le coup)
    let depth: DepthAnalysis?
    let colors: [NSColor]

    static let empty = ProcessedArtwork(blurred: nil, sharp: nil, depth: nil, colors: [])

    /// Même pochette en niveaux de gris (thème noir et blanc). La transparence est gardée.
    func grayscale() -> ProcessedArtwork {
        ProcessedArtwork(blurred: blurred.flatMap(Self.gray), sharp: sharp.flatMap(Self.gray),
                         depth: depth.map { $0.with(cutout: Self.gray($0.cutout) ?? $0.cutout) }, colors: colors)
    }

    private static let grayContext = CIContext(options: [.cacheIntermediates: false])

    private static func gray(_ image: CGImage) -> CGImage? {
        // Core Graphics refuse les contextes « gris + transparence » (le contexte valait nil et la
        // pochette restait en couleur) : on passe par Core Image, qui garde la transparence.
        let input = CIImage(cgImage: image)
        let output = input.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.0])
        return grayContext.createCGImage(output, from: input.extent) ?? image
    }
}

// MARK: - Analyse de la pochette pour la scène « horloge derrière l'artiste »

/// Tout ce qu'il faut savoir sur l'artiste d'une pochette pour la mettre en scène.
/// Calculé UNE fois par pochette, en arrière-plan (jamais dans `body`).
/// Toutes les mesures sont en fraction de la pochette (0…1, origine en haut à gauche).
///
/// Comment c'est calculé (voir `make`) :
/// 1. Vision détoure le premier plan (VNGenerateForegroundInstanceMaskRequest), détecte les visages
///    (VNDetectFaceRectanglesRequest) et les zones de texte (VNDetectTextRectanglesRequest).
/// 2. Le masque est réduit à une grille 96 × 96 et découpé en zones connexes (8 voisins).
///    On jette les petites taches (< 0,3 % de la pochette) et les zones qui sont surtout du texte,
///    sauf si elles portent un visage. Parmi le reste, on garde la plus grande zone et celles qui
///    font au moins 12 % de sa taille (plusieurs personnes) ou qui portent un visage.
/// 3. On renonce (mode classique) si : sujet < 3,5 % ou > 62 % de la pochette, moins de 22 %
///    de sa hauteur, visage > 55 % de la hauteur (gros plan extrême), ou, sans visage, une forme
///    de logo / texte (remplit < 22 % de son cadre, plus de 2,4 fois plus large que haute,
///    ou éparpillée en morceaux dont le plus grand fait < 60 % du total).
/// 4. La tête : avec des visages, le haut du masque au-dessus des visages principaux
///    (visages d'au moins la moitié du plus grand) ; sans visage, le sommet du masque.
///    `headCut` : la tête touche le haut de la pochette (cheveux coupés).
struct DepthAnalysis: @unchecked Sendable {
    /// L'artiste détouré, débarrassé du texte et des taches
    let cutout: CGImage
    /// Masque doux (blanc + transparence) un peu plus large que l'artiste : la pochette nette
    /// ne se voit que là, le reste (texte, aplats, cadres) part dans le flou
    let halo: CGImage
    /// Cadre de l'artiste gardé
    let subject: CGRect
    /// Haut visible de la tête
    let headTop: CGFloat
    /// La tête touche le haut de la pochette
    let headCut: Bool
    /// Centre horizontal de la tête (ou du groupe de visages)
    let focusX: CGFloat
    /// Largeur de la tête (ou du groupe)
    let headWidth: CGFloat
    /// Hauteur du plus grand visage (0 sans visage)
    let faceHeight: CGFloat
    /// L'artiste touche ces bords de la pochette (la pochette le coupe)
    let touchesLeft: Bool, touchesRight: Bool, touchesTop: Bool, touchesBottom: Bool
    /// Masque grossier 32 × 32 (ligne 0 en haut) pour vérifier ce que l'artiste cache de l'horloge
    let grid: [Bool]
    /// Luminosité 16 × 16 de la pochette (0…1), pour la lisibilité de l'horloge
    let lum: [CGFloat]
    /// Luminosité moyenne de la pochette
    let meanLum: CGFloat

    static let gridSize = 32
    static let lumSize = 16

    func with(cutout: CGImage) -> DepthAnalysis {
        DepthAnalysis(cutout: cutout, halo: halo, subject: subject, headTop: headTop, headCut: headCut,
                      focusX: focusX, headWidth: headWidth, faceHeight: faceHeight,
                      touchesLeft: touchesLeft, touchesRight: touchesRight,
                      touchesTop: touchesTop, touchesBottom: touchesBottom,
                      grid: grid, lum: lum, meanLum: meanLum)
    }

    /// L'artiste est-il à ce point de la pochette ?
    func covers(u: CGFloat, v: CGFloat) -> Bool {
        guard u >= 0, u < 1, v >= 0, v < 1 else { return false }
        let n = Self.gridSize
        return grid[min(n - 1, Int(v * CGFloat(n))) * n + min(n - 1, Int(u * CGFloat(n)))]
    }

    /// Luminosité de la pochette à ce point (nil hors de la pochette)
    func luminance(u: CGFloat, v: CGFloat) -> CGFloat? {
        guard u >= 0, u < 1, v >= 0, v < 1 else { return nil }
        let n = Self.lumSize
        return lum[min(n - 1, Int(v * CGFloat(n))) * n + min(n - 1, Int(u * CGFloat(n)))]
    }

    /// Construit l'analyse à partir du détourage brut de Vision, des visages et des textes
    /// (rectangles 0…1, origine en haut à gauche). nil si la scène ne vaut pas le coup.
    static func make(raw: CGImage, sharp: CGImage, faces allFaces: [CGRect], texts: [CGRect]) -> DepthAnalysis? {
        let n = 96
        guard let alpha = alphaGrid(raw, size: n) else { return nil }
        let on = alpha.map { $0 > 110 }
        let N = CGFloat(n)

        // Cases couvertes par un rectangle (agrandi de `pad` cases)
        func cells(_ r: CGRect, pad: Int) -> [Int] {
            let x0 = max(0, Int(r.minX * N) - pad), x1 = min(n - 1, Int(r.maxX * N) + pad)
            let y0 = max(0, Int(r.minY * N) - pad), y1 = min(n - 1, Int(r.maxY * N) + pad)
            guard x1 >= x0, y1 >= y0 else { return [] }
            var out: [Int] = []
            for y in y0...y1 { for x in x0...x1 { out.append(y * n + x) } }
            return out
        }
        var isText = [Bool](repeating: false, count: n * n)
        for t in texts { for i in cells(t, pad: 1) { isText[i] = true } }
        let faceCells = allFaces.map { cells($0, pad: 0) }

        // 1. zones connexes (8 voisins)
        var label = [Int](repeating: -1, count: n * n)
        var areas: [Int] = [], textFrac: [CGFloat] = [], hasFace: [Bool] = []
        for start in 0..<(n * n) where on[start] && label[start] < 0 {
            let id = areas.count
            var stack = [start]
            label[start] = id
            var area = 0, inText = 0
            while let i = stack.popLast() {
                area += 1
                if isText[i] { inText += 1 }
                let x = i % n, y = i / n
                for dy in -1...1 {
                    for dx in -1...1 {
                        let nx = x + dx, ny = y + dy
                        guard nx >= 0, ny >= 0, nx < n, ny < n else { continue }
                        let j = ny * n + nx
                        if on[j] && label[j] < 0 { label[j] = id; stack.append(j) }
                    }
                }
            }
            areas.append(area)
            textFrac.append(CGFloat(inText) / CGFloat(area))
            var face = false
            for fc in faceCells where !fc.isEmpty {
                let inside = fc.filter { label[$0] == id }.count
                if CGFloat(inside) >= 0.3 * CGFloat(fc.count) { face = true }
            }
            hasFace.append(face)
        }
        guard !areas.isEmpty else { return nil }

        // 2. on jette les taches et le texte détouré, on garde l'artiste (et ses voisins de taille)
        let candidates = areas.indices.filter { i in
            hasFace[i] || (CGFloat(areas[i]) >= 0.003 * N * N && textFrac[i] < 0.5)
        }
        guard let biggest = candidates.map({ areas[$0] }).max() else { return nil }
        let kept = Set(candidates.filter { hasFace[$0] || CGFloat(areas[$0]) >= 0.12 * CGFloat(biggest) })
        let keep = label.map { $0 >= 0 && kept.contains($0) }
        let keptArea = kept.reduce(0) { $0 + areas[$1] }

        var minX = n, minY = n, maxX = -1, maxY = -1
        for y in 0..<n { for x in 0..<n where keep[y * n + x] {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        } }
        guard maxX >= minX else { return nil }
        let subject = CGRect(x: CGFloat(minX) / N, y: CGFloat(minY) / N,
                             width: CGFloat(maxX - minX + 1) / N, height: CGFloat(maxY - minY + 1) / N)
        let coverage = CGFloat(keptArea) / (N * N)

        // visages posés sur l'artiste gardé ; on ne garde que les principaux
        var faces: [CGRect] = []
        for (k, f) in allFaces.enumerated() {
            let fc = faceCells[k]
            let onArtist = fc.filter { keep[$0] }.count
            if f.height >= 0.035, !fc.isEmpty, CGFloat(onArtist) >= 0.3 * CGFloat(fc.count) { faces.append(f) }
        }
        let bigFace = faces.map(\.height).max() ?? 0
        faces = faces.filter { $0.height >= 0.5 * bigFace }

        // 3. la scène vaut-elle le coup ?
        guard coverage >= 0.035, coverage <= 0.62, subject.height >= 0.22, bigFace <= 0.55 else { return nil }
        if faces.isEmpty {
            let fill = coverage / max(0.001, subject.width * subject.height)
            let largest = CGFloat(biggest) / CGFloat(max(1, keptArea))
            guard fill >= 0.22, subject.width / subject.height <= 2.4, largest >= 0.6 else { return nil }
        }

        // 4. la tête
        func columnTop(_ x0: Int, _ x1: Int) -> Int {
            var top = n
            let a = max(0, min(n - 1, x0)), b = max(a + 1, min(n, x1))
            for x in a..<b {
                for y in 0..<n where keep[y * n + x] { top = min(top, y); break }
            }
            return top
        }
        let headTop: CGFloat, focusX: CGFloat, headWidth: CGFloat
        if !faces.isEmpty {
            let fx0 = faces.map(\.minX).min()!, fx1 = faces.map(\.maxX).max()!
            // haut du masque au-dessus du milieu de chaque visage (cheveux compris)
            let top = faces.map { f in columnTop(Int((f.minX + 0.2 * f.width) * N), Int((f.minX + 0.8 * f.width) * N) + 1) }.min()!
            headTop = CGFloat(min(top, maxY)) / N
            focusX = (fx0 + fx1) / 2
            headWidth = (fx1 - fx0) * 1.2
        } else {
            headTop = subject.minY
            // le sommet : les 12 % du haut de l'artiste
            let y1 = minY + max(1, Int(0.12 * CGFloat(maxY - minY + 1)))
            var sum = 0, count = 0, lo = n, hi = -1
            for y in minY..<min(n, y1) { for x in 0..<n where keep[y * n + x] {
                sum += x; count += 1; lo = min(lo, x); hi = max(hi, x)
            } }
            focusX = count > 0 ? (CGFloat(sum) / CGFloat(count) + 0.5) / N : subject.midX
            headWidth = hi >= lo ? CGFloat(hi - lo + 1) / N : subject.width
        }

        // 5. l'artiste nettoyé, le halo, les grilles
        let cleaned = keep == on ? raw : (clipped(raw, keep: dilate(keep, n: n, radius: 1), n: n) ?? raw)
        guard let halo = haloImage(dilate(keep, n: n, radius: 2), n: n) else { return nil }
        let g = gridSize, step = n / g
        var grid = [Bool](repeating: false, count: g * g)
        for gy in 0..<g { for gx in 0..<g {
            var c = 0
            for y in 0..<step { for x in 0..<step where keep[(gy * step + y) * n + gx * step + x] { c += 1 } }
            grid[gy * g + gx] = c * 2 >= step * step
        } }
        let lum = luminanceGrid(sharp, size: lumSize)
        let mean = lum.isEmpty ? 0.3 : lum.reduce(0, +) / CGFloat(lum.count)

        return DepthAnalysis(cutout: cleaned, halo: halo, subject: subject, headTop: headTop,
                             headCut: headTop <= 0.02, focusX: focusX, headWidth: max(0.05, headWidth),
                             faceHeight: bigFace,
                             touchesLeft: subject.minX <= 0.02, touchesRight: subject.maxX >= 0.98,
                             touchesTop: subject.minY <= 0.02, touchesBottom: subject.maxY >= 0.98,
                             grid: grid, lum: lum.isEmpty ? [CGFloat](repeating: 0.3, count: lumSize * lumSize) : lum,
                             meanLum: mean)
    }

    // MARK: outils de pixels

    /// Transparence de l'image réduite à n × n (ligne 0 en haut)
    private static func alphaGrid(_ image: CGImage, size n: Int) -> [UInt8]? {
        guard let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
        else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
        guard let data = ctx.data else { return nil }
        let p = data.bindMemory(to: UInt8.self, capacity: n * n)
        return Array(UnsafeBufferPointer(start: p, count: n * n))
    }

    private static func dilate(_ m: [Bool], n: Int, radius r: Int) -> [Bool] {
        var out = m
        for y in 0..<n { for x in 0..<n where m[y * n + x] {
            for yy in max(0, y - r)...min(n - 1, y + r) { for xx in max(0, x - r)...min(n - 1, x + r) {
                out[yy * n + xx] = true
            } }
        } }
        return out
    }

    /// Image grise n × n (blanc = gardé)
    private static func grayImage(_ values: [UInt8], n: Int) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let data = ctx.data else { return nil }
        let p = data.bindMemory(to: UInt8.self, capacity: n * n)
        for i in 0..<(n * n) { p[i] = values[i] }
        return ctx.makeImage()
    }

    /// Le détourage de Vision, sans les zones jetées (texte, taches)
    private static func clipped(_ raw: CGImage, keep: [Bool], n: Int) -> CGImage? {
        guard let mask = grayImage(keep.map { $0 ? 255 : 0 }, n: n) else { return nil }
        let w = raw.width, h = raw.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        ctx.clip(to: rect, mask: mask)
        ctx.draw(raw, in: rect)
        return ctx.makeImage()
    }

    /// Halo : masque élargi puis flouté (3 passes de flou boîte), en blanc + transparence
    private static func haloImage(_ m: [Bool], n: Int) -> CGImage? {
        var v = m.map { $0 ? 1.0 : 0.0 }
        let r = 2
        for _ in 0..<3 {
            var h = v
            for y in 0..<n { for x in 0..<n {
                var s = 0.0, c = 0.0
                for xx in max(0, x - r)...min(n - 1, x + r) { s += v[y * n + xx]; c += 1 }
                h[y * n + x] = s / c
            } }
            for y in 0..<n { for x in 0..<n {
                var s = 0.0, c = 0.0
                for yy in max(0, y - r)...min(n - 1, y + r) { s += h[yy * n + x]; c += 1 }
                v[y * n + x] = s / c
            } }
        }
        guard let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = ctx.data else { return nil }
        let p = data.bindMemory(to: UInt8.self, capacity: n * n * 4)
        for i in 0..<(n * n) {
            let a = UInt8(max(0, min(255, v[i] * 255)))
            p[i * 4] = a; p[i * 4 + 1] = a; p[i * 4 + 2] = a; p[i * 4 + 3] = a
        }
        return ctx.makeImage()
    }

    /// Luminosité n × n (ligne 0 en haut)
    private static func luminanceGrid(_ image: CGImage, size n: Int) -> [CGFloat] {
        var px = [UInt8](repeating: 0, count: n * n * 4)
        let ok: Bool = px.withUnsafeMutableBytes { b in
            guard let ctx = CGContext(data: b.baseAddress, width: n, height: n, bitsPerComponent: 8,
                                      bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        guard ok else { return [] }
        var out = [CGFloat](repeating: 0, count: n * n)
        for i in 0..<(n * n) {
            let r = CGFloat(px[i * 4]), g = CGFloat(px[i * 4 + 1]), b = CGFloat(px[i * 4 + 2])
            let y: CGFloat = 0.2126 * r + 0.7152 * g + 0.0722 * b
            out[i] = y / 255
        }
        return out
    }
}

/// Flou + couleurs calculés UNE fois par morceau, en arrière-plan.
enum ArtworkProcessing {
    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// `mask` : masque déjà connu de l'artiste (blanc = artiste), sinon Vision le cherche.
    static func process(_ data: Data, mask: Data? = nil) -> ProcessedArtwork {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return .empty }
        // Version nette à la taille de l'écran (voir `maxSide`), pas plus lourde que nécessaire
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
        ]
        let sharp = enhance(square(CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) ?? cg))
        return ProcessedArtwork(blurred: blur(sharp), sharp: sharp, depth: mask.map { depth(sharp, mask: $0) } ?? depth(sharp), colors: colors(sharp))
    }

    /// Côté gardé pour la pochette nette : la hauteur de l'écran en vrais pixels, entre 2000 et 3000
    /// (2000 px étaient agrandis, donc flous, sur un écran 5K ; 3000 px = 36 Mo).
    private static let maxSide: Int = {
        let height = CGDisplayCopyDisplayMode(CGMainDisplayID())?.pixelHeight ?? 0
        return min(3000, max(2000, height))
    }()

    /// En dessous de ce côté, la pochette est agrandie proprement au lieu de l'être par l'affichage.
    static let smallSide = 1200

    /// Agrandissement d'une petite pochette : jamais plus de 2 fois, 1 = inchangée.
    static func enlargement(side: Int) -> CGFloat {
        guard side >= 100, side < smallSide else { return 1 }
        return min(2, CGFloat(smallSide) / CGFloat(side))
    }

    /// Le carré du milieu : la vignette 16:9 d'un site vidéo était écrasée dans un carré.
    static func squareCrop(width: Int, height: Int) -> CGRect? {
        guard width > 0, height > 0, abs(width - height) * 100 > 3 * max(width, height) else { return nil }
        let side = min(width, height)
        return CGRect(x: (width - side) / 2, y: (height - side) / 2, width: side, height: side)
    }

    private static func square(_ cg: CGImage) -> CGImage {
        squareCrop(width: cg.width, height: cg.height).flatMap { cg.cropping(to: $0) } ?? cg
    }

    /// Petite pochette (pas trouvée en HD) : agrandissement Lanczos et légère accentuation, une seule fois.
    private static func enhance(_ cg: CGImage) -> CGImage {
        let scale = enlargement(side: min(cg.width, cg.height))
        guard scale > 1 else { return cg }
        let target = CGRect(x: 0, y: 0, width: (CGFloat(cg.width) * scale).rounded(.down),
                            height: (CGFloat(cg.height) * scale).rounded(.down))
        let output = CIImage(cgImage: cg)
            .clampedToExtent()
            .applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: scale, kCIInputAspectRatioKey: 1.0])
            .applyingFilter("CISharpenLuminance", parameters: [kCIInputSharpnessKey: 0.35])
            .cropped(to: target)
        return context.createCGImage(output, from: target) ?? cg
    }

    /// Petite version nette pour le mini-lecteur (512 px) : réduite une fois, en bonne qualité.
    static func thumbnail(_ cg: CGImage, side: Int = 512) -> CGImage {
        guard min(cg.width, cg.height) > side,
              let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return cg }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        return ctx.makeImage() ?? cg
    }

    // MARK: Est-ce la même pochette ?

    /// Résumé 48 × 48 de l'image. nil : illisible, ou pas carrée (vignette de vidéo, rien à comparer).
    static func fingerprint(_ data: Data) -> [UInt8]? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil),
              squareCrop(width: cg.width, height: cg.height) == nil else { return nil }
        return Palette.pixels(thumbnail(cg, side: 192))
    }

    /// Écart moyen de couleur entre deux résumés RGBA (0 = identiques, 1 = opposés).
    static func distance(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, a.count >= 4 else { return 1 }
        var sum = 0
        for i in 0..<a.count where i % 4 != 3 { sum += abs(Int(a[i]) - Int(b[i])) }
        return Double(sum) / Double(a.count / 4 * 3) / 255
    }

    static func sameCover(_ a: [UInt8], _ b: [UInt8]) -> Bool { distance(a, b) < 0.12 }

    /// Couleurs seules (pour la page artiste).
    static func colorsOnly(_ data: Data) -> [NSColor] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return [] }
        return colors(cg)
    }

    /// Détourage à partir d'un masque fourni avec la pochette (mode démo).
    private static func depth(_ cg: CGImage, mask: Data) -> DepthAnalysis? {
        let w = cg.width, h = cg.height, rect = CGRect(x: 0, y: 0, width: w, height: h)
        guard let source = CGImageSourceCreateWithData(mask as CFData, nil),
              let gray = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.clip(to: rect, mask: gray)
        ctx.draw(cg, in: rect)
        guard let raw = ctx.makeImage() else { return nil }
        return DepthAnalysis.make(raw: raw, sharp: cg, faces: [CGRect(x: 0.4, y: 0.39, width: 0.2, height: 0.26)], texts: [])
    }

    /// Détoure le sujet avec Vision (macOS 14), cherche visages et texte, puis analyse le tout.
    /// nil si la scène « horloge derrière l'artiste » ne vaut pas le coup pour cette pochette.
    private static func depth(_ cg: CGImage) -> DepthAnalysis? {
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        let maskRequest = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([maskRequest])) != nil,
              let observation = maskRequest.results?.first,
              !observation.allInstances.isEmpty,
              let buffer = try? observation.generateMaskedImage(
                ofInstances: observation.allInstances, from: handler, croppedToInstancesExtent: false)
        else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
        guard let raw = context.createCGImage(image, from: image.extent) else { return nil }

        // Visages et texte : en cas d'échec on fait sans
        let faceRequest = VNDetectFaceRectanglesRequest()
        let textRequest = VNDetectTextRectanglesRequest()
        try? handler.perform([faceRequest, textRequest])
        // Vision : origine en bas à gauche → on passe en haut à gauche
        func flip(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: 1 - r.maxY, width: r.width, height: r.height) }
        let faces = (faceRequest.results ?? []).filter { $0.confidence > 0.5 }.map { flip($0.boundingBox) }
        let texts = (textRequest.results ?? []).map { flip($0.boundingBox) }
        return DepthAnalysis.make(raw: raw, sharp: cg, faces: faces, texts: texts)
    }

    private static func blur(_ cg: CGImage) -> CGImage? {
        var input = CIImage(cgImage: cg)
        // Réduit d'abord : plus rapide, et de toute façon c'est flou
        let maxSide = max(input.extent.width, input.extent.height)
        if maxSide > 480 {
            let s = 480 / maxSide
            input = input.transformed(by: CGAffineTransform(scaleX: s, y: s))
        }
        let extent = input.extent
        let output = input
            .clampedToExtent()
            .applyingGaussianBlur(sigma: 9)
            .applyingFilter("CIColorControls", parameters: [
                kCIInputSaturationKey: 1.35,
                kCIInputBrightnessKey: -0.03,
            ])
            .cropped(to: extent)
        return context.createCGImage(output, from: extent)
    }

    /// Deux couleurs tirées de la pochette (voir `Palette.colors(rgba:)`).
    private static func colors(_ cg: CGImage) -> [NSColor] {
        guard let pixels = Palette.pixels(cg) else { return [] }
        return Palette.colors(rgba: pixels)
    }
}

/// Horloge des paroles : la position ne recule jamais à cause d'une petite correction
/// (nouvelle mesure de Spotify, réglage du décalage). Les mots déjà allumés restent allumés :
/// on attend simplement que la lecture rattrape. Un vrai retour en arrière (> 1,5 s) passe.
final class LyricsClock {
    private var last = -Double.infinity
    private var key = 0

    /// Avance fixe : le mot apparaît pile avec la voix.
    static let lead = 0.2

    func position(_ raw: Double, key newKey: Int) -> Double {
        if newKey != key { key = newKey; last = raw; return raw }
        if raw < last && last - raw < 1.5 { return last }
        last = raw
        return raw
    }

    /// Identifie un jeu de paroles (change à chaque titre).
    static func key(_ lines: [LyricLine]) -> Int {
        var h = Hasher()
        h.combine(lines.count)
        h.combine(lines.first?.time)
        h.combine(lines.first?.text)
        h.combine(lines.last?.time)
        return h.finalize()
    }
}

/// Calcul de la ligne de paroles affichée et du nombre de mots allumés.
struct LyricsFrame: Equatable {
    let index: Int
    let previous: String
    let current: String
    let next: String
    let litWords: Int

    static func make(lines: [LyricLine], position: Double) -> LyricsFrame {
        guard let first = lines.first, position >= first.time else {
            return LyricsFrame(index: -1, previous: "", current: "♪",
                               next: lines.first.map { display($0.text) } ?? "", litWords: 0)
        }
        var lo = 0, hi = lines.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if lines[mid].time <= position { lo = mid } else { hi = mid - 1 }
        }
        let i = lo
        let line = lines[i]
        return LyricsFrame(
            index: i,
            previous: i > 0 ? display(lines[i - 1].text) : "",
            current: display(line.text),
            next: i + 1 < lines.count ? display(lines[i + 1].text) : "",
            litWords: litWords(line, next: i + 1 < lines.count ? lines[i + 1].time : nil, position: position)
        )
    }

    private static func display(_ text: String) -> String { text.isEmpty ? "♪" : text }

    /// Combien de mots de la ligne sont déjà chantés.
    /// Avec l'heure de chaque mot (paroles enrichies) : exact. Sinon, les mots se partagent
    /// le temps de la ligne selon leur nombre de syllabes, comme quand on chante.
    private static func litWords(_ line: LyricLine, next: Double?, position: Double) -> Int {
        let words = line.text.split(separator: " ")
        guard !words.isEmpty else { return 1 }
        if let times = line.wordTimes, times.count == words.count {
            return max(1, times.filter { $0 <= position }.count)
        }
        let weights = words.map { SungWord.weight(String($0)) }
        let total = weights.reduce(0, +)
        let gap = (next ?? line.time + 5) - line.time
        // ~0,2 s par syllabe, sans dépasser l'écart avec la ligne suivante
        let span = min(gap * 0.92, max(0.8, total * 0.2))
        let elapsed = position - line.time
        var start = 0.0, lit = 0
        for w in weights {
            if elapsed >= span * start / total { lit += 1 } else { break }
            start += w
        }
        return max(1, lit)
    }
}

// MARK: - Styles « Machine à écrire » et « Clip de rap » (logique pure, reprise sur Windows)

/// Machine à écrire : combien de lettres de la ligne sont déjà tapées.
/// Chaque mot commence à s'écrire quand il s'allume (heure du mot si les paroles la donnent,
/// sinon partage du temps de la ligne par syllabes, comme `LyricsFrame.litWords`), puis ses lettres
/// arrivent vite (≤ 0,4 s pour le mot entier, sans déborder sur le mot suivant).
enum Typewriter {
    /// Texte affiché : les mots séparés par une seule espace (« ♪ » pour une ligne vide).
    static func text(_ line: LyricLine) -> String {
        let words = line.text.split(separator: " ").map(String.init)
        return words.isEmpty ? "♪" : words.joined(separator: " ")
    }

    /// Heure où chaque mot commence à s'écrire, et fin de la ligne chantée.
    static func wordStarts(_ line: LyricLine, next: Double?) -> (starts: [Double], end: Double) {
        let words = line.text.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return ([], line.time) }
        if let times = line.wordTimes, times.count == words.count {
            let last = times[times.count - 1]
            let end = max(last + 0.3, min(next ?? last + 1, last + 1))
            return (times, end)
        }
        let weights = words.map { SungWord.weight($0) }
        let total = max(0.0001, weights.reduce(0, +))
        let gap = (next ?? line.time + 5) - line.time
        let span = min(gap * 0.92, max(0.8, total * 0.2))
        var starts: [Double] = []
        var acc = 0.0
        for w in weights {
            starts.append(line.time + span * acc / total)
            acc += w
        }
        return (starts, line.time + span)
    }

    /// Nombre de lettres (espaces comprises) de `text(line)` à afficher à `position`.
    static func characters(_ line: LyricLine, next: Double?, position: Double) -> Int {
        let words = line.text.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return 1 }   // « ♪ » tout de suite
        guard position >= line.time else { return 0 }
        let (starts, end) = wordStarts(line, next: next)
        var count = 0
        for k in 0..<words.count {
            if position < starts[k] { break }
            if k > 0 { count += 1 }   // l'espace avant le mot
            let length = words[k].count
            let stop = k + 1 < words.count ? starts[k + 1] : end
            let duration = min(0.4, max(0.04, (stop - starts[k]) * 0.85))
            let fraction = min(1, (position - starts[k]) / duration)
            let typed = min(length, max(1, Int((Double(length) * fraction).rounded(.up))))
            count += typed
            if typed < length { break }
        }
        return max(1, count)
    }
}

/// Clip de rap : les mots arrivent par petits paquets (3 mots ou ~14 lettres au plus),
/// comme les sous-titres des clips et des vidéos TikTok.
enum RapChunk {
    /// Mots affichés (indices dans la ligne) quand `lit` mots sont chantés :
    /// du début du paquet du dernier mot chanté jusqu'à lui.
    static func range(words: [String], lit: Int) -> Range<Int> {
        guard !words.isEmpty else { return 0..<0 }
        let last = min(words.count, max(1, lit)) - 1
        var start = 0, count = 0, length = 0
        for i in 0...last {
            if count > 0 && (length + words[i].count > 14 || count >= 3) {
                start = i; count = 0; length = 0
            }
            count += 1
            length += words[i].count + 1
        }
        return start..<(last + 1)
    }
}
