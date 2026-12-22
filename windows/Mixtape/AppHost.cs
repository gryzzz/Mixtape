using System;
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
        private readonly DispatcherTimer _updateTimer = new DispatcherTimer { Interval = TimeSpan.FromHours(1) };
        private Action _balloonAction;

        public AppHost()
        {
            Player = new NowPlaying(Api);
        }

        // Couleur d'accent selon le thème choisi (comme le fond d'écran et le mini-lecteur)
        public Color AccentColor => Themes.Current(Player.SceneColors)[0];

        public async void Start()
        {
            EmojiWords.SetBlocked(Settings.Current.EmojiBlocked);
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
            if (!Settings.Current.OnboardingDone) ShowOnboarding(false);

            _economyTimer.Tick += (s, e) => CheckEconomy();
            _economyTimer.Start();

            _updateTimer.Tick += async (s, e) => await CheckUpdate();
            _updateTimer.Start();
            await CheckUpdate();
        }

        /// <summary>Un double-clic sur l'icône Mixtape alors qu'elle tourne déjà ouvre les réglages.</summary>
        private void ListenForSecondLaunch()
        {
            try
            {
                var signal = new System.Threading.EventWaitHandle(false, System.Threading.EventResetMode.AutoReset, "Mixtape.ShowSettings");
                var thread = new System.Threading.Thread(() =>
                {
                    while (true)
                    {
                        signal.WaitOne();
                        Application.Current?.Dispatcher.BeginInvoke(new Action(() =>
                        {
                            if (_wallpaper == null || !_wallpaper.Attached) ApplyWallpaper(true);
                            ShowSettings();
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
            };

            var menu = new Forms.ContextMenuStrip();
            _tray.ContextMenuStrip = menu;
            // Le menu est refait à chaque ouverture : les coches suivent les réglages
            menu.Opening += (s, e) => { e.Cancel = false; BuildTrayMenu(menu); };
            BuildTrayMenu(menu);
        }

        private void ToggleMini()
        {
            _mini ??= new MiniPlayer(this);
            if (_mini.IsVisible) _mini.Hide();
            else
            {
                _mini.ShowUpdate(_availableUpdate);
                _mini.ShowNear();
            }
        }

        // ── Raccourci clavier global ───────────────────────────────

        private const int HotKeyId = 0x4D58;
        // Ctrl + Alt + Maj + → / ← : paroles du titre en cours 0,1 s plus tôt / plus tard
        private const int LyricsLaterId = 0x4D59, LyricsSoonerId = 0x4D5A;
        private const int FullScreenId = 0x4D5B;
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

        /// <summary>Clic droit sur l'icône : tout ce qu'on change souvent, en un clic.</summary>
        private void BuildTrayMenu(Forms.ContextMenuStrip menu)
        {
            var st = Settings.Current;
            menu.Items.Clear();
            var m = Player.Media;
            menu.Items.Add(m.IsPlaying ? L.T("Pause") : L.T("Lecture"), null, (s, e) => m.PlayPause());
            menu.Items.Add(L.T("Titre suivant"), null, (s, e) => m.Next());
            menu.Items.Add(L.T("Titre précédent"), null, (s, e) => m.Previous());
            if (m.Track != null && m.IsSpotify)
                menu.Items.Add(Player.Liked == true ? L.T("Retirer de tes Titres likés") : L.T("Ajouter à tes Titres likés"),
                    null, async (s, e) => await Player.ToggleLikeAsync());
            menu.Items.Add(_full != null ? L.T("Quitter le plein écran") : L.T("Plein écran") + "   (Ctrl+Alt+Maj+F)",
                null, (s, e) => ToggleFullScreen());
            menu.Items.Add(new Forms.ToolStripSeparator());

            // Source de la musique : automatique, ou un des services ouverts
            var sources = new Forms.ToolStripMenuItem(L.T("Source de la musique"));
            var keys = new System.Collections.Generic.List<string> { "auto" };
            foreach (var k in m.AvailableSources()) if (!keys.Contains(k)) keys.Add(k);
            if (!keys.Contains("spotify")) keys.Insert(1, "spotify");
            var chosen = string.IsNullOrEmpty(st.Source) ? "auto" : st.Source;
            if (!keys.Contains(chosen)) keys.Add(chosen);
            foreach (var key in keys)
            {
                var k = key;
                sources.DropDownItems.Add(new Forms.ToolStripMenuItem(MediaSources.Name(k), null, async (s, e) =>
                {
                    st.Source = k; st.Save();
                    await m.ReselectAsync();
                }) { Checked = chosen == k });
            }
            menu.Items.Add(sources);
            menu.Items.Add(new Forms.ToolStripMenuItem(L.T("Mode démo"), null, async (s, e) => await m.SetDemoAsync(!m.Demo)) { Checked = m.Demo });

            var styles = new Forms.ToolStripMenuItem(L.T("Style des paroles"));
            foreach (var key in Settings.LyricsStyles)
            {
                var k = key;
                styles.DropDownItems.Add(new Forms.ToolStripMenuItem(Settings.LyricsStyleName(key), null, (s, e) =>
                {
                    st.LyricsStyle = k; st.Save(); ApplyLyricsStyle();
                }) { Checked = st.LyricsStyle == k });
            }
            menu.Items.Add(styles);

            var themes = new Forms.ToolStripMenuItem(L.T("Thème de couleur"));
            foreach (var key in Themes.All)
            {
                var k = key;
                themes.DropDownItems.Add(new Forms.ToolStripMenuItem(Themes.Title(k), null, (s, e) =>
                {
                    st.ColorTheme = k; st.Save(); ApplyTheme();
                }) { Checked = st.ColorTheme == k });
            }
            menu.Items.Add(themes);

            menu.Items.Add(new Forms.ToolStripMenuItem(L.T("Emojis avec les paroles"), null, (s, e) =>
            {
                st.EmojisEnabled = !st.EmojisEnabled; st.Save(); ApplyLyricsStyle();
            }) { Checked = st.EmojisEnabled });
            // Un emoji qui n'a rien à voir avec le mot ? On le retire pour toujours
            if (st.EmojisEnabled && Player.Lyrics?.Kind == LyricsKind.Synced && Player.Lyrics.Lines?.Count > 0)
            {
                var lines = Player.Lyrics.Lines;
                double pos = Player.LyricsPosition;
                int idx = lines.FindLastIndex(l => l.Time <= pos);
                var remove = new Forms.ToolStripMenuItem(L.T("Retirer un emoji"));
                var seen = new System.Collections.Generic.HashSet<string>();
                foreach (var li in new[] { idx - 1, idx })
                {
                    if (li < 0 || li >= lines.Count) continue;
                    var text = lines[li].Text;
                    foreach (var pick in EmojiWords.Picks(text))
                    {
                        var word = EmojiWords.WordAt(pick.Index, text);
                        if (string.IsNullOrEmpty(word) || !seen.Add(word.ToLowerInvariant())) continue;
                        var w = word;
                        remove.DropDownItems.Add(pick.Emoji + "  « " + w + " »", null, (s, e) =>
                        {
                            var key = EmojiWords.Block(w);
                            if (key.Length > 0 && !st.EmojiBlocked.Contains(key)) { st.EmojiBlocked.Add(key); st.Save(); }
                            ApplyLyricsStyle();
                        });
                    }
                }
                if (remove.DropDownItems.Count > 0) menu.Items.Add(remove);
            }
            menu.Items.Add(new Forms.ToolStripMenuItem(L.T("Halo sur les bords"), null, (s, e) =>
            {
                st.EdgeGlow = !st.EdgeGlow; st.Save();
            }) { Checked = st.EdgeGlow });
            menu.Items.Add(new Forms.ToolStripMenuItem(L.T("Horloge derrière l'artiste"), null, (s, e) =>
            {
                st.DepthEnabled = !st.DepthEnabled; st.Save(); ApplyDepth();
            }) { Checked = st.DepthEnabled && !UI.Perf.Light, Enabled = !UI.Perf.Light });
            menu.Items.Add(new Forms.ToolStripMenuItem(L.T("Pochette 3D"), null, (s, e) =>
            {
                st.CoverEnabled = !st.CoverEnabled; st.Save(); ApplyCover();
            }) { Checked = st.CoverEnabled });
            menu.Items.Add(new Forms.ToolStripMenuItem(L.T("Clip en fond"), null, (s, e) =>
            {
                st.ClipEnabled = !st.ClipEnabled; st.Save(); ApplyClip();
            }) { Checked = st.ClipEnabled && !UI.Perf.Light, Enabled = !UI.Perf.Light });
            if (st.ClipEnabled && MusicVideoService.PageFor(m.Track) != null)
                menu.Items.Add(L.T("Ouvrir le clip dans Apple Music"), null, (s, e) => MusicVideoService.OpenPage(m.Track));
            if (m.Track != null && !m.Demo && !UI.Perf.Light)
            {
                var track = m.Track;
                menu.Items.Add(L.T("Choisir une vidéo pour ce titre…"), null, (s, e) => ChooseOwnClip(track));
                if (OwnClips.Find(MusicVideoService.KeyFor(track)) != null)
                    menu.Items.Add(L.T("Retirer ma vidéo"), null, (s, e) => RemoveOwnClip(track));
            }
            menu.Items.Add(new Forms.ToolStripSeparator());

            menu.Items.Add(L.T("Mini-lecteur"), null, (s, e) => ToggleMini());
            menu.Items.Add(new Forms.ToolStripMenuItem(L.T("Partager ce moment"), null, (s, e) => ShareMomentNow()) { Enabled = m.Track != null });
            var report = new Forms.ToolStripMenuItem(L.T("Signaler un bug"));
            report.DropDownItems.Add(L.T("Signaler un bug…"), null, (s, e) => ReportBug(BugReport.Kinds.Bug));
            if (m.Track != null && Player.Lyrics?.Kind == LyricsKind.Synced)
                report.DropDownItems.Add(L.T("Paroles décalées sur ce titre…"), null, (s, e) => ReportBug(BugReport.Kinds.LyricsOffset));
            report.DropDownItems.Add(L.T("Ouvrir le dossier du journal"), null, (s, e) => OpenLogFolder());
            menu.Items.Add(report);
            if (m.IsSpotify) menu.Items.Add(L.T("Rechercher un son"), null, (s, e) => ShowSearch());
            menu.Items.Add(L.T("Réglages"), null, (s, e) => ShowSettings());
            menu.Items.Add(new Forms.ToolStripSeparator());
            menu.Items.Add(L.T("Quitter Mixtape"), null, (s, e) => Quit());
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
                var image = ShareMoment.Render(moment);
                bool copied = ShareMoment.Copy(image);
                var t = Player.Media.Track;
                var path = ShareMoment.Save(image, ShareFile.Name(t?.Title, t?.PrimaryArtist, DateTime.Now));
                if (path == null)
                {
                    SyncToast.Flash(copied ? L.T("Image copiée") : L.T("Impossible de créer l'image"));
                    return;
                }
                SyncToast.Flash(copied ? L.T("Image copiée et enregistrée dans Images › Mixtape") : L.T("Image enregistrée dans Images › Mixtape"));
                _balloonAction = () => RevealFile(path);
                _tray.ShowBalloonTip(4000, L.T("Partager ce moment"),
                    L.T("Image prête à coller dans une story. Clique ici pour ouvrir le dossier."), Forms.ToolTipIcon.Info);
            }
            catch (Exception e)
            {
                Log.Error("partage", e);
                SyncToast.Flash(L.T("Impossible de créer l'image"));
            }
        }

        private static void RevealFile(string path)
        {
            try { Process.Start(new ProcessStartInfo("explorer.exe", "/select,\"" + path + "\"") { UseShellExecute = true }); }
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
                Extra = L.T("Journal (à glisser ici si tu veux) : ") + @"%APPDATA%\Mixtape\journal.txt",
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
                Process.Start(new ProcessStartInfo("explorer.exe", "\"" + Settings.Folder + "\"") { UseShellExecute = true });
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

        // ── Quitter, redémarrer, désinstaller ──────────────────────

        public void Quit()
        {
            Player.Stop();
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

        public void AskUninstall()
        {
            var r = MessageBox.Show(
                L.T("Désinstaller Mixtape ? L'app, l'économiseur d'écran et tes réglages seront supprimés."),
                "Mixtape", MessageBoxButton.YesNo, MessageBoxImage.Question);
            if (r != MessageBoxResult.Yes) return;
            Native.Uninstall();
            Quit();
        }
    }
}
