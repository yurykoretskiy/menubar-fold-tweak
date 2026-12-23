// #claude
import AppKit
import ApplicationServices

/// macOS 27 folds menu bar widgets that do not fit beside the notch and offers a button to show them.
/// Measured 22 Dec 2026: it folds them again on every app switch. The button's identifier ends in
/// "-expanded" while they are shown.
enum HiddenWidgets {
    private static let folded = "menu-bar-overflow-indicator"
    private static let open = "menu-bar-overflow-indicator-expanded"

    /// macOS's button on one display: its frame (top-left origin) and whether the widgets are shown.
    struct Indicator {
        let frame: CGRect
        let isOpen: Bool
    }

    static func show() { press(folded) }
    static func hide() { press(open) }

    static func indicators() -> [Indicator] {
        buttons(folded, open).compactMap { button in
            frame(button).map { Indicator(frame: $0, isOpen: value(button, kAXIdentifierAttribute) as? String == open) }
        }
    }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        guard let point = value(element, kAXPositionAttribute), let size = value(element, kAXSizeAttribute),
              CFGetTypeID(point) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(point as! AXValue, .cgPoint, &rect.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &rect.size), !rect.isEmpty else { return nil }
        return rect
    }

    private static func press(_ identifier: String) {
        buttons(identifier).forEach { AXUIElementPerformAction($0, kAXPressAction as CFString) }
    }

    private static func buttons(_ identifiers: String...) -> [AXUIElement] {
        guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { return [] }
        let app = AXUIElementCreateApplication(agent.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 0.2)
        let rows = value(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        return rows.flatMap { value($0, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
            .filter { identifiers.contains(value($0, kAXIdentifierAttribute) as? String ?? "") }
    }

    private static func value(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, key as CFString, &result) == .success ? result : nil
    }
}
