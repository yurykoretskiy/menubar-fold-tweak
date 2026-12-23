// #codex
import Foundation

public enum MenuBarFeature: String, CaseIterable {
    case fold, clock
}

public struct FeatureSettings {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public func isEnabled(_ feature: MenuBarFeature) -> Bool {
        let value = try? String(contentsOf: file(for: feature), encoding: .utf8)
        return value?.trimmingCharacters(in: .whitespacesAndNewlines) != "off"
    }

    public func set(_ feature: MenuBarFeature, enabled: Bool) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try (enabled ? "on\n" : "off\n").write(to: file(for: feature), atomically: true, encoding: .utf8)
    }

    private func file(for feature: MenuBarFeature) -> URL {
        directory.appendingPathComponent(feature.rawValue)
    }
}
