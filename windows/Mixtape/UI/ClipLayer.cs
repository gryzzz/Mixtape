using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>
    /// Clip en fond : l'extrait de 30 s du clip à la place de la pochette floue.
    /// Muet (jamais de son), en boucle, plein écran recadré au centre, assombri et un peu flouté.
    /// Une seule vidéo à la fois ; coupé en Perf.Light et quand la batterie est basse (avec le mode économie).
    /// En pause avec la musique et en mode économie. Prioritaire : la scène retire l'artiste et la
    /// pochette 3D tant que la vidéo est à l'écran (voir Active et ActiveChanged).
    /// </summary>
    public sealed class ClipLayer : Grid
    {
        private readonly NowPlaying _np;
        private readonly MediaElement _video;
        private readonly TextBlock _credit;
        private readonly DispatcherTimer _timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        private string _file;
        private bool _shown, _frozen, _playing, _detached;
        /// <summary>La vidéo de _file est ouverte (elle a une image à montrer)</summary>
        private bool _ready;
        private bool _wasActive;
        /// <summary>Fichier que Windows n'arrive pas à lire : pas de nouvel essai en boucle</summary>
        private string _broken;

        /// <summary>Une vidéo est vraiment à l'écran (pas seulement trouvée).</summary>
        public bool Active => _shown && _ready;

        /// <summary>La vidéo arrive ou part : la scène montre ou cache l'artiste et la pochette 3D.</summary>
        public event Action ActiveChanged;

        // ── Couleurs du clip (halo et accents) ──
        /// <summary>Secondes après l'ouverture où l'on regarde l'image du clip.</summary>
        private static readonly double[] SampleTimes = { 0.5, 4, 9 };
        private const int SampleWidth = 48, SampleHeight = 27;
        private readonly DispatcherTimer _sampler = new DispatcherTimer();
        private readonly List<byte> _samples = new List<byte>();
        private int _sampleIndex;

        /// <summary>Couleurs de la vidéo à l'écran (null : pas encore connues).</summary>
        public Color[] ClipColors { get; private set; }

        /// <summary>Les couleurs de la vidéo sont connues ou plus précises.</summary>
        public event Action ColorsChanged;

        private void ResetColors()
        {
            _sampler.Stop();
            _samples.Clear();
            _sampleIndex = 0;
            ClipColors = null;
        }

        private void StartSampling()
        {
            ResetColors();
            _sampler.Interval = TimeSpan.FromSeconds(SampleTimes[0]);
            _sampler.Start();
        }

        private void Sample()
        {
            _sampler.Stop();
            if (_detached || !_ready) return;
            if (_shown) TakeSample();
            _sampleIndex++;
            if (_sampleIndex >= SampleTimes.Length) return;
            _sampler.Interval = TimeSpan.FromSeconds(SampleTimes[_sampleIndex] - SampleTimes[_sampleIndex - 1]);
            _sampler.Start();
        }

        /// <summary>Petite copie de l'image en cours (sans le voile sombre), ajoutée aux précédentes.</summary>
        private void TakeSample()
        {
            try
            {
                var visual = new DrawingVisual();
                using (var dc = visual.RenderOpen())
                    dc.DrawRectangle(new VisualBrush(_video) { Stretch = Stretch.Fill }, null, new Rect(0, 0, SampleWidth, SampleHeight));
                var shot = new RenderTargetBitmap(SampleWidth, SampleHeight, 96, 96, PixelFormats.Pbgra32);
                shot.Render(visual);
                var pixels = new byte[SampleWidth * SampleHeight * 4];
                shot.CopyPixels(pixels, SampleWidth * 4, 0);

                bool black = true;
                for (int i = 0; i < pixels.Length && black; i += 4)
                    if (pixels[i] > 12 || pixels[i + 1] > 12 || pixels[i + 2] > 12) black = false;
                if (black) return;   // image pas encore décodée (ou fondu au noir)

                _samples.AddRange(pixels);
                ClipColors = ArtworkService.ColorsOf(_samples.ToArray());
                PublishColors();
                ColorsChanged?.Invoke();
            }
            catch (Exception ex) { Log.Write("couleurs du clip : " + ex.Message); }
        }

        /// <summary>Donne les couleurs du clip au mini-lecteur, à la recherche et au partage (null : retour à la pochette).</summary>
        private void PublishColors() => _np.ShareClipColors(this, Active ? ClipColors : null);

        private void Notify()
        {
            PublishColors();
            if (_detached || Active == _wasActive) return;
            _wasActive = Active;
            ActiveChanged?.Invoke();
        }

        private static bool _powerSaving;
        private static DateTime _powerChecked = DateTime.MinValue;

        /// <summary>false pour l'aperçu des réglages : une seule vidéo à la fois (celle du bureau).</summary>
        public bool Allowed { get; set; } = true;

        public ClipLayer(NowPlaying np)
        {
            _np = np;
            IsHitTestVisible = false;
            ClipToBounds = true;
            Opacity = 0;
            Visibility = Visibility.Collapsed;

            _video = new MediaElement
            {
                LoadedBehavior = MediaState.Manual,
                UnloadedBehavior = MediaState.Manual,
                IsMuted = true,
                Volume = 0,
                ScrubbingEnabled = false,
                Stretch = Stretch.UniformToFill,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                // un peu plus grand que l'écran : le flou ne laisse pas de bord clair
                Margin = new Thickness(-30),
            };
            RenderOptions.SetBitmapScalingMode(_video, BitmapScalingMode.Linear);
            // flou léger seulement (calculé par la carte graphique) ; jamais en Perf.Light
            if (!Perf.Light) _video.Effect = new BlurEffect { Radius = 2, RenderingBias = RenderingBias.Performance, KernelType = KernelType.Gaussian };
            _video.MediaOpened += (s, e) =>
            {
                if (_file == null) return;
                if (!_video.HasVideo)   // vidéo personnelle sans image (son seul) : on garde la pochette
                {
                    _broken = _file;
                    Hide(true);
                    return;
                }
                _ready = true;
                if (_shown) Ui.FadeTo(this, 1, 1.0);
                StartSampling();
                Notify();
            };
            // en boucle
            _video.MediaEnded += (s, e) => { _video.Position = TimeSpan.Zero; if (_playing) _video.Play(); };
            _video.MediaFailed += (s, e) =>
            {
                Log.Write("clip illisible : " + e.ErrorException?.Message);
                _broken = _file;
                Hide(true);
            };
            Children.Add(_video);
            // voile sombre : les paroles restent lisibles sur n'importe quel clip
            Children.Add(new Rectangle { Fill = Ui.Black(0.35), IsHitTestVisible = false });

            // mention demandée par Apple pour les extraits : petite, peu visible
            _credit = Ui.Text(L.T("Extrait du clip") + " · Apple Music", 11, FontWeights.Medium, Ui.White(0.38));
            _credit.HorizontalAlignment = HorizontalAlignment.Right;
            _credit.VerticalAlignment = VerticalAlignment.Top;
            _credit.Margin = new Thickness(0, 10, 16, 0);
            Children.Add(_credit);

            _np.TrackChanged += OnTrack;
            _np.StateChanged += Refresh;
            MusicVideoService.Changed += Refresh;
            _timer.Tick += (s, e) => Refresh();
            _timer.Start();
            _sampler.Tick += (s, e) => Sample();
            OnTrack();
        }

        private void OnTrack()
        {
            _broken = null;   // un nouvel essai par morceau : le fichier a pu être remplacé
            if (Settings.Current.ClipEnabled && _np.Media.Track != null && !_np.Media.Demo) MusicVideoService.Load(_np.Media.Track);
            Refresh();
        }

        /// <summary>Mode économie : vidéo en pause quand personne ne la voit.</summary>
        public void SetFrozen(bool frozen)
        {
            _frozen = frozen;
            Refresh();
        }

        /// <summary>Débranché avec 30 % de batterie ou moins (batterie inconnue : `charge` vaut 1).</summary>
        public static bool BatteryLow(bool unplugged, double charge) => unplugged && Math.Round(charge * 100) <= 30;

        /// <summary>Batterie basse (avec le mode économie) ou économiseur de batterie de Windows : pas de clip.</summary>
        public static bool PowerSaving
        {
            get
            {
                if ((DateTime.UtcNow - _powerChecked).TotalSeconds < 20) return _powerSaving;
                _powerChecked = DateTime.UtcNow;
                bool saving = Perf.Light;
                try
                {
                    var power = System.Windows.Forms.SystemInformation.PowerStatus;
                    if (Settings.Current.EconomyEnabled &&
                        BatteryLow(power.PowerLineStatus == System.Windows.Forms.PowerLineStatus.Offline, power.BatteryLifePercent))
                        saving = true;
                }
                catch { }
                try
                {
                    if (global::Windows.System.Power.PowerManager.EnergySaverStatus == global::Windows.System.Power.EnergySaverStatus.On) saving = true;
                }
                catch { }
                _powerSaving = saving;
                return saving;
            }
        }

        public void Refresh()
        {
            if (_detached) return;
            var t = _np.Media.Track;
            if (Allowed && Settings.Current.ClipEnabled && !_np.Media.Demo) MusicVideoService.CheckFolder(t);
            var file = MusicVideoService.ReadyFile;
            bool want = Allowed && !_np.Media.Demo && Settings.Current.ClipEnabled && !PowerSaving
                        && t != null && file != null && file != _broken && MusicVideoService.ReadyKey == MusicVideoService.KeyFor(t);
            if (!want) { if (_shown) Hide(false); return; }

            if (file != _file || !_shown)
            {
                bool newFile = file != _file;
                _shown = true;
                Visibility = Visibility.Visible;
                if (newFile)
                {
                    BeginAnimation(OpacityProperty, null);
                    Opacity = 0;
                    _file = file;
                    _ready = false;
                    ResetColors();
                    _credit.Visibility = MusicVideoService.ReadyIsOwn ? Visibility.Collapsed : Visibility.Visible;
                    _video.Source = new Uri(file);
                    _playing = false;
                    _video.Play();          // ouvre la vidéo (fondu dans MediaOpened)
                    _playing = true;
                }
                else Ui.FadeTo(this, 1, 0.8);
                Notify();
            }

            PublishColors();   // l'autre scène (plein écran) a pu se fermer
            bool play = _np.Media.IsPlaying && !_frozen;
            if (play != _playing)
            {
                _playing = play;
                if (play) _video.Play(); else _video.Pause();
            }
        }

        /// <summary>Retour à la pochette floue, en fondu.</summary>
        private void Hide(bool now)
        {
            _shown = false;
            Notify();
            void Done()
            {
                if (_shown) return;
                _video.Stop();
                _video.Source = null;
                _file = null;
                _ready = false;
                ResetColors();
                _playing = false;
                Visibility = Visibility.Collapsed;
            }
            if (now) { BeginAnimation(OpacityProperty, null); Opacity = 0; Done(); return; }
            var fade = new DoubleAnimation(0, TimeSpan.FromSeconds(0.8)) { EasingFunction = new QuadraticEase() };
            fade.Completed += (s, e) => Done();
            BeginAnimation(OpacityProperty, fade);
        }

        public void Detach()
        {
            _detached = true;
            _np.ShareClipColors(this, null);
            _np.TrackChanged -= OnTrack;
            _np.StateChanged -= Refresh;
            MusicVideoService.Changed -= Refresh;
            _timer.Stop();
            _sampler.Stop();
            _video.Stop();
            _video.Source = null;
        }
    }
}
