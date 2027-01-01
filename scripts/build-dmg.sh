#!/usr/bin/env bash
# Packs the app that build-app.sh made into dist/Oppy.dmg, next to a shortcut to Applications.
set -euo pipefail

DIST="$(cd "$(dirname "$0")/.." && pwd)/dist"
[[ -d "$DIST/Oppy.app" ]] || { echo "Build the app first: make full"; exit 1; }

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$DIST/Oppy.app" "$STAGE/Oppy.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname Oppy -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DIST/Oppy.dmg" >/dev/null
echo "Built $DIST/Oppy.dmg"
