using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Mixtape.Core
{
    /// <summary>
    /// Paroles déjà vues, gardées sur le disque : elles s'affichent tout de suite, même sans Internet.
    /// Même logique que LyricsDisk côté Mac : garder les deux identiques.
    /// </summary>
    public static class LyricsDisk
    {
        /// <summary>À augmenter quand la recherche des paroles change : les anciens fichiers ne comptent plus.</summary>
        public const int Version = 1;
        /// <summary>Nombre de chansons gardées ; au-delà, les moins écoutées récemment partent.</summary>
        public const int Limit = 600;

        private sealed class Line
        {
            public double T { get; set; }
            public string S { get; set; }
            public double[] W { get; set; }
        }

        private sealed class Entry
        {
            public int Version { get; set; }
            public DateTime Saved { get; set; }
            public string Kind { get; set; }
            public List<Line> Lines { get; set; }
            public string Plain { get; set; }
        }

        public static string Folder =>
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Mixtape", "Paroles");

        /// <summary>
        /// Combien de temps on s'y fie sans revérifier : une version synchronisée change rarement,
        /// une version sans les heures peut être remplacée par une meilleure n'importe quand.
        /// </summary>
        public static TimeSpan MaxAge(bool synced) => TimeSpan.FromDays(synced ? 60 : 3);

        public static string FileName(string id) =>
            Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(id ?? "")), 0, 16).ToLowerInvariant() + ".json";

        /// <summary>Paroles gardées (null : aucune), et « fresh » = inutile de redemander à lrclib.net.</summary>
        public static LyricsResult Load(string id, out bool fresh, string folder = null, DateTime? now = null)
        {
            fresh = false;
            var time = now ?? DateTime.UtcNow;
            try
            {
                var path = Path.Combine(folder ?? Folder, FileName(id));
                if (!File.Exists(path)) return null;
                var entry = JsonSerializer.Deserialize<Entry>(File.ReadAllText(path));
                if (entry == null || entry.Version != Version) return null;
                LyricsResult result = null;
                if (entry.Kind == "synced" && entry.Lines?.Count > 0)
                    result = new LyricsResult
                    {
                        Kind = LyricsKind.Synced,
                        Lines = entry.Lines.Select(l => new LyricLine { Time = l.T, Text = l.S ?? "", WordTimes = l.W }).ToList(),
                    };
                else if (entry.Kind == "plain" && !string.IsNullOrEmpty(entry.Plain))
                    result = new LyricsResult { Kind = LyricsKind.PlainOnly, Plain = entry.Plain };
                else if (entry.Kind == "instrumental")
                    result = new LyricsResult { Kind = LyricsKind.Instrumental };
                if (result == null) return null;
                fresh = time - entry.Saved < MaxAge(result.Kind == LyricsKind.Synced);
                // date du fichier = dernière écoute (sert au ménage)
                try { File.SetLastWriteTimeUtc(path, time); } catch { }
                return result;
            }
            catch { return null; }   // fichier abîmé : comme s'il n'existait pas
        }

        public static void Save(LyricsResult result, string id, string folder = null, DateTime? now = null)
        {
            var entry = new Entry { Version = Version, Saved = now ?? DateTime.UtcNow };
            if (result?.Kind == LyricsKind.Synced && result.Lines?.Count > 0)
            {
                entry.Kind = "synced";
                entry.Lines = result.Lines.Select(l => new Line { T = l.Time, S = l.Text, W = l.WordTimes }).ToList();
            }
            else if (result?.Kind == LyricsKind.PlainOnly && !string.IsNullOrEmpty(result.Plain))
            {
                entry.Kind = "plain";
                entry.Plain = result.Plain;
            }
            else if (result?.Kind == LyricsKind.Instrumental) entry.Kind = "instrumental";
            else return;   // « introuvable » n'est jamais gardé : les paroles arriveront peut-être demain
            try
            {
                var dir = folder ?? Folder;
                Directory.CreateDirectory(dir);
                var path = Path.Combine(dir, FileName(id));
                var temp = path + ".tmp";
                File.WriteAllText(temp, JsonSerializer.Serialize(entry));
                File.Move(temp, path, true);
            }
            catch { }
        }

        /// <summary>Enlève les chansons écoutées il y a le plus longtemps. Ne touche qu'aux fichiers de ce dossier de cache.</summary>
        public static void Clean(string folder = null, int limit = Limit)
        {
            try
            {
                var dir = new DirectoryInfo(folder ?? Folder);
                if (!dir.Exists) return;
                foreach (var f in dir.GetFiles("*.json").OrderByDescending(f => f.LastWriteTimeUtc).Skip(limit))
                    try { f.Delete(); } catch { }
            }
            catch { }
        }
    }
}
