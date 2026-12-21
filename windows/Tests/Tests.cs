// Tests automatiques de Mixtape Windows : la logique qui ne dépend ni de Spotify ni de l'écran.
// Sortie non nulle = un test a échoué.
using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Mixtape.Core;
using Mixtape.UI;

namespace Mixtape.Tests
{
    public static class Program
    {
        static int _count, _failures;

        static void Check(bool ok, string name, string detail = "")
        {
            _count++;
            if (ok) Console.WriteLine("  ✓ " + name);
            else { _failures++; Console.WriteLine("  ✗ " + name + " " + detail); }
        }

        static bool Near(double a, double b, double eps = 0.001) => Math.Abs(a - b) < eps;

        [STAThread]
        public static int Main()
        {
            Console.OutputEncoding = System.Text.Encoding.UTF8;
            Section("Paroles : lecture du format LRC", Lrc);
            Section("Paroles : mots datés", WordTags);
            Section("Paroles : ligne affichée et mots allumés", Frames);
            Section("Paroles : recherche du bon titre", Matching);
            Section("Emojis", Emojis);
            Section("Couleurs de la pochette", Colors);
            Section("Cadrage « horloge derrière l'artiste »", Layout);
            Section("Décalage des paroles", Sync);
            Section("Réglages", SettingsDefaults);
            Section("Signaler un bug : adresse du ticket", BugReportUrl);
            Section("Partager ce moment : nom du fichier et image", Share);
            Console.WriteLine($"\n{_count - _failures}/{_count} tests réussis");
            return _failures == 0 ? 0 : 1;
        }

        static void Section(string name, Action run)
        {
            Console.WriteLine(name);
            try { run(); }
            catch (Exception e) { _count++; _failures++; Console.WriteLine("  ✗ plantage : " + e); }
        }

        static void Lrc()
        {
            var text = "[ar:Artiste]\n[ti:Titre]\n[00:12.50]Première ligne\n[00:05.00][00:30.00]Refrain\n[01:02,25]Virgule décimale\n[00:40.00]";
            var lines = LyricsService.Parse(text);
            Check(lines.Count == 5, "5 lignes datées (balises d'info ignorées)", lines.Count.ToString());
            Check(lines.Select(l => l.Time).SequenceEqual(lines.Select(l => l.Time).OrderBy(t => t)), "lignes triées par heure");
            Check(lines[0].Text == "Refrain" && Near(lines[0].Time, 5), "ligne répétée à 2 heures");
            Check(lines.Any(l => l.Text == "Virgule décimale" && Near(l.Time, 62.25)), "virgule acceptée comme décimale");
            Check(lines.Any(l => string.IsNullOrEmpty(l.Text) && Near(l.Time, 40)), "ligne vide gardée (pause)");
            var shifted = LyricsService.Parse("[offset:+500]\n[00:10.00]Plus tôt");
            Check(shifted.Count == 1 && Near(shifted[0].Time, 9.5), "[offset:+500] avance de 0,5 s", shifted.FirstOrDefault()?.Time.ToString());
            var early = LyricsService.Parse("[offset:+5000]\n[00:01.00]Jamais négatif");
            Check(early.Count == 1 && early[0].Time >= 0, "heure jamais négative");
            Check(LyricsService.Parse("").Count == 0, "texte vide → aucune ligne");
            Check(LyricsService.Parse("pas de balise du tout").Count == 0, "texte sans heure → aucune ligne");
        }

        static void WordTags()
        {
            var (text, times) = LyricsService.WordTags("<00:01.00>Hello <00:01.50>big <00:02.00>world");
            Check(text == "Hello big world", "texte nettoyé", text);
            Check(times != null && times.Length == 3 && Near(times[1], 1.5), "heure de chaque mot");
            var (heart, heartTimes) = LyricsService.WordTags("I <3 you");
            Check(heart == "I <3 you" && heartTimes == null, "« <3 » gardé comme texte (pas de blocage)", heart);
            var (plain, none) = LyricsService.WordTags("  juste du texte  ");
            Check(plain == "juste du texte" && none == null, "ligne sans balise inchangée", plain);
        }

        static void Frames()
        {
            var lines = new List<LyricLine>
            {
                new LyricLine { Time = 10, Text = "un deux trois" },
                new LyricLine { Time = 14, Text = "" },
                new LyricLine { Time = 20, Text = "fin" },
            };
            var before = LyricsFrame.Make(lines, 2);
            Check(before.Index == -1, "avant la 1re ligne");
            var first = LyricsFrame.Make(lines, 10.01);
            Check(first.Index == 0 && first.Lit >= 1, "au début d'une ligne : au moins 1 mot allumé");
            Check(LyricsFrame.Make(lines, 13.9).Lit == 3, "en fin de ligne : tous les mots allumés");
            int last = 0; bool monotone = true;
            for (int step = 0; step <= 40; step++)
            {
                var f = LyricsFrame.Make(lines, 10 + step * 0.1);
                if (f.Index == 0) { if (f.Lit < last) monotone = false; last = f.Lit; }
            }
            Check(monotone, "les mots allumés ne reculent jamais pendant une ligne");
            Check(LyricsFrame.Make(lines, 999).Index == 2, "après la dernière ligne");
            Check(LyricsFrame.Make(new List<LyricLine>(), 5).Index == -1, "sans paroles : pas de plantage");
        }

        static void Matching()
        {
            var v = LyricsMatch.TitleVariants("Sicko Mode (feat. Drake) - Remastered 2019");
            Check(v.Contains("Sicko Mode"), "titre nu trouvé", string.Join(" | ", v));
            Check(LyricsMatch.TitleVariants("Bohemian Rhapsody - Remastered 2011").Contains("Bohemian Rhapsody"), "« - Remastered » retiré");
            Check(LyricsMatch.TitleVariants("Live Forever").Contains("Live Forever"), "« Live » dans le vrai titre gardé");
            Check(LyricsMatch.TitleVariants("").Count >= 1, "titre vide : pas de plantage");
            var a = LyricsMatch.Artists("Quality Control, Lil Baby feat. DaBaby");
            Check(a.Contains("Lil Baby") && a.Contains("DaBaby"), "artistes séparés", string.Join(" | ", a));
            Check(LyricsMatch.SameTitle("Beyoncé – Halo", new List<string> { "beyonce - halo" }), "accents et tirets ignorés");
            Check(LyricsMatch.SameTitle("Paris c'est magique", new List<string> { "Paris c’est magique" }), "apostrophes ignorées");
            Check(!LyricsMatch.SameTitle("Halo", new List<string> { "Hello" }), "titres différents refusés");
            Check(!LyricsMatch.SameArtist("Drake", new List<string> { "Ninho" }), "artiste différent refusé");
        }

        static void Emojis()
        {
            foreach (var line in new[] { "Oui à la chaleur, ah-ah-ah", "Is happy with a good guy", "money money money cash fire love", "", "a", "🔥🔥 ok" })
            {
                var picks = EmojiWords.Picks(line);
                int words = Math.Max(1, line.Split(' ', StringSplitOptions.RemoveEmptyEntries).Length);
                Check(picks.Count <= EmojiWords.MaxPerLine, $"« {line} » : au plus {EmojiWords.MaxPerLine} emojis");
                Check(picks.Select(p => p.Emoji).Distinct().Count() == picks.Count, $"« {line} » : emojis différents");
                Check(picks.Select(p => p.Index).SequenceEqual(picks.Select(p => p.Index).OrderBy(i => i)), $"« {line} » : dans l'ordre des mots");
                Check(picks.All(p => p.Index >= 0 && p.Index < words), $"« {line} » : index valide");
            }
            var l = "fire fire everywhere";
            var pick = EmojiWords.Picks(l).FirstOrDefault();
            if (pick.Emoji != null)
            {
                var word = EmojiWords.WordAt(pick.Index, l);
                var saved = EmojiWords.Blocked.ToList();
                EmojiWords.Block(word);
                Check(!EmojiWords.Picks(l).Any(p => string.Equals(EmojiWords.WordAt(p.Index, l), word, StringComparison.OrdinalIgnoreCase)),
                    "un mot retiré n'a plus d'emoji");
                EmojiWords.SetBlocked(saved);
            }
            Check(EmojiWords.WordAt(1, "Oui chaleur, ah") == "chaleur", "ponctuation retirée du mot");
            Check(EmojiWords.WordAt(9, "deux mots") == null, "index hors de la ligne");
        }

        static BitmapSource Image(Func<int, int, (byte r, byte g, byte b)> fill)
        {
            var px = new byte[64 * 64 * 4];
            for (int y = 0; y < 64; y++)
                for (int x = 0; x < 64; x++)
                {
                    var (r, g, b) = fill(x, y);
                    int i = (y * 64 + x) * 4;
                    px[i] = b; px[i + 1] = g; px[i + 2] = r; px[i + 3] = 255;
                }
            var bmp = BitmapSource.Create(64, 64, 96, 96, PixelFormats.Bgra32, null, px, 64 * 4);
            bmp.Freeze();
            return bmp;
        }

        static Color[] Extract(BitmapSource src)
        {
            var type = typeof(Settings).Assembly.GetTypes().First(t => t.GetMethod("ExtractColors", BindingFlags.NonPublic | BindingFlags.Static | BindingFlags.Public) != null);
            var m = type.GetMethod("ExtractColors", BindingFlags.NonPublic | BindingFlags.Static | BindingFlags.Public);
            return (Color[])m.Invoke(null, new object[] { src });
        }

        static void Colors()
        {
            var c = Extract(Image((x, y) => x < 16 && y < 16 ? ((byte)235, (byte)20, (byte)30) : ((byte)90, (byte)100, (byte)120)));
            Check(c.Length > 0, "une couleur trouvée");
            if (c.Length > 0)
            {
                var col = c[0];
                Check(col.R > 200 && col.G < 90 && col.B < 90, "la couleur la plus vive (rouge) gagne sur la plus présente", col.ToString());
            }
            Check(Extract(Image((x, y) => ((byte)128, (byte)128, (byte)128))).Length == 0, "pochette grise : couleurs par défaut");
        }

        static void Layout()
        {
            DepthArt Art(Rect subject, double headTop, double focus) => new DepthArt
            {
                Subject = subject, HeadTop = headTop, HeadCut = headTop < 0.02, FocusX = focus, HeadWidth = 0.2, FaceHeight = 0.15,
                TouchesLeft = subject.Left < 0.01, TouchesRight = subject.Right > 0.99,
                TouchesTop = subject.Top < 0.01, TouchesBottom = subject.Bottom > 0.99,
                Grid = new bool[32 * 32], Lum = Enumerable.Repeat(0.4, 256).ToArray(), MeanLum = 0.4,
                Halo = new float[DepthArt.HaloSize * DepthArt.HaloSize],
            };
            var cases = new (string, DepthArt)[]
            {
                ("artiste au centre", Art(new Rect(0.3, 0.2, 0.4, 0.8), 0.2, 0.5)),
                ("artiste à gauche", Art(new Rect(0.0, 0.1, 0.45, 0.9), 0.1, 0.2)),
                ("tête coupée en haut", Art(new Rect(0.2, 0.0, 0.6, 1.0), 0.0, 0.5)),
                ("petit artiste", Art(new Rect(0.4, 0.6, 0.15, 0.3), 0.6, 0.47)),
            };
            foreach (var (W, H) in new[] { (1920.0, 1080.0), (2560.0, 1440.0), (1366.0, 768.0) })
                foreach (var (name, d) in cases)
                {
                    var r = DepthLayout.Compute(W, H, d);
                    // la pochette retournée, placée à gauche, doit donner l'image miroir exacte
                    var flipped = Art(new Rect(1 - d.Subject.Right, d.Subject.Top, d.Subject.Width, d.Subject.Height), d.HeadTop, 1 - d.FocusX);
                    var l = DepthLayout.Compute(W, H, flipped, left: true);
                    var label = $"{name} {W}×{H}";
                    Check(r.Size > 0 && double.IsFinite(r.Size) && r.Clock > 0 && double.IsFinite(r.Clock), label + " : tailles valides");
                    Check(r.ClockX > 0 && r.ClockX < W, label + " : horloge dans l'écran", r.ClockX.ToString());
                    Check(r.ClockTop >= -1 && r.ClockTop < H * 0.6, label + " : horloge en haut de l'écran", r.ClockTop.ToString());
                    Check(r.X + r.Size > W * 0.4, label + " : artiste à droite");
                    Check(Math.Abs((W - l.ClockX) - r.ClockX) < 0.5 && Math.Abs((W - l.X - l.Size) - r.X) < 0.5 && Math.Abs(l.Y - r.Y) < 0.5,
                        label + " : côté gauche = miroir du droit", $"{l.ClockX} / {r.ClockX}");
                }
        }

        static void Sync()
        {
            Check(LyricsSync.Min == -1.5 && LyricsSync.Max == 1.5, "plage de réglage −1,5…+1,5 s");
            Check(LyricsSync.Format(0.3).StartsWith("+"), "format « +0,3 s »", LyricsSync.Format(0.3));
            Check(!LyricsSync.Format(-0.2).StartsWith("+"), "format négatif", LyricsSync.Format(-0.2));
        }

        static void SettingsDefaults()
        {
            var s = new Settings();
            Check(!s.EdgeGlow, "halo des bords coupé par défaut");
            Check(s.EmojiBlocked != null && s.EmojiBlocked.Count == 0, "aucun emoji retiré au départ");
        }

        static Dictionary<string, string> Query(string url)
        {
            var q = new Dictionary<string, string>();
            var i = url.IndexOf('?');
            if (i < 0) return q;
            foreach (var part in url.Substring(i + 1).Split('&'))
            {
                var kv = part.Split('=', 2);
                if (!q.ContainsKey(kv[0])) q[kv[0]] = kv.Length > 1 ? Uri.UnescapeDataString(kv[1]) : "";
            }
            return q;
        }

        static void BugReportUrl()
        {
            var r = new BugReport
            {
                Kind = BugReport.Kinds.Bug,
                Version = "3.12.1",
                OsName = "Windows 11 (build 22631, 64 bits)",
                Source = "Spotify",
                Title = "Paris c'est magique & #1 ?",
                Artist = "Ninho",
                TrackOffset = "+0,3 s",
                GlobalOffset = "0 s",
                Latency = "0,2 s",
                LyricsStyle = "Karaoké (karaoke)",
                LyricsState = "synchronisées",
                Extra = @"%APPDATA%\Mixtape\journal.txt",
            };
            var url = r.Url();
            Check(url.StartsWith("https://github.com/gryzzz/mixtape/issues/new?"), "adresse du dépôt", url);
            var q = Query(url);
            Check(q.TryGetValue("labels", out var lab) && lab == "bug", "étiquette bug", lab);
            Check(q.TryGetValue("title", out var title) && title.Length > 0, "titre présent");
            var body = q.TryGetValue("body", out var b) ? b : "";
            foreach (var needle in new[] { "3.12.1", "Windows 11", "Spotify", "Ninho – Paris c'est magique & #1 ?", "+0,3 s", "karaoke", @"%APPDATA%\Mixtape\journal.txt" })
                Check(body.Contains(needle), "corps : « " + needle + " »", body);
            Check(body.Contains("###"), "zone « Que s'est-il passé ? »");
            Check(!url.Contains(" ") && !url.Contains("#1") && !url.Contains("é") && !url.Contains("\\"), "caractères spéciaux encodés", url);
            Check(url.Split('&').Length == 3, "seulement 3 paramètres (le « & » du titre est encodé)");
            var enc = BugReport.Encode("a b&c=d/é🎵");
            Check(enc == "a%20b%26c%3Dd%2F%C3%A9%F0%9F%8E%B5", "encodage strict", enc);

            r.Kind = BugReport.Kinds.LyricsOffset;
            var lq = Query(r.Url());
            Check(lq["labels"] == "lyrics", "paroles décalées : étiquette lyrics", lq["labels"]);
            Check(lq["title"].EndsWith("Ninho – Paris c'est magique & #1 ?"), "paroles décalées : « Artiste – Titre » dans le titre", lq["title"]);

            r.Kind = BugReport.Kinds.Bug;
            r.Title = string.Concat(Enumerable.Repeat("🎵é", 3000));
            r.Artist = new string('ø', 3000);
            r.Source = new string('x', 5000);
            var longUrl = r.Url();
            Check(longUrl.Length <= BugReport.MaxLength, "adresse limitée à " + BugReport.MaxLength + " caractères", longUrl.Length.ToString());
            Check(Query(longUrl)["body"].Contains("3.12.1"), "version gardée même quand c'est long");
            bool brokenEmoji = false;
            try { Uri.UnescapeDataString(longUrl); } catch { brokenEmoji = true; }
            Check(!brokenEmoji && !Query(longUrl)["body"].Contains("\uFFFD"), "aucun emoji coupé en deux");

            r.Title = null; r.Artist = null; r.TrackId = null;
            Check(!Query(r.Url())["body"].Contains("Ninho"), "rien en lecture : pas de titre inventé");
            Check(BugReport.SystemDescription.StartsWith("Windows"), "système décrit", BugReport.SystemDescription);
        }

        static void Share()
        {
            var date = new DateTime(2026, 12, 21, 21, 30, 5);
            var name = ShareFile.Name("A/B: C?", "Ninho", date);
            Check(name == "Mixtape – Ninho – A B C – 2026-12-21 21.30.05.png", "nom lisible", name);
            Check(ShareFile.Name(null, null, date) == "Mixtape – 2026-12-21 21.30.05.png", "sans titre", ShareFile.Name(null, null, date));
            Check(ShareFile.Clean(new string('a', 200)).Length == 60, "nom coupé à 60 caractères");

            var img = ShareMoment.Render(new ShareMoment.Moment
            {
                Title = "Titre", Artist = "Artiste", Line = "une ligne de paroles", Lit = 2,
                Accent = System.Windows.Media.Colors.HotPink,
            });
            Check(img.PixelWidth == 1080 && img.PixelHeight == 1920, "image 1080 × 1920", $"{img.PixelWidth}×{img.PixelHeight}");
        }
    }
}
