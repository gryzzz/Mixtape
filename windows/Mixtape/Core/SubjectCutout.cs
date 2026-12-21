using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.ML.OnnxRuntime;
using Microsoft.ML.OnnxRuntime.Tensors;

namespace Mixtape.Core
{
    /// <summary>
    /// Images prêtes pour la scène « horloge derrière l'artiste ».
    /// Tout est calculé une fois par pochette, en arrière-plan : la scène n'a plus qu'à les afficher.
    /// </summary>
    public sealed class DepthArt
    {
        /// <summary>Cadre de l'artiste dans la pochette (0…1, origine en haut à gauche).</summary>
        public Rect Subject;
        /// <summary>Pochette nette, bords fondus, nette seulement autour de l'artiste.</summary>
        public BitmapSource Backdrop;
        /// <summary>L'artiste détouré, là où la pochette le coupe le bord est fondu.</summary>
        public BitmapSource Cutout;
        /// <summary>Ombre douce de l'artiste (petite image noire, étirée à l'affichage).</summary>
        public BitmapSource Shadow;

        private BitmapSource _grayBackdrop, _grayCutout;
        /// <summary>Versions noir et blanc (thème « Noir et blanc »), calculées à la première demande.</summary>
        public BitmapSource GrayBackdrop => _grayBackdrop ??= SubjectCutout.GrayKeepAlpha(Backdrop);
        public BitmapSource GrayCutout => _grayCutout ??= SubjectCutout.GrayKeepAlpha(Cutout);
    }

    /// <summary>
    /// Détourage de l'artiste sur la pochette avec le petit modèle U²-Netp (4,5 Mo, Apache 2.0),
    /// exécuté sur le processeur par ONNX Runtime. Le masque (320 × 320) est gardé en cache
    /// en mémoire et sur le disque : une pochette n'est détourée qu'une seule fois.
    /// Si quoi que ce soit échoue, on renvoie null et la scène reste en affichage classique.
    /// </summary>
    public static class SubjectCutout
    {
        public const int ModelSize = 320;
        private const string CacheVersion = "u2netp1";

        private static readonly object Gate = new object();
        private static InferenceSession _session;
        private static string _inputName, _outputName;
        private static bool _unavailable;

        private static readonly Dictionary<string, byte[]> MemoryCache = new Dictionary<string, byte[]>();
        private static readonly Queue<string> MemoryOrder = new Queue<string>();

        private static string CacheFolder => Path.Combine(Settings.Folder, "Cutouts");

        /// <summary>Détoure l'artiste et prépare les images de la scène. À appeler hors du fil de l'interface.</summary>
        public static DepthArt Prepare(ArtworkResult art)
        {
            if (art?.Sharp == null || art.MaskInput == null) return null;
            try
            {
                var raw = Mask(art.Key, art.MaskInput);
                if (raw == null) return null;
                var mask = Clean(raw);
                var subject = Analyze(mask);
                if (subject == null) return null;
                return Build(art.Sharp, mask, subject.Value);
            }
            catch { return null; }
        }

        // ── Masque (modèle + cache) ─────────────────────────────────

        private static byte[] Mask(string key, BitmapSource input)
        {
            string file = string.IsNullOrEmpty(key) ? null : Path.Combine(CacheFolder, CacheVersion + "-" + key + ".png");
            if (key != null)
            {
                lock (MemoryCache)
                    if (MemoryCache.TryGetValue(key, out var m)) return m;
                var disk = ReadMask(file);
                if (disk != null) { Remember(key, disk); return disk; }
            }

            var mask = Infer(input);
            if (mask == null) return null;
            if (key != null)
            {
                Remember(key, mask);
                WriteMask(file, mask);
            }
            return mask;
        }

        private static void Remember(string key, byte[] mask)
        {
            lock (MemoryCache)
            {
                if (MemoryCache.ContainsKey(key)) return;
                MemoryCache[key] = mask;
                MemoryOrder.Enqueue(key);
                while (MemoryOrder.Count > 32) MemoryCache.Remove(MemoryOrder.Dequeue());
            }
        }

        private static byte[] ReadMask(string file)
        {
            try
            {
                if (file == null || !File.Exists(file)) return null;
                using var fs = File.OpenRead(file);
                var dec = new PngBitmapDecoder(fs, BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
                BitmapSource f = dec.Frames[0];
                if (f.PixelWidth != ModelSize || f.PixelHeight != ModelSize) return null;
                if (f.Format != PixelFormats.Gray8) f = new FormatConvertedBitmap(f, PixelFormats.Gray8, null, 0);
                var px = new byte[ModelSize * ModelSize];
                f.CopyPixels(px, ModelSize, 0);
                return px;
            }
            catch { return null; }
        }

        private static void WriteMask(string file, byte[] mask)
        {
            try
            {
                Directory.CreateDirectory(CacheFolder);
                var bmp = BitmapSource.Create(ModelSize, ModelSize, 96, 96, PixelFormats.Gray8, null, mask, ModelSize);
                var enc = new PngBitmapEncoder();
                enc.Frames.Add(BitmapFrame.Create(bmp));
                using (var fs = File.Create(file)) enc.Save(fs);

                // Le cache reste petit : on oublie les plus anciennes pochettes
                var files = new DirectoryInfo(CacheFolder).GetFiles("*.png");
                if (files.Length > 400)
                    foreach (var old in files.OrderBy(x => x.LastWriteTimeUtc).Take(files.Length - 300))
                        try { old.Delete(); } catch { }
            }
            catch { }
        }

        /// <summary>Charge le modèle la première fois. Faux si ONNX Runtime ne peut pas tourner sur ce PC.</summary>
        private static bool EnsureSession()
        {
            if (_session != null) return true;
            if (_unavailable) return false;
            try
            {
                using var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("Mixtape.u2netp.onnx");
                if (stream == null) { _unavailable = true; return false; }
                using var ms = new MemoryStream();
                stream.CopyTo(ms);
                var options = new SessionOptions
                {
                    GraphOptimizationLevel = GraphOptimizationLevel.ORT_ENABLE_ALL,
                    ExecutionMode = ExecutionMode.ORT_SEQUENTIAL,
                    // peu de cœurs : le détourage ne doit pas ralentir le reste du PC
                    IntraOpNumThreads = Math.Max(1, Math.Min(2, Environment.ProcessorCount / 2)),
                    InterOpNumThreads = 1,
                };
                _session = new InferenceSession(ms.ToArray(), options);
                _inputName = _session.InputMetadata.Keys.First();
                // la première sortie (d1) est le masque le plus fin
                _outputName = _session.OutputMetadata.Keys.First();
                return true;
            }
            catch
            {
                _unavailable = true;
                _session = null;
                return false;
            }
        }

        /// <summary>Probabilité « sujet » de chaque pixel, en 320 × 320 (0…255).</summary>
        private static byte[] Infer(BitmapSource input)
        {
            var px = Bgra(input, out int w, out int h);
            int n = ModelSize;
            var tensor = new DenseTensor<float>(new[] { 1, 3, n, n });
            var span = tensor.Buffer.Span;

            // Comme à l'entraînement : image divisée par sa valeur max, puis normalisation ImageNet
            int max = 1;
            for (int i = 0; i < px.Length; i += 4)
                max = Math.Max(max, Math.Max(px[i], Math.Max(px[i + 1], px[i + 2])));
            float[] mean = { 0.485f, 0.456f, 0.406f }, std = { 0.229f, 0.224f, 0.225f };
            for (int y = 0; y < n; y++)
            {
                int sy = Math.Min(h - 1, y * h / n);
                for (int x = 0; x < n; x++)
                {
                    int sx = Math.Min(w - 1, x * w / n);
                    int i = (sy * w + sx) * 4;
                    float r = px[i + 2] / (float)max, g = px[i + 1] / (float)max, b = px[i] / (float)max;
                    int o = y * n + x;
                    span[o] = (r - mean[0]) / std[0];
                    span[n * n + o] = (g - mean[1]) / std[1];
                    span[2 * n * n + o] = (b - mean[2]) / std[2];
                }
            }

            float[] output;
            lock (Gate)
            {
                if (!EnsureSession()) return null;
                var inputs = new List<NamedOnnxValue> { NamedOnnxValue.CreateFromTensor(_inputName, tensor) };
                using var results = _session.Run(inputs, new[] { _outputName });
                output = results.First().AsTensor<float>().ToArray();
            }
            if (output.Length != n * n) return null;

            var mask = new byte[n * n];
            for (int i = 0; i < mask.Length; i++)
                mask[i] = (byte)Math.Max(0, Math.Min(255, output[i] * 255f + 0.5f));
            return mask;
        }

        // ── Analyse du masque ───────────────────────────────────────

        /// <summary>
        /// Garde les grandes zones (un ou plusieurs artistes) et enlève les petits morceaux
        /// (lettres du titre, logos) qui passeraient sinon devant l'horloge.
        /// </summary>
        private static byte[] Clean(byte[] raw)
        {
            int n = ModelSize;
            var label = new int[n * n];
            var areas = new List<int> { 0 };
            var stack = new Stack<int>();
            for (int start = 0; start < raw.Length; start++)
            {
                if (raw[start] <= 128 || label[start] != 0) continue;
                int id = areas.Count, area = 0;
                label[start] = id;
                stack.Push(start);
                while (stack.Count > 0)
                {
                    int p = stack.Pop();
                    area++;
                    int x = p % n, y = p / n;
                    void Visit(int q) { if (raw[q] > 128 && label[q] == 0) { label[q] = id; stack.Push(q); } }
                    if (x > 0) Visit(p - 1);
                    if (x < n - 1) Visit(p + 1);
                    if (y > 0) Visit(p - n);
                    if (y < n - 1) Visit(p + n);
                }
                areas.Add(area);
            }
            if (areas.Count <= 1) return raw;
            int biggest = areas.Max();
            var keep = new bool[n * n];
            for (int i = 0; i < keep.Length; i++)
                keep[i] = label[i] != 0 && areas[label[i]] >= biggest * 0.15;

            // un peu de marge autour des zones gardées : le bord doux du masque reste
            for (int pass = 0; pass < 3; pass++)
            {
                var grown = (bool[])keep.Clone();
                for (int y = 0; y < n; y++)
                    for (int x = 0; x < n; x++)
                    {
                        if (keep[y * n + x]) continue;
                        if ((x > 0 && keep[y * n + x - 1]) || (x < n - 1 && keep[y * n + x + 1]) ||
                            (y > 0 && keep[(y - 1) * n + x]) || (y < n - 1 && keep[(y + 1) * n + x]))
                            grown[y * n + x] = true;
                    }
                keep = grown;
            }
            var clean = new byte[raw.Length];
            for (int i = 0; i < raw.Length; i++) clean[i] = keep[i] ? raw[i] : (byte)0;
            return clean;
        }

        /// <summary>
        /// Cadre de l'artiste (mêmes règles que ArtworkProcessing.subjectBounds côté Mac) :
        /// nil si le sujet est minuscule ou remplit toute la pochette.
        /// </summary>
        private static Rect? Analyze(byte[] mask)
        {
            int n = ModelSize;
            int opaque = 0;
            foreach (var v in mask) if (v > 128) opaque++;
            double coverage = opaque / (double)mask.Length;
            if (coverage <= 0.06 || coverage >= 0.8) return null;

            const int g = 64;
            int cell = n / g;
            int minX = g, minY = g, maxX = -1, maxY = -1;
            for (int gy = 0; gy < g; gy++)
                for (int gx = 0; gx < g; gx++)
                {
                    int sum = 0;
                    for (int y = 0; y < cell; y++)
                        for (int x = 0; x < cell; x++)
                            sum += mask[(gy * cell + y) * n + gx * cell + x];
                    if (sum / (cell * cell) <= 110) continue;
                    minX = Math.Min(minX, gx); maxX = Math.Max(maxX, gx);
                    minY = Math.Min(minY, gy); maxY = Math.Max(maxY, gy);
                }
            if (maxX < minX || maxY < minY) return null;
            var r = new Rect(minX / (double)g, minY / (double)g, (maxX - minX + 1) / (double)g, (maxY - minY + 1) / (double)g);
            return r.Height > 0.25 && r.Width > 0.12 ? r : (Rect?)null;
        }

        // ── Images de la scène ──────────────────────────────────────

        /// <summary>Dégradé linéaire défini par des arrêts (position, valeur), comme un LinearGradient.</summary>
        private static float Stops(double u, params (double at, double v)[] stops)
        {
            if (u <= stops[0].at) return (float)stops[0].v;
            for (int k = 1; k < stops.Length; k++)
            {
                if (u <= stops[k].at)
                {
                    double span = stops[k].at - stops[k - 1].at;
                    double t = span <= 0 ? 1 : (u - stops[k - 1].at) / span;
                    return (float)(stops[k - 1].v + (stops[k].v - stops[k - 1].v) * t);
                }
            }
            return (float)stops[stops.Length - 1].v;
        }

        private static DepthArt Build(BitmapSource sharp, byte[] mask, Rect s)
        {
            var src = Bgra(sharp, out int w, out int h);
            int n = ModelSize;

            // Bords de la pochette nette qui se fondent dans le flou (DepthStage.feather)
            var fx = new float[w]; var fy = new float[h];
            // Coupes de la pochette sur l'artiste, fondues (DepthStage.cutoutFeather)
            double left = s.Left < 0.03 ? 0.16 : 0.02;
            double right = s.Right > 0.97 ? 0.16 : 0.02;
            double top = s.Top < 0.03 ? 0.12 : 0.0;
            var cx = new float[w]; var cy = new float[h];
            // Échantillonnage bilinéaire du masque 320 × 320
            var mx0 = new int[w]; var mx1 = new int[w]; var mwx = new float[w];
            var my0 = new int[h]; var my1 = new int[h]; var mwy = new float[h];
            for (int x = 0; x < w; x++)
            {
                double u = (x + 0.5) / w;
                fx[x] = Stops(u, (0, 0), (0.2, 1), (0.8, 1), (1, 0));
                cx[x] = Stops(u, (0, 0), (left, 1), (1 - right, 1), (1, 0));
                double m = Math.Max(0, Math.Min(n - 1, u * n - 0.5));
                mx0[x] = (int)m; mx1[x] = Math.Min(n - 1, mx0[x] + 1); mwx[x] = (float)(m - mx0[x]);
            }
            for (int y = 0; y < h; y++)
            {
                double v = (y + 0.5) / h;
                fy[y] = Stops(v, (0, 0), (0.14, 1), (0.86, 1), (1, 0));
                cy[y] = Stops(v, (0, top > 0 ? 0 : 1), (Math.Max(0.001, top), 1), (0.86, 1), (1, 0));
                double m = Math.Max(0, Math.Min(n - 1, v * n - 0.5));
                my0[y] = (int)m; my1[y] = Math.Min(n - 1, my0[y] + 1); mwy[y] = (float)(m - my0[y]);
            }

            // Nette seulement autour de l'artiste : dégradé radial centré sur lui
            double radius = 0.62 * Math.Max(s.Width, s.Height);
            double centerX = s.X + s.Width / 2, centerY = s.Y + s.Height / 2;

            var back = new byte[w * h * 4];
            var cut = new byte[w * h * 4];
            for (int y = 0; y < h; y++)
            {
                double v = (y + 0.5) / h;
                for (int x = 0; x < w; x++)
                {
                    int i = (y * w + x) * 4;
                    double u = (x + 0.5) / w;
                    double d = Math.Sqrt((u - centerX) * (u - centerX) + (v - centerY) * (v - centerY)) / radius;
                    float radial = d <= 0.45 ? 1f : d >= 1 ? 0f : (float)(1 - (d - 0.45) / 0.55);
                    float a1 = fx[x] * fy[y] * radial;

                    float top0 = mask[my0[y] * n + mx0[x]] + (mask[my0[y] * n + mx1[x]] - mask[my0[y] * n + mx0[x]]) * mwx[x];
                    float bot0 = mask[my1[y] * n + mx0[x]] + (mask[my1[y] * n + mx1[x]] - mask[my1[y] * n + mx0[x]]) * mwx[x];
                    float m = top0 + (bot0 - top0) * mwy[y];
                    // bord un peu plus franc, comme le détourage de Vision
                    float a2 = Math.Max(0f, Math.Min(1f, (m - 40f) / 175f)) * cx[x] * cy[y];

                    byte b = src[i], g = src[i + 1], r = src[i + 2];
                    back[i] = (byte)(b * a1); back[i + 1] = (byte)(g * a1); back[i + 2] = (byte)(r * a1); back[i + 3] = (byte)(255 * a1);
                    cut[i] = (byte)(b * a2); cut[i + 1] = (byte)(g * a2); cut[i + 2] = (byte)(r * a2); cut[i + 3] = (byte)(255 * a2);
                }
            }

            return new DepthArt
            {
                Subject = s,
                Backdrop = Freeze(BitmapSource.Create(w, h, 96, 96, PixelFormats.Pbgra32, null, back, w * 4)),
                Cutout = Freeze(BitmapSource.Create(w, h, 96, 96, PixelFormats.Pbgra32, null, cut, w * 4)),
                Shadow = MakeShadow(cut, w, h),
            };
        }

        /// <summary>Ombre de l'artiste pré-calculée (noir à 35 %, floutée) : aucun effet à recalculer à l'écran.</summary>
        private static BitmapSource MakeShadow(byte[] cut, int w, int h)
        {
            const int S = 160;
            var a = new float[S * S];
            for (int y = 0; y < S; y++)
                for (int x = 0; x < S; x++)
                {
                    int x0 = x * w / S, x1 = Math.Max(x0 + 1, (x + 1) * w / S);
                    int y0 = y * h / S, y1 = Math.Max(y0 + 1, (y + 1) * h / S);
                    int sum = 0, count = 0;
                    for (int yy = y0; yy < y1; yy += 2)
                        for (int xx = x0; xx < x1; xx += 2) { sum += cut[(yy * w + xx) * 4 + 3]; count++; }
                    a[y * S + x] = count == 0 ? 0 : sum / (float)count;
                }
            for (int pass = 0; pass < 3; pass++) a = BoxBlur(a, S, 2);
            var px = new byte[S * S * 4];
            for (int i = 0; i < a.Length; i++) px[i * 4 + 3] = (byte)Math.Min(255, a[i] * 0.35f);
            return Freeze(BitmapSource.Create(S, S, 96, 96, PixelFormats.Pbgra32, null, px, S * 4));
        }

        private static float[] BoxBlur(float[] src, int n, int r)
        {
            var tmp = new float[src.Length];
            var dst = new float[src.Length];
            for (int y = 0; y < n; y++)
                for (int x = 0; x < n; x++)
                {
                    float sum = 0; int c = 0;
                    for (int k = -r; k <= r; k++) { int xx = x + k; if (xx < 0 || xx >= n) continue; sum += src[y * n + xx]; c++; }
                    tmp[y * n + x] = sum / c;
                }
            for (int y = 0; y < n; y++)
                for (int x = 0; x < n; x++)
                {
                    float sum = 0; int c = 0;
                    for (int k = -r; k <= r; k++) { int yy = y + k; if (yy < 0 || yy >= n) continue; sum += tmp[yy * n + x]; c++; }
                    dst[y * n + x] = sum / c;
                }
            return dst;
        }

        // ── Outils ──────────────────────────────────────────────────

        private static BitmapSource Freeze(BitmapSource b) { b.Freeze(); return b; }

        private static byte[] Bgra(BitmapSource src, out int w, out int h)
        {
            BitmapSource s = src.Format == PixelFormats.Bgra32 || src.Format == PixelFormats.Bgr32 || src.Format == PixelFormats.Pbgra32
                ? src : new FormatConvertedBitmap(src, PixelFormats.Bgra32, null, 0);
            w = s.PixelWidth; h = s.PixelHeight;
            var px = new byte[w * h * 4];
            s.CopyPixels(px, w * 4, 0);
            return px;
        }

        /// <summary>Noir et blanc en gardant la transparence (FormatConvertedBitmap vers Gray8 la perd).</summary>
        public static BitmapSource GrayKeepAlpha(BitmapSource src)
        {
            if (src == null) return null;
            try
            {
                var px = Bgra(src, out int w, out int h);
                for (int i = 0; i < px.Length; i += 4)
                {
                    byte l = (byte)Math.Min(255, 0.114 * px[i] + 0.587 * px[i + 1] + 0.299 * px[i + 2]);
                    px[i] = px[i + 1] = px[i + 2] = l;
                }
                return Freeze(BitmapSource.Create(w, h, 96, 96, PixelFormats.Pbgra32, null, px, w * 4));
            }
            catch { return src; }
        }
    }
}
