// #claude
import Foundation

/// The two parts of the styled clock: "Sun 6" and "2:42", as in StableBar's `EEE d  H:mm`.
public struct ClockText: Equatable {
    public let date: String
    public let time: String
    public static let gap = "  "

    public init(date: String, time: String) {
        self.date = date
        self.time = time
    }

    public static func make(_ now: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> ClockText {
        func format(_ pattern: String) -> String {
            let f = DateFormatter()
            f.locale = locale
            f.timeZone = timeZone
            f.dateFormat = pattern
            return f.string(from: now)
        }
        return ClockText(date: format("EEE d"), time: format("H:mm"))
    }

    public var full: String { date + Self.gap + time }
}

/// Colours and weights from StableBar's Clear theme: date = textMuted, regular; time = text, medium.
public struct ClockStyle: Equatable {
    public struct RGBA: Equatable {
        public let r, g, b, a: Double
    }
    public let date: RGBA
    public let time: RGBA
    public let pointSize: Double = 13

    public static func forDarkAppearance(_ dark: Bool) -> ClockStyle {
        dark
            ? ClockStyle(date: RGBA(r: 1, g: 1, b: 1, a: 0xb3 / 255.0), time: RGBA(r: 1, g: 1, b: 1, a: 1))
            : ClockStyle(date: RGBA(r: 0, g: 0, b: 0, a: 0x9e / 255.0), time: RGBA(r: 0, g: 0, b: 0, a: 0xe6 / 255.0))
    }
}
