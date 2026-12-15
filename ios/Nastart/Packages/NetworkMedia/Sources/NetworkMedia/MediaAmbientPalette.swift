import CoreGraphics
import Foundation
import ImageIO
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Dominant cinema backdrop palette sampled from poster/still pixels with safe dark contrast.
public struct MediaAmbientPalette: Equatable, Sendable {
    public let primaryRed: Double
    public let primaryGreen: Double
    public let primaryBlue: Double
    public let secondaryRed: Double
    public let secondaryGreen: Double
    public let secondaryBlue: Double

    public static let fallback = MediaAmbientPalette(
        primaryRed: 0.09,
        primaryGreen: 0.13,
        primaryBlue: 0.21,
        secondaryRed: 0.04,
        secondaryGreen: 0.06,
        secondaryBlue: 0.10
    )

    public init(
        primaryRed: Double,
        primaryGreen: Double,
        primaryBlue: Double,
        secondaryRed: Double,
        secondaryGreen: Double,
        secondaryBlue: Double
    ) {
        self.primaryRed = primaryRed
        self.primaryGreen = primaryGreen
        self.primaryBlue = primaryBlue
        self.secondaryRed = secondaryRed
        self.secondaryGreen = secondaryGreen
        self.secondaryBlue = secondaryBlue
    }

    public var primaryColor: Color {
        Color(red: primaryRed, green: primaryGreen, blue: primaryBlue)
    }

    public var secondaryColor: Color {
        Color(red: secondaryRed, green: secondaryGreen, blue: secondaryBlue)
    }

    public var accentGlow: Color {
        Color(
            red: min(0.88, primaryRed * 1.45 + 0.12),
            green: min(0.88, primaryGreen * 1.45 + 0.12),
            blue: min(0.92, primaryBlue * 1.45 + 0.14)
        )
    }

    /// Extract a dark cinema palette weighted toward rich midtones and the lower edge
    /// so vertical posters feather seamlessly into an editorial full-page canvas.
    public static func extract(
        from data: Data?,
        primaryMaxLuma: Double = 0.30,
        secondaryMaxLuma: Double = 0.16,
        favorLowerHalf: Bool = true
    ) -> MediaAmbientPalette {
        guard let data,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(
                  source,
                  0,
                  [
                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                      kCGImageSourceThumbnailMaxPixelSize: 32,
                      kCGImageSourceCreateThumbnailWithTransform: true
                  ] as CFDictionary
              ) else {
            return .fallback
        }
        return extract(
            from: cgImage,
            primaryMaxLuma: primaryMaxLuma,
            secondaryMaxLuma: secondaryMaxLuma,
            favorLowerHalf: favorLowerHalf
        )
    }

    #if canImport(UIKit)
    public static func extract(
        from image: UIImage?,
        primaryMaxLuma: Double = 0.30,
        secondaryMaxLuma: Double = 0.16,
        favorLowerHalf: Bool = true
    ) -> MediaAmbientPalette {
        extract(
            from: image?.cgImage,
            primaryMaxLuma: primaryMaxLuma,
            secondaryMaxLuma: secondaryMaxLuma,
            favorLowerHalf: favorLowerHalf
        )
    }
    #endif

    public static func extract(
        from cgImage: CGImage?,
        primaryMaxLuma: Double = 0.30,
        secondaryMaxLuma: Double = 0.16,
        favorLowerHalf: Bool = true
    ) -> MediaAmbientPalette {
        guard let cgImage else { return .fallback }
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return .fallback
        }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))

        var topR = 0.0, topG = 0.0, topB = 0.0, topWeight = 0.0
        var lowR = 0.0, lowG = 0.0, lowB = 0.0, lowWeight = 0.0

        for y in 0..<side {
            for x in 0..<side {
                let offset = (y * side + x) * 4
                let a = Double(pixels[offset + 3]) / 255.0
                guard a > 0.2 else { continue }
                let r = Double(pixels[offset]) / 255.0
                let g = Double(pixels[offset + 1]) / 255.0
                let b = Double(pixels[offset + 2]) / 255.0
                let maxC = max(r, g, b)
                let minC = min(r, g, b)
                let sat = maxC > 0 ? (maxC - minC) / maxC : 0
                let luma = 0.299 * r + 0.587 * g + 0.114 * b
                let richness = (0.35 + sat * 1.55) * (luma > 0.06 && luma < 0.94 ? 1.0 : 0.45)

                if y < side / 2 {
                    topR += r * richness
                    topG += g * richness
                    topB += b * richness
                    topWeight += richness
                } else {
                    lowR += r * richness
                    lowG += g * richness
                    lowB += b * richness
                    lowWeight += richness
                }
            }
        }

        guard topWeight > 0 || lowWeight > 0 else { return .fallback }
        let primarySample: (r: Double, g: Double, b: Double)
        let secondarySample: (r: Double, g: Double, b: Double)
        if favorLowerHalf {
            primarySample = (
                lowWeight > 0 ? lowR / lowWeight : topR / max(topWeight, 0.001),
                lowWeight > 0 ? lowG / lowWeight : topG / max(topWeight, 0.001),
                lowWeight > 0 ? lowB / lowWeight : topB / max(topWeight, 0.001)
            )
            secondarySample = (
                topWeight > 0 ? topR / topWeight : lowR / max(lowWeight, 0.001),
                topWeight > 0 ? topG / topWeight : lowG / max(lowWeight, 0.001),
                topWeight > 0 ? topB / topWeight : lowB / max(lowWeight, 0.001)
            )
        } else {
            primarySample = (
                topWeight > 0 ? topR / topWeight : lowR / max(lowWeight, 0.001),
                topWeight > 0 ? topG / topWeight : lowG / max(lowWeight, 0.001),
                topWeight > 0 ? topB / topWeight : lowB / max(topWeight, 0.001)
            )
            secondarySample = (
                lowWeight > 0 ? lowR / lowWeight : topR / max(topWeight, 0.001),
                lowWeight > 0 ? lowG / lowWeight : topG / max(topWeight, 0.001),
                lowWeight > 0 ? lowB / lowWeight : topB / max(topWeight, 0.001)
            )
        }

        let p = tunedTone(
            r: primarySample.r,
            g: primarySample.g,
            b: primarySample.b,
            maxLuma: primaryMaxLuma
        )
        let s = tunedTone(
            r: secondarySample.r,
            g: secondarySample.g,
            b: secondarySample.b,
            maxLuma: secondaryMaxLuma
        )
        return MediaAmbientPalette(
            primaryRed: p.0,
            primaryGreen: p.1,
            primaryBlue: p.2,
            secondaryRed: s.0,
            secondaryGreen: s.1,
            secondaryBlue: s.2
        )
    }

    private static func tunedTone(r: Double, g: Double, b: Double, maxLuma: Double) -> (Double, Double, Double) {
        let clampedR = min(max(r, 0.04), 1.0)
        let clampedG = min(max(g, 0.04), 1.0)
        let clampedB = min(max(b, 0.06), 1.0)
        let luma = 0.299 * clampedR + 0.587 * clampedG + 0.114 * clampedB
        let scale = luma > maxLuma ? (maxLuma / luma) : 1.0
        return (clampedR * scale, clampedG * scale, clampedB * scale)
    }
}

/// Shared deep-gradient cinema backdrop canvas tinted from a media item's extracted palette.
public struct MediaAmbientBackdropCanvas: View {
    public let palette: MediaAmbientPalette

    public init(palette: MediaAmbientPalette) {
        self.palette = palette
    }

    public var body: some View {
        LinearGradient(
            colors: [
                palette.primaryColor,
                palette.secondaryColor.opacity(0.96),
                Color(red: 0.03, green: 0.04, blue: 0.06)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}
