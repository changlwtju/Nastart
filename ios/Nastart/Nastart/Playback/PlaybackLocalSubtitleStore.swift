import CryptoKit
import Foundation

struct PlaybackLocalSubtitle: Equatable, Sendable {
    let name: String
    let url: URL
}

/// Retains one app-private copy per video without persisting the Files URL.
actor PlaybackLocalSubtitleStore {
    static let shared = PlaybackLocalSubtitleStore()
    static let extensions = ["srt", "vtt"]
    static let maximumBytes = 4 * 1024 * 1024

    enum ImportError: Error {
        case unsupportedFormat
        case tooLarge
        case invalidText
    }

    private struct Record: Codable {
        let id: UUID
        let name: String
    }

    private let root: URL

    init(root: URL = URL.applicationSupportDirectory.appendingPathComponent("Playback Subtitles")) {
        self.root = root
    }

    func subtitle(for mediaKey: String) -> PlaybackLocalSubtitle? {
        let directory = directory(for: mediaKey)
        guard let record = record(in: directory) else { return nil }
        let url = fileURL(for: record, in: directory)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return PlaybackLocalSubtitle(name: record.name, url: url)
    }

    func importFile(_ source: URL, for mediaKey: String) throws -> PlaybackLocalSubtitle {
        let ext = source.pathExtension.lowercased()
        guard source.isFileURL, Self.extensions.contains(ext) else { throw ImportError.unsupportedFormat }
        let data = try Self.readDocument(source)
        guard let normalized = CJKSubtitleOverlayModel.normalizedImportedText(data, webVTT: ext == "vtt") else {
            throw ImportError.invalidText
        }
        try Task.checkCancellation()
        let directory = directory(for: mediaKey)
        let previous = record(in: directory)
        let incoming = Record(id: UUID(), name: source.lastPathComponent)
        let url = fileURL(for: incoming, in: directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try normalized.write(to: url, options: .atomic)
        do {
            try JSONEncoder().encode(incoming).write(to: directory.appendingPathComponent("selection.json"), options: .atomic)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
        if let previous { try? FileManager.default.removeItem(at: fileURL(for: previous, in: directory)) }
        return PlaybackLocalSubtitle(name: incoming.name, url: url)
    }

    private func directory(for key: String) -> URL {
        let hash = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return root.appendingPathComponent(hash, isDirectory: true)
    }

    private func record(in directory: URL) -> Record? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent("selection.json")) else { return nil }
        return try? JSONDecoder().decode(Record.self, from: data)
    }

    private func fileURL(for record: Record, in directory: URL) -> URL {
        directory.appendingPathComponent(record.id.uuidString).appendingPathExtension("txt")
    }

    private static func readDocument(_ source: URL) throws -> Data {
        let hasScope = source.startAccessingSecurityScopedResource()
        defer { if hasScope { source.stopAccessingSecurityScopedResource() } }
        var readResult: Result<Data, Error>?
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { url in
            readResult = Result {
                let file = try FileHandle(forReadingFrom: url)
                defer { try? file.close() }
                var data = Data()
                while let chunk = try file.read(upToCount: min(64 * 1024, maximumBytes - data.count + 1)),
                      !chunk.isEmpty {
                    data.append(chunk)
                    guard data.count <= maximumBytes else { throw ImportError.tooLarge }
                    try Task.checkCancellation()
                }
                return data
            }
        }
        if let coordinationError { throw coordinationError }
        guard let readResult else { throw CocoaError(.fileReadUnknown) }
        return try readResult.get()
    }
}

extension MediaPlaybackRequest {
    var localSubtitleMediaKey: String? {
        if let key = localResumeKey ?? playbackTracker?.localMediaKey { return key }
        return url.isFileURL ? "local-video:" + url.standardizedFileURL.path : nil
    }
}
