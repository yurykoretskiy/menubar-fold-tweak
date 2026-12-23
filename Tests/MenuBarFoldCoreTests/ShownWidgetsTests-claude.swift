// #claude
import XCTest
import MenuBarFoldCore

/// Positions as macOS reported them on 22 Dec 2026.
final class ShownWidgetsTests: XCTestCase {
    private func slot(_ x: CGFloat, _ width: CGFloat) -> CGRect { CGRect(x: x, y: 923, width: width, height: 33) }

    func testDropsFoldedWidgetsOnTheMacBook() {
        let shown = [slot(874, 31), slot(913, 41), slot(1295, 26)]
        let slots = [slot(822, 44), slot(835, 31), slot(844, 22)] + shown
        XCTAssertEqual(ShownWidgets.filter(slots, overflow: slot(849, 18), isOpen: false), shown)
    }

    func testDropsFoldedWidgetsOnTheExternalDisplay() {
        let shown = [slot(-469, 38), slot(-175, 26)]
        let slots = [slot(-521, 44), slot(-519, 42), slot(-515, 38), slot(-508, 31), slot(-499, 22)] + shown
        XCTAssertEqual(ShownWidgets.filter(slots, overflow: slot(-494, 18), isOpen: false), shown)
    }

    /// Claude's Help menu ends at 396 on the ARZOPA; a folded widget still reports 379 and macOS's button is at 406.
    func testMenuCoverReachesTheEndOfTheLastMenu() throws {
        let start = try XCTUnwrap(ShownWidgets.start(reported: 379, overflow: slot(406, 18), isOpen: false))
        let segments = Geometry.foldedSegments(span: 108...396, bar: slot(0, 900), statusStart: start, notch: nil)
        XCTAssertEqual(segments.last?.maxX, 396)
        XCTAssertEqual(ShownWidgets.start(reported: 200, overflow: slot(406, 18), isOpen: true), 200)
        XCTAssertEqual(ShownWidgets.start(reported: 200, overflow: nil, isOpen: false), 200)
    }

    func testButtonBesideTheClockKeepsAGapAndCoversMeetIt() {
        let tile = ShownWidgets.tile(beside: slot(1337, 113), in: slot(0, 1470))
        XCTAssertEqual(tile, slot(1309, 18))
        XCTAssertEqual(ShownWidgets.cut([slot(1253, 26), slot(1295, 26)], around: tile), [slot(1253, 26), slot(1295, 14)])
        XCTAssertEqual(ShownWidgets.cut([slot(1295, 40)], around: tile), [slot(1295, 14), slot(1327, 8)])
        XCTAssertEqual(ShownWidgets.cut([slot(1310, 10)], around: tile), [])
        XCTAssertEqual(ShownWidgets.cut([slot(849.5, 18)], around: tile), [slot(849, 19)])
    }

    func testKeepsEverythingWhenNothingIsFolded() {
        let slots = [slot(600, 44), slot(874, 31)]
        XCTAssertEqual(ShownWidgets.filter(slots, overflow: slot(849, 18), isOpen: true), slots)
        XCTAssertEqual(ShownWidgets.filter(slots, overflow: nil, isOpen: false), slots)
    }

    func testCoverStartsAtTheButtonAndLeavesTheClockButtonFree() throws {
        let overflow = slot(849, 18)
        let slots = [slot(822, 44), slot(835, 31), slot(844, 22), slot(874, 31), slot(1295, 26)]
        let layout = try XCTUnwrap(WidgetCurtain(bar: slot(0, 1470), clock: slot(1337, 113),
                                                 slots: ShownWidgets.filter(slots, overflow: overflow, isOpen: false),
                                                 overflow: overflow, indicators: [], minimal: true))
        XCTAssertEqual(layout.covers.map(\.minX).min(), 849)
        XCTAssertFalse(layout.covers.contains { $0.intersects(layout.button) })
    }
}
