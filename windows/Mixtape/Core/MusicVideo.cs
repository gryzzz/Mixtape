using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

// Clip en fond : l'extrait officiel de 30 s du clip, trouvé dans le catalogue public d'Apple
// (iTunes Search API, documentée, gratuite, sans compte ni clé). Aucune API privée.
// Même logique que mac/Sources/App/MusicVideo.swift : garder les deux identiques.

namespace Mixtape.Core
{
    /// <summary>Un extrait de clip trouvé pour un morceau.</summary>
    public sealed class MusicVideoClip
    {
        /// <summary>Vidéo .m4v d'environ 30 s</summary>
        public string PreviewUrl { get; set; }
        /// <summary>Page du clip dans Apple Music</summary>
        public string PageUrl { get; set; }
        public string TrackName { get; set; }
        public string ArtistName { get; set; }
    }

    /// <summary>Choix du bon résultat : fonctions pures, testées (windows/Tests/Tests.cs).</summary>
    public static class MusicVideoMatch
    {
        /// <summary>Vraies vidéos du titre, mais pas le clip officiel : prises seulement s'il n'y a pas mieux.</summary>
        public static readonly string[] OtherVideoWords =
        {
            "live", "visualizer", "visualiser", "acoustic", "acoustique", "remix", "performance",
            "session", "sessions", "concert", "unplugged", "en direct", "vertical",
        };

        /// <summary>Jamais en fond (sauf si le titre joué contient aussi le mot) : texte à l'écran, bandes-annonces, autre vitesse…</summary>
        public static readonly string[] NeverWords =
        {
            "lyric", "lyrics", "paroles", "audio", "karaoke", "teaser", "trailer", "behind the scenes", "making of",
            "interview", "reaction", "commentary", "documentary", "snippet", "dance practice", "sped up", "slowed",
        };

        /// <summary>
        /// Le clip qui correspond au morceau joué (même artiste ET même titre), ou null en cas de doute.
        /// Le clip officiel d'abord ; sinon une autre vraie vidéo du titre (live, session, visualizer…).
        /// </summary>
        public static MusicVideoClip Pick(string json, string title, string artist)
        {
            try
            {
                using var doc = JsonDocument.Parse(json ?? "");
                if (!doc.RootElement.TryGetProperty("results", out var results) || results.ValueKind != JsonValueKind.Array) return null;
                var titles = LyricsMatch.TitleVariants(title ?? "");
                var wantedBare = LyricsMatch.Key(titles[titles.Count - 1]);
                var wantedKeys = new HashSet<string>(titles.Select(LyricsMatch.Key).Where(k => k.Length > 0));
                var wantedArtists = new HashSet<string>(LyricsMatch.Artists(artist ?? "").Select(LyricsMatch.Key).Where(k => k.Length > 0));
                if (wantedBare.Length == 0 || wantedArtists.Count == 0) return null;
                MusicVideoClip second = null;

                foreach (var r in results.EnumerateArray())
                {
                    if (r.ValueKind != JsonValueKind.Object) continue;
                    var kind = Str(r, "kind");
                    if (kind.Length > 0 && kind != "music-video") continue;
                    var preview = Str(r, "previewUrl");
                    var name = Str(r, "trackName");
                    var by = Str(r, "artistName");
                    if (!preview.StartsWith("https://", StringComparison.Ordinal) || name.Length == 0 || by.Length == 0) continue;
                    // artiste : un des noms doit être exactement le même (« Drake » ≠ « Drake Bell »)
                    if (!LyricsMatch.Artists(by).Select(LyricsMatch.Key).Any(wantedArtists.Contains)) continue;
                    // titre : même titre nu (« Love » ≠ « Love Story »)
                    if (!LyricsMatch.SameTitle(name, titles)) continue;
                    var fv = LyricsMatch.TitleVariants(name);
                    var foundBare = LyricsMatch.Key(fv[fv.Count - 1]);
                    if (foundBare != wantedBare && !wantedKeys.Contains(LyricsMatch.Key(name))) continue;
                    // jamais une lyric video, un teaser…
                    if (HasExtraWord(name, title, NeverWords)) continue;
                    bool other = IsOtherVideo(name, title);
                    if (other && second != null) continue;
                    var page = Str(r, "trackViewUrl");
                    var clip = new MusicVideoClip
                    {
                        PreviewUrl = preview,
                        PageUrl = page.StartsWith("https://", StringComparison.Ordinal) ? page : null,
                        TrackName = name,
                        ArtistName = by,
                    };
                    if (!other) return clip;
                    second = clip;
                }
                return second;
            }
            catch { }
            return null;
        }

        /// <summary>Le clip officiel (et non une version live, un visualizer…) ?</summary>
        public static bool IsOfficial(MusicVideoClip clip, string title) => clip != null && !IsOtherVideo(clip.TrackName, title);

        public static bool IsOtherVideo(string name, string wanted) => HasExtraWord(name, wanted, OtherVideoWords);

        /// <summary>Le nom contient un de ces mots, absent du titre joué.</summary>
        private static bool HasExtraWord(string name, string wanted, string[] list)
        {
            var n = " " + Words(name) + " ";
            var w = " " + Words(wanted) + " ";
            return list.Any(x => n.Contains(" " + x + " ") && !w.Contains(" " + x + " "));
        }

        /// <summary>Minuscules sans accents, tout ce qui n'est ni lettre ni chiffre devient un espace.</summary>
        public static string Words(string s)
        {
            var d = (s ?? "").Normalize(NormalizationForm.FormD);
            var sb = new StringBuilder();
            foreach (var c in d)
            {
                if (CharUnicodeInfo.GetUnicodeCategory(c) == UnicodeCategory.NonSpacingMark) continue;
                sb.Append(char.IsLetterOrDigit(c) ? char.ToLowerInvariant(c) : ' ');
            }
            return string.Join(" ", sb.ToString().Split(' ', StringSplitOptions.RemoveEmptyEntries));
        }

        /// <summary>Clé du cache : artiste principal + titre nu.</summary>
        public static string CacheKey(string artist, string title)
        {
            var a = LyricsMatch.Artists(artist ?? "");
            var t = LyricsMatch.TitleVariants(title ?? "");
            return LyricsMatch.Key(a.Count > 0 ? a[0] : artist) + "|" + LyricsMatch.Key(t[t.Count - 1]);
        }

        /// <summary>Texte cherché : « artiste titre », sans feat. ni mention de version.</summary>
        public static string SearchTerm(string artist, string title)
        {
            var a = LyricsMatch.Artists(artist ?? "");
            var t = LyricsMatch.TitleVariants(title ?? "");
            return (a.Count > 0 ? a[0] : artist) + " " + t[t.Count - 1];
        }

        /// <summary>Le deuxième artiste (« Ninho, Jul » ou « Ninho &amp; Jul » → Jul), null s'il n'y en a qu'un.</summary>
        public static string SecondArtist(string artist)
        {
            var a = LyricsMatch.Artists(artist ?? "");
            // « A & B » est d'abord gardé entier, puis donne A et B : A est déjà dans la première recherche
            return a.Skip(1).FirstOrDefault(x => !a[0].StartsWith(x, StringComparison.OrdinalIgnoreCase));
        }

        /// <summary>Pays cherchés, dans l'ordre : la région du PC, puis les catalogues les plus fournis.</summary>
        public static List<string> Countries(string region)
        {
            var r = (region ?? "").Trim().ToLowerInvariant();
            var all = new List<string>();
            if (r.Length == 2 && r.All(c => c >= 'a' && c <= 'z')) all.Add(r);
            foreach (var c in new[] { "fr", "us", "gb", "be", "ca" }) if (!all.Contains(c)) all.Add(c);
            return all;
        }

        /// <summary>Jours pendant lesquels une réponse est gardée : « pas de clip » est vérifié plus souvent.</summary>
        public static double KeepDays(bool found) => found ? 30 : 7;

        /// <summary>Fichiers à supprimer pour repasser sous la limite : les plus anciens d'abord.</summary>
        public static List<string> Evict(IEnumerable<(string name, long size, DateTime date)> files, long limit)
        {
            var list = files.ToList();
            long total = list.Sum(f => f.size);
            var output = new List<string>();
            foreach (var f in list.OrderBy(f => f.date))
            {
                if (total <= limit) break;
                output.Add(f.name);
                total -= f.size;
            }
            return output;
        }

        /// <summary>Nom de fichier stable pour une adresse (FNV-1a 64 bits).</summary>
        public static string Hash(string s)
        {
            ulong h = 0xcbf29ce484222325;
            foreach (var b in Encoding.UTF8.GetBytes(s ?? "")) { h ^= b; h *= 0x100000001b3; }
            return h.ToString("x16");
        }

        private static string Str(JsonElement e, string name) =>
            e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? "" : "";
    }

    /// <summary>Au plus « max » requêtes par fenêtre glissante (Apple : environ 20 par minute).</summary>
    public sealed class RateWindow
    {
        private readonly int _max;
        private readonly double _seconds;
        private readonly List<DateTime> _stamps = new List<DateTime>();

        public RateWindow(int max, double seconds) { _max = max; _seconds = seconds; }

        public bool Allow(DateTime now)
        {
            lock (_stamps)
            {
                _stamps.RemoveAll(t => (now - t).TotalSeconds >= _seconds);
                if (_stamps.Count >= _max) return false;
                _stamps.Add(now);
                return true;
            }
        }
    }

    /// <summary>
    /// Recherche, cache (mémoire + disque) et téléchargement des extraits.
    /// Un seul service pour tout le processus : le fond d'écran et l'aperçu ne cherchent qu'une fois.
    /// </summary>
    public static class MusicVideoService
    {
        private sealed class Entry
        {
            public MusicVideoClip Clip { get; set; }
            public DateTime Date { get; set; }
            public bool Fresh() => (DateTime.UtcNow - Date).TotalDays < MusicVideoMatch.KeepDays(Clip != null);
        }

        private const long MaxBytes = 300L * 1024 * 1024;
        private static readonly HttpClient Http = new HttpClient { Timeout = TimeSpan.FromSeconds(20) };
        private static readonly RateWindow Limiter = new RateWindow(18, 60);
        private static Dictionary<string, Entry> _index;
        private static string _key = "";
        private static CancellationTokenSource _cts;

        /// <summary>Le clip prêt (fichier local) a changé : à écouter sur le fil de l'interface.</summary>
        public static event Action Changed;

        /// <summary>Morceau (clé de cache) du clip prêt, son extrait et son fichier local.</summary>
        public static string ReadyKey { get; private set; }
        public static MusicVideoClip Ready { get; private set; }
        public static string ReadyFile { get; private set; }
        /// <summary>La vidéo prête vient de l'utilisateur (choisie, ou dossier « Mes clips »), pas d'Apple.</summary>
        public static bool ReadyIsOwn => Ready != null && string.IsNullOrEmpty(Ready.PreviewUrl);

        // Dossier « Mes clips » : dernier état vu, et vidéo du morceau encore en cours de copie
        private static DateTime _folderChecked = DateTime.MinValue;
        private static DateTime _folderStamp = DateTime.MinValue;
        private static volatile bool _folderBusy, _folderRunning;

        public static string Folder =>
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Mixtape", "Clips");

        private static string IndexFile => Path.Combine(Folder, "index2.json");

        /// <summary>Téléchargement ou copie abandonné (Mixtape fermée au milieu) : plus d'un jour, personne n'écrit dedans.</summary>
        public static bool IsLeftover(string name, DateTime written, DateTime now)
        {
            var ext = Path.GetExtension(name ?? "").ToLowerInvariant();
            return (ext == ".part" || ext == ".tmp") && now - written > TimeSpan.FromDays(1);
        }

        /// <summary>Au démarrage : supprime ces restes du dossier des clips.</summary>
        public static void CleanLeftovers()
        {
            foreach (var dir in new[] { Folder, Path.Combine(Folder, "Own") })
            {
                try
                {
                    if (!Directory.Exists(dir)) continue;
                    foreach (var file in Directory.GetFiles(dir))
                    {
                        try { if (IsLeftover(file, File.GetLastWriteTimeUtc(file), DateTime.UtcNow)) File.Delete(file); }
                        catch { }
                    }
                }
                catch (Exception e) { Log.Error("nettoyage des clips", e); }
            }
        }

        public static string KeyFor(TrackInfo t) => t == null ? "" : MusicVideoMatch.CacheKey(t.PrimaryArtist, t.Title);

        /// <summary>Cherche le clip du morceau (une seule fois par morceau ; appelé depuis le fil de l'interface).</summary>
        public static void Load(TrackInfo t, bool immediately = false)
        {
            if (t == null || string.IsNullOrWhiteSpace(t.Title) || string.IsNullOrWhiteSpace(t.Artist)) return;
            var key = KeyFor(t);
            if (key == _key) return;
            _key = key;
            _cts?.Cancel();
            if (ReadyKey != key) SetReady(null, null, null);
            var cts = new CancellationTokenSource();
            _cts = cts;
            var ui = SynchronizationContext.Current;
            var artist = t.Artist;   // tous les artistes : le clip est parfois au nom du deuxième
            var title = t.Title;
            _ = Task.Run(async () =>
            {
                try
                {
                    var (clip, file) = await FindAsync(key, artist, title, immediately, cts.Token);
                    if (clip == null || file == null || cts.IsCancellationRequested) return;
                    void Apply() { if (_key == key && !cts.IsCancellationRequested) SetReady(key, clip, file); }
                    if (ui != null) ui.Post(_ => Apply(), null); else Apply();
                }
                catch (OperationCanceledException) { }
                catch (Exception e) { Log.Error("clip", e); }
            });
        }

        /// <summary>
        /// Une vidéo vient-elle d'arriver dans « Mes clips » pour le morceau en cours ? Appelé souvent depuis le fil
        /// de l'interface : regarde le dossier au plus toutes les 10 s, en arrière-plan.
        /// </summary>
        public static void CheckFolder(TrackInfo t)
        {
            var now = DateTime.UtcNow;
            if (_folderRunning || t == null || (now - _folderChecked).TotalSeconds < 10) return;
            _folderChecked = now;
            var key = KeyFor(t);
            if (key != _key || (ReadyKey == key && ReadyIsOwn)) return;
            var ui = SynchronizationContext.Current;
            string artist = t.Artist, title = t.Title;
            _folderRunning = true;
            _ = Task.Run(() =>
            {
                try
                {
                    var stamp = ClipFolder.Stamp();
                    if (stamp == _folderStamp && !_folderBusy) return;
                    var file = ClipFolder.Find(artist, title, out var busy);
                    _folderStamp = stamp;
                    _folderBusy = busy;
                    if (file == null) return;
                    void Apply()
                    {
                        if (_key != key || (ReadyKey == key && ReadyIsOwn)) return;
                        _cts?.Cancel();
                        SetReady(key, OwnClip(artist, title), file);
                    }
                    if (ui != null) ui.Post(_ => Apply(), null); else Apply();
                }
                catch (Exception e) { Log.Error("dossier de clips", e); }
                finally { _folderRunning = false; }
            });
        }

        /// <summary>Vidéo de l'utilisateur : ni extrait ni page Apple.</summary>
        private static MusicVideoClip OwnClip(string artist, string title) =>
            new MusicVideoClip { PreviewUrl = "", PageUrl = null, TrackName = title, ArtistName = artist };

        /// <summary>Page Apple Music du clip prêt pour ce morceau (null s'il n'y en a pas).</summary>
        public static string PageFor(TrackInfo t)
        {
            if (t == null || Ready == null || ReadyKey != KeyFor(t)) return null;
            if (!Uri.TryCreate(Ready.PageUrl, UriKind.Absolute, out var uri) || uri.Scheme != Uri.UriSchemeHttps) return null;
            // seulement une page d'Apple (music.apple.com, itunes.apple.com)
            var host = uri.Host.ToLowerInvariant();
            return host == "apple.com" || host.EndsWith(".apple.com", StringComparison.Ordinal) ? uri.AbsoluteUri : null;
        }

        /// <summary>Ouvre le clip dans Apple Music (navigateur ou app).</summary>
        public static void OpenPage(TrackInfo t)
        {
            var url = PageFor(t);
            if (url == null) return;
            try { System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(url) { UseShellExecute = true }); }
            catch (Exception e) { Log.Error("ouvrir le clip", e); }
        }

        /// <summary>Le réglage a été réactivé : on recherche pour le morceau en cours.</summary>
        public static void Reset()
        {
            _cts?.Cancel();
            _key = "";
            SetReady(null, null, null);
        }

        private static void SetReady(string key, MusicVideoClip clip, string file)
        {
            if (ReadyKey == key && ReadyFile == file) return;
            ReadyKey = key; Ready = clip; ReadyFile = file;
            Changed?.Invoke();
        }

        private static async Task<(MusicVideoClip, string)> FindAsync(string key, string artist, string title, bool immediately, CancellationToken ct)
        {
            // la vidéo choisie par l'utilisateur, puis son dossier « Mes clips », puis Apple
            var own = OwnClips.Find(key);
            if (own == null)
            {
                own = ClipFolder.Find(artist, title, out var busy);
                _folderBusy = busy;
            }
            if (own != null) return (OwnClip(artist, title), own);

            MusicVideoClip clip;
            var index = Index();
            Entry e;
            lock (index) index.TryGetValue(key, out e);
            if (e != null && e.Fresh())
            {
                clip = e.Clip;
                if (clip == null) return (null, null);   // déjà cherché : pas de clip pour ce titre
            }
            else
            {
                // l'utilisateur zappe vite : on attend qu'il reste sur le titre avant de chercher
                if (!immediately) await Task.Delay(2500, ct);
                var (found, sure) = await SearchAsync(artist, title, ct);
                ct.ThrowIfCancellationRequested();
                if (sure || found != null)
                {
                    lock (index) index[key] = new Entry { Clip = found, Date = DateTime.UtcNow };
                    SaveIndex();
                }
                clip = found;
            }
            if (clip == null) return (null, null);
            var file = await DownloadAsync(clip, ct);
            return (clip, file);
        }

        /// <summary>
        /// Région de Windows d'abord, puis d'autres catalogues, puis le deuxième artiste.
        /// Le clip officiel arrête la recherche ; une autre vidéo du titre n'est prise que si aucun pays n'a mieux.
        /// « sûr » = toutes les réponses sont arrivées.
        /// </summary>
        private static async Task<(MusicVideoClip, bool)> SearchAsync(string artist, string title, CancellationToken ct)
        {
            string region = "us";
            try { region = RegionInfo.CurrentRegion.TwoLetterISORegionName; } catch { }
            var countries = MusicVideoMatch.Countries(region);
            var searches = countries.Select(c => (country: c, artist)).ToList();
            var second = MusicVideoMatch.SecondArtist(artist);
            if (second != null) searches.Add((countries[0], second));

            bool sure = true;
            MusicVideoClip fallback = null;
            foreach (var (country, name) in searches)
            {
                // limite d'Apple : on patiente plutôt que d'insister
                while (!Limiter.Allow(DateTime.UtcNow)) await Task.Delay(4000, ct);
                try
                {
                    var term = Uri.EscapeDataString(MusicVideoMatch.SearchTerm(name, title));
                    using var resp = await Http.GetAsync(
                        $"https://itunes.apple.com/search?term={term}&media=musicVideo&entity=musicVideo&limit=50&country={country}", ct);
                    if (!resp.IsSuccessStatusCode) { sure = false; continue; }
                    var json = await resp.Content.ReadAsStringAsync(ct);
                    var clip = MusicVideoMatch.Pick(json, title, artist);
                    if (MusicVideoMatch.IsOfficial(clip, title)) return (clip, true);
                    fallback ??= clip;
                }
                catch (OperationCanceledException) when (ct.IsCancellationRequested) { throw; }
                catch { sure = false; }
            }
            return (fallback, sure);
        }

        /// <summary>Vidéo gardée dans %LOCALAPPDATA%\Mixtape\Clips (300 Mo au plus, les plus anciennes partent).</summary>
        private static async Task<string> DownloadAsync(MusicVideoClip clip, CancellationToken ct)
        {
            Directory.CreateDirectory(Folder);
            var file = Path.Combine(Folder, MusicVideoMatch.Hash(clip.PreviewUrl) + ".m4v");
            if (File.Exists(file))
            {
                try { File.SetLastWriteTimeUtc(file, DateTime.UtcNow); } catch { }
                return file;
            }
            var tmp = file + "." + Environment.ProcessId + ".part";
            try
            {
                using (var resp = await Http.GetAsync(clip.PreviewUrl, HttpCompletionOption.ResponseHeadersRead, ct))
                {
                    if (!resp.IsSuccessStatusCode) return null;
                    using var src = await resp.Content.ReadAsStreamAsync(ct);
                    using var dst = File.Create(tmp);
                    await src.CopyToAsync(dst, ct);
                }
                File.Move(tmp, file, true);
            }
            catch
            {
                try { File.Delete(tmp); } catch { }
                if (ct.IsCancellationRequested) throw new OperationCanceledException(ct);
                return null;
            }
            Trim(file);
            return file;
        }

        private static void Trim(string keep)
        {
            try
            {
                var files = new DirectoryInfo(Folder).GetFiles("*.m4v")
                    .Select(f => (f.Name, f.Length, f.LastWriteTimeUtc));
                foreach (var name in MusicVideoMatch.Evict(files, MaxBytes))
                    if (!string.Equals(name, Path.GetFileName(keep), StringComparison.OrdinalIgnoreCase))
                        try { File.Delete(Path.Combine(Folder, name)); } catch { }
            }
            catch { }
        }

        private static Dictionary<string, Entry> Index()
        {
            if (_index != null) return _index;
            var loaded = new Dictionary<string, Entry>();
            try
            {
                if (File.Exists(IndexFile))
                {
                    var all = JsonSerializer.Deserialize<Dictionary<string, Entry>>(File.ReadAllText(IndexFile));
                    if (all != null)
                        foreach (var kv in all)
                            if (kv.Value != null && kv.Value.Fresh()) loaded[kv.Key] = kv.Value;
                }
            }
            catch { }
            Interlocked.CompareExchange(ref _index, loaded, null);
            return _index;
        }

        private static void SaveIndex()
        {
            try
            {
                var index = Index();
                string json;
                lock (index)
                {
                    // au plus 2000 titres retenus : les plus anciens sont oubliés
                    if (index.Count > 2000)
                        foreach (var k in index.OrderBy(kv => kv.Value.Date).Take(index.Count - 2000).Select(kv => kv.Key).ToList())
                            index.Remove(k);
                    json = JsonSerializer.Serialize(index);
                }
                Directory.CreateDirectory(Folder);
                // l'économiseur (autre processus) peut écrire en même temps : fichier temporaire puis remplacement
                var tmp = IndexFile + "." + Environment.ProcessId + ".tmp";
                File.WriteAllText(tmp, json);
                File.Move(tmp, IndexFile, true);
            }
            catch { }
        }
    }
}
