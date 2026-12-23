// #claude
import Foundation

/// Who wins when macOS and MenuBarFold disagree about the hidden widgets.
public enum WidgetRule: String, CaseIterable {
    /// They stay as the last press on macOS's button left them.
    case macButton
    /// MenuBarFold opens them again, also after a press on macOS's button.
    case alwaysUnfolded
    /// macOS alone: it folds them on every app switch.
    case autoHide
}

/// Choices made in the menu bar widget's settings.
public struct Preferences {
    private let store: UserDefaults
    public init(store: UserDefaults = .standard) { self.store = store }

    /// Decides about the hidden widgets: macOS's button wins by default.
    public var widgetRule: WidgetRule {
        get { store.string(forKey: "widgetRule").flatMap(WidgetRule.init) ?? .macButton }
        nonmutating set { store.set(newValue.rawValue, forKey: "widgetRule") }
    }

    /// Whether to reopen the hidden widgets when macOS has folded them.
    public var reopensWidgets: Bool {
        switch widgetRule {
        case .macButton: widgetsLeftOpen
        case .alwaysUnfolded: true
        case .autoHide: false
        }
    }

    /// Show the Apple logo and the app's name greyer.
    public var softensName: Bool {
        get { store.object(forKey: "softensName") as? Bool ?? true }
        nonmutating set { store.set(newValue, forKey: "softensName") }
    }

    /// What the last press on macOS's button for hidden widgets did.
    public var widgetsLeftOpen: Bool {
        get { store.object(forKey: "widgetsLeftOpen") as? Bool ?? true }
        nonmutating set { store.set(newValue, forKey: "widgetsLeftOpen") }
    }

    /// Hide the Apple logo together with the menus.
    public var hidesAppleLogo: Bool {
        get { store.bool(forKey: "hidesAppleLogo") }
        nonmutating set { store.set(newValue, forKey: "hidesAppleLogo") }
    }
}
