import Combine
import Foundation

struct PlaybackIntroRange: Codable, Equatable {
    let start: TimeInterval
    let end: TimeInterval

    func fits(duration: TimeInterval) -> Bool {
        start.isFinite && end.isFinite && duration.isFinite
            && start >= 0 && start < end && end < duration
    }

    func contains(_ seconds: TimeInterval) -> Bool { start <= seconds && seconds < end }
}

enum PlaybackIntroScope: String, CaseIterable, Hashable {
    case episode
    case season
}

struct PlaybackIntroContext: Equatable {
    let episodeKey: String
    let seasonKey: String?

    init?(source: MediaPlaybackSource, endpoint: URL, account: String, serverID: String? = nil,
          seriesID: String, episodeID: String, mediaVersion: String? = nil, season: Int?) {
        guard !account.isEmpty, !seriesID.isEmpty, !episodeID.isEmpty else { return nil }
        func key(_ scope: PlaybackIntroScope, identity: String, version: String = "") -> String {
            let components = ["intro", source.rawValue, serverID ?? "", seriesID, scope.rawValue, identity, version]
            let path = components.map { "\($0.utf8.count):\($0)" }.joined()
            return LocalPlaybackResumeStore.key(server: endpoint, account: account, path: path,
                byteLength: nil, modifiedAt: nil)
        }
        episodeKey = key(.episode, identity: episodeID, version: mediaVersion ?? "")
        // Specials and uncatalogued episodes can each have their own intro.
        seasonKey = season.flatMap { $0 > 0 ? key(.season, identity: String($0)) : nil }
    }

    func key(for scope: PlaybackIntroScope) -> String? {
        switch scope {
        case .episode: return episodeKey
        case .season: return seasonKey
        }
    }
}

struct PlaybackCreditsMarker: Codable, Equatable {
    enum Destination: Equatable {
        case seek(TimeInterval)
        case nextEpisode
    }

    let start: TimeInterval
    let postCreditsStart: TimeInterval?

    func fits(duration: TimeInterval) -> Bool {
        guard start.isFinite, duration.isFinite, start > 0, start < duration else { return false }
        return postCreditsStart.map { $0.isFinite && $0 > start && $0 < duration } ?? true
    }

    func destination(at seconds: TimeInterval, duration: TimeInterval, hasNext: Bool) -> Destination? {
        guard fits(duration: duration), seconds >= start, seconds < duration else { return nil }
        if let postCreditsStart {
            return seconds < postCreditsStart ? .seek(postCreditsStart) : nil
        }
        return hasNext ? .nextEpisode : nil
    }
}

/// A new clock baseline after a seek, pause or renderer replacement cannot
/// trigger an automatic transition from a position already inside the credits.
struct PlaybackCreditsAutoSkip {
    private struct Sample {
        let marker: PlaybackCreditsMarker
        let seekGeneration: Int
        let position: TimeInterval
    }

    private var previous: Sample?
    private var didSkip = false

    mutating func resetSample() { previous = nil }
    mutating func recordManualSkip() { didSkip = true }

    mutating func observe(_ marker: PlaybackCreditsMarker?, position: TimeInterval,
                          duration: TimeInterval, seekGeneration: Int, hasNext: Bool,
                          allowsNextEpisode: Bool) -> PlaybackCreditsMarker.Destination? {
        guard !didSkip, let marker, position.isFinite else { resetSample(); return nil }
        let before = previous
        previous = Sample(marker: marker, seekGeneration: seekGeneration, position: position)
        guard let before, before.marker == marker, before.seekGeneration == seekGeneration,
              before.position < marker.start,
              let destination = marker.destination(at: position, duration: duration, hasNext: hasNext),
              destination != .nextEpisode || allowsNextEpisode else { return nil }
        didSkip = true
        return destination
    }
}

@MainActor
final class PlaybackEpisodeMarkerStore: ObservableObject {
    static let shared = PlaybackEpisodeMarkerStore()
    private static let introKey = "playback.introRanges.v1"
    private static let creditsKey = "playback.creditsMarkers.v1"
    private static let autoSkipKey = "playback.autoSkipCredits"

    private let defaults: UserDefaults
    @Published private var ranges: [String: PlaybackIntroRange]
    @Published private var credits: [String: PlaybackCreditsMarker]
    @Published var autoSkipCredits: Bool {
        didSet { defaults.set(autoSkipCredits, forKey: Self.autoSkipKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        ranges = defaults.data(forKey: Self.introKey)
            .flatMap { try? JSONDecoder().decode([String: PlaybackIntroRange].self, from: $0) } ?? [:]
        credits = defaults.data(forKey: Self.creditsKey)
            .flatMap { try? JSONDecoder().decode([String: PlaybackCreditsMarker].self, from: $0) } ?? [:]
        autoSkipCredits = defaults.bool(forKey: Self.autoSkipKey)
    }

    func range(for context: PlaybackIntroContext, scope: PlaybackIntroScope) -> PlaybackIntroRange? {
        context.key(for: scope).flatMap { ranges[$0] }
    }

    func effectiveRange(for context: PlaybackIntroContext, duration: TimeInterval) -> PlaybackIntroRange? {
        for scope in PlaybackIntroScope.allCases {
            if let range = range(for: context, scope: scope), range.fits(duration: duration) { return range }
        }
        return nil
    }

    func save(_ range: PlaybackIntroRange, for context: PlaybackIntroContext,
              scope: PlaybackIntroScope, duration: TimeInterval) {
        guard range.fits(duration: duration), let key = context.key(for: scope) else { return }
        ranges[key] = range
        persist(ranges, key: Self.introKey)
    }

    func remove(for context: PlaybackIntroContext, scope: PlaybackIntroScope) {
        guard let key = context.key(for: scope), ranges.removeValue(forKey: key) != nil else { return }
        persist(ranges, key: Self.introKey)
    }

    func creditsMarker(for context: PlaybackIntroContext) -> PlaybackCreditsMarker? {
        credits[context.episodeKey]
    }

    func saveCredits(_ marker: PlaybackCreditsMarker, for context: PlaybackIntroContext, duration: TimeInterval) {
        guard marker.fits(duration: duration) else { return }
        credits[context.episodeKey] = marker
        persist(credits, key: Self.creditsKey)
    }

    func removeCredits(for context: PlaybackIntroContext) {
        guard credits.removeValue(forKey: context.episodeKey) != nil else { return }
        persist(credits, key: Self.creditsKey)
    }

    private func persist(_ value: some Encodable, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}
