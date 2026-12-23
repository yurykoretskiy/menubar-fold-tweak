// #codex
import XCTest
import MenuBarFoldCore

final class FeaturesTests: XCTestCase {
    func testNativeClockAndFoldingByDefaultWithIndependentOverrides() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let settings = FeatureSettings(directory: directory)
        XCTAssertTrue(settings.isEnabled(.fold))
        XCTAssertFalse(settings.isEnabled(.clock))

        try settings.set(.fold, enabled: false)
        XCTAssertFalse(FeatureSettings(directory: directory).isEnabled(.fold))
        XCTAssertFalse(settings.isEnabled(.clock))
        try settings.set(.clock, enabled: true)
        XCTAssertTrue(FeatureSettings(directory: directory).isEnabled(.clock))
        XCTAssertFalse(settings.isEnabled(.fold))
        try settings.set(.clock, enabled: false)
        try settings.set(.fold, enabled: true)
        XCTAssertTrue(settings.isEnabled(.fold))
        XCTAssertFalse(settings.isEnabled(.clock))
    }

    func testFoldDoesNotCoverNotchOrVisibleStatusItems() {
        let bar = CGRect(x: 0, y: 923, width: 1470, height: 33)
        XCTAssertEqual(
            Geometry.foldedSegments(span: 120...820, bar: bar, statusStart: 790, notch: 690...750),
            [CGRect(x: 120, y: 923, width: 570, height: 33), CGRect(x: 750, y: 923, width: 40, height: 33)]
        )
    }

    func testExternalFoldUsesItsOwnLeftEdgeAndStatusBoundary() {
        let bar = CGRect(x: -900, y: 120, width: 900, height: 30)
        XCTAssertEqual(
            Geometry.foldedSegments(span: 110...710, bar: bar, statusStart: -410, notch: nil),
            [CGRect(x: -790, y: 120, width: 380, height: 30)]
        )
    }
}
