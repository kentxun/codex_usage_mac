#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

SCHEME="CodexUsageWidget"
DERIVED_DATA_PATH="$PROJECT_ROOT/build"
APP_PATH="$DERIVED_DATA_PATH/Build/Products/Release/${SCHEME}.app"
ZIP_PATH="$PROJECT_ROOT/${SCHEME}.zip"

echo "Building ${SCHEME} (Release)..."
xcodebuild -scheme "$SCHEME" -configuration Release -derivedDataPath "$DERIVED_DATA_PATH" clean build

if [[ ! -d "$APP_PATH" ]]; then
  echo "Build succeeded but app not found at: $APP_PATH"
  exit 1
fi

echo "Packaging ${SCHEME}.zip..."
rm -f "$ZIP_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ZIP_PATH"

echo "Done."
echo "App: $APP_PATH"
echo "Zip: $ZIP_PATH"
