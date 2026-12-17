// swift-tools-version: 6.0
// Yalnızca saf mantığın (Cekirdek/) sınanması içindir: `swift test` Linux'ta da koşar.
// Uygulamayı derle.sh derler; Cekirdek/ ve Uygulama/ orada tek modüldür.
import PackageDescription

let package = Package(
    name: "UykuKontrol",
    targets: [
        .target(name: "Cekirdek", path: "Cekirdek"),
        .testTarget(name: "CekirdekTests", dependencies: ["Cekirdek"]),
    ]
)
