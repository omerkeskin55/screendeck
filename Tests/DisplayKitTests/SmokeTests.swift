import XCTest
@testable import DisplayKit

final class SmokeTests: XCTestCase {
    func testIdentityKey() {
        XCTAssertEqual(DisplayIdentity(vendor: 4268, model: 1, serial: 123456789).key, "4268-1-123456789")
    }
}
