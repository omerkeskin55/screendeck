import XCTest
@testable import DisplayKit

final class KeyRoutingTests: XCTestCase {
    private let builtIn = DisplayRef(key: "b", isBuiltIn: true, supported: [.brightness, .softDim])
    private let dell = DisplayRef(key: "d", isBuiltIn: false, supported: [.brightness, .contrast, .volume, .softDim])
    private let dumb = DisplayRef(key: "x", isBuiltIn: false, supported: [.softDim])

    func testBuiltInCursorBrightnessPassesThrough() {
        XCTAssertEqual(routeKey(.brightnessUp, cursorDisplay: builtIn, audioOutputDisplay: nil), .passThrough)
        XCTAssertEqual(routeKey(.brightnessDown, cursorDisplay: nil, audioOutputDisplay: nil), .passThrough)
    }

    func testExternalCursorBrightnessAdjusts() {
        XCTAssertEqual(routeKey(.brightnessUp, cursorDisplay: dell, audioOutputDisplay: nil),
                       .adjust(displayKey: "d", control: .brightness, direction: 1))
        XCTAssertEqual(routeKey(.brightnessDown, cursorDisplay: dell, audioOutputDisplay: nil),
                       .adjust(displayKey: "d", control: .brightness, direction: -1))
    }

    func testExternalWithoutBrightnessSupportPassesThrough() {
        XCTAssertEqual(routeKey(.brightnessUp, cursorDisplay: dumb, audioOutputDisplay: nil), .passThrough)
    }

    func testVolumeKeysFollowAudioOutputDisplay() {
        XCTAssertEqual(routeKey(.volumeDown, cursorDisplay: builtIn, audioOutputDisplay: dell),
                       .adjust(displayKey: "d", control: .volume, direction: -1))
        XCTAssertEqual(routeKey(.mute, cursorDisplay: builtIn, audioOutputDisplay: dell), .toggleMute(displayKey: "d"))
    }

    func testVolumeKeysPassThroughWhenOutputIsNotADisplay() {
        XCTAssertEqual(routeKey(.volumeUp, cursorDisplay: dell, audioOutputDisplay: nil), .passThrough)
        XCTAssertEqual(routeKey(.mute, cursorDisplay: dell, audioOutputDisplay: nil), .passThrough)
        XCTAssertEqual(routeKey(.volumeUp, cursorDisplay: dell, audioOutputDisplay: dumb), .passThrough)
    }

    func testStepSizeIsOneSixteenthOfMax() {
        XCTAssertEqual(stepSize(max: 100), 6)
        XCTAssertEqual(stepSize(max: 10), 1)
        XCTAssertEqual(stepSize(max: 0), 1)
    }
}

final class ActiveDisplayTests: XCTestCase {
    private let builtIn = DisplayFrame(key: "b", frame: CGRect(x: 0, y: 0, width: 1512, height: 982))
    private let dell = DisplayFrame(key: "d", frame: CGRect(x: 1512, y: -400, width: 2560, height: 1440))

    func testFocusedWindowDisplayWinsOverCursor() {
        let window = CGRect(x: 1800, y: 0, width: 800, height: 600)          // Dell üzerinde
        XCTAssertEqual(activeDisplayKey(windowFrame: window, cursor: CGPoint(x: 100, y: 100), displays: [builtIn, dell]), "d")
    }

    func testWindowStraddlingTwoDisplaysUsesLargerOverlap() {
        let window = CGRect(x: 1312, y: 0, width: 800, height: 600)          // 200 px dahili, 600 px Dell
        XCTAssertEqual(activeDisplayKey(windowFrame: window, cursor: nil, displays: [builtIn, dell]), "d")
        let mostlyBuiltIn = CGRect(x: 1000, y: 0, width: 700, height: 600)   // 512 px dahili, 188 px Dell
        XCTAssertEqual(activeDisplayKey(windowFrame: mostlyBuiltIn, cursor: nil, displays: [builtIn, dell]), "b")
    }

    func testFallsBackToCursorWithoutAUsableWindow() {
        let cursorOnDell = CGPoint(x: 2000, y: 100)
        XCTAssertEqual(activeDisplayKey(windowFrame: nil, cursor: cursorOnDell, displays: [builtIn, dell]), "d")
        let offscreen = CGRect(x: 9000, y: 9000, width: 400, height: 300)
        XCTAssertEqual(activeDisplayKey(windowFrame: offscreen, cursor: cursorOnDell, displays: [builtIn, dell]), "d")
    }

    func testNilWhenNothingMatches() {
        XCTAssertNil(activeDisplayKey(windowFrame: nil, cursor: nil, displays: [builtIn, dell]))
        XCTAssertNil(activeDisplayKey(windowFrame: nil, cursor: CGPoint(x: 9000, y: 9000), displays: [builtIn, dell]))
        XCTAssertNil(activeDisplayKey(windowFrame: CGRect(x: 0, y: 0, width: 400, height: 300), cursor: nil, displays: []))
    }
}
