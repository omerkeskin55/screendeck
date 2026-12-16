import XCTest
import CoreGraphics
@testable import DisplayKit

/// Gerçek ekranlara dokunur; yalnızca `SCREENDECK_HW=1` ile çalışır. Yazdığı değerleri geri alır.
final class HardwareSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "SCREENDECK_HW=1 ile çalıştır")
    }

    func testExternalDDCReadsBrightnessContrastVolume() throws {
        let services = IOAVServiceTransport.externalServices()
        let transport = try XCTUnwrap(services.first, "harici DDC servisi yok")
        let backend = DDCBackend(device: DDCDevice(transport: transport))
        for c in [Control.brightness, .contrast, .volume] {
            let v = try backend.read(c)
            print("HW external \(c): \(v)")
            XCTAssertGreaterThan(v.max, 0)
        }
    }

    func testBuiltInReadsAndRoundTripsBrightness() throws {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var n: UInt32 = 0
        CGGetOnlineDisplayList(8, &ids, &n)
        let id = try XCTUnwrap(ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) != 0 })
        let backend = BuiltInBackend(displayID: id)
        XCTAssertEqual(backend.supported, [.brightness])
        let original = try backend.read(.brightness)
        print("HW builtin brightness: \(original)")
        try backend.write(.brightness, original.current - 3)
        let changed = try backend.read(.brightness)
        try backend.write(.brightness, original.current)
        let restored = try backend.read(.brightness)
        print("HW builtin changed=\(changed.current) restored=\(restored.current)")
        XCTAssertEqual(changed.current, original.current - 3, accuracy: 1)
        XCTAssertEqual(restored.current, original.current, accuracy: 1)
    }
}

private func XCTAssertEqual(_ a: Int, _ b: Int, accuracy: Int, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertLessThanOrEqual(abs(a - b), accuracy, "\(a) vs \(b)", file: file, line: line)
}

final class HardwareDimTests: XCTestCase {
    func testSoftDimChangesGammaTableAndRestores() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "SCREENDECK_HW=1 ile çalıştır")
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var n: UInt32 = 0
        CGGetOnlineDisplayList(8, &ids, &n)
        let id = try XCTUnwrap(ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) == 0 }, "harici ekran yok")
        func lastRed() -> Float {
            var r = [CGGammaValue](repeating: 0, count: 256), g = r, b = r
            var count: UInt32 = 0
            CGGetDisplayTransferByTable(id, 256, &r, &g, &b, &count)
            return r[Int(count) - 1]
        }
        let backend = SoftwareDimBackend(displayID: id)
        try backend.write(.softDim, 40)
        XCTAssertEqual(lastRed(), 0.6, accuracy: 0.02)
        XCTAssertEqual(try backend.read(.softDim), ControlValue(current: 40, max: 80))
        SoftwareDimBackend.restoreAll()
        XCTAssertEqual(lastRed(), 1.0, accuracy: 0.02)
        try backend.write(.softDim, 0)
        XCTAssertEqual(lastRed(), 1.0, accuracy: 0.02)
        SoftwareDimBackend.restoreAll()
    }
}

final class HardwareCatalogTests: XCTestCase {
    func testDiscoverFindsBuiltInAndDell() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "SCREENDECK_HW=1 ile çalıştır")
        let found = DisplayCatalog.discover()
        for c in found { print("HW catalog: \(c.name) builtin=\(c.isBuiltIn) key=\(c.identity.key) supported=\(c.supported.map(\.rawValue).sorted()) status=\(c.status)") }
        XCTAssertEqual(found.filter(\.isBuiltIn).first?.supported, [.brightness, .softDim])
        let external = try XCTUnwrap(found.first { !$0.isBuiltIn })
        XCTAssertEqual(external.supported, [.brightness, .contrast, .volume, .softDim])
        XCTAssertEqual(external.status, .ok)
    }
}

final class HardwareInputTests: XCTestCase {
    /// Yalnızca okur: girişi değiştirmek Dell'i bu Mac'ten koparabilir, bu yüzden yazma burada denenmez.
    func testDellReportsItsCurrentInputWithoutWriting() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "SCREENDECK_HW=1 ile çalıştır")
        let dell = try XCTUnwrap(DisplayCatalog.discover().first { !$0.isBuiltIn })
        print("HW input: \(dell.inputSource.map { String(format: "0x%02X", $0) } ?? "nil") -> \(dell.inputSource.map(InputSource.title(forCode:)) ?? "okunamadı")")
        XCTAssertEqual(dell.status, .ok)
    }

    /// Yazma yolu, zaten aktif olan girişin kendisiyle denenir: ekranda hiçbir şey değişmemeli.
    func testWritingTheActiveInputBackIsHarmless() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "SCREENDECK_HW=1 ile çalıştır")
        let dell = try XCTUnwrap(DisplayCatalog.discover().first { !$0.isBuiltIn })
        let active = try XCTUnwrap(dell.inputSource)
        dell.setInputSource(active)
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertEqual(dell.status, .ok)
        XCTAssertEqual(dell.inputSource, active)
        dell.refresh()
        XCTAssertEqual(dell.inputSource, active, "ekran hâlâ aynı girişi bildiriyor")
    }
}

final class HardwareControllerTests: XCTestCase {
    func testDellControllerWritesAndRestores() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "SCREENDECK_HW=1 ile çalıştır")
        let dell = try XCTUnwrap(DisplayCatalog.discover().first { !$0.isBuiltIn })
        let before = (b: try XCTUnwrap(dell.values[.brightness]).current, v: try XCTUnwrap(dell.values[.volume]).current)
        dell.set(.brightness, before.b - 10)
        dell.set(.volume, before.v + 2)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(dell.status, .ok)
        XCTAssertEqual(dell.values[.brightness]?.current, before.b - 10)
        XCTAssertEqual(dell.values[.volume]?.current, before.v + 2)
        print("HW controller after change: brightness=\(dell.values[.brightness]!.current) volume=\(dell.values[.volume]!.current)")
        dell.set(.brightness, before.b)
        dell.set(.volume, before.v)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(dell.values[.brightness]?.current, before.b)
        XCTAssertEqual(dell.values[.volume]?.current, before.v)
        // Ekrandan taze okuma: yazılan değerler gerçekten donanımda.
        dell.refresh()
        XCTAssertEqual(dell.values[.brightness]?.current, before.b)
        XCTAssertEqual(dell.values[.volume]?.current, before.v)
        print("HW controller restored: brightness=\(before.b) volume=\(before.v)")
    }
}

final class HardwareAppearanceTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "SCREENDECK_HW=1 ile çalıştır")
    }

    private func roundTrip(_ control: AppearanceControl, name: String) throws {
        XCTAssertTrue(control.isSupported, "\(name) desteklenmiyor")
        let before = try XCTUnwrap(control.isEnabled(), "\(name) durumu okunamadı")
        defer { control.setEnabled(before) }
        XCTAssertTrue(control.setEnabled(!before), "\(name) değişmedi")
        XCTAssertEqual(control.isEnabled(), !before)
        XCTAssertTrue(control.setEnabled(before))
        XCTAssertEqual(control.isEnabled(), before)
        print("HW \(name): başlangıç=\(before), değiştirildi ve geri alındı")
    }

    func testTrueToneReadsTogglesAndRestores() throws { try roundTrip(TrueToneControl(), name: "True Tone") }
    func testNightShiftReadsTogglesAndRestores() throws { try roundTrip(NightShiftControl(), name: "Night Shift") }

    /// Kayıt amaçlı: Night Shift açılıp kapanınca Dell'deki ekstra kısma (gama) korunuyor mu?
    func testSoftDimSurvivesNightShiftToggle() throws {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var n: UInt32 = 0
        CGGetOnlineDisplayList(8, &ids, &n)
        let id = try XCTUnwrap(ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) == 0 }, "harici ekran yok")
        func lastRed() -> Float {
            var r = [CGGammaValue](repeating: 0, count: 256), g = r, b = r
            var count: UInt32 = 0
            CGGetDisplayTransferByTable(id, 256, &r, &g, &b, &count)
            return r[Int(count) - 1]
        }
        let ns = NightShiftControl()
        let original = try XCTUnwrap(ns.isEnabled())
        let dim = SoftwareDimBackend(displayID: id)
        defer { ns.setEnabled(original); try? dim.write(.softDim, 0); SoftwareDimBackend.restoreAll() }
        try dim.write(.softDim, 40)
        print("HW dim+nightshift: dim=40 night=\(original) lastRed=\(lastRed())")
        ns.setEnabled(!original)
        Thread.sleep(forTimeInterval: 2)
        print("HW dim+nightshift: dim=40 night=\(!original) lastRed=\(lastRed())")
        ns.setEnabled(original)
        Thread.sleep(forTimeInterval: 2)
        print("HW dim+nightshift: dim=40 night=\(original) (geri) lastRed=\(lastRed())")
    }
}

/// Yalnızca okur; hiçbir ekranın çözünürlüğünü değiştirmez.
final class HardwareResolutionTests: XCTestCase {
    func testEveryOnlineDisplayListsItsCurrentMode() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENDECK_HW"] == "1", "gerçek ekran gerekir")
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        for id in ids.prefix(Int(count)) {
            let result = DisplayModes.options(for: id)
            print("HW modes \(id) current=\(result.currentID ?? -1): " +
                  result.modes.map { "\($0.width)x\($0.height)\($0.isHiDPI ? "" : "(1x)")\($0.id == result.currentID ? "*" : "")" }.joined(separator: " "))
            XCTAssertTrue(result.modes.contains { $0.id == result.currentID })
        }
    }
}
