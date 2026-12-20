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
        private HwndSource _hotkeyWindow;
        private string _availableUpdate;
        private readonly DispatcherTimer _updateTimer = new DispatcherTimer { Interval = TimeSpan.FromHours(6) };

        public AppHost()
        {
            Player = new NowPlaying(Api);
        }

        public Color AccentColor =>
            Player.Art?.Colors?.Length > 0 ? Player.Art.Colors[0] : ArtworkService.DefaultColors[0];

        public async void Start()
        {
            SetupTray();
            SetupHotKey();
            await Player.StartAsync();
            ApplyWallpaper();

            if (!Settings.Current.OnboardingDone) ShowOnboarding(false);

            _updateTimer.Tick += async (s, e) => await CheckUpdate();
            _updateTimer.Start();
            await CheckUpdate();
        }

        // ── Icône près de l'horloge ────────────────────────────────

        private void SetupTray()
        {
            System.Drawing.Icon icon = null;
            try { icon = System.Drawing.Icon.ExtractAssociatedIcon(Environment.ProcessPath); } catch { }
            _tray = new Forms.NotifyIcon
            {
                Icon = icon ?? System.Drawing.SystemIcons.Application,
                Text = "Mixtape",
                Visible = true,
            };
            _tray.MouseClick += (s, e) =>
            {
                if (e.Button == Forms.MouseButtons.Left) ToggleMini();
            };

            var menu = new Forms.ContextMenuStrip();
            menu.Items.Add(L.T("Mini-lecteur"), null, (s, e) => ToggleMini());
            menu.Items.Add(L.T("Rechercher un son"), null, (s, e) => ShowSearch());
            menu.Items.Add(L.T("Réglages"), null, (s, e) => ShowOnboarding(true));
            menu.Items.Add(new Forms.ToolStripSeparator());
            menu.Items.Add(L.T("Quitter Mixtape"), null, (s, e) => Quit());
            _tray.ContextMenuStrip = menu;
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
        }

        private IntPtr HotKeyHook(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
        {
            const int WM_HOTKEY = 0x0312;
            if (msg == WM_HOTKEY && wParam.ToInt32() == HotKeyId)
            {
                if (_search != null && _search.IsVisible) _search.Hide();
                else ShowSearch();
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
                _wallpaper.Close();
                _wallpaper = null;
            }
            if (s.WallpaperEnabled && _wallpaper == null)
            {
                _wallpaper = new WallpaperWindow(Player, s.ScreenIndex, s.CoverEnabled);
                _wallpaper.Show();
                if (!_wallpaper.Attached)
                {
                    _tray.ShowBalloonTip(4000, "Mixtape",
                        L.T("Impossible de placer le fond d'écran derrière les icônes sur cette version de Windows."),
                        Forms.ToolTipIcon.Warning);
                }
            }
        }

        public void ApplyLyricsStyle()
        {
            _wallpaper?.Scene.RefreshStyle();
        }

        public void ApplyCover()
        {
            if (_wallpaper != null) _wallpaper.Scene.CoverEnabled = Settings.Current.CoverEnabled;
        }

        // ── Mises à jour ───────────────────────────────────────────

        private async Task CheckUpdate()
        {
            var version = await Updater.CheckAsync();
            if (version == null || version == _availableUpdate) return;
            _availableUpdate = version;
            _tray.ShowBalloonTip(5000, "Mixtape " + version,
                L.T("Une nouvelle version est disponible. Clique sur l'icône Mixtape pour la télécharger."),
                Forms.ToolTipIcon.Info);
        }

        // ── Quitter, redémarrer, désinstaller ──────────────────────

        public void Quit()
        {
            Player.Stop();
            _wallpaper?.Close();
            if (_tray != null) { _tray.Visible = false; _tray.Dispose(); }
            if (_hotkeyWindow != null) Native.UnregisterHotKey(_hotkeyWindow.Handle, HotKeyId);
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
