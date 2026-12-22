using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using Mixtape.Core;
using Forms = System.Windows.Forms;

namespace Mixtape.UI
{
    /// <summary>
    /// Place les petites fenêtres sur le bon écran. Tout est calculé en pixels : chaque écran peut avoir son
    /// propre agrandissement (100 %, 150 %…), les unités de WPF ne suffisent pas.
    /// </summary>
    public static class ScreenPlace
    {
        /// <summary>L'écran où se trouve la souris (null : aucun écran un instant).</summary>
        public static Forms.Screen Mouse
        {
            get { try { return Forms.Screen.FromPoint(Forms.Cursor.Position); } catch { return Forms.Screen.PrimaryScreen; } }
        }

        [DllImport("user32.dll")]
        private static extern IntPtr MonitorFromPoint(System.Drawing.Point point, uint flags);

        [DllImport("shcore.dll")]
        private static extern int GetDpiForMonitor(IntPtr monitor, int type, out uint x, out uint y);

        /// <summary>Place libre (sans la barre des tâches) sur l'écran de la souris, là où les fenêtres centrées s'ouvrent, en unités WPF.</summary>
        public static System.Windows.Size MouseArea
        {
            get
            {
                try
                {
                    var area = Mouse.WorkingArea;
                    var monitor = MonitorFromPoint(new System.Drawing.Point(area.Left + area.Width / 2, area.Top + area.Height / 2), 2);
                    if (GetDpiForMonitor(monitor, 0, out uint dpi, out _) == 0 && dpi > 0)
                        return new System.Windows.Size(area.Width * 96.0 / dpi, area.Height * 96.0 / dpi);
                }
                catch { }
                return new System.Windows.Size(SystemParameters.WorkArea.Width, SystemParameters.WorkArea.Height);
            }
        }

        /// <summary>L'écran du fond d'écran Mixtape.</summary>
        public static Forms.Screen Wallpaper
        {
            get
            {
                var screens = Forms.Screen.AllScreens;
                int i = Settings.Current.ScreenIndex;
                return i >= 0 && i < screens.Length ? screens[i] : Forms.Screen.PrimaryScreen;
            }
        }

        /// <summary>
        /// Coin haut gauche d'une fenêtre collée en bas de `area` : à droite, ou au milieu si `centered`.
        /// Plus grande que l'écran, elle garde son haut visible.
        /// </summary>
        public static (int X, int Y) Bottom(Rectangle area, int width, int height, int margin, bool centered)
        {
            int x = centered ? area.Left + (area.Width - width) / 2 : area.Right - width - margin;
            int y = area.Bottom - height - margin;
            return (Math.Max(area.Left, x), Math.Max(area.Top, y));
        }

        /// <summary>Pose une fenêtre déjà affichée en bas de cet écran (`margin` en unités WPF).</summary>
        public static void PutAtBottom(Window window, Forms.Screen screen, double margin, bool centered)
        {
            var hwnd = new WindowInteropHelper(window).Handle;
            if (screen == null || hwnd == IntPtr.Zero) return;
            // deux passages : arrivée sur un écran à l'agrandissement différent, la fenêtre change de taille en pixels
            for (int pass = 0; pass < 2; pass++)
            {
                window.UpdateLayout();
                double k = VisualTreeHelper.GetDpi(window).DpiScaleX;
                var (x, y) = Bottom(screen.WorkingArea, (int)Math.Ceiling(window.ActualWidth * k), (int)Math.Ceiling(window.ActualHeight * k),
                                    (int)Math.Round(margin * k), centered);
                Native.MoveTo(hwnd, x, y);
            }
        }
    }
}
