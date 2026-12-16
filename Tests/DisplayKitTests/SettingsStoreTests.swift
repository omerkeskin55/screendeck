import XCTest
@testable import DisplayKit

final class SettingsStoreTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("screendeck-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testValuesRoundTripAcrossInstances() {
        SettingsStore(directory: dir).saveValues([.brightness: 40, .volume: 7], for: "1-2-3")
        let again = SettingsStore(directory: dir)
        XCTAssertEqual(again.values(for: "1-2-3"), [.brightness: 40, .volume: 7])
    }

    func testUnknownDisplayReturnsNil() {
        let store = SettingsStore(directory: dir)
        store.saveValues([.brightness: 40], for: "1-2-3")
        XCTAssertNil(store.values(for: "9-9-9"))
        XCTAssertNil(store.values(for: "1-2-4"), "aynı model, farklı seri numarası")
    }

    func testCorruptFileStartsEmptyAndKeepsBackup() throws {
        let file = dir.appendingPathComponent("state.json")
        try "{bozuk".write(to: file, atomically: true, encoding: .utf8)
        let store = SettingsStore(directory: dir)
        XCTAssertNil(store.values(for: "1-2-3"))
        let backups = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".bak") }
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent(backups[0]), encoding: .utf8), "{bozuk")
        store.saveValues([.brightness: 1], for: "1-2-3")   // yeni durum yazılır, yedek durur
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".bak") }, backups)
    }

    func testMissingFileStartsEmptyWithDefaults() {
        let store = SettingsStore(directory: dir)
        XCTAssertFalse(store.launchAtLogin)
        XCTAssertTrue(store.keysEnabled)
    }

    func testOldFileWithPresetsStillLoadsOtherSettings() throws {
        let old = #"{"values":{"1-2-3":{"brightness":40}},"presets":[{"name":"Gece","displays":{}}],"schedules":[{"presetName":"Gece","hour":21,"minute":0}],"launchAtLogin":true,"keysEnabled":false}"#
        try old.write(to: dir.appendingPathComponent("state.json"), atomically: true, encoding: .utf8)
        let store = SettingsStore(directory: dir)
        XCTAssertEqual(store.values(for: "1-2-3"), [.brightness: 40])
        XCTAssertTrue(store.launchAtLogin)
        XCTAssertFalse(store.keysEnabled)
    }

    func testFlagsPersist() {
        let store = SettingsStore(directory: dir)
        store.launchAtLogin = true
        store.keysEnabled = false
        let again = SettingsStore(directory: dir)
        XCTAssertTrue(again.launchAtLogin)
        XCTAssertFalse(again.keysEnabled)
    }
}

final class SettingsLocationTests: XCTestCase {
    func testSettingsLiveInTheScreenDeckFolder() {
        XCTAssertEqual(SettingsStore.defaultDirectory().lastPathComponent, "ScreenDeck")
    }
}
