// #codex
import AppKit
import ApplicationServices
import MenuBarFoldCore

struct MenuBarSurface {
    let frame: CGRect
    let statusStart: CGFloat?
    let clock: CGRect?
    var widgetSlots: [CGRect] = []
    var privacyIndicators: [CGRect] = []

    static func read(_ screens: [NSScreen]) -> [CGDirectDisplayID: MenuBarSurface] {
        let usesAgent = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27
        let height = screens.first?.frame.maxY ?? 0
        if !usesAgent {
            let clock = MenuBarProbe.clockFrame()
            return Dictionary(uniqueKeysWithValues: screens.compactMap { screen in
                guard let id = screen.displayID else { return nil }
                let bar = CGRect(x: screen.frame.minX, y: screen.frame.maxY - screen.fallbackBarHeight,
                                 width: screen.frame.width, height: screen.fallbackBarHeight)
                let localClock = clock.flatMap { contains($0, in: bar) ? $0 : nil }
                return (id, MenuBarSurface(frame: bar, statusStart: localClock?.minX ?? bar.maxX, clock: localClock))
            })
        }

        guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { return [:] }
        let nativeWindows = visibleMenuWindows(pid: agent.processIdentifier)
        let ax = AXUIElementCreateApplication(agent.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.08)
        let statusRows = children(ax, key: kAXWindowsAttribute).compactMap { element -> (CGRect, AXUIElement)? in
            frame(element).map { ($0, element) }
        }
        let desktopAutoHide = UserDefaults.standard.bool(forKey: "_HIHideMenuBar")
        let fallbackClock = MenuBarProbe.clockFrame()

        return Dictionary(uniqueKeysWithValues: screens.compactMap { screen in
            guard let id = screen.displayID else { return nil }
            let display = CGDisplayBounds(id)
            let shape = nativeWindows.first { isTopRow($0, of: display) }
            // A permanently visible desktop bar can reserve space even when WindowServer omits its transparent surface.
            let reserved = screen.frame.maxY - screen.visibleFrame.maxY
            guard let bar = shape.map({ Geometry.cocoaRect(fromAX: $0, primaryHeight: height) })
                ?? (!desktopAutoHide && reserved > max(18, screen.safeAreaInsets.top)
                    ? CGRect(x: screen.frame.minX, y: screen.frame.maxY - reserved, width: screen.frame.width, height: reserved)
                    : nil)
            else { return nil }

            let row = statusRows.first { isTopRow($0.0, of: display) }?.1
            let slots = row.map { children($0, key: kAXChildrenAttribute) } ?? []
            var statusStart: CGFloat?
            var clock: CGRect?
            var widgets = [CGRect]()
            var indicators = [CGRect]()
            for slot in slots {
                guard let rect = frame(slot).map({ Geometry.cocoaRect(fromAX: $0, primaryHeight: height) }),
                      contains(rect, in: bar), rect.minX > bar.minX + 35
                else { continue }
                let identifier = attribute(slot, key: kAXIdentifierAttribute) as? String
                let role = attribute(slot, key: kAXRoleAttribute) as? String
                guard role == kAXGroupRole || identifier == "menu-bar-overflow-indicator" else { continue }
                statusStart = min(statusStart ?? rect.minX, rect.minX)

                let descendants = children(slot, key: kAXChildrenAttribute)
                let nodes = [slot] + descendants + descendants.flatMap { children($0, key: kAXChildrenAttribute) }
                let ids = nodes.compactMap { attribute($0, key: kAXIdentifierAttribute) as? String }
                if ids.contains("com.apple.menuextra.audiovideo") {
                    indicators.append(rect)
                } else if !ids.contains("com.apple.menuextra.clock"), role == kAXGroupRole {
                    widgets.append(rect)
                }
                if let item = clockElement(slot, depth: 3),
                   let clockRect = frame(item).map({ Geometry.cocoaRect(fromAX: $0, primaryHeight: height) }),
                   contains(clockRect, in: bar) {
                    clock = clockRect
                }
            }
            if clock == nil { clock = fallbackClock.flatMap { contains($0, in: bar) ? $0 : nil } }
            return (id, MenuBarSurface(frame: bar, statusStart: statusStart, clock: clock, widgetSlots: widgets, privacyIndicators: indicators))
        })
    }

    private static func visibleMenuWindows(pid: pid_t) -> [CGRect] {
        let layer = Int(CGWindowLevelForKey(.mainMenuWindow))
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.compactMap { window in
            guard window[kCGWindowOwnerPID as String] as? Int == Int(pid),
                  window[kCGWindowLayer as String] as? Int == layer,
                  (window[kCGWindowAlpha as String] as? Double ?? 0) > 0.05,
                  let bounds = window[kCGWindowBounds as String] as? [String: Any] else { return nil }
            return CGRect(dictionaryRepresentation: bounds as CFDictionary)
        }
    }

    // On separate Spaces the inactive display may still show another app's menu.
    // Hit the uncovered native name, then read its siblings in AX coordinates.
    func localMenuItems(primaryHeight: CGFloat) -> [CGRect] {
        var item: AXUIElement?
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.1)
        guard AXUIElementCopyElementAtPosition(system, Float(frame.minX + 50),
                                               Float(primaryHeight - frame.midY), &item) == .success,
              let item, let parent = Self.attribute(item, key: kAXParentAttribute),
              CFGetTypeID(parent) == AXUIElementGetTypeID() else { return [] }
        let bar = parent as! AXUIElement
        guard Self.attribute(bar, key: kAXRoleAttribute) as? String == kAXMenuBarRole else { return [] }
        let items = Self.children(bar, key: kAXChildrenAttribute)
        guard items.count > 2, CFEqual(items[1], item) else { return [] }
        return items.compactMap(Self.frame).map { Geometry.cocoaRect(fromAX: $0, primaryHeight: primaryHeight) }
    }

    private static func isTopRow(_ candidate: CGRect, of display: CGRect) -> Bool {
        abs(candidate.minX - display.minX) < 4 && abs(candidate.minY - display.minY) < 4
            && abs(candidate.width - display.width) < 8 && (15...80).contains(candidate.height)
    }

    private static func contains(_ item: CGRect, in row: CGRect) -> Bool {
        !item.isEmpty && item.width <= row.width && row.contains(CGPoint(x: item.midX, y: item.midY))
    }

    private static func clockElement(_ element: AXUIElement, depth: Int) -> AXUIElement? {
        if attribute(element, key: kAXIdentifierAttribute) as? String == "com.apple.menuextra.clock" { return element }
        guard depth > 0,
              let nested = children(element, key: kAXChildrenAttribute).first else { return nil }
        return clockElement(nested, depth: depth - 1)
    }

    private static func children(_ element: AXUIElement, key: String) -> [AXUIElement] {
        attribute(element, key: key) as? [AXUIElement] ?? []
    }

    private static func attribute(_ element: AXUIElement, key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success ? value : nil
    }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        guard let point = attribute(element, key: kAXPositionAttribute),
              let size = attribute(element, key: kAXSizeAttribute),
              CFGetTypeID(point) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(point as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: origin, size: extent)
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
