// #claude
import AppKit
import ImageIO
import MenuBarFoldCore

/// Top strips of known wallpapers, bundled with the app. The screen is never captured.
/// Returns nil for any other wallpaper or display shape, so the menus stay visible there.
@MainActor
final class PreparedWallpaper {
    private struct Manifest: Decodable {
        struct Key: Decodable { let i: Int, a: Double, z: Double }
        struct Strip: Decodable { let file: String, frame: Int, width: Int, displayHeight: Int }
        let solarKeyframes: [Key]
        let strips: [Strip]
    }

    private let folder = Bundle.main.resourceURL?.appendingPathComponent("solar-strips", isDirectory: true)
    private let manifest: Manifest?
    private let frames: [SolarFrame]
    private let zones = (try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8)) ?? ""
    private var place: (zone: String, value: SolarFrame.Place?)?
    private var cache: [String: NSImage] = [:]

    init() {
        manifest = folder.flatMap { try? Data(contentsOf: $0.appendingPathComponent("manifest.json")) }
            .flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) }
        frames = manifest?.solarKeyframes.map { SolarFrame(index: $0.i, altitude: $0.a, azimuth: $0.z) } ?? []
    }

    func strip(for screen: NSScreen, now: Date = Date()) -> NSImage? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        if url.deletingLastPathComponent().lastPathComponent == "Solid Colors" { return image(at: url) }
        guard url.deletingPathExtension().lastPathComponent == "Solar Gradients",
              let folder, let manifest, let index = solarIndex(at: now) else { return nil }
        let shape = screen.frame.width / screen.frame.height
        guard let strip = manifest.strips.first(where: {
            $0.frame == index && abs(CGFloat($0.width) / CGFloat($0.displayHeight) / shape - 1) < 0.02
        }) else { return nil }
        return image(at: folder.appendingPathComponent(strip.file))
    }

    func solarIndex(at now: Date) -> Int? {
        let zone = TimeZone.autoupdatingCurrent.identifier
        if place?.zone != zone { place = (zone, SolarFrame.place(forTimeZone: zone, table: zones)) }
        guard let value = place?.value else { return nil }
        // Seconds between the zone's main city and this Mac's real position, set per time zone:
        // defaults write space.yurykoretskiy.menubarfold "solarOffset.<your time zone>" -float <seconds>
        let offset = UserDefaults.standard.double(forKey: "solarOffset.\(zone)")
        return SolarFrame.current(in: frames, at: now.addingTimeInterval(offset), place: value)
    }

    private func image(at url: URL) -> NSImage? {
        if let hit = cache[url.path] { return hit }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let picture = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let image = NSImage(cgImage: picture, size: NSSize(width: picture.width, height: picture.height))
        if cache.count > 6 { cache.removeAll() }
        cache[url.path] = image
        return image
    }
}
