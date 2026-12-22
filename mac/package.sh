#!/bin/bash
# Fabrique « Mixtape-Mac.dmg » (app + économiseur, pour Mac Intel ET Apple Silicon).
# Utilisé par GitHub Actions ; marche aussi en local :  bash mac/package.sh
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${MIXTAPE_VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)}"
APP="Mixtape Mac.app"
SAVER="Mixtape.saver"
OUT="dist"
SDK="$(xcrun --sdk macosx --show-sdk-path)"

echo "🎧 Mixtape Mac $VERSION — compilation universelle"
rm -rf build "$OUT"
mkdir -p build/arm64 build/x86_64 "$OUT"
mkdir -p "build/$APP/Contents/MacOS" "build/$APP/Contents/Resources" "build/$SAVER/Contents/MacOS"

for ARCH in arm64 x86_64; do
  echo "  • App ($ARCH)…"
  swiftc -O -swift-version 5 -parse-as-library -target "$ARCH-apple-macos14.0" -sdk "$SDK" \
    -module-name MixtapeMac \
    Sources/Shared/*.swift Sources/App/*.swift \
    -o "build/$ARCH/MixtapeMac"
  echo "  • Économiseur ($ARCH)…"
  swiftc -O -swift-version 5 -parse-as-library -target "$ARCH-apple-macos14.0" -sdk "$SDK" \
    -module-name MixtapeSaver -emit-library \
    -Xlinker -install_name -Xlinker "@rpath/MixtapeSaver" \
    Sources/Shared/*.swift Sources/Saver/*.swift \
    -o "build/$ARCH/MixtapeSaver"
done

lipo -create build/arm64/MixtapeMac build/x86_64/MixtapeMac -output "build/$APP/Contents/MacOS/MixtapeMac"
lipo -create build/arm64/MixtapeSaver build/x86_64/MixtapeSaver -output "build/$SAVER/Contents/MacOS/MixtapeSaver"

cp Info.plist "build/$APP/Contents/Info.plist"
cp SaverInfo.plist "build/$SAVER/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "build/$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "build/$SAVER/Contents/Info.plist"
iconutil -c icns Icon/AppIcon.iconset -o "build/$APP/Contents/Resources/AppIcon.icns"
cp Demo/demo.jpg Demo/demo-mask.png "build/$APP/Contents/Resources/"

xattr -cr build
codesign --force --deep --sign - "build/$APP"
codesign --force --deep --sign - "build/$SAVER"

# Contenu du .dmg
STAGE="build/dmg"
mkdir -p "$STAGE"
cp -R "build/$APP" "$STAGE/"
cp -R "build/$SAVER" "$STAGE/Économiseur Mixtape.saver"
ln -s /Applications "$STAGE/Applications"
cp "dmg/LISEZ-MOI.txt" "$STAGE/LISEZ-MOI.txt"

hdiutil create -volname "Mixtape $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$OUT/Mixtape-Mac.dmg" >/dev/null
echo "✅ $OUT/Mixtape-Mac.dmg"
