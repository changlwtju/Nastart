import SwiftUI
import UIKit

/// Resolves sidecar or folder-level album artwork filenames alongside audio files.
enum AudioFolderArtworkMatcher {
    static let supportedExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "heic"]
    private static let folderCoverNames = [
        "cover",
        "folder",
        "front",
        "album",
        "albumart",
        "artwork",
        "poster",
    ]

    struct Candidate {
        let filename: String
        let isDirectory: Bool

        init(filename: String, isDirectory: Bool = false) {
            self.filename = filename
            self.isDirectory = isDirectory
        }
    }

    static func bestMatchIndex<C: Collection>(
        in candidates: C,
        forTrackFilename trackFilename: String,
        filename: (C.Element) -> String,
        isDirectory: (C.Element) -> Bool
    ) -> C.Index? {
        let trackStem = URL(fileURLWithPath: trackFilename)
            .deletingPathExtension()
            .lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        var fallbackFolderMatch: (rank: Int, index: C.Index)?
        for index in candidates.indices {
            let item = candidates[index]
            guard !isDirectory(item) else { continue }
            let name = filename(item)
            let url = URL(fileURLWithPath: name)
            let ext = url.pathExtension.lowercased()
            guard supportedExtensions.contains(ext) else { continue }
            let stem = url.deletingPathExtension().lastPathComponent
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if !trackStem.isEmpty, stem == trackStem {
                return index
            }
            if let rank = folderCoverNames.firstIndex(of: stem) {
                if fallbackFolderMatch == nil || rank < fallbackFolderMatch!.rank {
                    fallbackFolderMatch = (rank, index)
                }
            }
        }
        return fallbackFolderMatch?.index
    }
}

/// Ambient backdrop palette sampled from album artwork with safe dark contrast.
struct AudioArtworkPalette: Equatable {
    let primaryRed: Double
    let primaryGreen: Double
    let primaryBlue: Double
    let secondaryRed: Double
    let secondaryGreen: Double
    let secondaryBlue: Double

    static let fallback = AudioArtworkPalette(
        primaryRed: 0.14,
        primaryGreen: 0.21,
        primaryBlue: 0.34,
        secondaryRed: 0.08,
        secondaryGreen: 0.11,
        secondaryBlue: 0.19
    )

    var primaryColor: Color {
        Color(red: primaryRed, green: primaryGreen, blue: primaryBlue)
    }

    var secondaryColor: Color {
        Color(red: secondaryRed, green: secondaryGreen, blue: secondaryBlue)
    }

    var accentGlow: Color {
        Color(
            red: min(0.88, primaryRed * 1.45 + 0.12),
            green: min(0.88, primaryGreen * 1.45 + 0.12),
            blue: min(0.92, primaryBlue * 1.45 + 0.14)
        )
    }

    static func extract(from data: Data?) -> AudioArtworkPalette {
        guard let data, let image = UIImage(data: data) else { return .fallback }
        return extract(from: image)
    }

    static func extract(from image: UIImage?) -> AudioArtworkPalette {
        guard let cgImage = image?.cgImage else { return .fallback }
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
                let richness = (0.35 + sat * 1.5) * (luma > 0.06 && luma < 0.94 ? 1.0 : 0.45)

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
        let p = tunedTone(
            r: topWeight > 0 ? topR / topWeight : lowR / max(lowWeight, 0.001),
            g: topWeight > 0 ? topG / topWeight : lowG / max(lowWeight, 0.001),
            b: topWeight > 0 ? topB / topWeight : lowB / max(lowWeight, 0.001),
            maxLuma: 0.42
        )
        let s = tunedTone(
            r: lowWeight > 0 ? lowR / lowWeight : topR / max(topWeight, 0.001),
            g: lowWeight > 0 ? lowG / lowWeight : topG / max(topWeight, 0.001),
            b: lowWeight > 0 ? lowB / lowWeight : topB / max(topWeight, 0.001),
            maxLuma: 0.24
        )
        return AudioArtworkPalette(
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
        return (
            max(0.05, clampedR * scale),
            max(0.06, clampedG * scale),
            max(0.08, clampedB * scale)
        )
    }
}
