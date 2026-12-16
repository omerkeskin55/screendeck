import AppKit

/// Menü çubuğu simgesi: uygulama ikonunun tek renkli hali (ekran, pencere bölgeleri, güneş).
/// Şablon görüntü olduğu için macOS açık/koyu menü çubuğuna göre kendisi boyar.
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
            NSColor.black.set()
            // Ekran çerçevesi ve ayak
            let frame = NSBezierPath(roundedRect: NSRect(x: 0.75, y: 3.75, width: 18.5, height: 11.5), xRadius: 2.5, yRadius: 2.5)
            frame.lineWidth = 1.5
            frame.stroke()
            NSBezierPath(rect: NSRect(x: 9, y: 1.5, width: 2, height: 2)).fill()
            NSBezierPath(roundedRect: NSRect(x: 6, y: 0.5, width: 8, height: 1.5), xRadius: 0.75, yRadius: 0.75).fill()
            // Güneş (sol bölge)
            NSBezierPath(ovalIn: NSRect(x: 4, y: 7.5, width: 4, height: 4)).fill()
            // Sağdaki iki pencere bölgesi
            NSBezierPath(roundedRect: NSRect(x: 11, y: 10, width: 6, height: 3), xRadius: 1, yRadius: 1).fill()
            NSBezierPath(roundedRect: NSRect(x: 11, y: 6, width: 6, height: 3), xRadius: 1, yRadius: 1).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "ScreenDeck"
        return image
    }()
}
