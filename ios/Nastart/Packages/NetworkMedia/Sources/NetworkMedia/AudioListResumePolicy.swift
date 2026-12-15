import Foundation

/// Governs starting a new listening session from a list. An active session keeps its own position.
public enum AudioListResumePolicy {
    private static let spokenCategories: Set<String> = [
        "podcast", "podcasts", "audiobook", "audiobooks", "spoken word",
        "recordings", "voice memos", "播客", "有声书", "錄音", "录音"
    ]

    public static func allowsResume(path: String?, fileExtension: String? = nil,
                                    genre: String? = nil, duration: Double?) -> Bool {
        isSpokenAudio(path: path, fileExtension: fileExtension, genre: genre)
            || (duration.map { $0.isFinite && $0 >= 20 * 60 } ?? false)
    }

    static func isSpokenAudio(path: String?, fileExtension: String?, genre: String?) -> Bool {
        let pathExtension = path.map { ($0 as NSString).pathExtension }
        if fileExtension?.lowercased() == "m4b" || pathExtension?.lowercased() == "m4b" { return true }
        let folders = path?.lowercased().split(separator: "/").dropLast().map(String.init) ?? []
        let tags = [genre?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()].compactMap { $0 }
        return (folders + tags).contains(where: spokenCategories.contains)
    }
}

public extension AudioStationSong {
    var allowsListResume: Bool {
        AudioListResumePolicy.isSpokenAudio(path: path, fileExtension: codec, genre: genre)
    }
}

public extension SubsonicSong {
    var allowsListResume: Bool {
        AudioListResumePolicy.isSpokenAudio(path: path, fileExtension: suffix, genre: genre)
    }
}
