using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Media;
using System.Windows.Threading;

namespace Mixtape.Core
{
    /// <summary>« J'aime » en attente d'envoi à Spotify (même règle que sur Mac).</summary>
    public static class PendingLikes
    {
        /// <summary>Refus définitif : inutile de renvoyer. Limite (429), session (401) ou panne (5xx) : on réessaiera.</summary>
        public static bool Refused(int status) => status >= 400 && status < 500 && status != 401 && status != 429;

        /// <summary>Demande envoyée ou refusée : on l'oublie, sauf si l'utilisateur a changé d'avis pendant l'envoi.</summary>
        public static bool Done(IDictionary<string, bool> pending, string uri, bool sent) =>
            pending.TryGetValue(uri, out var wanted) && wanted == sent && pending.Remove(uri);
    }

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

        // ── Couleurs du clip à l'écran ──
        private object _clipOwner;
        private Color[] _clipColors;

        /// <summary>Couleurs de ce qu'on voit : le clip s'il est à l'écran, sinon la pochette.</summary>
        public Color[] SceneColors => _clipColors ?? Art?.Colors;

        /// <summary>Une scène annonce les couleurs de son clip (null : plus de clip). La première garde la main.</summary>
        public void ShareClipColors(object scene, Color[] colors)
        {
            if (_clipOwner != null && _clipOwner != scene) return;
            _clipOwner = colors == null ? null : scene;
            _clipColors = colors;
        }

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
            LyricsService.Improved += (id, better) =>
                System.Windows.Application.Current?.Dispatcher.BeginInvoke(new Action(() =>
                {
                    if (_currentId != id) return;
                    Lyrics = better;
                    LyricsChanged?.Invoke();
                }));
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
            if (_ticks % 3 == 0) _ = SendPendingLikesAsync();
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
                // logo de l'app ou image illisible : surtout ne pas s'en servir pour reconnaître la vraie pochette
                if (quick == null) track.Thumbnail = null;
                if (_currentId == track.Id && quick != null)
                {
                    quick.TrackId = track.Id;
                    Art = quick;
                    ArtworkChanged?.Invoke();
                    EnsureDepth();
                }
            }

            if (!demo && _currentId == track.Id) _ = LoadHdArtworkAsync(track);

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
        }

        /// <summary>
        /// Même pochette en haute définition, cherchée pendant que les paroles arrivent. Si rien n'est trouvé et que
        /// Windows n'avait pas encore donné la pochette, on la relit ; sinon on n'affiche pas celle du titre précédent.
        /// </summary>
        private async Task LoadHdArtworkAsync(TrackInfo track)
        {
            try
            {
                var hd = await ArtworkService.DownloadHdAsync(track.PrimaryArtist, track.Album, track.Title, track.Thumbnail);
                if (_currentId != track.Id) return;   // titre déjà changé : rien à calculer
                var art = hd == null ? null : await Task.Run(() => ArtworkService.Process(hd));
                if (_currentId != track.Id) return;
                if (art == null)
                {
                    if (Art != null && Art.TrackId == track.Id) return;   // la pochette de Windows est déjà là
                    // elle arrive parfois quelques secondes après le titre (avant : rien, ou le logo de l'app)
                    for (int attempt = 0; art == null && attempt < 4; attempt++)
                    {
                        if (attempt > 0) await Task.Delay(1500);
                        if (_currentId != track.Id) return;
                        var late = await Media.LateThumbnailAsync();
                        art = late == null ? null : await Task.Run(() => ArtworkService.Process(late));
                    }
                    if (_currentId != track.Id || (art == null && Art == null)) return;
                }
                if (art != null) art.TrackId = track.Id;
                Art = art;
                ArtworkChanged?.Invoke();
                EnsureDepth();
            }
            catch (Exception e) { Log.Error("pochette", e); }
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

        private static Dictionary<string, bool> Pending => Settings.Current.PendingLikes ??= new Dictionary<string, bool>();
        private bool _sendingLikes;
        /// <summary>Compte les clics sur le cœur : une vérification plus ancienne est ignorée</summary>
        private int _likeEdits;

        /// <summary>Envoie un « J'aime » en attente dès que Spotify l'accepte (un seul à la fois).</summary>
        private async Task SendPendingLikesAsync()
        {
            if (_sendingLikes || Pending.Count == 0 || Api == null || !Api.IsConnected || !Api.HasAllPermissions || Api.WaitSeconds > 0) return;
            _sendingLikes = true;
            var next = Pending.First();
            try
            {
                try { await Api.SetSaved(next.Key, next.Value); }
                catch (SpotifyException e) when (PendingLikes.Refused(e.Status)) { Log.Write("J'aime refusé : " + e.Message); }
                if (PendingLikes.Done(Pending, next.Key, next.Value)) Settings.Current.Save();
            }
            catch { }   // réseau coupé ou nouvelle limite : on réessaiera
            finally { _sendingLikes = false; }
        }

        public async Task RefreshLikedAsync()
        {
            if (Api == null || !Api.IsConnected || !Api.HasAllPermissions || Media.Track == null || !Media.IsSpotify) return;
            var id = _currentId;
            try
            {
                var cur = await Api.CurrentTrack();
                if (cur == null || _currentId != id) return;
                _likedUri = cur.Value.uri;
                bool saved;
                // un « J'aime » en attente d'envoi : c'est lui qui compte
                if (!Pending.TryGetValue(_likedUri, out saved))
                {
                    int edit = _likeEdits;
                    saved = await Api.IsSaved(cur.Value.uri);
                    // un clic sur le cœur fait entre-temps a priorité
                    if (_currentId != id || edit != _likeEdits) return;
                }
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
            var id = _currentId;
            try
            {
                if (_likedUri == null)
                {
                    var cur = await Api.CurrentTrack();
                    if (cur == null || _currentId != id) return L.T("Impossible de modifier tes Titres likés");
                    _likedUri = cur.Value.uri;
                }
                var uri = _likedUri;
                bool newValue = !(Liked ?? false);
                _likeEdits++;
                Liked = newValue;
                LikedChanged?.Invoke();
                if (Pending.Remove(uri)) Settings.Current.Save();
                try
                {
                    await Api.SetSaved(uri, newValue);
                }
                catch (SpotifyException e) when (e.Status == 429)
                {
                    // Spotify fait patienter : le cœur reste comme demandé, l'envoi se fera tout seul
                    Pending[uri] = newValue;
                    Settings.Current.Save();
                    return L.T("J'aime noté, envoyé à Spotify dans ") + RateLimit.Label(Api.WaitSeconds);
                }
                catch
                {
                    // titre changé pendant l'envoi : le cœur affiché est celui d'un autre morceau
                    if (_currentId == id) { Liked = !newValue; LikedChanged?.Invoke(); }
                    throw;
                }
                finally { _likeEdits++; }   // une vérification partie avant l'enregistrement ne compte plus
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
