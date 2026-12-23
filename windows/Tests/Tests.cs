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
            Section("Style « Machine à écrire »", TypewriterStyle);
            Section("Style « Clip de rap »", RapChunks);
            Section("Paroles : recherche du bon titre", Matching);
            Section("Mode démo", Demo);
            Section("Emojis", Emojis);
            Section("Couleurs de la pochette", Colors);
            Section("Cadrage « horloge derrière l'artiste »", Layout);
            Section("Décalage des paroles", Sync);
            Section("Réglages", SettingsDefaults);
            Section("Clip en fond", MusicVideo);
            Section("Signaler un bug : adresse du ticket", BugReportUrl);
            Section("Partager ce moment : nom du fichier et image", Share);
            Section("Ta rétro", RetroTests);
            Console.WriteLine($"\n{_count - _failures}/{_count} tests réussis");
            return _failures == 0 ? 0 : 1;
        }

        static void Section(string name, Action run)
        {
            Console.WriteLine(name);
            try { run(); }
            catch (Exception e) { _count++; _failures++; Console.WriteLine("  ✗ plantage : " + e); }
        }

        private static void LyricsPanel()
        {
            var lines = LyricsService.Parse("[00:01.00]\n[00:05.00]Un\n[00:08.00]\n[00:09.00]Deux\n[00:12.00]\n[00:15.00]\n[00:30.00]Trois\n[00:40.00]");
            var rows = LyricsFollow.Rows(lines);
            Check(string.Join("|", rows.Select(r => r.Text)) == "Un|Deux||Trois", "vides du début, de la fin et pauses courtes retirés", string.Join("|", rows.Select(r => r.Text)));
            Check(LyricsFollow.Rows(null).Count == 0 && LyricsFollow.Rows(LyricsService.Parse("[00:01.00]")).Count == 0, "aucune parole : aucune ligne");
            Check(LyricsFollow.Current(rows, 0) == -1 && LyricsFollow.Current(new List<LyricLine>(), 9) == -1, "avant la première ligne : rien d'allumé");
            Check(LyricsFollow.Current(rows, 5) == 0 && LyricsFollow.Current(rows, 29.9) == 2 && LyricsFollow.Current(rows, 999) == 3, "ligne chantée trouvée");
            foreach (var shift in new[] { -0.2, 0, 1.5 })
                Check(LyricsFollow.Current(rows, LyricsFollow.SeekTo(rows[3], shift) + LyricsClock.Lead + shift) == 3, "clic : la ligne s'allume (décalage " + shift + ")");
            Check(LyricsFollow.SeekTo(new LyricLine { Time = 0.1, Text = "a" }, 1) == 0, "saut jamais avant le début");

            var folder = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "mixtape-test-" + Guid.NewGuid().ToString("N"));
            try
            {
                var start = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
                LyricsDisk.Save(new LyricsResult { Kind = LyricsKind.Synced, Lines = lines }, "a", folder, start);
                var back = LyricsDisk.Load("a", out var fresh, folder, start.AddDays(10));
                Check(back?.Kind == LyricsKind.Synced && back.Lines.Count == lines.Count && back.Lines[1].Text == "Un" && back.Lines[1].Time == 5 && fresh, "paroles relues du disque");
                Check(LyricsDisk.Load("a", out fresh, folder, start.AddDays(90)) != null && !fresh, "anciennes : à revérifier, mais affichées");
                LyricsDisk.Save(new LyricsResult { Kind = LyricsKind.PlainOnly, Plain = "Texte" }, "b", folder, start);
                Check(LyricsDisk.Load("b", out fresh, folder, start.AddDays(1))?.Plain == "Texte" && fresh, "paroles sans les heures gardées aussi");
                Check(LyricsDisk.Load("b", out fresh, folder, start.AddDays(4)) != null && !fresh, "sans les heures : revérifiées plus vite");
                LyricsDisk.Save(new LyricsResult { Kind = LyricsKind.NotFound }, "c", folder, start);
                Check(LyricsDisk.Load("c", out _, folder) == null, "« introuvable » jamais gardé");
                // a écoutée au jour 90, b au jour 4 : c'est b qui part
                LyricsDisk.Clean(folder, 1);
                Check(LyricsDisk.Load("a", out _, folder) != null && LyricsDisk.Load("b", out _, folder) == null, "ménage : la moins écoutée récemment part");
            }
            finally { try { System.IO.Directory.Delete(folder, true); } catch { } }
        }

        static void RetroTests()
        {
            // une écoute = 30 s, ou la moitié d'un titre court ; en boucle, elle recompte
            var meter = new ListenMeter();
            int plays = 0;
            for (int s = 1; s <= 200; s++) if (meter.Add("a", s, 200, 1)) { plays++; Check(s == 30, "écoute comptée à 30 s", s.ToString()); }
            for (int s = 0; s <= 60; s++) if (meter.Add("a", s, 200, 1)) plays++;
            Check(plays == 2, "titre en boucle : deux écoutes", plays.ToString());
            for (int s = 1; s <= 20; s++) if (meter.Add("b", s, 200, 1)) plays++;
            Check(plays == 2, "titre sauté : pas compté");
            for (int s = 1; s <= 20; s++) if (meter.Add("c", s, 40, 1)) plays++;
            Check(plays == 3, "titre court : compté à la moitié", plays.ToString());

            Check(ListenRules.MainArtist("Beyoncé feat. Jay-Z, X") == "Beyoncé" && ListenRules.MainArtist("Simon & Garfunkel") == "Simon & Garfunkel"
                && ListenRules.MainArtist("Daft Punk") == "Daft Punk" && ListenRules.MainArtist(null) == "", "artiste principal sans les invités");
            Check(ListenRules.IsSong("x", "Pearls", "Sade"), "une chanson compte");
            Check(!ListenRules.IsSong("spotify:ad:1", "Pub", "Marque") && !ListenRules.IsSong("spotify:episode:1", "Épisode", "Émission")
                && !ListenRules.IsSong(DemoSong.Id, "Démo", "Mixtape") && !ListenRules.IsSong("x", "Advertisement", "A")
                && !ListenRules.IsSong(null, "Vidéo", " "), "pub, podcast, démo : jamais");
            Check(ListenRules.Known("spotify", null) && !ListenRules.Known("browser", LyricsKind.NotFound) && !ListenRules.Known("browser", LyricsKind.Loading)
                && ListenRules.Known("browser", LyricsKind.Synced), "navigateur : seulement une chanson connue");
            Check(!ListenRules.Known("spotify", LyricsKind.NotFound, 70 * 60) && !ListenRules.Known("spotify", null, 40 * 60)
                && ListenRules.Known("spotify", LyricsKind.Synced, 20 * 60) && ListenRules.Known("spotify", null, 9 * 60) && ListenRules.Known("deezer", LyricsKind.NotFound, 0),
                "podcast ou émission : pas dans la rétro ; long titre avec paroles : oui");

            var rows = new List<ListenRow>();
            ListenRules.Add(rows, "2026-12-01", 9, "Vieux", "Ancien", "", 6000, 20);
            ListenRules.Add(rows, "2026-12-20", 21, "Beyoncé", "Halo", "I", 120, 1);
            ListenRules.Add(rows, "2026-12-20", 21, "Sade", "Pearls", "", 30, 0);
            ListenRules.Add(rows, "2026-12-20", 21, "Beyoncé", "Halo", "I", 60, 1);
            ListenRules.Add(rows, "2026-12-22", 22, "BEYONCE", "halo", "I", 180, 1);
            ListenRules.Add(rows, "2026-12-22", 8, "Tiakola", "Meuda", "", 90, 2);
            Check(rows.Count == 5 && rows[1].s == 180 && rows[1].n == 2, "même titre, même heure : une seule ligne");
            var r = Retro.Make(rows, "2026-12-16");
            Check(r.Minutes == 8 && r.SongCount == 2 && r.ArtistCount == 2, "minutes, titres et artistes de la semaine", r.Minutes + " " + r.SongCount + " " + r.ArtistCount);
            Check(r.Songs[0].Title == "halo" && r.Songs[0].Plays == 3 && r.Artists[0].Minutes == 6, "accents et majuscules réunis");
            Check(r.Moment == 2 && Near(r.Hours[21], 3.5) && Near(r.Hours[9], 0), "moment préféré : le soir");
            Check(Retro.Make(rows, "2026-11-01").Songs[0].Title == "Ancien", "sur un mois : l'ancien titre passe devant");
            Check(Retro.Make(new List<ListenRow>(), "2026-01-01").IsEmpty, "aucune écoute : bilan vide");
            Check(Retro.Slot(4) == 3 && Retro.Slot(5) == 0 && Retro.Slot(12) == 1 && Retro.Slot(23) == 3, "heures rangées par moment");
            var again = System.Text.Json.JsonSerializer.Deserialize<List<ListenRow>>(System.Text.Json.JsonSerializer.Serialize(rows));
            Check(again.Count == rows.Count && again[1].t == "Halo" && again[1].s == 180, "journal relu à l'identique");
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
            LyricsPanel();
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

        static void TypewriterStyle()
        {
            var line = new LyricLine { Time = 10, Text = "un  deux trois" };
            Check(Typewriter.Text(line) == "un deux trois", "espaces en trop retirées", Typewriter.Text(line));
            Check(Typewriter.Text(new LyricLine { Time = 0, Text = "" }) == "♪", "ligne vide → « ♪ »");
            Check(Typewriter.Characters(line, 14, 9) == 0, "avant la ligne : rien d'écrit");
            int start = Typewriter.Characters(line, 14, 10);
            Check(start >= 1 && start < 3, "au début : la 1re lettre", start.ToString());
            int full = Typewriter.Length(Typewriter.Text(line));
            Check(Typewriter.Characters(line, 14, 13.9) == full, "en fin de ligne : tout est écrit");
            Check(Typewriter.Characters(line, 14, 99) == full, "jamais plus que la ligne");
            var words = Typewriter.Text(line).Split(' ');
            int last = 0; bool monotone = true, synced = true;
            for (int step = 0; step <= 80; step++)
            {
                double p = 10 + step * 0.05;
                int n = Typewriter.Characters(line, 14, p);
                if (n < last) monotone = false;
                last = n;
                // les mots déjà allumés (sauf le dernier) sont entièrement écrits
                int lit = LyricsFrame.Make(new List<LyricLine> { line }, p).Lit;
                int needed = words.Take(Math.Max(0, lit - 1)).Sum(w => w.Length) + Math.Max(0, lit - 1);
                if (n < needed) synced = false;
            }
            Check(monotone, "les lettres ne reculent jamais");
            Check(synced, "synchronisé avec les mots allumés");

            var hits = Beat.Hits(new List<LyricLine> { new LyricLine { Time = 10, Text = "un deux trois", WordTimes = new double[] { 10, 10.1, 11 } }, new LyricLine { Time = 11.2, Text = "quatre" }, new LyricLine { Time = 14, Text = "" } });
            Check(hits.Count == 2 && hits[0].Time == 10 && hits[1].Time == 11.2, "halo : mots trop serrés sautés, début de phrase gardé");
            Check(Beat.Level(10, hits) > 0.99 && Beat.Level(10.6, hits) < 0.3, "halo : coup sur la phrase, puis retombée");
            Check(Beat.Level(40, hits) <= 0.36 && Beat.Level(3, new List<Beat.Hit>()) >= 0, "halo : calme quand personne ne chante");

            var timed = new LyricLine { Time = 20, Text = "Hello big world", WordTimes = new double[] { 20, 21, 22 } };
            Check(Typewriter.Characters(timed, 30, 20.95) == 5, "mots datés : 1er mot fini avant le 2e", Typewriter.Characters(timed, 30, 20.95).ToString());
            Check(Typewriter.Characters(timed, 30, 21.0) == 7, "mots datés : le 2e commence à son heure", Typewriter.Characters(timed, 30, 21.0).ToString());
            Check(Typewriter.Characters(timed, 30, 23) == 15, "mots datés : ligne complète");
            Check(Typewriter.Characters(new LyricLine { Time = 5, Text = "" }, null, 6) == 1, "ligne vide : « ♪ » affiché");
            Check(Typewriter.Prefix("été là", 3) == "été" && Typewriter.Prefix("ab", 9) == "ab" && Typewriter.Prefix("ab", -1) == "",
                "début de texte sans dépasser");
        }

        static void RapChunks()
        {
            var words = new[] { "un", "deux", "trois", "quatre", "cinq" };
            Check(RapChunk.Range(words, 1) == (0, 1), "1er mot seul");
            Check(RapChunk.Range(words, 3) == (0, 3), "3 mots ensemble");
            Check(RapChunk.Range(words, 4) == (3, 4), "4e mot : nouveau paquet");
            Check(RapChunk.Range(words, 99) == (3, 5), "jamais au-delà de la ligne");
            Check(RapChunk.Range(new[] { "anticonstitutionnellement", "oui" }, 2) == (1, 2), "mot très long : seul dans son paquet");
            Check(RapChunk.Range(new string[0], 3) == (0, 0), "ligne vide : pas de plantage");
            Check(RapChunk.Range(words, 0) == (0, 1), "0 mot allumé : le 1er quand même");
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
            foreach (var (t, ch, wantT, wantA) in new[]
            {
                ("Sade - Pearls (Official Video)", "SadeVEVO", "Pearls", "Sade"),
                ("Pearls", "Sade - Topic", "Pearls", "Sade"),
                ("Bohemian Rhapsody - Remastered 2011", "Queen", "Bohemian Rhapsody - Remastered 2011", "Queen"),
                ("Werenoi – Pyramide [Clip officiel]", "Label Music", "Pyramide", "Werenoi"),
            })
            {
                var web = LyricsMatch.Web(t, ch);
                Check(web.Title == wantT && web.Artist == wantA, "titre web « " + t + " »", web.ToString());
            }
            Check(!LyricsMatch.SameArtist("Drake", new List<string> { "Ninho" }), "artiste différent refusé");
            // issue #2 : « Today » de Guy2Bezbar affichait les paroles d'un autre artiste
            double? Sc(string t, string ar, double d) =>
                LyricsMatch.Score(t, ar, d, LyricsMatch.TitleVariants("Today"), LyricsMatch.Artists("Guy2Bezbar"), 180);
            Check(Sc("Today", "Jack Stauber", 180) == null, "même titre, autre artiste : refusé");
            Check(Sc("Today", "", 180) == null, "artiste inconnu : refusé");
            Check(Sc("Today", "Guy2Bezbar", 181) == 1, "bon titre, bon artiste : accepté");
            Check(Sc("Today", "Guy2Bezbar, Autre", 180) == 0, "artiste parmi plusieurs : accepté");
            Check(Sc("Today", "Guy2Bezbar", 195) == null, "durée trop différente : refusé");
            Check(Sc("Today Again", "Guy2Bezbar", 186) == null, "titre proche, autre durée : refusé");
            Check(Sc("Today Again", "Guy2Bezbar", 180) > 3, "titre proche : seulement en dernier recours");
        }

        static void Demo()
        {
            var lines = DemoSong.Lyrics().Lines;
            Check(lines.Count == 13 && lines[12].Time < DemoSong.Duration, "chanson inventée : 12 lignes et une fin");
            var shown = lines.SelectMany(l => EmojiWords.Picks(l.Text)).Select(p => p.Emoji).ToList();
            foreach (var e in new[] { "🇧🇪", "🇲🇦", "💰", "🔥" }) Check(shown.Contains(e), "la démo montre " + e);
            var art = ArtworkService.Process(DemoSong.Track().Thumbnail);
            Check(art?.Sharp != null && art.Colors.Length > 0, "pochette de la démo lisible");
            if (art == null) return;
            art.TrackId = DemoSong.Id;
            var d = SubjectCutout.PrepareAsync(art).GetAwaiter().GetResult();
            Check(d != null, "la démo montre l'horloge derrière l'artiste");
            if (d != null) Check(d.HeadTop > 0.2 && d.HeadTop < 0.32, "haut de la casquette bien repéré", d.HeadTop.ToString());
        }

        static void Emojis()
        {
            {
                // même règle que sur Mac : première moitié à gauche, milieu et fin à droite
                int left = 0, right = 0;
                var steps = new[] { 0, 1, 2, 3 }.Select(p => EmojiSides.Step(p, 4, ref left, ref right)).ToArray();
                Check(steps.SequenceEqual(new[] { 1, 3, 0, 2 }), "emoji du côté de son mot, de plus en plus loin", string.Join(",", steps));
                Check(!EmojiSides.Left(0, 1) && EmojiSides.Left(0, 3) && !EmojiSides.Left(1, 3), "mot seul ou au milieu : à droite");
            }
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
            // pays : indicatifs, villes, argot, mots écartés
            string First(string line) { var p = EmojiWords.Picks(line); return p.Count > 0 ? p[0].Emoji : null; }
            Check(EmojiWords.Normalize("+212") == "212" && EmojiWords.Normalize("(212),") == "212", "les chiffres restent dans le mot");
            Check(First("212") == "🇲🇦", "212 → Maroc");
            Check(First("on est +212") == "🇲🇦", "+212 → Maroc");
            Check(First("212, la famille") == "🇲🇦", "« 212, » → Maroc");
            Check(First("971 dans la place") == "🇬🇵", "971 → Guadeloupe");
            Check(First("direction Casablanca") == "🇲🇦", "Casablanca → Maroc");
            Check(First("Antwerpen centraal") == "🇧🇪", "Antwerpen → Belgique");
            Check(First("Bruxelles la nuit") == "🇧🇪", "Bruxelles → Belgique");
            Check(First("j'arrive d'Anvers") == "🇧🇪", "d'Anvers → Belgique");
            Check(!EmojiWords.Picks("nice car").Any(p => p.Emoji == "🇫🇷"), "« nice car » : pas de drapeau français");
            foreach (var (line, want) in new[] { ("I drive my car all night", "🚗"), ("elle pleure car il est parti", "😭"), ("ik dans met jou in de regen", "🕺"), ("she is crying in the rain", "😭"), ("je suis malade sans toi", "🤒") })
                Check(EmojiWords.Picks(line).Any(p => p.Emoji == want), "« " + line + " » donne " + want);
            Check(!EmojiWords.Picks("elle pleure car il est parti").Any(p => p.Emoji == "🚗"), "« car » en français : pas de voiture");
            Check(EmojiWords.Picks("monkey").Count == 0 && EmojiWords.Picks("the black one").Count == 0, "mots qui peuvent viser une personne : aucun emoji");
            Check(EmojiWords.Motion("❤️") == EmojiMotion.Beat && EmojiWords.Motion("🚗") == EmojiMotion.Drive && EmojiWords.Motion("🥖") == EmojiMotion.Pop, "mouvement selon l'emoji");
            foreach (var line in new[] { "vous êtes comme ça", "never mind what they told you", "the way that you are", "het is echt niet zo", "bouffon" })
                Check(EmojiWords.Picks(line).All(p => p.Emoji == "♾️"), "« " + line + " » : pas de faux emoji");
            Check(EmojiWords.Picks("rebeu").Count == 0 && EmojiWords.Picks("les rebeus").Count == 0, "mot ethnique : aucun emoji");
            Check(First("no cap") == "🧢", "cap → 🧢");
            Check(First("ik moet gaan") == null, "néerlandais « moet » : pas de champagne");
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
            bool Silver(Color[] s) => s.Length == 2 && s[0] == Color.FromRgb(242, 242, 247) && s[1] == Color.FromRgb(168, 171, 181);
            Check(Silver(Extract(Image((x, y) => ((byte)128, (byte)128, (byte)128)))), "pochette grise : blanc et argent");

            // pochettes en haute définition
            foreach (var (found, wanted, rank) in new[]
            {
                ("Love Deluxe", "Love Deluxe", 0), ("Take Care (Deluxe)", "Take Care", 1), ("Pyramide - Single", "Pyramide", 1),
                ("Stronger Than Pride", "Stronger Than Pride Remastered", 2),
                ("Love Story", "Love", -1), ("Scorpion", "Views", -1), ("", "Views", -1),
            })
                Check(ArtworkService.AlbumRank(found, wanted) == rank, "album « " + found + " » pour « " + wanted + " »");
            Check(ArtworkService.SameArtist("Ninho & Jul", "Ninho") && ArtworkService.SameArtist("Beyoncé", "Beyonce")
                  && !ArtworkService.SameArtist("Drake", "Sade") && !ArtworkService.SameArtist("Drake", ""), "artiste de la pochette");
            Check(ArtworkService.Sized("https://a.mzstatic.com/x/100x100bb.jpg", 3000) == "https://a.mzstatic.com/x/3000x3000bb.jpg"
                  && ArtworkService.Sized("https://a.mzstatic.com/x.jpg", 3000) == null, "adresse de la pochette HD");
            Check(ArtworkService.Enlargement(640) == 1.875 && ArtworkService.Enlargement(300) == 2
                  && ArtworkService.Enlargement(3000) == 1 && ArtworkService.Enlargement(32) == 1, "agrandissement mesuré");
            var mid = ArtworkService.SquareCrop(1280, 720);
            Check(mid != null && mid.Value.X == 280 && mid.Value.Width == 720 && ArtworkService.SquareCrop(640, 638) == null, "vignette 16:9 : carré du milieu");
            var dark = ArtworkService.Shrink(Pixels(i => (30, 30, 30)), 32, 32, 0, 0, 32);
            var light = ArtworkService.Shrink(Pixels(i => (230, 230, 230)), 32, 32, 0, 0, 32);
            Check(ArtworkService.Distance(dark, dark) == 0 && ArtworkService.Distance(dark, light) > 0.5, "même pochette reconnue, une autre refusée");
            var flat = Pixels(i => (90, 120, 150));
            ArtworkService.Sharpen(flat, 32, 32, 0.45);
            Check(flat.SequenceEqual(Pixels(i => (90, 120, 150))), "accentuation : un aplat ne change pas");
            var edge = Pixels(i => i % 32 < 16 ? (80, 80, 80) : (160, 160, 160));
            ArtworkService.Sharpen(edge, 32, 32, 0.45);
            Check(edge[(16 * 32 + 15) * 4] < 80 && edge[(16 * 32 + 16) * 4] > 160 && edge[(16 * 32 + 15) * 4 + 3] == 255, "accentuation : un bord devient plus net");

            // pixels BGRA d'une image 32 × 32
            byte[] Pixels(Func<int, (int r, int g, int b)> at)
            {
                var px = new byte[32 * 32 * 4];
                for (int i = 0; i < 32 * 32; i++)
                {
                    var (r, g, b) = at(i);
                    px[i * 4] = (byte)b; px[i * 4 + 1] = (byte)g; px[i * 4 + 2] = (byte)r; px[i * 4 + 3] = 255;
                }
                return px;
            }
            Check(Silver(ArtworkService.ColorsOf(Pixels(i => (i % 256, i % 256, i % 256)))), "dégradé de gris : blanc et argent");
            Check(Silver(ArtworkService.ColorsOf(Pixels(i => (150, 142, 130)))), "sépia très léger : blanc et argent");
            var red = ArtworkService.ColorsOf(Pixels(i => (220, 30, 30)));
            Check(red.Length == 2 && red.All(k => k.R > 240 && k.G < 150 && k.G == k.B) && red[1].G > red[0].G,
                "rouge uni : deux rouges, pas de teinte inventée", string.Join(" ", red));
            var two = ArtworkService.ColorsOf(Pixels(i => i < 512 ? (30, 70, 220) : (240, 140, 30)));
            Check(two.Length == 2 && two.Any(k => k.B > 240 && k.R < 100) && two.Any(k => k.R > 240 && k.B < 100),
                "moitié bleue, moitié orange : les deux", string.Join(" ", two));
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
            Check(s.UpdateNotifications && s.PendingLikes.Count == 0, "notification de mise à jour activée, aucun « J'aime » en attente");
            Check(s.EmojiBlocked != null && s.EmojiBlocked.Count == 0, "aucun emoji retiré au départ");
            Check(s.ClipEnabled, "clip en fond activé par défaut");
            Check(s.LyricsStyle == "giant", "style de paroles par défaut : mots géants");
            Check(Settings.LyricsStyles.Length == 6 && Settings.LyricsStyles.Take(3).SequenceEqual(new[] { "giant", "karaoke", "minimal" }),
                "anciens styles gardés (réglages déjà enregistrés)");
            Check(Settings.NextLyricsStyle("minimal") == "wave" && Settings.NextLyricsStyle("rap") == "giant"
                  && Settings.NextLyricsStyle("inconnu") == "giant", "style suivant (mini-lecteur)");
        }

        static string ClipJson(params (string artist, string name, string preview)[] items) => ClipJsonKind("music-video", items);

        static string ClipJsonKind(string kind, params (string artist, string name, string preview)[] items)
        {
            var results = items.Select(i =>
            {
                var r = new Dictionary<string, object>
                {
                    ["wrapperType"] = "track", ["kind"] = kind, ["artistName"] = i.artist, ["trackName"] = i.name,
                    ["trackViewUrl"] = "https://music.apple.com/be/music-video/x/1",
                };
                if (i.preview != null) r["previewUrl"] = i.preview;
                return r;
            }).ToList();
            return System.Text.Json.JsonSerializer.Serialize(new Dictionary<string, object> { ["resultCount"] = results.Count, ["results"] = results });
        }

        static void MusicVideo()
        {
            Check(ClipLayer.BatteryLow(true, 0.3f) && ClipLayer.BatteryLow(true, 0.05f), "30 % de batterie ou moins : pas de clip");
            Check(!ClipLayer.BatteryLow(true, 0.31f) && !ClipLayer.BatteryLow(false, 0.1f) && !ClipLayer.BatteryLow(true, 1f),
                "plus de 30 %, branché ou batterie inconnue : clip gardé");
            var today = new DateTime(2026, 12, 22, 12, 0, 0, DateTimeKind.Utc);
            Check(MusicVideoService.IsLeftover("copie-1.part", today.AddDays(-2), today) && MusicVideoService.IsLeftover(@"index2.json.42.TMP", today.AddHours(-25), today),
                "vieux téléchargement abandonné : supprimé");
            Check(!MusicVideoService.IsLeftover("a.part", today.AddHours(-2), today) && !MusicVideoService.IsLeftover("a.mp4", today.AddDays(-90), today)
                  && !MusicVideoService.IsLeftover("index2.json", today.AddDays(-90), today), "fichier récent, vidéo ou index : gardé");

            const string v = "https://video-ssl.itunes.apple.com/clip.m4v";

            var pick = MusicVideoMatch.Pick(ClipJson(("Autre Artiste", "Paris", v + "?bad"), ("Ninho", "Paris c'est magique (Clip officiel)", v)),
                                            "Paris c'est magique", "Ninho");
            Check(pick?.PreviewUrl == v, "bon artiste et bon titre (autre artiste ignoré)", pick?.PreviewUrl ?? "null");
            Check(pick?.PageUrl?.StartsWith("https://music.apple.com") == true, "lien Apple Music gardé");

            var live = ClipJson(("Dua Lipa", "Levitating (Live at the BRITs)", v + "?live"),
                                ("Dua Lipa", "Levitating (Lyric Video)", v + "?lyric"),
                                ("Dua Lipa", "Levitating (Official Music Video)", v));
            Check(MusicVideoMatch.Pick(live, "Levitating", "Dua Lipa")?.PreviewUrl == v, "version live et lyric video écartées");
            foreach (var (name, by, song, ok) in new[]
            {
                ("Sade - Pearls", "Sade", "Pearls", true),
                ("Pearls – Sade (Official Video)", "Sade", "Pearls", true),
                ("Ninho - Paris c'est magique [Clip officiel]", "Ninho, Jul", "Paris c’est magique (feat. Jul)", true),
                ("Queen - Bohemian Rhapsody", "Queen", "Bohemian Rhapsody - Remastered 2011", true),
                ("Pearls", "Sade", "Pearls", false),
                ("Sade - Pearls of Love", "Sade", "Pearls", false),
                ("Drake - Pearls", "Sade", "Pearls", false),
                ("", "Sade", "Pearls", false),
            })
                Check(ClipFolder.Matches(name, by, song) == ok, "dossier de clips : « " + name + " »");
            Check(MusicVideoMatch.Pick(ClipJson(("Dua Lipa", "Levitating (Lyric Video)", v + "?lyric"), ("Dua Lipa", "Levitating (Live)", v)),
                                       "Levitating", "Dua Lipa")?.PreviewUrl == v, "pas de clip officiel → version live acceptée");
            Check(!MusicVideoMatch.IsOfficial(MusicVideoMatch.Pick(ClipJson(("Dua Lipa", "Levitating (Live)", v)), "Levitating", "Dua Lipa"), "Levitating"),
                  "version live : la recherche continue ailleurs");
            Check(MusicVideoMatch.NeverWords.All(w => MusicVideoMatch.Pick(ClipJson(("Dua Lipa", "Levitating (" + w + ")", v)), "Levitating", "Dua Lipa") == null),
                  "paroles, teaser, karaoké… toujours refusés");
            Check(MusicVideoMatch.Pick(ClipJson(("Jul", "Un pur", v)), "Un pur", "Ninho, Jul")?.PreviewUrl == v, "clip au nom du deuxième artiste");
            Check(MusicVideoMatch.SecondArtist("Ninho, Jul") == "Jul" && MusicVideoMatch.SecondArtist("Ninho & Jul") == "Jul"
                  && MusicVideoMatch.SecondArtist("Ninho") == null, "deuxième artiste trouvé");
            Check(string.Join(",", MusicVideoMatch.Countries("BE")) == "be,fr,us,gb,ca" && string.Join(",", MusicVideoMatch.Countries("419")) == "fr,us,gb,be,ca",
                  "pays cherchés sans doublon", string.Join(",", MusicVideoMatch.Countries("BE")));
            Check(MusicVideoMatch.KeepDays(true) == 30 && MusicVideoMatch.KeepDays(false) == 7, "« pas de clip » revérifié après 7 jours");
            Check(MusicVideoMatch.Pick(ClipJson(("Artiste", "Chanson (Live)", v)), "Chanson (Live)", "Artiste") != null,
                  "live accepté si le titre joué est live");

            Check(MusicVideoMatch.Pick(ClipJson(("Taylor Swift", "Love Story", v)), "Love", "Taylor Swift") == null, "« Love » ≠ « Love Story »");
            Check(MusicVideoMatch.Pick(ClipJson(("Drake Bell", "Found a Way", v)), "Found a Way", "Drake") == null, "« Drake » ≠ « Drake Bell »");
            Check(MusicVideoMatch.Pick(ClipJson(("Beyonce", "Halo", v)), "Halo", "Beyoncé")?.PreviewUrl == v, "accents ignorés (Beyoncé = Beyonce)");
            Check(MusicVideoMatch.Pick(ClipJson(("Ninho & Jul", "Un pur", v)), "Un pur (feat. Jul)", "Ninho")?.PreviewUrl == v, "feat. et duo reconnus");
            Check(MusicVideoMatch.Pick(ClipJson(("Ninho", "Paris", null)), "Paris", "Ninho") == null, "sans extrait vidéo → pas de clip");
            Check(MusicVideoMatch.Pick(ClipJsonKind("song", ("Ninho", "Paris", v)), "Paris", "Ninho") == null, "un morceau audio n'est pas un clip");
            Check(MusicVideoMatch.Pick(ClipJson(("Ninho", "Paris", "http://insecure/clip.m4v")), "Paris", "Ninho") == null, "adresse non sécurisée refusée");
            Check(MusicVideoMatch.Pick("pas du json", "Paris", "Ninho") == null, "réponse illisible → pas de clip");
            Check(MusicVideoMatch.Pick(ClipJson(), "Paris", "Ninho") == null, "aucun résultat → pas de clip");

            Check(MusicVideoMatch.CacheKey("Ninho, Jul", "Un pur (feat. Jul) - Remastered 2020") == MusicVideoMatch.CacheKey("Ninho", "Un pur"),
                  "même clé de cache pour le même titre");
            Check(MusicVideoMatch.SearchTerm("Ninho", "Un pur (feat. Jul)") == "Ninho Un pur", "recherche sans « feat. » dans le titre");

            var now = DateTime.UtcNow;
            var files = new List<(string name, long size, DateTime date)>
            {
                ("vieux", 200, now.AddSeconds(-300)), ("moyen", 200, now.AddSeconds(-200)), ("recent", 200, now.AddSeconds(-100)),
            };
            Check(MusicVideoMatch.Evict(files, 450).SequenceEqual(new[] { "vieux" }), "cache plein : le plus ancien part");
            Check(MusicVideoMatch.Evict(files, 1000).Count == 0, "cache sous la limite : rien ne part");
            Check(MusicVideoMatch.Hash("a") == MusicVideoMatch.Hash("a") && MusicVideoMatch.Hash("a") != MusicVideoMatch.Hash("b")
                  && MusicVideoMatch.Hash("a").Length == 16, "nom de fichier stable");
            Check(MusicVideoMatch.Hash("a") == "af63dc4c8601ec8c", "même nom de fichier que sur Mac (FNV-1a)", MusicVideoMatch.Hash("a"));

            var rate = new RateWindow(3, 60);
            var t0 = DateTime.UtcNow;
            bool a1 = rate.Allow(t0), a2 = rate.Allow(t0), a3 = rate.Allow(t0), a4 = rate.Allow(t0);
            Check(a1 && a2 && a3 && !a4, "au plus 3 requêtes par minute");
            Check(rate.Allow(t0.AddSeconds(61)), "de nouveau permis une minute plus tard");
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
            Check(RateLimit.Seconds("42") == 42 && RateLimit.Seconds(null) == 30 && RateLimit.Seconds("abc") == 30, "limite Spotify : attente lue");
            Check(new[] { "like", "Titres LIKÉS", "mes favoris", "Coup de cœur", "coups de coeur" }.All(LikedSongs.Matches), "recherche : titres likés reconnus");
            Check(!LikedSongs.Matches("Ninho") && !LikedSongs.Matches("Like a Prayer") && !LikedSongs.Matches("") && !LikedSongs.Matches(null), "recherche : pas de carte pour le reste");
            {
                // logo de Spotify (fond transparent) : pas une pochette ; coins à peine arrondis : si
                var cover = Enumerable.Repeat((byte)255, 32 * 32 * 4).ToArray();
                Check(!ArtworkService.IsLogo(cover), "pochette pleine acceptée");
                for (int i = 0; i < 20; i++) cover[i * 4 + 3] = 0;
                Check(!ArtworkService.IsLogo(cover), "pochette aux coins arrondis acceptée");
                for (int i = 0; i < 220; i++) cover[i * 4 + 3] = 0;
                Check(ArtworkService.IsLogo(cover), "logo sur fond transparent refusé");
            }
            {
                // flou du fond : un bord franc devient un dégradé lisse, sans marche d'escalier
                int w = 240;
                var px = new byte[w * w * 4];
                for (int i = 0; i < w * w; i++) for (int k = 0; k < 3; k++) px[i * 4 + k] = (byte)(i % w < w / 2 ? 40 : 200);
                ArtworkService.Soften(px, w, w, 4);
                int jump = 0;
                for (int x = 1; x < w; x++) jump = Math.Max(jump, Math.Abs(px[(120 * w + x) * 4] - px[(120 * w + x - 1) * 4]));
                Check(jump > 0 && jump <= 20, "fond flou : dégradé lisse", "saut max " + jump);
                Check(Math.Abs(px[(120 * w + 5) * 4] - 32) <= 1 && Math.Abs(px[(120 * w + 235) * 4] - 192) <= 1, "fond flou : teintes gardées loin du bord");

                // masque décalé de 3 pixels : le filtre guidé le recale sur le vrai bord de l'image
                int n = 64;
                var guide = new float[n * n];
                var soft = new float[n * n];
                for (int y = 0; y < n; y++)
                    for (int x = 0; x < n; x++) { guide[y * n + x] = x < 32 ? 0.1f : 0.9f; soft[y * n + x] = x < 35 ? 1f : 0f; }
                var (ka, kb) = SubjectCutout.GuidedFilter(guide, soft, n, 7, 4e-4f);
                float At(int x) => ka[32 * n + x] * guide[32 * n + x] + kb[32 * n + x];
                Check(At(31) > 0.8f && At(31) - At(32) > 0.4f, "découpe calée sur le bord de l'image", At(31) + " / " + At(32));
            }
            {
                var last = new TrackInfo { Id = "a", Title = "Un", Artist = "Sade", Album = "Love Deluxe" };
                Check(MediaWatcher.SameAlbum(last, "love deluxe", "Sade"), "titre suivant du même album : même pochette");
                Check(!MediaWatcher.SameAlbum(last, "Diamond Life", "Sade") && !MediaWatcher.SameAlbum(last, "Love Deluxe", "Jul")
                      && !MediaWatcher.SameAlbum(last, "", "Sade") && !MediaWatcher.SameAlbum(null, "Love Deluxe", "Sade"),
                      "autre album, autre artiste ou album inconnu : pochette à vérifier");
            }
            {
                System.Text.Json.JsonElement Json(string s) => System.Text.Json.JsonDocument.Parse(s).RootElement;
                string T(string id) => "{\"id\":\"" + id + "\",\"name\":\"" + id + "\",\"uri\":\"spotify:track:" + id + "\",\"duration_ms\":1000}";
                var page = SpotifyApi.ParseLikedPage(Json("{\"next\":\"https://x\",\"items\":[{\"track\":" + T("a") + "},{\"track\":null}]}"));
                Check(page.tracks.Count == 1 && page.more, "titres likés : il reste une page");
                Check(!SpotifyApi.ParseLikedPage(Json("{\"next\":null,\"items\":[]}")).more, "titres likés : dernière page");
                var queue = SpotifyApi.ParseQueue(Json("{\"currently_playing\":" + T("a") + ",\"queue\":[" + T("b") + ",null," + T("c") + "," + T("d") + "]}"), 2);
                Check(queue.Select(t => t.Id).SequenceEqual(new[] { "b", "c" }), "à suivre : les premiers titres de la file");
                Check(SpotifyApi.ParseQueue(Json("{\"currently_playing\":" + T("a") + ",\"queue\":[" + T("a") + "," + T("a") + "]}"), 5).Count == 0
                      && SpotifyApi.ParseQueue(Json("{}"), 5).Count == 0, "à suivre : rien si Spotify répète le titre en cours");
            }
            {
                Check(PendingLikes.Refused(400) && PendingLikes.Refused(403) && !PendingLikes.Refused(401) && !PendingLikes.Refused(429) && !PendingLikes.Refused(503),
                    "J'aime en attente : abandonné seulement sur un refus définitif");
                var pending = new Dictionary<string, bool> { ["a"] = true, ["b"] = false };
                Check(PendingLikes.Done(pending, "a", true) && !PendingLikes.Done(pending, "b", true) && !PendingLikes.Done(pending, "c", true)
                      && pending.Count == 1, "J'aime en attente : gardé si on a changé d'avis pendant l'envoi");
            }
            {
                var second = new System.Drawing.Rectangle(1920, 100, 1000, 800);
                Check(ScreenPlace.Bottom(second, 350, 500, 12, false) == (2558, 388), "mini-lecteur : en bas à droite du deuxième écran");
                Check(ScreenPlace.Bottom(second, 200, 40, 40, true) == (2320, 820), "message : en bas au milieu");
                Check(ScreenPlace.Bottom(second, 350, 900, 12, false).Y == 100, "fenêtre trop haute : le haut reste visible");
            }
            {
                System.Drawing.Rectangle At(int px, int py) => new System.Drawing.Rectangle(px, py, 0, 0);
                var area = new System.Drawing.Rectangle(0, 0, 1920, 1040);
                Check(MenuPlace.Corner(area, At(1700, 1060), 300, 500, 8) == (1550, 532), "menu : au-dessus de l'icône, jamais sur la barre des tâches");
                Check(MenuPlace.Corner(area, At(1910, 1060), 300, 500, 8).X == 1612, "menu : ne dépasse pas à droite");
                Check(MenuPlace.Corner(new System.Drawing.Rectangle(0, 40, 1920, 1040), At(1700, 20), 300, 500, 8) == (1550, 48), "menu : barre des tâches en haut, il s'ouvre dessous");
                Check(MenuPlace.Corner(new System.Drawing.Rectangle(-1280, 0, 1280, 984), At(-5, 1000), 450, 700, 12) == (-462, 272), "menu : écran de gauche agrandi");
                Check(MenuPlace.Corner(area, At(1700, 1060), 300, 1200, 8).Y == 8, "menu trop grand : le haut reste visible");
            }
            {
                // un titre de page, trois boutons côte à côte, puis deux lignes
                var lines = new[] { 0, 1, 1, 1, 2, 3 };
                Check(MenuNav.Vertical(lines, -1, 1) == 0 && MenuNav.Vertical(lines, -1, -1) == 5, "menu : première flèche");
                Check(MenuNav.Vertical(lines, 2, 1) == 4 && MenuNav.Vertical(lines, 4, -1) == 1, "menu : haut et bas sautent toute la rangée de boutons");
                Check(MenuNav.Vertical(lines, 5, 1) == 0 && MenuNav.Vertical(lines, 0, -1) == 5, "menu : la sélection fait le tour");
                Check(MenuNav.Beside(lines, 1, 1) == 2 && MenuNav.Beside(lines, 3, 1) == 3 && MenuNav.Beside(lines, 4, -1) == 4, "menu : gauche et droite restent sur la rangée");
                Check(MenuNav.Vertical(new int[0], -1, 1) == -1 && MenuNav.Vertical(new[] { 7 }, 0, 1) == 0, "menu : vide ou une seule ligne");
            }
            {
                var np = new object[] { new object(), new object() };
                var player = new NowPlaying();
                var red = new[] { System.Windows.Media.Colors.Red };
                player.ShareClipColors(np[0], red);
                player.ShareClipColors(np[1], null);
                Check(player.SceneColors == red, "couleurs du clip : une autre scène sans clip ne les efface pas");
                player.ShareClipColors(np[0], null);
                Check(player.SceneColors == null, "clip parti : retour aux couleurs de la pochette");
            }
            Check(Uninstaller.PathOf("\"C:\\Users\\a b\\Desktop\\Mixtape\\unins000.exe\" /x") == "C:\\Users\\a b\\Desktop\\Mixtape\\unins000.exe", "désinstalleur : chemin entre guillemets");
            Check(Uninstaller.PathOf("C:\\Mixtape\\unins001.exe") == "C:\\Mixtape\\unins001.exe", "désinstalleur : chemin sans guillemets");
            Check(Uninstaller.PathOf("C:\\Windows\\cmd.exe") == null && Uninstaller.PathOf("unins000.exe") == null && Uninstaller.PathOf(null) == null, "désinstalleur : rien d'autre n'est lancé");
            {
                const string roaming = @"C:\Users\a\AppData\Roaming", local = @"C:\Users\a\AppData\Local";
                string Store(string path) => Distribution.Private(path, "Nom.Mixtape_1a2b", roaming, local);
                Check(Store(roaming + @"\Mixtape\journal.txt") == local + @"\Packages\Nom.Mixtape_1a2b\LocalCache\Roaming\Mixtape\journal.txt", "Store : journal retrouvé dans le dossier privé");
                Check(Store(local + @"\Mixtape\Clips") == local + @"\Packages\Nom.Mixtape_1a2b\LocalCache\Local\Mixtape\Clips", "Store : dossier local retrouvé");
                Check(Store(@"C:\Users\a\Pictures\Mixtape\b.png") == @"C:\Users\a\Pictures\Mixtape\b.png" && Store(Store(local + @"\Mixtape")) == Store(local + @"\Mixtape"), "Store : les images ne bougent pas, un chemin déjà privé non plus");
                Check(!Distribution.IsStore && Native.ScreensaverAvailable && Distribution.Visible(roaming) == roaming, "hors du Store : rien ne change");
            }
            Check(Uninstaller.IsScoop(@"C:\Users\a\scoop\apps\mixtape\current\Mixtape.exe") && !Uninstaller.IsScoop(@"C:\Users\a\AppData\Local\Programs\Mixtape\Mixtape.exe"), "version Scoop reconnue");
            Check(LikedSongs.PageUrl("youtubemusic") != null && LikedSongs.PageUrl("applemusic") == null, "page des likes selon le service");
            Check(RateLimit.Seconds("0") == 1 && RateLimit.Seconds("999999") == 86400, "limite Spotify : attente bornée");
            Check(RateLimit.Label(42) == "42 s" && RateLimit.Label(61) == "2 min" && RateLimit.Label(7000) == "2 h", "limite Spotify : durée lisible");

            var img = ShareMoment.Render(new ShareMoment.Moment
            {
                Title = "Titre", Artist = "Artiste", Line = "une ligne de paroles", Lit = 2,
                Accent = System.Windows.Media.Colors.HotPink,
            });
            Check(img.PixelWidth == 1080 && img.PixelHeight == 1920, "image 1080 × 1920", $"{img.PixelWidth}×{img.PixelHeight}");
        }
    }
}
