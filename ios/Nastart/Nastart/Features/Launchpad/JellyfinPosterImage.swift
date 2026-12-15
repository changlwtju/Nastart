import NetworkMedia
import SwiftUI
import UIKit

private final class JellyfinImagePipeline: @unchecked Sendable {
    static let shared = JellyfinImagePipeline()

    private let memoryCache = NSCache<NSURL, UIImage>()
    // Serialize eager decompression away from scrolling/layout on the main thread.
    private let decodeQueue = DispatchQueue(label: "com.changliwen.nastart.poster-decode", qos: .userInitiated)
    private let session: URLSession

    private init() {
        memoryCache.countLimit = 240
        memoryCache.totalCostLimit = 64 * 1_024 * 1_024
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(
            memoryCapacity: 64 * 1_024 * 1_024,
            diskCapacity: 320 * 1_024 * 1_024,
            diskPath: "nastart-jellyfin-images"
        )
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        configuration.httpMaximumConnectionsPerHost = 8
        session = URLSession(configuration: configuration)
    }

    func image(for url: URL) async -> UIImage? {
        let key = url as NSURL
        if let cached = memoryCache.object(forKey: key) {
            return cached
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad
        do {
            let (data, response) = try await session.data(for: request)
            guard
                let response = response as? HTTPURLResponse,
                (200..<300).contains(response.statusCode),
                !Task.isCancelled
            else {
                return nil
            }
            let image: UIImage? = await withCheckedContinuation { continuation in
                decodeQueue.async {
                    // Preserve UIImage's orientation metadata while preparing pixels.
                    let image = UIImage(data: data)?.preparingForDisplay()
                    continuation.resume(returning: image)
                }
            }
            guard !Task.isCancelled, let image else { return nil }
            // The cache owns decoded pixels, not just the compressed network payload.
            let cost = image.cgImage.map { $0.bytesPerRow * $0.height }
                ?? Int(image.size.width * image.scale * image.size.height * image.scale * 4)
            memoryCache.setObject(image, forKey: key, cost: cost)
            return image
        } catch {
            return nil
        }
    }
}

@MainActor
final class JellyfinPosterImageLoader: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var didFail = false
    private var currentURL: URL?

    @discardableResult
    func load(_ url: URL?) async -> UIImage? {
        guard !Task.isCancelled else { return nil }
        if currentURL == url, let image { return image }
        currentURL = url
        image = nil
        didFail = false
        guard let url else { return nil }
        let loadedImage = await JellyfinImagePipeline.shared.image(for: url)
        guard currentURL == url, !Task.isCancelled else { return nil }
        image = loadedImage
        didFail = loadedImage == nil
        return loadedImage
    }
}

struct JellyfinPosterImage: View {
    let url: URL?
    var scalesToFit = false
    var personPortrait = false
    var onImageLoaded: ((UIImage) -> Void)? = nil
    @StateObject private var loader = JellyfinPosterImageLoader()

    var body: some View {
        Group {
            if let image = loader.image {
                if scalesToFit {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            } else if loader.didFail || url == nil {
                placeholder
            } else {
                ZStack {
                    placeholder
                    ProgressView()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .task(id: url) {
            if let image = await loader.load(url), !Task.isCancelled {
                onImageLoaded?(image)
            }
        }
    }

    @ViewBuilder private var placeholder: some View {
        if personPortrait { MediaPersonPlaceholder() }
        else {
            Rectangle()
                .fill(Color(.tertiarySystemFill))
                .overlay {
                    Image(systemName: "play.rectangle")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
        }
    }
}
