using System;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace Mixtape.Core
{
    /// <summary>
    /// Tempo (BPM) d'un morceau, pris dans le catalogue public de Deezer (gratuit, sans compte).
    /// Sert à faire battre le halo et la pochette 3D en rythme, sans écouter le son du PC.
    /// </summary>
    public static class TempoService
    {
        private static readonly HttpClient Http = new HttpClient { Timeout = TimeSpan.FromSeconds(10) };
        private static readonly Dictionary<string, double> Cache = new Dictionary<string, double>();

        public static async Task<double> BpmAsync(string artist, string title, double duration)
        {
            var key = (artist + "|" + title).ToLowerInvariant();
            if (Cache.TryGetValue(key, out var cached)) return cached;

            var clean = Regex.Replace(title ?? "", @"\s*[\(\[](feat|ft|with|prod)[^\)\]]*[\)\]]", "", RegexOptions.IgnoreCase);
            clean = Regex.Replace(clean, @"\s+-\s+.*$", "").Trim();
            bool failed = false;
            foreach (var q in new[] { $"artist:\"{artist}\" track:\"{clean}\"", $"{artist} {clean}" })
            {
                try
                {
                    var json = await Http.GetStringAsync("https://api.deezer.com/search?limit=10&q=" + Uri.EscapeDataString(q));
                    using var doc = JsonDocument.Parse(json);
                    if (!doc.RootElement.TryGetProperty("data", out var data) || data.GetArrayLength() == 0) continue;
                    var items = data.EnumerateArray().ToList();
                    var best = items.OrderBy(i => Math.Abs((i.TryGetProperty("duration", out var d) ? d.GetDouble() : 0) - duration)).First();
                    var bestDur = best.TryGetProperty("duration", out var bd) ? bd.GetDouble() : 0;
                    if (duration > 0 && Math.Abs(bestDur - duration) > 8) continue;

                    var trackJson = await Http.GetStringAsync("https://api.deezer.com/track/" + best.GetProperty("id").GetInt64());
                    using var t = JsonDocument.Parse(trackJson);
                    if (t.RootElement.TryGetProperty("bpm", out var b) && b.ValueKind == JsonValueKind.Number)
                    {
                        var bpm = b.GetDouble();
                        if (bpm > 40 && bpm < 260) { Cache[key] = bpm; return bpm; }
                    }
                }
                catch { failed = true; }
            }
            // réseau coupé : on ne retient pas « pas de tempo », on réessaiera
            if (!failed) Cache[key] = 0;
            return 0;
        }

        /// <summary>Intensité du battement (0 → 1) : montée rapide, retombée douce, temps forts toutes les 4.</summary>
        public static double Level(double position, double bpm, double offset)
        {
            if (bpm <= 0) return 0;
            double period = 60.0 / bpm;
            double beats = (position - offset + 0.03) / period;
            if (beats < 0) beats += (Math.Floor(-beats) + 1) * 4;
            double phase = beats - Math.Floor(beats);
            int index = (int)Math.Floor(beats);
            double strong = index % 4 == 0 ? 1.0 : 0.72;
            return Math.Exp(-phase * 5.5) * strong;
        }
    }
}
