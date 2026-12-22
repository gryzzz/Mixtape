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

        /// <summary>Plusieurs catalogues : une pochette absente en Belgique existe souvent ailleurs.</summary>
        private static readonly string[] Countries = { "BE", "FR", "US", "GB" };

        /// <summary>
        /// Windows donne des pochettes en 300 px : on cherche la même en 3000 px chez Apple, par l'album puis par le titre.
        /// `like` : la petite pochette déjà reçue. On préfère l'image qui lui ressemble ; sinon la première trouvée
        /// (la vignette de Windows est parfois recadrée ou accompagnée d'un logo).
        /// </summary>
        public static async Task<byte[]> DownloadHdAsync(string artist, string album, string title = null, byte[] like = null)
        {
            try
            {
                var url = await FindHdAsync(artist, album, title, like);
                return url == null ? null : await Http.GetByteArrayAsync(url);
            }
            catch { return null; }
        }

        private static async Task<string> FindHdAsync(string artist, string album, string title, byte[] like)
        {
            if (string.IsNullOrWhiteSpace(artist)) return null;
            var key = (artist + "|" + album + "|" + title).ToLowerInvariant();
            lock (HdCache) if (HdCache.TryGetValue(key, out var cached)) return cached;   // null = déjà cherché, rien

            var titles = LyricsMatch.TitleVariants(title ?? "");
            var artists = LyricsMatch.Artists(artist);
            var steps = new List<(string entity, string term, string country)>();
            if (!string.IsNullOrWhiteSpace(album))
            {
                var name = Clean(album);
                foreach (var c in Countries) steps.Add(("album", artist + " " + (name.Length > 0 ? name : album), c));
            }
            if (!string.IsNullOrWhiteSpace(title))
                foreach (var c in new[] { "BE", "US" }) steps.Add(("song", artist + " " + titles[titles.Count - 1], c));

            var prints = await Task.Run(() => Fingerprints(like));
            string first = null;
            bool complete = true;
            var tried = new HashSet<string>();
            foreach (var (entity, term, country) in steps)
            {
                var found = new List<(int rank, string url)>();
                try
                {
                    var json = await Http.GetStringAsync(
                        $"https://itunes.apple.com/search?term={Uri.EscapeDataString(term)}&entity={entity}&limit=25&country={country}");
                    using var doc = JsonDocument.Parse(json);
                    foreach (var item in doc.RootElement.GetProperty("results").EnumerateArray())
                    {
                        var small = Str(item, "artworkUrl100");
                        if (Sized(small, 3000) == null) continue;
                        if (entity == "album")
                        {
                            var rank = AlbumRank(Str(item, "collectionName"), album);
                            if (rank >= 0 && SameArtist(Str(item, "artistName"), artist)) found.Add((rank, small));
                        }
                        else if (LyricsMatch.ExactTitle(Str(item, "trackName"), titles) && LyricsMatch.SameArtist(Str(item, "artistName"), artists))
                            found.Add((0, small));
                    }
                }
                catch { complete = false; continue; }   // réseau : on réessaiera la prochaine fois

                foreach (var (_, small) in found.OrderBy(f => f.rank).Take(4))
                {
                    if (tried.Count >= 8 || !tried.Add(small)) continue;
                    var hd = Sized(small, 3000);
                    first ??= hd;
                    if (prints.Count > 0 && !await LooksLikeAsync(Sized(small, 200), prints)) continue;
                    lock (HdCache) HdCache[key] = hd;
                    return hd;
                }
            }
            if (complete || first != null) lock (HdCache) HdCache[key] = first;
            return first;
        }

        private static async Task<bool> LooksLikeAsync(string preview, List<byte[]> prints)
        {
            try
            {
                var data = await Http.GetByteArrayAsync(preview);
                return await Task.Run(() => Fingerprints(data).Any(f => prints.Any(p => Distance(p, f) < 0.12)));
            }
            catch { return false; }
        }

        // ── Choix du bon résultat (fonctions pures, testées) ────────

        /// <summary>L'adresse donnée par Apple, à une autre taille (null : adresse inattendue).</summary>
        public static string Sized(string address, int side) =>
            address != null && address.Contains("100x100bb") ? address.Replace("100x100bb", side + "x" + side + "bb") : null;

        /// <summary>0 : même nom exact, 1 : même album sans « (Deluxe) » ni « - Single », 2 : même début, -1 : un autre album.</summary>
        public static int AlbumRank(string found, string wanted)
        {
            string exactFound = Normalize(found), exactWanted = Normalize(wanted);
            if (exactFound.Length == 0 || exactWanted.Length == 0) return -1;
            if (exactFound == exactWanted) return 0;
            string f = Normalize(Clean(found)), w = Normalize(Clean(wanted));
            if (f.Length == 0 || w.Length == 0) return -1;
            if (f == w) return 1;
            // noms courts (« Love », « 30 ») : trop d'albums commencent pareil
            return Math.Min(f.Length, w.Length) >= 5
                   && (f.StartsWith(w, StringComparison.Ordinal) || w.StartsWith(f, StringComparison.Ordinal)) ? 2 : -1;
        }

        public static bool SameArtist(string found, string wanted)
        {
            string f = Normalize(found), w = Normalize(wanted);
            if (f.Length == 0 || w.Length == 0) return false;
            return f == w || (Math.Min(f.Length, w.Length) >= 3 && (f.Contains(w) || w.Contains(f)));
        }

        private const int PrintSide = 24;

        /// <summary>
        /// Résumés 24 × 24 de la pochette : entière, et sans la bande du bas (Spotify ajoute parfois son logo
        /// sous l'image donnée à Windows). Vide : illisible, ou pas carrée (vignette de vidéo).
        /// </summary>
        private static List<byte[]> Fingerprints(byte[] data)
        {
            var list = new List<byte[]>();
            try
            {
                if (data == null || data.Length == 0) return list;
                var src = new FormatConvertedBitmap(Decode(data, 300), PixelFormats.Bgra32, null, 0);
                int w = src.PixelWidth, h = src.PixelHeight;
                if (SquareCrop(w, h) != null) return list;
                var px = new byte[w * h * 4];
                src.CopyPixels(px, w * 4, 0);
                list.Add(Shrink(px, w, h, 0, 0, Math.Min(w, h)));
                list.Add(Shrink(px, w, h, (int)(w * 0.11), 0, (int)(Math.Min(w, h) * 0.78)));
            }
            catch { list.Clear(); }
            return list;
        }

        /// <summary>Moyenne des couleurs d'un carré de l'image, en 24 × 24 (BGR).</summary>
        public static byte[] Shrink(byte[] bgra, int w, int h, int left, int top, int side)
        {
            var o = new byte[PrintSide * PrintSide * 3];
            for (int gy = 0; gy < PrintSide; gy++)
                for (int gx = 0; gx < PrintSide; gx++)
                {
                    int x0 = left + gx * side / PrintSide, x1 = Math.Min(w, Math.Max(x0 + 1, left + (gx + 1) * side / PrintSide));
                    int y0 = top + gy * side / PrintSide, y1 = Math.Min(h, Math.Max(y0 + 1, top + (gy + 1) * side / PrintSide));
                    int b = 0, g = 0, r = 0, c = 0;
                    for (int y = y0; y < y1; y++)
                        for (int x = x0; x < x1; x++) { int i = (y * w + x) * 4; b += bgra[i]; g += bgra[i + 1]; r += bgra[i + 2]; c++; }
                    if (c == 0) continue;
                    int k = (gy * PrintSide + gx) * 3;
                    o[k] = (byte)(b / c); o[k + 1] = (byte)(g / c); o[k + 2] = (byte)(r / c);
                }
            return o;
        }

        /// <summary>Écart moyen entre deux résumés (0 = identiques, 1 = opposés).</summary>
        public static double Distance(byte[] a, byte[] b)
        {
            if (a == null || b == null || a.Length != b.Length || a.Length == 0) return 1;
            long sum = 0;
            for (int i = 0; i < a.Length; i++) sum += Math.Abs(a[i] - b[i]);
            return sum / (double)a.Length / 255;
        }

        /// <summary>Le carré du milieu si l'image n'est pas carrée (vignette 16:9 d'un site vidéo), sinon null.</summary>
        public static System.Windows.Int32Rect? SquareCrop(int width, int height)
        {
            if (width <= 0 || height <= 0 || Math.Abs(width - height) * 100 <= 3 * Math.Max(width, height)) return null;
            int side = Math.Min(width, height);
            return new System.Windows.Int32Rect((width - side) / 2, (height - side) / 2, side, side);
        }

        private const int SmallSide = 1200;

        /// <summary>Agrandissement d'une petite pochette : jamais plus de 2 fois, 1 = inchangée.</summary>
        public static double Enlargement(int side) =>
            side < 100 || side >= SmallSide ? 1 : Math.Min(2, SmallSide / (double)side);

        /// <summary>Accentuation légère (masque flou 5 × 5) d'une image BGRA. La transparence ne change pas.</summary>
        public static void Sharpen(byte[] bgra, int w, int h, double amount)
        {
            const int r = 2;
            var line = new int[w * h];
            for (int ch = 0; ch < 3; ch++)
            {
                for (int y = 0; y < h; y++)
                    for (int x = 0; x < w; x++)
                    {
                        int s = 0;
                        for (int k = -r; k <= r; k++) s += bgra[(y * w + Math.Max(0, Math.Min(w - 1, x + k))) * 4 + ch];
                        line[y * w + x] = s;
                    }
                for (int y = 0; y < h; y++)
                    for (int x = 0; x < w; x++)
                    {
                        int s = 0;
                        for (int k = -r; k <= r; k++) s += line[Math.Max(0, Math.Min(h - 1, y + k)) * w + x];
                        int i = (y * w + x) * 4 + ch;
                        double v = bgra[i] + amount * (bgra[i] - s / 25.0);
                        bgra[i] = (byte)Math.Max(0, Math.Min(255, Math.Round(v)));
                    }
            }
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
                var (width, height) = Size(data);
                var crop = SquareCrop(width, height);
                int side = Math.Min(width, height);
                // la hauteur d'un grand écran ; jamais agrandi ici (une petite pochette passe par Enhance)
                int keep = Math.Min(side, UI.Perf.Light ? 1400 : 2160);
                var sharp = Enhance(Square(Decode(data, (int)Math.Round(keep * (double)width / side))));
                var blurred = Blur(Square(Decode(data, crop == null ? BlurSize : (int)Math.Round(BlurSize * (double)width / side))));
                var tiny = Square(Decode(data, crop == null ? 32 : 32 * width / side));
                if (IsLogo(Pixels(tiny))) return null;   // logo de l'app de musique envoyé à la place de la pochette
                BitmapSource maskInput = null;
                try
                {
                    maskInput = crop == null ? DecodeSquare(data, SubjectCutout.ModelSize)
                        : Scaled(sharp, SubjectCutout.ModelSize / (double)sharp.PixelWidth);
                }
                catch { }
                return new ArtworkResult
                {
                    Sharp = sharp, Blurred = blurred, Colors = ExtractColors(tiny),
                    // image recadrée : son masque n'est pas celui de l'image entière
                    Key = Convert.ToHexString(System.Security.Cryptography.SHA1.HashData(data)) + (crop == null ? "" : "c"),
                    MaskInput = maskInput,
                };
            }
            catch { return null; }
        }

        /// <summary>
        /// Spotify envoie parfois son logo, sur fond transparent, avant la vraie image (ou pendant une pub).
        /// Une pochette d'album n'est jamais transparente : au-delà de 5 % de pixels vides, ce n'en est pas une.
        /// </summary>
        public static bool IsLogo(byte[] bgra)
        {
            int empty = 0;
            for (int i = 3; i < bgra.Length; i += 4) if (bgra[i] < 128) empty++;
            return empty * 20 > bgra.Length / 4;
        }

        private static byte[] Pixels(BitmapSource src)
        {
            var bgra = new FormatConvertedBitmap(src, PixelFormats.Bgra32, null, 0);
            var px = new byte[bgra.PixelWidth * bgra.PixelHeight * 4];
            bgra.CopyPixels(px, bgra.PixelWidth * 4, 0);
            return px;
        }

        private static (int width, int height) Size(byte[] data)
        {
            var frame = BitmapDecoder.Create(new MemoryStream(data), BitmapCreateOptions.DelayCreation, BitmapCacheOption.None).Frames[0];
            return (frame.PixelWidth, frame.PixelHeight);
        }

        private static BitmapSource Square(BitmapSource src)
        {
            var crop = SquareCrop(src.PixelWidth, src.PixelHeight);
            if (crop == null) return src;
            var c = new CroppedBitmap(src, crop.Value);
            c.Freeze();
            return c;
        }

        private static BitmapSource Scaled(BitmapSource src, double factor)
        {
            var t = new TransformedBitmap(src, new ScaleTransform(factor, factor));
            t.Freeze();
            return t;
        }

        /// <summary>Petite pochette (pas trouvée en HD) : agrandie une fois et légèrement accentuée.</summary>
        private static BitmapSource Enhance(BitmapSource src)
        {
            double f = Enlargement(Math.Min(src.PixelWidth, src.PixelHeight));
            if (f <= 1) return src;
            var big = new FormatConvertedBitmap(Scaled(src, f), PixelFormats.Bgra32, null, 0);
            int w = big.PixelWidth, h = big.PixelHeight;
            var px = new byte[w * h * 4];
            big.CopyPixels(px, w * 4, 0);
            Sharpen(px, w, h, 0.45);
            var o = BitmapSource.Create(w, h, 96, 96, PixelFormats.Bgra32, null, px, w * 4);
            o.Freeze();
            return o;
        }

        /// <summary>
        /// Côté de la pochette floue. Avant, c'était une image de 40 pixels étirée sur tout l'écran : on voyait
        /// des marches d'escalier. Un vrai flou garde des dégradés lisses, même en 4K.
        /// </summary>
        private const int BlurSize = 240;

        /// <summary>Même rendu que sur Mac : flou gaussien (3 passes), couleurs un peu plus vives, un peu plus sombre.</summary>
        private static BitmapSource Blur(BitmapSource src)
        {
            var bgra = new FormatConvertedBitmap(src, PixelFormats.Bgra32, null, 0);
            int w = bgra.PixelWidth, h = bgra.PixelHeight;
            var px = new byte[w * h * 4];
            bgra.CopyPixels(px, w * 4, 0);
            Soften(px, w, h, Math.Max(1, (int)Math.Round(w / 60.0)));
            var o = BitmapSource.Create(w, h, 96, 96, PixelFormats.Bgr32, null, px, w * 4);
            o.Freeze();
            return o;
        }

        /// <summary>Flou de rayon `r` puis saturation × 1,35 et légère baisse de lumière (pixels BGRA, sur place).</summary>
        public static void Soften(byte[] px, int w, int h, int r)
        {
            var c = new float[3][];
            for (int k = 0; k < 3; k++)
            {
                var a = new float[w * h];
                for (int i = 0; i < a.Length; i++) a[i] = px[i * 4 + k];
                for (int pass = 0; pass < 3; pass++)
                {
                    a = BoxLine(a, w, h, r, 1, w);   // lignes
                    a = BoxLine(a, h, w, r, w, 1);   // colonnes
                }
                c[k] = a;
            }
            for (int i = 0; i < w * h; i++)
            {
                float gray = 0.0722f * c[0][i] + 0.7152f * c[1][i] + 0.2126f * c[2][i];
                for (int k = 0; k < 3; k++)
                    px[i * 4 + k] = (byte)Math.Max(0, Math.Min(255, gray + (c[k][i] - gray) * 1.35f - 8f + 0.5f));
                px[i * 4 + 3] = 255;
            }
        }

        /// <summary>Moyenne glissante le long d'une direction ; les bords sont prolongés.</summary>
        private static float[] BoxLine(float[] a, int length, int lines, int r, int step, int next)
        {
            var o = new float[a.Length];
            float k = 1f / (2 * r + 1);
            for (int l = 0; l < lines; l++)
            {
                int start = l * next;
                float At(int i) => a[start + Math.Max(0, Math.Min(length - 1, i)) * step];
                float sum = 0;
                for (int i = -r; i <= r; i++) sum += At(i);
                for (int i = 0; i < length; i++)
                {
                    o[start + i * step] = sum * k;
                    sum += At(i + r + 1) - At(i - r);
                }
            }
            return o;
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
