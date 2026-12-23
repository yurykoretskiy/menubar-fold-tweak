// #claude
import XCTest
import MenuBarFoldCore

final class WidgetStepTests: XCTestCase {
    func testOneButtonGoesThroughAllThreeStates() {
        XCTAssertEqual(WidgetStep.after(minimal: true, isOpen: false, canOpen: true), .regular)
        XCTAssertEqual(WidgetStep.after(minimal: false, isOpen: false, canOpen: true), .all)
        XCTAssertEqual(WidgetStep.after(minimal: false, isOpen: true, canOpen: true), .minimal)
    }

    func testTwoStatesWhenEveryWidgetFits() {
        XCTAssertEqual(WidgetStep.after(minimal: false, isOpen: false, canOpen: false), .minimal)
        XCTAssertEqual(WidgetStep.after(minimal: true, isOpen: false, canOpen: false), .regular)
    }
}
