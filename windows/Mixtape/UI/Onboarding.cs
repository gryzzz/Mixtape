using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>Écrans d'accueil : guide pas à pas au premier lancement (et « Réglages » ensuite).</summary>
    public sealed class Onboarding : Window
    {
        private readonly AppHost _host;
        private readonly ContentControl _page = new ContentControl();
        private readonly StackPanel _dots = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        private readonly DispatcherTimer _live = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        private int _step;
        private const int StepCount = 5;
        private Action _liveUpdate;

        public Onboarding(AppHost host, bool startAtSpotify)
        {
            _host = host;
            Title = "Mixtape";
            Width = 640;
            Height = 600;
            ResizeMode = ResizeMode.NoResize;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = Ui.Solid(Color.FromRgb(14, 14, 18));
            Foreground = Ui.White();

            var grid = new Grid { Margin = new Thickness(36, 30, 36, 24) };
            grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            grid.Children.Add(_page);
            Grid.SetRow(_dots, 1);
            grid.Children.Add(_dots);
            Content = grid;

            _live.Tick += (s, e) => _liveUpdate?.Invoke();
            _host.Api.StatusChanged += () => Dispatcher.Invoke(() => { if (_step == 2) GoTo(2); });
            Closed += (s, e) =>
            {
                _live.Stop();
                Settings.Current.OnboardingDone = true;
                Settings.Current.Save();
            };
            GoTo(startAtSpotify ? 2 : 0);
        }

        private void GoTo(int step)
        {
            _step = step;
            _liveUpdate = null;
            _page.Content = step switch
            {
                0 => Welcome(),
                1 => SpotifyApp(),
                2 => SpotifyLogin(),
                3 => Screensaver(),
                _ => Done(),
            };
            _dots.Children.Clear();
            for (int i = 0; i < StepCount; i++)
                _dots.Children.Add(new Border
                {
                    Width = i == step ? 22 : 8,
                    Height = 8,
                    CornerRadius = new CornerRadius(4),
                    Margin = new Thickness(3),
                    Background = i == step ? Ui.Solid(_host.AccentColor) : Ui.White(0.2),
                });
            if (_liveUpdate != null) { _liveUpdate(); _live.Start(); } else _live.Stop();
        }

        // ── Pages ──────────────────────────────────────────────────

        private StackPanel Page(string emoji, string title, string text)
        {
            var p = new StackPanel();
            p.Children.Add(Ui.Text(emoji, 46, FontWeights.Normal));
            var t = Ui.Text(title, 30, FontWeights.Black, Ui.White(), Ui.Condensed);
            t.Margin = new Thickness(0, 8, 0, 8);
            t.TextWrapping = TextWrapping.Wrap;
            p.Children.Add(t);
            var body = Ui.Text(text, 14, FontWeights.Normal, Ui.White(0.75));
            body.TextWrapping = TextWrapping.Wrap;
            body.TextTrimming = TextTrimming.None;
            p.Children.Add(body);
            return p;
        }

        private StackPanel Buttons(params UIElement[] items)
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 22, 0, 0) };
            foreach (var i in items)
            {
                if (i is FrameworkElement fe) fe.Margin = new Thickness(0, 0, 10, 0);
                row.Children.Add(i);
            }
            return row;
        }

        private UIElement Welcome()
        {
            var p = Page("🎧", L.T("Bienvenue dans Mixtape"),
                L.T("Mixtape transforme ton bureau en écran d'ambiance pour Spotify : pochette floutée qui bouge, halo de couleur, grosse horloge et paroles qui s'allument mot par mot. Ça prend 1 minute à régler."));
            p.Children.Add(Buttons(Ui.Pill(L.T("Commencer"), () => GoTo(1), true, "\uE72A")));
            return p;
        }

        private UIElement SpotifyApp()
        {
            var p = Page("🎵", L.T("Lance un son dans Spotify"),
                L.T("Mixtape lit ce que joue l'app Spotify de ton PC. Ouvre Spotify et lance n'importe quel morceau."));
            var status = Ui.Text("", 14, FontWeights.SemiBold);
            status.Margin = new Thickness(0, 18, 0, 0);
            p.Children.Add(status);
            _liveUpdate = () =>
            {
                var t = _host.Player.Media.Track;
                if (t != null)
                {
                    status.Text = "✓  " + L.T("Trouvé : ") + t.Title + " — " + t.Artist;
                    status.Foreground = Ui.Solid(Color.FromRgb(48, 209, 88));
                }
                else
                {
                    status.Text = "…  " + L.T("En attente de Spotify");
                    status.Foreground = Ui.White(0.6);
                }
            };
            p.Children.Add(Buttons(
                Ui.Pill(L.T("Ouvrir Spotify"), () => SpotifyApi.OpenUrl("spotify:"), false, "\uE768"),
                Ui.Pill(L.T("Continuer"), () => GoTo(2), true, "\uE72A")));
            return p;
        }

        private UIElement SpotifyLogin()
        {
            var api = _host.Api;
            var p = Page("🔎", L.T("Recherche (facultatif)"),
                L.T("Pour chercher des sons, voir tes playlists et ajouter à la file d'attente, Mixtape doit se connecter à ton compte Spotify Premium. Spotify demande pour ça un « Client ID » gratuit, à créer une seule fois :"));

            var steps = new StackPanel { Margin = new Thickness(0, 12, 0, 0) };
            void Step(string n, string text)
            {
                var t = Ui.Text(n + ".  " + text, 13, FontWeights.Normal, Ui.White(0.85));
                t.TextWrapping = TextWrapping.Wrap;
                t.TextTrimming = TextTrimming.None;
                t.Margin = new Thickness(0, 0, 0, 6);
                steps.Children.Add(t);
            }
            Step("1", L.T("Ouvre developer.spotify.com/dashboard et connecte-toi."));
            Step("2", L.T("« Create app » : nom Mixtape, coche « Web API »."));
            Step("3", L.T("Dans « Redirect URIs », ajoute : ") + SpotifyApi.RedirectUri);
            Step("4", L.T("Enregistre, puis copie le « Client ID » ci-dessous."));
            p.Children.Add(steps);

            var links = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 8) };
            var open = Ui.Pill(L.T("Ouvrir le site Spotify"), () => SpotifyApi.OpenUrl("https://developer.spotify.com/dashboard"), false, "\uE774");
            var copy = Ui.Pill(L.T("Copier l'adresse"), () => Clipboard.SetText(SpotifyApi.RedirectUri), false, "\uE8C8");
            copy.Margin = new Thickness(8, 0, 0, 0);
            links.Children.Add(open);
            links.Children.Add(copy);
            p.Children.Add(links);

            var field = Ui.Field("Client ID");
            field.Text = Settings.Current.SpotifyClientId;
            field.FontFamily = new FontFamily("Consolas");
            p.Children.Add(field);

            var status = Ui.Text(api.Status ?? (api.IsConnected ? L.T("Connecté à Spotify ✓") : L.T("Pas encore connecté")),
                12, FontWeights.Normal, api.IsConnected ? Ui.Solid(Color.FromRgb(48, 209, 88)) : Ui.White(0.6));
            status.Margin = new Thickness(0, 8, 0, 0);
            status.TextWrapping = TextWrapping.Wrap;
            p.Children.Add(status);

            var connect = Ui.Pill(api.IsConnected ? L.T("Reconnecter") : L.T("Connecter"), () =>
            {
                Settings.Current.SpotifyClientId = field.Text.Trim();
                Settings.Current.Save();
                api.Connect();
            }, true, "\uE71B");
            var buttons = Buttons(connect, Ui.Pill(api.IsConnected ? L.T("Continuer") : L.T("Passer"), () => GoTo(3), false, "\uE72A"));
            if (api.IsConnected) buttons.Children.Insert(1, Ui.Pill(L.T("Déconnecter"), () => { api.Disconnect(); GoTo(2); }, false));
            p.Children.Add(buttons);
            return new ScrollViewer { Content = p, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        }

        private UIElement Screensaver()
        {
            var p = Page("🌙", L.T("Économiseur d'écran"),
                L.T("Quand ton PC est inactif, Mixtape peut s'afficher en grand : pochette, halo, horloge et paroles. Windows ouvrira ses réglages pour que tu confirmes."));
            p.Children.Add(Buttons(
                Ui.Pill(L.T("Installer l'économiseur"), () => { Native.InstallScreensaver(); GoTo(4); }, true, "\uE7F4"),
                Ui.Pill(L.T("Passer"), () => GoTo(4), false, "\uE72A")));
            return p;
        }

        private UIElement Done()
        {
            var p = Page("✨", L.T("C'est prêt !"),
                L.T("Le fond d'écran Mixtape est derrière tes icônes. Clique sur l'icône Mixtape près de l'horloge de Windows pour le mini-lecteur et les réglages. Recherche un son n'importe quand avec ") + _host.HotKeyLabel + ".");
            p.Children.Add(Ui.Switch(L.T("Ouvrir au démarrage de Windows"), () => Native.LaunchAtLogin, v => Native.LaunchAtLogin = v));
            p.Children.Add(Buttons(Ui.Pill(L.T("Terminer"), Close, true, "\uE73E")));
            return p;
        }
    }
}
