// #claude
// Run from the project root: swift scripts/prepare-solar-claude.swift
// Saves the menu bar strip of all 16 Solar Gradients versions for each display. No screen access.
// Lets ImageIO scale each version to the display first,
// as macOS does. Measured 22 Dec 2026 on the MacBook, version 7: average difference from the real
// wallpaper 0.00 of 255 in every block, against 0.38 when scaling with Core Graphics.
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Failure: Error, CustomStringConvertible { let description: String }

let source = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/com.apple.mobileAssetDesktop/Solar Gradients.heic")
let output = URL(fileURLWithPath: ".build/solar-strips-claude", isDirectory: true)
let displays = [(width: 2940, height: 1912, strip: 66), (width: 900, height: 1600, strip: 30)]

guard let images = CGImageSourceCreateWithURL(source as CFURL, nil), CGImageSourceGetCount(images) == 16,
      let metadata = CGImageSourceCopyMetadataAtIndex(images, 0, nil),
      let tag = CGImageMetadataCopyTagWithPath(metadata, nil, "apple_desktop:solar" as CFString),
      let text = CGImageMetadataTagCopyValue(tag) as? String, let data = Data(base64Encoded: text),
      let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
      let solar = plist["si"] as? [[String: NSNumber]], Set(solar.compactMap { $0["i"]?.intValue }) == Set(0..<16)
else { throw Failure(description: "Expected the 16-version Solar Gradients wallpaper") }

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
var entries: [[String: Any]] = []
for display in displays {
    var distinct = Set<Data>()
    for index in 0..<16 {
        try autoreleasepool {
            guard let properties = CGImageSourceCopyPropertiesAtIndex(images, index, nil) as? [CFString: Any],
                  let fullWidth = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
                  let fullHeight = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue
            else { throw Failure(description: "No size for version \(index)") }
            // Fill the display, then cut the overhang equally on both sides.
            let scale = max(Double(display.width) / fullWidth, Double(display.height) / fullHeight)
            let longSide = Int((max(fullWidth, fullHeight) * scale).rounded(.up))
            guard let image = CGImageSourceCreateThumbnailAtIndex(images, index, [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: longSide
            ] as CFDictionary), image.width >= display.width, image.height >= display.height,
                  let strip = image.cropping(to: CGRect(x: (image.width - display.width) / 2, y: (image.height - display.height) / 2,
                                                        width: display.width, height: display.strip)),
                  let space = image.colorSpace,
                  let canvas = CGContext(data: nil, width: display.width, height: display.strip, bitsPerComponent: 8, bytesPerRow: 0,
                                         space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { throw Failure(description: "Could not scale version \(index)") }
            canvas.interpolationQuality = .none
            canvas.draw(strip, in: CGRect(x: 0, y: 0, width: display.width, height: display.strip))
            guard let result = canvas.makeImage(), let pixels = canvas.data else { throw Failure(description: "No pixels \(index)") }
            distinct.insert(Data(bytes: pixels, count: canvas.bytesPerRow * display.strip))
            let name = String(format: "%dx%d-%02d.png", display.width, display.height, index)
            guard let file = CGImageDestinationCreateWithURL(output.appendingPathComponent(name) as CFURL,
                                                             UTType.png.identifier as CFString, 1, nil)
            else { throw Failure(description: "Could not write \(name)") }
            CGImageDestinationAddImage(file, result, nil)
            guard CGImageDestinationFinalize(file) else { throw Failure(description: "Could not write \(name)") }
            entries.append(["file": name, "frame": index, "width": display.width, "height": display.strip,
                            "displayHeight": display.height])
        }
    }
    // A sandboxed decoder can return blank pictures without an error.
    guard distinct.count == 16 else { throw Failure(description: "Only \(distinct.count) distinct strips for \(display.width) px") }
}
try JSONSerialization.data(withJSONObject: ["solarKeyframes": solar, "strips": entries], options: [.prettyPrinted, .sortedKeys])
    .write(to: output.appendingPathComponent("manifest.json"), options: .atomic)
print("Saved \(entries.count) strips")
