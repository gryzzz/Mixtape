using System;
using System.Collections.Generic;

namespace Mixtape.Core
{
    /// <summary>
    /// Quelle ligne montrer dans la fenêtre « Toutes les paroles ».
    /// Même logique que LyricsFollow côté Mac : garder les deux identiques.
    /// </summary>
    public static class LyricsFollow
    {
        /// <summary>Une pause plus courte que ça (secondes) ne mérite pas une ligne vide.</summary>
        public const double ShortBreak = 5;

        /// <summary>
        /// Lignes à afficher : sans les vides du début et de la fin, ni les pauses courtes.
        /// Une vraie pause musicale reste, avec un texte vide (dessinée « ♪ »).
        /// </summary>
        public static List<LyricLine> Rows(IReadOnlyList<LyricLine> lines)
        {
            static bool Empty(LyricLine l) => string.IsNullOrWhiteSpace(l.Text);
            var rows = new List<LyricLine>();
            if (lines == null) return rows;
            int last = lines.Count - 1;
            while (last >= 0 && Empty(lines[last])) last--;
            for (int i = 0; i <= last; i++)
            {
                if (!Empty(lines[i])) { rows.Add(lines[i]); continue; }
                if (rows.Count == 0 || Empty(rows[rows.Count - 1])) continue;
                // la pause dure jusqu'à la prochaine ligne chantée
                int next = i;
                while (Empty(lines[next])) next++;
                if (lines[next].Time - lines[i].Time >= ShortBreak) rows.Add(lines[i]);
            }
            return rows;
        }

        /// <summary>Numéro de la ligne chantée maintenant ; -1 avant la première.</summary>
        public static int Current(IReadOnlyList<LyricLine> rows, double position)
        {
            int low = 0, high = rows.Count;
            while (low < high)
            {
                int mid = (low + high) / 2;
                if (rows[mid].Time <= position) low = mid + 1; else high = mid;
            }
            return low - 1;
        }

        /// <summary>Où avancer la chanson pour que cette ligne s'allume tout de suite.</summary>
        // 2 centièmes de plus : sinon un arrondi laisserait la ligne d'avant allumée
        public static double SeekTo(LyricLine line, double shift) =>
            Math.Max(0, line.Time - LyricsClock.Lead - shift + 0.02);

        /// <summary>Taille du texte selon la largeur de la fenêtre : on l'agrandit, les paroles grandissent.</summary>
        public static double FontSize(double width) => Math.Min(40, Math.Max(17, width / 16));
    }
}
