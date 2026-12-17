#!/usr/bin/env bash
# Mağaza (Homebrew cask) için disk görüntüsü: yapi/Uyku-Kontrol-<sürüm>.dmg,
# içinde Uyku Kontrol.app ve Applications kısayolu.
set -euo pipefail

KOK="$(cd "$(dirname "$0")" && pwd)"
SURUM=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$KOK/Info.plist")
DMG="$KOK/yapi/Uyku-Kontrol-$SURUM.dmg"

[[ -n "${DERLEME_YOK:-}" ]] || "$KOK/derle.sh" >/dev/null
GECICI=$(mktemp -d "${TMPDIR:-/tmp}/uyku-kontrol-dmg.XXXXXX")
trap 'rm -rf "$GECICI"' EXIT
mkdir "$GECICI/Uyku Kontrol"
cp -R "$KOK/yapi/Uyku Kontrol.app" "$GECICI/Uyku Kontrol/"
ln -s /Applications "$GECICI/Uyku Kontrol/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "Uyku Kontrol" -srcfolder "$GECICI/Uyku Kontrol" -fs HFS+ -format UDZO "$DMG"
echo "$DMG"
