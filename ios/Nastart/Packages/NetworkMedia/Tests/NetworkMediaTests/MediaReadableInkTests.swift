import XCTest
@testable import NetworkMedia

final class MediaReadableInkTests: XCTestCase {
    func testTextMeetsAAOnGlassCanvasAndCards() {
        // The darkest light bound takes the minimum of each channel.
        let darkestLight = MediaReadableInk.RGB(0.78, 0.86, 0.80)
        let darkStops = [MediaReadableInk.RGB(0.13, 0.16, 0.36), .init(0.32, 0.15, 0.24), .init(0.07, 0.31, 0.34)]
        for palette in [MediaReadableInk.secondaryRGB, MediaReadableInk.accentRGB, MediaReadableInk.directRGB] {
            XCTAssertGreaterThanOrEqual(contrast(palette.light, darkestLight), 4.5)
            // Relative luminance is convex along each sRGB segment, including
            // after compositing the 7% white card fill. The worst contrast is at a stop.
            for stop in darkStops {
                let card = MediaReadableInk.RGB(0.07 + 0.93 * stop.red, 0.07 + 0.93 * stop.green, 0.07 + 0.93 * stop.blue)
                XCTAssertGreaterThanOrEqual(contrast(palette.dark, card), 4.5)
            }
            XCTAssertGreaterThanOrEqual(contrast(palette.dark, .init(0.16, 0.20, 0.30)), 4.5)
        }
    }

    private func contrast(_ foreground: MediaReadableInk.RGB, _ background: MediaReadableInk.RGB) -> Double {
        func luminance(_ rgb: MediaReadableInk.RGB) -> Double {
            func linear(_ v: Double) -> Double {
                v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
        }
        let a = luminance(foreground)
        let b = luminance(background)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
