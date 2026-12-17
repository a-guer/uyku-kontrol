import Foundation

enum Bicim {
    /// "1 sa 20 dk"; dakika yukarı yuvarlanır (son dakikada "0 dk" görünmez).
    static func kalan(_ saniye: TimeInterval) -> String {
        let toplam = max(0, Int((saniye / 60).rounded(.up)))
        let (sa, dk) = (toplam / 60, toplam % 60)
        if sa > 0 && dk > 0 { return "\(sa) sa \(dk) dk" }
        return sa > 0 ? "\(sa) sa" : "\(dk) dk"
    }

    /// 24 saatlik "14:05".
    static func saat(_ an: Date, dilim: TimeZone = .current) -> String {
        var takvim = Calendar(identifier: .gregorian)
        takvim.timeZone = dilim
        let p = takvim.dateComponents([.hour, .minute], from: an)
        return iki(p.hour ?? 0) + ":" + iki(p.minute ?? 0)
    }

    /// "14:30'a kadar": yönelme eki saatin okunuşundaki son sözcüğe uyar.
    static func kadar(_ saat: String) -> String {
        let p = saat.split(separator: ":").compactMap { Int($0) }
        guard p.count == 2 else { return "\(saat) kadar" }
        let son = p[1] == 0 ? p[0] : p[1]
        let birler = ["", "e", "ye", "e", "e", "e", "ya", "ye", "e", "a"]     // bir … dokuz
        let onlar = ["a", "a", "ye", "a", "a", "ye"]                          // sıfır, on … elli
        let ek = son % 10 == 0 ? onlar[son / 10 % 6] : birler[son % 10]
        return "\(saat)'\(ek) kadar"
    }

    private static func iki(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
}

/// Noktalı sürüm numarası; eksik parçalar 0 sayılır (2.0 == 2.0.0).
struct Surum: Comparable, Sendable {
    let parcalar: [Int]
    init(_ metin: String) { parcalar = metin.split(separator: ".").map { Int($0) ?? 0 } }

    private static func sirali(_ a: Surum, _ b: Surum) -> [(Int, Int)] {
        (0..<max(a.parcalar.count, b.parcalar.count)).map { i in
            (i < a.parcalar.count ? a.parcalar[i] : 0, i < b.parcalar.count ? b.parcalar[i] : 0)
        }
    }
    static func == (a: Surum, b: Surum) -> Bool { sirali(a, b).allSatisfy { $0 == $1 } }
    static func < (a: Surum, b: Surum) -> Bool {
        for (x, y) in sirali(a, b) where x != y { return x < y }
        return false
    }
}
