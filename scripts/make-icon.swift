// Uygulama ikonunu çizer: `swift scripts/make-icon.swift` → Resources/AppIcon.icns
import AppKit

func rounded(_ r: CGRect, _ radius: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius) }
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a) }

/// 1024'lük tuvale çizer (orijin sol alt). macOS ızgarası: 824'lük yuvarlak kare, 100 boşluk.
func draw() {
    let tile = rounded(CGRect(x: 100, y: 100, width: 824, height: 824), 186)
    NSGradient(starting: rgb(58, 52, 150), ending: rgb(36, 132, 255))!.draw(in: tile, angle: 60)

    // Arkadaki ekran ("deck")
    rgb(255, 255, 255, 0.30).setFill()
    rounded(CGRect(x: 300, y: 470, width: 500, height: 310), 40).fill()

    // Öndeki ekran
    NSGraphicsContext.current!.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = rgb(0, 0, 40, 0.35)
    shadow.shadowBlurRadius = 40
    shadow.shadowOffset = NSSize(width: 0, height: -16)
    shadow.set()
    rgb(255, 255, 255).setFill()
    rounded(CGRect(x: 210, y: 330, width: 560, height: 370), 48).fill()
    NSGraphicsContext.current!.restoreGraphicsState()

    // Ayak
    rgb(255, 255, 255).setFill()
    rounded(CGRect(x: 455, y: 262, width: 70, height: 80), 8).fill()
    rounded(CGRect(x: 375, y: 232, width: 230, height: 40), 20).fill()

    // Pencere bölgeleri
    rgb(32, 40, 96).setFill()
    rounded(CGRect(x: 238, y: 358, width: 504, height: 314), 26).fill()
    rgb(64, 156, 255).setFill()
    rounded(CGRect(x: 260, y: 380, width: 224, height: 270), 18).fill()
    rgb(120, 190, 255, 0.55).setFill()
    rounded(CGRect(x: 496, y: 521, width: 224, height: 129), 18).fill()
    rounded(CGRect(x: 496, y: 380, width: 224, height: 129), 18).fill()

    // Güneş (parlaklık)
    let c = CGPoint(x: 372, y: 515)
    rgb(255, 214, 82).setFill()
    NSBezierPath(ovalIn: CGRect(x: c.x - 40, y: c.y - 40, width: 80, height: 80)).fill()
    rgb(255, 214, 82).setStroke()
    for i in 0..<8 {
        let a = CGFloat(i) * .pi / 4
        let ray = NSBezierPath()
        ray.lineWidth = 16
        ray.lineCapStyle = .round
        ray.move(to: CGPoint(x: c.x + cos(a) * 60, y: c.y + sin(a) * 60))
        ray.line(to: CGPoint(x: c.x + cos(a) * 82, y: c.y + sin(a) * 82))
        ray.stroke()
    }
}

func png(_ size: Int, to url: URL) throws {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: url)
}

let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try png(base, to: set.appendingPathComponent("icon_\(base)x\(base).png"))
    try png(base * 2, to: set.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
if let preview = CommandLine.arguments.dropFirst().first { try png(512, to: URL(fileURLWithPath: preview)) }
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try tool.run()
tool.waitUntilExit()
exit(tool.terminationStatus)
