using System;
using System.Collections.Generic;
using System.Linq;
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
    /// La scène « ambiance » : pochette floutée qui dérive, halo, horloge, paroles géantes, pochette 3D.
    /// Utilisée par le fond d'écran et par l'économiseur.
    /// </summary>
    public sealed class Scene : Grid
    {
        private readonly NowPlaying _np;
        private readonly bool _saver;

        private readonly Grid _bgHost = new Grid { Margin = new Thickness(-90) };
        private readonly Image _bgA = new Image { Stretch = Stretch.UniformToFill };
        private readonly Image _bgB = new Image { Stretch = Stretch.UniformToFill, Opacity = 0 };
        private bool _useA = true;
        /// <summary>Clip en fond (UI/ClipLayer.cs), entre la pochette floue et le reste</summary>
        private readonly ClipLayer _clip;

        private readonly Ellipse _blobA = new Ellipse { Width = 1100, Height = 1100, IsHitTestVisible = false };
        private readonly Ellipse _blobB = new Ellipse { Width = 950, Height = 950, IsHitTestVisible = false };

        // Fond animé (« aurore ») : grandes nappes de couleur qui dérivent, tournent et se mélangent
        private readonly Grid _aurora = new Grid { IsHitTestVisible = false, Opacity = 0, Visibility = Visibility.Collapsed };
        private readonly List<Ellipse> _sheets = new List<Ellipse>();
        private readonly List<(Animatable Target, DependencyProperty Prop, double From, double To, double Seconds)> _auroraMotion
            = new List<(Animatable, DependencyProperty, double, double, double)>();
        private bool _auroraOn, _auroraMoving;

        private readonly Grid _glow = new Grid { IsHitTestVisible = false };
        private readonly Rectangle _gTop = new Rectangle { Height = 120, VerticalAlignment = VerticalAlignment.Top };
        private readonly Rectangle _gBottom = new Rectangle { Height = 120, VerticalAlignment = VerticalAlignment.Bottom };
        private readonly Rectangle _gLeft = new Rectangle { Width = 120, HorizontalAlignment = HorizontalAlignment.Left };
        private readonly Rectangle _gRight = new Rectangle { Width = 120, HorizontalAlignment = HorizontalAlignment.Right };

        private readonly TextBlock _date;
        private readonly TextBlock _time;
        private readonly StackPanel _clock;

        // ── Scène « horloge derrière l'artiste » (analyse pré-calculée dans SubjectCutout) ──
        private readonly Grid _depth = new Grid { IsHitTestVisible = false, Opacity = 0, Visibility = Visibility.Collapsed };
        private readonly Canvas _depthBack = new Canvas();
        private readonly Canvas _depthFront = new Canvas();
        private readonly Canvas _depthClockHost = new Canvas();
        private readonly Grid _depthBlurred = new Grid();
        private readonly Image _depthBlurredImage = new Image { Stretch = Stretch.Fill };
        private readonly Rectangle _depthDim = new Rectangle { Fill = Brushes.Black, Opacity = 0 };
        private readonly Image _depthSharp = new Image { Stretch = Stretch.Fill };
        private readonly Image _depthShadow = new Image { Stretch = Stretch.Fill };
        private readonly Image _depthCutout = new Image { Stretch = Stretch.Fill };
        private readonly Ellipse _depthVeil = new Ellipse { Opacity = 0 };
        private readonly Rectangle _depthSide = new Rectangle();
        private readonly StackPanel _depthClock = new StackPanel();
        private readonly TextBlock _depthDate, _depthTime;
        private readonly ScaleTransform _breathe = new ScaleTransform(1, 1);
        private DepthLayout.Result _depthLayout;
        private DepthLayout.Edges? _cutMaskEdges, _softMaskEdges;
        private DepthArt _sharpMaskFor;
        private DepthArt _shownDepth;
        private string _shownDepthTrack;
        private bool _shownMono;
        private bool _depthOn;

        private readonly Grid _center = new Grid();
        private readonly Viewbox _lyricsBox = new Viewbox { StretchDirection = StretchDirection.DownOnly };
        private readonly StackPanel _lyrics = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center };
        private readonly TextBlock _nextLine;
        private readonly StackPanel _titleCard = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        private readonly TextBlock _title, _artist, _subtitle;

        private readonly StackPanel _karaoke = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        /// <summary>Mouvements lents du fond flou, et s'ils tournent en ce moment.</summary>
        private readonly List<(Animatable Target, DependencyProperty Prop, double From, double To, double Seconds)> _bgMotion
            = new List<(Animatable, DependencyProperty, double, double, double)>();
        private bool _bgMoving;
        private readonly TranslateTransform _karaokeShift = new TranslateTransform();
        private readonly Border _minimal;
        private readonly TextBlock _minimalText;

        // Style « Vague » : toute la ligne, chaque mot ondule (TranslateTransform animée, sans mise en page)
        private readonly StackPanel _wave = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        private readonly List<TextBlock> _waveWords = new List<TextBlock>();
        private readonly List<(TranslateTransform Move, DoubleAnimation Anim)> _waveMotion = new List<(TranslateTransform, DoubleAnimation)>();
        private int _waveLit = -1;
        // Style « Machine à écrire » : 4 morceaux de texte réutilisés (fini, en cours, curseur, reste invisible)
        private readonly Border _typer;
        private readonly TextBlock _typerText;
        private readonly System.Windows.Documents.Run _typedDone = new System.Windows.Documents.Run(),
            _typedNow = new System.Windows.Documents.Run(), _typedCursor = new System.Windows.Documents.Run("▏"),
            _typedRest = new System.Windows.Documents.Run { Foreground = Brushes.Transparent };
        private readonly Grid _typerEmojis = new Grid { IsHitTestVisible = false };
        private int _typed = -1;
        private bool _cursorOn;
        // Style « Clip de rap » : 3 mots au plus, en capitales, inclinés
        private readonly StackPanel _rap = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        private readonly RotateTransform _rapTilt = new RotateTransform();
        private int _rapStart = -1, _rapShown;
        private IReadOnlyList<(int Index, string Emoji)> _rapPicks = new List<(int Index, string Emoji)>();
        private readonly StackPanel _intro = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, Opacity = 0, IsHitTestVisible = false };
        private readonly TextBlock _introTitle, _introArtist;
        private readonly ScaleTransform _introScale = new ScaleTransform(1, 1);
        private readonly DispatcherTimer _introTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(3) };
        private string _lastTrackId;
        private bool _introVisible;

        private readonly Border _cover;
        private readonly Border _badge;
        private readonly TextBlock _badgeTitle, _badgeArtist;

        // Paroles vérifiées toutes les 40 ms, juste avant l'affichage : le mot s'allume pile à temps
        private readonly DispatcherTimer _lyricsTimer = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(40) };
        private readonly DispatcherTimer _clockTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        private readonly DispatcherTimer _beatTimer = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(Perf.Software ? 120 : Perf.Light ? 50 : 33) };
        // Le halo grandit avec le rythme par une échelle (pas de nouveau calcul de mise en page)
        private readonly ScaleTransform _sTop = new ScaleTransform(1, 1), _sBottom = new ScaleTransform(1, 1),
                                        _sLeft = new ScaleTransform(1, 1), _sRight = new ScaleTransform(1, 1);
        private readonly ScaleTransform _bounce = new ScaleTransform(1, 1);
        private bool _beating;
        private bool _frozen;
        private readonly List<(DependencyObject target, DependencyProperty prop, double from, double to, double seconds)> _ambient
            = new List<(DependencyObject, DependencyProperty, double, double, double)>();

        private SolidColorBrush _accent = Ui.Solid(ArtworkService.DefaultColors[0]);

        // Emojis de la ligne en cours (trois au plus), chacun avec l'indice de son mot
        private sealed class EmojiSlot { public EmojiBurst El; public int Index; public bool Fired; }
        private readonly List<EmojiSlot> _emojis = new List<EmojiSlot>();
        private TextBlock _karaokeCurrent;
        private readonly Grid _minimalEmojis = new Grid { IsHitTestVisible = false };
        private List<TextBlock> _words = new List<TextBlock>();
        /// <summary>Boîte de chaque mot dans sa rangée (le mot, ou le mot + son emoji) : cachée tant qu'il n'est pas chanté.</summary>
        private List<FrameworkElement> _wordBoxes = new List<FrameworkElement>();
        private LyricsFrame _frame = new LyricsFrame(-2, "", "", 0);
        private bool _coverEnabled = true;

        public Scene(NowPlaying np, bool saver)
        {
            _np = np;
            _saver = saver;
            Background = Brushes.Black;
            ClipToBounds = true;

            // ── Fond ───────────────────────────────────────────────
            foreach (var img in new[] { _bgA, _bgB })
            {
                RenderOptions.SetBitmapScalingMode(img, BitmapScalingMode.HighQuality);
                _bgHost.Children.Add(img);
            }
            var scale = new ScaleTransform(1, 1);
            var move = new TranslateTransform();
            _bgHost.RenderTransformOrigin = new Point(0.5, 0.5);
            _bgHost.RenderTransform = new TransformGroup { Children = { scale, move } };
            Children.Add(_bgHost);
            // à part des autres : figé aussi quand un clip le recouvre (voir UpdateBackdrop)
            _bgMotion.Add((scale, ScaleTransform.ScaleXProperty, 1.0, 1.1, 17));
            _bgMotion.Add((scale, ScaleTransform.ScaleYProperty, 1.0, 1.1, 17));
            _bgMotion.Add((move, TranslateTransform.XProperty, -35, 35, 31));
            _bgMotion.Add((move, TranslateTransform.YProperty, 25, -25, 23));

            foreach (var (blob, x, y, dur) in new[] { (_blobA, -350.0, -150.0, 23.0), (_blobB, 380.0, 200.0, 29.0) })
            {
                var t = new TranslateTransform(x, y);
                blob.RenderTransform = t;
                blob.HorizontalAlignment = HorizontalAlignment.Center;
                blob.VerticalAlignment = VerticalAlignment.Center;
                Children.Add(blob);
                Ambient(t, TranslateTransform.XProperty, x, -x * 0.5, dur, true, true);
                Ambient(t, TranslateTransform.YProperty, y, -y, dur * 0.8, true, true);
            }

            BuildAurora();

            // ── Clip en fond (prioritaire sur l'artiste et la pochette 3D) ──
            _clip = new ClipLayer(np);
            Children.Add(_clip);

            var shade = new LinearGradientBrush { StartPoint = new Point(0.5, 0), EndPoint = new Point(0.5, 1) };
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(128, 0, 0, 0), 0));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(31, 0, 0, 0), 0.35));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(56, 0, 0, 0), 0.65));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(200, 0, 0, 0), 1));
            Children.Add(new Rectangle { Fill = shade, IsHitTestVisible = false });

            // ── Halo ───────────────────────────────────────────────
            foreach (var r in new[] { _gTop, _gBottom, _gLeft, _gRight }) _glow.Children.Add(r);
            _gTop.RenderTransformOrigin = new Point(0.5, 0); _gTop.RenderTransform = _sTop;
            _gBottom.RenderTransformOrigin = new Point(0.5, 1); _gBottom.RenderTransform = _sBottom;
            _gLeft.RenderTransformOrigin = new Point(0, 0.5); _gLeft.RenderTransform = _sLeft;
            _gRight.RenderTransformOrigin = new Point(1, 0.5); _gRight.RenderTransform = _sRight;
            Children.Add(_glow);
            Ambient(_glow, OpacityProperty, 0.55, 1.0, 2.8, true, true);

            // ── Horloge derrière l'artiste ─────────────────────────
            _depthDate = Ui.Text("", 15, FontWeights.SemiBold, Ui.White(0.8));
            _depthTime = Ui.Text("", 176, FontWeights.SemiBold, Ui.White(), Ui.Condensed);
            BuildDepthStage();

            // ── Horloge ────────────────────────────────────────────
            _date = Ui.Text("", 15, FontWeights.SemiBold, Ui.White(0.8));
            _date.HorizontalAlignment = HorizontalAlignment.Center;
            _time = Ui.Text("", 176, FontWeights.SemiBold, Ui.White(), Ui.Condensed);
            _time.HorizontalAlignment = HorizontalAlignment.Center;
            _time.Margin = new Thickness(0, -18, 0, 0);
            _clock = new StackPanel
            {
                VerticalAlignment = VerticalAlignment.Top,
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 56, 0, 0),
                Effect = Perf.Shadow(24, 3, 0.35),
                IsHitTestVisible = false,
            };
            _clock.Children.Add(_date);
            _clock.Children.Add(_time);
            Children.Add(_clock);

            // ── Paroles / titre ────────────────────────────────────
            _nextLine = Ui.Text("", 26, FontWeights.Bold, Ui.White(0.38), Ui.Condensed);
            _nextLine.HorizontalAlignment = HorizontalAlignment.Center;
            _nextLine.Margin = new Thickness(0, 26, 0, 0);
            var lyricsStack = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
            lyricsStack.Children.Add(_lyrics);
            lyricsStack.Children.Add(_nextLine);
            _lyricsBox.Child = lyricsStack;

            _title = Ui.Text("Mixtape", 80, FontWeights.Black, Ui.White(), Ui.Condensed);
            _title.HorizontalAlignment = HorizontalAlignment.Center;
            _title.TextAlignment = TextAlignment.Center;
            _title.TextWrapping = TextWrapping.Wrap;
            _artist = Ui.Text(L.T("Lance un morceau dans ton app de musique"), 26, FontWeights.SemiBold, Ui.White(0.75));
            _artist.HorizontalAlignment = HorizontalAlignment.Center;
            _subtitle = Ui.Text("", 14, FontWeights.Medium, Ui.White(0.45));
            _subtitle.HorizontalAlignment = HorizontalAlignment.Center;
            _subtitle.Margin = new Thickness(0, 8, 0, 0);
            _titleCard.Children.Add(_title);
            _titleCard.Children.Add(_artist);
            _titleCard.Children.Add(_subtitle);

            _center.Children.Add(_lyricsBox);
            _karaoke.RenderTransform = _karaokeShift;
            _center.Children.Add(new Viewbox { StretchDirection = StretchDirection.DownOnly, Child = _karaoke });
            _center.Children.Add(new Viewbox { StretchDirection = StretchDirection.DownOnly, Child = _wave });

            _typerText = new TextBlock
            {
                FontFamily = new FontFamily("Cascadia Mono, Consolas, Courier New"),
                FontSize = 56,
                FontWeight = FontWeights.Bold,
                TextWrapping = TextWrapping.Wrap,
                TextAlignment = TextAlignment.Center,
                MaxWidth = 1300,
            };
            _typerText.Inlines.Add(_typedDone);
            _typerText.Inlines.Add(_typedNow);
            _typerText.Inlines.Add(_typedCursor);
            _typerText.Inlines.Add(_typedRest);
            var typerGrid = new Grid();
            typerGrid.Children.Add(_typerText);
            typerGrid.Children.Add(_typerEmojis);
            _typer = new Border
            {
                Child = typerGrid,
                CornerRadius = new CornerRadius(14),
                Background = Ui.Black(0.28),
                Padding = new Thickness(28, 14, 28, 16),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
            };
            _center.Children.Add(new Viewbox { StretchDirection = StretchDirection.DownOnly, Child = _typer });

            _rap.RenderTransformOrigin = new Point(0.5, 0.5);
            _rap.RenderTransform = _rapTilt;
            _rap.Effect = Perf.Shadow(2, 6, 0.7, 290);   // ombre dure décalée, façon sous-titre de clip
            _center.Children.Add(new Viewbox { StretchDirection = StretchDirection.DownOnly, Child = _rap });
            _center.Children.Add(_titleCard);
            _center.Effect = Perf.Shadow(12, 3, 0.45);
            _center.IsHitTestVisible = false;
            Children.Add(_center);

            // ── Style « Discret » : une ligne en bas ───────────────
            _minimalText = Ui.Text("", 34, FontWeights.Bold, Ui.White(), Ui.Condensed);
            _minimalText.TextTrimming = TextTrimming.CharacterEllipsis;
            var minimalGrid = new Grid();
            minimalGrid.Children.Add(_minimalText);
            minimalGrid.Children.Add(_minimalEmojis);
            _minimal = new Border
            {
                Child = minimalGrid,
                CornerRadius = new CornerRadius(30),
                Background = Ui.Black(0.35),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(26, 10, 26, 12),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Bottom,
                Margin = new Thickness(160, 0, 160, saver ? 150 : 60),
                Visibility = Visibility.Collapsed,
                IsHitTestVisible = false,
                Effect = Perf.Shadow(12, 3, 0.4),
            };
            Children.Add(_minimal);

            // ── Transition entre morceaux : le titre en grand ──────
            var label = Ui.Text(L.T("EN COURS"), 13, FontWeights.Bold);
            label.HorizontalAlignment = HorizontalAlignment.Center;
            _introTitle = Ui.Text("", 96, FontWeights.Black, Ui.White(), Ui.Condensed);
            _introTitle.HorizontalAlignment = HorizontalAlignment.Center;
            _introTitle.TextAlignment = TextAlignment.Center;
            _introTitle.TextWrapping = TextWrapping.Wrap;
            _introArtist = Ui.Text("", 30, FontWeights.SemiBold, Ui.White(0.8));
            _introArtist.HorizontalAlignment = HorizontalAlignment.Center;
            _intro.Children.Add(label);
            _intro.Children.Add(_introTitle);
            _intro.Children.Add(_introArtist);
            _intro.RenderTransformOrigin = new Point(0.5, 0.5);
            _intro.RenderTransform = _introScale;
            _intro.Effect = Perf.Shadow(18, 3, 0.5);
            _intro.Margin = new Thickness(120, 260, 120, 140);
            Children.Add(_intro);
            _introTimer.Tick += (s2, e2) => { _introTimer.Stop(); HideIntro(); };

            // ── Pochette 3D ────────────────────────────────────────
            _cover = new Border
            {
                Width = 410,
                Height = 410,
                CornerRadius = new CornerRadius(18),
                BorderBrush = Ui.White(0.18),
                BorderThickness = new Thickness(1),
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 120, 140, 0),
                Effect = Perf.Shadow(46, 18, 0.55, 270),
                // L'ombre est dessinée une fois puis réutilisée : le rebond ne la recalcule pas
                CacheMode = new BitmapCache { RenderAtScale = 1.25, SnapsToDevicePixels = false },
                Opacity = 0,
                IsHitTestVisible = false,
                RenderTransformOrigin = new Point(0.5, 0.5),
            };
            var skew = new SkewTransform();
            var squash = new ScaleTransform(1, 1);
            var floatY = new TranslateTransform();
            _cover.RenderTransform = new TransformGroup { Children = { squash, skew, _bounce, floatY } };
            Children.Add(_cover);
            Ambient(skew, SkewTransform.AngleYProperty, -4, 4, 7, true, true);
            Ambient(squash, ScaleTransform.ScaleXProperty, 0.93, 1.0, 9, true, true);
            Ambient(floatY, TranslateTransform.YProperty, -8, 8, 4.5, true, true);

            // ── Badge titre (économiseur) ──────────────────────────
            _badgeTitle = Ui.Text("", 20, FontWeights.Bold);
            _badgeArtist = Ui.Text("", 15, FontWeights.Medium, Ui.White(0.7));
            var badgeText = new StackPanel();
            badgeText.Children.Add(_badgeTitle);
            badgeText.Children.Add(_badgeArtist);
            _badge = new Border
            {
                Child = badgeText,
                CornerRadius = new CornerRadius(30),
                Background = Ui.Black(0.45),
                Padding = new Thickness(24, 12, 24, 12),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Bottom,
                Margin = new Thickness(0, 0, 0, 70),
                Visibility = saver ? Visibility.Visible : Visibility.Collapsed,
                IsHitTestVisible = false,
            };
            Children.Add(_badge);

            SetColors(Themes.Current(null));
            ApplyLayout();
            UpdateAurora();
            UpdateBackdrop();

            _np.TrackChanged += OnTrack;
            _np.ArtworkChanged += OnArtwork;
            _np.DepthChanged += UpdateDepth;
            _clip.ActiveChanged += UpdateDepth;
            _clip.ActiveChanged += UpdateColors;
            _clip.ActiveChanged += UpdateAurora;
            _clip.ActiveChanged += UpdateBackdrop;
            _clip.ColorsChanged += UpdateColors;
            _np.LyricsChanged += OnLyrics;
            SizeChanged += (s, e) => { LayoutDepth(); ApplyLayout(); };
            _lyricsTimer.Tick += (s, e) => UpdateLyrics();
            _clockTimer.Tick += (s, e) => { UpdateClock(); UpdateAurora(); };   // la batterie a pu baisser, être branchée ou débranchée
            UpdateClock();
            OnTrack();
            OnArtwork();
            OnLyrics();
            _lyricsTimer.Start();
            _clockTimer.Start();
            _beatTimer.Tick += (s, e) => BeatTick();
            _beatTimer.Start();
        }

        /// <summary>Halo et pochette 3D au rythme (tempo Deezer). En pause : tout se calme.</summary>
        private void BeatTick()
        {
            var glowShown = Settings.Current.EdgeGlow ? Visibility.Visible : Visibility.Collapsed;
            if (_glow.Visibility != glowShown) _glow.Visibility = glowShown;
            bool active = Settings.Current.BeatEnabled && _np.Bpm > 0 && _np.Media.IsPlaying;
            if (active)
            {
                if (!_beating)
                {
                    _beating = true;
                    _glow.BeginAnimation(OpacityProperty, null);   // arrête la « respiration »
                }
                double v = TempoService.Level(_np.Position, _np.Bpm, _np.BeatOffset);
                _glow.Opacity = 0.45 + 0.55 * v;
                double k = 0.85 + 0.4 * v;
                _sTop.ScaleY = _sBottom.ScaleY = k;
                _sLeft.ScaleX = _sRight.ScaleX = k;
                _bounce.ScaleX = _bounce.ScaleY = 1 + 0.04 * v;
            }
            else if (_beating)
            {
                _beating = false;
                _sTop.ScaleY = _sBottom.ScaleY = _sLeft.ScaleX = _sRight.ScaleX = 1;
                _bounce.ScaleX = _bounce.ScaleY = 1;
                Ui.Animate(_glow, OpacityProperty, 0.55, 1.0, 2.8, true, true);
            }
        }

        /// <summary>Animation d'ambiance en boucle, qu'on peut figer en mode économie.</summary>
        private void Ambient(DependencyObject target, DependencyProperty prop, double from, double to,
                             double seconds, bool forever, bool autoReverse)
        {
            _ambient.Add((target, prop, from, to, seconds));
            // Sans carte graphique, redessiner tout l'écran en continu occupe le processeur : décor fixe
            if (!Perf.Software) Ui.Animate(target, prop, from, to, seconds, true, true);
        }

        /// <summary>
        /// Mode économie : fige toutes les animations et les minuteries quand personne ne regarde
        /// (bureau caché, jeu ou film en plein écran, Spotify en pause depuis 5 min).
        /// </summary>
        public void SetFrozen(bool frozen)
        {
            if (frozen == _frozen) return;
            _frozen = frozen;
            _clip.SetFrozen(frozen);
            UpdateAurora();
            UpdateBackdrop();
            if (frozen)
            {
                _lyricsTimer.Stop();
                _beatTimer.Stop();
                foreach (var w in _waveMotion) w.Move.BeginAnimation(TranslateTransform.YProperty, null);
                foreach (var a in _ambient)
                {
                    if (a.target is UIElement ui) ui.BeginAnimation(a.prop, null);
                    else if (a.target is System.Windows.Media.Animation.Animatable an) an.BeginAnimation(a.prop, null);
                }
            }
            else
            {
                if (!Perf.Software) foreach (var a in _ambient) Ui.Animate(a.target, a.prop, a.from, a.to, a.seconds, true, true);
                foreach (var w in _waveMotion) w.Move.BeginAnimation(TranslateTransform.YProperty, w.Anim);
                _beating = false;
                _lyricsTimer.Start();
                _beatTimer.Start();
            }
        }

        /// <summary>false pour l'aperçu des réglages : la vidéo ne tourne que sur le bureau.</summary>
        public bool ClipAllowed
        {
            get => _clip.Allowed;
            set { _clip.Allowed = value; _clip.Refresh(); }
        }

        public bool CoverEnabled
        {
            get => _coverEnabled;
            set { _coverEnabled = value; OnArtwork(); }
        }

        public void Detach()
        {
            _np.TrackChanged -= OnTrack;
            _np.ArtworkChanged -= OnArtwork;
            _np.DepthChanged -= UpdateDepth;
            _clip.ActiveChanged -= UpdateDepth;
            _clip.ActiveChanged -= UpdateColors;
            _clip.ActiveChanged -= UpdateAurora;
            _clip.ActiveChanged -= UpdateBackdrop;
            _clip.ColorsChanged -= UpdateColors;
            _np.LyricsChanged -= OnLyrics;
            _clip.Detach();
            _lyricsTimer.Stop();
            _clockTimer.Stop();
            _beatTimer.Stop();
            _introTimer.Stop();
            MoveAurora(false);
            Move(_bgMotion, false);
        }

        // La pochette 3D laisse la place au clip et à la scène « horloge derrière l'artiste »
        private bool CoverVisible => _coverEnabled && _np.Art?.Sharp != null && !_depthOn && !_clip.Active;

        private void ApplyLayout()
        {
            if (_depthOn)
            {
                // Paroles à gauche, l'artiste et l'horloge occupent la moitié droite
                double w = ActualWidth > 0 ? ActualWidth : (double.IsNaN(Width) ? 1512 : Width);
                _center.Margin = new Thickness(100, 120, w * DepthLayout.StageWidth, _saver ? 170 : 140);
                return;
            }
            // pochette rapprochée des paroles : les deux forment un seul ensemble
            double right = CoverVisible ? 610 : 100;
            _center.Margin = new Thickness(100, 270, right, _saver ? 170 : 140);
        }

        // ── Horloge derrière l'artiste ─────────────────────────────

        /// <summary>
        /// Couches, du fond vers l'avant (comme DepthStage sur Mac) :
        /// 1. la pochette floue, alignée sur la nette, bords largement fondus (assombrie si elle est claire) ;
        /// 2. la pochette nette, seulement dans le halo autour de l'artiste ;
        /// 3. un voile sombre derrière l'horloge si la pochette est claire à cet endroit ;
        /// 4. l'horloge ;
        /// 5. l'artiste détouré, avec son ombre, qui passe devant l'horloge ;
        /// 6. côté paroles et bas de l'écran assombris.
        /// Rien n'est recalculé à chaque image : masques et ombre sont de petites images pré-calculées,
        /// et chaque couche est gardée en cache sur la carte graphique (la « respiration » ne fait que l'agrandir).
        /// </summary>
        private void BuildDepthStage()
        {
            foreach (var img in new[] { _depthBlurredImage, _depthSharp, _depthCutout })
                RenderOptions.SetBitmapScalingMode(img, BitmapScalingMode.HighQuality);
            RenderOptions.SetBitmapScalingMode(_depthShadow, BitmapScalingMode.Linear);

            _depthBlurred.Children.Add(_depthBlurredImage);
            _depthBlurred.Children.Add(_depthDim);
            _depthBlurred.Opacity = 0.95;
            foreach (var el in new FrameworkElement[] { _depthBlurred, _depthSharp, _depthShadow, _depthCutout })
                el.CacheMode = new BitmapCache { RenderAtScale = 1, SnapsToDevicePixels = false };
            _depthBack.Children.Add(_depthBlurred);
            _depthBack.Children.Add(_depthSharp);
            _depthFront.Children.Add(_depthShadow);
            _depthFront.Children.Add(_depthCutout);
            // la pochette et l'artiste « respirent » ensemble, ancrés sous la tête (centre réglé dans LayoutDepth)
            _depthBack.RenderTransform = _breathe;
            _depthFront.RenderTransform = _breathe;

            // voile flou derrière l'horloge (son opacité suit la luminosité de la pochette)
            var veil = new RadialGradientBrush();
            veil.GradientStops.Add(new GradientStop(Color.FromArgb(255, 0, 0, 0), 0));
            veil.GradientStops.Add(new GradientStop(Color.FromArgb(255, 0, 0, 0), 0.45));
            veil.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0, 0, 0), 1));
            veil.Freeze();
            _depthVeil.Fill = veil;

            _depthDate.HorizontalAlignment = HorizontalAlignment.Center;
            _depthTime.HorizontalAlignment = HorizontalAlignment.Center;
            _depthDate.TextTrimming = TextTrimming.None;
            _depthTime.TextTrimming = TextTrimming.None;
            _depthClock.Children.Add(_depthDate);
            _depthClock.Children.Add(_depthTime);
            _depthClock.Effect = Perf.Shadow(16, 4, 0.3, 270);
            _depthClock.SizeChanged += (s, e) => PlaceDepthClock();
            _depthClockHost.Children.Add(_depthVeil);
            _depthClockHost.Children.Add(_depthClock);

            var bottomVeil = new LinearGradientBrush { StartPoint = new Point(0.5, 0.7), EndPoint = new Point(0.5, 1) };
            bottomVeil.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0, 0, 0), 0));
            bottomVeil.GradientStops.Add(new GradientStop(Color.FromArgb(115, 0, 0, 0), 1));
            bottomVeil.Freeze();

            _depth.Children.Add(_depthBack);
            _depth.Children.Add(_depthClockHost);
            _depth.Children.Add(_depthFront);
            _depth.Children.Add(_depthSide);
            _depth.Children.Add(new Rectangle { Fill = bottomVeil });
            Children.Add(_depth);

            if (!Perf.Light)
            {
                Ambient(_breathe, ScaleTransform.ScaleXProperty, 1.0, 1.02, 9, true, true);
                Ambient(_breathe, ScaleTransform.ScaleYProperty, 1.0, 1.02, 9, true, true);
            }
        }

        private static bool DepthAllowed => Settings.Current.DepthEnabled && !Perf.Light;

        /// <summary>Le réglage « Horloge derrière l'artiste » a changé.</summary>
        public void RefreshDepth()
        {
            _np.EnsureDepth();
            UpdateDepth();
        }

        /// <summary>Choisit l'analyse à montrer et passe en douceur d'un mode à l'autre.</summary>
        private void UpdateDepth()
        {
            var art = _np.Art;
            DepthArt d = null;
            if (DepthAllowed && art?.Sharp != null)
            {
                if (art.Depth != null) d = art.Depth;
                // pochette HD en cours d'analyse : on garde celle du même morceau en attendant
                else if (!art.DepthDone && _shownDepth != null && art.TrackId != null && art.TrackId == _shownDepthTrack)
                    d = _shownDepth;
            }

            bool mono = Themes.Mono;
            if (d != null && (d != _shownDepth || mono != _shownMono || _depthSharp.Source == null
                              || !ReferenceEquals(_depthSharpFrom, art.Sharp)))
            {
                _depthSharpFrom = art.Sharp;
                _depthBlurredImage.Source = mono ? Gray(art.Blurred) : art.Blurred;
                _depthSharp.Source = mono ? Gray(art.Sharp) : art.Sharp;
                _depthCutout.Source = mono ? d.GrayCutout : d.Cutout;
                _depthShadow.Source = d.Shadow;
                _shownMono = mono;
                _shownDepthTrack = art.TrackId;
            }
            _shownDepth = d;
            LayoutDepth();

            // un clip à l'écran est prioritaire : l'artiste s'efface, et revient quand il se termine
            bool on = d != null && !_clip.Active;
            if (on != _depthOn)
            {
                _depthOn = on;
                if (on) _depth.Visibility = Visibility.Visible;
                var fade = new DoubleAnimation(on ? 1 : 0, TimeSpan.FromSeconds(0.6)) { EasingFunction = new QuadraticEase() };
                // cachée pour de bon : ses grandes images en cache ne sont plus dessinées sous un clip
                fade.Completed += (s, e) => { if (!_depthOn) _depth.Visibility = Visibility.Collapsed; };
                _depth.BeginAnimation(OpacityProperty, fade);
                Ui.FadeTo(_clock, on ? 0 : 1, 0.6);
            }
            Ui.FadeTo(_cover, CoverVisible ? 1 : 0, 0.6);
            ApplyLayout();
        }

        private BitmapSource _depthSharpFrom;

        /// <summary>Place les couches selon DepthLayout (quand la taille ou la pochette change).</summary>
        private void LayoutDepth()
        {
            double W = ActualWidth, H = ActualHeight;
            var d = _shownDepth;
            if (d == null || W <= 0 || H <= 0) return;
            var l = DepthLayout.Compute(W, H, d, left: false);
            _depthLayout = l;
            double S = l.Size;

            foreach (var el in new FrameworkElement[] { _depthBlurred, _depthSharp, _depthCutout, _depthShadow })
            {
                el.Width = S;
                el.Height = S;
                Canvas.SetLeft(el, l.X);
                Canvas.SetTop(el, l.Y);
            }
            Canvas.SetTop(_depthShadow, l.Y + l.Clock * 0.04);   // ombre portée vers le bas
            _depthDim.Opacity = l.Dim;
            // pochette claire : sans ça, son fond blanc fait une auréole autour du sujet
            _depthSharp.Opacity = 1 - 0.75 * Math.Max(0, Math.Min(1, (d.MeanLum - 0.35) / 0.35));

            // masques : refaits seulement si les fondus changent
            if (_softMaskEdges == null || !_softMaskEdges.Value.Same(l.SoftEdges))
            {
                _softMaskEdges = l.SoftEdges;
                _depthBlurred.OpacityMask = MaskBrush(EdgeMask(l.SoftEdges, 128, null), 128);
            }
            if (_cutMaskEdges == null || !_cutMaskEdges.Value.Same(l.CutEdges) || _sharpMaskFor != d)
            {
                _cutMaskEdges = l.CutEdges;
                _sharpMaskFor = d;
                var cut = MaskBrush(EdgeMask(l.CutEdges, 128, null), 128);
                _depthCutout.OpacityMask = cut;
                _depthShadow.OpacityMask = cut;
                _depthSharp.OpacityMask = MaskBrush(EdgeMask(l.CutEdges, DepthArt.HaloSize, d.Halo), DepthArt.HaloSize);
            }

            // respiration ancrée sous la tête
            _breathe.CenterX = l.X + l.FocusX * S;
            _breathe.CenterY = H;

            // voile derrière l'horloge
            _depthVeil.Width = l.ClockWidth * 1.5 + l.Clock * 0.6;
            _depthVeil.Height = l.Clock * 1.4 + l.Clock * 0.6;
            Canvas.SetLeft(_depthVeil, l.ClockX - _depthVeil.Width / 2);
            Canvas.SetTop(_depthVeil, l.ClockTop + l.Clock * 0.6 - _depthVeil.Height / 2);
            _depthVeil.Opacity = l.Veil;

            // côté paroles assombri (plus fort sur une pochette claire)
            var side = new LinearGradientBrush { StartPoint = new Point(0.58, 0.5), EndPoint = new Point(0, 0.5) };
            side.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0, 0, 0), 0));
            side.GradientStops.Add(new GradientStop(Color.FromArgb((byte)(255 * l.Shade), 0, 0, 0), 1));
            side.Freeze();
            _depthSide.Fill = side;

            _depthDate.FontSize = Math.Max(9, l.Clock * 0.09);
            _depthTime.FontSize = l.Clock;
            _depthTime.Margin = new Thickness(0, -l.Clock * 0.1, 0, 0);
            PlaceDepthClock();
        }

        /// <summary>Centre l'horloge sur le point calculé (sa largeur change avec l'heure).</summary>
        private void PlaceDepthClock()
        {
            if (_shownDepth == null) return;
            _depthClock.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            var size = _depthClock.DesiredSize;
            var l = _depthLayout;
            Canvas.SetLeft(_depthClock, l.ClockX - size.Width / 2);
            Canvas.SetTop(_depthClock, l.ClockTop + l.Clock * 0.62 - size.Height / 2);
        }

        /// <summary>
        /// Petit masque n × n : fondus des bords demandés (comme edgeMask côté Mac),
        /// multipliés par le halo de l'artiste si on le donne.
        /// </summary>
        private static byte[] EdgeMask(DepthLayout.Edges e, int n, float[] halo)
        {
            double Ramp(double u, double a, double b)
            {
                double v = 1;
                if (a > 0 && u < a) v = Math.Min(v, u / a);
                if (b > 0 && u > 1 - b) v = Math.Min(v, (1 - u) / b);
                return Math.Max(0, v);
            }
            var px = new byte[n * n * 4];
            for (int y = 0; y < n; y++)
            {
                double vy = Ramp((y + 0.5) / n, e.Top, e.Bottom);
                for (int x = 0; x < n; x++)
                {
                    double a = vy * Ramp((x + 0.5) / n, e.Left, e.Right);
                    if (halo != null) a *= halo[y * n + x];
                    px[(y * n + x) * 4 + 3] = (byte)Math.Round(255 * Math.Max(0, Math.Min(1, a)));
                }
            }
            return px;
        }

        private static Brush MaskBrush(byte[] px, int n)
        {
            var bmp = BitmapSource.Create(n, n, 96, 96, PixelFormats.Pbgra32, null, px, n * 4);
            bmp.Freeze();
            var brush = new ImageBrush(bmp) { Stretch = Stretch.Fill };
            brush.Freeze();
            return brush;
        }

        // ── Mises à jour ───────────────────────────────────────────

        private void UpdateClock()
        {
            var now = DateTime.Now;
            var time = now.ToString("H:mm");
            if (_time.Text != time) _time.Text = time;
            if (_depthTime.Text != time) _depthTime.Text = time;
            var date = string.Join("\u2009", now.ToString("dddd d MMMM", L.Culture).ToUpper(L.Culture).ToCharArray());
            if (_date.Text != date) _date.Text = date;
            if (_depthDate.Text != date) _depthDate.Text = date;
        }

        private void OnTrack()
        {
            var t = _np.Media.Track;
            if (t != null && _lastTrackId != null && t.Id != _lastTrackId) ShowIntro(t);
            if (t != null) _lastTrackId = t.Id;
            _title.Text = t?.Title ?? "Mixtape";
            _artist.Text = t?.Artist ?? L.T("Lance un morceau dans ton app de musique");
            _badgeTitle.Text = t?.Title ?? "";
            _badgeArtist.Text = t?.Artist ?? "";
            _badge.Visibility = _saver && t != null ? Visibility.Visible : Visibility.Collapsed;
        }

        private void ShowIntro(TrackInfo t)
        {
            _introTitle.Text = t.Title;
            _introArtist.Text = t.Artist;
            _introVisible = true;
            var ease = new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.3 };
            _introScale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(0.85, 1, TimeSpan.FromSeconds(0.6)) { EasingFunction = ease });
            _introScale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(0.85, 1, TimeSpan.FromSeconds(0.6)) { EasingFunction = ease });
            Ui.FadeTo(_intro, 1, 0.5);
            Ui.FadeTo(_center, 0, 0.3);
            Ui.FadeTo(_minimal, 0, 0.3);
            _introTimer.Stop();
            _introTimer.Start();
        }

        private void HideIntro()
        {
            _introVisible = false;
            _introScale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(1, 1.08, TimeSpan.FromSeconds(0.6)));
            _introScale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(1, 1.08, TimeSpan.FromSeconds(0.6)));
            Ui.FadeTo(_intro, 0, 0.6);
            Ui.FadeTo(_center, 1, 0.6);
            Ui.FadeTo(_minimal, 1, 0.6);
        }

        /// <summary>Style des paroles : giant (mots géants), karaoke, minimal (discret), wave (vague), typewriter (machine à écrire) ou rap (clip de rap).</summary>
        public void RefreshStyle()
        {
            _frame = new LyricsFrame(-2, "", "", 0);
            OnLyrics();
        }

        private static string StyleKey => Settings.Current.LyricsStyle ?? "giant";

        private void OnArtwork()
        {
            var art = _np.Art;
            if (art != null)
            {
                var target = _useA ? _bgB : _bgA;
                var old = _useA ? _bgA : _bgB;
                target.Source = Themes.Mono ? Gray(art.Blurred) : art.Blurred;
                var punch = new ScaleTransform(1.12, 1.12);
                target.RenderTransformOrigin = new Point(0.5, 0.5);
                target.RenderTransform = punch;
                var ease = new QuadraticEase { EasingMode = EasingMode.EaseOut };
                punch.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(1.12, 1, TimeSpan.FromSeconds(1.6)) { EasingFunction = ease });
                punch.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(1.12, 1, TimeSpan.FromSeconds(1.6)) { EasingFunction = ease });
                Ui.FadeTo(target, 1, 1.0);
                Ui.FadeTo(old, 0, 1.0);
                _useA = !_useA;

                RenderOptions.SetBitmapScalingMode(_cover, BitmapScalingMode.HighQuality);   // réduction nette de la pochette HD
                if (art.Sharp != null)
                    _cover.Background = new ImageBrush(Themes.Mono ? Gray(art.Sharp) : art.Sharp) { Stretch = Stretch.UniformToFill };
            }
            else
            {
                Ui.FadeTo(_bgA, 0, 1.0);
                Ui.FadeTo(_bgB, 0, 1.0);
            }
            UpdateColors();
            UpdateDepth();   // s'occupe aussi de la pochette 3D et de la mise en page
        }

        /// <summary>Le thème de couleur a changé dans les réglages.</summary>
        public void RefreshTheme() => OnArtwork();

        /// <summary>Thème noir et blanc : la pochette en niveaux de gris.</summary>
        internal static BitmapSource Gray(BitmapSource src)
        {
            if (src == null) return null;
            try
            {
                var g = new FormatConvertedBitmap(src, PixelFormats.Gray8, null, 0);
                g.Freeze();
                return g;
            }
            catch { return src; }
        }

        /// <summary>Thème « Pochette » : couleurs du clip quand il est à l'écran, sinon celles de la pochette.</summary>
        private void UpdateColors()
        {
            var clip = _clip.Active ? _clip.ClipColors : null;
            SetColors(Themes.Current(clip ?? _np.Art?.Colors));
        }

        private (Color, Color)? _colors;
        /// <summary>Ligne redessinée pour une nouvelle couleur : ses emojis déjà sortis ne doivent pas rejaillir.</summary>
        private int _redrawnLine = -1;

        private void SetColors(Color[] colors)
        {
            var a = colors[0];
            var b = colors.Length > 1 ? colors[1] : colors[0];
            if (_colors == (a, b)) return;   // rien à refaire : la ligne chantée ne clignote pas
            _colors = (a, b);
            if (_frame.Index >= 0) _redrawnLine = _frame.Index;
            _accent = Ui.Solid(a);
            if (_intro.Children.Count > 0 && _intro.Children[0] is TextBlock lbl) lbl.Foreground = _accent;
            if (_minimal != null) _minimal.BorderBrush = Ui.Solid(a, 0.5);

            _blobA.Fill = Radial(a, 0.4);
            _blobB.Fill = Radial(b, 0.3);
            ColorAurora(a, b);
            _gTop.Fill = Edge(a, new Point(0.5, 0), new Point(0.5, 1));
            _gBottom.Fill = Edge(a, new Point(0.5, 1), new Point(0.5, 0));
            _gLeft.Fill = Edge(b, new Point(0, 0.5), new Point(1, 0.5));
            _gRight.Fill = Edge(b, new Point(1, 0.5), new Point(0, 0.5));
            _frame = new LyricsFrame(-2, "", "", 0);   // force le redessin avec la nouvelle couleur
        }

        // ── Fond animé ─────────────────────────────────────────────

        /// <summary>Cinq nappes allongées. Seuls les déplacements, rotations et tailles sont animés : la carte graphique fait tout.</summary>
        private void BuildAurora()
        {
            if (Perf.Light) return;
            // léger voile : les couleurs ressortent et les paroles restent lisibles
            _aurora.Children.Add(new Rectangle { Fill = Ui.Black(0.2) });
            void Motion(Animatable t, DependencyProperty p, double from, double to, double seconds) => _auroraMotion.Add((t, p, from, to, seconds));
            foreach (var (w, h, x, y, a0, a1, s) in new[]
            {
                (1700.0, 900.0, -620.0, -330.0, -25.0, 35.0, 13.0),
                (1500.0, 850.0, 640.0, 300.0, 40.0, -30.0, 16.0),
                (1300.0, 760.0, 520.0, -360.0, -50.0, 20.0, 19.0),
                (1400.0, 700.0, -560.0, 360.0, 15.0, -45.0, 11.0),
                (1000.0, 900.0, 60.0, -40.0, 0.0, 90.0, 23.0),
            })
            {
                var scale = new ScaleTransform(1, 1);
                var turn = new RotateTransform(a0);
                var move = new TranslateTransform(x, y);
                var sheet = new Ellipse
                {
                    Width = w, Height = h,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center,
                    Margin = new Thickness(-w, -h, -w, -h),   // plus grande que l'écran sans être coupée
                    RenderTransformOrigin = new Point(0.5, 0.5),
                    RenderTransform = new TransformGroup { Children = { scale, turn, move } },
                    // dégradé très doux : une petite image suffit
                    CacheMode = new BitmapCache { RenderAtScale = 0.25 },
                };
                _sheets.Add(sheet);
                _aurora.Children.Add(sheet);
                Motion(move, TranslateTransform.XProperty, x, -x * 0.65, s);
                Motion(move, TranslateTransform.YProperty, y, -y * 0.8, s * 0.73);
                Motion(turn, RotateTransform.AngleProperty, a0, a1, s * 1.2);
                Motion(scale, ScaleTransform.ScaleXProperty, 0.85, 1.25, s * 0.6);
                Motion(scale, ScaleTransform.ScaleYProperty, 1.2, 0.8, s * 0.87);
            }
            Children.Add(_aurora);
        }

        private void ColorAurora(Color a, Color b)
        {
            if (_sheets.Count == 0) return;
            // pochette grise (ou thème noir et blanc) : argent, plus discret
            int Spread(Color c) => Math.Max(c.R, Math.Max(c.G, c.B)) - Math.Min(c.R, Math.Min(c.G, c.B));
            bool gray = Spread(a) < 24 && Spread(b) < 24;
            double k = gray ? 0.45 : 1;
            var mix = Blend(a, b, 0.5);
            _sheets[0].Fill = Radial(Blend(a, Colors.Black, 0.12), 0.62 * k);
            _sheets[1].Fill = Radial(Blend(b, Colors.Black, 0.12), 0.58 * k);
            _sheets[2].Fill = Radial(Blend(mix, Colors.Black, 0.2), 0.5 * k);
            _sheets[3].Fill = Radial(Blend(a, Colors.Black, 0.4), 0.6 * k);
            _sheets[4].Fill = Radial(Blend(b, Colors.Black, 0.45), 0.5 * k);
        }

        private static Color Blend(Color a, Color b, double t) => Color.FromRgb(
            (byte)(a.R + (b.R - a.R) * t), (byte)(a.G + (b.G - a.G) * t), (byte)(a.B + (b.B - a.B) * t));

        /// <summary>
        /// Montre l'aurore quand aucun clip n'est à l'écran, et la fige dès que personne n'en profite :
        /// clip, bureau caché, batterie basse avec le mode économie. Réglage coupé : les deux halos calmes d'avant.
        /// </summary>
        public void UpdateAurora()
        {
            bool enabled = Settings.Current.AnimatedBackground && _sheets.Count > 0;
            var halos = enabled ? Visibility.Collapsed : Visibility.Visible;
            if (_blobA.Visibility != halos) _blobA.Visibility = _blobB.Visibility = halos;
            var shown = enabled ? Visibility.Visible : Visibility.Collapsed;
            if (_aurora.Visibility != shown) _aurora.Visibility = shown;
            bool on = enabled && !_clip.Active;
            MoveAurora(on && !_frozen && !ClipLayer.PowerSaving);
            if (on == _auroraOn) return;
            _auroraOn = on;
            Ui.FadeTo(_aurora, on ? 1 : 0, 1.0);
        }

        private void MoveAurora(bool moving)
        {
            if (moving == _auroraMoving) return;
            _auroraMoving = moving;
            Move(_auroraMotion, moving);
        }

        /// <summary>Le fond flou bouge doucement, sauf caché par un clip ou en mode économie : rien à redessiner dessous.</summary>
        private void UpdateBackdrop()
        {
            bool moving = !_clip.Active && !_frozen && !Perf.Software;
            if (moving == _bgMoving) return;
            _bgMoving = moving;
            Move(_bgMotion, moving);
        }

        private static void Move(List<(Animatable Target, DependencyProperty Prop, double From, double To, double Seconds)> motion, bool moving)
        {
            foreach (var m in motion)
            {
                if (moving) { Ui.Animate(m.Target, m.Prop, m.From, m.To, m.Seconds, true, true); continue; }
                // s'arrête là où elle est, sans saut
                var here = m.Target.GetValue(m.Prop);
                m.Target.BeginAnimation(m.Prop, null);
                m.Target.SetValue(m.Prop, here);
            }
        }

        private static Brush Radial(Color c, double alpha)
        {
            var r = new RadialGradientBrush();
            r.GradientStops.Add(new GradientStop(Color.FromArgb((byte)(alpha * 255), c.R, c.G, c.B), 0));
            r.GradientStops.Add(new GradientStop(Color.FromArgb(0, c.R, c.G, c.B), 1));
            r.Freeze();
            return r;
        }

        private static Brush Edge(Color c, Point start, Point end)
        {
            var g = new LinearGradientBrush { StartPoint = start, EndPoint = end };
            g.GradientStops.Add(new GradientStop(Color.FromArgb(217, c.R, c.G, c.B), 0));
            g.GradientStops.Add(new GradientStop(Color.FromArgb(90, c.R, c.G, c.B), 0.18));
            g.GradientStops.Add(new GradientStop(Color.FromArgb(0, c.R, c.G, c.B), 1));
            g.Freeze();
            return g;
        }

        private void OnLyrics()
        {
            var r = _np.Lyrics;
            bool synced = r != null && r.Kind == LyricsKind.Synced && r.Lines.Count > 0;
            var style = _saver && StyleKey == "minimal" ? "karaoke" : StyleKey;
            _lyricsBox.Visibility = synced && style == "giant" ? Visibility.Visible : Visibility.Collapsed;
            _karaoke.Visibility = synced && style == "karaoke" ? Visibility.Visible : Visibility.Collapsed;
            _wave.Visibility = synced && style == "wave" ? Visibility.Visible : Visibility.Collapsed;
            _typer.Visibility = synced && style == "typewriter" ? Visibility.Visible : Visibility.Collapsed;
            _rap.Visibility = synced && style == "rap" ? Visibility.Visible : Visibility.Collapsed;
            if (style != "wave") StopWave();
            _minimal.Visibility = synced && style == "minimal" ? Visibility.Visible : Visibility.Collapsed;
            _titleCard.Visibility = synced && style != "minimal" ? Visibility.Collapsed : Visibility.Visible;
            _subtitle.Text = r?.Kind switch
            {
                LyricsKind.Loading => L.T("Recherche des paroles…"),
                LyricsKind.Instrumental => "♪ " + L.T("Instrumental"),
                LyricsKind.PlainOnly => L.T("Paroles non synchronisées pour ce titre"),
                _ => "",
            };
            _frame = new LyricsFrame(-2, "", "", 0);
            UpdateLyrics();
        }

        /// <summary>Appelé 12 fois par seconde, mais ne redessine que si un mot change.</summary>
        private void UpdateLyrics()
        {
            var r = _np.Lyrics;
            if (r == null || r.Kind != LyricsKind.Synced || r.Lines.Count == 0) return;
            double position = _np.LyricsPosition;
            var frame = LyricsFrame.Make(r.Lines, position);
            var style = _saver && StyleKey == "minimal" ? "karaoke" : StyleKey;
            // la machine à écrire avance lettre par lettre, entre deux mots : elle trie elle-même
            if (style == "typewriter") { UpdateTypewriter(r.Lines, frame, position); return; }
            if (frame.Equals(_frame)) return;

            bool newLine = frame.Index != _frame.Index;
            _frame = frame;

            if (style == "karaoke") { UpdateKaraoke(r.Lines, frame, newLine); return; }
            if (style == "minimal") { UpdateMinimal(frame, newLine); return; }
            if (style == "wave") { UpdateWave(frame, newLine); return; }
            if (style == "rap") { UpdateRap(frame, newLine); return; }

            if (newLine) BuildLine(frame);

            int lit = frame.Index < 0 ? _words.Count : frame.Lit;
            if (frame.Index >= 0) FireEmojis(lit);
            for (int i = 0; i < _words.Count; i++)
            {
                var w = _words[i];
                bool on = i < lit;
                bool active = i == lit - 1 && frame.Index >= 0;
                w.Foreground = active ? _accent : Ui.White();
                if (on && w.Tag as string != "on")
                {
                    w.Tag = "on";
                    _wordBoxes[i].Visibility = Visibility.Visible;
                    var st = (ScaleTransform)w.RenderTransform;
                    var ease = new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.45 };
                    st.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(0.7, 1, TimeSpan.FromSeconds(0.24)) { EasingFunction = ease });
                    st.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(0.7, 1, TimeSpan.FromSeconds(0.24)) { EasingFunction = ease });
                    // visible tout de suite : le mot apparaît pile avec la voix
                    w.BeginAnimation(OpacityProperty, new DoubleAnimation(0.35, 1, TimeSpan.FromSeconds(0.12)));
                }
            }
        }

        // ── Emojis ─────────────────────────────────────────────────

        private void ResetEmoji() => _emojis.Clear();

        private EmojiBurst NewEmoji(string emoji, double size, int index, int side = 0, double rise = 1)
        {
            var el = new EmojiBurst(emoji, size, side, rise);
            _emojis.Add(new EmojiSlot { El = el, Index = index });
            return el;
        }

        /// <summary>Fait jaillir chaque emoji dont le mot vient d'être chanté.</summary>
        private void FireEmojis(int lit)
        {
            bool redrawn = _redrawnLine >= 0 && _redrawnLine == _frame.Index;
            _redrawnLine = -1;
            foreach (var slot in _emojis)
            {
                if (slot.Fired || lit <= slot.Index) continue;
                slot.Fired = true;
                if (redrawn && lit > slot.Index + 1) continue;   // déjà sorti avant le changement de couleur
                slot.El.Fire();
            }
        }

        /// <summary>
        /// Accroche au bout d'une ligne, à mi-hauteur et jamais sur le texte. `step` vient d'EmojiSides :
        /// pair à droite, impair à gauche, de plus en plus loin. `pad` : marge entre le texte et le bord de sa bulle.
        /// </summary>
        private Canvas EmojiBeside(string emoji, int index, double size, int step, double pad = 0)
        {
            bool right = step % 2 == 0;
            double away = 14 + pad + step / 2 * (size + 8);
            var burst = NewEmoji(emoji, size, index, right ? 1 : -1, 0.5);
            var canvas = new Canvas
            {
                Width = 0, Height = 0,
                HorizontalAlignment = right ? HorizontalAlignment.Right : HorizontalAlignment.Left,
                VerticalAlignment = VerticalAlignment.Center,
                IsHitTestVisible = false,
            };
            Canvas.SetLeft(burst, right ? away : -away - size);
            Canvas.SetTop(burst, -size / 2);
            canvas.Children.Add(burst);
            return canvas;
        }

        /// <summary>Tous les emojis d'une ligne affichée d'un seul bloc, chacun du côté de son mot.</summary>
        private void AddEmojisBeside(Grid host, string text, double size, double pad = 0)
        {
            var picks = EmojiWords.Picks(text);
            int count = text.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries).Length;
            int left = 0, right = 0;
            foreach (var pick in picks)
                host.Children.Add(EmojiBeside(pick.Emoji, pick.Index, size, EmojiSides.Step(pick.Index, count, ref left, ref right), pad));
        }

        /// <summary>Ligne en cours : mots allumés en couleur, les autres en blanc.</summary>
        private void FillRuns(TextBlock tb, string text, int lit, Brush litBrush, Brush offBrush)
        {
            tb.Inlines.Clear();
            var words = text.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
            for (int i = 0; i < words.Length; i++)
                tb.Inlines.Add(new System.Windows.Documents.Run(words[i] + (i < words.Length - 1 ? " " : ""))
                {
                    Foreground = i < lit ? litBrush : offBrush,
                });
        }

        /// <summary>Karaoké : 5 lignes qui défilent, la ligne en cours se remplit mot par mot.</summary>
        private void UpdateKaraoke(List<LyricLine> lines, LyricsFrame frame, bool newLine)
        {
            int index = Math.Max(frame.Index, 0);
            if (newLine)
            {
                _karaoke.Children.Clear();
                _karaokeCurrent = null;
                ResetEmoji();
                for (int i = Math.Max(0, index - 2); i <= Math.Min(lines.Count - 1, index + 2); i++)
                {
                    var text = string.IsNullOrWhiteSpace(lines[i].Text) ? "♪" : lines[i].Text;
                    bool current = i == index && frame.Index >= 0;
                    var tb = Ui.Text(text, current ? 58 : 36, current ? FontWeights.Black : FontWeights.Bold,
                        Ui.White(i < index ? 0.28 : current ? 1 : 0.45), Ui.Condensed);
                    tb.HorizontalAlignment = HorizontalAlignment.Center;
                    tb.TextAlignment = TextAlignment.Center;
                    tb.TextTrimming = TextTrimming.None;
                    tb.Margin = new Thickness(0, 10, 0, 10);
                    if (current)
                    {
                        _karaokeCurrent = tb;
                        if (Settings.Current.EmojisEnabled && EmojiWords.Picks(text).Count > 0)
                        {
                            var host = new Grid { HorizontalAlignment = HorizontalAlignment.Center };
                            host.Children.Add(tb);
                            AddEmojisBeside(host, text, 50);
                            _karaoke.Children.Add(host);
                            continue;
                        }
                    }
                    _karaoke.Children.Add(tb);
                }
                var ease = new QuadraticEase { EasingMode = EasingMode.EaseOut };
                _karaokeShift.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(40, 0, TimeSpan.FromSeconds(0.45)) { EasingFunction = ease });
            }
            if (_karaokeCurrent != null)
            {
                FillRuns(_karaokeCurrent, frame.Current, frame.Lit, _accent, Ui.White());
                if (frame.Index >= 0) FireEmojis(frame.Lit);
            }
        }

        /// <summary>Discret : une seule ligne en bas.</summary>
        private void UpdateMinimal(LyricsFrame frame, bool newLine)
        {
            FillRuns(_minimalText, frame.Current, frame.Index < 0 ? 99 : frame.Lit, Ui.White(), Ui.White(0.4));
            if (newLine)
            {
                ResetEmoji();
                _minimalEmojis.Children.Clear();
                // juste à côté de la bulle (26 : sa marge intérieure)
                if (Settings.Current.EmojisEnabled && frame.Index >= 0) AddEmojisBeside(_minimalEmojis, frame.Current, 36, 26);
            }
            if (frame.Index >= 0) FireEmojis(frame.Lit);
            if (newLine && !_introVisible)
            {
                _minimal.Opacity = 0;
                Ui.FadeTo(_minimal, 1, 0.3);
            }
        }

        // ── Style « Vague » ────────────────────────────────────────

        private void StopWave()
        {
            foreach (var w in _waveMotion) w.Move.BeginAnimation(TranslateTransform.YProperty, null);
            _waveMotion.Clear();
        }

        /// <summary>Vague : la ligne entière, les mots ondulent avec un léger décalage, le mot chanté en couleur.</summary>
        private void UpdateWave(LyricsFrame frame, bool newLine)
        {
            if (newLine) BuildWave(frame);
            int lit = frame.Index < 0 ? _waveWords.Count : frame.Lit;
            if (lit == _waveLit && !newLine) return;
            _waveLit = lit;
            for (int i = 0; i < _waveWords.Count; i++)
            {
                var tb = _waveWords[i];
                bool active = frame.Index >= 0 && i == lit - 1;
                bool sung = i < lit;
                string state = active ? "active" : sung ? "on" : "off";
                if (tb.Tag as string == state) continue;
                bool wasActive = tb.Tag as string == "active";
                tb.Tag = state;
                tb.Foreground = active ? _accent : Ui.White(sung ? 1 : 0.42);
                if (active || wasActive)
                {
                    var grow = (ScaleTransform)((TransformGroup)tb.RenderTransform).Children[0];
                    var to = active ? 1.12 : 1;
                    var d = TimeSpan.FromSeconds(0.22);
                    var ease = new QuadraticEase { EasingMode = EasingMode.EaseOut };
                    grow.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(to, d) { EasingFunction = ease });
                    grow.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(to, d) { EasingFunction = ease });
                }
            }
            if (frame.Index >= 0) FireEmojis(lit);
        }

        private void BuildWave(LyricsFrame frame)
        {
            StopWave();
            _wave.Children.Clear();
            _waveWords.Clear();
            _waveLit = -1;
            ResetEmoji();
            IReadOnlyList<(int Index, string Emoji)> picks = Settings.Current.EmojisEnabled && frame.Index >= 0
                ? EmojiWords.Picks(frame.Current) : new List<(int Index, string Emoji)>();
            var words = frame.Current.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
            StackPanel row = null;
            Grid rowHost = null;
            int length = 0, inRow = 0;
            var rowPicks = new List<(int Pick, int Place)>();
            // rangée finie : on sait combien elle a de mots, donc de quel côté va chaque emoji
            void PlaceEmojis()
            {
                int left = 0, right = 0;
                foreach (var (pick, place) in rowPicks)
                    rowHost.Children.Add(EmojiBeside(picks[pick].Emoji, picks[pick].Index, 50, EmojiSides.Step(place, inRow, ref left, ref right)));
                rowPicks.Clear();
            }
            for (int i = 0; i < words.Length; i++)
            {
                // rangées d'environ 24 lettres (5 mots au plus)
                if (row == null || (inRow > 0 && (length + words[i].Length > 24 || inRow >= 5)))
                {
                    PlaceEmojis();
                    row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 4, 0, 4) };
                    rowHost = new Grid { HorizontalAlignment = HorizontalAlignment.Center };
                    rowHost.Children.Add(row);
                    _wave.Children.Add(rowHost);
                    length = 0; inRow = 0;
                }
                var tb = Ui.Text(words[i], 66, FontWeights.Black, Ui.White(0.42), Ui.Condensed);
                tb.TextTrimming = TextTrimming.None;
                tb.Margin = new Thickness(8, 6, 8, 6);
                var move = new TranslateTransform();
                tb.RenderTransformOrigin = new Point(0.5, 1);
                tb.RenderTransform = new TransformGroup { Children = { new ScaleTransform(1, 1), move } };
                if (!Perf.Light) tb.CacheMode = new BitmapCache();
                // monte et descend en boucle, chaque mot un peu après le précédent
                var anim = new DoubleAnimation(4.5, -7.5, TimeSpan.FromSeconds(1.25))
                {
                    AutoReverse = true,
                    RepeatBehavior = RepeatBehavior.Forever,
                    BeginTime = TimeSpan.FromSeconds(i * 0.16),
                    EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut },
                };
                _waveMotion.Add((move, anim));
                if (!_frozen) move.BeginAnimation(TranslateTransform.YProperty, anim);

                int pickAt = PickAt(picks, i);
                row.Children.Add(tb);
                if (pickAt >= 0) rowPicks.Add((pickAt, inRow));
                _waveWords.Add(tb);
                length += words[i].Length + 1;
                inRow++;
            }
            PlaceEmojis();
            if (!_introVisible)
            {
                _wave.Opacity = 0;
                Ui.FadeTo(_wave, 1, 0.3);
            }
        }

        // ── Style « Machine à écrire » ─────────────────────────────

        /// <summary>Machine à écrire : la ligne s'écrit lettre par lettre au rythme du chant, curseur qui clignote.</summary>
        private void UpdateTypewriter(List<LyricLine> lines, LyricsFrame frame, double position)
        {
            bool newLine = frame.Index != _frame.Index;
            _frame = frame;
            var line = frame.Index >= 0 && frame.Index < lines.Count ? lines[frame.Index] : null;
            double? next = frame.Index >= 0 && frame.Index + 1 < lines.Count ? lines[frame.Index + 1].Time : (double?)null;
            string text = line != null ? Typewriter.Text(line) : frame.Current;
            int typed = line != null ? Typewriter.Characters(line, next, position) : int.MaxValue;
            bool cursor = Environment.TickCount64 / 500 % 2 == 0;

            if (newLine)
            {
                ResetEmoji();
                _typerEmojis.Children.Clear();
                // juste à côté de la bulle (28 : sa marge intérieure)
                if (Settings.Current.EmojisEnabled && frame.Index >= 0) AddEmojisBeside(_typerEmojis, frame.Current, 50, 28);
                if (!_introVisible)
                {
                    _typer.Opacity = 0;
                    Ui.FadeTo(_typer, 1, 0.25);
                }
            }
            if (frame.Index >= 0) FireEmojis(frame.Lit);
            if (!newLine && typed == _typed && cursor == _cursorOn) return;
            _typed = typed;
            _cursorOn = cursor;

            int length = Typewriter.Length(text);
            int n = Math.Min(typed, length);
            string shown = Typewriter.Prefix(text, n);
            int cut = shown.LastIndexOf(' ') + 1;
            // le reste de la ligne est là mais invisible : le bloc ne bouge pas pendant la frappe
            _typedDone.Text = shown.Substring(0, cut);
            _typedDone.Foreground = Ui.White();
            _typedNow.Text = shown.Substring(cut);
            _typedNow.Foreground = n >= length ? Ui.White() : _accent;
            _typedCursor.Foreground = cursor ? _accent : Brushes.Transparent;
            _typedRest.Text = text.Substring(shown.Length);
        }

        // ── Style « Clip de rap » ──────────────────────────────────

        /// <summary>Clip de rap : 3 mots au plus, en capitales, inclinés, qui arrivent un par un avec un impact.</summary>
        private void UpdateRap(LyricsFrame frame, bool newLine)
        {
            var words = frame.Current.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
            var (start, end) = frame.Index < 0 ? (0, words.Length) : RapChunk.Range(words, frame.Lit);
            if (newLine || start != _rapStart)
            {
                _rap.Children.Clear();
                ResetEmoji();
                _rapStart = start;
                _rapShown = start;
                _rapPicks = Settings.Current.EmojisEnabled && frame.Index >= 0
                    ? EmojiWords.Picks(frame.Current) : new List<(int Index, string Emoji)>();
                _rapTilt.Angle = (Math.Max(frame.Index, 0) + start) % 2 == 0 ? -6 : 4;
            }
            for (int i = _rapShown; i < end; i++) _rap.Children.Add(RapWord(words[i], i));
            _rapShown = Math.Max(_rapShown, end);
            if (frame.Index >= 0) FireEmojis(frame.Lit);
        }

        private static int PickAt(IReadOnlyList<(int Index, string Emoji)> picks, int word)
        {
            for (int k = 0; k < picks.Count; k++) if (picks[k].Index == word) return k;
            return -1;
        }

        private FrameworkElement RapWord(string word, int index)
        {
            var tb = Ui.Text(word.ToUpperInvariant(), 118, FontWeights.Black, index % 2 == 0 ? Ui.White() : _accent, Ui.Condensed);
            tb.TextTrimming = TextTrimming.None;
            tb.HorizontalAlignment = HorizontalAlignment.Center;
            tb.Margin = new Thickness(0, -16, 0, -16);
            var scale = new ScaleTransform(1.45, 1.45);
            var shake = new TranslateTransform();
            tb.RenderTransformOrigin = new Point(0.5, 0.5);
            tb.RenderTransform = new TransformGroup { Children = { scale, shake } };
            // impact : grossi puis remis à sa taille, avec une petite secousse qui s'amortit
            var d = TimeSpan.FromSeconds(0.3);
            var ease = new QuadraticEase { EasingMode = EasingMode.EaseOut };
            scale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(1.45, 1, d) { EasingFunction = ease });
            scale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(1.45, 1, d) { EasingFunction = ease });
            var jolt = new DoubleAnimationUsingKeyFrames();
            double a = 6;
            jolt.KeyFrames.Add(new LinearDoubleKeyFrame(0, KeyTime.FromTimeSpan(TimeSpan.Zero)));
            jolt.KeyFrames.Add(new LinearDoubleKeyFrame(a, KeyTime.FromTimeSpan(TimeSpan.FromSeconds(0.05))));
            jolt.KeyFrames.Add(new LinearDoubleKeyFrame(-a * 0.7, KeyTime.FromTimeSpan(TimeSpan.FromSeconds(0.11))));
            jolt.KeyFrames.Add(new LinearDoubleKeyFrame(a * 0.4, KeyTime.FromTimeSpan(TimeSpan.FromSeconds(0.18))));
            jolt.KeyFrames.Add(new LinearDoubleKeyFrame(0, KeyTime.FromTimeSpan(d)));
            shake.BeginAnimation(TranslateTransform.XProperty, jolt);

            int pickAt = PickAt(_rapPicks, index);
            if (pickAt < 0) return tb;
            var host = new Grid { HorizontalAlignment = HorizontalAlignment.Center };
            host.Children.Add(tb);
            host.Children.Add(EmojiBeside(_rapPicks[pickAt].Emoji, index, 71, 0));   // seul sur sa ligne : à droite
            return host;
        }

        /// <summary>Range les mots en lignes de ~14 caractères (3 mots maximum).</summary>
        private void BuildLine(LyricsFrame frame)
        {
            _lyrics.Children.Clear();
            _words = new List<TextBlock>();
            _wordBoxes = new List<FrameworkElement>();
            ResetEmoji();
            var picks = Settings.Current.EmojisEnabled && frame.Index >= 0
                ? EmojiWords.Picks(frame.Current) : new List<(int Index, string Emoji)>();
            var words = frame.Current.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
            var rows = new List<List<string>>();
            var current = new List<string>();
            int length = 0;
            foreach (var word in words)
            {
                if (current.Count > 0 && (length + word.Length > 14 || current.Count >= 3))
                {
                    rows.Add(current);
                    current = new List<string>();
                    length = 0;
                }
                current.Add(word);
                length += word.Length + 1;
            }
            if (current.Count > 0) rows.Add(current);

            foreach (var row in rows)
            {
                // Rangée complète invisible : garde la taille du bloc. Par-dessus, seuls les mots
                // déjà chantés, centrés : pas de trou à droite des mots pas encore chantés.
                var rowGrid = new Grid { HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, -14, 0, -14) };
                var sizer = new StackPanel { Orientation = Orientation.Horizontal, Visibility = Visibility.Hidden };
                foreach (var word in row)
                {
                    var ghost = Ui.Text(word, 104, FontWeights.Bold, Ui.White(), Ui.Condensed);
                    ghost.TextTrimming = TextTrimming.None;
                    ghost.Margin = new Thickness(11, 0, 11, 0);
                    sizer.Children.Add(ghost);
                }
                rowGrid.Children.Add(sizer);
                var panel = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
                rowGrid.Children.Add(panel);
                int place = 0, onLeft = 0, onRight = 0;
                foreach (var word in row)
                {
                    var tb = Ui.Text(word, 104, FontWeights.Bold, Ui.White(), Ui.Condensed);
                    tb.TextTrimming = TextTrimming.None;
                    tb.Margin = new Thickness(11, 0, 11, 0);
                    tb.Opacity = 0;
                    tb.RenderTransformOrigin = new Point(0.5, 1);
                    tb.RenderTransform = new ScaleTransform(0.55, 0.55);
                    int pickAt = -1;
                    for (int k = 0; k < picks.Count; k++) if (picks[k].Index == _words.Count) pickAt = k;
                    // au bout de la rangée, du côté du mot (taille : 0,7 × le texte, comme sur Mac)
                    if (pickAt >= 0)
                        rowGrid.Children.Add(EmojiBeside(picks[pickAt].Emoji, picks[pickAt].Index, 73,
                                                         EmojiSides.Step(place, row.Count, ref onLeft, ref onRight)));
                    place++;
                    tb.Visibility = Visibility.Collapsed;
                    panel.Children.Add(tb);
                    _wordBoxes.Add(tb);
                    _words.Add(tb);
                }
                _lyrics.Children.Add(rowGrid);
            }

            _nextLine.Text = frame.Next;
            _lyrics.Opacity = 0;
            Ui.FadeTo(_lyrics, 1, 0.25);
        }
    }
}
