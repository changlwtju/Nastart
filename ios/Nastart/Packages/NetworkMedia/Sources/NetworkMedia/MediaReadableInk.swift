/// Opaque text colors for mobile media pages, including translucent cards.
public enum MediaReadableInk {
    struct RGB {
        let red: Double
        let green: Double
        let blue: Double

        init(_ red: Double, _ green: Double, _ blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }
    }

    static let secondaryRGB = (light: RGB(0.34, 0.33, 0.31), dark: RGB(0.80, 0.79, 0.77))
    static let accentRGB = (light: RGB(0.43, 0.20, 0.14), dark: RGB(0.99, 0.77, 0.66))
    static let directRGB = (light: RGB(0.15, 0.34, 0.23), dark: RGB(0.59, 0.90, 0.69))
}

#if os(iOS)
import SwiftUI
import UIKit

extension MediaReadableInk {
    public static let secondary = adaptive(secondaryRGB)
    public static let accent = adaptive(accentRGB)
    public static let direct = adaptive(directRGB)

    private static func adaptive(_ palette: (light: RGB, dark: RGB)) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? palette.dark : palette.light
            return UIColor(red: CGFloat(rgb.red), green: CGFloat(rgb.green), blue: CGFloat(rgb.blue), alpha: 1)
        })
    }
}
#endif
