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
            Height = Math.Min(680, ScreenPlace.MouseArea.Height - 16);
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

        private string[] TabNames => new[] { L.T("Apparence"), L.T("Musique"), L.T("Économiseur"), L.T("Général") };

        public void ShowTab(int tab)
        {
            _tab = tab;
            _preview?.Detach();
            _preview = null;

            _sidebar.Children.Clear();
            for (int i = 0; i < TabNames.Length; i++)
            {
                if (i == 2 && !Native.ScreensaverAvailable) continue;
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

        /// <summary>Pastille cliquable avec les deux couleurs d'un thème.</summary>
        private static Border ThemeChip(string theme, bool selected, Action onClick)
        {
            var colors = Themes.ColorsFor(theme, null);
            var grad = new LinearGradientBrush { StartPoint = new Point(0, 0), EndPoint = new Point(1, 1) };
            grad.GradientStops.Add(new GradientStop(colors[0], 0));
            grad.GradientStops.Add(new GradientStop(colors.Length > 1 ? colors[1] : colors[0], 1));
            var dot = new Border
            {
                Width = 34, Height = 34,
                CornerRadius = new CornerRadius(17),
                Background = grad,
                BorderBrush = Ui.White(selected ? 0.95 : 0.15),
                BorderThickness = new Thickness(selected ? 2.5 : 1),
                HorizontalAlignment = HorizontalAlignment.Center,
            };
            var label = Ui.Text(Themes.Title(theme), 11, selected ? FontWeights.Bold : FontWeights.Medium, Ui.White(selected ? 1 : 0.7));
            label.HorizontalAlignment = HorizontalAlignment.Center;
            label.Margin = new Thickness(0, 6, 0, 0);
            var stack = new StackPanel { Width = 92 };
            stack.Children.Add(dot);
            stack.Children.Add(label);
            var b = Ui.Clickable(stack, onClick, 10, null, Ui.White(0.06), new Thickness(4, 6, 4, 6));
            b.Margin = new Thickness(0, 0, 6, 0);
            return b;
        }

        private UIElement Appearance()
        {
            var s = Settings.Current;
            var root = new StackPanel();
            root.Children.Add(Title2(L.T("Apparence")));

            // Aperçu en direct : la vraie scène, réduite
            _preview = new Scene(_host.Player, saver: false) { CoverEnabled = s.CoverEnabled, ClipAllowed = false, Width = 1512, Height = 945 };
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

            // Horloge derrière l'artiste : indisponible en mode léger (carte graphique limitée)
            var depthSwitch = Ui.Switch(L.T("Horloge derrière l'artiste"), () => s.DepthEnabled && !Perf.Light, v =>
            {
                if (Perf.Light) return;
                s.DepthEnabled = v; s.Save(); _host.ApplyDepth(); _preview?.RefreshDepth();
                ShowTab(0);
            });
            if (Perf.Light) { depthSwitch.IsEnabled = false; depthSwitch.Opacity = 0.45; }
            var art = _host.Player.Art;
            TextBlock depthHint = null;
            if (!Perf.Light && s.DepthEnabled && art?.Sharp != null && art.DepthDone && art.Depth == null)
            {
                depthHint = Ui.Text(L.T("Pas d'artiste détouré sur cette pochette : affichage classique."), 11, FontWeights.Normal, Ui.White(0.5));
                depthHint.TextWrapping = TextWrapping.Wrap;
                depthHint.Margin = new Thickness(8, 0, 4, 4);
            }

            var clipFolder = Ui.Pill(L.T("Ouvrir mon dossier de clips"), () => ClipFolder.Open(), false, "\uE8B7");
            clipFolder.HorizontalAlignment = HorizontalAlignment.Left;
            clipFolder.Margin = new Thickness(8, 4, 0, 4);
            var clipHint = Ui.Text(L.T("Mets-y tes vidéos nommées « Artiste - Titre » : Mixtape les lance toute seule sur la bonne chanson."), 11, FontWeights.Normal, Ui.White(0.5));
            clipHint.TextWrapping = TextWrapping.Wrap;
            clipHint.TextTrimming = TextTrimming.None;
            clipHint.Margin = new Thickness(8, 0, 4, 6);

            var aurora = Ui.Switch(L.T("Fond animé"), () => s.AnimatedBackground && !Perf.Light,
                v => { s.AnimatedBackground = v; s.Save(); _host.ApplyAurora(); _preview?.UpdateAurora(); });
            if (Perf.Light) { aurora.IsEnabled = false; aurora.Opacity = 0.45; }

            root.Children.Add(Card(new UIElement[] {
                Ui.Switch(L.T("Fond d'écran Mixtape"), () => s.WallpaperEnabled, v => { s.WallpaperEnabled = v; s.Save(); _host.ApplyWallpaper(); }),
                depthSwitch,
                depthHint ?? (UIElement)new Border(),
                Ui.Switch(L.T("Pochette 3D"), () => s.CoverEnabled, v => { s.CoverEnabled = v; s.Save(); _host.ApplyCover(); if (_preview != null) _preview.CoverEnabled = v; }),
                Ui.Switch(L.T("Halo au rythme des paroles"), () => s.BeatEnabled, v => { s.BeatEnabled = v; s.Save(); }),
                Ui.Switch(L.T("Halo sur les bords"), () => s.EdgeGlow, v => { s.EdgeGlow = v; s.Save(); }),
                Ui.Switch(L.T("Clip en fond"), () => s.ClipEnabled, v => { s.ClipEnabled = v; s.Save(); _host.ApplyClip(); }),
                clipFolder,
                clipHint,
                aurora,
                Ui.Switch(L.T("Emojis avec les paroles"), () => s.EmojisEnabled, v => { s.EmojisEnabled = v; s.Save(); _host.ApplyLyricsStyle(); }) }));

            // Thème de couleur
            var themes = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 10, 0, 0) };
            foreach (var key in Themes.All)
            {
                var k = key;
                themes.Children.Add(ThemeChip(k, s.ColorTheme == k, () =>
                {
                    s.ColorTheme = k;
                    s.Save();
                    _host.ApplyTheme();
                    ShowTab(0);
                }));
            }
            var themeCard = Card(Ui.Text(L.T("Thème de couleur"), 13, FontWeights.SemiBold), themes);
            if (s.ColorTheme == "custom")
            {
                var presets = new WrapPanel { Margin = new Thickness(0, 12, 0, 0) };
                foreach (var hex in Themes.Presets)
                {
                    var h = hex;
                    bool on = string.Equals(s.CustomColor, h, StringComparison.OrdinalIgnoreCase);
                    var dot = new Border
                    {
                        Width = 26, Height = 26,
                        CornerRadius = new CornerRadius(13),
                        Background = Ui.Solid(Themes.Parse(h)),
                        BorderBrush = Ui.White(on ? 0.95 : 0.2),
                        BorderThickness = new Thickness(on ? 2.5 : 1),
                    };
                    var b = Ui.Clickable(dot, () => { s.CustomColor = h; s.Save(); _host.ApplyTheme(); ShowTab(0); }, 15, null, Ui.White(0.08), new Thickness(3));
                    b.Margin = new Thickness(0, 0, 6, 0);
                    presets.Children.Add(b);
                }
                ((StackPanel)themeCard.Child).Children.Add(presets);
            }
            root.Children.Add(themeCard);

            // 6 styles : ils passent à la ligne s'il n'y a pas la place
            var styles = new WrapPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 8, 0, 0) };
            foreach (var key in Settings.LyricsStyles)
            {
                var k = key;
                var choice = Choice(Settings.LyricsStyleName(key), s.LyricsStyle == k, () =>
                {
                    s.LyricsStyle = k;
                    s.Save();
                    _host.ApplyLyricsStyle();
                    ShowTab(0);
                });
                choice.Margin = new Thickness(0, 0, 8, 8);
                styles.Children.Add(choice);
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
            root.Children.Add(LyricsSyncCard());

            root.Children.Add(Card(
                Ui.Switch(L.T("Mode économie"), () => s.EconomyEnabled, v => { s.EconomyEnabled = v; s.Save(); }),
                Note(L.T("Les animations se mettent en pause quand le bureau est caché par des fenêtres, quand une app est en plein écran, ou quand la musique est en pause depuis 5 minutes."))));
            return root;
        }

        // ── Synchronisation des paroles ────────────────────────────

        private Border LyricsSyncCard()
        {
            var s = Settings.Current;
            var header = new DockPanel();
            var value = Ui.Text(LyricsSync.Format(s.LyricsOffset), 12, FontWeights.SemiBold, Ui.White(0.6));
            DockPanel.SetDock(value, Dock.Right);
            header.Children.Add(value);
            header.Children.Add(Ui.Text(L.T("Synchronisation des paroles"), 13, FontWeights.SemiBold));

            var slider = new Slider
            {
                Minimum = LyricsSync.Min,
                Maximum = LyricsSync.Max,
                TickFrequency = 0.1,
                IsSnapToTickEnabled = true,
                SmallChange = 0.1,
                LargeChange = 0.5,
                Value = s.LyricsOffset,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(10, 0, 10, 0),
            };
            slider.ValueChanged += (o, e) =>
            {
                LyricsSync.SetOffset(e.NewValue);
                value.Text = LyricsSync.Format(s.LyricsOffset);
            };
            var row = new DockPanel { Margin = new Thickness(0, 10, 0, 4) };
            var later = Ui.Text(L.T("Plus tard"), 11, FontWeights.Normal, Ui.White(0.6));
            later.VerticalAlignment = VerticalAlignment.Center;
            DockPanel.SetDock(later, Dock.Left);
            var reset = Choice(L.T("Réinitialiser"), false, () => { slider.Value = 0; });
            reset.Margin = new Thickness(8, 0, 0, 0);
            DockPanel.SetDock(reset, Dock.Right);
            var sooner = Ui.Text(L.T("Plus tôt"), 11, FontWeights.Normal, Ui.White(0.6));
            sooner.VerticalAlignment = VerticalAlignment.Center;
            DockPanel.SetDock(sooner, Dock.Right);
            row.Children.Add(later);
            row.Children.Add(reset);
            row.Children.Add(sooner);
            row.Children.Add(slider);

            var card = Card(header, row,
                Note(L.T("Pendant la lecture, Ctrl + Alt + Maj + → avance les paroles du titre en cours de 0,1 s et Ctrl + Alt + Maj + ← les recule. Mixtape s'en souvient pour ce titre.")));
            var stack = (StackPanel)card.Child;
            if (LyricsSync.TrackOffset != 0)
            {
                var trackRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 6) };
                var label = Ui.Text(L.T("Ce titre") + " : " + LyricsSync.Format(LyricsSync.TrackOffset), 12, FontWeights.Medium);
                label.VerticalAlignment = VerticalAlignment.Center;
                label.Margin = new Thickness(0, 0, 10, 0);
                trackRow.Children.Add(label);
                trackRow.Children.Add(Choice(L.T("Réinitialiser"), false, () => { LyricsSync.ResetTrack(); ShowTab(0); }));
                stack.Children.Add(trackRow);
            }
            stack.Children.Add(Ui.Switch(L.T("Compenser le retard de la sortie audio"), () => s.LyricsAutoLatency,
                v => LyricsSync.SetAutoLatency(v)));
            var output = LyricsSync.Output;
            if (output != null)
                stack.Children.Add(Note(L.T("Sortie") + " : " + (string.IsNullOrEmpty(output.Name) ? "—" : output.Name)
                    + " · " + LyricsSync.Format(output.Latency).Replace("+", "")));
            return card;
        }

        // ── Spotify ────────────────────────────────────────────────

        private UIElement Spotify()
        {
            var api = _host.Api;
            var root = new StackPanel();
            root.Children.Add(Title2(L.T("Musique")));

            // Source de la musique : automatique, ou un des services ouverts
            var st = Settings.Current;
            var chosen = string.IsNullOrEmpty(st.Source) ? "auto" : st.Source;
            var keys = new System.Collections.Generic.List<string> { "auto", "spotify" };
            foreach (var k in _host.Player.Media.AvailableSources()) if (!keys.Contains(k)) keys.Add(k);
            if (!keys.Contains(chosen)) keys.Add(chosen);
            var sources = new WrapPanel { Margin = new Thickness(0, 8, 0, 0) };
            foreach (var key in keys)
            {
                var k = key;
                var c = Choice(MediaSources.Name(k), chosen == k, async () =>
                {
                    st.Source = k;
                    st.Save();
                    await _host.Player.Media.ReselectAsync();
                    ShowTab(1);
                });
                c.Margin = new Thickness(0, 0, 8, 8);
                sources.Children.Add(c);
            }
            root.Children.Add(Card(Ui.Text(L.T("Source de la musique"), 13, FontWeights.SemiBold), sources,
                Note(L.T("« Automatique » suit l'app qui joue (Spotify d'abord si rien ne joue). Marche avec toutes les apps qui s'affichent dans les contrôles multimédia de Windows : Spotify, Apple Music, Deezer, TIDAL, Amazon Music, et les lecteurs web (YouTube Music, SoundCloud…) dans Chrome, Edge ou Firefox. Ouvre l'app pour la voir dans la liste.")),
                Note(L.T("La recherche, la file d'attente et « J'aime » ne marchent qu'avec Spotify."))));

            root.Children.Add(Card(
                Ui.Switch(L.T("Mode démo"), () => _host.Player.Media.Demo, async v => await _host.Player.Media.SetDemoAsync(v)),
                Note(L.T("Une chanson inventée tourne en boucle, sans le son : pour voir l'effet sans musique, ou filmer Mixtape sans pochette ni paroles d'un vrai artiste."))));

            var spotifyTitle = Ui.Text("Spotify", 17, FontWeights.Bold);
            spotifyTitle.Margin = new Thickness(0, 6, 0, 8);
            root.Children.Add(spotifyTitle);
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
            var install = Ui.Pill(L.T("Installer l'économiseur"), Native.AskScreensaver, true, "\uE7F4");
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
            if (Distribution.IsStore)
                updateStack.Children.Add(Note(L.T("Le Microsoft Store met Mixtape à jour tout seul.") + " (" + Updater.CurrentText + ")"));
            else if (_host.AvailableUpdate != null)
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
            if (!Distribution.IsStore) updateStack.Children.Add(new Border { Height = 10 });
            if (!Distribution.IsStore) updateStack.Children.Add(Ui.Switch(L.T("Notification à chaque nouvelle version"), () => s.UpdateNotifications, _host.SetUpdateNotifications));
            root.Children.Add(Card(updateStack));

            // Un souci ? Ticket GitHub pré-rempli, relu dans le navigateur avant envoi
            var bugs = new WrapPanel { Margin = new Thickness(0, 8, 0, 0) };
            bugs.Children.Add(Choice(L.T("Signaler un bug"), false, () => _host.ReportBug(BugReport.Kinds.Bug)));
            if (_host.Player.Media.Track != null && _host.Player.Lyrics?.Kind == LyricsKind.Synced)
                bugs.Children.Add(Choice(L.T("Paroles décalées sur ce titre"), false, () => _host.ReportBug(BugReport.Kinds.LyricsOffset)));
            bugs.Children.Add(Choice(L.T("Ouvrir le dossier du journal"), false, () => _host.OpenLogFolder()));
            root.Children.Add(Card(Ui.Text(L.T("Un souci ?"), 13, FontWeights.SemiBold),
                Note(L.T("Ouvre un ticket GitHub déjà rempli (version, système, titre en cours…). Tu le relis dans ton navigateur avant de l'envoyer.")),
                bugs));

            var actions = new WrapPanel();
            actions.Children.Add(Choice(L.T("Revoir l'accueil"), false, () => _host.ShowOnboarding(false)));
            actions.Children.Add(Choice("GitHub", false, () => SpotifyApi.OpenUrl("https://github.com/" + Updater.Repo)));
            actions.Children.Add(Choice(L.T("Désinstaller"), false, () => { Uninstaller.Quit = _host.Quit; if (Uninstaller.ConfirmAndRun()) Close(); }));
            root.Children.Add(Card(actions));
            return root;
        }
    }
}
