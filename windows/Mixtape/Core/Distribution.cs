using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading.Tasks;
using Windows.ApplicationModel;

namespace Mixtape.Core
{
    /// <summary>
    /// D'où vient cette copie de Mixtape. Installée par le Microsoft Store (paquet MSIX), Windows s'occupe des mises à
    /// jour, du démarrage et de la désinstallation, et garde les réglages dans un dossier privé.
    /// </summary>
    public static class Distribution
    {
        /// <summary>Même nom que dans windows/store/AppxManifest.xml.</summary>
        public const string StartupTaskId = "MixtapeStartup";

        private const int NoPackage = 15700;   // APPMODEL_ERROR_NO_PACKAGE

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetCurrentPackageFamilyName(ref int length, StringBuilder name);

        /// <summary>Nom de famille du paquet, vide hors du Store.</summary>
        public static readonly string PackageFamily = ReadFamily();

        public static bool IsStore => PackageFamily.Length > 0;

        private static string ReadFamily()
        {
            try
            {
                int length = 0;
                if (GetCurrentPackageFamilyName(ref length, null) == NoPackage || length <= 0) return "";
                var name = new StringBuilder(length);
                return GetCurrentPackageFamilyName(ref length, name) == 0 ? name.ToString() : "";
            }
            catch { return ""; }
        }

        // ── Dossiers ────────────────────────────────────────────────

        /// <summary>
        /// Chemin à donner à une autre app (l'Explorateur). Dans un paquet, Windows range les nouveaux fichiers
        /// d'AppData dans un dossier privé que les autres apps ne trouvent pas à l'adresse habituelle.
        /// </summary>
        public static string Visible(string path)
        {
            if (!IsStore) return path;
            var moved = Private(path, PackageFamily,
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData));
            return File.Exists(moved) || Directory.Exists(moved) ? moved : path;
        }

        /// <summary>Le même fichier dans le dossier privé du paquet ; un chemin hors d'AppData ne change pas.</summary>
        public static string Private(string path, string family, string roaming, string local)
        {
            string Under(string root) =>
                path.StartsWith(root + "\\", StringComparison.OrdinalIgnoreCase) ? path.Substring(root.Length + 1) : null;
            var cache = local + "\\Packages\\" + family + "\\LocalCache\\";
            if (Under(roaming) is string r) return cache + "Roaming\\" + r;
            if (Under(local) is string l && !l.StartsWith("Packages\\", StringComparison.OrdinalIgnoreCase)) return cache + "Local\\" + l;
            return path;
        }

        // ── Ouvrir au démarrage ─────────────────────────────────────

        /// <summary>« Ouvrir au démarrage », version Store. Task.Run : attendre ici ne bloque pas la réponse de Windows.</summary>
        public static bool StartupEnabled
        {
            get
            {
                try
                {
                    var state = Task.Run(async () => (await StartupTask.GetAsync(StartupTaskId)).State).GetAwaiter().GetResult();
                    return state == StartupTaskState.Enabled || state == StartupTaskState.EnabledByPolicy;
                }
                catch (Exception e) { Log.Error("démarrage (Store)", e); return false; }
            }
            set
            {
                try
                {
                    var state = Task.Run(async () =>
                    {
                        var task = await StartupTask.GetAsync(StartupTaskId);
                        if (value) return await task.RequestEnableAsync();
                        task.Disable();
                        return task.State;
                    }).GetAwaiter().GetResult();
                    // coupé à la main dans Windows : seule la personne peut le remettre, au même endroit
                    if (value && state == StartupTaskState.DisabledByUser) OpenSettings("ms-settings:startupapps");
                }
                catch (Exception e) { Log.Error("démarrage (Store)", e); }
            }
        }

        public static bool OpenSettings(string page)
        {
            try { Process.Start(new ProcessStartInfo(page) { UseShellExecute = true }); return true; }
            catch (Exception e) { Log.Error("réglages de Windows", e); return false; }
        }
    }
}
