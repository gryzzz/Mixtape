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
        /// <summary>Le détourage de la pochette en cours est prêt (ou a échoué).</summary>
        public event Action DepthChanged;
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

        private readonly LyricsClock _lyricsClock = new LyricsClock();

        /// <summary>
        /// Position pour allumer les mots : avance fixe + décalages (réglage, titre, sortie audio),
        /// sans jamais reculer pour une petite correction.
        /// </summary>
        public double LyricsPosition =>
            _lyricsClock.Position(Position + LyricsClock.Lead + LyricsSync.Shift, Lyrics);

        public async Task StartAsync()
        {
            await Media.StartAsync();
            await LyricsSync.RefreshOutputAsync();
            await Media.PollAsync();
            _poll.Start();
        }

        public void Stop() => _poll.Stop();

        private async Task Tick()
        {
            await Media.PollAsync();
            _ticks++;
            // le titre a pu être liké depuis l'app Spotify
            // (peu de demandes : au-delà d'une limite Spotify refuse tout, même les « J'aime »)
            if (_ticks % 300 == 0) await RefreshLikedAsync();
            // Avec l'API Spotify connectée, la position est plus précise
            if (_ticks % 15 == 0) await SyncFromApiAsync();
            // casque Bluetooth branché ou débranché : retard de la sortie audio
            if (_ticks % 10 == 0) await LyricsSync.RefreshOutputAsync();
        }

        private async void OnTrackChanged()
        {
            var track = Media.Track;
            if (track == null)
            {
                // Plus aucun titre (fin de la démo) : on vide l'écran
                _currentId = null;
                Lyrics = new LyricsResult { Kind = LyricsKind.NotFound };
                Art = null;
                Bpm = BeatOffset = 0;
                TrackChanged?.Invoke();
                LyricsChanged?.Invoke();
                ArtworkChanged?.Invoke();
                return;
            }
            bool demo = track.Id == DemoSong.Id;
            _currentId = track.Id;
            LyricsSync.SetTrack(track.Id);
            TrackChanged?.Invoke();
            Liked = null;
            _likedUri = null;
            LikedChanged?.Invoke();
            _ = RefreshLikedSoon(track.Id);
            _ = SyncSoon(track.Id);

            Lyrics = new LyricsResult { Kind = LyricsKind.Loading };
            LyricsChanged?.Invoke();
            Bpm = 0;
            BeatOffset = 0;
            var tempoTask = demo ? Task.FromResult((double)DemoSong.Bpm) : TempoService.BpmAsync(track.PrimaryArtist, track.Title, track.Duration);

            // 1. Pochette donnée par Windows : tout de suite
            if (track.Thumbnail != null)
            {
                var quick = await Task.Run(() => ArtworkService.Process(track.Thumbnail));
                if (_currentId == track.Id && quick != null)
                {
                    quick.TrackId = track.Id;
                    Art = quick;
                    ArtworkChanged?.Invoke();
                    EnsureDepth();
                }
            }

            // 2. Paroles
            var lyrics = demo ? DemoSong.Lyrics() : await LyricsService.FetchAsync(track);
            if (_currentId == track.Id)
            {
                Lyrics = lyrics;
                LyricsChanged?.Invoke();
                if (!lyrics.Sure && lyrics.Kind != LyricsKind.Synced) _ = RetryLyrics(track);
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
            if (demo) return;
            var hd = await ArtworkService.DownloadHdAsync(track.PrimaryArtist, track.Album, track.Title, track.Thumbnail);
            if (_currentId != track.Id) return;   // titre déjà changé : rien à calculer
            if (hd != null)
            {
                var sharp = await Task.Run(() => ArtworkService.Process(hd));
                if (_currentId == track.Id && sharp != null)
                {
                    sharp.TrackId = track.Id;
                    Art = sharp;
                    ArtworkChanged?.Invoke();
                    EnsureDepth();
                }
            }
        }

        /// <summary>Le réseau a flanché pendant la recherche des paroles : on réessaie un peu plus tard.</summary>
        private async Task RetryLyrics(TrackInfo track)
        {
            foreach (var wait in new[] { 15, 45 })
            {
                await Task.Delay(TimeSpan.FromSeconds(wait));
                if (_currentId != track.Id) return;
                var again = await LyricsService.FetchAsync(track);
                if (_currentId != track.Id) return;
                if (again.Kind != Lyrics?.Kind || again.Kind == LyricsKind.Synced)
                {
                    Lyrics = again;
                    LyricsChanged?.Invoke();
                }
                if (again.Sure || again.Kind == LyricsKind.Synced) return;
            }
        }

        // ── Horloge derrière l'artiste ──────────────────────────────

        /// <summary>
        /// Détoure l'artiste de la pochette en cours, une seule fois et en arrière-plan,
        /// si le mode est activé (jamais en mode léger). Rien ne bloque l'affichage.
        /// </summary>
        public async void EnsureDepth()
        {
            var art = Art;
            if (art == null || art.DepthDone || art.DepthPending) return;
            if (!Settings.Current.DepthEnabled || Mixtape.UI.Perf.Light) return;
            art.DepthPending = true;
            DepthArt depth = null;
            try { depth = await Task.Run(() => SubjectCutout.PrepareAsync(art)); } catch { }
            art.Depth = depth;
            art.DepthDone = true;
            art.DepthPending = false;
            if (ReferenceEquals(Art, art)) DepthChanged?.Invoke();
        }

        // ── Synchronisation précise ─────────────────────────────────

        /// <summary>
        /// Position exacte depuis l'API Spotify. On compense le temps de l'aller-retour réseau :
        /// la position reçue date d'environ la moitié de ce temps.
        /// </summary>
        private async Task SyncFromApiAsync()
        {
            // L'API Spotify ne sait rien des autres services
            if (Api == null || !Api.IsConnected || Media.Track == null || !Media.IsSpotify) return;
            try
            {
                var watch = System.Diagnostics.Stopwatch.StartNew();
                var track = Media.Track;
                var state = await Api.PlayerStateWithName();
                watch.Stop();
                if (!state.HasValue || track != Media.Track) return;
                // Un autre appareil (téléphone…) ou un autre titre : on ne touche à rien
                if (!SameTitle(state.Value.name, track.Title)) return;
                double latency = Math.Min(watch.Elapsed.TotalSeconds, 2.0) / 2;
                double pos = state.Value.position + (state.Value.playing ? latency : 0);
                Media.SyncPosition(pos, state.Value.playing);
            }
            catch { }
        }

        // ── J'aime ──────────────────────────────────────────────────

        private static string Simple(string s) =>
            new string((s ?? "").ToLowerInvariant().Where(char.IsLetterOrDigit).ToArray());

        private static bool SameTitle(string a, string b)
        {
            var x = Simple(a);
            var y = Simple(b);
            if (x.Length == 0 || y.Length == 0) return false;
            return x == y || x.StartsWith(y) || y.StartsWith(x);
        }

        private async Task SyncSoon(string id)
        {
            // un titre qui démarre : position exacte tout de suite, sans attendre 3 s
            await Task.Delay(700);
            if (_currentId == id) await SyncFromApiAsync();
        }

        private async Task RefreshLikedSoon(string id)
        {
            // Spotify met un instant à annoncer le nouveau titre
            await Task.Delay(1500);
            if (_currentId == id) await RefreshLikedAsync();
        }

        public async Task RefreshLikedAsync()
        {
            if (Api == null || !Api.IsConnected || !Api.HasAllPermissions || Media.Track == null || !Media.IsSpotify) return;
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
            if (!Media.IsSpotify) return null;   // « J'aime » n'existe que pour Spotify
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
            catch (Exception e)
            {
                // la vraie raison, sinon impossible de savoir quoi faire
                return L.T("Impossible de modifier tes Titres likés") + " · " + e.Message;
            }
        }
    }
}
