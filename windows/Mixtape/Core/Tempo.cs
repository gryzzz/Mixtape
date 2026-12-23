using System;
using System.Collections.Generic;

namespace Mixtape.Core
{
    /// <summary>
    /// Fait battre le halo et la pochette 3D sur les paroles : un coup à chaque phrase, un plus léger à chaque mot.
    /// Rien n'est demandé à Internet et le son du PC n'est pas écouté.
    /// Même logique que Tempo.swift côté Mac : garder les deux identiques.
    /// </summary>
    public static class Beat
    {
        public readonly struct Hit
        {
            public Hit(double time, double strength) { Time = time; Strength = strength; }
            public double Time { get; }
            public double Strength { get; }
        }

        /// <summary>Deux coups plus rapprochés que ça (secondes) feraient clignoter l'écran sur un rap rapide.</summary>
        public const double MinGap = 0.28;

        public static List<Hit> Hits(IReadOnlyList<LyricLine> lines)
        {
            var hits = new List<Hit>();
            for (int i = 0; i < (lines?.Count ?? 0); i++)
            {
                double? next = i + 1 < lines.Count ? lines[i + 1].Time : (double?)null;
                var starts = Typewriter.WordStarts(lines[i], next).Starts;
                for (int k = 0; k < starts.Length; k++)
                {
                    double strength = k == 0 ? 1.0 : 0.55;
                    if (hits.Count > 0 && starts[k] - hits[hits.Count - 1].Time < MinGap)
                    {
                        // le début d'une phrase passe avant le dernier mot de la précédente
                        var last = hits[hits.Count - 1];
                        if (strength > last.Strength && starts[k] >= last.Time) hits[hits.Count - 1] = new Hit(starts[k], strength);
                        continue;
                    }
                    hits.Add(new Hit(starts[k], strength));
                }
            }
            return hits;
        }

        /// <summary>Intensité (0 → 1) : montée franche sur le mot, retombée douce. Entre deux passages chantés, une lente respiration.</summary>
        public static double Level(double position, IReadOnlyList<Hit> hits)
        {
            int low = 0, high = hits.Count;
            while (low < high)
            {
                int mid = (low + high) / 2;
                if (hits[mid].Time <= position) low = mid + 1; else high = mid;
            }
            double level = 0;
            // les derniers coups : un petit mot ne coupe pas la retombée d'un coup fort
            for (int i = Math.Max(0, low - 3); i < low; i++)
                level = Math.Max(level, hits[i].Strength * Math.Exp(-(position - hits[i].Time) * 3.2));
            double quiet = low == 0 ? 1 : Math.Min(1, Math.Max(0, (position - hits[low - 1].Time - 1) / 2));
            double breath = 0.35 * quiet * (0.5 - 0.5 * Math.Cos(2 * Math.PI * position / 5.6));
            return Math.Max(level, breath);
        }
    }
}
