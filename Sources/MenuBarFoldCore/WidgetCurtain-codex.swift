// #codex
import CoreGraphics

/// Never make room by moving native items. Only the regular state needs an empty gap.
public struct WidgetCurtain {
    public let button: CGRect
    public let covers: [CGRect]

    public init?(bar: CGRect, clock: CGRect, slots: [CGRect], overflow: CGRect?,
                 indicators: [CGRect], minimal: Bool) {
        guard bar.contains(CGPoint(x: clock.midX, y: clock.midY)),
              let edge = slots.filter({ $0.midX < clock.minX }).map(\.maxX).max(),
              edge <= clock.minX, minimal || clock.minX - edge >= 16 else { return nil }
        let target = minimal ? ShownWidgets.tile(beside: clock, in: bar) : CGRect(x: clock.minX - 16, y: bar.minY, width: 16, height: bar.height)
        // Reserve the whole native privacy slot, including fractional edges. An
        // extra margin here used to uncover both neighboring widgets during dictation.
        let protected = indicators.map {
            CGRect(x: $0.minX.rounded(.down), y: bar.minY,
                   width: $0.maxX.rounded(.up) - $0.minX.rounded(.down), height: bar.height)
        }
        guard bar.contains(target), !protected.contains(where: { $0.intersects(target.insetBy(dx: -16, dy: 0)) }) else { return nil }
        button = target
        guard minimal else { covers = []; return }
        var spans = [CGRect]()
        // Folded items report phantom positions that start left of the native overflow control and can reach under it. #claude
        for slot in (slots + [overflow].compactMap { $0 }).sorted(by: { $0.minX < $1.minX }) {
            if let overflow, slot.minX < overflow.minX { continue }
            let area = CGRect(x: slot.minX, y: bar.minY, width: slot.width, height: bar.height)
            guard area.minX >= bar.minX, area.maxX <= clock.minX, !area.isEmpty else { continue }
            if let last = spans.last, last.maxX >= area.minX {
                spans[spans.count-1] = last.union(area)
            } else { spans.append(area) }
        }
        covers = protected.reduce(ShownWidgets.cut(spans, around: target)) { pieces, indicator in
            ShownWidgets.cut(pieces, around: indicator)
        }
    }
}
