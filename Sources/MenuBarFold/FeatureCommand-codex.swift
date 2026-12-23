// #codex
import Foundation
import MenuBarFoldCore

enum FeatureCommand {
    static let settings = FeatureSettings(directory: FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/MenuBarFold/Features", isDirectory: true))

    static func run(_ arguments: [String]) -> Int32? {
        guard arguments.first == "--feature" else { return nil }
        guard arguments.count == 3, let feature = MenuBarFeature(rawValue: arguments[1]) else {
            reportUsage()
            return 2
        }
        switch arguments[2] {
        case "on", "off":
            do {
                try settings.set(feature, enabled: arguments[2] == "on")
            } catch {
                fputs("Could not update MenuBarFold settings: \(error.localizedDescription)\n", stderr)
                return 1
            }
        case "status": break
        default:
            reportUsage()
            return 2
        }
        print("\(feature.rawValue) is \(settings.isEnabled(feature) ? "on" : "off").")
        return 0
    }

    private static func reportUsage() {
        fputs("Usage: menubarfold {fold|clock} {on|off|status}\n", stderr)
    }
}
