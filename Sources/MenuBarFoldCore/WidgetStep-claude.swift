// #claude

/// What the next click on the widget button does: only the clock, then the regular widgets, then all, and around again.
public enum WidgetStep {
    case minimal, regular, all

    /// `canOpen` is false when macOS has folded no widgets away: regular already shows them all.
    public static func after(minimal: Bool, isOpen: Bool, canOpen: Bool) -> WidgetStep {
        if minimal { return .regular }
        return canOpen && !isOpen ? .all : .minimal
    }
}
