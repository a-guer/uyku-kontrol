// Uygulamanın durumu ve eylemleri. Panel bunu izler, menü çubuğu simgesi `degisti` ile güncellenir.
import AppKit
import IOKit.ps
import IOKit.pwr_mgt
import Observation
import ServiceManagement

@MainActor
@Observable
final class Denetleyici {
    private(set) var oturum: Oturum?
    private(set) var kapakModu = false
    private(set) var kapakDegisiyor = false
    private(set) var kabloTakili = true
    private(set) var alarmCaliyor = false
    private(set) var giristeBaslar = false
    private(set) var sesDeneniyor = false
    /// Diskte daha yeni bir sürüm var (Bakkal/brew güncelledi), çalışan eski.
    private(set) var yeniSurum: String?
    /// Panelde gösterilen hata; kullanıcı kapatınca ya da yeni eylemde silinir.
    var hata: String?

    var uyariAcik: Bool {
        didSet { if !ornekMi { UserDefaults.standard.set(uyariAcik, forKey: Self.uyariAnahtari) } }
    }

    @ObservationIgnored var degisti: () -> Void = {}

    static let uyariAnahtari = "kabloCikincaUyar" // 1.0'dan beri aynı: ayar korunur
    private static let oturumAnahtari = "surecekOturum"
    /// Alarm çalarken ses bu seviyeye (0–100) çekilir, sessiz mod kapatılır.
    private static let alarmSeviyesi = 60

    static let surum = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"

    @ObservationIgnored private let ornekMi: Bool
    @ObservationIgnored private var iddia: IOPMAssertionID?
    @ObservationIgnored private var bitisSayaci: Timer?
    @ObservationIgnored private var kapakSayaci: Timer?
    @ObservationIgnored private var dogrulamaSayaci: Timer?
    @ObservationIgnored private var alarmSayaci: Timer?
    @ObservationIgnored private var gucKaynagi: CFRunLoopSource?
    @ObservationIgnored private var alarm = KabloAlarmi(takili: true)
    @ObservationIgnored private var kapakEkrani = KapakEkrani()
    @ObservationIgnored private var eskiSes: Sistem.Ses?
    @ObservationIgnored private var uyanmaGozcusu: NSObjectProtocol?

    init() {
        ornekMi = false
        UserDefaults.standard.register(defaults: [Self.uyariAnahtari: true])
        uyariAcik = UserDefaults.standard.bool(forKey: Self.uyariAnahtari)
    }

    /// Ekran kareleri için: sisteme dokunmayan, durumu verilmiş örnek.
    init(ornek oturum: Oturum?, kapakModu: Bool = false, kabloTakili: Bool = true, alarm: Bool = false,
         yeniSurum: String? = nil, hata: String? = nil) {
        ornekMi = true
        uyariAcik = true
        self.oturum = oturum
        self.kapakModu = kapakModu
        self.kabloTakili = kabloTakili
        self.alarmCaliyor = alarm
        self.yeniSurum = yeniSurum
        self.hata = hata
    }

    var durum: Durum { Durum(oturum: oturum, kapakModu: kapakModu) }
    /// Kapak modu yalnızca şarja bağlıyken açılabilir; açıksa her zaman kapatılabilir.
    var kapakDegisebilir: Bool { !kapakDegisiyor && (kapakModu || kabloTakili) }

    // MARK: Yaşam

    func basla() {
        kabloTakili = Sistem.kabloTakili()
        alarm = KabloAlarmi(takili: kabloTakili)
        gucuIzle()
        kapakSayaci = .scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.kapagaBak() }
        }
        kapakSayaci?.tolerance = 0.3
        uyanmaGozcusu = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.suresiDolduysaBitir() }
        }
        if let kayit = UserDefaults.standard.dictionary(forKey: Self.oturumAnahtari) as? [String: Double] {
            UserDefaults.standard.removeObject(forKey: Self.oturumAnahtari)
            if let suren = Oturum(kayit: kayit, simdi: Date()) { oturumuAc(suren) }
        }
        Task { await tazele() }
    }

    /// Panel her açıldığında: dışarıdan değişmiş olabilecek her şeyi yeniden okur.
    func tazele() async {
        guard !ornekMi else { return }
        kabloTakili = Sistem.kabloTakili()
        giristeBaslar = SMAppService.mainApp.status == .enabled
        yeniSurum = diskteYeniSurum()
        kapakModu = await Sistem.arkada { Sistem.kapakModu() }
        degisti()
    }

    func kapaniyor() {
        iddiayiBirak()
        alarmSayaci?.invalidate()
        if let ses = eskiSes {
            eskiSes = nil
            Sistem.sesKuyrugu.sync { Sistem.sesiGeriYukle(ses) }
        }
    }

    // MARK: Uyanık tutma

    func uyanikTut(_ sure: Sure) { oturumuAc(Oturum(sure: sure, baslangic: Date())) }

    private func oturumuAc(_ yeni: Oturum) {
        hata = nil
        if iddia == nil { iddia = Sistem.iddiaAc() }
        guard iddia != nil else {
            hata = "macOS uyanık tutma isteğini reddetti."
            return
        }
        oturum = yeni
        bitisSayaci?.invalidate()
        bitisSayaci = nil
        if let bitis = yeni.bitis {
            let sayac = Timer(fire: bitis, interval: 0, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.suresiDolduysaBitir() }
            }
            RunLoop.main.add(sayac, forMode: .common)
            bitisSayaci = sayac
        }
        degisti()
    }

    func durdur() {
        iddiayiBirak()
        oturum = nil
        bitisSayaci?.invalidate()
        bitisSayaci = nil
        degisti()
    }

    private func iddiayiBirak() {
        if let iddia { Sistem.iddiaBirak(iddia) }
        iddia = nil
    }

    /// Süre bitti: uyanık tutmayı bırakır; kapak modu açıksa onu da kapatır (şifre sorar).
    private func suresiDolduysaBitir() {
        guard let oturum, oturum.bitti(Date()) else { return }
        durdur()
        if kapakModu { kapakModunuAyarla(false) }
    }

    // MARK: Kapak modu

    func kapakModunuAyarla(_ acik: Bool) {
        guard !kapakDegisiyor else { return }
        hata = nil
        kabloTakili = Sistem.kabloTakili()
        if acik && !kabloTakili {
            hata = "Kapak modunu açmak için önce şarj kablosunu tak."
            return
        }
        kapakDegisiyor = true
        Task {
            _ = await Sistem.arkada { Sistem.kapakModunuYaz(acik) }
            kapakModu = await Sistem.arkada { Sistem.kapakModu() }
            kapakDegisiyor = false
            if !kapakModu { alarmVurusu() }
            degisti()
        }
    }

    private func kapagaBak() {
        guard kapakEkrani.vurus(kapali: Sistem.kapakKapali(), simdi: Date()) else { return }
        // Kapak modu kapalıysa Mac zaten uyur.
        Task {
            await Sistem.arkada { if Sistem.kapakModu() { Sistem.ekraniKapat() } }
        }
    }

    // MARK: Kablo alarmı

    private func gucuIzle() {
        let baglam = Unmanaged.passUnretained(self).toOpaque()
        let geriCagri: IOPowerSourceCallbackType = { baglam in
            guard let baglam else { return }
            let d = Unmanaged<Denetleyici>.fromOpaque(baglam).takeUnretainedValue()
            // Kaynak ana run loop'ta: geri çağrı ana iş parçacığında gelir.
            MainActor.assumeIsolated { d.gucDegisti() }
        }
        guard let kaynak = IOPSNotificationCreateRunLoopSource(geriCagri, baglam)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), kaynak, .commonModes)
        gucKaynagi = kaynak
    }

    private func gucDegisti() {
        kabloTakili = Sistem.kabloTakili()
        switch alarm.guncelle(takili: kabloTakili, uyariAcik: uyariAcik) {
        case .dogrula:
            dogrulamaSayaci?.invalidate()
            dogrulamaSayaci = .scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.cikisiDogrula() }
            }
        case .sus:
            dogrulamaSayaci?.invalidate()
            alarmiSustur()
        case .yok, .cal:
            break
        }
    }

    private func cikisiDogrula() {
        Task {
            kapakModu = await Sistem.arkada { Sistem.kapakModu() }
            let eylem = alarm.dogrulandi(takili: Sistem.kabloTakili(), uyariAcik: uyariAcik, kapakModu: kapakModu)
            guard case .cal = eylem else { return }
            alarmCaliyor = true
            degisti()
            Sistem.sesKuyrugu.async { [weak self] in
                let ses = Sistem.ses()
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.alarmiBaslat(eskiSes: ses) }
                }
            }
        }
    }

    private func alarmiBaslat(eskiSes ses: Sistem.Ses?) {
        guard alarmCaliyor, alarmSayaci == nil else { return }
        eskiSes = ses
        cal()
        alarmSayaci = .scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.alarmVurusu() }
        }
    }

    /// Kablo takılana ya da kapak modu kapanana kadar 1,5 sn'de bir.
    private func alarmVurusu() {
        Task {
            let kapak = await Sistem.arkada { Sistem.kapakModu() }
            switch alarm.vurus(takili: Sistem.kabloTakili(), uyariAcik: uyariAcik, kapakModu: kapak) {
            case .cal: cal()
            case .sus: alarmiSustur()
            case .yok, .dogrula: break
            }
        }
    }

    /// Her vuruşta ses yeniden açılır: arada kısılsa da alarm duyulur.
    private func cal() {
        Sistem.sesKuyrugu.async {
            Sistem.sesiZorla(Self.alarmSeviyesi)
            DispatchQueue.main.async { MainActor.assumeIsolated { Self.ping() } }
        }
    }

    private static func ping() {
        guard let ses = NSSound(named: "Ping") else { return }
        ses.stop()
        ses.play()
    }

    private func alarmiSustur() {
        alarmSayaci?.invalidate()
        alarmSayaci = nil
        if alarmCaliyor {
            alarmCaliyor = false
            degisti()
        }
        if let ses = eskiSes {
            eskiSes = nil
            Sistem.sesKuyrugu.async { Sistem.sesiGeriYukle(ses) }
        }
    }

    /// Sesi alarm seviyesinde bir kez çalar, sonra eski ayara döner.
    func sesiDene() {
        guard !alarmCaliyor, !sesDeneniyor else { return }
        sesDeneniyor = true
        Sistem.sesKuyrugu.async { [weak self] in
            let ses = Sistem.ses()
            Sistem.sesiZorla(Self.alarmSeviyesi)
            DispatchQueue.main.async { MainActor.assumeIsolated { Self.ping() } }
            Thread.sleep(forTimeInterval: 1.5)
            if let ses { Sistem.sesiGeriYukle(ses) }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.sesDeneniyor = false } }
        }
    }

    // MARK: Girişte başlat, sürüm

    func giristeBaslat(_ acik: Bool) {
        hata = nil
        do {
            if acik { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            hata = "Girişte başlatma ayarlanamadı: \(error.localizedDescription)"
        }
        giristeBaslar = SMAppService.mainApp.status == .enabled
    }

    /// Eski kopya gidince "girişte başlat" kaydı bu kopyaya geçsin.
    func giristeBaslatmayiTasi() {
        guard SMAppService.mainApp.status == .enabled else { return }
        try? SMAppService.mainApp.unregister()
        giristeBaslat(true)
    }

    private func diskteYeniSurum() -> String? {
        guard let diskte = Self.surum(paket: Bundle.main.bundleURL),
              Surum(Self.surum) < Surum(diskte) else { return nil }
        return diskte
    }

    /// Bundle önbelleğe alır; plist doğrudan diskten okunur.
    static func surum(paket: URL) -> String? {
        NSDictionary(contentsOf: paket.appending(path: "Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
    }

    /// Yeni sürüme geçer; süren oturum yeni sürümde kaldığı yerden devam eder.
    func yenidenBaslat() {
        if let oturum { UserDefaults.standard.set(oturum.kayit, forKey: Self.oturumAnahtari) }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Bu süreç çıkana kadar bekler, sonra açar; yol ayrı argümandır, kabukta yorumlanmaz.
        p.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open \"$2\"",
                       "sh", "\(ProcessInfo.processInfo.processIdentifier)", Bundle.main.bundlePath]
        do { try p.run() } catch {
            UserDefaults.standard.removeObject(forKey: Self.oturumAnahtari)
            hata = "Yeniden başlatılamadı: \(error.localizedDescription)"
            return
        }
        NSApp.terminate(nil)
    }
}
