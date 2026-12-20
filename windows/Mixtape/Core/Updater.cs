using System;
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

        /// <summary>Renvoie le numéro de la nouvelle version, ou null s'il n'y en a pas.</summary>
        public static async Task<string> CheckAsync()
        {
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
