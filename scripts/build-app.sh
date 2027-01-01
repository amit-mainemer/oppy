#!/usr/bin/env bash
# Usage: scripts/build-app.sh [lite|full]
set -euo pipefail

VARIANT="${1:-lite}"
VERSION="${VERSION:-0.1.0}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/Oppy.app"
# Local builds keep the first id, so permissions already granted on a developer's Mac survive.
BUNDLE_ID="${BUNDLE_ID:-io.github.walle.WallE}"
ARCH_FLAGS="${ARCH_FLAGS:---arch arm64}"

cd "$ROOT"
swift build -c release $ARCH_FLAGS
BIN="$(swift build -c release $ARCH_FLAGS --show-bin-path)/Oppy"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Oppy"
sed -e "s/__VERSION__/$VERSION/g" -e "s/__BUNDLE_ID__/$BUNDLE_ID/" Resources/Info.plist > "$APP/Contents/Info.plist"

ICONSET="$DIST/AppIcon.iconset"
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
"$BIN" --export-icon "$DIST/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$DIST/icon.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$DIST/icon.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET" "$DIST/icon.png"

if [[ "$VARIANT" == "full" ]]; then
  "$ROOT/scripts/build-whisper.sh"
  mkdir -p "$APP/Contents/Resources/bin" "$APP/Contents/Resources/models"
  cp "$ROOT/vendor/bin/whisper-server" "$APP/Contents/Resources/bin/"
  cp "$ROOT"/vendor/models/*.bin "$APP/Contents/Resources/models/"
fi

# A stable identity keeps macOS permissions across rebuilds; "-" is ad-hoc.
codesign --force --deep --sign "${SIGN_ID:--}" "$APP"
ZIP="$DIST/Oppy-$VARIANT.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "Built $APP ($VARIANT) → $ZIP"
