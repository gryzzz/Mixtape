import Foundation

/// Traductions : le texte français sert de clé.
/// Anglais et néerlandais générés depuis tools/translations.py (commun avec Windows).
enum L10n {
    /// « auto », « fr », « en » ou « nl » (réglage de l'app)
    static var setting: String {
        get { UserDefaults.standard.string(forKey: "language") ?? "auto" }
        set { UserDefaults.standard.set(newValue, forKey: "language"); lang = detect() }
    }

    static var lang: String = detect()

    /// Langue imposée de l'extérieur (l'économiseur reçoit celle de l'app).
    static func force(_ code: String) {
        if ["fr", "en", "nl"].contains(code) { lang = code }
    }

    static func detect() -> String {
        let s = UserDefaults.standard.string(forKey: "language") ?? "auto"
        if ["fr", "en", "nl"].contains(s) { return s }
        let sys = Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en"
        return ["fr", "nl"].contains(sys) ? sys : "en"
    }

    static var locale: Locale {
        Locale(identifier: lang == "nl" ? "nl_BE" : lang == "en" ? "en_GB" : "fr_BE")
    }

    static func name(_ code: String) -> String {
        switch code {
        case "fr": return "Français"
        case "en": return "English"
        case "nl": return "Nederlands"
        default: return "Auto (\(name(lang)))"
        }
    }

    static func next(_ code: String) -> String {
        switch code {
        case "auto": return "fr"
        case "fr": return "en"
        case "en": return "nl"
        default: return "auto"
        }
    }

    static let table: [String: (String, String)] = [
        // <traductions>
        "ARTISTE": ("ARTIST", "ARTIEST"),
        "Activer": ("Turn on", "Inschakelen"),
        "Activer la recherche": ("Turn on search", "Zoeken inschakelen"),
        "Afficher les paroles": ("Show lyrics", "Songtekst tonen"),
        "Ajouter à la file d'attente": ("Add to queue", "Aan wachtrij toevoegen"),
        "Ajouter à tes Titres likés": ("Add to your Liked Songs", "Toevoegen aan je Gelikete nummers"),
        "Ajouté à la file : ": ("Added to queue: ", "Toegevoegd aan wachtrij: "),
        "Ajouté à tes Titres likés": ("Added to your Liked Songs", "Toegevoegd aan je Gelikete nummers"),
        "Albums": ("Albums", "Albums"),
        "Albums et singles": ("Albums and singles", "Albums en singles"),
        "Aléatoire": ("Shuffle", "Shuffle"),
        "Annuler": ("Cancel", "Annuleren"),
        "Aperçu en direct": ("Live preview", "Live voorbeeld"),
        "Apparence": ("Appearance", "Weergave"),
        "Artistes": ("Artists", "Artiesten"),
        "Astuce : Réglages Système › Bureau et Dock › Coins actifs, pour lancer l'économiseur d'un geste.": ("Tip: System Settings › Desktop & Dock › Hot Corners, to start the screen saver with one gesture.", "Tip: Systeeminstellingen › Bureaublad en Dock › Actieve hoeken, om de schermbeveiliging met één gebaar te starten."),
        "Aucun résultat.": ("No results.", "Geen resultaten."),
        "Aucune app de musique ouverte": ("No music app open", "Geen muziekapp geopend"),
        "Automatique": ("Automatic", "Automatisch"),
        "Autorisation nécessaire": ("Permission needed", "Toestemming nodig"),
        "Bienvenue dans Mixtape": ("Welcome to Mixtape", "Welkom bij Mixtape"),
        "C'est prêt !": ("You're all set!", "Alles is klaar!"),
        "Ce titre": ("This song", "Dit nummer"),
        "Chargement…": ("Loading…", "Laden…"),
        "Cherche un son, un artiste ou un album.": ("Search for a song, an artist or an album.", "Zoek een nummer, artiest of album."),
        "Clip de rap": ("Rap video", "Rapclip"),
        "Clip en fond": ("Music video background", "Videoclip als achtergrond"),
        "Colle d'abord ton Client ID.": ("Paste your Client ID first.", "Plak eerst je Client ID."),
        "Commencer": ("Get started", "Beginnen"),
        "Compenser le retard de la sortie audio": ("Compensate for audio output delay", "Vertraging van de audio-uitvoer compenseren"),
        "Connecte Spotify dans les réglages pour liker des titres": ("Connect Spotify in settings to like songs", "Verbind Spotify in de instellingen om nummers te liken"),
        "Connecte ton compte Spotify pour voir ta file d'attente.": ("Connect your Spotify account to see your queue.", "Verbind je Spotify-account om je wachtrij te zien."),
        "Connecter": ("Connect", "Verbinden"),
        "Connecter Spotify": ("Connect Spotify", "Spotify verbinden"),
        "Connecté !": ("Connected!", "Verbonden!"),
        "Connecté à Spotify ✓": ("Connected to Spotify ✓", "Verbonden met Spotify ✓"),
        "Connexion non terminée": ("Sign-in not finished", "Inloggen niet voltooid"),
        "Connexion refusée.": ("Sign-in was declined.", "Inloggen geweigerd."),
        "Continuer": ("Continue", "Doorgaan"),
        "Copier l'adresse": ("Copy address", "Adres kopiëren"),
        "Dans « Redirect URIs », ajoute : ": ("Under “Redirect URIs”, add: ", "Voeg bij “Redirect URIs” toe: "),
        "Discret": ("Subtle", "Subtiel"),
        "Déconnecter": ("Disconnect", "Loskoppelen"),
        "Déconnecté.": ("Disconnected.", "Losgekoppeld."),
        "Désinstaller": ("Uninstall", "Verwijderen"),
        "Désinstaller Mixtape ? L'app, l'économiseur d'écran et tes réglages seront supprimés.": ("Uninstall Mixtape? The app, the screen saver and your settings will be removed.", "Mixtape verwijderen? De app, de schermbeveiliging en je instellingen worden verwijderd."),
        "EN COURS": ("NOW PLAYING", "NU BEZIG"),
        "Effacer": ("Clear", "Wissen"),
        "Emojis avec les paroles": ("Emojis with lyrics", "Emoji's bij de songtekst"),
        "En attente de Spotify": ("Waiting for Spotify", "Wachten op Spotify"),
        "En attente de musique": ("Waiting for music", "Wachten op muziek"),
        "En option": ("Optional", "Optioneel"),
        "En pause en ce moment": ("Paused right now", "Nu gepauzeerd"),
        "Enregistre, puis copie le « Client ID » ci-dessous.": ("Save, then paste the “Client ID” below.", "Sla op en plak de “Client ID” hieronder."),
        "Espace": ("Space", "Spatie"),
        "Extrait du clip": ("Music video preview", "Fragment van de videoclip"),
        "Extrait officiel de 30 s du clip (catalogue Apple Music), muet, à la place de la pochette floue. Coupé sur batterie avec le mode économie.": ("Official 30-second music video preview (Apple Music catalog), muted, instead of the blurred cover. Turned off on battery with energy saver.", "Officieel fragment van 30 s van de videoclip (Apple Music-catalogus), zonder geluid, in plaats van de vervaagde hoes. Uit op batterij met energiebesparing."),
        "Fond d'écran Mixtape": ("Mixtape wallpaper", "Mixtape-achtergrond"),
        "Général": ("General", "Algemeen"),
        "Halo au rythme du son": ("Glow to the beat", "Gloed op het ritme"),
        "Halo sur les bords": ("Glow on the edges", "Gloed aan de randen"),
        "Horloge derrière l'artiste": ("Clock behind the artist", "Klok achter de artiest"),
        "Impossible d'ouvrir le port 8898 : ": ("Couldn't open port 8898: ", "Kan poort 8898 niet openen: "),
        "Impossible de lire ": ("Can't read ", "Kan niet lezen: "),
        "Impossible de lire Apple Music": ("Can't read Apple Music", "Kan Apple Music niet lezen"),
        "Impossible de lire Spotify": ("Can't read Spotify", "Kan Spotify niet lezen"),
        "Impossible de modifier tes Titres likés": ("Couldn't update your Liked Songs", "Kon je Gelikete nummers niet aanpassen"),
        "Impossible de placer le fond d'écran derrière les icônes sur cette version de Windows.": ("Couldn't place the wallpaper behind the icons on this version of Windows.", "De achtergrond kan op deze Windows-versie niet achter de pictogrammen worden geplaatst."),
        "Installation impossible : ": ("Couldn't install: ", "Installeren mislukt: "),
        "Installation, Mixtape va redémarrer…": ("Installing, Mixtape will restart…", "Installeren, Mixtape start opnieuw…"),
        "Installer": ("Install", "Installeren"),
        "Installer l'économiseur": ("Install the screen saver", "Schermbeveiliging installeren"),
        "Instrumental": ("Instrumental", "Instrumentaal"),
        "Karaoké": ("Karaoke", "Karaoke"),
        "La file d'attente est vide.": ("The queue is empty.", "De wachtrij is leeg."),
        "La recherche marche quand la source est Spotify": ("Search works when the source is Spotify", "Zoeken werkt als de bron Spotify is"),
        "La recherche utilise ton compte Spotify. Connecte-le une seule fois.": ("Search uses your Spotify account. Connect it once.", "Zoeken gebruikt je Spotify-account. Verbind het één keer."),
        "La recherche, la file d'attente et « J'aime » ne marchent qu'avec Spotify.": ("Search, the queue and “Like” only work with Spotify.", "Zoeken, de wachtrij en “Vind ik leuk” werken alleen met Spotify."),
        "Lance un morceau dans Spotify": ("Play something on Spotify", "Speel iets af op Spotify"),
        "Lance un morceau dans Spotify, Apple Music ou un lecteur web.": ("Play a song in Spotify, Apple Music or a web player.", "Speel een nummer af in Spotify, Apple Music of een webspeler."),
        "Lance un morceau dans ton app de musique": ("Play a song in your music app", "Speel een nummer af in je muziekapp"),
        "Lance un son dans Spotify": ("Play a song on Spotify", "Speel een nummer af op Spotify"),
        "Langue": ("Language", "Taal"),
        "Le fond d'écran Mixtape est derrière tes fenêtres. Clic droit sur le bureau pour tout changer, icône ♪ dans la barre des menus pour le mini-lecteur, ⌥ + Espace pour chercher un son.": ("The Mixtape wallpaper is behind your windows. Right-click the desktop to change anything, the ♪ icon in the menu bar for the mini player, ⌥ + Space to search a song.", "De Mixtape-achtergrond staat achter je vensters. Rechtsklik op het bureaublad om alles te wijzigen, het ♪-icoon in de menubalk voor de minispeler, ⌥ + spatie om een nummer te zoeken."),
        "Le fond d'écran Mixtape est derrière tes fenêtres. Clique sur l'icône ♪ dans la barre des menus pour le mini-lecteur et les réglages. Recherche un son n'importe quand avec ⌥ + Espace.": ("The Mixtape wallpaper is behind your windows. Click the ♪ icon in the menu bar for the mini player and settings. Search for a song anytime with ⌥ + Space.", "De Mixtape-achtergrond staat achter je vensters. Klik op het ♪-pictogram in de menubalk voor de minispeler en instellingen. Zoek altijd een nummer met ⌥ + Spatie."),
        "Le fond d'écran Mixtape est derrière tes icônes. Clic gauche sur l'icône Mixtape près de l'horloge pour le mini-lecteur, clic droit pour tout changer. Recherche un son avec ": ("The Mixtape wallpaper is behind your icons. Left-click the Mixtape icon near the clock for the mini player, right-click to change anything. Search a song with ", "De Mixtape-achtergrond staat achter je pictogrammen. Klik links op het Mixtape-icoon bij de klok voor de minispeler, rechts om alles te wijzigen. Zoek een nummer met "),
        "Le fond d'écran Mixtape est derrière tes icônes. Clique sur l'icône Mixtape près de l'horloge de Windows pour le mini-lecteur et les réglages. Recherche un son n'importe quand avec ": ("The Mixtape wallpaper is behind your icons. Click the Mixtape icon next to the Windows clock for the mini player and settings. Search for a song anytime with ", "De Mixtape-achtergrond staat achter je pictogrammen. Klik op het Mixtape-pictogram naast de Windows-klok voor de minispeler en instellingen. Zoek altijd een nummer met "),
        "Le fond d'écran n'a pas pu passer derrière les icônes : il s'affiche quand même, sous tes fenêtres.": ("The wallpaper couldn't go behind the desktop icons: it still shows, under your windows.", "De achtergrond kon niet achter de bureaubladpictogrammen: hij wordt toch getoond, onder je vensters."),
        "Le halo peut battre au rythme de ta musique. macOS va demander l'autorisation « Enregistrement de l'écran » : seul le son de Spotify est utilisé, rien n'est enregistré. Après l'avoir activée, relance Mixtape.": ("The glow can pulse to your music. macOS will ask for “Screen Recording” permission: only Spotify's sound is used, nothing is recorded. After allowing it, restart Mixtape.", "De gloed kan meebewegen op je muziek. macOS vraagt toestemming voor “Schermopname”: alleen het geluid van Spotify wordt gebruikt, er wordt niets opgenomen. Start Mixtape daarna opnieuw."),
        "Lecture": ("Play", "Afspelen"),
        "Les animations se mettent en pause quand le bureau est caché par des fenêtres, quand une app est en plein écran, ou quand Spotify est en pause depuis 5 minutes.": ("Animations pause when the desktop is covered by windows, when an app is full screen, or when Spotify has been paused for 5 minutes.", "Animaties pauzeren als het bureaublad bedekt is door vensters, als een app schermvullend is, of als Spotify 5 minuten gepauzeerd is."),
        "Les animations se mettent en pause quand le bureau est caché par des fenêtres, quand une app est en plein écran, ou quand la musique est en pause depuis 5 minutes.": ("Animations pause when the desktop is covered by windows, when an app is full screen, or when the music has been paused for 5 minutes.", "Animaties pauzeren als het bureaublad bedekt is door vensters, als een app schermvullend is, of als de muziek 5 minuten gepauzeerd is."),
        "Les apps de bureau Deezer, Tidal et Amazon Music ne peuvent pas être lues sur Mac : utilise leur lecteur web.": ("The Deezer, Tidal and Amazon Music desktop apps can't be read on Mac: use their web player.", "De desktop-apps van Deezer, Tidal en Amazon Music kunnen op de Mac niet gelezen worden: gebruik hun webspeler."),
        "Les réglages se trouvent dans l'app Mixtape : clique sur son icône près de l'horloge de Windows.": ("Settings are in the Mixtape app: click its icon next to the Windows clock.", "De instellingen staan in de Mixtape-app: klik op het pictogram naast de Windows-klok."),
        "Lire": ("Play", "Afspelen"),
        "Ma couleur": ("My color", "Mijn kleur"),
        "Machine à écrire": ("Typewriter", "Typemachine"),
        "Masquer le fond d'écran": ("Hide wallpaper", "Achtergrond verbergen"),
        "Meilleur résultat": ("Top result", "Beste resultaat"),
        "Mini-lecteur": ("Mini player", "Minispeler"),
        "Mises à jour": ("Updates", "Updates"),
        "Mixtape Mac": ("Mixtape Mac", "Mixtape Mac"),
        "Mixtape est à jour.": ("Mixtape is up to date.", "Mixtape is up-to-date."),
        "Mixtape lit ce que joue l'app Spotify de ton Mac. Ouvre Spotify et lance n'importe quel morceau. Si macOS demande si Mixtape Mac peut contrôler Spotify, clique sur OK.": ("Mixtape reads what the Spotify app on your Mac is playing. Open Spotify and play any song. If macOS asks whether Mixtape Mac may control Spotify, click OK.", "Mixtape leest wat de Spotify-app op je Mac afspeelt. Open Spotify en speel een nummer af. Vraagt macOS of Mixtape Mac Spotify mag bedienen, klik dan op OK."),
        "Mixtape lit ce que joue l'app Spotify de ton PC. Ouvre Spotify et lance n'importe quel morceau.": ("Mixtape reads what the Spotify app on your PC is playing. Open Spotify and play any song.", "Mixtape leest wat de Spotify-app op je pc afspeelt. Open Spotify en speel een nummer af."),
        "Mixtape transforme ton bureau en écran d'ambiance pour Spotify : pochette floutée qui bouge, halo de couleur, grosse horloge et paroles qui s'allument mot par mot. Ça prend 1 minute à régler.": ("Mixtape turns your desktop into an ambient screen for Spotify: a moving blurred cover, a colour glow, a big clock and lyrics that light up word by word. Setup takes 1 minute.", "Mixtape maakt van je bureaublad een sfeerscherm voor Spotify: een bewegende vervaagde hoes, een kleurgloed, een grote klok en songteksten die woord voor woord oplichten. Instellen duurt 1 minuut."),
        "Mode économie": ("Energy saver", "Energiebesparing"),
        "Mots géants": ("Giant words", "Grote woorden"),
        "Musique": ("Music", "Muziek"),
        "Navigateur web": ("Web browser", "Webbrowser"),
        "Noir et blanc": ("Black & white", "Zwart-wit"),
        "Nouvelle version disponible : ": ("New version available: ", "Nieuwe versie beschikbaar: "),
        "Néon": ("Neon", "Neon"),
        "Ouvre Mixtape Mac pour afficher ta musique ici": ("Open Mixtape Mac to show your music here", "Open Mixtape Mac om je muziek hier te tonen"),
        "Ouvre Spotify et lance un morceau.": ("Open Spotify and play a song.", "Open Spotify en speel een nummer af."),
        "Ouvre Spotify sur ce PC, puis réessaie.": ("Open Spotify on this PC, then try again.", "Open Spotify op deze pc en probeer opnieuw."),
        "Ouvre developer.spotify.com/dashboard et connecte-toi.": ("Open developer.spotify.com/dashboard and sign in.", "Open developer.spotify.com/dashboard en log in."),
        "Ouvrir": ("Open", "Openen"),
        "Ouvrir Spotify": ("Open Spotify", "Spotify openen"),
        "Ouvrir au démarrage de Windows": ("Open when Windows starts", "Openen bij opstarten van Windows"),
        "Ouvrir au démarrage du Mac": ("Open at login", "Openen bij inloggen"),
        "Ouvrir le clip dans Apple Music": ("Open the music video in Apple Music", "Videoclip openen in Apple Music"),
        "Ouvrir le site Spotify": ("Open the Spotify site", "Spotify-site openen"),
        "Ouvrir les Réglages": ("Open Settings", "Instellingen openen"),
        "Ouvrir les réglages de l'économiseur": ("Open screen saver settings", "Instellingen schermbeveiliging openen"),
        "Paroles de ce titre": ("Lyrics for this song", "Songtekst van dit nummer"),
        "Paroles non synchronisées pour ce titre": ("No synced lyrics for this song", "Geen gesynchroniseerde songtekst voor dit nummer"),
        "Pas d'artiste détouré sur cette pochette : affichage classique.": ("No cut-out artist on this artwork: classic view.", "Geen uitgeknipte artiest op deze hoes: klassieke weergave."),
        "Pas encore connecté": ("Not connected yet", "Nog niet verbonden"),
        "Passer": ("Skip", "Overslaan"),
        "Pause": ("Pause", "Pauze"),
        "Pendant la lecture, Ctrl + Alt + Maj + → avance les paroles du titre en cours de 0,1 s et Ctrl + Alt + Maj + ← les recule. Mixtape s'en souvient pour ce titre.": ("While playing, Ctrl + Alt + Shift + → moves the current song's lyrics 0.1 s earlier and Ctrl + Alt + Shift + ← moves them later. Mixtape remembers it for this song.", "Tijdens het afspelen zet Ctrl + Alt + Shift + → de songtekst van het huidige nummer 0,1 s eerder en Ctrl + Alt + Shift + ← later. Mixtape onthoudt dit voor dit nummer."),
        "Pendant la lecture, ⌃⌥⌘ → avance les paroles du titre en cours de 0,1 s et ⌃⌥⌘ ← les recule. Mixtape s'en souvient pour ce titre.": ("While playing, ⌃⌥⌘ → moves the current song's lyrics 0.1 s earlier and ⌃⌥⌘ ← moves them later. Mixtape remembers it for this song.", "Tijdens het afspelen zet ⌃⌥⌘ → de songtekst van het huidige nummer 0,1 s eerder en ⌃⌥⌘ ← later. Mixtape onthoudt dit voor dit nummer."),
        "Playlist": ("Playlist", "Playlist"),
        "Plein écran": ("Full screen", "Volledig scherm"),
        "Plein écran : Échap pour sortir": ("Full screen: press Esc to exit", "Volledig scherm: druk op Esc om te stoppen"),
        "Plus tard": ("Later", "Later"),
        "Plus tôt": ("Earlier", "Eerder"),
        "Pochette": ("Artwork", "Hoes"),
        "Pochette 3D": ("3D cover", "3D-hoes"),
        "Pour chercher des sons, voir tes playlists et ajouter à la file d'attente, Mixtape doit se connecter à ton compte Spotify Premium. Spotify demande pour ça un « Client ID » gratuit, à créer une seule fois :": ("To search for songs, see your playlists and add to the queue, Mixtape needs to connect to your Spotify Premium account. Spotify requires a free “Client ID” for this, created once:", "Om nummers te zoeken, je playlists te zien en aan de wachtrij toe te voegen, moet Mixtape verbinden met je Spotify Premium-account. Spotify vraagt daarvoor een gratis “Client ID”, die je één keer aanmaakt:"),
        "Pour un lecteur web, active une fois « Autoriser JavaScript depuis les Apple Events » : Safari › menu Développement › Réglages développeur ; Chrome, Edge, Brave › Afficher › Options pour les développeurs.": ("For a web player, turn on “Allow JavaScript from Apple Events” once: Safari › Develop menu › Developer Settings; Chrome, Edge, Brave › View › Developer.", "Voor een webspeler zet je één keer “Sta JavaScript van Apple Events toe” aan: Safari › menu Ontwikkel › Ontwikkelaarsinstellingen; Chrome, Edge, Brave › Weergave › Ontwikkelaar."),
        "Quand ton Mac est inactif ou verrouillé, Mixtape peut s'afficher en grand. Dans les réglages qui vont s'ouvrir, choisis « Mixtape », puis dans « Écran verrouillé », règle « Lancer l'économiseur d'écran si inactif ».": ("When your Mac is idle or locked, Mixtape can show full screen. In the settings that open, choose “Mixtape”, then under “Lock Screen”, set “Start Screen Saver when inactive”.", "Als je Mac inactief of vergrendeld is, kan Mixtape schermvullend verschijnen. Kies in de instellingen die openen “Mixtape” en stel bij “Toegangsscherm” “Start schermbeveiliging indien inactief” in."),
        "Quand ton PC est inactif, Mixtape peut s'afficher en grand : pochette, halo, horloge et paroles. Windows ouvrira ses réglages pour que tu confirmes.": ("When your PC is idle, Mixtape can show full screen: cover, glow, clock and lyrics. Windows will open its settings so you can confirm.", "Als je pc inactief is, kan Mixtape schermvullend verschijnen: hoes, gloed, klok en songtekst. Windows opent de instellingen zodat je kunt bevestigen."),
        "Quitter": ("Quit", "Afsluiten"),
        "Quitter Mixtape": ("Quit Mixtape", "Mixtape afsluiten"),
        "Quitter le plein écran": ("Exit full screen", "Volledig scherm verlaten"),
        "Recherche (facultatif)": ("Search (optional)", "Zoeken (optioneel)"),
        "Recherche activée ✓": ("Search on ✓", "Zoeken aan ✓"),
        "Recherche des paroles…": ("Looking for lyrics…", "Songtekst zoeken…"),
        "Rechercher un son": ("Search for a song", "Een nummer zoeken"),
        "Rechercher…": ("Search…", "Zoeken…"),
        "Recherches récentes": ("Recent searches", "Recente zoekopdrachten"),
        "Reconnecte Spotify dans les réglages pour ajouter à la file": ("Reconnect Spotify in settings to add to the queue", "Verbind Spotify opnieuw in de instellingen om aan de wachtrij toe te voegen"),
        "Reconnecte Spotify dans les réglages pour liker des titres": ("Reconnect Spotify in settings to like songs", "Verbind Spotify opnieuw in de instellingen om nummers te liken"),
        "Reconnecte Spotify pour activer « Ajouter à la file » et tes playlists.": ("Reconnect Spotify to enable “Add to queue” and your playlists.", "Verbind Spotify opnieuw om “Aan wachtrij toevoegen” en je playlists te activeren."),
        "Reconnecte Spotify pour ajouter à la file": ("Reconnect Spotify to add to the queue", "Verbind Spotify opnieuw om aan de wachtrij toe te voegen"),
        "Reconnecter": ("Reconnect", "Opnieuw verbinden"),
        "Retirer de tes Titres likés": ("Remove from your Liked Songs", "Verwijderen uit je Gelikete nummers"),
        "Retirer un emoji": ("Remove an emoji", "Een emoji weghalen"),
        "Retiré de tes Titres likés": ("Removed from your Liked Songs", "Verwijderd uit je Gelikete nummers"),
        "Retour": ("Back", "Terug"),
        "Retourne dans Mixtape et réessaie.": ("Go back to Mixtape and try again.", "Ga terug naar Mixtape en probeer opnieuw."),
        "Revoir l'accueil": ("Show welcome again", "Welkom opnieuw tonen"),
        "Rien en lecture": ("Nothing playing", "Er speelt niets"),
        "Rien en lecture sur Spotify": ("Nothing playing on Spotify", "Er speelt niets op Spotify"),
        "Réessayer": ("Try again", "Opnieuw proberen"),
        "Réglages": ("Settings", "Instellingen"),
        "Réglages Système › Confidentialité et sécurité › Automatisation › Mixtape Mac : active ": ("System Settings › Privacy & Security › Automation › Mixtape Mac: turn on ", "Systeeminstellingen › Privacy en beveiliging › Automatisering › Mixtape Mac: zet aan: "),
        "Réglages Système › Confidentialité et sécurité › Automatisation › Mixtape Mac : active « Spotify ».": ("System Settings › Privacy & Security › Automation › Mixtape Mac: turn on “Spotify”.", "Systeeminstellingen › Privacy en beveiliging › Automatisering › Mixtape Mac: zet “Spotify” aan."),
        "Réglages…": ("Settings…", "Instellingen…"),
        "Réinitialiser": ("Reset", "Herstellen"),
        "Réponse de connexion invalide, réessaie.": ("Invalid sign-in response, try again.", "Ongeldig antwoord bij inloggen, probeer opnieuw."),
        "Session Spotify expirée, reconnecte-toi.": ("Spotify session expired, please reconnect.", "Spotify-sessie verlopen, verbind opnieuw."),
        "Sortie": ("Output", "Uitvoer"),
        "Source de la musique": ("Music source", "Muziekbron"),
        "Spotify": ("Spotify", "Spotify"),
        "Spotify n'est pas connecté.": ("Spotify isn't connected.", "Spotify is niet verbonden."),
        "Spotify n'est pas ouvert": ("Spotify isn't open", "Spotify is niet geopend"),
        "Spotify refuse l'accès (403). Ton compte doit être Premium et autorisé.": ("Spotify denied access (403). Your account must be Premium and allowed.", "Spotify weigert toegang (403). Je account moet Premium zijn en toegestaan."),
        "Style des paroles": ("Lyrics style", "Stijl songtekst"),
        "Sur cette pochette, l'artiste cacherait l'horloge : elle reste devant.": ("On this artwork the artist would hide the clock, so it stays in front.", "Op deze hoes zou de artiest de klok verbergen, dus die blijft vooraan."),
        "Synchronisation des paroles": ("Lyrics sync", "Synchronisatie songtekst"),
        "Terminer": ("Finish", "Voltooien"),
        "Tes playlists": ("Your playlists", "Je playlists"),
        "Thème de couleur": ("Color theme", "Kleurthema"),
        "Titre précédent": ("Previous song", "Vorig nummer"),
        "Titre suivant": ("Next song", "Volgend nummer"),
        "Titres": ("Songs", "Nummers"),
        "Titres populaires": ("Popular songs", "Populaire nummers"),
        "Titres, artistes, albums…": ("Songs, artists, albums…", "Nummers, artiesten, albums…"),
        "Ton bureau devient un écran d'ambiance pour Spotify : pochette, halo, horloge et paroles mot par mot. Lance juste un morceau dans Spotify.": ("Your desktop becomes a mood screen for Spotify: artwork, glow, clock and word-by-word lyrics. Just play a song in Spotify.", "Je bureaublad wordt een sfeerscherm voor Spotify: hoes, gloed, klok en songtekst woord voor woord. Speel gewoon een nummer af in Spotify."),
        "Ton bureau devient un écran d'ambiance pour Spotify : pochette, halo, horloge et paroles mot par mot. Lance juste un morceau dans Spotify. Si macOS demande si Mixtape peut contrôler Spotify, clique sur OK.": ("Your desktop becomes a mood screen for Spotify: artwork, glow, clock and word-by-word lyrics. Just play a song in Spotify. If macOS asks whether Mixtape may control Spotify, click OK.", "Je bureaublad wordt een sfeerscherm voor Spotify: hoes, gloed, klok en songtekst woord voor woord. Speel gewoon een nummer af in Spotify. Vraagt macOS of Mixtape Spotify mag bedienen, klik dan op OK."),
        "Ton bureau devient un écran d'ambiance pour ta musique : pochette, halo, horloge et paroles mot par mot. Lance juste un morceau dans Spotify, Apple Music ou un lecteur web. Si macOS demande si Mixtape peut contrôler l'app, clique sur OK.": ("Your desktop becomes a mood screen for your music: artwork, glow, clock and word-by-word lyrics. Just play a song in Spotify, Apple Music or a web player. If macOS asks whether Mixtape may control the app, click OK.", "Je bureaublad wordt een sfeerscherm voor je muziek: hoes, gloed, klok en songtekst woord voor woord. Speel gewoon een nummer af in Spotify, Apple Music of een webspeler. Vraagt macOS of Mixtape de app mag bedienen, klik dan op OK."),
        "Ton bureau devient un écran d'ambiance pour ta musique : pochette, halo, horloge et paroles mot par mot. Lance juste un morceau dans Spotify, Apple Music, Deezer, TIDAL, Amazon Music ou un lecteur web.": ("Your desktop becomes a mood screen for your music: artwork, glow, clock and word-by-word lyrics. Just play a song in Spotify, Apple Music, Deezer, TIDAL, Amazon Music or a web player.", "Je bureaublad wordt een sfeerscherm voor je muziek: hoes, gloed, klok en songtekst woord voor woord. Speel gewoon een nummer af in Spotify, Apple Music, Deezer, TIDAL, Amazon Music of een webspeler."),
        "Trop de requêtes, réessaie dans un instant.": ("Too many requests, try again in a moment.", "Te veel verzoeken, probeer zo opnieuw."),
        "Trouvé : ": ("Found: ", "Gevonden: "),
        "Tu peux fermer cet onglet et retourner dans Mixtape.": ("You can close this tab and go back to Mixtape.", "Je kunt dit tabblad sluiten en teruggaan naar Mixtape."),
        "Téléchargement impossible, réessaie plus tard.": ("Download failed, try again later.", "Downloaden mislukt, probeer later opnieuw."),
        "Téléchargement…": ("Downloading…", "Downloaden…"),
        "Télécharger": ("Download", "Downloaden"),
        "Une nouvelle version est disponible. Clique sur l'icône Mixtape pour la télécharger.": ("A new version is available. Click the Mixtape icon to download it.", "Er is een nieuwe versie. Klik op het Mixtape-pictogram om die te downloaden."),
        "Une étape dans ton navigateur": ("One step in your browser", "Eén stap in je browser"),
        "Vague": ("Wave", "Golf"),
        "Valide la connexion dans ton navigateur…": ("Confirm the sign-in in your browser…", "Bevestig het inloggen in je browser…"),
        "Vérifier maintenant": ("Check now", "Nu controleren"),
        "active « Autoriser JavaScript depuis les Apple Events » (Safari : menu Développement › Réglages développeur ; Chrome, Edge, Brave : Afficher › Options pour les développeurs).": ("turn on “Allow JavaScript from Apple Events” (Safari: Develop menu › Developer Settings; Chrome, Edge, Brave: View › Developer).", "zet “Sta JavaScript van Apple Events toe” aan (Safari: menu Ontwikkel › Ontwikkelaarsinstellingen; Chrome, Edge, Brave: Weergave › Ontwikkelaar)."),
        "album": ("album", "album"),
        "titres": ("songs", "nummers"),
        "« Automatique » suit l'app qui joue (Spotify d'abord si rien ne joue). Lecteurs web pris en charge : YouTube Music, Deezer, SoundCloud, Tidal, Amazon Music… dans Safari, Chrome, Edge ou Brave.": ("“Automatic” follows the app that's playing (Spotify first if nothing is). Supported web players: YouTube Music, Deezer, SoundCloud, Tidal, Amazon Music… in Safari, Chrome, Edge or Brave.", "“Automatisch” volgt de app die speelt (eerst Spotify als er niets speelt). Ondersteunde webspelers: YouTube Music, Deezer, SoundCloud, Tidal, Amazon Music… in Safari, Chrome, Edge of Brave."),
        "« Automatique » suit l'app qui joue (Spotify d'abord si rien ne joue). Marche avec toutes les apps qui s'affichent dans les contrôles multimédia de Windows : Spotify, Apple Music, Deezer, TIDAL, Amazon Music, et les lecteurs web (YouTube Music, SoundCloud…) dans Chrome, Edge ou Firefox. Ouvre l'app pour la voir dans la liste.": ("“Automatic” follows the app that's playing (Spotify first if nothing is). Works with every app shown in the Windows media controls: Spotify, Apple Music, Deezer, TIDAL, Amazon Music, and web players (YouTube Music, SoundCloud…) in Chrome, Edge or Firefox. Open the app to see it in the list.", "“Automatisch” volgt de app die speelt (eerst Spotify als er niets speelt). Werkt met elke app in de mediabediening van Windows: Spotify, Apple Music, Deezer, TIDAL, Amazon Music en webspelers (YouTube Music, SoundCloud…) in Chrome, Edge of Firefox. Open de app om ze in de lijst te zien."),
        "« Create app » : nom Mixtape, coche « Web API ».": ("“Create app”: name it Mixtape, tick “Web API”.", "“Create app”: noem het Mixtape, vink “Web API” aan."),
        "À suivre": ("Up next", "Hierna"),
        "Échap pour fermer · clic droit sur un titre pour plus d'options": ("Esc to close · right-click a song for more options", "Esc om te sluiten · rechtsklik op een nummer voor meer opties"),
        "Échec de la connexion : ": ("Sign-in failed: ", "Inloggen mislukt: "),
        "Économiseur": ("Screen saver", "Schermbeveiliging"),
        "Économiseur d'écran": ("Screen saver", "Schermbeveiliging"),
        "Écran": ("Screen", "Scherm"),
        "⌥ Espace": ("⌥ Space", "⌥ Spatie"),
        "♪ Instrumental": ("♪ Instrumental", "♪ Instrumentaal"),
        // </traductions>
    ]
}

/// Traduit un texte français dans la langue de l'app.
func T(_ fr: String) -> String {
    if L10n.lang == "fr" { return fr }
    guard let t = L10n.table[fr] else { return fr }
    return L10n.lang == "nl" ? t.1 : t.0
}
