using System;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using Mixtape.Core;
using Forms = System.Windows.Forms;

namespace Mixtape.UI
{
    /// <summary>Le fond d'écran animé, glissé derrière les icônes du bureau.</summary>
    public sealed class WallpaperWindow : Window
    {
        public Scene Scene { get; }
        private readonly int _screenIndex;
        public bool Attached { get; private set; }

        public WallpaperWindow(NowPlaying np, int screenIndex, bool coverEnabled)
        {
            _screenIndex = screenIndex;
            Title = "Mixtape — fond d'écran";
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            ShowInTaskbar = false;
            ShowActivated = false;
            Background = Brushes.Black;
            Left = -32000;
            Top = -32000;
            Width = 400;
            Height = 300;
            Scene = new Scene(np, saver: false) { CoverEnabled = coverEnabled };
            Content = Scene;
            SourceInitialized += (s, e) => Attach();
        }

        private void Attach()
        {
            var screens = Forms.Screen.AllScreens;
            var screen = _screenIndex >= 0 && _screenIndex < screens.Length ? screens[_screenIndex] : Forms.Screen.PrimaryScreen;
            var virt = Forms.SystemInformation.VirtualScreen;
            var b = screen.Bounds;
            var hwnd = new WindowInteropHelper(this).Handle;
            Attached = Native.AttachToDesktop(hwnd, b.Left - virt.Left, b.Top - virt.Top, b.Width, b.Height);
        }

        protected override void OnClosed(EventArgs e)
        {
            Scene.Detach();
            base.OnClosed(e);
            Native.RefreshWallpaper();
        }
    }

    /// <summary>L'économiseur d'écran : plein écran, se ferme au moindre mouvement.</summary>
    public sealed class SaverWindow : Window
    {
        private Point? _firstMouse;
        private readonly Scene _scene;

        public SaverWindow(NowPlaying np, Forms.Screen screen, bool primary)
        {
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            Topmost = true;
            ShowInTaskbar = false;
            Background = Brushes.Black;
            Cursor = Cursors.None;
            WindowStartupLocation = WindowStartupLocation.Manual;

            // Coordonnées de l'écran converties en unités WPF
            var dpi = VisualTreeHelper.GetDpi(Application.Current?.MainWindow ?? (Visual)new System.Windows.Controls.Grid());
            Left = screen.Bounds.Left / dpi.DpiScaleX;
            Top = screen.Bounds.Top / dpi.DpiScaleY;
            Width = screen.Bounds.Width / dpi.DpiScaleX;
            Height = screen.Bounds.Height / dpi.DpiScaleY;

            if (primary)
            {
                _scene = new Scene(np, saver: true) { CoverEnabled = Settings.Current.CoverEnabled };
                Content = _scene;
            }

            Loaded += (s, e) => WindowState = WindowState.Maximized;
            MouseMove += (s, e) =>
            {
                var p = e.GetPosition(this);
                if (_firstMouse == null) { _firstMouse = p; return; }
                if (Math.Abs(p.X - _firstMouse.Value.X) > 12 || Math.Abs(p.Y - _firstMouse.Value.Y) > 12) Quit();
            };
            MouseDown += (s, e) => Quit();
            KeyDown += (s, e) => Quit();
        }

        private static void Quit() => Application.Current.Shutdown();
    }
}
