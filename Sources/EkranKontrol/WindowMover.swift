import AppKit
import ApplicationServices
import DisplayKit

/// Pencereleri Erişilebilirlik API'siyle okur ve taşır. Koordinatlar sol-üst orijinlidir.
enum WindowMover {
    struct Screen {
        let key: String
        let frame: CGRect   // ekranın tamamı
        let area: CGRect    // menü çubuğu ve Dock hariç
    }

    /// Soldan sağa sıralı ekranlar; "sonraki ekran" bu sıraya göre döner.
    static func screens() -> [Screen] {
        guard let primary = NSScreen.screens.first else { return [] }
        let height = primary.frame.height
        return NSScreen.screens.compactMap { s -> Screen? in
            guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            let id = n.uint32Value
            let key = DisplayIdentity(vendor: CGDisplayVendorNumber(id), model: CGDisplayModelNumber(id),
                                      serial: CGDisplaySerialNumber(id)).key
            return Screen(key: key,
                          frame: topLeftFrame(fromVisibleFrame: s.frame, primaryHeight: height),
                          area: topLeftFrame(fromVisibleFrame: s.visibleFrame, primaryHeight: height))
        }.sorted { $0.frame.minX < $1.frame.minX }
    }

    /// AppKit'in alt-sol imleç konumunu sol-üst orijine çevirir.
    static func cursorLocation() -> CGPoint {
        let p = NSEvent.mouseLocation
        return CGPoint(x: p.x, y: (NSScreen.screens.first?.frame.height ?? 0) - p.y)
    }

    static func focusedWindow() -> AXUIElement? {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    /// İmlecin altındaki pencere (öğeden yukarı doğru pencereye çıkılır).
    static func window(at point: CGPoint) -> AXUIElement? {
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &element) == .success,
              let element else { return nil }
        if role(of: element) == kAXWindowRole as String { return element }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func role(of element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    static func frame(of window: AXUIElement) -> CGRect? {
        var pos: CFTypeRef?, size: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &pos) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &size) == .success,
              let pos, let size else { return nil }
        var p = CGPoint.zero, s = CGSize.zero
        guard AXValueGetValue(pos as! AXValue, .cgPoint, &p), AXValueGetValue(size as! AXValue, .cgSize, &s) else { return nil }
        return CGRect(origin: p, size: s)
    }

    /// Boyut, konum, boyut sırasıyla yazılır: başka ekrana geçerken ilk boyut eski ekranın sınırına takılabilir.
    static func setFrame(_ window: AXUIElement, _ rect: CGRect) {
        var size = rect.size, origin = rect.origin
        guard let sizeValue = AXValueCreate(.cgSize, &size), let posValue = AXValueCreate(.cgPoint, &origin) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, posValue)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
    }

    /// Pencerenin en çok yer kapladığı ekran.
    static func screen(for frame: CGRect) -> Screen? {
        let all = screens()
        let key = activeDisplayKey(windowFrame: frame, cursor: CGPoint(x: frame.midX, y: frame.midY),
                                   displays: all.map { DisplayFrame(key: $0.key, frame: $0.frame) })
        return all.first { $0.key == key }
    }
}
