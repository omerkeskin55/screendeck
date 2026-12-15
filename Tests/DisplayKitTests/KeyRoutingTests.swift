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
