# Mixtape sur le Microsoft Store

1. Crée un compte développeur individuel (gratuit) : https://storedeveloper.microsoft.com
2. Dans Partner Center : **Nouveau produit** › **MSIX**, puis réserve un nom.
3. Ouvre **Gestion du produit** › **Identité du produit** et recopie les 3 valeurs dans `identite.json`.
4. Sur GitHub : **Actions** › **Paquet Microsoft Store** › **Run workflow**, puis télécharge `Mixtape-Microsoft-Store`.
5. Dans Partner Center, dépose le `.msix` et remplis la fiche (textes, captures, âge, adresse de la politique de confidentialité, obligatoire).
6. Microsoft demande pourquoi l'app utilise `runFullTrust`. Réponse possible : « Mixtape is a classic desktop app (WPF). It draws an animated wallpaper behind the desktop icons, reads the current song from the Windows media controls and registers global keyboard shortcuts. »

Le fichier n'est pas signé : on ne peut pas l'installer en double-cliquant. Le Store le signe après sa vérification.

Différences avec la version de GitHub : pas d'économiseur d'écran (Windows ne le trouverait pas), mises à jour et désinstallation par Windows.
