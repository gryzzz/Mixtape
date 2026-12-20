using System.Collections.Generic;
using System.Globalization;

namespace Mixtape.Core
{
    /// <summary>
    /// Traductions : le texte français sert de clé. Les traductions anglaises et néerlandaises
    /// sont générées depuis tools/translations.py (commun avec la version Mac).
    /// </summary>
    public static class L
    {
        public static string Lang { get; private set; } = Detect();

        public static CultureInfo Culture => new CultureInfo(Lang == "nl" ? "nl-BE" : Lang == "en" ? "en-GB" : "fr-BE");

        private static string Detect()
        {
            var setting = Settings.Current.Language;
            if (setting == "fr" || setting == "en" || setting == "nl") return setting;
            var sys = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName;
            return sys == "fr" || sys == "nl" ? sys : "en";
        }

        public static string T(string fr)
        {
            if (Lang == "fr" || fr == null) return fr;
            if (Table.TryGetValue(fr, out var t)) return Lang == "nl" ? t.nl : t.en;
            return fr;
        }

        public static string LanguageName(string code) => code switch
        {
            "fr" => "Français",
            "en" => "English",
            "nl" => "Nederlands",
            _ => "Auto (" + LanguageName(Lang) + ")",
        };

        public static string NextLanguage(string code) => code switch
        {
            "auto" => "fr",
            "fr" => "en",
            "en" => "nl",
            _ => "auto",
        };

        private static readonly Dictionary<string, (string en, string nl)> Table = new Dictionary<string, (string en, string nl)>
        {
            // <traductions>
            ["ARTISTE"] = ("ARTIST", "ARTIEST"),
            ["Ajouter à la file d'attente"] = ("Add to queue", "Aan wachtrij toevoegen"),
            ["Ajouté à la file : "] = ("Added to queue: ", "Toegevoegd aan wachtrij: "),
            ["Albums"] = ("Albums", "Albums"),
            ["Albums et singles"] = ("Albums and singles", "Albums en singles"),
            ["Aléatoire"] = ("Shuffle", "Shuffle"),
            ["Artistes"] = ("Artists", "Artiesten"),
            ["Aucun résultat."] = ("No results.", "Geen resultaten."),
            ["Bienvenue dans Mixtape"] = ("Welcome to Mixtape", "Welkom bij Mixtape"),
            ["C'est prêt !"] = ("You're all set!", "Alles is klaar!"),
            ["Chargement…"] = ("Loading…", "Laden…"),
            ["Cherche un son, un artiste ou un album."] = ("Search for a song, an artist or an album.", "Zoek een nummer, artiest of album."),
            ["Colle d'abord ton Client ID."] = ("Paste your Client ID first.", "Plak eerst je Client ID."),
            ["Commencer"] = ("Get started", "Beginnen"),
            ["Connecter"] = ("Connect", "Verbinden"),
            ["Connecter Spotify"] = ("Connect Spotify", "Spotify verbinden"),
            ["Connecté !"] = ("Connected!", "Verbonden!"),
            ["Connecté à Spotify ✓"] = ("Connected to Spotify ✓", "Verbonden met Spotify ✓"),
            ["Connexion non terminée"] = ("Sign-in not finished", "Inloggen niet voltooid"),
            ["Connexion refusée."] = ("Sign-in was declined.", "Inloggen geweigerd."),
            ["Continuer"] = ("Continue", "Doorgaan"),
            ["Copier l'adresse"] = ("Copy address", "Adres kopiëren"),
            ["Dans « Redirect URIs », ajoute : "] = ("Under “Redirect URIs”, add: ", "Voeg bij “Redirect URIs” toe: "),
            ["Déconnecter"] = ("Disconnect", "Loskoppelen"),
            ["Déconnecté."] = ("Disconnected.", "Losgekoppeld."),
            ["Désinstaller"] = ("Uninstall", "Verwijderen"),
            ["Désinstaller Mixtape ? L'app, l'économiseur d'écran et tes réglages seront supprimés."] = ("Uninstall Mixtape? The app, the screen saver and your settings will be removed.", "Mixtape verwijderen? De app, de schermbeveiliging en je instellingen worden verwijderd."),
            ["En attente de Spotify"] = ("Waiting for Spotify", "Wachten op Spotify"),
            ["Enregistre, puis copie le « Client ID » ci-dessous."] = ("Save, then paste the “Client ID” below.", "Sla op en plak de “Client ID” hieronder."),
            ["Espace"] = ("Space", "Spatie"),
            ["Fond d'écran Mixtape"] = ("Mixtape wallpaper", "Mixtape-achtergrond"),
            ["Impossible d'ouvrir le port 8898 : "] = ("Couldn't open port 8898: ", "Kan poort 8898 niet openen: "),
            ["Impossible de placer le fond d'écran derrière les icônes sur cette version de Windows."] = ("Couldn't place the wallpaper behind the icons on this version of Windows.", "De achtergrond kan op deze Windows-versie niet achter de pictogrammen worden geplaatst."),
            ["Installer l'économiseur"] = ("Install the screen saver", "Schermbeveiliging installeren"),
            ["Instrumental"] = ("Instrumental", "Instrumentaal"),
            ["La recherche utilise ton compte Spotify. Connecte-le une seule fois."] = ("Search uses your Spotify account. Connect it once.", "Zoeken gebruikt je Spotify-account. Verbind het één keer."),
            ["Lance un morceau dans Spotify"] = ("Play something on Spotify", "Speel iets af op Spotify"),
            ["Lance un son dans Spotify"] = ("Play a song on Spotify", "Speel een nummer af op Spotify"),
            ["Langue"] = ("Language", "Taal"),
            ["Le fond d'écran Mixtape est derrière tes icônes. Clique sur l'icône Mixtape près de l'horloge de Windows pour le mini-lecteur et les réglages. Recherche un son n'importe quand avec "] = ("The Mixtape wallpaper is behind your icons. Click the Mixtape icon next to the Windows clock for the mini player and settings. Search for a song anytime with ", "De Mixtape-achtergrond staat achter je pictogrammen. Klik op het Mixtape-pictogram naast de Windows-klok voor de minispeler en instellingen. Zoek altijd een nummer met "),
            ["Lecture"] = ("Play", "Afspelen"),
            ["Les réglages se trouvent dans l'app Mixtape : clique sur son icône près de l'horloge de Windows."] = ("Settings are in the Mixtape app: click its icon next to the Windows clock.", "De instellingen staan in de Mixtape-app: klik op het pictogram naast de Windows-klok."),
            ["Lire"] = ("Play", "Afspelen"),
            ["Meilleur résultat"] = ("Top result", "Beste resultaat"),
            ["Mini-lecteur"] = ("Mini player", "Minispeler"),
            ["Mixtape lit ce que joue l'app Spotify de ton PC. Ouvre Spotify et lance n'importe quel morceau."] = ("Mixtape reads what the Spotify app on your PC is playing. Open Spotify and play any song.", "Mixtape leest wat de Spotify-app op je pc afspeelt. Open Spotify en speel een nummer af."),
            ["Mixtape transforme ton bureau en écran d'ambiance pour Spotify : pochette floutée qui bouge, halo de couleur, grosse horloge et paroles qui s'allument mot par mot. Ça prend 1 minute à régler."] = ("Mixtape turns your desktop into an ambient screen for Spotify: a moving blurred cover, a colour glow, a big clock and lyrics that light up word by word. Setup takes 1 minute.", "Mixtape maakt van je bureaublad een sfeerscherm voor Spotify: een bewegende vervaagde hoes, een kleurgloed, een grote klok en songteksten die woord voor woord oplichten. Instellen duurt 1 minuut."),
            ["Nouvelle version disponible : "] = ("New version available: ", "Nieuwe versie beschikbaar: "),
            ["Ouvre Spotify sur ce PC, puis réessaie."] = ("Open Spotify on this PC, then try again.", "Open Spotify op deze pc en probeer opnieuw."),
            ["Ouvre developer.spotify.com/dashboard et connecte-toi."] = ("Open developer.spotify.com/dashboard and sign in.", "Open developer.spotify.com/dashboard en log in."),
            ["Ouvrir Spotify"] = ("Open Spotify", "Spotify openen"),
            ["Ouvrir au démarrage de Windows"] = ("Open when Windows starts", "Openen bij opstarten van Windows"),
            ["Ouvrir le site Spotify"] = ("Open the Spotify site", "Spotify-site openen"),
            ["Paroles non synchronisées pour ce titre"] = ("No synced lyrics for this song", "Geen gesynchroniseerde songtekst voor dit nummer"),
            ["Pas encore connecté"] = ("Not connected yet", "Nog niet verbonden"),
            ["Passer"] = ("Skip", "Overslaan"),
            ["Pochette 3D"] = ("3D cover", "3D-hoes"),
            ["Pour chercher des sons, voir tes playlists et ajouter à la file d'attente, Mixtape doit se connecter à ton compte Spotify Premium. Spotify demande pour ça un « Client ID » gratuit, à créer une seule fois :"] = ("To search for songs, see your playlists and add to the queue, Mixtape needs to connect to your Spotify Premium account. Spotify requires a free “Client ID” for this, created once:", "Om nummers te zoeken, je playlists te zien en aan de wachtrij toe te voegen, moet Mixtape verbinden met je Spotify Premium-account. Spotify vraagt daarvoor een gratis “Client ID”, die je één keer aanmaakt:"),
            ["Quand ton PC est inactif, Mixtape peut s'afficher en grand : pochette, halo, horloge et paroles. Windows ouvrira ses réglages pour que tu confirmes."] = ("When your PC is idle, Mixtape can show full screen: cover, glow, clock and lyrics. Windows will open its settings so you can confirm.", "Als je pc inactief is, kan Mixtape schermvullend verschijnen: hoes, gloed, klok en songtekst. Windows opent de instellingen zodat je kunt bevestigen."),
            ["Quitter"] = ("Quit", "Afsluiten"),
            ["Quitter Mixtape"] = ("Quit Mixtape", "Mixtape afsluiten"),
            ["Recherche (facultatif)"] = ("Search (optional)", "Zoeken (optioneel)"),
            ["Recherche des paroles…"] = ("Looking for lyrics…", "Songtekst zoeken…"),
            ["Rechercher un son"] = ("Search for a song", "Een nummer zoeken"),
            ["Recherches récentes"] = ("Recent searches", "Recente zoekopdrachten"),
            ["Reconnecte Spotify pour activer « Ajouter à la file » et tes playlists."] = ("Reconnect Spotify to enable “Add to queue” and your playlists.", "Verbind Spotify opnieuw om “Aan wachtrij toevoegen” en je playlists te activeren."),
            ["Reconnecte Spotify pour ajouter à la file"] = ("Reconnect Spotify to add to the queue", "Verbind Spotify opnieuw om aan de wachtrij toe te voegen"),
            ["Reconnecter"] = ("Reconnect", "Opnieuw verbinden"),
            ["Retour"] = ("Back", "Terug"),
            ["Retourne dans Mixtape et réessaie."] = ("Go back to Mixtape and try again.", "Ga terug naar Mixtape en probeer opnieuw."),
            ["Rien en lecture"] = ("Nothing playing", "Er speelt niets"),
            ["Réglages"] = ("Settings", "Instellingen"),
            ["Réponse de connexion invalide, réessaie."] = ("Invalid sign-in response, try again.", "Ongeldig antwoord bij inloggen, probeer opnieuw."),
            ["Session Spotify expirée, reconnecte-toi."] = ("Spotify session expired, please reconnect.", "Spotify-sessie verlopen, verbind opnieuw."),
            ["Spotify n'est pas connecté."] = ("Spotify isn't connected.", "Spotify is niet verbonden."),
            ["Spotify n'est pas ouvert"] = ("Spotify isn't open", "Spotify is niet geopend"),
            ["Spotify refuse l'accès (403). Ton compte doit être Premium et autorisé."] = ("Spotify denied access (403). Your account must be Premium and allowed.", "Spotify weigert toegang (403). Je account moet Premium zijn en toegestaan."),
            ["Terminer"] = ("Finish", "Voltooien"),
            ["Tes playlists"] = ("Your playlists", "Je playlists"),
            ["Titres"] = ("Songs", "Nummers"),
            ["Titres populaires"] = ("Popular songs", "Populaire nummers"),
            ["Titres, artistes, albums…"] = ("Songs, artists, albums…", "Nummers, artiesten, albums…"),
            ["Trop de requêtes, réessaie dans un instant."] = ("Too many requests, try again in a moment.", "Te veel verzoeken, probeer zo opnieuw."),
            ["Trouvé : "] = ("Found: ", "Gevonden: "),
            ["Tu peux fermer cet onglet et retourner dans Mixtape."] = ("You can close this tab and go back to Mixtape.", "Je kunt dit tabblad sluiten en teruggaan naar Mixtape."),
            ["Télécharger"] = ("Download", "Downloaden"),
            ["Une nouvelle version est disponible. Clique sur l'icône Mixtape pour la télécharger."] = ("A new version is available. Click the Mixtape icon to download it.", "Er is een nieuwe versie. Klik op het Mixtape-pictogram om die te downloaden."),
            ["Valide la connexion dans ton navigateur…"] = ("Confirm the sign-in in your browser…", "Bevestig het inloggen in je browser…"),
            ["titres"] = ("songs", "nummers"),
            ["« Create app » : nom Mixtape, coche « Web API »."] = ("“Create app”: name it Mixtape, tick “Web API”.", "“Create app”: noem het Mixtape, vink “Web API” aan."),
            ["Échap pour fermer · clic droit sur un titre pour plus d'options"] = ("Esc to close · right-click a song for more options", "Esc om te sluiten · rechtsklik op een nummer voor meer opties"),
            ["Échec de la connexion : "] = ("Sign-in failed: ", "Inloggen mislukt: "),
            ["Économiseur"] = ("Screen saver", "Schermbeveiliging"),
            ["Économiseur d'écran"] = ("Screen saver", "Schermbeveiliging"),
            ["Écran"] = ("Screen", "Scherm"),
            // </traductions>
        };
    }
}
