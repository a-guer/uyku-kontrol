// Panelin bütün durumlarının ekran kareleri (CI'da gözle denetim için; --kareler).
import AppKit
import SwiftUI

@MainActor
enum Kareler {
    static func cek(_ klasor: URL) async {
        try? FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let once = Date().addingTimeInterval(-40 * 60)
        let durumlar: [(String, Denetleyici)] = [
            ("1-normal", Denetleyici(ornek: nil)),
            ("2-uyanik", Denetleyici(ornek: Oturum(sure: .saat2, baslangic: once))),
            ("3-suresiz", Denetleyici(ornek: Oturum(sure: .suresiz, baslangic: once))),
            ("4-pilde", Denetleyici(ornek: nil, kabloTakili: false)),
            ("5-kapak", Denetleyici(ornek: Oturum(sure: .saat4, baslangic: once), kapakModu: true)),
            ("6-alarm", Denetleyici(ornek: nil, kapakModu: true, kabloTakili: false, alarm: true)),
            ("7-serit", Denetleyici(ornek: nil, yeniSurum: "2.1.0", hata: "Kapak modunu açmak için önce şarj kablosunu tak.")),
        ]
        var eksik = 0
        for (gorunum, ek) in [(NSAppearance.Name.aqua, "acik"), (.darkAqua, "koyu")] {
            for (ad, d) in durumlar {
                let pencere = NSWindow(contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
                pencere.titlebarAppearsTransparent = true
                pencere.titleVisibility = .hidden
                pencere.isReleasedWhenClosed = false
                pencere.appearance = NSAppearance(named: gorunum)
                let gorunus = NSHostingView(rootView: Panel(d: d).ignoresSafeArea())
                pencere.contentView = gorunus
                pencere.setContentSize(gorunus.fittingSize)
                pencere.center()
                pencere.orderFrontRegardless()
                try? await Task.sleep(for: .milliseconds(900))
                let dosya = klasor.appending(path: "\(ad)-\(ek).png")
                let no = pencere.windowNumber
                _ = await Sistem.arkada { Sistem.komut("/usr/sbin/screencapture", ["-x", "-o", "-l", "\(no)", dosya.path]) }
                let var_ = FileManager.default.fileExists(atPath: dosya.path)
                if !var_ { eksik += 1 }
                print("\(var_ ? "kare" : "EKSIK") \(dosya.lastPathComponent) \(Int(gorunus.fittingSize.width))x\(Int(gorunus.fittingSize.height))")
                pencere.close()
            }
        }
        exit(eksik == 0 ? 0 : 1)
    }
}
