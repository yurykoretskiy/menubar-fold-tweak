// #claude
import CoreGraphics

/// Which widget positions are really on screen.
/// Measured 22 Dec 2026: widgets macOS has folded still report positions that start left of its button and
/// can reach underneath it. While the hidden widgets are open, every position is real.
public enum ShownWidgets {
    public static func filter(_ slots: [CGRect], overflow: CGRect?, isOpen: Bool) -> [CGRect] {
        guard let overflow, !isOpen else { return slots }
        return slots.filter { $0.minX >= overflow.minX }
    }

    /// Where the widgets begin, which is how far the app's menus can reach. `reported` counts leftover positions too.
    public static func start(reported: CGFloat?, overflow: CGRect?, isOpen: Bool) -> CGFloat? {
        guard let overflow, !isOpen else { return reported }
        return overflow.minX
    }

    /// The widget button's place when only the clock shows: beside it, with the room other widgets keep.
    public static func tile(beside clock: CGRect, in bar: CGRect) -> CGRect {
        CGRect(x: (clock.minX - 28).rounded(.down), y: bar.minY, width: 18, height: bar.height)
    }

    /// The covers without the button's place, so neither lies on top of the other.
    /// Widened to whole points: windows snap to those, while macOS places widgets on half points too.
    public static func cut(_ covers: [CGRect], around tile: CGRect) -> [CGRect] {
        covers.flatMap { exact -> [CGRect] in
            let cover = CGRect(x: exact.minX.rounded(.down), y: exact.minY,
                               width: exact.maxX.rounded(.up) - exact.minX.rounded(.down), height: exact.height)
            guard cover.intersects(tile) else { return [cover] }
            let left = CGRect(x: cover.minX, y: cover.minY, width: tile.minX - cover.minX, height: cover.height)
            let right = CGRect(x: tile.maxX, y: cover.minY, width: cover.maxX - tile.maxX, height: cover.height)
            // Compare the edges: CGRect turns a negative width into a positive one.
            return (tile.minX > cover.minX ? [left] : []) + (cover.maxX > tile.maxX ? [right] : [])
        }
    }
}
