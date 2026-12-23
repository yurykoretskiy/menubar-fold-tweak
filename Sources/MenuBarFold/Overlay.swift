// #claude
import AppKit
import MenuBarFoldCore

/// Borderless window, click-through unless told otherwise, just above the menu bar's items, on every desktop.
/// Full-screen Spaces are left out: their bar does not show the wallpaper.
final class OverlayWindow: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        isReleasedWhenClosed = false
    }
}

/// Paints the prepared wallpaper strip under its frame, so the bar looks empty there.
class WallpaperSliceView: NSView {
    var screen: NSScreen?
    /// Below 1 it only dims what macOS draws underneath.
    var coverage: CGFloat = 1 { didSet { if coverage != oldValue { needsDisplay = true } } }
    var strip: NSImage? { didSet { if strip !== oldValue { needsDisplay = true; markColor = Self.markColor(on: strip) } } }
    /// White on dark wallpapers, black on bright ones.
    private(set) var markColor = NSColor.white

    private static func markColor(on strip: NSImage?) -> NSColor {
        guard let picture = strip?.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let pixel = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return .white }
        pixel.draw(picture, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        guard let rgb = pixel.data?.assumingMemoryBound(to: UInt8.self) else { return .white }
        let brightness = (0.2126 * Double(rgb[0]) + 0.7152 * Double(rgb[1]) + 0.0722 * Double(rgb[2])) / 255
        return brightness > 0.6 ? .black : .white
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let screen, let window, let strip else { return }
        // Strips span the whole display width and the height of its menu bar.
        let scale = strip.size.width / screen.frame.width
        strip.draw(in: bounds, from: CGRect(x: (window.frame.minX - screen.frame.minX) * scale, y: 0,
                                            width: window.frame.width * scale, height: strip.size.height),
                   operation: .copy, fraction: coverage)
    }
}

/// The covered menus. Swallows clicks, so a hidden menu never opens by accident.
final class MenuCoverView: WallpaperSliceView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
}

/// How strongly MenuBarFold's own marks show in the bar: quiet hints, not something that draws the eye.
enum Quiet {
    static let opacity: CGFloat = 0.5
    /// The Apple logo and the app's name stay easier to read than the arrows.
    static let nameOpacity: CGFloat = 0.6
}

/// The fold symbol beside the app name: a thin, greyish double chevron.
final class FoldSymbolView: WallpaperSliceView {
    var folded = true { didSet { if folded != oldValue { needsDisplay = true } } }
    var action: () -> Void = {}

    override func draw(_ dirtyRect: NSRect) {
        // Folded, it covers the start of the first title. Open, it only needs a trace of colour to receive clicks.
        if folded { super.draw(dirtyRect) } else { NSColor(white: 0.5, alpha: 0.02).setFill(); bounds.fill() }
        let style = NSImage.SymbolConfiguration(pointSize: 11, weight: .light)
            .applying(.init(paletteColors: [markColor]))
        guard let symbol = NSImage(systemSymbolName: folded ? "chevron.right.2" : "chevron.left.2", accessibilityDescription: nil)?
            .withSymbolConfiguration(style) else { return }
        symbol.draw(in: NSRect(x: (bounds.width - symbol.size.width) / 2, y: (bounds.height - symbol.size.height) / 2,
                               width: symbol.size.width, height: symbol.size.height),
                    from: .zero, operation: .sourceOver, fraction: Quiet.opacity)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { action() }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { folded ? "Show app menus" : "Hide app menus" }
    override func accessibilityPerformPress() -> Bool { action(); return true }
}

/// MenuBarFold's one widget button, in the place of macOS's. The arrows point where the widgets go:
/// left when a click shows more of them, right when it hides them. A right click opens the settings.
final class WidgetTileView: WallpaperSliceView {
    var next = WidgetStep.all { didSet { if next != oldValue { needsDisplay = true } } }
    var action: (WidgetStep) -> Void = { _ in }
    /// macOS dims the widgets on every screen but the one in use.
    var isActive = true { didSet { if isActive != oldValue { needsDisplay = true } } }

    /// Coloured like macOS's own widgets. Measured 22 Dec 2026 on wallpaper (53, 83, 195): (231, 242, 255) on the
    /// screen in use; elsewhere (118, 146, 255), a quarter of white added to the wallpaper rather than laid over it.
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let side = min(bounds.width, 18)
        let addsLight = !isActive && markColor == .white
        Widget.frameIcon(color: markColor, pointsRight: next == .minimal)
            .draw(in: NSRect(x: (bounds.width - side) / 2, y: (bounds.height - side) / 2, width: side, height: side),
                  from: .zero, operation: addsLight ? .plusLighter : .sourceOver, fraction: isActive ? 0.88 : addsLight ? 0.25 : 0.35)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { showSettings() } else { action(next) }
    }
    override func rightMouseDown(with event: NSEvent) { showSettings() }
    /// A few points below the bar: any higher and macOS cuts off the first line.
    private func showSettings() { menu?.popUp(positioning: nil, at: NSPoint(x: 0, y: -6), in: self) }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? {
        switch next {
        case .regular: "Show regular widgets"
        case .all: "Show hidden menu bar widgets"
        case .minimal: "Show only the clock"
        }
    }
    override func accessibilityPerformPress() -> Bool { action(next); return true }
    override func accessibilityPerformShowMenu() -> Bool { showSettings(); return true }
}

/// Wallpaper slice plus the two-tone clock text, right-aligned like Apple's clock.
final class ClockView: WallpaperSliceView {
    var text = ClockText.make(Date()) { didSet { if text != oldValue { needsDisplay = true } } }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let style = ClockStyle.forDarkAppearance(dark)
        func color(_ c: ClockStyle.RGBA) -> NSColor { NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: c.a) }
        let size = CGFloat(style.pointSize)
        let s = NSMutableAttributedString(string: text.date + ClockText.gap,
                                          attributes: [.font: NSFont.systemFont(ofSize: size, weight: .regular), .foregroundColor: color(style.date)])
        s.append(NSAttributedString(string: text.time,
                                    attributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: color(style.time)]))
        let textSize = s.size()
        let origin = CGPoint(x: bounds.maxX - textSize.width - 6, y: (bounds.height - textSize.height) / 2)
        s.draw(at: origin)
    }
}
