// #codex
import Foundation

/// Persist only the checkbox. Expanding the widgets is temporary.
public final class MinimalWidgets {
    private let store: UserDefaults
    private static let key = "keepWidgetsFolded"
    private var activeApp: Int32?
    public private(set) var step: WidgetStep
    public var enabled: Bool {
        didSet {
            store.set(enabled, forKey: Self.key)
            step = enabled ? .minimal : .regular
        }
    }

    public init(store: UserDefaults = .standard, activeApp: Int32? = nil) {
        self.store = store
        self.activeApp = activeApp
        let saved = store.bool(forKey: Self.key)
        enabled = saved
        step = saved ? .minimal : .regular
    }

    public func select(_ step: WidgetStep) { self.step = step }

    public func activate(_ pid: Int32) {
        defer { activeApp = pid }
        if enabled, pid != activeApp { step = .minimal }
    }

    public func shouldReopen(normalRule: Bool) -> Bool {
        enabled ? step == .all : normalRule
    }
}
