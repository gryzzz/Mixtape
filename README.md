<p align="center"><img src="docs/icon.png" width="110" alt="Mixtape"></p>

<h1 align="center">Mixtape</h1>

<p align="center"><b>Turn your desktop into a live lyrics wallpaper.</b><br>
Play a song: the wallpaper takes the colors of the cover and the lyrics land word by word.<br>
For Spotify, Apple Music and web players. Free and open source.</p>

<p align="center">
<a href="https://github.com/gryzzz/mixtape/releases/latest"><img src="https://img.shields.io/github/v/release/gryzzz/mixtape?style=flat-square&color=7c5cff&label=download" alt="Latest release"></a>
<img src="https://img.shields.io/badge/macOS-14%2B-222?style=flat-square&logo=apple" alt="macOS 14+">
<img src="https://img.shields.io/badge/Windows-10%20%7C%2011%20(beta)-222?style=flat-square" alt="Windows 10 and 11, beta">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-222?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
<a href="#install">Install</a> ·
<a href="#what-it-does">What it does</a> ·
<a href="#supported-music-services">Music services</a> ·
<a href="#faq">FAQ</a> ·
<a href="https://gryzzz.github.io/Mixtape/">Website</a> ·
<a href="https://gryzzz.github.io/Mixtape/aide.html">Help</a> ·
<a href="https://gryzzz.github.io/Mixtape/confidentialite.html">Privacy</a> ·
<a href="README.fr.md">Français</a>
</p>

<p align="center"><a href="docs/demo-real.mp4"><img src="docs/demo-real.gif" width="880" alt="Screen recording of Mixtape on a Mac: lyrics appear word by word with emojis, a song is searched and played, and the whole wallpaper changes with it"></a></p>
<p align="center"><sub>Real screen recording on a Mac, not a mockup. <a href="docs/demo-real.mp4">Watch the video</a></sub></p>

**On a Mac**, paste this in Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/gryzzz/mixtape/main/install.sh | bash
```

**On Windows (beta)**, get [`Mixtape-Windows-Setup.exe`](https://github.com/gryzzz/mixtape/releases/latest/download/Mixtape-Windows-Setup.exe). Homebrew, Scoop and manual installs are under [Install](#install).

Press play in your music app and the wallpaper follows. You don't need an account, an API key or Spotify Premium for the lyrics. No music at hand? Turn on **demo mode** in the settings.

## What it does

- 🎤 **Word-by-word lyrics** in 6 styles: giant words, karaoke, minimal, wave, typewriter, rap video.
- 🔥 **Emojis that react to the words**: thousands of words in English, French and Dutch, slang included. Mixtape spots the language of each line, and every emoji moves its own way: hearts beat, fire flickers, cars drive off. Say *Casablanca* or *212* and 🇲🇦 pops out.
- 🕒 **A clock behind the artist**, cut out from the cover.
- 💓 **A glow and a 3D cover on the beat**, without recording your screen or your audio.
- 📜 **All the lyrics** in a small window that stays on top while you work: click a line and the song jumps there.
- 📊 **Your recap**: your week, month or year in music (minutes, top artists and songs, when you listen), as a story image to share. Everything stays on your computer.
- 🔎 **Search over everything**: <kbd>⌥ Space</kbd> on Mac, <kbd>Alt Space</kbd> on Windows (needs Spotify Premium).
- 📸 **Share this moment**: a story-size image with the current line.
- 🌙 **Screen saver and mini player** with the same look.
- 🔋 **Pauses by itself** when the desktop is hidden or an app is full screen.

<table>
<tr>
<td align="center"><img src="docs/vraies/horloge-drake.jpg" width="400" alt="Clock behind the artist"><br><b>Clock behind the artist</b></td>
<td align="center"><img src="docs/vraies/emoji-werenoi.jpg" width="400" alt="Emojis with the lyrics"><br><b>Emojis with the lyrics</b></td>
</tr>
<tr>
<td align="center"><img src="docs/vraies/horloge-alicia-keys.jpg" width="400" alt="Menu bar mini player"><br><b>Menu bar mini player</b></td>
<td align="center"><img src="docs/vraies/file-mary-j-blige.jpg" width="400" alt="Up next queue"><br><b>Up next queue</b></td>
</tr>
</table>

<details>
<summary><b>Every feature, Mac and Windows</b></summary>

| | Mac | Windows (beta) |
|---|:-:|:-:|
| Animated wallpaper (artwork, glow, clock, word-by-word lyrics) | ✅ | ✅ |
| 6 lyric styles: giant words, karaoke, minimal, wave, typewriter, rap video | ✅ | ✅ |
| Emojis popping out with the lyrics | ✅ | ✅ |
| Color themes: artwork, neon, black & white, your color | ✅ | ✅ |
| Glow and 3D cover on the beat (no permission needed) | ✅ | ✅ |
| Floating 3D cover, HD artwork | ✅ | ✅ |
| Song title shown big when the track changes | ✅ | ✅ |
| Screen saver | ✅ | ✅ |
| Mini player (menu bar / next to the clock) | ✅ | ✅ |
| Search over everything: songs, artists, albums, playlists | ⌥ Space | Alt + Space |
| Add to queue, ❤️ Like | ✅ | ✅ |
| Settings with live preview, 1-click updates | ✅ | ✅ |
| Battery saver | ✅ | ✅ |
| Clock behind the artist (subject cut-out) | ✅ | ✅ |
| Full screen over everything (menu bar, Dock, taskbar) | ⌃⌥⌘ F | Ctrl + Alt + Shift + F |
| All the lyrics in a window, click a line to jump there | ⌃⌥⌘ L | Ctrl + Alt + Shift + L |
| Your recap: week, month, year, as an image to share (kept on your computer only) | ✅ | ✅ |
| Lyrics you've already seen are kept on your computer (works offline) | ✅ | ✅ |
| Nudge a song's lyrics (−1.5 to +1.5 s, saved per song) | ⌃⌥⌘ ← / → | Ctrl + Alt + Shift + ← / → |
| Remove an emoji that doesn't fit (right-click) | ✅ | ✅ |
| Music video background: the official 30 s preview, muted, looping (when the song has one) | ✅ | ✅ |
| Share this moment: a 1080 × 1920 story image with the current line | ✅ | ✅ |
| Report a bug or out-of-sync lyrics: opens a pre-filled GitHub issue you review first | ✅ | ✅ |
| Demo mode: a made-up song in a loop, to try it without music | ✅ | ✅ |
| English, Français, Nederlands | ✅ | ✅ |

</details>

## Install

### macOS (14 Sonoma or later)

**Easiest**: open Terminal, paste this line and press Enter. No "Apple could not verify…" warning, and it also works for updates.

```
curl -fsSL https://raw.githubusercontent.com/gryzzz/mixtape/main/install.sh | bash
```

**With Homebrew:**

```
brew tap gryzzz/mixtape https://github.com/gryzzz/mixtape
brew install --cask mixtape
```

**Or by hand:**
1. Download **`Mixtape-Mac.dmg`** from the [latest release](https://github.com/gryzzz/mixtape/releases/latest).
2. Drag **Mixtape Mac** into **Applications**.
3. Double-click **Économiseur Mixtape.saver** to install the screen saver.
4. Open the app. If macOS says it can't be verified, go to **System Settings › Privacy & Security** and click **Open Anyway**. Only once: the app isn't signed by Apple.

### Windows (10 or 11, beta)

> **Beta: testers welcome.** The Windows app has been checked on virtual machines, not on many real PCs yet. Something wrong? Right-click the tray icon › **Report a bug**.

**With [Scoop](https://scoop.sh):**

```
scoop bucket add mixtape https://github.com/gryzzz/mixtape
scoop install mixtape
```

winget (`winget install gryzzz.Mixtape`) is coming soon.

**Or by hand:**
1. Download **`Mixtape-Windows-Setup.exe`** from the [latest release](https://github.com/gryzzz/mixtape/releases/latest).
2. Open it: it installs by itself, nothing to choose. Mixtape opens when it's done.
3. Play some music: your wallpaper follows it. The Mixtape icon is next to the clock (click **^** if it's hidden).

**Why does Windows show a warning?** Mixtape is young and doesn't have a digital signature yet, so Windows doesn't know its publisher and says so. The code is public and every version is built by GitHub from that code. Only go on if the file comes from this project's page: in Edge, **…** › **Keep**; then **More info** › **Run anyway**.

**Uninstall**: right-click the Mixtape icon › **More** › **Uninstall Mixtape**, or Windows Settings › Apps.

## Supported music services

| Service | macOS | Windows (beta) |
|---|:-:|:-:|
| Spotify (desktop app) | ✅ | ✅ |
| Apple Music | ✅ (Music app) | ✅ (Apple Music app) |
| Deezer, TIDAL, Amazon Music (desktop apps) | — | ✅ |
| Web players: YouTube Music, Deezer, SoundCloud, TIDAL, Amazon Music… | ✅ Safari, Chrome, Edge, Brave ¹ | ✅ any browser |
| Other players shown in the Windows media controls (VLC, Media Player…) | — | ✅ |

Pick the source in Settings › Music, by right-clicking the desktop (Mac) or from the tray icon (Windows). **Automatic** follows whatever is playing, Spotify first. Artwork, lyrics and the beat glow work with every service. The queue and ❤️ use the Spotify Web API, so they only show up when the source is Spotify. Search uses Spotify too; on Mac, it also searches your Apple Music library when Apple Music is playing.

¹ On Mac, web players need **Allow JavaScript from Apple Events** turned on once in the browser (Safari: Develop › Developer Settings; Chrome/Edge/Brave: View › Developer), and next/previous rely on each site's buttons, so they can break if a site changes. macOS gives no public way to read other desktop apps (Apple restricted the private MediaRemote framework in macOS 15.4), so on Mac use the web player of Deezer, TIDAL or Amazon Music.

## FAQ

**Do I need Spotify Premium?**
No for the wallpaper, lyrics, glow, controls and screen saver. Search, playlists, queue and the ❤️ button use the Spotify Web API, which needs **Premium** and a free **Client ID** that you create once on [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard). The welcome screens show you how.

**Where do the lyrics come from?**
From [LRCLIB](https://lrclib.net), a free and open lyrics database. If a song has no synced lyrics, Mixtape shows the title in big letters instead.

**Does it record my screen or my audio?**
No. There is also no account, no ads and no tracking: the [privacy page](https://gryzzz.github.io/Mixtape/confidentialite.html) lists every service the app contacts. The beat comes from the song's tempo (public [Deezer](https://developers.deezer.com) API), not from listening to your audio.

**The wallpaper doesn't show up on Windows?**
Open Mixtape again (desktop or Start menu): the mini-player opens and the wallpaper is put back in place. If that's not enough, open an issue with the file `%APPDATA%\Mixtape\journal.txt` (nothing personal in it).

**The lyrics are a bit early or late on one song?**
Press ⌃⌥⌘ ← / → (Mac) or Ctrl + Alt + Shift + ← / → (Windows) while it plays: the shift is saved for that song. Bluetooth headphones are compensated automatically.

**Where do the music videos come from?**
From Apple's public, documented [iTunes Search API](https://performance-partners.apple.com/search-api): when a song has an official music video in the Apple Music catalog, Mixtape plays its official 30-second preview, muted and looping, instead of the blurred cover (it's marked "Music video preview · Apple Music", and right-click › *Open the music video in Apple Music*). Only a video with the same artist and title is used: the official one first, a live version if there's nothing else, never a lyric video. No video for a song? Put your own in the *My clips* folder (Settings), named “Artist - Title”, or pick one for that song. Spotify Canvas and Apple Music animated covers aren't available to other apps, so Mixtape doesn't use them. Videos are cached (300 MB max). Turn it off with *Music video background*; it's off on battery with energy saver, and with *Clock behind the artist*.

**Does it slow down my computer?**
Animations run on the GPU (Core Animation / WPF) and pause automatically when nobody can see them.

**Can my friends use my Client ID?**
Spotify limits each Client ID to 5 accounts in development mode. Add friends in your Spotify dashboard (*User Management*), or let each person create their own.

## Contributing

Ideas, bugs and pull requests are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). Good first ideas: new emoji words in [`tools/emojis.py`](tools/emojis.py), new languages in [`tools/translations.py`](tools/translations.py).

```
mac/        macOS app (Swift / SwiftUI) + screen saver
windows/    Windows app (C# / WPF, .NET 8) + Inno Setup installer
tools/      translations.py, emojis.py, previews.py (README images)
docs/       previews, icon and the website (GitHub Pages)
```

The website lives in `docs/` (GitHub Pages, branch `main`, folder `/docs`): `docs/index.html` is a single self-contained page.

Every push to `main` runs the automated tests (`mac/test.sh`, `windows/Tests`) and builds both apps on GitHub Actions. Changing the number in `VERSION` publishes a new release automatically, and installed apps offer the update.

## Credits

- Lyrics: [LRCLIB](https://lrclib.net) · Tempo: [Deezer](https://developers.deezer.com) · HD artwork: iTunes Search
- Artist cut-out on Windows: [U²-Net](https://github.com/xuebinqin/U-2-Net) (U²-Netp model, Apache 2.0) run with [ONNX Runtime](https://github.com/microsoft/onnxruntime) (MIT)
- Emoji images on Windows: [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) © Microsoft Corporation, [MIT](https://github.com/microsoft/fluentui-emoji/blob/main/LICENSE)
- Flag images on Windows: [Twemoji](https://github.com/jdecked/twemoji), © Twitter and contributors, [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- Mixtape is not affiliated with Spotify. Spotify is a trademark of Spotify AB.

<p align="center">Like it? A ⭐ helps other people find it.</p>

<p align="center"><a href="LICENSE">MIT License</a></p>
