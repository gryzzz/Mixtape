using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32;

namespace Mixtape.Core
{
    /// <summary>Appels Windows : fond d'écran derrière les icônes, démarrage, économiseur.</summary>
    public static class Native
    {
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr FindWindow(string cls, string name);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string name);

        [DllImport("user32.dll")]
        private static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam,
            uint flags, uint timeout, out IntPtr result);

        private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern IntPtr SetParent(IntPtr child, IntPtr parent);

        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr hWnd, IntPtr insertAfter, int x, int y, int cx, int cy, uint flags);

        [DllImport("user32.dll")]
        private static extern int GetWindowLong(IntPtr hWnd, int index);

        [DllImport("user32.dll")]
        private static extern int SetWindowLong(IntPtr hWnd, int index, int value);

        [DllImport("user32.dll")]
        private static extern bool SetLayeredWindowAttributes(IntPtr hWnd, uint key, byte alpha, uint flags);

        [DllImport("user32.dll")]
        public static extern bool IsWindow(IntPtr hWnd);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern bool SystemParametersInfo(uint action, uint param, StringBuilder value, uint winIni);

        [DllImport("shell32.dll")]
        private static extern int SHQueryUserNotificationState(out int state);

        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        private static extern bool IsZoomed(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool IsIconic(IntPtr hWnd);

        [StructLayout(LayoutKind.Sequential)]
        private struct RECT { public int Left, Top, Right, Bottom; }

        [DllImport("user32.dll")]
        private static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetClassName(IntPtr hWnd, StringBuilder name, int max);

        /// <summary>
        /// Mode économie : vrai si une app est en plein écran (jeu, film, présentation)
        /// ou si la fenêtre active cache tout l'écran du fond d'écran.
        /// </summary>
        public static bool DesktopHidden(System.Drawing.Rectangle screen)
        {
            try
            {
                if (SHQueryUserNotificationState(out int state) == 0 && (state == 2 || state == 3 || state == 4))
                    return true;
                var fg = GetForegroundWindow();
                if (fg == IntPtr.Zero || IsIconic(fg)) return false;
                var cls = new StringBuilder(64);
                GetClassName(fg, cls, cls.Capacity);
                var c = cls.ToString();
                if (c == "Progman" || c == "WorkerW" || c == "Shell_TrayWnd") return false;
                if (!GetWindowRect(fg, out var r)) return false;
                bool sameScreen = r.Left < screen.Right && r.Right > screen.Left && r.Top < screen.Bottom && r.Bottom > screen.Top;
                if (!sameScreen) return false;
                if (IsZoomed(fg)) return true;
                int w = r.Right - r.Left, h = r.Bottom - r.Top;
                return w >= screen.Width * 0.97 && h >= screen.Height * 0.9;
            }
            catch { return false; }
        }

        [DllImport("user32.dll")]
        public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint modifiers, uint vk);

        [DllImport("user32.dll")]
        public static extern bool UnregisterHotKey(IntPtr hWnd, int id);

        private const int GWL_STYLE = -16;
        private const int GWL_EXSTYLE = -20;
        private const int WS_CHILD = 0x40000000;
        private const int WS_POPUP = unchecked((int)0x80000000);
        private const int WS_EX_LAYERED = 0x00080000;
        private const uint SWP_NOACTIVATE = 0x0010;
        private const uint SWP_SHOWWINDOW = 0x0040;
        private const uint SWP_NOZORDER = 0x0004;

        public static IntPtr DesktopHost { get; private set; }

        [DllImport("user32.dll")]
        private static extern IntPtr GetParent(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern IntPtr CreateWindowEx(int exStyle, string cls, string name, int style,
            int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param);

        [DllImport("user32.dll")]
        private static extern bool DestroyWindow(IntPtr hWnd);

        /// <summary>Fenêtre porteuse (Windows 11 24H2) : la seule chose que le bureau accepte d'afficher.</summary>
        private static IntPtr _carrier;

        /// <summary>Vrai quand le bureau de Windows est là (faux pendant un redémarrage d'Explorer).</summary>
        public static bool DesktopReady =>
            FindWindow("Progman", null) != IntPtr.Zero && FindWindow("Shell_TrayWnd", null) != IntPtr.Zero;

        /// <summary>Supprime la fenêtre porteuse. À appeler quand plus rien n'est dedans.</summary>
        public static void ReleaseCarrier()
        {
            if (_carrier != IntPtr.Zero && IsWindow(_carrier)) DestroyWindow(_carrier);
            _carrier = IntPtr.Zero;
        }

        private const int WS_EX_TOOLWINDOW = 0x00000080;
        private const int WS_EX_NOACTIVATE = 0x08000000;
        private const int WS_EX_APPWINDOW = 0x00040000;
        private static readonly IntPtr HWND_BOTTOM = new IntPtr(1);

        /// <summary>
        /// Place une fenêtre derrière les icônes du bureau (technique « WorkerW »).
        /// Gère Windows 10/11 et le nouveau fonctionnement de Windows 11 24H2.
        /// x, y, w, h : position en pixels, relative au coin haut-gauche de l'ensemble des écrans.
        /// Vérifie le résultat : renvoie false si la fenêtre n'est pas vraiment rattachée au bureau.
        /// </summary>
        public static bool AttachToDesktop(IntPtr hwnd, int x, int y, int w, int h)
        {
            var progman = FindWindow("Progman", null);
            if (progman == IntPtr.Zero) { Log.Write("Bureau : Progman introuvable"); return false; }

            // Demande à Explorer de créer la couche « WorkerW » derrière les icônes
            SendMessageTimeout(progman, 0x052C, new IntPtr(0xD), new IntPtr(0x1), 0, 1000, out _);
            SendMessageTimeout(progman, 0x052C, IntPtr.Zero, IntPtr.Zero, 0, 1000, out _);

            // Windows 11 24H2 et plus récent : les icônes (SHELLDLL_DefView) restent DANS Progman,
            // et la couche WorkerW est une fille de Progman.
            var defInProgman = FindWindowEx(progman, IntPtr.Zero, "SHELLDLL_DefView", null);

            // Ancien fonctionnement : les icônes partent dans une WorkerW à part ; la couche du fond
            // est la WorkerW suivante. On ne la cherche que dans ce cas : sur 24H2, la « WorkerW suivante »
            // est une fenêtre cachée sans rapport (le fond d'écran devenait invisible).
            IntPtr workerw = IntPtr.Zero;
            if (defInProgman == IntPtr.Zero)
            {
                EnumWindows((top, _) =>
                {
                    if (top == progman) return true;
                    var shell = FindWindowEx(top, IntPtr.Zero, "SHELLDLL_DefView", null);
                    if (shell != IntPtr.Zero)
                    {
                        workerw = FindWindowEx(IntPtr.Zero, top, "WorkerW", null);
                        return false;
                    }
                    return true;
                }, IntPtr.Zero);
            }

            int style = GetWindowLong(hwnd, GWL_STYLE);
            SetWindowLong(hwnd, GWL_STYLE, (style & ~WS_POPUP) | WS_CHILD);

            if (workerw != IntPtr.Zero && IsWindowVisible(workerw))
            {
                SetParent(hwnd, workerw);
                SetWindowPos(hwnd, IntPtr.Zero, x, y, w, h, SWP_NOZORDER | SWP_NOACTIVATE | SWP_SHOWWINDOW);
                DesktopHost = workerw;
                bool ok = GetParent(hwnd) == workerw;
                Log.Write($"Bureau : WorkerW à part → {(ok ? "ok" : "échec")}");
                if (ok) return true;
            }

            // 24H2 : on se glisse dans Progman, juste sous les icônes. Ce bureau-là n'affiche que les
            // fenêtres « layered », et WPF retire ce style de ses propres fenêtres : le fond d'écran y était
            // rattaché mais invisible. On passe donc par une fenêtre porteuse Win32 qui garde ce style.
            var def = defInProgman != IntPtr.Zero ? defInProgman : FindWindowEx(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
            var old = _carrier;
            const int WS_VISIBLE = 0x10000000, WS_CLIPCHILDREN = 0x02000000;
            _carrier = CreateWindowEx(WS_EX_LAYERED | WS_EX_NOACTIVATE, "Static", "Mixtape", WS_CHILD | WS_VISIBLE | WS_CLIPCHILDREN,
                x, y, w, h, progman, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
            if (_carrier == IntPtr.Zero)
            {
                Log.Write($"Bureau : fenêtre porteuse refusée (erreur {Marshal.GetLastWin32Error()})");
                return false;
            }
            SetLayeredWindowAttributes(_carrier, 0, 255, 0x2);
            SetParent(hwnd, _carrier);
            if (old != IntPtr.Zero && IsWindow(old)) DestroyWindow(old);
            SetWindowPos(hwnd, IntPtr.Zero, 0, 0, w, h, SWP_NOZORDER | SWP_NOACTIVATE | SWP_SHOWWINDOW);
            SetWindowPos(_carrier, def, x, y, w, h, SWP_NOACTIVATE | SWP_SHOWWINDOW | (def != IntPtr.Zero ? 0 : SWP_NOZORDER));
            // la couche WorkerW de Progman passe sous nous
            var inner = FindWindowEx(progman, IntPtr.Zero, "WorkerW", null);
            if (inner != IntPtr.Zero) SetWindowPos(inner, HWND_BOTTOM, 0, 0, 0, 0, 0x0001 | 0x0002 | SWP_NOACTIVATE);
            DesktopHost = _carrier;
            bool attached = GetParent(hwnd) == _carrier && GetParent(_carrier) == progman;
            Log.Write($"Bureau : dans Progman (icônes {(def != IntPtr.Zero ? "trouvées" : "introuvables")}) → {(attached ? "ok" : "échec")}");
            return attached;
        }

        /// <summary>Replace la fenêtre rattachée (WPF la redimensionne parfois après coup).</summary>
        public static void Reposition(IntPtr hwnd, int x, int y, int w, int h)
        {
            if (DesktopHost == IntPtr.Zero) return;
            if (DesktopHost == _carrier)
            {
                SetWindowPos(_carrier, IntPtr.Zero, x, y, w, h, SWP_NOZORDER | SWP_NOACTIVATE | SWP_SHOWWINDOW);
                SetWindowPos(hwnd, IntPtr.Zero, 0, 0, w, h, SWP_NOZORDER | SWP_NOACTIVATE | SWP_SHOWWINDOW);
                return;
            }
            var def = FindWindowEx(DesktopHost, IntPtr.Zero, "SHELLDLL_DefView", null);
            SetWindowPos(hwnd, def != IntPtr.Zero ? def : IntPtr.Zero, x, y, w, h,
                SWP_NOACTIVATE | SWP_SHOWWINDOW | (def != IntPtr.Zero ? 0 : SWP_NOZORDER));
        }

        /// <summary>Vrai si la fenêtre est toujours rattachée au bureau (Explorer peut redémarrer).</summary>
        public static bool StillAttached(IntPtr hwnd) =>
            DesktopHost != IntPtr.Zero && IsWindow(DesktopHost) && GetParent(hwnd) == DesktopHost;

        /// <summary>
        /// Plan B si le bureau refuse : fenêtre normale plein écran, tout au fond, sous toutes les autres,
        /// absente d'Alt+Tab et de la barre des tâches. Les icônes du bureau sont alors cachées.
        /// x, y, w, h en pixels écran.
        /// </summary>
        public static void PlaceAtBottom(IntPtr hwnd, int x, int y, int w, int h)
        {
            SetParent(hwnd, IntPtr.Zero);
            ReleaseCarrier();
            int style = GetWindowLong(hwnd, GWL_STYLE);
            SetWindowLong(hwnd, GWL_STYLE, (style & ~WS_CHILD) | WS_POPUP);
            int ex = GetWindowLong(hwnd, GWL_EXSTYLE);
            SetWindowLong(hwnd, GWL_EXSTYLE, (ex & ~WS_EX_APPWINDOW & ~WS_EX_LAYERED) | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE);
            DesktopHost = IntPtr.Zero;
            SetWindowPos(hwnd, HWND_BOTTOM, x, y, w, h, SWP_NOACTIVATE | SWP_SHOWWINDOW);
        }

        /// <summary>Renvoie la fenêtre tout au fond (plan B), sans l'activer.</summary>
        public static void SendToBottom(IntPtr hwnd) =>
            SetWindowPos(hwnd, HWND_BOTTOM, 0, 0, 0, 0, 0x0001 | 0x0002 | SWP_NOACTIVATE);

        /// <summary>Déplace une fenêtre, en pixels écran, sans changer sa taille ni l'activer.</summary>
        public static void MoveTo(IntPtr hwnd, int x, int y) =>
            SetWindowPos(hwnd, IntPtr.Zero, x, y, 0, 0, 0x0001 | SWP_NOZORDER | SWP_NOACTIVATE);

        /// <summary>Redessine le vrai fond d'écran (à la fermeture).</summary>
        public static void RefreshWallpaper()
        {
            try
            {
                var sb = new StringBuilder(520);
                if (SystemParametersInfo(0x0073, (uint)sb.Capacity, sb, 0))
                    SystemParametersInfo(0x0014, 0, sb, 0x02);
            }
            catch { }
        }

        // ── Lancer au démarrage ─────────────────────────────────────

        private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";

        public static bool LaunchAtLogin
        {
            get
            {
                using var key = Registry.CurrentUser.OpenSubKey(RunKey);
                return key?.GetValue("Mixtape") != null;
            }
            set
            {
                using var key = Registry.CurrentUser.CreateSubKey(RunKey);
                if (value) key.SetValue("Mixtape", "\"" + Environment.ProcessPath + "\"");
                else key.DeleteValue("Mixtape", false);
            }
        }

        // ── Économiseur d'écran ─────────────────────────────────────

        public static string ScreensaverPath =>
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Programs", "Mixtape", "Mixtape.scr");

        /// <summary>Copie l'app en « Mixtape.scr », la choisit comme économiseur, puis ouvre les réglages.</summary>
        public static bool InstallScreensaver()
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(ScreensaverPath));
                File.Copy(Environment.ProcessPath, ScreensaverPath, true);
                using (var key = Registry.CurrentUser.CreateSubKey(@"Control Panel\Desktop"))
                {
                    key.SetValue("SCRNSAVE.EXE", ScreensaverPath);
                    key.SetValue("ScreenSaveActive", "1");
                    if (key.GetValue("ScreenSaveTimeOut") == null) key.SetValue("ScreenSaveTimeOut", "300");
                }
                Process.Start(new ProcessStartInfo("control.exe", "desk.cpl,,@screensaver") { UseShellExecute = true });
                return true;
            }
            catch { return false; }
        }

        /// <summary>
        /// L'économiseur est une copie de l'app : après une mise à jour, elle restait à l'ancienne version.
        /// Refaite au démarrage si elle est différente.
        /// </summary>
        public static void RefreshScreensaver()
        {
            try
            {
                var exe = Environment.ProcessPath;
                if (!File.Exists(ScreensaverPath) || string.Equals(exe, ScreensaverPath, StringComparison.OrdinalIgnoreCase)) return;
                if (FileVersionInfo.GetVersionInfo(ScreensaverPath).FileVersion == FileVersionInfo.GetVersionInfo(exe).FileVersion
                    && new FileInfo(ScreensaverPath).Length == new FileInfo(exe).Length) return;
                File.Copy(exe, ScreensaverPath, true);
                Log.Write("économiseur mis à jour");
            }
            catch (Exception e) { Log.Error("mise à jour de l'économiseur", e); }
        }

        public static void RemoveScreensaver()
        {
            try
            {
                using (var key = Registry.CurrentUser.CreateSubKey(@"Control Panel\Desktop"))
                {
                    var current = key.GetValue("SCRNSAVE.EXE") as string;
                    if (current != null && current.EndsWith("Mixtape.scr", StringComparison.OrdinalIgnoreCase))
                        key.DeleteValue("SCRNSAVE.EXE", false);
                }
                if (File.Exists(ScreensaverPath)) File.Delete(ScreensaverPath);
            }
            catch { }
        }

        /// <summary>Désinstalle : réglages, démarrage, économiseur, puis l'app elle-même.</summary>
        public static void Uninstall()
        {
            LaunchAtLogin = false;
            RemoveScreensaver();
            try { if (Directory.Exists(Settings.Folder)) Directory.Delete(Settings.Folder, true); } catch { }
            RefreshWallpaper();

            var exe = Environment.ProcessPath;
            var dir = Path.GetDirectoryName(exe);
            var uninstaller = Path.Combine(dir, "unins000.exe");
            if (File.Exists(uninstaller))
            {
                // Installé avec l'installateur : on lance son désinstalleur
                Process.Start(new ProcessStartInfo(uninstaller, "/SILENT") { UseShellExecute = true });
            }
            else
            {
                // Version portable : on supprime l'exe après la fermeture
                Process.Start(new ProcessStartInfo("cmd.exe",
                    $"/c timeout /t 2 /nobreak >nul & del /f /q \"{exe}\"")
                { CreateNoWindow = true, UseShellExecute = false });
            }
        }
    }
}
