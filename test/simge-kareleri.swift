// macOS'un uygulama için gerçekte gösterdiği simgeyi (Finder/Dock'taki gibi) açık ve koyu
// görünümde PNG olarak kaydeder. Kullanım: swift test/simge-kareleri.swift <uygulama.app> <klasör>
import AppKit

let arg = CommandLine.arguments
guard arg.count == 3 else { FileHandle.standardError.write("kullanım: <app> <klasör>\n".data(using: .utf8)!); exit(2) }
// Göreli yolu çalışma klasörüne göre tam yola çevir: NSWorkspace göreli yolda dosyayı bulamaz,
// genel belge simgesi döndürür.
let uygulama = URL(fileURLWithPath: arg[1]).standardizedFileURL.path
guard FileManager.default.fileExists(atPath: uygulama) else { FileHandle.standardError.write("yok: \(uygulama)\n".data(using: .utf8)!); exit(1) }
let klasor = URL(fileURLWithPath: arg[2])
try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)

func kaydet(_ ad: String, boyut: Int, gorunum: NSAppearance.Name) throws {
    let simge = NSWorkspace.shared.icon(forFile: uygulama)
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: boyut, pixelsHigh: boyut,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
    NSAppearance(named: gorunum)!.performAsCurrentDrawingAppearance {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        simge.draw(in: NSRect(x: 0, y: 0, width: boyut, height: boyut))
        NSGraphicsContext.restoreGraphicsState()
    }
    try rep.representation(using: .png, properties: [:])!.write(to: klasor.appendingPathComponent(ad))
}

for (ek, gorunum) in [("acik", NSAppearance.Name.aqua), ("koyu", .darkAqua)] {
    for boyut in [1024, 256, 64, 32] {
        try kaydet("simge-\(ek)-\(boyut).png", boyut: boyut, gorunum: gorunum)
    }
}
print("simge kareleri: \(klasor.path)")
