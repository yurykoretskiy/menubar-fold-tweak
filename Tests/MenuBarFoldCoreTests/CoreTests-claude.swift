// #claude
import XCTest
@testable import MenuBarFoldCore

final class ClockTextTests: XCTestCase {
    func testFormatMatchesStableBar() {
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = 6; c.hour = 14; c.minute = 42
        c.timeZone = TimeZone(identifier: "UTC")
        let date = Calendar(identifier: .gregorian).date(from: c)!
        let text = ClockText.make(date, locale: Locale(identifier: "en_US"), timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(text.date, "Sun 6")
        XCTAssertEqual(text.time, "14:42")
        XCTAssertEqual(text.full, "Sun 6  14:42")
    }

    func testDarkStyleDateIsDimmerThanTime() {
        let s = ClockStyle.forDarkAppearance(true)
        XCTAssertEqual(s.date.a, 0xb3 / 255.0, accuracy: 0.001)
        XCTAssertEqual(s.time.a, 1)
        XCTAssertEqual(s.date.r, 1)
    }

    func testLightStyleIsDarkText() {
        let s = ClockStyle.forDarkAppearance(false)
        XCTAssertEqual(s.time.r, 0)
        XCTAssertLessThan(s.date.a, s.time.a)
    }
}

final class GeometryTests: XCTestCase {
    func testAXToCocoa() {
        let r = Geometry.cocoaRect(fromAX: CGRect(x: 10, y: 0, width: 50, height: 33), primaryHeight: 956)
        XCTAssertEqual(r, CGRect(x: 10, y: 923, width: 50, height: 33))
    }

    func testSpanStartsAtFileAndSkipsFoldedItems() {
        // Finder on the ARZOPA, measured: Apple -890 w34, Finder -857 w62, File -796 w42 ... last -557 w49.
        let items = [(-890, 34), (-857, 62), (-796, 42), (-755, 45), (-711, 50), (-662, 38), (-625, 69), (-557, 49)]
            .map { CGRect(x: CGFloat($0.0), y: 1570, width: CGFloat($0.1), height: 30) } + [.zero]
        let span = Geometry.menuSpanOffsets(items: items, screenMinX: -900)
        XCTAssertEqual(span, 104...392)
    }

    func testNoSpanWithoutMenus() {
        XCTAssertNil(Geometry.menuSpanOffsets(items: [CGRect(x: 0, y: 0, width: 30, height: 30)], screenMinX: 0))
    }

    func testStripStopsAtNotch() {
        let screen = CGRect(x: 0, y: 0, width: 1470, height: 956)
        let r = Geometry.stripRect(span: 100...900, screen: screen, barHeight: 33, notchMinX: 650)
        XCTAssertEqual(r, CGRect(x: 100, y: 923, width: 550, height: 33))
    }

    func testMirrorKeepsRightDistance() {
        let main = CGRect(x: 0, y: 0, width: 1470, height: 956)
        let arzopa = CGRect(x: -900, y: -644, width: 900, height: 1600)
        let clock = CGRect(x: 1380, y: 923, width: 80, height: 33)
        let m = Geometry.mirrorFromRight(clock, from: main, to: arzopa, barHeight: 30)
        XCTAssertEqual(m, CGRect(x: -90, y: 926, width: 80, height: 30))
    }

    func testWallpaperSourceAspectFill() {
        // 2000x1000 image on a 1000x1000 screen: scale 1, 500 px cut on each side.
        let src = Geometry.wallpaperSource(imageSize: CGSize(width: 2000, height: 1000),
                                           screenSize: CGSize(width: 1000, height: 1000),
                                           region: CGRect(x: 0, y: 970, width: 100, height: 30))
        XCTAssertEqual(src, CGRect(x: 500, y: 970, width: 100, height: 30))
    }
}
