import Foundation
import Testing
@testable import NetworkMedia

@Suite
struct PlaybackChapterAndEpisodePolicyTests {
    @Test
    func chapterNormalizationSortsDedupesAndComputesBoundaries() {
        let raw = [
            PlaybackChapter(title: "End Credits", startSeconds: 1800),
            PlaybackChapter(title: "", startSeconds: 0),
            PlaybackChapter(title: "Cold Open", startSeconds: 0.1),
            PlaybackChapter(title: "Title Sequence", startSeconds: 125.0)
        ]

        let normalized = PlaybackChapterCatalogPolicy.normalize(raw, totalDuration: 2400)
        #expect(normalized.count == 3)
        #expect(normalized[0].title == "Cold Open")
        #expect(normalized[0].startSeconds == 0.1)
        #expect(normalized[0].endSeconds == 125.0)
        #expect(normalized[1].title == "Title Sequence")
        #expect(normalized[1].formattedStartTime == "02:05")
        #expect(normalized[1].endSeconds == 1800.0)
        #expect(normalized[2].title == "End Credits")
        #expect(normalized[2].formattedStartTime == "30:00")
        #expect(normalized[2].endSeconds == 2400.0)

        #expect(PlaybackChapterCatalogPolicy.activeChapter(in: normalized, at: 0)?.title == "Cold Open")
        #expect(PlaybackChapterCatalogPolicy.activeChapter(in: normalized, at: 125.0)?.title == "Title Sequence")
        #expect(PlaybackChapterCatalogPolicy.activeChapter(in: normalized, at: 2000.0)?.title == "End Credits")
        #expect(PlaybackChapterCatalogPolicy.activeChapter(in: [], at: 50) == nil)
    }

    @Test
    func emptyChapterFallbackUsesSequentialLabelAndHourFormatting() {
        let normalized = PlaybackChapterCatalogPolicy.normalize([
            PlaybackChapter(title: "   ", startSeconds: 3661)
        ])
        #expect(normalized.count == 1)
        #expect(normalized[0].displayTitle == "章节 1")
        #expect(normalized[0].formattedStartTime == "1:01:01")
    }

    @Test
    func episodeCatalogGroupsSeasonsWithSpecialsLastAndSortsEpisodes() {
        let episodes = [
            PlaybackEpisodeOption(id: "sp1", seasonNumber: 0, episodeNumber: 1, title: "Bonus"),
            PlaybackEpisodeOption(id: "s2e2", seasonNumber: 2, episodeNumber: 2, title: "S2 Second"),
            PlaybackEpisodeOption(id: "s1e2", seasonNumber: 1, episodeNumber: 2, title: "Second", progress: 0.4),
            PlaybackEpisodeOption(id: "s1e1", seasonNumber: 1, episodeNumber: 1, title: "Pilot", isPlayed: true),
            PlaybackEpisodeOption(id: "s2e1", seasonNumber: 2, episodeNumber: 1, title: "S2 First", isCurrent: true)
        ]

        let sections = PlaybackEpisodeCatalogPolicy.seasons(from: episodes)
        #expect(sections.map(\.seasonNumber) == [1, 2, 0])
        #expect(sections[0].title == "第 1 季")
        #expect(sections[0].episodes.map(\.id) == ["s1e1", "s1e2"])
        #expect(sections[0].episodes[0].displayTitle == "S01E01 · Pilot")
        #expect(sections[1].title == "第 2 季")
        #expect(sections[1].episodes.map(\.id) == ["s2e1", "s2e2"])
        #expect(sections[2].title == "特别篇")
    }

    @Test
    func embyAndPlexDecodeChaptersAndHierarchyFields() throws {
        let embyJSON = """
        {
          "Id": "ep-9",
          "Name": "Winter Is Coming",
          "Type": "Episode",
          "SeriesId": "series-1",
          "ParentIndexNumber": 1,
          "IndexNumber": 1,
          "RunTimeTicks": 36000000000,
          "Chapters": [
            {"Name": "Prologue", "StartPositionTicks": 0},
            {"Name": "Main Titles", "StartPositionTicks": 4200000000}
          ]
        }
        """
        let emby = try JSONDecoder().decode(EmbyMediaEntry.self, from: Data(embyJSON.utf8))
        #expect(emby.SeriesId == "series-1")
        #expect(emby.ParentIndexNumber == 1)
        #expect(emby.IndexNumber == 1)
        #expect(emby.playbackChapters.count == 2)
        #expect(emby.playbackChapters[1].title == "Main Titles")
        #expect(emby.playbackChapters[1].startSeconds == 420)
        #expect(emby.playbackChapters[1].endSeconds == 3600)

        let plex = PlexMediaItem(
            ratingKey: "101",
            key: "/library/metadata/101",
            type: "episode",
            title: "The Kingsroad",
            grandparentTitle: "Game of Thrones",
            parentRatingKey: "100",
            grandparentRatingKey: "99",
            index: 2,
            parentIndex: 1,
            durationMs: 3_360_000,
            chapters: [
                PlexChapter(tag: "Intro", index: 1, startTimeOffsetMs: 0, endTimeOffsetMs: 90_000),
                PlexChapter(tag: nil, index: 2, startTimeOffsetMs: 90_000, endTimeOffsetMs: nil)
            ]
        )
        #expect(plex.grandparentRatingKey == "99")
        #expect(plex.playbackChapters.count == 2)
        #expect(plex.playbackChapters[0].title == "Intro")
        #expect(plex.playbackChapters[0].endSeconds == 90)
        #expect(plex.playbackChapters[1].title == "章节 2")
        #expect(plex.playbackChapters[1].endSeconds == 3360)
    }
}
