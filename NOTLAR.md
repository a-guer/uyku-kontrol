# Uyku Kontrol

macOS menü çubuğu uygulaması. Mac'i süreli ya da süresiz uyanık tutar. İstenirse kapak kapalıyken de uyumasını engeller.
Amaç: Claude Code ve uzun işler (derleme, indirme) ekran kapandığında ya da kapak kapandığında yarıda kalmasın.

2.0.0 (2026-12-17): macOS 27 Golden Gate için yenilendi (en düşük macOS 26). Sürüm geçmişi: `docs/surum-notlari.md`.

## Dosyalar

| Yer | Ne |
|---|---|
| `Cekirdek/` | Saf kurallar: süre, oturum, kablo alarmı, kapak ekranı, biçimler. `swift test` Linux'ta da koşar |
| `Uygulama/Sistem.swift` | macOS çağrıları: güç iddiası, pmset, IOKit, ses |
| `Uygulama/Denetleyici.swift` | Uygulamanın durumu ve eylemleri |
| `Uygulama/Panel.swift` | Menü çubuğundan açılan panel (SwiftUI) |
| `Uygulama/Uygulama.swift` | Giriş, menü çubuğu simgesi, 1.0'dan geçiş, sınama seçenekleri |
| `simge/uret.py` | Simge (`AppIcon.icon`) |
| `derle.sh`, `dmg.sh` | `yapi/Uyku Kontrol.app`, `yapi/Uyku-Kontrol-<sürüm>.dmg` |
| `test/` | Gerçek macOS denemeleri; yalnız CI'da (`.github/workflows/mac.yml`, macOS 27) |

## Yeni sürüm

1. `Info.plist` sürümü ve `docs/surum-notlari.md`.
2. `git tag vX.Y.Z` ve itme → CI derler, dener, dmg'yi GitHub sürümüne koyar.
3. Keceli Mağaza: `betikler/yayinla.sh uyku-kontrol <dmg>`.

## Panel

- **Durum:** normal / uyanık (kalan süre halkası, bitiş saati) / hiç uyumuyor (kapak modu).
- **Uyanık tut:** 30 dk, 1, 2, 4, 8 saat, süresiz (1–6 tuşları; ⌘. durdurur).
- **Kapak kapalıyken de çalış:** `pmset -a disablesleep 1`, yönetici şifresi sorar. Yalnız şarja bağlıyken açılır.
- **Kablo çıkınca sesli uyar** (varsayılan açık): kapak modu açıkken kablo çıkarsa, geri takılana ya da kapak modu
  kapanana kadar 1,5 sn'de bir "Ping". Hoparlör simgesi sesi dener.
- **Girişte başlat**, **Çıkış** (kapak modu açıksa önce kapatmayı önerir).
- Bakkal yeni sürümü kurunca "Yeniden başlat" şeridi çıkar; süren oturum yeni sürümde devam eder.

## Nasıl çalışıyor

- **Uyanık tutma:** `IOPMAssertionCreateWithName` ile `PreventUserIdleSystemSleep` çağrılır (`caffeinate -i` ile aynı).
  Ekran kendi süresinde kapanır, Mac uyumaz. Uygulama kapanır ya da çökerse macOS iddiayı kendiliğinden bırakır, yani
  kalıcı bir ayar bırakmaz. ("Ekran da açık kalsın" seçeneği 2026-11-06'da kullanıcı isteğiyle kaldırıldı.)
- **Kapak modu:** Harici ekran yoksa macOS kapak kapanınca güç iddialarını yok sayıp uyur. Bunu yalnızca
  `pmset disablesleep 1` engeller. Bu sistem genelinde **kalıcı** bir ayardır (yeniden başlatmada da kalır). Bu yüzden
  `osascript ... with administrator privileges` ile şifre sorularak açılıp kapatılır. Durum her menü açılışında
  `pmset -g` içindeki `SleepDisabled` satırından okunur.
- **Kablo uyarısı:** `IOPSNotificationCreateRunLoopSource` ile güç kaynağı değişimleri dinlenir.
  `IOPSGetProvidingPowerSourceType` "AC Power"dan pile geçtiği anda, kapak modu açıksa `NSSound("Ping")` çalar.
  Ayar `UserDefaults` içinde (`kabloCikincaUyar`).
- **Tam şarjda yanlış alarm düzeltmesi (2026-11-06):** İlk sürüm `IOPSGetProvidingPowerSourceType` ile "güç nereden
  geliyor"a bakıyordu. Şarj sınırına ulaşınca (ya da pil sınıra inerken) Mac kablo takılıyken de "Battery Power"
  gösterebildiği için tam şarjda alarm çalıyordu. Artık kablonun fiziksel olarak takılı olup olmadığına bakılıyor:
  `IOPSCopyExternalPowerAdapterDetails()` (adaptör var mı), yedek olarak AppleSmartBattery `ExternalConnected`.
  Ayrıca kablo çıkışı 3 sn sonra yeniden doğrulanıyor, anlık geçişler alarm başlatmıyor.
  Elle kontrol: `pmset -g batt` ve `ioreg -rn AppleSmartBattery | grep -E '"ExternalConnected"|"IsCharging"'`
- **Ses seviyesinden bağımsız:** Alarm başlarken mevcut ses ayarı (`get volume settings`) kaydedilir, her çalışta
  `osascript` ile sessiz mod kapatılıp ses %60 (`Denetleyici.alarmSeviyesi`) seviyesine çekilir.
  Alarm bitince (kapak modu kapanınca ya da uygulamadan çıkınca) eski seviye ve sessiz durumu geri yüklenir.
  "Uyarı sesini dene" de alarm seviyesinde çalar. Kulaklık/Bluetooth hoparlör bağlıysa ses oradan çıkar.
- **Hareket sensörü (düşünüldü, yapılmadı):** M2+ MacBook Pro'larda belgelenmemiş bir ivmeölçer var
  (`AppleSPUHIDDevice`, bkz. github.com/olvvier/apple-silicon-accelerometer). Okumak root istiyor, kapak kapalıyken
  çalışıp çalışmadığı belli değil ve macOS güncellemesiyle bozulabilir. Bu yüzden kablo uyarısı seçildi.

- **Kapak kapanınca ekranı kapatma (önemli):** 2026-11-05 testinde `disablesleep 1` açıkken kapak kapatıldı
  (`AppleClamshellState = Yes`, 23:49:45). Ama `pmset -g log` içindeki "Display is turned off" ancak 23:51:38'de geldi,
  yani **ekran kapak kapalıyken yaklaşık 2 dakika açık kaldı**. Muhtemelen boşta ekran kapanma süresi dolunca kapandı.
  Normal uyku modunda ise kapak kapanınca ekran hemen kapanıyor (08:58:20 off, 08:58:25 Clamshell Sleep).
  Ekranı açık tutan bir uygulama (FreeTube "Video Wake Lock" gibi) çalışıyorsa ekran hiç kapanmayabilir.
  Çözüm: uygulama 2 sn'de bir IOPMrootDomain `AppleClamshellState` değerine bakar. Kapak modu açıkken kapak kapanırsa
  `pmset displaysleepnow` çalıştırır, kapak kapalı kaldıkça 15 sn'de bir tekrarlar. Elle karşılığı: kapağı kapatmadan
  önce `pmset displaysleepnow`.
  **Çözüm testi (2026-11-05, geçti):** Uygulama açık, kapak modu açık. Test 23:56:19'da başladı, ekran 23:56:27'de
  kapandı (kapak kapanır kapanmaz), kapak açılana kadar (23:59:03) kapalı kaldı. `AppleClamshellState = Yes` (23:56:49).
  Test komutu (30 sn içinde kapağı kapat, 1 dk bekle, aç):
  `(sleep 30; date; ioreg -r -k AppleClamshellState -d 1 | grep -E '"AppleClamshellState"'; pmset -g log | grep -i "display is turned" | tail -3) > ~/kapak-test.txt 2>&1 &`
  ardından `pmset -g log | grep -iE "display is turned|clamshell" | tail -8`

## Bilinen sınırlar / dikkat

- Kapak modu açıkken Mac **hiç** uyumaz. Çantaya koymadan önce mutlaka kapat, yoksa çok ısınır.
- Süreli seçim kapak moduyla birlikteyse süre bitince kapak modunu kapatmak için şifre penceresi açılır. Başında kimse
  yoksa pencere bekler ve kapak modu açık kalır.
- Uygulama silinirse ya da zorla kapatılırsa kapak modu açık kalabilir. Elle kapatmak için:
  `sudo pmset -a disablesleep 0`
- Uygulama ad-hoc imzalı (`codesign -s -`); mağazadaki cask karantina işaretini kaldırır.
- Lisans eklenmedi. Diğer projeler gibi GPL-3.0 istenirse `LICENSE` eklenecek.

## Kaldırma

1. Menüden **Girişte başlat**'ı kapat, sonra **Çıkış** (kapak modunu kapat).
2. `brew uninstall --cask uyku-kontrol` (ya da Bakkal'dan kaldır).
3. Gerekirse `sudo pmset -a disablesleep 0`

## Sohbetten arka plan notları

- Mevcut Mac ayarı: Pil → Seçenekler → "Prevent automatic sleeping on power adapter when the display is off"
  **açık**. Prizde ve kapak açıkken ekran kapansa da Mac uyumaz, Claude Code ve diğer işler sürer.
- Ekran kapanma süresi: Sistem Ayarları → Kilit Ekranı → "Turn display off on battery / power adapter when inactive".
- Pilde ya da kapak kapalıyken (harici ekran yoksa) Mac uyur ve işler durur.
- `caffeinate -i claude`: Claude Code çalıştığı sürece uyanık tutar, ama harici ekran yoksa kapak kapanınca uyumayı
  engellemez.
- Kapak kapalı çalışmak genelde sorun değil (Apple clamshell modunu destekler). Sert, düz yüzeye koy; çanta yok.
  Isı ekrana zarar vermez, uzun süreli yüksek ısı daha çok pili yıpratır. Ekran için asıl risk klavyedeki kırıntı ve
  kapağın üstüne konan ağırlık (kaplamada iz/çizik).
- Cowork (bulut) oturumları Mac uyurken de sürer. Yalnızca Mac'e erişim (dosyalar, uygulama içi tarayıcı) Mac uyanınca
  geri gelir.
- Alternatif hazır uygulama: Amphetamine (App Store, ücretsiz; kapak modu için "Amphetamine Enhancer" gerekir).

## Olası sonraki adımlar

- Pil belli bir seviyenin altına inince (ör. %20) uyanık tutmayı otomatik bırakma
- Kapak modunu şifresiz açıp kapatmak için yalnız `pmset disablesleep` izni veren bir sudoers kuralı (isteğe bağlı)
