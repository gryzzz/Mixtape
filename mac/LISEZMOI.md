# Mixtape Mac 3.1 🎧

Deux choses en une :

- **Fond d'écran Mixtape** : derrière tes fenêtres, la pochette floutée qui bouge, le halo lumineux, la grosse horloge et les paroles synchronisées. Quand tu bouges la souris sur le bureau, la barre de contrôle, la file d'attente et la recherche apparaissent. Elles disparaissent après 4 secondes.
- **Économiseur d'écran Mixtape** : pochette, halo, horloge, paroles, titre et artiste. Il s'affiche quand le Mac est inactif ou verrouillé. Il est fait pour être regardé : toucher la souris le ferme.

L'app vit dans la **barre des menus** (icône ♪ en haut de l'écran), pas dans le Dock.

## Nouveautés 3.1

- **Pochettes en haute définition** : la même pochette est récupérée en 3000 × 3000 dans le catalogue Apple, au lieu des 640 × 640 de Spotify. Si l'album n'y est pas, c'est la version Spotify qui s'affiche.
- **File d'attente** : cliquer un titre de « À suivre » avance jusqu'à lui. Ta playlist continue normalement.
- **Nettoyage automatique** : à chaque installation, les anciens dossiers et zips « Mixtape Mac » de tes Téléchargements partent à la Corbeille. Vide-la pour récupérer la place.

## Nouveautés 3.0

- **Horloge derrière l'artiste** : quand la pochette montre une personne (ou un objet net), elle est détourée et passe devant l'horloge, comme sur l'écran verrouillé de l'iPhone.
- **Paroles façon vidéo** : les mots apparaissent un par un en très grand. Le mot chanté prend la couleur de la pochette.
- **Pochette 3D** : la vraie pochette flotte et penche doucement sur la droite. Elle s'affiche quand il n'y a pas d'effet « horloge derrière l'artiste ».
- **Halo au rythme du son** : demande l'autorisation « Enregistrement de l'écran ». Seul le son de Spotify est utilisé, rien n'est enregistré.
- **Recherche ⌥ + Espace** : s'ouvre au milieu de l'écran, par-dessus tout. On y trouve tes playlists, tes recherches récentes, des pages album cliquables et un « + » pour ajouter un titre à la file (clic droit aussi).
- **Mini-lecteur** : clique sur l'icône ♪ dans la barre des menus pour la pochette, les contrôles, le volume et tous les réglages.

⚠️ Après la mise à jour, **reconnecte Spotify** une fois (bouton dans la recherche ou dans Connexion Spotify), pour autoriser « Ajouter à la file » et les playlists.

## Installer (ou mettre à jour)

1. Supprime l'ancien dossier Mixtape Mac de tes Téléchargements, puis dézippe le nouveau.
2. Ouvre le **Terminal**, tape `bash ` (avec un espace), glisse **build.sh** dans la fenêtre, puis appuie sur Entrée.
3. Attends les ✅. L'ancienne version est fermée et remplacée automatiquement.
4. Si macOS demande si Mixtape Mac peut contrôler Spotify, clique sur **OK**.

## Activer l'économiseur d'écran

1. Réglages Système › **Économiseur d'écran** › choisis **Mixtape** (tout en bas, dans « Autre »).
2. Réglages Système › **Écran verrouillé** › « Lancer l'économiseur d'écran si inactif » : choisis un délai.
3. Astuce pour l'afficher tout de suite : Réglages Système › Bureau et Dock › **Coins actifs** › mets un coin sur « Lancer l'économiseur d'écran ».

⚠️ L'économiseur reçoit la musique de l'app : **Mixtape Mac doit rester ouverte** (icône ♪). Pour qu'elle démarre toute seule : icône ♪ › « Ouvrir au démarrage du Mac ».

## Mini-lecteur ♪ (barre des menus)

Pochette, contrôles, volume, bouton Rechercher, et les interrupteurs :
Fond d'écran Mixtape · Horloge derrière l'artiste · Pochette 3D · Halo au rythme du son · Ouvrir au démarrage du Mac.
En bas : Connexion Spotify, Économiseur, Quitter.

## Si ça ne marche pas

- **Le halo ne bat pas** : Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran › active Mixtape Mac, puis relance l'app. Après chaque reconstruction, macOS peut redemander cette autorisation.
- **⌥ + Espace** est pris par Mixtape dans toutes les apps. Ce raccourci servait à taper une espace insécable.

- **Rien ne change après le build** : vérifie que le Terminal a bien affiché les ✅, puis relance-le.
- **Erreur de compilation** (texte rouge) : envoie-moi une capture.
- **L'économiseur affiche « Ouvre Mixtape Mac »** alors qu'elle est ouverte : macOS bloque peut-être la connexion entre les deux. Dis-le-moi, il y a une autre méthode.
- **L'économiseur ne s'affiche pas dans la liste** : ferme puis rouvre les Réglages Système.
