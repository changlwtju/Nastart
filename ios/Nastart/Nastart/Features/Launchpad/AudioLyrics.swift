import Foundation
import CryptoKit
import OSLog

struct AudioLyricLine: Identifiable, Equatable {
    let id: Int
    let seconds: Double?
    let text: String
}

enum AudioLyricsParser {
    static func parse(_ data: Data) -> [AudioLyricLine] {
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let lyrics = object["Lyrics"] as? [[String: Any]] {
            return lyrics.enumerated().compactMap { index, row in
                guard let text = (row["Text"] as? String)?.audioTagText else { return nil }
                let seconds = (row["Start"] as? NSNumber).map { $0.doubleValue / 10_000_000 }
                return AudioLyricLine(id: index, seconds: seconds, text: text)
            }
        }
        guard !data.isEmpty else { return [] }
        let encoding: String.Encoding = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
            ? .utf16 : .utf8
        guard let text = String(data: data, encoding: encoding) else { return [] }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines
            .union(CharacterSet(charactersIn: "\u{FEFF}")))
        // File Station and reverse proxies sometimes send error bodies as 200.
        let lower = cleaned.prefix(15).lowercased()
        guard !lower.hasPrefix("<!doctype"), !lower.hasPrefix("<html"),
              !cleaned.hasPrefix("{") else { return [] }
        return parse(cleaned)
    }

    static func parse(_ text: String) -> [AudioLyricLine] {
        return parseLRC(text)
    }

    static func plain(_ text: String) -> [AudioLyricLine] {
        text.components(separatedBy: .newlines).compactMap(\.audioTagText)
            .enumerated().map { AudioLyricLine(id: $0.offset, seconds: nil, text: $0.element) }
    }

    private static let lrcTimestampPattern: NSRegularExpression = {
        // Constant pattern verified by AudioLyricsTests.
        try! NSRegularExpression(pattern: #"\[(\d+):(\d{2}(?:\.\d+)?)\]"#)
    }()
    private static let lrcOffsetPattern: NSRegularExpression = {
        // Constant pattern verified by AudioLyricsTests.
        try! NSRegularExpression(pattern: #"(?i)\[offset:([+-]?\d+)\]"#)
    }()
    private static let lrcTagPattern: NSRegularExpression = {
        // Constant pattern verified by AudioLyricsTests.
        try! NSRegularExpression(pattern: #"(?i)^\[(?:ar|al|ti|au|by|offset|length|re|ve|id|tool):[^\]]*\]$"#)
    }()

    private static func parseLRC(_ text: String) -> [AudioLyricLine] {
        let pattern = lrcTimestampPattern
        let offsetPattern = lrcOffsetPattern
        let tagPattern = lrcTagPattern
        let ns = text as NSString
        let offsetMatch = offsetPattern.firstMatch(in: text, range: NSRange(location: 0, length: ns.length))
        let offset = offsetMatch.flatMap { Double(ns.substring(with: $0.range(at: 1))) }.map { $0 / 1000 } ?? 0
        var lines: [(Double, String)] = []
        for raw in text.components(separatedBy: .newlines) {
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            let ns = value as NSString
            let matches = pattern.matches(in: value, range: NSRange(location: 0, length: ns.length))
            if let last = matches.last, matches.first?.range.location == 0 {
                let words = ns.substring(from: NSMaxRange(last.range)).trimmingCharacters(in: .whitespaces)
                for match in matches {
                    let minute = Double(ns.substring(with: match.range(at: 1))) ?? 0
                    let second = Double(ns.substring(with: match.range(at: 2))) ?? 0
                    let time = minute * 60 + second + offset
                    if time.isFinite { lines.append((max(0, time), words)) }
                }
            }
        }
        if lines.contains(where: { !$0.1.isEmpty }) {
            return timed(lines)
        }
        return plain(text.components(separatedBy: .newlines).filter { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            let range = NSRange(line.startIndex..., in: line)
            return tagPattern.firstMatch(in: line, range: range) == nil
                && pattern.firstMatch(in: line, range: range) == nil
        }.joined(separator: "\n"))
    }

    static func timed(_ lines: [(Double, String)]) -> [AudioLyricLine] {
        lines.sorted { $0.0 < $1.0 }.enumerated().map {
            AudioLyricLine(id: $0.offset, seconds: $0.element.0, text: $0.element.1)
        }
    }
}

extension String {
    var audioTagText: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return trimmed.isEmpty ? nil : trimmed
    }
}

struct AudioLyricsQuery: Equatable {
    let artist: String
    let track: String
    let album: String?
    let duration: Int

    init?(filename: String, fileExtension: String, title: String?, artist: String?,
          album: String?, duration: Double?) {
        guard let duration, duration.isFinite, (0.5...3_600).contains(duration) else { return nil }
        let name = (filename as NSString).pathExtension.caseInsensitiveCompare(fileExtension) == .orderedSame
            ? (filename as NSString).deletingPathExtension : filename
        let unnumbered = name.replacingOccurrences(
            of: #"^\s*(?:\d{1,3}\s*[.、_-]\s*|\d{1,3}\s+)"#, with: "", options: .regularExpression)
        let parts = unnumbered.range(of: #"\s+[–—-]\s+"#, options: .regularExpression)
        let fileArtist = parts.flatMap { String(unnumbered[..<$0.lowerBound]).audioTagText }
        let fileTrack = parts.map { String(unnumbered[$0.upperBound...]) } ?? unnumbered
        let cleanTrack = fileTrack.replacingOccurrences(
            of: #"\s*[（(](?:\d+|(?i:official (?:audio|video)|lyrics?|audio))\s*[)）]\s*$"#,
            with: "", options: .regularExpression)
        guard let artist = artist?.audioTagText ?? fileArtist,
              let track = title?.audioTagText ?? cleanTrack.audioTagText else { return nil }
        self.artist = artist
        self.track = track
        self.album = album?.audioTagText
        self.duration = Int(duration.rounded())
    }

    static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var cacheKey: String {
        let fields = [Self.normalized(artist), Self.normalized(track), String(duration)]
        let data = (try? JSONEncoder().encode(fields)) ?? Data()
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

struct OnlineAudioLyrics: Codable {
    let text: String
    let isSynced: Bool

    var lines: [AudioLyricLine] {
        isSynced ? AudioLyricsParser.parse(text) : AudioLyricsParser.plain(text)
    }
}

actor AudioLyricsCache {
    static let shared = AudioLyricsCache(file: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        .first?.appendingPathComponent("AudioLyrics/lyrics.json"))
    private let file: URL?
    private let lifetime: TimeInterval
    private let capacity: Int
    private var entries: [String: Entry]?

    private struct Entry: Codable {
        let lyrics: OnlineAudioLyrics
        let added: Date
    }

    init(file: URL?, lifetime: TimeInterval = 30 * 86_400, capacity: Int = 128) {
        self.file = file
        self.lifetime = lifetime
        self.capacity = capacity
    }

    func lyrics(for query: AudioLyricsQuery, now: Date = Date()) -> OnlineAudioLyrics? {
        loadEntries()
        guard let entry = entries?[query.cacheKey], now.timeIntervalSince(entry.added) < lifetime else { return nil }
        return entry.lyrics
    }

    func store(_ lyrics: OnlineAudioLyrics, for query: AudioLyricsQuery, now: Date = Date()) {
        loadEntries()
        var current = (entries ?? [:]).filter { now.timeIntervalSince($0.value.added) < lifetime }
        current[query.cacheKey] = Entry(lyrics: lyrics, added: now)
        for entry in current.sorted(by: { $0.value.added > $1.value.added }).dropFirst(capacity) {
            current.removeValue(forKey: entry.key)
        }
        entries = current
        guard let file, let data = try? JSONEncoder().encode(current) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    func clear() throws {
        if let file, FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
        entries = [:]
    }

    private func loadEntries() {
        guard entries == nil else { return }
        entries = file.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
    }
}

enum AudioTextDisplayMode: String, CaseIterable, Identifiable {
    case system
    case simplified
    case original

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "随系统"
        case .simplified: return "简体"
        case .original: return "原文"
        }
    }
}

enum AudioTextDisplayPreferences {
    static let storageKey = "audio.display.text_mode"

    static func load(from defaults: UserDefaults = .standard) -> AudioTextDisplayMode {
        guard let raw = defaults.string(forKey: storageKey),
              let mode = AudioTextDisplayMode(rawValue: raw) else {
            return .system
        }
        return mode
    }

    static func save(_ mode: AudioTextDisplayMode, to defaults: UserDefaults = .standard) {
        defaults.set(mode.rawValue, forKey: storageKey)
    }
}

enum AudioDisplayText {
    private static let toSimplified = StringTransform("Traditional-Simplified")

    static func simplified(_ text: String) -> String {
        text.applyingTransform(toSimplified, reverse: false) ?? text
    }

    static func display(_ text: String) -> String {
        preferred(text)
    }

    static func preferred(
        _ text: String,
        mode: AudioTextDisplayMode = AudioTextDisplayPreferences.load(),
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> String {
        switch mode {
        case .original:
            return text
        case .simplified:
            return simplified(text)
        case .system:
            if prefersTraditionalChinese(preferredLanguages) {
                return text
            }
            return simplified(text)
        }
    }

    private static func prefersTraditionalChinese(_ languages: [String]) -> Bool {
        guard let primary = languages.first?.lowercased() else { return false }
        return primary.hasPrefix("zh-hant")
            || primary.contains("-tw")
            || primary.contains("-hk")
            || primary.contains("-mo")
    }
}

struct AudioCollectionQuery {
    private let text: String
    private let simplified: String

    init(_ input: String) {
        text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        simplified = AudioDisplayText.simplified(text)
    }

    var isActive: Bool { !text.isEmpty }

    func matches(_ fields: String?...) -> Bool {
        guard isActive else { return true }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
        return fields.compactMap { $0 }.contains { field in
            field.range(of: text, options: options, locale: .current) != nil
                || AudioDisplayText.simplified(field).range(of: simplified, options: options, locale: .current) != nil
        }
    }
}

struct AudioLyricsPresentation {
    private(set) var rawLines: [AudioLyricLine] = []
    private(set) var lines: [AudioLyricLine] = []
    private(set) var usesOnlineLyrics = false
    private(set) var lowConfidenceSkipped = false
    private var prefersLyrics = true

    var canToggle: Bool { !lines.isEmpty }
    var showsLyrics: Bool { prefersLyrics && canToggle }
    var hasTimedLines: Bool { lines.contains { $0.seconds != nil && !$0.text.isEmpty } }
    var isPlainTextOnly: Bool { !lines.isEmpty && !hasTimedLines }

    mutating func setLines(
        _ lines: [AudioLyricLine],
        online: Bool = false,
        displayMode: AudioTextDisplayMode = AudioTextDisplayPreferences.load()
    ) {
        rawLines = lines
        self.lines = Self.formatted(lines, mode: displayMode)
        usesOnlineLyrics = online && !lines.isEmpty
        if !lines.isEmpty {
            lowConfidenceSkipped = false
        }
    }

    mutating func applyDisplayMode(_ mode: AudioTextDisplayMode = AudioTextDisplayPreferences.load()) {
        lines = Self.formatted(rawLines, mode: mode)
    }

    mutating func markLowConfidenceOnlineMatchSkipped() {
        guard rawLines.isEmpty else { return }
        lowConfidenceSkipped = true
    }

    private static func formatted(_ lines: [AudioLyricLine], mode: AudioTextDisplayMode) -> [AudioLyricLine] {
        lines.map {
            AudioLyricLine(id: $0.id, seconds: $0.seconds, text: AudioDisplayText.preferred($0.text, mode: mode))
        }
    }

    mutating func toggle() {
        if canToggle { prefersLyrics.toggle() }
    }

    func lookupIfNeeded(
        makeQuery: () async -> AudioLyricsQuery?,
        fetch: (AudioLyricsQuery) async -> OnlineAudioLyrics?
    ) async -> OnlineAudioLyrics? {
        guard lines.isEmpty, !Task.isCancelled else { return nil }
        guard let query = await makeQuery(), !Task.isCancelled else {
            AudioLyricsDiagnostics.record("lookup skipped: query unavailable or view dismissed")
            return nil
        }
        return await fetch(query)
    }
}

enum AudioLyricsDiagnostics {
    #if DEBUG
    private static let logger = Logger(subsystem: "com.nastart.audio", category: "lyrics")
    #endif

    static func record(_ message: String) {
        #if DEBUG
        logger.notice("\(message, privacy: .public)")
        #endif
    }
}

enum LRCLIBLookupResult {
    case found(OnlineAudioLyrics)
    case lowConfidenceSkipped
    case notFound
}

struct LRCLIBClient {
    static let origin = URL(string: "https://lrclib.net")!
    var cache: AudioLyricsCache = .shared
    var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 5
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    func lyrics(for query: AudioLyricsQuery, observe: ((String) -> Void)? = nil) async -> OnlineAudioLyrics? {
        switch await lookup(for: query, observe: observe) {
        case .found(let lyrics):
            return lyrics
        case .lowConfidenceSkipped, .notFound:
            return nil
        }
    }

    func lookup(for query: AudioLyricsQuery, observe: ((String) -> Void)? = nil) async -> LRCLIBLookupResult {
        if let cached = await cache.lyrics(for: query) {
            AudioLyricsDiagnostics.record("LRCLIB cache hit")
            observe?("not-requested reason=cache-hit parse=\(cached.isSynced ? "timed" : "plain")")
            return .found(cached)
        }
        guard !Task.isCancelled else { observe?("not-requested reason=cancelled"); return .notFound }
        var phase = "exact"
        var sawUnconfidentCandidate = false
        do {
            let names = [URLQueryItem(name: "artist_name", value: query.artist),
                         URLQueryItem(name: "track_name", value: query.track)]
            var exact = names + [URLQueryItem(name: "duration", value: String(query.duration))]
            if let album = query.album { exact.append(URLQueryItem(name: "album_name", value: album)) }
            observe?("phase=exact requested")
            let (data, status) = try await response(path: "get", items: exact) {
                observe?("phase=exact http=\($0)")
            }
            if status == 200 {
                if let track = try? JSONDecoder().decode(Track.self, from: data) {
                    if track.matches(query) {
                        if track.instrumental == true {
                            observe?("phase=exact api=match parse=instrumental")
                            return .notFound
                        }
                        if let lyrics = track.lyrics {
                            guard !Task.isCancelled else { return .notFound }
                            observe?("phase=exact api=match parse=\(lyrics.isSynced ? "timed" : "plain")")
                            await cache.store(lyrics, for: query)
                            return .found(lyrics)
                        }
                        observe?("phase=exact api=match parse=no-usable-lyrics")
                    } else {
                        sawUnconfidentCandidate = true
                        observe?("phase=exact api=no-match")
                    }
                } else {
                    observe?("phase=exact api=format-mismatch")
                }
            }
            guard !Task.isCancelled, status == 404 || status == 200 else {
                return sawUnconfidentCandidate ? .lowConfidenceSkipped : .notFound
            }
            phase = "search"
            observe?("phase=search requested")
            let (search, searchStatus) = try await response(path: "search", items: names) {
                observe?("phase=search http=\($0)")
            }
            guard !Task.isCancelled, searchStatus == 200 else {
                return sawUnconfidentCandidate ? .lowConfidenceSkipped : .notFound
            }
            let tracks = try JSONDecoder().decode([Track].self, from: search)
            if !tracks.isEmpty && !tracks.contains(where: { $0.matches(query) }) {
                sawUnconfidentCandidate = true
            }
            let match = tracks.filter { $0.matches(query) }.min {
                abs($0.duration - Double(query.duration)) < abs($1.duration - Double(query.duration))
            }
            guard let match else {
                observe?("phase=search api=no-match")
                return sawUnconfidentCandidate ? .lowConfidenceSkipped : .notFound
            }
            guard match.instrumental != true, let lyrics = match.lyrics else {
                observe?("phase=search api=match parse=\(match.instrumental == true ? "instrumental" : "no-usable-lyrics")")
                return .notFound
            }
            observe?("phase=search api=match parse=\(lyrics.isSynced ? "timed" : "plain")")
            await cache.store(lyrics, for: query)
            return .found(lyrics)
        } catch {
            let code = (error as? URLError)?.code.rawValue
            let outcome = Task.isCancelled ? "cancelled" : error is DecodingError ? "format-mismatch" : "request-failed"
            observe?("phase=\(phase) result=\(outcome) url-code=\(code ?? 0)")
            AudioLyricsDiagnostics.record("LRCLIB failed: urlError=\(code.map(String.init) ?? "none") cancelled=\(Task.isCancelled)")
            return sawUnconfidentCandidate ? .lowConfidenceSkipped : .notFound
        }
    }

    private func response(path: String, items: [URLQueryItem], status didReceiveStatus: (Int) -> Void) async throws -> (Data, Int) {
        var components = URLComponents(url: Self.origin, resolvingAgainstBaseURL: false)!
        components.path = "/api/" + path
        components.queryItems = items
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
        request.setValue("Nastart/\(version) (https://nastart.lagransun.cn)", forHTTPHeaderField: "User-Agent")
        AudioLyricsDiagnostics.record("LRCLIB /api/\(path) started")
        let (bytes, response) = try await session.bytes(for: request)
        defer { bytes.task.cancel() }
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw URLError(.badServerResponse) }
        AudioLyricsDiagnostics.record("LRCLIB /api/\(path) HTTP \(status)")
        didReceiveStatus(status)
        guard status == 200 else { return (Data(), status) }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 1_024 * 1_024 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        return (data, status)
    }

    private struct Track: Decodable {
        let trackName: String
        let artistName: String
        let duration: Double
        let instrumental: Bool?
        let syncedLyrics: String?
        let plainLyrics: String?

        func matches(_ query: AudioLyricsQuery) -> Bool {
            abs(duration - Double(query.duration)) <= 3
                && AudioLyricsQuery.normalized(trackName) == AudioLyricsQuery.normalized(query.track)
                && AudioLyricsQuery.normalized(artistName) == AudioLyricsQuery.normalized(query.artist)
        }

        var lyrics: OnlineAudioLyrics? {
            if let synced = syncedLyrics?.audioTagText, synced.utf8.count <= 128 * 1_024,
               AudioLyricsParser.parse(synced).contains(where: { $0.seconds != nil && !$0.text.isEmpty }) {
                return OnlineAudioLyrics(text: synced, isSynced: true)
            }
            return plainLyrics?.audioTagText.flatMap {
                $0.utf8.count <= 128 * 1_024 ? OnlineAudioLyrics(text: $0, isSynced: false) : nil
            }
        }
    }
}
