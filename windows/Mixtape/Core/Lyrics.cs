using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Net.Http;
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
    }

    /// <summary>Paroles synchronisées gratuites depuis lrclib.net</summary>
    public static class LyricsService
    {
        private static readonly HttpClient Http = CreateClient();
        private static readonly Dictionary<string, LyricsResult> Cache = new Dictionary<string, LyricsResult>();

        private static HttpClient CreateClient()
        {
            var c = new HttpClient { Timeout = TimeSpan.FromSeconds(12) };
            c.DefaultRequestHeaders.UserAgent.ParseAdd("Mixtape/3.2 (Windows)");
            return c;
        }

        public static async Task<LyricsResult> FetchAsync(TrackInfo t)
        {
            if (Cache.TryGetValue(t.Id, out var cached)) return cached;
            var result = await FetchUncached(t);
            Cache[t.Id] = result;
            return result;
        }

        private static async Task<LyricsResult> FetchUncached(TrackInfo t)
        {
            JsonElement? exact = await GetJson("https://lrclib.net/api/get?" + Query(new Dictionary<string, string>
            {
                ["track_name"] = t.Title,
                ["artist_name"] = t.PrimaryArtist,
                ["album_name"] = t.Album,
                ["duration"] = ((int)Math.Round(t.Duration)).ToString(CultureInfo.InvariantCulture),
            }));
            if (exact.HasValue)
            {
                var r = FromItem(exact.Value);
                if (r.Kind == LyricsKind.Synced || r.Kind == LyricsKind.Instrumental) return r;
            }

            JsonElement? list = await GetJson("https://lrclib.net/api/search?" + Query(new Dictionary<string, string>
            {
                ["track_name"] = CleanTitle(t.Title),
                ["artist_name"] = t.PrimaryArtist,
            }));
            if (list.HasValue && list.Value.ValueKind == JsonValueKind.Array)
            {
                var items = list.Value.EnumerateArray().ToList();
                double Dist(JsonElement e) =>
                    Math.Abs((e.TryGetProperty("duration", out var d) && d.ValueKind == JsonValueKind.Number ? d.GetDouble() : 0) - t.Duration);
                var synced = items.Where(e => Str(e, "syncedLyrics").Length > 0).OrderBy(Dist).ToList();
                if (synced.Count > 0) return FromItem(synced[0]);
                if (items.Any(e => e.TryGetProperty("instrumental", out var i) && i.ValueKind == JsonValueKind.True))
                    return new LyricsResult { Kind = LyricsKind.Instrumental };
                if (items.Any(e => Str(e, "plainLyrics").Length > 0))
                    return new LyricsResult { Kind = LyricsKind.PlainOnly };
            }
            if (exact.HasValue) return FromItem(exact.Value);
            return new LyricsResult { Kind = LyricsKind.NotFound };
        }

        private static LyricsResult FromItem(JsonElement e)
        {
            if (e.TryGetProperty("instrumental", out var i) && i.ValueKind == JsonValueKind.True)
                return new LyricsResult { Kind = LyricsKind.Instrumental };
            var synced = Str(e, "syncedLyrics");
            if (synced.Length > 0)
            {
                var lines = Parse(synced);
                if (lines.Count > 0) return new LyricsResult { Kind = LyricsKind.Synced, Lines = lines };
            }
            if (Str(e, "plainLyrics").Length > 0) return new LyricsResult { Kind = LyricsKind.PlainOnly };
            return new LyricsResult { Kind = LyricsKind.NotFound };
        }

        private static string Str(JsonElement e, string name) =>
            e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? "" : "";

        private static async Task<JsonElement?> GetJson(string url)
        {
            try
            {
                using var resp = await Http.GetAsync(url);
                if (!resp.IsSuccessStatusCode) return null;
                var text = await resp.Content.ReadAsStringAsync();
                using var doc = JsonDocument.Parse(text);
                return doc.RootElement.Clone();
            }
            catch { return null; }
        }

        private static string Query(Dictionary<string, string> q) =>
            string.Join("&", q.Select(kv => Uri.EscapeDataString(kv.Key) + "=" + Uri.EscapeDataString(kv.Value ?? "")));

        public static string CleanTitle(string title)
        {
            var t = Regex.Replace(title ?? "", @"\s*[\(\[](feat|ft|with|prod)[^\)\]]*[\)\]]", "", RegexOptions.IgnoreCase);
            t = Regex.Replace(t, @"\s+-\s+.*$", "");
            return t.Trim();
        }

        /// <summary>Lit le format LRC : « [01:23.45] paroles »</summary>
        public static List<LyricLine> Parse(string lrc)
        {
            var raw = new List<LyricLine>();
            foreach (var full in lrc.Split('\n'))
            {
                var line = full.TrimEnd('\r');
                var times = new List<double>();
                while (line.StartsWith("["))
                {
                    int close = line.IndexOf(']');
                    if (close < 0) break;
                    var tag = line.Substring(1, close - 1);
                    var parts = tag.Split(new[] { ':' }, 2);
                    if (parts.Length != 2
                        || !double.TryParse(parts[0], NumberStyles.Float, CultureInfo.InvariantCulture, out var m)
                        || !double.TryParse(parts[1].Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out var s))
                        break;
                    times.Add(m * 60 + s);
                    line = line.Substring(close + 1);
                }
                var (text, wordTimes) = WordTags(line);
                foreach (var t in times) raw.Add(new LyricLine { Time = t, Text = text, WordTimes = wordTimes });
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
                int end = raw.IndexOf('<', i);
                if (end < 0) end = raw.Length;
                if (end == i) end = i + 1;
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
}
