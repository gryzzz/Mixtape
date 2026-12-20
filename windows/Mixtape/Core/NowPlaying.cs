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
    }
}
