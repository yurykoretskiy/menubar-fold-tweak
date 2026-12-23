// #claude
import AppKit
import ApplicationServices
import MenuBarFoldCore

/// Reads menu bar frames through Accessibility. Frames are returned in Cocoa coords.
enum MenuBarProbe {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func askForTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    private static var primaryHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }

    private static func frame(of element: AXUIElement) -> CGRect? {
        var posValue: CFTypeRef?
        var sizeValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posValue) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeValue) == .success,
              let posValue, let sizeValue else { return nil }
        var point = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(posValue as! AXValue, .cgPoint, &point)
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        return Geometry.cocoaRect(fromAX: CGRect(origin: point, size: size), primaryHeight: primaryHeight)
    }

    private static func children(of element: AXUIElement, attribute: String) -> [AXUIElement] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success, let value else { return [] }
        if CFGetTypeID(value) == AXUIElementGetTypeID() {
            var kids: CFTypeRef?
            guard AXUIElementCopyAttributeValue(value as! AXUIElement, kAXChildrenAttribute as CFString, &kids) == .success else { return [] }
            return kids as? [AXUIElement] ?? []
        }
        return value as? [AXUIElement] ?? []
    }

    /// Frames of the menu bar items on screen: [Apple, AppName, File, ...].
    /// The app that owns the menu bar can differ from the front one: a screenshot tool or another
    /// menu bar app comes to the front without menus, while the previous app's menus stay visible.
    static func frontAppMenuItems() -> [CGRect] {
        guard let app = NSWorkspace.shared.menuBarOwningApplication else { return [] }
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        return children(of: ax, attribute: kAXMenuBarAttribute).compactMap(frame(of:))
    }

    /// Apple's clock. macOS 27 (measured 2026-12-06): every right-side item is an unnamed AXGroup
    /// of com.apple.MenuBarAgent; the clock is the rightmost one. Older systems: Control Center id.
    static func clockFrame() -> CGRect? {
        if let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first {
            let ax = AXUIElementCreateApplication(agent.processIdentifier)
            let groups = children(of: ax, attribute: "AXExtrasMenuBar").filter { item in
                var role: CFTypeRef?
                AXUIElementCopyAttributeValue(item, kAXRoleAttribute as CFString, &role)
                return (role as? String) == "AXGroup"
            }
            if let rightmost = groups.compactMap(frame(of:)).filter({ $0.width > 0 }).max(by: { $0.maxX < $1.maxX }) {
                return rightmost
            }
        }
        return controlCenterItem("com.apple.menuextra.clock")
    }

    /// Frame of one Control Center item, e.g. "com.apple.menuextra.clock" or ".battery".
    static func controlCenterItem(_ identifier: String) -> CGRect? {
        guard let cc = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.controlcenter").first else { return nil }
        let ax = AXUIElementCreateApplication(cc.processIdentifier)
        for item in children(of: ax, attribute: "AXExtrasMenuBar") {
            var id: CFTypeRef?
            AXUIElementCopyAttributeValue(item, "AXIdentifier" as CFString, &id)
            if (id as? String) == identifier, let f = frame(of: item), f.width > 0 { return f }
        }
        return nil
    }

    /// True while a menu is open (pop-up menu windows sit at the pop-up menu level). No permission needed.
    static func isMenuOpen() -> Bool {
        let level = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.contains { ($0[kCGWindowLayer as String] as? Int) == level }
    }
}

extension NSScreen {
    /// Fallback menu bar row height when no item has been measured on this screen yet.
    /// Measured 2026-12-06: notch screen 33 pt (safe inset reports 32), ARZOPA 30 pt (reports 0).
    var fallbackBarHeight: CGFloat {
        if safeAreaInsets.top > 0 { return safeAreaInsets.top + 1 }
        let reserved = frame.maxY - visibleFrame.maxY
        return reserved > 0 ? reserved : 30
    }

    /// Left edge of the notch, if any.
    var notchMinX: CGFloat? {
        guard let left = auxiliaryTopLeftArea, safeAreaInsets.top > 0 else { return nil }
        return frame.minX + left.width
    }
}
