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
    var bpm: Double?
    var beatOffset: Double?
    var lyricsStyle: String?
    /// Thème noir et blanc : fond et pochette en niveaux de gris
    var mono: Bool?
    /// Emojis qui jaillissent avec les paroles
    var emojis: Bool?
    /// Décalage des paroles en secondes (réglage manuel + latence de la sortie audio)
    var lyricsShift: Double?
}

enum Palette {
    static let defaultColors: [NSColor] = [
        NSColor(srgbRed: 1.0, green: 0.12, blue: 0.28, alpha: 1),
        NSColor(srgbRed: 1.0, green: 0.25, blue: 0.62, alpha: 1),
    ]
}

struct ProcessedArtwork: @unchecked Sendable {
    let blurred: CGImage?
    let sharp: CGImage?
    /// La personne (ou l'objet principal) détourée, pour l'effet « horloge derrière l'artiste »
    let cutout: CGImage?
    let colors: [NSColor]

    static let empty = ProcessedArtwork(blurred: nil, sharp: nil, cutout: nil, colors: [])

    /// Même pochette en niveaux de gris (thème noir et blanc). La transparence est gardée.
    func grayscale() -> ProcessedArtwork {
        ProcessedArtwork(blurred: blurred.flatMap(Self.gray), sharp: sharp.flatMap(Self.gray),
                         cutout: cutout.flatMap(Self.gray), colors: colors)
    }

    private static func gray(_ image: CGImage) -> CGImage? {
        let w = image.width, h = image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return image }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage() ?? image
    }
}

/// Flou + couleurs calculés UNE fois par morceau, en arrière-plan.
enum ArtworkProcessing {
    /// Cadre de l'artiste détouré dans la pochette (0…1, origine en haut à gauche).
    static func subjectBounds(cutout: CGImage) -> CGRect? {
        let n = 64
        guard let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
        else { return nil }
        ctx.interpolationQuality = .low
        ctx.draw(cutout, in: CGRect(x: 0, y: 0, width: n, height: n))
        guard let data = ctx.data else { return nil }
        let alpha = data.bindMemory(to: UInt8.self, capacity: n * n)
        var minX = n, minY = n, maxX = -1, maxY = -1
        for y in 0..<n {
            for x in 0..<n where alpha[y * n + x] > 110 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        let r = CGRect(x: CGFloat(minX) / CGFloat(n), y: CGFloat(minY) / CGFloat(n),
                       width: CGFloat(maxX - minX + 1) / CGFloat(n), height: CGFloat(maxY - minY + 1) / CGFloat(n))
        // un sujet minuscule ne fait pas une belle scène
        return r.height > 0.25 && r.width > 0.12 ? r : nil
    }

    /// Part de l'horloge cachée par l'artiste détouré, pour un écran de ce format (largeur / hauteur).
    /// La pochette carrée remplit la largeur : seule sa bande du milieu est visible.
    static func clockHiddenFraction(cutout: CGImage, screenAspect: CGFloat) -> CGFloat {
        let n = 64
        guard let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
        else { return 0 }
        ctx.interpolationQuality = .low
        ctx.draw(cutout, in: CGRect(x: 0, y: 0, width: n, height: n))
        guard let data = ctx.data else { return 0 }
        let alpha = data.bindMemory(to: UInt8.self, capacity: n * n)
        let a = max(1, screenAspect)
        let offset = (1 - 1 / a) / 2
        // L'horloge occupe à peu près le haut-milieu de l'écran
        let y0 = Int((offset + 0.07 / a) * CGFloat(n)), y1 = Int((offset + 0.27 / a) * CGFloat(n))
        let x0 = Int(0.37 * CGFloat(n)), x1 = Int(0.63 * CGFloat(n))
        var hidden = 0, total = 0
        for y in max(0, y0)..<min(n, max(y0 + 1, y1)) {
            for x in x0..<x1 {
                total += 1
                if alpha[y * n + x] > 128 { hidden += 1 }
            }
        }
        return total == 0 ? 0 : CGFloat(hidden) / CGFloat(total)
    }

    /// L'effet « horloge derrière l'artiste » ne vaut que si l'horloge reste lisible.
    static func clockStaysReadable(cutout: CGImage?) -> Bool {
        guard let cutout else { return false }
        let frame = NSScreen.main?.frame.size ?? CGSize(width: 1512, height: 982)
        return clockHiddenFraction(cutout: cutout, screenAspect: frame.width / max(1, frame.height)) < 0.35
    }

    private static let context = CIContext(options: [.cacheIntermediates: false])

    static func process(_ data: Data) -> ProcessedArtwork {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return .empty }
        // Version nette limitée à 2000 px : assez pour un écran Retina, pas trop lourde
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2000,
        ]
        let sharp = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) ?? cg
        return ProcessedArtwork(blurred: blur(sharp), sharp: sharp, cutout: cutout(sharp), colors: colors(sharp))
    }

    /// Couleurs seules (pour la page artiste).
    static func colorsOnly(_ data: Data) -> [NSColor] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return [] }
        return colors(cg)
    }

    /// Détoure le sujet de la pochette avec Vision (macOS 14).
    /// Renvoie nil si rien de net n'est trouvé ou si le sujet remplit toute l'image.
    private static func cutout(_ cg: CGImage) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        do {
            try handler.perform([request])
            guard let observation = request.results?.first,
                  !observation.allInstances.isEmpty else { return nil }
            let buffer = try observation.generateMaskedImage(
                ofInstances: observation.allInstances, from: handler, croppedToInstancesExtent: false)
            let image = CIImage(cvPixelBuffer: buffer)
            guard let result = context.createCGImage(image, from: image.extent) else { return nil }
            let coverage = opaqueFraction(result)
            guard coverage > 0.06, coverage < 0.8 else { return nil }
            return result
        } catch {
            return nil
        }
    }

    /// Part de l'image occupée par le sujet.
    private static func opaqueFraction(_ cg: CGImage) -> Double {
        let w = 24, h = 24
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let ok: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return 0 }
        var opaque = 0
        for i in stride(from: 3, to: pixels.count, by: 4) where pixels[i] > 128 { opaque += 1 }
        return Double(opaque) / Double(w * h)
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

    /// Deux couleurs vives tirées de la pochette.
    private static func colors(_ cg: CGImage) -> [NSColor] {
        let w = 32, h = 32
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return [] }

        var weight = [Double](repeating: 0, count: 12)
        var sumH = [Double](repeating: 0, count: 12)
        var sumS = [Double](repeating: 0, count: 12)

        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255, g = Double(pixels[i + 1]) / 255, b = Double(pixels[i + 2]) / 255
            let maxC = max(r, g, b), minC = min(r, g, b)
            let delta = maxC - minC
            let s = maxC == 0 ? 0 : delta / maxC
            guard s > 0.28, maxC > 0.22, delta > 0 else { continue }
            var hue: Double
            if maxC == r { hue = (g - b) / delta }
            else if maxC == g { hue = 2 + (b - r) / delta }
            else { hue = 4 + (r - g) / delta }
            hue = (hue / 6).truncatingRemainder(dividingBy: 1)
            if hue < 0 { hue += 1 }
            let bin = min(11, Int(hue * 12))
            let wgt = s * maxC
            weight[bin] += wgt
            sumH[bin] += hue * wgt
            sumS[bin] += s * wgt
        }

        let ranked = weight.indices.sorted { weight[$0] > weight[$1] }
        guard let first = ranked.first, weight[first] > 0.8 else { return [] }

        func color(_ bin: Int) -> NSColor {
            let hue = sumH[bin] / weight[bin]
            let sat = max(0.6, min(1, sumS[bin] / weight[bin] + 0.1))
            return NSColor(hue: CGFloat(hue), saturation: CGFloat(sat), brightness: 1, alpha: 1)
        }

        let c1 = color(first)
        let second = ranked.dropFirst().first(where: { bin in
            let d = abs(bin - first)
            return min(d, 12 - d) >= 2 && weight[bin] > weight[first] * 0.12
        })
        if let second { return [c1, color(second)] }

        var hue: CGFloat = 0, sat: CGFloat = 0, bri: CGFloat = 0, a: CGFloat = 0
        (c1.usingColorSpace(.sRGB) ?? c1).getHue(&hue, saturation: &sat, brightness: &bri, alpha: &a)
        let c2 = NSColor(hue: (hue + 0.08).truncatingRemainder(dividingBy: 1),
                         saturation: sat, brightness: 1, alpha: 1)
        return [c1, c2]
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
