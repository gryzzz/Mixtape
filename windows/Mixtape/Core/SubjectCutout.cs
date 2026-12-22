using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.ML.OnnxRuntime;
using Microsoft.ML.OnnxRuntime.Tensors;

namespace Mixtape.Core
{
    /// <summary>
    /// Tout ce qu'il faut savoir sur l'artiste d'une pochette pour la mettre en scène
    /// (équivalent de DepthAnalysis côté Mac). Calculé une fois par pochette, en arrière-plan.
    /// Toutes les mesures sont en fraction de la pochette (0…1, origine en haut à gauche).
    /// </summary>
    public sealed class DepthArt
    {
        /// <summary>L'artiste détouré, débarrassé du texte et des taches (pleine résolution).</summary>
        public BitmapSource Cutout;
        /// <summary>Ombre douce de l'artiste (petite image noire, étirée à l'affichage).</summary>
        public BitmapSource Shadow;
        /// <summary>Halo 96 × 96 (0…1) un peu plus large que l'artiste : la pochette nette ne se voit que là.</summary>
        public float[] Halo;
        public const int HaloSize = 96;
        /// <summary>Cadre de l'artiste gardé.</summary>
        public Rect Subject;
        /// <summary>Haut visible de la tête, et la tête touche-t-elle le haut de la pochette.</summary>
        public double HeadTop;
        public bool HeadCut;
        /// <summary>Centre horizontal et largeur de la tête (ou du groupe de visages).</summary>
        public double FocusX, HeadWidth;
        /// <summary>Hauteur du plus grand visage (0 sans visage).</summary>
        public double FaceHeight;
        /// <summary>L'artiste touche ces bords de la pochette (la pochette le coupe).</summary>
        public bool TouchesLeft, TouchesRight, TouchesTop, TouchesBottom;
        /// <summary>Masque grossier 32 × 32 (ligne 0 en haut).</summary>
        public bool[] Grid;
        public const int GridSize = 32;
        /// <summary>Luminosité 16 × 16 de la pochette (0…1) et sa moyenne.</summary>
        public double[] Lum;
        public const int LumSize = 16;
        public double MeanLum;

        private BitmapSource _grayCutout;
        /// <summary>Version noir et blanc (thème « Noir et blanc »), calculée à la première demande.</summary>
        public BitmapSource GrayCutout => _grayCutout ??= SubjectCutout.GrayKeepAlpha(Cutout);

        /// <summary>L'artiste est-il à ce point de la pochette ?</summary>
        public bool Covers(double u, double v)
        {
            if (u < 0 || u >= 1 || v < 0 || v >= 1) return false;
            int n = GridSize;
            return Grid[Math.Min(n - 1, (int)(v * n)) * n + Math.Min(n - 1, (int)(u * n))];
        }

        /// <summary>Luminosité de la pochette à ce point (null hors de la pochette).</summary>
        public double? Luminance(double u, double v)
        {
            if (u < 0 || u >= 1 || v < 0 || v >= 1) return null;
            int n = LumSize;
            return Lum[Math.Min(n - 1, (int)(v * n)) * n + Math.Min(n - 1, (int)(u * n))];
        }
    }

    /// <summary>
    /// Détourage de l'artiste sur la pochette avec le petit modèle U²-Netp (4,5 Mo, Apache 2.0),
    /// exécuté sur le processeur par ONNX Runtime ; visages et texte avec les API intégrées à Windows
    /// (Windows.Media.FaceAnalysis, Windows.Media.Ocr). Le masque (320 × 320) est gardé en cache
    /// en mémoire et sur le disque : une pochette n'est détourée qu'une seule fois.
    /// Si quoi que ce soit échoue, on renvoie null et la scène reste en affichage classique.
    /// </summary>
    public static class SubjectCutout
    {
        public const int ModelSize = 320;
        private const string CacheVersion = "u2netp2";

        private static readonly object Gate = new object();
        private static InferenceSession _session;
        private static string _inputName, _outputName;
        private static bool _unavailable;

        private static readonly Dictionary<string, byte[]> MemoryCache = new Dictionary<string, byte[]>();
        private static readonly Queue<string> MemoryOrder = new Queue<string>();

        private static string CacheFolder => Path.Combine(Settings.Folder, "Cutouts");

        /// <summary>Détoure l'artiste et prépare la scène. À appeler hors du fil de l'interface.</summary>
        public static async Task<DepthArt> PrepareAsync(ArtworkResult art)
        {
            if (art?.Sharp == null || art.MaskInput == null) return null;
            try
            {
                // Mode démo : masque exact fourni avec le dessin
                if (art.TrackId == DemoSong.Id && DemoSong.File("demo-mask.png") is byte[] png)
                    using (var ms = new MemoryStream(png))
                        if (DecodeMask(ms) is byte[] exact)
                            return Analyze(art.Sharp, exact, new List<Rect> { new Rect(0.4, 0.39, 0.2, 0.26) }, new List<Rect>());

                var mask = Mask(art.Key, art.MaskInput);
                if (mask == null) return null;
                var (faces, texts) = await DetectAsync(art.Key, art.Sharp);
                return Analyze(art.Sharp, mask, faces, texts);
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
                return DecodeMask(fs);
            }
            catch { return null; }
        }

        private static byte[] DecodeMask(Stream stream)
        {
            try
            {
                var dec = new PngBitmapDecoder(stream, BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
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

        // ── Visages et texte (API Windows intégrées) ────────────────

        private static readonly Dictionary<string, (List<Rect>, List<Rect>)> DetectCache = new Dictionary<string, (List<Rect>, List<Rect>)>();

        /// <summary>
        /// Visages (Windows.Media.FaceAnalysis) et zones de texte (Windows.Media.Ocr) de la pochette,
        /// en fraction de la pochette. Listes vides si l'API n'est pas disponible. Gardé en cache.
        /// </summary>
        private static async Task<(List<Rect> faces, List<Rect> texts)> DetectAsync(string key, BitmapSource sharp)
        {
            string file = string.IsNullOrEmpty(key) ? null : Path.Combine(CacheFolder, CacheVersion + "-" + key + ".txt");
            if (key != null)
            {
                lock (DetectCache)
                    if (DetectCache.TryGetValue(key, out var hit)) return hit;
                var disk = ReadRects(file);
                if (disk != null) { lock (DetectCache) DetectCache[key] = disk.Value; return disk.Value; }
            }

            // Image grise d'au plus 1024 px de côté
            var px = Bgra(sharp, out int w, out int h);
            int gw = Math.Min(w, 1024), gh = Math.Max(1, h * gw / w);
            var gray = new byte[gw * gh];
            for (int y = 0; y < gh; y++)
                for (int x = 0; x < gw; x++)
                {
                    int i = ((y * h / gh) * w + x * w / gw) * 4;
                    gray[y * gw + x] = (byte)(0.114 * px[i] + 0.587 * px[i + 1] + 0.299 * px[i + 2]);
                }

            var faces = new List<Rect>();
            var texts = new List<Rect>();
            global::Windows.Graphics.Imaging.SoftwareBitmap bitmap = null;
            try
            {
                bitmap = global::Windows.Graphics.Imaging.SoftwareBitmap.CreateCopyFromBuffer(
                    global::Windows.Security.Cryptography.CryptographicBuffer.CreateFromByteArray(gray),
                    global::Windows.Graphics.Imaging.BitmapPixelFormat.Gray8, gw, gh);
            }
            catch { }
            if (bitmap != null)
            {
                try
                {
                    if (global::Windows.Media.FaceAnalysis.FaceDetector.IsSupported)
                    {
                        var detector = await global::Windows.Media.FaceAnalysis.FaceDetector.CreateAsync();
                        foreach (var f in await detector.DetectFacesAsync(bitmap))
                            faces.Add(new Rect(f.FaceBox.X / (double)gw, f.FaceBox.Y / (double)gh,
                                               f.FaceBox.Width / (double)gw, f.FaceBox.Height / (double)gh));
                    }
                }
                catch { }
                try
                {
                    var ocr = global::Windows.Media.Ocr.OcrEngine.TryCreateFromUserProfileLanguages()
                              ?? global::Windows.Media.Ocr.OcrEngine.TryCreateFromLanguage(new global::Windows.Globalization.Language("en-US"));
                    if (ocr != null)
                    {
                        var result = await ocr.RecognizeAsync(bitmap);
                        foreach (var line in result.Lines)
                            foreach (var word in line.Words)
                            {
                                var r = word.BoundingRect;
                                texts.Add(new Rect(r.X / gw, r.Y / gh, r.Width / gw, r.Height / gh));
                            }
                    }
                }
                catch { }
                bitmap.Dispose();
            }

            var found = (faces, texts);
            if (key != null)
            {
                lock (DetectCache) DetectCache[key] = found;
                WriteRects(file, faces, texts);
            }
            return found;
        }

        private static (List<Rect>, List<Rect>)? ReadRects(string file)
        {
            try
            {
                if (file == null || !File.Exists(file)) return null;
                var faces = new List<Rect>();
                var texts = new List<Rect>();
                foreach (var line in File.ReadAllLines(file))
                {
                    var p = line.Split(' ');
                    if (p.Length != 5) continue;
                    var v = p.Skip(1).Select(x => double.Parse(x, System.Globalization.CultureInfo.InvariantCulture)).ToArray();
                    (p[0] == "f" ? faces : texts).Add(new Rect(v[0], v[1], v[2], v[3]));
                }
                return (faces, texts);
            }
            catch { return null; }
        }

        private static void WriteRects(string file, List<Rect> faces, List<Rect> texts)
        {
            try
            {
                Directory.CreateDirectory(CacheFolder);
                string F(Rect r) => string.Join(" ", new[] { r.X, r.Y, r.Width, r.Height }
                    .Select(x => x.ToString("0.#####", System.Globalization.CultureInfo.InvariantCulture)));
                File.WriteAllLines(file, faces.Select(r => "f " + F(r)).Concat(texts.Select(r => "t " + F(r))));
            }
            catch { }
        }

        // ── Analyse (mêmes règles et seuils que DepthAnalysis.make côté Mac) ──

        /// <summary>
        /// 1. Le masque est réduit à une grille 96 × 96 et découpé en zones connexes (8 voisins).
        /// 2. On jette les petites taches (&lt; 0,3 %) et les zones qui sont surtout du texte, sauf si elles
        ///    portent un visage ; on garde la plus grande zone, celles d'au moins 12 % de sa taille, et celles
        ///    qui portent un visage.
        /// 3. Retour au mode classique si : sujet &lt; 3,5 % ou &gt; 62 %, moins de 22 % de haut, visage &gt; 55 %,
        ///    ou, sans visage, une forme de logo / texte.
        /// 4. La tête : au-dessus des visages principaux, sinon le sommet du masque.
        /// 5. L'artiste nettoyé, le halo, les grilles de masque et de luminosité.
        /// </summary>
        private static DepthArt Analyze(BitmapSource sharp, byte[] mask320, List<Rect> allFaces, List<Rect> texts)
        {
            const int n = DepthArt.HaloSize;
            const double N = n;
            int m = ModelSize;
            // grille 96 × 96 (moyenne des pixels de chaque case)
            var on = new bool[n * n];
            for (int gy = 0; gy < n; gy++)
                for (int gx = 0; gx < n; gx++)
                {
                    int x0 = gx * m / n, x1 = Math.Max(x0 + 1, (gx + 1) * m / n);
                    int y0 = gy * m / n, y1 = Math.Max(y0 + 1, (gy + 1) * m / n);
                    int sum = 0, c = 0;
                    for (int y = y0; y < y1; y++) for (int x = x0; x < x1; x++) { sum += mask320[y * m + x]; c++; }
                    on[gy * n + gx] = sum / c > 110;
                }

            List<int> Cells(Rect r, int pad)
            {
                int x0 = Math.Max(0, (int)(r.Left * N) - pad), x1 = Math.Min(n - 1, (int)(r.Right * N) + pad);
                int y0 = Math.Max(0, (int)(r.Top * N) - pad), y1 = Math.Min(n - 1, (int)(r.Bottom * N) + pad);
                var o = new List<int>();
                for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) o.Add(y * n + x);
                return o;
            }
            var isText = new bool[n * n];
            foreach (var t in texts) foreach (var i in Cells(t, 1)) isText[i] = true;
            var faceCells = allFaces.Select(f => Cells(f, 0)).ToList();

            // 1. zones connexes (8 voisins)
            var label = Enumerable.Repeat(-1, n * n).ToArray();
            var areas = new List<int>();
            var textFrac = new List<double>();
            var hasFace = new List<bool>();
            var stack = new Stack<int>();
            for (int start = 0; start < n * n; start++)
            {
                if (!on[start] || label[start] >= 0) continue;
                int id = areas.Count, area = 0, inText = 0;
                label[start] = id;
                stack.Push(start);
                while (stack.Count > 0)
                {
                    int i = stack.Pop();
                    area++;
                    if (isText[i]) inText++;
                    int x = i % n, y = i / n;
                    for (int dy = -1; dy <= 1; dy++)
                        for (int dx = -1; dx <= 1; dx++)
                        {
                            int nx = x + dx, ny = y + dy;
                            if (nx < 0 || ny < 0 || nx >= n || ny >= n) continue;
                            int j = ny * n + nx;
                            if (on[j] && label[j] < 0) { label[j] = id; stack.Push(j); }
                        }
                }
                areas.Add(area);
                textFrac.Add(inText / (double)area);
                bool face = false;
                foreach (var fc in faceCells)
                    if (fc.Count > 0 && fc.Count(k => label[k] == id) >= 0.3 * fc.Count) face = true;
                hasFace.Add(face);
            }
            if (areas.Count == 0) return null;

            // 2. on jette les taches et le texte détouré
            var candidates = Enumerable.Range(0, areas.Count)
                .Where(i => hasFace[i] || (areas[i] >= 0.003 * N * N && textFrac[i] < 0.5)).ToList();
            if (candidates.Count == 0) return null;
            int biggest = candidates.Max(i => areas[i]);
            var kept = new HashSet<int>(candidates.Where(i => hasFace[i] || areas[i] >= 0.12 * biggest));
            var keep = label.Select(l => l >= 0 && kept.Contains(l)).ToArray();
            int keptArea = kept.Sum(i => areas[i]);

            int minX = n, minY = n, maxX = -1, maxY = -1;
            for (int y = 0; y < n; y++)
                for (int x = 0; x < n; x++)
                    if (keep[y * n + x]) { minX = Math.Min(minX, x); maxX = Math.Max(maxX, x); minY = Math.Min(minY, y); maxY = Math.Max(maxY, y); }
            if (maxX < minX) return null;
            var subject = new Rect(minX / N, minY / N, (maxX - minX + 1) / N, (maxY - minY + 1) / N);
            double coverage = keptArea / (N * N);

            // visages posés sur l'artiste gardé ; seulement les principaux
            var faces = new List<Rect>();
            for (int k = 0; k < allFaces.Count; k++)
            {
                var fc = faceCells[k];
                int onArtist = fc.Count(i => keep[i]);
                if (allFaces[k].Height >= 0.035 && fc.Count > 0 && onArtist >= 0.3 * fc.Count) faces.Add(allFaces[k]);
            }
            double bigFace = faces.Count > 0 ? faces.Max(f => f.Height) : 0;
            faces = faces.Where(f => f.Height >= 0.5 * bigFace).ToList();

            // 3. la scène vaut-elle le coup ?
            if (coverage < 0.035 || coverage > 0.62 || subject.Height < 0.22 || bigFace > 0.55) return null;
            if (faces.Count == 0)
            {
                double fill = coverage / Math.Max(0.001, subject.Width * subject.Height);
                double largest = biggest / (double)Math.Max(1, keptArea);
                if (fill < 0.22 || subject.Width / subject.Height > 2.4 || largest < 0.6) return null;
            }

            // 4. la tête
            int ColumnTop(int x0, int x1)
            {
                int top = n;
                int a = Math.Max(0, Math.Min(n - 1, x0)), b = Math.Max(a + 1, Math.Min(n, x1));
                for (int x = a; x < b; x++)
                    for (int y = 0; y < n; y++)
                        if (keep[y * n + x]) { top = Math.Min(top, y); break; }
                return top;
            }
            double headTop, focusX, headWidth;
            if (faces.Count > 0)
            {
                double fx0 = faces.Min(f => f.Left), fx1 = faces.Max(f => f.Right);
                int top = faces.Min(f => ColumnTop((int)((f.Left + 0.2 * f.Width) * N), (int)((f.Left + 0.8 * f.Width) * N) + 1));
                headTop = Math.Min(top, maxY) / N;
                focusX = (fx0 + fx1) / 2;
                headWidth = (fx1 - fx0) * 1.2;
            }
            else
            {
                headTop = subject.Top;
                int y1 = minY + Math.Max(1, (int)(0.12 * (maxY - minY + 1)));
                int sum = 0, count = 0, lo = n, hi = -1;
                for (int y = minY; y < Math.Min(n, y1); y++)
                    for (int x = 0; x < n; x++)
                        if (keep[y * n + x]) { sum += x; count++; lo = Math.Min(lo, x); hi = Math.Max(hi, x); }
                focusX = count > 0 ? (sum / (double)count + 0.5) / N : subject.X + subject.Width / 2;
                headWidth = hi >= lo ? (hi - lo + 1) / N : subject.Width;
            }

            // 5. l'artiste nettoyé, le halo, les grilles
            var clip = Dilate(keep, n, 1);
            var cleaned = new byte[mask320.Length];
            for (int y = 0; y < m; y++)
                for (int x = 0; x < m; x++)
                    cleaned[y * m + x] = clip[(y * n / m) * n + x * n / m] ? mask320[y * m + x] : (byte)0;

            var halo = Dilate(keep, n, 2).Select(b => b ? 1f : 0f).ToArray();
            for (int pass = 0; pass < 3; pass++) halo = BoxBlur(halo, n, 2);

            const int g = DepthArt.GridSize;
            int step = n / g;
            var grid = new bool[g * g];
            for (int gy = 0; gy < g; gy++)
                for (int gx = 0; gx < g; gx++)
                {
                    int c = 0;
                    for (int y = 0; y < step; y++) for (int x = 0; x < step; x++) if (keep[(gy * step + y) * n + gx * step + x]) c++;
                    grid[gy * g + gx] = c * 2 >= step * step;
                }

            var src = Bgra(sharp, out int w, out int h);
            var lum = LuminanceGrid(src, w, h, DepthArt.LumSize);
            var (cutout, shadow) = MakeCutout(src, w, h, cleaned);

            return new DepthArt
            {
                Cutout = cutout, Shadow = shadow, Halo = halo, Subject = subject,
                HeadTop = headTop, HeadCut = headTop <= 0.02, FocusX = focusX, HeadWidth = Math.Max(0.05, headWidth),
                FaceHeight = bigFace,
                TouchesLeft = subject.Left <= 0.02, TouchesRight = subject.Right >= 0.98,
                TouchesTop = subject.Top <= 0.02, TouchesBottom = subject.Bottom >= 0.98,
                Grid = grid, Lum = lum, MeanLum = lum.Average(),
            };
        }

        private static bool[] Dilate(bool[] mask, int n, int r)
        {
            var o = (bool[])mask.Clone();
            for (int y = 0; y < n; y++)
                for (int x = 0; x < n; x++)
                {
                    if (!mask[y * n + x]) continue;
                    for (int yy = Math.Max(0, y - r); yy <= Math.Min(n - 1, y + r); yy++)
                        for (int xx = Math.Max(0, x - r); xx <= Math.Min(n - 1, x + r); xx++)
                            o[yy * n + xx] = true;
                }
            return o;
        }

        private static double[] LuminanceGrid(byte[] px, int w, int h, int n)
        {
            var o = new double[n * n];
            for (int gy = 0; gy < n; gy++)
                for (int gx = 0; gx < n; gx++)
                {
                    int x0 = gx * w / n, x1 = Math.Max(x0 + 1, (gx + 1) * w / n);
                    int y0 = gy * h / n, y1 = Math.Max(y0 + 1, (gy + 1) * h / n);
                    double sum = 0; int c = 0;
                    for (int y = y0; y < y1; y += 2)
                        for (int x = x0; x < x1; x += 2)
                        {
                            int i = (y * w + x) * 4;
                            sum += (0.0722 * px[i] + 0.7152 * px[i + 1] + 0.2126 * px[i + 2]) / 255; c++;
                        }
                    o[gy * n + gx] = c == 0 ? 0.3 : sum / c;
                }
            return o;
        }

        // ── Images de la scène ──────────────────────────────────────

        /// <summary>L'artiste détouré en pleine résolution, et son ombre floutée pré-calculée.</summary>
        private static (BitmapSource cutout, BitmapSource shadow) MakeCutout(byte[] src, int w, int h, byte[] mask)
        {
            // Le masque du modèle est petit (320 × 320) : agrandi tel quel, il laisse un liseré du fond autour du sujet.
            // Filtre guidé : le bord du masque se cale sur le vrai bord, lu dans la pochette.
            int n = ModelSize, g = Math.Min(640, Math.Min(w, h));
            var guide = new float[g * g];
            var raw = new float[n * n];
            for (int i = 0; i < raw.Length; i++) raw[i] = mask[i] / 255f;
            for (int y = 0; y < g; y++)
            {
                int y0 = y * h / g, y1 = Math.Max(y0 + 1, (y + 1) * h / g);
                for (int x = 0; x < g; x++)
                {
                    int x0 = x * w / g, x1 = Math.Max(x0 + 1, (x + 1) * w / g);
                    float sum = 0; int count = 0;
                    for (int yy = y0; yy < y1; yy++)
                        for (int xx = x0; xx < x1; xx++) { sum += Gray(src, (yy * w + xx) * 4); count++; }
                    guide[y * g + x] = sum / count;
                }
            }
            var small = new float[g * g];
            for (int y = 0; y < g; y++)
                for (int x = 0; x < g; x++) small[y * g + x] = Sample(raw, n, (x + 0.5) / g, (y + 0.5) / g);
            var (ka, kb) = GuidedFilter(guide, small, g, 7, 4e-4f);

            var cut = new byte[w * h * 4];
            Parallel.For(0, h, y =>
            {
                double v = (y + 0.5) / h;
                for (int x = 0; x < w; x++)
                {
                    int i = (y * w + x) * 4;
                    double u = (x + 0.5) / w;
                    float rough = Sample(raw, n, u, v);
                    if (rough < 0.03f) continue;
                    float q = Sample(ka, g, u, v) * Gray(src, i) + Sample(kb, g, u, v);
                    if (rough > 0.97f) q = Math.Max(q, rough);
                    float a = Math.Max(0f, Math.Min(1f, (q - 0.38f) / 0.42f));
                    cut[i] = (byte)(src[i] * a); cut[i + 1] = (byte)(src[i + 1] * a); cut[i + 2] = (byte)(src[i + 2] * a); cut[i + 3] = (byte)(255 * a);
                }
            });
            var cutout = Freeze(BitmapSource.Create(w, h, 96, 96, PixelFormats.Pbgra32, null, cut, w * 4));
            return (cutout, MakeShadow(cut, w, h));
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
            for (int pass = 0; pass < 3; pass++) a = BoxBlur(a, S, 3);
            var px = new byte[S * S * 4];
            for (int i = 0; i < a.Length; i++) px[i * 4 + 3] = (byte)Math.Min(255, a[i] * 0.35f);
            return Freeze(BitmapSource.Create(S, S, 96, 96, PixelFormats.Pbgra32, null, px, S * 4));
        }

        private static float Gray(byte[] px, int i) => (0.114f * px[i] + 0.587f * px[i + 1] + 0.299f * px[i + 2]) / 255f;

        /// <summary>Valeur d'une petite grille n × n à cette place (0…1), entre ses cases.</summary>
        private static float Sample(float[] a, int n, double u, double v)
        {
            double fx = Math.Max(0, Math.Min(n - 1, u * n - 0.5)), fy = Math.Max(0, Math.Min(n - 1, v * n - 0.5));
            int x0 = (int)fx, y0 = (int)fy, x1 = Math.Min(n - 1, x0 + 1), y1 = Math.Min(n - 1, y0 + 1);
            float tx = (float)(fx - x0), ty = (float)(fy - y0);
            float top = a[y0 * n + x0] + (a[y0 * n + x1] - a[y0 * n + x0]) * tx;
            float bottom = a[y1 * n + x0] + (a[y1 * n + x1] - a[y1 * n + x0]) * tx;
            return top + (bottom - top) * ty;
        }

        /// <summary>
        /// Filtre guidé (He, Sun, Tang) : renvoie a et b tels que masque ≈ a × image + b autour de chaque point.
        /// </summary>
        public static (float[] a, float[] b) GuidedFilter(float[] guide, float[] mask, int n, int r, float eps)
        {
            float[] Times(float[] x, float[] y)
            {
                var o = new float[x.Length];
                for (int i = 0; i < o.Length; i++) o[i] = x[i] * y[i];
                return o;
            }
            var mi = BoxBlur(guide, n, r);
            var mp = BoxBlur(mask, n, r);
            var mip = BoxBlur(Times(guide, mask), n, r);
            var mii = BoxBlur(Times(guide, guide), n, r);
            var a = new float[guide.Length];
            var b = new float[guide.Length];
            for (int i = 0; i < a.Length; i++)
            {
                a[i] = (mip[i] - mi[i] * mp[i]) / (mii[i] - mi[i] * mi[i] + eps);
                b[i] = mp[i] - a[i] * mi[i];
            }
            return (BoxBlur(a, n, r), BoxBlur(b, n, r));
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
