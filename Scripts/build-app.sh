#!/bin/bash
# Compile Faucon Convert en version universelle (arm64 + x86_64) et la place dans build/app.
set -euo pipefail
cd "$(dirname "$0")/.."

DERIVED_DATA="build/DerivedData"
rm -rf build/app "$DERIVED_DATA"
mkdir -p build

xcodebuild \
  -project FauconConvert.xcodeproj \
  -scheme FauconConvert \
  -configuration Release \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO \
  build

APP_PATH=$(find "$DERIVED_DATA/Build/Products/Release" -maxdepth 1 -name "*.app" | head -n1)
if [ -z "$APP_PATH" ]; then
  echo "Application introuvable après la compilation" >&2
  exit 1
fi

mkdir -p build/app
cp -R "$APP_PATH" build/app/
APP_NAME=$(basename "$APP_PATH")

echo "Signature ad hoc de $APP_NAME"
codesign --force --options runtime --sign - "build/app/$APP_NAME"
codesign --verify --verbose "build/app/$APP_NAME"

echo "Application compilée : build/app/$APP_NAME"
