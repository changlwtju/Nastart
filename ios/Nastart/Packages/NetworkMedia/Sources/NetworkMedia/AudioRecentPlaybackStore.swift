import Foundation

/// Lightweight music playback history record per (source, server, account).
/// Intentionally omits playback position so ordinary music tracks never force resume bookmarks.
public struct AudioRecentSongRecord: Codable, Equatable, Identifiable, Sendable {
    public let songID: String
    public let title: String
    public let artist: String?
    public let album: String?
    public let albumID: String?
    public let coverArtID: String?
    public let path: String
    public let fileExtension: String
    public let durationSeconds: Double?
    public let filesize: Int64?
    public let playedAt: Date

    public var id: String { songID }

    public init(
        songID: String,
        title: String,
        artist: String? = nil,
        album: String? = nil,
        albumID: String? = nil,
        coverArtID: String? = nil,
        path: String = "",
        fileExtension: String = "",
        durationSeconds: Double? = nil,
        filesize: Int64? = nil,
        playedAt: Date = Date()
    ) {
        self.songID = songID
        self.title = title
        self.artist = artist
        self.album = album
        self.albumID = albumID
        self.coverArtID = coverArtID
        self.path = path
        self.fileExtension = fileExtension
        self.durationSeconds = durationSeconds
        self.filesize = filesize
        self.playedAt = playedAt
    }

    public init(audioStationSong song: AudioStationSong, playedAt: Date = Date()) {
        self.init(
            songID: song.id,
            title: song.title,
            artist: song.artist,
            album: song.album,
            albumID: nil,
            coverArtID: song.id,
            path: song.path,
            fileExtension: song.codec,
            durationSeconds: song.durationSeconds,
            filesize: song.filesize,
            playedAt: playedAt
        )
    }

    public init(subsonicSong song: SubsonicSong, playedAt: Date = Date()) {
        self.init(
            songID: song.id,
            title: song.title,
            artist: song.artist,
            album: song.album,
            albumID: song.albumId,
            coverArtID: song.coverArt,
            path: song.path ?? song.title,
            fileExtension: song.suffix ?? "",
            durationSeconds: song.duration.map(Double.init),
            filesize: song.size,
            playedAt: playedAt
        )
    }

    public var asAudioStationSong: AudioStationSong {
        AudioStationSong(
            id: songID,
            title: title,
            path: path.isEmpty ? title : path,
            codec: fileExtension,
            artist: artist,
            album: album,
            durationSeconds: durationSeconds,
            filesize: filesize
        )
    }

    public var asSubsonicSong: SubsonicSong {
        SubsonicSong(
            id: songID,
            title: title,
            album: album,
            albumId: albumID,
            artist: artist,
            coverArt: coverArtID,
            size: filesize,
            suffix: fileExtension.isEmpty ? nil : fileExtension,
            duration: durationSeconds.map { Int($0.rounded()) },
            path: path.isEmpty ? nil : path
        )
    }
}

/// Lightweight per-source, per-server, per-account history of recently played audio items.
@MainActor
public final class AudioRecentPlaybackStore: ObservableObject {
    public static let shared = AudioRecentPlaybackStore()
    private static let storageKey = "nastart.audio.recentPlayback.v1"
    public static let maxEntriesPerScope = 40

    @Published private var recordsByScope: [String: [AudioRecentSongRecord]]
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([String: [AudioRecentSongRecord]].self, from: data) {
            recordsByScope = decoded
        } else {
            recordsByScope = [:]
        }
    }

    public static func scopeKey(sourceKind: String, serverURL: URL, username: String) -> String {
        let scheme = serverURL.scheme?.lowercased() ?? ""
        let host = serverURL.host?.lowercased() ?? ""
        let port = serverURL.port ?? (scheme == "https" ? 443 : 80)
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return "\(sourceKind.lowercased())|\(scheme)://\(host):\(port)|\(cleanUser)"
    }

    public static func audioStationScopeKey(for session: AudioStationSession) -> String {
        scopeKey(sourceKind: "audiostation", serverURL: session.baseURL, username: session.username)
    }

    public static func subsonicScopeKey(for session: SubsonicSession) -> String {
        scopeKey(sourceKind: "subsonic", serverURL: session.endpoint, username: session.username)
    }

    public func records(forScopeKey scopeKey: String) -> [AudioRecentSongRecord] {
        guard !scopeKey.isEmpty else { return [] }
        return recordsByScope[scopeKey] ?? []
    }

    public func record(_ entry: AudioRecentSongRecord, inScope scopeKey: String) {
        guard !scopeKey.isEmpty, !entry.songID.isEmpty else { return }
        var current = recordsByScope[scopeKey] ?? []
        current.removeAll(where: { $0.songID == entry.songID })
        current.insert(entry, at: 0)
        if current.count > Self.maxEntriesPerScope {
            current = Array(current.prefix(Self.maxEntriesPerScope))
        }
        recordsByScope[scopeKey] = current
        persist()
    }

    public func clear(inScope scopeKey: String) {
        guard !scopeKey.isEmpty else { return }
        recordsByScope.removeValue(forKey: scopeKey)
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(recordsByScope) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
