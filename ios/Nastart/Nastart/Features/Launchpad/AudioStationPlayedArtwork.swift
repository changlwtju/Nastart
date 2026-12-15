import CryptoKit
import Foundation
import ImageIO
import NetworkMedia

struct AudioStationPlayedArtworkProof: Equatable {
    struct Directory: Hashable {
        let name: String
        let albumArtist: String?
        let year: Int?

        init(_ album: AudioStationAlbum) {
            name = album.name
            albumArtist = album.albumArtist
            year = album.year
        }
    }

    let directory: Directory
    let songIDs: Set<String>
    let cacheKey: String

    enum Rejection: String, Error {
        case responseAuthorizationMismatch = "response-authorization-mismatch"
        case malformedDirectory = "malformed-directory"
        case unparsedMembers = "unparsed-members"
        case inconsistentDirectoryTotal = "inconsistent-directory-total"
        case incompleteDirectory = "incomplete-directory"
        case directoryRequestFailed = "directory-request-failed"
        case ambiguousCatalogAlbum = "ambiguous-catalog-album"
        case noMembers = "no-members"
        case missingOriginalAlbum = "missing-original-album"
        case albumMismatch = "album-mismatch"
        case missingOriginalAlbumArtist = "missing-original-album-artist"
        case albumArtistMismatch = "album-artist-mismatch"
        case mixedAlbumArtists = "mixed-album-artists"
        case missingOriginalEdition = "missing-original-edition"
        case editionMismatch = "edition-mismatch"
        case mixedEditions = "mixed-editions"
        case conflictingIdentifierCandidates = "conflicting-identifier-candidates"
        case duplicateMember = "duplicate-member"
        case duplicateTrackPosition = "duplicate-track-position"
        case cacheIdentityUnavailable = "cache-identity-unavailable"
    }

    static func verify(album: AudioStationAlbum, originals: [AudioStationSong],
                       authorization: AudioStationSession) -> Result<Self, Rejection> {
        guard !originals.isEmpty else { return .failure(.noMembers) }
        guard originals.allSatisfy({ !$0.artworkLookupUsesAlbumScope && $0.album != nil }) else {
            return .failure(.missingOriginalAlbum)
        }
        guard originals.allSatisfy({ $0.album == album.name }) else { return .failure(.albumMismatch) }
        let artists = Set(originals.compactMap(\.albumArtist))
        let years = Set(originals.compactMap(\.year).filter { $0 > 0 })
        if artists.count > 1 { return .failure(.mixedAlbumArtists) }
        if years.count > 1 { return .failure(.mixedEditions) }
        guard let artist = artists.first, originals.allSatisfy({ $0.albumArtist == artist }) else {
            return .failure(.missingOriginalAlbumArtist)
        }
        guard let year = years.first, originals.allSatisfy({ $0.year == year }) else {
            return .failure(.missingOriginalEdition)
        }
        guard album.albumArtist.map({ $0 == artist }) ?? true else { return .failure(.albumArtistMismatch) }
        guard album.year.map({ $0 == year }) ?? true else { return .failure(.editionMismatch) }
        guard !album.identifierCandidates.hasConflictingCandidates(tracks: originals) else {
            return .failure(.conflictingIdentifierCandidates)
        }
        let ids = Set(originals.map(\.id))
        let positions = originals.compactMap { song in
            song.trackNumber.map { "\(song.discNumber ?? 1):\($0)" }
        }
        guard ids.count == originals.count else { return .failure(.duplicateMember) }
        guard Set(positions).count == positions.count else { return .failure(.duplicateTrackPosition) }

        // Keep the established cache scope for exact, original catalog tags and membership.
        let scope = [authorization.baseURL.absoluteString, authorization.username, authorization.sid,
                     album.name, artist, String(year)] + ids.sorted()
        guard let encoded = try? JSONEncoder().encode(scope) else { return .failure(.cacheIdentityUnavailable) }
        let cacheKey = SHA256.hash(data: encoded).map { String(format: "%02x", $0) }.joined()
        return .success(Self(directory: .init(album), songIDs: ids, cacheKey: cacheKey))
    }

}

struct AudioStationPlayedArtwork {
    let image: CGImage
    let originalWidth: Int
    let originalHeight: Int

    static func sourceDimensions(_ source: CGImageSource?) -> (width: Int, height: Int)? {
        guard let source,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, width > 0,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, height > 0 else { return nil }
        return (width, height)
    }

    init(image: CGImage, originalWidth: Int, originalHeight: Int) {
        self.image = image
        self.originalWidth = originalWidth
        self.originalHeight = originalHeight
    }

    var diagnostic: String {
        "source=played-embedded original=\(originalWidth)x\(originalHeight) decoded=\(image.width)x\(image.height)"
    }

    static func fallback(_ artwork: Self?, original: CGImage?, confirmedMissing: Bool) -> Self? {
        guard confirmedMissing, original == nil else { return nil }
        return artwork
    }
}

struct AudioStationPlayedArtworkGate {
    private var playbackConfirmed = false
    private var embedded: AudioStationPlayedArtwork?

    mutating func confirmPlayback() { playbackConfirmed = true }
    mutating func decoded(_ artwork: AudioStationPlayedArtwork) { embedded = artwork }

    mutating func take() -> AudioStationPlayedArtwork? {
        guard playbackConfirmed else { return nil }
        defer { embedded = nil }
        return embedded
    }
}

actor AudioStationPlayedArtworkCache {
    static let shared = AudioStationPlayedArtworkCache(directory: FileManager.default
        .urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("AudioStationPlayedArtwork.v1"))

    private struct Record: Codable {
        let originalWidth: Int
        let originalHeight: Int
        let png: Data
    }

    private let directory: URL?

    init(directory: URL?) {
        self.directory = directory
    }

    func load(key: String) -> AudioStationPlayedArtwork? {
        guard let path = directory?.appendingPathComponent(key),
              let bytes = try? Data(contentsOf: path),
              let record = try? PropertyListDecoder().decode(Record.self, from: bytes),
              let source = CGImageSourceCreateWithData(record.png as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return AudioStationPlayedArtwork(image: image, originalWidth: record.originalWidth, originalHeight: record.originalHeight)
    }

    func save(_ artwork: AudioStationPlayedArtwork, key: String) -> Bool {
        guard let directory, !Task.isCancelled else { return false }
        if load(key: key) != nil { return true }
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(destination, artwork.image, nil)
        guard CGImageDestinationFinalize(destination), bytes.length <= 8 * 1024 * 1024 else { return false }
        do {
            let record = Record(originalWidth: artwork.originalWidth, originalHeight: artwork.originalHeight, png: bytes as Data)
            let encoded = try PropertyListEncoder().encode(record)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try encoded.write(to: directory.appendingPathComponent(key), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            return false
        }
    }
}
