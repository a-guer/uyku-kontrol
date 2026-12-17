#!/usr/bin/env bash
# Keceli Mağaza'nın cask'ıyla aynı biçimde kur → aç → çalışırken yükselt → kaldır. Yalnızca CI'da.
# Kullanım: test/cask-deneme.sh yapi/Uyku-Kontrol-2.0.0.dmg
set -uo pipefail
[[ -n "${CI:-}" ]] || { echo "yalnızca CI'da"; exit 2; }
DMG="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
APP="/Applications/Uyku Kontrol.app"
TAP=deneme/yerel
GECICI=$(mktemp -d "${TMPDIR:-/tmp}/uyku-kontrol-cask.XXXXXX")
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_ENV_HINTS=1
hata=0
iyi() { printf '  \033[32m✓\033[0m %s\n' "$1"; }
kotu() { printf '  \033[31m✗\033[0m %s\n' "$1"; hata=1; }
dene() { local ad=$1; shift; if "$@"; then iyi "$ad"; else kotu "$ad"; fi; }
cask_yaz() { cat <<CASK
cask "uyku-kontrol" do
  version "$2"
  sha256 "$(shasum -a 256 "$1" | cut -d' ' -f1)"
  url "file://$1"
  name "Uyku Kontrol"
  desc "Mac'i süreli ya da süresiz uyanık tutar"
  homepage "http://example.invalid/"
  depends_on macos: :tahoe
  app "Uyku Kontrol.app"
  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/Uyku Kontrol.app"],
        writable_paths: ["Uyku Kontrol.app"],
        writable_base:  :appdir
  end
  zap trash: "~/Library/Preferences/local.uykukontrol.plist"
end
CASK
}
brew tap-new --no-git "$TAP" >/dev/null 2>&1 || true
D=$(brew --repository "$TAP")/Casks; mkdir -p "$D"
brew trust "$TAP" >/dev/null 2>&1 || true

cask_yaz "$DMG" 2.0.0 >"$D/uyku-kontrol.rb"
dene "brew install" brew install --cask "$TAP/uyku-kontrol"
xattr -p com.apple.quarantine "$APP" >/dev/null 2>&1 && kotu "karantina duruyor" || iyi "karantina yok"
defaults write local.uykukontrol tanitildi -bool true
dene "açılır" open "$APP" --args --uyanik 0
sleep 4
dene "çalışıyor" pgrep -xq UykuKontrol

mkdir -p "$GECICI/v/Uyku Kontrol"; cp -R "$APP" "$GECICI/v/Uyku Kontrol/"
plutil -replace CFBundleShortVersionString -string 2.0.1 "$GECICI/v/Uyku Kontrol/Uyku Kontrol.app/Contents/Info.plist"
codesign --force --sign - "$GECICI/v/Uyku Kontrol/Uyku Kontrol.app" 2>/dev/null
hdiutil create -quiet -volname "Uyku Kontrol" -srcfolder "$GECICI/v/Uyku Kontrol" -fs HFS+ -format UDZO "$GECICI/Uyku-Kontrol-2.0.1.dmg"
cask_yaz "$GECICI/Uyku-Kontrol-2.0.1.dmg" 2.0.1 >"$D/uyku-kontrol.rb"
dene "çalışırken brew upgrade" brew upgrade --cask "$TAP/uyku-kontrol"
dene "eski süreç uyanık tutmayı sürdürüyor" pgrep -xq UykuKontrol
[[ "$(plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist")" == 2.0.1 ]] && iyi "diskte 2.0.1" || kotu "diskteki sürüm yanlış"
open "$APP"; sleep 3 # panel açılır: "2.0.1 kuruldu · Yeniden başlat" şeridi
screencapture -x "$(dirname "$DMG")/kareler/guncelleme-seridi.png"
pkill -x UykuKontrol; sleep 2
dene "brew uninstall --zap" brew uninstall --cask --zap "$TAP/uyku-kontrol"
[[ -d "$APP" ]] && kotu "uygulama duruyor" || iyi "uygulama silindi"
rm -rf "$GECICI"
if ((hata)); then echo "BAŞARISIZ"; exit 1; else echo "Hepsi geçti."; fi
