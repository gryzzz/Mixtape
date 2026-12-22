using System;
using System.Diagnostics;
using System.IO;
using System.Net.Http;
using System.Reflection;
using System.Text.Json;
using System.Threading.Tasks;

namespace Mixtape.Core
{
    /// <summary>Vérifie s'il existe une nouvelle version sur GitHub (gryzzz/mixtape).</summary>
    public static class Updater
    {
        public const string Repo = "gryzzz/mixtape";
        public static string ReleasesPage => $"https://github.com/{Repo}/releases/latest";

        public static Version Current =>
            Assembly.GetExecutingAssembly().GetName().Version ?? new Version(0, 0);

        public static string CurrentText => $"{Current.Major}.{Current.Minor}.{Math.Max(0, Current.Build)}";

        /// <summary>
        /// Télécharge l'installateur de la dernière version et le lance en mode silencieux.
        /// L'installateur ferme Mixtape, la remplace, puis la relance.
        /// </summary>
        public static async Task<bool> InstallAsync(IProgress<double> progress = null)
        {
            if (Distribution.IsStore) return false;
            try
            {
                var path = Path.Combine(Path.GetTempPath(), "Mixtape-Windows-Setup.exe");
                using (var http = new HttpClient { Timeout = TimeSpan.FromMinutes(10) })
                {
                    http.DefaultRequestHeaders.UserAgent.ParseAdd("Mixtape-Windows");
                    using var resp = await http.GetAsync($"https://github.com/{Repo}/releases/latest/download/Mixtape-Windows-Setup.exe",
                        HttpCompletionOption.ResponseHeadersRead);
                    if (!resp.IsSuccessStatusCode) return false;
                    long total = resp.Content.Headers.ContentLength ?? 0;
                    using var input = await resp.Content.ReadAsStreamAsync();
                    using var output = File.Create(path);
                    var buffer = new byte[81920];
                    long done = 0;
                    int n;
                    while ((n = await input.ReadAsync(buffer, 0, buffer.Length)) > 0)
                    {
                        await output.WriteAsync(buffer, 0, n);
                        done += n;
                        if (total > 0) progress?.Report((double)done / total);
                    }
                }
                Process.Start(new ProcessStartInfo(path, "/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS")
                {
                    UseShellExecute = true,
                });
                return true;
            }
            catch (Exception e) { Log.Error("mise à jour", e); return false; }
        }

        /// <summary>Renvoie le numéro de la nouvelle version, ou null s'il n'y en a pas.</summary>
        public static async Task<string> CheckAsync()
        {
            if (Distribution.IsStore) return null;   // le Store s'en charge
            try
            {
                using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(10) };
                http.DefaultRequestHeaders.UserAgent.ParseAdd("Mixtape-Windows");
                var json = await http.GetStringAsync($"https://api.github.com/repos/{Repo}/releases/latest");
                using var doc = JsonDocument.Parse(json);
                var tag = doc.RootElement.GetProperty("tag_name").GetString() ?? "";
                var text = tag.TrimStart('v', 'V');
                if (Version.TryParse(text, out var latest) && latest > Current) return text;
            }
            catch { }
            return null;
        }
    }
}
