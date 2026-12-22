using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Shell;
using System.Windows.Threading;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>
    /// Toutes les paroles de la chanson, dans une petite fenêtre qu'on peut garder par-dessus les autres.
    /// Elle suit la chanson ; un clic sur une ligne y saute. Agrandie, ses paroles grandissent.
    /// </summary>
    public sealed class LyricsWindow : Window
    {
        private readonly NowPlaying _np;
        private readonly Image _background = new Image { Stretch = Stretch.UniformToFill, Opacity = 0.5 };
        private readonly Border _cover = new Border { Width = 38, Height = 38, CornerRadius = new CornerRadius(7), Margin = new Thickness(0, 0, 10, 0) };
        private readonly TextBlock _title = Ui.Text("", 13, FontWeights.Bold);
        private readonly TextBlock _artist = Ui.Text("", 11, FontWeights.Normal, Ui.White(0.6));
        private readonly TextBlock _play = Ui.Icon("\uE768", 14);
        private readonly TextBlock _pin = Ui.Icon("\uE718", 13);
        private readonly StackPanel _lines = new StackPanel { Margin = new Thickness(20, 16, 20, 180) };
        private readonly ScrollViewer _scroll;
        private readonly Border _back;
        private readonly DispatcherTimer _timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(100) };
        private readonly List<TextBlock> _blocks = new List<TextBlock>();
        private List<LyricLine> _rows = new List<LyricLine>();
        private int _current = -1;
        private bool _following = true;

        public LyricsWindow(NowPlaying player)
        {
            _np = player;
            var s = Settings.Current;
            Title = L.T("Paroles") + " — Mixtape";
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.CanResize;
            Background = Ui.Solid(Color.FromRgb(15, 15, 15));
            MinWidth = 280;
            MinHeight = 260;
            Topmost = s.LyricsPinned;
            ShowActivated = false;   // on continue à taper dans son app
            // bords redimensionnables et coins arrondis de Windows, sans barre de titre
            WindowChrome.SetWindowChrome(this, new WindowChrome
            {
                CaptionHeight = 0,
                ResizeBorderThickness = new Thickness(6),
                GlassFrameThickness = new Thickness(0, 0, 0, 1),
                UseAeroCaptionButtons = false,
            });
            Restore(s.LyricsWindow);

            // ── En-tête : on déplace la fenêtre en le tirant ──
            var names = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            names.Children.Add(_title);
            names.Children.Add(_artist);
            var header = new Grid { Margin = new Thickness(16, 14, 12, 8), Background = Brushes.Transparent };
            for (int i = 0; i < 5; i++)
                header.ColumnDefinitions.Add(new ColumnDefinition { Width = i == 1 ? new GridLength(1, GridUnitType.Star) : GridLength.Auto });
            void Put(UIElement el, int column) { Grid.SetColumn(el, column); header.Children.Add(el); }
            Put(_cover, 0);
            Put(names, 1);
            Put(HeaderButton(_play, () => _np.Media.PlayPause(), L.T("Lecture") + " / " + L.T("Pause")), 2);
            Put(HeaderButton(_pin, TogglePin, L.T("Garder par-dessus les autres fenêtres")), 3);
            Put(HeaderButton(Ui.Icon("\uE8BB", 11), Close, L.T("Fermer")), 4);
            header.MouseLeftButtonDown += (o, e) => { try { DragMove(); } catch { } };

            // ── Paroles ──
            _scroll = new ScrollViewer
            {
                Content = _lines,
                VerticalScrollBarVisibility = ScrollBarVisibility.Hidden,
                HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
                Focusable = false,
                OpacityMask = Fade(),
            };
            _scroll.PreviewMouseWheel += (o, e) =>
            {
                // on fait défiler soi-même : la fenêtre arrête de suivre la chanson
                HoldScroll();
                if (_rows.Count > 0) SetFollowing(false);
            };
            _back = Ui.Pill(L.T("Revenir à la chanson"), () => { SetFollowing(true); ScrollToCurrent(); }, true, "\uE72B");
            _back.HorizontalAlignment = HorizontalAlignment.Center;
            _back.VerticalAlignment = VerticalAlignment.Bottom;
            _back.Margin = new Thickness(0, 0, 0, 20);
            _back.Visibility = Visibility.Collapsed;

            var root = new Grid { ClipToBounds = true };
            root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            Grid.SetRowSpan(_background, 2);
            root.Children.Add(_background);
            root.Children.Add(header);
            Grid.SetRow(_scroll, 1);
            root.Children.Add(_scroll);
            Grid.SetRow(_back, 1);
            root.Children.Add(_back);
            Content = root;

            _np.TrackChanged += OnTrack;
            _np.ArtworkChanged += ShowArt;
            _np.LyricsChanged += ShowLyrics;
            _np.StateChanged += ShowState;
            _timer.Tick += (o, e) => Follow();
            SizeChanged += (o, e) => { Resize(); Dispatcher.BeginInvoke(new Action(JumpToCurrent), DispatcherPriority.Loaded); };
            KeyDown += (o, e) =>
            {
                if (e.Key == Key.Escape) Close();
                else if (e.Key == Key.Space) { _np.Media.PlayPause(); e.Handled = true; }
            };
            Closed += (o, e) =>
            {
                _timer.Stop();
                _np.TrackChanged -= OnTrack;
                _np.ArtworkChanged -= ShowArt;
                _np.LyricsChanged -= ShowLyrics;
                _np.StateChanged -= ShowState;
            };
            // avant la fermeture : après, Windows ne sait plus où était la fenêtre
            Closing += (o, e) => Remember();

            ShowPin();
            OnTrack();
            ShowArt();
            ShowState();
            ShowLyrics();
            _timer.Start();
        }

        private static Border HeaderButton(TextBlock icon, Action run, string tip)
        {
            var b = Ui.Clickable(icon, run, 16);
            b.Width = b.Height = 32;
            b.ToolTip = tip;
            // sinon l'en-tête croit qu'on veut déplacer la fenêtre et avale le clic
            b.MouseLeftButtonDown += (s, e) => e.Handled = true;
            return b;
        }

        /// <summary>Les lignes s'effacent en haut et en bas au lieu d'être coupées net.</summary>
        private static Brush Fade()
        {
            var brush = new LinearGradientBrush { StartPoint = new Point(0, 0), EndPoint = new Point(0, 1) };
            brush.GradientStops.Add(new GradientStop(Colors.Transparent, 0));
            brush.GradientStops.Add(new GradientStop(Colors.Black, 0.05));
            brush.GradientStops.Add(new GradientStop(Colors.Black, 0.85));
            brush.GradientStops.Add(new GradientStop(Colors.Transparent, 1));
            brush.Freeze();
            return brush;
        }

        // ── Place et épingle ───────────────────────────────────────

        /// <summary>La dernière place choisie si elle est encore sur un écran ; sinon en haut à droite.</summary>
        private void Restore(double[] saved)
        {
            WindowStartupLocation = WindowStartupLocation.Manual;
            var all = new Rect(SystemParameters.VirtualScreenLeft, SystemParameters.VirtualScreenTop,
                               SystemParameters.VirtualScreenWidth, SystemParameters.VirtualScreenHeight);
            if (saved?.Length == 4 && saved[2] >= MinWidth && saved[3] >= MinHeight
                && all.Contains(new Point(saved[0] + saved[2] / 2, saved[1] + 20)))
            {
                Left = saved[0]; Top = saved[1]; Width = saved[2]; Height = saved[3];
                return;
            }
            Width = 360;
            Height = 520;
            Left = SystemParameters.WorkArea.Right - Width - 24;
            Top = SystemParameters.WorkArea.Top + 24;
        }

        private void Remember()
        {
            var r = RestoreBounds;
            if (r.IsEmpty) return;
            Settings.Current.LyricsWindow = new[] { r.Left, r.Top, r.Width, r.Height };
            Settings.Current.Save();
        }

        private void TogglePin()
        {
            Settings.Current.LyricsPinned = !Settings.Current.LyricsPinned;
            Settings.Current.Save();
            Topmost = Settings.Current.LyricsPinned;
            ShowPin();
        }

        private void ShowPin()
        {
            _pin.Text = Topmost ? "\uE840" : "\uE718";
            _pin.Foreground = Ui.White(Topmost ? 1 : 0.6);
        }

        // ── Ce qui joue ────────────────────────────────────────────

        private void OnTrack()
        {
            var t = _np.Media.Track;
            _title.Text = t?.Title ?? L.T("Rien en lecture");
            _artist.Text = t?.Artist ?? "";
            ShowState();
        }

        private void ShowState() => _play.Text = _np.Media.IsPlaying ? "\uE769" : "\uE768";

        private void ShowArt()
        {
            var art = _np.Art;
            _background.Source = art?.Blurred == null ? null : Themes.Mono ? Scene.Gray(art.Blurred) : art.Blurred;
            _cover.Visibility = art?.Sharp == null ? Visibility.Collapsed : Visibility.Visible;
            _cover.Background = art?.Sharp == null ? null : new ImageBrush(art.Sharp) { Stretch = Stretch.UniformToFill };
        }

        private void ShowLyrics()
        {
            _lines.Children.Clear();
            _blocks.Clear();
            _rows = new List<LyricLine>();
            _current = -1;
            SetFollowing(true);
            HoldScroll();
            _scroll.ScrollToTop();

            var r = _np.Lyrics;
            if (r?.Kind == LyricsKind.Synced) _rows = LyricsFollow.Rows(r.Lines);
            if (_rows.Count > 0)
            {
                for (int i = 0; i < _rows.Count; i++) AddRow(i);
            }
            else if (r?.Kind == LyricsKind.PlainOnly && !string.IsNullOrEmpty(r.Plain))
            {
                var note = Ui.Text(L.T("Paroles sans synchronisation : fais défiler toi-même."), 11, FontWeights.Medium, Ui.White(0.55));
                note.TextWrapping = TextWrapping.Wrap;
                note.Margin = new Thickness(0, 0, 0, 14);
                _lines.Children.Add(note);
                AddText(r.Plain).Opacity = 0.9;
            }
            else
            {
                var message = Ui.Text(_np.Media.Track == null ? L.T("Lance un morceau dans ton app de musique") : r?.Kind switch
                {
                    LyricsKind.Loading => L.T("Recherche des paroles…"),
                    LyricsKind.Instrumental => "♪ " + L.T("Instrumental"),
                    LyricsKind.NotFound when !r.Sure => L.T("Pas de connexion : paroles indisponibles pour l'instant."),
                    _ => L.T("Pas de paroles pour ce titre"),
                }, 15, FontWeights.SemiBold, Ui.White(0.6));
                message.TextWrapping = TextWrapping.Wrap;
                message.TextAlignment = TextAlignment.Center;
                message.Margin = new Thickness(0, 60, 0, 0);
                _lines.Children.Add(message);
            }
            Resize();
        }

        private TextBlock AddText(string text)
        {
            var block = Ui.Text(text, 20, FontWeights.Bold);
            block.TextWrapping = TextWrapping.Wrap;
            block.TextTrimming = TextTrimming.None;
            block.Background = Brushes.Transparent;   // toute la ligne reçoit la souris
            _lines.Children.Add(block);
            _blocks.Add(block);
            return block;
        }

        private void AddRow(int index)
        {
            var line = _rows[index];
            var block = AddText(string.IsNullOrWhiteSpace(line.Text) ? "♪" : line.Text);
            block.Opacity = 0.5;
            block.MouseEnter += (s, e) =>
            {
                // certaines apps ne savent pas avancer dans la chanson : la ligne n'est alors pas cliquable
                block.Cursor = _np.Media.CanSeek ? Cursors.Hand : null;
                if (_np.Media.CanSeek && index != _current) Ui.FadeTo(block, 0.8, 0.12);
            };
            block.MouseLeave += (s, e) => Ui.FadeTo(block, RowOpacity(index), 0.2);
            block.MouseLeftButtonUp += (s, e) =>
            {
                if (!_np.Media.CanSeek) return;
                _np.Media.Seek(LyricsFollow.SeekTo(line, LyricsSync.Shift));
                SetFollowing(true);
                SetCurrent(index);
                ScrollToCurrent();
            };
        }

        private double RowOpacity(int i) => i == _current ? 1 : i < _current ? 0.35 : 0.5;

        /// <summary>Les paroles suivent la largeur de la fenêtre.</summary>
        private void Resize()
        {
            double size = LyricsFollow.FontSize(ActualWidth > 0 ? ActualWidth : Width);
            if (_rows.Count == 0) size *= 0.8;
            foreach (var b in _blocks)
            {
                b.FontSize = size;
                b.LineHeight = size * 1.25;
                b.Margin = new Thickness(0, 0, 0, size * 0.55);
            }
        }

        // ── Suivre la chanson ──────────────────────────────────────

        private void Follow()
        {
            if (_rows.Count == 0 || WindowState == WindowState.Minimized) return;
            int now = LyricsFollow.Current(_rows, _np.LyricsPosition);
            if (now == _current) return;
            SetCurrent(now);
            if (_following) ScrollToCurrent();
        }

        private void SetCurrent(int index)
        {
            if (index == _current) return;
            int from = Math.Max(0, Math.Min(_current, index)), to = Math.Min(_blocks.Count - 1, Math.Max(_current, index));
            _current = index;
            var colors = Themes.Current(_np.SceneColors);
            // seules les lignes entre l'ancienne et la nouvelle changent d'aspect
            for (int i = from; i <= to; i++)
            {
                Ui.FadeTo(_blocks[i], RowOpacity(i), 0.25);
                _blocks[i].Effect = i == index && !Perf.Light && colors?.Length > 0
                    ? new DropShadowEffect { Color = colors[0], BlurRadius = 18, ShadowDepth = 0, Opacity = 0.8, RenderingBias = RenderingBias.Performance }
                    : null;
            }
        }

        private void SetFollowing(bool on)
        {
            _following = on;
            _back.Visibility = on ? Visibility.Collapsed : Visibility.Visible;
        }

        // ScrollViewer ne sait pas animer sa position : elle passe par une propriété de la fenêtre
        private static readonly DependencyProperty OffsetProperty = DependencyProperty.Register(
            "LyricsOffset", typeof(double), typeof(LyricsWindow),
            new PropertyMetadata(0.0, (d, e) => ((LyricsWindow)d)._scroll?.ScrollToVerticalOffset((double)e.NewValue)));

        /// <summary>Arrête l'animation sans bouger : sans ça, la propriété revient à 0 et la page saute tout en haut.</summary>
        private void HoldScroll()
        {
            double at = _scroll.VerticalOffset;
            BeginAnimation(OffsetProperty, null);
            _scroll.ScrollToVerticalOffset(at);
        }

        /// <summary>Position du défilement qui met la ligne chantée au tiers de la fenêtre.</summary>
        private double Target()
        {
            if (_current < 0 || _current >= _blocks.Count) return 0;
            var block = _blocks[_current];
            double y = block.TranslatePoint(new Point(0, block.ActualHeight / 2), _lines).Y + _lines.Margin.Top;
            return Math.Max(0, Math.Min(_scroll.ScrollableHeight, y - _scroll.ViewportHeight * 0.35));
        }

        private void ScrollToCurrent()
        {
            if (!IsLoaded) return;
            BeginAnimation(OffsetProperty, new DoubleAnimation(_scroll.VerticalOffset, Target(), TimeSpan.FromSeconds(0.45))
            {
                EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut },
            });
        }

        /// <summary>Fenêtre redimensionnée : la ligne chantée reste en place, sans animation.</summary>
        private void JumpToCurrent()
        {
            if (!_following || _rows.Count == 0) return;
            BeginAnimation(OffsetProperty, null);
            _scroll.ScrollToVerticalOffset(Target());
        }
    }
}
