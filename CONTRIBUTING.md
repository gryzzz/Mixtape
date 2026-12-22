# Contributing to Mixtape

Thanks for wanting to help! Here is how to get started.

## Easy first contributions

- **New emoji words**: add words to `GROUPS` in [`tools/emojis.py`](tools/emojis.py) (lowercase, no accents), then run `python3 tools/emojis.py`. If you add a new emoji, run `python3 tools/emojis.py --images` to fetch its Windows image.
- **Translations**: add or fix entries in [`tools/translations.py`](tools/translations.py), then run `python3 tools/translations.py`. The key is the French text.
- **README images**: `python3 tools/previews.py` regenerates the previews in `docs/`. The demo at the top (`docs/demo-real.mp4` / `.gif`) is a real screen recording, without sound.
- **Website**: the site is in `docs/` (GitHub Pages, branch `main`, folder `/docs`). Edit `docs/index.html` (one self-contained page, FR/EN, no external scripts). `aide.html` (help) and `confidentialite.html` (privacy) share `page.css` and `page.js`. If the app contacts a new service or saves something new, update the privacy page.

## Building

- **macOS**: `bash mac/build.sh` (needs Xcode command line tools). It builds the app and the screen saver.
- **Windows**: open `windows/Mixtape/Mixtape.csproj` with Visual Studio 2022 or run `dotnet build` (needs the .NET 8 SDK).
- Every push and pull request is built on GitHub Actions for both platforms: check the **Actions** tab.

## Pull requests

- Keep the Mac and Windows apps in sync when you add a feature (or say in the PR which side is missing).
- Never commit secrets: the Spotify Client ID is entered by each user in the app.
- Don't add copyrighted album covers or lyrics to the repository.
- Releases are published by changing `VERSION`: leave that to the maintainer.
