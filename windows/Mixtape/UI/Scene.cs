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

        private readonly Ellipse _blobA = new Ellipse { Width = 1100, Height = 1100, IsHitTestVisible = false };
        private readonly Ellipse _blobB = new Ellipse { Width = 950, Height = 950, IsHitTestVisible = false };

        private readonly Grid _glow = new Grid { IsHitTestVisible = false };
        private readonly Rectangle _gTop = new Rectangle { Height = 120, VerticalAlignment = VerticalAlignment.Top };
        private readonly Rectangle _gBottom = new Rectangle { Height = 120, VerticalAlignment = VerticalAlignment.Bottom };
        private readonly Rectangle _gLeft = new Rectangle { Width = 120, HorizontalAlignment = HorizontalAlignment.Left };
        private readonly Rectangle _gRight = new Rectangle { Width = 120, HorizontalAlignment = HorizontalAlignment.Right };

        private readonly TextBlock _date;
        private readonly TextBlock _time;

        private readonly Grid _center = new Grid();
        private readonly Viewbox _lyricsBox = new Viewbox { StretchDirection = StretchDirection.DownOnly };
        private readonly StackPanel _lyrics = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center };
        private readonly TextBlock _nextLine;
        private readonly StackPanel _titleCard = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        private readonly TextBlock _title, _artist, _subtitle;

        private readonly Border _cover;
        private readonly Border _badge;
        private readonly TextBlock _badgeTitle, _badgeArtist;

        private readonly DispatcherTimer _lyricsTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(80) };
        private readonly DispatcherTimer _clockTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        private readonly DispatcherTimer _beatTimer = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(33) };
        private readonly ScaleTransform _bounce = new ScaleTransform(1, 1);
        private bool _beating;

        private SolidColorBrush _accent = Ui.Solid(ArtworkService.DefaultColors[0]);
        private List<TextBlock> _words = new List<TextBlock>();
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
            Ui.Animate(scale, ScaleTransform.ScaleXProperty, 1.0, 1.1, 17, true, true);
            Ui.Animate(scale, ScaleTransform.ScaleYProperty, 1.0, 1.1, 17, true, true);
            Ui.Animate(move, TranslateTransform.XProperty, -35, 35, 31, true, true);
            Ui.Animate(move, TranslateTransform.YProperty, 25, -25, 23, true, true);

            foreach (var (blob, x, y, dur) in new[] { (_blobA, -350.0, -150.0, 23.0), (_blobB, 380.0, 200.0, 29.0) })
            {
                var t = new TranslateTransform(x, y);
                blob.RenderTransform = t;
                blob.HorizontalAlignment = HorizontalAlignment.Center;
                blob.VerticalAlignment = VerticalAlignment.Center;
                Children.Add(blob);
                Ui.Animate(t, TranslateTransform.XProperty, x, -x * 0.5, dur, true, true);
                Ui.Animate(t, TranslateTransform.YProperty, y, -y, dur * 0.8, true, true);
            }

            var shade = new LinearGradientBrush { StartPoint = new Point(0.5, 0), EndPoint = new Point(0.5, 1) };
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(128, 0, 0, 0), 0));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(31, 0, 0, 0), 0.35));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(56, 0, 0, 0), 0.65));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(200, 0, 0, 0), 1));
            Children.Add(new Rectangle { Fill = shade, IsHitTestVisible = false });

            // ── Halo ───────────────────────────────────────────────
            foreach (var r in new[] { _gTop, _gBottom, _gLeft, _gRight }) _glow.Children.Add(r);
            Children.Add(_glow);
            Ui.Animate(_glow, OpacityProperty, 0.55, 1.0, 2.8, true, true);

            // ── Horloge ────────────────────────────────────────────
            _date = Ui.Text("", 15, FontWeights.SemiBold, Ui.White(0.8));
            _date.HorizontalAlignment = HorizontalAlignment.Center;
            _time = Ui.Text("", 176, FontWeights.SemiBold, Ui.White(), Ui.Condensed);
            _time.HorizontalAlignment = HorizontalAlignment.Center;
            _time.Margin = new Thickness(0, -18, 0, 0);
            var clock = new StackPanel
            {
                VerticalAlignment = VerticalAlignment.Top,
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 56, 0, 0),
                Effect = new DropShadowEffect { BlurRadius = 24, ShadowDepth = 3, Opacity = 0.35 },
                IsHitTestVisible = false,
            };
            clock.Children.Add(_date);
            clock.Children.Add(_time);
            Children.Add(clock);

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
            _artist = Ui.Text(L.T("Lance un morceau dans Spotify"), 26, FontWeights.SemiBold, Ui.White(0.75));
            _artist.HorizontalAlignment = HorizontalAlignment.Center;
            _subtitle = Ui.Text("", 14, FontWeights.Medium, Ui.White(0.45));
            _subtitle.HorizontalAlignment = HorizontalAlignment.Center;
            _subtitle.Margin = new Thickness(0, 8, 0, 0);
            _titleCard.Children.Add(_title);
            _titleCard.Children.Add(_artist);
            _titleCard.Children.Add(_subtitle);

            _center.Children.Add(_lyricsBox);
            _center.Children.Add(_titleCard);
            _center.Effect = new DropShadowEffect { BlurRadius = 16, ShadowDepth = 3, Opacity = 0.45 };
            _center.IsHitTestVisible = false;
            Children.Add(_center);

            // ── Pochette 3D ────────────────────────────────────────
            _cover = new Border
            {
                Width = 360,
                Height = 360,
                CornerRadius = new CornerRadius(18),
                BorderBrush = Ui.White(0.18),
                BorderThickness = new Thickness(1),
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 120, 90, 0),
                Effect = new DropShadowEffect { BlurRadius = 46, ShadowDepth = 18, Direction = 270, Opacity = 0.55 },
                Opacity = 0,
                IsHitTestVisible = false,
                RenderTransformOrigin = new Point(0.5, 0.5),
            };
            var skew = new SkewTransform();
            var squash = new ScaleTransform(1, 1);
            var floatY = new TranslateTransform();
            _cover.RenderTransform = new TransformGroup { Children = { squash, skew, _bounce, floatY } };
            Children.Add(_cover);
            Ui.Animate(skew, SkewTransform.AngleYProperty, -4, 4, 7, true, true);
            Ui.Animate(squash, ScaleTransform.ScaleXProperty, 0.93, 1.0, 9, true, true);
            Ui.Animate(floatY, TranslateTransform.YProperty, -8, 8, 4.5, true, true);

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

            SetColors(ArtworkService.DefaultColors);
            ApplyLayout();

            _np.TrackChanged += OnTrack;
            _np.ArtworkChanged += OnArtwork;
            _np.LyricsChanged += OnLyrics;
            _lyricsTimer.Tick += (s, e) => UpdateLyrics();
            _clockTimer.Tick += (s, e) => UpdateClock();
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
                double t = 120 * (0.85 + 0.4 * v);
                _gTop.Height = t;
                _gBottom.Height = t;
                _gLeft.Width = t;
                _gRight.Width = t;
                _bounce.ScaleX = _bounce.ScaleY = 1 + 0.04 * v;
            }
            else if (_beating)
            {
                _beating = false;
                _gTop.Height = _gBottom.Height = _gLeft.Width = _gRight.Width = 120;
                _bounce.ScaleX = _bounce.ScaleY = 1;
                Ui.Animate(_glow, OpacityProperty, 0.55, 1.0, 2.8, true, true);
            }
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
            _np.LyricsChanged -= OnLyrics;
            _lyricsTimer.Stop();
            _clockTimer.Stop();
            _beatTimer.Stop();
        }

        private bool CoverVisible => _coverEnabled && _np.Art?.Sharp != null;

        private void ApplyLayout()
        {
            double right = CoverVisible ? 500 : 100;
            _center.Margin = new Thickness(100, 270, right, _saver ? 170 : 140);
        }

        // ── Mises à jour ───────────────────────────────────────────

        private void UpdateClock()
        {
            var now = DateTime.Now;
            var time = now.ToString("H:mm");
            if (_time.Text != time) _time.Text = time;
            var date = string.Join("\u2009", now.ToString("dddd d MMMM", L.Culture).ToUpper(L.Culture).ToCharArray());
            if (_date.Text != date) _date.Text = date;
        }

        private void OnTrack()
        {
            var t = _np.Media.Track;
            _title.Text = t?.Title ?? "Mixtape";
            _artist.Text = t?.Artist ?? L.T("Lance un morceau dans Spotify");
            _badgeTitle.Text = t?.Title ?? "";
            _badgeArtist.Text = t?.Artist ?? "";
            _badge.Visibility = _saver && t != null ? Visibility.Visible : Visibility.Collapsed;
        }

        private void OnArtwork()
        {
            var art = _np.Art;
            if (art != null)
            {
                var target = _useA ? _bgB : _bgA;
                var old = _useA ? _bgA : _bgB;
                target.Source = art.Blurred;
                Ui.FadeTo(target, 1, 1.0);
                Ui.FadeTo(old, 0, 1.0);
                _useA = !_useA;

                if (art.Sharp != null) _cover.Background = new ImageBrush(art.Sharp) { Stretch = Stretch.UniformToFill };
                SetColors(art.Colors.Length > 0 ? art.Colors : ArtworkService.DefaultColors);
            }
            Ui.FadeTo(_cover, CoverVisible ? 1 : 0, 0.6);
            ApplyLayout();
        }

        private void SetColors(Color[] colors)
        {
            var a = colors[0];
            var b = colors.Length > 1 ? colors[1] : colors[0];
            _accent = Ui.Solid(a);

            _blobA.Fill = Radial(a, 0.4);
            _blobB.Fill = Radial(b, 0.3);
            _gTop.Fill = Edge(a, new Point(0.5, 0), new Point(0.5, 1));
            _gBottom.Fill = Edge(a, new Point(0.5, 1), new Point(0.5, 0));
            _gLeft.Fill = Edge(b, new Point(0, 0.5), new Point(1, 0.5));
            _gRight.Fill = Edge(b, new Point(1, 0.5), new Point(0, 0.5));
            _frame = new LyricsFrame(-2, "", "", 0);   // force le redessin avec la nouvelle couleur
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
            _lyricsBox.Visibility = synced ? Visibility.Visible : Visibility.Collapsed;
            _titleCard.Visibility = synced ? Visibility.Collapsed : Visibility.Visible;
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
            var frame = LyricsFrame.Make(r.Lines, _np.Position + 0.2);
            if (frame.Equals(_frame)) return;

            bool newLine = frame.Index != _frame.Index;
            _frame = frame;
            if (newLine) BuildLine(frame);

            int lit = frame.Index < 0 ? _words.Count : frame.Lit;
            for (int i = 0; i < _words.Count; i++)
            {
                var w = _words[i];
                bool on = i < lit;
                bool active = i == lit - 1 && frame.Index >= 0;
                w.Foreground = active ? _accent : Ui.White();
                if (on && w.Tag as string != "on")
                {
                    w.Tag = "on";
                    var st = (ScaleTransform)w.RenderTransform;
                    var ease = new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.45 };
                    st.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(0.55, 1, TimeSpan.FromSeconds(0.35)) { EasingFunction = ease });
                    st.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(0.55, 1, TimeSpan.FromSeconds(0.35)) { EasingFunction = ease });
                    w.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromSeconds(0.25)));
                }
            }
        }

        /// <summary>Range les mots en lignes de ~14 caractères (3 mots maximum).</summary>
        private void BuildLine(LyricsFrame frame)
        {
            _lyrics.Children.Clear();
            _words = new List<TextBlock>();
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
                var panel = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, -14, 0, -14) };
                foreach (var word in row)
                {
                    var tb = Ui.Text(word, 104, FontWeights.Bold, Ui.White(), Ui.Condensed);
                    tb.TextTrimming = TextTrimming.None;
                    tb.Margin = new Thickness(11, 0, 11, 0);
                    tb.Opacity = 0;
                    tb.RenderTransformOrigin = new Point(0.5, 1);
                    tb.RenderTransform = new ScaleTransform(0.55, 0.55);
                    panel.Children.Add(tb);
                    _words.Add(tb);
                }
                _lyrics.Children.Add(panel);
            }

            _nextLine.Text = frame.Next;
            _lyrics.Opacity = 0;
            Ui.FadeTo(_lyrics, 1, 0.25);
        }
    }
}
