using System;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>Mini-lecteur qui s'ouvre en cliquant l'icône Mixtape près de l'horloge Windows.</summary>
    public sealed class MiniPlayer : Window
    {
        private readonly AppHost _host;
        private readonly NowPlaying _np;
        private readonly Border _art = Ui.ImageBox(null, 76, 12);
        private readonly TextBlock _title = Ui.Text(L.T("Rien en lecture"), 15, FontWeights.Bold);
        private readonly TextBlock _artist = Ui.Text("", 12, FontWeights.Normal, Ui.White(0.6));
        private readonly TextBlock _elapsed = Ui.Text("0:00", 10, FontWeights.Medium, Ui.White(0.6));
        private readonly TextBlock _total = Ui.Text("0:00", 10, FontWeights.Medium, Ui.White(0.6));
        private readonly Border _barFill = new Border { CornerRadius = new CornerRadius(2), HorizontalAlignment = HorizontalAlignment.Left, Height = 4 };
        private readonly Grid _bar = new Grid { Height = 16, Cursor = Cursors.Hand, Background = Brushes.Transparent };
        private readonly TextBlock _playIcon = Ui.Icon("\uE768", 18, Ui.Black());
        private readonly StackPanel _updateBox = new StackPanel { Visibility = Visibility.Collapsed };
        private readonly StackPanel _controlsRow = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        private readonly DispatcherTimer _timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(500) };
        private readonly TextBlock _heart = Ui.Icon("\uEB51", 18, Ui.White(0.75));
        private readonly ScaleTransform _heartScale = new ScaleTransform(1, 1);
        private readonly TextBlock _likeMessage = Ui.Text("", 11, FontWeights.SemiBold, Ui.White(0.75));
        private readonly DispatcherTimer _messageTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(3) };
        // « J'aime » et la recherche passent par l'API Spotify : cachés pour les autres services
        private Border _heartButton;
        private Border _searchButton;
        private Border _shareLink;
        private Border _menuButton;
        private bool _menuOpen;
        private DateTime _hiddenAt, _menuClosedAt;
        private string _controlsKey = "";
        // Écran où le mini-lecteur est ouvert (celui de la souris)
        private System.Windows.Forms.Screen _screen;
        private bool _placing;
        // « À suivre » : une demande par ouverture ou changement de titre, pas plus
        private const int QueueLength = 5;
        private readonly StackPanel _queueBox = new StackPanel { Margin = new Thickness(4, 14, 4, 0), Visibility = Visibility.Collapsed };
        private string _queueFor;
        private DateTime _queueDate;
        private int _queueId;

        public MiniPlayer(AppHost host)
        {
            _host = host;
            _np = host.Player;
            Title = "Mixtape";
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            ResizeMode = ResizeMode.NoResize;
            Topmost = true;
            ShowInTaskbar = false;
            Width = 350;
            SizeToContent = SizeToContent.Height;

            var root = new StackPanel { Margin = new Thickness(18) };

            // Pochette + titre
            var head = new Grid();
            head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            head.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            head.Children.Add(_art);
            var names = new StackPanel { Margin = new Thickness(14, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
            _title.TextWrapping = TextWrapping.Wrap;
            _title.MaxHeight = 42;
            names.Children.Add(_title);
            names.Children.Add(_artist);
            Grid.SetColumn(names, 1);
            head.Children.Add(names);

            // Cœur « J'aime »
            _heart.RenderTransformOrigin = new Point(0.5, 0.5);
            _heart.RenderTransform = _heartScale;
            var heartButton = Ui.Clickable(_heart, async () =>
            {
                var ease = new System.Windows.Media.Animation.BackEase { EasingMode = System.Windows.Media.Animation.EasingMode.EaseOut, Amplitude = 0.8 };
                var pop = new System.Windows.Media.Animation.DoubleAnimation(1.35, 1, TimeSpan.FromSeconds(0.35)) { EasingFunction = ease };
                _heartScale.BeginAnimation(ScaleTransform.ScaleXProperty, pop);
                _heartScale.BeginAnimation(ScaleTransform.ScaleYProperty, pop);
                var msg = await _np.ToggleLikeAsync();
                if (!string.IsNullOrEmpty(msg)) ShowMessage(msg);
            }, 16, null, Ui.White(0.08), new Thickness(7));
            _heartButton = heartButton;
            heartButton.VerticalAlignment = VerticalAlignment.Center;
            heartButton.Margin = new Thickness(8, 0, 0, 0);
            heartButton.ToolTip = L.T("Ajouter à tes Titres likés");
            Grid.SetColumn(heartButton, 2);
            head.Children.Add(heartButton);

            // « … » : le même menu que le clic droit sur l'icône
            head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            _menuButton = Ui.Clickable(Ui.Icon("\uE712", 16), OpenMenu, 16, Ui.White(0.1), Ui.White(0.2), new Thickness(8));
            _menuButton.VerticalAlignment = VerticalAlignment.Center;
            _menuButton.Margin = new Thickness(6, 0, 0, 0);
            _menuButton.ToolTip = L.T("Menu");
            Grid.SetColumn(_menuButton, 3);
            head.Children.Add(_menuButton);
            root.Children.Add(head);

            _likeMessage.Margin = new Thickness(2, 8, 0, 0);
            _likeMessage.TextWrapping = TextWrapping.Wrap;
            _likeMessage.Visibility = Visibility.Collapsed;
            root.Children.Add(_likeMessage);
            _messageTimer.Tick += (s3, e3) => { _messageTimer.Stop(); _likeMessage.Visibility = Visibility.Collapsed; };
            _np.LikedChanged += UpdateHeart;

            // Barre de progression
            var barBack = new Border { CornerRadius = new CornerRadius(2), Height = 4, Background = Ui.White(0.18) };
            _bar.Children.Add(barBack);
            _bar.Children.Add(_barFill);
            _bar.MouseLeftButtonUp += (s, e) =>
            {
                var t = _np.Media.Track;
                if (t == null || t.Duration <= 0) return;
                double f = Math.Clamp(e.GetPosition(_bar).X / _bar.ActualWidth, 0, 1);
                _np.Media.Seek(f * t.Duration);
            };
            var progress = new Grid { Margin = new Thickness(0, 14, 0, 0) };
            progress.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(34) });
            progress.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            progress.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(34) });
            _elapsed.VerticalAlignment = VerticalAlignment.Center;
            _total.VerticalAlignment = VerticalAlignment.Center;
            _total.TextAlignment = TextAlignment.Right;
            progress.Children.Add(_elapsed);
            Grid.SetColumn(_bar, 1);
            _bar.Margin = new Thickness(6, 0, 6, 0);
            progress.Children.Add(_bar);
            Grid.SetColumn(_total, 2);
            progress.Children.Add(_total);
            root.Children.Add(progress);

            // Boutons de lecture
            _controlsRow.Margin = new Thickness(0, 8, 0, 0);
            root.Children.Add(_controlsRow);
            BuildControls();

            // Recherche
            var searchRow = new Grid();
            searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var sIcon = Ui.Icon("\uE721", 14);
            searchRow.Children.Add(sIcon);
            var sText = Ui.Text(L.T("Rechercher un son"), 13, FontWeights.SemiBold);
            sText.Margin = new Thickness(10, 0, 0, 0);
            Grid.SetColumn(sText, 1);
            searchRow.Children.Add(sText);
            var sKey = Ui.Text(host.HotKeyLabel, 11, FontWeights.SemiBold, Ui.White(0.45));
            Grid.SetColumn(sKey, 2);
            searchRow.Children.Add(sKey);
            var searchButton = Ui.Clickable(searchRow, () => { Hide(); _host.ShowSearch(); }, 10, Ui.White(0.09), Ui.White(0.15), new Thickness(12, 9, 12, 9));
            searchButton.Margin = new Thickness(0, 14, 0, 0);
            _searchButton = searchButton;
            root.Children.Add(searchButton);
            var lyricsRow = new StackPanel { Orientation = Orientation.Horizontal };
            lyricsRow.Children.Add(Ui.Icon("\uE8E4", 14));
            var lyricsText = Ui.Text(L.T("Toutes les paroles"), 13, FontWeights.SemiBold);
            lyricsText.Margin = new Thickness(10, 0, 0, 0);
            lyricsRow.Children.Add(lyricsText);
            var lyricsButton = Ui.Clickable(lyricsRow, () => { Hide(); _host.ToggleLyrics(); }, 10, Ui.White(0.09), Ui.White(0.15), new Thickness(12, 9, 12, 9));
            lyricsButton.Margin = new Thickness(0, 8, 0, 0);
            root.Children.Add(lyricsButton);
            root.Children.Add(_queueBox);

            // Mise à jour disponible
            _updateBox.Margin = new Thickness(0, 12, 0, 0);
            root.Children.Add(_updateBox);

            // Style des paroles directement ici : c'est le réglage qu'on change le plus
            var s = Settings.Current;
            root.Children.Add(CycleRow(L.T("Style des paroles"), () => StyleName(s.LyricsStyle), () =>
            {
                s.LyricsStyle = Settings.NextLyricsStyle(s.LyricsStyle);
                s.Save();
                _host.ApplyLyricsStyle();
            }));

            root.Children.Add(Divider());

            // Pied : réglages complets + quitter
            var footer = new Grid();
            footer.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            footer.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var settingsRow = new StackPanel { Orientation = Orientation.Horizontal };
            settingsRow.Children.Add(Ui.Icon("\uE713", 12, Ui.White(0.7)));
            var settingsText = Ui.Text(L.T("Réglages"), 12, FontWeights.SemiBold, Ui.White(0.8));
            settingsText.Margin = new Thickness(7, 0, 0, 0);
            settingsRow.Children.Add(settingsText);
            var settingsLink = Ui.Clickable(settingsRow, () => { Hide(); _host.ShowSettings(); }, 6, null, Ui.White(0.08), new Thickness(6, 4, 6, 4));
            settingsLink.HorizontalAlignment = HorizontalAlignment.Left;
            // Partager ce moment : image story de l'instant
            var shareRow = new StackPanel { Orientation = Orientation.Horizontal };
            shareRow.Children.Add(Ui.Icon("\uE72D", 12, Ui.White(0.7)));
            var shareText = Ui.Text(L.T("Partager ce moment"), 12, FontWeights.SemiBold, Ui.White(0.8));
            shareText.Margin = new Thickness(7, 0, 0, 0);
            shareRow.Children.Add(shareText);
            var shareLink = Ui.Clickable(shareRow, () => _host.ShareMomentNow(), 6, null, Ui.White(0.08), new Thickness(6, 4, 6, 4));
            shareLink.Margin = new Thickness(6, 0, 0, 0);
            _shareLink = shareLink;
            var footerLeft = new StackPanel { Orientation = Orientation.Horizontal };
            footerLeft.Children.Add(settingsLink);
            footerLeft.Children.Add(shareLink);
            var retroLink = Ui.Clickable(Ui.Icon("\uE9D2", 13, Ui.White(0.6)), () => { Hide(); _host.ShowRetro(); }, 6, null, Ui.White(0.08), new Thickness(8, 5, 8, 5));
            retroLink.ToolTip = L.T("Ta rétro");
            footerLeft.Children.Add(retroLink);
            footer.Children.Add(footerLeft);
            root.Children.Add(footer);

            var version = Ui.Text("Mixtape " + Updater.CurrentText, 10, FontWeights.Normal, Ui.White(0.3));
            version.Margin = new Thickness(6, 0, 0, 0);
            version.VerticalAlignment = VerticalAlignment.Center;
            // « Quitter » sur cette ligne : avec les liens du dessus, il n'y avait pas la place dans toutes les langues
            var last = new DockPanel { Margin = new Thickness(0, 4, 0, 0) };
            var quit = FooterLink(L.T("Quitter"), () => _host.Quit());
            quit.Margin = new Thickness(0);
            DockPanel.SetDock(quit, Dock.Right);
            last.Children.Add(quit);
            last.Children.Add(version);
            root.Children.Add(last);

            Content = new Border
            {
                Background = Ui.PanelBrush,
                CornerRadius = new CornerRadius(18),
                BorderBrush = Ui.White(0.1),
                BorderThickness = new Thickness(1),
                Child = root,
            };

            AltTab.Hide(this);
            Deactivated += (s2, e) => { if (!_menuOpen) Hide(); };   // le menu ouvert par « … » passe devant sans le fermer
            KeyDown += (s2, e) => { if (e.Key == Key.Escape) Hide(); };
            _timer.Tick += (s2, e) => Refresh();
            IsVisibleChanged += (s2, e) => { if (IsVisible) { Refresh(); _timer.Start(); } else { _timer.Stop(); _hiddenAt = DateTime.UtcNow; } };
            _np.ArtworkChanged += () => { if (IsVisible) Refresh(); };
            _np.TrackChanged += () => { if (IsVisible) _ = LoadQueueAsync(1500); };   // Spotify met un instant à changer de titre
            // un message ou « À suivre » agrandit la fenêtre : elle reste collée en bas
            SizeChanged += (s2, e) => Place();
        }

        /// <summary>Fermé il y a un instant : le clic en cours en est sans doute la cause.</summary>
        public bool JustHidden => (DateTime.UtcNow - _hiddenAt).TotalMilliseconds < 400;

        private void OpenMenu()
        {
            // ce même clic sur « … » vient de fermer le menu : ne pas le rouvrir
            if ((DateTime.UtcNow - _menuClosedAt).TotalMilliseconds < 400) return;
            var corner = _menuButton.PointToScreen(new Point(0, 0));   // en pixels
            var end = _menuButton.PointToScreen(new Point(_menuButton.ActualWidth, _menuButton.ActualHeight));
            _menuOpen = true;
            _host.OpenMenu(System.Drawing.Rectangle.FromLTRB((int)corner.X, (int)corner.Y, (int)end.X, (int)end.Y), escaped =>
            {
                _menuOpen = false;
                _menuClosedAt = DateTime.UtcNow;
                if (escaped) { Activate(); return; }
                // clic ailleurs : on se ferme aussi, sauf si ce clic était sur nous
                Dispatcher.BeginInvoke(new Action(() => { if (!IsActive && !_menuOpen) Hide(); }), DispatcherPriority.Background);
            });
        }

        private void ShowMessage(string text)
        {
            _likeMessage.Text = text;
            _likeMessage.Visibility = Visibility.Visible;
            _messageTimer.Stop();
            _messageTimer.Start();
        }

        private void UpdateHeart()
        {
            bool on = _np.Liked == true;
            _heart.Text = on ? "\uEB52" : "\uEB51";
            _heart.Foreground = on ? Ui.Solid(Accent) : Ui.White(0.75);
        }

        private Color Accent => Themes.Current(_np.SceneColors)[0];

        public void RefreshTheme()
        {
            UpdateHeart();
            Refresh();
        }

        private void BuildControls()
        {
            _controlsRow.Children.Clear();
            var m = _np.Media;
            _controlsKey = ControlsKey();
            if (m.CanShuffle)
            {
                _controlsRow.Children.Add(Ui.IconButton("\uE8B1", () => { m.ToggleShuffle(); BuildControls(); }, 13, m.Shuffle));
                _controlsRow.Children.Add(Spacer());
            }
            _controlsRow.Children.Add(Ui.IconButton("\uE892", () => m.Previous(), 16));
            var play = Ui.Clickable(_playIcon, () => { m.PlayPause(); Refresh(); }, 23, Ui.White(), Ui.White(0.85));
            play.Width = 46;
            play.Height = 46;
            play.Margin = new Thickness(10, 0, 10, 0);
            _controlsRow.Children.Add(play);
            _controlsRow.Children.Add(Ui.IconButton("\uE893", () => m.Next(), 16));
            if (m.CanRepeat)
            {
                _controlsRow.Children.Add(Spacer());
                _controlsRow.Children.Add(Ui.IconButton("\uE8EE", () => { m.ToggleRepeat(); BuildControls(); }, 13, m.Repeat));
            }
        }

        /// <summary>Change quand les boutons disponibles changent (autre service).</summary>
        private string ControlsKey()
        {
            var m = _np.Media;
            return $"{m.CanShuffle}{m.CanRepeat}{m.Shuffle}{m.Repeat}";
        }

        private static string StyleName(string style) => Settings.LyricsStyleName(style);

        private static FrameworkElement Spacer() => new Border { Width = 18 };

        private static Border Divider() => new Border { Height = 1, Background = Ui.White(0.1), Margin = new Thickness(0, 14, 0, 10) };

        private static Border FooterLink(string text, Action action)
        {
            var b = Ui.Clickable(Ui.Text(text, 12, FontWeights.Medium, Ui.White(0.65)), action, 6, null, Ui.White(0.08), new Thickness(6, 4, 6, 4));
            b.Margin = new Thickness(0, 0, 4, 0);
            return b;
        }

        private static Border CycleRow(string label, Func<string> value, Action next)
        {
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.Children.Add(Ui.Text(label, 13, FontWeights.Medium));
            var v = Ui.Text(value() + "  ›", 13, FontWeights.SemiBold, Ui.White(0.6));
            Grid.SetColumn(v, 1);
            grid.Children.Add(v);
            return Ui.Clickable(grid, () => { next(); v.Text = value() + "  ›"; }, 8, null, Ui.White(0.06), new Thickness(4, 6, 4, 6));
        }

        public void ShowUpdate(string version)
        {
            _updateBox.Children.Clear();
            if (version == null) { _updateBox.Visibility = Visibility.Collapsed; return; }
            var text = Ui.Text(L.T("Nouvelle version disponible : ") + version, 12, FontWeights.SemiBold, Ui.Solid(Color.FromRgb(48, 209, 88)));
            var progress = Ui.Text("", 11, FontWeights.Normal, Ui.White(0.7));
            var btn = Ui.Pill(L.T("Installer"), () => _host.InstallUpdate(t => progress.Text = t), true, "\uE896");
            btn.Margin = new Thickness(0, 6, 0, 4);
            btn.HorizontalAlignment = HorizontalAlignment.Left;
            _updateBox.Children.Add(text);
            _updateBox.Children.Add(btn);
            _updateBox.Children.Add(progress);
            _updateBox.Visibility = Visibility.Visible;
        }

        public void ShowNear()
        {
            Refresh();
            _screen = ScreenPlace.Mouse;
            Show();
            Place();
            Activate();
            _ = LoadQueueAsync(0);
        }

        private void Place()
        {
            if (_placing || !IsVisible) return;
            _placing = true;
            try { ScreenPlace.PutAtBottom(this, _screen, 12, centered: false); }
            finally { _placing = false; }
        }

        // ── À suivre ───────────────────────────────────────────────

        /// <summary>Les prochains titres de la file Spotify. Une erreur ne montre rien : ce n'est qu'un bonus.</summary>
        private async Task LoadQueueAsync(int delay)
        {
            var track = _np.Media.Track?.Id;
            // rouvert tout de suite sur le même titre : la liste est encore bonne
            if (track != null && track == _queueFor && (DateTime.UtcNow - _queueDate).TotalSeconds < 30) return;
            int id = ++_queueId;
            if (track != _queueFor) _queueBox.Visibility = Visibility.Collapsed;
            _queueFor = null;
            var api = _np.Api;
            if (track == null || !_np.Media.IsSpotify || _np.Media.Demo || api == null || !api.IsConnected || !api.HasAllPermissions) return;
            try
            {
                if (delay > 0) await Task.Delay(delay);
                if (id != _queueId || !IsVisible || api.WaitSeconds > 0) return;
                var next = await api.Queue(QueueLength);
                if (id != _queueId) return;
                ShowQueue(next);
                _queueFor = track;
                _queueDate = DateTime.UtcNow;
            }
            catch (Exception e) { Log.Write("file d'attente : " + e.Message); }
        }

        private void ShowQueue(System.Collections.Generic.List<STrack> tracks)
        {
            _queueBox.Children.Clear();
            if (tracks.Count > 0)
            {
                var title = Ui.Text(L.T("À suivre"), 11, FontWeights.Bold, Ui.White(0.5));
                title.Margin = new Thickness(0, 0, 0, 4);
                _queueBox.Children.Add(title);
            }
            foreach (var t in tracks)
            {
                var row = new Grid { Margin = new Thickness(0, 3, 0, 3) };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.Children.Add(Ui.RemoteImage(t.ImageUrl, 28, 28, 5));
                var names = new StackPanel { Margin = new Thickness(9, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
                names.Children.Add(Ui.Text(t.Name, 12, FontWeights.SemiBold));
                names.Children.Add(Ui.Text(t.Artists, 10, FontWeights.Normal, Ui.White(0.55)));
                Grid.SetColumn(names, 1);
                row.Children.Add(names);
                _queueBox.Children.Add(row);
            }
            _queueBox.Visibility = tracks.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
        }

        private void Refresh()
        {
            var m = _np.Media;
            var t = m.Track;
            _title.Text = t?.Title ?? L.T("Rien en lecture");
            _artist.Text = t?.Artist ?? (m.SourceFound ? m.SourceName : L.T("Aucune app de musique ouverte"));
            var spotifyOnly = m.IsSpotify ? Visibility.Visible : Visibility.Collapsed;
            if (_heartButton != null) _heartButton.Visibility = spotifyOnly;
            if (_searchButton != null) _searchButton.Visibility = spotifyOnly;
            if (!m.IsSpotify) { _queueBox.Visibility = Visibility.Collapsed; _queueFor = null; }
            if (_shareLink != null) _shareLink.Visibility = t != null ? Visibility.Visible : Visibility.Collapsed;
            if (ControlsKey() != _controlsKey) BuildControls();
            _art.Background = _np.Art?.Sharp != null
                ? new ImageBrush(_np.Art.Sharp) { Stretch = Stretch.UniformToFill }
                : (Brush)Ui.White(0.08);
            _playIcon.Text = m.IsPlaying ? "\uE769" : "\uE768";

            double pos = _np.Position, dur = t?.Duration ?? 0;
            _elapsed.Text = Format(pos);
            _total.Text = Format(dur);
            // ActualWidth ne compte pas la marge de la barre : la jauge pleine doit faire toute la largeur
            double width = Math.Max(0, _bar.ActualWidth);
            _barFill.Width = dur > 0 ? Math.Max(4, width * Math.Clamp(pos / dur, 0, 1)) : 4;
            _barFill.Background = Ui.Solid(Accent);
            UpdateHeart();
        }

        private static string Format(double s)
        {
            if (double.IsNaN(s) || s < 0) s = 0;
            return $"{(int)s / 60}:{(int)s % 60:00}";
        }
    }
}
