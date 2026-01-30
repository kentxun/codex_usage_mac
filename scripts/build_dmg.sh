#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

SCHEME="CodexUsageWidget"
APP_NAME="${SCHEME}.app"
DMG_NAME="${SCHEME}.dmg"
BUILD_SCRIPT="$PROJECT_ROOT/scripts/build_release.sh"
APP_PATH="$PROJECT_ROOT/build/Build/Products/Release/${APP_NAME}"

if [[ ! -x "$BUILD_SCRIPT" ]]; then
  echo "Build script not found or not executable: $BUILD_SCRIPT"
  exit 1
fi

echo "Building ${SCHEME} (Release)..."
"$BUILD_SCRIPT"

if [[ ! -d "$APP_PATH" ]]; then
  echo "App not found at: $APP_PATH"
  exit 1
fi

TMP_DIR="$(mktemp -d /tmp/codexusage_dmg.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

STAGING_DIR="$TMP_DIR/staging"
mkdir -p "$STAGING_DIR"

echo "Staging app..."
cp -R "$APP_PATH" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"

echo "Creating DMG..."
rm -f "$DMG_NAME"
hdiutil create -volname "Codex Usage" -srcfolder "$STAGING_DIR" -ov -format UDZO "$DMG_NAME" >/dev/null

echo "Done."
echo "DMG: $PROJECT_ROOT/$DMG_NAME"
