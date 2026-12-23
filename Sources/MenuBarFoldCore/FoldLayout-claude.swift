// #claude
import CoreGraphics

/// Where the covers and the fold symbol go on one display.
public struct FoldLayout: Equatable {
    public static let symbolWidth: CGFloat = 24
    /// Narrowest symbol that is still readable, for menus that end close to the notch.
    public static let narrowSymbolWidth: CGFloat = 18
    public static let empty = FoldLayout(covers: [], symbol: nil)
    public var covers: [CGRect]
    public var symbol: CGRect?

    /// `segments`: the visible menu titles, cut at the notch and the widgets (Geometry.foldedSegments).
    /// `limit`: how far right the symbol may reach when the menus are open.
    public static func make(segments: [CGRect], limit: CGFloat, folded: Bool) -> FoldLayout {
        guard let first = segments.first else { return .empty }
        if folded {
            // The symbol takes the start of the first title; the rest is covered.
            guard first.width > symbolWidth else { return FoldLayout(covers: segments, symbol: nil) }
            let (symbol, rest) = first.divided(atDistance: symbolWidth, from: .minXEdge)
            return FoldLayout(covers: [rest] + segments.dropFirst(), symbol: symbol)
        }
        // After the last title, or before it runs into the notch or the widgets: no symbol, the app then folds them once the pointer leaves the bar.
        let last = segments[segments.count - 1]
        let width = min(symbolWidth, limit - last.maxX)
        guard width >= narrowSymbolWidth else { return .empty }
        return FoldLayout(covers: [], symbol: CGRect(x: last.maxX, y: last.minY, width: width, height: last.height))
    }
}
