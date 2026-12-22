using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace Mixtape.Core
{
    public sealed class ArtworkResult
    {
        public BitmapSource Sharp;
        public BitmapSource Blurred;
        public Color[] Colors = Array.Empty<Color>();

        // ── Scène « horloge derrière l'artiste » ──
        /// <summary>Empreinte de l'image : clé du cache du détourage.</summary>
        public string Key;
        /// <summary>Pochette en 320 × 320 pour le modèle de détourage.</summary>
        public BitmapSource MaskInput;
        /// <summary>Morceau auquel appartient cette pochette.</summary>
        public string TrackId;
        /// <summary>Images de la scène (null : pas d'artiste détouré, ou pas encore calculé).</summary>
        public DepthArt Depth;
        public bool DepthDone, DepthPending;
    }

    public static class ArtworkService
    {
        public static readonly Color[] DefaultColors =
        {
            Color.FromRgb(255, 31, 71),
            Color.FromRgb(255, 64, 158),
        };

        private static readonly HttpClient Http = new HttpClient { Timeout = TimeSpan.FromSeconds(10) };
        private static readonly Dictionary<string, string> HdCache = new Dictionary<string, string>();

        /// <summary>Spotify donne des pochettes en 300 px : on cherche la même en 3000 px chez Apple.</summary>
        public static async Task<byte[]> DownloadHdAsync(string artist, string album, string title = null)
        {
            try
            {
                // Les lecteurs web ne donnent souvent pas l'album : on cherche alors par le titre
                var url = await FindHdUrlAsync(artist, album) ?? await FindHdByTitleAsync(artist, title);
                if (url == null) return null;
                return await Http.GetByteArrayAsync(url);
            }
            catch { return null; }
        }

        private static async Task<string> FindHdByTitleAsync(string artist, string title)
        {
            if (string.IsNullOrWhiteSpace(artist) || string.IsNullOrWhiteSpace(title)) return null;
            var key = (artist + "|titre|" + title).ToLowerInvariant();
            if (HdCache.TryGetValue(key, out var cached)) return cached;
            var titles = LyricsMatch.TitleVariants(title);
            var artists = LyricsMatch.Artists(artist);
            foreach (var country in new[] { "BE", "US" })
            {
                try
                {
                    var term = Uri.EscapeDataString(artist + " " + titles[titles.Count - 1]);
                    var json = await Http.GetStringAsync(
                        $"https://itunes.apple.com/search?term={term}&entity=song&limit=15&country={country}");
                    using var doc = JsonDocument.Parse(json);
                    foreach (var item in doc.RootElement.GetProperty("results").EnumerateArray())
                    {
                        var small = Str(item, "artworkUrl100");
                        if (small.Length == 0 || !LyricsMatch.SameTitle(Str(item, "trackName"), titles)
                            || !LyricsMatch.SameArtist(Str(item, "artistName"), artists)) continue;
                        var hd = small.Replace("100x100bb", "3000x3000bb");
                        HdCache[key] = hd;
                        return hd;
                    }
                }
                catch { }
            }
            return null;
        }

        private static async Task<string> FindHdUrlAsync(string artist, string album)
        {
            if (string.IsNullOrWhiteSpace(album)) return null;
            var key = (artist + "|" + album).ToLowerInvariant();
            if (HdCache.TryGetValue(key, out var cached)) return cached;

            foreach (var country in new[] { "BE", "FR", "US" })
            {
                try
                {
                    var term = Uri.EscapeDataString(artist + " " + Clean(album));
                    var json = await Http.GetStringAsync(
                        $"https://itunes.apple.com/search?term={term}&entity=album&limit=15&country={country}");
                    using var doc = JsonDocument.Parse(json);
                    var wantedAlbum = Normalize(Clean(album));
                    var wantedArtist = Normalize(artist);
                    foreach (var item in doc.RootElement.GetProperty("results").EnumerateArray())
                    {
                        var a = Normalize(Clean(Str(item, "collectionName")));
                        var ar = Normalize(Str(item, "artistName"));
                        bool albumOk = a.Length > 0 && (a == wantedAlbum || a.Contains(wantedAlbum) || wantedAlbum.Contains(a));
                        bool artistOk = ar.Contains(wantedArtist) || wantedArtist.Contains(ar);
                        var small = Str(item, "artworkUrl100");
                        if (albumOk && artistOk && small.Length > 0)
                        {
                            var hd = small.Replace("100x100bb", "3000x3000bb");
                            HdCache[key] = hd;
                            return hd;
                        }
                    }
                }
                catch { }
            }
            return null;
        }

        private static string Str(JsonElement e, string name) =>
            e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? "" : "";

        private static string Clean(string s)
        {
            var t = Regex.Replace(s ?? "", @"\s*[\(\[][^\)\]]*[\)\]]", "");
            t = Regex.Replace(t, @"\s+-\s+.*$", "");
            return t.Trim();
        }

        private static string Normalize(string s)
        {
            var d = (s ?? "").Normalize(NormalizationForm.FormD);
            var sb = new StringBuilder();
            foreach (var ch in d)
            {
                if (CharUnicodeInfo.GetUnicodeCategory(ch) == UnicodeCategory.NonSpacingMark) continue;
                if (char.IsLetterOrDigit(ch)) sb.Append(char.ToLowerInvariant(ch));
            }
            return sb.ToString();
        }

        /// <summary>Prépare la pochette nette, une version floue (très petite, étirée) et deux couleurs.</summary>
        public static ArtworkResult Process(byte[] data)
        {
            if (data == null || data.Length == 0) return null;
            try
            {
                var sharp = Decode(data, 1600);
                var blurred = Decode(data, 40);
                var tiny = Decode(data, 32);
                BitmapSource maskInput = null;
                try { maskInput = DecodeSquare(data, SubjectCutout.ModelSize); } catch { }
                return new ArtworkResult
                {
                    Sharp = sharp, Blurred = blurred, Colors = ExtractColors(tiny),
                    Key = Convert.ToHexString(System.Security.Cryptography.SHA1.HashData(data)),
                    MaskInput = maskInput,
                };
            }
            catch { return null; }
        }

        private static BitmapSource Decode(byte[] data, int width)
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.StreamSource = new MemoryStream(data);
            bmp.DecodePixelWidth = width;
            bmp.EndInit();
            bmp.Freeze();
            return bmp;
        }

        /// <summary>Image étirée en carré (taille d'entrée du modèle de détourage).</summary>
        private static BitmapSource DecodeSquare(byte[] data, int size)
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.StreamSource = new MemoryStream(data);
            bmp.DecodePixelWidth = size;
            bmp.DecodePixelHeight = size;
            bmp.EndInit();
            bmp.Freeze();
            return bmp;
        }

        private static Color[] ExtractColors(BitmapSource src)
        {
            var bgra = new FormatConvertedBitmap(src, PixelFormats.Bgra32, null, 0);
            int w = bgra.PixelWidth, h = bgra.PixelHeight;
            var pixels = new byte[w * h * 4];
            bgra.CopyPixels(pixels, w * 4, 0);
            return ColorsOf(pixels);
        }

        /// <summary>Blanc et argent : couleurs d'une image grise (ou presque).</summary>
        public static readonly Color[] Silver = { Color.FromRgb(242, 242, 247), Color.FromRgb(168, 171, 181) };

        /// <summary>
        /// Deux couleurs fidèles à l'image (pixels BGRA). Même formule que sur Mac : chaque pixel compte
        /// selon sa couleur réelle, la saturation reste proche de l'original et aucune teinte n'est inventée.
        /// Image grise : blanc et argent. Jamais de tableau vide.
        /// </summary>
        public static Color[] ColorsOf(byte[] bgra)
        {
            var weight = new double[12];
            var sumH = new double[12];
            var sumS = new double[12];
            int total = (bgra?.Length ?? 0) / 4, colored = 0;
            double sum = 0;
            for (int p = 0; p < total; p++)
            {
                int i = p * 4;
                double b = bgra[i] / 255.0, g = bgra[i + 1] / 255.0, r = bgra[i + 2] / 255.0;
                double max = Math.Max(r, Math.Max(g, b)), chroma = max - Math.Min(r, Math.Min(g, b));
                double s = max <= 0 ? 0 : chroma / max;
                if (s <= 0.22 || chroma <= 0.10) continue;
                double hue;
                if (max == r) hue = (g - b) / chroma;
                else if (max == g) hue = 2 + (b - r) / chroma;
                else hue = 4 + (r - g) / chroma;
                hue /= 6;
                if (hue < 0) hue += 1;
                int bin = Math.Min(11, (int)(hue * 12));
                double k = Math.Pow(chroma, 1.5);
                weight[bin] += k;
                sumH[bin] += hue * k;
                sumS[bin] += s * k;
                sum += k;
                colored++;
            }
            if (colored == 0 || colored < total * 0.04 || sum < total * 0.004) return new[] { Silver[0], Silver[1] };

            Color ColorOf(int bin, double k = 1) =>
                FromHsv(sumH[bin] / weight[bin], Math.Min(1, Math.Max(0.4, sumS[bin] / weight[bin] * 1.1)) * k, 1);

            var ranked = Enumerable.Range(0, 12).OrderByDescending(i => weight[i]).ToList();
            int first = ranked[0];
            foreach (var bin in ranked.Skip(1))
            {
                int d = Math.Abs(bin - first);
                if (Math.Min(d, 12 - d) >= 2 && weight[bin] > weight[first] * 0.2)
                    return new[] { ColorOf(first), ColorOf(bin) };
            }
            return new[] { ColorOf(first), ColorOf(first, 0.55) };
        }

        public static Color FromHsv(double h, double s, double v)
        {
            h = (h % 1 + 1) % 1 * 6;
            int i = (int)Math.Floor(h);
            double f = h - i, p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f));
            double r, g, b;
            switch (i)
            {
                case 0: r = v; g = t; b = p; break;
                case 1: r = q; g = v; b = p; break;
                case 2: r = p; g = v; b = t; break;
                case 3: r = p; g = q; b = v; break;
                case 4: r = t; g = p; b = v; break;
                default: r = v; g = p; b = q; break;
            }
            return Color.FromRgb((byte)(r * 255), (byte)(g * 255), (byte)(b * 255));
        }
    }
}
