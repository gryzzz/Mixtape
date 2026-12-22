using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

// Vidéos de l'utilisateur : même logique que mac/Sources/App/OwnClips.swift.

namespace Mixtape.Core
{
    /// <summary>
    /// Vidéos choisies pour un titre précis. Elles sont copiées dans %LOCALAPPDATA%\Mixtape\Clips\Own :
    /// l'original peut être déplacé ou supprimé. Pas d'index : le nom commence par l'empreinte de la clé du titre.
    /// </summary>
    public static class OwnClips
    {
        /// <summary>Formats proposés à l'utilisateur.</summary>
        public static readonly string[] Extensions = { ".mp4", ".m4v", ".mov", ".wmv" };

        private static string Folder => Path.Combine(MusicVideoService.Folder, "Own");

        /// <summary>La vidéo gardée pour ce titre (la plus récente), ou null.</summary>
        public static string Find(string key) => Existing(key).FirstOrDefault();

        /// <summary>
        /// Garde une copie de la vidéo. Chaque copie a un nom neuf : l'ancienne peut être encore ouverte par le lecteur.
        /// </summary>
        public static async Task<bool> StoreAsync(string source, string key)
        {
            string temp = null;
            try
            {
                Directory.CreateDirectory(Folder);
                temp = Path.Combine(Folder, "copie-" + Guid.NewGuid().ToString("N") + ".part");
                await Task.Run(() => File.Copy(source, temp));
                var name = MusicVideoMatch.Hash(key) + "-" + DateTime.UtcNow.Ticks.ToString("d20");
                File.Move(temp, Path.Combine(Folder, name + Path.GetExtension(source).ToLowerInvariant()));
                return true;
            }
            catch (Exception e)
            {
                Log.Error("copie de la vidéo", e);
                try { if (temp != null) File.Delete(temp); } catch { }
                return false;
            }
        }

        /// <summary>
        /// Supprime les anciennes copies de ce titre (jamais l'original). Le lecteur met un instant à lâcher
        /// le fichier : on réessaie pendant quelques secondes. `keepNewest` : garde la dernière choisie.
        /// </summary>
        public static async Task<bool> RemoveAsync(string key, bool keepNewest = false)
        {
            for (int attempt = 0; attempt < 14; attempt++)
            {
                bool left = false;
                foreach (var file in Existing(key).Skip(keepNewest ? 1 : 0))
                {
                    try { File.Delete(file); }
                    catch { left = true; }
                }
                if (!left) return true;
                await Task.Delay(500);
            }
            Log.Write("vidéo encore ouverte : suppression impossible");
            return false;
        }

        private static List<string> Existing(string key)
        {
            try
            {
                if (string.IsNullOrEmpty(key) || !Directory.Exists(Folder)) return new List<string>();
                return Directory.GetFiles(Folder, MusicVideoMatch.Hash(key) + "-*")
                    .Where(f => Extensions.Contains(Path.GetExtension(f).ToLowerInvariant()))
                    .OrderByDescending(f => Path.GetFileName(f), StringComparer.Ordinal).ToList();
            }
            catch { return new List<string>(); }
        }
    }

    /// <summary>
    /// Dossier « Mes clips » (Vidéos\Mixtape) : une vidéo nommée « Artiste - Titre » se lance toute seule.
    /// Les fichiers sont lus sur place : jamais copiés, modifiés ou supprimés.
    /// </summary>
    public static class ClipFolder
    {
        public static string Folder
        {
            get
            {
                var videos = Environment.GetFolderPath(Environment.SpecialFolder.MyVideos);
                if (string.IsNullOrEmpty(videos))
                    videos = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Videos");
                return Path.Combine(videos, "Mixtape");
            }
        }

        private static readonly Regex Noise = new Regex(
            @"\s*[\(\[][^\)\]]*\b(official|officiel|officielle|video|vidéo|clip|audio|lyrics?|paroles|visuali[sz]er|hd|hq|4k)\b[^\)\]]*[\)\]]",
            RegexOptions.IgnoreCase);

        /// <summary>
        /// Le nom du fichier (sans extension) désigne-t-il ce morceau ? « Artiste - Titre » ou « Titre - Artiste ».
        /// Même artiste ET même titre exact ; un nom sans tiret ne correspond jamais.
        /// </summary>
        public static bool Matches(string name, string artist, string title)
        {
            if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(artist) || string.IsNullOrWhiteSpace(title)) return false;
            var text = Noise.Replace(name.Replace('–', '-').Replace('—', '-'), "");
            text = Regex.Replace(text, @"\s+", " ").Trim();
            var artists = LyricsMatch.Artists(artist);
            var titles = LyricsMatch.TitleVariants(title);
            bool Same(string a, string t) => LyricsMatch.SameArtist(a, artists) && LyricsMatch.ExactTitle(t, titles);
            // le titre peut contenir un tiret lui aussi : on essaie chaque coupure
            for (int dash = text.IndexOf(" - ", StringComparison.Ordinal); dash >= 0; dash = text.IndexOf(" - ", dash + 1, StringComparison.Ordinal))
            {
                string left = text.Substring(0, dash).Trim(), right = text.Substring(dash + 3).Trim();
                if (left.Length == 0 || right.Length == 0) continue;
                if (Same(left, right) || Same(right, left)) return true;
            }
            return false;
        }

        /// <summary>La vidéo du dossier pour ce morceau, ou null. `busy` : elle est là, mais encore en cours de copie.</summary>
        public static string Find(string artist, string title, out bool busy)
        {
            busy = false;
            try
            {
                if (!Directory.Exists(Folder)) return null;
                foreach (var file in Directory.GetFiles(Folder).OrderBy(f => f, StringComparer.OrdinalIgnoreCase))
                {
                    if (!OwnClips.Extensions.Contains(Path.GetExtension(file).ToLowerInvariant())) continue;
                    if (!Matches(Path.GetFileNameWithoutExtension(file), artist, title)) continue;
                    try
                    {
                        // refusé tant qu'un autre programme écrit dedans
                        using (var s = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete))
                            if (s.Length > 0) return file;
                        busy = true;
                    }
                    catch (IOException) { busy = true; }
                    catch (UnauthorizedAccessException) { }
                }
            }
            catch (Exception e) { Log.Error("dossier de clips", e); }
            return null;
        }

        /// <summary>Change quand un fichier est ajouté, renommé ou retiré.</summary>
        public static DateTime Stamp()
        {
            try { return Directory.Exists(Folder) ? Directory.GetLastWriteTimeUtc(Folder) : DateTime.MinValue; }
            catch { return DateTime.MinValue; }
        }

        /// <summary>Crée le dossier si besoin et l'ouvre dans l'Explorateur.</summary>
        public static void Open()
        {
            try
            {
                Directory.CreateDirectory(Folder);
                System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(Folder) { UseShellExecute = true });
            }
            catch (Exception e) { Log.Error("ouvrir le dossier de clips", e); }
        }
    }
}
