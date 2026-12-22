using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Windows.Media.Control;

namespace Mixtape.Core
{
    public sealed class TrackInfo
    {
        public string Id;
        public string Title;
        public string Artist;
        public string Album;
        public double Duration;
        public byte[] Thumbnail;

        public string PrimaryArtist => (Artist ?? "").Split(',')[0].Trim();
    }

    /// <summary>
    /// Reconnaît le service derrière une session des contrôles multimédia de Windows
    /// (identifiant d'app « AUMID ») : Spotify, Apple Music, Deezer, navigateurs…
    /// </summary>
    public static class MediaSources
    {
        private static readonly (string match, string key)[] Known =
        {
            ("spotify", "spotify"),
            ("applemusic", "applemusic"),
            ("itunes", "itunes"),
            ("deezer", "deezer"),
            ("tidal", "tidal"),
            ("amazonmusic", "amazonmusic"),
            ("amazon", "amazonmusic"),
            ("soundcloud", "soundcloud"),
            ("youtube", "youtubemusic"),
            ("zunemusic", "mediaplayer"),
            ("vlc", "vlc"),
            ("foobar", "foobar"),
            ("chrome", "browser"),
            ("msedge", "browser"),
            ("microsoftedge", "browser"),
            ("firefox", "browser"),
            ("opera", "browser"),
            ("brave", "browser"),
            ("vivaldi", "browser"),
        };

        /// <summary>Clé du service (« spotify », « deezer », « browser »…), sinon l'identifiant brut.</summary>
        public static string Key(string aumid)
        {
            var id = (aumid ?? "").ToLowerInvariant().Replace(" ", "");
            foreach (var (match, key) in Known)
                if (id.Contains(match)) return key;
            return aumid ?? "";
        }

        public static string Name(string key)
        {
            switch (key)
            {
                case "demo": return L.T("Démo");
                case "auto": return L.T("Automatique");
                case "spotify": return "Spotify";
                case "applemusic": return "Apple Music";
                case "itunes": return "iTunes";
                case "deezer": return "Deezer";
                case "tidal": return "TIDAL";
                case "amazonmusic": return "Amazon Music";
                case "soundcloud": return "SoundCloud";
                case "youtubemusic": return "YouTube Music";
                case "mediaplayer": return "Media Player";
                case "vlc": return "VLC";
                case "foobar": return "foobar2000";
                case "browser": return L.T("Navigateur web");
            }
            // App inconnue : « Editeur.App_xxxx!App » ou « C:\…\app.exe » → « App »
            var name = key ?? "";
            int bang = name.LastIndexOf('!');
            if (bang >= 0 && bang < name.Length - 1) name = name.Substring(bang + 1);
            name = name.Replace('/', '\\');
            int slash = name.LastIndexOf('\\');
            if (slash >= 0) name = name.Substring(slash + 1);
            if (name.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) name = name.Substring(0, name.Length - 4);
            int dot = name.LastIndexOf('.');
            if (dot >= 0 && dot < name.Length - 1) name = name.Substring(dot + 1);
            if (name.Length == 0 || name.Equals("App", StringComparison.OrdinalIgnoreCase)) name = key ?? "?";
            return name.Length > 0 ? char.ToUpperInvariant(name[0]) + name.Substring(1) : name;
        }
    }

    /// <summary>
    /// Lit la musique grâce aux contrôles multimédia de Windows (ceux du volume / de l'écran verrouillé) :
    /// Spotify, Apple Music, Deezer, TIDAL, Amazon Music, et les lecteurs web des navigateurs
    /// (YouTube Music, SoundCloud…). Aucun compte développeur nécessaire.
    /// Réglage « Source » : « auto » = celle qui joue (Spotify d'abord), sinon un service précis.
    /// </summary>
    public sealed class MediaWatcher
    {
        private GlobalSystemMediaTransportControlsSessionManager _manager;
        private GlobalSystemMediaTransportControlsSession _session;
        private double _position;
        private DateTime _positionAt = DateTime.UtcNow;
        // Dernière position précise reçue de l'API Spotify
        private DateTime _apiSyncedAt = DateTime.MinValue;
        private bool _polling;
        // Contrôles multimédia de Windows perdus (ouverture de session, service redémarré) : on les redemande
        private int _failures;
        private bool _unavailableLogged;
        private DateTime _askedAt = DateTime.MinValue;

        public TrackInfo Track { get; private set; }
        public bool IsPlaying { get; private set; }
        /// <summary>Une app de musique a été trouvée.</summary>
        public bool SourceFound => _session != null;
        /// <summary>Clé du service suivi (« spotify », « deezer », « browser »…).</summary>
        public string SourceKey { get; private set; } = "";
        public string SourceName => SourceKey.Length > 0 ? MediaSources.Name(SourceKey)
            : (Choice == "auto" ? "Spotify" : MediaSources.Name(Choice));
        /// <summary>
        /// Recherche, file d'attente et « J'aime » passent par l'API Spotify : seulement si la source est
        /// Spotify (ou si rien ne joue encore et que le réglage permet Spotify).
        /// </summary>
        public bool IsSpotify => SourceKey.Length > 0 ? SourceKey == "spotify" : (Choice == "auto" || Choice == "spotify");
        public bool Shuffle { get; private set; }
        public bool Repeat { get; private set; }
        public bool CanShuffle { get; private set; } = true;
        public bool CanRepeat { get; private set; } = true;
        public bool CanSeek { get; private set; } = true;

        private static string Choice => string.IsNullOrEmpty(Settings.Current.Source) ? "auto" : Settings.Current.Source;

        /// <summary>Services ouverts en ce moment (pour les menus), sans doublon.</summary>
        public List<string> AvailableSources()
        {
            var list = new List<string>();
            try
            {
                if (_manager == null) return list;
                foreach (var s in _manager.GetSessions())
                {
                    var key = MediaSources.Key(s.SourceAppUserModelId);
                    if (key.Length > 0 && !list.Contains(key)) list.Add(key);
                }
            }
            catch { }
            return list;
        }

        private static bool Playing(GlobalSystemMediaTransportControlsSession s)
        {
            try { return s.GetPlaybackInfo().PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing; }
            catch { return false; }
        }

        /// <summary>Choisit la session à suivre selon le réglage « Source ».</summary>
        private GlobalSystemMediaTransportControlsSession PickSession()
        {
            var sessions = _manager.GetSessions().ToList();
            var currentId = _session?.SourceAppUserModelId;
            var current = currentId == null ? null : sessions.FirstOrDefault(s => s.SourceAppUserModelId == currentId);
            var choice = Choice;
            if (choice != "auto")
            {
                var matching = sessions.Where(s => MediaSources.Key(s.SourceAppUserModelId) == choice).ToList();
                if (current != null && matching.Contains(current) && Playing(current)) return current;
                return matching.FirstOrDefault(Playing)
                    ?? (current != null && matching.Contains(current) ? current : matching.FirstOrDefault());
            }
            // Automatique : celle qui joue (on garde l'actuelle si elle joue), Spotify d'abord
            if (current != null && Playing(current)) return current;
            var playing = sessions.Where(Playing)
                .OrderBy(s => MediaSources.Key(s.SourceAppUserModelId) == "spotify" ? 0 : 1).FirstOrDefault();
            if (playing != null) return playing;
            if (current != null) return current;
            var spotify = sessions.FirstOrDefault(s => MediaSources.Key(s.SourceAppUserModelId) == "spotify");
            if (spotify != null) return spotify;
            try { return _manager.GetCurrentSession() ?? sessions.FirstOrDefault(); }
            catch { return sessions.FirstOrDefault(); }
        }

        /// <summary>Le réglage « Source » a changé : on relit tout de suite.</summary>
        public async Task ReselectAsync()
        {
            if (Demo) { await SetDemoAsync(false); return; }
            _session = null;
            await PollAsync();
        }

        /// <summary>Mode démo : la chanson inventée tourne en boucle, sans app de musique.</summary>
        public bool Demo { get; private set; }

        public async Task SetDemoAsync(bool on)
        {
            if (on == Demo) return;
            Demo = on;
            _session = null;
            _position = 0;
            _positionAt = DateTime.UtcNow;
            _apiSyncedAt = DateTime.MinValue;
            Track = on ? DemoSong.Track() : null;
            IsPlaying = on;
            SourceKey = on ? "demo" : "";
            Shuffle = Repeat = false;
            CanShuffle = CanRepeat = !on;
            CanSeek = true;
            TrackChanged?.Invoke();
            StateChanged?.Invoke();
            if (!on) await PollAsync();
        }

        private void DemoSeek(double seconds)
        {
            _position = Math.Max(0, seconds);
            _positionAt = DateTime.UtcNow;
        }

        public event Action TrackChanged;
        public event Action StateChanged;

        public async Task StartAsync()
        {
            _askedAt = DateTime.UtcNow;
            _failures = 0;
            try { _manager = await GlobalSystemMediaTransportControlsSessionManager.RequestAsync(); }
            catch (Exception e)
            {
                _manager = null;
                if (!_unavailableLogged) Log.Write("contrôles multimédia indisponibles : " + e.Message);
                _unavailableLogged = true;   // une seule ligne dans le journal, pas une toutes les 10 secondes
            }
        }

        public double PositionAt(DateTime utcNow)
        {
            if (!IsPlaying) return _position;
            var p = _position + (utcNow - _positionAt).TotalSeconds;
            return Track != null && Track.Duration > 0 ? Math.Min(p, Track.Duration) : p;
        }

        /// <summary>Position plus précise venant de l'API Spotify (si connectée).</summary>
        public void SyncPosition(double seconds, bool playing)
        {
            _position = seconds;
            _positionAt = DateTime.UtcNow;
            _apiSyncedAt = DateTime.UtcNow;
            if (IsPlaying != playing)
            {
                IsPlaying = playing;
                StateChanged?.Invoke();
            }
        }

        public async Task PollAsync()
        {
            if (Demo)
            {
                if (PositionAt(DateTime.UtcNow) >= DemoSong.Duration) DemoSeek(0);
                return;
            }
            if (_polling) return;
            _polling = true;
            try
            {
                if (_manager == null || _failures >= 10)
                {
                    if ((DateTime.UtcNow - _askedAt).TotalSeconds < 10) return;
                    await StartAsync();
                    if (_manager == null || Demo) return;
                }
                var session = PickSession();
                _session = session;
                if (session == null)
                {
                    bool had = IsPlaying || SourceKey.Length > 0;
                    _position = PositionAt(DateTime.UtcNow);
                    _positionAt = DateTime.UtcNow;
                    SourceKey = "";
                    IsPlaying = false;
                    _failures = 0;
                    if (had) StateChanged?.Invoke();   // une seule fois, pas chaque seconde
                    return;
                }

                SourceKey = MediaSources.Key(session.SourceAppUserModelId);
                var info = session.GetPlaybackInfo();
                var controls = info.Controls;
                CanShuffle = controls == null || controls.IsShuffleEnabled;
                CanRepeat = controls == null || controls.IsRepeatEnabled;
                CanSeek = controls == null || controls.IsPlaybackPositionEnabled;
                bool playing = info.PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;
                Shuffle = info.IsShuffleActive ?? false;
                Repeat = info.AutoRepeatMode.HasValue && info.AutoRepeatMode.Value != Windows.Media.MediaPlaybackAutoRepeatMode.None;

                var timeline = session.GetTimelineProperties();
                double duration = (timeline.EndTime - timeline.StartTime).TotalSeconds;
                double position = timeline.Position.TotalSeconds;
                if (playing && timeline.LastUpdatedTime.Year > 2000)
                {
                    var elapsed = (DateTimeOffset.Now - timeline.LastUpdatedTime).TotalSeconds;
                    if (elapsed > 0 && elapsed < 600) position += elapsed;
                }

                // une app de musique bloquée ne doit pas arrêter Mixtape avec elle
                var props = await session.TryGetMediaPropertiesAsync().AsTask().WaitAsync(TimeSpan.FromSeconds(5));
                _failures = 0;
                if (props == null || Demo) return;
                // les navigateurs donnent le titre de la vidéo et le nom de la chaîne
                var (title, artist) = SourceKey == "browser" || SourceKey == "youtubemusic"
                    ? LyricsMatch.Web(props.Title, props.Artist)
                    : (props.Title ?? "", (props.Artist ?? "").Trim());
                // le service fait partie de l'identifiant : changer de source recharge tout
                string id = (session.SourceAppUserModelId ?? "") + "|" + artist + "|" + (props.Title ?? "");
                bool changed = Track == null || Track.Id != id;

                if (changed)
                {
                    var thumb = await ReadThumbnailAsync(props);
                    if (Demo) return;
                    // Au changement de morceau, Windows donne parfois encore la pochette du précédent :
                    // dans ce cas on l'ignore (la pochette HD est cherchée ailleurs). Même album : c'est la bonne.
                    if (thumb != null && Track?.Thumbnail != null && !SameAlbum(Track, props.AlbumTitle, artist)
                        && thumb.AsSpan().SequenceEqual(Track.Thumbnail))
                        thumb = null;

                    Track = new TrackInfo
                    {
                        Id = id,
                        Title = title,
                        Artist = artist,
                        Album = props.AlbumTitle ?? "",
                        Duration = duration,
                        Thumbnail = thumb,
                    };
                }
                else if (duration > 0)
                {
                    Track.Duration = duration;
                }

                var predicted = PositionAt(DateTime.UtcNow);
                // Windows met à jour la position de Spotify par à-coups : on garde notre horloge
                // et on ne corrige que si l'écart se voit. Si l'API vient de donner une position
                // précise, on ne corrige plus que les vrais sauts (quelqu'un a avancé le morceau).
                bool apiFresh = (DateTime.UtcNow - _apiSyncedAt).TotalSeconds < 7;
                double tolerance = apiFresh ? 2.0 : 0.4;
                if (changed || playing != IsPlaying || Math.Abs(predicted - position) > tolerance)
                {
                    _position = position;
                    _positionAt = DateTime.UtcNow;
                }

                bool stateChanged = playing != IsPlaying;
                IsPlaying = playing;
                if (changed) TrackChanged?.Invoke();
                else if (stateChanged) StateChanged?.Invoke();
            }
            catch { _failures++; }
            finally { _polling = false; }
        }

        /// <summary>Deux titres de suite du même album ont la même pochette.</summary>
        public static bool SameAlbum(TrackInfo previous, string album, string artist) =>
            previous != null && !string.IsNullOrWhiteSpace(album)
            && string.Equals(previous.Album, album, StringComparison.OrdinalIgnoreCase)
            && string.Equals(previous.Artist, artist, StringComparison.OrdinalIgnoreCase);

        private static async Task<byte[]> ReadThumbnailAsync(GlobalSystemMediaTransportControlsSessionMediaProperties props)
        {
            try
            {
                if (props?.Thumbnail == null) return null;
                using var stream = await props.Thumbnail.OpenReadAsync();
                using var ms = new MemoryStream();
                await stream.AsStreamForRead().CopyToAsync(ms);
                return ms.ToArray();
            }
            catch { return null; }
        }

        /// <summary>Relit la pochette du titre en cours : Windows la donne parfois quelques secondes après le titre.</summary>
        public async Task<byte[]> LateThumbnailAsync()
        {
            var session = _session;
            if (session == null || Demo) return null;
            try { return await ReadThumbnailAsync(await session.TryGetMediaPropertiesAsync()); }
            catch { return null; }
        }

        // ── Commandes ───────────────────────────────────────────────

        public async void PlayPause()
        {
            if (_session == null && !Demo) return;
            _position = PositionAt(DateTime.UtcNow);
            _positionAt = DateTime.UtcNow;
            IsPlaying = !IsPlaying;
            _apiSyncedAt = DateTime.MinValue;
            StateChanged?.Invoke();
            if (Demo) return;
            try { await _session.TryTogglePlayPauseAsync(); } catch { }
        }

        public async void Next()
        {
            if (Demo) { DemoSeek(0); return; }
            try { if (_session != null) await _session.TrySkipNextAsync(); } catch { }
        }

        public async void Previous()
        {
            if (Demo) { DemoSeek(0); return; }
            try { if (_session != null) await _session.TrySkipPreviousAsync(); } catch { }
        }

        public async void Seek(double seconds)
        {
            if (Demo) { DemoSeek(seconds); return; }
            if (_session == null) return;
            _position = Math.Max(0, seconds);
            _positionAt = DateTime.UtcNow;
            try { await _session.TryChangePlaybackPositionAsync((long)(seconds * 10_000_000)); } catch { }
        }

        public async void ToggleShuffle()
        {
            if (_session == null) return;
            Shuffle = !Shuffle;
            try { await _session.TryChangeShuffleActiveAsync(Shuffle); } catch { }
        }

        public async void ToggleRepeat()
        {
            if (_session == null) return;
            Repeat = !Repeat;
            try
            {
                await _session.TryChangeAutoRepeatModeAsync(Repeat
                    ? Windows.Media.MediaPlaybackAutoRepeatMode.List
                    : Windows.Media.MediaPlaybackAutoRepeatMode.None);
            }
            catch { }
        }
    }
}
