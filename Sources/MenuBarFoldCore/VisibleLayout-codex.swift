// #codex
import CoreGraphics

extension Geometry {
    /// Covers the app's visible menu titles through the safe parts of the bar, stopping before the right-side items.
    public static func foldedSegments(
        span: ClosedRange<CGFloat>,
        bar: CGRect,
        statusStart: CGFloat,
        notch: ClosedRange<CGFloat>?
    ) -> [CGRect] {
        let left = max(bar.minX, bar.minX + span.lowerBound)
        let right = min(bar.maxX, bar.minX + span.upperBound, statusStart)

        func segment(_ start: CGFloat, _ end: CGFloat) -> CGRect? {
            guard end - start >= 2 else { return nil }
            return CGRect(x: start, y: bar.minY, width: end - start, height: bar.height)
        }

        if let notch {
            return [segment(left, min(right, notch.lowerBound)), segment(max(left, notch.upperBound), right)]
                .compactMap { $0 }
        }
        return segment(left, right).map { [$0] } ?? []
    }
}
