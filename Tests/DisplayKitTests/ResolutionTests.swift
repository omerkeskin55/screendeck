import XCTest
@testable import DisplayKit

final class ResolutionTests: XCTestCase {
    private func mode(_ id: Int32, _ w: Int, _ h: Int, x scale: Int = 2, hz: Double = 60) -> ResolutionMode {
        ResolutionMode(id: id, width: w, height: h, pixelWidth: w * scale, pixelHeight: h * scale, refreshRate: hz)
    }

    func testOneEntryPerSizeLargestFirstPreferringHiDPI() {
        let modes = [mode(1, 1280, 720), mode(2, 1920, 1080, x: 1), mode(3, 1920, 1080), mode(4, 2560, 1440)]
        let options = resolutionOptions(modes, currentID: 3)
        XCTAssertEqual(options.map(\.id), [4, 3, 1])
    }

    func testKeepsNativeAndCurrentButDropsOtherLowDPIModes() {
        let modes = [mode(1, 3840, 2160, x: 1), mode(2, 1920, 1080), mode(3, 2560, 1440, x: 1),
                     mode(4, 1600, 900, x: 1)]
        XCTAssertEqual(resolutionOptions(modes, currentID: 4).map(\.id), [1, 2, 4])
    }

    func testDropsOtherAspectRatios() {
        let modes = [mode(1, 1920, 1080), mode(2, 1600, 1200), mode(3, 1280, 720)]
        XCTAssertEqual(resolutionOptions(modes, currentID: 1).map(\.id), [1, 3])
    }

    func testKeepsTheCurrentRefreshRate() {
        let modes = [mode(1, 1920, 1080, hz: 120), mode(2, 1920, 1080, hz: 60),
                     mode(3, 1280, 720, hz: 120), mode(4, 1280, 720, hz: 60)]
        XCTAssertEqual(resolutionOptions(modes, currentID: 2).map(\.id), [2, 4])
    }

    func testWithoutHiDPIAllSizesAreListed() {
        let modes = [mode(1, 1920, 1080, x: 1), mode(2, 1280, 720, x: 1)]
        XCTAssertEqual(resolutionOptions(modes, currentID: 1).map(\.id), [1, 2])
    }

    func testEmptyListGivesEmptyOptions() {
        XCTAssertTrue(resolutionOptions([], currentID: nil).isEmpty)
    }
}
