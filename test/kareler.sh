#!/usr/bin/env bash
# Panelin bütün durumları (pencere kareleri) ve menü çubuğunda açık panel (tam ekran, açık/koyu).
set -uo pipefail
[[ -n "${CI:-}" ]] || { echo "yalnızca CI'da"; exit 2; }
KOK="$(cd "$(dirname "$0")/.." && pwd)"
P="$KOK/yapi/Uyku Kontrol.app"
HEDEF="$KOK/yapi/kareler"
mkdir -p "$HEDEF"
"$P/Contents/MacOS/UykuKontrol" --kareler "$HEDEF" || { echo "kareler eksik"; exit 1; }
for kip in acik koyu; do
    [[ $kip == koyu ]] && osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
    open -n "$P" --args --panel --uyanik 120
    sleep 4
    screencapture -x "$HEDEF/ekran-$kip.png"
    pkill -x UykuKontrol; sleep 1
done
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to false'
swift "$KOK/test/simge-kareleri.swift" "$P" "$HEDEF"
ls "$HEDEF"
