// #claude
import XCTest
@testable import MenuBarFoldCore

final class FoldLayoutTests: XCTestCase {
    private let titles = CGRect(x: 108, y: 923, width: 288, height: 33)

    func testFoldedSymbolAndCoverFillTheTitlesWithoutOverlap() {
        let layout = FoldLayout.make(segments: [titles], limit: 645, folded: true)
        XCTAssertEqual(layout.symbol, CGRect(x: 108, y: 923, width: 24, height: 33))
        XCTAssertEqual(layout.covers, [CGRect(x: 132, y: 923, width: 264, height: 33)])
    }

    func testOpenMenusAreNotCoveredAndSymbolFollowsThem() {
        let layout = FoldLayout.make(segments: [titles], limit: 645, folded: false)
        XCTAssertTrue(layout.covers.isEmpty)
        XCTAssertEqual(layout.symbol?.minX, 396)
    }

    func testNarrowSymbolCloseToTheNotch() {
        XCTAssertEqual(FoldLayout.make(segments: [titles], limit: 416, folded: false).symbol?.width, 20)
    }

    func testNoSymbolWhenOpenMenusReachTheNotch() {
        XCTAssertNil(FoldLayout.make(segments: [titles], limit: 410, folded: false).symbol)
    }

    func testPreferencesDefaultsAndChanges() throws {
        let name = "MenuBarFoldTests-\(UUID().uuidString)"
        let store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let preferences = Preferences(store: store)
        XCTAssertEqual(preferences.widgetRule, .macButton)
        XCTAssertTrue(preferences.softensName)
        XCTAssertTrue(preferences.widgetsLeftOpen)
        XCTAssertFalse(preferences.hidesAppleLogo)
        preferences.widgetsLeftOpen = false
        XCTAssertFalse(Preferences(store: store).widgetsLeftOpen)
        preferences.widgetRule = .autoHide
        preferences.hidesAppleLogo = true
        XCTAssertEqual(Preferences(store: store).widgetRule, .autoHide)
        XCTAssertTrue(Preferences(store: store).hidesAppleLogo)
    }

    func testWhoDecidesAboutTheWidgets() throws {
        let name = "MenuBarFoldTests-\(UUID().uuidString)"
        let store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let preferences = Preferences(store: store)
        XCTAssertTrue(preferences.reopensWidgets)
        preferences.widgetsLeftOpen = false
        XCTAssertFalse(preferences.reopensWidgets, "The Mac button wins")
        preferences.widgetRule = .alwaysUnfolded
        XCTAssertTrue(preferences.reopensWidgets, "MenuBarFold wins")
        preferences.widgetsLeftOpen = true
        preferences.widgetRule = .autoHide
        XCTAssertFalse(preferences.reopensWidgets, "macOS wins")
    }
}
