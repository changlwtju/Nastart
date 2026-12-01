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
