import XCTest
@testable import DisplayKit

final class WindowLayoutTests: XCTestCase {
    private let area = CGRect(x: 100, y: 50, width: 1000, height: 800)

    func testHalvesQuartersAndMaximize() {
        XCTAssertEqual(windowFrame(for: .leftHalf, in: area), CGRect(x: 100, y: 50, width: 500, height: 800))
        XCTAssertEqual(windowFrame(for: .rightHalf, in: area), CGRect(x: 600, y: 50, width: 500, height: 800))
        XCTAssertEqual(windowFrame(for: .topHalf, in: area), CGRect(x: 100, y: 50, width: 1000, height: 400))
        XCTAssertEqual(windowFrame(for: .bottomRight, in: area), CGRect(x: 600, y: 450, width: 500, height: 400))
        XCTAssertEqual(windowFrame(for: .maximize, in: area), area)
    }

    func testThirdsTileTheWholeWidthWithoutGaps() {
        let odd = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let l = windowFrame(for: .leftThird, in: odd)
        let c = windowFrame(for: .centerThird, in: odd)
        let r = windowFrame(for: .rightThird, in: odd)
        XCTAssertEqual(l.maxX, c.minX)
        XCTAssertEqual(c.maxX, r.minX)
        XCTAssertEqual(r.maxX, odd.maxX)
        XCTAssertEqual(windowFrame(for: .rightTwoThirds, in: odd).maxX, odd.maxX)
    }

    func testCenterIsSixtyPercentAndCentered() {
        let f = windowFrame(for: .center, in: area)
        XCTAssertEqual(f.width, 600); XCTAssertEqual(f.height, 480)
        XCTAssertEqual(f.midX, area.midX); XCTAssertEqual(f.midY, area.midY)
    }

    func testCustomUnitRectIsPercentOfArea() {
        let f = windowFrame(for: UnitRect(x: 0, y: 0, width: 0.7, height: 1), in: area)
        XCTAssertEqual(f, CGRect(x: 100, y: 50, width: 700, height: 800))
    }

    func testVisibleFrameConvertsFromBottomLeftToTopLeftOrigin() {
        // Birincil ekran 1000 yüksek; menü çubuğu 25, Dock alttan 75: görünür alan y=75..., yükseklik 900.
        let visible = CGRect(x: 0, y: 75, width: 1600, height: 900)   // NSScreen: alt-sol orijin
        XCTAssertEqual(topLeftFrame(fromVisibleFrame: visible, primaryHeight: 1000),
                       CGRect(x: 0, y: 25, width: 1600, height: 900))
    }

    func testZoneLayoutsCoverTheScreen() {
        for layout in ZoneLayout.allCases {
            let area = layout.zones.reduce(0.0) { $0 + $1.width * $1.height }
            XCTAssertEqual(area, 1.0, accuracy: 0.0001, "\(layout) bölgeleri ekranı tam kaplamalı")
        }
        XCTAssertEqual(ZoneLayout.threeColumns.zones.count, 3)
        XCTAssertEqual(ZoneLayout.grid.zones.count, 4)
    }

    func testZoneIndexFindsZoneUnderPointAndNilOutside() {
        let zones = ZoneLayout.twoColumns.zones
        XCTAssertEqual(zoneIndex(at: CGPoint(x: 200, y: 100), in: area, zones: zones), 0)
        XCTAssertEqual(zoneIndex(at: CGPoint(x: 900, y: 100), in: area, zones: zones), 1)
        XCTAssertNil(zoneIndex(at: CGPoint(x: 5, y: 5), in: area, zones: zones))
    }

    func testNextDisplayWrapsAround() {
        XCTAssertEqual(nextDisplayKey(after: "a", keys: ["a", "b"]), "b")
        XCTAssertEqual(nextDisplayKey(after: "b", keys: ["a", "b"]), "a")
        XCTAssertNil(nextDisplayKey(after: "a", keys: ["a"]))        // tek ekranda taşınacak yer yok
        XCTAssertEqual(nextDisplayKey(after: "zzz", keys: ["a", "b"]), "a")
    }
}

final class WindowSettingsTests: XCTestCase {
    func testWindowSettingsDefaultOnAndPersist() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("win-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"{"values":{},"presets":[],"launchAtLogin":false,"keysEnabled":true}"#.utf8)
            .write(to: dir.appendingPathComponent("state.json"))
        let s = SettingsStore(directory: dir)
        XCTAssertTrue(s.windowKeys)
        XCTAssertTrue(s.dragZones)
        XCTAssertEqual(s.zoneLayout, .twoColumns)

        s.windowKeys = false; s.dragZones = false; s.zoneLayout = .grid
        let r = SettingsStore(directory: dir)
        XCTAssertFalse(r.windowKeys)
        XCTAssertFalse(r.dragZones)
        XCTAssertEqual(r.zoneLayout, .grid)
    }

    func testUnknownZoneLayoutFallsBackInsteadOfCorruptingTheFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("win-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"{"zoneLayout":"gelecekteki-düzen","keysEnabled":false}"#.utf8).write(to: dir.appendingPathComponent("state.json"))
        let s = SettingsStore(directory: dir)
        XCTAssertEqual(s.zoneLayout, .twoColumns)
        XCTAssertFalse(s.keysEnabled)   // dosyanın geri kalanı korunur
    }
}

final class RelocateTests: XCTestCase {
    func testWindowKeepsItsRelativePositionAndSizeOnTheOtherDisplay() {
        let from = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let to = CGRect(x: 1000, y: 0, width: 2000, height: 1000)
        XCTAssertEqual(relocated(CGRect(x: 500, y: 400, width: 250, height: 200), from: from, to: to),
                       CGRect(x: 2000, y: 500, width: 500, height: 250))
    }

    func testDegenerateSourceAreaFallsBackToTheTargetArea() {
        let to = CGRect(x: 10, y: 10, width: 100, height: 100)
        XCTAssertEqual(relocated(CGRect(x: 0, y: 0, width: 10, height: 10), from: .zero, to: to), to)
    }
}

final class EdgeSnapTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1800, height: 1169)
    private let dell = CGRect(x: 1800, y: -300, width: 2560, height: 1440)

    private func snap(_ x: Double, _ y: Double, others: [CGRect] = []) -> Snap? {
        edgeSnap(cursor: CGPoint(x: x, y: y), screen: screen, allScreens: [screen] + others)
    }

    func testEdgesMapToHalvesAndMaximize() {
        XCTAssertEqual(snap(0, 600), .leftHalf)
        XCTAssertEqual(snap(1799, 600), .rightHalf)
        XCTAssertEqual(snap(900, 0), .maximize)
    }

    func testCornersMapToQuarters() {
        XCTAssertEqual(snap(0, 0), .topLeft)
        XCTAssertEqual(snap(1799, 0), .topRight)
        XCTAssertEqual(snap(0, 1168), .bottomLeft)
        XCTAssertEqual(snap(1799, 1168), .bottomRight)
        XCTAssertEqual(snap(2, 20), .topLeft)          // köşe bölgesi kenardan 40 pikseli kapsar
    }

    func testBottomEdgeAndInteriorDoNothing() {
        XCTAssertNil(snap(900, 1168))                  // Dock bölgesi yanlışlıkla tetiklenmesin
        XCTAssertNil(snap(900, 600))
        XCTAssertNil(snap(30, 600))                    // kenar payı dışında
    }

    func testEdgeSharedWithANeighbouringDisplayDoesNotSnap() {
        // MacBook'un sağ kenarı Dell'e bitişik: imleç buradan geçip gider, yapışma tetiklenmemeli.
        XCTAssertNil(snap(1799, 600, others: [dell]))
        XCTAssertEqual(snap(0, 600, others: [dell]), .leftHalf)   // dış kenar yine çalışır
    }
}

final class EdgeSnapSettingTests: XCTestCase {
    func testEdgeSnapDefaultsOnAndPersists() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("edge-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"{"keysEnabled":true}"#.utf8).write(to: dir.appendingPathComponent("state.json"))
        let s = SettingsStore(directory: dir)
        XCTAssertTrue(s.edgeSnap)
        s.edgeSnap = false
        XCTAssertFalse(SettingsStore(directory: dir).edgeSnap)
    }
}
