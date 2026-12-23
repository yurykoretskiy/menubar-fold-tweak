// #codex
import XCTest
import MenuBarFoldCore

final class WidgetCurtainTests: XCTestCase {
    private func slot(_ x: CGFloat, _ w: CGFloat) -> CGRect { CGRect(x:x, y:923, width:w, height:33) }
    private func layout(_ minimal: Bool, clock: CGFloat = 1337, mic: [CGRect] = []) -> WidgetCurtain? {
        WidgetCurtain(bar: slot(0,1470), clock: slot(clock,113),
                      slots: [slot(835,31), slot(874,31), slot(913,41), slot(1295,26)],
                      overflow: slot(849,18), indicators: mic, minimal: minimal)
    }
    func testClockButtonUsesCoveredSpaceOnlyWhenMinimal() throws {
        let regular = try XCTUnwrap(layout(false)), folded = try XCTUnwrap(layout(true))
        XCTAssertEqual(regular.button, slot(1321,16))
        XCTAssertEqual(folded.button, slot(1309,18))
        XCTAssertTrue(regular.covers.isEmpty)
        XCTAssertEqual(folded.covers.first?.minX,849)
        XCTAssertTrue(folded.covers.contains(slot(1295,folded.button.minX - 1295)))
    }
    func testTightGapStillFoldsWithoutMovingNativeItems() throws {
        XCTAssertNil(layout(false, clock:1334))
        let folded = try XCTUnwrap(layout(true, clock:1334))
        XCTAssertEqual(folded.button, slot(1306,18))
        XCTAssertTrue(folded.covers.contains(slot(1295,folded.button.minX - 1295)))
        XCTAssertNil(layout(true, clock:1334, mic:[slot(1290,16)]))
    }
    func testDictationKeepsAdjacentWidgetsCoveredOnPortraitDisplay() throws {
        let bar = slot(1470,900)
        let clock = slot(2237,113)
        let mic = slot(1886.5,50)
        let neighbor = slot(1939,40)
        let overflow = slot(1866,18)
        let layout = try XCTUnwrap(WidgetCurtain(bar: bar, clock: clock,
            slots: [neighbor,slot(2195,26)], overflow: overflow, indicators: [mic], minimal: true))
        XCTAssertEqual(layout.button,slot(2209,18))
        XCTAssertTrue(layout.covers.contains { $0.contains(neighbor) })
        XCTAssertTrue(layout.covers.contains { $0.contains(overflow) })
        XCTAssertFalse(layout.covers.contains { $0.intersects(mic) })
    }

    func testMicRemainsClickable() throws {
        let mic = slot(888,16)
        let result = try XCTUnwrap(layout(true, mic:[mic]))
        XCTAssertFalse(result.covers.contains { $0.intersects(mic) })
        XCTAssertTrue(result.covers.contains(slot(874,14)))
        XCTAssertTrue(result.covers.contains(slot(904,1)))
        XCTAssertEqual(result.button,try XCTUnwrap(layout(true)).button)
    }
}
