import Foundation

/// An image that was actually listed beside the video. No NFO URL is followed.
public struct LocalArtworkReference: Codable, Equatable, Sendable {
    public static let maximumBytes = 8 * 1024 * 1024
    public let path: DAVPath
    public let size: Int64?
    public let modified: String?
    public let etag: String?
    init(_ entry: RemoteMediaEntry) {
        path = entry.path; size = entry.size; modified = entry.modified; etag = entry.etag
    }
    var hasVersionHint: Bool { !(etag?.isEmpty ?? true) || (size != nil && !(modified?.isEmpty ?? true)) }
    func isValid(root: DAVPath, video: DAVPath? = nil) -> Bool {
        path != root && path.isWithin(root) && Self.isSupported(path.name)
            && (video == nil || path.parent == video?.parent ||
                (video.flatMap(BluRayLayout.movieFolder).map { $0.isWithin(root) && path.parent == $0 } ?? false))
            && (size.map { $0 >= 0 && $0 <= Self.maximumBytes } ?? true)
    }
    static func isSupported(_ name: String) -> Bool {
        ["jpg", "jpeg", "png"].contains((name as NSString).pathExtension.lowercased())
    }
}

/// Exact video-stem posters first. A shared folder poster is used only for a
/// single movie, never guessed for several movies or individual TV episodes.
struct LocalArtworkSelection {
    enum Scope: String { case file, season, series }
    enum NameRule: String, Sendable { case fileStem = "file-stem", displayTitle = "display-title", folderName = "folder-convention" }
    struct NamedMatch {
        let reference: LocalArtworkReference
        let rule: NameRule
    }
    struct Match {
        let scope: Scope
        let reference: LocalArtworkReference
    }
    func traceMatch(_ reference: LocalArtworkReference?, library: UUID, item: DAVPath, role: String,
                    trace: LocalArtworkTrace.Sink = LocalArtworkTrace.sink) {
        let result = reference.map { "matched|asset-" + LocalArtworkTrace.identity(library: library, path: $0.path) }
            ?? (named.isEmpty ? "no-supported-image" : "images-present-unmatched")
        trace(LocalArtworkTrace.identity(library: library, path: item), role, "listing-match", result)
    }
    static func indexedBackdrop(file: RemoteMediaEntry, series: LocalSeriesMetadata?) -> Match? {
        if let reference = series?.backdrop { return Match(scope: .series, reference: reference) }
        if let reference = file.metadata?.backdrop { return Match(scope: .file, reference: reference) }
        if let reference = file.metadata?.seasonBackdrop { return Match(scope: .season, reference: reference) }
        return file.metadata?.series?.backdrop.map { Match(scope: .series, reference: $0) }
    }
    func folderArtwork(_ folder: DAVPath) -> (poster: LocalArtworkReference?, backdrop: LocalArtworkReference?) {
        let stem = folder.name
        return (
            pick([stem + "-poster", stem + ".poster", "poster", "folder", "cover"], folder: folder),
            pick([stem + "-fanart", stem + ".fanart", stem + "-backdrop", stem + ".backdrop",
                "fanart", "backdrop", "background", "banner"], folder: folder)
        )
    }
    private let movieFiles: Set<String>
    private let uniqueDisplayTitles: Set<String>
    private let named: [String: [RemoteMediaEntry]]
    var supportedImageCount: Int { named.values.reduce(0) { $0 + $1.count } }
    init(siblings: [RemoteMediaEntry]) {
        let videos = siblings.filter(\.isVideo)
        movieFiles = MediaPresentation.sharesMovieFolder(videos) ? Set(videos.map(\.id)) : []
        var titleOwners: [String: Set<String>] = [:]
        for video in videos {
            titleOwners[Self.titleKey(video), default: []].insert(video.id)
            let stem = (video.path.name as NSString).deletingPathExtension
            titleOwners[Self.normalizedTitle(stem), default: []].insert(video.id)
        }
        uniqueDisplayTitles = Set(videos.compactMap { titleOwners[Self.titleKey($0)] == [$0.id] ? $0.id : nil })
        named = Dictionary(grouping: siblings.filter { !$0.isDirectory && LocalArtworkReference.isSupported($0.path.name) },
                           by: { $0.path.name.lowercased() })
    }
    private static func titleKey(_ video: RemoteMediaEntry) -> String {
        let title = (video.metadata ?? MediaFilenameParser.identify(video.path)).title
        return normalizedTitle(title)
    }
    private static func normalizedTitle(_ title: String) -> String {
        title.lowercased().split(whereSeparator: { $0.isWhitespace || "._-".contains($0) }).joined(separator: " ")
    }
    func candidate(video: RemoteMediaEntry) -> LocalArtworkReference? {
        posterMatch(video: video)?.reference
    }
    func posterMatch(video: RemoteMediaEntry, countCandidates: ((Int) -> Void)? = nil) -> NamedMatch? {
        guard let folder = video.path.parent else { return nil }
        let stem = (video.path.name as NSString).deletingPathExtension
        let metadata = video.metadata ?? MediaFilenameParser.identify(video.path)
        var names = ["\(stem)-poster", "\(stem).poster", stem]
        if metadata.kind == .episode {
            names.insert("\(stem)-thumb", at: 1)
        }
        var rules = names.map { ($0, NameRule.fileStem) }
        if metadata.kind != .episode, uniqueDisplayTitles.contains(video.id) {
            let title = metadata.title
            rules += [title + "-poster", title + ".poster"].map { ($0, .displayTitle) }
        }
        if movieFiles.contains(video.id) {
            rules += ["poster", "movie", "folder", "cover", "movieset-poster"].map { ($0, .folderName) }
        }
        return pickMatch(rules, folder: folder, countCandidates: countCandidates)
    }
    /// Backdrops are distinct from posters. Only listed siblings are eligible;
    /// a generic image must never be borrowed by unrelated movies or episodes.
    func backdropCandidate(video: RemoteMediaEntry) -> LocalArtworkReference? {
        backdropMatch(video: video)?.reference
    }
    func backdropMatch(video: RemoteMediaEntry, countCandidates: ((Int) -> Void)? = nil) -> NamedMatch? {
        guard let folder = video.path.parent else { return nil }
        let stem = (video.path.name as NSString).deletingPathExtension
        var names = [stem + "-fanart", stem + ".fanart", stem + "-backdrop", stem + ".backdrop"].map { ($0, NameRule.fileStem) }
        if (video.metadata ?? MediaFilenameParser.identify(video.path)).kind != .episode {
            if uniqueDisplayTitles.contains(video.id) {
                let title = (video.metadata ?? MediaFilenameParser.identify(video.path)).title
                names += [title + "-fanart", title + ".fanart", title + "-backdrop"].map { ($0, .displayTitle) }
            }
            if movieFiles.contains(video.id) { names += ["fanart", "backdrop", "background", "banner"].map { ($0, .folderName) } }
        }
        return pickMatch(names, folder: folder, countCandidates: countCandidates)
    }
    private func pick(_ names: [String], folder: DAVPath) -> LocalArtworkReference? {
        pickMatch(names.map { ($0, .folderName) }, folder: folder)?.reference
    }
    private func pickMatch(_ names: [(String, NameRule)], folder: DAVPath, countCandidates: ((Int) -> Void)? = nil) -> NamedMatch? {
        let extensions = ["jpg", "jpeg", "png"]
        if let countCandidates {
            let stems = Set(names.map { $0.0.lowercased() })
            countCandidates(stems.reduce(0) { subtotal, stem in
                subtotal + extensions.reduce(0) { $0 + (named[stem + "." + $1]?.count ?? 0) }
            })
        }
        for (name, rule) in names {
            for ext in extensions {
                guard let candidates = named[name.lowercased() + "." + ext] else { continue }
                guard candidates.count == 1, let entry = candidates.first,
                      entry.path.parent == folder else { return nil }
                let reference = LocalArtworkReference(entry)
                if reference.size.map({ $0 > 0 && $0 <= LocalArtworkReference.maximumBytes }) ?? true {
                    return NamedMatch(reference: reference, rule: rule)
                }
            }
        }
        return nil
    }
}

public protocol ReadOnlyArtworkSource: ReadOnlyDirectorySource {
    func readArtwork(_ reference: LocalArtworkReference, root: DAVPath) async throws -> Data
}
