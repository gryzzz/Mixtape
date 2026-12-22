using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace Mixtape.Core
{
    public sealed class LyricLine
    {
        public double Time;
        public string Text;
        /// <summary>Heure de chaque mot, quand les paroles la donnent (format LRC « enrichi » : &lt;mm:ss.xx&gt;).</summary>
        public double[] WordTimes;
    }

    /// <summary>Durée relative d'un mot chanté : à peu près son nombre de syllabes.</summary>
    public static class SungWord
    {
        private const string Vowels = "aeiouyàâäéèêëîïôöùûüœæáíóúãõåøı";

        public static double Weight(string word)
        {
            int groups = 0;
            bool inVowel = false;
            foreach (var c in word.ToLowerInvariant())
            {
                bool v = Vowels.IndexOf(c) >= 0;
                if (v && !inVowel) groups++;
                inVowel = v;
            }
            return Math.Max(1, groups);
        }
    }

    public enum LyricsKind { Loading, Synced, PlainOnly, Instrumental, NotFound }

    public sealed class LyricsResult
    {
        public LyricsKind Kind;
        public List<LyricLine> Lines = new List<LyricLine>();
        /// <summary>Texte entier quand les paroles existent sans les heures (Kind = PlainOnly).</summary>
        public string Plain;
        /// <summary>Réponse définitive (aucune erreur réseau en chemin) : on peut la garder en mémoire.</summary>
        public bool Sure = true;
    }

    /// <summary>
    /// Horloge des paroles : la position ne recule jamais à cause d'une petite correction
    /// (nouvelle mesure de Spotify, réglage du décalage). Les mots déjà allumés restent allumés :
    /// on attend que la lecture rattrape. Un vrai retour en arrière (plus de 1,5 s) passe.
    /// </summary>
    public sealed class LyricsClock
    {
        /// <summary>Avance fixe : le mot apparaît pile avec la voix.</summary>
        public const double Lead = 0.2;
        private double _last = double.NegativeInfinity;
        private object _key;

        public double Position(double raw, object key)
        {
            if (!ReferenceEquals(key, _key)) { _key = key; _last = raw; return raw; }
            if (raw < _last && _last - raw < 1.5) return _last;
            _last = raw;
            return raw;
        }
    }

    /// <summary>
    /// Paroles synchronisées gratuites depuis lrclib.net (base libre, sans clé, faite pour ça).
    /// Même logique que LRCLib côté Mac : garder les deux identiques.
    /// </summary>
    public static class LyricsService
    {
        private static readonly HttpClient Http = CreateClient();
        private static readonly Dictionary<string, LyricsResult> Cache = new Dictionary<string, LyricsResult>();

        private static HttpClient CreateClient()
        {
            var c = new HttpClient { Timeout = TimeSpan.FromSeconds(10) };
            c.DefaultRequestHeaders.UserAgent.ParseAdd("Mixtape (https://github.com/gryzzz/mixtape)");
            return c;
        }

        public static bool IsCached(string id)
        {
            lock (Cache) return Cache.ContainsKey(id);
        }

        public static async Task<LyricsResult> FetchAsync(TrackInfo t)
        {
            lock (Cache) { if (Cache.TryGetValue(t.Id, out var cached)) return cached; }
            var (stored, fresh) = await Task.Run(() => { var r = LyricsDisk.Load(t.Id, out var f); return (r, f); });
            if (stored != null)
            {
                lock (Cache) { Cache[t.Id] = stored; }
                if (!fresh) _ = RefreshAsync(t, stored);
                return stored;
            }
            var result = await FetchUncached(t.Title, t.Artist, t.Album, t.Duration);
            // une erreur réseau : on ne retient pas « introuvable », on réessaiera
            if (result.Sure || result.Kind == LyricsKind.Synced) Keep(result, t);
            return result;
        }

        /// <summary>De meilleures paroles sont arrivées pour ce titre (identifiant), déjà affiché avec celles du disque.</summary>
        public static event Action<string, LyricsResult> Improved;

        /// <summary>
        /// Garde un résultat en mémoire et sur le disque. Durée inconnue (lecteur web qui démarre) :
        /// le bon titre n'est pas certain, donc pas sur le disque.
        /// </summary>
        private static void Keep(LyricsResult result, TrackInfo t)
        {
            lock (Cache) { Cache[t.Id] = result; }
            if (t.Duration <= 0) return;
            _ = Task.Run(() => { LyricsDisk.Save(result, t.Id); LyricsDisk.Clean(); });
        }

        /// <summary>Paroles du disque anciennes : on regarde s'il existe mieux, sans faire attendre.</summary>
        private static async Task RefreshAsync(TrackInfo t, LyricsResult stored)
        {
            var result = await FetchUncached(t.Title, t.Artist, t.Album, t.Duration);
            // jamais moins bien que ce qu'on a : une version synchronisée ne disparaît pas
            if (!(result.Kind == LyricsKind.Synced
                || (result.Sure && stored.Kind != LyricsKind.Synced && result.Kind != LyricsKind.NotFound))) return;
            Keep(result, t);
            if (!Same(result, stored)) Improved?.Invoke(t.Id, result);
        }

        private static bool Same(LyricsResult a, LyricsResult b) =>
            a.Kind == b.Kind && a.Plain == b.Plain && a.Lines.Count == b.Lines.Count
            && a.Lines.Zip(b.Lines, (x, y) => x.Text == y.Text && Math.Abs(x.Time - y.Time) < 0.001).All(same => same);

        private enum Reply { Ok, NotFound, Failed }

        private sealed class Item
        {
            public string Track, Artist, Synced, Plain;
            public bool Instrumental;
            public double Duration;
            public bool IsSynced => Synced.Trim().Length > 0;
            public string PlainText => Plain.Trim().Replace("\r\n", "\n");
            public bool HasPlain => PlainText.Length > 0;

            public static Item From(JsonElement e) => new Item
            {
                Track = Str(e, "trackName"),
                Artist = Str(e, "artistName"),
                Synced = Str(e, "syncedLyrics"),
                Plain = Str(e, "plainLyrics"),
                Instrumental = e.TryGetProperty("instrumental", out var i) && i.ValueKind == JsonValueKind.True,
                Duration = e.TryGetProperty("duration", out var d) && d.ValueKind == JsonValueKind.Number ? d.GetDouble() : 0,
            };
        }

        public static async Task<LyricsResult> FetchUncached(string title, string artist, string album, double duration)
        {
            var artists = LyricsMatch.Artists(artist ?? "");
            var primary = artists.Count > 0 ? artists[0] : artist ?? "";
            var titles = LyricsMatch.TitleVariants(title ?? "");
            var clean = titles.Count > 1 ? titles[1] : titles[0];
            var bare = titles[titles.Count - 1];
            bool sure = true;
            var pool = new List<Item>();

            // Le meilleur résultat trouvé jusqu'ici : synchronisé, bon titre, bon artiste, durée à ±3 s
            Item Good() => pool.Where(i => i.IsSynced)
                .Select(i => (item: i, sc: Score(i, titles, artists, duration)))
                .Where(x => x.sc.HasValue && x.sc.Value <= 3)
                .OrderBy(x => x.sc.Value).Select(x => x.item).FirstOrDefault();

            // 1. Correspondance exacte (LRCLIB tolère ±2 s sur la durée)
            if (duration > 0 && !string.IsNullOrWhiteSpace(album))
            {
                var (reply, json) = await Get("/api/get", new Dictionary<string, string>
                {
                    ["track_name"] = title,
                    ["artist_name"] = primary,
                    ["album_name"] = album,
                    ["duration"] = ((int)Math.Round(duration)).ToString(CultureInfo.InvariantCulture),
                });
                if (reply == Reply.Ok && json.ValueKind == JsonValueKind.Object)
                {
                    var item = Item.From(json);
                    if (item.Instrumental) return new LyricsResult { Kind = LyricsKind.Instrumental };
                    var r = FromItem(item);
                    if (r.Kind == LyricsKind.Synced) return r;
                    pool.Add(item);
                }
                else if (reply == Reply.Failed) sure = false;
            }

            // 2. Recherches de plus en plus larges, on s'arrête dès qu'un bon résultat apparaît
            var queries = new List<Dictionary<string, string>>
            {
                new Dictionary<string, string> { ["track_name"] = clean, ["artist_name"] = primary },
                new Dictionary<string, string> { ["q"] = bare + " " + primary },
            };
            if (bare != clean) queries.Add(new Dictionary<string, string> { ["track_name"] = bare, ["artist_name"] = primary });
            queries.Add(new Dictionary<string, string> { ["track_name"] = bare });
            foreach (var q in queries)
            {
                var g = Good();
                if (g != null) return FromItem(g);
                var (reply, json) = await Get("/api/search", q);
                if (reply == Reply.Ok && json.ValueKind == JsonValueKind.Array)
                    pool.AddRange(json.EnumerateArray().Where(e => e.ValueKind == JsonValueKind.Object).Select(Item.From));
                else if (reply == Reply.Failed) sure = false;
            }

            // 3. Le plus proche parmi ce qui reste acceptable
            var ranked = pool.Select(i => (item: i, sc: Score(i, titles, artists, duration)))
                .Where(x => x.sc.HasValue).OrderBy(x => x.sc.Value).Select(x => x.item).ToList();
            var best = ranked.FirstOrDefault(i => i.IsSynced);
            if (best != null) return FromItem(best);
            if (ranked.Count > 0 && ranked[0].Instrumental) return new LyricsResult { Kind = LyricsKind.Instrumental, Sure = sure };
            var plain = ranked.FirstOrDefault(i => i.HasPlain);
            if (plain != null) return new LyricsResult { Kind = LyricsKind.PlainOnly, Plain = plain.PlainText, Sure = sure };
            return new LyricsResult { Kind = LyricsKind.NotFound, Sure = sure };
        }

        /// <summary>Plus c'est bas, mieux c'est. null = ce n'est pas ce titre.</summary>
        private static double? Score(Item item, List<string> titles, List<string> artists, double duration) =>
            LyricsMatch.Score(item.Track, item.Artist, item.Duration, titles, artists, duration);

        private static LyricsResult FromItem(Item e)
        {
            if (e.Instrumental) return new LyricsResult { Kind = LyricsKind.Instrumental };
            if (e.IsSynced)
            {
                var lines = Parse(e.Synced);
                if (lines.Count > 0) return new LyricsResult { Kind = LyricsKind.Synced, Lines = lines };
            }
            if (e.HasPlain) return new LyricsResult { Kind = LyricsKind.PlainOnly, Plain = e.PlainText };
            return new LyricsResult { Kind = LyricsKind.NotFound };
        }

        private static string Str(JsonElement e, string name) =>
            e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? "" : "";

        private static async Task<(Reply, JsonElement)> Get(string path, Dictionary<string, string> query)
        {
            try
            {
                var url = "https://lrclib.net" + path + "?" + Query(query);
                using var resp = await Http.GetAsync(url);
                if (resp.StatusCode == System.Net.HttpStatusCode.NotFound) return (Reply.NotFound, default);
                if (!resp.IsSuccessStatusCode) return (Reply.Failed, default);
                var text = await resp.Content.ReadAsStringAsync();
                using var doc = JsonDocument.Parse(text);
                return (Reply.Ok, doc.RootElement.Clone());
            }
            catch { return (Reply.Failed, default); }
        }

        private static string Query(Dictionary<string, string> q) =>
            string.Join("&", q.OrderBy(kv => kv.Key, StringComparer.Ordinal)
                .Select(kv => Uri.EscapeDataString(kv.Key) + "=" + Uri.EscapeDataString(kv.Value ?? "")));

        /// <summary>Lit le format LRC : « [01:23.45] paroles »</summary>
        public static List<LyricLine> Parse(string lrc)
        {
            var raw = new List<LyricLine>();
            double shift = 0;
            foreach (var full in lrc.Split('\n'))
            {
                var line = full.Trim();
                var times = new List<double>();
                while (line.StartsWith("["))
                {
                    int close = line.IndexOf(']');
                    if (close < 0) break;
                    var tag = line.Substring(1, close - 1);
                    var parts = tag.Split(new[] { ':' }, 2);
                    if (parts.Length != 2) break;
                    if (parts[0].Trim().Equals("offset", StringComparison.OrdinalIgnoreCase))
                    {
                        // décalage global du fichier, en millisecondes (positif = paroles plus tôt)
                        if (double.TryParse(parts[1].Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out var ms)) shift = ms / 1000;
                        line = line.Substring(close + 1);
                        continue;
                    }
                    if (!double.TryParse(parts[0], NumberStyles.Float, CultureInfo.InvariantCulture, out var m)
                        || !double.TryParse(parts[1].Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out var s))
                        break;
                    times.Add(m * 60 + s);
                    line = line.Substring(close + 1);
                }
                var (text, wordTimes) = WordTags(line);
                foreach (var t in times) raw.Add(new LyricLine { Time = t, Text = text, WordTimes = wordTimes });
            }
            foreach (var l in raw)
            {
                l.Time = Math.Max(0, l.Time - shift);
                if (l.WordTimes != null && shift != 0) l.WordTimes = l.WordTimes.Select(w => Math.Max(0, w - shift)).ToArray();
            }
            return raw.OrderBy(l => l.Time).ToList();
        }

        /// <summary>Paroles « enrichies » : &lt;mm:ss.xx&gt; avant chaque mot. Texte propre + heure de chaque mot.</summary>
        public static (string text, double[] times) WordTags(string raw)
        {
            if (raw.IndexOf('<') < 0) return (raw.Trim(), null);
            var words = new List<string>();
            var times = new List<double>();
            double? current = null;
            int i = 0;
            while (i < raw.Length)
            {
                if (raw[i] == '<')
                {
                    int close = raw.IndexOf('>', i);
                    if (close > i)
                    {
                        var parts = raw.Substring(i + 1, close - i - 1).Split(new[] { ':' }, 2);
                        if (parts.Length == 2
                            && double.TryParse(parts[0], NumberStyles.Float, CultureInfo.InvariantCulture, out var m)
                            && double.TryParse(parts[1].Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out var sec))
                            current = m * 60 + sec;
                        i = close + 1;
                        continue;
                    }
                }
                // « < » sans « > » (ex. « I <3 you ») : gardé comme du texte, collé au mot qui suit
                int end = raw.IndexOf('<', raw[i] == '<' ? i + 1 : i);
                if (end < 0) end = raw.Length;
                foreach (var w in raw.Substring(i, end - i).Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries))
                {
                    words.Add(w);
                    times.Add(current ?? (times.Count > 0 ? times[times.Count - 1] : 0));
                }
                i = end;
            }
            var text = string.Join(" ", words);
            bool ok = words.Count > 0 && times.TrueForAll(t => t > 0);
            return (text, ok ? times.ToArray() : null);
        }
    }

    /// <summary>Nettoyage des titres et comparaison souple (accents, apostrophes, « feat. », « Remastered »…).</summary>
    public static class LyricsMatch
    {
        private static readonly Regex WebNoise = new Regex(
            @"\s*[\(\[][^\)\]]*\b(official|officiel|officielle|video|vidéo|clip|audio|lyrics?|paroles|visuali[sz]er|hd|hq|4k)\b[^\)\]]*[\)\]]",
            RegexOptions.IgnoreCase);

        /// <summary>
        /// Titres des vidéos web : « Sade - Pearls (Official Video) » de la chaîne « SadeVEVO » → Pearls, Sade.
        /// Windows ne dit pas quel site joue : on ne coupe au tiret que si l'artiste ou une mention
        /// « Official Video » le confirme.
        /// </summary>
        public static (string Title, string Artist) Web(string title, string artist)
        {
            var channel = (artist ?? "").Trim();
            var bare = Regex.Replace(title ?? "", @"\s+", " ").Trim();
            if (channel.EndsWith(" - Topic", StringComparison.Ordinal)) return (bare, channel.Substring(0, channel.Length - 8));
            if (channel.EndsWith("VEVO", StringComparison.Ordinal) && channel.Length > 4) channel = channel.Substring(0, channel.Length - 4).Trim();

            var cleaned = WebNoise.Replace(bare, "").Trim();
            bool noisy = cleaned != bare && cleaned.Length > 0;
            if (noisy) bare = cleaned;

            var normal = bare.Replace('–', '-').Replace('—', '-');
            int dash = normal.IndexOf(" - ", StringComparison.Ordinal);
            if (dash <= 0) return (bare, channel);
            string left = normal.Substring(0, dash).Trim(), right = normal.Substring(dash + 3).Trim();
            if (left.Length == 0 || right.Length == 0) return (bare, channel);
            var own = new List<string> { channel };
            if (SameArtist(left, own)) return (right, left);
            if (SameArtist(right, own)) return (left, right);
            return noisy ? (right, left) : (bare, channel);
        }

        /// <summary>Mots qui signalent une mention de version à enlever : « (Remastered 2011) », « - Live at… »</summary>
        private const string VersionWords = "remaster|live|version|edit|mix|mono|stereo|deluxe|bonus|acoustic|acoustique|explicit|clean|sped|slowed|reverb|from|bande originale|soundtrack|anniversary|demo|session";
        private const RegexOptions I = RegexOptions.IgnoreCase;

        /// <summary>Variantes du titre, de la plus fidèle à la plus courte (sans doublons).</summary>
        public static List<string> TitleVariants(string title)
        {
            var t = title ?? "";
            foreach (var (a, b) in new[] { ("’", "'"), ("‘", "'"), ("“", "\""), ("”", "\""), ("–", "-"), ("—", "-"), ("\u00A0", " ") })
                t = t.Replace(a, b);
            t = Squash(t);
            // 1. sans les invités : (feat. X), [with Y], « feat. Z » sans parenthèses
            var noFeat = Regex.Replace(t, @"\s*[\(\[](feat\.?|ft\.?|featuring|with|avec|prod\.?)\s[^\)\]]*[\)\]]", "", I);
            noFeat = Regex.Replace(noFeat, @"\s+(feat\.?|ft\.?|featuring)\s.*$", "", I);
            // 2. sans les mentions de version, entre parenthèses ou après un tiret
            var noVersion = Regex.Replace(noFeat, @"\s*[\(\[][^\)\]]*\b(" + VersionWords + @")[^\)\]]*[\)\]]", "", I);
            noVersion = Regex.Replace(noVersion, @"\s+-\s+[^-]*\b(" + VersionWords + @").*$", "", I);
            // 3. le titre nu : plus aucune parenthèse ni tiret
            var bare = Regex.Replace(noVersion, @"\s*[\(\[][^\)\]]*[\)\]]", "");
            bare = Regex.Replace(bare, @"\s+-\s+.*$", "");
            var output = new List<string>();
            foreach (var v in new[] { t, noFeat, noVersion, bare }.Select(Squash))
                if (v.Length > 0 && !output.Contains(v)) output.Add(v);
            if (output.Count == 0) output.Add(title ?? "");
            return output;
        }

        /// <summary>Les artistes séparés (« A, B &amp; C feat. D » → [A, B, C, D]).</summary>
        public static List<string> Artists(string artist)
        {
            var parts = Regex.Replace(artist, @"\s+(feat\.?|ft\.?|featuring|&|x|et|and|with)\s+", ",", I)
                .Split(',').Select(p => p.Trim()).Where(p => p.Length > 0);
            // l'artiste tel quel d'abord (certains noms contiennent « & »), puis chacun
            var output = new List<string> { artist.Split(',')[0].Trim() };
            foreach (var p in parts) if (!output.Contains(p)) output.Add(p);
            return output.Where(a => a.Length > 0).ToList();
        }

        /// <summary>
        /// Note d'un résultat : plus c'est bas, mieux c'est. null = ce n'est pas ce titre.
        /// L'artiste doit toujours correspondre : « Today » existe chez des dizaines d'artistes, et
        /// mieux vaut aucune parole que celles d'une autre chanson (issue #2).
        /// </summary>
        public static double? Score(string title, string artist, double length,
            List<string> titles, List<string> artists, double duration)
        {
            if (!SameTitle(title, titles) || !SameArtist(artist, artists)) return null;
            double gap = duration > 0 && length > 0 ? Math.Abs(length - duration) : 0;
            // une durée trop différente = autre version (live, remix…) : paroles décalées
            if (gap > 10) return null;
            if (ExactTitle(title, titles)) return gap;
            // titre seulement proche (« Love » / « Love You ») : la durée doit vraiment coller
            return gap <= 2 ? gap + 4 : (double?)null;
        }

        /// <summary>Le même titre, sans tolérer un début commun.</summary>
        public static bool ExactTitle(string found, List<string> variants)
        {
            var fv = TitleVariants(found);
            var names = new[] { Key(found), Key(fv[fv.Count - 1]) }.Where(n => n.Length > 0).ToList();
            return variants.Any(v => names.Contains(Key(v)));
        }

        public static bool SameTitle(string found, List<string> variants)
        {
            var fv = TitleVariants(found);
            var f = Key(fv[fv.Count - 1]);
            var full = Key(found);
            if (f.Length == 0) return false;
            foreach (var v in variants)
            {
                var k = Key(v);
                if (k.Length == 0) continue;
                if (k == f || k == full) return true;
                if (Math.Min(k.Length, f.Length) >= 4 && (k.StartsWith(f, StringComparison.Ordinal) || f.StartsWith(k, StringComparison.Ordinal))) return true;
            }
            return false;
        }

        public static bool SameArtist(string found, List<string> artists)
        {
            var f = Key(found);
            if (f.Length == 0) return false;
            return artists.Any(a =>
            {
                var k = Key(a);
                return k.Length > 0 && (f == k || (k.Length >= 3 && f.Contains(k)) || (f.Length >= 3 && k.Contains(f)));
            });
        }

        /// <summary>Lettres et chiffres seulement, en minuscules et sans accents (« Beyoncé » = « beyonce »).</summary>
        public static string Key(string s)
        {
            var d = (s ?? "").Replace("&", "and").Normalize(NormalizationForm.FormD);
            var sb = new StringBuilder();
            foreach (var c in d)
            {
                if (CharUnicodeInfo.GetUnicodeCategory(c) == UnicodeCategory.NonSpacingMark) continue;
                if (char.IsLetterOrDigit(c)) sb.Append(char.ToLowerInvariant(c));
            }
            return sb.ToString();
        }

        private static string Squash(string s) => Regex.Replace(s ?? "", @"\s+", " ").Trim();
    }

    /// <summary>Ligne affichée et nombre de mots « allumés ».</summary>
    public readonly struct LyricsFrame : IEquatable<LyricsFrame>
    {
        public readonly int Index;
        public readonly string Current;
        public readonly string Next;
        public readonly int Lit;

        public LyricsFrame(int index, string current, string next, int lit)
        {
            Index = index; Current = current; Next = next; Lit = lit;
        }

        public bool Equals(LyricsFrame o) => Index == o.Index && Lit == o.Lit;
        public override bool Equals(object obj) => obj is LyricsFrame f && Equals(f);
        public override int GetHashCode() => Index * 397 ^ Lit;

        private static string Display(string s) => string.IsNullOrWhiteSpace(s) ? "♪" : s;

        public static LyricsFrame Make(List<LyricLine> lines, double position)
        {
            if (lines.Count == 0 || position < lines[0].Time)
                return new LyricsFrame(-1, "♪", lines.Count > 0 ? Display(lines[0].Text) : "", 1);

            int lo = 0, hi = lines.Count - 1;
            while (lo < hi)
            {
                int mid = (lo + hi + 1) / 2;
                if (lines[mid].Time <= position) lo = mid; else hi = mid - 1;
            }
            var line = lines[lo];
            double? next = lo + 1 < lines.Count ? lines[lo + 1].Time : (double?)null;
            return new LyricsFrame(lo, Display(line.Text),
                lo + 1 < lines.Count ? Display(lines[lo + 1].Text) : "",
                LitWords(line, next, position));
        }

        /// <summary>
        /// Combien de mots de la ligne sont déjà chantés. Avec l'heure de chaque mot : exact.
        /// Sinon les mots se partagent le temps de la ligne selon leurs syllabes, comme quand on chante.
        /// </summary>
        private static int LitWords(LyricLine line, double? next, double position)
        {
            var words = line.Text.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
            if (words.Length == 0) return 1;
            if (line.WordTimes != null && line.WordTimes.Length == words.Length)
            {
                int n = 0;
                foreach (var t in line.WordTimes) if (t <= position) n++;
                return Math.Max(1, n);
            }
            double total = 0;
            var weights = new double[words.Length];
            for (int k = 0; k < words.Length; k++) { weights[k] = SungWord.Weight(words[k]); total += weights[k]; }
            double gap = (next ?? line.Time + 5) - line.Time;
            double span = Math.Min(gap * 0.92, Math.Max(0.8, total * 0.2));
            double elapsed = position - line.Time;
            double start = 0;
            int lit = 0;
            foreach (var w in weights)
            {
                if (elapsed >= span * start / total) lit++; else break;
                start += w;
            }
            return Math.Max(1, lit);
        }
    }

    /// <summary>
    /// Style « Machine à écrire » : combien de lettres de la ligne sont déjà tapées (même logique que sur Mac).
    /// Chaque mot commence à s'écrire quand il s'allume (heure du mot, ou partage du temps de la ligne par
    /// syllabes comme <see cref="LyricsFrame"/>), puis ses lettres arrivent vite (≤ 0,4 s, sans déborder).
    /// Les longueurs sont comptées en caractères affichés (StringInfo), pas en unités UTF-16.
    /// </summary>
    public static class Typewriter
    {
        private static string[] Words(LyricLine line) =>
            (line.Text ?? "").Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);

        /// <summary>Texte affiché : mots séparés par une seule espace (« ♪ » pour une ligne vide).</summary>
        public static string Text(LyricLine line)
        {
            var words = Words(line);
            return words.Length == 0 ? "♪" : string.Join(" ", words);
        }

        public static int Length(string s) => new StringInfo(s ?? "").LengthInTextElements;

        /// <summary>Les <paramref name="count"/> premiers caractères affichés de <paramref name="s"/>.</summary>
        public static string Prefix(string s, int count)
        {
            var info = new StringInfo(s ?? "");
            int n = Math.Max(0, Math.Min(count, info.LengthInTextElements));
            return n == 0 ? "" : info.SubstringByTextElements(0, n);
        }

        /// <summary>Heure où chaque mot commence à s'écrire, et fin de la ligne chantée.</summary>
        public static (double[] Starts, double End) WordStarts(LyricLine line, double? next)
        {
            var words = Words(line);
            if (words.Length == 0) return (new double[0], line.Time);
            if (line.WordTimes != null && line.WordTimes.Length == words.Length)
            {
                double last = line.WordTimes[line.WordTimes.Length - 1];
                double end = Math.Max(last + 0.3, Math.Min(next ?? last + 1, last + 1));
                return (line.WordTimes, end);
            }
            var weights = words.Select(SungWord.Weight).ToArray();
            double total = Math.Max(0.0001, weights.Sum());
            double gap = (next ?? line.Time + 5) - line.Time;
            double span = Math.Min(gap * 0.92, Math.Max(0.8, total * 0.2));
            var starts = new double[words.Length];
            double acc = 0;
            for (int k = 0; k < words.Length; k++) { starts[k] = line.Time + span * acc / total; acc += weights[k]; }
            return (starts, line.Time + span);
        }

        /// <summary>Nombre de caractères (espaces comprises) de <see cref="Text"/> à afficher à <paramref name="position"/>.</summary>
        public static int Characters(LyricLine line, double? next, double position)
        {
            var words = Words(line);
            if (words.Length == 0) return 1;   // « ♪ » tout de suite
            if (position < line.Time) return 0;
            var (starts, end) = WordStarts(line, next);
            int count = 0;
            for (int k = 0; k < words.Length; k++)
            {
                if (position < starts[k]) break;
                if (k > 0) count++;   // l'espace avant le mot
                int length = Length(words[k]);
                double stop = k + 1 < words.Length ? starts[k + 1] : end;
                double duration = Math.Min(0.4, Math.Max(0.04, (stop - starts[k]) * 0.85));
                double fraction = Math.Min(1, (position - starts[k]) / duration);
                int typed = Math.Min(length, Math.Max(1, (int)Math.Ceiling(length * fraction)));
                count += typed;
                if (typed < length) break;
            }
            return Math.Max(1, count);
        }
    }

    /// <summary>
    /// Style « Clip de rap » : les mots arrivent par paquets (3 mots ou ~14 lettres au plus),
    /// comme les sous-titres des clips et des vidéos TikTok (même logique que sur Mac).
    /// </summary>
    public static class RapChunk
    {
        /// <summary>Mots affichés [Start, End[ quand <paramref name="lit"/> mots sont chantés.</summary>
        public static (int Start, int End) Range(string[] words, int lit)
        {
            if (words == null || words.Length == 0) return (0, 0);
            int last = Math.Min(words.Length, Math.Max(1, lit)) - 1;
            int start = 0, count = 0, length = 0;
            for (int i = 0; i <= last; i++)
            {
                if (count > 0 && (length + words[i].Length > 14 || count >= 3)) { start = i; count = 0; length = 0; }
                count++;
                length += words[i].Length + 1;
            }
            return (start, last + 1);
        }
    }
}
