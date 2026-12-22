using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace Mixtape.Core
{
    // « Ta rétro » : ta semaine, ton mois, ton année en musique.
    // Tout est compté et gardé sur ce PC (un petit fichier par mois). Rien n'est envoyé.
    // Même logique que Retro.swift côté Mac : garder les deux identiques.

    /// <summary>Une ligne du journal : un titre, pendant une heure d'une journée.</summary>
    public sealed class ListenRow
    {
        public string d { get; set; } = "";   // jour : 2026-12-22
        public int h { get; set; }            // heure : 0…23
        public string a { get; set; } = "";   // artiste principal
        public string t { get; set; } = "";   // titre
        public string b { get; set; } = "";   // album (pour retrouver la pochette)
        public double s { get; set; }         // secondes écoutées
        public int n { get; set; }            // écoutes comptées
    }

    /// <summary>Décide quand un titre compte comme « écouté » : 30 secondes, ou la moitié s'il est plus court qu'une minute.</summary>
    public sealed class ListenMeter
    {
        private string _key = "";
        private double _heard, _last;
        private bool _counted;

        /// <summary>Ajoute du temps de lecture. Vrai une seule fois par écoute (le même titre en boucle recompte).</summary>
        public bool Add(string key, double position, double duration, double seconds)
        {
            bool restarted = _counted && position < 10 && _last > position + 15;
            if (key != _key || restarted)
            {
                _key = key;
                _heard = 0;
                _counted = false;
            }
            _last = position;
            _heard += seconds;
            if (_counted || _heard < (duration > 0 ? Math.Min(30, duration / 2) : 30)) return false;
            _counted = true;
            return true;
        }
    }

    public static class ListenRules
    {
        // Services de musique : ce qu'ils jouent est une chanson. Navigateur, VLC… : à vérifier.
        private static readonly HashSet<string> Music = new HashSet<string>
            { "spotify", "applemusic", "itunes", "deezer", "tidal", "amazonmusic", "soundcloud", "youtubemusic" };

        /// <summary>Plus long que ça et sans paroles : un podcast ou une émission (Windows ne dit pas si Spotify joue un podcast).</summary>
        public const double LongestSong = 15 * 60;

        /// <summary>
        /// Une chanson, à coup sûr ? Des paroles existent, ou un service de musique joue un titre d'une durée normale.
        /// Un navigateur peut lire n'importe quelle vidéo : sans paroles, elle ne compte pas.
        /// </summary>
        public static bool Known(string source, LyricsKind? lyrics, double duration = 0) =>
            (Music.Contains(source ?? "") && duration <= LongestSong) || lyrics == LyricsKind.Synced || lyrics == LyricsKind.PlainOnly || lyrics == LyricsKind.Instrumental;

        /// <summary>Pubs, podcasts, démo : jamais dans la rétro.</summary>
        public static bool IsSong(string id, string title, string artist)
        {
            id ??= "";
            if (id == DemoSong.Id || id.StartsWith("spotify:ad", StringComparison.Ordinal) || id.StartsWith("spotify:episode", StringComparison.Ordinal)) return false;
            var t = (title ?? "").Trim().ToLowerInvariant();
            var a = (artist ?? "").Trim().ToLowerInvariant();
            if (t.Length == 0 || a.Length == 0 || a == "spotify") return false;
            return t != "advertisement" && t != "publicité" && t != "advertentie" && t != "spotify";
        }

        /// <summary>L'artiste principal, sans les invités : « Beyoncé feat. Jay-Z, X » → « Beyoncé ». Les duos en « &amp; » restent entiers.</summary>
        public static string MainArtist(string artist) =>
            Regex.Replace((artist ?? "").Split(',')[0], @"\s+[\(\[]?(feat\.?|ft\.?|featuring)\s.*$", "", RegexOptions.IgnoreCase).Trim();

        /// <summary>Ajoute du temps au journal : même titre, même heure = même ligne.</summary>
        public static void Add(List<ListenRow> rows, string day, int hour, string artist, string title, string album, double seconds, int plays)
        {
            // les lignes sont dans l'ordre : on remonte seulement l'heure en cours
            for (int i = rows.Count - 1; i >= 0 && rows[i].d == day && rows[i].h == hour; i--)
            {
                if (rows[i].t != title || rows[i].a != artist) continue;
                rows[i].s += seconds;
                rows[i].n += plays;
                return;
            }
            rows.Add(new ListenRow { d = day, h = hour, a = artist, t = title, b = album ?? "", s = seconds, n = plays });
        }
    }

    /// <summary>Le bilan d'une période.</summary>
    public sealed class Retro
    {
        /// <summary>Périodes proposées, en jours (aujourd'hui compris).</summary>
        public static readonly int[] Periods = { 7, 30, 365 };

        public static string Label(int days) => days == 7 ? L.T("7 jours") : days == 30 ? L.T("30 jours") : L.T("12 mois");
        public static string Title(int days) => days == 7 ? L.T("Ma semaine") : days == 30 ? L.T("Mon mois") : L.T("Mon année");

        public int Minutes, SongCount, ArtistCount;
        public List<(string Name, int Minutes)> Artists = new List<(string, int)>();
        public List<(string Title, string Artist, string Album, int Plays)> Songs = new List<(string, string, string, int)>();
        /// <summary>Minutes écoutées pour chaque heure de la journée.</summary>
        public readonly double[] Hours = new double[24];

        public bool IsEmpty => Minutes < 1 || Songs.Count == 0;

        /// <summary>Moment préféré : 0 matin (5 h–12 h), 1 après-midi (12 h–18 h), 2 soir (18 h–23 h), 3 nuit (23 h–5 h).</summary>
        public int Moment
        {
            get
            {
                var sums = new double[4];
                for (int h = 0; h < 24; h++) sums[Slot(h)] += Hours[h];
                int best = 0;
                for (int i = 1; i < 4; i++) if (sums[i] > sums[best]) best = i;
                return best;
            }
        }

        public static int Slot(int hour) => hour >= 5 && hour < 12 ? 0 : hour >= 12 && hour < 18 ? 1 : hour >= 18 && hour < 23 ? 2 : 3;

        public string MomentText => Moment switch
        {
            0 => L.T("J'écoute surtout le matin"),
            1 => L.T("J'écoute surtout l'après-midi"),
            2 => L.T("J'écoute surtout le soir"),
            _ => L.T("J'écoute surtout la nuit"),
        };

        /// <summary>« Beyoncé » et « BEYONCE » sont la même artiste.</summary>
        public static string Fold(string s)
        {
            var sb = new StringBuilder();
            foreach (var c in (s ?? "").Normalize(NormalizationForm.FormD))
                if (CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark) sb.Append(char.ToLowerInvariant(c));
            return sb.ToString().Normalize(NormalizationForm.FormC).Trim();
        }

        private sealed class Sum
        {
            public ListenRow Row;
            public double Seconds;
            public int Plays;
        }

        /// <param name="from">Premier jour compté (compris), au format 2026-12-22.</param>
        public static Retro Make(IEnumerable<ListenRow> rows, string from)
        {
            var r = new Retro();
            double seconds = 0;
            var artists = new Dictionary<string, Sum>();
            var songs = new Dictionary<string, Sum>();
            void Count(Dictionary<string, Sum> all, string key, ListenRow row)
            {
                if (!all.TryGetValue(key, out var sum)) all[key] = sum = new Sum();
                sum.Row = row;   // le nom le plus récent est affiché
                sum.Seconds += row.s;
                sum.Plays += row.n;
            }
            foreach (var row in rows)
            {
                if (string.CompareOrdinal(row.d, from) < 0) continue;
                seconds += row.s;
                if (row.h >= 0 && row.h < 24) r.Hours[row.h] += row.s / 60;
                var a = Fold(row.a);
                Count(artists, a, row);
                Count(songs, a + "\n" + Fold(row.t), row);
            }
            r.Minutes = (int)(seconds / 60);
            // un titre sauté tout de suite ne compte pas comme découvert
            var heard = songs.Values.Where(x => x.Plays > 0).ToList();
            r.SongCount = heard.Count;
            r.ArtistCount = heard.Select(x => Fold(x.Row.a)).Distinct().Count();
            r.Artists = artists.Values.OrderByDescending(x => x.Seconds).ThenBy(x => x.Row.a, StringComparer.Ordinal)
                .Take(5).Select(x => (x.Row.a, (int)(x.Seconds / 60))).ToList();
            r.Songs = heard.OrderByDescending(x => x.Plays).ThenByDescending(x => x.Seconds).ThenBy(x => x.Row.t, StringComparer.Ordinal)
                .Take(5).Select(x => (x.Row.t, x.Row.a, x.Row.b, x.Plays)).ToList();
            return r;
        }
    }

    /// <summary>Le journal d'écoute, dans %APPDATA%\Mixtape\Ecoutes (effacé avec l'app).</summary>
    public sealed class ListeningLog
    {
        private List<ListenRow> _rows = new List<ListenRow>();   // le mois en cours
        private string _month = "";
        private bool _dirty;
        private ListenMeter _meter = new ListenMeter();
        private DateTime _lastTick = DateTime.MinValue, _lastSave = DateTime.UtcNow;

        public static string Folder => Path.Combine(Settings.Folder, "Ecoutes");
        public static string Day(DateTime date) => date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        private static string FileOf(string month) => Path.Combine(Folder, month + ".json");

        /// <summary>
        /// Appelé chaque seconde. `known` : on est sûr que c'est une chanson (pas une vidéo quelconque du navigateur).
        /// Renvoie vrai pour la toute première écoute notée.
        /// </summary>
        public bool Tick(TrackInfo track, bool playing, double position, bool known)
        {
            var now = DateTime.UtcNow;
            double step = _lastTick == DateTime.MinValue ? 0 : (now - _lastTick).TotalSeconds;
            _lastTick = now;
            if (_dirty && (now - _lastSave).TotalSeconds > 60) Save();
            // plus de 5 s sans passer ici : le PC dormait, ce temps ne compte pas
            if (!Settings.Current.RetroEnabled || !playing || !known || track == null || step <= 0 || step >= 5
                || !ListenRules.IsSong(track.Id, track.Title, track.Artist)) return false;
            bool play = _meter.Add(track.Id + "\n" + track.Title, position, track.Duration, step);
            var local = DateTime.Now;
            var today = Day(local);
            if (!OpenMonth(today.Substring(0, 7))) return false;
            ListenRules.Add(_rows, today, local.Hour, ListenRules.MainArtist(track.Artist),
                track.Title, track.Album, step, play ? 1 : 0);
            _dirty = true;
            if (!play || Settings.Current.RetroTold) return false;
            Settings.Current.RetroTold = true;
            Settings.Current.Save();
            return true;
        }

        /// <summary>Faux si le fichier existe mais qu'on ne peut pas le lire tout de suite : on n'écrit alors rien par-dessus.</summary>
        private bool OpenMonth(string month)
        {
            if (_month == month) return true;
            Save();
            var rows = Read(FileOf(month));
            if (rows == null) return false;
            _month = month;
            _rows = rows;
            _dirty = false;
            return true;
        }

        /// <summary>Un fichier abîmé est mis de côté, jamais écrasé. Null : occupé par un autre programme (antivirus, sauvegarde).</summary>
        private static List<ListenRow> Read(string path)
        {
            if (!File.Exists(path)) return new List<ListenRow>();
            try
            {
                var rows = JsonSerializer.Deserialize<List<ListenRow>>(File.ReadAllText(path));
                if (rows != null) { rows.RemoveAll(r => r?.d == null || r.a == null || r.t == null); return rows; }
            }
            catch (JsonException e)
            {
                Log.Error("rétro : fichier illisible", e);
                try { File.Move(path, Path.ChangeExtension(path, ".abime"), true); } catch { }
            }
            catch (Exception) { return null; }
            return new List<ListenRow>();
        }

        public void Save()
        {
            _lastSave = DateTime.UtcNow;
            if (!_dirty || _month.Length == 0) return;
            try
            {
                Directory.CreateDirectory(Folder);
                // fichier provisoire puis remplacement : une coupure pendant l'écriture ne perd rien
                var temp = FileOf(_month) + ".tmp";
                File.WriteAllText(temp, JsonSerializer.Serialize(_rows));
                File.Move(temp, FileOf(_month), true);
                _dirty = false;
            }
            catch (Exception e) { Log.Error("rétro : enregistrement", e); }
        }

        /// <summary>Le bilan des derniers jours, aujourd'hui compris.</summary>
        public Task<Retro> RetroAsync(int days)
        {
            Save();
            var from = Day(DateTime.Now.AddDays(1 - days));
            return Task.Run(() =>
            {
                var rows = new List<ListenRow>();
                if (Directory.Exists(Folder))
                    foreach (var path in Directory.GetFiles(Folder, "*.json").OrderBy(p => p, StringComparer.Ordinal))
                        if (string.CompareOrdinal(Path.GetFileNameWithoutExtension(path), from.Substring(0, 7)) >= 0) rows.AddRange(Read(path) ?? new List<ListenRow>());
                return Retro.Make(rows, from);
            });
        }

        /// <summary>Efface tout l'historique (seulement les fichiers de Mixtape).</summary>
        public void Erase()
        {
            _rows = new List<ListenRow>();
            _month = "";
            _dirty = false;
            _meter = new ListenMeter();
            try { if (Directory.Exists(Folder)) Directory.Delete(Folder, true); }
            catch (Exception e) { Log.Error("rétro : effacer", e); }
        }
    }
}
