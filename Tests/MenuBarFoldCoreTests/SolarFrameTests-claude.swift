// #claude
import XCTest
@testable import MenuBarFoldCore

final class SolarFrameTests: XCTestCase {
    // Altitude and azimuth from the Solar Gradients file.
    private let frames: [SolarFrame] = [
        (-87.61, 260.6), (-17.11, 90.2), (-11.11, 90.2), (-5.36, 90.2), (0.19, 90.2), (6.04, 90.2), (11.98, 90.2),
        (18.45, 90.2), (88.42, 92.5), (18.36, 270.0), (12.14, 270.0), (6.45, 270.0), (0.75, 270.0), (-5.45, 270.0),
        (-11.20, 270.0), (-17.70, 270.1)
    ].enumerated().map { SolarFrame(index: $0.offset, altitude: $0.element.0, azimuth: $0.element.1) }
    private let manila = SolarFrame.Place(latitude: 14.5867, longitude: 120.9678)

    private func pick(_ time: String) -> Int? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Manila")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return SolarFrame.current(in: frames, at: f.date(from: time)!, place: manila)
    }

    func testMatchesWhatMacOSLogged() {
        for (time, index) in [("2026-12-18 02:30", 1), ("2026-12-21 10:31", 7), ("2026-12-21 11:56", 9),
                              ("2026-12-18 16:20", 10), ("2026-12-18 16:50", 11), ("2026-12-18 17:20", 12),
                              ("2026-12-18 17:50", 13), ("2026-12-20 18:15", 14), ("2026-12-20 19:30", 15),
                              ("2026-12-22 00:13", 0)] {
            XCTAssertEqual(pick(time), index, time)
        }
    }

    func testBrightestVersionShowsWhenTheSunIsHigh() {
        XCTAssertEqual(pick("2026-05-01 11:50"), 8)
    }

    func testPlaceFromZoneTable() throws {
        let table = "# comment\nPH\t+143512+1205804\tAsia/Manila\nUS\t+404251-0740023\tAmerica/New_York\tEastern\nBR\t-2332-04637\tAmerica/Sao_Paulo\n"
        let ny = try XCTUnwrap(SolarFrame.place(forTimeZone: "America/New_York", table: table))
        XCTAssertEqual(ny.latitude, 40.714, accuracy: 0.001)
        XCTAssertEqual(ny.longitude, -74.006, accuracy: 0.001)
        let sp = try XCTUnwrap(SolarFrame.place(forTimeZone: "America/Sao_Paulo", table: table))
        XCTAssertEqual(sp.latitude, -23.533, accuracy: 0.001)
        XCTAssertNil(SolarFrame.place(forTimeZone: "Nowhere/City", table: table))
    }
}
