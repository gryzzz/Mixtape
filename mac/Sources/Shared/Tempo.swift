import Foundation

/// Fait battre le halo et la pochette 3D sur les paroles : un coup à chaque phrase, un plus léger à chaque mot.
/// Rien n'est demandé à Internet et le son du Mac n'est pas écouté.
/// Même logique que Core/Tempo.cs côté Windows : garder les deux identiques.
enum Beat {
    struct Hit: Equatable {
        var time: Double
        var strength: Double
    }

    /// Deux coups plus rapprochés que ça (secondes) feraient clignoter l'écran sur un rap rapide.
    static let minGap = 0.28

    static func hits(_ lines: [LyricLine]) -> [Hit] {
        var out: [Hit] = []
        for (i, line) in lines.enumerated() {
            let next = i + 1 < lines.count ? lines[i + 1].time : nil
            for (k, time) in Typewriter.wordStarts(line, next: next).starts.enumerated() {
                let strength = k == 0 ? 1.0 : 0.55
                if let last = out.last, time - last.time < minGap {
                    // le début d'une phrase passe avant le dernier mot de la précédente
                    if strength > last.strength, time >= last.time { out[out.count - 1] = Hit(time: time, strength: strength) }
                    continue
                }
                out.append(Hit(time: time, strength: strength))
            }
        }
        return out
    }

    /// Intensité (0 → 1) : montée franche sur le mot, retombée douce. Entre deux passages chantés, une lente respiration.
    static func level(position: Double, hits: [Hit]) -> Double {
        var low = 0, high = hits.count
        while low < high {
            let mid = (low + high) / 2
            if hits[mid].time <= position { low = mid + 1 } else { high = mid }
        }
        var level = 0.0
        // les derniers coups : un petit mot ne coupe pas la retombée d'un coup fort
        for hit in hits[max(0, low - 3)..<low] {
            level = max(level, hit.strength * exp(-(position - hit.time) * 3.2))
        }
        let quiet = low == 0 ? 1 : min(1, max(0, (position - hits[low - 1].time - 1) / 2))
        let breath = 0.35 * quiet * (0.5 - 0.5 * cos(2 * .pi * position / 5.6))
        return max(level, breath)
    }
}
