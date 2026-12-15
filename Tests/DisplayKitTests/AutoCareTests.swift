import XCTest
@testable import DisplayKit

final class BrightnessSyncTests: XCTestCase {
    func testSyncedBrightnessFollowsSourceScaledToDisplayMax() {
        XCTAssertEqual(syncedBrightness(source: 50, offset: 0, max: 100), 50)
        XCTAssertEqual(syncedBrightness(source: 50, offset: 0, max: 200), 100)
    }

    func testOffsetShiftsAndResultIsClamped() {
        XCTAssertEqual(syncedBrightness(source: 50, offset: 10, max: 100), 60)
        XCTAssertEqual(syncedBrightness(source: 95, offset: 20, max: 100), 100)
        XCTAssertEqual(syncedBrightness(source: 5, offset: -20, max: 100), 0)
    }

    func testLearnedOffsetIsDisplayMinusSourceInPercentAndLimited() {
        XCTAssertEqual(learnedOffset(displayValue: 70, displayMax: 100, source: 50), 20)
        XCTAssertEqual(learnedOffset(displayValue: 100, displayMax: 200, source: 60), -10)   // %50 - %60
        XCTAssertEqual(learnedOffset(displayValue: 100, displayMax: 100, source: 0), 40)     // sınır
        XCTAssertEqual(learnedOffset(displayValue: 0, displayMax: 100, source: 100), -40)
    }

    func testIgnoresTinySourceChanges() {
        XCTAssertTrue(shouldApplySync(lastSource: nil, source: 50))
        XCTAssertFalse(shouldApplySync(lastSource: 50, source: 51))
        XCTAssertTrue(shouldApplySync(lastSource: 50, source: 52))
        XCTAssertTrue(shouldApplySync(lastSource: 50, source: 48))
    }
}

final class RescueTests: XCTestCase {
    func testRescueClearsDimmingAndRestoresReadableBrightness() {
        let t = rescueTargets(supported: [.brightness, .contrast, .volume, .softDim], maxes: [.brightness: 100])
        XCTAssertEqual(t[.softDim], 0)
        XCTAssertEqual(t[.brightness], 70)
        XCTAssertNil(t[.contrast])      // kontrast ve ses kullanıcıya ait, dokunulmaz
        XCTAssertNil(t[.volume])
    }

    func testRescueScalesToDisplayMaxAndSkipsUnsupported() {
        let t = rescueTargets(supported: [.brightness], maxes: [.brightness: 200])
        XCTAssertEqual(t, [.brightness: 140])
        XCTAssertEqual(rescueTargets(supported: [.softDim], maxes: [:]), [.softDim: 0])
    }
}

final class EyeCareTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)
    private func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }

    func testRemindsAfterTwentyActiveMinutesThenRestartsTheClock() {
        var care = EyeCare(start: t0, remind: true, dimWhenIdle: false)
        XCTAssertNil(care.tick(now: at(19), idle: 1))
        XCTAssertEqual(care.tick(now: at(20), idle: 1), .remind)
        XCTAssertNil(care.tick(now: at(21), idle: 1))
        XCTAssertEqual(care.tick(now: at(40), idle: 1), .remind)
    }

    func testAShortRealBreakResetsTheReminderClock() {
        var care = EyeCare(start: t0, remind: true, dimWhenIdle: false)
        XCTAssertNil(care.tick(now: at(15), idle: 130))     // 2 dk+ boşta = mola
        XCTAssertNil(care.tick(now: at(30), idle: 1))       // saat 15. dakikada sıfırlandı
        XCTAssertEqual(care.tick(now: at(35), idle: 1), .remind)
    }

    func testIdleDimThenUndimOnActivity() {
        var care = EyeCare(start: t0, remind: false, dimWhenIdle: true)
        XCTAssertNil(care.tick(now: at(3), idle: 120))
        XCTAssertEqual(care.tick(now: at(5), idle: 300), .dim)
        XCTAssertNil(care.tick(now: at(6), idle: 360))      // zaten kısık: tekrar kısmaz
        XCTAssertEqual(care.tick(now: at(7), idle: 1), .undim)
        XCTAssertNil(care.tick(now: at(8), idle: 2))
    }

    func testDisabledFeaturesStaySilent() {
        var care = EyeCare(start: t0, remind: false, dimWhenIdle: false)
        XCTAssertNil(care.tick(now: at(60), idle: 1))
        XCTAssertNil(care.tick(now: at(61), idle: 900))
    }

    func testTurningDimOffWhileDimmedStillReportsUndim() {
        var care = EyeCare(start: t0, remind: false, dimWhenIdle: true)
        XCTAssertEqual(care.tick(now: at(6), idle: 400), .dim)
        care.dimWhenIdle = false
        XCTAssertEqual(care.tick(now: at(7), idle: 400), .undim)   // kısık kalmasın
    }
}

final class CareSettingsTests: XCTestCase {
    func testCareSettingsPersistAndOldFilesStillLoad() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("care-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"{"values":{},"presets":[],"launchAtLogin":false,"keysEnabled":true}"#.utf8)
            .write(to: dir.appendingPathComponent("state.json"))
        let old = SettingsStore(directory: dir)
        XCTAssertFalse(old.syncEnabled)
        XCTAssertEqual(old.syncOffset, 0)
        XCTAssertFalse(old.eyeReminder)
        XCTAssertFalse(old.idleDim)

        old.syncEnabled = true; old.syncOffset = 12; old.eyeReminder = true; old.idleDim = true
        let reloaded = SettingsStore(directory: dir)
        XCTAssertTrue(reloaded.syncEnabled)
        XCTAssertEqual(reloaded.syncOffset, 12)
        XCTAssertTrue(reloaded.eyeReminder)
        XCTAssertTrue(reloaded.idleDim)
    }
}

final class CareIntervalTests: XCTestCase {
    func testNothingEnabledMeansNoTimerAtAll() {
        XCTAssertNil(careInterval(sync: false, syncRecentlyChanged: false, eye: false, dimmed: false))
    }

    func testEyeCareAloneChecksEveryTenSeconds() {
        XCTAssertEqual(careInterval(sync: false, syncRecentlyChanged: false, eye: true, dimmed: false), 10)
    }

    func testSyncSlowsDownWhenBrightnessIsStable() {
        XCTAssertEqual(careInterval(sync: true, syncRecentlyChanged: false, eye: false, dimmed: false), 3)
        XCTAssertEqual(careInterval(sync: true, syncRecentlyChanged: true, eye: false, dimmed: false), 1)
    }

    func testDimmedScreenWatchesClosely() {
        // Kısık ekran, dokununca hemen eski haline dönmeli.
        XCTAssertEqual(careInterval(sync: false, syncRecentlyChanged: false, eye: true, dimmed: true), 1)
    }

    func testShortestNeedWins() {
        XCTAssertEqual(careInterval(sync: true, syncRecentlyChanged: false, eye: true, dimmed: false), 3)
    }

    func testDimmedStaysWatchedEvenIfFeaturesWereTurnedOff() {
        XCTAssertEqual(careInterval(sync: false, syncRecentlyChanged: false, eye: false, dimmed: true), 1)
    }
}
