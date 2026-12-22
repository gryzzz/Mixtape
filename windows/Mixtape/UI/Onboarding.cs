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
        // Accueil en 2 écrans (bienvenue + c'est prêt) ; la recherche (2) est un bonus
        private const int StepCount = 2;
        private Action _liveUpdate;

        public Onboarding(AppHost host, bool startAtSpotify)
        {
            _host = host;
            Title = "Mixtape";
            Width = 640;
            Height = Math.Min(600, ScreenPlace.MouseArea.Height - 16);
            ResizeMode = ResizeMode.NoResize;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = Ui.Solid(Color.FromRgb(14, 14, 18));
            Foreground = Ui.White();

            var grid = new Grid { Margin = new Thickness(36, 30, 36, 24) };
            grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            grid.Children.Add(new ScrollViewer { Content = _page, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false });
            Grid.SetRow(_dots, 1);
            grid.Children.Add(_dots);
            Content = grid;

            _live.Tick += (s, e) => _liveUpdate?.Invoke();
            Action onStatus = () => Dispatcher.Invoke(() => { if (_step == 2) GoTo(2); });
            _host.Api.StatusChanged += onStatus;
            Closed += (s, e) =>
            {
                // sinon la fenêtre fermée reste abonnée (et en mémoire) pour toujours
                _host.Api.StatusChanged -= onStatus;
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
                0 => SpotifyApp(),
                2 => SpotifyLogin(),
                _ => Done(),
            };
            _dots.Children.Clear();
            for (int i = 0; i < (step < StepCount ? StepCount : 0); i++)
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

        private UIElement SpotifyApp()
        {
            var p = Page("🎧", L.T("Bienvenue dans Mixtape"),
                L.T("Ton bureau devient un écran d'ambiance pour ta musique : pochette, halo, horloge et paroles mot par mot. Lance juste un morceau dans Spotify, Apple Music, Deezer, TIDAL, Amazon Music ou un lecteur web."));
            var status = Ui.Text("", 14, FontWeights.SemiBold);
            status.Margin = new Thickness(0, 18, 0, 0);
            p.Children.Add(status);
            _liveUpdate = () =>
            {
                var t = _host.Player.Media.Track;
                if (t != null)
                {
                    status.Text = "✓  " + L.T("Trouvé : ") + t.Title + (string.IsNullOrWhiteSpace(t.Artist) ? "" : " — " + t.Artist);
                    status.Foreground = Ui.Solid(Color.FromRgb(48, 209, 88));
                }
                else
                {
                    status.Text = "…  " + L.T("En attente de musique");
                    status.Foreground = Ui.White(0.6);
                }
            };
            p.Children.Add(Buttons(
                Ui.Pill(L.T("Ouvrir Spotify"), () => SpotifyApi.OpenUrl("spotify:"), false, "\uE768"),
                Ui.Pill(L.T("Voir la démo"), async () => await _host.Player.Media.SetDemoAsync(true), false, "\uE734"),
                Ui.Pill(L.T("Continuer"), () => GoTo(1), true, "\uE72A")));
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
            var copy = Ui.Pill(L.T("Copier l'adresse"), () =>
            {
                // le presse-papiers peut être occupé par une autre app : pas de plantage pour ça
                try { Clipboard.SetText(SpotifyApi.RedirectUri); } catch { }
            }, false, "\uE8C8");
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
            var buttons = Buttons(connect, Ui.Pill(L.T("Retour"), () => GoTo(1), false, "\uE72A"));
            if (api.IsConnected) buttons.Children.Insert(1, Ui.Pill(L.T("Déconnecter"), () => { api.Disconnect(); GoTo(2); }, false));
            p.Children.Add(buttons);
            return p;
        }

        private UIElement Done()
        {
            var p = Page("✨", L.T("C'est prêt !"),
                L.T("Le fond d'écran Mixtape est derrière tes icônes. Clic gauche sur l'icône Mixtape près de l'horloge pour le mini-lecteur, clic droit pour tout changer. Recherche un son avec ") + _host.HotKeyLabel + ".");
            p.Children.Add(Ui.Switch(L.T("Ouvrir au démarrage de Windows"), () => Native.LaunchAtLogin, v => Native.LaunchAtLogin = v));
            var option = Ui.Text(L.T("En option"), 12, FontWeights.Bold, Ui.White(0.6));
            option.Margin = new Thickness(0, 18, 0, 0);
            p.Children.Add(option);
            var extras = Buttons(Ui.Pill(_host.Api.IsConnected ? L.T("Recherche activée ✓") : L.T("Activer la recherche"), () => GoTo(2), false, "\uE721"));
            if (Native.ScreensaverAvailable)
            {
                var saver = Ui.Pill(L.T("Économiseur d'écran"), Native.AskScreensaver, false, "\uE7F4");
                saver.Margin = new Thickness(0, 0, 10, 0);
                extras.Children.Insert(0, saver);
            }
            p.Children.Add(extras);
            p.Children.Add(Buttons(Ui.Pill(L.T("Terminer"), Close, true, "\uE73E")));
            return p;
        }
    }
}
