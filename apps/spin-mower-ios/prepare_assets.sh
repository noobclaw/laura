#!/usr/bin/env bash
# Called by .github/workflows/build-ios.yml before `flutter pub get`.
# The game is one self-contained file: apps/liberty-mower/index.html (built by apps/liberty-mower/build.py and committed).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="$HERE/../liberty-mower"
rm -rf "$HERE/assets/www" && mkdir -p "$HERE/assets/www"
cp "$GAME/index.html" "$HERE/assets/www/index.html"
grep -q "FONTS-BEGIN" "$HERE/assets/www/index.html"
grep -q "PORTRAIT-BEGIN" "$HERE/assets/www/index.html"
ls -la "$HERE/assets/www"
