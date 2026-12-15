#if DEBUG
import Foundation
import ImageIO
import os

enum WebDAVDirectoryDiagnostic {
    enum Role: String, Sendable { case poster, backdrop }

    struct ImageResult: Sendable {
        let role: Role
        let outcome: String
        var candidateCount = 0
        var asset: String?
        var httpStatus: Int?
        var preview: CGImage?
    }

    struct Report: Sendable {
        let directory: String
        var listStatus: Int?
        var listingOutcome: String
        var videoCount = 0
        var supportedImageCount = 0
        var results: [ImageResult] = []
    }

    static func run(source: WebDAVClient, library: NetworkLibrary, target: RemoteMediaEntry) async throws -> Report {
        guard !target.isDirectory, target.isVideo, (target.path.name as NSString).pathExtension.lowercased() == "mp4",
              target.path != library.root, target.path.isWithin(library.root),
              let parent = target.path.parent, parent.isWithin(library.root),
              source.scope.baseURL == (try WebDAVScope(address: library.address)).baseURL else { throw NetworkMediaError.outsideRoot }
        let id = LocalArtworkTrace.identity(library: library.id, path: parent)
        let status = OSAllocatedUnfairLock(initialState: Int?.none)
        let listed: [RemoteMediaEntry]
        do {
            listed = try await source.list(parent) { value in status.withLock { $0 = value } }
        } catch is CancellationError { throw CancellationError() }
        catch { return Report(directory: id, listStatus: status.withLock { $0 }, listingOutcome: LocalArtworkTrace.outcome(error)) }
        let listStatus = status.withLock { $0 }
        guard listed.allSatisfy({ $0.path.parent == parent }), Set(listed.map(\.path)).count == listed.count else {
            return Report(directory: id, listStatus: listStatus, listingOutcome: "incomplete-listing")
        }
        let siblings = listed.map { item in
            var resolved = item
            if item.path == target.path, !item.isDirectory { resolved.metadata = target.metadata }
            return resolved
        }
        let selection = LocalArtworkSelection(siblings: siblings)
        var report = Report(directory: id, listStatus: listStatus, listingOutcome: "ok",
                            videoCount: siblings.filter(\.isVideo).count, supportedImageCount: selection.supportedImageCount)
        guard let video = siblings.first(where: { $0.path == target.path && $0.isVideo }) else {
            report.listingOutcome = "target-absent"
            return report
        }
        var posterCount = 0, backdropCount = 0
        let matches: [(Role, LocalArtworkSelection.NamedMatch?)] = [
            (.poster, selection.posterMatch(video: video) { posterCount = $0 }),
            (.backdrop, selection.backdropMatch(video: video) { backdropCount = $0 })
        ]
        for ((role, match), count) in zip(matches, [posterCount, backdropCount]) {
            try Task.checkCancellation()
            guard let match, match.reference.path.parent == parent else {
                report.results.append(ImageResult(role: role, outcome: selection.supportedImageCount == 0 ? "no-supported-image" : "images-present-unmatched",
                                                  candidateCount: count))
                continue
            }
            var result = try await read(match, role: role, parent: parent, library: library.id, source: source)
            result.candidateCount = count
            report.results.append(result)
        }
        return report
    }

    private static func read(_ match: LocalArtworkSelection.NamedMatch, role: Role, parent: DAVPath,
                             library: UUID, source: WebDAVClient) async throws -> ImageResult {
        let asset = LocalArtworkTrace.identity(library: library, path: match.reference.path)
        let status = OSAllocatedUnfairLock(initialState: Int?.none)
        let data: Data
        do {
            // Only the server and ephemeral preview are consulted. No index or image cache participates.
            data = try await source.readArtwork(match.reference, root: parent) { value in status.withLock { $0 = value } }
        } catch is CancellationError { throw CancellationError() }
        catch {
            return ImageResult(role: role, outcome: match.rule.rawValue + " · " + LocalArtworkTrace.outcome(error),
                               asset: asset, httpStatus: status.withLock { $0 })
        }
        let preview = try? makePreview(data)
        return ImageResult(role: role, outcome: match.rule.rawValue + (preview == nil ? " · decode-failed" : " · decoded"),
                           asset: asset, httpStatus: status.withLock { $0 }, preview: preview)
    }

    private static func makePreview(_ data: Data) throws -> CGImage {
        try LocalArtworkDecoder.validate(data)
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let preview = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 640,
                kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { throw NetworkMediaError.invalidArtwork }
        return preview
    }
}
#endif
