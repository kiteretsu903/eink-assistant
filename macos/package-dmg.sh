#!/bin/bash
# Build a single-icon double-click release disk image with create-dmg.
# https://github.com/create-dmg/create-dmg (MIT)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

APP="E-Ink Assistant.app"
BACKGROUND="Resources/dmg-background.tiff"

if [ ! -d "$APP" ]; then
  echo "Missing $APP; run ./build.sh first." >&2
  exit 1
fi

CREATE_DMG_TOOL="${CREATE_DMG:-$(command -v create-dmg || true)}"
if [ -z "$CREATE_DMG_TOOL" ] || [ ! -x "$CREATE_DMG_TOOL" ]; then
  echo "create-dmg is required." >&2
  echo "Install it with 'brew install create-dmg', or set CREATE_DMG to its path." >&2
  exit 1
fi

VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
OUTPUT="E-Ink-Assistant-v${VERSION}.dmg"
WORK="$(mktemp -d /private/tmp/eink-assistant-dmg.XXXXXX)"
STAGE="$WORK/stage"

cleanup() {
  if [[ "$WORK" == /private/tmp/eink-assistant-dmg.* ]]; then
    rm -rf "$WORK"
  fi
}
trap cleanup EXIT

mkdir -p "$STAGE"
ditto "$APP" "$STAGE/$APP"

"$CREATE_DMG_TOOL" \
  --overwrite \
  --volname "E-Ink Assistant" \
  --volicon Resources/AppIcon.icns \
  --background "$BACKGROUND" \
  --window-pos 120 120 \
  --window-size 640 373 \
  --text-size 12 \
  --icon-size 96 \
  --icon "E-Ink Assistant.app" 320 150 \
  --hide-extension "E-Ink Assistant.app" \
  --no-internet-enable \
  --applescript-sleep-duration 10 \
  "$OUTPUT" "$STAGE"

if [[ -n "${EINK_SIGNING_IDENTITY:-}" ]]; then
  codesign --force --timestamp --sign "$EINK_SIGNING_IDENTITY" "$OUTPUT"
  codesign --verify --strict "$OUTPUT"
fi
hdiutil verify "$OUTPUT"
echo "Wrote $OUTPUT"
