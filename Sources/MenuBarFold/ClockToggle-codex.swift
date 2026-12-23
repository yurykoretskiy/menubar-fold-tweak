// #codex
import AppKit

@MainActor
final class ClockToggle: WallpaperSliceView {
    var minimal = false { didSet { if oldValue != minimal { needsDisplay = true } } }
    var toggle: () -> Void = {}
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let side = min(bounds.width, 16)
        let tile = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            Widget.icon?.draw(in: rect)
            self.markColor.setFill()
            rect.fill(using: .sourceAtop)
            return true
        }
        NSGraphicsContext.saveGraphicsState()
        if minimal {
            NSGraphicsContext.current?.cgContext.translateBy(x: bounds.width, y: 0)
            NSGraphicsContext.current?.cgContext.scaleBy(x: -1, y: 1)
        }
        tile.draw(in: CGRect(x: 0, y: floor(bounds.midY-side/2), width: side, height: side),
                  from: .zero, operation: .sourceOver, fraction: Quiet.opacity)
        NSGraphicsContext.restoreGraphicsState()
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { toggle() }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { minimal ? "Show regular widgets" : "Show only clock" }
    override func accessibilityPerformPress() -> Bool { toggle(); return true }
}
