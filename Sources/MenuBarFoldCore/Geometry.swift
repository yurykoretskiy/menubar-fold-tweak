// #claude
import CoreGraphics

/// Pure geometry: Accessibility frames (top-left origin) to Cocoa frames, strip spans, wallpaper slices.
public enum Geometry {
    /// AX frames use a top-left origin on the primary screen, y down. Cocoa uses bottom-left, y up.
    public static func cocoaRect(fromAX r: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: primaryHeight - r.minY - r.height, width: r.width, height: r.height)
    }

    /// Horizontal span of the app menus (from "File" to the last menu), as offsets from the left
    /// edge of the screen that holds them. Items: [Apple, AppName, File, Edit, ...] in Cocoa coords.
    public static func menuSpanOffsets(items: [CGRect], screenMinX: CGFloat) -> ClosedRange<CGFloat>? {
        let visible = items.filter { $0.width > 0 }
        guard visible.count >= 3 else { return nil }
        let menus = visible.dropFirst(2)
        guard let start = menus.map(\.minX).min(), let end = menus.map(\.maxX).max(), end > start else { return nil }
        return (start - screenMinX)...(end - screenMinX)
    }

    /// The strip rect on one screen: the menu span placed from that screen's left edge,
    /// cut at the notch, covering the menu bar row.
    public static func stripRect(span: ClosedRange<CGFloat>, screen: CGRect, barHeight: CGFloat, notchMinX: CGFloat?) -> CGRect? {
        let x0 = screen.minX + span.lowerBound
        var x1 = screen.minX + span.upperBound
        if let notch = notchMinX { x1 = min(x1, notch) }
        x1 = min(x1, screen.maxX)
        guard x1 - x0 >= 4 else { return nil }
        return CGRect(x: x0, y: screen.maxY - barHeight, width: x1 - x0, height: barHeight)
    }

    /// Place an item measured on one screen onto another, keeping its distance from the right edge.
    public static func mirrorFromRight(_ item: CGRect, from source: CGRect, to target: CGRect, barHeight: CGFloat) -> CGRect {
        let rightOffset = source.maxX - item.maxX
        return CGRect(x: target.maxX - rightOffset - item.width, y: target.maxY - barHeight, width: item.width, height: barHeight)
    }

    /// Source rect inside the wallpaper image for a region of the screen, for "fill screen" scaling
    /// (aspect fill, centred). `region` is in screen-local coords, bottom-left origin.
    public static func wallpaperSource(imageSize: CGSize, screenSize: CGSize, region: CGRect) -> CGRect {
        let scale = max(screenSize.width / imageSize.width, screenSize.height / imageSize.height)
        let drawn = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let ox = (screenSize.width - drawn.width) / 2
        let oy = (screenSize.height - drawn.height) / 2
        return CGRect(x: (region.minX - ox) / scale, y: (region.minY - oy) / scale,
                      width: region.width / scale, height: region.height / scale)
    }
}
