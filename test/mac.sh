#!/usr/bin/env bash
# Derlenmiş uygulamayı gerçek macOS'ta dener: paket, güç iddiası, süre bitimi, kapak modunun
# okunması, tek kopya, 1.0'dan geçiş, yeniden başlatma. Sistem uyku ayarını ve ~/Applications'ı
# değiştirir: yalnızca CI'da çalıştırın.
set -uo pipefail
[[ -n "${CI:-}" ]] || { echo "yalnızca CI'da"; exit 2; }

KOK="$(cd "$(dirname "$0")/.." && pwd)"
P="$KOK/yapi/Uyku Kontrol.app"
B="$P/Contents/MacOS/UykuKontrol"
ID=local.uykukontrol
hata=0
iyi() { printf '  \033[32m✓\033[0m %s\n' "$1"; }
kotu() { printf '  \033[31m✗\033[0m %s\n' "$1"; hata=1; }
bak() { if [[ "$2" == "$3" ]]; then iyi "$1"; else kotu "$1 (beklenen: $3; çıkan: ${2:-boş})"; fi; }
bekle() { local s=$1; shift; for ((i = 0; i < s * 2; i++)); do "$@" && return 0; sleep 0.5; done; return 1; }
iddia() { pmset -g assertions | grep -q 'PreventUserIdleSystemSleep named: "Uyku Kontrol"'; }
iddia_yok() { ! iddia; }
kopya() { pgrep -x UykuKontrol | wc -l | tr -d ' '; }
kopya_yok() { [[ "$(kopya)" == 0 ]]; }
kapat() { pkill -x UykuKontrol; bekle 10 kopya_yok || pkill -9 -x UykuKontrol; }
plist() { plutil -extract "$1" raw -o - "$P/Contents/Info.plist"; }

echo "Paket"
bak "evrensel ikili" "$(lipo -archs "$B")" "x86_64 arm64"
bak "ikilide en düşük macOS" "$(vtool -show-build "$B" | awk '/minos/{print $2}' | sort -u | xargs)" "26.0"
bak "Info.plist en düşük macOS" "$(plist LSMinimumSystemVersion)" "26.0"
for d in Assets.car AppIcon.icns; do [[ -s "$P/Contents/Resources/$d" ]] && iyi "$d" || kotu "$d yok"; done
codesign --verify --strict "$P" 2>/dev/null && iyi "imza geçerli" || kotu "imza geçersiz"
if grep -rnE 'URLSession|NWConnection|import Network|WKWebView' "$KOK/Uygulama" "$KOK/Cekirdek"; then kotu "ağ kodu var"; else iyi "ağ kodu yok"; fi

echo "Kapak modu (pmset disablesleep, macOS $(sw_vers -productVersion))"
sudo pmset -a disablesleep 1
bak "açıkken okunur" "$("$B" --durum | awk '/^kapakModu/{print $2}')" true
sudo pmset -a disablesleep 0
bak "kapalıyken okunur" "$("$B" --durum | awk '/^kapakModu/{print $2}')" false
"$B" --durum | sed 's/^/  · /'

echo "Uyanık tutma"
defaults write $ID tanitildi -bool true
open -n "$P" --args --uyanik 120 && iyi "LaunchServices açtı" || kotu "LaunchServices açmadı"
bekle 15 iddia && iyi "güç iddiası açıldı" || kotu "güç iddiası yok"
open -n "$P"; sleep 3
bak "ikinci kopya kendini kapatır" "$(kopya)" 1
iddia && iyi "ilk kopyanın iddiası sürüyor" || kotu "iddia düştü"
kapat
bekle 5 iddia_yok && iyi "kapanınca iddia bırakılır" || kotu "iddia kaldı"

echo "Panel kapalıyken yük"
# 2.0.0'da kapanan panel görünmeden çizilmeyi sürdürüyordu (%12-16 işlemci).
sure() { ps -o time= -p "$1" | awk -F'[:.]' '{print ($1 * 60 + $2) * 100 + $3}'; }
open -n "$P" --args --uyanik 120 --panel; sleep 4
open -a Finder; sleep 3
p=$(pgrep -x UykuKontrol); once=$(sure "$p"); sleep 10; sonra=$(sure "$p")
yuk=$(( (sonra - once) / 10 ))
(( yuk < 3 )) && iyi "panel kapanınca işlemci boşta (%$yuk)" || kotu "panel kapalı ama işlemci %$yuk"
kapat

echo "Süre bitimi"
# 30 dakikalık oturumun bitmesine 12 sn kala sürdürülür.
defaults write $ID surecekOturum -dict dakika -int 30 baslangic -int $(($(date +%s) - 1788))
open -n "$P"
bekle 6 iddia && iyi "yarım kalan oturum sürdürüldü" || kotu "oturum sürdürülmedi"
bekle 15 iddia_yok && iyi "süre bitince iddia bırakıldı" || kotu "süre bitti ama iddia duruyor"
bak "uygulama açık kaldı" "$(kopya)" 1
kapat

echo "Yeniden başlatma (güncelleme düğmesi)"
open -n "$P" --args --uyanik 60 --yeniden-baslat
bekle 10 iddia || kotu "iddia yok"
ilk=$(pgrep -x UykuKontrol)
degisti() { local p; p=$(pgrep -x UykuKontrol); [[ -n "$p" && "$p" != "$ilk" ]]; }
bekle 20 degisti && iyi "yeni süreç açıldı ($ilk → $(pgrep -x UykuKontrol))" || kotu "yeniden açılmadı"
bekle 10 iddia && iyi "oturum yeni süreçte sürüyor" || kotu "oturum kayboldu"
kapat

echo "1.0'dan geçiş"
E1="$HOME/Applications/Uyku Kontrol.app"
mkdir -p "$HOME/Applications"; rm -rf "$E1"; cp -R "$P" "$E1"
plutil -replace CFBundleShortVersionString -string 1.0 "$E1/Contents/Info.plist"
codesign --force --sign - "$E1" 2>/dev/null
"$E1/Contents/MacOS/UykuKontrol" & eski=$!
sleep 3
kill -0 $eski 2>/dev/null && iyi "eski kopya çalışıyor" || kotu "eski kopya açılmadı"
open -n "$P"
eski_bitti() { ! kill -0 $eski 2>/dev/null; }
bekle 15 eski_bitti && iyi "yeni sürüm eskisini kapattı" || kotu "eski hâlâ çalışıyor"
bak "yalnız yeni kopya" "$(kopya)" 1
sleep 1; mkdir -p "$KOK/yapi/kareler"; screencapture -x "$KOK/yapi/kareler/gecis-sorusu.png"
kapat; rm -rf "$E1"

defaults delete $ID >/dev/null 2>&1
echo
if ((hata)); then echo "BAŞARISIZ"; exit 1; else echo "Hepsi geçti."; fi
