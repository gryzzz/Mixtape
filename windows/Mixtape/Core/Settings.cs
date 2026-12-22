using System;
using System.Collections.Generic;
using System.IO;
using System.Text.Json;

namespace Mixtape.Core
{
    /// <summary>Réglages enregistrés dans %APPDATA%\Mixtape\settings.json</summary>
    public sealed class Settings
    {
        public bool OnboardingDone { get; set; }
        public bool WallpaperEnabled { get; set; } = true;
        public bool CoverEnabled { get; set; } = true;
        public bool DepthEnabled { get; set; } = true;       // horloge derrière l'artiste
        public bool BeatEnabled { get; set; } = true;
        public bool EconomyEnabled { get; set; } = true;
        public string LyricsStyle { get; set; } = "giant";   // giant, karaoke, minimal, wave, typewriter, rap

        /// <summary>Styles de paroles, dans l'ordre des menus (clés enregistrées : ne pas renommer).</summary>
        public static readonly string[] LyricsStyles = { "giant", "karaoke", "minimal", "wave", "typewriter", "rap" };

        /// <summary>Nom affiché d'un style de paroles.</summary>
        public static string LyricsStyleName(string key) => key switch
        {
            "karaoke" => L.T("Karaoké"),
            "minimal" => L.T("Discret"),
            "wave" => L.T("Vague"),
            "typewriter" => L.T("Machine à écrire"),
            "rap" => L.T("Clip de rap"),
            _ => L.T("Mots géants"),
        };

        /// <summary>Style suivant (bouton du mini-lecteur) ; un style inconnu repart du premier.</summary>
        public static string NextLyricsStyle(string key)
        {
            int i = Array.IndexOf(LyricsStyles, key);
            return LyricsStyles[(i + 1) % LyricsStyles.Length];
        }
        public string ColorTheme { get; set; } = "artwork";  // artwork, neon, mono, custom
        public string CustomColor { get; set; } = "#338CFF";
        public bool EmojisEnabled { get; set; } = true;
        /// <summary>Halo coloré sur les bords de l'écran (coupé par défaut : l'image va jusqu'aux bords)</summary>
        public bool EdgeGlow { get; set; } = false;
        /// <summary>Extrait du clip en fond à la place de la pochette floue (coupé sous 30 % de batterie et en Perf.Light)</summary>
        public bool ClipEnabled { get; set; } = true;
        /// <summary>Sans clip, de grandes nappes de couleur bougent sur la pochette floue (jamais en Perf.Light)</summary>
        public bool AnimatedBackground { get; set; } = true;
        /// <summary>Mots dont l'emoji a été retiré à la main (clic droit sur l'icône)</summary>
        public System.Collections.Generic.List<string> EmojiBlocked { get; set; } = new System.Collections.Generic.List<string>();
        public int ScreenIndex { get; set; }
        public string Language { get; set; } = "auto";   // auto, fr, en, nl
        /// <summary>Source de la musique : « auto » (celle qui joue, Spotify d'abord) ou un service (« spotify », « deezer », « browser »…).</summary>
        public string Source { get; set; } = "auto";
        public string SpotifyClientId { get; set; } = "";
        public string SpotifyRefreshToken { get; set; } = "";
        public string SpotifyScopes { get; set; } = "";
        public List<string> RecentSearches { get; set; } = new List<string>();
        public string SkippedUpdate { get; set; } = "";
        /// <summary>Prévenir avec une notification à chaque nouvelle version</summary>
        public bool UpdateNotifications { get; set; } = true;
        /// <summary>« J'aime » refusés par la limite de Spotify, à renvoyer (lien du titre → liké ou non)</summary>
        public Dictionary<string, bool> PendingLikes { get; set; } = new Dictionary<string, bool>();
        /// <summary>Décalage général des paroles en secondes (positif = plus tôt)</summary>
        public double LyricsOffset { get; set; }
        /// <summary>Fenêtre « Toutes les paroles » : par-dessus les autres, et sa dernière place (gauche, haut, largeur, hauteur)</summary>
        public bool LyricsPinned { get; set; } = true;
        public double[] LyricsWindow { get; set; }
        /// <summary>« Ta rétro » : noter les écoutes sur ce PC, et le message de la première fois déjà montré</summary>
        public bool RetroEnabled { get; set; } = true;
        public bool RetroTold { get; set; }
        /// <summary>Compenser le retard de la sortie audio (casque Bluetooth…)</summary>
        public bool LyricsAutoLatency { get; set; } = true;
        /// <summary>Décalage mémorisé par titre (raccourcis clavier)</summary>
        public Dictionary<string, double> LyricsTrackOffsets { get; set; } = new Dictionary<string, double>();

        public static string Folder =>
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Mixtape");

        private static string FilePath => Path.Combine(Folder, "settings.json");

        public static Settings Current { get; private set; } = Load();

        private static Settings Load()
        {
            try
            {
                if (File.Exists(FilePath))
                {
                    var s = JsonSerializer.Deserialize<Settings>(File.ReadAllText(FilePath));
                    if (s != null) return s;
                }
            }
            catch (JsonException)
            {
                // fichier abîmé : gardé à côté au lieu d'être écrasé par des réglages neufs
                try { File.Move(FilePath, FilePath + ".abime", true); } catch { }
            }
            catch { }
            return new Settings();
        }

        public void Save()
        {
            try
            {
                Directory.CreateDirectory(Folder);
                // fichier provisoire puis remplacement : une coupure pendant l'écriture ne perd pas les réglages
                var temp = FilePath + ".tmp";
                File.WriteAllText(temp, JsonSerializer.Serialize(this, new JsonSerializerOptions { WriteIndented = true }));
                File.Move(temp, FilePath, true);
            }
            catch { }
        }

        public void RememberSearch(string text)
        {
            text = (text ?? "").Trim();
            if (text.Length < 2) return;
            RecentSearches.RemoveAll(s => string.Equals(s, text, StringComparison.OrdinalIgnoreCase));
            RecentSearches.Insert(0, text);
            if (RecentSearches.Count > 8) RecentSearches.RemoveRange(8, RecentSearches.Count - 8);
            Save();
        }
    }
}
