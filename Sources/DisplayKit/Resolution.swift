import CoreGraphics

/// Bir ekran modu. `width`/`height` "görünen" boyuttur (nokta); piksel boyutu büyükse mod HiDPI'dır.
public struct ResolutionMode: Equatable, Identifiable {
    public let id: Int32
    public let width, height, pixelWidth, pixelHeight: Int
    public let refreshRate: Double
    public var isHiDPI: Bool { pixelWidth > width }

    public init(id: Int32, width: Int, height: Int, pixelWidth: Int, pixelHeight: Int, refreshRate: Double) {
        self.id = id
        self.width = width
        self.height = height
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.refreshRate = refreshRate
    }
}

/// Menüde gösterilecek liste: her boyuttan bir mod, büyükten küçüğe. HiDPI modu olan ekranda bulanık
/// (1x) boyutlar gizlenir; yerel çözünürlük ve o anki mod her zaman kalır. Farklı en-boy oranları atlanır.
public func resolutionOptions(_ modes: [ResolutionMode], currentID: Int32?) -> [ResolutionMode] {
    guard let native = modes.max(by: { $0.pixelWidth * $0.pixelHeight < $1.pixelWidth * $1.pixelHeight }) else { return [] }
    let current = modes.first { $0.id == currentID }
    let aspect = Double(native.pixelWidth) / Double(native.pixelHeight)
    let hasHiDPI = modes.contains { $0.isHiDPI }
    let usable = modes.filter { m in
        if m.id == currentID { return true }
        guard abs(Double(m.width) / Double(m.height) - aspect) < 0.02 else { return false }
        return !hasHiDPI || m.isHiDPI || m.pixelWidth == native.pixelWidth
    }
    let rate = current?.refreshRate ?? native.refreshRate
    // Aynı boyutta tercih sırası: o anki mod, HiDPI, o anki yenileme hızına en yakın, en yüksek hız.
    func rank(_ m: ResolutionMode) -> (Int, Int, Double, Double) {
        (m.id == currentID ? 0 : 1, m.isHiDPI ? 0 : 1, abs(m.refreshRate - rate), -m.refreshRate)
    }
    return Dictionary(grouping: usable) { [$0.width, $0.height] }
        .compactMap { $0.value.min { rank($0) < rank($1) } }
        .sorted { ($0.width, $0.height) > ($1.width, $1.height) }
}

/// CoreGraphics üzerinden bir ekranın modlarını okur ve değiştirir.
public enum DisplayModes {
    public static func displayID(for identity: DisplayIdentity) -> CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        return ids.prefix(Int(count)).first {
            DisplayIdentity(vendor: CGDisplayVendorNumber($0), model: CGDisplayModelNumber($0),
                            serial: CGDisplaySerialNumber($0)) == identity
        }
    }

    public static func options(for display: CGDirectDisplayID) -> (modes: [ResolutionMode], currentID: Int32?) {
        let currentID = CGDisplayCopyDisplayMode(display)?.ioDisplayModeID
        let modes = cgModes(display).map {
            ResolutionMode(id: $0.ioDisplayModeID, width: $0.width, height: $0.height,
                           pixelWidth: $0.pixelWidth, pixelHeight: $0.pixelHeight, refreshRate: $0.refreshRate)
        }
        return (resolutionOptions(modes, currentID: currentID), currentID)
    }

    /// Sistem Ayarları'ndaki gibi kalıcı uygular. Başarısızsa `false`, ekran eski modda kalır.
    @discardableResult
    public static func apply(_ id: Int32, to display: CGDirectDisplayID) -> Bool {
        guard let mode = cgModes(display).first(where: { $0.ioDisplayModeID == id }) else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return false }
        guard CGConfigureDisplayWithDisplayMode(config, display, mode, nil) == .success else {
            CGCancelDisplayConfiguration(config)
            return false
        }
        return CGCompleteDisplayConfiguration(config, .permanently) == .success
    }

    /// HiDPI modları yalnızca bu seçenekle listelenir; masaüstünde kullanılamayan modlar elenir.
    private static func cgModes(_ display: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        let all = CGDisplayCopyAllDisplayModes(display, options) as? [CGDisplayMode] ?? []
        return all.filter { $0.isUsableForDesktopGUI() }
    }
}
