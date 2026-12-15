import XCTest
@testable import DisplayKit

final class ScrollAccumulatorTests: XCTestCase {
    func testSmallDeltasAccumulateIntoWholeSteps() {
        var a = ScrollAccumulator()
        XCTAssertEqual(a.add(0.4), 0)
        XCTAssertEqual(a.add(0.4), 0)
        XCTAssertEqual(a.add(0.4), 1)      // 1.2 → 1 adım, 0.2 artık kalır
        XCTAssertEqual(a.add(0.9), 1)      // 1.1 → 1 adım
    }

    func testNegativeDeltasStepDownAndOppositeDirectionCancelsRemainder() {
        var a = ScrollAccumulator()
        XCTAssertEqual(a.add(-2.5), -2)
        XCTAssertEqual(a.add(0.5), 0)      // −0.5 + 0.5 = 0
        XCTAssertEqual(a.add(0.2), 0)
    }

    func testLargeBurstProducesManySteps() {
        var a = ScrollAccumulator()
        XCTAssertEqual(a.add(7.9), 7)
    }

    func testPreciseTrackpadDeltasAreScaledDown() {
        XCTAssertEqual(ScrollAccumulator.normalized(delta: 8, precise: true, invertedFromDevice: false), 1, accuracy: 0.0001)
        XCTAssertEqual(ScrollAccumulator.normalized(delta: 1, precise: false, invertedFromDevice: false), 1, accuracy: 0.0001)
    }

    func testPhysicalUpIsPositiveRegardlessOfNaturalScrolling() {
        XCTAssertEqual(ScrollAccumulator.normalized(delta: 3, precise: false, invertedFromDevice: false), 3, accuracy: 0.0001)
        XCTAssertEqual(ScrollAccumulator.normalized(delta: -3, precise: false, invertedFromDevice: true), 3, accuracy: 0.0001)
    }
}
