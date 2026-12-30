// Uyku Kontrol — Mac'i süreli ya da süresiz uyanık tutan menü çubuğu uygulaması.
//
// Seçenekler (sınama için):
//   --panel               açılışta paneli açar
//   --durum               okunan sistem durumunu yazar ve çıkar
//   --uyanik <dakika>     açılışta uyanık tutmayı başlatır (0 = süresiz)
//   --yeniden-baslat      3 sn sonra paneldeki "Yeniden başlat" düğmesinin yaptığını yapar
//   --kareler <klasör>    panelin bütün durumlarını açık ve koyu görünümde PNG olarak çeker ve çıkar
import AppKit
import SwiftUI

@main
enum Giris {
    @MainActor static func main() {
        let arg = CommandLine.arguments
        if arg.contains("--durum") {
            print("surum \(Denetleyici.surum)")
            print("kapakModu \(Sistem.kapakModu())")
            print("kapakKapali \(Sistem.kapakKapali())")
            print("kabloTakili \(Sistem.kabloTakili())")
            return
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if let i = arg.firstIndex(of: "--kareler"), arg.indices.contains(i + 1) {
            let klasor = URL(fileURLWithPath: arg[i + 1])
            Task { await Kareler.cek(klasor) }
            app.run()
            return
        }
        let temsilci = Temsilci()
        app.delegate = temsilci
        withExtendedLifetime(temsilci) { app.run() }
    }
}

@MainActor
final class Temsilci: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let d = Denetleyici()
    private let pencere = NSPopover()
    private var oge: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard tekKopya() else { return }
        oge = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        oge.button?.target = self
        oge.button?.action = #selector(paneliDegistir)
        pencere.behavior = .transient
        pencere.delegate = self

        d.degisti = { [weak self] in self?.simgeyiGuncelle() }
        simgeyiGuncelle()
        d.basla()

        let arg = CommandLine.arguments
        if let i = arg.firstIndex(of: "--uyanik"), arg.indices.contains(i + 1),
           let dakika = Int(arg[i + 1]), let sure = Sure(rawValue: dakika) {
            d.uyanikTut(sure)
        }
        if arg.contains("--yeniden-baslat") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.d.yenidenBaslat() }
        }
        eskiSurumuTemizle()
        // Uygulamanın penceresi yok: ilk açılışta nerede olduğunu göstersin.
        let ilk = !UserDefaults.standard.bool(forKey: "tanitildi")
        if ilk || arg.contains("--panel") {
            UserDefaults.standard.set(true, forKey: "tanitildi")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { self.paneliAc() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) { d.kapaniyor() }

    /// Finder'dan, Spotlight'tan ya da Bakkal'dan yeniden açılınca.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        paneliAc()
        return false
    }

    // MARK: Simge ve panel

    private func simgeyiGuncelle() {
        guard let dugme = oge?.button else { return }
        let ad = d.alarmCaliyor ? "bell.and.waves.left.and.right.fill" : d.durum.simge
        let simge = NSImage(systemSymbolName: ad, accessibilityDescription: "Uyku Kontrol")
        simge?.isTemplate = true
        dugme.image = simge
        dugme.toolTip = "Uyku Kontrol: \(d.durum.baslik)"
        dugme.setAccessibilityValue(d.durum.baslik)
    }

    @objc private func paneliDegistir() {
        if pencere.isShown { pencere.performClose(nil) } else { paneliAc() }
    }

    private func paneliAc() {
        guard !pencere.isShown, let dugme = oge?.button else { return }
        NSApp.activate()
        let icerik = NSHostingController(rootView: Panel(d: d, cik: { [weak self] in self?.cikisiSor() }))
        icerik.sizingOptions = .preferredContentSize
        pencere.contentViewController = icerik
        pencere.show(relativeTo: dugme.bounds, of: dugme, preferredEdge: .minY)
        pencere.contentViewController?.view.window?.makeKey()
        Task { await d.tazele() }
    }

    /// NSPopover kapanınca içeriğini bırakmaz; SwiftUI görünmeyen dumanı ve yıldızları çizmeyi
    /// sürdürür (sürekli ~%12 işlemci). İçerik burada bırakılır, her açılışta yeniden kurulur.
    func popoverDidClose(_ notification: Notification) {
        pencere.contentViewController = nil
    }

    // MARK: Çıkış

    private func cikisiSor() {
        Task {
            guard await Sistem.arkada({ Sistem.kapakModu() }) else { return NSApp.terminate(nil) }
            let soru = NSAlert()
            soru.messageText = "Kapak modu hâlâ açık"
            soru.informativeText = "Açık kalırsa Mac, kapağı kapalıyken de hiç uyumaz. Çıkmadan önce kapatılsın mı?"
            soru.addButton(withTitle: "Kapat ve çık")
            soru.addButton(withTitle: "Açık bırak ve çık")
            soru.addButton(withTitle: "Vazgeç")
            NSApp.activate()
            switch soru.runModal() {
            case .alertFirstButtonReturn:
                if await Sistem.arkada({ Sistem.kapakModunuYaz(false) }) { NSApp.terminate(nil) }
            case .alertSecondButtonReturn:
                NSApp.terminate(nil)
            default:
                break
            }
        }
    }

    // MARK: Kopyalar ve 1.0'dan geçiş

    /// Çalışan başka kopya daha eskiyse onu kapatır; aynı ya da yeniyse bu kopya çıkar.
    private func tekKopya() -> Bool {
        let ben = NSRunningApplication.current
        for oteki in NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        where oteki != ben {
            let surum = oteki.bundleURL.flatMap { Denetleyici.surum(paket: $0) } ?? "0"
            if Surum(surum) < Surum(Denetleyici.surum) {
                oteki.terminate() // kapak modu ayarı olduğu gibi kalır
            } else {
                NSApp.terminate(nil)
                return false
            }
        }
        return true
    }

    /// 1.0 kurulum betiği ~/Applications'a koyuyordu; mağazadan gelen /Applications'ta.
    private func eskiSurumuTemizle() {
        let eski = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications/Uyku Kontrol.app")
        guard eski.standardizedFileURL != Bundle.main.bundleURL.standardizedFileURL,
              let surum = Denetleyici.surum(paket: eski), Surum(surum) < Surum(Denetleyici.surum),
              !UserDefaults.standard.bool(forKey: "eskiSurumKalsin") else { return }
        let soru = NSAlert()
        soru.messageText = "Eski sürüm hâlâ duruyor"
        soru.informativeText = "Uyku Kontrol \(surum), kullanıcı klasöründeki Applications içinde. Çöp Sepeti'ne taşınsın mı?"
        soru.addButton(withTitle: "Çöpe taşı")
        soru.addButton(withTitle: "Kalsın")
        NSApp.activate()
        guard soru.runModal() == .alertFirstButtonReturn else {
            UserDefaults.standard.set(true, forKey: "eskiSurumKalsin")
            return
        }
        NSWorkspace.shared.recycle([eski]) { [weak self] _, hata in
            let metin = hata?.localizedDescription
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let metin { self?.d.hata = "Eski sürüm taşınamadı: \(metin)" }
                    self?.d.giristeBaslatmayiTasi()
                }
            }
        }
    }
}
