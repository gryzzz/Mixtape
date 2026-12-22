#!/bin/bash
# Construit et installe Mixtape Mac (fond d'écran) + l'économiseur d'écran Mixtape.
# Lance-le avec :  bash build.sh
set -euo pipefail
cd "$(dirname "$0")"

ARCH="$(uname -m)"
APP="Mixtape Mac.app"
SAVER="Mixtape.saver"
TARGET="$ARCH-apple-macos14.0"

VERSION="$(cat ../VERSION 2>/dev/null || echo 0)"
echo "🎧 Construction de Mixtape Mac $VERSION ($ARCH)…"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "❌ Le compilateur Swift est introuvable."
  echo "   Installe Xcode depuis l'App Store, ou lance : xcode-select --install"
  exit 1
fi
if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 14 ]; then
  echo "❌ Il faut macOS 14 (Sonoma) ou plus récent."
  exit 1
fi
SDK="$(xcrun --sdk macosx --show-sdk-path)"

# Ferme l'ancienne version si elle tourne encore
killall MixtapeMac 2>/dev/null || true

rm -rf build
mkdir -p "build/$APP/Contents/MacOS" "build/$APP/Contents/Resources" "build/$SAVER/Contents/MacOS"

echo "  • Fond d'écran…"
swiftc -O -swift-version 5 -parse-as-library -target "$TARGET" -sdk "$SDK" \
  -module-name MixtapeMac \
  Sources/Shared/*.swift Sources/App/*.swift \
  -o "build/$APP/Contents/MacOS/MixtapeMac"
cp Info.plist "build/$APP/Contents/Info.plist"
iconutil -c icns Icon/AppIcon.iconset -o "build/$APP/Contents/Resources/AppIcon.icns"
cp Demo/demo.jpg Demo/demo-mask.png "build/$APP/Contents/Resources/"

echo "  • Économiseur d'écran…"
swiftc -O -swift-version 5 -parse-as-library -target "$TARGET" -sdk "$SDK" \
  -module-name MixtapeSaver -emit-library \
  -Xlinker -install_name -Xlinker "@rpath/MixtapeSaver" \
  Sources/Shared/*.swift Sources/Saver/*.swift \
  -o "build/$SAVER/Contents/MacOS/MixtapeSaver"
cp SaverInfo.plist "build/$SAVER/Contents/Info.plist"

for PLIST in "build/$APP/Contents/Info.plist" "build/$SAVER/Contents/Info.plist"; do
  [ "$VERSION" = 0 ] || /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
done

xattr -cr build
codesign --force --deep --sign - "build/$APP"
codesign --force --deep --sign - "build/$SAVER"

# Installation
# (l'ancienne version a pu être rouverte pendant la compilation : on la ferme encore, sinon elle reste en mémoire)
killall MixtapeMac 2>/dev/null || true
sleep 1
mkdir -p "$HOME/Library/Screen Savers"
rm -rf "$HOME/Library/Screen Savers/$SAVER"
cp -R "build/$SAVER" "$HOME/Library/Screen Savers/"
killall legacyScreenSaver 2>/dev/null || true
echo "✅ Économiseur installé (Réglages Système › Économiseur d'écran › Mixtape)."

INSTALLED=0
if rm -rf "/Applications/$APP" 2>/dev/null && cp -R "build/$APP" /Applications/ 2>/dev/null; then
  INSTALLED=1
  echo "✅ Mixtape Mac installée dans Applications."
fi

# ── Nettoyage automatique des anciennes versions ──────────────────────────
# Les anciens dossiers et zips « Mixtape Mac » des Téléchargements vont à la Corbeille
# (le dossier en cours d'utilisation est gardé).
HERE="$(pwd -P)"
TRASH="$HOME/.Trash"
STAMP="$(date +%Y%m%d-%H%M%S)"
CLEANED=0
for dir in "$HOME/Downloads"/Mixtape\ Mac*; do
  [ -d "$dir" ] || continue
  [ "$(cd "$dir" && pwd -P)" = "$HERE" ] && continue
  { [ -f "$dir/build.sh" ] || [ -f "$dir/Mixtape Mac/build.sh" ]; } || continue
  mv "$dir" "$TRASH/$(basename "$dir") $STAMP" 2>/dev/null && CLEANED=$((CLEANED + 1)) || true
done
for zip in "$HOME/Downloads"/Mixtape\ Mac*.zip; do
  [ -f "$zip" ] || continue
  mv "$zip" "$TRASH/$(basename "$zip" .zip) $STAMP.zip" 2>/dev/null && CLEANED=$((CLEANED + 1)) || true
done
if [ "$CLEANED" -gt 0 ]; then
  echo "🧹 $CLEANED ancienne(s) version(s) mise(s) à la Corbeille."
fi

if [ "$INSTALLED" -eq 1 ]; then
  rm -rf build          # la copie de travail ne sert plus
  open "/Applications/$APP"
else
  echo "✅ Mixtape Mac construite dans : $(pwd)/build/$APP"
  open "build/$APP"
fi
echo "🎵 Clique sur l'icône ♪ dans la barre des menus. Recherche : ⌥ + Espace."
