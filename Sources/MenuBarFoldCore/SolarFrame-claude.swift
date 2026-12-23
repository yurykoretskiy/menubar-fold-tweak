// #claude
import Foundation

/// Picks the version of a solar wallpaper that macOS is showing, from the sun's height.
/// Checked against 118 entries of macOS's own wallpaper log (10-22 Dec 2026): it uses the version
/// whose altitude is closest, on the morning or evening side of the day, and switches without blending.
public struct SolarFrame: Equatable {
    public let index: Int
    public let altitude: Double
    public let azimuth: Double

    public init(index: Int, altitude: Double, azimuth: Double) {
        self.index = index
        self.altitude = altitude
        self.azimuth = azimuth
    }

    public struct Place: Equatable {
        public let latitude, longitude: Double
        public init(latitude: Double, longitude: Double) {
            self.latitude = latitude
            self.longitude = longitude
        }
    }

    public static func current(in frames: [SolarFrame], at date: Date, place: Place) -> Int? {
        guard let night = frames.min(by: { $0.altitude < $1.altitude }),
              let noon = frames.max(by: { $0.altitude < $1.altitude }) else { return nil }
        let sun = sunPosition(at: date, place: place)
        let height = apparent(sun.altitude)
        // The darkest and brightest versions belong to both halves of the day.
        let side = frames.filter { $0 == night || $0 == noon || ($0.azimuth < 180) == (sun.hourAngle < 0) }
        return side.min { abs($0.altitude - height) < abs($1.altitude - height) }?.index
    }

    /// Altitude and hour angle in degrees; the hour angle is negative before local noon.
    static func sunPosition(at date: Date, place: Place) -> (altitude: Double, hourAngle: Double) {
        let rad = Double.pi / 180
        let days = date.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545
        let anomaly = (357.529 + 0.98560028 * days) * rad
        let longitude = (280.459 + 0.98564736 * days + 1.915 * sin(anomaly) + 0.02 * sin(2 * anomaly)) * rad
        let tilt = (23.439 - 0.00000036 * days) * rad
        let ascension = atan2(cos(tilt) * sin(longitude), cos(longitude)) / rad
        let declination = asin(sin(tilt) * sin(longitude))
        let sidereal = (18.697374558 + 24.06570982441908 * days).truncatingRemainder(dividingBy: 24) * 15
        let hourAngle = (sidereal + place.longitude - ascension).remainder(dividingBy: 360)
        let latitude = place.latitude * rad
        let altitude = asin(sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hourAngle * rad))
        return (altitude / rad, hourAngle)
    }

    /// Adds atmospheric refraction. The 0.75 degrees below the horizon is fitted to the log.
    private static func apparent(_ altitude: Double) -> Double {
        guard altitude >= -0.575 else { return altitude + 0.75 }
        return altitude + 1 / tan((altitude + 7.31 / (altitude + 4.4)) * .pi / 180) / 60
    }

    /// Coordinates of a time zone's main city, from the system's zone.tab ("+143512+1205804").
    /// No location permission needed, and it follows the Mac when the time zone changes.
    public static func place(forTimeZone identifier: String, table: String) -> Place? {
        for line in table.split(separator: "\n") where !line.hasPrefix("#") {
            let fields = line.split(separator: "\t")
            guard fields.count >= 3, fields[2] == identifier,
                  let split = fields[1].dropFirst().lastIndex(where: { $0 == "+" || $0 == "-" }),
                  let latitude = degrees(fields[1][..<split], degreeDigits: 2),
                  let longitude = degrees(fields[1][split...], degreeDigits: 3) else { continue }
            return Place(latitude: latitude, longitude: longitude)
        }
        return nil
    }

    private static func degrees(_ text: Substring, degreeDigits: Int) -> Double? {
        let digits = text.dropFirst()
        guard digits.count >= degreeDigits + 2, let whole = Double(digits.prefix(degreeDigits)),
              let minutes = Double(digits.dropFirst(degreeDigits).prefix(2)) else { return nil }
        let seconds = Double(digits.dropFirst(degreeDigits + 2)) ?? 0
        return (text.first == "-" ? -1 : 1) * (whole + minutes / 60 + seconds / 3600)
    }
}
