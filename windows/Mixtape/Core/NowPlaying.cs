using System;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Threading;

namespace Mixtape.Core
{
    /// <summary>
    /// Ce qui joue en ce moment : morceau, pochette (rapide puis HD), paroles.
    /// Partagé par le fond d'écran, l'économiseur et le mini-lecteur.
    /// </summary>
    public sealed class NowPlaying
    {
        public MediaWatcher Media { get; } = new MediaWatcher();
        public SpotifyApi Api { get; }
        public ArtworkResult Art { get; private set; }
        public LyricsResult Lyrics { get; private set; } = new LyricsResult { Kind = LyricsKind.NotFound };

        /// <summary>Tempo du morceau (0 = inconnu) et décalage des temps (aligné sur le début des paroles).</summary>
        public double Bpm { get; private set; }
        public double BeatOffset { get; private set; }

        public event Action TrackChanged;
        public event Action ArtworkChanged;
        public event Action LyricsChanged;
        public event Action StateChanged;
        public event Action LikedChanged;

        /// <summary>Le titre en cours est-il dans « Titres likés » ? (null = inconnu)</summary>
        public bool? Liked { get; private set; }
        private string _likedUri;

        private readonly DispatcherTimer _poll = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        private int _ticks;
        private string _currentId;

        public NowPlaying(SpotifyApi api = null)
        {
            Api = api;
            Media.TrackChanged += OnTrackChanged;
            Media.StateChanged += () => StateChanged?.Invoke();
            _poll.Tick += async (s, e) => await Tick();
        }

        public double Position => Media.PositionAt(DateTime.UtcNow);

        public async Task StartAsync()
        {
            await Media.StartAsync();
            await Media.PollAsync();
            _poll.Start();
        }

        public void Stop() => _poll.Stop();

        private async Task Tick()
        {
            await Media.PollAsync();
            _ticks++;
            // le titre a pu être liké depuis l'app Spotify
            if (_ticks % 30 == 0) await RefreshLikedAsync();
            // Avec l'API Spotify connectée, la position est plus précise
            if (Api != null && Api.IsConnected && _ticks % 3 == 0 && Media.Track != null)
            {
                try
                {
                    var state = await Api.PlayerState();
                    if (state.HasValue) Media.SyncPosition(state.Value.position, state.Value.playing);
                }
                catch { }
            }
        }

        private async void OnTrackChanged()
        {
            var track = Media.Track;
            if (track == null) return;
            _currentId = track.Id;
            TrackChanged?.Invoke();
            Liked = null;
            _likedUri = null;
            LikedChanged?.Invoke();
            _ = RefreshLikedSoon(track.Id);

            Lyrics = new LyricsResult { Kind = LyricsKind.Loading };
            LyricsChanged?.Invoke();
            Bpm = 0;
            BeatOffset = 0;
            var tempoTask = TempoService.BpmAsync(track.PrimaryArtist, track.Title, track.Duration);

            // 1. Pochette donnée par Windows : tout de suite
            if (track.Thumbnail != null)
            {
                var quick = await Task.Run(() => ArtworkService.Process(track.Thumbnail));
                if (_currentId == track.Id && quick != null)
                {
                    Art = quick;
                    ArtworkChanged?.Invoke();
                }
            }

            // 2. Paroles
            var lyrics = await LyricsService.FetchAsync(track);
            if (_currentId == track.Id)
            {
                Lyrics = lyrics;
                LyricsChanged?.Invoke();
            }

            // 3. Tempo, calé sur la première ligne chantée
            var bpm = await tempoTask;
            if (_currentId == track.Id)
            {
                Bpm = bpm;
                var first = lyrics?.Lines?.FirstOrDefault(l => !string.IsNullOrWhiteSpace(l.Text));
                BeatOffset = lyrics?.Kind == LyricsKind.Synced && first != null ? first.Time : 0;
            }

            // 4. Même pochette en haute définition
            var hd = await ArtworkService.DownloadHdAsync(track.PrimaryArtist, track.Album);
            if (hd != null)
            {
                var sharp = await Task.Run(() => ArtworkService.Process(hd));
                if (_currentId == track.Id && sharp != null)
                {
                    Art = sharp;
                    ArtworkChanged?.Invoke();
                }
            }
        }

        // ── J'aime ──────────────────────────────────────────────────

        private async Task RefreshLikedSoon(string id)
        {
            // Spotify met un instant à annoncer le nouveau titre
            await Task.Delay(1500);
            if (_currentId == id) await RefreshLikedAsync();
        }

        public async Task RefreshLikedAsync()
        {
            if (Api == null || !Api.IsConnected || !Api.HasAllPermissions || Media.Track == null) return;
            var id = _currentId;
            try
            {
                var cur = await Api.CurrentTrack();
                if (cur == null || _currentId != id) return;
                var saved = await Api.IsSaved(cur.Value.uri);
                if (_currentId != id) return;
                _likedUri = cur.Value.uri;
                if (Liked != saved) { Liked = saved; LikedChanged?.Invoke(); }
            }
            catch { }
        }

        /// <summary>Ajoute ou retire le titre en cours. Renvoie le message à afficher.</summary>
        public async Task<string> ToggleLikeAsync()
        {
            if (Api == null || !Api.IsConnected) return L.T("Connecte Spotify dans les réglages pour liker des titres");
            if (!Api.HasAllPermissions) return L.T("Reconnecte Spotify dans les réglages pour liker des titres");
            if (Media.Track == null) return null;
            try
            {
                if (_likedUri == null)
                {
                    var cur = await Api.CurrentTrack();
                    if (cur == null) return L.T("Impossible de modifier tes Titres likés");
                    _likedUri = cur.Value.uri;
                }
                bool newValue = !(Liked ?? false);
                Liked = newValue;
                LikedChanged?.Invoke();
                try
                {
                    await Api.SetSaved(_likedUri, newValue);
                }
                catch
                {
                    Liked = !newValue;
                    LikedChanged?.Invoke();
                    throw;
                }
                return newValue ? L.T("Ajouté à tes Titres likés") : L.T("Retiré de tes Titres likés");
            }
            catch
            {
                return L.T("Impossible de modifier tes Titres likés");
            }
        }
    }
}
