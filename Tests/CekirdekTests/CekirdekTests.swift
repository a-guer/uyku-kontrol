import Foundation
import Testing
@testable import Cekirdek

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

@Suite struct OturumTests {
    @Test func sureliOturumKalaniVeIlerlemeyiVerir() {
        let o = Oturum(sure: .saat2, baslangic: t0)
        #expect(o.bitis == t0.addingTimeInterval(7200))
        #expect(o.kalan(t0.addingTimeInterval(1800)) == 5400)
        #expect(o.kalanOrani(t0.addingTimeInterval(1800)) == 0.75)
        #expect(!o.bitti(t0.addingTimeInterval(7199)))
        #expect(o.bitti(t0.addingTimeInterval(7200)))
    }

    @Test func suresizOturumHicBitmez() {
        let o = Oturum(sure: .suresiz, baslangic: t0)
        #expect(o.bitis == nil)
        #expect(o.kalan(t0) == nil)
        #expect(o.kalanOrani(t0) == 1)
        #expect(!o.bitti(t0.addingTimeInterval(1_000_000)))
    }

    @Test func sureGecinceKalanEksiyeDusmez() {
        let o = Oturum(sure: .dk30, baslangic: t0)
        #expect(o.kalan(t0.addingTimeInterval(9999)) == 0)
        #expect(o.kalanOrani(t0.addingTimeInterval(9999)) == 0)
    }

    /// Güncelleme için yeniden başlatınca oturum kaldığı yerden sürer; süresi geçmişse sürmez.
    @Test func oturumSaklanipGeriYuklenir() throws {
        for sure in Sure.allCases {
            let o = Oturum(sure: sure, baslangic: t0)
            let geri = try #require(Oturum(kayit: o.kayit, simdi: t0.addingTimeInterval(60)))
            #expect(geri == o)
        }
        let eski = Oturum(sure: .dk30, baslangic: t0)
        #expect(Oturum(kayit: eski.kayit, simdi: t0.addingTimeInterval(1800)) == nil)
        #expect(Oturum(kayit: [:], simdi: t0) == nil)
        #expect(Oturum(kayit: ["dakika": 7, "baslangic": 1.0], simdi: t0) == nil)
    }
}

@Suite struct BicimTests {
    @Test(arguments: [
        (0.0, "0 dk"), (1.0, "1 dk"), (60.0, "1 dk"), (61.0, "2 dk"), (3540.0, "59 dk"),
        (3600.0, "1 sa"), (3660.0, "1 sa 1 dk"), (28800.0, "8 sa"), (-5.0, "0 dk"),
    ])
    func kalanSure(saniye: Double, beklenen: String) {
        #expect(Bicim.kalan(saniye) == beklenen)
    }

    @Test func bitisSaati() {
        let dilim = TimeZone(identifier: "Europe/Istanbul")!
        // 2027-01-15 08:00 UTC = 11:00 İstanbul
        #expect(Bicim.saat(t0, dilim: dilim) == "11:00")
        #expect(Bicim.saat(t0.addingTimeInterval(-7 * 3600 + 300), dilim: dilim) == "04:05")
    }
}

@Suite struct PmsetTests {
    @Test func uykuKapaliSatiriOkunur() {
        let acik = "System-wide power settings:\n SleepDisabled\t\t1\nCurrently in use:\n standby              1\n"
        #expect(Pmset.uykuKapali(acik))
        #expect(!Pmset.uykuKapali(acik.replacingOccurrences(of: "SleepDisabled\t\t1", with: "SleepDisabled\t\t0")))
        #expect(!Pmset.uykuKapali("Currently in use:\n sleep                1\n"))
        #expect(!Pmset.uykuKapali(""))
    }
}

@Suite struct KabloAlarmiTests {
    @Test func cikincaOnceDogrulanirSonraCalar() {
        var a = KabloAlarmi(takili: true)
        let r1 = a.guncelle(takili: false, uyariAcik: true)
        #expect(r1 == .dogrula)
        #expect(!a.caliyor)
        let r2 = a.dogrulandi(takili: false, uyariAcik: true, kapakModu: true)
        #expect(r2 == .cal)
        #expect(a.caliyor)
    }

    @Test func geriTakilincaSusar() {
        var a = KabloAlarmi(takili: true)
        _ = a.guncelle(takili: false, uyariAcik: true)
        _ = a.dogrulandi(takili: false, uyariAcik: true, kapakModu: true)
        let r3 = a.guncelle(takili: true, uyariAcik: true)
        #expect(r3 == .sus)
        #expect(!a.caliyor)
    }

    /// Tam şarjda anlık geçişler alarm başlatmaz (2026-11-06 düzeltmesi).
    @Test func anlikGecisteCalmaz() {
        var a = KabloAlarmi(takili: true)
        _ = a.guncelle(takili: false, uyariAcik: true)
        let r4 = a.guncelle(takili: true, uyariAcik: true)
        #expect(r4 == .sus)
        let r5 = a.dogrulandi(takili: true, uyariAcik: true, kapakModu: true)
        #expect(r5 == .yok)
    }

    @Test func kapakModuKapaliykenYaDaUyariKapaliykenCalmaz() {
        var a = KabloAlarmi(takili: true)
        let r6 = a.guncelle(takili: false, uyariAcik: false)
        #expect(r6 == .yok)
        var b = KabloAlarmi(takili: true)
        _ = b.guncelle(takili: false, uyariAcik: true)
        let r7 = b.dogrulandi(takili: false, uyariAcik: true, kapakModu: false)
        #expect(r7 == .yok)
        #expect(!b.caliyor)
    }

    /// Pil yüzdesi değiştikçe bildirim gelir: kablo zaten çıkıkken yeni alarm doğmaz.
    @Test func zatenCikikkenYenidenBaslamaz() {
        var a = KabloAlarmi(takili: false)
        let r8 = a.guncelle(takili: false, uyariAcik: true)
        #expect(r8 == .yok)
    }

    @Test func calarkenKosulKalkincaSusar() {
        var a = KabloAlarmi(takili: true)
        _ = a.guncelle(takili: false, uyariAcik: true)
        _ = a.dogrulandi(takili: false, uyariAcik: true, kapakModu: true)
        let r9 = a.vurus(takili: false, uyariAcik: true, kapakModu: true)
        #expect(r9 == .cal)
        let r10 = a.vurus(takili: false, uyariAcik: true, kapakModu: false)
        #expect(r10 == .sus)
        let r11 = a.vurus(takili: false, uyariAcik: true, kapakModu: true)
        #expect(r11 == .yok)
    }

    @Test func calarkenUyariKapatilincaSusar() {
        var a = KabloAlarmi(takili: true)
        _ = a.guncelle(takili: false, uyariAcik: true)
        _ = a.dogrulandi(takili: false, uyariAcik: true, kapakModu: true)
        let r12 = a.vurus(takili: false, uyariAcik: false, kapakModu: true)
        #expect(r12 == .sus)
    }
}

@Suite struct KapakEkraniTests {
    @Test func kapanincaHemenSonra15SaniyedeBir() {
        var k = KapakEkrani()
        let r13 = k.vurus(kapali: false, simdi: t0)
        #expect(!r13)
        let r14 = k.vurus(kapali: true, simdi: t0.addingTimeInterval(2))
        #expect(r14)
        let r15 = k.vurus(kapali: true, simdi: t0.addingTimeInterval(4))
        #expect(!r15)
        let r16 = k.vurus(kapali: true, simdi: t0.addingTimeInterval(17))
        #expect(r16)
        // Açılıp yeniden kapanırsa beklemeden.
        let r17 = k.vurus(kapali: false, simdi: t0.addingTimeInterval(18))
        #expect(!r17)
        let r18 = k.vurus(kapali: true, simdi: t0.addingTimeInterval(20))
        #expect(r18)
    }
}

@Suite struct DurumTests {
    @Test func basliklar() {
        let dilim = TimeZone(identifier: "Europe/Istanbul")!
        let normal = Durum(oturum: nil, kapakModu: false)
        #expect(normal.baslik == "Normal uyku")
        #expect(normal.simge == "moon.zzz")
        let o = Oturum(sure: .saat2, baslangic: t0)
        let uyanik = Durum(oturum: o, kapakModu: false)
        #expect(uyanik.baslik == "Uyanık")
        #expect(uyanik.altBaslik(t0, dilim: dilim) == "2 sa kaldı · 13:00'e kadar")
        #expect(uyanik.simge == "cup.and.saucer.fill")
        #expect(Durum(oturum: Oturum(sure: .suresiz, baslangic: t0), kapakModu: false).altBaslik(t0) == "Sen durdurana kadar")
        let kapak = Durum(oturum: o, kapakModu: true)
        #expect(kapak.baslik == "Hiç uyumuyor")
        #expect(kapak.simge == "laptopcomputer")
        #expect(kapak.altBaslik(t0, dilim: dilim) == "Kapak modu açık · 2 sa kaldı")
        #expect(Durum(oturum: nil, kapakModu: true).altBaslik(t0) == "Kapak modu açık")
    }

    /// Saatin okunuşuna göre yönelme eki: 13:00'e, 14:30'a, 09:05'e, 16:40'a …
    @Test(arguments: [
        ("13:00", "e"), ("14:30", "a"), ("09:05", "e"), ("16:40", "a"), ("11:50", "ye"), ("12:20", "ye"),
        ("10:00", "a"), ("18:00", "e"), ("19:00", "a"), ("20:00", "ye"), ("06:00", "ya"), ("00:00", "a"),
        ("07:10", "a"), ("08:06", "ya"), ("22:00", "ye"), ("23:00", "e"), ("03:09", "a"), ("04:00", "e"),
    ])
    func yonelmeEki(saat: String, ek: String) {
        #expect(Bicim.kadar(saat) == "\(saat)'\(ek) kadar")
    }
}

@Suite struct SurumTests {
    @Test func karsilastirma() {
        #expect(Surum("1.0") < Surum("2.0.0"))
        #expect(Surum("2.0.0") < Surum("2.0.10"))
        #expect(Surum("2.0") == Surum("2.0.0"))
        #expect(!(Surum("2.1") < Surum("2.0.9")))
    }
}
