// #claude
import AppKit
import ApplicationServices

/// Reports at once when macOS moves the menu bar's widgets, for example to make room for the microphone pill.
/// Measured 22 Dec 2026: MenuBarAgent posts AXLayoutChanged as the move happens, and nothing while the bar is still.
@MainActor
final class BarWatcher {
    private let moved: () -> Void
    private var observer: AXObserver?
    private var watched: pid_t?

    init(moved: @escaping () -> Void) { self.moved = moved }

    /// Call regularly: starts once Accessibility is allowed, and again if macOS restarts its agent.
    func keepWatching() {
        let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first?.processIdentifier
        guard agent != watched || observer == nil else { return }
        stop()
        guard let agent, MenuBarProbe.isTrusted else { return }
        var created: AXObserver?
        let report: AXObserverCallback = { _, _, _, context in
            guard let context else { return }
            let watcher = Unmanaged<BarWatcher>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { watcher.moved() }
        }
        guard AXObserverCreate(agent, report, &created) == .success, let created else { return }
        // The controller keeps this object for as long as the app runs.
        let context = Unmanaged.passUnretained(self).toOpaque()
        let app = AXUIElementCreateApplication(agent)
        guard AXObserverAddNotification(created, app, kAXLayoutChangedNotification as CFString, context) == .success else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observer = created
        watched = agent
    }

    private func stop() {
        if let observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes) }
        observer = nil
        watched = nil
    }
}
