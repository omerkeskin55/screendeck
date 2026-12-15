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
