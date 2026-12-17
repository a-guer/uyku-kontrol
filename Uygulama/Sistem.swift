// macOS ile konuşan her şey: güç iddiası, pmset, kapak, kablo, ses. Karar vermez; kararlar Cekirdek/'te.
import AppKit
import IOKit
import IOKit.ps
import IOKit.pwr_mgt

enum Sistem {
    /// Bekleten komutlar ana iş parçacığını tutmasın.
    private static let isKuyrugu = DispatchQueue(label: "local.uykukontrol.is", attributes: .concurrent)
    /// Ses işlemleri tek sıralı kuyrukta: son "sesi aç" ile "eski sese dön" karışmasın.
    static let sesKuyrugu = DispatchQueue(label: "local.uykukontrol.ses")

    static func arkada<T: Sendable>(_ isle: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { devam in
            isKuyrugu.async { devam.resume(returning: isle()) }
        }
    }

    /// Komutu çalıştırır; çıktıyı döndürür, komut başarısızsa nil.
    @discardableResult
    static func komut(_ yol: String, _ arg: [String]) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: yol)
        p.arguments = arg
        let boru = Pipe()
        p.standardOutput = boru
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let veri = boru.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(decoding: veri, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Uyku

    /// Boşta uykuyu engeller (`caffeinate -i` gibi); ekran kendi süresinde kapanır.
    /// Uygulama kapanır ya da çökerse macOS iddiayı kendiliğinden bırakır.
    static func iddiaAc() -> IOPMAssertionID? {
        var kimlik: IOPMAssertionID = 0
        let sonuc = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                "Uyku Kontrol" as CFString, &kimlik)
        return sonuc == kIOReturnSuccess ? kimlik : nil
    }

    static func iddiaBirak(_ kimlik: IOPMAssertionID) { IOPMAssertionRelease(kimlik) }

    static func kapakModu() -> Bool { Pmset.uykuKapali(komut("/usr/bin/pmset", ["-g"]) ?? "") }

    /// `pmset -a disablesleep`: kalıcı sistem ayarı, yönetici şifresi ister. Vazgeçilirse false.
    static func kapakModunuYaz(_ acik: Bool) -> Bool {
        let betik = "do shell script \"/usr/bin/pmset -a disablesleep \(acik ? 1 : 0)\" "
            + "with prompt \"Uyku Kontrol, kapak modunu \(acik ? "açmak" : "kapatmak") istiyor.\" "
            + "with administrator privileges"
        return komut("/usr/bin/osascript", ["-e", betik]) != nil
    }

    static func ekraniKapat() { komut("/usr/bin/pmset", ["displaysleepnow"]) }

    // MARK: Kapak ve kablo

    private static func kayit(_ sinif: String, _ anahtar: String) -> Any? {
        let hizmet = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(sinif))
        guard hizmet != 0 else { return nil }
        defer { IOObjectRelease(hizmet) }
        return IORegistryEntryCreateCFProperty(hizmet, anahtar as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    static func kapakKapali() -> Bool { kayit("IOPMrootDomain", "AppleClamshellState") as? Bool ?? false }

    /// Kablo fiziksel olarak takılı mı? "Güç nereden geliyor"a bakılmaz: şarj sınırında Mac kablo
    /// takılıyken de pilden çalışıyor görünebilir. Pilsiz Mac hep takılı sayılır.
    static func kabloTakili() -> Bool {
        if IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() != nil { return true }
        return kayit("AppleSmartBattery", "ExternalConnected") as? Bool ?? !pilVar()
    }

    private static func pilVar() -> Bool {
        let hizmet = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard hizmet != 0 else { return false }
        IOObjectRelease(hizmet)
        return true
    }

    // MARK: Ses (osascript, izin istemez)

    struct Ses: Sendable { let seviye: Int; let sessiz: Bool }

    /// Ses ayarı olmayan bir çıkış aygıtında nil.
    static func ses() -> Ses? {
        let cikti = komut("/usr/bin/osascript", [
            "-e", "set s to get volume settings",
            "-e", "return ((output volume of s) as text) & \",\" & ((output muted of s) as text)",
        ])
        guard let p = cikti?.split(separator: ","), p.count == 2, let seviye = Int(p[0]) else { return nil }
        return Ses(seviye: seviye, sessiz: p[1] == "true")
    }

    static func sesiZorla(_ seviye: Int) {
        komut("/usr/bin/osascript", ["-e", "set volume without output muted", "-e", "set volume output volume \(seviye)"])
    }

    static func sesiGeriYukle(_ ses: Ses) {
        var arg = ["-e", "set volume output volume \(ses.seviye)"]
        if ses.sessiz { arg += ["-e", "set volume with output muted"] }
        komut("/usr/bin/osascript", arg)
    }
}
