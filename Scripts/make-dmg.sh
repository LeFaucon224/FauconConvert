#!/bin/bash
# Crée build/FauconConvert-<version>.dmg à partir de l'application compilée dans build/app.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-1.0}"
APP_PATH=$(find build/app -maxdepth 1 -name "*.app" | head -n1)
if [ -z "$APP_PATH" ]; then
  echo "Aucune application trouvée dans build/app. Lancer d'abord Scripts/build-app.sh" >&2
  exit 1
fi

DMG_NAME="FauconConvert-${VERSION}.dmg"
STAGING="build/dmg-staging"

rm -rf "$STAGING" "build/$DMG_NAME"
mkdir -p "$STAGING"
cp -R "$APP_PATH" "$STAGING/"
ln -s /Applications "$STAGING/Applications"
cp "$(dirname "$0")/../Distribution/Lisez-moi.txt" "$STAGING/Lisez-moi.txt"

hdiutil create -volname "FauconConvert" -srcfolder "$STAGING" -ov -format UDZO "build/$DMG_NAME"

echo "Image disque créée : build/$DMG_NAME"
