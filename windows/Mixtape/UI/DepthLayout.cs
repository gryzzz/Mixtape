using System;
using System.Windows;

namespace Mixtape.UI
{
    /// <summary>
    /// Placement de la scène « horloge derrière l'artiste ».
    /// Copie de DepthStage.layout (mac/Sources/Shared/Visuals.swift) : si le cadrage change côté Mac,
    /// il suffit de reporter les mêmes nombres ici. Tout est en unités WPF, origine en haut à gauche.
    /// </summary>
    public static class DepthLayout
    {
        public struct Result
        {
            /// <summary>Côté de la pochette carrée affichée, et son coin haut gauche.</summary>
            public double Size, X, Y;
            /// <summary>Taille de l'horloge (taille de police des chiffres) et son centre.</summary>
            public double Clock, ClockX, ClockY;
            /// <summary>Point d'appui horizontal de la « respiration » (0…1 de la largeur).</summary>
            public double AnchorX;
        }

        /// <summary>Part de la largeur laissée à la scène ; les paroles prennent l'autre moitié.</summary>
        public const double StageWidth = 0.5;

        /// <summary>Place l'artiste sur un tiers de l'écran et sa tête juste sous le haut de l'horloge.</summary>
        /// <param name="s">Cadre de l'artiste dans la pochette (0…1).</param>
        /// <param name="left">Artiste à gauche (sinon à droite, paroles à gauche : le cas par défaut).</param>
        public static Result Compute(double W, double H, Rect s, bool left = false)
        {
            double clock = Math.Min(0.24 * H, 0.28 * W);
            // taille selon le cadrage de la pochette : l'artiste occupe ~80 % de la hauteur
            // (un gros plan est réduit, un plan large est agrandi), sans prendre plus de la moitié de la largeur
            double size = 0.8 * H / Math.Max(0.25, s.Height);
            size = Math.Min(size, 0.5 * W / Math.Max(0.2, s.Width));
            size = Math.Min(Math.Max(size, 0.75 * H), 1.7 * H);
            double anchor = left ? 0.3 : 0.7;
            double midX = s.X + s.Width / 2;
            double x = anchor * W - midX * size;
            // l'horloge en haut, la tête passe devant son tiers bas
            double clockY = 0.05 * H + clock * 0.55;
            double headTarget = clockY + clock * 0.12;
            double y = headTarget - s.Y * size;
            // jamais de vide sous l'artiste : la pochette touche le bas de l'écran
            y = Math.Max(y, H - size);
            y = Math.Min(y, H * 0.35);
            double headTop = y + s.Y * size;
            double finalClockY = Math.Min(clockY, headTop - clock * 0.05 + clock * 0.4);
            return new Result
            {
                Size = size, X = x, Y = y,
                Clock = clock, ClockX = anchor * W,
                ClockY = Math.Max(0.05 * H + clock * 0.5, finalClockY),
                AnchorX = midX,
            };
        }
    }
}
