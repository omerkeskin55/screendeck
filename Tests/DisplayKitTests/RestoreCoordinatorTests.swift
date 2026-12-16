import XCTest
@testable import DisplayKit

final class RestoreCoordinatorTests: XCTestCase {
    private var dir: URL!
    private var store: SettingsStore!
    private var scheduler: ManualScheduler!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("screendeck-\(UUID().uuidString)")
        store = SettingsStore(directory: dir)
        scheduler = ManualScheduler()
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func makeController(serial: UInt32) -> (DisplayController, FakeBackend) {
        let s = scheduler!
        let backend = FakeBackend(clock: { s.now })
        let c = DisplayController(identity: DisplayIdentity(vendor: 1, model: 2, serial: serial),
                                  name: "D\(serial)", isBuiltIn: false, backends: [backend], scheduler: scheduler)
        c.refresh()
        return (c, backend)
    }

    func testDisplaysChangedWritesStoredValuesAfter2Seconds() {
        let (c, b) = makeController(serial: 3)
        store.saveValues([.brightness: 40, .contrast: 30, .volume: 5], for: c.identity.key)
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [c] })
        coordinator.displaysChanged()
        scheduler.advance(by: 1999)
        XCTAssertTrue(b.attempts.isEmpty)
        scheduler.advance(by: 2000 - 1999 + 300)
        XCTAssertEqual(Set(b.attempts.map { $0.control }), [.brightness, .contrast, .volume])
        XCTAssertEqual(b.values, [.brightness: 40, .contrast: 30, .volume: 5])
    }

    func testDisplayWithoutStoredValuesGetsNothing() {
        let (c, b) = makeController(serial: 3)
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [c] })
        coordinator.didWake()
        scheduler.advance(by: 5000)
        XCTAssertTrue(b.attempts.isEmpty)
    }

    func testSecondDisplayWithSameModelDifferentSerialIsNotRestoredFromFirst() {
        let (first, firstBackend) = makeController(serial: 3)
        let (second, secondBackend) = makeController(serial: 4)
        store.saveValues([.brightness: 40], for: first.identity.key)
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [first, second] })
        coordinator.displaysChanged()
        scheduler.advance(by: 5000)
        XCTAssertEqual(firstBackend.values[.brightness], 40)
        XCTAssertTrue(secondBackend.attempts.isEmpty)
    }

    func testUnresponsiveAfterWakeThenRetrySucceeds() {
        let (c, b) = makeController(serial: 3)
        store.saveValues([.brightness: 40, .volume: 5], for: c.identity.key)
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [c] })
        b.failing = true
        coordinator.didWake()
        scheduler.advance(by: 5000)
        XCTAssertEqual(c.status, .unresponsive)
        let attemptsWhileFailing = b.attempts.count
        scheduler.advance(by: 10_000)
        XCTAssertEqual(b.attempts.count, attemptsWhileFailing, "sonsuz yeniden deneme yok")
        b.failing = false
        coordinator.retry(c)
        scheduler.advance(by: 1000)
        XCTAssertEqual(c.status, .ok)
        XCTAssertEqual(b.values[.brightness], 40)
        XCTAssertEqual(b.values[.volume], 5)
    }

    func testStoredValueForUnsupportedControlIsSkipped() {
        let (c, b) = makeController(serial: 3)
        store.saveValues([.softDim: 20, .brightness: 33], for: c.identity.key)   // FakeBackend softDim desteklemez
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [c] })
        coordinator.displaysChanged()
        scheduler.advance(by: 5000)
        XCTAssertEqual(b.attempts.map { $0.control }, [.brightness])
    }

    func testBuiltInBrightnessIsNotRestored() {                 // Important 3
        let s = scheduler!
        let backend = FakeBackend(supported: [.brightness, .softDim], values: [.brightness: 70, .softDim: 0],
                                  maxes: [.softDim: 80], clock: { s.now })
        let c = DisplayController(identity: DisplayIdentity(vendor: 9, model: 9, serial: 9), name: "Built-in",
                                  isBuiltIn: true, backends: [backend], scheduler: scheduler)
        c.refresh()
        store.saveValues([.brightness: 10, .softDim: 20], for: c.identity.key)
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [c] })
        coordinator.didWake()
        scheduler.advance(by: 5000)
        XCTAssertEqual(backend.attempts.map { $0.control }, [.softDim], "sistem dahili parlaklığı kendi geri yükler")
    }

    func testRestoreSkipsValuesTheDisplayAlreadyHas() {
        // Aynı değeri yeniden yazmak gereksiz; bazı monitörler her DDC yazmasında kendi göstergesini açar.
        let (c, b) = makeController(serial: 3)
        store.saveValues([.brightness: 50, .contrast: 50, .volume: 10], for: c.identity.key)   // FakeBackend varsayılanı
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [c] })
        coordinator.displaysChanged()
        scheduler.advance(by: 5000)
        XCTAssertTrue(b.attempts.isEmpty)
    }

    func testRestoreRereadsTheDisplayFirstSoAResetMonitorIsStillFixed() {
        let (c, b) = makeController(serial: 3)
        store.saveValues([.brightness: 50, .volume: 10], for: c.identity.key)
        b.values[.volume] = 0            // monitör kapanıp açılınca ses sıfırlandı; denetleyicinin önbelleği eski
        let coordinator = RestoreCoordinator(store: store, scheduler: scheduler, controllers: { [c] })
        coordinator.didWake()
        scheduler.advance(by: 5000)
        XCTAssertEqual(b.attempts.map { $0.control }, [.volume])
        XCTAssertEqual(b.values[.volume], 10)
    }
}
