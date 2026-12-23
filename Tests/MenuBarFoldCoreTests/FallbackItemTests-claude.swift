// #claude
import XCTest
@testable import MenuBarFoldCore

final class FallbackItemTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0)
    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    func testShortAbsenceShowsNothing() {
        var item = FallbackItem()
        item.update(tileShown: false, now: at(0))
        item.update(tileShown: false, now: at(4))
        XCTAssertFalse(item.isShown)
        item.update(tileShown: true, now: at(4.5))
        item.update(tileShown: false, now: at(6))
        XCTAssertFalse(item.isShown)
    }

    func testAppearsWithoutTileAndLeavesWhenItReturns() {
        var item = FallbackItem()
        item.update(tileShown: false, now: at(0))
        item.update(tileShown: false, now: at(5))
        XCTAssertTrue(item.isShown)
        item.update(tileShown: true, now: at(60))
        XCTAssertFalse(item.isShown)
    }

    func testDoesNotFlickerWhenItCausesTheOverflow() {
        var item = FallbackItem()
        item.update(tileShown: false, now: at(0))
        item.update(tileShown: false, now: at(5))
        item.update(tileShown: true, now: at(6))
        XCTAssertTrue(item.isShown)
        item.update(tileShown: true, now: at(100))
        XCTAssertTrue(item.isShown)
    }
}
