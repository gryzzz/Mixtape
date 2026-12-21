using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;

namespace Mixtape.Core
{
    /// <summary>
    /// Ticket GitHub pré-rempli (« Signaler un bug », « Paroles décalées sur ce titre »).
    /// Rien n'est envoyé tout seul : le ticket s'ouvre dans le navigateur, l'utilisateur le relit et décide.
    /// Le journal n'est jamais mis dans l'adresse : on propose seulement d'ouvrir son dossier.
    /// </summary>
    public sealed class BugReport
    {
        public enum Kinds { Bug, LyricsOffset }

        public Kinds Kind = Kinds.Bug;
        public string Version = "";
        public string OsName = "";
        public string Source = "";
        public string Title;
        public string Artist;
        /// <summary>Décalage réglé pour ce titre, déjà mis en forme (« +0,3 s »).</summary>
        public string TrackOffset = "0 s";
        public string GlobalOffset = "";
        public string Latency = "";
        public string LyricsStyle = "";
        public string LyricsState = "";
        /// <summary>Identifiant public du titre (Spotify) : aide à retrouver les paroles.</summary>
        public string TrackId;
        /// <summary>Une note en plus (ex. où trouver le journal).</summary>
        public string Extra;

        public const string Base = "https://github.com/gryzzz/mixtape/issues/new";
        /// <summary>GitHub et les navigateurs refusent les adresses trop longues (~8 000 caractères).</summary>
        public const int MaxLength = 4000;
        public const int MaxField = 120;

        public string Label => Kind == Kinds.LyricsOffset ? "lyrics" : "bug";

        /// <summary>« Artiste – Titre »</summary>
        public string Song
        {
            get
            {
                var t = Clip(Title ?? "");
                var a = Clip(Artist ?? "");
                if (t.Length == 0 && a.Length == 0) return null;
                if (a.Length == 0) return t;
                if (t.Length == 0) return a;
                return a + " – " + t;
            }
        }

        public string IssueTitle => Kind == Kinds.LyricsOffset
            ? L.T("Paroles décalées : ") + (Song ?? "?")
            : L.T("Bug : ");

        public string Body()
        {
            var sb = new StringBuilder();
            sb.Append("### ").Append(L.T("Que s'est-il passé ?")).Append("\n\n");
            if (Kind == Kinds.LyricsOffset)
            {
                sb.Append(L.T("Les paroles arrivent : trop tôt / trop tard (garde la bonne réponse), d'environ … s")).Append('\n');
                sb.Append(L.T("À quel moment du titre ? (ex. 1:20)")).Append("\n\n");
            }
            else
            {
                sb.Append(L.T("Décris ce que tu faisais, ce que tu attendais et ce qui s'est passé. Une capture d'écran aide beaucoup.")).Append("\n\n");
            }
            sb.Append("\n### ").Append(L.T("Informations")).Append("\n\n");
            var info = new List<(string, string)>
            {
                (L.T("Version de Mixtape"), Version),
                (L.T("Système"), OsName),
                (L.T("Source de la musique"), Clip(Source ?? "")),
                (L.T("Titre en cours"), Song ?? L.T("rien en lecture")),
            };
            if (!string.IsNullOrEmpty(TrackId)) info.Add((L.T("Identifiant du titre"), Clip(TrackId)));
            info.Add((L.T("Décalage des paroles pour ce titre"), TrackOffset));
            if (!string.IsNullOrEmpty(GlobalOffset)) info.Add((L.T("Décalage général"), GlobalOffset));
            if (!string.IsNullOrEmpty(Latency)) info.Add((L.T("Retard de la sortie audio"), Latency));
            info.Add((L.T("Style des paroles"), LyricsStyle));
            if (!string.IsNullOrEmpty(LyricsState)) info.Add((L.T("Paroles"), LyricsState));
            foreach (var (k, v) in info) sb.Append("- **").Append(k).Append("** : ").Append(v).Append('\n');
            if (!string.IsNullOrEmpty(Extra)) sb.Append('\n').Append(Extra).Append('\n');
            return sb.ToString();
        }

        /// <summary>Adresse du ticket : titre, corps et étiquette encodés, jamais plus de MaxLength caractères.</summary>
        public string Url()
        {
            var text = Body();
            var link = Link(IssueTitle, text, Label);
            // Trop long : on raccourcit le corps, sans couper un caractère (emoji) en deux
            while (link.Length > MaxLength && text.Length > 0)
            {
                text = Prefix(text, Math.Max(0, Elements(text) - 80));
                link = Link(IssueTitle, text + "\n…", Label);
            }
            return link;
        }

        public static string Link(string title, string body, string label) =>
            Base + "?title=" + Encode(title) + "&labels=" + Encode(label) + "&body=" + Encode(body);

        /// <summary>Encodage strict (RFC 3986) : seuls lettres et chiffres ASCII et « -._~ » restent tels quels.</summary>
        public static string Encode(string s)
        {
            if (string.IsNullOrEmpty(s)) return "";
            var sb = new StringBuilder();
            foreach (var b in Encoding.UTF8.GetBytes(s))
            {
                char c = (char)b;
                if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '.' || c == '_' || c == '~')
                    sb.Append(c);
                else
                    sb.Append('%').Append(b.ToString("X2"));
            }
            return sb.ToString();
        }

        public static string Clip(string s)
        {
            var clean = (s ?? "").Replace("\r", " ").Replace("\n", " ").Trim();
            return Elements(clean) > MaxField ? Prefix(clean, MaxField - 1) + "…" : clean;
        }

        private static int Elements(string s) => new StringInfo(s).LengthInTextElements;

        private static string Prefix(string s, int count)
        {
            var info = new StringInfo(s);
            return count >= info.LengthInTextElements ? s : info.SubstringByTextElements(0, Math.Max(0, count));
        }

        /// <summary>« Windows 11 (build 22631, 64 bits) »</summary>
        public static string SystemDescription
        {
            get
            {
                var v = Environment.OSVersion.Version;
                var name = v.Major == 10 && v.Build >= 22000 ? "Windows 11" : v.Major == 10 ? "Windows 10" : "Windows " + v.Major + "." + v.Minor;
                return $"{name} (build {v.Build}, {(Environment.Is64BitOperatingSystem ? "64" : "32")} bits)";
            }
        }
    }

    /// <summary>Nom du fichier de l'image « Partager ce moment ».</summary>
    public static class ShareFile
    {
        /// <summary>« Mixtape – Artiste – Titre – 2026-12-21 21.30.05.png », sans caractères interdits.</summary>
        public static string Name(string title, string artist, DateTime date)
        {
            var parts = new List<string> { "Mixtape" };
            foreach (var p in new[] { artist, title })
            {
                var c = Clean(p);
                if (c.Length > 0) parts.Add(c);
            }
            parts.Add(date.ToString("yyyy-MM-dd HH.mm.ss", CultureInfo.InvariantCulture));
            return string.Join(" – ", parts) + ".png";
        }

        public static string Clean(string s)
        {
            if (string.IsNullOrEmpty(s)) return "";
            var bad = new HashSet<char>(Path.GetInvalidFileNameChars().Concat("/\\:*?\"<>|\r\n\t"));
            var kept = new string(s.Select(ch => bad.Contains(ch) ? ' ' : ch).ToArray());
            var squeezed = string.Join(" ", kept.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries)).Trim(' ', '.');
            var info = new StringInfo(squeezed);
            return info.LengthInTextElements > 60 ? info.SubstringByTextElements(0, 60) : squeezed;
        }
    }
}
