// #claude
import Foundation

/// Decides when MenuBarFold needs an ordinary menu bar item. Its tile normally stands in for macOS's button
/// for hidden widgets, but macOS removes that button when every widget fits.
public struct FallbackItem {
    public private(set) var isShown = false
    private var missingSince: Date?
    private var shownAt: Date?
    /// The item itself pushed a widget out, which brought macOS's button back. Hiding it again would flicker forever.
    private var causesOverflow = false
    private let patience: TimeInterval = 5

    public init() {}

    public mutating func update(tileShown: Bool, now: Date) {
        if tileShown {
            missingSince = nil
            guard isShown else { return }
            if let shownAt, now.timeIntervalSince(shownAt) < patience { causesOverflow = true }
            if !causesOverflow { isShown = false }
        } else if !isShown {
            let since = missingSince ?? now
            missingSince = since
            if now.timeIntervalSince(since) >= patience { isShown = true; shownAt = now }
        }
    }
}
