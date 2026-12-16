import AppKit
import ApplicationServices
import DisplayKit

extension AppModel {
    /// İzin durumu değişince macOS bir bildirim gönderir; bu yüzden sürekli yoklamaya gerek yok.
    /// Bildirim kaçarsa diye seyrek bir yoklama yedek olarak kalır.
    func startKeyHandling() {
        evaluateAccessibility()
        // İzin yoksa açılışta macOS'un kendi penceresiyle istenir; menüyü açıp düğme aramak gerekmez.
        if !accessibilityGranted { requestAccessibility() }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"), object: nil, queue: .main) { [weak self] _ in
            // İzin kaydı bildirimden kısa süre sonra güncellenir.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self?.evaluateAccessibility() }
        }
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.evaluateAccessibility() }
        timer.tolerance = 20
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    func evaluateAccessibility() {
        let trusted = AXIsProcessTrusted()
        if trusted != accessibilityGranted { accessibilityGranted = trusted }
        if trusted { keyTap.install() } else if keyTap.isInstalled { keyTap.remove() }
    }

    func requestAccessibility() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    /// `true` dönerse tuş yutulur.
    func handleMediaKey(_ key: MediaKey) -> Bool {
        guard store.keysEnabled else { return false }
        let audioName = AudioOutput.defaultDeviceName()
        let audioDisplay = displays.first { $0.name == audioName && $0.supported.contains(.volume) }
        switch routeKey(key, cursorDisplay: ref(activeDisplay()), audioOutputDisplay: ref(audioDisplay)) {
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

    /// Klavye tuşlarının ayarlayacağı ekran: odaklı pencerenin ekranı, yoksa imlecin ekranı.
    private func activeDisplay() -> DisplayController? {
        let key = activeDisplayKey(windowFrame: frontmostWindowFrame(), cursor: CGEvent(source: nil)?.location,
                                   displays: displayFrames())
        return displays.first { $0.identity.key == key }
    }

    /// Çevrimiçi ekranların küresel koordinatlardaki çerçeveleri, denetleyici anahtarlarıyla.
    private func displayFrames() -> [DisplayFrame] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        return ids.prefix(Int(count)).map { id in
            DisplayFrame(key: DisplayIdentity(vendor: CGDisplayVendorNumber(id), model: CGDisplayModelNumber(id),
                                              serial: CGDisplaySerialNumber(id)).key,
                         frame: CGDisplayBounds(id))
        }
    }

    /// Öndeki uygulamanın en üstteki normal penceresinin çerçevesi (pencere listesi önden arkaya sıralıdır).
    /// Çerçeve için Ekran Kaydı izni gerekmez.
    private func frontmostWindowFrame() -> CGRect? {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return nil }
        for w in list {
            guard (w[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (w[kCGWindowLayer as String] as? Int) == 0,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: dict as CFDictionary),
                  rect.width >= 50, rect.height >= 50 else { continue }
            return rect
        }
        return nil
    }
}
