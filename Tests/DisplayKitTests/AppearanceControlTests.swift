import XCTest
@testable import DisplayKit

final class FakeAppearance: AppearanceControl {
    var isSupported: Bool
    var enabled: Bool?
    init(supported: Bool = true, enabled: Bool? = false) { isSupported = supported; self.enabled = enabled }
    func isEnabled() -> Bool? { enabled }
    @discardableResult func setEnabled(_ on: Bool) -> Bool { enabled = on; return true }
}

final class AppearanceControlTests: XCTestCase {
    func testTrueToneHiddenWithoutBuiltInDisplay() {
        let tt = FakeAppearance()
        XCTAssertFalse(appearanceVisibility(trueTone: tt, nightShift: nil, hasBuiltInDisplay: false).trueTone)
        XCTAssertTrue(appearanceVisibility(trueTone: tt, nightShift: nil, hasBuiltInDisplay: true).trueTone)
    }

    func testUnsupportedOrMissingControlsAreHidden() {
        XCTAssertEqual(appearanceVisibility(trueTone: nil, nightShift: nil, hasBuiltInDisplay: true),
                       AppearanceVisibility(trueTone: false, nightShift: false))
        let off = FakeAppearance(supported: false)
        XCTAssertEqual(appearanceVisibility(trueTone: off, nightShift: off, hasBuiltInDisplay: true),
                       AppearanceVisibility(trueTone: false, nightShift: false))
    }

    func testNightShiftVisibleWhenSupportedRegardlessOfBuiltIn() {
        let ns = FakeAppearance()
        XCTAssertTrue(appearanceVisibility(trueTone: nil, nightShift: ns, hasBuiltInDisplay: false).nightShift)
    }

    func testDecodeNightShiftEnabled() {
        XCTAssertEqual(decodeNightShiftEnabled([0, 1, 0, 0]), true)
        XCTAssertEqual(decodeNightShiftEnabled([1, 0]), false)
        XCTAssertNil(decodeNightShiftEnabled([1]))
        XCTAssertNil(decodeNightShiftEnabled([]))
    }
}
