#!/bin/bash
# Installe (ou met à jour) Mixtape sur Mac en une ligne :
#   curl -fsSL https://raw.githubusercontent.com/gryzzz/mixtape/main/install.sh | bash
# Télécharge la dernière version, copie l'app dans Applications et l'économiseur,
# sans le blocage « Apple n'a pas pu vérifier… ».
set -euo pipefail

echo "🎧 Installation de Mixtape…"
TMP="$(mktemp -d)"
trap 'hdiutil detach "$TMP/mnt" -quiet 2>/dev/null || true; rm -rf "$TMP"' EXIT

curl -fL --progress-bar -o "$TMP/Mixtape-Mac.dmg" \
  "https://github.com/gryzzz/mixtape/releases/latest/download/Mixtape-Mac.dmg"

mkdir -p "$TMP/mnt"
hdiutil attach "$TMP/Mixtape-Mac.dmg" -nobrowse -quiet -mountpoint "$TMP/mnt"

killall MixtapeMac 2>/dev/null || true
rm -rf "/Applications/Mixtape Mac.app"
cp -R "$TMP/mnt/Mixtape Mac.app" /Applications/

mkdir -p "$HOME/Library/Screen Savers"
rm -rf "$HOME/Library/Screen Savers/Mixtape.saver"
cp -R "$TMP/mnt/Économiseur Mixtape.saver" "$HOME/Library/Screen Savers/Mixtape.saver"

xattr -dr com.apple.quarantine "/Applications/Mixtape Mac.app" 2>/dev/null || true
xattr -dr com.apple.quarantine "$HOME/Library/Screen Savers/Mixtape.saver" 2>/dev/null || true
killall legacyScreenSaver 2>/dev/null || true

echo "✅ Mixtape est installée. Ouverture…"
open "/Applications/Mixtape Mac.app"
