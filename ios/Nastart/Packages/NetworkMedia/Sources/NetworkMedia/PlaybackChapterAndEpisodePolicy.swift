import Foundation

/// A normalized chapter marker parsed from media servers (`Jellyfin` / `Emby` / `Plex`) or embedded container metadata.
public struct PlaybackChapter: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: String
    public let title: String
    public let startSeconds: Double
    public let endSeconds: Double?

    public init(
        id: String? = nil,
        title: String,
        startSeconds: Double,
        endSeconds: Double? = nil
    ) {
        let clampedStart = startSeconds.isFinite ? max(0, startSeconds) : 0
        let normalizedEnd: Double? = {
            guard let endSeconds, endSeconds.isFinite, endSeconds > clampedStart else { return nil }
            return endSeconds
        }()
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = trimmedTitle
        self.startSeconds = clampedStart
        self.endSeconds = normalizedEnd
        if let id = id?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty {
            self.id = id
        } else {
            self.id = String(format: "%.3f|%@", clampedStart, trimmedTitle)
        }
    }

    public var displayTitle: String {
        title.isEmpty ? formattedStartTime : title
    }

    public var formattedStartTime: String {
        Self.formatTime(startSeconds)
    }

    public static func formatTime(_ seconds: Double) -> String {
        let totalSeconds = max(0, Int((seconds.isFinite ? seconds : 0).rounded(.down)))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secs = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }
}

public enum PlaybackChapterCatalogPolicy {
    /// Normalizes, sorts, deduplicates near-identical chapter starts, and fills missing `endSeconds`
    /// from the next chapter start (or `totalDuration` for the final chapter).
    public static func normalize(
        _ rawChapters: [PlaybackChapter],
        totalDuration: Double? = nil
    ) -> [PlaybackChapter] {
        let validDuration = totalDuration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let sorted = rawChapters
            .filter { $0.startSeconds.isFinite && $0.startSeconds >= 0 }
            .sorted { lhs, rhs in
                if abs(lhs.startSeconds - rhs.startSeconds) > 0.001 {
                    return lhs.startSeconds < rhs.startSeconds
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }

        var deduped: [PlaybackChapter] = []
        deduped.reserveCapacity(sorted.count)
        for chapter in sorted {
            if let last = deduped.last, abs(last.startSeconds - chapter.startSeconds) <= 0.25 {
                if last.title.isEmpty && !chapter.title.isEmpty {
                    deduped[deduped.count - 1] = chapter
                }
                continue
            }
            deduped.append(chapter)
        }

        return deduped.enumerated().map { index, chapter in
            let nextStart = index + 1 < deduped.count ? deduped[index + 1].startSeconds : validDuration
            let resolvedEnd: Double? = {
                if let explicit = chapter.endSeconds, explicit > chapter.startSeconds {
                    return nextStart.map { min(explicit, $0) } ?? explicit
                }
                if let nextStart, nextStart > chapter.startSeconds {
                    return nextStart
                }
                return nil
            }()
            let resolvedTitle = chapter.title.isEmpty
                ? "章节 \(index + 1)"
                : chapter.title
            return PlaybackChapter(
                id: "chapter-\(index)-\(Int((chapter.startSeconds * 1000).rounded()))",
                title: resolvedTitle,
                startSeconds: chapter.startSeconds,
                endSeconds: resolvedEnd
            )
        }
    }

    /// Returns the active chapter at `currentSeconds`, matching the latest chapter whose start
    /// is at or before `currentSeconds` (within a small tolerance so boundaries match predictably).
    public static func activeChapter(
        in chapters: [PlaybackChapter],
        at currentSeconds: Double
    ) -> PlaybackChapter? {
        guard !chapters.isEmpty, currentSeconds.isFinite else { return nil }
        let position = max(0, currentSeconds)
        var current: PlaybackChapter?
        for chapter in chapters {
            if chapter.startSeconds <= position + 0.25 {
                current = chapter
            } else {
                break
            }
        }
        return current ?? chapters.first
    }
}

/// Canonical episode entry used by in-player season/episode switching (`PX-12`).
public struct PlaybackEpisodeOption: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: String
    public let seasonNumber: Int?
    public let episodeNumber: Int?
    public let title: String
    public let subtitle: String?
    public let durationSeconds: Double?
    public let progress: Double?
    public let isPlayed: Bool
    public let isCurrent: Bool

    public init(
        id: String,
        seasonNumber: Int? = nil,
        episodeNumber: Int? = nil,
        title: String,
        subtitle: String? = nil,
        durationSeconds: Double? = nil,
        progress: Double? = nil,
        isPlayed: Bool = false,
        isCurrent: Bool = false
    ) {
        self.id = id
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.title = title
        self.subtitle = subtitle
        self.durationSeconds = durationSeconds.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        if let progress, progress.isFinite {
            self.progress = min(max(progress, 0), 1)
        } else {
            self.progress = nil
        }
        self.isPlayed = isPlayed
        self.isCurrent = isCurrent
    }

    public var shortCode: String? {
        switch (seasonNumber, episodeNumber) {
        case let (season?, episode?):
            return String(format: "S%02dE%02d", season, episode)
        case let (nil, episode?):
            return "E\(episode)"
        default:
            return nil
        }
    }

    public var displayTitle: String {
        if let shortCode {
            return "\(shortCode) · \(title)"
        }
        return title
    }
}

public struct PlaybackSeasonSection: Identifiable, Equatable, Hashable, Sendable {
    public let seasonNumber: Int?
    public let title: String
    public let episodes: [PlaybackEpisodeOption]

    public var id: String {
        seasonNumber.map { "season-\($0)" } ?? "season-other"
    }

    public init(seasonNumber: Int?, title: String? = nil, episodes: [PlaybackEpisodeOption]) {
        self.seasonNumber = seasonNumber
        if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            self.title = title
        } else if let seasonNumber {
            self.title = seasonNumber == 0 ? "特别篇" : "第 \(seasonNumber) 季"
        } else {
            self.title = "全部剧集"
        }
        self.episodes = episodes
    }
}

public enum PlaybackEpisodeCatalogPolicy {
    public static func sortedEpisodes(_ episodes: [PlaybackEpisodeOption]) -> [PlaybackEpisodeOption] {
        episodes.sorted { lhs, rhs in
            switch (lhs.seasonNumber, rhs.seasonNumber) {
            case let (l?, r?) where l != r:
                if l == 0 { return false }
                if r == 0 { return true }
                return l < r
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                break
            }
            switch (lhs.episodeNumber, rhs.episodeNumber) {
            case let (l?, r?) where l != r:
                return l < r
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                break
            }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }

    public static func seasons(from episodes: [PlaybackEpisodeOption]) -> [PlaybackSeasonSection] {
        let sorted = sortedEpisodes(episodes)
        var grouped: [Int?: [PlaybackEpisodeOption]] = [:]
        var orderedKeys: [Int?] = []
        for episode in sorted {
            if grouped[episode.seasonNumber] == nil {
                orderedKeys.append(episode.seasonNumber)
            }
            grouped[episode.seasonNumber, default: []].append(episode)
        }
        return orderedKeys.map { key in
            PlaybackSeasonSection(seasonNumber: key, episodes: grouped[key] ?? [])
        }
    }
}
