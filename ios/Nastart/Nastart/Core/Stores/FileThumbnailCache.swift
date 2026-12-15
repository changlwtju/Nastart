import AVFoundation
import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct FileThumbnailKey: Sendable {
    let endpoint: URL
    let account: String
    let path: String
    let modifiedAt: Date?
    let sizeBytes: Int64?

    fileprivate var storageID: String {
        let fields = [endpoint.absoluteString, account, path,
                      modifiedAt.map { String($0.timeIntervalSinceReferenceDate) } ?? "",
                      sizeBytes.map { String($0) } ?? ""]
        let identity = fields.map { "\($0.utf8.count):\($0)" }.joined()
        return SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

actor FileThumbnailCache {
    static let shared = FileThumbnailCache(directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        .first?.appendingPathComponent("NastartFileThumbnails", isDirectory: true))

    fileprivate static let maxPixelSize = 108
    private let directory: URL?
    private let memory = NSCache<NSString, CGImage>()
    private let failedUntil = NSCache<NSString, NSDate>()
    private struct Request {
        let task: Task<Void, Never>
        var waiters: [UUID: CheckedContinuation<CGImage?, Never>] = [:]
    }

    private var requests: [String: Request] = [:]
    private var generation = UUID()
    private var writesSincePrune = 32

    init(directory: URL?) {
        self.directory = directory
        memory.countLimit = 160
        memory.totalCostLimit = 6 * 1_024 * 1_024
        failedUntil.countLimit = 1_024
    }

    func image(for key: FileThumbnailKey, sessionID: UUID,
               generate: (@Sendable () async -> CGImage?)? = nil,
               fetch: @escaping @Sendable () async throws -> Data?) async -> CGImage? {
        let storageID = key.storageID
        let requestID = storageID + sessionID.uuidString
        let currentGeneration = generation
        let diskURL = directory?.appendingPathComponent(storageID + ".png")
        var checkedDisk = false
        while !Task.isCancelled, currentGeneration == generation {
            if let cached = memory.object(forKey: storageID as NSString) { return cached }
            if let running = requests[requestID] {
                if running.task.isCancelled {
                    await running.task.value
                    continue
                }
                return await waitForImage(requestID)
            }
            if !checkedDisk, let diskURL {
                checkedDisk = true
                if let cached = diskImage(at: diskURL) {
                    remember(cached, id: storageID)
                    return cached
                }
            }
            if let deadline = failedUntil.object(forKey: requestID as NSString), deadline.timeIntervalSinceNow > 0 {
                return nil
            }
            if requests.count >= 3, let running = requests.values.first {
                // Wait for capacity without starting I/O for rows that have scrolled away.
                await running.task.value
                continue
            }

            let task = Task {
                var thumbnail: CGImage?
                defer {
                    if currentGeneration == generation {
                        let waiters = requests.removeValue(forKey: requestID)?.waiters.values
                        waiters?.forEach { $0.resume(returning: thumbnail) }
                    }
                }
                guard !Task.isCancelled else { return }
                do {
                    let data = try await fetch()
                    guard !Task.isCancelled, currentGeneration == generation else { return }
                    if let data {
                        thumbnail = Self.decode(data)
                    } else {
                        thumbnail = await generate?()
                    }
                } catch is CancellationError {
                    return
                } catch let error as URLError where error.code == .cancelled {
                    return
                } catch {
                    thumbnail = nil
                }
                guard !Task.isCancelled, currentGeneration == generation else { return }
                guard let image = thumbnail else {
                    failedUntil.setObject(Date(timeIntervalSinceNow: 60) as NSDate, forKey: requestID as NSString)
                    return
                }
                remember(image, id: storageID)
                if let diskURL { save(image, to: diskURL) }
            }
            requests[requestID] = Request(task: task)
            return await waitForImage(requestID)
        }
        return nil
    }

    private func waitForImage(_ requestID: String) async -> CGImage? {
        let waiter = UUID()
        let image = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<CGImage?, Never>) in
                guard requests[requestID] != nil else { continuation.resume(returning: nil); return }
                requests[requestID]?.waiters[waiter] = continuation
            }
        } onCancel: {
            Task { await self.cancelWaiter(waiter, requestID: requestID) }
        }
        return Task.isCancelled ? nil : image
    }

    private func cancelWaiter(_ waiter: UUID, requestID: String) {
        guard let continuation = requests[requestID]?.waiters.removeValue(forKey: waiter) else { return }
        if requests[requestID]?.waiters.isEmpty == true { requests[requestID]?.task.cancel() }
        continuation.resume(returning: nil)
    }

    func clear() throws {
        generation = UUID()
        for request in requests.values {
            request.task.cancel()
            request.waiters.values.forEach { $0.resume(returning: nil) }
        }
        requests.removeAll()
        memory.removeAllObjects()
        failedUntil.removeAllObjects()
        writesSincePrune = 32
        if let directory, FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    private func remember(_ image: CGImage, id: String) {
        memory.setObject(image, forKey: id as NSString, cost: image.bytesPerRow * image.height)
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ] as CFDictionary)
    }

    private func diskImage(at url: URL) -> CGImage? {
        guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
              let modifiedAt = values.contentModificationDate else { return nil }
        guard Date().timeIntervalSince(modifiedAt) < 7 * 24 * 60 * 60,
              let data = try? Data(contentsOf: url), let image = Self.decode(data) else {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        return image
    }

    private func save(_ image: CGImage, to url: URL) {
        guard let directory else { return }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            #if os(iOS)
            try (data as Data).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try (data as Data).write(to: url, options: .atomic)
            #endif
            writesSincePrune += 1
            if writesSincePrune >= 32 {
                writesSincePrune = 0
                prune(directory)
            }
        } catch {
            // The decoded memory entry is still available when disk writes fail.
        }
    }

    private func prune(_ directory: URL) {
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory,
             includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles) else { return }
        let byDate = files.filter { $0.pathExtension == "png" }.map { url in
            (url: url, date: (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast)
        }.sorted { $0.date > $1.date }
        for (index, entry) in byDate.enumerated() where index >= 384 || Date().timeIntervalSince(entry.date) >= 7 * 24 * 60 * 60 {
            try? FileManager.default.removeItem(at: entry.url)
        }
    }
}

enum FileVideoThumbnail {
    static func image(timeout: Duration = .seconds(10),
                      openStream: @escaping @Sendable () async throws -> URL,
                      closeStream: @escaping @Sendable (URL) -> Void) async -> CGImage? {
        await withTaskGroup(of: CGImage?.self) { group in
            group.addTask(priority: .utility) {
                guard !Task.isCancelled, let url = try? await openStream() else { return nil }
                defer { closeStream(url) }
                guard !Task.isCancelled else { return nil }
                return await frame(at: url)
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            let image = await group.next() ?? nil
            group.cancelAll()
            return image
        }
    }

    private static func frame(at url: URL) async -> CGImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: FileThumbnailCache.maxPixelSize, height: FileThumbnailCache.maxPixelSize)
        let tolerance = CMTime(value: 1, timescale: 10)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance

        return await withTaskCancellationHandler {
            guard !Task.isCancelled, let duration = try? await asset.load(.duration).seconds,
                  duration.isFinite, duration > 0, !Task.isCancelled else { return nil }
            let time = CMTime(seconds: duration <= 1 ? duration / 2 : 1, preferredTimescale: 600)
            return try? await generator.image(at: time).image
        } onCancel: {
            generator.cancelAllCGImageGeneration()
            asset.cancelLoading()
        }
    }
}
