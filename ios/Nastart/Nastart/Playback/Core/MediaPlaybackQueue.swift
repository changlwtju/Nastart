import Foundation

enum RepeatMode: Equatable {
    case off, all, one

    var nextMode: Self {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }
}

/// Controls whether Previous / Next stays within the tapped list or continues across the full library.
enum AudioQueueSwitchingScope: String, CaseIterable, Codable, Sendable, Identifiable {
    case library
    case collection

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library: return "按整个曲库（连续切歌）"
        case .collection: return "仅当前专辑 / 列表"
        }
    }

    var shortDescription: String {
        switch self {
        case .library:
            return "在专辑、歌手或搜索曲目起播时自动衔接全曲库上下曲，避免单曲或首尾曲无法切歌。"
        case .collection:
            return "上下曲仅限当前点击的专辑或列表范围。"
        }
    }
}

enum AudioQueueSwitchingPreferences {
    static let defaultsKey = "nastart.audio.queue_switching_scope"

    static func scope(from defaults: UserDefaults = .standard) -> AudioQueueSwitchingScope {
        guard let raw = defaults.string(forKey: defaultsKey),
              let scope = AudioQueueSwitchingScope(rawValue: raw) else {
            return .library
        }
        return scope
    }

    static func save(_ scope: AudioQueueSwitchingScope, to defaults: UserDefaults = .standard) {
        defaults.set(scope.rawValue, forKey: defaultsKey)
    }
}

/// Merges a tapped collection (e.g. a single album or search hit) into known library tracks when
/// library-wide previous/next switching is enabled, preserving contiguous album order.
enum AudioLibraryQueueBuilder {
    struct Result<Item> {
        let items: [Item]
        let startingIndex: Int
    }

    static func build<Item>(
        selected: Item,
        contextItems: [Item],
        libraryItems: [Item],
        scope: AudioQueueSwitchingScope,
        keepCollectionScoped: Bool,
        key: (Item) -> String,
        title: (Item) -> String
    ) -> Result<Item> {
        var contextSeen: Set<String> = []
        var dedupedContext: [Item] = []
        for item in contextItems {
            let itemKey = key(item)
            if contextSeen.insert(itemKey).inserted {
                dedupedContext.append(item)
            }
        }
        let selectedKey = key(selected)
        if !contextSeen.contains(selectedKey) {
            dedupedContext.insert(selected, at: 0)
            contextSeen.insert(selectedKey)
        }
        let localSelectedIndex = dedupedContext.firstIndex(where: { key($0) == selectedKey }) ?? 0

        guard scope == .library, !keepCollectionScoped, !libraryItems.isEmpty else {
            return Result(items: dedupedContext, startingIndex: localSelectedIndex)
        }

        var librarySeen: Set<String> = []
        var dedupedLibrary: [Item] = []
        for item in libraryItems {
            let itemKey = key(item)
            if librarySeen.insert(itemKey).inserted {
                dedupedLibrary.append(item)
            }
        }

        let remainingLibrary = dedupedLibrary.filter { !contextSeen.contains(key($0)) }
        guard !remainingLibrary.isEmpty else {
            return Result(items: dedupedContext, startingIndex: localSelectedIndex)
        }

        let before: [Item]
        let after: [Item]
        if let anchorIndex = dedupedLibrary.firstIndex(where: { contextSeen.contains(key($0)) }) {
            before = dedupedLibrary[..<anchorIndex].filter { !contextSeen.contains(key($0)) }
            after = dedupedLibrary[anchorIndex...].filter { !contextSeen.contains(key($0)) }
        } else {
            let anchorTitle = title(dedupedContext[0])
            var splitBefore: [Item] = []
            var splitAfter: [Item] = []
            for item in remainingLibrary {
                if title(item).localizedStandardCompare(anchorTitle) == .orderedAscending {
                    splitBefore.append(item)
                } else {
                    splitAfter.append(item)
                }
            }
            before = splitBefore
            after = splitAfter
        }

        let combined = before + dedupedContext + after
        return Result(items: combined, startingIndex: before.count + localSelectedIndex)
    }
}

struct AudioDecodedTrackSnapshot: Equatable, Sendable {
    let codecFourCC: UInt32?
    let sampleRateHz: Int?
    let channels: Int?
    let bitrateBps: Int?

    var formattedCodec: String {
        guard let codecFourCC, codecFourCC != 0 else { return "unknown" }
        let bytes = [
            UInt8(codecFourCC & 0xff),
            UInt8((codecFourCC >> 8) & 0xff),
            UInt8((codecFourCC >> 16) & 0xff),
            UInt8((codecFourCC >> 24) & 0xff)
        ]
        if bytes.allSatisfy({ (0x20...0x7e).contains($0) }),
           let ascii = String(bytes: bytes, encoding: .ascii)?
               .trimmingCharacters(in: .whitespaces),
           !ascii.isEmpty {
            return ascii
        }
        return String(format: "0x%08x", codecFourCC)
    }
}

struct AudioHTTPProbeSummary: Equatable, Sendable {
    let statusCode: Int
    let mimeType: String?
    let contentLength: String?
    let contentRange: String?
}

enum AudioStreamFormatEvidence {
    /// Formats a user-facing summary that clearly separates requested delivery specs
    /// from observed HTTP response headers and actual decoded audio track properties.
    static func summary(
        requestedExtension: String,
        requestedPolicyNote: String? = nil,
        metadataSampleRateHz: Double? = nil,
        httpProbe: AudioHTTPProbeSummary? = nil,
        decodedTrack: AudioDecodedTrackSnapshot? = nil
    ) -> [String] {
        var parts: [String] = []
        let cleanExt = requestedExtension.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanExt.isEmpty {
            if let requestedPolicyNote, !requestedPolicyNote.isEmpty {
                parts.append("请求 \(cleanExt.uppercased()) (\(requestedPolicyNote))")
            } else {
                parts.append(cleanExt.uppercased())
            }
        } else if let requestedPolicyNote, !requestedPolicyNote.isEmpty {
            parts.append("请求 \(requestedPolicyNote)")
        }

        if let decodedTrack {
            var decodedParts: [String] = []
            if decodedTrack.formattedCodec != "unknown" {
                decodedParts.append(decodedTrack.formattedCodec)
            }
            if let hz = decodedTrack.sampleRateHz, hz > 0 {
                let khz = (Double(hz) / 1_000).formatted(.number.precision(.fractionLength(0...2)))
                decodedParts.append("\(khz) kHz")
            }
            if let channels = decodedTrack.channels, channels > 0 {
                decodedParts.append("\(channels) ch")
            }
            if let bitrate = decodedTrack.bitrateBps, bitrate > 0 {
                decodedParts.append("\(bitrate / 1_000) kbps")
            }
            if !decodedParts.isEmpty {
                parts.append("实测解码 \(decodedParts.joined(separator: " / "))")
            }
        } else if let rate = metadataSampleRateHz, rate > 0, !cleanExt.isEmpty {
            parts.append("\((rate / 1_000).formatted(.number.precision(.fractionLength(0...2)))) kHz")
        }

        if let httpProbe {
            let mime = httpProbe.mimeType?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let mime, !mime.isEmpty, mime != "-" {
                parts.append("HTTP \(httpProbe.statusCode) \(mime)")
            } else {
                parts.append("HTTP \(httpProbe.statusCode)")
            }
        }
        return parts
    }
}

/// Coordinates optimistic timeline display, request coalescing, and settle latency measurement
/// for interactive audio seeks (slider scrubs, lyric taps, and ±15s jumps).
struct AudioSeekCoordinator: Equatable, Sendable {
    struct SettledEvent: Equatable, Sendable {
        let origin: String
        let targetSeconds: Double
        let settledClockSeconds: Double
        let latencyMs: Int
    }

    struct SeekRequest: Equatable, Sendable {
        let id: UUID
        let targetSeconds: Double
        let origin: String
        let requestedAt: Date
    }

    private(set) var activeRequest: SeekRequest?
    private(set) var optimisticSeconds: Double?
    private(set) var holdDeadline: Date?
    private(set) var lastSettledLatencyMs: Int?

    static func recommendedHoldDuration(isLocalFile: Bool, isPrivateNetwork: Bool?) -> TimeInterval {
        if isLocalFile { return 1.5 }
        return isPrivateNetwork == true ? 2.5 : 4.0
    }

    mutating func beginSeek(
        targetSeconds: Double,
        origin: String,
        holdDuration: TimeInterval = 1.5,
        now: Date = Date()
    ) -> SeekRequest {
        let clamped = max(0, targetSeconds.isFinite ? targetSeconds : 0)
        let request = SeekRequest(id: UUID(), targetSeconds: clamped, origin: origin, requestedAt: now)
        activeRequest = request
        optimisticSeconds = clamped
        holdDeadline = now.addingTimeInterval(max(0.25, holdDuration))
        return request
    }

    mutating func resolveClock(
        engineClock: Double,
        toleranceSeconds: Double = 1.75,
        now: Date = Date()
    ) -> (displaySeconds: Double, settled: SettledEvent?) {
        let cleanEngine = max(0, engineClock.isFinite ? engineClock : 0)
        guard let active = activeRequest else {
            return (cleanEngine, nil)
        }
        if abs(cleanEngine - active.targetSeconds) <= toleranceSeconds {
            let latencyMs = max(0, Int((now.timeIntervalSince(active.requestedAt) * 1_000).rounded()))
            lastSettledLatencyMs = latencyMs
            let event = SettledEvent(
                origin: active.origin,
                targetSeconds: active.targetSeconds,
                settledClockSeconds: cleanEngine,
                latencyMs: latencyMs
            )
            activeRequest = nil
            optimisticSeconds = nil
            holdDeadline = nil
            return (cleanEngine, event)
        }
        if let holdDeadline, now < holdDeadline, let optimisticSeconds {
            return (optimisticSeconds, nil)
        }
        activeRequest = nil
        optimisticSeconds = nil
        holdDeadline = nil
        return (cleanEngine, nil)
    }

    mutating func reset() {
        activeRequest = nil
        optimisticSeconds = nil
        holdDeadline = nil
    }
}

protocol OrderedPlaybackQueueItem: Identifiable where ID == UUID {
    var title: String { get }
}

/// The ordered requests are file identities. The presentation prepares only the item it plays.
struct OrderedPlaybackQueue<Item: OrderedPlaybackQueueItem> {
    enum PreviousAction: Equatable { case unavailable, restartCurrent, previous }
    enum Removal {
        case unchanged
        case play(Item)
        case stop
    }

    private(set) var requests: [Item]
    private(set) var currentIndex: Int?
    private var shuffledRequests: [Item]?
    var repeatMode: RepeatMode = .off

    init(requests: [Item], startingIndex: Int = 0) {
        self.requests = requests
        currentIndex = requests.indices.contains(startingIndex) ? startingIndex : requests.indices.first
    }

    var playbackOrder: [Item] { shuffledRequests ?? requests }
    var shuffleEnabled: Bool { shuffledRequests != nil }
    var current: Item? { currentIndex.map { playbackOrder[$0] } }
    var isFirst: Bool { currentIndex == playbackOrder.indices.first }
    var isLast: Bool { currentIndex == playbackOrder.indices.last }
    var count: Int { requests.count }
    var canGoPrevious: Bool { currentIndex != nil && (!isFirst || repeatMode == .all) }
    var canGoNext: Bool { currentIndex != nil && (!isLast || repeatMode == .all) }

    mutating func setShuffleEnabled(_ enabled: Bool) {
        guard enabled != shuffleEnabled else { return }
        let selected = current
        if enabled {
            let remaining = requests.filter { $0.id != selected?.id }
            var ordered = remaining.shuffled()
            if ordered.count > 1, ordered.map(\.id) == remaining.map(\.id) {
                ordered.swapAt(0, 1)
            }
            if let selected { ordered.insert(selected, at: 0) }
            shuffledRequests = ordered
        } else {
            shuffledRequests = nil
        }
        currentIndex = playbackOrder.firstIndex { $0.id == selected?.id }
    }

    @discardableResult
    mutating func next() -> Item? {
        move(by: 1)
    }

    @discardableResult
    mutating func previous() -> Item? {
        move(by: -1)
    }

    mutating func advance(afterPlaybackEnded: Bool = false) -> Item? {
        if afterPlaybackEnded && repeatMode == .one { return current }
        if let next = next() { return next }
        guard currentIndex != nil, repeatMode == .all else { return nil }
        currentIndex = playbackOrder.indices.first
        return current
    }

    mutating func retreat() -> Item? {
        if let previous = previous() { return previous }
        guard currentIndex != nil, repeatMode == .all else { return nil }
        currentIndex = playbackOrder.indices.last
        return current
    }

    func previousAction(elapsedSeconds: Double, restartPending: Bool = false) -> PreviousAction {
        guard canGoPrevious else { return .unavailable }
        return elapsedSeconds.isFinite && elapsedSeconds > 3 && !restartPending ? .restartCurrent : .previous
    }

    mutating func select(id: UUID) -> Item? {
        guard let index = playbackOrder.firstIndex(where: { $0.id == id }) else { return nil }
        currentIndex = index
        return current
    }

    mutating func remove(id: UUID) -> Removal {
        guard let index = playbackOrder.firstIndex(where: { $0.id == id }) else { return .unchanged }
        let removedCurrent = index == currentIndex
        requests.removeAll { $0.id == id }
        shuffledRequests?.remove(at: index)
        if removedCurrent {
            currentIndex = playbackOrder.indices.contains(index) ? index : nil
            if let current { return .play(current) }
            return .stop
        }
        if let currentIndex, index < currentIndex { self.currentIndex = currentIndex - 1 }
        return .unchanged
    }

    mutating func append(_ items: [Item]) {
        let existing = Set(requests.map(\.id))
        let fresh = items.filter { !existing.contains($0.id) }
        guard !fresh.isEmpty else { return }
        requests.append(contentsOf: fresh)
        shuffledRequests?.append(contentsOf: fresh)
        if currentIndex == nil && !playbackOrder.isEmpty { currentIndex = 0 }
    }

    mutating func insertNext(_ items: [Item]) {
        let existing = Set(requests.map(\.id))
        let fresh = items.filter { !existing.contains($0.id) }
        guard !fresh.isEmpty else { return }
        guard let currentIndex else {
            append(fresh)
            return
        }
        if var shuffled = shuffledRequests {
            let insertAt = min(shuffled.count, currentIndex + 1)
            shuffled.insert(contentsOf: fresh, at: insertAt)
            shuffledRequests = shuffled
            if let anchor = current, let requestIndex = requests.firstIndex(where: { $0.id == anchor.id }) {
                requests.insert(contentsOf: fresh, at: min(requests.count, requestIndex + 1))
            } else {
                requests.append(contentsOf: fresh)
            }
        } else {
            requests.insert(contentsOf: fresh, at: min(requests.count, currentIndex + 1))
        }
    }

    mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let ordered = playbackOrder
        guard !ordered.isEmpty, !source.isEmpty else { return }
        var moved = ordered
        let moving = source.sorted().compactMap { moved.indices.contains($0) ? moved[$0] : nil }
        guard !moving.isEmpty else { return }
        let removedBeforeDestination = source.filter { $0 < destination }.count
        for index in source.sorted(by: >) where moved.indices.contains(index) {
            moved.remove(at: index)
        }
        let target = max(0, min(moved.count, destination - removedBeforeDestination))
        moved.insert(contentsOf: moving, at: target)

        let currentID = current?.id
        if shuffledRequests != nil {
            shuffledRequests = moved
        } else {
            requests = moved
        }
        if let currentID {
            currentIndex = playbackOrder.firstIndex(where: { $0.id == currentID })
        }
    }

    mutating func clear() {
        requests.removeAll()
        shuffledRequests = nil
        currentIndex = nil
    }

    /// Preserve music tags unless they identify a different file in this folder.
    func displayTitle(taggedTitle: String?) -> String? {
        guard let current else { return taggedTitle }
        return displayTitle(for: current, taggedTitle: taggedTitle)
    }

    func displayTitle(for request: Item, taggedTitle: String?) -> String {
        let filename = Self.fileTitle(request)
        guard let taggedTitle = taggedTitle?.trimmingCharacters(in: .whitespacesAndNewlines),
              !taggedTitle.isEmpty else { return filename }
        if taggedTitle.localizedCaseInsensitiveCompare(filename) != .orderedSame,
           requests.contains(where: { $0.id != request.id
               && Self.fileTitle($0).localizedCaseInsensitiveCompare(taggedTitle) == .orderedSame }) {
            return filename
        }
        return taggedTitle
    }

    private static func fileTitle(_ request: Item) -> String {
        (request.title as NSString).deletingPathExtension
    }

    private mutating func move(by offset: Int) -> Item? {
        guard let currentIndex, playbackOrder.indices.contains(currentIndex + offset) else { return nil }
        self.currentIndex = currentIndex + offset
        return current
    }
}

#if os(iOS)
extension MediaPlaybackRequest: OrderedPlaybackQueueItem {}

typealias MediaPlaybackQueue = OrderedPlaybackQueue<MediaPlaybackRequest>

extension OrderedPlaybackQueue where Item == MediaPlaybackRequest {
    static func orderedFiles(_ files: [FileItem], sort: FileBrowserSort, ascending: Bool) -> [FileItem] {
        sort.sorted(files.filter { $0.kind == .audio || $0.kind == .video || $0.kind == .discImage },
                    ascending: ascending)
    }
}
#endif
