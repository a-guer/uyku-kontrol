// Menü çubuğu simgesine basınca açılan panel.
import SwiftUI

struct Panel: View {
    @Bindable var d: Denetleyici
    var cik: () -> Void = {}

    static let genislik: CGFloat = 336

    var body: some View {
        VStack(spacing: 12) {
            if d.alarmCaliyor { AlarmSeridi(d: d).transition(.blurReplace) }
            Kahraman(d: d)
            if let hata = d.hata {
                Serit(simge: "exclamationmark.triangle.fill", renk: .orange, metin: hata) {
                    Button("Kapat", systemImage: "xmark") { d.hata = nil }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }
                .transition(.blurReplace)
            }
            SureSecici(d: d)
            KapakKarti(d: d)
            if let yeni = d.yeniSurum {
                Serit(simge: "sparkles", renk: .accentColor, metin: "Sürüm \(yeni) kuruldu") {
                    Button("Yeniden başlat") { d.yenidenBaslat() }.controlSize(.small)
                }
            }
            AltCubuk(d: d, cik: cik)
        }
        .padding(14)
        .frame(width: Self.genislik)
        .fixedSize(horizontal: false, vertical: true)
        .animation(.smooth(duration: 0.35), value: d.alarmCaliyor)
        .animation(.smooth(duration: 0.35), value: d.hata)
        .tint(Renk.kehribar)
    }
}

enum Renk {
    static let kehribar = Color(red: 0.80, green: 0.42, blue: 0.10)

    /// Kahraman alanının zemini: gece (normal), kahve (uyanık), kor (kapak modu). Üstündeki yazı beyaz.
    static func zemin(_ durum: Durum) -> [Color] {
        if durum.kapakModu { return [Color(red: 0.36, green: 0.06, blue: 0.14), Color(red: 0.70, green: 0.19, blue: 0.13)] }
        if durum.oturum != nil { return [Color(red: 0.29, green: 0.13, blue: 0.07), Color(red: 0.68, green: 0.34, blue: 0.08)] }
        return [Color(red: 0.06, green: 0.07, blue: 0.20), Color(red: 0.19, green: 0.20, blue: 0.46)]
    }
}

// MARK: - Durum

private struct Kahraman: View {
    let d: Denetleyici
    @Environment(\.accessibilityReduceMotion) private var hareketAz

    private var bicim: RoundedRectangle { RoundedRectangle(cornerRadius: 20, style: .continuous) }

    var body: some View {
        // Saniyede bir: kalan süre ve halka. Panel kapanınca Temsilci içeriği bırakır, iş de durur.
        TimelineView(.periodic(from: .now, by: 1)) { an in
            let durum = d.durum
            HStack(spacing: 16) {
                Halka(durum: durum, oran: d.oturum?.kalanOrani(an.date) ?? 0, hareketAz: hareketAz)
                VStack(alignment: .leading, spacing: 4) {
                    Text(durum.baslik)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .contentTransition(.opacity)
                    Text(durum.altBaslik(an.date))
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.86))
                        .contentTransition(.numericText(countsDown: true))
                        .fixedSize(horizontal: false, vertical: true)
                    if d.oturum != nil {
                        Button { d.durdur() } label: {
                            Label("Durdur", systemImage: "stop.fill").font(.callout.weight(.medium))
                                .padding(.horizontal, 12).padding(.vertical, 5)
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.clear.tint(.white.opacity(0.12)).interactive(), in: .capsule)
                        .keyboardShortcut(".", modifiers: .command)
                        .help("Uyanık tutmayı bırak (⌘.)")
                        .padding(.top, 5)
                        .transition(.blurReplace)
                    }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(height: 132)
        }
        .background {
            ZStack {
                LinearGradient(colors: Renk.zemin(d.durum), startPoint: .topLeading, endPoint: .bottomTrailing)
                if d.oturum == nil && !d.kapakModu { Yildizlar(hareketAz: hareketAz).transition(.opacity) }
            }
            .clipShape(bicim)
            .accessibilityHidden(true)
        }
        .overlay { bicim.strokeBorder(.white.opacity(0.14), lineWidth: 1) }
        .environment(\.colorScheme, .dark)
        .animation(hareketAz ? .easeInOut(duration: 0.2) : .smooth(duration: 0.5), value: d.oturum)
        .animation(hareketAz ? .easeInOut(duration: 0.2) : .smooth(duration: 0.5), value: d.kapakModu)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Durum")
    }
}

/// Kalan süre halkası; ortasında ay, dumanı tüten fincan ya da dizüstü.
private struct Halka: View {
    let durum: Durum
    let oran: Double
    let hareketAz: Bool

    private var kalin: CGFloat { 6 }

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.16), lineWidth: kalin)
            Circle()
                .trim(from: 0, to: oran)
                .stroke(LinearGradient(colors: [Color(red: 1, green: 0.90, blue: 0.62), Color(red: 1, green: 0.70, blue: 0.30)],
                                       startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: kalin, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(hareketAz ? nil : .smooth(duration: 0.8), value: oran)
            Group {
                if durum.kapakModu {
                    Image(systemName: "laptopcomputer").font(.system(size: 34, weight: .medium))
                } else if durum.oturum != nil {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 31))
                        .offset(y: 8)
                        .overlay(alignment: .top) {
                            Duman(hareketAz: hareketAz).frame(width: 30, height: 22).offset(x: -2, y: -14)
                        }
                } else {
                    Image(systemName: "moon.fill").font(.system(size: 34))
                }
            }
            .foregroundStyle(LinearGradient(colors: [.white, Color(red: 1, green: 0.91, blue: 0.76)],
                                            startPoint: .top, endPoint: .bottom))
            .transition(.blurReplace)
        }
        .frame(width: 92, height: 92)
        .accessibilityHidden(true)
    }
}

/// Fincandan yükselen üç duman teli.
private struct Duman: View {
    let hareketAz: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: hareketAz)) { an in
            let t = hareketAz ? 0.6 : an.date.timeIntervalSinceReferenceDate
            Canvas { tuval, boyut in
                for i in 0..<3 {
                    let x0 = boyut.width * (0.22 + 0.28 * Double(i))
                    var yol = Path()
                    for adim in 0...20 {
                        let u = Double(adim) / 20
                        let nokta = CGPoint(x: x0 + sin(u * 5 - t * 1.8 + Double(i) * 1.3) * 2.6 * u,
                                            y: boyut.height * (1 - u))
                        if adim == 0 { yol.move(to: nokta) } else { yol.addLine(to: nokta) }
                    }
                    let parlaklik = 0.55 + 0.25 * sin(t * 1.1 + Double(i) * 2)
                    tuval.stroke(yol, with: .linearGradient(
                        Gradient(colors: [.white.opacity(0), .white.opacity(parlaklik), .white.opacity(0)]),
                        startPoint: .zero, endPoint: CGPoint(x: 0, y: boyut.height)),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
        }
    }
}

/// Normal durumda hafifçe göz kırpan yıldızlar; yerleri sabit.
private struct Yildizlar: View {
    let hareketAz: Bool
    private static let yerler: [(x: Double, y: Double, r: Double)] = [
        (0.44, 0.16, 1.3), (0.55, 0.82, 1.0), (0.63, 0.12, 0.9), (0.72, 0.24, 1.6), (0.80, 0.80, 1.2),
        (0.86, 0.13, 1.0), (0.93, 0.36, 1.4), (0.96, 0.72, 0.9), (0.05, 0.14, 1.1), (0.03, 0.78, 1.3),
        (0.38, 0.90, 0.9), (0.69, 0.90, 1.1), (0.90, 0.56, 0.8), (0.50, 0.08, 0.8),
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: hareketAz)) { an in
            let t = hareketAz ? 0 : an.date.timeIntervalSinceReferenceDate
            Canvas { tuval, boyut in
                for (i, y) in Self.yerler.enumerated() {
                    let parlaklik = 0.55 + 0.35 * sin(t * 0.9 + Double(i) * 1.7)
                    let kare = CGRect(x: y.x * boyut.width - y.r, y: y.y * boyut.height - y.r, width: 2 * y.r, height: 2 * y.r)
                    tuval.fill(Path(ellipseIn: kare), with: .color(.white.opacity(parlaklik)))
                }
            }
        }
    }
}

// MARK: - Süre

private struct SureSecici: View {
    let d: Denetleyici

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Uyanık tut").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Array(Sure.allCases.enumerated()), id: \.element) { sira, sure in
                    let secili = d.oturum?.sure == sure
                    Button { d.uyanikTut(sure) } label: {
                        VStack(spacing: 0) {
                            Text(sure.sayi).font(.system(size: 20, weight: .semibold, design: .rounded))
                            Text(sure.birim).font(.caption).opacity(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(SureDugmesi(secili: secili))
                    .keyboardShortcut(KeyEquivalent(Character("\(sira + 1)")), modifiers: [])
                    .help("\(sure.ad) uyanık tut (\(sira + 1))")
                    .accessibilityLabel(sure.ad)
                    .accessibilityAddTraits(secili ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SureDugmesi: ButtonStyle {
    let secili: Bool

    func makeBody(configuration: Configuration) -> some View {
        Govde(secili: secili, basili: configuration.isPressed, icerik: configuration.label)
    }

    private struct Govde<Icerik: View>: View {
        let secili: Bool
        let basili: Bool
        let icerik: Icerik
        @State private var uzerinde = false
        @Environment(\.colorSchemeContrast) private var karsitlik
        @Environment(\.accessibilityReduceMotion) private var hareketAz

        var body: some View {
            let bicim = RoundedRectangle(cornerRadius: 13, style: .continuous)
            icerik
                .foregroundStyle(secili ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .background {
                    if secili {
                        bicim.fill(LinearGradient(colors: [Color(red: 0.74, green: 0.38, blue: 0.09), Color(red: 0.60, green: 0.28, blue: 0.06)],
                                                  startPoint: .top, endPoint: .bottom))
                    } else {
                        bicim.fill(.primary.opacity(basili ? 0.15 : uzerinde ? 0.11 : 0.06))
                    }
                }
                .overlay {
                    bicim.strokeBorder(.primary.opacity(karsitlik == .increased ? 0.5 : secili ? 0 : 0.07), lineWidth: 1)
                }
                .contentShape(bicim)
                .scaleEffect(basili && !hareketAz ? 0.96 : 1)
                .animation(.snappy(duration: 0.18), value: basili)
                .animation(.easeOut(duration: 0.12), value: uzerinde)
                .animation(.smooth(duration: 0.25), value: secili)
                .onHover { uzerinde = $0 }
        }
    }
}

// MARK: - Kapak modu

private struct KapakKarti: View {
    @Bindable var d: Denetleyici
    @Environment(\.colorSchemeContrast) private var karsitlik

    private var aciklama: String {
        if d.kapakDegisiyor { return "Yönetici şifresi bekleniyor…" }
        if d.kapakModu { return "Çantaya koymadan önce kapat" }
        return d.kabloTakili ? "Kapak kapansa da işler sürer" : "Açmak için önce şarja bağla"
    }

    var body: some View {
        let bicim = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(spacing: 0) {
            satir("laptopcomputer", "Kapak kapalıyken de çalış", aciklama, vurgulu: d.kapakModu) {
                if d.kapakDegisiyor { ProgressView().controlSize(.small) }
                Toggle("Kapak kapalıyken de çalış", isOn: Binding(
                    get: { d.kapakModu }, set: { d.kapakModunuAyarla($0) }))
                    .disabled(!d.kapakDegisebilir)
            }
            .accessibilityHint(aciklama)
            Divider().padding(.leading, 50)
            satir("powerplug", "Kablo çıkınca sesli uyar", "Yalnız kapak modu açıkken", vurgulu: false) {
                Button { d.sesiDene() } label: {
                    Image(systemName: d.sesDeneniyor ? "speaker.wave.3.fill" : "speaker.wave.2")
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.borderless)
                .disabled(d.alarmCaliyor)
                .help("Uyarı sesini dene")
                .accessibilityLabel("Uyarı sesini dene")
                Toggle("Kablo çıkınca sesli uyar", isOn: $d.uyariAcik)
            }
        }
        .toggleStyle(.switch)
        .labelsHidden()
        .controlSize(.small)
        .background(bicim.fill(.primary.opacity(0.05)))
        .overlay { bicim.strokeBorder(.primary.opacity(karsitlik == .increased ? 0.5 : 0.07), lineWidth: 1) }
        .animation(.smooth(duration: 0.25), value: d.kapakModu)
        .animation(.smooth(duration: 0.25), value: d.kapakDegisiyor)
    }

    private func satir(_ simge: String, _ baslik: String, _ alt: String, vurgulu: Bool,
                       @ViewBuilder sag: () -> some View) -> some View {
        HStack(spacing: 10) {
            Image(systemName: simge)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(vurgulu ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                .frame(width: 30, height: 30)
                .background(Circle().fill(vurgulu ? AnyShapeStyle(Color(red: 0.74, green: 0.20, blue: 0.14))
                                                  : AnyShapeStyle(.primary.opacity(0.07))))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(baslik).font(.body)
                Text(alt).font(.caption).foregroundStyle(.secondary).contentTransition(.opacity)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .accessibilityHidden(true) // anahtarın kendi adı var
            Spacer(minLength: 4)
            sag()
        }
        .padding(.horizontal, 10)
        .frame(height: 50)
    }
}

// MARK: - Şeritler ve alt çubuk

private struct AlarmSeridi: View {
    let d: Denetleyici

    var body: some View {
        Serit(simge: "bell.and.waves.left.and.right.fill", renk: .red, metin: "Şarj kablosu çıktı") {
            Button("Kapak modunu kapat") { d.kapakModunuAyarla(false) }
                .controlSize(.small)
                .disabled(d.kapakDegisiyor)
        }
    }
}

private struct Serit<Sag: View>: View {
    let simge: String
    let renk: Color
    let metin: String
    @ViewBuilder let sag: Sag

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: simge).foregroundStyle(renk).accessibilityHidden(true)
            Text(metin).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            sag
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(renk.opacity(0.14)))
    }
}

private struct AltCubuk: View {
    let d: Denetleyici
    let cik: () -> Void

    var body: some View {
        HStack {
            Toggle("Girişte başlat", isOn: Binding(get: { d.giristeBaslar }, set: { d.giristeBaslat($0) }))
                .toggleStyle(.checkbox)
            Spacer()
            Text(Denetleyici.surum).foregroundStyle(.tertiary).monospacedDigit()
                .accessibilityLabel("Sürüm \(Denetleyici.surum)")
            Button("Çıkış", action: cik)
                .tint(.primary)
                .keyboardShortcut("q", modifiers: .command)
                .help("Uyku Kontrol'den çık (⌘Q)")
        }
        .font(.callout)
        .controlSize(.small)
        .padding(.horizontal, 2)
    }
}
