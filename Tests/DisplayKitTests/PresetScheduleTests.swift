import XCTest
@testable import DisplayKit

final class PresetScheduleTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    private func date(_ day: Int, _ h: Int, _ m: Int, _ s: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m, second: s))!
    }
    private let evening = PresetSchedule(presetName: "Akşam", hour: 21, minute: 0)
    private let morning = PresetSchedule(presetName: "Gündüz", hour: 7, minute: 30)

    func testNothingDueBeforeTheTime() {
        XCTAssertNil(latestDueSchedule([evening], after: date(15, 20, 0), upTo: date(15, 20, 59, 59), calendar: cal))
    }

    func testDueExactlyAtTheTimeAndOnlyOnce() {
        XCTAssertEqual(latestDueSchedule([evening], after: date(15, 20, 59), upTo: date(15, 21, 0), calendar: cal), evening)
        XCTAssertNil(latestDueSchedule([evening], after: date(15, 21, 0), upTo: date(15, 21, 5), calendar: cal),
                     "aynı an iki kez uygulanmaz")
    }

    func testCatchesUpAfterSleepAndPicksTheLatestOne() {
        // 20:00'den sonraki gün 08:00'e kadar uyuyan Mac: akşam 21:00 ve sabah 07:30 geçti, en son olan sabah.
        XCTAssertEqual(latestDueSchedule([evening, morning], after: date(15, 20, 0), upTo: date(16, 8, 0), calendar: cal), morning)
    }

    func testMultiDayGapStillAppliesOnlyTheMostRecent() {
        XCTAssertEqual(latestDueSchedule([evening, morning], after: date(10, 0, 0), upTo: date(15, 22, 0), calendar: cal), evening)
    }

    func testEmptyScheduleListIsNil() {
        XCTAssertNil(latestDueSchedule([], after: date(10, 0, 0), upTo: date(15, 22, 0), calendar: cal))
    }

    // MARK: kalıcılık

    private var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("ekran-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testSchedulesRoundTripAndDuplicatesAreIgnored() {
        let s = SettingsStore(directory: dir)
        s.addSchedule(evening); s.addSchedule(evening); s.addSchedule(morning)
        XCTAssertEqual(SettingsStore(directory: dir).schedules, [evening, morning])
        s.removeSchedule(evening)
        XCTAssertEqual(SettingsStore(directory: dir).schedules, [morning])
    }

    func testDeletingAPresetRemovesItsSchedules() {
        let s = SettingsStore(directory: dir)
        s.savePreset(Preset(name: "Akşam", displays: [:]))
        s.addSchedule(evening); s.addSchedule(morning)
        s.deletePreset(named: "Akşam")
        XCTAssertEqual(s.schedules, [morning])
    }

    func testStateFileWrittenBeforeSchedulesExistedStillLoads() throws {
        let old = #"{"values":{"1-2-3":{"brightness":40}},"presets":[{"name":"Gece","displays":{}}],"launchAtLogin":true,"keysEnabled":false}"#
        try old.write(to: dir.appendingPathComponent("state.json"), atomically: true, encoding: .utf8)
        let s = SettingsStore(directory: dir)
        XCTAssertEqual(s.presets.map(\.name), ["Gece"])
        XCTAssertEqual(s.values(for: "1-2-3"), [.brightness: 40])
        XCTAssertTrue(s.launchAtLogin)
        XCTAssertFalse(s.keysEnabled)
        XCTAssertTrue(s.schedules.isEmpty)
        let backups = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".bak") }
        XCTAssertTrue(backups.isEmpty, "eski dosya bozuk sayılıp yedeğe taşınmamalı")
    }
}
