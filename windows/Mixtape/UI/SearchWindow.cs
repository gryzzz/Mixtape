using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>Recherche par-dessus tout (Alt + Espace) : titres, artistes, albums, playlists.</summary>
    public sealed class SearchWindow : Window
    {
        private readonly AppHost _host;
        private readonly SpotifyApi _api;
        private readonly TextBox _box;
        private readonly ScrollViewer _scroll = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        private readonly Border _toast;
        private readonly TextBlock _toastText;
        private readonly DispatcherTimer _debounce = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(300) };
        private readonly DispatcherTimer _toastTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.2) };
        private readonly Stack<Func<UIElement>> _pages = new Stack<Func<UIElement>>();
        private List<SPlaylist> _playlists;
        private int _searchId;

        /// <summary>Page « Titres likés » : la suite se charge quand on arrive en bas de la liste.</summary>
        private sealed class LikedList
        {
            public List<STrack> Tracks;      // null : première page pas encore reçue
            public int Offset;
            public bool More = true, Loading;
            public string Error;
            public Func<UIElement> Page;
            public StackPanel Rows, Foot;
        }
        private LikedList _liked;

        public SearchWindow(AppHost host)
        {
            _host = host;
            _api = host.Api;
            Title = "Mixtape";
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            ResizeMode = ResizeMode.NoResize;
            Topmost = true;
            ShowInTaskbar = false;
            Width = 720;
            Height = 640;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;

            var grid = new Grid { Margin = new Thickness(20) };
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

            // Champ de recherche
            _box = new TextBox
            {
                FontSize = 22,
                FontFamily = Ui.Body,
                Foreground = Ui.White(),
                CaretBrush = Ui.White(),
                Background = Brushes.Transparent,
                BorderThickness = new Thickness(0),
                VerticalContentAlignment = VerticalAlignment.Center,
            };
            var hint = Ui.Text(L.T("Titres, artistes, albums…"), 22, FontWeights.Normal, Ui.White(0.35));
            hint.IsHitTestVisible = false;
            hint.VerticalAlignment = VerticalAlignment.Center;
            _box.TextChanged += (s, e) =>
            {
                hint.Visibility = _box.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
                _debounce.Stop();
                _debounce.Start();
            };
            _box.KeyDown += (s, e) =>
            {
                if (e.Key == Key.Enter) { _debounce.Stop(); RunSearch(remember: true); }
            };
            var fieldGrid = new Grid();
            fieldGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            fieldGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            var icon = Ui.Icon("\uE721", 18, Ui.White(0.6));
            icon.Margin = new Thickness(0, 0, 12, 0);
            fieldGrid.Children.Add(icon);
            var stack = new Grid();
            stack.Children.Add(hint);
            stack.Children.Add(_box);
            Grid.SetColumn(stack, 1);
            fieldGrid.Children.Add(stack);
            var field = new Border
            {
                Child = fieldGrid,
                Background = Ui.White(0.09),
                CornerRadius = new CornerRadius(14),
                Padding = new Thickness(16, 10, 16, 10),
                Margin = new Thickness(0, 0, 0, 14),
            };
            grid.Children.Add(field);

            Grid.SetRow(_scroll, 1);
            grid.Children.Add(_scroll);

            // Petite notification en bas
            _toastText = Ui.Text("", 12, FontWeights.SemiBold);
            _toast = new Border
            {
                Child = _toastText,
                Background = Ui.Solid(Color.FromRgb(31, 31, 36)),
                CornerRadius = new CornerRadius(16),
                Padding = new Thickness(16, 9, 16, 9),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Bottom,
                Visibility = Visibility.Collapsed,
            };
            Grid.SetRow(_toast, 1);
            grid.Children.Add(_toast);
            _toastTimer.Tick += (s, e) => { _toastTimer.Stop(); _toast.Visibility = Visibility.Collapsed; };

            Content = new Border
            {
                Background = Ui.PanelBrush,
                CornerRadius = new CornerRadius(24),
                BorderBrush = Ui.White(0.12),
                BorderThickness = new Thickness(1),
                Child = grid,
            };

            _scroll.ScrollChanged += (s, e) =>
            {
                var list = _liked;
                if (list?.Tracks == null || list.Error != null || !Shown(list) || _scroll.ViewportHeight <= 0) return;
                if (_scroll.VerticalOffset + _scroll.ViewportHeight > _scroll.ExtentHeight - 500) LoadLiked(list);
            };
            _debounce.Tick += (s, e) => { _debounce.Stop(); RunSearch(remember: false); };
            Deactivated += (s, e) => Hide();
            PreviewKeyDown += (s, e) =>
            {
                if (e.Key != Key.Escape) return;
                e.Handled = true;
                if (_pages.Count > 1) Back();
                else Hide();
            };
        }

        public void Open()
        {
            Show();
            Activate();
            _box.Focus();
            _box.SelectAll();
            if (_pages.Count == 0 || _box.Text.Length == 0) ShowHome();
        }

        // ── Navigation ─────────────────────────────────────────────

        private void ShowPage(Func<UIElement> builder, bool reset)
        {
            if (reset) _pages.Clear();
            _pages.Push(builder);
            _scroll.Content = builder();
            _scroll.ScrollToTop();
        }

        private void Back()
        {
            if (_pages.Count > 1) _pages.Pop();
            _scroll.Content = _pages.Peek()();
            _scroll.ScrollToTop();
        }

        private UIElement BackButton()
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal };
            row.Children.Add(Ui.Icon("\uE72B", 12, Ui.White(0.6)));
            var t = Ui.Text(L.T("Retour"), 13, FontWeights.SemiBold, Ui.White(0.6));
            t.Margin = new Thickness(8, 0, 0, 0);
            row.Children.Add(t);
            var b = Ui.Clickable(row, Back, 8, null, Ui.White(0.08), new Thickness(6, 4, 8, 4));
            b.HorizontalAlignment = HorizontalAlignment.Left;
            b.Margin = new Thickness(0, 0, 0, 12);
            return b;
        }

        // ── Accueil : récents + playlists ──────────────────────────

        private async void ShowHome()
        {
            ShowPage(BuildHome, reset: true);
            if (_api.IsConnected && _playlists == null)
            {
                try { _playlists = await _api.MyPlaylists(); } catch { }   // réseau coupé : on réessaiera à la prochaine ouverture
                if (_pages.Count == 1 && _box.Text.Length == 0) _scroll.Content = BuildHome();
            }
        }

        private UIElement BuildHome()
        {
            var root = new StackPanel();
            root.Children.Add(LikedCard());
            if (!_api.IsConnected)
            {
                root.Children.Add(Ui.Text(L.T("La recherche utilise ton compte Spotify. Connecte-le une seule fois."), 13, FontWeights.Normal, Ui.White(0.7)));
                var b = Ui.Pill(L.T("Connecter Spotify"), () => { Hide(); _host.ShowOnboarding(true); }, true, "\uE71B");
                b.HorizontalAlignment = HorizontalAlignment.Left;
                b.Margin = new Thickness(0, 12, 0, 0);
                root.Children.Add(b);
                return root;
            }
            if (!_api.HasAllPermissions)
                root.Children.Add(Banner(L.T("Reconnecte Spotify pour activer « Ajouter à la file » et tes playlists."), () => _api.Connect()));

            var recents = Settings.Current.RecentSearches;
            if (recents.Count > 0)
            {
                root.Children.Add(Section(L.T("Recherches récentes")));
                var wrap = new WrapPanel();
                foreach (var r in recents)
                {
                    var chip = Ui.Clickable(Ui.Text(r, 12, FontWeights.Medium), () => { _box.Text = r; RunSearch(true); },
                        14, Ui.White(0.1), Ui.White(0.18), new Thickness(12, 6, 12, 6));
                    chip.Margin = new Thickness(0, 0, 8, 8);
                    wrap.Children.Add(chip);
                }
                root.Children.Add(wrap);
            }

            if (_playlists != null && _playlists.Count > 0)
            {
                root.Children.Add(Section(L.T("Tes playlists")));
                var wrap = new WrapPanel();
                foreach (var p in _playlists)
                    wrap.Children.Add(Card(p.ImageUrl, p.Name, p.Owner, 140, false, () => Play(p.Uri)));
                root.Children.Add(wrap);
            }
            else if (recents.Count == 0)
            {
                root.Children.Add(Ui.Text(L.T("Cherche un son, un artiste ou un album."), 13, FontWeights.Normal, Ui.White(0.6)));
            }

            var tip = Ui.Text(L.T("Échap pour fermer · clic droit sur un titre pour plus d'options"), 11, FontWeights.Normal, Ui.White(0.35));
            tip.Margin = new Thickness(0, 14, 0, 0);
            root.Children.Add(tip);
            return root;
        }

        // ── Résultats ──────────────────────────────────────────────

        private async void RunSearch(bool remember)
        {
            var text = _box.Text.Trim();
            // champ vidé : la réponse encore en route ne doit pas remplacer l'accueil
            if (text.Length == 0) { _searchId++; ShowHome(); return; }
            if (!_api.IsConnected) { ShowHome(); return; }
            int id = ++_searchId;
            try
            {
                var results = await _api.Search(text);
                if (id != _searchId) return;
                if (remember) Settings.Current.RememberSearch(text);
                ShowPage(() => BuildResults(results, text), reset: true);
            }
            catch (Exception e)
            {
                if (id == _searchId) ShowPage(() => Ui.Text(e.Message, 13, FontWeights.Normal, Ui.White(0.7)), reset: true);
            }
        }

        private UIElement BuildResults(SearchResults r, string query)
        {
            var root = new StackPanel();
            if (LikedSongs.Matches(query)) root.Children.Add(LikedCard());
            var top = r.Artists.FirstOrDefault();
            if (top != null)
            {
                root.Children.Add(Section(L.T("Meilleur résultat")));
                root.Children.Add(TopArtist(top, query));
            }
            if (r.Tracks.Count > 0)
            {
                root.Children.Add(Section(L.T("Titres")));
                foreach (var t in r.Tracks) root.Children.Add(TrackRow(t, null, () => Settings.Current.RememberSearch(query)));
            }
            if (r.Artists.Count > 1)
            {
                root.Children.Add(Section(L.T("Artistes")));
                var row = new WrapPanel();
                foreach (var a in r.Artists.Skip(1))
                    row.Children.Add(Card(a.ImageUrl, a.Name, "", 96, true, () => { Settings.Current.RememberSearch(query); OpenArtist(a); }));
                root.Children.Add(row);
            }
            if (r.Albums.Count > 0)
            {
                root.Children.Add(Section(L.T("Albums")));
                var row = new WrapPanel();
                foreach (var al in r.Albums)
                    row.Children.Add(Card(al.ImageUrl, al.Name, al.Year, 130, false, () => { Settings.Current.RememberSearch(query); OpenAlbum(al); }));
                root.Children.Add(row);
            }
            if (root.Children.Count == 0)
                root.Children.Add(Ui.Text(L.T("Aucun résultat."), 13, FontWeights.Normal, Ui.White(0.6)));
            return root;
        }

        private UIElement TopArtist(SArtist a, string query)
        {
            var c = _host.AccentColor;
            var grad = new LinearGradientBrush(Color.FromArgb(190, c.R, c.G, c.B), Color.FromArgb(56, c.R, c.G, c.B), 45);
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.Children.Add(Ui.RemoteImage(a.ImageUrl, 120, 120, 14));
            var info = new StackPanel { Margin = new Thickness(16, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
            info.Children.Add(Ui.Text(L.T("ARTISTE"), 10, FontWeights.Bold, Ui.White(0.7)));
            info.Children.Add(Ui.Text(a.Name, 32, FontWeights.Black, Ui.White(), Ui.Condensed));
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 8, 0, 0) };
            buttons.Children.Add(Ui.Pill(L.T("Lecture"), () => Play(a.Uri), true, "\uE768"));
            var shuffle = Ui.Pill(L.T("Aléatoire"), () => Play(a.Uri, shuffle: true), false, "\uE8B1");
            shuffle.Margin = new Thickness(8, 0, 0, 0);
            buttons.Children.Add(shuffle);
            info.Children.Add(buttons);
            Grid.SetColumn(info, 1);
            grid.Children.Add(info);
            var card = Ui.Clickable(grid, () => { Settings.Current.RememberSearch(query); OpenArtist(a); }, 18, grad, grad, new Thickness(14));
            card.Margin = new Thickness(0, 0, 0, 6);
            return card;
        }

        // ── Titres likés ───────────────────────────────────────────

        private UIElement LikedCard()
        {
            var grad = LikedBrush();
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.Children.Add(HeartTile(96));
            var info = new StackPanel { Margin = new Thickness(16, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
            info.Children.Add(Ui.Text(L.T("Titres likés"), 30, FontWeights.Black, Ui.White(), Ui.Condensed));
            if (_api.IsConnected) info.Children.Add(LikedButtons());
            else if (LikedSongs.PageUrl(SourceKey) != null)
                info.Children.Add(Ui.Text(L.T("Ouvrir dans ") + MediaSources.Name(SourceKey), 12, FontWeights.Medium, Ui.White(0.85)));
            Grid.SetColumn(info, 1);
            grid.Children.Add(info);
            var card = Ui.Clickable(grid, OpenLiked, 18, grad, grad, new Thickness(14));
            card.Margin = new Thickness(0, 0, 0, 10);
            return card;
        }

        private string SourceKey => _host.Player?.Media?.SourceKey ?? "";

        private static Brush LikedBrush() =>
            new LinearGradientBrush(Color.FromRgb(92, 60, 210), Color.FromRgb(196, 72, 140), 45);

        private static Border HeartTile(double size)
        {
            return new Border
            {
                Width = size,
                Height = size,
                CornerRadius = new CornerRadius(14),
                Background = Ui.White(0.16),
                Child = Ui.Icon("\uEB52", size * 0.42),
            };
        }

        private StackPanel LikedButtons()
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 8, 0, 0) };
            row.Children.Add(Ui.Pill(L.T("Lecture"), () => PlayLiked(), true, "\uE768"));
            var shuffle = Ui.Pill(L.T("Aléatoire"), () => PlayLiked(shuffle: true), false, "\uE8B1");
            shuffle.Margin = new Thickness(8, 0, 0, 0);
            row.Children.Add(shuffle);
            return row;
        }

        private void OpenLiked()
        {
            if (!_api.IsConnected)
            {
                var url = LikedSongs.PageUrl(SourceKey);
                if (url != null) { Hide(); SpotifyApi.OpenUrl(url); }
                else if (SourceKey == "applemusic" || SourceKey == "itunes" || SourceKey == "deezer")
                    Toast(L.T("Sur Windows, seul Spotify permet de lancer tes titres likés d'ici."), warning: true);
                else Toast(L.T("Spotify n'est pas connecté."), warning: true);
                return;
            }
            var list = new LikedList();
            list.Page = () => BuildLiked(list);
            ShowPage(list.Page, reset: false);
            LoadLiked(list);
        }

        /// <summary>Cette liste est-elle la page à l'écran ?</summary>
        private bool Shown(LikedList list) => _pages.Count > 0 && _pages.Peek() == list.Page;

        /// <summary>Charge les 50 titres suivants. Une erreur garde ceux déjà affichés.</summary>
        private async void LoadLiked(LikedList list)
        {
            if (list.Loading || !list.More) return;
            list.Loading = true;
            list.Error = null;
            FillFoot(list);
            var added = new List<STrack>();
            try
            {
                var (tracks, more) = await _api.LikedPage(list.Offset);
                list.Offset += SpotifyApi.LikedPageSize;
                list.More = more;
                list.Tracks ??= new List<STrack>();
                // un titre liké entre deux pages décale la liste : pas de doublon
                var known = new HashSet<string>(list.Tracks.Select(t => t.Uri));
                added = tracks.Where(t => known.Add(t.Uri)).ToList();
            }
            catch (Exception e) { list.Error = e.Message; }
            list.Loading = false;
            // les lignes s'ajoutent en bas : la position dans la liste ne bouge pas
            foreach (var t in added) AddLiked(list, t);
            FillFoot(list);
        }

        private void AddLiked(LikedList list, STrack t)
        {
            list.Tracks.Add(t);
            list.Rows.Children.Add(TrackRow(t, list.Tracks.Count, null, play: () => PlayLiked(t.Uri)));
        }

        /// <summary>Bas de la liste : chargement, erreur (avec « Réessayer ») ou liste vide.</summary>
        private void FillFoot(LikedList list)
        {
            list.Foot.Children.Clear();
            var note = list.Error ?? (list.Loading ? L.T("Chargement…")
                : list.Tracks != null && list.Tracks.Count == 0 && !list.More ? L.T("Tu n'as pas encore de titres likés.") : null);
            if (note == null) return;
            var text = Ui.Text(note, 12, FontWeights.Normal, Ui.White(0.6));
            text.TextWrapping = TextWrapping.Wrap;
            list.Foot.Children.Add(text);
            if (list.Error == null) return;
            var retry = Ui.Pill(L.T("Réessayer"), () => LoadLiked(list), false, "\uE72C");
            retry.HorizontalAlignment = HorizontalAlignment.Left;
            retry.Margin = new Thickness(0, 8, 0, 0);
            list.Foot.Children.Add(retry);
        }

        private UIElement BuildLiked(LikedList list)
        {
            _liked = list;
            var root = new StackPanel();
            root.Children.Add(BackButton());
            var head = new Grid();
            head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            head.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            head.Children.Add(HeartTile(150));
            var info = new StackPanel { Margin = new Thickness(18, 0, 0, 0), VerticalAlignment = VerticalAlignment.Bottom };
            info.Children.Add(Ui.Text(L.T("Titres likés"), 40, FontWeights.Black, Ui.White(), Ui.Condensed));
            info.Children.Add(LikedButtons());
            Grid.SetColumn(info, 1);
            head.Children.Add(info);
            root.Children.Add(new Border
            {
                Background = LikedBrush(), CornerRadius = new CornerRadius(18), Padding = new Thickness(18),
                Child = head, Margin = new Thickness(0, 0, 0, 10),
            });
            list.Rows = new StackPanel();
            list.Foot = new StackPanel { Margin = new Thickness(0, 8, 0, 8) };
            int i = 1;
            if (list.Tracks != null)
                foreach (var t in list.Tracks) list.Rows.Children.Add(TrackRow(t, i++, null, play: () => PlayLiked(t.Uri)));
            root.Children.Add(list.Rows);
            root.Children.Add(list.Foot);
            FillFoot(list);
            return root;
        }

        private async void PlayLiked(string from = null, bool shuffle = false)
        {
            try { await _api.PlayLiked(from, shuffle); }
            catch (Exception e)
            {
                Toast(e.Message, warning: true);
                // aucun appareil prêt : on ouvre les titres likés dans l'app Spotify
                if (e is SpotifyException s && s.Status == 404) SpotifyApi.OpenUrl("spotify:collection:tracks");
            }
        }

        // ── Pages artiste et album ─────────────────────────────────

        private async void OpenArtist(SArtist artist)
        {
            List<STrack> tracks = null;
            List<SAlbum> albums = null;
            ShowPage(() => BuildArtist(artist, tracks, albums), reset: false);
            try
            {
                var tTask = _api.ArtistTracks(artist);
                var aTask = _api.ArtistAlbums(artist.Id);
                tracks = await tTask;
                albums = await aTask;
            }
            catch { }
            if (_pages.Count > 0) _scroll.Content = _pages.Peek()();
        }

        private UIElement BuildArtist(SArtist a, List<STrack> tracks, List<SAlbum> albums)
        {
            var root = new StackPanel();
            root.Children.Add(BackButton());
            root.Children.Add(HeaderCard(a.ImageUrl, L.T("ARTISTE"), a.Name,
                string.Join(" · ", a.Genres.Take(3)), a.Uri, true));
            if (tracks == null)
            {
                root.Children.Add(Ui.Text(L.T("Chargement…"), 12, FontWeights.Normal, Ui.White(0.5)));
                return root;
            }
            if (tracks.Count > 0)
            {
                root.Children.Add(Section(L.T("Titres populaires")));
                int i = 1;
                foreach (var t in tracks) root.Children.Add(TrackRow(t, i++, null));
            }
            if (albums != null && albums.Count > 0)
            {
                root.Children.Add(Section(L.T("Albums et singles")));
                var wrap = new WrapPanel();
                foreach (var al in albums)
                    wrap.Children.Add(Card(al.ImageUrl, al.Name, al.Year, 130, false, () => OpenAlbum(al)));
                root.Children.Add(wrap);
            }
            return root;
        }

        private async void OpenAlbum(SAlbum album)
        {
            List<STrack> tracks = null;
            ShowPage(() => BuildAlbum(album, tracks), reset: false);
            try { tracks = await _api.AlbumTracks(album); } catch { tracks = new List<STrack>(); }
            if (_pages.Count > 0) _scroll.Content = _pages.Peek()();
        }

        private UIElement BuildAlbum(SAlbum al, List<STrack> tracks)
        {
            var root = new StackPanel();
            root.Children.Add(BackButton());
            var details = string.Join(" · ", new[] { al.Artists, al.Year, tracks != null && tracks.Count > 0 ? tracks.Count + " " + L.T("titres") : "" }
                .Where(x => !string.IsNullOrEmpty(x)));
            root.Children.Add(HeaderCard(al.ImageUrl, (al.Type ?? "album").ToUpperInvariant(), al.Name, details, al.Uri, false));
            if (tracks == null)
            {
                root.Children.Add(Ui.Text(L.T("Chargement…"), 12, FontWeights.Normal, Ui.White(0.5)));
                return root;
            }
            int i = 1;
            foreach (var t in tracks) root.Children.Add(TrackRow(t, i++, null, showImage: false));
            return root;
        }

        private UIElement HeaderCard(string image, string kind, string name, string details, string uri, bool circle)
        {
            var c = _host.AccentColor;
            var grad = new LinearGradientBrush(Color.FromArgb(217, c.R, c.G, c.B), Color.FromArgb(50, c.R, c.G, c.B), 45);
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.Children.Add(Ui.RemoteImage(image, 170, 170, 14, circle));
            var info = new StackPanel { Margin = new Thickness(18, 0, 0, 0), VerticalAlignment = VerticalAlignment.Bottom };
            info.Children.Add(Ui.Text(kind, 10, FontWeights.Bold, Ui.White(0.75)));
            var title = Ui.Text(name, 40, FontWeights.Black, Ui.White(), Ui.Condensed);
            title.TextWrapping = TextWrapping.Wrap;
            info.Children.Add(title);
            if (!string.IsNullOrEmpty(details)) info.Children.Add(Ui.Text(details, 12, FontWeights.Medium, Ui.White(0.85)));
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 10, 0, 0) };
            buttons.Children.Add(Ui.Pill(L.T("Lecture"), () => Play(uri), true, "\uE768"));
            var shuffle = Ui.Pill(L.T("Aléatoire"), () => Play(uri, shuffle: true), false, "\uE8B1");
            shuffle.Margin = new Thickness(8, 0, 0, 0);
            buttons.Children.Add(shuffle);
            info.Children.Add(buttons);
            Grid.SetColumn(info, 1);
            grid.Children.Add(info);
            return new Border { Background = grad, CornerRadius = new CornerRadius(18), Padding = new Thickness(18), Child = grid };
        }

        // ── Éléments ───────────────────────────────────────────────

        private static TextBlock Section(string title)
        {
            var t = Ui.Text(title, 15, FontWeights.Black);
            t.Margin = new Thickness(0, 14, 0, 8);
            return t;
        }

        private UIElement Banner(string text, Action action)
        {
            var c = _host.AccentColor;
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var t = Ui.Text(text, 12, FontWeights.Normal);
            t.TextWrapping = TextWrapping.Wrap;
            t.VerticalAlignment = VerticalAlignment.Center;
            grid.Children.Add(t);
            var b = Ui.Pill(L.T("Reconnecter"), action, true);
            Grid.SetColumn(b, 1);
            grid.Children.Add(b);
            return new Border { Background = Ui.Solid(c, 0.18), CornerRadius = new CornerRadius(10), Padding = new Thickness(10), Child = grid, Margin = new Thickness(0, 0, 0, 6) };
        }

        private UIElement Card(string image, string name, string sub, double size, bool circle, Action click)
        {
            var stack = new StackPanel { Width = size };
            stack.Children.Add(Ui.RemoteImage(image, size, size, 10, circle));
            var n = Ui.Text(name, 12, FontWeights.SemiBold);
            n.Margin = new Thickness(0, 6, 0, 0);
            stack.Children.Add(n);
            if (!string.IsNullOrEmpty(sub)) stack.Children.Add(Ui.Text(sub, 10, FontWeights.Normal, Ui.White(0.55)));
            var b = Ui.Clickable(stack, click, 12, null, Ui.White(0.06), new Thickness(6));
            b.Margin = new Thickness(0, 0, 8, 8);
            return b;
        }

        private UIElement TrackRow(STrack t, int? number, Action before, bool showImage = true, Action play = null)
        {
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            if (number.HasValue)
            {
                var n = Ui.Text(number.Value.ToString(), 12, FontWeights.Bold, Ui.White(0.5));
                n.Width = 24;
                n.VerticalAlignment = VerticalAlignment.Center;
                grid.Children.Add(n);
            }
            if (showImage)
            {
                var img = Ui.RemoteImage(t.ImageUrl, 40, 40, 6);
                img.Margin = new Thickness(0, 0, 10, 0);
                Grid.SetColumn(img, 1);
                grid.Children.Add(img);
            }
            var names = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            names.Children.Add(Ui.Text(t.Name, 13, FontWeights.SemiBold));
            names.Children.Add(Ui.Text(t.Artists, 11, FontWeights.Normal, Ui.White(0.6)));
            Grid.SetColumn(names, 2);
            grid.Children.Add(names);
            var dur = Ui.Text(t.DurationText, 11, FontWeights.Normal, Ui.White(0.5));
            dur.VerticalAlignment = VerticalAlignment.Center;
            dur.Margin = new Thickness(8, 0, 8, 0);
            Grid.SetColumn(dur, 3);
            grid.Children.Add(dur);
            var add = Ui.IconButton("\uE710", () => AddToQueue(t), 12);
            add.ToolTip = L.T("Ajouter à la file d'attente");
            Grid.SetColumn(add, 4);
            grid.Children.Add(add);

            play ??= () => Play(t.Uri, context: t.AlbumUri);
            var row = Ui.Clickable(grid, () => { before?.Invoke(); play(); }, 9, null, Ui.White(0.08), new Thickness(6));
            var menu = new ContextMenu();
            var playItem = new MenuItem { Header = L.T("Lire") };
            playItem.Click += (s, e) => play();
            var queueItem = new MenuItem { Header = L.T("Ajouter à la file d'attente") };
            queueItem.Click += (s, e) => AddToQueue(t);
            menu.Items.Add(playItem);
            menu.Items.Add(queueItem);
            row.ContextMenu = menu;
            return row;
        }

        // ── Actions ────────────────────────────────────────────────

        private async void Play(string uri, string context = null, bool shuffle = false)
        {
            try
            {
                if (shuffle) await _api.SetShuffle(true);
                await _api.Play(uri, context);
            }
            catch (Exception e)
            {
                Toast(e.Message, warning: true);
                // Plan B : on ouvre le lien dans l'app Spotify
                SpotifyApi.OpenUrl(uri);
            }
        }

        private async void AddToQueue(STrack t)
        {
            try
            {
                await _api.AddToQueue(t.Uri);
                Toast(L.T("Ajouté à la file : ") + t.Name);
            }
            catch (SpotifyException e) when (e.Status == 401 || e.Status == 403)
            {
                Toast(L.T("Reconnecte Spotify pour ajouter à la file"), warning: true);
            }
            catch (Exception e)
            {
                Toast(e.Message, warning: true);
            }
        }

        private void Toast(string text, bool warning = false)
        {
            _toastText.Text = (warning ? "⚠  " : "✓  ") + text;
            _toast.Visibility = Visibility.Visible;
            _toastTimer.Stop();
            _toastTimer.Start();
        }
    }
}
