#!/bin/bash
# Compile et lance les tests automatiques (macOS + Xcode). Utilisé par GitHub Actions.
set -euo pipefail
cd "$(dirname "$0")"
SDK=$(xcrun --show-sdk-path)
mkdir -p build
swiftc -Onone -swift-version 5 -parse-as-library -D MIXTAPE_TESTS -sdk "$SDK" \
  -target "$(uname -m)-apple-macos14.0" \
  Sources/Shared/*.swift Sources/App/*.swift Tests/*.swift -o build/MixtapeTests
./build/MixtapeTests
