using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>La fenêtre « Réglages » : onglets + aperçu en direct de la scène.</summary>
    public sealed class SettingsWindow : Window
    {
        private readonly AppHost _host;
        private readonly ContentControl _content = new ContentControl();
        private readonly StackPanel _sidebar = new StackPanel();
        private Scene _preview;
        private int _tab;

        private static readonly string[] Glyphs = { "\uE790", "\uE8D6", "\uE708", "\uE713" };

        public SettingsWindow(AppHost host, int tab = 0)
        {
            _host = host;
            Title = L.T("Réglages") + " — Mixtape";
            Width = 840;
            Height = 680;
            ResizeMode = ResizeMode.CanMinimize;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = Ui.Solid(Color.FromRgb(14, 14, 18));

            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(200) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            var side = new Border { Background = Ui.Solid(Color.FromRgb(22, 22, 27)), Padding = new Thickness(14, 18, 14, 14) };
            var sideRoot = new DockPanel();
            var brand = Ui.Text("Mixtape", 18, FontWeights.Black);
            brand.Margin = new Thickness(8, 0, 0, 16);
            DockPanel.SetDock(brand, Dock.Top);
            sideRoot.Children.Add(brand);
            var version = Ui.Text("Version " + Updater.CurrentText, 10, FontWeights.Normal, Ui.White(0.35));
            version.Margin = new Thickness(8, 0, 0, 0);
            DockPanel.SetDock(version, Dock.Bottom);
            sideRoot.Children.Add(version);
            sideRoot.Children.Add(_sidebar);
            side.Child = sideRoot;
            grid.Children.Add(side);

            var scroll = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Padding = new Thickness(26, 22, 26, 22), Content = _content };
            Grid.SetColumn(scroll, 1);
            grid.Children.Add(scroll);
            Content = grid;

            Closed += (s, e) => _preview?.Detach();
            ShowTab(tab);
        }

        private string[] TabNames => new[] { L.T("Apparence"), "Spotify", L.T("Économiseur"), L.T("Général") };

        public void ShowTab(int tab)
        {
            _tab = tab;
            _preview?.Detach();
            _preview = null;

            _sidebar.Children.Clear();
            for (int i = 0; i < TabNames.Length; i++)
            {
                int index = i;
                var row = new StackPanel { Orientation = Orientation.Horizontal };
                var icon = Ui.Icon(Glyphs[i], 14);
                icon.Margin = new Thickness(0, 0, 10, 0);
                row.Children.Add(icon);
                row.Children.Add(Ui.Text(TabNames[i], 13, FontWeights.SemiBold));
                var b = Ui.Clickable(row, () => ShowTab(index), 8,
                    i == tab ? Ui.Solid(_host.AccentColor, 0.35) : null, Ui.White(0.08), new Thickness(10, 8, 10, 8));
                b.Margin = new Thickness(0, 0, 0, 4);
                _sidebar.Children.Add(b);
            }

            _content.Content = tab switch
            {
                0 => Appearance(),
                1 => Spotify(),
                2 => Screensaver(),
                _ => General(),
            };
        }

        // ── Éléments ───────────────────────────────────────────────

        private static TextBlock Title2(string text)
        {
            var t = Ui.Text(text, 26, FontWeights.Black);
            t.Margin = new Thickness(0, 0, 0, 14);
            return t;
        }

        private static TextBlock Note(string text)
        {
            var t = Ui.Text(text, 12, FontWeights.Normal, Ui.White(0.6));
            t.TextWrapping = TextWrapping.Wrap;
            t.TextTrimming = TextTrimming.None;
            t.Margin = new Thickness(0, 4, 0, 4);
            return t;
        }

        private static Border Card(params UIElement[] items)
        {
            var stack = new StackPanel();
            foreach (var i in items) stack.Children.Add(i);
            return new Border
            {
                Child = stack,
                Background = Ui.White(0.05),
                CornerRadius = new CornerRadius(14),
                Padding = new Thickness(14),
                Margin = new Thickness(0, 0, 0, 14),
            };
        }

        private Border Choice(string label, bool selected, Action click)
        {
            var b = Ui.Clickable(Ui.Text(label, 12, FontWeights.SemiBold, selected ? Ui.Black() : Ui.White()), click, 14,
                selected ? Ui.White() : Ui.White(0.1), selected ? Ui.White(0.85) : Ui.White(0.18), new Thickness(14, 7, 14, 7));
            b.Margin = new Thickness(0, 0, 8, 0);
            return b;
        }

        // ── Apparence ──────────────────────────────────────────────

        private UIElement Appearance()
        {
            var s = Settings.Current;
            var root = new StackPanel();
            root.Children.Add(Title2(L.T("Apparence")));

            // Aperçu en direct : la vraie scène, réduite
            _preview = new Scene(_host.Player, saver: false) { CoverEnabled = s.CoverEnabled, Width = 1512, Height = 945 };
            var badge = Ui.Text(L.T("Aperçu en direct"), 10, FontWeights.Bold);
            var badgeBox = new Border { Child = badge, Background = Ui.Black(0.5), CornerRadius = new CornerRadius(8), Padding = new Thickness(8, 3, 8, 3), Margin = new Thickness(10), HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
            var previewGrid = new Grid();
            previewGrid.Children.Add(new Viewbox { Child = _preview, Stretch = Stretch.Uniform });
            previewGrid.Children.Add(badgeBox);
            root.Children.Add(new Border
            {
                Width = 560,
                Height = 350,
                CornerRadius = new CornerRadius(14),
                ClipToBounds = true,
                BorderBrush = Ui.White(0.12),
                BorderThickness = new Thickness(1),
                HorizontalAlignment = HorizontalAlignment.Left,
                Margin = new Thickness(0, 0, 0, 14),
                Child = previewGrid,
            });

            root.Children.Add(Card(
                Ui.Switch(L.T("Fond d'écran Mixtape"), () => s.WallpaperEnabled, v => { s.WallpaperEnabled = v; s.Save(); _host.ApplyWallpaper(); }),
                Ui.Switch(L.T("Pochette 3D"), () => s.CoverEnabled, v => { s.CoverEnabled = v; s.Save(); _host.ApplyCover(); if (_preview != null) _preview.CoverEnabled = v; }),
                Ui.Switch(L.T("Halo au rythme du son"), () => s.BeatEnabled, v => { s.BeatEnabled = v; s.Save(); })));

            var styles = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 8, 0, 0) };
            foreach (var (key, label) in new[] { ("giant", L.T("Mots géants")), ("karaoke", L.T("Karaoké")), ("minimal", L.T("Discret")) })
            {
                var k = key;
                styles.Children.Add(Choice(label, s.LyricsStyle == k, () =>
                {
                    s.LyricsStyle = k;
                    s.Save();
                    _host.ApplyLyricsStyle();
                    ShowTab(0);
                }));
            }
            var styleCard = Card(Ui.Text(L.T("Style des paroles"), 13, FontWeights.SemiBold), styles);

            var screens = System.Windows.Forms.Screen.AllScreens;
            if (screens.Length > 1)
            {
                var screenRow = new WrapPanel { Margin = new Thickness(0, 8, 0, 0) };
                for (int i = 0; i < screens.Length; i++)
                {
                    int index = i;
                    screenRow.Children.Add(Choice(L.T("Écran") + " " + (i + 1), Math.Min(s.ScreenIndex, screens.Length - 1) == i, () =>
                    {
                        s.ScreenIndex = index;
                        s.Save();
                        _host.ApplyWallpaper(true);
                        ShowTab(0);
                    }));
                }
                ((StackPanel)styleCard.Child).Children.Add(new Border { Height = 12 });
                ((StackPanel)styleCard.Child).Children.Add(Ui.Text(L.T("Écran"), 13, FontWeights.SemiBold));
                ((StackPanel)styleCard.Child).Children.Add(screenRow);
            }
            root.Children.Add(styleCard);

            root.Children.Add(Card(
                Ui.Switch(L.T("Mode économie"), () => s.EconomyEnabled, v => { s.EconomyEnabled = v; s.Save(); }),
                Note(L.T("Les animations se mettent en pause quand le bureau est caché par des fenêtres, quand une app est en plein écran, ou quand Spotify est en pause depuis 5 minutes."))));
            return root;
        }

        // ── Spotify ────────────────────────────────────────────────

        private UIElement Spotify()
        {
            var api = _host.Api;
            var root = new StackPanel();
            root.Children.Add(Title2("Spotify"));
            root.Children.Add(Note(L.T("Pour chercher des sons, voir tes playlists et ajouter à la file d'attente, Mixtape doit se connecter à ton compte Spotify Premium. Spotify demande pour ça un « Client ID » gratuit, à créer une seule fois :")));
            var status = Ui.Text(api.IsConnected ? L.T("Connecté à Spotify ✓") : L.T("Pas encore connecté"), 13, FontWeights.SemiBold,
                api.IsConnected ? Ui.Solid(Color.FromRgb(48, 209, 88)) : Ui.White(0.7));
            var configure = Ui.Pill(api.IsConnected ? L.T("Reconnecter") : L.T("Connecter Spotify"), () => _host.ShowOnboarding(true), true, "\uE71B");
            configure.HorizontalAlignment = HorizontalAlignment.Left;
            configure.Margin = new Thickness(0, 10, 0, 0);
            var card = Card(status, configure);
            if (api.IsConnected)
            {
                var disconnect = Ui.Pill(L.T("Déconnecter"), () => { api.Disconnect(); ShowTab(1); }, false);
                disconnect.HorizontalAlignment = HorizontalAlignment.Left;
                disconnect.Margin = new Thickness(0, 8, 0, 0);
                ((StackPanel)card.Child).Children.Add(disconnect);
            }
            root.Children.Add(card);
            return root;
        }

        // ── Économiseur ────────────────────────────────────────────

        private UIElement Screensaver()
        {
            var root = new StackPanel();
            root.Children.Add(Title2(L.T("Économiseur d'écran")));
            root.Children.Add(Note(L.T("Quand ton PC est inactif, Mixtape peut s'afficher en grand : pochette, halo, horloge et paroles. Windows ouvrira ses réglages pour que tu confirmes.")));
            var install = Ui.Pill(L.T("Installer l'économiseur"), () => Native.InstallScreensaver(), true, "\uE7F4");
            install.HorizontalAlignment = HorizontalAlignment.Left;
            root.Children.Add(Card(install));
            return root;
        }

        // ── Général ────────────────────────────────────────────────

        private UIElement General()
        {
            var s = Settings.Current;
            var root = new StackPanel();
            root.Children.Add(Title2(L.T("Général")));

            var langs = new WrapPanel { Margin = new Thickness(0, 8, 0, 0) };
            foreach (var code in new[] { "auto", "fr", "en", "nl" })
            {
                var c = code;
                langs.Children.Add(Choice(L.LanguageName(c), s.Language == c, () =>
                {
                    if (s.Language == c) return;
                    s.Language = c;
                    s.Save();
                    _host.Restart();
                }));
            }
            root.Children.Add(Card(Ui.Text(L.T("Langue"), 13, FontWeights.SemiBold), langs,
                new Border { Height = 10 },
                Ui.Switch(L.T("Ouvrir au démarrage de Windows"), () => Native.LaunchAtLogin, v => Native.LaunchAtLogin = v)));

            // Mises à jour
            var updateStack = new StackPanel();
            updateStack.Children.Add(Ui.Text(L.T("Mises à jour"), 13, FontWeights.SemiBold));
            if (_host.AvailableUpdate != null)
            {
                updateStack.Children.Add(Ui.Text(L.T("Nouvelle version disponible : ") + _host.AvailableUpdate, 12, FontWeights.SemiBold, Ui.Solid(Color.FromRgb(48, 209, 88))));
                var progress = Ui.Text("", 12, FontWeights.Normal, Ui.White(0.7));
                var install = Ui.Pill(L.T("Installer"), () => _host.InstallUpdate(t => progress.Text = t), true, "\uE896");
                install.HorizontalAlignment = HorizontalAlignment.Left;
                install.Margin = new Thickness(0, 8, 0, 4);
                updateStack.Children.Add(install);
                updateStack.Children.Add(progress);
            }
            else
            {
                updateStack.Children.Add(Note(L.T("Mixtape est à jour.") + " (" + Updater.CurrentText + ")"));
                var check = Ui.Pill(L.T("Vérifier maintenant"), async () => { await _host.CheckUpdateNow(); ShowTab(3); }, false, "\uE72C");
                check.HorizontalAlignment = HorizontalAlignment.Left;
                updateStack.Children.Add(check);
            }
            root.Children.Add(Card(updateStack));

            var actions = new WrapPanel();
            actions.Children.Add(Choice(L.T("Revoir l'accueil"), false, () => _host.ShowOnboarding(false)));
            actions.Children.Add(Choice("GitHub", false, () => SpotifyApi.OpenUrl("https://github.com/" + Updater.Repo)));
            actions.Children.Add(Choice(L.T("Désinstaller"), false, () => { Close(); _host.AskUninstall(); }));
            root.Children.Add(Card(actions));
            return root;
        }
    }
}
