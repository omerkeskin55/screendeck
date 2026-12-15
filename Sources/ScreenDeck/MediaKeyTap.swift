import AppKit
import ApplicationServices
import DisplayKit

/// Parlaklık/ses/sessiz tuşlarını `CGEventTap` ile yakalar. Erişilebilirlik izni gerekir.
final class MediaKeyTap {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var swallowedKeyCodes = Set<Int>()
    /// `true` dönerse olay yutulur (sistem görmez).
    private let handler: (MediaKey) -> Bool

    init(handler: @escaping (MediaKey) -> Bool) { self.handler = handler }

    var isInstalled: Bool { tap != nil }

    @discardableResult
    func install() -> Bool {
        guard tap == nil, AXIsProcessTrusted() else { return tap != nil }
        let mask = CGEventMask(1 << 14)   // NX_SYSDEFINED
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                return Unmanaged<MediaKeyTap>.fromOpaque(userInfo).takeUnretainedValue().handle(type, event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    func remove() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        source = nil
    }

    private static func mediaKey(for code: Int) -> MediaKey? {
        switch code {
        case 0: return .volumeUp
        case 1: return .volumeDown
        case 2: return .brightnessUp
        case 3: return .brightnessDown
        case 7: return .mute
        default: return nil
        }
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let passThrough = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return passThrough
        }
        guard type.rawValue == 14, let ns = NSEvent(cgEvent: event), ns.subtype.rawValue == 8 else { return passThrough }
        let keyCode = (ns.data1 & 0xFFFF0000) >> 16
        let isDown = ((ns.data1 & 0xFF00) >> 8) == 0xA
        guard let key = Self.mediaKey(for: keyCode) else { return passThrough }
        if !isDown { return swallowedKeyCodes.contains(keyCode) ? nil : passThrough }
        if handler(key) {
            swallowedKeyCodes.insert(keyCode)
            return nil
        }
        swallowedKeyCodes.remove(keyCode)
        return passThrough
    }
}
