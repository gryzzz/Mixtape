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
        /// <summary>La fenêtre a été détruite par Windows (Explorer redémarré) : il faut en refaire une.</summary>
        public event Action Lost;

        public WallpaperWindow(NowPlaying np, int screenIndex, bool coverEnabled)
        {
            _screenIndex = screenIndex;
            Title = "Mixtape — fond d'écran";
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            ShowInTaskbar = false;
            ShowActivated = false;
            Background = Brushes.Black;
            WindowStartupLocation = WindowStartupLocation.Manual;
            // Taille de l'écran dès le départ (en unités WPF) : WPF ne la remet pas à 400 × 300 après coup
            var b = Bounds();
            var scale = Dpi();
            Left = b.Left / scale;
            Top = b.Top / scale;
            Width = b.Width / scale;
            Height = b.Height / scale;
            Scene = new Scene(np, saver: false) { CoverEnabled = coverEnabled };
            Content = Scene;
            SourceInitialized += (s, e) => Attach();
            // WPF finit de placer la fenêtre après SourceInitialized : on la recale une fois affichée
            Loaded += (s, e) => Dispatcher.BeginInvoke(new Action(Settle), System.Windows.Threading.DispatcherPriority.ApplicationIdle);

            // Surveille : Explorer redémarré, ou plan B à garder tout au fond
            _watch.Tick += (s, e) => Watch();
            _watch.Start();
        }

        private readonly System.Windows.Threading.DispatcherTimer _watch =
            new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(2) };
        private bool _fallback;

        private System.Drawing.Rectangle Bounds()
        {
            var screens = Forms.Screen.AllScreens;
            var screen = _screenIndex >= 0 && _screenIndex < screens.Length ? screens[_screenIndex] : Forms.Screen.PrimaryScreen;
            return screen?.Bounds ?? Forms.SystemInformation.VirtualScreen;   // aucun écran branché un instant
        }

        private static double Dpi()
        {
            try
            {
                using var g = System.Drawing.Graphics.FromHwnd(IntPtr.Zero);
                return Math.Max(1, g.DpiX / 96.0);
            }
            catch { return 1; }
        }

        private IntPtr Handle => new WindowInteropHelper(this).Handle;

        private void Attach()
        {
            try
            {
                var virt = Forms.SystemInformation.VirtualScreen;
                var b = Bounds();
                Attached = Native.AttachToDesktop(Handle, b.Left - virt.Left, b.Top - virt.Top, b.Width, b.Height);
            }
            catch (Exception e)
            {
                Log.Error("rattachement au bureau", e);
                Attached = false;
            }
            if (!Attached) Fallback();
        }

        private void Settle()
        {
            var b = Bounds();
            if (Attached)
            {
                var virt = Forms.SystemInformation.VirtualScreen;
                Native.Reposition(Handle, b.Left - virt.Left, b.Top - virt.Top, b.Width, b.Height);
                if (!Native.StillAttached(Handle)) { Attached = false; Fallback(); }
            }
            else Native.PlaceAtBottom(Handle, b.Left, b.Top, b.Width, b.Height);
            Log.Write($"Fond d'écran : {(Attached ? "derrière les icônes" : "plan B (tout au fond)")} {b.Width}×{b.Height}");
        }

        private void Fallback()
        {
            _fallback = true;
            var b = Bounds();
            Native.PlaceAtBottom(Handle, b.Left, b.Top, b.Width, b.Height);
        }

        private void Watch()
        {
            if (Handle == IntPtr.Zero || !Native.IsWindow(Handle))
            {
                // Explorer a redémarré : Windows a détruit le bureau, et cette fenêtre avec
                _watch.Stop();
                Lost?.Invoke();
                return;
            }
            if (_fallback) { Native.SendToBottom(Handle); return; }
            if (Attached && !Native.StillAttached(Handle))
            {
                // Explorer a redémarré : on se rattache
                Log.Write("Bureau perdu (Explorer redémarré ?) : nouveau rattachement");
                Attach();
                Settle();
            }
        }

        protected override void OnClosed(EventArgs e)
        {
            _watch.Stop();
            Scene.Detach();
            base.OnClosed(e);
            Native.ReleaseCarrier();
            Native.RefreshWallpaper();
        }
    }

    /// <summary>L'économiseur d'écran : plein écran, se ferme au moindre mouvement.</summary>
    public sealed class SaverWindow : Window
    {
        private Point? _firstMouse;
        private readonly Scene _scene;

        public SaverWindow(NowPlaying np, Forms.Screen screen, bool primary, bool immersive = false)
        {
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            Topmost = true;
            ShowInTaskbar = false;
            Background = Brushes.Black;
            Cursor = immersive ? Cursors.Arrow : Cursors.None;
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

            // avant l'agrandissement : sinon un deuxième écran à une autre échelle pourrait rester vide
            SourceInitialized += (s, e) => Native.Cover(new WindowInteropHelper(this).Handle, screen.Bounds);
            Loaded += (s, e) => WindowState = WindowState.Maximized;
            if (immersive)
            {
                // Plein écran choisi par l'utilisateur : on ne sort qu'avec Échap, F11 ou un double-clic
                Title = "Mixtape";
                KeyDown += (s, e) => { if (e.Key == Key.Escape || e.Key == Key.F11) Close(); };
                MouseDoubleClick += (s, e) => Close();
                // fermer désactive la fenêtre : un deuxième Close() pendant la fermeture lève une erreur
                bool closing = false;
                Closing += (s, e) => closing = true;
                Deactivated += (s, e) => { if (!closing) Close(); };
                return;
            }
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

        protected override void OnClosed(EventArgs e)
        {
            _scene?.Detach();
            base.OnClosed(e);
        }
    }
}
