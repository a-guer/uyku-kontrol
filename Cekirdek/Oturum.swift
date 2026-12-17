import Foundation

/// Uyanık tutma süreleri; ham değer dakika, 0 = süresiz.
enum Sure: Int, CaseIterable, Identifiable, Sendable {
    case dk30 = 30, saat1 = 60, saat2 = 120, saat4 = 240, saat8 = 480, suresiz = 0

    var id: Int { rawValue }

    /// Düğmedeki büyük yazı ve altındaki birim.
    var sayi: String {
        switch self {
        case .suresiz: "∞"
        case .dk30: "30"
        default: "\(rawValue / 60)"
        }
    }
    var birim: String {
        switch self {
        case .suresiz: "süresiz"
        case .dk30: "dakika"
        default: "saat"
        }
    }
    /// VoiceOver ve ipucu için tam ad.
    var ad: String { self == .suresiz ? "Süresiz" : "\(sayi) \(birim)" }
}

/// Bir uyanık tutma oturumu. Süre duvar saatiyle ölçülür: Mac arada uyusa da bitiş saati kaymaz.
struct Oturum: Equatable, Sendable {
    let sure: Sure
    let baslangic: Date

    var bitis: Date? {
        sure == .suresiz ? nil : baslangic.addingTimeInterval(Double(sure.rawValue) * 60)
    }

    func kalan(_ simdi: Date) -> TimeInterval? {
        bitis.map { max(0, $0.timeIntervalSince(simdi)) }
    }

    /// 1 = yeni başladı, 0 = bitti; süresizde hep 1.
    func kalanOrani(_ simdi: Date) -> Double {
        guard let kalan = kalan(simdi) else { return 1 }
        return min(1, kalan / (Double(sure.rawValue) * 60))
    }

    func bitti(_ simdi: Date) -> Bool {
        bitis.map { simdi >= $0 } ?? false
    }

    /// UserDefaults'ta saklanan biçim (güncelleme için yeniden başlatırken).
    var kayit: [String: Double] {
        ["dakika": Double(sure.rawValue), "baslangic": baslangic.timeIntervalSince1970]
    }

    init(sure: Sure, baslangic: Date) {
        self.sure = sure
        self.baslangic = baslangic
    }

    /// Bozuk ya da süresi geçmiş kayıtta nil.
    init?(kayit: [String: Double], simdi: Date) {
        guard let dakika = kayit["dakika"], let sure = Sure(rawValue: Int(dakika)),
              let baslangic = kayit["baslangic"] else { return nil }
        self.init(sure: sure, baslangic: Date(timeIntervalSince1970: baslangic))
        if bitti(simdi) { return nil }
    }
}
