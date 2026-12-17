import Foundation

enum Pmset {
    /// `pmset -g` çıktısındaki "SleepDisabled 1" satırı: kapak modu açık mı?
    static func uykuKapali(_ cikti: String) -> Bool {
        for satir in cikti.split(separator: "\n") {
            let p = satir.split(whereSeparator: { $0 == " " || $0 == "\t" })
            if p.first == "SleepDisabled" { return p.last == "1" }
        }
        return false
    }
}

/// Kapak modu açıkken şarj kablosu çıkarsa çalan alarmın kuralları.
/// Kablo çıkınca hemen çalmaz: 3 sn sonra yeniden bakılır (`.dogrula`), çünkü şarj sınırında
/// ve güç geçişlerinde kablo anlık olarak çıkmış görünebilir.
struct KabloAlarmi: Sendable {
    enum Eylem: Sendable { case yok, dogrula, cal, sus }

    private(set) var takili: Bool
    private(set) var caliyor = false

    init(takili: Bool) { self.takili = takili }

    /// Güç kaynağı bildirimi geldi.
    mutating func guncelle(takili yeni: Bool, uyariAcik: Bool) -> Eylem {
        let yeniCikti = takili && !yeni
        takili = yeni
        if yeni {
            caliyor = false
            return .sus
        }
        return yeniCikti && uyariAcik ? .dogrula : .yok
    }

    /// Doğrulama süresi doldu.
    mutating func dogrulandi(takili: Bool, uyariAcik: Bool, kapakModu: Bool) -> Eylem {
        guard !takili, uyariAcik, kapakModu, !caliyor else { return .yok }
        caliyor = true
        return .cal
    }

    /// Alarm çalarken her 1,5 sn'de bir.
    mutating func vurus(takili: Bool, uyariAcik: Bool, kapakModu: Bool) -> Eylem {
        guard caliyor else { return .yok }
        if takili || !uyariAcik || !kapakModu {
            caliyor = false
            return .sus
        }
        return .cal
    }
}

/// Kapak modunda kapak kapanınca macOS ekranı ~2 dk açık bırakıyor (NOTLAR.md); ekranı biz kapatırız.
/// Kapanınca hemen, kapalı kaldıkça 15 sn'de bir (video oynatıcı ekranı yeniden açabilir).
struct KapakEkrani: Sendable {
    private var kapaliydi = false
    private var sonKapatma = Date.distantPast

    init() {}

    mutating func vurus(kapali: Bool, simdi: Date) -> Bool {
        let yeniKapandi = kapali && !kapaliydi
        kapaliydi = kapali
        guard kapali, yeniKapandi || simdi.timeIntervalSince(sonKapatma) >= 15 else { return false }
        sonKapatma = simdi
        return true
    }
}

/// Panelin başlığı ve menü çubuğu simgesi.
struct Durum: Sendable {
    let oturum: Oturum?
    let kapakModu: Bool

    init(oturum: Oturum?, kapakModu: Bool) {
        self.oturum = oturum
        self.kapakModu = kapakModu
    }

    var baslik: String {
        if kapakModu { return "Hiç uyumuyor" }
        return oturum == nil ? "Normal uyku" : "Uyanık"
    }

    /// Süreli oturumda iki satır: kalan süre ve bitiş saati.
    func altBaslik(_ simdi: Date, dilim: TimeZone = .current) -> String {
        let kalan = oturum?.kalan(simdi).map { "\(Bicim.kalan($0)) kaldı" }
        if kapakModu { return ["Kapak modu açık", kalan].compactMap { $0 }.joined(separator: "\n") }
        guard let oturum else { return "Mac kendi ayarlarına göre uyur" }
        guard let kalan, let bitis = oturum.bitis else { return "Sen durdurana kadar" }
        return "\(kalan)\n\(Bicim.kadar(Bicim.saat(bitis, dilim: dilim)))"
    }

    var simge: String {
        if kapakModu { return "laptopcomputer" }
        return oturum == nil ? "moon.zzz" : "cup.and.saucer.fill"
    }
}
