import XCTest
@testable import DisplayKit

final class SoftwareDimTests: XCTestCase {
    func testGammaScaleEndpointsAndMidpoint() {
        XCTAssertEqual(gammaScale(forDim: 0), 1.0, accuracy: 0.001)
        XCTAssertEqual(gammaScale(forDim: 80), 0.2, accuracy: 0.001)
        XCTAssertEqual(gammaScale(forDim: 40), 0.6, accuracy: 0.001)
    }

    func testGammaScaleClampsOutOfRange() {
        XCTAssertEqual(gammaScale(forDim: 120), 0.2, accuracy: 0.001)
        XCTAssertEqual(gammaScale(forDim: -10), 1.0, accuracy: 0.001)
    }
}
