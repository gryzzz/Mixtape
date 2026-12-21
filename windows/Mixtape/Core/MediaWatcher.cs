using System;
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
    /// Lit Spotify grâce aux contrôles multimédia de Windows (ceux du volume / de l'écran verrouillé).
    /// Aucun compte développeur nécessaire.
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

        public TrackInfo Track { get; private set; }
        public bool IsPlaying { get; private set; }
        public bool SpotifyFound => _session != null;
        public bool Shuffle { get; private set; }
        public bool Repeat { get; private set; }

        public event Action TrackChanged;
        public event Action StateChanged;

        public async Task StartAsync()
        {
            try { _manager = await GlobalSystemMediaTransportControlsSessionManager.RequestAsync(); }
            catch { _manager = null; }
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
            if (_manager == null || _polling) return;
            _polling = true;
            try
            {
                var session = _manager.GetSessions().FirstOrDefault(s =>
                    (s.SourceAppUserModelId ?? "").IndexOf("spotify", StringComparison.OrdinalIgnoreCase) >= 0);
                _session = session;
                if (session == null)
                {
                    if (IsPlaying || Track != null)
                    {
                        IsPlaying = false;
                        StateChanged?.Invoke();
                    }
                    return;
                }

                var info = session.GetPlaybackInfo();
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

                var props = await session.TryGetMediaPropertiesAsync();
                if (props == null) return;
                string id = (props.Artist ?? "") + "|" + (props.Title ?? "");
                bool changed = Track == null || Track.Id != id;

                if (changed)
                {
                    byte[] thumb = null;
                    try
                    {
                        if (props.Thumbnail != null)
                        {
                            using var stream = await props.Thumbnail.OpenReadAsync();
                            using var ms = new MemoryStream();
                            await stream.AsStreamForRead().CopyToAsync(ms);
                            thumb = ms.ToArray();
                        }
                    }
                    catch { }

                    Track = new TrackInfo
                    {
                        Id = id,
                        Title = props.Title ?? "",
                        Artist = props.Artist ?? "",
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
            catch { }
            finally { _polling = false; }
        }

        // ── Commandes ───────────────────────────────────────────────

        public async void PlayPause()
        {
            if (_session == null) return;
            _position = PositionAt(DateTime.UtcNow);
            _positionAt = DateTime.UtcNow;
            IsPlaying = !IsPlaying;
            _apiSyncedAt = DateTime.MinValue;
            StateChanged?.Invoke();
            try { await _session.TryTogglePlayPauseAsync(); } catch { }
        }

        public async void Next()
        {
            try { if (_session != null) await _session.TrySkipNextAsync(); } catch { }
        }

        public async void Previous()
        {
            try { if (_session != null) await _session.TrySkipPreviousAsync(); } catch { }
        }

        public async void Seek(double seconds)
        {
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
