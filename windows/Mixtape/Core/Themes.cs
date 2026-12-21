using System;
using System.Windows.Media;

namespace Mixtape.Core
{
    /// <summary>Thèmes de couleur du halo et des accents.</summary>
    public static class Themes
    {
        public static readonly string[] All = { "artwork", "neon", "mono", "custom" };

        /// <summary>Couleurs proposées pour « Ma couleur ».</summary>
        public static readonly string[] Presets =
            { "#338CFF", "#00D1B2", "#30D158", "#FFD60A", "#FF9F0A", "#FF375F", "#BF5AF2", "#FFFFFF" };

        public static string Title(string theme) => theme switch
        {
            "neon" => L.T("Néon"),
            "mono" => L.T("Noir et blanc"),
            "custom" => L.T("Ma couleur"),
            _ => L.T("Pochette"),
        };

        public static bool Mono => Settings.Current.ColorTheme == "mono";

        public static Color[] ColorsFor(string theme, Color[] art)
        {
            switch (theme)
            {
                case "neon":
                    return new[] { Color.FromRgb(0, 235, 255), Color.FromRgb(255, 46, 219) };
                case "mono":
                    return new[] { Color.FromRgb(245, 245, 245), Color.FromRgb(158, 158, 158) };
                case "custom":
                    var c = Parse(Settings.Current.CustomColor);
                    return new[] { c, Mix(c, Colors.White, 0.4) };
                default:
                    return art != null && art.Length > 0 ? art : ArtworkService.DefaultColors;
            }
        }

        /// <summary>Couleurs à utiliser maintenant, selon le thème choisi.</summary>
        public static Color[] Current(Color[] art) => ColorsFor(Settings.Current.ColorTheme ?? "artwork", art);

        public static Color Parse(string hex)
        {
            try
            {
                if (ColorConverter.ConvertFromString(hex) is Color c) return c;
            }
            catch { }
            return Color.FromRgb(51, 140, 255);
        }

        private static Color Mix(Color a, Color b, double t) => Color.FromRgb(
            (byte)(a.R + (b.R - a.R) * t), (byte)(a.G + (b.G - a.G) * t), (byte)(a.B + (b.B - a.B) * t));
    }
}
