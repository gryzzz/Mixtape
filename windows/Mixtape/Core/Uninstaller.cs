using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.CompilerServices;
using System.Threading;
using System.Windows;
using Microsoft.Win32;

namespace Mixtape.Core
{
    /// <summary>
    /// Désinstallation en un clic, et fermeture propre quand l'installateur ou le désinstalleur le demande.
    /// La suppression elle-même est faite par le désinstalleur (windows/installer.iss) : un seul endroit à tenir à jour.
    /// </summary>
    public static class Uninstaller
    {
        /// <summary>Signal posé par l'installateur (même nom dans installer.iss).</summary>
        public const string QuitSignal = "Mixtape.Quit";

        private const string UninstallKey =
            @"Software\Microsoft\Windows\CurrentVersion\Uninstall\{8F2C7A31-5B6E-4D0A-9C1E-6D3B2F7A9E41}_is1";

        /// <summary>Façon de quitter : l'app y met sa propre méthode (qui retire aussi l'icône près de l'horloge).</summary>
        public static Action Quit { get; set; } = () =>
        {
            Application.Current?.Shutdown();
            Native.RefreshWallpaper();
        };

        /// <summary>Attend le signal en arrière-plan, dans l'app comme dans l'économiseur.</summary>
        [ModuleInitializer]
        internal static void ListenForQuit()
        {
            try
            {
                var signal = new EventWaitHandle(false, EventResetMode.ManualReset, QuitSignal);
                new Thread(() =>
                {
                    signal.WaitOne();
                    Application.Current?.Dispatcher.BeginInvoke(new Action(() =>
                    {
                        try { Quit(); }
                        catch (Exception e) { Log.Error("fermeture demandée par l'installateur", e); }
                    }));
                    // une fenêtre bloquée ne doit pas empêcher la mise à jour
                    Thread.Sleep(4000);
                    Environment.Exit(0);
                })
                { IsBackground = true, Name = "Mixtape.Quit" }.Start();
            }
            catch (Exception e) { Log.Error("signal de fermeture", e); }
        }

        /// <summary>
        /// Une seule question, puis le désinstalleur ferme Mixtape et enlève tout.
        /// Renvoie true si la désinstallation a commencé.
        /// </summary>
        public static bool ConfirmAndRun()
        {
            if (Distribution.IsStore)
            {
                MessageBox.Show(
                    L.T("Mixtape vient du Microsoft Store. Les paramètres de Windows vont s'ouvrir : cherche Mixtape, puis clique sur « Désinstaller »."),
                    "Mixtape", MessageBoxButton.OK, MessageBoxImage.Information);
                Distribution.OpenSettings("ms-settings:appsfeatures");
                return false;
            }
            var exe = Environment.ProcessPath ?? "";
            if (IsScoop(exe))
            {
                MessageBox.Show(
                    L.T("Mixtape a été installée avec Scoop. Pour la désinstaller, ouvre PowerShell et tape :") + "\n\nscoop uninstall mixtape",
                    "Mixtape", MessageBoxButton.OK, MessageBoxImage.Information);
                return false;
            }

            var uninstaller = Find(exe);
            if (uninstaller == null)
            {
                MessageBox.Show(
                    L.T("Le désinstalleur est introuvable. Les paramètres de Windows vont s'ouvrir : cherche Mixtape dans la liste."),
                    "Mixtape", MessageBoxButton.OK, MessageBoxImage.Information);
                Open("ms-settings:appsfeatures", "");
                return false;
            }

            var answer = MessageBox.Show(
                L.T("Désinstaller Mixtape ? L'app, l'économiseur d'écran et tes réglages seront supprimés."),
                "Mixtape", MessageBoxButton.YesNo, MessageBoxImage.Question);
            // la réponse est déjà donnée : pas de deuxième question du désinstalleur
            return answer == MessageBoxResult.Yes && Open(uninstaller, "/SILENT /SUPPRESSMSGBOXES /NORESTART");
        }

        /// <summary>Le désinstalleur à côté de l'app, sinon celui que Windows connaît ; null si aucun.</summary>
        private static string Find(string exe)
        {
            try
            {
                var beside = Path.Combine(Path.GetDirectoryName(exe) ?? "", "unins000.exe");
                if (File.Exists(beside)) return beside;
                using var key = Registry.CurrentUser.OpenSubKey(UninstallKey);
                var known = PathOf(key?.GetValue("UninstallString") as string);
                return known != null && File.Exists(known) ? known : null;
            }
            catch (Exception e) { Log.Error("recherche du désinstalleur", e); return null; }
        }

        private static bool Open(string file, string arguments)
        {
            try
            {
                Process.Start(new ProcessStartInfo(file, arguments) { UseShellExecute = true });
                return true;
            }
            catch (Exception e) { Log.Error("désinstallation", e); return false; }
        }

        /// <summary>Installée par Scoop : c'est à Scoop de la retirer.</summary>
        public static bool IsScoop(string exe) =>
            (exe ?? "").Replace('/', '\\').Contains(@"\scoop\apps\", StringComparison.OrdinalIgnoreCase);

        /// <summary>
        /// Chemin tiré de la commande enregistrée par Windows (« "C:\…\unins000.exe" »).
        /// Seulement un désinstalleur Inno Setup : rien d'autre n'est jamais lancé.
        /// </summary>
        public static string PathOf(string command)
        {
            var path = (command ?? "").Trim();
            if (path.StartsWith("\""))
            {
                int end = path.IndexOf('"', 1);
                path = end < 0 ? "" : path.Substring(1, end - 1);
            }
            int slash = path.LastIndexOf('\\');
            var name = path.Substring(slash + 1);
            return slash > 0 && name.StartsWith("unins", StringComparison.OrdinalIgnoreCase)
                && name.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ? path : null;
        }
    }
}
