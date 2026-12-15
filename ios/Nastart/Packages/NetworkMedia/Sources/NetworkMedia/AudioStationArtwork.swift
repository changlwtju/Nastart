import CryptoKit
import Foundation
import ImageIO
import OSLog

public struct AudioStationArtworkRequest: Equatable, Sendable {
    public enum Kind: String, Sendable { case song, album }

    public let kind: Kind
    public let identity: String
    public let url: URL?

    public init(kind: Kind, identity: String, url: URL?) {
        self.kind = kind
        self.identity = identity
        self.url = url
    }
}

/// Holds one decoded image and exposes it only to the request that supplied it.
public struct AudioStationArtworkSlot {
    private var entry: (AudioStationArtworkRequest, CGImage)?

    public init() {}

    public func image(for request: AudioStationArtworkRequest) -> CGImage? {
        guard let (owner, image) = entry, owner == request else { return nil }
        return image
    }

    public mutating func set(_ image: CGImage?, for request: AudioStationArtworkRequest) {
        entry = image.map { (request, $0) }
    }
}

public enum AudioStationArtwork {
    public struct Image {
        public let data: Data
        public let decoded: CGImage
    }

    private enum LoadResult {
        case image(Image), noResource, unavailable

        var image: Image? {
            if case .image(let image) = self { return image }
            return nil
        }
    }

    public static func load(_ request: AudioStationArtworkRequest, using session: URLSession,
                            maxPixelSize: Int, observe: ((String) -> Void)? = nil) async -> Image? {
        await fetch(request, using: session, maxPixelSize: maxPixelSize, observe: observe).image
    }

    public enum AlbumSurface: String, Sendable {
        case library, home, discovery, albumDetail
    }

    public enum AlbumLoadResult {
        case image(Image)
        case missing
        case unavailable

        public var image: Image? {
            if case .image(let image) = self { return image }
            return nil
        }
    }

    public static func loadAlbum(_ request: AudioStationArtworkRequest, album: AudioStationAlbum,
                                 authorization: AudioStationSession, using session: URLSession,
                                 maxPixelSize: Int, surface: AlbumSurface = .library,
                                 observe: ((String) -> Void)? = nil) async -> Image? {
        await loadAlbumResult(request, album: album, authorization: authorization, using: session,
                              maxPixelSize: maxPixelSize, surface: surface, observe: observe).image
    }

    public static func loadAlbumResult(_ request: AudioStationArtworkRequest, album: AudioStationAlbum,
                                 authorization: AudioStationSession, using session: URLSession,
                                 maxPixelSize: Int, surface: AlbumSurface = .library,
                                 observe: ((String) -> Void)? = nil) async -> AlbumLoadResult {
        func emit(_ event: String) {
            trace(request, "surface=\(surface.rawValue) \(event)")
            observe?(event)
        }
        let client = AudioStationClient(session: session)
        guard request.kind == .album, request.identity == album.id,
              request.url == client.albumCoverURL(authorization, album: album) else {
            emit("event=album-authorization-or-identity-mismatch")
            return .unavailable
        }
        emit("event=album-identity lookup=album-name name=\(!album.name.isEmpty) album-artist=\(album.albumArtist != nil) display-artist=\(album.displayArtist != nil) edition=\(album.year != nil)")
        let result = await fetch(request, using: session, maxPixelSize: maxPixelSize, observe: observe)
        if let image = result.image { return .image(image) }
        guard case .noResource = result, !Task.isCancelled else { return .unavailable }

        let report: AudioStationClient.AlbumCoverCandidates
        do {
            report = try await client.exactAlbumCoverCandidates(authorization, album: album)
            try Task.checkCancellation()
        } catch {
            if !Task.isCancelled {
                let reason = switch error as? AudioStationError {
                case .httpStatus(let status): "http=\(status)"
                case .dsmCode(let code): "api=\(code)"
                case .permissionDenied: "api=permission-denied"
                case .sessionExpired: "api=session-expired"
                case .invalidResponse: "format-mismatch"
                default: "url-code=\((error as? URLError)?.code.rawValue ?? 0)"
                }
                emit("event=exact-track-lookup-failed \(reason)")
            }
            return .unavailable
        }
        guard report.wasRequested else {
            let reason = album.albumArtist?.isEmpty == false ? "missing-album-name" : "missing-album-artist"
            emit("event=exact-track-filter \(report.diagnostic) reason=\(reason)")
            return .missing
        }
        emit("event=exact-track-filter \(report.diagnostic)")
        if report.hasSongRows {
            emit("event=exact-track-candidates count=\(report.songs.count)")
        }
        for song in report.songs.prefix(2) {
            guard !Task.isCancelled else { return .unavailable }
            let songRequest = AudioStationArtworkRequest(kind: .song, identity: song.id,
                url: client.coverURL(authorization, songID: song.id))
            emit("event=exact-track-cover-lookup track=\(traceIdentity(song.id))")
            let candidate = await fetch(songRequest, using: session, maxPixelSize: maxPixelSize, observe: observe)
            switch candidate {
            case .image(let image):
                emit("event=exact-track-cover-decoded")
                return .image(image)
            case .noResource:
                continue
            case .unavailable:
                return .unavailable
            }
        }
        return Task.isCancelled ? .unavailable : .missing
    }

    public static func recordQueueArtworkIdentity(song: AudioStationSong, selected: Bool, songURL: URL?, albumURL: URL?) {
        #if DEBUG
        let albumGroup = song.coverAlbum.map { traceIdentity($0.id) } ?? "none"
        let request = AudioStationArtworkRequest(kind: .song, identity: song.id, url: nil)
        let provenance = song.artworkLookupUsesAlbumScope ? "album-scope" : "song-tags"
        trace(request, "event=queue-artwork-identity selected=\(selected) lookup=song-id provenance=\(provenance) song-url=\(songURL != nil) album-name=\(song.album != nil) album-artist=\(song.albumArtist != nil) edition=\(song.year != nil) album-group=\(albumGroup) album-url=\(albumURL != nil)")
        #endif
    }

    public static func recordPlayedAlbumArtwork(albumID: String, event: String) {
        trace(.init(kind: .album, identity: albumID, url: nil), "event=played-artwork \(event)")
    }

    public static func recordAlbumArtworkDisplay(_ request: AudioStationArtworkRequest, surface: AlbumSurface,
                                                 image: CGImage?) {
        let resolution = image.map { "\($0.width)x\($0.height)" } ?? "placeholder"
        trace(request, "surface=\(surface.rawValue) event=view-image resolution=\(resolution)")
    }

    private static func fetch(_ request: AudioStationArtworkRequest, using session: URLSession,
                              maxPixelSize: Int, observe: ((String) -> Void)?) async -> LoadResult {
        func emit(_ result: String) {
            trace(request, result)
            observe?(result)
        }
        guard let url = request.url else {
            emit("not-generated")
            return .unavailable
        }
        guard !Task.isCancelled else {
            emit("not-requested cancelled")
            return .unavailable
        }
        #if DEBUG
        let cacheState = session.configuration.urlCache.map {
            $0.cachedResponse(for: URLRequest(url: url)) == nil ? "entry-missing" : "entry-present"
        } ?? "disabled"
        emit("generated cache=\(cacheState) lookup=\(lookupToken(url) ?? "unavailable")")
        #else
        emit("generated")
        #endif
        do {
            let (data, response) = try await session.data(from: url)
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse else {
                emit("non-http")
                return .unavailable
            }
            let mime = contentType(http.mimeType)
            let result = inspect(data, status: http.statusCode, maxPixelSize: maxPixelSize)
            let api = result.outcome.hasPrefix("api-") ? result.outcome : "not-applicable"
            let decode = switch result.outcome {
            case let outcome where outcome.hasPrefix("decoded"): "decoded"
            case let outcome where outcome.hasPrefix("decode-failed"): "failed"
            case "non-image-body": "non-image"
            default: "not-attempted"
            }
            emit("http=\(http.statusCode) type=\(mime) bytes=\(data.count) api=\(api) decode=\(decode) \(result.outcome)")
            if let image = result.image { return .image(image) }
            return result.outcome == "no-resource" ? .noResource : .unavailable
        } catch {
            let code = (error as? URLError)?.code
            let reason: String
            switch code {
            case .cancelled: reason = "cancelled"
            case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
                 .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid, .clientCertificateRejected,
                 .clientCertificateRequired: reason = "tls"
            default: reason = Task.isCancelled ? "cancelled" : "transport"
            }
            emit("\(reason) url-code=\(code?.rawValue ?? 0)")
            return .unavailable
        }
    }

    static func inspect(_ data: Data, status: Int, maxPixelSize: Int) -> (outcome: String, image: Image?) {
        switch status {
        case 401, 403: return ("authorization", nil)
        case 204, 404, 410: return ("no-resource", nil)
        case 408, 429, 500...599: return ("temporarily-unavailable", nil)
        case 200: break
        default: return ("unexpected-status", nil)
        }
        guard !data.isEmpty else { return ("empty-body", nil) }
        guard data.count <= 8 * 1_024 * 1_024 else { return ("body-limit", nil) }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetType(source) != nil else {
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let success = json["success"] as? Bool {
                if success { return ("api-success-no-image", nil) }
                let apiCode = (json["error"] as? [String: Any])?["code"] as? Int
                return (apiCode.map { "api-error-\($0)" } ?? "api-error", nil)
            }
            return ("non-image-body", nil)
        }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
        let dimensions = "source=\(width)x\(height)"
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary) else { return ("decode-failed \(dimensions)", nil) }
        return ("decoded \(dimensions) output=\(image.width)x\(image.height)", .init(data: data, decoded: image))
    }

    private static func contentType(_ value: String?) -> String {
        guard let type = value?.lowercased() else { return "none" }
        return switch type {
        case "image/png", "image/jpeg", "image/webp", "image/gif", "image/heic", "image/avif",
             "application/octet-stream", "application/json", "text/html", "text/plain": type
        default: "other"
        }
    }

    #if DEBUG
    private static let logger = Logger(subsystem: "com.nastart.audio", category: "AudioStationArtwork")
    private static let salt = UUID().uuidString
    #endif

    public static func recordFeaturedCenter(identity: String) {
        trace(.init(kind: .album, identity: identity, url: nil), "event=featured-center")
    }

    #if DEBUG
    private static func lookupToken(_ url: URL?) -> String? {
        guard let url, let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              query.contains(URLQueryItem(name: "api", value: "SYNO.AudioStation.Cover")) else { return nil }
        let lookupNames = ["method", "song_id", "album_name", "album_artist_name"]
        let fingerprint = lookupNames.map { name in
            let value = query.first(where: { $0.name == name })?.value ?? ""
            return "\(value.utf8.count):\(value)"
        }.joined()
        return traceIdentity(fingerprint)
    }

    public static func recordTransportMetrics(task: URLSessionTask, metrics: URLSessionTaskMetrics) {
        guard let lookup = lookupToken(task.originalRequest?.url) else { return }
        let fetch = switch metrics.transactionMetrics.last?.resourceFetchType {
        case .networkLoad: "network"
        case .localCache: "local-cache"
        case .serverPush: "server-push"
        default: "unknown"
        }
        logger.debug("event=artwork-transport lookup=\(lookup, privacy: .public) fetch=\(fetch, privacy: .public)")
    }
    #endif

    private static func traceIdentity(_ identity: String) -> String {
        #if DEBUG
        return SHA256.hash(data: Data((salt + identity).utf8)).prefix(6)
            .map { String(format: "%02x", $0) }.joined()
        #else
        return "disabled"
        #endif
    }

    private static func trace(_ request: AudioStationArtworkRequest, _ result: String) {
        #if DEBUG
        let name = traceIdentity(request.identity)
        logger.debug("kind=\(request.kind.rawValue, privacy: .public) item=\(name, privacy: .public) \(result, privacy: .public)")
        #endif
    }
}

#if DEBUG
/// Shared isolated cover fixture. Never forwards requests to the NAS.
public final class AudioStationArtworkFixtureProtocol: URLProtocol, @unchecked Sendable {
    public static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Self.self]
        return URLSession(configuration: configuration)
    }

    override public class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "127.0.0.1" && request.url?.port == 1
    }

    override public class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override public func startLoading() {
        guard let url = request.url,
              let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            client?.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
            return
        }
        let api = query.first(where: { $0.name == "api" })?.value
        let album = query.first(where: { $0.name == "album_name" })?.value
        let candidateAlbum = query.first(where: { $0.name == "album" })?.value
        if api == "SYNO.AudioStation.Song", candidateAlbum == "合成专辑",
           query.contains(.init(name: "limit", value: "120")) {
            let rows: [[String: Any]] = (0..<10).map { index in
                ["id": "album-\(index)", "title": "合成曲目", "additional": [
                    "song_tag": ["album": "合成专辑", "album_artist": "合成歌手"]
                ]]
            }
            if let data = try? JSONSerialization.data(withJSONObject: [
                "success": true, "data": ["total": rows.count, "songs": rows]
            ]) {
                respond(url, status: 200, type: "application/json", data: data)
            } else {
                client?.urlProtocol(self, didFailWithError: URLError(.cannotDecodeContentData))
            }
            return
        }
        if api == "SYNO.AudioStation.Song", let candidateAlbum,
           ["合成专辑可回退", "合成专辑无精确候选"].contains(candidateAlbum) {
            let exactArtist = candidateAlbum == "合成专辑可回退" ? "合成歌手" : "另一位歌手"
            let rows: [[String: Any]] = [
                ["id": "wrong-album", "title": "无关同艺人", "additional": ["song_tag": ["album": "相邻专辑", "album_artist": "合成歌手", "year": 2005]]],
                ["id": "missing-tags", "title": "缺标签"],
                ["id": "wrong-year", "title": "异版", "additional": ["song_tag": ["album": candidateAlbum, "album_artist": "合成歌手", "year": 2020]]],
                ["id": "matching-song", "title": "可匹配", "additional": ["song_tag": ["album": candidateAlbum, "album_artist": exactArtist, "year": 2005]]],
            ]
            let payload = ["success": true, "data": ["songs": rows]] as [String: Any]
            guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return }
            respond(url, status: 200, type: "application/json", data: data)
            return
        }
        guard api == "SYNO.AudioStation.Cover" else {
            client?.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
            return
        }
        if query.contains(.init(name: "song_id", value: "matching-song")),
           let png = Self.makePNG((0.2, 0.66, 0.8)) {
            respond(url, status: 200, type: "image/png", data: png)
            return
        }
        let colors: [String: (CGFloat, CGFloat, CGFloat)] = [
            "合成专辑": (0.84, 0.16, 0.23),
            "合成专辑 1": (0.84, 0.16, 0.23),
            "合成专辑 2": (0.14, 0.72, 0.30),
            "合成专辑 8": (0.18, 0.36, 0.84),
            "合成发现红": (0.84, 0.16, 0.23),
            "合成发现绿": (0.14, 0.72, 0.30),
            "合成发现蓝": (0.18, 0.36, 0.84)
        ]
        let response: (Int, String, Data)
        if let album, let color = colors[album], let png = Self.makePNG(color) {
            response = (200, "image/png", png)
        } else {
            response = switch album {
            case "合成专辑 4": (403, "application/json", Data(#"{"success":false}"#.utf8))
            case "合成专辑 5": (200, "text/html", Data("<html>login</html>".utf8))
            case "合成专辑 6": (200, "image/png", Data([137, 80, 78, 71, 13, 10, 26, 10]))
            case "合成专辑 7": (503, "text/plain", Data())
            default: (404, "text/plain", Data())
            }
        }
        respond(url, status: response.0, type: response.1, data: response.2)
    }

    private func respond(_ url: URL, status: Int, type: String, data: Data) {
        let http = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil,
                                   headerFields: ["Content-Type": type])!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override public func stopLoading() {}

    private static func makePNG(_ color: (CGFloat, CGFloat, CGFloat)) -> Data? {
        guard let context = CGContext(data: nil, width: 600, height: 600, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 600, height: 600))
        context.setFillColor(red: color.0 * 0.82, green: color.1 * 0.82, blue: color.2 * 0.82, alpha: 1)
        context.fill(CGRect(x: 0, y: 260, width: 600, height: 54))
        guard let image = context.makeImage() else { return nil }
        let buffer = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(buffer, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? buffer as Data : nil
    }
}
#endif
