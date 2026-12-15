import XCTest
@testable import DisplayKit

/// Giriş kaynağı olan sahte arka uç; yazılanları kaydeder.
final class FakeInputBackend: DisplayBackend, InputSourceBackend {
    var supported: Set<Control> = [.brightness]
    var input: Int? = 0x0F
    var failWrites = false
    var writes: [Int] = []
    func read(_ c: Control) throws -> ControlValue { ControlValue(current: 50, max: 100) }
    func write(_ c: Control, _ value: Int) throws {}
    func readInput() throws -> Int {
        guard let input else { throw DDCError.unsupported }
        return input
    }
    func writeInput(_ value: Int) throws {
        writes.append(value)
        if failWrites { throw DDCError.transport(-1) }
        input = value
    }
}

final class InputSourceTests: XCTestCase {
    func testInputSourceIsVCP0x60AndSetRequestCarriesTheValue() {
        XCTAssertEqual(VCP.inputSource.rawValue, 0x60)
        XCTAssertEqual(DDCProtocol.setRequest(0x60, value: 0x11).prefix(5), [0x84, 0x03, 0x60, 0x00, 0x11])
    }

    func testKnownInputsHaveStableCodesAndTitles() {
        XCTAssertEqual(InputSource.displayPort1.rawValue, 0x0F)
        XCTAssertEqual(InputSource.hdmi1.rawValue, 0x11)
        XCTAssertEqual(InputSource.usbC.rawValue, 0x1B)
        XCTAssertEqual(InputSource.title(forCode: 0x0F), "DisplayPort 1")
        XCTAssertEqual(InputSource.title(forCode: 0x55), "Giriş 0x55")
    }

    func testDDCBackendReadsAndWritesTheInputSource() throws {
        let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x60, 0x00, 0x00, 0x1B, 0x00, 0x0F, 0x00]
        let t = FakeTransport(replies: [.success(reply)])
        let backend = DDCBackend(device: DDCDevice(transport: t, sleep: { _ in }))
        XCTAssertEqual(try backend.readInput(), 0x0F)
        try backend.writeInput(0x11)
        XCTAssertTrue(t.events.contains(.write(DDCProtocol.setRequest(0x60, value: 0x11))))
    }

    func testInputCodeIsTheLowByteOnly() throws {
        // Dell gerçekte 0x1B1B döndürür (USB-C): üst bayt aynı kodun tekrarıdır, kod alt baytta.
        let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x60, 0x00, 0x00, 0x1B, 0x1B, 0x1B, 0x00]
        let backend = DDCBackend(device: DDCDevice(transport: FakeTransport(replies: [.success(reply)]), sleep: { _ in }))
        XCTAssertEqual(try backend.readInput(), 0x1B)
        XCTAssertEqual(InputSource.title(forCode: 0x1B), "USB-C")
    }

    private func make(_ backend: FakeInputBackend) -> (DisplayController, ManualScheduler) {
        let s = ManualScheduler()
        let c = DisplayController(identity: DisplayIdentity(vendor: 1, model: 2, serial: 3), name: "T",
                                  isBuiltIn: false, backends: [backend], scheduler: s)
        c.refresh()
        return (c, s)
    }

    func testRefreshReadsTheCurrentInput() {
        let (c, _) = make(FakeInputBackend())
        XCTAssertEqual(c.inputSource, 0x0F)
    }

    func testDisplayWithoutInputSupportHasNoInput() {
        let b = FakeInputBackend()
        b.input = nil
        let (c, _) = make(b)
        XCTAssertNil(c.inputSource)
        c.setInputSource(0x11)
        XCTAssertTrue(b.writes.isEmpty, "desteklemeyen ekrana giriş yazılmaz")
    }

    func testSettingInputWritesOnceAfterSpacingAndUpdatesValue() {
        let b = FakeInputBackend()
        let (c, s) = make(b)
        c.setInputSource(0x11)
        XCTAssertTrue(b.writes.isEmpty)
        s.advance(by: 100)
        XCTAssertEqual(b.writes, [0x11])
        XCTAssertEqual(c.inputSource, 0x11)
    }

    func testFailedInputWriteMarksDisplayUnresponsiveAfterThreeAttempts() {
        let b = FakeInputBackend()
        b.failWrites = true
        let (c, s) = make(b)
        c.setInputSource(0x11)
        s.advance(by: 100)
        XCTAssertEqual(b.writes.count, 3)
        XCTAssertEqual(c.status, .unresponsive)
    }

    func testInputIsNotPartOfPresetsOrStoredControls() {
        XCTAssertFalse(Control.allCases.map(\.rawValue).contains("inputSource"),
                       "giriş Control olursa ön ayar ve geri yükleme girişi kendiliğinden değiştirir")
    }
}
