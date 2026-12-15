import XCTest
@testable import DisplayKit

final class SettingsStoreTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("ekran-\(UUID().uuidString)")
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

    func testSavingPresetWithSameNameReplaces() {
        let store = SettingsStore(directory: dir)
        store.savePreset(Preset(name: "Gece", displays: ["1-2-3": ["brightness": 10]]))
        store.savePreset(Preset(name: "Gece", displays: ["1-2-3": ["brightness": 20]]))
        XCTAssertEqual(store.presets.count, 1)
        XCTAssertEqual(store.presets.first?.displays["1-2-3"]?["brightness"], 20)
    }

    func testDeletePreset() {
        let store = SettingsStore(directory: dir)
        store.savePreset(Preset(name: "Gece", displays: [:]))
        store.savePreset(Preset(name: "Film", displays: [:]))
        store.deletePreset(named: "Gece")
        XCTAssertEqual(store.presets.map(\.name), ["Film"])
        XCTAssertEqual(SettingsStore(directory: dir).presets.map(\.name), ["Film"])
    }

    func testCorruptFileStartsEmptyAndKeepsBackup() throws {
        let file = dir.appendingPathComponent("state.json")
        try "{bozuk".write(to: file, atomically: true, encoding: .utf8)
        let store = SettingsStore(directory: dir)
        XCTAssertNil(store.values(for: "1-2-3"))
        XCTAssertTrue(store.presets.isEmpty)
        let backups = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".bak") }
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent(backups[0]), encoding: .utf8), "{bozuk")
        store.saveValues([.brightness: 1], for: "1-2-3")   // yeni durum yazılır, yedek durur
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".bak") }, backups)
    }

    func testMissingFileStartsEmptyWithDefaults() {
        let store = SettingsStore(directory: dir)
        XCTAssertTrue(store.presets.isEmpty)
        XCTAssertFalse(store.launchAtLogin)
        XCTAssertTrue(store.keysEnabled)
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
