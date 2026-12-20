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
                var text = line.Trim();
                foreach (var t in times) raw.Add(new LyricLine { Time = t, Text = text });
            }
            return raw.OrderBy(l => l.Time).ToList();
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
            int words = Math.Max(1, line.Text.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries).Length);
            double nextTime = lo + 1 < lines.Count ? lines[lo + 1].Time : line.Time + 4;
            double span = Math.Min(nextTime - line.Time, Math.Max(1.2, words * 0.42));
            double progress = span > 0 ? Math.Clamp((position - line.Time) / span, 0, 1) : 1;
            return new LyricsFrame(lo, Display(line.Text),
                lo + 1 < lines.Count ? Display(lines[lo + 1].Text) : "",
                (int)Math.Ceiling(words * progress));
        }
    }
}
