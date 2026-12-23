// #claude
import AppKit
import MenuBarFoldCore

// #codex
@MainActor
final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = FeatureCommand.settings
    private let wallpaper = PreparedWallpaper()
    private var strips: [CGDirectDisplayID: [OverlayWindow]] = [:]
    private var clocks: [CGDirectDisplayID: OverlayWindow] = [:]
    private var logos: [CGDirectDisplayID: OverlayWindow] = [:]
    private var symbols: [CGDirectDisplayID: OverlayWindow] = [:]
    /// Stand in for macOS's own button for hidden widgets.
    private var tiles: [CGDirectDisplayID: OverlayWindow] = [:]
    private var names: [CGDirectDisplayID: OverlayWindow] = [:]
    private let preferences = Preferences()
    private var widget: Widget?
    private let focus = MinimalWidgets(activeApp: NSWorkspace.shared.frontmostApplication?.processIdentifier)
    private var minimal: Bool { focus.step == .minimal }
    /// Minimal is on and the widgets are covered on some display. Where they cannot be, they stay as they are.
    private var coversWidgets: Bool { minimal && !widgetCovers.isEmpty }
    private var widgetCovers: [CGDirectDisplayID: [OverlayWindow]] = [:]
    private var fallback = FallbackItem()
    /// The app whose menus were opened with the symbol. Another app starts folded, as macOS does with widgets.
    private var openedFor: pid_t?
    private var openDisplay: CGDirectDisplayID?
    /// Presses in a row that did not open the hidden widgets; reset once they open or the app changes.
    private var failedOpens = 0
    /// Where macOS's buttons for hidden widgets are, to notice presses on them.
    private var widgetButtonFrames: [CGRect] = []
    /// A press is being read; reopening the widgets now would undo it.
    private var readingPress = false
    private var watcher: BarWatcher?
    /// A second look is due shortly after a move.
    private var settling = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Without Accessibility the menus cannot be found and nothing is covered.
        if !MenuBarProbe.isTrusted { MenuBarProbe.askForTrust() }
        let widget = Widget()
        widget.changed = { [weak self] in self?.failedOpens = 0; self?.refresh() }
        widget.toggleMenus = { [weak self] in self?.toggleMenus() }
        widget.menusAreOpen = { [weak self] in self?.openedFor != nil }
        self.widget = widget
        widget.menu.delegate = self
        watcher = BarWatcher { [weak self] in self?.barMoved() }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(appChanged),
                              name: NSWorkspace.didActivateApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(desktopChanged),
                              name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(desktopChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(desktopChanged),
            name: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil)

        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            MainActor.assumeIsolated { self?.noticePress(at: NSEvent.mouseLocation) }
        }
        let update = Timer(timeInterval: 0.65, target: self, selector: #selector(refresh), userInfo: nil, repeats: true)
        RunLoop.main.add(update, forMode: .common)
        refresh()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let widget else { return }
        widget.menuNeedsUpdate(menu)
        let entry = NSMenuItem(title: "Keep Widgets Folded", action: #selector(toggleMinimalDefault), keyEquivalent: "")
        entry.toolTip = "Show only the clock and widget button at launch and when switching apps."
        entry.target = self
        entry.state = focus.enabled ? .on : .off
        menu.insertItem(entry, at: max(0, menu.numberOfItems - 2))
    }

    @objc private func toggleMinimalDefault() {
        focus.enabled.toggle()
        failedOpens = 0
        refresh()
    }

    @objc private func appChanged(_ notification: Notification) {
        // A menu bar helper or popover taking focus isn't a switch to another app.
        if let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
           app.activationPolicy == .regular {
            focus.activate(app.processIdentifier)
        }
        failedOpens = 0
        refresh()
        // The menu bar can change hands a moment after the app does; do not leave the old name standing.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.refresh() }
    }

    private var menuOwner: pid_t? { NSWorkspace.shared.menuBarOwningApplication?.processIdentifier }

    private func toggleMenus(on display: CGDirectDisplayID? = nil) {
        let target = display ?? NSScreen.main?.displayID
        openedFor = openedFor != nil && openDisplay == target ? nil : menuOwner
        openDisplay = openedFor == nil ? nil : target
        // Widgets opened over the left side take the room the menus need.
        if openedFor != nil { HiddenWidgets.hide() }
        refresh()
    }

    /// Remembers what a press on macOS's button did, once macOS has carried it out.
    private func noticePress(at point: CGPoint) {
        guard !focus.enabled, preferences.widgetRule == .macButton, !readingPress, widgetButtonFrames.contains(where: { $0.contains(point) }) else { return }
        readPress()
    }

    private func readPress() {
        readingPress = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            let buttons = HiddenWidgets.indicators()
            if !focus.enabled, !buttons.isEmpty, preferences.widgetRule == .macButton { preferences.widgetsLeftOpen = buttons.contains(where: \.isOpen) }
            readingPress = false
            failedOpens = 0
            refresh()
        }
    }

    /// Reopens the hidden widgets after macOS folded them, unless they were left folded or the menus are in use.
    private func keepWidgetsOpen(_ indicators: [HiddenWidgets.Indicator]) {
        guard focus.shouldReopen(normalRule: preferences.reopensWidgets), !readingPress, openedFor == nil, MenuBarProbe.isTrusted else { return }
        guard indicators.contains(where: { !$0.isOpen }) else { failedOpens = 0; return }
        guard failedOpens < 3, !MenuBarProbe.isMenuOpen() else { return }
        HiddenWidgets.show()
        failedOpens += 1
    }

    /// Widgets left open would spread over the left side, where the cover is not meant to reach.
    private func keepWidgetsFolded(_ indicators: [HiddenWidgets.Indicator]) {
        guard indicators.contains(where: \.isOpen) else { failedOpens = 0; return }
        guard failedOpens < 3, !MenuBarProbe.isMenuOpen() else { return }
        HiddenWidgets.hide()
        failedOpens += 1
    }

    @objc private func desktopChanged() {
        refresh()
    }

    /// Follows macOS's widgets as they move, and looks again once they have settled.
    /// Leaves reopening them to the regular refresh: several moves in a row would use up its attempts.
    private func barMoved() {
        guard !settling else { return }
        settling = true
        update(reopening: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.settling = false
            self?.update(reopening: false)
        }
    }

    @objc private func refresh() {
        watcher?.keepWatching()
        update(reopening: true)
    }

    private func update(reopening: Bool) {
        let fold = settings.isEnabled(.fold)
        let clock = settings.isEnabled(.clock)
        let screens = NSScreen.screens
        let surfaces = MenuBarProbe.isTrusted ? MenuBarSurface.read(screens) : [:]

        if openedFor != nil, !fold || openedFor != menuOwner || openDisplay.flatMap({ surfaces[$0] }) == nil { openedFor = nil }
        let foldDisplays = fold ? Set(surfaces.keys) : []
        for id in Array(strips.keys) where !foldDisplays.contains(id) {
            strips.removeValue(forKey: id)?.forEach { $0.orderOut(nil) }
            logos.removeValue(forKey: id)?.orderOut(nil)
            symbols.removeValue(forKey: id)?.orderOut(nil)
            names.removeValue(forKey: id)?.orderOut(nil)
        }
        for id in Array(tiles.keys) where surfaces[id] == nil { tiles.removeValue(forKey: id)?.orderOut(nil) }
        for id in Array(widgetCovers.keys) where surfaces[id] == nil { clearCovers(id) }
        let clockDisplays = clock ? Set(surfaces.keys) : []
        for id in Array(clocks.keys) where !clockDisplays.contains(id) {
            clocks.removeValue(forKey: id)?.orderOut(nil)
        }

        let widgetButtons = MenuBarProbe.isTrusted ? HiddenWidgets.indicators() : []
        widgetButtonFrames = widgetButtons.map { Geometry.cocoaRect(fromAX: $0.frame, primaryHeight: screens.first?.frame.maxY ?? 0) }
        let timestamp = ClockText.make(Date())
        for screen in screens {
            guard let id = screen.displayID, let surface = surfaces[id] else { continue }
            let strip = wallpaper.strip(for: screen)
            let overflow = zip(widgetButtonFrames, widgetButtons).first { surface.frame.contains(CGPoint(x: $0.0.midX, y: $0.0.midY)) }
            let isOpen = overflow?.1.isOpen ?? false
            let gap = updateCovers(id, surface: surface, overflow: overflow?.0, isOpen: isOpen, screen: screen, strip: strip)
            // Beside the clock when only that shows, and when every widget fits, as macOS then removes its button.
            let place = minimal || overflow == nil ? gap ?? overflow?.0 : overflow?.0
            updateTile(id, button: strip == nil ? nil : place, isOpen: isOpen, canOpen: overflow != nil,
                       bar: surface.frame, screen: screen, strip: strip)
            if fold {
                let folded = openedFor == nil || openDisplay != id
                let menu = menuLayout(on: screen, surface: surface, screens: screens)
                var layout = FoldLayout.empty
                var logo: CGRect?
                var logoCoverage: CGFloat = 1
                var name: CGRect?
                // An unknown wallpaper or unknown status positions leave the native controls visible.
                if strip != nil, let menu,
                   let statusStart = ShownWidgets.start(reported: surface.statusStart, overflow: overflow?.0, isOpen: isOpen) {
                    let notch = notchRange(screen)
                    let segments = Geometry.foldedSegments(span: menu.span, bar: surface.frame,
                                                           statusStart: statusStart, notch: notch)
                    let end = segments.last?.maxX ?? 0
                    let limit = notch.map { end <= $0.lowerBound ? min($0.lowerBound, statusStart) : statusStart } ?? statusStart
                    layout = FoldLayout.make(segments: segments, limit: limit, folded: folded)
                    // macOS's highlight for an open menu reaches a few points left of the name's item.
                    let split = menu.name.minX - 4
                    let hidesLogo = preferences.hidesAppleLogo && folded && !segments.isEmpty
                    if hidesLogo || preferences.softensName {
                        logo = CGRect(x: surface.frame.minX + menu.logo.minX, y: surface.frame.minY,
                                      width: split - menu.logo.minX, height: surface.frame.height)
                        logoCoverage = hidesLogo ? 1 : 1 - Quiet.nameOpacity
                    }
                    if preferences.softensName, menu.span.lowerBound > split {
                        name = CGRect(x: surface.frame.minX + split, y: surface.frame.minY,
                                      width: menu.span.lowerBound - split, height: surface.frame.height)
                    }
                }
                updateFold(id, frames: layout.covers, screen: screen, strip: strip)
                updateLogo(id, frame: logo, coverage: logoCoverage, screen: screen, strip: strip)
                updateName(id, frame: name, screen: screen, strip: strip)
                updateSymbol(id, frame: layout.symbol, screen: screen, strip: strip)
            }
            if clock {
                updateClock(id, frame: strip == nil ? nil : surface.clock, text: timestamp, screen: screen, strip: strip)
            }
        }
        if !surfaces.isEmpty { fallback.update(tileShown: tiles.values.contains(where: \.isVisible), now: Date()) }
        widget?.isShown = fallback.isShown || !MenuBarProbe.isTrusted
        foldWhenThereIsNoSymbol(surfaces)
        if reopening {
            if coversWidgets { keepWidgetsFolded(widgetButtons) } else { keepWidgetsOpen(widgetButtons) }
        }
    }

    /// Long menus can leave no room for the symbol that folds them again.
    private func foldWhenThereIsNoSymbol(_ surfaces: [CGDirectDisplayID: MenuBarSurface]) {
        guard openedFor != nil, openDisplay.flatMap({ symbols[$0] })?.isVisible != true, !MenuBarProbe.isMenuOpen(),
              !surfaces.values.contains(where: { $0.frame.insetBy(dx: 0, dy: -4).contains(NSEvent.mouseLocation) }) else { return }
        openedFor = nil
        refresh()
    }

    /// Offsets from the left edge of the screen: the menus, the logo and the name's item.
    private typealias FrontMenu = (span: ClosedRange<CGFloat>, logo: CGRect, name: CGRect)

    private func menuLayout(on screen: NSScreen, surface: MenuBarSurface, screens: [NSScreen]) -> FrontMenu? {
        let local = screens.count > 1 ? surface.localMenuItems(primaryHeight: screens.first?.frame.maxY ?? 0) : []
        let items = local.isEmpty ? MenuBarProbe.frontAppMenuItems() : local
        guard items.count > 2, !items[1].isEmpty else { return nil }
        let name = items[1]
        guard screen.frame.contains(CGPoint(x: name.midX, y: name.midY)),
              let span = Geometry.menuSpanOffsets(items: items, screenMinX: screen.frame.minX)
        else { return nil }
        return (span, items[0].offsetBy(dx: -screen.frame.minX, dy: 0), name.offsetBy(dx: -screen.frame.minX, dy: 0))
    }

    private func notchRange(_ screen: NSScreen) -> ClosedRange<CGFloat>? {
        guard let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else { return nil }
        let start = screen.frame.minX + left.width
        let end = screen.frame.maxX - right.width
        return start < end ? start...end : nil
    }

    private func updateFold(_ id: CGDirectDisplayID, frames: [CGRect], screen: NSScreen, strip: NSImage?) {
        var windows = strips[id] ?? []
        if windows.count > frames.count {
            windows.suffix(windows.count - frames.count).forEach { $0.orderOut(nil) }
            windows.removeLast(windows.count - frames.count)
        }
        while windows.count < frames.count { windows.append(window(for: MenuCoverView(), clickable: true)) }
        for (index, frame) in frames.enumerated() {
            position(windows[index], frame: frame, screen: screen, strip: strip)
        }
        strips[id] = windows
    }

    /// Dims macOS's own letters. Click-through, so the name still opens the app's own menu.
    private func updateName(_ id: CGDirectDisplayID, frame: CGRect?, screen: NSScreen, strip: NSImage?) {
        guard let frame else { names[id]?.orderOut(nil); return }
        let panel = names[id] ?? window(for: WallpaperSliceView())
        names[id] = panel
        (panel.contentView as? WallpaperSliceView)?.coverage = 1 - Quiet.nameOpacity
        position(panel, frame: frame, screen: screen, strip: strip)
    }

    /// Click-through, so the hidden or softened logo still opens the Apple menu.
    private func updateLogo(_ id: CGDirectDisplayID, frame: CGRect?, coverage: CGFloat, screen: NSScreen, strip: NSImage?) {
        guard let frame else { logos[id]?.orderOut(nil); return }
        let panel = logos[id] ?? window(for: WallpaperSliceView())
        logos[id] = panel
        (panel.contentView as? WallpaperSliceView)?.coverage = coverage
        position(panel, frame: frame, screen: screen, strip: strip)
    }

    private func updateSymbol(_ id: CGDirectDisplayID, frame: CGRect?, screen: NSScreen, strip: NSImage?) {
        guard let frame else { symbols[id]?.orderOut(nil); return }
        let panel = symbols[id] ?? window(for: FoldSymbolView(), clickable: true)
        symbols[id] = panel
        if let view = panel.contentView as? FoldSymbolView {
            view.folded = openedFor == nil || openDisplay != id
            view.action = { [weak self] in self?.toggleMenus(on: id) }
        }
        position(panel, frame: frame, screen: screen, strip: strip)
    }

    private func clearCovers(_ id: CGDirectDisplayID) {
        widgetCovers.removeValue(forKey: id)?.forEach { $0.orderOut(nil) }
    }

    /// In Minimal, covers every widget. Returns the place for MenuBarFold's tile beside the clock.
    private func updateCovers(_ id: CGDirectDisplayID, surface: MenuBarSurface, overflow: CGRect?, isOpen: Bool,
                              screen: NSScreen, strip: NSImage?) -> CGRect? {
        var slots = ShownWidgets.filter(surface.widgetSlots, overflow: overflow, isOpen: isOpen)
        // The tile leaves macOS's button for the clock in Minimal, so that needs a cover as well.
        if let overflow { slots.append(overflow) }
        guard let clock = surface.clock, let strip,
              let layout = WidgetCurtain(bar: surface.frame, clock: clock, slots: slots, overflow: nil,
                                         indicators: surface.privacyIndicators, minimal: minimal)
        else { clearCovers(id); return nil }
        // Over the covered widgets there is room for a gap to the clock; otherwise only macOS's own gap is free.
        let tile = layout.button
        let covers = layout.covers
        var windows = widgetCovers[id] ?? []
        while windows.count > covers.count { windows.removeLast().orderOut(nil) }
        for (index, rect) in covers.enumerated() {
            if index == windows.count { windows.append(window(for: MenuCoverView(), clickable: true)) }
            position(windows[index], frame: rect, screen: screen, strip: strip)
        }
        widgetCovers[id] = windows.isEmpty ? nil : windows
        return tile
    }

    /// The one widget button. It covers macOS's own and works in its place.
    private func updateTile(_ id: CGDirectDisplayID, button: CGRect?, isOpen: Bool, canOpen: Bool, bar: CGRect,
                            screen: NSScreen, strip: NSImage?) {
        guard let button else { tiles[id]?.orderOut(nil); return }
        let panel = tiles[id] ?? window(for: WidgetTileView(), clickable: true)
        tiles[id] = panel
        if let view = panel.contentView as? WidgetTileView {
            view.next = WidgetStep.after(minimal: minimal, isOpen: isOpen, canOpen: canOpen)
            view.isActive = screen == NSScreen.main
            view.menu = widget?.menu
            view.action = { [weak self] step in self?.take(step) }
        }
        position(panel, frame: CGRect(x: button.minX, y: bar.minY, width: button.width, height: bar.height), screen: screen, strip: strip)
    }

    private func take(_ step: WidgetStep) {
        guard !readingPress else { return }
        failedOpens = 0
        focus.select(step)
        switch step {
        case .regular:
            refresh()
        case .all:
            HiddenWidgets.show()
            readPress()
        case .minimal:
            HiddenWidgets.hide()
            if !focus.enabled, preferences.widgetRule == .macButton { preferences.widgetsLeftOpen = false }
            refresh()
        }
    }

    private func updateClock(_ id: CGDirectDisplayID, frame: CGRect?, text: ClockText, screen: NSScreen, strip: NSImage?) {
        guard let frame else {
            clocks[id]?.orderOut(nil)
            return
        }
        let panel = clocks[id] ?? window(for: ClockView())
        clocks[id] = panel
        (panel.contentView as? ClockView)?.text = text
        position(panel, frame: frame, screen: screen, strip: strip)
    }

    private func window(for view: WallpaperSliceView, clickable: Bool = false) -> OverlayWindow {
        let panel = OverlayWindow()
        panel.ignoresMouseEvents = !clickable
        panel.contentView = view
        return panel
    }

    private func position(_ panel: OverlayWindow, frame: CGRect, screen: NSScreen, strip: NSImage?) {
        if let view = panel.contentView as? WallpaperSliceView {
            view.screen = screen
            view.strip = strip
        }
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
            panel.contentView?.needsDisplay = true
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}

if let result = FeatureCommand.run(Array(CommandLine.arguments.dropFirst())) { exit(result) }

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let controller = Controller()
    app.delegate = controller
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(controller) { app.run() }
}
