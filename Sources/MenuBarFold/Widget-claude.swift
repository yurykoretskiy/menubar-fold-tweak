// #claude
import AppKit
import MenuBarFoldCore
import ServiceManagement

/// MenuBarFold's settings menu, and the ordinary menu bar item used when the tile has no place.
@MainActor
final class Widget: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let features = FeatureCommand.settings
    private let preferences = Preferences()
    var changed: () -> Void = {}
    var toggleMenus: () -> Void = {}
    var menusAreOpen: () -> Bool = { false }

    let menu = NSMenu()
    /// Left out of the bar while the tile shows, so it takes no room from other widgets.
    var isShown: Bool {
        get { item.isVisible }
        set { if item.isVisible != newValue { item.isVisible = newValue } }
    }

    static let icon = Bundle.main.image(forResource: "menubar-icon")
        ?? NSImage(systemSymbolName: "menubar.rectangle", accessibilityDescription: nil)

    /// The icon inverted: only the square's frame, with two arrows inside, in lines as wide as the other widgets'.
    static func frameIcon(color: NSColor, pointsRight: Bool) -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            color.set()
            let frame = NSBezierPath(roundedRect: rect.insetBy(dx: 1.75, dy: 1.75), xRadius: 3.5, yRadius: 3.5)
            frame.lineWidth = 1.5
            frame.stroke()
            let arrows = NSBezierPath()
            let tip: CGFloat = pointsRight ? 1.5 : -1.5
            for x in [rect.midX - 2, rect.midX + 2] {
                arrows.move(to: NSPoint(x: x - tip, y: rect.midY + 3))
                arrows.line(to: NSPoint(x: x + tip, y: rect.midY))
                arrows.line(to: NSPoint(x: x - tip, y: rect.midY - 3))
            }
            arrows.lineWidth = 1.5
            arrows.lineCapStyle = .round
            arrows.lineJoinStyle = .round
            arrows.stroke()
            return true
        }
    }

    override init() {
        super.init()
        item.autosaveName = "MenuBarFold"
        item.isVisible = false
        let icon = Self.frameIcon(color: .black, pointsRight: false)
        icon.isTemplate = true
        item.button?.image = icon
        item.button?.toolTip = "MenuBarFold"
        item.button?.setAccessibilityLabel("MenuBarFold")
        menu.delegate = self
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let fold = features.isEnabled(.fold)
        if !MenuBarProbe.isTrusted {
            add(menu, "Allow Accessibility…", #selector(allow))
            menu.addItem(.separator())
        }
        menu.addItem(.sectionHeader(title: "App menus"))
        add(menu, "Fold Menus Behind the App Name", #selector(toggleFold), on: fold)
        if fold {
            add(menu, "Hide Apple Logo Too", #selector(toggleLogo), on: preferences.hidesAppleLogo)
            add(menu, "Soften Logo and App Name", #selector(toggleSoft), on: preferences.softensName)
            add(menu, menusAreOpen() ? "Fold Now" : "Unfold Now", #selector(toggleNow))
        }
        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: "Hidden widgets: who wins"))
        let rule = preferences.widgetRule
        add(menu, "My Button: Keep My Last Press", #selector(macButtonWins), on: rule == .macButton)
        add(menu, "MenuBarFold: Always Unfolded", #selector(alwaysUnfolded), on: rule == .alwaysUnfolded)
        add(menu, "macOS: Auto-Hide", #selector(autoHide), on: rule == .autoHide)
        menu.addItem(.separator())
        add(menu, "Start at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(menu, "Quit MenuBarFold", #selector(quit))
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, on: Bool = false) {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        entry.target = self
        entry.state = on ? .on : .off
    }

    @objc private func allow() { MenuBarProbe.askForTrust() }
    @objc private func toggleFold() {
        do { try features.set(.fold, enabled: !features.isEnabled(.fold)) } catch { report(error) }
        changed()
    }
    @objc private func toggleLogo() { preferences.hidesAppleLogo.toggle(); changed() }
    @objc private func toggleNow() { toggleMenus() }
    @objc private func toggleSoft() { preferences.softensName.toggle(); changed() }
    @objc private func macButtonWins() { preferences.widgetRule = .macButton; changed() }
    @objc private func alwaysUnfolded() { preferences.widgetRule = .alwaysUnfolded; changed() }
    @objc private func autoHide() { preferences.widgetRule = .autoHide; HiddenWidgets.hide() }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { report(error) }
    }
    @objc private func quit() { NSApp.terminate(nil) }

    private func report(_ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        NSAlert(error: error).runModal()
    }
}
