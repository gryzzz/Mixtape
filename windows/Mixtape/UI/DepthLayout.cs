using System;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>
    /// Placement de la scène « horloge derrière l'artiste » — fonction pure, copie de
    /// DepthStage.layout(W:H:depth:side:) (mac/Sources/Shared/Visuals.swift). Si le cadrage change
    /// côté Mac, il suffit de reporter les mêmes nombres ici. Unités WPF, origine en haut à gauche ;
    /// mesures de pochette en 0…1.
    ///
    /// Tout est calculé comme si l'artiste allait à DROITE ; pour la gauche, on retourne la géométrie
    /// de la pochette (u → 1 − u), on calcule, puis on retourne le résultat (positions seulement).
    /// 1. Horloge : taille c = min(0,24 H ; 0,28 W), largeur ≈ 2,2 c ; chiffres de 0,30 c à 1,00 c sous le haut.
    /// 2. Ligne visée T : le haut de la tête cache le bas des chiffres (≈ 38 %).
    /// 3. Tête coupée par le haut de la pochette : fondu du haut de 13 %, coupe descendue de 0,35 × ce fondu.
    /// 4. Taille : le bas de la pochette touche le bas de l'écran, bornée (0,6 H…1,8 H, visage ≤ 0,40 H,
    ///    largeur de l'artiste ≤ 0,56 W s'il ne touche aucun côté).
    /// 5. Vertical : pas de vide sous l'artiste coupé en bas ; pieds au-dessus de 0,98 H sinon ; l'horloge suit la tête.
    /// 6. Horizontal : tête vers 0,70 W, sans déborder sur les paroles ; horloge centrée sur la tête.
    /// 7. Sécurité : si l'artiste cache plus de 30 % des chiffres, l'horloge remonte puis la pochette descend.
    /// 8. Fondus des coupes visibles à l'écran (haut 13 %, côtés 16 %, bas 12 %) ; pochette floue 22 %.
    /// 9. Lisibilité : voile derrière l'horloge, pochette floue assombrie, ombre côté paroles.
    /// </summary>
    public static class DepthLayout
    {
        /// <summary>Fondus sur les bords de la pochette (en fraction de sa taille, 0 = bord net).</summary>
        public struct Edges
        {
            public double Top, Left, Right, Bottom;
            public bool Same(Edges o) => Top == o.Top && Left == o.Left && Right == o.Right && Bottom == o.Bottom;
        }

        public struct Result
        {
            /// <summary>Côté et position de la pochette à l'écran.</summary>
            public double Size, X, Y;
            /// <summary>Taille de l'horloge (taille de police), son centre horizontal, le haut de la vue, sa largeur estimée.</summary>
            public double Clock, ClockX, ClockTop, ClockWidth;
            /// <summary>Centre de la tête dans la pochette (0…1), pour l'ancrage de la respiration.</summary>
            public double FocusX;
            /// <summary>Fondus de l'artiste et de la pochette nette / de la pochette floue.</summary>
            public Edges CutEdges, SoftEdges;
            /// <summary>Voile derrière l'horloge, assombrissement de la pochette floue, ombre côté paroles.</summary>
            public double Veil, Dim, Shade;
        }

        /// <summary>Part de la largeur laissée à la scène ; les paroles prennent l'autre moitié.</summary>
        public const double StageWidth = 0.5;

        private static double Clamp(double v, double a, double b) => Math.Max(a, Math.Min(b, v));

        public static Result Compute(double W, double H, DepthArt d, bool left = false)
        {
            bool mirror = left;
            var sub = d.Subject;
            // géométrie de la pochette vue « artiste à droite »
            double sx0 = mirror ? 1 - sub.Right : sub.Left;
            double sx1 = mirror ? 1 - sub.Left : sub.Right;
            double sy1 = sub.Bottom;
            double fx = mirror ? 1 - d.FocusX : d.FocusX;
            bool tL = mirror ? d.TouchesRight : d.TouchesLeft;
            bool tR = mirror ? d.TouchesLeft : d.TouchesRight;
            bool Covers(double u, double v) => d.Covers(mirror ? 1 - u : u, v);
            double? Lum(double u, double v) => d.Luminance(mirror ? 1 - u : u, v);

            // 1-2. horloge et ligne visée
            double c = Math.Min(0.24 * H, 0.28 * W);
            double clockW = 2.2 * c;
            double top0 = 0.045 * H;
            double T = top0 + 0.30 * c + 0.62 * 0.70 * c;

            // 3. tête coupée
            double fadeTop = d.TouchesTop ? 0.13 : 0;
            double lift = d.HeadCut ? 0.35 * fadeTop : 0;
            double ht = d.HeadTop;

            // 4. taille
            double hi = 1.8 * H;
            if (d.FaceHeight > 0) hi = Math.Min(hi, 0.40 * H / d.FaceHeight);
            if (!(tL || tR)) hi = Math.Min(hi, 0.56 * W / Math.Max(0.05, sx1 - sx0));
            double S = Clamp((H - T) / Math.Max(0.2, 1 - ht + lift), 0.6 * H, Math.Max(0.6 * H, hi));

            // 5. vertical
            double y = T - (ht - lift) * S;
            if (d.TouchesBottom && y + S < H) y = H - S;
            if (!d.TouchesBottom && y + sy1 * S > H - 0.02 * H) y = H - 0.02 * H - sy1 * S;
            double headScreen = y + (ht - lift) * S;
            double top = Clamp(top0 + headScreen - T, top0, 0.16 * H);

            // 6. horizontal
            double lo = tL ? 0 : 0.46 * W + (fx - sx0) * S;
            double want = 0.70 * W;
            if (tR) want = Math.Max(want, W - (sx1 - fx) * S);
            double faceX = Math.Max(want, lo);
            faceX = Math.Min(faceX, Math.Min(W - 0.5 * d.HeadWidth * S - 0.03 * W, 0.80 * W));
            faceX = Math.Max(faceX, 0.55 * W);
            double x = faceX - fx * S;
            double clockX = Clamp(faceX, 0.5 * W + 0.5 * clockW, W - 0.5 * clockW - 0.03 * W);

            // 7. l'horloge ne doit pas être trop cachée
            double Hidden()
            {
                int hid = 0, total = 0;
                for (int i = 0; i < 8; i++)
                    for (int j = 0; j < 4; j++)
                    {
                        double px = clockX - clockW * 0.45 + clockW * 0.9 * (i + 0.5) / 8;
                        double py = top + 0.30 * c + 0.70 * c * (j + 0.5) / 4;
                        total++;
                        if (Covers((px - x) / S, (py - y) / S)) hid++;
                    }
                return hid / (double)total;
            }
            for (int k = 0; k < 12 && Hidden() > 0.3; k++)
            {
                if (top > 0.03 * H) top -= 0.02 * H; else y += 0.02 * H;
            }

            // 8. fondus
            var cut = new Edges
            {
                Top = d.TouchesTop && y > -0.02 * H ? fadeTop : 0,
                Left = tL && x > -0.02 * W ? 0.16 : 0,
                Right = tR && x + S < W + 0.02 * W ? 0.16 : 0,
                Bottom = d.TouchesBottom && y + S >= H - 2 ? 0 : 0.12,
            };
            var soft = new Edges { Top = 0.22, Left = 0.22, Right = 0.22, Bottom = y + S >= H - 2 ? 0 : 0.22 };

            // 9. lisibilité
            double sum = 0;
            for (int i = 0; i < 6; i++)
                for (int j = 0; j < 3; j++)
                {
                    double px = clockX - clockW / 2 + clockW * (i + 0.5) / 6;
                    double py = top + 0.30 * c + 0.70 * c * (j + 0.5) / 3;
                    sum += Lum((px - x) / S, (py - y) / S) ?? d.MeanLum * 0.7;
                }
            double veil = Clamp((sum / 18 - 0.35) * 1.1, 0, 0.5);
            double dim = Clamp((d.MeanLum - 0.5) * 0.7, 0, 0.3);
            double shade = 0.45 + Clamp((d.MeanLum - 0.45) / 0.4, 0, 1) * 0.3;

            // retour à gauche si besoin
            double finalX = x, finalClockX = clockX;
            if (mirror)
            {
                finalX = W - x - S;
                finalClockX = W - clockX;
                (cut.Left, cut.Right) = (cut.Right, cut.Left);
                (soft.Left, soft.Right) = (soft.Right, soft.Left);
            }
            return new Result
            {
                Size = S, X = finalX, Y = y,
                Clock = c, ClockX = finalClockX, ClockTop = top, ClockWidth = clockW,
                FocusX = d.FocusX, CutEdges = cut, SoftEdges = soft,
                Veil = veil, Dim = dim, Shade = shade,
            };
        }
    }
}
