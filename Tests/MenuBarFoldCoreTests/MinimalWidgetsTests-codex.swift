// #codex
import XCTest
import MenuBarFoldCore

final class MinimalWidgetsTests: XCTestCase {
    func testRelaunchAndDisablePreserveRegularModePreferences() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let regular = Preferences(store: store)
        regular.widgetsLeftOpen = true
        let setting = MinimalWidgets(store: store)
        XCTAssertFalse(setting.enabled)
        setting.enabled = true
        XCTAssertEqual(setting.step, .minimal)
        setting.select(.all)
        let reopened = MinimalWidgets(store: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertTrue(reopened.enabled)
        XCTAssertEqual(reopened.step, .minimal)
        reopened.enabled = false
        XCTAssertEqual(reopened.step, .regular)
        XCTAssertFalse(MinimalWidgets(store: store).enabled)
        XCTAssertTrue(regular.widgetsLeftOpen)
        XCTAssertEqual(regular.widgetRule, .macButton)
    }

    func testBothExpansionStepsResetOnlyOnRealSwitch() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let state = MinimalWidgets(store: store, activeApp: 10)
        state.enabled = true
        state.select(.regular)
        state.activate(10)
        XCTAssertEqual(state.step, .regular)
        XCTAssertFalse(state.shouldReopen(normalRule: true))
        state.activate(11)
        XCTAssertEqual(state.step, .minimal)
        state.select(.all)
        XCTAssertTrue(state.shouldReopen(normalRule: false))
        state.activate(12)
        XCTAssertEqual(state.step, .minimal)
        state.enabled = false
        state.activate(13)
        XCTAssertEqual(state.step, .regular)
        XCTAssertTrue(state.shouldReopen(normalRule: true))
        XCTAssertFalse(state.shouldReopen(normalRule: false))
    }
}
