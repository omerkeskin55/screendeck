import AppKit
import ApplicationServices
import DisplayKit

extension AppModel {
    /// Menü çubuğunda gösterilen izin durumu için yoklama; izin verilince tuş yakalama başlar.
    func startKeyHandling() {
        accessibilityGranted = AXIsProcessTrusted()
        if accessibilityGranted { keyTap.install() }
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self else { return }
            let trusted = AXIsProcessTrusted()
            if trusted != self.accessibilityGranted { self.accessibilityGranted = trusted }
            if trusted { self.keyTap.install() } else if self.keyTap.isInstalled { self.keyTap.remove() }
        }
    }

    func requestAccessibility() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    /// `true` dönerse tuş yutulur.
    func handleMediaKey(_ key: MediaKey) -> Bool {
        guard store.keysEnabled else { return false }
        let audioName = AudioOutput.defaultDeviceName()
        let audioDisplay = displays.first { $0.name == audioName && $0.supported.contains(.volume) }
        switch routeKey(key, cursorDisplay: ref(displayUnderCursor()), audioOutputDisplay: ref(audioDisplay)) {
        case .passThrough:
            return false
        case .adjust(let displayKey, let control, let direction):
            guard let d = displays.first(where: { $0.identity.key == displayKey }), let v = d.values[control] else { return false }
            userSet(control, v.current + direction * stepSize(max: v.max), on: d)
            return true
        case .toggleMute(let displayKey):
            guard let d = displays.first(where: { $0.identity.key == displayKey }), let v = d.values[.volume] else { return false }
            if let previous = mutedVolumes.removeValue(forKey: displayKey) {
                userSet(.volume, previous, on: d)
            } else {
                mutedVolumes[displayKey] = v.current
                userSet(.volume, 0, on: d)
            }
            return true
        }
    }

    private func ref(_ d: DisplayController?) -> DisplayRef? {
        d.map { DisplayRef(key: $0.identity.key, isBuiltIn: $0.isBuiltIn, supported: $0.supported) }
    }

    private func displayUnderCursor() -> DisplayController? {
        let location = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(location, $0.frame, false) }),
              let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
        let id = number.uint32Value
        let key = DisplayIdentity(vendor: CGDisplayVendorNumber(id), model: CGDisplayModelNumber(id),
                                  serial: CGDisplaySerialNumber(id)).key
        return displays.first { $0.identity.key == key }
    }
}
