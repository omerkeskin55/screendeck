import XCTest
import CoreGraphics
@testable import DisplayKit

/// Gerçek ekranlara dokunur; yalnızca `EKRAN_HW=1` ile çalışır. Yazdığı değerleri geri alır.
final class HardwareSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["EKRAN_HW"] == "1", "EKRAN_HW=1 ile çalıştır")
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
