using System.Collections.Generic;
using System.IO;
using System.Reflection;

namespace Mixtape.Core
{
    /// <summary>
    /// Mode démo : chanson et artiste inventés : paroles et pochette créées pour Mixtape, aucun contenu protégé.
    /// Sert à montrer l'app sans musique, et à filmer sans pochette ni paroles d'un vrai artiste.
    /// </summary>
    public static class DemoSong
    {
        public const string Id = "demo:mixtape";
        public const double Bpm = 84, Duration = 40.0;
        public const string Lrc =
            "[00:02.86]Bruxelles la nuit, les néons dans les yeux\n" +
            "[00:05.71]Moula dans la poche, on vise les cieux\n" +
            "[00:08.57]Décollage pour Casablanca, je déploie mes ailes\n" +
            "[00:11.43]212 sur l'écran, maman qui m'appelle\n" +
            "[00:14.29]City on fire, we never sleep\n" +
            "[00:17.14]Crown on my head, the love runs deep\n" +
            "[00:20.00]From London to Tokyo, the music don't stop\n" +
            "[00:22.86]Rocket to the moon, straight to the top\n" +
            "[00:25.71]Antwerpen in de nacht, de stad is van mij\n" +
            "[00:28.57]Doekoe komt later, vanavond ben ik vrij\n" +
            "[00:31.43]Fais tourner le son, que le quartier danse\n" +
            "[00:34.29]Champion du monde, on tente notre chance\n" +
            "[00:37.14]\n";

        public static TrackInfo Track() => new TrackInfo
        {
            Id = Id, Title = "De Bruxelles à Casa", Artist = "Mixtape", Album = "", Duration = Duration, Thumbnail = File("demo.jpg"),
        };

        public static LyricsResult Lyrics() => new LyricsResult { Kind = LyricsKind.Synced, Lines = LyricsService.Parse(Lrc) };

        /// <summary>Fichier embarqué dans Mixtape.exe (pochette, masque exact de l'artiste dessiné).</summary>
        public static byte[] File(string name)
        {
            using var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("Mixtape." + name);
            if (s == null) return null;
            using var ms = new MemoryStream();
            s.CopyTo(ms);
            return ms.ToArray();
        }
    }
}
