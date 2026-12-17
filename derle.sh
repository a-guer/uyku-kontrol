#!/usr/bin/env bash
# Uygulamayı derler: yapi/Uyku Kontrol.app
set -euo pipefail

KOK="$(cd "$(dirname "$0")" && pwd)"
APP="$KOK/yapi/Uyku Kontrol.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$KOK/Info.plist" "$APP/Contents/"
# Çalışan macOS sürümünün SDK'sı; Komut Satırı Araçları'ndaki en yeni SDK derleyiciden yeni olabilir.
SDK_KOKU="$(xcrun --show-sdk-platform-path 2>/dev/null || true)/Developer/SDKs"
[[ -d "$SDK_KOKU" ]] || SDK_KOKU="$(dirname "$(xcrun --show-sdk-path)")"
SDK="$SDK_KOKU/MacOSX$(sw_vers -productVersion | cut -d. -f1).sdk"
[[ -d "$SDK" ]] || SDK="$(xcrun --show-sdk-path)"

# Evrensel ikili: Apple çipli Mac'ler ve Intel (macOS 26 Intel'i destekleyen son sürüm).
ALT_SINIR=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$KOK/Info.plist")
GECICI=$(mktemp -d "${TMPDIR:-/tmp}/uyku-kontrol-derle.XXXXXX")
trap 'rm -rf "$GECICI"' EXIT
for mimari in arm64 x86_64; do
    swiftc -O -swift-version 5 -parse-as-library -module-name UykuKontrol -sdk "$SDK" -target "$mimari-apple-macos$ALT_SINIR" \
        -o "$GECICI/$mimari" "$KOK"/Cekirdek/*.swift "$KOK"/Uygulama/*.swift
done
lipo -create -output "$APP/Contents/MacOS/UykuKontrol" "$GECICI/arm64" "$GECICI/x86_64"

# Simge (simge/uret.py üretir): macOS 26+ katmanlı cam simgeyi Assets.car'dan (CFBundleIconName),
# eski sistemler AppIcon.icns'i (CFBundleIconFile) okur; ikisini de actool yapar. Tam Xcode ister.
if ! xcrun actool "$KOK/simge/AppIcon.icon" --compile "$APP/Contents/Resources" \
        --app-icon AppIcon --include-all-app-icons --platform macosx --target-device mac \
        --minimum-deployment-target "$ALT_SINIR" --enable-on-demand-resources NO --development-region tr \
        --output-partial-info-plist "$GECICI/simge.plist" >"$GECICI/actool.txt" 2>&1; then
    cat "$GECICI/actool.txt" >&2
    echo "derle.sh: simge derlenemedi (actool)" >&2
    exit 1
fi
for dosya in Assets.car AppIcon.icns; do
    [[ -s "$APP/Contents/Resources/$dosya" ]] || { cat "$GECICI/actool.txt" >&2; echo "derle.sh: $dosya yok" >&2; exit 1; }
done

# Xcode'un her uygulamaya koyduğu derleme bilgileri; LaunchServices uygulamayı bunlarla tanır.
SDK_SURUMU=$(xcrun --sdk "$SDK" --show-sdk-version 2>/dev/null || sw_vers -productVersion)
PB=/usr/libexec/PlistBuddy
for anahtar in "DTPlatformName string macosx" "DTPlatformVersion string $SDK_SURUMU" \
               "DTSDKName string macosx$SDK_SURUMU" "BuildMachineOSBuild string $(sw_vers -buildVersion)"; do
    read -r ad tur deger <<<"$anahtar"
    "$PB" -c "Delete :$ad" "$APP/Contents/Info.plist" 2>/dev/null || true
    "$PB" -c "Add :$ad $tur $deger" "$APP/Contents/Info.plist"
done
codesign --force --sign - "$APP"
echo "$APP"
