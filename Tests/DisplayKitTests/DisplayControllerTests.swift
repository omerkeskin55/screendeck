import XCTest
@testable import DisplayKit

final class DisplayControllerTests: XCTestCase {
    private var scheduler: ManualScheduler!
    private var backend: FakeBackend!
    private var controller: DisplayController!

    private func make(maxes: [Control: Int] = [:]) {
        scheduler = ManualScheduler()
        let s = scheduler!
        backend = FakeBackend(maxes: maxes, clock: { s.now })
        controller = DisplayController(identity: DisplayIdentity(vendor: 1, model: 2, serial: 3),
                                       name: "Test", isBuiltIn: false,
                                       backends: [backend], scheduler: scheduler)
        controller.refresh()
    }

    func testRapidSetsCoalesceToLastValue() {
        make()
        for i in 0..<20 { controller.set(.brightness, i) }
        scheduler.advance(by: 99)
        XCTAssertTrue(backend.attempts.isEmpty)
        scheduler.advance(by: 1)
        XCTAssertEqual(backend.attempts.map { $0.value }, [19])
        XCTAssertEqual(controller.values[.brightness]?.current, 19)
    }

    func testWritesAreSpacedAtLeast100ms() {
        make()
        controller.set(.brightness, 30)
        controller.set(.contrast, 40)
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.attempts.count, 1)
        scheduler.advance(by: 99)
        XCTAssertEqual(backend.attempts.count, 1)
        scheduler.advance(by: 1)
        XCTAssertEqual(backend.attempts.count, 2)
        XCTAssertGreaterThanOrEqual(backend.attempts[1].time - backend.attempts[0].time, 100)
    }

    func testValueIsClampedToDisplayMax() {
        make(maxes: [.volume: 60])
        controller.set(.volume, 90)
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.attempts.map { $0.value }, [60])
        controller.set(.volume, -5)
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.attempts.last?.value, 0)
    }

    func testMismatchedReadbackRetriesThreeTimesThenUnresponsive() {
        make()
        backend.ignoreWrites = true
        controller.set(.brightness, 80)
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.attempts.count, 3)
        XCTAssertEqual(controller.status, .unresponsive)
    }

    func testReadbackWithinOneIsAccepted() {
        make()
        backend.readbackOffset = -1
        controller.set(.brightness, 80)
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.attempts.count, 1)
        XCTAssertEqual(controller.status, .ok)
    }

    func testBackendErrorMarksUnresponsiveAndDropsQueue() {
        make()
        backend.failing = true
        controller.set(.brightness, 10)
        controller.set(.contrast, 20)
        controller.set(.volume, 30)
        scheduler.advance(by: 1000)
        XCTAssertEqual(backend.attempts.count, 3, "başarısız komut 3 kez denenir, sonra kuyruk boşalır")
        XCTAssertEqual(controller.status, .unresponsive)
    }

    func testDisplayRemovedWhileQueuedDoesNotCrash() {
        make()
        controller.set(.brightness, 10)
        controller.set(.contrast, 20)
        backend.failing = true          // ekran çıkarıldı
        scheduler.advance(by: 500)
        controller.set(.volume, 5)      // çıkarıldıktan sonra gelen yazma
        scheduler.advance(by: 500)
        XCTAssertEqual(controller.status, .unresponsive)
        XCTAssertEqual(backend.attempts.count, 3)
    }

    func testRetryRecoversAfterUnresponsive() {
        make()
        backend.failing = true
        controller.set(.brightness, 10)
        scheduler.advance(by: 100)
        XCTAssertEqual(controller.status, .unresponsive)
        backend.failing = false
        controller.retry()
        XCTAssertEqual(controller.status, .ok)
        controller.set(.brightness, 70)
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.values[.brightness], 70)
    }

    // MARK: inceleme düzeltmeleri

    func testSetDuringInFlightFlushKeepsNewValue() {          // Important 1
        make()
        var fired = false
        backend.onWrite = { [unowned self] in
            if !fired { fired = true; self.controller.set(.brightness, 77) }
        }
        controller.set(.brightness, 30)
        scheduler.advance(by: 100)
        XCTAssertEqual(controller.values[.brightness]?.current, 77, "geri okuma daha yeni değeri ezmemeli")
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.values[.brightness], 77)
    }

    func testTransientWriteErrorsAreRetriedThreeTimes() {      // Important 2
        make()
        backend.failWriteCount = 2
        controller.set(.brightness, 60)
        scheduler.advance(by: 100)
        XCTAssertEqual(backend.attempts.count, 3)
        XCTAssertEqual(controller.status, .ok)
        XCTAssertEqual(backend.values[.brightness], 60)
    }

    func testUnsupportedControlIsDroppedAfterRefresh() {        // Important 4
        scheduler = ManualScheduler()
        backend = FakeBackend()
        backend.unsupportedControls = [.volume]
        controller = DisplayController(identity: DisplayIdentity(vendor: 1, model: 2, serial: 3), name: "T",
                                       isBuiltIn: false, backends: [backend], scheduler: scheduler)
        controller.refresh()
        XCTAssertFalse(controller.supported.contains(.volume))
        controller.set(.volume, 5)
        controller.set(.brightness, 40)
        scheduler.advance(by: 500)
        XCTAssertEqual(backend.attempts.map { $0.control }, [.brightness])
        XCTAssertEqual(controller.status, .ok)
    }

    func testUnsupportedDuringFlushDoesNotMarkUnresponsive() {  // Important 4 (refresh çağrılmadan)
        scheduler = ManualScheduler()
        backend = FakeBackend()
        backend.unsupportedControls = [.volume]
        controller = DisplayController(identity: DisplayIdentity(vendor: 1, model: 2, serial: 3), name: "T",
                                       isBuiltIn: false, backends: [backend], scheduler: scheduler)
        controller.set(.volume, 5)
        scheduler.advance(by: 500)
        XCTAssertEqual(controller.status, .ok)
        XCTAssertFalse(controller.supported.contains(.volume))
    }

    func testSoftDimStaysUsableWhenDDCIsUnresponsive() {        // Important 5
        scheduler = ManualScheduler()
        let ddc = FakeBackend(supported: [.brightness, .contrast, .volume])
        let dim = FakeBackend(supported: [.softDim], values: [.softDim: 0], maxes: [.softDim: 80])
        controller = DisplayController(identity: DisplayIdentity(vendor: 1, model: 2, serial: 3), name: "T",
                                       isBuiltIn: false, backends: [ddc, dim], scheduler: scheduler)
        ddc.failing = true
        controller.refresh()
        XCTAssertEqual(controller.status, .unresponsive)
        XCTAssertNotNil(controller.values[.softDim], "refresh DDC hatasında softDim'e ulaşmalı")
        controller.set(.softDim, 25)
        scheduler.advance(by: 300)
        XCTAssertEqual(dim.values[.softDim], 25)
        XCTAssertEqual(controller.status, .unresponsive, "DDC durumu softDim yüzünden düzelmez")
    }
}
