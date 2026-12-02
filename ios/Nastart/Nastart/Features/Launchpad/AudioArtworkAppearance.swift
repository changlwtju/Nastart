import SwiftUI
import UIKit
import NetworkMedia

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
    private let underlying: MediaAmbientPalette

    static let fallback = AudioArtworkPalette(
        primaryRed: 0.14,
        primaryGreen: 0.21,
        primaryBlue: 0.34,
        secondaryRed: 0.08,
        secondaryGreen: 0.11,
        secondaryBlue: 0.19
    )

    init(
        primaryRed: Double,
        primaryGreen: Double,
        primaryBlue: Double,
        secondaryRed: Double,
        secondaryGreen: Double,
        secondaryBlue: Double
    ) {
        self.underlying = MediaAmbientPalette(
            primaryRed: primaryRed,
            primaryGreen: primaryGreen,
            primaryBlue: primaryBlue,
            secondaryRed: secondaryRed,
            secondaryGreen: secondaryGreen,
            secondaryBlue: secondaryBlue
        )
    }

    private init(_ underlying: MediaAmbientPalette) {
        self.underlying = underlying
    }

    var primaryRed: Double { underlying.primaryRed }
    var primaryGreen: Double { underlying.primaryGreen }
    var primaryBlue: Double { underlying.primaryBlue }
    var secondaryRed: Double { underlying.secondaryRed }
    var secondaryGreen: Double { underlying.secondaryGreen }
    var secondaryBlue: Double { underlying.secondaryBlue }

    var primaryColor: Color { underlying.primaryColor }
    var secondaryColor: Color { underlying.secondaryColor }
    var accentGlow: Color { underlying.accentGlow }

    static func extract(from data: Data?) -> AudioArtworkPalette {
        guard let data, let image = UIImage(data: data) else { return .fallback }
        return extract(from: image)
    }

    static func extract(from image: UIImage?) -> AudioArtworkPalette {
        guard image?.cgImage != nil else { return .fallback }
        return AudioArtworkPalette(
            MediaAmbientPalette.extract(
                from: image,
                primaryMaxLuma: 0.42,
                secondaryMaxLuma: 0.24,
                favorLowerHalf: false
            )
        )
    }
}
