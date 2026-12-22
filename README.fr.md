<p align="center"><img src="docs/icon.png" width="110" alt="Mixtape"></p>

<h1 align="center">Mixtape</h1>

<p align="center"><b>Ton bureau affiche les paroles en direct.</b><br>
Lance un son : le fond d'écran prend les couleurs de la pochette et les paroles tombent mot par mot.<br>
Pour Spotify, Apple Music et les lecteurs web. Gratuit et open source.</p>

<p align="center">
<a href="https://github.com/gryzzz/mixtape/releases/latest"><img src="https://img.shields.io/github/v/release/gryzzz/mixtape?style=flat-square&color=7c5cff&label=version" alt="Latest release"></a>
<img src="https://img.shields.io/badge/macOS-14%2B-222?style=flat-square&logo=apple" alt="macOS 14+">
<img src="https://img.shields.io/badge/Windows-10%20%7C%2011%20(beta)-222?style=flat-square" alt="Windows 10 and 11, beta">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-222?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
<a href="#installer">Installer</a> ·
<a href="#ce-que-ça-fait">Ce que ça fait</a> ·
<a href="https://gryzzz.github.io/Mixtape/">Site web</a> ·
<a href="https://gryzzz.github.io/Mixtape/aide.html">Aide</a> ·
<a href="https://gryzzz.github.io/Mixtape/confidentialite.html">Confidentialité</a> ·
<a href="README.md">English</a>
</p>

<p align="center"><a href="docs/demo-real.mp4"><img src="docs/demo-real.gif" width="880" alt="Enregistrement d'écran de Mixtape sur un Mac : paroles mot par mot avec emojis, recherche d'un titre, et tout le fond d'écran change avec lui"></a></p>
<p align="center"><sub>Vrai enregistrement d'écran sur un Mac. <a href="docs/demo-real.mp4">Voir la vidéo</a></sub></p>

**Sur Mac**, colle ça dans le Terminal :

```bash
curl -fsSL https://raw.githubusercontent.com/gryzzz/mixtape/main/install.sh | bash
```

**Sur Windows (bêta)**, prends [`Mixtape-Windows-Setup.exe`](https://github.com/gryzzz/mixtape/releases/latest/download/Mixtape-Windows-Setup.exe). Homebrew, Scoop et l'installation à la main sont dans [Installer](#installer).

Lance ta musique et le fond d'écran suit. Pas besoin de compte, de clé d'API ni de Spotify Premium pour les paroles. Pas de musique sous la main ? Active le **mode démo** dans les réglages.

## Ce que ça fait

- 🎤 **Paroles mot par mot** en 6 styles : mots géants, karaoké, discret, vague, machine à écrire, clip de rap.
- 🔥 **Emojis qui réagissent aux mots** : des milliers de mots en français, anglais et néerlandais, argot et rap compris (*moula*, *frérot*, *tieks*…). Dis *Casablanca* ou *212* et 🇲🇦 jaillit.
- 🕒 **Horloge derrière l'artiste**, détouré depuis la pochette.
- 💓 **Halo et pochette 3D au rythme**, sans enregistrer ton écran ni ton son.
- 📜 **Toutes les paroles** dans une petite fenêtre qui reste par-dessus les autres pendant que tu travailles : clique sur une ligne, la chanson y saute.
- 📊 **Ta rétro** : ta semaine, ton mois ou ton année en musique (minutes, artistes et titres préférés, le moment où tu écoutes), en image story à partager. Tout reste sur ton ordinateur.
- 🔎 **Recherche par-dessus tout** : <kbd>⌥ Espace</kbd> sur Mac, <kbd>Alt Espace</kbd> sur Windows (demande Spotify Premium).
- 📸 **Partager ce moment** : une image format story avec la ligne en cours.
- 🌙 **Économiseur d'écran et mini-lecteur** dans le même style.
- 🔋 **Pause automatique** quand le bureau est caché ou qu'une app est en plein écran.

<table>
<tr>
<td align="center"><img src="docs/vraies/horloge-drake.jpg" width="400" alt="Horloge derrière l'artiste"><br><b>Horloge derrière l'artiste</b></td>
<td align="center"><img src="docs/vraies/emoji-werenoi.jpg" width="400" alt="Emojis avec les paroles"><br><b>Emojis avec les paroles</b></td>
</tr>
<tr>
<td align="center"><img src="docs/vraies/horloge-alicia-keys.jpg" width="400" alt="Mini-lecteur dans la barre des menus"><br><b>Mini-lecteur dans la barre des menus</b></td>
<td align="center"><img src="docs/vraies/file-mary-j-blige.jpg" width="400" alt="File « À suivre »"><br><b>File « À suivre »</b></td>
</tr>
</table>

<details>
<summary><b>Toutes les fonctions, Mac et Windows</b></summary>

| | Mac | Windows (bêta) |
|---|:-:|:-:|
| Fond d'écran animé (pochette, halo, horloge, paroles mot par mot) | ✅ | ✅ |
| Pochette 3D qui flotte | ✅ | ✅ |
| Pochettes en haute définition | ✅ | ✅ |
| Économiseur d'écran | ✅ | ✅ |
| Mini-lecteur (barre des menus / près de l'horloge) | ✅ | ✅ |
| Recherche par-dessus tout : titres, artistes, albums, playlists | ⌥ Espace | Alt + Espace |
| Ajouter à la file d'attente | ✅ | ✅ |
| Halo et pochette 3D au rythme du son (sans autorisation) | ✅ | ✅ |
| 6 styles de paroles : mots géants, karaoké, discret, vague, machine à écrire, clip de rap | ✅ | ✅ |
| Transitions entre morceaux | ✅ | ✅ |
| Réglages avec aperçu en direct | ✅ | ✅ |
| Mise à jour en 1 clic | ✅ | ✅ |
| Mode économie (pause si le bureau est caché, en plein écran ou après 5 min de pause) | ✅ | ✅ |
| Emojis qui jaillissent avec les paroles : des milliers de mots, dans la langue de la ligne, argot et rap français compris (moula, frérot, tieks, keufs…), et le drapeau de chaque pays, par son nom, ses villes ou son indicatif (Maroc, Casablanca, 212 → 🇲🇦), jusqu'à trois par ligne, chacun avec son mouvement | ✅ | ✅ |
| Thèmes de couleur : pochette, néon, noir et blanc, ta couleur | ✅ | ✅ |
| Bouton ❤️ pour ajouter le titre à tes Titres likés | ✅ | ✅ |
| Horloge derrière l'artiste (détourage) | ✅ | ✅ |
| Plein écran par-dessus tout (barre des menus, Dock, barre des tâches) | ⌃⌥⌘ F | Ctrl + Alt + Maj + F |
| Toutes les paroles dans une fenêtre, clic sur une ligne pour y sauter | ⌃⌥⌘ L | Ctrl + Alt + Maj + L |
| Ta rétro : semaine, mois, année, en image à partager (gardée seulement sur ton ordinateur) | ✅ | ✅ |
| Paroles déjà vues gardées sur l'ordinateur (marche sans Internet) | ✅ | ✅ |
| Recaler les paroles d'un titre (−1,5 à +1,5 s, gardé par titre) | ⌃⌥⌘ ← / → | Ctrl + Alt + Maj + ← / → |
| Retirer un emoji qui n'a rien à voir (clic droit) | ✅ | ✅ |
| Clip en fond : l'extrait officiel de 30 s, muet, en boucle (quand le titre a un clip) | ✅ | ✅ |
| Spotify, Apple Music, lecteurs web (YouTube Music, Deezer…) | ✅ | ✅ + presque toutes les apps de musique |
| Partager ce moment : une image story 1080 × 1920 avec la ligne en cours | ✅ | ✅ |
| Signaler un bug ou des paroles décalées : ouvre un ticket GitHub pré-rempli, que tu relis avant d'envoyer | ✅ | ✅ |
| Mode démo : une chanson inventée en boucle, pour essayer sans musique | ✅ | ✅ |
| Français, English, Nederlands | ✅ | ✅ |

</details>

Les paroles viennent de [LRCLIB](https://lrclib.net) et le tempo de chaque morceau de l'API publique de [Deezer](https://developers.deezer.com) (gratuits, sans compte). Ça marche avec Spotify, Apple Music et les lecteurs web ; sur Windows, avec presque toutes les apps de musique. Sur Mac, les lecteurs web demandent d'activer une fois « Autoriser JavaScript depuis les Apple Events » dans le navigateur.

## Installer

### Mac (macOS 14 Sonoma ou plus récent)

**Le plus simple** : ouvre le Terminal, colle cette ligne puis appuie sur Entrée. Pas de blocage « Apple n'a pas pu vérifier… », et ça sert aussi pour les mises à jour.

```
curl -fsSL https://raw.githubusercontent.com/gryzzz/mixtape/main/install.sh | bash
```

**Avec Homebrew :**

```
brew tap gryzzz/mixtape https://github.com/gryzzz/mixtape
brew install --cask mixtape
```

**Ou à la main :**
1. Télécharge **`Mixtape-Mac.dmg`** depuis la [dernière version](https://github.com/gryzzz/mixtape/releases/latest).
2. Glisse **Mixtape Mac** dans **Applications**.
3. Double-clique sur **Économiseur Mixtape.saver** pour installer l'économiseur d'écran.
4. Ouvre l'app. Si macOS dit qu'elle ne peut pas être vérifiée, va dans **Réglages Système › Confidentialité et sécurité**, puis clique sur **Ouvrir quand même**. À faire une seule fois : l'app n'est pas signée par Apple.
5. Les écrans d'accueil te guident pour le reste.

### Windows (10 ou 11, bêta)

> **Bêta : testeurs bienvenus.** L'app Windows a été vérifiée sur des machines virtuelles, pas encore sur beaucoup de vrais PC. Un souci ? Clic droit sur l'icône près de l'horloge › **Signaler un bug**.

**Avec [Scoop](https://scoop.sh) :**

```
scoop bucket add mixtape https://github.com/gryzzz/mixtape
scoop install mixtape
```

winget (`winget install gryzzz.Mixtape`) arrive bientôt.

**Ou à la main :**
1. Télécharge **`Mixtape-Windows-Setup.exe`** depuis la [dernière version](https://github.com/gryzzz/mixtape/releases/latest).
2. Ouvre-le : l'installation se fait toute seule, sans rien choisir. Mixtape s'ouvre à la fin.
3. Mets de la musique : ton fond d'écran la suit. L'icône Mixtape est près de l'horloge (clique sur **^** si elle est cachée).

**Pourquoi Windows affiche un avertissement ?** Mixtape est jeune et n'a pas encore de signature numérique : Windows ne connaît pas son éditeur et le dit. Le code est public et chaque version est fabriquée par GitHub à partir de ce code. Ne continue que si le fichier vient bien de la page de ce projet : dans Edge, **…** › **Conserver** ; puis **Informations complémentaires** › **Exécuter quand même**.

**Désinstaller** : clic droit sur l'icône Mixtape › **Plus** › **Désinstaller Mixtape**, ou Paramètres Windows › Applications.

**Le fond d'écran ne s'affiche pas sur Windows ?** Rouvre Mixtape (Bureau ou menu Démarrer) : le mini-lecteur s'ouvre et le fond d'écran est remis en place. Si ça ne suffit pas, ouvre un ticket avec le fichier `%APPDATA%\Mixtape\journal.txt` (il ne contient rien de personnel).

**D'où viennent les clips ?** De l'[iTunes Search API](https://performance-partners.apple.com/search-api), publique et documentée par Apple : quand un titre a un clip officiel dans le catalogue Apple Music, Mixtape montre son extrait officiel de 30 s, muet et en boucle, à la place de la pochette floue (avec la mention « Extrait du clip · Apple Music », et clic droit › *Ouvrir le clip dans Apple Music*). Seulement un clip du même artiste et du même titre : l'officiel d'abord, une version live s'il n'y a rien d'autre, jamais une lyric video. Pas de clip ? Mets le tien dans le dossier « Mes clips » (Réglages), nommé « Artiste - Titre », ou choisis une vidéo pour ce titre. Les Canvas de Spotify et les pochettes animées d'Apple Music ne sont pas accessibles aux autres apps : Mixtape ne les utilise pas. Les vidéos sont gardées en cache (300 Mo au plus). Pour le couper : *Clip en fond* ; il est coupé sur batterie avec le mode économie, et avec *Horloge derrière l'artiste*.

Pour désinstaller sur Mac : bouton **Désinstaller** dans le mini-lecteur.

## La recherche (facultatif)

La recherche, les playlists, « Ajouter à la file » et le bouton ❤️ passent par l'API de Spotify. Il faut donc :

- un compte **Spotify Premium** ;
- un **Client ID** gratuit, créé une seule fois sur [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard). Les écrans d'accueil expliquent comment faire.

Sans ça, tout le reste marche : fond d'écran, paroles, horloge, contrôles et économiseur.

> Spotify limite chaque Client ID à 5 comptes en mode développement. Chacun peut donc créer le sien, ou le propriétaire d'un Client ID peut ajouter jusqu'à 5 amis dans son tableau de bord Spotify (onglet *User Management*).

## Pour les développeurs

```
mac/        App Mac (Swift / SwiftUI) + économiseur d'écran
windows/    App Windows (C# / WPF, .NET 8) + installateur Inno Setup
tools/      translations.py (traductions FR / EN / NL), emojis.py (mots → emojis), previews.py (images du README)
docs/       aperçus, icône et site web (GitHub Pages)
```

- Le site est dans `docs/` (GitHub Pages, branche `main`, dossier `/docs`) : `docs/index.html` est une seule page autonome.
- Chaque envoi sur `main` compile les deux versions sur GitHub Actions (onglet **Actions**).
- Pour publier une version : change le numéro dans le fichier `VERSION` (par exemple `3.3.0`) et envoie-le sur `main`. GitHub fabrique le `.dmg` et l'installateur Windows, puis les met en ligne tout seul. Les apps installées proposent alors la mise à jour.
- Sur Mac, en local : `bash mac/build.sh` (il faut Xcode).

## Merci

- Paroles : [LRCLIB](https://lrclib.net) · Tempo : [Deezer](https://developers.deezer.com) · Pochettes HD : iTunes Search
- Emojis sur Windows : [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) © Microsoft Corporation, licence [MIT](https://github.com/microsoft/fluentui-emoji/blob/main/LICENSE)
- Drapeaux sur Windows : [Twemoji](https://github.com/jdecked/twemoji), © Twitter et les contributeurs, licence [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- Mixtape n'est pas affilié à Spotify. Spotify est une marque de Spotify AB.

Licence [MIT](LICENSE). Si Mixtape te plaît, laisse une ⭐ au dépôt : ça aide d'autres gens à le trouver.
