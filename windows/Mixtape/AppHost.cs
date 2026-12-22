using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Mixtape.Core;
using Mixtape.UI;
using Forms = System.Windows.Forms;

namespace Mixtape
{
    /// <summary>Chef d'orchestre de l'app : icône près de l'horloge, fond d'écran, recherche, raccourci.</summary>
    public sealed class AppHost
    {
        public SpotifyApi Api { get; } = new SpotifyApi();
        public NowPlaying Player { get; }
        public string HotKeyLabel { get; private set; } = "Alt + Espace";

        private Forms.NotifyIcon _tray;
        private WallpaperWindow _wallpaper;
        private MiniPlayer _mini;
        private SearchWindow _search;
        private Onboarding _onboarding;
        private SettingsWindow _settings;
        private readonly DispatcherTimer _economyTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2) };
        private DateTime? _pausedSince;
        private bool _installing;
        private HwndSource _hotkeyWindow;
        private string _availableUpdate;
        /// <summary>Ce qui a été écouté, gardé sur ce PC (« Ta rétro »)</summary>
        public ListeningLog Listening { get; } = new ListeningLog();
        private readonly DispatcherTimer _retroTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        private RetroWindow _retro;
        private readonly DispatcherTimer _updateTimer = new DispatcherTimer { Interval = TimeSpan.FromHours(1) };
        private Action _balloonAction;
        private TrayMenu _menu;

        public AppHost()
        {
            Player = new NowPlaying(Api);
        }

        // Couleur d'accent selon le thème choisi (comme le fond d'écran et le mini-lecteur)
        public Color AccentColor => Themes.Current(Player.SceneColors)[0];

        public async void Start()
        {
            EmojiWords.SetBlocked(Settings.Current.EmojiBlocked);
            Uninstaller.Quit = Quit;   // mise à jour ou désinstallation : l'icône près de l'horloge part aussi
            SetupTray();
            SetupHotKey();
            ListenForSecondLaunch();
            try { await Player.StartAsync(); }
            catch (Exception e) { Log.Error("démarrage du lecteur", e); }
            try { ApplyWallpaper(); }
            catch (Exception e) { Log.Error("fond d'écran", e); }
            // Écran branché / débranché ou résolution changée : on replace le fond d'écran
            Microsoft.Win32.SystemEvents.DisplaySettingsChanged += (s, e) =>
                Application.Current?.Dispatcher.BeginInvoke(new Action(() =>
                {
                    // même si le fond d'écran manque : une création ratée (aucun écran un instant) se répare ici
                    try { if (Settings.Current.WallpaperEnabled) ApplyWallpaper(true); }
                    catch (Exception ex) { Log.Error("changement d'écran", ex); }
                }));
            _ = Task.Run(Native.RefreshScreensaver);
            _ = Task.Run(MusicVideoService.CleanLeftovers);

            if (Environment.GetCommandLineArgs().Contains("--demo")) await Player.Media.SetDemoAsync(true);
            if (!Settings.Current.OnboardingDone)
            {
                ShowOnboarding(false);
                // une fois l'accueil fermé : montrer où retrouver Mixtape (Windows cache les nouvelles icônes)
                _onboarding.Closed += (s, e) => ShowTrayHint();
            }

            _retroTimer.Tick += (s, e) => CountListening();
            _retroTimer.Start();
            _economyTimer.Tick += (s, e) => CheckEconomy();
            _economyTimer.Start();

            _updateTimer.Tick += async (s, e) => await CheckUpdate();
            _updateTimer.Start();
            await CheckUpdate();
        }

        /// <summary>Mixtape relancée (Bureau, menu Démarrer) alors qu'elle tourne déjà : le mini-lecteur s'ouvre.</summary>
        private void ListenForSecondLaunch()
        {
            try
            {
                var signal = new System.Threading.EventWaitHandle(false, System.Threading.EventResetMode.AutoReset, Program.SecondLaunchSignal);
                var thread = new System.Threading.Thread(() =>
                {
                    while (true)
                    {
                        signal.WaitOne();
                        Application.Current?.Dispatcher.BeginInvoke(new Action(() =>
                        {
                            if (_wallpaper == null || !_wallpaper.Attached) ApplyWallpaper(true);
                            // premier lancement pas fini : c'est cette fenêtre-là qu'on cherche
                            if (_onboarding != null && _onboarding.IsVisible) _onboarding.Activate();
                            else ShowMini();
                        }));
                    }
                }) { IsBackground = true, Name = "Mixtape second launch" };
                thread.Start();
            }
            catch (Exception e) { Log.Error("second lancement", e); }
        }

        // ── Icône près de l'horloge ────────────────────────────────

        private void SetupTray()
        {
            // La petite image du .ico (16 px, M simplifié) plutôt que l'icône 32 px réduite : plus nette
            System.Drawing.Icon icon = null;
            try
            {
                var res = Application.GetResourceStream(new Uri("pack://application:,,,/mixtape.ico"));
                if (res != null)
                    using (var s = res.Stream) icon = new System.Drawing.Icon(s, Forms.SystemInformation.SmallIconSize);
            }
            catch { }
            if (icon == null)
                try { icon = System.Drawing.Icon.ExtractAssociatedIcon(Environment.ProcessPath); } catch { }
            _tray = new Forms.NotifyIcon
            {
                Icon = icon ?? System.Drawing.SystemIcons.Application,
                Text = "Mixtape",
                Visible = true,
            };
            // Clic sur la notification : l'action liée au dernier message (ex. ouvrir le dossier de l'image)
            _tray.BalloonTipClicked += (s, e) => { var a = _balloonAction; _balloonAction = null; a?.Invoke(); };
            _tray.MouseClick += (s, e) =>
            {
                if (e.Button == Forms.MouseButtons.Left) ToggleMini();
                else if (e.Button == Forms.MouseButtons.Right) OpenMenu();
            };
        }

        /// <summary>Premier lancement : où se trouve l'icône.</summary>
        private void ShowTrayHint()
        {
            if (_tray == null || !_tray.Visible) return;   // Mixtape est en train de se fermer
            _balloonAction = ShowMini;
            _tray.ShowBalloonTip(10000, L.T("Mixtape est près de l'horloge"),
                L.T("Clique sur la flèche ^ près de l'horloge, puis sur l'icône Mixtape. Glisse-la sur la barre pour la garder visible."),
                Forms.ToolTipIcon.Info);
        }

        /// <summary>Le menu Mixtape, au même endroit que la souris (ou près d'un bouton : `anchor`, en pixels).</summary>
        public void OpenMenu(System.Drawing.Rectangle? anchor = null, Action<bool> closed = null)
        {
            _menu?.Dismiss();
            var menu = new TrayMenu(BuildMenu, anchor ?? new System.Drawing.Rectangle(Forms.Cursor.Position, System.Drawing.Size.Empty), closed);
            _menu = menu;
            // fermé, il ne reste rien en mémoire
            menu.Closed += (s, e) => { if (_menu == menu) _menu = null; };
            menu.Open();
        }

        private void ToggleMini()
        {
            if (_mini != null && _mini.IsVisible) _mini.Hide();
            // ce même clic sur l'icône vient de le fermer (il a perdu le premier plan) : ne pas le rouvrir
            else if (_mini == null || !_mini.JustHidden) ShowMini();
        }

        public void ShowMini()
        {
            _mini ??= new MiniPlayer(this);
            _mini.ShowUpdate(_availableUpdate);
            _mini.ShowNear();
        }

        // ── Raccourci clavier global ───────────────────────────────

        private const int HotKeyId = 0x4D58;
        // Ctrl + Alt + Maj + → / ← : paroles du titre en cours 0,1 s plus tôt / plus tard
        private const int LyricsLaterId = 0x4D59, LyricsSoonerId = 0x4D5A;
        private const int FullScreenId = 0x4D5B;
        private const int LyricsWindowId = 0x4D5C;   // Ctrl + Alt + Maj + L
        private LyricsWindow _lyrics;
        private SaverWindow _full;

        private void SetupHotKey()
        {
            var p = new HwndSourceParameters("MixtapeHotKey") { Width = 0, Height = 0, WindowStyle = 0 };
            _hotkeyWindow = new HwndSource(p);
            _hotkeyWindow.AddHook(HotKeyHook);
            const uint MOD_ALT = 0x1, MOD_CONTROL = 0x2, MOD_NOREPEAT = 0x4000, VK_SPACE = 0x20;
            if (Native.RegisterHotKey(_hotkeyWindow.Handle, HotKeyId, MOD_ALT | MOD_NOREPEAT, VK_SPACE))
            {
                HotKeyLabel = "Alt + " + L.T("Espace");
            }
            else if (Native.RegisterHotKey(_hotkeyWindow.Handle, HotKeyId, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, VK_SPACE))
            {
                // Alt + Espace déjà pris (PowerToys Run…) : plan B
                HotKeyLabel = "Ctrl + Alt + " + L.T("Espace");
            }
            const uint MOD_SHIFT = 0x4, VK_LEFT = 0x25, VK_RIGHT = 0x27;
            Native.RegisterHotKey(_hotkeyWindow.Handle, LyricsSoonerId, MOD_CONTROL | MOD_ALT | MOD_SHIFT | MOD_NOREPEAT, VK_RIGHT);
            Native.RegisterHotKey(_hotkeyWindow.Handle, LyricsLaterId, MOD_CONTROL | MOD_ALT | MOD_SHIFT | MOD_NOREPEAT, VK_LEFT);
            const uint VK_F = 0x46;
            Native.RegisterHotKey(_hotkeyWindow.Handle, FullScreenId, MOD_CONTROL | MOD_ALT | MOD_SHIFT | MOD_NOREPEAT, VK_F);
            const uint VK_L = 0x4C;
            Native.RegisterHotKey(_hotkeyWindow.Handle, LyricsWindowId, MOD_CONTROL | MOD_ALT | MOD_SHIFT | MOD_NOREPEAT, VK_L);
        }

        /// <summary>Fenêtre « Toutes les paroles » : l'ouvre, ou la ferme si elle est ouverte.</summary>
        public void ToggleLyrics()
        {
            if (_lyrics != null) { _lyrics.Close(); return; }
            if (_full != null) ToggleFullScreen();   // sinon la fenêtre resterait cachée derrière
            _lyrics = new LyricsWindow(Player);
            _lyrics.Closed += (s, e) => _lyrics = null;
            _lyrics.Show();
        }

        /// <summary>Plein écran : Mixtape par-dessus tout, barre des tâches comprise. Échap pour sortir.</summary>
        public void ToggleFullScreen()
        {
            if (_full != null) { _full.Close(); _full = null; return; }
            var screens = Forms.Screen.AllScreens;
            int i = Settings.Current.ScreenIndex;
            var screen = i >= 0 && i < screens.Length ? screens[i] : Forms.Screen.PrimaryScreen;
            _full = new SaverWindow(Player, screen, true, immersive: true);
            _full.Closed += (s, e) => _full = null;
            _full.Show();
            _full.Activate();
        }

        /// <summary>Recule ou avance les paroles du titre en cours (mémorisé pour ce titre).</summary>
        private void NudgeLyrics(double delta)
        {
            if (Player.Lyrics?.Kind != LyricsKind.Synced) return;
            LyricsSync.Nudge(delta);
            SyncToast.Flash(L.T("Paroles de ce titre") + " : " + LyricsSync.Format(LyricsSync.TrackOffset));
        }

        private IntPtr HotKeyHook(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
        {
            const int WM_HOTKEY = 0x0312;
            if (msg == WM_HOTKEY && wParam.ToInt32() == FullScreenId)
            {
                ToggleFullScreen();
                handled = true;
            }
            else if (msg == WM_HOTKEY && wParam.ToInt32() == LyricsWindowId)
            {
                ToggleLyrics();
                handled = true;
            }
            else if (msg == WM_HOTKEY && (wParam.ToInt32() == LyricsSoonerId || wParam.ToInt32() == LyricsLaterId))
            {
                NudgeLyrics(wParam.ToInt32() == LyricsSoonerId ? 0.1 : -0.1);
                handled = true;
            }
            else if (msg == WM_HOTKEY && wParam.ToInt32() == HotKeyId)
            {
                if (_search != null && _search.IsVisible) _search.Hide();
                // La recherche passe par l'API Spotify : sinon, le mini-lecteur
                else if (Player.Media.IsSpotify) ShowSearch();
                else ToggleMini();
                handled = true;
            }
            return IntPtr.Zero;
        }

        // ── Fenêtres ───────────────────────────────────────────────

        public void ShowSearch()
        {
            _search ??= new SearchWindow(this);
            _search.Open();
        }

        public void ShowSettings(int tab = 0)
        {
            if (_settings != null && _settings.IsVisible)
            {
                _settings.ShowTab(tab);
                _settings.Activate();
                return;
            }
            _settings = new SettingsWindow(this, tab);
            _settings.Show();
            _settings.Activate();
        }

        // ── Mode économie ──────────────────────────────────────────

        /// <summary>Fige la scène quand le bureau est caché, en plein écran, ou après 5 min de pause.</summary>
        private void CheckEconomy()
        {
            if (_wallpaper == null) return;
            var s = Settings.Current;
            if (Player.Media.IsPlaying) _pausedSince = null;
            else if (_pausedSince == null) _pausedSince = DateTime.UtcNow;
            bool pausedLong = _pausedSince.HasValue && (DateTime.UtcNow - _pausedSince.Value).TotalMinutes >= 5;

            var screens = Forms.Screen.AllScreens;
            var screen = s.ScreenIndex >= 0 && s.ScreenIndex < screens.Length ? screens[s.ScreenIndex] : Forms.Screen.PrimaryScreen;
            if (screen == null) return;   // aucun écran branché
            bool hidden = Native.DesktopHidden(screen.Bounds);

            _wallpaper.Scene.SetFrozen(s.EconomyEnabled && (hidden || pausedLong));
        }

        public void ShowOnboarding(bool atSpotifyStep)
        {
            if (_onboarding != null && _onboarding.IsVisible)
            {
                _onboarding.Activate();
                return;
            }
            _onboarding = new Onboarding(this, atSpotifyStep);
            _onboarding.Show();
            _onboarding.Activate();
        }

        public void ApplyWallpaper(bool recreate = false)
        {
            var s = Settings.Current;
            if (_wallpaper != null && (recreate || !s.WallpaperEnabled))
            {
                var closing = _wallpaper;
                _wallpaper = null;   // fermeture voulue : pas de remise en place automatique
                closing.Close();
            }
            if (s.WallpaperEnabled && _wallpaper == null)
            {
                var window = new WallpaperWindow(Player, s.ScreenIndex, s.CoverEnabled);
                _wallpaper = window;
                window.Lost += () => { if (_wallpaper == window) WallpaperLost(); };
                _wallpaper.Show();
                if (!_wallpaper.Attached)
                {
                    // Plan B déjà en place : le fond d'écran reste visible, posé tout au fond (icônes du bureau cachées)
                    _balloonAction = null;   // un clic ici ne doit pas lancer l'action d'un ancien message
                    _tray.ShowBalloonTip(5000, "Mixtape",
                        L.T("Le fond d'écran n'a pas pu passer derrière les icônes : il s'affiche quand même, sous tes fenêtres."),
                        Forms.ToolTipIcon.Info);
                }
            }
        }

        private System.Windows.Threading.DispatcherTimer _restore;

        /// <summary>
        /// Quand Explorer redémarre, Windows détruit le bureau et le fond d'écran posé dedans.
        /// On attend que le bureau revienne, puis on remet le fond d'écran.
        /// </summary>
        private void WallpaperLost()
        {
            var dead = _wallpaper;
            _wallpaper = null;
            try { dead?.Close(); } catch { }
            if (_restore != null || Application.Current == null || Application.Current.Dispatcher.HasShutdownStarted) return;
            Log.Write("Fond d'écran perdu (Explorer redémarré ?) : remise en place dès que le bureau revient");
            _restore = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(2) };
            _restore.Tick += (s, e) =>
            {
                if (!Native.DesktopReady) return;
                _restore.Stop();
                _restore = null;
                try { ApplyWallpaper(); }
                catch (Exception ex) { Log.Error("remise en place du fond d'écran", ex); }
            };
            _restore.Start();
        }

        /// <summary>Le menu : ce qu'on change souvent en haut, le reste dans « Plus ». Refait après chaque réglage.</summary>
        private List<MenuEntry> BuildMenu()
        {
            var st = Settings.Current;
            var m = Player.Media;
            var menu = new List<MenuEntry>();

            if (_availableUpdate != null)
            {
                menu.Add(MenuEntry.Do("\uE896", L.T("Nouvelle version disponible : ") + _availableUpdate, () => InstallUpdate(null)));
                menu.Add(MenuEntry.Line());
            }

            // Lecture (rien d'ouvert : les boutons sont grisés, ils ne feraient rien)
            bool ready = m.SourceFound || m.Demo;
            menu.Add(MenuEntry.Title(m.Track != null ? m.Track.Title + (string.IsNullOrWhiteSpace(m.Track.Artist) ? "" : "  ·  " + m.Track.Artist) : L.T("Rien en lecture")));
            var play = MenuEntry.Row(
                Button("\uE892", L.T("Titre précédent"), m.Previous, ready),
                Button(m.IsPlaying ? "\uE769" : "\uE768", m.IsPlaying ? L.T("Pause") : L.T("Lecture"), m.PlayPause, ready),
                Button("\uE893", L.T("Titre suivant"), m.Next, ready));
            if (m.Track != null && m.IsSpotify)
                play.Children.Add(new MenuEntry
                {
                    Glyph = Player.Liked == true ? "\uEB52" : "\uEB51",
                    Text = Player.Liked == true ? L.T("Retirer de tes Titres likés") : L.T("Ajouter à tes Titres likés"),
                    KeepOpen = true,
                    Run = async () =>
                    {
                        var message = await Player.ToggleLikeAsync();   // « Connecte Spotify d'abord »…
                        if (!string.IsNullOrEmpty(message)) SyncToast.Flash(message);
                    },
                });
            menu.Add(play);
            menu.Add(MenuEntry.Line());

            menu.Add(MenuEntry.Do("\uE8D6", L.T("Mini-lecteur"), ShowMini));
            if (m.IsSpotify) menu.Add(MenuEntry.Do("\uE721", L.T("Rechercher un son"), ShowSearch, HotKeyLabel));
            menu.Add(MenuEntry.Do(_full != null ? "\uE73F" : "\uE740", _full != null ? L.T("Quitter le plein écran") : L.T("Plein écran"),
                ToggleFullScreen, "Ctrl+Alt+" + ShiftKey + "+F"));
            menu.Add(MenuEntry.Do("\uE8E4", L.T("Toutes les paroles"), ToggleLyrics, "Ctrl+Alt+" + ShiftKey + "+L"));
            menu.Add(MenuEntry.Do("\uE72D", L.T("Partager ce moment"), ShareMomentNow, enabled: m.Track != null));
            menu.Add(MenuEntry.Do("\uE9D2", L.T("Ta rétro…"), ShowRetro));
            menu.Add(MenuEntry.Line());

            menu.Add(MenuEntry.Title(L.T("Apparence")));
            menu.Add(MenuEntry.Sub("\uE8D2", L.T("Style des paroles"), Settings.LyricsStyleName(st.LyricsStyle),
                Settings.LyricsStyles.Select(k => MenuEntry.Toggle(null, Settings.LyricsStyleName(k), st.LyricsStyle == k,
                    () => { st.LyricsStyle = k; st.Save(); ApplyLyricsStyle(); })).ToList()));
            menu.Add(MenuEntry.Sub("\uE790", L.T("Thème de couleur"), Themes.Title(st.ColorTheme),
                Themes.All.Select(k => MenuEntry.Toggle(null, Themes.Title(k), st.ColorTheme == k,
                    () => { st.ColorTheme = k; st.Save(); ApplyTheme(); })).ToList()));
            menu.Add(MenuEntry.Toggle("\uE76E", L.T("Emojis avec les paroles"), st.EmojisEnabled,
                () => { st.EmojisEnabled = !st.EmojisEnabled; st.Save(); ApplyLyricsStyle(); }));
            menu.Add(MenuEntry.Toggle("\uE714", L.T("Clip en fond"), st.ClipEnabled,
                () => { st.ClipEnabled = !st.ClipEnabled; st.Save(); ApplyClip(); }, enabled: !UI.Perf.Light));
            menu.Add(SourceMenu());
            var screens = Forms.Screen.AllScreens;
            if (screens.Length > 1)
            {
                int current = Math.Min(st.ScreenIndex, screens.Length - 1);
                menu.Add(MenuEntry.Sub("\uE7F4", L.T("Écran"), (current + 1).ToString(),
                    screens.Select((_, i) => MenuEntry.Toggle(null, L.T("Écran") + " " + (i + 1), current == i,
                        () => { st.ScreenIndex = i; st.Save(); ApplyWallpaper(true); })).ToList()));
            }
            menu.Add(MenuEntry.Line());

            menu.Add(MenuEntry.Do("\uE713", L.T("Réglages"), () => ShowSettings()));
            menu.Add(MenuEntry.Sub("\uE712", L.T("Plus"), null, MoreMenu()));
            menu.Add(MenuEntry.Do("\uE7E8", L.T("Quitter Mixtape"), Quit));
            return menu;
        }

        /// <summary>Un bouton de lecture : le menu reste ouvert.</summary>
        private static MenuEntry Button(string glyph, string text, Action run, bool enabled = true) =>
            new MenuEntry { Glyph = glyph, Text = text, Enabled = enabled, KeepOpen = true, Run = () => { run(); return Task.CompletedTask; } };

        /// <summary>La touche s'appelle « Maj » en français, « Shift » ailleurs.</summary>
        private static string ShiftKey => L.Lang == "fr" ? "Maj" : "Shift";

        /// <summary>Source de la musique : automatique, ou un des services ouverts.</summary>
        private MenuEntry SourceMenu()
        {
            var st = Settings.Current;
            var m = Player.Media;
            var keys = new List<string> { "auto" };
            foreach (var k in m.AvailableSources()) if (!keys.Contains(k)) keys.Add(k);
            if (!keys.Contains("spotify")) keys.Insert(1, "spotify");
            var chosen = string.IsNullOrEmpty(st.Source) ? "auto" : st.Source;
            if (!keys.Contains(chosen)) keys.Add(chosen);
            return MenuEntry.Sub("\uEC4F", L.T("Source de la musique"), MediaSources.Name(chosen), keys.Select(k => new MenuEntry
            {
                Text = MediaSources.Name(k),
                Checked = chosen == k,
                KeepOpen = true,
                Run = async () => { st.Source = k; st.Save(); await m.ReselectAsync(); },
            }).ToList());
        }

        /// <summary>Sous-menu « Plus » : les réglages et outils moins courants.</summary>
        private List<MenuEntry> MoreMenu()
        {
            var st = Settings.Current;
            var m = Player.Media;
            var more = new List<MenuEntry>
            {
                MenuEntry.Toggle("\uE771", L.T("Fond d'écran Mixtape"), st.WallpaperEnabled,
                    () => { st.WallpaperEnabled = !st.WallpaperEnabled; st.Save(); ApplyWallpaper(); }),
                MenuEntry.Toggle("\uE81E", L.T("Fond animé"), st.AnimatedBackground,
                    () => { st.AnimatedBackground = !st.AnimatedBackground; st.Save(); ApplyAurora(); }, enabled: !UI.Perf.Light),
                MenuEntry.Toggle("\uE706", L.T("Halo sur les bords"), st.EdgeGlow, () => { st.EdgeGlow = !st.EdgeGlow; st.Save(); }),
                MenuEntry.Toggle("\uE823", L.T("Horloge derrière l'artiste"), st.DepthEnabled,
                    () => { st.DepthEnabled = !st.DepthEnabled; st.Save(); ApplyDepth(); }, enabled: !UI.Perf.Light),
                MenuEntry.Toggle("\uE8B9", L.T("Pochette 3D"), st.CoverEnabled,
                    () => { st.CoverEnabled = !st.CoverEnabled; st.Save(); ApplyCover(); }),
                new MenuEntry { Glyph = "\uE8B2", Text = L.T("Mode démo"), Checked = m.Demo, KeepOpen = true, Run = () => m.SetDemoAsync(!m.Demo) },
            };

            // Ce titre : son clip, ses emojis
            var song = new List<MenuEntry>();
            if (m.Track != null && !m.Demo && !UI.Perf.Light)
            {
                var track = m.Track;
                song.Add(MenuEntry.Do("\uE8E5", L.T("Choisir une vidéo pour ce titre…"), () => ChooseOwnClip(track)));
                if (OwnClips.Find(MusicVideoService.KeyFor(track)) != null)
                    song.Add(MenuEntry.Do("\uE711", L.T("Retirer ma vidéo"), () => RemoveOwnClip(track)));
            }
            if (st.ClipEnabled && MusicVideoService.PageFor(m.Track) != null)
                song.Add(MenuEntry.Do("\uE8A7", L.T("Ouvrir le clip dans Apple Music"), () => MusicVideoService.OpenPage(m.Track)));
            var emojis = EmojisToRemove();
            if (emojis.Count > 0) song.Add(MenuEntry.Sub("\uE76E", L.T("Retirer un emoji"), null, emojis));
            if (song.Count > 0)
            {
                more.Add(MenuEntry.Line());
                more.AddRange(song);
            }

            more.Add(MenuEntry.Line());
            more.Add(MenuEntry.Do("\uEBE8", L.T("Signaler un bug…"), () => ReportBug(BugReport.Kinds.Bug)));
            if (m.Track != null && Player.Lyrics?.Kind == LyricsKind.Synced)
                more.Add(MenuEntry.Do("\uE916", L.T("Paroles décalées sur ce titre…"), () => ReportBug(BugReport.Kinds.LyricsOffset)));
            more.Add(MenuEntry.Do("\uE8B7", L.T("Ouvrir le dossier du journal"), OpenLogFolder));
            more.Add(MenuEntry.Line());
            more.Add(MenuEntry.Do("\uE74D", L.T("Désinstaller Mixtape"), () => Uninstaller.ConfirmAndRun()));
            return more;
        }

        /// <summary>Un emoji qui n'a rien à voir avec le mot ? Ceux des deux dernières lignes, à retirer pour toujours.</summary>
        private List<MenuEntry> EmojisToRemove()
        {
            var list = new List<MenuEntry>();
            var st = Settings.Current;
            var lines = Player.Lyrics?.Lines;
            if (!st.EmojisEnabled || Player.Lyrics?.Kind != LyricsKind.Synced || lines == null || lines.Count == 0) return list;
            double pos = Player.LyricsPosition;
            int idx = lines.FindLastIndex(l => l.Time <= pos);
            var seen = new HashSet<string>();
            foreach (var li in new[] { idx - 1, idx })
            {
                if (li < 0 || li >= lines.Count) continue;
                var text = lines[li].Text;
                foreach (var pick in EmojiWords.Picks(text))
                {
                    var word = EmojiWords.WordAt(pick.Index, text);
                    if (string.IsNullOrEmpty(word) || !seen.Add(word.ToLowerInvariant())) continue;
                    var remove = MenuEntry.Do(null, "« " + word + " »", () =>
                    {
                        var key = EmojiWords.Block(word);
                        if (key.Length > 0 && !st.EmojiBlocked.Contains(key)) { st.EmojiBlocked.Add(key); st.Save(); }
                        ApplyLyricsStyle();
                    });
                    remove.Emoji = pick.Emoji;
                    list.Add(remove);
                }
            }
            return list;
        }

        public void ApplyLyricsStyle()
        {
            _wallpaper?.Scene.RefreshStyle();
        }

        public void ApplyTheme()
        {
            _wallpaper?.Scene.RefreshTheme();
            _mini?.RefreshTheme();
        }

        /// <summary>Le réglage « Fond animé » a changé.</summary>
        public void ApplyAurora() => _wallpaper?.Scene.UpdateAurora();

        public void ApplyDepth()
        {
            Player.EnsureDepth();
            _wallpaper?.Scene.RefreshDepth();
        }

        /// <summary>Le réglage « Clip en fond » a changé : on cherche tout de suite pour le titre en cours.</summary>
        public void ApplyClip()
        {
            MusicVideoService.Reset();
            if (Settings.Current.ClipEnabled) MusicVideoService.Load(Player.Media.Track, immediately: true);
        }

        /// <summary>L'utilisateur choisit la vidéo de ce titre : une copie est gardée par Mixtape.</summary>
        private async void ChooseOwnClip(TrackInfo track)
        {
            try
            {
                var dialog = new Microsoft.Win32.OpenFileDialog
                {
                    Title = L.T("Choisir une vidéo pour ce titre") + " : " + track.Title,
                    Filter = "MP4, M4V, MOV, WMV|*.mp4;*.m4v;*.mov;*.wmv",
                    CheckFileExists = true,
                };
                if (dialog.ShowDialog() != true) return;
                var key = MusicVideoService.KeyFor(track);
                if (!await OwnClips.StoreAsync(dialog.FileName, key))
                {
                    _balloonAction = null;
                    _tray?.ShowBalloonTip(4000, "Mixtape", L.T("Cette vidéo n'a pas pu être copiée."), Forms.ToolTipIcon.Warning);
                    return;
                }
                if (!Settings.Current.ClipEnabled) { Settings.Current.ClipEnabled = true; Settings.Current.Save(); }
                ApplyClip();
                await OwnClips.RemoveAsync(key, keepNewest: true);
            }
            catch (Exception e) { Log.Error("choisir une vidéo", e); }
        }

        /// <summary>Oublie la vidéo de ce titre (la copie seulement) et revient au clip habituel.</summary>
        private async void RemoveOwnClip(TrackInfo track)
        {
            try
            {
                MusicVideoService.Reset();   // le lecteur lâche le fichier
                await OwnClips.RemoveAsync(MusicVideoService.KeyFor(track));
                ApplyClip();
            }
            catch (Exception e) { Log.Error("retirer la vidéo", e); }
        }

        public void ApplyCover()
        {
            if (_wallpaper != null) _wallpaper.Scene.CoverEnabled = Settings.Current.CoverEnabled;
        }

        // ── Partager ce moment, signaler un bug ───────────────────

        /// <summary>Image story 1080 × 1920 de l'instant : enregistrée dans Images\Mixtape et copiée.</summary>
        public void ShareMomentNow()
        {
            try
            {
                var moment = ShareMoment.Capture(Player);
                if (moment == null) { SyncToast.Flash(L.T("Lance un morceau pour partager ce moment")); return; }
                var t = Player.Media.Track;
                PublishImage(ShareMoment.Render(moment), ShareFile.Name(t?.Title, t?.PrimaryArtist, DateTime.Now), L.T("Partager ce moment"));
            }
            catch (Exception e)
            {
                Log.Error("partage", e);
                SyncToast.Flash(L.T("Impossible de créer l'image"));
            }
        }

        /// <summary>Copie l'image et l'enregistre dans Images\Mixtape, puis propose d'ouvrir le dossier.</summary>
        public void PublishImage(System.Windows.Media.Imaging.BitmapSource image, string fileName, string title)
        {
            try
            {
                bool copied = ShareMoment.Copy(image);
                var path = ShareMoment.Save(image, fileName);
                if (path == null)
                {
                    SyncToast.Flash(copied ? L.T("Image copiée") : L.T("Impossible de créer l'image"));
                    return;
                }
                SyncToast.Flash(copied ? L.T("Image copiée et enregistrée dans Images › Mixtape") : L.T("Image enregistrée dans Images › Mixtape"));
                _balloonAction = () => RevealFile(path);
                _tray.ShowBalloonTip(4000, title,
                    L.T("Image prête à coller dans une story. Clique ici pour ouvrir le dossier."), Forms.ToolTipIcon.Info);
            }
            catch (Exception e)
            {
                Log.Error("partage", e);
                SyncToast.Flash(L.T("Impossible de créer l'image"));
            }
        }

        // ── Ta rétro ──────────────────────────────────────────────

        private void CountListening()
        {
            var m = Player.Media;
            if (Listening.Tick(m.Demo ? null : m.Track, m.IsPlaying, Player.Position, ListenRules.Known(m.SourceKey, Player.Lyrics?.Kind, m.Track?.Duration ?? 0)))
                SyncToast.Flash(L.T("Ta rétro commence. Tout reste sur cet ordinateur."));
        }

        public void ShowRetro()
        {
            if (_retro != null) { _retro.Activate(); return; }
            _retro = new RetroWindow(this);
            _retro.Closed += (s, e) => _retro = null;
            _retro.Show();
            _retro.Activate();
        }

        private static void RevealFile(string path)
        {
            try { Process.Start(new ProcessStartInfo("explorer.exe", "/select,\"" + Distribution.Visible(path) + "\"") { UseShellExecute = true }); }
            catch (Exception e) { Log.Error("ouvrir le dossier", e); }
        }

        public BugReport MakeBugReport(BugReport.Kinds kind)
        {
            var m = Player.Media;
            var t = m.Track;
            var st = Settings.Current;
            var choice = string.IsNullOrEmpty(st.Source) || st.Source == "auto" ? " (" + L.T("Automatique") + ")" : "";
            var latency = "";
            var output = LyricsSync.Output;
            // pas le nom de l'appareil (souvent « AirPods de Prénom ») : seulement le type et le retard
            if (st.LyricsAutoLatency && output != null)
                latency = LyricsSync.Format(output.Latency).Replace("+", "") + (output.Wireless ? " (" + L.T("sans fil") + ")" : "");
            var style = st.LyricsStyle ?? "giant";
            var styleName = style switch { "karaoke" => L.T("Karaoké"), "minimal" => L.T("Discret"), "giant" => L.T("Mots géants"), _ => style };
            var state = Player.Lyrics?.Kind switch
            {
                LyricsKind.Synced => L.T("synchronisées"),
                LyricsKind.PlainOnly => L.T("non synchronisées"),
                LyricsKind.Instrumental => L.T("instrumental"),
                LyricsKind.Loading => L.T("en recherche"),
                LyricsKind.NotFound => L.T("introuvables"),
                _ => "",
            };
            return new BugReport
            {
                Kind = kind,
                Version = Updater.CurrentText,
                OsName = BugReport.SystemDescription,
                Source = (m.SourceFound ? m.SourceName : L.T("aucune")) + choice,
                Title = t?.Title,
                Artist = t?.Artist,
                TrackOffset = LyricsSync.Format(LyricsSync.TrackOffset),
                GlobalOffset = LyricsSync.Format(st.LyricsOffset),
                Latency = latency,
                LyricsStyle = styleName + " (" + style + ")",
                LyricsState = state,
                TrackId = t?.Id != null && t.Id.StartsWith("spotify:track:") ? t.Id : null,
                Extra = L.T("Journal (à glisser ici si tu veux) : ")
                    + (Distribution.IsStore ? @"%LOCALAPPDATA%\Packages\" + Distribution.PackageFamily + @"\LocalCache\Roaming" : "%APPDATA%") + @"\Mixtape\journal.txt",
            };
        }

        /// <summary>Ouvre un ticket GitHub pré-rempli dans le navigateur, puis propose le dossier du journal.</summary>
        public void ReportBug(BugReport.Kinds kind)
        {
            SpotifyApi.OpenUrl(MakeBugReport(kind).Url());
            if (!System.IO.File.Exists(Log.FilePath)) return;
            var r = MessageBox.Show(
                L.T("Le ticket s'ouvre dans ton navigateur : relis-le avant de l'envoyer. Ouvrir aussi le dossier du journal pour le joindre ?"),
                "Mixtape", MessageBoxButton.YesNo, MessageBoxImage.Question);
            if (r == MessageBoxResult.Yes) OpenLogFolder();
        }

        public void OpenLogFolder()
        {
            if (System.IO.File.Exists(Log.FilePath)) { RevealFile(Log.FilePath); return; }
            try
            {
                System.IO.Directory.CreateDirectory(Settings.Folder);
                Process.Start(new ProcessStartInfo("explorer.exe", "\"" + Distribution.Visible(Settings.Folder) + "\"") { UseShellExecute = true });
            }
            catch (Exception e) { Log.Error("ouvrir le journal", e); }
        }

        // ── Mises à jour ───────────────────────────────────────────

        public string AvailableUpdate => _availableUpdate;

        public async Task CheckUpdateNow() => await CheckUpdate();

        /// <summary>Mise à jour en 1 clic : télécharge l'installateur, le lance, et Mixtape redémarre.</summary>
        public async void InstallUpdate(Action<string> status)
        {
            if (_installing) return;
            if (Uninstaller.IsScoop(Environment.ProcessPath))
            {
                // sinon Mixtape serait installée deux fois
                MessageBox.Show(L.T("Mixtape a été installée avec Scoop. Pour la mettre à jour, ouvre PowerShell et tape :") + "\n\nscoop update mixtape",
                    "Mixtape", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            _installing = true;
            status?.Invoke(L.T("Téléchargement…"));
            var progress = new Progress<double>(p => status?.Invoke(L.T("Téléchargement…") + $" {(int)(p * 100)} %"));
            bool ok = await Updater.InstallAsync(progress);
            if (ok)
            {
                status?.Invoke(L.T("Installation, Mixtape va redémarrer…"));
                await Task.Delay(800);
                Quit();
            }
            else
            {
                _installing = false;
                status?.Invoke(L.T("Téléchargement impossible, réessaie plus tard."));
            }
        }

        /// <summary>Réglage « Notification à chaque nouvelle version ». Activé : un exemple montre à quoi elle ressemble.</summary>
        public void SetUpdateNotifications(bool on)
        {
            Settings.Current.UpdateNotifications = on;
            Settings.Current.Save();
            if (!on) return;
            _balloonAction = null;
            _tray?.ShowBalloonTip(5000, "Mixtape", L.T("Tu seras prévenu à chaque nouvelle version."), Forms.ToolTipIcon.Info);
        }

        private async Task CheckUpdate()
        {
            var version = await Updater.CheckAsync();
            if (version == null || version == _availableUpdate) return;
            _availableUpdate = version;
            if (!Settings.Current.UpdateNotifications) return;   // le mini-lecteur et les réglages la proposent quand même
            _balloonAction = () => InstallUpdate(null);
            _tray.ShowBalloonTip(8000, L.T("Nouvelle version disponible : ") + "Mixtape " + version,
                L.T("Clique ici pour l'installer. Mixtape redémarre toute seule."),
                Forms.ToolTipIcon.Info);
        }

        // ── Quitter, redémarrer ──────────────────────

        public void Quit()
        {
            Player.Stop();
            _retroTimer.Stop();
            Listening.Save();
            _wallpaper?.Close();
            if (_tray != null) { _tray.Visible = false; _tray.Dispose(); }
            if (_hotkeyWindow != null)
            {
                Native.UnregisterHotKey(_hotkeyWindow.Handle, HotKeyId);
                Native.UnregisterHotKey(_hotkeyWindow.Handle, LyricsSoonerId);
                Native.UnregisterHotKey(_hotkeyWindow.Handle, LyricsLaterId);
            }
            Native.RefreshWallpaper();
            Application.Current.Shutdown();
        }

        public void Restart()
        {
            try { Process.Start(new ProcessStartInfo(Environment.ProcessPath, "--restart") { UseShellExecute = true }); } catch { }
            Quit();
        }
    }
}
