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
        XCTAssertEqual(backend.attempts.count, 1)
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
        XCTAssertEqual(backend.attempts.count, 1)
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
}
