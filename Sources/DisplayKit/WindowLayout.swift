import CoreGraphics

/// Kullanılabilir alanın (menü çubuğu ve Dock hariç) yüzdesi olarak dikdörtgen; orijin sol üsttür.
public struct UnitRect: Codable, Equatable {
    public var x, y, width, height: Double
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
}

/// Kısayollarla uygulanan hazır yerleşimler.
public enum Snap: String, CaseIterable, Codable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
    case maximize, center

    public var unit: UnitRect {
        let t = 1.0 / 3.0
        switch self {
        case .leftHalf: return UnitRect(x: 0, y: 0, width: 0.5, height: 1)
        case .rightHalf: return UnitRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .topHalf: return UnitRect(x: 0, y: 0, width: 1, height: 0.5)
        case .bottomHalf: return UnitRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .topLeft: return UnitRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRight: return UnitRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeft: return UnitRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight: return UnitRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .leftThird: return UnitRect(x: 0, y: 0, width: t, height: 1)
        case .centerThird: return UnitRect(x: t, y: 0, width: t, height: 1)
        case .rightThird: return UnitRect(x: 2 * t, y: 0, width: t, height: 1)
        case .leftTwoThirds: return UnitRect(x: 0, y: 0, width: 2 * t, height: 1)
        case .rightTwoThirds: return UnitRect(x: t, y: 0, width: 2 * t, height: 1)
        case .maximize: return UnitRect(x: 0, y: 0, width: 1, height: 1)
        case .center: return UnitRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        }
    }
}

/// Kenarlar tam piksele yuvarlanır; böylece komşu bölgeler arasında boşluk ya da çakışma kalmaz.
public func windowFrame(for unit: UnitRect, in area: CGRect) -> CGRect {
    let left = area.minX + (unit.x * area.width).rounded()
    let right = area.minX + ((unit.x + unit.width) * area.width).rounded()
    let top = area.minY + (unit.y * area.height).rounded()
    let bottom = area.minY + ((unit.y + unit.height) * area.height).rounded()
    return CGRect(x: left, y: top, width: right - left, height: bottom - top)
}

public func windowFrame(for snap: Snap, in area: CGRect) -> CGRect { windowFrame(for: snap.unit, in: area) }

/// `NSScreen.visibleFrame` alt-sol orijinlidir; pencere API'si sol-üst orijin kullanır.
public func topLeftFrame(fromVisibleFrame v: CGRect, primaryHeight: CGFloat) -> CGRect {
    CGRect(x: v.minX, y: primaryHeight - v.maxY, width: v.width, height: v.height)
}

/// Sürüklerken gösterilen bölge düzenleri.
public enum ZoneLayout: String, CaseIterable, Codable {
    case twoColumns, threeColumns, grid, wideLeft

    public var zones: [UnitRect] {
        let t = 1.0 / 3.0
        switch self {
        case .twoColumns:
            return [UnitRect(x: 0, y: 0, width: 0.5, height: 1), UnitRect(x: 0.5, y: 0, width: 0.5, height: 1)]
        case .threeColumns:
            return [UnitRect(x: 0, y: 0, width: t, height: 1), UnitRect(x: t, y: 0, width: t, height: 1),
                    UnitRect(x: 2 * t, y: 0, width: t, height: 1)]
        case .grid:
            return [UnitRect(x: 0, y: 0, width: 0.5, height: 0.5), UnitRect(x: 0.5, y: 0, width: 0.5, height: 0.5),
                    UnitRect(x: 0, y: 0.5, width: 0.5, height: 0.5), UnitRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)]
        case .wideLeft:
            return [UnitRect(x: 0, y: 0, width: 0.7, height: 1), UnitRect(x: 0.7, y: 0, width: 0.3, height: 1)]
        }
    }

    public var title: String {
        switch self {
        case .twoColumns: return "İki sütun"
        case .threeColumns: return "Üç sütun"
        case .grid: return "2×2"
        case .wideLeft: return "%70 / %30"
        }
    }
}

public func zoneIndex(at point: CGPoint, in area: CGRect, zones: [UnitRect]) -> Int? {
    zones.firstIndex { windowFrame(for: $0, in: area).contains(point) }
}

/// Pencereyi bir sonraki ekrana taşırken sıradaki ekran anahtarı; tek ekranda `nil`.
public func nextDisplayKey(after key: String, keys: [String]) -> String? {
    guard keys.count >= 2 else { return nil }
    let i = keys.firstIndex(of: key) ?? -1
    return keys[(i + 1) % keys.count]
}

/// Pencereyi başka bir ekrana taşırken konumunu ve boyutunu alanın yüzdesi olarak korur.
public func relocated(_ frame: CGRect, from: CGRect, to: CGRect) -> CGRect {
    guard from.width > 0, from.height > 0 else { return to }
    let unit = UnitRect(x: Double((frame.minX - from.minX) / from.width), y: Double((frame.minY - from.minY) / from.height),
                        width: Double(frame.width / from.width), height: Double(frame.height / from.height))
    return windowFrame(for: unit, in: to)
}

/// Pencere sürüklenirken imleç ekran kenarına ya da köşesine gelince uygulanacak yerleşim (Rectangle gibi):
/// sol/sağ kenar yarım, üst kenar tam ekran, köşeler çeyrek. Alt kenar Dock'a denk geldiği için tetiklenmez;
/// başka bir ekrana bitişik kenar da tetiklenmez (imleç oradan geçer).
public func edgeSnap(cursor: CGPoint, screen: CGRect, allScreens: [CGRect],
                     margin: CGFloat = 5, corner: CGFloat = 40) -> Snap? {
    func shared(_ probe: CGPoint) -> Bool { allScreens.contains { $0 != screen && $0.contains(probe) } }
    let left = cursor.x <= screen.minX + margin && !shared(CGPoint(x: screen.minX - 10, y: cursor.y))
    let right = cursor.x >= screen.maxX - margin - 1 && !shared(CGPoint(x: screen.maxX + 10, y: cursor.y))
    let top = cursor.y <= screen.minY + margin && !shared(CGPoint(x: cursor.x, y: screen.minY - 10))
    let bottom = cursor.y >= screen.maxY - margin - 1 && !shared(CGPoint(x: cursor.x, y: screen.maxY + 10))
    let inTopBand = cursor.y <= screen.minY + corner
    let inBottomBand = cursor.y >= screen.maxY - corner - 1
    let inLeftBand = cursor.x <= screen.minX + corner
    let inRightBand = cursor.x >= screen.maxX - corner - 1

    if left && inTopBand || top && inLeftBand { return .topLeft }
    if right && inTopBand || top && inRightBand { return .topRight }
    if left && inBottomBand || bottom && inLeftBand { return .bottomLeft }
    if right && inBottomBand || bottom && inRightBand { return .bottomRight }
    if left { return .leftHalf }
    if right { return .rightHalf }
    if top { return .maximize }
    return nil
}
