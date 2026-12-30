import XCTest
@testable import LKS

final class ReaderTapZoneTests: XCTestCase {
    func testZonesUseQuarterWidthBoundaries() {
        XCTAssertEqual(ReaderTapZone.zone(forX: 0, width: 400), .previousPage)
        XCTAssertEqual(ReaderTapZone.zone(forX: 99, width: 400), .previousPage)
        XCTAssertEqual(ReaderTapZone.zone(forX: 100, width: 400), .toggleChrome)
        XCTAssertEqual(ReaderTapZone.zone(forX: 200, width: 400), .toggleChrome)
        XCTAssertEqual(ReaderTapZone.zone(forX: 300, width: 400), .toggleChrome)
        XCTAssertEqual(ReaderTapZone.zone(forX: 301, width: 400), .nextPage)
        XCTAssertEqual(ReaderTapZone.zone(forX: 400, width: 400), .nextPage)
    }

    func testZeroWidthFallsBackToChromeToggle() {
        XCTAssertEqual(ReaderTapZone.zone(forX: 10, width: 0), .toggleChrome)
    }

    func testSpreadWidthUsesSameRatios() {
        XCTAssertEqual(ReaderTapZone.zone(forX: 200, width: 1000), .previousPage)
        XCTAssertEqual(ReaderTapZone.zone(forX: 250, width: 1000), .toggleChrome)
        XCTAssertEqual(ReaderTapZone.zone(forX: 750, width: 1000), .toggleChrome)
        XCTAssertEqual(ReaderTapZone.zone(forX: 751, width: 1000), .nextPage)
    }
}
